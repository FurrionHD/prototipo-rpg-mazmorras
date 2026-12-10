# PRUEBA (10/12): EL ARBOL DEL RAYO en una pelea de verdad (sala propia; memoria arboles-magia-rayo). Rayo clavado (no salta;
# x1,2 para siempre), Cielo partido (dos puntas), El agua conduce, Impacto ancho, Trueno que aturde, Aire cargado, Rayo que
# espera y Pararrayos. Para medir cada uno, copias con los saltos y el salpicon a mano. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_rayo.tscn
extends "res://tools/arbol_magia_comun.gd"

const RAYO := "res://resources/spells/rayo.tres"


func _zonas_suelo() -> int:
	var n := 0
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			n += 1
	return n


# Una copia sin salpicon y con 'saltos' rebotes (sin estado, para que nada cambie entre lanzamientos).
func _copia(sp: SpellData, saltos: int) -> SpellData:
	var c: SpellData = sp.duplicate()
	c.dano_salpicon = 0.0
	c.rebotes = saltos
	c.prob_estado = 0.0
	return c


func _correr() -> void:
	_fichas(RAYO, 25)
	var base: SpellData = _montar(RAYO, [])
	var clavado: SpellData = _montar(RAYO, ["rayo_clavado"])
	var partido: SpellData = _montar(RAYO, ["cielo_partido"])
	_ver(clavado.ensanarse and is_equal_approx(clavado.dano_rebote, 0.6), "Rayo clavado: no salta, los saltos al 60 %")
	# (el nivel 2 sube 1 + 0,4 x su parte del presupuesto: 0,25 el clavado)
	_ver(absf(clavado.dano_base / (base.dano_base * 1.1) - 1.2) < 0.01, "Rayo clavado: x1,2 ademas de lo de su nivel")
	_ver(partido.cielo_partido and partido.rebotes_n() == 6, "Cielo partido: 6 saltos (%d)" % partido.rebotes_n())

	if not await _abrir("prueba_arbol_rayo", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-160, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(150, 0)
	var e: Combatant = enes[0]
	var lejos: Vector2 = desde + Vector2(0, 420)
	_colocar(e, punto)
	_colocar(enes[1], punto + Vector2(-70, 0))
	_colocar(enes[2], lejos + Vector2(200, 0))
	_colocar(enes[3], lejos)
	await _esperar(3)

	# --- RAYO CLAVADO: el de al lado no recibe nada ---
	var g_b: Array = await _soltar(_copia(base, 3), punto, [e, enes[1]])
	var g_c: Array = await _soltar(_copia(clavado, 3), punto, [e, enes[1]])
	_ver(int(g_b[1]) > 0 and int(g_c[1]) == 0 and int(g_c[0]) == 4,
		"Rayo clavado: los saltos se quedan en el (a el %d, al de al lado %d; sin el nodo %d)" % [int(g_c[0]), int(g_c[1]), int(g_b[1])])

	# --- CIELO PARTIDO: con dos saltos le da a los dos lados ---
	_colocar(enes[2], punto + Vector2(70, 0))
	await _esperar(2)
	var g_p: Array = await _soltar(_copia(partido, 2), punto, [enes[1], enes[2]])
	_ver(int(g_p[0]) > 0 and int(g_p[1]) > 0, "Cielo partido: dos saltos, uno a cada lado (%d y %d)" % [int(g_p[0]), int(g_p[1])])

	# --- EL AGUA CONDUCE: a un mojado a 100, solo con el nodo ---
	_colocar(enes[1], lejos + Vector2(60, 0))
	_colocar(enes[2], lejos + Vector2(120, 0))
	var otro: Combatant = enes[3]
	var agua: SpellData = _copia(_montar(RAYO, ["rayo_clavado", "el_agua_conduce_a"]), 1)
	agua.ensanarse = false
	var sin_agua: SpellData = _copia(base, 1)
	var hay := false
	for k in 12:
		_colocar(otro, punto + Vector2(110 + 4 * k, 0))
		await _esperar(1)
		var gap: float = t.hueco_entre(e, otro)
		if gap <= 75.0 or gap > 110.0:
			continue
		_limpiar()
		e.apply_status(StatusEffects.Id.MOJADO)
		otro.apply_status(StatusEffects.Id.MOJADO)
		var g0: Array = await _soltar(sin_agua, punto, [otro])
		e.apply_status(StatusEffects.Id.MOJADO)
		otro.apply_status(StatusEffects.Id.MOJADO)
		var g1: Array = await _soltar(agua, punto, [otro])
		print("  (a %.0f de hueco: sin el nodo %d, con el %d)" % [gap, int(g0[0]), int(g1[0])])
		hay = int(g0[0]) == 0 and int(g1[0]) > 0
		break
	_ver(hay, "El agua conduce: de mojado a mojado salta mas lejos")
	_limpiar()

	# --- IMPACTO ANCHO: al de al lado le salpica solo con el nodo ---
	var sin_ancho: SpellData = base.duplicate()
	sin_ancho.rebotes = 0
	sin_ancho.prob_estado = 0.0
	var ancho: SpellData = sin_ancho.duplicate()
	ancho.salpicon_radio = 70.0
	hay = false
	for k in 14:
		_colocar(otro, punto + Vector2(80 + 4 * k, 0))
		await _esperar(1)
		if t.hechizos_mapa.vecinos_de(e, 45.0).has(otro) or not t.hechizos_mapa.vecinos_de(e, 70.0).has(otro):
			continue
		var h0: Array = await _soltar(sin_ancho, punto, [otro])
		var h1: Array = await _soltar(ancho, punto, [otro])
		hay = int(h0[0]) == 0 and int(h1[0]) > 0
		break
	_ver(hay, "Impacto ancho: salpica a uno al que antes no llegaba")
	_colocar(otro, lejos + Vector2(180, 0))
	await _esperar(1)

	# --- TRUENO QUE ATURDE ---
	var trueno: SpellData = _montar(RAYO, ["rayo_clavado", "trueno_que_aturde"])
	trueno.trueno_aturde = 1.0
	# (el slime lo resiste en parte: hasta 20 intentos; con la probabilidad entera alguno entra)
	var entra := false
	for k in 20:
		_limpiar()
		nodos.poco.tras_hechizo(trueno, e, punto, true)
		if e.has_status(StatusEffects.Id.ATURDIDO) or not e.ctrl_cargas.is_empty():
			entra = true
			break
	_ver(entra, "Trueno que aturde: le llena la barra")
	_limpiar()

	# --- AIRE CARGADO: un circulo donde cae ---
	var aire: SpellData = _copia(_montar(RAYO, ["cielo_partido", "arcos_gordos", "aire_cargado"]), 0)
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			t._charcos.erase(clave)
	await _soltar(aire, punto, [e])
	_ver(_zonas_suelo() == 1, "Aire cargado: deja el suelo donde cae (%d)" % _zonas_suelo())

	# --- RAYO QUE ESPERA: donde no hay nadie se guarda; cae en tu turno siguiente sobre el que pase ---
	var espera: SpellData = _copia(_montar(RAYO, ["rayo_clavado", "trueno_que_aturde", "rayo_doble", "rayo_que_espera"]), 0)
	espera.doble_prob = 0.0
	var vacio: Vector2 = punto + Vector2(0, -150)
	await _soltar(espera, vacio, [e])
	_ver(nodos.poco._esperas.has(quien), "Rayo que espera: donde no hay nadie, se guarda")
	combat._fx.cancelar()
	_colocar(e, vacio)
	await _esperar(2)
	var antes: int = _golpes_a(e)
	combat._player = quien
	nodos.poco.empieza_turno(quien)
	_ver(_golpes_a(e) > antes, "Rayo que espera: cae sobre el que esta alli al empezar tu turno")
	_ver(not nodos.poco._esperas.has(quien), "Rayo que espera: no se queda guardado")

	# --- PARARRAYOS: +15 % al electrizado ---
	_limpiar()
	var para: SpellData = _montar(RAYO, ["cielo_partido", "arcos_gordos", "electriza_mas_b", "pararrayos"])
	nodos.empezar(para, [])
	var m0: float = nodos.mult_golpe(para, e)
	e.apply_status(StatusEffects.Id.RAYO)
	var m1: float = nodos.mult_golpe(para, e)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.15), "Pararrayos: x%.2f sin cargar, x%.2f electrizado" % [m0, m1])
	_fin()
