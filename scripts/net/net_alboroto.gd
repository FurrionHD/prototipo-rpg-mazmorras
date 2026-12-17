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
var _dicho: Dictionary = {}    # peer -> lo ultimo que se le dijo


func _process(delta: float) -> void:
	if not Net.soy_sala:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = CADA
	for pv in PisoVivo.vivos():
		if not is_instance_valid(pv) or not pv.soy_dueno or not pv.lugar.begins_with("piso:"):
			continue
		var k: float = snappedf(pv.alboroto / Game.reloj_pisos.ALBOROTO_MAX, 0.01)
		var queda: int = Game.reloj_pisos.respiro_de(pv)
		for pid in Net.peers_en(pv.lugar):
			var esto: Array = [pv.lugar, k, queda]
			if _dicho.get(pid) != esto:
				_dicho[pid] = esto
				_va.rpc_id(pid, pv.lugar, k, queda)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _va(lugar: String, k: float, queda: int) -> void:
	lleno = k if lugar == Net._mi_lugar else -1.0
	respiro = queda


# Ha cambiado de sitio: que se le vuelva a decir.
func soltar(peer: int) -> void:
	_dicho.erase(peer)
