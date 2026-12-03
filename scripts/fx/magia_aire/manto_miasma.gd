# ============================================================
# EL MANTO, EL MIASMA, LA ONDA DE FUERZA Y LAS LOSAS
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const ALTO_PECHO := 13.0
const ALTO_MALDICION := 70.0
const MALDITO := Color(0.55, 0.3, 0.75)
const MALDITO_OSCURO := Color(0.16, 0.06, 0.22)
const FUERZA := Color(1.0, 0.42, 0.22)
const FUERZA_CLARA := Color(1.0, 0.85, 0.6)
var _pies_filo: Vector2 = Vector2.ZERO
var _alto_manto: float = 20.0   # lo que mide el cuerpo que envuelve el manto (de los pies a la cabeza), en "altura"
var _hasta: Vector2 = Vector2.ZERO


# LA LLEGADA DEL MANTO (en la capa de brillo): la esfera del elemento le envuelve entero y revienta, DOS CINTAS le
# suben en espiral trenzadas de los pies a la cabeza (tres vueltas, gordas, con trozos de su elemento que se sueltan)
# y arriba rematan en un destello; en los pies queda un anillo que se abre.
func _manto_llega() -> void:
	var capa: Node2D = _ma._brillo
	if _ma._t >= Mod.T_MANTO_IMPACTO:
		return
	var claro: Color = _ma.color.lerp(Color.WHITE, 0.7)
	var alto: float = _alto_manto
	var pecho: Vector2 = _pies_filo + Mod._alto(alto * 0.5)
	# La ESFERA que le envuelve entero y revienta.
	if _ma._t < 0.45:
		var ke: float = _ma._t / 0.45
		var re: float = maxf(_ma._ancho, alto * Mod.K * 0.55) * (0.9 + 0.8 * (1.0 - pow(1.0 - ke, 2.0)))
		BarridoAire.brillo(capa, pecho, re, Color(_ma.color, 0.35 * (1.0 - ke)))
		_ma.formas_aire._anillo(capa, pecho, re, 5.0, Color(claro, 0.9 * (1.0 - ke)))
		if _ma._t < 0.12:
			BarridoAire.brillo(capa, pecho, 36.0 * (1.0 - _ma._t / 0.12), Color(claro, 0.6 * (1.0 - _ma._t / 0.12)))
	# Los fragmentos del elemento que salen despedidos.
	if _ma._t < 0.5:
		for m in _ma._motas:
			var pm: Vector2 = pecho + (m["d"] as Vector2) * float(m["v"]) * _ma._t + Vector2(0.0, 55.0 * _ma._t * _ma._t)
			_ma.jabalina_filo._trozo_elem(capa, pm, float(m["tam"]), 1.0 - _ma._t / 0.5, float(m["giro"]) + floor(_ma._t * 18.0))
	# LAS DOS CINTAS en espiral de los pies a la cabeza.
	var ks: float = clampf((_ma._t - 0.05) / 0.7, 0.0, 1.0)
	var se_van: float = 1.0 - clampf((_ma._t - 0.75) / 0.3, 0.0, 1.0)
	if ks > 0.0 and se_van > 0.0:
		for cinta in 2:
			var fase: float = PI * float(cinta)
			for k3 in 14:
				var q: float = ks - 0.045 * float(k3)
				if q < 0.0:
					break
				var a3: float = q * TAU * 3.0 + fase
				var r3: float = _ma._ancho * (0.85 + 0.25 * sin(q * PI))
				var p3: Vector2 = _pies_filo + Vector2(cos(a3) * r3, sin(a3) * r3 * Mod.K) + Mod._alto(q * alto)
				var q2: float = maxf(0.0, q - 0.045)
				var a4: float = q2 * TAU * 3.0 + fase
				var p4: Vector2 = _pies_filo + Vector2(cos(a4) * r3, sin(a4) * r3 * Mod.K) + Mod._alto(q2 * alto)
				BarridoAire.cometa(capa, p4, p3, (6.5 - 0.35 * float(k3)), Color(_ma.color, 0.9 * (1.0 - float(k3) / 14.0) * se_van))
				if k3 % 4 == 2:
					_ma.jabalina_filo._trozo_elem(capa, p3 + Vector2(0.0, 3.0), 1.6, 0.8 * se_van, float(k3) + floor(_ma._t * 16.0) + fase)
			var a5: float = ks * TAU * 3.0 + fase
			var cab: Vector2 = _pies_filo + Vector2(cos(a5) * _ma._ancho, sin(a5) * _ma._ancho * Mod.K) + Mod._alto(ks * alto)
			BarridoAire.brillo(capa, cab, 7.0, Color(_ma.color, 0.6 * se_van))
			BarridoAire.brillo(capa, cab, 3.0, Color(claro, se_van))
	# EL REMATE sobre la cabeza cuando llegan arriba, y el anillo que se abre en los pies.
	if _ma._t > 0.7:
		var kr: float = clampf((_ma._t - 0.7) / 0.4, 0.0, 1.0)
		var cabeza: Vector2 = _pies_filo + Mod._alto(alto + 4.0)
		BarridoAire.destello(capa, cabeza, 24.0 * (1.0 - kr * 0.6), Color(claro, 1.0 - kr), 0.4 + kr)
		BarridoAire.brillo(capa, pecho, alto * 0.6, Color(_ma.color, 0.3 * (1.0 - kr)))


func _largo_cuerpo() -> float:
	return maxf(_pies_filo.y - _hasta.y, 12.0) / Mod.K

# ------------------------------------------------------------
#  LA MIASMA: la maldicion que cae y se extiende por el suelo
# ------------------------------------------------------------
func _miasma(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var c: Vector2 = _ma.forma.centro
	var r: float = maxf(_ma.forma.radio, 8.0)
	var cae: float = clampf(_ma._t / Mod.T_CAE_MALDICION, 0.0, 1.0)
	var tr: float = _ma._t - Mod.T_CAE_MALDICION        # desde que revienta
	var abre: float = clampf(tr / Mod.T_EXPANDE, 0.0, 1.0)
	var apaga: float = 1.0 - clampf((tr - Mod.T_EXPANDE - 0.2) / 0.8, 0.0, 1.0)
	if capa == _ma._suelo:
		if tr < 0.0:
			# LA SOMBRA de lo que cae: una mancha que se oscurece y aprieta.
			BarridoAire.brillo(capa, c, r * (0.7 - 0.35 * cae), Color(MALDITO_OSCURO, 0.55 * cae))
			return
		# LA MANCHA de miasma que se abre hasta el borde, y la ola violeta en su frente.
		BarridoAire.brillo(capa, c, r * (0.3 + 0.95 * abre), Color(MALDITO_OSCURO, 0.62 * apaga))
		if abre < 1.0:
			_ma.formas_aire._anillo(capa, c, r * (1.0 - pow(1.0 - abre, 2.0)), 4.5, Color(MALDITO, 0.85 * (1.0 - abre * 0.4)))
		elif apaga > 0.0:
			_ma.formas_aire._anillo(capa, c, r, 2.5, Color(MALDITO, 0.45 * apaga))
		return
	if capa == _ma._delante:
		if tr < 0.0:
			# LA BOLA DE MALDICION bajando: un nucleo oscuro con bocanadas de humo violeta que se quedan atras.
			var alto: float = ALTO_MALDICION * (1.0 - cae * cae)
			var p: Vector2 = c + Mod._alto(alto)
			for j in 4:
				var q: float = float(j + 1) * 0.08
				var pj: Vector2 = c + Mod._alto(ALTO_MALDICION * (1.0 - pow(maxf(0.0, cae - q), 2.0))) + Vector2(sin(_ma._t * 9.0 + float(j)) * 2.5, 0.0)
				BarridoAire.brillo(capa, pj, 6.0 - float(j), Color(MALDITO_OSCURO, 0.5 - 0.1 * float(j)))
			BarridoAire.brillo(capa, p, 8.0, Color(MALDITO_OSCURO, 0.9))
			return
		# LA NIEBLA que sale rodando hacia fuera y se deshace.
		for h in _ma._humos:
			var k: float = tr / float(h["vida"])
			if k < 0.0 or k >= 1.0:
				continue
			var d: float = r * float(h["d"]) * (1.0 - pow(1.0 - minf(1.0, k * 1.6), 2.0))
			var pm: Vector2 = c + Vector2(cos(float(h["a"])), sin(float(h["a"]))) * d + Mod._alto(3.0 + 8.0 * k)
			BarridoAire.brillo(capa, pm, float(h["r"]) * (0.8 + 0.6 * k), Color(MALDITO_OSCURO, 0.55 * sin(k * PI)))
		return
	if capa == _ma._brillo:
		if tr < 0.0:
			var p2: Vector2 = c + Mod._alto(ALTO_MALDICION * (1.0 - cae * cae))
			BarridoAire.brillo(capa, p2, 12.0, Color(MALDITO, 0.45))
			BarridoAire.brillo(capa, p2, 3.5, Color(0.95, 0.8, 1.0, 0.9))
			return
		# EL REVENTON: destello violeta y un fogonazo corto.
		if tr < 0.22:
			BarridoAire.brillo(capa, c + Mod._alto(4.0), r * 0.8 * (1.0 - tr / 0.22), Color(MALDITO, 0.5 * (1.0 - tr / 0.22)))
			BarridoAire.destello(capa, c + Mod._alto(5.0), 18.0 * (1.0 - tr / 0.22 * 0.5), Color(0.95, 0.8, 1.0, 1.0 - tr / 0.22), 0.5)


# ------------------------------------------------------------
#  LA ONDA DE FUERZA: la Fortaleza sale de ti
# ------------------------------------------------------------
func _onda_fuerza(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var c: Vector2 = _ma.forma.centro
	var r: float = maxf(_ma.forma.radio, 8.0)
	var pecho: Vector2 = c + Mod._alto(ALTO_PECHO)
	var tr: float = _ma._t - Mod.T_CARGA
	var abre: float = clampf(tr / Mod.T_ONDA_FUERZA, 0.0, 1.0)
	if capa == _ma._suelo:
		if tr < 0.0:
			BarridoAire.brillo(capa, c, 14.0 * (_ma._t / Mod.T_CARGA), Color(FUERZA, 0.3 * (_ma._t / Mod.T_CARGA)))
			return
		# LA ONDA: un anillo rojo que corre por el suelo hasta el borde, con un velo detras que se apaga.
		var apaga: float = 1.0 - clampf((tr - Mod.T_ONDA_FUERZA) / 0.5, 0.0, 1.0)
		BarridoAire.brillo(capa, c, r * (0.3 + 0.8 * abre), Color(FUERZA, 0.18 * apaga))
		if abre < 1.0:
			_ma.formas_aire._anillo(capa, c, 6.0 + (r - 6.0) * (1.0 - pow(1.0 - abre, 2.0)), 5.0, Color(FUERZA, 0.85 * (1.0 - abre * 0.5)))
		# Polvo que levanta al pasar.
		for h in _ma._humos:
			var k: float = (tr - abre * 0.0) / float(h["vida"])
			if k < 0.0 or k >= 1.0:
				continue
			var ph: Vector2 = c + Vector2(cos(float(h["a"])), sin(float(h["a"]))) * r * (1.0 - pow(1.0 - minf(1.0, k * 1.4), 2.0)) * 0.95
			BarridoAire.brillo(capa, ph, float(h["r"]) * (1.0 + k), Color(SueloRoto.POLVO, 0.35 * sin(k * PI)))
		return
	if capa == _ma._brillo:
		if tr < 0.0:
			# CONCENTRA EL PODER: motas rojas que vienen de alrededor hacia tu pecho, y el pecho se enciende.
			var kc: float = clampf(_ma._t / Mod.T_CARGA, 0.0, 1.0)
			for m in _ma._motas:
				var km: float = clampf((_ma._t - float(m["t0"])) / (Mod.T_CARGA - float(m["t0"])), 0.0, 1.0)
				var desde: Vector2 = pecho + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * float(m["d"])
				var pm: Vector2 = desde.lerp(pecho, km * km)
				BarridoAire.cometa(capa, desde.lerp(pecho, maxf(0.0, km * km - 0.15)), pm, float(m["tam"]) * 1.4, Color(FUERZA, 0.8))
			BarridoAire.brillo(capa, pecho, 6.0 + 8.0 * kc, Color(FUERZA, 0.4 * kc))
			return
		# EL FOGONAZO al soltarla.
		if tr < 0.25:
			BarridoAire.brillo(capa, pecho, 22.0 * (1.0 - tr / 0.25), Color(FUERZA_CLARA, 0.5 * (1.0 - tr / 0.25)))
			BarridoAire.destello(capa, pecho, 18.0 * (1.0 - tr / 0.25 * 0.5), Color(FUERZA_CLARA, 1.0 - tr / 0.25), 0.2)


# ------------------------------------------------------------
#  LAS LOSAS del Mar de brasas
# ------------------------------------------------------------
# Punto local de la franja (x a lo largo en px, y a lo ancho en px desde el eje) a mundo.
func _en_losa(q: Vector2) -> Vector2:
	return _ma._o + _ma._dir * q.x + _ma._lat * q.y


# Las losas: celdas de Voronoi de unas semillas repartidas por la franja, recortadas por su contorno (un
# rectangulo con las esquinas muy achaflanadas, sin cortes rectos en las puntas) y encogidas 'HUECO' px hacia
# su centro: ese hueco es la grieta. [{pts (locales), cen, u (a que fraccion del largo), r, tono}]
const HUECO_LOSA := 2.0

func _losas_de_la_franja() -> Array:
	var w: float = _ma._largo
	var h: float = _ma._ancho * 0.47
	var nx: int = int(clampf(w / 20.0, 5.0, 10.0))
	var celda: float = w / float(nx)
	var ny: int = 3
	# El contorno de la franja: una CAPSULA (puntas redondas). Las semillas de dentro dan losas; las de un anillo
	# por FUERA son suelo que no se rompe: sus celdas se tiran, y asi el borde lo forman los cantos quebrados de las
	# losas (26/09: "los cortes no son muy rectos?").
	var r_cap: float = minf(h, w * 0.5)
	var dentro: Array = []
	for i in nx:
		for j in ny:
			var q := Vector2((float(i) + 0.5 + _ma._rng.randf_range(-0.35, 0.35)) / float(nx) * w,
				((float(j) + 0.5 + _ma._rng.randf_range(-0.3, 0.3)) / float(ny) - 0.5) * 2.0 * h * 0.9)
			if _dist_capsula(q, w, r_cap) < -1.0:
				dentro.append(q)
	var fuera: Array = []
	var perimetro: int = int((2.0 * (w - 2.0 * r_cap) + TAU * r_cap) / (celda * 0.8)) + 4
	for k in perimetro:
		var q2: Vector2 = _en_capsula(float(k) / float(perimetro) + _ma._rng.randf_range(-0.02, 0.02), w, r_cap)
		var nrm: Vector2 = _normal_capsula(q2, w, r_cap)
		fuera.append(q2 + nrm * celda * _ma._rng.randf_range(0.35, 0.75))
	var caja: Array = [Vector2(-celda * 2.0, -h - celda * 2.0), Vector2(w + celda * 2.0, -h - celda * 2.0),
		Vector2(w + celda * 2.0, h + celda * 2.0), Vector2(-celda * 2.0, h + celda * 2.0)]
	var todas: Array = dentro + fuera
	var out: Array = []
	for a in dentro.size():
		var poly: Array = caja.duplicate()
		for b in todas.size():
			if a == b:
				continue
			poly = _recorta_mitad(poly, todas[a], todas[b])
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		var cen := Vector2.ZERO
		for q in poly:
			cen += q
		cen /= float(poly.size())
		var enc: Array = []
		var r: float = 0.0
		for q in poly:
			var d: Vector2 = (q as Vector2) - cen
			var l: float = d.length()
			enc.append(cen + d * maxf(0.0, 1.0 - HUECO_LOSA / maxf(l, 0.01)))
			r = maxf(r, l)
		out.append({"pts": enc, "cen": cen, "u": clampf(cen.x / maxf(w, 1.0), 0.0, 1.0), "r": r,
			"tono": _ma._rng.randf_range(-0.03, 0.04)})
	return out


# La capsula de largo 'w' (de x=0 a x=w) y radio 'r' en las puntas: distancia con signo (negativo = dentro),
# un punto de su contorno por fraccion del perimetro, y la normal hacia fuera.
static func _dist_capsula(q: Vector2, w: float, r: float) -> float:
	var x: float = clampf(q.x, r, w - r)
	return q.distance_to(Vector2(x, 0.0)) - r


static func _en_capsula(f: float, w: float, r: float) -> Vector2:
	var recto: float = maxf(w - 2.0 * r, 0.0)
	var total: float = 2.0 * recto + TAU * r
	var d: float = fposmod(f, 1.0) * total
	if d < recto:
		return Vector2(r + d, -r)
	d -= recto
	if d < PI * r:
		var a: float = -PI * 0.5 + d / r
		return Vector2(w - r, 0.0) + Vector2(cos(a), sin(a)) * r
	d -= PI * r
	if d < recto:
		return Vector2(w - r - d, r)
	d -= recto
	var a2: float = PI * 0.5 + d / r
	return Vector2(r, 0.0) + Vector2(cos(a2), sin(a2)) * r


static func _normal_capsula(q: Vector2, w: float, r: float) -> Vector2:
	var x: float = clampf(q.x, r, w - r)
	var d: Vector2 = q - Vector2(x, 0.0)
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.UP


# Sutherland-Hodgman contra UN semiplano: se queda con lo que esta mas cerca de 'a' que de 'b'.
static func _recorta_mitad(poly: Array, a: Vector2, b: Vector2) -> Array:
	var out: Array = []
	var m: Vector2 = (a + b) * 0.5
	var nrm: Vector2 = b - a
	var n: int = poly.size()
	for i in n:
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % n]
		var dp: float = (p - m).dot(nrm)
		var dq: float = (q - m).dot(nrm)
		if dp <= 0.0:
			out.append(p)
		if (dp < 0.0 and dq > 0.0) or (dp > 0.0 and dq < 0.0):
			out.append(p + (q - p) * (dp / (dp - dq)))
	return out
