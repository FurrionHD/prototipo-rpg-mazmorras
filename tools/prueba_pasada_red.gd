# PRUEBA (07/12, LA PASADA): la sala no se cree que estes al lado de lo que pides (scripts/net/red/alcance_sala.gd y
# escalera_sala.gd). En el piso 1, con mi sala:
#   1) SUELO: suelto algo, me voy lejos y lo pido: no me lo da; vuelvo a su lado: si.
#   2) VETA: pido una lejana: no se abre; me pongo al lado de otra: si.
#   3) ESCALERA: pido bajar desde lejos: no; desde la escalera de bajar: si.
# Para colocarme uso el salto de las pruebas (como el panel); al PEDIR va apagado, como un jugador.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_pasada_red.tscn -- nube_local
extends Node

var j = null
var malos := 0
var yo: Node2D = null
var bichos: Dictionary = {}   # net_id -> donde estaba antes de apartarlo (en la sala sigue ahi)


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL  ") + t)
	if not c:
		malos += 1


func _ir(pos: Vector2) -> void:
	Net.mover.salto_de_prueba = true
	yo.recolocar(pos)
	await j._esperar(1.0)
	Net.mover.salto_de_prueba = false
	await j._esperar(0.3)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar("prueba_pasada_red", 89, 1):
		_ok(false, "bajo al piso 1")
		await _fin()
		return
	j.apartar_enemigos()
	yo = get_tree().get_first_node_in_group("player") as Node2D
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var inicio: Vector2 = yo.global_position
	# Un sitio LEJOS: el centro de la zona con suelo mas alejada de donde empiezo.
	var lejos: Vector2 = _lejos(piso, inicio)
	print("  empiezo en %s; lejos = %s (%.0f px)" % [str(inicio), str(lejos), lejos.distance_to(inicio)])

	# 3) ESCALERA
	var bajar: Node2D = null
	for e in PisoVivo.nodos_de(piso, &"escalera"):
		if is_instance_valid(e) and not bool(e.get("sube")):
			bajar = e
	if bajar == null:
		print("  (el piso 1 no tiene bajada abierta: no se mira)")
	else:
		await _ir(lejos if lejos.distance_to(bajar.global_position) > 300.0 else inicio)
		Net.pisos.solicitar_piso(2, false)
		await j._esperar(4.0)
		_ok(Net._mi_lugar == "piso:1", "pedir bajar lejos de la escalera NO me baja (%s)" % Net._mi_lugar)
		Net.mover.salto_de_prueba = true   # (rapido: que no me pille un bicho junto a la escalera)
		yo.recolocar(bajar.global_position + Vector2(0, 32))
		await j._esperar(0.4)
		Net.mover.salto_de_prueba = false
		Net.pisos.solicitar_piso(2, false)
		_ok(await j._hasta(func(): return Net._mi_lugar == "piso:2", 20.0), "desde la escalera si (%s)" % Net._mi_lugar)
		await j._hasta(func(): return get_tree().get_first_node_in_group("dungeon_floor") != null and Game.current_floor == 2, 20.0)
		await j._esperar(1.5)
		for n in get_tree().get_nodes_in_group("enemy"):
			if (n as Node).has_meta("net_id"):
				bichos[int(n.get_meta("net_id"))] = (n as Node2D).global_position
		j.apartar_enemigos()
		yo = get_tree().get_first_node_in_group("player") as Node2D
		piso = get_tree().get_first_node_in_group("dungeon_floor")
		inicio = yo.global_position
		lejos = _lejos(piso, inicio)
		# (07/12) LA LISTA DE BICHOS Y LA DEL SUELO DE OTRO PISO (el 1, que la sala aun tiene montado): no me la da.
		var otros0: int = Net.de_otro_sitio
		Net.enemigos._pedir_enemigos.rpc_id(1, "piso:1")
		Net._pedir_suelo.rpc_id(1, "piso:1")
		await j._esperar(4.0)
		_ok(Net.de_otro_sitio == otros0, "pedir los bichos y el suelo del piso 1 desde el 2: no me llega nada (%d)" % (Net.de_otro_sitio - otros0))

	# 1) SUELO
	# (el jugador del mundo de prueba no lleva nada encima: se le da algo con las trampas, como el panel)
	Net.ficha.trampas = true
	Game.bolsa.anadir_de(load("res://resources/materials/" + Array(DirAccess.get_files_at("res://resources/materials")).filter(
		func(f): return f.ends_with(".tres"))[0]) as MaterialData, MaterialItem.Calidad.NORMAL, 3)
	Net.cartera.declarar()
	await j._esperar(1.0)
	Net.ficha.trampas = false
	var mat = null
	for m in Game.bolsa.montones():
		mat = m
		break
	if mat == null:
		_ok(false, "tengo algo en la bolsa para soltar")
	else:
		var antes: Array = Net.suelo._drops.keys()
		await Game.al_suelo.soltar_por_sala(mat, 1)
		await j._hasta(func(): return Net.suelo._drops.size() > antes.size(), 5.0)
		var id: int = -1
		for k in Net.suelo._drops:
			if not antes.has(k):
				id = int(k)
		_ok(id >= 0, "suelto algo al suelo (drop %d)" % id)
		if id >= 0:
			var pos_drop: Vector2 = (Net.suelo._drops[id] as Node2D).global_position
			await _ir(lejos)
			Net.suelo.solicitar_recoger(id)
			await j._esperar(2.0)
			_ok(Net.suelo._drops.has(id) and is_instance_valid(Net.suelo._drops[id]), "desde lejos NO lo recojo")
			await _ir(pos_drop + Vector2(20, 0))
			Net.suelo.solicitar_recoger(id)
			_ok(await j._hasta(func(): return not Net.suelo._drops.has(id), 5.0), "a su lado si")

	# 2) VETA
	var nodos: Array = []
	for n in PisoVivo.nodos_de(piso, &"recolectable"):
		if is_instance_valid(n) and n.get("material_data") != null and not bool(n.get("agotado")) and n.has_method("es_veta"):
			nodos.append(n)
	if nodos.is_empty():
		print("  (sin vetas en el piso: no se mira)")
	else:
		var cerca_de: Node2D = nodos[0]
		var mas_lejos: Node2D = nodos[0]
		for n in nodos:
			if (n as Node2D).global_position.distance_to(yo.global_position) > mas_lejos.global_position.distance_to(yo.global_position):
				mas_lejos = n
		for n in nodos:
			if n != mas_lejos:
				cerca_de = n
				break
		Net.recoleccion.solicitar_veta(mas_lejos.celda, Game.current_floor)
		await j._esperar(2.0)
		_ok(Game._active_layer == null, "una veta a %.0f px NO se abre" % mas_lejos.global_position.distance_to(yo.global_position))
		if cerca_de != mas_lejos:
			await _ir(cerca_de.global_position + Vector2(0, 30))
			Net.recoleccion.solicitar_veta(cerca_de.celda, Game.current_floor)
			_ok(await j._hasta(func(): return Game._active_layer != null, 6.0), "a su lado si (se abre su faena)")
			if Game._active_layer != null:
				Game._active_layer.queue_free()
				Game._active_layer = null
				await j._esperar(0.5)

	# 3) PELEA DESDE LEJOS: pedir pelea con el bicho mas lejano no la abre
	var lejano_id: int = -1
	var lejano_d: float = 0.0
	for id in bichos:
		if (bichos[id] as Vector2).distance_to(yo.global_position) > lejano_d:
			lejano_d = (bichos[id] as Vector2).distance_to(yo.global_position)
			lejano_id = int(id)
	if lejano_id < 0 or lejano_d < 800.0:
		print("  (sin bicho lejos: no se mira; %d bichos)" % bichos.size())
	else:
		var capa_antes = Game._active_layer   # (si un bicho de verdad me ha pillado antes, esa pelea ya estaba: no cuenta)
		Net.peleas.solicitar_pelea(lejano_id)
		await j._esperar(3.0)
		# (si mientras tanto me pilla un bicho de verdad se abre SU pelea: lo que se mira es que el lejano no entre en ninguna)
		var su_pelea: int = 0
		for n in get_tree().get_nodes_in_group("enemy"):
			if (n as Node).has_meta("net_id") and int(n.get_meta("net_id")) == lejano_id:
				su_pelea = Net.peleas.pelea_de_enemigo(n)
		_ok(Game._active_layer == capa_antes or su_pelea == 0, "pelea con un bicho a %.0f px: NO se abre (el esta en la pelea %d)" % [lejano_d, su_pelea])
		Game.en_pelea.soltar_entrando_en_pelea()

	# 4) VOLVER AL PUEBLO SIN SALIDA (a mitad del piso, sin piedra): cuenta como caida, se pierde el botin
	Net.ficha.trampas = true
	Game.bolsa.anadir_de(load("res://resources/materials/" + Array(DirAccess.get_files_at("res://resources/materials")).filter(
		func(f): return f.ends_with(".tres"))[0]) as MaterialData, MaterialItem.Calidad.NORMAL, 10)
	Net.cartera.declarar()
	await j._esperar(1.0)
	Net.ficha.trampas = false
	var llevo: int = Game.bolsa.total()
	_ok(llevo >= 10, "llevo botin antes de subir (%d)" % llevo)
	await _ir(lejos)
	Net.pisos.viajar_al_pueblo()
	_ok(await j._hasta(func(): return Game.bolsa.total() < llevo, 10.0),
		"subir sin salida NO sale gratis: pierdo botin (%d -> %d)" % [llevo, Game.bolsa.total()])

	# 5) DESDE EL PUEBLO: ni pedir un piso "por la escalera" (no se viaja por ahi) ni un atajo que nadie ha abierto
	Net.mover.salto_de_prueba = false
	await j._hasta(func(): return Net._mi_lugar == "pueblo", 10.0)
	await j._esperar(1.0)
	Net.pisos.solicitar_piso(5, false)
	await j._esperar(3.0)
	_ok(Net._mi_lugar == "pueblo", "desde el pueblo, pedir el piso 5 sin la puerta: me quedo (%s)" % Net._mi_lugar)
	var cerrado: int = -1
	for p_ in Game.reloj_jefes.BOSSES:
		if int(p_) > 1 and not Game.reloj_jefes.pisos_desbloqueados().has(int(p_)):
			cerrado = int(p_)
			break
	if cerrado < 0:
		print("  (todos los atajos abiertos: no se mira)")
	else:
		Net.pisos.solicitar_entrar(cerrado)
		await j._hasta(func(): return Net._mi_lugar.begins_with("piso:"), 20.0)
		_ok(Net._mi_lugar == "piso:1", "por la puerta, el atajo al %d sin su jefe caido: me deja en el 1 (%s)" % [cerrado, Net._mi_lugar])

	await _fin()


func _lejos(piso: Node, inicio: Vector2) -> Vector2:
	var lejos: Vector2 = inicio
	for z in piso.gen.zonas:
		var cs: Array = z["celdas"]
		if cs.is_empty():
			continue
		var p: Vector2 = (Vector2(cs[cs.size() / 2]) + Vector2(0.5, 0.5)) * DungeonGenerator.CELDA
		if p.distance_to(inicio) > lejos.distance_to(inicio):
			lejos = p
	return lejos


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
