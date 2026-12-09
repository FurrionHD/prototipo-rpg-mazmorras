# ============================================================
#  net_ruinas_botin.gd  (hijo de Net.ruinas: /root/Net/Ruinas/Botin; sin class_name, net_ruinas lo crea)
#  ABRIR EL BOTIN DE LAS RUINAS (fase 6d, 09/12; el jefe: "en plan gacha bien god, lo abres tu desde la bolsa").
#  En el pueblo, desde la bolsa (ui/inventario: "Abrir el botín"), tu juego lo PIDE; LA SALA te quita un saco de ese tier,
#  tira la pieza (net/red/ruinas_cofres_sala.pieza: plantilla y rareza del intacto), te la mete en la ficha y te contesta
#  con ella; tu juego solo pone la animacion (ui/ruinas_gacha.gd), que ya sabe lo que ha salido.
#  Dentro de la mazmorra no se abre: el saco se lleva a cuestas (pesa y se pierde al caer).
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Sala := preload("res://scripts/net/red/ruinas_cofres_sala.gd")
const _Gacha := preload("res://scripts/ui/ruinas_gacha.gd")

var _rng := RandomNumberGenerator.new()
var esperando: bool = false   # (su juego) pedido y sin contestar: no se piden dos
var ultimo: Array = []        # (pruebas) lo ultimo que me ha salido: [plantilla, tier, rareza]


func _ready() -> void:
	_rng.randomize()


# (su juego) ¿Se puede abrir aqui? Solo fuera de la mazmorra.
func se_puede() -> bool:
	if Net.activo and multiplayer.multiplayer_peer != null:
		return not Net._mi_lugar.begins_with("piso:")
	return get_tree().get_first_node_in_group("dungeon_floor") == null


func abrir(piso: int) -> void:
	if esperando or not se_puede():
		return
	if not Net.activo or multiplayer.multiplayer_peer == null:   # (sin sala) lo mismo, aqui
		var r: Dictionary = Net.cartera.cobrar_de(1, "abrir_botin_ruinas", [piso])
		if bool(r.get("ok", false)):
			var p: Array = _Sala.pieza(_rng, piso)
			Game.objetos.crear_item(load(p[0]), int(p[2]), int(p[1]), {})
			_abierto(p[0], int(p[2]), int(p[1]))
		return
	esperando = true
	_pedir_abrir_botin.rpc_id(1, piso)


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_abrir_botin(piso: int) -> void:
	if not Net.es_host:
		return
	var peer: int = multiplayer.get_remote_sender_id()
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	var jd: JugadorData = Net.cartera._jd_de(peer)
	if lugar == "" or lugar.begins_with("piso:") or jd == null:
		print("[ruinas] %d quiere abrir un botin en '%s': no" % [peer, lugar])
		_no.rpc_id(peer)
		return
	var r: Dictionary = Net.cartera.cobrar_de(peer, "abrir_botin_ruinas", [piso])
	if not bool(r.get("ok", false)):
		_no.rpc_id(peer)
		return
	var p: Array = _Sala.pieza(_rng, int(r.get("res", piso)))   # [plantilla, rareza, tier]
	var t: int = int(p[2])
	Net.ficha.en_la_ficha(jd.id, func() -> void:
		Game.objetos.crear_item(load(p[0]), t, int(p[1]), {}))
	print("[ruinas] %d abre un botin del piso %d: T%d %s (%s)" % [peer, int(r.get("res", piso)), t, p[0], Upgrades.rareza_nombre(int(p[1]))])
	_abierto.rpc_id(peer, p[0], t, int(p[1]))


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _no() -> void:
	esperando = false


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _abierto(ruta: String, tier: int, rareza: int) -> void:
	esperando = false
	ultimo = [ruta, tier, rareza]
	var item: Resource = Game.objetos.crear_item(load(ruta), tier, rareza, {}, false)   # (solo para enseñarla)
	_Gacha.lanzar(get_tree(), item, rareza, _Sala.bases())

