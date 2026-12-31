# ============================================================
#  creador_colores.gd -- (30/12) COMO SE ELIGE EL COLOR de cada pieza en el creador (selector clasico).
#  Tres formas, para que el jefe elija viendolas (MODO):
#   "linea":      un cuadradito con el color al final de la linea de la pieza; abre una paleta flotante.
#   "compartida": se marca una pieza pulsando su nombre y UNA paleta al final de la pagina pinta la marcada.
#   "flechas":    debajo de la pieza, "Color  <  ■  >" que pasa por los colores de la paleta.
#  Lo llama creador_selector.gd. Usa lo del creador: _paleta_de, _fila_colores, _elegir_color, _abrir_picker.
# ============================================================
extends RefCounted

static var MODO: String = "linea"
const AMBAR := Color(0.95, 0.72, 0.36)
const LADO := 30.0


# El cuadradito con el color puesto de la pieza (se repinta solo: el color tambien cambia desde el picker).
static func muestra(cr, pieza: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(LADO + 8, LADO + 8)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Color"
	var c := ColorRect.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 6; c.offset_top = 6; c.offset_right = -6; c.offset_bottom = -6
	b.add_child(c)
	var t := Timer.new()
	t.wait_time = 0.15
	t.autostart = true
	t.timeout.connect(func() -> void: c.color = cr._pj.pieza(pieza)["color"])
	b.add_child(t)
	c.color = cr._pj.pieza(pieza)["color"]
	return b


# "linea": el cuadradito va en la fila; al pulsarlo, la paleta flotante.
static func en_linea(cr, fila: HBoxContainer, pieza: String) -> void:
	var b := muestra(cr, pieza)
	fila.add_child(b)
	b.pressed.connect(func() -> void:
		var pop := PopupPanel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.09, 0.10, 0.13)
		sb.border_color = AMBAR
		sb.set_border_width_all(2)
		sb.set_content_margin_all(10)
		pop.add_theme_stylebox_override("panel", sb)
		cr.add_child(pop)
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(280, 0)
		pop.add_child(v)
		cr._fila_colores(v, pieza)
		for e in cr._muestras.get(pieza, []):
			(e["b"] as Button).pressed.connect(pop.hide)
		MenuScaffold._TPastillasModal.pastilla(v, "Más colores…", func() -> void:
			pop.hide()
			cr._abrir_picker(pieza), false)
		pop.popup_hide.connect(pop.queue_free)
		pop.popup(Rect2i(Vector2i(b.get_screen_position() + Vector2(b.size.x - 300, b.size.y + 4)), Vector2i(300, 10))))


# "flechas": la linea fina de debajo.
static func con_flechas(cr, v: VBoxContainer, pieza: String) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	v.add_child(fila)
	var t := Label.new()
	t.text = "   Color"
	t.add_theme_font_size_override("font_size", 12)
	t.custom_minimum_size = Vector2(96, 0)
	fila.add_child(t)
	var paso := func(d: int) -> void:
		var pal: Array = cr._paleta_de(pieza)
		var actual: Color = cr._pj.pieza(pieza)["color"]
		var i: int = -1
		for k in pal.size():
			if (pal[k] as Color).is_equal_approx(actual):
				i = k
		cr._elegir_color(pieza, pal[posmod(i + d if i >= 0 else 0, pal.size())])
	var izq := Button.new()
	izq.text = "<"
	izq.pressed.connect(func() -> void: paso.call(-1))
	fila.add_child(izq)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(hueco)
	var b := muestra(cr, pieza)
	b.tooltip_text = "Más colores…"
	b.pressed.connect(func() -> void: cr._abrir_picker(pieza))
	fila.add_child(b)
	var hueco2 := Control.new()
	hueco2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(hueco2)
	var der := Button.new()
	der.text = ">"
	der.pressed.connect(func() -> void: paso.call(1))
	fila.add_child(der)


# "compartida": la paleta al final de la pagina, para la pieza marcada.
static func compartida(cr, v: VBoxContainer, titulo: Button, pieza: String) -> void:
	var pal: VBoxContainer = v.get_meta("paleta") if v.has_meta("paleta") else null
	if pal == null:
		pal = VBoxContainer.new()
		pal.add_theme_constant_override("separation", 6)
		v.set_meta("paleta", pal)
		v.add_child(pal)
		_apuntar(cr, v, titulo, pieza)
	v.move_child(pal, -1)   # siempre al final de las lineas
	titulo.pressed.connect(func() -> void: _apuntar(cr, v, titulo, pieza))


static func _apuntar(cr, v: VBoxContainer, titulo: Button, pieza: String) -> void:
	var pal: VBoxContainer = v.get_meta("paleta")
	for h in pal.get_children():
		h.queue_free()
	for b in v.find_children("*", "Button", true, false):
		if b.has_meta("titulo_pieza"):
			(b as Button).add_theme_color_override("font_color", Color.WHITE if b == titulo else AMBAR)
	pal.add_child(HSeparator.new())
	var et := Label.new()
	et.text = "Color de: %s" % titulo.text
	et.add_theme_color_override("font_color", AMBAR)
	pal.add_child(et)
	cr._fila_colores(pal, pieza)
	var mas := HBoxContainer.new()
	mas.alignment = BoxContainer.ALIGNMENT_END
	pal.add_child(mas)
	MenuScaffold._TPastillasModal.pastilla(mas, "Más colores…", func() -> void: cr._abrir_picker(pieza), false)
