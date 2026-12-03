# PRUEBA (02/12): LOS ARBOLES DEL HACHA GRANDE en una pelea tactica de verdad (memoria arboles-hacha): perder y recuperar vida,
# con el suelo del 30 % (AbilityData.SUELO_VIDA). El armazon, en tools/base_prueba_arbol.gd.
#   godot --headless --path . res://tools/prueba_arbol_hacha.tscn
extends "res://tools/base_prueba_arbol.gd"

const SA := StatusEffects.Id.SANGRADO
const VU := StatusEffects.Id.VULNERABLE
const MI := StatusEffects.Id.MIEDO
const FO := StatusEffects.Id.FORTALEZA
const HE := StatusEffects.Id.HERIDA_PROFUNDA


func _nombre() -> String:
	return "prueba_arbol_hacha"


func _arma_main() -> String:
	return "res://resources/weapons/hacha_grande.tres"


func _pruebas() -> void:
	await _hendedura()
	await _sed()
	await _carniceria()
	await _desgarro()
	await _hachazo()


func _hendedura() -> void:
	print("--- HENDEDURA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [_sep_a(yo, es[0], 42.0), _sep_a(yo, es[1], 88.0), 400.0])   # la linea llega a 89
	var ab: AbilityData = _montar("hendedura", ["beber_la_herida", "sacrificio", "sangre_en_los_ojos", "de_par_en_par"])
	yo.current_hp = yo.max_hp * 0.5
	_lanzar(ab, t.pies_de(es[0]))
	var hecho: float = es[0].max_hp - es[0].current_hp + es[1].max_hp - es[1].current_hp
	var queda: float = yo.max_hp * 0.4
	_ver(hecho > 0.0 and yo.current_hp > queda and yo.current_hp < queda + hecho,
		"Sacrificio: -20 %% de la vida actual; Beber la herida: y se cura con el golpe (%.0f de %.0f)" % [yo.current_hp - queda, hecho])
	_ver(es[1].current_hp < es[1].max_hp, "alcanza a los dos de la linea")
	yo.current_hp = yo.max_hp * 0.32
	yo.quitarse_vida(0.20)
	_ver(is_equal_approx(yo.current_hp, yo.max_hp * 0.30), "el suelo: nunca por debajo del 30 %")
	_ver(is_equal_approx(yo.quitarse_vida(0.20), 0.0), "y en el suelo no quita nada")
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.2), "Sangre en los ojos: al 30 % de vida, +20 %")
	yo.current_hp = yo.max_hp
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.0), "y con la vida llena, nada")
	var n: int = _lanzar_hasta(ab, t.pies_de(es[0]), func() -> bool: return es[0].has_status(VU), 12)
	_ver(is_equal_approx(es[0].status_def_mult(), 0.55),
		"De par en par: la defensa a x0,55 (%.2f, %d intentos)" % [es[0].status_def_mult(), n])


func _sed() -> void:
	print("--- SED DE SANGRE")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 10.0 + t.radio_pisa(es[0]) * 2.0, 400.0])
	var ab: AbilityData = _montar("sed_de_sangre", ["sangre_por_fuerza", "mirada_de_verdad", "sed_que_cura_a", "ojos_inyectados_a",
		"el_miedo_debilita_b", "cuanto_peor_mas_fuerte"])
	_lanzar(ab, t.pies_de(es[0]))
	_ver(yo.has_status(FO) and is_equal_approx(yo.current_hp, yo.max_hp * 0.9), "Sangre por fuerza: -10 % de vida y Fortaleza")
	yo.current_hp = yo.max_hp
	_ver(is_equal_approx(yo.status_atk_mult(), 1.40), "la Fortaleza, +40 %% (%.2f)" % yo.status_atk_mult())
	_ver(is_equal_approx(yo.status_crit_flat(), 0.15), "Ojos inyectados: +15 puntos de critico")
	yo.current_hp = yo.max_hp * 0.3
	_ver(is_equal_approx(yo.status_atk_mult(), 1.40 * 1.15), "Cuanto peor, mas fuerte: al 30 %% de vida, +15 %% mas (%.2f)" % yo.status_atk_mult())
	var hp: float = yo.current_hp
	combat.pasivas_mult._apuntar_dano(es[0], 1000.0, yo)
	_ver(is_equal_approx(yo.current_hp - hp, 50.0), "Sed que cura: un 5 %% del daño que hace (%.0f)" % (yo.current_hp - hp))
	var n: int = 1 + _lanzar_hasta(ab, t.pies_de(es[0]), func() -> bool: return es[0].has_status(MI), 12)
	_ver(es[0].has_status(MI) and es[0].has_status(StatusEffects.Id.DEBIL), "El miedo debilita: asustado y Debil (%d intentos)" % n)
	# ALIMENTARSE DEL MIEDO (aparte: mismo campo que el anterior)
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab2: AbilityData = _montar("sed_de_sangre", ["mirada_de_verdad", "alimentarse_del_miedo"])
	yo.current_hp = yo.max_hp * 0.5
	_lanzar_hasta(ab2, t.pies_de(es[0]), func() -> bool: return es[0].has_status(MI), 12)
	_ver(absf(yo.current_hp / yo.max_hp - 0.53) < 0.001, "Alimentarse del miedo: 3 %% por cada uno (%.3f)" % (yo.current_hp / yo.max_hp))


func _carniceria() -> void:
	print("--- CARNICERIA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [4.0, 10.0 + t.radio_pisa(es[0]) * 2.0, 400.0])
	var ab: AbilityData = _montar("carniceria", ["cuantos_mas_mejor", "ultimo_tajo_a", "un_golpe_mas", "frenesi"])
	_ver(ab.num_golpes(1, 1) == 4, "Un golpe mas: 4 tajos")
	ab.forma_radio = 140.0   # (que pille tambien al de detras)
	ab.efectos = []
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].current_hp < es[0].max_hp and es[1].current_hp < es[1].max_hp, "pilla a los dos")
	_ver(absf(yo.current_hp / yo.max_hp - pow(0.97, 4.0)) < 0.0005,
		"Frenesi: -3 %% de la vida actual por TAJO, no por enemigo (%.4f)" % (yo.current_hp / yo.max_hp))
	_ver(combat.habilidades.grandes._n_huella == 2 and is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.10),
		"Cuantos mas, mejor: +5 % por enemigo")
	# TODOS ABREN y SANGRE QUE ALIMENTA
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [4.0, 300.0, 400.0])
	var ab2: AbilityData = _montar("carniceria", ["sangrado_seguro", "todos_abren", "sangre_que_alimenta_b"])
	yo.current_hp = yo.max_hp * 0.5
	_lanzar_hasta(ab2, t.pies_de(es[0]), func() -> bool: return es[0].has_status(VU) and es[0].has_status(SA), 30)
	_ver(es[0].has_status(VU), "Todos abren: Vulnerable")
	_ver(yo.current_hp >= yo.max_hp * 0.5199, "Sangre que alimenta: 2 %% por Sangrado (%.3f)" % (yo.current_hp / yo.max_hp))


func _desgarro() -> void:
	print("--- DESGARRO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab: AbilityData = _montar("desgarro", ["contra_el_que_se_cura", "sangrado_profundo", "arrancar_la_vida", "cura_que_duele",
		"lo_que_pierde_lo_ganas"])
	es[0].current_hp = es[0].max_hp * 0.5
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.0), "Contra el que se cura: si no se ha curado, nada")
	es[0].heal(10.0)
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.4), "y recien curado, +40 %")
	yo.current_hp = yo.max_hp * 0.5
	var hp: float = es[0].current_hp
	_lanzar(ab, t.pies_de(es[0]))
	_ver(absf((yo.current_hp - yo.max_hp * 0.5) - (hp - es[0].current_hp) * ab.robo_vida) < 0.1 and ab.robo_vida > 0.0,
		"Arrancar la vida: un %.0f %% de lo que hace (%.1f)" % [ab.robo_vida * 100.0, yo.current_hp - yo.max_hp * 0.5])
	var n: int = 1 + _lanzar_hasta(ab, t.pies_de(es[0]), func() -> bool: return es[0].has_status(HE) and es[0].has_status(SA), 15)
	_ver(es[0].has_status(HE) and es[0].has_status(SA), "Herida profunda y Sangrado (%d intentos)" % n)
	hp = es[0].current_hp
	es[0].heal(1000.0)
	_ver(is_equal_approx(es[0].current_hp - hp, 300.0), "Cura que duele: le cura la mitad (500) y le duele 200 (%.0f)" % (es[0].current_hp - hp))
	yo.current_hp = yo.max_hp * 0.5
	es[0].tick_statuses()
	_ver(is_equal_approx(yo.current_hp, yo.max_hp * 0.52), "Lo que pierde, lo ganas: 2 %% por turno que sangra (%.3f)" % (yo.current_hp / yo.max_hp))


# EL HACHAZO, el ultimo: este mata.
func _hachazo() -> void:
	print("--- HACHAZO BRUTAL")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var base: AbilityData = _montar("hachazo_brutal", [])
	var caro: AbilityData = _montar("hachazo_brutal", ["precio_de_sangre"])
	_ver(caro.coste(1) < base.coste(1), "Precio de sangre: cuesta menos energia (%.0f; la base, %.0f)" % [caro.coste(1), base.coste(1)])
	var ab: AbilityData = _montar("hachazo_brutal", ["sobre_lo_abierto", "festin_a", "no_se_frena", "ejecucion", "todo_o_nada"])
	es[0].current_hp = es[0].max_hp * 0.1
	es[0].mutante = true
	_ver(is_equal_approx(combat.habilidades.grandes.mult_golpe(ab, yo, es[0]), 1.3), "Ejecucion: al mutante, +30 % y no cae")
	es[0].mutante = false
	yo.current_hp = yo.max_hp * 0.5
	yo.current_energy = 100.0
	_lanzar(ab, t.pies_de(es[0]))
	_ver(not es[0].is_alive() and not combat._gauge.has(es[0]), "Ejecucion: el normal por debajo del 15 %, cae")
	_ver(absf(yo.current_hp / yo.max_hp - (0.5 * 0.85 + 0.05)) < 0.001, "Todo o nada -15 %% y Festin +5 %% (%.3f)" % (yo.current_hp / yo.max_hp))
	_ver(yo.current_energy >= 100.0 + 0.24 * ab.coste(1), "No se frena: energia al matar (%.0f)" % yo.current_energy)
