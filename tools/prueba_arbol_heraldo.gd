# PRUEBA (13/12): HERALDO DEL VACIO (mitica; memoria arboles-magia-manto-vacio). Su arbol, sus textos y sus nodos en una pelea
# de verdad, que echado en el MAPA conserva el arbol, y que lo que se ve (corona, suelo, golpes) LLEGA al jugador.
#   godot --headless --path . res://tools/prueba_arbol_heraldo.tscn
extends "res://tools/arbol_magia_comun.gd"

const _H = preload("res://scripts/ui/magia/nodos_heraldo.gd")
const _THer = preload("res://scripts/core/combatant/herida_vacio.gd")
const _TArbol = preload("res://scripts/ui/magia/arbol_guardado.gd")
const _AV = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const RUTA := "res://resources/spells/manto_prismatico.tres"
const VACIO := Elementos.Elemento.VACIO
const A := ["el_elegido", "vacio_que_roe_a"]
const B := ["el_sequito", "velocidad"]


func _correr() -> void:
	_fichas(RUTA, 27)
	var base: SpellData = _montar(RUTA, [])
	_ver(base.nombre == "Heraldo del Vacío" and is_equal_approx(base.imbue_pct, 0.35) and base.imbue_usos == 20 and base.elemento_imbuido() == VACIO
		and base.frases.size() == 4 and is_equal_approx(base.radio_imbuir(), 80.0) and not base.imbue_prisma, "De base: 35 %, 20 golpes, Vacío, a todos")
	var el: SpellData = _montar(RUTA, ["el_elegido"])
	_ver(el.radio_imbuir() == 0.0 and el.frases.size() == 3 and el.imbue_usos == 30 and el.imbue_pct * el.filo_mult >= 0.499 and not el.es_de_grupo(),
		"El elegido: a uno, 3 frases, 30 golpes, %.1f %%" % (el.imbue_pct * el.filo_mult * 100.0))
	var seq: SpellData = _montar(RUTA, B)
	_ver(seq.radio_imbuir() == 128.0 and seq.imbue_usos == 24 and is_equal_approx(seq.imbue_spd_mult, 1.2) and seq.es_de_grupo(), "El séquito: 4 casillas, 24 golpes, +20 %")
	print("--- BASE:\n%s" % base.descripcion_mecanica())
	print("--- A:\n%s" % _montar(RUTA, A + ["lo_arrancado_es_tuyo", "escudo_del_vacio_a"]).descripcion_mecanica())
	print("--- A2:\n%s" % _montar(RUTA, A + ["ensanarse", "heraldo_despierta_a"]).descripcion_mecanica())
	print("--- B:\n%s" % _montar(RUTA, B + ["la_grieta_crece", "se_lo_traga_b"]).descripcion_mecanica())
	print("--- B2:\n%s" % _montar(RUTA, B + ["nadie_se_queda_atras", "se_lo_traga_b"]).descripcion_mecanica())
	for n in base.arbol:
		if not String(n.id).begins_with("linea"):
			print("  [%s] %s" % [n.nombre, " / ".join(preload("res://scripts/ui/arbol/texto_nodo_magia.gd").texto(base, _montar(RUTA, _previos(base, n)), _montar(RUTA, _previos(base, n) + [String(n.id)]), n))])
	# EL DISFRAZ DEL SUELO: ida y vuelta
	var c0 := Combatant.new("X", 1, Abilities.new(), 100.0, 0.0, 0.0, 0.0)
	_ver(_AV.disfrazar(SueloRoto.Tipo.GIRO, c0, CombatFX.Estilo.MOLINETE, 2) == SueloRoto.Tipo.GIRO, "Sin Vacío, el suelo de siempre")
	c0.aplicar_imbue(VACIO, 0.3, 5, true)
	var l: Dictionary = _AV.leer(_AV.disfrazar(SueloRoto.Tipo.GIRO, c0, CombatFX.Estilo.MOLINETE, 3))
	_ver(int(l["tipo"]) == SueloRoto.Tipo.GIRO and int(l["arma"]) == _AV.Arma.FILO and int(l["veces"]) == 3, "Con el Vacío: %s" % l)
	if not await _abrir("prueba_arbol_heraldo", 3):
		_fin()
		return
	await _en_pelea()
	_fin()


func _previos(base: SpellData, n: Resource) -> Array:
	var out: Array = []
	var act = n
	while act != null and not act.padres.is_empty():
		var id: String = String(act.padres[0])
		out.push_front(id)
		act = null
		for x in base.arbol:
			if String(x.id) == id:
				act = x
	return out


func _poner(ids: Array, q: Combatant = null) -> SpellData:
	q = quien if q == null else q
	var sp: SpellData = _montar(RUTA, ids)
	q.aplicar_imbue(sp.elemento_imbuido(), sp.imbue_pct * sp.filo_mult, sp.imbue_usos, true, sp.imbue_estado, sp.imbue_prob,
		sp.imbue_intensidad, 0.0, false, sp.imbue_spd_mult)
	combat.magia.nodos_magia.filos.al_poner(sp, q)
	return sp


# Un golpe de arma: 'd' de daño con 'parte' de Vacío, por donde va de verdad.
func _pega(q: Combatant, v: Combatant, d: float, parte: float) -> void:
	v.take_damage(d)
	combat.efectos._fx_golpe(q, v, d, false, false, VACIO, CombatFX.Estilo.ESPADA_TAJO)
	combat.efectos.verdadero.de_golpe(q, v, d, false, 0.0, parte)
	combat.magia.nodos_magia.filos.tras_golpe(q, v, {"dmg_imbue": d * parte, "dmg": d})


func _sano(c: Combatant) -> void:
	_THer.fijar(c, 0.0)
	c.current_hp = c.max_hp


func _en_pelea() -> void:
	var e: Combatant = enes[0]
	_colocar(quien, centro + Vector2(-100, 0))
	_colocar(e, centro + Vector2(-70, 0))
	_colocar(enes[1], centro + Vector2(-60, 40))
	await _esperar(3)
	combat._player = quien
	for x in enes:
		x.invulnerable = false
		x.inmune_estados = []
		x.elemento = Elementos.Elemento.NINGUNO
		x.max_hp = 1000.0
		x.current_hp = 1000.0
	# LA HERIDA, de la parte de Vacío y no del golpe entero
	_poner([])
	_pega(quien, e, 100.0, 0.4)
	_ver(absf(e.herida - 100.0 * 0.4 * _THer.PARTE / 1000.0) < 0.0005, "La herida sale de la parte de Vacío: %.4f (0,0120)" % e.herida)
	_ver(ImbueVisual.es_heraldo(ImbueVisual.de_combatiente(quien)), "Se ve de Heraldo (corona y capa)")
	# ENSAÑARSE
	_sano(e)
	_poner(A + ["ensanarse"])
	var pasos: Array = []
	for k in 7:
		var antes: float = e.herida
		_pega(quien, e, 100.0, 0.4)
		pasos.append(snappedf((e.herida - antes) / 0.012, 0.01))
	_ver(is_equal_approx(pasos[1], 1.2) and is_equal_approx(pasos[6], 2.0), "Ensañarse sube hasta el doble: %s" % [pasos])
	_pega(quien, enes[1], 100.0, 0.4)
	_ver(absf(enes[1].herida - 0.012) < 0.0005, "y con otro vuelve a empezar (%.4f)" % enes[1].herida)
	# LO ARRANCADO ES TUYO
	for x in enes:
		_sano(x)
	quien.runa_escudo_agua = 0.0
	_poner(A + ["lo_arrancado_es_tuyo"])
	_pega(quien, e, 200.0, 0.5)
	_ver(absf(quien.runa_escudo_agua - e.herida * quien.max_hp) < 0.5 and quien.runa_escudo_agua > 0.0, "Lo arrancado: escudo %.1f por %.1f %% de herida" % [quien.runa_escudo_agua, e.herida * 100.0])
	for k in 30:
		_sano(e)
		_pega(quien, e, 500.0, 1.0)
	_ver(absf(quien.runa_escudo_agua - quien.max_hp * 0.3) < 0.5, "con su tope del 30 %% (%.1f de %.1f)" % [quien.runa_escudo_agua, quien.max_hp])
	# ESCUDO DEL VACIO: lo que para, hiere
	_sano(e)
	quien.runa_escudo_agua = 0.0
	_poner(A + ["lo_arrancado_es_tuyo", "escudo_del_vacio_a"])
	_ver(absf(quien.runa_escudo_agua - quien.max_hp * 0.4) < 0.5, "Escudo del Vacío del 40 %%: %.1f" % quien.runa_escudo_agua)
	var d_e: float = combat.enemigos._Mantos.antes_de_encajar(quien, 20.0, Elementos.Elemento.NINGUNO)
	quien.take_damage(d_e)
	combat.enemigos._Mantos.al_encajar(combat, e, quien, d_e)
	_ver(absf(e.herida - 20.0 * _THer.PARTE / 1000.0) < 0.0005, "lo que para le hiere: %.4f" % e.herida)
	quien.runa_escudo_agua = 1.0
	d_e = combat.enemigos._Mantos.antes_de_encajar(quien, 5.0, Elementos.Elemento.NINGUNO)
	quien.take_damage(d_e)
	combat.enemigos._Mantos.al_encajar(combat, e, quien, d_e)
	_ver(not quien.has_meta(&"escudo_manto"), "y al romperse no deja nada raro")
	quien.current_hp = quien.max_hp
	# EL HERALDO DESPIERTA
	_sano(e)
	var sp: SpellData = _poner(A + ["ensanarse", "heraldo_despierta_a"])
	var pct0: float = quien.imbue_pct
	var corona: Array = []
	for k in 9:
		combat.magia.textos_magia._gastar_imbue()
		corona.append([quien.heraldo_corona, snappedf(quien.imbue_pct / pct0, 0.01)])
	_ver(corona[4][0] == 5 and corona[5][0] == 10 and corona[5][1] == 2.0 and corona[6][0] == 9 and corona[7] == [0, 1.0] and corona[8][0] == 1,
		"Despierta al 6.º, dos ataques al doble y vuelta a empezar: %s" % [corona])
	_ver(sp.heraldo_esquirlas == 6, "6 esquirlas")
	# VIAJA: la corona y la imbuicion en la instantanea
	quien.heraldo_corona = 4
	var fila: Array = combat.espejo.instantanea_red._valores([quien], true)[0]
	var espejo := Combatant.new("Y", 1, Abilities.new(), 100.0, 0.0, 0.0, 0.0)
	combat.espejo.volcado_red._volcar([espejo], [fila])
	_ver(ImbueVisual.corona(ImbueVisual.de_combatiente(espejo)) == 4 and ImbueVisual.es_heraldo(ImbueVisual.de_combatiente(espejo)), "La corona llega al jugador")
	# SE LO TRAGA
	for x in enes:
		_sano(x)
	_poner(B + ["nadie_se_queda_atras", "se_lo_traga_b"])
	_THer.fijar(e, 0.10)
	e.current_hp = 150.0
	_pega(quien, e, 1.0, 0.4)
	_ver(e.is_alive(), "Se lo traga: con 149 de vida y 10 %% de herida, no")
	e.current_hp = 101.0
	e.es_jefe = true
	_pega(quien, e, 2.0, 0.4)
	_ver(e.is_alive(), "a un jefe, tampoco")
	e.es_jefe = false
	quien.current_hp = quien.max_hp * 0.5
	var vida: float = quien.current_hp
	_pega(quien, e, 1.0, 0.4)
	_ver(not e.is_alive() and combat.final_pelea._caidos_de_rebote.has(e), "por debajo de su herida, sí")
	# NADIE SE QUEDA ATRAS: al rematarlo
	combat.final_pelea._caidos_de_rebote.clear()
	combat.muertes._morir_enemigo(e)
	_ver(absf(quien.current_hp - vida - quien.max_hp * e.herida) < 0.5, "Nadie se queda atrás: se cura %.1f (%.1f %% de herida)" % [quien.current_hp - vida, e.herida * 100.0])
	# LA GRIETA CRECE
	var o: Combatant = enes[1]
	for x in [enes[1], enes[2]]:
		_sano(x)
	_poner(B + ["la_grieta_crece"])
	_THer.fijar(enes[2], 0.2)
	for k in 7:
		_pega(quien, o, 1.0, 0.4)
	var v2: float = enes[2].current_hp
	_ver(v2 == enes[2].max_hp, "La grieta crece: a los 7 golpes, nada")
	_pega(quien, o, 1.0, 0.4)
	_ver(enes[2].current_hp < v2, "al 8.º, un gusano muerde al más herido: %.1f" % (v2 - enes[2].current_hp))
	# ECHADO EN EL MAPA conserva su arbol
	var pj: PersonajeData = Game.party[0]
	var m: SpellData = _montar(RUTA, A + ["lo_arrancado_es_tuyo", "escudo_del_vacio_a"])
	Game.estados_mapa.imbuir_desde_mapa(m, pj, "X")
	_ver(pj.imbue.has("arbol") and is_equal_approx(float(pj.imbue["pct"]), m.imbue_pct * m.filo_mult), "En el mapa se apunta su árbol y su %% (%.2f)" % float(pj.imbue["pct"]))
	quien.remove_meta(&"filo_magia")
	quien.runa_escudo_agua = 0.0
	Game.estados_mapa.restaurar_imbue_de_ficha(quien, pj)
	_TArbol.enganchar(combat, quien)
	_ver(quien.has_meta(&"filo_magia") and absf(quien.runa_escudo_agua - quien.max_hp * 0.4) < 0.5, "y al abrir la pelea lo estrena (escudo %.1f)" % quien.runa_escudo_agua)
	_ver(ImbueVisual.es_heraldo(ImbueVisual.de_ficha(pj)), "y en el mapa se ve de Heraldo")
	# LANZADO EN LA PELEA, a todos los de alrededor: un solo lanzamiento
	await _esperar(30)
