extends "res://tools/unitarias/caso.gd"
# (10/12, el jefe: "el de los enemigos es en base al nivel del enemigo, no del personaje") EL VENENO QUE TE METEN VA POR
# EL PISO, NO POR TU NIVEL. Con Nv.4 en el piso 1 te entraba la Hiel negra (130/turno, la de los pisos 37-48); ahora el
# Veneno de 3. Fuera de una pelea viva, el piso en el que estas (Game.current_floor).


func _yo(nivel: int) -> Combatant:
	return Combatant.new("Yo", nivel, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)


func _veneno(c: Combatant):
	for e in c.statuses:
		if e.id() == StatusEffects.Id.VENENO:
			return e
	return null


func test_el_veneno_va_por_el_piso() -> void:
	var piso_antes: int = Game.current_floor
	# [piso, nivel del personaje, nombre, fuerza por turno]
	for caso in [[1, 4, "Veneno", 3.0], [1, 1, "Veneno", 3.0], [13, 1, "Ponzoña", 10.0], [40, 1, "Hiel negra", 130.0]]:
		Game.current_floor = int(caso[0])
		var c := _yo(int(caso[1]))
		c.apply_status(StatusEffects.Id.VENENO)
		var v = _veneno(c)
		cierto(v != null, "piso %d: le entra el veneno" % caso[0])
		if v == null:
			continue
		igual(String(v.d.get("nombre", "")), String(caso[2]), "piso %d, Nv.%d: el tipo" % [caso[0], caso[1]])
		cierto(is_equal_approx(float(v.magnitude), float(caso[3])),
			"piso %d, Nv.%d: %.1f por turno (sale %.1f)" % [caso[0], caso[1], float(caso[3]), float(v.magnitude)])
	Game.current_floor = piso_antes
