# PRUEBA (02/12): LOS ARBOLES DEL MARTILLO GRANDE en una pelea tactica de verdad (memoria arboles-martillo). El armazon, en
# tools/base_prueba_arbol.gd. Por habilidad, lo que tiene mecanica propia: Replica, Suelo traicionero, Contra la pared, Abrir
# para todos, lo de mientras cargas (Aguante, Imparable, Rabia contenida, Sin aviso), Segunda onda, Temblor que sigue...
#   godot --headless --path . res://tools/prueba_arbol_martillo.tscn
extends "res://tools/base_prueba_arbol.gd"

const DE := StatusEffects.Id.DERRIBADO
const VU := StatusEffects.Id.VULNERABLE


func _nombre() -> String:
	return "prueba_arbol_martillo"


func _arma_main() -> String:
	return "res://resources/weapons/martillo_grande.tres"


func _pruebas() -> void:
	await _sismico()
	await _onda()
	await _rompecorazas()
	await _guerra()
	await _temblor()


func _zonas() -> Array:
	return t._charcos.values().filter(func(ch): return String(ch.get("grande", "")) != "")


func _sismico() -> void:
	print("--- GOLPE SISMICO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var r: float = t.radio_pisa(es[0])
	await _colocar(yo, [8.0, 10.0 + r * 2.0, 400.0])
	var ab: AbilityData = _montar("golpe_sismico", ["onda_ancha", "suelo_traicionero", "onda_que_agrieta", "mareo_en_la_onda_b",
		"replica", "todos_al_suelo"])
	ab.efectos = []   # (sin el aturdido: llenaria la barra del Mareo)
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].has_status(DE) and not es[1].has_status(DE), "Todos al suelo: Derribado el del centro, y solo el")
	_ver(es[0].cargas_control(AT) == 1 and es[1].cargas_control(AT) == 1, "Mareo en la onda: 1 a cada uno")
	_ver(es[0].has_status(VU) and es[1].has_status(VU), "Onda que agrieta: menos defensa a los dos")
	_ver(es[0].has_meta(&"sin_esquiva") and es[1].has_meta(&"sin_esquiva") and not es[2].has_meta(&"sin_esquiva"),
		"Suelo traicionero: los de dentro no esquivan")
	var zs: Array = _zonas()
	_ver(zs.size() == 1 and String(zs[0]["grande"]) == "replica", "Replica: queda la zona en el suelo")
	var hp1: float = es[1].current_hp
	var hp2: float = es[2].current_hp
	var dicho: Array = t.charcos.zonas_grandes_dueno(yo)
	_ver(es[1].current_hp < hp1 and is_equal_approx(es[2].current_hp, hp2) and dicho.size() == 2,
		"al empezar su turno, otro golpe a los que siguen dentro (%d)" % dicho.size())
	_ver(_zonas().is_empty(), "y la zona se va")


func _onda() -> void:
	print("--- ONDA EXPANSIVA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var r: float = t.radio_pisa(es[0])
	# (tramos de 139 / 4 = 35 px, contados hasta el borde del cuerpo: el 2º, mire a donde mire, con los pies a 77)
	await _colocar(yo, [_sep_a(yo, es[0], 42.0), _sep_a(yo, es[1], 77.0), 400.0])
	var ab: AbilityData = _montar("onda_expansiva", ["empujon", "tramo_extra_a", "barra_atras", "contra_la_pared", "derribar_al_lento"])
	ab.efectos = ab.efectos.filter(func(a): return int(a.estado) == LE)
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[0]).x, t.pies_de(es[0]).y])
	var esc: Dictionary = {}
	for x in t.formas_golpe.reparto_habilidad(ab, yo):
		esc[x["c"]] = float(x["escala"])
	_ver(is_equal_approx(esc.get(es[0], 0.0), 1.25) and is_equal_approx(esc.get(es[1], 0.0), 1.0),
		"Tramo extra: el pegado, al 125 %%; el siguiente, entero (%s)" % str(esc.values()))
	es[0].apply_status(LE)
	var g0: float = float(combat._gauge[es[0]])
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].has_status(DE), "Derribar al lento: al que ya iba Lento")
	_ver(float(combat._gauge[es[0]]) < g0 - combat.UMBRAL * 0.14, "Barra atras: pierde el paso")
	# CONTRA LA PARED: el de delante se estampa contra el de detras (que se puede apartar: se reintenta)
	var estampado: bool = false
	for _i in 8:
		yo = await _turno()
		if yo == null:
			return
		await _colocar(yo, [4.0, 6.0 + r * 2.0, 400.0])
		await _pegar_detras(yo)
		_lanzar(ab, t.pies_de(es[0]))
		if es[0].cargas_control(AT) == 1:
			estampado = true
			break
	_ver(estampado, "Contra la pared: estampado, 1 de Mareo")


func _rompecorazas() -> void:
	print("--- ROMPECORAZAS")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var co: int = StatusEffects.Id.CORROSION
	var r: float = t.radio_pisa(es[0])
	await _colocar(yo, [8.0, 10.0 + r * 2.0, 400.0])
	var ab: AbilityData = _montar("rompecorazas", ["hecha_anicos", "abrir_para_todos", "rotura_segura_a", "rompe_y_marea_a",
		"lo_roto_roto_se_queda", "contra_el_acorazado"])
	var m: float = combat.habilidades.grandes.mult_golpe(ab, yo, es[0])
	_ver(m > 1.0 and m <= 1.401, "Contra el acorazado: mas cuanto mas le para su defensa (x%.2f)" % m)
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].cargas_control(AT) == 1, "Rompe y marea: 1 de Mareo")
	await _pegar_detras(yo, 20.0)   # (a 20 px: "pegado" es hasta 45 y con la separacion fija quedaba a 43, segun a donde mirase)
	ab.efectos_prob_mult = 10.0   # (04/12) que entre seguro: a los pegados va a la mitad y el Minotauro resiste (fallo 2 de 4 vueltas)
	var n: int = 1 + _lanzar_hasta(ab, t.pies_de(es[0]), func() -> bool: return es[0].has_status(co) and es[1].has_status(co), 14)
	var c0 = es[0].get_status(co)
	_ver(c0 != null and es[1].has_status(co), "Abrir para todos: tambien al pegado (%d intentos)" % n)
	_ver(c0 != null and is_equal_approx(c0.mult_de("def_flat_mult"), 0.60), "Hecha añicos: la defensa de su armadura, x0,60")
	_ver(not es[2].has_status(co), "al de lejos, no")


func _guerra() -> void:
	print("--- MARTILLO DE GUERRA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var r: float = t.radio_pisa(es[0])
	await _colocar(yo, [8.0, 10.0 + r * 2.0, 400.0])
	_ver(combat.retrasa(load(HAB % "martillo_de_guerra")), "sin el nodo, espera la media barra")
	var ab: AbilityData = _montar("martillo_de_guerra", ["aguante_de_hierro", "crater", "imparable", "rabia_contenida", "aplastar",
		"onda_de_choque", "sin_aviso", "contra_el_caido"])
	ab.efectos = []
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[0]).x, t.pies_de(es[0]).y])
	combat.habilidades._usar_habilidad(ab)
	_ver(yo.charging == ab and not yo.retrasando and yo.charge_left == 1, "Sin aviso: ya esta cargando")
	var hp: float = yo.current_hp
	yo.take_damage(1000.0)
	_ver(is_equal_approx(hp - yo.current_hp, 700.0), "Aguante de hierro: un 30 %% menos (%.0f)" % (hp - yo.current_hp))
	_ver(yo.carga_golpes == 1 and is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, null), 1.05),
		"Rabia contenida: +5 % por golpe")
	yo.reiniciar_control()
	yo.sumar_cargas_control(AT, 2)
	_ver(yo.cargas_control(AT) == 1, "Imparable: cada control, una carga menos")
	yo.reiniciar_control()
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.05), "Contra el caido: al que esta en pie, nada")
	es[0].apply_status(DE)
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.05 * 1.4), "y al Derribado, +40 %")
	es[0].quitar_estado(DE)
	es[0].reiniciar_control()
	var g1: float = float(combat._gauge[es[1]])
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.recuperar_carga(yo)
	combat.habilidades.municion_hab._soltar_la_carga()
	_ver(es[0].has_status(DE) and not es[1].has_status(DE), "Aplastar: al del centro, al suelo")
	_ver(float(combat._gauge[es[1]]) < g1, "Crater + Onda de choque: al de al lado le llega y pierde barra")
	_ver(yo.carga_golpes == 0, "soltada, la rabia contenida se acaba")


func _temblor() -> void:
	print("--- TEMBLOR")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 10.0 + t.radio_pisa(es[0]) * 2.0, 400.0])
	var ab: AbilityData = _montar("temblor", ["segunda_onda", "barra_atras", "temblor_que_sigue", "replica_a", "mareo_del_suelo_a",
		"grietas_que_atrapan"])
	ab.efectos = []
	# el tercero, al otro lado, justo fuera del circulo (109): la segunda onda (x1,3) si le llega
	var d: float = 112.0
	while d < 200.0:
		var pe: Vector2 = centro - lado * d
		t._colocar(es[2], t.cuerpo_de(es[2]), pe - (t.pies_de(es[2]) - t.pos_de(es[2])))
		await _esperar(2)
		t.ataque_enemigo.anotar_apunte([t.pies_de(yo).x, t.pies_de(yo).y])
		if not t.formas_golpe.reparto_habilidad(ab, yo).map(func(x): return x["c"]).has(es[2]):
			break
		d += 3.0
	# el de al lado cae justo en el borde del circulo segun el tamaño que les haya tocado: hacia dentro hasta que entre
	for i in 12:
		if t.formas_golpe.reparto_habilidad(ab, yo).map(func(x): return x["c"]).has(es[1]):
			break
		t._colocar(es[1], t.cuerpo_de(es[1]), t.pos_de(es[1]) + (t.pies_de(yo) - t.pies_de(es[1])).normalized() * 4.0)
		await _esperar(2)
	_limpiar(es[2])
	es[0].apply_status(LE)
	var g1: float = float(combat._gauge[es[1]])
	_lanzar(ab, t.pies_de(yo))
	_ver(es[2].current_hp < es[2].max_hp, "Segunda onda: llega al que no pillaba la primera (a %.0f)" % d)
	_ver(es[1].cargas_control(AT) == 2, "Mareo del suelo: 1 por onda (%d)" % es[1].cargas_control(AT))
	_ver(float(combat._gauge[es[1]]) < g1, "Barra atras")
	_ver(es[0].has_status(StatusEffects.Id.ENRAIZADO), "Grietas que atrapan: al que ya iba Lento, Enraizado")
	_ver(_zonas().size() == 2, "quedan las dos zonas (Replica y Temblor que sigue): %d" % _zonas().size())
	es[1].statuses.clear()
	var hp1: float = es[1].current_hp
	t.charcos.charcos_turno_enemigo(es[1])
	_ver(es[1].current_hp < hp1 and es[1].has_status(LE), "Temblor que sigue: al empezar su turno dentro, daño y Lento")
	t.charcos.zonas_grandes_dueno(yo)
	t.charcos.charcos_empezar_turno(yo)
	_ver(_zonas().size() == 1, "un turno suyo despues queda solo el temblor")
	t.charcos.charcos_empezar_turno(yo)
	_ver(_zonas().is_empty(), "y al segundo se calma")
	# EL QUE CAE POR EL SUELO cae UNA vez y la pelea sigue (02/12: se daba por caido dos veces)
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 10.0 + t.radio_pisa(es[0]) * 2.0, 400.0])
	var ab2: AbilityData = _montar("temblor", ["temblor_que_sigue"])
	ab2.efectos = []
	_lanzar(ab2, t.pies_de(yo))
	es[1].current_hp = 1.0
	combat.enemigos._enemy_turn(es[1])
	_ver(not es[1].is_alive() and not combat._gauge.has(es[1]), "el temblor tumba al que empieza su turno dentro")
	_ver(combat._state != combat.State.FINISHED, "y la pelea sigue con los demas")


# El de detras (es[1]) PEGADO al de delante (es[0]), en la linea que sale de mi (07/12). El ancho de un minotauro cambia segun
# a donde mire: con la separacion fija de _colocar se quedaba a 80-100 px y lo de "al pegado" salia o no segun hacia donde
# mirase (Contra la pared).
func _pegar_detras(yo: Combatant, hueco: float = 2.0) -> void:
	var dir: Vector2 = (t.pies_de(es[0]) - t.pies_de(yo)).normalized()
	var detras: Vector2 = t.pies_de(es[0]) + dir * (t.radio_pisa(es[0]) + t.radio_pisa(es[1]) + hueco)
	for _k in 4:   # (el hueco que mide el juego, hueco_entre, no sale de radio_pisa: se corrige midiendo)
		t._colocar(es[1], t.cuerpo_de(es[1]), detras - (t.pies_de(es[1]) - t.pos_de(es[1])))
		await _esperar(1)
		var falta: float = t.hueco_entre(es[0], es[1]) - hueco
		if absf(falta) < 2.0:
			break
		detras -= dir * falta
	await _esperar(1)
