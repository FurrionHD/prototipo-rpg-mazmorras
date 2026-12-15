# ============================================================
#  anim_forja.gd  (sin class_name: por preload)  --  LA ANIMACION DE FORJAR UNA PIEZA (15/12).
#  El jefe: forjar tira una rareza al azar y ese momento se perdia en "un puto mensaje guarro arriba".
#  La pieza al rojo sobre el yunque, TRES martillazos, el temple (se queda negra), sube con la luz de SU rareza detras
#  y, en el fogonazo, sale con su nombre y lo que da. Clic (o Intro, espacio, Esc) = saltar; otro = cerrar.
#  Varias piezas de una tanda = UNA animacion: la mejor en grande y abajo todas, contadas por rareza.
#
#  Solo ENSEÑA: las piezas ya estan hechas y en el baul cuando empieza (las hace la sala).
#  TODO EL DIBUJO va en un SubViewport PEQUEÑO que se amplia por un entero: asi lo que gira sigue siendo pixel.
#      AnimForja.lanzar(padre, items)
# ============================================================
extends Control

const _Brillo := preload("res://scripts/ui/brillo_pixel.gd")
const _SpritesObjeto := preload("res://scripts/ui/sprites_objeto.gd")
const _RetratoPieza := preload("res://scripts/ui/retrato_pieza.gd")
const SHADER_CANDENTE: Shader = preload("res://shaders/forja_candente.gdshader")
const YUNQUE: Texture2D = preload("res://assets/sprites/taller/yunque.png")
const MARTILLO: Texture2D = preload("res://assets/sprites/taller/martillo.png")

const ESC := 5                       # pixeles de pantalla por pixel de arte
const GOLPES := [0.50, 0.95, 1.45]
const T_TEMPLE := 1.85
const T_BRILLO := 2.10               # el sonido del brillo tarda 0,7 s en llegar arriba
const T_SUBE := 2.15
const T_FOGONAZO := 2.80
const T_TEXTO := 2.95
const ANTES_SONIDO := 0.02           # el golpe esta a 0,02 s del principio de su audio

const MESA := 6                      # fila del yunque donde se apoya la pieza
const PIVOTE := Vector2(62, 12)      # por donde se agarra el martillo
const CARA := Vector2(9, 24)         # la cara que golpea
const LUZ := 120                     # lado del lienzo de la luz

const SFX_BRILLO := ["comun", "comun", "raro", "epico", "god", "god", "god", "god"]
const FUEGO := [Color(1.0, 0.97, 0.8), Color(1.0, 0.8, 0.3), Color(0.98, 0.5, 0.12), Color(0.65, 0.16, 0.08)]
const VAPOR := [Color(0.90, 0.93, 1.0), Color(0.66, 0.70, 0.80), Color(0.42, 0.46, 0.56), Color(0.24, 0.27, 0.35)]
const AGUA := [Color(0.55, 0.8, 1.0), Color(0.3, 0.55, 0.9)]

var _items: Array = []
var _mejor: Resource = null
var _rareza: int = 0
var _color := Color.WHITE
var _t: float = 0.0
var _hito: int = 0
var _tumbada: bool = false           # las armas van en diagonal: en el yunque se tumban
var _chispas: Array = []             # [nace, pos, vel, dura]
var _azar := RandomNumberGenerator.new()   # SUYO: el azar del juego no se toca

var _visor: SubViewport
var _lienzo: Control
var _pieza: Sprite2D                 # al rojo / negra
var _hecha: Sprite2D                 # la de verdad, con sus colores
var _encima: Control                 # martillo, chispas, vapor y fogonazo
var _img_luz: Image
var _tex_luz: ImageTexture
var _paso_luz: int = -1
var _textos: VBoxContainer


static func lanzar(padre: Control, items: Array) -> Control:
	if items.is_empty() or padre == null:
		return null
	var a: Control = load("res://scripts/ui/taller/anim_forja.gd").new()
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
	_tumbada = _mejor is WeaponData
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
	_poner_textos()
	resized.connect(_medir)
	_medir()
	_chispas_de_los_golpes()


func _capa(pintor: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(pintor)
	_visor.add_child(c)
	return c


func _sprite(candente: bool) -> Sprite2D:
	var s := Sprite2D.new()
	var r: Dictionary = _RetratoPieza.de(_mejor, int(Game.desgaste.meta_de(_mejor).get("tier", 1)),
		Game.mejora.mejoras_actuales(_mejor))
	if r.is_empty():   # una herramienta: su icono de siempre
		r = _SpritesObjeto.textura_item(_mejor)
	s.texture = r.get("tex", null)
	if candente:
		var m := ShaderMaterial.new()
		m.shader = SHADER_CANDENTE
		s.material = m
	else:
		s.material = r.get("material", null)
	_visor.add_child(s)
	return s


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
#  EL RELOJ
# ============================================================
func _process(delta: float) -> void:
	if not is_visible_in_tree():   # se cerro el taller por debajo
		queue_free()
		return
	_t += minf(delta, 0.05)   # un tiron no se come un martillazo
	_sonar_si_toca()
	_colocar()
	_lienzo.queue_redraw()
	_encima.queue_redraw()


# Un hito por sonido, colgado de _t: el sonido sigue a lo que se ve.
func _sonar_si_toca() -> void:
	while _hito < GOLPES.size() and _t >= float(GOLPES[_hito]) - ANTES_SONIDO:
		_hito += 1
		Sonido.menus.pedir("taller_forjar")
	if _hito == 3 and _t >= T_TEMPLE:
		_hito = 4
		Sonido.menus.pedir("taller_temple")
	if _hito == 4 and _t >= T_BRILLO:
		_hito = 5
		Sonido.ui("gacha_brillo_" + String(SFX_BRILLO[clampi(_rareza, 0, SFX_BRILLO.size() - 1)]))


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
	if _t < T_FOGONAZO:
		_t = T_FOGONAZO
		if _hito < 5:
			_hito = 5
			Sonido.ui("gacha_estrella")
	elif _t >= T_TEXTO:
		queue_free()


# ============================================================
#  LAS PIEZAS
# ============================================================
func _centro() -> Vector2:
	return Vector2(floorf(_visor.size.x * 0.5), floorf(_visor.size.y * 0.5))


func _yunque_en() -> Vector2:   # esquina de arriba a la izquierda
	var c: Vector2 = _centro()
	return Vector2(c.x - 50, c.y + 4)


func _sobre_yunque() -> Vector2:
	var y: Vector2 = _yunque_en()
	return Vector2(y.x + 52, y.y + MESA - (3 if _tumbada else 13))


func _arriba() -> Vector2:
	return _centro() + Vector2(0, -20)


func _sube() -> float:
	var u: float = clampf((_t - T_SUBE) / (T_FOGONAZO - T_SUBE), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _colocar() -> void:
	var u: float = _sube()
	_pieza.visible = _t < T_FOGONAZO
	_hecha.visible = not _pieza.visible
	_pieza.position = _sobre_yunque().lerp(_arriba(), u).round() + _temblor()
	_pieza.rotation = lerpf(PI * 0.25 if _tumbada else 0.0, 0.0, u)
	# cada martillazo la calienta de golpe y luego se apaga un poco; el temple la deja negra
	var calor: float = 0.62
	for g in GOLPES:
		if _t >= g:
			calor = maxf(0.62, 1.0 - (_t - float(g)) * 1.3)
	if _t >= T_TEMPLE:
		calor = maxf(0.0, 0.62 - (_t - T_TEMPLE) * 2.6)
	(_pieza.material as ShaderMaterial).set_shader_parameter("calor", calor)
	_hecha.position = _arriba()
	_textos.visible = _t >= T_TEXTO


func _temblor() -> Vector2:
	for i in GOLPES.size():
		var d: float = _t - float(GOLPES[i])
		if d >= 0.0 and d < (0.12 if i == 2 else 0.06):
			return Vector2(0, 1 if fmod(d, 0.06) < 0.03 else -1)
	return Vector2.ZERO


# ============================================================
#  EL DIBUJO
# ============================================================
func _dibujar_detras() -> void:
	if _t >= T_SUBE:
		_dibujar_luz()
	var a: float = 1.0 - clampf((_t - T_SUBE) / 0.4, 0.0, 1.0)
	if a > 0.0:
		a = ceilf(a * 4.0) / 4.0
		_lienzo.draw_texture(YUNQUE, _yunque_en() + _temblor(), Color(1, 1, 1, a))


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
		if _t >= T_FOGONAZO:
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
	_dibujar_martillo()
	_dibujar_chispas()
	if _t >= T_TEMPLE and _t < T_FOGONAZO:
		_dibujar_temple()
	var d: float = _t - T_FOGONAZO
	if d >= 0.0 and d < 0.2:
		_encima.draw_rect(Rect2(Vector2.ZERO, _encima.size), Color(_color.lerp(Color.WHITE, 0.75), [0.65, 0.4, 0.22, 0.1][int(d / 0.05)]))


func _angulo() -> float:
	var alto: float = 1.05 if _tumbada else 0.8   # sobre una coraza no cabe mas arriba
	for i in GOLPES.size():
		var g: float = GOLPES[i]
		if _t < g:
			var falta: float = g - _t
			if falta < 0.08:
				return alto * (falta / 0.08)          # cae de golpe
			return alto if i == 0 else lerpf(alto, 0.0, clampf((falta - 0.16) / 0.2, 0.0, 1.0))
		if i == GOLPES.size() - 1 or _t < float(GOLPES[i]) + 0.09:
			break
	return clampf((_t - float(GOLPES[2]) - 0.12) * 5.0, 0.0, 1.0) * alto if _t >= float(GOLPES[2]) else 0.0


func _dibujar_martillo() -> void:
	var sale: float = clampf((_t - float(GOLPES[2]) - 0.2) / 0.2, 0.0, 1.0)
	var entra: float = 1.0 - clampf(_t / 0.25, 0.0, 1.0)
	if sale >= 1.0:
		return
	# el punto que golpea: lo de arriba de la pieza
	var toca: Vector2 = _sobre_yunque() + Vector2(2, -2 if _tumbada else -11)
	var mano: Vector2 = toca + (PIVOTE - CARA) + Vector2(70.0 * maxf(sale, entra), 0)
	_encima.draw_set_transform(mano.round(), _angulo())
	_encima.draw_texture(MARTILLO, -PIVOTE)
	_encima.draw_set_transform(Vector2.ZERO)


func _chispas_de_los_golpes() -> void:
	for i in GOLPES.size():
		for k in [16, 20, 34][i]:
			var v: float = _azar.randf_range(45.0, 130.0) * (1.25 if i == 2 else 1.0)
			var ang: float = -PI * 0.5 + _azar.randf_range(-1.35, 1.35)
			_chispas.append([float(GOLPES[i]), Vector2(_azar.randf_range(-6, 6), 0), Vector2.from_angle(ang) * v,
				_azar.randf_range(0.22, 0.6)])


func _dibujar_chispas() -> void:
	var o: Vector2 = _sobre_yunque() + Vector2(2, -2 if _tumbada else -11)
	for g in GOLPES:   # el destello del choque, dos pasos
		var d: float = _t - float(g)
		if d >= 0.0 and d < 0.09:
			var l: int = 9 if d < 0.045 else 5
			for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
				for n in range(2, l):
					_encima.draw_rect(Rect2((o + dir * float(n)).round(), Vector2.ONE), FUEGO[mini(n / 3, 3)])
			_encima.draw_rect(Rect2(o - Vector2(3, 2), Vector2(6, 4)), FUEGO[0])
	for c in _chispas:
		var e: float = _t - float(c[0])
		if e < 0.0 or e > float(c[3]):
			continue
		var p: Vector2 = o + c[1] + c[2] * e + Vector2(0, 190.0) * e * e
		var u: float = e / float(c[3])
		_encima.draw_rect(Rect2(p.round(), Vector2.ONE * (2 if u < 0.3 else 1)), FUEGO[mini(int(u * 4.0), 3)])


# EL TEMPLE: un chorro de agua encima y el vapor que sube a bocanadas.
func _dibujar_temple() -> void:
	var e: float = _t - T_TEMPLE
	var o: Vector2 = _sobre_yunque()
	if e < 0.3:
		# una cortina que cae: su frente baja y su cola la sigue, con la orilla deshilachada
		for x in range(-13, 14):
			var baja: float = float((x * x * 7 + x * 13 + 400) % 9)
			var y0: float = -62.0 + maxf(e - 0.12, 0.0) * 380.0 + baja
			var y1: float = minf(-62.0 + e * 620.0 - baja * 1.5, 2.0)
			if y1 > y0:
				_encima.draw_rect(Rect2(o.x + x, floorf(o.y + y0), 1, floorf(y1 - y0)), AGUA[absi(x * 5 + 1) % 3 % 2])
	for i in 16:
		var nace: float = 0.05 + float(i) * 0.022
		var u: float = (e - nace) / 0.62
		if u < 0.0 or u >= 1.0:
			continue
		var x: float = float((i * 29) % 41) - 20.0
		var p: Vector2 = o + Vector2(x * (1.0 + u * 0.5), -u * (26.0 + float((i * 11) % 18)))
		# crece, y al final se deshace encogiendo; con su luz arriba a la izquierda
		var r: int = int((4.0 + float(i % 3) * 1.5) * minf(u * 4.0, 1.0) * (1.0 if u < 0.55 else (1.0 - u) / 0.45))
		var tono: int = mini(int(u * 3.4), 2)
		if r < 1:
			continue
		_bocanada(p.round(), r, VAPOR[tono + 1])
		_bocanada(p.round() - Vector2(1, 1), r - 1, VAPOR[tono])


func _bocanada(c: Vector2, r: int, col: Color) -> void:
	for y in range(-r, r + 1):
		var w: int = int(sqrt(float(r * r - y * y)))
		_encima.draw_rect(Rect2(c.x - w, c.y + y, w * 2 + 1, 1), col)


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
	_linea("Está en tu baúl" if _items.size() == 1 else "Las %d están en tu baúl" % _items.size(), 14, Color(0.6, 0.63, 0.7))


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
	for f in filas:
		if String(f[0]).begins_with("Ataque") or String(f[0]).begins_with("Defensa"):
			return "%s  %s" % [f[0], f[1]]
	return ""
