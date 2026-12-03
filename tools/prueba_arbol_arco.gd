# PRUEBA (03/12): LOS ARBOLES DEL ARCO en una pelea tactica de verdad (memoria arboles-arco): las flechas clavadas, la presa, la
# distancia y que no te toquen. Armazon: tools/base_prueba_arbol.gd; las reglas: scripts/ui/combat_tiro.gd.
#   godot --headless --path . res://tools/prueba_arbol_arco.tscn
extends "res://tools/base_prueba_arbol.gd"

const S := StatusEffects.Id

var tiro


func _nombre() -> String:
	return "prueba_arbol_arco"


func _arma_main() -> String:
	return "res://resources/weapons/arco.tres"


func _pruebas() -> void:
	tiro = combat.habilidades.tiro
	await _cargado()
	await _lluvia()
	await _perforante()
	await _clavadora()
	await _salto()


func _cargado() -> void:
	print("--- DISPARO CARGADO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [100.0, 150.0, 200.0])
	_lanzar(_montar("disparo_cargado", []), t.pies_de(es[0]))
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 1 and es[1].stacks_de(S.FLECHAS_CLAVADAS) == 0, "la flecha se queda clavada en el primero, solo en el")
	var lejos: AbilityData = _montar("disparo_cargado", ["cuanto_mas_lejos"])
	_lanzar(lejos, t.pies_de(es[0]))
	var m: float = tiro.mult_golpe(lejos, yo, es[0])
	_ver(m > 1.08 and m < 1.20, "Cuanto mas lejos: a 100 de 240, entre +8 y +20 %% (%.3f)" % m)
	var pulso: AbilityData = _montar("disparo_cargado", ["cuanto_mas_lejos", "pulso_quieto_a"])
	yo.carga_golpes = 1
	var con: float = tiro.mult_golpe(pulso, yo, es[0])
	yo.carga_golpes = 0
	_ver(is_equal_approx(tiro.mult_golpe(pulso, yo, es[0]), con * 1.25), "Pulso quieto: +25 % si nadie te golpea")
	_lanzar_hasta(_montar("disparo_cargado", ["coraza_agujereada"]), t.pies_de(es[0]), func() -> bool: return es[0].has_status(S.VULNERABLE))
	_ver(es[0].has_status(S.VULNERABLE), "Coraza agujereada: menos defensa")
	# TODOS LO VEN
	var ve: AbilityData = _montar("disparo_cargado", ["coraza_agujereada", "todos_lo_ven_b"])
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[0]).x, t.pies_de(es[0]).y])
	t.ataque_enemigo.guardar_carga(yo, ve)
	_ver(tiro.senalar(ve, yo) != "" and es[0].has_status(S.SENALADO), "Todos lo ven: el primero de la linea, Señalado")
	var otro: Combatant = _otro(yo)
	yo.charging = ve
	var pas: float = tiro.mult_pasivo(otro, es[0])
	_ver(is_equal_approx(pas, 1.15) and is_equal_approx(tiro.mult_pasivo(yo, es[0]), 1.0), "los compañeros le pegan +15 %, tu no")
	yo.charging = null
	_ver(is_equal_approx(tiro.mult_pasivo(otro, es[0]), 1.0), "si dejas de cargar, se acaba")
	t.ataque_enemigo.olvidar_carga(yo)
	_lanzar(ve, t.pies_de(es[0]))
	_ver(not es[0].has_status(S.SENALADO), "al soltarla, se le va")
	# DESDE LA SOMBRA
	var so: AbilityData = _montar("disparo_cargado", ["desde_la_sombra"])
	var sin: bool = combat.habilidades.ArmasGrandes.sale_sin_cargar(yo, so)
	yo.apply_status(S.SIGILO, 2)
	_ver(not sin and combat.habilidades.ArmasGrandes.sale_sin_cargar(yo, so), "Desde la sombra: en Sigilo sale sin cargar")
	# NO SE PARA
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 110.0, 160.0])
	es[0].current_hp = 1.0
	var v1: float = es[1].current_hp
	_lanzar(_montar("disparo_cargado", ["no_se_para"]), t.pies_de(es[0]))
	_ver(not es[0].is_alive() and es[1].current_hp < v1, "No se para: tumba al primero y sigue al segundo")
	_revivir()


# Los caidos, de vuelta para la siguiente (la pelea no puede acabarse).
func _revivir() -> void:
	for e in es:
		e.current_hp = e.max_hp
		combat._gauge[e] = combat.UMBRAL * 0.2
	combat.final_pelea._caidos_de_rebote.clear()


func _lluvia() -> void:
	print("--- LLUVIA DE FLECHAS")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [100.0, 300.0, 400.0])
	_lanzar(_montar("lluvia_flechas", []), t.pies_de(es[0]))
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 3, "tres flechas, tres clavadas (%d)" % es[0].stacks_de(S.FLECHAS_CLAVADAS))
	await _colocar(yo, [100.0, 300.0, 400.0])
	_lanzar(_montar("lluvia_flechas", ["todas_para_ti"]), t.pies_de(es[0]))
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 5, "Todas para ti: solo hay uno, cinco")
	var er: AbilityData = _montar("lluvia_flechas", ["erizo"])
	tiro.antes(er, yo, t.formas_golpe.reparto_habilidad(er, yo))
	_ver(is_equal_approx(tiro.mult_golpe(er, yo, es[0]), 1.25), "Erizo: con cinco clavadas, +25 %")
	await _colocar(yo, [100.0, 300.0, 400.0])
	combat._gauge[es[0]] = 50.0
	_lanzar(_montar("lluvia_flechas", ["a_cubierto", "os_ven_el_bulto"]), t.pies_de(es[0]))
	_ver(float(combat._gauge[es[0]]) < 50.0, "A cubierto: pierde barra")
	_ver(es[0].has_status(S.A_LA_VISTA) and is_equal_approx(StatsMath.critico_tiro(_otro(yo), es[0]), 0.10)
		and StatsMath.critico_tiro(yo, es[0]) == 0.0, "Os ven el bulto: +10 % de critico a los compañeros, no a ti")
	# LA ZONA
	await _colocar(yo, [100.0, 300.0, 400.0])
	var r0: float = t.radio_de(es[0])
	_lanzar(_montar("lluvia_flechas", ["suelo_de_flechas", "sigue_lloviendo"]), t.pies_de(es[0]))
	_ver(is_equal_approx(t.radio_de(es[0]), r0 * 0.5) and is_equal_approx(t.radio_de(es[1]), t.radio_de(es[1])), "Suelo de flechas: dentro llega la mitad de lejos")
	var hp: float = es[0].current_hp
	var n: int = es[0].stacks_de(S.FLECHAS_CLAVADAS)
	t.charcos.charcos_turno_enemigo(es[0])
	_ver(es[0].current_hp < hp and es[0].stacks_de(S.FLECHAS_CLAVADAS) == n + 1, "Sigue lloviendo: al empezar su turno dentro, otra flecha")


func _perforante() -> void:
	print("--- DISPARO PERFORANTE")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [_sep_a(yo, es[0], 60.0), _sep_a(yo, es[1], 115.0), _sep_a(yo, es[2], 175.0)])
	var base: AbilityData = _montar("disparo_perforante", [])
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[2]).x, t.pies_de(es[2]).y])
	var rep: Array = t.formas_golpe.reparto_habilidad(base, yo)
	_ver(rep.size() == 3 and float(rep[-1]["escala"]) < 1.0, "a los tres, y al de atras menos")
	var ens: AbilityData = _montar("disparo_perforante", ["coge_fuerza", "ensartados_a"])
	rep = t.formas_golpe.reparto_habilidad(ens, yo)
	_ver(rep.map(func(o): return float(o["escala"])).max() > 1.2, "Coge fuerza y Ensartados: al de atras, mas")
	_ver(base.cooldown == 4 and _montar("disparo_perforante", ["recarga_corta_a"]).cooldown == 3, "recarga 4, con el nodo 3")
	for _i in 3:
		es[0].apply_status(S.FLECHAS_CLAVADAS)
	var hu: AbilityData = _montar("disparo_perforante", ["hueco_en_la_coraza_b"])
	tiro.antes(hu, yo, rep)
	_ver(is_equal_approx(tiro.pen_extra(hu, es[0]), 0.24) and tiro.pen_extra(hu, es[1]) == 0.0, "Hueco: +8 % de defensa ignorada por clavada")
	var arr: AbilityData = _montar("disparo_perforante", ["vuelven_al_carcaj_b", "arrancar_de_cuajo"])
	yo.current_energy = 100.0
	_lanzar(arr, t.pies_de(es[2]))
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 1, "Arrancarlas: se van las tres y se queda la de este disparo")
	_ver(is_equal_approx(yo.current_energy, 100.0 + 0.06 * yo.max_energy), "Vuelven al carcaj: 2 %% por cada una (%.0f)" % yo.current_energy)


func _clavadora() -> void:
	print("--- FLECHA CLAVADORA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [80.0, 140.0, 400.0])
	var fa: AbilityData = _montar("flecha_clavadora", ["pie_y_brazo", "al_que_no_se_mueve_a", "blanco_facil"])
	_lanzar_hasta(fa, t.pies_de(es[0]), func() -> bool: return es[0].has_status(S.ENRAIZADO))
	_ver(es[0].has_status(S.ENRAIZADO) and es[0].has_status(S.DEBIL), "Pie y brazo: Enraizado y ademas pega menos")
	_ver(is_equal_approx(StatsMath.blanco_facil(yo, es[0]), 0.15) and StatsMath.blanco_facil(_otro(yo), es[0]) == 0.0, "Blanco facil: solo tus flechas")
	tiro.antes(fa, yo, [])
	_ver(is_equal_approx(tiro.mult_golpe(fa, yo, es[0]), 1.30), "Al que no se mueve: +30 %")
	# LA PRESA
	await _colocar(yo, [80.0, 140.0, 400.0])
	var pr: AbilityData = _montar("flecha_clavadora", ["la_presa", "presa_acosada_b", "la_siguiente_presa"])
	_lanzar(pr, t.pies_de(es[0]))
	var inst = es[0].get_status(S.PRESA)
	_ver(inst != null and inst.usos == 4, "La presa: marcada, 4 flechas")
	if inst == null:
		return
	var otro: Combatant = _otro(yo)
	var n: int = es[0].stacks_de(S.FLECHAS_CLAVADAS)
	var hp: float = es[0].current_hp
	tiro.presa_tras_accion(yo, [es[0]])
	_ver(inst.usos == 4, "si le pegas tu, no salta")
	var antes_p: Combatant = combat._player
	combat._gauge[es[0]] = 60.0
	for _i in 6:   # (la flecha se puede esquivar)
		if es[0].stacks_de(S.FLECHAS_CLAVADAS) > n or inst.usos <= 1:
			break
		tiro.presa_tras_accion(otro, [es[0]])
	_ver(inst.usos < 4 and es[0].current_hp < hp and es[0].stacks_de(S.FLECHAS_CLAVADAS) > n, "le pega un compañero: le sueltas otra flecha y se clava")
	_ver(float(combat._gauge[es[0]]) < 60.0, "Presa acosada: pierde barra")
	combat._player = antes_p
	var quedan: int = inst.usos
	tiro.al_morir(es[0])
	_ver(es[1].has_status(S.PRESA) and es[1].get_status(S.PRESA).usos == quedan, "La siguiente presa: la marca pasa al mas cercano con las que quedaban")
	_ver(_montar("flecha_clavadora", ["la_presa", "caza_larga"]).presa_flechas == 7, "Caza larga: 7 flechas")


func _salto() -> void:
	print("--- SALTO ATRAS")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [4.0, 60.0, 400.0])
	var pies0: Vector2 = t.pies_de(es[0])
	var ab: AbilityData = _montar("salto_atras", ["al_que_te_persigue", "patada_de_salida_a", "tomar_distancia_b"])
	_lanzar(ab, t.pies_de(yo) - lado * 55.0)
	_ver(is_equal_approx(tiro.mult_golpe(ab, yo, es[0]), 1.30), "Al que te persigue: +30 % al que tenias pegado")
	_ver(yo.extra_huida > 0.02 and yo.extra_huida <= 0.20, "Tomar distancia: tu siguiente habilidad, mas (%.3f)" % yo.extra_huida)
	await _esperar_a(func() -> bool: return t._tirones.is_empty() and not combat._fx.ocupado(), 8.0)
	_ver(t.pies_de(es[0]).distance_to(pies0) > 25.0, "Patada de salida: lo aparta (%.0f px)" % t.pies_de(es[0]).distance_to(pies0))
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [40.0, 70.0, 400.0])
	_lanzar(_montar("salto_atras", ["dos_cuerdas", "perderse_de_vista"]), t.pies_de(yo) - lado * 50.0)
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 1 and es[1].stacks_de(S.FLECHAS_CLAVADAS) == 1, "Dos cuerdas: una a cada uno de los dos mas cercanos")
	_ver(yo.en_sigilo(), "Perderse de vista: Sigilo al caer")
