# ============================================================
# A LA ESPALDA, PERO FUERA DE EL (17/12, el jefe: "al golpear por detras con Oportunista a veces te quedas medio metido dentro
# de los enemigos"). La distancia salia del ancho del DIBUJO, igual en todas las direcciones; su cuerpo es un rectangulo que no
# mide lo mismo de lado que de frente, y en los alargados caias dentro. Aqui: cuanto hay que alejarse para que las cajas no
# se pisen, en esa direccion.
# (tema de tactico/deslices.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const HUECO := 2.0    # lo que queda entre las dos cajas
const PASO := 2.0
const TOPE := 220.0   # mas no hace falta ni con el Rey


# Las cajas que 'v' ocupa ahora y al girarse hacia quien le salta (los alargados giran la suya): si no, se volvia y te pillaba.
static func cajas_de(tm, v: Combatant, dir: Vector2) -> Array:
	var cu: Node2D = tm.cuerpo_de(v)
	if cu == null:
		return []
	var base: Vector2 = tm.pos_de(v)
	var out: Array = [tm._caja_en(cu, base)]
	var d = cu.get("data")
	if d is EnemyData and (d as EnemyData).tiene_cuerpo():
		var mult: float = 1.0
		if cu.has_method("_mult_cuerpo"):
			mult = cu._mult_cuerpo()
		elif cu.get("mutacion_bicho") != null:
			mult = cu.mutacion_bicho._mut_escala()
		var g: Rect2 = (d as EnemyData).cuerpo_en(mult, dir)
		g.position += base
		out.append(g)
	return out


# Cuanto hay que alejarse de 'pv' (pies) hacia 'dir'. 'bajo' = del nodo a los pies del que salta; 'mia' = su caja con el nodo en 0,0.
static func distancia(pv: Vector2, dir: Vector2, bajo: Vector2, mia: Rect2, cajas: Array) -> float:
	var r: float = 0.0
	while r < TOPE:
		var yo := Rect2(mia.position + pv + dir * r - bajo, mia.size).grow(HUECO)
		var pisa: bool = false
		for c in cajas:
			if yo.intersects(c):
				pisa = true
				break
		if not pisa:
			return r
		r += PASO
	return 0.0


# ¿Con el nodo en 'nodo', el cuerpo 'cu' se mete en el de algun enemigo vivo?
static func dentro_de_otro(tm, enemigos: Array, cu: Node2D, nodo: Vector2) -> bool:
	var yo: Rect2 = tm._caja_en(cu, nodo)
	for e in enemigos:
		if e.is_alive() and not e.es_muro and tm.cuerpo_de(e) != null and Cuerpos.hueco_entre(yo, Cuerpos.caja_de(tm.cuerpo_de(e))) < 0.0:
			return true
	return false
