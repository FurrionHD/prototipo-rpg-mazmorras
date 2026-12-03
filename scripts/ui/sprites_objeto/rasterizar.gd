# ============================================================
# RASTERIZAR: trazar, contornear, pintar, destellos y la paleta
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# LAS GRIETAS del estado. Las mismas para todos los objetos: se trazan solo sobre lo pintado, asi que
# cada una cae donde haya objeto debajo. Mas estado malo, mas grietas.
const GRIETAS := [
	[0.60, 0.34, 0.55, 0.44, 0.61, 0.50],
	[0.40, 0.40, 0.46, 0.50, 0.41, 0.58, 0.47, 0.66],
	[0.28, 0.60, 0.37, 0.64, 0.35, 0.73],
	[0.56, 0.62, 0.66, 0.70, 0.64, 0.78],
]


# ============================================================
#  EL RASTERIZADOR
# ============================================================
static func _rasterizar(pasos: Array, grietas: int, res: int) -> PackedByteArray:
	var celdas := PackedByteArray()
	celdas.resize(res * res)
	celdas.fill(0)
	var lleno := func(i: int) -> bool:
		return celdas[i] != 0
	for paso in pasos:
		var t: int = String(paso["t"]).unicode_at(0)
		if paso.has("p"):
			var pts: PackedVector2Array = paso["p"]
			var caja := Rect2(pts[0], Vector2.ZERO)
			for q in pts:
				caja = caja.expand(q)
			var x0: int = maxi(0, int(floor(caja.position.x * res)))
			var x1: int = mini(res - 1, int(ceil(caja.end.x * res)))
			var y0: int = maxi(0, int(floor(caja.position.y * res)))
			var y1: int = mini(res - 1, int(ceil(caja.end.y * res)))
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var c := Vector2((float(x) + 0.5) / res, (float(y) + 0.5) / res)
					if Geometry2D.is_point_in_polygon(c, pts):
						# "dentro": solo sobre lo ya pintado (las luces de una esfera no se salen de ella).
						if paso.get("dentro", false) and celdas[y * res + x] == 0:
							continue
						celdas[y * res + x] = 0 if t == 46 else t   # 46 = "."
		elif paso.get("libre", false):
			# una linea AL AIRE (el sedal de la caña): se traza aunque debajo no haya nada
			_trazar(celdas, paso["l"], t, res, func(_i: int) -> bool: return true)
		else:
			_trazar(celdas, paso["l"], t, res, lleno)
	for g in mini(grietas, GRIETAS.size()):
		_trazar(celdas, _TFormasBasicas.P(GRIETAS[g]), "c".unicode_at(0), res, lleno)
	_contornear(celdas, res)
	return celdas


# Una polilinea de un pixel, SOLO sobre lo ya pintado: una veta o una grieta nunca se salen del objeto.
static func _trazar(celdas: PackedByteArray, pts: PackedVector2Array, t: int, res: int,
		lleno: Callable) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i] * res
		var b: Vector2 = pts[i + 1] * res
		var pasos: int = maxi(1, int(ceil(a.distance_to(b) * 2.0)))
		for k in pasos + 1:
			var p: Vector2 = a.lerp(b, float(k) / float(pasos))
			var x: int = clampi(int(p.x), 0, res - 1)
			var y: int = clampi(int(p.y), 0, res - 1)
			if lleno.call(y * res + x):
				celdas[y * res + x] = t


# EL CONTORNO: todo hueco que toca la silueta por un lado (no por la esquina) pasa a ser borde. Por los
# lados y no por las esquinas, que es lo que deja el contorno fino y redondeado del pixel-art.
static func _contornear(celdas: PackedByteArray, res: int) -> void:
	var o: int = "o".unicode_at(0)
	var copia: PackedByteArray = celdas.duplicate()
	for y in res:
		for x in res:
			if copia[y * res + x] != 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < res and ny < res and copia[ny * res + nx] != 0 \
						and copia[ny * res + nx] != o:
					celdas[y * res + x] = o
					break


# ============================================================
#  PINTAR
# ============================================================
static func _pintar(ci: CanvasItem, centro: Vector2, lado: float, celdas: PackedByteArray, res: int,
		pal: Dictionary) -> void:
	var k: float = lado / float(res)
	var org: Vector2 = centro - Vector2(lado, lado) * 0.5
	for y in res:
		var y0: float = round(org.y + float(y) * k)
		var y1: float = round(org.y + float(y + 1) * k)
		var x: int = 0
		while x < res:
			var c: int = celdas[y * res + x]
			var xs: int = x
			while x < res and celdas[y * res + x] == c:
				x += 1
			if c == 0:
				continue
			var col: Variant = pal.get(c, null)
			if col == null:
				continue
			var x0: float = round(org.x + float(xs) * k)
			var x1: float = round(org.x + float(x) * k)
			ci.draw_rect(Rect2(x0, y0, x1 - x0, y1 - y0), col)


# EL DESTELLO DEL PURO: una estrella de cuatro puntas arriba a la derecha, blanca en el centro y
# dorada en las puntas, con una chiquita al lado. Es el mismo gesto que el fogonazo de la puñalada
# certera, en pixel y en "brillo" en vez de en "golpe". Va sin contorno: es luz, no un objeto.
static func _destello(ci: CanvasItem, centro: Vector2, lado: float, res: int) -> void:
	var k: float = lado / float(res)
	var org: Vector2 = centro - Vector2(lado, lado) * 0.5
	var pix := func(x: int, y: int, col: Color) -> void:
		var x0: float = round(org.x + float(x) * k)
		var y0: float = round(org.y + float(y) * k)
		ci.draw_rect(Rect2(x0, y0, round(org.x + float(x + 1) * k) - x0,
			round(org.y + float(y + 1) * k) - y0), col)
	var brazo: int = 3 if res >= Mod.RES_GRANDE else 2
	var cx: int = int(res * 0.78)
	var cy: int = int(res * 0.20)
	var oro: Color = Mod.FIJOS["Y"]
	for d in range(1, brazo + 1):
		var c: Color = oro if d < brazo else Color(oro, 0.6)
		pix.call(cx + d, cy, c)
		pix.call(cx - d, cy, c)
		pix.call(cx, cy + d, c)
		pix.call(cx, cy - d, c)
	pix.call(cx + 1, cy + 1, Color(oro, 0.7))
	pix.call(cx - 1, cy - 1, Color(oro, 0.7))
	pix.call(cx + 1, cy - 1, Color(oro, 0.7))
	pix.call(cx - 1, cy + 1, Color(oro, 0.7))
	pix.call(cx, cy, Mod.FIJOS["W"])
	if res >= Mod.RES_GRANDE:
		var sx: int = int(res * 0.20)
		var sy: int = int(res * 0.72)
		pix.call(sx, sy, Mod.FIJOS["W"])
		pix.call(sx + 1, sy, Color(oro, 0.7))
		pix.call(sx - 1, sy, Color(oro, 0.7))
		pix.call(sx, sy + 1, Color(oro, 0.7))
		pix.call(sx, sy - 1, Color(oro, 0.7))


# LOS TONOS DE UN OBJETO, del codigo de su letra a su color. Salen todos de su color, aclarado y
# oscurecido -- lo que hace que el cobre siga pareciendo cobre en la sombra y en el brillo. El
# contorno no es negro: es su propio color casi negro, que lo remata sin despegarlo.
static func _paleta(col: Color, veta: Color) -> Dictionary:
	var pal: Dictionary = {}
	for k in Mod.FIJOS:
		pal[String(k).unicode_at(0)] = Mod.FIJOS[k]
	pal["o".unicode_at(0)] = col.darkened(0.78)
	pal["d".unicode_at(0)] = col.darkened(0.50)
	pal["s".unicode_at(0)] = col.darkened(0.26)
	pal["b".unicode_at(0)] = col
	pal["l".unicode_at(0)] = col.lightened(0.24)
	pal["h".unicode_at(0)] = col.lightened(0.55)
	pal["v".unicode_at(0)] = veta if veta.a > 0.0 else col.lightened(0.55)
	pal["c".unicode_at(0)] = col.darkened(0.66)
	pal["A".unicode_at(0)] = col.lightened(0.62)
	pal["N".unicode_at(0)] = col.lightened(0.34)
	return pal
