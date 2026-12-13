# ============================================================
#  eclipse_queda.gd -- LAS GRIETAS QUE NO SE CIERRAN (13/12, rama de los Engendros de Fauces del Vacío). Las del cielo y la del
#  suelo se quedan abiertas lo que dure la zona. La monta charcos_vista en cada pantalla con la zona que llega por la red
#  (estilo 29) y la quita con secar(). No dibuja nada: espera a que el lanzamiento le deje SUS grietas (eclipse_grietas.gd) y
#  las cierra cuando toca. Si no ha visto el lanzamiento (me acabo de conectar), abre unas iguales.
# ============================================================
extends Node

const _TGrietas = preload("res://scripts/fx/magia_mayor/eclipse_grietas.gd")
const ESPERA_TOPE := 9.0

var queda: float = 1.0      # (lo escribe charcos_vista; aqui no se encogen: se cierran de una vez)
var _c: Vector2
var _r: float
var _arena: Node
var _brechas: Array = []
var _t: float = 0.0
var _seca: bool = false


static func crear(arena: Node, f) -> Node:
	if arena == null or f == null:
		return null
	var n = load("res://scripts/fx/magia_mayor/eclipse_queda.gd").new()
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n._arena = arena
	n._c = f.centro
	n._r = f.radio
	arena.add_child(n)
	return n


func secar() -> void:
	_seca = true


func _process(delta: float) -> void:
	_t += delta
	if _brechas.is_empty():
		_brechas = _TGrietas.recoger(_c)
		if _brechas.is_empty() and _t > ESPERA_TOPE:
			if _seca:
				queue_free()
				return
			_brechas = load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").crear_brechas(_arena, true, _c, _r, _TGrietas.semilla_de(_c))
			for b in _brechas:
				b.entera()
				b.abrir()
	if _seca and not _brechas.is_empty():
		for b in _brechas:
			if is_instance_valid(b):
				b.cerrar()
		queue_free()
