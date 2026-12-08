# HERRAMIENTA (CON VENTANA): LAMINA DE IDEAS DE RECOLECTABLES (08/12, el jefe: "los arboles parecen arbustos guarros, los
# minerales son rancios, los recolectables de ingredientes una mierda"). Pone las ideas que dibuja
# tools/arte_recolectables_ideas.py (material/recolectables/cand) sobre el suelo y la pared DE VERDAD de la cueva, con un
# muñeco de verdad al lado: arriba las menas (en la pared, en el suelo, en la esquina), abajo arboles y huerto.
#   py -3.14 tools/arte_recolectables_ideas.py
#   godot --path . res://tools/lamina_recolectables.tscn   (sale en <proyecto>/material/recolectables)
extends Node2D

const ANCHO := 30
const ALTO := 15
const MURO := 3          # filas de pared arriba
const CEL := 32.0
const TRAMO := "roca"
const ARTE := 2.0        # 1 px de arte = 2 px de mundo
const CAND := "res://material/recolectables/cand/%s.png"

# [nombre, x del centro, y de los pies (mundo), rotulo]; y < 0 = pegada a la pared (arriba en el borde del muro)
const PIEZAS := [
	["mena_a_pared_cobre", 70.0, -1.0, "MENA A pared"],
	["mena_a_pared_hierro", 170.0, -1.0, "A hierro"],
	["mena_c_esquina_cobre", 300.0, -1.0, "MENA C esquina"],
	["mena_c_esquina_hierro", 420.0, -1.0, "C hierro"],
	["mena_b_suelo_cobre", 640.0, 215.0, "MENA B suelo"],
	["mena_b_suelo_hierro", 730.0, 215.0, "B hierro"],
	["arbol_a_roble", 110.0, 400.0, "ARBOL A"],
	["arbol_b_sauce", 250.0, 400.0, "ARBOL B"],
	["arbol_c_pino", 385.0, 400.0, "ARBOL C"],
	["huerto_a_raices", 610.0, 400.0, "HUERTO A"],
	["huerto_b_setas", 700.0, 400.0, "HUERTO B"],
	["huerto_c_tuberculo", 790.0, 400.0, "HUERTO C"],
]
const MUNECOS := [Vector2(540.0, 175.0), Vector2(490.0, 400.0)]


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < MURO or c.x < 0 or c.x >= ANCHO or c.y >= ALTO


func _correr() -> void:
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	DirAccess.make_dir_recursive_absolute(salida)
	var ts: TileSet = TerrenoSprites.tileset_de_tramos(PackedStringArray([TRAMO]))
	var suelo := TileMapLayer.new()
	var muro := TileMapLayer.new()
	for t in [suelo, muro]:
		t.tile_set = ts
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(t)
	var sem: int = 4321
	var soy := func(v: Vector2i) -> bool: return _es_muro(v)
	for y in ALTO:
		for x in ANCHO:
			var c := Vector2i(x, y)
			suelo.set_cell(c, 0, TerrenoSprites.celda_para("suelo", c, 0, sem))
			if _es_muro(c):
				muro.set_cell(c, 0, TerrenoSprites.celda_para("muro", c, TerrenoSprites.mascara(c, soy), sem))
	var borde_muro: float = MURO * CEL
	for p in PIEZAS:
		var tex := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(CAND % p[0])))
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(ARTE, ARTE)
		var w: float = tex.get_width() * ARTE
		var h: float = tex.get_height() * ARTE
		var pies: float = p[2]
		if pies < 0.0:
			s.position = Vector2(p[1] - w * 0.5, borde_muro - 6.0)   # metida un poco en la pared: sale de ella
			pies = borde_muro - 6.0 + h
		else:
			s.position = Vector2(p[1] - w * 0.5, pies - h + 3.0 * ARTE)   # su sombra cae en los pies
		s.z_index = 5
		add_child(s)
		var l := Label.new()
		l.text = p[3]
		l.add_theme_font_size_override("font_size", 9)
		l.add_theme_color_override("font_color", Color(1, 1, 0.8))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 3)
		l.position = Vector2(p[1] - 40.0, pies + 4.0)
		l.size = Vector2(80.0, 12.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.z_index = 20
		add_child(l)
	for m in MUNECOS:
		var n := Node2D.new()
		n.position = (m as Vector2) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
		n.z_index = 6
		add_child(n)
		var mu := MunecoJugador.new()
		n.add_child(mu)
		mu.montar(Game.grupo.lider())
		mu.tenir(Game.player_color, Game.player_metalico)
		mu.poner_cara(Game.caras.textura_cuerpo())
		mu.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))
	var cam := Camera2D.new()
	add_child(cam)
	cam.make_current()
	var tam := Vector2(ANCHO, ALTO) * CEL
	var vp: Vector2 = get_viewport().get_visible_rect().size
	cam.global_position = tam * 0.5
	var z: float = minf(vp.x / tam.x, vp.y / tam.y)
	cam.zoom = Vector2(z, z)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/lamina_entera.png" % salida)
	# de cerca, al zoom del juego (el de las capturas de piso): menas y luego arboles y huerto
	for foco in [Vector2(300.0, 160.0), Vector2(250.0, 330.0), Vector2(680.0, 300.0)]:
		cam.zoom = Vector2(1.6, 1.6)
		cam.global_position = foco
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/lamina_cerca_%d_%d.png" % [salida, int(foco.x), int(foco.y)])
	get_tree().quit(0)
