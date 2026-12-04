# ============================================================
# LOS CAIDOS Y LAS PELEAS GUARDADAS: cortesia, desgaste a la sala, vuelta, retomar, plantilla, guardadas y marcas
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net_peleas.gd")

var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


# Se acabo el rato de alguien que no ha vuelto: lo vivido a su ficha (en la sala) y sus personajes fuera.
func _vencer_cortesia() -> void:
	if _np._caidos.is_empty():
		return
	for peer in _np._caidos.keys():
		if Time.get_ticks_msec() - int(_np._caidos[peer]["t"]) < int(Mod.CORTESIA * 1000.0):
			continue
		var c: Dictionary = _np._caidos[peer]
		_np._caidos.erase(peer)
		var pe = c.get("pe", Game.pelea)   # sin tipar: la pelea puede haberse ido ya
		if not is_instance_valid(pe):
			continue
		_desgaste_a_la_sala(peer, String(c.get("ident", "")), pe)
		var p: Node = _np.llegada._pantalla_combate(pe)
		if p != null and (p.get("salidas") != null):
			p.salidas.sacar_a(peer, "%s no ha vuelto: sus personajes dejan la pelea." % String(c.get("nombre", "Tu compañero")))


# Lo que vivieron los dobles de un jugador que ya no esta conectado, a la sala (que lo apunta en su ficha
# del mundo, o se lo manda si ya ha vuelto con otra conexion).
func _desgaste_a_la_sala(peer: int, ident: String, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if not pe.dobles.has(peer):
		return
	var lote: Array = []
	for doble in pe.dobles[peer]:
		Game.estados_mapa.volcar_desgaste_en_ficha(doble)
		lote.append(Net.partida.desgaste_a_dict(doble))
	pe.dobles.erase(peer)
	if ident == "":
		push_warning("[pelea] lo vivido por los personajes del peer %d se pierde: no se sabe de quien era" % peer)
		return
	Net.cartera.devolver_municion(ident, lote)
	Net.partida.desgaste_de_ausente(ident, lote)


func _mio_de_la_plantilla(uid: String) -> PersonajeData:
	var pj: PersonajeData = Game.grupo.pj_por_uid(uid)
	if pj != null:
		return pj
	for x in Game.party:
		if x != null and String((x as PersonajeData).uid) == uid:
			return x
	return null


# Quien es el dueño de un personaje de la pelea: el conectado, el que se ha caido (y sigue en cortesia) o el que aun no
# ha vuelto de una pelea rehecha.
func _ident_en_pelea(peer: int) -> String:
	var ident: String = Net.lugar_red._identidad_de_peer(peer)
	if ident == "":
		ident = String(_np._ident_de_ido.get(peer, ""))
	if ident == "" and _np._caidos.has(peer):
		ident = String(_np._caidos[peer].get("ident", ""))
	return ident


# EN LA SALA: 'peer' (identidad 'ident') llega a 'lugar'. Si alli hay una pelea guardada con personajes suyos, se rehace.
func _rehacer_guardadas(peer: int, ident: String, lugar: String) -> void:
	if not Net.soy_sala or _np._guardadas.is_empty() or not lugar.begins_with("piso:"):
		return
	for g in _np._guardadas.duplicate():
		if String(g.get("lugar", "")) != lugar:
			continue
		var suya := false
		for fila in (g["estado"] as Dictionary).get("aliados", []):
			suya = suya or String(fila.get("ident", "")) == ident
		if not suya:
			continue
		var piso: PisoVivo = PisoVivo.del_lugar(lugar)
		if piso == null:
			print("[pelea] la pelea guardada en %s espera: el piso aun no esta montado" % lugar)
			continue
		_np._guardadas.erase(g)
		_rehacer(g, piso, peer)


func _rehacer(g: Dictionary, piso: PisoVivo, peer: int) -> void:
	var estado: Dictionary = g["estado"]
	var base: int = int(g.get("base", 0))
	var por_marca: Dictionary = {}
	for n in piso.nodos(&"enemy"):
		if is_instance_valid(n) and n.has_meta("id_pelea"):
			por_marca[int(n.get_meta("id_pelea"))] = n
	_quitar_marcas(piso, base)
	var nodos: Array = []
	var filas_e: Array = []
	for e in estado.get("enemigos", []):
		var n = por_marca.get(base + int(e.get("id", -1)))
		if not bool(e.get("vivo", true)) or n == null or not is_instance_valid(n) or n.esta_muerto() \
				or not n.has_meta("net_id") or _np._enem_ocupados.has(int(n.get_meta("net_id"))) or PeleaViva.de_enemigo(n) != null:
			continue
		nodos.append(n)
		filas_e.append(e)
	if nodos.is_empty():
		print("[pelea] la pelea guardada en %s ya no tiene enemigos: se olvida" % piso.lugar)
		return
	# Un grupo por jugador, en el orden de la pelea (asi los huecos salen como estaban), cada uno con su peer de mentira.
	var grupos: Array = []
	var por_ident: Dictionary = {}
	for fila in estado.get("aliados", []):
		var ident: String = String(fila.get("ident", ""))
		if not por_ident.has(ident):
			por_ident[ident] = {"peer": _np._peer_guardada_next, "fichas": [], "ident": ident}
			_np._peer_guardada_next += 1
			grupos.append(por_ident[ident])
		(por_ident[ident]["fichas"] as Array).append(fila["ficha"])
	var quien: int = int(grupos[0]["peer"])
	var ids: Array = []
	for i in nodos.size():
		var n = nodos[i]
		var nid: int = int(n.get_meta("net_id"))
		_np._enem_ocupados[nid] = quien
		ids.append(nid)
		n.hp_restante = float((filas_e[i]["vol"] as Dictionary).get("hp", -1.0))
		n._combat_triggered = true
		n.velocity = Vector2.ZERO
		n._cancelar_aviso()
	var pe := PeleaViva.new()
	pe.name = "Pelea"
	pe.humano = peer
	pe.marca = base
	piso.add_child(pe, true)
	var huecos: Dictionary = Game.en_pelea.abrir_pelea_de_fichas(nodos, false, grupos, pe)
	var p: Node = _np.llegada._pantalla_combate(pe)
	if huecos.is_empty() or p == null or pe.id == 0:
		print("[pelea] la sala no ha podido rehacer la pelea guardada en %s" % piso.lugar)
		pe.queue_free()
		_np.pedir_pelea._soltar_reservados(ids, quien)
		return
	_np._peleas[pe.id] = pe
	pe.participantes.clear()   # los peers de mentira no tienen pantalla: nada de instantaneas (marcar_caido, abajo)
	# Lo vivido encima: cada personaje por su uid (las filas van en el orden de la pelea vieja).
	var cs: Array = []
	for fila in estado.get("aliados", []):
		var c: Combatant = null
		for i in pe.aliados_pjs.size():
			if pe.aliados_pjs[i] != null and String((pe.aliados_pjs[i] as PersonajeData).uid) == String(fila.get("uid", "")):
				c = pe.aliados_cs[i]
				break
		cs.append(c)
	p.retomar(estado, cs, filas_e, "La pelea sigue donde la dejasteis.")
	# TODOS EN CORTESIA: el que acaba de volver recupera a los suyos enseguida (revisar_vuelta, justo detras); los demas
	# tienen el rato de siempre para volver.
	var ahora: int = Time.get_ticks_msec()
	for gr in grupos:
		_np.marcar_caido(int(gr["peer"]), String(gr["ident"]), "%s aún no ha vuelto: sus personajes defienden solos un rato.")
		_np._caidos_sala[String(gr["ident"])] = {"peer": int(gr["peer"]), "lugar": piso.lugar, "t": ahora}
	print("[pelea] la sala rehace la pelea guardada en %s (pelea %d): %d de %d enemigos, %d jugador(es)" % [
		piso.lugar, pe.id, nodos.size(), (estado.get("enemigos", []) as Array).size(), grupos.size()])


# A un enemigo de una pelea guardada le ha pegado otro (decidido, 22/10): la pelea se olvida.
func _olvidar_guardada_de(n: Node) -> void:
	var marca: int = int(n.get_meta("id_pelea"))
	n.remove_meta("id_pelea")
	var piso: PisoVivo = PisoVivo.de(n)
	if piso == null:
		return
	for g in _np._guardadas.duplicate():
		var base: int = int(g.get("base", 0))
		if String(g.get("lugar", "")) == piso.lugar and marca >= base and marca < base + 10:
			_np._guardadas.erase(g)
			_quitar_marcas(piso, base)
			print("[pelea] le pegan a un enemigo de la pelea guardada en %s: se olvida" % piso.lugar)


func _quitar_marcas(piso: PisoVivo, base: int) -> void:
	for n in piso.nodos(&"enemy"):
		if is_instance_valid(n) and n.has_meta("id_pelea") and int(n.get_meta("id_pelea")) >= base \
				and int(n.get_meta("id_pelea")) < base + 10:
			n.remove_meta("id_pelea")
