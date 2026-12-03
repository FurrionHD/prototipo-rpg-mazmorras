# ============================================================
# EL PILOTO: esperar, apuntar, objetivos, andar, pilotar, cargas y sitios
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/simulador_peleas.gd")

var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


var _ver := false
var _turnos: Dictionary = {}
var _acciones: Dictionary = {}
var _plan: Dictionary = {}
var _quieto: int = 0
var _pasos: int = 0
var _mejor_dist: float = INF
var _pos_antes: Vector2 = Vector2.ZERO
var _apuntes := 0
var _pociones: Dictionary = {}            # Combatant -> pociones que bebio o dio


func _esperar(n: int) -> void:
	for _i in n:
		await _sim.get_tree().process_frame


func _apuntar_accion(que: String) -> void:
	_acciones[que] = int(_acciones.get(que, 0)) + 1


# ------------------------------------------------------------
#  EL PILOTO
# ------------------------------------------------------------
func _vivos_elegibles() -> Array:
	return _sim.planes_sim._cb._enemies.filter(func(e): return e.is_alive() and not e.no_elegible())


func _fragiles(yo: Combatant) -> Array:
	return _sim.planes_sim._cb._aliados_vivos().filter(func(a): return a != yo and _sim.correr_sim._rol(a) in ["mago", "arquero"])


func _mas_cerca(de: Vector2, lista: Array) -> Combatant:
	var tm = _sim.planes_sim._cb.turno_mapa
	var mejor: Combatant = null
	var d: float = INF
	for e in lista:
		var dd: float = tm.pies_de(e).distance_to(de)
		if dd < d:
			d = dd
			mejor = e
	return mejor


# A QUIEN, segun el rol: el tanque al que mas cerca este de los fragiles; los demas, el que antes caiga (poca vida y
# cerca); nadie elegible (en las sombras...): el primero vivo, para tener hacia donde mirar.
func _objetivo(yo: Combatant, rol: String) -> Combatant:
	var tm = _sim.planes_sim._cb.turno_mapa
	var lista: Array = _vivos_elegibles()
	if lista.is_empty():
		for e in _sim.planes_sim._cb._enemies:
			if e.is_alive():
				return e
		return null
	if rol == "tanque":
		var fr: Array = _fragiles(yo)
		if not fr.is_empty():
			var mejor: Combatant = null
			var d: float = INF
			for e in lista:
				for f in fr:
					var dd: float = tm.pies_de(e).distance_to(tm.pies_de(f))
					if dd < d:
						d = dd
						mejor = e
			return mejor
		return _mas_cerca(tm.pies_de(yo), lista)
	var mejor2: Combatant = null
	var p_min: float = INF
	for e in lista:
		var p: float = e.current_hp / maxf(1.0, e.max_hp) * 100.0 + tm.pies_de(e).distance_to(tm.pies_de(yo)) * 0.25
		if p < p_min:
			p_min = p
			mejor2 = e
	return mejor2


func _soltar_teclas() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)


# Como un mando: la direccion con su fuerza (largo de 'dir', hasta 1).
# (Los move_* tienen zona muerta 0,5: Input.get_vector da 0 por debajo y estira lo de encima a 0..1.)
func _andar_hacia(dir: Vector2) -> void:
	_soltar_teclas()
	var f: float = clampf(dir.length(), 0.0, 1.0)
	if f <= 0.0:
		return
	dir = dir.normalized() * (0.51 + 0.49 * f)
	if dir.x > 0.0: Input.action_press("move_right", minf(1.0, dir.x))
	if dir.x < 0.0: Input.action_press("move_left", minf(1.0, -dir.x))
	if dir.y > 0.0: Input.action_press("move_down", minf(1.0, dir.y))
	if dir.y < 0.0: Input.action_press("move_up", minf(1.0, -dir.y))


func _pilotar() -> void:
	if int(_sim.planes_sim._cb._state) != 1:   # WAITING_PLAYER
		_soltar_teclas()
		return
	var yo: Combatant = _sim.planes_sim._cb._player
	if yo == null or not _sim.planes_sim._cb._aliados.has(yo):
		return
	var tm = _sim.planes_sim._cb.turno_mapa
	var turno_id: int = int(_turnos.get(yo, 0))
	var nuevo: bool = _plan.get("quien") != yo or _plan.get("turno", -2) != turno_id or _plan.get("hecho", false)
	var obj: Combatant = _plan.get("obj") if not nuevo and _plan.get("obj") != null and (_plan["obj"] as Combatant).is_alive() \
		else _objetivo(yo, _sim.correr_sim._rol(yo))
	if obj == null:
		return
	_sim.planes_sim._cb._target_idx = _sim.planes_sim._cb._enemies.find(obj)
	# 1) RECITANDO: la frase que toca (y al final, Lanzar hacia donde este ahora su objetivo)
	var cast: Control = _sim.planes_sim._cb._cast_box
	if cast != null and _sim.planes_sim._visible(cast):
		_soltar_teclas()
		if tm.hechizos_mapa.recolocando():
			var k: Dictionary = _sim.planes_sim._cb._casteos.get(yo, {})
			var sp_r = k.get("spell")
			var hacia: Vector2 = tm.pies_de(obj)
			if sp_r is SpellData and (sp_r as SpellData).forma_a_aliados:
				hacia = tm.pies_de(yo)
			tm.hechizos_mapa.arrastrar_recolocar(hacia)
		var sp = _sim.planes_sim._cb._cast_spell
		var idx: int = int(_sim.planes_sim._cb._cast_index)
		var botones: Array = _sim.planes_sim._botones(cast)
		if sp != null and idx < sp.frases.size():
			for b in botones:
				if b.text.ends_with(sp.frases[idx]):
					b.pressed.emit()
					return
		for b in botones:
			if not b.text.begins_with("◄"):
				b.pressed.emit()
				return
		return
	# 2) APUNTANDO una huella: al objetivo del plan (o al aliado, si es para los suyos)
	if tm.apuntado.esta_apuntando():
		_soltar_teclas()
		var ab: AbilityData = tm._apuntando
		var al: Combatant = _plan.get("aliado") if _plan.get("aliado") != null else yo
		var punto: Vector2 = tm.pies_de(al) if ab.forma_a_aliados else tm.pies_de(_plan.get("obj", obj) if _plan.get("obj") != null else obj)
		tm.apuntado.raton_simulado = punto
		tm._andando = false
		tm.apuntado._refrescar_apunte(punto)
		tm.apuntado._confirmar_apunte()
		_apuntes += 1
		if tm.apuntado.esta_apuntando() and _apuntes > 20:
			tm.apuntado._cancelar_apunte()
			_plan = {"que": "defender", "quien": yo, "turno": turno_id}
		return
	_apuntes = 0
	# 3) UN SUBMENU ABIERTO: el boton de lo planeado (o el aliado al que va)
	for caja in ["_spell_box", "_ability_box", "_objeto_box"]:
		var c: Control = _sim.planes_sim._cb.get(caja)
		if c != null and _sim.planes_sim._visible(c):
			_soltar_teclas()
			var nombre: String = _plan.get("nombre", "")
			var al2: Combatant = _plan.get("aliado") if _plan.get("aliado") != null else yo
			for b in _sim.planes_sim._botones(c):
				if nombre != "" and b.text.begins_with(nombre):
					b.pressed.emit()
					_apuntar_accion("%s %s" % [_sim.correr_sim._rol(yo), nombre])
					_sim.pelea_sim._eligio(yo, nombre)
					if _plan.get("que", "") == "objeto":
						_pociones[yo] = int(_pociones.get(yo, 0)) + 1
					var marca: String = _plan.get("marca", "")
					if marca != "":
						if not _sim.planes_sim._usado.has(yo):
							_sim.planes_sim._usado[yo] = {}
						_sim.planes_sim._usado[yo][marca] = true
					_plan["hecho"] = true
					return
				if b.text == al2.nombre or b.text.begins_with(al2.nombre + " "):
					b.pressed.emit()   # el aliado al que va
					return
			# no esta (sin mana, en recarga...): atras y a Atacar
			for b in _sim.planes_sim._botones(c):
				if b.text.begins_with("◄") or b.text.to_lower().contains("volver"):
					b.pressed.emit()
					break
			_plan = {"que": "atacar", "quien": yo, "turno": turno_id, "obj": obj}
			return
	# 4) EL MENU DE ACCIONES: plan del turno, andar y actuar
	var acciones_box: Control = _sim.planes_sim._cb._actions_box
	if acciones_box == null or not _sim.planes_sim._visible(acciones_box):
		return
	if nuevo:
		_plan = _sim.planes_sim._decidir(yo, obj, _sim.correr_sim._rol(yo))
		_plan["quien"] = yo
		_plan["turno"] = turno_id
		if not _plan.has("obj"):
			_plan["obj"] = obj
		obj = _plan["obj"]
		_sim.planes_sim._cb._target_idx = _sim.planes_sim._cb._enemies.find(obj)
		_pasos = 0
		_quieto = 0
		_mejor_dist = INF
		_pos_antes = tm.pies_de(yo)
		# ¿ME CAE ENCIMA LO QUE ESTA CARGANDO? (el «¡Apartate!»): fuera de su huella, SIEMPRE y TODOS (19/11, el: "los
		# jugadores si se apartan, incluso si tienen que saltarse algun turno para no recibir daño"; antes el tanque se
		# quedaba aguantando). Solo si no hay ningun sitio a salvo a su alcance, Defender donde esta.
		var sitio = _sitio_a_salvo(yo)
		if _plan.has("ir_a"):
			# EL GOLPE COLOCADO: su sitio ya es seguro y desde el llega
			_plan["huir_a"] = _plan["ir_a"]
			if (_plan["ir_a"] as Vector2).distance_to(tm.pies_de(yo)) > 2.0:
				_apuntar_accion("%s se coloca" % _sim.correr_sim._rol(yo))
		elif sitio != null:
			_plan["huir_a"] = sitio
			_apuntar_accion("%s se aparta" % _sim.correr_sim._rol(yo))
		elif _me_pilla_carga(yo) and _sim.planes_sim._cb._action_buttons.get(3) != null and not _sim.planes_sim._cb._action_buttons[3].disabled:
			_plan = {"que": "defender", "quien": yo, "turno": turno_id, "obj": obj}
			_apuntar_accion("%s aguanta" % _sim.correr_sim._rol(yo))
		# EL MAGO Y EL ARQUERO GUARDAN LA DISTANCIA: si tienen a alguien encima, un paso atras antes de nada.
		elif _sim.correr_sim._rol(yo) in ["mago", "arquero"] and not _plan.has("huir_a"):
			var atras = _sitio_lejos(yo)
			if atras != null:
				_plan["huir_a"] = atras
				_apuntar_accion("%s se aleja" % _sim.correr_sim._rol(yo))
		if _ver:
			var ver_plan: Dictionary = _plan.duplicate()
			ver_plan.erase("quien")
			for k in ["obj", "aliado"]:
				if ver_plan.get(k) != null:
					ver_plan[k] = (ver_plan[k] as Combatant).nombre
			print("   [piloto] %s turno %d plan %s | dist %.0f llega %s radio %.0f pies %s" % [yo.nombre, turno_id, str(ver_plan),
				tm.pies_de(yo).distance_to(tm.pies_de(obj)), str(tm.llega(yo, obj)), float(tm._radio), str(tm.pies_de(yo).round())])
	if _plan.has("huir_a"):
		var p0: Vector2 = tm.pies_de(yo)
		var meta: Vector2 = _plan["huir_a"]
		if p0.distance_to(meta) > 2.0 and _quieto < 6 and _pasos < 120:
			_quieto = _quieto + 1 if p0.distance_to(_pos_antes) < 0.5 else 0
			_pos_antes = p0
			_pasos += 1
			# frenando al llegar (el paso de un fotograma, a esta velocidad, son decenas de px)
			var paso: float = maxf(1.0, tm.VEL_PASEO * _sim.get_process_delta_time() * float(_sim.planes_sim._cb._vel_pelea))
			_andar_hacia((meta - p0).normalized() * clampf(p0.distance_to(meta) / paso, 0.05, 1.0))
			return
		_plan.erase("huir_a")
		_quieto = 0
		_pasos = 0
		_mejor_dist = INF
	# ¿a tiro? (de su objetivo, o del aliado si va a uno de los suyos)
	var hacia_quien: Combatant = _plan.get("aliado") if _plan.get("aliado") != null and _plan.get("que", "") != "objeto" else obj
	var a_tiro: bool
	var rango: float = float(_plan.get("rango", -1.0))
	if rango >= 0.0:
		a_tiro = tm.pies_de(yo).distance_to(tm.pies_de(hacia_quien)) <= rango
	else:
		a_tiro = tm.llega(yo, obj)
	if not a_tiro and _plan.get("que", "") != "defender":
		var p: Vector2 = tm.pies_de(yo)
		# Se para en cuanto deja de ACERCARSE (el circulo se acabo, o resbala contra algo).
		var dist: float = p.distance_to(tm.pies_de(hacia_quien))
		if dist > _mejor_dist - 0.5:
			_quieto += 1
		else:
			_quieto = 0
			_mejor_dist = dist
		_pasos += 1
		# SIN VOLVER A METERSE en lo que estan cargando (19/11): si el paso siguiente pisa una huella cargada, se para aqui y
		# Defender (prefiere perder el turno a comerse la carga).
		var dir: Vector2 = (tm.pies_de(hacia_quien) - p).normalized()
		var paso_v: float = maxf(4.0, tm.VEL_PASEO * _sim.get_process_delta_time() * float(_sim.planes_sim._cb._vel_pelea)) * 3.0
		if not _me_pilla_carga(yo, null, true) and _me_pilla_carga(yo, p + dir * paso_v, true):
			_apuntar_accion("%s no se mete" % _sim.correr_sim._rol(yo))
			_plan = _sim.planes_sim._plan_util(yo, turno_id, obj)
		elif _quieto < 6 and _pasos < 240:
			_andar_hacia(dir)
			return
		# SE HA ATASCADO CONTRA SU CUERPO sin llegar (19/11: el muñeco del piso 1, cualquiera que no se mueva): RODEARLE, a un
		# hueco libre de su alrededor mas cerca que donde esta. Una vez por turno.
		if not _plan.get("rodeado", false):
			_plan["rodeado"] = true
			var de: Vector2 = tm.pies_de(hacia_quien)
			var ahora: float = p.distance_to(de)
			var rodeo = _buscar_sitio(yo, func(q): return q.distance_to(de) < ahora - 8.0 and q.distance_to(de) > 12.0,
				func(q): return q.distance_to(de))
			if rodeo != null:
				_plan["huir_a"] = rodeo
				_quieto = 0
				_pasos = 0
				_mejor_dist = INF
				_apuntar_accion("%s rodea" % _sim.correr_sim._rol(yo))
				return
		# no llega (se acabo el circulo): algo util o Defender
		_plan = _sim.planes_sim._plan_util(yo, turno_id, obj)
	_soltar_teclas()
	if tm._andando:
		return   # parandose: un fotograma
	var ids := {"atacar": 0, "habilidad": 1, "magia": 2, "defender": 3, "objeto": 4}
	var que: String = _plan.get("que", "atacar")
	var b: BaseButton = _sim.planes_sim._cb._action_buttons.get(ids.get(que, 0))
	if b == null or b.disabled or not b.visible:
		if que != "atacar":
			b = _sim.planes_sim._cb._action_buttons.get(0)
			que = "atacar"
		if b == null or b.disabled:
			b = _sim.planes_sim._cb._action_buttons.get(3)
			que = "defender"
		if b == null or b.disabled:
			# EL SUELO DEL MENU: Pasar (el sexto boton, si no esta en el borde de la arena, donde seria Huir)
			b = _sim.planes_sim._cb._action_buttons.get(5)
			que = "pasar"
			if b == null or b.disabled or b.text != "Pasar":
				_apuntar_accion("%s pasar" % _sim.correr_sim._rol(yo))
				_sim.pelea_sim._eligio(yo, "pasar")
				_plan["hecho"] = true
				_sim.planes_sim._cb.acciones._accion_esperar()
				return
	if b != null and not b.disabled:
		if que in ["atacar", "defender", "pasar"]:
			_apuntar_accion("%s %s" % [_sim.correr_sim._rol(yo), que])
			_sim.pelea_sim._eligio(yo, que)
			_plan["hecho"] = true
		b.pressed.emit()


# ¿Me pilla (en 'pies', o donde estoy) alguna de las huellas que estan cargando los enemigos?
# 'holgado': con margen (para no volver a meterse); sin el, la medida justa (¿de verdad me pilla?).
func _me_pilla_carga(yo: Combatant, pies = null, holgado: bool = false) -> bool:
	var tm = _sim.planes_sim._cb.turno_mapa
	var formas: Array = []
	for e in _sim.planes_sim._cb._enemies:
		if e.is_alive():
			var d: Array = tm.caidos._cargas.get(e, [])
			if d.size() >= 3 and d[2] != null:
				formas.append(d[2])
	return not formas.is_empty() and tm.ia_mapa._en_peligro(yo, tm.pies_de(yo) if pies == null else pies, formas, holgado)


# Las huellas de lo que estan cargando los enemigos (fijas en el suelo); si me pilla alguna, el sitio mas cerca dentro de
# mi circulo de este turno que no pille ninguna (null = no hace falta, o no lo hay).
func _sitio_a_salvo(yo: Combatant):
	var tm = _sim.planes_sim._cb.turno_mapa
	var formas: Array = []
	for e in _sim.planes_sim._cb._enemies:
		if not e.is_alive():
			continue
		var d: Array = tm.caidos._cargas.get(e, [])
		if d.size() >= 3 and d[2] != null:
			formas.append(d[2])
	if formas.is_empty() or not tm.ia_mapa._en_peligro(yo, tm.pies_de(yo), formas):
		return null
	return _buscar_sitio(yo, func(p): return not tm.ia_mapa._en_peligro(yo, p, formas, true), func(p): return p.distance_to(tm.pies_de(yo)))


# EL QUE GUARDA LA DISTANCIA: si el enemigo mas cerca esta a menos de DIST_SEGURA, el sitio de su circulo que mas le
# aleje de el (null = no hace falta).
func _sitio_lejos(yo: Combatant):
	var tm = _sim.planes_sim._cb.turno_mapa
	var cerca: Combatant = _mas_cerca(tm.pies_de(yo), _sim.planes_sim._cb._enemies.filter(func(e): return e.is_alive()))
	if cerca == null or tm.pies_de(cerca).distance_to(tm.pies_de(yo)) >= Mod._TPlanesSim.DIST_SEGURA:
		return null
	var de: Vector2 = tm.pies_de(cerca)
	return _buscar_sitio(yo, func(p): return p.distance_to(de) > tm.pies_de(yo).distance_to(de) + 20.0,
		func(p): return -p.distance_to(de))


# El mejor punto (menor 'coste') de mi circulo que cumpla 'vale', donde se pueda estar.
func _buscar_sitio(yo: Combatant, vale: Callable, coste: Callable):
	var tm = _sim.planes_sim._cb.turno_mapa
	var cuerpo: Node2D = tm.cuerpo_de(yo)
	if cuerpo == null:
		return null
	var pies: Vector2 = tm.pies_de(yo)
	var radio: float = float(tm._radio)
	var mejor = null
	var mejor_c: float = INF
	for k in 24:
		var dir := Vector2.RIGHT.rotated(TAU * float(k) / 24.0)
		var dist: float = 20.0
		while dist <= radio:
			var p: Vector2 = pies + dir * dist
			var en_cuerpo: Vector2 = cuerpo.global_position + (p - pies)
			if tm._inicio.distance_to(en_cuerpo) <= radio and vale.call(p) and tm._puede_estar(en_cuerpo, cuerpo):
				var c: float = coste.call(p)
				if c < mejor_c:
					mejor_c = c
					mejor = p
			dist += 15.0
	return mejor
