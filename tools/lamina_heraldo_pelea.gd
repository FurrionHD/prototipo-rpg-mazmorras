# LAMINA (13/12): LO QUE SE VE AL LANZAR HERALDO DEL VACIO y lo de sus nodos (Se lo traga, Nadie se queda atras), con los mismos
# efectos que llama el juego (llamada.gd) y muñecos de verdad; la corona y la capa las pone el codigo de la imbuicion, como en el mapa.
#   python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 60 res://tools/lamina_heraldo_pelea.tscn
extends "res://tools/lamina_heraldo.gd"

const _TLlamada := preload("res://scripts/fx/vacio/llamada.gd")
const VUELO := 0.6


func _caja(pies: Vector2) -> Rect2:
	return Rect2(pies - Vector2(11, 42), Vector2(22, 43))


func _video() -> void:
	seed(7)
	var cam: Camera2D = get_viewport().get_camera_2d()
	cam.zoom = Vector2(5.5, 5.5)
	_texto.text = "Heraldo del Vacío: al lanzarlo"
	var donde := [Vector2(0, 12), Vector2(-62, 30), Vector2(64, 4), Vector2(20, 52)]
	var miras := [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
	var armas := ["baston", "espada_larga", "mandoble", "daga"]
	var ds: Array = []
	for i in 4:
		ds.append(_heraldo(donde[i], miras[i], armas[i], false))
	await _s(0.8)
	_TLlamada.abrir(self, donde[0], 5, 0.3, 1.0)
	for i in 4:
		_TLlamada.llegar(self, donde[0], donde[i], _caja(donde[i]), 31 + i * 8, VUELO + (0.1 if i > 0 else 0.0), 1.0)
	await _s(VUELO + 0.45)
	for d in ds:
		(d["m"] as MunecoJugador).poner_imbue(ImbueVisual.codigo(Elementos.Elemento.VACIO, -1, true, 10))
	await _s(2.6)
	_limpia()
	_texto.text = "Se lo traga   ·   Nadie se queda atrás"
	var pies := Vector2(26, 20)
	var sl: Node2D = _slime(pies)
	_cosas.append(sl)
	var yo: Dictionary = _heraldo(Vector2(-26, 20), Vector2.RIGHT, "espada_larga", false)
	(yo["m"] as MunecoJugador).poner_imbue(ImbueVisual.codigo(Elementos.Elemento.VACIO, -1, true, 10))
	await _s(0.8)
	_TLlamada.tragar(self, pies, Rect2(pies - Vector2(11, 18), Vector2(22, 19)), 9, 1.0)
	await _s(0.35)
	sl.visible = false
	await _s(0.35)
	_TLlamada.devolver(self, pies, Vector2(-26, 20), _caja(Vector2(-26, 20)), 12, 1.0)
	await _s(1.6)
	get_tree().quit(0)
