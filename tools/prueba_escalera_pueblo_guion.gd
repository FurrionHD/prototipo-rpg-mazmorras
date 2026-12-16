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
	await _puesto_no_se_suelta()
	for pj in Game.plantilla:   # el de referencia lo lleva todo puesto: que tenga algo suelto
		await Net.ficha.hacer("mejora.desequipar_todo", [pj])
	await Net.ficha.hacer("ficha.equipar_mochila", [null])
	for t in Game.owned_tools.duplicate():
		if Game.utiles.herramienta_equipada(t):
			await Net.ficha.hacer("utiles.desequipar_herramienta", [int(t.tipo)])
	await _equipo_al_suelo("en el pueblo")
	# --- 2) LA ESCALERA (dos veces: es una carrera entre canales) ---
	_ok(await _bajar(), "bajo al piso 1")
	await _equipo_al_suelo("en el piso 1")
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


# (16/12, tanda 4) ARMAS Y ARMADURAS AL SUELO, por la sala: sale de mi ficha de la sala, la ve todo el mundo y vuelve igual.
func _equipo_al_suelo(donde: String) -> void:
	for caso in [[Game.owned_weapons, "arma"], [Game.owned_armor, "armadura"], [Game.owned_mochilas, "mochila"], [Game.owned_tools, "herramienta"]]:
		var lista: Array = caso[0]
		var pieza: Resource = null
		for it in lista:
			if not Game.mejora.item_equipado(it) and preload("res://scripts/core/game/ficha_dif.gd").es_pieza(it):
				pieza = it
		if pieza == null and caso[1] in ["mochila", "herramienta"]:
			print("[P] (sin %s suelta: no se prueba)" % caso[1])
			continue
		if pieza == null:
			_ok(false, "tengo un %s suelta %s" % [caso[1], donde])
			continue
		var era: Dictionary = Game.escaparate.serializar_equipo(pieza)
		var n: int = lista.size()
		_ok(bool(await Net.ficha.hacer("suelo_equipo.soltar", [pieza, _yo().global_position])), "suelto un %s %s" % [caso[1], donde])
		_ok(lista.size() == n - 1 and not lista.has(pieza), "sale de mi equipo")
		_ok(await _hasta(func(): return _pieza_en_suelo(String(era["id"])) != 0, 5.0), "y la veo en el suelo")
		_ok(not bool(await Net.ficha.hacer("suelo_equipo.soltar", [pieza, _yo().global_position])), "no la puedo soltar otra vez")
		await _esperar(0.5)
		var id: int = _pieza_en_suelo(String(era["id"]))
		Net.suelo.solicitar_recoger(id)
		Net.suelo.solicitar_recoger(id)   # dos F seguidas
		_ok(await _hasta(func(): return lista.size() >= n, 5.0), "la recojo")
		await _esperar(0.5)
		_ok(lista.size() == n and _pieza_en_suelo(String(era["id"])) == 0, "vuelve UNA y el suelo queda limpio")
		_ok(lista.size() > 0 and lista.any(func(x): return Game.escaparate.serializar_equipo(x) == era), "y es la misma (tier, rareza, mejoras, desgaste, runas)")


func _puesto_no_se_suelta() -> void:
	for pj in Game.plantilla:
		for slot in Game.mejora.EQUIP_SLOTS:
			var puesta: Resource = pj.get("equipped_" + slot)
			if puesta != null and preload("res://scripts/core/game/ficha_dif.gd").es_pieza(puesta):
				_ok(not bool(await Net.ficha.hacer("suelo_equipo.soltar", [puesta, _yo().global_position])) and pj.get("equipped_" + slot) == puesta, "lo que llevo puesto no se suelta")
				return


func _pieza_en_suelo(num: String) -> int:
	for id in Net.suelo._drops:
		var p = Net.suelo._drops[id]
		if is_instance_valid(p) and p.item != null and p.item.has_meta(Game.objetos.META_AJENA) \
				and String(p.item.get_meta(Game.objetos.META_AJENA).get("id", "")) == num:
			return int(id)
	return 0
