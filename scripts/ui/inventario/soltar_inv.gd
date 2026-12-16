# ============================================================
#  soltar_inv.gd  (por preload) -- el boton «Soltar al suelo» de la ficha de una pieza de EQUIPO: arma, armadura, mochila, herramienta (16/12, el jefe: para
#  darselas a los compañeros). Lo hace la sala (core/game/suelo_equipo.gd).
# ============================================================
extends RefCounted


static func pie(menu, vb: VBoxContainer, item: Resource) -> void:
	var p: VBoxContainer = MenuScaffold.pie(vb)
	var dueno: PersonajeData = Game.mejora.quien_lleva(item)
	var puesta: bool = Game.mejora.item_equipado(item)   # (la mochila y las herramientas son del grupo: sin dueño)
	MenuScaffold._TPastillasModal.pastilla(p, "Soltar al suelo", _soltar.bind(menu, item), false, not puesta)
	if dueno != null:
		menu._note(p, "Equipo puesto: quítaselo antes a %s para poder soltarlo." % dueno.nombre)
	elif puesta:
		menu._note(p, "Equipo puesto: hay que quitarlo antes para poder soltarlo.")
	else:
		menu._note(p, "Se queda en el suelo a tus pies: cualquiera puede recogerlo con [F] y pasa a ser suyo.")


static func _soltar(menu, item: Resource) -> void:
	var yo := menu.get_tree().get_first_node_in_group("player") as Node2D
	if yo == null:
		return
	if not bool(await Net.ficha.hacer("suelo_equipo.soltar", [item, yo.global_position])):
		Sonido.menus.pedir("no")
		if Net.ficha.motivo() != "":
			Net._aviso_esquina(Net.ficha.motivo())
	if is_instance_valid(menu) and menu.is_inside_tree():
		menu._rebuild()
