# HERRAMIENTA (CON VENTANA). La lamina de la VORAGINE DE SOMBRA (11/12) con MUÑECOS DE VERDAD: el remolino (con el giro
# arreglado: ya no se desenrosca en cada tiron) y DOS POZOS: los slimes se van al centro con los tirones y salen por el pozo
# de salida.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_voragine.tscn   (sale en <proyecto>/material/efectos/voragine)
#   BUCLE=1: no saca fotos; se repite (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const TIEMPOS := [0.3, 0.6, 0.9, 1.2, 1.5, 1.9]
const RADIO := 70.0
const ENTRADA := Vector2(-20, 10)
const SALIDA := Vector2(150, 10)
const SITIOS := [Vector2(-40, -20), Vector2(25, 15), Vector2(-15, 45)]
const PERIODO := 3.4

var _slimes: Array = []


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(1.9, 1.9)
	cam.position = Vector2(40, 0)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	if OS.get_environment("BUCLE") == "1":
		get_window().size = Vector2i(640, 400)
	_correr.call_deferred()


func _una(n: int) -> void:
	for k in _slimes.size():
		(_slimes[k] as Node2D).global_position = ENTRADA + SITIOS[k] - Vector2(0, 8)
	MagiaMayor.area(self, CombatFormas.circulo(ENTRADA, RADIO), MagiaMayor.Modo.VORAGINE, n * 7 + 1, 0.0)
	MagiaMayor.area(self, CombatFormas.circulo(SALIDA, RADIO), MagiaMayor.Modo.VORAGINE, n * 7 + 2, 0.15)
	# Los tirones: van al centro (como pedir_atraccion) y, al acabar, salen por el otro pozo.
	await get_tree().create_timer(0.75).timeout
	for k in _slimes.size():
		var s: Node2D = _slimes[k]
		var hacia: Vector2 = ENTRADA + (SITIOS[k] as Vector2).normalized() * 14.0 - Vector2(0, 8)
		create_tween().tween_property(s, "global_position", hacia, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(0.3).timeout
	for k in _slimes.size():
		var hueco: Vector2 = Vector2.ZERO if k == 0 else Vector2.from_angle(float(k) * 2.4) * 22.0 * sqrt(float(k))
		(_slimes[k] as Node2D).global_position = SALIDA + hueco - Vector2(0, 8)


func _correr() -> void:
	_muneco(Vector2(-150, 10), Vector2.RIGHT)
	for p in SITIOS:
		_slimes.append(_slime(ENTRADA + p))
	_rotulo("entrada", ENTRADA + Vector2(-20, 72))
	_rotulo("salida", SALIDA + Vector2(-18, 72))
	await get_tree().create_timer(0.6).timeout
	if OS.get_environment("BUCLE") == "1":
		var n := 0
		while is_inside_tree():
			_una(n)
			n += 1
			await get_tree().create_timer(PERIODO).timeout
		return
	_una(0)
	var fotos: Array = await _fotos(TIEMPOS, Time.get_ticks_msec())
	var w: int = (fotos[0] as Image).get_width()
	var h: int = (fotos[0] as Image).get_height()
	var hoja := Image.create(w * 3, h * 2, false, Image.FORMAT_RGBA8)
	for i in fotos.size():
		var img: Image = fotos[i]
		img.convert(Image.FORMAT_RGBA8)
		hoja.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % 3) * w, (i / 3) * h))
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/voragine")
	DirAccess.make_dir_recursive_absolute(dir)
	hoja.save_png(dir + "/voragine_dos_pozos.png")
	print("LAMINA: ", dir + "/voragine_dos_pozos.png")
	get_tree().quit(0)
