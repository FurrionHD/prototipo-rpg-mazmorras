# ============================================================
#  vale_sala.gd  (sin class_name: preload)
#  LO QUE LA SALA NO LE ACEPTA A UN JUGADOR (04/12, repaso de los mensajes uno a uno). Quedaban peticiones de cuando la partida la
#  llevaba un jugador: con un juego modificado se podia dar por muerto a un enemigo, abrir un jefe, o decir que estabas en otro piso.
#  Lo que solo manda la sala va con @rpc("authority"): el motor tira lo que mande otro. Aqui, lo que si se pide y hay que mirar.
# ============================================================
extends RefCounted

static var _concedidos: Dictionary = {}   # peer -> pisos que la sala le ha dado y a los que aun puede llegar


# EN LA SALA las peleas, los jefes y los pisos los lleva ella: nadie se lo cuenta. (Sin sala, en las pruebas, quien ejecuta lo dice.)
static func lo_lleva_la_sala(que: String) -> bool:
	if not Net.soy_sala:
		return false
	print("[sala] RECHAZADO %s del peer %d: eso lo llevo yo" % [que, Net.multiplayer.get_remote_sender_id()])
	return true


# Los botones de desarrollo (panel de debug): mientras el panel este en el juego.
static func desarrollo() -> bool:
	return Net.ficha.PANEL_DESARROLLO


static func conceder_piso(peer: int, piso: int) -> void:
	var l: Array = _concedidos.get(peer, [])
	if not l.has(piso):
		l.append(piso)
	_concedidos[peer] = l


# Dice que esta en 'lugar': un piso, solo si se lo he dado yo. El pueblo, siempre (es salir).
static func lugar(peer: int, donde: String) -> bool:
	if not Net.soy_sala:
		return true
	if not donde.begins_with("piso:"):
		_concedidos.erase(peer)
		return true
	var piso: int = int(donde.trim_prefix("piso:"))
	if not (_concedidos.get(peer, []) as Array).has(piso):
		print("[sala] RECHAZADO el peer %d dice que esta en %s y no se lo he dado" % [peer, donde])
		return false
	_concedidos[peer] = [piso]
	return true


static func olvidar(peer: int) -> void:
	_concedidos.erase(peer)


# EL PERSONAJE NUEVO de quien entra por primera vez: de lo que manda, solo como se llama y como es. Lo demas empieza de cero.
# Sobre el MISMO objeto: su foto llega despues y se le pone a el (Net.fotos.poner_en).
const DE_NACIMIENTO: Array[String] = ["nombre", "color", "metalico", "color_alpha", "aspecto", "imagen", "uid"]

static func recien_creado(traido: PersonajeData) -> PersonajeData:
	var nuevo := PersonajeData.new()
	for p in traido.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE 				and not DE_NACIMIENTO.has(String(p["name"])):
			traido.set(p["name"], nuevo.get(p["name"]))
	traido.nombre = traido.nombre.strip_edges().left(24)
	if traido.nombre == "":
		traido.nombre = Game.grupo.NOMBRE_POR_DEFECTO
	return traido


# LA LIBRETA DEL MAPA que trae un jugador: solo pisos en los que ha podido estar.
static func libreta(peer: int, mapa: Dictionary) -> Dictionary:
	if not Net.soy_sala:
		return mapa
	var hondo: int = 1
	var jd: JugadorData = Net.cartera._jd_de(peer)
	if jd != null:
		for pj in jd.personajes:
			hondo = maxi(hondo, (pj as PersonajeData).piso_hondo)
	for p in Game.mapa_visto.mapa_visible():
		hondo = maxi(hondo, int(p))
	var out: Dictionary = {}
	for p in mapa:
		if int(p) <= hondo + 1:
			out[p] = mapa[p]
	return out
