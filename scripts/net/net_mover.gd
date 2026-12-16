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
const _Andar := preload("res://scripts/net/red/excelia_andar_sala.gd")   # (6) la experiencia de huir y de la oscuridad
const _AgCorregir := preload("res://scripts/net/red/aguante_corregir.gd")   # (6) su juego se corrige el aguante
var mapa = preload("res://scripts/net/red/mapa_sala.gd").new()   # (6) la libreta del mapa la hace la sala con tu sombra
const _Llegada := preload("res://scripts/net/red/llegada_sala.gd")
const _Paso := preload("res://scripts/net/red/paso_sala.gd")   # el golpe, el ruido de andar y la zona de su pelea, en la sala   # donde se puede aparecer al entrar a un piso
const ZONA_MARGEN := 4.0         # celdas de margen alrededor de la zona de su pelea para el salto de despues
const HUECO_MS := 200           # (6) sin pasos tanto rato (un menu): el aguante se recupera en la sala por el reloj
const MULT_CADA_MS := 1000      # lo que frena de su ficha se recalcula cada segundo (no cambia mas deprisa)

const LOTE := 6                 # pasos por envio (10 al segundo a 60 de fisica)
const SALTO := 48.0             # mas que esto: no es error de andar, es que le han colocado (cambio de piso, recolocar)
const CONTAR_CADA_MS := 2000    # cada cuanto le cuenta la sala a cada uno como va su sombra
const MAX_POR_LOTE := 60        # (lo que se acepta de un golpe: REPITE lotes de LOTE pasos caben de sobra)
const SALTO_VALE_MS := 4000     # un salto solo vale si acaba de entrar al piso o de salir de una pelea (en ese rato)
# EL INTERRUPTOR DEL PASO 3-4 (07/12): con false la sala SOLO MIDE (no corrige a nadie ni cambia la posicion que reenvia).
# Encendido tras cerrar: los pasos se perdian (iban sin garantia; ahora con garantia y redundancia), el salto "del panel" solo
# vale con el panel ABIERTO, y la cache de estados se rehace antes de calcular el freno.
const MANDA := true

# PASO 3-4 (07/12): LA SALA MANDA. Tras cada lote contesta donde esta la sombra (_donde) y su juego se corrige por la
# diferencia (casi nunca: van clavados); a los demas les reenvia la posicion de la SOMBRA (net_jugadores._rel_estado), no
# la que diga su juego. Las velocidades base son las de la sala (modelo_mover.WALK...). Los SALTOS (entrar a un piso, que te
# recoloquen) aun los decide su juego: se cuentan y la sombra se pone donde dice (lo siguiente: que los haga la sala).

# --- su juego ---
var _lote: Array = []           # [dir, correr, sigilo, agotado, golpeando, vel_max (walk*mult*freno), sneak, run]
var _enviados: Array = []       # los ultimos lotes mandados (REDUNDANCIA: cada envio lleva tambien los anteriores)
const REPITE := 3               # cuantos lotes van en cada envio (el nuevo y los dos de antes)
var _n: int = 0
var ultimo: Dictionary = {}     # lo que la sala dijo de mi sombra: {medio, max, saltos, n}
var _hist: Dictionary = {}      # paso -> donde quede (para corregirme con lo que diga la sala)
var _hist_ag: Dictionary = {}   # (6) paso (el ultimo de cada lote) -> el aguante que llevaba cada uno
var _cuerpo: WeakRef = null     # mi jugador
var correcciones: int = 0       # cuantas veces me ha corregido la sala (y cuanto, la ultima)
var _salto: bool = false        # me acaban de colocar (recolocar): el siguiente paso lo dice
var sin_corregir: bool = false   # (07/12) una PRUEBA que mira la fisica de SU juego (bichos movidos solo en el) no quiere correcciones
var salto_de_prueba: bool = false   # una PRUEBA que coloca al jugador a mano lo pide aqui (como las trampas del panel)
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
		_hist_ag.clear()
	_hist[_n + _lote.size()] = pos
	_lote.append([dir, correr, sigilo, agotado, bool(prm.get("golpeando", false)), float(prm.get("walk", 0.0)),
		float(prm.get("sneak", 1.0)), float(prm.get("run", 1.0)), float(prm.get("mult", 1.0)), float(prm.get("freno", 1.0)),
		pos, String(prm.get("choque", "")), (2 if _salto_de_panel() else 1) if _salto else 0])
		# (donde quedo y con que choco en ESTE paso; y si fue un SALTO: 1, o 2 con las trampas del panel puestas)
	_salto = false
	if _lote.size() >= LOTE:
		_enviar(pos)


# ANTES DE PEDIRLE ALGO A LA SALA que dependa de donde estoy (pelea, unirme): lo que llevo andado sin mandar, ya. Si no, la
# sala me ve un lote atras (y tras un salto, en el sitio de antes): pasaba al meterme en una pelea al colocarme.
# (sala) Le ha llegado un golpe suyo (pedir pelea, unirse): los pasos de un golpe van quietos.
func golpe_de(peer: int) -> void:
	if Net.soy_sala and _sombras.has(peer):
		_Paso.golpe_pedido(_sombras[peer])


func vaciar() -> void:
	if not _lote.is_empty() and Net.cartera._hay_sala() and _ult_pos != Vector2.INF:
		_enviar(_ult_pos)


func _enviar(pos: Vector2) -> void:
	_hist_ag[_n + _lote.size() - 1] = _AgCorregir.foto(_cuerpo.get_ref() if _cuerpo != null else null)
	# REDUNDANCIA (como los competitivos): van tambien los lotes de antes, por si alguno se perdio (no van con garantia).
	_enviados.append(_lote.duplicate())
	while _enviados.size() > REPITE:
		_enviados.pop_front()
	var todos: Array = []
	for l in _enviados:
		todos.append_array(l)
	_pasos.rpc_id(1, _n + _lote.size() - todos.size(), var_to_bytes(todos), pos, Net._mi_lugar)
	_n += _lote.size()
	_lote.clear()


# CAMBIO DE SITIO (16/12, playtest: "al subir de piso me deja en la subida del siguiente"): lo andado en el piso de antes no
# vale en el nuevo. La redundancia lo volvia a mandar ya con el lugar cambiado, la sala media esa posicion en el piso nuevo,
# no le cuadraba y te ponia en la boca. Se olvida al viajar (net.anunciar_lugar) y cada envio dice de que SITIO es.
func cambio_de_sitio() -> void:
	_n += _lote.size()   # (sus numeros no se repiten)
	_lote.clear()
	_enviados.clear()
	_hist.clear()
	_hist_ag.clear()


# CON GARANTIA (07/12): sin ella, con la sala cargada (al arrancar el piso) se perdian rafagas enteras y la sombra se quedaba
# atras. La redundancia se queda (no estorba: la sala solo anda los pasos que no tenia).
@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pasos(n0: int, paq: PackedByteArray, pos: Vector2, lugar: String) -> void:
	if not (Net.es_host and Net.soy_sala):
		return
	# Se andan en el siguiente PASO DE FISICA: move_and_slide fuera de el usa el tiempo del fotograma, no el de la fisica.
	_cola.append([multiplayer.get_remote_sender_id(), paq, pos, n0, lugar])


var _cola: Array = []   # (sala) lotes que esperan al paso de fisica: [peer, paq, pos, n0, lugar]
var _zonas: Dictionary = {}   # (sala) lugar -> {pelea: {"arena": ArenaCombate, "de": {peer: true}, "rect", "mascara"}}


func _physics_process(_delta: float) -> void:
	# Quien esta peleando (aunque no ande): al acabar, el salto de su cuerpo vale un rato (SALTO_VALE_MS).
	if not _sombras.is_empty():
		var ahora: int = Time.get_ticks_msec()
		for peer in _sombras:
			if Net.peleas.peer_en_pelea(peer):
				if ahora - int(_sombras[peer].get("pelea_ms", -SALTO_VALE_MS)) >= SALTO_VALE_MS:
					_sombras[peer].erase("zona_px")   # (una pelea NUEVA: su zona la dira ella; la de la anterior ya no vale)
					_sombras[peer].erase("zona_sala")
				var zs: Rect2 = _Paso.zona_pelea(peer)   # la de SU pelea en la sala (la que manda para el salto de despues)
				if zs.has_area():
					_sombras[peer]["zona_sala"] = zs
				_sombras[peer]["pelea_ms"] = ahora
				if _sombras[peer].has("ag"):   # (6) la pelea gasta el suyo y lo devuelve a la ficha: despues se lee de alli
					_Aguante.guardar(_sombras[peer], Net.cartera._jd_de(peer))
					_sombras[peer].erase("ag")
	var cola: Array = _cola
	_cola = []
	for c in cola:
		# de OTRO sitio (viajan por otro canal que el cambio de lugar y pueden cruzarse): no valen aqui
		if String(c[4]) == String((Net._peers.get(int(c[0]), {}) as Dictionary).get("lugar", "")):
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
	s["ult_ms"] = Time.get_ticks_msec()
	var n_fin: int = n0 + (lote as Array).size() - 1
	if bool(s.get("nueva", false)):
		s["nueva"] = false   # recien puesta donde ACABA este lote: este ya esta andado
		s["n_hecho"] = n_fin
		if MANDA and bool(s.get("recolocada", false)):
			_donde.rpc_id(peer, n_fin, cu.global_position, _Aguante.foto(s))   # (no venia de donde se puede llegar)
		return
	# REDUNDANCIA: el envio trae tambien lotes de antes; solo se andan los pasos que aun no tenia. Si falta alguno (se
	# perdieron todas sus copias), se apunta: la sombra no los anda y su juego se corregira.
	var hecho: int = int(s.get("n_hecho", n0 - 1))
	if n_fin <= hecho:
		return   # (todo repetido: llego tarde)
	if n0 > hecho + 1:
		s["faltan"] = int(s.get("faltan", 0)) + (n0 - hecho - 1)
	lote = (lote as Array).slice(maxi(0, hecho + 1 - n0))
	n0 = maxi(n0, hecho + 1)
	s["n_hecho"] = n_fin
	var suelo: Node = PisoVivo.primero_de(cu, &"dungeon_floor")
	var hay_peligro: bool = _Aguante.peligro(peer, cu)   # (2c) una vez por lote: correr con peligro cansa
	var ahora_ms: int = Time.get_ticks_msec()
	if Net.peleas.peer_en_pelea(peer):
		s["pelea_ms"] = ahora_ms   # (lo que hace valer un salto: la pelea mueve el cuerpo por su cuenta)
	var tras_pelea: bool = ahora_ms - int(s.get("pelea_ms", -SALTO_VALE_MS)) < SALTO_VALE_MS
	# El salto de despues de una pelea solo vale DENTRO de su zona: la que calcula la sala (o, si no, la anunciada); sin zona, no.
	var zona_px: Rect2 = s.get("zona_sala", Rect2())
	if not zona_px.has_area():
		zona_px = s.get("zona_px", Rect2())
	var llegando: bool = ahora_ms - int(s.get("creada_ms", 0)) < SALTO_VALE_MS   # (al entrar: solo a donde se puede llegar)
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var corre_ultimo: bool = false
	var vel_ultima: Vector2 = Vector2.ZERO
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
			"run": _Mover.RUN, "mult": mult, "freno": freno, "golpeando": _Paso.golpeando(s, bool(e[4]))})
		cu.velocity = v["vel"]
		if (e as Array).size() >= 13 and int(e[12]) > 0 and e[10] is Vector2:
			# Con motivo (entrar al piso, salir de una pelea) o con las TRAMPAS DEL PANEL (el jefe: el panel siempre puede).
			if (tras_pelea and zona_px.has_point(e[10])) or (llegando and _Llegada.vale(s.get("llegada", []), e[10])) or (int(e[12]) == 2 and Net.ficha.PANEL_DESARROLLO):
				cu.global_position = e[10]   # un SALTO con motivo (entrar al piso, salir de una pelea): se acepta y se cuenta
				s["saltos"] = int(s["saltos"]) + 1
				_Aguante.paso(s, false, dt)
				continue
			s["saltos_no"] = int(s.get("saltos_no", 0)) + 1   # sin motivo: no se cree; se anda normal y se le corrige
		var antes_paso: Vector2 = cu.global_position
		corre_ultimo = bool(v["corre"])
		cu.move_and_slide()
		vel_ultima = cu.velocity
		# LAS ZONAS DE PELEA DE OTROS (como arena_mapa.frenar_en_zonas_ajenas en su juego): no se entra en ellas andando.
		for z in (_zonas.get(lugar, {}) as Dictionary).values():
			if not (z["de"] as Dictionary).has(peer) and is_instance_valid(z["arena"]):
				cu.global_position = (z["arena"] as ArenaCombate).frenar(antes_paso, cu.global_position)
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
		_Andar.paso_oscuridad(s, cu.global_position.distance_to(antes_paso))
		_Paso.ruido_paso(s, int(v["modo"]), dt)
	if MANDA:
		_donde.rpc_id(peer, n0 + (lote as Array).size() - 1, cu.global_position, _Aguante.foto(s))   # (paso 3-4) aqui estas (y tu aguante)
		var av = Net._avatares.get(peer)   # su cuerpo en la sala (el que ven y oyen los bichos) va con la sombra
		if av != null and is_instance_valid(av) and av.has_method("de_sombra") and PisoVivo.de(av) == PisoVivo.de(cu) and not Net.peleas.peer_en_pelea(peer):
			av.de_sombra(cu.global_position, vel_ultima)
	mapa.paso(peer, suelo, int(lugar.trim_prefix("piso:")), cu.global_position)   # (6) las zonas que pisa, a SU libreta
	# (6) LA EXPERIENCIA DE ANDAR: la huida (una vez por lote) y lo que se pague, con su ficha puesta (se la manda)
	_Andar.lote_huida(s, peer, cu, corre_ultimo)
	_Paso.ruido_lote(s, peer, lugar)
	if _Andar.pendiente(s) and not Net.ficha.en_accion:
		Net.ficha.en_la_ficha(String(Net._identidades.get(peer, "")), func(): _Andar.pagar(s))
	var err: float = cu.global_position.distance_to(pos)
	if err > SALTO and ((tras_pelea and zona_px.has_point(pos)) or (llegando and _Llegada.vale(s.get("llegada", []), pos))):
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
		_Aguante.guardar(s, Net.cartera._jd_de(peer))   # (6) su aguante se queda en su ficha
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
		# AL ENTRAR: solo cerca de donde se puede aparecer (la boca, el fondo, donde guardo); si no, en la boca.
		var suelo0: Node = piso.nodos(&"dungeon_floor")[0] if not piso.nodos(&"dungeon_floor").is_empty() else null
		var pts: Array = _Llegada.puntos(suelo0, Net.cartera._jd_de(peer))
		var donde: Vector2 = pos if _Llegada.vale(pts, pos) else Vector2(pts[0])
		cu.global_position = donde
		s = {"cuerpo": cu, "lugar": lugar, "n": 0, "suma": 0.0, "max": 0.0, "saltos": 0, "t": Time.get_ticks_msec(), "nueva": true,
			"creada_ms": Time.get_ticks_msec(), "llegada": pts, "recolocada": donde != pos}
		if donde != pos:
			print("[sombra] %d aparece en %s, donde no se puede llegar: la sala le pone en la boca %s" % [peer, str(pos), str(donde)])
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
	for pj in Game.party:   # (la cache de lo que frenan los estados: en la sala no siempre se rehacia al cambiar)
		Game.estados_mapa.refrescar_cache_estados(pj)
	var base: float = Game.overload_speed_factor() * Game.ficha.armor_speed_mult() * Game.estados_mapa.estados_speed_mult_grupo()
	var lento: float = INF
	for pj in Game.party:
		lento = minf(lento, Game.excelia.agilidad_speed_mult(pj, piso))
	var normal: float = base * Game.excelia.agilidad_speed_mult(Game.grupo.lider(), piso)
	_Aguante.refrescar(s)   # (2c) maximos y recuperacion del aguante de cada uno, con su ficha puesta
	_Aguante.guardar(s, jd)   # (6) y el que lleva la sala, a su ficha (lo que se salva)
	_Andar.refrescar(s)     # (6) cuanta oscuridad le rodea (su farolillo)
	_Montar.desmontar(jd, puesto)
	Net.ficha.en_accion = false
	Net.cartera._vaciar_game()
	s["mult"] = [normal, base * (lento if lento != INF else 1.0)]
	s["mult_t"] = ahora
	return float(s["mult"][1 if agotado else 0])


# ¿Es un salto "del panel"? Solo con el panel ABIERTO (Net.ficha.trampas se queda puesto para siempre al abrirlo una vez:
# no vale) o si una prueba lo pide (salto_de_prueba).
func _salto_de_panel() -> bool:
	return salto_de_prueba or bool(Game.partidas.debug_panel_open)


# EN SU JUEGO: me acaban de colocar (al entrar a un piso, tras una pelea...). Lo dice el siguiente paso.
func marcar_salto() -> void:
	_salto = true


# EN SU JUEGO: "hasta el paso n estas en pos". Me corrijo por la diferencia con donde estaba yo en ese paso (y lo que he
# andado despues se queda: se desplaza con ella).
@rpc("authority", "call_remote", "unreliable_ordered", Canal.MUNDO)
func _donde(n: int, pos: Vector2, ag: Array = []) -> void:
	if _hist_ag.has(n):   # (6) el aguante lo manda la sala
		_AgCorregir.corregir(_cuerpo.get_ref() if _cuerpo != null else null, _hist_ag[n], ag)
		for k in _hist_ag.keys():
			if int(k) <= n:
				_hist_ag.erase(k)
	if not _hist.has(n) or sin_corregir:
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
	if not MANDA or Net.peleas.peer_en_pelea(peer):
		return Vector2.INF   # (en una pelea el cuerpo lo mueve ELLA, por turnos: su sombra no anda y se quedaria quieta)
	var s: Dictionary = _sombras.get(peer, {})
	if s.is_empty() or String(s["lugar"]) != lugar or not is_instance_valid(s["cuerpo"]) or bool(s.get("nueva", false)):
		return Vector2.INF
	return (s["cuerpo"] as Node2D).global_position


# EN LA SALA: alguien anuncia la zona de su pelea (net_jugadores._repartir_zona). Se monta en SU piso, sin verse, para frenar
# con ella las sombras de los demas igual que se frenan en su juego.
func zona(de: int, pelea: int, rect: Rect2i, mascara: PackedByteArray, lugar: String) -> void:
	if not Net.soy_sala or not rect.has_area():
		return
	var pv: PisoVivo = PisoVivo.del_lugar(lugar)
	var suelo: Node = pv.nodos(&"dungeon_floor")[0] if pv != null and not pv.nodos(&"dungeon_floor").is_empty() else null
	if suelo == null:
		return
	var zs: Dictionary = _zonas.get(lugar, {})
	for otra in zs:   # cada uno esta en UNA pelea: si anunciaba otra, ya no
		if otra != pelea:
			(zs[otra]["de"] as Dictionary).erase(de)
	var z: Dictionary = zs.get(pelea, {})
	if z.is_empty() or z["rect"] != rect or z["mascara"] != mascara:
		if not z.is_empty() and is_instance_valid(z["arena"]):
			(z["arena"] as Node).queue_free()
		var arena: ArenaCombate = ArenaCombate.montar(suelo, rect, mascara)
		if arena == null:
			return
		arena.ajena = true
		arena.visible = false
		z = {"arena": arena, "de": z.get("de", {}), "rect": rect, "mascara": mascara}
		zs[pelea] = z
	(z["de"] as Dictionary)[de] = true
	_zonas[lugar] = zs
	if _sombras.has(de):   # (07/12) lo que vale su salto al acabar: dentro de la zona de SU pelea (con un margen)
		var c: float = float(DungeonGenerator.CELDA)
		_sombras[de]["zona_px"] = Rect2(Vector2(rect.position) * c, Vector2(rect.size) * c).grow(ZONA_MARGEN * c)


# EN LA SALA: 'peer' deja de pelear: sus zonas, fuera si ya no queda nadie en ellas.
func zona_cerrada(peer: int) -> void:
	for lugar in _zonas.keys():
		var zs: Dictionary = _zonas[lugar]
		for pelea in zs.keys():
			(zs[pelea]["de"] as Dictionary).erase(peer)
			if (zs[pelea]["de"] as Dictionary).is_empty():
				if is_instance_valid(zs[pelea]["arena"]):
					(zs[pelea]["arena"] as Node).queue_free()
				zs.erase(pelea)
		if zs.is_empty():
			_zonas.erase(lugar)


# Al irse un jugador, fuera su sombra.
func olvidar(peer: int) -> void:
	mapa.olvidar(peer)
	var s: Dictionary = _sombras.get(peer, {})
	if not s.is_empty():
		_Aguante.guardar(s, Net.cartera._jd_de(peer))
	if not s.is_empty() and is_instance_valid(s["cuerpo"]):
		(s["cuerpo"] as Node).queue_free()
	_sombras.erase(peer)


# (6) EN LA SALA: el aguante de uno de 'peer' que lleva su sombra, [actual, maximo, agotado]; vacio si no lo lleva.
func aguante_de(peer: int, uid: String) -> Array:
	var s: Dictionary = _sombras.get(peer, {})
	if not s.has("ag") or not (s["ag"] as Dictionary).has(uid):
		return []
	var a: Array = s["ag"][uid]
	return [float(a[0]), float((s.get("ag_max", {}) as Dictionary).get(uid, 100.0)), bool(a[1])]


# (6) EN LA SALA, cada medio segundo (reloj_sala): si su sombra no anda (un menu abierto), su aguante se recupera con el
# reloj. Devuelve false si no tiene sombra (en el pueblo: se recupera en su ficha).
func hueco_aguante(peer: int, dt: float) -> bool:
	var s: Dictionary = _sombras.get(peer, {})
	if s.is_empty():
		return false
	if s.has("ag") and Time.get_ticks_msec() - int(s.get("ult_ms", 0)) > HUECO_MS:
		_Aguante.paso(s, false, dt)
	return true
