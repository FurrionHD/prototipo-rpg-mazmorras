# ============================================================
#  salida_encargo.gd  (sin class_name: por preload)  --  Del boton "Mandarlos" a la animacion (17/12).
#  QUIENES van se apunta ANTES de mandar (al mandar se vacia la seleccion y se repinta el menu), y la animacion sale
#  DESPUES de que la sala lo acepte: el cliente espera a ver a los suyos de encargo, nunca la enseña por adelantado.
# ============================================================
extends RefCounted

const AnimExpedicion = preload("res://scripts/ui/encargos/anim_expedicion.gd")
const ESPERA := 8.0   # si en esto no ha contestado la sala, no hay animacion (y el motivo, si lo hay, ya ha salido)


static func gente(uids: Array, libres: Array) -> Array:
	var out: Array = []
	for uid in uids:
		var pj: PersonajeData = Game.grupo.pj_por_uid(uid)
		if pj == null and not Net._soy_cliente():
			pj = Game.grupo._pj_en_mundo(uid)
		if pj == null:   # el del compañero: el que se monta con lo que trae el roster
			for f in libres:
				if String((f as Dictionary).get("uid", "")) == String(uid):
					pj = Net.hogar.pj_de_fila(f)
		if pj != null:
			out.append(pj)
	return out


static func marcha(dur: int) -> String:
	return "En marcha. Vuelven en %d h." % (dur / 3600)


static func ensenar(hogar, van: Array, uids: Array, piso: int, dur: int) -> void:
	if Net._soy_cliente():
		var hasta: int = Time.get_ticks_msec() + int(ESPERA * 1000.0)
		while not aceptado(uids):
			if Time.get_ticks_msec() > hasta:
				return
			await Engine.get_main_loop().process_frame
			if not is_instance_valid(hogar) or not hogar._root.is_visible_in_tree():
				return   # ha cerrado el hogar: no se le echa encima
		hogar._aviso = marcha(dur)
		hogar._aviso_ok = true
		hogar._rebuild()
	var h: int = dur / 3600
	AnimExpedicion.lanzar(hogar._root, van, "Piso %d" % piso, "%d hora%s" % [h, "" if h == 1 else "s"], marcha(dur))


static func aceptado(uids: Array) -> bool:
	return uids.all(func(u) -> bool: return Game.encargos_grupo.uid_de_encargo(String(u)) != 0)


# RECOGER, de cliente: el saco suena cuando el encargo desaparece de la lista de la sala (lo ha repartido), no al pulsar.
static func al_recoger(hogar, id: int) -> void:
	var hasta: int = Time.get_ticks_msec() + int(ESPERA * 1000.0)
	while esta(id):
		if Time.get_ticks_msec() > hasta:
			return
		await Engine.get_main_loop().process_frame
		if not is_instance_valid(hogar) or not hogar._root.is_visible_in_tree():
			return
	Sonido.menus.pedir("encargo_recoger")


static func esta(id: int) -> bool:
	return Net.hogar.encargos_visibles().any(func(e) -> bool: return int((e as Dictionary).get("id", 0)) == id)
