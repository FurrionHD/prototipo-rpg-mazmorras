# ============================================================
# EN LA PELEA SE CHOCA CON LO MISMO QUE ANDANDO (16/12, playtest 0.16: "en combate no hay colision con los objetos, los
# rios ni el lago"). Los pasos de la pelea no son de fisica (se prueba un punto y se va), y solo miraban si habia baldosa de
# suelo. Aqui se le pregunta al mundo fisico DEL PISO por los cuerpos quietos (StaticBody2D de la capa 1): troncos, menas,
# agua, lago, barrotes, cofres, formaciones y el contorno de la roca. La misma huella que choca por el mapa.
# Pasan por aqui andar, la IA, los empujones, las embestidas y las entradas (combat_tactico._sobre_suelo) y las crias.
# Las flechas y la magia NO: por encima de un rio se tira igual (disparos.gd mira solo la roca).
# Sin class_name: por preload.
# ============================================================
extends RefCounted

const CAPA := 1
const HOLGURA := 1.0   # px que se encoge la huella por lado: estar apoyado en algo no es estar dentro
const MAX := 16


# ¿Cabe esa caja (en px del mapa) sin meterse en nada? 'desde' = donde esta ahora: el que YA estaba dentro de algo (la pelea
# le pillo asi, o le han empujado) puede moverse mientras no se meta en otra cosa mas.
static func libre(nodo: Node2D, caja: Rect2, desde: Rect2 = Rect2()) -> bool:
	var toca: Dictionary = _toca(nodo, caja)
	if toca.is_empty():
		return true
	if not desde.has_area():
		return false
	var antes: Dictionary = _toca(nodo, desde)
	for k in toca:
		if not antes.has(k):
			return false
	return true


# Las formas quietas que pisa la caja: {[cuerpo, forma]: true}.
static func _toca(nodo: Node2D, caja: Rect2) -> Dictionary:
	var out: Dictionary = {}
	if nodo == null or not nodo.is_inside_tree():
		return out
	var forma := RectangleShape2D.new()
	forma.size = (caja.size - Vector2.ONE * HOLGURA * 2.0).max(Vector2.ONE)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = forma
	q.transform = Transform2D(0.0, caja.get_center())
	q.collision_mask = CAPA
	for h in nodo.get_world_2d().direct_space_state.intersect_shape(q, MAX):
		# (el jugador tambien va en la capa 1, y los cuerpos animados no son del mapa: de los que pelean se ocupa _puede_estar)
		if h["collider"] is StaticBody2D and not (h["collider"] is AnimatableBody2D):
			out[[h["collider_id"], h["shape"]]] = true
	return out
