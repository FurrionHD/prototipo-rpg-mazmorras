# ============================================================
#  anim_runa_mesa.gd  (sin class_name: por preload)  --  LO QUE SE PINTA UNA VEZ para anim_runa.gd (18/12).
#  La MESA DE ENCANTAMIENTO vista desde arriba (marco de madera, losa de piedra y el circulo grabado), el HALO de luz
#  (a escalones, pixel) y el FILO de la pieza (su silueta un pixel mas ancha, para la luz que asoma por sus bordes).
#  Todo en blanco o en sus colores: el color de la runa se lo pone quien lo dibuja.
# ============================================================
extends RefCounted

const ANCHO := 128
const ALTO := 88
const AROS := [30.0, 25.0]      # los dos circulos grabados alrededor del glifo
const MARCO := 5

const MADERA := Color(0.34, 0.21, 0.12)
const PIEDRA := Color(0.29, 0.27, 0.33)
const SURCO := Color(0.13, 0.11, 0.16)
const LATON := Color(0.78, 0.62, 0.30)


static func _ruido(x: int, y: int) -> float:
	var h: int = (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 1000) / 1000.0


# La mesa y, aparte, los pixeles de sus aros (respecto al centro): los que se encienden con la runa.
static func mesa() -> Array:
	var img := Image.create(ANCHO, ALTO, false, Image.FORMAT_RGBA8)
	var c := Vector2(ANCHO, ALTO) * 0.5
	var aros: Array = []
	for y in ALTO:
		for x in ANCHO:
			var borde: int = mini(mini(x, ANCHO - 1 - x), mini(y, ALTO - 1 - y))
			var r: float = _ruido(x, y)
			var col: Color
			if borde == 0:
				col = Color(0.03, 0.02, 0.04)                                      # el contorno, una vez y por fuera
			elif borde < MARCO:
				col = MADERA.darkened(0.12 * float(int(y * 0.7 + _ruido(0, y) * 3.0) % 3)) # la veta del marco
				if borde == 1:
					col = col.darkened(0.3)
				elif borde == MARCO - 1:
					col = col.darkened(0.45)                                       # el canto hacia la losa
			else:
				col = PIEDRA.lightened(0.06 * r) if r > 0.5 else PIEDRA.darkened(0.08 * (0.5 - r) * 2.0)
				if r > 0.97:
					col = PIEDRA.darkened(0.25)                                    # algun poro
				if borde == MARCO:
					col = col.darkened(0.3) if (x < ANCHO / 2 and y < ALTO / 2) or x == MARCO or y == MARCO else col.lightened(0.08)
			img.set_pixel(x, y, col)
	# Los clavos de laton en las esquinas del marco.
	for e in [Vector2i(2, 2), Vector2i(ANCHO - 4, 2), Vector2i(2, ALTO - 4), Vector2i(ANCHO - 4, ALTO - 4)]:
		img.fill_rect(Rect2i(e, Vector2i(2, 2)), LATON)
		img.set_pixel(e.x, e.y, LATON.lightened(0.4))
	# Los aros grabados: el surco y, debajo a la derecha, su canto con luz. Entre los dos, ocho muescas.
	for y in ALTO:
		for x in ANCHO:
			var d: float = (Vector2(x, y) + Vector2(0.5, 0.5) - c).length()
			for a in AROS:
				if absf(d - a) < 0.55:
					img.set_pixel(x, y, SURCO)
					aros.append(Vector2i(x, y) - Vector2i(c))
					if x + 1 < ANCHO and y + 1 < ALTO and absf((Vector2(x + 1, y + 1) + Vector2(0.5, 0.5) - c).length() - a) >= 0.55:
						img.set_pixel(x + 1, y + 1, PIEDRA.lightened(0.18))
	for k in 8:
		var v: Vector2 = Vector2.from_angle(float(k) * TAU / 8.0 + PI / 8.0)
		for paso in [26.5, 27.5, 28.5]:
			var p := Vector2i((c + v * paso).floor())
			img.set_pixel(p.x, p.y, SURCO)
			aros.append(p - Vector2i(c))
	return [ImageTexture.create_from_image(img), aros]


# El halo: un disco blanco que se apaga hacia fuera A ESCALONES, con tramado en cada escalon (pixel, sin degradado liso).
static func halo(lado: int) -> ImageTexture:
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var c := Vector2(lado, lado) * 0.5
	for y in lado:
		for x in lado:
			var d: float = (Vector2(x, y) + Vector2(0.5, 0.5) - c).length() / (lado * 0.5)
			var a: float = pow(maxf(0.0, 1.0 - d), 1.5) * 5.0
			var paso: int = int(a) + (1 if fmod(a, 1.0) > [0.25, 0.75, 0.5, 1.0][(x % 2) + (y % 2) * 2] * 0.999 else 0)
			if paso > 0:
				img.set_pixel(x, y, Color(1, 1, 1, minf(1.0, float(paso) * 0.16)))
	return ImageTexture.create_from_image(img)


# El filo: los pixeles de fuera que tocan la pieza, en blanco.
static func filo(tex: Texture2D) -> ImageTexture:
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var sale := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(q.x, q.y).a > 0.5:
					sale.set_pixel(x, y, Color.WHITE)
					break
	return ImageTexture.create_from_image(sale)


# Si un punto (respecto al centro de la pieza, en pixeles de su textura) cae DENTRO de ella: las motas no nacen ahi.
static func tapa(img: Image, p: Vector2) -> bool:
	var q := Vector2i((p + Vector2(img.get_size()) * 0.5).floor())
	return q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(q.x, q.y).a > 0.5
