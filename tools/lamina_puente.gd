# HERRAMIENTA (CON VENTANA): LAMINA DEL PUENTE NATURAL (07/12; scripts/fx/puente_sprites.gd). Las baldosas de agua DE VERDAD
# (con su corriente y su pixel gordo) en cuatro arroyos: de arriba a abajo de 1 y de 3 celdas, y de lado de 1 y de 3; cada
# uno con su puente de 3 celdas de paso y un muñeco encima. Foto entera y de cerca.
#   godot --path . res://tools/lamina_puente.tscn   (sale en <proyecto>/material/mazmorra/puente)
extends Node2D

const _TPuente := preload("res://scripts/fx/puente_sprites.gd")
const ANCHO := 34
const ALTO := 20
const CEL := 32.0
const TRAMO := "roca"

var _agua: Dictionary = {}
var _dir: Dictionary = {}
var _cruces: Array = []   # [orient, centro px, agua px]


func _ready() -> void:
	_correr.call_deferred()


func _rio(desde: Vector2i, largo: int, ancho: int, vertical: bool, cruce: int) -> void:
	for k in largo:
		for w in ancho:
			var c: Vector2i = desde + (Vector2i(w, k) if vertical else Vector2i(k, w))
			_agua[c] = true
			_dir[c] = Vector2i.DOWN if vertical else Vector2i.RIGHT
	var centro: Vector2
	if vertical:
		centro = (Vector2(desde.x, desde.y + cruce) + Vector2(ancho * 0.5, 0.5)) * CEL
	else:
		centro = (Vector2(desde.x + cruce, desde.y) + Vector2(0.5, ancho * 0.5)) * CEL
	_cruces.append(["v" if vertical else "h", centro, ancho * CEL, ""])
	if vertical:   # (07/12) y mas abajo, PASADERAS, para comparar con el arco
		_cruces.append(["v", centro + Vector2(0.0, 6.0 * CEL), ancho * CEL, "piedras"])


func _correr() -> void:
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/puente")
	DirAccess.make_dir_recursive_absolute(salida)
	_rio(Vector2i(4, 0), ALTO, 1, true, 10)
	_rio(Vector2i(10, 0), ALTO, 3, true, 10)
	_rio(Vector2i(16, 4), ANCHO - 16, 1, false, 8)
	_rio(Vector2i(16, 13), ANCHO - 16, 3, false, 8)
	var ts: TileSet = TerrenoSprites.tileset_de_tramos(PackedStringArray([TRAMO]))
	var suelo := TileMapLayer.new()
	var agua := TileMapLayer.new()
	for t in [suelo, agua]:
		t.tile_set = ts
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(t)
	var sem: int = 1234
	for y in ALTO:
		for x in ANCHO:
			suelo.set_cell(Vector2i(x, y), 0, TerrenoSprites.celda_para("suelo", Vector2i(x, y), 0, sem))
	var soy := func(v: Vector2i) -> bool: return _agua.has(v)
	for c in _agua:
		var m: int = TerrenoSprites.mascara(c, soy)
		var giro: int = TerrenoSprites.giro_para(_dir[c])
		agua.set_cell(c, 0, TerrenoSprites.celda_para("agua", c, m, sem, giro), TerrenoSprites.transformada(giro))
	var rampa: Array = TerrenoSprites._rampa(TRAMO, "muro")
	var atlas: Image = TerrenoSprites.atlas_de(TRAMO).get_image()
	if atlas.is_compressed():
		atlas.decompress()
	for cr in _cruces:
		var centro: Vector2 = cr[1]
		var color_suelo := func(dx: float, dy: float) -> Color:
			var w: Vector2 = centro + Vector2(dx, dy)
			var c := Vector2i(floori(w.x / CEL), floori(w.y / CEL))
			var at: Vector2i = TerrenoSprites.celda_para("suelo", c, 0, sem)
			var px := Vector2i(posmod(int(w.x), int(CEL)), posmod(int(w.y), int(CEL)))
			return atlas.get_pixel(at.x * int(CEL) + px.x, at.y * int(CEL) + px.y)
		var r: Dictionary = _TPuente.imagen(cr[0], float(cr[2]), 3.0 * CEL, rampa, color_suelo, cr[3], hash(centro))
		var s := Sprite2D.new()
		s.texture = ImageTexture.create_from_image(r["img"])
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = (cr[1] as Vector2) - (r["origen"] as Vector2)
		s.z_index = 5
		add_child(s)
		# el muñeco encima, en medio del cruce (subido lo que se levanta el tablero)
		var n := Node2D.new()
		var sube: float = 0.0   # (todo a ras: el tablero del arco ya cae encima de su sitio)
		n.position = (cr[1] as Vector2) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO + sube)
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
	for _i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/puente_entero.png" % salida)
	cam.global_position = Vector2(8.5, 13.0) * CEL
	cam.zoom = Vector2(1.5, 1.5)
	for _i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/puente_cerca_v.png" % salida)
	cam.global_position = Vector2(24.5, 9.5) * CEL
	cam.zoom = Vector2(1.5, 1.5)
	for _i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/puente_cerca_h.png" % salida)
	print("[puente] FIN en ", salida)
	get_tree().quit(0)
