# HERRAMIENTA (CON VENTANA): LAMINA DE LAS PLANTAS EN SUS GRIETAS (08/12, el jefe: "las plantas pueden salir de grietas
# en el suelo de piedra, no siempre en las zonas de hierba como los arboles"). Una sala de la cueva de verdad con las
# nueve de tools/arte_plantas_ideas.py en tres filas (T1, T2, T3), con su nombre y un muñeco para el tamaño.
#   py -3.14 tools/arte_plantas_ideas.py
#   godot --path . res://tools/lamina_plantas.tscn [-- t2]   (sale en <proyecto>/material/recolectables)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 26
const ALTO := 18
const RUTA := "res://material/recolectables/cand/plantas/%s_%s.png"
const PLANTAS := [["hierba_palida", "hierba palida"], ["raiz_amarga", "raiz amarga"], ["sanguinaria", "sanguinaria"],
	["moho_simas", "moho de simas"], ["raiz_umbria", "raiz umbria"], ["liquen_abisal", "liquen abisal"],
	["musgo_ciego", "musgo ciego"], ["zarza_retorcida", "zarza retorcida"], ["flor_de_sima", "flor de sima"]]


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < 3 or c.x < 3 or c.x >= ANCHO - 3 or c.y >= ALTO - 2


func _correr() -> void:
	var t2: bool = OS.get_cmdline_user_args().has("t2")
	var tramo: String = "cueva" if t2 else "roca"
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, tramo)
	for i in PLANTAS.size():
		var pies := Vector2((6.5 + (i % 3) * 5.0) * C.CEL, (6.0 + (i / 3) * 3.6) * C.CEL)
		var s := C.dibujo(self, RUTA % [tramo, PLANTAS[i][0]], pies, false, 10.0)
		s.z_index = int(pies.y)
		C.rotulo(self, PLANTAS[i][1], pies + Vector2(0.0, 12.0))
	C.muneco(self, Vector2(20.5 * C.CEL, 8.0 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL, [Vector2(12.0, 9.5) * C.CEL], salida,
		"lamina_plantas_t2" if t2 else "lamina_plantas_t1")
	get_tree().quit(0)
