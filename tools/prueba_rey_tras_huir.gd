# EL REY SLIME TRAS HUIR (playtest 16/12). 1) Se come el cristal que tiene al lado aunque este lejos de su sitio, y no sale de
# su sala a por uno lejano. 2) Se cierra la pelea a medio gesto suyo: suelta la marca y su animacion vuelve a seguirle.
#   godot --headless --path . res://tools/prueba_rey_tras_huir.tscn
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


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_rey_tras_huir", Game.reloj_pisos.PISO_ARENA):
		_ver(false, "arranca la sala")
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	for a in get_tree().get_nodes_in_group("aliado"):
		a.remove_from_group("aliado")   # invisibles para el
	var rey: Node2D = piso.crear_enemigo(load("res://scenes/actors/enemy/rey_slime.tres"), jug.global_position + Vector2(0, 200), 100.0, 1.0, 0, true)
	await _esperar(5)
	rey.set_physics_process(false)
	print("1) los cristales")
	var medio: float = Cuerpos.MEDIO_BASE + float(rey.radio_extra)
	var sitio: Vector2 = rey.global_position
	# Fuera de su sitio, como tras perseguirte: su casa a 400 px.
	rey._home = sitio + Vector2(400, 0)
	var lejos := Node2D.new()
	rey.get_parent().add_child(lejos)
	lejos.global_position = sitio + Vector2(-(medio * 4.0 + 20.0), 0)
	_ver(not rey.comer._lo_ve(lejos, lejos.global_position.distance_to(sitio)), "fuera de su sala, uno que no tiene al lado no le saca de ella")
	lejos.global_position = sitio + Vector2(-(medio * 4.0 - 10.0), 0)
	_ver(rey.comer._lo_ve(lejos, lejos.global_position.distance_to(sitio)), "uno a 1,5 veces su tamaño de su borde, si (a %d px de el)" % roundi(medio * 4.0 - 10.0))
	rey._home = sitio
	lejos.global_position = sitio + Vector2(-(100.0 * 1.15 + medio - 5.0), 0)
	_ver(rey.comer._lo_ve(lejos, lejos.global_position.distance_to(sitio)), "y en su sala, los de pegados a la pared")
	lejos.queue_free()
	rey._home = sitio + Vector2(400, 0)
	Game.al_suelo.soltar_en_suelo(_cristal(), sitio + Vector2(-(medio + 40.0), 0), 1, sala.piso.lugar)
	rey.set_physics_process(true)
	_ver(await _esperar_a(func() -> bool: return rey.comer.carga > 0.0 or rey.mutante, 8.0), "va y se lo come de verdad")
	await _esperar_a(func() -> bool: return rey._state != rey.State.COMER, 4.0)

	# EL MINOTAURO, lo mismo (todos los jefes van por la misma regla).
	var mino: Node2D = piso.crear_enemigo(load("res://scenes/actors/enemy/guardian_rango.tres"), jug.global_position + Vector2(-400, -100), 100.0, 1.0, 0, true)
	await _esperar(5)
	mino.set_physics_process(false)
	var medio_m: float = Cuerpos.MEDIO_BASE + float(mino.radio_extra)
	mino._home = mino.global_position + Vector2(400, 0)
	var al_lado := Node2D.new()
	mino.get_parent().add_child(al_lado)
	al_lado.global_position = mino.global_position + Vector2(medio_m * -4.0 + 10.0, 0)
	_ver(mino.comer._lo_ve(al_lado, al_lado.global_position.distance_to(mino.global_position)), "el Minotauro tambien ve el que tiene al lado")
	al_lado.queue_free()
	mino.queue_free()
	await _esperar(3)

	print("2) la pelea se cierra a medio gesto")
	jug.add_to_group("aliado")
	jug.global_position = rey.global_position + Vector2(90, 0)
	var combat = await sala.pelear_con_vecinos(rey, true)
	await _esperar(10)
	if combat == null or combat.get("turno_mapa") == null:
		for n in get_tree().root.get_children() + sala.capas():
			if n is CanvasLayer:
				for h in n.get_children():
					if h.get("turno_mapa") != null:
						combat = h
	if combat == null or combat.get("turno_mapa") == null:
		_ver(false, "la pelea se abre")
		return
	var tm = combat.turno_mapa
	var e: Combatant = combat._enemies[0]
	var cu: Node2D = tm.cuerpo_de(e)
	tm.gestos.gesto_bicho_en_mapa(e, &"basico", -1.0)
	_ver(cu != null and cu.has_meta("gesto_pelea"), "el Rey esta a medio gesto")
	tm.desmontar()
	_ver(not cu.has_meta("gesto_pelea"), "al cerrarse suelta la marca")
	_ver(is_equal_approx(cu._sprite.speed_scale, 1.0), "y su dibujo no se queda parado")
	var bien: bool = true
	for dir in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		cu._facing = dir
		cu._actualizar_animacion(dir * 40.0)
		bien = bien and String(cu._sprite.animation) == SpritesEnemigo.animacion(dir, false, true)
	_ver(bien, "y al andar mira a donde va, en las cuatro direcciones")
