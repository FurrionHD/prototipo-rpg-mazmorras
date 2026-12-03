# LAMINA PARA MARCAR A MANO EL CUERPO DE CADA ENEMIGO (09/10, el jefe: "sacame una lamina con todos los enemigos de
# frente y te marco su hitbox"). Todos MIRANDO AL SUR, quietos, sin cajas ni circulos encima, sobre una CUADRICULA de
# una casilla (16 px de mundo) y con su nombre; por paginas de 3 x 2, a buen tamaño. Al final saca por consola la
# ALTURA que se ve de cada uno y la del personaje, para comparar (el minotauro: 2,5 veces la del personaje). Con TU
# PERSONAJE al lado de cada uno, los pies a la misma altura (lo pidio el jefe: "por si tengo que corregir algo").
#
# CON VENTANA.
#   LAMINA_SALIDA=C:/Users/dasui/Desktop/ataques_mapa/cuerpos/pagina godot --path . res://tools/lamina_cuerpos_enemigos.tscn
#   (y LAMINA_ENEMIGOS=res://a.tres,res://b.tres para sacar solo esos)
#   LAMINA_FLORECIDO=1 (09/11, el jefe: "la ficha de todos los enemigos infectados mas un par de personajes"): todos con el
#   aspecto de FLORECIDO (el gris de muerto y las setas de TacticoHongos) y, al final, una pagina con tus personajes
#   florecidos (el lider y dos mas), todos mirando al sur. Sin el personaje al lado de cada enemigo.
extends Node

const COLUMNAS := 3
const FILAS := 2
const PASO := Vector2(270, 215)
const ZOOM := 1.5
const CASILLA := 16.0
const Tactico = preload("res://scripts/ui/combat_tactico.gd")
var _salida: String = ""
var _florecido: bool = false


class Capa extends Node2D:
	var enemigos: Array = []
	var zona: Rect2

	func _draw() -> void:
		var x0: float = floorf(zona.position.x / 16.0) * 16.0
		var y0: float = floorf(zona.position.y / 16.0) * 16.0
		var x: float = x0
		while x <= zona.end.x:
			draw_line(Vector2(x, zona.position.y), Vector2(x, zona.end.y), Color(1, 1, 1, 0.10), 1.0)
			x += 16.0
		var y: float = y0
		while y <= zona.end.y:
			draw_line(Vector2(zona.position.x, y), Vector2(zona.end.x, y), Color(1, 1, 1, 0.10), 1.0)
			y += 16.0
		var f: Font = ThemeDB.fallback_font
		for e in enemigos:
			if not is_instance_valid(e):
				continue
			var t: String = String(e.data.enemy_name)
			var r: Rect2 = Tactico._TFormasGolpe.rect_dibujo(e)
			var bajo: float = r.end.y + 12.0 if r.has_area() else e.global_position.y + 30.0
			var p: Vector2 = Vector2(e.global_position.x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5, bajo)
			draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.9))
			draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.85, 0.4))


func _v(p: Vector2) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1)]


func _congelar_todos() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		(e as Node).process_mode = Node.PROCESS_MODE_DISABLED


# Tu personaje, mirando al sur, a la izquierda del enemigo y con los PIES a la altura de los suyos.
func _personaje_al_lado(e: Node2D) -> void:
	var r: Rect2 = Tactico._TFormasGolpe.rect_dibujo(e)
	if not r.has_area():
		r = Rect2(e.global_position - Vector2(16, 16), Vector2(32, 32))
	var pies_y: float = r.position.y + r.size.y * Tactico.centro_suelo_de(e)
	var n := Node2D.new()
	n.global_position = Vector2(r.position.x - 26.0, pies_y - PoseJugador.PIES_BAJO_NODO)
	get_tree().current_scene.add_child(n)
	e.set_meta("pj_al_lado", n)
	var m := MunecoJugador.new()
	n.add_child(m)
	m.montar(Game.grupo.lider())
	m.tenir(Game.player_color, Game.player_metalico)
	m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))


# EL ASPECTO DE FLORECIDO sin pelea (lo mismo que TacticoHongos: el gris en el self_modulate del sprite y las setas).
func _florecer_dibujo(e: Node2D, semilla: int) -> void:
	var spr = e.get("_sprite")
	if spr is CanvasItem:
		(spr as CanvasItem).self_modulate = TacticoHongos.TINTE
	var r: Rect2 = Tactico._TFormasGolpe.rect_dibujo(e)
	if not r.has_area():
		r = Rect2(e.global_position - Vector2(16, 16), Vector2(32, 32))
	HongosPixel.poner(get_tree().current_scene, r, semilla, TacticoHongos._sprite_de(e))


# Uno de tus personajes florecido: su muñeco mirando al sur, gris (en el modulate del muñeco, que baja a sus capas) y
# con setas en su caja.
func _muneco_florecido(pj: PersonajeData, pos: Vector2, semilla: int) -> void:
	var n := Node2D.new()
	n.global_position = pos
	get_tree().current_scene.add_child(n)
	var m := MunecoJugador.new()
	n.add_child(m)
	m.montar(pj)
	m.tenir(pj.color, pj.metalico)
	if pj == Game.grupo.lider():
		m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))
	m.modulate = TacticoHongos.TINTE
	var caja := Rect2(pos + PoseJugador.CAJA_CUERPO.position, PoseJugador.CAJA_CUERPO.size)   # la misma que en la pelea
	HongosPixel.poner(get_tree().current_scene, caja, semilla, m.capa_nodo("cuerpo"))


func _ready() -> void:
	_salida = OS.get_environment("LAMINA_SALIDA")
	_florecido = OS.get_environment("LAMINA_FLORECIDO") == "1"
	if _salida == "":
		_salida = "user://lamina_cuerpos"
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _correr() -> void:
	# (09/11) Entrar a la arena va por la red: sin sala no se entra. Se arranca una propia (como las pruebas de pelea).
	var sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("lamina_cuerpos", Game.reloj_pisos.PISO_ARENA):
		print("[lamina] no arranca la sala")
		get_tree().quit(1)
		return
	await _esperar(10)
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	# CUALES: todos los de scenes/actors/enemy, o los de LAMINA_ENEMIGOS (rutas separadas por comas: los invocados, los
	# bichos del ambar del trent, viven en resources/enemigos_invocados).
	var rutas: Array = []
	var pedidas: String = OS.get_environment("LAMINA_ENEMIGOS")
	if pedidas != "":
		for r in pedidas.split(",", false):
			rutas.append(r.strip_edges())
	else:
		for f in DirAccess.get_files_at("res://scenes/actors/enemy/"):
			if f.ends_with(".tres"):
				rutas.append("res://scenes/actors/enemy/" + f)
	rutas.sort()
	# Que ninguno se ponga a pelear mientras se hace la foto: el jugador lejos y cada uno CONGELADO al nacer.
	var lejos: Vector2 = jug.global_position + Vector2(0, 900)
	for r in rutas:
		sala.poner_en(r, lejos)
		await _esperar(1)
		_congelar_todos()
	# Nacen por la red: hasta que esten todos (tope ~20 s).
	for _i in 1200:
		await _esperar(1)
		_congelar_todos()
		if get_tree().get_nodes_in_group("enemy").size() >= rutas.size():
			break
	print("[lamina] enemigos: %d de %d" % [get_tree().get_nodes_in_group("enemy").size(), rutas.size()])
	var enemigos: Array = get_tree().get_nodes_in_group("enemy")
	enemigos.sort_custom(func(a, b): return String(a.data.enemy_name) < String(b.data.enemy_name))
	var origen: Vector2 = jug.global_position + Vector2(2000, 0)
	var por_pag: int = COLUMNAS * FILAS
	for i in enemigos.size():
		var e: Node2D = enemigos[i]
		var pag: int = i / por_pag
		var k: int = i % por_pag
		e.process_mode = Node.PROCESS_MODE_DISABLED
		# (09/11) El piso de la sala propia no se pinta en esta ventana: el bicho, a la escena que si se ve.
		if e.get_parent() != get_tree().current_scene:
			e.reparent(get_tree().current_scene)
		e.global_position = origen + Vector2(pag * PASO.x * (COLUMNAS + 1) + float(k % COLUMNAS) * PASO.x,
			float(k / COLUMNAS) * PASO.y)
		# De FRENTE (al sur), en su primer marco de quieto.
		e.set("_facing", Vector2.DOWN)
		e.set("_anim_actual", "")
		if e.has_method("_actualizar_animacion"):
			e._actualizar_animacion(Vector2.ZERO)
		var spr = e.get("_sprite")
		if spr is AnimatedSprite2D:
			(spr as AnimatedSprite2D).stop()
			(spr as AnimatedSprite2D).frame = 0
		for h in e.get_children():
			if h is Line2D:
				(h as Line2D).visible = false
		if _florecido:
			_florecer_dibujo(e, i + 1)
		else:
			_personaje_al_lado(e)
	jug.global_position = origen + Vector2(-600, 0)
	jug.visible = false
	# (09/11) Con la sala propia la camara del jugador no es la que pinta: una suya, la actual.
	var cam := Camera2D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene.add_child(cam)
	cam.make_current()
	cam.top_level = true
	cam.offset = Vector2.ZERO
	cam.drag_horizontal_enabled = false
	cam.drag_vertical_enabled = false
	cam.zoom = Vector2(ZOOM, ZOOM)
	cam.position_smoothing_enabled = false
	for n in get_tree().root.get_children():
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	for n in get_tree().get_nodes_in_group("hud"):
		if n is CanvasItem:
			(n as CanvasItem).visible = false
	for n in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var paginas: int = ceili(float(enemigos.size()) / float(por_pag))
	for pag in paginas:
		var esq: Vector2 = origen + Vector2(pag * PASO.x * (COLUMNAS + 1), 0)
		var centro: Vector2 = esq + Vector2(PASO.x * (COLUMNAS - 1) * 0.5, PASO.y * (FILAS - 1) * 0.5 - 40)
		cam.global_position = centro
		var capa := Capa.new()
		capa.enemigos = enemigos.slice(pag * por_pag, mini((pag + 1) * por_pag, enemigos.size()))
		capa.zona = Rect2(centro - Vector2(700, 400), Vector2(1400, 800))
		capa.z_as_relative = false
		capa.z_index = -1
		get_tree().current_scene.add_child(capa)
		await _esperar(4)
		await RenderingServer.frame_post_draw
		get_tree().root.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_salida, pag + 1])
		# DONDE CAE CADA UNO EN LA IMAGEN (para pasar las marcas del jefe a medidas del juego): el nodo del enemigo, su
		# dibujo y el nodo del personaje de al lado, en pixeles de la foto.
		var xf: Transform2D = get_tree().root.get_viewport().get_canvas_transform()
		var datos: Array = []
		for e in capa.enemigos:
			var r: Rect2 = Tactico._TFormasGolpe.rect_dibujo(e)
			datos.append({"res": String(e.data.resource_path), "nombre": String(e.data.enemy_name),
				"escala": e.data.escala_visual, "nodo": _v(xf * e.global_position),
				"dibujo": [_v(xf * r.position), _v(xf * r.end)],
				"pj": _v(xf * (e.get_meta("pj_al_lado") as Node2D).global_position) if e.has_meta("pj_al_lado") else [],
				"zoom": cam.zoom.x})
		var fa := FileAccess.open("%s_%d.json" % [_salida, pag + 1], FileAccess.WRITE)
		fa.store_string(JSON.stringify(datos, "  "))
		fa.close()
		print("[foto] %s_%d.png" % [_salida, pag + 1])
		capa.queue_free()
	# LA PAGINA DE TUS PERSONAJES FLORECIDOS: el lider y dos mas (del grupo y, si no llega, de la plantilla).
	if _florecido:
		var pjs: Array = [Game.grupo.lider()]
		for o in Game.grupo.companeros() + Game.plantilla:
			if pjs.size() < 3 and o != null and not pjs.has(o):
				pjs.append(o)
		var esq_p: Vector2 = origen + Vector2(paginas * PASO.x * (COLUMNAS + 1), 0)
		for k in pjs.size():
			_muneco_florecido(pjs[k], esq_p + Vector2(float(k) * 90.0, 0), 100 + k)
		cam.global_position = esq_p + Vector2(90.0, -20)
		cam.zoom = Vector2(3.0, 3.0)
		var capa_p := Capa.new()
		capa_p.zona = Rect2(cam.global_position - Vector2(400, 250), Vector2(800, 500))
		capa_p.z_as_relative = false
		capa_p.z_index = -1
		get_tree().current_scene.add_child(capa_p)
		await _esperar(6)
		await RenderingServer.frame_post_draw
		get_tree().root.get_viewport().get_texture().get_image().save_png("%s_personajes.png" % _salida)
		print("[foto] %s_personajes.png (%s)" % [_salida, ", ".join(pjs.map(func(o): return o.nombre))])
		get_tree().quit(0)
		return
	# EL PERSONAJE AL LADO DEL MINOTAURO, en una foto aparte y sin cuadricula, para medir los dos en pixeles.
	for e in enemigos:
		if String(e.data.enemy_name) == "Minotauro":
			jug.visible = true
			jug.global_position = e.global_position + Vector2(-70, 0)
			jug.set("_facing", Vector2.DOWN)
			cam.global_position = e.global_position + Vector2(-35, -40)
			for o in enemigos:
				if o != e:
					o.visible = false
			await _esperar(6)
			await RenderingServer.frame_post_draw
			get_tree().root.get_viewport().get_texture().get_image().save_png("%s_comparar.png" % _salida)
			print("[foto] %s_comparar.png" % _salida)
	# LAS ALTURAS QUE SE VEN (en px de mundo), para comparar con el personaje.
	var rj: Rect2 = Tactico._TFormasGolpe.rect_dibujo(jug)
	print("[alto] personaje (lo que se ve): %.1f x %.1f; caja del cuerpo %.1f" % [rj.size.x, rj.size.y, PoseJugador.CAJA_CUERPO.size.y])
	for e in enemigos:
		var r: Rect2 = Tactico._TFormasGolpe.rect_dibujo(e)
		print("[alto] %s: %.1f x %.1f (escala_visual %.2f)" % [e.data.enemy_name, r.size.x, r.size.y, e.data.escala_visual])
	get_tree().quit(0)
