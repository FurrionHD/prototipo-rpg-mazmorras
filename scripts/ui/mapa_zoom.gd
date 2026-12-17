# ============================================================
# ZOOM Y ARRASTRE DEL MAPA (17/12, el jefe: "que se pueda hacer zoom con la rueda del raton y luego moverte deslizando con
# mantener clic"). La rueda acerca hacia donde apunta el raton; arrastrando se mueve. Al abrir o cambiar de piso, entero.
# 'ventana' es el trozo de hoja donde se ve el plano: lo que se sale de el se recorta (no pisa la tira ni el borde).
# (tema de map_menu.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const PASO := 1.2           # lo que acerca cada punto de la rueda
const CELDA_MAX := 56.0     # lo mas cerca: px por celda

var ventana: Control = null
var zoom: float = 1.0
var desp: Vector2 = Vector2.ZERO    # lo movido, desde el centro de la ventana
var arrastrando: bool = false
var _tope: float = 1.0
var _plano: Vector2 = Vector2.ONE   # lo que mide el plano sin zoom


# La ventana, recortada, con sus capas dentro (que siguen midiendo en px de pantalla).
func montar(padre: Control, capas: Array) -> void:
	ventana = Control.new()
	ventana.clip_contents = true
	ventana.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(ventana)
	for c: Control in capas:
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		ventana.add_child(c)


func colocar(r: Rect2, pantalla: Vector2) -> void:
	ventana.position = r.position
	ventana.size = r.size
	for c: Control in ventana.get_children():
		c.position = -r.position
		c.size = pantalla


func reiniciar() -> void:
	zoom = 1.0
	desp = Vector2.ZERO
	arrastrando = false


# Del sitio del plano entero y centrado [offset, celda_px], al de ahora. 'tam' = lo que ocupa asi, en px.
func aplicar(offset: Vector2, celda_px: float, tam: Vector2) -> Array:
	_plano = tam
	_tope = maxf(1.0, CELDA_MAX / celda_px)
	zoom = clampf(zoom, 1.0, _tope)
	_sujetar()
	var c: Vector2 = _centro()
	return [c + (offset - c) * zoom + desp, celda_px * zoom]


# Lo que hace el raton (en px de pantalla). true = ha cambiado y hay que repintar.
func evento(ev: InputEvent) -> bool:
	var antes := [zoom, desp]
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			arrastrando = b.pressed
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_acercar(PASO, b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_acercar(1.0 / PASO, b.position)
	elif ev is InputEventMouseMotion and arrastrando:
		desp += (ev as InputEventMouseMotion).relative
		_sujetar()
	return antes != [zoom, desp]


# Lo que hay bajo el raton se queda bajo el raton.
func _acercar(k: float, raton: Vector2) -> void:
	var z: float = clampf(zoom * k, 1.0, _tope)
	var m: Vector2 = raton - _centro()
	desp = m - (m - desp) * (z / zoom)
	zoom = z
	_sujetar()


func _centro() -> Vector2:
	return ventana.position + ventana.size * 0.5


# Que no se pueda sacar el plano de la ventana: hasta su borde y no mas.
func _sujetar() -> void:
	var sobra: Vector2 = ((_plano * zoom - ventana.size) * 0.5).max(Vector2.ZERO)
	desp = desp.clamp(-sobra, sobra)
