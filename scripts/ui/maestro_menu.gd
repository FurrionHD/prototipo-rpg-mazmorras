# ============================================================
#  maestro_menu.gd  (CanvasLayer creada por codigo desde el jugador)
#  Menu del MAESTRO DE HABILIDADES: aqui se APRENDEN las tecnicas de cada arma. Solo eso.
#
#  Arriba, la fila de armas con su icono -- el mismo con el que se filtran en el inventario -- y
#  marcada la que el personaje lleva puesta. Debajo, la gente. Al centro, las tecnicas de esa arma
#  con lo que cuesta cada una, y a la derecha la ficha de la elegida con su boton.
#
#  APRENDER ES POR PERSONA (cada compañero paga las suyas), asi que lo primero de todo es a quien
#  estas mirando: los retratos mandan sobre el resto de la pantalla.
#
#  COLOCARLAS EN LOS CUATRO HUECOS NO SE HACE AQUI, se hace en la ficha del personaje, que es donde
#  se arrastran. Aqui hubo una pestaña "Equipar" que hacia lo mismo con botones, y tener el mismo
#  trabajo en dos sitios con dos gestos distintos solo servia para que uno de los dos se quedara
#  atras. Lo que si hace aprender es PONERLA SOLA si le cabe (ver Game.saber.aprender_habilidad), para
#  que pagar por una tecnica se note en el sitio sin tener que ir a buscarla.
# ============================================================

extends CanvasLayer
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

const AMBAR := Color(0.95, 0.72, 0.36)

# Las mismas medidas que el inventario y la ficha de personaje: estan calibradas a las unidades
# logicas de 1280x720 (ver project.godot) y las tres pantallas tienen que verse hermanas.
const ANCHO_FICHA := 360.0
const ANCHO_LISTA_MIN := 420.0

var _root: Control = null
var _header: VBoxContainer = null
var _lista: VBoxContainer = null       # la columna del centro: las tecnicas del arma
var _content: VBoxContainer = null     # la ficha de la derecha
var _barra_armas: HBoxContainer = null # la fila de iconos de arma
var _fila_retratos: HBoxContainer = null
var _titulo_seccion: Label = null      # el nombre del arma que estas mirando
var _aviso_lbl: Label = null
var _dinero_lbl: Label = null
var _aviso: String = ""
var _aviso_ok: bool = true

# LAS TRES SECCIONES. Van en la barra de arriba con icono, como las del inventario.
#   TECNICAS    - lo de siempre: las habilidades del arma que elijas
#   MEDITACION  - el gacha: pagas y el azar decide (la magia se gana, no se compra)
#   BIBLIOTECA  - lo que has leido: grimorios, tomos de sabiduria y curiosidades
# El manifiesto de libros, por PRELOAD y no por su class_name: un class_name recien generado no
# esta en la cache de clases de Godot hasta que se abre el editor, y las herramientas se lanzan por
# linea de comandos. Es la misma razon por la que partida_de_prueba.gd se carga asi.
const Libros = preload("res://scripts/core/libros.gd")

const TABS := ["Técnicas", "Meditación", "Biblioteca", "Árbol de habilidades", "Árbol de hechizos"]
const TAB_ICONOS := ["habilidades", "vela", "libro", "arbol", "arbol"]
const TAB_TECNICAS := 0
const TAB_MEDITACION := 1
const TAB_BIBLIOTECA := 2
# LOS ARBOLES (22/11, memoria rangos-magias-y-habilidades) y LOS DOS EDIFICIOS que comparten este menu: el MAESTRO de
# armas (aprender habilidades y su arbol, con el del basico) y la TORRE DEL MAGO (el gacha, la biblioteca y el arbol
# de las magias). Cada uno enseña solo sus pestañas (ver abrir).
const TAB_ARBOL := 3
const TAB_ARBOL_MAGIA := 4
const MODOS := {
	"maestro": {"titulo": "Maestro", "tabs": [TAB_TECNICAS, TAB_ARBOL]},
	"mago": {"titulo": "Torre del mago", "tabs": [TAB_MEDITACION, TAB_BIBLIOTECA, TAB_ARBOL_MAGIA]},
}
var _modo: String = "maestro"
var _chico: Label = null   # el "Maestro" / "Torre del mago" pequeño encima del titulo
const ArbolUI = preload("res://scripts/ui/arbol_mejoras_ui.gd")
var _arbol_ui = null

var _tab: int = TAB_TECNICAS
var _tab_buttons: Array = []

# LAS DOS COLUMNAS del esqueleto (lista + ficha). La Meditación NO las usa: es un CARTEL a pantalla
# completa, como cualquier banner de gacha, asi que ahi se esconden enteras y manda _capa_med.
var _split: BoxContainer = null
# La capa de la Meditación: el cartel, los retratos y los botones de tirar. Se monta una vez y se
# enseña o se esconde; volver a montarla en cada _rebuild se llevaria por delante la animacion del
# revelado a media reproduccion.
var _capa_med: Control = null
const GachaBanner = preload("res://scripts/ui/gacha_banner.gd")
var _banner: Control = null

var _pj_sel: int = 0     # a quien estamos mirando, dentro de _gente()
var _arma_idx: int = 0   # que arma del catalogo
var _sel: int = 0        # que tecnica de esa arma


# LA TERCERA PUERTA DE SALIDA: cerrar el menu entero con la tirada a medias. Las otras dos son
# "Continuar" y cambiar de pestaña. Si esta falta, cierras el maestro mientras suena el gacha y esa
# musica se queda puesta por el pueblo para siempre -- la pila nunca se deshace.
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/maestro/. LO NUEVO VA EN SU TEMA, no aqui.
const _TBannersMed = preload("res://scripts/ui/maestro/banners_med.gd")
var banners_med: _TBannersMed = _TBannersMed.new(self)   # la meditacion
const _TMeditar = preload("res://scripts/ui/maestro/meditar.gd")
var meditar: _TMeditar = _TMeditar.new(self)   # meditar
const _TCartasRes = preload("res://scripts/ui/maestro/cartas_res.gd")
var cartas_res: _TCartasRes = _TCartasRes.new(self)   # las cartas del resultado
const _TResumenRes = preload("res://scripts/ui/maestro/resumen_res.gd")
var resumen_res: _TResumenRes = _TResumenRes.new(self)   # el resumen del resultado
const _TDetallesMed = preload("res://scripts/ui/maestro/detalles_med.gd")
var detalles_med: _TDetallesMed = _TDetallesMed.new(self)   # probabilidades y detalles
const _TBibliotecaMed = preload("res://scripts/ui/maestro/biblioteca_med.gd")
var biblioteca_med: _TBibliotecaMed = _TBibliotecaMed.new(self)   # biblioteca y tecnicas
# <<< FIN DE LOS TEMAS >>>


func _exit_tree() -> void:
	meditar._musica_gacha_fuera()


func _ready() -> void:
	layer = 91
	process_mode = Node.PROCESS_MODE_ALWAYS   # el arbol se para: hay que seguir respondiendo
	add_to_group("maestro_menu")

	# EL CUPO del banner de novato lo concede el host y la respuesta llega por señal, tambien en
	# solitario (ahi en el mismo frame). Se conecta aqui y no al abrir la pestaña: si se conectara y
	# desconectara con la pantalla, una respuesta que llegara con el menu ya cerrado se perderia y la
	# tirada quedaria cobrada del cupo sin darse.
	# LA INTERFAZ SE MONTA AL ABRIRLO (_construir): el jugador crea el maestro en CADA escena y montarlo eran ~1,7 ms
	# de cada cambio de escena (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true

	# con_lateral = FALSE: las armas van en una FILA ARRIBA, no en una columna. Es la misma forma
	# que el inventario, y por el mismo motivo: con trece armas la columna seria una lista larga y
	# en fila son trece iconos que se abarcan de un vistazo.
	var m: Dictionary = MenuScaffold.construir(self, "MAESTRO", "", _cerrar, true, false)
	_root = m["root"]
	_header = m["header"]
	_lista = m["lista"]
	_content = m["content"]
	_aviso_lbl = m["aviso"]
	_dinero_lbl = m["dinero"]

	# EL REPARTO SE INVIERTE, igual que en el inventario: manda la lista del centro (es donde
	# eliges) y la ficha se queda con un ancho fijo, el justo para leerla sin barrer la vista.
	var scroll: ScrollContainer = m["lista_scroll"]
	scroll.custom_minimum_size = Vector2(ANCHO_LISTA_MIN, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_FILL
	_content.custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	(_content.get_parent() as ScrollContainer).size_flags_horizontal = Control.SIZE_FILL
	(_content.get_parent() as ScrollContainer).custom_minimum_size = Vector2(ANCHO_FICHA, 0)
	# Las tecnicas van en dos columnas si hay ancho para ellas, asi que hay que repintarlas cuando la
	# ventana cambia de tamaño (ver _columnas).
	scroll.resized.connect(biblioteca_med._on_lista_redimensionada)

	# LA FILA DE ARMAS, en la COLUMNA DEL CENTRO y encima de las tecnicas, que es lo que manda: es
	# el mismo sitio que las subpestañas de la ficha de personaje y del inventario. Estuvo arriba
	# del todo, por encima de la gente, y era justo al reves que los otros dos menus.
	#
	# Va FUERA del scroll (hermana suya, no hija) para que no se vaya con la lista al desplazarse:
	# la fila que elige el arma no puede desaparecer al bajar.
	var split: BoxContainer = scroll.get_parent()
	_split = split
	split.remove_child(scroll)
	var col_centro := VBoxContainer.new()
	col_centro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_centro.add_theme_constant_override("separation", 4)
	split.add_child(col_centro)
	split.move_child(col_centro, 0)

	# LA GENTE, ARRIBA DEL TODO PERO DENTRO DE LA COLUMNA, no en el header. El header del esqueleto
	# cruza la pantalla ENTERA, asi que con los retratos ahi la ficha de la derecha empezaba por
	# debajo de ellos y perdia 90 px de alto -- y esa ficha es larga (el resumen de una tecnica son
	# quince lineas), asi que lo que se perdia arriba se pagaba en scroll abajo.
	#
	# Metidos en la columna, la ficha sube hasta el borde y los retratos siguen donde tienen que
	# estar: lo primero de la pantalla, porque aprender es por persona.
	_fila_retratos = MenuScaffold._TRetratosMenu.fila_retratos(col_centro)

	_barra_armas = HBoxContainer.new()
	_barra_armas.alignment = BoxContainer.ALIGNMENT_CENTER
	_barra_armas.add_theme_constant_override("separation", 6)   # con 10, las dieciseis armas no cabian a 1280 y echaban la ficha fuera
	col_centro.add_child(_barra_armas)
	col_centro.add_child(scroll)

	# LA FILA DE SECCIONES, con icono, igual que la del inventario (misma MenuScaffold._TPiezasMenu.pestana_icono).
	# Estuvo escondida mientras este menu solo eran armas, y eso dejaba en la barra de arriba una
	# franja negra del ancho de la pantalla sin nada dentro. Ahora es donde viven las tres secciones.
	var barra_tabs: HBoxContainer = m["side"]
	barra_tabs.add_theme_constant_override("separation", 14)
	for i in TABS.size():
		var bt: Button = MenuScaffold._TPiezasMenu.pestana_icono(TAB_ICONOS[i], TABS[i])
		bt.pressed.connect(_on_tab.bind(i))
		barra_tabs.add_child(bt)
		_tab_buttons.append(bt)
	var barra: BoxContainer = barra_tabs.get_parent()

	# PESTAÑAS CENTRADAS EN LA PANTALLA, igual que en el inventario y por el mismo motivo (ver el
	# comentario largo de inventory_menu): dentro de la barra "centrar" es centrar entre el titulo y
	# el dinero, que no miden lo mismo, asi que la fila queda corrida — y ademas baila cuando alguno
	# de los dos cambia de ancho. Se sacan de la barra y se cuelgan de la raiz en un CenterContainer
	# a todo lo ancho, que es el unico centro que no depende de los vecinos.
	barra.remove_child(barra_tabs)
	var centrador := CenterContainer.new()
	centrador.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	centrador.offset_top = 16.0
	centrador.offset_bottom = 16.0 + MenuScaffold.LADO_ICONO
	# Que no robe los clics de lo que hay debajo: los botones de dentro los siguen recibiendo,
	# porque un hijo con MOUSE_FILTER_STOP manda sobre el IGNORE del padre.
	centrador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centrador)
	centrador.add_child(barra_tabs)

	# EL TITULO EN DOS LINEAS: "Maestro" pequeño y gris encima del arma, en grande. La etiqueta que
	# trae el esqueleto se ESCONDE en vez de borrarse: un Control oculto no ocupa sitio.
	(barra.get_child(0) as Control).visible = false
	var titulo := VBoxContainer.new()
	titulo.add_theme_constant_override("separation", 0)
	var chico := Label.new()
	chico.text = "Maestro"
	_chico = chico
	chico.add_theme_font_size_override("font_size", 11)
	chico.add_theme_color_override("font_color", MenuScaffold.GRIS)
	titulo.add_child(chico)
	_titulo_seccion = Label.new()
	_titulo_seccion.add_theme_font_size_override("font_size", 20)
	_titulo_seccion.add_theme_color_override("font_color", AMBAR)
	titulo.add_child(_titulo_seccion)
	barra.add_child(titulo)
	barra.move_child(titulo, 1)

	# LAS MONEDAS, A LA BARRA. El esqueleto las cuelga ancladas bajo la esquina de la ✕, que es su
	# sitio cuando la ✕ flota; con barra superior la ✕ vive dentro de la barra y las monedas se
	# quedaban solas en mitad de la cabecera y en cuerpo 22.
	_dinero_lbl.get_parent().remove_child(_dinero_lbl)
	_dinero_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_dinero_lbl.custom_minimum_size = Vector2.ZERO
	_dinero_lbl.add_theme_font_size_override("font_size", 15)
	barra.add_child(_dinero_lbl)
	barra.move_child(_dinero_lbl, barra.get_child_count() - 2)


func abrir(modo: String = "maestro") -> void:
	if Game._active_layer != null or Game.partidas.debug_panel_open:
		return
	_aviso = ""
	_pj_sel = 0
	_sel = 0
	_abrir_por_su_arma()   # se abre por el arma que lleva en la mano, no por la primera del catalogo
	_construir()
	# EL EDIFICIO: sus pestañas, su titulo y la primera de las suyas.
	_modo = modo if MODOS.has(modo) else "maestro"
	var suyas: Array = MODOS[_modo]["tabs"]
	if not suyas.has(_tab):
		_tab = int(suyas[0])
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).visible = suyas.has(i)
	if _chico != null:
		_chico.text = String(MODOS[_modo]["titulo"])
	if _arbol_ui == null:
		_arbol_ui = ArbolUI.new(self)
	_root.visible = true
	Game.menus_juego.abrir_menu(self)   # para el mundo entero mientras el menu esta abierto
	_rebuild()


func _cerrar() -> void:
	if _root == null:
		return   # sin montar: nunca se abrio
	_root.visible = false
	Game.menus_juego.cerrar_menu(self)


func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			# DE FUERA HACIA DENTRO. Esc cierra lo de encima, no la pantalla entera: abrir los
			# detalles del gacha y que Esc te echase del maestro es perder el sitio por consultar una
			# tabla. Los resultados van los primeros porque se dibujan por encima del modal.
			#
			# Y EL RITUAL, ANTES QUE ELLOS: mientras corre la animacion no hay resultados montados
			# todavia, asi que Esc habria cerrado el menu entero -- y con el la unica pantalla desde
			# la que se puede ver lo que acabas de pagar. Esc aqui SE LA SALTA (llama a su fin, que
			# monta el revelado), no la cancela: la tirada ya esta hecha y guardada.
			if _ritual != null and is_instance_valid(_ritual):
				_ritual.saltar()
			elif _resultados != null and is_instance_valid(_resultados):
				cartas_res._cerrar_resultados()
			elif detalles_med._modal_abierto():
				detalles_med._cerrar_detalles()
			else:
				_cerrar()
			get_viewport().set_input_as_handled()


# ============================================================
#  QUIEN, QUE ARMA Y QUE TECNICA
# ============================================================

# Todo el que puede aprender algo, en el MISMO orden que la ficha de personaje: primero los que
# bajan hoy y detras los del hogar. El orden importa porque la raya de la fila de retratos se pone
# en Game.party.size(): con otra lista, la raya cae en medio de quien no toca.
func _gente() -> Array:
	var out: Array = []
	for p in Game.party:
		out.append(p)
	for p in Game.grupo.en_el_banquillo():
		out.append(p)
	if out.is_empty():
		out.append(Game.grupo.lider())
	return out


func _pj() -> PersonajeData:
	var todos: Array = _gente()
	_pj_sel = clampi(_pj_sel, 0, todos.size() - 1)
	return todos[_pj_sel]


# Quien esta de encargo no esta en casa: ni aprende tecnicas ni medita hasta que lo recojas. Se le
# puede elegir en la fila (para mirar), pero la accion se corta aqui con su aviso.
func _de_encargo_avisa(pj: PersonajeData) -> bool:
	if not Game.encargos_grupo.esta_de_encargo(pj):
		return false
	_aviso = "%s está de encargo: volverá cuando recojas el encargo." % pj.nombre
	_aviso_ok = false
	_rebuild()
	return true


# Las plantillas base de todo lo que aporta habilidades: las armas y las secundarias (escudos y
# varita tambien traen las suyas, y compiten por los mismos cuatro huecos).
#
# Se calculan UNA vez por menu: el catalogo es fijo y cada repintado la pedia varias veces (_arma, _tecnicas, la fila
# de armas), con un load() por plantilla cada vez.
var _plantillas_cache: Array = []

# Lo mismo para los libros (grimorios, tochos, la biblioteca): un load() por libro en cada repintado se notaba.
var _cargados: Dictionary = {}   # ruta -> Resource

func _cargar(ruta: String) -> Resource:
	if not _cargados.has(ruta):
		_cargados[ruta] = load(ruta)
	return _cargados[ruta]

func _plantillas() -> Array:
	if not _plantillas_cache.is_empty():
		return _plantillas_cache
	var out: Array = []
	for ruta in CatalogoEquipo.ARMAS + CatalogoEquipo.SECUNDARIAS:
		var it: Resource = load(ruta)
		if it != null and not it.habilidades.is_empty():
			out.append(it)
	_plantillas_cache = out
	return out


func _arma() -> Resource:
	var todas: Array = _plantillas()
	_arma_idx = clampi(_arma_idx, 0, todas.size() - 1)
	return todas[_arma_idx]


# Las tecnicas del arma abierta, sin los huecos vacios de su lista.
func _tecnicas() -> Array:
	var out: Array = []
	for ab in _arma().habilidades:
		if ab != null:
			out.append(ab)
	return out


func _pick_persona(i: int) -> void:
	if i == _pj_sel:
		return
	_pj_sel = i
	_sel = 0
	_aviso = ""
	# El historial es DEL PERSONAJE ELEGIDO, asi que al cambiar de cara hay que volver a la primera
	# pagina: con el otro en la 4, uno con tres tiradas se quedaba en blanco.
	_hist_pagina = 0
	_abrir_por_su_arma()
	_rebuild()


# ABRE POR EL ARMA QUE LLEVA EN LA MANO PRINCIPAL. Es lo que uno viene a mirar: las tecnicas que
# ese personaje puede usar HOY. Si va a puños (o su arma no da tecnicas) se queda donde estaba, que
# es mejor que saltar a una cualquiera.
func _abrir_por_su_arma() -> void:
	var pj: PersonajeData = _pj()
	var ruta: String = Game.plantillas_item.ruta_base_de(pj.equipped_main) if pj.equipped_main != null else ""
	if ruta == "":
		return
	var todas: Array = _plantillas()
	for i in todas.size():
		if String(todas[i].resource_path) == ruta:
			_arma_idx = i
			return


func _pick_arma(i: int) -> void:
	if i == _arma_idx:
		return
	_arma_idx = i
	_sel = 0   # el indice viejo apunta a otra lista: sin esto la ficha enseñaba otra tecnica
	if _arbol_ui != null:
		_arbol_ui.fila_sel = ""
		_arbol_ui.nodo_sel = &""
	_aviso = ""
	_rebuild()


func _pick(i: int) -> void:
	_sel = i
	# EL ATAJO DEL CLIC en Tecnicas: la lista ya esta pintada, asi que se marca la fila y se repinta solo la ficha.
	# Rehacerlo todo (retratos, fila de armas, lista) costaba ~20 ms por clic.
	if _tab == TAB_TECNICAS and not _reconstruyendo and _marcar_tecnica(i):
		_reconstruyendo = true
		MenuScaffold.vaciar(_content)
		biblioteca_med._pintar_ficha(_pj())
		_reconstruyendo = false
		return
	_rebuild()


# Marca la fila i de la lista de tecnicas pintada. false si no hay lista o no cuadra (entonces, repintado entero).
func _marcar_tecnica(i: int) -> bool:
	var n: int = _tecnicas().size()
	if i < 0 or i >= n:
		return false
	for h in _lista.get_children():
		if h is GridContainer and not MenuScaffold.muriendo(h):
			if h.get_child_count() != n:
				return false
			for k in n:
				(h.get_child(k) as BaseButton).button_pressed = (k == i)
			return true
	return false


# ============================================================
#  PINTAR
# ============================================================

# Guardia de REENTRADA. Un _rebuild puede entrar mientras otro esta a medias (las señales de red, un
# _on_* que espera en un await), y entonces el de dentro pinta su panel y el de fuera apila el suyo
# debajo: el menu salia DUPLICADO. Es el mismo guardia que lleva el herrero desde que se cazo alli.
var _reconstruyendo := false

func _rebuild() -> void:
	if _reconstruyendo:
		return
	_construir()
	_reconstruyendo = true
	_rebuild_real()
	_reconstruyendo = false


func _rebuild_real() -> void:
	# EL HEADER Y LA BARRA NO SE VACIAN: ahi viven la banda de retratos y la fila de armas, que son
	# de la PANTALLA y no de lo que estes mirando. Vaciarlos se llevaba por delante sus scrolls y
	# habia que remontarlos en cada pasada.
	MenuScaffold.vaciar(_lista)
	MenuScaffold.vaciar(_content)
	# EL MODAL DE DETALLES NO ES HIJO DE _lista (cuelga de _root, para flotar sobre todo), asi que
	# vaciar las columnas no se lo lleva: fuera de Meditacion hay que cerrarlo a mano. Sin esto se
	# quedaba abierto por encima de la Biblioteca, enseñando las probabilidades de otra pantalla.
	if _tab != TAB_MEDITACION:
		detalles_med._cerrar_detalles()
		# Y LOS RESULTADOS DE LA TIRADA, que si no se quedaban flotando sobre la Biblioteca: tiras,
		# cambias de pestaña sin pulsar "Continuar" y las cartas seguian ahi encima. La animacion
		# previa entra por lo mismo, y ademas se lleva por delante su _process.
		cartas_res._tirar_resultados()
		meditar._tirar_ritual()
		# Y LA MUSICA: salir por la pestaña es una de las tres puertas, y la unica que no pasa por
		# "Continuar". Sin esto te llevas la del gacha a la Biblioteca y ya no vuelve la del pueblo.
		meditar._musica_gacha_fuera()
		# Y SE DESHACE EL CARTEL: la Meditación esconde las dos columnas del esqueleto para ocupar la
		# pantalla entera, asi que al salir hay que devolverlas. Sin esto, la Biblioteca aparecia en
		# blanco -- sus columnas seguian ocultas -- con el cartel del gacha por encima.
		if _capa_med != null and is_instance_valid(_capa_med):
			_capa_med.visible = false
		if _split != null:
			_split.visible = true
	MenuScaffold.decir(_aviso_lbl, _aviso, _aviso_ok)
	_dinero_lbl.text = "%d monedas" % Game.money

	var pj: PersonajeData = _pj()
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).button_pressed = (i == _tab)
	# LOS RETRATOS, en TECNICAS y en MEDITACION pero NO en la biblioteca.
	#
	# En Meditación no son decoracion: el sesgo del gacha va POR PERSONAJE (ver Game.gacha.pesos_grimorio),
	# asi que quien este elegido cambia lo que te va a tocar, y mandarte a otra pantalla a elegirlo
	# seria esconder la mitad del mecanismo.
	#
	# En BIBLIOTECA sobran, y ademas MIENTEN: la biblioteca es de la PARTIDA y la comparte todo el
	# grupo (Game.biblioteca vive en SaveData, no en la ficha de nadie). Una fila de caras encima de
	# la coleccion da a entender que cada uno tiene la suya.
	# SE ESCONDE EL ENVOLTORIO, no la fila. MenuScaffold._TRetratosMenu.fila_retratos monta
	# MarginContainer > ScrollContainer > HBox, y el scroll lleva una ALTURA MINIMA fija: ocultando
	# solo el HBox, el hueco de 90 px se queda ahi vacio — que es exactamente la franja negra que
	# habia que quitar de esta pantalla, movida de sitio.
	var caja_retratos: Control = _fila_retratos.get_parent().get_parent() as Control
	# SOLO EN TECNICAS. En la Biblioteca sobran y ademas MIENTEN (ver abajo), y en la Meditación hay
	# otra fila propia dentro del cartel: pintar tambien esta seria montar cuatro muñecos escondidos
	# detras del split en cada repintado.
	var con_retratos: bool = (_tab == TAB_TECNICAS or _tab == TAB_ARBOL or _tab == TAB_ARBOL_MAGIA)
	if caja_retratos != null:
		caja_retratos.visible = con_retratos
	if con_retratos:
		# SIEMPRE, aunque sea uno solo (22/11, el jefe): las tecnicas, el arbol y el dominio son DE CADA PERSONAJE y su cara
		# dice de quien es lo que estas mirando.
		MenuScaffold._TRetratosMenu.retratos(_fila_retratos, _gente(), _pj_sel, Game.party.size(), _pick_persona, [], "", "", true)

	# LA FILA DE ARMAS solo tiene sentido en Técnicas: en las otras dos no se elige arma. Se esconde
	# en vez de vaciarse porque un Control oculto no ocupa sitio y no hay que remontarla al volver.
	_barra_armas.visible = (_tab == TAB_TECNICAS or _tab == TAB_ARBOL)

	match _tab:
		TAB_TECNICAS:
			var arma: Resource = _arma()
			_titulo_seccion.text = String(arma.nombre).to_upper()
			_pintar_armas(pj)
			biblioteca_med._pintar_tecnicas(pj, arma)
			biblioteca_med._pintar_ficha(pj)
		TAB_MEDITACION:
			_titulo_seccion.text = "MEDITACIÓN"
			_pintar_meditacion(pj)
		TAB_BIBLIOTECA:
			_titulo_seccion.text = "BIBLIOTECA"
			biblioteca_med._pintar_biblioteca(pj)
		TAB_ARBOL:
			# Las habilidades del arma que estas mirando (la fila de armas, como en Tecnicas). Las que aun no sabe salen
			# igual, para ver su arbol, pero sin poder coger nada.
			var arma_a: Resource = _arma()
			_titulo_seccion.text = "ÁRBOL · " + String(arma_a.nombre).to_upper()
			_pintar_armas(pj)
			_arbol_ui.pintar(_lista, _content, pj, _tecnicas(), func(ab): return Game.saber.habilidad_desbloqueada(ab, pj),
				"Esta arma todavía no tiene habilidades que mejorar.", arma_a)
		TAB_ARBOL_MAGIA:
			_titulo_seccion.text = "ÁRBOL DE HECHIZOS"
			# Solo las que SABE (aprendidas); sin ninguna, el aviso.
			_arbol_ui.pintar(_lista, _content, pj, Game.saber.hechizos_sabidos(pj), func(_s): return true,
				"Todavía no conoces ningún hechizo. Medita en la torre para despertar tu primer grimorio.")


func _on_tab(i: int) -> void:
	_tab = i
	_sel = 0
	if _arbol_ui != null:
		_arbol_ui.fila_sel = ""
		_arbol_ui.nodo_sel = &""
	_aviso = ""
	_rebuild()


# LA FILA DE ARMAS. El icono de cada una es el mismo con el que se filtran en el inventario (ver
# MenuScaffold._TFilasArmas.icono_de_arma), y la que el personaje LLEVA PUESTA va marcada: es la que decide que
# tecnicas puede usar hoy, asi que tiene que verse sin leer nada.
func _pintar_armas(pj: PersonajeData) -> void:
	var todas: Array = _plantillas()
	var nombres: Array = []
	var iconos: Array = []
	var marcadas: Array = []
	# LO QUE LLEVA PUESTO se compara por la RUTA DE LA PLANTILLA y no con ==: la pieza equipada es
	# una copia (Game.objetos.crear_item la duplica) y una copia ha perdido su resource_path, asi que
	# comparar objetos no acierta nunca. ruta_base_de ademas repara las metas antiguas.
	var puestas: Array = []
	for it in [pj.equipped_main, pj.equipped_off]:
		var r: String = Game.plantillas_item.ruta_base_de(it) if it != null else ""
		if r != "":
			puestas.append(r)
	for i in todas.size():
		var it2: Resource = todas[i]
		var lleva: bool = puestas.has(String(it2.resource_path))
		nombres.append("%s%s" % [it2.nombre, "  ·  la lleva puesta" if lleva else ""])
		iconos.append(MenuScaffold._TFilasArmas.icono_de_arma(it2))
		if lleva:
			marcadas.append(i)
	MenuScaffold._TPiezasMenu.subpestanas(_barra_armas, nombres, iconos, _arma_idx, _pick_arma, marcadas)


# LAS TECNICAS del arma abierta, una por linea: el nombre a la izquierda y a la derecha lo que hace
# falta para tenerla. El color dice el estado de un vistazo (verde = ya es suya, gris = no le llega
# el dinero) y el orden es el de la plantilla, que es el orden en que estan pensadas.
# ============================================================
#  MEDITACION (el gacha)
#
#  Pagas y el azar decide: la magia se GANA, no se compra. Por eso los grimorios salieron de la
#  tienda -- poder comprar justo el hechizo que te falta vaciaba de sentido toda esta pantalla.
#
#  EL REPARTO DE LA PANTALLA. Aqui NO valen las dos columnas del esqueleto: esto es un CARTEL a
#  pantalla completa, con el molde del banner de ARMAS y no el de personaje. La diferencia importa y
#  fue la primera correccion que hubo que hacer: en el de personaje manda la ilustracion del muñeco,
#  y en el de armas manda EL OBJETO, que es lo que se viene a buscar.
#    - El CARTEL (ver gacha_banner.gd): el grimorio mas raro en grande a la derecha con su nombre y
#      sus estrellas, y un abanico de los de la banda del garantizado abajo a la izquierda.
#    - Los RETRATOS arriba: el sesgo del gacha va por personaje, asi que quien medita se elige aqui.
#    - Los dos botones de tirar ABAJO A LA DERECHA y "Ver detalles" ABAJO A LA IZQUIERDA, que es
#      donde estan en todos.
#    - TODO LO DEMAS -- probabilidades, lista de lo que puede caer, historial -- detras del boton de
#      detalles, en un modal de dos pestañas.
#
#  Y LA TABLA NO LLEVA NI UN NUMERO ESCRITO A MANO: sale de Game.gacha.probs_grimorio con el pool y el
#  personaje de verdad. Una pantalla de porcentajes copiada a mano es la que miente en cuanto
#  alguien toca un peso, y encima nadie se entera hasta que se juega.
# ============================================================

func _pintar_meditacion(pj: PersonajeData) -> void:
	# SI EL BANNER ABIERTO SE HA GASTADO, se sale de el: su pestaña ya no esta en la columna (ver
	# _banner_agotado) y quedarse dentro seria un cartel sin forma de volver a el ni de salir salvo
	# pulsando otra pestaña. Pasa exactamente una vez por mundo, justo al volver de la tirada 30.
	#
	# EL REVELADO NO SE TIRA AQUI, y esa es la diferencia con _pick_banner: las cartas que hay puestas
	# son las de ESA misma tanda, la que acaba de cerrar el cupo, y borrarlas dejaria la ultima tirada
	# del mundo sin enseñar.
	if banners_med._banner_agotado(_banner_idx):
		_banner_idx = Game.gacha.BANNER_ATAQUE
	# LAS DOS COLUMNAS DEL ESQUELETO, FUERA. El cartel ocupa la pantalla entera; con el split debajo
	# se veian los separadores y el hueco de la ficha por detras.
	if _split != null:
		_split.visible = false
	banners_med._montar_capa_med()
	_capa_med.visible = true
	_banner.refrescar(pj, biblioteca_med._pool_grimorios(), detalles_med._banner_nombre(), Game.gacha.banner(_banner_idx))
	banners_med._refrescar_botones_med()

	# Si los detalles estan abiertos, se vuelven a montar: sus probabilidades son LAS DEL PERSONAJE
	# ELEGIDO, asi que cambiar de retrato con el modal delante tiene que cambiar la tabla. Sin esto
	# seguia enseñando las del anterior, que es la clase de mentira que nadie comprueba.
	if detalles_med._modal_abierto():
		detalles_med._montar_modal()
# QUE BANNER ESTA ABIERTO. Es de la PANTALLA y no de la partida: al cerrar el menu se olvida y la
# proxima vez se entra por el de ataque, que es el de siempre. Guardarlo en el save seria una linea
# mas en el guardado a cambio de nada -- nadie echa de menos "el banner en el que estaba".
var _banner_idx: int = Game.gacha.BANNER_ATAQUE


# ------------------------------------------------------------
#  LA ANIMACION PREVIA
#
#  Va ENTRE la tirada y el revelado, no antes de tirar: los dados ya estan echados y guardados (ver
#  arriba), asi que lo que se anima es enseñar un resultado que ya existe. Hacerlo al reves -- animar
#  y tirar despues -- seria la puerta para que alguien "arreglara" el orden y dejara la tirada sin
#  guardar durante seis segundos, que es justo lo que el guardado inmediato viene a impedir.
# ------------------------------------------------------------

const GachaRitual = preload("res://scripts/ui/gacha_ritual.gd")
var _ritual: Control = null


# ------------------------------------------------------------
#  LO QUE HA SALIDO: la pantalla de resultados.
#
#  Va DELANTE de todo y a pantalla completa, como en cualquier gacha, y no en una columna al lado
#  del cartel: la tirada es el momento de la pantalla, y enseñarla en una lista lateral mientras el
#  cartel sigue mandando es justo lo que hacia que esto no pareciera un gacha.
#
#  Las diez cartas van en REJILLA de cinco por dos, con la misma carta que el cartel (el mismo
#  dibujo, en pequeño) para que se lean como el mismo objeto.
# ------------------------------------------------------------

var _resultados: Control = null

# La pagina que se esta mirando. Se pone a cero al abrir el modal y al cambiar de personaje: si no,
# abrir el historial de alguien con tres tiradas te dejaba en la pagina 4, o sea en blanco.
var _hist_pagina: int = 0
