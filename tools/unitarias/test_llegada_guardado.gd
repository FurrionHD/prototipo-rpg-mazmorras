extends "res://tools/unitarias/caso.gd"
# (10/12, playtest) EL SITIO DONDE GUARDASTE DENTRO DE LA MAZMORRA solo vale si hoy es suelo y no es de una ruina
# (llegada_sala.guardado_vale, lo miran tu juego y la sala): con las ruinas la cueva se desplazo y aparecias en la roca.

const _Llegada := preload("res://scripts/net/red/llegada_sala.gd")


class GenFalso:
	var suelo: Dictionary = {}
	var ruina_de: Dictionary = {}
	func es_suelo(c: Vector2i) -> bool:
		return suelo.has(c)


func test_solo_vale_el_suelo_fuera_de_ruinas() -> void:
	var g := GenFalso.new()
	var cel: float = float(DungeonGenerator.CELDA)
	g.suelo[Vector2i(3, 4)] = true
	g.suelo[Vector2i(9, 9)] = true
	g.ruina_de[Vector2i(9, 9)] = 0
	cierto(_Llegada.guardado_vale(g, (Vector2(3, 4) + Vector2(0.5, 0.5)) * cel), "en el suelo: vale")
	cierto(not _Llegada.guardado_vale(g, (Vector2(5, 4) + Vector2(0.5, 0.5)) * cel), "en la roca: no")
	cierto(not _Llegada.guardado_vale(g, (Vector2(9, 9) + Vector2(0.5, 0.5)) * cel), "dentro de una ruina: no")
	cierto(not _Llegada.guardado_vale(null, Vector2(10, 10)), "sin piso: no")
