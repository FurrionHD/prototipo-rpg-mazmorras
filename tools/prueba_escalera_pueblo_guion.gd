# Guion del jugador de prueba_escalera_pueblo: suelta y recoge en el pueblo, y baja y sube por la escalera.
extends "res://tools/prueba_sala_pisos_guion.gd"


func _yo() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _escalera(sube: bool) -> Node2D:
	for e in get_tree().get_nodes_in_group("escalera"):
		if bool(e.get("sube")) == sube:
			return e
	return null


func _voy_a(e: Node2D) -> void:
	Net.mover.salto_de_prueba = true
	_yo().recolocar(e.global_position + Vector2(0, 24))
	await _esperar(1.0)


func _guion() -> void:
	# --- 1) EL PUEBLO ---
	var cosa: Resource = null
	for c in Game.consumables:
		if int(Game.consumables[c]) > 0:
			cosa = c
			break
	_ok(cosa != null, "llevo algo que soltar")
	if cosa != null:
		var tenia: int = int(Game.consumables[cosa])
		var n: int = await Game.al_suelo.soltar_por_sala(cosa, 1)
		_ok(n == 1, "lo suelto en el pueblo")
		_ok(await _hasta(func(): return not Net.suelo._drops.is_empty(), 5.0), "lo veo en el suelo")
		await _esperar(0.5)
		if not Net.suelo._drops.is_empty():
			Net.suelo.solicitar_recoger(int(Net.suelo._drops.keys()[0]))
		_ok(await _hasta(func(): return Net.suelo._drops.is_empty(), 5.0), "lo recojo del suelo")
		_ok(int(Game.consumables.get(cosa, 0)) == tenia, "y vuelve a mi bolsa (%d, tenia %d)" % [int(Game.consumables.get(cosa, 0)), tenia])
	# --- 2) LA ESCALERA (dos veces: es una carrera entre canales) ---
	_ok(await _bajar(), "bajo al piso 1")
	for vez in 2:
		await _voy_a(_escalera(false))
		Net.pisos.solicitar_piso(2, false)
		_ok(await _hasta(func(): return Net._mi_lugar == "piso:2", 40.0), "bajo al 2 (vez %d)" % (vez + 1))
		await _esperar(3.0)
		_cerca(true, "al bajar aparezco junto a la SUBIDA del 2")
		await _voy_a(_escalera(true))
		Net.pisos.solicitar_piso(1, true)
		_ok(await _hasta(func(): return Net._mi_lugar == "piso:1", 40.0), "subo al 1 (vez %d)" % (vez + 1))
		await _esperar(3.0)
		_cerca(false, "al subir aparezco junto a la BAJADA del 1")


func _cerca(sube: bool, que: String) -> void:
	var e: Node2D = _escalera(sube)
	var d: float = _yo().global_position.distance_to(e.global_position) if e != null else INF
	_ok(d < 160.0, "%s (a %.0f px)" % [que, d])
