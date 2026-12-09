# LA FRACTURA DEL TAPON (09/12, el jefe: "que se agriete como una fractura"). Desde el centro del tapon salen las grietas
# por el eje por donde se va a partir (las dos mitades se abren hacia los lados) y de ellas, ramas en angulo que se
# meten en la roca, y de esas, ramitas. Crecen desde el centro con 'progreso' (0..1): cada trozo aparece cuando la grieta
# llega a el. En pixel: puntos a 2 px, sin suavizar; la raya oscura con un filo de luz debajo (la grieta tiene hondo).
# Sin class_name: por preload (tools/lamina_tapon.gd). Cuando entre en el juego, a scripts/fx/.
extends Node2D

var progreso: float = 0.0:
	set(v):
		progreso = v
		queue_redraw()

var _trozos: Array = []   # [a, b, cuando (0..1), ancho]
const OSCURO := Color(0.03, 0.02, 0.05)
const FILO := Color(0.55, 0.52, 0.62, 0.8)


# centro: donde nace; eje: por donde se parte (unitario); largo: hasta donde llega por el eje, a cada lado (px).
func montar(centro: Vector2, eje: Vector2, largo: float, semilla: int) -> void:
	position = centro
	var rnd := RandomNumberGenerator.new()
	rnd.seed = semilla
	_trozos.clear()
	for lado in [1.0, -1.0]:
		_rama(Vector2.ZERO, eje * lado, largo, 0.0, 0, rnd)
	queue_redraw()


func _rama(desde: Vector2, dir: Vector2, largo: float, t0: float, nivel: int, rnd: RandomNumberGenerator) -> void:
	var p := desde
	var paso: float = 6.0
	var n: int = maxi(1, int(largo / paso))
	var ancho: float = 2.0 if nivel == 0 else 1.0
	for i in n:
		var d: Vector2 = dir.rotated(rnd.randf_range(-0.45, 0.45))
		var q: Vector2 = ((p + d * paso) / 2.0).round() * 2.0
		var t: float = t0 + (1.0 - t0) * float(i + 1) / float(n) * (0.75 if nivel == 0 else 0.5)
		_trozos.append([p, q, t, ancho])
		p = q
		# ramas: de la grieta principal, a menudo; de las ramas, a veces; nunca mas de dos niveles
		if nivel < 2 and rnd.randf() < (0.32 if nivel == 0 else 0.18):
			var giro: float = rnd.randf_range(0.5, 1.1) * (1.0 if rnd.randf() < 0.5 else -1.0)
			_rama(p, dir.rotated(giro), largo * rnd.randf_range(0.25, 0.5), t, nivel + 1, rnd)


func _draw() -> void:
	for tr in _trozos:
		var t: float = tr[2]
		if progreso < t - 0.08:
			continue
		var u: float = clampf((progreso - (t - 0.08)) / 0.08, 0.0, 1.0)   # el trozo se alarga al llegarle la grieta
		var a: Vector2 = tr[0]
		var b: Vector2 = a.lerp(tr[1], u)
		var w: float = tr[3]
		draw_line(a + Vector2(0, w), b + Vector2(0, w), FILO, 1.0, false)
		draw_line(a, b, OSCURO, w, false)
