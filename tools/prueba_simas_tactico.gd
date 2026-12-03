# LAS SIMAS EN EL TACTICO (30/09): miconido y chupasimas. Sin ventana:
#   godot --headless --path . res://tools/prueba_simas_tactico.tscn
# Alcances, la Bocanada del miconido que se queda como nube, y la Sanguijuela pegada del chupasimas: se pega al
# que le entra el Adherirse, va con el a donde ande, no anda por su cuenta, le chupa en su turno y se despega por
# turnos, a golpes (25%) o aturdida. Acaba con BIEN/MAL.
extends Node

var sala = null   # su sala: tools/prueba_sala_propia.gd

const ENEMIGOS := ["miconido", "chupasimas", "chillon", "polilla"]
const ALCANCES := {"miconido": 20.0, "chupasimas": 15.0, "chillon": 15.0, "polilla": 20.0}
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


func _segundos(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _correr() -> void:
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala y la pelea se abre por donde la abre ella.
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_simas_tactico", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	for i in ENEMIGOS.size():
		sala.poner("res://scenes/actors/enemy/%s.tres" % ENEMIGOS[i],
			Vector2(-120 + 160 * i, 60), {})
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
	if al.size() < 2:
		print("MAL: hacen falta dos de los tuyos y hay %d" % al.size())
		get_tree().quit(1)
		return
	for a in al:
		a.max_hp = 99999.0
		a.current_hp = 99999.0
	for e in combat._enemies:
		var ed: EnemyData = t.cuerpo_de(e).get("data") if t.cuerpo_de(e) != null else null
		if ed == null:
			continue
		var clave: String = String(ed.resource_path).get_file().get_basename()
		if not ALCANCES.has(clave):
			continue
		print("--- %s (alcance %.0f) ---" % [clave, t.alcance_de(e)])
		_ver(is_equal_approx(t.alcance_de(e), _alcance_esperado(ed, clave)), "alcance del basico %.0f" % _alcance_esperado(ed, clave))
		var pe: Vector2 = t.pies_de(e)
		if clave == "miconido":
			_colocar(t, al, [pe + Vector2(t.radio_pisa(e) + 14, 0), pe + Vector2(-220, 40)])
			await _esperar(2)
			var esp: AbilityData = load("res://resources/abilities/miconido_esporas.tres")
			var rep: Array = t.formas_golpe._reparto_en(esp, e, t.formas_golpe.forma_de(esp, e, pe))
			_ver(rep.size() == 1 and rep[0]["c"] == al[0], "la Bocanada pilla al de al lado y no al de lejos")
			combat.enemigos._enemy_use_ability(e, esp, al[0])
			combat._fx.arrancar_cola()
			await _segundos(1.0)
			# (07/10: desde el 06/10 los charcos van por clave, varios por enemigo: se busca el de ESTE miconido)
			var nubes: Array = t._charcos.values().filter(func(ch): return ch["dueno"] == e)
			_ver(nubes.size() == 1 and roundi(nubes[0]["f"].apertura) == 2, "la nube se queda (estilo 2)")
			for _k in 2:
				t.charcos.charcos_turno_enemigo(e)
			_ver(not t._charcos.has(e), "la nube se va a los 2 turnos del miconido")
			await _probar_pasiva(combat, t, e, al, StatusEffects.Id.VENENO, "el miconido envenena")
		if clave == "chupasimas":
			await _probar_pegada(combat, t, e, al)
		if clave == "chillon":
			await _probar_chillon(combat, t, e, al)
		if clave == "polilla":
			await _probar_polilla(combat, t, e, al)
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


func _probar_pegada(combat, t, e, al: Array) -> void:
	var adh: AbilityData = load("res://resources/abilities/chupasimas_adherirse.tres")
	var pe: Vector2 = t.pies_de(e)
	var presa = al[0]
	_colocar(t, al, [pe + Vector2(50, 0), pe + Vector2(-240, 60)])
	await _esperar(2)
	var plan: Dictionary = t.ataque_enemigo.mejor_apunte(e, adh, presa)
	_ver(int(plan["n"]) >= 1, "el Adherirse llega de un salto (pilla a %d)" % int(plan["n"]))
	# Puede fallar (esquiva): se repite hasta que entre.
	for _k in 30:
		combat.enemigos._enemy_use_ability(e, adh, presa)
		combat._fx.arrancar_cola()
		await _segundos(0.6)
		if t.agarres.pegada_de(e) != null:
			break
	_ver(t.agarres.pegada_de(e) == presa, "el Adherirse entra y se queda pegada a su presa")
	if t.agarres.pegada_de(e) == null:
		return
	_ver(presa.pegado() and e.pegado(), "los dos llevan la Sanguijuela")
	_ver(t.radio_de(e) == 0.0 and t.radio_de(presa) > 0.0, "la sanguijuela no anda y la presa si")
	# (11/10) LA PELEA SIGUE CORRIENDO y los demas enemigos rodean (andan mas que antes, con la pelea en pausa mientras):
	# se espera a un turno de los tuyos, que es cuando no se mueve nadie mas, para que su pose y su turno no caigan a
	# mitad del paseo de otro.
	await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0)
	await _segundos(0.8)
	_ver(t.pies_de(presa).distance_to(t.pos_de(e) + t.agarres._pegadas[e]["bajo"]) < 4.0, "va a los pies de su presa")
	# La presa anda: la lleva encima.
	var lejos: Vector2 = t.pies_de(presa) + Vector2(-60, 30)
	t._colocar(presa, t.cuerpo_de(presa), lejos - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	await _esperar(3)
	_ver((t.pos_de(e) + t.agarres._pegadas[e]["bajo"]).distance_to(lejos) < 4.0, "la presa anda y se la lleva encima")
	var sp = t.cuerpo_de(e).get("_sprite")
	_ver(t.agarres._vis_pegadas.has(t.cuerpo_de(e)) and sp is Node2D and (sp as Node2D).position.y < t.agarres._vis_pegadas[t.cuerpo_de(e)]["base"].y,
		"su dibujo va subido a la altura del pecho")
	# (Con un horneado de antes del 30/09 no la tiene, y se queda como estaba: no es un fallo.)
	var tiene: bool = sp is AnimatedSprite2D and (sp as AnimatedSprite2D).sprite_frames.has_animation(&"adherido_0")
	print("  anim ahora: %s (el horneado %s 'adherido')" % [str((sp as AnimatedSprite2D).animation), "tiene" if tiene else "NO tiene"])
	_ver(not tiene or String((sp as AnimatedSprite2D).animation).begins_with("adherido"),
		"en su pose de pegada ('adherido')")
	# Su turno: chupa a su presa.
	await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0)
	var hp0: float = presa.current_hp
	var hp_e0: float = e.current_hp
	e.current_hp = e.max_hp * 0.8
	t.agarres._pegadas[e]["hp"] = e.current_hp
	hp_e0 = e.current_hp
	combat.enemigos._enemy_turn(e)
	# (20/11) LOS TURNOS QUE LE QUEDAN, YA: se gastan en el momento (gastar_turno_pegada). Mirarlo tras la espera era una
	# carrera: la pelea sigue corriendo y si en esos 1,5 s le tocaba su turno de verdad, gastaba otro (desde que el turno de
	# un bicho dura lo que su animacion, 1 de cada pocas).
	var quedan: int = int(t.agarres._pegadas[e]["turnos"]) if t.agarres._pegadas.has(e) else -1
	combat._fx.arrancar_cola()
	await _segundos(1.5)
	_ver(presa.current_hp < hp0, "en su turno le chupa (%.1f)" % (hp0 - presa.current_hp))
	_ver(e.current_hp > hp_e0, "y se cura con lo que chupa")
	_ver(t.agarres.pegada_de(e) == presa and quedan == t.agarres.PEGADA_TURNOS - 1, "le queda un turno menos (%d)" % quedan)
	# Se despega a los 3 turnos suyos.
	t.agarres.gastar_turno_pegada(e)
	t.agarres.gastar_turno_pegada(e)
	_ver(t.agarres.pegada_de(e) == null and not presa.pegado() and not e.pegado(), "a los 3 turnos se despega")
	await _segundos(0.8)
	_ver(t.pos_de(e).distance_to(t.pos_de(presa)) > 10.0, "y cae a su lado (%.0f px)" % t.pos_de(e).distance_to(t.pos_de(presa)))
	await _esperar(3)
	var sp2 = t.cuerpo_de(e).get("_sprite")
	_ver(not t.agarres._vis_pegadas.has(t.cuerpo_de(e)), "su dibujo vuelve al suelo")
	# A golpes: el 25% de su vida.
	e.current_hp = e.max_hp
	_ver(t.agarres.empezar_pegada(e, presa), "se vuelve a pegar")
	e.current_hp -= e.max_hp * 0.24
	await _esperar(3)
	_ver(t.agarres.pegada_de(e) == presa, "con el 24% de su vida no se despega")
	e.current_hp -= e.max_hp * 0.02
	await _esperar(3)
	_ver(t.agarres.pegada_de(e) == null, "con el 25% se la arrancan")
	# Aturdida.
	e.current_hp = e.max_hp
	await _segundos(0.6)
	t.agarres.empezar_pegada(e, presa)
	e.apply_status(StatusEffects.Id.ATURDIDO, 1)
	await _esperar(3)
	_ver(t.agarres.pegada_de(e) == null, "aturdida se despega")
	e.quitar_estado(StatusEffects.Id.ATURDIDO)
	# Una por presa, y no sale de la pelea.
	await _segundos(0.6)
	t.agarres.empezar_pegada(e, presa)
	var salen: Array = StatusEffects._TInstancias.estados_que_salen(presa.statuses)
	_ver(salen.filter(func(d): return int(d.get("id", -1)) == StatusEffects.Id.PEGADO).is_empty(),
		"la Sanguijuela no sale de la pelea")
	t.agarres.soltar_pegada(e, "")


func _probar_chillon(combat, t, e, al: Array) -> void:
	var chi: AbilityData = load("res://resources/abilities/chillon_chillido.tres")
	# (18/11) las ondas del Chillido pasan a pixel: el cono del chillon (SueloRoto.CHILLON_CONO, chillon_efectos_horno)
	_ver(chi.suelo_roto == SueloRoto.Tipo.CHILLON_CONO, "el Chillido lleva sus ondas en cono (suelo %d)" % chi.suelo_roto)
	var pe: Vector2 = t.pies_de(e)
	_colocar(t, al, [pe + Vector2(t.radio_pisa(e) + 30, 0), pe + Vector2(-t.radio_pisa(e) - 30, 0)])
	await _esperar(2)
	var rep: Array = t.formas_golpe._reparto_en(chi, e, t.formas_golpe.forma_de(chi, e, t.pies_de(al[0])))
	_ver(rep.size() == 1 and rep[0]["c"] == al[0], "el Chillido pilla al de delante y no al de detras")
	# El Picado: baja sobre uno de lejos, muerde y vuelve.
	# (07/10) CON LA BARRA QUIETA: la pelea seguia corriendo de fondo y a ratos le llegaba al chillon su propio turno en
	# mitad de la prueba (se cruzaban los dos Picados y fallaba con 0 px). El mapa se mueve a mano (t.tick).
	combat.set_process(false)
	# (y sin lo que el chillon hubiera empezado por su cuenta antes de pararla: con una carga o una habilidad esperando
	# media barra, el Picado salia con SU huella guardada, que apuntaba a otro sitio)
	t.caidos._cargas.erase(e)
	t.charcos._presas_carga.erase(e)
	e.charging = null
	e.retrasando = false
	e.ability_cooldowns.clear()
	var precision0: float = e.precision
	e.precision = 5.0   # (que no se los esquive todos: aqui se mira que baja y muerde)
	var pic: AbilityData = load("res://resources/abilities/chillon_picado.tres")
	# (07/10) La presa HACIA DENTRO de la zona de pelea: el salto se para donde se acaba el suelo, y con el chillon cerca
	# del borde la presa caia fuera y la prueba fallaba a ratos (0-15 px). Se busca un lado con 110 px de zona por delante.
	# (02/11) Y EL CHILLON DENTRO DE LA ZONA: lo de antes de la prueba a veces lo deja en el borde, con el nodo ya fuera; sin
	# ningun lado que valga se quedaba en la derecha, el salto no puede salir de la zona y fallaba con 0 px (2 de 10).
	if not t._en_arena(t.pos_de(e)):
		for cand in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var dentro: Vector2 = t.pos_de(e) + cand * 120.0
			if t._en_arena(dentro):
				t._colocar(e, t.cuerpo_de(e), dentro)
				await _esperar(2)
				break
	pe = t.pies_de(e)
	var lado: Vector2 = Vector2.RIGHT
	for cand in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		if t._en_arena(pe + cand * 110.0) and t._en_arena(pe + cand * 55.0):
			lado = cand
			break
	_colocar(t, al, [pe + lado * 70.0 + lado.orthogonal() * 10.0, pe - lado * 240.0])
	await _esperar(2)
	var antes: Vector2 = t.pos_de(e)
	var hp0: float = al[0].current_hp
	var lejos_max: float = 0.0
	combat.enemigos._enemy_use_ability(e, pic, al[0])
	combat._fx.arrancar_cola()
	# (07/10) 1,2 s DE RELOJ y no 120 fotogramas: sin ventana los fotogramas van tan deprisa que a veces se acababan
	# antes de que el chillon hubiera saltado (la prueba fallaba a ratos con 0-15 px).
	# (21/11) Y SIN RELOJ FIJO: desde que el golpe espera a la animacion del bicho (CombatFX._TGestosFx.hoja_cuerpo) el salto sale
	# cuando la hoja llega a su fotograma, y con el PC cargado (banco 5f0792a5) 1,2 s no le daban ni para salir. Se espera
	# a que haga TODO (se aleja, muerde y vuelve) con un tope generoso, no a un reloj.
	var t_fin: int = Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < t_fin:
		await get_tree().process_frame
		t.tick(get_process_delta_time())
		lejos_max = maxf(lejos_max, t.pos_de(e).distance_to(antes))
		if lejos_max > 15.0 and t.pos_de(e).distance_to(antes) < 4.0 and al[0].current_hp < hp0:
			break
	print("  picado: se alejo %.0f px y acabo a %.0f px de donde estaba" % [lejos_max, t.pos_de(e).distance_to(antes)])
	_ver(lejos_max > 15.0, "el Picado baja hasta su presa (cae a su lado, no encima: 26-41 px segun el apunte)")
	_ver(t.pos_de(e).distance_to(antes) < 4.0, "y vuelve a donde estaba")
	_ver(al[0].current_hp < hp0, "y la muerde")
	e.precision = precision0
	combat.set_process(true)


func _probar_polilla(combat, t, e, al: Array) -> void:
	var ale: AbilityData = load("res://resources/abilities/polilla_aleteo.tres")
	var pe: Vector2 = t.pies_de(e)
	var r0: float = t.radio_pisa(e)
	_colocar(t, al, [pe + Vector2(r0 + 10, 0), pe + Vector2(r0 + 50, 0)])
	await _esperar(2)
	var rep: Array = t.formas_golpe._reparto_en(ale, e, t.formas_golpe.forma_de(ale, e, t.pies_de(al[1])))
	print("  aleteo: %s" % _txt(rep))
	var esc_cerca: float = -1.0
	var esc_lejos: float = -1.0
	for d in rep:
		if d["c"] == al[0]: esc_cerca = float(d["escala"])
		if d["c"] == al[1]: esc_lejos = float(d["escala"])
	_ver(esc_cerca > esc_lejos and esc_lejos > 0.0, "el Aleteo por tramos: cerca %.2f, lejos %.2f" % [esc_cerca, esc_lejos])
	_ver(ale.tramos_bajan_prob, "y lejos ciega menos (tramos_bajan_prob)")
	var nube: AbilityData = load("res://resources/abilities/polilla_nube.tres")
	_colocar(t, al, [pe + Vector2(r0 + 20, 0), pe + Vector2(-r0 - 30, 10)])
	await _esperar(2)
	var rep_n: Array = t.formas_golpe._reparto_en(nube, e, t.formas_golpe.forma_de(nube, e, pe))
	_ver(rep_n.size() == 2, "la Nube pilla a todos los de alrededor (%d)" % rep_n.size())
	await _probar_pasiva(combat, t, e, al, StatusEffects.Id.CEGUERA, "la polilla ciega")


# LA PASIVA AL SER GOLPEADO: de cerca, tarde o temprano le pone el estado; de lejos nunca.
func _probar_pasiva(combat, t, e, al: Array, estado: int, que: String) -> void:
	var pe: Vector2 = t.pies_de(e)
	var quien = al[0]
	_colocar(t, al, [pe + Vector2(t.radio_pisa(e) + 12, 0), pe + Vector2(-240, 60)])
	await _esperar(2)
	quien.quitar_estado(estado)
	var veces: int = 0
	for _k in 80:
		# UNA TIRADA POR ACCION (09/10, Combat._pasiva_hecha): cada vuelta es un golpe de otra accion.
		combat.final_pelea._pasiva_hecha.clear()
		combat.pasivas_golpe._pasiva_al_golpearle(e, quien)
		veces += 1
		if quien.has_status(estado):
			break
	_ver(quien.has_status(estado), "%s al pegarle de cerca (a los %d golpes)" % [que, veces])
	quien.quitar_estado(estado)
	_colocar(t, al, [pe + Vector2(160, 0), pe + Vector2(-240, 60)])
	await _esperar(2)
	for _k in 80:
		combat.final_pelea._pasiva_hecha.clear()
		combat.pasivas_golpe._pasiva_al_golpearle(e, quien)
	_ver(not quien.has_status(estado), "y de lejos nunca")
	quien.quitar_estado(estado)
	await _segundos(0.5)


func _txt(rep: Array) -> String:
	var out: Array = []
	for d in rep:
		out.append("%s x%.2f" % [d["c"].nombre, float(d["escala"])])
	return "[%s]" % ", ".join(out)


func _colocar(t, al: Array, sitios: Array) -> void:
	for i in al.size():
		var s: Vector2 = sitios[i] if i < sitios.size() else sitios[0] + Vector2(-260 - 40 * i, 90)
		t._colocar(al[i], t.cuerpo_de(al[i]), s - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))


# El MARCADO A MANO por el jefe (09/10, EnemyData.alcance_marcado) manda sobre la tabla de antes.
func _alcance_esperado(ed: EnemyData, clave: String) -> float:
	return ed.alcance_real() if ed.alcance_marcado > 0.0 else float(ALCANCES[clave])
