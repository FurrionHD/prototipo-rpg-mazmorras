# ============================================================
#  ver_creador.gd  --  HERRAMIENTA, no parte del juego.
#
#  Abre la pantalla de creacion de personaje SOLA y saca una captura de cada fase. Existe porque el
#  creador es la pieza con mas interfaz de todo el proyecto y para llegar a el en el juego hay que
#  pasar por el menu principal: sin esto, la unica forma de saber si monta bien es que lo abra el
#  jugador.
#
#  NECESITA VENTANA: con --headless no se dibuja nada y las capturas salen en negro (misma nota que
#  ver_jugador_juego.gd).
#
#    herramientas/ver_creador.bat
# ============================================================
extends Node

const SALIDA := "res://tools/salida/"


func _ready() -> void:
	# Una partida de mentira para que Game.grupo.lider() exista y el creador tenga con que arrancar.
	Game.partidas.nueva_partida("Prueba", {"color": Color(0.35, 0.62, 0.95)})
	# 'herramientas/ver_creador.bat mundo' abre el MODO SIMPLE (el de bautizar un mundo compartido): sin fases,
	# sin muñeco. Esta aqui porque es el camino que nadie mira y el que se rompe al tocar el otro.
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var simple: bool = args.size() > 0 and args[0] == "mundo"
	var previo: Dictionary = {"color": Color(0.35, 0.62, 0.95)}
	if simple:
		previo["personaje"] = false
		previo["etiqueta_nombre"] = "Nombre del mundo"
	# (30/12) 'sin_rejilla': el selector clasico sin la rejilla desplegable; 'rejilla': ademas, una foto con la del pelo abierta
	preload("res://scripts/ui/creador_selector.gd").REJILLA = not args.has("sin_rejilla")
	for modo in ["linea", "flechas", "compartida"]:   # (30/12) la forma de elegir el color
		if args.has(modo):
			preload("res://scripts/ui/creador_colores.gd").MODO = modo
	if args.has("mujer"):   # (30/12) el cuerpo de mujer, con trenza y corpiño
		var lid: PersonajeData = Game.grupo.lider()
		lid.poner_pieza("cuerpo", "mujer", Color.WHITE)
		lid.poner_pieza("pelo", "trenza", Color(0.55, 0.25, 0.12))
		lid.poner_pieza("torso", "corpino", Color(0.62, 0.30, 0.24))
		lid.poner_pieza("piernas", "falda_larga", Color(0.25, 0.30, 0.45))
		previo["piezas"] = lid.aspecto_completo()["piezas"]
	var c := CreadorPersonaje.abrir(self,
		"NUEVO MUNDO" if simple else "NUEVO PERSONAJE", "Banco de pruebas del creador",
		"Empezar", previo,
		func(nombre: String, asp: Dictionary): print("[creador] acepta %s -> %s" % [nombre, asp]))
	await get_tree().process_frame
	await get_tree().process_frame

	# Las pestañas de fase son los Button con toggle_mode del primer HBox de la columna derecha. Se
	# buscan por el arbol y no por una ruta a mano: la pantalla se monta por codigo y una ruta fija se
	# quedaria desfasada al mover un contenedor.
	var fuera: int = 0
	var pest: Array = _pestanas(c)
	print("[creador] %d fases: %s" % [pest.size(),
		str(pest.map(func(b: Button) -> String: return b.text))])
	DirAccess.make_dir_recursive_absolute(SALIDA)
	# El modo simple no tiene pestañas: se captura la pantalla entera y ya.
	if pest.is_empty():
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var unica: String = SALIDA + "creador_simple.png"
		get_viewport().get_texture().get_image().save_png(unica)
		print("[creador] ", ProjectSettings.globalize_path(unica))
		if _comprobar_encaje(c, "pantalla simple") == 0:
			print("[creador] OK: todo cabe en la pantalla.")
		get_tree().quit()
		return
	for i in pest.size():
		(pest[i] as Button).pressed.emit()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var ruta: String = "%screador_%d_%s.png" % [SALIDA, i,
			String(pest[i].text).to_lower().replace(" ", "_")]
		img.save_png(ruta)
		print("[creador] ", ProjectSettings.globalize_path(ruta))
		fuera += _comprobar_encaje(c, String(pest[i].text))
	if args.has("abrir_color"):   # (30/12) la paleta flotante del modo "linea", abierta en la camisa
		(pest[3] as Button).pressed.emit()
		await get_tree().process_frame
		for b in c.find_children("*", "Button", true, false):
			if (b as Button).tooltip_text == "Color" and (b as Button).is_visible_in_tree():
				(b as Button).pressed.emit(); break
		for _k in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(SALIDA + "colores_linea_abierta.png")
	if args.has("rejilla"):
		(pest[2] as Button).pressed.emit()
		await get_tree().process_frame
		for b in c.find_children("*", "Button", true, false):
			if (b as Button).text == "Ver todos" and (b as Button).is_visible_in_tree():
				(b as Button).pressed.emit(); break
		for _k in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(SALIDA + "creador_rejilla_pelo.png")
		print("[creador] rejilla")

	# EL MAGO: sombrero picudo y barba larga blanca sobre pelo blanco. Es la unica foto donde se ven
	# las dos piezas nuevas PUESTAS Y EN COLOR -- en la hoja de contacto salen todas en gris (los
	# atlas se hornean en gris y se tiñen en el juego), asi que ahi no se puede juzgar si la barba se
	# distingue del pelo ni si el ala tapa la cara.
	#
	# Y ademas es el MAESTRO de la Meditación, que es para quien se han hecho.
	var pj: PersonajeData = Game.grupo.lider()
	pj.poner_pieza("pelo", "largo", Color(0.86, 0.86, 0.90))
	pj.poner_pieza("barba", "larga", Color(0.93, 0.93, 0.95))
	pj.poner_pieza("gorro", "mago", Color(0.32, 0.24, 0.52))
	pj.poner_pieza("torso", "tunica", Color(0.28, 0.22, 0.46))
	_repintar_muneco(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var ruta_m: String = SALIDA + "creador_9_mago.png"
	get_viewport().get_texture().get_image().save_png(ruta_m)
	print("[creador] ", ProjectSettings.globalize_path(ruta_m))

	# LA CAPUCHA, con su propia foto. Es la pieza que mas veces se ha dado por buena en gris y estaba
	# mal en color: en la hoja de contacto todas las capas salen en el mismo gris del horneado, asi
	# que la tela y el pelo son indistinguibles y no hay forma de ver si la abertura se lee. Aqui va
	# teñida, con pelo debajo y a este zoom, que es donde se juzga.
	pj.poner_pieza("gorro", "capucha", Color(0.42, 0.46, 0.60))
	pj.poner_pieza("pelo", "corto", Color(0.34, 0.22, 0.14))
	pj.poner_pieza("barba", "", Color(0.9, 0.9, 0.9))
	_repintar_muneco(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var ruta_c: String = SALIDA + "creador_10_capucha.png"
	get_viewport().get_texture().get_image().save_png(ruta_c)
	print("[creador] ", ProjectSettings.globalize_path(ruta_c))

	if fuera == 0:
		print("[creador] OK: en las %d secciones todo cabe en la pantalla." % pest.size())
	_probar_guardado()
	get_tree().quit()


# ¿SOBREVIVEN LAS PIEZAS A GUARDAR Y CARGAR? Lo que se elige en esta pantalla no sirve de nada si al
# cargar la partida vuelve el traje de serie.
#
# Va aqui y no en un banco aparte porque es el visor del CREADOR: lo que se prueba es justo lo que
# esta pantalla produce. Y hace falta que sea permanente porque el fallo que caza es MUDO -- el juego
# arranca igual, el personaje se ve bien mientras juegas, y solo al volver a cargar aparece con otro
# pelo.
#
# EL LIDER ES EL CASO DELICADO: los compañeros viajan enteros dentro de SaveData.plantilla (son
# Resources y Godot los incrusta), pero el lider va DESMONTADO en campos planos, asi que cada cosa
# suya hay que escribirla a mano en las dos puntas. De hecho su aspecto NO se guardaba: se descubrio
# con esta misma comprobacion al meter la barba, y el pelo llevaba perdiendose desde siempre.
func _probar_guardado() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	var quiero := {"pelo": "largo", "barba": "larga", "gorro": "mago"}
	for k in quiero:
		pj.poner_pieza(k, String(quiero[k]), Color(0.9, 0.9, 0.9))
	var d: SaveData = Game.partidas.exportar_partida()
	# Se ensucia a proposito ANTES de cargar: si importar_partida no escribiera el aspecto, la prueba
	# pasaria igual leyendo lo que ya habia en memoria.
	pj.aspecto = {}
	Game.partidas.importar_partida(d)
	var l2: PersonajeData = Game.grupo.lider()
	var malas: Array = []
	for k in quiero:
		if l2.pieza(k)["modelo"] != String(quiero[k]):
			malas.append("%s (esperaba %s y sale '%s')" % [k, quiero[k], l2.pieza(k)["modelo"]])
	if malas.is_empty():
		print("[creador] OK: el aspecto del líder sobrevive a guardar y cargar.")
	else:
		printerr("[creador] MAL: el aspecto del líder NO se guarda -> %s" % ", ".join(malas))


# Vuelve a montar el muñeco de la izquierda con el aspecto que tenga ahora el lider. Se busca el
# MunecoJugador por el arbol y no por una ruta fija, por lo mismo que las pestañas: la pantalla se
# monta por codigo y una ruta a mano se queda desfasada en cuanto se mueve un contenedor.
func _repintar_muneco(raiz: Node) -> void:
	var pj: PersonajeData = Game.grupo.lider()
	for n in _todos(raiz):
		if n.has_method("montar") and n.has_method("tenir"):
			n.montar(pj)
			n.tenir(pj.color, pj.metalico)
			return
	printerr("[creador] no encuentro el muñeco: la foto del mago no vale.")


func _todos(n: Node) -> Array:
	var out: Array = [n]
	for h in n.get_children():
		out.append_array(_todos(h))
	return out


func _pestanas(raiz: Node) -> Array:
	# LAS SECCIONES SON LOS BOTONES DE LA COLUMNA IZQUIERDA, y se buscan POR SU TEXTO
	# (CreadorPersonaje.SECCIONES). Antes se buscaba "la primera fila de botones con toggle", y desde
	# el rework eso acierta tambien con los chips de modelos: la hoja salia repitiendo la seccion de
	# la cara cuatro veces.
	var out: Array = []
	for n in _todos(raiz):
		if n is Button and (n as Button).toggle_mode 				and CreadorPersonaje.SECCIONES.has((n as Button).text):
			out.append(n)
	return out


# LO QUE NO PUEDE VOLVER A PASAR: que los botones se salgan de la pantalla.
#
# La version anterior de esta pantalla no tenia scroll y se montaba en un CenterContainer: con la
# seccion de la cara abierta, el bloque de la imagen y los botones de Crear y Cancelar quedaban FUERA
# de los 1280x720 logicos y no habia forma de crear el personaje (lo vio el usuario, 18/09/2026).
# Aqui se comprueba en CADA seccion, que es lo unico que lo caza: con la primera abierta cabia.
func _comprobar_encaje(raiz: Node, donde: String) -> int:
	var pantalla: Rect2 = Rect2(Vector2.ZERO, raiz.get_viewport().get_visible_rect().size)
	var malos: int = 0
	for n in _todos(raiz):
		if not (n is Button) or not (n as Button).is_visible_in_tree():
			continue
		var b := n as Button
		if b.text == "" or b.size == Vector2.ZERO:
			continue
		# Lo que vive DENTRO del scroll puede quedar por debajo del borde: para eso esta el scroll.
		# Lo que se comprueba es el resto -- las secciones y el pie de Crear/Cancelar --, que es lo
		# que tiene que estar siempre a la vista.
		if _dentro_de_scroll(b):
			continue
		var r := Rect2(b.global_position, b.size)
		if pantalla.encloses(r):
			continue
		malos += 1
		printerr("[creador] MAL · %s: el botón «%s» se sale de la pantalla (%s fuera de %s)"
			% [donde, b.text, str(r), str(pantalla)])
	# Y que la columna de opciones sea de verdad desplazable: con un scroll, por larga que sea la
	# seccion, el pie de botones se queda donde esta.
	var hay_scroll: bool = false
	for n in _todos(raiz):
		if n is ScrollContainer:
			hay_scroll = true
			break
	if not hay_scroll:
		malos += 1
		printerr("[creador] MAL · %s: no hay ningún ScrollContainer en la pantalla." % donde)
	return malos


func _dentro_de_scroll(n: Node) -> bool:
	var p: Node = n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
