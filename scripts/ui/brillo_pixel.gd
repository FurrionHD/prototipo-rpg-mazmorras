# ============================================================
#  brillo_pixel.gd  (sin class_name: por preload)  --  BRILLOS EN PIXEL ART (09/12, el jefe: "los brillos con pixel art,
#  no un circulo encima"; tambien se rehara asi el del gacha normal).
#  Todo se pinta en una Image PEQUEÑA, a la resolucion del dibujo (1 px = 1 px de arte), y quien la enseña la amplia por un
#  ENTERO con filtro NEAREST. Nada de degradados lisos: la luz va por ESCALONES (3 tonos del color) y el borde se deshace con
#  un TRAMADO ordenado (Bayer 4x4), como se hace a mano en pixel art.
#   aura(img, c, radio, fuerza, col, giro, rayos, largo)   la luz de detras: anillos por escalones y rayos que giran a saltos
#   recolorear(img, rect, col, sube)                        los pixeles ROJOS de rect pasan a la rampa de col (el sello)
#   estrella(img, c, brazo, col)                            el destello de 4 puntas (la cruz y sus diagonales cortas)
#   marco(img, r, col)                                      un marco de 1 px
# Uso: scripts/ui/ruinas_gacha.gd.
# ============================================================
extends RefCounted

const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


# Los 3 escalones de la luz de un color (de fuera a dentro): apagado y transparente, el color, y casi blanco.
static func rampa(col: Color) -> Array:
	var a := col.darkened(0.25)
	a.a = 0.45
	var b := col
	b.a = 0.8
	var c := col.lerp(Color.WHITE, 0.55)
	c.a = 1.0
	return [a, b, c]


static func aura(img: Image, c: Vector2, radio: float, fuerza: float, col: Color, giro: float, rayos: int, largo: float) -> void:
	var r: Array = rampa(col)
	var paso_ang: float = TAU / float(maxi(rayos, 1))
	# el giro va A SALTOS (de 1/16 de vuelta entre rayo y rayo): girar liso es de vector, no de pixel
	giro = floorf(giro / (paso_ang / 4.0)) * (paso_ang / 4.0)
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x + 0.5, y + 0.5)
			var d: float = p.distance_to(c)
			var v: float = clampf(1.0 - d / radio, 0.0, 1.0) * fuerza
			if rayos > 0 and d < largo and d > 1.0:
				var k: float = fposmod(atan2(p.y - c.y, p.x - c.x) - giro, paso_ang) / paso_ang
				var arco: float = minf(k, 1.0 - k) * paso_ang * d   # px de lado al rayo mas cerca
				if arco < 0.75:
					v = maxf(v, (1.0 - d / largo) * fuerza * 1.1)
			if v <= 0.0:
				continue
			var q: float = clampf(v, 0.0, 1.0) * 3.0
			var n: int = int(q)
			if q - float(n) > (float(BAYER[(y % 4) * 4 + x % 4]) + 0.5) / 16.0:
				n += 1
			if n <= 0:
				continue
			img.set_pixel(x, y, r[mini(n, 3) - 1])


# Los pixeles rojizos (la cera) de 'rect' pasan a la rampa de 'col' segun lo claros que eran; 'sube' los aclara un escalon
# (el latido).
static func recolorear(img: Image, rect: Rect2i, col: Color, sube: bool) -> void:
	var tonos: Array = [col.darkened(0.45), col, col.lerp(Color.WHITE, 0.55), Color.WHITE]
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var o: Color = img.get_pixel(x, y)
			if o.a < 0.9 or o.r < o.g * 1.6 or o.r < 0.3:
				continue
			var t: int = 0 if o.r < 0.55 else (1 if o.r < 0.75 else 2)
			if sube:
				t += 1
			img.set_pixel(x, y, tonos[mini(t, 3)])


static func estrella(img: Image, c: Vector2i, brazo: int, col: Color) -> void:
	var claro: Color = col.lerp(Color.WHITE, 0.6)
	_pon(img, c, Color.WHITE)
	for i in range(1, brazo + 1):
		var tono: Color = Color.WHITE if i == 1 else claro
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_pon(img, c + dir * i, tono)
	if brazo >= 3:
		for dir in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			_pon(img, c + dir, claro)


static func marco(img: Image, r: Rect2i, col: Color) -> void:
	for x in range(r.position.x, r.end.x):
		_pon(img, Vector2i(x, r.position.y), col)
		_pon(img, Vector2i(x, r.end.y - 1), col)
	for y in range(r.position.y, r.end.y):
		_pon(img, Vector2i(r.position.x, y), col)
		_pon(img, Vector2i(r.end.x - 1, y), col)


static func _pon(img: Image, p: Vector2i, col: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixel(p.x, p.y, col)
