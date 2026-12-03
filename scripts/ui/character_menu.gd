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

const ARMOR_SLOTS := ["casco", "pecho", "manos", "pantalones", "botas"]
const ARMOR_SLOT_LABELS := {
	"casco": "Casco", "pecho": "Pecho", "manos": "Manos",
	"pantalones": "Pantalones", "botas": "Botas"}
const WEAPON_TIPO_LABELS := ["Puños", "Daga", "Espada corta", "Espada larga", "Mandoble",
	"Estoque", "Hacha grande", "Maza pequeña", "Martillo grande", "Bastón"]

# --- MEDIDAS ---
# Las mismas que el inventario, y por el mismo motivo: estan calibradas a las unidades logicas de
# 1280x720 (ver project.godot) y las dos pantallas tienen que verse hermanas.
const LADO_CELDA := 96.0
const ANCHO_FICHA := 360.0
const ANCHO_REJILLA_MIN := 420.0
# Alto reservado al muñeco. Va FIJO y no expansivo: la columna vive dentro de un ScrollContainer, y
# ahi un size_flags_vertical EXPAND no estira nada (no hay alto que repartir, lo pone el contenido).
const ALTO_MUNECO := 430.0
# TOPE de aumento del muñeco. El cuerpo se dibuja a PoseJugador.ALTO_MUNDO px (60), asi que sin tope
# se estira a lo que mida la caja. Se sube hasta donde el sprite aguanta sin verse reventado: es el
# protagonista de esta columna y a x3 se quedaba en un monigote en medio de un descampado.
const ESCALA_MUNECO := 6.0
# El aire que se le deja al muñeco por arriba y por abajo dentro de su caja.
const MARGEN_MUNECO := 20.0
# Ancho MINIMO de la vitrina de Cambiar (la pieza en grande del centro). Es minimo y no fijo: la
# vitrina se queda con todo el hueco entre la rejilla y la ficha, que es donde tiene que lucirse.
const ANCHO_VITRINA := 260.0
# En Cambiar la rejilla va a CUATRO columnas fijas, y no a las que quepan: con la vitrina en medio
# lo que se mira es la pieza grande, y la rejilla es solo el catalogo de donde se elige.
const COLUMNAS_CAMBIO := 4
# Lo que baja la ficha de Cambiar para no meterse bajo la ✕: lo que mide la cabecera de la izquierda
# ("Cambiar armadura" + el nombre), asi el titulo queda a la altura de las pestañas.
const ALTO_CAB_CAMBIO := 46.0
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
# A que altura han quedado los PIES del muñeco dentro de su caja. Lo escribe la colocacion y lo lee
# el dibujo de la sombra: son dos lambdas distintas y con dos cuentas parecidas la sombra acababa
# flotando por debajo de los talones.
var _pies_y: float = 0.0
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
	_vitrina.draw.connect(_pintar_vitrina)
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
		_cerrar_modal()
	elif _cambiando:
		_cancelar_cambio()
	else:
		_cerrar()
	get_viewport().set_input_as_handled()


# La C va en _unhandled_key_input y NO en _input, por lo mismo que las teclas de dev (ver la cabecera
# de Game._unhandled_key_input): un LineEdit con el foco CONSUME la tecla y aqui no llega, asi que
# escribir el nombre al reclutar ya no abre la ficha por encima. Game.escribiendo() es el cinturon
# explicito encima de eso. No lo devuelvas a _input.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if Game.escribiendo():
		return   # con el foco en un campo de texto, una tecla es una LETRA y no un atajo
	if event.is_action_pressed(&"personaje"):
		_toggle()


func _toggle() -> void:
	_construir()
	if not _root.visible:
		# hay_modal() en vez de solo inventory_open: cubre la pila ENTERA de menus (tienda, taberna,
		# herrero, mapa...). En solitario lo tapaba la pausa del arbol; en MULTI nada pausa y la ficha
		# se abria encima de cualquier menu.
		if Game._active_layer != null or Game.partidas.debug_panel_open or Game.hay_modal():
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
		_cancelar_cambio()
		return
	_set_open(false)


func _set_open(open: bool) -> void:
	_construir()
	_root.visible = open
	Game.fijar_modal(Game.Modal.PERSONAJE, self, open)
	if open:
		_cerrar_modal()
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
# El orden es fijo (Game.party y luego Game.en_el_banquillo(), que ya lo son) porque _pj_sel es un
# INDICE en esta lista: si el orden bailara, cambiar de seccion te cambiaria de persona.
func _gente() -> Array:
	var out: Array = []
	for p in Game.party:
		out.append(p)
	for p in Game.en_el_banquillo():
		out.append(p)
	if out.is_empty():
		out.append(Game.lider())   # imposible en la practica; Game garantiza que el lider existe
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
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, ALTO_TAB)
	b.text = nombre
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = nombre
	# EL HUECO DEL ICONO se reserva con el margen del stylebox, NO metiendo espacios delante del
	# texto: los espacios miden lo que mida el espacio de la fuente y el icono acababa pintado ENCIMA
	# de la primera letra ("Ficha" se leia con el monigote sobre la F).
	for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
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
		SEC_FICHA: _sec_detalles()
		SEC_ARMAS: _sec_arma()
		SEC_HABILIDADES: _sec_kit()
		SEC_ARMADURA: _sec_armadura()
		SEC_DESARROLLO: _sec_desarrollo()


# LA FILA DE RETRATOS: TODA la plantilla, el equipo primero y el hogar detras, con una raya que
# separa los dos grupos. La pinta MenuScaffold, que es de donde la coge tambien el maestro.
func _pintar_retratos() -> void:
	MenuScaffold._TRetratosMenu.retratos(_fila_retratos, _gente(), _pj_sel, Game.party.size(), _pick_persona)



# ============================================================
#  1 · DETALLES
# ============================================================

func _sec_detalles() -> void:
	var pj: PersonajeData = _pj()
	var c: Combatant = _combatiente()

	# --- CENTRO: el muñeco y sus barras ---
	# EL MUÑECO SOLO. Sin barras debajo: son NUMEROS, y los numeros van todos juntos en la ficha de la
	# derecha (la vida y el maná estan ahi, con el resto). Aqui lo unico que se mira es a la persona,
	# asi que se le deja la columna entera y se pinta lo mas grande que quepa.
	_muneco_grande(pj)

	# --- DERECHA: nombre, nivel y las dos paginas ---
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var n := Label.new()
	n.text = pj.nombre
	n.add_theme_font_size_override("font_size", 20)
	n.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(n)
	var nv := Label.new()
	nv.text = "Nv. %d" % pj.level
	nv.add_theme_font_size_override("font_size", 15)
	nv.add_theme_color_override("font_color", AMBAR)
	cab.add_child(nv)
	_content.add_child(cab)

	# Las dos pastillas, como en la referencia: la activa blanca y la otra hueca.
	var paginas := HBoxContainer.new()
	paginas.add_theme_constant_override("separation", 8)
	paginas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(paginas)
	for i in 2:
		# "Básicas" y no "Habilidades" a secas: en la columna de la izquierda hay una seccion que se
		# llama asi (las del ARMA), y dos cosas distintas con el mismo nombre en la misma pantalla no
		# las distingue nadie. Las cinco de DanMachi son las "habilidades basicas" en todo el juego.
		var txt: String = "Atributos" if i == 0 else "Básicas"
		var p: Button = MenuScaffold._TPastillasModal.pastilla(paginas, txt, _pagina_a.bind(i), i == _pagina)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(HSeparator.new())

	if _pagina == 0:
		_pagina_atributos(c)
	else:
		_pagina_habilidades(c)


func _pagina_a(i: int) -> void:
	if i == _pagina:
		return
	_pagina = i
	_rebuild()


# LOS ATRIBUTOS PRINCIPALES, SEGUN EL ARMA. Con baston o varita no se enseña el ataque fisico ni el
# critico fisico, sino sus gemelos MAGICOS: son los numeros con los que de verdad peleas, y el
# "Ataque total" de un baston (motion value 0.4) no dice nada de lo que haces con el.
#
# Lo que NO se esconde nunca: vida, defensa y defensa magica. La defensa magica no es una stat de
# mago -- es lo que te protege cuando el que lanza el hechizo es el otro.
#
# El resto (las cuatro filas de la otra mitad, la esquiva, los estados) sale en la LUPA, que las
# enseña todas lleves lo que lleves: es el sitio donde el mago mira sus numeros fisicos.
#
# Cada cuenta es la MISMA llamada que hace combate_detalle._rejilla_stats. Ninguna se reescribe aqui.
func _pagina_atributos(c: Combatant) -> void:
	var pj: PersonajeData = _pj()
	var magico: bool = Game.consumo.lleva_arma_magica(pj)
	_row("Vida máxima", "%.0f" % c.max_hp)
	# MANA Y ENERGIA aqui, con el resto de numeros: son atributos como los demas y las barras de
	# debajo del muñeco se fueron (ver _sec_detalles). El maná solo si lo tiene.
	if c.max_mp > 0.0:
		_row("Maná máximo", "%.0f" % c.max_mp)
	_row("Energía máxima", "%.0f" % _energia_max(pj))
	if magico:
		_row("Ataque mágico", "%.0f" % MenuScaffold._TFilasDefensa.dano_magico(pj))
	else:
		_row("Ataque", "%.0f" % _ataque_total(c))
	_row("Defensa", "%.0f" % c.def_value())
	_row("Defensa mágica", "%.0f" % c.mdef_value())
	if magico:
		_row("Velocidad de recitado", "%.1f" % c.cast_spd())
		_row("Probabilidad de crítico mágico", _fmt_pct(_crit_magico(c)))
		_row("Daño crítico mágico", _crit_dmg_txt(c.crit_dmg_magico))
	else:
		_row("Velocidad", "%.0f" % c.spd())
		_row("Probabilidad de crítico", _fmt_pct(_crit_fisico(c)))
		_row("Daño crítico", _crit_dmg_txt(c.crit_dmg))
	if c.mp_regen_turno > 0.0:
		_row("Regeneración de maná", "%.2f/turno" % c.mp_regen_turno)
	# Sus SETS DE RUNAS, de arma y de armadura (en verde los que funcionan).
	_content.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_content, pj)

	# LA LUPA. Nada puede quedar por debajo: es el final de la lista. Y sin coletilla debajo: lo que
	# hace el boton se entiende pulsandolo, y un parrafo explicando el critico en cada apertura de la
	# ficha es texto que se lee una vez y estorba las otras cien.
	var lupa := HBoxContainer.new()
	lupa.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(HSeparator.new())
	_content.add_child(lupa)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(lupa, "⌕  Información", _abrir_modal_atributos, false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# LA ENERGIA MAXIMA no sale del Combatant: crear_player_combatant la deja a CERO y se la inyecta
# _abrir_pelea leyendo el aguante del mapa (ver game.gd, donde se hace lo mismo para quien se une a
# mitad de pelea). Por eso la lupa ponia siempre "0". Aqui se pide por la misma via.
func _energia_max(pj: PersonajeData) -> float:
	var pl: Node = get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("aguante_de_grupo"):
		return 0.0
	return maxf(0.0, (pl.aguante_de_grupo(pj) as Vector2).y)


# LAS 6 HABILIDADES, con su rango por letra y lo que aporta cada una AHORA MISMO.
#
# Los aportes salen por DIFERENCIA (ver _sin_habilidad) y no reescribiendo formulas, que es de donde
# venia el desfase viejo: la pagina calculaba con las formulas ADITIVAS (las de los enemigos) y el
# jugador usa las MULTIPLICATIVAS. Por diferencia da igual cual sea la formula: sale la de verdad.
#
# Las EFECTIVAS (con los platos puestos) y no las crudas: es lo que el juego usa de verdad, asi que
# si aqui se leyeran las crudas la ficha diria un numero y el combate haria otro.
func _pagina_habilidades(c: Combatant) -> void:
	var ab: Abilities = c.abilities_eff()

	# FUERZA -> ataque fisico. Como fuerza_factor(0) == 1, lo que aporta es todo lo que el ataque
	# total tiene por encima del raw pelado (base + arma).
	_fila_habilidad("Fuerza", "fuerza", ab)
	var atk_sin: float = (c.base_ataque() + c.ataque_arma) * c.motion_value * c.status_atk_mult()
	_aporte("+%.1f de ataque" % (_ataque_total(c) - atk_sin))

	# RESISTENCIA -> vida y defensa.
	_fila_habilidad("Resistencia", "resistencia", ab)
	var ab_sin_res: Abilities = _sin_habilidad(ab, "resistencia")
	var hp_de_res: float = c.max_hp - StatsMath.max_hp_jugador(ab_sin_res, _pj().base_hp)
	var def_base: float = c.base_defense + c.extra_defense
	var def_de_res: float = (StatsMath.defense_jugador(ab, def_base)
		- StatsMath.defense_jugador(ab_sin_res, def_base)) * c.status_def_mult()
	_aporte("+%.1f de vida  ·  +%.1f de defensa" % [hp_de_res, def_de_res])

	# DESTREZA -> critico. Es un DUELO (tu Destreza contra la Agilidad del que recibe el golpe), asi
	# que sin rival delante se mide contra un maniqui con tus mismas stats.
	# Y la EFICACIA (que prendan tus estados): la de este nivel, sin la grabada al ascender.
	_fila_habilidad("Destreza", "destreza", ab)
	_aporte("%s de probabilidad de crítico  ·  +%s de eficacia" % [_fmt_pct(StatsMath.crit_chance(float(ab.destreza),
		float(ab.agilidad))), _fmt_pct(StatsMath.eficacia_de_destreza(float(ab.destreza)))])

	# AGILIDAD -> esquiva (el duelo espejo del critico) y velocidad de turno.
	_fila_habilidad("Agilidad", "agilidad", ab)
	var evade_espejo: float = StatsMath.evade_chance(float(ab.agilidad), float(ab.destreza))
	# Lo que aporta a la VELOCIDAD, no la velocidad total. Todo lo que multiplica detras de
	# _spd_base() (arma, armadura, estados, guardia) es comun a las dos ramas, asi que basta la
	# proporcion entre la velocidad cruda con y sin Agilidad.
	var spd_con: float = StatsMath.speed_jugador(ab, c.base_speed)
	var spd_sin: float = StatsMath.speed_jugador(_sin_habilidad(ab, "agilidad"), c.base_speed)
	var vel_de_agi: float = c.spd() * (1.0 - (spd_sin / spd_con if spd_con > 0.0 else 1.0))
	_aporte("%s de probabilidad de esquiva  ·  +%.1f de velocidad" % [_fmt_pct(evade_espejo), vel_de_agi])

	# MAGIA -> daño de hechizos y maná. La defensa magica ya no es suya: es de la Voluntad.
	_fila_habilidad("Magia", "magia", ab)
	var ab_sin_mag: Abilities = _sin_habilidad(ab, "magia")
	var mp_de_mag: float = c.max_mp - StatsMath.max_mp_jugador(ab_sin_mag, _pj().base_mp)
	_aporte("×%.2f al daño de los hechizos  ·  +%.1f de maná" % [
		StatsMath.magia_factor(float(ab.magia)), mp_de_mag])

	# VOLUNTAD -> defensa magica y resistencia a efectos (a todos por igual).
	_fila_habilidad("Voluntad", "voluntad", ab)
	var ab_sin_vol: Abilities = _sin_habilidad(ab, "voluntad")
	var mdef_base: float = c.base_magic + c.extra_magic_def   # la armadura tambien la multiplica
	var mdef_de_vol: float = StatsMath.magic_jugador(ab, mdef_base) \
		- StatsMath.magic_jugador(ab_sin_vol, mdef_base)
	_aporte("+%.1f de defensa mágica  ·  +%s de resistencia a estados" % [
		mdef_de_vol, _fmt_pct(StatsMath.resist_de_voluntad(float(ab.voluntad)))])


# LO QUE ESA HABILIDAD TE ESTA DANDO AHORA MISMO, en una linea y sin explicar de donde sale. La
# version larga (un parrafo por habilidad contando que hace cada una) se leia una vez y estorbaba
# las otras cien: lo que se viene a mirar aqui es el numero.
func _aporte(txt: String) -> void:
	var l := Label.new()
	l.text = MenuScaffold._TPiezasMenu.valor_es(txt)   # coma decimal y espacio antes del %
	l.add_theme_color_override("font_color", Color(0.55, 0.78, 0.6))
	l.add_theme_font_size_override("font_size", 12)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


# Una fila de habilidad: el valor, su LETRA de rango y, si hay platos puestos, lo que suman entre
# parentesis ("180 (+18)  ·  H").
#
# El parentesis existe porque no habia forma de saber si un plato hacia algo: te lo comias, la ficha
# seguia diciendo el mismo numero y solo cambiaba el peso que podias cargar. Sale por DIFERENCIA
# contra la stat cruda para que no haya dos formulas que puedan discrepar. Y en rojo si es negativa,
# porque por aqui pasan tambien los debuffs.
func _fila_habilidad(nombre: String, clave: String, ab_eff: Abilities) -> void:
	var crudo: int = int(_pj().get(clave))
	var eff: int = int(ab_eff.get(clave))
	var rango: String = Abilities.rank_letter(eff)
	if eff == crudo:
		_row(nombre, "%d   ·   %s" % [crudo, rango])
		return
	var delta: int = eff - crudo
	_row(nombre, "%d (%+d)   ·   %s" % [crudo, delta, rango],
		Color(0.5, 0.9, 0.5) if delta > 0 else Color(0.95, 0.45, 0.45))


# EL MUÑECO EN GRANDE, con su sombra. Es lo mismo que hacen las tarjetas del modal de "a quien se lo
# das" del inventario, en grande: escala contra PoseJugador.ALTO_MUNDO y se apoya por los pies, que
# son su propio origen.
func _muneco_grande(pj: PersonajeData) -> void:
	var caja := Control.new()
	caja.custom_minimum_size = Vector2(0, ALTO_MUNECO)
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.clip_contents = true
	_lista.add_child(caja)

	# El SUELO: una elipse tenue bajo los pies. Sin ella la figura flota en un rectangulo vacio y no
	# hay forma de saber a que altura esta apoyada.
	caja.draw.connect(func() -> void:
		var w: float = caja.size.x
		var h: float = caja.size.y
		if w <= 1.0:
			return
		var pies: float = _pies_y if _pies_y > 0.0 else h - MARGEN_MUNECO
		for i in 3:
			var t: float = 1.0 - float(i) / 3.0
			caja.draw_set_transform(Vector2(w * 0.5, pies), 0.0, Vector2(1.0, 0.22))
			caja.draw_circle(Vector2.ZERO, w * 0.20 * (0.6 + t * 0.6), Color(0.55, 0.62, 0.80, 0.05))
		caja.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	caja.resized.connect(caja.queue_redraw)

	# REUTILIZADO entre clics (1D, 16/10: ver MunecosReusables): montarlo de cero eran ~3 ms en cada repintado.
	var mu := MunecosReusables.dar("ficha", pj)
	if not mu.hay_dibujo():
		MunecosReusables.soltar("ficha")
		return
	caja.add_child(mu)
	# MIRANDO AL SUR ("idle_0"). Es la unica dirección en la que se te ve la cara de frente: ver
	# MunecoJugador.CARA_DIRS, donde 0 = S y 4 = N. Estaba puesto el 4, o sea de espaldas.
	mu.animar("idle_0")
	_caja_muneco = caja
	# El tamaño real de la caja no se sabe hasta que el contenedor la coloca (mismo motivo por el que
	# brillo_en se reajusta en resized), asi que la colocacion se rehace con el layout.
	var colocar := func() -> void:
		# LA ESCALA SALE DE LO QUE MIDE EL DIBUJO ENTERO, no solo del cuerpo. El muñeco ocupa
		# ALTO_MUNDO por encima de su origen y PIES_BAJO_NODO por debajo (ver pose_jugador.gd: lo
		# comparten sus ~35 capas), asi que lo que tiene que caber son las dos cosas. Midiendo solo
		# con ALTO_MUNDO, los pies se salian de la caja -- que recorta -- y la figura quedaba cortada
		# por los tobillos.
		var alto_dibujo: float = PoseJugador.ALTO_MUNDO + PoseJugador.PIES_BAJO_NODO
		var esc: float = minf(maxf(caja.size.y - MARGEN_MUNECO * 2.0, 120.0) / alto_dibujo,
			ESCALA_MUNECO)
		mu.scale = Vector2.ONE * esc
		# El ORIGEN (los pies) queda justo debajo del cuerpo: margen + lo que mide de origen hacia
		# arriba. Asi la cabeza cae en el margen de arriba y los pies, con su cola, en el de abajo.
		_pies_y = MARGEN_MUNECO + PoseJugador.ALTO_MUNDO * esc
		mu.position = Vector2(caja.size.x * 0.5, _pies_y)
		caja.queue_redraw()   # la sombra se pinta a la altura de los pies, que acaba de cambiar
	caja.resized.connect(colocar)
	colocar.call()


# ============================================================
#  LA LUPA: informacion de los atributos
#  Aqui sale TODO -- fisico y magico --, lleves baston o no. La pagina de fuera enseña la mitad que
#  te toca; esta es la otra respuesta: la del mago que quiere ver sus numeros fisicos y la del
#  guerrero que quiere saber cuanto le entra un hechizo.
#
#  Es hermana de combate_detalle._abrir_modal_atributos y dice los MISMOS numeros con las MISMAS
#  llamadas. Si se toca una cuenta, hay que tocar las dos.
# ============================================================

func _abrir_modal_atributos() -> void:
	_cerrar_modal()
	var pj: PersonajeData = _pj()
	var c: Combatant = _combatiente()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_root, "Información de los atributos", 640.0, _cerrar_modal)
	_modal = m["capa"]
	_ver_muneco(false)

	# Con scroll: son mas de veinte filas y en una ventana baja no caben. El alto se acota para que
	# el modal no crezca hasta comerse la pantalla entera.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 420)
	(m["cuerpo"] as VBoxContainer).add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)

	MenuScaffold.titulo(vb, "Atributos base", 13, GRIS)
	MenuScaffold._TPiezasMenu.fila(vb, "  Vida máxima", "%.0f" % c.max_hp, 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Ataque", "%.0f" % _ataque_total(c), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Ataque mágico", "%.0f" % MenuScaffold._TFilasDefensa.dano_magico(pj), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Defensa", "%.0f" % c.def_value(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Defensa mágica",
		"%.0f" % c.mdef_value(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Velocidad", "%.0f" % c.spd(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Velocidad de recitado", "%.1f" % c.cast_spd(), 210)
	if c.max_mp > 0.0:
		MenuScaffold._TPiezasMenu.fila(vb, "  Maná máximo", "%.0f" % c.max_mp, 210)
	# Por _energia_max y NO por c.max_energy: el combatiente recien creado la trae a cero (se la
	# inyecta _abrir_pelea), asi que esta fila ponia "0" siempre.
	MenuScaffold._TPiezasMenu.fila(vb, "  Energía máxima", "%.0f" % _energia_max(pj), 210)

	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "Atributos avanzados", 13, GRIS)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de crítico", _fmt_pct(_crit_fisico(c)), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Daño crítico", _crit_dmg_txt(c.crit_dmg), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de crítico mágico", _fmt_pct(_crit_magico(c)), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Daño crítico mágico", _crit_dmg_txt(c.crit_dmg_magico), 210)
	# La esquiva contra el mismo espejo, con su tope: con bonus de esquiva el techo sube
	# (StatsMath.EVADE_MAX_BUFF), y sin decirlo el numero parecia clavado.
	var cap: float = StatsMath.EVADE_MAX_BUFF if c.evasion_bonus > 0.0 else StatsMath.EVADE_MAX
	var evade: float = clampf(StatsMath.evade_chance(float(c.abilities.agilidad),
		float(c.abilities.destreza)) - c.evasion_penal + c.evasion_bonus, 0.0, cap)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de esquiva", _fmt_pct(evade), 210)
	# El aporte del EQUIPO a la esquiva: va en evasion_penal (negativo = bonus de daga/estoque o de
	# armadura ligera; positivo = lo que estorba un escudo). Sin esta linea se fundia en el total.
	if absf(c.evasion_penal) > 0.001:
		MenuScaffold._TPiezasMenu.fila(vb, "     · del equipo", "%+.0f%%" % (-c.evasion_penal * 100.0), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Reducción de daño", _fmt_pct(c.armor_reduction), 210)
	if c.crit_resist > 0.001:
		MenuScaffold._TPiezasMenu.fila(vb, "  Resistencia a críticos", _fmt_pct(c.crit_resist), 210)
	# OJO con la unidad: NO es "el % de veces que resistes". La formula es un cociente (ver
	# StatusEffects.prob_final), asi que 100% quiere decir "me entran a la mitad" y puede pasar del
	# 100% sin volverte inmune nunca. Por eso va el "×" al lado: es lo que multiplica.
	MenuScaffold._TPiezasMenu.fila(vb, "  Resistencia a estados", "%s   (probabilidad de sufrirlos ×%.2f)" % [
		_fmt_pct(c.resist_estados()), 1.0 / (1.0 + c.resist_estados())], 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Eficacia", "%s   (probabilidad de causarlos ×%.2f)" % [
		_fmt_pct(c.eficacia_estados()), 1.0 + c.eficacia_estados()], 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Regeneración de maná", "%.2f/turno" % c.mp_regen_turno, 210)
	# El COSTE DE MANA se queda (es un numero que te cambia lo que puedes lanzar), pero el bloque de
	# "Poder mágico" y su desglose se fueron: el ataque mágico ya sale arriba en la misma moneda que
	# el físico, y el multiplicador en crudo solo servia para explicar de donde salia ese numero.
	var lm: Dictionary = Game.ficha.loadout_mods(pj)
	if float(lm["mana_reduccion"]) > 0.0:
		MenuScaffold._TPiezasMenu.fila(vb, "  Coste de maná",
			"-%.0f%%" % (float(lm["mana_reduccion"]) * 100.0), 210)
	# Lo de las runas que no tiene fila propia (solo si lo llevas; lo demas ya va sumado arriba).
	MenuScaffold._TRunasSets.filas_runas(vb, pj, 200, "  ")

	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cerrar", _cerrar_modal)


func _cerrar_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null
	_ver_muneco(true)


# Esconde o enseña TODOS los muñecos de la pantalla: el grande y los de los retratos. Ver
# _caja_muneco: su z_index es absoluto y se cuela por delante de cualquier modal, asi que la unica
# forma de que no tapen es no dibujarlos. Los retratos entran por lo mismo -- se dibujaban encima de
# la cabecera del modal de la lupa.
func _ver_muneco(visible_: bool) -> void:
	if _caja_muneco != null and is_instance_valid(_caja_muneco):
		_caja_muneco.visible = visible_
	# Dentro de Cambiar los retratos van escondidos de por si (ver _rebuild_real): cerrar el modal de
	# "lo lleva puesto Fulano" no puede sacarlos otra vez.
	if _scroll_retratos != null and is_instance_valid(_scroll_retratos):
		_scroll_retratos.visible = visible_ and not _cambiando


# ============================================================
#  2 · ARMA   (las dos manos)
# ============================================================

func _sec_arma() -> void:
	if _cambiando:
		_cambiar_arma()
		return
	var pj: PersonajeData = _pj()
	_sel = clampi(_sel, 0, 1)

	# CENTRO: una celda por mano. Un hueco vacio se pinta igual (celda gris con su rotulo): es lo que
	# dice que ahi CABE algo, que es justo lo que hay que ver para ir a ponerlo.
	var piezas: Array = [
		_celda_equipo(pj.equipped_main, "Principal", _main_nombre(pj.equipped_main)),
		_celda_equipo(pj.equipped_off, "Secundaria", _off_nombre(pj.equipped_off)),
	]
	MenuScaffold._TRejillas.rejilla_objetos(_lista, piezas, _sel, _pick, _columnas(), LADO_CELDA)

	# LA VELOCIDAD DEL CONJUNTO, que no es la de ninguna de las dos armas por separado: lleva dentro
	# el bonus de ir a dual, lo que aporta la secundaria por su tamaño y las mejoras de Rapidez de las
	# dos manos (la de la izquierda, a mitad). Sin esta linea el jugador ve dos fichas con dos numeros
	# y ninguno es el que manda.
	var lm: Dictionary = Game.ficha.loadout_mods(pj)
	MenuScaffold._TPiezasMenu.fila(_lista, "Velocidad del conjunto", "×%.2f" % float(lm["velocidad_mult"]))
	if pj.equipped_off is WeaponData:
		MenuScaffold._TPiezasMenu.nota(_lista, "Lleva dos armas: se alternan golpe a golpe, cada una con su daño "
			+ "y su crítico. La mejora de Rapidez de la secundaria cuenta la mitad que la de la "
			+ "principal.")
	# Los SETS DE RUNAS de las armas que llevas (2/2 en verde si esta activo).
	_lista.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_lista, pj, RunaSetData.Tipo.ARMA)

	# DERECHA: la ficha de la mano elegida.
	var es_main: bool = (_sel == 0)
	var item: Resource = pj.equipped_main if es_main else pj.equipped_off
	if item == null:
		_title("Principal" if es_main else "Secundaria")
		_note("Sin arma: pelea a puños (poco daño, pero rápido y sin peso)." if es_main
			else "Sin mano secundaria. Ahí caben otra arma, un escudo o una varita.")
	else:
		MenuScaffold.titulo_item(_content, Game.escaparate.item_display_name(item),
			Game.escaparate.color_rareza_de(item), Game.escaparate.intensidad_rareza_de(item), 17)
		MenuScaffold._TPastillasModal.banner_item(_content, item, Game.escaparate.item_plus(item),
			"Principal" if es_main else "Secundaria")
		_resumen_pieza(_content, item)   # lo importante + runas; lo demas en ⌕ Información

	# El boton de cambiar. Con el arma principal a dos manos NO hay secundaria que cambiar: se dice y
	# se apaga, en vez de dejar entrar a una rejilla donde nada se puede equipar.
	var dos_manos: bool = Game.arma_main(pj).dos_manos and pj.equipped_main != null
	var pueblo: bool = _se_puede_tocar()
	_content.add_child(HSeparator.new())
	if not es_main and dos_manos:
		_note("El arma principal es a dos manos: no admite secundaria.")
		return
	_nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(fila)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Cambiar", _abrir_cambio, true, pueblo)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _abrir_cambio() -> void:
	_cambiando = true
	_cand = _indice_equipado()
	_rebuild()


func _cancelar_cambio() -> void:
	_cambiando = false
	_rebuild()


func _pick_cand(i: int) -> void:
	_cand = i
	# Solo cambia la ficha: la rejilla del baul no se rehace (ver MenuScaffold._TRejillas.marcar_en_rejilla). Si se
	# rehiciera, el scroll saltaria arriba del todo al elegir algo de muy abajo.
	_solo_seleccion = true
	_rebuild()
	_solo_seleccion = false


# El catalogo del que se elige AHORA: el del arma de la mano elegida, o el del slot de armadura. Es
# UNA sola funcion para las dos secciones a proposito -- la mecanica (rejilla del baul, ficha,
# equipar o desequipar) es identica, y tenerla dos veces es tenerla desincronizada.
func _catalogo() -> Array:
	if _sec == SEC_ARMADURA:
		return Game.escaparate.owned_armor_de_slot(ARMOR_SLOTS[clampi(_sel, 0, 4)])
	if _sel == 0:
		# Armas validas como PRINCIPAL: solo las WeaponData del baul.
		var r: Array = []
		for it in Game.owned_weapons:
			if it is WeaponData:
				r.append(it)
		return r
	# Manos SECUNDARIAS: todo el baul (la validez la filtra _secundaria_valida).
	var todo: Array = []
	for it in Game.owned_weapons:
		todo.append(it)
	return todo


# Lo que llevas puesto AHORA en la mano / el slot elegido.
func _equipado() -> Resource:
	var pj: PersonajeData = _pj()
	if _sec == SEC_ARMADURA:
		return pj.get("equipped_" + ARMOR_SLOTS[clampi(_sel, 0, 4)]) as Resource
	return (pj.equipped_main if _sel == 0 else pj.equipped_off) as Resource


# Deja el candidato en lo que ya llevas puesto (o en lo primero del baul si no llevas nada), para que
# la rejilla abra siempre con stats a la vista.
func _indice_equipado() -> int:
	var puesto: Resource = _equipado()
	var cat: Array = _catalogo()
	for i in cat.size():
		if cat[i] == puesto:
			return i
	return 0


# True si el candidato marcado ahora mismo es justo lo que ya llevas. Entonces el boton no equipa:
# DESEQUIPA. Asi quedarse a puños (o sin pieza) no necesita una entrada falsa de "nada" en la
# rejilla: es el mismo boton, que se da la vuelta.
func _cand_equipado() -> bool:
	var cat: Array = _catalogo()
	if _cand < 0 or _cand >= cat.size():
		return false
	return cat[_cand] == _equipado()


# LA PANTALLA DE CAMBIAR, comun a armas y armadura: la rejilla del baul a la izquierda y la ficha del
# candidato con Equipar/Cancelar a la derecha. Es la forma de la captura "Cambiar cono de luz".
func _cambiar_arma() -> void:
	var pj: PersonajeData = _pj()
	var es_armadura: bool = (_sec == SEC_ARMADURA)
	var cat: Array = _catalogo()
	var rotulo: String = ""
	if es_armadura:
		rotulo = ARMOR_SLOT_LABELS[ARMOR_SLOTS[clampi(_sel, 0, 4)]]
	else:
		rotulo = "Arma principal" if _sel == 0 else "Mano secundaria"
	_cab_cambio_que.text = "Cambiar armadura" if es_armadura else "Cambiar arma"
	_cab_cambio_quien.text = pj.nombre.to_upper()

	# LAS PESTAÑAS DE HUECO, encima de la rejilla: saltar de casco a guantes (o de la principal a la
	# secundaria) sin salir a la seccion y volver a entrar. Cada una con el dibujo de lo que va ahi.
	var nombres: Array = []
	var iconos: Array = []
	if es_armadura:
		for s in ARMOR_SLOTS:
			nombres.append(ARMOR_SLOT_LABELS[s])
		iconos = ["casco", "coraza", "mano", "pantalon", "botas"]
	else:
		nombres = ["Arma principal", "Mano secundaria"]
		iconos = [MenuScaffold._TFilasArmas.icono_de_arma(pj.equipped_main),
			MenuScaffold._TFilasArmas.icono_de_arma(pj.equipped_off) if pj.equipped_off != null else "escudo_med"]
	MenuScaffold._TPiezasMenu.subpestanas(_barra_sub, nombres, iconos, _sel, _on_hueco)

	if cat.is_empty():
		_note_en(_lista, "No tienes nada de esto en el baúl.")
		var f0 := HBoxContainer.new()
		f0.alignment = BoxContainer.ALIGNMENT_CENTER
		_content.add_child(f0)
		MenuScaffold._TPastillasModal.pastilla(f0, "Volver", _cancelar_cambio, false)
		return
	_cand = clampi(_cand, 0, cat.size() - 1)

	# La rejilla. El candado de la esquina dice "esto se lo estas quitando a alguien" sin tener que
	# leer el nombre entero (ver _quien_lleva): desnudar a un companero por un clic de mas es el error
	# que hay que evitar, y al volver a la mazmorra ya no hay forma de deshacerlo.
	var piezas: Array = []
	for i in cat.size():
		var it: Resource = cat[i]
		var otro: PersonajeData = Game.mejora.quien_lleva(it)
		var activo: bool = true
		# Las secundarias incompatibles con la principal se dejan VER pero no elegir.
		if not es_armadura and _sel == 1 and not Game.ficha._secundaria_valida(pj.equipped_main, it):
			activo = false
		# Lo que se ha llevado alguien de encargo tampoco: no esta en casa para quitarselo.
		if otro != null and otro != pj and Game.encargos_grupo.esta_de_encargo(otro):
			activo = false
		# Sin "pie": el +N que iba ahi lo pinta la celda en su esquina, con el color de su nivel.
		piezas.append({
			"item": it, "pie": "",
			"tooltip": _etiqueta_con_dueno(it, Game.escaparate.item_display_name(it)),
			"marca": "" if otro == null else otro.nombre, "activo": activo,
		})
	var marcada: bool = _solo_seleccion and MenuScaffold._TRejillas.marcar_en_rejilla(_lista, _cand)
	if not marcada:
		MenuScaffold.vaciar(_lista)   # no habia rejilla que marcar: se pinta entera (con su nota)
		MenuScaffold._TRejillas.rejilla_objetos(_lista, piezas, _cand, _pick_cand, _columnas(), LADO_CELDA)

	# Con la principal a dos manos no cabe nada en la otra mano: la rejilla sale entera apagada (lo
	# decide _secundaria_valida) y esto dice por que, en vez de dejar adivinarlo. Si solo se ha marcado
	# otra celda, la nota ya esta puesta.
	if not marcada and not es_armadura and _sel == 1 and pj.equipped_main != null and Game.arma_main(pj).dos_manos:
		_note_en(_lista, "El arma principal es a dos manos: no admite secundaria.")

	# La ficha del candidato. EMPIEZA A LA ALTURA DE LAS PESTAÑAS y no arriba del todo: sin la fila de
	# retratos, que era la que la empujaba hacia abajo, el titulo subia hasta la esquina y se metia
	# debajo de la ✕.
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, ALTO_CAB_CAMBIO)
	_content.add_child(hueco)
	var item: Resource = cat[_cand]
	_vitrina_item = item
	_poner_retrato(item)
	_vitrina.queue_redraw()
	MenuScaffold.titulo_item(_content, Game.escaparate.item_display_name(item),
		Game.escaparate.color_rareza_de(item), Game.escaparate.intensidad_rareza_de(item), 17)
	MenuScaffold._TPastillasModal.banner_item(_content, item, Game.escaparate.item_plus(item), rotulo)
	_aviso_dueno(item)
	_resumen_pieza(_content, item)   # como la puesta: lo importante + runas; lo demas en ⌕ Información

	# Los avisos de "esto ya lo llevas" / "esto no encaja", que es lo que explica el boton de abajo.
	if item == _equipado():
		if es_armadura:
			_note("Ya la lleva puesta: al quitarla, irá ligero (más velocidad y ninguna defensa).")
		elif _sel == 0:
			_note("Ya la lleva puesta: al quitarla, peleará a puños.")
		else:
			_note("Ya la lleva puesta: al quitarla, se quedará con la mano libre.")
	elif not es_armadura and _sel == 1:
		if item == pj.equipped_main:
			_note("Ya la lleva en la mano principal: para llevar dos hace falta otra igual.")
		elif not Game.ficha._secundaria_valida(pj.equipped_main, item):
			_note("No es compatible con el arma principal que lleva.")

	var pueblo: bool = _se_puede_tocar()
	_nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	_content.add_child(HSeparator.new())
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	_content.add_child(fila)
	var puede: bool = pueblo and not Game.ficha.equipo_bloqueado_por_encargo(item, pj) and (es_armadura
		or _sel == 0 or Game.ficha._secundaria_valida(pj.equipped_main, item) or item == _equipado())
	var eq: Button = MenuScaffold._TPastillasModal.pastilla(fila,
		"Desequipar" if _cand_equipado() else "Equipar", _equipar, true, puede)
	eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# "Volver" y no "Cancelar": equipar ya no saca de aqui, asi que lo puesto se queda puesto y este
	# boton no deshace nada, solo sale.
	var ca: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Volver", _cancelar_cambio, false)
	ca.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Salta a otro hueco SIN salir de Cambiar: la pestaña de guantes abre el catalogo de guantes, con el
# candidato en lo que ya llevas puesto ahi.
func _on_hueco(i: int) -> void:
	if i == _sel:
		return
	_sel = i
	_cand = _indice_equipado()
	_rebuild()


# El retrato de la pieza para la vitrina, con el color de SU tier y SU +N. Se calcula aqui, al
# elegirla, y no en el dibujo: el dibujo corre en cada resize y el retrato no cambia por eso.
func _poner_retrato(item: Resource) -> void:
	RetratoPieza.poner(_vitrina_pieza, item, RetratoPieza.ESC)


# LA VITRINA: el candidato en grande sobre un halo del color de su peldaño, con su +N debajo. La
# pieza sale con su dibujo del muñeco (ver retrato_pieza.gd); lo que no lo tiene, con su icono.
func _pintar_vitrina() -> void:
	var item: Resource = _vitrina_item
	var w: float = _vitrina.size.x
	var h: float = _vitrina.size.y
	if item == null or w <= 1.0 or h <= 1.0:
		return
	var col: Color = IconoItem.color_escala(item)
	# EL ARO, TAN GRANDE COMO QUEPA: casi todo el ancho del hueco, con el tope del alto para que
	# quede sitio al +N de debajo. Es la pieza protagonista de esta pantalla.
	var radio: float = minf(w * 0.47, (h - 70.0) * 0.5)
	# CENTRADO EN VERTICAL, aro y +N juntos como un bloque: pegado arriba dejaba media columna vacia
	# debajo. Los 44 son lo que ocupa la pastilla del +N con su aire.
	var centro := Vector2(w * 0.5, maxf((h - 44.0) * 0.5, radio + 16.0))
	# El HALO: circulos concentricos cada vez mas tenues, como la sombra del muñeco de la ficha.
	# (06/11) EN PIXEL, UN RECUADRO y no un aro (lo pidio el jefe, dibujandolo sobre la captura): el marco de hierro con
	# remaches de los paneles, con el hierro teñido del color del peldaño, y dentro el halo y el foco en cuadrados de
	# pixel concentricos (de fuera, tenue, hacia dentro, claro).
	if HudEstilo.es_pixel():
		var caja = HudEstilo.CajaPixel.new()
		caja.hierro = col.darkened(0.35)
		caja.brillo = col.lightened(0.25)
		caja.sombra = col.darkened(0.65)
		caja.fondo = col.darkened(0.82)
		var lado_c: float = floorf(radio * 2.0 / 4.0) * 4.0
		var r_caja := Rect2((centro - Vector2(lado_c, lado_c) * 0.5).floor(), Vector2(lado_c, lado_c))
		_vitrina.draw_style_box(caja, r_caja)
		var dentro: Rect2 = r_caja.grow(-12.0)
		for i in 6:   # el halo, a escalones de 4 px
			var r_h: Rect2 = dentro.grow(-floorf(dentro.size.x * 0.05 * float(i) / 4.0) * 4.0)
			_vitrina.draw_rect(r_h, Color(col, 0.05 + float(i) * 0.02))
		for i in 5:   # el foco, claro detras de la pieza
			var r_f: Rect2 = dentro.grow(-floorf(dentro.size.x * (0.14 + 0.07 * float(i)) / 4.0) * 4.0)
			_vitrina.draw_rect(r_f, Color(col.lightened(0.45), 0.06))
	else:
		for i in 5:
			var t: float = float(i) / 5.0
			_vitrina.draw_circle(centro, radio * (1.0 - t * 0.16), Color(col, 0.05 + t * 0.05))
		# Y LUZ EN EL CENTRO, detras de la pieza: el cuero y el hierro negro son muy oscuros y sobre el
		# fondo apagado del aro se quedaban en una silueta negra. Con un foco claro detras se leen.
		for i in 6:
			var t: float = float(i) / 6.0
			_vitrina.draw_circle(centro, radio * (0.80 - t * 0.55), Color(col.lightened(0.45), 0.06))
		# El aro, del color del peldaño: la misma "esto es lo bueno que es" que el fondo de la celda.
		_vitrina.draw_arc(centro, radio, 0.0, TAU, 96, Color(col.lightened(0.2), 0.75), 2.5, true)
	# LA PIEZA: su retrato de verdad si tiene dibujo (ver retrato_pieza.gd); si no, el icono de siempre.
	if _vitrina_pieza.visible:
		RetratoPieza.encajar(_vitrina_pieza, centro, radio * 1.25)
	else:
		IconoItem.pintar(_vitrina, centro, radio * 1.05, item, true)
	# EL +N, en una pastilla bajo el aro. Solo si lo hay: "+0" no dice nada.
	var n: int = Game.mejora.mejoras_actuales(item)
	if n <= 0:
		return
	var fuente: Font = _vitrina.get_theme_font(&"font")
	var txt: String = "+%d" % n
	var tam: int = 18
	var an: float = fuente.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var caja := Rect2(Vector2(centro.x - an * 0.5 - 14.0, centro.y + radio + 12.0),
		Vector2(an + 28.0, float(tam) + 10.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.06, 0.9)
	sb.border_color = IconoItem.color_mejora(n)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(caja.size.y * 0.5))
	_vitrina.draw_style_box(HudEstilo.marco_px(sb.bg_color, false, sb.border_color) if HudEstilo.es_pixel() else sb, caja)
	_vitrina.draw_string(fuente, Vector2(caja.position.x + 14.0, caja.position.y + float(tam) + 1.0),
		txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.97, 0.98, 1.0))


# Equipar el candidato... o DESEQUIPAR, si es justo lo que ya llevas puesto.
func _equipar() -> void:
	var cat: Array = _catalogo()
	if _cand < 0 or _cand >= cat.size():
		return
	var elegido: Resource = null if _cand_equipado() else cat[_cand]
	if not _se_puede_tocar() or Game.ficha.equipo_bloqueado_por_encargo(elegido, _pj()):
		return
	var es_armadura: bool = (_sec == SEC_ARMADURA)
	var slot: String = ARMOR_SLOTS[clampi(_sel, 0, 4)]
	var es_main: bool = (_sel == 0)
	# Si lo lleva otro, se pregunta antes: el modal llama a esto solo si dices que si.
	_confirmar_robo(elegido, func():
		if es_armadura:
			Game.ficha.equipar_armadura(slot, elegido as ArmorData, _pj())
		elif es_main:
			Game.ficha.equipar_arma(elegido as WeaponData, _pj())
		else:
			Game.ficha.equipar_secundaria(elegido, _pj())
		# SE QUEDA EN CAMBIAR: aqui se equipa pieza a pieza (casco, luego guantes...) y echarte a la
		# seccion tras cada una obligaba a volver a entrar. El candidato va a lo que te acabas de poner;
		# si has desequipado, se queda donde estaba.
		if elegido != null:
			_cand = _indice_equipado()
		_rebuild()
		_refrescar_mundo())


# ============================================================
#  3 · HABILIDADES   (las que llevas equipadas por el arma)
# ============================================================

func _sec_kit() -> void:
	var pj: PersonajeData = _pj()
	# LAS SUBPESTAÑAS SOLO SI HAY MAGIAS. Con una sola lista, una fila de un icono solo no elige
	# nada: la fila entera desaparece y el kit del arma ocupa la pantalla.
	var con_magia: bool = Game.tiene_hechizos(pj)
	if con_magia:
		MenuScaffold._TPiezasMenu.subpestanas(_barra_sub, ["Habilidades", "Magias"], ["espada", "varita"],
			_sub, _on_sub)
	else:
		_sub = 0
	if con_magia and _sub == 1:
		_kit_magias(pj)
		return
	_kit_habilidades(pj)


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

func _kit_habilidades(pj: PersonajeData) -> void:
	# CON LOS HUECOS. Con la lista compactada (habilidades_equipadas) la posicion que se ve no era la
	# posicion real: dejando el hueco 1 vacio, lo del 2 se pintaba en el 1 -- y como _soltar_kit usa la
	# posicion VISUAL como indice al soltar, arrastrar apuntaba al hueco equivocado.
	var puestas: Array = Game.saber.habilidades_con_huecos(pj)
	var arma: WeaponData = Game.arma_main(pj)
	var tipo: String = WEAPON_TIPO_LABELS[clampi(int(arma.tipo), 0,
		WEAPON_TIPO_LABELS.size() - 1)]
	# El rotulo dice con QUE arma es este kit porque el set se guarda por TIPO de arma (ver
	# Game.saber.clave_loadout): cambiar de espada a hacha cambia lo que sale aqui, y es a proposito.
	MenuScaffold.titulo(_kit_fijo, "Kit de %s" % tipo.to_lower(), 15)
	_pista_arrastre()

	# Lo que su equipo le PERMITE y ademas se sabe. El pool sale del arma y del escudo; el filtro de
	# "desbloqueada" es lo que le ha enseñado el maestro (las `inicial` se saben siempre).
	var disponibles: Array = []
	for ab in Game.saber.pool_habilidades(pj):
		if not puestas.has(ab) and Game.saber.habilidad_desbloqueada(ab, pj):
			disponibles.append(ab)
	_pintar_kit(puestas, disponibles, Game.saber.MAX_HABILIDADES, "hueco",
		"Lo que su equipo le permite", "Su arma no aporta ninguna técnica que sepa usar. "
		+ "El maestro de armas enseña las que faltan.")

	# LA FICHA. El ataque basico va SIEMPRE arriba: no ocupa hueco y es lo que haces cuando no haces
	# nada, asi que callarlo dejaba la pantalla sin la mitad de lo que puedes hacer.
	_title("Ataque básico")
	_note("Golpea con lo que lleve en las manos. No cuesta energía: la recupera.")
	_content.add_child(HSeparator.new())
	_ficha_kit(pj, false)


func _kit_magias(pj: PersonajeData) -> void:
	MenuScaffold.titulo(_kit_fijo, "Magias", 15)
	MenuScaffold._TPiezasMenu.nota(_kit_fijo, "Se lanzan recitando su encantamiento, una frase por turno. Si se falla "
		+ "una, el hechizo se vuelve contra quien lo recita.")
	_pista_arrastre()
	# CON LOS HUECOS, por lo mismo que las habilidades: la ranura donde sueltas es la ranura donde
	# se guarda (ver Game.saber._set_hechizos). Con la lista compacta de antes, soltar en la 2 con la 1
	# vacia acababa pintandolo en la 1.
	var puestas: Array = Game.saber.hechizos_con_huecos(pj)
	# DISPONIBLES y no sabidos: aqui tiene que salir tambien el hechizo que presta el arma (el pulso
	# menor del baston / la varita), que se puede lanzar sin haberlo aprendido. Si se quita de la
	# ranura cae a este pool y se puede volver a poner; al soltar el arma desaparece de los dos.
	var disponibles: Array = []
	for s in Game.saber.hechizos_disponibles(pj):
		if not puestas.has(s):
			disponibles.append(s)
	_pintar_kit(puestas, disponibles, Game.saber.MAX_HECHIZOS, "ranura",
		"Se las sabe, pero no las lleva",
		"Se sabe todas las que lleva puestas. Los grimorios enseñan más.")
	_ficha_kit(pj, true)


# Pinta las dos rejillas y deja '_kit' con lo que hay, en orden. 'puestas' son las que lleva,
# 'disponibles' las que puede meter, 'topes' cuantas ranuras hay.
#
# Las celdas son CeldaKit y no botones normales: se pueden ARRASTRAR de un sitio a otro, que es la
# unica forma comoda de decidir en que hueco va cada cosa (ver celda_kit.gd). El boton de la ficha
# sigue estando para quien no descubra el gesto.
func _pintar_kit(puestas: Array, disponibles: Array, topes: int, palabra: String,
		titulo_pool: String, vacio_pool: String) -> void:
	_kit = []
	# LAS RANURAS, en la zona fija (no se van con el scroll); lo que puedes meter, abajo en la lista.
	_kit_fijo.visible = true
	var grid := _rejilla_kit(_kit_fijo)
	for i in topes:
		var it: Resource = puestas[i] if i < puestas.size() else null
		_kit.append({"item": it, "puesto": true})
		_celda_kit(grid, it, i, true,
			_nombre_kit(it) if it != null else "— %s %d —" % [palabra, i + 1])

	_kit_fijo.add_child(HSeparator.new())
	MenuScaffold.titulo(_lista, titulo_pool.to_upper(), 14)
	if disponibles.is_empty():
		MenuScaffold._TPiezasMenu.nota(_lista, vacio_pool)
	else:
		var grid2 := _rejilla_kit()
		for j in disponibles.size():
			var it2: Resource = disponibles[j]
			_kit.append({"item": it2, "puesto": false})
			_celda_kit(grid2, it2, j, false, _nombre_kit(it2))
	_sel = clampi(_sel, 0, maxi(_kit.size() - 1, 0))


# El gesto hay que CONTARLO: arrastrar no se ve, y quien no lo sepa se queda con el boton de la
# ficha —que funciona, pero mete siempre en el primer hueco libre y no deja ordenar—. Solo en el
# pueblo, que es donde se puede tocar algo.
func _pista_arrastre() -> void:
	if _se_puede_tocar():
		MenuScaffold._TPiezasMenu.nota(_kit_fijo, "Arrastra para colocarlas donde quieras: una encima de otra las "
			+ "cambia de sitio, y sacar una de su ranura y soltarla fuera la quita.")


func _rejilla_kit(donde: Container = null) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(donde if donde != null else _lista).add_child(g)
	return g


# UNA celda del kit. 'pos' es su sitio dentro de SU bloque (el hueco si es ranura, el orden si es
# del pool); el indice de _kit se calcula desde ahi para no llevar dos numeraciones a la vez.
func _celda_kit(grid: GridContainer, it: Resource, pos: int, es_ranura: bool, txt: String) -> void:
	var idx: int = pos if es_ranura else _topes_kit() + pos
	var c := CeldaKit.new()
	c.item = it
	c.indice = pos
	c.es_ranura = es_ranura
	c.arrastrable = (it != null)   # de una ranura vacia no hay nada que coger
	c.text = txt
	c.clip_text = true
	c.custom_minimum_size = Vector2(0, 62)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.toggle_mode = true
	c.button_pressed = (idx == _sel)
	c.tooltip_text = txt if it != null else "Ranura libre  ·  arrastra una aquí"
	c.pressed.connect(_pick.bind(idx))
	c.al_soltar = _soltar_kit.bind(pos, es_ranura)
	grid.add_child(c)


# Cuantas RANURAS tiene la subpestaña abierta. Sale de la seccion y no de un parametro porque lo
# preguntan tres sitios distintos y con tres copias acaban discrepando.
func _topes_kit() -> int:
	return Game.saber.MAX_HECHIZOS if _es_magia() else Game.saber.MAX_HABILIDADES


func _es_magia() -> bool:
	return _sec == SEC_HABILIDADES and _sub == 1


# SE HA SOLTADO algo encima de la celda (destino_pos, destino_ranura). 'it' es lo que venia y
# 'origen_ranura' dice de donde salio. Los cuatro casos:
#
#   pool  -> ranura : se coloca AHI (no en el primer hueco libre): el sitio lo eliges tu.
#   ranura-> ranura : se cruzan, que es lo que espera quien arrastra una encima de otra.
#   ranura-> pool   : se quita de las manos (sigue sabida).
#   pool  -> pool   : nada. El monton de abajo no tiene orden que defender.
func _soltar_kit(it: Resource, _origen_pos: int, origen_ranura: bool,
		destino_pos: int, destino_ranura: bool) -> void:
	if it == null or not _se_puede_tocar():
		return
	var pj: PersonajeData = _pj()
	if destino_ranura:
		if _es_magia():
			Game.saber.colocar_hechizo(it as SpellData, destino_pos, pj)
		else:
			Game.saber.colocar_habilidad(it as AbilityData, destino_pos, pj)
	elif origen_ranura:
		if _es_magia():
			Game.saber.quitar_hechizo(it as SpellData, pj)
		else:
			Game.saber.desequipar_habilidad(it as AbilityData, pj)
	else:
		return   # de abajo a abajo: no hay nada que cambiar
	_rebuild()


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
	_soltar_kit(paquete.get("item") as Resource, int(paquete.get("indice", -1)), true, -1, false)


# El nombre corto de lo que va en una celda del kit: un hechizo lleva ademas su coste, que es lo
# que decide si lo puedes lanzar hoy.
func _nombre_kit(it: Resource) -> String:
	if it == null:
		return ""
	if it is SpellData:
		return "%s\n%d de maná" % [it.nombre, (it as SpellData).coste_mana]
	return str(it.get("nombre"))


# LA FICHA de lo elegido en el kit, con su boton de poner o quitar.
func _ficha_kit(pj: PersonajeData, es_magia: bool) -> void:
	if _sel < 0 or _sel >= _kit.size():
		return
	var e: Dictionary = _kit[_sel]
	var it: Resource = e["item"] as Resource
	var puesto: bool = bool(e["puesto"])

	if it == null:
		_title("Ranura libre")
		_note("Elige abajo una de las que se sabe y ponla aquí." if es_magia
			else "Elige abajo una de las que su equipo le permite.")
		return

	if es_magia:
		_ficha_hechizo(it as SpellData)
	else:
		_title(str(it.get("nombre")))
		if it.has_method("es_area"):
			_row("Alcance", "Área" if it.es_area() else "Individual")
		var l := Label.new()
		l.text = it.resumen(Game.saber.manos_de(it, pj)) if it.has_method("resumen") \
			else str(it.get("descripcion"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(l)

	# EL BOTON. Solo en el pueblo, como el resto del equipo.
	var pueblo: bool = _se_puede_tocar()
	var lleno: bool = Game.saber.hechizos_llenos(pj) if es_magia else Game.saber.habilidades_llenas(pj)
	_content.add_child(HSeparator.new())
	if not pueblo:
		_nota_no_se_toca("Solo se cambia en el pueblo. Aquí es solo consulta.")
	elif not puesto and lleno:
		# El motivo, no un boton apagado a secas: con las ranuras llenas hay que decir QUE hacer.
		_note("No le quedan ranuras libres: quítale una de arriba para poder poner esta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(fila)
	var puede: bool = pueblo and (puesto or not lleno)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Quitar" if puesto else "Poner",
		_alternar_kit.bind(it, puesto, es_magia), true, puede)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Mete o saca lo elegido. Al hacerlo la lista cambia de tamaño, asi que la seleccion se lleva a la
# ranura donde ha acabado (o a la primera): dejarla en el indice viejo apuntaba a otra cosa.
func _alternar_kit(it: Resource, puesto: bool, es_magia: bool) -> void:
	if it == null or not _se_puede_tocar():
		return
	var pj: PersonajeData = _pj()
	if es_magia:
		if puesto:
			Game.saber.quitar_hechizo(it as SpellData, pj)
		else:
			Game.saber.equipar_hechizo(it as SpellData, pj)
	else:
		if puesto:
			Game.saber.desequipar_habilidad(it as AbilityData, pj)
		else:
			Game.saber.equipar_habilidad(it as AbilityData, pj)
	_sel = 0
	_rebuild()


# Ficha de un hechizo. TODO sale de sus campos: si tocas un numero en el .tres, esto se actualiza
# solo (la 'descripcion' es solo SABOR y no repite ninguna cifra).
func _ficha_hechizo(s: SpellData) -> void:
	_title(str(s.nombre))
	_row("Encantamiento", "%s (%d frase%s)" % [
		s.longitud_texto(), s.longitud(), "" if s.longitud() == 1 else "s"])
	_row("Coste", "%d de maná" % s.coste_mana)
	if s.elemento != Elementos.Elemento.NINGUNO:
		_row("Elemento", Elementos.nombre(s.elemento))

	# DAÑO: el de ESTE personaje, ya multiplicado por su poder magico. Es el numero que va a salir en
	# el combate, no una cifra de catalogo. La etiqueta lleva el "(100%)" porque este numero es la
	# REFERENCIA de la que salen todos los porcentajes de la frase de abajo, y NO el daño total que
	# reparte el hechizo (la Andanada pone 43 y luego dice 150% + 75%, que suman bastante mas).
	var ref: float = s.dano_mostrado() * Game.ficha.poder_magico(_pj())
	if s.tipo == SpellData.TipoEfecto.ATAQUE and s.dano_base > 0.0:
		_row("Daño base (100 %)", "%.0f" % ref)
	# CURA: lo que pone ESTE personaje (su Magia y su baston), aparte del % de vida. La cura no escala
	# como el daño (ver StatsMath.resolve_heal), por eso no sale de 'ref'.
	var cura_magica: float = Game.estados_mapa.cura_magica_de(s, _pj())
	if s.tipo == SpellData.TipoEfecto.CURACION:
		_row("Cura", "%s de la vida máxima + %.0f" % [s._pct(s.cura_pct), cura_magica])

	var mecanica: String = s.descripcion_mecanica(ref, cura_magica)
	if mecanica != "":
		_content.add_child(HSeparator.new())
		var l := Label.new()
		l.text = mecanica
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(l)
	# (Sin coletilla de "el daño es el tuyo, con tu Magia y el arma": el numero de arriba YA es el
	# suyo, y explicar de donde sale es lo que sobra.)
	# La AFINIDAD de un imbue de cuerpo sigue en tabla: son varios elementos con su multiplicador
	# cada uno, y eso es una lista de verdad, no una frase.
	if s.es_imbuicion() and s.imbue_tipo == 2:
		_afinidad_hechizo(s)

	_content.add_child(HSeparator.new())
	_title("Encantamiento")
	for i in s.frases.size():
		var f := Label.new()
		f.text = "  %d. «%s»" % [i + 1, s.frases[i]]
		f.add_theme_color_override("font_color", Color(0.85, 0.8, 0.95))
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(f)

	if s.descripcion != "":
		_content.add_child(HSeparator.new())
		_note(s.descripcion)

	# LO QUE TE PRESTA EL ARMA. Hay que decirlo: en la rejilla se pinta igual que las demas, asi que
	# sin esta linea el dia que cambias de arma la magia desaparece de la ficha y parece un fallo del
	# juego. Solo sale si NO te lo has aprendido: leido el grimorio ya es tuyo y deja de ser prestado.
	var p_pres: PersonajeData = _pj()
	if s == Game.saber.hechizo_del_arma(p_pres) and not Game.saber.hechizos_sabidos(p_pres).has(s):
		var fuente = p_pres.equipped_main
		if not (fuente is WeaponData and fuente.hechizo_base == s):
			fuente = p_pres.equipped_off
		_content.add_child(HSeparator.new())
		# Se habla de "el arma" y no del nombre para lo demas: en femenino (Varita) y en masculino
		# (Baston) tiene que leerse igual, y encadenar generos aqui es como suenan las traducciones malas.
		_note("Viene de serie con su %s: puede lanzarlo mientras lleve el arma, pero no "
			% (str(fuente.nombre) if fuente != null else "arma")
			+ "lo ha aprendido. Si la suelta, lo pierde; su grimorio se lo dejaría para siempre.")


# Lo que te da y lo que te cuesta la afinidad de un imbue de CUERPO. Los % se DERIVAN de la tabla y
# de la franja de intensidad del hechizo, asi que nunca mienten.
func _afinidad_hechizo(s: SpellData) -> void:
	var resiste: Array = []
	var debil: Array = []
	for e in Elementos.PERFIL_DEFECTO.get(s.elemento, {}):
		var puro: float = float(Elementos.PERFIL_DEFECTO[s.elemento][e])
		var m: float = Elementos.escalar_intensidad(puro, s.imbue_intensidad)
		# En positivo y sin restas mentales: "20% de resistencia" / "+20% de daño".
		if m < 0.99:
			resiste.append("%s (%d%% de resistencia)" % [Elementos.nombre(e), roundi((1.0 - m) * 100.0)])
		elif m > 1.01:
			debil.append("%s (+%d%% de daño recibido)" % [Elementos.nombre(e), roundi((m - 1.0) * 100.0)])
	if not resiste.is_empty():
		_row("🛡 Resiste", ", ".join(resiste))
	var inm: Array = []
	for id in Elementos.inmunidades_de(s.elemento):
		inm.append(String(StatusEffects.def(id).get("nombre", "?")))
	if not inm.is_empty():
		_row("Inmune a", ", ".join(inm))
	var st: float = Elementos.stun_taken_por_afinidad(s.elemento)
	if st < 0.99:
		_row("Aturdimiento", "%d%% menos de probabilidad de quedar Aturdido" % roundi((1.0 - st) * 100.0))
	if not debil.is_empty():
		_row("⚠ Débil a", ", ".join(debil))


# ============================================================
#  4 · ARMADURA   (las cinco piezas)
# ============================================================

func _sec_armadura() -> void:
	if _cambiando:
		_cambiar_arma()   # la misma pantalla de cambiar que las armas
		return
	var pj: PersonajeData = _pj()
	_sel = clampi(_sel, 0, ARMOR_SLOTS.size() - 1)

	# CENTRO: una celda por slot. El baul es COMUN a todo el grupo, asi que la misma pieza aparece en
	# el catalogo de los tres: por eso las celdas del cambio llevan el nombre de quien la lleva.
	var piezas: Array = []
	for slot in ARMOR_SLOTS:
		var pieza: Resource = pj.get("equipped_" + slot) as Resource
		piezas.append(_celda_equipo(pieza, ARMOR_SLOT_LABELS[slot],
			Game.escaparate.item_display_name(pieza) if pieza != null else "(sin pieza)"))
	MenuScaffold._TRejillas.rejilla_objetos(_lista, piezas, _sel, _pick, _columnas(), LADO_CELDA)
	# Los SETS DE RUNAS de la armadura que llevas (x/5; en verde desde 2, que es cuando empieza a dar).
	_lista.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_lista, pj, RunaSetData.Tipo.ARMADURA)

	# DERECHA: la pieza elegida.
	var slot_sel: String = ARMOR_SLOTS[_sel]
	var actual: Resource = pj.get("equipped_" + slot_sel) as Resource
	if actual == null:
		_title(ARMOR_SLOT_LABELS[slot_sel])
		_note("Sin pieza. Va ligero: más velocidad y ninguna defensa en esta ranura.")
	else:
		MenuScaffold.titulo_item(_content, Game.escaparate.item_display_name(actual),
			Game.escaparate.color_rareza_de(actual), Game.escaparate.intensidad_rareza_de(actual), 17)
		MenuScaffold._TPastillasModal.banner_item(_content, actual, Game.escaparate.item_plus(actual),
			ARMOR_SLOT_LABELS[slot_sel])
		_resumen_pieza(_content, actual)   # lo importante + runas; lo demas en ⌕ Información

	var pueblo: bool = _se_puede_tocar()
	_content.add_child(HSeparator.new())
	_nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(fila)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Cambiar", _abrir_cambio, true, pueblo)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ============================================================
#  5 · DESARROLLO   (desarrollos y pasivas)
#
#  Las dos capas de perks de este personaje, cada una con su regla:
#    - DESARROLLO: lo eliges tu al subir de nivel, y sube de rango (I..S) solo, con su contador
#      OCULTO. Lo que NO se enseña nunca es cuanto te falta para desbloquear uno (ver el comentario
#      de Game.excelia.DESARROLLOS): el contador es secreto a proposito.
#    - PASIVAS: no se eligen. Caen solas, rarisimo, y solo aparecen al actualizar el estado en el
#      altar. Aqui se ven las que YA tienes; las pendientes no salen, que para eso son pendientes.
# ============================================================

func _sec_desarrollo() -> void:
	var pj: PersonajeData = _pj()
	var desarrollos: Array = _mis_desarrollos(pj)
	var pasivas: Array = _mis_pasivas(pj)

	# Las subpestañas SOLO si tienes de las dos clases. Con una sola, se ve esa; SIN NINGUNA sale
	# Desarrollo vacio con su explicacion, que es lo que se pidio: el hueco tiene que decir que ahi
	# va a haber algo algun dia.
	var las_dos: bool = not desarrollos.is_empty() and not pasivas.is_empty()
	if las_dos:
		MenuScaffold._TPiezasMenu.subpestanas(_barra_sub, ["Desarrollo", "Pasivas"], ["engranaje", "flor"],
			_sub, _on_sub)
	elif pasivas.is_empty():
		_sub = 0
	else:
		_sub = 1   # solo pasivas: se enseñan sin preguntar

	if _sub == 1:
		_lista_desarrollo(pasivas, "HABILIDADES PASIVAS",
			"No se eligen: aparecen solas al actualizar el estado en el altar.",
			"Ninguna. Caen por sí solas, muy de vez en cuando, haciendo lo que sea que las despierta.")
		return
	_lista_desarrollo(desarrollos, "HABILIDADES DE DESARROLLO",
		"Eliges una al subir de nivel. Suben de rango (I → S) haciendo lo suyo.",
		"Ninguna todavía. Se elige una al subir de nivel, en el altar.",
		"Sin nada elegido")


# Los desarrollos que este personaje TIENE (rango > 0), cada uno ya con su rango leido.
func _mis_desarrollos(pj: PersonajeData) -> Array:
	var out: Array = []
	for d in Game.excelia.DESARROLLOS:
		var rango: int = Game.desarrollos.desarrollo_rango(str(d["id"]), pj)
		if rango <= 0:
			continue
		out.append({"nombre": str(d["nombre"]), "desc": str(d["desc"]),
			"pie": "rango %s" % Game.desarrollos.letra_rango(rango), "color": AMBAR, "brillo": 0.0})
	return out


func _mis_pasivas(pj: PersonajeData) -> Array:
	var out: Array = []
	for p in Game.excelia.PASIVAS_RNG:
		if not Game.excelia.tiene_pasiva(str(p["id"]), pj):
			continue
		# Amarillo legendario y centelleando, igual que cuando aparecio en el altar: es lo mas raro
		# que hay en el juego y tiene que seguir cantando cada vez que abres la ficha.
		out.append({"nombre": str(p["nombre"]), "desc": Game.excelia.pasiva_desc(p),
			"pie": "pasiva", "color": Upgrades.rareza_color(4), "brillo": 1.0})
	return out


# 'vacio' es la explicacion de por que no hay nada, y va SOLO en la columna del centro: repetirla en
# la ficha de la derecha era decir dos veces la misma frase en la misma pantalla. La derecha se queda
# con 'titulo_vacio', que dice OTRA cosa (que no hay nada elegido, no por que).
func _lista_desarrollo(nodos: Array, titulo: String, nota: String, vacio: String,
		titulo_vacio: String = "Nada todavía") -> void:
	MenuScaffold.titulo(_lista, titulo, 15)
	MenuScaffold._TPiezasMenu.nota(_lista, nota)
	if nodos.is_empty():
		MenuScaffold._TPiezasMenu.nota(_lista, vacio)
		_title(titulo_vacio)
		return
	_sel = clampi(_sel, 0, nodos.size() - 1)
	var labels: Array = []
	var colores: Array = []
	var intens: Array = []
	for n in nodos:
		labels.append("%s\n%s" % [n["nombre"], n["pie"]])
		colores.append(n["color"])
		intens.append(float(n["brillo"]))
	var grid := VBoxContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_child(grid)
	# Con celda_item y no con cuadricula: estas llevan COLOR y BRILLO (una pasiva legendaria tiene
	# que cantar), y eso es justo lo que celda_item añade encima de un boton normal.
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(g)
	for i in labels.size():
		MenuScaffold._TCarruselItems.celda_item(g, String(labels[i]), Vector2(0, 66), i == _sel, _pick.bind(i),
			colores[i], float(intens[i]))

	var nodo: Dictionary = nodos[_sel]
	MenuScaffold.titulo_item(_content, String(nodo["nombre"]), nodo["color"],
		float(nodo["brillo"]), 17)
	# El rango NO se repite aqui: ya lo pone la celda que acabas de pulsar, y una fila "Estado: rango
	# I" al lado de un boton que dice "rango I" es decir dos veces lo mismo en dos palmos.
	_content.add_child(HSeparator.new())
	var l := Label.new()
	l.text = String(nodo["desc"])
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


# ============================================================
#  ¿QUIEN LLEVA ESTO?
#  El baul es COMUN a todo el grupo, asi que la misma espada aparece en el catalogo de los tres.
#  Equiparsela a uno se la quita al otro (Game.ficha._quitar_a_los_demas): es lo que se quiere, pero tiene
#  que VERSE antes de pulsar, o le dejas a alguien en pelotas sin enterarte.
# ============================================================

# El companero que lleva PUESTO este objeto, o null si no lo lleva nadie mas. Nunca devuelve al
# personaje que estas mirando: que lo lleve el no es un conflicto, es el estado normal.
func _quien_lleva(item: Resource) -> PersonajeData:
	var otro: PersonajeData = Game.mejora.quien_lleva(item)
	return null if otro == _pj() else otro


# ¿Se le puede cambiar algo (equipo, habilidades, magias) al que estoy mirando? Solo en el pueblo, y
# solo si no esta DE ENCARGO: quien esta fuera se ha llevado lo que tiene puesto. Se le sigue pudiendo
# mirar la ficha, que es solo consulta.
func _se_puede_tocar() -> bool:
	return Game.en_pueblo() and not Game.encargos_grupo.esta_de_encargo(_pj())


# La nota que explica por que no se puede tocar. 'fuera_del_pueblo' es la de cada seccion.
func _nota_no_se_toca(fuera_del_pueblo: String) -> void:
	if Game.encargos_grupo.esta_de_encargo(_pj()):
		_note("Está de encargo: no se le puede cambiar nada hasta que recojas el encargo.")
	elif not Game.en_pueblo():
		_note(fuera_del_pueblo)


func _etiqueta_con_dueno(item: Resource, base: String) -> String:
	var otro: PersonajeData = _quien_lleva(item)
	return base if otro == null else "%s\n🔒 %s" % [base, otro.nombre]


# Linea de aviso en la FICHA (en rojo): quien lo lleva puesto. Va en la ficha ademas de en la celda
# porque la celda solo tiene sitio para el nombre, y aqui es donde el jugador se para a mirar antes
# de pulsar Equipar.
func _aviso_dueno(item: Resource) -> void:
	var otro: PersonajeData = _quien_lleva(item)
	if otro == null:
		return
	var l := Label.new()
	l.text = "🔒 Lo lleva puesto %s. Si lo equipas, se lo quitas." % otro.nombre
	if Game.encargos_grupo.esta_de_encargo(otro):
		l.text = "🔒 Lo lleva %s, que está de encargo: no se le puede quitar." % otro.nombre
	l.add_theme_color_override("font_color", Color(0.9, 0.5, 0.5))
	l.add_theme_font_size_override("font_size", 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


# Modal de "esto lo lleva puesto Fulano, ¿se lo quito?". Es un si/no y no un aviso pasivo a
# proposito: desnudar a un companero por un clic de mas es justo el error que hay que evitar, y al
# volver a la mazmorra ya no hay forma de deshacerlo.
func _confirmar_robo(item: Resource, al_aceptar: Callable) -> void:
	var otro: PersonajeData = _quien_lleva(item)
	if otro == null:
		al_aceptar.call()   # no lo lleva nadie: no hay nada que preguntar
		return
	_cerrar_modal()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_root, "Lo lleva puesto %s" % otro.nombre, MenuScaffold._TPastillasModal.ANCHO_MODAL, _cerrar_modal)
	_modal = m["capa"]
	_ver_muneco(false)
	var cuerpo: VBoxContainer = m["cuerpo"]
	var d := Label.new()
	d.text = "%s se lo quitará a %s, que se quedará con ese hueco vacío." % [_pj().nombre, otro.nombre]
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_color_override("font_color", GRIS)
	cuerpo.add_child(d)
	MenuScaffold.titulo_item(cuerpo, Game.escaparate.item_display_name(item), Game.escaparate.color_rareza_de(item),
		Game.escaparate.intensidad_rareza_de(item), 16)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cancelar", _cerrar_modal, false)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Sí, quitárselo", func():
		_cerrar_modal()
		al_aceptar.call())


# ============================================================
#  FICHAS DE EQUIPO
#  Los numeros REALES (los mismos que usa el combate: Upgrades.*_mods con el tier/rareza/mejoras del
#  objeto), no los del .tres. Una daga T3 +3 NO pega lo que dice su plantilla; entre parentesis va lo
#  que ponen las mejoras, para ver cuanto ha subido.
# ============================================================

func _weapon_stats(vb: VBoxContainer, w: WeaponData) -> void:
	if w == null:
		return
	var m: Dictionary = Game.desgaste.meta_de(w)
	var tier: int = int(m["tier"])
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	var tmult: float = Game.desgaste.tier_mult(tier)
	var mods: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, mejoras)
	# El BASE de ESTA arma no es el del .tres: es el suyo con su tier y su rareza, sin las mejoras.
	var base: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, {})

	var tipo: String = WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)]
	_row_en(vb, "Tipo", tipo + ("  ·  magia" if w.es_magica else ""))
	_row_en(vb, "Manejo", "Dos manos" if w.dos_manos else "Una mano")
	# EL DAÑO APLICADO POR GOLPE, no el raw: el raw ya lo multiplican tu Fuerza y el motion value
	# antes de llegar al enemigo. El motion value no tiene fila propia porque va dentro de este
	# numero. El DESGASTE de ESTA pieza entra en la cuenta: decir "20 de ataque" con la fila de abajo
	# marcando un 60% es contar dos cosas que no casan (el combate ya le aplica el ×0.90).
	var dur: float = Game.desgaste.durabilidad_item(w)
	_row_en(vb, "Ataque", _con_mejoras("%.1f",
		MenuScaffold._TFilasDefensa.dano_arma(w, float(base["raw"]), _pj(), dur),
		MenuScaffold._TFilasDefensa.dano_arma(w, float(mods["raw"]), _pj(), dur)))
	_row_en(vb, "Velocidad", _con_mejoras("×%.2f",
		w.velocidad_mult * float(base["vel_mult"]), w.velocidad_mult * float(mods["vel_mult"])))
	var crit: float = float(mods["crit"])
	if crit != 0.0:
		_row_en(vb, "Probabilidad de crítico", _con_mejoras_pct(float(base["crit"]), crit))
	_row_en(vb, "Daño crítico", _con_mejoras("×%.2f",
		StatsMath.CRIT_MULT + float(base["crit_dmg"]), StatsMath.CRIT_MULT + float(mods["crit_dmg"])))
	if float(mods["precision"]) > 0.0:
		_row_en(vb, "Acierto", "+%s" % _fmt_pct(float(mods["precision"])))
	if float(mods["evasion"]) > 0.0:
		_row_en(vb, "Esquiva", "+%s" % _fmt_pct(float(mods["evasion"])))
	if float(mods["aturdir"]) > 0.0:
		_row_en(vb, "Probabilidad de aturdir", _con_mejoras_pct(float(base["aturdir"]), float(mods["aturdir"])))
	if Upgrades.penetracion_arma(w) > 0.0:
		_row_en(vb, "Ignora Defensa", _fmt_pct(Upgrades.penetracion_arma(w)))
	if w.es_magica:
		var mg: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, mejoras)
		var mgb: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, {})
		_magic_stats(vb, mg, mgb, w.mp_regen_turno, w.cast_vel_mult)
	_pie_pieza(vb, w, mejoras, rareza)


# La ficha del ESCUDO, hermana de _weapon_stats: mismos numeros REALES (Upgrades.shield_mods) y el
# mismo desglose "base + (lo que ponen las mejoras) = total". Con el numero pelado veias "Bloqueo
# 15%" y no habia forma de saber que 5 de esos puntos los ponia el Refuerzo que acababas de forjar.
func _shield_stats(vb: VBoxContainer, sh: ShieldData, tier: int, rareza: int,
		mejoras: Dictionary) -> void:
	var tmult: float = Game.desgaste.tier_mult(tier)
	var mods: Dictionary = Upgrades.shield_mods(sh, tmult, rareza, mejoras)
	var base: Dictionary = Upgrades.shield_mods(sh, tmult, rareza, {})
	var tamanos: Array = MenuScaffold._TFilasDefensa.SHIELD_TAMANO_LABELS
	_row_en(vb, "Tipo", "Escudo %s  ·  mano secundaria"
		% String(tamanos[clampi(int(sh.tamano), 0, tamanos.size() - 1)]).to_lower())
	# Lo primero, la DEFENSA: es lo que crece con tier, rareza y mejoras. Y solo cuenta al Defender.
	# Es PLANA (se suma DESPUES del multiplicador de Resistencia, al reves que la armadura), asi que
	# el numero YA es lo que te da: no hace falta una fila "para ti".
	_row_en(vb, "Defensa al bloquear", _con_mejoras("%.1f", float(base["def"]), float(mods["def"])))
	# Y la MAGICA (17/11): la misma, por la fraccion de su tamaño. Solo cuenta al Defender contra golpes magicos.
	_row_en(vb, "Defensa mágica al bloquear", _con_mejoras("%.1f", float(base["mdef"]), float(mods["mdef"])))
	# El bloqueo NO lleva tier ni rareza (es del tamaño): lo unico que lo sube es el Refuerzo, y eso
	# es justo lo que enseña el parentesis. Contra la magia, la parte de su tamaño (ShieldData.BLOQUEO_MAGIA_FRAC).
	_row_en(vb, "Bloqueo", _con_mejoras_pct(float(base["bloqueo"]), float(mods["bloqueo"])))
	_row_en(vb, "Bloqueo contra la magia", _fmt_pct(float(mods["bloqueo"]) * float(mods["bloqueo_magia_frac"])))
	if float(mods["resist_estados"]) > 0.0:
		_row_en(vb, "Resistencia a estados",
			_con_mejoras_pct(float(base["resist_estados"]), float(mods["resist_estados"])))
	_row_en(vb, "Velocidad", "×%.2f" % float(mods["vel_mult"]))
	_row_en(vb, "Penalización a la esquiva", "-%s" % _fmt_pct(float(mods["evasion_penal"])))


# Las lineas magicas (baston y varita comparten math: Upgrades.magic_mods). 'mg' = con mejoras,
# 'mgb' = el mismo item SIN ellas (su base con tier y rareza).
func _magic_stats(vb: VBoxContainer, mg: Dictionary, mgb: Dictionary, regen_base: float,
		cast_base: float) -> void:
	# EL ATAQUE MAGICO, no la amplificacion. "×11.82" no se puede comparar con un ataque y ademas
	# rinde una cosa en un mago y otra en un guerrero (multiplica TU Magia): se convierte a daño con
	# el hechizo de referencia, que es la misma moneda que el ataque fisico de arriba.
	_row_en(vb, "Ataque mágico", _con_mejoras("%.1f",
		MenuScaffold._TFilasDefensa.dano_magico(_pj(), float(mgb["magic_amp"])),
		MenuScaffold._TFilasDefensa.dano_magico(_pj(), float(mg["magic_amp"]))))
	var regen_b: float = regen_base * float(mgb["regen_mult"])
	var regen_t: float = regen_base * float(mg["regen_mult"])
	_row_en(vb, "Regeneración de maná", _con_mejoras("%.2f", regen_b, regen_t) + " /turno")
	MenuScaffold._TPiezasMenu.nota(vb, "La regeneración sigue mientras recita: un conjuro corto tarda 2 turnos, así que "
		+ "en ese tiempo recupera %s de maná." % StatusEffects._TTextosEstado.num(regen_t * 2.0))
	_row_en(vb, "Velocidad de recitado", _con_mejoras("×%.2f",
		cast_base + float(mgb["cast_vel_add"]), cast_base + float(mg["cast_vel_add"])))
	if float(mg["mana_reduccion"]) > 0.0:
		_row_en(vb, "Coste de maná", "-%s" % _fmt_pct(float(mg["mana_reduccion"])))
	# CRITICO MAGICO del arma (lo que aporta ELLA; la parte que pone tu Destreza va en la lupa). Es
	# lo que sube la mejora de Precision en un baston o una varita.
	if float(mg["crit_magico"]) != 0.0:
		_row_en(vb, "Crítico mágico",
			_con_mejoras_pct(float(mgb["crit_magico"]), float(mg["crit_magico"])))
	_row_en(vb, "Daño crítico mágico", _con_mejoras("×%.2f",
		StatsMath.CRIT_MULT + float(mgb["crit_dmg_magico"]),
		StatsMath.CRIT_MULT + float(mg["crit_dmg_magico"])))


func _off_stats(vb: VBoxContainer, item: Resource) -> void:
	if item == null:
		MenuScaffold._TPiezasMenu.nota(vb, "(sin mano secundaria)")
		return
	if item is WeaponData:
		_weapon_stats(vb, item as WeaponData)
		return
	# Escudo y varita tambien tienen su tier/rareza/mejoras.
	var m: Dictionary = Game.desgaste.meta_de(item)
	var tier: int = int(m["tier"])
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	if item is ShieldData:
		_shield_stats(vb, item as ShieldData, tier, rareza, mejoras)
	elif item is WandData:
		var wd := item as WandData
		var tm: float = Game.desgaste.tier_mult(tier)
		_magic_stats(vb, Upgrades.magic_mods(wd.magic_amp, tm, rareza, mejoras),
			Upgrades.magic_mods(wd.magic_amp, tm, rareza, {}), wd.mp_regen_turno, wd.cast_vel_mult)
	_pie_pieza(vb, item, mejoras, rareza)


# Ficha de una pieza de armadura. Las filas salen de MenuScaffold._TFilasDefensa.filas_armadura, que es la MISMA
# fuente que usa la ficha de detalle del combate. Se le pasan la DURABILIDAD y el factor de
# Resistencia de quien la esta mirando, que es lo que convierte la defensa de la pieza en la defensa
# que de verdad te da a ti.
func _armor_stats(vb: VBoxContainer, a: ArmorData) -> void:
	if a == null:
		return
	var am: Dictionary = Game.desgaste.meta_de(a)
	var mejoras: Dictionary = am["mejoras"]
	for f in MenuScaffold._TFilasDefensa.filas_armadura(a, int(am["tier"]), int(am["rareza"]), mejoras,
			Game.desgaste.durabilidad_item(a), MenuScaffold._TFilasDefensa.factor_resistencia(_pj()),
			MenuScaffold._TFilasDefensa.factor_voluntad(_pj())):
		_row_en(vb, str(f[0]), str(f[1]))
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(a), Game.desgaste.durabilidad_color(a))
	if not mejoras.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, _lista_mejoras(mejoras))


# El pie comun de toda pieza: en cuantos huecos de mejora va, cuanto le queda de vida y EN QUE se
# gastaron. La lista de mejoras va en su propia linea porque con 12 huecos (obra maestra) no cabe
# nunca al lado del contador.
func _pie_pieza(vb: VBoxContainer, item: Resource, mejoras: Dictionary, rareza: int) -> void:
	_row_en(vb, "Mejoras", "%d / %d" % [
		Upgrades.total_mejoras(mejoras), Upgrades.rareza_slots(rareza)])
	# DESGASTE: gastada pega menos y ROTA se va a los suelos. Se repara en el herrero.
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(item), Game.desgaste.durabilidad_color(item))
	if not mejoras.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, _lista_mejoras(mejoras))


# LA FICHA CORTA de una pieza (08/10/2026, lo pidio el usuario: "deja solo lo mas importante y lo otro con un boton tipo
# el de info"): los dos o tres numeros que deciden, sus RUNAS (set con las piezas que llevas, en verde si funciona) y la
# durabilidad. Todo lo demas, en el modal de _abrir_ficha_completa.
func _resumen_pieza(vb: VBoxContainer, item: Resource) -> void:
	var m: Dictionary = Game.desgaste.meta_de(item)
	var tmult: float = Game.desgaste.tier_mult(int(m["tier"]))
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	if item is WeaponData:
		var w := item as WeaponData
		var mods: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, mejoras)
		var tipo: String = WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)]
		_row_en(vb, "Tipo", "%s  ·  %s" % [tipo, "dos manos" if w.dos_manos else "una mano"])
		if w.es_magica:
			var mg: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, mejoras)
			_row_en(vb, "Ataque mágico", "%.1f" % MenuScaffold._TFilasDefensa.dano_magico(_pj(), float(mg["magic_amp"])))
		_row_en(vb, "Ataque", "%.1f" % MenuScaffold._TFilasDefensa.dano_arma(w, float(mods["raw"]), _pj(), Game.desgaste.durabilidad_item(w)))
		_row_en(vb, "Probabilidad de crítico", _fmt_pct(float(mods["crit"])))
		_row_en(vb, "Daño crítico", "×%.2f" % (StatsMath.CRIT_MULT + float(mods["crit_dmg"])))
	elif item is ShieldData:
		var sm: Dictionary = Upgrades.shield_mods(item as ShieldData, tmult, rareza, mejoras)
		_row_en(vb, "Defensa al bloquear", "%.1f" % float(sm["def"]))
		_row_en(vb, "Defensa mágica al bloquear", "%.1f" % float(sm["mdef"]))
		_row_en(vb, "Bloqueo", _fmt_pct(float(sm["bloqueo"])))
		_row_en(vb, "Bloqueo contra la magia", _fmt_pct(float(sm["bloqueo"]) * float(sm["bloqueo_magia_frac"])))
	elif item is WandData:
		var wd := item as WandData
		var mgw: Dictionary = Upgrades.magic_mods(wd.magic_amp, tmult, rareza, mejoras)
		_row_en(vb, "Ataque mágico", "%.1f" % MenuScaffold._TFilasDefensa.dano_magico(_pj(), float(mgw["magic_amp"])))
		_row_en(vb, "Crítico mágico", _fmt_pct(float(mgw["crit_magico"])))
	elif item is ArmorData:
		for f in MenuScaffold._TFilasDefensa.filas_armadura(item as ArmorData, int(m["tier"]), rareza, mejoras,
				Game.desgaste.durabilidad_item(item), MenuScaffold._TFilasDefensa.factor_resistencia(_pj()), MenuScaffold._TFilasDefensa.factor_voluntad(_pj())):
			if str(f[0]) in ["Defensa", "Defensa mágica", "Defensa de la pieza", "Defensa mágica de la pieza"]:
				_row_en(vb, str(f[0]), str(f[1]))
	_row_en(vb, "Mejoras", "%d / %d" % [Upgrades.total_mejoras(mejoras), Upgrades.rareza_slots(rareza)])
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(item), Game.desgaste.durabilidad_color(item))
	MenuScaffold._TRunasSets.bloque_runas(vb, item)
	# LA LUPA de la pieza: la ficha entera en un modal.
	var lupa := HBoxContainer.new()
	lupa.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(lupa)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(lupa, "⌕  Información", _abrir_ficha_completa.bind(item), false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# La FICHA ENTERA de una pieza, en un modal con scroll (lo de antes en la columna, mas sus runas).
func _abrir_ficha_completa(item: Resource) -> void:
	_cerrar_modal()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_root, Game.escaparate.item_display_name(item), 640.0, _cerrar_modal)
	_modal = m["capa"]
	_ver_muneco(false)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 440)
	(m["cuerpo"] as VBoxContainer).add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	if item is WeaponData:
		_weapon_stats(vb, item as WeaponData)
	elif item is ArmorData:
		_armor_stats(vb, item as ArmorData)
	else:
		_off_stats(vb, item)
	MenuScaffold._TRunasSets.bloque_runas(vb, item)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cerrar", _cerrar_modal)


# "Agudeza 2, Precision 1": en QUE se gastaron las mejoras (dos armas con el mismo +N pueden ser
# cosas muy distintas).
func _lista_mejoras(mejoras: Dictionary) -> String:
	var partes: PackedStringArray = []
	for cat in mejoras:
		partes.append("%s %d" % [Upgrades.cat_nombre(str(cat)), int(mejoras[cat])])
	return ", ".join(partes)


# "14.5 + (6.1) = 20.6". El BASE ya lleva dentro el tier y la rareza de ESTE objeto (no es el numero
# del .tres); lo que va ENTRE PARENTESIS es lo que ponen las mejoras. Sin mejoras, el numero a secas.
#
# DELEGA en MenuScaffold: la ficha de armadura de alli usa la misma cuenta, y dos copias del mismo
# formato acaban discrepando en el umbral (¿0.005 o 0.05?) el dia que alguien afine una sola.
func _con_mejoras(fmt: String, base: float, total: float) -> String:
	return MenuScaffold._TFilasDefensa._con_mejoras(fmt, base, total)


func _con_mejoras_pct(base: float, total: float) -> String:
	if absf(total - base) < 0.0005:
		return "+%s" % _fmt_pct(total)
	return "%s + (%s) = %s" % [_fmt_pct(base), _fmt_pct(total - base), _fmt_pct(total)]


func _main_nombre(item: Resource) -> String:
	return "— (sin arma)" if item == null else Game.escaparate.item_display_name(item)


func _off_nombre(item: Resource) -> String:
	return "— (sin secundaria)" if item == null else Game.escaparate.item_display_name(item)


# UNA CELDA de la rejilla de equipo: el objeto puesto en esa ranura, o la ranura vacia. El rotulo del
# pie es el de la RANURA y no el del objeto, para que la rejilla se lea igual con o sin pieza.
func _celda_equipo(item: Resource, ranura: String, nombre: String) -> Dictionary:
	return {"item": item, "pie": ranura, "tooltip": "%s: %s" % [ranura, nombre], "marca": ""}


# ============================================================
#  Cuentas y helpers
# ============================================================

# El Combatant de quien estas mirando, que es de donde salen TODAS las stats de esta pantalla.
#
# crear_player_combatant() concreta el −1 (= "lleno") de vida/maná, asi que se guardan y se
# restauran los sentinels: aqui solo se LEE, y mutar el estado persistente por abrir una ficha
# curaria al personaje sin que nadie lo pidiera.
func _combatiente() -> Combatant:
	var pj: PersonajeData = _pj()
	var hp_was: float = pj.current_hp
	var mp_was: float = pj.current_mp
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	pj.current_hp = hp_was
	pj.current_mp = mp_was
	return c


# Ataque TOTAL (raw): (base + arma) × factor_fuerza × estados, SIN el motion value (ese se aplica por
# golpe). Es la misma cuenta que combate_detalle._atk_total.
# (17/11) CON lo que pega el arma de la mano (motion_value), como la ficha del arma y como pega de verdad (Combatant.atk):
# «un 200 % del Ataque» de una habilidad tiene que cuadrar con este numero.
func _ataque_total(c: Combatant) -> float:
	return (c.base_ataque() + c.ataque_arma) * c.factor_ataque_crudo() * c.motion_value * c.status_atk_mult()


# El critico es un CONTEST (tu Destreza contra la Agilidad de quien recibe el golpe); aqui no hay
# rival delante, asi que se mide contra un maniqui con TUS mismas stats.
func _crit_fisico(c: Combatant) -> float:
	return clampf(StatsMath.crit_chance(float(c.abilities.destreza),
		float(c.abilities.agilidad)) + c.crit_bonus_promedio() + c.crit_flat, 0.0, 1.0)


# El magico NO se promedia por manos: loadout_mods ya suma lo del baston y lo de la varita.
func _crit_magico(c: Combatant) -> float:
	return clampf(StatsMath.crit_chance(float(c.abilities.destreza),
		float(c.abilities.agilidad)) + c.crit_magico, 0.0, 1.0)


# UN SOLO formato para el daño critico en toda la pantalla, el mismo que la ficha de combate.
func _crit_dmg_txt(extra: float) -> String:
	var m: float = StatsMath.CRIT_MULT + extra
	return "×%.2f (+%d%%)" % [m, roundi((m - 1.0) * 100.0)]


# COPIA de las habilidades con UNA puesta a cero. Sirve para medir lo que aporta esa habilidad por
# DIFERENCIA: "lo que tienes" menos "lo que tendrias sin ella". Se hace asi y no reescribiendo cada
# formula porque reescribirlas es de donde venia el desfase (las aditivas de los enemigos frente a
# las multiplicativas del jugador). Por diferencia da igual cual sea la formula: sale la de verdad.
func _sin_habilidad(ab: Abilities, cual: String) -> Abilities:
	var z := Abilities.new()
	z.fuerza = ab.fuerza
	z.resistencia = ab.resistencia
	z.destreza = ab.destreza
	z.agilidad = ab.agilidad
	z.magia = ab.magia
	z.voluntad = ab.voluntad
	z.set(cual, 0)
	return z


func _fmt_pct(x: float) -> String:
	return "%.1f%%" % (x * 100.0)


# --- Piezas de la ficha de la derecha (la columna estrecha) ---
# El ancho de etiqueta es 150 y no los 170 de MenuScaffold._TPiezasMenu.fila: la ficha mide ANCHO_FICHA, y con
# 170 un valor largo ("14.5 + (6.1) = 20.6") se partia en dos lineas en casi todas las filas.

func _title(txt: String) -> void:
	MenuScaffold.titulo(_content, txt, 16, AMBAR)


func _row(etiqueta: String, valor: String, color: Variant = null) -> void:
	MenuScaffold._TPiezasMenu.fila(_content, etiqueta, valor, 200, color)


func _row_en(vb: VBoxContainer, etiqueta: String, valor: String, color: Variant = null) -> void:
	MenuScaffold._TPiezasMenu.fila(vb, etiqueta, valor, 200, color)


func _note(txt: String) -> void:
	MenuScaffold._TPiezasMenu.nota(_content, txt)


func _note_en(vb: VBoxContainer, txt: String) -> void:
	MenuScaffold._TPiezasMenu.nota(vb, txt)
