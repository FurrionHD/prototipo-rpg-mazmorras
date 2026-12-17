# ============================================================
# ANDAR CUANDO NO TE PERSIGUE (17/12, playtest: "raro es el enemigo que no se queda andando contra un objeto o pared").
# Merodeando y volviendo a casa iban en linea recta a un sitio al azar de su sala, mirase lo que mirase en medio, y el
# desatasco solo saltaba si se quedaban parados del todo: rozando la pared en diagonal "avanzaban" y seguian.
# Ahora NO ECHAN A ANDAR hacia donde no se llega:
#   - de paseo, solo a sitios a los que se va en recto con su cuerpo entero (si no, a otro; y si no hay, donde le quepa);
#   - de mudanza o a casa, por el camino de ruta_hueco.gd, rodeando.
# Y si algo le para por el camino (otro bicho que le empuja), lo nota porque no se ACERCA, no porque este quieto.
# (tema de enemy.gd, que lo tiene en 'camino'; sin class_name, por preload)
# ============================================================
extends RefCounted

const Ruta = preload("res://scripts/actors/enemy/bicho/ruta_hueco.gd")

enum {ESPERA, ANDA, LLEGO, NO_HAY}

const LLEGA := 4.0
const CERCA := 12.0         # rodeando basta con quedar a esto (los puntos van cada 16 px)
const PARADO_T := 0.4
const PARADO_PARTE := 0.3   # acercarse menos de esta parte de lo que deberia = le para algo
const INTENTOS := 2
const SITIOS := 10          # cuantos sitios de su sala prueba antes de conformarse con donde le quepa
const PASEO_MIN := 28.0

static var _frame: int = -1   # un camino por fotograma entre todos

var e: Node2D
var dir: Vector2 = Vector2.ZERO   # hacia donde, si andar() dice ANDA
var _meta: Vector2 = Vector2.INF
var _puntos: Array = []
var _falta: bool = false
var _intentos: int = 0
var _t: float = 0.0
var _a: float = 0.0               # a cuanto estaba del punto al empezar a contar


func _init(dueno: Node2D) -> void:
	e = dueno


func olvidar() -> void:
	_meta = Vector2.INF


# Un paso hacia 'meta'. 'rodear' = buscando camino; si no, solo en recto. 'vel' = a lo que va.
func andar(meta: Vector2, delta: float, vel: float, rodear: bool, tope: int = Ruta.TOPE) -> int:
	if meta != _meta:
		_meta = meta
		_falta = true
		_intentos = 0
	if _falta:
		var f: int = Engine.get_physics_frames()
		if f == _frame:
			return ESPERA
		_frame = f
		_falta = false
		_puntos = Ruta.buscar(e, meta, CERCA, tope) if rodear else ([meta] if Ruta.recto(e, meta) else [])
		_contar()
	while not _puntos.is_empty() and e.global_position.distance_to(_puntos[0]) <= maxf(1.5 if _puntos.size() > 1 else LLEGA, vel * delta):
		_puntos.pop_front()
		_contar()
		if _puntos.is_empty():
			return LLEGO
	if _puntos.is_empty():
		return LLEGO if e.global_position.distance_to(meta) <= (CERCA if rodear else LLEGA) else NO_HAY
	_t += delta
	if _t >= PARADO_T:
		var poco: bool = _a - e.global_position.distance_to(_puntos[0]) < vel * _t * PARADO_PARTE
		_contar()
		if poco:
			_intentos += 1
			if _intentos >= INTENTOS:
				return NO_HAY
			_falta = true
			return ESPERA
	dir = e.global_position.direction_to(_puntos[0])
	return ANDA


func _contar() -> void:
	_t = 0.0
	_a = e.global_position.distance_to(_puntos[0]) if not _puntos.is_empty() else 0.0


# Un sitio para pasear al que SI se llega en recto: de los suyos ('sitios') o, si no ve ninguno, hacia donde le quepa.
# Vector2.INF = encajonado: que espere.
func sitio_a_la_vista(sitios: Array, radio: float) -> Vector2:
	for _i in mini(SITIOS, sitios.size()):
		var p: Vector2 = sitios[randi() % sitios.size()]
		if e.global_position.distance_to(p) >= PASEO_MIN and Ruta.recto(e, p):
			return p
	var mejor: Vector2 = Vector2.INF
	var largo_mejor: float = PASEO_MIN
	for _i in 8:
		var d: Vector2 = Vector2.RIGHT.rotated(randf() * TAU)
		var largo: float = Ruta.hasta_donde(e, d, maxf(radio, PASEO_MIN * 2.0)) * randf_range(0.6, 0.95)
		if largo > largo_mejor:
			largo_mejor = largo
			mejor = e.global_position + d * largo
	return mejor


# ¿Esta metido dentro de la roca? (de ahi no se sale andando)
func dentro_de_la_roca() -> bool:
	return not Ruta.cabe_aqui(e)
