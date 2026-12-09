# ============================================================
#  ruinas_gacha.gd  (sin class_name: por preload)  --  ABRIR EL BOTIN DE LAS RUINAS (fase 6d, 09/12)
#  El jefe: "en plan gacha bien god", "la gema roja del centro que brille como lo del libro del gacha: empieza en blanco y
#  sube de color segun la rareza".
#   1. EL SACO entra en el medio de la pantalla, sobre un velo oscuro.
#   2. EL SELLO late y SUBE DE COLOR escalon a escalon: blanco de vela (como gacha_ritual.LUZ_VELA) y luego cada rareza
#      hasta la de la pieza, con el saco temblando mas a cada escalon. El color es toda la informacion: el jugador aprende
#      que si pasa del morado, pica.
#   3. EL FOGONAZO del color, que tapa el corte (como el del libro).
#   4. EL CARRETE: pasan piezas de equipo y frena en la que ha salido; su nombre, su rareza y su tier.
#  Se salta con un clic (al final de golpe); otro clic la cierra. Lo que ha salido ya lo decidio la sala
#  (net_ruinas_botin): esta pantalla solo lo enseña.
# ============================================================
extends Control

const _Retrato := preload("res://scripts/ui/retrato_pieza.gd")
const _Brillo := preload("res://scripts/ui/brillo_pixel.gd")   # (09/12, el jefe) los brillos, en pixel art
const SACO := "res://assets/sprites/equipo/herramienta/botin_ruinas.png"
const LUZ_VELA := Color(1.0, 0.94, 0.80)
const SELLO := Vector2(20.5, 15.0)   # el sello en el dibujo del saco (tools/arte_botin_ruinas.py), de 32x32
const ESC_SACO := 7.0    # px de pantalla por px de arte (ENTERO)
const LIENZO := 80       # el lienzo del saco y su luz, en px de arte (el saco de 32 en el medio)
const HALO := 48         # el de la pieza del final
const ESC_HALO := 5.0
const T_ENTRA := 0.6
const T_PASO := 0.55     # cada escalon de color
const T_FOGONAZO := 0.7
const T_CARRETE := 1.8
const N_CARRETE := 16    # piezas que pasan (la buena es la penultima)
const HUECO := 150.0     # de pieza a pieza en el carrete
const CAJA := 110.0

var _item: Resource
var _rareza: int = 0
var _t: float = 0.0
var _pasos: int = 1
var _saco: Image          # el dibujo del saco (RGBA8)
var _lienzo: Image
var _tex: ImageTexture
var _halo: Image
var _tex_halo: ImageTexture
var _carrete: Array = []   # TextureRect
var _nombre: Label
var _pie: Label
var _fin: bool = false


static func lanzar(tree: SceneTree, item: Resource, rareza: int, bases: Array) -> void:
	var capa := CanvasLayer.new()
	capa.layer = 120
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(capa)
	var g = (load("res://scripts/ui/ruinas_gacha.gd") as Script).new()
	capa.add_child(g)
	g._montar(item, rareza, bases)


func _montar(item: Resource, rareza: int, bases: Array) -> void:
	_item = item
	_rareza = rareza
	_pasos = rareza + 1   # de blanco a la comun, y asi hasta la suya
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_saco = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	if ResourceLoader.exists(SACO):
		var im: Image = (load(SACO) as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_saco = im
	_lienzo = Image.create(LIENZO, LIENZO, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_lienzo)
	_halo = Image.create(HALO, HALO, false, Image.FORMAT_RGBA8)
	_tex_halo = ImageTexture.create_from_image(_halo)
	_montar_carrete(bases)
	_nombre = _etiqueta(34)
	_pie = _etiqueta(18)
	_pie.text = "Clic para cerrar"


func _etiqueta(tam: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.visible = false
	add_child(l)
	return l


# Las piezas del carrete: de relleno, de las mismas plantillas que puede dar un botin y del mismo tier; la buena, la
# penultima (asi se ve llegar una mas detras y no parece que se acaba la cinta).
func _montar_carrete(bases: Array) -> void:
	var tier: int = maxi(1, int(Game.desgaste.meta_de(_item).get("tier", 1))) if _item != null else 1
	var todas: Array = []
	for g in bases:
		todas.append_array(g)
	for i in N_CARRETE:
		var it: Resource = _item
		if i != N_CARRETE - 2 and not todas.is_empty():
			it = Game.objetos.crear_item(load(String(todas[randi() % todas.size()])), tier, 0, {}, false)
		var tr: TextureRect = _Retrato.nodo()
		var r: Dictionary = _Retrato.de(it, tier, 0) if it != null else {}
		tr.texture = r.get("tex", null)
		tr.material = r.get("material", null)
		tr.set_meta("esc", _Retrato.ESC)
		tr.visible = false
		add_child(tr)
		_carrete.append(tr)


func _t_fogonazo() -> float:
	return T_ENTRA + T_PASO * _pasos


func _t_carrete() -> float:
	return _t_fogonazo() + T_FOGONAZO


func _t_total() -> float:
	return _t_carrete() + T_CARRETE


func _process(d: float) -> void:
	if not _fin:
		_t += d
		if _t >= _t_total():
			_acabar()
	_colocar_carrete()
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed):
		return
	accept_event()
	if _fin:
		get_parent().queue_free()
	else:
		_t = _t_total()
		_acabar()


func _unhandled_input(ev: InputEvent) -> void:
	if _fin and ev.is_action_pressed("ui_cancel"):
		get_parent().queue_free()


func _acabar() -> void:
	_fin = true
	var col: Color = Upgrades.rareza_color(_rareza)
	_nombre.text = "%s  ·  %s  ·  T%d" % [String(_item.get("nombre")) if _item != null else "?",
		Upgrades.rareza_nombre(_rareza), maxi(1, int(Game.desgaste.meta_de(_item).get("tier", 1))) if _item != null else 1]
	_nombre.add_theme_color_override("font_color", col)
	for l in [_nombre, _pie]:
		l.visible = true
		l.size = Vector2(size.x, 50)
	_nombre.position = Vector2(0, size.y * 0.5 + CAJA * 0.5 + 30)
	_pie.position = Vector2(0, size.y - 60)


# El color del sello en el momento t: blanco de vela y luego cada rareza (comun, poco comun...) hasta la suya, un escalon
# cada T_PASO. Cambia DE GOLPE (en pixel no hay fundidos): el salto lo marcan las estrellas.
func _color_sello(t: float) -> Color:
	var u: float = (t - T_ENTRA) / T_PASO
	if u < 0.0:
		return LUZ_VELA
	if u >= float(_pasos):
		return Upgrades.rareza_color(_rareza)
	var j: int = int(u)
	return LUZ_VELA if j == 0 else Upgrades.rareza_color(j - 1)


func _draw() -> void:
	var centro := (size * 0.5).round()
	var entra: float = clampf(_t / T_ENTRA, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.82 * entra), true)
	var col: Color = _color_sello(_t)
	var fogo: float = _t - _t_fogonazo()
	if fogo < T_FOGONAZO:
		_dibujar_saco(centro, entra, col)
	if _t >= _t_carrete():
		_dibujar_halo(centro, Upgrades.rareza_color(_rareza))
	if fogo >= 0.0 and fogo < T_FOGONAZO:
		var f: float = clampf(fogo / T_FOGONAZO, 0.0, 1.0)
		var a: float = (1.0 - absf(f * 2.0 - 1.0)) * 0.95   # sube y baja: tapa el cambio de saco a carrete
		draw_rect(Rect2(Vector2.ZERO, size), Color(col.r, col.g, col.b, snappedf(a, 0.25)), true)   # a escalones


# EL SACO Y SU LUZ, en un lienzo de LIENZO px de arte ampliado por ESC_SACO: la luz sale del sello (aura por escalones y
# rayos que giran a saltos), el sello cambia de color en sus propios pixeles y en cada escalon saltan estrellas.
func _dibujar_saco(centro: Vector2, entra: float, col: Color) -> void:
	var u: float = clampf((_t - T_ENTRA) / (T_PASO * _pasos), 0.0, 1.0)
	var j: int = int((_t - T_ENTRA) / T_PASO) if _t > T_ENTRA else -1
	var paso: float = fposmod((_t - T_ENTRA) / T_PASO, 1.0) if _t > T_ENTRA else 1.0
	_lienzo.fill(Color(0, 0, 0, 0))
	var off := Vector2i((LIENZO - 32) / 2, (LIENZO - 32) / 2)
	# tiembla a pixeles enteros, mas cuanto mas arriba va
	if absf(sin(_t * 40.0)) > 0.55:
		off.x += int(round(sin(_t * 53.0) * (u * 2.0)))
	var sello := Vector2(off) + SELLO
	if _t > T_ENTRA:
		var golpe: float = maxf(0.0, 1.0 - paso * 3.0)   # el tiron de cada escalon
		var radio: float = 9.0 + u * 20.0 + golpe * 5.0
		_Brillo.aura(_lienzo, sello, radio, 0.45 + u * 0.6 + golpe * 0.3, col, _t * 1.2, 8, radio * 1.5)
	_lienzo.blend_rect(_saco, Rect2i(0, 0, 32, 32), off)
	_Brillo.recolorear(_lienzo, Rect2i(off + Vector2i(17, 11), Vector2i(8, 8)), col, paso < 0.2 or sin(_t * 11.0) > 0.75)
	if j >= 0 and paso < 0.4:   # las estrellas del salto: una en el sello y tres alrededor
		var brazo: int = 1 + int((0.4 - paso) * 7.5)
		_Brillo.estrella(_lienzo, Vector2i(sello.floor()), brazo, col)
		for k in 3:
			var ang: float = float(j) * 2.4 + float(k) * TAU / 3.0
			var p: Vector2 = sello + Vector2(cos(ang), sin(ang)) * (9.0 + float((j + k) % 3) * 3.0)
			_Brillo.estrella(_lienzo, Vector2i(p.floor()), maxi(brazo - 1, 1), col)
	_tex.update(_lienzo)
	var lado: float = float(LIENZO) * ESC_SACO
	var caida: float = snappedf((1.0 - entra) * -220.0, ESC_SACO)
	draw_texture_rect(_tex, Rect2(centro - Vector2(lado, lado) * 0.5 + Vector2(0, caida), Vector2(lado, lado)), false,
		Color(1, 1, 1, snappedf(entra, 0.25)))


# LA LUZ DE LA PIEZA DEL FINAL, en pixel como la del saco: aura y rayos lentos; cuando se para, su marco y estrellas en las
# esquinas que se encienden por turnos.
func _dibujar_halo(centro: Vector2, col: Color) -> void:
	var u: float = clampf((_t - _t_carrete()) / T_CARRETE, 0.0, 1.0)
	_halo.fill(Color(0, 0, 0, 0))
	var c := Vector2(HALO, HALO) * 0.5
	_Brillo.aura(_halo, c, 17.0 + sin(_t * 4.0) * 1.5, 0.55 + u * 0.35, col, _t * 0.6, 8, 24.0)
	if u >= 1.0:
		var r := Rect2i(9, 9, 30, 30)
		_Brillo.marco(_halo, r, col.lerp(Color.WHITE, 0.4))
		var esquinas: Array = [r.position, Vector2i(r.end.x - 1, r.position.y), r.end - Vector2i.ONE, Vector2i(r.position.x, r.end.y - 1)]
		_Brillo.estrella(_halo, esquinas[int(_t * 3.0) % 4], 2, col)
	_tex_halo.update(_halo)
	var lado: float = float(HALO) * ESC_HALO
	draw_texture_rect(_tex_halo, Rect2(centro - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false)


# El carrete corre de derecha a izquierda y frena (curva de salida) hasta dejar la buena en el medio.
func _colocar_carrete() -> void:
	var ver: bool = _t >= _t_carrete()
	var u: float = clampf((_t - _t_carrete()) / T_CARRETE, 0.0, 1.0)
	var frena: float = 1.0 - pow(1.0 - u, 3.0)
	var recorre: float = float(N_CARRETE - 2) * HUECO
	var centro := size * 0.5
	for i in _carrete.size():
		var tr: TextureRect = _carrete[i]
		var x: float = centro.x + float(i) * HUECO - recorre * frena
		tr.visible = ver and tr.texture != null and x > -CAJA and x < size.x + CAJA
		if tr.visible:
			_Retrato.encajar(tr, Vector2(x, centro.y), CAJA if i == N_CARRETE - 2 and u >= 1.0 else CAJA * 0.8)
			var lejos: float = absf(x - centro.x) / (size.x * 0.5)
			tr.modulate = Color(1, 1, 1, clampf(1.2 - lejos, 0.15, 1.0))
