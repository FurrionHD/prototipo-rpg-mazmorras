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
#  (10/12) Y LOS OTROS DOS QUE SOLO HACIAN ALGO EN TU JUEGO, tambien a la sala:
#    - "+10 min": adelanta 10 min el reloj de los nodos picados de tu piso (los que ya toquen rebrotan, para todos). Antes
#      sumaba a Game.tiempo_mazmorra de tu juego, que no lleva los nodos.
#    - "Brote": la sala revienta la pared mas a mano de TU SOMBRA (depurar_piso.provocar_brote). Antes no hacia nada.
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


# ------------------------------------------------------------
#  +10 MIN (el reloj de los nodos de tu piso)
# ------------------------------------------------------------
const SALTO := 600.0


func pedir_reloj() -> void:
	if not Net.activo:
		print("[dev] +10 min: sin sala")
		return
	if Net.es_host:
		_saltar_reloj(Net._mi_lugar)
	else:
		_pedir_reloj_piso.rpc_id(1, Net._mi_lugar)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_reloj_piso(lugar: String) -> void:
	if Net.es_host and _Vale.desarrollo():
		_saltar_reloj(lugar)


func _saltar_reloj(lugar: String) -> void:
	if not lugar.begins_with("piso:"):
		print("[dev] +10 min: no estas en la mazmorra")
		return
	var p: int = int(lugar.substr(5))
	var rec: Node = Net.recoleccion
	var n: int = 0
	for s in (rec._agotados_sesion as Dictionary).keys():
		if int(s.x) == p:
			rec._agotados_sesion[s] = float(rec._agotados_sesion[s]) - SALTO
			n += 1
	if n > 0:
		rec._barrer_respawns()
	print("[dev] +10 min en el piso %d: %d nodos picados mas cerca de rebrotar" % [p, n])


# ------------------------------------------------------------
#  BROTE (junto a tu sombra)
# ------------------------------------------------------------
func pedir_brote() -> void:
	if not Net.activo:
		print("[dev] brote: sin sala")
		return
	if Net.es_host:
		_brote(Net._mi_lugar, multiplayer.get_unique_id())
	else:
		_pedir_brote_piso.rpc_id(1, Net._mi_lugar)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_brote_piso(lugar: String) -> void:
	if Net.es_host and _Vale.desarrollo():
		_brote(lugar, multiplayer.get_remote_sender_id())


func _brote(lugar: String, peer: int) -> void:
	if not lugar.begins_with("piso:"):
		print("[dev] brote: no estas en la mazmorra")
		return
	var p: int = int(lugar.substr(5))
	var pv: PisoVivo = Net.servidor.piso(p) if Net.servidor != null else null
	var suelo: Node = pv.primero(&"dungeon_floor") if pv != null else null
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	if suelo == null or suelo.get("depurar_piso") == null or sm.is_empty() or not is_instance_valid(sm["cuerpo"]):
		print("[dev] brote: la sala no lleva el piso %d o no tiene tu sombra" % p)
		return
	var ok: bool = suelo.depurar_piso.provocar_brote((sm["cuerpo"] as Node2D).global_position)
	print("[dev] brote en el piso %d junto a %d: %s" % [p, peer, "sale" if ok else "no hay pared que reviente cerca"])
