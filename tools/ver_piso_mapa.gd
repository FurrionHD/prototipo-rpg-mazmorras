# (08/12) EL PLANO DE LA LIBRETA DE UN PISO DE VERDAD, en los estilos de scripts/ui/mapa_plano.gd (para tools/ver_piso_cueva.gd
# con VER_MAPA=1): se captura la libreta como si se hubiera explorado el piso entero y se hornea en "pergamino" y "oscuro",
# con marcas sencillas de los recolectables y las escaleras encima (las de verdad las pone map_menu.gd).
# Salen en material/mazmorra/pisos/mapa_<n>_<estilo>.png.
extends RefCounted

const _TPlano := preload("res://scripts/ui/mapa_plano.gd")
const _TCaptura := preload("res://scripts/core/game/mapa_captura.gd")


static func fotos(piso_nodo: Node, salida: String, piso: int) -> void:
	var vistas: Dictionary = {}
	for i in range(piso_nodo.gen.zonas.size()):
		vistas[i] = true
	var snap: Dictionary = _TCaptura.capturar(piso_nodo, piso, vistas)
	for estilo in ["pergamino", "oscuro"]:
		var t0: int = Time.get_ticks_msec()
		var img: Image = _TPlano.hornear(snap, estilo)
		print("[ver] plano %s: %dx%d en %d ms" % [estilo, img.get_width(), img.get_height(), Time.get_ticks_msec() - t0])
		var fondo := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		fondo.fill(Color(0.04, 0.04, 0.06) if estilo == "oscuro" else Color(0.74, 0.65, 0.49))
		fondo.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		var tinta: Color = Color(0.24, 0.16, 0.09) if estilo == "pergamino" else Color(0.05, 0.05, 0.07)
		for n in (snap.get("vivos", []) as Array):
			_marca(fondo, Vector2i(n["cell"]), n["color"], int(n.get("tipo", -1)), tinta)
		for e in (snap.get("escaleras", []) as Array):
			_marca(fondo, Vector2i(e["cell"]), Color(0.55, 0.8, 0.35) if bool(e["sube"]) else Color(0.1, 0.7, 0.85), 99, tinta)
		for c in (snap.get("salidas", []) as Array):
			_marca(fondo, Vector2i(c), Color(0.9, 0.72, 0.3), 99, tinta)
		fondo.resize(fondo.get_width() * 4, fondo.get_height() * 4, Image.INTERPOLATE_NEAREST)
		fondo.save_png("%s/mapa_%d_%s.png" % [salida, piso, estilo])


static func _marca(img: Image, celda: Vector2i, color: Color, tipo: int, tinta: Color) -> void:
	var k: int = _TPlano.K
	var c := Vector2i(celda.x * k + k / 2, celda.y * k + k / 2)
	var r: int = 1 if tipo != 99 else 2
	for y in range(-r - 1, r + 2):
		for x in range(-r - 1, r + 2):
			var dentro: bool
			match tipo:
				0: dentro = absi(x) + absi(y) <= r                       # veta: rombo
				2: dentro = absi(x) <= r - 1 and absi(y) <= r - 1         # madera: cuadrado
				99: dentro = absi(x) <= r and absi(y) <= r                # escalera/salida
				_: dentro = x * x + y * y <= r * r                        # planta y demas: circulo
			var p := c + Vector2i(x, y)
			if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
				continue
			if dentro:
				img.set_pixelv(p, color)
			elif absi(x) <= r + 1 and absi(y) <= r + 1 and (absi(x) + absi(y) <= r + 1 or tipo == 2 or tipo == 99 or x * x + y * y <= (r + 1) * (r + 1)):
				img.set_pixelv(p, tinta)


# LA PANTALLA DE VERDAD (map_menu.gd) con la libreta de este piso entero, y el tooltip sobre una veta y sobre la bajada.
# Salen en material/mazmorra/pisos/mapa_<n>_pantalla[_tip<k>].png.
static func pantalla(quien: Node, piso_nodo: Node, salida: String, piso: int) -> void:
	var vistas: Dictionary = {}
	for i in range(piso_nodo.gen.zonas.size()):
		vistas[i] = true
	Net.mapa._mapa_sesion[piso] = _TCaptura.capturar(piso_nodo, piso, vistas)
	var menu: Node = quien.get_tree().get_first_node_in_group("menu_mapa")
	if menu == null:
		print("[ver] no hay menu de mapa")
		return
	menu._toggle()
	for i in 6:
		await quien.get_tree().process_frame
	await RenderingServer.frame_post_draw
	quien.get_viewport().get_texture().get_image().save_png("%s/mapa_%d_pantalla.png" % [salida, piso])
	var k: int = 0
	for h in (menu._hits as Array):
		var t: String = String(h["texto"])
		if k == 0 or (k == 1 and t.begins_with("Bajar")) or (k == 2 and t.begins_with("Salida")):
			menu._TPerg.mostrar(menu._tooltip, menu._hits, h["pos"])
			for i in 3:
				await quien.get_tree().process_frame
			await RenderingServer.frame_post_draw
			quien.get_viewport().get_texture().get_image().save_png("%s/mapa_%d_pantalla_tip%d.png" % [salida, piso, k])
			k += 1
	menu._cerrar()
