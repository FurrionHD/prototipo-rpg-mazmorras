# ============================================================
#  net_mover.gd  (hijo de Net: Net.mover; sin class_name, net.gd lo carga por preload)
#  LA POSICION COMO LOS COMPETITIVOS, PASO 2a (07/12; memoria posicion-competitiva-plan): SOLO MIDE. Su juego apunta lo que
#  mueve al jugador en cada paso de fisica (teclas y lo que frena) y se lo manda a la sala cada LOTE pasos, con donde ha
#  quedado. La sala mueve con eso un CUERPO SOMBRA en su piso (el mismo modelo, scripts/core/mover/modelo_mover.gd, y sus
#  paredes) y mira cuanto se separa. No cambia nada del juego: es para saber si la sala puede mover el cuerpo IGUAL antes de
#  dejarla mandar. PASO 2b (07/12): lo que frena lo saca ELLA (peso, armadura, Agilidad y estados de su ficha y su cartera,
#  una vez por segundo; el suelo, en su piso donde esta la sombra) y cuenta cuando no coincide con lo que dice su juego.
#  Aun lo dice su juego: si va agotado y si esta dando un golpe (el aguante y el golpe pasan a la sala despues).
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Mover := preload("res://scripts/core/mover/modelo_mover.gd")
const _Montar := preload("res://scripts/core/game/ficha_montar.gd")
const _CarteraJd := preload("res://scripts/core/game/cartera_jd.gd")
const _Aguante := preload("res://scripts/net/red/aguante_sala.gd")   # (2c) el aguante del grupo, en la sala
const MULT_CADA_MS := 1000      # lo que frena de su ficha se recalcula cada segundo (no cambia mas deprisa)

const LOTE := 6                 # pasos por envio (10 al segundo a 60 de fisica)
const SALTO := 48.0             # mas que esto: no es error de andar, es que le han colocado (cambio de piso, recolocar)
const CONTAR_CADA_MS := 2000    # cada cuanto le cuenta la sala a cada uno como va su sombra
const MAX_POR_LOTE := 60        # (lo que se acepta de un golpe)
const SALTO_VALE_MS := 4000     # un salto solo vale si acaba de entrar al piso o de salir de una pelea (en ese rato)
# EL INTERRUPTOR DEL PASO 3-4 (07/12): con false la sala SOLO MIDE (no corrige a nadie ni cambia la posicion que reenvia).
# Apagado hasta cerrar lo que queda: en unas pasadas corregia de mas andando normal (saltos que su juego no marca: ¿la sombra
# se recrea?), y abrir el panel deja Net.ficha.trampas puesto para siempre (los saltos "del panel" valdrian siempre).
const MANDA := false

# PASO 3-4 (07/12): LA SALA MANDA. Tras cada lote contesta donde esta la sombra (_donde) y su juego se corrige por la
# diferencia (casi nunca: van clavados); a los demas les reenvia la posicion de la SOMBRA (net_jugadores._rel_estado), no
# la que diga su juego. Las velocidades base son las de la sala (modelo_mover.WALK...). Los SALTOS (entrar a un piso, que te
# recoloquen) aun los decide su juego: se cuentan y la sombra se pone donde dice (lo siguiente: que los haga la sala).

# --- su juego ---
var _lote: Array = []           # [dir, correr, sigilo, agotado, golpeando, vel_max (walk*mult*freno), sneak, run]
var _n: int = 0
var ultimo: Dictionary = {}     # lo que la sala dijo de mi sombra: {medio, max, saltos, n}
var _hist: Dictionary = {}      # paso -> donde quede (para corregirme con lo que diga la sala)
var _cuerpo: WeakRef = null     # mi jugador
var correcciones: int = 0       # cuantas veces me ha corregido la sala (y cuanto, la ultima)
var _salto: bool = false        # me acaban de colocar (recolocar): el siguiente paso lo dice
var _ultimo_fis: int = -1       # el ultimo paso de fisica en que anduve: si hay hueco (pelea, menu), lo siguiente es un SALTO
var _ult_pos: Vector2 = Vector2.INF   # donde acabe el paso anterior: si empiezo en otro sitio, algo me ha movido (un SALTO)
var ultima_correccion: float = 0.0

# --- la sala ---
var _sombras: Dictionary = {}   # peer -> {"cuerpo": CharacterBody2D, "lugar", "n", "suma", "max", "saltos", "t"}


# EN SU JUEGO, cada paso de fisica en un piso (player._physics_process): lo que acaba de mover.
func apuntar(dir: Vector2, correr: bool, sigilo: bool, agotado: bool, prm: Dictionary, pos: Vector2, cuerpo: Node2D = null) -> void:
	if cuerpo != null:
		_cuerpo = weakref(cuerpo)
	if not Net.cartera._hay_sala() or not Net._mi_lugar.begins_with("piso:"):
		_lote.clear()
		return
	# Un HUECO sin andar (una pelea, que mueve el cuerpo por su cuenta; un menu): el primer paso de despues es un salto.
	var f: int = Engine.get_physics_frames()
	if _ultimo_fis >= 0 and f - _ultimo_fis > 2:
		_salto = true
	_ultimo_fis = f
	var cu0 = _cuerpo.get_ref() if _cuerpo != null else null
	if cu0 != null and _ult_pos != Vector2.INF and pos.distance_to(_ult_pos) > float(prm.get("walk", 100.0)) * 2.0 / 60.0 * 3.0:
		_salto = true   # me he movido mas de lo que se anda en un paso: algo me ha colocado
	_ult_pos = pos
	if _hist.size() > 4000:
		_hist.clear()   # (la sala no contesta: no se guarda para siempre)
	_hist[_n + _lote.size()] = pos
	_lote.append([dir, correr, sigilo, agotado, bool(prm.get("golpeando", false)), float(prm.get("walk", 0.0)),
		float(prm.get("sneak", 1.0)), float(prm.get("run", 1.0)), float(prm.get("mult", 1.0)), float(prm.get("freno", 1.0)),
		pos, String(prm.get("choque", "")), (2 if Net.ficha.trampas else 1) if _salto else 0])
		# (donde quedo y con que choco en ESTE paso; y si fue un SALTO: 1, o 2 con las trampas del panel puestas)
	_salto = false
	if _lote.size() >= LOTE:
		_pasos.rpc_id(1, _n, var_to_bytes(_lote), pos)
		_n += _lote.size()
		_lote.clear()


@rpc("any_peer", "call_remote", "unreliable_ordered", Canal.MUNDO)
func _pasos(n0: int, paq: PackedByteArray, pos: Vector2) -> void:
	if not (Net.es_host and Net.soy_sala):
		return
	# Se andan en el siguiente PASO DE FISICA: move_and_slide fuera de el usa el tiempo del fotograma, no el de la fisica.
	_cola.append([multiplayer.get_remote_sender_id(), paq, pos, n0])


var _cola: Array = []   # (sala) lotes que esperan al paso de fisica: [peer, paq, pos]


func _physics_process(_delta: float) -> void:
	# Quien esta peleando (aunque no ande): al acabar, el salto de su cuerpo vale un rato (SALTO_VALE_MS).
	if not _sombras.is_empty():
		var ahora: int = Time.get_ticks_msec()
		for peer in _sombras:
			if Net.peleas.peer_en_pelea(peer):
				_sombras[peer]["pelea_ms"] = ahora
	var cola: Array = _cola
	_cola = []
	for c in cola:
		_andar(int(c[0]), c[1], c[2], int(c[3]))


func _andar(peer: int, paq: PackedByteArray, pos: Vector2, n0: int = 0) -> void:
	var lote = bytes_to_var(paq)
	if not (lote is Array) or (lote as Array).size() > MAX_POR_LOTE:
		return
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	var s: Dictionary = _sombra(peer, lugar, pos)
	if s.is_empty():
		return
	var cu: CharacterBody2D = s["cuerpo"]
	if bool(s.get("nueva", false)):
		s["nueva"] = false   # recien puesta donde ACABA este lote: este ya esta andado
		return
	var suelo: Node = PisoVivo.primero_de(cu, &"dungeon_floor")
	var hay_peligro: bool = _Aguante.peligro(peer, cu)   # (2c) una vez por lote: correr con peligro cansa
	var ahora_ms: int = Time.get_ticks_msec()
	if Net.peleas.peer_en_pelea(peer):
		s["pelea_ms"] = ahora_ms   # (lo que hace valer un salto: la pelea mueve el cuerpo por su cuenta)
	var salto_vale: bool = ahora_ms - int(s.get("pelea_ms", -SALTO_VALE_MS)) < SALTO_VALE_MS 		or ahora_ms - int(s.get("creada_ms", 0)) < SALTO_VALE_MS
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	for e in lote:
		if not (e is Array) or (e as Array).size() < 10:
			return
		# (2c) AGOTADO lo decide la sala con SU aguante; se cuenta cuando su juego dice otra cosa
		_mult_sala(peer, lugar, false, s)   # (refresca ficha y aguante una vez por segundo)
		var agot: bool = _Aguante.agotado(s) if s.has("ag") else bool(e[3])
		if agot != bool(e[3]):
			s["agot_distinto"] = int(s.get("agot_distinto", 0)) + 1
		var mult: float = _mult_sala(peer, lugar, agot, s)
		var freno: float = float(suelo.geometria.freno_en(cu.global_position)) if suelo != null and suelo.get("geometria") != null else 1.0
		if absf(mult - float(e[8])) > 0.01 or absf(freno - float(e[9])) > 0.01:
			s["distinto"] = int(s.get("distinto", 0)) + 1
			if int(s["distinto"]) <= 3:   # (las primeras, para ver por que)
				print("[sombra] freno distinto: su juego mult %.4f suelo %.4f | sala mult %.4f suelo %.4f (agot %s)" % [float(e[8]), float(e[9]), mult, freno, agot])
		var dir: Vector2 = e[0] if e[0] is Vector2 else Vector2.ZERO
		if dir.length() > 1.0:
			dir = dir.normalized()   # (el mando no da mas de 1)
		var v: Dictionary = _Mover.velocidad(dir, bool(e[1]), bool(e[2]), agot, {"walk": _Mover.WALK, "sneak": _Mover.SNEAK,
			"run": _Mover.RUN, "mult": mult, "freno": freno, "golpeando": e[4]})
		cu.velocity = v["vel"]
		if (e as Array).size() >= 13 and int(e[12]) > 0 and e[10] is Vector2:
			# Con motivo (entrar al piso, salir de una pelea) o con las TRAMPAS DEL PANEL (el jefe: el panel siempre puede).
			if salto_vale or (int(e[12]) == 2 and Net.ficha.PANEL_DESARROLLO):
				cu.global_position = e[10]   # un SALTO con motivo (entrar al piso, salir de una pelea): se acepta y se cuenta
				s["saltos"] = int(s["saltos"]) + 1
				_Aguante.paso(s, false, dt)
				continue
			s["saltos_no"] = int(s.get("saltos_no", 0)) + 1   # sin motivo: no se cree; se anda normal y se le corrige
		cu.move_and_slide()
		if (e as Array).size() >= 12 and int(s.get("pistas", 0)) < 6 and cu.global_position.distance_to(e[10]) > 1.0:
			s["pistas"] = int(s.get("pistas", 0)) + 1   # LA PRIMERA VEZ QUE SE SEPARAN: con que ha chocado cada uno
			var choques: PackedStringArray = []
			for i in cu.get_slide_collision_count():
				var c = cu.get_slide_collision(i).get_collider()
				choques.append(String(c.name) if c is Node else str(c))
			print("[sombra] se separa %.1f px en %s (vel %s): la sala choca con %s; su juego con '%s' y esta en %s" % [
				cu.global_position.distance_to(e[10]), str(cu.global_position), str(v["vel"]), str(choques), String(e[11]), str(e[10])])
			# (ya no se recoloca: desde el paso 3 la que manda es ELLA)
		_Aguante.paso(s, bool(v["corre"]) and hay_peligro, dt)
	if MANDA:
		_donde.rpc_id(peer, n0 + (lote as Array).size() - 1, cu.global_position)   # (paso 3-4) aqui estas
	var err: float = cu.global_position.distance_to(pos)
	if err > SALTO and salto_vale:
		s["saltos"] = int(s["saltos"]) + 1
		cu.global_position = pos
	elif err > SALTO:
		s["saltos_no"] = int(s.get("saltos_no", 0)) + 1   # lejos y sin motivo: manda la sombra (_donde le corrige)
	else:
		s["n"] = int(s["n"]) + 1
		s["suma"] = float(s["suma"]) + err
		s["max"] = maxf(float(s["max"]), err)
	var ahora: int = Time.get_ticks_msec()
	if ahora - int(s["t"]) >= CONTAR_CADA_MS:
		s["t"] = ahora
		var medio: float = float(s["suma"]) / float(maxi(1, int(s["n"])))
		print("[sombra] %d en %s: error medio %.2f px, mayor %.2f px, %d saltos, %d lotes, %d pasos con freno distinto, %d con agotado distinto" % [
			peer, lugar, medio, float(s["max"]), int(s["saltos"]), int(s["n"]), int(s.get("distinto", 0)), int(s.get("agot_distinto", 0))])
		_cuenta.rpc_id(peer, medio, float(s["max"]), int(s["saltos"]), int(s["n"]), int(s.get("distinto", 0)), int(s.get("agot_distinto", 0)),
			int(s.get("saltos_no", 0)))


# La sombra de 'peer' en el piso de su lugar (se crea donde dice, y se recrea si cambia de lugar).
func _sombra(peer: int, lugar: String, pos: Vector2) -> Dictionary:
	var piso: PisoVivo = PisoVivo.del_lugar(lugar) if lugar.begins_with("piso:") else null
	var s: Dictionary = _sombras.get(peer, {})
	if not s.is_empty() and (String(s["lugar"]) != lugar or not is_instance_valid(s["cuerpo"])):
		if is_instance_valid(s["cuerpo"]):
			(s["cuerpo"] as Node).queue_free()
		_sombras.erase(peer)
		s = {}
	if piso == null:
		return {}
	if s.is_empty():
		var cu := CharacterBody2D.new()
		cu.name = "Sombra_%d" % peer
		cu.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING   # como el jugador (player._ready)
		cu.collision_layer = 0                                  # nadie choca con ella: solo mide
		cu.collision_mask = 1 | 2                               # la roca y los enemigos, como el jugador
		var forma := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(26, 14)                                # la del jugador (player.tscn)
		forma.shape = r
		forma.position = Vector2(0, 11)
		cu.add_child(forma)
		piso.add_child(cu)
		cu.global_position = pos
		s = {"cuerpo": cu, "lugar": lugar, "n": 0, "suma": 0.0, "max": 0.0, "saltos": 0, "t": Time.get_ticks_msec(), "nueva": true,
			"creada_ms": Time.get_ticks_msec()}
		_sombras[peer] = s
	return s


@rpc("authority", "call_remote", "unreliable", Canal.MUNDO)
func _cuenta(medio: float, maximo: float, saltos: int, n: int, distinto: int = 0, agot_distinto: int = 0, saltos_no: int = 0) -> void:
	ultimo = {"medio": medio, "max": maximo, "saltos": saltos, "n": n, "distinto": distinto, "agot_distinto": agot_distinto,
		"saltos_no": saltos_no}


# LO QUE FRENA SEGUN SU FICHA Y SU CARTERA (2b): peso, armadura, estados del grupo y la Agilidad del que marca el paso (el que
# va en cabeza; agotado, el mas lento, como aguante_jug._pj_agotado). Se monta su ficha un momento, una vez por segundo.
func _mult_sala(peer: int, lugar: String, agotado: bool, s: Dictionary) -> float:
	var ahora: int = Time.get_ticks_msec()
	if s.has("mult") and ahora - int(s.get("mult_t", 0)) < MULT_CADA_MS:
		return float(s["mult"][1 if agotado else 0])
	var jd: JugadorData = Net.cartera._jd_de(peer)
	if jd == null or Net.ficha.en_accion:
		return float(s["mult"][1 if agotado else 0]) if s.has("mult") else 1.0
	var piso: int = int(lugar.trim_prefix("piso:"))
	if piso == Game.reloj_pisos.PISO_ARENA:
		piso = Game.reloj_pisos.arena_piso_juego   # en la arena manda su piso de juego, como en reloj_pisos.fijar_piso
	_CarteraJd.de_jd(jd)
	var puesto: Dictionary = _Montar.montar(jd)
	Net.ficha.en_accion = true
	var base: float = Game.overload_speed_factor() * Game.ficha.armor_speed_mult() * Game.estados_mapa.estados_speed_mult_grupo()
	var lento: float = INF
	for pj in Game.party:
		lento = minf(lento, Game.excelia.agilidad_speed_mult(pj, piso))
	var normal: float = base * Game.excelia.agilidad_speed_mult(Game.grupo.lider(), piso)
	_Aguante.refrescar(s)   # (2c) maximos y recuperacion del aguante de cada uno, con su ficha puesta
	_Montar.desmontar(jd, puesto)
	Net.ficha.en_accion = false
	Net.cartera._vaciar_game()
	s["mult"] = [normal, base * (lento if lento != INF else 1.0)]
	s["mult_t"] = ahora
	return float(s["mult"][1 if agotado else 0])


# EN SU JUEGO: me acaban de colocar (al entrar a un piso, tras una pelea...). Lo dice el siguiente paso.
func marcar_salto() -> void:
	_salto = true


# EN SU JUEGO: "hasta el paso n estas en pos". Me corrijo por la diferencia con donde estaba yo en ese paso (y lo que he
# andado despues se queda: se desplaza con ella).
@rpc("authority", "call_remote", "unreliable_ordered", Canal.MUNDO)
func _donde(n: int, pos: Vector2) -> void:
	if not _hist.has(n):
		return
	var dif: Vector2 = pos - Vector2(_hist[n])
	for k in _hist.keys():
		if int(k) <= n:
			_hist.erase(k)
	if dif.length() <= 0.5:
		return
	var cu = _cuerpo.get_ref() if _cuerpo != null else null
	if cu == null:
		return
	(cu as Node2D).global_position += dif
	if _ult_pos != Vector2.INF:
		_ult_pos += dif   # (la correccion no es un salto mio)
	for k in _hist:
		_hist[k] = Vector2(_hist[k]) + dif
	correcciones += 1
	ultima_correccion = dif.length()


# EN LA SALA: donde esta la sombra de 'peer' (lo que se reenvia a los demas), o INF si no la lleva.
func pos_de(peer: int, lugar: String) -> Vector2:
	if not MANDA:
		return Vector2.INF
	var s: Dictionary = _sombras.get(peer, {})
	if s.is_empty() or String(s["lugar"]) != lugar or not is_instance_valid(s["cuerpo"]) or bool(s.get("nueva", false)):
		return Vector2.INF
	return (s["cuerpo"] as Node2D).global_position


# Al irse un jugador, fuera su sombra.
func olvidar(peer: int) -> void:
	var s: Dictionary = _sombras.get(peer, {})
	if not s.is_empty() and is_instance_valid(s["cuerpo"]):
		(s["cuerpo"] as Node).queue_free()
	_sombras.erase(peer)
