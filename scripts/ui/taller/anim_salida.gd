# ============================================================
#  anim_salida.gd  (sin class_name: por preload)  --  LO QUE SALE DE REFINAR, COCINAR O MEZCLAR (15/12).
#  Aqui no hay sorpresa (la calidad ya se sabe), asi que nada de escena: las piezas caen una a una en medio del taller, con
#  cuantas son y su calidad, y se van solas. NO TAPA NADA: los clics pasan a traves y se puede refinar otra vez en el acto
#  (la nueva quita la anterior). La escena grande es solo para crear una pieza: anim_crear.gd.
#      AnimSalida.lanzar(t._root, item, n, "Calidad: normal", "taller_prep_fundir", "taller_cae_metal")
#  DOS SONIDOS: primero el trabajo (sin dibujo, PREPARA segundos) y luego un golpe por pieza, justo al posarse.
#  UN CLIC LA SALTA (y ademas hace lo suyo en el menu): el primero corta el trabajo y caen las piezas; otro, la quita.
# ============================================================
extends Control

const LADO := 80.0                   # cada pieza
const PASO := 66.0                   # de una a la siguiente
const MAX_PIEZAS := 5                # las demas las dice el numero
const CADA := 0.11                   # cada cuanto cae una
const CAE := 0.16
const PREPARA := 0.7                 # se oye el trabajo antes de que caiga la primera (los taller_prep_* duran 0,88)
const SALE := 0.04                   # la primera
const DURA := 1.9
const SE_VA := 0.3
const BANDA := 190.0

var _item: Resource = null
var _n: int = 1
var _color := Color.WHITE
var _t: float = -PREPARA             # negativo = aun se esta haciendo
var _prepara: String = ""
var _cae: String = ""                # el sonido de cada pieza al posarse
var _posadas: int = 0
var _textos: VBoxContainer


static func lanzar(padre: Control, item: Resource, n: int, detalle: String, prepara: String, cae: String) -> Control:
	if padre == null or item == null or n <= 0:
		return null
	for h in padre.get_children():
		if h.has_meta(&"anim_salida"):
			h.queue_free()
	var a: Control = new()
	a.set_meta(&"anim_salida", true)
	a._item = item
	a._n = n
	a._cae = cae
	a._prepara = prepara
	a._color = IconoItem.color_escala(item)
	a._montar(padre, detalle)
	Sonido.menus.pedir(prepara)
	return a


func _montar(padre: Control, detalle: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2500
	modulate.a = 0.0
	padre.add_child(self)
	_textos = VBoxContainer.new()
	_textos.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_textos.offset_top = 22
	_textos.add_theme_constant_override("separation", 2)
	_textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_textos)
	_linea("%d × %s" % [_n, _nombre()], 24, _color.lerp(Color.WHITE, 0.35))
	_linea(detalle, 16, Color(0.82, 0.86, 0.94))


func _nombre() -> String:
	if _item is MaterialItem:
		return (_item as MaterialItem).data.nombre
	return str(_item.get("nombre"))


func _linea(txt: String, tam: int, col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	_textos.add_child(l)


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if _t < 0.0:
		Sonido.menus.callar(_prepara)
		_t = 0.0
	else:
		queue_free()


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	if _t >= DURA or not is_visible_in_tree():
		queue_free()
		return
	if _t < 0.0:
		return
	if _posadas < mini(_n, MAX_PIEZAS) and _desde_posada(_posadas) >= 0.0:
		_posadas += 1
		Sonido.menus.pedir(_cae)
	modulate.a = ceilf(clampf((DURA - _t) / SE_VA, 0.0, 1.0) * 4.0) / 4.0   # se va por pasos
	queue_redraw()


# Segundos desde que la pieza i toco la mesa (negativo = aun cae). De aqui salen el sonido, el bote y la estrellita.
func _desde_posada(i: int) -> float:
	return _t - SALE - float(i) * CADA - CAE


func _draw() -> void:
	var c: Vector2 = (size * 0.5).floor()
	var abre: float = ceilf(clampf(_t / 0.1, 0.0, 1.0) * 3.0) / 3.0
	for i in 4:   # la banda oscura de detras, con los bordes deshechos por escalones
		var alto: float = (BANDA + float(i) * 12.0) * abre
		draw_rect(Rect2(0, c.y - alto * 0.5, size.x, alto), Color(0.02, 0.02, 0.04, 0.34))
	var cuantas: int = mini(_n, MAX_PIEZAS)
	for i in cuantas:
		var u: float = _desde_posada(i) / CAE + 1.0
		if u <= 0.0:
			continue
		u = minf(u, 1.0)
		var x: float = c.x + (float(i) - float(cuantas - 1) * 0.5) * PASO
		var bota: float = sin(clampf(_desde_posada(i) / 0.14, 0.0, 1.0) * PI) * 6.0
		var p := Vector2(x, c.y - 34.0 - (1.0 - u * u) * 70.0 - bota).round()
		IconoItem.pintar(self, p, LADO, _item, true)
		_destello(Vector2(x + 20.0, c.y - 58.0), _desde_posada(i))


# Una estrellita al posarse, del color del material.
func _destello(p: Vector2, e: float) -> void:
	if e < 0.0 or e > 0.4:
		return
	var brazo: int = int(sin(e / 0.4 * PI) * 3.6)
	var px := Vector2(3, 3)
	draw_rect(Rect2(p, px), Color.WHITE)
	for b in range(1, brazo + 1):
		for d in [Vector2(b, 0), Vector2(-b, 0), Vector2(0, b), Vector2(0, -b)]:
			draw_rect(Rect2(p + d * 3.0, px), _color.lerp(Color.WHITE, 0.6 if b == 1 else 0.2))
