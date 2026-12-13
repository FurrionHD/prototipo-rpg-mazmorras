# HERRAMIENTA (CON VENTANA). La lamina de los dibujos del VENABLO DE TORMENTA (11/12, scripts/fx/venablo_rayos.gd) para su
# visto bueno, con MUÑECOS DE VERDAD: Trueno final, Lanza clavada y Chispa, tres versiones de cada uno; una hoja por efecto
# (una fila por version, una columna por momento).
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_venablo.tscn   (sale en <proyecto>/material/efectos/venablo)
#   BUCLE=1: no saca fotos; salen los nueve otra vez cada 1,6 s (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TV := preload("res://scripts/fx/venablo_rayos.gd")
const SEP := 130.0
const PEGADO := Vector2(40, 0)
const EFECTOS := [
	{"tipo": 0, "nombre": "trueno", "y": 0.0, "vers": ["1 Anillo", "2 Rayos", "3 Telaraña"],
		"tiempos": [0.05, 0.15, 0.25, 0.35, 0.5, 0.62], "caja": Rect2(-62, -96, 124, 120)},
	{"tipo": 1, "nombre": "lanza_clavada", "y": 150.0, "vers": ["1 En el suelo", "2 En el", "3 Del cielo"],
		"tiempos": [0.1, 0.3, 0.5, 0.7, 0.9, 1.1], "caja": Rect2(-36, -62, 72, 78)},
	{"tipo": 2, "nombre": "chispa", "y": 270.0, "vers": ["1 Arco", "2 Dos hilos", "3 Bola"],
		"tiempos": [0.04, 0.1, 0.18, 0.26, 0.32, 0.4], "caja": Rect2(-22, -52, 84, 68)},
]


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.5, 2.5)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_venablo.call_deferred()


func _pies(ef: Dictionary, v: int) -> Vector2:
	return Vector2((v - 1) * SEP, ef.y)


func _lanzar(ef: Dictionary, n: int) -> void:
	for v in range(1, 4):
		_TV.crear(self, _pies(ef, v), n * 10 + v, ef.tipo, v, PEGADO if ef.tipo == 2 else Vector2.ZERO)


func _correr_venablo() -> void:
	_muneco(Vector2(-SEP * 0.9, 10.0), Vector2.RIGHT)
	for ef in EFECTOS:
		for v in range(1, 4):
			_slime(_pies(ef, v))
			if ef.tipo == 2:
				_slime(_pies(ef, v) + PEGADO)
			_rotulo(ef.vers[v - 1], _pies(ef, v) + Vector2(-22, 16))
	var cam: Camera2D = get_viewport().get_camera_2d()
	await get_tree().create_timer(0.6).timeout
	if OS.get_environment("BUCLE") == "1":
		cam.zoom = Vector2(1.6, 1.6)
		cam.position = Vector2(SEP, 120.0)
		var n := 0
		while is_inside_tree():
			for ef in EFECTOS:
				_lanzar(ef, n)
			n += 1
			await get_tree().create_timer(1.6).timeout
		return
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/venablo")
	DirAccess.make_dir_recursive_absolute(dir)
	for ef in EFECTOS:
		cam.position = Vector2(SEP, ef.y - 30.0)
		await get_tree().create_timer(0.3).timeout
		_lanzar(ef, 0)
		var fotos: Array = await _fotos(ef.tiempos, Time.get_ticks_msec())
		var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
		var caja: Rect2 = ef.caja
		var recs: Array = []
		for v in range(1, 4):
			for img in fotos:
				var s: Vector2 = Vector2((img as Image).get_size())
				var esc: float = cam.zoom.x * s.x / vista.x
				var desde: Vector2 = s * 0.5 + (_pies(ef, v) + caja.position - cam.position) * esc
				var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(caja.size * esc)))
				r.convert(Image.FORMAT_RGBA8)
				recs.append(r)
		var w: int = (recs[0] as Image).get_width()
		var h: int = (recs[0] as Image).get_height()
		var cols: int = ef.tiempos.size()
		var hoja := Image.create(w * cols, h * 3, false, Image.FORMAT_RGBA8)
		for i in recs.size():
			hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
		hoja.save_png(dir + "/" + ef.nombre + "_versiones.png")
		print("LAMINA: ", dir + "/" + ef.nombre + "_versiones.png")
		await get_tree().create_timer(1.0).timeout
	get_tree().quit(0)
