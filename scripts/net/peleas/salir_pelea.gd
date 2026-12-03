# ============================================================
# SALIR Y CERRAR: el anfitrion perdido, sacar de la pelea, retirar combatientes, salir del espejo, cerrar, morir y el desgaste
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted


var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


# SE ME HA CAIDO QUIEN LLEVA la pelea que espejo (la sala): no dejar la pantalla colgada esperando turnos que no
# van a llegar: se cierra y vuelves al mapa. Lo que vivieron tus personajes en esa pelea se pierde.
func _anfitrion_perdido() -> void:
	if _np._pelea_sigo == 0:
		return
	print("[espejo] se ha caido quien lleva mi pelea: cierro el espejo")
	_np._pelea_sigo = 0
	_np._pelea_anfitrion = 0
	_np._mis_en_pelea.clear()
	_np._mis_huecos.clear()
	_np._desgaste_pendiente = false   # se fue con el: no hay lote que esperar
	var p: Node = _np.llegada._pantalla_combate()
	if p != null and p.has_method("cerrar_espejo"):
		p.cerrar_espejo()
	Net._toast("Tu compañero se ha desconectado: la pelea se ha deshecho.")


# Sus combatientes fuera de MI pantalla (los de un peer al que estoy sacando de la pelea). Va por el
# mismo camino que usa la huida de un jugador, asi que la pelea se reordena igual: si el turno lo tenia
# uno de los suyos pasa a otro, y si no queda nadie de pie la pelea se cierra.
func _retirar_sus_combatientes(peer: int, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	var p: Node = _np.llegada._pantalla_combate(pe)
	if p == null or not (p.get("salidas") != null) or not (p.get("salidas") != null):
		return
	if not p.salidas.tiene_en_pie_a(peer):
		return   # ya estaban fuera (la huida individual los retira ella misma antes de llamar aqui)
	var quien: String = String((Net._peers.get(peer, {}) as Dictionary).get("nombre", "Tu compañero"))
	p.salidas.sacar_a(peer, "%s deja la pelea y se lleva a sus personajes." % quien)


# El personaje MIO con ese uid, entre los que mande a la pelea. Se busca en _mis_en_pelea y no en la
# plantilla entera a proposito: solo puede volver desgaste de quien mande.
func _mio_por_uid(uid: String) -> PersonajeData:
	if uid.is_empty():
		return null
	for pj in _np._mis_en_pelea:
		if pj != null and String((pj as PersonajeData).uid) == uid:
			return pj
	return null
