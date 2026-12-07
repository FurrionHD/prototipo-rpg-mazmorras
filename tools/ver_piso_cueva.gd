# HERRAMIENTA (CON VENTANA): FOTO DE UN PISO DE VERDAD con el trazado de cueva (07/12). Se conecta a una sala local como las
# pruebas (prueba_con_jugador), baja al piso VER_PISO (1 por defecto), esconde la niebla y aleja la camara, y guarda la foto.
#   VER_PISO=1 godot --path . res://tools/ver_piso_cueva.tscn -- nube_local   (sale en <proyecto>/material/mazmorra/pisos)
extends Node

var j = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (una pelea pausa el arbol: sin esto se quedaba esperando)
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	var piso: int = int(OS.get_environment("VER_PISO")) if OS.get_environment("VER_PISO") != "" else 1
	if not await j.arrancar("ver_piso_cueva", 97, piso):
		print("[ver] no entro al piso")
		get_tree().quit(1)
		return
	j.apartar_enemigos()   # (que no le ataquen y se abra una pelea encima de la foto)
	await j._esperar(3.0)
	Cargando.ocultar()
	for n in get_tree().get_nodes_in_group("niebla"):
		(n as CanvasItem).visible = false
	var cam: Camera2D = get_viewport().get_camera_2d()
	var suelo: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/pisos")
	DirAccess.make_dir_recursive_absolute(salida)
	if cam != null and suelo != null:
		var tam: Vector2 = suelo.gen.tam_px()
		var vp: Vector2 = get_viewport().get_visible_rect().size
		cam.reparent(self)
		cam.global_position = tam * 0.5
		var z: float = minf(vp.x / tam.x, vp.y / tam.y)
		cam.zoom = Vector2(z, z)
		cam.limit_left = -100000
		cam.limit_top = -100000
		cam.limit_right = 100000
		cam.limit_bottom = 100000
		await j._esperar(1.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/piso_%d_entero.png" % [salida, piso])
		# Y uno de cerca, en la boca, a zoom de juego (para juzgar las paredes).
		var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		cam.global_position = jug.global_position if jug != null else tam * 0.5
		cam.zoom = Vector2(1.6, 1.6)
		await j._esperar(1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/piso_%d_cerca.png" % [salida, piso])
	print("[ver] FIN en ", salida)
	await j.cerrar()
	get_tree().quit(0)
