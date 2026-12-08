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
	var cel: float = float(DungeonGenerator.CELDA)
	var por_celda: int = int(cel / RES)
	var w: int = gen.ancho * por_celda
	var h: int = gen.alto * por_celda
	var grande: Image = campo.duplicate()
	grande.resize(w, h, Image.INTERPOLATE_BILINEAR)
	# la mascara de ROCA (opaco = roca)
	var mascara := Image.create(w, h, false, Image.FORMAT_LA8)
	for y in h:
		for x in w:
			if grande.get_pixel(x, y).r < UMBRAL:
				mascara.set_pixel(x, y, Color(1, 1, 1, 1))
	var bm := BitMap.new()
	bm.create_from_image_alpha(mascara, 0.5)
	var lado: int = TROZO * por_celda
	for ty in range(0, h, lado):
		for tx in range(0, w, lado):
			var r := Rect2i(tx, ty, mini(lado, w - tx), mini(lado, h - ty))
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
				col.position = (Vector2(r.position) + Vector2(r.size) * 0.5) * RES
				cuerpo.add_child(col)
				continue
			for poli in bm.opaque_to_polygons(r, 0.8):
				if poli.size() < 3:
					continue
				var p := PackedVector2Array()
				for v in poli:
					p.append((v + Vector2(r.position)) * RES)
				var cp := CollisionPolygon2D.new()
				cp.polygon = p
				cuerpo.add_child(cp)
	return true
