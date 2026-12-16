# ============================================================
#  pie_fijo.gd   (por preload desde menu_scaffold, sin class_name)
#
#  EL PIE FIJO DE UNA FICHA (16/12, el jefe: "el boton de abajo tiene que estar fijo en todos los menus, porque si no ves
#  el boton de interaccion piensas que no hay nada"). Los botones de actuar van DEBAJO del scroll y no dentro: una ficha
#  larga ya no los empuja fuera de la pantalla.
#
#    var pie: VBoxContainer = MenuScaffold.pie(_content)
#
#  Se crea la primera vez que se pide y se vacia solo con MenuScaffold.vaciar(_content). El taller y la tienda tienen el
#  suyo de antes (acciones()), que hace lo mismo.
# ============================================================
extends RefCounted

const META := &"pie_fijo"


# El pie de 'zona' (lo que cuelga de un ScrollContainer). Si no cuelga de ninguno, no hay nada que fijar: ella misma.
static func de(zona: VBoxContainer) -> VBoxContainer:
	var ya: VBoxContainer = _ya(zona)
	if ya != null:
		return ya
	var scroll := zona.get_parent() as ScrollContainer
	if scroll == null or not (scroll.get_parent() is BoxContainer):
		return zona
	var padre: BoxContainer = scroll.get_parent()
	var sitio: int = scroll.get_index()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	padre.remove_child(scroll)
	padre.add_child(col)
	padre.move_child(col, sitio)
	col.add_child(scroll)
	# LA COLUMNA OCUPA LO QUE OCUPABA EL SCROLL, tambien si el menu le cambia el reparto despues (el hogar lo hace).
	var copiar := func() -> void:
		col.size_flags_horizontal = scroll.size_flags_horizontal
		col.size_flags_vertical = scroll.size_flags_vertical
		col.size_flags_stretch_ratio = scroll.size_flags_stretch_ratio
	copiar.call()
	scroll.size_flags_changed.connect(copiar)
	var pie := VBoxContainer.new()
	pie.add_theme_constant_override("separation", 6)
	col.add_child(pie)
	zona.set_meta(META, pie)
	return pie


static func _ya(zona: Node) -> VBoxContainer:
	if not zona.has_meta(META):
		return null
	var p: Variant = zona.get_meta(META)
	return p as VBoxContainer if is_instance_valid(p) else null


# Lo llama MenuScaffold.vaciar: al repintar la ficha se van tambien sus botones.
static func vaciar(zona: Node) -> void:
	var p: VBoxContainer = _ya(zona)
	if p != null:
		MenuScaffold.vaciar(p)


# QUE EL MENU VUELVA A SU TAMAÑO. Un texto recien puesto fuera de un scroll pide, hasta que le dan su ancho, un alto enorme
# (una palabra por linea): la columna entera crece con el y Godot no la encoge despues, asi que el pie se quedaba por debajo
# de la pantalla. 'col' es la raiz del menu, anclada a pantalla completa con sus margenes.
static func no_estirarse(col: Control) -> void:
	var margen := Vector2(col.offset_left - col.offset_right, col.offset_top - col.offset_bottom)
	var ajustar := func() -> void:
		if is_instance_valid(col) and col.get_parent() is Control:
			col.size = (col.get_parent() as Control).size - margen   # si de verdad no cabe, se queda en su minimo
	col.resized.connect(func() -> void:
		if col.get_parent() is Control and col.size.y > (col.get_parent() as Control).size.y - margen.y + 0.5:
			ajustar.call_deferred())
