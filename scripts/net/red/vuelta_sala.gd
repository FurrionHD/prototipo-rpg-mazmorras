# ============================================================
# VOLVER AL PUEBLO DESDE UN PISO, LO JUZGA LA SALA (pasada del 07/12; memoria posicion-competitiva-plan).
# Su juego dice "estoy en el pueblo" (net._rel_lugar) y antes se lo creia siempre: desde el piso 12, de vuelta a casa sin
# piedra ni escalera (y huyendo de lo que fuera). Ahora vale si:
#   - esta JUNTO A UNA SALIDA al pueblo de su piso (grupo salida_pueblo: la puerta del piso 1, la salida tras un jefe);
#   - ha gastado una PIEDRA de retorno que llega a su piso, o le han OFRECIDO subir con la de otro (la sala lo ve);
#   - ha CAIDO (net_pisos._pedir_muerte), o viene del panel (pruebas).
# Si no, a los ESPERA_S (lo de los otros canales, la piedra o la caida, puede llegar un poco despues) cuenta COMO UNA
# CAIDA: pierde el botin, igual que si hubiera muerto. Asi su juego y la sala siguen de acuerdo (esta en el pueblo) y
# hacer trampa no sale a cuenta. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const VALE_MS := 300000   # lo que dura el permiso de una piedra o una oferta (la oferta espera a que estes libre)
const EXTRA := 32.0       # sobre el alcance de interaccion (alcance_sala)
const ESPERA_S := 3.0
const _Alcance := preload("res://scripts/net/red/alcance_sala.gd")

static var _vale_hasta: Dictionary = {}   # peer -> ms hasta el que puede volver (piedra u oferta)
static var _piedras: Dictionary = {}      # peer -> [piso_max, ms]: la piedra que gasto (para repartir su oferta UNA vez)


static func _ahora() -> int:
	return Time.get_ticks_msec()


# La sala le ha gastado una piedra de retorno (cartera_ops._op_gastar_consumible).
static func piedra(peer: int, piso_max: int) -> void:
	if not Net.soy_sala or peer <= 1:
		return
	_vale_hasta[peer] = _ahora() + VALE_MS
	_piedras[peer] = [piso_max, _ahora() + VALE_MS]


# ¿Puede ofrecer subir a los demas con una piedra de ese alcance? (net_jugadores._rel_retorno) Una oferta por piedra.
static func ofrecer(peer: int, piso_max: int) -> bool:
	if not Net.soy_sala or peer == 1:
		return true
	var p: Array = _piedras.get(peer, [])
	_piedras.erase(peer)
	var ok: bool = p.size() == 2 and piso_max <= int(p[0]) and int(p[1]) >= _ahora()
	if not ok:
		print("[vuelta] %d ofrece una piedra (hasta el %d) que no ha gastado" % [peer, piso_max])
	return ok


# A ese le han ofrecido subir con la piedra de otro (net_jugadores._repartir_retorno).
static func ofrecida(peer: int) -> void:
	if Net.soy_sala and peer > 1:
		_vale_hasta[peer] = _ahora() + VALE_MS


static func olvidar(peer: int) -> void:
	_vale_hasta.erase(peer)
	_piedras.erase(peer)


# Dice que vuelve al pueblo (net._rel_lugar, ANTES de cambiarle el lugar). 'panel': lo pide el panel o una prueba.
static func al_pueblo(peer: int, panel: bool) -> void:
	if not Net.soy_sala or peer == 1 or panel:
		return
	var piso: int = Net.pisos._piso_de(peer)
	if piso < 1 or piso == Game.reloj_pisos.PISO_ARENA or _con_permiso(peer) or _junto_a_salida(peer):
		_vale_hasta.erase(peer)
		return
	Net.get_tree().create_timer(ESPERA_S, true).timeout.connect(_juzgar.bind(peer, piso))


static func _con_permiso(peer: int) -> bool:
	return int(_vale_hasta.get(peer, 0)) >= _ahora() or Net._muertos.has(peer)


static func _juzgar(peer: int, piso: int) -> void:
	if not Net._peers.has(peer) or _con_permiso(peer):
		_vale_hasta.erase(peer)
		return
	print("[vuelta] RECHAZADO %d vuelve al pueblo desde el piso %d sin salida, piedra ni caida: cuenta como caida" % [peer, piso])
	Net.cartera.cobrar_de(peer, "perder_botin", [Net.ruinas.fraccion_de(peer)])   # (09/12) desde las ruinas, todo
	Net.ficha.ha_caido(peer)
	Net.pisos._registrar_muerte(peer)


static func _junto_a_salida(peer: int) -> bool:
	var lugar: String = String((Net._peers.get(peer, {}) as Dictionary).get("lugar", ""))
	var donde: Vector2 = Net.mover.pos_de(peer, lugar)
	var pv: PisoVivo = PisoVivo.del_lugar(lugar)
	if donde == Vector2.INF or pv == null:
		return false
	for n in pv.nodos(&"salida_pueblo"):
		if is_instance_valid(n) and donde.distance_to((n as Node2D).global_position) <= _Alcance.ALCANCE + EXTRA + _Alcance.HOLGURA:
			return true
	return false
