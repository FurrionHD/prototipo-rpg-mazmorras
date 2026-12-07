# PRUEBA (05/12): EL ARBOL DE LA DESCARGA en una pelea de verdad (sala propia, cinco slimes en fila a un salto de cadena).
# Mira lo que hace cada nodo que cambia la pelea (nodos_magia.gd): la cadena de siempre, Ensañarse, Vuelta al primero,
# Mas saltos, Sobretension, Espasmo, Paraiso del mazon, Descarga a tierra, Descarga doble; y la ficha de cada nodo
# (texto_nodo_magia.gd) y su coste de mana (x2,5 por nivel). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_descarga.tscn
extends "res://tools/arbol_magia_comun.gd"

const DESCARGA := "res://resources/spells/descarga.tres"


# Sin el SALPICON de la ficha (el 50 % al de al lado): aqui se mira solo la cadena.
func _montar_d(ids: Array) -> SpellData:
	var sp: SpellData = _montar(DESCARGA, ids)
	sp.dano_salpicon = 0.0
	return sp


func _correr() -> void:
	_fichas(DESCARGA, 25)
	var nv2: SpellData = _montar(DESCARGA, ["ensanarse"])
	_ver(nv2.coste_mana == 15, "el mana sube x2,5 por nivel: 6 -> %d en el nivel 2" % nv2.coste_mana)
	if not await _abrir("prueba_arbol_descarga", 5):
		_fin()
		return
	_colocar(quien, centro + Vector2(-120, 0))
	# Entre cuerpos, 52 px: fuera del salpicon (SALPICON_MIN 45) y dentro del salto de la cadena (60).
	# El hueco que mide la cadena va de los pies del uno al cuerpo del otro: se mide con dos puestos y se corrige.
	_colocar(enes[0], centro)
	_colocar(enes[1], centro + Vector2(100.0, 0))
	await _esperar(3)
	var resta: float = 100.0 - t.hueco_entre(enes[0], enes[1])
	var paso: float = 53.0 + resta
	for k in 5:
		_colocar(enes[k], centro + Vector2(paso * k, 0))
	await _esperar(3)
	print("  (hueco entre vecinos: %.1f)" % t.hueco_entre(enes[0], enes[1]))
	var a: Combatant = enes[0]
	var punto: Vector2 = t.bulto_de(a).get_center()

	_limpiar()
	var g: Array = await _soltar(_montar_d([]), punto, enes)
	_ver(g[0] == 1 and g[1] == 1 and g[2] == 1 and g[3] == 1 and g[4] == 0, "la de siempre: el primero y 3 saltos a los de al lado %s" % str(g))

	g = await _soltar(_montar_d(["ensanarse"]), punto, enes)
	_ver(g[0] == 4 and g[1] == 0, "Ensañarse: los 3 rebotes vuelven al primero %s" % str(g))

	g = await _soltar(_montar_d(["ensanarse", "sobretension", "vuelta_al_primero"]), punto, enes)
	_ver(g[0] == 5 and g[1] == 0, "Vuelta al primero: uno mas al primero %s" % str(g))

	g = await _soltar(_montar_d(["cadena_viva", "mas_saltos"]), punto, enes)
	_ver(g == [1, 1, 1, 1, 1], "Mas saltos: llega a los cinco y el que sobra no repite %s" % str(g))

	# SOBRETENSION: +30 % al electrizado
	var sobre: SpellData = _montar_d(["ensanarse", "sobretension"])
	_limpiar()
	var m0: float = combat.magia.nodos_magia.mult_golpe(sobre, a)
	a.apply_status(StatusEffects.Id.RAYO)
	var m1: float = combat.magia.nodos_magia.mult_golpe(sobre, a)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.3), "Sobretension: x%.2f sin electrizar, x%.2f electrizado" % [m0, m1])

	# ESPASMO: con Ensañarse, cada golpe al electrizado le mete una carga de Aturdido
	_limpiar()
	a.apply_status(StatusEffects.Id.RAYO)
	await _soltar(_montar_d(["ensanarse", "sobretension", "espasmo"]), punto, enes)
	_ver(a.has_status(StatusEffects.Id.ATURDIDO) or a.cargas_control(StatusEffects.Id.ATURDIDO) >= 2,
		"Espasmo: el electrizado acaba Aturdido o con cargas (%s)" % a.texto_barra(StatusEffects.Id.ATURDIDO))

	# PARAISO DEL MAZON: el Electrizado le baja mas la resistencia al control
	_limpiar()
	a.apply_status(StatusEffects.Id.RAYO)
	var r0: float = a._resist_control_extra()
	await _soltar(_montar_d(["ensanarse", "sobretension", "espasmo", "paraiso_del_mazon"]), punto, enes)
	var r1: float = a._resist_control_extra()
	_ver(r1 < r0 - 0.1, "Paraiso del mazon: resistencia al control %.2f -> %.2f" % [r0, r1])

	# DESCARGA A TIERRA (con probabilidad entera, para no depender de la suerte): el de al lado, a 40 px
	_limpiar()
	_colocar(enes[1], centro + Vector2(resta + 30.0, 0))
	await _esperar(3)
	var tierra: SpellData = _montar_d(["cadena_viva", "mas_saltos", "cadena_creciente", "descarga_a_tierra"]).duplicate()
	tierra.a_tierra_prob = 1.0
	tierra.rebote_estados = false
	tierra.prob_estado = 0.0
	tierra.rebotes = 0
	tierra.rebotes_nuevos = 0
	await _soltar(tierra, punto, enes)
	_ver(enes[1].has_status(StatusEffects.Id.RAYO), "Descarga a tierra: el de al lado del ultimo queda electrizado")

	# DESCARGA DOBLE (con probabilidad entera): la vida que le quita, el doble que sin ella
	_colocar(enes[1], centro + Vector2(paso, 0))
	await _esperar(3)
	_limpiar()
	var una: SpellData = _montar_d(["ensanarse", "sobretension", "vuelta_al_primero", "descarga_doble"]).duplicate()
	una.doble_prob = 0.0
	var doble: SpellData = una.duplicate()
	doble.doble_prob = 1.0
	# (06/12) Por los GOLPES, no por la vida: el daño varia (criticos, esquivas) y a veces se quedaba por debajo de x1,6
	# sin que nada estuviera mal. Lo que hace el nodo es salir dos veces: el doble de golpes.
	var g1: Array = await _soltar(una, punto, enes)
	_limpiar()
	var g2: Array = await _soltar(doble, punto, enes)
	_ver(int(g1[0]) > 0 and int(g2[0]) == 2 * int(g1[0]), "Descarga doble: sale dos veces (%d golpes al primero; sin ella %d)" % [int(g2[0]), int(g1[0])])

	_fin()
