# ============================================================
# EL PUZLE DE LAS RUINAS EN LA SALA (10/12; sustituye a la palanca de la fase 6b; memoria ruinas-puzle-mecanismos-pared).
# Hijo "Puzle" de Net/Ruinas. TODO LO DECIDE LA SALA: los juegos piden (tirar) y pintan lo que ella manda (_estado).
# En cada apertura de una ruina (net_ruinas.abrir) elige UN TIPO al azar entre los que caben (pesos MODOS; el jefe: "no
# mezcles tantas cosas", "repartidos por las habitaciones"):
#   simple     una espada o una antorcha en la pared de alguna sala, o una placa: la activas / la pisas y se abre
#   libros     una estanteria en varias salas (2-3), UNA buena: la nota (otra sala) dice hacia donde esta; las malas
#              DISPARAN UN DARDO al que tira (DARDO de su vida maxima, sin matar) y se quedan tiradas
#   palancas   3-4 palanquitas seguidas en la pared de la sala del puzle: suben y bajan libres y abre la COMBINACION
#              buena (la nota la dice con un acertijo)
#   placas     pisar las 3 placas EN ORDEN (la nota, con acertijo); fallar: todas arriba y dardo al que piso
#   juntos     (2+ jugadores en el piso) dos placas a la vez, con alguien encima de cada una
# ids: 0..9 los sitios de pared, 10..12 las placas, 20..23 las palanquitas (scripts/world/piso/ruinas_mecanismos.gd).
# Numeros en balance/constantes.csv. Sin class_name: por preload.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Acertijo := preload("res://scripts/world/ruinas_acertijo.gd")
const _Sitios := preload("res://scripts/world/ruinas_puzle_sitios.gd")
const GLIFOS := ["sol", "luna", "ojo"]

const MODOS := {"simple": 30, "libros": 25, "palancas": 25, "placas": 25, "juntos": 30}   # pesos (juntos: 2+ jugadores)
const JUNTOS := 2           # placas a la vez en "juntos"
const LIBROS := 3           # estanterias (como mucho; una por sala)
const ALCANCE := 96.0       # px de la sombra al mecanismo para que la sala te deje tirar
const DARDO := 0.10         # lo que quita el dardo: parte de la vida maxima de cada personaje del equipo (nunca mata)
const MIRAR := 0.1          # cada cuanto mira la sala quien pisa las placas
const PLACA := 10
const PALANCA := 20

var _e: Dictionary = {}   # (sala) piso -> {"i", "ap", "modo", "sitios", "orden", "hechos", "abajo", "pisadas", "nota", "nota_c", "hecho"}
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _ap: int = 0   # numero de apertura (los juegos rehacen sus nodos cuando cambia)
var forzar_modo: String = ""   # (pruebas) RUINAS_PUZLE=<modo>


func _ready() -> void:
	_rng.randomize()
	forzar_modo = OS.get_environment("RUINAS_PUZLE")


# ------------------------------------------------------------
#  LA SALA
# ------------------------------------------------------------
# (net_ruinas.abrir) La ruina i del piso p se abre: puzle NUEVO (sitios, tipo y solucion), con los que hay en el piso
# AHORA (conectados y en este piso: el modo "juntos" solo si sois 2 o mas).
func empezar(p: int, pv: Node, i: int) -> void:
	_e.erase(p)
	var gen = pv.gen if pv != null else null
	if gen == null or int(gen.ruinas[i].get("cofre", -1)) < 0:
		return
	var sit: Dictionary = _Sitios.elegir(gen, i, _rng)
	var pared: Array = sit["pared"]
	var placas: Array = sit["placas"]
	var palancas: Array = sit["palancas"]
	var jugadores: int = Net.peers_en("piso:%d" % p).size()
	var con_nota: bool = sit["nota"] != Vector2i(-1, -1)
	var caben: Array = []
	if not pared.is_empty() or not placas.is_empty():
		caben.append("simple")
	if pared.size() >= 2 and con_nota:
		caben.append("libros")
	if palancas.size() >= 3 and con_nota:
		caben.append("palancas")
	if placas.size() >= 2 and con_nota:
		caben.append("placas")
	if placas.size() >= JUNTOS and jugadores >= 2:
		caben.append("juntos")
	if caben.is_empty():
		return
	var modo: String = forzar_modo if caben.has(forzar_modo) else _al_azar(caben)
	_ap += 1
	var e: Dictionary = {"i": i, "ap": _ap, "modo": modo, "sitios": {}, "orden": [], "hechos": [], "abajo": [],
		"pisadas": [], "nota": "", "nota_c": sit["nota"], "hecho": false}
	var si: Dictionary = e["sitios"]   # id -> [celda, tipo o glifo]: SOLO lo que sale esta vez
	match modo:
		"simple":
			if not pared.is_empty() and (placas.is_empty() or _rng.randf() < 0.7):
				si[0] = [pared[_rng.randi_range(0, pared.size() - 1)], "espada" if _rng.randf() < 0.5 else "antorcha"]
				e["orden"] = [0]
			else:
				si[PLACA] = [placas[_rng.randi_range(0, placas.size() - 1)], GLIFOS[_rng.randi_range(0, 2)]]
				e["orden"] = [PLACA]
		"libros":
			var cuales: Array = pared.slice(0, LIBROS)   # (ya vienen barajadas: una por sala)
			for k in cuales.size():
				si[k] = [cuales[k], "libro"]
			var bueno: Array = _libro_bueno(cuales)
			e["orden"] = [bueno[0]]
			e["nota"] = _Acertijo.texto_libros(bueno[1], _rng.randi())
		"palancas":
			var patron: Array = []
			while not patron.has(true):   # (todas arriba es como empiezan: no vale)
				patron.clear()
				for _k in palancas.size():
					patron.append(_rng.randf() < 0.5)
			for k in palancas.size():
				si[PALANCA + k] = [palancas[k], "palanquita"]
				if patron[k]:
					e["orden"].append(PALANCA + k)   # las que tienen que quedar BAJADAS
			e["nota"] = _Acertijo.texto_palancas(patron, _rng.randi())
		"placas", "juntos":
			var glifos: Array = GLIFOS.duplicate()
			_barajar(glifos)
			var n: int = placas.size() if modo == "placas" else JUNTOS
			for k in n:
				si[PLACA + k] = [placas[k], glifos[k]]
			if modo == "placas":
				var ids: Array = si.keys()
				e["orden"] = _barajar(ids)
				var nombres: Array = []
				for id in e["orden"]:
					nombres.append(si[id][1])
				e["nota"] = _Acertijo.texto(nombres, _rng.randi())
			else:
				e["nota"] = _Acertijo.texto_juntos(JUNTOS)
	_e[p] = e
	print("[ruinas] puzle de la ruina %d del piso %d (%d jugadores): %s %s" % [i, p, jugadores, modo, str(e["orden"])])
	_difundir(p, pv, "")


# La buena de las estanterias: una que este MAS a un lado que todas las demas (asi la nota puede decir hacia donde).
# [indice, rumbo]
func _libro_bueno(cuales: Array) -> Array:
	var opciones: Array = []
	for k in cuales.size():
		var c: Vector2i = cuales[k]
		for rumbo in ["oeste", "este", "norte", "sur"]:
			var mas: bool = true
			for o in cuales:
				if o == c:
					continue
				match rumbo:
					"oeste": mas = mas and c.x < o.x
					"este": mas = mas and c.x > o.x
					"norte": mas = mas and c.y < o.y
					"sur": mas = mas and c.y > o.y
			if mas:
				opciones.append([k, rumbo])
	return opciones[_rng.randi_range(0, opciones.size() - 1)] if not opciones.is_empty() else [0, "oeste"]


# (net_ruinas._cerrar) Se acabo.
func olvidar(p: int) -> void:
	_e.erase(p)


# (net_ruinas.mandar_a) Quien llega: como esta ahora.
func mandar_a(peer: int, lugar: String) -> void:
	var p: int = int(lugar.substr(5)) if lugar.begins_with("piso:") else -1
	if _e.has(p):
		_estado.rpc_id(peer, lugar, int(_e[p]["i"]), _vista(_e[p]), "")


func _al_azar(caben: Array) -> String:
	var total: int = 0
	for c in caben:
		total += int(MODOS[c])
	var t: int = _rng.randi_range(1, total)
	for c in caben:
		t -= int(MODOS[c])
		if t <= 0:
			return c
	return caben[0]


func _barajar(a: Array) -> Array:
	for j in range(a.size() - 1, 0, -1):
		var o: int = _rng.randi_range(0, j)
		var x = a[j]
		a[j] = a[o]
		a[o] = x
	return a


func _vista(e: Dictionary) -> Dictionary:
	var abajo: Array = (e["abajo"] as Array).duplicate()
	for id in e["hechos"]:
		if not abajo.has(id):
			abajo.append(id)
	for id in e["pisadas"]:
		if not abajo.has(id):
			abajo.append(id)
	return {"ap": e["ap"], "sitios": e["sitios"], "nota_c": e["nota_c"], "abajo": abajo, "nota": e["nota"],
		"hecho": e["hecho"]}


# aviso: "" nada; si no, el texto que sale en la esquina a todos los del piso.
func _difundir(p: int, pv: Node, aviso: String) -> void:
	var e: Dictionary = _e[p]
	var lugar: String = "piso:%d" % p
	for peer in Net.peers_en(lugar):
		_estado.rpc_id(peer, lugar, int(e["i"]), _vista(e), aviso)


# Un tiron de un mecanismo de la pared (ya comprobado que llega).
func _tiron(p: int, pv: Node, id: int, quien: int) -> void:
	var e: Dictionary = _e[p]
	match String(e["modo"]):
		"simple":
			_resuelto(p, pv)
		"libros":
			if id == int(e["orden"][0]):
				_resuelto(p, pv)
				return
			(e["abajo"] as Array).append(id)   # la mala se queda tirada
			_dardo(quien)
			_difundir(p, pv, "¡Un dardo sale de la estantería!")
		"palancas":
			var abajo: Array = e["abajo"]
			if abajo.has(id):
				abajo.erase(id)
			else:
				abajo.append(id)
			var bien: bool = abajo.size() == (e["orden"] as Array).size()
			for o in e["orden"]:
				bien = bien and abajo.has(o)
			if bien:
				_resuelto(p, pv)
			else:
				_difundir(p, pv, "")


# Una placa nueva pisada en el modo "placas": buena, avanza; mala, todas arriba y dardo.
func _paso(p: int, pv: Node, id: int, quien: int) -> void:
	var e: Dictionary = _e[p]
	var hechos: Array = e["hechos"]
	if hechos.has(id):
		return
	if e["orden"][hechos.size()] == id:
		hechos.append(id)
		if hechos.size() == (e["orden"] as Array).size():
			_resuelto(p, pv)
		else:
			_difundir(p, pv, "")
		return
	print("[ruinas] %d falla el orden de las placas de la ruina %d: vuelven arriba y dardo" % [quien, int(e["i"])])
	hechos.clear()
	_dardo(quien)
	_difundir(p, pv, "Clac. Las losas vuelven a su sitio... y un dardo silba desde el muro.")


func _resuelto(p: int, pv: Node) -> void:
	var e: Dictionary = _e[p]
	e["hecho"] = true
	match String(e["modo"]):
		"simple", "placas", "juntos":
			e["hechos"] = (e["sitios"] as Dictionary).keys()
		"libros":
			(e["abajo"] as Array).append(e["orden"][0])
	_difundir(p, pv, "Algo pesado se mueve en las ruinas.")
	get_parent().soltar_barrotes(p, int(e["i"]))


# EL DARDO: DARDO de la vida maxima a cada personaje de su equipo, sin bajar de 1. Lo cambia la sala en su ficha y se lo
# empuja a su juego (net_ficha.en_la_ficha).
func _dardo(peer: int) -> void:
	var identidad: String = String(Net._identidades.get(peer, ""))
	if identidad.is_empty() or Net.ficha == null:
		return
	var jd: JugadorData = Net.cartera._ficha(identidad)
	if jd == null:
		return
	print("[ruinas] dardo a %d" % peer)
	Net.ficha.en_la_ficha(identidad, func():
		for pj in jd.equipo:
			var tope: float = Game.numeros_jugador.player_max_hp(pj)
			var hp: float = tope if pj.current_hp < 0.0 else pj.current_hp
			pj.current_hp = maxf(1.0, hp - tope * DARDO), "")


# Las placas: quien tiene la sombra encima (cada MIRAR s).
func _process(delta: float) -> void:
	if not Net.es_host or _e.is_empty():
		return
	_t += delta
	if _t < MIRAR:
		return
	_t = 0.0
	for p in _e.keys():
		var e: Dictionary = _e[p]
		if bool(e["hecho"]):
			continue
		var con_placas: Array = []
		for id in e["sitios"]:
			if int(id) >= PLACA and int(id) < PALANCA:
				con_placas.append(int(id))
		if con_placas.is_empty():
			continue
		var pv: Node = get_parent()._suelo_de(p)
		var encima: Dictionary = {}   # id -> peer
		var lugar: String = "piso:%d" % p
		for peer in Net.peers_en(lugar):
			var sm: Dictionary = Net.mover._sombras.get(peer, {})
			if sm.is_empty() or String(sm["lugar"]) != lugar or not is_instance_valid(sm["cuerpo"]):
				continue
			var c := Vector2i(((sm["cuerpo"] as Node2D).global_position / float(DungeonGenerator.CELDA)).floor())
			for id in con_placas:
				if e["sitios"][id][0] == c:
					encima[id] = peer
		var antes: Array = e["pisadas"]
		var ahora: Array = encima.keys()
		ahora.sort()
		if ahora == antes:
			continue
		e["pisadas"] = ahora
		match String(e["modo"]):
			"simple":
				_resuelto(p, pv)
			"juntos":
				if ahora.size() >= con_placas.size():
					_resuelto(p, pv)
				else:
					_difundir(p, pv, "")
			"placas":
				var nueva: int = -1
				for id in ahora:
					if not antes.has(id) and not (e["hechos"] as Array).has(id):
						nueva = id
				if nueva >= 0:
					_paso(p, pv, nueva, int(encima[nueva]))
				else:
					_difundir(p, pv, "")


func _mecs_de(pv: Node) -> Node:
	var geo = pv.get("_geo") if pv != null else null
	var b = (geo as Node).get_node_or_null("RuinasBarrotes") if geo != null else null
	return b.mecs if b != null else null


# ------------------------------------------------------------
#  LOS JUEGOS
# ------------------------------------------------------------
# (su juego) Tirar de un mecanismo de la pared: se le pide a la sala.
func tirar(i: int, id: int) -> void:
	if not Net.activo or multiplayer.multiplayer_peer == null:
		return
	_pedir_mecanismo.rpc_id(1, i, id)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_mecanismo(i: int, id: int) -> void:
	if not Net.es_host:
		return
	var peer: int = multiplayer.get_remote_sender_id()
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	if not lugar.begins_with("piso:"):
		return
	var p: int = int(lugar.substr(5))
	var e: Dictionary = _e.get(p, {})
	if e.is_empty() or int(e["i"]) != i or bool(e["hecho"]) or (id >= PLACA and id < PALANCA) \
			or not (e["sitios"] as Dictionary).has(id):
		return   # otra ruina, ya resuelto, una placa (esas se pisan) o uno que no sale
	if String(e["modo"]) != "palancas" and (e["abajo"] as Array).has(id):
		return   # ya tirado (las palanquitas si suben y bajan)
	var pv: Node = get_parent()._suelo_de(p)
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	var donde: Vector2 = pv.gen.centro_px(e["sitios"][id][0]) if pv != null else Vector2.INF
	if pv == null or sm.is_empty() or not is_instance_valid(sm["cuerpo"]) \
			or (sm["cuerpo"] as Node2D).global_position.distance_to(donde) > ALCANCE:
		print("[ruinas] %d pide el mecanismo %d de la ruina %d sin llegar a el: no" % [peer, id, i])
		return
	_tiron(p, pv, id, peer)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _estado(lugar: String, i: int, vista: Dictionary, aviso: String) -> void:
	var m: Node = null
	for _n in 300:
		if Net._mi_lugar != lugar:
			return
		m = _mecs_aqui()
		if m != null:
			break
		await get_tree().process_frame
	if m == null:
		return
	m.aplicar(i, vista)
	if aviso != "":
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("mostrar_aviso_esquina"):
			hud.mostrar_aviso_esquina(aviso, 3.5)


func _mecs_aqui() -> Node:
	return _mecs_de(get_tree().get_first_node_in_group("dungeon_floor"))
