# ============================================================
# PIELES Y UTENSILIOS: piel, patas, libro, mochila, tronco y las herramientas (mango, pico, hacha, hoz, caña, cuchillo)
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# LA PIEL EN BRUTO: el pellejo abierto de SU bicho, visto desde arriba, con la cabeza arriba (la hoja
# de referencia del jefe). Cada una se reconoce por lo que tenia el animal: la cola rosa de la rata,
# las cerdas del jabali, las ocho patas de la araña... El color es el del .tres de la piel.
static func _piel(bicho: String) -> Array:
	var out: Array = []
	match bicho:
		"rata", "rey_rata":
			var rey: bool = bicho == "rey_rata"
			var k: float = 1.15 if rey else 1.0
			# la cola rosa, larga y enroscada, y las orejas: es lo que dice "rata" de un vistazo
			out.append(_TFormasBasicas._tira("P", [0.50, 0.74, 0.54, 0.86, 0.66, 0.92, 0.80, 0.86, 0.84, 0.76], 0.07 * k, 0.02))
			out.append(_TFormasBasicas._elipse("p", 0.40, 0.14, 0.06 * k, 0.06 * k, 10))
			out.append(_TFormasBasicas._elipse("p", 0.60, 0.14, 0.06 * k, 0.06 * k, 10))
			out.append_array(_patas4(0.5, 0.46, 0.14 * k, 0.24 * k, 0.12, "b"))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.46, 0.17 * k, 0.28 * k, 22))
			out.append(_TFormasBasicas._pol("b", [0.42, 0.22, 0.50, 0.08, 0.58, 0.22]))
			out.append({"p": _TFormasBasicas._elipse("l", 0.47, 0.44, 0.08 * k, 0.18 * k, 14)["p"], "t": "l", "dentro": true})
			out.append(_TFormasBasicas._lin("s", [0.40, 0.40, 0.42, 0.48]))
			out.append(_TFormasBasicas._lin("s", [0.58, 0.52, 0.60, 0.60]))
			if rey:
				# EL REY: mas grande, rasgado y con cicatrices -- ha vivido mucho mas que una rata
				out.append(_TFormasBasicas._pol(".", [0.66, 0.36, 0.72, 0.40, 0.66, 0.44]))
				out.append(_TFormasBasicas._lin("d", [0.38, 0.56, 0.46, 0.64]))
				out.append(_TFormasBasicas._lin("d", [0.54, 0.30, 0.62, 0.36]))
				out.append({"p": _TFormasBasicas._elipse("d", 0.5, 0.46, 0.04, 0.24, 10)["p"], "t": "d", "dentro": true})
		"jabali":
			# ANCHO Y CORTO, con la CRESTA de cerdas oscuras por el lomo y las pezuñas en las patas
			out.append_array(_patas4(0.5, 0.50, 0.22, 0.24, 0.11, "s"))
			for pz in [[0.22, 0.26], [0.78, 0.26], [0.22, 0.76], [0.78, 0.76]]:
				out.append(_TFormasBasicas._elipse("d", pz[0], pz[1], 0.035, 0.035, 8))
			out.append(_TFormasBasicas._tira("s", [0.50, 0.78, 0.54, 0.86, 0.50, 0.90], 0.04, 0.02))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.50, 0.26, 0.28, 24))
			out.append(_TFormasBasicas._pol("b", [0.40, 0.26, 0.44, 0.10, 0.50, 0.16, 0.56, 0.10, 0.60, 0.26]))
			out.append({"p": _TFormasBasicas._elipse("l", 0.44, 0.48, 0.12, 0.18, 14)["p"], "t": "l", "dentro": true})
			out.append(_TFormasBasicas._pol("d", [0.47, 0.18, 0.53, 0.18, 0.56, 0.30, 0.52, 0.42, 0.56, 0.56, 0.52, 0.70,
				0.50, 0.78, 0.48, 0.70, 0.44, 0.56, 0.48, 0.42, 0.44, 0.30]))
			for i in 5:
				var y: float = 0.30 + 0.09 * float(i)
				out.append(_TFormasBasicas._lin("s", [0.36, y, 0.42, y + 0.03]))
				out.append(_TFormasBasicas._lin("s", [0.64, y, 0.58, y + 0.03]))
		"acechador":
			# ESBELTO y MOTEADO, con las patas largas y una cola larguisima: un felino, lo contrario del jabali
			out.append(_TFormasBasicas._tira("s", [0.52, 0.80, 0.58, 0.90, 0.72, 0.94, 0.86, 0.88, 0.90, 0.78], 0.06, 0.03))
			out.append_array(_patas4(0.5, 0.48, 0.13, 0.24, 0.07, "b", 1.5))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.48, 0.15, 0.32, 22))
			out.append(_TFormasBasicas._pol("b", [0.40, 0.18, 0.44, 0.08, 0.50, 0.12, 0.56, 0.08, 0.60, 0.18]))
			out.append({"p": _TFormasBasicas._elipse("s", 0.56, 0.52, 0.06, 0.26, 12)["p"], "t": "s", "dentro": true})
			for m in [[0.46, 0.30], [0.54, 0.40], [0.44, 0.50], [0.56, 0.60], [0.48, 0.70], [0.42, 0.40],
					[0.58, 0.28]]:
				var e: Dictionary = _TFormasBasicas._elipse("d", m[0], m[1], 0.03, 0.025, 8)
				e["dentro"] = true
				out.append(e)
		"chupasimas":
			# PIEL DE SANGUIJUELA: sin patas, larga como una babosa, anillada y brillante, con una ventosa
			# en cada punta.
			out.append(_TFormasBasicas._pol("b", [0.40, 0.12, 0.60, 0.12, 0.66, 0.30, 0.68, 0.50, 0.66, 0.70, 0.60, 0.88,
				0.40, 0.88, 0.34, 0.70, 0.32, 0.50, 0.34, 0.30]))
			out.append({"p": _TFormasBasicas.P([0.40, 0.12, 0.48, 0.12, 0.42, 0.30, 0.40, 0.50, 0.42, 0.70, 0.46, 0.88,
				0.40, 0.88, 0.34, 0.70, 0.32, 0.50, 0.34, 0.30]), "t": "l", "dentro": true})
			for i in 7:
				var y2: float = 0.20 + 0.10 * float(i)
				out.append(_TFormasBasicas._lin("d", [0.34, y2, 0.50, y2 + 0.02, 0.66, y2]))
			out.append(_TFormasBasicas._elipse("s", 0.5, 0.14, 0.07, 0.04, 10))
			out.append(_TFormasBasicas._elipse("s", 0.5, 0.86, 0.08, 0.05, 10))
			out.append(_TFormasBasicas._lin("h", [0.40, 0.24, 0.39, 0.40]))
		"arana":
			# OCHO PATAS finas y dobladas alrededor de un cuerpo redondo y peludo.
			for lado in [-1.0, 1.0]:
				for i in 4:
					var y3: float = 0.36 + 0.08 * float(i)
					var x0: float = 0.5 + lado * 0.14
					var x1: float = 0.5 + lado * 0.36
					var x2: float = 0.5 + lado * 0.44
					out.append(_TFormasBasicas._tira("d", [x0, y3, x1, y3 - 0.10 + 0.05 * float(i), x2,
						y3 + 0.06 + 0.05 * float(i)], 0.05, 0.025))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.56, 0.18, 0.22, 20))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.30, 0.10, 0.09, 14))
			out.append({"p": _TFormasBasicas._elipse("l", 0.46, 0.52, 0.08, 0.10, 12)["p"], "t": "l", "dentro": true})
			out.append(_TFormasBasicas._pol("R", [0.50, 0.50, 0.54, 0.56, 0.50, 0.66, 0.46, 0.56]))
			for m in [[0.42, 0.64], [0.58, 0.46], [0.60, 0.62]]:
				out.append(_TFormasBasicas._lin("s", [m[0], m[1], m[0] + 0.02, m[1] + 0.04]))
		"bestia":
			# PELLEJO ANCHO CON BANDAS DE PLACAS, como un armadillo: es la piel de un animal blindado.
			out.append_array(_patas4(0.5, 0.50, 0.24, 0.22, 0.12, "s"))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.50, 0.28, 0.30, 24))
			out.append(_TFormasBasicas._pol("s", [0.42, 0.24, 0.46, 0.12, 0.54, 0.12, 0.58, 0.24]))
			for i in 6:
				var y4: float = 0.28 + 0.08 * float(i)
				out.append({"p": _TFormasBasicas.P([0.20, y4, 0.80, y4, 0.80, y4 + 0.035, 0.20, y4 + 0.035]), "t": "l",
					"dentro": true})
				out.append(_TFormasBasicas._lin("d", [0.22, y4 + 0.05, 0.78, y4 + 0.05]))
		"minotauro":
			# LA PIEL DE TORO: ancha, las cuatro patas abiertas, manchas oscuras y los CUERNOS en la
			# cabeza, que es lo que la separa de cualquier otra piel grande.
			out.append_array(_patas4(0.5, 0.52, 0.22, 0.26, 0.12, "b"))
			out.append(_TFormasBasicas._tira("s", [0.50, 0.80, 0.52, 0.92], 0.04, 0.03))
			out.append(_TFormasBasicas._elipse("b", 0.5, 0.52, 0.24, 0.30, 24))
			out.append(_TFormasBasicas._pol("b", [0.40, 0.28, 0.44, 0.14, 0.56, 0.14, 0.60, 0.28]))
			out.append(_TFormasBasicas._tira("I", [0.44, 0.16, 0.34, 0.12, 0.30, 0.04], 0.05, 0.02))
			out.append(_TFormasBasicas._tira("I", [0.56, 0.16, 0.66, 0.12, 0.70, 0.04], 0.05, 0.02))
			for m in [[0.40, 0.44, 0.08], [0.60, 0.58, 0.07], [0.46, 0.70, 0.05]]:
				var e2: Dictionary = _TFormasBasicas._elipse("d", m[0], m[1], m[2], m[2] * 0.8, 10)
				e2["dentro"] = true
				out.append(e2)
			out.append({"p": _TFormasBasicas._elipse("l", 0.46, 0.34, 0.06, 0.06, 10)["p"], "t": "l", "dentro": true})
	return out


# LAS CUATRO PATAS de un pellejo, abiertas en aspa desde el cuerpo (centro cx,cy; semiejes rx,ry).
# 'largo' es cuanto sobresalen; 'estira' las hace mas largas y finas (el acechador).
static func _patas4(cx: float, cy: float, rx: float, ry: float, largo: float, t: String,
		estira: float = 1.0) -> Array:
	var out: Array = []
	for s in [[-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0], [1.0, 1.0]]:
		var bx: float = cx + s[0] * rx * 0.6
		var by: float = cy + s[1] * ry * 0.55
		var px: float = bx + s[0] * largo * estira
		var py: float = by + s[1] * largo * 0.6 * estira
		out.append(_TFormasBasicas._tira(t, [bx, by, px, py], 0.10 / estira, 0.06 / estira))
	return out


# EL LIBRO: la tapa de su color con luz en los bordes de arriba, el lomo oscuro con sus nervios de oro,
# el canto de las hojas en papel y las cantoneras de metal. La MARCA de la tapa dice la familia:
# ROMBO = grimorio, CHISPA = tomo de sabiduria, NADA = curiosidad (el mismo idioma que el gacha).
static func _libro(marca: String) -> Array:
	var out: Array = [
		# el canto de las hojas, a la derecha y abajo
		_TFormasBasicas._pol("w", [0.74, 0.14, 0.84, 0.18, 0.84, 0.88, 0.74, 0.86]),
		_TFormasBasicas._lin("x", [0.79, 0.22, 0.79, 0.82]),
		_TFormasBasicas._pol("w", [0.26, 0.82, 0.74, 0.82, 0.84, 0.88, 0.30, 0.90]),
		# la tapa
		_TFormasBasicas._pol("b", [0.24, 0.10, 0.76, 0.10, 0.76, 0.84, 0.24, 0.84]),
		_TFormasBasicas._pol("l", [0.24, 0.10, 0.76, 0.10, 0.76, 0.14, 0.24, 0.14]),
		_TFormasBasicas._pol("s", [0.24, 0.80, 0.76, 0.80, 0.76, 0.84, 0.24, 0.84]),
		# el lomo
		_TFormasBasicas._pol("d", [0.14, 0.12, 0.26, 0.08, 0.26, 0.86, 0.14, 0.90]),
		_TFormasBasicas._lin("g", [0.15, 0.24, 0.25, 0.21]),
		_TFormasBasicas._lin("g", [0.15, 0.74, 0.25, 0.71]),
		# las cantoneras
		_TFormasBasicas._pol("G", [0.64, 0.10, 0.76, 0.10, 0.76, 0.22]),
		_TFormasBasicas._pol("G", [0.76, 0.72, 0.76, 0.84, 0.64, 0.84]),
		# un marco fino en la tapa
		_TFormasBasicas._lin("s", [0.32, 0.18, 0.68, 0.18, 0.68, 0.76, 0.32, 0.76, 0.32, 0.18]),
	]
	match marca:
		"rombo":
			out.append(_TFormasBasicas._pol("G", [0.50, 0.28, 0.63, 0.47, 0.50, 0.66, 0.37, 0.47]))
			out.append(_TFormasBasicas._pol("g", [0.50, 0.32, 0.60, 0.47, 0.50, 0.62, 0.40, 0.47]))
			out.append(_TFormasBasicas._pol("W", [0.50, 0.38, 0.54, 0.45, 0.50, 0.50, 0.46, 0.45]))
		"chispa":
			out.append(_TFormasBasicas._pol("g", [0.50, 0.28, 0.54, 0.43, 0.50, 0.66, 0.46, 0.43]))
			out.append(_TFormasBasicas._pol("g", [0.34, 0.47, 0.50, 0.43, 0.66, 0.47, 0.50, 0.51]))
			out.append(_TFormasBasicas._pol("W", [0.50, 0.42, 0.52, 0.47, 0.50, 0.52, 0.48, 0.47]))
	return out


# LA MOCHILA: una cartera de cuero con su asa, la solapa, dos bolsillos y las hebillas grises. Como la
# referencia del jefe.
static func _mochila() -> Array:
	return [
		# el asa
		_TFormasBasicas._pol("d", [0.36, 0.08, 0.64, 0.08, 0.66, 0.30, 0.34, 0.30]),
		_TFormasBasicas._pol(".", [0.42, 0.14, 0.58, 0.14, 0.58, 0.30, 0.42, 0.30]),
		# el cuerpo
		_TFormasBasicas._pol("b", [0.10, 0.34, 0.20, 0.26, 0.80, 0.26, 0.90, 0.34, 0.90, 0.84, 0.84, 0.90, 0.16, 0.90, 0.10, 0.84]),
		_TFormasBasicas._pol("s", [0.80, 0.30, 0.90, 0.34, 0.90, 0.84, 0.84, 0.90, 0.80, 0.90]),
		_TFormasBasicas._pol("d", [0.10, 0.84, 0.90, 0.84, 0.84, 0.90, 0.16, 0.90]),
		# la solapa
		_TFormasBasicas._pol("l", [0.18, 0.28, 0.82, 0.28, 0.82, 0.48, 0.70, 0.54, 0.30, 0.54, 0.18, 0.48]),
		_TFormasBasicas._lin("h", [0.22, 0.31, 0.78, 0.31]),
		_TFormasBasicas._lin("s", [0.20, 0.49, 0.30, 0.54, 0.70, 0.54, 0.80, 0.49]),
		# los bolsillos, con su solapita
		_TFormasBasicas._pol("s", [0.18, 0.60, 0.40, 0.60, 0.40, 0.82, 0.18, 0.82]),
		_TFormasBasicas._pol("b", [0.18, 0.60, 0.40, 0.60, 0.40, 0.68, 0.18, 0.68]),
		_TFormasBasicas._pol("s", [0.60, 0.60, 0.82, 0.60, 0.82, 0.82, 0.60, 0.82]),
		_TFormasBasicas._pol("b", [0.60, 0.60, 0.82, 0.60, 0.82, 0.68, 0.60, 0.68]),
		# las hebillas
		_TFormasBasicas._pol("m", [0.26, 0.46, 0.34, 0.46, 0.34, 0.56, 0.26, 0.56]),
		_TFormasBasicas._pol("m", [0.66, 0.46, 0.74, 0.46, 0.74, 0.56, 0.66, 0.56]),
		_TFormasBasicas._pol("m", [0.26, 0.66, 0.32, 0.66, 0.32, 0.72, 0.26, 0.72]),
		_TFormasBasicas._pol("m", [0.68, 0.66, 0.74, 0.66, 0.74, 0.72, 0.68, 0.72]),
		_TFormasBasicas._pol("m", [0.04, 0.44, 0.10, 0.44, 0.10, 0.60, 0.04, 0.60]),
		_TFormasBasicas._pol("m", [0.90, 0.44, 0.96, 0.44, 0.96, 0.60, 0.90, 0.60]),
	]


# EL TRONCO: tumbado en diagonal, con el CORTE delante enseñando la carne clara y sus anillos, la
# corteza del color de cada madera y una hojita brotando -- la referencia del jefe. El corte sale del
# propio color (A/N en la paleta): un tronco negro no tiene la carne de un pino.
static func _tronco() -> Array:
	var a := Vector2(0.33, 0.62)            # el centro del corte
	var b := Vector2(0.72, 0.40)            # el del otro extremo
	var u: Vector2 = (b - a).normalized()   # a lo largo del tronco
	var n := Vector2(-u.y, u.x)             # de través (hacia abajo a la derecha)
	var r: float = 0.24
	var cara := func(t: String, esc: float, rel: bool = false) -> Dictionary:
		var pts := PackedVector2Array()
		for i in 24:
			var ang: float = TAU * float(i) / 24.0
			pts.append(a + n * (r * esc * sin(ang)) + u * (r * 0.62 * esc * cos(ang)))
		if rel:
			pts.append(pts[0])
			return {"l": pts, "t": t}
		return {"p": pts, "t": t}
	var cuerpo := func(t: String, d0: float, d1: float) -> Dictionary:
		return {"p": PackedVector2Array([a + n * (r * d0), b + n * (r * d0), b + n * (r * d1),
			a + n * (r * d1)]), "t": t}
	var fondo := PackedVector2Array()   # el otro extremo, redondo, detras de todo
	for i in 16:
		var ang: float = TAU * float(i) / 16.0
		fondo.append(b + n * (r * sin(ang)) + u * (r * 0.5 * cos(ang)))
	return [
		# la hoja y su tallo, detras del tronco
		_TFormasBasicas._lin("f", [0.50, 0.36, 0.46, 0.22]),
		_TFormasBasicas._pol("F", [0.46, 0.24, 0.34, 0.14, 0.30, 0.04, 0.42, 0.10, 0.48, 0.20]),
		_TFormasBasicas._pol("f", [0.46, 0.24, 0.34, 0.14, 0.40, 0.18]),
		{"p": fondo, "t": "s"},
		cuerpo.call("b", -1.0, 1.0),
		cuerpo.call("l", -1.0, -0.45),
		cuerpo.call("s", 0.40, 1.0),
		cuerpo.call("d", 0.78, 1.0),
		# la corteza: surcos a lo largo
		{"l": PackedVector2Array([a + n * (r * -0.2) + u * 0.08, b + n * (r * -0.2)]), "t": "s"},
		{"l": PackedVector2Array([a + n * (r * 0.25) + u * 0.12, b + n * (r * 0.25) - u * 0.05]), "t": "d"},
		{"l": PackedVector2Array([a + n * (r * -0.65) + u * 0.15, a + n * (r * -0.65) + u * 0.30]), "t": "h"},
		# el corte: el reborde de corteza, la carne clara, los anillos y el corazon
		cara.call("d", 1.05),
		cara.call("A", 0.90),
		cara.call("N", 0.62, true),
		cara.call("N", 0.30, true),
		{"p": PackedVector2Array([a - Vector2(0.015, 0.015), a + Vector2(0.015, -0.015),
			a + Vector2(0.015, 0.015), a + Vector2(-0.015, 0.015)]), "t": "N"},
	]


# ============================================================
#  LAS HERRAMIENTAS (la referencia del jefe: en diagonal, mango abajo a la izquierda)
# ============================================================
# El MANGO es de madera siempre; la CABEZA, del metal de su tier (el color que llega).
const MANGO_A := Vector2(0.12, 0.90)   # el pie del mango
const MANGO_B := Vector2(0.66, 0.34)   # donde se encaja la cabeza

static func _mango(out: Array, a: Vector2 = MANGO_A, b: Vector2 = MANGO_B, grosor: float = 0.09) -> void:
	out.append(_TFormasBasicas._tira("u", [a.x, a.y, b.x, b.y], grosor, grosor * 0.9))
	out.append(_TFormasBasicas._tira("j", [a.x - 0.01, a.y - 0.03, b.x - 0.02, b.y - 0.02], grosor * 0.3, grosor * 0.25))
	out.append(_TFormasBasicas._lin("U", [a.x + 0.03, a.y + 0.01, b.x + 0.02, b.y + 0.03]))


# EL PICO: dos brazos curvos cruzados al mango, afilados en las puntas, y la cuerda que los ata.
static func _pico() -> Array:
	var out: Array = []
	_mango(out)
	var h: Vector2 = MANGO_B + Vector2(0.03, -0.03)
	var p := Vector2(0.707, 0.707)     # a lo ancho de la cabeza
	var baja := Vector2(-0.707, 0.707) # hacia el pie del mango: los brazos se curvan hacia alli
	for s in [-1.0, 1.0]:
		var m: Vector2 = h + p * (s * 0.18) - baja * 0.03
		var fin: Vector2 = h + p * (s * 0.36) + baja * 0.10
		out.append(_TFormasBasicas._tira("b", [h.x, h.y, m.x, m.y, fin.x, fin.y], 0.10, 0.02))
		out.append(_TFormasBasicas._tira("l", [h.x - 0.01, h.y - 0.03, m.x - 0.01, m.y - 0.03], 0.03, 0.02))
	out.append(_TFormasBasicas._elipse("s", h.x, h.y, 0.06, 0.06, 10))
	out.append(_TFormasBasicas._lin("k", [h.x - 0.05, h.y + 0.02, h.x + 0.02, h.y + 0.06]))
	out.append(_TFormasBasicas._lin("k", [h.x - 0.03, h.y - 0.02, h.x + 0.04, h.y + 0.02]))
	return out


# EL HACHA: la hoja ancha a un lado, con el filo en luz, y el talon corto al otro.
static func _hacha() -> Array:
	var out: Array = []
	_mango(out)
	var h: Vector2 = MANGO_B + Vector2(0.02, -0.02)
	var eje := Vector2(0.707, -0.707)   # a lo largo del mango, hacia arriba
	var p := Vector2(0.707, 0.707)      # hacia el filo
	var pts: Array = []
	for q in [h - p * 0.07 - eje * 0.08, h - p * 0.07 + eje * 0.08, h + p * 0.10 + eje * 0.09,
			h + p * 0.26 + eje * 0.16, h + p * 0.30 + eje * 0.02, h + p * 0.26 - eje * 0.14,
			h + p * 0.10 - eje * 0.08]:
		pts.append(q.x)
		pts.append(q.y)
	out.append(_TFormasBasicas._pol("b", pts))
	var f0: Vector2 = h + p * 0.24 + eje * 0.13
	var f1: Vector2 = h + p * 0.27 - eje * 0.11
	out.append(_TFormasBasicas._tira("h", [f0.x, f0.y, (h + p * 0.29).x, (h + p * 0.29).y, f1.x, f1.y], 0.04, 0.04))
	var l0: Vector2 = h - p * 0.04 + eje * 0.06
	out.append(_TFormasBasicas._lin("l", [l0.x, l0.y, (h + p * 0.12 + eje * 0.08).x, (h + p * 0.12 + eje * 0.08).y]))
	out.append(_TFormasBasicas._lin("s", [(h - p * 0.05 - eje * 0.06).x, (h - p * 0.05 - eje * 0.06).y,
		(h + p * 0.10 - eje * 0.07).x, (h + p * 0.10 - eje * 0.07).y]))
	return out


# LA HOZ: el mango corto y la hoja en media luna, afilada por dentro.
static func _hoz() -> Array:
	var out: Array = []
	_mango(out, Vector2(0.20, 0.90), Vector2(0.44, 0.60), 0.09)
	var c := Vector2(0.54, 0.40)
	var arco: Array = []
	var filo: Array = []
	for i in 9:
		var a: float = lerpf(PI * 0.80, PI * 2.05, float(i) / 8.0)
		var r: float = 0.28
		arco.append(c.x + cos(a) * r)
		arco.append(c.y + sin(a) * r * 0.9)
		filo.append(c.x + cos(a) * (r - 0.03))
		filo.append(c.y + sin(a) * (r - 0.03) * 0.9)
	out.append(_TFormasBasicas._tira("b", arco, 0.10, 0.02))
	out.append(_TFormasBasicas._lin("h", filo.slice(0, 14)))
	out.append(_TFormasBasicas._elipse("s", 0.44, 0.60, 0.045, 0.045, 8))
	return out


# LA CAÑA: la vara larga y fina, el puño de corcho, el carrete y el sedal colgando con su corcho de
# pesca rojo. La vara es madera; el carrete y la anilla, del metal de su tier.
static func _cana() -> Array:
	return [
		_TFormasBasicas._tira("u", [0.10, 0.92, 0.84, 0.10], 0.06, 0.025),
		_TFormasBasicas._tira("j", [0.09, 0.90, 0.82, 0.10], 0.02, 0.01),
		_TFormasBasicas._tira("k", [0.10, 0.92, 0.26, 0.74], 0.08, 0.075),
		_TFormasBasicas._elipse("b", 0.30, 0.74, 0.06, 0.06, 12),
		_TFormasBasicas._elipse("s", 0.30, 0.74, 0.03, 0.03, 8),
		{"l": _TFormasBasicas.P([0.84, 0.10, 0.85, 0.40, 0.84, 0.62]), "t": "x", "libre": true},
		_TFormasBasicas._elipse("R", 0.84, 0.66, 0.035, 0.035, 8),
		_TFormasBasicas._elipse("W", 0.84, 0.70, 0.03, 0.02, 8),
	]


# EL CUCHILLO DE DESOLLAR: hoja corta y curva, de un solo filo. Dibujado ya para cuando entre la
# herramienta (lo pidio el jefe: servira para sacar los cristales de los enemigos).
static func _cuchillo() -> Array:
	var out: Array = []
	_mango(out, Vector2(0.20, 0.86), Vector2(0.42, 0.62), 0.11)
	out.append(_TFormasBasicas._pol("b", [0.40, 0.58, 0.50, 0.46, 0.66, 0.30, 0.86, 0.14, 0.78, 0.34, 0.62, 0.52, 0.48, 0.66]))
	out.append(_TFormasBasicas._lin("h", [0.52, 0.48, 0.66, 0.32, 0.84, 0.16]))
	out.append(_TFormasBasicas._lin("s", [0.50, 0.62, 0.64, 0.50, 0.78, 0.34]))
	out.append(_TFormasBasicas._pol("s", [0.36, 0.56, 0.42, 0.52, 0.52, 0.62, 0.46, 0.68]))
	return out
