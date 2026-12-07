# ============================================================
# ADMITIR Y ECHAR: echar, admitir, hora y semilla del pueblo, presentarse, rechazado, registrar y olvidar peers
# (tema de net.gd; llega a la capa por _red)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net.gd")

var _red   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_red = capa


# Echar a alguien DICIENDO por que. El respiro es obligatorio: los RPC salen en el siguiente poll, y
# desconectar en el mismo frame tira el paquete sin enviarlo (el cliente se quedaria sin saber por que
# se le echo, que es como estaba antes de que el motivo viajara).
func _echar(quien: int, motivo: String) -> void:
	_red._rechazado.rpc_id(quien, motivo)
	await _red.get_tree().create_timer(0.3).timeout
	_red._en_la_puerta.erase(quien)
	_red._identidades.erase(quien)
	if _red.multiplayer.multiplayer_peer != null:
		_red.multiplayer.disconnect_peer(quien)


# METERLE DENTRO de verdad. Es el cuerpo que antes era la segunda mitad de _saludar; se extrajo
# porque en un mundo compartido hay un paso intermedio (darle su personaje) y hasta que lo tenga no
# puede entrar.
func _admitir(quien: int, color: Color, metal: float, nombre: String, lugar: String,
		huella: int, alpha: float, piezas: Dictionary = {}) -> void:
	_red._en_la_puerta.erase(quien)
	# Presentaciones cruzadas con los que YA estaban (roster): antes de registrar al
	# nuevo, para no presentarselo a si mismo. Cada cliente que ya estaba se entera del nuevo, y al
	# nuevo se le pasa la lista entera. Sin esto, dos clientes serian invisibles entre si.
	for otro in _red._peers:
		var p: Dictionary = _red._peers[otro]
		# Al que ya estaba: aqui viene uno nuevo.
		_red._presentar_ajeno.rpc_id(otro, quien, color, metal, nombre, lugar, huella, alpha, [], piezas)
		# Al nuevo: este otro ya estaba (con SUS datos, sequito incluido).
		_red._presentar_ajeno.rpc_id(quien, otro, p["color"], p["metal"], p["nombre"], p["lugar"],
			int(p.get("huella", 0)), float(p.get("alpha", 1.0)), IdsRed.a_red(p.get("comps", [])),
			p.get("piezas", {}))
	# Presentarme al nuevo (registra al HOST en su _peers) ANTES de registrarle yo: _registrar_peer
	# dispara mi anunciar_grupo(), y si su _set_grupo llegara antes que este _presentarse, el cliente
	# aun no me tendria en _peers y lo tiraria en la puerta (mi sequito no le apareceria). Viaja la
	# SEMILLA del mundo del host (para generar la MISMA mazmorra sin replicar geometria) y mi lugar.
	_red._presentarse.rpc_id(quien, Game.player_color, Game.player_metalico, Game.player_nombre,
		_red._mi_lugar, Game.semilla_mundo, Game.tienda.tienda_t2_abierta(), _red.fotos.publicar_pj(Game.grupo.lider()),
		Game.player_color_alpha, PackedInt32Array(Game.reloj_jefes.pisos_desbloqueados()),
		Game.grupo.lider().aspecto_completo()["piezas"])
	# Registro mutuo (en el host): apunta al nuevo y me re-anuncia el grupo a todos, el ya incluido.
	_registrar_peer(quien, color, metal, nombre, lugar, huella, alpha, true, piezas)
	_red.estado_cambiado.emit("%s se ha unido." % nombre)
	# Y ponerle al dia el SUELO de su lugar: lo que ya estaba soltado antes de que entrara.
	for id in _red.suelo._suelo:
		if _red.suelo._suelo[id]["lugar"] == lugar:
			_red.suelo._spawn_drop.rpc_id(quien, id, IdsRed.a_red(_red.suelo._suelo[id]["d"]), _red.suelo._suelo[id]["pos"], lugar)
	# Estado compartido del hogar (el del HOST): bote y cofre. El BAUL no: lo pide cuando abre algo que lo lee
	# (Net.hogar.necesito_baul).
	_red.hogar._set_bote.rpc_id(quien, Game.bote_dinero)
	_red.hogar._set_cofre.rpc_id(quien, Mod.zip(Game.cofre_equipo))
	_red.hogar._set_cofre_consumibles.rpc_id(quien, IdsRed.claves_a_red(Game.cofre_consumibles))
	# Los encargos en marcha y quien hay en el hogar de todos: sin esto entraria viendo el hogar
	# vacio y solo se le poblaria al primer cambio.
	_red.hogar._set_encargos.rpc_id(quien, Game.encargos)
	_red.hogar._set_roster_hogar.rpc_id(quien, Mod.zip(_red.hogar._construir_roster()))
	# Y la LIBRETA del mundo (mapa + niebla): al entrar en mi mundo recoge lo que yo tenga descubierto.
	_red.mapa._set_mapa_sesion.rpc_id(quien, _red.mapa.libreta_a_red(_red.mapa._mapa_sesion, _red.mapa._vistas_sesion))
	# LA BIBLIOTECA DEL MUNDO. Mientras jugais juntos es COMUN: lo que lea uno cuenta para todos, que
	# es lo que se espera de una estanteria compartida -- si tu hermano ya se ha leido el del kebab,
	# el texto esta desbloqueado y no tiene sentido que a ti te lo vuelva a dar el gacha.
	# Al desconectar, cada uno recupera la suya (ver Game.partidas.exportar_partida_invitado).
	_red.hogar._set_biblioteca.rpc_id(quien, Game.biblioteca)
	# Y LO DESCUBIERTO: las recetas que ya se enseñan en este mundo (ver _set_vistos_mundo).
	_red.hogar._set_vistos_mundo.rpc_id(quien, _red.hogar._vistos_de_todos())
	_red.hogar._set_tiradas_novato.rpc_id(quien, Game.tiradas_novato)
	# Y la SEMILLA DEL PUEBLO, para que sus cañas caigan donde las mias.
	if _red.semilla_pueblo == 0:
		_red.semilla_pueblo = Game.reloj_pisos.semilla_pueblo
	_red._set_semilla_pueblo.rpc_id(quien, _red.semilla_pueblo)
	# Y SU HORA, para que el dia y la noche del pueblo (CicloDia) vayan a la par aunque el reloj de algun
	# PC vaya adelantado o atrasado. Lo que tarde en llegar (milisegundos) no se ve en un ciclo de 40 min.
	_red._set_hora_pueblo.rpc_id(quien, Time.get_unix_time_from_system() + float(Encargos.desfase_prueba))


# --- AVATARES -------------------------------------------------------------------------------

# Registra los DATOS de un peer y, si comparte mi lugar, le monta el nodo visual.
#
# 'avisar' (por defecto true) dispara los efectos de "acabamos de conocernos": re-anunciar MI
# sequito y, en el host, recontar humanos. Se pone a FALSE cuando el host me PRESENTA a varios peers
# ajenos de golpe (_presentar_ajeno): alli no quiero N difusiones de grupo en cascada ni tocar el
# recuento (los ajenos no cambian cuantos humanos hay: eso lo lleva el host aparte).
func _registrar_peer(peer_id: int, color: Color, metal: float, nombre: String, lugar: String,
		huella: int = 0, alpha: float = 1.0, avisar: bool = true,
		piezas: Dictionary = {}) -> void:
	# De la FOTO de la cara solo viaja su HUELLA: la foto la tiene Net.fotos, que la pide si no la tiene y avisa al
	# llegar (_on_foto_llegada repinta su cuerpo). Se guarda por peer para poder repintarle cada vez que se recrea
	# (al cambiar de piso, por ejemplo).
	# El ALPHA es la opacidad del color SOBRE la imagen (color_alpha del shader): sin el, el color
	# tapaba del todo la cara del compañero (se fijaba a 1.0).
	_red._peers[peer_id] = {"color": color, "metal": metal, "nombre": nombre,
		"lugar": lugar, "pos": Vector2.INF, "peleando": false, "comps": [],
		"huella": huella, "alpha": alpha, "piezas": piezas}
	if PisoVivo.lleva(lugar):
		_red.avatares_red._crear_avatar_nodo(peer_id)
	_red.jugadores.forzar_estado()   # el nuevo tiene que verme ya, aunque este quieto
	if _red.es_host:
		_red.pisos.contar_piso_arena(peer_id)
	if avisar:
		# Acabamos de conocernos: le digo como es MI sequito (el suyo me llegara igual). Sin esto, los
		# acompañantes del que ya estaba saldrian sin cara hasta que tocara su equipo. La SALA no tiene.
		if not _red.soy_sala:
			_red.jugadores.anunciar_grupo()
		# El HOST recuenta y difunde el numero de humanos (los clientes reajustan al recibirlo).
		if _red.es_host:
			_red.lugar_red._sync_humanos()


# Limpia la parte VISUAL y el registro de un peer: su avatar, su sequito y su entrada en _peers.
# El arbitraje del host (vetas, pisos, peleas) NO va aqui: eso se queda en _on_peer_disconnected,
# que es lo unico que corre cuando de verdad se cae un socket. Esto lo llaman los dos caminos.
func _olvidar_peer(peer_id: int) -> void:
	var a = _red._avatares.get(peer_id)
	if a != null and is_instance_valid(a):
		a.queue_free()
	_red._avatares.erase(peer_id)
	_red.jugadores._quitar_companeros(peer_id)
	# (07/12) DONDE ESTABA, antes de olvidarle: si no, solo quedaba apuntado si la sala habia guardado mientras tanto, y al
	# volver le mandaba al pueblo (prueba_town_pelea_guardada fallaba a veces).
	if _red.es_host:
		_red.pisos.posiciones_al_dia()
		_red.mover.olvidar(peer_id)   # (07/12) y su sombra (net_mover.gd)
	_red._peers.erase(peer_id)
	_red._viajando.erase(peer_id)
