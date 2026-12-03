# ============================================================
# IMAGENES SUELTAS: plantas, peces, grietas, quitina, bolas, sobres, pelo, coronas y gotas
# (tema de sprites_objeto.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const Mod = preload("res://scripts/ui/sprites_objeto.gd")


# ============================================================
#  LAS PLANTAS: el mismo dibujo que tienen en el suelo
# ============================================================
# Se juntan las dos capas del nodo del mapa (el cuerpo, con un lavado del color, y el fruto, con el
# color a saco -- exactamente como las pinta resource_node), se recorta a lo que ocupa y se le echan
# las grietas del estado. Queda una imagen de colores que se pinta por rachas como el resto.
static var _cache_imagen: Dictionary = {}

static func _imagen_planta(idx: int, col: Color, grietas: int) -> Image:
	var clave: String = "%d|%s|%d" % [idx, col.to_html(), grietas]
	if _cache_imagen.has(clave):
		return _cache_imagen[clave]
	var cuerpo: Image = RecolectableSprites.textura("planta", idx, 0, false).get_image()
	var fruto: Image = RecolectableSprites.textura("planta", idx, 0, true).get_image()
	var lavado: Color = RecolectableSprites.tinte_cuerpo(col)
	var w: int = cuerpo.get_width()
	var h: int = cuerpo.get_height()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var x0: int = w
	var y0: int = h
	var x1: int = -1
	var y1: int = -1
	for y in h:
		for x in w:
			var f: Color = fruto.get_pixel(x, y)
			var c: Color = cuerpo.get_pixel(x, y)
			var px: Color = Color(0, 0, 0, 0)
			if f.a > 0.5:
				px = f * col
				px.a = 1.0
			elif c.a > 0.5:
				px = c * lavado
				px.a = 1.0
			img.set_pixel(x, y, px)
			if px.a > 0.0:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	if x1 < 0:
		return img
	var rec: Image = img.get_region(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
	_grietas_imagen(rec, grietas)
	_cache_imagen[clave] = rec
	return rec


# EL PEZ: un fotograma quieto de su sprite de pesca, de talla media, recortado a lo que ocupa.
static func _imagen_pez(d: MaterialData, col: Color, grietas: int) -> Image:
	var clave: String = "pez|%s|%s|%d" % [d.id, col.to_html(), grietas]
	if _cache_imagen.has(clave):
		return _cache_imagen[clave]
	var talla: int = PezSprites.talla_de(26.0)
	var t: Vector2i = PezSprites.lienzo(talla)
	var img: Image = SpriteLienzo.a_textura(PezSprites._plantilla(d, talla, 0), PezSprites.paleta(col),
		t.x, t.y).get_image()
	var uso: Rect2i = img.get_used_rect()
	var rec: Image = img.get_region(uso) if uso.size.x > 0 else img
	_grietas_imagen(rec, grietas)
	_cache_imagen[clave] = rec
	return rec


# LAS GRIETAS sobre una imagen, solo donde hay algo pintado (las mismas lineas que en todo lo demas).
static func _grietas_imagen(rec: Image, grietas: int) -> void:
	for g in mini(grietas, Mod._TRasterizar.GRIETAS.size()):
		var pts: PackedVector2Array = _TFormasBasicas.P(Mod._TRasterizar.GRIETAS[g])
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] * Vector2(rec.get_size())
			var b: Vector2 = pts[i + 1] * Vector2(rec.get_size())
			var pasos: int = maxi(1, int(ceil(a.distance_to(b) * 2.0)))
			for k in pasos + 1:
				var p: Vector2 = a.lerp(b, float(k) / float(pasos))
				var xi: int = clampi(int(p.x), 0, rec.get_width() - 1)
				var yi: int = clampi(int(p.y), 0, rec.get_height() - 1)
				var o: Color = rec.get_pixel(xi, yi)
				if o.a > 0.0:
					rec.set_pixel(xi, yi, o.darkened(0.6))


# Pinta una imagen de colores por rachas, centrada y encajada en 'lado' sin deformarla.
static func _pintar_imagen(ci: CanvasItem, centro: Vector2, lado: float, img: Image, entero: bool = false) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return
	var k: float = lado * 0.92 / float(maxi(w, h))
	# El pixel art de verdad (herramientas) por un ENTERO: a x1,75 unas filas salen de uno y otras de dos.
	if entero and k >= 1.0:
		k = floorf(k)
	var org: Vector2 = (centro - Vector2(w, h) * k * 0.5).round() if entero else centro - Vector2(w, h) * k * 0.5
	for y in h:
		var ya: float = round(org.y + float(y) * k)
		var yb: float = round(org.y + float(y + 1) * k)
		var x: int = 0
		while x < w:
			var c: Color = img.get_pixel(x, y)
			var xs: int = x
			while x < w and img.get_pixel(x, y) == c:
				x += 1
			if c.a <= 0.0:
				continue
			var xa: float = round(org.x + float(xs) * k)
			ci.draw_rect(Rect2(xa, ya, round(org.x + float(x) * k) - xa, yb - ya), c)


# LA QUITINA: una placa de caparazon curvada. La del ESCARABAJO es el ala dura, abombada, con su
# costura en medio y un brillo duro; la de la SEGADORA es el filo de su guadaña, una media luna con el
# canto afilado en luz. Es cuero en el juego (se trabaja igual), pero no es un pellejo: es concha.
static func _quitina(segada: bool) -> Array:
	if segada:
		return [
			_TFormasBasicas._pol("s", [0.14, 0.82, 0.20, 0.52, 0.34, 0.28, 0.56, 0.14, 0.80, 0.12, 0.90, 0.18, 0.70, 0.24,
				0.52, 0.36, 0.40, 0.56, 0.34, 0.80]),
			{"p": _TFormasBasicas.P([0.20, 0.74, 0.24, 0.52, 0.36, 0.32, 0.56, 0.18, 0.78, 0.15, 0.66, 0.22, 0.48, 0.34,
				0.36, 0.54, 0.30, 0.76]), "t": "b", "dentro": true},
			_TFormasBasicas._lin("h", [0.30, 0.44, 0.42, 0.26, 0.60, 0.16, 0.80, 0.14]),
			_TFormasBasicas._lin("d", [0.30, 0.60, 0.40, 0.44, 0.54, 0.32]),
			_TFormasBasicas._lin("d", [0.26, 0.72, 0.32, 0.62]),
		]
	return [
		_TFormasBasicas._pol("s", [0.14, 0.62, 0.20, 0.36, 0.36, 0.18, 0.58, 0.14, 0.78, 0.22, 0.88, 0.40, 0.86, 0.62,
			0.72, 0.80, 0.50, 0.86, 0.28, 0.80]),
		{"p": _TFormasBasicas.P([0.18, 0.56, 0.24, 0.36, 0.38, 0.22, 0.58, 0.18, 0.76, 0.26, 0.82, 0.42, 0.78, 0.58,
			0.62, 0.70, 0.40, 0.72]), "t": "b", "dentro": true},
		{"p": _TFormasBasicas.P([0.26, 0.44, 0.36, 0.28, 0.52, 0.22, 0.62, 0.26, 0.48, 0.34, 0.36, 0.48]), "t": "l",
			"dentro": true},
		_TFormasBasicas._lin("d", [0.20, 0.60, 0.40, 0.66, 0.62, 0.64, 0.82, 0.52]),
		_TFormasBasicas._lin("d", [0.30, 0.74, 0.50, 0.80, 0.72, 0.74]),
		_TFormasBasicas._lin("d", [0.50, 0.20, 0.52, 0.64]),
		_TFormasBasicas._lin("h", [0.34, 0.34, 0.44, 0.26]),
		_TFormasBasicas._lin("h", [0.64, 0.30, 0.70, 0.36]),
	]

# La bola con su volumen: sombra honda, sombra, base y luz, cada una un poco hacia la luz de arriba a
# la izquierda. 'brillo' añade el reflejo de algo mojado o duro (baba, caparazon, ojo).
static func _bola(out: Array, brillo: bool, r: float = Mod._TNucleoCristal.NUC_R, c: Vector2 = Mod._TNucleoCristal.NUC_C) -> void:
	out.append(_TFormasBasicas._elipse("d", c.x, c.y, r, r, 32))
	for capa in [["s", -0.02, -0.02, 0.94], ["b", -0.05, -0.06, 0.78], ["l", -0.10, -0.11, 0.44]]:
		var e: Dictionary = _TFormasBasicas._elipse(capa[0], c.x + capa[1], c.y + capa[2], r * capa[3], r * capa[3], 28)
		e["dentro"] = true
		out.append(e)
	if brillo:
		var h: Dictionary = _TFormasBasicas._elipse("h", c.x - r * 0.40, c.y - r * 0.45, r * 0.20, r * 0.16, 12)
		h["dentro"] = true
		out.append(h)
		var w: Dictionary = _TFormasBasicas._elipse("W", c.x - r * 0.46, c.y - r * 0.50, r * 0.07, r * 0.07, 8)
		w["dentro"] = true
		out.append(w)


# Algo pintado SOLO sobre la bola (manchas, motas, ojos pegados a ella).
static func _sobre(e: Dictionary) -> Dictionary:
	e["dentro"] = true
	return e


# Trazos de pelo sobre la bola: a favor del pelo, oscuros, y un par de luces. El pelo es MATE.
static func _pelo(out: Array) -> void:
	for m in [[0.32, 0.42, 0.35, 0.50], [0.42, 0.34, 0.44, 0.42], [0.56, 0.34, 0.58, 0.42],
			[0.66, 0.46, 0.69, 0.54], [0.38, 0.60, 0.41, 0.68], [0.52, 0.56, 0.54, 0.64],
			[0.62, 0.64, 0.64, 0.72], [0.46, 0.46, 0.47, 0.52]]:
		out.append(_TFormasBasicas._lin("d", m))
	for m in [[0.36, 0.38, 0.38, 0.44], [0.48, 0.30, 0.50, 0.36]]:
		out.append(_TFormasBasicas._lin("h", m))


# Una corona de oro encima de la bola: la llevan los dos reyes.
static func _corona(out: Array, y: float = 0.20) -> void:
	out.append(_TFormasBasicas._pol("g", [0.34, y + 0.10, 0.34, y - 0.02, 0.40, y + 0.04, 0.45, y - 0.06, 0.50, y + 0.03,
		0.55, y - 0.06, 0.60, y + 0.04, 0.66, y - 0.02, 0.66, y + 0.10]))
	out.append(_TFormasBasicas._pol("G", [0.34, y + 0.07, 0.66, y + 0.07, 0.66, y + 0.11, 0.34, y + 0.11]))
	out.append(_TFormasBasicas._elipse("R", 0.50, y + 0.05, 0.02, 0.02, 6))


# Las gotas que chorrean por debajo de una bola de baba.
static func _gotas(out: Array) -> void:
	out.append(_TFormasBasicas._tira("s", [0.36, 0.76, 0.36, 0.88], 0.07, 0.05))
	out.append(_TFormasBasicas._elipse("s", 0.36, 0.90, 0.035, 0.035, 8))
	out.append(_TFormasBasicas._tira("s", [0.60, 0.78, 0.61, 0.85], 0.06, 0.04))
