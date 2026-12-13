# ============================================================
#  realidad_rota.gd -- EL GOLPE CON VACIO PARTE LA REALIDAD (13/12, Heraldo del Vacio; shaders/realidad_rota.gdshader). Donde da el golpe
#  se rompe LO QUE HAY EN PANTALLA y por los huecos se ve el Vacio; encima, las esquirlas que saltan (capa de pixel).
#  Versiones: 0 Cristal, 1 Tajo, 2 Agujero. 'fuerza' > 1 = mas grande (el Heraldo despierto). Sin class_name: por preload.
# ============================================================
extends Node2D

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const SHADER: Shader = preload("res://shaders/realidad_rota.gdshader")
const CELDA := SpriteLienzo.UNIDADES_POR_CELDA
const DUR := [0.85, 0.75, 0.8]
const RADIO := 20.0   # celdas

var version: int = 0
var dir: Vector2 = Vector2.RIGHT
var fuerza: float = 1.0
var _t: float = 0.0
var _mat: ShaderMaterial
var _lienzo: Node2D
var _trozos: Array = []
var _rng := RandomNumberGenerator.new()


static func crear(padre: Node, sitio: Vector2, dir_: Vector2, version_: int, semilla: int, fuerza_: float = 1.0) -> Node2D:
	var n = load("res://scripts/fx/vacio/realidad_rota.gd").new()
	n.version = version_
	n.dir = dir_.normalized() if dir_ != Vector2.ZERO else Vector2.RIGHT
	n.fuerza = fuerza_
	n.position = sitio
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES + 15
	n._rng.seed = semilla
	padre.add_child(n)
	return n


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("celda", CELDA)
	_mat.set_shader_parameter("radio", RADIO * fuerza)
	_mat.set_shader_parameter("dir", dir)
	_mat.set_shader_parameter("semilla", float(_rng.randi_range(1, 900)))
	_mat.set_shader_parameter("version", version)
	material = _mat
	# la pantalla se copia otra vez aqui, con los cuerpos ya pintados (si no, vale la copia de otro efecto mas bajo y se comia al enemigo)
	var copia := BackBufferCopy.new()
	copia.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copia.show_behind_parent = true
	add_child(copia)
	for i in int(13 * fuerza):
		var a: float = dir.angle() + _rng.randf_range(-1.1, 1.1) if i % 3 != 0 else _rng.randf_range(0.0, TAU)
		_trozos.append({"a": a, "v": _rng.randf_range(45.0, 130.0) * fuerza, "r": _rng.randf_range(0.0, 7.0), "g": _rng.randf_range(0.0, TAU),
			"w": _rng.randf_range(-9.0, 9.0), "l": _rng.randf_range(2.5, 6.0) * sqrt(fuerza), "sale": _rng.randf_range(0.0, 0.05), "vida": _rng.randf_range(0.35, 0.65)})
	_lienzo = Node2D.new()
	_lienzo.z_index = 3
	add_child(_lienzo)
	_lienzo.draw.connect(_esquirlas)
	CapaPixel.meter(_lienzo, true)


func _process(delta: float) -> void:
	_t += delta
	if _t >= DUR[version]:
		if is_instance_valid(_lienzo):
			_lienzo.queue_free()
		queue_free()
		return
	_mat.set_shader_parameter("u", _t / DUR[version])
	if is_instance_valid(_lienzo):
		_lienzo.queue_redraw()


func _draw() -> void:
	var l: float = RADIO * fuerza * CELDA * 1.9
	draw_rect(Rect2(-l, -l, l * 2.0, l * 2.0), Color.WHITE)


# Las esquirlas: trozos de cristal negro con un canto de luz. El agujero las suelta al cerrarse.
func _esquirlas() -> void:
	var t0: float = DUR[2] * 0.6 if version == 2 else 0.05
	for e in _trozos:
		var t: float = _t - t0 - float(e["sale"])
		var vida: float = e["vida"]
		if t < 0.0 or t > vida:
			continue
		var k: float = t / vida
		var d := Vector2.from_angle(e["a"])
		var p: Vector2 = d * (float(e["r"]) + float(e["v"]) * vida * (1.0 - pow(1.0 - k, 2.2)) * 0.6) + Vector2(0, 10.0 * k * k)
		esquirla(_lienzo, p, float(e["g"]) + float(e["w"]) * t, float(e["l"]) * (1.0 - 0.6 * k * k), k)


static func esquirla(ci: CanvasItem, p: Vector2, giro: float, l: float, k: float) -> void:
	var x := Vector2.from_angle(giro)
	var y := x.orthogonal()
	var punta: Vector2 = p + x * l
	var cola: Vector2 = p - x * l * 0.7
	ci.draw_colored_polygon(PackedVector2Array([punta + x, p + y * (l * 0.45 + 1.0), cola - x, p - y * (l * 0.45 + 1.0)]), Ab.VIOLETA if k < 0.6 else Ab.CARNE)
	ci.draw_colored_polygon(PackedVector2Array([punta, p + y * l * 0.4, cola]), Ab.NEGRO)
	ci.draw_colored_polygon(PackedVector2Array([punta, p - y * l * 0.4, cola]), Ab.LILA if k < 0.25 else Ab.AZUL)
