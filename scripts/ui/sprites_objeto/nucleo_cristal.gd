# ============================================================
# NUCLEOS Y CRISTALES: el nucleo, juntas, cristal y puntas
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const _TImagenesSueltas = preload("res://scripts/ui/sprites_objeto/imagenes_sueltas.gd")   # imagenes sueltas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# ============================================================
#  LOS NUCLEOS: UNO POR MONSTRUO
# ============================================================
# Cada nucleo es una ESFERA (las referencias del jefe) con lo que identifica a SU bicho: las orejas y
# la cola de la rata, los colmillos del jabali, los cuernos del minotauro, el ojo de la aberracion...
# El color es el del .tres del nucleo. Lo pidio el jefe asi, uno a uno y no por familias: "quedan
# mas god".
#
# El orden importa: lo que va DETRAS de la bola (colas, alas, patas, tentaculos) se pinta antes; la
# bola despues; su textura "dentro" de ella; y lo que va DELANTE (coronas, cuernos, colmillos) al final.
const NUC_C := Vector2(0.5, 0.54)
const NUC_R := 0.31


static func _nucleo(bicho: String) -> Array:
	var out: Array = []
	var c: Vector2 = NUC_C
	match bicho:
		"rata", "rey_rata":
			out.append(_TFormasBasicas._tira("P", [0.74, 0.70, 0.86, 0.76, 0.90, 0.88, 0.80, 0.92], 0.05, 0.02))
			for ox in [0.32, 0.68]:
				out.append(_TFormasBasicas._elipse("P", ox, 0.28, 0.09, 0.09, 12))
				out.append(_TFormasBasicas._elipse("p", ox, 0.29, 0.05, 0.05, 10))
			_TImagenesSueltas._bola(out, false)
			_TImagenesSueltas._pelo(out)
			if bicho == "rey_rata":
				_TImagenesSueltas._corona(out, 0.16)
		"slime", "rey_slime", "slime_abisal":
			# GELATINA con el NUCLEO de verdad flotando dentro: una bola mas oscura en el centro.
			_TImagenesSueltas._gotas(out)
			_TImagenesSueltas._bola(out, true)
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("s", 0.54, 0.60, 0.10, 0.10, 14)))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.55, 0.61, 0.06, 0.06, 10)))
			if bicho == "slime_abisal":
				for m in [[0.38, 0.62], [0.64, 0.46], [0.46, 0.74], [0.70, 0.64]]:
					out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("W", m[0], m[1], 0.012, 0.012, 4)))
			if bicho == "rey_slime":
				_TImagenesSueltas._corona(out, 0.14)
		"venenoso":
			# baba toxica: burbujas que REVIENTAN por encima del borde, y gotas
			_TImagenesSueltas._gotas(out)
			_TImagenesSueltas._bola(out, true)
			for b in [[0.40, 0.25, 0.05], [0.56, 0.22, 0.04], [0.66, 0.30, 0.03]]:
				out.append(_TFormasBasicas._elipse("l", b[0], b[1], b[2], b[2], 10))
			for b in [[0.60, 0.62, 0.05], [0.44, 0.68, 0.035], [0.66, 0.44, 0.03]]:
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", b[0], b[1], b[2], b[2], 10)))
		"fuego":
			# ROCA DE LAVA: placas oscuras con las JUNTAS ENCENDIDAS (la referencia del jefe). La bola se
			# pinta entera de lava y las placas encima, dejando las juntas a la vista.
			out.append(_TFormasBasicas._elipse("L", c.x, c.y, NUC_R + 0.04, NUC_R + 0.04, 32))
			out.append(_TFormasBasicas._elipse("K", c.x - 0.02, c.y - 0.02, NUC_R * 0.7, NUC_R * 0.7, 24))
			var placas: Array = [
				[0.30, 0.34, 0.44, 0.26, 0.48, 0.40, 0.36, 0.46],
				[0.50, 0.26, 0.66, 0.30, 0.64, 0.42, 0.52, 0.40],
				[0.22, 0.52, 0.34, 0.50, 0.40, 0.62, 0.26, 0.68],
				[0.40, 0.46, 0.54, 0.46, 0.58, 0.60, 0.44, 0.62],
				[0.60, 0.46, 0.76, 0.44, 0.78, 0.60, 0.64, 0.62],
				[0.32, 0.72, 0.46, 0.68, 0.50, 0.82, 0.38, 0.84],
				[0.52, 0.68, 0.66, 0.68, 0.64, 0.80, 0.54, 0.82],
				[0.70, 0.66, 0.78, 0.64, 0.72, 0.76],
				[0.24, 0.42, 0.28, 0.36, 0.34, 0.46, 0.24, 0.48],
			]
			for pl in placas:
				out.append(_TImagenesSueltas._sobre({"p": _TFormasBasicas.P(pl), "t": "d"}))
				# la cara de arriba de cada placa, en luz: las placas son roca, no manchas planas
				var p0: Vector2 = Vector2(pl[0], pl[1])
				var p1: Vector2 = Vector2(pl[2], pl[3])
				out.append(_TFormasBasicas._lin("s", [p0.x + 0.01, p0.y + 0.01, p1.x - 0.01, p1.y + 0.01]))
		"profundo":
			# AGUA: la bola azul con olas claras cruzandola y el fondo mas hondo abajo
			_TImagenesSueltas._bola(out, true)
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.14, 0.64, 0.30, 0.60, 0.46, 0.64, 0.62, 0.60, 0.86, 0.64, 0.86, 0.90, 0.14, 0.90])))
			out.append(_TFormasBasicas._lin("h", [0.24, 0.60, 0.32, 0.56, 0.42, 0.60]))
			out.append(_TFormasBasicas._lin("l", [0.50, 0.58, 0.60, 0.54, 0.70, 0.58]))
			out.append(_TFormasBasicas._lin("l", [0.30, 0.74, 0.44, 0.70, 0.56, 0.74]))
		"sanguijuela":
			# CARNE con la BOCA de la sanguijuela: un anillo de dientes
			_TImagenesSueltas._bola(out, true)
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("o", 0.52, 0.58, 0.11, 0.11, 16)))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("R", 0.52, 0.58, 0.06, 0.06, 12)))
			for k in 8:
				var a: float = TAU * float(k) / 8.0
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("I", 0.52 + cos(a) * 0.085, 0.58 + sin(a) * 0.085, 0.015, 0.015, 4)))
		"jabali":
			# LA CRESTA de cerdas por detras y los COLMILLOS por delante
			out.append(_TFormasBasicas._pol("d", [0.30, 0.34, 0.34, 0.16, 0.40, 0.26, 0.46, 0.12, 0.52, 0.24, 0.58, 0.12,
				0.62, 0.26, 0.68, 0.18, 0.70, 0.36]))
			_TImagenesSueltas._bola(out, false)
			_TImagenesSueltas._pelo(out)
			out.append(_TFormasBasicas._tira("I", [0.38, 0.74, 0.30, 0.66, 0.30, 0.54], 0.06, 0.02))
			out.append(_TFormasBasicas._tira("I", [0.62, 0.74, 0.70, 0.66, 0.70, 0.54], 0.06, 0.02))
		"bestia":
			# BANDAS DE ARMADURA, como un armadillo
			_TImagenesSueltas._bola(out, true)
			for i in 5:
				var y: float = 0.32 + 0.09 * float(i)
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.10, y, 0.90, y, 0.90, y + 0.025, 0.10, y + 0.025])))
				out.append(_TFormasBasicas._lin("o", [0.12, y + 0.045, 0.88, y + 0.045]))
		"minotauro":
			# LOS CUERNOS y el ARO de la nariz
			_TImagenesSueltas._bola(out, false)
			_TImagenesSueltas._pelo(out)
			out.append(_TFormasBasicas._tira("I", [0.30, 0.34, 0.18, 0.26, 0.14, 0.12], 0.08, 0.02))
			out.append(_TFormasBasicas._tira("I", [0.70, 0.34, 0.82, 0.26, 0.86, 0.12], 0.08, 0.02))
			out.append(_TFormasBasicas._lin("i", [0.28, 0.32, 0.18, 0.24]))
			out.append(_TFormasBasicas._lin("i", [0.72, 0.32, 0.82, 0.24]))
			out.append(_TFormasBasicas._lin("g", [0.46, 0.74, 0.46, 0.80, 0.50, 0.83, 0.54, 0.80, 0.54, 0.74]))
		"trent":
			out.append(_TFormasBasicas._pol("s", [0.72, 0.42, 0.88, 0.28, 0.92, 0.32, 0.78, 0.48]))
			out.append(_TFormasBasicas._pol("F", [0.86, 0.28, 0.84, 0.14, 0.94, 0.10, 0.94, 0.24]))
			_TImagenesSueltas._bola(out, false)
			for g in [[0.30, 0.30, 0.25, 0.54, 0.30, 0.78], [0.44, 0.24, 0.40, 0.54, 0.44, 0.86],
					[0.58, 0.24, 0.60, 0.54, 0.56, 0.86], [0.70, 0.32, 0.74, 0.54, 0.68, 0.78]]:
				out.append(_TFormasBasicas._lin("d", g))
			out.append(_TFormasBasicas._lin("l", [0.36, 0.30, 0.33, 0.48]))
		"gargola":
			# PIEDRA con dos ALAS de piedra asomando por los lados
			for s in [-1.0, 1.0]:
				out.append(_TFormasBasicas._pol("s", [0.5 + s * 0.22, 0.40, 0.5 + s * 0.46, 0.22, 0.5 + s * 0.44, 0.36,
					0.5 + s * 0.48, 0.46, 0.5 + s * 0.40, 0.50, 0.5 + s * 0.42, 0.60, 0.5 + s * 0.26, 0.60]))
			_TImagenesSueltas._bola(out, false)
			_juntas(out, false)
		"golem":
			# ARCILLA agrietada con una RUNA encendida en el centro: lo que lo mueve
			_TImagenesSueltas._bola(out, false)
			out.append(_TFormasBasicas._lin("d", [0.30, 0.40, 0.38, 0.46, 0.36, 0.56]))
			out.append(_TFormasBasicas._lin("d", [0.64, 0.36, 0.62, 0.46, 0.70, 0.52]))
			out.append(_TFormasBasicas._lin("K", [0.50, 0.44, 0.50, 0.66]))
			out.append(_TFormasBasicas._lin("K", [0.44, 0.50, 0.50, 0.44, 0.56, 0.50]))
			out.append(_TFormasBasicas._lin("K", [0.44, 0.62, 0.56, 0.62]))
		"coloso":
			# BLOQUES DE PIEDRA con el CORAZON brillando por la junta del centro
			_TImagenesSueltas._bola(out, false)
			_juntas(out, true)
		"arana":
			# OCHO PATAS por detras y el racimo de OJOS rojos delante
			for s in [-1.0, 1.0]:
				for i in 4:
					var y2: float = 0.36 + 0.10 * float(i)
					out.append(_TFormasBasicas._tira("d", [0.5 + s * 0.20, y2, 0.5 + s * 0.40, y2 - 0.10, 0.5 + s * 0.48,
						y2 + 0.06], 0.045, 0.02))
			_TImagenesSueltas._bola(out, true)
			for e in [[0.44, 0.40, 0.04], [0.56, 0.40, 0.04], [0.40, 0.48, 0.025], [0.60, 0.48, 0.025],
					[0.47, 0.50, 0.02], [0.53, 0.50, 0.02]]:
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("R", e[0], e[1], e[2], e[2], 8)))
		"escarabajo":
			# LOS ELITROS: la costura del medio y un brillo duro en cada mitad
			_TImagenesSueltas._bola(out, true)
			out.append(_TFormasBasicas._lin("o", [0.50, 0.24, 0.51, 0.84]))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.62, 0.40, 0.04, 0.06, 10)))
			out.append(_TFormasBasicas._lin("v", [0.30, 0.54, 0.36, 0.70]))
			out.append(_TFormasBasicas._lin("v", [0.64, 0.60, 0.68, 0.72]))
		"ciempies":
			# SEGMENTOS en anillo y PATITAS por los lados
			for s in [-1.0, 1.0]:
				for i in 5:
					var y3: float = 0.34 + 0.09 * float(i)
					out.append(_TFormasBasicas._tira("d", [0.5 + s * 0.28, y3, 0.5 + s * 0.42, y3 + 0.04], 0.035, 0.02))
			_TImagenesSueltas._bola(out, true)
			for i in 5:
				var y4: float = 0.32 + 0.09 * float(i)
				out.append(_TFormasBasicas._lin("o", [0.20, y4, 0.50, y4 + 0.03, 0.80, y4]))
		"segadora":
			# el FILO de la guadaña asomando por detras
			out.append(_TFormasBasicas._tira("l", [0.64, 0.40, 0.80, 0.22, 0.94, 0.20, 0.96, 0.30], 0.08, 0.02))
			out.append(_TFormasBasicas._lin("h", [0.72, 0.28, 0.82, 0.20, 0.92, 0.20]))
			_TImagenesSueltas._bola(out, true)
			out.append(_TFormasBasicas._lin("d", [0.30, 0.48, 0.50, 0.44, 0.70, 0.50]))
			out.append(_TFormasBasicas._lin("d", [0.32, 0.64, 0.50, 0.62, 0.68, 0.66]))
		"polilla":
			# PELUSA con dos ANTENAS de pluma y el polvo de sus alas
			for s in [-1.0, 1.0]:
				out.append(_TFormasBasicas._tira("s", [0.5 + s * 0.08, 0.26, 0.5 + s * 0.18, 0.12, 0.5 + s * 0.24, 0.06], 0.03, 0.02))
				for k in 3:
					var yy: float = 0.10 + 0.05 * float(k)
					var xx: float = 0.5 + s * (0.16 + 0.03 * float(2 - k))
					out.append(_TFormasBasicas._lin("s", [xx, yy, xx + s * 0.05, yy - 0.02]))
			_TImagenesSueltas._bola(out, false)
			_TImagenesSueltas._pelo(out)
			for m in [[0.36, 0.52], [0.62, 0.40], [0.56, 0.68], [0.42, 0.34]]:
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", m[0], m[1], 0.02, 0.02, 6)))
		"chillon":
			# PELO con dos ALAS de murcielago abiertas
			for s in [-1.0, 1.0]:
				out.append(_TFormasBasicas._pol("d", [0.5 + s * 0.24, 0.40, 0.5 + s * 0.46, 0.26, 0.5 + s * 0.48, 0.52,
					0.5 + s * 0.42, 0.46, 0.5 + s * 0.38, 0.60, 0.5 + s * 0.32, 0.52, 0.5 + s * 0.28, 0.62]))
				out.append(_TFormasBasicas._lin("s", [0.5 + s * 0.28, 0.42, 0.5 + s * 0.44, 0.30]))
			for ox in [0.38, 0.62]:
				out.append(_TFormasBasicas._pol("b", [ox - 0.06, 0.30, ox, 0.14, ox + 0.06, 0.30]))
			_TImagenesSueltas._bola(out, false)
			_TImagenesSueltas._pelo(out)
		"acechador":
			# UN OJO de fiera con la PUPILA RASGADA
			_TImagenesSueltas._bola(out, true)
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("E", 0.52, 0.54, 0.14, 0.08, 16)))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._pol("o", [0.515, 0.47, 0.53, 0.47, 0.535, 0.61, 0.51, 0.61])))
			out.append(_TFormasBasicas._lin("W", [0.44, 0.52, 0.46, 0.51]))
		"aberracion":
			# TENTACULOS por debajo y UN OJO enorme
			for t in [[0.34, 0.76, 0.26, 0.86, 0.30, 0.94], [0.50, 0.80, 0.52, 0.92, 0.46, 0.97],
					[0.66, 0.76, 0.76, 0.84, 0.74, 0.94]]:
				out.append(_TFormasBasicas._tira("s", t, 0.07, 0.02))
			_TImagenesSueltas._bola(out, true)
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("W", 0.52, 0.52, 0.14, 0.13, 18)))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("R", 0.54, 0.53, 0.07, 0.07, 12)))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("o", 0.55, 0.54, 0.03, 0.03, 8)))
		"miconido":
			# UNA SETA: el pie claro y el sombrero con motas
			out.append(_TFormasBasicas._pol("x", [0.42, 0.56, 0.58, 0.56, 0.60, 0.86, 0.40, 0.86]))
			out.append(_TFormasBasicas._pol("w", [0.42, 0.56, 0.52, 0.56, 0.52, 0.86, 0.40, 0.86]))
			out.append(_TFormasBasicas._pol("s", [0.14, 0.60, 0.18, 0.40, 0.30, 0.24, 0.50, 0.16, 0.70, 0.24, 0.82, 0.40,
				0.86, 0.60]))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._pol("b", [0.16, 0.56, 0.20, 0.40, 0.32, 0.26, 0.50, 0.18, 0.66, 0.24, 0.74,
				0.38, 0.70, 0.54])))
			out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.38, 0.32, 0.10, 0.06, 12)))
			for m in [[0.34, 0.40, 0.05], [0.54, 0.28, 0.04], [0.66, 0.46, 0.05], [0.46, 0.50, 0.03]]:
				out.append(_TImagenesSueltas._sobre(_TFormasBasicas._elipse("m", m[0], m[1], m[2], m[2] * 0.85, 10)))
		_:
			_TImagenesSueltas._bola(out, true)
	return out


# Las JUNTAS de una bola de piedra (la de "stones" de la referencia), con luz en cada cara. Con
# 'corazon', la junta del centro brilla: el coloso tiene algo vivo dentro.
static func _juntas(out: Array, corazon: bool) -> void:
	for g in [[0.20, 0.50, 0.34, 0.52, 0.44, 0.42, 0.44, 0.24],
			[0.44, 0.42, 0.60, 0.50, 0.74, 0.36],
			[0.34, 0.52, 0.36, 0.68, 0.22, 0.74],
			[0.36, 0.68, 0.54, 0.70, 0.60, 0.50],
			[0.54, 0.70, 0.60, 0.86],
			[0.60, 0.50, 0.84, 0.62]]:
		out.append(_TFormasBasicas._lin("o", g))
	for g in [[0.26, 0.46, 0.32, 0.44], [0.50, 0.36, 0.56, 0.38], [0.42, 0.58, 0.48, 0.58]]:
		out.append(_TFormasBasicas._lin("h", g))
	if corazon:
		out.append(_TFormasBasicas._lin("K", [0.44, 0.44, 0.52, 0.49, 0.60, 0.51]))
		out.append(_TFormasBasicas._lin("L", [0.36, 0.54, 0.36, 0.66, 0.52, 0.69]))


# EL CRISTAL: un racimo que CRECE con el tier. 'i' = 0..9 (la posicion dentro de su tanda de diez) y
# 'cal' el estado. El T1 es un cristalito suelto y pequeño; cada tier suma tamaño, y cada dos una
# punta mas al racimo. El intacto sale un punto mas grande, el dañado un punto mas chico.
static func _cristal(i: int, cal: int) -> Array:
	# PEQUEÑO PERO LEGIBLE: el T1 empezaba en 0,40 y en la celda era una astilla que no se veia. Ahora
	# arranca en algo mas de la mitad de la caja y es lo GORDO (y las puntas de alrededor) lo que crece.
	var esc: float = 0.60 + 0.04 * float(i)
	match cal:
		Cristal.Calidad.INTACTO: esc *= 1.05
		Cristal.Calidad.DANADO, Cristal.Calidad.ROTO: esc *= 0.90
	var ancho: float = 0.26 + 0.012 * float(i)
	var n: int = 1 + i / 2   # 1..5 puntas
	# CENTRADO EN VERTICAL: el pie baja lo justo para que el racimo quede en medio de la caja, sea del
	# tamaño que sea (pegado abajo, el T1 flotaba en un hueco vacio).
	var pie: float = 0.5 + 0.80 * esc * 0.5
	var out: Array = []
	# Las de los LADOS primero (van detras), cada vez mas abiertas y mas bajas; la grande al final.
	var lados: Array = []
	for k in range(1, n):
		var paso: int = (k + 1) / 2
		var s: float = -1.0 if k % 2 == 1 else 1.0
		lados.append({"x": 0.5 + s * 0.12 * float(paso) * esc / 0.7, "ang": s * 0.38 * float(paso),
			"alto": 0.62 - 0.12 * float(paso), "ancho": ancho * 0.8})
	lados.reverse()
	for p in lados:
		out.append_array(_punta(p["x"], pie, p["ancho"] * esc, p["alto"] * esc, p["ang"]))
	out.append_array(_punta(0.5, pie, ancho * esc, 0.80 * esc, 0.0))
	return out


# Una punta de cristal: prisma de seis caras visto de lado -- cara izquierda en luz, derecha en
# sombra, y el pico partido en brillo y base. 'x,y' es el pie; 'ang' la inclina desde ahi.
static func _punta(x: float, y: float, ancho: float, alto: float, ang: float) -> Array:
	var gira := func(px: float, py: float) -> Vector2:
		return Vector2(x, y) + Vector2(px, py).rotated(ang)
	var a: float = ancho * 0.5
	var bi: Vector2 = gira.call(-a, 0.0)
	var bd: Vector2 = gira.call(a, 0.0)
	var bc: Vector2 = gira.call(0.0, 0.0)
	var hi: Vector2 = gira.call(-a, -alto * 0.70)
	var hd: Vector2 = gira.call(a, -alto * 0.70)
	var hc: Vector2 = gira.call(0.0, -alto * 0.74)
	var pico: Vector2 = gira.call(0.0, -alto)
	return [
		{"p": PackedVector2Array([bi, hi, hc, bc]), "t": "l"},
		{"p": PackedVector2Array([bc, hc, hd, bd]), "t": "s"},
		{"p": PackedVector2Array([hi, pico, hc]), "t": "h"},
		{"p": PackedVector2Array([hc, pico, hd]), "t": "b"},
		{"l": PackedVector2Array([gira.call(-a * 0.45, -alto * 0.10), gira.call(-a * 0.45, -alto * 0.62)]), "t": "h"},
	]
