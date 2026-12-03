# QUIEN ENTRA EN UNA PELEA YA EMPEZADA DESDE FUERA DE LA ZONA (05/10, playtest: "mate unos enemigos y ese salio de la
# nada; esta fuera del area y bastante lejos"). Monta una pelea tactica en una sala de un piso de verdad, provoca
# BROTES de pared y deja enemigos persiguiendote desde lejos, y mira que todos los de la pelea esten en la zona.
#   godot --headless --path . res://tools/prueba_entra_de_fuera.tscn
extends Node

var mi_sala = null   # su sala: tools/prueba_sala_propia.gd

var _mal: int = 0


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _segundos(s: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func _revisar(arena: ArenaCombate, que: String) -> void:
	for n in Game._active_enemies:
		if n == null or not is_instance_valid(n):
			continue
		var p: Vector2 = (n as Node2D).global_position
		var dentro: bool = arena.contiene(p)
		var d: float = arena.distancia_al_borde(p)
		print("    %s en %s celda %s: %s (al borde %.0f px)" % [n.name, p, ArenaCalculo.celda_de_px(p),
			"DENTRO" if dentro else "FUERA", d])
		_ver(dentro or d > -40.0, "%s: %s esta en la zona" % [que, n.name])


func _correr() -> void:
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if ref is SaveData:
		Game.partidas.importar_partida(ref)
	Game.semilla_mundo = 424242
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala, con el piso 1 montado como lo monta ella (mundo_ref ya cargado).
	mi_sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(mi_sala)
	if not await mi_sala.arrancar("prueba_entra_de_fuera", 1, 424242, false):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	await _esperar(30)
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var gen: DungeonGenerator = piso.gen
	var sala := Rect2i()
	for z in gen.zonas:
		if String(z["tipo"]) == "sala" and (z["rect"] as Rect2i).get_area() > sala.get_area():
			sala = z["rect"]
	var centro: Vector2 = gen.centro_px(sala.position + sala.size / 2)
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var enemigos: Array = get_tree().get_nodes_in_group("enemy")
	var e: Node2D = enemigos[0]
	jug.global_position = centro
	e.global_position = centro + Vector2(40, 0)
	await _esperar(3)
	await mi_sala.pelear_con_vecinos(e, true)
	await _esperar(15)
	var combat: Node = null
	for n in get_tree().root.get_children() + mi_sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("tactico") != null:
					combat = h
	if combat == null or not combat.tactico:
		print("MAL: no hay pelea tactica")
		get_tree().quit(1)
		return
	var arena: ArenaCombate = combat.turno_mapa._arena()
	print("pelea en la sala %s, arena %s; arbol en pausa: %s" % [sala, arena.rect_celdas, get_tree().paused])
	_revisar(arena, "al empezar")
	print("1) brotes de pared en plena pelea")
	# EL BROTE, A MANO a la vista de mi jugador. Antes se llenaba Game.alboroto, que en la sala no hacia nada (el
	# medidor es de cada piso, y el brote del alboroto sale a la vista del jugador CONECTADO que hizo el ruido: aqui
	# no hay ninguno, el que pelea es el jugador de la propia sala). Asi esta parte no miraba nada.
	var brotes: int = 0
	for i in 4:
		if piso.provocar_brote(jug.global_position):
			brotes += 1
		await _segundos(2.5)
		_revisar(arena, "brote %d" % (i + 1))
	_ver(brotes > 0, "salen brotes en plena pelea (%d de 4)" % brotes)
	print("2) los que quedan por el piso, persiguiendote desde lejos")
	for n in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not Game.en_pelea.esta_en_combate(n) and not n.esta_muerto():
			n._objetivo = jug
			n._state = n.State.CHASE
	await _segundos(6.0)
	_revisar(arena, "persecucion")
	print("3) uno LEJOS de la zona intenta unirse (lo que pasa en multi, con el mapa sin pausa)")
	var lejos: Node2D = null
	for n in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not Game.en_pelea.esta_en_combate(n) and not n.esta_muerto() 				and arena.distancia_al_borde((n as Node2D).global_position) < -100.0:
			lejos = n
			break
	_ver(lejos != null, "hay un enemigo lejos de la zona")
	if lejos != null:
		_ver(not mi_sala.unir(lejos), "el de lejos NO entra (%.0f px fuera)" % -arena.distancia_al_borde(lejos.global_position))
		var borde: Vector2 = ArenaCalculo.centro_px(arena.rect_celdas)
		lejos.global_position = borde
		_ver(mi_sala.unir(lejos), "el mismo, ya dentro de la zona, SI entra")
	print("4) uno que llega AL BORDE desde fuera entra solo, colocado dentro")
	var otro: Node2D = null
	for n in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(n) and not Game.en_pelea.esta_en_combate(n) and not n.esta_muerto():
			otro = n
			break
	var sitio := Vector2.INF
	for tr in arena.tramos:
		var m: Vector2 = (Vector2(tr["a"]) + Vector2(tr["b"])) * 0.5
		var perp: Vector2 = (Vector2(tr["b"]) - Vector2(tr["a"])).normalized().orthogonal()
		for q in [m + perp * 8.0, m - perp * 8.0]:
			if not arena.contiene(q) and piso.gen.es_suelo(ArenaCalculo.celda_de_px(q)):
				sitio = q
				break
		if sitio != Vector2.INF:
			break
	_ver(otro != null and sitio != Vector2.INF, "hay un enemigo libre y un borde con suelo fuera")
	if otro != null and sitio != Vector2.INF:
		# Si la pelea esta llena (5), se queda en la cola: se mata a uno para que haya hueco.
		otro.global_position = sitio
		await _segundos(1.5)
		_ver(Game.en_pelea.esta_en_combate(otro) or Game._cola_combate.has(otro), "entra en la pelea (o a su cola)")
		_ver(arena.contiene(otro.global_position), "y esta DENTRO de la zona (%s)" % otro.global_position.round())
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
