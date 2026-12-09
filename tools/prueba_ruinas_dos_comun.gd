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
