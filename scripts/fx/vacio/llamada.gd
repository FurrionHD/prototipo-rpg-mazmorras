# ============================================================
#  llamada.gd -- LANZAR HERALDO DEL VACIO (13/12), y lo que hacen sus nodos cuando no es un golpe:
#   abrir()    en el que lo lanza: el suelo se rompe bajo sus pies (el suelo MAGIA_PRISMA de su ficha: SueloRoto.lanzar).
#   llegar()   a cada uno que lo recibe: una grieta corre por el suelo desde el que lanza, se abre bajo el y de ella suben
#              esquirlas en corro hasta la cabeza, donde se cierra la corona (dibujos.gd, IMBUIR_CUERPO de Vacío).
#   tragar()   Se lo traga: el suelo se abre bajo el y las esquirlas CAEN dentro.
#   devolver() Nadie se queda atras: esquirlas que vuelan del que ha caido al que se cura.
#  Sin class_name: por preload.
# ============================================================
extends Node2D

const Raja = preload("res://scripts/fx/vacio/raja.gd")
const Boquete = preload("res://scripts/fx/vacio/boquete.gd")
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const N := 14
enum Modo { SUBE, CAE, VUELA }

var _modo: int = Modo.SUBE
var _espera: float = 0.0
var _ritmo: float = 1.0
var _dura: float = 0.75
var _alto: float = 40.0
var _ancho: float = 18.0
var _de: Vector2 = Vector2.ZERO    # de donde vuelan (en local)
var _t: float = 0.0
var _e: Array = []


static func abrir(padre: Node, centro: Vector2, semilla: int, espera: float, ritmo: float) -> Node2D:
	var b: Node2D = Boquete.reventar(padre, centro, 34.0, semilla, espera, ritmo)
	if b != null:
		b.queda = 0.8
	return b


static func llegar(padre: Node, desde: Vector2, pies: Vector2, caja: Rect2, semilla: int, vuelo: float, ritmo: float) -> void:
	var d: float = desde.distance_to(pies)
	if d > 12.0:
		var n: int = maxi(int(d / 10.0), 5)
		var lado: Vector2 = (pies - desde).normalized().orthogonal()
		var g := RandomNumberGenerator.new()
		g.seed = semilla
		var pts := PackedVector2Array()
		var cu := PackedFloat32Array()
		for i in n + 1:
			var u: float = float(i) / float(n)
			pts.append(desde.lerp(pies, u) + lado * (g.randf_range(-5.0, 5.0) if i > 0 and i < n else 0.0))
			cu.append(vuelo * u)
		Raja.crear(padre, pts, cu, 4.5, 0.8, semilla, SueloRoto.Z_SUELO, ritmo, 0.5)
		Boquete.reventar(padre, pies, 24.0, semilla + 3, vuelo, ritmo)
	_nueva(padre, Modo.SUBE, pies, caja, semilla, vuelo, ritmo, 0.75)


static func tragar(padre: Node, pies: Vector2, caja: Rect2, semilla: int, ritmo: float) -> void:
	var b: Node2D = Boquete.reventar(padre, pies, clampf(maxf(caja.size.x, 26.0) * 1.1, 28.0, 70.0), semilla, 0.0, ritmo)
	if b != null:
		b.queda = 0.7
	_nueva(padre, Modo.CAE, pies, caja, semilla, 0.06, ritmo, 0.6)


static func devolver(padre: Node, desde: Vector2, pies: Vector2, caja: Rect2, semilla: int, ritmo: float) -> void:
	var e: Node2D = _nueva(padre, Modo.VUELA, pies, caja, semilla, 0.0, ritmo, 0.9)
	e._de = desde - pies


static func _nueva(padre: Node, modo: int, pies: Vector2, caja: Rect2, semilla: int, espera: float, ritmo: float, dura: float) -> Node2D:
	var e = load("res://scripts/fx/vacio/llamada.gd").new()
	e._modo = modo
	e._espera = espera
	e._ritmo = maxf(ritmo, 0.05)
	e._dura = dura
	e._alto = maxf(pies.y - caja.position.y, 24.0)
	e._ancho = clampf(caja.size.x * 0.75, 12.0, 40.0)
	e.position = pies
	e.z_as_relative = false
	e.z_index = Game.Z_ENCIMA_PERSONAJES + 14
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	var g := RandomNumberGenerator.new()
	g.seed = semilla
	for i in N:
		e._e.append({"a": TAU * float(i) / float(N) + g.randf_range(-0.2, 0.2), "t": g.randf_range(0.0, 0.3), "l": g.randf_range(2.6, 4.6),
			"g": g.randf_range(0.0, TAU), "w": g.randf_range(-7.0, 7.0), "k": g.randf(), "v": g.randf_range(-12.0, 12.0)})
	padre.add_child(e)
	CapaPixel.meter(e)
	return e


func _process(delta: float) -> void:
	_t += delta * _ritmo
	if _t > _espera + _dura + 0.35:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = (_t - _espera) / _dura
	if t < 0.0:
		return
	for x in _e:
		var u: float = clampf((t - float(x["t"])) / 0.7, 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var p: Vector2
		var a: float = float(x["a"]) + u * 3.2
		match _modo:
			Modo.SUBE:     # en corro, cerrandose hasta la corona
				var s: float = u * u * (3.0 - 2.0 * u)
				p = Vector2(cos(a) * _ancho * (1.15 - 0.7 * s), sin(a) * _ancho * 0.35 * (1.0 - 0.5 * s) - (_alto + 5.0) * s)
			Modo.CAE:      # del cuerpo al agujero, cada vez mas deprisa
				p = Vector2(cos(a) * _ancho * (1.0 - u), sin(a) * _ancho * 0.35 - _alto * (1.0 - u * u) * (0.35 + 0.65 * float(x["k"])))
			_:             # de uno a otro, por el aire
				p = _de.lerp(Vector2(0.0, -_alto * 0.5), u * u * (3.0 - 2.0 * u)) + Vector2(float(x["v"]) * sin(PI * u), -26.0 * sin(PI * u) + float(x["v"]) * 0.5 * (1.0 - u))
		var l: float = float(x["l"]) * minf(1.0, minf(u, 1.0 - u) * 6.0)
		if l > 0.8:
			Rota.esquirla(self, p, float(x["g"]) + float(x["w"]) * u, l, float(x["k"]))
