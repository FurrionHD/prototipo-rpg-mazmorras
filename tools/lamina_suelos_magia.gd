# HERRAMIENTA (CON VENTANA). La lamina del ARTE QUE FALTA de las magias poco comunes (10/12), para su visto bueno, con los
# MUÑECOS DE VERDAD (MunecoJugador) y slimes de verdad (SpritesEnemigo):
#   1) LOS SUELOS QUE SE QUEDAN (scripts/fx/magia_suelo_zona.gd): Suelo en llamas (Andanada, un circulo por bola), Aire
#      cargado (Rayo, donde cae) y Charcos (Torrente, la ola entera); y como se apagan.
#   2) LOS PROYECTILES DEL PULSO ARCANO (andanada_ola._helice): el de siempre (2 orbes), Helice cerrada (1), Tercer orbe (3)
#      y Helice abierta (se separan), uno por fila.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_suelos_magia.tscn   (sale en <proyecto>/material/efectos/poco_comunes)
extends Node2D

const _TSuelo := preload("res://scripts/fx/magia_suelo_zona.gd")
const SLIME := "res://scenes/actors/enemy/slime.tres"
const COLS := 4
const ZOOM := 2.3
const FOTOS_SUELO := [0.15, 0.5, 0.9, 1.3]
const FOTOS_ORBES := [0.12, 0.28, 0.45, 0.62, 0.8, 1.0]


class Suelo extends Node2D:
	func _draw() -> void:
		for x in range(-60, 100):
			for y in range(-40, 60):
				var c: Color = Color(0.24, 0.22, 0.2) if (x + y) % 2 == 0 else Color(0.21, 0.19, 0.18)
				draw_rect(Rect2(Vector2(x, y) * 16.0, Vector2(16, 16)), c)


func _ready() -> void:
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	var cam := Camera2D.new()
	cam.zoom = Vector2(ZOOM, ZOOM)
	add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _muneco(pies: Vector2, mira: Vector2) -> Node2D:
	var pj: PersonajeData = Game.grupo.lider()
	var n := Node2D.new()
	n.global_position = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	n.z_as_relative = false
	n.z_index = Game.Z_PERSONAJES
	add_child(n)
	var m := MunecoJugador.new()
	n.add_child(m)
	m.montar(pj)
	m.tenir(Game.player_color, Game.player_metalico)
	m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(mira, 0, false))
	return n


func _slime(pies: Vector2) -> Node2D:
	var ed: EnemyData = load(SLIME)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5)
	var sur: String = SpritesEnemigo.animacion(Vector2.DOWN, false, false)
	spr.animation = StringName(sur) if spr.sprite_frames.has_animation(sur) else spr.sprite_frames.get_animation_names()[0]
	spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.global_position = pies - Vector2(0, 8)
	spr.z_as_relative = false
	spr.z_index = Game.Z_PERSONAJES   # (10/12) a la altura de los cuerpos del juego: el suelo de los efectos va DEBAJO
	add_child(spr)
	spr.play()
	return spr


func _quitar(nodos: Array) -> void:
	for n in nodos:
		if is_instance_valid(n):
			n.queue_free()


func _fotos(tiempos: Array, desde: int) -> Array:
	var out: Array = []
	for k in tiempos.size():
		while (Time.get_ticks_msec() - desde) / 1000.0 < float(tiempos[k]):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		out.append(get_viewport().get_texture().get_image())
	return out


func _correr() -> void:
	# (10/12, el jefe: "lo quiero ver luego en loop con un godot abierto") BUCLE=1: no saca fotos ni se cierra; los suelos se
	# quedan encendidos y las cuatro helices salen otra vez cada 1,6 s. Cerrar la ventana para acabar.
	if OS.get_environment("BUCLE") == "1":
		await _bucle()
		return
	# (10/12 tarde) VERSIONES=1: los tres suelos elegidos con su nombre, en bucle (con FOTO=<ruta>, una foto y fuera).
	# (10/12) CAMPOS=1: los cinco campos de las raras (campo_dibujos.gd), en bucle; las cargas se encienden solas y, llenas,
	# el quebranto saca las puas (con FOTO=<ruta>, una foto y fuera).
	# (11/12) EPICOS=1: los campos de los Filos epicos, claridad y sombras, en sus dos versiones (con FOTO=<ruta>, una foto).
	if OS.get_environment("CRISTAL") == "1":   # (13/12) el Cristal sobre un slime: sale, se parte y vuelve a salir
		await _cristal()
		return
	if OS.get_environment("SHOCK") == "1":   # (13/12) Shock termico: la obsidiana (Obsidiana que corta) y el vapor (Vapor)
		await _shock()
		return
	if OS.get_environment("EPICOS") == "1":
		await _epicos()
		return
	if OS.get_environment("CAMPOS") == "1":
		await _campos()
		return
	if OS.get_environment("VERSIONES") == "1":
		await _versiones()
		return
	var salida: String = OS.get_environment("LAMINA_SALIDA")
	if salida == "":
		salida = ProjectSettings.globalize_path("res://material/efectos/poco_comunes")
	DirAccess.make_dir_recursive_absolute(salida)

	# --- 1) LOS SUELOS ---
	var cosas: Array = []
	cosas.append(_muneco(Vector2(-190, -10), Vector2.RIGHT))
	cosas.append(_slime(Vector2(-95, -55)))
	cosas.append(_slime(Vector2(70, -50)))
	cosas.append(_slime(Vector2(10, 75)))
	for _i in 6:
		await get_tree().process_frame
	var zonas: Array = []
	# Suelo en llamas: los circulos de tres bolas (revientan a 45)
	for p in [Vector2(-110, -50), Vector2(-70, -70), Vector2(-85, -25)]:
		zonas.append(_TSuelo.crear(self, CombatFormas.circulo(p, 45.0), _TSuelo.Tipo.FUEGO, int(p.x * 7 + p.y)))
	# Aire cargado: donde cae el rayo (el salpicon, 45)
	zonas.append(_TSuelo.crear(self, CombatFormas.circulo(Vector2(70, -50), 45.0), _TSuelo.Tipo.RAYO, 3))
	# Charcos: la ola entera del Torrente (200 x 85)
	zonas.append(_TSuelo.crear(self, CombatFormas.linea(Vector2(-150, 75), Vector2.RIGHT, 200.0, 85.0), _TSuelo.Tipo.AGUA, 5))
	var fotos: Array = await _fotos(FOTOS_SUELO, Time.get_ticks_msec())
	for z in zonas:
		z.queda = 0.4
	fotos.append_array(await _fotos([0.3], Time.get_ticks_msec()))
	for z in zonas:
		z.secar()
	fotos.append_array(await _fotos([0.15, 0.35], Time.get_ticks_msec()))
	_hoja(fotos, "%s/suelos.png" % salida, Rect2(-215, -125, 400, 250))
	_quitar(cosas + zonas)

	# --- 2) LOS PROYECTILES DEL PULSO ARCANO ---
	cosas = [_muneco(Vector2(-190, 0), Vector2.RIGHT)]
	var filas: Array = [[-90.0, 0.0, "de siempre"], [-30.0, 1.0, "Helice cerrada"], [30.0, 3.0, "Tercer orbe"], [90.0, -2.0, "Helice abierta"]]
	for f in filas:
		cosas.append(_slime(Vector2(10, float(f[0]))))
	for _i in 6:
		await get_tree().process_frame
	for i in filas.size():
		var fila: Array = filas[i]
		var fl = CombatFormas.linea(Vector2(-170, float(fila[0])), Vector2.RIGHT, 175.0, 8.0)
		fl.apertura = float(fila[1])
		cosas.append(MagiaAire.area(self, fl, MagiaAire.Modo.HELICE, 11 + i, 0.0))
		print("[lamina] fila %d: %s" % [i + 1, fila[2]])
	var fotos2: Array = await _fotos(FOTOS_ORBES, Time.get_ticks_msec())
	_hoja(fotos2, "%s/proyectiles_arcano.png" % salida, Rect2(-210, -120, 250, 240))
	_quitar(cosas)
	print("[lamina] FIN en ", salida)
	get_tree().quit(0)


func _versiones() -> void:
	_muneco(Vector2(-230, -40), Vector2.RIGHT)
	_slime(Vector2(-150, -45))
	# (10/12 tarde) LOS TRES ELEGIDOS: el fuego rastrero (tres bolas de la Andanada), el aire cargado y el charco.
	for p in [Vector2(-130, -55), Vector2(-95, -75), Vector2(-110, -30)]:
		_TSuelo.crear(self, CombatFormas.circulo(p, 45.0), _TSuelo.Tipo.FUEGO, int(p.x * 7 + p.y))
	_rotulo("Suelo en llamas", Vector2(-150, -130))
	_TSuelo.crear(self, CombatFormas.circulo(Vector2(60, -55), 45.0), _TSuelo.Tipo.RAYO, 3)
	_rotulo("Aire cargado", Vector2(35, -110))
	_TSuelo.crear(self, CombatFormas.linea(Vector2(-180, 60), Vector2.RIGHT, 200.0, 85.0), _TSuelo.Tipo.AGUA, 3)
	_rotulo("Charcos", Vector2(-100, 10))
	var cam: Camera2D = get_viewport().get_camera_2d()
	cam.zoom = Vector2(2.2, 2.2)
	cam.position = Vector2(-50, 0)
	if OS.get_environment("FOTO") != "":   # para mirarla sin ventana: una foto y fuera
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
		get_tree().quit(0)


func _campos() -> void:
	# (10/12, el jefe: "con el tamaño real"; "son pequeños de base"; eligio x2 y que el ancho crezca menos) cada uno con SU
	# radio (x CAMPOS_ESCALA, por defecto 1): los de los Filos 120, el de fuerza 120 y 150 ancho, el de quebranto 110 y 138.
	var esc: float = float(OS.get_environment("CAMPOS_ESCALA")) if OS.get_environment("CAMPOS_ESCALA") != "" else 1.0
	var filas: Array = [
		[["Brasas", _TSuelo.Tipo.FUEGO, 0, 120.0], ["Tormenta", _TSuelo.Tipo.RAYO, 6, 120.0], ["Charcos", _TSuelo.Tipo.AGUA, 0, 120.0]],
		[["Fuerza", _TSuelo.Tipo.FUERZA, 0, 120.0], ["Fuerza ancho", _TSuelo.Tipo.FUERZA, 0, 150.0],
			["Quebranto", _TSuelo.Tipo.QUEBRANTO, 8, 110.0], ["Quebranto ancho", _TSuelo.Tipo.QUEBRANTO, 8, 138.0]]]
	var zonas: Array = []
	var y: float = 0.0
	var caja := Rect2()
	for fila in filas:
		var alto: float = 0.0
		for d in fila:
			alto = maxf(alto, float(d[3]) * esc)
		y += alto + 30.0
		var x: float = 0.0
		var r_ant: float = 0.0
		for d in fila:
			var r: float = float(d[3]) * esc
			x += r_ant + r + 25.0
			r_ant = r
			var c := Vector2(x, y)
			var z = _TSuelo.crear(self, CombatFormas.circulo(c, r), d[1], int(x))
			z.campo = true
			z.cargas_max = int(d[2])
			zonas.append(z)
			_rotulo("%s (%d)" % [d[0], roundi(r)], c + Vector2(-40, -r - 30))
			_slime(c + Vector2(12, 10))
			caja = caja.merge(Rect2(c - Vector2(r, r + 34), Vector2(r, r) * 2.0 + Vector2(0, 34)))
		y += alto
	_muneco(Vector2(-20, filas[0][0][3] * esc + 30.0), Vector2.RIGHT)
	_rotulo("x%s" % str(esc), Vector2(-30, 0))
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2.ONE * minf(vista.x / (caja.size.x + 120.0), vista.y / (caja.size.y + 80.0))
	cam.position = caja.get_center()
	if OS.get_environment("FOTO") != "":
		zonas[1].cargas = 4
		zonas[6].cargas = 8
		zonas[6].puas()
		await get_tree().create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
		get_tree().quit(0)
		return
	while is_inside_tree():
		await get_tree().create_timer(0.45).timeout
		for z in zonas:
			if z.cargas_max <= 0:
				continue
			z.cargas += 1
			if z.cargas >= z.cargas_max:
				if z.tipo == _TSuelo.Tipo.QUEBRANTO:
					z.puas()
				await get_tree().create_timer(0.5).timeout
				z.cargas = 0


func _rotulo(texto: String, p: Vector2) -> void:
	var l := Label.new()
	l.text = texto
	l.position = p
	l.add_theme_font_size_override("font_size", 9)
	l.z_index = 200
	add_child(l)


func _bucle() -> void:
	_muneco(Vector2(-190, -10), Vector2.RIGHT)
	for p in [Vector2(-95, -55), Vector2(70, -50), Vector2(10, 75)]:
		_slime(p)
	for p in [Vector2(-110, -50), Vector2(-70, -70), Vector2(-85, -25)]:
		_TSuelo.crear(self, CombatFormas.circulo(p, 45.0), _TSuelo.Tipo.FUEGO, int(p.x * 7 + p.y))
	_TSuelo.crear(self, CombatFormas.circulo(Vector2(70, -50), 45.0), _TSuelo.Tipo.RAYO, 3)
	_TSuelo.crear(self, CombatFormas.linea(Vector2(-150, 75), Vector2.RIGHT, 200.0, 85.0), _TSuelo.Tipo.AGUA, 5)
	# las helices, debajo de los suelos (filas a 150-240 px)
	var filas: Array = [[150.0, 0.0], [180.0, 1.0], [210.0, 3.0], [240.0, -2.0]]
	_muneco(Vector2(-190, 195), Vector2.RIGHT)
	for f in filas:
		_slime(Vector2(10, float(f[0])))
	var cam: Camera2D = get_viewport().get_camera_2d()
	cam.zoom = Vector2(1.7, 1.7)
	cam.position = Vector2(-40, 90)
	var n := 0
	while is_inside_tree():
		for i in filas.size():
			var fl = CombatFormas.linea(Vector2(-170, float(filas[i][0])), Vector2.RIGHT, 175.0, 8.0)
			fl.apertura = float(filas[i][1])
			MagiaAire.area(self, fl, MagiaAire.Modo.HELICE, 11 + i + n, 0.0)
		n += 4
		await get_tree().create_timer(1.6).timeout


# Las fotos, recortadas al centro de la ventana (donde esta todo), en una hoja de COLS columnas.
# 'mundo': el trozo del mundo que se quiere (la camara esta en el origen con ZOOM).
func _hoja(fotos: Array, ruta: String, mundo: Rect2) -> void:
	var recs: Array = []
	for img in fotos:
		var s: Vector2 = Vector2((img as Image).get_size())
		var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
		var esc: float = ZOOM * s.x / vista.x   # pixeles de la imagen por px del mundo
		var desde: Vector2 = s * 0.5 + mundo.position * esc
		var rec := Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)).intersection(Rect2i(Vector2i.ZERO, Vector2i(s)))
		var r: Image = (img as Image).get_region(rec)
		r.convert(Image.FORMAT_RGBA8)
		recs.append(r)
	var w: int = (recs[0] as Image).get_width()
	var h: int = (recs[0] as Image).get_height()
	var filas: int = ceili(float(recs.size()) / float(COLS))
	var hoja := Image.create(w * COLS, h * filas, false, Image.FORMAT_RGBA8)
	for i in recs.size():
		hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % COLS) * w, (i / COLS) * h))
	hoja.save_png(ruta)


# (11/12) LOS CAMPOS DE LOS FILOS EPICOS, a su tamaño (120), en sus dos versiones, con un slime dentro.
const _TEpicos = preload("res://scripts/fx/campo_dibujos_epicos.gd")


func _epicos() -> void:
	var r: float = 120.0
	var filas: Array = [[["Claridad 1: rayos", _TSuelo.Tipo.CLARIDAD, 1], ["Claridad 2: polvo", _TSuelo.Tipo.CLARIDAD, 2]],
		[["Sombras 1: zarcillos", _TSuelo.Tipo.SOMBRAS, 1], ["Sombras 2: ojos", _TSuelo.Tipo.SOMBRAS, 2]]]
	var caja := Rect2()
	var y: float = 0.0
	for fila in filas:
		y += r + 40.0
		var x: float = 0.0
		for d in fila:
			x += r * 2.0 + 40.0
			var c := Vector2(x, y)
			var z = _TSuelo.crear(self, CombatFormas.circulo(c, r), d[1], int(x + y))
			z.campo = true
			z.set_meta(&"version", int(d[2]))
			_rotulo(String(d[0]), c + Vector2(-60, -r - 30))
			_slime(c + Vector2(20, 10))
			_slime(c + Vector2(-45, -25))
			caja = caja.merge(Rect2(c - Vector2(r, r + 34), Vector2(r, r) * 2.0 + Vector2(0, 34)))
		y += r
	_muneco(Vector2(caja.position.x - 40.0, caja.position.y + 200.0), Vector2.RIGHT)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2.ONE * minf(vista.x / (caja.size.x + 220.0), vista.y / (caja.size.y + 80.0))
	cam.position = caja.get_center() + Vector2(-50, 0)
	if OS.get_environment("FOTO") != "":
		await get_tree().create_timer(float(OS.get_environment("FOTO_ESPERA")) if OS.get_environment("FOTO_ESPERA") != "" else 1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
		get_tree().quit(0)


# (13/12) SHOCK=1: el suelo que se queda del Shock termico, a su tamaño real (radio 70 = 2 casillas), con gente encima. En
# bucle (con FOTO=<ruta>, una foto y fuera).
func _shock() -> void:
	var zonas: Array = []
	var datos: Array = [["Obsidiana que corta", _TSuelo.Tipo.OBSIDIANA, Vector2(-90, 0)], ["Vapor", _TSuelo.Tipo.VAPOR, Vector2(90, 0)]]
	for d in datos:
		zonas.append(_TSuelo.crear(self, CombatFormas.circulo(d[2], 70.0), d[1], int(d[2].x)))
		_rotulo(String(d[0]), d[2] + Vector2(-50, -95))
		_slime(d[2] + Vector2(-15, 5))
	_muneco(Vector2(95, 20), Vector2.LEFT)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2.ONE * minf(vista.x / 420.0, vista.y / 260.0)
	cam.position = Vector2(0, -10)
	if OS.get_environment("FOTO") != "":
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
		get_tree().quit(0)
		return
	while is_inside_tree():
		await get_tree().create_timer(1.0).timeout


# (13/12) CRISTAL=1: el cristal grande sobre enemigos de verdad de varios tamaños (con su caja medida del sprite, como en
# el juego) y el muñeco; cada 2,2 s se parte y vuelve a salir. El Rey Slime y el Golem (jefe / grande) no se cristalizan: se
# ven al lado, sin cristal. (con FOTO=<ruta>, una foto con el cristal puesto y fuera)
func _enemigo(ruta: String, pies: Vector2) -> Array:
	var ed: EnemyData = load(ruta)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5)
	var sur: String = SpritesEnemigo.animacion(Vector2.DOWN, false, false)
	spr.animation = StringName(sur) if spr.sprite_frames.has_animation(sur) else spr.sprite_frames.get_animation_names()[0]
	spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.global_position = pies - Vector2(0, 8)
	spr.z_as_relative = false
	spr.z_index = Game.Z_PERSONAJES
	add_child(spr)
	spr.play()
	# la caja de lo que se ve (lo opaco del primer fotograma), respecto a los pies
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, 0)
	var r := Rect2(-12, -24, 24, 24)
	if tex != null:
		var img: Image = tex.get_image()
		var usado: Rect2i = img.get_used_rect()
		var tam: Vector2 = Vector2(img.get_size())
		var off: Vector2 = -tam * 0.5 if spr.centered else Vector2.ZERO
		r = Rect2((Vector2(usado.position) + off) * spr.scale + (spr.global_position - pies), Vector2(usado.size) * spr.scale)
	return [spr, r]


func _cristal() -> void:
	var _TC = load("res://scripts/fx/cristal_cuerpo.gd")
	var base := "res://scenes/actors/enemy/%s.tres"
	var cristalizan: Array = [["rata", Vector2(-260, 20)], ["slime_fuego", Vector2(-180, 20)], ["arana", Vector2(-90, 20)],
		["escarabajo", Vector2(5, 20)], ["jabali", Vector2(110, 20)], ["miconido", Vector2(210, 20)]]
	var cajas: Array = []
	for d in cristalizan:
		var res: Array = _enemigo(base % d[0], d[1])
		cajas.append([d[1], res[1]])
		_rotulo(String(d[0]), d[1] + Vector2(-20, 40))
	_muneco(Vector2(330, 20), Vector2.LEFT)
	cajas.append([Vector2(330, 20), Rect2(-12, -46, 24, 46)])
	for d in [["rey_slime", Vector2(-200, 190)], ["trent", Vector2(20, 190)], ["golem_arcilla", Vector2(220, 190)]]:   # jefe / grande: sin cristal
		_enemigo(base % d[0], d[1])
		_rotulo("%s (inmune)" % d[0], d[1] + Vector2(-40, 60))
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2.ONE * minf(vista.x / 760.0, vista.y / 420.0)
	cam.position = Vector2(30, 80)
	while is_inside_tree():
		var nodos: Array = []
		for k in cajas.size():
			var n = _TC.poner(self, cajas[k][1])
			n.global_position = cajas[k][0]
			nodos.append(n)
		if OS.get_environment("FOTO") != "":
			await get_tree().create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("FOTO"))
			get_tree().quit(0)
			return
		await get_tree().create_timer(1.6).timeout
		for n in nodos:
			n.romper()
		await get_tree().create_timer(0.9).timeout
