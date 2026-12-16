# PRUEBA (entra en el banco; con ventana, ademas, saca fotos): EL BOTON DE ACTUAR SE VE SIEMPRE, sin bajar con la rueda (16/12, scaffold/pie_fijo.gd).
#
#   python tools/fuera_de_pantalla.py 120 pie.log --path . --resolution 1280x720 res://tools/prueba_pie_fijo.tscn -- <carpeta>
#
# Abre cada menu con ficha, con la pantalla a 1280x720 y con los textos mas largos, y mira que el pie tenga boton, que este
# ENTERO dentro de la pantalla y que no quede ningun boton de actuar dentro del scroll. Con <carpeta>, ademas, una foto de cada.
extends Node

const DAGA := "res://resources/abilities/%s.tres"
var _carpeta := ""
var _fallos := 0
var _n := 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_carpeta = args[0]
		DirAccess.make_dir_recursive_absolute(_carpeta)
	add_child(load("res://scenes/levels/town.tscn").instantiate())
	await _esperar(10)
	Game.partidas.importar_partida(ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE))
	Game.party.clear()
	for i in mini(4, Game.plantilla.size()):
		Game.party.append(Game.plantilla[i])
	Game.lider_idx = 0
	var pj: PersonajeData = Game.grupo.lider()
	pj.equipped_main = Game.objetos.crear_item(load("res://resources/weapons/daga.tres"), 1, 0, {})
	pj.equipped_off = null
	pj.level = 4
	pj.piso_hondo = 40
	Game.money = 30000
	for c in ["grimorio_brasa", "plato_caldo_puerro", "antidoto", "piedra_retorno", "cebo_gusano"]:
		Game.consumables[load("res://resources/consumables/%s.tres" % c)] = 2

	await _maestro(pj)
	await _inventario()
	await _personaje()
	await _resto()
	await _talleres()
	print("=== %s ===" % ("TODO BIEN, %d fichas" % _n if _fallos == 0 else "%d FALLOS de %d fichas" % [_fallos, _n]))
	get_tree().quit(1 if _fallos > 0 else 0)


func _menu(grupo: String) -> Node:
	return get_tree().get_first_node_in_group(grupo)


# La ficha cuyo texto mide mas: es la que empujaba el boton fuera.
func _mas_larga(menu: Node, n: int) -> int:
	var mejor := 0
	var alto := -1.0
	for i in n:
		menu._pick(i)
		await _esperar(3)
		if menu._content.get_combined_minimum_size().y > alto:
			alto = menu._content.get_combined_minimum_size().y
			mejor = i
	return mejor


func _maestro(pj: PersonajeData) -> void:
	var m: Node = _menu("maestro_menu")
	m.abrir("maestro")
	await _esperar()
	m._on_tab(m.TAB_TECNICAS)
	m._pick(await _mas_larga(m, m._tecnicas().size()))
	await _mirar(m, "maestro_tecnica_larga")
	pj.habilidades_aprendidas = Game.saber.pool_habilidades(pj).duplicate()
	pj.basico_arbol = {str(WeaponData.Tipo.DAGA): {"pasos": 2, "fac": {}, "elec": []}}
	m._on_tab(m.TAB_ARBOL)
	for i in m._plantillas().size():
		if String(m._plantillas()[i].resource_path).get_file() == "daga.tres":
			m._pick_arma(i)
	for caso in [["basico", &"l2"], ["basico", &"l3"], ["basico", &"c0_sangrado"], [DAGA % "filo_emponzonado", &"ponzona_sangre"],
			[DAGA % "rafaga", &"persiguen"]]:
		m._arbol_ui.fila_sel = caso[0]
		m._arbol_ui.nodo_sel = caso[1]
		m._rebuild()
		await _mirar(m, "arbol_%s_%s" % [String(caso[0]).get_file().get_basename(), caso[1]])
	m._cerrar()
	await _esperar()


func _inventario() -> void:
	var m: Node = _menu("menu_inventario")
	m._toggle()
	for t in [0, 1, 2]:
		m._on_tab(t)
		await _esperar()
		if m._stacks.is_empty():
			print("  (la pestaña %d del inventario esta vacia)" % t)
			continue
		if t == 2:
			for i in m._stacks.size():   # todos los consumibles: cada clase trae su boton
				m._pick(i)
				await _mirar(m, "inventario_2_%d" % i, i < 3)
		else:
			m._pick(await _mas_larga(m, mini(m._stacks.size(), 30)))
			await _mirar(m, "inventario_%d" % t)
	m._toggle()
	await _esperar()


func _personaje() -> void:
	var m: Node = _menu("menu_personaje")
	m._toggle()
	await _esperar()
	for p in range(1, 5):
		m._on_seccion(p)
		await _mirar(m, "personaje_%d" % p, true, p <= 3)
		if p <= 2:
			m.arma_pj._abrir_cambio()
			await _mirar(m, "personaje_%d_cambiar" % p)
			m.arma_pj._cancelar_cambio()
	m._toggle()
	await _esperar()


func _resto() -> void:
	var m: Node = _menu("altar_menu")
	m.abrir()
	await _mirar(m, "altar")
	m._cerrar()
	m = _menu("desarrollo_menu")
	m.abrir()
	await _mirar(m, "subir_nivel")
	m._cerrar()
	m = _menu("home_menu")
	m.abrir()
	for t in 2:
		m._on_tab(t)
		await _mirar(m, "hogar_%d" % t, true, t != 1)
	m._on_tab(0)
	m.equipo.abrir_editor()
	await _mirar(m, "hogar_editor")
	m.equipo.editor.cancelar()
	m._on_tab(2)
	m.almacen._on_cat(1)   # consumibles: hay de todo en el inventario
	await _esperar()
	m.almacen._pick(0, m.almacen.LADO_ENCIMA)
	await _mirar(m, "hogar_almacen")
	m._cerrar()
	m = _menu("fishing_menu")
	if m != null:
		m.abrir(null)
		await _mirar(m, "pesca", true, true, m._lista)
		m._cerrar()


# Los talleres y la tienda llevan su pie de antes (acciones()): que abran todas sus pestañas y que tampoco se les salga.
func _talleres() -> void:
	var menus: Array = [_menu("forge_menu"), _menu("carpinteria_menu"), _menu("runas_menu"), _menu("tavern_menu"), _menu("shop_menu")]
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("abrir_taller") and not menus.has(n):
			menus.append(n)
	for m in menus:
		if m == null:
			continue
		for metodo in ["abrir", "abrir_taller"]:
			if m.has_method(metodo) and (m._root == null or not m._root.visible):
				m.call(metodo)
		await _esperar()
		for t in m._tab_buttons.size():
			m._on_tab(t)
			await _esperar()
			m._content.set_meta(&"pie_fijo", m._acciones)
			await _mirar(m, "%s_%d" % [String(m.name).to_lower(), t], true, false)
			m._content.remove_meta(&"pie_fijo")
		m._cerrar()


func _mirar(m: Node, nombre: String, foto: bool = true, pide_boton: bool = true, zona: VBoxContainer = null) -> void:
	await _esperar()
	_n += 1
	if zona == null:
		zona = m._content
	var pantalla := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var pie: Control = zona.get_meta(&"pie_fijo") if zona.has_meta(&"pie_fijo") else null
	var botones: Array = pie.find_children("*", "BaseButton", true, false) if pie != null else []
	var mal := ""
	if pide_boton and botones.is_empty():
		mal = "el pie no tiene ningun boton"
	for b in botones:
		var r: Rect2 = (b as Control).get_global_rect()
		if r.size.y < 10.0 or not pantalla.encloses(r):
			mal = "«%s» se sale de la pantalla: %s" % [b.get("text"), r]
	if mal != "":
		_fallos += 1
	if mal != "" and pie != null:   # quien se ha estirado
		var n: Control = pie
		while n != null and n != m:
			print("      ", n.get_class(), " ", n.get_global_rect(), " min ", n.get_combined_minimum_size())
			for h in n.get_children():
				if h is Control:
					print("          hijo ", h.get_class(), " ", (h as Control).size, " min ", (h as Control).get_combined_minimum_size())
			n = n.get_parent() as Control
	print("  %s %s: %d botones%s" % ["FALLO" if mal != "" else "ok   ", nombre, botones.size(), "  -> " + mal if mal != "" else ""])
	if foto and _carpeta != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_carpeta, nombre])


func _esperar(n: int = 5) -> void:
	for k in n:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":   # sin ventana no se pinta nada, pero el reparto de la pantalla es el mismo
		await RenderingServer.frame_post_draw
