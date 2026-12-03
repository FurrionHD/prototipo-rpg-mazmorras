# PRUEBA: ANDAR MIENTRAS APUNTAS (combate tactico). En la arena de verdad y sin ventana:
#   - apuntando y andando, el muñeco lleva la animacion de ANDAR y su reloj AVANZA (no se reinicia
#     cada fotograma, que era el personaje tieso);
#   - andando, el clic NO suelta la habilidad;
#   - al pararse, mira hacia el raton (el punto apuntado) y ya se puede soltar.
#   godot --headless --path . res://tools/prueba_andar_apuntando.tscn
extends Node

var sala = null   # su sala: tools/prueba_sala_propia.gd

var _fallos: int = 0


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _afirmar(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("[FALLA] ", que)
	else:
		print("[PASA] ", que)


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


func _correr() -> void:
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala y la pelea se abre por donde la abre ella.
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_andar_apuntando", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	sala.poner("res://scenes/actors/enemy/slime.tres", Vector2(120, 0), {})
	await _esperar(20)
	var enemigos: Array = get_tree().get_nodes_in_group("enemy")
	if not (await sala.pelear(enemigos, false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(5)
	var combat: Node = null
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var t = combat.turno_mapa
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0):
		print("MAL: no llego un turno para andar")
		get_tree().quit(1)
		return
	var ab: AbilityData = load("res://resources/abilities/temblor.tres")
	combat._player.current_energy = combat._player.max_energy
	t.apuntado.apuntar(ab)
	await _esperar(2)
	var muneco = t._cuerpo.get("_muneco")
	# ANDANDO hacia abajo (el raton se queda donde este).
	Input.action_press("move_down")
	await _esperar(6)
	var anim_1: String = muneco._anim
	var reloj_1: float = muneco._reloj
	await _esperar(12)
	var anim_2: String = muneco._anim
	var reloj_2: float = muneco._reloj
	print("andando: %s %.3f -> %s %.3f" % [anim_1, reloj_1, anim_2, reloj_2])
	_afirmar(anim_1 == anim_2 and reloj_2 > reloj_1 + 0.05 and t._andando,
		"apuntando y andando, la animacion de andar corre (no se reinicia)")
	t.apuntado._confirmar_apunte()
	await _esperar(2)
	_afirmar(t.apuntado.esta_apuntando() and combat._state == combat.State.WAITING_PLAYER,
		"andando, el clic no suelta la habilidad")
	Input.action_release("move_down")
	await _esperar(4)
	var al_raton: Vector2 = t.apuntado._raton_en_mundo() - t._cuerpo.global_position
	var mira: Vector2 = t._cuerpo.get("_facing")
	print("parado: %s | mira %s | raton %s" % [muneco._anim, str(mira), str(al_raton.normalized())])
	_afirmar(not t._andando and mira.dot(al_raton.normalized()) > 0.99, "al pararse mira hacia el raton")
	# A x2 TAMBIEN ANDA A x2 (05/11): el mismo empujon en un fotograma mueve el doble y las piernas van al doble.
	var t_atras = t   # el paso de un fotograma, a mano, para no depender de cuanto dura cada uno
	var vel_antes: float = combat._vel_pelea
	var dt_fijo: float = 1.0 / 60.0
	var medir := func(v: float) -> float:
		combat._aplicar_velocidad(v)
		var p0: Vector2 = t_atras._cuerpo.global_position
		Input.action_press("move_up")
		t_atras._tick_moviendo(dt_fijo)
		Input.action_release("move_up")
		return t_atras._cuerpo.global_position.distance_to(p0)
	var d1: float = medir.call(1.0)
	var d2: float = medir.call(2.0)
	print("paso a x1 %.2f px, a x2 %.2f px | piernas a x2: %.2f" % [d1, d2, muneco.velocidad])
	_afirmar(d1 > 0.5 and absf(d2 - 2.0 * d1) < 0.3, "a x2 el personaje anda el doble por fotograma")
	_afirmar(is_equal_approx(muneco.velocidad, 2.0), "a x2 la animacion de andar va al doble")
	combat._aplicar_velocidad(vel_antes)
	Input.action_release("move_up")
	await _esperar(3)
	t.apuntado._confirmar_apunte()
	await _esperar(3)
	_afirmar(not t.apuntado.esta_apuntando(), "quieto, el clic la suelta")
	print("[andar-apuntando] RESULTADO: %s (%d fallos)" % ["TODO BIEN" if _fallos == 0 else "HAY FALLOS", _fallos])
	get_tree().quit(1 if _fallos > 0 else 0)
