# ============================================================
#  suelo_elemento.gd -- EL SUELO ROTO CON EL ARMA IMBUIDA (26/12, el jefe: "no hay ejemplos de ningun ataque que agriete el suelo")
#  Va de hijo de un SueloRoto (suelo_roto.gd, que no se toca: ya es enorme) y lee SUS grietas: segun se van abriendo, el
#  elemento sale por ellas. FUEGO: lava brillante y llamitas. AGUA: el agua llena las grietas y salpica. RAYO: chispazos
#  amarillos que corren por ellas. LUZ: la luz dorada sale por las rendijas, con motas. OSCURIDAD: humo negro que sube.
#  VENENO: baba verde con burbujas. VACIO: las grietas se abren al vacio (negro con estrellas y labios violeta).
#  Sin class_name: por preload.
# ============================================================
extends Node2D

const _TE = preload("res://scripts/fx/tajo_elemento.gd")
var elem: int = 0
const _TVac = preload("res://scripts/fx/suelo_vacio.gd")
var _vac: Dictionary = {}
var fuente: Node2D = null   # (26/12) si va aparte (el Vacio de la Hendedura: el hacha se esconde entera), de quien lee


static func poner(suelo: Node2D, el: int) -> Node2D:
	var n = load("res://scripts/fx/suelo_elemento.gd").new()
	n.elem = el
	suelo.add_child(n)
	return n


func _process(_d: float) -> void:
	queue_redraw()


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


# las lineas de grieta del suelo (rayos, anillos y grietas sueltas), cada una como lista de puntos
func _lineas(s: Node2D) -> Array:
	var out: Array = []
	# (26/12, el jefe: "que feo se ven las lineas del suelo") solo los rayos grandes, del centro hacia fuera: ni anillos ni pelillos
	for r in s._rayos:
		out.append(r)
	if out.is_empty():
		for g in s._grietas:
			out.append(g["pts"])
	return out


func _draw() -> void:
	var s: Node2D = fuente if fuente != null else get_parent()
	if s == null or not is_instance_valid(s) or not ("_t" in s) or elem == 0:
		return
	if not ("_grietas" in s):   # (26/12) la cuchilla del verdugo (CorteAire) y la Hendedura (HachaAire): una raja en linea
		_linea(s)
		return
	var t: float = s._t
	if t < 0.0:
		return
	var alfa: float = s._alfa()
	if elem == _TE.VACIO:   # (26/12) el Vacio en el suelo: se raja como un cristal y se abre un agujero (suelo_vacio.gd)
		if _vac.is_empty():
			_vac = _TVac.montar(int(s._origen.x * 13.0 + s._origen.y * 7.0) + 77)
		_TVac.pintar(self, _vac, s._origen, s._radio, t, t, alfa)
		return
	var hasta: float = s._frente(t) * s._radio   # lo abierto, desde el origen
	var o: Vector2 = s._origen
	var li: int = 0
	for pts in _lineas(s):
		li += 1
		if li % 2 == 0:   # (26/12) uno si y otro no: el elemento sale por unas pocas grietas, no por todas
			continue
		for i in (pts as PackedVector2Array).size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			if a.distance_to(o) > minf(hasta, s._radio * 0.75):   # no hasta el borde (alli son pelillos)
				continue
			var edad: float = t - s.retraso_px(a.distance_to(o))   # desde cuando esta abierto este trozo
			var cerca: float = 1.0 - smoothstep(s._radio * 0.15, s._radio * 0.6, a.distance_to(o))   # brilla junto al golpe y se apaga hacia fuera
			if cerca > 0.02:
				_trozo(a, b, edad, alfa * cerca, li * 31 + i, t)
	if hasta > 1.0:   # en el centro, donde golpea
		_centro(o, t, alfa)


func _trozo(a: Vector2, b: Vector2, e: float, alfa: float, id: int, t: float) -> void:
	var m: Vector2 = a.lerp(b, 0.5)
	var p: Array = _TE.PALETAS.get(elem, [])
	match elem:
		1:   # lava
			draw_line(a, b, Color(p[2], 0.75 * alfa), 2.0)
			draw_line(a, b, Color(p[1].lerp(p[0], 0.5 + 0.5 * sin(t * 8.0 + id)), alfa), 1.0)
			if id % 3 == 0 and e < 0.6:
				var k: float = e / 0.6
				var h: float = (3.0 + 4.0 * _azar(id, 1)) * (1.0 - k)
				draw_colored_polygon(PackedVector2Array([m + Vector2(-1.5, 0), m + Vector2(sin(t * 20.0 + id), -h), m + Vector2(1.5, 0)]), Color(p[1], alfa * (1.0 - k)))
		2:   # agua
			draw_line(a, b, Color(p[2], 0.75 * alfa), 2.0)
			draw_line(a, b, Color(p[1], alfa), 1.0)
			if id % 4 == 0 and e < 0.4:
				var k: float = e / 0.4
				for g in 3:
					var v := Vector2((_azar(id, g) - 0.5) * 30.0, -30.0 - 20.0 * _azar(id, g + 5))
					draw_rect(Rect2((m + v * e + Vector2(0, 150.0 * e * e)).round(), Vector2(1, 2)), Color(p[0], alfa * (1.0 - k)))
		3:   # chispazos amarillos que corren
			var tic: int = int(t * 40.0)
			if _azar(id, tic) < 0.5:
				var q: Vector2 = m + Vector2(_azar(id, tic + 1) - 0.5, _azar(id, tic + 2) - 0.5) * 5.0
				draw_line(a, q, Color(p[1], alfa), 2.0)
				draw_line(q, b, Color(p[0], alfa), 1.0)
			else:
				draw_line(a, b, Color(p[2], 0.5 * alfa), 1.0)
		4:   # la luz sale por las rendijas
			draw_line(a, b, Color(p[2], 0.4 * alfa), 2.0)
			draw_line(a, b, Color(p[0], alfa), 1.0)
			if id % 3 == 0:
				var k: float = fposmod(t * 0.8 + _azar(id, 3), 1.0)
				draw_rect(Rect2((m + Vector2((_azar(id, 4) - 0.5) * 6.0, -14.0 * k)).round(), Vector2(1, 1)), Color(p[0], alfa * (1.0 - k)))
		5:   # humo negro que sube
			draw_line(a, b, Color(_TE.NEGRO, 0.8 * alfa), 2.0)
			draw_line(a, b, Color(p[1], 0.7 * alfa), 1.0)
			if id % 2 == 0:
				var k: float = fposmod(t * 0.9 + _azar(id, 6), 1.0)
				var tam: float = 2.0 + 4.0 * k
				var q: Vector2 = m + Vector2(sin(t * 4.0 + id) * 2.0, -16.0 * k)
				draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(_TE.NEGRO.lerp(p[1], k * 0.7), alfa * (1.0 - k) * 0.8))
		100:   # baba verde con burbujas
			draw_line(a, b, Color(p[2], 0.75 * alfa), 2.0)
			draw_line(a, b, Color(p[1], alfa), 1.0)
			if id % 4 == 0:
				var k: float = fposmod(t * 1.2 + _azar(id, 7), 1.0)
				draw_arc(m + Vector2(0, -3.0 * k), 1.0 + 1.5 * k, 0.0, TAU, 6, Color(p[0], alfa * (1.0 - k)), 1.0)
		8:   # al vacio
			var nor: Vector2 = (b - a).orthogonal().normalized() * minf(e * 20.0, 1.5)
			draw_colored_polygon(PackedVector2Array([a + nor, b + nor, b - nor, a - nor]), Color(_TE.NEGRO, alfa))
			draw_line(a + nor, b + nor, Color(_TE.VIOLETA, alfa), 1.0)
			draw_line(a - nor, b - nor, Color(_TE.AZUL_VIVO if sin(t * 30.0 + id) > -0.3 else _TE.AZUL, alfa), 1.0)
			if id % 5 == 0:
				draw_rect(Rect2(m.round(), Vector2(1, 1)), Color(_TE.LILA, alfa))


func _centro(o: Vector2, t: float, alfa: float) -> void:
	var p: Array = _TE.PALETAS.get(elem, [])
	var late: float = 0.6 + 0.4 * sin(t * 6.0)
	match elem:
		1, 2, 4, 100:
			draw_circle(o, 5.0 * late, Color(p[1], 0.35 * alfa))
			draw_circle(o, 2.5, Color(p[0], 0.8 * alfa))
		3:
			draw_circle(o, 4.0, Color(p[1], 0.5 * alfa))
		5:
			draw_circle(o, 6.0, Color(_TE.NEGRO, 0.6 * alfa))
		8:
			draw_circle(o, 5.0, Color(_TE.NEGRO, alfa))
			draw_arc(o, 5.0, 0.0, TAU, 14, Color(_TE.VIOLETA, alfa), 1.0)

# (26/12) LA RAJA EN LINEA: el elemento sale por la raja de la cuchilla (verdugo) o de la Hendedura segun va llegando.
# Lo que tarda en llegar a la punta lo da el propio efecto: T_VIAJE (cuchilla) o T_CAE + T_RAJA (Hendedura).
func _linea(s: Node2D) -> void:
	var r: PackedVector2Array = s._raja
	if r.size() < 2:
		return
	var t: float = s._t
	var corte: bool = s is CorteAire
	var t0: float = 0.0 if corte else HachaAire.T_CAE
	var viaje: float = CorteAire.T_VIAJE if corte else HachaAire.T_RAJA
	var vida: float = viaje + (CorteAire.T_QUIETO + CorteAire.T_APAGAR if corte else HachaAire.T_SUELO + HachaAire.T_SUELO_APAGAR)
	if t < t0:
		return
	var alfa: float = 1.0 - smoothstep(vida * 0.6, vida, t - t0)
	var total: float = 0.0
	for i in r.size() - 1:
		total += r[i].distance_to(r[i + 1])
	# los puntos ya abiertos, cada 4 px, con su edad
	var pts: Array = []
	var hecho: float = 0.0
	for i in r.size() - 1:
		var a: Vector2 = r[i]
		var b: Vector2 = r[i + 1]
		var l: float = a.distance_to(b)
		var n: int = maxi(1, int(l / 4.0))
		for q in n:
			var d: float = hecho + l * float(q) / n
			var llega: float = t0 + viaje * d / maxf(total, 1.0)
			if t >= llega:
				pts.append([a.lerp(b, float(q) / n), t - llega])
		hecho += l
	_linea_fuerte(pts, t, alfa)
	if corte and t - t0 < viaje + 0.15:   # la punta de la cuchilla, del color del elemento
		var k: float = clampf((t - t0) / viaje, 0.0, 1.0)
		var punta: Vector2 = r[0].lerp(r[r.size() - 1], k)
		_centro(punta, t, alfa)

# (26/12, el jefe: "no se nota el elemento") la raja en linea, bien marcada por elemento
func _linea_fuerte(pts: Array, t: float, alfa: float) -> void:
	if pts.size() < 2:
		return
	var p: Array = _TE.PALETAS.get(elem, [])
	var tic: int = int(t * 30.0)
	var linea := PackedVector2Array()
	for x in pts:
		linea.append(x[0])
	match elem:
		1:   # una cortina de llamas que sale de la raja
			draw_polyline(linea, Color(p[2], 0.8 * alfa), 6.0)
			draw_polyline(linea, Color(p[0], alfa), 1.0)
			for k in pts.size():
				var e: float = pts[k][1]
				if e > 0.8:
					continue
				var h: float = (10.0 + 14.0 * _azar(k, 1)) * (1.0 - e / 0.8) * (0.8 + 0.2 * sin(t * 25.0 + k))
				var m: Vector2 = pts[k][0]
				var col: Color = p[1] if k % 2 == 0 else p[2]
				draw_colored_polygon(PackedVector2Array([m + Vector2(-3.5, 0), m + Vector2(sin(t * 18.0 + k) * 3.0, -h), m + Vector2(3.5, 0)]), Color(col, alfa))
				if k % 3 == 0:
					draw_rect(Rect2((m + Vector2((_azar(k, tic) - 0.5) * 6.0, -h - 4.0 * e * 10.0)).round(), Vector2(1, 1)), Color(p[0], alfa))
		2:   # el agua llena la raja y salta en cresta
			draw_polyline(linea, Color(p[2], 0.9 * alfa), 5.0)
			draw_polyline(linea, Color(p[0], alfa), 1.0)
			for k in range(0, pts.size(), 3):
				var e: float = pts[k][1]
				if e > 0.5:
					continue
				for g in 3:
					var v := Vector2((_azar(k, g) - 0.5) * 40.0, -45.0 - 25.0 * _azar(k, g + 5))
					draw_rect(Rect2((pts[k][0] + v * e + Vector2(0, 160.0 * e * e)).round(), Vector2(2, 2)), Color(p[0], alfa * (1.0 - e * 2.0)))
		3:   # un rayo amarillo que tiembla por toda la raja, con ramas
			var z := PackedVector2Array()
			for k in pts.size():
				var nor := Vector2.ZERO
				if k > 0:
					nor = (pts[k][0] - pts[k - 1][0]).orthogonal().normalized()
				z.append(pts[k][0] + nor * (_azar(k, tic) - 0.5) * 9.0)
			draw_polyline(z, Color(p[2], 0.6 * alfa), 4.0)
			draw_polyline(z, Color(p[0], alfa), 1.5)
			for k in range(2, z.size(), 4):
				if _azar(k, tic + 3) < 0.6:
					var d := Vector2.from_angle(_azar(k, tic + 4) * TAU) * (6.0 + 8.0 * _azar(k, tic + 5))
					draw_line(z[k], z[k] + d * 0.5 + d.orthogonal() * 0.3, Color(p[1], alfa), 1.0)
					draw_line(z[k] + d * 0.5 + d.orthogonal() * 0.3, z[k] + d, Color(p[1], alfa), 1.0)
		4:   # la luz sale por la rendija, con destellos en cruz
			draw_polyline(linea, Color(p[2], 0.35 * alfa), 7.0)
			draw_polyline(linea, Color(p[1], 0.8 * alfa), 3.0)
			draw_polyline(linea, Color(p[0], alfa), 1.0)
			for k in range(0, pts.size(), 3):
				var e: float = pts[k][1]
				var m: Vector2 = pts[k][0] + Vector2(0, -10.0 * e - 3.0 * _azar(k, 2))
				if sin(t * 20.0 + k * 1.7) > 0.2:
					draw_line(m - Vector2(3, 0), m + Vector2(3, 0), Color(p[0], alfa), 1.0)
					draw_line(m - Vector2(0, 3), m + Vector2(0, 3), Color(p[0], alfa), 1.0)
		5:   # humo negro que sube de la raja
			draw_polyline(linea, Color(_TE.NEGRO, 0.8 * alfa), 2.0)
			for k in pts.size():
				var e: float = pts[k][1]
				var tam: float = 3.0 + 6.0 * minf(e * 2.0, 1.0)
				var m: Vector2 = pts[k][0] + Vector2(sin(t * 5.0 + k) * 2.0, -14.0 * e)
				draw_rect(Rect2(m.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(_TE.NEGRO.lerp(p[1], 0.3 * _azar(k, 3)), alfa * 0.8 * (1.0 - minf(e, 1.0))))
		100:   # baba verde en la raja con burbujas que revientan
			draw_polyline(linea, Color(p[2], 0.9 * alfa), 5.0)
			draw_polyline(linea, Color(p[0], alfa), 1.0)
			for k in range(0, pts.size(), 2):
				var ciclo: float = fmod(t * 2.5 + _azar(k, 7), 1.0)
				var rr: float = 1.0 + 3.0 * ciclo
				draw_arc(pts[k][0] + Vector2((_azar(k, 8) - 0.5) * 4.0, -rr), rr, 0.0, TAU, 8, Color(p[1], alfa * (1.0 - ciclo)), 1.0)
		8:   # la raja se abre al vacio: ancha en medio, labios violeta y azul, estrellas dentro
			var nn: int = pts.size()
			var arriba := PackedVector2Array()
			var abajo := PackedVector2Array()
			for k in nn:
				var nor := Vector2.UP
				if k > 0:
					nor = (pts[k][0] - pts[k - 1][0]).orthogonal().normalized()
				var w: float = 1.5 + 7.0 * sin(PI * float(k) / maxf(nn - 1, 1.0))
				arriba.append(pts[k][0] + nor * w)
				abajo.append(pts[k][0] - nor * w)
			var poli := arriba.duplicate()
			var al := abajo.duplicate()
			al.reverse()
			poli.append_array(al)
			if poli.size() >= 3:
				draw_colored_polygon(poli, Color(_TE.NEGRO, alfa))
			draw_polyline(arriba, Color(_TE.VIOLETA, alfa), 1.0)
			draw_polyline(abajo, Color(_TE.AZUL_VIVO, alfa), 1.0)
			for k in range(1, nn - 1, 3):
				if _azar(k, tic) < 0.5:
					draw_rect(Rect2(pts[k][0].round(), Vector2(1, 1)), Color(_TE.LILA, alfa))
