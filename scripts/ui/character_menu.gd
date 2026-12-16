# ============================================================
#  character_menu.gd  (CanvasLayer creada por codigo desde el jugador)
#  Menu de PERSONAJE a pantalla completa, tecla C. Rehecho con la misma forma que el inventario
#  (ver inventory_menu.gd y las capturas de referencia):
#
#    [Personaje]        ( ⚔ ✦ ◈ 🛡 ✳ )        (◍)(◍)(◍)(◍)   ✕
#    [ NOMBRE ]          las 5 secciones        el grupo
#    ──────────────────────────────────────────────────────────
#              ( subpestañas )        ┌──────────────────────┐
#               el MUÑECO / la        │ la FICHA de lo que   │
#               rejilla de la         │ tengas elegido       │
#               seccion               └──────────────────────┘
#
#  LAS CINCO SECCIONES:
#    1) DETALLES  - el muñeco y sus barras; a la derecha, [Atributos | Habilidades]. Los atributos
#                   cambian segun el arma (con baston salen los MAGICOS), y la lupa abre el detalle
#                   entero, fisico y magico, lleves lo que lleves.
#    2) ARMA      - principal y secundaria. "Cambiar" abre la rejilla del baul.
#    3) HABILIDADES - las que llevas equipadas por el arma. Con hechizos, subpestañas
#                   [Habilidades | Magias]; sin ellos la fila no aparece.
#    4) ARMADURA  - las 5 piezas. Igual que las armas: celda -> ficha -> Cambiar.
#    5) DESARROLLO - desarrollos y pasivas. Subpestañas solo si tienes de las dos clases; sin nada,
#                   sale Desarrollo vacio con su explicacion.
#
#  Cambiar de equipo, SOLO EN EL PUEBLO. Pausa el juego mientras esta abierto.
#
#  DONDE ESTAN LOS NUMEROS: en ningun sitio de aqui. Todo sale de Game.ficha.crear_player_combatant y de
#  las filas_* de MenuScaffold, que es la MISMA fuente que la ficha de detalle del combate
#  (combate_detalle.gd). Dos pantallas, un solo juego de formulas: si se reescribiera una cuenta
#  aqui, las dos empezarian a decir cosas distintas del mismo personaje sin dar ningun error.
# ============================================================

extends CanvasLayer
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

# Por preload y no por class_name: un class_name nuevo obliga a pasar por --import antes de que lo
# vean las herramientas headless, y sin eso se cuelgan sin decir por que.
const RetratoPieza = preload("res://scripts/ui/retrato_pieza.gd")

# --- LAS SECCIONES (la columna de la izquierda) ---
#
# LOS NOMBRES SON LOS DEL JUEGO. De otras pantallas se copia el REPARTO (columna de secciones a la
# izquierda, gente arriba, ficha a la derecha) y nada mas: los nombres que traian no significaban
# nada aqui y estuvieron puestos por copiarlos sin pensar. Cada seccion se llama como lo que hay
# dentro, y punto.
#
# OJO con "Habilidades": aqui son las del ARMA (las que enseña el maestro). Las cinco de DanMachi
# —Fuerza, Resistencia, Destreza, Agilidad, Magia— se llaman en todo el juego "habilidades BASICAS",
# y asi se llama tambien su pagina dentro de Ficha. Dos cosas parecidas con el mismo nombre a secas
# no las distingue nadie.
const SECCIONES := ["Ficha", "Armas", "Armadura", "Habilidades", "Desarrollo"]   # Armadura antes que Habilidades (08/10, lo pidio el usuario)
const SECCION_ICONOS := ["persona", "espada", "coraza", "habilidades", "flor"]
const SEC_FICHA := 0
const SEC_ARMAS := 1
const SEC_HABILIDADES := 3
const SEC_ARMADURA := 2
const SEC_DESARROLLO := 4

# --- MEDIDAS ---
# Las mismas que el inventario, y por el mismo motivo: estan calibradas a las unidades logicas de
# 1280x720 (ver project.godot) y las dos pantallas tienen que verse hermanas.
const LADO_CELDA := 96.0
const ANCHO_FICHA := 360.0
const ANCHO_REJILLA_MIN := 420.0
# Ancho MINIMO de la vitrina de Cambiar (la pieza en grande del centro). Es minimo y no fijo: la
# vitrina se queda con todo el hueco entre la rejilla y la ficha, que es donde tiene que lucirse.
const ANCHO_VITRINA := 260.0
# En Cambiar la rejilla va a CUATRO columnas fijas, y no a las que quepan: con la vitrina en medio
# lo que se mira es la pieza grande, y la rejilla es solo el catalogo de donde se elige.
const COLUMNAS_CAMBIO := 4
const AMBAR := Color(0.95, 0.72, 0.36)
const GRIS := Color(0.6, 0.63, 0.7)

var _root: Control = null
var _header: VBoxContainer = null
var _lista: VBoxContainer = null      # la columna del centro (rejilla / muñeco)
var _content: VBoxContainer = null    # la ficha de la derecha
var _barra_sub: HBoxContainer = null  # la fila de subpestañas (vacia = no se ve)
# LOS HUECOS DEL KIT, FIJOS encima del scroll (decision del usuario, 21/09/2026): al bajar por la lista
# de lo que puedes equipar, las ranuras se quedan a la vista, que es adonde las vas a arrastrar.
var _kit_fijo: VBoxContainer = null
var _titulo_seccion: Label = null     # el NOMBRE de quien estas mirando, arriba de la columna
var _fila_retratos: HBoxContainer = null
var _scroll_retratos: ScrollContainer = null   # con toda la plantilla no cabe en una fila
var _tab_buttons: Array = []
var _modal: Control = null            # el modal de la lupa / de robo (null = ninguno)
# La caja del muñeco, para poder ESCONDERLA mientras hay un modal abierto. Hace falta porque el
# muñeco va con z_as_relative = false (ver muneco_jugador.gd: sus capas se ordenan entre si con
# z_index absoluto, que es lo que las mantiene bien apiladas), y un z absoluto no se entera de que
# hay un panel de UI por encima: la figura se dibujaba ENCIMA del modal de la lupa. Taparlo con un
# velo mas opaco no serviria — el z manda sobre el orden del arbol.
var _caja_muneco: Control = null
# LA PANTALLA DE CAMBIAR va limpia: sin la columna de secciones ni la fila de retratos, que ahi solo
# estorban (estas eligiendo UNA pieza para UNA persona). Se esconden y vuelven al salir.
var _lateral: Control = null
var _col_centro: Control = null   # la columna de la rejilla: en Cambiar se estrecha a COLUMNAS_CAMBIO
var _cab_cambio: VBoxContainer = null
var _cab_cambio_que: Label = null
var _cab_cambio_quien: Label = null
var _vitrina: Control = null
var _vitrina_item: Resource = null   # lo que pinta la vitrina: el candidato marcado
var _vitrina_pieza: TextureRect = null   # su retrato (ver retrato_pieza.gd), encima del halo

var _sec: int = SEC_FICHA
# A QUIEN le estas mirando la ficha (indice en Game.party). Con companeros este menu deja de ser "tu
# ficha" y pasa a ser la de cualquiera de los tuyos: la fila de retratos elige, y todo lo que se
# pinta debajo sale de _pj().
var _pj_sel: int = 0
var _pagina: int = 0    # Detalles: 0 = atributos, 1 = habilidades
var _sub: int = 0       # subpestaña (Habilidades: hab/magias; Desarrollo: desarrollos/pasivas)
var _sel: int = 0       # lo elegido en la rejilla del centro
var _cambiando: bool = false   # Arma/Armadura: estas eligiendo pieza del baul
var _cand: int = 0      # el candidato dentro de ese catalogo


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/personaje/. LO NUEVO VA EN SU TEMA, no aqui.
const _TPaginasPj = preload("res://scripts/ui/personaje/paginas_pj.gd")
var paginas_pj: _TPaginasPj = _TPaginasPj.new(self)   # detalles y paginas
const _TArmaPj = preload("res://scripts/ui/personaje/arma_pj.gd")
var arma_pj: _TArmaPj = _TArmaPj.new(self)   # el arma
const _TKitPj = preload("res://scripts/ui/personaje/kit_pj.gd")
var kit_pj: _TKitPj = _TKitPj.new(self)   # el kit
const _TArmaduraDesarrollo = preload("res://scripts/ui/personaje/armadura_desarrollo.gd")
var armadura_desarrollo: _TArmaduraDesarrollo = _TArmaduraDesarrollo.new(self)   # armadura y desarrollo
const _TStatsPj = preload("res://scripts/ui/personaje/stats_pj.gd")
var stats_pj: _TStatsPj = _TStatsPj.new(self)   # los numeros
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	layer = 92   # encima del inventario (91), debajo del combate (100)
	process_mode = Node.PROCESS_MODE_ALWAYS   # abrirlo pausa el arbol: hay que seguir respondiendo
	add_to_group("menu_personaje")   # lo busca el boton de la barra tactil (ver hud.gd)
	# LA INTERFAZ SE MONTA AL ABRIRLO (_construir): el jugador crea este menu en CADA escena y montarlo eran ~2 ms de
	# cada cambio de escena (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true

	# con_lateral = TRUE: las secciones van en COLUMNA A LA IZQUIERDA, con su icono y su NOMBRE
	# escrito. Es el reparto de la pantalla de referencia, y aqui hace mas falta todavia que alli:
	# cinco iconos pelados en fila no dicen cual es cual, y esta pantalla no es un catalogo que se
	# hojea (donde el icono basta), sino cinco sitios distintos a los que se va a buscar algo
	# concreto. Lo que va ARRIBA es la GENTE, que es la otra cosa que se elige.
	var m: Dictionary = MenuScaffold.construir(self, "PERSONAJE", "", _cerrar, false, true)
	_root = m["root"]
	_header = m["header"]
	_lista = m["lista"]
	_content = m["content"]

	# LA LINEA DE AVISO, FUERA: el esqueleto le reserva 22 px aunque este vacia (para que los menus de
	# oficio no peguen un salto cada vez que dicen algo), y esta pantalla no dice nada por ahi.
	(m["aviso"] as Control).visible = false

	# EL REPARTO SE INVIERTE, igual que en el inventario: manda el centro (el muñeco, la rejilla) y la
	# ficha se queda con un ancho fijo, el justo para leer una fila "etiqueta: valor" sin barrer la
	# vista de un lado a otro.
	var scroll: ScrollContainer = m["lista_scroll"]
	scroll.custom_minimum_size = Vector2(ANCHO_REJILLA_MIN, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_FILL
	_content.custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	(_content.get_parent() as ScrollContainer).size_flags_horizontal = Control.SIZE_FILL
	(_content.get_parent() as ScrollContainer).custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	scroll.resized.connect(_on_centro_redimensionado)

	# LA COLUMNA DEL CENTRO: la fila de subpestañas ENCIMA y FUERA del scroll (hermana suya, no hija),
	# para que no se vaya con el contenido al desplazarse. Un selector que desaparece al bajar es un
	# selector que hay que ir a buscar.
	var split: BoxContainer = scroll.get_parent()
	split.remove_child(scroll)
	var col_centro := VBoxContainer.new()
	_col_centro = col_centro
	col_centro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_centro.add_theme_constant_override("separation", 4)
	split.add_child(col_centro)
	split.move_child(col_centro, 0)
	# LA CABECERA DE CAMBIAR ("Cambiar armadura" sobre el nombre de quien), solo dentro de Cambiar. Esa
	# pantalla esconde la columna de secciones —que es donde vive el titulo de siempre—, asi que
	# sin esto no quedaria escrito en ningun sitio que estas haciendo ni a quien.
	_cab_cambio = VBoxContainer.new()
	_cab_cambio.add_theme_constant_override("separation", 0)
	_cab_cambio.visible = false
	_cab_cambio_que = Label.new()
	_cab_cambio_que.add_theme_font_size_override("font_size", 11)
	_cab_cambio_que.add_theme_color_override("font_color", GRIS)
	_cab_cambio.add_child(_cab_cambio_que)
	_cab_cambio_quien = Label.new()
	_cab_cambio_quien.add_theme_font_size_override("font_size", 20)
	_cab_cambio_quien.add_theme_color_override("font_color", AMBAR)
	_cab_cambio.add_child(_cab_cambio_quien)
	col_centro.add_child(_cab_cambio)
	_barra_sub = HBoxContainer.new()
	_barra_sub.alignment = BoxContainer.ALIGNMENT_CENTER
	_barra_sub.add_theme_constant_override("separation", 14)
	col_centro.add_child(_barra_sub)
	_kit_fijo = VBoxContainer.new()
	_kit_fijo.add_theme_constant_override("separation", 4)
	_kit_fijo.visible = false
	col_centro.add_child(_kit_fijo)
	col_centro.add_child(scroll)

	# LA VITRINA: la pieza en grande entre la rejilla y la ficha, solo dentro de Cambiar. Es lo que
	# confirma de un vistazo que lo que has tocado es lo que querias, sin leer la ficha.
	_vitrina = Control.new()
	_vitrina.custom_minimum_size = Vector2(ANCHO_VITRINA, 0)
	_vitrina.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vitrina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitrina.visible = false
	_vitrina.draw.connect(arma_pj._pintar_vitrina)
	_vitrina.resized.connect(_vitrina.queue_redraw)
	# EL RETRATO, en su nodo propio (ver RetratoPieza.nodo). Lo coloca _pintar_vitrina, que es quien
	# sabe donde cae el aro.
	_vitrina_pieza = RetratoPieza.nodo()
	_vitrina.add_child(_vitrina_pieza)
	split.add_child(_vitrina)
	split.move_child(_vitrina, 1)

	# --- LA COLUMNA DE SECCIONES (izquierda) ---
	var col_tabs: VBoxContainer = m["side"]
	col_tabs.add_theme_constant_override("separation", 2)
	for i in SECCIONES.size():
		var b: Button = _pestana_lateral(SECCION_ICONOS[i], SECCIONES[i])
		b.pressed.connect(_on_seccion.bind(i))
		col_tabs.add_child(b)
		_tab_buttons.append(b)

	# EL TITULO DE LA COLUMNA, en dos lineas: "Personaje" pequeño y gris sobre el NOMBRE de quien
	# tienes delante. El nombre y no la palabra "PERSONAJE": con un grupo, saber de quien es la ficha
	# importa mas que saber que es una ficha. En que seccion estas ya lo dice la pestaña marcada.
	# La etiqueta del esqueleto se esconde en vez de borrarse: un Control oculto no ocupa sitio en un
	# contenedor, asi que basta con eso y no hay que tocar construir().
	var lateral: BoxContainer = col_tabs.get_parent()
	_lateral = lateral
	(lateral.get_child(0) as Control).visible = false
	var titulo := VBoxContainer.new()
	titulo.add_theme_constant_override("separation", 0)
	var chico := Label.new()
	chico.text = "Personaje"
	chico.add_theme_font_size_override("font_size", 11)
	chico.add_theme_color_override("font_color", GRIS)
	titulo.add_child(chico)
	_titulo_seccion = Label.new()
	_titulo_seccion.add_theme_font_size_override("font_size", 20)
	_titulo_seccion.add_theme_color_override("font_color", AMBAR)
	# SIN clip_text: un Label con clip_text tiene tamaño MINIMO cero, asi que el contenedor le da lo
	# que sobra y le corta el nombre a media letra ("CAMBIAR ARMA" se quedaba en "CAME").
	titulo.add_child(_titulo_seccion)
	lateral.add_child(titulo)
	lateral.move_child(titulo, 0)

	# --- LA GENTE, ARRIBA ---
	# Va en el header (la banda que cruza por encima del centro y la ficha). Aqui no sale solo el
	# equipo, sale TODA la plantilla —los del hogar tambien—, para poder tocarle el equipo a
	# cualquiera sin tener que rehacer el grupo antes. La banda es de MenuScaffold porque el menu
	# del maestro lleva la misma.
	_fila_retratos = MenuScaffold._TRetratosMenu.fila_retratos(_header)
	# El scroll (el padre de la fila) se guarda porque hay que ESCONDERLO entero con los modales:
	# ver _ver_muneco.
	_scroll_retratos = _fila_retratos.get_parent() as ScrollContainer


# ESC va en _input y CONSUME el evento: _input corre SIEMPRE antes que _unhandled_input, asi que el
# menu de PAUSA (que escucha ahi) no llega a ver la tecla y no se abre por detras al cerrar la ficha.
func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not event.is_action_pressed(&"cancelar"):
		return
	# Se sale de dentro a fuera: primero el modal que haya encima, luego la rejilla de cambiar equipo
	# (que es una pantalla dentro de la seccion) y solo al final la ficha. Si no, el primer Esc
	# cerraria el menu entero por debajo de lo que estas mirando.
	if _modal != null:
		paginas_pj._cerrar_modal()
	elif _cambiando:
		arma_pj._cancelar_cambio()
	else:
		_cerrar()
	get_viewport().set_input_as_handled()


# La C va en _unhandled_key_input y NO en _input, por lo mismo que las teclas de dev (ver la cabecera
# de Game._unhandled_key_input): un LineEdit con el foco CONSUME la tecla y aqui no llega, asi que
# escribir el nombre al reclutar ya no abre la ficha por encima. Game.modales.escribiendo() es el cinturon
# explicito encima de eso. No lo devuelvas a _input.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if Game.modales.escribiendo():
		return   # con el foco en un campo de texto, una tecla es una LETRA y no un atajo
	if event.is_action_pressed(&"personaje"):
		_toggle()


func _toggle() -> void:
	_construir()
	if not _root.visible:
		# hay_modal() en vez de solo inventory_open: cubre la pila ENTERA de menus (tienda, taberna,
		# herrero, mapa...). En solitario lo tapaba la pausa del arbol; en MULTI nada pausa y la ficha
		# se abria encima de cualquier menu.
		if Game._active_layer != null or Game.partidas.debug_panel_open or Game.modales.hay_modal():
			return
		_set_open(true)
	else:
		_set_open(false)


# La ✕ de la esquina. Dentro de Cambiar hace de "volver", como el Esc: Cambiar es una pantalla
# dentro de la seccion, y cerrar el menu entero desde ahi te sacaba dos niveles de golpe.
func _cerrar() -> void:
	if _root == null:
		return   # sin montar: nunca se abrio
	if _cambiando and _root.visible:
		arma_pj._cancelar_cambio()
		return
	_set_open(false)


func _set_open(open: bool) -> void:
	_construir()
	_root.visible = open
	Game.modales.fijar_modal(Game.menus_juego.Modal.PERSONAJE, self, open)
	if open:
		paginas_pj._cerrar_modal()
		_sec = SEC_FICHA
		_pj_sel = 0   # se abre siempre por el que va en cabeza
		_pagina = 0
		_reset_seccion()
		_rebuild()


# Todo lo que es "lo que estabas haciendo" y no sobrevive a cambiar de seccion ni de persona: el slot
# abierto, el candidato a medio elegir, la subpestaña. Son de SU catalogo, no del nuevo.
func _reset_seccion() -> void:
	_sub = 0
	_sel = 0
	_cand = 0
	_cambiando = false


# TODA la gente que tienes fichada: primero los que bajan hoy y detras los que se quedan en el hogar.
#
# Los del BANQUILLO salen aqui a proposito: si no, para cambiarle el arma a uno que hoy no baja
# habia que meterlo en el equipo, cambiarsela y sacarlo otra vez. El equipo dice quien pelea, no a
# quien puedes mirarle la ficha.
#
# El orden es fijo (Game.party y luego Game.grupo.en_el_banquillo(), que ya lo son) porque _pj_sel es un
# INDICE en esta lista: si el orden bailara, cambiar de seccion te cambiaria de persona.
func _gente() -> Array:
	var out: Array = []
	for p in Game.party:
		out.append(p)
	for p in Game.grupo.en_el_banquillo():
		out.append(p)
	if out.is_empty():
		out.append(Game.grupo.lider())   # imposible en la practica; Game garantiza que el lider existe
	return out


# El personaje cuya ficha se esta viendo.
func _pj() -> PersonajeData:
	var todos: Array = _gente()
	if _pj_sel < 0 or _pj_sel >= todos.size():
		_pj_sel = 0
	return todos[_pj_sel]


# ============================================================
#  LA PESTAÑA LATERAL: icono + NOMBRE
#  Con texto y no solo con el icono (como las del inventario): alli son seis secciones de un
#  catalogo que se hojea y la silueta basta, aqui son cinco sitios distintos a los que vas a buscar
#  algo concreto, y un icono pelado no dice a cual.
#
#  Sin caja, como las del inventario: lo que dice cual esta abierta es la BARRA de la izquierda y el
#  color ambar, no un recuadro. Cinco botones con borde en columna parecen cinco acciones.
# ============================================================

const ALTO_TAB := 42.0
const LADO_ICONO_TAB := 26.0

func _pestana_lateral(icono: String, nombre: String) -> Button:
	var b := Button.new()
	b.set_meta(&"sonido_menu", "pestana")
	b.toggle_mode = true
	MenuScaffold._TPiezasMenu.siempre_una(b)
	b.custom_minimum_size = Vector2(0, ALTO_TAB)
	b.text = nombre
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = nombre
	# EL HUECO DEL ICONO se reserva con el margen del stylebox, NO metiendo espacios delante del
	# texto: los espacios miden lo que mida el espacio de la fuente y el icono acababa pintado ENCIMA
	# de la primera letra ("Ficha" se leia con el monigote sobre la F).
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = LADO_ICONO_TAB + 20.0
		b.add_theme_stylebox_override(estado, sb)
	var dibujo := Callable(Iconos, icono)
	b.draw.connect(func() -> void:
		var col: Color = AMBAR if b.button_pressed else MenuScaffold._TPiezasMenu.TAB_APAGADA
		# La BARRA de la izquierda marca la activa: es lo que en la fila de arriba del inventario hace
		# el subrayado, puesto de canto porque aqui la fila es una columna.
		if b.button_pressed:
			b.draw_rect(Rect2(Vector2(0, 6), Vector2(3, b.size.y - 12)), AMBAR)
		dibujo.call(b, Vector2(10, (b.size.y - LADO_ICONO_TAB) * 0.5), LADO_ICONO_TAB, col))
	# Un Button no se repinta al marcarse, y aqui lo unico que cambia es lo que dibuja ese draw.
	b.toggled.connect(func(_on):
		b.add_theme_color_override("font_color",
			AMBAR if b.button_pressed else Color(0.82, 0.85, 0.90))
		b.queue_redraw())
	b.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))
	b.add_theme_color_override("font_hover_color", Color(0.97, 0.98, 1.0))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.97, 0.98, 1.0))
	b.add_theme_font_size_override("font_size", 15)
	return b


# Repinta el cuerpo del jugador en el mapa: al cambiar de arma o armadura, la pila de capas del
# muñeco cambia y hay que remontarla (MunecoJugador.montar se salta el trabajo si no ha cambiado).
func _refrescar_mundo() -> void:
	var pl: Node = get_tree().get_first_node_in_group("player")
	if pl != null and pl.has_method("refrescar_grupo"):
		pl.refrescar_grupo()


func _on_seccion(i: int) -> void:
	if i == _sec:
		return
	_sec = i
	_reset_seccion()
	_rebuild()


func _on_sub(i: int) -> void:
	if i == _sub:
		return
	_sub = i
	_sel = 0
	_rebuild()


func _pick(i: int) -> void:
	_sel = i
	_rebuild()


func _pick_persona(i: int) -> void:
	if i == _pj_sel:
		return
	_pj_sel = i
	# Cambiar de persona invalida lo que estuvieras haciendo con la anterior. Y la seccion se queda:
	# lo normal es mirar lo mismo de otro, no volver al principio.
	_reset_seccion()
	_pagina = 0
	_rebuild()


# Cuando la ventana cambia de ancho, la cuenta de columnas de la rejilla cambia con ella. Se
# reconstruye SOLO si el numero ha cambiado de verdad: 'resized' salta en cada pixel de un arrastre
# de ventana, y reconstruir el menu entero 60 veces por segundo se nota.
var _cols_pintadas: int = 0

func _on_centro_redimensionado() -> void:
	if not _root.visible:
		return
	if _columnas() == _cols_pintadas:
		return
	_rebuild()


# Cuantas celdas caben en el ancho que tenga el centro AHORA MISMO. Se mide en vez de fijarla porque
# depende de la ventana (y en movil, de la orientacion). El 6.0 es la separacion de rejilla_objetos:
# se cuenta una celda de mas y se resta, que es la cuenta de "n celdas y n-1 huecos" del derecho.
func _columnas() -> int:
	if _cambiando and (_sec == SEC_ARMAS or _sec == SEC_ARMADURA):
		return COLUMNAS_CAMBIO
	var ancho: float = _lista.size.x
	if ancho <= 1.0:
		ancho = ANCHO_REJILLA_MIN   # primera pasada: aun no lo ha colocado el contenedor
	return maxi(2, int(floorf((ancho + 6.0) / (LADO_CELDA + 6.0))))


# ============================================================
#  EL CICLO DE REPINTADO
# ============================================================

# Guardia de REENTRADA. Un _rebuild puede entrar mientras otro esta a medias (el focus_exited de un
# campo al liberarlo, las señales de red, un _on_* que espera en un await), y entonces el de dentro
# pinta su panel y el de fuera apila el suyo debajo: el menu salia DUPLICADO. Es el mismo guardia que
# lleva el herrero desde que se cazo alli.
var _reconstruyendo := false

var _solo_seleccion := false   # el rebuild viene de elegir otro candidato (ver _pick_cand)

func _rebuild() -> void:
	if _reconstruyendo:
		return
	_construir()
	_reconstruyendo = true
	_rebuild_real()
	_reconstruyendo = false


func _rebuild_real() -> void:
	_caja_muneco = null   # se va con el vaciado de abajo; la seccion que toque lo volvera a montar
	# El HEADER no se vacia: ahi vive la fila de retratos, que es de la PANTALLA y no de la seccion.
	# Vaciarlo liberaba el scroll y su HBox, y el _pintar_retratos de dos lineas mas abajo se
	# encontraba con nodos ya muertos. Los retratos se repintan solos (_pintar_retratos vacia SU fila).
	if not _solo_seleccion:
		MenuScaffold.vaciar(_lista)
	MenuScaffold.vaciar(_content)
	MenuScaffold.vaciar(_kit_fijo)
	_kit_fijo.visible = false   # solo lo enciende el kit (_pintar_kit)
	MenuScaffold._TPiezasMenu.subpestanas(_barra_sub, [], [], 0, Callable())
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).button_pressed = (i == _sec)
	_cols_pintadas = _columnas()
	# EL NOMBRE de quien estas mirando, arriba de la columna de secciones. En que seccion estas ya lo
	# dice la pestaña marcada, asi que este rotulo es solo para el "de quien". Las pantallas de dentro
	# (Cambiar) lo pisan con lo que estan haciendo.
	_titulo_seccion.text = _pj().nombre.to_upper()
	_pintar_retratos()
	# LA PANTALLA DE CAMBIAR, LIMPIA: fuera la columna de secciones y la fila de retratos, dentro la
	# cabecera propia y la vitrina. Se decide aqui, en un solo sitio, y no en cada seccion: asi salir
	# de Cambiar por donde sea (Esc, la ✕, Volver, cambiar de seccion) lo deja todo como estaba.
	var cambiando: bool = _cambiando and (_sec == SEC_ARMAS or _sec == SEC_ARMADURA)
	_lateral.visible = not cambiando
	_scroll_retratos.visible = not cambiando and _modal == null
	_cab_cambio.visible = cambiando
	_vitrina.visible = cambiando
	# La rejilla se estrecha a sus cuatro columnas y la vitrina se lleva el resto; fuera de Cambiar,
	# la rejilla vuelve a quedarse con todo el ancho.
	_col_centro.size_flags_horizontal = Control.SIZE_FILL if cambiando else Control.SIZE_EXPAND_FILL
	_vitrina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vitrina_item = null
	_vitrina_pieza.visible = false
	_vitrina.queue_redraw()

	match _sec:
		SEC_FICHA: paginas_pj._sec_detalles()
		SEC_ARMAS: arma_pj._sec_arma()
		SEC_HABILIDADES: kit_pj._sec_kit()
		SEC_ARMADURA: armadura_desarrollo._sec_armadura()
		SEC_DESARROLLO: armadura_desarrollo._sec_desarrollo()


# LA FILA DE RETRATOS: TODA la plantilla, el equipo primero y el hogar detras, con una raya que
# separa los dos grupos. La pinta MenuScaffold, que es de donde la coge tambien el maestro.
func _pintar_retratos() -> void:
	MenuScaffold._TRetratosMenu.retratos(_fila_retratos, _gente(), _pj_sel, Game.party.size(), _pick_persona)


# ============================================================
#  EL KIT: los huecos arriba y lo que puedes meter en ellos abajo
#
#  Las dos subpestañas (habilidades de arma y magias) son LA MISMA pantalla con dos listas
#  distintas, y por eso comparten codigo: arriba las ranuras —vacias incluidas, que son las que
#  dicen cuantas te faltan por poner— y debajo todo lo que puedes colocar. Pulsas una, la ficha
#  sale a la derecha, y el boton de abajo la mete o la saca.
#
#  SOLO EN EL PUEBLO, como el resto del equipo: fuera se ve pero no se toca.
#
#  '_kit' es lo que hay pintado AHORA, en el mismo orden en que se pinto, y '_sel' es un indice
#  suyo. Van juntos a proposito: es lo que garantiza que la celda que pulsas y la ficha que sale
#  sean la misma cosa (misma regla que _stacks en el inventario).
# ============================================================

var _kit: Array = []


# SOLTARLA EN EL VACIO LA QUITA. Es el gesto que se espera de cualquier barra de habilidades:
# la sacas de su ranura, la sueltas donde sea y deja de estar puesta.
#
# Va por NOTIFICATION_DRAG_END y no por una zona de descarte porque al soltar Godot sube por los
# padres del control que hay bajo el dedo y PARA en el primero con mouse_filter STOP -- que es
# cualquier contenedor del menu --, asi que un fondo que aceptase el drop no se enteraria casi
# nunca. Aqui se mira al reves: si el gesto termina y NINGUNA celda lo recogio (CeldaKit.recogido),
# es que se solto fuera. El aviso llega a todo el arbol, de ahi las guardas de menu abierto y de
# seccion.
func _notification(que: int) -> void:
	if que != NOTIFICATION_DRAG_END:
		return
	var paquete: Dictionary = CeldaKit.en_vuelo
	CeldaKit.en_vuelo = {}
	if CeldaKit.recogido or paquete.is_empty():
		return
	# Solo lo que venia de una RANURA: tirar al vacio algo del monton de abajo no es nada.
	if not bool(paquete.get("es_ranura", false)):
		return
	if _root == null or not _root.visible or _sec != SEC_HABILIDADES:
		return
	# El -1 es "no hay ranura de destino": cae en la rama ranura -> monton, que es desequipar.
	kit_pj._soltar_kit(paquete.get("item") as Resource, int(paquete.get("indice", -1)), true, -1, false)
