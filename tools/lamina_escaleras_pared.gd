# HERRAMIENTA (CON VENTANA): la LAMINA DE LAS ESCALERAS ESCULPIDAS EN LA PARED (07/12; scripts/fx/escalera_pared_sprites.gd).
# Arriba las de SUBIR, abajo las de BAJAR; de izquierda a derecha la pared de ARRIBA, la de la DERECHA, la de ABAJO y la de la
# IZQUIERDA. Tu muñeco al lado de cada una, para ver el tamaño.
#   godot --path . res://tools/lamina_escaleras_pared.tscn   (sale en <proyecto>/material/mazmorra/escaleras)
extends Node2D

const _TEsc := preload("res://scripts/fx/escalera_pared_sprites.gd")
const LADOS := ["n", "e", "s", "o"]
const PASO := Vector2(130, 140)
const ZOOM := 3.0


class Suelo extends Node2D:
	func _draw() -> void:
		for x in range(-10, 50):
			for y in range(-10, 40):
				var c: Color = Color(0.2, 0.18, 0.17) if (x * 7 + y * 13) % 5 != 0 else Color(0.18, 0.165, 0.155)
				draw_rect(Rect2(Vector2(x, y) * 8.0, Vector2(8, 8)), c)


func _ready() -> void:
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	var cam := Camera2D.new()
	cam.zoom = Vector2(ZOOM, ZOOM)
	cam.position = Vector2(PASO.x * 2.0 - 20.0, PASO.y)
	add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _correr() -> void:
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/escaleras")
	DirAccess.make_dir_recursive_absolute(salida)
	for fila in 2:
		for col in LADOS.size():
			var sube: bool = fila == 0
			var img: Image = _TEsc.imagen(LADOS[col], sube)
			var spr := Sprite2D.new()
			spr.texture = ImageTexture.create_from_image(img)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = false
			spr.position = Vector2(PASO.x * col, PASO.y * fila)
			add_child(spr)
			var pies: Vector2 = spr.position + {"n": Vector2(-14, 94), "e": Vector2(14, 92), "s": Vector2(-14, 60), "o": Vector2(50, 92)}[LADOS[col]]
			_muneco(pies)
	for _i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img2: Image = get_viewport().get_texture().get_image()
	img2.save_png(salida + "/hoja.png")
	print("[lamina] FIN en ", salida)
	get_tree().quit(0)


func _muneco(pies: Vector2) -> void:
	var n := Node2D.new()
	n.global_position = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	add_child(n)
	var m := MunecoJugador.new()
	n.add_child(m)
	var pj: PersonajeData = Game.grupo.lider()
	m.montar(pj)
	m.tenir(Game.player_color, Game.player_metalico)
	m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(Vector2.UP, 0, false))
