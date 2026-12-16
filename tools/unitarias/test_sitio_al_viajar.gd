extends "res://tools/unitarias/caso.gd"
# (16/12) AL CAMBIAR DE PISO, la posicion del de antes se olvida, y en la sala el cuerpo no nace hasta tener una buena
# (net._cambiar_lugar, avatares_red.espera_sitio). Con sala de verdad: prueba_escalera_pueblo.

func test_la_posicion_de_antes_no_vale() -> void:
	var era: bool = Net.soy_sala
	Net._peers[77] = {"lugar": "piso:2", "pos": Vector2(2100, 1500), "nombre": "x"}
	Net.soy_sala = true
	cierto(not Net.avatares_red.espera_sitio(77), "en su piso y con posicion: no espera")
	Net._cambiar_lugar(77, "piso:2")
	igual(Net._peers[77]["pos"], Vector2(2100, 1500), "el mismo sitio no la olvida")
	Net._cambiar_lugar(77, "piso:1")
	igual(Net._peers[77]["pos"], Vector2.INF, "en otro piso, si")
	cierto(Net.avatares_red.espera_sitio(77), "y su cuerpo espera")
	Net.soy_sala = era
	Net._peers.erase(77)
