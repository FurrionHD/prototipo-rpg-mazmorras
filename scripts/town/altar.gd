extends Node2D

# Altar: presionar F abre el MENU del altar (altar_menu.gd): consolidar estado (con antes→después) y, si procede,
# SUBIR DE NIVEL. CURAR ya no es del menu (18/12): lo hace la onda al acercarse (net/red/altar_onda_sala.gd).

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("altar")   # (18/12) donde sale la onda que cura (altar_onda.gd)
	preload("res://scripts/town/runas_altar.gd").poner.call_deferred(get_parent())   # (18/12) el circulo tallado de la subida


# Lo que dice el boton flotante del HUD al tenerlo a mano (ver player.texto_interaccion).
func texto_interaccion() -> String:
	return "Usar el altar"


func interact_with_player() -> void:
	var menu: Node = get_tree().get_first_node_in_group("altar_menu")
	if menu != null and menu.has_method("abrir"):
		menu.abrir()
	else:
		push_warning("[altar] no hay menu del altar")   # (18/12) la cura ya no es de aqui: la hace la onda de la sala
