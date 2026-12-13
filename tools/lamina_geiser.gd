# HERRAMIENTA (CON VENTANA). La lamina del GEISER de Mar de brasas (11/12, scripts/fx/geiser_lava.gd) para su visto bueno, con
# MUÑECOS DE VERDAD: las tres versiones (Columna, Chorros, Estallido) bajo un slime, una fila de fotos por version.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_geiser.tscn   (sale en <proyecto>/material/efectos/mar_de_brasas)
#   BUCLE=1: no saca fotos; salen otra vez cada 1,4 s (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TGeiser := preload("res://scripts/fx/geiser_lava.gd")
const NOMBRES := ["1 Columna", "2 Chorros", "3 Estallido"]
const TIEMPOS := [0.12, 0.22, 0.32, 0.45, 0.6, 0.75]
const SEP := 90.0


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.5, 2.5)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_geiser.call_deferred()


func _pies(v: int) -> Vector2:
	return Vector2((v - 1) * SEP, 10.0)


func _lanzar(n: int) -> void:
	for v in range(1, 4):
		_TGeiser.crear(self, _pies(v), n * 10 + v, v)


func _correr_geiser() -> void:
	_muneco(Vector2(-SEP * 1.6, 10.0), Vector2.RIGHT)
	for v in range(1, 4):
		_slime(_pies(v))
		_rotulo(NOMBRES[v - 1], _pies(v) + Vector2(-22, 16))
	await get_tree().create_timer(0.6).timeout
	if OS.get_environment("BUCLE") == "1":
		var n := 0
		while is_inside_tree():
			_lanzar(n)
			n += 1
			await get_tree().create_timer(1.4).timeout
		return
	# Una fila por version: cada foto, el trozo de su columna en ese momento (las tres van a la vez).
	_lanzar(0)
	var fotos: Array = await _fotos(TIEMPOS, Time.get_ticks_msec())
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	var recs: Array = []
	for v in range(1, 4):
		for img in fotos:
			var s: Vector2 = Vector2((img as Image).get_size())
			var esc: float = cam.zoom.x * s.x / vista.x
			var mundo := Rect2(_pies(v) + Vector2(-40, -80), Vector2(80, 108))
			var desde: Vector2 = s * 0.5 + (mundo.position - cam.position) * esc
			var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)))
			r.convert(Image.FORMAT_RGBA8)
			recs.append(r)
	var w: int = (recs[0] as Image).get_width()
	var h: int = (recs[0] as Image).get_height()
	var cols: int = TIEMPOS.size()
	var hoja := Image.create(w * cols, h * 3, false, Image.FORMAT_RGBA8)
	for i in recs.size():
		hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/mar_de_brasas")
	DirAccess.make_dir_recursive_absolute(dir)
	hoja.save_png(dir + "/geiser_versiones.png")
	print("LAMINA: ", dir + "/geiser_versiones.png")
	get_tree().quit(0)
