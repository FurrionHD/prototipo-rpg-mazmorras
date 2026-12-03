# HERRAMIENTA. No forma parte del juego. CON VENTANA:
#
#   godot --path . res://tools/capturas_arboles_larga.tscn
#
# LOS ARBOLES DE VERDAD DE LA ESPADA LARGA (30/11, copia de capturas_arboles_espada): una captura por habilidad en la pestaña del
# arbol del MAESTRO, con un camino ya cogido y un nodo elegido (para que se vea su ficha con el antes -> despues).
# Escritorio, carpeta arboles_espada_larga.
extends Node

const CARPETA := "C:/Users/dasui/Desktop/arboles_espada_larga"
const AB := "res://resources/abilities/%s.tres"

# habilidad -> [nodos cogidos, nodo que se mira]
const CASOS := [
	["tajo_pesado", ["todo_el_peso", "tajo_largo", "onda_del_golpe"], &"tajo_ascendente"],
	["tajo_desarmante", ["mano_temblorosa", "pared", "abrir_paso"], &"desarmado"],
	["estocada_marcial", ["hasta_el_fondo", "contra_el_que_se_cubre", "combo_del_caballero"], &"carga_conjunta"],
	["guardia_rota", ["aturdir_seguro", "escudazo_fuerte", "ahora"], &"mano_rapida_g"],
	["voto_de_guardia", ["juramento_a_todos", "firmes", "respiro_v"], &"voto_largo"],
	["voz_de_mando", ["liderazgo", "bandera", "orden_rapida"], &"orden_larga"],
	["media_espada", ["entre_las_placas", "quebrar_la_coraza"], &"mano_rapida_m"],
	["corte_en_cruz", ["cruz_cerrada", "herida_en_cruz", "inercia"], &"mano_rapida_c"],
	["guardia_del_buey", ["buey_firme", "paciencia_del_buey", "peso_del_buey"], &"buey_doble"],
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
	pj.equipped_main = Game.objetos.crear_item(load("res://resources/weapons/espada_larga.tres"), 1, 0, {})
	pj.habilidades_aprendidas = Game.saber.pool_habilidades(pj).duplicate()
	pj.level = 4
	pj.piso_hondo = 40
	Game.money = 30000
	# (24/11) un dominio distinto a cada una, para ver los cuatro colores del ritmo en el piso 40 (su tramo, 975-1000):
	# naranja (debajo), amarillo (dentro), verde (el del piso 41), gris (mas arriba)
	var dominios := {}
	for c in CASOS:
		var ruta: String = AB % c[0]
		pj.dominio[ruta] = int(dominios.get(c[0], 950))
		pj.nodos_elegidos[ruta] = c[1]

	var menu: Node = get_tree().get_first_node_in_group("maestro_menu")
	menu.abrir("maestro")
	await _esperar()
	menu._on_tab(menu.TAB_ARBOL)
	var plantillas: Array = menu._plantillas()
	for i in plantillas.size():
		if String(plantillas[i].resource_path).get_file() == "espada_larga.tres":
			menu._pick_arma(i)
	await _esperar()
	# 0) EL BASICO, con su arbol a nivel 3: las principales con el aro de oro y el rombo donde se juntan.
	pj.basico_arbol = {}
	menu._arbol_ui.fila_sel = "basico"
	menu._arbol_ui.nodo_sel = &""
	menu._rebuild()
	await _esperar()
	get_viewport().get_texture().get_image().save_png("%s/0_basico.png" % CARPETA)
	var k: int = 1
	for c in CASOS:
		menu._arbol_ui.fila_sel = AB % c[0]
		menu._arbol_ui.nodo_sel = c[2]
		menu._rebuild()
		await _esperar()
		# la lista de filas, bajada hasta abajo: la fila abierta (la ultima de las que se miran) a la vista
		for sc in menu.find_children("*", "ScrollContainer", true, false):
			(sc as ScrollContainer).scroll_vertical = 0 if (k <= 2) else 100000   # las dos primeras ya caben
		await _esperar()
		get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [CARPETA, k, c[0]])
		k += 1
	print("[capturas] en ", CARPETA)
	get_tree().quit()


func _esperar() -> void:
	for k in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
