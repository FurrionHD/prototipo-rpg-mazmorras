extends Node2D
# LAMINA de los efectos de los nodos (ArbolAire): cada uno a varios instantes, sobre una rata o un minotauro de mentira.
#   godot --path . res://tools/lamina_arbol_aire.tscn -- <salida.png>
const TIEMPOS := {0: [0.03, 0.1, 0.2, 0.35, 0.55, 0.8], 1: [0.05, 0.12, 0.2, 0.3, 0.42, 0.52], 2: [0.05, 0.12, 0.22, 0.34, 0.48, 0.64],
	3: [0.04, 0.1, 0.16, 0.22, 0.28, 0.34], 4: [0.05, 0.12, 0.2, 0.3, 0.42, 0.52], 5: [0.06, 0.14, 0.24, 0.36, 0.48, 0.6],
	6: [0.1, 0.3, 0.8, 1.75, 1.9, 2.4], 7: [0.1, 0.3, 0.85, 1.0, 1.65, 2.5], 8: [0.1, 0.3, 0.8, 1.2, 1.8, 2.4]}
const CELDA := Vector2i(330, 230)

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.23, 0.22, 0.26))
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = CELDA
	get_window().position = Vector2i(40, 40)
	get_viewport().canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var cam := Camera2D.new()
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2(2, 2)
	var hoja := Image.create(CELDA.x * 6, CELDA.y * TIEMPOS.size(), false, Image.FORMAT_RGBA8)
	var mu := Node2D.new()
	mu.z_index = 1024
	mu.draw.connect(func(): mu.draw_rect(Rect2(-9, -30, 18, 30), Color(0.45, 0.5, 0.62)))
	add_child(mu)
	for m in TIEMPOS:
		mu.visible = m < 6
		var ef: ArbolAire
		if m < 6:
			ef = ArbolAire.sobre_cuerpo(self, m, Rect2(-80, -20, 18, 30), Rect2(-9, -30, 18, 30), Vector2.ZERO, 77, 0.0, 1.0, 0.85 if m == 5 else 1.0)
		else:
			ef = ArbolAire.zona(self, m, CombatFormas.circulo(Vector2.ZERO, 70.0), 77)
		ef.set_process(false)
		cam.position = Vector2(0, -12) if m < 5 else Vector2.ZERO
		for i in 6:
			ef._t = TIEMPOS[m][i]
			ef._suelo.queue_redraw()
			ef._aire.queue_redraw()
			for k in 5:
				await RenderingServer.frame_post_draw
			var im: Image = get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			hoja.blit_rect(im, Rect2i(Vector2i.ZERO, CELDA), Vector2i(i * CELDA.x, m * CELDA.y))
		ef.queue_free()
		await get_tree().process_frame
	var ruta: String = OS.get_cmdline_user_args()[0]
	hoja.save_png(ruta)
	print("LAMINA ", ruta)
	get_tree().quit()
