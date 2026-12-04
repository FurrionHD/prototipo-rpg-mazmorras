# ============================================================
#  aviso_pisos.gd  (CanvasLayer creada por codigo desde pisos_abiertos.avisar)
#  EL DERRUMBE: la escalera que baja a los pisos que todavia no estan abiertos (04/12, la beta). Dos frases y un boton, en la misma
#  tarjeta que la pregunta de la pelea ajena (pregunta_pelea.gd). Se cierra con el boton, Escape o la tecla de actuar.
# ============================================================
extends CanvasLayer
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const _Pisos := preload("res://scripts/world/pisos_abiertos.gd")

const AMBAR := Color(0.95, 0.72, 0.36)

var _desde_ms: int = 0


func _ready() -> void:
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("aviso_pisos")
	_desde_ms = Time.get_ticks_msec()
	var raiz := CenterContainer.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(raiz)
	var caja := PanelContainer.new()
	caja.custom_minimum_size = Vector2(460, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.75)
	sb.border_color = Color(0, 0, 0, 0.9)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	caja.add_theme_stylebox_override("panel", HudEstilo.a_pixel(sb, true))
	raiz.add_child(caja)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	caja.add_child(vb)
	vb.add_child(_texto("El techo se ha venido abajo", 18, AMBAR))
	vb.add_child(_texto("La bajada al piso %d está sepultada. Los mineros ya han venido a verla, han silbado muy despacio y han dicho que esto lleva su tiempo." % (_Pisos.ULTIMO + 1), 14, Color(0.88, 0.88, 0.9)))
	vb.add_child(_texto("Los pisos de más abajo aún no están desbloqueados.", 13, Color(0.7, 0.7, 0.74)))
	var b := Button.new()
	b.text = "Entendido"
	b.custom_minimum_size = Vector2(130, MenuScaffold._TRejillas.ALTO_BOTON)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cerrar)
	vb.add_child(b)
	Game.menus_juego.abrir_menu(self)


func _texto(t: String, tam: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	return l


# Si me embisten con el cartel delante, fuera.
func _process(_delta: float) -> void:
	if Game._active_layer != null:
		cerrar()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or Time.get_ticks_msec() - _desde_ms < 200:
		return
	if (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_F, KEY_SPACE, KEY_ENTER]:
		cerrar()
		get_viewport().set_input_as_handled()


func cerrar() -> void:
	if is_queued_for_deletion():
		return
	Game.menus_juego.cerrar_menu(self)
	queue_free()
