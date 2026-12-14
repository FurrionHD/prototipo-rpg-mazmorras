# EL SET ESTAMPIDA, la runa del Minotauro (14/12; memoria minotauro-mutante), con una pelea de verdad en la sala:
#   1) el set, su runa (la suelta el Minotauro), su texto y su glifo; con 2 armas runadas, el efecto con sus numeros
#   2) el toro: arrolla a los de la linea y a los de los lados no, hace el 40 % del Ataque, empuja, y uno por accion
#   3) con un hechizo, del Ataque magico; sin el set, nada
#   4) su suelo viaja al jugador y no lo toma por cosa de un enemigo (los golpes esperan a que llegue el toro)
extends Node

const RATA := "res://scenes/actors/enemy/rata.tres"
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


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _correr() -> void:
	print("1) EL SET")
	var sd: RunaSetData = Runas.set_por_id(&"minotauro")
	_ver(sd != null and sd.nombre == "Estampida" and sd.tipo == RunaSetData.Tipo.ARMA and sd.material != null and sd.nucleo != null, "existe, de arma, con su coste")
	_ver((load("res://scenes/actors/enemy/guardian_rango.tres") as EnemyData).drop_runa == sd.runa, "su runa la suelta el Minotauro")
	var txt: String = Runas.efecto_txt(sd)
	print("     «%s»" % txt)
	_ver(txt.contains("25 %") and txt.contains("40 %"), "su texto, con sus numeros")
	_ver(CeldaObjeto.GLIFO_SET.has(&"minotauro") and CeldaObjeto.tonos_glifo(&"minotauro", Color.RED)["+"] == Color8(255, 190, 74), "su glifo (la testuz) con sus tonos")
	var sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_estampida", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	for x in [70, 110, 150]:
		sala.poner(RATA, Vector2(x, 0), {})
	sala.poner(RATA, Vector2(110, 90), {})
	await _esperar(25)
	var combat = await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)
	if combat == null:
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(8)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var tm = combat.turno_mapa
	var p: Combatant = combat._aliados[0]
	combat._player = p
	var base: Vector2 = tm.pies_de(p)
	var sitios := [Vector2(60, 0), Vector2(100, 0), Vector2(140, 0), Vector2(100, 80)]
	for i in 4:
		var e: Combatant = combat._enemies[i]
		e.max_hp = 100000.0
		e.current_hp = 100000.0
		tm._colocar(e, tm.cuerpo_de(e), tm.cuerpo_de(e).global_position + base + sitios[i] - tm.pies_de(e))
	await _esperar(2)
	print("2) EL TORO")
	var es: Array = combat._enemies.duplicate()
	combat.efectos._fx_golpe(p, es[0], 5.0, false, false)
	_ver(combat.estampida._victima == null, "sin el set no salta nunca")
	p.runa_estampida_prob = 1.0
	p.runa_estampida_dano = 0.4
	p.runa_estampida_empuja = 20.0
	combat.efectos._fx_golpe(p, es[0], 5.0, false, false)
	combat.efectos._fx_golpe(p, es[1], 5.0, false, false)
	_ver(combat.estampida._victima == es[0], "salta con el primer golpe, y uno por accion")
	tm._tirones.clear()
	combat.estampida.al_acabar()
	var d: Array = es.map(func(e): return e.max_hp - e.current_hp)
	print("     daño: %s (Ataque %.1f)" % [d.map(func(x): return snappedf(x, 0.1)), p.atk()])
	_ver(d[0] > 0.0 and d[1] > 0.0 and d[2] > 0.0 and d[3] == 0.0, "arrolla a los tres de la linea y al de al lado no")
	_ver(tm._tirones.size() == 3 and float(tm._tirones[0]["px"]) == -20.0, "y los empuja")
	_ver(combat.estampida._victima == null, "el toro no suelta otro toro")
	print("3) CON UN HECHIZO")
	p.magic_amp = 8.0
	var fis: float = 0.0
	var mag: float = 0.0
	for _i in 60:
		fis += float(combat.estampida._dano(p, es[0], false)["damage"])
		mag += float(combat.estampida._dano(p, es[0], true)["damage"])
	print("     media: con un golpe %.1f, con un hechizo %.1f" % [fis / 60.0, mag / 60.0])
	combat.estampida.es_hechizo()
	_ver(combat.estampida._magico and not is_equal_approx(fis, mag), "sale con el Ataque magico")
	combat.estampida.al_acabar()
	_ver(not combat.estampida._magico, "y a la accion siguiente ya no")
	print("4) SU SUELO")
	var T = SueloRoto.Tipo.INMORTAL_ESTAMPIDA
	var f = CombatFormas.linea(base, Vector2.RIGHT, 200.0, 30.0)
	_ver(not SueloRoto.es_de_enemigo(T), "no es de un enemigo (los golpes esperan al toro)")
	_ver(SueloRoto.retraso(f, base + Vector2(140, 0), T) > SueloRoto.retraso(f, base + Vector2(60, 0), T), "al de mas lejos le llega despues")
	var n: Node2D = SueloRoto.lanzar(tm._arena(), f, T, 7)
	_ver(n != null and n._corredores.size() == 1 and is_instance_valid(n._corredores[0]["fx"]), "su dibujo (el toro de oro)")
	await _esperar(40)
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
