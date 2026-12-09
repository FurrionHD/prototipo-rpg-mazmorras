extends "res://tools/unitarias/caso.gd"
# EL TAPON DE LAS RUINAS (fase 3: scripts/world/piso/ruinas_tapon.gd). Que el choque rehecho por zonas
# (roca_choque.rehacer) sale IGUAL que el del piso entero con el mismo campo; que cerrada la ruina es roca (se ve y se
# choca) y que abierta su tapon y su suelo se pisan, sin tocar la roca de la cueva de fuera de su huella.

const _TRuinas := preload("res://scripts/world/ruinas_trazado.gd")
const _RS := preload("res://scripts/world/piso/roca_suave.gd")
const _Vista := preload("res://scripts/world/piso/ruinas_vista.gd")
const _Choque := preload("res://scripts/world/piso/roca_choque.gd")


func _piso() -> DungeonGenerator:
	var antes: bool = _TRuinas.encendidas
	_TRuinas.encendidas = true
	var g := DungeonGenerator.new()
	g.generar(100, 60, 4242, 14, Vector2i(8, 6), Vector2i(18, 12), 3)
	_TRuinas.encendidas = antes
	return g


# El campo de la cueva con las ruinas CERRADAS (como roca_suave.en_piso).
func _cerrado(g: DungeonGenerator) -> Image:
	var s: PackedByteArray = g.solido.duplicate()
	for c in g.ruina_de:
		s[c.y * g.ancho + c.x] = 1
	return _RS.campo(g.ancho, g.alto, s)


func _firma(cuerpo: StaticBody2D) -> Array:
	var out: Array = []
	for h in cuerpo.get_children():
		if h is CollisionShape2D:
			out.append("R%s%s" % [h.position, (h.shape as RectangleShape2D).size])
		elif h is CollisionPolygon2D:
			out.append("P%s" % [h.polygon])
	out.sort()
	return out


func _choca(cuerpo: StaticBody2D, p: Vector2) -> bool:
	for h in cuerpo.get_children():
		if h.is_queued_for_deletion():
			continue
		if h is CollisionShape2D:
			if Rect2(h.position - (h.shape as RectangleShape2D).size * 0.5, (h.shape as RectangleShape2D).size).has_point(p):
				return true
		elif h is CollisionPolygon2D and Geometry2D.is_point_in_polygon(p, h.polygon):
			return true
	return false


func _caja(g: DungeonGenerator, i: int) -> Rect2i:
	var caja := Rect2i()
	for c in g.ruina_de:
		if int(g.ruina_de[c]) == i:
			caja = Rect2i(c, Vector2i.ONE) if caja.size == Vector2i.ZERO else caja.merge(Rect2i(c, Vector2i.ONE))
	return caja.grow(1)


func test_rehacer_da_lo_mismo_que_montar() -> void:
	var g := _piso()
	var campo := _cerrado(g)
	var a := StaticBody2D.new()
	var b := StaticBody2D.new()
	cierto(_Choque.montar(a, g), "monta con el campo del piso")
	_Choque.montar(b, g)
	_Choque.rehacer(b, g, campo, _caja(g, 0))
	for h in b.get_children():   # (rehacer tira los viejos con queue_free: aqui fuera del arbol, a mano)
		if h.is_queued_for_deletion():
			b.remove_child(h)
	igual(_firma(b), _firma(a), "la zona rehecha con el mismo campo sale igual")
	a.free()
	b.free()


func test_cerrada_choca_y_abierta_se_pisa() -> void:
	var g := _piso()
	cierto(not g.ruinas.is_empty(), "hay ruinas")
	var cerrado := _cerrado(g)
	var cel: float = float(DungeonGenerator.CELDA)
	var p: int = _RS.PUNTOS
	var cuerpo := StaticBody2D.new()
	_Choque.montar(cuerpo, g)
	for i in g.ruinas.size():
		var r: Dictionary = g.ruinas[i]
		var t: Vector2i = (r["tapon"] as Array)[4]   # una del medio
		var centro: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * cel
		cierto(cerrado.get_pixel(t.x * p, t.y * p).r < 0.5, "ruina %d cerrada: el tapon es roca" % i)
		cierto(_choca(cuerpo, centro), "ruina %d cerrada: el tapon choca" % i)
		var sala: Rect2i = (r["salas"] as Array)[0]
		var cs: Vector2i = sala.get_center()
		cierto(_choca(cuerpo, (Vector2(cs) + Vector2(0.5, 0.5)) * cel), "ruina %d cerrada: su sala choca (no se entra)" % i)
		var abierto: Image = cerrado.duplicate()
		_Vista.recortar_campo(abierto, g, i)
		cierto(abierto.get_pixel(t.x * p, t.y * p).r > 0.5, "ruina %d abierta: el tapon es suelo" % i)
		_Choque.rehacer(cuerpo, g, abierto, _caja(g, i))
		cierto(not _choca(cuerpo, centro), "ruina %d abierta: el tapon no choca" % i)
		cierto(not _choca(cuerpo, (Vector2(cs) + Vector2(0.5, 0.5)) * cel), "ruina %d abierta: su sala se pisa" % i)
		# fuera de su huella, el campo no cambia
		var distintos: int = 0
		for y in abierto.get_height():
			for x in abierto.get_width():
				if abierto.get_pixel(x, y) != cerrado.get_pixel(x, y) and int(g.ruina_de.get(Vector2i(x / p, y / p), -1)) != i:
					distintos += 1
		igual(distintos, 0, "ruina %d abierta: la roca de fuera de su huella no cambia" % i)
	cuerpo.free()


# (fase 3b) los GRANDES del ambiente de las ruinas son roca en el generador (chocan) pero en el dibujo de la ruina abierta
# son suelo (el objeto va encima): ni muro de ladrillo ni roca cuadrada.
func test_los_grandes_del_ambiente_son_suelo_en_el_dibujo() -> void:
	var g := _piso()
	var sala: Rect2i = (g.ruinas[0]["salas"] as Array)[0]
	var c: Vector2i = sala.position + Vector2i(2, 2)
	g.poner_roca(c)
	g.set_meta(&"ruina_bultos", {c: true})
	var img := _cerrado(g)
	_Vista.recortar_campo(img, g, 0)
	var p: int = _RS.PUNTOS
	cierto(img.get_pixel(c.x * p, c.y * p).r > 0.5, "el grande de la ruina: suelo en el campo abierto")
	var capas: Dictionary = _Vista.poner(Node2D.new(), g, 0, {})
	cierto((capas["suelo"] as TileMapLayer).get_cell_source_id(c) != -1, "el grande de la ruina: lleva su losa")
	igual((capas["muro"] as TileMapLayer).get_cell_source_id(c), -1, "el grande de la ruina: sin muro")
