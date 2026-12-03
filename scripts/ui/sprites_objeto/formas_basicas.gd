# ============================================================
# FORMAS BASICAS: runa, poligonos, lineas, tiras, elipses, minerales, lingotes, chapas, hebillas, tablones, cuero, correas, cuerdas, flechas y virotes
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# LA RUNA (08/10/2026, PROVISIONAL hasta su visto bueno): una piedra plana de canto redondeado con un glifo tallado
# que brilla del color de su mutante (la veta).
static func _runa() -> Array:
	var out: Array = []
	var piedra: Array = [0.22, 0.30, 0.42, 0.18, 0.70, 0.22, 0.84, 0.40, 0.80, 0.70, 0.60, 0.84, 0.32, 0.80, 0.16, 0.58]
	out.append(_pol("b", piedra))
	out.append(_pol("l", [0.22, 0.30, 0.42, 0.18, 0.70, 0.22, 0.62, 0.30, 0.40, 0.28, 0.26, 0.38]))
	out.append(_pol("s", [0.80, 0.70, 0.60, 0.84, 0.32, 0.80, 0.36, 0.74, 0.58, 0.77, 0.75, 0.64]))
	out.append(_lin("h", [0.50, 0.30, 0.50, 0.72]))
	out.append(_lin("h", [0.50, 0.40, 0.66, 0.50]))
	out.append(_lin("h", [0.50, 0.52, 0.34, 0.62]))
	return out


static func P(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, v.size() - 1, 2):
		out.append(Vector2(float(v[i]), float(v[i + 1])))
	return out


static func _pol(t: String, v: Array) -> Dictionary:
	return {"p": P(v), "t": t}


static func _lin(t: String, v: Array) -> Dictionary:
	return {"l": P(v), "t": t}


# Una TIRA con grosor a lo largo de una polilinea: colas, patas, tentaculos, antenas. El grosor va de
# 'a0' en la punta de salida a 'a1' en la de llegada, asi una cola nace gorda y acaba en punta.
static func _tira(t: String, v: Array, a0: float, a1: float) -> Dictionary:
	var pts: PackedVector2Array = P(v)
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for i in pts.size():
		var dir: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var nn := Vector2(-dir.y, dir.x)
		var a: float = lerpf(a0, a1, float(i) / float(maxi(pts.size() - 1, 1))) * 0.5
		izq.append(pts[i] + nn * a)
		der.append(pts[i] - nn * a)
	der.reverse()
	izq.append_array(der)
	return {"p": izq, "t": t}


# Una elipse como poligono (para lo redondo: anillas, ruedas de correa).
static func _elipse(t: String, cx: float, cy: float, rx: float, ry: float, n: int = 20) -> Dictionary:
	var out := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		out.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return {"p": out, "t": t}


# EL MINERAL: todo de mineral, sin trozos de roca (asi lo pidio el jefe: sobre el material entero se
# dibujan bien las grietas del estado). Un pedrusco tallado en caras, con la luz de arriba a la
# izquierda. Las tres variantes NO son "lo mismo mas oscuro":
#   0 bruto    -> el pedrusco y un par de esquirlas sueltas al pie
#   1 veteado  -> el mismo pedrusco cruzado por vetas de otro color
#   2 profundo -> ya no es un pedrusco: un racimo de puntas talladas, mas brillante
static func _mineral(variante: int) -> Array:
	if variante == 2:
		return [
			_pol("d", [0.14, 0.86, 0.22, 0.72, 0.80, 0.72, 0.88, 0.86, 0.76, 0.93, 0.24, 0.93]),
			# las dos puntas de atras
			_pol("l", [0.16, 0.76, 0.20, 0.44, 0.30, 0.34, 0.31, 0.76]),
			_pol("s", [0.30, 0.34, 0.40, 0.46, 0.40, 0.76, 0.31, 0.76]),
			_pol("l", [0.60, 0.76, 0.64, 0.38, 0.74, 0.26, 0.74, 0.76]),
			_pol("s", [0.74, 0.26, 0.86, 0.42, 0.84, 0.76, 0.74, 0.76]),
			# la grande del centro
			_pol("h", [0.33, 0.82, 0.37, 0.28, 0.50, 0.07, 0.50, 0.82]),
			_pol("b", [0.50, 0.07, 0.63, 0.28, 0.66, 0.82, 0.50, 0.82]),
			_lin("W", [0.43, 0.26, 0.49, 0.13]),
			# y una chica delante
			_pol("l", [0.22, 0.90, 0.26, 0.68, 0.34, 0.60, 0.36, 0.90]),
			_pol("s", [0.34, 0.60, 0.45, 0.70, 0.43, 0.90, 0.36, 0.90]),
			_pol("l", [0.62, 0.90, 0.66, 0.74, 0.72, 0.68, 0.73, 0.90]),
			_pol("d", [0.72, 0.68, 0.80, 0.76, 0.79, 0.90, 0.73, 0.90]),
		]
	var f: Array = [
		_pol("h", [0.14, 0.60, 0.26, 0.34, 0.46, 0.13, 0.50, 0.50]),
		_pol("l", [0.46, 0.13, 0.64, 0.19, 0.82, 0.42, 0.50, 0.50]),
		_pol("s", [0.82, 0.42, 0.88, 0.70, 0.64, 0.72, 0.50, 0.50]),
		_pol("b", [0.14, 0.60, 0.50, 0.50, 0.64, 0.72, 0.72, 0.86, 0.24, 0.86]),
		_pol("d", [0.64, 0.72, 0.88, 0.70, 0.72, 0.86]),
		# las esquirlas del pie
		_pol("l", [0.04, 0.82, 0.10, 0.70, 0.20, 0.70, 0.17, 0.81]),
		_pol("s", [0.04, 0.82, 0.17, 0.81, 0.22, 0.93, 0.06, 0.93]),
		_pol("l", [0.70, 0.85, 0.80, 0.76, 0.90, 0.80, 0.83, 0.87]),
		_pol("d", [0.70, 0.85, 0.83, 0.87, 0.90, 0.80, 0.93, 0.93, 0.72, 0.94]),
	]
	if variante == 1:
		f.append(_lin("v", [0.18, 0.56, 0.34, 0.54, 0.50, 0.60, 0.66, 0.56, 0.86, 0.62]))
		f.append(_lin("v", [0.34, 0.26, 0.42, 0.36, 0.38, 0.47]))
		f.append(_lin("v", [0.58, 0.26, 0.66, 0.38, 0.74, 0.44]))
		f.append(_lin("v", [0.30, 0.74, 0.44, 0.70, 0.56, 0.80]))
	return f


# EL LINGOTE: dos barras apiladas, la de atras en sombra. Cara de arriba en luz con su filo de
# brillo, frontal a su color y el labio de abajo en sombra.
static func _lingote() -> Array:
	var out: Array = []
	for n in 2:
		var dx: float = 0.07 if n == 0 else 0.0
		var dy: float = -0.16 if n == 0 else 0.06
		var top: String = "b" if n == 0 else "l"
		var fr: String = "s" if n == 0 else "b"
		out.append(_pol(top, [0.30 + dx, 0.34 + dy, 0.72 + dx, 0.34 + dy, 0.82 + dx, 0.48 + dy, 0.20 + dx, 0.48 + dy]))
		out.append(_pol(fr, [0.20 + dx, 0.48 + dy, 0.82 + dx, 0.48 + dy, 0.90 + dx, 0.66 + dy, 0.12 + dx, 0.66 + dy]))
		out.append(_pol("d", [0.12 + dx, 0.66 + dy, 0.90 + dx, 0.66 + dy, 0.88 + dx, 0.71 + dy, 0.14 + dx, 0.71 + dy]))
		out.append(_lin("h" if n == 1 else "l", [0.33 + dx, 0.38 + dy, 0.68 + dx, 0.38 + dy]))
		out.append(_lin("l" if n == 1 else "b", [0.24 + dx, 0.52 + dy, 0.18 + dx, 0.63 + dy]))
	return out


# LA CHAPA: dos planchas finas en perspectiva, con los remaches en las esquinas. Plana y ancha contra
# el lingote, que es gordo: a 16 px lo que las separa es la silueta.
static func _chapa() -> Array:
	var out: Array = []
	for n in 2:
		var dy: float = -0.12 if n == 0 else 0.06
		out.append(_pol("l" if n == 1 else "b", [0.10, 0.50 + dy, 0.48, 0.28 + dy, 0.90, 0.40 + dy, 0.52, 0.64 + dy]))
		out.append(_pol("s", [0.10, 0.50 + dy, 0.52, 0.64 + dy, 0.52, 0.70 + dy, 0.10, 0.56 + dy]))
		out.append(_pol("d", [0.52, 0.64 + dy, 0.90, 0.40 + dy, 0.90, 0.46 + dy, 0.52, 0.70 + dy]))
		if n == 1:
			out.append(_lin("h", [0.18, 0.49 + dy, 0.47, 0.32 + dy]))
			for r in [[0.22, 0.50], [0.48, 0.35], [0.76, 0.42], [0.52, 0.58]]:
				out.append(_elipse("m", r[0], r[1] + dy, 0.025, 0.025, 6))
	return out


# LAS HEBILLAS: dos anillas rectangulares con su pasador de metal claro.
static func _hebillas() -> Array:
	var out: Array = []
	for c in [[0.32, 0.40], [0.64, 0.62]]:
		var x: float = c[0]
		var y: float = c[1]
		out.append(_pol("b", [x - 0.20, y - 0.17, x + 0.20, y - 0.17, x + 0.20, y + 0.17, x - 0.20, y + 0.17]))
		out.append(_pol("l", [x - 0.20, y - 0.17, x + 0.20, y - 0.17, x + 0.20, y - 0.11, x - 0.20, y - 0.11]))
		out.append(_pol("s", [x - 0.20, y + 0.11, x + 0.20, y + 0.11, x + 0.20, y + 0.17, x - 0.20, y + 0.17]))
		out.append(_pol(".", [x - 0.12, y - 0.09, x + 0.12, y - 0.09, x + 0.12, y + 0.09, x - 0.12, y + 0.09]))
		out.append(_pol("m", [x - 0.02, y - 0.12, x + 0.02, y - 0.12, x + 0.02, y + 0.12, x - 0.02, y + 0.12]))
	return out


# EL TABLON: tres tablas apiladas en perspectiva, con la veta a lo largo y el canto de cada una. Como
# la referencia del jefe. La madera ya refinada va sin corteza: es lo que la separa del tronco.
static func _tablon() -> Array:
	var out: Array = []
	for n in 3:
		var dy: float = 0.24 - 0.12 * float(n)
		var dx: float = [0.02, -0.03, 0.0][n]
		out.append(_pol("b", [0.10 + dx, 0.46 + dy, 0.36 + dx, 0.22 + dy, 0.90 + dx, 0.32 + dy, 0.64 + dx, 0.56 + dy]))
		out.append(_pol("s", [0.10 + dx, 0.46 + dy, 0.64 + dx, 0.56 + dy, 0.64 + dx, 0.63 + dy, 0.10 + dx, 0.53 + dy]))
		out.append(_pol("d", [0.64 + dx, 0.56 + dy, 0.90 + dx, 0.32 + dy, 0.90 + dx, 0.39 + dy, 0.64 + dx, 0.63 + dy]))
		# la veta, a lo largo de la tabla, y el filo de luz del borde de delante
		out.append(_lin("s", [0.30 + dx, 0.30 + dy, 0.78 + dx, 0.39 + dy]))
		out.append(_lin("s", [0.22 + dx, 0.40 + dy, 0.50 + dx, 0.45 + dy, 0.66 + dx, 0.47 + dy]))
		out.append(_lin("l", [0.12 + dx, 0.46 + dy, 0.62 + dx, 0.55 + dy]))
		out.append(_lin("l", [0.36 + dx, 0.23 + dy, 0.88 + dx, 0.32 + dy]))
	return out


# EL CUERO CURTIDO: una hoja de cuero doblada, vista desde arriba en diagonal, con el doblez de debajo
# asomando por dos lados y las marcas del curtido en la cara. Como la referencia del jefe.
static func _cuero() -> Array:
	return [
		# la capa de debajo y el doblez, que asoma por abajo a la izquierda y por la derecha
		_pol("d", [0.12, 0.58, 0.20, 0.50, 0.58, 0.64, 0.60, 0.84, 0.52, 0.86, 0.14, 0.66]),
		_pol("s", [0.12, 0.56, 0.20, 0.48, 0.58, 0.60, 0.58, 0.74, 0.50, 0.76, 0.14, 0.62]),
		_pol("s", [0.78, 0.26, 0.88, 0.32, 0.86, 0.46, 0.64, 0.80, 0.58, 0.72]),
		# la cara de arriba
		_pol("b", [0.18, 0.50, 0.42, 0.16, 0.80, 0.26, 0.58, 0.64]),
		_lin("l", [0.20, 0.50, 0.42, 0.18]),
		_lin("l", [0.44, 0.17, 0.78, 0.27]),
		_lin("d", [0.20, 0.53, 0.56, 0.66]),
		# las marcas del curtido: crucecitas sueltas en la cara
		_lin("s", [0.40, 0.30, 0.46, 0.36]), _lin("s", [0.46, 0.30, 0.40, 0.36]),
		_lin("s", [0.58, 0.36, 0.64, 0.42]), _lin("s", [0.64, 0.36, 0.58, 0.42]),
		_lin("s", [0.40, 0.46, 0.46, 0.52]), _lin("s", [0.46, 0.46, 0.40, 0.52]),
		_lin("l", [0.30, 0.40, 0.34, 0.36]),
	]


# LA CORREA: una tira de cuero enrollada en rueda, con el cabo suelto y su hebilla de metal.
static func _correa() -> Array:
	return [
		_elipse("b", 0.40, 0.44, 0.30, 0.28),
		_elipse("s", 0.42, 0.47, 0.22, 0.20),
		_elipse("b", 0.40, 0.44, 0.17, 0.15),
		_elipse(".", 0.40, 0.44, 0.09, 0.08),
		_lin("l", [0.16, 0.40, 0.22, 0.26, 0.34, 0.18, 0.48, 0.17]),
		# el cabo suelto y la hebilla
		_pol("b", [0.56, 0.62, 0.64, 0.56, 0.86, 0.76, 0.80, 0.84]),
		_pol("s", [0.60, 0.68, 0.64, 0.64, 0.84, 0.80, 0.80, 0.84]),
		_pol("m", [0.70, 0.64, 0.80, 0.58, 0.94, 0.74, 0.84, 0.82]),
		_pol(".", [0.75, 0.66, 0.80, 0.63, 0.88, 0.73, 0.83, 0.77]),
	]


# LA CUERDA (arco y ballesta, 02/10): una madeja enrollada, mas fina que la correa y sin hebilla, con las
# vueltas marcadas en diagonal (es lo que la lee como cuerda trenzada y no como un aro) y el cabo suelto
# deshilachado.
static func _cuerda() -> Array:
	return [
		_elipse("b", 0.46, 0.44, 0.32, 0.28),
		_elipse("s", 0.48, 0.47, 0.24, 0.20),
		_elipse("b", 0.46, 0.44, 0.22, 0.18),
		_elipse(".", 0.46, 0.44, 0.13, 0.10),
		# las vueltas de la trenza, en diagonal por todo el aro
		_lin("s", [0.20, 0.36, 0.25, 0.30]), _lin("s", [0.30, 0.22, 0.36, 0.18]),
		_lin("s", [0.50, 0.16, 0.56, 0.18]), _lin("s", [0.68, 0.26, 0.72, 0.32]),
		_lin("s", [0.24, 0.58, 0.28, 0.64]), _lin("s", [0.40, 0.70, 0.46, 0.72]),
		_lin("l", [0.18, 0.44, 0.22, 0.40]), _lin("l", [0.40, 0.17, 0.44, 0.15]),
		# el cabo suelto, que cae y se abre en hebras
		_tira("b", [0.70, 0.58, 0.76, 0.70, 0.80, 0.82], 0.07, 0.05),
		_lin("s", [0.73, 0.64, 0.77, 0.62]), _lin("s", [0.76, 0.74, 0.80, 0.72]),
		_tira("l", [0.79, 0.84, 0.76, 0.92], 0.025, 0.01),
		_tira("l", [0.81, 0.84, 0.84, 0.92], 0.025, 0.01),
	]


# LA FLECHA (02/10): en diagonal, la punta de su METAL arriba a la derecha (el color del .tres), el astil de
# madera y las plumas claras abajo. Es lo que se ve en la bolsa y en el carpintero.
static func _flecha() -> Array:
	return [
		_tira("u", [0.20, 0.80, 0.70, 0.30], 0.05, 0.05),
		_lin("U", [0.24, 0.78, 0.68, 0.34]),
		# las plumas: dos aletas a cada lado del culatin
		_pol("w", [0.14, 0.72, 0.26, 0.64, 0.30, 0.70, 0.20, 0.86]),
		_pol("x", [0.28, 0.86, 0.36, 0.74, 0.30, 0.70, 0.20, 0.86]),
		# la punta: un rombo de metal con su filo de luz
		_pol("b", [0.66, 0.34, 0.74, 0.20, 0.88, 0.12, 0.80, 0.26]),
		_pol("l", [0.74, 0.20, 0.88, 0.12, 0.78, 0.22]),
		_pol("s", [0.66, 0.34, 0.80, 0.26, 0.72, 0.30]),
	]


# EL VIROTE: mas corto y mas gordo que la flecha, con la cabeza de metal ancha y unas aletas cortas y rigidas.
static func _virote() -> Array:
	return [
		_tira("u", [0.28, 0.74, 0.64, 0.38], 0.09, 0.09),
		_lin("U", [0.30, 0.70, 0.62, 0.38]),
		_pol("x", [0.20, 0.70, 0.30, 0.62, 0.36, 0.68, 0.26, 0.80]),
		_pol("w", [0.32, 0.78, 0.38, 0.70, 0.36, 0.68, 0.26, 0.80]),
		# la cabeza: un bloque de metal en punta, mas gordo que la punta de la flecha
		_pol("b", [0.58, 0.40, 0.66, 0.26, 0.86, 0.14, 0.74, 0.34]),
		_pol("l", [0.66, 0.26, 0.86, 0.14, 0.72, 0.24]),
		_pol("s", [0.58, 0.40, 0.74, 0.34, 0.66, 0.38]),
	]
