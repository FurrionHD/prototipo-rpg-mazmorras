# ============================================================
# PUDRIRSE Y MORIR: lo que queda, podrido, morir, estados fuera, aspecto de red, quitar al muerto, crias y desvanecer
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted


var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


# UN turno de estados cada Game.estados_mapa.SEG_POR_TURNO_FUERA segundos: cobra el DoT, baja las duraciones y
# expira lo que se acabe. Al bicho SI lo mata (a diferencia del jugador, que se queda a 1): huir con
# el veneno puesto y que se muera solo por el pasillo es justo lo que hace que envenenar sirva para
# algo cuando la pelea se te va de las manos. Al caer queda como CADAVER normal, con su cristal
# extraible; lo que no da es excelia, porque la excelia se reparte en la pantalla de combate y aqui
# no hay pantalla.
func _tick_estados_fuera(delta: float) -> void:
	_bicho._reloj_estados += delta
	if _bicho._reloj_estados < Game.estados_mapa.SEG_POR_TURNO_FUERA:
		return
	_bicho._reloj_estados -= Game.estados_mapa.SEG_POR_TURNO_FUERA
	var dano: float = 0.0
	var quedan: Array = []
	var insts: Array = []
	for d in _bicho.estados_restantes:
		insts.append(StatusEffects._TInstancias.instancia_de_dict(d))
	var arde: Dictionary = StatusEffects.brasas_que_arden(insts)
	for inst in insts:
		if inst == null:
			continue
		if not (arde.has(inst.id()) and arde[inst.id()] != inst):   # de las quemaduras, solo arde la mas fuerte
			dano += inst.dot_damage()
		inst.turns -= 1
		if inst.turns > 0:
			quedan.append(StatusEffects._TInstancias.dict_de_instancia(inst))
	_bicho.estados_restantes = quedan
	if dano <= 0.0:
		return
	# Sin vida arrastrada (nunca peleo) el DoT no tiene de donde morder: se le pone su vida entera y
	# se le resta de ahi.
	if _bicho.hp_restante < 0.0:
		_bicho.hp_restante = float(_bicho.data.crear_combatant(_bicho.current_t, _bicho.mutante, _bicho.es_boss, &"", PisoVivo.numero_de(_bicho)).max_hp)
	_bicho.hp_restante -= dano
	print("[estado] %s sufre %.1f por el mapa | HP %.1f" % [_bicho.data.enemy_name, dano, _bicho.hp_restante])
	if _bicho.hp_restante <= 0.0:
		_bicho.hp_restante = 0.0
		print("[estado] %s se muere de lo que llevaba encima" % _bicho.data.enemy_name)
		_bicho.morir()


# La cria se derrite (su 'muerte', que es un charco) y se funde. Sin cadaver: el nodo se libera y su
# _exit_tree quita los espejos de las demas maquinas.
func _deshacer_cria() -> void:
	_bicho._dead = true
	_bicho.set_physics_process(false)
	_bicho.velocity = Vector2.ZERO
	_bicho.remove_from_group("enemy")
	var anim := StringName("muerte_%d" % SpriteLienzo.dir8(_bicho._facing)) if _bicho._facing != Vector2.ZERO else &"muerte_0"
	if _bicho._sprite.sprite_frames != null and _bicho._sprite.sprite_frames.has_animation(anim):
		_bicho._sprite.speed_scale = 1.0
		_bicho._sprite.play(anim)
	var t: Tween = _bicho.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # tambien con el mundo en pausa (una pelea abierta)
	t.tween_interval(0.8)
	t.tween_property(_bicho, "modulate:a", 0.0, 0.6)
	t.tween_callback(_bicho.queue_free)
