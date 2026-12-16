# ============================================================
#  multi_menu.gd
#  EL APARTADO DE MULTIJUGADOR del menu principal: la lista de MUNDOS COMPARTIDOS.
#
#  Un mundo no es una ranura: es una partida que lleva DENTRO a todos los que juegan en ella, cada
#  personaje a nombre de su jugador (ver jugador_data.gd), y que puede abrir cualquiera de ellos --
#  pero uno a la vez, porque abrirlo coge el CERROJO (ver cloud.gd). Las 3 ranuras del menu de
#  inicio siguen siendo de un jugador y no se tocan.
#
#  Dos listas:
#    MIS MUNDOS          los que yo he creado.
#    DE OTRAS PERSONAS   los de mis compañeros.
#  Y en las dos UN SOLO BOTON, "Entrar": si alguien tiene el mundo abierto me uno a el, y si no lo
#  abro yo (me llevo el cerrojo y soy el anfitrion). Con la nube de verdad (Fase 2) el save esta alli,
#  asi que un mundo de otra persona tambien se puede abrir si esta cerrado.
#
#  REGLA DE ESTE FICHERO: aqui NO hay logica de negocio. Todo lo que decide algo vive en el
#  autoload Mundos (que se puede probar en headless sin abrir una ventana); esto solo pinta y llama.
#  Interfaz placeholder por codigo, como el resto; el arte va al final.
# ============================================================

extends Control

const MENU_PRINCIPAL := "res://scenes/ui/main_menu.tscn"
const PUEBLO := "res://scenes/levels/town.tscn"

const AMBAR := Color(0.95, 0.72, 0.36)
const AZUL := Color(0.55, 0.75, 0.98)
const ROJO := Color(0.9, 0.5, 0.5)
const VERDE := Color(0.6, 0.9, 0.6)

const MIOS := 0
const AJENOS := 1
const YO := 2

# La tarjeta de un mundo. Alta y en dos lineas como las ranuras del menu de inicio: esto es un
# selector de partidas y con 34 px de alto no se acierta con el pulgar.
const ANCHO_MUNDO := 300.0
const ALTO_MUNDO := 62.0

# Como se llama un mundo al que no le pones nombre.
const MUNDO_POR_DEFECTO := "Mundo nuevo"

var _capa: CanvasLayer = null
# Capa para lo que se abre ENCIMA (el creador de personaje, los dialogos). Tiene que ser otra
# CanvasLayer con layer mas alto: el esqueleto del menu vive dentro de una CanvasLayer, y una
# CanvasLayer se dibuja SIEMPRE por encima de los hijos normales del Control. Colgar el creador de
# `self` lo deja detras del fondo opaco del menu: existe, recibe todo, y no se ve nada.
var _encima: CanvasLayer = null
var _piezas: Dictionary = {}
var _pestana: int = MIOS
var _sel: String = ""          # clave del mundo seleccionado
var _trabajando := false       # una operacion de red/disco en marcha: no dejar pulsar dos veces


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa = CanvasLayer.new()
	add_child(_capa)
	_encima = CanvasLayer.new()
	_encima.layer = _capa.layer + 1
	add_child(_encima)
	# Sin lateral: aqui se elige PARTIDA, no se hojea un catalogo, asi que la columna izquierda se
	# quedaba vacia comiendose 230 px. El titulo y el ✕ se van a una barra arriba (ver
	# MenuScaffold.construir) y las pestañas siguen en la cabecera, donde ya estaban.
	_piezas = MenuScaffold.construir(_capa, "MULTIJUGADOR", "Mundos compartidos", _volver,
		false, false)
	# LA PANTALLA A MEDIAS. El scaffold le da a la lista un ancho FIJO (ANCHO_LISTA, pensado para
	# una cuadricula de items de 150), y aqui dentro no hay items: hay TARJETAS DE MUNDO con el
	# nombre, el personaje, el piso y el dinero. En 330 px eso se cortaba a media palabra.
	# Las dos columnas pasan a repartirse el sitio al 50%, que es justo lo que pedia esta pantalla:
	# la mitad para elegir mundo y la mitad para su ficha.
	var lista_scroll: ScrollContainer = _piezas["lista_scroll"]
	lista_scroll.custom_minimum_size = Vector2(0, 0)
	lista_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(_piezas["root"] as Control).visible = true
	Sonido.menus.pedir("abrir")
	Mundos.aviso.connect(func(t: String): MenuScaffold.decir(_piezas["aviso"], t, true))
	Nube.cerrojo_perdido.connect(func(m: String): MenuScaffold.decir(_piezas["aviso"], m, false))
	# Unirse a un mundo pasa por aqui: la red avisa y la pantalla responde. Abrir el creador de
	# personaje NO es cosa de la capa de red, y menos dentro de un RPC.
	Net.estado_cambiado.connect(_al_estado_red)
	Net.partida.pedir_personaje.connect(func(n: String):
		Cargando.ocultar()   # toca crear el personaje: eso es contigo
		_crear_mi_personaje_en_mundo_ajeno(n))
	Net.partida.entrada_lista.connect(_entrar_al_mundo_ajeno)
	# Los mundos apuntados solo para entrar invitado se van al volver aqui (ver Mundos.apuntar_invitacion).
	Mundos.quitar_temporales()
	_pintar()
	# Con una INVITACION de Steam delante se atiende ella; lo de tu cuenta de Steam se mira la proxima vez
	# (son dos preguntas y la del vinculo taparia a la otra).
	if not Mundos.union_ip.is_empty():
		_unirse_por_ip()
	elif not Mundos.invitacion.is_empty():
		atender_invitacion()
	else:
		_mirar_steam()


# ============================================================
#  TU CUENTA DE STEAM Y TU IDENTIDAD (ver Identidad, "EL VINCULO CON STEAM")
#  Se mira UNA vez por arranque, al entrar aqui, que es donde la identidad importa. Lo que haya que
#  decidir se pregunta; lo que no, se cuenta en el aviso.
# ------------------------------------------------------------
static var _steam_mirado := false

func _mirar_steam() -> void:
	if _steam_mirado or Net.activo or Mundos.abierto != "":
		return
	_steam_mirado = true
	var r: Dictionary = await Identidad.comprobar_steam(not Mundos.catalogo().is_empty())
	if not is_inside_tree():
		return
	var caso: String = String(r.get("caso", ""))
	print("[multi] Steam e identidad: %s %s" % [caso, String(r.get("mensaje", ""))])
	var cuenta: String = "«%s»" % Identidad.steam_nombre
	match caso:
		"adoptado":
			_decir("Tu cuenta de Steam (%s) te ha reconocido: eres tú, con tus personajes. La identidad que tenía "
				% cuenta + "este PC queda guardada en «CUENTA Y CONEXIÓN» por si quieres volver a ella.")
		"sin_vinculo":
			_elegir("TU CUENTA DE STEAM", "Tu cuenta de Steam (%s) todavía no está vinculada a ningún jugador.\n\n" % cuenta
				+ "Si la vinculas a la identidad de este PC (con sus personajes), te reconocerá cualquier PC "
				+ "en el que abras Steam.\n\nSi no es el PC en el que juegas normalmente, mejor "
				+ "hazlo desde ese. Puedes cambiarlo después en «CUENTA Y CONEXIÓN».", [
					["Sí, vincular mi cuenta de Steam a este PC", _vincular_este_pc],
					["Todavía no: este no es mi PC principal", func():
						Identidad.steam_ahora_no()
						_pintar()],
				])
		"distinto":
			_elegir("TU CUENTA DE STEAM", ("Tu cuenta de Steam (%s) es el jugador %s.\nEste PC era el jugador %s.\n\n"
				% [cuenta, Identidad.vinculo, Identidad.id])
				+ "Cada uno tiene sus propios personajes en los mundos. ¿Con cuál quieres jugar aquí? Puedes "
				+ "cambiarlo después en «CUENTA Y CONEXIÓN».", [
					["Usar el de mi cuenta de Steam", func():
						Identidad.usar_la_de_steam()
						_decir("Ahora eres el jugador de tu cuenta de Steam.")
						_pintar()],
					["Seguir con el de este PC, solo aquí", func():
						Identidad.steam_ahora_no()
						_pintar()],
					["Seguir con el de este PC y vincularlo a mi cuenta de Steam", _vincular_este_pc],
				])
	_pintar()


func _vincular_este_pc() -> void:
	var r: Dictionary = await Identidad.vincular_este_pc()
	if r.get("ok", false):
		_decir("Tu cuenta de Steam «%s» ya es este jugador en cualquier PC." % Identidad.steam_nombre)
	else:
		_decir(String(r.get("mensaje", "No se ha podido vincular tu cuenta de Steam.")), false)
	_pintar()


func _volver() -> void:
	Sonido.menus.pedir("cerrar")
	get_tree().change_scene_to_file(MENU_PRINCIPAL)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		if Cargando.visible_ahora():
			get_viewport().set_input_as_handled()   # entrando en un mundo: no se vuelve a medias
			return
		# PRIMERO se consume y LUEGO se cambia de escena: el cambio saca este nodo del arbol en el acto,
		# y despues get_viewport() ya es null ("Cannot call method 'set_input_as_handled' on a null").
		get_viewport().set_input_as_handled()
		_volver()


# ============================================================
#  PINTAR
# ------------------------------------------------------------
func _pintar() -> void:
	var header: VBoxContainer = _piezas["header"]
	var lista: VBoxContainer = _piezas["lista"]
	MenuScaffold.vaciar(header)
	MenuScaffold.vaciar(lista)

	MenuScaffold._TPiezasMenu.pestanas(header, ["MIS MUNDOS", "DE OTRAS PERSONAS", "CUENTA Y CONEXIÓN"],
		_pestana, _on_pestana, 150)

	# Quien soy: hace falta que se vea, porque es la llave de tus personajes en todos los mundos.
	var quien := Label.new()
	quien.text = "Eres «%s»  ·  ID %s%s" % [Identidad.nombre, Identidad.id, _linea_steam()]
	quien.add_theme_font_size_override("font_size", 11)
	quien.add_theme_color_override("font_color", MenuScaffold.GRIS)
	header.add_child(quien)

	if _pestana == YO:
		_pintar_direcciones(lista)
		_pintar_yo()
		return

	var mundos: Array = Mundos.catalogo().filter(func(e):
		return bool(e.get("mio", false)) == (_pestana == MIOS))

	if mundos.is_empty():
		MenuScaffold._TPiezasMenu.nota(lista, "Todavía no hay nada aquí." if _pestana == MIOS \
			else "Aquí aparecerán los mundos de tus compañeros cuando los añadas.")
	for e in mundos:
		_fila_mundo(lista, e)

	var nuevo := Button.new()
	nuevo.custom_minimum_size = Vector2(0, 48)
	nuevo.text = "+ Crear un mundo nuevo" if _pestana == MIOS else "+ Añadir el mundo de otra persona"
	nuevo.pressed.connect(_crear_mundo if _pestana == MIOS else _anadir_ajeno)
	lista.add_child(nuevo)

	_pintar_detalle()


func _fila_mundo(lista: VBoxContainer, e: Dictionary) -> void:
	var clave: String = String(e["clave"])
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_child(caja)

	# El ICONO del mundo (el jugador elige una imagen suya, como con los personajes): es lo que hace
	# que dos mundos se distingan de un vistazo.
	var icono := TextureRect.new()
	icono.custom_minimum_size = Vector2(ALTO_MUNDO, ALTO_MUNDO)
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var tex: Texture2D = _textura(e.get("icono", PackedByteArray()))
	if tex != null:
		icono.texture = tex
	else:
		var col := ColorRect.new()
		col.custom_minimum_size = Vector2(ALTO_MUNDO, ALTO_MUNDO)
		col.color = e.get("color", AZUL)
		caja.add_child(col)
	if tex != null:
		caja.add_child(icono)

	# TARJETA ALTA de dos lineas, como las ranuras del menu de inicio: arriba el nombre del mundo,
	# debajo en gris de quien es la partida que hay dentro. El boton va sin texto y con las lineas
	# de hijos, que es la unica forma de tener dos tamaños de letra dentro de un Button.
	var b := Button.new()
	# El ancho es un MINIMO: la tarjeta se estira con su media pantalla, que es lo que hace que el
	# "· 22519 monedas" del final quepa en vez de cortarse.
	b.custom_minimum_size = Vector2(ANCHO_MUNDO, ALTO_MUNDO)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	MenuScaffold._TPiezasMenu.siempre_una(b)
	b.button_pressed = (clave == _sel)
	b.pressed.connect(func():
		_sel = clave
		_pintar())
	caja.add_child(b)

	var col2 := VBoxContainer.new()
	col2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col2.offset_left = 12
	col2.offset_right = -12
	col2.alignment = BoxContainer.ALIGNMENT_CENTER
	col2.add_theme_constant_override("separation", 1)
	col2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col2)

	var nombre := String(e.get("nombre", "?"))
	if int(e.get("estado", SaveIO.VACIA)) not in [SaveIO.VACIA, SaveIO.OK]:
		nombre += "  ⚠"
	if bool(e.get("pendiente", false)):
		nombre += "  ⬆"
	var l1 := Label.new()
	l1.text = nombre
	l1.add_theme_font_size_override("font_size", 16)
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col2.add_child(l1)

	var l2 := Label.new()
	l2.text = String(e.get("cab", "sin abrir todavía"))
	l2.add_theme_font_size_override("font_size", 11)
	l2.add_theme_color_override("font_color", MenuScaffold.GRIS)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col2.add_child(l2)


func _textura(bytes) -> Texture2D:
	if not (bytes is PackedByteArray) or (bytes as PackedByteArray).is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes as PackedByteArray) != OK:
		return null
	return ImageTexture.create_from_image(img)


# ============================================================
#  TÚ Y TU CONEXIÓN
#  Aqui vive lo que es de la PERSONA y no de ninguna partida: como te llamas para los demas, tu id
#  (la llave de tus personajes en todos los mundos) y CUAL DE TUS DIRECCIONES publicas al abrir.
#
#  Lo de la direccion no es un ajuste de relleno: el juego no puede saber cual de las direcciones de
#  tu maquina alcanzan tus compañeros (Hamachi no se anuncia como tal, y Windows suele tener media
#  docena de adaptadores). Se ordenan por lo que PARECEN y eliges tu una vez; desde entonces se
#  publica sola en cada apertura.
# ------------------------------------------------------------
func _pintar_direcciones(lista: VBoxContainer) -> void:
	var l := Label.new()
	l.text = "Tus direcciones"
	l.add_theme_color_override("font_color", AMBAR)
	lista.add_child(l)

	var dirs: Array = Nube.direcciones_locales()
	if dirs.is_empty():
		MenuScaffold._TPiezasMenu.nota(lista, "No se encuentra ninguna dirección válida. Si usas Hamachi o un programa parecido, "
			+ "enciéndelo y vuelve a esta pestaña.")
	for ip in dirs:
		var s: String = String(ip)
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, MenuScaffold._TRejillas.ALTO_BOTON)
		var elegida: bool = (Identidad.direccion_preferida == s)
		b.text = ("● " if elegida else "○ ") + s
		b.tooltip_text = Nube.etiqueta_direccion(s)
		b.pressed.connect(func():
			Identidad.poner_direccion(s)
			_decir("Publicarás %s cuando abras un mundo." % s)
			_pintar())
		lista.add_child(b)
		MenuScaffold._TPiezasMenu.nota(lista, "    " + Nube.etiqueta_direccion(s))

	if Identidad.direccion_preferida != "":
		var quitar := Button.new()
		quitar.text = "Quitar la elección (publicar todas)"
		quitar.pressed.connect(func():
			Identidad.poner_direccion("")
			_decir("Se publicarán todas, y quien entre las probará por orden.")
			_pintar())
		lista.add_child(quitar)


func _pintar_yo() -> void:
	var vb: VBoxContainer = _piezas["content"]
	MenuScaffold.vaciar(vb)

	MenuScaffold.titulo(vb, "QUIÉN ERES", 20, AMBAR)
	MenuScaffold._TPiezasMenu.nota(vb, "Esto va contigo, no con una partida: es lo que permite que un mundo "
		+ "recuerde qué personaje es tuyo, lo abra quien lo abra.")

	var l1 := Label.new()
	l1.text = "Tu nombre (el que verán tus compañeros)"
	l1.add_theme_font_size_override("font_size", 12)
	vb.add_child(l1)
	var campo := LineEdit.new()
	campo.text = Identidad.nombre
	campo.max_length = 16
	campo.custom_minimum_size = Vector2(260, 0)
	vb.add_child(campo)
	var guardar := Button.new()
	guardar.text = "Guardar mi nombre"
	guardar.pressed.connect(func():
		Identidad.poner_nombre(campo.text)
		_decir("Ahora eres «%s»." % Identidad.nombre)
		_pintar())
	vb.add_child(guardar)
	MenuScaffold._TPiezasMenu.nota(vb, "Cambiar el nombre no te convierte en otra persona: tus personajes van ligados a tu "
		+ "ID, no a tu nombre.")

	MenuScaffold._TPiezasMenu.fila(vb, "Tu ID", Identidad.id, 60)
	MenuScaffold._TPiezasMenu.nota(vb, "Apúntalo en algún sitio. Si pierdes este ordenador (o el archivo de "
		+ "identidad), es lo único que te devolverá tus personajes en los mundos de otros.")
	var otro := Button.new()
	otro.text = "Pegar otro ID..."
	otro.pressed.connect(func():
		_dialogo("PEGAR UN ID", "Solo si estás recuperando tu identidad de otro ordenador. "
			+ "Son 24 caracteres. Con el ID de otra persona no consigues nada: sus personajes "
			+ "están en su mundo, no aquí.",
			[{"etiqueta": "ID (24 caracteres)", "valor": ""}],
			func(v: Array):
				if Identidad.poner_id(v[0]):
					_decir("Identidad cambiada.")
				else:
					_decir("Ese ID no es válido (tiene que tener 24 caracteres hexadecimales).", false)
				_pintar()))
	vb.add_child(otro)

	MenuScaffold.titulo(vb, "TU CUENTA DE STEAM", 18, AMBAR)
	if Identidad.steam_id == 0:
		MenuScaffold._TPiezasMenu.nota(vb, "Steam no está abierto (o todavía no se ha comprobado). Sin Steam se juega igual, con el ID "
			+ "de este PC, pero para jugar de casa a casa hace falta Hamachi.")
	else:
		var bien: bool = Identidad.vinculo == Identidad.id
		MenuScaffold._TPiezasMenu.fila(vb, "Cuenta", "«%s»" % Identidad.steam_nombre, 90)
		MenuScaffold._TPiezasMenu.fila(vb, "Es el jugador", Identidad.vinculo if Identidad.vinculo != "" else "ninguno todavía",
			90, VERDE if bien else null)
		if not bien:
			var usar := Button.new()
			usar.text = "Vincular mi cuenta de Steam a la identidad de este PC"
			usar.pressed.connect(func():
				_elegir("¿CAMBIAR TU CUENTA DE STEAM?", ("Tu cuenta de Steam «%s» pasará a ser el jugador de este PC (%s). "
					% [Identidad.steam_nombre, Identidad.id])
					+ "En cualquier otro PC en el que abras Steam serás este jugador, con sus personajes."
					+ ("\n\nAhora es el jugador %s: queda apuntado aquí por si quieres volver." % Identidad.vinculo
						if Identidad.vinculo != "" else ""), [
						["Sí, cambiarlo", _vincular_este_pc],
						["No, dejarlo como está", func(): pass],
					]))
			vb.add_child(usar)
	if Identidad.id_anterior != "" and Identidad.id_anterior != Identidad.id:
		var volver := Button.new()
		volver.text = "Volver a ser el jugador %s en este PC" % Identidad.id_anterior
		volver.pressed.connect(func():
			Identidad.volver_al_anterior()
			_decir("Vuelves a ser el jugador %s." % Identidad.id)
			_pintar())
		vb.add_child(volver)
		MenuScaffold._TPiezasMenu.nota(vb, "Es la identidad que tenía este PC antes del último cambio. Tus personajes "
			+ "van con la identidad: con la otra no los verás.")

	MenuScaffold.titulo(vb, "TU DIRECCIÓN", 18, AMBAR)
	var pref: String = Identidad.direccion_preferida
	MenuScaffold._TPiezasMenu.fila(vb, "Publicas", pref if pref != "" else "todas (quien entre las prueba por orden)", 90,
		VERDE if pref != "" else null)
	MenuScaffold._TPiezasMenu.nota(vb, "Elígela en la lista de la izquierda. Se publica sola al abrir un mundo, y con el código "
		+ "del mundo tus compañeros la encuentran sin tener que escribirla.\n\n"
		+ "⚠️ Si los dos tenéis Steam abierto, no hace falta nada más. Sin Steam, para "
		+ "jugar de casa a casa hace falta Hamachi (o abrir el puerto 24567 UDP); si usas "
		+ "Hamachi, la buena es la que empieza por 25.")


# Lo que se dice de Steam en la cabecera, al lado de tu id.
func _linea_steam() -> String:
	if Identidad.steam_id == 0:
		return ""
	if Identidad.vinculo == Identidad.id:
		return "  ·  Steam «%s» (vinculado)" % Identidad.steam_nombre
	return "  ·  Steam «%s» (sin vincular a este jugador)" % Identidad.steam_nombre


func _pintar_detalle() -> void:
	var vb: VBoxContainer = _piezas["content"]
	MenuScaffold.vaciar(vb)

	if _sel == "":
		MenuScaffold._TPiezasMenu.nota(vb, "Elige un mundo de la lista o crea uno nuevo.\n\n"
			+ "Un mundo compartido guarda a todos los que juegan en él: tu personaje vive en "
			+ "el mundo, no en tu disco, y lo encontrarás igual lo abra quien lo abra. "
			+ "Solo una persona puede tenerlo abierto a la vez; los demás se unen a ella.")
		return

	var e: Dictionary = Mundos.entrada(_sel)
	if e.is_empty():
		_sel = ""
		return

	MenuScaffold.titulo(vb, String(e.get("nombre", "?")), 20, AMBAR)
	MenuScaffold._TPiezasMenu.fila(vb, "Partida", String(e.get("cab", "—")), 110)
	MenuScaffold._TPiezasMenu.fila(vb, "Última vez", String(e.get("fecha", "—")), 110)
	if bool(e.get("mio", false)):
		MenuScaffold._TPiezasMenu.fila(vb, "Código del mundo", String(e.get("id_nube", "—")), 110)
		# QUE TIENEN QUE PONER ELLOS. Es la pregunta practica y no estaba en ningun sitio.
		var pref: String = Identidad.direccion_preferida
		var pub: String = String(e.get("publicada", ""))
		var dirs: Array = Nube.direcciones_locales()
		var va_a_publicar: String = pref if pref != "" else (String(dirs[0]) if not dirs.is_empty() else "")
		MenuScaffold._TPiezasMenu.fila(vb, "Para entrar", "el código del mundo y la contraseña", 110, VERDE)
		MenuScaffold._TPiezasMenu.fila(vb, "Tu dirección", va_a_publicar if va_a_publicar != "" \
			else "(ninguna válida)", 110, null if va_a_publicar != "" else ROJO)
		if pub != "" and pub != va_a_publicar:
			MenuScaffold._TPiezasMenu.fila(vb, "La última vez", pub, 110)
		MenuScaffold._TPiezasMenu.nota(vb, "Con el código, el juego los lleva solo hasta quien tenga el mundo abierto, y "
			+ "si no hay nadie, pueden abrirlo ellos. Tu dirección se publica sola cada vez que abres el mundo "
			+ "(se elige en «CUENTA Y CONEXIÓN»). Sin Steam, para jugar de casa a casa hace falta Hamachi.")
	else:
		MenuScaffold._TPiezasMenu.fila(vb, "Su dirección", String(e.get("direccion", "—")), 110)

	var motivo: String = String(e.get("motivo", ""))
	if motivo != "":
		MenuScaffold._TPiezasMenu.fila(vb, "Aviso", motivo, 110, ROJO)
	# LA SALA DE ESTE MUNDO SIGUE ABIERTA EN ESTE PC (la dejaste con alguien dentro al cerrar el juego):
	# "Entrar" te vuelve a meter en ella en vez de abrir otra.
	var sala: Dictionary = Mundos.sala_en_este_pc(_sel)
	if not sala.is_empty():
		var n: int = int(sala.get("humanos", 0))
		MenuScaffold._TPiezasMenu.fila(vb, "Ahora", "abierto en segundo plano en este ordenador (%d %s dentro)" % [
			n, "jugador" if n == 1 else "jugadores"], 110, VERDE)

	# La contraseña: SIEMPRE se pide, tanto para abrir como para unirse. Si la marcaste como
	# recordada sale ya puesta.
	var lbl := Label.new()
	lbl.text = "Contraseña del mundo"
	lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(lbl)
	var campo := LineEdit.new()
	campo.text = String(e.get("contrasena", ""))
	campo.secret = true
	# A lo ancho de la columna y con la misma altura que los botones de debajo: un campo de texto es
	# tambien un objetivo que hay que acertar para escribir en el.
	campo.custom_minimum_size = Vector2(0, ALTO_BOTON_FICHA)
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(campo)

	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	botones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(botones)

	# UN SOLO BOTON, y el juego decide: si alguien tiene el mundo abierto te une a el, y si no lo abres
	# tu (con el mundo en la nube, da igual de quien sea). Solo los mundos de otra persona apuntados
	# SIN su codigo no se pueden abrir: de esos solo se sabe la direccion.
	var id_nube: String = String(e.get("id_nube", ""))
	_boton(botones, "Entrar", func(): _entrar(_sel, campo.text))
	if not bool(e.get("mio", false)):
		if id_nube != "":
			MenuScaffold._TPiezasMenu.nota(vb, "Si su dueño lo tiene abierto, entras con él. Si no hay nadie, lo abres "
				+ "tú con lo último que se guardó y los demás se unen a ti.")
		else:
			MenuScaffold._TPiezasMenu.nota(vb, "Lo tienes apuntado solo con su dirección, así que su dueño tiene que "
				+ "tenerlo abierto. Para poder abrirlo tú cuando no esté, bórralo de tu lista y vuelve a "
				+ "añadirlo con su código de mundo.", )

	_boton(botones, "Borrar de mi lista", func(): _borrar(_sel))


# Los botones de la ficha del mundo ("Abrir y jugar", "Borrar de mi lista"...). Se REPARTEN el
# ancho de su columna a partes iguales y son altos: eran del tamaño de su texto, o sea dos objetivos
# pequeños y de distinto tamaño pegados el uno al otro, que con el pulgar es la receta para darle al
# que no era.
const ALTO_BOTON_FICHA := 52.0


func _boton(caja: BoxContainer, txt: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.disabled = _trabajando
	b.custom_minimum_size = Vector2(0, ALTO_BOTON_FICHA)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(fn)
	caja.add_child(b)


func _on_pestana(i: int) -> void:
	_pestana = i
	_sel = ""
	_pintar()


func _decir(txt: String, ok := true) -> void:
	MenuScaffold.decir(_piezas["aviso"], txt, ok)


# ============================================================
#  CREAR UN MUNDO
#  Dos pasos con la MISMA pantalla (creador_personaje.gd), que ya sabe pedir nombre, color e imagen
#  recortada: primero EL MUNDO (para reconocerlo en la lista) y luego TU PERSONAJE, que es el que va
#  a vivir dentro del mundo a tu nombre.
# ------------------------------------------------------------
func _crear_mundo() -> void:
	CreadorPersonaje.abrir(_encima, "NUEVO MUNDO COMPARTIDO",
		"Ponle nombre e imagen para reconocerlo en tu lista. Después crearás tu personaje.",
		"Siguiente: tu personaje",
		# 'personaje': false -> la pantalla SIMPLE, sin fases ni muñeco. Aqui no se esta creando a
		# nadie: se le pone nombre y color a un MUNDO, y un personaje girando no diria nada.
		{"nombre": "", "color": AZUL, "personaje": false,
			"etiqueta_nombre": "Nombre del mundo", "nombre_defecto": MUNDO_POR_DEFECTO},
		func(nombre: String, asp: Dictionary):
			# Si lo deja en blanco vale el del hueco: lo prometia el placeholder.
			var n: String = nombre.strip_edges()
			_pedir_contrasena(n if n != "" else MUNDO_POR_DEFECTO, asp.get("color", AZUL),
				asp.get("imagen", PackedByteArray())))


func _pedir_contrasena(nombre: String, color: Color, png: PackedByteArray) -> void:
	_dialogo("CONTRASEÑA DE «%s»" % nombre,
		"Se la pedirá a quien entre, y también a ti para abrir el mundo cuando esté cerrado. "
		+ "Sin ella, cualquiera que diera con el mundo podría abrirlo estando vosotros fuera.",
		[{"etiqueta": "Contraseña", "secreto": true}],
		func(valores: Array):
			await _crear_de_verdad(nombre, color, png, valores[0]))


# El mundo se da de alta y se ENTRA como en cualquier otro: la sala (fase 3) lo estrena vacio y a mi me
# pide el personaje por el camino del que entra por primera vez, con el boton de IMPORTAR incluido (ver
# _crear_mi_personaje_en_mundo_ajeno). Lo traido de una ranura se registra en el baul del mundo al
# llegar a la sala (Net.partida._alta_jugador), igual que el de cualquiera que se muda.
func _crear_de_verdad(nombre: String, color: Color, png: PackedByteArray, pass_: String) -> void:
	var r: Dictionary = await Mundos.alta_propio(nombre, pass_, png, color)
	if not r.get("ok", false):
		_decir(String(r.get("mensaje", "No se ha podido crear el mundo.")), false)
		return
	_sel = String(r["clave"])
	_pintar()
	await _entrar(_sel, pass_)


# ============================================================
#  AÑADIR EL MUNDO DE OTRA PERSONA
#  Con su direccion (lo que funciona hoy) o con su codigo de mundo (lo que funcionara cuando el
#  almacen sea de verdad y reparta la direccion de quien lo tenga abierto).
# ------------------------------------------------------------
func _anadir_ajeno() -> void:
	_dialogo("AÑADIR EL MUNDO DE OTRA PERSONA",
		"Esa persona tiene los datos en la ficha de su mundo. Con el código del mundo, "
		+ "el juego encuentra su dirección solo, y además podrás abrir el mundo tú cuando ella no esté. "
		+ "La dirección es la suya (la de Hamachi, si es lo que usáis), no la tuya; si pones el código, "
		+ "puedes dejarla en blanco.",
		[
			{"etiqueta": "Nombre en tu lista (p. ej., «La casa de Nacho»)", "valor": ""},
			{"etiqueta": "Su dirección IP (opcional si pones el código)", "valor": ""},
			{"etiqueta": "Contraseña del mundo", "secreto": true},
			{"etiqueta": "Código del mundo", "valor": ""},
		],
		func(v: Array):
			var r: Dictionary = await Mundos.alta_ajeno(v[0], v[3], v[2], v[1])
			if not r.get("ok", false):
				_decir(String(r.get("mensaje", "No se ha podido añadir.")), false)
				return
			_sel = String(r["clave"])
			_decir("«%s» se ha añadido a tu lista." % v[0])
			_pintar())


# ============================================================
#  ABRIR / CERRAR / BORRAR
# ------------------------------------------------------------
# ENTRAR: el unico boton. Mundos.entrar decide si me reconecto a mi sala, me uno a quien lo tenga o
# lanzo la sala; aqui solo se pinta. Lo que viene despues (mi personaje, o crearlo) llega por las
# señales de Net.partida, como al unirse a cualquier mundo.
# token = el de una invitacion de Steam: se entra UNIENDOSE (el que invita esta dentro, asi que el mundo
# esta abierto) y la sala deja pasar sin preguntar.
func _entrar(clave: String, pass_: String, forzar_build := false, token := "") -> void:
	if _trabajando:
		return
	_trabajando = true
	_decir("Entrando en el mundo...")
	_pintar()
	# La capa de carga TAPA el menu desde aqui hasta estar dentro (o hasta que haga falta algo de ti:
	# crear tu personaje, o que falle). Sin ella se podia volver al menu principal a medio entrar.
	_entrando = true
	await Cargando.mostrar("Entrando en el mundo...")
	var r: Dictionary
	if token != "":
		r = await Mundos.unirse(clave, pass_, token)
	else:
		r = await Mundos.entrar(clave, pass_, forzar_build)
	_trabajando = false
	if not r.get("ok", false):
		_entrando = false
		Cargando.ocultar()
		_decir(String(r.get("mensaje", "No se ha podido abrir.")), false)
		# BUILD DISTINTO no es una perdida de datos segura, solo un riesgo (los saves llevan rutas
		# res:// dentro): lo normal es que dos builds tengan las mismas rutas y cargue perfecto. Si se
		# rechazara a secas, subir el numero de version del juego dejaria tus mundos inaccesibles para
		# siempre -- y durante el desarrollo la version cambia constantemente. Se avisa y tu decides.
		if String(r.get("error", "")) == "build_distinto":
			_pintar()
			var vb: VBoxContainer = _piezas["content"]
			var b := Button.new()
			b.text = "Abrir de todos modos"
			b.add_theme_color_override("font_color", ROJO)
			b.pressed.connect(func(): _entrar(clave, pass_, true))
			vb.add_child(b)
			MenuScaffold._TPiezasMenu.nota(vb, "Si al entrar falta algo (un arma, un material), cierra sin guardar "
				+ "y vuelve a la versión del juego con la que se guardó.")
			return
		_pintar()
		return
	# Conectando. Si la sala es MIA (127.0.0.1), se dice que direccion ha publicado: es la pregunta
	# que no tenia respuesta en ninguna pantalla ("¿como se que ha pillado mi IP?").
	if String(r.get("direccion", "")) == "127.0.0.1":
		var dirs: Array = r.get("direcciones", [])
		if dirs.is_empty():
			_decir("Mundo abierto, pero sin ninguna dirección publicada: nadie podrá entrar desde otra casa. "
				+ "Abre Steam, o enciende Hamachi y elige tu dirección en «CUENTA Y CONEXIÓN».", false)
		else:
			# Sin Hamachi, la unica publicada puede ser la de Steam ("steam:<numero>"): eso no se enseña.
			var ips: Array = dirs.filter(func(d): return not String(d).begins_with(Net.Tunel.PREFIJO))
			var por_steam: bool = ips.size() < dirs.size()
			if ips.is_empty():
				_decir("Mundo abierto por Steam. Entrando...")
			else:
				_decir("Mundo abierto en %s%s. Entrando..." % [String(ips[0]), " y por Steam" if por_steam else ""])
	else:
		_decir("Conectando con %s..." % String(r.get("direccion", "")))


# UNIRSE POR IP a la partida de alguien de tu LAN (viene del panel de LAN, ver Mundos.union_ip). Se entra como a
# cualquier mundo: si ya tienes personaje ahi te lo dan, y si no, te lo haces o te traes una copia de uno tuyo.
func _unirse_por_ip() -> void:
	var u: Dictionary = Mundos.union_ip
	Mundos.union_ip = {}
	var ip: String = String(u.get("ip", ""))
	_entrando = true
	await Cargando.mostrar("Uniéndote a %s..." % ip)
	if Net.unirse(ip, String(u.get("codigo", "")), Net.PUERTO, true) != OK:
		_entrando = false
		Cargando.ocultar()
		_decir("No se ha podido conectar con %s." % ip, false)


# Lo que cuenta la red mientras entras va en la capa de carga; si la conexion se cae (o te rechazan),
# la capa se quita para que se lea por que.
var _entrando := false

func _al_estado_red(t: String) -> void:
	MenuScaffold.decir(_piezas["aviso"], t, true)
	if not _entrando:
		return
	if Net.activo:
		Cargando.poner_texto(t)
	else:
		_entrando = false
		Cargando.ocultar()


# ============================================================
#  TE INVITAN POR STEAM (ver invitaciones_steam.gd)
#  Llega aqui con la invitacion ya leida en Mundos.invitacion. Si el mundo ya esta en tu lista se entra
#  sin mas; si no, se pregunta si te lo quedas. Lo de despues (tu personaje, o crearlo) es lo de siempre.
# ------------------------------------------------------------
func atender_invitacion() -> void:
	var inv: Dictionary = Mundos.invitacion
	if inv.is_empty() or _trabajando or Net.activo:
		return
	Mundos.invitacion = {}
	var nombre: String = String(inv.get("nombre", "Mundo"))
	var de: String = String(inv.get("de", "Alguien"))
	var ya: Dictionary = Mundos.entrada(String(inv["id_nube"]))
	if not ya.is_empty() and not bool(ya.get("temporal", false)):
		_decir("%s te invita a «%s»." % [de, String(ya.get("nombre", nombre))])
		_entrar_invitado(String(inv["id_nube"]), inv)
		return
	_elegir("TE INVITAN A «%s»" % nombre, ("%s te ha invitado por Steam a su mundo.\n\n" % de)
		+ "¿Quieres añadirlo a «De otras personas»? Así podrás volver a entrar cuando quieras, con la "
		+ "contraseña ya puesta.", [
			["Sí, añadirlo a mi lista y entrar", func():
				_entrar_invitado(Mundos.apuntar_invitacion(inv, true), inv)],
			["Entrar solo esta vez", func():
				_entrar_invitado(Mundos.apuntar_invitacion(inv, false), inv)],
			["Ahora no", func(): pass],
		])


func _entrar_invitado(clave: String, inv: Dictionary) -> void:
	if clave == "":
		_decir("No se ha podido añadir ese mundo a tu lista.", false)
		return
	var e: Dictionary = Mundos.entrada(clave)
	if not bool(e.get("temporal", false)):
		_pestana = MIOS if bool(e.get("mio", false)) else AJENOS
		_sel = clave
	await _entrar(clave, String(inv.get("contrasena", "")), false, String(inv.get("token", "")))


# ============================================================
#  DESPUES DE CONECTAR (sea mi sala o la de otro)
#  El baile es: conectar -> la sala mira si ya tengo personaje ahi -> me lo manda, o me pide que lo
#  cree -> lo aplico -> al pueblo. Todo lo decide Mundos/Net; aqui solo se pinta y se abre el creador
#  cuando lo piden.
# ------------------------------------------------------------

# El mundo no me conoce: me hago un personaje AHI. Vivira dentro de ese mundo, no en mi disco.
#
# Y en la MISMA pantalla esta el boton de IMPORTAR: crear uno nuevo o traerse uno hecho son la misma
# decision, asi que no tiene sentido preguntarlo en un panel previo antes de dejarte ver nada. El
# boton solo aparece si de verdad hay alguna partida que traer.
func _crear_mi_personaje_en_mundo_ajeno(nombre_mundo: String) -> void:
	var previo: Dictionary = {"color": Color(0.45, 0.72, 1.0)}
	if not _ranuras_importables().is_empty():
		previo["extras"] = [{
			"texto": "Importar personaje…",
			"fn": func(creador): _elegir_ranura_a_importar(creador, _mudar_personaje),
		}]
	CreadorPersonaje.abrir(_encima, "TU PERSONAJE EN EL MUNDO DE %s" % nombre_mundo.to_upper(),
		"Es tu primera vez aquí. Este personaje se queda a vivir dentro de este mundo, a tu nombre: "
		+ "la próxima vez que entres, entrarás con él.\n"
		+ "O puedes importar el de una de tus partidas, con sus acompañantes y lo que lleve en la bolsa.",
		"Entrar en el mundo", previo,
		func(n: String, asp: Dictionary):
			# Se arma un PersonajeData con lo elegido y se manda: el ANFITRION es quien lo guarda en
			# el mundo (es suyo mientras tenga el cerrojo) y me lo devuelve ya empaquetado.
			var pj := PersonajeData.new()
			pj.nombre = n.strip_edges() if n.strip_edges() != "" else Game.grupo.NOMBRE_POR_DEFECTO
			pj.aspecto = PersonajeData.aspecto_nuevo(asp.get("color", pj.color))
			pj.aplicar_aspecto(asp)
			# EL UID, A MANO. Este personaje no pasa por Game.grupo.fichar(), que es el unico sitio que lo
			# pone, asi que salia con uid "" y llegaba asi al mundo del host. Un uid vacio es un
			# personaje FANTASMA: no se le puede mirar si esta de encargo (uid_de_encargo("") = 0), no
			# se le encuentra por uid, y en el reparto de la excelia de un encargo aparecia como "?".
			Game.grupo.asegurar_uid(pj)
			Net.partida.mandar_alta_personaje(pj)
			_decir("Creando tu personaje en el mundo..."))


# Las partidas que se pueden traer. Solo las que ESTE build entiende: una ranura ilegible o de otra
# version no es un hueco vacio, pero tampoco se puede importar, y traer media partida seria peor que
# no ofrecerla (ver Perfil.inspeccionar).
func _ranuras_importables() -> Array:
	var out: Array = []
	for i in Perfil.ranuras():
		var info: Dictionary = Perfil.inspeccionar_ligera(i)   # la lista solo pinta la cabecera
		if int(info.get("estado", -1)) == Perfil.OK and info.get("datos") != null:
			out.append({"slot": i, "datos": info["datos"]})
	return out


# ¿CUAL de tus partidas te traes? Se abre ENCIMA del creador y el creador se queda vivo detras: si
# cancelas aqui, sigues donde estabas y puedes crear uno nuevo como si nada.
#
# La MISMA lista sirve para los dos sitios donde se importa (estrenar mi mundo y entrar en el de
# otro), que solo se diferencian en QUE se hace con la ranura elegida. Por eso lo que hacer viene de
# fuera: al_elegir(slot, capa, creador).
func _elegir_ranura_a_importar(creador: Node, al_elegir: Callable) -> void:
	var capa := ColorRect.new()
	capa.color = Color(0.04, 0.04, 0.06, 0.97)
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	# Los menus del juego pausan el arbol: sin esto la capa nace congelada y no responde.
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	_encima.add_child(capa)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(centro)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(480, 0)
	vb.add_theme_constant_override("separation", 8)
	centro.add_child(vb)

	MenuScaffold.titulo(vb, "¿A QUIÉN TE TRAES?", 20)
	MenuScaffold._TPiezasMenu.nota(vb, "Viene con sus acompañantes, el equipo que lleven puesto, su dinero, sus "
		+ "oficios y todo lo que tenga en la bolsa.")

	# Con scroll: las partidas ya no tienen tope (se ven unas pocas y el resto bajando).
	var importables: Array = _ranuras_importables()
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, mini(importables.size(), 5) * (MenuScaffold._TRejillas.ALTO_BOTON + 8))
	vb.add_child(sc)
	var filas := VBoxContainer.new()
	filas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filas.add_theme_constant_override("separation", 8)
	sc.add_child(filas)
	for e in importables:
		var d: SaveData = e["datos"]
		var b := Button.new()
		b.text = "%s  ·  Nv. %d  ·  %d monedas" % [d.nombre, d.cab_nivel, d.cab_dinero]
		b.custom_minimum_size = Vector2(0, MenuScaffold._TRejillas.ALTO_BOTON)
		var s: int = int(e["slot"])
		b.pressed.connect(func(): al_elegir.call(s, capa, creador))
		filas.add_child(b)

	MenuScaffold._TPiezasMenu.nota(vb, "Tu partida no se borra: es una copia. Lo que se queda allí es el baúl "
		+ "de armas y el almacén de casa, porque aquí esas cosas son del mundo y las comparten todos. "
		+ "Si quieres llevarte materiales, mételos en la bolsa antes de venir.")

	var volver := Button.new()
	volver.text = "Volver"
	volver.pressed.connect(capa.queue_free)
	vb.add_child(volver)


# Empaqueta la ranura elegida y la manda. El anfitrion la valida y la guarda en el mundo.
func _mudar_personaje(slot: int, capa: Control, creador: Node) -> void:
	var jd: JugadorData = Game.partidas.jugador_data_desde_ranura(slot)
	if jd == null:
		# La lista se queda abierta a proposito: asi se puede probar con otra.
		_decir("No se puede leer esa partida: no se ha importado nada.", false)
		return
	capa.queue_free()
	if is_instance_valid(creador):
		creador.queue_free()   # ya no hay nada que crear
	Net.partida.mandar_alta_jugador(jd)
	_decir("Importando a %s al mundo..." % jd.resumen())


# Ya tengo mi personaje del mundo: a mi sitio (ver Mundos.entrar_al_mundo, que lo comparte con el menu principal).
func _entrar_al_mundo_ajeno() -> void:
	Mundos.entrar_al_mundo()


# Borrar SOLO de tu lista, y a dos clics. Lo que hay en el almacen no se toca: si el mundo es de los
# dos, tirarlo de tu disco no puede borrarselo a tu compañero.
var _confirmar_borrado := ""

func _borrar(clave: String) -> void:
	if _confirmar_borrado != clave:
		_confirmar_borrado = clave
		_decir("Pulsa otra vez «Borrar de mi lista» para quitar este mundo de este ordenador.", false)
		return
	_confirmar_borrado = ""
	Mundos.borrar(clave)
	_sel = ""
	_decir("Quitado de tu lista.")
	_pintar()


# ============================================================
#  Una PREGUNTA con varias respuestas (un boton por opcion, uno debajo de otro), por codigo. Sin
#  "Cancelar": las preguntas de aqui siempre tienen una opcion que es "dejarlo como esta".
#  opciones = [[texto, Callable], ...]
# ------------------------------------------------------------
func _elegir(titulo: String, explica: String, opciones: Array) -> void:
	var capa := PanelContainer.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_encima.add_child(capa)

	var fondo := ColorRect.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.04, 0.04, 0.06, 0.96)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(fondo)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	center.add_child(vb)

	var tit := Label.new()
	tit.text = titulo
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 20)
	tit.add_theme_color_override("font_color", AZUL)
	vb.add_child(tit)

	var ex := Label.new()
	ex.text = explica
	ex.custom_minimum_size = Vector2(460, 0)
	ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.add_theme_font_size_override("font_size", 12)
	ex.add_theme_color_override("font_color", MenuScaffold.GRIS)
	vb.add_child(ex)

	for o in opciones:
		var b := Button.new()
		b.text = String(o[0])
		b.custom_minimum_size = Vector2(460, 44)
		var fn: Callable = o[1]
		b.pressed.connect(func():
			capa.queue_free()
			fn.call())
		vb.add_child(b)


# ============================================================
#  Un dialogo de campos, por codigo (placeholder, como el resto de la interfaz)
# ------------------------------------------------------------
func _dialogo(titulo: String, explica: String, campos: Array, al_aceptar: Callable) -> void:
	var capa := PanelContainer.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_encima.add_child(capa)   # en la capa de encima, o se queda detras del fondo del menu

	var fondo := ColorRect.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.04, 0.04, 0.06, 0.96)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(fondo)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	center.add_child(vb)

	var tit := Label.new()
	tit.text = titulo
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 20)
	tit.add_theme_color_override("font_color", AZUL)
	vb.add_child(tit)

	var ex := Label.new()
	ex.text = explica
	ex.custom_minimum_size = Vector2(420, 0)
	ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex.add_theme_font_size_override("font_size", 12)
	ex.add_theme_color_override("font_color", MenuScaffold.GRIS)
	vb.add_child(ex)

	var entradas: Array[LineEdit] = []
	for c in campos:
		var l := Label.new()
		l.text = String(c.get("etiqueta", ""))
		l.add_theme_font_size_override("font_size", 12)
		vb.add_child(l)
		var le := LineEdit.new()
		le.text = String(c.get("valor", ""))
		le.secret = bool(c.get("secreto", false))
		le.custom_minimum_size = Vector2(420, 0)
		vb.add_child(le)
		entradas.append(le)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(fila)

	var aceptar := Button.new()
	aceptar.text = "Aceptar"
	aceptar.pressed.connect(func():
		var valores: Array = []
		for le in entradas:
			valores.append(le.text.strip_edges())
		capa.queue_free()
		al_aceptar.call(valores))
	fila.add_child(aceptar)

	var cancelar := Button.new()
	cancelar.text = "Cancelar"
	cancelar.pressed.connect(func(): capa.queue_free())
	fila.add_child(cancelar)

	if not entradas.is_empty():
		entradas[0].grab_focus()
