# ============================================================
#  gacha_banner.gd  --  EL CARTEL de la Meditacion.
#
#  La pantalla principal del gacha, con el molde del banner de ARMAS (no el de personaje): el
#  PREMIO en grande, no quien tira. En el de personaje manda la ilustracion del muñeco; aqui manda
#  el objeto, que es lo que se viene a buscar.
#
#  EL REPARTO, medido de la referencia:
#    - Arriba a la izquierda, la cinta y el NOMBRE del banner.
#    - Debajo, el texto del garantizado.
#    - Abajo a la izquierda, un ABANICO de tomos pequeños: los de la banda del garantizado, o sea
#      lo que te llevas cada tantas tiradas. Son los "secundarios destacados".
#    - En el centro-derecha, EL TOMO GORDO: el mas raro que puede caer. Con su nombre y sus
#      estrellas al lado, no debajo -- al lado es donde caben sin apretar la carta.
#    - Fuera del lienzo: "Ver detalles" abajo a la izquierda y los dos botones de tirar abajo a la
#      derecha, que es donde estan en todos.
#
#  NADA DE ESTO ESTA ESCRITO A MANO. El destacado es el de mas rareza DEL POOL y los del abanico son
#  los de la banda del garantizado: el dia que entre un grimorio mitico nuevo, el cartel cambia solo.
#  Un cartel con el nombre del premio a pelo es de las cosas que se quedan mintiendo un año.
#
#  Se dibuja POR CODIGO, como el resto del arte del juego: no hay ilustracion que poner, asi que el
#  tomo es una carta pintada a mano alzada con el color de su rareza (ver dibujar_tomo).
# ============================================================

extends Control
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

const LibrosPixel = preload("res://scripts/ui/libros_pixel.gd")
const CartaPixel = preload("res://scripts/ui/carta_pixel.gd")

const AMBAR := Color(0.95, 0.72, 0.36)
const GRIS := Color(0.6, 0.63, 0.7)

# EL NOMBRE DEL BANNER NO VIVE AQUI: llega por 'refrescar', al lado del pool. Cada banner tiene
# NOMBRE PROPIO -- no una formula del tipo "el circulo de <lo mas raro>" --, y el nombre y el pool son
# las dos mitades de lo mismo: el dia que entre el banner de nivel 2 trae los suyos y esta pantalla no
# se toca. Ver maestro_menu.BANNER_NOMBRE.
var _nombre: String = ""

# La medida del lienzo y de la carta grande, sobre las unidades logicas de 1280x720 (project.godot).
const LIENZO_MARGEN_X := 24.0
# 206 y no 184: los retratos van de 104 a 198 (ver maestro_menu._caja_arriba_med), y con el lienzo
# mas arriba el cartel les mordia los pies.
const LIENZO_ARRIBA := 206.0
const LIENZO_ABAJO := 636.0
const CARTA_ANCHO := 300.0
const CARTA_ALTO := 360.0
# El abanico: tres cartas pequeñas, la del medio recta y las otras dos abiertas hacia fuera.
const MINI_ANCHO := 92.0
const MINI_ALTO := 124.0
const MINI_GIRO := 0.20      # radianes que se abre cada una de las laterales

var _pj: PersonajeData = null
var _pool: Array = []
var _lienzo: PanelContainer = null
var _ficha: Dictionary = {}

# LO QUE SE APARTA DEL BORDE IZQUIERDO, encima del margen de siempre. Lo pone quien monta el cartel
# (ver maestro_menu), y existe por la COLUMNA DE BANNERS: sin esto el cartel ocupa el ancho entero y
# la columna le cae encima justo del abanico de destacados. El cartel no sabe que hay una columna --
# solo que le han pedido sitio.
var margen_izq: float = 0.0


# Monta el cartel dentro de 'padre'. Los tres Callable son los botones: no los conoce el cartel,
# los pone quien lo usa (asi esto no depende del menu del maestro para nada).
func montar(padre: Control) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# POR ENCIMA DE LOS MUÑECOS. Los retratos llevan dentro un MunecoJugador con z ABSOLUTO de hasta
	# 2048 (ver muneco_jugador.gd), y con z absoluto se dibujan encima de cualquier Control de z 0
	# este donde este en el arbol. Sin esto, una cara se colaba sobre el cartel.
	z_index = 2500
	padre.add_child(self)


# Repinta con quien medita y con el pool de hoy. Se llama en cada _rebuild: el cartel no guarda
# estado propio, para que no pueda quedarse enseñando el destacado de otra partida.
func refrescar(pj: PersonajeData, pool: Array, nombre: String = "",
		ficha: Dictionary = {}) -> void:
	_pj = pj
	_pool = pool
	_nombre = nombre
	# La ficha del banner (Game.gacha.BANNERS[i]): de ahi salen los escalones del garantizado, el cupo y el
	# techo de rareza. Vacia = el cartel no promete nada, que es mejor que prometer lo que no es.
	_ficha = ficha
	for h in get_children():
		remove_child(h)
		h.queue_free()
	_montar_lienzo()


func _montar_lienzo() -> void:
	_lienzo = PanelContainer.new()
	_lienzo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lienzo.offset_left = LIENZO_MARGEN_X + margen_izq
	_lienzo.offset_right = -LIENZO_MARGEN_X
	_lienzo.offset_top = LIENZO_ARRIBA
	_lienzo.offset_bottom = -(720.0 - LIENZO_ABAJO)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.07, 0.08, 0.13, 1.0)
	caja.border_color = Color(1, 1, 1, 0.10)
	caja.set_border_width_all(1)
	caja.set_corner_radius_all(10)
	_lienzo.add_theme_stylebox_override("panel", caja)
	if HudEstilo.es_pixel():   # (06/11) el panel de hierro con remaches, como los del HUD
		var px = HudEstilo.CajaPixel.new()
		px.fondo = caja.bg_color
		_lienzo.add_theme_stylebox_override("panel", px)
	add_child(_lienzo)

	# EL FONDO DEL CARTEL, detrás de todo: un resplandor del color del destacado. Es lo que hace que
	# el cartel de un mitico y el de un raro no se vean iguales sin leer nada.
	var fondo := Control.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.add_child(fondo)
	var col_dest: Color = _color_destacado()
	fondo.draw.connect(_dibujar_fondo.bind(fondo, col_dest))

	_montar_texto(fondo)
	_montar_abanico(fondo)
	_montar_destacado(fondo)


# --- EL RESPLANDOR DEL FONDO ---
# Circulos concentricos muy tenues centrados donde va la carta. Es barato (no hay textura ni shader)
# y basta para que el centro-derecha "pese" mas que el resto, que es lo que hace el degradado de la
# referencia.
func _dibujar_fondo(c: Control, col: Color) -> void:
	var centro := Vector2(c.size.x * 0.68, c.size.y * 0.5)
	for i in range(10, 0, -1):
		var t: float = float(i) / 10.0
		if HudEstilo.es_pixel():   # (06/11) en discos de pixel, a escalones de 4
			HudEstilo.disco_px(c, centro, 90.0 + t * 250.0, Color(col.r, col.g, col.b, 0.030 * (1.0 - t) + 0.004), 4.0)
		else:
			c.draw_circle(centro, 90.0 + t * 250.0, Color(col.r, col.g, col.b, 0.030 * (1.0 - t) + 0.004))


# --- LA COLUMNA DE TEXTO: cinta, nombre del banner y el garantizado ---
func _montar_texto(padre: Control) -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(22, 18)
	col.custom_minimum_size = Vector2(360, 0)
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(col)

	# LA CINTA. Un Label con fondo propio, como la etiqueta azul de la referencia.
	var cinta := Label.new()
	cinta.text = "  MEDITACIÓN  "
	cinta.add_theme_font_size_override("font_size", 11)
	cinta.add_theme_color_override("font_color", Color(0.06, 0.07, 0.10))
	var sb := StyleBoxFlat.new()
	sb.bg_color = AMBAR
	sb.set_corner_radius_all(4)
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	cinta.add_theme_stylebox_override("normal", sb)
	if HudEstilo.es_pixel():   # (06/11) una placa de bronce de pixel
		var px_c: StyleBox = HudEstilo.marco_px(AMBAR, false, AMBAR.darkened(0.3))
		px_c.content_margin_top = 4
		px_c.content_margin_bottom = 4
		cinta.add_theme_stylebox_override("normal", px_c)
	cinta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(cinta)

	var titulo := Label.new()
	titulo.text = _nombre
	titulo.add_theme_font_size_override("font_size", 28)
	titulo.add_theme_color_override("font_color", Color(0.93, 0.94, 0.98))
	col.add_child(titulo)

	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, 10)
	col.add_child(hueco)

	# EL GARANTIZADO, derivado de la ficha del banner. Escribir "50" y "200" aqui es la forma clasica
	# de que el cartel siga prometiendo lo de antes cuando se muevan los escalones -- y ahora ademas
	# cada banner tiene los suyos, asi que un texto fijo mentiria en dos de cada tres.
	var cupo: int = int(_ficha.get("cupo", 0))
	if cupo > 0:
		# LA GRATIS PRIMERO Y EN AMBAR: es el gancho del cartel, no una nota al pie. Y en presente
		# aunque ya se haya gastado -- el cartel dice la REGLA del circulo, no en que punto va el
		# mundo; eso lo cuenta la linea de encima de los botones (ver maestro_menu._texto_pity).
		var free: int = int(_ficha.get("gratis", 0))
		if free > 0:
			var txt: String = "La primera meditación es gratis" if free == 1 \
				else "Las %d primeras meditaciones son gratis" % free
			if int(_ficha.get("gratis_garantiza", -1)) >= 0:
				txt += ", y cae grimorio seguro"
			_linea(col, txt + ".", AMBAR, 13)
		_linea(col, "Solo %d meditaciones en todo el mundo." % cupo, GRIS, 13)
		var g: int = int(_ficha.get("cupo_garantiza", -1))
		if g >= 0:
			_linea(col, "La última garantiza un grimorio %s o mejor."
				% _nombre_rareza(g).to_lower(), GRIS, 13)
		var tope: int = int(_ficha.get("tope", -1))
		if tope >= 0:
			_linea(col, "Aquí no sale nada por encima de %s." % _nombre_rareza(tope).to_lower(),
				Color(0.45, 0.48, 0.56), 11)
		return
	# LOS ESCALONES SE RECORREN, de mejor a peor, para que añadir uno no pida tocar esta funcion.
	var pity: Dictionary = _ficha.get("pity", {})
	var rs: Array = pity.keys()
	rs.sort()
	rs.reverse()
	for i in rs.size():
		var r: int = int(rs[i])
		# El primero (el mejor) se lee entero; los de debajo abrevian, que si no son tres frases
		# calcadas una detras de otra.
		if i == 0:
			_linea(col, "Cada %d meditaciones, un grimorio %s." % [
				int(pity[r]), _nombre_rareza(r).to_lower()], GRIS, 13)
		else:
			_linea(col, "Cada %d, uno %s o mejor." % [int(pity[r]), _nombre_rareza(r).to_lower()],
				GRIS, 13)
	if not rs.is_empty():
		_linea(col, "Se cuentan tiradas: la suerte no retrasa el garantizado.",
			Color(0.45, 0.48, 0.56), 11)


func _linea(vb: BoxContainer, txt: String, col: Color, tam: int) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(340, 0)
	vb.add_child(l)


# --- EL ABANICO: los de la banda del garantizado ---
# En la referencia son las cartas que te llevas cada diez tiradas. Aqui son los EPICOS, que es lo
# que asegura el escalon de 50.
func _montar_abanico(padre: Control) -> void:
	var epicos: Array = _de_rareza(Upgrades.Rareza.EPICO, false)
	if epicos.is_empty():
		return
	var titulo := Label.new()
	titulo.text = "TAMBIÉN DESTACAN"
	titulo.position = Vector2(22, 232)   # (06/11) 18 px mas arriba, con las cartas: ver abajo
	titulo.add_theme_font_size_override("font_size", 11)
	titulo.add_theme_color_override("font_color", AMBAR)
	padre.add_child(titulo)

	# TRES COMO MUCHO: es un adorno que dice "de esta banda hay varios", no un catalogo. La lista
	# entera esta en el modal de detalles, que es donde se va a mirar.
	var cuantos: int = mini(3, epicos.size())
	# (06/11) 18 px mas arriba: las laterales, giradas, bajaban justo hasta el borde del lienzo (430) y con el marco de
	# pixel se salian por debajo (lo vio el jefe). Asi acaban a ~412, dentro del marco.
	var centro := Vector2(120, 332)
	for i in cuantos:
		var s: SpellData = epicos[i]
		var mini_c := Control.new()
		mini_c.custom_minimum_size = Vector2(MINI_ANCHO, MINI_ALTO)
		mini_c.size = Vector2(MINI_ANCHO, MINI_ALTO)
		mini_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# El pivote en el centro para que el giro las abra en abanico y no las mande de paseo.
		mini_c.pivot_offset = Vector2(MINI_ANCHO, MINI_ALTO) * 0.5
		var desvio: float = float(i) - float(cuantos - 1) * 0.5
		mini_c.position = centro + Vector2(desvio * 58.0, absf(desvio) * 10.0) \
			- Vector2(MINI_ANCHO, MINI_ALTO) * 0.5
		mini_c.rotation = desvio * MINI_GIRO
		padre.add_child(mini_c)
		mini_c.draw.connect(dibujar_tomo.bind(mini_c, Upgrades.rareza_color(int(s.rareza)), false, FAM_GRIMORIO,
			LibrosPixel.id_de_magia(s)))


# --- EL DESTACADO: la carta gorda y su nombre ---
func _montar_destacado(padre: Control) -> void:
	var s: SpellData = _mejor_del_pool()
	if s == null:
		return
	var col: Color = Upgrades.rareza_color(int(s.rareza))

	# LA CARTA, centro-derecha. Se colocan por ANCLA y no por posicion fija: el lienzo se estira con
	# la ventana (ver MenuScaffold y las unidades logicas), y con una x escrita a pelo la carta se
	# despegaba del resplandor del fondo en cuanto la ventana cambiaba de proporcion.
	var carta := Control.new()
	carta.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	carta.custom_minimum_size = Vector2(CARTA_ANCHO, CARTA_ALTO)
	carta.size = Vector2(CARTA_ANCHO, CARTA_ALTO)
	carta.offset_left = -CARTA_ANCHO - 90.0
	carta.offset_right = -90.0
	carta.offset_top = -CARTA_ALTO * 0.5
	carta.offset_bottom = CARTA_ALTO * 0.5
	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(carta)
	carta.draw.connect(dibujar_tomo.bind(carta, col, true, FAM_GRIMORIO, LibrosPixel.id_de_magia(s)))

	# EL NOMBRE Y LAS ESTRELLAS, A LA IZQUIERDA de la carta y no debajo: debajo hay que estrechar la
	# carta para que quepan las dos cosas, y la carta es lo que se ha venido a ver.
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	caja.offset_left = -CARTA_ANCHO - 400.0
	caja.offset_right = -CARTA_ANCHO - 110.0
	caja.offset_top = -40.0
	caja.offset_bottom = 40.0
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 4)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(caja)

	var nom := Label.new()
	nom.text = s.nombre
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nom.add_theme_font_size_override("font_size", 24)
	nom.add_theme_color_override("font_color", col)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(nom)

	# LAS ESTRELLAS sobre una banda oscura, como en la referencia. Cuentan desde 1 (comun = una),
	# asi que el mitico saca seis.
	var estrellas := Label.new()
	estrellas.text = "★".repeat(int(s.rareza) + 1)
	estrellas.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	estrellas.add_theme_font_size_override("font_size", 15)
	estrellas.add_theme_color_override("font_color", col)
	var banda := StyleBoxFlat.new()
	banda.bg_color = Color(0.04, 0.04, 0.06, 0.75)
	banda.set_corner_radius_all(4)
	banda.content_margin_left = 10
	banda.content_margin_right = 10
	banda.content_margin_top = 3
	banda.content_margin_bottom = 3
	estrellas.add_theme_stylebox_override("normal", banda)
	if HudEstilo.es_pixel():   # (06/11) la banda con marco fino de pixel
		var px_b: StyleBox = HudEstilo.marco_px(Color(0.04, 0.04, 0.06), false, col.darkened(0.3))
		px_b.content_margin_left = 10
		px_b.content_margin_right = 10
		estrellas.add_theme_stylebox_override("normal", px_b)
	caja.add_child(estrellas)

	var pie := Label.new()
	pie.text = _nombre_rareza(int(s.rareza)) + "  ·  lo más raro que puede caer"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pie.add_theme_font_size_override("font_size", 11)
	pie.add_theme_color_override("font_color", GRIS)
	caja.add_child(pie)


# --- EL DIBUJO DE UN TOMO ---
# Una carta con el tomo dentro. 'gordo' es la del destacado: lleva halo, doble marco y el canto de
# las hojas mas marcado. Las pequeñas del abanico van con lo justo, que a 92 px el detalle se
# convierte en suciedad.
# 'familia' dice QUE CLASE de libro es, y va aparte del color a proposito:
#   FAM_CURIOSIDAD (0) -> sin marca
#   FAM_SABIDURIA  (1) -> una chispa
#   FAM_GRIMORIO   (2) -> el rombo del emblema
# EL COLOR Y LAS ESTRELLAS DICEN LA RAREZA; LA MARCA DICE LA FAMILIA. Cuando las dos cosas iban por
# el color, un tomo de sabiduria (teal, vistoso) parecia mejor premio que un GRIMORIO comun (gris),
# y es al reves: cualquier grimorio vale mas que un tocho. Separandolas, el rombo dice "esto enseña
# un hechizo" aunque su gris sea el mas apagado de la escala.
const FAM_CURIOSIDAD := 0
const FAM_SABIDURIA := 1
const FAM_GRIMORIO := 2

# LA CARTA, EN PIXEL (09/12): el dibujo esta en carta_pixel.gd. 'tomo' (06/11): el tomo_id del libro; si tiene
# dibujo en pixel (libros_pixel.gd) la carta lleva ESE libro, si no, el tomo de la carta con la marca de su familia.
func dibujar_tomo(c: Control, col: Color, gordo: bool, familia: int = FAM_CURIOSIDAD,
		tomo: StringName = &"") -> void:
	CartaPixel.frente(c, col, gordo, familia, tomo)


# EL DORSO: IGUAL PARA TODAS, sin pista de la rareza (si no, el volteo no tendria gracia).
func dibujar_dorso(c: Control) -> void:
	CartaPixel.dorso(c)


func _mejor_del_pool() -> SpellData:
	var mejor: SpellData = null
	for s in _pool:
		if s == null:
			continue
		if mejor == null or int(s.rareza) > int(mejor.rareza):
			mejor = s
	return mejor


# Los de una rareza. Con 'exacta' en false coge los de esa banda Y LOS DE ARRIBA... salvo el
# destacado, que ya sale en grande y repetirlo en el abanico seria enseñar dos veces lo mismo.
func _de_rareza(minimo: int, exacta: bool) -> Array:
	var mejor: SpellData = _mejor_del_pool()
	var out: Array = []
	for s in _pool:
		if s == null or s == mejor:
			continue
		var r: int = int(s.rareza)
		if (r == minimo) if exacta else (r >= minimo):
			out.append(s)
	return out


func _color_destacado() -> Color:
	var s: SpellData = _mejor_del_pool()
	return Upgrades.rareza_color(int(s.rareza)) if s != null else AMBAR


func _nombre_rareza(r: int) -> String:
	var n := ["Común", "Poco común", "Raro", "Épico", "Legendario", "Mítico", "Obra maestra",
		"Prístino"]
	return n[r] if r >= 0 and r < n.size() else "?"
