extends RefCounted
# (11/12) Lo que se ve DENTRO del tramo de escudo de la barra con un Manto (brasas / centellas / marea).
# Estilos (VERSION) para que el jefe elija: 1 Particulas, 2 Patron, 3 Brillo, 4 Marco, 5 Cristal, 6 Vivo (el 2 a fondo). Pixel: cuadros de 1 px.

static var version: int = 6   # (11/12, el jefe: "si asi esta bien": el 6 Vivo, rayo en diagonal)

# (12/12) el 4.o: LUZ (blanco dorado palido: el dorado fuerte es la costra de ambar)
# (12/12) el 5.o: la JAULA de Faraday (rayo enjaulado: violeta electrico)
# (12/12) el 6.o: SOMBRA (oscuridad: casi negro con un poso morado; las almas, palidas)
const CLARO := [Color(1.0, 0.92, 0.55), Color(1.0, 1.0, 0.8), Color(0.85, 0.97, 1.0), Color(1.0, 1.0, 0.97), Color(0.88, 0.85, 1.0),
	Color(0.78, 0.74, 0.9)]
const MEDIO := [Color(1.0, 0.6, 0.15), Color(1.0, 0.88, 0.25), Color(0.35, 0.7, 1.0), Color(1.0, 0.9, 0.62), Color(0.48, 0.32, 0.9),
	Color(0.2, 0.12, 0.3)]
const OSCURO := [Color(0.62, 0.16, 0.06), Color(0.55, 0.42, 0.05), Color(0.08, 0.25, 0.62), Color(0.78, 0.62, 0.32),
	Color(0.14, 0.07, 0.32), Color(0.04, 0.02, 0.07)]


# dibujo: 1 llamas (fuego), 2 rayos, 3 olas (agua). Pinta TODO el tramo (fondo incluido).
static func pintar(c: Control, r: Rect2, dibujo: int, _brillo: Color, t: float, ver: int = -1) -> void:
	var k: int = clampi(dibujo - 1, 0, 5)
	var v: int = ver if ver > 0 else version
	if k >= 3:   # la luz y la jaula solo tienen el Vivo
		v = 6
	_fondo(c, r, k)
	match v:
		1: _particulas(c, r, k, t)
		2: _patron(c, r, k, t)
		3: _barrido(c, r, k, t)
		4: _marco(c, r, k, t)
		5: _cristal(c, r, k, t)
		_: _vivo(c, r, k, t)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), Color(CLARO[k], 0.9))   # canto de luz arriba


static func _fondo(c: Control, r: Rect2, k: int) -> void:
	var h: int = int(r.size.y)
	for y in h:   # degradado a bandas: claro arriba, oscuro abajo
		var f: float = float(y) / maxf(h - 1, 1)
		var col: Color = MEDIO[k].lerp(OSCURO[k], snappedf(f, 0.25))
		c.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, 1.0), col)


static func _hash(i: int) -> float:
	return fmod(absf(sin(i * 12.9898) * 43758.5453), 1.0)


# 1 PARTICULAS: ascuas que suben / chispas que saltan / burbujas que suben.
static func _particulas(c: Control, r: Rect2, k: int, t: float) -> void:
	var n: int = int(r.size.x / 5.0) + 2
	for i in n:
		var x: float = r.position.x + floorf(_hash(i) * r.size.x)
		var vel: float = 0.6 + _hash(i + 50) * 0.8
		var f: float = fmod(t * vel + _hash(i + 99), 1.0)
		match k:
			0:   # ascua: sube y se apaga, con un pelo de vaiven
				var y: float = r.end.y - 1.0 - floorf(f * r.size.y)
				x += floorf(sin(t * 3.0 + i) * 1.0)
				c.draw_rect(Rect2(x, y, 1.0, 1.0), Color(CLARO[0], 1.0 - f * 0.7))
				if f < 0.4 and y + 1.0 < r.end.y:   # la cola, sin salirse por abajo
					c.draw_rect(Rect2(x, y + 1.0, 1.0, 1.0), Color(MEDIO[0].lightened(0.2), 0.8))
			1:   # chispa: aparece, hace una cruz y se va
				if f < 0.25:
					var y2: float = r.position.y + 1.0 + floorf(_hash(i + 7 + int(t * vel)) * (r.size.y - 2.0))
					c.draw_rect(Rect2(x, y2, 1.0, 1.0), Color(1, 1, 1))
					if f < 0.12:
						for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
							c.draw_rect(Rect2(Vector2(x, y2) + d, Vector2.ONE), Color(CLARO[1], 0.8))
			_:   # burbuja: sube haciendo eses
				var y3: float = r.end.y - 2.0 - floorf(f * (r.size.y - 1.0))
				x += floorf(sin(t * 4.0 + i * 2.0) * 1.0)
				var col := Color(CLARO[2], 0.95 - f * 0.5)
				c.draw_rect(Rect2(x, y3, 1.0, 1.0), col)
				if _hash(i + 3) > 0.6:   # las gordas: aro de 2
					c.draw_rect(Rect2(x + 1.0, y3, 1.0, 1.0), Color(col, col.a * 0.6))


# 2 PATRON: lenguas de fuego con su nucleo / un rayo que cruza y parpadea / dos olas con espuma.
static func _patron(c: Control, r: Rect2, k: int, t: float) -> void:
	var h: float = r.size.y
	match k:
		0:
			var x: float = r.position.x
			var i: int = 0
			while x < r.end.x:
				var alto: float = floorf(h * (0.45 + 0.4 * absf(sin(t * 3.2 + i * 1.7))))
				var ancho: int = 3
				for j in ancho:   # lengua: triangulo de 3 px, punta en el medio
					var a: float = alto - absf(j - 1) * floorf(alto * 0.4)
					var x0: float = x + j
					if x0 >= r.end.x:
						break
					c.draw_rect(Rect2(x0, r.end.y - a, 1.0, a), MEDIO[0].lightened(0.15))
					if j == 1:   # nucleo amarillo
						c.draw_rect(Rect2(x0, r.end.y - floorf(a * 0.6), 1.0, floorf(a * 0.6)), CLARO[0])
				x += 4.0
				i += 1
		1:
			var paso: int = int(floorf(t * 10.0))
			var y: float = r.position.y + floorf(h * 0.5)
			var x2: float = r.position.x
			var j2: int = 0
			var vivo: bool = (paso % 7) != 0   # de vez en cuando se apaga un instante
			while x2 < r.end.x and vivo:
				var salto: float = floorf((_hash(j2 * 13 + paso) - 0.5) * h * 0.7)
				var ny: float = clampf(y + salto, r.position.y + 1.0, r.end.y - 2.0)
				var a2: float = minf(y, ny)
				c.draw_rect(Rect2(x2 - 1.0, a2 - 1.0, 3.0, absf(ny - y) + 3.0), Color(CLARO[1], 0.35))   # resplandor
				c.draw_rect(Rect2(x2, a2, 1.0, absf(ny - y) + 1.0), Color(1, 1, 1))
				c.draw_rect(Rect2(x2 + 1.0, ny, 2.0, 1.0), Color(1, 1, 1))
				y = ny
				x2 += 3.0
				j2 += 1
		_:
			for x3 in range(int(r.position.x), int(r.end.x)):
				var y1: float = r.position.y + floorf(h * 0.3 + sin(x3 * 0.45 - t * 3.0) * h * 0.18)
				var y2: float = r.position.y + floorf(h * 0.62 + sin(x3 * 0.3 + t * 2.2 + 1.0) * h * 0.14)
				c.draw_rect(Rect2(x3, y2, 1.0, r.end.y - y2), Color(OSCURO[2], 0.55))   # ola de atras
				c.draw_rect(Rect2(x3, y1, 1.0, 1.0), CLARO[2])   # espuma
				c.draw_rect(Rect2(x3, y1 + 1.0, 1.0, 1.0), Color(CLARO[2], 0.5))


# 3 BRILLO: el fondo del color y una franja de luz que lo recorre cada 1,6 s, con su motivo pequeño quieto.
static func _barrido(c: Control, r: Rect2, k: int, t: float) -> void:
	var h: float = r.size.y
	var f: float = fmod(t / 1.6, 1.0)
	var cx: float = r.position.x - 8.0 + f * (r.size.x + 16.0)
	for x in range(int(r.position.x), int(r.end.x)):
		var d: float = absf(x - cx)
		if d < 5.0:
			var a: float = snappedf(1.0 - d / 5.0, 0.25) * 0.7
			for y in int(h):   # franja inclinada
				if absf((x - cx) + (y - h * 0.5) * 0.6) < 2.5:
					c.draw_rect(Rect2(x, r.position.y + y, 1.0, 1.0), Color(CLARO[k], a))
	# motivo: cada 9 px una marquita del elemento
	var x4: float = r.position.x + 4.0
	while x4 < r.end.x - 2.0:
		var y4: float = r.position.y + floorf(h * 0.5)
		match k:
			0:
				c.draw_rect(Rect2(x4, y4 - 1.0, 1.0, 3.0), Color(CLARO[0], 0.55))
				c.draw_rect(Rect2(x4 - 1.0, y4, 3.0, 2.0), Color(CLARO[0], 0.35))
			1:
				c.draw_rect(Rect2(x4, y4 - 2.0, 1.0, 2.0), Color(CLARO[1], 0.6))
				c.draw_rect(Rect2(x4 - 1.0, y4, 2.0, 1.0), Color(CLARO[1], 0.6))
				c.draw_rect(Rect2(x4 - 1.0, y4 + 1.0, 1.0, 2.0), Color(CLARO[1], 0.6))
			_:
				c.draw_rect(Rect2(x4 - 1.0, y4, 3.0, 1.0), Color(CLARO[2], 0.5))
				c.draw_rect(Rect2(x4, y4 - 1.0, 1.0, 1.0), Color(CLARO[2], 0.5))
		x4 += 9.0


# 4 MARCO (como los juegos grandes: el tramo limpio y legible; lo del elemento va en el BORDE y en lo que se escapa
# por fuera): brillo que recorre, marco del color que palpita y ascuas / chispas / gotas que salen por encima.
static func _marco(c: Control, r: Rect2, k: int, t: float) -> void:
	_barrido_suave(c, r, k, t)
	var late: float = 0.55 + 0.45 * absf(sin(t * 2.4))
	var borde := Color(CLARO[k], snappedf(late, 0.25))
	c.draw_rect(Rect2(r.position.x, r.position.y - 1.0, r.size.x, 1.0), borde)
	c.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 1.0), Color(borde, borde.a * 0.6))
	c.draw_rect(Rect2(r.end.x, r.position.y - 1.0, 1.0, r.size.y + 2.0), borde)
	var n: int = int(r.size.x / 8.0) + 2
	for i in n:
		var x: float = r.position.x + floorf(_hash(i) * r.size.x)
		var vel: float = 0.5 + _hash(i + 50) * 0.7
		var f: float = fmod(t * vel + _hash(i + 99), 1.0)
		match k:
			0:   # ascuas que salen por arriba y se apagan
				var y: float = r.position.y - 1.0 - floorf(f * 7.0)
				x += floorf(sin(t * 2.5 + i) * 1.0)
				c.draw_rect(Rect2(x, y, 1.0, 1.0), Color(CLARO[0] if f < 0.5 else MEDIO[0], 1.0 - f))
			1:   # chispas que saltan en el borde y vuelven
				if f < 0.3:
					var arriba: bool = _hash(i + int(t * vel) * 7) > 0.5
					var y2: float = (r.position.y - 2.0 - floorf(f * 6.0)) if arriba else (r.end.y + 1.0 + floorf(f * 4.0))
					c.draw_rect(Rect2(x, y2, 1.0, 1.0), Color(1, 1, 1, 1.0 - f * 2.0))
					c.draw_rect(Rect2(x + 1.0, y2 + (1.0 if arriba else -1.0), 1.0, 1.0), Color(CLARO[1], 0.7 - f * 2.0))
			_:   # gotas que saltan y caen en la barra
				var arco: float = sin(f * PI)
				var y3: float = r.position.y - 1.0 - floorf(arco * 5.0)
				c.draw_rect(Rect2(x + floorf(f * 3.0), y3, 1.0, 1.0), Color(CLARO[2], 0.9 - f * 0.4))


static func _barrido_suave(c: Control, r: Rect2, k: int, t: float) -> void:
	var f: float = fmod(t / 2.2, 1.0)
	var cx: float = r.position.x - 6.0 + f * (r.size.x + 12.0)
	for x in range(int(r.position.x), int(r.end.x)):
		var d: float = absf(x - cx)
		if d < 4.0:
			c.draw_rect(Rect2(x, r.position.y + 1.0, 1.0, r.size.y - 2.0), Color(CLARO[k], snappedf(1.0 - d / 4.0, 0.25) * 0.45))


# 5 CRISTAL (lo de los juegos que lucen: frasco de cristal): reflejo fijo arriba, el elemento vivo DENTRO
# (particulas del 1, mas despacio), un brillo que pasa y el canto que respira.
static func _cristal(c: Control, r: Rect2, k: int, t: float) -> void:
	_particulas(c, r, k, t * 0.8)
	_barrido_suave(c, r, k, t)
	var h: float = r.size.y
	c.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), Color(1, 1, 1, 0.55))   # reflejo
	c.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, maxf(r.size.x * 0.35, 1.0), 1.0), Color(1, 1, 1, 0.3))
	c.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(OSCURO[k].darkened(0.3), 0.9))   # fondo del frasco
	var late: float = snappedf(0.35 + 0.35 * absf(sin(t * 2.0)), 0.125)
	c.draw_rect(Rect2(r.end.x - 1.0, r.position.y, 1.0, h), Color(CLARO[k], late + 0.2))   # el canto del escudo respira
	c.draw_rect(Rect2(r.position.x, r.position.y, 1.0, h), Color(CLARO[k], late))


# Al perder escudo (cualquier estilo): el trozo perdido queda BLANCO y se apaga en 0,45 s, y el que queda destella 0,12 s.
# El tramo va pegado a la izquierda (como la vida) y se gasta de derecha a izquierda: el perdido queda a su derecha.
static func golpe(c: Control, r: Rect2, w: float, fantasma: float, maximo: float, dt: float) -> void:
	if dt < 0.0 or dt > 0.45:
		return
	var a: float = snappedf(1.0 - dt / 0.45, 0.25)
	var x1: float = r.end.x
	var x2: float = clampf(r.position.x + w * fantasma / maximo, x1, w)   # desde donde empieza el tramo
	if x2 > x1:
		c.draw_rect(Rect2(x1, r.position.y, x2 - x1, r.size.y), Color(1, 1, 1, a * 0.85))
	if dt < 0.12:
		c.draw_rect(r, Color(1, 1, 1, 0.35))


# 6 VIVO (11/12, del 2, "el mas animado con su elemento"): el elemento en DOS capas que se mueven distinto, con
# lo que salta de el, y el acabado de cristal (reflejo arriba, fondo oscuro abajo).
static func _vivo(c: Control, r: Rect2, k: int, t: float) -> void:
	match k:
		0: _vivo_fuego(c, r, t)
		1: _vivo_rayo(c, r, t)
		2: _vivo_agua(c, r, t)
		3: _vivo_luz(c, r, t)
		4: _vivo_jaula(c, r, t)
		_: _vivo_sombra(c, r, t)
	c.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), Color(1, 1, 1, 0.35))   # reflejo
	c.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(OSCURO[k].darkened(0.4), 0.9))


static func _ruido(x: float, t: float, sem: float) -> float:   # 0..1, suave en x y en t
	return 0.5 + 0.25 * sin(x * 0.9 + t * 5.1 + sem) + 0.25 * sin(x * 0.37 - t * 3.3 + sem * 2.0)


static func _vivo_fuego(c: Control, r: Rect2, t: float) -> void:
	var h: float = r.size.y
	for xi in range(int(r.position.x), int(r.end.x)):
		var x: float = float(xi)
		var atras: float = floorf(h * (0.55 + 0.4 * _ruido(x, t, 0.0)))   # llamas de atras: rojas, altas
		c.draw_rect(Rect2(x, r.end.y - atras, 1.0, atras), Color(0.85, 0.25, 0.08))
		var medio: float = floorf(h * (0.35 + 0.4 * _ruido(x * 1.3, t * 1.4, 3.0)))
		c.draw_rect(Rect2(x, r.end.y - medio, 1.0, medio), MEDIO[0])
		var nucleo: float = floorf(h * (0.12 + 0.3 * _ruido(x * 1.7, t * 1.9, 7.0)))
		c.draw_rect(Rect2(x, r.end.y - nucleo, 1.0, nucleo), CLARO[0])
	for i in int(r.size.x / 6.0) + 1:   # chispas que se escapan por arriba
		var f: float = fmod(t * (0.9 + _hash(i) * 0.6) + _hash(i + 9), 1.0)
		var x2: float = r.position.x + floorf(_hash(i + 3) * r.size.x) + floorf(sin(t * 4.0 + i) * 1.0)
		var y2: float = r.position.y + floorf(h * 0.4) - floorf(f * (h * 0.4 + 5.0))
		c.draw_rect(Rect2(x2, y2, 1.0, 1.0), Color(CLARO[0], 1.0 - f))


static func _vivo_rayo(c: Control, r: Rect2, t: float) -> void:
	var h: float = r.size.y
	for fila in 3:   # CORRIENTE: rayitas de energia que corren hacia la derecha a distinta velocidad
		var yf: float = r.position.y + floorf(h * (0.25 + 0.25 * fila))
		var vel: float = 40.0 + fila * 18.0
		var x0: float = fmod(t * vel + fila * 7.0, 9.0)
		var x: float = r.position.x + x0 - 9.0
		while x < r.end.x:
			for d in 3:
				var xx: float = x + d
				if xx >= r.position.x and xx < r.end.x:
					c.draw_rect(Rect2(xx, yf, 1.0, 1.0), Color(CLARO[1], 0.25 + 0.2 * d))
			x += 9.0
	var paso: int = int(floorf(t * 14.0))
	if paso % 29 == 0:   # fogonazo: todo el tramo se enciende un instante
		c.draw_rect(r, Color(1, 1, 0.85, 0.5))
	_rayo_camino(c, r, paso - 1, Color(CLARO[1], 0.3), false)   # el de antes se queda un instante (rastro)
	_rayo_camino(c, r, paso, Color(1, 1, 1), true)
	for i in 3:   # chispas que saltan fuera
		var f: float = fmod(t * 2.5 + _hash(i + 40), 1.0)
		if f < 0.3:
			var x3: float = r.position.x + floorf(_hash(i + int(t * 2.5) * 5) * r.size.x)
			var arriba: bool = i % 2 == 0
			var y3: float = (r.position.y - 1.0 - floorf(f * 8.0)) if arriba else (r.end.y + floorf(f * 6.0))
			c.draw_rect(Rect2(x3, y3, 1.0, 1.0), Color(1, 1, 1, 1.0 - f * 3.0))


# Un rayo de punta a punta del tramo: quiebros cada 3-5 px unidos en DIAGONAL (linea de pixeles, nada de
# escalones cuadrados), con halo y ramas cortas (solo el principal).
static func _rayo_camino(c: Control, r: Rect2, paso: int, col: Color, principal: bool) -> void:
	var h: float = r.size.y
	var p0 := Vector2(r.position.x, r.position.y + floorf(h * (0.3 + 0.4 * _hash(paso * 3))))
	var j: int = 0
	while p0.x < r.end.x - 1.0:
		var dx: float = 3.0 + floorf(_hash(j * 5 + paso) * 3.0)
		var dy: float = floorf((_hash(j * 13 + paso * 7) - 0.5) * h * 0.9)
		var p1 := Vector2(minf(p0.x + dx, r.end.x - 1.0), clampf(p0.y + dy, r.position.y + 1.0, r.end.y - 2.0))
		if principal:
			_linea_px(c, r, p0 + Vector2(0, -1), p1 + Vector2(0, -1), Color(CLARO[1], 0.35))   # halo
			_linea_px(c, r, p0 + Vector2(0, 1), p1 + Vector2(0, 1), Color(CLARO[1], 0.35))
		_linea_px(c, r, p0, p1, col)
		if principal and _hash(j + paso * 3) > 0.7:   # rama corta en diagonal
			var d: float = -1.0 if p1.y > r.position.y + h * 0.5 else 1.0
			_linea_px(c, r, p1, p1 + Vector2(3, d * 3), Color(CLARO[1], 0.75))
		p0 = p1
		j += 1


# Linea de pixeles de 1 px (Bresenham), recortada al tramo.
static func _linea_px(c: Control, r: Rect2, a: Vector2, b: Vector2, col: Color) -> void:
	var x0: int = int(a.x)
	var y0: int = int(a.y)
	var x1: int = int(b.x)
	var y1: int = int(b.y)
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	for _i in 64:
		if x0 >= r.position.x and x0 < r.end.x and y0 >= r.position.y and y0 < r.end.y:
			c.draw_rect(Rect2(x0, y0, 1, 1), col)
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


static func _vivo_agua(c: Control, r: Rect2, t: float) -> void:
	var h: float = r.size.y
	for xi in range(int(r.position.x), int(r.end.x)):
		var x: float = float(xi)
		var y2: float = r.position.y + floorf(h * 0.45 + sin(x * 0.28 + t * 2.0 + 1.0) * h * 0.16)   # ola de atras
		c.draw_rect(Rect2(x, y2, 1.0, r.end.y - y2), Color(OSCURO[2], 0.6))
		var y1: float = r.position.y + floorf(h * 0.25 + sin(x * 0.45 - t * 3.0) * h * 0.15)   # ola de delante
		c.draw_rect(Rect2(x, y1, 1.0, 1.0), CLARO[2])
		if sin(x * 0.45 - t * 3.0) > 0.7:   # espuma en las crestas
			c.draw_rect(Rect2(x, y1 - 1.0, 1.0, 1.0), Color(1, 1, 1, 0.9))
		if fmod(x * 7.0 + floorf(t * 3.0) * 13.0, 17.0) < 1.0:   # destellos de luz en el agua
			c.draw_rect(Rect2(x, r.position.y + floorf(h * 0.6), 1.0, 1.0), Color(1, 1, 1, 0.5))
	for i in int(r.size.x / 7.0) + 1:   # burbujas que suben y gotas que saltan por arriba
		var f: float = fmod(t * (0.7 + _hash(i) * 0.5) + _hash(i + 9), 1.0)
		var x2: float = r.position.x + floorf(_hash(i + 3) * r.size.x) + floorf(sin(t * 3.0 + i * 2.0))
		var y2b: float = r.end.y - 2.0 - floorf(f * (h - 2.0))
		c.draw_rect(Rect2(x2, y2b, 1.0, 1.0), Color(CLARO[2], 0.9 - f * 0.5))
		if i % 3 == 0 and f > 0.7:
			var g: float = (f - 0.7) / 0.3
			c.draw_rect(Rect2(x2 + 1.0, r.position.y - 1.0 - floorf(sin(g * PI) * 4.0), 1.0, 1.0), Color(CLARO[2], 0.9))


# (12/12) LUZ: haces de luz en diagonal que barren despacio (como rayos de sol entrando), un latido de brillo, destellos en
# cruz que se encienden y se apagan, y plumitas de luz que se escapan por arriba.
static func _vivo_luz(c: Control, r: Rect2, t: float) -> void:
	var h: int = int(r.size.y)
	var late: float = 0.5 + 0.5 * sin(t * 2.2)
	for xi in range(int(r.position.x), int(r.end.x)):
		for y in h:
			var d: float = float(xi) + float(y) * 0.7   # en diagonal
			var haz: float = maxf(sin(d * 0.21 - t * 1.6), 0.0) * 0.7 + maxf(sin(d * 0.09 + t * 0.9 + 1.0), 0.0) * 0.5
			var a: float = snappedf(clampf(haz * (0.55 + 0.25 * late), 0.0, 1.0), 0.25)
			if a > 0.0:
				c.draw_rect(Rect2(xi, r.position.y + y, 1.0, 1.0), Color(CLARO[3], a))
	for i in int(r.size.x / 9.0) + 1:   # destellos en cruz
		var f: float = fmod(t * (0.5 + _hash(i) * 0.4) + _hash(i + 5), 1.0)
		if f > 0.35:
			continue
		var b: float = sin(f / 0.35 * PI)
		var p := Vector2(r.position.x + floorf(_hash(i + 2) * r.size.x), r.position.y + floorf(_hash(i + 7) * maxf(r.size.y - 1.0, 1.0)))
		c.draw_rect(Rect2(p, Vector2.ONE), Color(1, 1, 1, b))
		if b > 0.6:
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				c.draw_rect(Rect2(p + o, Vector2.ONE), Color(1, 1, 0.9, 0.6 * b))
	for i in int(r.size.x / 7.0) + 1:   # plumitas de luz que se escapan por arriba, meciendose
		var f2: float = fmod(t * (0.45 + _hash(i + 11) * 0.3) + _hash(i + 13), 1.0)
		var x2: float = r.position.x + floorf(_hash(i + 17) * r.size.x) + floorf(sin(t * 2.0 + i) * 2.0)
		var y2: float = r.position.y + 1.0 - floorf(f2 * 6.0)
		c.draw_rect(Rect2(x2, y2, 1.0, 2.0), Color(MEDIO[3], 1.0 - f2))


# (12/12, el jefe: "cambia la barra de la jaula"): RAYO ENJAULADO. Barrotes de energia (cada 6 px) que laten por turnos,
# arcos que saltan de un barrote al de al lado en zigzag, y chispas que se escapan entre las rejas.
static func _vivo_jaula(c: Control, r: Rect2, t: float) -> void:
	var h: float = r.size.y
	var sep: float = 6.0
	var n: int = int(floorf(r.size.x / sep))
	for i in n + 1:   # los barrotes
		var x: float = r.position.x + 2.0 + i * sep
		if x >= r.end.x:
			break
		var late: float = 0.5 + 0.5 * sin(t * 6.0 - i * 0.9)
		c.draw_rect(Rect2(x - 1.0, r.position.y, 3.0, h), Color(MEDIO[4], 0.35 + 0.25 * late))   # su resplandor
		c.draw_rect(Rect2(x, r.position.y, 1.0, h), CLARO[4].lerp(Color(1, 1, 1), late * 0.6))
		c.draw_rect(Rect2(x - 1.0, r.position.y + 1.0, 3.0, 1.0), Color(1, 1, 1, 0.5 * late))       # remache de arriba
	var paso: int = int(floorf(t * 12.0))
	for a in 2:   # dos arcos vivos: saltan entre dos barrotes vecinos en zigzag
		var i0: int = int(_hash(paso * 7 + a * 31) * maxf(n - 1, 1))
		var x0: float = r.position.x + 2.0 + i0 * sep
		var x1: float = minf(x0 + sep, r.end.x - 1.0)
		var y: float = r.position.y + 1.0 + floorf(_hash(paso * 3 + a * 17) * (h - 3.0))
		var p0 := Vector2(x0, y)
		var k: int = 0
		while p0.x < x1:
			var p1 := Vector2(minf(p0.x + 2.0, x1), clampf(p0.y + (2.0 if k % 2 == 0 else -2.0) * (1.0 if a == 0 else -1.0),
				r.position.y + 1.0, r.end.y - 2.0))
			_linea_px(c, r, p0, p1, Color(1, 1, 1))
			p0 = p1
			k += 1
		c.draw_rect(Rect2(x0 - 1.0, y - 1.0, 3.0, 3.0), Color(CLARO[4], 0.6))   # donde nace, se enciende el barrote
	for i in 3:   # chispas que se escapan entre las rejas
		var f: float = fmod(t * 2.2 + _hash(i + 70), 1.0)
		if f < 0.35:
			var x3: float = r.position.x + 2.0 + floorf(_hash(i + int(t * 2.2) * 5) * n) * sep
			var arriba: bool = i % 2 == 0
			var y3: float = (r.position.y - 1.0 - floorf(f * 7.0)) if arriba else (r.end.y + floorf(f * 5.0))
			c.draw_rect(Rect2(x3 + (1.0 if i == 1 else -1.0) * floorf(f * 4.0), y3, 1.0, 1.0), Color(CLARO[4], 1.0 - f * 2.5))


# (12/12, el jefe: "almas moviendose, almas oscuras"): SOMBRA. Humo negro que se arrastra en dos capas y, dentro,
# almas: una cabeza palida con los ojos huecos y una cola que ondula detras; van y vienen despacio, cada una a su
# ritmo, se apagan y vuelven a salir; alguna se asoma por encima de la barra.
static func _vivo_sombra(c: Control, r: Rect2, t: float) -> void:
	var h: float = r.size.y
	for capa in 2:   # el humo: manchas que se arrastran a dos velocidades
		var vel: float = 6.0 + capa * 5.0
		var x: float = r.position.x
		while x < r.end.x:
			var n: float = _ruido(x * 0.6 + capa * 11.0, t * (0.35 + capa * 0.2), capa * 3.0 + t * vel * 0.02)
			var alto: float = floorf(h * (0.25 + 0.55 * n))
			var y0: float = r.end.y - alto if capa == 0 else r.position.y
			var col: Color = Color(MEDIO[5].lerp(Color(0.32, 0.16, 0.42), n * 0.5), 0.55 if capa == 0 else 0.35)
			c.draw_rect(Rect2(x, y0, 1.0, alto), col)
			x += 1.0
	# (12/12, el jefe: "parecen espermatozoides"): ya no van con cola. Son FANTASMAS: cabeza redonda, ojos huecos y
	# boca, el cuerpo que se ensancha hacia abajo y el bajo deshilachado que ondea; suben despacio desde el fondo
	# meciendose de lado y se deshacen arriba, con un halo morado alrededor.
	var n_almas: int = maxi(3, int(r.size.x / 13.0))
	var cuerpo := [".###.", "#o#o#", "#####", "##o##", "#####"]
	var bajos := ["#.#.#", ".#.#."]
	for i in n_almas:
		var ciclo: float = 3.0 + _hash(i + 5) * 2.0
		var f: float = fmod(t / ciclo + _hash(i + 9), 1.0)               # su vida: sube y se deshace
		var x0: float = r.position.x + 3.0 + floorf((float(i) + 0.5) / n_almas * (r.size.x - 6.0))
		var hx: float = x0 + floorf(sin(t * 1.6 + i * 2.1) * 2.0)
		var hy: float = floorf(r.end.y + 1.0 - f * (h + 6.0))              # de abajo arriba
		var a: float = clampf(minf(f * 4.0, (1.0 - f) * 2.5), 0.0, 1.0)
		var dibujo: Array = cuerpo + [bajos[int(t * 5.0 + i) % 2]]
		for dy in dibujo.size():
			for dx in 5:
				var ch: String = dibujo[dy][dx]
				var px: float = hx + dx - 2.0
				var py: float = hy + dy - 3.0
				if px < r.position.x or px >= r.end.x or py < r.position.y or py >= r.end.y:
					continue
				if ch == ".":
					continue
				var col: Color = Color(OSCURO[5], a) if ch == "o" else Color(CLARO[5], _q8(a * (0.95 - dy * 0.1)))
				c.draw_rect(Rect2(px, py, 1.0, 1.0), col)
		for dy in [-4, 3]:   # halo morado arriba y abajo
			var py2: float = hy + dy
			if py2 >= r.position.y and py2 < r.end.y and hx - 1.0 >= r.position.x and hx + 2.0 <= r.end.x:
				c.draw_rect(Rect2(hx - 1.0, py2, 3.0, 1.0), Color(0.5, 0.3, 0.75, _q8(a * 0.4)))


static func _q8(a: float) -> float:   # transparencia a escalones de 1/8
	return floorf(clampf(a, 0.0, 1.0) * 8.0) / 8.0
