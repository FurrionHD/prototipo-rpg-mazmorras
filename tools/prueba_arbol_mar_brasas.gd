# PRUEBA (11/12): EL ARBOL DE MAR DE BRASAS en una pelea de verdad (sala propia; memoria arboles-magia-mar-de-brasas).
# La ficha (Franja estrecha x1,2 para siempre, ancha, larga), el Geiser (el mas cercano cobra su chorro), la Ceniza, Sin sitio
# donde pisar, el Mar que se queda y la Segunda ola (rompe al empezar tu turno siguiente). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_mar_brasas.tscn
extends "res://tools/arbol_magia_comun.gd"

const MAR := "res://resources/spells/mar_de_brasas.tres"


func _zonas_suelo() -> int:
	var n := 0
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			n += 1
	return n


func _correr() -> void:
	_fichas(MAR, 23)
	# --- LA FICHA ---
	var base: SpellData = _montar(MAR, [])
	_ver(base.frases.size() == 2, "Sin Oracion corta: sigue con sus 2 frases")
	var r_es: float = _montar(MAR, ["franja_estrecha"]).dano_base / _montar(MAR, ["franja_ancha"]).dano_base
	var r_es5: float = _montar(MAR, ["franja_estrecha", "geiser", "ceniza", "franja_larga_a"]).dano_base \
		/ _montar(MAR, ["franja_ancha", "segunda_ola", "mar_que_se_queda", "franja_larga_b"]).dano_base
	_ver(absf(r_es - 1.2) < 0.01, "Franja estrecha: x%.2f frente a la ancha" % r_es)
	_ver(r_es5 > 1.1, "Franja estrecha: lo sigue llevando en el nivel 5 (x%.2f)" % r_es5)
	_ver(is_equal_approx(_montar(MAR, ["franja_estrecha"]).forma_ancho, 55.0)
		and is_equal_approx(_montar(MAR, ["franja_ancha"]).forma_ancho, 120.0), "Estrecha 55 y ancha 120")
	_ver(is_equal_approx(_montar(MAR, ["franja_ancha", "prende_mas_b"]).prob_estado, 0.5), "Prende mas: 50 %")

	if not await _abrir("prueba_arbol_mar_brasas", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(150, 0)
	var e: Combatant = enes[0]
	var otro: Combatant = enes[1]
	_colocar(e, desde + Vector2(60, 0))
	_colocar(otro, desde + Vector2(120, 0))
	for k in range(2, 4):
		_colocar(enes[k], desde + Vector2(40 + 30 * k, 420))
	await _esperar(3)

	# --- FRANJA LARGA: el de 185 solo entra con la larga ---
	var lejos: Combatant = enes[2]
	_colocar(lejos, desde + Vector2(185, 0))
	await _esperar(1)
	var larga: SpellData = _montar(MAR, ["franja_ancha", "segunda_ola", "mar_que_se_queda", "franja_larga_b"])
	_ver(not t.hechizos_mapa.dentro_del_hechizo(base, quien, punto).has(lejos)
		and t.hechizos_mapa.dentro_del_hechizo(larga, quien, punto).has(lejos), "Franja larga: llega al de mas alla")
	_colocar(lejos, desde + Vector2(100, 420))
	await _esperar(1)

	# --- GEISER: el mas cercano de dentro cobra x1,5; el otro, lo de siempre ---
	var gei: SpellData = _montar(MAR, ["franja_estrecha", "geiser"])
	var rep: Array = t.hechizos_mapa.reparto_hechizo(gei, quien, punto)
	var esc: Dictionary = {}
	for d in rep:
		esc[d["c"]] = float(d["escala"])
	_ver(rep.size() >= 2 and rep[0]["c"] == e, "Geiser: el primero del reparto es el mas cercano")
	_ver(is_equal_approx(float(esc.get(e, 0.0)), 1.5) and is_equal_approx(float(esc.get(otro, 0.0)), 1.0),
		"Geiser: el cercano x%.2f, el otro x%.2f" % [float(esc.get(e, 0.0)), float(esc.get(otro, 0.0))])
	var sin_gei: Array = t.hechizos_mapa.reparto_hechizo(base, quien, punto)
	_ver(sin_gei.all(func(d): return is_equal_approx(float(d["escala"]), 1.0)), "Sin Geiser: todos x1")
	# Y SE VE: el adorno del chorro (ARBOL_GEISER) sale una vez, sobre el mas cercano, al soltarla de verdad.
	gei.prob_estado = 0.0
	await _soltar(gei, punto, [e, otro])
	var chorros: Array = combat._fx._cola.filter(func(ev): return int(ev.get("estilo", -1)) == CombatFX.Estilo.ARBOL_GEISER)
	_ver(chorros.size() == 1 and is_same(chorros[0]["bv"], combat._bloque_de(e)), "Geiser: sale su chorro, uno y sobre el cercano (%d)" % chorros.size())

	# --- CENIZA y SIN SITIO DONDE PISAR ---
	_limpiar()
	var cen: SpellData = _montar(MAR, ["franja_estrecha", "geiser", "ceniza", "sin_sitio_a"])
	cen.ceniza = 1.0
	if e.es_inmune(StatusEffects.Id.CEGUERA):
		_ver(false, "Ceniza: el slime de la prueba es inmune al Cegado (cambiar de bicho)")
	else:
		nodos.tras_golpe(cen, e, 1.0)
		_ver(e.has_status(StatusEffects.Id.CEGUERA), "Ceniza: deja Cegado")
	_ver(e.has_meta(&"sin_esquiva"), "Sin sitio donde pisar: no esquiva hasta su turno")
	e.remove_meta(&"sin_esquiva")
	_limpiar()
	nodos.tras_golpe(base, e, 1.0)
	_ver(not e.has_status(StatusEffects.Id.CEGUERA) and not e.has_meta(&"sin_esquiva"), "Sin los nodos: ni Cegado ni sin esquiva")

	# --- MAR QUE SE QUEDA: la franja deja su suelo, 2 turnos ---
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			t._charcos.erase(clave)
	var mar: SpellData = _montar(MAR, ["franja_ancha", "segunda_ola", "mar_que_se_queda"])
	mar.prob_estado = 0.0
	mar.segunda_ola = 0.0
	await _soltar(mar, punto, [e, otro])
	_ver(_zonas_suelo() == 1, "Mar que se queda: la franja deja su suelo (%d)" % _zonas_suelo())

	# --- SEGUNDA OLA: al empezar tu turno siguiente rompe otra vez, a la mitad ---
	_limpiar()
	var ola: SpellData = _montar(MAR, ["franja_ancha", "segunda_ola"])
	ola.prob_estado = 0.0
	nodos.mar._rompiendo = true
	_ver(is_equal_approx(nodos.mar.mult(ola, e), 0.5), "Segunda ola: pega un 50 %")
	nodos.mar._rompiendo = false
	_ver(is_equal_approx(nodos.mar.mult(ola, e), 1.0), "La primera, entera")
	await _soltar(ola, punto, [e, otro])
	_ver(nodos.mar._olas.has(quien), "Segunda ola: se queda guardada")
	combat._fx.cancelar()
	var antes_e: int = _golpes_a(e)
	var antes_o: int = _golpes_a(otro)
	combat._player = quien
	nodos.mar.empieza_turno(quien)
	_ver(_golpes_a(e) > antes_e and _golpes_a(otro) > antes_o, "Segunda ola: rompe sobre los dos al empezar tu turno")
	_ver(not nodos.mar._olas.has(quien), "Segunda ola: no deja otra")
	_fin()
