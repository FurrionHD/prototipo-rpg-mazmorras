# ============================================================
#  menu_scaffold.gd
#  El ESQUELETO que comparten todos los menus a pantalla completa (inventario, tienda,
#  herrero, peletero, boticaria). Antes cada uno se construia su propio armazon a mano, con
#  el mismo codigo copiado cinco veces; ahora sale de aqui.
#
#  La forma, y el porque:
#
#    +----------+--------------------------------------------------+
#    |  LATERAL |  CABECERA   (titulo, pestañas)   <- NUNCA scroll  |
#    |  (tabs,  +---------------------+----------------------------+
#    |  cerrar) |  LISTA  (scroll ↕)  |  DETALLE  (scroll ↕)       |
#    |          |  la cuadricula      |  la ficha de lo elegido    |
#    +----------+---------------------+----------------------------+
#
#  La CABECERA se queda fija: es la brujula del menu, y si se va con el scroll dejas de saber
#  donde estas. La LISTA y el DETALLE se desplazan POR SEPARADO: una ficha larga no tiene por
#  que empujar la cuadricula, ni cien objetos de un tipo tienen por que mover la ficha.
#
#  Es estatico (como StatsMath / Upgrades): solo construye nodos y te devuelve las referencias.
# ============================================================

extends RefCounted
class_name MenuScaffold

const RetratoPieza = preload("res://scripts/ui/retrato_pieza.gd")
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

const AMBAR := Color(0.95, 0.72, 0.36)
const GRIS := Color(0.6, 0.63, 0.7)
const FONDO := Color(0.05, 0.06, 0.08, 1.0)

# Ancho de la columna de la lista (la cuadricula de items cabe en dos columnas de 150).
const ANCHO_LISTA := 330.0
# Lado de los botones de ICONO (la ✕ de cerrar). Mismo criterio.
const LADO_ICONO := 44.0


# ============================================================
#  EL TEMA DE LOS BOTONES
#  El tema por defecto de Godot pinta el boton como un gris plano SIN BORDE, y sobre el fondo casi
#  negro de los menus (FONDO, ahi arriba) no se distinguia del hueco: habia que adivinar donde se
#  podia pulsar. Con un borde, cada boton se ve como lo que es.
#
#  Se construye UNA vez (esta cacheado) y se cuelga de la RAIZ del arbol, no de cada menu: ver
#  Game._ready. Asi entra tambien en lo que no sale de este esqueleto -- el combate, la pausa, el HUD,
#  el menu de personaje --, que es lo que se pidio: TODOS los botones.
#
#  El lenguaje visual es el mismo que ya usaba la ✕ (ver boton_icono.gd): fondo oscuro translucido,
#  borde blanco flojo y esquinas redondeadas. Alli el radio es 12 porque es un cuadrado; aqui 6, que
#  en un boton alargado un radio grande le hace forma de pastilla.
#
#  Nada de esto pisa a quien tenga su propio estilo: un add_theme_stylebox_override (los chips de
#  estado, los mandos tactiles) manda sobre el tema. Y tintar() solo toca colores de FUENTE, asi que
#  las celdas teñidas por rareza conservan su color y ademas ganan el borde.
# ============================================================

static var _tema: Theme = null

# ============================================================
#  REPINTAR UNA VEZ POR FOTOGRAMA LO QUE AVISA LA RED
#  Net.hogar_cambiado / reservas_cambiadas llegan de dos en dos (y de tres en tres) por cada accion del
#  compañero, y cada una rehacia la pantalla entera. Ahora el aviso APUNTA el repintado y se hace UNO al
#  final del fotograma, con lo ultimo.
#
#  LA GUARDA: el repintado inmediato hacia de seguro sin que nadie lo pusiera a proposito -- la ficha del
#  taller recorta tu seleccion a lo que queda (_capar_y_publicar) y craftear_con no lo vuelve a mirar.
#  Por eso Net.hogar.abrir_taller llama a repintar_pendientes() ANTES de dar el permiso: ninguna accion
#  empieza con un repintado colgando.
# ============================================================
static var _pendientes: Array = []   # [[nodo, Callable]], uno por nodo

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/scaffold/. LO NUEVO VA EN SU TEMA, no aqui.
const _TRunasSets = preload("res://scripts/ui/scaffold/runas_sets.gd")   # brillo, runas y sets
const _TPiezasMenu = preload("res://scripts/ui/scaffold/piezas_menu.gd")   # piezas
const _TFilasArmas = preload("res://scripts/ui/scaffold/filas_armas.gd")   # filas de armas y herramientas
const _TFilasDefensa = preload("res://scripts/ui/scaffold/filas_defensa.gd")   # filas de escudos y armaduras y los daños y factores
const _TBarrasMejora = preload("res://scripts/ui/scaffold/barras_mejora.gd")   # filas de mejora
const _TCarruselItems = preload("res://scripts/ui/scaffold/carrusel_items.gd")   # textos que se deslizan y celdas de objeto
const _TRejillas = preload("res://scripts/ui/scaffold/rejillas.gd")   # stepper y rejillas
const _TPastillasModal = preload("res://scripts/ui/scaffold/pastillas_modal.gd")   # celdas sueltas, banner, pastillas, modal y chips
const _TRetratosMenu = preload("res://scripts/ui/scaffold/retratos_menu.gd")   # retratos
const _TPieFijo = preload("res://scripts/ui/scaffold/pie_fijo.gd")   # los botones de la ficha, fuera de su scroll
# <<< FIN DE LOS TEMAS >>>


static func repintar_al_final(nodo: Object, repintar: Callable) -> void:
	for e in _pendientes:
		if e[0] == nodo:
			return   # ya hay uno apuntado para este menu: con ese basta (pinta lo ultimo)
	_pendientes.append([nodo, repintar])
	if _pendientes.size() == 1:
		(func() -> void: repintar_pendientes()).call_deferred()


# Hace YA los repintados apuntados. La llama el fin del fotograma y, antes, quien vaya a gastar del baul.
static func repintar_pendientes() -> void:
	var lista: Array = _pendientes
	_pendientes = []
	for e in lista:
		if is_instance_valid(e[0]):
			(e[1] as Callable).call()

static func tema() -> Theme:
	if _tema != null:
		return _tema
	# (06/11) EL ESTILO PIXEL DE MAZMORRA, el del HUD, en todos los menus (ver hud_estilo.gd). Lo de abajo es el de antes,
	# y se queda para el estilo moderno.
	if HudEstilo.es_pixel():
		_tema = HudEstilo.tema_menus()
		return _tema
	_tema = Theme.new()
	# normal / hover / pressed / disabled / focus: los cinco estados que pinta un Button. Si falta
	# alguno, Godot lo rellena con SU gris y el boton cambia de aspecto al tocarlo.
	# El alfa del borde va ALTO (0.45 y subiendo). Con el 0.28 de la ✕ el boton se quedaba en una
	# mancha oscura: ese valor funciona en un cuadro pequeño y aislado, no en una fila de botones
	# alargados sobre el fondo del menu. Medido en captura antes de subirlo.
	_tema.set_stylebox("normal", "Button", _caja(Color(0.16, 0.17, 0.22, 0.95), 0.45))
	_tema.set_stylebox("hover", "Button", _caja(Color(0.22, 0.24, 0.30, 0.97), 0.70))
	_tema.set_stylebox("pressed", "Button", _caja(Color(0.30, 0.32, 0.40, 0.95), 0.85))
	_tema.set_stylebox("focus", "Button", _caja(Color(0.16, 0.17, 0.22, 0.95), 0.65))
	# Apagado: el borde casi desaparece y el fondo se hunde en el del menu. Un boton que no se puede
	# pulsar tiene que NOTARSE que no se puede, no solo tener la letra mas gris.
	_tema.set_stylebox("disabled", "Button", _caja(Color(0.09, 0.10, 0.13, 0.75), 0.14))
	# El campo del stepper con la MISMA caja: asi el − [ n ] + se lee como un solo control y no como
	# dos botones con un hueco en medio.
	# Y EL PANEL, que no estaba. Sin esto un PanelContainer usa el estilo por defecto de Godot, que
	# es SEMITRANSPARENTE: los paneles de dev de la arena se veian con el mundo (y el cartelon de
	# "ARENA DE PRUEBAS") transparentandose por debajo, y no habia forma de leerlos. Va mas opaco
	# que los botones a proposito -- es el fondo, no un control.
	_tema.set_stylebox("panel", "PanelContainer", _caja(Color(0.07, 0.08, 0.11, 0.98), 0.35))
	_tema.set_stylebox("normal", "LineEdit", _caja(Color(0.10, 0.11, 0.14, 0.95), 0.45))
	_tema.set_stylebox("focus", "LineEdit", _caja(Color(0.10, 0.11, 0.14, 0.95), 0.75))
	_tema.set_stylebox("read_only", "LineEdit", _caja(Color(0.09, 0.10, 0.13, 0.75), 0.14))
	return _tema


# ============================================================
#  LAS CAPAS DE LOS PANELES DE DEV
#  Los tres (debug, spawner, materiales) estaban en layer 6, el MISMO. A igualdad de layer, Godot
#  desempata por orden de entrada al arbol, y el jugador los crea en orden debug -> spawner ->
#  materiales, asi que el de debug quedaba SIEMPRE el ultimo en dibujarse: se lo comian los otros
#  dos. Ahora tienen franja propia por encima del HUD (5) y del casteo (7), y el que tocas se pone
#  delante -- que es lo unico razonable cuando puedes tener los tres abiertos a la vez.
# ============================================================

const CAPA_DEV := 8        # los paneles de dev en reposo
const CAPA_DEV_FRENTE := 10  # y el ultimo que has tocado

# Pone ESTE panel de dev por delante de sus hermanos. Todos tienen que estar en el grupo
# "panel_dev" para que se les pueda bajar.
static func al_frente(capa: CanvasLayer) -> void:
	if capa == null or not is_instance_valid(capa):
		return
	for otro in capa.get_tree().get_nodes_in_group("panel_dev"):
		if otro is CanvasLayer and otro != capa:
			(otro as CanvasLayer).layer = CAPA_DEV
	capa.layer = CAPA_DEV_FRENTE


# ============================================================
#  LOS PANELES DE DEV, EN SU SITIO
#  Flotan sobre el mundo en la esquina de arriba a la derecha... que es justo donde vive la
#  botonera del HUD (consola, ficha, bolsa, mapa, pausa). Se colocaban a 8 px del borde y la
#  tapaban entera: con el panel abierto no se podia ni abrir el inventario.
#
#  Y al bajarlos aparece el problema de enfrente: en MOVIL, abajo a la derecha estan los mandos
#  (interactuar, atacar, curar, correr, sigilo), asi que un panel largo pasaba de taparte los
#  botones de arriba a taparte los de abajo. Por eso esto hace las DOS cosas: los baja hasta debajo
#  de la botonera y les pone un techo de alto para que no lleguen al mando.
#
#  Las dos medidas se piden a quien las sabe (Hud y TouchControls) en vez de escribirlas aqui: son
#  numeros que cambian solos con el tamaño de los botones y con el borde seguro del aparato.
# ============================================================

# Donde empieza el primer panel de dev: justo por debajo de la fila de iconos del HUD.
static func techo_dev() -> float:
	return Hud.ICONO_MARGEN + Tactil.borde.y + Hud.icono_lado() + 8.0


# EL CUERPO de un panel de dev: un scroll con su margen dentro, ya acotado para que el panel no
# invada el mando tactil. Devuelve el contenedor donde va el contenido, asi que quien lo use solo
# cambia a quien le cuelga su VBox.
#
# Con scroll y no recortando: un panel de dev que se sale es una herramienta que no se puede usar,
# y en un movil en vertical se sale seguro.
static func cuerpo_dev(panel: PanelContainer) -> MarginContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)

	# EL TECHO se recalcula con el layout y no una sola vez: el panel cambia de alto en vivo (el
	# spawner tiene secciones que aparecen) y la ventana cambia de tamaño. Se mide contra el alto
	# del viewport, que es lo unico que conoce de verdad el sitio disponible.
	var ajustar := func() -> void:
		if not is_instance_valid(panel) or not is_instance_valid(scroll):
			return
		var alto_pantalla: float = panel.get_viewport_rect().size.y
		var libre: float = alto_pantalla - panel.offset_top - TouchControls.alto_ocupado() - 8.0
		var pide: float = margin.get_combined_minimum_size().y
		scroll.custom_minimum_size.y = maxf(minf(pide, libre), 0.0)
	margin.resized.connect(ajustar)
	panel.get_viewport().size_changed.connect(ajustar)
	ajustar.call()
	return margin


static func _caja(fondo: Color, borde_alpha: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.border_color = Color(1, 1, 1, borde_alpha)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	# Aire a los lados para que la letra no toque el borde nuevo.
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	return sb


# Construye el esqueleto dentro de `capa` (un CanvasLayer) y devuelve sus piezas:
#   {root, side, header, lista, content, dinero}
#  - root: el Control full-rect (empieza invisible; el menu lo enseña en abrir()).
#  - side: la columna izquierda (mete ahi tus pestañas; el titulo ya va, y cerrar es la ✕ de arriba).
#  - header / lista / content: las tres zonas de arriba.
#  - dinero: la etiqueta de monedas arriba a la derecha (null si con_dinero = false).
#
# con_lateral = false monta el titulo y las pestañas en una BARRA DE ARRIBA y pone el ✕ en la
# esquina, sin columna izquierda. Solo lo usa el menu de mundos compartidos: alli estas eligiendo
# partida y no hojeando un catalogo, asi que la columna se quedaba vacia ocupando 230 px. Los demas
# menus no lo pasan y no cambian nada.
static func construir(capa: CanvasLayer, titulo: String, nota: String,
		al_cerrar: Callable, con_dinero: bool = false, con_lateral: bool = true) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	capa.add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = FONDO
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bg)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 16
	hb.offset_top = 16
	hb.offset_right = -16
	hb.offset_bottom = -16
	hb.add_theme_constant_override("separation", 18)
	root.add_child(hb)
	_TPieFijo.no_estirarse(hb)

	# LA ✕ DE CERRAR, arriba a la derecha. Va anclada al root (no al layout) para que flote sobre
	# todo, igual que en el mapa. Antes esto era un boton de texto "✕ Cerrar (Esc)" al fondo de la
	# columna izquierda: en movil hay que cruzar la pantalla entera para cerrar, y ademas no es donde
	# se busca. Con lateral o sin el, la ✕ es la misma y esta en el mismo sitio.
	# El margen respeta Tactil.borde (la zona segura del movil: muescas y barra de gestos).
	# Tactil.borde es un Vector2: x = cuanto apartarse de los LADOS, y = de ARRIBA.
	var margen_x: float = 16.0 + Tactil.borde.x
	var margen_y: float = 16.0 + Tactil.borde.y
	if con_lateral:
		_TPiezasMenu.equis_cerrar(root, al_cerrar, "Cerrar  [Esc]")

	# Monedas arriba a la derecha (donde el jugador ya las busca), DEBAJO de la ✕: comparten esquina
	# y antes se pisaban. Grandes a proposito: es el numero que se mira antes de cada compra.
	var dinero: Label = null
	if con_dinero:
		dinero = Label.new()
		dinero.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dinero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dinero.offset_left = -(margen_x + 300.0)
		dinero.offset_right = -margen_x
		dinero.offset_top = margen_y + LADO_ICONO + 8.0
		dinero.add_theme_color_override("font_color", Color(0.95, 0.86, 0.5))
		dinero.add_theme_font_size_override("font_size", 22)
		root.add_child(dinero)

	# --- Lateral: titulo, nota, (las pestañas las mete el menu) y cerrar ---
	# 'tabs' es lo que se le devuelve al menu como "side": es donde mete sus pestañas. Con lateral
	# es una columna a la izquierda; sin el, una fila en la barra de arriba. El menu no se entera.
	var tabs: BoxContainer
	if con_lateral:
		var side := VBoxContainer.new()
		side.custom_minimum_size = Vector2(230, 0)
		side.add_theme_constant_override("separation", 6)
		hb.add_child(side)

		var t := Label.new()
		t.text = titulo
		t.add_theme_color_override("font_color", AMBAR)
		t.add_theme_font_size_override("font_size", 18)
		side.add_child(t)

		if nota != "":
			var n := Label.new()
			n.text = nota
			n.add_theme_color_override("font_color", GRIS)
			n.add_theme_font_size_override("font_size", 11)
			n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			side.add_child(n)
		side.add_child(HSeparator.new())

		# El menu mete aqui sus pestañas. El spacer de debajo las mantiene arriba (antes servia ademas
		# para empujar el boton de cerrar al fondo; ahora cerrar es la ✕ de la esquina).
		tabs = VBoxContainer.new()
		tabs.add_theme_constant_override("separation", 6)
		side.add_child(tabs)

		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(spacer)
	else:
		tabs = HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 8)

	# --- Derecha: cabecera fija + lista y detalle, cada uno con su scroll ---
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 16)
	hb.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	# SIN LATERAL: la barra de arriba se monta aqui, que es lo primero de la columna derecha —
	# titulo, las pestañas en fila, y la ✕ empujada al otro extremo.
	if not con_lateral:
		var barra := HBoxContainer.new()
		barra.add_theme_constant_override("separation", 14)
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(barra)

		var t2 := Label.new()
		t2.text = titulo
		t2.add_theme_color_override("font_color", AMBAR)
		t2.add_theme_font_size_override("font_size", 20)
		barra.add_child(t2)
		barra.add_child(tabs)

		var hueco := Control.new()
		hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.add_child(hueco)

		# Sin caja, igual que la ✕ anclada de equis_cerrar: son la misma ✕ en dos sitios distintos.
		barra.add_child(BotonIcono.crear(Callable(Iconos, "equis"), al_cerrar, LADO_ICONO, false))
		col.add_child(HSeparator.new())

	# LA CABECERA ENTERA (aviso + titulo + pestañas) se para antes de la esquina de la ✕: es la unica
	# zona que queda a su altura, y es justo la que se estira a todo lo ancho (un titulo largo, una
	# nota de dos lineas, una fila de pestañas). Lo de abajo —la lista y el detalle— ya empieza por
	# debajo de ella, asi que no se toca: recortarlo tambien seria regalar un hueco muerto.
	var tapa := MarginContainer.new()
	tapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if con_lateral:
		tapa.add_theme_constant_override("margin_right", int(_TPiezasMenu.hueco_equis()) - 16)
	col.add_child(tapa)
	var cab := VBoxContainer.new()
	cab.add_theme_constant_override("separation", 6)
	tapa.add_child(cab)

	# Linea de AVISO ("Sacas 3 lingotes...", "No te llega"). Vive FUERA del header y con una
	# altura FIJA aunque este vacia: si apareciera y desapareciera con el mensaje, empujaria el
	# titulo y todo el menu bailaria cada vez que haces algo.
	var aviso := Label.new()
	aviso.custom_minimum_size = Vector2(0, 22)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(aviso)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(header)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 20)
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(split)

	var scroll_lista := ScrollContainer.new()
	scroll_lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_lista.custom_minimum_size = Vector2(ANCHO_LISTA, 0)
	scroll_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll_lista)
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 4)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_lista.add_child(lista)

	var scroll_det := ScrollContainer.new()
	scroll_det.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_det.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll_det)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_det.add_child(content)

	# DESLIZAR CON EL DEDO. Va aqui y no en cada menu porque este es el sitio por el que pasan los
	# veinte: la lista y el detalle de todos salen de estas dos lineas. Solo con los dedos, para no
	# cambiarle el raton a nadie en escritorio (ahi ya esta la rueda). Ver arrastre_scroll.gd para
	# por que no basta con el arrastre que trae Godot.
	if Tactil.activo:
		ArrastreScroll.enganchar(scroll_lista)
		ArrastreScroll.enganchar(scroll_det)

	return {
		"root": root, "side": tabs, "header": header, "aviso": aviso,
		"lista": lista, "lista_scroll": scroll_lista, "content": content, "dinero": dinero,
	}


# Un boton ⓘ al lado de 'dueño' que enseña SU ficha (su tooltip_text) en un panel.
#
# Solo sale con los dedos: en escritorio ya la enseña el tooltip de siempre al pasar el raton. Y en
# el movil el mantener pulsado tambien funciona en todas partes (ver ficha_tactil.gd), pero en las
# pantallas donde la ficha es imprescindible —el maestro, la tienda, la forja— no se puede depender
# de que el jugador descubra un gesto que nadie le ha contado.
#
# El texto se lee AL PULSAR y no al crear el boton a proposito: quien lo llama suele rematar el
# tooltip despues (los "⛔ te faltan N monedas" se anteponen mas abajo), y leyendolo aqui saldria la
# version a medio hacer.
static func info(fila: BoxContainer, dueno: Control, titulo: String = "") -> void:
	if not Tactil.activo or dueno == null:
		return
	var b: Control = BotonIcono.crear(Callable(Iconos, "info"), func() -> void:
		var f: Node = fila.get_tree().get_first_node_in_group("ficha_tactil")
		if f != null and f.has_method("abrir"):
			f.abrir(dueno.tooltip_text, titulo)
	, 38.0)
	fila.add_child(b)


# Pinta (o borra) el mensaje de la linea de aviso. Verde = salio bien, rojo = no.
static func decir(aviso: Label, txt: String, ok: bool = true) -> void:
	if aviso == null:
		return
	if not ok and txt != "" and txt != aviso.text:
		Sonido.menus.pedir("no")
	aviso.text = txt
	aviso.add_theme_color_override("font_color",
		Color(0.55, 0.85, 0.55) if ok else Color(0.9, 0.5, 0.5))


# VACIA un contenedor de la UI. Parece un detalle y es EL bug de "el menu sale duplicado": todos los
# _rebuild hacian `for c in zona.get_children(): c.queue_free()`, y queue_free NO saca el nodo del
# arbol — lo marca y el SceneTree lo borra al final del frame. Hasta entonces el VBox sigue teniendo
# a los viejos por hijos, asi que lo que se pinta a continuacion se apila DEBAJO: por eso aparecian
# dos veces el selector de materiales y el boton de Crear.
#
# Y hay tres caminos que repintan antes de ese flush, los tres en la forja:
#   - los _on_* son corrutinas: `await Net.hogar.abrir_taller()` espera frames enteros en el cliente.
#   - Net.hogar_cambiado / reservas_cambiadas estan conectadas a _rebuild y llegan por red.
#   - el focus_exited del stepper salta al liberar el LineEdit que tenia el foco -> _rebuild reentrante.
#
# remove_child() SI es inmediato, asi que quitandolo antes el orden deja de depender del frame.
# Se sigue liberando con queue_free y no con free porque el nodo puede estar en mitad de una señal
# suya (justo el caso del focus_exited) y free() ahi revienta.
#
# Y ANTES de quitar nada se marca el subarbol como MURIENDO. Es por el focus_exited del stepper: al
# sacar el LineEdit que tenia el foco, su callback salta EN MITAD de este bucle y llama al on_set del
# menu -> _rebuild reentrante -> Godot corta el vaciado de dentro ("Parent node is busy
# adding/removing children") y el panel acaba pintado DOS VECES. En ese instante el nodo aun se
# declara dentro del arbol y sin encolar (medido), asi que no hay forma de notarlo desde el propio
# nodo: hay que marcarlo aqui. Un campo que se esta destruyendo no tiene por que opinar sobre su
# valor -- ver stepper().
const META_MURIENDO := "_muriendo"

# Para los menus que NO usan la columna de la lista (el altar, el selector de desarrollo, el de
# elegir piso, el peletero): esconde la lista y decide que hace el detalle con el ancho que queda.
#
# 'ancho' > 0 = columna de LECTURA de ese ancho. Es para las pantallas de texto: sin ella el detalle
# se desparramaba a lo ancho de la pantalla y en el movil obligaba a barrer la vista de un extremo al
# otro para leer una fila.
#
# 'ancho' <= 0 = OCUPA TODO. Es para las pantallas de oficio (peletero), donde las filas son las
# mismas que las del herrero y el carpintero -- que no llaman a esto y por tanto llegan al borde. Con
# la columna de 900 el peletero se quedaba con las lineas cortadas y un palmo de nada a la derecha, y
# al lado de los otros dos cantaba que era el raro.
static func solo_detalle(piezas: Dictionary, ancho: float = 900.0) -> void:
	var lista: ScrollContainer = piezas.get("lista_scroll") as ScrollContainer
	if lista != null:
		lista.visible = false
	var content: VBoxContainer = piezas.get("content") as VBoxContainer
	if content == null:
		return
	if ancho > 0.0:
		content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.custom_minimum_size = Vector2(ancho, 0)
	else:
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.custom_minimum_size = Vector2(0, 0)


static func vaciar(zona: Node) -> void:
	if zona == null:
		return
	for c in zona.get_children():
		_marcar_muriendo(c)
		zona.remove_child(c)
		c.queue_free()
	_TPieFijo.vaciar(zona)


# Donde van los BOTONES de una ficha: debajo de su scroll, siempre a la vista (ver scaffold/pie_fijo.gd).
static func pie(zona: VBoxContainer) -> VBoxContainer:
	return _TPieFijo.de(zona)


static func _marcar_muriendo(n: Node) -> void:
	n.set_meta(META_MURIENDO, true)
	for h in n.get_children():
		_marcar_muriendo(h)


# ¿Este nodo (o alguno de sus padres) esta siendo destruido por vaciar()?
static func muriendo(n: Node) -> bool:
	return n == null or not is_instance_valid(n) or n.get_meta(META_MURIENDO, false)


# --- Piezas sueltas que repiten los cinco menus ---

# EL titulo de todos los menus. Devuelve el Label para poder colgarle cosas encima (ver titulo_item):
# sin el retorno no habia forma de ponerle particulas desde fuera.
#
# OJO: esta es la UNICA implementacion. Habia CUATRO copias de esto (una por menu) y solo dos
# aceptaban color, asi que el color de rareza se podia arreglar en un menu y seguir roto en los otros
# tres -- que es exactamente lo que paso. Los _title locales delegan aqui; no volver a copiarlo.
static func titulo(vb: VBoxContainer, txt: String, tam: int = 16, color: Color = AMBAR) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam)
	vb.add_child(l)
	return l


# Titulo de UN OBJETO: su nombre con el color de su escalon (rareza del equipo o rango del material)
# y los destellos centelleando SOBRE el propio nombre. Es lo mismo dicho de tres maneras -- el
# escalon escrito, el color y el brillo -- en el sitio donde miras primero.
#
# Los destellos son HIJOS del Label, no una banda aparte: los hijos de un CanvasItem se dibujan
# DESPUES del padre, asi que caen por encima del texto, y al ser hijos heredan su colocacion (siguen
# al nombre cuando el contenedor lo mueve).
#
# 'intensidad' (0..1) es lo alto que esta el escalon en SU escala: un comun apenas centellea y un
# pristino centellea de verdad. La dan Upgrades.rareza_intensidad y MaterialData.rango_intensidad,
# cada una normalizada con su propio tope (8 rarezas frente a 5 rangos).
#
# Va donde hay UN objeto protagonista (una ficha, la pieza que llevas puesta) y NUNCA en una rejilla:
# alli hay 20-40 botones a la vez. Las rejillas llevan color, pero no particulas (ver cuadricula).
static func titulo_item(vb: VBoxContainer, txt: String, color: Color, intensidad: float = 1.0,
		tam: int = 16) -> void:
	_TRunasSets.brillo_en(titulo(vb, txt, tam, color), color, intensidad)


# ============================================================
#  LAS SECCIONES DE EQUIPO, EN UN SOLO SITIO
#  Las mismas subpestañas y los mismos filtros para el INVENTARIO, el COFRE del hogar y la TIENDA:
#  si en un sitio las armas se parten por tipo y en otro salen todas revueltas con las herramientas,
#  el jugador tiene que aprenderse dos menus para buscar lo mismo (playtest del 16/09).
#
#  Estaban copiadas en inventory_menu.gd y en hogar_almacen.gd, con un comentario pidiendo que se
#  tocaran las dos a la vez -- que es justo lo que no pasa. Ahora hay UNA copia y las tres pantallas
#  la leen de aqui.
#
#  El orden de las armas es el del inventario y NO es alfabetico: va de la mas rapida a la mas lenta
#  (daga, estoque, corta, maza, larga, mandoble, hacha, martillo), que es la pregunta que uno se hace
#  mirando un arma. El BASTON y la VARITA van detras de todo lo fisico aunque el baston sea rapido:
#  lo que los separa no es el peso, es que son de mago. Los PUÑOS no estan: pelear a puño limpio es
#  NO llevar arma, asi que nunca hay una en el baul. Los ESCUDOS se parten por TAMAÑO porque es lo
#  unico que los diferencia de verdad.
# ============================================================

# El equipo del GRUPO que no es de combate. El FAROLILLO va aparte de las otras herramientas: no
# tiene minijuego, no ahorra golpes y ademas quema un consumible.
const SUBS_EQUIPO := [
	{"nombre": "Mochila", "icono": "mochila"},
	{"nombre": "Herramientas", "icono": "pico"},
	{"nombre": "Farolillo", "icono": "farol"},
]
# 'tipo' = WeaponData.Tipo, 'clase' = otra cosa que no es un arma de mano. -1 / "" = no filtra.
const FILTROS_ARMAS := [
	{"nombre": "Todas", "icono": "todo", "tipo": -1, "clase": ""},
	{"nombre": "Daga", "icono": "daga", "tipo": 1, "clase": ""},
	{"nombre": "Estoque", "icono": "estoque", "tipo": 5, "clase": ""},
	{"nombre": "Espada corta", "icono": "espada_corta", "tipo": 2, "clase": ""},
	{"nombre": "Maza pequeña", "icono": "maza", "tipo": 7, "clase": ""},
	{"nombre": "Espada larga", "icono": "espada_larga", "tipo": 3, "clase": ""},
	{"nombre": "Mandoble", "icono": "mandoble", "tipo": 4, "clase": ""},
	{"nombre": "Hacha grande", "icono": "hacha", "tipo": 6, "clase": ""},
	{"nombre": "Martillo grande", "icono": "martillo", "tipo": 8, "clase": ""},
	{"nombre": "Bastón", "icono": "baston", "tipo": 9, "clase": ""},
	{"nombre": "Varita", "icono": "varita", "tipo": -1, "clase": "varita"},
	{"nombre": "Escudo pequeño", "icono": "escudo_peq", "tipo": 0, "clase": "escudo"},
	{"nombre": "Escudo normal", "icono": "escudo_med", "tipo": 1, "clase": "escudo"},
	{"nombre": "Escudo grande", "icono": "escudo_gra", "tipo": 2, "clase": "escudo"},
]
# 'slot' = ArmorData.Slot. -1 = no filtra. MANOS reusa el icono de mano que ya existia: el guantelete
# dibujado a proposito salia igual que el casco, que esta dos posiciones antes en la misma fila.
const FILTROS_ARMADURA := [
	{"nombre": "Todo", "icono": "todo", "slot": -1},
	{"nombre": "Casco", "icono": "casco", "slot": 0},
	{"nombre": "Pecho", "icono": "coraza", "slot": 1},
	{"nombre": "Manos", "icono": "mano", "slot": 2},
	{"nombre": "Pantalones", "icono": "pantalon", "slot": 3},
	{"nombre": "Botas", "icono": "botas", "slot": 4},
]


# ============================================================
#  BARRAS DE VIDA / ENERGIA / MANA
#  Los colores son los MISMOS que los de la tarjeta del combate, a proposito: una barra tiene que
#  significar lo mismo en las dos pantallas. Salen de combat._crear_bloque (vida) y
#  combat._crear_barras_aliado (energia y mana).
# ============================================================

# (06/11, rework visual) Los MISMOS colores que el HUD (menos chillones, y la energia verde como en la fila del grupo:
# aqui era amarilla y en el HUD verde, dos colores para lo mismo).
const COLOR_VIDA := HudEstilo.VIDA
const COLOR_ENERGIA := HudEstilo.ENERGIA
const COLOR_MANA := HudEstilo.MANA
