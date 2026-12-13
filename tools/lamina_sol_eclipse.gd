# HERRAMIENTA (CON VENTANA). La lamina del SOL DEL CIELO (Segundo amanecer) y del ECLIPSE (Luna de mediodia) del Estallido
# solar (11/12, scripts/fx/sol_cielo.gd), con MUÑECOS DE VERDAD: arriba los tres soles sobre su campo; abajo los tres
# eclipses (la luna llena del Cazador entra y lo tapa). Dos hojas: sol_cielo_versiones.png y eclipse_versiones.png.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_sol_eclipse.tscn   (sale en <proyecto>/material/efectos/estallido_solar)
#   BUCLE=1: no saca fotos; el eclipse entra y sale en bucle (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TSol := preload("res://scripts/fx/sol_cielo.gd")
const SEP := 120.0
const FILA_ECLIPSE := 170.0
const ALTO_SOL := 70.0
const T_SOL := [0.1, 0.3, 0.5, 0.7, 0.9, 1.1]
const T_ECLIPSE := [0.2, 0.6, 1.0, 1.3, 1.6, 2.0, 2.4]
const NOMBRES_SOL := ["1 Rayos", "2 Corona", "3 Anillos"]
const NOMBRES_ECL := ["1 Anillo de fuego", "2 Diamante", "3 Sol negro"]   # (ya con el estilo de la luna)

var _eclipses: Array = []


class Campo extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 40:
			var a: float = TAU * i / 40.0
			if i % 2 == 0:
				draw_line(Vector2(cos(a) * 50.0, sin(a) * 25.0), Vector2(cos(a + 0.12) * 50.0, sin(a + 0.12) * 25.0), Color(1.0, 0.8, 0.3), 2.0)


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(SEP, 40)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_sol.call_deferred()


func _pies(fila: float, v: int) -> Vector2:
	return Vector2((v - 1) * SEP, fila)


func _correr_sol() -> void:
	for v in range(1, 4):
		for fila in [0.0, FILA_ECLIPSE]:
			var c := Campo.new()
			c.position = _pies(fila, v)
			c.z_index = -50
			add_child(c)
			_slime(_pies(fila, v) + Vector2(10, 4))
		_TSol.crear(self, _pies(0.0, v) - Vector2(0, ALTO_SOL), v, 1)
		var ecl = _TSol.crear(self, _pies(FILA_ECLIPSE, v) - Vector2(0, ALTO_SOL), 1, v)
		var tira: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar/sol_tira.png")
		if FileAccess.file_exists(tira):   # (11/12) el sol elegido, la 2 Corona (tira provisional, sin hornear)
			ecl.tira_sol = tira
		var tira_e: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar/eclipse_tira_%d.png" % v)
		if FileAccess.file_exists(tira_e):   # (11/12) el eclipse total con el estilo de la luna
			ecl.tira_eclipse = tira_e
		_eclipses.append(ecl)
		_rotulo(NOMBRES_SOL[v - 1], _pies(0.0, v) + Vector2(-22, 30))
		_rotulo(NOMBRES_ECL[v - 1], _pies(FILA_ECLIPSE, v) + Vector2(-34, 30))
	await get_tree().create_timer(0.5).timeout
	if OS.get_environment("BUCLE") == "1":
		var cam: Camera2D = get_viewport().get_camera_2d()
		cam.zoom = Vector2(1.5, 1.5)
		cam.position = Vector2(SEP, 60)
		while is_inside_tree():
			var t0: int = Time.get_ticks_msec()
			while is_inside_tree() and Time.get_ticks_msec() - t0 < 4500:
				var s: float = (Time.get_ticks_msec() - t0) / 1000.0
				for e in _eclipses:
					e.eclipse(clampf(s / 1.6, 0.0, 1.0) if s < 3.5 else 1.0 - (s - 3.5))
				await get_tree().process_frame
		return
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar")
	DirAccess.make_dir_recursive_absolute(dir)
	await _hoja_fila(0.0, T_SOL, dir + "/sol_cielo_versiones.png", false)
	await _hoja_fila(FILA_ECLIPSE, T_ECLIPSE, dir + "/eclipse_versiones.png", true)
	get_tree().quit(0)


func _hoja_fila(fila: float, tiempos: Array, ruta: String, con_eclipse: bool) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	cam.position = Vector2(SEP, fila - 30.0)
	await get_tree().process_frame
	var t0: int = Time.get_ticks_msec()
	var fotos: Array = []
	for tt in tiempos:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(tt):
			if con_eclipse:
				for e in _eclipses:
					e.eclipse((Time.get_ticks_msec() - t0) / 1000.0 / 1.6)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		fotos.append(get_viewport().get_texture().get_image())
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	var recs: Array = []
	for v in range(1, 4):
		for img in fotos:
			var s: Vector2 = Vector2((img as Image).get_size())
			var esc: float = cam.zoom.x * s.x / vista.x
			var mundo := Rect2(_pies(fila, v) + Vector2(-56, -100), Vector2(112, 140))
			var desde: Vector2 = s * 0.5 + (mundo.position - cam.position) * esc
			var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)))
			r.convert(Image.FORMAT_RGBA8)
			recs.append(r)
	var w: int = (recs[0] as Image).get_width()
	var h: int = (recs[0] as Image).get_height()
	var cols: int = tiempos.size()
	var hoja := Image.create(w * cols, h * 3, false, Image.FORMAT_RGBA8)
	for i in recs.size():
		hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	hoja.save_png(ruta)
	print("LAMINA: ", ruta)
