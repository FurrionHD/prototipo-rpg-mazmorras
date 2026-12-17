# LOS QUE NO CABEN ENTRE LOS ARBOLES (17/12). Yendo a un cristal: si no pasan por el hueco recto lo rodean por donde quepan,
# el pequeño pasa por el estrecho, y si el cristal esta encerrado lo dejan en paz un rato en vez de empujar sin parar.
#   godot --headless --path . res://tools/prueba_hueco_cristal.tscn
extends Node

var sala = null
var _mal: int = 0


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	await _correr()
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(0 if _mal == 0 else 1)


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _esperar_a(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > tope_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _cristal() -> Cristal:
	var c := Cristal.new()
	c.categoria = 1
	c.calidad = Cristal.Calidad.NORMAL
	return c


func _tronco(p: Vector2, lado: float = 20.0) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape2D.new()
	var f := RectangleShape2D.new()
	f.size = Vector2.ONE * lado
	c.shape = f
	b.add_child(c)
	sala.piso.add_child(b)
	b.global_position = p
	return b


func _quitar(l: Array) -> void:
	for n in l:
		if is_instance_valid(n):
			n.queue_free()


func _bicho(ficha: String, p: Vector2, jefe: bool) -> Node2D:
	var b: Node2D = get_tree().get_first_node_in_group("dungeon_floor").crear_enemigo(load("res://scenes/actors/enemy/%s.tres" % ficha), p, 500.0, 1.0, 0, jefe)
	b.set_physics_process(false)
	b._home = p
	return b


func _soltar(p: Vector2) -> Node2D:
	var antes: Array = PisoVivo.nodos_de(sala.piso, &"pickup")
	Game.al_suelo.soltar_en_suelo(_cristal(), p, 1, sala.piso.lugar)
	await _esperar(3)
	for n in PisoVivo.nodos_de(sala.piso, &"pickup"):
		if not antes.has(n):
			n.global_position = p
			return n
	return null


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_hueco_cristal", Game.reloj_pisos.PISO_ARENA):
		_ver(false, "arranca la sala")
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	for a in get_tree().get_nodes_in_group("aliado"):
		a.remove_from_group("aliado")   # invisibles para ellos, y que no estorben
		a.collision_layer = 0
	for en in get_tree().get_nodes_in_group("enemy"):
		en.queue_free()
	await _esperar(5)
	var o: Vector2 = jug.global_position + Vector2(0, 200)
	# Que el sitio este limpio de verdad, o la prueba no diria nada.
	var q := PhysicsShapeQueryParameters2D.new()
	var f := RectangleShape2D.new()
	f.size = Vector2(440, 440)
	q.shape = f
	q.collision_mask = 1 | 8
	for dy in [0, 150, -150, 300, -300]:
		for dx in [0, 250, -250, 450, -450]:
			q.transform = Transform2D(0.0, jug.global_position + Vector2(dx, dy))
			if jug.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty():
				o = jug.global_position + Vector2(dx, dy)
				break
	q.transform = Transform2D(0.0, o)
	_ver(jug.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty(), "hay un claro donde probar")

	# Una fila de troncos de 20 px entre el y el cristal, con 24 px de hueco (no cabe nadie de 32) y los lados abiertos.
	for caso in [["slime", false], ["rata", false], ["rey_slime", true]]:
		if not ResourceLoader.exists("res://scenes/actors/enemy/%s.tres" % caso[0]):
			_ver(false, "existe la ficha %s" % caso[0])
			continue
		var fila: Array = []
		for i in range(-2, 2):
			fila.append(_tronco(o + Vector2(0, (i + 0.5) * 44.0)))
		var b: Node2D = _bicho(caso[0], o + Vector2(-110, 0), caso[1])
		var cri: Node2D = await _soltar(o + Vector2(110, 0))
		_ver(cri != null and b.comer._lo_ve(cri, 220.0), "%s: ve el cristal entre los troncos" % caso[0])
		b._facing = Vector2.RIGHT
		b.set_physics_process(true)
		var t0: int = Time.get_ticks_msec()
		_ver(await _esperar_a(func() -> bool: return b.comer.carga > 0.0 or b.mutante, 15.0), "%s: los rodea y se lo come (%.1f s)" % [caso[0], (Time.get_ticks_msec() - t0) / 1000.0])
		b.queue_free()
		if is_instance_valid(cri):
			cri.queue_free()
		_quitar(fila)
		await _esperar(5)

	# Encerrado entre troncos: lo ve, pero no hay por donde.
	var corro: Array = []
	for i in 12:
		corro.append(_tronco(o + Vector2(100, 0) + Vector2.RIGHT.rotated(TAU * (i + 0.5) / 12.0) * 60.0, 16.0))
	var s: Node2D = _bicho("slime", o + Vector2(-110, 0), false)
	var dentro: Node2D = await _soltar(o + Vector2(100, 0))
	s._facing = Vector2.RIGHT
	_ver(dentro != null and s.comer._lo_ve(dentro, 210.0), "encerrado: lo ve")
	s.set_physics_process(true)
	_ver(await _esperar_a(func() -> bool: return s.comer.camino.vetado(dentro), 6.0), "encerrado: se rinde")
	var insiste: bool = false
	var t1: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 3000:
		insiste = insiste or s._state == s.State.COMER
		await get_tree().process_frame
	_ver(not insiste, "encerrado: y no vuelve a por el al momento")
	var us: int = Time.get_ticks_usec()
	var r: Array = preload("res://scripts/actors/enemy/bicho/ruta_hueco.gd").buscar(s, dentro.global_position, 22.0)
	print("  (sin salida, lo peor: %.1f ms)" % ((Time.get_ticks_usec() - us) / 1000.0))
	_ver(r.is_empty(), "encerrado: no hay camino")
