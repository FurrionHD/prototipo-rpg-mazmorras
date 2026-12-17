# ============================================================
#  net_alboroto.gd  (hijo de Net: Net.alboroto; sin class_name)  --  ENSEÑAR EL MEDIDOR DE ALBOROTO (17/12, provisional).
#  El medidor lo lleva la sala, uno por piso (PisoVivo.alboroto). Se lo cuenta a los que estan en ese piso, para la barra
#  de scripts/ui/barra_alboroto.gd: ver cada cuanto sale una emboscada y si sube cuando no debe.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const CADA := 0.5

var lleno: float = -1.0        # 0..1; -1 = aqui no hay medidor
var respiro: int = 0           # segundos que quedan sin que pueda subir

var _t: float = 0.0
# EL ALBOROTO VA CONTIGO (17/12, el jefe: "no se debe reiniciar por piso, solo al volver al pueblo"). Cada piso sigue
# llevando su medidor; al pasar de uno a otro se lleva lo que habia (y el respiro), y si alli hay gente manda el mayor. El
# piso que se queda vacio se pone a cero: lo suyo se ha ido con el ultimo.
var _lleva: Dictionary = {}    # peer -> [alboroto, respiro hasta] del ultimo piso en que ha estado
var _donde: Dictionary = {}    # peer -> ese piso
var _dicho: Dictionary = {}    # peer -> lo ultimo que se le dijo


func _process(delta: float) -> void:
	if not Net.soy_sala:
		if lleno >= 0.0 and not Net._mi_lugar.begins_with("piso:"):
			lleno = -1.0   # en el pueblo se olvida: al volver a bajar no se ve el de antes
			respiro = 0
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = CADA
	for pv in PisoVivo.vivos():
		if not is_instance_valid(pv) or not pv.soy_dueno or not pv.lugar.begins_with("piso:"):
			continue
		_llevar(pv)
		var k: float = snappedf(pv.alboroto / Game.reloj_pisos.ALBOROTO_MAX, 0.01)
		var queda: int = Game.reloj_pisos.respiro_de(pv)
		for pid in _los_de(pv.lugar):   # (al que aun lo esta cargando, nada: veria un cero que no es)
			var esto: Array = [pv.lugar, k, queda]
			if _dicho.get(pid) != esto:
				_dicho[pid] = esto
				_va.rpc_id(pid, pv.lugar, k, queda)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _va(lugar: String, k: float, queda: int) -> void:
	lleno = k if lugar == Net._mi_lugar else -1.0
	respiro = queda


func _llevar(pv: PisoVivo) -> void:
	var gente: Array = Net.peers_en(pv.lugar)
	if gente.is_empty():
		pv.alboroto = 0.0
		pv.alboroto_enfriando = 0.0
		return
	var aqui: Array = _los_de(pv.lugar)
	for pid in aqui:
		if _donde.get(pid, "") != pv.lugar:
			_donde[pid] = pv.lugar
			if _lleva.has(pid):
				pv.alboroto = maxf(pv.alboroto, float(_lleva[pid][0]))
				pv.alboroto_enfriando = maxf(pv.alboroto_enfriando, float(_lleva[pid][1]))
	for pid in aqui:
		_lleva[pid] = [pv.alboroto, pv.alboroto_enfriando]


# Los que ya estan alli (peers_en cuenta tambien a los que van de camino).
func _los_de(lugar: String) -> Array:
	return Net.peers_en(lugar).filter(func(p): return String(Net._peers[p].get("lugar", "")) == lugar)


# Ha cambiado de sitio: que se le vuelva a decir. Y si ya no esta en la mazmorra, empieza de cero.
func soltar(peer: int) -> void:
	_dicho.erase(peer)
	if not String(Net._peers.get(peer, {}).get("lugar", "")).begins_with("piso:"):
		_lleva.erase(peer)
		_donde.erase(peer)
