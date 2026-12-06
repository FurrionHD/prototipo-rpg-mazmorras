# PRUEBA (05/12): EL ARBOL DEL ROCIO en una pelea de verdad (sala propia). La ola sale de ti en LINEA hacia la derecha:
# Ola larga y Ola ancha pillan a quien antes no; Empapa mas y la Barrida (con su frase de mas) y su probabilidad; Chaparron
# pega dos veces; la Barrida helada pega otra vez y CONGELA al mojado; Escarcha da Frio al que no se moja; Marea que junta
# los arrastra al centro; Rocio doble sale dos veces. Y la ficha de cada nodo. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_rocio.tscn
extends "res://tools/arbol_magia_comun.gd"

const ROCIO := "res://resources/spells/rocio.tres"


func _dentro(sp: SpellData, punto: Vector2, c: Combatant) -> bool:
	return t.hechizos_mapa.dentro_del_hechizo(sp, quien, punto).has(c)


func _correr() -> void:
	_fichas(ROCIO, 24)
	var barrida: SpellData = _montar(ROCIO, ["barrida_helada"])
	_ver(barrida.coste_mana == 20 and barrida.longitud() == 2,
		"Barrida helada: coste base 8 (x2,5 en el nivel 2 = %d) y 2 frases (%d)" % [barrida.coste_mana, barrida.longitud()])
	if not await _abrir("prueba_arbol_rocio", 5):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var base: SpellData = _montar(ROCIO, [])
	var desde: Vector2 = centro + Vector2(-120, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(220, 0)
	var w: float = t.bulto_de(enes[0]).size.x
	_colocar(enes[0], desde + Vector2(60, 0))
	_colocar(enes[1], desde + Vector2(105, 0))
	_colocar(enes[2], desde + Vector2(145, 0))
	_colocar(enes[3], desde + Vector2(178.0 + w * 0.5, 0))   # el borde de su cuerpo, a 178: fuera de 160, dentro de 200
	_colocar(enes[4], desde + Vector2(80, 300))
	await _esperar(3)
	var e0: Combatant = enes[0]

	# --- LA FORMA ---
	_ver(_dentro(base, punto, enes[0]) and _dentro(base, punto, enes[2]) and not _dentro(base, punto, enes[3]),
		"la de siempre: pilla a los de la linea y no al de 178")
	_ver(_dentro(_montar(ROCIO, ["ola_ancha", "ola_larga"]), punto, enes[3]), "Ola larga: llega al de 178")
	var ancha: SpellData = _montar(ROCIO, ["ola_ancha"])
	var lado_ok := false
	for dy in range(16, 80, 2):
		_colocar(enes[4], desde + Vector2(80, dy))
		await _esperar(1)
		if not _dentro(base, punto, enes[4]) and _dentro(ancha, punto, enes[4]):
			lado_ok = true
			print("  (al lado, a %d px de la linea)" % dy)
			break
	_ver(lado_ok, "Ola ancha: pilla a uno de al lado que antes se libraba")
	_colocar(enes[4], desde + Vector2(80, 300))
	await _esperar(2)

	# --- LA PROBABILIDAD DEL MOJADO ---
	var empapa: SpellData = _montar(ROCIO, ["ola_ancha", "empapa_mas"])
	_ver(is_equal_approx(nodos.efecto_prob(empapa, empapa.efectos[0]), 0.45), "Empapa mas: Mojado al 45 %")
	_ver(is_equal_approx(nodos.efecto_prob(barrida, barrida.efectos[0]), 0.30), "la frase de la Barrida no sube el Mojado (30 %)")
	var chap: SpellData = _montar(ROCIO, ["barrida_helada", "chaparron"])
	_ver(is_equal_approx(nodos.efecto_prob(chap, chap.efectos[0]), 0.30), "Chaparron: 30 % en cada uno de sus dos golpes")

	# --- LOS GOLPES ---
	_limpiar()
	var g: Array = await _soltar(base, punto, [e0])
	_ver(g[0] == 1, "la de siempre: un golpe %s" % str(g))
	g = await _soltar(_montar(ROCIO, ["barrida_helada", "chaparron"]), punto, [e0])
	_ver(g[0] == 3, "Chaparron con la Barrida: dos de agua y el viento %s" % str(g))

	# BARRIDA HELADA: al mojado lo congela (sus 3 cargas de una)
	_limpiar()
	e0.apply_status(StatusEffects.Id.MOJADO)
	g = await _soltar(barrida, punto, [e0])
	_ver(g[0] == 2 and e0.has_status(StatusEffects.Id.CONGELADO), "Barrida helada: la ola, el viento y el mojado se congela %s" % str(g))
	# al que no estaba mojado, sin congelarlo (la ola le puede mojar: entonces el viento le mete solo su carga)
	_limpiar()
	var sin_mojar: SpellData = barrida.duplicate()
	sin_mojar.prob_estado = 0.0
	await _soltar(sin_mojar, punto, [e0])
	_ver(not e0.has_status(StatusEffects.Id.CONGELADO), "Barrida helada: al seco no lo congela")

	# ESCARCHA (probabilidad entera): Frio al que no queda mojado
	_limpiar()
	var esc: SpellData = _montar(ROCIO, ["barrida_helada", "escarcha"])
	esc.escarcha_prob = 1.0
	esc.prob_estado = 0.0
	esc.barrida = 0.0
	var techo0: float = StatusEffects.techo
	StatusEffects.techo = 1.0   # (06/12) sin el techo del 95 %: una de cada 20 no entraba y fallaba la prueba
	await _soltar(esc, punto, [e0])
	StatusEffects.techo = techo0
	_ver(e0.has_status(StatusEffects.Id.CONGELACION), "Escarcha: el que no se moja se lleva el Frio")

	# MAREA QUE JUNTA: el del fondo acaba cerca del centro de la ola
	_limpiar()
	var marea: SpellData = _montar(ROCIO, ["ola_ancha", "ola_larga", "marea_que_junta"])
	var f = t.hechizos_mapa.forma_hechizo(marea, quien, punto)
	var mitad: Vector2 = f.origen + f.dir * (f.largo * 0.5)
	var lejos: Combatant = enes[3]
	_colocar(enes[1], desde + Vector2(105, 300))   # que no le tapen el paso
	_colocar(enes[2], desde + Vector2(145, 300))
	await _esperar(2)
	var d0: float = t.pies_de(lejos).distance_to(mitad)
	await _soltar(marea, punto, [lejos])
	await _esperar_a(func() -> bool: return t.pies_de(lejos).distance_to(mitad) <= 55.0, 5.0)
	var d1: float = t.pies_de(lejos).distance_to(mitad)
	_ver(d1 <= 55.0, "Marea que junta: el del fondo se acerca al centro (%.0f -> %.0f px)" % [d0, d1])

	# ROCIO DOBLE (probabilidad entera): la vida que le quita, el doble que sin ella
	_limpiar()
	var una: SpellData = _montar(ROCIO, ["ola_ancha", "empapa_mas", "gota_gorda_a", "rocio_doble_a"])
	una.doble_prob = 0.0
	var doble: SpellData = una.duplicate()
	doble.doble_prob = 1.0
	# (06/12) Por los GOLPES, no por la vida: el daño varia (criticos, esquivas) y a veces 5 dobles se quedaban por debajo
	# de x1,6 de 5 sencillas sin que nada estuviera mal. Lo que hace el nodo es salir dos veces: el doble de golpes.
	_limpiar()
	var g1: Array = await _soltar(una, punto, [e0])
	_limpiar()
	var g2: Array = await _soltar(doble, punto, [e0])
	_ver(int(g1[0]) > 0 and int(g2[0]) == 2 * int(g1[0]), "Rocio doble: sale dos veces (%d golpes; sin ella %d)" % [int(g2[0]), int(g1[0])])
	_fin()
