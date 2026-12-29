# ============================================================
#  flecha_elemento.gd -- LAS FLECHAS Y LOS VIROTES CON EL ARMA IMBUIDA (26/12, el jefe: "no hay ejemplos de los que lanzan
#  cosas a distancia, arco, ballesta..."). Detras de cada flecha que vuela, su elemento a lo largo del camino que acaba de
#  hacer (llamas y ascuas, agua que gotea, un rayo amarillo, una linea de luz, humo negro, baba que gotea, o la grieta del
#  Vacio que se abre tras ella y se cierra), y al dar, el golpe de su elemento (tajo_elemento._golpe).
#  Lo llama flecha_sdf.gd. Sin class_name: por preload.
# ============================================================
extends RefCounted

const _TE = preload("res://scripts/fx/tajo_elemento.gd")


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


# 'b' es justo detras de la flecha y 'a' lo mas viejo del camino que se ve
static func estela(capa: Node2D, a: Vector2, b: Vector2, elem: int, t: float, semilla: int) -> void:
	var p: Array = _TE.PALETAS.get(elem, [])
	var n: int = 24   # (26/12) mas largo: con el alcance del arco el lienzo es grande y no se veia
	var tic: int = int(t * 40.0)
	var prev: Vector2 = b
	var nor: Vector2 = (b - a).orthogonal().normalized()
	for i in range(1, n + 1):
		var k: float = float(i) / n             # 0 junto a la flecha, 1 lo mas viejo
		var q: Vector2 = b.lerp(a, k)
		var al: float = 1.0 - k
		match elem:
			1:
				var h: float = (3.0 + 3.0 * _azar(i, semilla)) * al
				Poligono.relleno(capa, PackedVector2Array([q - nor * 2.4, q + Vector2(sin(t * 30.0 + i), -h), q + nor * 2.4]), Color(p[2 if k > 0.4 else 1], al))
				if i % 3 == 0:
					capa.draw_rect(Rect2((q + Vector2((_azar(i, tic) - 0.5) * 6.0, -8.0 * k)).round(), Vector2(1, 1)), Color(p[0], al))
			2:
				capa.draw_line(prev, q, Color(p[1], al), 3.0)
				if i % 2 == 0:
					capa.draw_rect(Rect2((q + Vector2(0, 10.0 * k * k)).round(), Vector2(1, 2)), Color(p[0], al))
			3:
				var z: Vector2 = q + nor * ((_azar(i, tic) - 0.5) * 7.0)
				capa.draw_line(prev, z, Color(p[2], 0.6 * al), 4.0)
				capa.draw_line(prev, z, Color(p[0], al), 1.0)
				q = z
			4:
				capa.draw_line(prev, q, Color(p[2], 0.4 * al), 5.0)
				capa.draw_line(prev, q, Color(p[0], al), 1.0)
				if i % 3 == 0 and sin(t * 30.0 + i) > 0.0:
					capa.draw_line(q - Vector2(2, 0), q + Vector2(2, 0), Color(p[0], al), 1.0)
					capa.draw_line(q - Vector2(0, 2), q + Vector2(0, 2), Color(p[0], al), 1.0)
			5:
				var tam: float = 2.0 + 5.0 * k
				var s: Vector2 = q + Vector2(sin(t * 6.0 + i) * 1.5, -6.0 * k)
				capa.draw_rect(Rect2(s.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(_TE.NEGRO.lerp(p[1], k * 0.6), al * 0.85))
			100:
				capa.draw_line(prev, q, Color(p[1], al), 3.0)
				if i % 3 == 1:
					capa.draw_line(q, q + Vector2(0, 3.0 + 5.0 * k), Color(p[2], al), 1.0)
			8:   # la grieta tras la flecha: se abre y se cierra (ancha en medio)
				var w: float = 4.0 * sin(PI * k)
				var z: Vector2 = q + nor * ((1.0 if i % 2 == 0 else -1.0) * 1.5)
				Poligono.relleno(capa, PackedVector2Array([prev + nor * w, z + nor * w, z - nor * w, prev - nor * w]), _TE.NEGRO)
				capa.draw_line(prev + nor * w, z + nor * w, _TE.VIOLETA, 1.0)
				capa.draw_line(prev - nor * w, z - nor * w, _TE.AZUL_VIVO, 1.0)
				q = z
		prev = q


static func golpe(capa: Node2D, p: Vector2, e: float, elem: int, semilla: int) -> void:
	if e < 0.0 or e > 0.5:
		return
	if elem == _TE.VACIO:   # una estrella de grietas en lo que da
		for i in 5:
			var d := Vector2.from_angle(_azar(i, semilla) * TAU)
			var l: float = (8.0 + 9.0 * _azar(i, semilla + 1)) * minf(e * 8.0, 1.0) * (1.0 - e * 1.6)
			if l <= 0.0:
				continue
			var m: Vector2 = p + d * l * 0.5 + d.orthogonal() * 1.5
			capa.draw_line(p, m, _TE.VIOLETA, 2.0)
			capa.draw_line(m, p + d * l, _TE.AZUL_VIVO, 1.0)
		capa.draw_circle(p, 2.0, _TE.NEGRO)
		return
	_TE._golpe(capa, p, e, elem, semilla)
