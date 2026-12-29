# ============================================================
#  escudazo_sdf.gd -- EL ESCUDAZO QUE SIGUE AL ESCUDO (22/12/2026), para los personajes nuevos (la espada larga con escudo).
#  El de antes (EscudoAire) estampaba una chapa plana delante; este va con el escudo DE VERDAD: le dan el camino de su cara de la
#  carga al golpe (centro, lo ancho y lo alto en cada instante) y pinta, segun el MODO:
#    ESTELA   el escudo deja ecos de su cara y rayas de aire por los bordes mientras empuja adelante
#    ONDA     al golpe: destello en la cara, una onda de choque con la forma del escudo que sale adelante y crece, y chispas
#    AMBAS    las dos cosas
#  Cada escudazo: {t: tiempos, c: centro (Vector3), lat: medio ancho (Vector3), up: medio alto (Vector3), golpe: t del golpe}.
#  Mismos ejes que tajo_hoja.gd: el cuerpo mirando al SUR, x = derecha de la pantalla, y = hacia la camara, z = alto en px.
# ============================================================
extends Node2D

enum Modo { ESTELA, ONDA, AMBAS }

const T_ONDA := 0.3        # lo que tarda la onda en irse
const T_CHISPAS := 0.26
const T_ECO := 0.05        # cada eco de la cara, este tanto por detras del escudo
const ADELANTE := 26.0     # lo que viaja la onda
const K := 0.7071
const BLANCO := BarridoAire.BLANCO
const AIRE := BarridoAire.AIRE
const ACERO := Color(0.80, 0.84, 0.90)
const CHISPA := Color(1.0, 0.86, 0.55)

var golpes: Array = []
var modo: int = Modo.AMBAS
var giro: float = 0.0
var mover_solo: bool = true
var elem: int = 0   # (26/12) el arma imbuida (golpe_elemento.gd)
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null
var _chispas: Array = []


static func poner(padre: Node, dir: Vector2, los_golpes: Array, m: int = Modo.AMBAS, espera: float = 0.0) -> Node2D:
	var n: Node2D = new()
	n.golpes = los_golpes
	n.modo = m
	n.giro = dir.angle() - PI * 0.5
	n._t = -espera
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, true)
	return n


func _ready() -> void:
	_atras = _capa(Game.Z_PERSONAJES - 1)
	_delante = _capa(Game.Z_ENCIMA_PERSONAJES + 80)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for g in golpes:
		var lista: Array = []
		for i in 7:   # a los lados y hacia arriba, un poco hacia quien pega
			var lado: float = -1.0 if i % 2 == 0 else 1.0
			lista.append({"lado": lado * rng.randf_range(0.5, 1.0), "sube": rng.randf_range(0.2, 1.0),
				"atras": rng.randf_range(-0.2, 0.5), "v": rng.randf_range(110.0, 170.0), "tam": rng.randf_range(1.2, 1.8)})
		_chispas.append(lista)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	add_child(n)
	n.draw.connect(_pintar.bind(n))
	return n


func duracion() -> float:
	var fin: float = 0.0
	for g in golpes:
		fin = maxf(fin, float(g["golpe"]) + T_ONDA + 0.05)
	return fin


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if _t > duracion():
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


# El escudo en el instante t: [centro, lado, alto] ya girados (Vector3).
func _cara(g: Dictionary, t: float) -> Array:
	var ts: Array = g["t"]
	var i: int = clampi(ts.bsearch(t) - 1, 0, ts.size() - 2)
	var u: float = clampf((t - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.0001), 0.0, 1.0)
	var out: Array = []
	for k in ["c", "lat", "up"]:
		var v: Vector3 = (g[k][i] as Vector3).lerp(g[k][i + 1], u)
		var r: Vector2 = Vector2(v.x, v.y).rotated(giro)
		r.y *= K   # el suelo a 45 grados, como el muñeco
		out.append(Vector3(r.x, r.y, v.z))
	return out


func _p(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y - v.z)


func _adelante() -> Vector3:
	var r: Vector2 = Vector2(0.0, 1.0).rotated(giro)
	return Vector3(r.x, r.y * K, 0.0)


func _pintar(capa: Node2D) -> void:
	for gi in golpes.size():
		var g: Dictionary = golpes[gi]
		if modo != Modo.ONDA:
			_estela(capa, g)
		if modo != Modo.ESTELA:
			_onda(capa, g, _chispas[gi])
			if elem != 0:
				var toque: Vector3 = _cara(g, float(g["golpe"]))[0] + _adelante() * 6.0
				if _mia(capa, toque):
					preload("res://scripts/fx/golpe_elemento.gd").impacto(capa, _p(toque), _t - float(g["golpe"]), elem, 13.0, gi * 31 + 9, false)


func _mia(capa: Node2D, v: Vector3) -> bool:
	return (v.y < 0.0) == (capa == _atras)


# Una cara de escudo rellena: claro en medio y a nada en el borde ('ancho' y 'alto' ya en px, con su perspectiva).
func _ovalo(capa: Node2D, c: Vector3, lat: Vector3, up: Vector3, dentro: Color, borde: Color, hueco: float = 0.0) -> void:
	var n: int = 22
	for i in n:
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var e0: Vector3 = lat * cos(a0) + up * sin(a0)
		var e1: Vector3 = lat * cos(a1) + up * sin(a1)
		if hueco <= 0.0:
			capa.draw_primitive(PackedVector2Array([_p(c), _p(c + e0), _p(c + e1)]), PackedColorArray([dentro, borde, borde]), PackedVector2Array())
		else:   # un aro: de 'hueco' (dentro, a nada) a 1 (borde, a nada) con el color fuerte en medio
			var m: float = lerpf(hueco, 1.0, 0.45)
			var cero := Color(dentro, 0.0)
			for par in [[hueco, m, cero, dentro], [m, 1.0, dentro, borde]]:
				var q0: Vector3 = c + e0 * float(par[0])
				var q1: Vector3 = c + e1 * float(par[0])
				var r0: Vector3 = c + e0 * float(par[1])
				var r1: Vector3 = c + e1 * float(par[1])
				capa.draw_primitive(PackedVector2Array([_p(q0), _p(q1), _p(r1)]), PackedColorArray([par[2], par[2], par[3]]), PackedVector2Array())
				capa.draw_primitive(PackedVector2Array([_p(q0), _p(r1), _p(r0)]), PackedColorArray([par[2], par[3], par[3]]), PackedVector2Array())


# EL EMPUJE: mientras va adelante (de la carga al golpe y un pelo despues), ecos de la cara y rayas por sus bordes.
func _estela(capa: Node2D, g: Dictionary) -> void:
	var t0: float = float(g["t"][0])
	var tg: float = float(g["golpe"])
	if _t <= t0 or _t > tg + 0.14:
		return
	var apaga: float = clampf((_t - tg) / 0.14, 0.0, 1.0)
	var cab: float = minf(_t, tg)
	var ahora: Array = _cara(g, cab)
	if not _mia(capa, ahora[0]):
		return
	var va: float = clampf((cab - t0) / maxf(tg - t0, 0.01), 0.0, 1.0)   # cuanto mas rapido va, mas se ven
	for k in [3, 2, 1]:
		var tk: float = maxf(t0, cab - T_ECO * float(k))
		var e: Array = _cara(g, tk)
		var al: float = 0.32 * (1.0 - float(k) / 4.0) * va * (1.0 - apaga)
		_ovalo(capa, e[0], e[1] * 1.05, e[2] * 1.05, Color(AIRE, al), Color(AIRE, 0.0))
	# las rayas de aire, de los bordes de la cara de hace un momento a los de ahora
	var antes: Array = _cara(g, maxf(t0, cab - 0.12))
	for a in [0.0, 0.8, 1.6, 2.4, 3.2, 4.0, 4.8, 5.6]:
		var b0: Vector3 = antes[0] + antes[1] * cos(a) * 1.1 + antes[2] * sin(a) * 1.1
		var b1: Vector3 = ahora[0] + ahora[1] * cos(a) * 1.1 + ahora[2] * sin(a) * 1.1
		if _p(b1).distance_to(_p(b0)) > 1.5:
			BarridoAire.cometa(capa, _p(b0), _p(b1), 1.3, Color(BLANCO, 0.75 * va * (1.0 - apaga)))


# EL GOLPE: destello en la cara, la onda con la forma del escudo que sale adelante y crece, y las chispas del canto.
func _onda(capa: Node2D, g: Dictionary, chispas: Array) -> void:
	var tg: float = float(g["golpe"])
	var u: float = (_t - tg) / T_ONDA
	if u < 0.0 or u >= 1.0:
		return
	var cara: Array = _cara(g, tg)
	var fw: Vector3 = _adelante()
	var toque: Vector3 = cara[0] + fw * 2.0
	for anillo in [[0.0, 1.0], [0.18, 0.55]]:   # dos ondas: la fuerte y otra detras, mas floja
		var v: float = clampf((u - float(anillo[0])) / (1.0 - float(anillo[0])), 0.0, 1.0)
		if v <= 0.0:
			continue
		var ev: float = 1.0 - pow(1.0 - v, 3.0)
		var c: Vector3 = toque + fw * ADELANTE * ev
		if not _mia(capa, c):
			continue
		var crece: float = 0.9 + 1.2 * ev
		var a: float = float(anillo[1]) * pow(1.0 - v, 1.4)
		_ovalo(capa, c, cara[1] * crece, cara[2] * crece, Color(BLANCO, 0.9 * a), Color(AIRE, 0.0), 0.55 + 0.25 * ev)
		_ovalo(capa, c, cara[1] * crece * 0.6, cara[2] * crece * 0.6, Color(AIRE, 0.22 * a), Color(AIRE, 0.0))
	if not _mia(capa, toque):
		return
	var pulso: float = exp(-(_t - tg) / 0.05)
	if pulso > 0.04:
		BarridoAire.destello(capa, _p(toque), 6.0 + 16.0 * pulso, Color(BLANCO, pulso), 0.4)
	var ts: float = _t - tg
	if ts < T_CHISPAS:
		var latn: Vector3 = (cara[1] as Vector3).normalized()
		for ch in chispas:
			var dir: Vector3 = latn * float(ch["lado"]) + Vector3(0.0, 0.0, float(ch["sube"])) - fw * float(ch["atras"])
			var vel: float = float(ch["v"])
			var q: Vector3 = toque + dir.normalized() * vel * ts - Vector3(0.0, 0.0, 190.0 * ts * ts)
			var q0: Vector3 = toque + dir.normalized() * vel * maxf(ts - 0.04, 0.0) - Vector3(0.0, 0.0, 190.0 * maxf(ts - 0.04, 0.0) ** 2)
			BarridoAire.cometa(capa, _p(q0), _p(q), float(ch["tam"]), Color(CHISPA.lerp(BLANCO, 0.4), 0.95 * (1.0 - ts / T_CHISPAS)))
