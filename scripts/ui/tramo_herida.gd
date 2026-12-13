# ============================================================
#  tramo_herida.gd -- LA HERIDA DEL VACIO EN LA BARRA DE VIDA (13/12, el jefe: "la mitica herida; lo marcamos con un aspecto
#  nuevo en la barra"). El trozo de vida maxima que se ha comido el Vacio: una grieta que entra por el FINAL de la barra (los
#  escudos van por la izquierda: no se pisan). Negro con estrellitas como el vacio de la brecha, el labio roto en violeta
#  azulado, grietas finas que se meten en lo sano y, de vez en cuando, un gusanito que cruza. La cura no pasa de ahi.
#  La barra sigue midiendo la vida maxima ENTERA (sin herida): 'maximo' es esa. Es hijo de la ProgressBar, de su tamaño.
#  Sin class_name: se usa por preload.
# ============================================================
extends Control

const NOMBRE := "TramoHerida"
const VACIO := Color(0.04, 0.015, 0.09)
const HONDO := Color(0.1, 0.05, 0.2)          # junto al labio, aun llega algo de luz
const LABIO := Color(0.47, 0.42, 1.0)
const LABIO_OSC := Color(0.24, 0.16, 0.55)
const ESTRELLA := Color(0.62, 0.72, 1.0)
const GUSANO := Color(0.34, 0.2, 0.62)
const CRECE_VEL := 0.35                       # lo que tarda en abrirse un trozo nuevo (s)
const GUSANO_CADA := 4.5

var _parte: float = 0.0       # 0..1 de la barra que se ha comido
var _vista: float = 0.0       # la que se esta viendo (se abre y se cierra, no salta)
var _desde: float = 0.0
var _t_cambio: float = -10.0
var _reloj: float = 0.0


static func poner(barra: ProgressBar, herida: float, maximo: float) -> void:
	var t: Control = barra.get_node_or_null(NOMBRE)
	var parte: float = clampf(herida / maxf(maximo, 1.0), 0.0, 1.0)
	if t == null:
		if parte <= 0.0:
			return
		t = load("res://scripts/ui/tramo_herida.gd").new()
		t.name = NOMBRE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		barra.add_child(t)
		barra.move_child(t, 0)   # debajo del numero
	if not is_equal_approx(t._parte, parte):
		t._desde = t._vista
		t._parte = parte
		t._t_cambio = t._reloj
		t.set_process(true)


# La misma, quieta, para quien pinta su barra a mano (la tarjeta de «¿a quién?» del inventario).
static func pintar_en(ci: CanvasItem, r: Rect2, parte: float) -> void:
	if parte <= 0.0:
		return
	var x: float = floorf(r.end.x - r.size.x * parte)
	ci.draw_rect(Rect2(x, r.position.y, r.end.x - x, r.size.y), VACIO)
	for y in int(r.size.y):
		ci.draw_rect(Rect2(x - float(_diente(y)), r.position.y + y, float(_diente(y)) + 1.0, 1.0), VACIO)
		ci.draw_rect(Rect2(x - float(_diente(y)), r.position.y + y, 1.0, 1.0), LABIO)


func _process(d: float) -> void:
	_reloj += d
	var u: float = clampf((_reloj - _t_cambio) / CRECE_VEL, 0.0, 1.0)
	_vista = lerpf(_desde, _parte, 1.0 - pow(1.0 - u, 3.0))
	if _parte <= 0.0 and u >= 1.0:
		set_process(false)
	queue_redraw()


static func _azar(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


# El labio: dientes rectos (como la raja del cielo), no ondas. Cuanto se mete en lo sano la fila 'y'.
static func _diente(y: int) -> int:
	var k: int = y / 3
	var a: float = _azar(k * 7 + 3) * 4.0 if k % 2 == 0 else 0.0
	var b: float = _azar((k + 1) * 7 + 3) * 4.0 if (k + 1) % 2 == 0 else 0.0
	return roundi(lerpf(a, b, float(y % 3) / 3.0))


func _draw() -> void:
	if _vista <= 0.001:
		return
	var sb: StyleBox = (get_parent() as Control).get_theme_stylebox("fill") if get_parent() is Control else null
	var m: float = 2.0 if sb != null and sb.get("forma") == 1 else 0.0   # como TramoEscudo._margen
	var w: float = size.x - m * 2.0
	var h: int = int(size.y - m * 2.0)
	var fin: float = m + w
	var x0: float = floorf(fin - w * _vista)
	var t: float = _reloj
	var brillo: float = clampf(1.0 - (t - _t_cambio) / 0.6, 0.0, 1.0)   # recien abierta, el labio quema
	for y in h:
		var x: float = maxf(x0 - float(_diente(y)), m)
		draw_rect(Rect2(x, m + y, fin - x, 1.0), VACIO)
		draw_rect(Rect2(x, m + y, minf(5.0, fin - x), 1.0), HONDO)
		_px(x + 1.0, m + y, LABIO_OSC, fin)
		_px(x, m + y, LABIO.lerp(Color.WHITE, brillo * 0.8), fin)
	_grietas(x0, m, h)
	# las estrellas: fijas a la barra (no se mueven cuando la herida crece)
	for i in int(w / 4.0):
		var sx: float = floorf(m + _azar(i + 11) * w)
		var sy: float = m + floorf(_azar(i + 71) * h)
		if sx > x0 + 3.0 and sin(t * (1.5 + _azar(i) * 2.5) + i) > 0.1:
			_px(sx, sy, Color(ESTRELLA, 0.9), fin)
	if h >= 8:
		_gusanito(x0 + 3.0, fin, m, h, t)


# Grietas finas desde el labio hacia lo sano: un pixel de ancho, con quiebros secos.
func _grietas(x0: float, m: float, h: int) -> void:
	for k in (3 if h >= 10 else 2):
		var x: float = x0 - 3.0
		var y: float = m + floorf((float(k) + 0.5) / (3.0 if h >= 10 else 2.0) * h)
		var largo: int = 4 + int(_azar(k * 5 + 1) * 6.0)
		for i in largo:
			if x < m:
				break
			_px(x, y, LABIO_OSC.lerp(VACIO, 0.35) if i < largo - 2 else LABIO_OSC, x + 2.0)
			x -= 1.0
			if i % 2 == 1:
				y = clampf(y + (1.0 if _azar(k * 31 + i) > 0.5 else -1.0), m, m + h - 1.0)


# De vez en cuando, algo cruza por dentro (como los gusanos del fondo de las brechas).
func _gusanito(desde: float, fin: float, m: float, h: int, t: float) -> void:
	if fin - desde < 14.0:
		return
	var u: float = fposmod(t, GUSANO_CADA) / 2.2
	if u >= 1.0:
		return
	var vuelta: int = int(t / GUSANO_CADA)
	var dir: float = 1.0 if vuelta % 2 == 0 else -1.0
	var ancho: float = fin - desde
	var cab: float = (u if dir > 0.0 else 1.0 - u) * (ancho + 12.0) - 6.0
	var medio: float = m + h * (0.35 + 0.3 * _azar(vuelta))
	for i in 8:
		var x: float = desde + floorf(cab - dir * float(i))
		var y: float = floorf(medio + sin(t * 7.0 - i * 0.9) * minf(h * 0.18, 2.0))
		if x < desde or x >= fin:
			continue
		_px(x, y, GUSANO.lightened(0.15) if i == 0 else GUSANO, fin)
		if i < 6:
			_px(x, y + 1.0, GUSANO.darkened(0.35), fin)
		if i == 1:
			_px(x, y, ESTRELLA, fin)   # el ojo


func _px(x: float, y: float, col: Color, tope: float) -> void:
	if x < tope:
		draw_rect(Rect2(x, y, 1.0, 1.0), col)
