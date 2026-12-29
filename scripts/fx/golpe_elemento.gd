# ============================================================
#  golpe_elemento.gd -- LAS ESTOCADAS, LOS MAZAZOS Y LOS ESCUDAZOS CON EL ARMA IMBUIDA (26/12, el jefe: "a ello", tras los
#  cortes). Lo llaman estocada_sdf.gd (estocada()) y maza_sdf.gd / escudazo_sdf.gd (impacto()), una linea cada uno.
#   estocada(): el elemento por el camino de la punta mientras se lanza (el rastro de flecha_elemento.gd, que sirve igual: una
#               linea de la punta de salida a la punta de ahora) y, al llegar, el estallido del elemento en la punta.
#   impacto():  el estallido del elemento donde da (en el suelo, aplastado en 3/4), del tamaño del golpe:
#               FUEGO corona de llamas y ascuas; AGUA salpicon en corona; RAYO rayos amarillos que saltan; LUZ destello en cruz
#               y motas; OSCURIDAD bocanadas de humo; VENENO baba que salpica y burbujea; VACIO grietas de cristal con el vacio
#               asomando y esquirlas (como la brecha del gusano).
#  Sin class_name: por preload.
# ============================================================
extends RefCounted

const _TE = preload("res://scripts/fx/tajo_elemento.gd")
const _TFE = preload("res://scripts/fx/flecha_elemento.gd")
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const APLASTA := 0.72
const T_IMPACTO := 0.55


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


# n: el nodo de la estocada (sus _en, _p y _mia); e: la estocada; t: su reloj
static func estocada(capa: Node2D, n: Node2D, e: Dictionary, t: float, elem: int) -> void:
	var t0: float = float(e["t"][0])
	var tg: float = float(e["golpe"])
	if t <= t0 or t > tg + T_IMPACTO:
		return
	var semilla: int = int(t0 * 1000.0) + 13
	var cab: float = minf(t, tg)
	var punta: Vector3 = n._en(e, "f", cab)
	if not n._mia(capa, punta):
		return
	if t < tg + 0.22:   # el rastro de la punta (como el de las flechas)
		_TFE.estela(capa, n._p(n._en(e, "f", t0 + (cab - t0) * 0.15)), n._p(punta), elem, t, semilla)
	if t >= tg:
		impacto(capa, n._p(n._en(e, "f", tg)), t - tg, elem, 14.0 * float(e.get("fuerza", 1.0)), semilla, false)


# p: donde da (en pantalla); ts: desde que da; r: lo grande (px); suelo: aplastado en 3/4 (mazazo) o de frente (estocada)
static func impacto(capa: Node2D, p: Vector2, ts: float, elem: int, r: float, semilla: int, suelo: bool = true) -> void:
	if ts < 0.0 or ts > T_IMPACTO or elem == 0:
		return
	var k: float = ts / T_IMPACTO
	var ev: float = 1.0 - pow(1.0 - k, 3.0)
	var ap: float = APLASTA if suelo else 1.0
	var pal: Array = _TE.PALETAS.get(elem, [])
	var tic: int = int(ts * 30.0)
	var al: float = 1.0 - k
	match elem:
		1:   # corona de llamas que se abre, ascuas que suben
			for i in 12:
				var a: float = TAU * (float(i) + _azar(i, semilla)) / 12.0
				var q: Vector2 = p + Vector2(cos(a), sin(a) * ap) * r * ev
				var h: float = (6.0 + 8.0 * _azar(i, semilla + 1)) * (1.0 - k) * (0.8 + 0.2 * sin(ts * 30.0 + i))
				capa.draw_colored_polygon(PackedVector2Array([q + Vector2(-2.5, 0), q + Vector2(sin(ts * 20.0 + i) * 2.0, -h), q + Vector2(2.5, 0)]), Color(pal[1] if i % 2 == 0 else pal[2], al))
				var em: Vector2 = q.lerp(p, 0.4) + Vector2((_azar(i, semilla + 2) - 0.5) * 8.0, -26.0 * ev * (0.5 + _azar(i, semilla + 3)))
				capa.draw_rect(Rect2(em.round(), Vector2(1, 1)), Color(pal[0], al))
			capa.draw_circle(p, r * 0.4 * (1.0 - k), Color(pal[1], 0.5 * al))
		2:   # salpicon en corona: gotas que salen y caen, y el aro de agua
			for i in 14:
				var a: float = TAU * (float(i) + _azar(i, semilla)) / 14.0
				var v := Vector2(cos(a), sin(a) * ap) * r * (1.2 + 0.8 * _azar(i, semilla + 1))
				var q: Vector2 = p + v * ev + Vector2(0, -24.0 * ts + 90.0 * ts * ts)
				capa.draw_rect(Rect2(q.round(), Vector2(2, 2)), Color(pal[0] if i % 3 == 0 else pal[1], al))
			capa.draw_arc(p, r * ev, 0.0, TAU, 24, Color(pal[1], 0.8 * al), 2.0)
			capa.draw_arc(p, r * ev * 0.6, 0.0, TAU, 20, Color(pal[2], 0.5 * al), 1.0)
		3:   # rayos amarillos que saltan del golpe (cambian cada poco)
			for i in 7:
				var a: float = TAU * (float(i) + _azar(i, tic)) / 7.0
				var prev: Vector2 = p
				var largo: float = r * (0.7 + 0.8 * _azar(i, tic + 1)) * minf(k * 5.0, 1.0)
				for j in 4:
					var q: Vector2 = p + Vector2(cos(a), sin(a) * ap) * largo * float(j + 1) / 4.0 + Vector2(_azar(i * 4 + j, tic) - 0.5, _azar(i * 4 + j, tic + 7) - 0.5) * 7.0
					capa.draw_line(prev, q, Color(pal[2], 0.6 * al), 3.0)
					capa.draw_line(prev, q, Color(pal[0], al), 1.0)
					prev = q
			capa.draw_circle(p, 4.0 * (1.0 - k), Color(pal[0], al))
		4:   # destello en cruz, aro dorado y motas que suben
			var l: float = r * 1.4 * (1.0 - k * 0.5)
			capa.draw_line(p - Vector2(l, 0), p + Vector2(l, 0), Color(pal[1], al), 2.0)
			capa.draw_line(p - Vector2(0, l * 0.8), p + Vector2(0, l * 0.8), Color(pal[1], al), 2.0)
			capa.draw_line(p - Vector2(l, 0) * 0.7, p + Vector2(l, 0) * 0.7, Color(pal[0], al), 1.0)
			capa.draw_arc(p, r * ev, 0.0, TAU, 24, Color(pal[1], 0.7 * al), 1.0)
			for i in 10:
				var q: Vector2 = p + Vector2((_azar(i, semilla) - 0.5) * r * 2.0, (_azar(i, semilla + 1) - 0.5) * r * ap - 20.0 * ev)
				if sin(ts * 25.0 + i) > -0.2:
					capa.draw_rect(Rect2(q.round(), Vector2(1, 1)), Color(pal[0], al))
		5:   # bocanadas de humo negro que se abren y suben
			for i in 9:
				var a: float = TAU * float(i) / 9.0 + _azar(i, semilla)
				var q: Vector2 = p + Vector2(cos(a), sin(a) * ap) * r * 0.8 * ev + Vector2(0, -10.0 * ev)
				var tam: float = 3.0 + 7.0 * ev * (0.6 + 0.4 * _azar(i, semilla + 1))
				capa.draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(_TE.NEGRO.lerp(pal[1], 0.3 * _azar(i, semilla + 2)), 0.85 * al))
		100:   # baba que salpica y burbujea
			for i in 10:
				var a: float = TAU * (float(i) + _azar(i, semilla)) / 10.0
				var q: Vector2 = p + Vector2(cos(a), sin(a) * ap) * r * ev * (0.7 + 0.5 * _azar(i, semilla + 1))
				capa.draw_circle(q, 2.0 + 1.5 * _azar(i, semilla + 2), Color(pal[2], al))
				capa.draw_line(q, q + Vector2(0, 3.0 + 4.0 * ev), Color(pal[1], al), 1.0)
				var ciclo: float = fmod(ts * 3.0 + _azar(i, semilla + 3), 1.0)
				capa.draw_arc(q.lerp(p, 0.4) + Vector2(0, -2.0 * ciclo), 1.0 + 2.0 * ciclo, 0.0, TAU, 8, Color(pal[0], al * (1.0 - ciclo)), 1.0)
		8:   # grietas de cristal con el vacio asomando, y esquirlas
			var abre: float = minf(k * 6.0, 1.0) * (1.0 - smoothstep(0.6, 1.0, k))
			for i in 7:
				var a: float = TAU * (float(i) + (_azar(i, semilla) - 0.5) * 0.6) / 7.0
				var d := Vector2(cos(a), sin(a) * ap)
				var largo: float = r * (0.9 + 0.7 * _azar(i, semilla + 1)) * minf(k * 8.0, 1.0)
				var pts: Array = [p]
				for j in 3:   # tramos rectos con quiebro
					pts.append(p + d.rotated((_azar(i * 3 + j, semilla + 2) - 0.5) * 0.5) * largo * float(j + 1) / 3.0)
				for j in 3:
					var w: float = 2.5 * abre * sin(PI * (float(j) + 0.5) / 3.0)
					var nor: Vector2 = (pts[j + 1] - pts[j]).orthogonal().normalized() * w
					if w > 0.6:
						capa.draw_colored_polygon(PackedVector2Array([pts[j] + nor, pts[j + 1] + nor, pts[j + 1] - nor, pts[j] - nor]), Color(_TE.NEGRO, 1.0 - k))
					capa.draw_line(pts[j] + nor, pts[j + 1] + nor, Color(_TE.NEGRO, 1.0 - k), 3.0 if w <= 0.6 else 1.0)
					capa.draw_line(pts[j] + nor, pts[j + 1] + nor, Color(_TE.VIOLETA, 1.0 - k), 1.0)
					capa.draw_line(pts[j] - nor, pts[j + 1] - nor, Color(_TE.AZUL_VIVO, 1.0 - k), 1.0)
				if _azar(i, semilla + 5) < 0.6:   # la horquilla
					var q: Vector2 = pts[2]
					var d2: Vector2 = d.rotated(0.8 * (1.0 if i % 2 == 0 else -1.0)) * largo * 0.3
					capa.draw_line(q, q + d2, Color(_TE.VIOLETA, 1.0 - k), 1.0)
				var pe: Vector2 = p + d * (4.0 + r * 1.4 * ev) + Vector2(0, 8.0 * k * k)
				Rota.esquirla(capa, pe, _azar(i, semilla + 7) * TAU + 10.0 * ts, 2.0 * (1.0 - 0.6 * k), k)
			capa.draw_circle(p, 3.5 * abre + 1.0, Color(_TE.NEGRO, 1.0 - k))
