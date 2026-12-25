# PRUEBA (03/12): LOS ARBOLES DE LA BALLESTA en una pelea tactica de verdad (memoria arboles-ballesta): el virote detonador, plantado
# (no moverte en tu turno) y abrir la coraza. Armazon: tools/base_prueba_arbol.gd; las reglas: scripts/ui/combat_tiro.gd.
#   godot --headless --path . res://tools/prueba_arbol_ballesta.tscn
extends "res://tools/base_prueba_arbol.gd"

const S := StatusEffects.Id

var tiro


func _nombre() -> String:
	return "prueba_arbol_ballesta"


func _arma_main() -> String:
	return "res://resources/weapons/ballesta.tres"


func _pruebas() -> void:
	tiro = combat.habilidades.tiro
	await _plantado()
	await _pesado()
	await _clavo()
	await _perno()
	await _andanada()
	await _recarga()


func _plantado() -> void:
	print("--- PLANTADO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	_ver(yo.quieto_turno == -1 and tiro.esta_quieto(yo), "al empezar el turno, quieto y sin fijar")
	t._inicio_turno[yo] = t.pies_de(yo) + lado * 20.0
	_ver(not tiro.esta_quieto(yo), "a 20 px de donde empezo, se ha movido")
	var re: AbilityData = _montar("recarga_rapida", ["un_paso_de_margen", "cada_vez_mas_firme"])
	_lanzar(re, t.pies_de(yo))
	_ver(is_equal_approx(t.margen_de(yo), 30.0) and tiro.esta_quieto(yo), "con Un paso de margen, 20 px no cuentan")
	tiro.fijar_quieto(yo)
	_ver(yo.quieto_turno == 1 and yo.firme_turnos == 1 and is_equal_approx(yo.mult_firme(), 1.08), "Cada vez mas firme: +8 %")
	t._inicio_turno[yo] = t.pies_de(yo) + lado * 50.0
	tiro.fijar_quieto(yo)
	_ver(yo.quieto_turno == 1, "ya fijado, no cambia hasta el siguiente turno")
	tiro.empieza_turno(yo)
	tiro.fijar_quieto(yo)
	_ver(yo.quieto_turno == 0 and yo.firme_turnos == 0 and is_equal_approx(yo.mult_firme(), 1.0), "fuera del margen: se ha movido y Firme a cero")
	t.marcar_inicio_turno(yo)


func _pesado() -> void:
	print("--- VIROTE PESADO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 400.0])
	yo.quieto_turno = 1
	var ab: AbilityData = _montar("virote_pesado", ["el_ultimo_paga", "agujero_para_todos"])
	_lanzar(ab, t.pies_de(es[1]))
	_ver(is_equal_approx(tiro.mult_golpe(ab, yo, es[1]), 1.40) and is_equal_approx(tiro.mult_golpe(ab, yo, es[0]), 1.0), "El ultimo paga: +40 % al de atras")
	_ver(es[0].stacks_de(S.CORAZA_ABIERTA) == 1 and es[1].stacks_de(S.CORAZA_ABIERTA) == 1, "Agujero para todos: coraza abierta a los dos")
	_ver(es[0].stacks_de(S.FLECHAS_CLAVADAS) == 0, "los virotes no son flechas: no se clavan")
	var mi: AbilityData = _montar("virote_pesado", ["por_el_mismo_agujero", "plantado_b"])
	_lanzar(mi, t.pies_de(es[1]))
	_ver(is_equal_approx(tiro.mult_golpe(mi, yo, es[0]), 1.25 * 1.10), "Plantado +25 % y Por el mismo agujero +10 %")
	var es_b: AbilityData = _montar("virote_pesado", ["pie_en_el_estribo_b"])
	yo.quieto_ahora = true
	var barato: float = yo.coste_hab(es_b, 1)
	yo.quieto_ahora = false
	_ver(is_equal_approx(barato, roundf(yo.coste_hab(es_b, 1) * 0.7)), "Pie en el estribo: -30 % de energia si no te mueves")
	yo.quieto_ahora = true
	await _colocar(yo, [60.0, 300.0, 400.0])
	var uno: AbilityData = _montar("virote_pesado", ["todo_para_uno_b"])
	_lanzar(uno, t.pies_de(es[0]) )
	_ver(is_equal_approx(tiro.mult_golpe(uno, yo, es[0]), 1.30), "Todo para uno: +30 %% si solo pilla a uno (%d)" % tiro._n_huella)


func _clavo() -> void:
	print("--- VIROTE DE CLAVO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [80.0, 110.0, 400.0])
	var ab: AbilityData = _montar("virote_clavo", ["el_detonador", "metralla_a", "carga_gorda"])
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].has_status(S.DETONADOR), "El detonador: se queda clavado (el golpe que lo pone no lo estalla)")
	var hp0: float = es[0].current_hp
	var hp1: float = es[1].current_hp
	var p1: Vector2 = t.pies_de(es[1])
	combat.pasivas_mult._apuntar_dano(es[0], 1.0, _otro(yo))
	_ver(not es[0].has_status(S.DETONADOR) and es[0].current_hp < hp0 and es[1].current_hp < hp1, "otro golpe, de quien sea: estalla y pilla al de al lado")
	_ver(es[0].stacks_de(S.CORAZA_ABIERTA) == 1 and es[1].stacks_de(S.CORAZA_ABIERTA) == 1, "Metralla: coraza abierta a los pillados")
	combat._fx.arrancar_cola()
	await _esperar_a(func() -> bool: return t._tirones.is_empty() and not combat._fx.ocupado(), 8.0)
	_ver(t.pies_de(es[1]).distance_to(p1) > 25.0, "y lo aparta (%.0f px)" % t.pies_de(es[1]).distance_to(p1))
	# se acaba solo
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [80.0, 110.0, 400.0])
	_lanzar(ab, t.pies_de(es[0]))
	hp0 = es[0].current_hp
	for _i in 4:
		es[0].tick_statuses()
		if es[0].detonador_acabado != null:
			break
	var hp_t: float = es[0].current_hp
	tiro.tras_tick(es[0])
	_ver(es[0].current_hp < hp_t and not es[0].has_status(S.DETONADOR), "si nadie le pega, estalla al acabarse")
	# EN CADENA
	await _colocar(yo, [80.0, 110.0, 140.0])
	var ca: AbilityData = _montar("virote_clavo", ["el_detonador", "en_cadena"])
	_lanzar(ca, t.pies_de(es[0]))
	es[1].current_hp = 1.0
	var hp2: float = es[2].current_hp
	combat.pasivas_mult._apuntar_dano(es[0], 1.0, yo)
	_ver(not es[1].is_alive() and es[2].current_hp < hp2, "En cadena: el que cae tambien estalla")
	for e in es:
		e.current_hp = e.max_hp
		combat._gauge[e] = 10.0
	combat.final_pelea._caidos_de_rebote.clear()
	# LOS GARFIOS
	await _colocar(yo, [80.0, 110.0, 400.0])
	var ga: AbilityData = _montar("virote_clavo", ["lo_deja_tieso", "moverse_va_a_doler_b", "de_un_tiron"])
	_lanzar_hasta(ga, t.pies_de(es[0]), func() -> bool: return es[0].has_status(S.GARFIOS) and es[0].has_status(S.ENRAIZADO))
	_ver(es[0].has_status(S.GARFIOS), "Moverse va a doler: lleva los garfios")
	_ver(is_equal_approx(tiro.mult_pasivo(yo, es[0]), 1.15) and is_equal_approx(tiro.mult_pasivo(_otro(yo), es[0]), 1.0), "Lo deja tieso: +15 % tus disparos")
	hp0 = es[0].current_hp
	combat.control_golpe.desplazado(es[0], -10.0, yo)
	var hp_g: float = es[0].current_hp
	combat.control_golpe.desplazado(es[0], -10.0, yo)
	_ver(hp_g < hp0 and is_equal_approx(es[0].current_hp, hp_g), "moverlo le duele, una vez por turno")
	for _i in 4:
		es[0].tick_statuses()
		if es[0].tiron_sangrado:
			break
	hp0 = es[0].current_hp
	_ver(es[0].tiron_sangrado and es[0].has_status(S.SANGRADO), "al irse el Enraizado aun sangra")
	tiro.tras_tick(es[0])
	_ver(es[0].current_hp < hp0 and not es[0].has_status(S.SANGRADO), "De un tiron: todo el Sangrado que quedaba, de golpe")


func _perno() -> void:
	print("--- PERNO DE IMPACTO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [4.0, 300.0, 400.0])
	yo.quieto_turno = 1
	var ab: AbilityData = _montar("perno_impacto", ["a_bocajarro", "cabeza_de_plomo_b", "afianzar_b", "reventar_la_coraza"])
	es[0].apply_status(S.CORAZA_ABIERTA, -1, -1.0, 2)
	tiro.antes(ab, yo, [{"c": es[0], "escala": 1.0}])
	var m: float = tiro.mult_golpe(ab, yo, es[0])
	_ver(m > 1.30 * 1.35 and m <= 1.30 * 1.401, "A bocajarro y Reventar dos corazas (%.3f)" % m)
	_lanzar(ab, t.pies_de(es[0]))
	_ver(not es[0].has_status(S.CORAZA_ABIERTA), "Reventar: las gasta")
	_ver(es[0].texto_barra(S.ATURDIDO) != "" or es[0].has_status(S.ATURDIDO), "Cabeza de plomo: marea si no te mueves")
	_ver(yo.afianzado and yo.plantado_por_muro(), "Afianzar: hasta tu turno no te mueven")
	tiro.empieza_turno(yo)
	_ver(not yo.plantado_por_muro(), "y en tu turno se acaba")
	# BOLA DE BOLERA
	yo = await _turno()
	if yo == null:
		return
	var bo: AbilityData = _montar("perno_impacto", ["bola_de_bolera", "se_le_olvida_el_turno"])
	var choco: bool = false
	for _i in 12:   # (el de detras se puede apartar)
		await _colocar(yo, [30.0, 75.0, 400.0])
		var hp1: float = es[1].current_hp
		combat._gauge[es[0]] = 60.0
		_lanzar(bo, t.pies_de(es[0]))
		if es[1].current_hp < hp1:
			choco = true
			break
	_ver(choco, "Bola de bolera: el de detras se lleva parte del golpe")
	_ver(float(combat._gauge[es[0]]) < 60.0, "Se le olvida el turno: pierde barra")
	es[0].charging = bo
	var pr: AbilityData = _montar("perno_impacto", ["contra_el_que_prepara_a"])
	tiro.antes(pr, yo, [])
	_ver(is_equal_approx(tiro.mult_golpe(pr, yo, es[0]), 1.40), "Contra el que prepara: +40 %")
	es[0].charging = null


func _andanada() -> void:
	print("--- ANDANADA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [40.0, 80.0, 180.0])
	yo.quieto_turno = 1
	var ab: AbilityData = _montar("andanada", ["de_cerca_peor", "segunda_andanada"])
	t.ataque_enemigo.anotar_apunte([t.pies_de(es[2]).x, t.pies_de(es[2]).y])
	_ver(t.formas_golpe.reparto_habilidad(ab, yo).size() == 3 and ab.cooldown == 4, "a todos los de dentro; recarga 4")
	_lanzar(ab, t.pies_de(es[2]))
	_ver(is_equal_approx(tiro.mult_golpe(ab, yo, es[0]), 1.30) and is_equal_approx(tiro.mult_golpe(ab, yo, es[2]), 1.0), "De cerca, peor: +30 % a la mitad de cerca")
	_ver(int(combat.habilidades._tocados_hab.get(es[0], 0)) == 2, "Segunda andanada: sin moverte, dos veces")
	await _colocar(yo, [40.0, 80.0, 180.0])
	yo.quieto_turno = 0
	_lanzar(ab, t.pies_de(es[2]))
	_ver(int(combat.habilidades._tocados_hab.get(es[0], 0)) == 1, "si te has movido, una")
	await _colocar(yo, [40.0, 80.0, 180.0])
	_lanzar(_montar("andanada", ["todos_por_el_agujero"]), t.pies_de(es[2]))
	_ver(es.all(func(e): return e.stacks_de(S.CORAZA_ABIERTA) == 1), "Todos por el agujero: coraza abierta a cada uno")
	await _colocar(yo, [40.0, 400.0, 500.0])
	_lanzar(_montar("andanada", ["los_tres_al_mismo_b"]), t.pies_de(es[0]))
	_ver(int(combat.habilidades._tocados_hab.get(es[0], 0)) == 3, "Los tres al mismo: si solo hay uno, tres virotes")


func _recarga() -> void:
	print("--- RECARGA RAPIDA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [100.0, 300.0, 400.0])
	yo.quieto_turno = 1
	yo.current_energy = 100.0
	var barra: float = float(combat._gauge[yo])
	var ab: AbilityData = _montar("recarga_rapida", ["pies_en_la_tierra_a", "echar_raices_a", "aprovechar_el_paron", "nido_preparado", "ya_te_tengo"])
	_lanzar(ab, t.pies_de(yo))
	_ver(combat._turnos_extra.has(yo) and is_equal_approx(float(combat._gauge[yo]), barra), "Turno extra: vuelve a actuar sin tocar su barra (%.0f)" % float(combat._gauge[yo]))   # (25/12)
	combat._turnos_extra.clear()
	_ver(is_equal_approx(yo.current_energy, 100.0 + yo.max_energy * 0.15), "Aprovechar el paron: 15 %% de energia (%.0f)" % yo.current_energy)
	_ver(yo.get_status(S.PRESTEZA).turns == 4, "Nido preparado: 4 turnos")
	_ver(yo.plantado_por_muro(), "Echar raices: no te mueven")
	var hp: float = yo.current_hp
	yo.take_damage(100.0)
	_ver(is_equal_approx(hp - yo.current_hp, 85.0), "Con los pies en la tierra: -15 %% (%.1f)" % (hp - yo.current_hp))
	# YA TE TENGO
	_ver(not tiro.ya_te_tengo(es[0]), "lejos, no dispara")
	await _colocar(yo, [5.0, 300.0, 400.0])
	var p0: Vector2 = t.pies_de(es[0])
	_ver(tiro.ya_te_tengo(es[0]) and not tiro.ya_te_tengo(es[0]), "Ya te tengo: al que se pega, una vez")
	combat._fx.arrancar_cola()
	await _esperar_a(func() -> bool: return t._tirones.is_empty() and not combat._fx.ocupado(), 8.0)
	_ver(t.pies_de(es[0]).distance_to(p0) > 15.0, "y lo aparta (%.0f px)" % t.pies_de(es[0]).distance_to(p0))
	# MANOS LIGERAS
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [100.0, 300.0, 400.0])
	var otro: Combatant = _otro(yo)
	t._colocar(otro, t.cuerpo_de(otro), t.pos_de(yo) - lado * 40.0)
	otro.statuses.clear()
	yo.apply_status(S.LENTO)
	var de: Vector2 = t.pies_de(yo)
	var ml: AbilityData = _montar("recarga_rapida", ["recargar_corriendo", "gratis_b", "sacudirse_b", "dedos_de_ladron", "todos_a_una"])
	_ver(ml.coste(1) == 0.0, "Gratis: 0 de energia")
	_lanzar(ml, de + lado.rotated(PI * 0.5) * 45.0)
	_ver(yo.has_status(S.PRESTEZA) and not yo.has_status(S.LENTO), "Sacudirse: fuera el Lento")
	_ver(otro.has_status(S.PRESTEZA), "Todos a una: Presteza al compañero de al lado")
	await _esperar_a(func() -> bool: return t.crias._deslices.is_empty(), 5.0)
	_ver(t.pies_de(yo).distance_to(de) > 25.0, "Recargar corriendo: te mueves (%.0f px)" % t.pies_de(yo).distance_to(de))
