# HERRAMIENTA (CON VENTANA, EN VIVO): EL TAPON DE LAS RUINAS EN UNA PARED DE VERDAD (09/12, el jefe: "habra que verlo bien
# en una pared de verdad para ver la apertura"). La sala de cueva con la ROCA SUAVE del juego y dos tapones: uno en la pared
# de ARRIBA (se abre de izquierda a derecha desde el centro) y otro en la de la DERECHA, delante del pasillo de las ruinas
# (se abre de arriba a abajo desde el centro). En bucle: quieto, TIEMBLA (la camara, polvo y la raja), SE ABRE desde el
# centro hacia los lados, se queda abierto y se vuelve a cerrar. La roca no es un dibujo: es el campo de la roca suave
# mezclado entre el de la pared cerrada y el de la abierta, punto a punto, por la distancia al centro del tapon.
#   py -3.14 tools/arte_ruinas_ideas.py
#   godot --path . res://tools/lamina_tapon.tscn [-- A|B|C]   (se cierra con la ventana)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const RS := preload("res://scripts/world/piso/roca_suave.gd")
const ANCHO := 38
const ALTO := 18
const RUINA := Vector2i(18, 6)
const NORTE := Rect2i(7, 1, 3, 6)     # el pasillo de arriba (celdas), cerrado por el tapon
const ESTE := Rect2i(15, 10, 3, 3)    # el de la derecha, hacia las ruinas
# (09/12, "mezclado con ladrillo") lo que se abre de verdad es el MARCO: el hueco y un muro de ladrillo a cada lado
const MARCO_NORTE := Rect2i(6, 1, 5, 6)
const MARCO_ESTE := Rect2i(15, 9, 3, 5)
const Fractura := preload("res://scripts/fx/ruina_fractura.gd")
const P := RS.PUNTOS

# El bucle (segundos): quieto, tiembla, se abre, abierto, se cierra.
const T_QUIETO := 1.0
const T_TIEMBLA := 2.4
const T_ABRE := 3.2   # (09/12, el jefe: "que la apertura sea mas lenta")
const T_ABIERTO := 2.0
const T_CIERRA := 2.0

var _mat: ShaderMaterial
var _fc := PackedFloat32Array()
var _fo := PackedFloat32Array()
var _w: int = 0
var _h: int = 0
var _img: Image
var _tex: ImageTexture
var _cam: Camera2D
var _t: float = 0.0
var _rajas: Array = []   # las fracturas (scripts/fx/ruina_fractura.gd)
var _polvo: Array[CPUParticles2D] = []
var _piedras: Array[CPUParticles2D] = []   # cascotes mientras se abre
var _base_cam := Vector2.ZERO


func _ready() -> void:
	_montar.call_deferred()


func _solido(abierto: bool) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(ANCHO * ALTO)
	for y in ALTO:
		for x in ANCHO:
			var c := Vector2i(x, y)
			var muro: bool = x >= RUINA.x or c.y < 7 or c.x < 3 or c.y >= ALTO - 2 or c.x >= 15
			if abierto and (MARCO_NORTE.has_point(c) or MARCO_ESTE.has_point(c)):
				muro = false
			s[y * ANCHO + x] = 1 if muro else 0
	return s


func _a_floats(img: Image) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(_w * _h)
	for y in _h:
		for x in _w:
			f[y * _w + x] = img.get_pixel(x, y).r
	return f


func _montar() -> void:
	var v: String = "A"
	for a in OS.get_cmdline_user_args():
		if a in ["A", "B", "C"]:
			v = a
	var cerrado := _solido(false)
	C.cueva(self, ANCHO, ALTO, func(c: Vector2i) -> bool: return cerrado[c.y * ANCHO + c.x] == 1, 4321, "roca")
	var rect := find_child("RocaSuave", true, false) as ColorRect
	_mat = rect.material as ShaderMaterial
	_w = ANCHO * P
	_h = ALTO * P
	_fc = _a_floats(RS.campo(ANCHO, ALTO, cerrado))
	_fo = _a_floats(RS.campo(ANCHO, ALTO, _solido(true)))
	_img = Image.create(_w, _h, false, Image.FORMAT_L8)
	_tex = ImageTexture.create_from_image(RS.campo(ANCHO, ALTO, cerrado))
	_mat.set_shader_parameter("campo", _tex)
	var s := Sprite2D.new()   # las ruinas detras del tapon de la derecha
	s.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(
		"res://material/mazmorra/ruinas/ruina_%s.png" % v)))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(C.ARTE, C.ARTE)
	s.position = Vector2(RUINA) * C.CEL
	s.z_index = 3
	add_child(s)
	C.muneco(self, Vector2(10.5, 12.0) * C.CEL)
	# la raja y el polvo de cada tapon: la raja va por el eje por donde se parte
	_marco("marco_norte_" + v, MARCO_NORTE)
	_marco("marco_este_" + v, MARCO_ESTE)
	_fractura(Vector2(8.5, 4.4) * C.CEL, Vector2.UP, 2.4 * C.CEL, 11)      # la de arriba se parte en vertical
	_fractura(Vector2(16.4, 11.5) * C.CEL, Vector2.RIGHT, 1.5 * C.CEL, 23)  # la de la derecha, en horizontal
	_nube(Vector2(8.5, 6.8) * C.CEL, Vector2(1.4, 0.2) * C.CEL)
	_nube(Vector2(15.3, 11.5) * C.CEL, Vector2(0.2, 1.4) * C.CEL)
	_cam = Camera2D.new()
	add_child(_cam)
	_cam.make_current()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var tam := Vector2(ANCHO, ALTO) * C.CEL
	_base_cam = tam * 0.5
	var z: float = minf(vp.x / tam.x, vp.y / tam.y)
	_cam.zoom = Vector2(z, z)
	_cam.global_position = _base_cam


# el marco de ladrillo, DEBAJO de la roca (z 1): se ve segun la roca se retira
func _marco(nombre: String, r: Rect2i) -> void:
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(
		"res://material/mazmorra/ruinas/%s.png" % nombre)))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(C.ARTE, C.ARTE)
	s.position = Vector2(r.position) * C.CEL
	s.z_index = 1
	add_child(s)


func _fractura(centro: Vector2, eje: Vector2, largo: float, semilla: int) -> void:
	var f = Fractura.new()
	f.z_index = 4
	add_child(f)
	f.montar(centro, eje, largo, semilla)
	_rajas.append(f)


func _nube(pos: Vector2, caja: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 30
	p.amount = 110
	p.lifetime = 1.4
	p.emitting = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = caja
	p.direction = Vector2(0, 1)
	p.spread = 60.0
	p.gravity = Vector2(0, 160)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 6.0
	p.color = Color(0.62, 0.58, 0.68, 0.8)
	add_child(p)
	_polvo.append(p)
	var q := p.duplicate() as CPUParticles2D
	q.amount = 26
	q.lifetime = 0.8
	q.scale_amount_min = 4.0
	q.scale_amount_max = 7.0
	q.gravity = Vector2(0, 420)
	q.initial_velocity_min = 30.0
	q.initial_velocity_max = 90.0
	q.spread = 80.0
	q.color = Color(0.22, 0.2, 0.27)
	q.emitting = false
	add_child(q)
	_piedras.append(q)


func _process(d: float) -> void:
	if _mat == null:
		return
	_t = fmod(_t + d, T_QUIETO + T_TIEMBLA + T_ABRE + T_ABIERTO + T_CIERRA)
	var abre: float = 0.0
	var tiembla: float = 0.0
	var t: float = _t
	if t < T_QUIETO:
		pass
	elif t < T_QUIETO + T_TIEMBLA:
		tiembla = (t - T_QUIETO) / T_TIEMBLA
	elif t < T_QUIETO + T_TIEMBLA + T_ABRE:
		var u: float = (t - T_QUIETO - T_TIEMBLA) / T_ABRE
		abre = u * u * (3.0 - 2.0 * u)   # arranca despacio, va y frena
		tiembla = 1.0 - u * 0.4
	elif t < T_QUIETO + T_TIEMBLA + T_ABRE + T_ABIERTO:
		abre = 1.0
	else:
		var u: float = (t - T_QUIETO - T_TIEMBLA - T_ABRE - T_ABIERTO) / T_CIERRA
		abre = 1.0 - u * u * (3.0 - 2.0 * u)
		tiembla = 0.6
	# el temblor: la camara a saltos de pixel
	var f: float = 7.0 * tiembla   # ("mas temblor")
	_cam.global_position = _base_cam + Vector2(randf_range(-f, f), randf_range(-f, f)).round()
	var crece: float = 0.0
	if t >= T_QUIETO and t < T_QUIETO + T_TIEMBLA:
		crece = (t - T_QUIETO) / T_TIEMBLA
	elif abre > 0.0 and t < T_QUIETO + T_TIEMBLA + T_ABRE:
		crece = 1.0
	for r in _rajas:
		r.progreso = crece
		r.modulate.a = clampf(1.0 - abre * 2.5, 0.0, 1.0)   # al abrirse, la grieta se la lleva la roca
	for p in _polvo:
		p.emitting = tiembla > 0.1
	for q in _piedras:
		q.emitting = abre > 0.02 and abre < 0.97
	_pintar(abre)


# El campo de la roca: el de la pared cerrada, y donde ya se ha abierto (cerca del eje del tapon), el de la abierta.
func _pintar(abre: float) -> void:
	var f := _fc.duplicate()
	if abre > 0.0:
		_mezclar(f, MARCO_NORTE, true, abre)
		_mezclar(f, MARCO_ESTE, false, abre)
	for y in _h:
		for x in _w:
			var v: float = f[y * _w + x]
			_img.set_pixel(x, y, Color(v, v, v))
	_tex.update(_img)


# horizontal = el tapon se parte en vertical y cada mitad se va a un lado (izquierda/derecha); si no, arriba/abajo.
func _mezclar(f: PackedFloat32Array, r: Rect2i, horizontal: bool, abre: float) -> void:
	var zona := r.grow(2)
	var eje: float = (r.position.x + r.size.x * 0.5) if horizontal else (r.position.y + r.size.y * 0.5)
	var medio: float = (r.size.x if horizontal else r.size.y) * 0.5 + 1.0
	for py in range(maxi(0, zona.position.y * P), mini(_h, zona.end.y * P)):
		for px in range(maxi(0, zona.position.x * P), mini(_w, zona.end.x * P)):
			var c: float = (float(px) + 0.5) / P if horizontal else (float(py) + 0.5) / P
			var o: float = clampf((abre * medio - absf(c - eje)) / 0.8 + 0.5, 0.0, 1.0)
			var i: int = py * _w + px
			f[i] = lerpf(f[i], _fo[i], o)
