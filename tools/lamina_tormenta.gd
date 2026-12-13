# HERRAMIENTA (CON VENTANA, 13/12). LOS DIBUJOS DEL ARBOL DE LA TORMENTA en bucle, con muñecos y slimes de verdad, para el visto
# bueno del jefe. Son los mismos que monta el juego al llegar los golpes (tormenta_arbol.gd, nube_queda.gd, tormenta.gd):
#   1) TORMENTA PERFECTA: la primera mitad, el vendaval que los junta, la segunda mitad y el Rayo mayor.
#   2) SUPERCELULA: descarga, la nube se queda, se mueve, vuelve a descargar (dos veces) y se va.
#   FOTO=ruta.png TIEMPOS=1.2,2.0 ACTO=1 -> una tira con esos momentos y cierra.
#   godot --path . --position 20,20 --resolution 900x560 res://tools/lamina_tormenta.tscn
extends "res://tools/lamina_suelos_magia.gd"

const _TM = preload("res://scripts/fx/magia_mayor.gd")
const _TA = preload("res://scripts/fx/magia_mayor/tormenta_arbol.gd")
const _TN = preload("res://scripts/fx/nube_queda.gd")
const R := 110.0
var _bichos: Array = []
var _casa: Array = []
var _rot: Label = null
var _t0: int = 0
var _tiempos: Array = []
var _tiras: Array = []
var _sem: int = 7
var _yo: Node2D = null
var _actuando: bool = false   # en la pelea lo dice zonas_jugador.ocupado


func _correr() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vista: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2.ONE * minf(vista.x / 560.0, vista.y / 350.0)
	cam.position = Vector2(20, -20)
	_yo = _muneco(Vector2(-215, 60), Vector2.RIGHT)
	for p in [Vector2(65, 5), Vector2(-62, 22), Vector2(8, -60), Vector2(-10, 74), Vector2(60, 60)]:
		_bichos.append(_slime(p))
		_casa.append(_bichos.back().position)
	var lienzo := CanvasLayer.new()
	add_child(lienzo)
	_rot = Label.new()
	_rot.position = Vector2(12, 8)
	lienzo.add_child(_rot)
	if OS.get_environment("TIEMPOS") != "":
		_tiempos = Array(OS.get_environment("TIEMPOS").split(",")).map(func(x): return float(x))
	await get_tree().create_timer(0.8).timeout
	while is_inside_tree():
		await get_tree().process_frame   # (si un acto falla, que no se quede dando vueltas sin pausa y cuelgue Godot)
		if OS.get_environment("ACTO") != "2":
			await _acto(_perfecta)
		if OS.get_environment("ACTO") != "1":
			await _acto(_supercelula)


func _acto(que: Callable) -> void:
	for k in _bichos.size():
		_bichos[k].position = _casa[k]
	_t0 = Time.get_ticks_msec()
	if not _tiempos.is_empty():
		_fotografiar()
	await que.call()


func _fotografiar() -> void:
	for x in _tiempos:
		while float(Time.get_ticks_msec() - _t0) / 1000.0 < float(x):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_tiras.append(get_viewport().get_texture().get_image())
	var w: int = _tiras[0].get_width()
	var h: int = _tiras[0].get_height()
	var cols: int = 3
	var out := Image.create(w * cols, h * ceili(float(_tiras.size()) / cols), false, _tiras[0].get_format())
	for k in _tiras.size():
		out.blit_rect(_tiras[k], Rect2i(0, 0, w, h), Vector2i((k % cols) * w, (k / cols) * h))
	out.save_png(OS.get_environment("FOTO"))
	get_tree().quit(0)


func _forma(c: Vector2, apertura: float = 0.0):
	var f := CombatFormas.circulo(c, R)
	f.dir = Vector2.RIGHT
	f.ancho = 215.0
	f.apertura = apertura
	return f


func _caja(b: Node2D) -> Rect2:
	return Rect2(b.position + Vector2(-13, -10), Vector2(26, 22))


func _pies(b: Node2D) -> Vector2:
	return b.position + Vector2(0, 12)


func _rayos(n: int, seg: float, c: Vector2) -> void:
	for i in n:
		var cerca: Array = _bichos.filter(func(b): return b.position.distance_to(c) < R)
		if not cerca.is_empty() and i % 2 == 1:
			_sem += 1
			_TM._TTormenta.rayo_tormenta(self, _caja(cerca.pick_random()), _sem, 0.0, 1.0)
		await get_tree().create_timer(seg).timeout


func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _lanza(f) -> void:
	_sem += 1
	_TM.area(self, f, _TM.Modo.TORMENTA, _sem, 0.0)
	await _espera(_TM.retraso(_TM.Modo.TORMENTA, f, f.centro))


func _perfecta() -> void:
	_rot.text = "TORMENTA PERFECTA: la primera mitad"
	await _lanza(_forma(Vector2(0, 10)))
	await _rayos(10, 0.07, Vector2(0, 10))
	_rot.text = "el VENDAVAL: golpe de Viento a cada uno y los junta"
	_TA._ultimo_ms = -100000
	_TA.vendaval(self, Vector2(0, 10), _sem, 0.0, 1.0)
	var tw: Tween = create_tween().set_parallel()
	for b in _bichos:
		var d: Vector2 = Vector2(0, -2) - b.position
		tw.tween_property(b, "position", b.position + d.normalized() * maxf(0.0, d.length() - 15.0), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD).set_delay(0.12)
	await _espera(0.42)
	_rot.text = "la segunda mitad, con todos juntos"
	await _rayos(10, 0.07, Vector2(0, 10))
	await _espera(_TA.PAUSA_MAYOR)
	_rot.text = "RAYO MAYOR: al que más golpes ha recibido"
	_TM._TTormenta.rayo_tormenta(self, _caja(_bichos[0]), _sem, 0.0, 1.0, true)
	await _espera(2.6)


func _supercelula() -> void:
	var c := Vector2(-70, 10)
	_rot.text = "SUPERCÉLULA: la primera descarga"
	_actuando = true
	var nube = _TN.crear(self, _forma(c, 28.0), 3)
	nube.ocupado = func(): return _actuando
	await _lanza(_forma(c))
	await _rayos(10, 0.09, c)
	await _espera(0.9)
	_actuando = false
	_rot.text = "nadie hace nada: la nube se queda en el cielo"
	await _espera(2.6)
	_rot.text = "alguien ACTÚA (aquí, andar): la nube se aparta"
	_actuando = true
	for x in [-165.0, -215.0]:
		var tw: Tween = create_tween()
		tw.tween_property(_yo, "position:x", x, 0.9)
		await tw.finished
	_actuando = false
	_rot.text = "se acaba la acción: la nube vuelve"
	await _espera(2.2)
	for p in [Vector2(-10, -5), Vector2(45, 20)]:
		c = p
		_rot.text = "empieza el turno: se mueve sola y vuelve a descargar"
		_actuando = true
		nube.mover_a(_forma(c, 28.0))
		await _lanza(_forma(c, 1.0))
		await _rayos(10, 0.09, c)
		_rot.text = "y sigue en el cielo" if p.x < 0.0 else "la última: al acabar, se va"
		if p.x > 0.0:
			nube.secar()
		await _espera(0.9)
		_actuando = false
		await _espera(3.2)
