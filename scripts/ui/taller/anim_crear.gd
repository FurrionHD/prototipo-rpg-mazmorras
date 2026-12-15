# ============================================================
#  anim_crear.gd  (sin class_name: por preload)  --  LA ANIMACION DE CREAR UNA PIEZA (15/12): lo comun a los tres talleres.
#  El jefe: crear un objeto tira una rareza al azar y ese momento se perdia en "un puto mensaje guarro arriba".
#  La pieza a medio hacer en la mesa, el TRABAJO de su oficio, sube con la luz de SU rareza detras y, en el fogonazo, sale
#  con su nombre y lo que da. Clic (o Intro, espacio, Esc) = saltar; otro = cerrar.
#  Varias piezas de una tanda = UNA animacion: la mejor en grande y abajo todas, contadas por rareza.
#
#  Cada oficio hereda y pone su mesa, su herramienta y su sonido: anim_forja.gd, anim_carpinteria.gd, anim_costura.gd.
#  Solo ENSEÑA: las piezas ya estan hechas y en el baul cuando empieza (las hace la sala).
#  TODO EL DIBUJO va en un SubViewport PEQUEÑO que se amplia por un entero: asi lo que gira sigue siendo pixel.
#      AnimCrear.lanzar("forja", padre, items, donde)
# ============================================================
extends Control

const _Brillo := preload("res://scripts/ui/brillo_pixel.gd")
const _SpritesObjeto := preload("res://scripts/ui/sprites_objeto.gd")
const _RetratoPieza := preload("res://scripts/ui/retrato_pieza.gd")
# Quien trabaja cada cosa: cada taller pone su escena (hereda de este archivo).
const ESCENAS := {"forja": "res://scripts/ui/taller/anim_forja.gd", "carpinteria": "res://scripts/ui/taller/anim_carpinteria.gd",
	"costura": "res://scripts/ui/taller/anim_costura.gd"}

const ESC := 5                       # pixeles de pantalla por pixel de arte
const SUBE_EN := 0.65                 # lo que tarda en subir; el sonido del brillo llega arriba en 0,7 s
const LUZ := 120                     # lado del lienzo de la luz

const SFX_BRILLO := ["comun", "comun", "raro", "epico", "god", "god", "god", ""]   # el pristino, solo su coro

# Y EL GOLPE en el fogonazo, de legendaria para arriba: en las demas el brillo ya basta. Su golpe esta a ANTES_REVELA del principio.
const SFX_REVELA := ["", "", "", "", "taller_brillo_legendario", "taller_brillo_mitico", "taller_brillo_mitico",
	"taller_brillo_pristino"]
const ANTES_REVELA := 0.11
const ANTES_CORO := 0.75              # el del pristino es un coro que crece: entra con la pieza subiendo y se abre ya a la vista

# Cuando acaba el trabajo y la pieza empieza a subir (lo pone cada escena en _preparar).
var t_sube: float = 2.15
var _items: Array = []
var _donde: String = ""
var _mejor: Resource = null
var _rareza: int = 0
var _color := Color.WHITE
var _t: float = 0.0
var _hito: int = 0
var _brillo_sono: bool = false
var _revela_sono: bool = false
var _tumbada: bool = false           # las armas van en diagonal: en la mesa se tumban
var _giro: float = 0.0               # lo que hay que girarla para tumbarla
var _abajo: float = 13.0             # de su centro a su punto mas bajo, ya girada
var _arriba_de: float = -13.0        # y al mas alto
var _azar := RandomNumberGenerator.new()   # SUYO: el azar del juego no se toca

var _visor: SubViewport
var _lienzo: Control
var _pieza: Sprite2D                 # a medio hacer
var _hecha: Sprite2D                 # la de verdad, con sus colores
var _encima: Control                 # martillo, chispas, vapor y fogonazo
var _img_luz: Image
var _tex_luz: ImageTexture
var _paso_luz: int = -1
var _textos: VBoxContainer


static func lanzar(escena: String, padre: Control, items: Array, donde: String = "en tu baúl") -> Control:
	if items.is_empty() or padre == null:
		return null
	var a: Control = load(ESCENAS[escena]).new()
	a._donde = donde
	a._montar(padre, items)
	return a


func _montar(padre: Control, items: Array) -> void:
	_items = items
	_azar.randomize()
	for it in items:
		var r: int = _rareza_de(it)
		if _mejor == null or r > _rareza:
			_mejor = it
			_rareza = r
	_color = Upgrades.rareza_color(_rareza)
	_tumbada = _mejor is WeaponData or (_mejor is ToolData and not (_mejor as ToolData).es_lampara())
	_giro = PI * 0.25 if _tumbada else 0.0
	if _mejor is WeaponData and int((_mejor as WeaponData).tipo) == WeaponData.Tipo.ARCO:
		_giro = PI * 0.5   # el arco es el unico que va de pie
	_tumbada = _tumbada or _mejor is WandData
	if _mejor is WandData:
		_giro = PI * 0.25
	_preparar()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # se come los clics: no se puede forjar otra a traves
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2600   # por encima de los muñecos del menu (ver gacha_ritual.gd)
	padre.add_child(self)

	var fondo := ColorRect.new()
	fondo.color = Color(0.025, 0.022, 0.04, 0.94)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)

	_visor = SubViewport.new()
	_visor.transparent_bg = true
	_visor.disable_3d = true
	_visor.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_visor.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_visor)
	_lienzo = _capa(_dibujar_detras)
	_pieza = _sprite(true)
	_hecha = _sprite(false)
	_hecha.visible = false
	_encima = _capa(_dibujar_delante)

	var vista := TextureRect.new()
	vista.texture = _visor.get_texture()
	vista.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vista.name = "Vista"
	add_child(vista)
	_img_luz = Image.create(LUZ, LUZ, false, Image.FORMAT_RGBA8)
	_tex_luz = ImageTexture.create_from_image(_img_luz)
	_medir_pieza()
	_poner_textos()
	resized.connect(_medir)
	_medir()


func _capa(pintor: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(pintor)
	_visor.add_child(c)
	return c


func _sprite(cruda: bool) -> Sprite2D:
	var s := Sprite2D.new()
	var r: Dictionary = _RetratoPieza.de(_mejor, int(Game.desgaste.meta_de(_mejor).get("tier", 1)),
		Game.mejora.mejoras_actuales(_mejor))
	if r.is_empty():   # una herramienta: su icono de siempre
		r = _SpritesObjeto.textura_item(_mejor)
	s.texture = r.get("tex", null)
	if cruda:
		s.material = _material_crudo()
	else:
		s.material = r.get("material", null)
	_visor.add_child(s)
	return s


# Donde acaba la pieza ya tumbada: para que se apoye en la mesa y la herramienta la toque, sea cual sea.
func _medir_pieza() -> void:
	if _pieza.texture == null:
		return
	var img: Image = _pieza.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var medio: Vector2 = Vector2(img.get_size()) * 0.5
	_abajo = -99.0
	_arriba_de = 99.0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				var v: float = (Vector2(x + 0.5, y + 0.5) - medio).rotated(_giro).y
				_abajo = maxf(_abajo, ceilf(v))
				_arriba_de = minf(_arriba_de, floorf(v))


func _medir() -> void:
	if size.x < 2.0:
		return
	_visor.size = Vector2i(ceili(size.x / ESC), ceili(size.y / ESC))
	var v: TextureRect = get_node("Vista")
	v.size = Vector2(_visor.size * ESC)
	v.position = ((size - v.size) * 0.5).floor()
	for c in [_lienzo, _encima]:
		c.size = Vector2(_visor.size)


# ============================================================
#  LO QUE PONE CADA ESCENA
# ============================================================
func _preparar() -> void: pass                             # t_sube, si se tumba la pieza, sus chispas...
func _material_crudo() -> ShaderMaterial: return null      # la pieza a medio hacer: NUNCA con su color
func _estado_pieza(_m: ShaderMaterial) -> void: pass       # como va ese material con el tiempo
func _sonar_trabajo() -> void: pass
func _sitio() -> Vector2: return _centro()                 # donde esta la pieza mientras se trabaja
func _temblor() -> Vector2: return Vector2.ZERO
func _dibujar_mesa(_tinte: Color) -> void: pass            # en _lienzo, detras de la pieza
func _dibujar_trabajo() -> void: pass                      # en _encima: la herramienta y lo que suelta


func fogonazo() -> float:
	return t_sube + SUBE_EN


# ============================================================
#  EL RELOJ
# ============================================================
func _process(delta: float) -> void:
	if not is_visible_in_tree():   # se cerro el taller por debajo
		queue_free()
		return
	_t += minf(delta, 0.05)   # un tiron no se come un martillazo
	if _t < fogonazo():
		_sonar_trabajo()
	if not _brillo_sono and _t >= t_sube - 0.05:
		_brillo_sono = true
		var brillo: String = SFX_BRILLO[clampi(_rareza, 0, SFX_BRILLO.size() - 1)]
		if brillo != "":
			Sonido.ui("gacha_brillo_" + brillo)
	if not _revela_sono and _t >= fogonazo() - (ANTES_CORO if _rareza == Upgrades.Rareza.PRISTINO else ANTES_REVELA):
		_revela_sono = true
		Sonido.menus.pedir(String(SFX_REVELA[clampi(_rareza, 0, SFX_REVELA.size() - 1)]))
	_colocar()
	_lienzo.queue_redraw()
	_encima.queue_redraw()


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var toca: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventKey and ev.pressed:
		if not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			toca = true
		get_viewport().set_input_as_handled()   # ninguna tecla llega al taller mientras tanto
	if toca:
		get_viewport().set_input_as_handled()
		avanzar()


# Primer clic: al fogonazo. El segundo: se cierra.
func avanzar() -> void:
	if _t < fogonazo():
		_t = fogonazo()
		if not _brillo_sono:
			_brillo_sono = true
			Sonido.ui("gacha_estrella")
	elif _t >= (fogonazo() + 0.15):
		queue_free()


# ============================================================
#  LAS PIEZAS
# ============================================================
func _centro() -> Vector2:
	return Vector2(floorf(_visor.size.x * 0.5), floorf(_visor.size.y * 0.5))


func _arriba() -> Vector2:
	return _centro() + Vector2(0, -20)


func _sube() -> float:
	var u: float = clampf((_t - t_sube) / SUBE_EN, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _colocar() -> void:
	var u: float = _sube()
	_pieza.visible = _t < fogonazo()
	_hecha.visible = not _pieza.visible
	_pieza.position = _sitio().lerp(_arriba(), u).round() + _temblor()
	_pieza.rotation = lerpf(_giro, 0.0, u)
	_estado_pieza(_pieza.material as ShaderMaterial)
	_hecha.position = _arriba()
	_textos.visible = _t >= (fogonazo() + 0.15)


# ============================================================
#  EL DIBUJO
# ============================================================
func _dibujar_detras() -> void:
	if _t >= t_sube:
		_dibujar_luz()
	var a: float = ceilf((1.0 - clampf((_t - t_sube) / 0.4, 0.0, 1.0)) * 4.0) / 4.0   # la mesa se va por pasos
	if a > 0.0:
		_dibujar_mesa(Color(1, 1, 1, a))


func _dibujar_luz() -> void:
	# a saltos (12 por segundo): es pixel, y pintarla en cada fotograma costaria de mas
	var paso: int = int(_t * 12.0)
	if paso != _paso_luz:
		_paso_luz = paso
		_img_luz.fill(Color(0, 0, 0, 0))
		var alto: float = float(_rareza) / 7.0
		var f: float = _sube() * (0.55 + 0.45 * alto)
		var radio: float = (26.0 + 14.0 * alto) * (0.4 + 0.6 * _sube())
		var rayos: int = 0 if _rareza <= 0 else 6 + _rareza
		_Brillo.aura(_img_luz, Vector2(LUZ, LUZ) * 0.5, radio, f, _color, _t * 0.5, rayos, radio + 8.0 + 10.0 * alto)
		if _t >= fogonazo():
			_destellos()
		_tex_luz.update(_img_luz)
	_lienzo.draw_texture(_tex_luz, _arriba() - Vector2(LUZ, LUZ) * 0.5)


# Las estrellas de alrededor: ninguna en comun y mas cuanto mas rara.
func _destellos() -> void:
	for i in _rareza * 2:
		var fase: float = fmod(_t * 0.9 + float(i) * 0.618, 1.0)
		if fase > 0.55:
			continue
		var ang: float = float(i) * 2.399 + floorf(_t * 0.9 + float(i) * 0.618) * 1.3
		var p: Vector2 = Vector2(LUZ, LUZ) * 0.5 + Vector2.from_angle(ang) * (23.0 + float((i * 7) % 15))
		_Brillo.estrella(_img_luz, Vector2i(p), 1 + int(sin(fase / 0.55 * PI) * 2.6), _color)


func _dibujar_delante() -> void:
	if _t < fogonazo():
		_dibujar_trabajo()
	var d: float = _t - fogonazo()
	if d >= 0.0 and d < 0.2:
		_encima.draw_rect(Rect2(Vector2.ZERO, _encima.size), Color(_color.lerp(Color.WHITE, 0.75), [0.65, 0.4, 0.22, 0.1][int(d / 0.05)]))


# ============================================================
#  LO QUE HA SALIDO
# ============================================================
func _rareza_de(it: Resource) -> int:
	return int(Game.desgaste.meta_de(it).get("rareza", 0))


func _poner_textos() -> void:
	_textos = VBoxContainer.new()
	_textos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_textos.anchor_top = 0.64
	_textos.offset_top = 0
	_textos.add_theme_constant_override("separation", 6)
	_textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_textos.visible = false
	add_child(_textos)
	var meta: Dictionary = Game.desgaste.meta_de(_mejor)
	_linea(str(_mejor.get("nombre")), 30, Color(0.97, 0.97, 1.0))
	_linea("T%d  ·  %s" % [int(meta.get("tier", 1)), Upgrades.rareza_nombre(_rareza)], 22, _color)
	var dato: String = _lo_principal(meta)
	if dato != "":
		_linea(dato, 17, Color(0.82, 0.86, 0.94))
	if _items.size() > 1:
		_linea("", 4, Color.WHITE)
		_resto()
	_linea(("Está %s" % _donde) if _items.size() == 1 else "Las %d están %s" % [_items.size(), _donde], 14, Color(0.6, 0.63, 0.7))


func _linea(txt: String, tam: int, col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	_textos.add_child(l)


# La tanda entera, de la mejor a la peor: son la misma pieza, asi que las de igual rareza van contadas.
func _resto() -> void:
	var cuantas: Dictionary = {}
	for it in _items:
		var r: int = _rareza_de(it)
		cuantas[r] = int(cuantas.get(r, 0)) + 1
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 22)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_textos.add_child(fila)
	var rs: Array = cuantas.keys()
	rs.sort()
	rs.reverse()
	for r in rs:
		var l := Label.new()
		l.text = "%d × %s" % [int(cuantas[r]), Upgrades.rareza_nombre(r)]
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", Upgrades.rareza_color(r))
		fila.add_child(l)


# Lo que de verdad da la pieza, sacado de SU ficha de siempre (sin dueño: aun no la lleva nadie).
func _lo_principal(meta: Dictionary) -> String:
	var tier: int = int(meta.get("tier", 1))
	var mej: Dictionary = meta.get("mejoras", {})
	var filas: Array = []
	if _mejor is WeaponData:
		filas = MenuScaffold._TFilasArmas.filas_arma(_mejor, tier, _rareza, mej)
	elif _mejor is ShieldData:
		filas = MenuScaffold._TFilasDefensa.filas_escudo(_mejor, tier, _rareza, mej)
	elif _mejor is ArmorData:
		filas = MenuScaffold._TFilasDefensa.filas_armadura(_mejor, tier, _rareza, mej)
	elif _mejor is BackpackData:
		return "Carga  +%.0f" % Game.ficha.capacidad_mochila(_mejor as BackpackData)
	elif _mejor is WandData:
		return "Amplificación mágica  ×%.2f" % float(Upgrades.magic_mods((_mejor as WandData).magic_amp,
			Game.desgaste.tier_mult(tier), _rareza, mej)["magic_amp"])
	elif _mejor is ToolData:
		filas = MenuScaffold._TFilasArmas.filas_herramienta(_mejor)
	for f in filas:
		if String(f[0]).get_slice(" ", 0) in ["Ataque", "Defensa", "Afinidad", "Potencia"]:
			return "%s  %s" % [f[0], f[1]]
	return ""
