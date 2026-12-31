# ============================================================
#  creador_selector.gd -- (30/12) EL SELECTOR CLASICO del creador de personaje.
#
#  Una linea por pieza:   Pelo   ◀  Trenza  ▶   ▾
#  Las flechas pasan al modelo anterior / siguiente (y dan la vuelta); el ▾ despliega una rejilla con cada
#  modelo DIBUJADO en el propio muñeco (miniaturas de verdad, con las capas horneadas), y se elige clicando.
#  Sin rejilla (REJILLA = false) queda solo la linea de flechas.
#
#  Lo llama CreadorPersonaje._bloque_pieza (el creador ya pasa de 800 lineas: aqui va todo lo nuevo).
# ============================================================
extends RefCounted

static var REJILLA: bool = true     # (30/12, el jefe: "con rejilla") false = solo la linea de flechas
const OCULTAS := ["gorro"]          # (30/12) aun no esta en el horno nuevo: no se ofrece
const AMBAR := Color(0.95, 0.72, 0.36)
const _TColores = preload("res://scripts/ui/creador_colores.gd")
const LADO_MINI := Vector2(84, 96)
const DE_CARA := ["cara", "boca", "pelo", "gorro", "barba"]   # las miniaturas de estas, de la cabeza


# Las opciones de una pieza: [{"m": modelo, "n": nombre}] en el orden del catalogo (y "ninguno" al final).
static func opciones(pieza: String) -> Array:
	var cat: Dictionary = JugadorSprites.CATALOGO.get(pieza, {})
	var out: Array = []
	for mm in (cat.get("modelos", {}) as Dictionary):
		out.append({"m": String(mm), "n": String(cat["modelos"][mm]["nombre"])})
	if not bool(cat.get("obligatorio", false)):
		out.append({"m": "", "n": String(cat.get("sin_nada", "Ninguno"))})
	return out


static func bloque(cr, v: VBoxContainer, pieza: String) -> void:
	if pieza in OCULTAS:
		return
	var cat: Dictionary = JugadorSprites.CATALOGO.get(pieza, {})
	var ops: Array = opciones(pieza)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	v.add_child(fila)

	var t := Button.new()   # el nombre de la pieza (un boton plano: en el modo de paleta compartida la marca)
	t.flat = true
	t.alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.set_meta("titulo_pieza", pieza)
	t.text = String(cat.get("titulo", pieza))
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", AMBAR)
	t.custom_minimum_size = Vector2(96, 0)
	fila.add_child(t)

	var nombre := Button.new()   # el nombre de lo puesto; pulsarlo tambien despliega la rejilla
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.flat = true
	nombre.add_theme_font_size_override("font_size", 14)

	var rejilla := GridContainer.new()
	rejilla.columns = 4
	rejilla.visible = false
	rejilla.add_theme_constant_override("h_separation", 6)
	rejilla.add_theme_constant_override("v_separation", 6)

	var refrescar := func() -> void:
		var puesto: String = String(cr._pj.pieza(pieza)["modelo"])
		nombre.text = _nombre_de(ops, puesto)
		for b in rejilla.get_children():
			(b as Button).set_pressed_no_signal(String(b.get_meta("modelo")) == puesto)
	var paso := func(d: int) -> void:
		var puesto: String = String(cr._pj.pieza(pieza)["modelo"])
		var i: int = 0
		for k in ops.size():
			if String(ops[k]["m"]) == puesto:
				i = k
		cr._elegir_modelo(pieza, String(ops[posmod(i + d, ops.size())]["m"]))
		refrescar.call()

	var izq := Button.new()
	izq.text = "<"   # (la fuente pixel no tiene ◀ ▶ ▾)
	izq.pressed.connect(func() -> void: paso.call(-1))
	fila.add_child(izq)
	fila.add_child(nombre)
	var der := Button.new()
	der.text = ">"
	der.pressed.connect(func() -> void: paso.call(1))
	fila.add_child(der)

	if REJILLA:
		var abre := Button.new()
		abre.text = "Ver todos"
		var desplegar := func() -> void:
			rejilla.visible = not rejilla.visible
			abre.text = "Ocultar" if rejilla.visible else "Ver todos"
			if rejilla.visible and rejilla.get_child_count() == 0:
				_llenar(cr, rejilla, pieza, ops, refrescar)
			refrescar.call()
		abre.pressed.connect(desplegar)
		nombre.pressed.connect(desplegar)
		fila.add_child(abre)
		v.add_child(rejilla)
	refrescar.call()

	if cr._lleva_color(pieza, cat):   # (30/12) el color: de una de las tres formas (creador_colores.gd)
		match _TColores.MODO:
			"linea": _TColores.en_linea(cr, fila, pieza)
			"flechas": _TColores.con_flechas(cr, v, pieza)
			_: _TColores.compartida(cr, v, t, pieza)


static func _nombre_de(ops: Array, modelo: String) -> String:
	for o in ops:
		if String(o["m"]) == modelo:
			return String(o["n"])
	return "—"


# LA REJILLA: cada modelo en una miniatura del muñeco con ese modelo puesto (lo demas, como lo lleva ahora).
static func _llenar(cr, rejilla: GridContainer, pieza: String, ops: Array, refrescar: Callable) -> void:
	for o in ops:
		var modelo: String = String(o["m"])
		var b := Button.new()
		b.toggle_mode = true
		b.set_meta("modelo", modelo)
		b.custom_minimum_size = LADO_MINI + Vector2(0, 22)
		b.tooltip_text = String(o["n"])
		b.pressed.connect(func() -> void:
			cr._elegir_modelo(pieza, modelo)
			refrescar.call())
		rejilla.add_child(b)
		var caja := VBoxContainer.new()
		caja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caja.add_theme_constant_override("separation", 0)
		b.add_child(caja)
		var mini := Control.new()
		mini.custom_minimum_size = LADO_MINI
		mini.clip_contents = true
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caja.add_child(mini)
		var et := Label.new()
		et.text = String(o["n"])
		et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		et.add_theme_font_size_override("font_size", 10)
		et.clip_text = true
		caja.add_child(et)
		var pj := PersonajeData.new()
		pj.aplicar_aspecto(cr._pj.aspecto_completo())
		var p: Dictionary = cr._pj.pieza(pieza)
		pj.poner_pieza(pieza, modelo, p["color"], p["metal"])
		var m := MunecoJugador.new()
		mini.add_child(m)
		m.montar(pj)
		m.tenir(pj.color, 0.0)
		m.animar(PoseJugador.animacion(PoseJugador._TMontajeEsqueleto.DIR_VECS[1 if pieza == "pelo" else 0], 1, false))   # el pelo de 3/4: se ve lo que cuelga
		# de cuerpo entero, o la cabeza de cerca (pelo, ojos, boca)
		var esc: float = LADO_MINI.y * (1.9 if pieza in DE_CARA else 0.92) / PoseJugador.ALTO_MUNDO
		m.scale = Vector2.ONE * esc
		var pies: float = (PoseJugador.ALTO_MUNDO - PoseJugador.PIES_BAJO_NODO) * esc
		m.position = Vector2(LADO_MINI.x * 0.5, (LADO_MINI.y * 1.72 if pieza in DE_CARA else LADO_MINI.y * 0.96) - PoseJugador.ALTO_MUNDO * esc + pies)
