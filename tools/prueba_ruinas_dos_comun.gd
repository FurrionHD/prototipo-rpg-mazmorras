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
