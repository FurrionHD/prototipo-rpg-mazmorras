# ============================================================
#  pisos_abiertos.gd  (sin class_name: preload)
#  HASTA QUE PISO LLEGA EL JUEGO (04/12, la beta: hasta el 12). Lo que hay debajo aun no esta listo. Al subir ULTIMO se abren.
#  Lo frena la SALA (Net.pisos._conceder_piso y _pedir_volver); la escalera, ademas, lo dice (ui/aviso_pisos.gd).
# ============================================================
extends RefCounted

const ULTIMO := 12


static func cerrado(piso: int) -> bool:
	return piso > ULTIMO and piso != Game.reloj_pisos.PISO_ARENA


# El cartel de la escalera. Una sola vez aunque se pulse la tecla sin parar.
static func avisar() -> void:
	var arbol: SceneTree = Game.get_tree()
	if arbol.get_first_node_in_group("aviso_pisos") != null:
		return
	arbol.current_scene.add_child(preload("res://scripts/ui/aviso_pisos.gd").new())
