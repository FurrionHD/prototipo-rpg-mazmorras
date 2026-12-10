# PRUEBA (10/12): EL ARBOL DEL TORRENTE en una pelea de verdad (sala propia; memoria arboles-magia-torrente). Empuje fuerte
# (aparta mas), Resaca (al acabar el empujon, vuelve hacia ti), Ola que te lleva (avanzas tu), Derriba (su carga), Charcos (el
# suelo de la ola) y la ficha (Desbordamiento, Avenida larga, Contra la pared). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_torrente.tscn
extends "res://tools/arbol_magia_comun.gd"

const TORRENTE := "res://resources/spells/chorro_agua.tres"


func _zonas_suelo() -> int:
	var n := 0
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			n += 1
	return n


# Suelta 'sp' y espera a que acaben los tirones. Devuelve [distancia de 'e' a quien lo lanza, cuanto se ha movido quien].
func _soltar_y_ver(sp: SpellData, punto: Vector2, e: Combatant) -> Array:
	var yo0: Vector2 = t.pies_de(quien)
	await _soltar(sp, punto, [e])
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 10.0)
	await _esperar(2)
	return [t.pies_de(e).distance_to(t.pies_de(quien)), t.pies_de(quien).distance_to(yo0)]


func _correr() -> void:
	_fichas(TORRENTE, 23)
	var base: SpellData = _montar(TORRENTE, [])
	_ver(is_equal_approx(_montar(TORRENTE, ["empuje_fuerte"]).forma_tiron, -40.0), "Empuje fuerte: aparta 40")
	_ver(is_equal_approx(_montar(TORRENTE, ["desbordamiento"]).forma_ancho, 120.0), "Desbordamiento: 120 de ancho")
	_ver(is_equal_approx(_montar(TORRENTE, ["empuje_fuerte", "derriba_a", "avenida_larga_a"]).forma_radio, 260.0), "Avenida larga: 260")
	_ver(is_equal_approx(_montar(TORRENTE, ["empuje_fuerte", "contra_la_pared_a"]).pared_mult, 0.4), "Contra la pared: +40 %")

	if not await _abrir("prueba_arbol_torrente", 4):
		_fin()
		return
	var desde: Vector2 = centro + Vector2(-200, 0)
	var punto: Vector2 = desde + Vector2(150, 0)
	var e: Combatant = enes[0]
	for k in range(1, 4):
		_colocar(enes[k], desde + Vector2(40 + 30 * k, 420))

	# --- LOS EMPUJES ---
	var sin_estado := func(sp: SpellData) -> SpellData:
		var c: SpellData = sp.duplicate()
		c.prob_estado = 0.0
		return c
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	var d0: float = t.pies_de(e).distance_to(t.pies_de(quien))
	var r_b: Array = await _soltar_y_ver(sin_estado.call(base), punto, e)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	var r_f: Array = await _soltar_y_ver(sin_estado.call(_montar(TORRENTE, ["empuje_fuerte"])), punto, e)
	_ver(float(r_f[0]) - d0 > float(r_b[0]) - d0 + 10.0,
		"Empuje fuerte: lo aparta mas (%.0f frente a %.0f)" % [float(r_f[0]) - d0, float(r_b[0]) - d0])
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	var r_r: Array = await _soltar_y_ver(sin_estado.call(_montar(TORRENTE, ["desbordamiento", "resaca"])), punto, e)
	_ver(float(r_r[0]) < d0 - 5.0, "Resaca: al final esta mas cerca que al empezar (%.0f -> %.0f)" % [d0, float(r_r[0])])

	# --- OLA QUE TE LLEVA ---
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	var r_l: Array = await _soltar_y_ver(sin_estado.call(_montar(TORRENTE, ["empuje_fuerte", "contra_la_pared_a", "ola_que_te_lleva"])), punto, e)
	_ver(float(r_l[1]) > 30.0, "Ola que te lleva: avanzas con la ola (%.0f)" % float(r_l[1]))

	# --- DERRIBA y CHARCOS ---
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	_limpiar()
	# (el slime es inmune al Derribado: no tiene pies. Para ver el nodo, se le quita un momento)
	var inm: Array = e.inmune_estados.duplicate()
	var elem0: int = e.elemento
	e.inmune_estados.erase(StatusEffects.Id.DERRIBADO)
	if e.es_inmune(StatusEffects.Id.DERRIBADO):
		e.elemento = Elementos.Elemento.NINGUNO
	await _soltar(sin_estado.call(_montar(TORRENTE, ["empuje_fuerte", "derriba_a"])), punto, [e])
	_ver(e.has_status(StatusEffects.Id.DERRIBADO) or not e.ctrl_cargas.is_empty(), "Derriba: le llena la barra")
	e.inmune_estados = inm
	e.elemento = elem0
	_limpiar()
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 10.0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(80, 0))
	await _esperar(3)
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			t._charcos.erase(clave)
	await _soltar(sin_estado.call(_montar(TORRENTE, ["desbordamiento", "charcos_b"])), punto, [e])
	_ver(_zonas_suelo() == 1, "Charcos: el suelo de la ola se queda (%d)" % _zonas_suelo())
	var ch: Dictionary = {}
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			ch = t._charcos[clave]
	_ver(not ch.is_empty() and int(ch["turnos"]) == 2 and (ch["f"]).tipo == CombatFormas.Tipo.LINEA, "Charcos: la ola entera, 2 turnos")
	_fin()
