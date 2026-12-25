extends Node2D
## ============================================================
##  baston_sdf.gd -- LOS EFECTOS DEL BASTON (25/12, el jefe). Siguen al CRISTAL de verdad: 'ruta' = donde esta el cristal
##  en cada fotograma del muñeco ('paso' segundos entre uno y otro). Modos:
##    traza    la estela del cristal (corta en los golpes; en el sello y al alzar se queda dibujada y se cierra con un fogonazo)
##    destello un fogonazo con un aro (al dar, al soltar el hechizo)
##    brillo   el cristal se carga: halo que late y motas que suben (Foco arcano, las curas, apuntar)
##    suelo    al clavarlo: un aro que corre por el suelo y un circulo de runas que se apaga
##    baja     mantos y filos: un aro de luz que baja por el cuerpo, de la cabeza a los pies
##    velo     Velo umbrio: humo de sombra que le rodea y sube
##    viento   Viento limpio: rachas de aire que salen del cristal y corren por el cono hasta su alcance (r1, apertura)
##    onda     el bastonazo: el aire del golpe que corre por el cono hasta el borde del alcance (r1, apertura)
##  Las coordenadas: el cuerpo mirando al sur (x a la derecha, y hacia delante, z la altura), como flecha_sdf.gd.
## ============================================================

const K := 0.7071
const BLANCO := BarridoAire.BLANCO
const T_DESTELLO := 0.35
const T_SUELO := 0.8
const T_ONDA := 0.45
const T_APAGA := 0.3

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
		"destello":
			return T_DESTELLO
		"suelo":
			return T_SUELO
		"onda":
			return T_ONDA
		"viento":
			return float(e.get("dura", 0.5)) + 0.6
		_:
			return float(e.get("dura", 0.4)) + T_APAGA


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


func _col(e: Dictionary, por_defecto: Color) -> Color:
	return e.get("color", por_defecto)


## Donde esta el cristal a los u segundos (entre dos fotogramas, mezclado).
func _ruta(e: Dictionary, u: float) -> Vector3:
	var r: Array = e["ruta"]
	if r.is_empty():
		return e.get("c", Vector3.ZERO)
	var k: float = clampf(u / float(e.get("paso", 0.07)), 0.0, float(r.size() - 1))
	var i: int = int(floor(k))
	var j: int = mini(i + 1, r.size() - 1)
	var q: Vector3 = (r[i] as Vector3).lerp(r[j], k - float(i))
	if e.has("escala"):   # el signo, mas grande que el movimiento del cristal (alrededor de su centro)
		var c: Vector3 = Vector3.ZERO
		for v in r:
			c += v
		c /= float(r.size())
		q = c + (q - c) * float(e["escala"])
	return q


func _pintar(capa: Node2D) -> void:
	for e in cosas:
		var u: float = _t - float(e["t"])
		if u < 0.0 or u > dura(e):
			continue
		match String(e["modo"]):
			"traza":
				_traza(capa, e, u)
			"destello":
				_destello(capa, e, u)
			"brillo":
				_brillo(capa, e, u)
			"suelo":
				_suelo(capa, e, u)
			"baja":
				_baja(capa, e, u)
			"velo":
				_velo(capa, e, u)
			"viento":
				_viento(capa, e, u)
			"onda":
				_onda(capa, e, u)


# LA ESTELA DEL CRISTAL: corta ('vida') en los golpes; si 'queda', se queda entera hasta el final y se apaga.
func _traza(capa: Node2D, e: Dictionary, u: float) -> void:
	var col: Color = _col(e, Color(0.55, 0.75, 1.0))
	var r: Array = e["ruta"]
	var paso: float = float(e.get("paso", 0.07))
	var d: float = float(e.get("dura", 0.4))
	var hasta: float = minf(u, d) / paso
	var vida: float = float(e.get("vida", 0.25)) / paso
	var apaga: float = 1.0 - clampf((u - d) / T_APAGA, 0.0, 1.0)
	var desde: float = 0.0 if e.get("queda", false) else maxf(0.0, hasta - vida)
	var n: int = int(ceil((hasta - desde) * 3.0))
	var antes: Vector3 = _ruta(e, desde * paso)
	for s in range(1, n + 1):
		var k: float = desde + (hasta - desde) * float(s) / float(n)
		var q: Vector3 = _ruta(e, k * paso)
		var a: float = apaga * (1.0 if e.get("queda", false) else clampf((k - desde) / maxf(vida, 0.01), 0.0, 1.0))
		if _mia(capa, (antes + q) * 0.5) and a > 0.02:
			capa.draw_line(_p(antes), _p(q), Color(col, 0.45 * a), 5.0)
			capa.draw_line(_p(antes), _p(q), Color(BLANCO, 0.9 * a), 2.0)
		antes = q
	if e.get("queda", false) and u > d:   # al cerrarse: el dibujo entero brilla y se encoge hacia su centro
		var c: Vector3 = Vector3.ZERO
		for q2 in r:
			c += q2
		c /= float(r.size())
		if _mia(capa, c + Vector3(0, -0.1, 0)):
			BarridoAire.destello(capa, _p(c), 6.0 + 14.0 * apaga, Color(col.lightened(0.4), apaga), 0.785)


func _destello(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var col: Color = _col(e, Color(0.55, 0.75, 1.0))
	var vida: float = 1.0 - u / T_DESTELLO
	var grande: float = float(e.get("grande", 1.0))
	if _mia(capa, c + Vector3(0, -0.1, 0)):
		BarridoAire.destello(capa, _p(c), (5.0 + 12.0 * vida) * grande, Color(col.lightened(0.5), vida), 0.785)
	var r: float = (3.0 + 16.0 * (1.0 - vida * vida)) * grande
	for i in 16:   # el aro, de pie, mirando al frente del cuerpo
		var g0: float = TAU * float(i) / 16.0
		var g1: float = TAU * float(i + 1) / 16.0
		var a: Vector3 = c + Vector3(cos(g0) * r, 0.0, sin(g0) * r)
		var b: Vector3 = c + Vector3(cos(g1) * r, 0.0, sin(g1) * r)
		if _mia(capa, (a + b) * 0.5):
			capa.draw_line(_p(a), _p(b), Color(col.lightened(0.2), 0.8 * vida), maxf(1.0, 2.5 * vida))


func _brillo(capa: Node2D, e: Dictionary, u: float) -> void:
	var col: Color = _col(e, Color(0.55, 0.75, 1.0))
	var d: float = float(e.get("dura", 0.4))
	var c: Vector3 = _ruta(e, minf(u, d))
	var apaga: float = 1.0 - clampf((u - d) / T_APAGA, 0.0, 1.0)
	var crece: float = clampf(u / maxf(d * 0.6, 0.05), 0.0, 1.0)
	var late: float = 0.5 + 0.5 * sin(u * 14.0)
	if _mia(capa, c + Vector3(0, -0.1, 0)):
		capa.draw_circle(_p(c), (3.0 + 5.0 * crece) * (0.8 + 0.3 * late), Color(col, 0.35 * apaga))
		capa.draw_circle(_p(c), 2.0 + 2.0 * crece, Color(col.lightened(0.5), 0.8 * apaga))
	var cae: bool = e.get("cae", false)   # las curas: las motas caen hacia delante, hacia el aliado
	for i in 8:
		var fase: float = fmod(u * 1.6 + float(i) / 8.0, 1.0)
		var g: float = TAU * float(i) / 8.0 + 0.4 * float(i)
		var q: Vector3 = c + Vector3(cos(g) * (2.0 + 6.0 * fase), sin(g) * (2.0 + 6.0 * fase) + (10.0 * fase if cae else 0.0),
			(-10.0 if cae else 12.0) * fase)
		if _mia(capa, q):
			capa.draw_rect(Rect2(_p(q) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(col.lightened(0.3), (1.0 - fase) * apaga * crece))


func _suelo(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	c.z = 0.0
	var col: Color = _col(e, Color(0.55, 0.75, 1.0))
	var vida: float = 1.0 - u / T_SUELO
	var r: float = 5.0 + 30.0 * (1.0 - vida * vida)
	var r2: float = 14.0
	for i in 28:
		var g0: float = TAU * float(i) / 28.0
		var g1: float = TAU * float(i + 1) / 28.0
		for anillo in [[r, 0.8 * vida, 2.5 * vida], [r2, 0.7 * vida, 1.5]]:
			var a: Vector3 = c + Vector3(cos(g0), sin(g0), 0.0) * float(anillo[0])
			var b: Vector3 = c + Vector3(cos(g1), sin(g1), 0.0) * float(anillo[0])
			if _mia(capa, (a + b) * 0.5):
				capa.draw_line(_p(a), _p(b), Color(col.lightened(0.2), float(anillo[1])), maxf(1.0, float(anillo[2])))
	for i in 8:   # las runas: marcas cortas por dentro del circulo
		var g: float = TAU * float(i) / 8.0 + u
		var a2: Vector3 = c + Vector3(cos(g), sin(g), 0.0) * (r2 - 3.0)
		var b2: Vector3 = c + Vector3(cos(g + 0.25), sin(g + 0.25), 0.0) * (r2 - 3.0)
		if _mia(capa, a2):
			capa.draw_line(_p(a2), _p(b2), Color(BLANCO, 0.8 * vida), 1.5)


func _baja(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var col: Color = _col(e, Color(1.0, 0.85, 0.45))
	var d: float = float(e.get("dura", 0.4))
	var s: float = clampf(u / d, 0.0, 1.0)
	var apaga: float = 1.0 - clampf((u - d) / T_APAGA, 0.0, 1.0)
	var z: float = float(e.get("alto", 60.0)) * (1.0 - s)
	var r: float = 11.0
	for i in 20:
		var g0: float = TAU * float(i) / 20.0
		var g1: float = TAU * float(i + 1) / 20.0
		var a: Vector3 = c + Vector3(cos(g0) * r, sin(g0) * r, z)
		var b: Vector3 = c + Vector3(cos(g1) * r, sin(g1) * r, z)
		if _mia(capa, (a + b) * 0.5):
			capa.draw_line(_p(a), _p(b), Color(col, 0.5 * apaga), 4.0)
			capa.draw_line(_p(a), _p(b), Color(BLANCO, 0.9 * apaga), 1.5)
		if i % 4 == 0:   # chispas que se quedan detras del aro
			var q: Vector3 = a + Vector3(0, 0, 4.0 + 3.0 * sin(u * 9.0 + float(i)))
			if _mia(capa, q):
				capa.draw_rect(Rect2(_p(q) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(col.lightened(0.3), 0.8 * apaga))


func _velo(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var col: Color = _col(e, Color(0.25, 0.15, 0.35))
	var d: float = float(e.get("dura", 0.4))
	var crece: float = clampf(u / 0.3, 0.0, 1.0)
	var apaga: float = 1.0 - clampf((u - d) / T_APAGA, 0.0, 1.0)
	for i in 14:
		var fase: float = fmod(u * 0.9 + float(i) / 14.0, 1.0)
		var g: float = TAU * float(i) / 14.0 + u * 1.5
		var q: Vector3 = c + Vector3(cos(g) * 12.0, sin(g) * 12.0, 6.0 + 50.0 * fase)
		if _mia(capa, q):
			var a: float = sin(PI * fase) * crece * apaga
			capa.draw_circle(_p(q), 4.0 + 3.0 * fase, Color(col, 0.75 * a))
			capa.draw_circle(_p(q), 2.0, Color(col.darkened(0.4), 0.9 * a))


func _viento(capa: Node2D, e: Dictionary, u: float) -> void:
	var col: Color = _col(e, Color(0.8, 1.0, 0.9))
	var d: float = float(e.get("dura", 0.5))
	var r1: float = float(e.get("r1", 120.0))
	var abre: float = deg_to_rad(float(e.get("apertura", 70.0)))
	for i in 9:   # cada racha nace del cristal en su momento y corre por el cono
		var nace: float = d * float(i) / 9.0
		var v: float = u - nace
		if v < 0.0 or v > 0.6:
			continue
		var o: Vector3 = _ruta(e, nace)
		var g: float = (float(i % 5) / 4.0 - 0.5) * abre
		var dir: Vector3 = Vector3(sin(g), cos(g), 0.0)
		var lado: Vector3 = Vector3(dir.y, -dir.x, 0.0)
		var lejos: float = r1 * v / 0.6
		var vida: float = 1.0 - v / 0.6
		var antes: Vector3 = Vector3.ZERO
		for s in 7:   # un trazo curvo, como una racha
			var k: float = float(s) / 6.0
			var q: Vector3 = o + dir * (lejos - 18.0 * (1.0 - k)) + lado * (4.0 * sin(k * PI + float(i))) - Vector3(0, 0, o.z * 0.6 * v / 0.6)
			if s > 0 and _mia(capa, q):
				capa.draw_line(_p(antes), _p(q), Color(col, 0.85 * vida * k), 2.0)
			antes = q


func _onda(capa: Node2D, e: Dictionary, u: float) -> void:
	var c: Vector3 = e["c"]
	var col: Color = _col(e, Color(0.55, 0.75, 1.0))
	var r1: float = float(e.get("r1", 54.0))
	var abre: float = deg_to_rad(float(e.get("apertura", 100.0)))
	var s: float = clampf(u / T_ONDA, 0.0, 1.0)
	var vida: float = 1.0 - s
	for eco in 3:
		var r: float = r1 * (1.0 - pow(1.0 - s, 2.0)) - 7.0 * float(eco)
		if r <= 4.0:
			continue
		for i in 14:
			var g0: float = -abre * 0.5 + abre * float(i) / 14.0
			var g1: float = -abre * 0.5 + abre * float(i + 1) / 14.0
			var a: Vector3 = Vector3(sin(g0) * r, cos(g0) * r, c.z * vida)
			var b: Vector3 = Vector3(sin(g1) * r, cos(g1) * r, c.z * vida)
			if _mia(capa, (a + b) * 0.5):
				capa.draw_line(_p(a), _p(b), Color(col.lightened(0.3), (0.85 - 0.25 * float(eco)) * vida), maxf(1.0, 3.0 * vida - float(eco)))
