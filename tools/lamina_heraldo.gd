# HERRAMIENTA (CON VENTANA). EL ASPECTO DEL HERALDO DEL VACIO (13/12), en movimiento y con MUÑECOS DE VERDAD, para su visto bueno:
#   1) la corona, la capa y el arma de Vacio, de frente, de lado y de espaldas   2) las tres versiones del golpe que parte la
#   realidad (Cristal, Tajo, Agujero), a su velocidad y despacio   3) El Heraldo despierta: seis golpes llenan la corona.
#   python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 60 res://tools/lamina_heraldo.tscn
extends "res://tools/lamina_suelos_magia.gd"

const _TRota := preload("res://scripts/fx/vacio/realidad_rota.gd")
const VERS := ["1. CRISTAL", "2. TAJO", "3. AGUJERO"]
var _texto: Label
var _cosas: Array = []


func _ready() -> void:
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4.6, 4.6)
	add_child(cam)
	cam.make_current()
	var capa := CanvasLayer.new()
	add_child(capa)
	_texto = Label.new()
	_texto.position = Vector2(30, 20)
	_texto.add_theme_font_size_override("font_size", 28)
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto.add_theme_constant_override("outline_size", 8)
	capa.add_child(_texto)
	_video.call_deferred()


func _arma(tipo: String) -> WeaponData:
	var ver = load("res://tools/ver_imbuiciones.gd").new()
	var a: WeaponData = ver._arma_de_tipo(tipo)
	ver.free()
	return a


# un muñeco con su arma, en guardia, con el manto del Vacio puesto
func _heraldo(pies: Vector2, mira: Vector2, arma: String, con_manto: bool = true) -> Dictionary:
	var pj: PersonajeData = Game.grupo.lider()
	pj.equipped_off = null
	pj.equipped_main = _arma(arma)
	var n: Node2D = _muneco(pies, mira)
	var m: MunecoJugador = null
	for h in n.get_children():
		if h is MunecoJugador:
			m = h
	m.animar(PoseJugador.animacion(mira, 1, false, false, true))
	var d := {"n": n, "m": m, "mira": mira, "pies": pies}
	if con_manto:
		m.poner_imbue(ImbueVisual.codigo(Elementos.Elemento.VACIO, -1, true, 10))
		var h = CapaPixel.hijo_de(n, "HeraldoVacio")   # la pone heraldo_mapa con el manto
		h.mira = mira
		d["h"] = h
	_cosas.append(n)
	return d


func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _pegar(d: Dictionary, a: Vector2, version: int, fuerza: float = 1.0) -> void:
	var m: MunecoJugador = d["m"]
	m.reanimar(PoseJugador.animacion(d["mira"], 1, false, true, true))
	await _s(0.22)
	_TRota.crear(self, a, (a - (d["pies"] as Vector2) + Vector2(0, -18)).normalized().rotated(0.5 if randf() < 0.5 else -0.5), version, randi() % 1000, fuerza)
	await _s(0.35)
	m.animar(PoseJugador.animacion(d["mira"], 1, false, false, true))


func _limpia() -> void:
	_quitar(_cosas)
	_cosas = []


func _video() -> void:
	seed(7)
	var cam: Camera2D = get_viewport().get_camera_2d()
	await _s(0.4)
	# 1) EL ASPECTO
	_texto.text = "La corona, la capa y el arma de Vacío"
	var dirs := [Vector2.DOWN, Vector2(1, 1), Vector2.RIGHT, Vector2.UP]
	var armas := ["espada_larga", "mandoble", "daga", "hacha_grande"]
	for i in 4:
		_heraldo(Vector2(-105 + 70 * i, 22), dirs[i], armas[i])
	await _s(6.0)
	_limpia()
	# 2) LAS TRES VERSIONES DEL GOLPE
	for lento in [false, true]:
		cam.zoom = Vector2(3.6, 3.6)
		var ds: Array = []
		var obj: Array = []
		for v in 3:
			var x: float = -118.0 + 118.0 * v
			ds.append(_heraldo(Vector2(x - 24, 20), Vector2.RIGHT, "espada_larga"))
			var s: Node2D = _slime(Vector2(x + 12, 20))
			_cosas.append(s)
			obj.append(Vector2(x + 12, 10))
		Engine.time_scale = 0.3 if lento else 1.0
		_texto.text = "Al golpear:   1. CRISTAL          2. TAJO          3. AGUJERO" + ("     (despacio)" if lento else "")
		for k in (2 if lento else 4):
			for v in 3:
				_pegar(ds[v], obj[v], v)
			await _s(1.3)
		Engine.time_scale = 1.0
		_limpia()
	# 3) EL HERALDO DESPIERTA
	cam.zoom = Vector2(5, 5)
	var yo: Dictionary = _heraldo(Vector2(-24, 24), Vector2.RIGHT, "espada_larga")
	var sl: Node2D = _slime(Vector2(16, 24))
	_cosas.append(sl)
	await _s(0.8)
	for k in 6:
		_texto.text = "El Heraldo despierta: cada ataque, una esquirla (%d de 6)" % (k + 1)
		yo["h"].esquirlas = k + 1
		await _pegar(yo, Vector2(16, 14), 0)
		await _s(0.3)
	_texto.text = "¡DESPIERTO! Los 2 siguientes ataques"
	yo["h"].despierto = true
	await _s(1.0)
	for k in 2:
		await _pegar(yo, Vector2(16, 14), 0, 1.7)
		await _s(0.6)
	yo["h"].despierto = false
	yo["h"].esquirlas = 0
	_texto.text = "Y la corona se rompe: vuelta a empezar"
	await _s(1.5)
	get_tree().quit(0)
