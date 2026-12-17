# ============================================================
#  foto_escena.gd  (sin class_name: por preload)  --  LO QUE SE ESTA VIENDO, EN UNA FOTO, sin los muñecos que se le digan:
#  es el escenario de anim_entrar.gd mientras la escena de verdad se desmonta.
#  Quien llama no puede esperar al fotograma siguiente, asi que se pinta aparte y en el acto (RenderingServer.force_draw,
#  sin enseñarlo).
#  Devuelve [la foto, lo que va por encima de los muñecos...]. En la cueva, solo la foto. En el PUEBLO la luz de la hora es
#  una capa que multiplica (luz_pueblo.gd), y los muñecos tienen que ir debajo: la plaza sin luz, la luz (el mismo
#  shader, parado) y lo de mas arriba (halos, barras) con su fondo transparente.
# ============================================================
extends RefCounted


static func hacer(vp: Viewport, sin: Array) -> Array:
	vp.get_tree().call_group(&"hud", &"quitar_cartel")
	for n in sin:
		n.visible = false
	var out: Array = []
	var luz: LuzPueblo = vp.get_tree().get_first_node_in_group("luz_pueblo")
	if luz == null:
		out.append(_tirar(vp))
	else:
		out = _por_capas(vp, luz)
	for n in sin:
		n.visible = true
	return out


static func _por_capas(vp: Viewport, luz: LuzPueblo) -> Array:
	var capas: Array = vp.get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: CanvasLayer) -> bool:
		return c.visible and c.layer > 0)
	for c in capas:
		c.visible = false
	var plaza: Texture2D = _tirar(vp)
	for c in capas:
		c.visible = c != luz._capa
	var escena := vp.get_tree().current_scene as CanvasItem
	escena.visible = false
	var antes: bool = vp.transparent_bg
	vp.transparent_bg = true
	var arriba := TextureRect.new()
	arriba.texture = _tirar(vp)
	vp.transparent_bg = antes
	escena.visible = true
	luz._capa.visible = true
	arriba.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA   # pintado sobre nada, ya sale multiplicado
	arriba.material = m
	var velo := ColorRect.new()
	velo.material = luz._mat.duplicate()
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.visible = luz._lienzo.visible   # a pleno dia esta apagado, con la ultima noche dentro
	return [plaza, velo, arriba]


static func _tirar(vp: Viewport) -> Texture2D:
	RenderingServer.force_draw(false)
	var img: Image = vp.get_texture().get_image()
	return ImageTexture.create_from_image(img) if img != null else ImageTexture.new()   # (sin ventana no hay imagen)
