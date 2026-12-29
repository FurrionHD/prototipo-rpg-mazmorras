# ============================================================
#  suelo_vacio.gd -- EL SUELO CON EL ARMA DE VACIO (26/12, el jefe: "que no crezca desde el centro: que sea un cristal rompiendose,
#  los fragmentos caen dentro del vacio y entonces se ve la grieta completa, la zona afectada, con los gusanos de fondo como en el
#  hechizo"; los colores, la pared y los gusanos de scripts/fx/magia_mayor/eclipse_suelo_roto.gd).
#   1 TODA la zona se raja como un cristal: las grietas (rectas, con quiebros) parten el circulo en losas
#   2 las losas CAEN al vacio una a una (encogen, giran, bajan y se oscurecen) y debajo queda el vacio
#   3 al final se ve la grieta entera (el circulo irregular), con su pared bajo el labio de arriba, estrellas y los gusanos que
#     nadan al fondo (eclipse_fondo_gusanos.gd); al irse el suelo, se apaga
#  Lo llama suelo_elemento.gd con el Vacio (sobre un SueloRoto redondo). Vista 3/4: aplastado (APLASTA). Sin class_name.
# ============================================================
extends RefCounted

const NEGRO := Color(0.03, 0.01, 0.06)
const NOCHE := Color(0.09, 0.03, 0.17)
const SOMBRA := Color(0.14, 0.07, 0.3)
const CARNE := Color(0.34, 0.2, 0.62)
const AZUL_VIVO := Color(0.42, 0.52, 1.0)
const AZUL := Color(0.3, 0.3, 0.95)
const VIOLETA := Color(0.5, 0.22, 0.88)
# (26/12, el jefe: "son trozos de suelo: tierra o piedra o lo que sea dependiendo de la zona") EL COLOR DEL SUELO DE LA ZONA: lo
# pone el juego al entrar en el piso (por defecto, la piedra del suelo roto). De el salen la cara, el canto y las migas.
static var color_suelo: Color = Color(0.36, 0.34, 0.33)
const APLASTA := 0.72
const NS := 13                 # sectores
const ANILLOS := [0.0, 0.18, 0.36, 0.55, 0.75, 0.96]
const T_RAJA := 0.12          # lo que tarda en rajarse entera
const T_CAEN := 0.14          # cuando empieza a caer la primera losa
const T_REPARTO := 0.5        # entre la primera y la ultima
const T_CAIDA := 0.32         # lo que tarda una losa en caer


static func montar(semilla: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var ang: Array = []
	for s in NS:
		ang.append(TAU * (float(s) + rng.randf_range(-0.3, 0.3)) / NS)
	var v: Array = []   # v[anillo][sector]: los vertices compartidos (las grietas son sus aristas)
	for a in ANILLOS.size():
		var fila: Array = []
		for s in NS:
			var rr: float = float(ANILLOS[a])
			if a > 0:
				rr *= rng.randf_range(0.86, 1.08) if a < ANILLOS.size() - 1 else rng.randf_range(0.9, 1.04)
			fila.append(Vector2.from_angle(float(ang[s]) + rng.randf_range(-0.12, 0.12) * float(a > 0)) * rr)
		v.append(fila)
	var losas: Array = []
	for a in ANILLOS.size() - 1:
		for s in NS:
			var s2: int = (s + 1) % NS
			var esq: Array = [v[a][s], v[a][s2], v[a + 1][s2], v[a + 1][s]] if a > 0 else [v[0][0], v[1][s2], v[1][s]]
			var poli: Array = []
			for e in esq.size():   # cada arista con su quiebro (el mismo para las dos losas que la comparten)
				poli.append(esq[e])
				poli.append(_quiebro(esq[e], esq[(e + 1) % esq.size()], semilla))
			var c := Vector2.ZERO
			for p in poli:
				c += p
			# (26/12, el jefe: "que se desmoronen mas epico") en OLEADA: primero junto al golpe, luego hacia fuera
			var cc: Vector2 = c / poli.size()
			losas.append({"p": poli, "c": cc, "t": cc.length() * T_REPARTO * 0.75 + rng.randf() * T_REPARTO * 0.25,
				"giro": rng.randf_range(-1.5, 1.5), "tono": rng.randf_range(0.85, 1.1), "inclina": rng.randf_range(-1.0, 1.0)})
	var estrellas: Array = []
	for i in 40:
		estrellas.append({"p": Vector2.from_angle(rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * 0.9, "f": rng.randf_range(0.0, TAU)})
	var hondo: Array = []
	for s in NS:
		hondo.append(rng.randf_range(0.5, 1.2))
	return {"v": v, "losas": losas, "estrellas": estrellas, "hondo": hondo,
		"fondo": load("res://scripts/fx/magia_mayor/eclipse_fondo_gusanos.gd").new(semilla + 7, 3)}


# el punto medio de una arista, apartado a un lado: una grieta con quiebro, no una linea recta de telaraña
static func _quiebro(a: Vector2, b: Vector2, semilla: int) -> Vector2:
	if a.distance_to(b) < 0.02:
		return a
	var x: Vector2 = a if (a.x < b.x or (a.x == b.x and a.y < b.y)) else b
	var y: Vector2 = b if x == a else a
	var h: int = absi(hash(Vector3i(int(x.x * 997.0 + y.x * 31.0), int(x.y * 991.0 + y.y * 37.0), semilla)))
	var f: float = 0.35 + 0.3 * float(h % 100) / 100.0
	var lado: float = (float((h / 100) % 100) / 100.0 - 0.5) * 0.35
	return x.lerp(y, f) + (y - x).orthogonal() * lado


static func _en(o: Vector2, r: float, p: Vector2) -> Vector2:
	return o + Vector2(p.x * r, p.y * r * APLASTA)


static func _tramo(ci: CanvasItem, a: Vector2, b: Vector2, peso: float, pulso: float, al: float) -> void:
	ci.draw_line(a, b, Color(NEGRO, al), 2.0 + 2.0 * peso)
	ci.draw_line(a, b, Color(VIOLETA, al), 1.0 + 0.8 * peso)
	if peso > 0.5:
		ci.draw_line(a, b, Color(AZUL_VIVO if pulso > 0.35 else AZUL, al), 1.0)


# te: el reloj desde que da el golpe; al: lo que se ve (al irse el suelo)
static func pintar(ci: CanvasItem, g: Dictionary, o: Vector2, R: float, te: float, t: float, al: float) -> void:
	if te <= 0.0 or al <= 0.0:
		return
	var pulso: float = 0.5 + 0.5 * sin(t * 9.0)
	var v: Array = g["v"]
	var nv: int = ANILLOS.size() - 1
	var borde := PackedVector2Array()
	for s in NS:
		borde.append(_en(o, R, v[nv][s]))
	var raja: float = clampf(te / T_RAJA, 0.0, 1.0)   # lo que han corrido las grietas, del centro al borde
	# 2 EL VACIO: solo donde ya ha caido una losa (la union de sus huecos); el suelo de verdad sigue donde no
	var caidas: Array = []
	var todas: bool = raja >= 1.0
	if raja >= 1.0:
		for l in g["losas"]:
			if te - T_CAEN - float(l["t"]) > 0.0:
				var pp := PackedVector2Array()
				for p in l["p"]:
					pp.append(_en(o, R, p))
				caidas.append(pp)
			else:
				todas = false
	var huecos: Array = []
	if todas:
		huecos = [borde]
	else:
		for pp in caidas:   # juntar los huecos que se tocan
			var nuevo: Array = [pp]
			var resto: Array = []
			for h in huecos:
				var m: Array = Geometry2D.merge_polygons(nuevo[0], h)
				if m.size() == 1:
					nuevo = m
				else:
					resto.append(h)
			resto.append(nuevo[0])
			huecos = resto
	var caja: Rect2 = _caja(borde)
	var hondo: float = R * 0.18
	for h in huecos:
		if (h as PackedVector2Array).size() < 3:
			continue
		Poligono.relleno(ci, h, Color(NEGRO, al))
	if todas:   # la pared bajo el labio de arriba, con la grieta ya entera
		for s in NS:
			var s2: int = (s + 1) % NS
			var h0: float = hondo * float(g["hondo"][s]) * smoothstep(0.2, 0.65, -(v[nv][s] as Vector2).normalized().y)
			var h1: float = hondo * float(g["hondo"][s2]) * smoothstep(0.2, 0.65, -(v[nv][s2] as Vector2).normalized().y)
			if h0 <= 0.5 and h1 <= 0.5:
				continue
			Poligono.relleno(ci, PackedVector2Array([borde[s], borde[s2], borde[s2] + Vector2(0, h1), borde[s] + Vector2(0, h0)]), Color(SOMBRA, al))
			if h0 > 3.0:
				ci.draw_line(borde[s] + Vector2(0, 1), borde[s] + Vector2(1, h0 * 0.8), Color(CARNE, al), 1.0)
	for h in huecos:
		if (h as PackedVector2Array).size() >= 3:
			g["fondo"].pintar(ci, h, caja, t)
	for st in g["estrellas"]:
		var p: Vector2 = _en(o, R, st["p"])
		var tw: float = sin(t * 5.0 + float(st["f"]))
		if tw > -0.2:
			for h in huecos:
				if (h as PackedVector2Array).size() >= 3 and Geometry2D.is_point_in_polygon(p, h):
					ci.draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(AZUL_VIVO if tw > 0.5 else VIOLETA, al))
					break
	# las losas: las que no han caido, solo sus grietas (el suelo es el de verdad); las que caen, un trozo de piedra que se va
	if raja >= 1.0:
		for l in g["losas"]:
			var k: float = (te - T_CAEN - float(l["t"])) / T_CAIDA
			var pp0 := PackedVector2Array()
			for p in l["p"]:
				pp0.append(_en(o, R, p))
			if k <= 0.0:
				var lc := PackedVector2Array(pp0)
				lc.append(pp0[0])
				ci.draw_polyline(lc, Color(NEGRO, al), 2.0)
				ci.draw_polyline(lc, Color(VIOLETA, al * 0.8), 1.0)
				continue
			if k >= 1.0:
				continue
			var c: Vector2 = _en(o, R, l["c"])
			# primero se HUNDE y se INCLINA (se le ve el canto), luego cae girando y encogiendo
			var ki: float = clampf(k / 0.3, 0.0, 1.0)            # el hundirse e inclinarse
			var kc: float = clampf((k - 0.2) / 0.8, 0.0, 1.0)    # la caida
			var esc: float = 1.0 - 0.7 * kc * kc
			var gi: float = float(l["giro"]) * kc * kc
			var aplana: float = 1.0 - 0.45 * ki                   # inclinado: se ve mas corto de arriba a abajo
			var baja := Vector2(float(l["inclina"]) * 2.0 * ki, 2.0 * ki + R * 0.32 * kc * kc)
			var pp := PackedVector2Array()
			for q in pp0:
				var d: Vector2 = (q - c).rotated(gi) * esc
				pp.append(c + Vector2(d.x, d.y * aplana) + baja)
			var cara: Color = color_suelo.lightened(0.06 * (float(l["tono"]) - 0.85) * 4.0).lerp(NOCHE, 0.75 * kc)
			var canto: Color = color_suelo.darkened(0.5).lerp(NEGRO, 0.6 * kc)
			var grueso: float = (2.0 + 5.0 * ki + 2.0 * float(l["tono"])) * esc   # al inclinarse se ve mas canto
			var debajo := PackedVector2Array()
			for q in pp:
				debajo.append(q + Vector2(0, grueso))
			var fade: float = al * (1.0 - smoothstep(0.8, 1.0, kc))
			for e in pp.size():   # las caras del canto
				var e2: int = (e + 1) % pp.size()
				Poligono.relleno(ci, PackedVector2Array([pp[e], pp[e2], debajo[e2], debajo[e]]), Color(canto, fade))
			Poligono.relleno(ci, pp, Color(cara, fade))
			var lc2 := PackedVector2Array(pp)
			lc2.append(pp[0])
			ci.draw_polyline(lc2, Color(color_suelo.darkened(0.75), fade), 1.0)
			# piedrecitas que se desprenden del trozo y caen al vacio antes que el
			for m in 5:
				var km: float = clampf((k - 0.05 * float(m)) / 0.7, 0.0, 1.0)
				if km <= 0.0 or km >= 1.0:
					continue
				var h: int = absi(hash(Vector2i(int(l["c"].x * 1000.0), m)))
				var p0: Vector2 = pp0[h % pp0.size()].lerp(c, 0.2 + 0.1 * float(m % 3))
				var pm: Vector2 = p0 + Vector2((float(h % 7) - 3.0) * 1.5 * km, R * 0.4 * km * km)
				var tm: float = 1.0 + float(h % 2)
				ci.draw_rect(Rect2(pm.round(), Vector2(tm, tm)), Color(color_suelo.lerp(NOCHE, km), al * (1.0 - km)))
			# la nube de polvo al soltarse
			if k < 0.5:
				var kp: float = k / 0.5
				for m in 3:
					var ang: float = float(m) * 2.1 + float(l["giro"])
					var pq: Vector2 = c + Vector2(cos(ang) * 6.0 * kp, -4.0 * kp + sin(ang) * 2.0)
					ci.draw_circle(pq, 2.0 + 4.0 * kp, Color(color_suelo.lightened(0.25), al * 0.35 * (1.0 - kp)))
	# 1 LAS GRIETAS mientras raja: radiales y anillos, de dentro a fuera (rectas, con quiebros: las aristas de las losas)
	if raja < 1.0:
		for s in NS:
			for a in nv:
				var p0: Vector2 = v[a][s] if a > 0 else Vector2.ZERO
				var p1: Vector2 = v[a + 1][s]
				if p0.length() > raja:
					break
				var p1c: Vector2 = p1 if p1.length() <= raja else p0.lerp(p1, (raja - p0.length()) / maxf(p1.length() - p0.length(), 0.01))
				_tramo(ci, _en(o, R, p0), _en(o, R, p1c), 1.0 - 0.3 * float(a), pulso, al)
				if a > 0 and p1.length() <= raja:
					_tramo(ci, _en(o, R, v[a][s]), _en(o, R, v[a][(s + 1) % NS]), 0.4, pulso, al)
		ci.draw_circle(o, 2.0 + 3.0 * raja, Color(NEGRO, al))
	# 3 LOS LABIOS de la grieta entera, en cuanto ha caido algo
	if raja >= 1.0 and te > T_CAEN:
		var lab := PackedVector2Array(borde)
		lab.append(borde[0])
		var k2: float = clampf((te - T_CAEN) / 0.15, 0.0, 1.0)
		ci.draw_polyline(lab, Color(NEGRO, al * k2), 4.0)
		ci.draw_polyline(lab, Color(VIOLETA, al * k2), 2.0)
		ci.draw_polyline(lab, Color(AZUL_VIVO, al * k2), 1.0)
		var rg := RandomNumberGenerator.new()
		rg.seed = int(t * 14.0) * 97
		for n in 10:
			var i2: int = rg.randi_range(0, NS - 1)
			var d: Vector2 = (v[nv][i2] as Vector2).normalized()
			var prev: Vector2 = borde[i2].lerp(borde[(i2 + 1) % NS], rg.randf())
			for j in 3:
				var q: Vector2 = prev + Vector2(1.0, APLASTA) * d.rotated(rg.randf_range(-0.9, 0.9)) * rg.randf_range(2.0, 5.0)
				ci.draw_line(prev, q, Color(AZUL_VIVO if j == 0 else VIOLETA, al * k2), 1.0)
				prev = q


static func _caja(pp: PackedVector2Array) -> Rect2:
	var r := Rect2(pp[0], Vector2.ZERO)
	for p in pp:
		r = r.expand(p)
	return r
