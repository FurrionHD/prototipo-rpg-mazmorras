# ============================================================
#  net_suelo.gd  (hijo de Net: /root/Net/Suelo)
#  LOS OBJETOS DEL SUELO en multi: soltar y recoger con autoridad del host. Se llama como
#  Net.suelo.<funcion>. Lo comun de la sesion (activo, es_host, _peers, _mi_lugar) sigue en Net.
# ============================================================
extends Node

const _Alcance := preload("res://scripts/net/red/alcance_sala.gd")   # (07/12) ¿llega a lo que pide? (con su sombra)

# El canal de cada mensaje (ver net_canales.gd: por que va cada uno en el suyo).
const Canal := preload("res://scripts/net/net_canales.gd")

const _Equipo := preload("res://scripts/core/game/suelo_equipo.gd")   # (16/12) armas y armaduras sueltas
const _DROP_PICKUP := preload("res://scripts/items/drop_pickup.gd")
# El HOST es la fuente de verdad: _suelo apunta cada drop vivo por id. Todos los peers (host
# incluido) mantienen _drops con el NODO visual de cada id. Quien recoge se lo PIDE al host:
# el primero en llegar se lo lleva y el resto ni se entera (el drop simplemente desaparece).
var _suelo: Dictionary = {}        # id -> dict del item (solo lo llena el host)
var _drops: Dictionary = {}        # id -> nodo drop_pickup (en todos los peers)
var _next_id: int = 1              # contador de ids del host


# --- OBJETOS DEL SUELO (hito 2): soltar y recoger con autoridad del host --------------------

# Item -> dict de red. Lo minimo para reconstruirlo en la otra maquina: el MaterialData es un
# .tres del proyecto (viaja por ruta, igual que los consumibles en el guardado) y el Cristal
# son dos enteros. Mismo criterio que save_data, pero desmontado.
func _item_a_dict(item: Resource) -> Dictionary:
	if item is MaterialItem:
		var m := item as MaterialItem
		# La TALLA va con el: en un pez es media identidad del ejemplar (su corona sale de ella, ver
		# MaterialItem.corona). Sin esto, todo pescado que cruzaba el cable volvia a 0 cm -- y por ahi
		# pasa la bolsa entera de quien no es el host cada vez que se sincroniza, asi que un pez trofeo
		# se convertia en un pez del monton sin que nadie tocara nada.
		var dm: Dictionary = {"t": "mat", "ruta": m.data.resource_path, "calidad": int(m.calidad), "cm": m.cm}
		if m.n > 1:
			dm["n"] = m.n   # un MONTON del baul contado (ver Monton)
		return dm
	if item is Cristal:
		var c := item as Cristal
		var dc: Dictionary = {"t": "cri", "categoria": c.categoria, "calidad": int(c.calidad)}
		if c.n > 1:
			dc["n"] = c.n
		return dc
	if item is ConsumableData:
		# Solo la RUTA: un consumible no tiene estado por unidad (la bolsa es un contador por .tres),
		# asi que el .tres del proyecto ES el objeto. load() cachea, o sea que al rehidratarlo sale
		# la MISMA instancia que usa Game.consumables como clave -- y por eso recogerlo suma en la
		# pila que ya tenias en vez de abrir una segunda entrada con el mismo nombre.
		return {"t": "con", "ruta": (item as ConsumableData).resource_path}
	return _Equipo.a_dict(item) if _Equipo.se_suelta(item) else {}


func _item_de_dict(d: Dictionary) -> Resource:
	if d.get("t") == "mat":
		var data: MaterialData = load(str(d["ruta"]))   # load() cachea: misma instancia que la bolsa
		if data == null:
			return null
		var m := MaterialItem.crear(data, int(d["calidad"]))
		m.cm = float(d.get("cm", 0.0))   # 0 si viene de una version que aun no la mandaba
		m.n = maxi(1, int(d.get("n", 1)))   # un MONTON (baul contado); sin "n" es una pieza
		return m
	if d.get("t") == "cri":
		var c := Cristal.new()
		c.categoria = int(d["categoria"])
		c.calidad = int(d["calidad"])
		c.n = maxi(1, int(d.get("n", 1)))
		return c
	if d.get("t") == "con":
		return load(str(d["ruta"])) as ConsumableData
	return _Equipo.de_dict(d) if d.get("t") == _Equipo.TIPO else null


# La llama Game.al_suelo.soltar_item cuando hay sesion: en vez de plantar el pickup en local, se pide
# al host (que asigna id y lo difunde a TODOS, tu incluido). El offset aleatorio ya viene
# calculado en pos por quien suelta: asi ambas maquinas ven el drop en el MISMO sitio.
# 'lugar' vacio = donde estoy. LA SALA tiene que decirlo (26/10): su lugar es "sala", no un piso, y lo que suelta ella
# (el cristal de un cadaver que se pudre, las flechas que se recuperan al acabar una pelea) se apuntaba alli y no lo veia
# nadie.
func solicitar_soltar(item: Resource, pos: Vector2, n: int = 1, lugar: String = "") -> void:
	if lugar == "":
		lugar = Net._mi_lugar
	var d := _item_a_dict(item)
	if d.is_empty():
		return
	if n > 1:
		d["n"] = n   # un MONTON de iguales en un solo drop (las flechas que se recuperan)
	# (04/12, SALA DUENA) SOLO LA SALA pone cosas en el suelo. Un jugador suelta lo SUYO con la operacion "soltar"
	# (cartera_ops_botin), que lo saca de su bolsa: antes aqui se podia plantar cualquier cosa.
	if Net.activo and not Net.es_host:
		push_error("[suelo] un jugador no planta cosas: usa Game.al_suelo.soltar_por_sala")
		return
	_registrar_y_difundir(d, pos, lugar)


# Solo host: apunta el drop en el registro y lo difunde (a los peers por RPC, a si mismo directo).
# Guarda pos y LUGAR: un peer que entre despues (o que viaje a ese lugar) tiene que verlo.
func _registrar_y_difundir(d: Dictionary, pos: Vector2, lugar: String) -> void:
	_hacer_hueco_en(lugar)
	var id := _next_id
	_next_id += 1
	_suelo[id] = {"d": d, "pos": pos, "lugar": lugar}
	var red: Dictionary = IdsRed.a_red(d)
	for p in Net.peers_en(lugar):   # solo a los de ese sitio (ver Net.peers_en)
		_spawn_drop.rpc_id(p, id, red, pos, lugar)
	_spawn_drop(id, d, pos, lugar)


# TOPE de cosas tiradas por LUGAR. Desde que la mazmorra no se cierra al volver al pueblo (ver
# _cerrar_expedicion), el suelo de un piso no lo vacia nadie: en una sesion larga se acumulan cientos
# de pickups que el host difunde a todo el que entra. El tope es generoso a proposito —cabe de sobra
# lo que se te caiga por sobrepeso en una bajada— y al llegar tira el MAS VIEJO, que es el que menos
# posibilidades tiene de que alguien vuelva a por el (los ids son crecientes, asi que la clave mas
# baja de ese lugar es la mas antigua).
const SUELO_TOPE_POR_LUGAR := 60

func _hacer_hueco_en(lugar: String) -> void:
	var ids: Array = []
	for id in _suelo:
		if _suelo[id]["lugar"] == lugar:
			ids.append(id)
	if ids.size() < SUELO_TOPE_POR_LUGAR:
		return
	ids.sort()
	var sobran: int = ids.size() - SUELO_TOPE_POR_LUGAR + 1
	# (16/12) El EQUIPO no se tira por falta de sitio: es unico y alguien lo ha dejado para otro.
	ids = ids.filter(func(x): return _suelo[x]["d"].get("t") != _Equipo.TIPO)
	sobran = mini(sobran, ids.size())
	for i in range(sobran):
		var viejo: int = ids[i]
		_suelo.erase(viejo)
		for p in Net.peers_en(lugar):
			_despawn_drop.rpc_id(p, viejo)
		_despawn_drop(viejo)
	print("[suelo] %s estaba lleno (%d): se van los %d mas viejos" % [lugar, ids.size(), sobran])


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _spawn_drop(id: int, d: Dictionary, pos: Vector2, lugar: String) -> void:
	if not PisoVivo.lleva(lugar):
		Net.contar_de_otro_sitio()
		return   # eso esta en OTRO sitio (otro piso, o el pueblo): aqui no se pinta
	d = IdsRed.de_red(d)
	var item := _item_de_dict(d)
	var mundo: Node = PisoVivo.raiz_del_lugar(lugar, get_tree())
	if item == null or mundo == null:
		return
	var pickup: Node2D = _DROP_PICKUP.new()
	pickup.setup(item, int(d.get("n", 1)))
	pickup.set_meta("net_id", id)   # la clase no se toca: el id de red viaja como meta
	mundo.add_child(pickup)
	pickup.global_position = pos
	_drops[id] = pickup


# La llama player.gd al pulsar F sobre un drop CON net_id: se pide al host en vez de cogerlo.
func solicitar_recoger(id: int) -> void:
	if Net.es_host:
		_resolver_recogida(id, 1)
	else:
		_pedir_recoger.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_recoger(id: int) -> void:
	if not Net.es_host:
		return
	_resolver_recogida(id, multiplayer.get_remote_sender_id())


# Solo host: arbitra la carrera. El PRIMERO que llega se lo lleva; a los demas ni agua (regla
# del diseño: sin mensaje, el drop simplemente ya no esta — su nodo cae con _despawn_drop).
func _resolver_recogida(id: int, ganador: int) -> void:
	if not _suelo.has(id):
		return   # llego tarde: silencio
	var d: Dictionary = _suelo[id]["d"]
	var lugar: String = String(_suelo[id]["lugar"])
	if not _Alcance.llega(ganador, lugar, _suelo[id]["pos"]):
		return   # (07/12) de lejos (u otro piso) no se recoge: silencio, como el que llega tarde
	# PRIMERO a su bolsa (la suya de la sala, net_cartera) y luego fuera del suelo: si no se le puede dar, se queda ahi.
	if d.get("t") == _Equipo.TIPO:
		if not _Equipo.dar(ganador, d):
			return
	elif not bool(Net.cartera.cobrar_de(ganador, "embolsar", [d]).get("ok", false)):
		return
	_suelo.erase(id)
	for p in Net.peers_en(lugar):
		_despawn_drop.rpc_id(p, id)
	_despawn_drop(id)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _despawn_drop(id: int) -> void:
	var n = _drops.get(id)
	if n != null and is_instance_valid(n):
		n.queue_free()
	_drops.erase(id)


# --- UN ENEMIGO SE COME UN CRISTAL DEL SUELO (05/10, ver ComerCristales) ---------------------
# El bicho lo simula el dueño del piso, pero el suelo es del HOST: el cristal se le PIDE, igual que cuando
# lo recoge un jugador, y gana el primero que llega (otro bicho, o tu agachandote a por el). La respuesta
# vuelve al dueño con el id del BICHO, que es quien estaba esperando.
func solicitar_comer(id: int, bicho: Node) -> void:
	if bicho == null or not bicho.has_meta("net_id"):
		return
	var bid: int = int(bicho.get_meta("net_id"))
	if Net.es_host:
		_resolver_comida(id, bid, 1)
	else:
		_pedir_comer.rpc_id(1, id, bid)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_comer(id: int, bid: int) -> void:
	if not Net.es_host:
		return
	_resolver_comida(id, bid, multiplayer.get_remote_sender_id())


# Solo host: como _resolver_recogida, pero el premio va al BICHO. d vacio = llego tarde.
func _resolver_comida(id: int, bid: int, dueno: int) -> void:
	var d: Dictionary = {}
	if _suelo.has(id) and _suelo[id]["d"].get("t") == "cri":
		d = _suelo[id]["d"]
		_suelo.erase(id)
		# No se borra: en cada maquina ESE cristal se le mete dentro al bicho (ver ComerCristales.tragar_visual).
		_tragar_drop.rpc(id, bid)
		_tragar_drop(id, bid)
	if dueno == 1:
		_comida_concedida(bid, d)
	else:
		_comida_concedida.rpc_id(dueno, bid, IdsRed.a_red(d))


# El cristal 'id' se lo come el bicho 'bid': el MISMO nodo del suelo se le mete dentro. El bicho es el de verdad en el
# que simula el piso y su espejo en los demas; si aqui no esta (otro piso, aun no ha llegado), se borra sin mas.
@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _tragar_drop(id: int, bid: int) -> void:
	var n = _drops.get(id)
	_drops.erase(id)
	if n == null or not is_instance_valid(n):
		return
	var bicho = Net.enemigos._enem_nodos.get(bid)
	if bicho == null or not is_instance_valid(bicho):
		bicho = Net.enemigos._enemigos.get(bid, {}).get("nodo")
	if bicho != null and not is_instance_valid(bicho):
		bicho = null
	ComerCristales.tragar_visual(n, bicho)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _comida_concedida(bid: int, d: Dictionary) -> void:
	var reg: Dictionary = Net.enemigos._enemigos.get(bid, {})
	var bicho = reg.get("nodo")
	if bicho == null or not is_instance_valid(bicho) or bicho.get("comer") == null:
		return
	var cri: Resource = _item_de_dict(IdsRed.de_red(d)) if not d.is_empty() else null
	bicho.comer.concedido(cri as Cristal)
