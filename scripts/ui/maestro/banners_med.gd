# ============================================================
# LA MEDITACION: su capa, pestañas de banner, botones, precios, cupos, agotados y el pity
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const GachaBanner = preload("res://scripts/ui/gacha_banner.gd")
const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# LA CAPA DE LA MEDITACION, montada UNA VEZ. Lo que cambia en cada repintado son los textos de los
# botones y el cartel, no el andamio: remontarlo entero cortaria el revelado por la mitad.
func _montar_capa_med() -> void:
	if _menu._capa_med != null and is_instance_valid(_menu._capa_med):
		return
	_menu._capa_med = Control.new()
	_menu._capa_med.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu._capa_med.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu._root.add_child(_menu._capa_med)

	_menu._banner = GachaBanner.new()
	# El cartel se corre a la derecha lo que ocupa la columna abierta, mas un respiro. Se le da el
	# ancho de la ABIERTA aunque haya una estrecha delante: si el hueco cambiara al cambiar de
	# pestaña, el cartel entero bailaria de sitio en cada clic.
	_menu._banner.margen_izq = BANNER_ANCHO_SEL + 16
	_menu._banner.montar(_menu._capa_med)
	_montar_pestanas_banner()

	# LOS RETRATOS, arriba: quien medita. Se monta una fila PROPIA en vez de reaprovechar la del
	# esqueleto porque aquella vive dentro del split, que aqui va escondido.
	_fila_retratos_med = MenuScaffold._TRetratosMenu.fila_retratos(_caja_arriba_med())

	# LA BOTONERA DE ABAJO. Los de tirar a la derecha y los detalles a la izquierda, anclados al
	# fondo de la pantalla: es el sitio del molde y ademas es donde llega el pulgar en movil.
	var pie := HBoxContainer.new()
	pie.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pie.offset_left = 24
	pie.offset_right = -24
	pie.offset_top = -66
	pie.offset_bottom = -18
	pie.add_theme_constant_override("separation", 10)
	# POR ENCIMA DE LOS MUÑECOS de los retratos, igual que el cartel (ver gacha_banner.montar).
	pie.z_index = 2600
	_menu._capa_med.add_child(pie)

	_bt_detalles = MenuScaffold._TPiezasMenu.boton(pie, "Ver detalles", _menu.detalles_med._abrir_detalles)
	_bt_detalles.custom_minimum_size = Vector2(180, 46)
	var empuja := Control.new()
	empuja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(empuja)
	# LA CUENTA DEL GARANTIZADO, pegada a los botones y alineada con ellos en vertical.
	_lbl_pity = Label.new()
	_lbl_pity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_pity.add_theme_font_size_override("font_size", 12)
	_lbl_pity.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
	pie.add_child(_lbl_pity)
	_bt_x1 = MenuScaffold._TPiezasMenu.boton(pie, "", _menu.meditar._meditar_x1)
	_bt_x1.custom_minimum_size = Vector2(250, 46)
	_bt_x10 = MenuScaffold._TPiezasMenu.boton(pie, "", _menu.meditar._meditar_x10)
	_bt_x10.custom_minimum_size = Vector2(290, 46)


var _fila_retratos_med: HBoxContainer = null
var _bt_detalles: Button = null
var _bt_x1: Button = null
var _bt_x10: Button = null
var _lbl_pity: Label = null


# ------------------------------------------------------------
#  LA COLUMNA DE BANNERS
#
#  Molde de Reverse: 1999 y de Honkai: Star Rail, que hacen lo mismo -- una columna de pestañas
#  pegada al borde izquierdo, una por banner. Las dos reglas que comparten son las que importan:
#
#    1) LA ACTIVA SE ENSANCHA Y SE ILUMINA; las demas quedan estrechas y apagadas. EL ANCHO es lo
#       que dice cual esta abierta. Un borde de color no basta: se pierde entre el cartel, que ya va
#       lleno de color.
#    2) SOLO LA ACTIVA LLEVA EL NOMBRE ESCRITO. Las demas son la miniatura sola. Es lo que evita
#       que la columna sea tres parrafos.
#
#  Y de Reverse se coge ademas la ETIQUETA de arriba, que aqui distingue de un vistazo el de novato
#  de los dos grandes.
#
#  VA EN EL HUECO DE EN MEDIO: los retratos estan anclados arriba (104-198) y la botonera abajo, asi
#  que la columna no pelea con nadie. Y el cartel se corre a la derecha para dejarle sitio (ver
#  GachaBanner.margen_izq): montarsela encima taparia justo el abanico de destacados.
# ------------------------------------------------------------

const BANNER_ANCHO := 96      # la que no esta abierta
const BANNER_ANCHO_SEL := 150 # la abierta
const BANNER_ALTO := 64

var _col_banners: VBoxContainer = null
var _pest_banner: Array = []


func _montar_pestanas_banner() -> void:
	_col_banners = VBoxContainer.new()
	# Anclada a la IZQUIERDA y centrada en vertical: entre los retratos (que acaban en 198) y la
	# botonera (que empieza en -66) hay sitio de sobra para tres de 64.
	_col_banners.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_col_banners.offset_left = 24
	_col_banners.offset_top = -float(Game.gacha.BANNERS.size()) * (BANNER_ALTO + 10) * 0.5
	_col_banners.add_theme_constant_override("separation", 10)
	# Igual que el cartel y la botonera: por encima de los muñecos de los retratos, que dibujan con z
	# ABSOLUTO y se colarian por delante. 2700 para quedar sobre el cartel (2500), que si no le pisa
	# el borde a la pestaña abierta, que es justo lo que dice cual esta abierta.
	_col_banners.z_index = 2700
	_menu._capa_med.add_child(_col_banners)
	_pest_banner.clear()
	for i in Game.gacha.BANNERS.size():
		var bt := Button.new()
		bt.flat = true
		bt.custom_minimum_size = Vector2(BANNER_ANCHO, BANNER_ALTO)
		bt.focus_mode = Control.FOCUS_NONE
		# El dibujo va en un hijo que ocupa el boton entero: asi el que recibe el clic sigue siendo el
		# Button (con su zona tactil), y el que pinta no tiene que saber nada de pulsaciones.
		var lienzo := Control.new()
		lienzo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bt.add_child(lienzo)
		var idx: int = i
		lienzo.draw.connect(func() -> void: _dibujar_pestana(lienzo, idx))
		bt.pressed.connect(func() -> void: _pick_banner(idx))
		_col_banners.add_child(bt)
		_pest_banner.append(bt)


func _pick_banner(i: int) -> void:
	if i == _menu._banner_idx:
		return
	_menu._banner_idx = i
	# El REVELADO de la tanda anterior se tira: eran cartas de OTRO banner, y dejarlas puestas al
	# cambiar de pestaña haria creer que han salido de este.
	_menu.resumen_res._revelado.clear()
	_menu._rebuild()


# El tamaño y el apagado de cada pestaña. Va aqui y no en el montaje porque cambia con la que este
# abierta, y el montaje se hace UNA vez (ver _montar_capa_med).
func _pintar_pestanas_banner() -> void:
	var vis: int = 0
	for i in _pest_banner.size():
		var bt: Button = _pest_banner[i]
		# LA GASTADA NI SE PINTA. Se esconde en vez de sacarla del arbol porque el VBox no le guarda
		# sitio a un hijo invisible, asi que la columna se cierra sola, y porque _pest_banner sigue
		# indexado por el numero de banner: sacar una desalinearia la lista con Game.gacha.BANNERS.
		bt.visible = not _banner_agotado(i)
		if bt.visible:
			vis += 1
		var sel: bool = i == _menu._banner_idx
		bt.custom_minimum_size = Vector2(BANNER_ANCHO_SEL if sel else BANNER_ANCHO, BANNER_ALTO)
		# LA APAGADA, a media luz. Se escribe en cada repintado a proposito: el modulate de esta casa
		# se lo reescriben otros por debajo, y fijarlo solo al montar no aguanta.
		bt.modulate = Color(1, 1, 1, 1.0 if sel else 0.55)
		if bt.get_child_count() > 0:
			(bt.get_child(0) as Control).queue_redraw()
	# LA COLUMNA SE RECENTRA CON LAS QUE QUEDAN. El offset del montaje esta calculado para las tres, y
	# al irse la de novato la columna se quedaba colgando hacia arriba, descuadrada con el cartel: el
	# hueco de la que falta seguia ahi abajo aunque la pestaña ya no estuviera.
	_col_banners.offset_top = -float(maxi(1, vis)) * float(BANNER_ALTO + 10) * 0.5


# UNA PESTAÑA. La miniatura es EL MISMO DIBUJO del cartel a escala (GachaBanner.dibujar_tomo), asi
# que un banner nuevo no necesita arte: su tomo sale de lo mejor que puede caer en el, igual que el
# destacado grande. El color dice la rareza de ese destacado.
func _dibujar_pestana(c: Control, i: int) -> void:
	var sel: bool = i == _menu._banner_idx
	var b: Dictionary = Game.gacha.banner(i)
	var pool: Array = Game.gacha.pool_banner(_menu.biblioteca_med._todos_los_grimorios(), i)
	var mejor: SpellData = null
	for s in pool:
		if s != null and (mejor == null or int(s.rareza) > int(mejor.rareza)):
			mejor = s
	var col: Color = Upgrades.rareza_color(int(mejor.rareza)) if mejor != null else Mod._TBibliotecaMed.GRIS
	var w: float = c.size.x
	var h: float = c.size.y

	# EL FONDO de la pestaña, con el tinte de su rareza. La abierta lleva marco claro y la cerrada uno
	# apenas visible: es el segundo aviso de cual esta abierta, detras del ancho.
	var fondo_p := Color(col.r * 0.14 + 0.05, col.g * 0.14 + 0.05, col.b * 0.14 + 0.07, 1.0)
	if HudEstilo.es_pixel():
		# (06/11) marco de pixel del color de su rareza; la abierta, mas claro.
		c.draw_style_box(HudEstilo.marco_px(fondo_p, false, col.lightened(0.25) if sel else col.darkened(0.45)),
			Rect2(Vector2.ZERO, Vector2(w, h)))
	else:
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), fondo_p, true)
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)),
			Color(1, 1, 1, 0.75) if sel else Color(1, 1, 1, 0.12), false, 2.0 if sel else 1.0)

	# EL TOMO, a la izquierda y siempre del mismo tamaño: lo que cambia entre abierta y cerrada es el
	# hueco de al lado (donde cabe el nombre), no la miniatura.
	var tomo_r := Rect2(Vector2(8, (h - 40) * 0.5), Vector2(30, 40))
	c.draw_rect(tomo_r, Color(col.r * 0.2 + 0.06, col.g * 0.2 + 0.06, col.b * 0.2 + 0.08, 1.0), true)
	for k in 8:
		var t: float = float(k) / 8.0
		c.draw_rect(Rect2(tomo_r.position + Vector2(0, tomo_r.size.y * t),
			Vector2(tomo_r.size.x, tomo_r.size.y / 8.0 + 1.0)),
			Color(col.r, col.g, col.b, 0.16 * (1.0 - t)), true)
	c.draw_rect(tomo_r, Color(col.r, col.g, col.b, 0.85), false, 1.0)

	# LA MARCA DE LA PORTADA, UNA POR FAMILIA. Y esto NO es adorno: el color dice la rareza, y los dos
	# circulos grandes tienen los dos un mitico -- o sea el MISMO color y, con un rombo para todos, el
	# mismo dibujo. Quedaban distinguibles solo leyendo la etiqueta, y en esta casa lo que se lee de un
	# vistazo manda. Cada uno lleva ahora la marca de lo que reparte.
	var cen: Vector2 = tomo_r.position + tomo_r.size * 0.5
	var tinta := Color(col.r, col.g, col.b, 0.9)
	match _etiqueta_banner(i):
		"ATAQUE":
			# UNA RAFAGA: cuatro puntas largas y cuatro cortas, que es lo que se lee como "esto pega".
			for k in 8:
				var ang: float = TAU * float(k) / 8.0
				var largo: float = 8.0 if k % 2 == 0 else 4.5
				var dir := Vector2(cos(ang), sin(ang))
				var perp := Vector2(-dir.y, dir.x) * 1.6
				c.draw_colored_polygon(PackedVector2Array([
					cen + perp, cen - perp, cen + dir * largo]), tinta)
		"IMBUICIÓN":
			# EL ROMBO ATRAVESADO POR UN FILO: la imbuicion no es un golpe, es algo que se le pone
			# encima a lo que ya tienes. Por eso la hoja va CRUZADA sobre la marca y no en su sitio.
			c.draw_colored_polygon(PackedVector2Array([
				cen + Vector2(0, -7), cen + Vector2(5, 0), cen + Vector2(0, 7),
				cen + Vector2(-5, 0)]), Color(tinta.r, tinta.g, tinta.b, 0.45))
			c.draw_line(cen + Vector2(-8, 6), cen + Vector2(8, -6), tinta, 2.0)
			c.draw_colored_polygon(PackedVector2Array([
				cen + Vector2(8, -6), cen + Vector2(3.5, -6.5), cen + Vector2(6.5, -2.5)]), tinta)
		_:
			# EL NOVATO: el rombo pelado de los grimorios, sin nada encima. Es el de entrada.
			c.draw_colored_polygon(PackedVector2Array([
				cen + Vector2(0, -6), cen + Vector2(5, 0), cen + Vector2(0, 6),
				cen + Vector2(-5, 0)]), tinta)

	# LA ETIQUETA de familia, arriba del todo y en pequeño. Es lo que separa de un vistazo el de
	# novato de los dos grandes, que es la unica distincion que cambia lo que haces.
	# La fuente se le pide AL CONTROL que dibuja y no a self: este menu es un CanvasLayer, y un
	# CanvasLayer no tiene tema del que sacarla.
	var fnt: Font = c.get_theme_default_font()
	var etq: String = _etiqueta_banner(i)
	if etq != "":
		c.draw_string(fnt, Vector2(44, 16), etq, HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
			Color(col.r, col.g, col.b, 0.95))

	# EL NOMBRE, SOLO EN LA ABIERTA. En las cerradas no cabe y ademas no hace falta: tres nombres
	# apilados son un parrafo, y lo que se lee de una cerrada es su color y su etiqueta.
	if sel:
		var nom: String = String(b.get("nombre", ""))
		# En dos lineas partiendo por el ultimo espacio que quepa: "La hora del eclipse" en una
		# sola linea a 10 px se sale de los 150 de ancho.
		var corte: int = nom.rfind(" ")
		var l1: String = nom.substr(0, corte) if corte > 8 else nom
		var l2: String = nom.substr(corte + 1) if corte > 8 else ""
		c.draw_string(fnt, Vector2(44, 36), l1, HORIZONTAL_ALIGNMENT_LEFT, w - 50, 10, Mod.AMBAR)
		if l2 != "":
			c.draw_string(fnt, Vector2(44, 50), l2, HORIZONTAL_ALIGNMENT_LEFT, w - 50, 10, Mod.AMBAR)


# Lo que dice la etiqueta de arriba de cada pestaña. Se DERIVA de la ficha del banner y no se escribe
# a mano: el de cupo se llama por su cupo, y los demas por su tema.
func _etiqueta_banner(i: int) -> String:
	var b: Dictionary = Game.gacha.banner(i)
	if int(b.get("cupo", 0)) > 0:
		return "NOVATO"
	var q = b.get("imbuiciones", null)
	if q == null:
		return ""
	return "IMBUICIÓN" if bool(q) else "ATAQUE"


# La franja de arriba donde van los retratos, por debajo de la barra de pestañas del esqueleto.
func _caja_arriba_med() -> VBoxContainer:
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_TOP_WIDE)
	caja.offset_left = 24
	caja.offset_right = -24
	# 104 y no 84: ahi arriba esta la linea de aviso del esqueleto ("Sedaki medita"), y con los
	# retratos a 84 el texto salia cortado por las cabezas.
	caja.offset_top = 104
	caja.offset_bottom = 198
	_menu._capa_med.add_child(caja)
	return caja


# Lo que cambia en cada repintado: el precio, si llega el dinero, y a quien se le pinta el retrato
# marcado. El andamio de _montar_capa_med se queda quieto.
func _refrescar_botones_med() -> void:
	MenuScaffold._TRetratosMenu.retratos(_fila_retratos_med, _menu._gente(), _menu._pj_sel, Game.party.size(), _menu._pick_persona)
	_lbl_pity.text = _texto_pity(_menu._pj())
	_pintar_pestanas_banner()
	var b: Dictionary = Game.gacha.banner(_menu._banner_idx)
	# CON CUPO AGOTADO se apagan los dos botones, y esa es la unica razon por la que el x10 se apaga:
	# mientras quede aunque sea UNA tirada sigue encendido, porque el x10 con cupo corto tira lo que
	# queda y cobra por ello. Apagarlo al bajar de diez dejaba el final del cupo inalcanzable salvo de
	# una en una.
	var quedan: int = _quedan_del_cupo()
	var agotado: bool = quedan == 0
	# LOS PRECIOS SALEN DE Game.gacha.gacha_precio_tanda, no de multiplicar aqui: es la MISMA cuenta con la
	# que se cobra unas lineas mas abajo, asi que el boton no puede prometer un precio y la caja
	# aplicar otro. Y es lo que hace que la tirada de bienvenida se lea "Gratis" sin un if de pantalla.
	var ya: int = Net.hogar.tiradas_novato_visibles()
	var c1: int = Game.gacha.gacha_precio_tanda(_menu._banner_idx, ya, 1)
	_bt_x1.text = "Meditar ×1      %s" % _precio_txt(c1)
	_bt_x1.disabled = agotado or not Game.tienda.puede_pagar(c1)
	# Con menos de 10 de cupo, el boton dice lo que va a pasar de verdad: cuantas van a caer y cuanto
	# cuestan. Un boton que promete diez y da tres es la clase de mentira que no se perdona en un gacha.
	var n10: int = quedan if quedan > 0 and quedan < 10 else 10
	var c10: int = Game.gacha.gacha_precio_tanda(_menu._banner_idx, ya, n10)
	if n10 != 10:
		_bt_x10.text = "Meditar ×%d      %s" % [n10, _precio_txt(c10)]
		_bt_x10.disabled = not Game.tienda.puede_pagar(c10)
	else:
		# LA COLETILLA DICE POR QUE ESE PRECIO, y manda la gratis sobre el descuento del pack. Con una
		# gratis dentro se cobran nueve SUELTAS y el pack no se aplica -- da la casualidad de que en el
		# novato las nueve sueltas valen lo mismo que el pack (4.500), asi que decir "pagas 9" ahi seria
		# cierto en monedas y falso en el motivo, y ademas se callaria justo el gancho.
		var gratis: int = Game.gacha.gacha_gratis_en_tanda(_menu._banner_idx, ya, n10)
		var coletilla: String = ""
		if gratis > 0:
			coletilla = "  (%s gratis)" % ("1" if gratis == 1 else str(gratis))
		elif c10 == int(b["precio_x10"]):
			coletilla = "  (pagas %d)" % roundi(float(b["precio_x10"]) / maxf(1.0, float(b["precio"])))
		_bt_x10.text = "Meditar ×10     %s%s" % [_precio_txt(c10), coletilla]
		_bt_x10.disabled = agotado or not Game.tienda.puede_pagar(c10)


# Un precio para un boton. Cero no se escribe "0 monedas": se escribe GRATIS, que es lo que hace que
# la tirada de bienvenida se vea desde la otra punta de la pantalla.
func _precio_txt(c: int) -> String:
	return "Gratis" if c <= 0 else _menu.detalles_med._con_puntos(c)


# CUANTAS TIRADAS QUEDAN del cupo de este banner, o -1 si no tiene tope. Se lee de Net y NUNCA de
# Game.tiradas_novato: en un mundo compartido el cupo es el del host (ver Net.hogar.tiradas_novato_visibles).
func _quedan_del_cupo() -> int:
	return _quedan_del_cupo_de(_menu._banner_idx)


func _quedan_del_cupo_de(i: int) -> int:
	var cupo: int = int(Game.gacha.banner(i).get("cupo", 0))
	if cupo <= 0:
		return -1
	return maxi(0, cupo - Net.hogar.tiradas_novato_visibles())


# UN BANNER GASTADO SE BORRA DE LA COLUMNA. No se deja apagado ni con un cartel de "agotado": el de
# novato es un banner de TEMPORADA -- 30 tiradas y se acabo para todo el mundo --, y una pestaña que
# ya no se puede pulsar es sitio robado a las dos que si. Ademas asi la columna cuenta sola la
# historia del mundo: se entra con tres circulos y se acaba con dos.
#
# ES DEL MUNDO, no del personaje: se mira por Net (ver _quedan_del_cupo_de), asi que en un mundo
# compartido desaparece para todos a la vez, tambien para el que no tiro ninguna.
func _banner_agotado(i: int) -> bool:
	return _quedan_del_cupo_de(i) == 0


# CUANTO FALTA PARA CADA GARANTIZADO, en UNA linea encima de los botones de tirar. Es la unica
# informacion que cambia lo que haces ahora mismo ("me quedan tres, tiro"), asi que va pegada al
# boton y no en el cartel: en el cartel esta la REGLA, que se lee una vez, y aqui la CUENTA, que se
# mira en cada tirada.
#
# LOS NUMEROS SALEN DE Game.gacha.gacha_pity_restante, NO de restar aqui: si esta pantalla hiciera su
# propia cuenta, el dia que el pity cambie de escalones diria una cosa y el sorteo haria otra, y el
# jugador se fiaria de la pantalla.
func _texto_pity(pj: PersonajeData) -> String:
	# EL DE CUPO NO TIENE PITY, tiene un FINAL: lo que hay que saber ahi no es cuanto falta para el
	# siguiente garantizado sino cuantas tiradas le quedan al mundo, que es lo que decide si tiras hoy.
	var quedan: int = _quedan_del_cupo()
	if quedan >= 0:
		var cupo: int = int(Game.gacha.banner(_menu._banner_idx).get("cupo", 0))
		if quedan == 0:
			return "Agotado:  las %d tiradas de este mundo ya se han gastado" % cupo
		# LA GRATIS MANDA SOBRE TODO LO DEMAS mientras quede: es lo que decide si tiras AHORA, que es
		# para lo que esta esta linea. La cuenta del cupo sigue estando en el cartel.
		var free: int = Game.gacha.gacha_gratis_en_tanda(_menu._banner_idx, Net.hogar.tiradas_novato_visibles(), 10)
		if free > 0:
			var seguro: bool = int(Game.gacha.banner(_menu._banner_idx).get("gratis_garantiza", -1)) >= 0
			if free == 1:
				return "La primera tirada es gratis%s" % ("  ·  y asegura grimorio" if seguro else "")
			return "Las %d primeras tiradas son gratis%s" % [
				free, "  ·  y aseguran grimorio" if seguro else ""]
		var g: int = int(Game.gacha.banner(_menu._banner_idx).get("cupo_garantiza", -1))
		var txt: String = "Quedan %d de %d tiradas en este mundo" % [quedan, cupo]
		if g >= 0:
			txt += "   ·   la última garantiza %s" % _menu.biblioteca_med._nombre_rareza(g).to_lower()
		return txt
	# LOS ESCALONES SE RECORREN, no se escriben: el dia que un banner tenga otros, esta linea los dice
	# sin tocarla. Antes estaban los dos a mano ("épico ... legendario ...") y al entrar el tercero la
	# pantalla se habria callado el del mítico sin que saltara nada.
	var falta: Dictionary = Game.gacha.gacha_pity_restante(pj, _menu._banner_idx)
	var partes: PackedStringArray = []
	for r in Game.gacha._pity_por_rareza(Game.gacha.banner(_menu._banner_idx).get("pity", {})):
		partes.append("%s %s" % [_menu.biblioteca_med._nombre_rareza(int(r)).to_lower(), _menu.meditar._cuantas(int(falta[r]))])
	if partes.is_empty():
		return ""
	return "Garantizado:  %s" % "   ·   ".join(partes)
