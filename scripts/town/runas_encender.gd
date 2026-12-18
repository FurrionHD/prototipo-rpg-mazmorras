# ============================================================
#  runas_encender.gd -- LAS RUNAS DEL ALTAR ENCENDIENDOSE, VISTAS DESDE FUERA (18/12).
#  Cuando otro jugador actualiza su estado en el altar, los demas del pueblo ven encenderse el circulo de runas
#  (runas_altar.gd) una a una, morado, y apagarse. El jefe: "y desde fuera ven como se encienden las runas y ya con eso es
#  suficiente". Lo manda la sala (net_ficha._runas_altar); el que actualiza lo ve en su menu (ui/altar/hueco_altar.gd).
#  Sin class_name: se usa por preload.
# ============================================================
extends Node

const _Runas = preload("res://scripts/town/runas_altar.gd")

const RUNA_T := [0.35, 0.75, 1.15, 1.55, 1.95]   # (18/12, el jefe: "van muy rapido; un poco mas lentas, como al subir")
const ANILLO := 2.15
const APAGA := 4.1
const FIN := 4.4

var _t: float = 0.0
var _runas: Node2D


static func ver(arbol: SceneTree) -> void:
	var r: Node2D = _Runas.de(arbol)
	if r == null:
		return
	var n: Node = load("res://scripts/town/runas_encender.gd").new()
	n._runas = r
	r.add_child(n)


static func _esc(x: float, n: float) -> float:
	return ceilf(clampf(x, 0.0, 1.0) * n) / n


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	var apaga: float = 1.0 - _esc((_t - APAGA) / (FIN - APAGA), 4.0) if _t > APAGA else 1.0
	for i in _Runas.N:
		_runas.luz[i] = _esc((_t - float(RUNA_T[i])) / 0.25, 3.0) * apaga
	_runas.anillo = _esc((_t - ANILLO) / 0.25, 3.0) * apaga
	var lat: float = 0.0
	for rt in RUNA_T:
		var d: float = _t - float(rt)
		if d >= 0.0 and d < 0.35:
			lat = maxf(lat, 1.0 - d / 0.35)
	_runas.latido = _esc(lat, 3.0)
	_runas.refrescar()
	if _t >= FIN:
		for i in _Runas.N:
			_runas.luz[i] = 0.0
		_runas.anillo = 0.0
		_runas.latido = 0.0
		_runas.refrescar()
		queue_free()
