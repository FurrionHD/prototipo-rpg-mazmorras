# ============================================================
# PEDIR Y ABRIR LA PELEA: encaminar, resolver, reservar el grupo, empujar, entregar y abrirla aqui o en la sala
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net_peleas.gd")

var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


# SOLO host: la resuelve la sala, que lleva todos los pisos (etapa 2).
func _encaminar_pelea(id: int, lugar: String, quien: int) -> void:
	Net.mover.golpe_de(quien)   # (07/12) le ha pegado: los pasos del golpe, quietos (lo dice la sala, no su juego)
	if PisoVivo.dueno_de(lugar) and not preload("res://scripts/net/red/alcance_sala.gd").pelea_con(quien, id):
		await _np.get_tree().create_timer(0.3, true).timeout   # (sus ultimos pasos van por otro canal: se les da un momento)
	if PisoVivo.dueno_de(lugar) and preload("res://scripts/net/red/alcance_sala.gd").pelea_con(quien, id):
		_resolver_pelea(id, quien, lugar)
	else:
		_responder_pelea(quien, [], false)   # la sala no lleva ese piso: no hay pelea que dar


# SOLO el dueño: arbitra. Reserva el bicho y sus vecinos y responde con sus ids (vacio = ocupado).
# El grupo lo calcula vecinos(), el mismo que en solitario: es quien tiene los nodos reales y sabe
# quien esta al lado, con el tope MAX_COMBATIENTES.
func _resolver_pelea(id: int, quien: int, lugar: String, intento: int = 0) -> void:
	var e: Dictionary = Net.enemigos._enemigos.get(id, {})
	var nodo = e.get("nodo") if not e.is_empty() else null
	# ¿Ese bicho YA lo esta peleando alguien? Entonces la respuesta no es "ocupado", es una
	# INVITACION A UNIRSE a esa pelea (hito 5.4-C): es lo que espera el jugador cuando ve a su
	# compañero peleando y va a echar una mano.
	var pelea: int = _pelea_del_enemigo(id, nodo)
	if pelea > 0:
		var pe: PeleaViva = _np._peleas.get(pelea)
		# YA ES SUYA (12/10): el bicho le alcanzo mientras su espadazo terminaba y la pelea ya va de camino.
		if pe != null and pe.participantes.has(quien):
			return
		_responder_pelea(quien, [], false, pelea)
		return
	if pelea < 0:
		# RESERVADO Y MONTANDOSE (las fichas de quien le pego van de camino). Si es el mismo, ya es suya; si es otro,
		# se le contesta en cuanto exista la pelea, para que entre en ella.
		if -pelea == quien:
			return
		if intento < Mod.REINTENTOS_MONTANDO:
			_np.get_tree().create_timer(Mod.ESPERA_MONTANDO, true).timeout.connect(
				_resolver_pelea.bind(id, quien, lugar, intento + 1))
			return
		_responder_pelea(quien, [], false)
		return
	_responder_pelea(quien, _reservar_grupo(nodo, id, quien), false)


# SOLO el dueño: ¿en QUE pelea esta metido este bicho? Su id (etapa 3); 0 = en ninguna; -peer = reservado para 'peer'
# y su pelea aun se esta montando.
#
# La reserva dice a nombre de quien se congelo. Sin reserva pero congelado es una pelea MIA (las
# propias no pasan por _enem_ocupados, las monta enemy._start_combat) -- salvo que ahora mismo yo solo
# este ESPEJANDO la de otro, y entonces la pelea es de ese otro. Antes se daba siempre por mia, y al que
# venia a ayudar se le mandaba a pedir sitio a alguien que no ejecutaba nada ("ya no esta disponible").
func _pelea_del_enemigo(id: int, nodo) -> int:
	if nodo != null and is_instance_valid(nodo):
		var pe: PeleaViva = PeleaViva.de_enemigo(nodo)
		if pe != null and pe.id != 0:
			return pe.id
		if nodo.has_method("esta_muerto") and nodo.esta_muerto():
			return 0
	var r: int = int(_np._enem_ocupados.get(id, 0))
	return -r if r != 0 else 0


# SOLO el dueño: reserva un bicho y a sus vecinos para la pelea de 'quien' y los congela. Devuelve
# los net_id reservados (vacio = no habia nada que dar). Extraido para que lo usen las DOS vias:
# la que pide el jugador al atacar, y la que EMPUJA el dueño cuando un bicho alcanza a alguien.
func _reservar_grupo(nodo, id: int, quien: int) -> Array:
	var ids: Array = []
	if nodo == null or not is_instance_valid(nodo) or _np._enem_ocupados.has(id):
		return ids
	# El que acaba de salir de una pelea y esta en sus 3 s quieto se puede volver a pelear (antes contestaba
	# "ese enemigo ya esta peleando con otro" a quien le pegaba, playtest 08/10).
	if nodo.has_method("soltar_congelado"):
		nodo.soltar_congelado()
	if nodo.esta_muerto() or nodo.get("_combat_triggered"):
		return ids
	for n in nodo.vecinos():
		if not is_instance_valid(n) or not n.has_meta("net_id"):
			continue
		var nid: int = n.get_meta("net_id")
		if _np._enem_ocupados.has(nid):
			continue
		if n.has_meta("id_pelea"):
			_np.caidos_red._olvidar_guardada_de(n)   # era de una pelea guardada cuyo dueño no ha vuelto: le han pegado, se olvida
		_np._enem_ocupados[nid] = quien
		n._combat_triggered = true      # congelado: ya esta en una pelea (la de otro)
		n.velocity = Vector2.ZERO
		n._cancelar_aviso()
		ids.append(nid)
	return ids


# La respuesta vuelve al destinatario. El dueño es siempre la sala (etapa 2), que es tambien la que ejecuta
# la pelea (ver _entregar_pelea).
func _responder_pelea(quien: int, ids: Array, emboscada: bool, anfitrion: int = 0) -> void:
	if Net.es_host:
		_entregar_pelea(quien, ids, emboscada, anfitrion)


# SOLO host: la pelea ya reservada llega a su destinatario. La ejecuta la sala (etapa 3): se le dice al jugador que le
# mande sus fichas a ella.
func _entregar_pelea(para: int, ids: Array, emboscada: bool, anfitrion: int, _desde_ms: int = -1) -> void:
	# LA EJECUTA LA SALA (etapa 3, 22/10): el jugador le manda sus fichas a ella (_abre_mi_pelea) y la ve en espejo.
	if not ids.is_empty() and anfitrion == 0 and Net.soy_sala and para != 1:
		_np._pelea_en_ejecutor.rpc_id(para, ids, emboscada, 1)
		return
	if para == 1:
		_np._pelea_resuelta(ids, emboscada, anfitrion)
	else:
		_np._pelea_resuelta.rpc_id(para, ids, emboscada, anfitrion)


# EN LA SALA (etapa 3): llegan las fichas de quien pega (o de a quien embisten). Se monta una pelea NUEVA con los
# enemigos de verdad que sigan reservados a su nombre, colgada del piso de esos enemigos, y se le abre el espejo.
func _abre_en_la_sala(quien: int, ids: Array, emboscada: bool, fichas: Array, vel: float) -> void:
	var nodos: Array = []
	var mios: Array = []
	for i in ids:
		if int(_np._enem_ocupados.get(int(i), 0)) != quien:
			continue   # ya no es suyo (se solto, o lo cogio otra pelea)
		var n = _np.llegada._nodo_de_id(int(i))
		if n != null and is_instance_valid(n) and not n.esta_muerto():
			nodos.append(n)
			mios.append(int(i))
	var sobran: Array = []
	for i in ids:
		if not mios.has(int(i)):
			sobran.append(int(i))
	_soltar_reservados(sobran, quien)
	# YA ESTA EN UNA PELEA (le han metido por otro lado mientras llegaban sus fichas): los bichos entran en ella.
	var ya: PeleaViva = _np._pe_de_peer(quien)
	if ya != null and ya.id != 0:
		_meter_reservados(mios, ya)
		return
	var piso: PisoVivo = PisoVivo.de(nodos[0]) if not nodos.is_empty() else null
	if piso == null or fichas.is_empty():
		_soltar_reservados(mios, quien)
		_np._union_denegada.rpc_id(quien, "Ese enemigo ya no está.")
		return
	var pe := PeleaViva.new()
	pe.name = "Pelea"
	pe.humano = quien
	piso.add_child(pe, true)
	var huecos: Dictionary = Game.en_pelea.abrir_pelea_de_fichas(nodos, emboscada, [{"peer": quien, "fichas": fichas}], pe)
	var p: Node = _np.llegada._pantalla_combate(pe)
	if huecos.is_empty() or p == null or pe.id == 0:
		print("[pelea] la sala no ha podido montar la pelea de %d (%d bichos)" % [quien, nodos.size()])
		pe.queue_free()
		_soltar_reservados(mios, quien)
		_np._union_denegada.rpc_id(quien, "Esa pelea no se ha podido abrir.")
		return
	_np._peleas[pe.id] = pe
	print("[pelea] la sala abre la pelea %d de %d en %s: %d bichos, huecos %s (%d peleas)" % [
		pe.id, quien, piso.lugar, nodos.size(), str(huecos[quien]), _np._peleas.size()])
	p._aplicar_velocidad(vel)
	Mod.olvidar_filas(pe, quien)
	_np._union_ok.rpc_id(quien, pe.id, Net.zip(p.roster_para_espejo()), huecos[quien])


# Bichos ya reservados que entran en una pelea de la sala en marcha. El que no entre (se cierra) se suelta.
func _meter_reservados(ids: Array, pe: PeleaViva) -> void:
	for i in ids:
		var n = _np.llegada._nodo_de_id(int(i))
		if n == null or not is_instance_valid(n) or n.esta_muerto():
			_np._enem_ocupados.erase(int(i))
			continue
		if not Game.en_pelea.unir_enemigo_al_combate(n, -1, pe):
			_soltar_reservados([i], int(_np._enem_ocupados.get(int(i), 0)))


# Reservas que no llegan a ninguna pelea: fuera la reserva y el bicho vuelve a su vida (si no esta ya en una pelea).
func _soltar_reservados(ids: Array, quien: int) -> void:
	for i in ids:
		if int(_np._enem_ocupados.get(int(i), 0)) != quien:
			continue
		_np._enem_ocupados.erase(int(i))
		var n = _np.llegada._nodo_de_id(int(i))
		if n != null and is_instance_valid(n) and not n.esta_muerto() and PeleaViva.de_enemigo(n) == null:
			n.reanudar_tras_combate(-1.0)


# EN LA SALA (13/12): el jugador devuelve un bicho que le embistio y con el que no puede pelear (tenia un minijuego
# delante, ver llegada._llega_pelea). La sala lo rechazaba como si fuera el resultado de una pelea, y el bicho se quedaba
# congelado y reservado para siempre: con eso 'peer_en_pelea' decia que si, y ni le goteaban las pociones ni le corrian los
# estados. Solo vale si es SUYO, sigue vivo y no esta en ninguna pelea: ni heridas ni muertes, eso lo lleva la sala.
func devuelto_sin_pelear(id: int, quien: int) -> bool:
	var n = _np.llegada._nodo_de_id(id)
	if int(_np._enem_ocupados.get(id, 0)) != quien or n == null or not is_instance_valid(n) or n.esta_muerto() \
			or PeleaViva.de_enemigo(n) != null:
		return false
	_soltar_reservados([id], quien)
	print("[pelea] %d devuelve el bicho %d sin pelear: suelto" % [quien, id])
	return true
