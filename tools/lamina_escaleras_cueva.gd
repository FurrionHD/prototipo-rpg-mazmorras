# HERRAMIENTA (CON VENTANA): LAMINA DE LAS ESCALERAS TALLADAS EN LA ROCA (08/12, el jefe: "las escaleras, como dijimos":
# esculpidas en la pared de la cueva, en cualquier pared, cada una con su dibujo, y la subida al pueblo). Una sala de la cueva
# de verdad (roca suave) con las tres (bajar, subir, pueblo) en cada pared: arriba, izquierda, derecha y abajo, pegadas
# donde corta el contorno, y muñecos al lado para ver el tamaño.
#   py -3.14 tools/arte_escaleras_ideas.py
#   godot --path . res://tools/lamina_escaleras_cueva.tscn [-- t2]   (sale en <proyecto>/material/mazmorra/escaleras)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 40
const ALTO := 28
const RUTA := "res://material/recolectables/cand/escaleras/%s.png"
const TIPOS := ["bajar", "subir", "pueblo"]
const _TLuz := preload("res://scripts/world/piso/luz_de_fuera.gd")
# la hora de fuera en cada pared, para ver la luz del pueblo en las cuatro (segundo del ciclo de CicloDia)
const HORAS := {"arriba": ["dia", 800.0], "izq": ["atardecer", 1640.0], "der": ["noche", 2100.0], "abajo": ["amanecer", 70.0]}
# hacia el SUELO desde cada pared (por donde asoma la boca)
const NORMAL := {"arriba": Vector2(0, 1), "izq": Vector2(1, 0), "der": Vector2(-1, 0), "abajo": Vector2(0, -1)}


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < 4 or c.x < 4 or c.x >= ANCHO - 4 or c.y >= ALTO - 4


func _pieza(tramo: String, tipo: String, lado: String, cerca: Vector2) -> void:
	var n: Vector2 = NORMAL[lado]
	var boca: Vector2 = C.borde(cerca + n * 64.0, n)
	C.dibujo(self, RUTA % ("%s_%s_%s" % [tramo, tipo, lado]), boca, true, 0.0, 3)
	var texto: String = tipo
	if tipo == "pueblo":   # su luz, teñida con una hora distinta en cada pared (scripts/world/piso/luz_de_fuera.gd)
		var hora: Array = HORAS[lado]
		var l := C.dibujo(self, RUTA % ("%s_%s_%s_luz" % [tramo, tipo, lado]), boca, true, 0.0, 4)
		l.modulate = _TLuz.color(float(hora[1]))
		texto = "pueblo (%s)" % hora[0]
	C.rotulo(self, texto, boca + n * 54.0)


func _correr() -> void:
	var t2: bool = OS.get_cmdline_user_args().has("t2")
	var tramo: String = "cueva" if t2 else "roca"
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, tramo)
	for k in TIPOS.size():
		var tipo: String = TIPOS[k]
		_pieza(tramo, tipo, "arriba", Vector2((10.0 + k * 10.0) * C.CEL, 4.0 * C.CEL))
		_pieza(tramo, tipo, "abajo", Vector2((10.0 + k * 10.0) * C.CEL, (ALTO - 4) * C.CEL))
		_pieza(tramo, tipo, "izq", Vector2(4.0 * C.CEL, (8.0 + k * 6.0) * C.CEL))
		_pieza(tramo, tipo, "der", Vector2((ANCHO - 4) * C.CEL, (8.0 + k * 6.0) * C.CEL))
	C.muneco(self, Vector2(12.0 * C.CEL, 7.0 * C.CEL))
	C.muneco(self, Vector2(7.0 * C.CEL, 15.0 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/escaleras")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL,
		[Vector2(15.0, 7.0) * C.CEL, Vector2(8.0, 14.0) * C.CEL, Vector2(32.0, 14.0) * C.CEL, Vector2(20.0, 21.0) * C.CEL],
		salida, "escaleras_t2" if t2 else "escaleras_t1")
	get_tree().quit(0)
