# PRUEBA (06/12): EL ARBOL DE LA LUZ RESTAURADORA en una pelea de verdad (sala propia), lo que va en el paso 1: Circulo ancho
# (radio), Oracion corta (2 frases, cura x0,85), Al mas herido (el que menos vida tiene se lleva mas, lo mismo en total),
# Amparo (Baluarte al que estaba casi muerto), Limpia (le quita el veneno) y Deslumbra (Ceguera a los enemigos del
# circulo, no a los de fuera). Y la ficha de cada nodo.
#   godot --headless --path . res://tools/prueba_arbol_luz.tscn
extends "res://tools/arbol_magia_comun.gd"

const LUZ := "res://resources/spells/luz_restauradora.tres"


# Lanza la Luz 'sp' (de 'quien') con la vida de cada uno de 'vidas' (fracciones de 1000). Devuelve lo que sube cada uno.
func _curar(sp: SpellData, vidas: Array) -> Array:
	var antes: Array = []
	for k in vidas.size():
		var c: Combatant = combat._aliados[k]
		c.max_hp = 1000.0
		c.current_hp = 1000.0 * float(vidas[k])
		antes.append(c.current_hp)
	combat._player = quien
	combat.magia.apoyo_magia._curar_con_hechizo(sp)
	var out: Array = []
	for k in vidas.size():
		out.append(combat._aliados[k].current_hp - float(antes[k]))
	return out


func _correr() -> void:
	_fichas(LUZ, 31)
	if not await _abrir("prueba_arbol_luz", 2):
		_fin()
		return
	if combat._aliados.size() < 2:
		_ver(false, "hace falta un compañero")
		_fin()
		return
	var otro: Combatant = combat._aliados[1]
	_colocar(quien, centro)
	_colocar(otro, centro + Vector2(-60, 0))
	for k in range(2, combat._aliados.size()):
		_colocar(combat._aliados[k], centro + Vector2(60 * k, 60))
	var n: int = combat._aliados.size()
	var vidas_igual: Array = []
	for _k in n:
		vidas_igual.append(0.3)
	await _esperar(3)
	for c in combat._aliados:
		c.statuses.clear()

	# --- CIRCULO ANCHO y ORACION CORTA ---
	var base: SpellData = _montar(LUZ, [])
	_ver(is_equal_approx(_montar(LUZ, ["circulo_ancho"]).forma_radio, 260.0), "Circulo ancho: el circulo, de 200 a 260")
	var oracion: SpellData = _montar(LUZ, ["circulo_ancho", "luz_que_se_queda", "oracion_corta_q"])
	_ver(oracion.longitud() == 2 and oracion.frases[1] == "Mientras quede luz, aquí no cae nadie",
		"Oracion corta: dos frases, la segunda la nueva (%s)" % str(oracion.frases))
	var cb: Array = _curar(_montar(LUZ, ["circulo_ancho", "luz_que_se_queda"]), vidas_igual)
	var co: Array = _curar(oracion, vidas_igual)
	_ver(absf(float(co[0]) / float(cb[0]) - 0.85) < 0.03, "Oracion corta: cura un 85 %% (%.0f de %.0f)" % [co[0], cb[0]])

	# --- AL MAS HERIDO ---
	var vidas: Array = [0.6, 0.1]   # (a media vida: el que se llena corta la cura y no se ve el reparto)
	for _k in range(2, n):
		vidas.append(0.6)
	var sp_h: SpellData = _montar(LUZ, ["circulo_ancho", "al_mas_herido"])
	var sp_p: SpellData = sp_h.duplicate()   # la misma (con la potencia del nodo), sin el reparto
	sp_p.cura_reparto_herido = 0.0
	var parejo: Array = _curar(sp_p, vidas)
	var herido: Array = _curar(sp_h, vidas)
	var s0: float = 0.0
	var s1: float = 0.0
	for k in n:
		s0 += float(parejo[k])
		s1 += float(herido[k])
	print("  parejo %s · al herido %s" % [str(parejo), str(herido)])
	_ver(float(herido[1]) > float(parejo[1]) * 1.2 and float(herido[0]) < float(parejo[0]),
		"Al mas herido: el de la vida baja se lleva mas y el lleno menos")
	_ver(absf(s1 - s0) < s0 * 0.05, "Al mas herido: lo que cura en total, igual (%.0f y %.0f)" % [s0, s1])

	# --- AMPARO y LIMPIA ---
	for c in combat._aliados:
		c.statuses.clear()
	otro.apply_status(StatusEffects.Id.VENENO)
	var vidas_amp: Array = [0.6, 0.1]
	for _k in range(2, n):
		vidas_amp.append(0.6)
	_curar(_montar(LUZ, ["amparo", "limpia"]), vidas_amp)
	_ver(otro.has_status(StatusEffects.Id.BALUARTE) and not quien.has_status(StatusEffects.Id.BALUARTE),
		"Amparo: Baluarte al que estaba por debajo del 30 %, no al otro")
	_ver(not otro.has_status(StatusEffects.Id.VENENO), "Limpia: le quita el veneno")

	# --- LUZ QUE SE QUEDA: al instante el 70 %, deja su zona, al empezar el turno dentro otro 25 %, y se seca en 2 turnos ---
	var tm = combat.turno_mapa
	var sp_q: SpellData = _montar(LUZ, ["circulo_ancho", "luz_que_se_queda"])
	var sp_q100: SpellData = sp_q.duplicate()
	sp_q100.cura_inmediata = 1.0
	sp_q100.cura_queda_turnos = 0
	var entera: Array = _curar(sp_q100, vidas_igual)
	for k in tm._charcos.keys():
		if String(tm._charcos[k].get("grande", "")) == "luz":
			tm._charcos.erase(k)
	var al_ins: Array = _curar(sp_q, vidas_igual)
	_ver(absf(float(al_ins[1]) / float(entera[1]) - 0.70) < 0.02, "Luz que se queda: al instante el 70 %% (%.0f de %.0f)" % [al_ins[1], entera[1]])
	var zonas: Array = tm._charcos.keys().filter(func(k): return String(tm._charcos[k].get("grande", "")) == "luz")
	_ver(zonas.size() == 1, "Luz que se queda: deja su zona en el suelo")
	var hp0: float = otro.current_hp
	combat.magia.nodos_magia.luz.zona_empezar_turno(otro)
	_ver(absf((otro.current_hp - hp0) / float(entera[1]) - 0.25) < 0.02,
		"Luz que se queda: al empezar su turno dentro, otro 25 %% (+%.0f)" % (otro.current_hp - hp0))
	_colocar(otro, centro + Vector2(0, 700))
	await _esperar(2)
	hp0 = otro.current_hp
	combat.magia.nodos_magia.luz.zona_empezar_turno(otro)
	_ver(is_equal_approx(otro.current_hp, hp0), "Luz que se queda: fuera de la zona, nada")
	_colocar(otro, centro + Vector2(-60, 0))
	tm.charcos.charcos_empezar_turno(quien)
	_ver(not zonas.is_empty() and tm._charcos.has(zonas[0]), "Luz que se queda: tras un turno del que la lanzo, sigue")
	tm.charcos.charcos_empezar_turno(quien)
	_ver(not zonas.is_empty() and not tm._charcos.has(zonas[0]), "Luz que se queda: tras dos, se seca")
	await _esperar(2)

	# --- ESCUDO DE LUZ: lo que sobra, como escudo, hasta el 30 %; se come el golpe; al romperse no moja; el agua mayor manda ---
	for c in combat._aliados:
		c.statuses.clear()
		c.runa_escudo_agua = 0.0
		c.runa_escudo_max = 0.0
		c.escudo_luz = false
	var sp_e: SpellData = _montar(LUZ, ["amparo", "escudo_de_luz"])
	var casi: Array = []
	for _k in n:
		casi.append(0.97)
	_curar(sp_e, casi)
	_ver(quien.escudo_luz and quien.runa_escudo_agua > 0.0 and quien.runa_escudo_agua <= 300.01,
		"Escudo de luz: lo que sobra se le queda de escudo, hasta el 30 %% de su vida (%.0f)" % quien.runa_escudo_agua)
	for _r in 4:
		_curar(sp_e, casi)
	_ver(quien.runa_escudo_agua <= 300.01, "Escudo de luz: aunque se cure mas veces, no pasa del 30 %% (%.0f)" % quien.runa_escudo_agua)
	combat._update_hp()
	await _esperar(2)
	_ver(load("res://scripts/fx/escudo_luz.gd").de(tm.cuerpo_de(quien)) != null, "Escudo de luz: lleva el halo y las alas")
	var esc0: float = quien.runa_escudo_agua
	var hp_e: float = quien.current_hp
	quien.take_damage(esc0 * 0.5)
	_ver(is_equal_approx(quien.current_hp, hp_e) and quien.runa_escudo_agua < esc0, "Escudo de luz: se come el golpe antes que la vida")
	quien.take_damage(esc0 * 2.0)
	_ver(quien.runa_escudo_agua <= 0.0 and not quien.runa_agua_rota, "Escudo de luz: se rompe y no moja (eso es de la Marea)")
	otro.runa_escudo_agua = 500.0
	otro.runa_escudo_max = 500.0
	otro.escudo_luz = false
	_curar(sp_e, casi)
	_ver(not otro.escudo_luz and is_equal_approx(otro.runa_escudo_agua, 500.0), "Escudo de luz: con un escudo de agua mayor, se queda el agua")
	otro.runa_escudo_agua = 0.0
	otro.runa_escudo_max = 0.0

	# --- DESLUMBRA (probabilidad entera): dentro si, fuera no ---
	_colocar(enes[0], centro + Vector2(0, 120))
	_colocar(enes[1], centro + Vector2(0, 600))
	await _esperar(3)
	for e in enes:
		e.statuses.clear()
	var des: SpellData = _montar(LUZ, ["amparo", "escudo_de_luz", "deslumbra_e"])
	des.ciega_prob = 1.0
	_curar(des, vidas_igual)
	_ver(enes[0].has_status(StatusEffects.Id.CEGUERA) or enes[0].es_inmune(StatusEffects.Id.CEGUERA),
		"Deslumbra: el enemigo de dentro del circulo, ciego")
	_ver(not enes[1].has_status(StatusEffects.Id.CEGUERA), "Deslumbra: el de fuera, no")
	_fin()
