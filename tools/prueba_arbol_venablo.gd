# PRUEBA (11/12): EL ARBOL DEL VENABLO DE TORMENTA en una pelea de verdad (sala propia; memoria arboles-magia-venablo).
# La ficha (frases nuevas; Lanza unica, Tres lanzas; la Lanza del cielo = Oracion larga: 3 frases y mas mana), Remate,
# Pararrayos, Carga de aturdido, Atraviesa (en linea y desde el cielo), la Lanza del cielo a cualquier distancia, el Trueno
# final y la Lanza clavada. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_venablo.tscn
extends "res://tools/arbol_magia_comun.gd"

const VEN := "res://resources/spells/venablo_de_tormenta.tres"


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(VEN, ids)
	sp.efectos = []   # sin tiradas de Electrizado ni Aturdido: lo que se mira es lo del nodo
	return sp


func _correr() -> void:
	_fichas(VEN, 25)
	# --- LA FICHA ---
	var base: SpellData = _montar(VEN, [])
	_ver(base.frases == ["Ni una chispa para nadie más", "Que todo el cielo caiga en una lanza"], "Frases nuevas (%s)" % str(base.frases))
	var unica: SpellData = _montar(VEN, ["lanza_unica"])
	var tres: SpellData = _montar(VEN, ["tres_lanzas"])
	_ver(unica.golpes() == 1, "Lanza unica: 1 lanza")
	_ver(tres.golpes() == 3, "Tres lanzas: 3 (%d)" % tres.golpes())
	_ver(absf((tres.dano_base / base.dano_base) / (unica.dano_base / base.dano_base) - 0.7 / 2.2) < 0.01, "Tres lanzas x0,7 y Lanza unica x2,2 (una frente a otra, mismo nivel)")
	var cielo: SpellData = _montar(VEN, ["tres_lanzas", "atraviesa", "lanza_clavada", "lanza_del_cielo_b"])
	var larga: SpellData = _montar(VEN, ["tres_lanzas", "atraviesa", "lanza_clavada", "jabalina_larga_b"])
	_ver(cielo.frases.size() == 3 and cielo.frases[2] == "Y que el trueno lo diga dos veces", "Oracion larga: 3 frases (%s)" % str(cielo.frases))
	# Frente a la Jabalina larga (mismo nivel; ella lleva presupuesto 0,75 = daño x1,30 y algo de mana, la Lanza del cielo 0):
	# daño x1,46 / 1,30 = x1,12 y mana x1,46 / 1,04 = x1,40 (11/12: 3 frases = regla de frases, x1,85 -> x2,70).
	var rm: float = float(cielo.coste_mana) / float(larga.coste_mana)
	var rd: float = cielo.dano_base / larga.dano_base
	_ver(rm > 1.35 and rm < 1.45, "Oracion larga: mana x%.2f frente a la Jabalina larga (%d -> %d)" % [rm, larga.coste_mana, cielo.coste_mana])
	_ver(rd > 1.08 and rd < 1.16, "Oracion larga: daño x%.2f frente a la Jabalina larga" % rd)
	_ver(cielo.lanza_cielo and cielo.forma == CombatFormas.Tipo.PUNTO and cielo.forma_rango >= 2000.0, "Lanza del cielo: cae en un punto, a cualquier distancia")
	_ver(is_equal_approx(larga.forma_radio, 250.0), "Jabalina larga: 250")
	_ver(is_equal_approx(_montar(VEN, ["lanza_unica", "remate", "empuje"]).forma_tiron, -40.0), "Empuje: como el Empuje fuerte del Torrente")

	if not await _abrir("prueba_arbol_venablo", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	var e: Combatant = enes[0]
	var otro: Combatant = enes[1]
	var lado: Combatant = enes[2]
	_colocar(e, desde + Vector2(80, 0))
	_colocar(otro, desde + Vector2(130, 0))
	_colocar(lado, desde + Vector2(400, 300))
	_colocar(enes[3], desde + Vector2(0, 420))
	await _esperar(3)
	var punto: Vector2 = desde + Vector2(150, 0)

	# --- REMATE y PARARRAYOS ---
	_limpiar()
	var rem: SpellData = _quieta(["lanza_unica", "remate"])
	nodos.empezar(rem, [])
	var m_lleno: float = nodos.venablo.mult(rem, e)
	var hp0: float = e.current_hp
	e.current_hp = e.max_hp * 0.2
	nodos.venablo.empezar(rem)
	var m_bajo: float = nodos.venablo.mult(rem, e)
	e.current_hp = hp0
	_ver(is_equal_approx(m_lleno, 1.0) and is_equal_approx(m_bajo, 1.4), "Remate: x%.2f lleno, x%.2f por debajo del 30 %%" % [m_lleno, m_bajo])
	var par: SpellData = _quieta(["tres_lanzas", "pararrayos"])
	e.apply_status(StatusEffects.Id.RAYO)
	nodos.venablo.empezar(par)
	var m1: float = nodos.venablo.mult(par, e)
	var m2: float = nodos.venablo.mult(par, e)
	_ver(is_equal_approx(m1, 1.0) and is_equal_approx(m2, 1.3), "Pararrayos: la 1a x%.2f, la 2a x%.2f (Electrizado)" % [m1, m2])
	_limpiar()
	nodos.venablo.empezar(par)
	nodos.venablo.mult(par, e)
	_ver(is_equal_approx(nodos.venablo.mult(par, e), 1.0), "Pararrayos: sin Electrizado, nada")

	# --- CARGA DE ATURDIDO ---
	_limpiar()
	var car: SpellData = _quieta(["lanza_unica", "empuje", "carga_de_aturdido"])
	nodos.tras_golpe(car, e, 1.0)
	_ver(int(e.ctrl_cargas.get(StatusEffects.Id.ATURDIDO, 0)) > 0 or e.has_status(StatusEffects.Id.ATURDIDO),
		"Carga de aturdido: mete su carga (%s)" % e.texto_barra(StatusEffects.Id.ATURDIDO))
	_limpiar()

	# --- ATRAVIESA en linea: tambien al de detras, a la mitad ---
	var atr: SpellData = _quieta(["tres_lanzas", "atraviesa"])
	var rep: Array = nodos.pulso.atraviesa(atr, t.hechizos_mapa.reparto_hechizo(atr, quien, punto), punto)
	var esc_o: float = -1.0
	for d in rep:
		if d["c"] == otro:
			esc_o = float(d["escala"])
	_ver(rep.size() >= 2 and rep[0]["c"] == e and is_equal_approx(esc_o, 0.5 * float(rep[0]["escala"])), "Atraviesa: el de detras, a la mitad (%.2f)" % esc_o)
	_ver(t.hechizos_mapa.reparto_hechizo(base, quien, punto).size() == 1, "Sin Atraviesa: solo el primero")

	# --- LANZA DEL CIELO: el lejano, a cualquier distancia; con Atraviesa, el de al lado ---
	var pl: Vector2 = t.pies_de(lado)
	var rep_c: Array = t.hechizos_mapa.reparto_hechizo(cielo, quien, pl)
	_ver(not rep_c.is_empty() and rep_c[0]["c"] == lado, "Lanza del cielo: cae sobre el lejano")
	_colocar(otro, pl + Vector2(35, 0))
	await _esperar(1)
	rep_c = nodos.pulso.atraviesa(cielo, t.hechizos_mapa.reparto_hechizo(cielo, quien, pl), pl)
	_ver(rep_c.size() == 2 and rep_c[1]["c"] == otro, "Lanza del cielo con Atraviesa: tambien el de al lado (%d)" % rep_c.size())
	_colocar(otro, desde + Vector2(80, 30))   # pegado a e, por fuera de la jabalina
	await _esperar(1)

	# --- TRUENO FINAL: todas al mismo -> trueno a los de alrededor ---
	_limpiar()
	var tru: SpellData = _quieta(["tres_lanzas", "pararrayos", "trueno_final"])
	var hp_o: float = otro.current_hp
	await _soltar(tru, punto, [e])
	_ver(otro.current_hp < hp_o, "Trueno final: le llega al de al lado (%.1f)" % (hp_o - otro.current_hp))
	var sin_t: SpellData = _quieta(["tres_lanzas", "pararrayos"])
	hp_o = otro.current_hp
	await _soltar(sin_t, punto, [e])
	_ver(is_equal_approx(otro.current_hp, hp_o), "Sin Trueno final: al de al lado no le pasa nada")

	# --- LANZA CLAVADA: al empezar su turno, chispa a los pegados ---
	_limpiar()
	var cla: SpellData = _quieta(["tres_lanzas", "atraviesa", "lanza_clavada"])
	await _soltar(cla, punto, [e])
	_ver(e.has_meta(nodos.venablo.META_CLAVADA), "Lanza clavada: se queda en el")
	hp_o = otro.current_hp
	t.charcos.charcos_turno_enemigo(e)
	_ver(otro.current_hp < hp_o and not e.has_meta(nodos.venablo.META_CLAVADA), "Lanza clavada: chispa al pegado y se va (%.1f)" % (hp_o - otro.current_hp))
	_fin()
