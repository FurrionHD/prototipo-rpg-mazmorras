# ============================================================
# LAS RUINAS EN EL PISO (09/12, fase 2 de las zonas secretas; el trazado en scripts/world/ruinas_trazado.gd).
#   recortar_campo: en la HUELLA de cada ruina el campo de la roca suave (roca_suave.gd) se escribe A CUCHILLO por celdas
#     (suelo 1, muro 0, sin suavizar): como el dibujo de la roca y su choque (roca_choque.gd) salen de ese campo, las paredes
#     de las ruinas salen RECTAS y chocan rectas. El tapon no se toca: desde la cueva es una pared cualquiera.
#   poner: dos capas de BALDOSAS (16 px de arte, x2) encima de la roca: el SUELO de losas y el MURO (remate y, si da al sur,
#     su cara de ladrillo), del estilo de cada ruina (assets/sprites/ruinas/ruinas_A|B|C.png, de tools/hornear_ruinas.py).
# Sin class_name: por preload (roca_suave.gd y geometria.gd).
# ============================================================
extends RefCounted

const _RS := preload("res://scripts/world/piso/roca_suave.gd")
const ATLAS := "res://assets/sprites/ruinas/ruinas_%s.png"
const T := 16
const VARIANTES := 8


static func recortar_campo(img: Image, gen) -> void:
	if gen.ruina_de.is_empty():
		return
	var tapon: Dictionary = _tapones(gen)
	var p: int = _RS.PUNTOS
	for c in gen.ruina_de:
		if tapon.has(c):
			continue
		var v: float = 0.0 if gen.solido[c.y * gen.ancho + c.x] == 1 else 1.0
		for dy in p:
			for dx in p:
				img.set_pixel(c.x * p + dx, c.y * p + dy, Color(v, v, v))


static func poner(padre: Node, gen) -> void:
	if gen.ruinas.is_empty():
		return
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	for k in 3:
		var src := TileSetAtlasSource.new()
		src.texture = load(ATLAS % "ABC"[k])
		src.texture_region_size = Vector2i(T, T)
		for y in 6:
			for x in 8:
				src.create_tile(Vector2i(x, y))
		ts.add_source(src, k)
	var suelo := _capa(padre, ts, "RuinasSuelo")
	var muro := _capa(padre, ts, "RuinasMuro")
	var tapon: Dictionary = _tapones(gen)
	for c in gen.ruina_de:
		if tapon.has(c):
			continue
		var est: int = int(gen.ruinas[int(gen.ruina_de[c])]["estilo"])
		var h: int = absi(hash(c))
		if gen.solido[c.y * gen.ancho + c.x] == 0:
			suelo.set_cell(c, est, Vector2i(h % VARIANTES, posmod(c.y, 2)))
		else:
			var m: int = 0
			for b in [[Vector2i.UP, 1], [Vector2i.RIGHT, 2], [Vector2i.DOWN, 4], [Vector2i.LEFT, 8]]:
				var v: Vector2i = c + (b[0] as Vector2i)
				if gen.ruina_de.has(v) and not tapon.has(v) and gen.es_suelo(v):
					m |= int(b[1])
			var i: int = m * 2 + h % 2
			muro.set_cell(c, est, Vector2i(i % 8, 2 + i / 8))


static func _capa(padre: Node, ts: TileSet, nombre: String) -> TileMapLayer:
	var t := TileMapLayer.new()
	t.name = nombre
	t.tile_set = ts
	t.scale = Vector2(2, 2)   # 16 px de arte = una celda de 32
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	padre.add_child(t)
	return t


static func _tapones(gen) -> Dictionary:
	var d: Dictionary = {}
	for r in gen.ruinas:
		for c in r["tapon"]:
			d[c] = true
	return d
