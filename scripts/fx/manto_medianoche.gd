extends RefCounted
# ============================================================
#  manto_medianoche.gd -- (12/12, Manto umbrio) lo que pinta manto_estalla.gd con el elemento OSCURIDAD:
#    MEDIANOCHE (con objetivos): lo contrario del Mediodia. Un pozo de noche se abre por el suelo desde sus pies, una
#      corona de pinchos de sombra, jirones que se arrastran hacia dentro y, en cada enemigo, una venda de sombra sobre
#      los ojos (el Cegado).
#    PACTO (sin objetivos): ha caido y la sombra le sostiene: zarcillos negros que suben del suelo y le envuelven, un aro
#      morado a sus pies y un latido.
#  'n' es el nodo de manto_estalla (dibuja en el); u: 0..1 de su vida. Pixel: transparencias a escalones de 1/8.
# ============================================================

const NOCHE := Color(0.06, 0.02, 0.1)
const MORADO := Color(0.42, 0.18, 0.6)
const LILA := Color(0.75, 0.55, 0.95)
const OJO := Color(1.0, 0.25, 0.4)


static func _q(a: float) -> float:
	return floorf(clampf(a, 0.0, 1.0) * 8.0) / 8.0


static func pintar(n: Node2D, u: float, objetivos: Array, radio: float, k: float, pecho: Vector2) -> void:
	if objetivos.is_empty():
		_pacto(n, u, radio, k)
		return
	var vive: float = 1.0 - smoothstep(0.55, 1.0, u)
	if vive < 0.05:
		return
	var abre: float = 1.0 - pow(1.0 - minf(u / 0.45, 1.0), 3.0)
	var r: float = radio * abre
	# el pozo de noche en el suelo (relleno) y su borde morado
	var pts := PackedVector2Array()
	for i in 32:
		var a: float = TAU * i / 32.0
		pts.append(Vector2(cos(a), sin(a) * k) * r)
	if r > 3.0:
		n.draw_colored_polygon(pts, Color(NOCHE, _q(0.6 * vive)))
		n.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(MORADO, _q(0.9 * vive)), 2.0)
	# la corona de pinchos de sombra, desde el pecho hacia fuera (gira al reves que el Mediodia)
	for i in 14:
		var a: float = TAU * i / 14.0 - u * 0.9
		var largo: float = radio * (0.9 if i % 2 == 0 else 0.55) * abre
		var d := Vector2(cos(a), sin(a) * 0.75)
		var lado := Vector2(-d.y, d.x) * (3.0 if i % 2 == 0 else 1.8)
		n.draw_colored_polygon(PackedVector2Array([pecho + lado, pecho - lado, pecho + d * largo]),
			Color(NOCHE if i % 2 == 0 else MORADO, _q(0.85 * vive)))
	# el latido en el pecho: un hueco negro con borde lila
	var f: float = 1.0 - smoothstep(0.0, 0.4, u)
	if f > 0.05:
		n.draw_circle(pecho, 4.0 + 12.0 * minf(u / 0.15, 1.0), Color(LILA, _q(0.5 * f)))
		n.draw_circle(pecho, 3.0 + 9.0 * minf(u / 0.15, 1.0), Color(NOCHE, _q(f)))
	# jirones que se arrastran hacia dentro por el borde
	for i in 16:
		var a: float = TAU * float(i) / 16.0 + float(i % 3) * 0.3
		var p: Vector2 = Vector2(cos(a), sin(a) * k) * r * (1.0 - 0.25 * fmod(u * 3.0 + i * 0.37, 1.0))
		n.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(LILA if i % 4 == 0 else MORADO, _q(vive)))
	for o in objetivos:   # la venda de sombra sobre los ojos de cada enemigo, cuando le llega
		var dd: Vector2 = o
		var kk: float = clampf((r - Vector2(dd.x, dd.y / k).length()) / 20.0 + 0.2, 0.0, 1.0)
		if kk <= 0.0:
			continue
		var c: Vector2 = dd + Vector2(0, -12)
		var ancho: float = 12.0 * kk
		n.draw_rect(Rect2(c - Vector2(ancho * 0.5, 2), Vector2(ancho, 4)).abs(), Color(NOCHE, _q(0.9 * vive)))
		n.draw_rect(Rect2(c - Vector2(ancho * 0.5, -2), Vector2(ancho, 1)).abs(), Color(MORADO, _q(0.8 * vive)))
		for s in 3:   # humo que se escapa de la venda
			var hp: Vector2 = c + Vector2(-ancho * 0.5 + s * ancho * 0.5, -3.0 - fmod(u * 20.0 + s * 3.0, 8.0))
			n.draw_rect(Rect2(hp.round(), Vector2(1, 1)), Color(MORADO, _q(0.7 * vive)))


# PACTO: zarcillos negros suben del suelo alrededor y se cierran sobre el cuerpo; el aro morado a sus pies; un latido.
static func _pacto(n: Node2D, u: float, radio: float, k: float) -> void:
	var nace: float = smoothstep(0.0, 0.2, u)
	var vive: float = 1.0 - smoothstep(0.8, 1.0, u)
	var a0: float = nace * vive
	if a0 <= 0.01:
		return
	var r: float = 16.0 + 3.0 * sin(u * 12.0)
	var pts := PackedVector2Array()
	for i in 25:
		var a: float = TAU * i / 24.0
		pts.append(Vector2(cos(a) * r, sin(a) * r * k * 0.7))
	n.draw_colored_polygon(pts, Color(NOCHE, _q(0.55 * a0)))
	n.draw_polyline(pts, Color(MORADO, _q(0.9 * a0)), 1.0)
	for i in 7:   # zarcillos: de un punto del aro suben ondulando y se cierran hacia el pecho
		var a: float = TAU * i / 7.0 + 0.4
		var base := Vector2(cos(a) * r, sin(a) * r * k * 0.7)
		var alto: float = 34.0 * smoothstep(0.0, 0.5, u)
		var prev: Vector2 = base
		for s in range(1, 9):
			var kk: float = float(s) / 8.0
			var x: float = lerpf(base.x, base.x * 0.25, kk) + sin(u * 9.0 + i + kk * 5.0) * 2.0
			var q := Vector2(x, base.y - alto * kk)
			n.draw_line(prev, q, Color(NOCHE if s < 6 else MORADO, _q(a0 * (1.0 - kk * 0.5))), maxf(2.5 * (1.0 - kk), 1.0))
			prev = q
	# dos ojos rojos que se encienden un momento en la sombra
	var ojos: float = smoothstep(0.35, 0.5, u) * (1.0 - smoothstep(0.7, 0.85, u))
	if ojos > 0.05:
		for lx in [-3.0, 2.0]:
			n.draw_rect(Rect2(Vector2(lx, -24.0), Vector2(1, 1)), Color(OJO, _q(ojos)))
