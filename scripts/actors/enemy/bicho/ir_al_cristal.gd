# ============================================================
# IR A POR EL CRISTAL: seguir el camino de ruta_hueco.gd y saber rendirse. Si no hay por donde, o se queda parado varias
# veces, ese cristal se deja en paz VETO_S segundos (antes lo volvia a ver al momento y empujaba el arbol sin parar).
# (tema de comer_cristales.gd, que lo tiene en 'camino'; sin class_name, por preload)
# ============================================================
extends RefCounted

const Ruta = preload("res://scripts/actors/enemy/bicho/ruta_hueco.gd")

const LLEGA := 1.5          # a esto de un punto, al siguiente (justo: doblar antes es rozar la esquina)
const PARADO_T := 0.3       # sin avanzar este rato, se vuelve a mirar el camino
const PARADO_PARTE := 0.25  # "no avanzar" = menos de esta parte de lo que deberia
const INTENTOS := 3
const VETO_S := 15.0

static var _frame: int = -1   # un camino por fotograma entre todos: varios a la vez dan un tiron

var e: Node2D
var _puntos: Array = []
var _de: Node2D = null
var _falta: bool = false      # hay que calcularlo
var _intentos: int = 0
var _t: float = 0.0
var _andado: float = 0.0
var _antes: Vector2 = Vector2.ZERO
var _vetados: Dictionary = {}   # id del cristal -> hasta cuando (ms)


func _init(dueno: Node2D) -> void:
	e = dueno


func vetado(p: Node) -> bool:
	return Time.get_ticks_msec() < int(_vetados.get(p.get_instance_id(), 0))


# Va a por uno nuevo (o al mismo despues de otra cosa): el camino de antes no vale.
func olvidar() -> void:
	_de = null


# Hacia donde andar este fotograma (ZERO = esperar un instante), o null si no hay manera de llegar.
func direccion(objetivo: Node2D, alcance: float, delta: float):
	if _de != objetivo:
		_de = objetivo
		_falta = true
		_intentos = 0
		_t = 0.0
		_andado = 0.0
		_antes = e.global_position
	if _falta:
		var f: int = Engine.get_physics_frames()
		if f == _frame:
			return Vector2.ZERO
		_frame = f
		_falta = false
		_puntos = Ruta.buscar(e, objetivo.global_position, alcance)
		_t = 0.0
		_andado = 0.0
		_antes = e.global_position
		if _puntos.is_empty():
			return _rendirse()
	_andado += e.global_position.distance_to(_antes)
	_antes = e.global_position
	_t += delta
	if _t >= PARADO_T:
		var poco: bool = _andado < e._chase_speed() * _t * PARADO_PARTE
		_t = 0.0
		_andado = 0.0
		if poco:
			_intentos += 1
			if _intentos >= INTENTOS:
				return _rendirse()
			_falta = true
	var llega: float = maxf(LLEGA, e._chase_speed() * delta)   # el rapido, de un paso: si no, se lo saltaria
	while _puntos.size() > 1 and e.global_position.distance_to(_puntos[0]) <= llega:
		_puntos.pop_front()
	var meta: Vector2 = _puntos[0] if not _puntos.is_empty() else objetivo.global_position
	if e.global_position.distance_to(meta) <= 1.0:
		meta = objetivo.global_position
	return e.global_position.direction_to(meta)


func _rendirse():
	var ahora: int = Time.get_ticks_msec()
	for id in _vetados.keys():
		if int(_vetados[id]) < ahora:
			_vetados.erase(id)
	_vetados[_de.get_instance_id()] = ahora + int(VETO_S * 1000.0)
	_de = null
	return null
