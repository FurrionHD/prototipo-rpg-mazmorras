# HERRAMIENTA (CON VENTANA, fuera de pantalla): LA TANDA 2 DEL PLAYTEST 0.16 (16/12). Entra al piso 1 de un mundo con lago por su
# sala y saca, a zoom de juego: las SOMBRAS junto a paredes curvas (sombra_N), el ORDEN de arboles y bultos con el grupo
# (orden_N) y una PELEA de verdad, donde mira en el cliente (jugando solo, con el piso parado) que se choca con todo.
#   VER_ETIQUETA=antes VER_SOLO=sombras python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 res://tools/ver_tanda2.tscn -- nube_local
extends Node

var j = null
var _sal: String = ""
var _et: String = ""


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sal = ProjectSettings.globalize_path("res://material/mazmorra/tanda2")
	DirAccess.make_dir_recursive_absolute(_sal)
	_et = OS.get_environment("VER_ETIQUETA")
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	j.con_sonda = true
	j.preparar = _con_lago
	if not await j.arrancar("ver_tanda2", 78, 1):
		print("[ver] no entro al piso")
		get_tree().quit(1)
		return
	await j._esperar(3.0)
	Cargando.ocultar()
	Net.mover.salto_de_prueba = true
	if OS.get_environment("VER_SOLO") != "pelea":   # (sin bichos en la sala: si no, abren pelea encima de la foto)
		var f := FileAccess.open("user://sonda_orden.txt", FileAccess.WRITE)
		f.store_string("%d vaciar_piso x" % (Time.get_ticks_msec() % 100000 + 1))
		f.close()
		await j._esperar(2.0)
	var solo: String = OS.get_environment("VER_SOLO")
	if solo in ["", "sombras"]:
		await _sombras()
	if solo == "pelea":
		await _pelea()
	if solo in ["", "orden"]:
		await _orden()
	print("[ver] FIN en ", _sal)
	await j.cerrar()
	get_tree().quit(0)


func _con_lago(d: SaveData) -> void:
	var T = load("res://scripts/world/piso/estanque_recolectables.gd")
	for k in 60:
		if T.hay_lago(d.semilla_mundo + k, 1, 0.35):
			d.semilla_mundo += k
			return


func _suelo() -> Node:
	return get_tree().get_first_node_in_group("dungeon_floor")


func _jug() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _ir(p: Vector2) -> void:
	for _v in 8:
		_jug().recolocar(p)
		await j._esperar(0.4)
		if _jug().global_position.distance_to(p) < 6.0:
			return


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [_sal, nombre, ("_" + _et) if _et != "" else ""])


# Celdas de suelo con la pared en curva alrededor (ni recta ni abierta), separadas entre si.
func _sombras() -> void:
	var gen: DungeonGenerator = _suelo().gen
	var sitios: Array[Vector2i] = []
	for y in range(3, gen.alto - 3):
		for x in range(3, gen.ancho - 3):
			var c := Vector2i(x, y)
			if not gen.es_suelo(c) or gen.ruina_de.has(c):
				continue
			var roca: int = 0
			var filas: Dictionary = {}
			for dy in range(-3, 4):
				var n: int = 0
				for dx in range(-3, 4):
					if gen.es_solido(c + Vector2i(dx, dy)):
						n += 1
				roca += n
				filas[n] = true
			if roca < 12 or roca > 26 or filas.size() < 5:
				continue
			if sitios.all(func(q): return Vector2(q - c).length() > 18.0):
				sitios.append(c)
	print("[ver] sombras en ", sitios.slice(0, 4))
	for k in mini(4, sitios.size()):
		j.apartar_enemigos()
		await _ir(gen.centro_px(sitios[k]))
		await j._esperar(1.2)
		await _foto("sombra_%d" % k)


func _orden() -> void:
	for n in get_tree().get_nodes_in_group("niebla"):
		n.queue_free()
	await j._esperar(1.0)   # (al irse vuelve a encender lo que habia apagado)
	var todos: Array = get_tree().get_nodes_in_group(&"ordena_por_pie").filter(func(n): return (n as Node2D).is_visible_in_tree())
	print("[ver] altos: %d" % todos.size())
	# primero los que tienen otro al lado (arboles juntos, arbol y seta)
	var copia: Array = todos.duplicate()   # (sort_custom mueve 'todos' mientras compara)
	var cerca := func(a):
		var m: float = INF
		for b in copia:
			if b != a:
				m = minf(m, (a as Node2D).global_position.distance_to((b as Node2D).global_position))
		return m
	todos.sort_custom(func(a, b): return cerca.call(a) < cerca.call(b))
	var k: int = 0
	var hechos: Array = []
	for t in todos:
		var p: Vector2 = (t as Node2D).global_position
		if k >= 4 or hechos.any(func(q): return (q as Vector2).distance_to(p) < 250.0):
			continue
		hechos.append(p)
		j.apartar_enemigos()
		await _ir(p + Vector2(0, 60))
		# uno por detras, otro por delante y otro al lado (a mano: solo es la foto)
		var gente: Array = get_tree().get_nodes_in_group("munecos_jugador").filter(func(m): return (m as Node2D).is_visible_in_tree() and (m as Node2D).get_canvas_layer_node() == null)
		var sitios: Array = [Vector2(6, -44), Vector2(-10, 26), Vector2(38, -6), Vector2(-40, -20)]
		get_tree().paused = true   # (que el grupo no se recoloque solo; asi tambien se ve que en pausa se ordena)
		for i in mini(gente.size(), sitios.size()):
			(gente[i] as Node2D).get_parent().global_position = p + sitios[i]
		await j._esperar(0.4)
		await _foto("orden_%d" % k)
		print("[ver] orden %d en %s: %s" % [k, p.round(), gente.map(func(m): return [(m as Node2D).global_position.y, (m as Node2D).z_index])], " cosa z ", (t as Node2D).z_index)
		get_tree().paused = false
		k += 1


func _pelea() -> void:
	var e: Node2D = null
	for _w in 60:
		for x in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(x) and (x as Node2D).is_inside_tree() and (x as Node2D).global_position.x > 0.0:
				e = x
		if e != null:
			break
		await j._esperar(1.0)
	if e == null:
		print("[ver] FALLA: sin enemigos")
		return
	await _ir(e.global_position + Vector2(40, 0))
	var combat: Node = await j.pelear(e)
	if combat == null:
		print("[ver] FALLA: no hay pelea")
		return
	await j._esperar(2.0)
	await _foto("pelea")
	var tm = combat.turno_mapa
	var jug: Node2D = _jug()
	var donde: Vector2 = jug.global_position
	var cuenta: Dictionary = {}
	var pausa: bool = get_tree().paused
	for b in _suelo().get_parent().find_children("*", "StaticBody2D", true, false):
		var q: String = String(b.name)
		if q in ["Muros", "Choque"] or b is AnimatableBody2D:
			continue
		if q.begins_with("@"):
			q = "suelto de %s" % b.get_parent().get_class() + " " + String(b.get_parent().name).left(12)
		for col in b.get_children():
			if not (col is CollisionShape2D) or col.disabled:
				continue
			var p: Vector2 = (col as Node2D).global_position - Vector2(0, 11)
			if not cuenta.has(q):
				cuenta[q] = [0, 0]
			cuenta[q][0] += 1
			if not tm._sobre_suelo(p, jug):
				cuenta[q][1] += 1
	print("[ver] CHOQUES en la pelea del cliente (pausa %s) [formas, chocan]: %s; donde estoy se puede: %s" % [pausa, cuenta, tm._sobre_suelo(donde, jug)])
