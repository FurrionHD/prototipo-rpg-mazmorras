# HERRAMIENTA. No forma parte del juego. CON VENTANA:
#
#   godot --path . res://tools/captura_maestro_requisitos.tscn
#
# EL INDICADOR DE LO QUE PIDE EN LA OTRA MANO (27/11, el jefe: "lo quiero ver en el juego"): la pestaña de Tecnicas del
# MAESTRO de verdad, con el icono delante del nombre y, en la ficha, la frase y el aviso si con lo que lleva no le sale.
# Escritorio, carpeta maestro_requisitos.
extends Node

const CARPETA := "C:/Users/dasui/Desktop/maestro_requisitos"

# arma, lo que lleva en la otra mano (o ""), la tecnica que se mira
const CASOS := [
	["espada_larga", "res://resources/shields/escudo_pequeno.tres", "guardia_rota.tres"],
	["espada_larga", "res://resources/shields/escudo_normal.tres", "voz_de_mando.tres"],
	["estoque", "res://resources/shields/escudo_pequeno.tres", "en_guardia.tres"],
	["estoque", "", "avance_cubierto.tres"],
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var town: Node = load("res://scenes/levels/town.tscn").instantiate()
	add_child(town)
	for i in 10:
		await get_tree().process_frame
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if ref is SaveData:
		Game.partidas.importar_partida(ref)
		Game.party.clear()
		for i in mini(4, Game.plantilla.size()):
			Game.party.append(Game.plantilla[i])
		Game.lider_idx = 0
	var pj: PersonajeData = Game.grupo.lider()
	Game.money = 30000
	var menu: Node = get_tree().get_first_node_in_group("maestro_menu")
	for k in CASOS.size():
		var c: Array = CASOS[k]
		pj.equipped_main = Game.objetos.crear_item(load("res://resources/weapons/%s.tres" % c[0]), 1, 0, {})
		pj.equipped_off = Game.objetos.crear_item(load(c[1]), 1, 0, {}) if c[1] != "" else null
		menu.abrir("maestro")
		await _esperar()
		menu._on_tab(menu.TAB_TECNICAS)
		var plantillas: Array = menu._plantillas()
		for i in plantillas.size():
			if String(plantillas[i].resource_path).get_file() == c[0] + ".tres":
				menu._pick_arma(i)
		await _esperar()
		var tecnicas: Array = menu._tecnicas()
		for i in tecnicas.size():
			if String(tecnicas[i].resource_path).get_file() == c[2]:
				menu._pick(i)
		await _esperar()
		get_viewport().get_texture().get_image().save_png("%s/%d_%s_%s.png" % [CARPETA, k, c[0], c[2].get_basename()])
		menu._cerrar()
		await _esperar()
	print("CAPTURAS EN ", CARPETA)
	get_tree().quit()


func _esperar() -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
