# EL REY SLIME EN LA ZONA DE COMBATE (17/12, playtest): 1) el Aplastamiento lo MUEVE y echa a un lado a los que pilla
# debajo; 2) los anillos de la Marea corrosiva: el de dentro es el grande, y daño y dibujo usan la misma medida;
# 3) ningun enemigo puede poner el cuerpo fuera de la zona; 4) el ataque que se ve por la red es el de verdad.
#   godot --headless --path . res://tools/prueba_rey_en_la_zona.tscn
extends Node

var sala = null   # su sala: tools/prueba_sala_propia.gd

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


func _esperar_a(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > tope_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _correr() -> void:
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala y la pelea se abre por donde la abre ella.
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_rey_en_la_zona", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	sala.poner("res://scenes/actors/enemy/rey_slime.tres", Vector2(-220, 70), {})
	await _esperar(25)
	if not (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	var combat: Node = null
	await _esperar(5)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	if combat == null:
		print("MAL: la pelea no es tactica")
		get_tree().quit(1)
		return
	var t = combat.turno_mapa
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0):
		print("MAL: no llego un turno de los tuyos")
		get_tree().quit(1)
		return
	var al: Array = combat._aliados
	for a in al:
		a.max_hp = 99999.0
		a.current_hp = 99999.0
	var e: Combatant = combat._enemies[0]
	e.max_hp = 99999.0
	e.current_hp = 99999.0
	var arena = t._arena()
	const Limite := preload("res://scripts/ui/tactico/limite_arena.gd")

	print("1) el Aplastamiento")
	var apl: AbilityData = load("res://resources/abilities/rey_slime_aplastamiento.tres")
	var movidos: int = 0
	for vuelta in 4:
		var pe: Vector2 = t.pies_de(e)
		var mia: Rect2 = t.bulto_de(e)
		var dir: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][vuelta]
		var lejos: float = (mia.size.x if dir.y == 0.0 else mia.size.y) * 0.5 + 24.0
		for i in al.size():
			_colocar(t, al[i], pe + dir * lejos + dir.orthogonal() * (26.0 * i))
		await _esperar(3)
		e.ability_cooldowns.clear()
		combat.enemigos._enemy_use_ability(e, apl, al[0])
		await _esperar_a(func() -> bool: return t.crias._deslices.is_empty() and t._tirones.is_empty(), 8.0)
		await get_tree().create_timer(0.8).timeout
		var anda: float = t.pies_de(e).distance_to(pe)
		print("     hacia %s: %.0f px" % [dir, anda])
		movidos += 1 if anda > 12.0 else 0
		var encima: Array = al.filter(func(a): return t.bulto_de(e).grow(-3.0).intersects(t.bulto_de(a)))
		_ver(encima.is_empty(), "nadie se queda debajo (%d)" % encima.size())
		_ver(Limite.sale(arena, t.bulto_de(e), t.pos_de(e), 0.0) <= 0.5, "y cae dentro de la zona")
	_ver(movidos >= 3, "se desplaza (%d de 4)" % movidos)

	print("2) la Marea")
	var marea: AbilityData = load("res://resources/abilities/rey_slime_marea.tres")
	var f = t.formas_golpe.forma_de(marea, e, t.pies_de(e))
	var r: Array = [f.radio_tramo(0), f.radio_tramo(1), f.radio_tramo(2)]
	print("     anillos hasta %s" % str(r))
	_ver(r[0] - f.dentro > (r[1] - r[0]) * 2.0 and r[0] - f.dentro > (r[2] - r[1]) * 2.0, "el de dentro es el grande")
	for k in 3:
		_ver(f.tramo_de(Rect2(f.centro + Vector2(r[k] - 1.5, 0.0), Vector2(0.5, 0.5))) == k, "el anillo %d pega hasta su raya" % k)

	print("3) el limite de la zona")
	var cu: Node2D = t.cuerpo_de(e)
	var fuera: int = 0
	var vale: int = 0
	for x in range(-400, 401, 8):
		for y in range(-400, 401, 8):
			var p: Vector2 = t.pos_de(e) + Vector2(x, y)
			if t._puede_estar(p, cu):
				vale += 1
				var caja: Rect2 = t.bulto_de(e)
				caja.position += p - t.pos_de(e)
				if Limite.sale(arena, caja, p, 0.0) > 0.5:
					fuera += 1
	_ver(vale > 0 and fuera == 0, "de %d sitios donde puede ponerse, %d fuera" % [vale, fuera])

	print("4) el ataque que viaja")
	var yo: Combatant = al[0]
	var n: Array = CombateDetalle.numeros_aliado(yo)
	var man := Combatant.new("maniqui", 1, Abilities.new(), 0.0, 0.0, 0.0, 0.0)
	man.ataques_vistos = n.slice(CombateDetalle.NUMEROS_TAM)
	_ver(yo.atk() > 0.0 and absf(float(man.ataques_vistos[0]) - yo.atk()) < 0.01, "el ataque llega entero (%.1f)" % yo.atk())
	var golpe: AbilityData = load("res://resources/abilities/aplastamiento.tres")
	_ver(absf(golpe._ref_de(man, false) - golpe._ref_de(yo, false)) < 0.01, "la ficha calcula igual en las dos partes (%.1f / %.1f)" % [golpe._ref_de(man, false), golpe._ref_de(yo, false)])

	print("=== FIN: %s ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


func _colocar(t, a, pies: Vector2) -> void:
	t._colocar(a, t.cuerpo_de(a), pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
