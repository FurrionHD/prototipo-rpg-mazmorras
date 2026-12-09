# ============================================================
# LA CORONA DE RUNAS DEL SELLO ARCANO (nodo Nv5 del Pulso menor, 07/12; memoria arboles-magia-pulso-menor).
# El Pulso le pone al enemigo una corona de runas sobre la cabeza (violeta, como el halo del Escudo de luz pero de runas).
#   - CADA GOLPE que reciba, de quien sea (uno por turno: una habilidad de varios golpes es uno), le AÑADE UNA RUNA:
#     aparece de golpe, mas grande y con un destello. Las que haya se reparten SIEMPRE POR IGUAL en el circulo (el jefe,
#     07/12: una arriba, dos enfrentadas, tres en triangulo, cuatro en cuadrado...): al salir una, las otras se deslizan.
#   - GIRA SIEMPRE, despacio mientras se llena (el jefe, 07/12); CON LAS 5 se CIERRA: gira mas deprisa y palpita, lista
#     para estallar.
#   - EL SIGUIENTE GOLPE la hace ESTALLAR (estallar): destello, una onda arcana rellena que se abre hasta el radio del
#     estallido y las runas saliendo despedidas mientras se apagan.
# Todo relleno y en pixel (sin lineas): las runas son glifos de 5x5 cuadritos. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const ARCANO := Color(0.66, 0.46, 1.0)        # baston_aire.ARCANO
const ARCANO_CLARO := Color(0.90, 0.84, 1.0)  # baston_aire.ARCANO_CLARO
const MARCAS := 5
const PX := 2.0           # lado de cada cuadrito de una runa (pixel gordo: se lee de lejos)
const T_APARECE := 0.3
const T_ESTALLA := 0.65
const GIRO_LENTO := 0.7    # rad/s mientras se llena
const APLASTA := 0.5       # lo aplastado del circulo (visto desde arriba): con menos, las de delante y detras se montaban
const GIRO_CERRADA := 1.8  # rad/s con las 5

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
var _giro: float = 0.0     # el angulo acumulado (asi al cerrarse acelera sin saltar)
var _sitio: Array = [0.0, 0.0, 0.0, 0.0, 0.0]   # angulo de cada runa en el circulo (se desliza hacia el reparto por igual)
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
	_sitio[marcas] = TAU * float(marcas) / float(marcas + 1)   # la nueva sale en su sitio; las otras se recolocan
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
	_giro += delta * (GIRO_CERRADA if _cerrada_t >= 0.0 else GIRO_LENTO)
	for k in marcas:
		_sitio[k] = lerp_angle(float(_sitio[k]), TAU * float(k) / float(marcas), 1.0 - exp(-8.0 * delta))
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
	return Vector2(cuerpo.get_center().x, cuerpo.position.y - 10.0 + sin(_t * 2.0) * 0.8)


func _radio() -> float:
	return maxf(12.0, cuerpo.size.x * 0.6)


func _dibujar() -> void:
	var c: Vector2 = _centro()
	var r: float = _radio()
	if _estalla_t >= 0.0:
		_estallido(c, r)
		return
	var cerrada: bool = _cerrada_t >= 0.0
	var giro: float = _giro
	var late: float = 0.5 + 0.5 * sin(_t * 7.0) if cerrada else 0.0
	# (07/12, el jefe) SIN BANDA que las una: cada runa suelta y bien definida. Cerrada, solo un brillo tenue que late.
	if cerrada:
		_brillo(c, r * 1.4, Color(ARCANO, 0.06 + 0.06 * late))
	# Las runas, de atras a delante (las de detras de la cabeza, mas apagadas).
	var orden: Array = []
	for i in marcas:
		var ang: float = -PI * 0.5 + float(_sitio[i]) + giro
		orden.append([sin(ang), i, ang])
	orden.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for o in orden:
		var i: int = int(o[1])
		var ang: float = float(o[2])
		var p: Vector2 = c + Vector2(cos(ang) * r, sin(ang) * r * APLASTA)
		var delante: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(ang))
		var ta: float = float(_aparece[i])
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
		var ang: float = -PI * 0.5 + float(_sitio[i]) + _giro
		var dir := Vector2(cos(ang), sin(ang) * 0.6 - 0.4)
		var p: Vector2 = c + Vector2(cos(ang) * r, sin(ang) * r * APLASTA) + dir * 34.0 * sale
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
