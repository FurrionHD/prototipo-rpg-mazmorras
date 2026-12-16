# ============================================================
# TEXTOS QUE SE DESLIZAN Y CELDAS DE OBJETO: carrusel, celda, colores y tiers
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TRunasSets = preload("res://scripts/ui/scaffold/runas_sets.gd")   # brillo, runas y sets
const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# ============================================================
#  TEXTO QUE NO CABE: CARRUSEL
#  Un boton de rejilla mide 120-160 px y un nombre de equipo es "Daga +4  ·  T1 Comun" (y si la
#  lleva otro del grupo, ademas un "🔒 Fulano" en otra linea). Con clip_text se cortaba en seco y no
#  habia forma de leer el resto.
#
#  Las tres reglas, y son las tres a la vez:
#
#   1. MISMA VELOCIDAD SIEMPRE (VELOCIDAD_CARRUSEL px/s), mida lo que mida el texto. La duracion
#      sale de dividir lo que sobra entre esa velocidad -- nunca al reves. Un nombre el doble de
#      largo tarda el doble, no corre el doble.
#   2. CADA LINEA VA POR SU CUENTA. Si el nombre del objeto no cabe pero el de quien lo lleva si,
#      se mueve SOLO el nombre; el otro se queda quieto. Por eso cada linea es su propio Label
#      dentro de su propia ventanita, y no un unico Label de dos lineas.
#   3. CARRUSEL, no vaiven: entra por un lado y sale por el otro; al terminar vuelve al principio y
#      otra vez. Nada de ir y volver.
#      Y el salto de vuelta se da POR LA MITAD DE LA CAJA: el texto empieza con su primera letra en
#      el centro y termina con la ultima en el centro. Empezando pegado a un borde y terminando
#      pegado al otro, el salto era de la caja entera y pegaba un tiron; asi los dos extremos se
#      parecen (media caja con texto, media vacia) y el corte apenas se nota.
#      Cada linea recorre SU PROPIO ancho, asi que las de una misma celda no van acompasadas: el
#      nombre corto de una persona da varias vueltas mientras el del arma da una. Es lo que se
#      quiere -- si arrancaran a la vez pareceria un bloque moviendose, no dos textos.
#
#  Va como Label DENTRO del boton (y el boton con clip_contents) y no como text del propio Button:
#  un Button no deja mover su texto, y ademas las particulas de rareza necesitan un Label para
#  colgarse (ver brillo_en). Dos pajaros.
# ============================================================

# Margen que se le deja al texto dentro de la caja (el borde del tema se come 2 px por lado).
const MARGEN_TEXTO := 8.0
# Pixeles por segundo del carrusel. UNO para todo el juego: es lo que hace que dos celdas distintas
# se lean al mismo ritmo.
const VELOCIDAD_CARRUSEL := 40.0

# Monta el texto dentro de 'caja' (una linea por cada \n) y devuelve el Label de la PRIMERA, que es
# el nombre del objeto: es al que se le cuelgan los destellos de la rareza.
static func texto_deslizante(caja: Control, texto: String, color: Variant = null) -> Label:
	caja.clip_contents = true
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(col)
	var primera: Label = null
	for linea in texto.split("\n"):
		var l: Label = _linea_carrusel(col, String(linea), color)
		if primera == null:
			primera = l
	return primera


# UNA linea: su ventanita (que recorta) y su Label dentro (que es lo que se mueve).
static func _linea_carrusel(col: VBoxContainer, texto: String, color: Variant) -> Label:
	var marco := Control.new()
	marco.clip_contents = true
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(marco)

	var lbl := Label.new()
	lbl.text = texto
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE   # el que se pulsa es el boton de debajo
	# OBLIGATORIO: abrir un menu PARA el arbol (Game.menus_juego.abrir_menu), y un Tween se para con el nodo al
	# que pertenece. Sin esto el carrusel se quedaria congelado justo cuando se supone que se lee. Es
	# el mismo aviso que lleva brillo_en para sus destellos.
	lbl.process_mode = Node.PROCESS_MODE_ALWAYS
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if color is Color:
		lbl.add_theme_color_override("font_color", color)
	marco.add_child(lbl)
	marco.custom_minimum_size = Vector2(0, lbl.get_minimum_size().y)

	# El ancho de verdad no se sabe hasta que el contenedor coloca la celda, asi que la decision de
	# rodar o no se toma con el layout (mismo motivo por el que brillo_en se reajusta en resized).
	# EL ESTADO VA EN UN DICCIONARIO, no en dos locales, y esto NO es un capricho: una lambda de
	# GDScript captura los locales POR VALOR, asi que escribir `tween = ...` dentro de colocar() no
	# se veia en la siguiente llamada. Resultado: la primera pasada (con la caja aun a 0 de ancho)
	# creaba un carrusel, la segunda creia que no habia ninguno, no lo mataba, y el texto seguia
	# rodando eternamente aunque cupiera de sobra. Un Dictionary se captura por REFERENCIA.
	#   tween = el carrusel que esta corriendo (null si el texto cabe)
	#   ancho = con que ancho de caja se monto (para no reiniciarlo por cada resize, pero SI
	#           rehacerlo si la caja cambia de tamaño: el recorrido se calcula con el)
	var estado: Dictionary = {"tween": null, "ancho": -1.0}
	var colocar := func() -> void:
		var texto_ancho: float = lbl.get_minimum_size().x
		var hueco: float = marco.size.x - MARGEN_TEXTO
		var sobra: float = texto_ancho - hueco
		lbl.size = Vector2(maxf(texto_ancho, hueco), marco.size.y)
		var rodando: Tween = estado["tween"]
		if sobra <= 1.0:
			# CABE: quieto y centrado. Si venia rodando, se corta -- y esto pasa DE VERDAD: la primera
			# medida se toma antes de que el contenedor coloque nada, con la caja todavia a 0 de ancho,
			# asi que cualquier texto "no cabe" en ese instante. Sin esta segunda pasada un nombre
			# corto arrancaba a rodar y ya no paraba.
			if rodando != null and rodando.is_valid():
				rodando.kill()
			estado["tween"] = null
			estado["ancho"] = -1.0
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.position = Vector2(MARGEN_TEXTO * 0.5, 0)
			lbl.set_meta("pasea", false)
			return
		if rodando != null and rodando.is_valid():
			if is_equal_approx(float(estado["ancho"]), marco.size.x):
				return   # misma caja: ya esta rodando, no reiniciarlo
			rodando.kill()   # la caja ha cambiado de ancho: el recorrido de antes ya no vale
		estado["ancho"] = marco.size.x
		# Rodando se lee de izquierda a derecha: centrarlo ademas lo descuadraria al arrancar.
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		# DE MEDIA CAJA A MEDIA CAJA: arranca con la primera letra en el centro y acaba con la ultima
		# en el centro, o sea que recorre exactamente SU ancho. Los dos extremos se ven parecidos y el
		# salto de vuelta no da el tiron que daba yendo de borde a borde.
		var centro: float = marco.size.x * 0.5
		var fin: float = centro - texto_ancho
		# Se apunta en el Label si esta rodando o no: por fuera no hay forma de preguntarle a un nodo
		# por sus tweens, y esto es lo que deja comprobarlo (y verlo de un vistazo al depurar).
		lbl.set_meta("pasea", true)
		# UN solo tramo en bucle: al acabar vuelve de golpe al principio (el .from lo garantiza) y
		# arranca otra vez. Eso es el carrusel; un segundo tramo de vuelta seria un vaiven.
		# La duracion sale del RECORRIDO entre la velocidad: cada linea tarda lo suyo y por eso las
		# de una misma celda se reinician en momentos distintos.
		var nuevo: Tween = lbl.create_tween().set_loops()
		nuevo.tween_property(lbl, "position:x", fin, texto_ancho / VELOCIDAD_CARRUSEL).from(centro)
		estado["tween"] = nuevo
	marco.resized.connect(colocar)
	colocar.call()
	return lbl


# LA CELDA DE UNA REJILLA DE OBJETOS: el boton, su texto paseante y los destellos de la rareza.
#
# Las particulas aqui SI, al reves que en cuadricula(): esta celda es para rejillas de UNAS POCAS
# piezas (las armas que tienes, las cinco de un slot), no para las 20-40 de la tienda o el baul. Y
# solo las lleva lo que TIENE rareza: una pieza comun llega con color null y no gasta ni un emisor.
static func celda_item(grid: Node, texto: String, tam: Vector2, sel: bool, on_pick: Callable,
		color: Variant = null, intensidad: float = 0.0, activo: bool = true) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	Mod._TPiezasMenu.siempre_una(b)
	b.button_pressed = sel
	b.custom_minimum_size = tam
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# El texto completo, siempre, en el tooltip: la marquesina se lee sola pero hay que esperarla, y
	# con el raton encima es mas rapido leerlo de golpe.
	b.tooltip_text = texto
	if activo and on_pick.is_valid():
		b.pressed.connect(on_pick)
	else:
		b.disabled = not activo
	grid.add_child(b)
	# DESPUES de meterlo en el arbol: el Label necesita el tamaño ya resuelto y el tween un nodo vivo.
	var lbl: Label = texto_deslizante(b, texto, color)
	if color is Color and intensidad > 0.0:
		_TRunasSets.brillo_en(lbl, color as Color, intensidad)
	return b


# El color que le toca a un item en una lista, o null si no tiene escala:
#   equipo (arma/escudo/varita/armadura/mochila) -> su RAREZA
#   material                                     -> su RANGO (banda / fase de pocion / nucleo)
#   cristal, pocion, o nada                      -> null (el cristal tiene su propia escala de
#                                                   categoria y calidad, que no es esta)
# Las clases se miran una a una a proposito: Game.desgaste.meta_de solo entiende de equipo, asi que
# preguntarle por una pocion seria buscarse un problema.
static func color_de_item(m: Resource) -> Variant:
	if m == null:
		return null
	if m is MaterialItem:
		var d: MaterialData = (m as MaterialItem).data
		return d.color_rango() if d != null else null
	if m is MaterialData:
		return (m as MaterialData).color_rango()
	if m is WeaponData or m is ShieldData or m is WandData or m is ArmorData \
			or m is BackpackData or m is ToolData:
		return Game.escaparate.color_rareza_de(m)
	return null


# Colores de una lista de stacks (`[{modelo: Resource, ...}, ...]`, que es como los guardan los tres
# menus con rejilla) o de Resources a pelo.
#
# Se derivan de los STACKS y no se pasan a mano junto a las etiquetas a proposito: las etiquetas
# salen de la misma lista y en el mismo orden, asi que asi es IMPOSIBLE que los colores se
# desalineen de los nombres. Un array paralelo construido aparte se habria descolgado en cuanto
# alguien filtrase una de las dos listas.
static func colores_de(stacks: Array) -> Array:
	var out: Array = []
	for s in stacks:
		if s is Dictionary:
			out.append(color_de_item((s as Dictionary).get("modelo") as Resource))
		else:
			out.append(color_de_item(s as Resource))
	return out




# ------------------------------------------------------------
#  SELECTOR DE MATERIAL EN DOS NIVELES (tier -> sub-tier)
#  Lo usan los tres oficios que refinan: herrero (fundir/chapas/hebillas), carpintero (aserrar)
#  y peletero (curtir). Va aqui y no en cada menu porque son tres sitios con la MISMA lista y el
#  mismo problema.
#
#  Con los sub-tiers, una fila plana se iba a siete botones repitiendo el tier en cada uno
#  ("Madera comun (T1)", "Madera de veta (T1)", "Madera anillada (T1)", "Madera dura (T2)"...):
#  ilegible, y encima escondia que el tier es el eje gordo y el sub-tier el pequeño. En dos
#  niveles cada fila responde a UNA pregunta: primero de que gama, luego cual de ella.
#
#  La fila de arriba lleva el tier ("Madera T1"); la de abajo ya NO lo repite, que para eso
#  acabas de elegirlo.
# ------------------------------------------------------------


# Los tiers presentes en una lista de MaterialData, ordenados. Es lo que pinta la fila de arriba.
static func tiers_de(mats: Array) -> Array:
	var vistos: Dictionary = {}
	for m in mats:
		if m != null:
			vistos[int((m as MaterialData).tier)] = true
	var out: Array = vistos.keys()
	out.sort()
	return out


# Los materiales de UN tier, ordenados por banda (base primero). Es la fila de abajo.
static func del_tier(mats: Array, tier: int) -> Array:
	var out: Array = []
	for m in mats:
		if m != null and int((m as MaterialData).tier) == tier:
			out.append(m)
	out.sort_custom(func(a, b): return int(a.mejora_min) < int(b.mejora_min))
	return out
