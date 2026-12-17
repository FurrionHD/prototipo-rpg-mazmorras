# ============================================================
# EL PLANO DE LA LIBRETA, BONITO (08/12, el jefe: "el mapa al darle a la M, que se vea god, que ahora es un poco mierda
# para el nuevo formato de los pisos"; 01/12: "que parezca un mapa de verdad, con los recolectables, SIN mostrar nuestra
# ubicacion"). Antes cada celda explorada era un cuadrado gris: con la cueva salia a dientes. Ahora el suelo explorado se
# hornea con el MISMO campo suave que la roca del piso (roca_suave.campo), asi que el contorno del plano es el de la
# cueva: una linea de tinta, y la roca de junto a la pared rayada como en los mapas dibujados a mano.
# Estilos: "pergamino" (papel, tinta marron) y "oscuro" (el de la pantalla de ahora, con su contorno claro).
# Solo dibuja el SUELO (y el agua); las marcas (recolectables, escaleras) las pone map_menu.gd encima.
# (tema de map_menu.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")
const K := 3                  # px del plano por celda (08/12, el jefe: "hazlo mas pixel art": pocos px y se amplia sin suavizar)
const SIGMA := 1.2            # el suavizado (distinto del de la roca del piso: asi no pisa su _ultimo_campo)

const PERGAMINO := {
	"papel": Color(0, 0, 0, 0), "suelo": Color(0.87, 0.80, 0.64), "suelo_borde": Color(0.80, 0.72, 0.56), "tinta": Color(0.24, 0.16, 0.09),
	"raya": Color(0.48, 0.37, 0.24), "agua": Color(0.42, 0.58, 0.66), "agua_borde": Color(0.20, 0.32, 0.40),
}
const OSCURO := {
	"papel": Color(0, 0, 0, 0), "suelo": Color(0.25, 0.25, 0.31), "suelo_borde": Color(0.21, 0.21, 0.27), "tinta": Color(0.62, 0.62, 0.70),
	"raya": Color(0.17, 0.17, 0.22), "agua": Color(0.26, 0.55, 0.82), "agua_borde": Color(0.55, 0.78, 0.95),
}


# El plano de un piso (la libreta: snap["ancho"], ["alto"], ["suelo"], ["estanques"]) a K px por celda.
static func hornear(snap: Dictionary, estilo: String = "pergamino") -> Image:
	var ancho: int = maxi(1, int(snap.get("ancho", 1)))
	var alto: int = maxi(1, int(snap.get("alto", 1)))
	var pal: Dictionary = PERGAMINO if estilo == "pergamino" else OSCURO
	var solido := PackedByteArray()
	solido.resize(ancho * alto)
	solido.fill(1)
	for c in (snap.get("suelo", []) as Array):
		var v := Vector2i(c)
		if v.x >= 0 and v.y >= 0 and v.x < ancho and v.y < alto:
			solido[v.y * ancho + v.x] = 0
	var campo: Image = _TRoca.campo(ancho, alto, solido, SIGMA)
	campo.resize(ancho * K, alto * K, Image.INTERPOLATE_BILINEAR)
	# el agua: sus celdas a la misma escala (con su borde)
	var agua := {}
	for est in (snap.get("estanques", []) as Array):
		for c in (est.get("celdas", []) as Array):
			agua[Vector2i(c)] = true
	var w: int = ancho * K
	var h: int = alto * K
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var v: float = campo.get_pixel(x, y).r
			var ruido: float = _ruido(x, y)
			var col: Color = pal["papel"]
			if v >= 0.5:
				col = pal["suelo"]
				if v < 0.62:   # el suelo junto a la pared, un tono mas oscuro (un escalon, no degradado)
					col = pal["suelo_borde"]
				var c := Vector2i(x / K, y / K)
				if agua.has(c):
					var borde: bool = not agua.has(Vector2i((x + 1) / K, y / K)) or not agua.has(Vector2i((x - 1) / K, y / K)) \
						or not agua.has(Vector2i(x / K, (y + 1) / K)) or not agua.has(Vector2i(x / K, (y - 1) / K))
					col = pal["agua_borde"] if borde and ((x % K == 0) or (x % K == K - 1) or (y % K == 0) or (y % K == K - 1)) else pal["agua"]
			elif v > 0.36:
				col = pal["tinta"]   # la linea del contorno
			elif v > 0.10:
				# la roca de junto a la pared, RAYADA en diagonal; las rayas se van espaciando al alejarse
				if posmod(x - y, 3) == 0 and (v > 0.22 or posmod(x + y, 2) == 0):
					col = pal["raya"]
			if estilo == "pergamino" and v < 0.10 and ruido > 0.985:
				col = pal["raya"]   # alguna mota suelta en el papel (no grano por pixel: pixel art, colores planos)
			img.set_pixel(x, y, col)
	return img


# La caja (en celdas) de lo explorado, con AIRE alrededor para el contorno y las rayas de la roca.
const AIRE := 3

static func explorado(snap: Dictionary) -> Rect2:
	var suelo: Array = snap.get("suelo", [])
	if suelo.is_empty():
		return Rect2(0, 0, maxi(1, int(snap.get("ancho", 1))), maxi(1, int(snap.get("alto", 1))))
	var caja := Rect2(Vector2(suelo[0]), Vector2.ONE)
	for c in suelo:
		caja = caja.merge(Rect2(Vector2(c), Vector2.ONE))
	return caja.grow(AIRE)


# Un ruido de grano de papel por pixel (sin azar global: el mismo plano siempre igual).
static func _ruido(x: int, y: int) -> float:
	var n: int = (x * 73856093) ^ (y * 19349663)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n >> 8) & 0xFFFF) / 65535.0
