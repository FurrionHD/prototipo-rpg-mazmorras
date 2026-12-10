# PRUEBA (30/11): LOS ESCUDOS en una pelea tactica de verdad en su sala. Cada uno con su escudo desde el principio (el lider
# la rodela, los compañeros el normal y el grande) y su arbol del boton Defender: el BLOQUEO EN CAPAS (lo que llega al
# combatiente), las FACULTADES de Defender (al ponerse en guardia y al parar un golpe) y el arbol del GOLPE DE ESCUDO
# (Guardia solida = capa por tamaño, Golpe doble, Guardia que recupera, Aturdir seguro).
#   godot --headless --path . res://tools/prueba_arbol_escudo.tscn
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
const HAB := "res://resources/abilities/%s.tres"
const ESCUDOS := ["escudo_pequeno", "escudo_normal", "escudo_grande"]
const GOLPE := ["golpe_escudo_pequeno", "golpe_escudo_normal", "golpe_escudo_grande"]

var sala
var combat: Node = null
var t = null
var es: Array = []
var lado := Vector2.LEFT
var centro := Vector2.ZERO
var _mal := 0


func _ready() -> void:
	StatusEffects.techo = 1.0   # sin el techo del 95 %: con el, un estado de cada 20 no entraba y fallaba la prueba
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _esperar_a(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > tope_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _montar(hab: String, ids: Array) -> AbilityData:
	var base: AbilityData = load(HAB % hab)
	return Mejoras.montar_sin_nombre(base, (base.arbol as Array).filter(func(n): return ids.has(String(n.id)))) as AbilityData


func _turno() -> Combatant:
	await _esperar_a(func() -> bool: return combat._fx == null or not combat._fx.ocupado(), 10.0)
	await _esperar_a(func() -> bool: return t.crias._deslices.is_empty(), 5.0)
	# (los empujones van con retraso: uno del caso anterior moveria a un enemigo ya recolocado)
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 5.0)
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 30.0):
		print("MAL: no llego un turno de los tuyos")
		return null
	var yo: Combatant = combat._player
	yo.max_energy = 1000.0
	yo.current_energy = 1000.0
	yo.salir_de_guardia()
	yo.statuses.clear()
	yo.extra_siguiente = 0.0
	yo.bloqueo_extra = 0.0
	return yo


func _colocar(yo: Combatant, seps: Array) -> void:
	t._colocar(yo, t.cuerpo_de(yo), centro - Vector2(0, PoseJugador.PIES_BAJO_NODO))
	for i in 3:
		var e: Combatant = es[i]
		var pe: Vector2 = centro + lado * (t.radio_pisa(yo) + t.radio_pisa(e) + float(seps[i]))
		t._colocar(e, t.cuerpo_de(e), pe - (t.pies_de(e) - t.pos_de(e)))
		if not e.is_alive():
			continue
		e.statuses.clear()
		e.current_hp = e.max_hp
		e.reiniciar_control()   # (las barras de control: los casos de antes ya le han aturdido)
	await _esperar(3)


func _lanzar(ab: AbilityData, punto: Vector2) -> void:
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([punto.x, punto.y])
	combat.habilidades._usar_habilidad(ab, true)


func _tam(c: Combatant) -> int:
	return c.fac_escudo_tipo - BasicoArbol.ESCUDO_TIPO


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_arbol_escudo", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	# Cada uno con su escudo y su arbol del boton Defender (la principal de cada tamaño a rango 2 y una comun).
	var arboles := [
		{"elec": ["parada_respuesta", "atar_hoja"], "fac": {"parada_respuesta": 1, "atar_hoja": 1}},
		{"elec": ["cargas_anulan", "recobrar"], "fac": {"cargas_anulan": 1, "recobrar": 1}},
		{"elec": ["castigo", "plantado"], "fac": {"castigo": 1, "plantado": 1}},
	]
	var pjs: Array = [Game.grupo.lider()] + Game.grupo.companeros()
	for i in pjs.size():
		var pj: PersonajeData = pjs[i]
		var k: int = i % 3
		pj.equipped_main = load("res://resources/weapons/espada_corta.tres")
		pj.equipped_off = load("res://resources/shields/%s.tres" % ESCUDOS[k])
		# sin mejoras (la partida de referencia trae algun escudo con Refuerzo, que sube su capa)
		pj.equip_meta["off"] = {"tier": 1, "rareza": 0, "mejoras": {}, "durabilidad": 1.0, "banda": 0}
		var d: Dictionary = arboles[k].duplicate(true)
		d["pasos"] = (d["elec"] as Array).size() * 3
		pj.basico_arbol[str(BasicoArbol.tipo_escudo(k))] = d
	for i in 3:
		sala.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(-220 - 40 * i, 70), {})
	await _esperar(25)
	if not (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(5)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	if combat == null or combat._enemies.size() < 3:
		print("MAL: la pelea no es tactica o no estan los tres")
		get_tree().quit(1)
		return
	t = combat.turno_mapa
	es = combat._enemies.slice(0, 3)
	for c in combat._aliados + es:
		c.max_hp = 9999999.0
		c.current_hp = 9999999.0
	centro = t._arena().rect.get_center()
	lado = Vector2.LEFT if t._en_arena(centro + Vector2(-200, 0)) else Vector2.RIGHT
	_bloqueo()
	_facultades()
	await _golpe()
	await _embestida()
	await _carne()
	await _postura()
	await _cobertura()
	await _muro()
	await _provocacion()
	# (la Escolta, la ultima: su Juramento tumba a un compañero de mentira)
	await _escolta()
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


# EL BLOQUEO EN CAPAS, como llega al combatiente: Defender 20 % y la capa de su escudo (25/30/35 % sin Refuerzo).
func _bloqueo() -> void:
	print("--- BLOQUEO EN CAPAS")
	var esperado := [0.40, 0.44, 0.48]
	for c in combat._aliados:
		var k: int = _tam(c)
		_ver(k >= 0 and absf(c.defend_block - float(esperado[k])) < 0.001,
			"%s con %s: bloquea %d %% al defender" % [c.nombre, ESCUDOS[k], roundi(c.defend_block * 100.0)])
		_ver(absf(c.capa_escudo_nodo() - float(ShieldData.CAPA_NODO[k])) < 0.001, "y la capa de sus nodos, %d %%" % roundi(c.capa_escudo_nodo() * 100.0))


# LAS FACULTADES DEL BOTON DEFENDER: llegan a la pelea, al defender y al parar.
func _facultades() -> void:
	print("--- FACULTADES DEL BOTON DEFENDER")
	var e: Combatant = es[0]
	for c in combat._aliados:
		var k: int = _tam(c)
		_ver(not c.fac_escudo.is_empty(), "%s lleva las facultades de su escudo (%s)" % [c.nombre, str(c.fac_escudo.keys())])
		var en0: float = c.current_energy
		combat.acciones._facultades_al_defender(c)
		_ver(c.defiende_boton, "al defender con el boton, queda marcado")
		match k:
			0:
				var hp_e: float = e.current_hp
				combat.enemigos.defensa_jugador.al_parar(e, c, 100.0, true)
				_ver(c.extra_siguiente > 0.0, "Parada y respuesta: su siguiente ataque, +%d %%" % roundi(c.extra_siguiente * 100.0))
				for _i in 4:
					combat.enemigos.defensa_jugador.al_parar(e, c, 100.0, true)
				_ver(c.extra_siguiente <= c.fac_e("parada_respuesta") * 3.0 + 0.0001, "y no pasa de 3 cargas")
				_ver(is_equal_approx(e.current_hp, hp_e), "el pequeño no castiga")
			1:
				_ver(c.current_energy > en0 or c.current_energy >= c.max_energy, "Recobrar: recupera energia al defender")
				_ver(c.fac_anula_lista, "Cargas que anulan: la capa espera al primer golpe")
				var f: float = c.fac_capas_golpe(true)
				_ver(f < 1.0 and not c.fac_anula_lista and c.fac_anula_espera == 3, "se la come el primer golpe y espera 3 turnos")
			2:
				var hp0: float = e.current_hp
				combat.enemigos.defensa_jugador.al_parar(e, c, 100.0, true)
				_ver(e.current_hp < hp0, "Castigo: el que le pega se come %d" % roundi(hp0 - e.current_hp))
				var hp1: float = e.current_hp
				combat.enemigos.defensa_jugador.al_parar(e, c, 100.0, true)
				_ver(is_equal_approx(e.current_hp, hp1), "una vez por enemigo y turno")
		c.fac_al_empezar_turno()
		_ver(not c.defiende_boton and c.extra_siguiente >= 0.0, "al empezar su turno, lo del boton se acaba")
		c.extra_siguiente = 0.0
	# Sin defender con el boton (p. ej. la guardia de una habilidad), las facultades no saltan.
	var c0: Combatant = combat._aliados[0]
	var hpx: float = e.current_hp
	combat.enemigos.defensa_jugador.al_parar(e, c0, 100.0, true)
	_ver(is_equal_approx(c0.extra_siguiente, 0.0) and is_equal_approx(e.current_hp, hpx), "sin el boton, nada")


# EL ARBOL DEL GOLPE DE ESCUDO, con el escudo de quien tenga el turno.
func _golpe() -> void:
	print("--- GOLPE DE ESCUDO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var k: int = _tam(yo)
	await _colocar(yo, [8.0, 14.0, 20.0])
	# GUARDIA SOLIDA (normal y grande; en el pequeño va en el 4): la capa de su tamaño en la guardia en la que te deja
	var sol: Array = ["golpe_umbo", "golpe_doble", "guardia_solida_p"] if k == 0 else ["guardia_solida_e"]
	var g: AbilityData = _montar(GOLPE[k], sol)
	g.infalible = true
	_lanzar(g, t.pies_de(es[0]))
	_ver(absf(yo.bloqueo_extra - float(ShieldData.CAPA_NODO[k])) < 0.001,
		"Guardia solida (%s): capa del %d %%" % [ESCUDOS[k], roundi(yo.bloqueo_extra * 100.0)])
	if k == 0:
		var dos: int = int(combat.habilidades._tocados_hab.get(es[0], 0))
		_ver(dos == 2, "Golpe doble: los dos golpes al mismo (%d)" % dos)
		_ver(g.efectos_por_golpe and absf(g.efectos_prob_mult - 0.5) < 0.001, "y cada uno aturde a la mitad")
	# GUARDIA QUE RECUPERA: la guardia en la que te deja devuelve energia por golpe parado, 3 veces.
	yo = await _turno()
	if yo == null:
		return
	k = _tam(yo)
	await _colocar(yo, [8.0, 14.0, 20.0])
	var rec: AbilityData = _montar(GOLPE[k], ["aturdir_seguro_e", "empujon_e", "ahora_e", "guardia_recupera_5"])
	rec.infalible = true
	_lanzar(rec, t.pies_de(es[0]))
	_ver(yo.guardia_recupera_quedan == 3, "Guardia que recupera: 3 veces")
	yo.current_energy = 0.0
	for _i in 4:
		combat.enemigos.defensa_jugador.al_parar(es[0], yo, 10.0, true)
	_ver(absf(yo.current_energy - 3.0 * 0.05 * yo.max_energy) < 0.5, "+5 %% por golpe parado, y solo 3 (%.0f)" % yo.current_energy)
	# ATURDIR SEGURO: la probabilidad final de su tamaño + 20 puntos
	var at: AbilityData = _montar(GOLPE[k], ["aturdir_seguro_e"])
	var base: float = [0.18, 0.25, 0.35][k]
	_ver(absf(at.prob_de_efecto(at.efectos[0]) - (base + 0.20)) < 0.001,
		"Aturdir seguro (%s): %d %% -> %d %%" % [ESCUDOS[k], roundi(base * 100.0), roundi(at.prob_de_efecto(at.efectos[0]) * 100.0)])


# LA EMBESTIDA: estampar contra otro (Contra la pared + Choque en cadena), Atropello (toda la linea, detras al 60 %), Llegar
# cubierto (capa de su tamaño) y Ganar la iniciativa.
func _embestida() -> void:
	print("--- EMBESTIDA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	# el segundo justo detras del primero: el empujon los estampa uno contra otro
	await _colocar(yo, [8.0, 8.0 + t.radio_pisa(es[0]) * 2.0 + 2.0, 200.0])
	var ch: AbilityData = _montar("embestida", ["contra_la_pared", "choque_en_cadena"])
	ch.infalible = true
	var choque: Dictionary = t.tirones.choque_de_tiron(es[0], yo, ch.tiron)
	_ver(choque.get("contra") == es[1], "el empujon lo estampa contra el de detras")
	# (01/12) el de detras SE PUEDE APARTAR: aqui sin esquiva ninguna, para ver el choque entero
	var penal1: float = es[1].evasion_penal
	es[1].evasion_penal = 9.0
	var hp1: float = es[1].current_hp
	var atur := false
	var x_antes: Vector2 = t.pies_de(es[0])
	for intento in 4:   # (el aturdido al techo del 95 %)
		if intento > 0:
			yo = await _turno()
			await _colocar(yo, [8.0, 8.0 + t.radio_pisa(es[0]) * 2.0 + 2.0, 200.0])
			hp1 = es[1].current_hp
		x_antes = t.pies_de(es[0])
		_lanzar(ch, t.pies_de(es[0]))
		atur = es[0].has_status(StatusEffects.Id.ATURDIDO)
		if atur:
			break
	_ver(atur, "Contra la pared: el estampado queda Aturdido")
	_ver(es[1].current_hp < hp1, "Choque en cadena: el otro se lleva el choque (%d)" % roundi(hp1 - es[1].current_hp))
	await _esperar_a(func(): return t._tirones.is_empty(), 5.0)
	# (estaban a 2 px: pegado = no se mueve; sin parar, se le meteria 18 px encima)
	var movido: float = t.pies_de(es[0]).distance_to(x_antes)
	_ver(movido < 4.0, "el empujon se para pegado al otro (se mueve %.1f de %.0f px)" % [movido, absf(ch.tiron)])
	# y SI SE APARTA: ni daño ni aturdido para el de detras, y el empujado sigue de largo (el empujon entero)
	var bonus1: float = es[1].evasion_bonus
	es[1].evasion_penal = -9.0
	es[1].evasion_bonus = 9.0   # (al techo del 65 %: varios intentos)
	var aparta := false
	for intento in 10:
		yo = await _turno()
		await _colocar(yo, [8.0, 8.0 + t.radio_pisa(es[0]) * 2.0 + 2.0, 200.0])
		hp1 = es[1].current_hp
		var x0: Vector2 = t.pies_de(es[0])
		_lanzar(ch, t.pies_de(es[0]))
		if es[1].current_hp < hp1 or es[1].has_status(StatusEffects.Id.ATURDIDO):
			continue   # no se ha apartado: otra vez
		aparta = true
		await _esperar_a(func(): return t._tirones.is_empty(), 5.0)
		var recorre: float = t.pies_de(es[0]).distance_to(x0)
		_ver(recorre > absf(ch.tiron) - 2.0, "se aparta: el empujado sigue de largo (%.1f de %.0f px)" % [recorre, absf(ch.tiron)])
		break
	_ver(aparta, "el de detras se aparta alguna vez (y entonces no se lleva nada)")
	es[1].evasion_penal = penal1
	es[1].evasion_bonus = bonus1
	# ATROPELLO: los tres en linea; el primero entero, los de detras al 60 %
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 30.0, 52.0])
	var at: AbilityData = _montar("embestida", ["arrollar", "atropello", "ganar_la_iniciativa", "llegar_cubierto_e"])
	at.infalible = true
	var hp: Array = es.map(func(e): return e.current_hp)
	var g0: float = float(combat._gauge.get(yo, 0.0))
	_lanzar(at, t.pies_de(es[0]))
	var tocados: int = 0
	for k in 3:
		if es[k].current_hp < float(hp[k]):
			tocados += 1
	_ver(tocados >= 2, "Atropello: no se para en el primero (%d tocados)" % tocados)
	_ver(absf(yo.bloqueo_extra - yo.capa_escudo_nodo()) < 0.001, "Llegar cubierto: capa del %d %%" % roundi(yo.bloqueo_extra * 100.0))
	_ver(float(combat._gauge.get(yo, 0.0)) > g0, "Ganar la iniciativa: avanza en su barra")


# LA GUARDIA DE CARNE: lo de su arbol va dentro del estado.
func _carne() -> void:
	print("--- GUARDIA DE CARNE")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 60.0, 120.0])
	var e: Combatant = es[0]
	# A: Carne que cierra, Carne de guardia, Ven a por mi, Carne viva
	_lanzar(_montar("guardia_de_carne", ["carne_que_cierra", "carne_de_guardia", "ven_a_por_mi_a", "carne_viva"]), t.pies_de(yo))
	var g = yo.get_status(StatusEffects.Id.GUARDIA_CARNE)
	_ver(g != null, "se pone la Guardia de carne")
	if g == null:
		return
	print(g.resumen(yo))
	yo.current_hp = yo.max_hp * 0.5
	var hp0: float = yo.current_hp
	combat.enemigos.defensa_jugador._carne_al_encajar(e, yo, 10.0)
	_ver(yo.current_hp > hp0, "Carne que cierra: el golpe le cura (%d)" % roundi(yo.current_hp - hp0))
	var hp1: float = yo.current_hp
	combat.enemigos.defensa_jugador._carne_al_encajar(e, yo, 10.0)
	_ver(is_equal_approx(yo.current_hp, hp1), "una vez por enemigo y turno")
	_ver(absf(yo.status_aggro_mult() - 2.0) < 0.001, "Ven a por mi: le eligen x2 (x%.2f)" % yo.status_aggro_mult())
	_ver(absf(yo.fac_capas_golpe(true) - (1.0 - yo.capa_escudo_nodo())) < 0.001, "Carne de guardia: defendiendo, la capa de su escudo")
	_ver(is_equal_approx(yo.fac_capas_golpe(false), 1.0), "y sin defender, no")
	# Lo que queda: al acabarse conserva un 25 % de la vida de mas
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	# B: Devolver, Sangre por sangre, Furia contenida no (excluye), Plantado, Aguante largo
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 60.0, 120.0])
	_lanzar(_montar("guardia_de_carne", ["devolver", "sangre_por_sangre", "plantado_en_carne_b", "aguante_largo"]), t.pies_de(yo))
	g = yo.get_status(StatusEffects.Id.GUARDIA_CARNE)
	_ver(g != null and g.turns == 5, "Aguante largo: 5 turnos (%d)" % (g.turns if g != null else 0))
	_ver(yo.carne_plantado(), "Plantado en carne: no le mueven")
	var hpe: float = e.current_hp
	var atk0: float = yo.status_atk_mult()
	for _i in 3:
		combat.enemigos.defensa_jugador._carne_al_encajar(e, yo, 100.0)
	_ver(absf((hpe - e.current_hp) - 60.0) < 0.5, "Devolver: 3 golpes de 100, se come 60 (%d)" % roundi(hpe - e.current_hp))
	_ver(absf(yo.status_atk_mult() - atk0 * 1.15) < 0.01, "Sangre por sangre: +15 %% de ataque (x%.2f)" % yo.status_atk_mult())
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	# FURIA CONTENIDA y LO QUE QUEDA: al acabarse
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 60.0, 120.0])
	_lanzar(_montar("guardia_de_carne", ["devolver", "furia_contenida"]), t.pies_de(yo))
	for _i in 3:
		combat.enemigos.defensa_jugador._carne_al_encajar(e, yo, 1.0)
	yo.extra_siguiente = 0.0
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	_ver(absf(yo.extra_siguiente - 0.24) < 0.001, "Furia contenida: 3 golpes, su siguiente ataque +24 %% (+%d %%)" % roundi(yo.extra_siguiente * 100.0))
	yo.extra_siguiente = 0.0
	yo = await _turno()
	if yo == null:
		return
	var carne: AbilityData = _montar("guardia_de_carne", ["carne_que_cierra", "lo_que_queda"])
	_lanzar(carne, t.pies_de(yo))
	yo.current_hp = yo.max_hp   # a tope con la vida doble (x2 y +3 % por nivel: habilidad_por_nivel.gd)
	var normal: float = yo.max_hp / (2.0 + 3.0 * carne.por_nivel)
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	_ver(is_equal_approx(yo.current_hp, normal), "Lo que queda: a tope, no se pasa de su vida maxima")
	yo.current_hp = normal * 0.5
	_lanzar(_montar("guardia_de_carne", ["carne_que_cierra", "lo_que_queda"]), t.pies_de(yo))
	var antes: float = yo.current_hp   # (la mitad de la doble = su 50 %)
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	_ver(yo.current_hp > antes / 2.0 + 1.0, "Lo que queda: conserva parte de la vida de mas (%d frente a %d)" % [roundi(yo.current_hp), roundi(antes / 2.0)])


# LA POSTURA DE RODELA: la contra que sube por nivel, Contra que aturde, Leer el golpe, Postura larga; Pies de duelista,
# Bailar, Capa de rodela, Postura barata.
func _postura() -> void:
	print("--- POSTURA DE RODELA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 60.0, 120.0])
	var e: Combatant = es[0]
	var a: AbilityData = _montar("postura_rodela", ["escudazo_duro", "contra_que_aturde", "leer_el_golpe_a", "postura_larga"])
	_lanzar(a, t.pies_de(yo))
	_ver(yo.en_guardia and absf(yo.guardia_contra_mult - (0.75 * 1.85 + 0.04)) < 0.001,
		"la contra: su nodo (138,75 %%) y +1 %% por nivel (x%.4f en el 5)" % yo.guardia_contra_mult)
	var atur := false
	for _i in 30:
		e.statuses.clear()
		e.reiniciar_control()
		combat.enemigos.defensa_jugador._contraatacar(e, yo)
		if e.has_status(StatusEffects.Id.ATURDIDO):
			atur = true
			break
	_ver(atur, "Contra que aturde: la respuesta puede aturdir")
	combat.enemigos.defensa_jugador.al_esquivar_en_guardia(yo, e)
	_ver(absf(yo.crit_siguiente - 0.20) < 0.001, "Leer el golpe: +20 % de critico su siguiente turno")
	yo.salir_de_guardia(true)
	_ver(yo.en_guardia, "Postura larga: al empezar su turno sigue en la postura")
	yo.salir_de_guardia(true)
	_ver(not yo.en_guardia, "y al siguiente, se acaba")
	# B
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 60.0, 120.0])
	var b: AbilityData = _montar("postura_rodela", ["pies_de_duelista", "bailar", "capa_de_rodela_b", "postura_barata"])
	_lanzar(b, t.pies_de(yo))
	_ver(absf(yo.guardia_capa - 0.24) < 0.001, "Pies de duelista: capa de esquiva del 24 %")
	_ver(absf(yo.bloqueo_extra - yo.capa_escudo_nodo()) < 0.001, "Capa de rodela: la capa de su escudo (%d %%)" % roundi(yo.bloqueo_extra * 100.0))
	yo.current_energy = 0.0
	yo.salir_de_guardia(true)
	_ver(absf(yo.current_energy - b.coste(1) * 0.5) < 0.5, "Postura barata: sin que nadie la toque, devuelve la mitad (%.0f)" % yo.current_energy)
	_lanzar(b, t.pies_de(yo))
	var g0: float = float(combat._gauge.get(yo, 0.0))
	combat.enemigos.defensa_jugador.al_esquivar_en_guardia(yo, e)
	_ver(float(combat._gauge.get(yo, 0.0)) > g0, "Bailar: cada esquiva, avanza en su barra")
	yo.current_energy = 0.0
	yo.salir_de_guardia(true)
	_ver(yo.current_energy < 0.5, "y si la han tocado, no devuelve nada")


# Los compañeros pegados a 'yo' (a 30 px), o lejos.
func _companeros(yo: Combatant, pegados: bool) -> void:
	var k := 0
	for o in combat._aliados:
		if o == yo:
			continue
		var p: Vector2 = centro - lado * (30.0 if pegados else 200.0) + Vector2(0, -30 + 30 * k)
		t._colocar(o, t.cuerpo_de(o), p - Vector2(0, PoseJugador.PIES_BAJO_NODO))
		o.statuses.clear()
		k += 1
	await _esperar(3)


# LA COBERTURA: el estado AL ABRIGO con sus cargas, Ultima carga, Filas cerradas; Juntos aguantamos, Detras de mi.
func _cobertura() -> void:
	print("--- COBERTURA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	_lanzar(_montar("cobertura", ["cargas_de_cobertura", "mas_cargas", "ultima_carga", "filas_cerradas"]), t.pies_de(yo))
	var otro: Combatant = null
	for c in combat._aliados:
		if c != yo and c.has_status(StatusEffects.Id.AL_ABRIGO):
			otro = c
	_ver(otro != null, "Al abrigo: a los compañeros de dentro")
	if otro == null:
		return
	var g = otro.get_status(StatusEffects.Id.AL_ABRIGO)
	print(g.resumen(otro))
	_ver(int(g.extra("abrigo_cargas")) == 3, "Mas cargas: 3")
	_ver(absf(float(g.extra("abrigo_capa")) - yo.capa_escudo_nodo()) < 0.001, "cada una, la capa del escudo del que cubre")
	otro.current_hp = otro.max_hp * 0.5
	var f: Array = []
	for _i in 4:
		f.append(otro.fac_capas_golpe(false))
	_ver(float(f[0]) < 1.0 and float(f[2]) < 1.0 and is_equal_approx(float(f[3]), 1.0), "tres golpes con capa y el cuarto sin")
	_ver(otro.current_hp > otro.max_hp * 0.5, "Ultima carga: al gastarla se cura")
	otro.quitar_estado(StatusEffects.Id.AL_ABRIGO)
	_ver(otro.filas_pendiente, "Filas cerradas: al acabarse, queda para ponerse en guardia")
	otro.filas_pendiente = false
	# B
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	_lanzar(_montar("cobertura", ["circulo_grande_c", "juntos_aguantamos", "detras_de_mi_b"]), t.pies_de(yo))
	var dentro: Array = combat._aliados.filter(func(c): return c.has_status(StatusEffects.Id.AL_ABRIGO))
	var n: int = mini(dentro.size() - 1, 3)
	var gb = dentro[0].get_status(StatusEffects.Id.AL_ABRIGO) if not dentro.is_empty() else null
	_ver(gb != null and absf(gb.def_mult() - 1.25 * (1.0 + 0.05 * n)) < 0.001,
		"Juntos aguantamos: %d dentro, defensa x%.3f" % [dentro.size(), gb.def_mult() if gb != null else 0.0])
	_ver(absf(yo.status_aggro_mult() - 1.5) < 0.001, "Detras de mi: a el le eligen x1,5 (x%.2f)" % yo.status_aggro_mult())


# LA ESCOLTA: Recibir por el, Guardia compartida, Cuerpo a tierra, Juramento de escolta; Mas entradas, Doble entrada.
func _escolta() -> void:
	print("--- ESCOLTA")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	var otro: Combatant = null
	for c in combat._aliados:
		if c != yo:
			otro = c
			break
	# B primero (no tumba a nadie)
	combat._hab_aliado = otro
	_lanzar(_montar("escolta", ["entrada_fuerte", "mas_entradas", "doble_entrada"]), t.pies_de(otro))
	var g = yo.get_status(StatusEffects.Id.ESCOLTA)
	_ver(g != null and yo.escoltando_a == otro, "Escolta: pegado a %s" % otro.nombre)
	if g == null:
		return
	print(g.resumen(yo))
	_ver(g.usos == 7, "Mas entradas: 7 (%d)" % g.usos)
	_ver(bool(g.extra("esc_doble", false)) and absf(float(g.extra("esc_pct")) - (0.75 * 1.7 + 0.03)) < 0.001,
		"Doble entrada; cada entrada, su nodo (127,5 %%) y +1 %% por nivel (%.4f)" % float(g.extra("esc_pct")))
	yo.quitar_estado(StatusEffects.Id.ESCOLTA)
	# A
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	otro = null
	for c in combat._aliados:
		if c != yo:
			otro = c
			break
	combat._hab_aliado = otro
	_lanzar(_montar("escolta", ["recibir_por_el", "guardia_compartida", "cuerpo_a_tierra", "juramento_de_escolta"]), t.pies_de(otro))
	_ver(yo.escoltando_a == otro, "Escolta: pegado a %s" % otro.nombre)
	combat._defendiendo[yo] = false   # (puede venir en guardia de antes: la Guardia compartida lo cambiaria)
	var hp_yo: float = yo.current_hp
	var le: float = combat.enemigos.defensa_jugador._escolta_reparte(es[0], otro, 100.0)
	_ver(absf(le - 70.0) < 0.01 and absf((hp_yo - yo.current_hp) - 30.0) < 0.01, "Recibir por el: de 100, 30 a el y 70 al escoltado")
	combat._defendiendo[yo] = true
	le = combat.enemigos.defensa_jugador._escolta_reparte(es[0], otro, 100.0)
	_ver(le < 70.0 - 0.01, "Guardia compartida: si defiende, el escoltado para con media capa (%.1f)" % le)
	combat._defendiendo[yo] = false
	otro.current_hp = otro.max_hp * 0.2
	hp_yo = yo.current_hp
	le = combat.enemigos.defensa_jugador._escolta_reparte(es[0], otro, 100.0)
	_ver(is_zero_approx(le) and absf((hp_yo - yo.current_hp) - 100.0) < 0.01, "Cuerpo a tierra: bajo el 30 %, el golpe entero a el")
	le = combat.enemigos.defensa_jugador._escolta_reparte(es[0], otro, 100.0)
	_ver(absf(le - 70.0) < 0.01, "y solo una vez")
	otro.current_hp = otro.max_hp
	combat.altas._caer_aliado(otro)
	_ver(yo.has_status(StatusEffects.Id.PROMESA_ROTA), "Juramento de escolta: si cae, la Promesa rota")


# EL MURO: Coraza alzada (cargas, gruesa, pinchos), El muro no cae; Dos protegidos, Relevo, Escudo alto, Inamovible.
func _muro() -> void:
	print("--- MURO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	var otro: Combatant = null
	for c in combat._aliados:
		if c != yo:
			otro = c
			break
	combat._hab_aliado = otro
	var muro: AbilityData = _montar("muro_guardian", ["coraza_de_muro", "coraza_gruesa", "coraza_con_pinchos", "el_muro_no_cae"])
	_lanzar(muro, t.pies_de(otro))
	var cubre: float = 1.0 - muro.por_nivel   # (11/12) cubriendo, -1 % por nivel (habilidad_por_nivel.gd)
	_ver(yo.protegiendo_a == otro and otro.protegido_por == yo, "Muro: delante de %s" % otro.nombre)
	var cor = yo.get_status(StatusEffects.Id.CORAZA_ALZADA)
	_ver(cor != null and cor.usos == 3, "Coraza de muro: 3 cargas")
	if cor != null:
		print(cor.resumen(yo))
	var e: Combatant = es[0]
	var hp_e: float = e.current_hp
	var le: float = combat.enemigos.defensa_jugador._muro_encaja(e, yo, 100.0)
	_ver(absf(le - 85.0 * cubre) < 0.01, "Coraza gruesa: de 100 le entran 85 (y lo del nivel)")
	_ver(e.current_hp < hp_e, "Coraza con pinchos: el que la gasta se pincha")
	combat.enemigos.defensa_jugador._muro_encaja(e, yo, 100.0)
	combat.enemigos.defensa_jugador._muro_encaja(e, yo, 100.0)
	_ver(not yo.has_status(StatusEffects.Id.CORAZA_ALZADA), "gastadas las 3, se va")
	yo.current_hp = 50.0
	le = combat.enemigos.defensa_jugador._muro_encaja(e, yo, 1000.0)
	_ver(absf(le - 49.0) < 0.01, "El muro no cae: el golpe que le tumbaria le deja a 1")
	le = combat.enemigos.defensa_jugador._muro_encaja(e, yo, 1000.0)
	_ver(absf(le - 1000.0 * cubre) < 0.01, "y solo una vez")
	yo.current_hp = yo.max_hp
	combat.objetivos._romper_cobertura(yo)
	# B
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [60.0, 120.0, 180.0])
	await _companeros(yo, true)
	otro = null
	for c in combat._aliados:
		if c != yo:
			otro = c
			break
	combat._hab_aliado = otro
	_lanzar(_montar("muro_guardian", ["dos_protegidos", "relevo", "escudo_alto_b", "inamovible_b"]), t.pies_de(otro))
	var cubiertos: Array = combat._aliados.filter(func(c): return c.protegido_por == yo)
	_ver(cubiertos.size() == 2, "Dos protegidos: cubre a dos (%d)" % cubiertos.size())
	_ver(yo.plantado_por_muro(), "Inamovible: mientras cubre, no le mueven")
	_ver(absf(yo.muro_capa - yo.capa_escudo_nodo()) < 0.001, "Escudo alto: la capa de su escudo mientras cubre")
	combat.objetivos._romper_cobertura(yo)
	_ver(cubiertos.all(func(c): return c.has_status(StatusEffects.Id.BALUARTE) and c.protegido_por == null),
		"Relevo: al romperse, los dos con Baluarte y libres")


# LA PROVOCACION: Castigo, Ira en el escudo, Que vengan todos, Sin escapatoria; Duelo (Retado), Entre tu y yo, Mirada de reto,
# Duelo largo.
func _provocacion() -> void:
	print("--- PROVOCACION")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [20.0, 40.0, 60.0])
	_lanzar(_montar("provocacion", ["castigo_p", "ira_en_el_escudo_a", "que_vengan_todos", "sin_escapatoria"]), t.pies_de(yo))
	_ver(yo.provocar_turnos > 0, "provoca")
	var e: Combatant = es[0]
	var hp_e: float = e.current_hp
	var g0: float = float(combat._gauge.get(e, 0.0))
	combat.enemigos.defensa_jugador._prov_al_encajar(e, yo)
	_ver(e.current_hp < hp_e, "Castigo: el que le pega se come %d" % roundi(hp_e - e.current_hp))
	_ver(float(combat._gauge.get(e, 0.0)) < g0, "Sin escapatoria: pierde barra")
	var hp1: float = e.current_hp
	combat.enemigos.defensa_jugador._prov_al_encajar(e, yo)
	_ver(is_equal_approx(e.current_hp, hp1), "el Castigo, una vez por enemigo y turno")
	_ver(absf(yo.extra_siguiente - 0.10) < 0.001, "Ira en el escudo: dos golpes, +10 %% a su siguiente ataque (+%d %%)" % roundi(yo.extra_siguiente * 100.0))
	_ver(absf(combat.objetivos._peso_aggro(yo) / (yo.aggro_base * yo.status_aggro_mult()) - 6.0) < 0.001, "Que vengan todos: le eligen x6")
	yo.extra_siguiente = 0.0
	yo.provocar_turnos = 0
	# B: el Duelo
	yo = await _turno()
	if yo == null:
		return
	await _colocar(yo, [20.0, 40.0, 60.0])
	_lanzar(_montar("provocacion", ["duelo", "entre_tu_y_yo", "mirada_de_reto", "duelo_largo"]), t.pies_de(yo))
	var retados: Array = es.filter(func(x): return x.has_status(StatusEffects.Id.RETADO))
	_ver(retados.size() == 1 and yo.provocados.size() == 1 and yo.provocados[0] == retados[0], "Duelo: a uno solo, y solo a ese provoca")
	if retados.is_empty():
		return
	var r: Combatant = retados[0]
	var rt = r.get_status(StatusEffects.Id.RETADO)
	print(rt.resumen(r))
	_ver(rt.autor == yo and rt.turns == 3 and yo.provocar_turnos == 3, "Duelo largo: 3 turnos")
	_ver(absf(r.status_atk_mult() - 0.85) < 0.001, "Mirada de reto: el retado pega un 15 % menos")
	_ver(absf(combat.pasivas_mult._mult_pasivas(yo, r) / combat.pasivas_mult._mult_pasivas(es[0] if es[0] != r else es[1], r) - 1.2) < 0.01
		or absf(combat.pasivas_mult._mult_pasivas(yo, r) - 1.2) < 0.01, "Entre tu y yo: quien le reto le pega un 20 % mas")
	yo.provocar_turnos = 0
