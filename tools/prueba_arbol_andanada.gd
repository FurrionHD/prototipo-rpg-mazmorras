# PRUEBA (10/12): EL ARBOL DE LA ANDANADA IGNEA en una pelea de verdad (sala propia; memoria arboles-magia-andanada).
# La ficha (Oracion corta: una frase nueva, una bola menos y menos mana; Mas bolas), las bolas que caen (las cuenta el suelo
# que dejan), el Reventon, Secar, la Bola rezagada (cae al empezar tu turno siguiente) y el Suelo en llamas. Lo comun, en
# arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_andanada.tscn
extends "res://tools/arbol_magia_comun.gd"

const ANDANADA := "res://resources/spells/bola_fuego.tres"


func _zonas_suelo() -> int:
	var n := 0
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			n += 1
	return n


func _borrar_suelo() -> void:
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "suelo_magia":
			t._charcos.erase(clave)


func _correr() -> void:
	_fichas(ANDANADA, 25)
	# --- LA FICHA ---
	var base: SpellData = _montar(ANDANADA, [])
	var corta: SpellData = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a", "oracion_corta_a"])
	_ver(corta.frases.size() == 1 and corta.frases[0] == "Que se prenda el cielo en ascuas y nadie quede en pie",
		"Oracion corta: una sola frase, la nueva (%s)" % str(corta.frases))
	_ver(corta.golpes() == base.golpes() - 1, "Oracion corta: una bola menos (%d -> %d)" % [base.golpes(), corta.golpes()])
	var sin_corta: SpellData = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a", "alcance_largo_a"])
	_ver(corta.coste_mana < sin_corta.coste_mana, "Oracion corta: cuesta menos mana (%d frente a %d)" % [corta.coste_mana, sin_corta.coste_mana])
	var linea: Array = ["linea_6", "linea_7", "linea_8", "linea_9", "linea_10"]
	var corta10: SpellData = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a", "oracion_corta_a"] + linea)
	var largo10: SpellData = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a", "alcance_largo_a"] + linea)
	var r10: float = float(corta10.coste_mana) / float(largo10.coste_mana)
	_ver(absf(r10 - 0.65) < 0.03, "Oracion corta: sigue costando un 35 %% menos en el nivel 10 (%d frente a %d)" % [corta10.coste_mana, largo10.coste_mana])
	var mas: SpellData = _montar(ANDANADA, ["lluvia_ancha", "mas_bolas"])
	_ver(mas.golpes() == base.golpes() + 1, "Mas bolas: una mas (%d)" % mas.golpes())
	var mas_corta: SpellData = _montar(ANDANADA, ["lluvia_ancha", "mas_bolas", "secar_b", "oracion_corta_b"])
	_ver(mas_corta.golpes() == base.golpes(), "Mas bolas y Oracion corta: se suman (%d)" % mas_corta.golpes())
	_ver(is_equal_approx(_montar(ANDANADA, ["lluvia_apretada", "bola_gorda"]).dano_objetivo, 2.0), "Bola gorda: el mas cercano al 200 %")
	# (10/12, el jefe) LA RAMA QUE PILLA A MENOS lleva su x1,2 PARA SIEMPRE (como la Hoja fina de la Rafaga): frente a la ancha,
	# en el mismo nivel, el daño x1,2.
	var r_ap: float = _montar(ANDANADA, ["lluvia_apretada"]).dano_base / _montar(ANDANADA, ["lluvia_ancha"]).dano_base
	var r_ap5: float = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a", "alcance_largo_a"]).dano_base \
		/ _montar(ANDANADA, ["lluvia_ancha", "reventon", "secar_b", "alcance_largo_b"]).dano_base
	_ver(absf(r_ap - 1.2) < 0.01, "Lluvia apretada: x%.2f frente a la ancha" % r_ap)
	_ver(r_ap5 > 1.1, "Lluvia apretada: lo sigue llevando en el nivel 5 (x%.2f, con lo de cada nodo)" % r_ap5)

	if not await _abrir("prueba_arbol_andanada", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(150, 0)
	var e: Combatant = enes[0]
	_colocar(e, punto)
	for k in range(1, 4):
		_colocar(enes[k], desde + Vector2(40 + 30 * k, 420))
	await _esperar(3)

	# --- LAS BOLAS QUE CAEN: el Suelo en llamas deja un circulo por cada una ---
	var suelo: SpellData = _montar(ANDANADA, ["lluvia_ancha", "reventon", "suelo_en_llamas"])
	suelo.prob_estado = 0.0
	_borrar_suelo()
	await _soltar(suelo, punto, [e])
	_ver(_zonas_suelo() == suelo.golpes(), "Suelo en llamas: un circulo por bola (%d de %d)" % [_zonas_suelo(), suelo.golpes()])
	var suelo5: SpellData = _montar(ANDANADA, ["lluvia_ancha", "mas_bolas", "suelo_en_llamas"])
	suelo5.prob_estado = 0.0
	_borrar_suelo()
	await _soltar(suelo5, punto, [e])
	_ver(_zonas_suelo() == 5, "Mas bolas: caen 5 (%d circulos)" % _zonas_suelo())
	# Al bicho que empieza su turno dentro: lo suyo (aqui con daño, para medirlo sin depender de su resistencia).
	_limpiar()
	suelo5.suelo_dano = 0.2
	var hp0: float = e.current_hp
	t.charcos.charcos_turno_enemigo(e)
	_ver(e.current_hp < hp0, "Suelo en llamas: al que empieza su turno dentro le hace lo suyo (%.1f)" % (hp0 - e.current_hp))
	_borrar_suelo()

	# --- SECAR: +30 % al empapado y se lo quita ---
	_limpiar()
	var secar: SpellData = _montar(ANDANADA, ["lluvia_apretada", "bola_gorda", "secar_a"])
	nodos.empezar(secar, [])
	var m0: float = nodos.mult_golpe(secar, e)
	e.apply_status(StatusEffects.Id.MOJADO)
	var m1: float = nodos.mult_golpe(secar, e)
	nodos.tras_golpe(secar, e, 1.0)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.3), "Secar: x%.2f seco, x%.2f empapado" % [m0, m1])
	_ver(not e.has_status(StatusEffects.Id.MOJADO), "Secar: le quita el Empapado")

	# --- REVENTON: uno fuera del circulo, pegado al de dentro: solo le llega si revientan mas ancho ---
	var r_base: SpellData = base.duplicate()
	r_base.forma_radio = 45.0
	r_base.prob_estado = 0.0
	var r_rev: SpellData = r_base.duplicate()
	r_rev.reventon = 63.0
	var otro: Combatant = enes[1]
	var hay := false
	for k in 14:
		_colocar(otro, punto + Vector2(0, 50 + 3 * k))
		await _esperar(1)
		if t.hechizos_mapa.dentro_del_hechizo(r_base, quien, punto).has(otro):
			continue
		var g0: Array = await _soltar(r_base, punto, [e, otro])
		var g1: Array = await _soltar(r_rev, punto, [e, otro])
		if int(g0[1]) == 0 and int(g1[1]) > 0:
			hay = true
			break
	_ver(hay, "Reventon: al de al lado solo le llega reventando mas ancho")
	_colocar(otro, desde + Vector2(70, 420))
	await _esperar(1)

	# --- BOLA REZAGADA: ahora caen una menos; al empezar tu turno siguiente, la que falta ---
	_limpiar()
	var una: SpellData = r_base.duplicate()
	var rez: SpellData = una.duplicate()
	rez.rezagadas = 1
	var g_todas: Array = await _soltar(una, punto, [e])
	var g_ahora: Array = await _soltar(rez, punto, [e])
	_ver(int(g_todas[0]) > 0 and int(g_ahora[0]) * una.golpes() == int(g_todas[0]) * (una.golpes() - 1),
		"Bola rezagada: ahora caen %d de %d (golpes %d frente a %d)" % [una.golpes() - 1, una.golpes(), int(g_ahora[0]), int(g_todas[0])])
	combat._fx.cancelar()
	var antes: int = _golpes_a(e)
	combat._player = quien
	nodos.poco.empieza_turno(quien)
	_ver(_golpes_a(e) > antes, "Bola rezagada: cae al empezar tu turno siguiente (%d golpes)" % (_golpes_a(e) - antes))
	_ver(not nodos.poco._rezagadas.has(quien), "Bola rezagada: no se queda guardada")
	_fin()
