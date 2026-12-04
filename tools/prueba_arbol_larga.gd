# PRUEBA (27/11): LA ESPADA LARGA en una pelea tactica de verdad en su sala: el AGARRE a dos manos, la GUARDIA DEL BUEY y su
# forma (Golpe del techo), el Corte en cruz (dos golpes al mismo, Inercia), la Media espada (Atravesar), y lo de los arboles:
# Todo el peso, Grito de victoria, Desarmado, Pared, Guardia rota (¡Ahora!, Cubrir al de al lado), el Juramento del Voto
# (Baluarte a todos, Firmes), la Voz de mando (Liderazgo) y la Carga conjunta.
#   godot --headless --path . res://tools/prueba_arbol_larga.tscn
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const HAB := "res://resources/abilities/%s.tres"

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


func cerca_ok(v: float, esperado: float, que: String) -> void:
	_ver(absf(v - esperado) < 0.0001, que)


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
		e.en_guardia = false
		if e.has_meta(&"ahora"):
			e.remove_meta(&"ahora")
	await _esperar(3)


# Los compañeros lejos (o uno pegado a 'yo' si 'pegado').
func _companeros(yo: Combatant, pegado: bool = false) -> void:
	var k := 0
	for o in combat._aliados:
		if o == yo:
			continue
		var p: Vector2 = centro - lado * 160.0 + Vector2(0, -60 + 50 * k)
		if pegado and k == 0:
			p = centro - lado * 50.0
		t._colocar(o, t.cuerpo_de(o), p - Vector2(0, PoseJugador.PIES_BAJO_NODO))
		o.statuses.clear()
		k += 1
	await _esperar(3)


func _lanzar(ab: AbilityData, punto: Vector2) -> void:
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([punto.x, punto.y])
	combat.habilidades._usar_habilidad(ab, true)


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_arbol_larga", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	# todos con la espada larga A DOS MANOS (la otra mano vacia)
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		pj.equipped_main = load("res://resources/weapons/espada_larga.tres")
		pj.equipped_off = null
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
	await _agarre_y_buey()
	await _cruz_y_media()
	await _compartidas()
	await _escudo()
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


func _agarre_y_buey() -> void:
	print("--- AGARRE Y GUARDIA DEL BUEY")
	var yo: Combatant = await _turno()
	await _companeros(yo)
	await _colocar(yo, [8.0, 60.0, 120.0])
	_ver(absf(float(yo.hands[0]["motion_value"]) - 1.2) < 0.001, "a dos manos el golpe va a x1,2 (%.2f)" % float(yo.hands[0]["motion_value"]))
	_lanzar(load(HAB % "guardia_del_buey"), t.pies_de(yo))
	_ver(yo.has_status(StatusEffects.Id.GUARDIA_BUEY), "la Guardia del buey: en la postura")
	# GOLPE DEL TECHO: el Tajo pesado desde el buey, a uno, aturde (el aturdido al techo del 95 %: hasta 3 veces)
	var tajo: AbilityData = load(HAB % "tajo_pesado")
	var atur := false
	var solo_uno := true
	for intento in 3:
		if intento > 0:
			yo = await _turno()
			await _colocar(yo, [8.0, 14.0, 20.0])
			yo.apply_status(StatusEffects.Id.GUARDIA_BUEY, 3)
		else:
			await _colocar(yo, [8.0, 14.0, 20.0])
		var hp0: Array = es.map(func(e): return e.current_hp)
		_lanzar(tajo, t.pies_de(es[0]))
		# (30/11) el que pille primero la linea, sea cual sea (con el banco cargado puede no ser es[0]): uno solo, y ese aturdido
		var golpeados: Array = []
		for k in es.size():
			if es[k].current_hp < float(hp0[k]):
				golpeados.append(es[k])
		solo_uno = golpeados.size() == 1
		atur = solo_uno and (golpeados[0] as Combatant).has_status(StatusEffects.Id.ATURDIDO)
		if atur:
			break
	_ver(atur and solo_uno, "Golpe del techo: a uno solo y aturde")
	_ver(not yo.has_status(StatusEffects.Id.GUARDIA_BUEY), "y la postura se gasta")
	# (la prueba la SUELTA, sin cobrar: la espera de la ficha la mira test_espada_larga; aqui, que la copia no entra en espera)
	_ver(not yo.ability_cooldowns.keys().any(func(k): return k != null and k.has_meta(&"del_buey")),
		"la forma del buey no deja una espera suya")


func _cruz_y_media() -> void:
	print("--- CORTE EN CRUZ Y MEDIA ESPADA")
	var yo: Combatant = await _turno()
	await _colocar(yo, [8.0, 60.0, 120.0])
	var cruz: AbilityData = _montar("corte_en_cruz", ["cruz_cerrada", "herida_en_cruz", "inercia"])
	cruz.infalible = true
	_lanzar(cruz, t.pies_de(es[0]))
	var dos: int = int(combat.habilidades._tocados_hab.get(es[0], 0))
	_ver(dos == 2, "Corte en cruz: los dos tajos al mismo (%d)" % dos)
	_ver(yo.extra_siguiente > 0.0, "Inercia: su siguiente ataque, +%d %%" % roundi(yo.extra_siguiente * 100.0))
	# ATRAVESAR: el primero y el siguiente de la linea; el tercero, no.
	yo = await _turno()
	await _colocar(yo, [8.0, 20.0, 300.0])
	var media: AbilityData = _montar("media_espada", ["punta_certera", "atravesar_m"])
	media.infalible = true
	var hp: Array = es.map(func(e): return e.current_hp)
	_lanzar(media, t.pies_de(es[0]))
	_ver(es[0].current_hp < hp[0] and es[1].current_hp < hp[1] and is_equal_approx(es[2].current_hp, hp[2]),
		"Atravesar: el primero y el de detras (y el tercero, no)")


func _compartidas() -> void:
	print("--- TAJO PESADO, TAJO DESARMANTE")
	# TODO EL PESO: gasta de mas y queda el Segundo aliento.
	var yo: Combatant = await _turno()
	await _colocar(yo, [8.0, 14.0, 20.0])
	var peso: AbilityData = _montar("tajo_pesado", ["todo_el_peso"])
	var antes: float = yo.current_energy
	_lanzar(peso, t.pies_de(es[0]))
	var gastado: float = antes - yo.current_energy
	# (la prueba la SUELTA, sin cobrar el coste: lo gastado es solo lo de mas)
	_ver(gastado >= peso.coste_energia * 0.45, "Todo el peso: gasta de mas (%.0f sobre un coste de %.0f)" % [gastado, peso.coste_energia])
	_ver(yo.has_status(StatusEffects.Id.SEGUNDO_ALIENTO), "y queda el Segundo aliento")
	# GRITO DE VICTORIA: derriba y todo el grupo lo celebra.
	yo = await _turno()
	await _companeros(yo)
	await _colocar(yo, [8.0, 14.0, 20.0])
	var grito: AbilityData = _montar("tajo_pesado", ["golpe_y_escudo", "aplastar", "golpe_que_anima", "grito_de_victoria"])
	grito.infalible = true
	es[2].current_hp = 1.0   # (el tercero cae; los otros dos siguen para lo de despues)
	_lanzar(grito, t.pies_de(es[0]))
	_ver(combat._aliados.all(func(a): return a.has_status(StatusEffects.Id.GRITO_VICTORIA)), "Grito de victoria: a todo el grupo")
	# DESARMADO: al que ya llevaba el Guardia vencida.  PARED: bloqueo por cada uno.
	yo = await _turno()
	await _colocar(yo, [8.0, 14.0, 20.0])
	var des: AbilityData = _montar("tajo_desarmante", ["mano_temblorosa", "pared", "abrir_paso", "desarmado"])
	des.infalible = true
	des.efectos_prob_mult = 10.0
	es[1].apply_status(StatusEffects.Id.GUARDIA_VENCIDA, 3)
	_lanzar(des, t.pies_de(es[1]))
	_ver(es[1].has_status(StatusEffects.Id.DESARMADO), "Desarmado: al que ya tenia el Guardia vencida")
	_ver(yo.bloqueo_extra > 0.0, "Pared: +%d %% de bloqueo" % roundi(yo.bloqueo_extra * 100.0))
	var bv = es[1].get_status(StatusEffects.Id.GUARDIA_VENCIDA)
	if bv != null:
		print(bv.resumen(es[1]))
	_ver(bv != null and es[1].status_precision_flat() < 0.0, "Mano temblorosa: el Guardia vencida le baja el acierto")


func _escudo() -> void:
	print("--- CON ESCUDO: GUARDIA ROTA, VOTO, VOZ, ESTOCADA")
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		pj.equipped_off = load("res://resources/shields/escudo_normal.tres")
	var yo: Combatant = await _turno()
	await _companeros(yo, true)
	await _colocar(yo, [8.0, 14.0, 20.0])
	# GUARDIA ROTA: ¡Ahora! en los aturdidos, y Cubrir al de al lado.
	var gr: AbilityData = _montar("guardia_rota", ["aturdir_seguro", "escudazo_fuerte", "ahora", "mano_rapida_g"])
	gr.infalible = true
	gr.efectos_prob_mult = 10.0
	# El aturdido tiene techo del 95 % (memoria prob-estado-techo-95): si no pilla a nadie, se repite (hasta 3).
	var aturdidos: Array = []
	for _intento in 3:
		_lanzar(gr, t.pies_de(es[0]))
		aturdidos = es.filter(func(e): return e.has_status(StatusEffects.Id.ATURDIDO))
		if not aturdidos.is_empty():
			break
	var con_ahora: bool = not aturdidos.is_empty() and aturdidos.all(func(e): return e.has_meta(&"ahora"))
	_ver(con_ahora, "¡Ahora!: los aturdidos quedan marcados para los tuyos")
	yo = await _turno()
	await _companeros(yo, true)
	await _colocar(yo, [8.0, 14.0, 20.0])
	var cub: AbilityData = _montar("guardia_rota", ["abrir_la_guardia", "tajo_ancho_g", "cubrir_al_lado"])
	_lanzar(cub, t.pies_de(es[0]))
	_ver(yo.protegiendo_a != null, "Cubrir al de al lado: cubre al compañero pegado")
	# (30/11) CORAZA ROTA: cada golpe de la Guardia rota (escudazo y tajo) le quita una carga de coraza (-8 % de defensa).
	yo = await _turno()
	await _companeros(yo, true)
	await _colocar(yo, [8.0, 14.0, 20.0])
	for e in es:
		e.rompe_armadura_n = 0
		e.rompe_armadura_valor = 0.0
	var cor: AbilityData = _montar("guardia_rota", ["aturdir_seguro", "doble_escudazo", "ahora", "coraza_rota"])
	cor.infalible = true
	cerca_ok(cor.rompe_coraza, 0.08, "Coraza rota: -8 % por carga")
	_lanzar(cor, t.pies_de(es[0]))
	var tocado: Combatant = null
	for e in es:
		if e.rompe_armadura_n > 0:
			tocado = e
	_ver(tocado != null and tocado.rompe_armadura_n >= 2 and is_equal_approx(tocado.rompe_armadura_valor, 0.08)
		and tocado.rompe_armadura_turnos == 3,
		"Coraza rota: cada golpe, una carga (%d)" % (tocado.rompe_armadura_n if tocado != null else 0))
	if tocado != null:
		_ver(tocado.rompe_armadura_n <= 3, "y no pasa de 3 cargas")
	# VOTO DE GUARDIA: Juramento a todos y Firmes.
	yo = await _turno()
	await _companeros(yo, true)
	var voto: AbilityData = _montar("voto_de_guardia", ["juramento_a_todos", "firmes"])
	_lanzar(voto, t.pies_de(yo))
	var jur = yo.get_status(StatusEffects.Id.JURAMENTO)
	if jur != null:
		print(jur.resumen(yo))
	_ver(jur != null and yo.es_inmune(StatusEffects.Id.ATURDIDO), "Juramento con Firmes: no se aturde")
	var otros_jur: int = combat._aliados.filter(func(a): return a != yo and a.has_status(StatusEffects.Id.JURAMENTO)).size()
	_ver(otros_jur > 0, "Baluarte a todos: los del circulo tambien (%d)" % otros_jur)
	# VOZ DE MANDO: a todo el grupo, y el Liderazgo del que la da.
	yo = await _turno()
	await _companeros(yo)
	var voz: AbilityData = _montar("voz_de_mando", ["a_por_ellos", "liderazgo"])
	_lanzar(voz, t.pies_de(yo))
	var vz = yo.get_status(StatusEffects.Id.VOZ_MANDO)
	if vz != null:
		print(vz.resumen(yo))
	_ver(combat._aliados.all(func(a): return a.has_status(StatusEffects.Id.VOZ_MANDO)), "Voz de mando: a todo el grupo")
	_ver(vz != null and float(vz.extra("lider")) > 0.0 and absf(yo.status_atk_mult() - 1.1) < 0.001,
		"Liderazgo (+%d %%) y ¡A por ellos! (ataque x%.2f)" % [roundi(float(vz.extra("lider")) * 100.0) if vz != null else 0,
			yo.status_atk_mult()])
	# LIDERAZGO = DAÑO VERDADERO (como en HSR): tras un golpe suyo, su % del daño hecho entra aparte y entero.
	var hp_v: float = es[0].current_hp
	combat.pasivas_mult._apuntar_dano(es[0], 100.0, yo)
	var lider_v: float = float(vz.extra("lider")) if vz != null else 0.0
	_ver(absf((hp_v - es[0].current_hp) - 100.0 * lider_v) < 0.01,
		"Liderazgo: tras un golpe de 100, %.0f de daño verdadero (el %d %%)" % [hp_v - es[0].current_hp, roundi(lider_v * 100.0)])
	# CARGA CONJUNTA: que no rompa nada y el objetivo se lleve mas golpes (los compañeros, cerca).
	yo = await _turno()
	await _companeros(yo, true)
	await _colocar(yo, [8.0, 14.0, 20.0])
	var carga: AbilityData = _montar("estocada_marcial", ["hasta_el_fondo", "contra_el_que_se_cubre", "combo_del_caballero",
		"carga_conjunta"])
	carga.infalible = true
	var hp0: float = es[0].current_hp
	_lanzar(carga, t.pies_de(es[0]))
	_ver(es[0].current_hp < hp0, "Carga conjunta: la estocada entra (y los que llegan, detras)")
	# LAS RAMAS DE LA MANO: con escudo, la rama de dos manos no se monta en la pelea.
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(yo)
	var base: AbilityData = load(HAB % "tajo_pesado")
	pj.nodos_elegidos[String(base.resource_path)] = ["todo_el_peso", "tajo_largo"]
	var montada: AbilityData = Mejoras.para_combate(pj, base)
	_ver(is_zero_approx(montada.todo_el_peso) and is_equal_approx(montada.forma_radio, base.forma_radio),
		"con escudo, los nodos de la rama a dos manos no se montan")
	pj.nodos_elegidos.erase(String(base.resource_path))
