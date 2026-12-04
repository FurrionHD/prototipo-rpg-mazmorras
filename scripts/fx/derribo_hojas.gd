# ============================================================
#  derribo_hojas.gd  (sin class_name: preload)
#  LAS TRES HOJAS DEL DERRIBO (04/12: tools/sprites_sdf/derribo.py), las mismas para todos los enemigos que se pueden derribar.
#  El que las tiene en su carpeta las lleva, sin apuntarlo en su tabla de animaciones. Las usa gestos._tick_volcadas.
# ============================================================
extends RefCounted

const ANIMS := {
	"derribar": {"hoja": "derribar", "dirs": 8, "marcos": 6, "fps": 14.0, "loop": false},
	"derribado": {"hoja": "derribado", "dirs": 8, "marcos": 6, "fps": 7.0, "loop": true},
	"levantarse": {"hoja": "levantarse", "dirs": 8, "marcos": 6, "fps": 11.0, "loop": false},
}


# La tabla de un enemigo con las del derribo, si su carpeta las trae (los parpados, 'sufijo', no tienen).
static func con(carpeta: String, tabla: Dictionary, sufijo: String = "") -> Dictionary:
	if not sufijo.is_empty() or not tabla.has("muerte") or not ResourceLoader.exists(carpeta + "derribado.png"):
		return tabla
	var t: Dictionary = tabla.duplicate()
	t.merge(ANIMS)
	return t
