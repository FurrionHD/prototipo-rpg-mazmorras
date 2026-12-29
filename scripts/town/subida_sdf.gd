# ============================================================
#  subida_sdf.gd  --  (29/12) LA SUBIDA DE NIVEL CON LOS PERSONAJES NUEVOS (capas SDF), con sus gestos horneados: el que
#  sube se eleva y el capullo le cierra ('capullo'), sale de golpe, cae y se levanta ('estallido'); sus compañeros
#  levantan el puño ('celebrar'). Mismos tiempos que el visor ver_subida_nuevos. Con los muñecos viejos no hace nada.
# ============================================================
extends RefCounted

const META_CELEBRA := &"subida_celebra"


static func nuevo(mu: Node) -> bool:
	return mu is MunecoJugador and JugadorSprites.CapasSdf.config_del_muneco(mu) != ""


static func _clavar(mu: Node, nombre: String, marco: int) -> void:
	mu.set("mandado", false)
	if marco < 0:
		mu.call("animar", nombre)
	else:
		mu.call("fijar", nombre, marco)
	mu.set("mandado", true)


# La pose del que sube. false = no es suyo (muñeco viejo, o ya ha acabado): sigue la de siempre.
static func pose_que_sube(mu: Node, t: float, sube: float, estalla: float, baja: float) -> bool:
	if not nuevo(mu) or t < sube:
		return false
	var d: float = t - estalla
	var marco: int
	if d < -0.15:
		_clavar(mu, "capullo_0", mini(int((t - sube) / 1.3 * 16.0), 15))
		return true
	if d < 0.0:
		marco = 1
	elif d < baja - estalla:
		marco = mini(3 + int(d / (baja - estalla) * 4.0), 6)
	else:
		marco = 7 + int((d - (baja - estalla)) / 0.11)
		if marco > 11 + 4:      # ya de pie un momento: vuelve a lo suyo
			return false
		marco = mini(marco, 11)
	_clavar(mu, "estallido_0", marco)
	return true


# Sus compañeros: al estallar, el puño arriba un rato.
static func celebran(actor: Node, t: float, estalla: float) -> void:
	var sequito: Node = actor.get("_sequito") as Node if actor != null else null
	if sequito == null:
		return
	var d: float = t - estalla
	for c in sequito.get("_cuerpos"):
		if not is_instance_valid(c):
			continue
		var mu = c.get("_muneco")
		if not nuevo(mu):
			continue
		if d >= 0.35 and d <= 1.5:
			var mira: Vector2 = c.get("_facing") if c.get("_facing") is Vector2 else Vector2.DOWN
			_clavar(mu, "celebrar_%d" % SpriteLienzo.dir8(mira), -1)
			mu.set_meta(META_CELEBRA, true)
		elif mu.has_meta(META_CELEBRA):
			mu.remove_meta(META_CELEBRA)
			mu.set("mandado", false)
