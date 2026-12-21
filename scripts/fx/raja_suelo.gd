# ============================================================
#  raja_suelo.gd -- LA RAJA DE LA HENDEDURA (21/12/2026, el jefe con un dibujo: "como si el suelo se estuviese agrietando").
#  Antes era una raya casi recta. Ahora: un TRONCO en zigzag que engorda y adelgaza a trozos, con PLACAS levantadas en sus
#  bordes (la cara clara del suelo que se ha partido), RAMAS finas y quebradas que salen a los lados cuando pasa el frente
#  (algunas con su ramita) y polvillo oscuro alrededor. Todo relleno y afilado en las puntas: nada de rayas.
#  Lo usa HachaAire (preparar en _ready, pintar en _draw); 'tronco' es el camino, para el polvo y las piedras.
# ============================================================
extends RefCounted

const T_RAMA := 0.1      # lo que tarda una rama en llegar a su punta
const T_ABRE := 0.12     # lo que tarda un trozo del tronco en abrirse del todo

var tronco := PackedVector2Array()
var _anchos := PackedFloat32Array()
var _placas := PackedFloat32Array()   # por tramo: -1 / +1 el lado de la placa levantada, 0 sin placa
var _ramas: Array = []
var _motas: Array = []


func preparar(rng: RandomNumberGenerator, ini: Vector2, fin: Vector2, ancho: float) -> void:
	var dir: Vector2 = (fin - ini).normalized()
	var nor: Vector2 = dir.orthogonal()
	var n: int = 26
	var lado: float = 0.0
	for i in n + 1:
		var s: float = float(i) / float(n)
		if i > 0:   # zigzag: va y viene, a veces con un quiebro seco
			var salto: float = ancho * (0.42 if rng.randf() < 0.25 else 0.16)
			lado = clampf(lado + rng.randf_range(-1.0, 1.0) * salto, -ancho * 0.5, ancho * 0.5)
		tronco.append(ini.lerp(fin, s) + nor * lado)
		_anchos.append(1.0 if i == 0 else (1.2 - 0.55 * s) * rng.randf_range(0.55, 1.0))
		_placas.append(0.0 if rng.randf() < 0.45 else (1.0 if rng.randf() < 0.5 else -1.0))
	for k in 7:
		var s: float = rng.randf_range(0.04, 0.95)
		var lado_r: float = 1.0 if k % 2 == 0 else -1.0
		var ang: float = dir.angle() + lado_r * rng.randf_range(0.55, 1.45)
		var rama: Dictionary = _rama(rng, tronco[int(s * n)], ang, ancho * rng.randf_range(0.9, 1.9), rng.randf_range(3.0, 4.4), s)
		_ramas.append(rama)
		if rng.randf() < 0.55:   # su ramita, desde la mitad
			var p: PackedVector2Array = rama["pts"]
			_ramas.append(_rama(rng, p[2], ang + lado_r * rng.randf_range(-0.9, 0.9), ancho * rng.randf_range(0.5, 0.9),
				float(rama["w"]) * 0.6, s + 0.04))
	for i in 14:
		var s2: float = rng.randf_range(0.0, 1.0)
		_motas.append({"s": s2, "p": tronco[int(s2 * n)] + nor * rng.randf_range(-1.0, 1.0) * ancho * 0.7 + dir * rng.randf_range(-3.0, 3.0),
			"tam": rng.randf_range(1.6, 2.6)})


func _rama(rng: RandomNumberGenerator, desde: Vector2, ang: float, largo: float, w: float, s: float) -> Dictionary:
	var pts := PackedVector2Array([desde])
	var p: Vector2 = desde
	for j in 4:
		ang += rng.randf_range(-0.55, 0.55)
		p += Vector2.from_angle(ang) * largo * 0.25 * rng.randf_range(0.7, 1.25)
		pts.append(p)
	return {"pts": pts, "w": w, "s": s}


static func _nor(pts: PackedVector2Array, i: int) -> Vector2:
	var a: Vector2 = pts[maxi(i - 1, 0)]
	var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
	return (b - a).normalized().orthogonal() if b.distance_squared_to(a) > 0.0001 else Vector2.UP


static func _quad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	ci.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([ca, cb, cc]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([a, c, d]), PackedColorArray([ca, cc, cd]), PackedVector2Array())


# 'alfa' de 1 a 0 al irse: NO se transparenta (la capa de pixel vuelve negro lo oscuro a medias), se ESTRECHA hasta cerrarse.
# 'tr' = segundos desde que empieza a rajar; 't_raja' lo que tarda el frente en llegar al final; 'w_max' el ancho mas gordo.
func pintar(ci: CanvasItem, tr: float, t_raja: float, alfa: float, w_max: float) -> void:
	var frente: float = clampf(tr / t_raja, 0.0, 1.0)
	if alfa <= 0.05:
		return
	w_max *= alfa
	var cierra: float = alfa
	alfa = 1.0
	var n: int = tronco.size() - 1
	var oscuro := Color(SueloRoto.OSCURO, 0.92 * alfa)
	var cara := Color(SueloRoto.LABIO.lerp(Color.WHITE, 0.35), 0.85 * alfa)
	var labio := Color(SueloRoto.LABIO, 0.75 * alfa)
	var nada := Color(SueloRoto.LABIO, 0.0)
	# el polvillo, debajo de todo
	for m in _motas:
		if float(m["s"]) <= frente and cierra > 0.5:
			var t: float = float(m["tam"])
			ci.draw_rect(Rect2((m["p"] as Vector2) - Vector2(t, t) * 0.5, Vector2(t, t)), Color(SueloRoto.OSCURO, 0.55 * alfa))
	# las ramas, que salen cuando pasa el frente y crecen hasta su punta
	for r in _ramas:
		var g: float = clampf((tr - float(r["s"]) * t_raja) / T_RAMA, 0.0, 1.0)
		if g <= 0.0:
			continue
		var pts: PackedVector2Array = r["pts"]
		var m2: int = pts.size() - 1
		var hasta: float = g * float(m2)
		var w: float = float(r["w"]) * cierra
		for j in m2:
			if float(j) >= hasta:
				break
			var u: float = minf(1.0, hasta - float(j))
			var q1: Vector2 = pts[j].lerp(pts[j + 1], u)
			var w0: float = w * (1.0 - float(j) / float(m2)) * 0.5
			var w1: float = w * (1.0 - (float(j) + u) / float(m2)) * 0.5
			var d0: Vector2 = _nor(pts, j)
			var d1: Vector2 = _nor(pts, j + 1)
			_quad(ci, pts[j] + d0 * w0, q1 + d1 * w1, q1 - d1 * w1, pts[j] - d0 * w0, oscuro, oscuro, oscuro, oscuro)
	# el tronco: los labios, las placas levantadas y el hueco
	for i in n:
		var s0: float = float(i) / float(n)
		var s1: float = float(i + 1) / float(n)
		if s0 >= frente:
			break
		var p0: Vector2 = tronco[i]
		var p1: Vector2 = tronco[i + 1] if s1 <= frente else tronco[i].lerp(tronco[i + 1], (frente - s0) / (s1 - s0))
		var w0: float = w_max * _anchos[i] * (0.25 + 0.75 * clampf((tr - s0 * t_raja) / T_ABRE, 0.0, 1.0)) * 0.5
		var w1: float = w_max * _anchos[i + 1] * (0.25 + 0.75 * clampf((tr - s1 * t_raja) / T_ABRE, 0.0, 1.0)) * 0.5
		var d0: Vector2 = _nor(tronco, i)
		var d1: Vector2 = _nor(tronco, i + 1)
		for lado in [1.0, -1.0]:
			_quad(ci, p0 + d0 * w0 * lado, p1 + d1 * w1 * lado, p1 + d1 * (w1 + 3.2 * cierra) * lado, p0 + d0 * (w0 + 3.2 * cierra) * lado, labio, labio, nada, nada)
		var pl: float = _placas[i]
		if pl != 0.0:   # la placa: la cara del suelo que se ha levantado, clara, pegada al hueco
			_quad(ci, p0 + d0 * w0 * pl, p1 + d1 * w1 * pl, p1 + d1 * (w1 * 1.9 + 1.2) * pl, p0 + d0 * (w0 * 1.6 + 1.0) * pl, cara, cara, Color(cara, 0.15 * alfa), Color(cara, 0.15 * alfa))
		_quad(ci, p0 + d0 * w0, p1 + d1 * w1, p1 - d1 * w1, p0 - d0 * w0, oscuro, oscuro, oscuro, oscuro)
