# ============================================================
# LAS ESCALERAS ESCULPIDAS EN LA PARED DE LA CUEVA (07/12, el jefe: subir y bajar de piso, y la subida al pueblo, metidas en
# la roca, en CUALQUIER pared; memoria mazmorras-organicas-y-mapa-bonito). Mismo dibujo que EscaleraSprites: un lienzo con
# Z-BUFFER (cada superficie en el mundo x, y, z, proyectada como en el pueblo; gana lo mas cerca de la camara), los mismos
# tonos de piedra y la luz de dia para la que sube. Con la camara mirando al NORTE desde arriba:
#   "n" PARED DE ARRIBA: se le ve la CARA; la escalera entra por un arco en ella (subiendo hacia la luz o bajando a lo negro).
#   "e" / "o" PAREDES DE LOS LADOS: se ve su LOMO; la escalera es un corte en el, con los peldaños hacia ese lado.
#   "s" PARED DE ABAJO: tambien su lomo; el corte, con los peldaños hacia la camara.
# Sin class_name: se usa por preload. (Primera version: para la lamina.)
# ============================================================
extends RefCounted

const ES := preload("res://scripts/fx/escalera_sprites.gd")
const W := 64
const H := 96
const ALTO_PARED := 40.0      # la altura de la roca (px de mundo)
const PELDANOS := 6

const PIEDRA: Array = ES.PIEDRA
const NEGRO: Color = ES.NEGRO


static func _lienzo() -> Dictionary:
	var d := PackedByteArray()
	d.resize(W * H * 4)
	var z: Array = []
	z.resize(W * H)
	z.fill(-1e9)
	return {"t": Vector2i(W, H), "d": d, "z": z}


# La roca: su lomo algo mas claro y su cara con vetas; 'ruido' la rompe un poco para que sea cueva.
static func _roca(x: float, yh: float, cara: String) -> Color:
	var r: float = ES._rnd(int(x) / 2, int(yh) / 2, 7)
	if cara == "arriba":
		return PIEDRA[3].lerp(PIEDRA[4], r * 0.6)
	var c: Color = PIEDRA[2].lerp(PIEDRA[3], r * 0.5)
	if fposmod(yh, 7.0) > 6.0:
		c = c.darkened(0.35)
	return c


# El color de un peldaño: la HUELLA (arriba) clara, la CONTRAHUELLA (frente) oscura, para que se lean los escalones. Los de
# subir se aclaran hacia la luz del final; los de bajar se hunden en lo negro.
static func _peldano_col(k: int, sube: bool, fr: float, cara: String = "arriba") -> Color:
	var hondo: float = float(k) / float(PELDANOS - 1)
	var c: Color = ES._piedra(0.62 + 0.3 * fr) if cara == "arriba" else ES._piedra(0.2)
	if sube:
		return c.lerp(ES.LUZ_DIA, hondo * 0.35)
	return c.lerp(NEGRO, hondo * 0.85)


static func imagen(lado: String, sube: bool) -> Image:
	var l: Dictionary = _lienzo()
	var esp: bool = lado == "o"
	var lado_d: String = "e" if esp else lado
	match lado_d:
		"n":
			_norte(l, sube)
		"e":
			_este(l, sube)
		"s":
			_sur(l, sube)
	var img := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, l["d"])
	if esp:
		img.flip_x()
	return img


# PARED DE ARRIBA: la roca al norte (y 0..44) con su cara sur a la vista; un arco de x 20..44 y los peldaños dentro.
static func _norte(l: Dictionary, sube: bool) -> void:
	var yc: float = 44.0 + ALTO_PARED * ES.SEN45   # (la cara se pinta hasta y; su pie en pantalla queda abajo)
	var ax0: float = 20.0
	var ax1: float = 44.0
	var arco: float = 28.0 if sube else 22.0      # la altura del hueco en la cara
	# La roca a los lados del arco y por encima de el (el dintel).
	ES._caja(l, 0.0, ax0, 0.0, yc, 0.0, ALTO_PARED, _roca)
	ES._caja(l, ax1, float(W), 0.0, yc, 0.0, ALTO_PARED, _roca)
	ES._caja(l, ax0, ax1, 0.0, yc, arco, ALTO_PARED, _roca)
	# El MARCO del arco: el canto de la roca alrededor del hueco, en sombra (se lee que la escalera entra EN la pared).
	ES._caja(l, ax0 - 2.0, ax0, yc - 0.6, yc, 0.0, arco + 2.0, func(_x: float, _y: float, _c: String) -> Color: return PIEDRA[0])
	ES._caja(l, ax1, ax1 + 2.0, yc - 0.6, yc, 0.0, arco + 2.0, func(_x: float, _y: float, _c: String) -> Color: return PIEDRA[0])
	ES._caja(l, ax0 - 2.0, ax1 + 2.0, yc - 0.6, yc, arco, arco + 2.0, func(_x: float, _y: float, _c: String) -> Color: return PIEDRA[0])
	# Dentro del arco: el fondo (negro o luz) y los peldaños hacia el norte.
	var fondo: float = 5.0
	for k in PELDANOS:
		var y1: float = yc - fondo * float(k)
		var z1: float = (3.5 * float(k + 1)) if sube else (-3.5 * float(k + 1))
		ES._caja(l, ax0 + 1.0, ax1 - 1.0, y1 - fondo, y1, -30.0, z1, func(x: float, yy: float, cara: String) -> Color:
			var fr: float = clampf((yy - (y1 - fondo)) / fondo, 0.0, 1.0) if cara == "arriba" else 0.3
			return _peldano_col(k, sube, fr, cara))
	ES._caja(l, ax0, ax1, 0.0, yc - fondo * float(PELDANOS), -30.0, arco, func(_x: float, _y: float, _c: String) -> Color:
		return ES.LUZ_DIA.darkened(0.15) if sube else NEGRO)
	if sube:
		ES._halo(l, Vector2((ax0 + ax1) * 0.5, yc - fondo * float(PELDANOS) - arco * ES.SEN45), Vector2(16.0, 12.0), 0.45)


# PARED DE LA DERECHA: la roca de x 40 en adelante (su lomo arriba y su cara sur abajo del todo); el corte, de y 36 a 60,
# con los peldaños hacia el este (subiendo o bajando).
static func _este(l: Dictionary, sube: bool) -> void:
	var x0: float = 36.0
	var c0: float = 38.0
	var c1: float = 62.0
	ES._caja(l, x0, float(W), 0.0, c0, 0.0, ALTO_PARED, _roca)
	ES._caja(l, x0, float(W), c1, float(H) - 1.0, 0.0, ALTO_PARED, _roca)
	var ancho: float = (float(W) - x0) / float(PELDANOS)
	for k in PELDANOS:
		var px0: float = x0 + ancho * float(k)
		var z1: float = (ALTO_PARED / float(PELDANOS) * float(k + 1) * 0.8) if sube else (-4.0 * float(k + 1))
		ES._caja(l, px0, px0 + ancho, c0, c1, -30.0, z1, func(x: float, _yy: float, cara: String) -> Color:
			var fr: float = clampf((x - px0) / ancho, 0.0, 1.0) if cara == "arriba" else 0.2
			return _peldano_col(k, sube, fr, cara))
	if sube:
		ES._halo(l, Vector2(float(W) - 4.0, (c0 + c1) * 0.5 - ALTO_PARED * ES.SEN45 * 0.8), Vector2(10.0, 14.0), 0.4)


# PARED DE ABAJO: la roca del sur (y 52..96: su lomo a la vista); el corte de x 20..44, con los peldaños hacia el sur.
static func _sur(l: Dictionary, sube: bool) -> void:
	var y0: float = 52.0 + ALTO_PARED * ES.SEN45
	var ax0: float = 20.0
	var ax1: float = 44.0
	ES._caja(l, 0.0, ax0, y0, float(H) + ALTO_PARED * ES.SEN45, 0.0, ALTO_PARED, _roca)
	ES._caja(l, ax1, float(W), y0, float(H) + ALTO_PARED * ES.SEN45, 0.0, ALTO_PARED, _roca)
	var fondo: float = (float(H) + ALTO_PARED * ES.SEN45 - y0) / float(PELDANOS)
	for k in PELDANOS:
		var y1: float = y0 + fondo * float(k + 1)
		var z1: float = (ALTO_PARED / float(PELDANOS) * float(k + 1) * 0.8) if sube else (-4.0 * float(k + 1))
		ES._caja(l, ax0, ax1, y1 - fondo, y1, -30.0, z1, func(x: float, yy: float, cara: String) -> Color:
			var fr: float = clampf((yy - (y1 - fondo)) / fondo, 0.0, 1.0) if cara == "arriba" else 0.2
			var lado: float = minf(x - ax0, ax1 - x)
			return _peldano_col(k, sube, fr, cara).darkened(clampf((3.0 - lado) * 0.15, 0.0, 0.5)))
