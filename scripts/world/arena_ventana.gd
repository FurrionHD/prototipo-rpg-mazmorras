# ============================================================
# LA FORMA DE LA ZONA DE PELEA: UNA VENTANA RECTA SOBRE EL SUELO (17/12, playtest: "que cojones con las formas de la zona
# de combate", una escalera de esquinas con entrantes). Antes, fuera de una sala se rellenaba en CIRCULO (a celdas, una
# escalera) y por cada uno que quedara fuera se pegaba otro trozo. En las cuevas casi todo es "fuera de una sala".
# Ahora siempre lo mismo: un rectangulo alrededor de donde empieza, y dentro de el el suelo al que se llega andando sin
# salir. El borde son rectas, o la propia pared.
#   1) del tamaño pedido, corrido hacia donde hay mas suelo (pegado a una pared, medio rectangulo caia en la roca);
#   2) si sale poco suelo (un pasillo), crece por los cuatro lados hasta SUELO_MIN celdas o LADO_MAX de largo;
#   3) se estira hasta los que empiezan la pelea, sin pasar de ArenaCalculo.TAM_MAX (o de lo que ya midiera);
#   4) la sala de detras de un muro no entra aunque se llegue dando la vuelta: se corta RECTO por ese lado.
# Datos puros. Lo llama ArenaCalculo.forma_de_arena; sin class_name, por preload.
# ============================================================
extends RefCounted

const CRUZ: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const LADO_MAX := 21      # "maximo 20" de largo en un pasillo (03/10), impar para que la semilla quede en medio
const SUELO_MIN := 60     # un pasillo de 3 de ancho da asi unas 20 de largo
const VUELTA := 8         # celdas de mas sobre el camino recto: rodear una columna son 2-6, rodear el muro de una sala mas
const AL_BORDE := 2       # la semilla no queda a menos de esto del borde al correr la ventana


static func forma(gen: DungeonGenerator, semilla: Vector2i, deseado: Vector2i, puntos: Array[Vector2i]) -> Dictionary:
	var r: Rect2i = _corrida(gen, semilla, deseado)
	var celdas: Array[Vector2i] = suelo_en(gen, semilla, r)
	while celdas.size() < SUELO_MIN and (r.size.x < LADO_MAX or r.size.y < LADO_MAX):
		r = _crecer(r, semilla)
		celdas = suelo_en(gen, semilla, r)
	ArenaCalculo.traza.append("ventana: %s, %d celdas de suelo" % [r, celdas.size()])
	var estirada: Rect2i = r
	for p in puntos:
		if not estirada.has_point(p):
			estirada = estirada.merge(Rect2i(p, Vector2i.ONE).grow(1))
	if estirada != r:
		r = _con_tope(estirada, ArenaCalculo.TAM_MAX.max(r.size), semilla)
		celdas = suelo_en(gen, semilla, r)
		ArenaCalculo.traza.append("  estirada a los que empiezan: %s -> %s, %d celdas" % [estirada, r, celdas.size()])
	var sin_vuelta: Rect2i = _sin_lo_de_detras(gen, semilla, r)
	if sin_vuelta != r:
		ArenaCalculo.traza.append("  sin lo de detras del muro: %s -> %s" % [r, sin_vuelta])
		r = sin_vuelta
		celdas = suelo_en(gen, semilla, r)
	var f: Dictionary = ArenaCalculo._empaquetar(celdas)
	if celdas.size() == (f["rect"] as Rect2i).get_area():
		f["mascara"] = PackedByteArray()   # todo el rectangulo es suelo
	return f


# El suelo de 'r' al que se llega andando desde 'semilla' sin salir de 'r'.
static func suelo_en(gen: DungeonGenerator, semilla: Vector2i, r: Rect2i) -> Array[Vector2i]:
	var vistas: Dictionary = {semilla: true}
	var out: Array[Vector2i] = [semilla]
	var i: int = 0
	while i < out.size():
		for d in CRUZ:
			var v: Vector2i = out[i] + d
			if not vistas.has(v) and r.has_point(v) and gen.es_suelo(v):
				vistas[v] = true
				out.append(v)
		i += 1
	return out


# LO DE DETRAS DEL MURO (el bug del 05/10: pegar arriba y que la zona cogiera la sala de abajo). Si para llegar a una
# celda hay que dar una vuelta larga, es otro sitio: se recorta la ventana por el lado que menos suelo bueno se lleve.
static func _sin_lo_de_detras(gen: DungeonGenerator, semilla: Vector2i, r: Rect2i) -> Rect2i:
	for _vuelta in 8:
		var pasos: Dictionary = {semilla: 0}
		var cola: Array[Vector2i] = [semilla]
		var i: int = 0
		while i < cola.size():
			for d in CRUZ:
				var v: Vector2i = cola[i] + d
				if not pasos.has(v) and r.has_point(v) and gen.es_suelo(v):
					pasos[v] = int(pasos[cola[i]]) + 1
					cola.append(v)
			i += 1
		var detras: Array = cola.filter(func(c): return int(pasos[c]) - absi(c.x - semilla.x) - absi(c.y - semilla.y) > VUELTA)
		if detras.is_empty():
			return r
		# Los cuatro cortes que dejan fuera la celda de detras mas cercana.
		var peor: Vector2i = detras[0]
		for c in detras:
			if (c - semilla).length_squared() < (peor - semilla).length_squared():
				peor = c
		var mejor: Rect2i = r
		var quedan: int = -1
		for corte in _cortes(r, peor, semilla):
			var n: int = 0
			for c in cola:
				if (corte as Rect2i).has_point(c) and not detras.has(c):
					n += 1
			if n > quedan:
				quedan = n
				mejor = corte
		if mejor == r:
			return r
		r = mejor
	return r


static func _cortes(r: Rect2i, c: Vector2i, semilla: Vector2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if c.x < semilla.x:
		out.append(Rect2i(Vector2i(c.x + 1, r.position.y), Vector2i(r.end.x - c.x - 1, r.size.y)))
	elif c.x > semilla.x:
		out.append(Rect2i(r.position, Vector2i(c.x - r.position.x, r.size.y)))
	if c.y < semilla.y:
		out.append(Rect2i(Vector2i(r.position.x, c.y + 1), Vector2i(r.size.x, r.end.y - c.y - 1)))
	elif c.y > semilla.y:
		out.append(Rect2i(r.position, Vector2i(r.size.x, c.y - r.position.y)))
	return out


# La ventana de 'tam' que contiene la semilla y coge mas suelo; a igual suelo, la mas centrada.
static func _corrida(gen: DungeonGenerator, semilla: Vector2i, tam: Vector2i) -> Rect2i:
	var amplia := Rect2i(semilla - tam, tam * 2 + Vector2i.ONE)
	var w: int = amplia.size.x + 1
	# Suma acumulada del suelo alcanzable: contar una ventana son cuatro lecturas.
	var suma := PackedInt32Array()
	suma.resize(w * (amplia.size.y + 1))
	for c in suelo_en(gen, semilla, amplia):
		suma[(c.y - amplia.position.y + 1) * w + (c.x - amplia.position.x + 1)] = 1
	for y in range(1, amplia.size.y + 1):
		for x in range(1, w):
			suma[y * w + x] += suma[(y - 1) * w + x] + suma[y * w + x - 1] - suma[(y - 1) * w + x - 1]
	var medio: Vector2i = semilla - tam / 2
	var mejor: Vector2i = medio
	var nota_mejor: float = -INF
	for py in range(semilla.y - tam.y + 1 + AL_BORDE, semilla.y - AL_BORDE + 1):
		for px in range(semilla.x - tam.x + 1 + AL_BORDE, semilla.x - AL_BORDE + 1):
			var a: Vector2i = Vector2i(px, py) - amplia.position
			var b: Vector2i = a + tam
			var suelo: int = suma[b.y * w + b.x] - suma[a.y * w + b.x] - suma[b.y * w + a.x] + suma[a.y * w + a.x]
			var nota: float = float(suelo) - 0.01 * float((Vector2i(px, py) - medio).length_squared())
			if nota > nota_mejor:
				nota_mejor = nota
				mejor = Vector2i(px, py)
	return Rect2i(mejor, tam)


# Una celda mas por cada lado, sin que ninguno pase de LADO_MAX ni se aleje mas de la mitad de la semilla.
static func _crecer(r: Rect2i, semilla: Vector2i) -> Rect2i:
	var medio: int = LADO_MAX / 2
	var tope := Rect2i(semilla - Vector2i(medio, medio), Vector2i(LADO_MAX, LADO_MAX))
	var g: Rect2i = r.grow(1).intersection(tope)
	return g if g != r else tope


static func _con_tope(r: Rect2i, tope: Vector2i, semilla: Vector2i) -> Rect2i:
	var tam: Vector2i = r.size.min(tope)
	return Rect2i((semilla - tam / 2).clamp(r.position, r.end - tam), tam)
