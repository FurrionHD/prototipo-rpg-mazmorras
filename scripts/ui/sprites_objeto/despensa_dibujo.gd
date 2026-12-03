# ============================================================
# LA DESPENSA, LA BABA Y EL CARBON
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# ============================================================
#  LA DESPENSA (la referencia de verduras del jefe, y el resto de la alacena)
# ============================================================
static func _despensa(id: String) -> Array:
	match id:
		"tomate":
			return [
				_TFormasBasicas._elipse("b", 0.50, 0.56, 0.32, 0.28, 24),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.55, 0.62, 0.28, 0.24, 22)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.47, 0.52, 0.24, 0.20, 20)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.36, 0.46, 0.05, 0.04, 8)),
				_TFormasBasicas._pol("F", [0.34, 0.30, 0.44, 0.32, 0.50, 0.22, 0.56, 0.32, 0.66, 0.30, 0.58, 0.38, 0.50, 0.36, 0.42, 0.38]),
				_TFormasBasicas._tira("f", [0.50, 0.30, 0.52, 0.18], 0.04, 0.03),
			]
		"pimiento":
			return [
				_TFormasBasicas._pol("b", [0.26, 0.34, 0.40, 0.28, 0.50, 0.32, 0.60, 0.28, 0.74, 0.34, 0.76, 0.60, 0.70, 0.84,
					0.58, 0.90, 0.50, 0.84, 0.42, 0.90, 0.30, 0.84, 0.24, 0.60]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.58, 0.30, 0.76, 0.34, 0.78, 0.60, 0.70, 0.86, 0.56, 0.90])),
				_TFormasBasicas._lin("d", [0.50, 0.36, 0.50, 0.80]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("h", [0.32, 0.40, 0.36, 0.38, 0.38, 0.62, 0.34, 0.64])),
				_TFormasBasicas._tira("f", [0.50, 0.30, 0.54, 0.14, 0.62, 0.10], 0.06, 0.04),
				_TFormasBasicas._pol("F", [0.40, 0.30, 0.60, 0.30, 0.56, 0.34, 0.44, 0.34]),
			]
		"zanahoria":
			return [
				_TFormasBasicas._pol("F", [0.66, 0.30, 0.70, 0.08, 0.76, 0.26]),
				_TFormasBasicas._pol("F", [0.70, 0.32, 0.88, 0.12, 0.84, 0.30]),
				_TFormasBasicas._pol("f", [0.72, 0.34, 0.92, 0.30, 0.82, 0.38]),
				_TFormasBasicas._tira("b", [0.72, 0.34, 0.16, 0.88], 0.20, 0.03),
				_TFormasBasicas._tira("l", [0.66, 0.34, 0.20, 0.82], 0.05, 0.01),
				_TFormasBasicas._lin("s", [0.54, 0.44, 0.60, 0.50]),
				_TFormasBasicas._lin("s", [0.42, 0.56, 0.48, 0.62]),
				_TFormasBasicas._lin("s", [0.30, 0.68, 0.35, 0.72]),
			]
		"patata":
			return [
				_TFormasBasicas._pol("b", [0.16, 0.50, 0.24, 0.32, 0.44, 0.24, 0.66, 0.26, 0.84, 0.38, 0.86, 0.58, 0.72, 0.74,
					0.48, 0.78, 0.26, 0.72]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.20, 0.64, 0.50, 0.70, 0.80, 0.60, 0.86, 0.60, 0.72, 0.76, 0.48, 0.80, 0.24, 0.74])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.40, 0.36, 0.14, 0.06, 12)),
				_TFormasBasicas._elipse("d", 0.36, 0.50, 0.02, 0.02, 4), _TFormasBasicas._elipse("d", 0.60, 0.44, 0.02, 0.02, 4),
				_TFormasBasicas._elipse("d", 0.66, 0.62, 0.02, 0.02, 4), _TFormasBasicas._elipse("d", 0.44, 0.64, 0.015, 0.015, 4),
			]
		"cebolla", "ajo":
			var ajo: bool = id == "ajo"
			var out: Array = [
				_TFormasBasicas._tira("f" if not ajo else "s", [0.50, 0.30, 0.48, 0.10], 0.06, 0.02),
				_TFormasBasicas._pol("b", [0.50, 0.26, 0.70, 0.40, 0.78, 0.60, 0.70, 0.80, 0.50, 0.86, 0.30, 0.80, 0.22, 0.60, 0.30, 0.40]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.56, 0.30, 0.74, 0.44, 0.78, 0.62, 0.70, 0.82, 0.56, 0.86])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.34, 0.44, 0.40, 0.38, 0.42, 0.66, 0.36, 0.70])),
				_TFormasBasicas._lin("s", [0.50, 0.30, 0.46, 0.60, 0.50, 0.84]),
				_TFormasBasicas._lin("s", [0.40, 0.40, 0.34, 0.62, 0.40, 0.80]),
				_TFormasBasicas._lin("s", [0.62, 0.40, 0.66, 0.62, 0.60, 0.80]),
				_TFormasBasicas._lin("x", [0.44, 0.88, 0.50, 0.92, 0.56, 0.88]),
			]
			return out
		"lechuga":
			return [
				_TFormasBasicas._elipse("s", 0.50, 0.56, 0.34, 0.30, 24),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.47, 0.52, 0.30, 0.26, 22)),
				_TFormasBasicas._elipse("s", 0.28, 0.46, 0.12, 0.12, 12), _TFormasBasicas._elipse("s", 0.72, 0.46, 0.12, 0.12, 12),
				_TFormasBasicas._elipse("b", 0.50, 0.40, 0.18, 0.14, 16),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.46, 0.36, 0.10, 0.07, 12)),
				_TFormasBasicas._lin("l", [0.50, 0.46, 0.50, 0.78]),
				_TFormasBasicas._lin("l", [0.50, 0.60, 0.34, 0.50]),
				_TFormasBasicas._lin("l", [0.50, 0.62, 0.66, 0.52]),
			]
		"puerro_gruta":
			return [
				_TFormasBasicas._tira("w", [0.20, 0.86, 0.50, 0.50], 0.16, 0.15),
				_TFormasBasicas._tira("x", [0.24, 0.88, 0.52, 0.54], 0.05, 0.05),
				_TFormasBasicas._lin("x", [0.16, 0.90, 0.22, 0.94]),
				_TFormasBasicas._pol("b", [0.44, 0.52, 0.56, 0.44, 0.84, 0.08, 0.86, 0.18, 0.62, 0.50]),
				_TFormasBasicas._pol("s", [0.48, 0.50, 0.58, 0.42, 0.70, 0.10, 0.74, 0.16, 0.60, 0.48]),
				_TFormasBasicas._pol("l", [0.52, 0.48, 0.60, 0.44, 0.92, 0.30, 0.90, 0.38, 0.62, 0.52]),
			]
		"tuberculo_palido":
			return [
				_TFormasBasicas._pol("F", [0.40, 0.28, 0.34, 0.08, 0.46, 0.24]),
				_TFormasBasicas._pol("F", [0.50, 0.26, 0.50, 0.04, 0.56, 0.22]),
				_TFormasBasicas._pol("f", [0.58, 0.28, 0.68, 0.10, 0.62, 0.30]),
				_TFormasBasicas._elipse("b", 0.50, 0.52, 0.28, 0.26, 22),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("P", [0.0, 0.0, 1.0, 0.0, 1.0, 0.40, 0.0, 0.40])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.56, 0.58, 0.22, 0.20, 18)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.48, 0.52, 0.18, 0.16, 16)),
				_TFormasBasicas._tira("s", [0.50, 0.76, 0.52, 0.94], 0.05, 0.01),
			]
		"seta_simas":
			return [
				_TFormasBasicas._pol("w", [0.42, 0.50, 0.58, 0.50, 0.62, 0.86, 0.38, 0.86]),
				_TFormasBasicas._pol("x", [0.52, 0.50, 0.58, 0.50, 0.62, 0.86, 0.52, 0.86]),
				_TFormasBasicas._pol("b", [0.14, 0.54, 0.18, 0.36, 0.32, 0.20, 0.50, 0.14, 0.68, 0.20, 0.82, 0.36, 0.86, 0.54]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.60, 0.18, 0.82, 0.36, 0.86, 0.54, 0.62, 0.54])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.38, 0.30, 0.10, 0.06, 12)),
				_TFormasBasicas._lin("d", [0.16, 0.54, 0.84, 0.54]),
			]
		"hongo_azufre":
			var h_out: Array = []
			for rep in [[0.50, 0.30, 0.24], [0.44, 0.52, 0.30], [0.54, 0.74, 0.26]]:
				h_out.append(_TFormasBasicas._elipse("s", rep[0], rep[1] + 0.03, rep[2], rep[2] * 0.40, 18))
				h_out.append(_TFormasBasicas._elipse("b", rep[0] - 0.02, rep[1], rep[2] * 0.92, rep[2] * 0.34, 18))
				h_out.append(_TFormasBasicas._lin("h", [rep[0] - rep[2] * 0.6, rep[1] - 0.02, rep[0] + rep[2] * 0.2, rep[1] - 0.05]))
				h_out.append(_TFormasBasicas._lin("d", [rep[0] - rep[2] * 0.8, rep[1] + 0.05, rep[0] + rep[2] * 0.8, rep[1] + 0.05]))
			return h_out
		"pan":
			return [
				_TFormasBasicas._elipse("s", 0.50, 0.58, 0.38, 0.24, 24),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.48, 0.54, 0.34, 0.20, 22)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.44, 0.48, 0.24, 0.10, 18)),
				_TFormasBasicas._lin("h", [0.30, 0.48, 0.38, 0.40]),
				_TFormasBasicas._lin("h", [0.44, 0.50, 0.52, 0.40]),
				_TFormasBasicas._lin("h", [0.58, 0.52, 0.66, 0.42]),
				_TFormasBasicas._lin("d", [0.18, 0.66, 0.50, 0.78, 0.82, 0.66]),
			]
		"queso":
			return [
				_TFormasBasicas._pol("s", [0.14, 0.60, 0.86, 0.46, 0.86, 0.74, 0.14, 0.86]),
				_TFormasBasicas._pol("b", [0.14, 0.60, 0.62, 0.22, 0.86, 0.46]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.20, 0.58, 0.60, 0.26, 0.64, 0.30, 0.26, 0.60])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.40, 0.68, 0.04, 0.035, 8)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.64, 0.64, 0.05, 0.04, 8)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.26, 0.78, 0.03, 0.03, 6)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.56, 0.40, 0.04, 0.03, 8)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.72, 0.46, 0.03, 0.025, 6)),
			]
		"aceite":
			return [
				_TFormasBasicas._pol("u", [0.43, 0.08, 0.57, 0.08, 0.58, 0.18, 0.42, 0.18]),
				_TFormasBasicas._pol("T", [0.44, 0.18, 0.56, 0.18, 0.56, 0.30, 0.44, 0.30]),
				_TFormasBasicas._pol("T", [0.36, 0.30, 0.64, 0.30, 0.74, 0.46, 0.72, 0.84, 0.28, 0.84, 0.26, 0.46]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("b", [0.0, 0.46, 1.0, 0.46, 1.0, 1.0, 0.0, 1.0])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.0, 0.70, 1.0, 0.70, 1.0, 1.0, 0.0, 1.0])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.0, 0.46, 1.0, 0.46, 1.0, 0.49, 0.0, 0.49])),
				_TFormasBasicas._lin("W", [0.34, 0.40, 0.33, 0.62]),
				_TFormasBasicas._tira("k", [0.30, 0.56, 0.70, 0.56], 0.04, 0.04),
			]
		"piedra_sal":
			return [
				_TFormasBasicas._pol("s", [0.14, 0.66, 0.30, 0.40, 0.56, 0.30, 0.80, 0.40, 0.88, 0.66, 0.66, 0.84, 0.34, 0.84]),
				_TFormasBasicas._pol("h", [0.30, 0.40, 0.56, 0.30, 0.80, 0.40, 0.56, 0.52]),
				_TFormasBasicas._pol("b", [0.14, 0.66, 0.30, 0.40, 0.56, 0.52, 0.52, 0.80, 0.34, 0.84]),
				_TFormasBasicas._pol("l", [0.56, 0.52, 0.80, 0.40, 0.88, 0.66, 0.66, 0.84, 0.52, 0.80]),
				_TFormasBasicas._lin("W", [0.36, 0.42, 0.50, 0.36]),
				_TFormasBasicas._elipse("W", 0.24, 0.28, 0.015, 0.015, 4),
			]
		# LA FRUTA (22/09/2026), con el mismo corte que el tomate: la bola, su sombra abajo a la derecha,
		# la luz arriba a la izquierda, y lo que la hace ella (el rabito, la hoja, los poros, las puntas).
		"manzana":
			return [
				_TFormasBasicas._elipse("b", 0.38, 0.44, 0.20, 0.18, 18), _TFormasBasicas._elipse("b", 0.62, 0.44, 0.20, 0.18, 18),
				_TFormasBasicas._elipse("b", 0.50, 0.60, 0.32, 0.26, 24),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.58, 0.66, 0.26, 0.20, 22)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.46, 0.54, 0.22, 0.18, 20)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.36, 0.44, 0.08, 0.07, 10)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.34, 0.42, 0.035, 0.03, 6)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.50, 0.30, 0.06, 0.025, 8)),
				_TFormasBasicas._tira("u", [0.50, 0.32, 0.53, 0.12], 0.035, 0.025),
				_TFormasBasicas._pol("F", [0.53, 0.22, 0.66, 0.12, 0.78, 0.14, 0.64, 0.24]),
				_TFormasBasicas._lin("f", [0.55, 0.21, 0.72, 0.15]),
			]
		"naranja":
			var n_out: Array = [
				_TFormasBasicas._elipse("b", 0.50, 0.56, 0.32, 0.30, 24),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.57, 0.63, 0.27, 0.24, 22)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.47, 0.52, 0.23, 0.21, 20)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.39, 0.44, 0.10, 0.08, 12)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.36, 0.41, 0.035, 0.03, 6)),
			]
			for poro in [[0.56, 0.46], [0.64, 0.56], [0.48, 0.66], [0.62, 0.72], [0.34, 0.60], [0.72, 0.44]]:
				n_out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", poro[0], poro[1], 0.012, 0.012, 4)))
			n_out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.50, 0.28, 0.035, 0.025, 6)))
			n_out.append(_TFormasBasicas._pol("F", [0.50, 0.28, 0.62, 0.16, 0.74, 0.18, 0.60, 0.30]))
			n_out.append(_TFormasBasicas._lin("f", [0.52, 0.27, 0.68, 0.18]))
			return n_out
		"limon":
			return [
				_TFormasBasicas._pol("b", [0.08, 0.54, 0.18, 0.40, 0.36, 0.30, 0.64, 0.30, 0.82, 0.40, 0.92, 0.54, 0.82, 0.68,
					0.64, 0.78, 0.36, 0.78, 0.18, 0.68]),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.10, 0.58, 0.92, 0.58, 0.82, 0.70, 0.64, 0.80, 0.36, 0.80, 0.18, 0.70])),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.40, 0.42, 0.16, 0.06, 14)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.32, 0.40, 0.04, 0.02, 6)),
				_TFormasBasicas._elipse("s", 0.05, 0.54, 0.03, 0.03, 6),
				_TFormasBasicas._elipse("d", 0.95, 0.54, 0.025, 0.025, 4),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.58, 0.50, 0.012, 0.012, 4)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.70, 0.60, 0.012, 0.012, 4)),
				Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.46, 0.64, 0.012, 0.012, 4)),
			]
		"uvas":
			# De atras (arriba) hacia delante (abajo): cada uva tapa a las de la fila de antes.
			var u_out: Array = [
				_TFormasBasicas._tira("u", [0.50, 0.28, 0.54, 0.08], 0.035, 0.025),
				_TFormasBasicas._pol("F", [0.54, 0.16, 0.70, 0.08, 0.84, 0.14, 0.70, 0.24]),
				_TFormasBasicas._lin("f", [0.56, 0.16, 0.78, 0.13]),
			]
			for fila in [[0.28, [0.30, 0.50, 0.70]], [0.44, [0.38, 0.58]], [0.46, [0.24, 0.76]],
					[0.60, [0.30, 0.50, 0.68]], [0.76, [0.40, 0.60]], [0.90, [0.50]]]:
				var y: float = fila[0]
				for x in fila[1]:
					u_out.append(_TFormasBasicas._elipse("s", x + 0.01, y + 0.01, 0.105, 0.095, 14))
					u_out.append(_TFormasBasicas._elipse("b", x - 0.005, y - 0.005, 0.085, 0.078, 12))
					u_out.append(_TFormasBasicas._elipse("h", x - 0.035, y - 0.035, 0.022, 0.018, 4))
			return u_out
	return []


# LA BABA: una cupula de gelatina con el pie plano, el brillo arriba a la izquierda y el borde de abajo
# en sombra, con los dos bultitos del pie a los lados (la referencia del jefe). La de FUEGO es la misma
# cupula hecha de LAVA: placas oscuras con las juntas encendidas.
static func _baba(lava: bool) -> Array:
	var cupula: Array = [0.14, 0.80, 0.15, 0.62, 0.22, 0.46, 0.34, 0.35, 0.50, 0.31, 0.66, 0.35,
		0.78, 0.46, 0.85, 0.62, 0.86, 0.80]
	var out: Array = [
		_TFormasBasicas._pol("s", [0.06, 0.82, 0.12, 0.72, 0.18, 0.82]),
		_TFormasBasicas._pol("s", [0.82, 0.82, 0.88, 0.72, 0.94, 0.82]),
	]
	if lava:
		out.append(_TFormasBasicas._pol("L", cupula))
		for pl in [[0.24, 0.52, 0.34, 0.40, 0.46, 0.42, 0.42, 0.56, 0.28, 0.60],
				[0.50, 0.38, 0.64, 0.38, 0.72, 0.50, 0.58, 0.54],
				[0.20, 0.66, 0.36, 0.64, 0.40, 0.78, 0.18, 0.78],
				[0.46, 0.60, 0.62, 0.60, 0.66, 0.78, 0.44, 0.78],
				[0.70, 0.56, 0.82, 0.60, 0.82, 0.78, 0.72, 0.78]]:
			out.append(Mod._TImagenesSueltas._sobre({"p": _TFormasBasicas.P(pl), "t": "d"}))
		out.append(_TFormasBasicas._lin("K", [0.42, 0.58, 0.46, 0.44, 0.50, 0.40]))
		out.append(_TFormasBasicas._lin("K", [0.40, 0.62, 0.44, 0.76]))
		return out
	out.append(_TFormasBasicas._pol("b", cupula))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.10, 0.70, 0.90, 0.70, 0.90, 0.84, 0.10, 0.84])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("d", [0.10, 0.77, 0.90, 0.77, 0.90, 0.84, 0.10, 0.84])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.42, 0.46, 0.20, 0.10, 16)))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("h", [0.30, 0.46, 0.34, 0.40, 0.44, 0.36, 0.46, 0.39, 0.36, 0.44])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("W", 0.30, 0.52, 0.02, 0.02, 4)))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.64, 0.56, 0.025, 0.025, 6)))
	return out


# EL CARBON MINERAL: como un mineral pero NEGRO y con otra forma (lo pidio el jefe): no un pedrusco
# sino un MONTON de terrones tallados, con los cantos brillantes que tiene el carbon de verdad.
static func _carbon() -> Array:
	var out: Array = []
	for t in [
			# [x, y, escala] de cada terron, de atras adelante
			[0.62, 0.40, 0.95], [0.34, 0.46, 0.90], [0.52, 0.66, 1.0], [0.24, 0.72, 0.60], [0.80, 0.72, 0.55]]:
		var x: float = t[0]
		var y: float = t[1]
		var k: float = float(t[2]) * 0.20
		out.append(_TFormasBasicas._pol("s", [x - k, y + k * 0.3, x - k * 0.6, y - k * 0.8, x + k * 0.3, y - k, x + k,
			y - k * 0.2, x + k * 0.8, y + k * 0.8, x - k * 0.2, y + k]))
		out.append(_TFormasBasicas._pol("l", [x - k, y + k * 0.3, x - k * 0.6, y - k * 0.8, x + k * 0.3, y - k, x, y]))
		out.append(_TFormasBasicas._pol("b", [x, y, x + k * 0.3, y - k, x + k, y - k * 0.2]))
		out.append(_TFormasBasicas._lin("h", [x - k * 0.55, y - k * 0.7, x + k * 0.25, y - k * 0.92]))
	return out


# EL CARBON DE MADERA: dos palos carbonizados, con el corte negro agrietado y alguna brasa: es madera
# quemada, no piedra, y a primera vista tiene que notarse la diferencia con el mineral.
static func _carbon_vegetal() -> Array:
	var out: Array = []
	for pal in [[0.20, 0.44, 0.78, 0.30], [0.16, 0.72, 0.80, 0.56]]:
		out.append(_TFormasBasicas._tira("b", [pal[0], pal[1], pal[2], pal[3]], 0.20, 0.18))
		out.append(_TFormasBasicas._tira("l", [pal[0] + 0.02, pal[1] - 0.06, pal[2], pal[3] - 0.06], 0.05, 0.04))
		out.append(_TFormasBasicas._elipse("s", pal[0], pal[1], 0.09, 0.10, 12))
		out.append(_TFormasBasicas._elipse("d", pal[0], pal[1], 0.05, 0.06, 10))
		out.append(_TFormasBasicas._lin("o", [pal[0] + 0.14, pal[1] - 0.03, pal[0] + 0.30, pal[1] - 0.06]))
		out.append(_TFormasBasicas._lin("o", [pal[0] + 0.30, pal[1] + 0.02, pal[0] + 0.46, pal[1] - 0.02]))
	out.append(_TFormasBasicas._elipse("L", 0.62, 0.60, 0.02, 0.02, 6))
	out.append(_TFormasBasicas._elipse("K", 0.40, 0.38, 0.015, 0.015, 4))
	return out
