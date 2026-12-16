# ============================================================
#  suelo_equipo.gd  (sin class_name: por preload)
#  SOLTAR EQUIPO AL SUELO (armas, escudos, varitas, armaduras, mochilas y herramientas) para darselas a un compañero (16/12, el jefe). Como el cofre del hogar (cofre_equipo.gd):
#  lo hace la SALA, y la pieza pasa de tu ficha al suelo y del suelo a la ficha del que la coge en la misma operacion: no
#  puede quedarse en los dos sitios ni en ninguno. Viaja con su numero, su rareza, sus mejoras, su desgaste y sus runas.
#    soltar: accion de la ficha ("suelo_equipo.soltar")  ·  dar: la sala, al recoger (net_suelo._resolver_recogida)
# ============================================================
extends RefCounted

const _Botin := preload("res://scripts/core/game/cartera_ops_botin.gd")
const TIPO := "eq"
const DISPERSION := 10.0


static func se_suelta(it: Variant) -> bool:
	return it is WeaponData or it is ShieldData or it is WandData or it is ArmorData \
		or it is BackpackData or it is ToolData


# --- COMO VIAJA (net_suelo._item_a_dict / _item_de_dict) ---
static func a_dict(it: Resource) -> Dictionary:
	var e: Dictionary = Game.escaparate.serializar_equipo(it)
	e.erase("desc")
	return {} if e.is_empty() else {"t": TIPO, "e": e}


# La que se VE en el suelo: suelta, sin ser de nadie.
static func de_dict(d: Dictionary) -> Resource:
	return Game.escaparate.deserializar_equipo(d.get("e", {}), false)


# --- EL QUE SUELTA --- (en la sala, con su ficha puesta; sin red, aqui). Lo puesto no se suelta: sacar_de_baul dice que no.
static func soltar(item: Resource, pos: Vector2) -> bool:
	if not se_suelta(item) or not pos.is_finite() or (Net.activo and not Net.es_host):
		return false
	var quien: int = Net.cartera.peticionario if Net.activo else 0
	var lugar: String = Net._mi_lugar
	if quien > 1:
		lugar = _Botin._lugar(quien)
		var cuerpo = Net.pesca.cuerpo_de(quien)
		if cuerpo != null and cuerpo.global_position.distance_to(pos) > _Botin.SOLTAR_LEJOS:
			pos = cuerpo.global_position
	if quien > 1 and lugar == "":
		return false
	var d: Dictionary = a_dict(item)   # antes de sacarla: al salir del baul pierde su meta
	if d.is_empty() or not Game.escaparate.sacar_de_baul(item):
		return false
	Net.suelo._registrar_y_difundir(d, pos + Vector2(randf_range(-DISPERSION, DISPERSION), randf_range(-DISPERSION, DISPERSION)), lugar)
	return true


# --- EL QUE RECOGE --- a su equipo. Devuelve si se le ha dado (si no, se queda en el suelo).
static func dar(peer: int, d: Dictionary) -> bool:
	var vista: Resource = de_dict(d)
	if vista == null:
		return false
	var aviso: String = "Recoges %s" % Game.escaparate.item_display_name(vista)
	if not Net.activo or peer <= 1:
		Game.escaparate.deserializar_equipo(d["e"])
		Net._aviso_esquina(aviso)
		return true
	if Net.cartera._jd_de(peer) == null:
		return false
	var dada: Array = [false]
	Net.ficha.en_la_ficha(String(Net._identidades.get(peer, "")), func() -> void:
		dada[0] = Game.escaparate.deserializar_equipo(d["e"]) != null, aviso)
	print("[suelo] %d recoge %s: %s" % [peer, Game.escaparate.item_display_name(vista), dada[0]])
	return dada[0]
