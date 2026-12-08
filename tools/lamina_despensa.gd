# HERRAMIENTA (CON VENTANA): LAMINA DE LA DESPENSA (08/12, los silvestres y la sal con dibujo nuevo). Una sala de la cueva
# de verdad con los cinco de tools/arte_despensa_ideas.py: los que salen AL PIE DEL MURO (seta, sal, azufre) contra la
# pared de arriba y los del suelo (puerro, tuberculo) en medio, con su nombre y un muñeco para el tamaño.
#   py -3.14 tools/arte_despensa_ideas.py
#   godot --path . res://tools/lamina_despensa.tscn [-- t2]   (sale en <proyecto>/material/recolectables)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 24
const ALTO := 14
const RUTA := "res://material/recolectables/cand/despensa/%s_%s.png"
const MURO := [["seta_simas", "seta de las simas"], ["piedra_sal", "piedra de sal"], ["hongo_azufre", "hongo de azufre"]]
const SUELO := [["puerro_gruta", "puerro de gruta"], ["tuberculo_palido", "tuberculo palido"]]


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < 3 or c.x < 3 or c.x >= ANCHO - 3 or c.y >= ALTO - 2


func _correr() -> void:
	var t2: bool = OS.get_cmdline_user_args().has("t2")
	var tramo: String = "cueva" if t2 else "roca"
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, tramo)
	for i in MURO.size():   # la seta al pie del muro; la sal y el azufre, con su bulto metido en la pared
		_poner(tramo, MURO[i], Vector2((6.0 + i * 5.5) * C.CEL, (3.7 if i == 0 else 3.3) * C.CEL))
	for i in SUELO.size():
		_poner(tramo, SUELO[i], Vector2((8.5 + i * 6.0) * C.CEL, 8.4 * C.CEL))
	C.muneco(self, Vector2(19.0 * C.CEL, 8.4 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL, [Vector2(12.0, 6.5) * C.CEL], salida,
		"lamina_despensa_t2" if t2 else "lamina_despensa_t1")
	get_tree().quit(0)


func _poner(tramo: String, cosa: Array, pies: Vector2) -> void:
	var s := C.dibujo(self, RUTA % [tramo, cosa[0]], pies, false, 10.0)
	s.z_index = int(pies.y)
	C.rotulo(self, cosa[1], pies + Vector2(0.0, 12.0))
