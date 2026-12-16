# PRUEBA (tanda 4 del playtest, 16/12): EL ARBOL DEL MAESTRO (la rueda solo sube y baja; de lado, mantener y arrastrar, sin que
# cuente como clic; elegir un nodo no mueve el arbol), LAS CASILLAS (siempre una elegida) y SOLTAR ARMAS Y ARMADURAS sin red.
#   <godot> --headless --path . res://tools/prueba_tanda4.tscn
#   python tools/fuera_de_pantalla.py 120 t4.log --path . --resolution 1280x720 res://tools/prueba_tanda4.tscn -- <carpeta>   (con fotos)
# Cubre: ui/arbol/arrastre_arbol.gd, ui/inventario/soltar_inv.gd, core/game/suelo_equipo.gd, items/pickup_equipo.gd.
extends Node

const _Arrastre := preload("res://scripts/ui/arbol/arrastre_arbol.gd")
var _carpeta := ""
var _fallos := 0


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  FALLO ") + t)
	if not c:
		_fallos += 1


func _esperar(n: int = 8) -> void:
	for i in n:
		await get_tree().process_frame


func _foto(nombre: String) -> void:
	if _carpeta != "":
		await _esperar(20)
		get_viewport().get_texture().get_image().save_png(_carpeta.path_join(nombre + ".png"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_carpeta = args[0]
		DirAccess.make_dir_recursive_absolute(_carpeta)
	get_window().size = Vector2i(1280, 720)
	add_child(load("res://scenes/levels/town.tscn").instantiate())
	await _esperar(10)
	Game.partidas.importar_partida(ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE))
	var pj: PersonajeData = Game.grupo.lider()
	pj.equipped_main = Game.objetos.crear_item(load("res://resources/weapons/daga.tres"), 1, 0, {})
	pj.equipped_off = null
	pj.level = 4
	Game.money = 30000
	await _arbol(pj)
	await _casillas()
	await _soltar(pj)
	print("TODO BIEN" if _fallos == 0 else "%d FALLOS" % _fallos)
	get_tree().quit(1 if _fallos > 0 else 0)


# --- EL RATON ---
func _boton(pos: Vector2, cual: int, pulsado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = cual
	e.pressed = pulsado
	e.position = pos
	e.global_position = pos
	e.factor = 1.0
	get_viewport().push_input(e, true)


func _mover(pos: Vector2, con_boton: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if con_boton else 0
	get_viewport().push_input(e, true)


func _clic(pos: Vector2) -> void:
	_mover(pos, false)
	_boton(pos, MOUSE_BUTTON_LEFT, true)
	_boton(pos, MOUSE_BUTTON_LEFT, false)


func _rueda(pos: Vector2, cual: int) -> void:
	_mover(pos, false)
	_boton(pos, cual, true)
	_boton(pos, cual, false)


func _arrastrar(de: Vector2, a: Vector2) -> void:
	_mover(de, false)
	_boton(de, MOUSE_BUTTON_LEFT, true)
	for i in 5:
		_mover(de.lerp(a, (i + 1) / 5.0), true)
	_boton(a, MOUSE_BUTTON_LEFT, false)


# --- EL ARBOL ---
func _lado(m: Node) -> ScrollContainer:
	for h in m._lista.get_children():
		if h is ScrollContainer and not h.is_queued_for_deletion():
			return h
	return null


# Los nodos del arbol enteros a la vista.
func _nodos(m: Node) -> Array:
	var sc: ScrollContainer = _lado(m)
	var vista: Rect2 = sc.get_global_rect().intersection((m._lista.get_parent() as Control).get_global_rect())
	return sc.find_children("*", "Control", true, false).filter(func(c): return c.has_signal("pulsado") and vista.encloses(c.get_global_rect()))


func _arbol(pj: PersonajeData) -> void:
	var m: Node = get_tree().get_first_node_in_group("maestro_menu")
	m.abrir("maestro")
	await _esperar()
	pj.habilidades_aprendidas = Game.saber.pool_habilidades(pj).duplicate()
	m._on_tab(m.TAB_ARBOL)
	for i in m._plantillas().size():
		if String(m._plantillas()[i].resource_path).get_file() == "daga.tres":
			m._pick_arma(i)
	m._arbol_ui.fila_sel = "basico"
	m._rebuild()
	await _esperar(20)
	var lista: ScrollContainer = m._lista.get_parent()
	var lado: ScrollContainer = _lado(m)
	_ok(lado.get_h_scroll_bar().max_value > lado.size.x + 100.0, "el arbol del basico no cabe de lado")
	_ok(lista.get_v_scroll_bar().max_value > lista.size.y + 20.0, "ni la lista de arriba abajo")
	lado.scroll_horizontal = 40
	lista.scroll_vertical = 0
	await _esperar()
	await _foto("arbol_1_antes")
	var nodo: Control = _nodos(m).back()
	for sitio in [["un nodo", nodo.get_global_rect().get_center()], ["el hueco", lado.get_global_rect().position + Vector2(lado.size.x * 0.5, 4.0)]]:
		lista.scroll_vertical = 0
		await _esperar()
		_rueda(sitio[1], MOUSE_BUTTON_WHEEL_DOWN)
		await _esperar()
		_ok(lado.scroll_horizontal == 40 and lista.scroll_vertical > 0, "la rueda sobre %s baja (%d) y no va de lado (%d)" % [sitio[0], lista.scroll_vertical, lado.scroll_horizontal])
		_rueda(sitio[1], MOUSE_BUTTON_WHEEL_UP)
		await _esperar()
		_ok(lado.scroll_horizontal == 40 and lista.scroll_vertical == 0, "y hacia arriba, sube")
	# ARRASTRAR empezando encima de un nodo
	var antes: StringName = m._arbol_ui.nodo_sel
	var c: Vector2 = nodo.get_global_rect().get_center()
	_arrastrar(c, c - Vector2(90, 0))
	await _esperar()
	_ok(_lado(m) == lado and lado.scroll_horizontal == 130, "arrastrar 90 px mueve el arbol 90 de lado (40 -> %d)" % lado.scroll_horizontal)
	_ok(m._arbol_ui.nodo_sel == antes, "y no elige el nodo del que tiraba")
	# Arrastrar un poco y soltar ENCIMA del mismo nodo tampoco es un clic
	c = nodo.get_global_rect().get_center()
	_arrastrar(c, c - Vector2(10, 0))
	await _esperar()
	_ok(m._arbol_ui.nodo_sel == antes and lado.scroll_horizontal == 140, "ni soltando encima del mismo")
	# UN CLIC de verdad
	for otro in _nodos(m):
		if not otro.elegido and otro.forma != 1 and otro.position.x > 200.0:
			nodo = otro
			break
	_clic(nodo.get_global_rect().get_center())
	await _esperar(20)
	_ok(m._arbol_ui.nodo_sel != antes, "un clic si lo elige (%s)" % m._arbol_ui.nodo_sel)
	_ok(_lado(m) != lado and _lado(m).scroll_horizontal == 140, "y el arbol se queda donde estaba (%d)" % _lado(m).scroll_horizontal)
	await _foto("arbol_2_despues")
	m._cerrar()
	await _esperar()


# --- LAS CASILLAS ---
func _celdas(m: Node) -> Array:
	return m._lista.find_children("*", "Button", true, false).filter(func(b): return b is CeldaObjeto and not b.disabled)


func _casillas() -> void:
	var m: Node = get_tree().get_first_node_in_group("menu_inventario")
	m._toggle()
	for t in [4, 5]:
		m._on_tab(t)
		await _esperar()
		for vez in 3:
			_clic((_celdas(m)[0] as Control).get_global_rect().get_center())
			await _esperar()
		_ok(_celdas(m).filter(func(b): return b.button_pressed).size() == 1, "inventario, pestaña %d: pulsando tres veces la misma casilla sigue elegida" % t)
	m._toggle()
	await _esperar()


# --- SOLTAR EQUIPO ---
func _boton_soltar(m: Node) -> Button:
	for b in m.find_children("*", "Button", true, false):
		if b.text == "Soltar al suelo" and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func _elegir(m: Node, item: Resource) -> void:
	for i in m._stacks.size():
		if m._stacks[i]["modelo"] == item:
			m._pick(i)
	await _esperar()


func _soltar(pj: PersonajeData) -> void:
	var espada: Resource = Game.objetos.crear_item(load("res://resources/weapons/espada_larga.tres"), 2, 4, {Upgrades.AGUDEZA: 3})
	Game.desgaste.meta_de(espada)["durabilidad"] = 0.4
	var peto: Resource = Game.objetos.crear_item(load("res://resources/armor/%s" % _un_peto()), 2, 3, {})
	var pico: Resource = Game.objetos.crear_item(load(_uno("tools", func(r): return r is ToolData and int(r.tipo) == ToolData.Tipo.PICO)), 2, 2, {}, true, 3)
	var farol: Resource = Game.objetos.crear_item(load(_uno("tools", func(r): return r is ToolData and r.es_lampara())), 1, 1, {})
	var mochila: Resource = Game.objetos.crear_item(load(_uno("backpacks", func(r): return r is BackpackData)), 1, 2, {})
	mochila.capacidad = 77
	var m: Node = get_tree().get_first_node_in_group("menu_inventario")
	m._toggle()
	m._on_tab(4)
	await _esperar()
	await _elegir(m, pj.equipped_main)
	_ok(_boton_soltar(m) != null and _boton_soltar(m).disabled, "lo que lleva puesto alguien no se puede soltar")
	await _foto("inv_1_puesta")
	for par in [[4, espada], [5, peto], [1, mochila, 0], [1, pico, 1], [1, farol, 2]]:
		m._on_tab(par[0])
		if par.size() > 2:
			m.bolsa_equipo._on_sub_equipo(par[2])
		await _esperar()
		await _elegir(m, par[1])
		await _foto("inv_2_suelta_%d_%d" % [par[0], par[2] if par.size() > 2 else 0])
		_clic(_boton_soltar(m).get_global_rect().get_center())
		await _esperar()
	_ok(not Game.owned_weapons.has(espada) and not Game.owned_armor.has(peto) and not Game.owned_mochilas.has(mochila) \
		and not Game.owned_tools.has(pico) and not Game.owned_tools.has(farol), "salen de mi equipo")
	m._toggle()
	await _esperar()
	var drops: Array = get_tree().get_nodes_in_group("pickup")
	_ok(drops.size() == 5, "y estan en el suelo (%d)" % drops.size())
	if drops.size() == 5 and _carpeta != "":   # separadas, para la foto
		var yo := get_tree().get_first_node_in_group("player") as Node2D
		for i in 5:
			drops[i].global_position = yo.global_position + Vector2(-76 + i * 38, 40)
		await _foto("suelo")
	for d in drops:
		Game.al_suelo.embolsar(d.recoger(), int(d.cantidad))   # lo que hace la F sin sala (interaccion.gd)
	await _esperar()
	_ok(get_tree().get_nodes_in_group("pickup").is_empty(), "al recogerlas, el suelo queda limpio")
	var w: Resource = Game.owned_weapons.back()
	var meta: Dictionary = Game.desgaste.meta_de(w)
	_ok(w is WeaponData and w.nombre == espada.nombre and int(meta["tier"]) == 2 and int(meta["rareza"]) == 4 \
		and int(meta["mejoras"].get(Upgrades.AGUDEZA, 0)) == 3 and is_equal_approx(float(meta["durabilidad"]), 0.4), "la espada vuelve igual (tier, rareza, +3 y su desgaste)")
	var mo: Resource = Game.owned_mochilas.back()
	_ok(mo.nombre == mochila.nombre and int(mo.capacidad) == 77, "y la mochila, con su capacidad")
	var herr: Array = Game.owned_tools.slice(-2).map(func(x): return [x.nombre, int(Game.desgaste.meta_de(x).get("banda", 0))])
	_ok(herr == [[pico.nombre, 3], [farol.nombre, 0]], "y el pico (con su veta) y el farolillo")
	_ok((Game.owned_armor.back() as ArmorData).nombre == (peto as ArmorData).nombre, "y el peto")


func _un_peto() -> String:
	for f in ResourceLoader.list_directory("res://resources/armor"):
		if f.ends_with(".tres") and (load("res://resources/armor/" + f) as ArmorData).slot == ArmorData.Slot.PECHO:
			return f
	return ""


func _uno(carpeta: String, vale: Callable) -> String:
	for f in ResourceLoader.list_directory("res://resources/" + carpeta):
		if f.ends_with(".tres") and vale.call(load("res://resources/%s/%s" % [carpeta, f])):
			return "res://resources/%s/%s" % [carpeta, f]
	return ""
