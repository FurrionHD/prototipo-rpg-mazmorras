# HERRAMIENTA (CON VENTANA): LA ROCA CON CONTORNO SUAVE (07/12; scripts/world/piso/roca_suave.gd) sobre un piso de cueva
# generado (trazado_cueva.gd), con suelo debajo y tu muñeco en la boca. Fotos: de cerca a zoom de juego y el piso entero,
# con la paleta de los pisos 1-6 ("roca") y la de cueva (7+).
#   godot --path . res://tools/ver_roca_suave.tscn   (sale en <proyecto>/material/mazmorra/roca_suave)
extends Node2D

const _TCueva := preload("res://scripts/world/trazado_cueva.gd")
const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")


func _ready() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/roca_suave")
	DirAccess.make_dir_recursive_absolute(salida)
	var tc = _TCueva.new()
	tc.trazar(100, 60, 1234, 14, Vector2i(8, 6), Vector2i(18, 12), 4)
	var cam := Camera2D.new()
	add_child(cam)
	cam.make_current()
	for tramo in ["roca", "cueva"]:
		for n in get_children():
			if n != cam:
				n.queue_free()
		await get_tree().process_frame
		var suelo := ColorRect.new()
		suelo.size = Vector2(100, 60) * float(DungeonGenerator.CELDA)
		suelo.color = (TerrenoSprites._rampa(tramo, "suelo") as Array)[2]
		suelo.z_index = -10
		add_child(suelo)
		var t0: int = Time.get_ticks_msec()
		_TRoca.poner(self, 100, 60, tc.solido, TerrenoSprites._rampa(tramo, "muro"), 1234)
		print("[roca] campo en %d ms" % (Time.get_ticks_msec() - t0))
		var boca: Vector2 = (Vector2(tc.centros[0]) + Vector2(0.5, 0.5)) * float(DungeonGenerator.CELDA)
		var n := Node2D.new()
		n.global_position = boca - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
		add_child(n)
		var m := MunecoJugador.new()
		n.add_child(m)
		m.montar(Game.grupo.lider())
		m.tenir(Game.player_color, Game.player_metalico)
		m.poner_cara(Game.caras.textura_cuerpo())
		m.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))
		cam.global_position = boca
		cam.zoom = Vector2(1.8, 1.8)
		for _i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_cerca.png" % [salida, tramo])
		var vp: Vector2 = get_viewport().get_visible_rect().size
		cam.global_position = suelo.size * 0.5
		var z: float = minf(vp.x / suelo.size.x, vp.y / suelo.size.y)
		cam.zoom = Vector2(z, z)
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_entero.png" % [salida, tramo])
	print("[roca] FIN en ", salida)
	get_tree().quit(0)
