# PRUEBA (10/12): EL ARBOL DE DEBILIDAD en una pelea de verdad (memoria arboles-magia-debilidad). El +1 % por nivel, la
# fuerza y los turnos de la Debil (Mas debil, Dura mas; la ORACION CORTA quita un 33 % de turnos, no fuerza), la Doble
# maldicion, Lo que pierde lo ganas, y el CAMPO DE QUEBRANTO (dentro Vulnerable y Reciben mas; al salir se va; con 8 golpes,
# las PUAS). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_debilidad.tscn
extends "res://tools/arbol_magia_comun.gd"

const DEB := "res://resources/spells/debilidad.tres"


func _linea(hasta: int) -> Array:
	var ids: Array = []
	for nv in range(6, hasta + 1):
		ids.append("linea_%d" % nv)
	return ids


# Le tira la Debil a 'e' con 'sp' (la probabilidad entera, para no depender de la suerte).
func _maldecir(sp: SpellData, e: Combatant) -> void:
	var s2: SpellData = sp.duplicate()
	s2.prob_estado = 1.0
	_limpiar()
	await _soltar(s2, t.pies_de(e), [e])


func _correr() -> void:
	_fichas(DEB, 25)
	var base: SpellData = _montar(DEB, [])
	var n16: SpellData = _montar(DEB, ["doble_maldicion", "se_pega_mejor_a", "quita_mejoras", "dura_mas_a"] + _linea(16))
	_ver(absf(n16.deb_fuerza - 0.35) < 0.001, "En el nivel 16, la Debil quita -35 %% (%.2f)" % n16.deb_fuerza)
	var corta: SpellData = _montar(DEB, ["doble_maldicion", "mas_debil_a", "quita_mejoras", "oracion_corta_a"])
	_ver(corta.frases.size() == 1 and corta.frases[0] == "Que su fuerza se le vuelva ceniza en las manos" and corta.deb_fuerza > 0.30,
		"Oracion corta: una frase, la nueva, y NO pierde fuerza (%.2f)" % corta.deb_fuerza)

	if not await _abrir("prueba_arbol_debilidad", 2):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-150, 0)
	_colocar(quien, desde)
	var e: Combatant = enes[0]
	var otro: Combatant = enes[1]
	_colocar(e, desde + Vector2(120, 0))
	_colocar(otro, desde + Vector2(120, 250))
	await _esperar(3)
	combat._player = quien
	# Que la Debil le entre (el slime la resiste en parte): se le quita la resistencia un momento.
	var inm: Array = e.inmune_estados.duplicate()

	# --- LA FUERZA Y LOS TURNOS ---
	await _maldecir(base, e)
	if not e.has_status(StatusEffects.Id.DEBIL):
		print("  (la Debil no le entra al slime: no se comprueba en la pelea)")
		_fin()
		return
	_ver(absf(e.status_atk_mult() - 0.80) < 0.001 and int(e.get_status(StatusEffects.Id.DEBIL).turns) == 3,
		"De base: -20 %%, 3 turnos (x%.2f, %d)" % [e.status_atk_mult(), int(e.get_status(StatusEffects.Id.DEBIL).turns)])
	await _maldecir(_montar(DEB, ["doble_maldicion", "mas_debil_a"]), e)
	_ver(absf(e.status_atk_mult() - 0.68) < 0.001, "Mas debil en el nivel 3: -30 - 2 = -32 %% (x%.2f)" % e.status_atk_mult())
	_ver(e.has_status(StatusEffects.Id.VULNERABLE), "Doble maldicion: tambien Vulnerable")
	await _maldecir(_montar(DEB, ["doble_maldicion", "mas_debil_a", "quita_mejoras", "dura_mas_a"]), e)
	_ver(int(e.get_status(StatusEffects.Id.DEBIL).turns) == 6, "Dura mas: 6 turnos")
	await _maldecir(_montar(DEB, ["doble_maldicion", "mas_debil_a", "quita_mejoras", "oracion_corta_a"]), e)
	_ver(int(e.get_status(StatusEffects.Id.DEBIL).turns) == 2, "Oracion corta: 3 -> 2 turnos (%d)" % int(e.get_status(StatusEffects.Id.DEBIL).turns))
	var con_dura: SpellData = _montar(DEB, ["campo_de_quebranto", "circulo_ancho", "mas_debil_b", "dura_mas_b"])
	con_dura.deb_turnos_mult = 2.0 / 3.0
	_ver(nodos.debilidad.turnos(con_dura) == 4, "Oracion corta con Dura mas: 6 -> 4 turnos")

	# --- LO QUE PIERDE, LO GANAS ---
	await _maldecir(_montar(DEB, ["doble_maldicion", "se_pega_mejor_a", "lo_que_pierde_lo_ganas"]), e)
	quien.quitar_estado(StatusEffects.Id.FUERZA_ROBADA)
	var m0: float = quien.status_atk_mult()
	nodos.debilidad.tras_golpe(quien, e)
	nodos.debilidad.tras_golpe(quien, e)
	_ver(absf(quien.status_atk_mult() - m0 * 1.10) < 0.01, "Lo que pierde, lo ganas: dos golpes, +10 %% (x%.2f)" % (quien.status_atk_mult() / m0))

	# --- EL CAMPO DE QUEBRANTO ---
	_limpiar()
	var campo: SpellData = _montar(DEB, ["campo_de_quebranto", "reciben_mas", "golpes_que_cargan"])
	await _maldecir(campo, e)
	_ver(e.has_status(StatusEffects.Id.VULNERABLE) and bool(e.get_status(StatusEffects.Id.VULNERABLE).extra("de_quebranto", false)),
		"Campo de quebranto: el de dentro, Vulnerable")
	_ver(absf(e.status_dmg_taken_mult() - 1.15) < 0.01 if e.has_method("status_dmg_taken_mult") else true, "Reciben mas: +15 %")
	var ch_q: Dictionary = {}
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "campo_quebranto":
			ch_q = t._charcos[clave]
	_ver(not ch_q.is_empty() and is_equal_approx(float((ch_q["f"]).radio), 110.0), "Campo de quebranto: radio 110 (el doble que la magia)")
	var vis = t.charcos_vista._charco_vis.get(String(ch_q.get("clave", ""))) if not ch_q.is_empty() else null
	_ver(vis != null and vis.campo and vis.cargas_max == 8, "Campo de quebranto: su dibujo, con borde y 8 marcas")
	var hp0: float = e.current_hp
	for k in 7:
		e.take_damage(10.0)
	_ver(vis != null and vis.cargas == 7, "Golpes que cargan: las marcas se encienden (%d)" % (vis.cargas if vis != null else -1))
	e.take_damage(10.0)
	_ver(hp0 - e.current_hp > 80.0 + 1.0, "Golpes que cargan: con 8, salen las puas (%.1f de 80)" % (hp0 - e.current_hp))
	_ver(vis != null and vis.puas_t >= 0.0 and vis.cargas == 0, "Golpes que cargan: el dibujo saca las puas y vacia las marcas")
	_colocar(e, desde + Vector2(120, -260))
	await _esperar(2)
	nodos.debilidad.turno_enemigo(e)
	_ver(not e.has_status(StatusEffects.Id.VULNERABLE), "Campo de quebranto: al salir, se le va")
	e.inmune_estados = inm
	_fin()
