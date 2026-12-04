# ============================================================
#  fichas_escaparate.gd  (sin class_name: montaje_espejo.gd lo usa por preload)
#  LAS FICHAS DE ESCAPARATE DE LA PELEA, GUARDADAS. Abrir una pelea en el espejo rehacia, para CADA aliado y en CADA pelea,
#  su ficha de pintar (Game.escaparate.pj_de_dict: un PersonajeData nuevo, su aspecto y cada pieza de equipo cargada y
#  duplicada): 2-3 ms por aliado, ~9,5 ms de los ~39 del tiron de abrir pelea con cuatro (medido 04/12 en ventana).
#  Son los mismos aliados con el mismo equipo pelea tras pelea: si lo que manda la sala es IDENTICO, la ficha es la misma.
#
#  SOLO PARA EL MANIQUI DE LA PELEA, a proposito: la ficha de escaparate es solo para pintar y aqui nadie la toca despues
#  de crearla. Otros que llaman a pj_de_dict (remote_player, net_hogar) SI le cambian color, aspecto o foto: por eso la
#  guarda no va dentro de pj_de_dict.
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

const TOPE := 24   # fichas guardadas a la vez (un grupo son 4 por persona): si se pasa, se vacia y se empieza otra vez

static var _guardadas: Dictionary = {}   # hash del dict que manda la sala -> PersonajeData


# PRECALENTAR al montar el piso (en_pelea.precalentar_pelea, tapado por la pantalla de carga): la primera pelea pagaba
# las fichas de MI grupo (~8 ms) y los iconos de los botones de accion (~3 ms). Se hace la MISMA cuenta que la sala
# (pj_a_dict, ver montaje_espejo._fila_de_roster), asi que la clave sale igual. Solo vale para MIS personajes: los de
# otro jugador los conoce la sala, no esta maquina. Si la sala tuviera mi equipo algo distinto (desgaste sin subir),
# la clave no casa y la ficha se hace en la pelea como antes: mas lento, nunca mal.
const ICONOS_ACCION := ["espadas", "arma", "magia", "defendiendo", "resguardo", "seguir"]   # los de combat_montaje.ICONO_ACCION


static func precalentar(pjs: Array) -> void:
	for pj in pjs:
		if pj is PersonajeData:
			de(Game.escaparate.pj_a_dict(pj))
	for n in ICONOS_ACCION:
		HudEstilo.icono(n)


static func de(pjd: Dictionary) -> PersonajeData:
	var clave: int = pjd.hash()
	var pj = _guardadas.get(clave)
	if pj is PersonajeData:
		return pj
	if _guardadas.size() >= TOPE:
		_guardadas.clear()
	pj = Game.escaparate.pj_de_dict(pjd)
	_guardadas[clave] = pj
	return pj
