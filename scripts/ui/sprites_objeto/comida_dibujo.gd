# ============================================================
# COMIDA: platos, fruta, tarta, olla, kebab, parrilla, brasas, cazuela, revuelto, tarros, muslo, jamon, chuleton y patas
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# ============================================================
#  LOS PLATOS COCINADOS (las referencias del jefe)
# ============================================================
static func _plato(p: String) -> Array:
	match p:
		"kebab_rata", "kebab_bestia":
			return _kebab()
		"parrillada_jabali", "parrillada_insecto":
			return _tabla_parrilla(p == "parrillada_insecto")
		"lubina_horno":
			return _rodaja_brasa()
		"anguila_ajillo":
			return _cazuela_anguila()
		"gobio_sal", "espejo_sal":
			return _costra_sal(p == "espejo_sal")
		"revuelto_setas":
			return _revuelto()
		"encurtidos_hongo", "encurtidos_sal":
			return _tarro(p == "encurtidos_hongo")
		"macedonia":
			return _cuenco_fruta()
		"tarta_manzana":
			return _porcion_tarta()
	# el resto son OLLAS de barro, cada una con lo suyo dentro
	var cosas: Array = []
	match p:
		"bagre_guisado":   # trozos de pescado y zanahoria
			cosas = [["I", 0.40, 0.46, 0.06], ["I", 0.58, 0.50, 0.05], ["L", 0.50, 0.42, 0.035],
				["L", 0.66, 0.44, 0.03], ["F", 0.34, 0.50, 0.025]]
		"caldo_puerro":    # rodajas de puerro y verde
			cosas = [["w", 0.40, 0.46, 0.045], ["w", 0.58, 0.44, 0.045], ["F", 0.50, 0.50, 0.03],
				["F", 0.66, 0.50, 0.025], ["f", 0.34, 0.44, 0.02]]
		"sopa_setas":      # setas
			cosas = [["x", 0.40, 0.46, 0.05], ["x", 0.60, 0.46, 0.05], ["w", 0.40, 0.44, 0.025],
				["w", 0.60, 0.44, 0.025], ["F", 0.50, 0.50, 0.02]]
		"crema_hongo":     # crema lisa con su hilo de nata y el verde
			cosas = [["h", 0.48, 0.46, 0.08], ["F", 0.56, 0.46, 0.02], ["F", 0.44, 0.48, 0.02]]
		"pure_tuberculo":  # el monte de pure con su mantequilla
			cosas = [["l", 0.50, 0.40, 0.14], ["E", 0.52, 0.34, 0.04], ["F", 0.40, 0.46, 0.02]]
		"compota":         # la fruta cocida: trozos de naranja, de limon y de manzana
			cosas = [["L", 0.40, 0.46, 0.05], ["E", 0.58, 0.48, 0.045], ["I", 0.50, 0.42, 0.04],
				["L", 0.66, 0.44, 0.035], ["F", 0.34, 0.44, 0.02]]
	return _olla(cosas)


# LA MACEDONIA: un cuenco blanco lleno de fruta a trozos -- uvas (el color del plato), manzana, naranja
# y limon -- con una hojita de menta.
static func _cuenco_fruta() -> Array:
	var out: Array = [
		_TFormasBasicas._pol("w", [0.10, 0.48, 0.90, 0.48, 0.82, 0.74, 0.64, 0.86, 0.36, 0.86, 0.18, 0.74]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("x", [0.58, 0.48, 0.90, 0.48, 0.82, 0.74, 0.64, 0.86, 0.56, 0.86])),
		_TFormasBasicas._elipse("x", 0.50, 0.48, 0.40, 0.14, 26),
		_TFormasBasicas._elipse("w", 0.50, 0.47, 0.37, 0.11, 24),
	]
	# Los trozos, de atras hacia delante; asoman por encima del borde.
	var trozos: Array = [["b", 0.34, 0.40, 0.06], ["L", 0.48, 0.36, 0.07], ["E", 0.64, 0.38, 0.06],
		["R", 0.40, 0.46, 0.06], ["b", 0.56, 0.46, 0.06], ["L", 0.72, 0.46, 0.05], ["I", 0.28, 0.48, 0.05],
		["b", 0.66, 0.30, 0.05]]
	for t in trozos:
		out.append(_TFormasBasicas._elipse(t[0], t[1], t[2], t[3], t[3] * 0.8, 10))
		if t[0] == "b":
			out.append(_TFormasBasicas._elipse("h", t[1] - 0.015, t[2] - 0.015, 0.015, 0.012, 4))
	out.append(_TFormasBasicas._pol("F", [0.50, 0.28, 0.58, 0.20, 0.62, 0.24, 0.54, 0.30]))
	out.append(_TFormasBasicas._pol("f", [0.50, 0.28, 0.44, 0.20, 0.40, 0.24, 0.46, 0.30]))
	return out


# LA TARTA DE QUESO Y MANZANA: una porcion en cuña, crema por dentro (el color del plato), la base de
# galleta abajo y, por encima, las laminas de manzana con su piel roja y un par de uvas.
#
# La cuña: la PUNTA hacia delante a la izquierda, el borde redondo de la tarta al fondo, y de cara a la
# camara el CORTE, con la crema y la galleta debajo. (La primera version era un paralelogramo y se leia
# como un bloque de queso.)
static func _porcion_tarta() -> Array:
	return [
		# el corte: la crema en sombra y la base de galleta
		_TFormasBasicas._pol("s", [0.10, 0.58, 0.90, 0.36, 0.90, 0.60, 0.10, 0.80]),
		_TFormasBasicas._pol("j", [0.10, 0.74, 0.90, 0.54, 0.90, 0.64, 0.10, 0.86]),
		_TFormasBasicas._lin("k", [0.10, 0.74, 0.90, 0.54]),
		# la cara de arriba, en triangulo, con el canto redondo del fondo
		_TFormasBasicas._pol("l", [0.10, 0.58, 0.46, 0.20, 0.62, 0.16, 0.78, 0.20, 0.90, 0.36]),
		_TFormasBasicas._lin("b", [0.46, 0.20, 0.62, 0.16, 0.78, 0.20, 0.90, 0.36]),
		_TFormasBasicas._lin("h", [0.18, 0.54, 0.44, 0.28]),
		# las laminas de manzana, en fila hacia la punta
		_TFormasBasicas._elipse("I", 0.62, 0.28, 0.08, 0.035, 12), _TFormasBasicas._lin("R", [0.54, 0.30, 0.70, 0.26]),
		_TFormasBasicas._elipse("I", 0.48, 0.36, 0.08, 0.035, 12), _TFormasBasicas._lin("R", [0.40, 0.38, 0.56, 0.34]),
		_TFormasBasicas._elipse("I", 0.34, 0.45, 0.07, 0.03, 12), _TFormasBasicas._lin("R", [0.27, 0.47, 0.41, 0.43]),
		# y las uvas, que nadie sabe que hacen ahi
		_TFormasBasicas._elipse("X", 0.76, 0.27, 0.045, 0.04, 8), _TFormasBasicas._elipse("V", 0.75, 0.26, 0.035, 0.03, 8),
		_TFormasBasicas._elipse("X", 0.66, 0.36, 0.04, 0.035, 8), _TFormasBasicas._elipse("V", 0.65, 0.35, 0.03, 0.026, 8),
		_TFormasBasicas._elipse("W", 0.74, 0.25, 0.01, 0.01, 4), _TFormasBasicas._elipse("W", 0.64, 0.34, 0.01, 0.01, 4),
	]


# UNA OLLA DE BARRO con sus asas y el caldo del color del plato, con los tropezones dentro.
static func _olla(cosas: Array) -> Array:
	var out: Array = [
		_TFormasBasicas._elipse("M", 0.14, 0.50, 0.06, 0.05, 10), _TFormasBasicas._elipse(".", 0.14, 0.50, 0.025, 0.02, 6),
		_TFormasBasicas._elipse("M", 0.86, 0.50, 0.06, 0.05, 10), _TFormasBasicas._elipse(".", 0.86, 0.50, 0.025, 0.02, 6),
		_TFormasBasicas._pol("M", [0.16, 0.48, 0.84, 0.48, 0.80, 0.72, 0.66, 0.84, 0.34, 0.84, 0.20, 0.72]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("Z", [0.56, 0.48, 0.84, 0.48, 0.80, 0.72, 0.66, 0.84, 0.54, 0.84])),
		_TFormasBasicas._elipse("B", 0.50, 0.48, 0.35, 0.16, 26),
		_TFormasBasicas._elipse("b", 0.50, 0.49, 0.30, 0.12, 24),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.44, 0.46, 0.16, 0.05, 16)),
	]
	for c in cosas:
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse(c[0], c[1], c[2], c[3], c[3] * 0.8, 10)))
	out.append(_TFormasBasicas._lin("B", [0.24, 0.62, 0.30, 0.74]))
	return out


# EL KEBAB: el rollo de pan en diagonal (el de la referencia), abierto por arriba con la lechuga, el
# tomate, la salsa y la carne -- la carne es lo que cambia de uno a otro (el color del plato).
static func _kebab() -> Array:
	return [
		_TFormasBasicas._tira("k", [0.30, 0.34, 0.66, 0.84], 0.36, 0.30),
		_TFormasBasicas._tira("u", [0.40, 0.30, 0.76, 0.78], 0.10, 0.10),
		_TFormasBasicas._tira("j", [0.24, 0.40, 0.56, 0.84], 0.07, 0.06),
		_TFormasBasicas._lin("u", [0.30, 0.52, 0.36, 0.56]), _TFormasBasicas._lin("u", [0.44, 0.66, 0.50, 0.70]),
		_TFormasBasicas._elipse("s", 0.34, 0.28, 0.20, 0.10, 18),
		_TFormasBasicas._elipse("b", 0.36, 0.26, 0.12, 0.06, 14),
		_TFormasBasicas._elipse("R", 0.26, 0.26, 0.04, 0.035, 8),
		_TFormasBasicas._lin("E", [0.30, 0.24, 0.40, 0.30]),
		_TFormasBasicas._elipse("F", 0.22, 0.20, 0.07, 0.05, 10), _TFormasBasicas._elipse("F", 0.42, 0.16, 0.08, 0.05, 10),
		_TFormasBasicas._elipse("f", 0.32, 0.16, 0.05, 0.04, 8),
	]


# LA PARRILLADA: la carne a la brasa, gorda, con las marcas de la parrilla, sobre su tabla de madera y
# con un par de hojas (la referencia). La de insecto sale verdosa: es el color del plato.
static func _tabla_parrilla(insecto: bool) -> Array:
	var out: Array = [
		_TFormasBasicas._elipse("U", 0.50, 0.66, 0.44, 0.20, 26),
		_TFormasBasicas._elipse("u", 0.50, 0.63, 0.42, 0.17, 26),
		_TFormasBasicas._lin("j", [0.14, 0.62, 0.40, 0.70]), _TFormasBasicas._lin("j", [0.52, 0.72, 0.84, 0.62]),
		_TFormasBasicas._pol("d", [0.24, 0.62, 0.26, 0.40, 0.40, 0.30, 0.62, 0.30, 0.76, 0.40, 0.76, 0.62, 0.62, 0.70, 0.36, 0.70]),
		_TFormasBasicas._pol("s", [0.26, 0.40, 0.40, 0.30, 0.62, 0.30, 0.76, 0.40, 0.62, 0.48, 0.38, 0.48]),
		_TFormasBasicas._pol("R" if not insecto else "l", [0.34, 0.54, 0.62, 0.54, 0.64, 0.64, 0.34, 0.64]),
	]
	for g in [[0.34, 0.34, 0.44, 0.46], [0.46, 0.32, 0.56, 0.46], [0.58, 0.32, 0.68, 0.44]]:
		out.append(_TFormasBasicas._lin("o", g))
	# La de jabali lleva su MANZANA ASADA al lado (desde el 22/09/2026 la receta pide manzana).
	if not insecto:
		out.append(_TFormasBasicas._elipse("R", 0.20, 0.56, 0.08, 0.07, 12))
		out.append(_TFormasBasicas._elipse("I", 0.19, 0.55, 0.055, 0.045, 10))
		out.append(_TFormasBasicas._elipse("i", 0.19, 0.55, 0.015, 0.012, 4))
	out.append(_TFormasBasicas._elipse("F", 0.18, 0.56 if insecto else 0.46, 0.05, 0.03, 8))
	out.append(_TFormasBasicas._elipse("f", 0.78, 0.70, 0.05, 0.03, 8))
	out.append(_TFormasBasicas._elipse("F", 0.56, 0.78, 0.04, 0.025, 8))
	return out


# LA LUBINA AL HORNO: la rodaja a la brasa de la referencia, con la piel, las marcas y su limon.
static func _rodaja_brasa() -> Array:
	return [
		_TFormasBasicas._pol("t", [0.16, 0.56, 0.20, 0.30, 0.40, 0.18, 0.64, 0.18, 0.84, 0.32, 0.86, 0.60, 0.70, 0.80,
			0.52, 0.74, 0.42, 0.86, 0.22, 0.78]),
		_TFormasBasicas._pol("b", [0.18, 0.52, 0.22, 0.30, 0.40, 0.20, 0.64, 0.20, 0.82, 0.32, 0.84, 0.56, 0.70, 0.74,
			0.52, 0.68, 0.42, 0.80, 0.22, 0.72]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.40, 0.34, 0.14, 0.06, 14)),
		_TFormasBasicas._lin("s", [0.30, 0.30, 0.24, 0.62]), _TFormasBasicas._lin("s", [0.42, 0.24, 0.36, 0.66]),
		_TFormasBasicas._lin("s", [0.54, 0.24, 0.48, 0.60]), _TFormasBasicas._lin("s", [0.66, 0.26, 0.60, 0.60]),
		_TFormasBasicas._lin("d", [0.48, 0.44, 0.44, 0.72]),
		_TFormasBasicas._elipse("E", 0.70, 0.40, 0.11, 0.09, 14),
		_TFormasBasicas._elipse("Y", 0.70, 0.40, 0.07, 0.055, 12),
		_TFormasBasicas._lin("F", [0.64, 0.34, 0.76, 0.46]),
	]


# LA ANGUILA AL AJILLO: una cazuelita de barro con las rodajas de anguila y las laminas de ajo.
static func _cazuela_anguila() -> Array:
	var out: Array = [
		_TFormasBasicas._elipse("Z", 0.50, 0.60, 0.40, 0.22, 26),
		_TFormasBasicas._elipse("M", 0.50, 0.57, 0.38, 0.19, 26),
		_TFormasBasicas._elipse("E", 0.50, 0.56, 0.32, 0.14, 24),
	]
	for r in [[0.36, 0.52], [0.52, 0.50], [0.66, 0.56], [0.44, 0.62], [0.60, 0.64]]:
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", r[0], r[1], 0.06, 0.045, 10)))
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", r[0] - 0.01, r[1] - 0.01, 0.03, 0.02, 8)))
	for a in [[0.30, 0.60], [0.52, 0.58], [0.72, 0.50]]:
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("I", a[0], a[1], 0.025, 0.018, 6)))
	out.append(_TFormasBasicas._elipse("R", 0.40, 0.44, 0.02, 0.02, 6))
	return out


# EN SAL: el pescado entero enterrado en su costra de sal, con la cabeza y la cola asomando. El espejo
# es redondo y plano; el gobio, pequeño y alargado.
static func _costra_sal(espejo: bool) -> Array:
	var rx: float = 0.30 if espejo else 0.36
	var ry: float = 0.22 if espejo else 0.14
	return [
		_TFormasBasicas._pol("s", [0.08, 0.54, 0.16, 0.44, 0.16, 0.64]),                 # la cola
		_TFormasBasicas._elipse("b", 0.86, 0.56, 0.08, ry * 0.7, 12),                    # la cabeza
		_TFormasBasicas._elipse("o", 0.88, 0.54, 0.012, 0.012, 4),
		_TFormasBasicas._elipse("x", 0.50, 0.60, rx + 0.04, ry + 0.06, 24),
		_TFormasBasicas._elipse("w", 0.49, 0.57, rx, ry + 0.02, 24),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("W", 0.42, 0.50, rx * 0.5, ry * 0.4, 16)),
		_TFormasBasicas._lin("x", [0.30, 0.60, 0.40, 0.56]), _TFormasBasicas._lin("x", [0.54, 0.66, 0.66, 0.60]),
		_TFormasBasicas._elipse("F", 0.50, 0.44 - ry * 0.3, 0.04, 0.025, 8),
	]


# EL REVUELTO DE SETAS: en un plato blanco, el huevo amarillo a grumos con las setas.
static func _revuelto() -> Array:
	var out: Array = [
		_TFormasBasicas._elipse("x", 0.50, 0.62, 0.42, 0.20, 26),
		_TFormasBasicas._elipse("w", 0.50, 0.60, 0.40, 0.17, 26),
	]
	for g in [[0.40, 0.56, 0.10], [0.56, 0.54, 0.11], [0.48, 0.62, 0.10], [0.64, 0.62, 0.08], [0.34, 0.62, 0.07]]:
		out.append(_TFormasBasicas._elipse("s", g[0], g[1] + 0.01, g[2], g[2] * 0.55, 12))
		out.append(_TFormasBasicas._elipse("b", g[0] - 0.01, g[1], g[2] * 0.85, g[2] * 0.45, 12))
	for s in [[0.46, 0.52], [0.60, 0.58], [0.38, 0.60]]:
		out.append(_TFormasBasicas._elipse("u", s[0], s[1], 0.03, 0.02, 6))
	out.append(_TFormasBasicas._elipse("F", 0.52, 0.56, 0.02, 0.015, 4))
	return out


# LOS ENCURTIDOS (sin referencia; propuesta): un tarro de cristal con tapa, y dentro, en su salmuera,
# setas (el de hongo) o cebollitas y pimiento (el de sal).
static func _tarro(hongo: bool) -> Array:
	var out: Array = [
		_TFormasBasicas._pol("M", [0.30, 0.12, 0.70, 0.12, 0.72, 0.22, 0.28, 0.22]),
		_TFormasBasicas._lin("B", [0.32, 0.14, 0.68, 0.14]),
		_TFormasBasicas._pol("T", [0.28, 0.22, 0.72, 0.22, 0.76, 0.32, 0.76, 0.84, 0.70, 0.90, 0.30, 0.90, 0.24, 0.84, 0.24, 0.32]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("b", [0.0, 0.36, 1.0, 0.36, 1.0, 1.0, 0.0, 1.0])),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.0, 0.36, 1.0, 0.36, 1.0, 0.39, 0.0, 0.39])),
	]
	var piezas: Array = [["u", 0.38, 0.50], ["u", 0.58, 0.54], ["u", 0.46, 0.70], ["u", 0.64, 0.76],
		["u", 0.36, 0.78]] if hongo else [["I", 0.38, 0.50], ["R", 0.58, 0.54], ["I", 0.48, 0.70],
		["F", 0.64, 0.74], ["I", 0.36, 0.80]]
	for pz in piezas:
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse(pz[0], pz[1], pz[2], 0.06, 0.05, 10)))
		if hongo:
			out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("j", pz[1] - 0.01, pz[2] - 0.02, 0.03, 0.02, 6)))
	out.append(_TFormasBasicas._lin("W", [0.30, 0.30, 0.30, 0.80]))
	return out


# ============================================================
#  LA CARNE (las referencias del jefe)
# ============================================================
# LA DE RATA: un muslito, la carne gorda arriba y el hueso con su nudo abajo.
static func _muslo() -> Array:
	return [
		_TFormasBasicas._tira("I", [0.46, 0.54, 0.22, 0.80], 0.09, 0.08),
		_TFormasBasicas._elipse("I", 0.17, 0.80, 0.05, 0.05, 8), _TFormasBasicas._elipse("I", 0.22, 0.86, 0.05, 0.05, 8),
		_TFormasBasicas._lin("i", [0.40, 0.62, 0.24, 0.80]),
		_TFormasBasicas._elipse("b", 0.60, 0.40, 0.26, 0.24, 22),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.64, 0.46, 0.22, 0.20, 18)),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.58, 0.38, 0.19, 0.17, 18)),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.54, 0.32, 0.10, 0.07, 12)),
		_TFormasBasicas._lin("h", [0.50, 0.28, 0.58, 0.26]),
	]


# LA DE JABALI: un jamon con su piel, el corte rojo con la veta de grasa y el hueso asomando.
static func _jamon() -> Array:
	return [
		_TFormasBasicas._tira("I", [0.30, 0.66, 0.12, 0.86], 0.08, 0.07),
		_TFormasBasicas._elipse("I", 0.10, 0.88, 0.05, 0.05, 8),
		_TFormasBasicas._pol("s", [0.24, 0.62, 0.34, 0.36, 0.52, 0.18, 0.72, 0.14, 0.88, 0.26, 0.90, 0.46, 0.76, 0.64,
			0.52, 0.74, 0.34, 0.74]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("d", [0.30, 0.70, 0.52, 0.72, 0.76, 0.62, 0.90, 0.46, 0.90, 0.60, 0.74, 0.76, 0.40, 0.80])),
		_TFormasBasicas._elipse("P", 0.70, 0.32, 0.18, 0.15, 18),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.70, 0.32, 0.14, 0.11, 16)),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.66, 0.29, 0.06, 0.04, 10)),
		_TFormasBasicas._elipse("I", 0.72, 0.34, 0.03, 0.03, 6),
		_TFormasBasicas._lin("l", [0.38, 0.40, 0.50, 0.26]),
	]


# LA DE BESTIA: un chuleton gordo en perspectiva, veteado de grasa, con el hueso en T y el canto.
static func _chuleton() -> Array:
	return [
		_TFormasBasicas._pol("d", [0.12, 0.54, 0.20, 0.34, 0.40, 0.20, 0.66, 0.18, 0.86, 0.30, 0.90, 0.52, 0.74, 0.72,
			0.44, 0.78, 0.20, 0.72]),
		_TFormasBasicas._pol("b", [0.12, 0.48, 0.20, 0.28, 0.40, 0.14, 0.66, 0.12, 0.86, 0.24, 0.90, 0.44, 0.74, 0.62,
			0.44, 0.68, 0.20, 0.64]),
		_TFormasBasicas._lin("P", [0.14, 0.48, 0.22, 0.30, 0.40, 0.16]),
		_TFormasBasicas._lin("P", [0.22, 0.64, 0.44, 0.68, 0.72, 0.62]),
		_TFormasBasicas._lin("l", [0.30, 0.34, 0.44, 0.40, 0.52, 0.34]),
		_TFormasBasicas._lin("l", [0.58, 0.46, 0.70, 0.40, 0.78, 0.44]),
		_TFormasBasicas._lin("l", [0.34, 0.52, 0.42, 0.56]),
		_TFormasBasicas._lin("I", [0.50, 0.16, 0.54, 0.40, 0.46, 0.62]),
		_TFormasBasicas._lin("I", [0.36, 0.40, 0.54, 0.40, 0.70, 0.36]),
		_TFormasBasicas._lin("h", [0.62, 0.20, 0.72, 0.22]),
	]


# LA DE INSECTO (sin referencia: la carne de insecto no la tiene nadie): una pata de caparazon, a
# segmentos, abierta por la punta con la carne clara asomando -- como una pata de cangrejo.
static func _pata_insecto() -> Array:
	return [
		_TFormasBasicas._tira("s", [0.14, 0.86, 0.34, 0.62], 0.16, 0.14),
		_TFormasBasicas._tira("s", [0.36, 0.60, 0.58, 0.40], 0.15, 0.13),
		_TFormasBasicas._tira("s", [0.60, 0.38, 0.78, 0.22], 0.14, 0.12),
		_TFormasBasicas._elipse("d", 0.35, 0.61, 0.06, 0.06, 10),
		_TFormasBasicas._elipse("d", 0.59, 0.39, 0.055, 0.055, 10),
		_TFormasBasicas._lin("l", [0.14, 0.80, 0.30, 0.60]),
		_TFormasBasicas._lin("l", [0.38, 0.54, 0.54, 0.38]),
		_TFormasBasicas._lin("l", [0.62, 0.32, 0.74, 0.20]),
		_TFormasBasicas._elipse("b", 0.80, 0.20, 0.09, 0.08, 12),
		_TFormasBasicas._elipse("W", 0.79, 0.18, 0.03, 0.03, 6),
	]
