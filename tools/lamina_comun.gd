# LO QUE COMPARTEN LAS LAMINAS DE IDEAS (08/12): el suelo y la pared de VERDAD de la cueva, el muñeco de verdad, los
# dibujos de material/ puestos a la escala del juego (1 px de arte = 2 de mundo), un rotulo y la foto.
# (lo usan tools/lamina_menas.gd y tools/lamina_arboles.gd)
extends RefCounted

const CEL := 32.0
const ARTE := 2.0
const TRAMO := "roca"


const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")

static var _campo: Image = null   # el campo de la roca suave de la ultima cueva (para pegar cosas a su contorno)


# Suelo en todo el rectangulo y pared donde es_muro(celda) diga, con la ROCA SUAVE de la cueva de verdad (la del piso
# con DungeonGenerator.CUEVA: scripts/world/piso/roca_suave.gd), no las baldosas de pared de antes.
static func cueva(padre: Node2D, ancho: int, alto: int, es_muro: Callable, sem: int = 4321, tramo: String = TRAMO) -> void:
	var ts: TileSet = TerrenoSprites.tileset_de_tramos(PackedStringArray([tramo]))
	var suelo := TileMapLayer.new()
	suelo.tile_set = ts
	suelo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	padre.add_child(suelo)
	var solido := PackedByteArray()
	solido.resize(ancho * alto)
	for y in alto:
		for x in ancho:
			var c := Vector2i(x, y)
			suelo.set_cell(c, 0, TerrenoSprites.celda_para("suelo", c, 0, sem))
			solido[y * ancho + x] = 1 if bool(es_muro.call(c)) else 0
	var roca: Node2D = _TRoca.poner(padre, ancho, alto, solido, TerrenoSprites._rampa(tramo, "muro"), sem)
	roca.z_index = 2
	_campo = _TRoca.campo(ancho, alto, solido)


# Cuanto de "suelo" vale el campo en un punto del mundo (0 roca, 1 suelo; el contorno es 0,5).
static func suelo_en(p: Vector2) -> float:
	if _campo == null:
		return 1.0
	var q: Vector2 = p / CEL * float(_TRoca.PUNTOS) - Vector2(0.5, 0.5)
	var x0 := floori(q.x)
	var y0 := floori(q.y)
	var f := q - Vector2(x0, y0)
	var v := func(x: int, y: int) -> float:
		return _campo.get_pixel(clampi(x, 0, _campo.get_width() - 1), clampi(y, 0, _campo.get_height() - 1)).r
	return lerpf(lerpf(v.call(x0, y0), v.call(x0 + 1, y0), f.x), lerpf(v.call(x0, y0 + 1), v.call(x0 + 1, y0 + 1), f.x), f.y)


# Desde un punto de suelo, andando hacia la pared (hacia -n), donde corta su contorno.
static func borde(desde: Vector2, n: Vector2) -> Vector2:
	var p := desde
	for i in 400:
		if suelo_en(p) < 0.5:
			return p
		p -= n.normalized()
	return desde


# Un dibujo de material/: con centro = true su centro cae en pos; si no, el medio de su borde de abajo (menos `pies` px de
# arte, donde esta su sombra) cae en pos.
static func dibujo(padre: Node2D, ruta: String, pos: Vector2, centro: bool, pies: float = 0.0, z: int = 5) -> Sprite2D:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ruta))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	s.centered = centro
	if not centro:
		s.position = pos - Vector2(img.get_width() * ARTE * 0.5, (img.get_height() - pies) * ARTE)
	else:
		s.position = pos
	s.z_index = z
	padre.add_child(s)
	return s


static func rotulo(padre: Node2D, texto: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color(1, 1, 0.8))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos - Vector2(50.0, 0.0)
	l.size = Vector2(100.0, 12.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.z_index = 40
	padre.add_child(l)


static func muneco(padre: Node2D, pies: Vector2) -> void:
	var n := Node2D.new()
	n.position = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	n.z_index = int(pies.y)
	padre.add_child(n)
	var mu := MunecoJugador.new()
	n.add_child(mu)
	mu.montar(Game.grupo.lider())
	mu.tenir(Game.player_color, Game.player_metalico)
	mu.poner_cara(Game.caras.textura_cuerpo())
	mu.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))


# Foto entera (que quepa todo) y de cerca (zoom del juego, 1,6) en cada foco.
static func fotos(padre: Node2D, tam: Vector2, focos: Array, salida: String, nombre: String) -> void:
	DirAccess.make_dir_recursive_absolute(salida)
	var cam := Camera2D.new()
	padre.add_child(cam)
	cam.make_current()
	var vp: Vector2 = padre.get_viewport().get_visible_rect().size
	cam.global_position = tam * 0.5
	var z: float = minf(vp.x / tam.x, vp.y / tam.y)
	cam.zoom = Vector2(z, z)
	for i in 6:
		await padre.get_tree().process_frame
	await RenderingServer.frame_post_draw
	padre.get_viewport().get_texture().get_image().save_png("%s/%s_entera.png" % [salida, nombre])
	for i in focos.size():
		cam.zoom = Vector2(1.6, 1.6)
		cam.global_position = focos[i]
		for k in 4:
			await padre.get_tree().process_frame
		await RenderingServer.frame_post_draw
		padre.get_viewport().get_texture().get_image().save_png("%s/%s_cerca_%d.png" % [salida, nombre, i + 1])
