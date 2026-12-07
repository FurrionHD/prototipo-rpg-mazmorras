# ============================================================
# LA CORONA DE RUNAS DEL SELLO ARCANO (nodo Nv5 del Pulso menor, 07/12; memoria arboles-magia-pulso-menor).
# El Pulso le pone al enemigo una corona de runas sobre la cabeza (violeta, como el halo del Escudo de luz pero de runas).
#   - CADA GOLPE que reciba, de quien sea (uno por turno: una habilidad de varios golpes es uno), le AÑADE UNA RUNA:
#     aparece de golpe, mas grande y con un destello, y se asienta en su sitio de la corona.
#   - CON LAS 5 la corona se CIERRA: gira y palpita, lista para estallar.
#   - EL SIGUIENTE GOLPE la hace ESTALLAR (estallar): destello, una onda arcana rellena que se abre hasta el radio del
#     estallido y las runas saliendo despedidas mientras se apagan.
# Todo relleno y en pixel (sin lineas): las runas son glifos de 5x5 cuadritos. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const ARCANO := Color(0.66, 0.46, 1.0)        # baston_aire.ARCANO
const ARCANO_CLARO := Color(0.90, 0.84, 1.0)  # baston_aire.ARCANO_CLARO
const MARCAS := 5
const PX := 1.25          # lado de cada cuadrito de una runa
const T_APARECE := 0.3
const T_ESTALLA := 0.65

# Los 5 glifos (5x5; "#" = cuadrito). Uno por sitio de la corona.
const GLIFOS := [
	["..#..", ".###.", "#.#.#", "..#..", "..#.."],
	["#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
	["###..", "#....", "####.", "...#.", "..##."],
	[".###.", "#...#", "#.#.#", "#...#", ".###."],
	["#.#.#", "#.#.#", "#####", "..#..", ".###."],
]

var cuerpo: Rect2 = Rect2(-7, -30, 14, 30)   # el dibujo entero del cuerpo, en local (pies en y = 0)
var radio_estallido: float = 60.0
var marcas: int = 0
var _t: float = 0.0
var _aparece: Array = [-1.0, -1.0, -1.0, -1.0, -1.0]   # tiempo desde que salio cada runa (-1: aun no)
var _cerrada_t: float = -1.0
var _estalla_t: float = -1.0
var _capa: Node2D = null


static func poner(padre: Node, caja: Rect2, radio: float = 60.0) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/corona_runas.gd").new()
	e.cuerpo = caja
	e.radio_estallido = radio
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	return e


func _ready() -> void:
	_capa = Node2D.new()
	_capa.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_capa.material = mat
	add_child(_capa)
	_capa.draw.connect(_dibujar)


# Una marca mas (un golpe). Con la quinta se cierra.
func marcar() -> void:
	if marcas >= MARCAS or _estalla_t >= 0.0:
		return
	_aparece[marcas] = 0.0
	marcas += 1
	if marcas >= MARCAS:
		_cerrada_t = 0.0


# El golpe que la hace estallar: la onda, las runas despedidas y se va sola.
func estallar() -> void:
	if _estalla_t >= 0.0:
		return
	_estalla_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	for i in MARCAS:
		if float(_aparece[i]) >= 0.0:
			_aparece[i] = float(_aparece[i]) + delta
	if _cerrada_t >= 0.0:
		_cerrada_t += delta
	if _estalla_t >= 0.0:
		_estalla_t += delta
		if _estalla_t > T_ESTALLA:
			queue_free()
			return
	_capa.queue_redraw()


func _centro() -> Vector2:
	return Vector2(cuerpo.get_center().x, cuerpo.position.y - 7.0 + sin(_t * 2.0) * 0.8)


func _radio() -> float:
	return maxf(7.0, cuerpo.size.x * 0.55)


func _dibujar() -> void:
	var c: Vector2 = _centro()
	var r: float = _radio()
	if _estalla_t >= 0.0:
		_estallido(c, r)
		return
	var cerrada: bool = _cerrada_t >= 0.0
	var giro: float = _t * 1.6 if cerrada else 0.0
	var late: float = 0.5 + 0.5 * sin(_t * 7.0) if cerrada else 0.0
	# La banda de la corona: tenue mientras se llena; cerrada, mas viva y latiendo.
	_banda(c, r, Color(ARCANO, (0.16 + 0.10 * float(marcas) / MARCAS) if not cerrada else 0.35 + 0.25 * late))
	if cerrada:
		_brillo(c, r * 1.6, Color(ARCANO, 0.12 + 0.12 * late))
	# Las runas, de atras a delante (las de detras de la cabeza, mas apagadas).
	var orden: Array = []
	for i in MARCAS:
		var ang: float = -PI * 0.5 + TAU * float(i) / MARCAS + giro
		orden.append([sin(ang), i, ang])
	orden.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for o in orden:
		var i: int = int(o[1])
		var ang: float = float(o[2])
		var p: Vector2 = c + Vector2(cos(ang) * r, sin(ang) * r * 0.35)
		var delante: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(ang))
		var ta: float = float(_aparece[i])
		if ta < 0.0:
			_glifo(p, i, 1.0, Color(ARCANO, 0.10 * delante))   # el hueco: la runa que falta, apenas insinuada
			continue
		var k: float = clampf(ta / T_APARECE, 0.0, 1.0)
		var escala: float = lerpf(1.7, 1.0, k * k)
		var col: Color = ARCANO_CLARO.lerp(ARCANO, k)
		col.a = (0.95 if not cerrada else 0.8 + 0.2 * late) * delante
		_glifo(p, i, escala, col)
		if k < 1.0:
			_brillo(p, 7.0, Color(ARCANO_CLARO, 0.6 * (1.0 - k)))


func _estallido(c: Vector2, r: float) -> void:
	var k: float = clampf(_estalla_t / T_ESTALLA, 0.0, 1.0)
	var sale: float = 1.0 - pow(1.0 - k, 3.0)
	# El destello del principio.
	_brillo(c, r * 2.2, Color(ARCANO_CLARO, 0.9 * maxf(0.0, 1.0 - k * 3.0)))
	# La onda: un anillo relleno que se abre hasta el radio del estallido, a ras de los pies.
	var pies: Vector2 = Vector2(cuerpo.get_center().x, cuerpo.end.y)
	_onda(pies, maxf(4.0, radio_estallido * sale), Color(ARCANO, 0.55 * (1.0 - k)))
	# Las runas despedidas hacia fuera, girando y apagandose.
	for i in MARCAS:
		var ang: float = -PI * 0.5 + TAU * float(i) / MARCAS + _t * 1.6
		var dir := Vector2(cos(ang), sin(ang) * 0.6 - 0.4)
		var p: Vector2 = c + Vector2(cos(ang) * r, sin(ang) * r * 0.35) + dir * 34.0 * sale
		_glifo(p, i, 1.0 + 0.4 * k, Color(ARCANO_CLARO.lerp(ARCANO, k), 1.0 - k))


# UNA RUNA: su glifo de 5x5 cuadritos, centrado en p.
func _glifo(p: Vector2, i: int, escala: float, col: Color) -> void:
	var g: Array = GLIFOS[i % GLIFOS.size()]
	var lado: float = PX * escala
	var o: Vector2 = p - Vector2(2.5, 2.5) * lado
	for y in g.size():
		var fila: String = g[y]
		for x in fila.length():
			if fila[x] == "#":
				_capa.draw_rect(Rect2(o + Vector2(x, y) * lado, Vector2(lado, lado)), col)


# LA BANDA de la corona: un anillo relleno aplastado (como el halo del Escudo de luz).
func _banda(c: Vector2, r: float, col: Color) -> void:
	_anillo(c, r * 1.15, r * 0.85, 0.35, col)


# LA ONDA del estallido, en el suelo: anillo relleno mas aplastado, con el borde de fuera mas vivo.
func _onda(c: Vector2, r: float, col: Color) -> void:
	_anillo(c, r, r * 0.7, 0.5, col)


func _anillo(c: Vector2, r_fuera: float, r_dentro: float, aplasta: float, col: Color) -> void:
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	var n: int = 24
	for i in n + 1:
		var ang: float = TAU * float(i) / float(n)
		var dv := Vector2(cos(ang), sin(ang) * aplasta)
		pv.append_array([c + dv * r_fuera, c + dv * r_dentro])
		pc.append_array([Color(col, col.a), Color(col, 0.0)])
	for i in n:
		var k: int = i * 2
		pi.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	RenderingServer.canvas_item_add_triangle_array(_capa.get_canvas_item(), pi, pv, pc)


func _brillo(c: Vector2, r: float, col: Color) -> void:
	BarridoAire.brillo(_capa, c, r, col)
