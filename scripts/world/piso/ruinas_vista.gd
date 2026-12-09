# ============================================================
# LAS RUINAS EN EL PISO (09/12, fase 2 de las zonas secretas; el trazado en scripts/world/ruinas_trazado.gd).
#   recortar_campo: en la HUELLA de cada ruina el campo de la roca suave (roca_suave.gd) se escribe A CUCHILLO por celdas
#     (suelo 1, muro 0, sin suavizar): como el dibujo de la roca y su choque (roca_choque.gd) salen de ese campo, las paredes
#     de las ruinas salen RECTAS y chocan rectas. Es el campo de la ruina ABIERTA (el tapon, suelo): lo usa ruinas_tapon.gd.
#   poner: por ruina, dos capas de BALDOSAS (16 px de arte, x2) encima de la roca: el SUELO de losas y el MURO (remate y,
#     si da al sur, su cara de ladrillo), del estilo de la ruina (assets/sprites/ruinas/ruinas_A|B|C.png, de
#     tools/hornear_ruinas.py); y otras dos con la BOCA (las celdas junto al tapon) que van DEBAJO de la roca: al abrirse,
#     la roca se retira y asoma el ladrillo (fase 3, ruinas_tapon.gd las mueve).
# Sin class_name: por preload (ruinas_tapon.gd).
# ============================================================
extends RefCounted

const _RS := preload("res://scripts/world/piso/roca_suave.gd")
const _Bultos := preload("res://scripts/world/piso/ruinas_ambiente.gd")
const ATLAS := "res://assets/sprites/ruinas/ruinas_%s.png"
const T := 16
const VARIANTES := 8


static func recortar_campo(img: Image, gen, i: int) -> void:
	var p: int = _RS.PUNTOS
	var tapon: Dictionary = _tapon(gen, i)
	var bultos: Dictionary = _Bultos.bultos(gen)   # (los grandes del ambiente: roca en el generador, suelo en el dibujo)
	for c in gen.ruina_de:
		if int(gen.ruina_de[c]) != i:
			continue
		var v: float = 1.0 if tapon.has(c) or bultos.has(c) or gen.solido[c.y * gen.ancho + c.x] == 0 else 0.0
		for dy in p:
			for dx in p:
				img.set_pixel(c.x * p + dx, c.y * p + dy, Color(v, v, v))


# Las capas de la ruina 'i': {suelo, muro, boca_suelo, boca_muro}. 'boca' = las celdas que van debajo de la roca.
static func poner(padre: Node, gen, i: int, boca: Dictionary) -> Dictionary:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	var est: int = int(gen.ruinas[i]["estilo"])
	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS % "ABC"[est])
	src.texture_region_size = Vector2i(T, T)
	for y in 6:
		for x in 8:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	var capas: Dictionary = {}
	for n in ["suelo", "muro", "boca_suelo", "boca_muro"]:
		capas[n] = _capa(padre, ts, "Ruina%d_%s" % [i, n])
	var tapon: Dictionary = _tapon(gen, i)
	var bultos: Dictionary = _Bultos.bultos(gen)
	for c in gen.ruina_de:
		if int(gen.ruina_de[c]) != i:
			continue
		var pre: String = "boca_" if boca.has(c) else ""
		var h: int = absi(hash(c))
		if tapon.has(c) or bultos.has(c) or gen.solido[c.y * gen.ancho + c.x] == 0:
			capas[pre + "suelo"].set_cell(c, 0, Vector2i(h % VARIANTES, posmod(c.y, 2)))
		else:
			var m: int = 0
			for b in [[Vector2i.UP, 1], [Vector2i.RIGHT, 2], [Vector2i.DOWN, 4], [Vector2i.LEFT, 8]]:
				var v: Vector2i = c + (b[0] as Vector2i)
				if gen.ruina_de.has(v) and (tapon.has(v) or bultos.has(v) or gen.es_suelo(v)):
					m |= int(b[1])
			var k: int = m * 2 + h % 2
			capas[pre + "muro"].set_cell(c, 0, Vector2i(k % 8, 2 + k / 8))
	return capas


static func _capa(padre: Node, ts: TileSet, nombre: String) -> TileMapLayer:
	var t := TileMapLayer.new()
	t.name = nombre
	t.tile_set = ts
	t.scale = Vector2(2, 2)   # 16 px de arte = una celda de 32
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	padre.add_child(t)
	return t


static func _tapon(gen, i: int) -> Dictionary:
	var d: Dictionary = {}
	for c in gen.ruinas[i]["tapon"]:
		d[c] = true
	return d
