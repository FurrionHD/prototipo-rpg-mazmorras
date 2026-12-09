# HERRAMIENTA (CON VENTANA): LAMINA DE LAS RUINAS (09/12, fase 0 de las ZONAS SECRETAS; tools/arte_ruinas_ideas.py).
# Una sala de la cueva de VERDAD (roca suave) con su pared de la derecha ABIERTA (donde estaba el tapon) y, detras, el
# pasillo inicial y la sala de las ruinas de la version pedida, con columnas, escombros y un muñeco a cada lado.
#   py -3.14 tools/arte_ruinas_ideas.py
#   godot --path . res://tools/lamina_ruinas.tscn -- A|B|C   (sale en <proyecto>/material/mazmorra/ruinas)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 38
const ALTO := 14
const RUINA := Vector2i(18, 2)   # donde cae la esquina de arriba a la izquierda del dibujo de las ruinas
const RUTA := "res://material/mazmorra/ruinas/%s.png"


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	if c.x >= RUINA.x:
		return true                      # debajo de las ruinas, roca (lo de fuera de sus muros se ve como cueva)
	var pasillo: bool = c.y >= RUINA.y + 4 and c.y <= RUINA.y + 6
	return c.y < 3 or c.x < 3 or c.y >= ALTO - 2 or (c.x >= 15 and not pasillo)


func _correr() -> void:
	var v: String = "A"
	for a in OS.get_cmdline_user_args():
		if a in ["A", "B", "C"]:
			v = a
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, "roca")
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(RUTA % ("ruina_" + v))))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(C.ARTE, C.ARTE)
	s.position = Vector2(RUINA) * C.CEL
	s.z_index = 3
	add_child(s)
	_cosa("columna_%s_entera" % v, Vector2(27.0, 5.6))
	_cosa("columna_%s_entera" % v, Vector2(34.0, 5.6))
	_cosa("columna_%s_rota" % v, Vector2(27.0, 9.6))
	_cosa("columna_%s_entera" % v, Vector2(34.0, 9.6))
	_cosa("escombros_%s" % v, Vector2(30.5, 10.4))
	_cosa("escombros_%s" % v, Vector2(21.0, 8.6))
	C.muneco(self, Vector2(9.0, 8.0) * C.CEL)
	C.muneco(self, Vector2(30.5, 7.6) * C.CEL)
	C.rotulo(self, "ruinas %s" % v, Vector2(30.5, 2.3) * C.CEL)
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/ruinas")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL, [Vector2(30.0, 7.0) * C.CEL, Vector2(17.0, 7.5) * C.CEL], salida,
		"lamina_ruinas_" + v)
	get_tree().quit(0)


func _cosa(nombre: String, celda: Vector2) -> void:
	var pies: Vector2 = celda * C.CEL
	var sp := C.dibujo(self, RUTA % nombre, pies, false, 1.0)
	sp.z_index = int(pies.y)
