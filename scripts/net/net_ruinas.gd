# ============================================================
#  net_ruinas.gd  (hijo de Net: /root/Net/Ruinas; sin class_name, net.gd lo carga por preload)
#  LAS RUINAS EN LA SALA (fase 4, 09/12; memoria ideas-mazmorra-tras-optimizacion). El reloj y el dado los lleva LA SALA
#  por piso; los juegos solo abren y cierran su tapon (scripts/world/piso/ruinas_tapon.gd) cuando ella lo dice.
#   - Cada CICLO, si el piso no tiene ninguna abierta, PROB de abrir una cerrada al azar (si puede, otra que la ultima).
#   - Abierta sin nadie: a los DENTRO segundos se CIERRA SIN AVISO.
#   - La cuenta de DENTRO empieza con el PRIMERO que entra y vale para todos; al acabar TIEMBLA y quedan AVISO segundos.
#     Al cerrarse, quien siga dentro (su huella: suelo, muro y tapon) MUERE.
#   - Al congelarse el piso (servidor_pisos.desmontar) se olvida: vuelve a montarse con todas cerradas y el ciclo de cero.
#  Los numeros, en balance/constantes.csv. Prueba: tools/prueba_ruinas_dos.tscn (2 jugadores).
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")

const CICLO := 600.0    # cada cuanto se tira el dado en un piso sin ninguna abierta
const PROB := 0.25      # la tirada
const DENTRO := 600.0   # abierta: lo que dura (desde que entra el primero; sin nadie, desde que se abre)
const AVISO := 120.0    # tras el temblor, lo que queda para salir
const LATIDO := 0.5
const _Bichos := preload("res://scripts/world/piso/ruinas_bichos.gd")
const ALCANCE_PALANCA := 96.0   # (6b) px de la sombra a la palanca para que la sala te deje tirar
const ALCANCE_COFRE := 96.0     # (6d) lo mismo con un cofre
const _CofresSala := preload("res://scripts/net/red/ruinas_cofres_sala.gd")

enum { NADA, ABIERTA, OCUPADA, AVISANDO }

# Las PRUEBAS los acortan (los de verdad son las constantes).
var ciclo: float = CICLO
var prob: float = PROB
var dentro: float = DENTRO
var aviso: float = AVISO

var _pisos: Dictionary = {}   # (sala) piso_red -> {"fase", "i", "t", "ciclo", "ultima"}
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _en: Dictionary = {}   # (sala) peer -> estaba dentro de una ruina en el ultimo latido (lo que vale si ya no tiene sombra)
var aplastado: bool = false
var botin: Node   # (6d) abrir el botin en el pueblo: net_ruinas_botin.gd
var _aperturas: int = 0   # (pruebas) con RUINAS_PRUEBA solo se puebla la primera (en la segunda A anda dentro sin pelear)   # (las pruebas) la sala me ha dicho que me quede dentro


func _ready() -> void:
	_rng.randomize()
	botin = preload("res://scripts/net/net_ruinas_botin.gd").new()
	botin.name = "Botin"
	add_child(botin)
	var dev: Node = preload("res://scripts/net/net_ruinas_dev.gd").new()   # (09/12) el panel abre una ruina ya
	dev.name = "Dev"
	add_child(dev)
	if OS.get_environment("RUINAS_PRUEBA") == "1":   # tools/prueba_ruinas_dos (le llega a la sala y a B)
		ciclo = 2.0
		prob = 0.0   # (09/12) la primera la abre el boton del panel (net_ruinas_dev.gd); despues, el dado seguro
		dentro = 25.0   # (09/12) caben los paseos de A contra los barrotes
		aviso = 6.0


# ------------------------------------------------------------
#  LA SALA
# ------------------------------------------------------------
func _process(delta: float) -> void:
	if not Net.es_host or Net.servidor == null or Net.servidor._pausado:
		return
	_t += delta
	if _t < LATIDO:
		return
	var dt: float = _t
	_t = 0.0
	var vivos: Array = Net.servidor.pisos()
	for p in _pisos.keys():
		if not vivos.has(p):
			_pisos.erase(p)   # congelado: al volver, todas cerradas
	_apuntar_dentro(vivos)
	for p in vivos:
		var pv: Node = _suelo_de(p)
		if pv == null or pv.gen == null or (pv.gen.ruinas as Array).is_empty():
			continue
		if not _pisos.has(p):
			_pisos[p] = {"fase": NADA, "i": -1, "t": 0.0, "ciclo": 0.0, "ultima": -1}
		_latir(p, pv, _pisos[p], dt)
		_Bichos.barrer(pv, int(_pisos[p]["i"]) if int(_pisos[p]["fase"]) != NADA else -1)   # (09/12) los que estaban en pelea al cerrarse


func _latir(p: int, pv: Node, s: Dictionary, dt: float) -> void:
	match int(s["fase"]):
		NADA:
			s["ciclo"] += dt
			if s["ciclo"] < ciclo:
				return
			s["ciclo"] = 0.0
			if _rng.randf() < prob:
				abrir(p, _elegir(pv.gen.ruinas.size(), int(s["ultima"])))
		_:
			if not bool(s.get("poblada", true)):
				_poblar_si_toca(pv, s)
			_latir_abierta(p, pv, s, dt)


func _latir_abierta(p: int, pv: Node, s: Dictionary, dt: float) -> void:
	match int(s["fase"]):
		ABIERTA:
			s["t"] += dt
			if not dentro_de(p, pv, int(s["i"])).is_empty():
				s["fase"] = OCUPADA
				s["t"] = 0.0
				_tirar_cofres(p, pv, s)   # (6d) cuantos cofres, por los que hay en el piso
			elif s["t"] >= dentro:
				_cerrar(p, pv, s)   # nadie ha entrado: sin aviso
		OCUPADA:
			s["t"] += dt
			if s["t"] >= dentro:
				s["fase"] = AVISANDO
				s["t"] = 0.0
				_difundir(p, int(s["i"]), AVISANDO, aviso)
		AVISANDO:
			s["t"] += dt
			if s["t"] >= aviso:
				for peer in dentro_de(p, pv, int(s["i"])):
					_aplastado.rpc_id(peer)
				_cerrar(p, pv, s)


# (6c) En cuanto su tapon acaba de abrirse en la sala (antes su sitio aun choca como roca): sus bichos, una vez.
func _poblar_si_toca(pv: Node, s: Dictionary) -> void:
	var listo: Array = [false]
	_tapon_de(pv, func(t): listo[0] = t.estado(int(s["i"])) == 3)   # (ruinas_tapon: ABIERTA)
	if listo[0]:
		s["poblada"] = true
		_Bichos.poblar(pv, int(s["i"]), s["guardian"])


func _elegir(n: int, ultima: int) -> int:
	if n <= 1:
		return 0
	var i: int = _rng.randi_range(0, n - 2)
	return i + 1 if i >= ultima and ultima >= 0 else i


# (sala) Abre la ruina i del piso p (tambien la usan las pruebas y el panel).
func abrir(p: int, i: int) -> void:
	var pv: Node = _suelo_de(p)
	if pv == null:
		return
	_aperturas += 1
	var poblar: bool = not (OS.get_environment("RUINAS_PRUEBA") == "1" and _aperturas > 1)
	_pisos[p] = {"fase": ABIERTA, "i": i, "t": 0.0, "ciclo": 0.0, "ultima": i, "barrotes": false, "poblada": not poblar,
		"cofres": 0, "abiertos": [], "quien": [], "guardian": []}
	_cofres_de(pv, func(c): c.poner(i, 0, []))
	_tapon_de(pv, func(t): t.abrir(i))
	_barrotes_de(pv, func(b): b.cerrar_ya(i))   # (6b) cada apertura, el puzle de nuevo
	_difundir(p, i, ABIERTA, 0.0)


func _cerrar(p: int, pv: Node, s: Dictionary) -> void:
	var i: int = s["i"]
	s["fase"] = NADA
	s["i"] = -1
	s["t"] = 0.0
	s["ciclo"] = 0.0
	_tapon_de(pv, func(t): t.cerrar(i))
	_barrotes_de(pv, func(b): b.cerrar_ya(i))
	s["barrotes"] = false
	s["cofres"] = 0
	_cofres_de(pv, func(c): c.poner(i, 0, []))
	_Bichos.quitar(pv, i)   # (6c) sus bichos se van con ella
	_difundir(p, i, NADA, 0.0)


# Los que estan en la huella de la ruina i (por su sombra en la sala; tambien en plena pelea: alli no se anda).
func dentro_de(p: int, pv: Node, i: int) -> Array:
	var out: Array = []
	var lugar: String = "piso:%d" % p
	var cel: float = float(DungeonGenerator.CELDA)
	for peer in Net.peers_en(lugar):
		var sm: Dictionary = Net.mover._sombras.get(peer, {})
		if sm.is_empty() or String(sm["lugar"]) != lugar or not is_instance_valid(sm["cuerpo"]):
			continue
		var c := Vector2i(((sm["cuerpo"] as Node2D).global_position / cel).floor())
		if int(pv.gen.ruina_de.get(c, -1)) == i:
			out.append(peer)
	return out


# (sala) Quien esta dentro de alguna ruina (abierta o no). Los que ya no estan en un piso (acaban de caer o de subir)
# conservan lo ultimo: la muerte puede llegar despues de su cambio de lugar.
func _apuntar_dentro(vivos: Array) -> void:
	for peer in _en.keys():
		if String((Net._peers.get(peer, {}) as Dictionary).get("lugar", "")).begins_with("piso:"):
			_en.erase(peer)
	for p in vivos:
		var pv: Node = _suelo_de(p)
		if pv == null or pv.gen == null or (pv.gen.ruinas as Array).is_empty():
			continue
		for peer in Net.peers_en("piso:%d" % p):
			_en[peer] = _ruina_de(peer, p, pv) >= 0


# (sala) La ruina donde esta su sombra en el piso p (-1: fuera o sin sombra).
func _ruina_de(peer: int, p: int, pv: Node) -> int:
	var lugar: String = "piso:%d" % p
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	if sm.is_empty() or String(sm["lugar"]) != lugar or not is_instance_valid(sm["cuerpo"]):
		return -1
	var c := Vector2i(((sm["cuerpo"] as Node2D).global_position / float(DungeonGenerator.CELDA)).floor())
	return int(pv.gen.ruina_de.get(c, -1))


# (sala, fase 5) Lo que pierde 'peer' al caer: si estaba dentro de unas ruinas, TODO. Su sombra si aun la tiene en un
# piso; si no, lo del ultimo latido.
func fraccion_de(peer: int) -> float:
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	var dentro_ahora: bool = bool(_en.get(peer, false))
	if lugar.begins_with("piso:"):
		var pv: Node = _suelo_de(int(lugar.substr(5)))
		var sm: Dictionary = Net.mover._sombras.get(peer, {})
		if pv != null and pv.gen != null and not sm.is_empty() and String(sm["lugar"]) == lugar and is_instance_valid(sm["cuerpo"]):
			dentro_ahora = _ruina_de(peer, int(lugar.substr(5)), pv) >= 0
	if dentro_ahora:
		print("[ruinas] %d cae dentro de las ruinas: lo pierde todo" % peer)
	return Game.muerte.RUINAS_PERDIDA if dentro_ahora else Game.muerte.MUERTE_PERDIDA


# (su juego) ¿Estoy dentro de unas ruinas? Solo para contarme cuanto pierdo: lo que se quita lo decide la sala.
func yo_dentro() -> bool:
	var suelo: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var jug := get_tree().get_first_node_in_group("player") as Node2D
	if suelo == null or jug == null or suelo.get("gen") == null:
		return false
	return suelo.gen.ruina_de.has(Vector2i((jug.global_position / float(DungeonGenerator.CELDA)).floor()))


# (sala) El suelo (dungeon_floor) del piso p: el que lleva el generador y el tapon.
func _suelo_de(p: int) -> Node:
	var v: PisoVivo = Net.servidor.piso(p) if Net.servidor != null else null
	return v.primero(&"dungeon_floor") if v != null else null


func estado(p: int) -> Dictionary:
	return _pisos.get(p, {})


func _difundir(p: int, i: int, fase: int, restan: float) -> void:
	for peer in Net.peers_en("piso:%d" % p):
		_ruina.rpc_id(peer, "piso:%d" % p, i, fase, restan, false)


# Quien llega a un piso (net._pedir_suelo): lo que ya esta abierto, sin animacion.
func mandar_a(peer: int, lugar: String) -> void:
	if not lugar.begins_with("piso:"):
		return
	var s: Dictionary = _pisos.get(int(lugar.substr(5)), {})
	if s.is_empty() or int(s["fase"]) == NADA:
		return
	var restan: float = maxf(0.0, aviso - float(s["t"])) if int(s["fase"]) == AVISANDO else 0.0
	_ruina.rpc_id(peer, lugar, int(s["i"]), int(s["fase"]), restan, true)
	if bool(s.get("barrotes", false)):
		_barrotes.rpc_id(peer, lugar, int(s["i"]), true)
	if int(s.get("cofres", 0)) > 0:
		_cofres.rpc_id(peer, lugar, int(s["i"]), int(s["cofres"]), s["abiertos"])


func _barrotes_de(piso: Node, hacer: Callable) -> void:
	var geo = piso.get("_geo") if piso != null else null
	var b = (geo as Node).get_node_or_null("RuinasBarrotes") if geo != null else null
	if b != null:
		hacer.call(b)


# ------------------------------------------------------------
#  LA PALANCA (fase 6b): la pide su juego, la concede la sala, la ven todos
# ------------------------------------------------------------
func tirar_palanca(i: int) -> void:
	if not Net.activo or multiplayer.multiplayer_peer == null:
		_barrotes_de(get_tree().get_first_node_in_group("dungeon_floor"), func(b): b.abrir(i))   # (sin sala)
		return
	_pedir_palanca.rpc_id(1, i)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_palanca(i: int) -> void:
	if not Net.es_host:
		return
	var peer: int = multiplayer.get_remote_sender_id()
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	if not lugar.begins_with("piso:"):
		return
	var p: int = int(lugar.substr(5))
	var s: Dictionary = _pisos.get(p, {})
	if s.is_empty() or int(s["fase"]) == NADA or int(s["i"]) != i or bool(s.get("barrotes", false)):
		return   # cerrada, otra ruina o ya tirada
	var pv: Node = _suelo_de(p)
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	var pal: Array = [null]
	_barrotes_de(pv, func(b): pal[0] = b.palanca_de(i))
	if pal[0] == null or sm.is_empty() or not is_instance_valid(sm["cuerpo"]) 			or (sm["cuerpo"] as Node2D).global_position.distance_to((pal[0] as Node2D).global_position) > ALCANCE_PALANCA:
		print("[ruinas] %d pide la palanca de la ruina %d sin llegar a ella: no" % [peer, i])
		return
	s["barrotes"] = true
	_barrotes_de(pv, func(b): b.abrir(i))
	for pid in Net.peers_en(lugar):
		_barrotes.rpc_id(pid, lugar, i, false)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _barrotes(lugar: String, i: int, ya: bool) -> void:
	for _n in 300:
		if Net._mi_lugar != lugar:
			return
		if _barrotes_aqui() != null:
			break
		await get_tree().process_frame
	var b: Node = _barrotes_aqui()
	if b == null:
		return
	if ya:
		b.abiertos_ya(i)
	else:
		b.abrir(i)


func _barrotes_aqui() -> Node:
	var suelo: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var geo = suelo.get("_geo") if suelo != null else null
	return (geo as Node).get_node_or_null("RuinasBarrotes") if geo != null else null


func _tapon_de(piso: Node, hacer: Callable) -> void:
	var geo = piso.get("_geo") if piso != null else null
	var t = (geo as Node).get_node_or_null("RuinasTapon") if geo != null else null
	if t != null:
		hacer.call(t)


# ------------------------------------------------------------
#  LOS JUEGOS
# ------------------------------------------------------------
@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _ruina(lugar: String, i: int, fase: int, restan: float, ya: bool) -> void:
	# Al llegar, el piso puede no estar montado aun: se espera un poco.
	var t = null
	for _n in 300:
		if Net._mi_lugar != lugar:
			return
		t = _tapon_aqui()
		if t != null:
			break
		await get_tree().process_frame
	if t == null:
		return
	var bar: Node = _barrotes_aqui()
	if bar != null and (fase == NADA or (fase == ABIERTA and not ya)):
		bar.cerrar_ya(i)   # (6b) cada apertura, el puzle de nuevo
		var cof: Node = _cofres_aqui()
		if cof != null:
			cof.poner(i, 0, [])   # (6d) y sin cofres hasta que entre el primero
	match fase:
		NADA:
			t.cerrar(i)
			return
		ABIERTA, OCUPADA:
			if ya:
				t.abierta_ya(i)
			else:
				t.abrir(i)
			return
	if ya:
		t.abierta_ya(i)
	t.avisar(i)
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_aviso_esquina"):
		hud.mostrar_aviso_esquina("¡Las ruinas tiemblan! Se cerrarán en %d:%02d." % [int(restan) / 60, int(restan) % 60], 4.0)


func _tapon_aqui() -> Node:
	var suelo: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var geo = suelo.get("_geo") if suelo != null else null
	return (geo as Node).get_node_or_null("RuinasTapon") if geo != null else null


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _aplastado() -> void:
	if Game._muriendo:
		return
	aplastado = true
	Game.muerte.morir_jugador()
	Game.muerte.mensaje_muerte = "Las ruinas se han cerrado contigo dentro. " + Game.muerte.mensaje_muerte


# ------------------------------------------------------------
#  LOS COFRES (fase 6d): cuantos los tira la sala al entrar el primero; cada uno lo abre uno y se lo lleva todo, y cada
#  uno abre como mucho uno por apertura. Las cuentas: net/red/ruinas_cofres_sala.gd.
# ------------------------------------------------------------
func _tirar_cofres(p: int, pv: Node, s: Dictionary) -> void:
	var i: int = s["i"]
	var caben: Array = [0]
	_cofres_de(pv, func(c): caben[0] = c.caben(i))
	var lugar: String = "piso:%d" % p
	var n: int = mini(_CofresSala.cuantos(_rng, Net.peers_en(lugar).size()), int(caben[0]))
	s["cofres"] = n
	s["abiertos"] = []
	s["quien"] = []
	_cofres_de(pv, func(c): c.poner(i, n, []))
	print("[ruinas] la ruina %d del piso %d: %d cofres para %d jugadores" % [i, p, n, Net.peers_en(lugar).size()])
	for pid in Net.peers_en(lugar):
		_cofres.rpc_id(pid, lugar, i, n, [])


func abrir_cofre(i: int, k: int) -> void:
	if Net.activo and multiplayer.multiplayer_peer != null:
		_pedir_cofre.rpc_id(1, i, k)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_cofre(i: int, k: int) -> void:
	if not Net.es_host:
		return
	var peer: int = multiplayer.get_remote_sender_id()
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	if not lugar.begins_with("piso:"):
		return
	var p: int = int(lugar.substr(5))
	var s: Dictionary = _pisos.get(p, {})
	if s.is_empty() or int(s["fase"]) == NADA or int(s["i"]) != i or k < 0 or k >= int(s.get("cofres", 0)) 			or (s["abiertos"] as Array).has(k):
		return   # cerrada, otra ruina, ese no esta o ya lo han abierto
	if (s["quien"] as Array).has(peer):
		_cofre_no.rpc_id(peer, "Ya has abierto un cofre: los demás son para el resto.")
		return
	var pv: Node = _suelo_de(p)
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	var co: Array = [null]
	_cofres_de(pv, func(c): co[0] = c.cofre_de(i, k))
	if co[0] == null or sm.is_empty() or not is_instance_valid(sm["cuerpo"]) 			or (sm["cuerpo"] as Node2D).global_position.distance_to((co[0] as Node2D).global_position) > ALCANCE_COFRE:
		print("[ruinas] %d pide el cofre %d de la ruina %d sin llegar a el: no" % [peer, k, i])
		return
	(s["abiertos"] as Array).append(k)
	(s["quien"] as Array).append(peer)
	var dentro: Array = _CofresSala.contenido(_rng, _CofresSala.categoria(s["guardian"], pv), p)
	Net.cartera.cobrar_de(peer, "cofre_ruinas", dentro)
	print("[ruinas] %d abre el cofre %d de la ruina %d: %s" % [peer, k, i, str(dentro)])
	_cofres_de(pv, func(c): c.abrir(i, k))
	for pid in Net.peers_en(lugar):
		_cofre.rpc_id(pid, lugar, i, k)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _cofres(lugar: String, i: int, n: int, abiertos: Array) -> void:
	for _n in 300:
		if Net._mi_lugar != lugar:
			return
		if _cofres_aqui() != null:
			break
		await get_tree().process_frame
	var c: Node = _cofres_aqui()
	if c != null:
		c.poner(i, n, abiertos)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _cofre(lugar: String, i: int, k: int) -> void:
	var c: Node = _cofres_aqui()
	if c != null and Net._mi_lugar == lugar:
		c.abrir(i, k)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _cofre_no(texto: String) -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_aviso_esquina"):
		hud.mostrar_aviso_esquina(texto, 3.0)


func _cofres_de(piso: Node, hacer: Callable) -> void:
	var geo = piso.get("_geo") if piso != null else null
	var c = (geo as Node).get_node_or_null("RuinasCofres") if geo != null else null
	if c != null:
		hacer.call(c)


func _cofres_aqui() -> Node:
	var suelo: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var geo = suelo.get("_geo") if suelo != null else null
	return (geo as Node).get_node_or_null("RuinasCofres") if geo != null else null
