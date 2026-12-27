# ============================================================
#  anclas_muneco.gd -- DONDE ESTA EL CUERPO EN ESTE FOTOGRAMA (13/12, el jefe: "la capa y la corona estan todo tiesas en su sitio, no se
#  mueven con la animacion del personaje"). Lo que se lleva puesto (halo, alas, cuernos, corona, capa) se engancha aqui: la cabeza y
#  los hombros del ESQUELETO con el que se hornea el muñeco (la misma cuenta que la cara y la caña de pescar), sea cual sea el gesto.
#  Todo en pixeles del padre que se pida. Sin class_name: por preload.
# ============================================================
extends RefCounted

const _TM = preload("res://scripts/fx/pose/montaje_esqueleto.gd")
const _TP = preload("res://scripts/fx/pose/proyeccion.gd")


# El muñeco de un cuerpo (el nodo del que cuelga el efecto: en la capa de pixel, el padre DE VERDAD).
static func muneco_de(efecto: Node) -> MunecoJugador:
	var p: Node2D = padre_de(efecto)
	if p == null or p is MunecoJugador:
		return p
	var m = p.get("_muneco")
	if m is MunecoJugador:
		return m
	for h in p.get_children():
		if h is MunecoJugador:
			return h
	return null


# De quien cuelga DE VERDAD un efecto (en la capa de pixel cuelga de un hueco). null si ya lo han borrado.
static func padre_de(efecto: Node) -> Node2D:
	var p = efecto.get_parent()
	if p != null and p.has_meta(&"padre_real"):
		p = p.get_meta(&"padre_real")
	return p as Node2D if is_instance_valid(p) else null


# {cabeza, coronilla, radio, cuello, hombros [izq, der], giro, dir, mira, d_cabeza, d_cuello} o {} si aun no tiene postura.
#   d_cabeza / d_cuello: lo que se han movido respecto a estar de pie y quieto mirando a ese lado
#   giro: lo que se inclina la cabeza en pantalla (radianes)
static func de(m: MunecoJugador, padre: Node2D) -> Dictionary:
	if m == null or not is_instance_valid(m) or m.anim_actual() == "":
		return {}
	var anim: String = m.anim_actual()
	var d: int = m._dir_de(anim)
	var a: Dictionary = _puntos_de(m, anim, m._marco_actual(), d)
	var q: Dictionary = _puntos_de(m, "idle_%d" % d, 0, d)
	var t: Transform2D = m.transform if m.get_parent() == padre else padre.global_transform.affine_inverse() * m.global_transform
	if m == padre:
		t = Transform2D.IDENTITY
	var giro: float = wrapf((a["cabeza"] - a["cuello"]).angle() - (q["cabeza"] - q["cuello"]).angle(), -PI, PI)
	# agachado hacia la camara el cuello se acorta en pantalla y el angulo salta: ahi manda menos
	giro *= clampf((a["cabeza"] - a["cuello"]).length() / maxf((q["cabeza"] - q["cuello"]).length(), 0.01), 0.0, 1.0)
	var arriba: Vector2 = Vector2.UP.rotated(giro)
	return {"cabeza": t * (a["cabeza"] as Vector2), "coronilla": t * ((a["cabeza"] as Vector2) + arriba * float(a["radio"].y)),
		"radio": a["radio"], "cuello": t * (a["cuello"] as Vector2), "hombros": [t * (a["izq"] as Vector2), t * (a["der"] as Vector2)],
		"giro": giro, "dir": d, "mira": (_TM.DIR_VECS[d] as Vector2).normalized(),
		"d_cabeza": t.basis_xform(a["cabeza"] - q["cabeza"]), "d_cuello": t.basis_xform(a["cuello"] - q["cuello"]),
		"caja": _caja(t, q)}


# la caja del cuerpo de pie (sin el arma: si nacia con la espada en alto, el halo salia sobre la espada)
static func _caja(t: Transform2D, q: Dictionary) -> Rect2:
	var arriba: float = q["cabeza"].y - q["radio"].y
	var w: float = float(q["radio"].x) * 2.3
	var r := Rect2(q["cabeza"].x - w * 0.5, arriba, w, PoseJugador.PIES_BAJO_NODO - arriba)
	return Rect2(t * r.position, r.size * t.get_scale().abs())


# (27/12) Con los personajes nuevos, del esqueleto que saca el horno (capas_sdf.gd); si no, del viejo.
static func _puntos_de(m: MunecoJugador, anim: String, marco: int, d: int) -> Dictionary:
	var cfg: String = JugadorSprites.CapasSdf.config_del_muneco(m)
	if cfg != "":
		var e: Dictionary = JugadorSprites.CapasSdf.puntos(cfg, anim, marco)
		if not e.is_empty():
			var v := func(k: String) -> Vector2: return Vector2(e[k].x, e[k].y)
			return {"cabeza": v.call("cabeza"), "radio": e["radio_cabeza"], "cuello": v.call("cuello"),
				"izq": v.call("hombro_izq"), "der": v.call("hombro_der")}
	return _puntos(m, m._esqueleto_de(m._base_de(anim), marco, d))


static func _puntos(m: MunecoJugador, esq: Dictionary) -> Dictionary:
	var esc: float = PoseJugador.escala_sprite()
	var off: Vector2 = PoseJugador.offset_sprite(1.0)
	var r: float = _TM.CABEZA_R
	var pr: Dictionary = _TP.proyectar(esq, esq["puntos"][_TM.P_CABEZA], Vector3(r, r * 0.90, r * 0.96))
	var out := {"cabeza": ((pr["pos"] as Vector2) + off) * esc, "radio": (pr["radio"] as Vector2) * esc}
	for par in [["cuello", _TM.P_CUELLO], ["izq", _TP.P_HOMBRO_IZQ], ["der", _TP.P_HOMBRO_DER]]:
		out[par[0]] = ((_TP.proyectar(esq, esq["puntos"][par[1]], Vector3.ZERO)["pos"] as Vector2) + off) * esc
	return out
