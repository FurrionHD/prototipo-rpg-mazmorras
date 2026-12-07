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

# --- su juego ---
var _lote: Array = []           # [dir, correr, sigilo, agotado, golpeando, vel_max (walk*mult*freno), sneak, run]
var _n: int = 0
var ultimo: Dictionary = {}     # lo que la sala dijo de mi sombra: {medio, max, saltos, n}

# --- la sala ---
var _sombras: Dictionary = {}   # peer -> {"cuerpo": CharacterBody2D, "lugar", "n", "suma", "max", "saltos", "t"}


# EN SU JUEGO, cada paso de fisica en un piso (player._physics_process): lo que acaba de mover.
func apuntar(dir: Vector2, correr: bool, sigilo: bool, agotado: bool, prm: Dictionary, pos: Vector2) -> void:
	if not Net.cartera._hay_sala() or not Net._mi_lugar.begins_with("piso:"):
		_lote.clear()
		return
	_lote.append([dir, correr, sigilo, agotado, bool(prm.get("golpeando", false)), float(prm.get("walk", 0.0)),
		float(prm.get("sneak", 1.0)), float(prm.get("run", 1.0)), float(prm.get("mult", 1.0)), float(prm.get("freno", 1.0)),
		pos, String(prm.get("choque", ""))])   # (para medir: donde quedo y con que choco en ESTE paso)
	if _lote.size() >= LOTE:
		_pasos.rpc_id(1, _n, var_to_bytes(_lote), pos)
		_n += _lote.size()
		_lote.clear()


@rpc("any_peer", "call_remote", "unreliable_ordered", Canal.MUNDO)
func _pasos(n0: int, paq: PackedByteArray, pos: Vector2) -> void:
	if not (Net.es_host and Net.soy_sala):
		return
	# Se andan en el siguiente PASO DE FISICA: move_and_slide fuera de el usa el tiempo del fotograma, no el de la fisica.
	_cola.append([multiplayer.get_remote_sender_id(), paq, pos])


var _cola: Array = []   # (sala) lotes que esperan al paso de fisica: [peer, paq, pos]


func _physics_process(_delta: float) -> void:
	var cola: Array = _cola
	_cola = []
	for c in cola:
		_andar(int(c[0]), c[1], c[2])


func _andar(peer: int, paq: PackedByteArray, pos: Vector2) -> void:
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
		var v: Dictionary = _Mover.velocidad(e[0], bool(e[1]), bool(e[2]), agot, {"walk": e[5], "sneak": e[6],
			"run": e[7], "mult": mult, "freno": freno, "golpeando": e[4]})
		cu.velocity = v["vel"]
		cu.move_and_slide()
		if (e as Array).size() >= 12 and int(s.get("pistas", 0)) < 6 and cu.global_position.distance_to(e[10]) > 1.0:
			s["pistas"] = int(s.get("pistas", 0)) + 1   # LA PRIMERA VEZ QUE SE SEPARAN: con que ha chocado cada uno
			var choques: PackedStringArray = []
			for i in cu.get_slide_collision_count():
				var c = cu.get_slide_collision(i).get_collider()
				choques.append(String(c.name) if c is Node else str(c))
			print("[sombra] se separa %.1f px en %s (vel %s): la sala choca con %s; su juego con '%s' y esta en %s" % [
				cu.global_position.distance_to(e[10]), str(cu.global_position), str(v["vel"]), str(choques), String(e[11]), str(e[10])])
			cu.global_position = e[10]   # (se recoloca para encontrar la SIGUIENTE, no arrastrar esta)
		_Aguante.paso(s, bool(v["corre"]) and hay_peligro, dt)
	var err: float = cu.global_position.distance_to(pos)
	if err > SALTO:
		s["saltos"] = int(s["saltos"]) + 1
		cu.global_position = pos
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
		_cuenta.rpc_id(peer, medio, float(s["max"]), int(s["saltos"]), int(s["n"]), int(s.get("distinto", 0)), int(s.get("agot_distinto", 0)))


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
		s = {"cuerpo": cu, "lugar": lugar, "n": 0, "suma": 0.0, "max": 0.0, "saltos": 0, "t": Time.get_ticks_msec(), "nueva": true}
		_sombras[peer] = s
	return s


@rpc("authority", "call_remote", "unreliable", Canal.MUNDO)
func _cuenta(medio: float, maximo: float, saltos: int, n: int, distinto: int = 0, agot_distinto: int = 0) -> void:
	ultimo = {"medio": medio, "max": maximo, "saltos": saltos, "n": n, "distinto": distinto, "agot_distinto": agot_distinto}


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


# Al irse un jugador, fuera su sombra.
func olvidar(peer: int) -> void:
	var s: Dictionary = _sombras.get(peer, {})
	if not s.is_empty() and is_instance_valid(s["cuerpo"]):
		(s["cuerpo"] as Node).queue_free()
	_sombras.erase(peer)
