extends "res://tools/unitarias/caso.gd"
# El mapa de la expedicion se guarda como DIFERENCIA de la libreta (scripts/core/game/mapa_dif.gd):
# la vuelta tiene que dar exactamente el mismo mapa, y lo que ya esta en la libreta no se guarda.

const _MapaDif := preload("res://scripts/core/game/mapa_dif.gd")


func _piso(suelo: Array, vivos: Array) -> Dictionary:
	return {"ancho": 40, "alto": 30, "suelo": suelo, "vivos": vivos, "escaleras": [{"cell": Vector2i(1, 1), "sube": true}],
		"agotados": {Vector2i(2, 2): {"t": 5.0}}}


func _como_conjunto(a: Array) -> Dictionary:
	var s := {}
	for x in a:
		s[x] = true
	return s


func _igual_piso(t: Dictionary, esperado: Dictionary, que: String) -> void:
	igual(t.keys().size(), esperado.keys().size(), que + ": mismas claves")
	for k in esperado:
		if k == "suelo":
			cierto(_como_conjunto(t.get(k, [])) == _como_conjunto(esperado[k]), que + ": mismo suelo")
		else:
			cierto(t.get(k) == esperado[k], que + ": misma " + str(k))


func test_vuelta_exacta() -> void:
	var libreta := {3: _piso([Vector2i(0, 0), Vector2i(0, 1), Vector2i(9, 9)], [{"cell": Vector2i(5, 5)}])}
	# El trabajo: dos celdas nuevas, falta una de la libreta (la trajo un compañero), los vivos cambian.
	var trabajo := {3: _piso([Vector2i(0, 0), Vector2i(0, 1), Vector2i(4, 4), Vector2i(4, 5)], []),
		7: _piso([Vector2i(1, 1)], [])}
	var dif: Dictionary = _MapaDif.a_dif(trabajo, libreta)
	cierto(dif[3].get(_MapaDif.MARCA, false), "el piso que ya esta en la libreta va en diferencias")
	igual((dif[3]["suelo+"] as Array).size(), 2, "solo las celdas nuevas")
	igual((dif[3]["suelo-"] as Array).size(), 1, "y la que falta")
	cierto(not dif[3].has("ancho") and not dif[3].has("escaleras"), "lo igual no se guarda")
	cierto(not dif[7].has(_MapaDif.MARCA), "un piso nuevo va entero")
	var vuelta: Dictionary = _MapaDif.de_dif(dif, libreta)
	_igual_piso(vuelta[3], trabajo[3], "piso 3")
	_igual_piso(vuelta[7], trabajo[7], "piso 7")


func test_partida_vieja_entera() -> void:
	var viejo := {2: _piso([Vector2i(3, 3)], [])}
	var vuelta: Dictionary = _MapaDif.de_dif(viejo, {2: _piso([Vector2i(8, 8)], [])})
	_igual_piso(vuelta[2], viejo[2], "un piso sin marca se lee tal cual")


func test_vacio() -> void:
	igual(_MapaDif.a_dif({}, {1: _piso([], [])}).size(), 0, "sin expedicion no se guarda nada")
