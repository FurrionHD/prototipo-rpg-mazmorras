# ============================================================
# EL CHOQUE DE LA ROCA SUAVE SIGUE SU CONTORNO (08/12, el jefe: "creo que los enemigos no entienden las nuevas paredes",
# con una rata y un slime metidos en la roca). La roca se DIBUJA con el contorno suave (roca_suave.gd: el campo a 0,5),
# pero chocaba por CELDAS: en las esquinas hacia dentro la roca dibujada se come media celda de suelo y alli se metia
# cualquiera (bichos y jugador), y en las de hacia fuera habia una pared invisible. Ahora el choque sale del MISMO campo:
# el piso se parte en trozos de TROZO x TROZO celdas; los que son roca entera van con un rectangulo; los que tienen roca y
# suelo, con los poligonos de su roca (BitMap.opaque_to_polygons sobre el campo a RES px). Los trozos pequeños hacen que
# no salgan agujeros raros (una isla de suelo dentro de un poligono de roca no se puede expresar asi).
# Las formaciones y los objetos grandes de ambientacion no van aqui: la roca suave los trata como suelo y llevan su caja
# (geometria.gd).
# (tema de piso/geometria.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")
const RES := 8.0          # px de mundo por pixel del mapa de choque (4 por celda)
const TROZO := 4          # celdas por lado de cada trozo
const UMBRAL := 0.5       # el contorno (lo mismo que el dibujo)


# Cuelga del cuerpo de los muros los choques de toda la roca. Devuelve false si no hay campo (y entonces va por celdas).
static func montar(cuerpo: StaticBody2D, gen: DungeonGenerator) -> bool:
	var campo: Image = _TRoca._ultimo_campo
	if campo == null or campo.get_width() != gen.ancho * _TRoca.PUNTOS or campo.get_height() != gen.alto * _TRoca.PUNTOS:
		return false
	_trozos(cuerpo, gen, campo, Rect2i(0, 0, gen.ancho, gen.alto))
	return true


# (09/12, las ruinas) REHACE solo los trozos que tocan 'caja' (en celdas) con el campo 'campo': el tapon que se abre o se
# cierra (piso/ruinas_tapon.gd). Los choques llevan en su meta el trozo del que salen.
static func rehacer(cuerpo: StaticBody2D, gen: DungeonGenerator, campo: Image, caja: Rect2i) -> void:
	var t0 := Vector2i(caja.position.x / TROZO, caja.position.y / TROZO)
	var t1 := Vector2i((caja.end.x + TROZO - 1) / TROZO, (caja.end.y + TROZO - 1) / TROZO)
	var alineada := Rect2i(t0 * TROZO, (t1 - t0) * TROZO).intersection(Rect2i(0, 0, gen.ancho, gen.alto))
	for h in cuerpo.get_children():
		if h.has_meta(&"trozo") and alineada.has_point(h.get_meta(&"trozo")):
			cuerpo.remove_child(h)
			h.queue_free()
	_trozos(cuerpo, gen, campo, alineada)


# Los choques de los trozos de 'caja' (en celdas, alineada a TROZO). El campo se agranda solo en esa caja (y una celda de
# margen: el bilineal de los bordes sale igual que con el piso entero, la escala es la misma).
static func _trozos(cuerpo: StaticBody2D, gen: DungeonGenerator, campo: Image, caja: Rect2i) -> void:
	var cel: float = float(DungeonGenerator.CELDA)
	var por_celda: int = int(cel / RES)
	var P: int = _TRoca.PUNTOS
	var conmargen := caja.grow(1).intersection(Rect2i(0, 0, gen.ancho, gen.alto))
	var w: int = conmargen.size.x * por_celda
	var h: int = conmargen.size.y * por_celda
	var grande: Image = campo.get_region(Rect2i(conmargen.position * P, conmargen.size * P))
	grande.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var org: Vector2i = conmargen.position * por_celda   # el pixel 0 de 'grande', en pixeles del mapa entero
	# la mascara de ROCA (opaco = roca)
	var mascara := Image.create(w, h, false, Image.FORMAT_LA8)
	for y in h:
		for x in w:
			if grande.get_pixel(x, y).r < UMBRAL:
				mascara.set_pixel(x, y, Color(1, 1, 1, 1))
	var bm := BitMap.new()
	bm.create_from_image_alpha(mascara, 0.5)
	var lado: int = TROZO * por_celda
	for ty in range(caja.position.y * por_celda, caja.end.y * por_celda, lado):
		for tx in range(caja.position.x * por_celda, caja.end.x * por_celda, lado):
			var trozo := Vector2i(tx / por_celda, ty / por_celda)
			var r := Rect2i(tx - org.x, ty - org.y, mini(lado, caja.end.x * por_celda - tx), mini(lado, caja.end.y * por_celda - ty))
			var llenos: int = 0
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if bm.get_bit(x, y):
						llenos += 1
			if llenos == 0:
				continue
			if llenos == r.size.x * r.size.y:   # roca entera: un rectangulo
				var forma := RectangleShape2D.new()
				forma.size = Vector2(r.size) * RES
				var col := CollisionShape2D.new()
				col.shape = forma
				col.position = (Vector2(r.position + org) + Vector2(r.size) * 0.5) * RES
				col.set_meta(&"trozo", trozo)
				cuerpo.add_child(col)
				continue
			for poli in bm.opaque_to_polygons(r, 0.8):
				if poli.size() < 3:
					continue
				var p := PackedVector2Array()
				for v in poli:
					p.append((v + Vector2(r.position + org)) * RES)
				var cp := CollisionPolygon2D.new()
				cp.polygon = p
				cp.set_meta(&"trozo", trozo)
				cuerpo.add_child(cp)
