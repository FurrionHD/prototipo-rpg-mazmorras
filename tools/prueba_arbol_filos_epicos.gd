# PRUEBA (11/12): LOS FILOS EPICOS, RADIANTE Y UMBRIO (memoria arboles-magia-filos-epicos), y la regla nueva de TODOS los
# Filos: EL FINAL SALTA UNA VEZ POR LANZAMIENTO (con el grupo, una y no cuatro; al volver a tirarlo, salta ahi).
#   godot --headless --path . res://tools/prueba_arbol_filos_epicos.tscn
extends "res://tools/arbol_magia_comun.gd"

const _TFormulaCura = preload("res://scripts/items/magia/formula_cura.gd")
const FILOS := {"filo_radiante": "Que el sol despierte en cada acero a mi lado", "filo_umbrio": "Que la noche aceche en cada rincón"}


func _ruta(k: String) -> String:
	return "res://resources/spells/%s.tres" % k


func _correr() -> void:
	for k in FILOS:
		_fichas(_ruta(k), 25)
		var base: SpellData = _montar(_ruta(k), [])
		_ver(is_equal_approx(base.imbue_pct, 0.50) and base.imbue_usos == 15, "%s: de base, 50 %% y 15 usos" % base.nombre)
		var hondo: SpellData = _montar(_ruta(k), ["filo_hondo"])
		_ver(is_equal_approx(hondo.imbue_pct * hondo.filo_mult, (0.75 + 0.01) * 1.2),
			"%s: Filo hondo en el nivel 2 = (75 + 1) x 1,2 (%.3f)" % [base.nombre, hondo.imbue_pct * hondo.filo_mult])
		var grupo: SpellData = _montar(_ruta(k), ["filo_para_el_grupo"])
		_ver(grupo.imbue_usos == 12 and grupo.frases[-1] == FILOS[k], "%s: para el grupo, 12 usos y su frase (%s)" % [base.nombre, grupo.frases[-1]])
		_ver(_montar(_ruta(k), ["filo_hondo", "mas_usos_a"]).imbue_usos == 21, "%s: Mas usos, 21" % base.nombre)
	if not await _abrir("prueba_arbol_filos_epicos", 2):
		_fin()
		return
	await _cada_golpe()
	await _finales()
	await _campos()
	_fin()


func _poner(k: String, ids: Array, q: Combatant = null) -> SpellData:
	var sp: SpellData = _montar(_ruta(k), ids)
	var p: Combatant = q if q != null else quien
	combat.magia.nodos_magia.filos.al_poner(sp, p)
	p.imbue_usos = 5
	return sp


func _cada_golpe() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(70, 0))
	await _esperar(3)
	combat._player = quien
	# FILO QUE ALUMBRA: 1 % del golpe, como mucho el 1 % de su vida
	quien.current_hp = quien.max_hp * 0.5
	var hp0: float = quien.current_hp
	_poner("filo_radiante", ["filo_hondo", "agarra_mejor_a", "filo_que_alumbra"])
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0, "damage": 500.0})
	_ver(absf((quien.current_hp - hp0) - minf(5.0, quien.max_hp * 0.01)) < 0.5, "Filo que alumbra: cura el 1 %% del golpe (%.1f)" % (quien.current_hp - hp0))
	hp0 = quien.current_hp
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0, "damage": quien.max_hp * 10.0})
	_ver(absf((quien.current_hp - hp0) - quien.max_hp * 0.01) < 0.5, "Filo que alumbra: tope del 1 %% de su vida (%.1f)" % (quien.current_hp - hp0))
	# A LA VISTA: contra un Vulnerable, +10 % de la luz del golpe
	_limpiar()
	_poner("filo_radiante", ["filo_hondo", "agarra_mejor_a", "a_la_vista_a"])
	e.apply_status(StatusEffects.Id.VULNERABLE)
	var hp_e: float = e.current_hp
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0, "damage": 500.0})
	_ver(absf((hp_e - e.current_hp) - 10.0) < 0.5, "A la vista: +10 %% de la luz contra el Vulnerable (%.1f)" % (hp_e - e.current_hp))
	# GOLPE EN LA OSCURIDAD: contra un Cegado, el 10 % del golpe como daño verdadero
	_limpiar()
	_poner("filo_umbrio", ["filo_hondo", "agarra_mejor_a", "golpe_en_la_oscuridad_a"])
	hp_e = e.current_hp
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0, "damage": 500.0})
	_ver(is_equal_approx(hp_e, e.current_hp), "Golpe en la oscuridad: sin Ceguera, nada")
	e.apply_status(StatusEffects.Id.CEGUERA)
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0, "damage": 500.0})
	_ver(absf((hp_e - e.current_hp) - 50.0) < 0.5, "Golpe en la oscuridad: el 10 %% del golpe (%.1f)" % (hp_e - e.current_hp))
	# SIN AVISAR: Sigilo al ponerlo y cada 3 golpes
	quien.quitar_estado(StatusEffects.Id.SIGILO)
	_poner("filo_umbrio", ["filo_hondo", "agarra_mejor_a", "sin_avisar"])
	_ver(quien.has_status(StatusEffects.Id.SIGILO), "Sin avisar: Sigilo al ponerselo")
	quien.quitar_estado(StatusEffects.Id.SIGILO)
	f.tras_golpe(quien, e, {"dmg_imbue": 1.0})
	f.tras_golpe(quien, e, {"dmg_imbue": 1.0})
	_ver(not quien.has_status(StatusEffects.Id.SIGILO), "Sin avisar: con 2 golpes, aun no")
	f.tras_golpe(quien, e, {"dmg_imbue": 1.0})
	_ver(quien.has_status(StatusEffects.Id.SIGILO), "Sin avisar: al tercero, Sigilo")
	f.al_agotarse(quien)


func _finales() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	_limpiar()
	# AMANECER CON EL GRUPO: dos portadores del MISMO lanzamiento; cura UNA vez, al acabarse el ultimo
	var otro: Combatant = combat._aliados[1] if combat._aliados.size() > 1 else null
	if otro == null:
		print("  (un solo personaje de los tuyos: el Amanecer del grupo no se comprueba)")
	else:
		_colocar(otro, centro + Vector2(-60, 0))
		await _esperar(2)
		var sp: SpellData = _montar(_ruta("filo_radiante"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_claridad", "amanecer_b"])
		f.portadores(sp, quien)   # (empieza el lanzamiento)
		f.al_poner(sp, quien)
		f.al_poner(sp, otro)
		for c in [quien, otro]:
			c.current_hp = c.max_hp * 0.3
		f.tras_golpe(quien, e, {"dmg_imbue": 100.0})
		f.al_agotarse(quien)
		_ver(is_equal_approx(quien.current_hp, quien.max_hp * 0.3), "Amanecer: con el otro portador aun con filo, todavia no")
		f.al_agotarse(otro)
		var pct: float = 0.05 + _TFormulaCura.pct_magia(combat.magia._lanza())
		_ver(absf(quien.current_hp - quien.max_hp * (0.3 + pct)) < 1.0 and absf(otro.current_hp - otro.max_hp * (0.3 + pct)) < 1.0,
			"Amanecer: al acabarse el ultimo, UNA cura del %d %% a los dos" % roundi(pct * 100.0))
	# VOLVER A TIRARLO: el final del anterior salta al volver a ponerlo (Pira final), y el nuevo empieza limpio
	_limpiar()
	_poner("filo_ardiente", ["filo_hondo", "agarra_mejor_a", "sangre_que_arde", "pira_final_a"])
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0})
	e.apply_status(StatusEffects.Id.QUEMADURA)
	var hp_e: float = e.current_hp
	_poner("filo_ardiente", ["filo_hondo", "agarra_mejor_a", "sangre_que_arde", "pira_final_a"])
	_ver(absf((hp_e - e.current_hp) - 150.0) < 0.5, "Volver a tirarlo: la Pira del anterior salta ya (%.1f)" % (hp_e - e.current_hp))
	hp_e = e.current_hp
	f.al_agotarse(quien)
	_ver(is_equal_approx(hp_e, e.current_hp), "Volver a tirarlo: el nuevo, sin golpes, no tiene final")
	# NOCHE CERRADA: una carga de Miedo a cada Cegado golpeado
	_limpiar()
	var inm: Array = _sin_inmunidad(e)
	_poner("filo_umbrio", ["filo_hondo", "agarra_mejor_a", "sin_avisar", "noche_cerrada_a"])
	f.tras_golpe(quien, e, {"dmg_imbue": 100.0})
	e.apply_status(StatusEffects.Id.CEGUERA)
	var antes: int = e.cargas_control(StatusEffects.Id.MIEDO)
	f.al_agotarse(quien)
	_ver(e.cargas_control(StatusEffects.Id.MIEDO) == antes + 1 or e.has_status(StatusEffects.Id.MIEDO),
		"Noche cerrada: una carga de Miedo (%d -> %d)" % [antes, e.cargas_control(StatusEffects.Id.MIEDO)])
	_devolver_inmunidad(e, inm)


# El enemigo de la prueba (un slime) no siente miedo: se le quita mientras se mira y se le devuelve.
func _sin_inmunidad(e: Combatant) -> Array:
	var guardado: Array = [e.inmune_estados.duplicate(), e.elemento]
	e.inmune_estados = []
	e.elemento = Elementos.Elemento.NINGUNO
	return guardado


func _devolver_inmunidad(e: Combatant, g: Array) -> void:
	e.inmune_estados = g[0]
	e.elemento = g[1]


func _quitar_campos() -> void:
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "campo_filo":
			t._charcos.erase(clave)


func _campos() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(35, 0))
	await _esperar(3)
	combat._player = quien
	_limpiar()
	# CLARIDAD: dentro no esquiva los golpes de los tuyos y pierde el sigilo
	_quitar_campos()
	e.apply_status(StatusEffects.Id.SIGILO)
	f.campo.poner(_montar(_ruta("filo_radiante"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_claridad"]), quien)
	_ver(bool(StatsMath.sin_esquiva_campo.call(quien, e)), "Campo de claridad: dentro, tu golpe no se esquiva")
	_ver(not e.has_status(StatusEffects.Id.SIGILO), "Campo de claridad: dentro pierde el sigilo")
	_colocar(e, desde + Vector2(300, 0))
	await _esperar(2)
	_ver(not bool(StatsMath.sin_esquiva_campo.call(quien, e)), "Campo de claridad: fuera, si esquiva")
	_colocar(e, desde + Vector2(35, 0))
	await _esperar(2)
	# SOMBRAS: cada golpe dentro, una carga de Miedo
	_quitar_campos()
	var inm: Array = _sin_inmunidad(e)
	f.campo.poner(_montar(_ruta("filo_umbrio"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_sombras"]), quien)
	var antes: int = e.cargas_control(StatusEffects.Id.MIEDO)
	e.take_damage(1.0)
	_ver(e.cargas_control(StatusEffects.Id.MIEDO) == antes + 1 or e.has_status(StatusEffects.Id.MIEDO),
		"Campo de sombras: un golpe dentro, una carga de Miedo (%d -> %d)" % [antes, e.cargas_control(StatusEffects.Id.MIEDO)])
	for k in 6:
		e.take_damage(1.0)
	_ver(e.has_status(StatusEffects.Id.MIEDO), "Campo de sombras: con las cargas, Miedo")
	_devolver_inmunidad(e, inm)
	_quitar_campos()
