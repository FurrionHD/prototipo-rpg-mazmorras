# HERRAMIENTA (CON VENTANA): LAMINA DE MENAS (08/12, el jefe: "cobre normal, veteado y profundo, que no sea solo cambiar
# el color"; "los quiero ver en paredes verticales y diagonales"). Una sala de la cueva con pared arriba, a la izquierda, a
# la derecha y una DIAGONAL en escalera arriba a la derecha; en cada una salen las menas de tools/arte_menas_ideas.py,
# y en medio las sueltas en el suelo, con dos muñecos.
#   py -3.14 tools/arte_menas_ideas.py
#   godot --path . res://tools/lamina_menas.tscn   (sale en <proyecto>/material/recolectables)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 34
const ALTO := 22
const RUTA := "res://material/recolectables/cand/menas/%s.png"
const FORMAS := ["normal", "veteado", "profundo"]


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < 3 or c.x < 3 or c.x >= 31 or c.y >= 21 or c.x > c.y + 18


# los nombres de verdad de cada subtipo (resources/materials)
const NOMBRES := {"cobre": {"normal": "cobre", "veteado": "cobre veteado", "profundo": "cobre profundo"},
	"hierro": {"normal": "hierro", "veteado": "hierro templado", "profundo": "hierro negro"}}
const NORMALES := {"arriba": Vector2(0, 1), "izq": Vector2(1, 0), "der": Vector2(-1, 0), "diag": Vector2(-1, 1)}


# Las de pared se pegan donde corta de verdad el contorno de la roca suave (buscado desde el suelo hacia la pared).
func _pieza(metal: String, forma: String, sitio: String, pos: Vector2, rot_abajo: Vector2) -> void:
	if NORMALES.has(sitio):
		var n: Vector2 = (NORMALES[sitio] as Vector2).normalized()
		pos = C.borde(pos + n * 48.0, n)
	C.dibujo(self, RUTA % ("%s_%s_%s" % [metal, forma, sitio]), pos, true)
	C.rotulo(self, NOMBRES[metal][forma], pos + rot_abajo)


# Un metal por pasada, en la pared y el suelo de SU tramo (como en arte_menas_ideas.TRAMO_DE_METAL): sin nada, el cobre
# en la roca de los pisos 1-6; con "-- t2", el hierro en la cueva azul de los 7+.
func _correr() -> void:
	var t2: bool = OS.get_cmdline_user_args().has("t2")
	var metal: String = "hierro" if t2 else "cobre"
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, "cueva" if t2 else "roca")
	for k in FORMAS.size():
		var forma: String = FORMAS[k]
		_pieza(metal, forma, "arriba", Vector2((6.0 + k * 4.0) * C.CEL, 3.0 * C.CEL), Vector2(0.0, 30.0))
		_pieza(metal, forma, "izq", Vector2(3.0 * C.CEL, (7.0 + k * 4.0) * C.CEL), Vector2(60.0, -6.0))
		_pieza(metal, forma, "diag", Vector2((5 + k * 3 + 19) * C.CEL, (5 + k * 3) * C.CEL), Vector2(-56.0, 18.0))
		_pieza(metal, forma, "der", Vector2(31.0 * C.CEL, (14.0 + k * 2.5) * C.CEL), Vector2(-60.0, -6.0))
		_pieza(metal, forma, "suelo", Vector2((10.0 + k * 4.0) * C.CEL, 14.0 * C.CEL), Vector2(0.0, 24.0))
	C.muneco(self, Vector2(8.0 * C.CEL, 7.5 * C.CEL))
	C.muneco(self, Vector2(22.0 * C.CEL, 15.0 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL,
		[Vector2(11.0, 7.0) * C.CEL, Vector2(25.0, 10.0) * C.CEL, Vector2(14.0, 13.0) * C.CEL], salida,
		"lamina_menas_t2" if t2 else "lamina_menas_t1")
	get_tree().quit(0)
