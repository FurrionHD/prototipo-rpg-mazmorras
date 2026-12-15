# ============================================================
#  inventory_menu.gd  (CanvasLayer creada por codigo desde el jugador)
#  INVENTARIO a pantalla completa (tecla I), con pestañas verticales:
#    1) BOLSA       - lo que llevas de la expedicion (cristales + materiales). Es lo que
#                     PESA. Seleccionas un stack y puedes SOLTARLO al suelo (modal de
#                     cantidad si hay mas de 1); lo soltado se recoge de nuevo con F.
#    2) EQUIPO      - lo del GRUPO que no es de combate, en dos subpestañas: la MOCHILA (sube la
#                     carga) y las HERRAMIENTAS (pico/hoz/hacha). Aqui SI se equipa, a diferencia
#                     de armas y armaduras, que se cambian en el menu [C].
#    3) CONSUMIBLES - pociones: seleccionas una y le das a "Usar".
#    4) MATERIALES  - los ya guardados en el HOGAR (no pesan). Solo consulta.
#    5) ARMAS       - armas/escudos/varitas de tu baul. Solo consulta (equipar: menu C).
#    6) ARMADURAS   - piezas de armadura de tu baul. Solo consulta.
#
#  PAUSA el juego mientras esta abierto (Game.menus_juego.abrir_menu / cerrar_menu), como el menu de
#  personaje: antes solo se congelaba al jugador y los bichos seguian a lo suyo, asi que abrir la
#  bolsa era invitar a que te emboscaran. UI por codigo.
# ============================================================

extends CanvasLayer
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

const TABS := ["Bolsa", "Equipo", "Consumibles", "Materiales", "Armas", "Armaduras"]
# El icono de cada pestaña, en el mismo orden que TABS. Van con icono y SIN texto, como en los
# menus de referencia: seis palabras en fila se leen una a una, seis siluetas se abarcan de un
# vistazo. El nombre no se pierde -- sale escrito arriba a la izquierda, bajo "INVENTARIO", y en el
# tooltip de cada una.
const TAB_ICONOS := ["bolsa", "mochila", "pocion", "mineral", "espada", "coraza"]

# --- LA REJILLA ---
# Lado de una celda. 96 en unidades logicas de 1280 es lo que deja 8-9 columnas con la ficha al
# lado, y ademas es el minimo con el que la banda del pie sigue teniendo sitio para un "x1234".
const LADO_CELDA := 96.0
# Lo que se le reserva a la ficha de la derecha. Suficiente para una fila "etiqueta: valor" sin que
# el valor se parta, y no mas: todo lo que sobre ahi se lo lleva la rejilla.
const ANCHO_FICHA := 360.0
# Minimo de la rejilla antes de que empiece a comerse a la ficha. Cuatro columnas: por debajo de eso
# la cuadricula deja de leerse como cuadricula.
const ANCHO_REJILLA_MIN := 420.0

var _root: Control = null
var _header: VBoxContainer = null   # cabecera FIJA (titulo de la pestaña, peso, avisos)
var _lista: VBoxContainer = null    # cuadricula de stacks, con su propio scroll
var _content: VBoxContainer = null  # ficha del item elegido, con el suyo
var _dinero_lbl: Label = null       # monedas, arriba a la derecha
var _contador_lbl: Label = null     # el "N / M" de la pestaña (peso, luz), al lado del dinero
var _titulo_seccion: Label = null   # el nombre de la pestaña, bajo "Inventario"
var _tab_buttons: Array = []
var _modal: Control = null          # modal de cantidad (null = cerrado)

var _tab: int = 0
var _sel: int = 0                   # indice seleccionado en la cuadricula de la pestaña
var _stacks: Array = []             # stacks visibles de la pestaña actual


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/inventario/. LO NUEVO VA EN SU TEMA, no aqui.
const _TBolsaEquipo = preload("res://scripts/ui/inventario/bolsa_equipo.gd")
var bolsa_equipo: _TBolsaEquipo = _TBolsaEquipo.new(self)   # bolsa, equipo, mochila y herramientas
const _TConsumiblesMat = preload("res://scripts/ui/inventario/consumibles_mat.gd")
var consumibles_mat: _TConsumiblesMat = _TConsumiblesMat.new(self)   # consumibles y materiales
const _TArmasInv = preload("res://scripts/ui/inventario/armas_inv.gd")
var armas_inv: _TArmasInv = _TArmasInv.new(self)   # armas y armaduras y el modal de cantidad
const _TOrdenInv = preload("res://scripts/ui/inventario/orden_inv.gd")
var orden_inv: _TOrdenInv = _TOrdenInv.new(self)   # el orden
const _TFiltrosInv = preload("res://scripts/ui/inventario/filtros_inv.gd")
var filtros_inv: _TFiltrosInv = _TFiltrosInv.new(self)   # los filtros
const _TUsarInv = preload("res://scripts/ui/inventario/usar_inv.gd")
var usar_inv: _TUsarInv = _TUsarInv.new(self)   # usar un objeto
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	layer = 91   # encima del HUD, debajo del menu de personaje (92) y del combate (100)
	process_mode = Node.PROCESS_MODE_ALWAYS   # abrirlo para el arbol: hay que seguir respondiendo
	# Para que el boton de la barra tactil lo encuentre. Un boton de pantalla no puede "pulsar la I":
	# Input.action_press no genera un evento de tecla y este menu escucha eventos, asi que el camino
	# es llamarle a _toggle() directamente.
	add_to_group("menu_inventario")
	# LA PRECARGA de los dibujos de los objetos, en segundo plano y una sola vez por partida (ver
	# SpritesObjeto.precargar): la primera pestaña llena que abras ya los tiene hechos.
	# Diferida, y puede que para entonces este menu ya no este en la escena (se cambia de escena en el
	# mismo fotograma, p. ej. la mazmorra sin partida manda al menu principal): sin arbol no hay precarga.
	(func(): if is_inside_tree(): IconoItem.SpritesObjeto.precargar(get_tree())).call_deferred()
	# LA INTERFAZ SE MONTA AL ABRIRLO (_construir): el jugador crea el inventario en CADA escena y montarlo eran ~3 ms
	# de cada cambio de escena (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true
	# con_lateral = FALSE: las pestañas van en una FILA ARRIBA, no en una columna a la izquierda. Es
	# la forma que tiene el menu en escritorio, y ademas devuelve a la rejilla los 230 px que se
	# comia la columna -- con celdas de 96 eso es una columna entera de objetos mas.
	# En movil la pantalla es la misma: lo unico que cambia entre las dos es donde van las pestañas.
	var m: Dictionary = MenuScaffold.construir(self, "INVENTARIO", "", _cerrar, true, false)
	_root = m["root"]
	_header = m["header"]
	_lista = m["lista"]
	_content = m["content"]
	_dinero_lbl = m["dinero"]

	# LA LINEA DE AVISO, FUERA. El esqueleto la reserva con 22 px de alto AUNQUE ESTE VACIA, a
	# proposito: en los menus de oficio aparece y desaparece con cada mensaje ("Sacas 3 lingotes"),
	# y si no ocupara sitio siempre, el menu entero pegaria un salto cada vez. Este menu no dice
	# nada por ahi -- no llama a MenuScaffold.decir ni una vez --, asi que esos 22 px eran hueco
	# muerto entre las pestañas de arriba y la rejilla.
	(m["aviso"] as Control).visible = false

	# EL REPARTO SE INVIERTE. Por defecto el esqueleto le da a la lista un ancho FIJO (330) y el
	# resto al detalle, que es lo que quiere un menu de fichas largas. Aqui manda la REJILLA: es
	# donde buscas, y cuantas mas columnas quepan menos hay que desplazarse. La ficha se queda con
	# un ancho fijo, el justo para leer sin barrer la vista de un lado a otro.
	var scroll: ScrollContainer = m["lista_scroll"]
	scroll.custom_minimum_size = Vector2(ANCHO_REJILLA_MIN, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_FILL
	_content.custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	(_content.get_parent() as ScrollContainer).size_flags_horizontal = Control.SIZE_FILL
	(_content.get_parent() as ScrollContainer).custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	scroll.resized.connect(_on_lista_redimensionada)

	# LA COLUMNA IZQUIERDA: la fila de subpestañas ENCIMA de la rejilla, dentro de su misma columna.
	#
	# Antes la fila iba en el header, que cruza la pantalla ENTERA por encima de las dos columnas.
	# Eso tenia dos defectos: empujaba hacia abajo tambien a la ficha de la derecha (que se quedaba
	# una linea por debajo del borde de arriba, con un palmo de nada encima), y la fila quedaba
	# centrada respecto a rejilla + ficha, o sea corrida a la derecha respecto a la rejilla que
	# filtra.
	#
	# Metiendola en la columna, la ficha sube hasta arriba del todo y la fila se centra sobre LO QUE
	# FILTRA. Va FUERA del scroll (hermana suya, no hija) para que no se vaya con la rejilla al
	# desplazarse: un filtro que desaparece al bajar es un filtro que hay que ir a buscar.
	var split: BoxContainer = scroll.get_parent()
	split.remove_child(scroll)
	var col_izq := VBoxContainer.new()
	col_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_izq.add_theme_constant_override("separation", 4)
	split.add_child(col_izq)
	split.move_child(col_izq, 0)
	_barra_sub = HBoxContainer.new()
	_barra_sub.alignment = BoxContainer.ALIGNMENT_CENTER
	_barra_sub.add_theme_constant_override("separation", 14)
	col_izq.add_child(_barra_sub)
	col_izq.add_child(scroll)
	# LA BARRA DE ABAJO (orden y filtros) va en esta columna y no cruzando la pantalla: manda sobre
	# la REJILLA, no sobre la ficha, y ponerla debajo de las dos la desconectaria de lo que cambia.
	_barra_pie = HBoxContainer.new()
	_barra_pie.add_theme_constant_override("separation", 10)
	col_izq.add_child(_barra_pie)

	var barra_tabs: HBoxContainer = m["side"]
	barra_tabs.add_theme_constant_override("separation", 14)
	for i in TABS.size():
		var b: Button = _pestana_icono(TAB_ICONOS[i], TABS[i])
		b.pressed.connect(_on_tab.bind(i))
		barra_tabs.add_child(b)
		_tab_buttons.append(b)

	var barra: BoxContainer = barra_tabs.get_parent()

	# EL TITULO EN DOS LINEAS: "Inventario" pequeño y gris encima del nombre de la seccion, grande.
	# Es lo que sustituye a la cabecera que habia debajo de las pestañas -- alli el titulo de la
	# pestaña ocupaba una linea entera de la pantalla para decir lo mismo. Y hace falta: con las
	# pestañas en icono, este es el sitio donde pone en que seccion estas.
	# La etiqueta que trae el esqueleto se esconde en vez de borrarse: un Control oculto no ocupa
	# sitio en un contenedor, asi que basta con eso y no hay que tocar construir().
	(barra.get_child(0) as Control).visible = false
	var titulo := VBoxContainer.new()
	titulo.add_theme_constant_override("separation", 0)
	_titulo_seccion = Label.new()
	var chico := Label.new()
	chico.text = "Inventario"
	chico.add_theme_font_size_override("font_size", 11)
	chico.add_theme_color_override("font_color", MenuScaffold.GRIS)
	titulo.add_child(chico)
	_titulo_seccion.add_theme_font_size_override("font_size", 20)
	_titulo_seccion.add_theme_color_override("font_color", AMBAR)
	titulo.add_child(_titulo_seccion)
	barra.add_child(titulo)
	barra.move_child(titulo, 1)

	# PESTAÑAS CENTRADAS DE VERDAD, EN LA MITAD DE LA PANTALLA.
	#
	# Dentro de la barra no se puede: la barra es [titulo][tabs][hueco][contador][dinero][✕], asi que
	# "centrar" ahi dentro es centrar en el hueco que sobra entre el titulo y el dinero -- y como esos
	# dos no miden lo mismo, la fila quedaba corrida a la izquierda. Y encima se movia sola: el
	# contador cambia de ancho al cambiar de pestaña, asi que las pestañas BAILABAN de sitio al
	# pulsarlas.
	#
	# Se sacan de la barra y se cuelgan de la raiz, en un CenterContainer que ocupa todo el ancho.
	# Asi el centro es el de la pantalla, es el MISMO que el de las subpestañas de abajo (que ya
	# estaban centradas a todo lo ancho: por eso las dos filas no coincidian), y no depende de lo
	# que midan sus vecinos.
	barra.remove_child(barra_tabs)
	var centrador := CenterContainer.new()
	centrador.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	centrador.offset_top = 16.0
	centrador.offset_bottom = 16.0 + MenuScaffold.LADO_ICONO
	# Que no robe los clics de lo que hay debajo (el CenterContainer ocupa todo el ancho): los
	# botones de dentro los siguen recibiendo, porque un hijo con MOUSE_FILTER_STOP manda sobre el
	# IGNORE del padre.
	centrador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centrador)
	centrador.add_child(barra_tabs)

	# EL CONTADOR de la pestaña (peso de la bolsa, luz que queda). NO es informacion del objeto -- es
	# del estado del grupo -- asi que no cabe en la ficha de la derecha; va arriba con el dinero,
	# que es justo donde la referencia pone su "Cantidad de artefactos: 229/3000".
	_contador_lbl = Label.new()
	_contador_lbl.add_theme_font_size_override("font_size", 15)
	_contador_lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.90))

	# LAS MONEDAS, A LA BARRA DE ARRIBA. El esqueleto las cuelga ANCLADAS bajo la esquina de la ✕,
	# que es donde van cuando la ✕ flota sobre la pantalla; pero con la barra superior la ✕ vive
	# dentro de la barra, asi que las monedas se quedaban solas flotando en mitad de la cabecera y en
	# cuerpo 22, gritando. Aqui pasan a ser una pieza mas de la barra, al lado de la ✕.
	_dinero_lbl.get_parent().remove_child(_dinero_lbl)
	_dinero_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_dinero_lbl.custom_minimum_size = Vector2.ZERO
	_dinero_lbl.add_theme_font_size_override("font_size", 15)
	# Los dos, justo ANTES de la ✕, que es el ultimo hijo de la barra.
	for l in [_contador_lbl, _dinero_lbl]:
		barra.add_child(l)
		barra.move_child(l, barra.get_child_count() - 2)


# ESC va en _input y CONSUME el evento: _input corre SIEMPRE antes que _unhandled_input, asi que el
# menu de PAUSA (que escucha ahi) no llega a ver la tecla y no se abre por detras al cerrar la bolsa.
func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not event.is_action_pressed(&"cancelar"):
		return
	# Primero el modal que haya encima (cantidad, orden, filtros) y solo despues la bolsa: si no,
	# el primer Esc cerraria el menu entero por debajo del modal.
	if _modal != null:
		armas_inv._cerrar_modal()
	elif _modal_capa != null:
		filtros_inv._cerrar_modal_barra()
	else:
		_cerrar()
	get_viewport().set_input_as_handled()


# La I va en _unhandled_key_input y NO en _input, por lo mismo que las teclas de dev (ver la cabecera
# de Game._unhandled_key_input): un LineEdit con el foco CONSUME la tecla y aqui no llega, asi que
# escribir ya no abre la bolsa por encima. Game.modales.escribiendo() es el cinturon explicito encima de eso.
# No lo devuelvas a _input.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if Game.modales.escribiendo():
		return   # con el foco en un campo de texto, una tecla es una LETRA y no un atajo
	if event.is_action_pressed(&"inventario"):
		_toggle()


func _toggle() -> void:
	_construir()
	if not _root.visible:
		# No abrir sobre un combate/extraccion, ni con el panel DEBUG, ni encima de OTRO MENU. Lo del
		# otro menu antes lo tapaba la pausa del arbol ("con el menu de personaje abierto esto ni
		# corre"), pero en MULTI nada pausa: la bolsa se abria encima de la tienda. hay_modal() cubre
		# la pila entera.
		if Game._active_layer != null or Game.partidas.debug_panel_open or Game.modales.hay_modal():
			return
		_set_open(true)
	else:
		_set_open(false)


func _cerrar() -> void:
	_set_open(false)


func _set_open(open: bool) -> void:
	_construir()
	if open != _root.visible:
		Sonido.menus.pedir("inv_abrir" if open else "inv_cerrar")
	_root.visible = open
	if open:
		Game.menus_juego.abrir_menu(self)    # para el mundo entero: nada de que te embosquen con la bolsa abierta
	else:
		Game.menus_juego.cerrar_menu(self)
	if not open:
		armas_inv._cerrar_modal()
		filtros_inv._cerrar_modal_barra()
		return
	_tab = 0
	_sel = 0
	_rebuild()


func _on_tab(i: int) -> void:
	_tab = i
	_sel = 0
	_rebuild()


# Guardia de REENTRADA. Un _rebuild puede entrar mientras otro esta a medias (el focus_exited de un
# stepper al liberarlo, las señales de red, un _on_* que espera en un await), y entonces el de dentro
# pinta su panel y el de fuera apila el suyo debajo: el menu salia DUPLICADO. Es el mismo guardia que
# lleva el herrero desde que se cazo alli.
var _reconstruyendo := false
# El rebuild viene de PULSAR una celda: la rejilla ya esta pintada y no se rehace (solo se marca la
# celda y se repintan la ficha y la cabecera). Si se rehiciera, el scroll saltaria arriba del todo.
var _solo_seleccion := false

func _rebuild() -> void:
	if _reconstruyendo:
		return
	_construir()
	_reconstruyendo = true
	# El baul se cuenta UNA vez por repintado (ver Game.mejora.abrir_recuento_hogar).
	Game.mejora.abrir_recuento_hogar()
	_rebuild_real()
	Game.mejora.cerrar_recuento_hogar()
	_reconstruyendo = false


func _rebuild_real() -> void:
	_dinero_lbl.text = "%d monedas" % Game.money
	# El contador arranca VACIO en cada pasada: cada pestaña pone el suyo (o ninguno) llamando a
	# _contador(). Si no se limpiara aqui, el peso de la bolsa se quedaria pegado arriba al pasarse
	# a la pestaña de armas.
	_contador("")
	# El nombre de la seccion, arriba a la izquierda bajo "Inventario". Las subpestañas lo afinan
	# despues (Equipo -> "Farolillo"), que es la unica forma de saber donde estas con las pestañas
	# en icono.
	_titulo_seccion.text = TABS[clampi(_tab, 0, TABS.size() - 1)]
	# La fila de subpestañas vive fuera del header, asi que vaciar() no se la lleva: si no se vacia
	# aqui, las tres de Equipo se quedaban encima de la rejilla de la Bolsa. La pestaña que tenga
	# subpestañas la vuelve a poner en su _build.
	_subpestanas([], [], -1, Callable())
	for zona in ([_header, _content] if _solo_seleccion else [_header, _lista, _content]):
		MenuScaffold.vaciar(zona)
	_preview_pintado = Callable()   # lo vuelve a poner _grid_detail si esta pasada pinta rejilla
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).button_pressed = (i == _tab)
	match _tab:
		0: bolsa_equipo._build_bolsa()
		1: bolsa_equipo._build_equipo()
		2: consumibles_mat._build_consumibles()
		3: consumibles_mat._build_materiales()
		4: armas_inv._build_armas()
		5: armas_inv._build_armaduras()
	# AL FINAL: los recuentos del embudo salen de _stacks_sin_filtrar, que lo deja _aplicar() dentro
	# del _build de la pestaña. Pintada antes, saldrian todos a cero.
	filtros_inv._pintar_barra_pie()


# El contador de arriba a la derecha: el estado del GRUPO en esta pestaña (peso de la bolsa, luz
# que queda), que no es de ningun objeto y por eso no cabe en la ficha. Texto vacio = no se enseña.
# 'alerta' lo pinta en rojo (sobrecargado, sin caña, sin luz).
func _contador(txt: String, alerta: bool = false) -> void:
	_contador_lbl.text = txt
	_contador_lbl.visible = txt != ""
	_contador_lbl.add_theme_color_override("font_color",
		Color(1.0, 0.52, 0.52) if alerta else Color(0.78, 0.82, 0.90))


# ============================================================
#  Helpers de UI
# ============================================================

# AMBAR: el color de titulo de siempre, para lo que no tiene rareza (un stack de materiales, el
# nombre de la pestaña...).
const AMBAR := Color(0.95, 0.72, 0.36)

# Devuelve el Label para poder colgarle cosas encima (ver _titulo_rareza).
func _title(vb: VBoxContainer, txt: String, color: Color = AMBAR) -> Label:
	return MenuScaffold.titulo(vb, txt, 16, color)


# Titulo de una pieza de EQUIPO: su NOMBRE con el color de su rareza y los destellos centelleando
# SOBRE el propio nombre. Es lo mismo dicho de tres maneras (el escalon escrito, el color y el
# brillo) en el mismo sitio, que es donde miras primero.
#
# Los destellos son HIJOS del Label, no una banda debajo: los hijos de un CanvasItem se dibujan
# DESPUES del padre, asi que caen por encima del texto. Y al ser hijos heredan su colocacion, que es
# lo unico que hace que sigan al nombre cuando el contenedor lo mueve.
#
# Aqui NO va una fila "Tier / rareza": Game.escaparate.item_display_name YA termina en "· T1 Obra maestra", asi
# que esa fila repetia el titulo palabra por palabra.
#
# Las particulas van en la ficha (= UN objeto protagonista) y NO en la cuadricula de la izquierda:
# alli hay 20-40 botones a la vez y serian ruido y coste por nada.
func _titulo_rareza(vb: VBoxContainer, item: Resource, sufijo: String = "") -> void:
	MenuScaffold.titulo_item(vb, Game.escaparate.item_display_name(item) + sufijo,
		Game.escaparate.color_rareza_de(item), Game.escaparate.intensidad_rareza_de(item))


# EL BANNER de la ficha: el objeto en grande justo debajo de su nombre. Va SIEMPRE, en las ocho
# pestañas, y es lo que hace de puente entre las dos mitades de la pantalla: la celda que acabas de
# pulsar reaparece aqui a lo grande, asi que no hay que ir a comprobar a la rejilla si le has dado a
# la que querias. La etiqueta de arriba dice de QUE tipo de cosa se trata, como en la referencia.
func _banner(vb: VBoxContainer, item: Resource, cantidad: int, etiqueta: String) -> void:
	MenuScaffold._TPastillasModal.banner_item(vb, item, ("× %d" % cantidad) if cantidad > 0 else "", etiqueta)


# Lo mismo para un MATERIAL, con su color de RANGO en vez de rareza (ver MaterialData.rango_color):
# gris/verde/azul para lo que se recolecta, hasta morado en las babas y amarillo en los nucleos.
# Un cristal no entra: tiene su propia escala de categoria/calidad.
func _titulo_material(vb: VBoxContainer, modelo: Resource, texto: String) -> void:
	var data: MaterialData = (modelo as MaterialItem).data if modelo is MaterialItem else null
	if data == null:
		_title(vb, texto)
		return
	MenuScaffold.titulo_item(vb, texto, data.color_rango(), data.rango_intensidad())


func _row(vb: VBoxContainer, etiqueta: String, valor: String, color_valor: Variant = null) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var k := Label.new()
	k.text = etiqueta
	k.custom_minimum_size = Vector2(200, 0)   # 200: cabe "Penalización a la esquiva" en una línea (medido, 06/11)
	k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	k.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	row.add_child(k)
	var v := Label.new()
	v.text = MenuScaffold._TPiezasMenu.valor_es(valor)   # coma decimal y espacio antes del % (pase de textos 06/11)
	if color_valor is Color:
		v.add_theme_color_override("font_color", color_valor)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Sin esto una linea larga (p.ej. el resumen() del material) se sale del ancho y, como
	# el scroll horizontal esta apagado, se recorta en el borde y arrastra a toda la columna.
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(v)
	vb.add_child(row)

func _note(vb: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", Color(0.6, 0.63, 0.7))
	l.add_theme_font_size_override("font_size", 11)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Sin ancho MINIMO: en el panel de detalle (estrecho) empujaria la columna fuera de la
	# pantalla. Que se ajuste al hueco y parta las lineas.
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(l)


# ============================================================
#  LAS PESTAÑAS
#  Sin caja: solo el contenido y un SUBRAYADO en la activa. El boton del tema es un ladrillo de
#  44 px con borde, y seis de esos en fila parecen seis botones de accion en vez de seis solapas de
#  un archivador. Lo que dice cual esta abierta es la linea de abajo, como en un navegador.
# ============================================================

# El COLOR de una pestaña apagada y el LADO del icono viven en MenuScaffold desde que el menu del
# maestro monta la misma fila: MenuScaffold._TPiezasMenu.TAB_APAGADA y MenuScaffold._TPiezasMenu.LADO_TAB.
# La fila de subpestañas: vive en la columna IZQUIERDA, encima de la rejilla y fuera de su scroll
# (ver el montaje en _ready). Se construye una vez y cada pestaña la rellena o la deja vacia.
var _barra_sub: HBoxContainer = null


# PESTAÑA CON ICONO (la fila de arriba). El icono se dibuja encima del boton, no como textura: los
# iconos del proyecto son funciones de dibujo (ver iconos.gd) para que se vean igual en Windows y en
# el movil, sin depender de que el aparato tenga una fuente con emoji.
#
# El NOMBRE va en el tooltip y, sobre todo, escrito arriba a la izquierda bajo "Inventario": una
# fila de seis iconos pelados sin ningun sitio donde leer que es cada uno seria un acertijo.
func _pestana_icono(icono: String, nombre: String) -> Button:
	# La implementacion se mudo a MenuScaffold cuando el menu del maestro necesito la misma fila.
	# Aqui se queda el nombre corto, que es el que usan las llamadas de este menu.
	return MenuScaffold._TPiezasMenu.pestana_icono(icono, nombre)


# La fila de SUBpestañas, con icono igual que la de arriba y centrada en el mismo eje (las dos van
# al centro de la pantalla entera, asi que caen una debajo de la otra). Va en el header, que es lo
# unico que queda ahi dentro: el resto de la cabecera se fue a la ficha o al contador de arriba.
#
# El nombre de la subpestaña activa se lee arriba a la izquierda, donde el de la seccion: con las
# dos filas en icono, ese rotulo es el unico sitio donde pone donde estas, y por eso lo pisa la
# subpestaña (en Equipo, saber que estas en "Farolillo" dice mas que saber que estas en "Equipo").
# Monta la fila de subpestañas de la columna izquierda. La vacia siempre, asi que una pestaña sin
# subpestañas (la bolsa, los consumibles) simplemente no la llama y la fila desaparece: su
# contenedor se queda a cero de alto y la rejilla sube.
func _subpestanas(nombres: Array, iconos: Array, activa: int, pulsado: Callable) -> void:
	for b in _barra_sub.get_children():
		_barra_sub.remove_child(b)
		b.queue_free()
	for i in nombres.size():
		var b: Button = _pestana_icono(String(iconos[i]), String(nombres[i]))
		b.button_pressed = (i == activa)
		b.pressed.connect(pulsado.bind(i))
		_barra_sub.add_child(b)


# Cuantas columnas caben en el ancho que tenga la rejilla AHORA MISMO. Se mide en vez de fijarla
# porque el ancho depende de la ventana (y en movil, de la orientacion): con un numero fijo, o
# sobraba media columna de hueco o la ultima se salia por el borde -- y el scroll horizontal esta
# apagado, asi que salirse significa que no hay forma de llegar a esa columna.
#
# El 6.0 es la separacion entre celdas de rejilla_objetos. Se cuenta una de mas y se resta, que es
# la cuenta de "n celdas y n-1 huecos" puesta del derecho.
func _columnas() -> int:
	var ancho: float = _lista.size.x
	if ancho <= 1.0:
		ancho = ANCHO_REJILLA_MIN   # primera pasada: aun no lo ha colocado el contenedor
	return maxi(2, int(floorf((ancho + 6.0) / (LADO_CELDA + 6.0))))


# Cuando la ventana cambia de ancho, la cuenta de columnas cambia con ella y hay que rehacer la
# rejilla. Se reconstruye SOLO si el numero de columnas ha cambiado de verdad: 'resized' salta en
# cada pixel de un arrastre de ventana, y reconstruir el menu entero 60 veces por segundo se nota.
var _cols_pintadas: int = 0

func _on_lista_redimensionada() -> void:
	if not _root.visible:
		return
	if _columnas() == _cols_pintadas:
		return
	_rebuild()


# La cuadricula va a la columna de la LISTA (con su scroll: la bolsa se llena) y la ficha al
# panel de DETALLE (con el suyo). La cabecera se queda quieta arriba.
#
# 'piezas' son los diccionarios que pide MenuScaffold._TRejillas.rejilla_objetos, y salen SIEMPRE de _stacks en
# el mismo orden: es lo que garantiza que la celda que pulsas y la ficha que sale sean la misma cosa.
# La ficha pintada y de que pestaña: es lo que repite el atajo de _pick.
var _preview_pintado: Callable = Callable()
var _tab_pintado: int = -1

func _grid_detail(piezas: Array, preview: Callable) -> void:
	_preview_pintado = Callable() if piezas.is_empty() else preview
	_tab_pintado = _tab
	if piezas.is_empty():
		# Las columnas se apuntan TAMBIEN sin rejilla que pintar (ver taller_menu.grid_detail): si no,
		# el 'resized' siguiente pide otro rebuild, que vuelve a no pintar rejilla, y el menu se
		# repinta sin parar dentro del mismo fotograma. Aqui ademas _on_lista_redimensionada llama a
		# _rebuild() sin diferir, o sea que la recursion es inmediata.
		_cols_pintadas = _columnas()
		_note(_content, "(vacío)")
		return
	_sel = clampi(_sel, 0, piezas.size() - 1)
	if not (_solo_seleccion and MenuScaffold._TRejillas.marcar_en_rejilla(_lista, _sel)):
		MenuScaffold.vaciar(_lista)   # no habia rejilla que marcar: se pinta entera
		_cols_pintadas = _columnas()
		MenuScaffold._TRejillas.rejilla_objetos(_lista, piezas, _sel, _pick, _cols_pintadas, LADO_CELDA)
	preview.call(_content)


# Una celda: el objeto, lo que va en su banda y el texto largo del tooltip. 'marca' es la etiqueta
# de esquina (PUESTA, la que lleva un compañero...).
func _pieza(modelo: Resource, pie: String, tooltip: String, marca: String = "") -> Dictionary:
	return {"item": modelo, "pie": pie, "tooltip": tooltip, "marca": marca, "activo": true}


# Las celdas de una lista de stacks {modelo, cantidad}: la banda lleva el "xN" y el tooltip el
# nombre entero (que en la celda no cabe y en la rejilla vieja era lo unico que habia).
func _piezas_stacks(stacks: Array) -> Array:
	var out: Array = []
	for s in stacks:
		var n: int = int(s["cantidad"])
		out.append(_pieza(s["modelo"], "x%d" % n,
			"%s  ×%d" % [_nombre_item(s["modelo"]).replace("\n", " "), n]))
	return out


func _pick(i: int) -> void:
	_sel = i
	Sonido.menus.pedir("inv_seleccionar")
	# EL ATAJO DEL CLIC: la rejilla pintada ya es la de _stacks, asi que basta con marcar la celda y repintar la
	# ficha. Volver por _rebuild agrupaba, ordenaba y rotulaba la pestaña entera para nada (Materiales con el baul
	# real: 702 montones de 18.000 materiales, 23 ms por clic).
	if not _reconstruyendo and _preview_pintado.is_valid() and _tab_pintado == _tab and i >= 0 			and i < _stacks.size() and MenuScaffold._TRejillas.marcar_en_rejilla(_lista, i):
		_reconstruyendo = true
		Game.mejora.abrir_recuento_hogar()
		MenuScaffold.vaciar(_content)
		_preview_pintado.call(_content)
		Game.mejora.cerrar_recuento_hogar()
		_reconstruyendo = false
		return
	_solo_seleccion = true
	_rebuild()
	_solo_seleccion = false


# ============================================================
#  Stacks (agrupacion de items iguales)
# ============================================================

# Agrupa una lista de Cristal/MaterialItem en stacks {modelo, cantidad}.
func _agrupar(items: Array) -> Array:
	return Monton.agrupar(items)   # la comun: misma clave que el baul, sumando el n de cada monton


# El TAMAÑO entra en la clave (a 0,1 cm): dos peces de la misma especie con tallas distintas NO son el mismo
# item y no pueden apilarse. Si se apilaran, el de 61 cm y el de 12 se venderian al mismo precio.
func _clave_item(it: Resource) -> String:
	var k: String = Monton.clave_de(it)
	return k if k != "" else "?"


func _nombre_item(it: Resource) -> String:
	if it is Cristal:
		var c := it as Cristal
		return "Cristal de categoría %d\n(%s)" % [c.categoria, c.calidad_texto()]
	if it is MaterialItem:
		var m := it as MaterialItem
		# nombre_mostrado() lleva ya la talla y la corona del record; en todo lo que no es pescado
		# devuelve el nombre a secas.
		return "%s\n(%s)" % [m.nombre_mostrado(), m.calidad_texto()]
	if it is ConsumableData:
		return (it as ConsumableData).nombre
	return "?"
var _barra_pie: HBoxContainer = null
var _modal_capa: Control = null   # el modal de orden/filtros abierto (null = ninguno)
