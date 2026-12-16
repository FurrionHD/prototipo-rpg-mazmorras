# ============================================================
# LO ALTO DEL MUNDO, EN EL MISMO ORDEN QUE LOS PERSONAJES (16/12, playtest 0.16: "arboles, setas y personajes se pintan mal
# entre ellos, tambien en combate"). Los arboles y los objetos grandes (estalagmitas, rodales de setas, columnas) se ponian
# ENTEROS delante o detras de todos los de cerca, cada uno por su cuenta: con uno delante y otro detras fallaba, dos cosas
# juntas no se ordenaban entre ellas, y con el juego en pausa (la pelea) se quedaban con la altura que tuvieran.
# Ahora entran en el reparto de Game._ordenar_munecos: todos por la linea de su PIE, de arriba abajo, cada fotograma.
# Sin class_name: por preload.
# ============================================================
extends RefCounted

const GRUPO := &"ordena_por_pie"
const META := &"linea_pie"   # cuanto por debajo de su origen esta el pie
const PASO_Z := 2            # son un dibujo suelto: no gastan una banda de muñeco


static func apuntar(nodo: Node2D, pie: float) -> void:
	nodo.z_as_relative = false
	nodo.z_index = Game.Z_PERSONAJES
	nodo.set_meta(META, pie)
	nodo.add_to_group(GRUPO)


# Añade a 'lista' los que se ven: [linea del pie, nodo, desempate, cuanta z gasta].
static func meter(lista: Array, vp: Viewport, vista: Rect2) -> void:
	for n in vp.get_tree().get_nodes_in_group(GRUPO):
		var o := n as Node2D
		if o == null or not vista.has_point(o.global_position) or not o.is_visible_in_tree() or o.get_viewport() != vp:
			continue
		lista.append([o.global_position.y + float(o.get_meta(META)), o, o.get_instance_id(), PASO_Z])
