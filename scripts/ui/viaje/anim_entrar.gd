# ============================================================
#  anim_entrar.gd  (sin class_name: por preload)  --  METERSE POR UNA ESCALERA: tu grupo se va por ella mientras se monta lo
#  siguiente (17/12, el jefe: "asi se solucionan las pantallas de carga negras"). Vale para las de la cueva (a otro piso o
#  al pueblo) y para la caracol de la plaza (entrar en la mazmorra).
#  El sitio que dejas se desmonta en el acto, asi que el escenario es una FOTO de lo que se estaba viendo, sin los tuyos, y
#  encima andan ellos: desde donde este cada uno y, si ibais en fila, en fila por donde pisa el primero
#  (marcha_escalera.gd). Acaba en negro; el otro lado lo abre actors/player/salir_escalera.gd.
#  Solo van LOS TUYOS: al compañero se le ve quieto en la foto. El os ve a vosotros por meterse_ajeno.gd.
#  La pone y la quita Cargando. Si no hay ninguna escalera cerca (piedra de retorno, panel) no sale.
# ============================================================
extends Control

const _Marcha := preload("res://scripts/ui/viaje/marcha_escalera.gd")
const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")
const FUNDE := 0.28
const Z_BORDE := 900       # el pretil: por delante de los que ya bajan y por detras de los demas

signal ido

var _t: float = 0.0
var _marcha: RefCounted = _Marcha.new()
var _munecos: Array = []
var _mundo: Node2D
var _negro: ColorRect
var _sale: float = -1.0
var _listo: bool = false
var _sonado: bool = false


static func poner(padre: Control) -> Control:
	var arbol: SceneTree = padre.get_tree()
	var jugador := arbol.get_first_node_in_group("player") as Node2D
	if jugador == null:
		return null
	var sitio: Dictionary = _Marcha.sitio_cerca(arbol, jugador.global_position)
	if sitio.is_empty():
		return null
	var dobles: Array = []
	var cuerpos: Array = [jugador]
	if jugador.get("_sequito") != null:
		cuerpos.append_array(jugador.get("_sequito").get("_cuerpos"))
	for c in cuerpos:
		var mu = c.get("_muneco")
		if mu != null and mu.hay_dibujo() and mu.is_visible_in_tree():
			dobles.append([mu, Game.grupo.lider() if c == jugador else c.pj])
	if dobles.is_empty():
		return null
	var a: Control = load("res://scripts/ui/viaje/anim_entrar.gd").new()
	a._montar(padre, jugador.get_viewport(), sitio, dobles)
	return a


func _montar(padre: Control, vp: Viewport, sitio: Dictionary, dobles: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_marcha.preparar(sitio, dobles.map(func(d: Array) -> Vector2: return d[0].global_position))
	var fotos: Array = preload("res://scripts/ui/viaje/foto_escena.gd").hacer(vp, dobles.map(func(d: Array) -> Node: return d[0]))
	var fondo := TextureRect.new()
	fondo.texture = fotos[0]
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lamina(fondo, 0)
	_mundo = Node2D.new()
	_mundo.transform = vp.get_canvas_transform()
	add_child(_mundo)
	if sitio["plaza"]:
		var borde: Sprite2D = _Caracol.borde_puesto()
		borde.z_index = Z_BORDE
		_mundo.add_child(borde)
	for encima in fotos.slice(1):
		_lamina(encima, 2900)
	_negro = ColorRect.new()
	_negro.color = Color(0, 0, 0, 0)
	_lamina(_negro, 3000)
	padre.add_child(self)
	for d in dobles:
		_munecos.append(_doble(d[0], d[1]))
	_poner()


func _lamina(c: Control, z: int) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	add_child(c)


func _doble(real: MunecoJugador, pj: PersonajeData) -> MunecoJugador:
	var mu := MunecoJugador.new()
	_mundo.add_child(mu)
	mu.montar(pj)
	mu.z_as_relative = true
	for h in mu.get_children():
		if h is SombraSuelo:
			h.z_as_relative = true
			h.z_index = 0
	mu.tenir(pj.color, 0.0)
	mu.poner_cara(pj.textura())
	mu.scale = real.global_scale
	return mu


func terminar() -> void:
	_listo = true
	if _sale < 0.0 or _t < _sale + FUNDE:
		await ido


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	if not _sonado and _t >= _marcha.cruza_el_primero() - 0.1:
		_sonado = true
		Sonido.menus.pedir("encargo_escalera")
	if _listo and _sale < 0.0 and _t >= _marcha.acaba - 0.1:
		_sale = _t
	if _sale >= 0.0 and _t >= _sale + FUNDE:
		_sale = _t - FUNDE
		ido.emit()
	_poner()


func _poner() -> void:
	var n: int = _marcha.quienes.size()
	for k in n:
		var e: Dictionary = _marcha.como_va(k, _t)
		var mu: MunecoJugador = _munecos[_marcha.quienes[k]["i"]]
		mu.position = e["pos"]
		mu.visible = e["visto"]
		mu.modulate = Color(e["luz"], e["luz"], e["luz"])
		mu.animar(e["anim"])
		# fuera, el de mas abajo en la pantalla va delante; bajando por la caracol, tras el pretil y el mas hondo detras
		mu.z_index = Z_BORDE - 50 * (n - k) - 50
		if not e["bajando"]:
			mu.z_index = Z_BORDE + 50 + 50 * _munecos.reduce(func(s: int, o: MunecoJugador) -> int:
				return s + (1 if o.position.y < mu.position.y else 0), 0)
		for h in mu.get_children():
			if h is SombraSuelo:
				h.visible = not e["dentro"]
	_negro.color.a = 0.0 if _sale < 0.0 else ceilf(clampf((_t - _sale) / FUNDE, 0.0, 1.0) * 6.0) / 6.0
