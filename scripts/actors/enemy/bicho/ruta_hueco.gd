# ============================================================
# EL CAMINO POR DONDE CABE (17/12, el jefe: "no caben entre los arboles y aun asi siguen intentando ir recto a por los
# cristales; que esquiven los obstaculos por donde tengan hueco"). Para ir a algo QUIETO (un cristal): se calcula una vez y se
# sigue. Persiguiendote no se usa: ahi valen las antenas de esquivar.gd, que reaccionan a cada paso tuyo.
#
# Es un A* sobre puntos cada PASO px alrededor del bicho. Si cabe en un punto se le pregunta a la fisica con SU caja de
# choque y solo al llegar a el, asi que con el camino facil se miran unos pocos.
# (lo usa comer_cristales.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

const PASO := 16.0
const TOPE := 700          # puntos mirados como mucho: mas alla, se da por que no hay camino
const HOLGURA := 3.0       # lo que se le pide de mas al hueco
const VECINOS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


# Los puntos por los que ir desde donde esta hasta quedar a 'alcance' de 'meta' (el ultimo). Vacio = no hay por donde.
static func buscar(bicho: Node2D, meta: Vector2, alcance: float, tope: int = TOPE) -> Array:
	var desde: Vector2 = bicho.global_position
	var q := _consulta(bicho, HOLGURA)
	if q == null:
		return [meta]
	var hacia: Vector2 = meta - desde
	var recto: Vector2 = desde + hacia.normalized() * maxf(hacia.length() - alcance + 1.0, 0.0)
	if _libre_recto(bicho, q, desde, recto):
		return [recto]
	if not _libre(bicho, q, desde):
		q = _consulta(bicho, -0.5)   # pegado ya a una pared, la holgura le taparia la salida: justo con su cuerpo
	return _estirar(bicho, q, desde, _a_estrella(bicho, q, desde, meta, alcance, tope))


# (17/12, camino_paseo.gd) ¿Va en linea recta hasta 'p' con su cuerpo entero?
static func recto(bicho: Node2D, p: Vector2) -> bool:
	var q := _consulta_suya(bicho)
	return q == null or (_libre_recto(bicho, q, bicho.global_position, p) and _libre(bicho, q, p))


# Cuanto puede andar hacia 'dir' antes de tocar algo, como mucho 'largo'.
static func hasta_donde(bicho: Node2D, dir: Vector2, largo: float) -> float:
	var q := _consulta_suya(bicho)
	if q == null:
		return largo
	q.transform = Transform2D(0.0, bicho.global_position + (q.get_meta(&"centro") as Vector2))
	q.motion = dir * largo
	var r: PackedFloat32Array = bicho.get_world_2d().direct_space_state.cast_motion(q)
	return largo * (r[0] if r.size() > 0 else 1.0)


static func cabe_aqui(bicho: Node2D) -> bool:
	var q := _consulta(bicho, -3.0)
	return q == null or _libre(bicho, q, bicho.global_position)


# Con holgura; pegado ya a una pared, justo con su cuerpo (la holgura le taparia la salida).
static func _consulta_suya(bicho: Node2D) -> PhysicsShapeQueryParameters2D:
	var q := _consulta(bicho, HOLGURA)
	if q != null and not _libre(bicho, q, bicho.global_position):
		q = _consulta(bicho, -0.5)
	return q


# Su caja de choque de verdad, mas la holgura. La que gira con la mirada avanza siempre de frente: lo que tiene que caber es
# su ancho (x), que en el Rey Slime es lo largo y en una rata lo estrecho (a esta, un poco mas para doblar las esquinas).
static func _consulta(bicho: Node2D, holgura: float) -> PhysicsShapeQueryParameters2D:
	var col: CollisionShape2D = bicho.get_node_or_null("CollisionShape2D")
	if col == null or not (col.shape is RectangleShape2D):
		return null
	var tam: Vector2 = (col.shape as RectangleShape2D).size
	if bool(bicho.get("_colision_gira")):
		tam = Vector2.ONE * tam.x * (1.2 if tam.x < tam.y else 1.0)
	var forma := RectangleShape2D.new()
	forma.size = (tam + Vector2.ONE * holgura * 2.0).max(Vector2.ONE)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = forma
	q.collision_mask = Mod.CAPA_OBSTACULOS
	q.exclude = bicho.deteccion._excluir_del_rayo()
	q.set_meta(&"centro", col.position)
	return q


static func _libre(bicho: Node2D, q: PhysicsShapeQueryParameters2D, p: Vector2) -> bool:
	q.transform = Transform2D(0.0, p + (q.get_meta(&"centro") as Vector2))
	q.motion = Vector2.ZERO
	return bicho.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


static func _libre_recto(bicho: Node2D, q: PhysicsShapeQueryParameters2D, a: Vector2, b: Vector2) -> bool:
	q.transform = Transform2D(0.0, a + (q.get_meta(&"centro") as Vector2))
	q.motion = b - a
	var r: PackedFloat32Array = bicho.get_world_2d().direct_space_state.cast_motion(q)
	return r.size() < 1 or r[0] >= 0.999


static func _a_estrella(bicho: Node2D, q: PhysicsShapeQueryParameters2D, desde: Vector2, meta: Vector2, alcance: float, tope: int) -> Array:
	var cabe: Dictionary = {Vector2i.ZERO: true}
	var coste: Dictionary = {Vector2i.ZERO: 0.0}
	var viene: Dictionary = {}
	var hecho: Dictionary = {}
	var monton: Array = [[desde.distance_to(meta), Vector2i.ZERO]]
	while not monton.is_empty() and cabe.size() < tope:
		var c: Vector2i = _sacar(monton)
		if hecho.has(c):
			continue
		hecho[c] = true
		if (desde + Vector2(c) * PASO).distance_to(meta) <= alcance:
			var out: Array = []
			while viene.has(c):
				out.push_front(desde + Vector2(c) * PASO)
				c = viene[c]
			return out
		for v in VECINOS:
			var n: Vector2i = c + v
			if hecho.has(n) or not _cabe(bicho, q, desde, cabe, n):
				continue
			# En diagonal, que no roce la esquina.
			if v.x != 0 and v.y != 0 and not (_cabe(bicho, q, desde, cabe, c + Vector2i(v.x, 0))
					and _cabe(bicho, q, desde, cabe, c + Vector2i(0, v.y))):
				continue
			var g: float = float(coste[c]) + Vector2(v).length() * PASO
			if g < float(coste.get(n, INF)):
				coste[n] = g
				viene[n] = c
				_meter(monton, [g + (desde + Vector2(n) * PASO).distance_to(meta), n])
	return []


static func _cabe(bicho: Node2D, q: PhysicsShapeQueryParameters2D, desde: Vector2, cabe: Dictionary, n: Vector2i) -> bool:
	if not cabe.has(n):
		cabe[n] = _libre(bicho, q, desde + Vector2(n) * PASO)
	return cabe[n]


# De los puntos, los que hacen falta: se salta todos los que pueda cruzar en linea recta (si no, andaria en escalera).
static func _estirar(bicho: Node2D, q: PhysicsShapeQueryParameters2D, desde: Vector2, camino: Array) -> Array:
	var out: Array = []
	var a: Vector2 = desde
	var i: int = 0
	while i < camino.size():
		var j: int = camino.size() - 1
		while j > i and not _libre_recto(bicho, q, a, camino[j]):
			j -= 1
		a = camino[j]
		out.append(a)
		i = j + 1
	return out


# El monton (el de menor coste, arriba).
static func _meter(m: Array, x: Array) -> void:
	m.append(x)
	var i: int = m.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if float(m[p][0]) <= float(m[i][0]):
			return
		var t: Array = m[p]
		m[p] = m[i]
		m[i] = t
		i = p


static func _sacar(m: Array) -> Vector2i:
	var cima: Vector2i = m[0][1]
	var ult: Array = m.pop_back()
	if m.is_empty():
		return cima
	m[0] = ult
	var i: int = 0
	while true:
		var h: int = i * 2 + 1
		if h >= m.size():
			break
		if h + 1 < m.size() and float(m[h + 1][0]) < float(m[h][0]):
			h += 1
		if float(m[i][0]) <= float(m[h][0]):
			break
		var t: Array = m[h]
		m[h] = m[i]
		m[i] = t
		i = h
	return cima
