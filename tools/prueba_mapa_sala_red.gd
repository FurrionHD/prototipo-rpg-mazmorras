# PRUEBA (07/12): LA LIBRETA DEL MAPA LA HACE LA SALA (posicion competitiva, paso 6; scripts/net/red/mapa_sala.gd). Bajo al
# piso 1, ando un rato, hago TRAMPA (me apunto como vistas TODAS las zonas del piso) y vuelvo al pueblo con vida: la libreta
# que me devuelve la sala solo puede traer las zonas por donde ha andado mi sombra (y las que ya tenia el mundo).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_mapa_sala_red.tscn -- nube_local
extends Node

var j = null
var malos := 0
const PISO := 1


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL  ") + t)
	if not c:
		malos += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	# El mundo de prueba tiene el piso visto entero: se le olvida la niebla (y su plano) para que haya zonas NUEVAS.
	j.preparar = func(d: SaveData) -> void:
		(d.mazmorra_persistente.get(PISO, {}) as Dictionary)["zonas_vistas"] = {}
		d.mapa_snapshot.erase(PISO)
	if not await j.arrancar("prueba_mapa_sala_red", 88, PISO):
		_ok(false, "bajo al piso %d" % PISO)
		await _fin()
		return
	j.apartar_enemigos()
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var total: int = (piso.gen.zonas as Array).size()
	var antes: Dictionary = Net.mapa.vistas_sesion(PISO).duplicate()
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var mias: Dictionary = {}
	# A UNA ZONA SIN VER (el mundo de prueba ya tiene casi todo el piso visto): me llevo alli con el salto de las pruebas.
	var nueva: int = -1
	var con_celdas: int = 0
	for z in total:
		con_celdas += 1 if not (piso.gen.zonas[z]["celdas"] as Array).is_empty() else 0
	print("  zonas con suelo: %d; libreta del mundo por piso: %s" % [con_celdas, str(Net.mapa._vistas_sesion.keys().map(func(k): return [k, (Net.mapa._vistas_sesion[k] as Dictionary).size()]))])
	for z in total:
		if not antes.has(z) and not (piso.gen.zonas[z]["celdas"] as Array).is_empty():
			nueva = z
			break
	if nueva >= 0:
		var c: Vector2i = piso.gen.zonas[nueva]["celdas"][(piso.gen.zonas[nueva]["celdas"] as Array).size() / 2]
		Net.mover.salto_de_prueba = true
		yo.recolocar((Vector2(c) + Vector2(0.5, 0.5)) * DungeonGenerator.CELDA)
		await j._esperar(1.0)
		Net.mover.salto_de_prueba = false
	for paso in [&"move_right", &"move_down", &"move_left", &"move_up", &"move_right"]:
		Input.action_press(paso)
		Input.action_press(&"correr")
		for _k in 8:
			await j._esperar(0.25)
			var z: int = piso.gen.zona_en(Vector2i((yo.global_position / DungeonGenerator.CELDA).floor()))
			if z >= 0:
				mias[z] = true
		Input.action_release(paso)
		Input.action_release(&"correr")
	await j._esperar(1.5)
	print("  zonas del piso: %d; ya vistas en el mundo: %d; pisadas ahora: %s" % [total, antes.size(), str(mias.keys())])
	# TRAMPA: me apunto como vistas TODAS las zonas del piso (su juego las captura al salir y se las manda a la sala).
	var vistas: Dictionary = Net.mapa.vistas_sesion(PISO)
	for z in total:
		vistas[z] = true
	# Vuelvo al pueblo con vida, como la puerta (door.gd): capturo, comprometo y me voy.
	Game.mapa_visto.capturar_mapa()
	Game.mapa_visto.comprometer_mapa()
	Net.pisos.viajar_al_pueblo()
	await j._hasta(func(): return Net.mapa.vistas_sesion(PISO).size() < total, 20.0)
	await j._esperar(1.0)
	var despues: Dictionary = Net.mapa.vistas_sesion(PISO)
	var colado: int = 0
	for z in despues:
		if not antes.has(z) and not mias.has(z):
			colado += 1
	print("  tras volver: %d zonas vistas (antes %d, pisadas %d, colgadas de la trampa %d)" % [despues.size(), antes.size(), mias.size(), colado])
	_ok(despues.size() < total, "la trampa no cuela: la sala no me da el piso entero (%d de %d)" % [despues.size(), total])
	_ok(colado <= 2, "solo vuelven las zonas que he pisado (%d de mas; 1-2 de borde valen)" % colado)
	var falta: int = 0
	for z in mias:
		if not despues.has(z):
			falta += 1
	_ok(nueva >= 0 and despues.has(nueva), "la zona NUEVA que he pisado (%d) la apunta la sala" % nueva)
	_ok(falta == 0 and not mias.is_empty(), "y las que he pisado SI se apuntan (%d de %d sin apuntar)" % [falta, mias.size()])
	var snap: Dictionary = Net.mapa.mapa_sesion().get(PISO, {})
	_ok((snap.get("suelo", []) as Array).size() > 0, "y su plano trae suelo (%d celdas)" % (snap.get("suelo", []) as Array).size())
	await _fin()


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
