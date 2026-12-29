extends Node2D
## ============================================================
##  preparar_sdf.gd -- LO QUE SE VE AL PREPARARSE con el arco y la ballesta (25/12, el jefe).
##    pisoton  la Recarga rapida de la ballesta: el pie se clava y levanta polvo DEL SUELO ("depende de la zona, del piso":
##             'color' = el del suelo; en el GIF uno de tierra) con un anillo que corre por el suelo y piedrecitas
##    carga    Cargar: un brillo corto donde entra la municion nueva (el carcaj o el canal), del color de su material
##    untar    Untar: las gotas caen del frasco a las puntas (el carcaj o el virote) y las puntas brillan de su color
##  Cada uno: {modo, t, c (Vector3 px), color, desde (untar: la boca del frasco), dura (untar: lo que vierte)}.
##  Las coordenadas: el cuerpo mirando al sur (x a la derecha, y hacia delante, z la altura), como flecha_sdf.gd.
## ============================================================

const K := 0.7071
const BLANCO := BarridoAire.BLANCO
const T_PISOTON := 0.7
const T_CARGA := 0.45
const T_BRILLO := 0.5

var cosas: Array = []
var giro: float = 0.0
var mover_solo: bool = true
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, las_cosas: Array) -> Node2D:
	var n: Node2D = new()
	n.cosas = las_cosas
	n.giro = dir.angle() - PI * 0.5
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, false)
	return n


func _ready() -> void:
	_atras = _capa(Game.Z_PERSONAJES - 1)
	_delante = _capa(Game.Z_ENCIMA_PERSONAJES + 80)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	n.draw.connect(_pintar.bind(n))
	add_child(n)
	return n


static func dura(e: Dictionary) -> float:
	match String(e["modo"]):
		"pisoton":
			return T_PISOTON
		"carga":
			return T_CARGA
		_:
			return float(e.get("dura", 0.4)) + T_BRILLO


func duracion() -> float:
	var d: float = 0.0
	for e in cosas:
		d = maxf(d, float(e["t"]) + dura(e))
	return d


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if _t > duracion():
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


func _p(v: Vector3) -> Vector2:
	var r: Vector2 = Vector2(v.x, v.y).rotated(giro)
	return Vector2(r.x, r.y * K - v.z)


func _mia(capa: Node2D, v: Vector3) -> bool:
	return (Vector2(v.x, v.y).rotated(giro).y < 0.0) == (capa == _atras)


func _pintar(capa: Node2D) -> void:
	for e in cosas:
		var u: float = _t - float(e["t"])
		if u < 0.0 or u > dura(e):
			continue
		match String(e["modo"]):
			"pisoton":
				_pisoton(capa, e, u)
			"carga":
				_carga(capa, e, u)
			"untar":
				_untar(capa, e, u)


# EL PISOTON: la onda por el suelo (lo de delante en la capa de delante), el polvo que sube y se abre, y piedrecitas.
func _pisoton(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var col: Color = e.get("color", Color(0.62, 0.54, 0.42))
	var vida: float = 1.0 - u / T_PISOTON
	var r: float = 6.0 + 34.0 * (1.0 - vida * vida)
	for i in 24:   # el anillo del golpe, a trozos (los de delante, delante del muñeco)
		var g0: float = TAU * float(i) / 24.0
		var g1: float = TAU * float(i + 1) / 24.0
		var a: Vector3 = c + Vector3(cos(g0) * r, sin(g0) * r, 0.0)
		var b: Vector3 = c + Vector3(cos(g1) * r, sin(g1) * r, 0.0)
		if _mia(capa, (a + b) * 0.5):
			capa.draw_line(_p(a), _p(b), Color(col.lightened(0.25), 0.8 * vida), maxf(1.0, 3.0 * vida))
	for i in 10:   # el polvo: bolas que salen hacia fuera, suben un poco y se deshacen
		var g: float = TAU * (float(i) + 0.3 * sin(float(i) * 7.1)) / 10.0
		var d: float = 4.0 + 26.0 * (1.0 - vida) * (0.7 + 0.3 * sin(float(i) * 3.3))
		var q: Vector3 = c + Vector3(cos(g) * d, sin(g) * d, 3.0 + 9.0 * sin(PI * minf(u / 0.45, 1.0)))
		if _mia(capa, q):
			capa.draw_circle(_p(q), 2.0 + 3.5 * (1.0 - vida) * vida * 2.0, Color(col, 0.75 * vida))
	for i in 6:   # piedrecitas que saltan y caen
		var g2: float = TAU * float(i) / 6.0 + 0.5
		var s: float = minf(u / 0.45, 1.0)
		var q2: Vector3 = c + Vector3(cos(g2) * 22.0 * s, sin(g2) * 22.0 * s, 14.0 * 4.0 * s * (1.0 - s))
		if s < 1.0 and _mia(capa, q2):
			capa.draw_rect(Rect2(_p(q2) - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(col.darkened(0.35), vida))


# CARGAR: un destello del color del material y unas chispas que suben.
func _carga(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	if not _mia(capa, c + Vector3(0, -0.1, 0)):
		return
	var col: Color = e.get("color", Color(1.0, 0.85, 0.45))
	var vida: float = 1.0 - u / T_CARGA
	BarridoAire.destello(capa, _p(c), 4.0 + 9.0 * vida, Color(col.lightened(0.4), vida), 0.785)
	for i in 6:
		var g: float = TAU * float(i) / 6.0
		var q: Vector3 = c + Vector3(cos(g) * 5.0 * (1.0 - vida), sin(g) * 5.0 * (1.0 - vida), 14.0 * (1.0 - vida))
		capa.draw_rect(Rect2(_p(q) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(col, vida))


# UNTAR: gotas que caen de la boca del frasco a las puntas mientras vierte; al acabar, las puntas brillan de su color.
func _untar(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var desde: Vector3 = e["desde"]
	var col: Color = e.get("color", Color(0.45, 0.85, 0.2))
	var vierte: float = float(e.get("dura", 0.4))
	for i in 7:   # cada gota sale a su tiempo y tarda 0,18 s en llegar
		var t0: float = vierte * float(i) / 7.0
		var s: float = (u - t0) / 0.18
		if s < 0.0 or s > 1.0:
			continue
		var q: Vector3 = desde.lerp(c, s) + Vector3(0, 0, 6.0 * s * (1.0 - s))
		if _mia(capa, q):
			capa.draw_circle(_p(q), 1.6, Color(0, 0, 0))
			capa.draw_circle(_p(q), 1.0, col)
	if u > vierte * 0.5:   # las puntas, mojadas: brillan
		var b: float = clampf((u - vierte * 0.5) / 0.15, 0.0, 1.0) * clampf((dura(e) - u) / 0.25, 0.0, 1.0)
		if _mia(capa, c + Vector3(0, -0.1, 0)):
			BarridoAire.destello(capa, _p(c), 3.0 + 6.0 * b, Color(col.lightened(0.3), b), 0.0)
			capa.draw_circle(_p(c), 4.0 * b, Color(col, 0.45 * b))
