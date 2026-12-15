# ============================================================
# CELDAS SUELTAS, BANNER, PASTILLAS, MODAL Y CHIPS
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const RetratoPieza = preload("res://scripts/ui/retrato_pieza.gd")
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# UNA CELDA SUELTA, fuera de rejilla y sin pulsar: el mismo dibujo (color de calidad, muesca de
# tier, banda) para acompañar a un material dentro de una ficha. La usan los INGREDIENTES de la
# peleteria, donde antes solo iba el nombre escrito: "cuero curtido" y "cuero reforzado" son dos
# lineas de texto casi iguales, y dos celdas no se confunden.
#
# No va 'disabled' sino sin raton ni foco: disabled la pintaria apagada, y esto no esta apagado --
# simplemente no se pulsa.
static func celda_suelta(parent: Node, item: Resource, lado: float, pie: String = "",
		marca: String = "") -> Control:
	var c := CeldaObjeto.new()
	c.custom_minimum_size = Vector2(lado, lado)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.focus_mode = Control.FOCUS_NONE
	# Sin el ahorro de "solo pinto si estoy a la vista": son cuatro celdas, y ese ahorro deja en
	# blanco a la que nace con tamaño fijo (ver CeldaObjeto.siempre_visible).
	c.siempre_visible = true
	parent.add_child(c)
	# DESPUES de meterla en el arbol: configurar() repinta, y repintar un nodo suelto no sirve de
	# nada porque aun no tiene tamaño (ver el guardia de _draw).
	c.configurar(item, pie, marca, 0)
	return c


# EL BANNER DE LA FICHA: la tira ancha con el objeto en grande y su "x N", que es lo primero del
# panel de detalle. Es el equivalente de la celda pero para UN objeto, y hace de puente: lo que
# acabas de pulsar en la rejilla reaparece aqui mas grande, asi que no hay que comprobar si has
# pulsado el que querias.
#
# Va con el color del PELDAÑO de fondo (como la celda) y no con el del objeto: el panel entero habla
# de lo bueno que es, y el color del objeto ya lo pone el icono.
static func banner_item(vb: VBoxContainer, item: Resource, pie: String, etiqueta: String = "") -> void:
	if item == null:
		return
	var caja := Control.new()
	caja.custom_minimum_size = Vector2(0, 118)
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(caja)
	# EL RETRATO de la pieza (su dibujo del muñeco), para el equipo que lo tiene; lo demas, con su
	# icono. En su nodo propio por el shader de la paleta: ver RetratoPieza.nodo.
	var retrato: TextureRect = RetratoPieza.nodo()
	caja.add_child(retrato)
	var con_retrato: bool = RetratoPieza.poner(retrato, item, RetratoPieza.ESC_CELDA)
	caja.draw.connect(func() -> void:
		var w: float = caja.size.x
		var h: float = caja.size.y
		if w <= 1.0:
			return
		var col: Color = IconoItem.color_escala(item)
		# Degradado HORIZONTAL, no diagonal como la celda: la tira es tres veces mas ancha que alta y
		# en diagonal el color se amontona en una esquina y la otra mitad sale plana.
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
		var izq: Color = col.darkened(0.62)
		var der: Color = col.lerp(Color(1, 1, 1), 0.06).darkened(0.12)
		if HudEstilo.es_pixel():
			# (06/11) EN PIXEL, FRANJAS planas y no un degradado continuo ("menos degradado real"), y su marco fino.
			var nf: int = 6
			var x0: float = 0.0
			for k in nf:
				var x1: float = floorf(w * float(k + 1) / float(nf) / 2.0) * 2.0 if k < nf - 1 else w
				caja.draw_rect(Rect2(x0, 0, x1 - x0, h), izq.lerp(der, (float(k) + 0.5) / float(nf)))
				x0 = x1
			caja.draw_style_box(HudEstilo.marco_px(Color(0, 0, 0, 0), false, col.darkened(0.2)), Rect2(0, 0, w, h))
		else:
			caja.draw_polygon(pts, PackedColorArray([izq, der, der, izq]))
		# El objeto GRANDE a la derecha; el texto respira a la izquierda.
		if con_retrato:
			RetratoPieza.encajar(retrato, Vector2(w * 0.76, h * 0.5), h * 0.78)
		else:
			IconoItem.pintar(caja, Vector2(w * 0.76, h * 0.5), h * 0.72, item, true)
		var fuente: Font = caja.get_theme_font(&"font")
		if etiqueta != "":
			caja.draw_string(fuente, Vector2(16, 26), etiqueta, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				Color(1, 1, 1, 0.72))
		if pie != "":
			caja.draw_string(fuente, Vector2(16, h - 24), pie, HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
				Color(0.97, 0.98, 1.0)))
	caja.resized.connect(caja.queue_redraw)


# ============================================================
#  BOTON PASTILLA
#  El boton del tema (ver tema(), arriba) mide 44 de alto, lleva 2 px de borde y esquinas de 6: es
#  un ladrillo. Funciona en una columna de pestañas, pero en una barra de acciones al pie de la
#  pantalla se come el sitio y se ve tosco al lado de la rejilla nueva.
#
#  La pastilla es lo que usan los menus de referencia: baja, MUY redondeada (radio = la mitad del
#  alto, o sea una capsula), clara y con la letra oscura. Sobre un menu oscuro es lo que mas destaca
#  sin necesidad de borde, asi que ademas se queda sin el.
#
#  Va como funcion y NO metida en el tema: el tema se cuelga de la raiz del arbol (ver Game._ready) y
#  cambiarlo ahi le cambiaria el aspecto al combate, la pausa, el HUD y los otros siete menus a la
#  vez. Cuando esten todos migrados, esto sube al tema y las llamadas se borran.
# ============================================================

const ALTO_PASTILLA := 34.0

static func estilo_pastilla(b: Button, principal: bool = true) -> Button:
	b.custom_minimum_size = Vector2(0, ALTO_PASTILLA)
	b.add_theme_font_size_override("font_size", 13)
	var r: int = int(ALTO_PASTILLA * 0.5)
	# (06/11) EN EL ESTILO PIXEL: la principal, de BRONCE (que destaque, como la blanca de antes) y la secundaria, de
	# hierro. Marco fino, para que siga siendo baja.
	if HudEstilo.es_pixel():
		_pastilla_pixel(b, principal)
		return b
	# Los CINCO estados, como en tema(): si falta uno, Godot lo rellena con su gris por defecto y el
	# boton cambia de aspecto justo al tocarlo.
	if principal:
		_pastilla(b, "normal", Color(0.90, 0.91, 0.94, 0.95), Color(0.08, 0.09, 0.12), r)
		_pastilla(b, "hover", Color(1.0, 1.0, 1.0, 1.0), Color(0.06, 0.07, 0.09), r)
		_pastilla(b, "pressed", Color(0.74, 0.76, 0.80, 1.0), Color(0.06, 0.07, 0.09), r)
		_pastilla(b, "focus", Color(0.96, 0.97, 1.0, 0.98), Color(0.08, 0.09, 0.12), r)
	else:
		# SECUNDARIA: hueca, del color del fondo con la letra clara. Es para lo que acompaña a la
		# accion principal (Cancelar, Ordenar): dos pastillas blancas juntas compiten entre si y
		# entonces ninguna de las dos dice "esta es la que quieres".
		_pastilla(b, "normal", Color(1, 1, 1, 0.09), Color(0.88, 0.90, 0.94), r)
		_pastilla(b, "hover", Color(1, 1, 1, 0.18), Color(0.97, 0.98, 1.0), r)
		_pastilla(b, "pressed", Color(1, 1, 1, 0.26), Color(1, 1, 1), r)
		_pastilla(b, "focus", Color(1, 1, 1, 0.14), Color(0.92, 0.94, 0.97), r)
	_pastilla(b, "disabled", Color(1, 1, 1, 0.05), Color(0.45, 0.47, 0.52), r)
	return b


static func _pastilla_pixel(b: Button, principal: bool) -> void:
	var base = HudEstilo.CajaPixel.new()
	base.grueso = 1
	base.con_remaches = false
	if principal:
		base.hierro = Color(0.55, 0.40, 0.20)
		base.brillo = Color(0.80, 0.62, 0.32)
		base.sombra = Color(0.32, 0.22, 0.11)
		base.fondo = Color(0.42, 0.30, 0.15)
	else:
		base.fondo = Color(0.12, 0.12, 0.14)
	var estados := {
		"normal": base,
		"hover": base.con({"fondo": base.fondo.lightened(0.15), "hierro": base.hierro.lightened(0.15), "brillo": base.brillo.lightened(0.15)}),
		"pressed": base.con({"fondo": base.fondo.darkened(0.25), "brillo": base.sombra, "sombra": base.brillo}),
		"focus": StyleBoxEmpty.new(),
		"disabled": base.con({"hierro": Color(0.15, 0.15, 0.17), "brillo": Color(0.19, 0.19, 0.21), "sombra": Color(0.11, 0.11, 0.12),
			"fondo": Color(0.07, 0.07, 0.08)}),
	}
	var letra: Color = Color(1.0, 0.95, 0.84) if principal else Color(0.88, 0.88, 0.86)
	for e in estados:
		var sb: StyleBox = estados[e]
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(e, sb)
		b.add_theme_color_override(String(_CLAVE_LETRA.get(e, "font_color")), Color(0.40, 0.40, 0.42) if e == "disabled" else letra)


const _CLAVE_LETRA := {"normal": "font_color", "hover": "font_hover_color",
	"pressed": "font_pressed_color", "focus": "font_focus_color",
	"disabled": "font_disabled_color"}

static func _pastilla(b: Button, estado: String, fondo: Color, letra: Color, radio: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.set_corner_radius_all(radio)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	b.add_theme_stylebox_override(estado, sb)
	# El color de letra va POR ESTADO tambien: sin el, el tema pone su gris en hover/pressed y sobre
	# una pastilla blanca eso es letra gris sobre blanco.
	b.add_theme_color_override(String(_CLAVE_LETRA.get(estado, "font_color")), letra)


# Crea una pastilla ya colgada de 'parent'. El atajo de siempre, para no repetir cuatro lineas.
static func pastilla(parent: Node, texto: String, al_pulsar: Callable,
		principal: bool = true, activo: bool = true) -> Button:
	var b := Button.new()
	b.text = texto
	b.disabled = not activo
	if activo and al_pulsar.is_valid():
		b.pressed.connect(al_pulsar)
	estilo_pastilla(b, principal)
	if principal and parent.has_meta(&"acciones_modal") and not texto in ["Listo", "Cerrar"]:
		b.set_meta(&"sonido_menu", "confirmar")
	parent.add_child(b)
	return b


# ============================================================
#  EL MODAL
#  La caja centrada que tapa el menu: orden, filtros, "cuantas sueltas", confirmaciones.
#
#  Va por MODAL y no por desplegable abierto en sitio a proposito, y no es pereza: en movil un
#  desplegable de doce opciones no cabe y hay que reimplementarlo como pantalla. Con modal, la
#  misma pieza sirve en las dos y no hay codigo de mas por ser tactil.
#
#  Devuelve {capa, cuerpo, acciones}:
#    capa      lo que hay que queue_free() para cerrarlo (y lo que come los clics de detras)
#    cuerpo    donde va el contenido
#    acciones  la fila de botones del pie, sobre su franja oscura
#
#  Ojo: quien lo abre se guarda 'capa' y la suelta el; esto no lleva la cuenta de modales abiertos.
# ============================================================

const ANCHO_MODAL := 620.0

# 'al_cerrar' = lo que hace la pantalla para cerrarlo (su _cerrar_modal: suelta su referencia, vuelve a enseñar los
# muñecos...). PULSAR FUERA DEL RECUADRO lo cierra (08/10/2026, lo pidio el usuario: "tengo que darle a Cerrar, no me
# deja darle fuera"): con 'al_cerrar' si lo hay, y si no, quitando la capa sin mas.
static func modal(root: Control, titulo: String, ancho: float = ANCHO_MODAL,
		al_cerrar: Callable = Callable()) -> Dictionary:
	var capa := Control.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(capa)

	# El velo. STOP y no IGNORE: mientras el modal esta abierto, lo de debajo NO se pulsa -- que es
	# justo lo que lo hace modal. Y pulsarlo (fuera del recuadro) lo cierra.
	var velo := ColorRect.new()
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.color = Color(0, 0, 0, 0.62)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(velo)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		var pulsa: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) \
			or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
		if not pulsa or not is_instance_valid(capa):
			return
		velo.accept_event()
		if al_cerrar.is_valid():
			al_cerrar.call_deferred()
		else:
			capa.queue_free())

	# IGNORE: el centrador cubre toda la pantalla, y con STOP se comia los clics de fuera antes de llegar al velo.
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(ancho, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.11, 0.15, 0.99)
	sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	if HudEstilo.es_pixel():   # (06/11) el marco de hierro con remaches, como los paneles del HUD
		var px = HudEstilo.CajaPixel.new()
		px.fondo = Color(0.08, 0.08, 0.10)
		panel.add_theme_stylebox_override("panel", px)
	centro.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)

	var t := Label.new()
	t.text = titulo
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	t.custom_minimum_size = Vector2(0, 46)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(HSeparator.new())

	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 18)
	margen.add_theme_constant_override("margin_right", 18)
	margen.add_theme_constant_override("margin_top", 14)
	margen.add_theme_constant_override("margin_bottom", 16)
	col.add_child(margen)
	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 10)
	margen.add_child(cuerpo)

	# LA FRANJA DEL PIE, mas oscura que el panel. Separa "lo que eliges" de "lo que confirmas", que
	# es lo unico que hace falta para que no se pulse Confirmar por error creyendo que es una opcion.
	var pie := PanelContainer.new()
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(0.05, 0.06, 0.08, 1.0)
	sb2.corner_radius_bottom_left = 10
	sb2.corner_radius_bottom_right = 10
	sb2.content_margin_left = 18
	sb2.content_margin_right = 18
	sb2.content_margin_top = 12
	sb2.content_margin_bottom = 12
	if HudEstilo.es_pixel():
		sb2.set_corner_radius_all(0)
	pie.add_theme_stylebox_override("panel", sb2)
	col.add_child(pie)
	var acciones := HBoxContainer.new()
	acciones.alignment = BoxContainer.ALIGNMENT_CENTER
	acciones.add_theme_constant_override("separation", 12)
	pie.add_child(acciones)
	acciones.set_meta(&"acciones_modal", true)   # su boton principal suena a confirmar (ver pastilla)
	capa.tree_exiting.connect(func() -> void: Sonido.menus.pedir("cerrar_modal"))

	return {"capa": capa, "cuerpo": cuerpo, "acciones": acciones}


# UN GRUPO DE OPCIONES del modal: el encabezado y su rejilla de chips. Lo usan tanto el orden (donde
# solo se puede marcar una) como los filtros (donde se pueden marcar varias).
#
# 'marcadas' son los indices encendidos. 'al_pulsar' recibe el indice; quien llama decide si eso
# enciende una y apaga las demas (orden) o alterna la suya (filtro).
#
# El RECUENTO de cada opcion va en la propia etiqueta ("Placas   4"), como en la referencia. Es lo
# que deja saber si merece la pena filtrar ANTES de filtrar: un "0" ahorra el viaje.
static func chips(vb: VBoxContainer, titulo: String, opciones: Array, marcadas: Array,
		al_pulsar: Callable, columnas: int = 3) -> void:
	if titulo != "":
		var t := Label.new()
		t.text = titulo
		t.add_theme_font_size_override("font_size", 12)
		t.add_theme_color_override("font_color", Mod.GRIS)
		vb.add_child(t)
	var grid := GridContainer.new()
	grid.columns = maxi(1, columnas)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)
	for i in opciones.size():
		var o: Dictionary = opciones[i]
		var b := Button.new()
		var n: int = int(o.get("cuantos", -1))
		b.text = String(o["nombre"]) + ("" if n < 0 else "   %d" % n)
		b.toggle_mode = true
		b.button_pressed = marcadas.has(i)
		# Una opcion VACIA se deja pulsable igual (no disabled): apagarla haria que la fila bailase
		# de aspecto segun lo que lleves encima, y ademas el propio 0 ya dice que no hay nada.
		b.pressed.connect(al_pulsar.bind(i))
		estilo_chip(b, marcadas.has(i))
		grid.add_child(b)


# El chip: pastilla baja, clara si esta marcada y hueca si no. Es la misma idea que estilo_pastilla
# pero mas pequeña y pensada para verse en rejilla de tres o cuatro columnas.
static func estilo_chip(b: Button, marcada: bool) -> void:
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 13)
	var r := 8
	if HudEstilo.es_pixel():   # (06/11) marcada = de bronce (como la pastilla principal), sin marcar = de hierro
		_pastilla_pixel(b, marcada)
		return
	if marcada:
		_pastilla(b, "normal", Mod.AMBAR, Color(0.08, 0.07, 0.05), r)
		_pastilla(b, "hover", Mod.AMBAR.lightened(0.15), Color(0.08, 0.07, 0.05), r)
		_pastilla(b, "pressed", Mod.AMBAR.darkened(0.15), Color(0.08, 0.07, 0.05), r)
		_pastilla(b, "focus", Mod.AMBAR, Color(0.08, 0.07, 0.05), r)
	else:
		_pastilla(b, "normal", Color(1, 1, 1, 0.07), Color(0.82, 0.85, 0.90), r)
		_pastilla(b, "hover", Color(1, 1, 1, 0.15), Color(0.96, 0.97, 1.0), r)
		_pastilla(b, "pressed", Color(1, 1, 1, 0.22), Color(1, 1, 1), r)
		_pastilla(b, "focus", Color(1, 1, 1, 0.11), Color(0.90, 0.92, 0.96), r)
	_pastilla(b, "disabled", Color(1, 1, 1, 0.04), Color(0.42, 0.44, 0.48), r)
