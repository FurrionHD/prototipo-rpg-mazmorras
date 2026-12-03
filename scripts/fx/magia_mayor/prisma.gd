# ============================================================
# EL PRISMA: arcoiris, petalos, el prisma y su chorro
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const PETALOS_CHORRO := 9
var _duracion_vuelo: float = 0.6


# ------------------------------------------------------------
#  EL MANTO PRISMATICO
# ------------------------------------------------------------
# El color del arcoiris de 'h' (0..1), plano y vivo.
static func arcoiris(h: float, v: float = 1.0) -> Color:
	return Color.from_hsv(fposmod(h, 1.0), 0.72, v)


# UN PETALO PRISMATICO (su referencia): hoja de tono plano con PINCHOS en el borde de fuera y un ANILLO dentro (un
# ojo claro con nucleo), orientada por 'eje'; 'blanco' la hace silueta blanca (los de delante del chorro).
static func _petalo_prisma(ci: CanvasItem, p: Vector2, eje: Vector2, largo: float, col: Color, alfa: float, sem: float,
		blanco: bool) -> void:
	if largo <= 0.8 or alfa <= 0.0:
		return
	var nor := Vector2(-eje.y, eje.x)
	var pts := PackedVector2Array()
	var n: int = 9
	for k in n + 1:
		var u: float = float(k) / float(n)
		var w: float = largo * 0.34 * sin(u * PI) * (1.0 - 0.25 * u)
		# Los pinchos, por el lado de fuera.
		if k % 3 == 1:
			w *= 1.45
		pts.append(p + eje * (u - 0.5) * largo + nor * w)
	for k in range(n - 1, 0, -1):
		var u2: float = float(k) / float(n)
		pts.append(p + eje * (u2 - 0.5) * largo - nor * largo * 0.26 * sin(u2 * PI) * (1.0 - 0.25 * u2))
	var fondo: Color = Color(1.0, 1.0, 1.0, alfa) if blanco else Color(col, alfa)
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		Poligono.relleno(ci, pts, fondo)
	# El anillo de dentro (un "ojo"): circulo claro con el nucleo del color.
	var ojo: Vector2 = p + eje * largo * 0.05
	var r_o: float = largo * 0.16
	ci.draw_circle(ojo, r_o, Color(col.lightened(0.55) if not blanco else col, alfa))
	ci.draw_circle(ojo, r_o * 0.55, Color(col.darkened(0.15) if not blanco else Color(1, 1, 1), alfa))
	if MagiaAire._ruido(sem, 3.0) < 0.5:
		ci.draw_circle(ojo, r_o * 0.25, Color(1.0, 1.0, 1.0, alfa))


func _prisma(capa: Node2D) -> void:
	# EL ARRANQUE en el que la lanza: motas de arcoiris que se juntan en su pecho, un destello en estrella y un ANILLO
	# multicolor que se abre por el suelo hasta el borde (80 px): a quien pille, le llega su chorro de petalos.
	if _mm._t < 0.0:
		return
	var pecho: Vector2 = _mm._c + Mod._alto(14.0)
	var kc: float = clampf(_mm._t / Mod.T_CARGA_PRISMA, 0.0, 1.0)
	var t_o: float = _mm._t - Mod.T_CARGA_PRISMA
	if capa == _mm._suelo:
		if t_o >= 0.0 and t_o < 0.6:
			var ko: float = t_o / 0.6
			var fr: float = _mm._r * (1.0 - pow(1.0 - ko, 2.0))
			for j in 6:
				MagiaAire._TFormasAire._anillo(capa, _mm._c, fr - float(j) * 3.0, 3.0, Color(arcoiris(float(j) / 6.0 + _mm._t), 0.8 * (1.0 - ko)))
		return
	if capa == _mm._delante:
		if t_o < 0.0:
			for m in _mm._motas:
				var km: float = clampf((_mm._t - float(m["t0"])) / (Mod.T_CARGA_PRISMA - float(m["t0"])), 0.0, 1.0)
				var desde: Vector2 = pecho + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * float(m["d"])
				_petalo_prisma(capa, desde.lerp(pecho, km * km), (pecho - desde).normalized(), 7.0 * (1.0 - km * 0.6),
					arcoiris(float(m["h"])), 1.0, float(m["h"]) * 10.0, false)
		return
	if capa == _mm._brillo:
		if t_o < 0.0:
			BarridoAire.brillo(capa, pecho, 6.0 + 10.0 * kc, Color(arcoiris(_mm._t * 2.0), 0.5 * kc))
		elif t_o < 0.45:
			var kd: float = t_o / 0.45
			BarridoAire.destello(capa, pecho, 26.0 * (1.0 - kd * 0.5), Color(1.0, 1.0, 1.0, 1.0 - kd), 0.3)
			for j in 6:
				BarridoAire.brillo(capa, pecho + Vector2(cos(TAU * float(j) / 6.0), sin(TAU * float(j) / 6.0) * Mod.K) * 10.0 * kd,
					7.0, Color(arcoiris(float(j) / 6.0), 0.6 * (1.0 - kd)))


# EL CHORRO DE PETALOS hasta uno de los tuyos (su referencia): petalos de arcoiris que vuelan en arco de 'desde' a su
# cuerpo, le dan vueltas subiendole por el cuerpo y revientan en chispas de colores sobre su cabeza.
static func petalos_prisma(padre: Node, desde: Vector2, caja: Rect2, semilla: int, espera: float, ritmo: float) -> MagiaMayor:
	if padre == null:
		return null
	var e := MagiaMayor.new()
	e.modo = Mod.Modo.PETALOS_PRISMA
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._o = desde
	e._c = Vector2(caja.get_center().x, caja.end.y)      # sus pies
	e._r = maxf(caja.size.y, 16.0) / Mod.K                   # su alto ("altura")
	e._duracion_vuelo = maxf(espera, 0.1)
	e.z_as_relative = false
	e.z_index = Mod.Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in PETALOS_CHORRO:
		e._trozos.append({"h": float(i) / float(PETALOS_CHORRO) + e._rng.randf_range(-0.03, 0.03),
			"retraso": float(i) * 0.035, "lado": e._rng.randf_range(-8.0, 8.0), "largo": e._rng.randf_range(11.0, 16.0)})
	for i in 12:
		var a: float = e._rng.randf_range(0.0, TAU)
		e._motas.append({"d": Vector2(cos(a), sin(a) * Mod.K), "v": e._rng.randf_range(30.0, 70.0), "h": e._rng.randf()})
	e._suelo = e._capa(SueloRoto.Z_SUELO, true)
	e._delante = e._capa(Mod.Z_ENCIMA, false)
	e._brillo = e._capa(Mod.Z_ENCIMA + 1, true)
	return e


func _pos_chorro(u: float, lado: float) -> Vector2:
	var pecho: Vector2 = _mm._c + Mod._alto(_mm._r * 0.5)
	var d: Vector2 = pecho - _mm._o
	var nor: Vector2 = d.normalized().orthogonal() if d.length_squared() > 1.0 else Vector2.UP
	return _mm._o.lerp(pecho, u) + Mod._alto(20.0 * sin(u * PI)) + nor * lado * sin(u * PI)


func _petalos_prisma(capa: Node2D) -> void:
	var t_vuelo: float = _mm._t + _duracion_vuelo            # desde que salen
	if capa == _mm._suelo:
		if _mm._t >= 0.0 and _mm._t < 0.8:
			var ks: float = _mm._t / 0.8
			for j in 3:
				MagiaAire._TFormasAire._anillo(capa, _mm._c, 6.0 + 20.0 * (1.0 - pow(1.0 - ks, 2.0)) - float(j) * 3.0, 2.5,
					Color(arcoiris(float(j) / 3.0 + _mm._t), 0.8 * (1.0 - ks)))
		return
	if capa == _mm._delante:
		for pt in _mm._trozos:
			var tp: float = t_vuelo - float(pt["retraso"])
			if tp < 0.0:
				continue
			var u: float = tp / _duracion_vuelo
			var col: Color = arcoiris(float(pt["h"]) + _mm._t * 0.3)
			var blanco: bool = float(pt["retraso"]) < 0.04        # el de delante del chorro, en silueta blanca
			if u < 1.0:
				# EL VUELO en arco hasta su pecho.
				var p: Vector2 = _pos_chorro(u, float(pt["lado"]))
				var sig: Vector2 = _pos_chorro(minf(u + 0.05, 1.0), float(pt["lado"]))
				var eje: Vector2 = (sig - p).normalized() if sig.distance_squared_to(p) > 0.01 else Vector2.RIGHT
				_petalo_prisma(capa, p, eje, float(pt["largo"]), col, 1.0, float(pt["h"]) * 10.0, blanco)
			else:
				# LA ESPIRAL por su cuerpo, de los pies a la cabeza, y se deshace.
				var ks2: float = (tp - _duracion_vuelo) / Mod.T_ESPIRAL_PRISMA
				if ks2 >= 1.0:
					continue
				var a: float = ks2 * TAU * 2.0 + float(pt["h"]) * TAU
				var r_e: float = 11.0
				var p2: Vector2 = _mm._c + Vector2(cos(a) * r_e, sin(a) * r_e * Mod.K) + Mod._alto(_mm._r * ks2)
				var eje2 := Vector2(-sin(a), cos(a) * Mod.K).normalized()
				_petalo_prisma(capa, p2, eje2, float(pt["largo"]) * (1.0 - ks2 * 0.5), col, 1.0 - smoothstep(0.7, 1.0, ks2),
					float(pt["h"]) * 10.0, false)
		return
	if capa == _mm._brillo:
		# LAS CHISPAS de colores sobre la cabeza cuando llega la espiral arriba.
		var t_r: float = _mm._t - Mod.T_ESPIRAL_PRISMA * 0.8
		if t_r >= 0.0 and t_r < 0.5:
			var kr: float = t_r / 0.5
			var cabeza: Vector2 = _mm._c + Mod._alto(_mm._r + 4.0)
			BarridoAire.destello(capa, cabeza, 20.0 * (1.0 - kr * 0.5), Color(1.0, 1.0, 1.0, 1.0 - kr), kr)
			for m in _mm._motas:
				var pm: Vector2 = cabeza + (m["d"] as Vector2) * float(m["v"]) * t_r + Vector2(0.0, 50.0 * t_r * t_r)
				BarridoAire.destello(capa, pm, 4.0, Color(arcoiris(float(m["h"])), 1.0 - kr), t_r * 6.0)
