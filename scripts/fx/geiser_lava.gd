# ============================================================
#  EL GEISER DE MAR DE BRASAS (11/12; memoria arboles-magia-mar-de-brasas): al mas cercano de dentro de la franja el suelo le
#  escupe un chorro de lava. Se crea en sus pies con crear() y se va solo. Tres versiones para el visto bueno (lamina_geiser):
#    1 COLUMNA   un chorro grueso que sube atravesandole y cae en goterones
#    2 CHORROS   tres chorros finos alrededor, abiertos hacia fuera, sin taparle
#    3 ESTALLIDO el suelo revienta bajo sus pies: un anillo de goterones que saltan y caen
#  Pixel (CapaPixel, lienzo grueso) y con la leccion del shader (memoria arboles-magia-filos-epicos): tonos MACIZOS (alfa 1),
#  piezas enteras, y lo que se acaba ENCOGE en vez de apagarse. Lo de detras del cuerpo, en el hijo _atras.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const DUR := 0.95
const OSCURO := Color(0.45, 0.07, 0.04)
const LAVA := Color(0.93, 0.33, 0.07)
const VIVO := Color(1.0, 0.62, 0.15)
const BLANCO := Color(1.0, 0.9, 0.55)

var version: int = 1
var alto: float = 58.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _gotas: Array = []   # {dir: Vector2 (px/s), t0, tam}
var _atras: Node2D


static func crear(padre: Node, pies: Vector2, semilla: int, version_: int = 1, alto_: float = 58.0, espera: float = 0.0) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/geiser_lava.gd").new()
	e.version = version_
	e.alto = alto_
	e._t = -maxf(espera, 0.0)
	e._rng.seed = hash(semilla)
	e.position = pies
	e.z_as_relative = false
	e.z_index = Game.Z_PERSONAJES + 2
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._montar()
	return e


func _montar() -> void:
	_atras = Node2D.new()
	_atras.z_as_relative = false
	_atras.z_index = Game.Z_PERSONAJES - 2
	add_child(_atras)
	_atras.draw.connect(_dibujar_atras)
	CapaPixel.meter(self, true)
	var n: int = 9 if version == 3 else 7
	for i in n:
		var ang: float = -PI * 0.5 + _rng.randf_range(-0.9, 0.9) if version != 3 else -PI * 0.5 + _rng.randf_range(-1.3, 1.3)
		var v: float = _rng.randf_range(70.0, 120.0) if version != 3 else _rng.randf_range(55.0, 95.0)
		_gotas.append({"dir": Vector2.from_angle(ang) * v, "t0": _rng.randf_range(0.25, 0.45) if version != 3 else _rng.randf_range(0.05, 0.2),
			"tam": _rng.randf_range(2.5, 4.5), "atras": _rng.randf() < 0.4})


func _process(delta: float) -> void:
	_t += delta
	if _t >= DUR:
		queue_free()
		return
	if _t < 0.0:
		return
	queue_redraw()
	_atras.queue_redraw()


# 0..1 lo que va de la vida.
func _k() -> float:
	return clampf(_t / DUR, 0.0, 1.0)


# La boca en el suelo: un ovalo que se abre al empezar y se cierra al final (encoge).
func _boca(c: CanvasItem) -> void:
	var k: float = _k()
	var abre: float = clampf(k / 0.12, 0.0, 1.0) * clampf((1.0 - k) / 0.25, 0.0, 1.0)
	if abre <= 0.0:
		return
	var r: float = 13.0 * abre
	_ovalo(c, Vector2.ZERO, r, r * 0.42, OSCURO)
	_ovalo(c, Vector2.ZERO, r * 0.7, r * 0.28, LAVA)


func _ovalo(c: CanvasItem, centro: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx < 0.6 or ry < 0.6:
		return
	var pts := PackedVector2Array()
	for i in 14:
		var a: float = TAU * float(i) / 14.0
		pts.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


# Cuanto sube el chorro (0..1): sale rapido, se sostiene y baja.
func _subida() -> float:
	var k: float = _k()
	if k < 0.1:
		return 0.0
	if k < 0.3:
		return ease((k - 0.1) / 0.2, 0.4)
	if k < 0.55:
		return 1.0
	return clampf(1.0 - (k - 0.55) / 0.3, 0.0, 1.0)


# Un chorro de 'base' a lo largo de 'dir' (unitario), 'largo' px y 'ancho' en la base; capas oscura, lava, viva.
func _chorro(c: CanvasItem, base: Vector2, dir: Vector2, largo: float, ancho: float) -> void:
	if largo < 2.0:
		return
	var lado: Vector2 = dir.orthogonal()
	for capa in [[1.0, OSCURO], [0.68, LAVA], [0.32, VIVO]]:
		var w: float = ancho * float(capa[0])
		var pts := PackedVector2Array([base + lado * w * 0.5, base + dir * largo + lado * w * 0.28,
			base + dir * (largo + w * 0.3), base + dir * largo - lado * w * 0.28, base - lado * w * 0.5])
		c.draw_colored_polygon(pts, capa[1])
	# la cabeza del chorro, un goteron
	c.draw_circle(base + dir * largo, ancho * 0.42, LAVA)
	c.draw_circle(base + dir * largo, ancho * 0.22, BLANCO)


func _gotas_de(c: CanvasItem, atras: bool, desde: Vector2) -> void:
	for g in _gotas:
		if bool(g["atras"]) != atras:
			continue
		var tt: float = _t - float(g["t0"])
		if tt <= 0.0:
			continue
		var p: Vector2 = desde + (g["dir"] as Vector2) * tt + Vector2(0, 260.0) * tt * tt
		if p.y > 2.0:
			continue   # ya ha caido al suelo
		var tam: float = float(g["tam"]) * clampf(1.0 - tt / 0.7, 0.0, 1.0)
		if tam < 1.0:
			continue
		c.draw_circle(p, tam, LAVA)
		c.draw_circle(p - Vector2(0, tam * 0.3), tam * 0.45, VIVO)


func _dibujar_atras() -> void:
	_boca(_atras)
	var s: float = _subida()
	match version:
		2:
			_chorro(_atras, Vector2(0, -2), Vector2(0, -1), alto * 0.9 * s, 10.0)
		3:
			_anillo(_atras, false)
	_gotas_de(_atras, true, Vector2(0, -alto * 0.8) if version == 1 else Vector2(0, -6))


func _draw() -> void:
	var s: float = _subida()
	match version:
		1:
			_chorro(self, Vector2(0, 2), Vector2(0, -1), alto * s, 18.0)
			_gotas_de(self, false, Vector2(0, -alto * s))
		2:
			_chorro(self, Vector2(-9, 1), Vector2(-0.45, -1).normalized(), alto * 0.75 * s, 10.0)
			_chorro(self, Vector2(9, 1), Vector2(0.45, -1).normalized(), alto * 0.75 * s, 10.0)
			_gotas_de(self, false, Vector2(0, -alto * 0.6 * s))
		3:
			_anillo(self, true)
			_gotas_de(self, false, Vector2(0, -4))


# ESTALLIDO: bultos de lava que suben poco alrededor de los pies; los de delante del cuerpo en su capa, los de detras en _atras.
func _anillo(c: CanvasItem, delante: bool) -> void:
	var k: float = _k()
	var sube: float = clampf(k / 0.15, 0.0, 1.0) * clampf((1.0 - k) / 0.45, 0.0, 1.0)
	for i in 5:
		var a: float = TAU * float(i) / 5.0 + 0.3
		var p := Vector2(cos(a) * 19.0, sin(a) * 7.0 + 1.0)
		if (p.y >= 0.0) != delante:
			continue
		_chorro(c, p, Vector2(cos(a) * 0.5, -1).normalized(), 26.0 * sube, 10.0)
