extends "res://tools/unitarias/caso.gd"
# SIN RETRASO PARA LOS BUFFS (26/11, el jefe): las habilidades de buff, las imbuiciones, las posturas y las magias de buff o
# imbuicion salen DIRECTAS, sin la media barra de espera (CombatPantalla.retrasa / retrasa_hechizo). Las que pegan, no.


func _ab(n: String) -> AbilityData:
	return load("res://resources/abilities/%s.tres" % n)


func _sp(n: String) -> SpellData:
	return load("res://resources/spells/%s.tres" % n)


func test_habilidades() -> void:
	cierto(_ab("voz_de_mando").sale_directa(), "Voz de mando (buff al grupo) sale directa")
	cierto(_ab("voto_de_guardia").sale_directa(), "Voto de guardia (buff a los tuyos) sale directa")
	cierto(_ab("en_guardia").sale_directa(), "En guardia (postura) sale directa")
	cierto(_ab("filo_emponzonado").sale_directa(), "Filo emponzoñado (imbuicion) sale directa")
	cierto(not _ab("tajo_pesado").sale_directa(), "Tajo pesado (pega) espera")
	cierto(not _ab("provocacion").sale_directa(), "Provocacion (no da buffs) espera")
	cierto(not _ab("senalar_el_hueco").sale_directa(), "Señalar el hueco (marca a un enemigo) espera")


func test_magias() -> void:
	cierto(_sp("filo_ardiente").sale_directa(), "un Filo (imbuicion) sale directo")
	cierto(_sp("fortaleza").sale_directa(), "Fortaleza (buff) sale directa")
