# ============================================================
#  sonidos_inv.gd -- QUE SUENA al usar, equipar o quitar cada cosa (15/12). Por preload, sin estado.
#  Suena cuando la accion YA SE HA HECHO (en la sala manda ella). Por eso los botones que acaban en uno de estos
#  se callan con callar(): si no, se oiria el toc al pulsar y el trago al llegar la respuesta.
# ============================================================
extends RefCounted


static func callar(b: Button) -> Button:
	b.set_meta(&"sonido_menu", "")
	return b


# "" = no tiene uno suyo (la piedra de vuelta al pueblo): se queda con el del boton.
static func de_consumible(c: ConsumableData) -> String:
	if c.es_vuelta_pueblo() or c.es_cebo():
		return ""
	if c.es_grimorio() or c.es_tocho():
		return "inv_leer"
	return "inv_comer" if c.es_plato() and not c.es_brebaje_de_estado() else "inv_beber"


static func callar_si_usa(b: Button, c: ConsumableData) -> Button:
	return callar(b) if de_consumible(c) != "" else b


static func usar(c: ConsumableData, ok: bool) -> void:
	var clave: String = de_consumible(c)
	if clave != "":
		Sonido.menus.pedir(clave if ok else "no")


# 'nuevo' null = se quita 'viejo'. Vale para armas, escudos, armadura, mochila y herramientas.
static func equipo(nuevo: Resource, viejo: Resource) -> void:
	if not bool(Net.ficha.ultimo.get("ok", true)):
		Sonido.menus.pedir("no")
	elif nuevo == null:
		Sonido.menus.pedir("inv_quitar_pesada" if _pesada(viejo) else "inv_quitar")
	elif nuevo is ArmorData or nuevo is BackpackData:
		Sonido.menus.pedir("inv_pesada" if _pesada(nuevo) else "inv_ligera")
	else:
		Sonido.menus.pedir("inv_arma")


static func _pesada(r: Resource) -> bool:
	return r is ArmorData and not ArmorData.es_ligera(int((r as ArmorData).tipo))
