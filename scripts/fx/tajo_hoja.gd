# ============================================================
#  tajo_hoja.gd -- EL TAJO QUE SIGUE A LA HOJA (21/12/2026), para los gestos nuevos del mandoble y del hacha. BarridoAire y
#  HachaAire barren siempre igual (planos y a su velocidad); aqui se le da EL CAMINO de la hoja en el gesto y la estela va por
#  el: en aspa, subiendo, cayendo... y a la velocidad del gesto. El dibujo es el suyo: el mandoble ATRAVIESA (filo blanco, fino
#  en las dos puntas, con ecos) y el hacha MUERDE (gorda de cabeza, el borde de dentro rojo, se para en seco y se apaga).
#  Cada corte: {t: tiempos, f: la punta (Vector3), d: el puño (Vector3), hacha: bool, golpes: [t], cola: lo que dura la estela,
#  queda: (si lo lleva) hasta cuando se queda ENTERA en el aire, como la X de Señalar el hueco hasta que la atraviesa}
#  f y d van con el cuerpo mirando al SUR: x = derecha de la pantalla, y = hacia la camara, z = alto en px de pantalla.
# ============================================================
extends Node2D

const T_VA_MANDOBLE := 0.22     # lo que tarda en irse la estela al acabar
const T_CLAVADO := 0.09
const T_VA_HACHA := 0.11
const GRUESO_MANDOBLE := 0.6
const GRUESO_HACHA := 0.7
const _TElem = preload("res://scripts/fx/tajo_elemento.gd")   # (26/12) con el arma imbuida

var cortes: Array = []
var giro: float = 0.0           # hacia donde mira quien pega (0 = sur)
var mover_solo: bool = true
var elem: int = 0               # (26/12) 0 acero; el elemento imbuido (tajo_elemento.gd: 100 = veneno, 8 = Vacio: la raja)
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, los_cortes: Array, espera: float = 0.0, el: int = 0) -> Node2D:
	var n: Node2D = new()
	n.cortes = los_cortes
	n.giro = dir.angle() - PI * 0.5
	n._t = -espera
	n.elem = el
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, el != _TElem.VACIO)   # (26/12) la grieta del Vacio en pixel fino: con el gordo las grietitas se hacen manchas
	return n


# (29/12) LA CADENA: el golpe que aun no ha empezado sale hacia este enemigo (la pelea avisa de cada golpe y el cuerpo se
# gira hacia quien pega; los cortes de ese golpe le siguen). Los que ya han acabado no se mueven.
func apuntar_siguiente(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	for c in cortes:   # el aviso llega justo al arrancar su golpe: el primero que aun no ha acabado
		if float(c["t"][-1]) > _t:
			var g = c.get("golpes")
			for c2 in cortes:
				if c2.get("golpes") == g and float(c2["t"][-1]) > _t:
					c2["giro"] = dir.angle() - PI * 0.5
			return


func _ready() -> void:
	_atras = _capa(Game.Z_PERSONAJES - 1)
	_delante = _capa(Game.Z_ENCIMA_PERSONAJES + 80)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	add_child(n)
	n.draw.connect(_pintar.bind(n))
	return n


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	var fin: float = 0.0
	for c in cortes:
		fin = maxf(fin, maxf(float(c["t"][-1]), float(c.get("queda", -1.0))) + (0.6 if elem != 0 else 0.4))
	if _t > fin:
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


func _pintar(capa: Node2D) -> void:
	for c in cortes:
		if elem == _TElem.VACIO:
			_TElem.raja(capa, self, c, _t, capa == _atras)
			continue
		_corte(capa, c)
		if elem != 0:
			_TElem.adornos(capa, self, c, _t, elem, capa == _atras)


# El punto del camino en el instante t, a 'k' del filo (0) hacia el puño (1). Vector3: x, y del suelo y alto.
func _en(c: Dictionary, t: float, k: float) -> Vector3:
	var ts: Array = c["t"]
	var i: int = clampi(ts.bsearch(t) - 1, 0, ts.size() - 2)
	var u: float = clampf((t - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.0001), 0.0, 1.0)
	var f: Vector3 = (c["f"][i] as Vector3).lerp(c["f"][i + 1], u)
	var d: Vector3 = (c["d"][i] as Vector3).lerp(c["d"][i + 1], u)
	var p: Vector3 = f.lerp(d, k)
	var g: Vector2 = Vector2(p.x, p.y).rotated(float(c.get("giro", giro)))   # (29/12) cada golpe, hacia SU enemigo (apuntar_siguiente)
	g.y *= float(c.get("aplana", 1.0))   # (22/12) lo de delante, con la perspectiva del suelo como el muñeco (la larga con escudo)
	return Vector3(g.x, g.y, maxf(p.z, 0.5))


func _corte(capa: Node2D, c: Dictionary) -> void:
	var hacha: bool = c["hacha"]
	var t0: float = c["t"][0]
	var t1: float = c["t"][-1]
	if _t <= t0:
		return
	var queda: float = float(c.get("queda", -1.0))
	var pasa: float = maxf(_t - maxf(t1, queda), 0.0)
	var apaga: float = clampf((pasa - T_CLAVADO) / T_VA_HACHA, 0.0, 1.0) if hacha else clampf(pasa / T_VA_MANDOBLE, 0.0, 1.0)
	if apaga >= 1.0:
		return
	var cab: float = minf(_t, t1)
	var cola: float = t0 if queda > 0.0 else maxf(t0, cab - float(c["cola"]))
	if hacha:   # clavada, la cola se recoge hacia la cabeza
		cola = lerpf(cola, cab, 0.45 * clampf(pasa / T_CLAVADO, 0.0, 1.0))
	else:
		cola = lerpf(cola, cab, apaga * 0.8)
	var alfa: float = 0.95 * (1.0 - apaga)
	_estela(capa, c, cola, cab, 0.0, GRUESO_HACHA if hacha else GRUESO_MANDOBLE, alfa, hacha)
	if not hacha:   # los ecos, como las rayas de un tajo de manga
		_estela(capa, c, lerpf(cola, cab, 0.35), cab, 0.3, 0.14, alfa * 0.5, false)
		_estela(capa, c, lerpf(cola, cab, 0.55), cab, 0.48, 0.09, alfa * 0.35, false)
	var p: Vector3 = _en(c, cab, 0.02)
	if (p.y < 0.0) == (capa == _atras):
		var pulso: float = 0.0
		for g in c["golpes"]:
			pulso = maxf(pulso, exp(-absf(_t - float(g)) / 0.05))
		BarridoAire.destello(capa, Vector2(p.x, p.y - p.z), 5.0 + 15.0 * pulso, Color(BarridoAire.BLANCO, (1.0 - apaga) * (0.6 + 0.4 * pulso)), _t * 2.0)


# La media luna entre los instantes 'a' (la cola) y 'b' (la cabeza): empieza a 'k0' del filo y ocupa 'grueso' hacia el puño.
func _estela(capa: Node2D, c: Dictionary, a: float, b: float, k0: float, grueso: float, alfa: float, hacha: bool) -> void:
	if alfa <= 0.0 or b - a < 0.004:
		return
	var n: int = 26
	var fr: Array = [0.0, 0.1, 0.38, 0.72, 1.0] if hacha else [0.0, 0.12, 0.4, 1.0]
	var al: Array = [1.0, 0.95, 0.75, 0.4, 0.0] if hacha else [1.0, 0.85, 0.3, 0.0]
	var S: Color = HachaAire.SANGRE
	var cols: Array = [HachaAire.BLANCO, HachaAire.ACERO, S, S, S] if hacha else [BarridoAire.BLANCO, BarridoAire.BLANCO.lerp(BarridoAire.AIRE, 0.12),
		BarridoAire.BLANCO.lerp(BarridoAire.AIRE, 0.4), BarridoAire.AIRE]
	if elem != 0:
		cols = _TElem.colores(elem, cols.size())
	for i in n:
		var s0: float = float(i) / float(n)
		var s1: float = float(i + 1) / float(n)
		var m: Vector3 = _en(c, lerpf(a, b, (s0 + s1) * 0.5), k0)
		if (m.y < 0.0) != (capa == _atras):
			continue
		var g0: float = grueso * ((0.12 + 0.88 * pow(s0, 1.4)) if hacha else sin(PI * pow(s0, 2.2)))
		var g1: float = grueso * ((0.12 + 0.88 * pow(s1, 1.4)) if hacha else sin(PI * pow(s1, 2.2)))
		var l0: float = alfa * (0.25 + 0.75 * s0)
		var l1: float = alfa * (0.25 + 0.75 * s1)
		for k in fr.size() - 1:
			var q: Array = []
			for par in [[s0, g0, k], [s1, g1, k], [s1, g1, k + 1], [s0, g0, k + 1]]:
				var v: Vector3 = _en(c, lerpf(a, b, par[0]), k0 + float(par[1]) * float(fr[par[2]]))
				q.append(Vector2(v.x, v.y - v.z))
			var c0 := Color(cols[k], l0 * float(al[k]))
			var c1 := Color(cols[k], l1 * float(al[k]))
			var d1 := Color(cols[k + 1], l1 * float(al[k + 1]))
			var d0 := Color(cols[k + 1], l0 * float(al[k + 1]))
			capa.draw_primitive(PackedVector2Array([q[0], q[1], q[2]]), PackedColorArray([c0, c1, d1]), PackedVector2Array())
			capa.draw_primitive(PackedVector2Array([q[0], q[2], q[3]]), PackedColorArray([c0, d1, d0]), PackedVector2Array())
