# ============================================================
#  material_spawner.gd  (CanvasLayer creada por codigo desde el jugador)
#  Herramienta de DESARROLLO para PROBAR la RECOLECCION: planta vetas, plantas, enredaderas y lo
#  de la despensa (sal y silvestres) con el raton, del material que elijas, sin tener que bajar doce
#  pisos a buscarlas.
#
#  Es el hermano de spawner.gd (que pone enemigos) y sigue su mismo patron: se autodestruye
#  fuera de la arena de pruebas, se arma con un boton y cada clic izquierdo coloca. Lo que planta es
#  de quien lo planta (no pasa por el candado de vetas del host: ver resource_node.interactuar).
#
#  LO IMPORTANTE para que sirva de algo: la dificultad del minijuego depende del material Y de
#  Game.current_floor (los minijuegos suman ritmo por piso). Por eso la herramienta lleva su
#  propio selector de piso: asi se prueba "cobre profundo en el piso 6" en dos clics.
#
#  Funciona sin DungeonFloor: start_mineria/talado/herboristeria no tocan el piso, y
#  _cerrar_recoleccion busca la mazmorra defensivamente (sin ella se salta marcar_agotado).
#  Consecuencia: aqui NO hay respawn ni memoria de agotados. Es una arena, no una mazmorra.
# ============================================================

extends CanvasLayer

const _RECO := preload("res://scripts/world/resource_node.gd")

# Solo lo RECOLECTABLE. Un material de tipo MINERAL con exigencia 0 (la quitina, la runa de
# arcilla) no es una veta: es un drop de bicho, y plantarlo como nodo no tendria minijuego.
#
# [nombre, tipo de material, tipo de nodo, tabla]. La TABLA solo la llevan las dos de la despensa, y
# es por una razon: la sal y los silvestres comparten Tipo.DESPENSA (uno se pica y el otro se corta),
# asi que filtrar por tipo los mezclaria. Cuando hay tabla, la lista sale de ella —que es la misma
# que usa la mazmorra de verdad, o sea que esto no se puede quedar desfasado—.
const CATEGORIAS := [
	["Minerales (pico · Fuerza)", MaterialData.Tipo.MINERAL, _RECO.Tipo.VETA, ""],
	["Maderas (hacha · Agilidad)", MaterialData.Tipo.MADERA, _RECO.Tipo.MADERA, ""],
	["Plantas (hoz · Destreza)", MaterialData.Tipo.PLANTA, _RECO.Tipo.PLANTA, ""],
	["Sal (pico · Fuerza)", MaterialData.Tipo.DESPENSA, _RECO.Tipo.SAL,
		"res://resources/world/sal.tres"],
	["Silvestres (hoz · Destreza)", MaterialData.Tipo.DESPENSA, _RECO.Tipo.HUERTO,
		"res://resources/world/silvestres.tres"],
]

var _armed: bool = false
var _cat_idx: int = 0
var _mat_idx: int = 0
var _puestos: Array[Node] = []

var _toggle_btn: Button = null
var _cat_opt: OptionButton = null
var _mat_opt: OptionButton = null
var _piso_spin: SpinBox = null
var _info_lbl: Label = null


func _ready() -> void:
	if not Game.arena_mapa.es_arena():
		queue_free()
		return

	layer = MenuScaffold.CAPA_DEV
	add_to_group("panel_dev")   # para que los tres paneles de dev se ordenen entre si

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_right = -Hud.ICONO_MARGEN - Tactil.borde.x
	# Provisional: lo ajusta _colgar_del_spawner con el alto de verdad del de arriba.
	panel.offset_top = MenuScaffold.techo_dev()
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	# Tocarlo lo pone delante de los otros paneles de dev.
	panel.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: MenuScaffold.al_frente(self))
	add_child(panel)

	var margin: MarginContainer = MenuScaffold.cuerpo_dev(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "MATERIALES (dev)"
	title.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	vb.add_child(title)

	_cat_opt = OptionButton.new()
	for i in CATEGORIAS.size():
		_cat_opt.add_item(CATEGORIAS[i][0], i)
	_cat_opt.item_selected.connect(_on_categoria)
	vb.add_child(_cat_opt)

	_mat_opt = OptionButton.new()
	_mat_opt.item_selected.connect(_on_material)
	vb.add_child(_mat_opt)

	# El PISO importa: los minijuegos suman ritmo con la profundidad, asi que probar un material
	# "en su piso" no es lo mismo que probarlo en el 1.
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 4)
	vb.add_child(prow)
	var plbl := Label.new()
	plbl.text = "Piso"
	prow.add_child(plbl)
	_piso_spin = SpinBox.new()
	_piso_spin.min_value = 1
	_piso_spin.max_value = 30
	_piso_spin.value = maxi(1, Game.current_floor)
	prow.add_child(_piso_spin)
	# APLICAR (09/10, lo pidio el jefe): confirma lo tecleado, sale del modo escribir y lo manda por red a todos los de
	# la arena (y a la sala, que la lleva: los enemigos que salgan nacen con las stats de ese piso). Cambiar el
	# numero solo no aplica nada: con la red de por medio, que cada uno fuera en un piso distinto era peor.
	var aplicar := Button.new()
	aplicar.text = "Aplicar"
	aplicar.pressed.connect(_aplicar_piso)
	prow.add_child(aplicar)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 4)
	vb.add_child(brow)
	_toggle_btn = Button.new()
	_toggle_btn.toggle_mode = true
	_toggle_btn.pressed.connect(_on_toggle)
	brow.add_child(_toggle_btn)
	var clear_btn := Button.new()
	clear_btn.text = "Limpiar"
	clear_btn.pressed.connect(_limpiar)
	brow.add_child(clear_btn)

	_info_lbl = Label.new()
	_info_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_info_lbl)

	_poblar_materiales()
	_colgar_del_spawner(panel)


# SE CUELGA DEL SPAWNER DE ENEMIGOS, midiendolo. Los dos paneles viven en la misma esquina y este
# va debajo; la altura estaba escrita a mano (150), asi que en cuanto al de arriba le crecia una
# fila -- paso al mudarle los botones del muñeco -- le tapaba el titulo a este.
#
# Se reengancha a 'resized' porque el de arriba cambia de alto EN VIVO (su lista de tipos, sus
# secciones), y hace falta un frame de espera antes de la primera medida: hasta que el arbol no
# resuelve el layout, size.y todavia es cero.
func _colgar_del_spawner(panel: PanelContainer) -> void:
	var arriba: Control = get_tree().get_first_node_in_group("panel_dev_spawner") as Control
	if arriba == null:
		return
	var recolocar := func():
		if is_instance_valid(arriba) and is_instance_valid(panel):
			panel.offset_top = arriba.offset_top + arriba.size.y + 8.0
	arriba.resized.connect(recolocar)
	await get_tree().process_frame
	recolocar.call()


# Los materiales recolectables de la categoria elegida, ordenados por exigencia (de facil a
# dificil), que es el orden en el que un jugador se los va encontrando.
func _materiales() -> Array:
	var tipo: int = CATEGORIAS[_cat_idx][1]
	var ruta_tabla: String = CATEGORIAS[_cat_idx][3]
	var out: Array = []
	if ruta_tabla != "":
		var tabla: MaterialTable = load(ruta_tabla) as MaterialTable
		if tabla != null:
			for e in tabla.entradas:
				var em: MaterialData = (e as MaterialEntry).material
				if em != null and em.exigencia > 0.0:
					out.append(em)
	else:
		# Por el MANIFIESTO de Game y no por DirAccess: en el .exe exportado DirAccess no enumera el
		# .pck y esta lista salia VACIA, o sea que en la version compilada no habia materiales que
		# colocar.
		for ruta in Game.plantillas_item.rutas_materiales():
			var m: MaterialData = load(ruta) as MaterialData
			if m != null and int(m.tipo) == tipo and m.exigencia > 0.0:
				out.append(m)
	out.sort_custom(func(a, b): return a.exigencia < b.exigencia)
	return out


func _poblar_materiales() -> void:
	_mat_opt.clear()
	var mats: Array = _materiales()
	for i in mats.size():
		var m: MaterialData = mats[i]
		_mat_opt.add_item("%s  (T%d · exig %d)" % [m.nombre, m.tier, int(m.exigencia)], i)
	_mat_idx = 0
	if not mats.is_empty():
		_mat_opt.select(0)
	_refrescar()


func _on_categoria(idx: int) -> void:
	_cat_idx = idx
	_poblar_materiales()


func _on_material(idx: int) -> void:
	_mat_idx = idx
	_refrescar()


func _on_toggle() -> void:
	_armed = _toggle_btn.button_pressed
	_refrescar()


func _aplicar_piso() -> void:
	# Lo TECLEADO no llega a .value hasta que se confirma (ver la memoria spinbox-texto-no-confirmado).
	_piso_spin.apply()
	_piso_spin.get_line_edit().release_focus()
	Net.pisos.pedir_piso_arena(int(_piso_spin.value))


# Ha llegado (o lo he puesto yo) el piso que simula la arena: el numero, al dia, sin volver a mandarlo.
func piso_cambiado(piso: int) -> void:
	if _piso_spin != null:
		_piso_spin.set_value_no_signal(piso)
	_refrescar()


func _refrescar() -> void:
	_toggle_btn.text = "Colocar: ON" if _armed else "Colocar: OFF"
	_purgar()
	var m: MaterialData = _material_elegido()
	if m == null:
		_info_lbl.text = "  (nada en esta categoria)"
		return
	# La dificultad que va a tener AHORA MISMO, con tus stats y el piso elegido: es el numero que
	# de verdad se quiere ver al afinar la curva.
	#
	# La stat se saca del NODO, no del material: la piedra de sal es de tipo DESPENSA y aun asi se
	# pica con el pico (preguntarle al material daba Destreza, que es la del minijuego equivocado).
	var nodo_tipo: int = CATEGORIAS[_cat_idx][2]
	var stat: String = "fuerza"
	if nodo_tipo == _RECO.Tipo.MADERA:
		stat = "agilidad"
	elif nodo_tipo == _RECO.Tipo.PLANTA or nodo_tipo == _RECO.Tipo.HUERTO:
		stat = "destreza"
	var d: float = Game.recolectar._exigencia_material(m) / (float(Game.excelia.stat_total(stat)) * Game.recolectar.RECOLECCION_STAT_PESO + 30.0)
	_info_lbl.text = "  %s %d · dificultad %.2f\n  puestos: %d" % [
		stat.substr(0, 3).to_upper(), Game.excelia.stat_total(stat), d, _puestos.size()]


func _material_elegido() -> MaterialData:
	var mats: Array = _materiales()
	return mats[_mat_idx] if _mat_idx < mats.size() else null


func _unhandled_input(event: InputEvent) -> void:
	if not _armed:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		_toggle_btn.button_pressed = false
		_armed = false
		_refrescar()
		get_viewport().set_input_as_handled()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_colocar_en_raton()
		get_viewport().set_input_as_handled()


func _colocar_en_raton() -> void:
	var m: MaterialData = _material_elegido()
	if m == null:
		return
	var mundo: Node = _mundo()
	if mundo == null:
		push_warning("[materiales] No hay escena de mundo donde plantar el nodo.")
		return
	var nodo = _RECO.new()
	nodo.tipo = CATEGORIAS[_cat_idx][2]
	nodo.material_data = m
	# Sin mazmorra no hay celdas: la celda se queda a cero y nadie la mira (marcar_agotado solo
	# corre si hay DungeonFloor, y aqui no lo hay).
	mundo.add_child(nodo)
	nodo.global_position = _pos_raton_mundo(mundo)
	_puestos.append(nodo)
	_refrescar()


# El nodo del MUNDO, no un CanvasLayer: si cuelga de una capa no ve la camara y aparece en
# coordenadas de pantalla.
func _mundo() -> Node:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player):
		return player.get_parent()
	return get_tree().current_scene


func _pos_raton_mundo(mundo: Node) -> Vector2:
	if mundo is CanvasItem:
		return (mundo as CanvasItem).get_global_mouse_position()
	var player := get_tree().get_first_node_in_group("player")
	if player is Node2D:
		return (player as Node2D).get_global_mouse_position()
	return get_viewport().get_mouse_position()


func _limpiar() -> void:
	for n in _puestos:
		if is_instance_valid(n):
			n.queue_free()
	_puestos.clear()
	_refrescar()


func _purgar() -> void:
	var vivos: Array[Node] = []
	for n in _puestos:
		if is_instance_valid(n):
			vivos.append(n)
	_puestos = vivos
