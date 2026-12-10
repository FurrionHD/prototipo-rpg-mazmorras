# ============================================================
# LOS SITIOS DEL PUZLE, ELEGIDOS AL ABRIRSE LA RUINA (10/12; memoria ruinas-puzle-mecanismos-pared). El jefe: "repartidos
# por las habitaciones", "los puzles no pueden venir creados de base: se generan en el momento en que se abre la zona, para
# que no siempre sean el mismo". Lo llama LA SALA (scripts/net/red/ruinas_puzle_sala.gd) con su dado en cada apertura y se
# lo manda a los juegos. Solo elige celdas LIBRES: suelo, y ni los bultos ni las piezas del ambiente de la ruina
# (ruinas_ambiente: lo grande, lo suelto, lo colgado del muro). Devuelve:
#   "pared"     [Vector2i]  un sitio en la pared de arriba de varias salas (al azar a lo largo de ella; ni la del cofre)
#   "palancas"  [Vector2i]  3-4 seguidas en la pared de arriba de una sala (la del puzle, al azar)
#   "placas"    [Vector2i]  3 en el suelo de esa sala, en una fila al azar, separadas una celda
#   "nota"      la celda de la nota, en otra sala (-1, -1 = no hay sitio)
# Sin class_name: por preload.
# ============================================================
extends RefCounted

const _Amb := preload("res://scripts/world/piso/ruinas_ambiente.gd")
const MAX_PALANCAS := 4
const PLACAS := 3


static func elegir(gen, i: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = gen.ruinas[i]
	var out: Dictionary = {"pared": [], "palancas": [], "placas": [], "nota": Vector2i(-1, -1)}
	var salas: Array = r["salas"]
	var kc: int = int(r.get("cofre", -1))
	var ocupa: Dictionary = _ocupadas(gen, i)
	var libre := func(c: Vector2i) -> bool: return gen.es_suelo(c) and not ocupa.has(c)
	var orden: Array = []
	for k in salas.size():
		if k != kc:
			orden.append(k)
	_barajar(orden, rng)
	# LA SALA DEL PUZLE: la primera (al azar) con sitio para 3 palancas seguidas y una fila de placas
	var kp: int = -1
	for k in orden:
		var tramo: Array = _tramo_mas_largo(_pared(salas[k], gen, libre))
		var fila: Array = _fila_placas(salas[k], libre, rng)
		if tramo.size() >= 3 and not fila.is_empty():
			kp = k
			var n: int = mini(MAX_PALANCAS, tramo.size()) if rng.randf() < 0.5 else 3
			var desde: int = rng.randi_range(0, tramo.size() - n)
			out["palancas"] = tramo.slice(desde, desde + n)
			out["placas"] = fila
			break
	# UN SITIO EN LA PARED DE CADA SALA (menos la del puzle si la hay), al azar a lo largo de ella
	for k in orden:
		if k == kp:
			continue
		var h: Array = _pared(salas[k], gen, libre)
		if not h.is_empty():
			(out["pared"] as Array).append(h[rng.randi_range(0, h.size() - 1)])
	# LA NOTA: en una sala que no sea la del puzle (ni la del cofre), en el suelo libre
	for k in orden:
		if k == kp:
			continue
		var dentro: Rect2i = (salas[k] as Rect2i).grow(-1)
		var libres: Array = []
		for y in range(dentro.position.y + 1, dentro.end.y):
			for x in range(dentro.position.x, dentro.end.x):
				var c := Vector2i(x, y)
				if libre.call(c) and not (out["pared"] as Array).has(c):
					libres.append(c)
		if not libres.is_empty():
			out["nota"] = libres[rng.randi_range(0, libres.size() - 1)]
			break
	return out


# Lo que ya ocupa el ambiente de la ruina i (los bultos y cada pieza planeada) CON LO QUE TAPA SU DIBUJO: las de al lado y,
# como en 3/4 lo alto sube, las dos de encima (10/12, en las fotos: una columna tapaba una palanca y un muro roto la
# estanteria).
static func _ocupadas(gen, i: int) -> Dictionary:
	var out: Dictionary = {}
	var cs: Array = (_Amb.bultos(gen) as Dictionary).keys()
	for e in gen.get_meta(_Amb.META_PLAN, []):
		if int(e.get("i", -1)) == i and String(e.get("tipo", "")) != "grietas":
			cs.append(e["c"])
	for c in cs:
		for dy in range(-2, 2):
			for dx in range(-1, 2):
				out[(c as Vector2i) + Vector2i(dx, dy)] = true
	return out


# Las celdas libres de la fila de arriba de una sala con el MURO encima (no una entrada), sin las esquinas.
static func _pared(s: Rect2i, gen, libre: Callable) -> Array:
	var out: Array = []
	for x in range(s.position.x + 1, s.end.x - 1):
		var c := Vector2i(x, s.position.y)
		if libre.call(c) and gen.es_solido(c + Vector2i.UP):
			out.append(c)
	return out


# PLACAS celdas libres en una fila de la sala (lejos de la pared de arriba), separadas una; [] si no caben.
static func _fila_placas(s: Rect2i, libre: Callable, rng: RandomNumberGenerator) -> Array:
	var dentro: Rect2i = s.grow(-1)
	var filas: Array = []
	for y in range(dentro.position.y + 1, dentro.end.y):
		filas.append(y)
	_barajar(filas, rng)
	for y in filas:
		var ok: Array = []
		for x in range(dentro.position.x, dentro.end.x - (PLACAS - 1) * 2):
			var todas: bool = true
			for j in PLACAS:
				todas = todas and libre.call(Vector2i(x + j * 2, y))
			if todas:
				ok.append(x)
		if not ok.is_empty():
			var x0: int = ok[rng.randi_range(0, ok.size() - 1)]
			var fila: Array = []
			for j in PLACAS:
				fila.append(Vector2i(x0 + j * 2, y))
			return fila
	return []


static func _tramo_mas_largo(lista: Array) -> Array:
	var mejor: Array = []
	var actual: Array = []
	for c in lista:
		if not actual.is_empty() and (c as Vector2i).x != (actual[-1] as Vector2i).x + 1:
			actual = []
		actual.append(c)
		if actual.size() > mejor.size():
			mejor = actual.duplicate()
	return mejor


static func _barajar(a: Array, rng: RandomNumberGenerator) -> void:
	for j in range(a.size() - 1, 0, -1):
		var o: int = rng.randi_range(0, j)
		var x = a[j]
		a[j] = a[o]
		a[o] = x
