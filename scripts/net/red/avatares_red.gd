# ============================================================
# LOS CUERPOS DE LOS DEMAS Y LAS DESCONEXIONES: avatares, fotos, peers que entran y salen, fallos de conexion
# (tema de net.gd; llega a la capa por _red)
# ============================================================
extends RefCounted

const _REMOTE_PLAYER := preload("res://scripts/actors/player/remote_player.gd")

var _red   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_red = capa


# Ha llegado una foto: los cuerpos que la llevan (jugadores y acompañantes), repintados.
func _on_foto_llegada(huella: int) -> void:
	for id in _red._peers:
		if int(_red._peers[id].get("huella", 0)) == huella:
			_red.pintar_avatar(id)
	_red.jugadores.repintar_companeros(huella)


# Monta el nodo visual de un peer YA registrado (solo si compartimos lugar).
# EN LA SALA, AL LLEGAR A UN PISO, SU CUERPO ESPERA A SABER DONDE ESTA (16/12): nacia con la posicion del piso de antes, y un
# bicho que estuviera alli le atacaba y le metia en una pelea a 1600 px de su escalera. Nace con su primera posicion buena
# (net_pisos._recibir_estado). Si ya esta en una pelea (vuelve de un corte), no espera: la pelea necesita su cuerpo.
func espera_sitio(peer_id: int) -> bool:
	var p: Dictionary = _red._peers.get(peer_id, {})
	return _red.soy_sala and String(p.get("lugar", "")).begins_with("piso:") and p.get("pos", Vector2.INF) == Vector2.INF \
		and not _red.peleas.peer_en_pelea(peer_id)


func _crear_avatar_nodo(peer_id: int) -> void:
	if not _red._peers.has(peer_id):
		return
	if _red._avatares.has(peer_id) and is_instance_valid(_red._avatares[peer_id]):
		return
	if espera_sitio(peer_id):
		return
	var p: Dictionary = _red._peers[peer_id]
	# Su cuerpo va al piso de SU lugar: en un cliente es la escena actual (lo de siempre); en la sala, que lleva varios
	# pisos, el de ese lugar (para que los enemigos de ese piso le vean y le persigan).
	var mundo: Node = PisoVivo.raiz_del_lugar(String(p["lugar"]), _red.get_tree())
	if mundo == null:
		return
	var av: Node2D = _REMOTE_PLAYER.new()
	mundo.add_child(av)
	# De quien es este cuerpo: al alcanzarlo un bicho hay que mandarle la pelea a SU dueño. Va como
	# meta, mismo patron que el net_id de bichos y drops.
	av.set_meta("peer_id", peer_id)
	_red._avatares[peer_id] = av
	_red.pintar_avatar(peer_id)
	if p["pos"] != Vector2.INF:
		av.ir_a(p["pos"])   # aparece donde iba, no en el origen
	# Su imbuicion, de lo ultimo que anuncio. Va DESPUES de guardar el avatar en _avatares porque
	# _aplicar_imbue_a_avatares lo busca ahi. Sin esto, entrar a una partida en marcha te mostraba
	# sin rastro a alguien que ya iba imbuido: el reparto en vivo (_set_imbue) solo alcanza a quien
	# ya estaba escuchando.
	_red.jugadores._aplicar_imbue_a_avatares(peer_id, p.get("imbue", PackedInt32Array()))
	# Y su FAROLILLO, por el mismo motivo y con la misma trampa: sin esto, quien entra a mitad de
	# partida (o vuelve a montar la vista al viajar) pinta al compañero con el radio por defecto, que
	# es el suelo duro -- se veria a alguien con un farol bueno alumbrando un palmo hasta que se le
	# gastara el carbon y volviera a anunciar.
	_red.jugadores._aplicar_luz_a_avatares(peer_id, float(p.get("luz", -1.0)))


func _on_peer_disconnected(id: int) -> void:
	var conocido: bool = _red._peers.has(id)
	# Quien era y donde estaba, ANTES de olvidarle: para devolverle su pelea si vuelve (fase 5 de la BD).
	var ident_caido: String = _red.lugar_red._identidad_de_peer(id) if _red.es_host else String(_red.peleas._ident_de_ido.get(id, ""))
	if _red.es_host and ident_caido != "":
		_red.peleas.apuntar_caido(id, ident_caido, String(_red._peers.get(id, {}).get("lugar", "")))
	var piso_viejo: int = _red.pisos._piso_de(id) if _red.es_host else -1   # antes de olvidarle: lo lee de _peers
	_red.admitir_red._olvidar_peer(id)   # avatar, sequito y registro (la parte visual, comun con _quitar_ajeno)
	# Su marcha cuenta como salir de la mazmorra: libera sus vetas y, si era el ultimo
	# dentro, la expedicion se cierra (solo decide el host).
	if _red.es_host:
		# Roster: avisar a los DEMAS clientes de que este se ha ido, para que borren su avatar (en
		# estrella no se enteran por su cuenta). A quien se cayo no hay a quien mandarselo.
		for otro in _red._peers:
			_red._quitar_ajeno.rpc_id(otro, id)
		_red.lugar_red._liberar_vetas_de(id)
		_red.pesca._liberar_pesca_de(id)
		if _red.hogar._taller_dueno == id:   # se fue con el taller cogido: se libera (su crafteo a medias se pierde)
			_red.hogar._taller_dueno = 0
		if _red.hogar._reservas.has(id):   # se fue con material reservado: lo suelta para que el otro lo vea libre
			_red.hogar._reservas.erase(id)
			_red.hogar._set_reservas.rpc(_red.hogar._reservas)
			_red.reservas_cambiadas.emit()
		# Sus filas EN VIVO del hogar se van con el: a partir de ahora manda la foto de
		# jugadores_mundo, que para quien no esta jugando es la buena. Sin esto se quedarian filas de
		# alguien que ya no esta, y vuelve el personaje fantasma por otra puerta.
		var ident_ida: String = _red.lugar_red._identidad_de_peer(id)
		if not ident_ida.is_empty() and _red.hogar._roster_ajeno.erase(ident_ida):
			_red.hogar.marcar_hogar_sucio()
		_red.fotos.olvidar_peer(id)   # si vuelve es otra conexion: lo que pida se le manda de nuevo
		_red.canales.olvidar_peer(id)   # y sus marcas de barrera, tambien de esa conexion
		_red.hogar._con_baul.erase(id)   # y el baul, si lo vuelve a abrir
		# El piso en el que estaba puede haberse quedado vacio (la sala lo congelara).
		_red._viajando.erase(id)
		preload("res://scripts/net/vale_sala.gd").olvidar(id)
		_red.pisos.revisar_vacio(piso_viejo, id)
		# Y si se fue A MEDIA PELEA, los bichos que tenia reservados quedarian congelados para
		# siempre. Que cada dueño suelte los suyos.
		_red.peleas._soltar_reservas_de.rpc(id)
		_red.peleas._soltar_reservas_de(id)
		# Irse NO es morir: se le quita la marca de caido para que no cuente en el "¿habeis muerto
		# todos?" de _registrar_muerte (el que se va tambien deja de contar en _num_humanos).
		_red._muertos.erase(id)
		if _red._dentro.has(id):
			_red._dentro.erase(id)
			if _red._dentro.is_empty():
				_red.pisos._cerrar_expedicion()
	# ¿Se ha ido el que llevaba la pelea que yo estoy espejando? Mi pantalla se queda huerfana:
	# sin el no llegan ni instantaneas ni turnos, y se quedaria colgada para siempre.
	if id == _red.peleas._pelea_anfitrion:
		_red.peleas.salir_pelea._anfitrion_perdido()
	# SE LE HA CAIDO LA CONEXION a alguien de MI pelea (fase 5 de la BD): sus personajes se quedan un
	# rato y juegan solos (ver Net.peleas.marcar_caido). Solo si de verdad no se puede (no son suyos los
	# dobles), salen como antes.
	# (Etapa 3: en la sala, SU pelea de las que lleva.)
	var pe_suya: PeleaViva = _red.peleas._pe_de_peer(id)
	var en_la_suya: bool = pe_suya != null and pe_suya.id != 0 and pe_suya.participantes.has(id)
	if en_la_suya and _red.peleas.marcar_caido(id, ident_caido):
		pass
	# Si se ha ido alguien que estaba en MI pelea, sus personajes salen de ella (y sus reservas ya
	# las suelta el host mas arriba). Si no, la pelea esperaria un turno que no va a llegar nunca.
	elif en_la_suya:
		pe_suya.participantes.erase(id)
		pe_suya.dobles.erase(id)
		var mia: Node = _red.peleas.llegada._pantalla_combate(pe_suya)
		if mia != null and (mia.get("salidas") != null):
			mia.salidas.sacar_a(id)
	# Solo avisar de gente que llego a ENTRAR (registrada): un intento rechazado por codigo
	# tambien dispara esta señal y no es "un jugador que se va".
	_red._modales_de.erase(id)
	if conocido:
		_red.estado_cambiado.emit("Un jugador se ha ido.")
		# Somos uno menos: el host recuenta y difunde; los apartados por cupo van volviendo.
		if _red.es_host:
			_red.lugar_red._sync_humanos()
	# SU IDENTIDAD SE VA CON EL, y va AL FINAL porque lo de arriba todavia la lee. _saludar rechaza a
	# quien traiga una identidad que ya esta dentro, y esto no se borraba nunca: el que salia al menu
	# no podia volver a entrar hasta que el host cerrase la sesion (playtest del 11/09/2026).
	_red._identidades.erase(id)
	_red._en_la_puerta.erase(id)


# El resto de señales de multiplayer.
func _on_peer_connected(_id: int) -> void:
	# El intercambio de aspecto lo dispara el handshake (_saludar/_presentarse), no esta señal:
	# aqui aun no sabemos el codigo ni el aspecto del que entra.
	pass


# Sacar al jugador de la escena en la que esta por orden del host o por un corte de red. TODAS las
# salidas de este tipo tienen que pasar por aqui, y no es cosmetico: la pila de modales vive en Game,
# que es un autoload y PERSISTE entre escenas. Si al jugador se le saca con un menu abierto (el de
# ESC es el caso tipico: el host guarda y cierra mientras el otro lo tiene delante), la pila se queda
# con su pausa puesta y la escena nueva NACE CONGELADA: no responde a nada y la unica salida es
# cerrar el juego a lo bruto. Es el mismo motivo por el que pause_menu._salir limpia antes de
# cambiar de escena.
func _sacar_a_escena(ruta: String) -> void:
	Game.modales.limpiar_modales()
	_red.get_tree().change_scene_to_file(ruta)


func _on_connection_failed() -> void:
	if _red._fase_entrada == "conectando":
		_red.entrada_red._entrada_atascada("conectando")   # ENet se ha rendido antes que mi plazo: lo mismo, con su reintento
		return
	if _red.tunel.modo == "cliente":
		_red.estado_cambiado.emit("No se ha podido llegar por Steam a quien tiene el mundo abierto.")
	else:
		# IP mal escrita, host sin abrir, o no hay red: para el jugador es lo mismo.
		_red.estado_cambiado.emit("No se ha encontrado ninguna partida en esa IP.")
	_red.desconectar()


func _on_server_disconnected() -> void:
	# Se guarda ANTES de limpiar el flag: mas abajo hay que volver a saber si esto fue un rechazo, y
	# si se lee `_fui_rechazado` despues de ponerlo a false siempre parece que no lo fue -- y se le
	# pisaba al jugador el motivo de verdad ("tu identidad ya esta dentro") con un "se cerro el mundo".
	var rechazado: bool = _red._fui_rechazado
	if rechazado:
		_red._fui_rechazado = false
		_red.estado_cambiado.emit(_red._motivo_rechazo)
	else:
		_red.estado_cambiado.emit("El anfitrión ha cerrado la partida.")
	# MUNDO COMPARTIDO: mi personaje vive en el mundo del host, asi que aqui no me queda nada que
	# jugar -- ni pueblo propio al que volver. Al menu de multijugador, y lo que hubiera sin guardar
	# se queda en el ultimo guardado del host (el suyo autoguarda cada minuto).
	if _red.mundo_compartido:
		_red.desconectar()
		if not rechazado:
			_red.estado_cambiado.emit("Se cerró el mundo. Tu personaje queda guardado dentro de él.")
		_sacar_a_escena(Mundos.menu_al_salir())
		return
	# Si me pilla DENTRO de la mazmorra, de vuelta al pueblo: ese piso era del MUNDO DEL HOST
	# (su semilla); sin sesion no tiene sentido seguir alli.
	var en_mazmorra: bool = _red._mi_lugar.begins_with("piso:")
	_red.desconectar()
	if en_mazmorra:
		Game.current_floor = 1
		Game.mapa_visto.olvidar_mazmorra()
		_sacar_a_escena("res://scenes/levels/town.tscn")
