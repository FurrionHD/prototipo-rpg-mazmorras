# ============================================================
#  PRUEBA: LA ARENA CON LA FORMA DEL SITIO (03/10/2026, combate tactico en la mazmorra)
#  Pisos de verdad, peleas soltadas al azar por el suelo, y comprueba sin ventana que:
#    1) en el suelo SIEMPRE sale arena (el 19% de pasillos que antes no daba, ya da);
#    2) es una ventana recta con todo el suelo de dentro (17/12, sin escaleras: scripts/world/arena_ventana.gd);
#    3) es de una pieza y la semilla esta dentro;
#    4) el borde solo va por donde se puede salir (nunca contra la roca);
#    5) recortar_dentro deja cualquier punto dentro, y el centro de una celda de arena esta dentro;
#    6) es DETERMINISTA.
#    7) (30/10, playtest en multi) ESTIRADA para meter a todos (8 cuerpos repartidos, como dos grupos) no pasa de
#       TOPE_ZONA (13x11), salvo lo que ya midiera la base (un pasillo largo); y lo pedido tampoco.
#
#    godot --headless --path . res://tools/prueba_arena_forma.tscn
# ============================================================
extends Node

const PISOS := 12
const PUNTOS_POR_PISO := 60
const TOPE_ZONA := Vector2i(13, 11)   # lo que pidio el jefe el 30/10 (ArenaCalculo.TAM_MAX)

var _fallos: int = 0
var _casos: int = 0
var _crecidas: int = 0
var _largo_max: int = 0
var _justas: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261003
	for p in PISOS:
		var gen := DungeonGenerator.new()
		gen.generar(80, 60, 1000 + p * 7)
		_probar_piso(gen, rng, p)
	_probar_determinismo()
	_probar_tope()
	print("[forma] %d casos, %d mas largas de lo pedido (pasillos), %d con poco suelo, lado mas largo %d celdas, %d fallos"
		% [_casos, _crecidas, _justas, _largo_max, _fallos])
	print("[forma] RESULTADO: %s" % ("TODO BIEN" if _fallos == 0 else "HAY FALLOS"))
	get_tree().quit(1 if _fallos > 0 else 0)


func _probar_piso(gen: DungeonGenerator, rng: RandomNumberGenerator, piso: int) -> void:
	var suelo: Array[Vector2i] = []
	for y in gen.alto:
		for x in gen.ancho:
			if gen.es_suelo(Vector2i(x, y)):
				suelo.append(Vector2i(x, y))
	for i in PUNTOS_POR_PISO:
		var celda: Vector2i = suelo[rng.randi_range(0, suelo.size() - 1)]
		var deseado: Vector2i = ArenaCalculo.tam_deseado(rng.randi_range(1, 12))
		var f: Dictionary = ArenaCalculo.forma_de_arena(gen, gen.centro_px(celda), deseado)
		_casos += 1
		_comprobar(gen, f, celda, deseado, "piso %d punto %d" % [piso, i])


func _comprobar(gen: DungeonGenerator, f: Dictionary, semilla: Vector2i, deseado: Vector2i,
		donde: String) -> void:
	var r: Rect2i = f["rect"]
	var m: PackedByteArray = f["mascara"]
	# 1) SIEMPRE HAY ARENA.
	if not r.has_area():
		_fallo("%s: sin arena sobre una celda de suelo" % donde)
		return
	_largo_max = maxi(_largo_max, maxi(r.size.x, r.size.y))
	var celdas: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if ArenaCalculo.en_forma(r, m, Vector2i(x, y)):
				celdas.append(Vector2i(x, y))
	# 3) La semilla, dentro.
	_afirmar(ArenaCalculo.en_forma(r, m, semilla), "%s: la semilla %s fuera de su arena" % [donde, semilla])
	# 2) (17/12) UNA VENTANA RECTA: un rectangulo, y dentro de el TODO el suelo al que se llega sin salir. Nada de escaleras:
	#    si una celda de suelo toca la zona y esta dentro del rectangulo, es zona.
	const V := preload("res://scripts/world/arena_ventana.gd")
	if celdas.size() < V.SUELO_MIN:
		_justas += 1
	if r.size.x > deseado.x or r.size.y > deseado.y:
		_crecidas += 1
	_afirmar(maxi(r.size.x, r.size.y) <= V.LADO_MAX, "%s: mide %s, se pasa del tope" % [donde, r.size])
	for c in celdas:
		if not gen.es_suelo(c):
			_fallo("%s: la zona se mete en la roca en %s" % [donde, c])
			break
		for d in V.CRUZ:
			if r.has_point(c + d) and gen.es_suelo(c + d) and not ArenaCalculo.en_forma(r, m, c + d):
				_fallo("%s: %s es suelo, esta dentro del rectangulo y se queda fuera (escalera)" % [donde, c + d])
				return
	# 3) De una pieza.
	_afirmar(ArenaCalculo.trozos(r, m).size() == 1, "%s: la zona esta partida en trozos" % donde)

	# 4) y 5) LA ARENA MONTADA con el trazado: el borde nunca contra la roca, y nada se sale.
	var arena: ArenaCombate = ArenaCombate.montar(self, r, m)
	arena.poner_forma(r, m, gen)
	var cel: float = float(DungeonGenerator.CELDA)
	for tr in arena.tramos:
		var medio: Vector2 = ((tr["a"] as Vector2) + (tr["b"] as Vector2)) * 0.5
		var fuera: Vector2i = ArenaCalculo.celda_de_px(medio - (tr["n"] as Vector2) * cel * 0.5)
		_afirmar(gen.es_suelo(fuera), "%s: hay borde contra la roca en %s" % [donde, fuera])
	for c in celdas:
		var centro: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * cel
		if not arena.contiene(centro):
			_fallo("%s: el centro de la celda %s no cuenta como dentro" % [donde, c])
			break
	for p in [Vector2(-500, -500), Vector2(9999, 9999), arena.rect.get_center(),
			arena.rect.position - Vector2(20, 20), arena.rect.end + Vector2(20, 0)]:
		var q: Vector2 = arena.recortar_dentro(p)
		_afirmar(arena.contiene(q), "%s: recortar_dentro(%s) = %s, fuera" % [donde, p, q])
	arena.free()


func _probar_determinismo() -> void:
	var a := DungeonGenerator.new()
	a.generar(80, 60, 4242)
	var b := DungeonGenerator.new()
	b.generar(80, 60, 4242)
	var d: Vector2i = ArenaCalculo.tam_deseado(8)
	for y in range(0, a.alto, 3):
		for x in range(0, a.ancho, 3):
			var c := Vector2i(x, y)
			if not a.es_suelo(c):
				continue
			var fa: Dictionary = ArenaCalculo.forma_de_arena(a, a.centro_px(c), d)
			var fb: Dictionary = ArenaCalculo.forma_de_arena(b, b.centro_px(c), d)
			if fa["rect"] != fb["rect"] or fa["mascara"] != fb["mascara"]:
				_fallo("determinismo: %s da arenas distintas" % c)
				return


func _probar_tope() -> void:
	var mayor := Vector2i.ZERO
	_afirmar(ArenaCalculo.tam_deseado(30).x <= TOPE_ZONA.x and ArenaCalculo.tam_deseado(30).y <= TOPE_ZONA.y,
		"tope: con 30 enemigos se pide %s (tope %s)" % [ArenaCalculo.tam_deseado(30), TOPE_ZONA])
	var rng := RandomNumberGenerator.new()
	rng.seed = 30102026
	var estiradas := 0
	for p in 6:
		var gen := DungeonGenerator.new()
		gen.generar(80, 60, 2000 + p * 11)
		for i in 40:
			var c := Vector2i(rng.randi_range(0, gen.ancho - 1), rng.randi_range(0, gen.alto - 1))
			if not gen.es_suelo(c):
				continue
			var deseado: Vector2i = ArenaCalculo.tam_deseado(rng.randi_range(1, 12))
			var base: Dictionary = ArenaCalculo.forma_de_arena(gen, gen.centro_px(c), deseado)
			var dentro: Array = []
			for k in 8:
				var q := c + Vector2i(rng.randi_range(-10, 10), rng.randi_range(-10, 10))
				if gen.es_suelo(q):
					dentro.append(gen.centro_px(q))
			var f: Dictionary = ArenaCalculo.forma_de_arena(gen, gen.centro_px(c), deseado, dentro)
			var r: Rect2i = f["rect"]
			var tope: Vector2i = TOPE_ZONA.max((base["rect"] as Rect2i).size)
			if r.size != (base["rect"] as Rect2i).size:
				estiradas += 1
				mayor = mayor.max(r.size)
			_afirmar(r.size.x <= tope.x and r.size.y <= tope.y, "tope: piso %d punto %s estirada a %s (tope %s)" % [p, c, r.size, tope])
	print("[forma] tope: %d estiradas, la mayor %s" % [estiradas, mayor])


func _afirmar(ok: bool, mensaje: String) -> void:
	if not ok:
		_fallo(mensaje)


func _fallo(mensaje: String) -> void:
	_fallos += 1
	if _fallos <= 20:
		print("[forma] FALLO  %s" % mensaje)
