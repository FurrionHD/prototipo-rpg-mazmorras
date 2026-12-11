# HERRAMIENTA (CON VENTANA). La lamina de los DIBUJOS DE LOS MANTOS (11/12): una fila por elemento (fuego, rayo, agua) con
# MUÑECOS DE VERDAD: 1) el ESCUDO DEL ELEMENTO puesto (la burbuja de escudo_agua.gd con su color) y 2-3) el ESTALLIDO AL
# ACABARSE en sus dos versiones (scripts/fx/manto_estalla.gd), con tres slimes alrededor.
#   godot --path . --position -3000,0 res://tools/lamina_mantos.tscn   (sale en <proyecto>/material/efectos/mantos)
#   BUCLE=1: sin fotos; los estallidos salen cada 1,3 s (ventana pequeña en una esquina). Cerrar la ventana para acabar.
extends "res://tools/lamina_suelos_magia.gd"

const _TEst := preload("res://scripts/fx/manto_estalla.gd")
const SEP := 150.0
const FILA := 130.0
const OBJ := [Vector2(-42, 8), Vector2(40, -6), Vector2(10, 22)]
const ELEMS := [Elementos.Elemento.FUEGO, Elementos.Elemento.RAYO, Elementos.Elemento.AGUA]
const NOMBRES := ["brasas", "centellas", "marea"]
const VERS := [["1 Anillo de fuego", "2 Llamarada"], ["1 Descarga", "2 Aro de rayo"], ["1 Ola", "2 Geiser"]]
const TIEMPOS := [0.08, 0.18, 0.3, 0.45, 0.6, 0.75]


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.0, 2.0)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_mantos.call_deferred()


func _centro(f: int, col: int) -> Vector2:
	return Vector2(col * SEP, f * FILA)


func _lanzar(f: int, n: int) -> void:
	for v in range(1, 3):
		_TEst.crear(self, _centro(f, v), ELEMS[f], v, OBJ, n * 5 + v)


func _correr_mantos() -> void:
	for f in 3:
		# 1) el escudo puesto: un combatiente de mentira con su escudo y su marca de elemento
		var m: Node2D = _muneco(_centro(f, 0), Vector2.DOWN)
		var c := Combatant.new("Manto " + NOMBRES[f], 1, Abilities.new(), 1.0, 0.0, 0.0, 0.0)
		c.max_hp = 100.0
		c.current_hp = 100.0
		c.runa_escudo_agua = 30.0
		c.runa_escudo_max = 30.0
		c.set_meta(&"escudo_manto", {"elem": ELEMS[f], "estado": -1})
		EscudoAgua.poner(m, c, Rect2(_centro(f, 0) + Vector2(-12, -44), Vector2(24, 46)))
		_rotulo(NOMBRES[f] + ": escudo", _centro(f, 0) + Vector2(-30, 30))
		# 2-3) el portador y los slimes de las dos versiones del estallido
		for v in range(1, 3):
			_muneco(_centro(f, v), Vector2.DOWN)
			for o in OBJ:
				_slime(_centro(f, v) + o)
			_rotulo(VERS[f][v - 1], _centro(f, v) + Vector2(-30, 34))
	await get_tree().create_timer(0.8).timeout
	var cam: Camera2D = get_viewport().get_camera_2d()
	if OS.get_environment("BUCLE") == "1":
		cam.zoom = Vector2(1.4, 1.4)
		cam.position = Vector2(SEP, FILA - 10)
		var n := 0
		while is_inside_tree():
			for f in 3:
				_lanzar(f, n)
			n += 1
			await get_tree().create_timer(1.3).timeout
		return
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/mantos")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in 3:
		cam.position = Vector2(SEP, f * FILA - 10)
		await get_tree().create_timer(0.3).timeout
		_lanzar(f, 0)
		var fotos: Array = await _fotos(TIEMPOS, Time.get_ticks_msec())
		var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
		var recs: Array = []
		for col in 3:
			for img in fotos:
				var s: Vector2 = Vector2((img as Image).get_size())
				var esc: float = cam.zoom.x * s.x / vista.x
				var mundo := Rect2(_centro(f, col) + Vector2(-70, -70), Vector2(140, 110))
				var desde: Vector2 = s * 0.5 + (mundo.position - cam.position) * esc
				var r: Image = (img as Image).get_region(Rect2i(Vector2i(desde), Vector2i(mundo.size * esc)))
				r.convert(Image.FORMAT_RGBA8)
				recs.append(r)
		var w: int = (recs[0] as Image).get_width()
		var h: int = (recs[0] as Image).get_height()
		var hoja := Image.create(w * TIEMPOS.size(), h * 3, false, Image.FORMAT_RGBA8)
		for i in recs.size():
			hoja.blit_rect(recs[i], Rect2i(0, 0, w, h), Vector2i((i % TIEMPOS.size()) * w, (i / TIEMPOS.size()) * h))
		hoja.save_png(dir + "/manto_" + NOMBRES[f] + ".png")
		print("LAMINA: ", dir + "/manto_" + NOMBRES[f] + ".png")
		await get_tree().create_timer(0.9).timeout
	get_tree().quit(0)
