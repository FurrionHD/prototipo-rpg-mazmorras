# ============================================================
#  runas_encender.gd -- LAS RUNAS DEL ALTAR ENCENDIENDOSE, VISTAS DESDE FUERA (18/12).
#  Cuando otro jugador actualiza su estado en el altar, los demas del pueblo ven encenderse el circulo de runas
#  (runas_altar.gd) una a una, morado, y apagarse. El jefe: "y desde fuera ven como se encienden las runas y ya con eso es
#  suficiente". Lo manda la sala (net_ficha._runas_altar); el que actualiza lo ve en su menu (ui/altar/hueco_altar.gd).
#  Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const _Runas = preload("res://scripts/town/runas_altar.gd")

const RUNA_T := [0.35, 0.75, 1.15, 1.55, 1.95]   # (18/12, el jefe: "van muy rapido; un poco mas lentas, como al subir")
const ANILLO := 2.15
const APAGA := 4.1
const FIN := 4.4
# (18/12, el jefe: "y el otro jugador ve las runas encenderse y las motas, verdad?") Las MOTAS tambien: nacen moradas
# dentro del circulo y suben doradas, como en el hueco del menu del que actualiza (ui/altar/hueco_altar.gd).
const MOTAS := [2.3, 3.95]           # mientras suben las barras del otro
const P := 2.0
const C_MORADA := Color(0.80, 0.55, 1.0)
const C_ORO := [Color(1.0, 0.97, 0.80), Color(1.0, 0.84, 0.42), Color(0.92, 0.62, 0.24)]
const ALTO := 66.0

var _t: float = 0.0
var _runas: Node2D
var _semillas: Array = []


static func ver(arbol: SceneTree) -> void:
	var r: Node2D = _Runas.de(arbol)
	if r == null:
		return
	var n: Node = load("res://scripts/town/runas_encender.gd").new()
	n._runas = r
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES   # las motas, por delante de quien este en el circulo
	r.add_child(n)
	var rng := RandomNumberGenerator.new()
	for i in 40:
		var a: float = rng.randf() * TAU
		var k: float = sqrt(rng.randf())
		n._semillas.append([cos(a) * k, sin(a) * k, rng.randf_range(MOTAS[0], MOTAS[1]), rng.randf_range(0.6, 1.1)])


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
	queue_redraw()
	if _t >= FIN:
		for i in _Runas.N:
			_runas.luz[i] = 0.0
		_runas.anillo = 0.0
		_runas.latido = 0.0
		_runas.refrescar()
		queue_free()


func _draw() -> void:
	for m in _semillas:
		var d: float = _t - float(m[2])
		var dura: float = 0.9 / float(m[3])
		if d < 0.0 or d > dura:
			continue
		var u: float = d / dura
		if u > 0.7 and int(_t * 20.0) % 2 == 0:
			continue
		var pos := Vector2(float(m[0]) * _Runas.R.x, float(m[1]) * _Runas.R.y - u * ALTO)
		var col: Color = C_MORADA if u < 0.25 else C_ORO[mini(2, int((u - 0.25) / 0.75 * 3.0))]
		draw_rect(Rect2((pos / P).floor() * P, Vector2(P, P)), col)
