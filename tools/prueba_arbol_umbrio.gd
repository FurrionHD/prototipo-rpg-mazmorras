# PRUEBA (12/12): EL MANTO UMBRIO (legendaria, oscuridad; memoria arboles-magia-manto-umbrio). El arbol de los Mantos con
# numeros de legendaria, TERROR, ACECHO, el ESCUDO DE SOMBRA, el PACTO y MEDIANOCHE en una pelea de verdad, que lo que se
# ve LLEGA al jugador y que pasa a la pelea siguiente con lo que le queda.
#   godot --headless --path . res://tools/prueba_arbol_umbrio.tscn
extends "res://tools/arbol_magia_comun.gd"

const _M = preload("res://scripts/ui/magia/nodos_mantos.gd")
const _U = preload("res://scripts/ui/magia/nodos_umbrio.gd")
const _TArbol = preload("res://scripts/ui/magia/arbol_guardado.gd")
const UMBRIO := "res://resources/spells/manto_umbrio.tres"


func _correr() -> void:
	_fichas(UMBRIO, 27)
	var base: SpellData = _montar(UMBRIO, [])
	_ver(is_equal_approx(base.imbue_pct, 0.25) and base.imbue_usos == 15 and base.elemento == Elementos.Elemento.OSCURIDAD
		and base.imbue_estado == StatusEffects.Id.CEGUERA, "De base: 25 %, 15 golpes, oscuridad y Ceguera")
	var hondo: SpellData = _montar(UMBRIO, ["manto_hondo", "mas_usos"])
	_ver(is_equal_approx(hondo.filo_mult, 1.2) and hondo.imbue_pct >= 0.40 and hondo.imbue_usos == 22,
		"Manto hondo 40 %% (%.3f) x1,2 y Mas usos 22" % hondo.imbue_pct)
	var grupo: SpellData = _montar(UMBRIO, ["manto_para_el_grupo"])
	_ver(grupo.imbue_usos == 12 and grupo.frases.size() == 4 and grupo.coste_mana > base.coste_mana * 1.4,
		"Para el grupo: 12 golpes, 4 frases, mana x1,5 (%d -> %d)" % [base.coste_mana, grupo.coste_mana])
	var terror: SpellData = _montar(UMBRIO, ["manto_hondo", "agarra_mejor_a", "terror"])
	_ver(terror.manto_contra >= 0.30 and is_equal_approx(terror.manto_terror, 0.25), "Terror: contragolpe del 30 % y 25 % de Miedo")
	_ver(is_equal_approx(_montar(UMBRIO, ["manto_hondo", "agarra_mejor_a", "acecho"]).manto_acecho, 0.3), "Acecho: amenaza x0,3")
	for r in ["a", "b"]:
		var nv4: String = "terror" if r == "a" else "aura"
		var pre: Array = ["manto_hondo", "agarra_mejor_a", nv4] if r == "a" else ["manto_para_el_grupo", "agarra_mejor_b", nv4]
		_ver(_montar(UMBRIO, pre + ["escudo_de_sombra_" + r]).manto_escudo >= 0.40 and _montar(UMBRIO, pre + ["pacto_" + r]).manto_pacto == 2
			and _montar(UMBRIO, pre + ["medianoche_" + r]).filo_final == 6, "Rama %s: los TRES finales del Nv5 (escudo, pacto, medianoche)" % r.to_upper())
	if not await _abrir("prueba_arbol_umbrio", 2):
		_fin()
		return
	await _en_pelea()
	_fin()


func _poner(ids: Array) -> SpellData:
	var sp: SpellData = _montar(UMBRIO, ids)
	quien.aplicar_imbue(sp.elemento_imbuido(), sp.imbue_pct * sp.filo_mult, sp.imbue_usos, true, sp.imbue_estado, sp.imbue_prob,
		sp.imbue_intensidad, 0.0, false, sp.imbue_spd_mult)
	combat.magia.nodos_magia.filos.al_poner(sp, quien)
	return sp


func _viaja(peso_renace: bool) -> bool:
	for ev in combat._fx._cola:
		if int(ev.get("estilo", -1)) == CombatFX.Estilo.ARBOL_MANTO and int(ev.get("elem", -1)) == Elementos.Elemento.OSCURIDAD:
			if not peso_renace or absf(float(ev.get("peso", 1.0)) - _M.PESO_RENACE) < 0.05:
				return true
	return combat._fx.ocupada()


func _en_pelea() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(30, 0))
	await _esperar(3)
	combat._player = quien
	e.invulnerable = false
	var guardado: Array = [e.inmune_estados.duplicate(), e.elemento]
	e.inmune_estados = []
	e.elemento = Elementos.Elemento.NINGUNO
	# ESCUDO DE SOMBRA: 40 % de su vida, de oscuridad (la oscuridad lo gasta a la mitad) y lo ve el jugador.
	_limpiar()
	quien.runa_escudo_agua = 0.0
	_poner(["manto_hondo", "agarra_mejor_a", "terror", "escudo_de_sombra_a"])
	var esc: float = quien.runa_escudo_agua
	_ver(absf(esc - quien.max_hp * 0.40) < 0.5 and _M.elem_escudo(quien) == Elementos.Elemento.OSCURIDAD,
		"Escudo de sombra: 40 %% de su vida (%.1f), de oscuridad" % esc)
	var vals: Array = combat.espejo.instantanea_red._valores([quien], true)
	_ver(int(vals[0][11][4]) == Elementos.Elemento.OSCURIDAD, "Escudo de sombra: su elemento viaja al jugador")
	_ver(_M.antes_de_encajar(quien, esc, Elementos.Elemento.OSCURIDAD) < 0.01 and absf(quien.runa_escudo_agua - esc * 0.5) < 0.5,
		"Escudo de sombra: la oscuridad lo gasta a la mitad")
	quien.runa_escudo_agua = 0.0
	if quien.has_meta(_M.META_ESCUDO):
		quien.remove_meta(_M.META_ESCUDO)
	# TERROR: contragolpe del 30 % y, con su prob, una carga de Miedo al que le pego.
	var hp_e: float = e.current_hp
	_M.al_encajar(combat, e, quien, 100.0)
	_ver(absf((hp_e - e.current_hp) - 30.0) < 0.5, "Terror: el contragolpe es el 30 %% del golpe (%.1f)" % (hp_e - e.current_hp))
	var miedo := false
	for i in 40:
		await get_tree().process_frame   # (el contragolpe va una vez por accion: en el mismo fotograma solo tiraba la primera)
		_M.al_encajar(combat, e, quien, 1.0)
		if e.cargas_control(StatusEffects.Id.MIEDO) > 0 or e.has_status(StatusEffects.Id.MIEDO):
			miedo = true
			break
	_ver(miedo, "Terror: le pone cargas de Miedo al que le pega")
	# ACECHO: amenaza x0,3 y Sigilo al ponerselo; al irse, vuelve su amenaza.
	_limpiar()
	quien.quitar_estado(StatusEffects.Id.SIGILO)
	var am0: float = quien.amenaza_gen
	_poner(["manto_hondo", "agarra_mejor_a", "acecho"])
	_ver(is_equal_approx(quien.amenaza_gen, am0 * 0.3) and quien.has_status(StatusEffects.Id.SIGILO),
		"Acecho: amenaza x0,3 (%.2f -> %.2f) y entra en Sigilo" % [am0, quien.amenaza_gen])
	_poner(["manto_hondo", "agarra_mejor_a", "acecho"])
	_ver(is_equal_approx(quien.amenaza_gen, am0 * 0.3), "Acecho: volver a ponerlo no lo multiplica otra vez")
	_M.quitar(quien)
	_ver(is_equal_approx(quien.amenaza_gen, am0), "Acecho: al irse, su amenaza de antes")
	quien.quitar_estado(StatusEffects.Id.SIGILO)
	# PACTO: cae y la sombra le sostiene 2 turnos (en 1 de vida, no baja); si nadie le cura, cae; si le curan, se salva.
	var vida: float = quien.max_hp
	for curado in [false, true]:
		_limpiar()
		quien.current_hp = vida
		_poner(["manto_hondo", "agarra_mejor_a", "terror", "pacto_a"])
		combat._fx.cancelar()
		quien.take_damage(quien.current_hp + 50.0)
		_ver(quien.is_alive() and quien.current_hp <= 1.0 and quien.has_status(StatusEffects.Id.PACTO),
			"Pacto: al caer se queda en pie con la sombra (%.1f de vida)" % quien.current_hp)
		_ver(quien.imbue_usos <= 0 and not quien.has_meta(_M.META_MANTO), "Pacto: el manto se gasta")
		if not curado:
			_ver(_viaja(true), "Pacto: la sombra que le envuelve viaja como un golpe (lo ve el jugador)")
			quien.take_damage(500.0)
			_ver(quien.is_alive(), "Pacto: mientras dura, los golpes no le tumban")
		_U.empezar_turno(combat, quien)
		_U.empezar_turno(combat, quien)
		_ver(quien.is_alive() and quien.has_status(StatusEffects.Id.PACTO), "Pacto: aguanta sus 2 turnos")
		if curado:
			quien.current_hp = vida * 0.3
		_U.empezar_turno(combat, quien)
		if curado:
			_ver(quien.is_alive() and not quien.has_status(StatusEffects.Id.PACTO), "Pacto: si le curan a tiempo, se salva")
		else:
			_ver(not quien.is_alive() and not quien.has_status(StatusEffects.Id.PACTO), "Pacto: si nadie le cura, cae de verdad")
		quien.current_hp = vida
	_limpiar()
	quien.current_hp = vida
	quien.take_damage(vida + 1.0)
	_ver(not quien.is_alive(), "Pacto: solo una vez (sin el manto, cae)")
	quien.current_hp = vida
	# MEDIANOCHE: al acabarse, estalla en oscuridad: daño y Ceguera al de cerca, y viaja.
	_limpiar()
	e.quitar_estado(StatusEffects.Id.CEGUERA)
	_poner(["manto_para_el_grupo", "agarra_mejor_b", "aura", "medianoche_b"])
	f.tras_golpe(quien, e, {"dmg_imbue": 10.0, "damage": 50.0})
	hp_e = e.current_hp
	combat._fx.cancelar()
	f.al_agotarse(quien)
	_ver(_viaja(false), "Medianoche: el estallido viaja como un golpe")
	_ver(e.current_hp < hp_e and e.has_status(StatusEffects.Id.CEGUERA), "Medianoche: daño de oscuridad y Ceguera al de cerca (%.1f)" % (hp_e - e.current_hp))
	e.inmune_estados = guardado[0]
	e.elemento = guardado[1]
	await _a_la_siguiente()


# lo del arbol pasa a la pelea siguiente con lo que le queda (el Acecho, el Pacto sin usar, el escudo gastado).
func _a_la_siguiente() -> void:
	_limpiar()
	quien.runa_escudo_agua = 0.0
	_poner(["manto_hondo", "agarra_mejor_a", "acecho", "escudo_de_sombra_a"])
	quien.runa_escudo_agua *= 0.5
	quien.imbue_usos = 5
	var queda: float = quien.runa_escudo_agua
	var pj := PersonajeData.new()
	Game.estados_mapa.guardar_imbue_en_ficha(quien, pj)
	var c2 := Combatant.new("otra pelea", 1, Abilities.new(), 1.0, 1.0, 1.0, 1.0)
	c2.max_hp = quien.max_hp
	var am2: float = c2.amenaza_gen
	Game.estados_mapa.restaurar_imbue_de_ficha(c2, pj)
	_TArbol.enganchar(combat, c2)
	_ver(c2.imbue_usos == 5 and c2.has_meta(_M.META_MANTO), "Siguiente pelea: sigue el Manto con los 5 golpes que le quedaban")
	_ver(absf(c2.runa_escudo_agua - queda) < 0.5 and _M.elem_escudo(c2) == Elementos.Elemento.OSCURIDAD,
		"Siguiente pelea: el escudo con LO QUE LE QUEDABA (%.1f) y de oscuridad" % c2.runa_escudo_agua)
	_ver(is_equal_approx(c2.amenaza_gen, am2 * 0.3), "Siguiente pelea: sigue el Acecho")
	_limpiar()
	_poner(["manto_hondo", "agarra_mejor_a", "terror", "pacto_a"])
	var pj2 := PersonajeData.new()
	Game.estados_mapa.guardar_imbue_en_ficha(quien, pj2)
	var c3 := Combatant.new("otra pelea", 1, Abilities.new(), 1.0, 1.0, 1.0, 1.0)
	Game.estados_mapa.restaurar_imbue_de_ficha(c3, pj2)
	_TArbol.enganchar(combat, c3)
	_ver(c3.pacto == 2 and c3.al_pactar.is_valid(), "Siguiente pelea: el Pacto sin usar sigue")
	_M.quitar(quien)
