# ============================================================
# UNA PELEA: la pelea, turnos, mana, lo que recibe, cerrar usos, mitigacion, repartos, atascos y cerrar
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted


var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


const TOPE_TURNOS := 200       # turnos de los tuyos (todos): mas = tablas
const TOPE_SEGUNDOS := 45.0    # reloj de verdad por pelea: mas = atascada (se apunta y se sigue)
const DIST_INICIO := 220.0
# EL MUÑECO DE DPS (19/11): cada enemigo del piso con su defensa y su esquiva de verdad, pero con vida de sobra y sin hacer
# daño (Game.en_pelea.volver_muneco modo 2 + dummy_dmg_out_mult 0). Se corta a los CICLOS_MUNECO: varias rotaciones enteras de
# cada arma (energia, recargas, cargas), y su daño por ciclo sin que cuente lo que tarda en morir el enemigo.
const CICLOS_MUNECO := 12.0
const VIDA_MUNECO := 9999999.0
# EL CORRO DE MUÑECOS (20/11, el jefe con un dibujo: "enemigos alrededor para probar las de daño en area en una situacion
# real; unos a los lados pero en la parte de adelante para conos o barridos, y otros mas adelante para conos largos o magias
# de area"): escenario 'munecos', 10 muñecos del mismo enemigo alrededor del tuyo, que mira hacia +x (de donde salen). Sitio
# respecto a tus pies: x hacia delante, y hacia tu derecha. Se mide el daño por ciclo SUMANDO todos y a cuantos pilla cada
# golpe (columna objetivos_por_accion). 'muneco' (uno solo) sigue igual, para comparar daño a uno contra daño en area.
# EL MUÑECO QUE PEGA (25/11, el jefe: "un enemigo que no haga daño pero que pegue y que tenga muchisima vida"): escenario
# 'muneco_pega', el muñeco de siempre pero ACTUA a su ritmo y te ataca, con su daño a 0. Para lo que solo hace algo cuando
# te atacan (En guardia: la esquiva y la contra van antes que el daño, asi que salen igual).
# EL JEFE MUÑECO (30/11, para comparar armas contra un jefe: el guerrero solo caia en 7 turnos y no medía nada): escenario
# 'jefe_muneco', el jefe del piso como muñeco (no actua, vida sin fin, sin nivel); cuentan sus ventajas de jefe y grande.
const ESC_MUNECO := ["muneco", "munecos", "munecos_juntos", "muneco_pega", "jefe_muneco"]
const CORRO_MUNECOS := [
	Vector2(0, 55),                                          # pegado a ti
	Vector2(-40, -130), Vector2(-40, 130),                   # a los lados, un poco por detras
	Vector2(-120, 0),                                        # detras
	Vector2(120, -110), Vector2(130, 0), Vector2(120, 110),  # delante (conos y barridos)
	Vector2(260, -190), Vector2(280, 0), Vector2(260, 190),  # lejos (conos largos, magias de area)
]
# LOS MUÑECOS JUNTOS (20/11, el jefe: "hay ataques como la tormenta que tienen daño de area pero no muy amplio: otra prueba en
# la que los enemigos esten mas cerca entre si"): escenario 'munecos_juntos', un grupo apretado delante de ti (centro a 170):
# uno en medio, 6 pegados alrededor a 45 y 3 por fuera a 95. Un area pequeña (bola de fuego, radio 65) pilla el nucleo y una
# grande (tormenta 110, eclipse 140) a todos, asi se ve la diferencia de radio.
const MUNECOS_JUNTOS := [
	Vector2(170, 0),
	Vector2(215, 0), Vector2(192, 39), Vector2(148, 39), Vector2(125, 0), Vector2(148, -39), Vector2(192, -39),
	Vector2(265, 0), Vector2(122, 82), Vector2(122, -82),
]
var _tanda := "sin_nombre"
var _reglas := "hoy"
var _trozo := 0
var _escala_tiempo := 2.0   # (19/11) x2 da lo mismo que x1; x8 no (ver simulador.py)
# REPETIR UNA PELEA (19/11): cada pelea saca en su linea R lo que hay que pasarle a 'repetir=' para volver a jugarla igual
# (mismo piso, grupo, escenario, arma, enemigo, mutacion, SEMILLA y escala). Igual de verdad solo a la MISMA escala (el
# azar y la barra van por fotogramas): para verla, grabarla con --write-movie y mirarla despacio.
#   godot --fixed-fps 60 --path . res://tools/simulador_peleas.tscn --write-movie pelea.avi -- repetir=6,trio,piso,mandobles,-,-,123456,8
var _semilla_fija := -1
# (24/11) cada cuantos turnos tuyos le tocan al MUÑECO sus daños por turno (0 = nunca, lo de antes)
var _muneco_tick := 2


# ENEMIGOS CON NIVEL (reglas nuevas; memoria stats-misma-formula-todos, "espejo del jugador"): cada nivel ocupa 12
# pisos. En el piso P salen los enemigos de su PISO LOCAL (13 -> los del 1 ... 24 -> los del 12, 25 -> los del 1...) con
# sus habilidades y sus stats de ese piso local, y al subir cada nivel BAKEAN sus bases como el jugador: con lo que
# tendrian al final del nivel anterior (sus habilidades del piso 12) x1,1. Con las reglas de hoy, el piso tal cual.
# LAS MEJORAS DE LOS ARBOLES, DE MENTIRA (23/11, 'mejoras=1'; memoria rangos-magias-y-habilidades): mientras se hace el
# contenido de cada arbol, el grupo pega y GASTA como si ya lo tuviera. Como haran los arboles de verdad (Mejoras.montar),
# cada personaje lleva a la pelea COPIAS de sus habilidades y hechizos (Combatant.abilities_combate / spells), asi todo
# lo que mira el coste (la pelea, la IA de aqui, la barra) ve el mismo numero:
#   HABILIDADES: daño x1,4 por nivel compuesto (una del 200 % pasa a 280 % en el nivel 2 y a 392 % en el 3; el jefe: "el
#     40 % sobre el 200 son 80 adicionales") y energia x1,4 (lo que sube la energia maxima).
#   MAGIAS: daño x1,4 y MANA x2,5 por nivel (el jefe; el mana maximo sube x2,46).
#   EL BASICO (sin ficha: Combatant.mult_arbol_basico): sus pasos dentro de cada nivel (piso 4: 115 %, piso 8: 120 %; el
#     de 140 % pide nivel 2, asi que llega al subir) sobre lo del nivel, que tambien se compone x1,4.
var _mejoras := false
# QUIEN EMPIEZA (19/11): 'mixta' (de serie) = la mitad de las peleas las empiezas tu y la otra mitad te emboscan ellos;
# 'tuya' (como antes: siempre "¡Ataque por la espalda!") o 'suya'. Se apunta en cada pelea (columna emboscada).
var _iniciativa := "mixta"
var _emboscada := false
var _hist: Dictionary = {}
var _rehacer_arena := false
# LA MEDICION de cada pelea
var _n_pelea := 0
var _lineas_extra: Array = []
var _actor: Combatant = null              # el del turno (a quien se le apunta el daño que entra en el bando de enfrente)
var _accion_de: Dictionary = {}           # Combatant -> lo ultimo que eligio (el daño de su turno va a esa accion)
var _hecho: Dictionary = {}               # Combatant -> daño hecho
var _recibido: Dictionary = {}            # Combatant -> daño recibido (la vida que le quitaron, ya con todo)
var _por_accion: Dictionary = {}          # Combatant -> {accion: [usos, daño, enemigos pillados (uno por uso y enemigo)]}
var _pillados: Dictionary = {}            # Combatant -> {enemigo: daño} del uso en curso
var _uso_de: Dictionary = {}              # Combatant -> accion del uso en curso (la de _pillados)
var _fuera: Dictionary = {"aliados": 0.0, "enemigos": 0.0}   # daño sin dueño claro (contraataques, DoT): por bando
var _recursos: Dictionary = {}            # Combatant -> energia y mana turno a turno
var _por_estado: Dictionary = {"aliados": {}, "enemigos": {}}   # bando que lo HACE -> {estado: daño} (los DoT)
var _elem_de: Dictionary = {}             # Combatant -> elemento de lo que eligio
var _por_elem: Dictionary = {}            # Combatant -> {elemento: daño}
var _enem_accion: Dictionary = {}         # Combatant -> {accion: {nombre del enemigo: daño}}
var _elem_accion: Dictionary = {}         # Combatant -> {accion: {elemento: daño}} (golpe a golpe, Combatant.elem_golpe)


var _n_seguida := 0
var _semilla := 0


# APAGAR (apagar=a.gd,b.gd; experimento para medir que cuesta): los nodos con esos scripts dejan de procesarse en la pelea.
var _apagar: PackedStringArray = []


# AUDITAR (auditar=1): en el fotograma 60 de cada pelea, que nodos se estan procesando (por script), para buscar lo caro.
var _auditar := false


func _pelea(caso: Array, reponer: bool = true) -> String:
	_sim.correr_sim._marca("entre_peleas")
	var piso: int = caso[0]
	_semilla = _semilla_fija if _semilla_fija >= 0 else randi() % 2000000000
	seed(_semilla)
	_sim.planes_sim._muneco_quieto = String(caso[2]) in ["muneco", "munecos", "munecos_juntos", "jefe_muneco"]
	var corro: Array = _sim.casos_sim._corro(caso, Game.party.size())
	if corro.is_empty():
		return _sim.correr_sim._linea_error(caso, "ERROR_SIN_ENEMIGOS")
	for p in Game.party:
		if reponer:
			_sim.equipo_sim._tirar_equipo(p, piso)   # antes de reponer: la vida y el aguante salen ya del equipo de esta pelea
			_sim.personaje_sim._reponer(p)
		else:
			# EN LA SEGUIDA solo vuelve el aguante (se repone andando); la vida y el mana, como salio de la anterior
			var maxi_: float = Game.excelia.max_aguante_de(p)
			p.set_meta("aguante", [maxi_, maxi_])
			p.remove_meta("sin_fuelle")
		if String(p.get_meta("rol", "")) == "guerrero":
			_sim.personaje_sim._poner_magias_guerrero(p, corro[0][0], corro[0][1])
	if reponer:
		Game.en_pelea.ability_cooldowns_persist.clear()
		_sim.personaje_sim._llenar_bolsa(piso, corro.any(func(c): return c[3]))
	var suelo: Node = _sim.sala.piso.primero(&"dungeon_floor")
	if suelo != null and suelo.has_method("limpiar_arena"):
		suelo.limpiar_arena()
	await _sim.piloto_sim._esperar(2)
	# SIEMPRE EN EL CENTRO DE LA SALA (19/11): pelea tras pelea el jugador acababa pegado al borde o al porton, y el enemigo
	# nacia donde no habia camino entre los dos (120 turnos mirandose: "no llega a nadie y se queda a la espera").
	var centro: Vector2 = suelo.gen.centro_px((suelo.gen.salas[0] as Rect2i).get_center())
	_sim.sala.jugador.recolocar(centro - Vector2(DIST_INICIO * 0.5, 0))
	await _sim.piloto_sim._esperar(2)
	var nodos: Array = []
	var t: float = randf()
	var en_corro: bool = String(caso[2]) in ["munecos", "munecos_juntos"]
	var sitios_corro: Array = CORRO_MUNECOS if String(caso[2]) == "munecos" else MUNECOS_JUNTOS
	for i in corro.size():
		var c: Array = corro[i]
		var y: float = (float(i) - float(corro.size() - 1) * 0.5) * 55.0
		var es_muneco: bool = String(caso[2]) in ESC_MUNECO
		var sitio: Vector2 = centro + Vector2(DIST_INICIO * 0.5 + (0.0 if i % 2 == 0 else 40.0), y)
		if en_corro:
			sitio = centro - Vector2(DIST_INICIO * 0.5, 0) + sitios_corro[i % sitios_corro.size()]
		var nodo = suelo.crear_enemigo(c[0], sitio, 90.0,
			t if (i == 0 or en_corro) else randf(), 1 if c[2] else 0, c[3], {"modo": 2, "hp": VIDA_MUNECO} if es_muneco else {}, c[1])
		if nodo != null:
			nodos.append(nodo)
			nodo.set_meta("t_sim", nodo.get("current_t") if nodo.get("current_t") != null else -1.0)
	if nodos.is_empty():
		return _sim.correr_sim._linea_error(caso, "ERROR_NO_NACE")
	await _sim.piloto_sim._esperar(3)
	var t0: int = Time.get_ticks_msec()
	_emboscada = _iniciativa == "suya" or (_iniciativa == "mixta" and randf() < 0.5)
	# NO SIEMPRE EL MISMO (19/11, lo pidio): la emboscada se la lleva el primero de la lista (el que dispara la pelea en el
	# juego): se baraja el corro para que sea uno distinto cada vez.
	nodos.shuffle()
	_sim.correr_sim._marca("preparar")
	_sim.planes_sim._cb = await _sim.sala.pelear(nodos, _emboscada)
	_sim.correr_sim._marca("abrir")
	if _sim.planes_sim._cb == null:
		return _sim.correr_sim._linea_error(caso, "ERROR_NO_ABRE")
	_sim.planes_sim._cb._aplicar_velocidad(4.0)
	if _mejoras:
		for a in _sim.planes_sim._cb._aliados:
			_sim.personaje_sim._poner_mejoras(a, int(caso[0]))
			if _sim.piloto_sim._ver:
				var am: Dictionary = a.arbol_mano()
				print("[sim] ARBOL %s: daño x%.2f, energia x%.2f, %s" % [_sim.correr_sim._rol(a), float(am.get("dano", 1.0)),
					float(am.get("energia", 1.0)), str(am.get("rangos", {}))])
	# ...y del lado de aca, la ventaja del LIDER (en el juego siempre el; aqui siempre el tanque) a uno de los tuyos al azar.
	if not _emboscada and _sim.planes_sim._cb._aliados.size() > 1 and int(_sim.planes_sim._cb._state) != 1:
		var lider: Combatant = _sim.planes_sim._cb._aliados[0]
		var ventaja: float = float(_sim.planes_sim._cb._gauge.get(lider, 0.0))
		var otro: Combatant = _sim.planes_sim._cb._aliados[randi() % _sim.planes_sim._cb._aliados.size()]
		if otro != lider and ventaja >= float(_sim.planes_sim._cb.INICIATIVA_VENTAJA) * 0.9:
			_sim.planes_sim._cb._gauge[lider] = float(_sim.planes_sim._cb._gauge.get(otro, 0.0))
			_sim.planes_sim._cb._gauge[otro] = ventaja
	_sim.piloto_sim._turnos.clear()
	_sim.piloto_sim._acciones.clear()
	_sim.piloto_sim._plan = {}
	_sim.planes_sim._usado.clear()
	_n_pelea += 1
	_lineas_extra.clear()
	_actor = null
	_accion_de.clear()
	_hecho.clear()
	_recibido.clear()
	_por_accion.clear()
	_pillados.clear()
	_uso_de.clear()
	_fuera = {"aliados": 0.0, "enemigos": 0.0}
	_recursos.clear()
	_sim.piloto_sim._pociones.clear()
	_por_estado = {"aliados": {}, "enemigos": {}}
	_elem_de.clear()
	_por_elem.clear()
	_elem_accion.clear()
	_enem_accion.clear()
	var aliados: Array = _sim.planes_sim._cb._aliados.duplicate()
	if _sim.piloto_sim._ver:
		for a in aliados:
			print("   [entra] %s vida %.1f/%.1f mana %.1f/%.1f energia %.1f/%.1f" % [a.nombre, a.current_hp, a.max_hp, a.current_mp,
				a.max_mp, a.current_energy, a.max_energy])
	_sim.planes_sim._cb.turno_empieza.connect(_al_empezar_turno.bind(aliados))
	Combatant.al_recibir = _al_recibir.bind(aliados)
	_piso_pelea = int(caso[0])
	var mitig: Dictionary = {}
	for a in aliados:
		mitig[a] = _mitigacion(a, _sim.planes_sim._cb._enemies)
	var stats_e: Dictionary = {}
	for i in mini(nodos.size(), _sim.planes_sim._cb._enemies.size()):
		_sim.planes_sim._cb._enemies[i].set_meta("t", float(nodos[i].get_meta("t_sim", -1.0)))
	for e in _sim.planes_sim._cb._enemies:
		stats_e[e] = [e.max_hp, e.atk(), e.def_value(), e.mdef_value(), e.spd()]
	if OS.get_environment("SIM_CURAS") == "1":   # (05/12) la medida de las curas (curas_sim.gd)
		preload("res://tools/simulador/curas_sim.gd").medir(int(caso[0]), aliados, _sim.planes_sim._cb._enemies)
	# EL MUÑECO NO ACTUA NUNCA (19/11, lo pidio: "que no actue, que se quede para recibir daño y ya"): su barra casi no se
	# llena (ni anda, ni pega, ni carga, ni se cura) y, por si acaso, lo que hiciera no quita nada.
	if String(caso[2]) in ESC_MUNECO:
		for e in _sim.planes_sim._cb._enemies:
			e.dummy_dmg_out_mult = 0.0
			if String(caso[2]) == "muneco_pega":
				continue   # este SI actua (a la velocidad que le puso volver_muneco) y ataca, sin quitar nada
			e.dummy_speed_override = 0.0001
			_sim.planes_sim._cb._gauge[e] = 0.0
	Engine.time_scale = _escala_tiempo
	var vida0: Dictionary = {}
	var mp0: float = 0.0
	for a in aliados:
		vida0[a] = a.current_hp
		mp0 += a.current_mp
	_hist.clear()
	var sig_tick: int = _muneco_tick
	var resultado := "?"
	var fotos: int = 0
	while true:
		await _sim.get_tree().process_frame
		fotos += 1
		if _sim.piloto_sim._ver and is_instance_valid(_sim.planes_sim._cb):
			var k: String = "st%d fase%d" % [int(_sim.planes_sim._cb._state), int(_sim.planes_sim._cb.turno_mapa._fase)]
			_hist[k] = int(_hist.get(k, 0)) + 1
			_hist["~nodos"] = int(_hist.get("~nodos", 0)) + int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			_hist["~ms_proceso"] = float(_hist.get("~ms_proceso", 0.0)) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			_hist["~ms_fisica"] = float(_hist.get("~ms_fisica", 0.0)) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var efx: int = 0
			for n in _sim.get_tree().root.find_children("*", "EfectoPixel", true, false):
				efx += 1
			_hist["~efectos_pixel"] = int(_hist.get("~efectos_pixel", 0)) + efx
		if not is_instance_valid(_sim.planes_sim._cb):
			resultado = "CERRADA"
			break
		if int(_sim.planes_sim._cb._state) == 3:
			resultado = "GANA" if not _sim.planes_sim._cb._aliados_vivos().is_empty() else "PIERDE"
			break
		if String(caso[2]) in ESC_MUNECO and float(_sim.planes_sim._cb.reloj_barra) * _sim.casos_sim._vel_ciclo(piso) / (2.0 * float(_sim.planes_sim._cb.UMBRAL)) >= CICLOS_MUNECO:
			resultado = "MUNECO"
			break
		var mios: int = 0
		for a in aliados:
			mios += int(_sim.piloto_sim._turnos.get(a, 0))
		if mios >= TOPE_TURNOS:
			resultado = "TABLAS"
			_volcar_atasco()
			break
		if (Time.get_ticks_msec() - t0) / 1000.0 > TOPE_SEGUNDOS:
			resultado = "ATASCADA"
			_volcar_atasco()
			break
		# (24/11) EL MUÑECO NO ACTUA, PERO SANGRA: sin turnos nunca le tocaban los daños por turno (sangrado, veneno,
		# quemadura) y Desangrar parecia lo unico que los cobraba. Cada _muneco_tick turnos tuyos (un ciclo) le toca su
		# "inicio de turno" (el daño de sus estados y que se le gasten), como a un enemigo que no hace nada.
		if String(caso[2]) in ESC_MUNECO and caso[2] != "muneco_pega" and _muneco_tick > 0 and mios >= sig_tick:
			sig_tick = mios + _muneco_tick
			for e in _sim.planes_sim._cb._enemies:
				if e.is_alive():
					e.tick_statuses()
		var tp: int = Time.get_ticks_usec()
		_sim.piloto_sim._pilotar()
		_sim._crono["~piloto"] = float(_sim._crono.get("~piloto", 0.0)) + (Time.get_ticks_usec() - tp) / 1000.0
		if not _apagar.is_empty() and fotos % 20 == 1:
			_sim.correr_sim._apagar_scripts()
		if _auditar and fotos == 60:
			_sim.correr_sim._auditar_proceso()
	_sim.correr_sim._marca("pelea")
	_sim.piloto_sim._soltar_teclas()
	Engine.time_scale = 1.0
	Combatant.al_recibir = Callable()
	var seg: float = (Time.get_ticks_msec() - t0) / 1000.0
	# Lo que les quitaste: a todos los de su bando que llegaron a estar (crias y refuerzos incluidos).
	var quitado: float = 0.0
	var enems: Array = _sim.planes_sim._cb._enemies if is_instance_valid(_sim.planes_sim._cb) else []
	for e in enems:
		quitado += maxf(0.0, e.max_hp - maxf(0.0, e.current_hp))
	var mis_turnos: int = 0
	var sus_turnos: int = 0
	for c in _sim.piloto_sim._turnos:
		if aliados.has(c):
			mis_turnos += int(_sim.piloto_sim._turnos[c])
		else:
			sus_turnos += int(_sim.piloto_sim._turnos[c])
	# LO QUE LE QUEDA va a su ficha (la mazmorra seguida lo arrastra): el que cae se levanta con 1 si el grupo gana.
	for a in aliados:
		var pj_a: PersonajeData = Game.estados_mapa.pj_de_combatant(a)
		if pj_a != null:
			pj_a.current_hp = maxf(1.0, a.current_hp) if resultado == "GANA" else maxf(0.0, a.current_hp)
			pj_a.current_mp = maxf(0.0, a.current_mp)
	var perdida: float = 0.0
	var perdida_abs: float = 0.0
	var caidos: int = 0
	var mp1: float = 0.0
	for a in aliados:
		var l: float = float(vida0[a]) - maxf(0.0, a.current_hp)
		perdida += l / maxf(1.0, a.max_hp)
		perdida_abs += l
		mp1 += a.current_mp
		if not a.is_alive():
			caidos += 1
	perdida /= maxf(1.0, float(aliados.size()))
	var acc: Array = []
	for k in _sim.piloto_sim._acciones:
		acc.append("%s:%d" % [k, _sim.piloto_sim._acciones[k]])
	var e0: Array = corro[0]
	var mut_txt: String = "-"
	for c in corro:
		if c[2]:
			mut_txt = String(c[1]) if c[1] != &"" else "mutante"
	var linea: String = "R|%s|%s|%d|%s|%s|%s|%s|%s|%d|%d|%.2f|%s|%d|%d|%.3f|%d|%.1f|%.2f|%.2f|%.1f|%s|%d|%.1f" % [_tanda, _reglas,
		piso, caso[1], caso[2], caso[7] if caso[7] != "" else "-", (e0[0] as EnemyData).enemy_name if String(caso[2]) != "piso" else _nombres_corro(corro),
		mut_txt, 1 if corro.any(func(c): return c[3]) else 0, enems.size(), t, resultado, mis_turnos, sus_turnos, perdida,
		caidos, mp0 - mp1, quitado / maxf(1.0, float(mis_turnos)), perdida_abs / maxf(1.0, float(sus_turnos)), seg,
		",".join(acc), fotos, seg * 1000.0 / maxf(1.0, float(fotos))]
	var pelea_id: String = "%d-%d" % [_trozo, _n_pelea]
	# LOS CICLOS (19/11, su definicion, como los 100 de accion de HSR): 1 ciclo = lo que tarda alguien con velocidad 5 (la
	# base del jugador) en actuar dos veces. Solo corre cuando corre la barra (no mientras decides).
	# (19/11, su idea) CADA PISO CON SU CICLO: 2 turnos con la velocidad de referencia de ESE piso (ver _vel_ref).
	var ciclos: float = maxf(0.01, float(_sim.planes_sim._cb.reloj_barra) * _sim.casos_sim._vel_ciclo(piso) / (2.0 * float(_sim.planes_sim._cb.UMBRAL))) if is_instance_valid(_sim.planes_sim._cb) else 0.01
	var ed0: EnemyData = corro[0][0]
	var repetir: String = "%d,%s,%s,%s,%s,%s,%d,%s" % [piso, caso[1], caso[2], caso[7] if caso[7] != "" else "-",
		ed0.resource_path.get_file().get_basename() if String(caso[2]) in ["uno", "manada", "muneco", "munecos", "munecos_juntos", "muneco_pega", "jefe", "jefe_muneco", "jefe_mut"] else "-",
		(String(caso[4]) if caso[4] != &"" else ("mutante" if caso[5] else "-")) if String(caso[2]) in ["uno", "jefe_mut"] else "-",
		_semilla, str(_escala_tiempo)]
	linea += "|%s|%.2f|%.2f|%s|%s|%d|%s|%.2f|%.2f|%d" % [pelea_id, ciclos, quitado / ciclos, _txt_reparto(_por_estado["aliados"]),
		_txt_reparto(_por_estado["enemigos"]), _n_seguida, repetir, _sim.casos_sim._vel_ref(piso), _sim.casos_sim._vel_ciclo(piso), 1 if _emboscada else 0]
	var comun: String = "%s|%s|%s|%d|%s|%s|%d|%s" % [_tanda, _reglas, pelea_id, piso, caso[1], caso[2], enems.size(), resultado]
	for a in aliados:
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(a)
		var rec: Dictionary = _recursos.get(a, {})
		var n_t: int = int(_sim.piloto_sim._turnos.get(a, 0))
		var acc_a: Array = []
		_cerrar_uso(a)
		var pa: Dictionary = _por_accion.get(a, {})
		for k in pa:
			acc_a.append("%s:%d:%.1f" % [k, int(pa[k][0]), float(pa[k][1])])
		var arma_a: String = pj.equipped_main.resource_path.get_file().get_basename() if pj != null and pj.equipped_main != null else "-"
		if pj != null and pj.equipped_off != null:
			arma_a += "+" + pj.equipped_off.resource_path.get_file().get_basename()
		# (24/11) CON SU CAMINO DE NODOS (arma=daga#rafaga:nodos): que se distingan las ramas en el resultado.
		if pj != null and not (pj.nodos_elegidos as Dictionary).is_empty():
			var caminos: Array = []
			for ruta in pj.nodos_elegidos:
				caminos.append("%s:%s" % [String(ruta).get_file().get_basename(), ".".join(PackedStringArray(pj.nodos_elegidos[ruta]))])
			arma_a += "#" + ";".join(PackedStringArray(caminos))
		_lineas_extra.append("P|%s|%s|%s|%s|%.1f|%.2f|%.2f|%.3f|%.3f|%.1f|%.1f|%d|%.2f|%.2f|%d|%.3f|%d|%d|%.1f|%d|%d|%d|%s" % [comun,
			_sim.correr_sim._rol(a), arma_a, _armadura_de(pj), a.max_hp, a.def_value(), a.mdef_value(), float(mitig[a][0]), float(mitig[a][1]),
			float(_hecho.get(a, 0.0)), float(_recibido.get(a, 0.0)), n_t, float(_hecho.get(a, 0.0)) / maxf(1.0, float(n_t)),
			float(_recibido.get(a, 0.0)) / maxf(1.0, float(sus_turnos)), 0 if a.is_alive() else 1,
			float(rec.get("en_suma", 0.0)) / maxf(1.0, float(rec.get("n", 0))), int(rec.get("sin_en", 0)),
			int(rec.get("primer_en", -1)), _mp_gastado(a, rec), int(rec.get("sin_mp", 0)),
			int(rec.get("primer_mp", -1)), int(_sim.piloto_sim._pociones.get(a, 0)), ",".join(acc_a)]
			+ "|%d|%d|%d|%s|%.2f|%.2f|%.1f|%.1f|%.3f|%.3f" % [int(_sim.equipo_sim._prog(piso)[0]), int(_sim.equipo_sim._prog(piso)[3]),
			int(_sim.equipo_sim._prog(piso)[4]), _habs(a), a.atk(), a.spd(), a.max_mp, a.max_energy, a.armor_reduction, a.armor_reduction_magica]
			+ "|%.2f|%.2f|%.2f|%.2f|%s" % [ciclos, float(_hecho.get(a, 0.0)) / ciclos, float(n_t) / ciclos,
			float(_recibido.get(a, 0.0)) / ciclos, _txt_reparto(_por_elem.get(a, {}))]
			+ "|" + ";".join(Game.saber.habilidades_equipadas(pj).map(func(ab): return ab.nombre)) if pj != null else "")
		_lineas_extra[_lineas_extra.size() - 1] += "|" + _sim.equipo_sim._txt_equipo(pj)
		# A CUANTOS PILLA CADA ACCION (20/11): "accion:enemigos pillados en total" (entre sus usos de la columna acciones).
		var obj_a: Array = []
		for k in pa:
			obj_a.append("%s:%d" % [k, int(pa[k][2]) if (pa[k] as Array).size() > 2 else 0])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(obj_a)
		# Y EL DAÑO de cada accion partido: "accion:al principal:al resto" (sumado entre sus usos).
		# LOS DISPERSOS NO TIENEN PRINCIPAL (20/11, el jefe: "la tormenta no tiene objetivo principal: sus golpes caen al azar
		# sobre los del area"): el que mas se lleva engaña, asi que no se apuntan aqui; para ellos, medio_por_pillado.
		var dispersos: Dictionary = {}
		for sp in a.spells:
			if sp.dispersa:
				dispersos[sp.nombre] = true
		var rep_a: Array = []
		for k in pa:
			if dispersos.has(k):
				continue
			var fila_k: Array = pa[k]
			rep_a.append("%s:%.1f:%.1f" % [k, float(fila_k[3]) if fila_k.size() > 3 else 0.0, float(fila_k[4]) if fila_k.size() > 4 else 0.0])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(rep_a)
		# EL DAÑO DE CADA ACCION POR ELEMENTO: "accion:agua=N/rayo=N" (golpe a golpe).
		var el_a: Array = []
		var ea: Dictionary = _elem_accion.get(a, {})
		for k in ea:
			var partes: Array = []
			for e_n in ea[k]:
				partes.append("%s=%.1f" % [e_n, float(ea[k][e_n])])
			el_a.append("%s:%s" % [k, "/".join(partes)])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(el_a)
		# Y EL DAÑO MEDIO POR ENEMIGO PILLADO: "accion:daño/pillados" (cada enemigo cuenta una vez por uso). Es la cifra de los
		# dispersos; en los demas tambien sirve.
		var med_a: Array = []
		for k in pa:
			var n_p: int = int(pa[k][2]) if (pa[k] as Array).size() > 2 else 0
			if n_p > 0:
				med_a.append("%s:%.1f" % [k, float(pa[k][1]) / float(n_p)])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(med_a)
		# EL MEJOR GOLPE de cada accion: "accion:el golpe mas gordo:el mejor uso entero".
		var mej_a: Array = []
		for k in pa:
			var f_m: Array = pa[k]
			if f_m.size() > 6 and float(f_m[1]) > 0.0:
				mej_a.append("%s:%.1f:%.1f" % [k, float(f_m[5]), float(f_m[6])])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(mej_a)
		# Y A CADA ENEMIGO: "accion:Jabalí=N/Trent=N".
		var en_a: Array = []
		var na: Dictionary = _enem_accion.get(a, {})
		for k in na:
			var partes_n: Array = []
			for nom in na[k]:
				partes_n.append("%s=%.1f" % [String(nom).replace(",", " ").replace(":", " ").replace("/", " ").replace("=", " "), float(na[k][nom])])
			en_a.append("%s:%s" % [k, "/".join(partes_n)])
		_lineas_extra[_lineas_extra.size() - 1] += "|" + ",".join(en_a)
	for e in enems:
		var st: Array = stats_e.get(e, [e.max_hp, e.atk(), e.def_value(), e.mdef_value(), e.spd()])
		var n_e: int = int(_sim.piloto_sim._turnos.get(e, 0))
		var mut_e: String = String(e.get("mutacion")) if e.get("mutacion") != null else ""
		_lineas_extra.append("E|%s|%s|%s|%d|%.1f|%.2f|%.2f|%.2f|%.2f|%.1f|%.1f|%d|%.2f|%d" % [comun, e.nombre,
			mut_e if mut_e != "" else "-", 1 if e.get("es_jefe") else 0,
			float(st[0]), float(st[1]), float(st[2]), float(st[3]), float(st[4]), float(_hecho.get(e, 0.0)),
			float(_recibido.get(e, 0.0)), n_e, float(_hecho.get(e, 0.0)) / maxf(1.0, float(n_e)), 0 if e.is_alive() else 1]
			+ "|%.2f|%s|%.2f|%.3f" % [float(e.get_meta("t", -1.0)), _habs(e), e.atk_magico() if e.abilities_eff().magia > 0 else 0.0,
			e.armor_reduction] + "|%.2f|%.2f|%.2f" % [ciclos, float(_hecho.get(e, 0.0)) / ciclos, float(n_e) / ciclos])
	if _sim.piloto_sim._ver:
		print("   [fotogramas] ", _hist)
		if is_instance_valid(_sim.planes_sim._cb):
			for l in _sim.planes_sim._cb._log_lines:
				print("   LOG ", l)
	_sim.correr_sim._marca("apuntar")
	await _cerrar()
	_sim.correr_sim._marca("cerrar")
	if _n_pelea % 20 == 0:
		# LA MEMORIA cada 20 peleas (19/11: se cazo una fuga de ~0,6 MB por pelea): si algo crece sin parar, sale aqui.
		print("[sim] MEMORIA pelea %d: %.0f MB, objetos %d, nodos %d, huerfanos %d, recursos %d" % [_n_pelea,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
		if _auditar:
			_sim.correr_sim._lo_que_crece()
	return linea


# EL TURNO DE ALGUIEN: a el se le apunta el daño que entre ahora en el bando de enfrente; y, si es de los tuyos, como
# llega de energia y de mana (¿puede pagar su habilidad de daño mas barata? ¿y su hechizo mas barato?).
func _al_empezar_turno(c: Combatant, aliados: Array) -> void:
	_sim.piloto_sim._turnos[c] = int(_sim.piloto_sim._turnos.get(c, 0)) + 1
	_actor = c
	if not aliados.has(c):
		return
	var r: Dictionary = _recursos.get(c, {"en_suma": 0.0, "n": 0, "sin_en": 0, "primer_en": -1, "sin_mp": 0, "primer_mp": -1,
		"mp_baja": 0.0, "mp_ant": c.current_mp})
	var n: int = int(_sim.piloto_sim._turnos[c])
	r["en_suma"] = float(r["en_suma"]) + c.current_energy / maxf(1.0, c.max_energy)
	r["n"] = int(r["n"]) + 1
	var barata: float = INF
	for ab in c.abilities_combate:
		if ab != null and ab.dano_mult > 0.0 and not ab.es_preparacion():
			barata = minf(barata, ab.coste(c.ability_manos(ab)))
	if barata < INF and c.current_energy < barata:
		r["sin_en"] = int(r["sin_en"]) + 1
		if int(r["primer_en"]) < 0:
			r["primer_en"] = n
	var barato: float = INF
	for sp in c.spells:
		if sp.tipo == SpellData.TipoEfecto.ATAQUE and sp.dano_base > 0.0:
			barato = minf(barato, sp.coste_mana)
	if barato < INF and c.current_mp < barato:
		r["sin_mp"] = int(r["sin_mp"]) + 1
		if int(r["primer_mp"]) < 0:
			r["primer_mp"] = n
	# el mana gastado: lo que baja entre turno y turno (lo que sube, pociones y recargas, no resta)
	var baja: float = float(r["mp_ant"]) - c.current_mp
	if baja > 0.0:
		r["mp_baja"] = float(r["mp_baja"]) + baja
	# CONTRA LOS MUÑECOS, MANA DE SOBRA (20/11, acordado con el jefe): el muñeco mide lo que hace CADA hechizo con su tiempo de
	# recitado, no cuanto maná queda (12 ciclos seguidos sin la recarga de fin de pelea no pasan en el juego: en las peleas de
	# piso el mago se quedaba sin maná el 0-2 % de sus turnos). Se rellena al empezar cada turno; el gastado se sigue
	# contando (daño por punto de maná), y el maná de verdad se mira en las peleas de piso.
	# Con 'mana=real' no: gasta el suyo y bebe (ver _plan_pocion).
	if not _sim.planes_sim._mana_real and _sim.planes_sim._cb != null and not _sim.planes_sim._cb._enemies.is_empty() and _sim.planes_sim._cb._enemies.all(func(e): return e.es_dummy):
		c.current_mp = c.max_mp
	r["mp_ant"] = c.current_mp
	_recursos[c] = r


func _mp_gastado(a: Combatant, rec: Dictionary) -> float:
	return float(rec.get("mp_baja", 0.0)) + maxf(0.0, float(rec.get("mp_ant", a.current_mp)) - a.current_mp)


# CADA DAÑO QUE ENTRA (Combatant.al_recibir): al que lo recibe, y al que tiene el turno si es del otro bando (a su accion).
# El DoT y lo que entra fuera de turno (contraataques, espinas) va a la cuenta de su bando, sin dueño.
# (23/11) LOS GOLPES ENTEROS: cada golpe de los tuyos (no DoT) a un enemigo, con lo que pegaba entero y su vida maxima. Con
# eso sale "cuantos golpes hacen falta para tumbarlo" sin el engaño de lo que sobra al matar. Linea H|tanda|piso|enemigo|
# jefe|mutacion|vida_max|golpe|rol|accion.
var _piso_pelea: int = 0

func _al_recibir(v: Combatant, dano: float, es_dot: bool, aliados: Array) -> void:
	if not es_dot and _actor != null and aliados.has(_actor) and not aliados.has(v) and Combatant.golpe_entero > 0.0:
		print("H|%s|%d|%s|%d|%s|%.1f|%.1f|%s|%s" % [_tanda, _piso_pelea, v.nombre, 1 if v.es_jefe else 0,
			String(v.mutacion) if v.mutante else "-", v.max_hp, Combatant.golpe_entero, _sim.correr_sim._rol(_actor), _accion_de.get(_actor, "?")])
	if dano <= 0.0:
		return
	_recibido[v] = float(_recibido.get(v, 0.0)) + dano
	var v_aliado: bool = aliados.has(v)
	if es_dot or _actor == null or aliados.has(_actor) == v_aliado:
		var bando: String = "enemigos" if v_aliado else "aliados"
		_fuera[bando] = float(_fuera[bando]) + dano
		if es_dot:
			# repartido entre los estados que ardian, en proporcion (Combatant.ultimo_dot)
			var des: Dictionary = v.ultimo_dot
			var tot: float = 0.0
			for k in des:
				tot += float(des[k])
			for k in des:
				var parte: float = dano * float(des[k]) / maxf(tot, 0.0001)
				_por_estado[bando][k] = float(_por_estado[bando].get(k, 0.0)) + parte
			if des.is_empty():
				_por_estado[bando]["?"] = float(_por_estado[bando].get("?", 0.0)) + dano
		return
	_hecho[_actor] = float(_hecho.get(_actor, 0.0)) + dano
	if aliados.has(_actor):
		# EL ELEMENTO DE ESTE GOLPE (20/11, el jefe: "que diga el elemento de cada golpe: la tormenta, rayo en area y agua
		# no"): el que dice el golpe de hechizo (Combatant.elem_golpe); si no lo dice, el de la accion (_eligio).
		var el: String = _elem_de.get(_actor, "fisico")
		if Combatant.elem_golpe >= 0:
			el = Elementos.nombre(Combatant.elem_golpe).to_lower() if Combatant.elem_golpe > 0 else "neutro"
		if not _por_elem.has(_actor):
			_por_elem[_actor] = {}
		_por_elem[_actor][el] = float(_por_elem[_actor].get(el, 0.0)) + dano
		var k: String = _accion_de.get(_actor, "?")
		if not _por_accion.has(_actor):
			_por_accion[_actor] = {}
		if not _por_accion[_actor].has(k):
			_por_accion[_actor][k] = [0, 0.0, 0, 0.0, 0.0, 0.0, 0.0]
		_por_accion[_actor][k][1] = float(_por_accion[_actor][k][1]) + dano
		if not _elem_accion.has(_actor):
			_elem_accion[_actor] = {}
		var ek: Dictionary = _elem_accion[_actor].get(k, {})
		ek[el] = float(ek.get(el, 0.0)) + dano
		_elem_accion[_actor][k] = ek
		# A QUE ENEMIGO (20/11, el jefe: "cuanto hizo una habilidad especifica a cada enemigo"): por su nombre (mutante incluido).
		if not _enem_accion.has(_actor):
			_enem_accion[_actor] = {}
		var nk: Dictionary = _enem_accion[_actor].get(k, {})
		nk[v.nombre] = float(nk.get(v.nombre, 0.0)) + dano
		_enem_accion[_actor][k] = nk
		# EL MEJOR GOLPE (20/11, el jefe: "su mejor golpe"): el daño mas gordo que entra de una vez a un enemigo.
		var fila_g: Array = _por_accion[_actor][k]
		while fila_g.size() < 7:
			fila_g.append(0.0)
		fila_g[5] = maxf(float(fila_g[5]), dano)
		# A CUANTOS PILLA (20/11): cada enemigo distinto que recibe daño de esta accion cuenta una vez por uso; y lo que se lleva
		# cada uno en este uso, para separar al PRINCIPAL del resto al cerrarlo (_cerrar_uso).
		var pillados: Dictionary = _pillados.get(_actor, {})
		if not pillados.has(v):
			pillados[v] = 0.0
			_por_accion[_actor][k][2] = int(_por_accion[_actor][k][2]) + 1
		pillados[v] = float(pillados[v]) + dano
		_pillados[_actor] = pillados
		_uso_de[_actor] = k


# EL PRINCIPAL Y EL RESTO DE UN USO (20/11, el jefe: "la tormenta: los golpes de rayo pegan en area pero los de agua no; el
# rayo a secas hace daño de area y luego los rebotes; quiero saber daño a un objetivo, en un grupo, con enemigos separados"):
# el principal es el que mas se lleva de ese uso; el resto (area, salpicon, rebotes) va aparte. Se cierra al elegir la
# siguiente accion y al acabar la pelea.
func _cerrar_uso(yo: Combatant) -> void:
	var d: Dictionary = _pillados.get(yo, {})
	var k: String = _uso_de.get(yo, "")
	if d.is_empty() or k == "" or not _por_accion.has(yo) or not _por_accion[yo].has(k):
		_pillados[yo] = {}
		return
	var principal: float = 0.0
	var total: float = 0.0
	for v in d:
		principal = maxf(principal, float(d[v]))
		total += float(d[v])
	var fila: Array = _por_accion[yo][k]
	while fila.size() < 5:
		fila.append(0.0)
	fila[3] = float(fila[3]) + principal
	fila[4] = float(fila[4]) + total - principal
	while fila.size() < 7:
		fila.append(0.0)
	fila[6] = maxf(float(fila[6]), total)   # el mejor USO entero (todos sus golpes, a todos los que pilla)
	_pillados[yo] = {}


# Lo que elige cada uno (y cuantas veces): el daño de su turno se le apunta a esto.
func _eligio(yo: Combatant, que: String) -> void:
	_cerrar_uso(yo)
	_accion_de[yo] = que
	# EL ELEMENTO de lo que hace: el del hechizo; el de los golpes, fisico (o "fisico+fuego" con un Filo puesto).
	var el: String = "fisico"
	for sp in yo.spells:
		if sp.nombre == que:
			el = Elementos.nombre(sp.elemento).to_lower() if sp.elemento > 0 else "neutro"
	if el == "fisico" and yo.imbue_elemento > 0 and (yo.imbue_usos > 0 or yo.imbue_pct > 0.0):
		el = "fisico+" + Elementos.nombre(yo.imbue_elemento).to_lower()
	_elem_de[yo] = el
	if not _por_accion.has(yo):
		_por_accion[yo] = {}
	if not _por_accion[yo].has(que):
		_por_accion[yo][que] = [0, 0.0, 0, 0.0, 0.0, 0.0, 0.0]
	_por_accion[yo][que][0] = int(_por_accion[yo][que][0]) + 1


# CUANTO LE QUITA SU DEFENSA Y SU ARMADURA a lo que le tiran ESTOS enemigos (la media): fisico y magico (0 = sin magia).
func _mitigacion(a: Combatant, enemigos: Array) -> Array:
	var f: float = 0.0
	var nf: int = 0
	var m: float = 0.0
	var nm: int = 0
	for e in enemigos:
		var at: float = e.atk()
		if at > 0.0:
			f += 1.0 - StatsMath.damage(at, a.def_value()) * (1.0 - clampf(a.armor_reduction, 0.0, StatsMath.ARMOR_REDUCTION_MAX)) / at
			nf += 1
		if e.abilities_eff().magia > 0:
			var am: float = e.atk_magico()
			if am > 0.0:
				m += 1.0 - StatsMath.damage(am, a.mdef_value()) * (1.0 - clampf(a.armor_reduction_magica, 0.0, StatsMath.ARMOR_REDUCTION_MAX)) / am
				nm += 1
	return [f / maxf(1.0, float(nf)), m / float(nm) if nm > 0 else 0.0]


# Sus habilidades de verdad en esta pelea (con bonos): Fuerza/Resistencia/Agilidad/Destreza/Magia/Voluntad.
func _habs(c: Combatant) -> String:
	var a: Abilities = c.abilities_eff()
	return "%d/%d/%d/%d/%d/%d" % [a.fuerza, a.resistencia, a.agilidad, a.destreza, a.magia, a.voluntad]


func _armadura_de(pj: PersonajeData) -> String:
	if pj == null or pj.equipped_pecho == null:
		return "-"
	var n: String = pj.equipped_pecho.resource_path.get_file().get_basename()
	return n.split("_")[0] + ("+escudo" if pj.equipped_off is ShieldData else "")


# {cosa: daño} -> "cosa:daño,cosa:daño" (de mas a menos)
func _txt_reparto(d: Dictionary) -> String:
	var ks: Array = d.keys()
	ks.sort_custom(func(a, b): return float(d[a]) > float(d[b]))
	var out: Array = []
	for k in ks:
		out.append("%s:%.1f" % [String(k).replace(",", " ").replace(":", " ").replace("|", " "), float(d[k])])
	return ",".join(out)


func _nombres_corro(corro: Array) -> String:
	var n: Array = []
	for c in corro:
		n.append((c[0] as EnemyData).enemy_name)
	n.sort()
	return "+".join(n)


# Donde se ha quedado: para arreglar el piloto (o encontrar un fallo del juego).
func _volcar_atasco() -> void:
	_rehacer_arena = true
	var tm = _sim.planes_sim._cb.turno_mapa
	var cajas: Array = []
	for k in ["_actions_box", "_spell_box", "_ability_box", "_cast_box", "_objeto_box"]:
		var c = _sim.planes_sim._cb.get(k)
		if c != null and _sim.planes_sim._visible(c):
			cajas.append(k)
	var yo: Combatant = _sim.planes_sim._cb._player
	if yo != null and _sim.planes_sim._cb._aliados.has(yo):
		print("   [atasco] %s pies %s inicio %s radio %.0f eje %s" % [yo.nombre, str(tm.pies_de(yo).round()),
			str(tm._inicio.round()), float(tm._radio), str(Input.get_vector("move_left", "move_right", "move_up", "move_down"))])
	print("   [atasco] estado %d jugador %s plan %s cajas %s apuntando %s fase %d quien %s andando %s" % [int(_sim.planes_sim._cb._state),
		_sim.planes_sim._cb._player.nombre if _sim.planes_sim._cb._player != null else "-", str(_sim.piloto_sim._plan), str(cajas), str(tm.apuntado.esta_apuntando()), int(tm._fase),
		tm._quien.nombre if tm._quien != null else "-", str(tm._andando)])
	for e in _sim.planes_sim._cb._enemies:
		print("   [atasco]   %s vida %.1f/%.1f elegible %s pies %s" % [e.nombre, e.current_hp, e.max_hp, str(not e.no_elegible()),
			str(tm.pies_de(e).round()) if tm.cuerpo_de(e) != null else "-"])
	var ls: Array = _sim.planes_sim._cb._log_lines
	for i in range(maxi(0, ls.size() - 6), ls.size()):
		print("   [atasco]   LOG ", ls[i])


func _cerrar() -> void:
	if is_instance_valid(_sim.planes_sim._cb):
		if int(_sim.planes_sim._cb._state) != 3:
			_sim.planes_sim._cb._state = _sim.planes_sim._cb.State.FINISHED
		_sim.planes_sim._cb.acciones._on_continue_pressed()
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000 and _sim.sala.peleando():
		await _sim.get_tree().process_frame
	await _sim.piloto_sim._esperar(3)
	# Lo que quede en la arena (un enemigo de una pelea cortada, crias, cadaveres) fuera: no se puede colar en la siguiente.
	if _sim.sala.piso != null and is_instance_valid(_sim.sala.piso):
		for g in [&"enemy", &"corpse"]:
			for n in _sim.sala.piso.nodos(g):
				if is_instance_valid(n):
					n.remove_from_group(String(g))
					n.queue_free()
	await _sim.piloto_sim._esperar(2)
	# Si han caido, la arena puede haberles sacado: se vuelve a montar (y al grupo dentro). Tambien tras una pelea atascada
	# o en tablas: que lo que se quedara roto no se arrastre a las siguientes.
	# EL PUEBLO FUERA (19/11): al perder, el juego te manda al pueblo (Net.pisos.viajar_al_pueblo) y se cargaba ENTERO de fondo
	# (~1500 nodos: casas, humo, antorchas, sonidos) y se quedaba vivo el resto de la tanda, procesandose en cada fotograma.
	var habia_pueblo := false
	for h in _sim.get_tree().root.get_children():
		if h.scene_file_path == "res://scenes/levels/town.tscn":
			habia_pueblo = true
			# ANTES de quitarlo: hay quien lee la escena actual (la puerta de la arena al montarse). El viaje al pueblo CAMBIA DE
			# ESCENA y se lleva por delante nuestro nodo vacio: si ya no esta, uno nuevo.
			if not is_instance_valid(_sim._hueco):
				_sim._hueco = Node.new()
				_sim.get_tree().root.add_child(_sim._hueco)
			_sim.get_tree().current_scene = _sim._hueco
			h.queue_free()
	if habia_pueblo:
		await _sim.piloto_sim._esperar(2)
		_rehacer_arena = true
	if _sim.piloto_sim._ver:
		# QUE SE QUEDA COLGADO tras cada pelea (por clase y nombre de script), lo mas numeroso
		var cuenta: Dictionary = {}
		for n in _sim.get_tree().root.find_children("*", "", true, false):
			var sc = n.get_script()
			var k: String = n.get_class() + (":" + sc.resource_path.get_file() if sc != null else "")
			cuenta[k] = int(cuenta.get(k, 0)) + 1
		var ks: Array = cuenta.keys()
		ks.sort_custom(func(a, b): return cuenta[a] > cuenta[b])
		for h in _sim.get_tree().root.get_children():
			print("   [raiz] %s (%s) escena=%s hijos=%d" % [h.name, h.get_class(), h.scene_file_path, h.find_children("*", "", true, false).size()])
		print("   [nodos tras la pelea] total %d: %s" % [_sim.get_tree().root.find_children("*", "", true, false).size(),
			", ".join(ks.slice(0, 12).map(func(k): return "%s=%d" % [k, cuenta[k]]))])
	if _rehacer_arena or not Game.arena_mapa.es_arena() or not is_instance_valid(_sim.sala.jugador):
		_rehacer_arena = false
		await _sim.sala.remontar(Game.reloj_pisos.PISO_ARENA)
