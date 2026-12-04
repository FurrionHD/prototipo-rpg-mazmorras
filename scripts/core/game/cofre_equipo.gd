# ============================================================
#  cofre_equipo.gd  (sin class_name: lo usa acciones_ficha.gd por preload)
#  EL COFRE DE EQUIPO DEL HOGAR, como acciones de la ficha (SALA DUENA, 04/12): meter una pieza tuya y sacar una de todos. El
#  cofre es del MUNDO (Game.cofre_equipo); la pieza pasa de tu ficha a el y al reves en la misma operacion: no puede quedarse
#  en los dos sitios ni en ninguno.
# ============================================================
extends RefCounted


static func meter(item: Resource) -> bool:
	var d: Dictionary = Game.escaparate.serializar_equipo(item)
	if d.is_empty() or not Game.escaparate.sacar_de_baul(item):
		return false
	Net.hogar._apuntar_en_cofre(d)
	return true


# Devuelve "" si sale bien, o por que no. vender = se cobra al momento (y queda en Recomprar) en vez de guardarla.
static func sacar(id: int, vender: bool = false) -> String:
	for i in Game.cofre_equipo.size():
		if int(Game.cofre_equipo[i]["id"]) != id:
			continue
		# EN USO en un encargo: no se la lleva nadie, ni el que la metio.
		if int(Game.cofre_equipo[i].get("encargo", 0)) != 0:
			return "Esa pieza está en un encargo."
		var item: Resource = Game.escaparate.deserializar_equipo(Game.cofre_equipo[i]["dict"])
		if item == null:
			return "Esa pieza no se puede sacar."
		Game.cofre_equipo.remove_at(i)
		Net.hogar._difundir_cofre()
		if vender:
			Game.tienda.vender_equipo(item)
		return ""
	return "Ya no está en el cofre."
