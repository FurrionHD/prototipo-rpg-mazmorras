# ============================================================
# LA NOTA DE LAS RUINAS, LEIDA EN PANTALLA (10/12): un pergamino en el centro con el acertijo. No para el juego (se puede
# andar con ella abierta); se cierra con F otra vez, con Esc o al alejarte de la nota. Sin class_name: por preload.
# ============================================================
extends CanvasLayer

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const LEJOS := 110.0
const NOMBRE := "NotaRuinas"

var _de: Node2D


static func abrir(de: Node2D, texto: String) -> void:
	var raiz: Node = de.get_tree().root
	var ya: Node = raiz.get_node_or_null(NOMBRE)
	if ya != null:
		ya.queue_free()   # F otra vez: se cierra
		if ya.get("_de") == de:
			return
	var n = (load("res://scripts/ui/nota_ruinas.gd") as Script).new()
	n.name = NOMBRE
	n._de = de
	raiz.add_child(n)
	n._montar(texto)


static func cerrar(arbol: SceneTree) -> void:
	if arbol == null:
		return
	var ya: Node = arbol.root.get_node_or_null(NOMBRE)
	if ya != null:
		ya.queue_free()


func _montar(texto: String) -> void:
	layer = 40
	var caja := CenterContainer.new()
	caja.set_anchors_preset(Control.PRESET_FULL_RECT)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caja)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.80, 0.64)        # el papel (la rampa PAPEL de la nota)
	sb.border_color = Color(0.43, 0.35, 0.23)
	sb.set_border_width_all(2)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", HudEstilo.a_pixel(sb))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var txt := Label.new()
	txt.text = texto
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(300, 0)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt.add_theme_color_override("font_color", Color(0.22, 0.15, 0.08))
	txt.add_theme_font_size_override("font_size", 14)
	col.add_child(txt)
	var pie := Label.new()
	pie.text = "(F o Esc para cerrar)"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie.add_theme_color_override("font_color", Color(0.43, 0.35, 0.23))
	pie.add_theme_font_size_override("font_size", 10)
	col.add_child(pie)


func _process(_d: float) -> void:
	var j: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_de) or not _de.is_visible_in_tree() \
			or (j != null and j.global_position.distance_to(_de.global_position) > LEJOS):
		queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
