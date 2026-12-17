# ============================================================
# EL REGISTRO DE DESDE DONDE SALE UN GOLPE (17/12, playtest 16/12: la marca cae donde apunto, pero sale de un sitio donde no
# estoy). Una linea "[golpe-pos]" por paso, en la maquina del jugador y en la sala, para comparar las dos:
#   ELIJO   (jugador) donde estoy yo, mi circulo y a donde apunto
#   LLEGA   (sala)    donde dice el jugador que esta, donde lo deja la sala y por que
#   MARCA   (sala)    la huella que se guarda: pies, forma, de donde sale y donde acaba
#   VEO     (jugador) la marca que me llega, contra donde veo yo a ese personaje
#   SUELTO  (sala)    lo mismo al salir el golpe, y cuanto se han movido sus pies desde la MARCA
# Con "<< DESCUADRE" al final si algo no encaja: es lo que hay que buscar en el log.
# (tema de combat_tactico.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const AVISA := 12.0   # px de mas para decir DESCUADRE

static var _marcas: Dictionary = {}   # id del combatiente -> pies al marcar
static var _vistas: Dictionary = {}   # id del combatiente -> ultima marca vista (texto), para no repetirla


static func _p(v: Vector2) -> String:
	return "(%d, %d)" % [roundi(v.x), roundi(v.y)]


static func forma_txt(f) -> String:
	if f == null:
		return "sin forma"
	var t: int = int(f.tipo)
	var txt: String = String(CombatFormas.Tipo.keys()[t]) if t >= 0 and t < CombatFormas.Tipo.size() else str(t)
	if t == CombatFormas.Tipo.CONO or t == CombatFormas.Tipo.LINEA:
		return "%s sale de %s y acaba en %s" % [txt, _p(f.origen), _p(f.origen + f.dir * f.radio)]
	return "%s en %s, radio %d" % [txt, _p(f.centro), roundi(f.radio)]


# Lo que se separa el arranque de la forma de los pies. Solo lo que SALE de el (cono y linea); un circulo puede caer lejos.
static func separado(f, pies: Vector2) -> float:
	if f == null or not int(f.tipo) in [CombatFormas.Tipo.CONO, CombatFormas.Tipo.LINEA]:
		return 0.0
	return f.origen.distance_to(pies)


static func _aviso(mal: bool) -> String:
	return "  << DESCUADRE" if mal else ""


static func elijo(tm, accion: Dictionary) -> void:
	var c: Combatant = tm._quien
	var ap: Array = accion.get("apunte", [])
	if c == null or ap.size() < 2:
		return
	print("[golpe-pos] ELIJO #%s %s con %s: nodo %s, pies %s, circulo de %s radio %d, apunto a %s" % [
		str(accion.get("seq", 0)), String(accion.get("ruta", accion.get("tipo", "?"))).get_file().get_basename(), c.nombre,
		_p(tm.pos_de(c)), _p(tm.pies_de(c)), _p(tm._inicio), roundi(tm._radio), _p(Vector2(float(ap[0]), float(ap[1])))])


static func llega(tm, c: Combatant, dice: Vector2, queda: Vector2) -> void:
	var cu: Node2D = tm.cuerpo_de(c)
	var mal: bool = dice.distance_to(queda) > 1.0
	print("[golpe-pos] LLEGA %s: dice %s, queda %s, su copia en la sala %s, circulo de %s radio %d (a %d)%s" % [c.nombre, _p(dice),
		_p(queda), _p(cu.global_position) if cu != null else "-", _p(tm._inicio), roundi(tm._radio),
		roundi(dice.distance_to(tm._inicio)), _aviso(mal)])


static func marca(tm, c: Combatant, ab: AbilityData, f) -> void:
	_marcas[c.get_instance_id()] = tm.pies_de(c)
	_linea("MARCA", tm, c, ab, f, tm.apunte, "")


static func suelto(tm, c: Combatant, d: Array) -> void:
	if d.size() < 2 or not d[0] is AbilityData or not d[1] is Vector2:
		return
	var movido: String = ""
	var id: int = c.get_instance_id()
	if _marcas.has(id):
		movido = ", movido %d desde la marca" % roundi((_marcas[id] as Vector2).distance_to(tm.pies_de(c)))
		_marcas.erase(id)
	_linea("SUELTO", tm, c, d[0], tm.formas_golpe.forma_de(d[0], c, d[1]), d[1], movido)


static func _linea(que: String, tm, c: Combatant, ab: AbilityData, f, apunte: Vector2, resto: String) -> void:
	var cu: Node2D = tm.cuerpo_de(c)
	var lejos: float = tm.pos_de(c).distance_to(cu.global_position) if cu != null else 0.0
	var sep: float = separado(f, tm.pies_de(c)) if ab.acercarse <= 0.0 else 0.0   # (la que se acerca sale de donde acaba)
	print("[golpe-pos] %s %s de %s: pies %s, apunta a %s, %s; su copia va a %d px%s%s" % [que, ab.nombre, c.nombre,
		_p(tm.pies_de(c)), _p(apunte), forma_txt(f), roundi(lejos), resto, _aviso(sep > tm.radio_pisa(c) + AVISA or lejos > AVISA)])


# En la pantalla del jugador: la marca de uno de los NUESTROS que llega de la sala. Una linea por marca, no por paquete.
static func veo(tm, c: Combatant, f) -> void:
	if c == null or f == null or tm.cuerpo_de(c) == null:
		return
	var txt: String = forma_txt(f)
	var id: int = c.get_instance_id()
	if String(_vistas.get(id, "")) == txt:
		return
	_vistas[id] = txt
	var pies: Vector2 = tm.pies_de(c)
	var sep: float = separado(f, pies)
	print("[golpe-pos] VEO la marca de %s: yo le veo los pies en %s, %s (sale a %d px de ellos)%s" % [c.nombre, _p(pies), txt,
		roundi(sep), _aviso(sep > tm.radio_pisa(c) + AVISA)])
