# ============================================================
#  caracol_plaza.gd  (sin class_name: por preload)  --  POR DONDE SE PISA LA ESCALERA DE CARACOL DE LA PLAZA
#  ('escalera_caracol' de PuebloSprites). La usan las animaciones de bajar (ui/encargos/anim_expedicion.gd y su hija) y los
#  que suben de la mazmorra al pueblo (actors/player/salir_escalera.gd). Todo medido desde el CENTRO DEL POZO.
# ============================================================
extends RefCounted

const CENTRO := Vector2(48, 50)           # del pozo, dentro de la pieza de 96x96
const GIRA := PI * 1.83                   # casi la vuelta entera: acaban bajo la entrada, en los peldaños negros
const ANILLO := Vector3(20, 17, 22)       # por donde pisan: a los lados, al fondo (ahi empieza la pared) y delante
const LADOS := 20.0                       # el pretil tapa tambien por los lados hasta esta altura sobre el centro (21/12: asomaban la vaina y el brazo)
const HONDO_DESDE := 0.78
const HONDO := 64.0                       # lo que se hunden en el ultimo tramo: hasta quedar bajo la entrada
const DENTRO := 0.08                      # a partir de aqui el pretil y el rellano les tapan


# El centro del pozo, en el mundo.
static func centro_px() -> Vector2:
	return Vector2(PuebloPlano.ESCALERA.position) * PuebloPlano.CELDA + CENTRO


# Los pies a una altura de la bajada: 0 = el primer peldaño, 1 = lo mas hondo. Por el ANILLO de peldaños, sin cruzar el
# eje: no se hunden hasta pasado el fondo (antes, a media vuelta ya habian bajado tanto que pisaban el centro).
static func pisada(u: float) -> Vector2:
	var ang: float = PI * 0.5 + u * GIRA
	var sy: float = sin(ang)
	return Vector2(cos(ang) * ANILLO.x, sy * (ANILLO.z if sy > 0.0 else ANILLO.y)) \
		+ Vector2(0, HONDO * pow(maxf(0.0, (u - 0.6) / 0.4), 2.0))


# La luz que queda a esa altura: la misma que pierden los peldaños.
static func luz(u: float) -> float:
	return 1.0 - 0.9 * floorf(minf(u * 1.1, 1.0) * 8.0) / 8.0


# Lo de la escalera que queda POR DELANTE de quien esta dentro: el pretil del sur y el suelo de la entrada.
# 'hondo': para quien ya va por el ultimo tramo (desde HONDO_DESDE): le tapa el rellano entero y todo el lado derecho.
static func borde(hondo: bool = false) -> Texture2D:
	var img: Image = PuebloSprites.textura("escalera_caracol").get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5, y + 0.5) - CENTRO
			var alto: float = (d + Vector2(0, PuebloSprites.PRETIL_ALTO)).length()
			var boca: bool = absf(angle_difference(d.angle(), PI * 0.5)) < PuebloSprites.BOCA_MEDIA
			var delante: bool = d.y > 0.0 and (d.length() > PuebloSprites.POZO_R or (alto >= PuebloSprites.POZO_R and not boca))
			if hondo:
				delante = delante or boca or (d.x > 0.0 and d.length() > PuebloSprites.POZO_R)
			delante = delante or (d.y > -LADOS and d.length() > PuebloSprites.POZO_R)
			delante = delante or (boca and d.x >= 0.0 and d.length() >= PuebloSprites.EJE_R)   # el rellano: lo mas hondo le pasa por debajo
			if not delante:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func borde_puesto() -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = borde()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.position = centro_px() - CENTRO
	return s


# Para entrar hay que ponerse delante de la boca, al sur: por donde rodea la tarima quien llega de otro lado, por el lado
# que le quede mas corto (17/12, el jefe: "rodeando hasta la entrada"). 'pies' y lo que vuelve, en el mundo.
const APARTE := 12.0

static func rodeo(pies: Vector2, pozo: Vector2) -> Array:
	var r := Rect2(pozo - CENTRO, Vector2(96, 96))
	var fuera: Rect2 = r.grow(APARTE)
	var boca := Vector2(pozo.x, fuera.end.y)
	if not _cruza(r.grow(-2.0), pies, boca):
		return [boca]
	var mejor: Array = []
	var menos: float = INF
	for x in [fuera.position.x, fuera.end.x]:
		var camino: Array = [Vector2(x, fuera.end.y), boca]
		if _cruza(r.grow(-2.0), pies, camino[0]):
			camino.push_front(Vector2(x, fuera.position.y))
		var largo: float = pies.distance_to(camino[0])
		for i in range(1, camino.size()):
			largo += camino[i - 1].distance_to(camino[i])
		if largo < menos:
			menos = largo
			mejor = camino
	return mejor


static func _cruza(r: Rect2, a: Vector2, b: Vector2) -> bool:
	for k in 21:
		if r.has_point(a.lerp(b, float(k) / 20.0)):
			return true
	return false
