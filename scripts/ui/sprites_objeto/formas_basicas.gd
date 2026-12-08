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


# Un TERRON: redondo pero con bultos y mellas (las pepitas del mineral; 'k' cambia la forma de cada una).
static func _terron(t: String, cx: float, cy: float, r: float, k: int, n: int = 14) -> Dictionary:
	var out := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var rr: float = r * (1.0 + 0.16 * sin(3.0 * a + float(k) * 1.7) + 0.10 * sin(5.0 * a + float(k) * 0.9))
		out.append(Vector2(cx + cos(a) * rr, cy + sin(a) * rr * 0.86))
	return {"p": out, "t": t}


# Una elipse como poligono (para lo redondo: anillas, ruedas de correa).
static func _elipse(t: String, cx: float, cy: float, rx: float, ry: float, n: int = 20) -> Dictionary:
	var out := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		out.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return {"p": out, "t": t}


# EL MINERAL: todo de mineral, sin trozos de roca (asi lo pidio el jefe: sobre el material entero se
# dibujan bien las grietas del estado), con la luz de arriba a la izquierda. (08/12, el jefe: "haz el icono del
# inventario como la mena nueva") Cada variante es la FORMA de su mena del mapa (tools/arte_menas_ideas.py):
#   0 bruto    -> un racimo de PEPITAS redondas, como las que asoman en la roca
#   1 veteado  -> un pedrusco EN CAPAS: estratos de tono alterno con su raya honda entre uno y otro
#   2 profundo -> un racimo de PUNTAS talladas, mas brillante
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
	if variante == 1:
		return [
			# el pedrusco, y encima sus estratos de arriba (luz) a abajo (sombra honda)
			_pol("s", [0.08, 0.62, 0.20, 0.30, 0.54, 0.16, 0.86, 0.30, 0.94, 0.64, 0.72, 0.88, 0.22, 0.86]),
			_pol("l", [0.20, 0.30, 0.54, 0.16, 0.86, 0.30, 0.88, 0.38, 0.62, 0.34, 0.40, 0.40, 0.18, 0.38]),
			_pol("b", [0.17, 0.42, 0.40, 0.44, 0.62, 0.38, 0.89, 0.42, 0.91, 0.52, 0.64, 0.50, 0.42, 0.56, 0.14, 0.52]),
			_pol("l", [0.13, 0.56, 0.42, 0.60, 0.64, 0.54, 0.92, 0.56, 0.93, 0.62, 0.66, 0.62, 0.42, 0.68, 0.10, 0.62]),
			_pol("s", [0.10, 0.66, 0.42, 0.72, 0.66, 0.66, 0.93, 0.66, 0.90, 0.72, 0.72, 0.88, 0.22, 0.86]),
			_pol("d", [0.66, 0.72, 0.90, 0.72, 0.72, 0.88, 0.50, 0.86]),
			# las rayas hondas entre capa y capa, onduladas
			_lin("c", [0.17, 0.40, 0.40, 0.42, 0.62, 0.36, 0.88, 0.40]),
			_lin("c", [0.14, 0.54, 0.42, 0.58, 0.64, 0.52, 0.91, 0.54]),
			_lin("c", [0.10, 0.64, 0.42, 0.70, 0.66, 0.64, 0.93, 0.64]),
			# el filo de luz de cada capa y la veta
			_lin("h", [0.26, 0.28, 0.52, 0.19]),
			_lin("h", [0.22, 0.45, 0.36, 0.46]),
			_lin("v", [0.50, 0.60, 0.62, 0.57, 0.80, 0.58]),
		]
	var f: Array = []
	# las pepitas: trozos de mineral SIN redondear (con bulto y mella), montados unos sobre otros, de atras a delante;
	# cada una su sombra, su cuerpo corrido a la luz, su casquete y su brillo
	var k: int = 0
	for p in [[0.62, 0.40, 0.15], [0.38, 0.44, 0.19], [0.74, 0.64, 0.17], [0.26, 0.70, 0.17], [0.52, 0.70, 0.20]]:
		k += 1
		var x: float = p[0]
		var y: float = p[1]
		var r: float = p[2]
		f.append(_terron("s", x, y, r, k))
		f.append(_terron("b", x - r * 0.12, y - r * 0.14, r * 0.82, k))
		f.append(_terron("l", x - r * 0.32, y - r * 0.36, r * 0.42, k + 3))
		f.append(_elipse("h", x - r * 0.42, y - r * 0.48, r * 0.13, r * 0.11, 6))
	f.append(_lin("W", [0.31, 0.36, 0.34, 0.34]))
	f.append(_lin("W", [0.45, 0.62, 0.48, 0.60]))
	f.push_front(_pol("d", [0.10, 0.84, 0.30, 0.90, 0.70, 0.90, 0.92, 0.80, 0.86, 0.90, 0.14, 0.92]))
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
