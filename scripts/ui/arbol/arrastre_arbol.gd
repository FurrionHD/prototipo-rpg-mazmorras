# ============================================================
#  arrastre_arbol.gd  (sin class_name: lo usa arbol_mejoras_ui.gd por preload)
#  MOVERSE POR EL ARBOL (16/12, el jefe): la RUEDA solo sube y baja (la lista entera, nunca de lado), y para ir de lado se
#  MANTIENE pulsado y se arrastra, tambien empezando encima de un nodo. Un arrastre no cuenta como clic: el nodo avisa al
#  SOLTAR (NodoUI) y pregunta antes aqui (hubo).
#  Con raton y con el dedo (llega como clic emulado). No se traga nada: solo mira el gesto y mueve los dos scrolls.
# ============================================================
extends Node

const UMBRAL := 6.0          # con raton; con el dedo, el de las listas (un pulgar tiembla)
const PASO_RUEDA := 0.125    # parte de la vista que baja cada muesca (lo mismo que Godot)

static var hubo := false     # el ultimo gesto ha sido un arrastre

var _lado: ScrollContainer = null    # el del arbol, de lado
var _lista: ScrollContainer = null   # el de la lista entera, de arriba abajo
var _pulsado := false
var _origen := Vector2.ZERO
var _desde := Vector2i.ZERO


static func enganchar(lado: ScrollContainer) -> void:
	var a: Node = new()
	a._lado = lado
	a.process_mode = Node.PROCESS_MODE_ALWAYS   # los menus pausan el arbol
	var p: Node = lado.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	a._lista = p as ScrollContainer
	lado.set_meta(ArrastreScroll.META_ARRASTRE_PROPIO, true)   # con el dedo, el gesto es de aqui
	lado.gui_input.connect(a._rueda.bind(lado))
	lado.get_h_scroll_bar().gui_input.connect(a._rueda.bind(lado.get_h_scroll_bar()))
	lado.add_child(a)
	hubo = false


# La señal llega ANTES que el scroll de Godot, que con solo la barra de lado se llevaria la rueda en horizontal.
func _rueda(ev: InputEvent, quien: Control) -> void:
	var m := ev as InputEventMouseButton
	if m == null or not m.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	quien.accept_event()
	if m.pressed and _lista != null:
		var paso: float = _lista.size.y * PASO_RUEDA * (m.factor if m.factor > 0.0 else 1.0)
		_lista.scroll_vertical += roundi(paso if m.button_index == MOUSE_BUTTON_WHEEL_DOWN else -paso)


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_pulsado = ev.pressed and _es_mio(ev.position)
		if ev.pressed:
			hubo = false
		if _pulsado:
			_origen = ev.position
			_desde = Vector2i(_lado.scroll_horizontal, _lista.scroll_vertical if _lista != null else 0)
	elif ev is InputEventMouseMotion and _pulsado:
		var va: Vector2 = ev.position - _origen
		if not hubo and va.length() < (ArrastreScroll.UMBRAL if Tactil.activo else UMBRAL):
			return
		hubo = true
		# Contra el origen y no sumando cada paso: sumando, los redondeos dejan el arbol atras del raton.
		_lado.scroll_horizontal = _desde.x - roundi(va.x)
		if _lista != null:
			_lista.scroll_vertical = _desde.y - roundi(va.y)


# ¿Ha empezado en el arbol, a la vista y sin nada encima (una ventana, la barra de desplazar)?
func _es_mio(pos: Vector2) -> bool:
	if not _lado.is_visible_in_tree() or not _lado.get_global_rect().has_point(pos):
		return false
	if _lista != null and not _lista.get_global_rect().has_point(pos):
		return false
	var encima: Control = _lado.get_viewport().gui_get_hovered_control()
	return encima == null or (not encima is ScrollBar and (encima == _lado or _lado.is_ancestor_of(encima)))
