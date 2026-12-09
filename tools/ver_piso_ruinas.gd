# (09/12) LAS RUINAS EN LA FOTO DEL PISO (fase 2 de las zonas secretas): con RUINAS=1 VER_RUINAS=1, tools/ver_piso_cueva
# hace, por cada ruina del piso, una foto de la ruina entera y otra de cerca del tapon visto desde la cueva.
# Sin class_name: por preload.
extends RefCounted


static func fotos(nodo: Node, cam: Camera2D, suelo: Node, salida: String, piso: int, j) -> void:
	var cel: float = float(DungeonGenerator.CELDA)
	var vp: Vector2 = nodo.get_viewport().get_visible_rect().size
	for i in suelo.gen.ruinas.size():
		var r: Dictionary = suelo.gen.ruinas[i]
		var caja := Rect2i()
		for c in r["celdas"]:
			caja = Rect2i(c, Vector2i.ONE) if caja.size == Vector2i.ZERO else caja.merge(Rect2i(c, Vector2i.ONE))
		cam.global_position = (Vector2(caja.position) + Vector2(caja.size) * 0.5) * cel
		var z: float = minf(vp.x / (caja.size.x * cel + 128.0), vp.y / (caja.size.y * cel + 128.0))
		cam.zoom = Vector2(z, z)
		await j._esperar(0.8)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d.png" % [salida, piso, i])
		var t: Vector2i = (r["tapon"] as Array)[0]
		cam.global_position = (Vector2(t) + Vector2(0.5, 0.5) - Vector2(r["dir"]) * 3.0) * cel
		cam.zoom = Vector2(1.6, 1.6)
		await j._esperar(0.8)
		await RenderingServer.frame_post_draw
		nodo.get_viewport().get_texture().get_image().save_png("%s/piso_%d_ruina_%d_tapon.png" % [salida, piso, i])
