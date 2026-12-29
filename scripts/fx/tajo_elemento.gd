# ============================================================
#  tajo_elemento.gd -- EL TAJO CON EL ARMA IMBUIDA (26/12, el jefe: "a tope con los efectos de los ataques imbuidos")
#  La estela de tajo_hoja.gd se tiñe del elemento y suelta LO SUYO a lo largo del camino de la hoja: cada trozo del camino
#  emite al pasar la hoja y sus particulas viven por su cuenta (siguen ahi un momento aunque la estela ya se haya ido).
#    FUEGO: lenguas de llama que se quedan atras y ascuas que suben.   AGUA: gotas que salen despedidas y caen, salpicon al dar.
#    RAYO: chispazos en zigzag y arcos al dar.                          LUZ: motas que flotan y destello en cruz al dar.
#    OSCURIDAD: humo negro que se deshace.                              VENENO: gotas que gotean y nubecilla al dar.
#    VACIO: en vez de estela, LA RAJA: se abre donde pasa la punta y se va cerrando por detras (no se solapa: el molinete).
#  Lo llama tajo_hoja.gd. Sin class_name: por preload.
# ============================================================
extends RefCounted

const VENENO := 100           # (el veneno es un estado, no un elemento: este numero es solo de aqui)
const VACIO := 8
const _TRastro = preload("res://scripts/fx/tajo_rastro.gd")
const PASO := 0.012           # cada cuanto emite el camino
const RAJA_VIDA := 0.36       # lo que tarda un trozo de raja en cerrarse
const PASO_RAJA := 0.01
const RAJA_ADELANTE := 0.07  # lo que se ve por delante de la punta, la grieta aun cerrada (s de camino)
const RAJA_ANCHO := 11.0
const RAJA_LARGO := 110.0     # lo mas larga que se ve abierta (px): por detras se cierra aunque la hoja vaya muy rapida (el molinete)
const RAJA_FUERA := -0.08    # se abre un poco mas alla de la punta: llega al alcance (no hace falta el aro aparte)

const PALETAS := {
	1: [Color(1.0, 0.96, 0.62), Color(1.0, 0.7, 0.22), Color(0.95, 0.32, 0.1), Color(0.6, 0.12, 0.06)],
	2: [Color(0.88, 0.97, 1.0), Color(0.5, 0.8, 1.0), Color(0.22, 0.5, 0.95), Color(0.12, 0.25, 0.6)],
	3: [Color(1.0, 1.0, 0.85), Color(1.0, 0.95, 0.4), Color(0.95, 0.72, 0.18), Color(0.7, 0.45, 0.1)],   # (26/12, el jefe) los rayos son amarillos
	4: [Color(1.0, 1.0, 0.92), Color(1.0, 0.9, 0.5), Color(1.0, 0.72, 0.28), Color(0.85, 0.5, 0.15)],
	5: [Color(0.78, 0.6, 1.0), Color(0.52, 0.24, 0.9), Color(0.26, 0.08, 0.46), Color(0.08, 0.02, 0.14)],
	100: [Color(0.88, 1.0, 0.62), Color(0.58, 0.95, 0.32), Color(0.3, 0.7, 0.15), Color(0.14, 0.38, 0.1)],
}
const NEGRO := Color(0.03, 0.01, 0.06)
const NOCHE := Color(0.09, 0.03, 0.17)
const AZUL_VIVO := Color(0.42, 0.52, 1.0)
const AZUL := Color(0.3, 0.3, 0.95)
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const VIOLETA := Color(0.5, 0.22, 0.88)
const LILA := Color(0.74, 0.56, 1.0)
const BLANCO := Color(1, 1, 1)


static func colores(elem: int, n: int) -> Array:
	var p: Array = PALETAS.get(elem, [])
	if p.is_empty():
		return []
	if n == 5:
		return [p[0], p[1], p[2], p[3], p[3]]
	return p


# el tono con el que se tiñe lo demas del golpe (el aire que llega al alcance): blanco si no hay elemento
static func tono(elem: int) -> Color:
	if elem == VACIO:
		return LILA
	var p: Array = PALETAS.get(elem, [])
	return Color.WHITE if p.is_empty() else (p[1] as Color).lerp(Color.WHITE, 0.25)


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


static func _pant(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y - v.z)


# las particulas de lo que ha emitido el camino hasta ahora
static func adornos(capa: Node2D, th: Node2D, c: Dictionary, t: float, elem: int, atras: bool) -> void:
	_TRastro.pintar(capa, th, c, t, elem, atras)   # (26/12) lo que deja el elemento por todo el camino
	var t0: float = c["t"][0]
	var t1: float = c["t"][-1]
	var n: int = int((minf(t, t1) - t0) / PASO)
	for j in n + 1:
		var tau: float = t0 + float(j) * PASO
		var edad: float = t - tau
		if edad < 0.0 or edad > 0.6:
			continue
		var r0: float = _azar(j, 1)
		var r1: float = _azar(j, 2)
		var v: Vector3 = th._en(c, tau, 0.02 + 0.3 * r0)
		if (v.y < 0.0) != atras:
			continue
		var p: Vector2 = _pant(v)
		match elem:
			1: _fuego(capa, p, edad, r0, r1, j)
			2: _agua(capa, p, edad, r0, r1, j)
			3: _rayo(capa, p, edad, r0, r1, j)
			4: _luz(capa, p, edad, r0, r1, j)
			5: _sombra(capa, p, edad, r0, r1, j)
			VENENO: _veneno(capa, p, edad, r0, r1, j)
	# al dar: lo gordo de cada uno, en la punta
	for g in c["golpes"]:
		var e: float = t - float(g)
		if e < 0.0 or e > 0.5:
			continue
		var v: Vector3 = th._en(c, float(g), 0.02)
		if (v.y < 0.0) != atras:
			continue
		_golpe(capa, _pant(v), e, elem, int(float(g) * 1000.0))


static func _fuego(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if e < 0.2:   # la lengua de llama que se queda atras y se apaga
		var k: float = e / 0.2
		var h: float = (3.0 + 4.0 * r1) * (1.0 - k) * (0.8 + 0.2 * sin(e * 60.0 + j))
		var w: float = 1.6 * (1.0 - k * 0.5)
		var cima: Vector2 = p + Vector2(sin(e * 30.0 + j) * 1.2, -h)
		Poligono.relleno(capa, PackedVector2Array([p + Vector2(-w, 0), cima, p + Vector2(w, 0)]), Color(PALETAS[1][2], 0.85 * (1.0 - k)))
		Poligono.relleno(capa, PackedVector2Array([p + Vector2(-w * 0.5, 0), p.lerp(cima, 0.6), p + Vector2(w * 0.5, 0)]), Color(PALETAS[1][0], 0.9 * (1.0 - k)))
	if j % 3 == 0 and e < 0.55:   # ascuas que suben
		var k: float = e / 0.55
		var q: Vector2 = p + Vector2((r0 - 0.5) * 18.0 * k + sin(e * 14.0 + j) * 1.5, -30.0 * k)
		capa.draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(PALETAS[1][1].lerp(PALETAS[1][0], r1), 1.0 - k))


static func _agua(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if j % 2 == 0 and e < 0.4:   # gotas despedidas que caen
		var k: float = e / 0.4
		var vel := Vector2((r0 - 0.5) * 50.0, -25.0 - 20.0 * r1)
		var q: Vector2 = p + vel * e + Vector2(0, 170.0 * e * e)
		var tam: float = 2.0 if r1 > 0.6 else 1.0
		capa.draw_rect(Rect2(q.round(), Vector2(tam, tam)), Color(PALETAS[2][1 if r1 > 0.3 else 0], 1.0 - k))
	if e < 0.1:   # el brillo mojado del filo
		capa.draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(PALETAS[2][0], 1.0 - e / 0.1))


static func _rayo(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if j % 2 != 0 or e > 0.13:
		return
	var k: float = e / 0.13
	var dirv: Vector2 = Vector2.from_angle(r0 * TAU)
	var q: Vector2 = p
	var pts := PackedVector2Array([q])
	for s in 5:
		q += dirv * (3.5 + 2.0 * r1) + dirv.orthogonal() * ((_azar(j * 7 + s, int(e * 60.0)) - 0.5) * 6.0)
		pts.append(q)
	capa.draw_polyline(pts, Color(PALETAS[3][2], 0.7 * (1.0 - k)), 2.0)
	capa.draw_polyline(pts, Color(PALETAS[3][0], 1.0 - k), 1.0)


static func _luz(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if j % 2 != 0 or e > 0.6:
		return
	var k: float = e / 0.6
	var q: Vector2 = p + Vector2((r0 - 0.5) * 10.0 + sin(e * 6.0 + j) * 2.0, -14.0 * k)
	var luz: float = 0.5 + 0.5 * sin(e * 25.0 + j * 1.7)
	capa.draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(PALETAS[4][0].lerp(PALETAS[4][1], r1), (1.0 - k) * (0.5 + 0.5 * luz)))
	if r1 > 0.8 and luz > 0.7:
		capa.draw_line(q - Vector2(2, 0), q + Vector2(3, 0), Color(PALETAS[4][0], (1.0 - k) * 0.7), 1.0)
		capa.draw_line(q - Vector2(0, 2), q + Vector2(0, 3), Color(PALETAS[4][0], (1.0 - k) * 0.7), 1.0)


static func _sombra(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if e > 0.5:
		return
	var k: float = e / 0.5
	var q: Vector2 = p + Vector2((r0 - 0.5) * 10.0 + sin(e * 9.0 + j) * 2.5, -14.0 * k)
	var tam: float = 2.0 + 4.0 * k
	var col: Color = NEGRO.lerp(PALETAS[5][1], k * 0.7) if r1 > 0.35 else PALETAS[5][1]
	capa.draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(col, (1.0 - k) * 0.85))


static func _veneno(capa: Node2D, p: Vector2, e: float, r0: float, r1: float, j: int) -> void:
	if j % 2 != 0 or e > 0.5:
		return
	var k: float = e / 0.5
	var q: Vector2 = p + Vector2((r0 - 0.5) * 6.0, 110.0 * e * e + 6.0 * e)   # gotea: cae
	var tam: float = 3.0 if r1 > 0.5 and k < 0.5 else 2.0
	capa.draw_rect(Rect2(q.round(), Vector2(2, tam)), Color(PALETAS[VENENO][1 if r1 > 0.4 else 2], 1.0 - k))
	if r1 > 0.7 and e < 0.3:   # burbujita
		capa.draw_arc(p + Vector2(r0 * 4.0, -6.0 * e / 0.3), 1.5, 0.0, TAU, 6, Color(PALETAS[VENENO][0], 1.0 - e / 0.3), 1.0)


static func _golpe(capa: Node2D, p: Vector2, e: float, elem: int, s: int) -> void:
	var k: float = e / 0.5
	match elem:
		1:   # bocanada de fuego
			for i in 8:
				var a: float = _azar(i, s) * TAU
				var q: Vector2 = p + Vector2.from_angle(a) * 14.0 * sqrt(k) + Vector2(0, -10.0 * k)
				capa.draw_rect(Rect2(q.round(), Vector2(2, 2)), Color(PALETAS[1][1 if i % 2 == 0 else 0], 1.0 - k))
		2:   # salpicon
			for i in 10:
				var a: float = PI + _azar(i, s) * PI
				var v: Vector2 = Vector2.from_angle(a) * (30.0 + 25.0 * _azar(i, s + 1))
				var q: Vector2 = p + v * e + Vector2(0, 160.0 * e * e)
				capa.draw_rect(Rect2(q.round(), Vector2(1, 2)), Color(PALETAS[2][i % 2], 1.0 - k))
		3:   # arcos que saltan
			if e < 0.15:
				for i in 4:
					var dirv := Vector2.from_angle(_azar(i, s) * TAU)
					var q: Vector2 = p
					var pts := PackedVector2Array([q])
					for t in 5:
						q += dirv * 3.0 + dirv.orthogonal() * ((_azar(i * 9 + t, s + int(e * 40.0)) - 0.5) * 6.0)
						pts.append(q)
					capa.draw_polyline(pts, Color(PALETAS[3][2], 0.7), 2.0)
					capa.draw_polyline(pts, Color(PALETAS[3][0], 1.0 - e / 0.15), 1.0)
		4:   # destello en cruz dorado
			if e < 0.25:
				var l: float = 4.0 + 10.0 * sin(e / 0.25 * PI)
				for d in [Vector2(1, 0), Vector2(0, 1)]:
					capa.draw_line(p - d * l, p + d * l, Color(PALETAS[4][1], 1.0 - e / 0.25), 2.0)
					capa.draw_line(p - d * l * 0.7, p + d * l * 0.7, Color(BLANCO, 1.0 - e / 0.25), 1.0)
		5:   # estallido de humo
			for i in 7:
				var a: float = _azar(i, s) * TAU
				var q: Vector2 = p + Vector2.from_angle(a) * 10.0 * sqrt(k) + Vector2(0, -6.0 * k)
				var tam: float = 2.0 + 3.0 * k
				capa.draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(NEGRO.lerp(PALETAS[5][1], k), (1.0 - k) * 0.8))
		VENENO:   # nubecilla verde
			for i in 6:
				var a: float = _azar(i, s) * TAU
				var q: Vector2 = p + Vector2.from_angle(a) * Vector2(9.0, 5.0) * sqrt(k) + Vector2(0, -4.0 * k)
				var tam: float = 2.0 + 3.0 * k
				capa.draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(PALETAS[VENENO][2], (1.0 - k) * 0.6))


# LA RAJA DEL VACIO (26/12, el jefe: "que parezca una grieta"): la de Fauces del Vacio (vacio/raja.gd) siguiendo el camino de la
# hoja: quiebros SECOS a un lado y a otro, los labios negro-violeta-azul, dentro el vacio con estrellas, grietitas que salen a
# los lados y esquirlas que saltan. Cada tramo nace al pasar la hoja, se entreabre y se cierra: por detras se va cerrando,
# y nunca esta abierta mas de RAJA_LARGO px (el molinete: una sola grieta que da la vuelta, sin solaparse).
static func raja(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	preload("res://scripts/fx/tajo_brecha.gd").pintar(capa, th, c, t, atras)   # (26/12) la brecha como la del gusano
