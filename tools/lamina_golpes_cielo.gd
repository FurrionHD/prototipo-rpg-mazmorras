# HERRAMIENTA (CON VENTANA). La lamina de los GOLPES DE CADA TURNO del Estallido solar (11/12, scripts/fx/golpe_cielo.gd), con
# MUÑECOS DE VERDAD: tres slimes dentro del campo y encima el astro (el sol 2 Corona, la luna llena del Cazador o el eclipse
# 1 Anillo de fuego). Una hoja por clase (golpes_sol / golpes_luna / golpes_eclipse), una fila por version.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_golpes_cielo.tscn   (sale en <proyecto>/material/efectos/estallido_solar)
#   BUCLE=1: no saca fotos; los nueve golpean cada 1,4 s (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TSol := preload("res://scripts/fx/sol_cielo.gd")
const _TGolpe := preload("res://scripts/fx/golpe_cielo.gd")
const SEP := 130.0
const FILA := 170.0
const ALTO := 70.0
const OBJ := [Vector2(-22, 6), Vector2(18, -8), Vector2(10, 14)]
const CLASES := ["sol", "luna", "eclipse"]
const VERS := ["1 Rayos", "2 Onda", "3 Lluvia"]
const TIEMPOS := [0.05, 0.12, 0.2, 0.3, 0.42, 0.55, 0.7]


class Campo extends Node2D:
	func _draw() -> void:
		for i in 40:
			var a: float = TAU * i / 40.0
			if i % 2 == 0:
				draw_line(Vector2(cos(a) * 50.0, sin(a) * 25.0), Vector2(cos(a + 0.12) * 50.0, sin(a + 0.12) * 25.0), Color(1.0, 0.8, 0.3), 2.0)


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.0, 2.0)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_golpes.call_deferred()


func _centro(c: int, v: int) -> Vector2:
	return Vector2((v - 1) * SEP, c * FILA)


func _lanzar(c: int, n: int) -> void:
	for v in range(1, 4):
		# HACES=1 (11/12): la version 4, los haces del astro, en las tres columnas (una sola version a mirar)
		_TGolpe.crear(self, _centro(c, v), Vector2(0, -ALTO), OBJ, c, 5 if OS.get_environment("HACES") == "1" else v, n * 7 + v)


func _correr_golpes() -> void:
	var tira_sol: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar/sol_tira.png")
	var tira_ecl: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar/eclipse_tira_1.png")
	for c in 3:
		for v in range(1, 4):
			var cm := Campo.new()
			cm.position = _centro(c, v)
			cm.z_index = -50
			add_child(cm)
			for o in OBJ:
				_slime(_centro(c, v) + o)
			var astro = _TSol.crear(self, _centro(c, v) - Vector2(0, ALTO), 1, 1)
			astro.tira_sol = tira_sol
			astro.tira_eclipse = tira_ecl
			if c == 1:
				astro.solo_luna = true
			elif c == 2:
				astro.eclipse(1.0)
			var nombre_v: String = "Halos" if OS.get_environment("HACES") == "1" else VERS[v - 1]
			_rotulo(CLASES[c] + " " + nombre_v, _centro(c, v) + Vector2(-30, 34))
	await get_tree().create_timer(0.6).timeout
	var cam: Camera2D = get_viewport().get_camera_2d()
	if OS.get_environment("BUCLE") == "1":
		cam.zoom = Vector2(1.3, 1.3)
		cam.position = Vector2(SEP, FILA - 20)
		var n := 0
		while is_inside_tree():
			for c in 3:
				_lanzar(c, n)
			n += 1
			await get_tree().create_timer(2.2 if OS.get_environment("HACES") == "1" else 1.4).timeout
		return
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar")
	for c in 3:
		cam.position = Vector2(SEP, c * FILA - 30)
		await get_tree().create_timer(0.3).timeout
		_lanzar(c, 0)
		var fotos: Array = await _fotos(TIEMPOS, Time.get_ticks_msec())
		var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
		var recs: Array = []
		for v in range(1, 4):
			for img in fotos:
				var s: Vector2 = Vector2((img as Image).get_size())
				var esc: float = cam.zoom.x * s.x / vista.x
				var mundo := Rect2(_centro(c, v) + Vector2(-60, -100), Vector2(120, 150))
				var desde: Vector2 = s * 0.5 + (mundo.position - cam.position) * esc
				var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)))
				r.convert(Image.FORMAT_RGBA8)
				recs.append(r)
		var w: int = (recs[0] as Image).get_width()
		var h: int = (recs[0] as Image).get_height()
		var hoja := Image.create(w * TIEMPOS.size(), h * 3, false, Image.FORMAT_RGBA8)
		for i in recs.size():
			hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % TIEMPOS.size()) * w, (i / TIEMPOS.size()) * h))
		hoja.save_png(dir + "/golpes_" + CLASES[c] + ".png")
		print("LAMINA: ", dir + "/golpes_" + CLASES[c] + ".png")
		await get_tree().create_timer(0.9).timeout
	get_tree().quit(0)
