# ============================================================
# EL ESTALLIDO DE LOS MANTOS al acabarse (11/12; nodos_mantos.final, filo_final 6). Alrededor del portador, hasta RADIO.
# Dos versiones por elemento (la lamina tools/lamina_mantos):
#   FUEGO  1 Anillo de fuego (un aro de llamas que se abre por el suelo)   2 Llamarada (columnas de fuego que suben alrededor)
#   RAYO   1 Descarga (rayos del portador a cada enemigo de dentro)         2 Aro de rayo (un aro en zigzag que se abre)
#   AGUA   1 Ola (una ola con su espuma que se abre y empuja)              2 Geiser (un chorro que sube y cae en gotas)
# En la capa de pixel. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const RADIO := 60.0
const DUR := 0.85
const K := 0.5   # el suelo achatado

var elem: int = Elementos.Elemento.FUEGO
var version: int = 1
var objetivos: Array = []   # puntos (relativos) de los enemigos de dentro: la Descarga va a ellos
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()


static func crear(padre: Node, sitio: Vector2, elem_: int, version_: int, objetivos_: Array = [], semilla: int = 0) -> Node2D:
	var n = load("res://scripts/fx/manto_estalla.gd").new()
	n.elem = elem_
	n.version = version_
	n.objetivos = objetivos_
	n.position = sitio
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES + 20
	n._rng.seed = semilla
	padre.add_child(n)
	CapaPixel.meter(n, true)
	return n


func _process(delta: float) -> void:
	_t += delta
	if _t >= DUR:
		queue_free()
		return
	queue_redraw()


func _tonos() -> Array:   # claro, medio, oscuro, brillo
	match elem:
		Elementos.Elemento.RAYO:
			return [Color(1.0, 0.97, 0.6), Color(0.95, 0.8, 0.2), Color(0.55, 0.45, 0.1), Color(0.85, 0.97, 1.0)]
		Elementos.Elemento.AGUA:
			return [Color(0.55, 0.85, 1.0), Color(0.2, 0.55, 0.85), Color(0.07, 0.25, 0.5), Color(0.95, 1.0, 1.0)]
	return [Color(1.0, 0.85, 0.35), Color(1.0, 0.5, 0.1), Color(0.7, 0.15, 0.05), Color(1.0, 0.97, 0.75)]


func _draw() -> void:
	var u: float = _t / DUR
	var t: Array = _tonos()
	# el fogonazo en el portador, comun a todas
	if u < 0.3:
		draw_circle(Vector2.ZERO, 6.0 + 26.0 * u, Color(t[3], 0.8 * (1.0 - u / 0.3)))
	match [elem, version]:
		[Elementos.Elemento.FUEGO, 1]: _anillo_fuego(u, t)
		[Elementos.Elemento.FUEGO, 2]: _llamarada(u, t)
		[Elementos.Elemento.RAYO, 1]: _descarga(u, t)
		[Elementos.Elemento.RAYO, 2]: _aro_rayo(u, t)
		[Elementos.Elemento.AGUA, 1]: _ola(u, t)
		[Elementos.Elemento.AGUA, 2]: _geiser(u, t)


func _suelo(a: float, r: float) -> Vector2:
	return Vector2(cos(a) * r, sin(a) * r * K)


func _aro(r: float, col: Color, ancho: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		pts.append(_suelo(TAU * i / 40.0, r))
	draw_polyline(pts, col, ancho)


# FUEGO 1: un aro de llamas que se abre por el suelo hasta RADIO; las de delante, mas altas.
func _anillo_fuego(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 2.0))
	var vive: float = 1.0 - smoothstep(0.6, 1.0, u)
	if vive < 0.06:
		return
	_aro(r, Color(t[2], 0.5 * vive), 3.0)
	for i in 28:
		var a: float = TAU * i / 28.0
		var p: Vector2 = _suelo(a, r)
		var alto: float = (9.0 + 5.0 * sin(_t * 18.0 + i * 1.7)) * vive * (0.8 + 0.4 * (0.5 + 0.5 * sin(a)))
		var ancho: float = 3.5
		draw_colored_polygon(PackedVector2Array([p + Vector2(-ancho, 0), p + Vector2(ancho, 0), p + Vector2(0, -alto)]), Color(t[1], vive))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-ancho * 0.5, 0), p + Vector2(ancho * 0.5, 0), p + Vector2(0, -alto * 0.6)]), Color(t[0], vive))


# FUEGO 2: columnas de fuego que suben alrededor (en dos anillos) y se deshacen en ascuas.
func _llamarada(u: float, t: Array) -> void:
	for i in 10:
		var a: float = TAU * i / 10.0 + (0.3 if i % 2 else 0.0)
		var r: float = RADIO * (0.45 if i % 2 else 0.85)
		var p: Vector2 = _suelo(a, r)
		var d: float = 0.08 * (i % 3)
		var k: float = clampf((u - d) / 0.55, 0.0, 1.0)
		if k <= 0.0:
			continue
		var alto: float = 34.0 * sin(PI * minf(k, 1.0))
		var vive: float = 1.0 - smoothstep(0.7, 1.0, k)
		if alto < 2.0 or vive < 0.06:
			continue
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(5, 0), p + Vector2(2, -alto), p + Vector2(-2, -alto * 0.9)]), Color(t[1], vive))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, 0), p + Vector2(2.5, 0), p + Vector2(0, -alto * 0.7)]), Color(t[0], vive))
		for j in 3:   # ascuas que suben
			var q: Vector2 = p + Vector2(sin(_t * 7.0 + i + j) * 4.0, -alto - 6.0 * j - 20.0 * k)
			draw_rect(Rect2(q, Vector2(2, 2)), Color(t[0], vive * 0.8))


# RAYO 1: un rayo del portador a cada enemigo de dentro (y a puntos sueltos si no hay), que parpadea.
func _descarga(u: float, t: Array) -> void:
	var dest: Array = objetivos if not objetivos.is_empty() else [_suelo(0.3, RADIO), _suelo(2.4, RADIO * 0.8), _suelo(4.2, RADIO)]
	var vive: float = 1.0 - smoothstep(0.55, 1.0, u)
	var parpadeo: bool = int(_t * 30.0) % 3 != 0
	if not parpadeo:
		return
	for k in dest.size():
		var fin: Vector2 = dest[k]
		var pts := PackedVector2Array([Vector2.ZERO + Vector2(0, -12)])
		var n: int = 6
		var perp: Vector2 = (fin - pts[0]).orthogonal().normalized()
		for j in range(1, n):
			pts.append(pts[0].lerp(fin, float(j) / n) + perp * _rng.randf_range(-7.0, 7.0))
		pts.append(fin)
		draw_polyline(pts, Color(t[1], vive), 4.0)
		draw_polyline(pts, Color(t[3], vive), 2.0)
		draw_circle(fin, 5.0 * vive, Color(t[0], vive))


# RAYO 2: un aro en zigzag que se abre por el suelo, con chispas que saltan de el.
func _aro_rayo(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 2.0))
	var vive: float = 1.0 - smoothstep(0.6, 1.0, u)
	var pts := PackedVector2Array()
	for i in 41:
		var a: float = TAU * i / 40.0
		var rr: float = r + (4.0 if i % 2 == 0 else -4.0) * (0.6 + 0.4 * sin(_t * 40.0 + i))
		pts.append(_suelo(a, rr))
	draw_polyline(pts, Color(t[1], vive), 4.0)
	draw_polyline(pts, Color(t[3], vive), 1.5)
	for i in 8:
		var a: float = TAU * i / 8.0 + _t * 3.0
		var p: Vector2 = _suelo(a, r)
		draw_line(p, p + Vector2(cos(a) * 6.0, -6.0 - 4.0 * sin(_t * 30.0 + i)), Color(t[0], vive), 2.0)


# AGUA 1: una ola que se abre por el suelo: banda de agua con su cresta de espuma, y gotas por delante.
func _ola(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 1.6))
	var vive: float = 1.0 - smoothstep(0.65, 1.0, u)
	if vive < 0.06 or r < 8.0:
		return
	for i in 36:
		var a: float = TAU * i / 36.0
		var p: Vector2 = _suelo(a, r)
		var alto: float = (8.0 + 3.0 * sin(i * 1.3 + _t * 10.0)) * vive
		draw_colored_polygon(PackedVector2Array([_suelo(a - 0.1, r - 6.0), _suelo(a + 0.1, r - 6.0), p + Vector2(4, -alto),
			p + Vector2(-4, -alto)]), Color(t[1], vive))
		draw_rect(Rect2(p + Vector2(-3, -alto - 1.5), Vector2(6, 3)), Color(t[3], vive))
		if i % 4 == 0:
			draw_rect(Rect2(p + Vector2(cos(a) * 6.0, -alto - 6.0), Vector2(2, 2)), Color(t[0], vive))


# AGUA 2: un chorro que sube del portador y cae alrededor en gotas, con un charco que se abre.
func _geiser(u: float, t: Array) -> void:
	var sube: float = sin(PI * clampf(u / 0.6, 0.0, 1.0))
	if u < 0.6:
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(4, -60.0 * sube), Vector2(-4, -60.0 * sube)]), t[1])
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(1, -56.0 * sube), Vector2(-1, -56.0 * sube)]), t[0])
	var k: float = clampf((u - 0.25) / 0.75, 0.0, 1.0)
	var vive: float = 1.0 - smoothstep(0.75, 1.0, u)
	for i in 16:
		var a: float = TAU * i / 16.0
		var fin: Vector2 = _suelo(a, RADIO * (0.6 + 0.4 * (i % 2)))
		var p: Vector2 = Vector2(0, -50).lerp(fin, k) + Vector2(0, -40.0 * sin(PI * k))
		draw_circle(p, 2.5, Color(t[0], vive))
	_aro(RADIO * k, Color(t[3], 0.6 * vive), 2.0)
