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
	# (08/12) VER_PUEBLO=1: se queda en el PUEBLO y saca al grupo donde aparece (delante de la caracol de la plaza)
	if OS.get_environment("VER_PUEBLO") == "1":
		if await j.arrancar("ver_piso_cueva", 79, 0):
			await j._esperar(3.0)
			Cargando.ocultar()
			var jp: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			var cp: Camera2D = get_viewport().get_camera_2d()
			if jp != null and cp != null:
				cp.zoom = Vector2(1.6, 1.6)
				await j._esperar(1.0)
				await RenderingServer.frame_post_draw
				var sal: String = ProjectSettings.globalize_path("res://material/mazmorra/pisos")
				get_viewport().get_texture().get_image().save_png("%s/llegada_pueblo_plaza.png" % sal)
		print("[ver] FIN pueblo")
		await j.cerrar()
		get_tree().quit(0)
		return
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
	if OS.get_environment("VER_BICHOS") != "1":
		j.apartar_enemigos()
	await j._esperar(3.0)
	Cargando.ocultar()
	if OS.get_environment("VER_TAPON") == "1":   # (09/12) el tapon de una ruina abriendose CON la oscuridad (ver_piso_ruinas)
		await preload("res://tools/ver_piso_ruinas.gd").con_luz(self, j, piso)
	# (07/12, el jefe: "quita la niebla, si no no vemos nada") FUERA la niebla entera: su oscuridad va en una CanvasLayer
	# propia (no se esconde con el nodo) y al salir del arbol vuelve a encender todo lo que habia apagado.
	if OS.get_environment("VER_NIEBLA") == "1":   # (08/12) CON la oscuridad, a zoom de juego: la luz en las escaleras de la pared
		await j._esperar(1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://material/mazmorra/pisos/niebla_%d.png" % piso))
	for n in get_tree().get_nodes_in_group("niebla"):
		n.queue_free()
	var cam: Camera2D = get_viewport().get_camera_2d()
	if OS.get_environment("VER_BICHOS") == "1" and cam != null:   # (08/12) de bicho en bicho, a zoom de juego (sprites desfasados)
		cam.reparent(self)
		cam.position_smoothing_enabled = false
		cam.zoom = Vector2(3, 3)
		for _w in 90:   # los bichos van saliendo de las paredes
			if get_tree().get_nodes_in_group("enemy").size() >= 8:
				break
			await j._esperar(1.0)
		print("[ver] bichos: %d" % get_tree().get_nodes_in_group("enemy").size())
		var i: int = 0
		for paso in 3:
			for b in get_tree().get_nodes_in_group("enemy"):
				if not (b is Node2D) or i >= 40:
					continue
				cam.global_position = (b as Node2D).global_position
				await j._esperar(0.25)
				await RenderingServer.frame_post_draw
				var im: Image = get_viewport().get_texture().get_image()
				var c: Vector2i = im.get_size() / 2
				im.get_region(Rect2i(c - Vector2i(160, 160), Vector2i(320, 320))).save_png(ProjectSettings.globalize_path("res://material/mazmorra/bichos/b_%02d_%s.png" % [i, String(b.get("data").resource_path.get_file().get_basename()) if b.get("data") != null else "x"]))
				i += 1
		get_tree().quit()
		return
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
		if OS.get_environment("VER_RUINAS") == "1":   # (09/12) las ruinas (tools/ver_piso_ruinas.gd; con RUINAS=1)
			await preload("res://tools/ver_piso_ruinas.gd").fotos(self, cam, suelo, salida, piso, j)
		if OS.get_environment("VER_MAPA") == "1":   # (08/12) el plano de la libreta (tools/ver_piso_mapa.gd)
			preload("res://tools/ver_piso_mapa.gd").fotos(suelo, salida, piso)
			await preload("res://tools/ver_piso_mapa.gd").pantalla(self, suelo, salida, piso)
		if OS.get_environment("VER_COSAS") == "1":   # (08/12) y de cerca las vetas (tools/ver_piso_cosas.gd)
			await preload("res://tools/ver_piso_cosas.gd").fotos(self, cam, salida, piso)
	# (08/12) VER_CAMBIO=1: DONDE APARECES al bajar (piso 2, delante de su subida) y al volver a subir (piso 1, delante
	# de su bajada). El cambio de piso es el local (menus_juego._cambiar_piso: la misma colocacion que en el juego).
	if OS.get_environment("VER_CAMBIO") == "1" and cam != null:
		for paso in [[piso + 1, false, "bajando"], [piso, true, "subiendo"]]:
			Game.menus_juego._cambiar_piso(int(paso[0]), bool(paso[1]))
			await j._esperar(3.0)
			Cargando.ocultar()
			for n in get_tree().get_nodes_in_group("niebla"):
				n.queue_free()
			var jug2: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			cam.global_position = jug2.global_position if jug2 != null else cam.global_position
			cam.zoom = Vector2(1.6, 1.6)
			await j._esperar(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/llegar_%s_piso_%d.png" % [salida, String(paso[2]), int(paso[0])])
			print("[ver] %s al piso %d: jugador en %s" % [String(paso[2]), int(paso[0]), str(jug2.global_position if jug2 != null else Vector2.ZERO)])
	# (08/12) VER_SALIR=1: sale al PUEBLO por la subida del piso 1 (como el jugador: plantado en ella y pulsandola) y
	# saca al grupo donde aparece en la plaza (delante de la caracol, en formacion).
	if OS.get_environment("VER_SALIR") == "1":
		var puerta: Node2D = get_tree().get_first_node_in_group("salida_pueblo") as Node2D
		var jug3: Node = get_tree().get_first_node_in_group("player")
		if puerta != null and jug3 != null:
			jug3.recolocar(puerta.global_position)
			await j._esperar(2.0)
			puerta.interact_with_player()
			await j._hasta(func(): return get_tree().current_scene != null and String(get_tree().current_scene.scene_file_path).contains("town"), 30.0)
			await j._esperar(3.0)
			Cargando.ocultar()
			var cp: Camera2D = get_viewport().get_camera_2d()
			var jp: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			if cp != null:
				cp.zoom = Vector2(1.6, 1.6)
				if jp != null:   # (la camara de la herramienta se quedo colgando de ella: se lleva a mano al jugador)
					cp.global_position = jp.global_position
			await j._esperar(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/llegada_pueblo_plaza.png" % salida)
			# y echa a ANDAR hacia la plaza: los compañeros tienen que salir andando desde su sitio, no aparecer detras
			if jp != null:
				for k in 3:
					for _paso in 10:
						jp.global_position += Vector2(0.0, 3.0)
						await get_tree().physics_frame
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/llegada_pueblo_andando_%d.png" % [salida, k])
			print("[ver] salido al pueblo: %s" % str(get_tree().current_scene.scene_file_path if get_tree().current_scene else ""))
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
