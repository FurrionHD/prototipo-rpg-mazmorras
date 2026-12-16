# HERRAMIENTA. No forma parte del juego. CON VENTANA (fuera de pantalla: tools/fuera_de_pantalla.py):
#
#   python tools/fuera_de_pantalla.py 120 salida.log --path . --resolution 1280x720 res://tools/capturas_textos_taller.tscn
#
# Fotos para repasar textos (16/12): flechas y virotes del carpintero, la bolsa, la ficha del personaje y un arbol.
# En material/textos_taller.
extends Node

const CARPETA := "res://material/textos_taller"
const PartidaDePrueba = preload("res://tools/visores/partida_de_prueba.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	var town: Node = load("res://scenes/levels/town.tscn").instantiate()
	add_child(town)
	for i in 10:
		await get_tree().process_frame
	PartidaDePrueba.llenar()
	for par in [["lingote_cobre", {0: 3, 1: 2, 2: 1}], ["lingote_hierro", {1: 2, 3: 1}], ["flecha_cobre", {1: 14}]]:
		var md: MaterialData = load("res://resources/materials/%s.tres" % par[0])
		for cal in par[1]:
			Game.baul.anadir_de(md, cal, par[1][cal])
			Game.bolsa.anadir_de(md, cal, par[1][cal])
		var tab: MaterialData = Game.materiales_taller.tablon_para_municion(md)
		if tab != null:
			Game.baul.anadir_de(tab, 1, 4)
	var carp: Node = get_tree().get_first_node_in_group("carpinteria_menu")
	if carp != null:
		carp.abrir()
		await _esperar()
		carp._on_tab(2)
		await _foto("1_flechas")
		carp._on_tab(3)
		await _foto("2_virotes_sin_tener")
		carp._cerrar()
		await _esperar()
	var inv: Node = get_tree().get_first_node_in_group("menu_inventario")
	if inv != null:
		inv._toggle()
		inv._on_tab(3)
		await _foto("3_bolsa_materiales")
		inv._toggle()
		await _esperar()
	var per: Node = get_tree().get_first_node_in_group("menu_personaje")
	per._toggle()
	await _esperar()
	per._on_seccion(per.SEC_FICHA)
	await _foto("4_ficha")
	# clic de verdad en la pestaña YA elegida, y el raton se queda encima: ni se quita ni se mueve el texto
	var tab: Button = per._tab_buttons[0]
	var mov := InputEventMouseMotion.new()
	mov.position = tab.get_global_rect().get_center()
	mov.global_position = mov.position
	get_viewport().push_input(mov, true)
	for pulsado in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pulsado
		ev.position = mov.position
		ev.global_position = mov.position
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	print("[capturas] sigue elegida tras el clic: ", "SI" if tab.button_pressed else "NO", " · encima: ", tab.is_hovered())
	await _foto("4b_ficha_clic")
	per.paginas_pj._pagina_a(1)
	await _foto("5_basicas")
	per._on_seccion(per.SEC_ARMAS)
	await _foto("6_armas")
	per._on_seccion(per.SEC_ARMADURA)
	await _foto("7_armadura")
	per._toggle()
	await _esperar()
	var maestro: Node = get_tree().get_first_node_in_group("maestro_menu")
	if maestro != null:
		maestro.abrir()
		await _foto("8_maestro")
	print("[capturas] en ", CARPETA)
	get_tree().quit()


func _esperar() -> void:
	for k in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _foto(nombre: String) -> void:
	await _esperar()
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [CARPETA, nombre]))
