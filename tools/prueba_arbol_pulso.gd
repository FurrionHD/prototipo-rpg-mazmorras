# PRUEBA (06/12): EL ARBOL DEL PULSO MENOR en una pelea de verdad (sala propia, cuatro slimes en fila delante de ti).
# Mira lo que hace cada nodo que cambia la pelea (nodos_pulso.gd y lo de siempre): el de siempre (solo al primero),
# Alcance largo, Atraviesa, Rebote (a otro, nunca al mismo), Martilleo (sube, tope, se pierde), Empujon contra la pared,
# Disipar (mejoras si, Mojado y pasivas no), Aturde (cargas en su barra), Pulso doble; y la ficha y el mana de cada nodo.
# El SELLO ARCANO aun no hace nada (va despues de su lamina). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_pulso.tscn
extends "res://tools/arbol_magia_comun.gd"

const PULSO := "res://resources/spells/pulso_menor.tres"


func _correr() -> void:
	_fichas(PULSO, 27)
	var nv2: SpellData = _montar(PULSO, ["alcance_largo"])
	_ver(nv2.coste_mana == 10, "el mana sube x2,5 por nivel: 4 -> %d en el nivel 2" % nv2.coste_mana)
	_ver(is_equal_approx(nv2.forma_radio, 220.0), "Alcance largo: 150 -> %.0f" % nv2.forma_radio)
	_ver(is_equal_approx(_montar(PULSO, ["alcance_largo", "iman_fuerte"]).forma_iman, 50.0), "Iman fuerte: 28 -> 50")
	if not await _abrir("prueba_arbol_pulso", 4):
		_fin()
		return
	# Tu a la izquierda; los cuatro en fila hacia la derecha, a 50 px: el 1.º a 100, el 4.º a 250 (fuera de 220).
	var yo: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, yo)
	for k in 4:
		_colocar(enes[k], centro + Vector2(50.0 * k, 0))
	await _esperar(3)
	var a: Combatant = enes[0]
	var punto: Vector2 = t.bulto_de(a).get_center()
	var pn = combat.magia.nodos_magia.pulso

	_limpiar()
	var g: Array = await _soltar(_montar(PULSO, []), punto, enes)
	_ver(g == [1, 0, 0, 0], "el de siempre: solo al primero que se cruza %s" % str(g))
	g = await _soltar(_montar(PULSO, ["alcance_largo", "atraviesa"]), punto, enes)
	_ver(g == [1, 1, 1, 0], "Atraviesa: el 1.º, el 2.º y el 3.º; el 4.º no %s" % str(g))
	var res: Array = pn.atraviesa(_montar(PULSO, ["alcance_largo", "atraviesa"]), [{"c": a, "escala": 1.0}], punto)
	_ver(res.size() == 3 and is_equal_approx(float(res[1]["escala"]), 0.6) and is_equal_approx(float(res[2]["escala"]), 0.35),
		"Atraviesa: al 2.º el 60 %%, al 3.º el 35 %% (%s)" % str(res.map(func(r): return snappedf(float(r["escala"]), 0.01))))
	g = await _soltar(_montar(PULSO, ["alcance_largo", "iman_fuerte", "rebote_i"]), punto, enes)
	_ver(g == [1, 1, 0, 0], "Rebote: del primero salta al de al lado (60 %%) %s" % str(g))
	# Solo: no vuelve al mismo.
	for k in range(1, 4):
		_colocar(enes[k], centro + Vector2(0, 260 + 40 * k))
	await _esperar(3)
	g = await _soltar(_montar(PULSO, ["alcance_largo", "iman_fuerte", "rebote_i"]), punto, enes)
	_ver(g[0] == 1 and g[1] + g[2] + g[3] == 0, "Rebote sin nadie cerca: no salta, y al mismo no vuelve %s" % str(g))

	# MARTILLEO: +10 % por Pulso seguido al mismo, tope +30 %; se pierde al cambiar o al pasar un turno sin darle.
	combat._player = quien
	var mar: SpellData = _montar(PULSO, ["martilleo"])
	if quien.has_meta(pn.META_MARTILLO):
		quien.remove_meta(pn.META_MARTILLO)
	var ms: Array = []
	for i in 5:
		pn.empezar(mar, [{"c": a, "escala": 1.0}])
		ms.append(snappedf(pn.mult(mar, a), 0.01))
	_ver(ms == [1.0, 1.1, 1.2, 1.3, 1.3], "Martilleo: sube y se queda en el tope %s" % str(ms))
	_ver(is_equal_approx(pn.mult(mar, enes[1]), 1.0), "Martilleo: solo al que le toca")
	pn.empezar(mar, [{"c": enes[1], "escala": 1.0}])
	_ver(is_equal_approx(pn.mult(mar, enes[1]), 1.0), "Martilleo: al cambiar de enemigo vuelve a empezar")
	pn.empezar(mar, [{"c": enes[1], "escala": 1.0}])
	pn.empieza_turno(quien)   # (le dio en este turno: sigue)
	pn.empezar(mar, [{"c": enes[1], "escala": 1.0}])
	_ver(is_equal_approx(pn.mult(mar, enes[1]), 1.2), "Martilleo: de un turno al siguiente, si le sigues dando, sigue")
	pn.empieza_turno(quien)
	pn.empieza_turno(quien)   # un turno entero sin darle
	pn.empezar(mar, [{"c": enes[1], "escala": 1.0}])
	_ver(is_equal_approx(pn.mult(mar, enes[1]), 1.0), "Martilleo: un turno sin darle y se pierde")
	pn.empezar(_montar(PULSO, []), [])

	# EMPUJON: contra la pared (el borde de la arena), +30 %; en medio, nada.
	var emp: SpellData = _montar(PULSO, ["martilleo", "empujon"])
	_ver(is_equal_approx(emp.forma_tiron, -60.0), "Empujon: lo aparta 60 px")
	var borde: Rect2 = t._arena().rect
	_colocar(quien, Vector2(borde.end.x - 140.0, centro.y))
	_colocar(a, Vector2(borde.end.x - 40.0, centro.y))
	await _esperar(3)
	var en_pared: bool = pn.contra_la_pared(emp, a)
	var m_pared: float = pn.mult(emp, a)
	_colocar(quien, yo)
	_colocar(a, centro)
	await _esperar(3)
	_ver(en_pared and is_equal_approx(m_pared, 1.3), "Empujon: pegado a la pared pega x%.2f" % m_pared)
	_ver(not pn.contra_la_pared(emp, a), "Empujon: en medio de la arena, nada de mas")

	# DISIPAR: le quita una mejora; el Mojado y las pasivas no.
	var dis: SpellData = _montar(PULSO, ["martilleo", "disipar"])
	dis.disipa_prob = 1.0
	_limpiar()
	a.apply_status(StatusEffects.Id.FORTALEZA)
	a.apply_status(StatusEffects.Id.MOJADO)
	pn.tras_golpe(dis, a)
	_ver(not a.has_status(StatusEffects.Id.FORTALEZA) and a.has_status(StatusEffects.Id.MOJADO),
		"Disipar: se lleva la Fortaleza y deja el Mojado")
	_ver(not StatusEffects.se_puede_disipar(StatusEffects.Id.OJOS_INSOMNES), "Disipar: las pasivas no se pueden quitar")

	# ATURDE: cargas en la barra (no aturde directo), por el golpe de verdad.
	var atu: SpellData = _montar(PULSO, ["martilleo", "empujon", "aturde_e"])
	atu.aturde_prob = 1.0
	atu.forma_tiron = 0.0
	_limpiar()
	var techo0: float = StatusEffects.techo
	StatusEffects.techo = 1.0   # sin el techo del 95 %: una de cada 20 no prendia y fallaba la prueba
	await _soltar(atu, punto, enes)
	StatusEffects.techo = techo0
	_ver(a.cargas_control(StatusEffects.Id.ATURDIDO) > 0 or a.has_status(StatusEffects.Id.ATURDIDO),
		"Aturde: el golpe le mete cargas de Aturdido (%s)" % a.texto_barra(StatusEffects.Id.ATURDIDO))

	# PULSO DOBLE: sale otra vez, gratis, al mismo.
	var dob: SpellData = _montar(PULSO, ["alcance_largo", "atraviesa", "rebote_a", "pulso_doble"])
	_ver(is_equal_approx(dob.doble_prob, 0.2), "Pulso doble: un 20 %")
	dob.doble_prob = 1.0
	dob.rebotes = 0
	_limpiar()
	g = await _soltar(dob, punto, enes)
	_ver(g[0] == 2, "Pulso doble: le llegan dos %s" % str(g))
	_fin()
