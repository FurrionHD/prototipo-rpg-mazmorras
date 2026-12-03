# ============================================================
# DONDE ESTA CADA UNO: lugar, cambiar de lugar, la vista, el suelo, humanos, cupo y vetas
# (tema de net.gd; llega a la capa por _red)
# ============================================================
extends RefCounted


var _red   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_red = capa


# Tras viajar YO: la escena vieja murio (y con ella mis avatares/drops). Se espera a que la
# nueva este montada y se reconstruye lo que toca ver aqui.
func _reconstruir_vista() -> void:
	await _red.get_tree().process_frame
	await _red.get_tree().process_frame
	for id in _red._avatares.keys():
		var a = _red._avatares[id]
		if is_instance_valid(a):
			a.queue_free()
	_red._avatares.clear()
	for id in _red._avatares_comp.keys():
		_red.jugadores._quitar_companeros(id)   # sus acompañantes murieron con la escena vieja tambien
	for id in _red._peers:
		if _red._peers[id]["lugar"] == _red._mi_lugar:
			_red.avatares_red._crear_avatar_nodo(id)
	for id in _red.suelo._drops.keys():
		var n = _red.suelo._drops[id]
		if is_instance_valid(n):
			n.queue_free()
	_red.suelo._drops.clear()
	if _red.es_host:
		for id in _red.suelo._suelo:
			if _red.suelo._suelo[id]["lugar"] == _red._mi_lugar:
				_red.suelo._spawn_drop(id, _red.suelo._suelo[id]["d"], _red.suelo._suelo[id]["pos"], _red._mi_lugar)
	else:
		_red._pedir_suelo.rpc_id(1, _red._mi_lugar)
	# ENEMIGOS (hito 5.1/5.2): los cuerpos remotos murieron con la escena vieja. Si SIMULO este
	# piso no hay nada que pedir (los mios son reales y el piso ya los crea al poblarse/restaurar);
	# si solo lo espejo, se la pido a la sala, que los lleva todos (etapa 2).
	for id in _red.enemigos._enem_nodos.keys():
		var en = _red.enemigos._enem_nodos[id]   # sin tipar: puede ser una instancia ya liberada (ver purga del tick)
		if is_instance_valid(en):
			en.retirar()
	_red.enemigos._enem_nodos.clear()
	if _red._mi_lugar.begins_with("piso:") and not _red.es_host:
		_red.enemigos._pedir_enemigos.rpc_id(1, _red._mi_lugar)


# Solo HOST: recuenta los humanos, lo difunde a los clientes y reajusta su propio equipo. LA SALA no se
# cuenta a si misma (no es ningun humano) ni tiene equipo que ajustar.
func _sync_humanos() -> void:
	_red._num_humanos = 0 if _red.soy_sala else 1
	_red._num_humanos += _red._peers.size()
	_red._set_num_humanos.rpc(_red._num_humanos)
	_red.pausas_red._revisar_pausa_solo()   # con uno solo se juega como en solitario; con dos, ya no
	if not _red.soy_sala:
		_aplicar_cupo()
	_red.hogar._difundir_hogar()   # alguien entra o se va: la formacion se reconcilia y viaja ya


# Ajusta MI equipo al cupo. Cada maquina se ajusta sola (todas conocen n y su rol).
#  - RECORTE: se quedan las primeras posiciones de la formacion, con la garantia del que va EN
#    CABEZA: si el cupo lo dejaria fuera, SE DESLIZA al ultimo hueco permitido desplazando al que
#    iba ahi. Los apartados van al hogar (banquillo) EN ORDEN.
#  - RESTAURACION: al bajar la gente (o cerrar sesion), los apartados vuelven en su orden.
# Se recompone el array party entero (sacar_del_equipo no desliza posiciones), reapuntando
# lider_idx a la misma persona.
#
# LA GARANTIA ES DEL LIDER, NO DEL ORIGINAL. Antes se protegia al personaje con el que empezaste la
# partida, pero eso es justo lo que el jugador pidio quitar: si en una sesion de cuatro humanos solo
# le cabe uno, ESE UNO LO ELIGE EL. Y el que ha elegido es a quien lleva en cabeza.
func _aplicar_cupo() -> void:
	var cupo: int = _red.cupo_party()
	var antes: int = Game.party.size()

	# Restaurar primero (si hay hueco y gente esperando).
	while Game.party.size() < cupo and not _red._apartados.is_empty():
		var pj: PersonajeData = _red._apartados.pop_front()
		if not Game.grupo.meter_en_equipo(pj):
			break   # seguridad (no deberia pasar: estan en plantilla y hay hueco)

	# Recortar si sobra gente.
	if Game.party.size() > cupo:
		var lider_pj: PersonajeData = Game.grupo.lider()
		var mantener: Array = []
		for pj in Game.party:
			if mantener.size() < cupo:
				mantener.append(pj)
		if Game.party.has(lider_pj) and not mantener.has(lider_pj):
			mantener[cupo - 1] = lider_pj   # el que llevas en cabeza se desliza al ultimo hueco
		for pj in Game.party:
			if not mantener.has(pj):
				_red._apartados.append(pj)
		Game.party.assign(mantener)
		# El lider siempre esta en `mantener` por la garantia de arriba, asi que el find no falla; el
		# maxi es la red por si el equipo llegara vacio a esta rama.
		Game.lider_idx = maxi(0, Game.party.find(lider_pj))

	if Game.party.size() == antes:
		return   # nada cambio: ni refresco ni toast

	# El sequito/barras se refrescan solos (player._comprobar_grupo), pero el TRASPASO DE
	# AGUANTE del cambio de lider no: hay que llamarlo, como hace el menu del Hogar.
	var p: Node = _red.get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("refrescar_lider"):
		p.refrescar_lider()
	var hud: Node = _red.get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		if Game.party.size() < antes:
			hud.mostrar_toast("La partida en grupo está llena: tus acompañantes te esperan en el hogar.")
		else:
			hud.mostrar_toast("Tus acompañantes han vuelto al equipo.")


# Solo host: suelta todos los locks de un peer que se va (salida o desconexion a mitad de
# minijuego).
func _liberar_vetas_de(quien: int) -> void:
	for c in _red.recoleccion._vetas_ocupadas.keys():
		if _red.recoleccion._vetas_ocupadas[c] == quien:
			_red.recoleccion._vetas_ocupadas.erase(c)


func _identidad_de_peer(peer: int) -> String:
	return String(_red._identidades.get(peer, ""))
