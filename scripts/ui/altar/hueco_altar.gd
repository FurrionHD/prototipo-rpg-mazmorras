# ============================================================
#  hueco_altar.gd -- LA ANIMACION DE "ACTUALIZAR ESTADO" EN EL MENU DEL ALTAR (18/12).
#  El jefe: "que se vea un pequeño hueco aqui (alrededor del muñeco) para que se vea el fondo, que simplemente se
#  enciendan las runas y se vea como suben las barras con un poco de movimiento, como cuando bajan; reutilizamos sonidos".
#  Como va:
#   - en el fondo del menu se abre un OVALO (shaders/hueco_menu.gdshader) alrededor del muñeco y por el se ve el pueblo:
#     una camara propia pone el circulo de runas (runas_altar.gd) justo debajo de sus pies y a su tamaño;
#   - mientras, los cuerpos de tu grupo no se ven (solo en tu pantalla): asi no sale nadie dos veces;
#   - las 5 runas se encienden moradas una a una (con su sonido, "altar_runa"), luego el anillo;
#   - las barras suben con su movimiento (barra_basica.animar), una detras de otra, y suena cada una QUE SUBE
#     ("altar_barra_sube");
#   - se apagan las runas, se cierra el ovalo y vuelve tu camara.
#  Vale para cualquiera del grupo (no depende de donde este tu personaje). Sin class_name: se usa por preload.
# ============================================================
extends Node

const _Runas = preload("res://scripts/town/runas_altar.gd")
const _Barra = preload("res://scripts/ui/altar/barra_basica.gd")
const SHADER := preload("res://shaders/hueco_menu.gdshader")

const ABRE := 0.3
const RUNA_T := [0.35, 0.75, 1.15, 1.55, 1.95]   # (18/12, el jefe: "van muy rapido; un poco mas lentas, como al subir")
const ANILLO := 2.15
const BARRAS := 2.3                 # empiezan a subir

var _t: float = 0.0
var _menu: Node
var _bg: ColorRect
var _mat: ShaderMaterial
var _cam: Camera2D
var _cam_antes: Camera2D
var _runas: Node2D
var _ocultos: Array = []
var _n: int = 6
var _suben: Array = []
var _repintar: Callable
var _cierra: float = 9.0
var _barras_lanzadas := false
var _listo := false
var _mu: Node2D                     # el muñeco del menu: brilla con cada barra que sube
var _motas: Control                 # las motas doradas que le suben alrededor
var _semillas: Array = []           # [x (-1..1), nace, velocidad, tamaño]
const C_MORADA := Color(0.80, 0.55, 1.0)
const BRILLA := false   # (18/12, el jefe: "quizas solo con las motas queda mejor que brillando el tambien")
const C_ORO := [Color(1.0, 0.97, 0.80), Color(1.0, 0.84, 0.42), Color(0.92, 0.62, 0.24)]


# 'menu' = el altar_menu; 'suben' = por fila, true si esa basica sube; 'repintar' = como redibuja sus barras.
static func lanzar(menu: Node, root: Control, suben: Array, repintar: Callable) -> Node:
	var n: Node = load("res://scripts/ui/altar/hueco_altar.gd").new()
	n._menu = menu
	n._bg = root.get_child(0) as ColorRect
	n._suben = suben
	n._n = suben.size()
	n._repintar = repintar
	menu.add_child(n)
	# las barras, quietas en lo de antes hasta que les toque
	_Barra.animar(root, 1.0e6, suben.size(), repintar)
	return n


func _ready() -> void:
	_runas = _Runas.de(get_tree())
	_cierra = BARRAS + _Barra.total(_n) + 0.35
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	if _bg != null:
		_bg.material = _mat
	# El muñeco del menu ya se ha colocado (su caja tiene tamaño) un par de fotogramas despues del rebuild.
	await get_tree().process_frame
	await get_tree().process_frame
	_montar_camara()
	_listo = true


func _montar_camara() -> void:
	var caja: Control = _menu.get("_caja_muneco") as Control
	var mu: Node2D = null
	if caja != null:
		for c in caja.get_children():
			if c is MunecoJugador:
				mu = c
	if mu == null or _runas == null:
		return
	var esc: float = mu.scale.x
	_mu = mu
	_montar_motas(caja, mu, esc)
	var s: Vector2 = caja.get_global_transform_with_canvas() * mu.position   # el nodo del muñeco, en pantalla
	var vista: Vector2 = get_viewport().get_visible_rect().size
	_cam_antes = get_viewport().get_camera_2d()
	_cam = Camera2D.new()
	_cam.zoom = Vector2(esc, esc)
	get_tree().current_scene.add_child(_cam)
	var nodo_mundo: Vector2 = _Runas.centro() - Vector2(0, PoseJugador.PIES_BAJO_NODO)
	_cam.global_position = nodo_mundo + (vista * 0.5 - s) / esc
	_cam.make_current()
	# el ovalo, centrado en su cuerpo
	_mat.set_shader_parameter("tam", _bg.size)
	# centrado en sus pies (alli esta el circulo de runas) y con sitio para verlo entero
	# (18/12, el jefe con un dibujo) un ovalo ALTO que le envuelve entero: de encima de la cabeza a debajo del circulo
	var arriba: float = s.y - (PoseJugador.ALTO_MUNDO - PoseJugador.PIES_BAJO_NODO + 14.0) * esc
	var abajo: float = s.y + (PoseJugador.PIES_BAJO_NODO + _Runas.R.y + 12.0) * esc
	# (y que el tramado no se coma las runas: mas ancho y con lo ancho mas abajo, a la altura del circulo)
	var ry: float = (abajo - arriba) * 0.5
	_mat.set_shader_parameter("centro", Vector2(s.x, (arriba + abajo) * 0.5 + ry * 0.12))
	_mat.set_shader_parameter("radio", Vector2((_Runas.R.x + 30.0) * esc, ry * 1.1))
	_mat.set_shader_parameter("borde", 0.22)
	# los cuerpos de tu grupo, fuera de la vista mientras tanto
	var jug: Node = get_tree().get_first_node_in_group("player")
	if jug != null:
		_ocultar(jug)
		var seq: Node = jug.get("_sequito") as Node
		if seq != null:
			for c in seq.get("_cuerpos"):
				_ocultar(c)


func _ocultar(cuerpo: Node) -> void:
	var mu = cuerpo.get("_muneco")
	if mu is CanvasItem and (mu as CanvasItem).visible:
		(mu as CanvasItem).visible = false
		_ocultos.append(mu)
	var nombre = cuerpo.get("_nombre")
	if nombre is CanvasItem and (nombre as CanvasItem).visible:
		(nombre as CanvasItem).visible = false
		_ocultos.append(nombre)


static func _esc(x: float, n: float) -> float:
	return ceilf(clampf(x, 0.0, 1.0) * n) / n


func _process(delta: float) -> void:
	if not _listo:
		return
	var antes: float = _t
	_t += minf(delta, 0.05)
	# el ovalo: se abre al empezar y se cierra al acabar, a escalones
	var abre: float = _esc(_t / ABRE, 5.0)
	if _t > _cierra:
		abre = 1.0 - _esc((_t - _cierra) / ABRE, 5.0)
	_mat.set_shader_parameter("abre", abre)
	# las runas
	for i in RUNA_T.size():
		if antes < float(RUNA_T[i]) and _t >= float(RUNA_T[i]):
			Sonido.menus.pedir("altar_runa")
	if _runas != null and is_instance_valid(_runas):
		var apaga: float = 1.0 - _esc((_t - _cierra) / ABRE, 4.0) if _t > _cierra else 1.0
		for i in _Runas.N:
			_runas.luz[i] = _esc((_t - float(RUNA_T[i])) / 0.25, 3.0) * apaga
		_runas.anillo = _esc((_t - ANILLO) / 0.25, 3.0) * apaga
		var lat: float = 0.0
		for rt in RUNA_T:
			var d: float = _t - float(rt)
			if d >= 0.0 and d < 0.35:
				lat = maxf(lat, 1.0 - d / 0.35)
		_runas.latido = _esc(lat, 3.0)
		_runas.refrescar()
	_brillo()
	# las barras
	if not _barras_lanzadas and _t >= BARRAS:
		_barras_lanzadas = true
		_Barra.animar(_bg.get_parent(), 0.0, _n, _repintar)
		_Barra.sonar(_bg.get_parent(), 0.0, _suben, "altar_barra_sube")
	if _t >= _cierra + ABRE + 0.05:
		_acabar()


func _exit_tree() -> void:
	_acabar()


var _acabado := false


# (18/12, el jefe: "algun tipo de brillo al personaje cuando le suban las stats, o mientras") Con cada barra QUE SUBE,
# un fogonazo dorado que se apaga a escalones; y mientras suben, motas doradas en pixel subiendo a su alrededor.
func _brillo() -> void:
	if _mu == null or not is_instance_valid(_mu):
		return
	var f: float = 0.0
	for i in _suben.size():
		if not bool(_suben[i]):
			continue
		var d: float = _t - (BARRAS + float(i) * _Barra.ESCALON + _Barra.DURA * 0.6)
		if d >= 0.0 and d < 0.35:
			f = maxf(f, 1.0 - _esc(d / 0.35, 4.0))
	if BRILLA:
		_mu.modulate = Color(1.0 + 0.9 * f, 1.0 + 0.75 * f, 1.0 + 0.35 * f)
	if _motas != null:
		_motas.queue_redraw()


func _montar_motas(caja: Control, mu: Node2D, esc: float) -> void:
	_motas = Control.new()
	_motas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_motas.z_index = 3000   # por ENCIMA del muñeco (sus capas van con z alta): tambien le pasan por delante
	caja.add_child(_motas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var fin: float = BARRAS + _Barra.total(_n)
	for i in 44:
		# (18/12, el jefe: "que parezca que surgen desde la zona de las runas, para que tenga mas coherencia visual")
		# nacen DENTRO del circulo de runas, en el suelo: [x, nace, velocidad, tamaño, y] (x, y en el ovalo, -1..1)
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf())
		_semillas.append([cos(a) * r, rng.randf_range(BARRAS - 0.1, fin - 0.2), rng.randf_range(0.6, 1.1),
			float(rng.randi_range(1, 2)), sin(a) * r])
	var suelo: Vector2 = mu.position + Vector2(0, PoseJugador.PIES_BAJO_NODO * esc)   # el centro del circulo
	var p: float = maxf(3.0, roundf(esc))   # el pixel del muñeco
	_motas.draw.connect(func() -> void:
		for m in _semillas:
			var d: float = _t - float(m[1])
			var dura: float = 0.9 / float(m[2])
			if d < 0.0 or d > dura:
				continue
			var u: float = d / dura
			if u > 0.7 and int(_t * 20.0) % 2 == 0:
				continue
			var x: float = float(m[0]) * _Runas.R.x * esc
			var y: float = float(m[4]) * _Runas.R.y * esc - u * PoseJugador.ALTO_MUNDO * 1.1 * esc
			var q: Vector2 = ((suelo + Vector2(x, y)) / p).floor() * p
			# moradas al salir de las runas y doradas al subir (a escalones)
			var col: Color = C_MORADA if u < 0.25 else C_ORO[mini(2, int((u - 0.25) / 0.75 * 3.0))]
			_motas.draw_rect(Rect2(q, Vector2(p, p) * float(m[3])), col))


func _acabar() -> void:
	if _acabado:
		return
	_acabado = true
	if _bg != null and is_instance_valid(_bg):
		_bg.material = null
	if _mu != null and is_instance_valid(_mu):
		_mu.modulate = Color.WHITE
	if _motas != null and is_instance_valid(_motas):
		_motas.queue_free()
	for o in _ocultos:
		if is_instance_valid(o):
			(o as CanvasItem).visible = true
	if _runas != null and is_instance_valid(_runas):
		for i in _Runas.N:
			_runas.luz[i] = 0.0
		_runas.anillo = 0.0
		_runas.latido = 0.0
		_runas.refrescar()
	if _cam_antes != null and is_instance_valid(_cam_antes):
		_cam_antes.make_current()
	if _cam != null and is_instance_valid(_cam):
		_cam.queue_free()
	if _barras_lanzadas == false and _bg != null and is_instance_valid(_bg):
		_Barra.animar(_bg.get_parent(), 0.0, _n, _repintar)   # que no se queden quietas si se corta antes
	if is_inside_tree():
		queue_free()
