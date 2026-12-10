extends "res://tools/unitarias/caso.gd"
# (10/12, playtest de las ruinas: "el veneno del slime me ha matado con 3k de vida en el piso 1") EL VENENO QUE SALE DE UNA
# PELEA VUELVE A LA SIGUIENTE CON LA MISMA FUERZA. Antes, al volver a ponerlo (instancias.aplicar_a) se escalaba otra vez por
# la tabla: la Hiel negra de 130/turno (nivel 4) entraba a 130 x 130 / 3 = 5.633 y te mataba en el primer tick.

const _Inst := preload("res://scripts/core/estados/instancias.gd")


func _yo(nivel: int) -> Combatant:
	return Combatant.new("Yo", nivel, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)


func _veneno(c: Combatant):
	for e in c.statuses:
		if e.id() == StatusEffects.Id.VENENO:
			return e
	return null


func test_el_veneno_vuelve_con_su_fuerza() -> void:
	# (10/12) el tipo ya no sale de tu nivel sino del piso (test_veneno_por_piso): se varia el piso.
	var piso_antes: int = Game.current_floor
	for nivel in [1, 4, 5]:
		Game.current_floor = 1 + (nivel - 1) * StatsMath.PISOS_NIVEL
		var a := _yo(1)
		a.apply_status(StatusEffects.Id.VENENO)
		var antes = _veneno(a)
		cierto(antes != null, "nivel %d: le entra el veneno" % nivel)
		if antes == null:
			continue
		var b := _yo(1)
		_Inst.aplicar_a(b, _Inst.estados_que_salen(a.statuses))
		var luego = _veneno(b)
		cierto(luego != null, "nivel %d: vuelve en la pelea siguiente" % nivel)
		if luego == null:
			continue
		cierto(is_equal_approx(float(luego.magnitude), float(antes.magnitude)),
			"nivel %d: con la misma fuerza (%.1f -> %.1f)" % [nivel, float(antes.magnitude), float(luego.magnitude)])
		igual(String(luego.d.get("nombre", "")), String(antes.d.get("nombre", "")), "nivel %d: y el mismo nombre" % nivel)
	Game.current_floor = piso_antes
