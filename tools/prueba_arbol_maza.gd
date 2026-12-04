# PRUEBA (01/12): LOS ARBOLES DE LA MAZA en una pelea tactica de verdad en su sala (memoria arboles-maza). El grupo con maza
# pequeña y escudo grande; tres guardianes (normales: su barra de Mareo pide 3). Por habilidad, lo que tiene mecanica propia:
#   Golpe demoledor: el aturdido SOLO al del centro (base), Mareo por cargas, Retumbar, Temblor, Conmocion, Romper la coraza,
#                    Mazazo de gracia.
#   Rompepiernas: Paso torpe, Pierna floja, Rodilla rota / Derribado (al que ya iba Lento), Pierna rota (Cojera).
#   Aplastamiento: Escudazo que marea, Al suelo con el, Tres tiempos (maza, escudo, maza), Detras de la maza, Rebotar.
#   Culatazo: Golpe rapido, Abrirle la guardia, Mango y a otro, Señalar + Todos a una.
#   Grito de aliento: Sigo de pie, ¡A por ellos!, Sin miedo, Aqui estoy yo, Grito de guerra.
#   Muro de aliados: el Castigo (una vez por enemigo y turno), Castigo que marea, Cerrar la brecha, Capa del muro.
#   godot --headless --path . res://tools/prueba_arbol_maza.tscn
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const HAB := "res://resources/abilities/%s.tres"
const AT := StatusEffects.Id.ATURDIDO
const LE := StatusEffects.Id.LENTO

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
	var ab: AbilityData = Mejoras.montar_sin_nombre(base, (base.arbol as Array).filter(func(n): return ids.has(String(n.id)))) as AbilityData
	ab.infalible = true
	return ab


func _turno() -> Combatant:
	await _esperar_a(func() -> bool: return combat._fx == null or not combat._fx.ocupado(), 10.0)
	await _esperar_a(func() -> bool: return t.crias._deslices.is_empty(), 5.0)
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 5.0)
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 30.0):
		print("MAL: no llego un turno de los tuyos")
		return null
	var yo: Combatant = combat._player
	yo.max_energy = 1000.0
	yo.current_energy = 1000.0
	yo.salir_de_guardia()
	yo.statuses.clear()
	yo.ability_cooldowns.clear()
	return yo


# El del centro a 'seps[0]' de ti, los otros detras de el a 'seps[1]' y 'seps[2]' (limpios: sin estados, sin barras).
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
		e.reiniciar_control()
		combat._gauge[e] = combat.UMBRAL * 0.5
	await _esperar(3)


func _lanzar(ab: AbilityData, punto: Vector2) -> void:
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([punto.x, punto.y])
	combat.habilidades._usar_habilidad(ab, true)


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_arbol_maza", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		pj.equipped_main = load("res://resources/weapons/maza_peq.tres")
		pj.equipped_off = load("res://resources/shields/escudo_grande.tres")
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
	await _demoledor()
	await _rompepiernas()
	await _aplastamiento()
	await _culatazo()
	await _grito()
	await _muro()
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


# EL GOLPE DEMOLEDOR. Con Onda ancha (55) los dos de detras caen dentro.
func _demoledor() -> void:
	print("--- GOLPE DEMOLEDOR")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	var pegado: float = 2.0
	await _colocar(yo, [8.0, 8.0 + t.radio_pisa(es[0]) * 2.0 + pegado, 8.0 + t.radio_pisa(es[0]) * 4.0 + pegado * 2.0])
	# BASE: aturdido seguro... solo al del centro. Y Retumbar, Conmocion, Romper la coraza, Mazazo de gracia.
	var ab: AbilityData = _montar("golpe_demoledor", ["onda_ancha", "conmocion", "romper_la_coraza_b", "mazazo_de_gracia"])
	ab.efectos_prob_de = {AT: 10.0}
	ab.gracia = 10.0   # (que se vea de sobra frente al de al lado)
	ab.retumbar = 0.10   # (Retumbar es de la otra rama: se prueba aqui a mano)
	var g1: float = float(combat._gauge[es[1]])
	var hp0: float = es[0].current_hp
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].has_status(AT), "el del centro, Aturdido")
	_ver(not es[1].has_status(AT), "el de alrededor, no (base: solo el centro)")
	_ver(es[0].has_status(StatusEffects.Id.VULNERABLE), "Romper la coraza: el del centro, Vulnerable")
	_ver(float(combat._gauge[es[1]]) < g1, "Retumbar: el de al lado pierde barra")
	_ver(hp0 - es[0].current_hp > 2.0 * (hp0 - es[1].current_hp), "Mazazo de gracia: al que cae, mucho mas daño (%.0f)" % (hp0 - es[0].current_hp))
	# CONMOCION: al pasarsele el aturdido, Lento.
	es[0].tick_statuses()
	_ver(not es[0].has_status(AT) and es[0].has_status(LE), "Conmocion: al despertar, Lento")
	# MAREO POR CARGAS (sin aturdir: prob 0) y TEMBLOR (los de alrededor, Lento) y ECO DEL MAREO
	yo = await _turno()
	await _colocar(yo, [8.0, 8.0 + t.radio_pisa(es[0]) * 2.0 + pegado, 300.0])
	var ab2: AbilityData = _montar("golpe_demoledor", ["mareo_por_cargas", "eco_del_mareo"])
	ab2.efectos = []   # (sin tirada de aturdido: con el de la maza, una de cada ocho llenaria la barra)
	ab2.forma_radio = 55.0
	ab2.lento_secundarios = 10.0
	# SEMILLA FIJA: ninguna probabilidad de estado pasa del 95 % (techo), asi que sin esto el Lento fallaba 1 de cada 20
	# (banco a47f28da). Lo que se prueba es que el Temblor lo pone, no la tirada.
	seed(4)
	_lanzar(ab2, t.pies_de(es[0]))
	_ver(es[0].cargas_control(AT) == 1, "Mareo por cargas: el del centro, 1 de 3 (%d)" % es[0].cargas_control(AT))
	_ver(es[1].cargas_control(AT) == 1, "Eco del mareo: el de alrededor, 1 (%d)" % es[1].cargas_control(AT))
	_ver(es[1].has_status(LE), "Temblor: el de alrededor, Lento")


# EL ROMPEPIERNAS.
func _rompepiernas() -> void:
	print("--- ROMPEPIERNAS")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	# el del centro aun no iba Lento: Paso torpe y Pierna floja; Cojera siempre
	var ab: AbilityData = _montar("rompepiernas", ["pierna_segura", "paso_torpe", "pierna_rota"])
	ab.efectos_prob_de = {LE: 10.0}
	ab.mareo_si_lento = 1
	# (02/12) el Lento no entra seguro (StatusEffects.PROB_TECHO 0,95): fallo 1 de ~20 en las rapidas. Se reintenta hasta que
	# entre; cada intento le mete su carga de Cojera.
	var g0: float = float(combat._gauge[es[0]])
	_lanzar(ab, t.pies_de(es[0]))
	var intentos: int = 1
	while not es[0].has_status(LE) and intentos < 8:
		g0 = float(combat._gauge[es[0]])
		_lanzar(ab, t.pies_de(es[0]))
		intentos += 1
	_ver(es[0].has_status(LE), "le deja Lento (%d intentos)" % intentos)
	_ver(float(combat._gauge[es[0]]) < g0, "Paso torpe: al quedarse Lento, pierde barra")
	_ver(es[0].cargas_control(AT) == 1, "Pierna floja: 1 de Mareo")
	_ver(es[0].stacks_de(StatusEffects.Id.COJERA) == intentos, "Pierna rota: una carga de Cojera por golpe")
	# ya iba Lento: Derribado (y Rodilla rota)
	yo = await _turno()
	await _colocar(yo, [8.0, 300.0, 400.0])
	es[0].apply_status(LE)
	var ab2: AbilityData = _montar("rompepiernas", ["barrido_ancho", "rodilla_rota", "derribado", "pierna_rota"])
	var g1: float = float(combat._gauge[es[0]])
	_lanzar(ab2, t.pies_de(es[0]))
	_ver(es[0].has_status(StatusEffects.Id.DERRIBADO), "Derribado: al que ya iba Lento")
	combat.control_golpe._cortar_por_control()
	_ver(float(combat._gauge[es[0]]) <= g1 - combat.UMBRAL * 0.45, "y cae con media barra menos (%.0f -> %.0f)" % [g1, float(combat._gauge[es[0]])])
	_ver(t.ataque_enemigo.por_la_espalda(yo, es[0]), "derribado, todo le entra por la espalda")
	var tick: Dictionary = es[0].tick_statuses()
	_ver(not bool(tick.stunned) and not es[0].has_status(StatusEffects.Id.DERRIBADO), "se levanta al llegarle el turno (y juega)")


# EL APLASTAMIENTO (maza y escudo).
func _aplastamiento() -> void:
	print("--- APLASTAMIENTO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab: AbilityData = _montar("aplastamiento", ["escudazo_que_marea", "al_suelo_con_el", "tres_tiempos_a"])
	ab.efectos = []   # (sin el aturdido del final, que con el aturdir de la maza llenaria la barra)
	_ver(ab.golpes_max == 3 and not ab.golpe_es_de_escudo(0) and ab.golpe_es_de_escudo(1) and not ab.golpe_es_de_escudo(2),
		"Tres tiempos: maza, escudo, maza")
	es[0].apply_status(LE)
	_lanzar(ab, t.pies_de(es[0]))
	_ver(es[0].cargas_control(AT) == 2, "Escudazo que marea: 2 de Mareo (%d)" % es[0].cargas_control(AT))
	_ver(es[0].has_status(StatusEffects.Id.DERRIBADO), "Al suelo con el: al que ya iba Lento, Derribado")
	# DETRAS DE LA MAZA y REBOTAR: cubierto, los pegados con capa; al que te pega y se lo paras, menos barra
	yo = await _turno()
	await _colocar(yo, [8.0, 300.0, 400.0])
	var otro: Combatant = _otro(yo)
	t._colocar(otro, t.cuerpo_de(otro), t.pos_de(yo) + Vector2(0, t.radio_pisa(yo) * 2.0 + 2.0))
	await _esperar(3)
	var ab2: AbilityData = _montar("aplastamiento", ["escudo_pesado", "detras_de_la_maza", "rebotar_el_golpe"])
	_lanzar(ab2, t.pies_de(es[0]))
	_ver(is_equal_approx(otro.fac_capa_lado, 0.15), "Detras de la maza: el pegado con capa del 15 %% (%.2f)" % otro.fac_capa_lado)
	_ver(yo.rebota_cubierto > 0.0, "Rebotar el golpe: queda puesto mientras estas cubierto")
	var g: float = float(combat._gauge[es[0]])
	combat.enemigos.defensa_jugador.al_parar(es[0], yo, 10.0, true)
	_ver(float(combat._gauge[es[0]]) < g, "al parar un golpe, el que pega pierde barra")


# EL CULATAZO.
func _culatazo() -> void:
	print("--- CULATAZO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab: AbilityData = _montar("culatazo", ["golpe_rapido", "mango_y_cabeza", "abrirle_la_guardia_a", "mango_y_a_otro"])
	ab.efectos_prob_de = {AT: 10.0}
	var gy: float = float(combat._gauge.get(yo, 0.0))
	_lanzar(ab, t.pies_de(es[0]))
	_ver(float(combat._gauge.get(yo, 0.0)) > gy, "Golpe rapido: avanzas en tu barra")
	_ver(es[0].has_meta(&"guardia_abierta"), "Abrirle la guardia: le queda abierta")
	_ver(int(yo.ability_cooldowns.get(ab, 0)) == 0, "Mango y a otro: si aturde, la espera vuelve a 0")
	# (02/12) un compañero DE VERDAD: con _aliados[1] fijo, si el turno le tocaba a el se la abria y se la "gastaba" el mismo
	var r: Dictionary = StatsMath.resolve_attack(_otro(yo), es[0])
	_ver(not es[0].has_meta(&"guardia_abierta"), "el golpe de un compañero la gasta")
	# SEÑALAR + TODOS A UNA
	yo = await _turno()
	await _colocar(yo, [8.0, 300.0, 400.0])
	var ab2: AbilityData = _montar("culatazo", ["mango_que_marea", "senalar", "senal_larga", "todos_a_una"])
	ab2.efectos = []
	_lanzar(ab2, t.pies_de(es[0]))
	_ver(es[0].cargas_control(AT) == 1, "Mango que marea: 1 de Mareo")
	# (02/12) ningun estado entra seguro (StatusEffects.PROB_TECHO 0,95, y el Minotauro resiste algo): fallaba 1 de
	# cada ~20 en el banco 5744b609. Se reintenta hasta que entre, como en prueba_mut_miconido.
	var mk = es[0].get_status(StatusEffects.Id.MARCA)
	var intentos: int = 1
	while mk == null and intentos < 8:
		_lanzar(ab2, t.pies_de(es[0]))
		mk = es[0].get_status(StatusEffects.Id.MARCA)
		intentos += 1
	_ver(mk != null and mk.turns >= 3, "Señalar + Señal larga: Marcado 3 turnos (%d intentos)" % intentos)
	_ver(is_equal_approx(StatsMath.marca_crit_de(es[0]), 0.10), "Todos a una: +10 %% de critico contra el")


# EL GRITO DE ALIENTO.
func _grito() -> void:
	print("--- GRITO DE ALIENTO")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [300.0, 350.0, 400.0])
	var otro: Combatant = _otro(yo)
	t._colocar(otro, t.cuerpo_de(otro), t.pos_de(yo) + Vector2(0, 30))
	await _esperar(3)
	otro.current_hp = otro.max_hp * 0.4
	otro.reiniciar_control()
	otro.sumar_cargas_control(StatusEffects.Id.MIEDO, otro.umbral_control(StatusEffects.Id.MIEDO))
	var go: float = float(combat._gauge.get(otro, 0.0))
	var ab: AbilityData = _montar("grito_de_aliento", ["sigo_de_pie", "sin_miedo", "aqui_estoy_yo_b", "no_estais_solos"])
	ab.grito_barra = 0.10
	ab.grito_guerra = 0.10
	_lanzar(ab, t.pies_de(yo))
	_ver(otro.current_hp > otro.max_hp * 0.49, "Sigo de pie + No estais solos: cura doble al que va mal (%.0f %%)" % (otro.current_hp / otro.max_hp * 100.0))
	_ver(not otro.has_status(StatusEffects.Id.MIEDO) and otro.es_inmune(StatusEffects.Id.MIEDO), "Sin miedo: se lo quita y no le entra")
	_ver(float(combat._gauge.get(otro, 0.0)) > go, "¡A por ellos!: avanza en su barra")
	_ver(yo.aggro_extra_turnos == AbilityData.GRITO_AGGRO_TURNOS and yo.aggro_extra == 2.0, "Aqui estoy yo: te eligen x2 dos turnos")
	_ver(is_equal_approx(yo.aturdir_de_estados(), 0.10), "Grito de guerra: +10 %% de aturdir con la Fortaleza")


# EL MURO DE ALIADOS.
func _muro() -> void:
	print("--- MURO DE ALIADOS")
	var yo: Combatant = await _turno()
	if yo == null:
		return
	await _colocar(yo, [300.0, 350.0, 400.0])
	var otro: Combatant = _otro(yo)
	t._colocar(otro, t.cuerpo_de(otro), t.pos_de(yo) + Vector2(0, 30))
	await _esperar(3)
	var ab: AbilityData = _montar("muro_de_aliados", ["castigo_muro", "castigo_que_marea", "capa_del_muro"])
	ab.muro_brecha = 0.10
	_lanzar(ab, t.pies_de(yo))
	var b = otro.get_status(StatusEffects.Id.BALUARTE)
	_ver(b != null and float(b.extra("muro_castigo", 0.0)) > 0.0, "el protegido lleva el Castigo dentro de su Baluarte")
	_ver(otro.fac_capas_golpe(false) < 0.95, "Capa del muro: una capa de bloqueo")
	var hp: float = es[0].current_hp
	combat.enemigos.defensa_jugador._muro_al_encajar(es[0], otro)
	_ver(es[0].current_hp < hp, "Castigo: el que le pega se come un mazazo")
	_ver(es[0].cargas_control(AT) == 1, "Castigo que marea: 1 de Mareo")
	var hp2: float = es[0].current_hp
	combat.enemigos.defensa_jugador._muro_al_encajar(es[0], otro)
	_ver(is_equal_approx(es[0].current_hp, hp2), "una vez por enemigo y turno")
	var hp_yo: float = es[1].current_hp
	combat.enemigos.defensa_jugador._muro_al_encajar(es[1], yo)
	_ver(is_equal_approx(es[1].current_hp, hp_yo), "al que te pega a ti, no (sin Castigo para todos)")
	otro.current_hp = otro.max_hp * 0.2
	combat.enemigos.defensa_jugador._muro_al_encajar(es[2], otro)
	_ver(otro.current_hp > otro.max_hp * 0.25, "Cerrar la brecha: bajo el 30 %, se cura")


# Uno de los tuyos que NO es el que tiene el turno.
func _otro(yo: Combatant) -> Combatant:
	for al in combat._aliados:
		if al != yo and al.is_alive():
			return al
	return null


func _log() -> String:
	return "\n".join(combat._log_lines.map(func(x): return str(x)))
