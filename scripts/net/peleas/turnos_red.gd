# ============================================================
# LOS TURNOS POR RED: tu turno, frase, disparo, carga, quien lo manda, accion elegida y el fin del espejo
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted


var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


# Lo mismo, EN SILENCIO, para lo que llega a chorro (barra de accion a 20 Hz, impactos, instantaneas): una
# pelea de la que ya sali (y en la que aun me tenian apuntado) no puede pintarse ni sonar dentro de la
# que espejo ahora.
func _de_mi_anfitrion(pelea: int = 0) -> bool:
	return _np._pelea_anfitrion == 0 or _es_de_la_que_sigo(pelea, _np.multiplayer.get_remote_sender_id())


# ¿Este mensaje es de la pelea que espejo? Por su ID (etapa 3: las de la sala llegan todas del mismo peer); sin id
# (0), por quien lo manda, como antes.
func _es_de_la_que_sigo(pelea: int, quien: int) -> bool:
	return pelea == _np._pelea_sigo if pelea != 0 else quien == _np._pelea_anfitrion


# ¿Es de la pelea de la que me sali y cuyo cierre espero (ver salir_del_espejo)?
func _es_del_cierre_esperado(pelea: int, quien: int) -> bool:
	if pelea != 0 and _np._cierre_esperado_pelea != 0:
		return pelea == _np._cierre_esperado_pelea
	return quien == _np._cierre_esperado_de


# ¿Esto me lo manda de verdad quien lleva mi pelea? Las RPC de turno son "any_peer" (tienen que
# serlo: la pelea la ejecuta un jugador cualquiera, no el host de la red), asi que sin esta
# comprobacion cualquier peer podia ponerme los botones de un turno que no me toca.
func _lo_manda_el_anfitrion(pelea: int = 0) -> bool:
	var quien: int = _np.multiplayer.get_remote_sender_id()
	if _np._pelea_anfitrion != 0 and not _es_de_la_que_sigo(pelea, quien):
		print("[multi] turno ignorado: lo manda el peer %d y mi pelea la lleva el %d" % [
			quien, _np._pelea_anfitrion])
		return false
	return true
