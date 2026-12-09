# ============================================================
#  carta_pixel.gd  --  LAS CARTAS DE LA MEDITACION EN PIXEL ART (09/12, el jefe: "lo de dentro, los libros, en estilo
#  pixel art tambien"). Las de antes (en vector: franjas, marco a 2 px, halo de rectangulos) estan en git.
#
#  La carta es un dibujo de CW x CH px de arte, ampliado por un ENTERO al tamaño del Control que la pinta:
#    FRENTE  cuerpo oscuro teñido de la rareza que aclara a escalones hacia arriba, marco de tres tonos del color
#            (brillo_pixel.rampa), filete por dentro y, en las gordas (epico+), un halo de pixeles por fuera, a
#            escalones y con tramado. Encima, el LIBRO: el de libros_pixel si tiene; si no, el tomo de la carta
#            (con su rombo si es grimorio; con una chispa si es de sabiduria).
#    DORSO   igual para todas (assets/sprites/gacha_libros/carta_dorso.png): no da pistas de la rareza.
#  Los frentes se guardan hechos por color (son pocos: uno por rareza y seccion).
# ============================================================
extends RefCounted

const _Brillo := preload("res://scripts/ui/brillo_pixel.gd")
const LibrosPixel := preload("res://scripts/ui/libros_pixel.gd")
const RUTA := "res://assets/sprites/gacha_libros/"
const CW := 48
const CH := 68
const HALO := 6          # px de arte del halo de las gordas
const LIBRO_Y := 34      # el centro del libro, desde arriba (px de arte: en el medio)
const LIBRO := 32        # lo que mide el libro (el de libros_pixel)
const FAM_GRIMORIO := 2
const FAM_SABIDURIA := 1

static var _frentes: Dictionary = {}


# El entero por el que se amplia una carta de w x h (1 si no cabe ni a su tamaño).
static func escala(tam: Vector2) -> float:
	return maxf(1.0, floorf(minf(tam.x / CW, tam.y / CH)))


static func _origen(tam: Vector2, esc: float) -> Vector2:
	return ((tam - Vector2(CW, CH) * esc) * 0.5).round()


static func dorso(c: Control) -> void:
	var esc: float = escala(c.size)
	var tex: Texture2D = load(RUTA + "carta_dorso.png")
	c.draw_texture_rect(tex, Rect2(_origen(c.size, esc), tex.get_size() * esc), false)


static func frente(c: Control, col: Color, gordo: bool, familia: int, tomo: StringName) -> void:
	var esc: float = escala(c.size)
	var o: Vector2 = _origen(c.size, esc)
	var tex: Texture2D = _frente(col, gordo)
	var m: float = float(HALO) if gordo else 0.0
	c.draw_texture_rect(tex, Rect2(o - Vector2(m, m) * esc, tex.get_size() * esc), false)
	var centro: Vector2 = o + Vector2(CW * 0.5, LIBRO_Y) * esc
	if LibrosPixel.pintar(c, centro, LIBRO * esc, tomo):
		return
	var t: Texture2D = load(RUTA + ("tomo_carta.png" if familia == FAM_GRIMORIO else "tomo_liso.png"))
	var p: Vector2 = centro - (t.get_size() * 0.5).floor() * esc
	c.draw_texture_rect(t, Rect2(p, t.get_size() * esc), false)
	if familia == FAM_SABIDURIA:   # la chispa de "esto enseña algo", en pixel
		var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
		_Brillo.estrella(img, Vector2i(4, 4), 3, col.lerp(Color.WHITE, 0.4))
		c.draw_texture_rect(ImageTexture.create_from_image(img), Rect2(centro - Vector2(4, 4) * esc, Vector2(9, 9) * esc), false)


# El dibujo del frente sin libro, hecho una vez por color.
static func _frente(col: Color, gordo: bool) -> Texture2D:
	var clave: String = "%s|%d" % [col.to_html(), int(gordo)]
	if _frentes.has(clave):
		return _frentes[clave]
	var m: int = HALO if gordo else 0
	var img := Image.create(CW + m * 2, CH + m * 2, false, Image.FORMAT_RGBA8)
	var r: Array = _Brillo.rampa(col)
	var negro := Color(0.06, 0.04, 0.035)
	for y in CH:
		for x in CW:
			var borde: int = mini(mini(x, y), mini(CW - 1 - x, CH - 1 - y))
			var px: Color
			if borde == 0:
				px = negro
			elif borde == 1:
				px = r[2] if (x < CW / 2 and y < CH / 2) else (r[1] if y < CH * 3 / 4 else col.darkened(0.45))
				px.a = 1.0
			elif borde == 2:
				px = col.darkened(0.3)
			elif borde == 4:   # el filete de dentro
				px = col.darkened(0.55)
			else:   # el cuerpo: aclara a escalones hacia arriba (cuatro bandas)
				var banda: int = mini(3, y * 4 / CH)
				px = Color(0.05, 0.05, 0.07).lerp(col, [0.30, 0.22, 0.16, 0.11][banda])
			img.set_pixel(x + m, y + m, px)
	if gordo:   # el halo: a escalones y, los de fuera, a cuadros
		for y in img.get_height():
			for x in img.get_width():
				var dx: int = maxi(maxi(m - x, x - (m + CW - 1)), 0)
				var dy: int = maxi(maxi(m - y, y - (m + CH - 1)), 0)
				var d: int = maxi(dx, dy)
				if d == 0:
					continue
				if d > 2 and (x + y) % 2 == 1:
					continue
				var h: Color = r[1] if d <= 2 else r[0]
				h.a = [0.0, 0.55, 0.4, 0.4, 0.3, 0.22, 0.15][d]
				img.set_pixel(x, y, h)
	var tex := ImageTexture.create_from_image(img)
	_frentes[clave] = tex
	return tex
