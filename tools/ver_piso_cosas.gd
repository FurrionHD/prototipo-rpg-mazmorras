# (08/12) DE CERCA, LAS COSAS DEL PISO (para tools/ver_piso_cueva.gd con VER_COSAS=1): una foto a zoom de juego en cada una
# de las primeras vetas del piso (las que salen de su pared: resource_node.mena), para ver que se pegan bien a la roca.
# Salen en material/mazmorra/pisos/piso_<n>_veta_<k>.png.
extends RefCounted


static func fotos(quien: Node, cam: Camera2D, salida: String, piso: int, cuantas: int = 6) -> void:
	var vetas: Array = []
	for n in quien.get_tree().root.find_children("*", "Node2D", true, false):
		if OS.get_environment("VER_DESPENSA") == "1":   # (VER_DESPENSA=1: la sal y los silvestres, despensa_aspecto.gd)
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("resource_node.gd") and int(n.get("tipo")) in [3, 4]:
				vetas.append(n)
			continue
		if OS.get_environment("VER_PLANTAS") == "1":   # (VER_PLANTAS=1: las plantas en sus grietas)
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("resource_node.gd") and int(n.get("tipo")) == 1:
				vetas.append(n)
			continue
		if OS.get_environment("VER_ESCALERAS") == "1":   # (VER_ESCALERAS=1: las escaleras y la subida al pueblo)
			if (n.is_in_group("escalera") or n.is_in_group("salida_pueblo")) and n.visible and n.global_position.x > -1e5:
				vetas.append(n)
			continue
		if OS.get_environment("VER_PAREDES") == "1":   # (VER_PAREDES=1: los detalles de las paredes, piso/paredes_detalle.gd)
			if (OS.get_environment("VER_RAICES") != "1" and n.has_meta("pared_detalle")) or (OS.get_environment("VER_RAICES") == "1" and n.has_meta("raices")):
				vetas.append(n)
			continue
		if OS.get_environment("VER_AMBIENTE") == "1":   # (VER_AMBIENTE=1: los objetos grandes de ambientacion)
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("ambiente_bulto.gd"):
				vetas.append(n)
			continue
		if OS.get_environment("VER_ARBOLES") == "1":   # (VER_ARBOLES=1: los arboles, uno por bosquecillo mas o menos)
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("resource_node.gd") and int(n.get("tipo")) == 2 and n.get("material_data") != null and n.get_script() != null and str(n.get_script().resource_path).ends_with("resource_node.gd"):
				vetas.append(n)
			continue
		if n.get("mena") is Dictionary and not (n.get("mena") as Dictionary).is_empty() and (OS.get_environment("VER_CARBON") != "1" or (n.get("mena") as Dictionary).has("metal")):
			vetas.append(n)
	print("[ver] vetas que salen de su pared: %d" % vetas.size())
	cam.zoom = Vector2(2.4, 2.4) if OS.get_environment("VER_ARBOLES") != "1" and OS.get_environment("VER_AMBIENTE") != "1" and OS.get_environment("VER_ESCALERAS") != "1" else Vector2(1.6, 1.6)
	cam.position_smoothing_enabled = false   # (si no, la foto sale a medio camino)
	cam.drag_horizontal_enabled = false
	cam.drag_vertical_enabled = false
	for k in mini(cuantas, vetas.size()):
		var v: Node2D = vetas[k]
		cam.global_position = v.global_position + (Vector2(44, 44) if v.has_meta("pared_detalle") or v.has_meta("raices") else Vector2.ZERO)
		print("[ver]   veta %d en %s: %s %s" % [k, str(v.get("celda")), (v.get("mena") as Dictionary).get("sitio", "") if v.get("mena") is Dictionary else "", v.get("material_data").resource_path.get_file() if v.get("material_data") else ""])
		if OS.get_environment("VER_CERCA") == "1":   # que mas hay pegado a la veta (para ver que tapa o que asoma)
			for o in quien.get_tree().root.find_children("*", "Node2D", true, false):
				if o != v and o.global_position.distance_to(v.global_position) < 56.0 and o.get_parent() != v:
					print("[ver]     cerca: %s (%s) a %s %s tipo=%s" % [o.name, o.get_class(), str(o.global_position - v.global_position), str(o.get_script().resource_path if o.get_script() else ""), str(o.get("tipo"))])
		for i in 8:
			await quien.get_tree().process_frame
		await RenderingServer.frame_post_draw
		quien.get_viewport().get_texture().get_image().save_png("%s/piso_%d_veta_%d.png" % [salida, piso, k])
