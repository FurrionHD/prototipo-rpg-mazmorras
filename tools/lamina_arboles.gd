# HERRAMIENTA (CON VENTANA): LAMINA DE ARBOLES (08/12, el jefe: "cada tipo de arbol es un tipo"; "que salgan donde el
# suelo tenga tierra y hierba, a no ser el petrificado"). Las nueve maderas de tools/arte_arboles_ideas.py en la cueva de
# verdad, cada una sobre su parche de tierra (el petrificado, en la piedra), por tiers, con muñecos al lado.
#   py -3.14 tools/arte_arboles_ideas.py
#   godot --path . res://tools/lamina_arboles.tscn   (sale en <proyecto>/material/recolectables)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 34
const ALTO := 16
const RUTA := "res://material/recolectables/cand/arboles/%s.png"
const FILAS := [
	["t1_comun", "t1_de_veta", "t1_anillada"],
	["t2_dura", "t2_ferrea", "t2_petrificada"],
	["t3_negra", "t3_calcinada", "t3_latente"],
]


func _ready() -> void:
	_correr.call_deferred()


func _correr() -> void:
	C.cueva(self, ANCHO, ALTO, func(c: Vector2i) -> bool: return c.y < 2)
	var parche := 0
	for f in FILAS.size():
		for i in 3:
			var n: String = FILAS[f][i]
			var pies := Vector2((3.5 + f * 10.5 + i * 3.4) * C.CEL, (8.0 + (i % 2) * 5.0) * C.CEL)
			if n != "t2_petrificada":
				C.dibujo(self, RUTA % ("parche_%d" % (parche % 3)), pies + Vector2(0.0, 8.0), true, 0.0, 1)
				parche += 1
			var s := C.dibujo(self, RUTA % n, pies, false, 4.0)
			s.z_index = int(pies.y)
			C.rotulo(self, n.replace("_", " "), pies + Vector2(0.0, 14.0))
	C.muneco(self, Vector2(6.8 * C.CEL, 9.5 * C.CEL))
	C.muneco(self, Vector2(20.0 * C.CEL, 12.0 * C.CEL))
	C.muneco(self, Vector2(27.8 * C.CEL, 9.5 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL,
		[Vector2(7.0, 8.5) * C.CEL, Vector2(17.5, 8.5) * C.CEL, Vector2(28.0, 8.5) * C.CEL], salida, "lamina_arboles")
	get_tree().quit(0)
