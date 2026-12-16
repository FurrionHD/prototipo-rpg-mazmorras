# HERRAMIENTA (CON VENTANA, fuera de pantalla): LA GRIETA DE LOS PARTOS EN LA ROCA DE LA CUEVA (16/12). Entra a un piso por su
# sala, hace reventar cuatro paredes (la de arriba, la de abajo, una de lado y una en curva) y, si toca, el suelo del jefe, por
# el camino del aviso replicado (el que ve el jugador), y saca cada una temblando, recien rota y cerrandose.
#   VER_ETIQUETA=antes VER_PISO=1 python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 res://tools/ver_grieta_roca.tscn -- nube_local
extends "res://tools/ver_tanda2.gd"

const CAJA := 380   # lado del recorte, en pixeles de pantalla


func _empezar() -> void:
	reparent(get_tree().root)
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sal = ProjectSettings.globalize_path("res://material/mazmorra/grieta_roca")
	DirAccess.make_dir_recursive_absolute(_sal)
	_et = OS.get_environment("VER_ETIQUETA")
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	j.con_sonda = true
	var piso: int = maxi(1, int(OS.get_environment("VER_PISO")))
	if not await j.arrancar("ver_grieta_roca", 79, piso):
		print("[ver] no entro al piso")
		get_tree().quit(1)
		return
	await j._esperar(3.0)
	Cargando.ocultar()
	Net.mover.salto_de_prueba = true
	get_viewport().set_disable_input(true)   # (una tecla suelta abria la ficha encima de la foto)
	var f := FileAccess.open("user://sonda_orden.txt", FileAccess.WRITE)
	f.store_string("%d vaciar_piso x" % (Time.get_ticks_msec() % 100000 + 1))
	f.close()
	await j._esperar(2.0)
	var sitios: Dictionary = _sitios()
	print("[ver] sitios ", sitios)
	for nombre in sitios:
		await _parto(nombre, sitios[nombre], piso)
	print("[ver] FIN en ", _sal)
	await j.cerrar()
	get_tree().quit(0)


# Una pared de cada: {nombre: [celdas, celda de suelo desde la que se mira]}.
func _sitios() -> Dictionary:
	var gen: DungeonGenerator = _suelo().gen
	var out: Dictionary = {}
	for par in [["arriba", Vector2i.DOWN], ["abajo", Vector2i.UP], ["lado", Vector2i.RIGHT], ["curva", Vector2i.ZERO]]:
		for y in range(6, gen.alto - 6):
			for x in range(6, gen.ancho - 6):
				var c := Vector2i(x, y)
				if out.has(par[0]) or not gen.es_solido(c) or _suelo()._es_formacion.has(c) or _cerca_ruina(gen, c):
					continue
				var dir: Vector2i = par[1]
				if dir == Vector2i.ZERO:   # esquina: suelo abajo y a la derecha
					if not (gen.es_suelo(c + Vector2i.DOWN) and gen.es_suelo(c + Vector2i.RIGHT) and gen.es_solido(c + Vector2i.UP) and gen.es_solido(c + Vector2i.LEFT)):
						continue
					dir = Vector2i.DOWN
				else:
					var lat := Vector2i(dir.y, dir.x).abs()
					if not range(-2, 3).all(func(k): return gen.es_solido(c + lat * k) and gen.es_suelo(c + dir + lat * k)):
						continue
				if not range(1, 4).all(func(k): return gen.es_suelo(c + dir * k)):
					continue
				if out.values().any(func(o): return Vector2(o[0][0] - c).length() < 8.0):
					continue
				out[par[0]] = [[c], c + dir * 3]
	var s := Vector2i((_jug().global_position / float(DungeonGenerator.CELDA)).floor())
	var corro: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			corro.append(s + Vector2i(dx, dy))
	out["suelo"] = [corro, s + Vector2i(0, 2)]
	return out


func _cerca_ruina(gen: DungeonGenerator, c: Vector2i) -> bool:
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if gen.ruina_de.has(c + Vector2i(dx, dy)):
				return true
	return false


func _parto(nombre: String, sitio: Array, piso: int) -> void:
	var gen: DungeonGenerator = _suelo().gen
	var px: Array = []
	for c in sitio[0]:
		px.append(gen.centro_px(c))
	j.apartar_enemigos()
	await _ir(gen.centro_px(sitio[1]))
	await j._esperar(1.0)
	var fotos: Array = [await _recorte(px)]
	_suelo().avisos_piso.pintar_aviso_pared(px, 3.0, 2.5, Color.RED)
	await j._esperar(1.9)
	fotos.append(await _recorte(px))
	await j._esperar(0.9)
	fotos.append(await _recorte(px))
	await j._esperar(1.2)
	fotos.append(await _recorte(px))
	await j._esperar(22.0)
	fotos.append(await _recorte(px))
	var hoja := Image.create(CAJA * fotos.size() + 8 * (fotos.size() - 1), CAJA, false, Image.FORMAT_RGBA8)
	for i in fotos.size():
		hoja.blit_rect(fotos[i], Rect2i(0, 0, CAJA, CAJA), Vector2i(i * (CAJA + 8), 0))
	hoja.save_png("%s/p%d_%s%s.png" % [_sal, piso, nombre, ("_" + _et) if _et != "" else ""])


func _recorte(px: Array) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var medio := Vector2.ZERO
	for p in px:
		medio += p as Vector2
	medio /= float(px.size())
	var en_pantalla: Vector2 = _jug().get_global_transform_with_canvas() * (_jug().get_global_transform().affine_inverse() * medio)
	var org := Vector2i(en_pantalla) - Vector2i(CAJA, CAJA) / 2
	org = org.clamp(Vector2i.ZERO, img.get_size() - Vector2i(CAJA, CAJA))
	return img.get_region(Rect2i(org, Vector2i(CAJA, CAJA)))
