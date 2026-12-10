# ============================================================
# DONDE SE PUEDE APARECER AL ENTRAR A UN PISO (posicion como los competitivos, 07/12; memoria posicion-competitiva-plan).
# Su juego le coloca al llegar (piso/actores._colocar_actores): en la BOCA del piso, en el FONDO (si sube o entra por el
# atajo), en el sitio donde guardo (si carga dentro) o, en la arena, delante de su porton. La sala ya no se cree cualquier
# sitio en los primeros segundos: solo cerca de uno de esos; si no, la sombra empieza en la boca y su juego se corrige.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const RADIO := 4.0 * 32.0   # (4 celdas: lo que se anda mientras llega el primer lote, de sobra)


static func puntos(suelo: Node, jd: JugadorData) -> Array:
	var out: Array = []
	if suelo == null or suelo.get("gen") == null or (suelo.gen.salas as Array).is_empty():
		return out
	var gen = suelo.gen
	var entrada: Rect2i = gen.salas[0]
	if suelo.has_method("_es_arena") and suelo._es_arena():
		out.append(gen.centro_px(Vector2i(entrada.get_center().x, entrada.end.y - 4)))   # (dungeon_floor, la arena)
		return out
	# (08/12) las escaleras EN LA PARED: se llega en formacion delante de ellas (piso/actores, llegada_formacion). Van
	# las PRIMERAS: si la sala tiene que corregir a alguien, que sea delante de su escalera y no en mitad de la sala.
	var act = suelo.get("actores")
	if act != null:
		for clave in ["_pared_boca", "_pared_bajada", "_pared_salida"]:
			var info = act.get(clave)
			if info is Dictionary and not (info as Dictionary).is_empty():
				out.append(Vector2(info["pos"]))
	out.append(gen.centro_px(entrada.get_center()))
	var lejana: Rect2i = suelo.zonas_piso._sala_mas_lejana(entrada)
	if lejana.size != Vector2i.ZERO:
		out.append(gen.centro_px(lejana.get_center()))
	if jd != null and jd.en_mazmorra and jd.pos != Vector2.ZERO and guardado_vale(gen, jd.pos):
		out.append(jd.pos)   # (carga dentro de la mazmorra: donde guardo)
	return out


# (10/12, playtest: "la gente que estaba guardada dentro de la mazmorra les aparece dentro de la pared") el sitio donde
# guardo solo vale si HOY es suelo y no es de una ruina (al volver estara cerrada). Si no, a la boca como cualquiera.
static func guardado_vale(gen, pos: Vector2) -> bool:
	var c := Vector2i((pos / float(DungeonGenerator.CELDA)).floor())
	return gen != null and gen.es_suelo(c) and not (gen.ruina_de as Dictionary).has(c)


# ¿Puede aparecer en 'pos'? (sin puntos que mirar, si: no se sabe)
static func vale(pts: Array, pos: Vector2) -> bool:
	if pts.is_empty():
		return true
	for p in pts:
		if pos.distance_to(p) <= RADIO:
			return true
	return false
