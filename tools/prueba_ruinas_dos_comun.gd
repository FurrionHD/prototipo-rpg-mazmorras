# LO QUE MIRAN LOS DOS JUGADORES en tools/prueba_ruinas_dos (A) y prueba_ruinas_dos_b (B): el tapon de las ruinas de su
# piso. (sin class_name, por preload)
extends RefCounted

const CERRADA := 0
const ABIERTA := 3


static func tapon(arbol: SceneTree) -> Node:
	var suelo = arbol.get_first_node_in_group("dungeon_floor")
	if suelo == null or suelo.get("_geo") == null:
		return null
	return (suelo._geo as Node).get_node_or_null("RuinasTapon")


# La primera ruina que no esta cerrada (o -1).
static func abierta(arbol: SceneTree) -> int:
	var t := tapon(arbol)
	if t == null:
		return -1
	for i in (t.gen.ruinas as Array).size():
		if t.estado(i) != CERRADA:
			return i
	return -1


static func barrotes(arbol: SceneTree) -> Node:
	var suelo = arbol.get_first_node_in_group("dungeon_floor")
	if suelo == null or suelo.get("_geo") == null:
		return null
	return (suelo._geo as Node).get_node_or_null("RuinasBarrotes")


static func abiertos(arbol: SceneTree, i: int) -> bool:
	var b := barrotes(arbol)
	return b != null and b.abiertos(i)


# [bichos vivos en la ruina i, mutantes en la sala del cofre, bichos en la sala del cofre] (lo que ve este jugador: los espejos de la sala).
static func bichos(arbol: SceneTree, i: int) -> Array:
	var t := tapon(arbol)
	if t == null:
		return [0, 0, 0]
	var r: Dictionary = t.gen.ruinas[i]
	var cofre: Rect2i = r["salas"][int(r["cofre"])] if int(r.get("cofre", -1)) >= 0 else Rect2i()
	var cel: float = float(DungeonGenerator.CELDA)
	var n: int = 0
	var mut: int = 0
	var en_cofre: int = 0
	for e in arbol.get_nodes_in_group("enemy"):
		var c := Vector2i(((e as Node2D).global_position / cel).floor())
		if int(t.gen.ruina_de.get(c, -1)) == i:
			n += 1
			if cofre.has_point(c):
				en_cofre += 1
				if bool(e.get("mutante")):
					mut += 1
	return [n, mut, en_cofre]


static func avisando(arbol: SceneTree, i: int) -> bool:
	var t := tapon(arbol)
	return t != null and i >= 0 and float(t._r[i].get("aviso", 0.0)) > 0.0


# Una celda de suelo del fondo de la ruina i (la ultima sala; no la de una columna).
static func dentro(arbol: SceneTree, i: int) -> Vector2:
	var t := tapon(arbol)
	var r: Dictionary = t.gen.ruinas[i]
	var s: Rect2i = (r["salas"] as Array).back()
	var cel: float = float(DungeonGenerator.CELDA)
	for y in range(s.position.y + 1, s.end.y - 1):
		for x in range(s.position.x + 1, s.end.x - 1):
			if t.gen.solido[y * t.gen.ancho + x] == 0:
				return (Vector2(x, y) + Vector2(0.5, 0.5)) * cel
	return Vector2.INF


# (6d) Los cofres de las ruinas en este juego.
static func cofres(arbol: SceneTree) -> Node:
	var suelo = arbol.get_first_node_in_group("dungeon_floor")
	if suelo == null or suelo.get("_geo") == null:
		return null
	return (suelo._geo as Node).get_node_or_null("RuinasCofres")


# [cuantos se ven, cuantos abiertos] en la ruina i.
static func cofres_vistos(arbol: SceneTree, i: int) -> Array:
	var c := cofres(arbol)
	var out: Array = [0, 0]
	if c == null:
		return out
	for k in c.caben(i):
		var co: Node2D = c.cofre_de(i, k)
		if co.visible:
			out[0] += 1
			if co.abierto:
				out[1] += 1
	return out


# (6b) Una puerta de la sala del cofre de la ruina r: [el centro de la celda de FUERA de los barrotes (px), hacia la sala].
static func puerta(gen, r: Dictionary) -> Array:
	var sala: Rect2i = r["salas"][int(r["cofre"])]
	for e in r["entradas"]:
		for c in e["celdas"]:
			for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var fuera: Vector2i = c - d
				if sala.has_point(c + d) and not sala.has_point(fuera) and gen.solido[fuera.y * gen.ancho + fuera.x] == 0:
					return [gen.centro_px(fuera), d]
	return []


# Anda hacia 'd' durante 'seg' (como con las teclas). Devuelve si ha pisado la sala.
static func andar_hacia(nodo: Node, jug: Node2D, d: Vector2i, sala: Rect2i, seg: float) -> bool:
	var accion: String = {Vector2i.RIGHT: "move_right", Vector2i.LEFT: "move_left", Vector2i.DOWN: "move_down", Vector2i.UP: "move_up"}[d]
	var cel: float = float(DungeonGenerator.CELDA)
	var piso := false
	Input.action_press(accion)
	var t := 0.0
	while t < seg:
		await nodo.get_tree().process_frame
		t += nodo.get_process_delta_time()
		piso = piso or sala.has_point(Vector2i((jug.global_position / cel).floor()))
	Input.action_release(accion)
	return piso
