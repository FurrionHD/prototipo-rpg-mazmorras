# ============================================================
#  muros_polvo.gd -- EL POLVO Y LAS PIEDRAS DE LOS MUROS (14/12/2026, el jefe: "añadele algo de efectitos de polvo y cosas")
# ============================================================
#  Al BROTAR un muro (lo fuerza a salir el Señor del laberinto): en la base de cada pieza revienta una nube de polvo que se
#  abre a ras de suelo y sube un poco, y saltan piedrecitas que caen y se posan. Al ROMPERSE: mas polvo y cascotes que caen
#  hacia fuera. En PIXEL GRUESO (CapaPixel), como los demas efectos dibujados a mano.
#  Lo lanza muros_vista.gd, que sale de la lista de muros que llega por red: se ve igual en el jugador que en la sala.
extends Node2D

const POLVO := Color(0.66, 0.62, 0.56)
const PIEDRA := Color(0.36, 0.34, 0.33)
const PIEDRA_LUZ := Color(0.58, 0.55, 0.52)
const K := 0.7071            # el suelo se ve inclinado: lo que se abre a ras de suelo se aplasta en alto
const T_VIDA := 1.5         # como el muro (1 s al subir y al romperse), y va con el x2
const GRAVEDAD := 260.0
const Z := 3                 # sobre el suelo roto (2)

var _t: float = 0.0
var _vel: float = 1.0       # el ritmo de la pelea (x2) al lanzarlo
var _nubes: Array = []       # {p, dir, r, sube, t0}
var _piedras: Array = []     # {p, v, alto, va, tam, col, t0}


# puntos = la base (el suelo) de cada pieza; fuerza 1 = un tramo de muro, menos para losas y pinchos; rompe = se cae.
static func lanzar(arena: Node, puntos: Array, fuerza: float, rompe: bool, vel: float = 1.0) -> void:
	if arena == null or puntos.is_empty() or fuerza <= 0.0:
		return
	var n: Node2D = new()
	n.z_index = Z
	n._vel = maxf(vel, 0.1)
	n._sembrar(puntos, fuerza, rompe)
	arena.add_child(n)
	CapaPixel.meter(n, true)


func _sembrar(puntos: Array, fuerza: float, rompe: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(puntos[0]) ^ (7 if rompe else 3)
	var n_nubes: int = maxi(2, roundi((4.0 if rompe else 3.0) * fuerza))
	var n_piedras: int = maxi(2, roundi((7.0 if rompe else 5.0) * fuerza))
	for p in puntos:
		for i in n_nubes:
			var a: float = TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(n_nubes)
			_nubes.append({"p": p, "dir": Vector2(cos(a), sin(a) * K), "r": rng.randf_range(8.0, 13.0) * fuerza,
				"lejos": rng.randf_range(18.0, 30.0) * fuerza, "sube": rng.randf_range(10.0, 24.0) * fuerza,
				"t0": rng.randf_range(0.0, 0.08)})
		for i in n_piedras:
			var a2: float = rng.randf_range(0.0, TAU)
			var v: float = rng.randf_range(25.0, 55.0) * fuerza
			_piedras.append({"p": p + Vector2(rng.randf_range(-6.0, 6.0), 0.0),
				"v": Vector2(cos(a2), sin(a2) * K) * v,
				# al romperse, los cascotes salen de arriba del muro; al brotar, del suelo y saltan alto
				"alto": rng.randf_range(14.0, 30.0) if rompe else 0.0,
				"va": rng.randf_range(20.0, 50.0) if rompe else rng.randf_range(70.0, 115.0) * sqrt(fuerza),
				"tam": rng.randf_range(2.5, 4.5) * (1.4 if rompe else 1.0),
				"col": PIEDRA if rng.randf() < 0.55 else PIEDRA_LUZ, "t0": rng.randf_range(0.0, 0.06)})


func _process(delta: float) -> void:
	_t += delta * _vel
	if _t > T_VIDA:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	# LAS PIEDRAS: su sombra en el suelo y la piedra en el aire; botan una vez y se quedan.
	for s in _piedras:
		var t: float = _t - float(s["t0"])
		if t < 0.0:
			continue
		var h: float = float(s["alto"]) + float(s["va"]) * t - 0.5 * GRAVEDAD * t * t
		var suelo: Vector2 = s["p"] + (s["v"] as Vector2) * minf(t, 0.55)
		if h < 0.0:
			h = 0.0
		var a: float = 1.0 - smoothstep(T_VIDA * 0.65, T_VIDA, _t)
		var tam: float = float(s["tam"])
		draw_rect(Rect2(suelo + Vector2(-tam * 0.6, -tam * 0.2), Vector2(tam * 1.2, tam * 0.5)), Color(0, 0, 0, 0.25 * a))
		draw_rect(Rect2(suelo + Vector2(-tam * 0.5, -h - tam), Vector2(tam, tam)), Color(s["col"], a))
	# EL POLVO: nubes que se abren a ras de suelo, suben un poco, crecen y se van.
	for nb in _nubes:
		var t2: float = _t - float(nb["t0"])
		if t2 < 0.0:
			continue
		var k: float = clampf(t2 / (T_VIDA - 0.1), 0.0, 1.0)
		var sale: float = 1.0 - pow(1.0 - k, 3.0)
		var c: Vector2 = nb["p"] + (nb["dir"] as Vector2) * float(nb["lejos"]) * sale + Vector2(0.0, -float(nb["sube"]) * sale)
		var r: float = float(nb["r"]) * (0.6 + 0.9 * sale)
		_nube(c, r, Color(POLVO, 0.7 * (1.0 - pow(k, 1.6))))


# Una nube: bola aplastada (mas ancha que alta), sin raya de borde.
func _nube(c: Vector2, r: float, col: Color) -> void:
	if r <= 0.3 or col.a <= 0.01:
		return
	draw_set_transform(c, 0.0, Vector2(1.0, 0.75))
	draw_circle(Vector2.ZERO, r, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
