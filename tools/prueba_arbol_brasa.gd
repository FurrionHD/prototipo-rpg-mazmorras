# PRUEBA (05/12): EL ARBOL DE LA BRASA en una pelea de verdad (sala propia). El cono sale de ti hacia la derecha:
# Cono concentrado deja fuera a uno de los lados que antes pillaba, Cono abierto pilla a uno que antes no, Cono largo llega
# mas lejos; Atizar y la Racha por quemados (lo que multiplican), Prende mas, Chispa de mana (devuelve mana por quemado) y
# Chispa doble. Y la ficha de cada nodo. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_brasa.tscn
extends "res://tools/arbol_magia_comun.gd"

const BRASA := "res://resources/spells/brasa.tres"


func _dentro(sp: SpellData, punto: Vector2, c: Combatant) -> bool:
	return t.hechizos_mapa.dentro_del_hechizo(sp, quien, punto).has(c)


# Busca un sitio para 'c' (girando a 'dist' px o alejandose por el eje) donde 'si' lo pille y 'no' no. Devuelve si lo hay.
func _hueco(c: Combatant, desde: Vector2, punto: Vector2, si: SpellData, no: SpellData, por_angulo: bool) -> bool:
	for k in range(0, 40):
		var p: Vector2 = desde + (Vector2.from_angle(deg_to_rad(4.0 + 2.0 * k)) * 75.0 if por_angulo else Vector2(90.0 + 3.0 * k, 0))
		_colocar(c, p)
		await _esperar(1)
		if _dentro(si, punto, c) and not _dentro(no, punto, c):
			print("  (sitio: %s)" % str(p - desde))
			return true
	return false


func _correr() -> void:
	_fichas(BRASA, 25)
	if not await _abrir("prueba_arbol_brasa", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var base: SpellData = _montar(BRASA, [])
	var desde: Vector2 = centro + Vector2(-120, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(200, 0)
	for k in 4:
		_colocar(enes[k], desde + Vector2(40 + 25 * k, 400))
	await _esperar(3)
	var e: Combatant = enes[0]

	# --- LA FORMA ---
	_ver(await _hueco(e, desde, punto, base, _montar(BRASA, ["cono_concentrado"]), true),
		"Cono concentrado: deja fuera a uno de los lados que el de siempre pillaba")
	_ver(await _hueco(e, desde, punto, _montar(BRASA, ["cono_abierto"]), base, true),
		"Cono abierto: pilla a uno de los lados que el de siempre no")
	_ver(await _hueco(e, desde, punto, _montar(BRASA, ["cono_concentrado", "prende_mas_a", "cono_largo_a"]), base, false),
		"Cono largo: llega a uno que el de siempre no")
	var conc: SpellData = _montar(BRASA, ["cono_concentrado"])
	_ver(conc.forma_escalas.size() == 3 and is_equal_approx(conc.forma_escalas[0], 1.85), "Cono concentrado: el centro al 185 por ciento (%s)" % str(conc.forma_escalas))

	# --- LO QUE MULTIPLICA ---
	_limpiar()
	var atizar: SpellData = _montar(BRASA, ["cono_concentrado", "atizar"])
	nodos.empezar(atizar, [])
	var m0: float = nodos.mult_golpe(atizar, e)
	e.apply_status(StatusEffects.Id.QUEMADURA)
	var m1: float = nodos.mult_golpe(atizar, e)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.3), "Atizar: x%.2f sin quemar, x%.2f quemado" % [m0, m1])
	var racha: SpellData = _montar(BRASA, ["cono_abierto", "racha_por_quemados"])
	var reparto: Array = []
	for k in 4:
		if k < 3:
			enes[k].apply_status(StatusEffects.Id.QUEMADURA)
		reparto.append({"c": enes[k]})
	nodos.empezar(racha, reparto)
	_ver(is_equal_approx(nodos.mult_golpe(racha, enes[3]), 1.18), "Racha por quemados: 3 quemados dentro, x1,18")
	for k in 4:
		reparto[k] = {"c": enes[0]}
	reparto.append_array([{"c": enes[0]}, {"c": enes[0]}])
	nodos.empezar(racha, reparto)
	_ver(is_equal_approx(nodos.mult_golpe(racha, enes[3]), 1.30), "Racha por quemados: con tope del 30 %")
	nodos.empezar(base, [])
	var prende: SpellData = _montar(BRASA, ["cono_concentrado", "prende_mas_a"])
	_ver(is_equal_approx(nodos.efecto_prob(prende, prende.efectos[0]), 0.45), "Prende mas: Quemadura al 45 %")

	# --- CHISPA DE MANA: tres quemados dentro, +3 de mana ---
	_limpiar()
	for k in 4:
		_colocar(enes[k], desde + Vector2(60 + 14 * k, -12 + 8 * k))
	await _esperar(3)
	var mana: SpellData = _montar(BRASA, ["cono_abierto", "racha_por_quemados", "chispa_de_mana"])
	mana.prob_estado = 0.0
	for k in 3:
		enes[k].apply_status(StatusEffects.Id.QUEMADURA)
	quien.current_mp = 100.0   # con el deposito lleno no cabe lo que devuelve
	var mp0: float = quien.current_mp
	await _soltar(mana, punto, [enes[0]])
	_ver(is_equal_approx(quien.current_mp - mp0, 3.0), "Chispa de mana: +3 de mana con tres quemados (%+.1f)" % (quien.current_mp - mp0))

	# --- CHISPA DOBLE (probabilidad entera): la vida que le quita, el doble que sin ella ---
	var una: SpellData = _montar(BRASA, ["cono_concentrado", "atizar", "chispa_doble"])
	una.doble_prob = 0.0
	var doble: SpellData = una.duplicate()
	doble.doble_prob = 1.0
	# (06/12) Por los GOLPES, no por la vida: el daño varia (criticos, esquivas) y a veces se quedaba por debajo de x1,6
	# sin que nada estuviera mal. Lo que hace el nodo es salir dos veces: el doble de golpes.
	_limpiar()
	var g1: Array = await _soltar(una, punto, [enes[0]])
	_limpiar()
	var g2: Array = await _soltar(doble, punto, [enes[0]])
	_ver(int(g1[0]) > 0 and int(g2[0]) == 2 * int(g1[0]), "Chispa doble: sale dos veces (%d golpes; sin ella %d)" % [int(g2[0]), int(g1[0])])
	_fin()
