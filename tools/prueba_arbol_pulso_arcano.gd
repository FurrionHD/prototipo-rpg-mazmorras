# PRUEBA (10/12): EL ARBOL DEL PULSO ARCANO en una pelea de verdad (sala propia; memoria arboles-magia-pulso-arcano).
# La ficha (Helice cerrada = un golpe del 230 %, Tercer orbe = 3 al 75 %, Sello mayor), los impactos de verdad, el Eco,
# Contra lo grande, la Grieta (sube el daño de cualquier hechizo y se cierra en sus turnos), el Silencio y la Helice
# abierta (dos enemigos en carriles distintos: uno a cada uno). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_pulso_arcano.tscn
extends "res://tools/arbol_magia_comun.gd"

const ARCANO := "res://resources/spells/pulso_arcano.tres"


func _correr() -> void:
	_fichas(ARCANO, 24)
	var base: SpellData = _montar(ARCANO, [])
	var cerrada: SpellData = _montar(ARCANO, ["helice_cerrada"])
	var tercer: SpellData = _montar(ARCANO, ["helice_abierta", "tercer_orbe"])
	_ver(cerrada.golpes() == 1 and cerrada.orbes == 1, "Helice cerrada: un solo golpe (%d)" % cerrada.golpes())
	_ver(tercer.golpes() == 3 and tercer.orbes == 3, "Tercer orbe: tres impactos (%d)" % tercer.golpes())
	# El daño de cada impacto frente a uno de los de siempre (lo que pone el nivel, igual en los dos de cada pareja).
	var abierta: SpellData = _montar(ARCANO, ["helice_abierta"])
	var r_c: float = (cerrada.dano_base / 1.0) / (abierta.dano_base / 2.0)
	var r_t: float = (tercer.dano_base / 3.0) / (_montar(ARCANO, ["helice_abierta", "eco"]).dano_base / 2.0)
	_ver(absf(r_c - 2.3) < 0.01, "Helice cerrada: el golpe vale un %d %% de un orbe" % roundi(r_c * 100.0))
	_ver(r_t < 1.0, "Tercer orbe: cada impacto, menos que uno de los de siempre (%d %% contando lo que sube el nivel)" % roundi(r_t * 100.0))
	var mayor: SpellData = _montar(ARCANO, ["helice_cerrada", "grieta_arcana_a", "silencio_a", "sello_mayor_a"])
	_ver(mayor.sello_marcas == 8 and is_equal_approx(mayor.sello_mult, 2.5) and is_equal_approx(mayor.sello_radio, 80.0),
		"Sello mayor: 8 runas, 250 %, a 80")
	_ver(is_equal_approx(_montar(ARCANO, ["helice_cerrada", "grieta_arcana_a", "alcance_largo_a"]).forma_radio, 230.0), "Alcance largo: 230")

	if not await _abrir("prueba_arbol_pulso_arcano", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(150, 0)
	var e: Combatant = enes[0]
	_colocar(e, desde + Vector2(90, 0))
	for k in range(1, 4):
		_colocar(enes[k], desde + Vector2(40 + 30 * k, 420))
	await _esperar(3)

	# --- LOS IMPACTOS DE VERDAD ---
	var g_base: Array = await _soltar(base, punto, [e])
	var g_cer: Array = await _soltar(cerrada, punto, [e])
	var g_ter: Array = await _soltar(tercer, punto, [e])
	_ver(int(g_base[0]) == 2 and int(g_cer[0]) == 1 and int(g_ter[0]) == 3,
		"Impactos: de siempre %d, cerrada %d, tercer orbe %d" % [int(g_base[0]), int(g_cer[0]), int(g_ter[0])])

	# --- ECO y CONTRA LO GRANDE ---
	_limpiar()
	var eco: SpellData = _montar(ARCANO, ["helice_abierta", "eco"])
	nodos.empezar(eco, [])
	var m0: float = nodos.mult_golpe(eco, e)
	nodos.tras_golpe(eco, e, 1.0)
	var m1: float = nodos.mult_golpe(eco, e)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.3), "Eco: x%.2f el primero, x%.2f el siguiente" % [m0, m1])
	nodos.empezar(eco, [])
	_ver(is_equal_approx(nodos.mult_golpe(eco, e), 1.0), "Eco: cada lanzamiento empieza de cero")
	var grande: SpellData = _montar(ARCANO, ["helice_cerrada", "contra_lo_grande"])
	nodos.empezar(grande, [])
	var g0: float = nodos.mult_golpe(grande, e)
	e.mutante = true
	var g1: float = nodos.mult_golpe(grande, e)
	e.mutante = false
	_ver(is_equal_approx(g0, 1.0) and is_equal_approx(g1, 1.3), "Contra lo grande: x%.2f normal, x%.2f mutante" % [g0, g1])

	# --- GRIETA: cualquier hechizo le entra mas, y se cierra en sus turnos ---
	var grieta: SpellData = _montar(ARCANO, ["helice_cerrada", "grieta_arcana_a"])
	nodos.empezar(base, [])
	var sin_g: float = nodos.mult_golpe(base, e)
	nodos.empezar(grieta, [])
	nodos.tras_golpe(grieta, e, 1.0)
	nodos.empezar(base, [])
	var con_g: float = nodos.mult_golpe(base, e)
	_ver(is_equal_approx(sin_g, 1.0) and con_g > 1.0, "Grieta: otro hechizo le entra mas (x%.3f)" % con_g)
	for k in 3:
		t.charcos.charcos_turno_enemigo(e)
	nodos.empezar(base, [])
	_ver(is_equal_approx(nodos.mult_golpe(base, e), 1.0), "Grieta: se cierra tras sus turnos")

	# --- SILENCIO ---
	var silencio: SpellData = _montar(ARCANO, ["helice_cerrada", "grieta_arcana_a", "silencio_a"])
	silencio.silencio_prob = 1.0
	if StatusEffects.prob_final(1.0, quien, e, StatusEffects.Id.SILENCIO) >= 1.0:
		nodos.tras_golpe(silencio, e, 1.0)
		_ver(e.has_status(StatusEffects.Id.SILENCIO), "Silencio: le entra")
	else:
		print("  (Silencio: el slime lo resiste en parte; no se comprueba aqui)")
	_limpiar()

	# --- HELICE ABIERTA: dos en carriles distintos, uno a cada uno ---
	var otro: Combatant = enes[1]
	var hay := false
	for k in 12:
		var dy: float = 12.0 + 2.0 * k
		_colocar(e, desde + Vector2(90, -dy))
		_colocar(otro, desde + Vector2(90, dy))
		await _esperar(1)
		var gb: Array = await _soltar(base, punto, [e, otro])
		var ga: Array = await _soltar(abierta, punto, [e, otro])
		if (int(gb[0]) == 0 or int(gb[1]) == 0) and int(ga[0]) > 0 and int(ga[1]) > 0:
			hay = true
			print("  (a %.0f de la linea)" % dy)
			break
	_ver(hay, "Helice abierta: cada orbe da a uno distinto (los de siempre, a uno solo)")
	_fin()
