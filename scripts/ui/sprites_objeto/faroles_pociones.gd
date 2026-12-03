# ============================================================
# FAROLES, FRASCOS Y CEBOS: farolillos, saquitos, esporas, pociones, unturas, piedras, gusanos y sanguijuelas
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# ============================================================
#  LOS FAROLILLOS, UNO POR TIER (las tres referencias del jefe)
# ============================================================
# T1: el farol CUADRADO de siempre, con el tejadillo en punta y la luz calida por los cristales.
static func _farol_1() -> Array:
	return [
		_TFormasBasicas._tira("s", [0.50, 0.04, 0.50, 0.14], 0.05, 0.05),
		_TFormasBasicas._pol("s", [0.24, 0.30, 0.50, 0.12, 0.76, 0.30]),
		_TFormasBasicas._pol("l", [0.24, 0.30, 0.50, 0.12, 0.50, 0.30]),
		_TFormasBasicas._pol("d", [0.22, 0.30, 0.78, 0.30, 0.78, 0.36, 0.22, 0.36]),
		_TFormasBasicas._pol("b", [0.24, 0.36, 0.76, 0.36, 0.76, 0.80, 0.24, 0.80]),
		# los dos cristales encendidos, con su llama
		_TFormasBasicas._pol("L", [0.30, 0.40, 0.48, 0.40, 0.48, 0.76, 0.30, 0.76]),
		_TFormasBasicas._pol("L", [0.52, 0.40, 0.70, 0.40, 0.70, 0.76, 0.52, 0.76]),
		_TFormasBasicas._pol("K", [0.33, 0.48, 0.46, 0.48, 0.46, 0.72, 0.33, 0.72]),
		_TFormasBasicas._pol("K", [0.54, 0.48, 0.67, 0.48, 0.67, 0.72, 0.54, 0.72]),
		_TFormasBasicas._elipse("Y", 0.40, 0.62, 0.035, 0.06, 8),
		_TFormasBasicas._elipse("Y", 0.60, 0.62, 0.035, 0.06, 8),
		_TFormasBasicas._pol("d", [0.20, 0.80, 0.80, 0.80, 0.76, 0.88, 0.24, 0.88]),
		_TFormasBasicas._lin("h", [0.26, 0.38, 0.26, 0.78]),
	]


# T2: el CANDIL: la tapa, el asa en arco, el globo de cristal con la luz dentro y el pie.
static func _farol_2() -> Array:
	var asa: Array = []
	for i in 9:
		var a: float = lerpf(PI * 1.05, PI * 1.95, float(i) / 8.0)
		asa.append(0.50 + cos(a) * 0.30)
		asa.append(0.50 + sin(a) * 0.40)
	return [
		_TFormasBasicas._tira("s", asa, 0.04, 0.04),
		_TFormasBasicas._elipse("d", 0.50, 0.20, 0.14, 0.05, 12),
		_TFormasBasicas._pol("b", [0.38, 0.20, 0.62, 0.20, 0.66, 0.30, 0.34, 0.30]),
		_TFormasBasicas._lin("l", [0.40, 0.22, 0.60, 0.22]),
		_TFormasBasicas._elipse("L", 0.50, 0.54, 0.22, 0.20, 20),
		_TFormasBasicas._elipse("K", 0.49, 0.53, 0.16, 0.14, 18),
		_TFormasBasicas._elipse("Y", 0.48, 0.55, 0.06, 0.07, 10),
		# las varillas que protegen el cristal
		_TFormasBasicas._lin("s", [0.36, 0.34, 0.30, 0.54, 0.36, 0.74]),
		_TFormasBasicas._lin("s", [0.64, 0.34, 0.70, 0.54, 0.64, 0.74]),
		_TFormasBasicas._lin("s", [0.50, 0.34, 0.50, 0.74]),
		_TFormasBasicas._pol("b", [0.32, 0.72, 0.68, 0.72, 0.72, 0.80, 0.28, 0.80]),
		_TFormasBasicas._pol("d", [0.26, 0.80, 0.74, 0.80, 0.70, 0.88, 0.30, 0.88]),
		_TFormasBasicas._lin("l", [0.34, 0.74, 0.66, 0.74]),
	]


# T3: el farol LABRADO de luz azul: la anilla, el tejado con los aleros vueltos y el cristal azul con
# un destello por fuera.
static func _farol_3() -> Array:
	return [
		_TFormasBasicas._elipse("b", 0.50, 0.06, 0.05, 0.045, 10),
		_TFormasBasicas._elipse(".", 0.50, 0.06, 0.02, 0.02, 6),
		_TFormasBasicas._tira("b", [0.50, 0.10, 0.50, 0.18], 0.04, 0.04),
		_TFormasBasicas._pol("s", [0.14, 0.34, 0.26, 0.28, 0.36, 0.18, 0.64, 0.18, 0.74, 0.28, 0.86, 0.34, 0.74, 0.34]),
		_TFormasBasicas._pol("l", [0.26, 0.28, 0.36, 0.20, 0.64, 0.20, 0.50, 0.26]),
		_TFormasBasicas._pol("b", [0.28, 0.34, 0.72, 0.34, 0.72, 0.78, 0.28, 0.78]),
		_TFormasBasicas._pol("q", [0.32, 0.38, 0.68, 0.38, 0.68, 0.74, 0.32, 0.74]),
		_TFormasBasicas._pol("C", [0.34, 0.44, 0.66, 0.44, 0.66, 0.72, 0.34, 0.72]),
		_TFormasBasicas._elipse("Q", 0.46, 0.58, 0.07, 0.09, 10),
		_TFormasBasicas._lin("b", [0.50, 0.38, 0.50, 0.74]),
		_TFormasBasicas._lin("q", [0.34, 0.44, 0.50, 0.40, 0.66, 0.44]),
		_TFormasBasicas._pol("s", [0.24, 0.78, 0.76, 0.78, 0.76, 0.84, 0.24, 0.84]),
		_TFormasBasicas._pol("d", [0.20, 0.84, 0.80, 0.84, 0.80, 0.90, 0.20, 0.90]),
		{"l": _TFormasBasicas.P([0.14, 0.52, 0.14, 0.52]), "t": "Q", "libre": true},
		{"l": _TFormasBasicas.P([0.86, 0.60, 0.86, 0.60]), "t": "C", "libre": true},
	]


# ============================================================
#  LOS SUELTOS
# ============================================================
# EL POLVO DE ALAS: un saquito atado, del color del polvo, con brillos saliendo por la boca.
static func _saquito() -> Array:
	return [
		_TFormasBasicas._pol("b", [0.26, 0.46, 0.36, 0.34, 0.64, 0.34, 0.74, 0.46, 0.80, 0.66, 0.74, 0.84, 0.26, 0.84,
			0.20, 0.66]),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.60, 0.40, 0.74, 0.46, 0.80, 0.66, 0.74, 0.84, 0.56, 0.84])),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", 0.38, 0.56, 0.08, 0.10, 12)),
		_TFormasBasicas._pol("b", [0.38, 0.34, 0.44, 0.24, 0.56, 0.24, 0.62, 0.34]),
		_TFormasBasicas._tira("k", [0.34, 0.36, 0.66, 0.36], 0.04, 0.04),
		_TFormasBasicas._elipse("W", 0.50, 0.14, 0.02, 0.02, 4),
		_TFormasBasicas._elipse("h", 0.40, 0.10, 0.015, 0.015, 4),
		_TFormasBasicas._elipse("h", 0.60, 0.16, 0.015, 0.015, 4),
		_TFormasBasicas._elipse("W", 0.66, 0.06, 0.015, 0.015, 4),
	]


# LAS ESPORAS DENSAS: una nube de bolitas apretadas, con alguna suelta flotando.
static func _esporas() -> Array:
	var out: Array = []
	for b in [[0.36, 0.60, 0.13], [0.60, 0.62, 0.14], [0.48, 0.44, 0.15], [0.30, 0.44, 0.09],
			[0.68, 0.44, 0.10], [0.50, 0.72, 0.10]]:
		out.append(_TFormasBasicas._elipse("s", b[0], b[1], b[2], b[2], 14))
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", b[0] - 0.02, b[1] - 0.02, b[2] * 0.8, b[2] * 0.8, 12)))
		out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("l", b[0] - 0.04, b[1] - 0.04, b[2] * 0.35, b[2] * 0.35, 8)))
	for m in [[0.20, 0.26], [0.78, 0.24], [0.84, 0.66], [0.16, 0.72]]:
		out.append(_TFormasBasicas._elipse("b", m[0], m[1], 0.025, 0.025, 6))
	return out


# EL FRASQUITO: tapon de corcho, cuello, y la panza de cristal con el liquido de su color dentro.
static func _frasquito() -> Array:
	return [
		_TFormasBasicas._pol("u", [0.42, 0.10, 0.58, 0.10, 0.58, 0.20, 0.42, 0.20]),
		_TFormasBasicas._lin("j", [0.44, 0.12, 0.56, 0.12]),
		_TFormasBasicas._pol("x", [0.42, 0.20, 0.58, 0.20, 0.58, 0.32, 0.42, 0.32]),
		_TFormasBasicas._elipse("x", 0.50, 0.60, 0.27, 0.28, 24),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("b", 0.50, 0.63, 0.23, 0.23, 22)),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("w", [0.20, 0.30, 0.80, 0.30, 0.80, 0.46, 0.20, 0.46])),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.20, 0.70, 0.80, 0.70, 0.80, 0.92, 0.20, 0.92])),
		Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.26, 0.46, 0.74, 0.46, 0.74, 0.50, 0.26, 0.50])),
		_TFormasBasicas._lin("W", [0.34, 0.52, 0.32, 0.66]),
	]


# ============================================================
#  LAS POCIONES: un frasco por tier
# ============================================================
# Nueve frascos, como la cuadricula de referencia del jefe: probeta, lagrima, matraz, cuello largo,
# gema, hexagonal, bola grande, cuenco y cuadrado. El TIER elige el frasco (del T10 vuelve a empezar);
# el +N lo agranda un poco (+0 al 80 %, +3 entero), asi dos pociones del mismo tier se distinguen
# tambien por el bulto. Van un poco inclinadas, como en la referencia.
#
# Cada frasco es: el VIDRIO (la silueta), el LIQUIDO dentro hasta su nivel, el tapon de corcho, el
# reflejo del cristal y un par de burbujas.
const POCION_GIRO := -0.38

static func _pocion(forma: int, plus: int) -> Array:
	var cuerpo: Array = []    # la panza de vidrio (poligono o elipse)
	var cuello: Array = [0.45, 0.20, 0.55, 0.20, 0.55, 0.38, 0.45, 0.38]
	var nivel: float = 0.50   # por donde va el liquido
	match forma:
		0:   # probeta
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.74, 0.10, 0.10, 14), _TFormasBasicas._pol("T", [0.40, 0.24, 0.60, 0.24, 0.60, 0.74, 0.40, 0.74])]
			cuello = [0.40, 0.20, 0.60, 0.20, 0.60, 0.26, 0.40, 0.26]
			nivel = 0.40
		1:   # lagrima
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.66, 0.21, 0.21, 20), _TFormasBasicas._pol("T", [0.44, 0.36, 0.56, 0.36, 0.70, 0.60, 0.30, 0.60])]
			nivel = 0.54
		2:   # matraz redondo
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.64, 0.25, 0.25, 22)]
		3:   # cuello largo
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.68, 0.22, 0.22, 22)]
			cuello = [0.46, 0.14, 0.54, 0.14, 0.54, 0.48, 0.46, 0.48]
			nivel = 0.58
		4:   # gema
			cuerpo = [_TFormasBasicas._pol("T", [0.50, 0.36, 0.72, 0.50, 0.66, 0.78, 0.50, 0.88, 0.34, 0.78, 0.28, 0.50])]
			nivel = 0.56
		5:   # hexagonal
			cuerpo = [_TFormasBasicas._pol("T", [0.38, 0.38, 0.62, 0.38, 0.76, 0.58, 0.64, 0.84, 0.36, 0.84, 0.24, 0.58])]
			nivel = 0.54
		6:   # bola grande
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.62, 0.30, 0.29, 24)]
			cuello = [0.45, 0.16, 0.55, 0.16, 0.55, 0.34, 0.45, 0.34]
			nivel = 0.48
		7:   # cuenco ancho
			cuerpo = [_TFormasBasicas._elipse("T", 0.50, 0.68, 0.32, 0.22, 24)]
			cuello = [0.45, 0.24, 0.55, 0.24, 0.55, 0.48, 0.45, 0.48]
			nivel = 0.60
		_:   # cuadrado
			cuerpo = [_TFormasBasicas._pol("T", [0.26, 0.40, 0.74, 0.40, 0.76, 0.86, 0.24, 0.86])]
			nivel = 0.52
	var out: Array = []
	out.append(_TFormasBasicas._pol("T", cuello))
	out.append_array(cuerpo)
	# el liquido hasta su nivel, con la sombra abajo y la superficie en luz
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("b", [0.0, nivel, 1.0, nivel, 1.0, 1.0, 0.0, 1.0])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.0, nivel + 0.22, 1.0, nivel + 0.22, 1.0, 1.0, 0.0, 1.0])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.0, nivel, 1.0, nivel, 1.0, nivel + 0.03, 0.0, nivel + 0.03])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.58, nivel + 0.12, 0.025, 0.025, 6)))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.46, nivel + 0.20, 0.018, 0.018, 6)))
	# el reflejo del cristal, a la izquierda, de arriba abajo de la panza
	out.append(_TFormasBasicas._lin("W", [0.36, nivel - 0.06, 0.34, nivel + 0.14]))
	# el tapon
	var c0: float = cuello[1] - 0.08
	out.append(_TFormasBasicas._pol("u", [0.43, c0, 0.57, c0, 0.58, cuello[1] + 0.02, 0.42, cuello[1] + 0.02]))
	out.append(_TFormasBasicas._lin("j", [0.45, c0 + 0.02, 0.55, c0 + 0.02]))
	# EL +N AGRANDA Y TODO SE INCLINA: se escala y se gira cada punto alrededor del centro del frasco.
	return _transformar(out, 0.80 + 0.066 * float(plus), POCION_GIRO, Vector2(0.5, 0.56))


# ============================================================
#  LAS UNTURAS (03/10): un TARRO, no un frasco -- se untan, no se beben
# ============================================================
# Tarro de boca ancha casi lleno de la pasta, tapa ancha de corcho con el PINCEL clavado asomando, y una
# GOTA que ha resbalado por fuera. El color, el de lo que lleva dentro. La forma la dice el tier: T1 chato
# y redondo, T2 alto de lados rectos y con su etiqueta de papel.
static func _untura(forma: int) -> Array:
	var out: Array = []
	var nivel: float = 0.48
	var lado_izq: float = 0.30   # donde resbala la gota
	if forma <= 0:
		out.append(_TFormasBasicas._pol("T", [0.33, 0.38, 0.67, 0.38, 0.67, 0.46, 0.33, 0.46]))
		out.append(_TFormasBasicas._elipse("T", 0.50, 0.66, 0.30, 0.23, 24))
		lado_izq = 0.24
	else:
		out.append(_TFormasBasicas._pol("T", [0.34, 0.32, 0.66, 0.32, 0.66, 0.40, 0.34, 0.40]))
		out.append(_TFormasBasicas._pol("T", [0.28, 0.40, 0.72, 0.40, 0.74, 0.86, 0.70, 0.90, 0.30, 0.90, 0.26, 0.86]))
		nivel = 0.44
		lado_izq = 0.27
	# la pasta, casi hasta arriba: sombra abajo, superficie en luz y algun grumo
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("b", [0.0, nivel, 1.0, nivel, 1.0, 1.0, 0.0, 1.0])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("s", [0.0, nivel + 0.26, 1.0, nivel + 0.26, 1.0, 1.0, 0.0, 1.0])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._pol("l", [0.0, nivel, 1.0, nivel, 1.0, nivel + 0.03, 0.0, nivel + 0.03])))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("h", 0.60, nivel + 0.14, 0.03, 0.025, 6)))
	out.append(Mod._TImagenesSueltas._sobre(_TFormasBasicas._elipse("d", 0.44, nivel + 0.22, 0.03, 0.025, 6)))
	if forma >= 1:
		# la etiqueta de papel, atada a la panza
		out.append(_TFormasBasicas._pol("w", [0.33, 0.58, 0.67, 0.58, 0.67, 0.72, 0.33, 0.72]))
		out.append(_TFormasBasicas._lin("x", [0.33, 0.72, 0.67, 0.72]))
		out.append(_TFormasBasicas._lin("x", [0.38, 0.65, 0.60, 0.65]))
	# el reflejo del vidrio
	out.append(_TFormasBasicas._lin("W", [lado_izq + 0.08, nivel + 0.04, lado_izq + 0.07, nivel + 0.22]))
	# la tapa de corcho, ancha
	var y_tapa: float = 0.38 if forma <= 0 else 0.32
	out.append(_TFormasBasicas._pol("u", [0.31, y_tapa - 0.09, 0.69, y_tapa - 0.09, 0.70, y_tapa + 0.02, 0.30, y_tapa + 0.02]))
	out.append(_TFormasBasicas._lin("U", [0.31, y_tapa + 0.01, 0.69, y_tapa + 0.01]))
	out.append(_TFormasBasicas._lin("j", [0.34, y_tapa - 0.07, 0.66, y_tapa - 0.07]))
	# el PINCEL clavado en el corcho, inclinado: mango de madera y la virola de metal al salir
	var p0 := Vector2(0.58, y_tapa - 0.08)
	var p1 := Vector2(0.84, 0.04)
	var eje: Vector2 = (p1 - p0).normalized()
	var lat := Vector2(-eje.y, eje.x) * 0.025
	out.append(_TFormasBasicas._pol("u", [p0.x - lat.x, p0.y - lat.y, p1.x - lat.x, p1.y - lat.y, p1.x + lat.x, p1.y + lat.y,
		p0.x + lat.x, p0.y + lat.y]))
	out.append(_TFormasBasicas._lin("U", [p0.x + lat.x, p0.y + lat.y, p1.x + lat.x, p1.y + lat.y]))
	var v0: Vector2 = p0 + eje * 0.02
	var v1: Vector2 = p0 + eje * 0.08
	out.append(_TFormasBasicas._pol("m", [v0.x - lat.x * 1.3, v0.y - lat.y * 1.3, v1.x - lat.x * 1.3, v1.y - lat.y * 1.3,
		v1.x + lat.x * 1.3, v1.y + lat.y * 1.3, v0.x + lat.x * 1.3, v0.y + lat.y * 1.3]))
	# la GOTA que resbala por fuera, desde el borde de la boca
	out.append(_TFormasBasicas._lin("b", [lado_izq + 0.10, y_tapa + 0.04, lado_izq + 0.02, nivel + 0.08]))
	out.append(_TFormasBasicas._elipse("b", lado_izq + 0.015, nivel + 0.11, 0.03, 0.035, 8))
	out.append(_TFormasBasicas._elipse("l", lado_izq + 0.005, nivel + 0.10, 0.01, 0.01, 4))
	return out


# Escala y gira una forma entera alrededor de 'c' (sirve para inclinar y agrandar sin redibujar).
static func _transformar(pasos: Array, esc: float, ang: float, c: Vector2) -> Array:
	var out: Array = []
	for paso in pasos:
		var nuevo: Dictionary = paso.duplicate()
		var clave: String = "p" if paso.has("p") else "l"
		var pts := PackedVector2Array()
		for q in paso[clave]:
			pts.append(c + ((q as Vector2) - c).rotated(ang) * esc)
		nuevo[clave] = pts
		out.append(nuevo)
	return out


# LA PIEDRA DE RETORNO: un monolito de piedra agrietada sobre su losa, con la RUNA encendida en azul
# (la referencia del jefe). El simbolo de la runa es el del jefe del tramo (ver RUNA_DE_TRAMO).
static func _piedra(simbolo: String) -> Array:
	var out: Array = [
		# la losa y las piedras del pie
		_TFormasBasicas._pol("d", [0.10, 0.84, 0.18, 0.78, 0.82, 0.78, 0.90, 0.84, 0.84, 0.92, 0.16, 0.92]),
		_TFormasBasicas._lin("s", [0.16, 0.80, 0.84, 0.80]),
		_TFormasBasicas._elipse("s", 0.24, 0.78, 0.07, 0.04, 10), _TFormasBasicas._elipse("s", 0.76, 0.79, 0.08, 0.04, 10),
		# el monolito, en caras
		_TFormasBasicas._pol("s", [0.26, 0.78, 0.22, 0.44, 0.30, 0.16, 0.50, 0.08, 0.70, 0.14, 0.78, 0.40, 0.74, 0.78]),
		_TFormasBasicas._pol("l", [0.26, 0.78, 0.22, 0.44, 0.30, 0.16, 0.50, 0.08, 0.46, 0.40, 0.40, 0.78]),
		_TFormasBasicas._pol("h", [0.30, 0.16, 0.50, 0.08, 0.70, 0.14, 0.48, 0.20]),
		_TFormasBasicas._lin("o", [0.46, 0.20, 0.44, 0.40, 0.48, 0.60]),
		_TFormasBasicas._lin("o", [0.66, 0.22, 0.62, 0.36]),
		_TFormasBasicas._lin("o", [0.30, 0.56, 0.36, 0.66]),
	]
	# LA RUNA: primero el halo, luego el trazo encendido
	var trazos: Array = []
	match simbolo:
		"corona":
			trazos = [[0.36, 0.54, 0.36, 0.34, 0.44, 0.44, 0.52, 0.28, 0.60, 0.44, 0.66, 0.34, 0.66, 0.54],
				[0.36, 0.56, 0.66, 0.56], [0.38, 0.62, 0.64, 0.62]]
		"cuernos":
			trazos = [[0.44, 0.44, 0.34, 0.38, 0.30, 0.26, 0.34, 0.22],
				[0.60, 0.44, 0.70, 0.38, 0.74, 0.26, 0.70, 0.22],
				[0.44, 0.44, 0.46, 0.60, 0.52, 0.66, 0.58, 0.60, 0.60, 0.44, 0.44, 0.44],
				[0.50, 0.52, 0.54, 0.52]]
	for tz in trazos:
		out.append(_TFormasBasicas._tira("C", tz, 0.07, 0.07))
	for tz in trazos:
		out.append(_TFormasBasicas._lin("Q", tz))
	out.append({"l": _TFormasBasicas.P([0.16, 0.30, 0.16, 0.30]), "t": "Q", "libre": true})
	out.append({"l": _TFormasBasicas.P([0.86, 0.54, 0.86, 0.54]), "t": "C", "libre": true})
	return out


# EL CEBO DE GUSANO: una lombriz rosa enroscada, a anillos.
static func _gusano() -> Array:
	var cuerpo: Array = [0.16, 0.66, 0.26, 0.48, 0.44, 0.44, 0.56, 0.58, 0.70, 0.66, 0.82, 0.54, 0.84, 0.38]
	var out: Array = [_TFormasBasicas._tira("b", cuerpo, 0.12, 0.09), _TFormasBasicas._tira("l", [0.18, 0.62, 0.27, 0.46, 0.44, 0.41,
		0.56, 0.55, 0.70, 0.62, 0.80, 0.52], 0.03, 0.02)]
	for a in [[0.24, 0.52, 0.30, 0.54], [0.38, 0.44, 0.40, 0.50], [0.52, 0.52, 0.56, 0.56],
			[0.66, 0.62, 0.68, 0.68], [0.78, 0.56, 0.84, 0.58]]:
		out.append(_TFormasBasicas._lin("s", a))
	out.append(_TFormasBasicas._elipse("s", 0.84, 0.36, 0.035, 0.035, 8))
	return out


# EL CEBO DE SANGUIJUELA: una sanguijuela gorda y oscura, brillante, con su ventosa.
static func _sanguijuela() -> Array:
	return [
		_TFormasBasicas._tira("b", [0.14, 0.70, 0.30, 0.50, 0.52, 0.44, 0.72, 0.50, 0.86, 0.36], 0.16, 0.10),
		_TFormasBasicas._tira("l", [0.18, 0.64, 0.31, 0.46, 0.52, 0.40, 0.70, 0.44], 0.04, 0.03),
		_TFormasBasicas._lin("d", [0.26, 0.60, 0.32, 0.62]), _TFormasBasicas._lin("d", [0.42, 0.50, 0.44, 0.56]),
		_TFormasBasicas._lin("d", [0.58, 0.48, 0.60, 0.54]), _TFormasBasicas._lin("d", [0.72, 0.46, 0.76, 0.50]),
		_TFormasBasicas._elipse("d", 0.14, 0.72, 0.07, 0.06, 10),
		_TFormasBasicas._elipse("R", 0.14, 0.72, 0.03, 0.03, 6),
		_TFormasBasicas._lin("W", [0.44, 0.42, 0.50, 0.40]),
	]
