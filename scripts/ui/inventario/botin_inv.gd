# ============================================================
# "ABRIR EL BOTIN" en la ficha de la bolsa (fase 6d, 09/12; el jefe: "lo abres tu desde el inventario de la bolsa y pum,
# animacion"). Solo con el saco de las ruinas seleccionado; en la mazmorra no se abre (se dice por que). Lo pide
# net_ruinas_botin; la animacion la pone ui/ruinas_gacha.gd cuando contesta la sala. Lo llama bolsa_equipo._preview_bolsa.
# Sin class_name: por preload.
# ============================================================
extends RefCounted


static func poner(vb: VBoxContainer, m: MaterialItem, menu) -> void:
	if m == null or m.data == null or m.data.tipo != MaterialData.Tipo.BOTIN:
		return
	var pie: VBoxContainer = MenuScaffold.pie(vb)
	if not Net.ruinas.botin.se_puede():
		menu._note(pie, "Aquí abajo no se abre: llévalo al pueblo. Si caes antes, se pierde.")
		return
	MenuScaffold._TPastillasModal.pastilla(pie, "Abrir el botín", _abrir.bind(preload("res://scripts/net/red/ruinas_cofres_sala.gd").piso_de(m.data), menu))


static func _abrir(piso: int, menu) -> void:
	if is_instance_valid(menu) and menu.has_method("_cerrar"):
		menu._cerrar()   # la animacion va a pantalla entera
	Net.ruinas.botin.abrir(piso)
