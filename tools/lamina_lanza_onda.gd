# HERRAMIENTA (CON VENTANA). La lamina de la LANZA CON ONDAS del Venablo (11/12, scripts/fx/lanza_onda.gd; referencia del jefe)
# con MUÑECOS DE VERDAD: arriba la Lanza del cielo (cae sobre un slime), abajo la normal (de la mano del muñeco al slime).
# Una hoja por fila: lanza_onda_cielo.png y lanza_onda_frente.png.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_lanza_onda.tscn   (sale en <proyecto>/material/efectos/venablo)
#   BUCLE=1: no saca fotos; salen otra vez cada 1,2 s (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TL := preload("res://scripts/fx/lanza_onda.gd")
const CIELO := Vector2(0, 0)
const FRENTE := Vector2(0, 130)
const MANO := Vector2(-150, 118)
const TIEMPOS := [0.08, 0.17, 0.26, 0.32, 0.4, 0.5, 0.62]


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(-50, -25)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_onda.call_deferred()


func _lanzar(n: int) -> void:
	_TL.crear(self, CIELO + Vector2(0, -170), CIELO + Vector2(0, -11), n * 2 + 1)
	_TL.crear(self, MANO, FRENTE + Vector2(0, -11), n * 2 + 2)


func _hoja_lanza(fotos: Array, mundo: Rect2, nombre: String, dir: String) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	var recs: Array = []
	for img in fotos:
		var s: Vector2 = Vector2((img as Image).get_size())
		var esc: float = cam.zoom.x * s.x / vista.x
		var desde: Vector2 = s * 0.5 + (mundo.position - cam.position) * esc
		var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)))
		r.convert(Image.FORMAT_RGBA8)
		recs.append(r)
	var w: int = (recs[0] as Image).get_width()
	var h: int = (recs[0] as Image).get_height()
	var hoja := Image.create(w * recs.size(), h, false, Image.FORMAT_RGBA8)
	for i in recs.size():
		hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i(i * w, 0))
	hoja.save_png(dir + "/" + nombre)
	print("LAMINA: ", dir + "/" + nombre)


func _correr_onda() -> void:
	_muneco(MANO + Vector2(-8, 14), Vector2.RIGHT)
	_slime(CIELO)
	_slime(FRENTE)
	_rotulo("Del cielo", CIELO + Vector2(-20, 16))
	_rotulo("Desde el frente", FRENTE + Vector2(-30, 16))
	await get_tree().create_timer(0.6).timeout
	if OS.get_environment("BUCLE") == "1":
		var n := 0
		while is_inside_tree():
			_lanzar(n)
			n += 1
			await get_tree().create_timer(1.2).timeout
		return
	_lanzar(0)
	var fotos: Array = await _fotos(TIEMPOS, Time.get_ticks_msec())
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/venablo")
	DirAccess.make_dir_recursive_absolute(dir)
	_hoja_lanza(fotos, Rect2(CIELO + Vector2(-40, -190), Vector2(80, 214)), "lanza_onda_cielo.png", dir)
	_hoja_lanza(fotos, Rect2(FRENTE + Vector2(-170, -45), Vector2(200, 70)), "lanza_onda_frente.png", dir)
	get_tree().quit(0)
