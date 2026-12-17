# ============================================================
# CAER ENCIMA (17/12, playtest: "el Rey Slime no se desplaza con el aplastamiento"). El que salta no acaba encima de nadie:
# se quedaba en el hueco libre mas cercano, y el Rey, pegado a su presa y tan grande, no tenia otro que el suyo. Con
# AbilityData.cae_encima cae donde apunta y a los que pilla debajo los echa a un lado, lo justo para que no queden dentro.
# Si a alguno no se le puede mover (enraizado, la pared detras), cae un poco antes; y si no hay manera, como siempre.
# (lo usa ataque_enemigo.mover_enemigo; sin class_name, por preload)
# ============================================================
extends RefCounted

const ANGULOS := [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 130.0, -130.0, 180.0]
const LARGO_MAX := 200.0
const PASO := 4.0
const HUECO := 2.0


# {"hasta": el sitio de su nodo, "apartar": {quien -> cuanto}}, o {} si no hay manera.
static func plan(tm, e: Combatant, pies_fin: Vector2) -> Dictionary:
	var cuerpo: Node2D = tm.cuerpo_de(e)
	if cuerpo == null:
		return {}
	var ini: Vector2 = tm.pos_de(e)
	var fin: Vector2 = pies_fin - (tm.pies_de(e) - ini)
	var pasos: int = maxi(1, ceili(ini.distance_to(fin) / PASO))
	var tope: int = 0
	for k in range(1, pasos + 1):
		if not tm._sobre_suelo(ini.lerp(fin, float(k) / float(pasos)), cuerpo) \
				or not tm.cabe_en_arena(e, cuerpo, ini.lerp(fin, float(k) / float(pasos))):
			break
		tope = k
	for k in range(tope, 0, -1):
		var p: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		var ap = _apartados(tm, e, p, p - ini)
		if ap != null:
			return {"hasta": p, "apartar": ap}
	return {}


# A quien hay que echar y cuanto si 'e' cae en 'p' ({} = no hay nadie). null = hay alguien a quien no se puede.
static func _apartados(tm, e: Combatant, p: Vector2, viene: Vector2):
	var mia: Rect2 = tm.bulto_de(e)
	mia.position += p - tm.pos_de(e)
	var out: Dictionary = {}
	var puestas: Array = []   # donde van quedando, para no apilarlos
	for o in tm._pantalla._enemies:
		if o != e and o.is_alive() and tm.cuerpo_de(o) != null and mia.intersects(tm.bulto_de(o)):
			return null   # encima de los suyos no
	for o in tm._pantalla._aliados:
		if not o.is_alive() or tm.cuerpo_de(o) == null:
			continue
		var caja: Rect2 = tm.bulto_de(o)
		if not mia.intersects(caja.grow(HUECO)):
			continue
		if o.imparable or o.enraizado() or o.enroscado() or o.carne_plantado() or o.plantado_por_muro():
			return null
		var dir: Vector2 = caja.get_center() - mia.get_center()
		if dir.length() < 1.0:
			dir = viene if viene.length() > 1.0 else Vector2.DOWN
		var mueve = _hacia_fuera(tm, o, mia, caja, dir.normalized(), puestas)
		if mueve == null:
			return null
		out[o] = mueve
		puestas.append(Rect2(caja.position + mueve, caja.size))
	return out


static func _hacia_fuera(tm, o: Combatant, mia: Rect2, caja: Rect2, dir: Vector2, puestas: Array):
	for g in ANGULOS:
		var d: Vector2 = dir.rotated(deg_to_rad(g))
		var largo: float = PASO
		while largo <= LARGO_MAX:
			var r := Rect2(caja.position + d * largo, caja.size)
			if not mia.intersects(r.grow(HUECO)) and not puestas.any(func(q): return (q as Rect2).intersects(r)):
				if tm.tirones._cabe_apartado(o, d * largo):
					return d * largo
				break   # por ahi hay pared: otro lado
			largo += PASO
	return null
