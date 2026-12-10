# ============================================================
#  net_respawn_dev.gd  --  EL "RESPAWN" DEL PANEL DE DEBUG, EN LA SALA (10/12, playtest, el jefe: "si le doy a respawn me
#  teletransporta de nuevo a la ubicacion, de que me sirve el menu si no lo puedo usar"). Hijo "DevPiso" de Net.
#
#  Antes recargaba la escena EN TU JUEGO: te devolvia a la llegada del piso y, como el piso lo lleva la sala, alli no volvia
#  a nacer nada. Ahora se le PIDE a la sala (solo con el panel de desarrollo encendido), como "Traer al jefe", y en TU piso:
#    - quita los bichos y cadaveres que no esten en una pelea (ni los de una ruina, ni el jefe) y lo vuelve a poblar como al
#      montarlo (zonas_piso._poblar_el_piso);
#    - hace rebrotar los nodos que estaban picados (net_recoleccion: el mismo camino que su reloj, para todos).
#  Tu no te mueves.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Vale := preload("res://scripts/net/vale_sala.gd")


func pedir() -> void:
	if not Net.activo:
		print("[dev] respawn: sin sala")
		return
	if Net.es_host:
		_respawn(Net._mi_lugar)
	else:
		_pedir_respawn_piso.rpc_id(1, Net._mi_lugar)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_respawn_piso(lugar: String) -> void:
	if Net.es_host and _Vale.desarrollo():
		_respawn(lugar)


func _respawn(lugar: String) -> void:
	if not lugar.begins_with("piso:"):
		print("[dev] respawn: no estas en la mazmorra")
		return
	var p: int = int(lugar.substr(5))
	var pv: PisoVivo = Net.servidor.piso(p) if Net.servidor != null else null
	var suelo: Node = pv.primero(&"dungeon_floor") if pv != null else null
	if suelo == null:
		print("[dev] respawn: la sala no lleva el piso %d" % p)
		return
	var fuera: int = 0
	for grupo in ["enemy", "corpse"]:
		for e in PisoVivo.nodos_de(suelo, grupo):
			if not is_instance_valid(e) or e.has_meta("ruina") or bool(e.get("es_boss")) \
					or Net.peleas.pelea_de_enemigo(e) != 0:
				continue
			e.remove_from_group(grupo)
			e.queue_free()
			fuera += 1
	suelo.zonas_piso.call_deferred("_poblar_el_piso", -1)   # diferido: los de antes ya se han ido
	var n: int = _rebrotar(p)
	print("[dev] respawn del piso %d: fuera %d bichos, se vuelve a poblar y rebrotan %d nodos" % [p, fuera, n])


# Los sitios picados de ese piso, como si ya les tocara (net_recoleccion._barrer_respawns: nonce de la sala, a todos).
func _rebrotar(p: int) -> int:
	var rec: Node = Net.recoleccion
	var n: int = 0
	for s in (rec._agotados_sesion as Dictionary).keys():
		if int(s.x) != p:
			continue
		rec._agotados_sesion[s] = -INF
		n += 1
	if n > 0:
		rec._barrer_respawns()
	return n
