# LO QUE MIRAN LOS DOS JUGADORES en tools/prueba_llegada_dos (A) y prueba_llegada_dos_b (B): donde llega cada uno al piso
# y la FIRMA de los recolectables (celda, material y los dibujos que lleva cada uno), que tiene que ser la misma en las
# dos maquinas. (sin class_name, por preload)
extends RefCounted

const DELANTE := 90.0   # px: "delante de la escalera" (la formacion de 4 cabe de sobra)


static func jugador(arbol: SceneTree) -> Node2D:
	return arbol.get_first_node_in_group("player") as Node2D


# La escalera por la que se entra al piso: la subida de la pared (actores._pared_boca); {} si el piso no la tiene.
static func boca(arbol: SceneTree) -> Dictionary:
	var suelo = arbol.get_first_node_in_group("dungeon_floor")
	if suelo == null or suelo.get("actores") == null:
		return {}
	var b = suelo.actores.get("_pared_boca")
	return b if b is Dictionary else {}


static func distancia_a_boca(arbol: SceneTree) -> float:
	var j := jugador(arbol)
	var b := boca(arbol)
	if j == null or b.is_empty():
		return INF
	return j.global_position.distance_to(Vector2(b["pos"]))


# Todos los recolectables del piso: "tipo@celda:material:dibujos(:sitio)" ordenados, y su hash.
static func firma(arbol: SceneTree) -> Array:
	var lineas: Array = []
	var despensa := 0
	for n in arbol.root.find_children("*", "Node2D", true, false):
		if n.get_script() == null or not str(n.get_script().resource_path).ends_with("resource_node.gd"):
			continue
		var tipo := int(n.get("tipo"))
		var m = n.get("material_data")
		var dib: Array = []
		for h in n.get_children():
			if h is Sprite2D and (h as Sprite2D).texture != null:
				dib.append((h as Sprite2D).texture.resource_path.get_file())
		dib.sort()
		var mena = n.get("mena")
		var sitio: String = String((mena as Dictionary).get("sitio", "")) if mena is Dictionary else ""
		lineas.append("%d@%s:%s:%s:%s" % [tipo, str(n.get("celda")), m.resource_path.get_file() if m != null else "",
			"+".join(dib), sitio])
		if tipo == 3 or tipo == 4:
			despensa += 1
	lineas.sort()
	return [lineas.size(), despensa, hash("\n".join(lineas))]
