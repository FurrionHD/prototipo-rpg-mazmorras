# ============================================================
#  net_ruinas_dev.gd  --  EL PANEL DE DEBUG ABRE UNA RUINA YA (09/12, el jefe: "o abro y rezo de que se abra alguna
#  zona secreta? meteme en el panel de debug para poder provocarlo"). Hijo "Dev" de Net.ruinas.
#
#  Como "Traer al jefe": el boton lo PIDE y lo hace LA SALA (solo con el panel de desarrollo encendido), que abre la
#  ruina de tu piso MAS CERCANA a tu sombra por el camino de siempre (temblor del tapon, bichos, cofres). Si ya hay una
#  abierta en el piso, no hace nada.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Vale := preload("res://scripts/net/vale_sala.gd")

var ultimo: String = ""   # lo que contesto la sala la ultima vez (el panel lo enseña)


func pedir() -> void:
	if not Net.activo:
		ultimo = "sin sala"
		return
	if Net.es_host:
		_abrir_para(multiplayer.get_unique_id())
	else:
		_pedir_ruina_ya.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_ruina_ya() -> void:
	if Net.es_host and _Vale.desarrollo():
		_abrir_para(multiplayer.get_remote_sender_id())


func _abrir_para(peer: int) -> void:
	var r: Node = get_parent()
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", Net._mi_lugar if peer == multiplayer.get_unique_id() else ""))
	if not lugar.begins_with("piso:"):
		print("[dev] abrir ruina: no estas en la mazmorra")
		return
	var p: int = int(lugar.substr(5))
	var pv: Node = r._suelo_de(p)
	if pv == null or pv.gen == null or (pv.gen.ruinas as Array).is_empty():
		print("[dev] abrir ruina: el piso %d no tiene ruinas" % p)
		return
	var s: Dictionary = r.estado(p)
	if not s.is_empty() and int(s["fase"]) != r.NADA:
		print("[dev] abrir ruina: ya hay una abierta en el piso %d" % p)
		return
	r.abrir(p, _cercana(peer, pv))
	if OS.get_environment("RUINAS_PRUEBA") == "1":
		r.prob = 1.0   # (prueba_ruinas_dos) las siguientes, el dado seguro
	print("[dev] abrir ruina: abierta en el piso %d" % p)


# La ruina con el tapon mas cerca de tu sombra (sin sombra: la primera).
func _cercana(peer: int, pv: Node) -> int:
	var sm: Dictionary = Net.mover._sombras.get(peer, {})
	if sm.is_empty() or not is_instance_valid(sm.get("cuerpo")):
		return 0
	var yo: Vector2 = (sm["cuerpo"] as Node2D).global_position / float(DungeonGenerator.CELDA)
	var mejor: int = 0
	var dist: float = INF
	for i in (pv.gen.ruinas as Array).size():
		for c in pv.gen.ruinas[i]["tapon"]:
			var d: float = yo.distance_to(Vector2(c))
			if d < dist:
				dist = d
				mejor = i
	return mejor
