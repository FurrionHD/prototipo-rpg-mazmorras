# ============================================================
# ¿LLEGA? (la pasada del 07/12: la sala no se cree que estes al lado de lo que pides). Recoger algo del suelo, ponerte con
# una veta o con un cuerpo: su juego solo deja hacerlo a interact_range (40 px, player.gd) mas el radio de la cosa. La sala lo
# mira con la posicion que lleva ELLA: tu SOMBRA (net_mover.gd); sin sombra (en una pelea), tu cuerpo en la sala. Con
# HOLGURA de margen (lo que se anda mientras llega la peticion). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const ALCANCE := 40.0    # player.interact_range
const HOLGURA := 64.0


# ¿'peer' esta en 'lugar' y a alcance de 'pos'? ('extra': el radio de la cosa, como radio_extra en su juego)
static func llega(peer: int, lugar: String, pos: Vector2, extra: float = 0.0) -> bool:
	if not Net.soy_sala or peer == 1:
		return true   # (un anfitrion de LAN que juega: su juego es la sala)
	if String((Net._peers.get(peer, {}) as Dictionary).get("lugar", "")) != lugar:
		print("[alcance] %d pide algo de %s sin estar alli" % [peer, lugar])
		return false
	var donde: Vector2 = Net.mover.pos_de(peer, lugar)
	if donde == Vector2.INF:
		var av = Net._avatares.get(peer)
		if av != null and is_instance_valid(av):
			donde = (av as Node2D).global_position
		elif not lugar.begins_with("piso:"):
			# EL PUEBLO (16/12, playtest: "solte un objeto en el pueblo y no me deja recogerlo"): la sala no lo monta, asi que
			# alli no hay ni sombra ni cuerpo. Vale la ultima posicion que el mismo ha mandado.
			var dicha = (Net._peers.get(peer, {}) as Dictionary).get("pos", Vector2.INF)
			donde = dicha if dicha is Vector2 else Vector2.INF
		if donde == Vector2.INF:
			print("[alcance] %d pide algo en %s y no se donde esta" % [peer, lugar])
			return false
	var ok: bool = donde.distance_to(pos) <= ALCANCE + maxf(0.0, extra) + HOLGURA
	if not ok:
		print("[alcance] %d pide algo a %.0f px (llega a %.0f)" % [peer, donde.distance_to(pos), ALCANCE + extra + HOLGURA])
	return ok


# ¿Puede pedir pelea con ese bicho? (pedir_pelea._encaminar_pelea; pasada del 07/12) Tiene que estar en SU lugar y cerca de
# su sombra: si no, se podia congelar desde lejos (o desde otro piso) a cualquier grupo. En pelea (sin sombra) basta con el
# mismo lugar: en la arena se piden los que entran en ella.
const PELEA_EXTRA := 200.0   # el bicho le persigue y el alcance del arma: de sobra

static func pelea_con(peer: int, id: int) -> bool:
	if not Net.soy_sala or peer == 1:
		return true
	var e: Dictionary = Net.enemigos._enemigos.get(id, {})
	var lugar: String = String(e.get("lugar", ""))
	if lugar == "" or String((Net._peers.get(peer, {}) as Dictionary).get("lugar", "")) != lugar:
		print("[alcance] %d pide pelea con %d, que no esta donde el" % [peer, id])
		return false
	var nodo = e.get("nodo")
	if nodo == null or not is_instance_valid(nodo) or Net.mover.pos_de(peer, lugar) == Vector2.INF:
		return true   # (sin bicho ya se le dice que no; en pelea, el lugar basta)
	return llega(peer, lugar, (nodo as Node2D).global_position, PELEA_EXTRA)


# ¿Puede unirse a esa pelea? (net_peleas._pedir_unirme; pasada del 07/12) En su lugar y cerca de alguno de sus bichos: si no,
# se entraba a una pelea de otro piso (su botin y su experiencia) sin moverse. La arena es grande: de sobra.
const UNIRSE_EXTRA := 480.0

static func unirse_a(peer: int, pe) -> bool:
	if not Net.soy_sala or peer == 1:
		return true
	var pv: PisoVivo = pe.piso if pe.piso != null and is_instance_valid(pe.piso) else PisoVivo.de(pe)
	var lugar: String = pv.lugar if pv != null else ""
	if lugar == "" or String((Net._peers.get(peer, {}) as Dictionary).get("lugar", "")) != lugar:
		print("[alcance] %d pide unirse a una pelea de %s sin estar alli" % [peer, lugar])
		return false
	var donde: Vector2 = Net.mover.pos_de(peer, lugar)
	if donde == Vector2.INF:
		return true
	var cerca: float = INF
	var su_bicho: Vector2 = Vector2.INF
	for e in pe.enemigos:
		if is_instance_valid(e) and donde.distance_to((e as Node2D).global_position) < cerca:
			cerca = donde.distance_to((e as Node2D).global_position)
			su_bicho = (e as Node2D).global_position
	if cerca <= ALCANCE + UNIRSE_EXTRA + HOLGURA:
		return true
	print("[alcance] %d pide unirse a una pelea lejos de el (%.0f px de su bicho mas cerca, %d bichos; el en %s, el bicho en %s)" % [peer, cerca, pe.enemigos.size(), donde, su_bicho])
	return false


# ¿Vale la ZONA de pelea que anuncia? (net_jugadores._repartir_zona; pasada del 07/12) Con ella la sala frena a los demas:
# sin pelea suya en la sala, o sin ninguno de sus bichos dentro, o enorme, era un muro donde quisiera.
const ZONA_MAX := 64   # celdas de lado (una arena es mucho menor)

static func zona_vale(peer: int, r: Rect2i) -> bool:
	if not Net.soy_sala or peer == 1 or not r.has_area():
		return true   # (sin area: la quita)
	if r.size.x > ZONA_MAX or r.size.y > ZONA_MAX:
		print("[alcance] %d anuncia una zona de %dx%d celdas" % [peer, r.size.x, r.size.y])
		return false
	# Sus bichos: los de su pelea en la sala o, si aun se esta abriendo, los que la sala le ha reservado.
	var suyos: Array = []
	var pe = Net.peleas._pe_de_peer(peer)
	if pe != null:
		suyos.append_array(pe.enemigos)
	for id in Net.peleas._enem_ocupados:
		if int(Net.peleas._enem_ocupados[id]) == peer:
			suyos.append(Net.peleas.llegada._nodo_de_id(int(id)))
	if suyos.is_empty():
		print("[alcance] %d anuncia una zona sin pelea" % peer)
		return false
	for e in suyos:
		if e != null and is_instance_valid(e) and r.grow(1).has_point(Vector2i(((e as Node2D).global_position / DungeonGenerator.CELDA).floor())):
			return true
	print("[alcance] %d anuncia una zona lejos de su pelea" % peer)
	return false


# ¿Vale ese CORCHO? (net_pesca._encaminar_corcho; pasada del 07/12) De donde este el corcho sale que pez pica: tiene que caer
# en el AGUA de ese charco y el que pesca estar en su orilla (si la sala sabe donde esta).
static func corcho_vale(peer: int, lugar: String, charco: Node2D, pos: Vector2) -> bool:
	if not Net.soy_sala or peer == 1:
		return true
	if not charco.hay_agua(pos):
		print("[alcance] %d pone el corcho fuera del agua" % peer)
		return false
	if Net.mover.pos_de(peer, lugar) == Vector2.INF:
		return true
	return llega(peer, lugar, charco.global_position, float(charco.radio_extra))


# ¿Pide lo de SU lugar? (la lista de bichos y la del suelo: net_enemigos._pedir_enemigos, net._pedir_suelo; 07/12) Lo de
# otro piso solo servia para espiarlo. Su "he llegado" (net._rel_lugar) va por otro canal y puede llegar DESPUES de la
# peticion: se le espera un poco antes de decir que no.
const ESPERA_LUGAR := 3.0

static func de_su_lugar(peer: int, lugar: String) -> bool:
	if not Net.soy_sala or peer == 1:
		return true
	var t := 0.0
	while t < ESPERA_LUGAR:
		if not Net._peers.has(peer):
			return false
		if String((Net._peers[peer] as Dictionary).get("lugar", "")) == lugar:
			return true
		await Net.get_tree().create_timer(0.2, true).timeout
		t += 0.2
	print("[alcance] %d pide lo de %s sin estar alli" % [peer, lugar])
	return false
