# ============================================================
#  altar_onda_sala.gd -- LA ONDA DEL ALTAR, EN LA SALA (18/12). La decide SIEMPRE la sala (tambien jugando solo: tu ranura
#  va por su sala, Mundos.entrar_ranura).
#  El jefe: "unos 4 bloques de radio, que tarde 1 segundo en lanzarla para que te de tiempo a acercarte con todo el grupo".
#  - Mira cada poco quien esta en el pueblo a RADIO casillas del altar (su posicion la lleva la sala: Net._peers[peer]["pos"],
#    la misma que usa alcance_sala en el pueblo).
#  - Si sigue dentro ESPERA segundos, cura a todo su grupo (altar_cura.gd, con su ficha puesta: Net.ficha.en_la_ficha) y
#    manda la onda a todos los del pueblo para que la vean (Net.ficha._onda_altar -> scripts/town/altar_onda.gd).
#  - No vuelve a saltar hasta que sale (con un poco de margen, para que ir y venir por el borde no la repita).
#  Lo crea y lo tiquea Net.ficha (net_ficha._process). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Cura = preload("res://scripts/core/game/altar_cura.gd")

const RADIO := 4.0        # casillas del pueblo (PuebloPlano.CELDA)
const MARGEN_SALIR := 1.0 # casillas de mas para darle por salido
const ESPERA := 1.0       # segundos dentro antes de soltarla
const MIRAR_CADA := 0.1

var _t: float = 0.0
var _dentro: Dictionary = {}   # peer -> segundos dentro; -1 = ya curado, hasta que salga


static func centro() -> Vector2:
	return PuebloPlano.centro_px(PuebloPlano.ALTAR)


func tick(delta: float) -> void:
	_t += delta
	if _t < MIRAR_CADA:
		return
	var paso: float = _t
	_t = 0.0
	var c: Vector2 = centro()
	var r: float = RADIO * PuebloPlano.CELDA
	var r_salir: float = (RADIO + MARGEN_SALIR) * PuebloPlano.CELDA
	for peer in _dentro.keys():
		if not Net._peers.has(peer):
			_dentro.erase(peer)
	for peer in Net._peers:
		if int(peer) == 1:
			continue
		var p: Dictionary = Net._peers[peer]
		var pos = p.get("pos", Vector2.INF)
		var d: float = INF
		if String(p.get("lugar", "")) == "pueblo" and pos is Vector2 and pos != Vector2.INF:
			d = (pos as Vector2).distance_to(c)
		var s: float = float(_dentro.get(peer, 0.0))
		if s < 0.0:
			if d > r_salir:
				_dentro.erase(peer)
			continue
		if d > r:
			_dentro.erase(peer)
			continue
		s += paso
		if s < ESPERA:
			_dentro[peer] = s
			continue
		_dentro[peer] = -1.0
		_lanzar(int(peer))


func _lanzar(peer: int) -> void:
	var identidad: String = String(Net._identidades.get(peer, ""))
	var jd: JugadorData = Net.cartera._ficha(identidad) if identidad != "" else null
	if jd == null:
		return
	var visto: Dictionary = _Cura.curar(jd.equipo, true)
	var herida: bool = bool(visto["herida"])
	var aviso: String = _Cura.texto(jd.equipo.size(), int(visto["quitados"]), herida)
	Net.ficha.en_la_ficha(identidad, func() -> void:
		_Cura.curar(Game.party), aviso)
	print("[altar] onda para %d (herida: %s)" % [peer, str(herida)])
	# Que la vean todos los que estan en el pueblo (el curado, ademas, se limpia sus esperas: net_ficha._onda_altar).
	for pid in Net._peers:
		if int(pid) != 1 and String((Net._peers[pid] as Dictionary).get("lugar", "")) == "pueblo":
			Net.ficha._onda_altar.rpc_id(int(pid), peer, herida)


# (18/12) ACTUALIZAR ESTADO: que los demas del pueblo vean encenderse las runas del altar.
func runas(identidad: String) -> void:
	var quien: int = _peer_de(identidad)
	if quien < 0:
		return
	for pid in Net._peers:
		if int(pid) != 1 and int(pid) != quien and String((Net._peers[pid] as Dictionary).get("lugar", "")) == "pueblo":
			Net.ficha._runas_altar.rpc_id(int(pid))


func _peer_de(identidad: String) -> int:
	for peer in Net._identidades:
		if String(Net._identidades[peer]) == identidad:
			return int(peer)
	return -1


# (18/12) LA SUBIDA DE NIVEL: la sala acaba de subir a 'identidad' (net_ficha.ejecutar); que la vean los demas del pueblo.
func subida(identidad: String, nivel: int) -> void:
	var quien: int = -1
	for peer in Net._identidades:
		if String(Net._identidades[peer]) == identidad:
			quien = int(peer)
	if quien < 0:
		return
	for pid in Net._peers:
		if int(pid) != 1 and int(pid) != quien and String((Net._peers[pid] as Dictionary).get("lugar", "")) == "pueblo":
			Net.ficha._subida.rpc_id(int(pid), quien, nivel)
