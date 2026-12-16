extends "res://tools/unitarias/caso.gd"
# EL SUELO DE LOS ESTADOS (26/11, el jefe): los estados de stat se ACUMULAN MULTIPLICANDO y un stat nunca baja del
# StatusEffects.SUELO_STAT (x0,20) de lo que era, ni por un estado solo (sus cargas se suman) ni por el total.


func _uno() -> Combatant:
	return Combatant.new("c", 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)


func test_se_multiplican() -> void:
	var c := _uno()
	c.apply_status(StatusEffects.Id.DEBIL, 3, -1.0, 1, false, -1, 0.80)
	c.apply_status(StatusEffects.Id.FORTALEZA, 3)
	cerca(c.status_atk_mult(), 0.80 * 1.25, 0.0001, "Debil x0,80 y Fortaleza x1,25 se multiplican")


func test_un_estado_no_baja_del_suelo() -> void:
	var c := _uno()
	c.apply_status(StatusEffects.Id.DEBIL, 3, -1.0, 1, false, -1, 0.05)
	cerca(c.status_atk_mult(), StatusEffects.SUELO_STAT, 0.0001, "un Debil del -95 % se queda en el suelo")


func test_el_total_no_baja_del_suelo() -> void:
	var c := _uno()
	c.apply_status(StatusEffects.Id.VULNERABLE, 3, -1.0, 1, false, -1, 0.30)
	c.apply_status(StatusEffects.Id.CORROSION, 3)
	cierto(c.status_def_mult() >= StatusEffects.SUELO_STAT - 0.0001, "la defensa nunca baja del suelo (%.3f)" % c.status_def_mult())
	c.apply_status(StatusEffects.Id.LENTO, 3, -1.0, 1, false, -1, 0.10)
	cerca(c.status_spd_mult(), StatusEffects.SUELO_STAT, 0.0001, "un Lento del -90 % deja la velocidad en el suelo")


# (16/12) LA CORROSION baja la Defensa FISICA entera, tambien a un enemigo (sin armadura no le hacia nada), y no la magica.
func test_corrosion_a_un_enemigo() -> void:
	var ed: EnemyData = load("res://scenes/actors/enemy/rata.tres")
	var c: Combatant = ed.crear_combatant(0.5, false, false, &"", 6)
	var fis: float = c.def_value()
	var mag: float = c.mdef_value()
	c.apply_status(StatusEffects.Id.CORROSION, 3)
	cerca(c.def_value() / fis, 0.75, 0.001, "Corrosion: la Defensa fisica, x0,75")
	cerca(c.mdef_value(), mag, 0.001, "la magica no se toca")
	c.apply_status(StatusEffects.Id.VULNERABLE, 3)
	cerca(c.def_value() / fis, 0.75 * 0.80, 0.001, "y se junta con Vulnerable multiplicando")
