# LOS MUTANTES DEL SLIME VENENOSO (06/10): el SLIME PESTILENTE en la pelea del mapa. ACIDO EN LA PIEL (al pegarle cuerpo a
# cuerpo, Debil; aqui con la probabilidad forzada), las NUBES (Escupitajo y Exhalar, a la vez, cada una en su hueco), las
# BURBUJAS FLOTANTES (atravesarla revienta encima; si no, revienta sola) y REVENTAR AL MORIR (deja su nube). Sin ventana:
#   godot --headless --path . res://tools/prueba_mut_veneno.tscn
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


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _burbujas(tm) -> Array:
	var r: Array = []
	for k in tm._charcos:
		if tm._charcos[k].get("burbuja", false):
			r.append(k)
	return r


func _correr() -> void:
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala y la pelea se abre por donde la abre ella.
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_mut_veneno", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	sala.poner("res://scenes/actors/enemy/slime_veneno.tres", Vector2(70, 0), {})
	await _esperar(25)
	var nodo = get_tree().get_nodes_in_group("enemy")[0]
	# Muta de verdad, paso a paso: venenoso -> miasma -> pestilente (el sprite y el humo se cambian solos).
	nodo.mutar(0.0)
	_ver(nodo.mutacion == &"miasma", "el venenoso muta en slime de miasma")
	nodo.mutar(0.0)
	_ver(nodo.mutacion == &"pestilente", "y el miasma en slime pestilente")
	await _esperar(5)
	if not (await sala.pelear([nodo], false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(8)
	var combat: Node = null
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var tm = combat.turno_mapa
	var e: Combatant = combat._enemies[0]
	var al: Combatant = combat._aliados[0]
	print("enemigo: %s (grado %d, ataque %.1f, %d habilidades)" % [e.nombre, e.grado_mut, e.atk(), e.habilidades.size()])
	_ver(e.nombre == "Slime pestilente", "en la pelea es el slime pestilente")
	_ver(e.acido_piel and is_equal_approx(e.acido_prob, 0.3) and e.revienta_al_morir != null, "trae acido en la piel (30 %) y revienta al morir")
	_ver(e.habilidades.size() == 5, "con sus 5 ataques")
	var cu_e: Node2D = tm.cuerpo_de(e)
	var spr = cu_e.get("_sprite")
	_ver(spr != null and spr.get_node_or_null("HumoToxico") != null and spr.get_node("HumoToxico").modo == 2,
		"lleva las burbujas al azar por el cuerpo (HumoToxico modo 2)")
	_ver(spr != null and spr.sprite_frames != null and spr.sprite_frames.has_animation(&"soltar_burbujas_0"),
		"su sprite es el del pestilente (tiene soltar_burbujas)")

	print("1) acido en la piel: le pegas cuerpo a cuerpo")
	var cu_a: Node2D = tm.cuerpo_de(al)
	# Pegado a su posicion en el TABLERO (tm._pos), que es con la que se mide el cuerpo a cuerpo, y no a su figura: la
	# pelea sigue corriendo y, con el PC cargado (la bateria entera), la figura podia ir a mitad de un paso y el acido
	# lo veia lejos (fallo 1 vez de 4 el 19/10).
	cu_a.global_position = (tm._pos[e] as Vector2) + Vector2(-34, 0)
	tm._pos[al] = cu_a.global_position
	e.acido_prob = 1.0
	al.status_resist = 0.0
	print("    (ya tirada en esta accion: %s)" % combat.final_pelea._pasiva_hecha.has(e))
	combat.final_pelea._pasiva_hecha.clear()   # un golpe nuevo: la pelea sigue corriendo y pudo pegarle alguien antes
	# DADO FIJO (23/10): ningun estado entra seguro (StatusEffects.PROB_TECHO, 95 %), y sin esto fallaba 1 de cada 20.
	seed(4242)
	combat.pasivas_golpe._pasiva_al_golpearle(e, al)
	_ver(al.has_status(StatusEffects.Id.DEBIL), "le deja Debil")

	print("2) las dos nubes a la vez (Escupitajo y Exhalar)")
	var esc: AbilityData = load("res://resources/abilities/slime_escupitajo_pestilente.tres")
	var exh: AbilityData = load("res://resources/abilities/slime_exhalar_pestilente.tres")
	tm.charcos.poner_charco(e, esc, CombatFormas.circulo(cu_e.global_position + Vector2(60, 40), 12.0))
	tm.charcos.poner_charco(e, exh, CombatFormas.circulo(tm.pies_de(e), exh.forma_radio))
	var cod: int = tm.huellas_red._cod(e)
	_ver(tm._charcos.has("charco6_%d" % cod) and tm._charcos.has("charco7_%d" % cod), "estan las dos, cada una en su hueco")
	_ver(is_equal_approx((tm._charcos["charco6_%d" % cod]["f"]).radio, 35.0), "la del Escupitajo tiene su radio (35)")

	print("3) burbujas flotantes")
	var bur: AbilityData = load("res://resources/abilities/slime_burbujas_pestilentes.tres")
	var n: int = tm.charcos.poner_burbujas(e, bur)
	var claves: Array = _burbujas(tm)
	print("    suelta %d" % n)
	_ver(n >= 2 and n <= 4 and claves.size() == n, "suelta entre 2 y 4")
	var ok_dist: bool = true
	for k in claves:
		var d: float = (tm._charcos[k]["f"]).centro.distance_to(tm.pies_de(e))
		if d > 141.0:
			ok_dist = false
	_ver(ok_dist, "todas a 140 px o menos de el")
	# La atraviesas: te revienta encima.
	var k0: String = claves[0]
	var c0: Vector2 = (tm._charcos[k0]["f"]).centro
	var hp0: float = al.current_hp
	tm.charcos_vista._pisar_si(al, c0 - Vector2(40, 0), c0 + Vector2(40, 0))
	print("    al atravesarla le quita %.1f (magica desde el 08/10: su Magia x burbuja_dano contra tu defensa magica)" % (hp0 - al.current_hp))
	_ver(not tm._charcos.has(k0), "atravesada, ya no esta")
	_ver((hp0 - al.current_hp) > 0.5, "y le hace daño (magico)")
	# Las demas, solas al acabarse sus turnos.
	for k in _burbujas(tm):
		tm._charcos[k]["turnos"] = 1
	tm.charcos.charcos_turno_enemigo(e)
	_ver(_burbujas(tm).is_empty(), "las que nadie toca revientan solas")

	print("4) revienta al morir (playtest 08/10: la nube no envenenaba a quien lo mata cuerpo a cuerpo)")
	# Pegado a el, como quien le acaba de pegar con la espada: a un paso de su borde.
	for dx in range(10, 200, 2):
		cu_a.global_position = cu_e.global_position + Vector2(-dx, 0)
		tm._pos[al] = cu_a.global_position
		if tm.hueco_entre(al, e) >= 20.0:
			break
	print("    hueco %.1f px, centro a centro %.1f px" % [tm.hueco_entre(al, e), tm.pies_de(al).distance_to(tm.pies_de(e))])
	al.statuses.clear()
	tm.charcos_vista._pisado.clear()
	var caja: Rect2 = tm.bulto_de(e)
	var r_esperado: float = 45.0 + maxf(caja.size.x, caja.size.y) * 0.5
	e.current_hp = 0.0
	combat.muertes._morir_enemigo(e)
	await _esperar(5)
	var muerte: String = "charco8_%d" % cod
	_ver(tm._charcos.has(muerte), "deja su nube en el suelo, con SU codigo")
	if tm._charcos.has(muerte):
		var rr: float = (tm._charcos[muerte]["f"]).radio
		print("    radio de la nube %.1f (45 desde el borde = %.1f)" % [rr, r_esperado])
		_ver(is_equal_approx(rr, r_esperado) and int(tm._charcos[muerte]["turnos"]) == 3,
			"de radio 45 desde el borde de su cuerpo y 3 turnos")
	_ver(al.has_status(StatusEffects.Id.VENENO), "quien lo mata cuerpo a cuerpo respira la nube al momento: Veneno")
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
