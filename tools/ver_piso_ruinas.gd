# (09/12) LAS RUINAS EN LA FOTO DEL PISO (fase 2 de las zonas secretas): con RUINAS=1 VER_RUINAS=1, tools/ver_piso_cueva
# hace, por cada ruina del piso, una foto de la ruina entera y otra de cerca del tapon visto desde la cueva.
# (fase 3) Las ruinas empiezan cerradas: cada una se abre de golpe para su foto. con_luz (VER_TAPON=1): el jugador delante
# del tapon de la primera, CON la oscuridad y a zoom de juego, y se abre (temblor y apertura) en fotogramas:
# piso_N_tapon_00.png...
# Sin class_name: por preload.
extends RefCounted


static func fotos(nodo: Node, cam: Camera2D, suelo: Node, salida: String, piso: int, j) -> void:
	var cel: float = float(DungeonGenerator.CELDA)
	var vp: Vector2 = nodo.get_viewport().get_visible_rect().size
	var tapon = suelo._geo.get_node_or_null("RuinasTapon")
	for i in suelo.gen.ruinas.size():
		var r: Dictionary = suelo.gen.ruinas[i]
		if tapon != null and tapon.estado(i) != 3:
			tapon.abierta_ya(i)
		var caja := Rect2i()
		for c in r["celdas"]:
			caja = Rect2i(c, Vector2i.ONE) if caja.size == Vector2i.ZERO else caja.merge(Rect2i(c, Vector2i.ONE))
		cam.global_position = (Vector2(caja.position) + Vector2(caja.size) * 0.5) * cel
		var z: float = minf(vp.x / (caja.size.x * cel + 128.0), vp.y / (caja.size.y * cel + 128.0))
		cam.zoom = Vector2(z, z)
		await j._esperar(0.8)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d.png" % [salida, piso, i])
		for e in suelo.gen.get_meta(&"ruina_plan", []):   # (fase 3b) de cerca, el primer grande de su ambiente
			var pide: String = OS.get_environment("VER_PIEZA")   # (o la primera de esa pieza: VER_PIEZA=vasija)
			if int(e["i"]) == i and (String(e["nombre"]).begins_with(pide) if pide != "" else e["tipo"] == "grande"):
				cam.global_position = (Vector2(e["c"]) + Vector2(0.5, 0.0)) * cel
				cam.zoom = Vector2(2.2, 2.2)
				await j._esperar(0.6)
				await RenderingServer.frame_post_draw
				nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d_cerca.png" % [salida, piso, i])
				break
		var t: Vector2i = (r["tapon"] as Array)[0]
		cam.global_position = (Vector2(t) + Vector2(0.5, 0.5) - Vector2(r["dir"]) * 3.0) * cel
		cam.zoom = Vector2(1.6, 1.6)
		await j._esperar(0.8)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d_tapon.png" % [salida, piso, i])
		await _puzle(nodo, cam, suelo, salida, piso, i, j)


static func con_luz(nodo: Node, j, piso: int) -> void:
	var suelo = nodo.get_tree().get_first_node_in_group("dungeon_floor")
	var jug := nodo.get_tree().get_first_node_in_group("player") as Node2D
	var tapon = suelo._geo.get_node_or_null("RuinasTapon") if suelo != null else null
	if tapon == null or jug == null:
		push_error("VER_TAPON: sin ruinas o sin jugador (RUINAS=1?)")
		return
	var r0: Dictionary = suelo.gen.ruinas[0]
	var cel: float = float(DungeonGenerator.CELDA)
	var aqui: Vector2 = (Vector2(r0["ancla"]) + Vector2(0.5, 0.5)) * cel
	Net.mover.salto_de_prueba = true   # (la sala acepta el salto, como con el panel)
	for _v in 8:
		jug.recolocar(aqui)
		await j._esperar(0.5)
		if jug.global_position.distance_to(aqui) < 4.0:
			break
	print("VER_TAPON jug ", jug.global_position / cel, " ancla ", r0["ancla"])
	await j._esperar(1.0)
	tapon.abrir(0)
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/pisos")
	for k in 16:
		await j._esperar(0.45)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_tapon_%02d.png" % [salida, piso, k])
	tapon.cerrar(0)   # y se cierra: piso_N_tapon_16...
	for k in range(16, 22):
		await j._esperar(0.4)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_tapon_%02d.png" % [salida, piso, k])


# (fase 6b) La sala del cofre con los barrotes echados, la del puzle (10/12) y su nota, y la sala otra vez con los barrotes hundidos.
static func _puzle(nodo: Node, cam: Camera2D, suelo: Node, salida: String, piso: int, i: int, j) -> void:
	var b = suelo._geo.get_node_or_null("RuinasBarrotes")
	if b == null or not b.lleva_puzle(i):
		return
	var r: Dictionary = suelo.gen.ruinas[i]
	var cel: float = float(DungeonGenerator.CELDA)
	var sala: Rect2i = r["salas"][int(r["cofre"])]
	var fotos: Array = [["cofre", Vector2(sala.get_center()) * cel]]
	var rng := RandomNumberGenerator.new()   # (10/12) un puzle como los que genera la sala al abrirse, con TODO fuera
	rng.seed = 7
	var sit: Dictionary = preload("res://scripts/world/ruinas_puzle_sitios.gd").elegir(suelo.gen, i, rng)
	var sitios: Dictionary = {}
	var tipos: Array = ["libro", "espada", "antorcha"]
	for k in (sit["pared"] as Array).size():
		sitios[k] = [sit["pared"][k], tipos[k % 3]]
	for k in (sit["placas"] as Array).size():
		sitios[10 + k] = [sit["placas"][k], ["sol", "luna", "ojo"][k]]
	for k in (sit["palancas"] as Array).size():
		sitios[20 + k] = [sit["palancas"][k], "palanquita"]
	b.mecs.aplicar(i, {"ap": 1, "sitios": sitios, "nota_c": sit["nota"], "abajo": [11, 21], "nota": "(acertijo)"})
	if not (sit["palancas"] as Array).is_empty():
		fotos.append(["puzle", suelo.gen.centro_px(sit["palancas"][0])])
	for k in mini(2, (sit["pared"] as Array).size()):
		fotos.append(["pared_%d" % k, suelo.gen.centro_px(sit["pared"][k])])
	for f in fotos:
		cam.global_position = f[1]
		cam.zoom = Vector2(1.4, 1.4)
		await j._esperar(0.6)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d_%s.png" % [salida, piso, i, f[0]])
	b.abrir(i)
	cam.global_position = fotos[0][1]
	await j._esperar(2.0)
	await RenderingServer.frame_post_draw
	nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d_cofre_abierta.png" % [salida, piso, i])
	b.cerrar_ya(i)
