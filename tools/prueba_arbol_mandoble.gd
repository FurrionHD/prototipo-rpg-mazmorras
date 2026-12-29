# PRUEBA (02/12): LOS ARBOLES DEL MANDOBLE en una pelea tactica de verdad (memoria arboles-mandoble): el IMPULSO (cada habilidad
# suya suma; con 3, turno extra; si un turno no usas ninguna, se pierde) y lo de sus nodos. Armazon: tools/base_prueba_arbol.gd.
#   godot --headless --path . res://tools/prueba_arbol_mandoble.tscn
extends "res://tools/base_prueba_arbol.gd"

const SA := StatusEffects.Id.SANGRADO
const VU := StatusEffects.Id.VULNERABLE
const MI := StatusEffects.Id.MIEDO
const DE := StatusEffects.Id.DERRIBADO


func _nombre() -> String:
	return "prueba_arbol_mandoble"


func _arma_main() -> String:
	return "res://resources/weapons/mandobles.tres"


func _pruebas() -> void:
	await _impulso()
	await _molinete()
	await _grito()
	await _segar()
	await _verdugo()
	await _corte()


func _chip(yo: Combatant) -> bool:
	return combat.efectos._chips_de(yo).any(func(p): return String(p[0]).begins_with("🌀"))


func _impulso() -> void:
	print("--- EL IMPULSO (Tajo devastador)")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var base: AbilityData = _montar("tajo_devastador", [])
	_ver(not _chip(yo), "sin impulso, sin chip")
	combat._gauge[yo] = 0.0
	_lanzar(base, t.pies_de(es[0]))
	_ver(yo.impulso == 1 and _chip(yo), "una habilidad suya: 1 de Impulso, y se ve")
	_lanzar(base, t.pies_de(es[0]))
	_ver(yo.impulso == 2 and not combat._turnos_extra.has(yo), "dos: 2, sin turno extra aun")
	_lanzar(base, t.pies_de(es[0]))
	_ver(yo.impulso == 0 and combat._turnos_extra.has(yo) and float(combat._gauge[yo]) < combat.UMBRAL, "la tercera: turno extra (sin tocar la barra) y a 0")   # (25/12)
	combat._turnos_extra.clear()
	yo.impulso = 2
	yo.impulso_ok = true
	combat.habilidades.grandes.al_empezar_turno(yo)
	_ver(yo.impulso == 2, "si uso una en el turno anterior, sigue")
	combat.habilidades.grandes.al_empezar_turno(yo)
	_ver(yo.impulso == 0, "si no, se pierde")
	# CARGAR Y DESCARGAR
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab: AbilityData = _montar("tajo_devastador", ["cargar_el_impulso"])
	_lanzar(ab, t.pies_de(es[0]))
	_ver(yo.impulso == 2, "Cargar el impulso: si entra, 2")
	var ab2: AbilityData = _montar("tajo_devastador", ["comprometido", "descargar_el_impulso"])
	_lanzar(ab2, t.pies_de(es[0]))
	_ver(is_equal_approx(combat.habilidades.grandes._extra_uso, 0.20) and yo.impulso == 1, "Descargar: gasta los 2 (+20 %) y suma el suyo")
	combat._gauge[yo] = 50.0
	_lanzar(ab2, t.pies_de(yo) - lado * 60.0)
	_ver(float(combat._gauge[yo]) < 50.0 - combat.UMBRAL * 0.2, "Comprometido: si no le entra a nadie, pierde barra")


# Los tres pegados a ti, en abanico.
func _rodeado(yo: Combatant) -> void:
	t._colocar(yo, t.cuerpo_de(yo), centro - Vector2(0, PoseJugador.PIES_BAJO_NODO))
	for i in 3:
		var pe: Vector2 = centro + lado.rotated(-0.75 + 0.75 * float(i)) * (t.radio_pisa(yo) + t.radio_pisa(es[i]) + 14.0)
		t._colocar(es[i], t.cuerpo_de(es[i]), pe - (t.pies_de(es[i]) - t.pos_de(es[i])))
		_limpiar(es[i])
	await _esperar(3)


func _molinete() -> void:
	print("--- MOLINETE")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _rodeado(yo)
	var ab: AbilityData = _montar("molinete", ["molinete_ancho", "fuerza_que_no_se_reparte", "remolino_a", "acierto_para_la_siguiente",
		"un_giro_mas", "giro_que_no_para"])
	_ver(ab.num_golpes(1, 1) == 3, "Un giro mas: 3 vueltas")
	t.ataque_enemigo.anotar_apunte([t.pies_de(yo).x, t.pies_de(yo).y])
	var rep: Array = t.formas_golpe.reparto_habilidad(ab, yo)
	_ver(rep.size() == 3 and is_equal_approx(float(rep[0]["escala"]), 0.9 * 0.9),
		"pilla a los tres, y a cada uno x0,9 dos veces (%s)" % str(rep.map(func(d): return d["escala"])))
	var base: Array = t.formas_golpe.reparto_habilidad(_montar("molinete", ["molinete_ancho"]), yo)
	_ver(base.size() == 3 and is_equal_approx(float(base[0]["escala"]), 0.85 * 0.85), "sin el nodo, x0,85 dos veces")
	var pre: float = yo.precision
	_lanzar(ab, t.pies_de(yo))
	_ver(yo.impulso == 2, "Remolino: a tres, +1 de mas (%d)" % yo.impulso)
	_ver(is_equal_approx(yo.acierto_siguiente, 0.20) and is_equal_approx(yo.precision, pre), "Acierto para la siguiente: guardado")
	var seg: AbilityData = _montar("tajo_devastador", [])
	combat.habilidades.grandes.antes_de_golpes(seg, yo, [])
	_ver(is_equal_approx(yo.precision, pre + 0.20) and yo.acierto_siguiente == 0.0, "la siguiente habilidad lo lleva")
	combat.habilidades.grandes.tras_usar(seg, yo, true)
	_ver(is_equal_approx(yo.precision, pre), "y al acabar se le quita")
	yo.impulso = 2
	combat.habilidades.grandes.antes_de_golpes(ab, yo, [])
	_ver(is_equal_approx(combat.habilidades.grandes._extra_uso, 0.25), "Giro que no para: con 2 de Impulso, +25 %")
	combat.habilidades.grandes.tras_usar(ab, yo, true)


func _grito() -> void:
	print("--- GRITO DE GUERRA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _rodeado(yo)
	var otro: Combatant = _otro(yo)
	t._colocar(otro, t.cuerpo_de(otro), t.pos_de(yo) - lado * 40.0)
	await _esperar(3)
	var ab: AbilityData = _montar("grito_de_guerra", ["grito_que_llena", "sangre_caliente", "que_os_oigan", "se_les_va_el_turno_a",
		"rugido_de_racha", "pierden_la_guardia"])
	yo.impulso = 1
	combat._gauge[otro] = 10.0
	var g0: float = float(combat._gauge[es[0]])
	_lanzar(ab, t.pies_de(es[1]))
	_ver(es.all(func(e): return e.has_status(MI)), "Rugido de racha: si llena el Impulso, Miedo seguro a todos")
	_ver(es.all(func(e): return e.has_status(VU)), "Pierden la guardia: y Vulnerables")
	_ver(float(combat._gauge[es[0]]) < g0, "Se les va el turno: pierden barra")
	_ver(float(combat._gauge[otro]) > 10.0, "Que os oigan: el compañero cerca gana barra")
	_ver(yo.impulso == 0 and is_equal_approx(yo.status_atk_mult(), 1.15),
		"Grito que llena + Sangre caliente: racha llena y Fortaleza +15 %% (%.2f)" % yo.status_atk_mult())


func _segar() -> void:
	print("--- SEGAR")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _rodeado(yo)
	var ab: AbilityData = _montar("segar", ["cosecha_ancha_a", "racha_de_siega_a", "caer_segado", "tercer_barrido", "siega_que_sigue_b"])
	es[0].apply_status(LE)
	es[1].apply_status(SA, -1, 1.0)
	_lanzar(ab, t.pies_de(es[1]))
	_ver(es[0].has_status(DE) and not es[1].has_status(DE), "Caer segado + Tercer barrido: el que ya iba Lento, al suelo")
	_ver(yo.impulso == 2, "Racha de siega: a tres, +1 de mas (%d)" % yo.impulso)
	_ver(combat.habilidades.grandes._n_sangrando == 1 and is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[2]), 1.05),
		"Siega que sigue: +5 % por el que ya sangraba")
	# SEGAR LAS PIERNAS; y HERIDA QUE NO CIERRA: el mismo Sangrado, con el nodo y sin el
	yo = await _turno()
	if yo == null:
		return
	await _rodeado(yo)
	_lanzar_hasta(_montar("segar", ["segar_las_piernas"]), t.pies_de(es[1]), func() -> bool: return es[1].has_status(LE), 20)
	_ver(es[1].has_status(LE), "Segar las piernas: Lento")
	# (el Sangrado sale de lo que quita el golpe: el mismo golpe de 1000 a mano en los dos casos, sin criticos por medio)
	var mags: Array = []
	for ids in [[], ["herida_que_no_cierra_b"]]:
		var ab2: AbilityData = _montar("segar", ids)
		es[1].statuses.clear()
		es[1].take_damage(1000.0)
		for _i in 80:
			combat.habilidades.efectos_hab._tirar_efectos_habilidad(ab2, es[1])
			if es[1].has_status(SA):
				break
		var s = es[1].get_status(SA)
		mags.append(s.magnitude if s != null else 0.0)
	var sin_nodo: float = mags[0]
	var con_nodo: float = mags[1]
	_ver(sin_nodo > 0.0 and absf(con_nodo / sin_nodo - 1.5) < 0.02, "Herida que no cierra: el Sangrado, x1,5 (%.2f -> %.2f)" % [sin_nodo, con_nodo])


func _verdugo() -> void:
	print("--- TAJO DEL VERDUGO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab: AbilityData = _montar("tajo_del_verdugo", ["sentencia", "firme_en_la_carga", "lo_ven_venir_b", "sin_esperar"])
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.0), "Sentencia: con la vida llena, nada")
	es[0].current_hp = es[0].max_hp * 0.2
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.5), "y por debajo del 30 %, +50 %")
	es[0].current_hp = es[0].max_hp
	# de verdad: la eliges, espera su media barra y, sin racha, empieza a cargar
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[0]).x, t.pies_de(es[0]).y])
	combat.habilidades._usar_habilidad(ab)
	_ver(yo.retrasando, "elegida: espera su media barra")
	var g0: float = float(combat._gauge[es[0]])
	combat._state = combat.State.WAITING_PLAYER
	combat._llega_retrasada()
	_ver(yo.charging == ab and yo.charge_left == 1, "sin racha, se pone a cargar")
	_ver(float(combat._gauge[es[0]]) < g0, "Lo ven venir: el de su huella pierde barra")
	var hp: float = yo.current_hp
	yo.take_damage(1000.0)
	_ver(is_equal_approx(hp - yo.current_hp, 800.0), "Firme en la carga: un 20 %% menos (%.0f)" % (hp - yo.current_hp))
	_ver(combat.control_golpe.desplazado(yo, 100.0) == "" and yo.charging == ab, "y moverle ni le corta la carga")
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.recuperar_carga(yo)
	combat.habilidades.municion_hab._soltar_la_carga()
	_ver(es[0].current_hp < es[0].max_hp, "y cae")
	# SIN ESPERAR
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	yo.impulso = 2
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[0]).x, t.pies_de(es[0]).y])
	combat.habilidades._usar_habilidad(ab)
	combat._state = combat.State.WAITING_PLAYER
	combat._llega_retrasada()
	_ver(yo.charging == null and es[0].current_hp < es[0].max_hp and yo.impulso == 0, "Sin esperar: si llena la racha, sale sin cargar")


# LO QUE MATA, al final: Corte que sigue y Cabeza fuera.
func _corte() -> void:
	print("--- LO DE AL MATAR")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 10.0 + t.radio_pisa(es[0]) * 2.0, 400.0])
	var ab: AbilityData = _montar("tajo_devastador", ["corte_que_sigue"])
	es[0].current_hp = 1.0
	_lanzar(ab, t.pies_de(es[0]))
	_ver(not es[0].is_alive() and combat.habilidades.grandes._corte_sigue and yo.impulso == 2,
		"Corte que sigue: tumba al primero, y +1 de Impulso (%d)" % yo.impulso)
	_ver(is_equal_approx(combat.habilidades.grandes.escala_corte(ab, 0.5), 1.0) and es[1].current_hp < es[1].max_hp,
		"el de detras se lo lleva entero")
	yo = await _turno()
	if yo == null:
		return
	t._colocar(yo, t.cuerpo_de(yo), centro - Vector2(0, PoseJugador.PIES_BAJO_NODO))
	for i in [1, 2]:
		var sep: float = 8.0 + float(i - 1) * (t.radio_pisa(es[i]) * 2.0 + 2.0)
		var pe: Vector2 = centro + lado * (t.radio_pisa(yo) + t.radio_pisa(es[i]) + sep)
		t._colocar(es[i], t.cuerpo_de(es[i]), pe - (t.pies_de(es[i]) - t.pos_de(es[i])))
		_limpiar(es[i])
	await _esperar(3)
	var ab2: AbilityData = _montar("tajo_del_verdugo", ["cabeza_fuera"])
	ab2.miedo_al_matar = 10.0
	es[1].current_hp = 1.0
	_lanzar(ab2, t.pies_de(es[1]))
	_ver(not es[1].is_alive() and (es[2].has_status(MI) or es[2].cargas_control(MI) > 0), "Cabeza fuera: al matar, los cercanos se asustan")
