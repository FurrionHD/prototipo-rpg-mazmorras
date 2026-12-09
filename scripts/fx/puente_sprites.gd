# ============================================================
# EL PUENTE NATURAL SOBRE EL ARROYO (07/12; el jefe: "los puentes no parecen puentes, no tienen profundidad"; "que tenga unos
# cuantos bloques de ancho"). Un ARCO DE ROCA: el tablero (se pisa) apoyado en dos estribos en las orillas, la CARA de piedra
# con su canto y, debajo, el HUECO oscuro por donde el agua sigue pasando; y su SOMBRA sobre el agua. Se dibuja como las
# escaleras (escalera_sprites: cajas en el mundo x, y, z proyectadas con la camara del juego y un z-buffer), en PIXEL GORDO:
# una unidad del dibujo = GRANO px del mundo (la mazmorra va a x2, terreno_grueso.gd).
#   "v": el arroyo corre de arriba a abajo; el puente lo cruza de lado (se le ve la CARA del arco).
#   "h": el arroyo corre de lado; el puente lo cruza de arriba a abajo (se le ve el lomo y la rampa de la orilla de abajo).
# Sin class_name: se usa por preload. (Primera version: para la lamina.)
# ============================================================
extends RefCounted

const ES := preload("res://scripts/fx/escalera_sprites.gd")
const GRANO := 2
const ALTO := 17.0       # lo que se levanta el tablero sobre el agua (unidades)
const LOSA := 4.0        # grueso del tablero en la clave del arco
const ESTRIBO := 7.0     # lo que entra en cada orilla
const ROTO := 1.6        # lo que muerde el ruido los bordes del tablero (roca natural, no una tabla)
const NEGRO := Color(0.02, 0.02, 0.03)


static func _lienzo(w: int, h: int) -> Dictionary:
	var d := PackedByteArray()
	d.resize(w * h * 4)
	var z: Array = []
	z.resize(w * h)
	z.fill(-1e9)
	return {"t": Vector2i(w, h), "d": d, "z": z}


static func _ruido(x: float, s: int) -> float:
	return ES._rnd(int(floor(x / 2.0)), s, 31)


# El color de la roca: 'v' 0..1 sobre la rampa de muro del tramo (5 tonos).
static func _tono(rampa: Array, v: float) -> Color:
	return rampa[clampi(int(v * 5.0), 0, 4)]


# Devuelve {"img": Image (ya a escala del mundo), "origen": Vector2 = donde cae en la imagen el CENTRO del cruce (px)}.
# 'agua_px': lo ancho que es el agua alli; 'carril_px': lo ancho que es el puente (por donde se pasa).
# (07/12, el jefe: "parecen puentes guarros de hormigon; que parezcan el SUELO que ya tenemos pero ELEVADO") El lomo se pinta
# con el suelo de verdad: 'suelo' recibe (dx, dy) en px respecto al centro del cruce y devuelve el color del suelo que hay
# ahi en el mundo (de su baldosa del atlas). La cara, como la cara de los muros.
static var _suelo: Callable
static var _centro_u := Vector2.ZERO


static func _lomo(cx: float, cy: float, alza_u: float) -> Color:
	# (el lomo esta levantado: el suelo que se ve ahi es el de su sitio en el mundo, 'alza_u' mas al sur en pantalla)
	return _suelo.call((cx - _centro_u.x) * float(GRANO), (cy + alza_u - _centro_u.y) * float(GRANO))


static func imagen(orient: String, agua_px: float, carril_px: float, rampa: Array, suelo: Callable, estilo: String = "", semilla: int = 0,
		rumbo: Vector2 = Vector2.ZERO, es_agua: Callable = Callable()) -> Dictionary:
	_suelo = suelo
	if estilo == "piedras" or orient == "h":
		# (08/12) LAS PASADERAS en cualquier angulo: cruzan el agua de lado a lado, perpendiculares a la corriente 'rumbo'
		var corre: Vector2 = rumbo.normalized() if rumbo.length() > 0.01 else (Vector2.DOWN if orient == "v" else Vector2.RIGHT)
		return _pasaderas_giradas(agua_px / float(GRANO), carril_px / float(GRANO), rampa, semilla, corre, es_agua)
	var aw: float = agua_px / float(GRANO)
	var lw: float = carril_px / float(GRANO)
	var tramo: float = aw + 2.0 * ESTRIBO        # lo que mide el puente de orilla a orilla
	var alza: float = ALTO * ES.SEN45 + 3.0      # lo que sube el dibujo por la altura
	var l: Dictionary
	var origen: Vector2
	if orient == "v":
		_centro_u = Vector2(tramo * 0.5 + 1.0, alza + lw * 0.5)
		l = _lienzo(int(tramo) + 2, int(lw + alza + 8.0))
		if estilo == "piedras":
			_pasaderas(l, aw, lw, alza, rampa, true, semilla)
		else:
			_v(l, aw, lw, alza, rampa)
		origen = Vector2(tramo * 0.5 + 1.0, alza + lw * 0.5)
		if estilo != "piedras":
			# (07/12, para el juego) el TABLERO del arco cae justo encima de las celdas por las que se pasa: los muñecos andan
			# por encima, a ras; la cara del arco cuelga por delante, sobre el agua (que no se pisa).
			origen.y -= ALTO * ES.SEN45
	else:
		_centro_u = Vector2(lw * 0.5 + 4.0, alza + tramo * 0.5)
		l = _lienzo(int(lw) + 8, int(tramo + alza + 4.0))
		# (07/12, el jefe: "prueba con las piedras") donde el arroyo va de lado, PASADERAS en vez de puente
		_pasaderas(l, aw, lw, alza, rampa, false, semilla)
		origen = Vector2(lw * 0.5 + 4.0, alza + tramo * 0.5)
	if orient == "v" and estilo != "piedras":
		_piedras(l, orient, aw, lw, alza, rampa)
		_contorno(l)   # (el de lado va a ras: sin contorno ni piedras, se funde con la orilla)
	var t: Vector2i = l["t"]
	var img := Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBA8, l["d"])
	img.resize(t.x * GRANO, t.y * GRANO, Image.INTERPOLATE_NEAREST)
	return {"img": img, "origen": origen * float(GRANO)}


# La altura del tablero y la de su panza en el punto 'u' del cruce (0 = una punta, 1 = la otra).
static func _perfil(u: float, aw: float, tramo: float) -> Vector2:
	var x: float = u * tramo
	var arriba: float
	if x < ESTRIBO:
		arriba = ALTO * pow(x / ESTRIBO, 0.55)             # la rampa de la orilla
	elif x > tramo - ESTRIBO:
		arriba = ALTO * pow((tramo - x) / ESTRIBO, 0.55)
	else:
		var c: float = (x - tramo * 0.5) / (aw * 0.5)
		arriba = ALTO + 1.0 * (1.0 - c * c)              # un pelin abombado en el centro
	# (07/12, el jefe: "lo veo muy curvado") el arco, PLANO por arriba y bajando justo en la orilla (sin escalon en los pies)
	var k: float = (x - tramo * 0.5) / (aw * 0.5)
	var panza: float = (ALTO - LOSA) * sqrt(maxf(0.0, 1.0 - pow(absf(k), 4.0)))
	return Vector2(arriba, minf(panza, arriba - 1.0))


# --- EL ARROYO DE ARRIBA A ABAJO: el puente va de lado; la camara ve la CARA del arco ---
static func _v(l: Dictionary, aw: float, lw: float, alza: float, rampa: Array) -> void:
	var tramo: float = aw + 2.0 * ESTRIBO
	var y_n: float = alza
	var x: float = 0.0
	while x < tramo:
		var u: float = x / tramo
		var p: Vector2 = _perfil(u, aw, tramo)
		var y0: float = y_n + _ruido(x, 1) * ROTO
		var y1: float = y_n + lw - _ruido(x, 2) * ROTO
		var sobre_agua: bool = x >= ESTRIBO and x < tramo - ESTRIBO
		var zb: float = p.y if sobre_agua else 0.0
		var xx: float = x
		ES._caja(l, x + 1.0, x + 1.5, y0, y1, zb, p.x, func(cx: float, cv: float, cara: String) -> Color:
			if cara == "arriba":
				# El lomo: piedra con vetas; el filo de arriba (norte) mas claro, el de delante mas oscuro.
				var borde_n: bool = cv < y0 + 1.0
				var borde_s: bool = cv > y1 - 1.5
				var col: Color = _lomo(cx, cv, (ALTO - p.x) * ES.SEN45)
				if borde_n:
					return col.lightened(0.22)
				if borde_s:
					return col.darkened(0.35)
				return col
			# La cara: mas oscura hacia abajo; el canto de la panza, negro.
			if cv < zb + 1.0 and sobre_agua:
				return NEGRO
			var t: float = clampf((cv - zb) / maxf(1.0, p.x - zb), 0.0, 1.0)
			var v: float = 0.15 + t * 0.55 + ES._rnd(int(xx) / 2, int(cv), 9) * 0.1
			if fposmod(cv, 4.0) < 0.5:
				v -= 0.18   # las vetas de la roca, como en la cara de los muros
			return _tono(rampa, v))
		# El HUECO bajo el arco: oscuro, se ve el agua meterse en la sombra.
		if sobre_agua:
			var h: float = 0.0
			while h < zb:
				var a: float = 0.92 - 0.3 * (h / maxf(1.0, zb))
				ES._pon(l, x + 1.0, y1 - 0.02, h, Color(0.0, 0.01, 0.02, a))
				h += 0.5
			# La SOMBRA en el agua, delante del puente.
			var s: float = 0.0
			while s < 7.0:
				ES._pon(l, x + 1.0, y1 + s + 0.3, 0.0, Color(0.0, 0.01, 0.03, 0.6 * (1.0 - s / 7.0)))
				s += 0.5
		x += 0.5


# --- EL ARROYO DE LADO (07/12, tercera vuelta con el jefe; lo que hacen los juegos con esta camara): el arco no se puede ver,
# asi que el tablero va A RAS (es el mismo suelo que cruza el agua, unido sin costura a las orillas) y lo que dice que esta
# por encima del agua es: el CANTO grueso de los lados (claro a la luz, oscuro al otro lado), la ESPUMA donde la corriente
# choca (entra por la izquierda), la SOMBRA donde sale y las piedras de las esquinas.
const CANTO := 4.5

static func _h(l: Dictionary, aw: float, lw: float, alza: float, rampa: Array) -> void:
	var x0: float = 4.0
	var y: float = ESTRIBO - 1.0
	while y < ESTRIBO + aw + 1.0:
		var yy: float = alza + y
		var xa: float = x0 + _ruido(y, 3) * ROTO
		var xb: float = x0 + lw - _ruido(y, 4) * ROTO
		var x: float = xa
		while x < xb:
			var col: Color = _lomo(x, yy, 0.0)
			if x < xa + CANTO:
				col = _tono(rampa, 0.95 - (x - xa) / CANTO * 0.35)         # el canto a la luz
			elif x > xb - CANTO:
				col = NEGRO.lerp(_tono(rampa, 0.1), (xb - x) / CANTO)     # el canto en sombra
			ES._pon(l, x, yy, 0.0, col)
			x += 0.5
		ES._pon(l, xa - 0.5, yy, 0.0, NEGRO)
		ES._pon(l, xb, yy, 0.0, NEGRO)
		var sobre_agua: bool = y >= ESTRIBO and y < ESTRIBO + aw
		if sobre_agua:
			var s: float = 0.5
			while s < 9.0:
				ES._pon(l, xb + s, yy, -0.1, Color(0.0, 0.01, 0.03, 0.65 * (1.0 - s / 9.0)))
				s += 0.5
			for k in 3:
				if ES._rnd(int(y * 2.0), k, 41) > 0.45:
					ES._pon(l, xa - 1.5 - float(k) * 1.2, yy, -0.1, Color(0.85, 0.93, 1.0, 0.9 - float(k) * 0.25))
				if ES._rnd(int(y * 2.0), k, 43) > 0.6:
					ES._pon(l, xb + 3.0 + float(k) * 2.0, yy, -0.1, Color(0.0, 0.02, 0.05, 0.5))
		y += 0.5


# Piedras sueltas donde los estribos se apoyan en la orilla (que se lea que el arco SALE de la roca del suelo).
static func _piedras(l: Dictionary, orient: String, aw: float, lw: float, alza: float, rampa: Array) -> void:
	var tramo: float = aw + 2.0 * ESTRIBO
	for k in 6:
		var a: float = ES._rnd(k, 1, 77)
		var b: float = ES._rnd(k, 2, 77)
		var r: float = 1.5 + ES._rnd(k, 3, 77) * 1.5
		var punta: float = (0.5 + a * 3.0) if k % 2 == 0 else (tramo - 0.5 - a * 3.0)
		var lado: float = -1.0 - b * 2.0 if k < 4 else lw + 0.5 + b * 2.0
		var px: float
		var py: float
		if orient == "v":
			px = 1.0 + punta
			py = alza + lado
		else:
			px = 4.0 + lado
			py = alza + punta
		ES._caja(l, px - r, px + r, py - r * 0.7, py + r * 0.7, 0.0, r * 1.2, func(cx: float, cv: float, cara: String) -> Color:
			return _tono(rampa, (0.45 if cara == "arriba" else 0.1) + ES._rnd(int(cx), int(cv), 13) * 0.15))


# Contorno negro de 1 pixel (del dibujo) alrededor de lo macizo, como la roca y los bichos: sin el, el puente se funde.
static func _contorno(l: Dictionary) -> void:
	var t: Vector2i = l["t"]
	var d: PackedByteArray = l["d"]
	var solido := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < t.x and y < t.y and d[(y * t.x + x) * 4 + 3] > 230
	var poner: Array = []
	for y in t.y:
		for x in t.x:
			if solido.call(x, y):
				continue
			# (07/12, el jefe: "las lineas de los lados me sobran, quiero que este conectado") solo arriba y abajo
			if solido.call(x, y + 1) or solido.call(x, y - 1):
				poner.append(Vector2i(x, y))
	for p in poner:
		var i: int = (p.y * t.x + p.x) * 4
		d[i] = 5
		d[i + 1] = 5
		d[i + 2] = 8
		d[i + 3] = 255
	l["d"] = d


# --- LAS PASADERAS (07/12): piedras grandes y planas que asoman del agua de orilla a orilla, en zigzag a lo ancho del paso.
# Cada una: borde irregular, lomo de roca con el filo de arriba-izquierda a la luz, su cara de delante (la altura) en sombra,
# un cerco mojado donde toca el agua, espuma por donde llega la corriente (izquierda) y onditas por donde se va.
const PIEDRA_R := 5.0        # radio de una piedra (unidades: 10 px) (07/12, el jefe: "mas pequeñas")
const PIEDRA_ALTO := 3.0     # lo que asoma del agua
const PIEDRA_PASO := 4.5     # de una piedra a la siguiente (07/12: "si son mas pequeñas hay que poner mas")

static func _pasaderas(l: Dictionary, aw: float, lw: float, alza: float, rampa: Array, baja: bool, semilla: int) -> void:
	# (07/12, el jefe: "¿por que siempre tienen esta forma?") Antes iban con un patron fijo (izquierda, centro, derecha...) que
	# al avanzar dibujaba una DIAGONAL, y con el mismo azar en todos los cruces: todos iguales y torcidos. Ahora se reparten AL
	# AZAR por el hueco del cruce sin pisarse (cada cruce con su semilla, la de su sitio).
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var x0: float = 4.0
	var r_max: float = minf(PIEDRA_R, aw * 0.3)
	var objetivo: int = maxi(3, int(aw * lw / (PIEDRA_PASO * PIEDRA_PASO * 4.5)))
	var piedras: Array = []
	for _intento in 400:
		if piedras.size() >= objetivo:
			break
		var r: float = r_max * rng.randf_range(0.75, 1.15)
		var a_lo_largo: float = ESTRIBO + rng.randf_range(r * 0.4, aw - r * 0.4)
		var de_lado: float = rng.randf_range(lw * 0.14, lw * 0.86)
		var cx: float = (1.0 + a_lo_largo) if baja else (x0 + de_lado)
		var cy: float = (alza + de_lado) if baja else (alza + a_lo_largo)
		var cabe: bool = true
		for o in piedras:
			if Vector2(cx - o[0], (cy - o[1]) * 1.25).length() < (r + float(o[2])) * 0.92:
				cabe = false
				break
		if cabe:
			piedras.append([cx, cy, r, rng.randi_range(0, 9999)])
	piedras.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
	# Primero lo del agua (cerco, espuma, ondas), luego las piedras encima (el z-buffer pone cada cosa en su sitio).
	var corre: Vector2 = Vector2.DOWN if baja else Vector2.RIGHT
	for pd in piedras:
		_agua_de_piedra(l, pd[0], pd[1], pd[2], int(pd[3]), corre)
	for pd in piedras:
		_piedra(l, pd[0], pd[1], pd[2], int(pd[3]), rampa)


# El borde de la piedra en el angulo 'a': un circulo mordido por el ruido (que no salgan todas redondas).
static func _radio(r: float, a: float, s: int) -> float:
	var k: int = int(floor((a + PI) / TAU * 10.0))
	var f: float = (a + PI) / TAU * 10.0 - float(k)
	var v: float = lerpf(ES._rnd(k, s, 71), ES._rnd((k + 1) % 10, s, 71), f)
	return r * (0.82 + v * 0.3)


static func _piedra(l: Dictionary, cx: float, cy: float, r: float, s: int, rampa: Array) -> void:
	var y: float = cy - r * 1.4
	while y < cy + r * 1.4:
		var x: float = cx - r * 1.4
		while x < cx + r * 1.4:
			var d := Vector2(x - cx, (y - cy) * 1.25)    # algo achatada: vista desde arriba en angulo
			var a: float = d.angle()
			var rr: float = _radio(r, a, s)
			if d.length() <= rr:
				# EL LOMO: claro hacia arriba-izquierda (la luz), oscuro hacia abajo-derecha; el filo de la luz, mas claro.
				var luz: float = clampf(-(d.x + d.y) / (rr * 1.6), -1.0, 1.0)
				var v: float = 0.42 + luz * 0.2 + ES._rnd(int(x), int(y), 67) * 0.12
				if d.length() > rr - 1.2 and luz > 0.1:
					v = 0.92
				ES._pon(l, x, y, PIEDRA_ALTO, _tono(rampa, v))
				# LA CARA DE DELANTE: la mitad de abajo del borde baja hasta el agua.
				if d.y > 0.0 and d.length() > rr - 1.0:
					var h: float = 0.0
					while h < PIEDRA_ALTO:
						var vf: float = 0.08 + (h / PIEDRA_ALTO) * 0.18
						ES._pon(l, x, y + 0.3, h, _tono(rampa, vf) if h > 0.6 else NEGRO)
						h += 0.5
			x += 0.5
		y += 0.5


static func _agua_de_piedra(l: Dictionary, cx: float, cy: float, r: float, s: int, corre: Vector2) -> void:
	var y: float = cy - r * 1.8
	while y < cy + r * 1.8:
		var x: float = cx - r * 2.2
		while x < cx + r * 2.6:
			var d := Vector2(x - cx, (y - cy) * 1.25)
			var rr: float = _radio(r, d.angle(), s)
			var fuera: float = d.length() - rr
			if fuera > 0.0 and fuera < 1.5:
				ES._pon(l, x, y + PIEDRA_ALTO * 0.7071, -0.2, Color(0.0, 0.02, 0.05, 0.55))   # el cerco mojado
			elif fuera >= 1.5 and fuera < 3.5 and d.dot(corre) < -rr * 0.3 and ES._rnd(int(x), int(y), 73) > 0.55:
				ES._pon(l, x, y + PIEDRA_ALTO * 0.7071, -0.2, Color(0.85, 0.93, 1.0, 0.85))  # la espuma
			elif fuera >= 2.0 and fuera < 5.0 and d.dot(corre) > rr * 0.4 and ES._rnd(int(x), int(y), 79) > 0.7:
				ES._pon(l, x, y + PIEDRA_ALTO * 0.7071, -0.2, Color(0.0, 0.02, 0.05, 0.4))   # las onditas
			x += 0.5
		y += 0.5


# Las pasaderas en un lienzo cuadrado: piedras al azar (sin pisarse) en una franja que CRUZA el agua (perpendicular a 'corre')
# de 'aw' de largo y 'lw' de ancho, centrada. Devuelve como imagen().
static func _pasaderas_giradas(aw: float, lw: float, rampa: Array, semilla: int, corre: Vector2,
		es_agua: Callable = Callable()) -> Dictionary:
	var lado: int = int(aw + lw + 2.0 * ESTRIBO) + 12
	var l: Dictionary = _lienzo(lado, lado)
	var c := Vector2(float(lado) * 0.5, float(lado) * 0.5)
	var cruza := Vector2(-corre.y, corre.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var r_max: float = minf(PIEDRA_R, aw * 0.3)
	var objetivo: int = maxi(3, int(aw * lw / (PIEDRA_PASO * PIEDRA_PASO * 4.5)))
	var piedras: Array = []
	for _intento in 400:
		if piedras.size() >= objetivo:
			break
		var r: float = r_max * rng.randf_range(0.75, 1.15)
		var u: float = rng.randf_range(-aw * 0.5 + r * 0.4, aw * 0.5 - r * 0.4)
		var w: float = rng.randf_range(-lw * 0.36, lw * 0.36)
		var p: Vector2 = c + cruza * u + corre * w
		# (08/12, el jefe: "todo eso sobra": media pasadera caia sobre la hierba) solo piedras con el centro SOBRE EL AGUA
		if es_agua.is_valid() and not es_agua.call((p - c) * float(GRANO)):
			continue
		var cabe: bool = true
		for o in piedras:
			if Vector2(p.x - o[0], (p.y - o[1]) * 1.25).length() < (r + float(o[2])) * 0.92:
				cabe = false
				break
		if cabe:
			piedras.append([p.x, p.y, r, rng.randi_range(0, 9999)])
	piedras.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
	for pd in piedras:
		_agua_de_piedra(l, pd[0], pd[1], pd[2], int(pd[3]), corre)
	for pd in piedras:
		_piedra(l, pd[0], pd[1], pd[2], int(pd[3]), rampa)
	var t: Vector2i = l["t"]
	var img := Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBA8, l["d"])
	img.resize(t.x * GRANO, t.y * GRANO, Image.INTERPOLATE_NEAREST)
	return {"img": img, "origen": c * float(GRANO)}
