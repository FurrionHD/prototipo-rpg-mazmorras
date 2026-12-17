# ============================================================
# LA LIBRETA EN PERGAMINO Y PIXEL ART (08/12, el jefe: "hazlo mas pixel art"; "en plan pergamino mola de pelotas"; "lo
# de la izquierda que muestra los pisos tambien con ese estilo, para que sea god del todo"; "si paso por encima, que me
# diga que es cada cosa, en un tooltip"). Lo que pinta map_menu.gd con este estilo:
#   - el FONDO y el TITULO,
#   - las TARJETAS de la tira de pisos (papel; la que miras, papel claro; donde estas, con su marca),
#   - las MARCAS del plano en pixel art (a la escala del plano: mapa_plano.K px por celda) con su raya de tinta,
#   - el TOOLTIP: que es lo que tienes debajo del raton (el material, la escalera, la salida, el lago).
# Sin rotulos de texto encima del plano: lo que es cada cosa lo dice el tooltip.
# (tema de map_menu.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TPlano := preload("res://scripts/ui/mapa_plano.gd")
const PAPEL: Color = Color(0.74, 0.65, 0.49)
const PAPEL_CLARO: Color = Color(0.87, 0.80, 0.64)
const FONDO: Color = Color(0.40, 0.31, 0.21)          # la mesa de debajo del pergamino
const TINTA: Color = Color(0.24, 0.16, 0.09)
const TINTA_SUAVE: Color = Color(0.48, 0.37, 0.24)
const ROJO: Color = Color(0.62, 0.16, 0.10)           # la marca de "estas aqui" en la tira (tinta roja)
const SUBE: Color = Color(0.42, 0.62, 0.26)
const BAJA: Color = Color(0.16, 0.48, 0.62)
const PUEBLO: Color = Color(0.86, 0.62, 0.18)

# Los dibujos de las marcas, en px del plano (5x5; '#' = color, '.' = tinta del contorno, ' ' = nada)
const GLIFOS := {
	"veta": [" .#. ", ".###.", "#####", ".###.", " .#. "],
	"planta": [" # # ", "#.#.#", " ### ", "  #  ", " ... "],
	"madera": [" ### ", "#####", " ### ", "  #  ", " .#. "],
	"sal": ["  #  ", " ### ", " ### ", "#####", "....."],
	"huerto": ["     ", "# # #", "#####", "#####", "....."],
	"punto": ["     ", " ### ", " ### ", " ### ", "     "],
	"sube": ["    #", "   ##", "  ###", " ####", "#####"],
	"baja": ["#####", "#### ", "###  ", "##   ", "#    "],
	"pueblo": ["  #  ", " ### ", "#####", " #.# ", " #.# "],
}


# (08/12, el jefe: "que parezca un pergamino en los bordes; las zonas marrones de los lados y arriba no me terminan de
# molar") EL FONDO ES UNA HOJA DE PERGAMINO a pantalla completa: borde roto e irregular, una franja quemada y el papel
# oscureciendose hacia los bordes a ESCALONES (pixel art, sin degradado). Fuera de la hoja, casi negro.
const PIXEL_HOJA := 4   # px de pantalla por pixel de la hoja
const QUEMADO: Color = Color(0.30, 0.18, 0.08)
const PAPEL_VIEJO: Color = Color(0.64, 0.53, 0.36)
const PAPEL_MEDIO: Color = Color(0.69, 0.59, 0.42)


static func fondo(sb_rect: ColorRect) -> TextureRect:
	sb_rect.color = Color(0.06, 0.05, 0.04)
	var hoja := TextureRect.new()
	hoja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hoja.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hoja.stretch_mode = TextureRect.STRETCH_SCALE
	sb_rect.get_parent().add_child(hoja)
	return hoja


# Rehace la hoja si la pantalla ha cambiado de tamaño (se llama al abrir el mapa).
static func poner_hoja(hoja: TextureRect) -> void:
	var tam: Vector2 = hoja.get_viewport_rect().size
	var w: int = maxi(8, ceili(tam.x / PIXEL_HOJA))
	var h: int = maxi(8, ceili(tam.y / PIXEL_HOJA))
	if hoja.texture != null and hoja.texture.get_size() == Vector2(w, h):
		return
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 1207
	ruido.frequency = 0.08
	var lejos: float = float(mini(w, h)) * 0.22
	for y in h:
		for x in w:
			var d: float = float(mini(mini(x, y), mini(w - 1 - x, h - 1 - y)))
			var borde: float = 2.5 + (ruido.get_noise_2d(x, y) * 0.5 + 0.5) * 4.0   # el borde roto
			if d < borde:
				continue   # fuera de la hoja
			var col: Color = PAPEL
			# las bandas que oscurecen hacia el borde, onduladas (si no, salian rectangulos rectos)
			var dentro: float = d - borde + ruido.get_noise_2d(x * 0.9 + 77.0, y * 0.9) * lejos * 0.35
			if d - borde < 1.0:
				col = QUEMADO
			elif d - borde < 2.0:
				col = PAPEL_VIEJO.darkened(0.15)
			elif dentro < 2.0 + lejos * 0.25:
				col = PAPEL_VIEJO
			elif dentro < 2.0 + lejos * 0.6:
				col = PAPEL_MEDIO
			# alguna mancha y mota, como un papel viejo
			var m: float = ruido.get_noise_2d(x * 0.6 + 300.0, y * 0.6)
			if m > 0.55:
				col = col.darkened(0.06)
			if _TPlano._ruido(x, y) > 0.992:
				col = TINTA_SUAVE
			img.set_pixel(x, y, col)
	hoja.texture = ImageTexture.create_from_image(img)


static func titulo(lbl: Label) -> void:
	lbl.add_theme_color_override("font_color", TINTA)


# La tarjeta de un piso en la tira: un trozo de papel con su raya de tinta, en escalones de pixel (sin esquinas redondas).
static func tarjeta(c: Control, piso: int, aqui: bool, mirando: bool, con_mapa: bool) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	var px: float = 3.0
	c.draw_rect(r, TINTA)
	c.draw_rect(r.grow(-px), PAPEL_CLARO if mirando else PAPEL)
	# las esquinas "comidas" (un pixel gordo de mesa en cada una): pixel art, no redondeo
	for e in [r.position, Vector2(r.end.x - px, r.position.y), Vector2(r.position.x, r.end.y - px), r.end - Vector2(px, px)]:
		c.draw_rect(Rect2(e, Vector2(px, px)), FONDO)
	if aqui:   # donde ESTAS: el borde de dentro en tinta roja
		c.draw_rect(r.grow(-px * 2.0), ROJO, false, px)
	var font: Font = ThemeDB.fallback_font
	var tinta: Color = TINTA if con_mapa else TINTA_SUAVE
	c.draw_string(font, Vector2(14.0, 34.0), "P %d" % piso, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tinta)
	if aqui:
		c.draw_string(font, Vector2(14.0, 54.0), "AQUÍ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ROJO)
	elif not con_mapa:
		c.draw_string(font, Vector2(14.0, 54.0), "sin mapa", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TINTA_SUAVE)


# Una marca en pixel art centrada en la celda. 'glifo' de GLIFOS; el tamaño del pixel es el del plano.
static func marca(lienzo: CanvasItem, offset: Vector2, celda_px: float, celda: Vector2i, color: Color, glifo: String,
		apagada: bool = false) -> void:
	var filas: Array = GLIFOS.get(glifo, GLIFOS["punto"])
	var px: float = maxf(2.0, round(celda_px / float(_TPlano.K)))
	var centro: Vector2 = offset + (Vector2(celda) + Vector2(0.5, 0.5)) * celda_px
	var esquina: Vector2 = (centro - Vector2(2.5, 2.5) * px).round()
	var col: Color = color if not apagada else color.lerp(TINTA_SUAVE, 0.65)
	# el contorno de tinta: cada pixel de color, rodeado
	for y in 5:
		for x in 5:
			if String(filas[y])[x] == "#":
				for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
					lienzo.draw_rect(Rect2(esquina + (Vector2(x, y) + d) * px, Vector2(px, px)), TINTA)
	for y in 5:
		for x in 5:
			var ch: String = String(filas[y])[x]
			if ch == "#":
				lienzo.draw_rect(Rect2(esquina + Vector2(x, y) * px, Vector2(px, px)), col)
			elif ch == ".":
				lienzo.draw_rect(Rect2(esquina + Vector2(x, y) * px, Vector2(px, px)), TINTA)


# Que glifo va con cada tipo de nodo (ResourceNode.Tipo: 0 veta, 1 planta, 2 madera, 3 sal, 4 huerto, 5 carbon).
static func glifo_de(tipo: int) -> String:
	match tipo:
		0, 5: return "veta"
		1: return "planta"
		2: return "madera"
		3: return "sal"
		4: return "huerto"
	return "punto"


# El color de la marca, por TIPO (17/12): el del material concreto chivaba cual era.
static func color_de_tipo(tipo: int) -> Color:
	match tipo:
		0: return Color(0.80, 0.46, 0.24)
		1: return Color(0.40, 0.60, 0.28)
		2: return Color(0.50, 0.34, 0.19)
		3: return Color(0.90, 0.88, 0.82)
		4: return Color(0.80, 0.66, 0.24)
		5: return Color(0.26, 0.25, 0.28)
	return TINTA_SUAVE


# EL TOOLTIP: un trozo de papel con el texto, junto al raton. Se crea una vez y se mueve/oculta.
static func crear_tooltip(padre: Control) -> Label:
	var l := Label.new()
	l.visible = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", TINTA)
	l.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPEL_CLARO
	sb.border_color = TINTA
	sb.set_border_width_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	l.add_theme_stylebox_override("normal", sb)
	padre.add_child(l)
	return l


# Lo que hay bajo el raton entre 'hits' ([{pos, r, texto}]); se queda con el mas cercano.
static func mostrar(tip: Label, hits: Array, raton: Vector2) -> void:
	var mejor: Dictionary = {}
	var mejor_d: float = INF
	for h in hits:
		var d: float = raton.distance_to(h["pos"])
		if d <= float(h["r"]) and d < mejor_d:
			mejor_d = d
			mejor = h
	if mejor.is_empty():
		tip.visible = false
		return
	tip.text = String(mejor["texto"])
	tip.reset_size()
	tip.visible = true
	var vp: Vector2 = tip.get_viewport_rect().size
	var p: Vector2 = raton + Vector2(18.0, 12.0)
	p.x = minf(p.x, vp.x - tip.size.x - 8.0)
	p.y = minf(p.y, vp.y - tip.size.y - 8.0)
	tip.position = p


# LA ✕ DE CERRAR, de tinta sobre el pergamino (08/12, el jefe: "que se integre con el pergamino"): dos trazos en pixel
# art, sin caja; al pasar el raton se pone en tinta roja. Se pulsa al soltar (como las tarjetas).
static func boton_cerrar(al_pulsar: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(56, 56)
	c.size = Vector2(56, 56)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.set_meta("encima", false)
	c.draw.connect(func() -> void:
		var col: Color = ROJO if bool(c.get_meta("encima")) else TINTA
		var px: float = 4.0
		var n: int = 9
		var o: Vector2 = (c.size - Vector2(n, n) * px) * 0.5
		for i in n:
			for g in [0, 1]:   # el trazo, de dos pixeles de grueso (y algo irregular, como a pluma)
				if i == 0 and g == 1 or i == n - 1 and g == 0:
					continue
				c.draw_rect(Rect2(o + Vector2(i + g, i) * px, Vector2(px, px)), col)
				c.draw_rect(Rect2(o + Vector2(n - 1 - i - g, i) * px, Vector2(px, px)), col)
	)
	c.mouse_entered.connect(func() -> void:
		c.set_meta("encima", true)
		c.queue_redraw())
	c.mouse_exited.connect(func() -> void:
		c.set_meta("encima", false)
		c.queue_redraw())
	c.gui_input.connect(func(ev: InputEvent) -> void:
		var suelta: bool = (ev is InputEventScreenTouch and not (ev as InputEventScreenTouch).pressed) 			or (ev is InputEventMouseButton and not (ev as InputEventMouseButton).pressed 				and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
		if suelta:
			al_pulsar.call())
	return c


# La barra de la tira de pisos en tinta y papel (la de serie es oscura).
static func estilo_barra(scroll: ScrollContainer) -> void:
	var barra: VScrollBar = scroll.get_v_scroll_bar()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = PAPEL_VIEJO
	fondo.content_margin_left = 6
	fondo.content_margin_right = 6
	var asa := StyleBoxFlat.new()
	asa.bg_color = TINTA_SUAVE
	var asa_encima := StyleBoxFlat.new()
	asa_encima.bg_color = TINTA
	barra.add_theme_stylebox_override("scroll", fondo)
	barra.add_theme_stylebox_override("grabber", asa)
	barra.add_theme_stylebox_override("grabber_highlight", asa_encima)
	barra.add_theme_stylebox_override("grabber_pressed", asa_encima)


# (08/12, el jefe: "en el mapa pone recolectable en vez del tipo") lo que es, si la libreta (vieja) no trae el nombre
static func nombre_de_tipo(tipo: int) -> String:
	match tipo:
		0: return "Veta de mineral"
		1: return "Planta"
		2: return "Madera"
		3: return "Sal"
		4: return "Cultivo silvestre"
		5: return "Veta de carbón"
	return "Recolectable"
