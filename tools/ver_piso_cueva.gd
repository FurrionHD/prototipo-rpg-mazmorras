# HERRAMIENTA (CON VENTANA): FOTO DE UN PISO DE VERDAD con el trazado de cueva (07/12). Se conecta a una sala local como las
# pruebas (prueba_con_jugador), baja al piso VER_PISO (1 por defecto), esconde la niebla y aleja la camara, y guarda la foto.
#   VER_PISO=1 [VER_LAGO=1] godot --path . res://tools/ver_piso_cueva.tscn -- nube_local   (sale en <proyecto>/material/mazmorra/pisos)
extends Node

var j = null


func _ready() -> void:
	call_deferred("_empezar")


# (07/12) Al entrar al mundo se cambia al pueblo y la herramienta ERA la escena actual: el cambio se la llevaba por delante
# y nadie pedia bajar (se quedaba quieto en el pueblo). Como prueba_arena: se cuelga de la raiz y deja una escena vacia.
func _empezar() -> void:
	reparent(get_tree().root)
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _correr() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (una pelea pausa el arbol: sin esto se quedaba esperando)
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if OS.get_environment("VER_LAGO") == "1":
		j.preparar = _con_lago
	j.con_sonda = true
	var piso: int = int(OS.get_environment("VER_PISO")) if OS.get_environment("VER_PISO") != "" else 1
	# (08/12) la sala solo deja ENTRAR al 1 (o a uno de jefe): a los demas se baja piso a piso, como un jugador
	if not await j.arrancar("ver_piso_cueva", 79, 1 if OS.get_environment("VER_BAJANDO") == "1" else piso):
		print("[ver] no entro al piso")
		get_tree().quit(1)
		return
	if OS.get_environment("VER_BAJANDO") == "1":
		for k in range(2, piso + 1):
			# la sala solo deja bajar desde SU escalera: el jugador se planta en ella antes de pedirlo
			for e in get_tree().get_nodes_in_group("escalera"):
				if not bool(e.get("sube")):
					var jug: Node = get_tree().get_first_node_in_group("player")
					if jug != null and jug.has_method("recolocar"):
						jug.recolocar((e as Node2D).global_position)
					break
			await j._esperar(2.0)
			Net.pisos.solicitar_piso(k, false)
			if not await j._hasta(func(): return Net._mi_lugar == "piso:%d" % k and get_tree().get_first_node_in_group("dungeon_floor") != null and int(get_tree().get_first_node_in_group("dungeon_floor").get("_piso_construido")) == k, 40.0):
				print("[ver] no bajo al piso %d" % k)
				get_tree().quit(1)
				return
			await j._esperar(1.5)
	# (07/12) FUERA LOS BICHOS EN LA SALA (orden de la sonda): si no, uno junto a la escalera abria pelea encima de la foto.
	var f := FileAccess.open("user://sonda_orden.txt", FileAccess.WRITE)
	f.store_string("%d vaciar_piso x" % (Time.get_ticks_msec() % 100000 + 1))
	f.close()
	await j._esperar(2.0)
	j.apartar_enemigos()
	await j._esperar(3.0)
	Cargando.ocultar()
	# (07/12, el jefe: "quita la niebla, si no no vemos nada") FUERA la niebla entera: su oscuridad va en una CanvasLayer
	# propia (no se esconde con el nodo) y al salir del arbol vuelve a encender todo lo que habia apagado.
	for n in get_tree().get_nodes_in_group("niebla"):
		n.queue_free()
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
		var lago: Node2D = get_tree().get_first_node_in_group("estanque") as Node2D
		if lago != null and OS.get_environment("VER_LAGO") == "1":
			cam.global_position = lago.global_position   # (con lago, de cerca el lago)
		cam.zoom = Vector2(1.6, 1.6)
		await j._esperar(1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/piso_%d_cerca.png" % [salida, piso])
		if OS.get_environment("VER_MAPA") == "1":   # (08/12) el plano de la libreta (tools/ver_piso_mapa.gd)
			preload("res://tools/ver_piso_mapa.gd").fotos(suelo, salida, piso)
			await preload("res://tools/ver_piso_mapa.gd").pantalla(self, suelo, salida, piso)
		if OS.get_environment("VER_COSAS") == "1":   # (08/12) y de cerca las vetas (tools/ver_piso_cosas.gd)
			await preload("res://tools/ver_piso_cosas.gd").fotos(self, cam, salida, piso)
	# VER_ESPERA=segundos: se queda mirando antes de cerrarse (para ver moverse el agua en la ventana)
	if OS.get_environment("VER_ESPERA") != "":
		await j._esperar(float(OS.get_environment("VER_ESPERA")))
	print("[ver] FIN en ", salida)
	await j.cerrar()
	get_tree().quit(0)


# VER_LAGO=1: el mundo con la primera semilla (desde la suya) cuyo piso pedido tiene LAGO (el 35 %, nunca dos seguidos).
func _con_lago(d: SaveData) -> void:
	var piso: int = int(OS.get_environment("VER_PISO")) if OS.get_environment("VER_PISO") != "" else 1
	var s: int = d.semilla_mundo
	# VER_SALTO=n: se salta las n primeras semillas con lago (para ver pisos distintos)
	var saltar: int = int(OS.get_environment("VER_SALTO")) if OS.get_environment("VER_SALTO") != "" else 0
	while true:
		while not preload("res://scripts/world/piso/estanque_recolectables.gd").hay_lago(s, piso, 0.35):
			s += 1
		if saltar <= 0:
			break
		saltar -= 1
		s += 1
	d.semilla_mundo = s
	print("[ver] semilla del mundo con lago en el piso %d: %d" % [piso, s])
