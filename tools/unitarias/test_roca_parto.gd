extends "res://tools/unitarias/caso.gd"
# (16/12) LA GRIETA EN LA ROCA DE LA CUEVA (scripts/world/piso/roca_parto.gd): el aviso de un parto hace temblar la misma roca
# que se ve, nunca el suelo que hay debajo; el boquete cae en la roca; y no deja nada suelto al acabar.

const _RS := preload("res://scripts/world/piso/roca_suave.gd")
const _FX := preload("res://scripts/world/wall_birth_fx.gd")
const _Avisos := preload("res://scripts/world/piso/avisos_piso.gd")


class PisoFalso extends Node2D:
	var gen: DungeonGenerator
	var _geo: Node2D
	var _es_formacion: Dictionary = {}
	var _celdas_rotas: Dictionary = {}
	var estanque_recolectables = self
	var avisos_piso
	func celda_en_estanque(_c: Vector2i, _m: int) -> bool:
		return false


func test_tiembla_la_roca_y_no_el_suelo() -> void:
	var g := DungeonGenerator.new()
	g.generar(60, 40, 4242, 8, Vector2i(8, 6), Vector2i(14, 10), 3)
	var p := PisoFalso.new()
	p.gen = g
	p._geo = Node2D.new()
	p.add_child(p._geo)
	Game.add_child(p)   # (de Game y no de la raiz: ver test_suelo_equipo)
	var suelo := TileMapLayer.new()
	suelo.tile_set = TileSet.new()
	var fuente := TileSetAtlasSource.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	fuente.texture = ImageTexture.create_from_image(img)
	fuente.texture_region_size = Vector2i(32, 32)
	fuente.create_tile(Vector2i.ZERO)
	suelo.tile_set.tile_size = Vector2i(32, 32)
	suelo.tile_set.add_source(fuente, 0)
	p._geo.add_child(suelo)
	for y in g.alto:
		for x in g.ancho:
			suelo.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)   # (como la cueva: suelo tambien debajo de la roca)
	_RS.en_piso(p._geo, g, "", {}, 1)
	p.avisos_piso = _Avisos.new(p)
	p.avisos_piso._tm = {"suelo": suelo, "muro": null}
	var pared := Vector2i.MAX
	for y in range(5, g.alto - 5):
		for x in range(5, g.ancho - 5):
			if pared == Vector2i.MAX and g.es_solido(Vector2i(x, y)) and g.es_suelo(Vector2i(x, y + 1)):
				pared = Vector2i(x, y)
	var hijos: int = p._geo.get_child_count()
	var fx = _FX.new()
	fx.position = g.centro_px(pared)
	p._geo.add_child(fx)
	cierto(p.avisos_piso.montar_aviso(fx, [pared], 1.0, 2.0, Color.RED), "el aviso se monta")
	cierto(fx._roca_mia != null and fx._roca_halo != null, "tiembla un trozo de roca")
	cierto(fx._mio == null, "y ninguna baldosa de suelo encima")
	var roca: ColorRect = p._geo.find_child("RocaSuave", true, false)
	igual(fx._roca_mia.material, roca.material, "con el mismo material que la pared")
	igual(fx._roca_mia.get_index() > roca.get_parent().get_index(), true, "por encima de la roca")
	fx.romper()
	cierto(not fx._grietas._px_hueco.is_empty(), "queda boquete")
	var mena: GDScript = load("res://scripts/world/mena_aspecto.gd")
	var fuera: int = 0
	for h in fx._grietas._px_hueco:
		if mena._suelo_en(roca.get_meta(&"campo"), h["p"]) >= 0.5:
			fuera += 1
	igual(fuera, 0, "ningun pixel del boquete cae en el suelo")
	fx.free()
	var vivos: int = p._geo.get_children().filter(func(n): return not n.is_queued_for_deletion()).size()
	igual(vivos, hijos, "no queda nada suelto")
	cierto(p._celdas_rotas.is_empty(), "la celda vuelve a estar libre")
	p.free()


# (17/12) Junto a un objeto suelto (tronco, cofre podrido): el halo de lo que tiembla en el SUELO no copia el suelo que hay
# debajo de la roca de al lado, que salia como un cuadrado encima de la pared.
func test_el_halo_no_pinta_suelo_sobre_la_roca() -> void:
	var g := DungeonGenerator.new()
	g.generar(60, 40, 4242, 8, Vector2i(8, 6), Vector2i(14, 10), 3)
	var p := PisoFalso.new()
	p.gen = g
	p._geo = Node2D.new()
	p.add_child(p._geo)
	Game.add_child(p)
	var suelo := TileMapLayer.new()
	suelo.tile_set = TileSet.new()
	var fuente := TileSetAtlasSource.new()
	fuente.texture = ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RGBA8))
	fuente.texture_region_size = Vector2i(32, 32)
	fuente.create_tile(Vector2i.ZERO)
	suelo.tile_set.add_source(fuente, 0)
	p._geo.add_child(suelo)
	for y in g.alto:
		for x in g.ancho:
			suelo.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	var tronco := Vector2i.MAX   # arrimado a la pared de arriba
	for y in range(5, g.alto - 5):
		for x in range(5, g.ancho - 5):
			if tronco == Vector2i.MAX and g.es_suelo(Vector2i(x, y)) and g.es_solido(Vector2i(x, y - 1)) and g.es_suelo(Vector2i(x, y + 1)):
				tronco = Vector2i(x, y)
	g.poner_roca(tronco)
	p._es_formacion[tronco] = true
	p.avisos_piso = _Avisos.new(p)
	p.avisos_piso._tm = {"suelo": suelo, "muro": null}
	var fx = _FX.new()
	fx.position = g.centro_px(tronco)
	p._geo.add_child(fx)
	cierto(p.avisos_piso.montar_aviso(fx, [tronco], 1.0, 2.0, Color.RED), "el aviso se monta")
	cierto(fx._halo != null and not fx._halo.get_used_cells().is_empty(), "el suelo de alrededor tiembla")
	var sobre_roca: Array = fx._halo.get_used_cells().filter(func(c: Vector2i) -> bool: return g.es_solido(c) and c != tronco)
	igual(sobre_roca, [], "y no hay suelo pintado encima de la roca")
	fx.free()
	p.free()
