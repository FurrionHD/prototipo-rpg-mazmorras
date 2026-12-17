# ============================================================
# EL LIMITE DE LA ZONA PARA LOS ENEMIGOS (17/12, playtest: "los enemigos si pueden salirse del area de combate para
# reposicionarse, eso es injusto"). Dos agujeros: el que empezaba la pelea fuera se quedaba fuera y andaba por donde
# queria (a los tuyos si se les metia andando), y solo se miraba su centro: al Rey Slime le colgaba medio cuerpo.
# Ahora cuenta su CUERPO entero, y el que este fuera solo puede moverse hacia dentro.
# (lo usan combat_tactico._puede_estar, deslices y entradas; sin class_name, por preload)
# ============================================================
extends RefCounted


# Cuanto se sale 'caja' por el borde mas rebasado, en px (0 = entera dentro). Contra la roca no hay borde: alli no cuenta.
static func sale(arena: ArenaCombate, caja: Rect2, nodo: Vector2, margen: float) -> float:
	if arena == null or arena.tramos.is_empty():
		return 0.0
	var peor: float = 0.0
	for tr in arena.tramos:
		peor = maxf(peor, _rebasa(tr, caja, margen))
	if not arena.contiene(nodo):
		peor = maxf(peor, -arena.distancia_al_borde(nodo))
	return peor


static func _rebasa(tr: Dictionary, caja: Rect2, margen: float) -> float:
	var a: Vector2 = tr["a"]
	var b: Vector2 = tr["b"]
	var n: Vector2 = tr["n"]
	if absf(n.x) > 0.5:
		if caja.end.y <= minf(a.y, b.y) or caja.position.y >= maxf(a.y, b.y):
			return 0.0
		return (a.x - caja.position.x if n.x > 0.0 else caja.end.x - a.x) + margen
	if caja.end.x <= minf(a.x, b.x) or caja.position.x >= maxf(a.x, b.x):
		return 0.0
	return (a.y - caja.position.y if n.y > 0.0 else caja.end.y - a.y) + margen


# ¿Puede 'cuerpo' ponerse en 'p'? Entero dentro, o por lo menos no mas fuera de lo que ya esta.
static func deja(arena: ArenaCombate, cuerpo: Node2D, p: Vector2, margen: float) -> bool:
	var caja: Rect2 = Cuerpos.caja_de(cuerpo)
	var ya: Vector2 = cuerpo.global_position
	var nuevo: float = sale(arena, Rect2(caja.position + p - ya, caja.size), p, margen)
	return nuevo <= 0.0 or nuevo <= sale(arena, caja, ya, margen) + 0.01


# EL ENEMIGO QUE EMPIEZA FUERA: donde queda su cuerpo entero dentro (Vector2.INF si ya lo esta).
static func sitio_dentro(arena: ArenaCombate, cuerpo: Node2D, margen: float) -> Vector2:
	var ya: Vector2 = cuerpo.global_position
	var caja: Rect2 = Cuerpos.caja_de(cuerpo)
	if arena == null or sale(arena, caja, ya, margen) <= 0.0:
		return Vector2.INF
	var p: Vector2 = ya if arena.contiene(ya) else arena.punto_de_entrada(ya)
	for _vuelta in 2:
		for tr in arena.tramos:
			var d: float = _rebasa(tr, Rect2(caja.position + p - ya, caja.size), margen)
			if d > 0.0:
				p += (tr["n"] as Vector2) * d
	return p
