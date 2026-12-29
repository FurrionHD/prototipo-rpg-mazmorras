# ============================================================
#  tajo_rastro.gd -- LO QUE DEJA EL ELEMENTO A LO LARGO DE TODO EL CAMINO DE LA HOJA (26/12, el jefe: "no se nota el elemento
#  dejado detras, es como todos lo mismo con un recolor; el de sombra si")
#  Como la sombra: el camino entero suelta lo suyo y se queda un momento en el aire.
#    RAYO: un rayo AMARILLO que recorre todo el camino, chisporroteando (cambia cada fotograma) con ramas.
#    FUEGO: una cortina de llamas a lo largo del camino que arde y se apaga de la cola a la cabeza.
#    AGUA: una cinta de agua con espuma que se rompe en gotas.
#    LUZ: una linea dorada que brilla y se deshace en destellos.
#    VENENO: un hilo de baba verde que gotea.
#  Lo llama tajo_elemento.gd (adornos). Sin class_name: por preload.
# ============================================================
extends RefCounted

const PASO := 0.01
const RAYO := [Color(1.0, 1.0, 0.85), Color(1.0, 0.95, 0.4), Color(0.95, 0.7, 0.15)]
const FUEGO := [Color(1.0, 0.96, 0.62), Color(1.0, 0.7, 0.22), Color(0.95, 0.32, 0.1), Color(0.55, 0.1, 0.05)]
const AGUA := [Color(0.92, 0.98, 1.0), Color(0.5, 0.8, 1.0), Color(0.22, 0.5, 0.95)]
const LUZ := [Color(1.0, 1.0, 0.92), Color(1.0, 0.88, 0.45), Color(1.0, 0.7, 0.25)]
const VENENO := [Color(0.85, 1.0, 0.55), Color(0.5, 0.92, 0.28), Color(0.25, 0.6, 0.12)]


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


static func _pant(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y - v.z)


# los puntos del camino que aun estan vivos (edad < vida): [punto en pantalla, edad, indice, delante?]
static func _vivos(th: Node2D, c: Dictionary, t: float, vida: float, k: float) -> Array:
	var t0: float = c["t"][0]
	var t1: float = c["t"][-1]
	var out: Array = []
	var n: int = int((minf(t, t1) - t0) / PASO)
	for j in n + 1:
		var tau: float = t0 + float(j) * PASO
		var e: float = t - tau
		if e < 0.0 or e > vida:
			continue
		var v: Vector3 = th._en(c, tau, k)
		out.append([_pant(v), e, j, v.y < 0.0])
	return out


static func pintar(capa: Node2D, th: Node2D, c: Dictionary, t: float, elem: int, atras: bool) -> void:
	match elem:
		3: _rayo(capa, th, c, t, atras)
		1: _fuego(capa, th, c, t, atras)
		2: _agua(capa, th, c, t, atras)
		4: _luz(capa, th, c, t, atras)
		100: _veneno(capa, th, c, t, atras)


static func _rayo(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var vida: float = 0.28
	var p: Array = _vivos(th, c, t, vida, 0.05)
	if p.size() < 2:
		return
	var tic: int = int(t * 40.0)   # chisporrotea: cambia cada fotograma
	var pts := PackedVector2Array()
	var alf: Array = []
	for i in p.size():
		if bool(p[i][3]) != atras:
			continue
		var q: Vector2 = p[i][0] + Vector2(_azar(i, tic) - 0.5, _azar(i, tic + 7) - 0.5) * 6.0
		pts.append(q)
		alf.append(1.0 - float(p[i][1]) / vida)
	for i in pts.size() - 1:
		var a: float = alf[i]
		capa.draw_line(pts[i], pts[i + 1], Color(RAYO[2], 0.5 * a), 4.0)
		capa.draw_line(pts[i], pts[i + 1], Color(RAYO[1], a), 2.0)
		capa.draw_line(pts[i], pts[i + 1], Color(RAYO[0], a), 1.0)
		if i % 4 == 2 and _azar(i, tic + 3) < 0.6:   # ramas que saltan
			var d: Vector2 = (pts[i + 1] - pts[i]).orthogonal().normalized() * (1.0 if _azar(i, tic + 5) < 0.5 else -1.0)
			var r1: Vector2 = pts[i] + d.rotated(0.4) * (4.0 + 5.0 * _azar(i, tic + 9))
			var r2: Vector2 = r1 + d.rotated(-0.5) * (3.0 + 4.0 * _azar(i, tic + 11))
			capa.draw_line(pts[i], r1, Color(RAYO[1], a), 1.0)
			capa.draw_line(r1, r2, Color(RAYO[0], a * 0.8), 1.0)


static func _fuego(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var vida: float = 0.34
	for it in _vivos(th, c, t, vida, 0.1):
		if bool(it[3]) != atras:
			continue
		var e: float = it[1]
		var j: int = it[2]
		var k: float = e / vida
		var q: Vector2 = it[0]
		var h: float = (5.0 + 6.0 * _azar(j, 1)) * sin(PI * minf(k * 1.6, 1.0)) * (0.85 + 0.15 * sin(t * 50.0 + j))
		var w: float = 2.4 * (1.0 - k * 0.6)
		var cima: Vector2 = q + Vector2(sin(t * 20.0 + j) * 1.5, -h)
		Poligono.relleno(capa, PackedVector2Array([q + Vector2(-w, 1), cima, q + Vector2(w, 1)]), Color(FUEGO[2].lerp(FUEGO[3], k), 0.9 * (1.0 - k * 0.5)))
		Poligono.relleno(capa, PackedVector2Array([q + Vector2(-w * 0.55, 0), q.lerp(cima, 0.65), q + Vector2(w * 0.55, 0)]), Color(FUEGO[1], 1.0 - k))
		if k < 0.5:
			capa.draw_rect(Rect2((q + Vector2(0, -1)).round(), Vector2(1, 1)), Color(FUEGO[0], 1.0 - k * 2.0))


static func _agua(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var vida: float = 0.3
	var p: Array = _vivos(th, c, t, vida, 0.08)
	for i in p.size() - 1:
		if bool(p[i][3]) != atras:
			continue
		var k: float = float(p[i][1]) / vida
		var a: Vector2 = p[i][0] + Vector2(0, 30.0 * pow(float(p[i][1]), 2.0) * 10.0)   # la cinta cae
		var b: Vector2 = p[i + 1][0] + Vector2(0, 30.0 * pow(float(p[i + 1][1]), 2.0) * 10.0)
		if k < 0.55:   # la cinta entera
			capa.draw_line(a, b, Color(AGUA[2], 0.8 * (1.0 - k)), 4.0)
			capa.draw_line(a, b, Color(AGUA[1], 1.0 - k), 2.0)
			if int(p[i][2]) % 3 == 0:
				capa.draw_rect(Rect2((a + Vector2(0, -1)).round(), Vector2(1, 1)), Color(AGUA[0], 1.0 - k))   # espuma
		elif int(p[i][2]) % 2 == 0:   # se rompe en gotas
			capa.draw_rect(Rect2(a.round(), Vector2(2, 2)), Color(AGUA[1], 1.0 - k))


static func _luz(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var vida: float = 0.4
	var p: Array = _vivos(th, c, t, vida, 0.05)
	for i in p.size() - 1:
		if bool(p[i][3]) != atras:
			continue
		var k: float = float(p[i][1]) / vida
		var a: Vector2 = p[i][0]
		var b: Vector2 = p[i + 1][0]
		if k < 0.6:
			capa.draw_line(a, b, Color(LUZ[2], 0.45 * (1.0 - k)), 5.0)
			capa.draw_line(a, b, Color(LUZ[1], 1.0 - k), 2.0)
			capa.draw_line(a, b, Color(LUZ[0], 1.0 - k), 1.0)
		var j: int = p[i][2]
		if j % 3 == 0:   # se deshace en destellos
			var q: Vector2 = a + Vector2((_azar(j, 3) - 0.5) * 8.0, -10.0 * k)
			var br: float = 0.5 + 0.5 * sin(t * 30.0 + j)
			var l: float = 1.0 + 2.5 * br * (1.0 - k)
			capa.draw_line(q - Vector2(l, 0), q + Vector2(l, 0), Color(LUZ[0], (1.0 - k) * br), 1.0)
			capa.draw_line(q - Vector2(0, l), q + Vector2(0, l), Color(LUZ[0], (1.0 - k) * br), 1.0)


static func _veneno(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var vida: float = 0.45
	var p: Array = _vivos(th, c, t, vida, 0.1)
	for i in p.size() - 1:
		if bool(p[i][3]) != atras:
			continue
		var k: float = float(p[i][1]) / vida
		var a: Vector2 = p[i][0] + Vector2(0, 4.0 * k)
		var b: Vector2 = p[i + 1][0] + Vector2(0, 4.0 * float(p[i + 1][1]) / vida)
		if k < 0.7:   # el hilo de baba, que se va hundiendo
			capa.draw_line(a, b, Color(VENENO[2], 0.85 * (1.0 - k)), 4.0)
			capa.draw_line(a, b, Color(VENENO[1], 1.0 - k), 2.0)
		var j: int = p[i][2]
		if j % 3 == 1:   # chorretones que cuelgan y gotean
			var largo: float = (3.0 + 6.0 * _azar(j, 4)) * minf(k * 2.0, 1.0)
			capa.draw_line(a, a + Vector2(0, largo), Color(VENENO[1], 1.0 - k), 2.0)
			capa.draw_rect(Rect2((a + Vector2(-1, largo)).round(), Vector2(2, 2)), Color(VENENO[0], 1.0 - k))
