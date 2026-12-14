# ============================================================
#  rey_inmortal_aire.gd -- LO QUE SUELTA EL REY INMORTAL (14/12/2026, SueloRoto.Tipo.INMORTAL_*), de su lamina aprobada. Todo son
#  hojas de tools/sprites_sdf/minotauro_rey_efectos_horno.py puestas donde toca:
#    CENTRO / ANILLO  el suelo se enciende y brotan llamas de alma y cuernos de hueso por toda la zona, de dentro a fuera
#    TOROS            6 toros fantasma que corren sus calles dejando llamas y se deshacen al final
#    CAIDA            la calavera gigante que cae y arde
#    BASTON           la calaverita que vuela y revienta
#    ESTAMPIDA        el toro del set de runas del Minotauro (estampida.gd): uno, en ORO, que es vuestro y no suyo
#  Lo que brota POR DETRAS del que lo lanza va bajo los cuerpos; lo de delante, encima.
# ============================================================
extends Node2D

enum Modo { CENTRO, ANILLO, TOROS, CAIDA, BASTON, ESTAMPIDA }

const HOJAS := "minotauro_rey"
const T_BROTA := 0.16        # lo que tarda en abrirse de dentro a fuera
const V_TORO := 270.0        # px/s
const V_BALA := 300.0
const PUNTA := 72.0          # la punta del baston al apuntar: px por delante y en alto
const ALTO_PUNTA := 50.0
const T_CAE := 6.0 / 16.0    # la calavera toca el suelo en su 6o marco, a 16 fps
const CADA_ESTELA := 15.0    # px entre llama y llama de la estela

var _ritmo: float = 1.0
var _t: float = 0.0
var _corredores: Array = []   # [{fx, desde, dir, largo, v, dejadas, fin}]


static func lanzar(padre: Node, f: CombatFormas.Forma, modo: int, semilla: int, espera: float) -> Node2D:
	var n: Node2D = new()
	n.process_mode = Node.PROCESS_MODE_ALWAYS   # la pelea tactica pausa el arbol
	n._ritmo = maxf(BarridoAire.ritmo, 0.05)
	n._t = -maxf(espera, 0.0) * n._ritmo
	padre.add_child(n)
	n._montar(padre, f, modo, semilla, espera)
	return n


# CUANDO LE LLEGA a un cuerpo que esta en 'p' (SueloRoto.retraso): segundos desde que sale.
static func retraso(f: CombatFormas.Forma, p: Vector2, modo: int) -> float:
	match modo:
		Modo.CENTRO, Modo.ANILLO:
			return 0.06 + T_BROTA * clampf((p.distance_to(f.centro) - f.hueco()) / maxf(1.0, f.radio - f.hueco()), 0.0, 1.0)
		Modo.TOROS, Modo.ESTAMPIDA:
			return p.distance_to(f.origen) / V_TORO
		Modo.BASTON:
			return maxf(0.0, p.distance_to(f.origen) - _sale_bala(f)) / V_BALA
	return T_CAE


# A cuantos px de sus pies asoma la punta del baston (con alguien encima, a medio camino).
static func _sale_bala(f: CombatFormas.Forma) -> float:
	return minf(PUNTA, f.largo * 0.5)


static func t_salir(modo: int) -> float:
	match modo:
		Modo.TOROS, Modo.ESTAMPIDA:
			return 150.0 / V_TORO
		Modo.BASTON:
			return 130.0 / V_BALA
		Modo.CAIDA:
			return T_CAE
	return T_BROTA


func _montar(padre: Node, f: CombatFormas.Forma, modo: int, semilla: int, espera: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	match modo:
		Modo.CENTRO, Modo.ANILLO:
			EfectoPixel.lanzar(padre, HOJAS, "suelta_centro" if modo == Modo.CENTRO else "suelta_anillo", f.centro, 0, null, espera, -1.0, _ritmo)
			_brotan(padre, f, rng, espera)
		Modo.TOROS:
			for k in 6:
				var dir := Vector2.from_angle(deg_to_rad(30.0 + 60.0 * k))
				_corre(padre, "toro_%d" % k, f.origen, dir, f.largo, V_TORO, 22.0, "llama", espera)
		Modo.ESTAMPIDA:
			_corre(padre, "oro_%d" % posmod(roundi(f.dir.angle() / (TAU / 16.0)), 16), f.origen, f.dir, f.largo, V_TORO, 18.0, "llama_oro", espera)
		Modo.CAIDA:
			EfectoPixel.lanzar(padre, HOJAS, "calavera", f.centro, 0, null, espera, -1.0, _ritmo)
		Modo.BASTON:
			# de la PUNTA del baston (por delante y en alto) a donde acabe, bajando
			_corre(padre, "bala", f.origen, f.dir, f.largo, V_BALA, _sale_bala(f), "chispa", espera)


# LLAMAS Y CUERNOS por toda la zona (en espiral de girasol: llena sin dejar calvas y sin repetirse).
func _brotan(padre: Node, f: CombatFormas.Forma, rng: RandomNumberGenerator, espera: float) -> void:
	var r0: float = f.hueco()
	var n: int = clampi(roundi((f.radio * f.radio - r0 * r0) / 190.0), 12, 92)
	var sitios: Array = []
	for k in n:
		var r: float = sqrt(lerpf(r0 * r0 + 60.0, (f.radio - 5.0) * (f.radio - 5.0), (float(k) + 0.5) / float(n)))
		sitios.append([f.centro + Vector2.from_angle(float(k) * 2.39996 + rng.randf_range(-0.12, 0.12)) * r, r, k])
	sitios.sort_custom(func(a, b): return (a[0] as Vector2).y < (b[0] as Vector2).y)
	for s in sitios:
		var p: Vector2 = s[0]
		var hoja: String = "llama" if int(s[2]) % 3 == 1 else "llama_c"
		if int(s[2]) % 4 == 0:
			hoja = "cuerno_d" if p.x > f.centro.x else "cuerno_i"
		var tarda: float = T_BROTA * (float(s[1]) - r0) / maxf(1.0, f.radio - r0) + rng.randf_range(0.0, 0.05)
		EfectoPixel.lanzar(padre, HOJAS, hoja, p, 0, null, espera + tarda / _ritmo, -1.0, _ritmo, PackedColorArray(),
			SueloRoto.Z_SUELO if p.y < f.centro.y else EfectoPixel.Z_ENCIMA)


func _corre(padre: Node, hoja: String, desde: Vector2, dir: Vector2, largo: float, v: float, sale: float, fin: String, espera: float) -> void:
	var fx: Node2D = EfectoPixel.lanzar(padre, HOJAS, hoja, desde + dir * sale, 0, null, espera, -1.0, _ritmo)
	_corredores.append({"fx": fx, "desde": desde, "dir": dir, "largo": largo, "v": v, "sale": sale, "dejadas": 0, "fin": fin})


# La calaverita baja de la punta del baston al cuerpo del que le toca.
static func _alto_bala(c: Dictionary, d: float) -> float:
	var k: float = clampf((d - float(c["sale"])) / maxf(1.0, float(c["largo"]) - float(c["sale"])), 0.0, 1.0)
	return lerpf(ALTO_PUNTA, 4.0, k)


func _process(delta: float) -> void:
	_t += delta * _ritmo
	if _t < 0.0:
		return
	for i in range(_corredores.size() - 1, -1, -1):
		var c: Dictionary = _corredores[i]
		var d: float = float(c["sale"]) + _t * float(c["v"])
		var p: Vector2 = (c["desde"] as Vector2) + (c["dir"] as Vector2) * minf(d, float(c["largo"]))
		if c["fin"] == "chispa":
			p.y -= _alto_bala(c, d)
		if is_instance_valid(c["fx"]):
			(c["fx"] as Node2D).position = p
		# LA ESTELA: una llamita cada CADA_ESTELA px, que se queda donde ha pasado
		var toca: int = int((minf(d, float(c["largo"])) - float(c["sale"])) / CADA_ESTELA)
		while int(c["dejadas"]) < toca:
			c["dejadas"] = int(c["dejadas"]) + 1
			EfectoPixel.lanzar(get_parent(), HOJAS, "estela_oro" if c["fin"] == "llama_oro" else "estela", (c["desde"] as Vector2)
				+ (c["dir"] as Vector2) * (float(c["sale"]) + CADA_ESTELA * (float(c["dejadas"]) - 1.0))
				+ Vector2(0.0, 6.0 - (_alto_bala(c, float(c["sale"]) + CADA_ESTELA * (float(c["dejadas"]) - 1.0)) if c["fin"] == "chispa" else 2.0)),
				0, null, 0.0, -1.0, _ritmo, PackedColorArray(), EfectoPixel.Z_ENCIMA if c["fin"] == "chispa" else SueloRoto.Z_SUELO)
		if d < float(c["largo"]):
			continue
		if is_instance_valid(c["fx"]):
			(c["fx"] as Node).queue_free()
		if c["fin"] == "chispa":
			EfectoPixel.lanzar(get_parent(), HOJAS, "chispa", p, 0, null, 0.0, -1.0, _ritmo)
		else:
			for k in 4:   # el toro se deshace
				EfectoPixel.lanzar(get_parent(), HOJAS, "llama_oro" if c["fin"] == "llama_oro" else "llama_c", p + Vector2.from_angle(float(k) * 1.6) * 10.0, 0, null, 0.0, -1.0, _ritmo)
		_corredores.remove_at(i)
	if _corredores.is_empty():
		queue_free()
