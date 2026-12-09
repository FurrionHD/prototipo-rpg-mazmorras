# ============================================================
# LOS BICHOS DE LAS RUINAS (fase 6c, 09/12; el jefe aprobo la propuesta "tal cual"):
#   - DOTACION PROPIA: no cuentan para el tope del piso ni se reciclan (poblacion.gd se los salta), y no van en la foto
#     del piso (memoria_piso): al congelarse, las ruinas se cierran.
#   - Los pone LA SALA (net_ruinas) en cuanto el tapon acaba de abrirse (antes su sitio aun choca como roca), una vez por
#     apertura: no reaparecen mientras esta abierta, como el jefe.
#   - Mas fuertes que los de fuera: nacen en lo mas alto de la franja de su piso (T, como el jefe).
#   - POR_SALA en cada sala menos la portal (la entrada, para respirar) y la del cofre, que la guarda una CAMADA de la
#     misma especie (09/12, el jefe: "el mutante no puede estar solo", "siempre la v2 con los de v1"): un mutante v2 con
#     dos v1 de los que sale (si la especie no tiene v2: el v1 con dos de su version base).
#   - MAS MUTANTES QUE FUERA (09/12, el jefe: "asi si que es dificil de verdad"): cada bicho de las demas salas sale
#     normal, v1 o v2 con MUTACION (50/40/10 %; sin v2 en su arbol, ese 10 % es v1).
#   - Al cerrarse la ruina se van todos (vivos y cadaveres): quitar().
# Cada uno lleva la meta META = la ruina. Sin class_name: por preload.
# ============================================================
extends RefCounted

const META := &"ruina"
const POR_SALA := Vector2i(2, 3)   # (a la ficha: balance/constantes.csv)
const T := 1.0
const RADIO := 90.0                # lo que merodean (como una zona: SpawnZone.wander_radius)
const MUTACION := [0.5, 0.4, 0.1]   # normal, v1, v2 (a la ficha: balance/constantes.csv)


# (dueño del piso) Puebla la ruina i. Devuelve cuantos ha puesto. En 'guardian' deja [data, mutacion] del que manda la
# camada del cofre (6d: de su categoria son los cristales del cofre).
static func poblar(suelo, i: int, guardian: Array = []) -> int:
	var gen = suelo.gen
	var r: Dictionary = gen.ruinas[i]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var n: int = 0
	for k in range(1, (r["salas"] as Array).size()):
		var s: Rect2i = r["salas"][k]
		var pts: Array = _puntos(gen, s)
		if pts.is_empty():
			continue
		var hogar: Vector2 = gen.centro_px(s.get_center())
		var cuantos: Array = []   # [data, mutacion] de cada uno: null = base
		if k == int(r.get("cofre", -1)):
			cuantos = _camada(suelo.poblacion.elegir_enemigo(), rng)
			if not cuantos.is_empty():
				guardian.append_array(cuantos[0])
		else:
			for _j in rng.randi_range(POR_SALA.x, POR_SALA.y):
				var d: EnemyData = suelo.poblacion.elegir_enemigo()
				cuantos.append([d, _tirar(d, rng)])
		for j in cuantos.size():
			var data: EnemyData = cuantos[j][0]
			if data == null:
				return n
			# el de delante de la camada, en el medio de la sala; los demas, alrededor
			var pos: Vector2 = hogar if (j == 0 and cuantos[j][1] != null) else pts[rng.randi_range(0, pts.size() - 1)]
			var e
			if cuantos[j][1] == null:
				e = suelo.crear_enemigo(data, pos, RADIO, T, 0)   # base (sin dados: la mutacion la pone esto)
			else:
				e = suelo.crear_enemigo(data, pos, RADIO, T, 1, false, {}, cuantos[j][1])
			if e == null:
				continue
			e.set_meta(META, i)
			e.zona_idx = gen.zona_en(s.get_center())
			e.asignar_zona(pts, hogar)
			n += 1
	print("[ruinas] la ruina %d se puebla: %d bichos" % [i, n])
	return n


# La camada de la sala del cofre, todos de la misma especie: [[data, mutacion o null (base)], ...], el de delante primero.
static func _camada(data: EnemyData, rng: RandomNumberGenerator) -> Array:
	if data == null:
		return []
	var de1: Array = data._de_grado(1)
	var con_v2: Array = de1.filter(func(m): return not data._de_grado(2, m).is_empty())   # las ramas que llegan a v2
	if not con_v2.is_empty():
		var v1: StringName = con_v2[rng.randi_range(0, con_v2.size() - 1)]
		var de2: Array = data._de_grado(2, v1)
		return [[data, de2[rng.randi_range(0, de2.size() - 1)]], [data, v1], [data, v1]]
	var g: StringName = de1[rng.randi_range(0, de1.size() - 1)] if not de1.is_empty() else &""
	return [[data, g], [data, null], [data, null]]


# Un bicho de las demas salas: null (normal), una de grado 1 o una de grado 2 (MUTACION).
static func _tirar(data: EnemyData, rng: RandomNumberGenerator):
	if data == null:
		return null
	var x: float = rng.randf()
	if x < MUTACION[0]:
		return null
	var de1: Array = data._de_grado(1)
	var de2: Array = data._de_grado(2)
	if x >= MUTACION[0] + MUTACION[1] and not de2.is_empty():
		return de2[rng.randi_range(0, de2.size() - 1)]
	return de1[rng.randi_range(0, de1.size() - 1)] if not de1.is_empty() else &""


# Las celdas de suelo de dentro de la sala (sin la fila de la pared), en px.
static func _puntos(gen, s: Rect2i) -> Array:
	var out: Array = []
	var dentro: Rect2i = s.grow(-1)
	for y in range(dentro.position.y, dentro.end.y):
		for x in range(dentro.position.x, dentro.end.x):
			if gen.solido[y * gen.ancho + x] == 0:
				out.append(gen.centro_px(Vector2i(x, y)))
	return out


# (dueño del piso) Al cerrarse: fuera todos los de la ruina i, vivos y cadaveres. MENOS LOS QUE ESTAN EN UNA PELEA (09/12):
# la pelea guarda sus nodos (PeleaViva.enemigos) y borrarlos a media pelea la dejaria con nodos liberados; esos los quita
# barrer() en cuanto la pelea los suelta. 'en_pelea' (nodo -> bool) es para las pruebas.
static func quitar(suelo, i: int, en_pelea: Callable = _en_pelea) -> int:
	var n: int = 0
	for grupo in ["enemy", "corpse"]:
		for e in PisoVivo.nodos_de(suelo, grupo):
			if is_instance_valid(e) and e.has_meta(META) and int(e.get_meta(META)) == i and not en_pelea.call(e):
				e.remove_from_group(grupo)
				e.queue_free()
				n += 1
	return n


# (dueño del piso, cada latido) Los que se quedaron por estar en pelea cuando su ruina se cerro: en cuanto salen de ella
# (vivos o cadaver), fuera. 'abierta' = la ruina abierta del piso (-1: ninguna): los suyos se quedan.
static func barrer(suelo, abierta: int, en_pelea: Callable = _en_pelea) -> int:
	var n: int = 0
	for grupo in ["enemy", "corpse"]:
		for e in PisoVivo.nodos_de(suelo, grupo):
			if is_instance_valid(e) and e.has_meta(META) and int(e.get_meta(META)) != abierta and not en_pelea.call(e):
				e.remove_from_group(grupo)
				e.queue_free()
				n += 1
	if n > 0:
		print("[ruinas] fuera %d bichos de una ruina ya cerrada (estaban en pelea)" % n)
	return n


static func _en_pelea(e: Node) -> bool:
	return Net.activo and Net.peleas.pelea_de_enemigo(e) != 0


# ¿Es de una ruina? (poblacion y memoria_piso se los saltan)
static func es_de_ruina(e: Node) -> bool:
	return e.has_meta(META)
