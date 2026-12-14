# HERRAMIENTA DE VIDEO (14/12): EL REY INMORTAL en una pelea DE VERDAD en la arena: Anillos (centro y fuera), Espectros, Lanzamiento
# corto y baston; luego va perdiendo el alma, cae con alma, se levanta y muere de verdad. Con la interfaz, para ver su cadena.
#   python tools/fuera_de_pantalla.py 300 x.log --path . --resolution 1280x720 --write-movie X.avi --fixed-fps 30 res://tools/ver_rey_inmortal.tscn
extends Node

const T_MAX_MS := 150000

var _combat: Node = null
var _tm = null
var _mino: Combatant = null


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _correr() -> void:
	var sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("ver_rey_inmortal", Game.reloj_pisos.PISO_ARENA):
		print("[ver] no arranca la sala")
		get_tree().quit(1)
		return
	# LA SALA PINTA EL PISO EN SU SubViewport (cada piso en su mundo): a la ventana, como ver_cazador
	var vp: SubViewport = sala.piso.get_parent() as SubViewport
	if vp != null:
		vp.size = get_tree().root.size
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var fondo := CanvasLayer.new()
		fondo.layer = int(OS.get_environment("VER_CAPA")) if OS.get_environment("VER_CAPA") != "" else -5
		get_tree().root.add_child(fondo)
		var tr := TextureRect.new()
		tr.texture = vp.get_texture()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		fondo.add_child(tr)
	sala.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(140, 0), {"mutacion": "inmortal"})
	await _esperar(20)
	if (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)) == null:
		print("[ver] no se abrio la pelea")
		get_tree().quit(1)
		return
	await _esperar(5)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					_combat = h
	if _combat == null:
		print("[ver] no encuentro la pelea")
		get_tree().quit(1)
		return
	_tm = _combat.turno_mapa
	_mino = _combat._enemies[0]
	Cargando.ocultar()
	for sp in get_tree().root.find_children("*", "", true, false):
		if sp.get_script() != null and String(sp.get_script().resource_path).ends_with("spawner.gd"):
			sp.set("visible", false)
	# LA INTERFAZ de la pelea (la sala la tiene escondida) y una camara propia, centrada en la pelea
	for cp in sala.capas():
		(cp as CanvasLayer).visible = true
		(cp as CanvasLayer).layer = 5
	var cu: Node2D = _tm.cuerpo_de(_mino)
	_tm._colocar(_mino, cu, cu.global_position + Vector2(-55, -60))
	var cam := Camera2D.new()
	sala.piso.add_child(cam)
	cam.global_position = _tm.pies_de(_mino) + Vector2(45, -40)
	cam.zoom = Vector2(2.0, 2.0)
	cam.make_current()
	_mino.prob_habilidad = 1.0
	_mino.rabia_umbral = 0.0
	_mino.dummy_speed_override = 260.0
	for al in _combat._aliados:
		al.dummy_speed_override = 1.0
		al.max_hp = 999999.0
		al.current_hp = 999999.0
	var habs: Array = _mino.habilidades.duplicate()
	# cada hechizo, dos turnos suyos (carga y suelta; los Anillos, tres)
	for k in [0, 1, 2]:
		print("[ver] %s en el fotograma %d" % [habs[k].nombre, Engine.get_frames_drawn()])
		if k == 2:   # uno de los tuyos, lejos: a ese le va
			var lj: Combatant = _combat._aliados[3]
			_tm._colocar(lj, _tm.cuerpo_de(lj), _tm.cuerpo_de(_mino).global_position + Vector2(135, 20))
		_mino.habilidades = [habs[k]]
		_mino.ability_cooldowns.clear()
		await _hasta(func(): return _mino.charging != null, 9.0)
		_mino.habilidades = []
		await _hasta(func(): return _mino.charging == null, 14.0)
		await _segundos(1.2)
	print("[ver] baston en el fotograma %d" % Engine.get_frames_drawn())
	await _segundos(3.0)
	_mino.dummy_speed_override = 0.5
	await _segundos(1.0)
	for v in [0.62, 0.35, 0.12]:
		print("[ver] alma a %.2f en el fotograma %d" % [v, Engine.get_frames_drawn()])
		_mino.alma = _mino.alma_max * v
		_mino.current_hp = _mino.max_hp * (0.35 + 0.4 * v)
		_combat._update_hp()
		await _segundos(1.0)
	print("[ver] cae con alma en el fotograma %d" % Engine.get_frames_drawn())
	_mino.take_damage(_mino.max_hp * 3.0)
	_combat._update_hp()
	await _segundos(3.6)
	_mino.dummy_speed_override = 260.0
	await _hasta(func(): return _mino.recompone == 0, 8.0)
	print("[ver] se levanta en el fotograma %d" % Engine.get_frames_drawn())
	_mino.dummy_speed_override = 0.5
	await _segundos(3.0)
	print("[ver] muere en el fotograma %d" % Engine.get_frames_drawn())
	_mino.take_damage(_mino.max_hp * 3.0)
	_combat._update_hp()
	_combat.muertes._morir_enemigo(_mino)
	await _segundos(3.0)
	get_tree().quit(0)


func _segundos(s: float) -> void:
	await _hasta(func(): return false, s)


# Deja correr la pelea (los turnos de los tuyos pasan solos) hasta que 'listo' o 'tope' segundos de video (30 fps).
func _hasta(listo: Callable, tope: float) -> void:
	var n: int = int(tope * 30.0)
	while n > 0 and not listo.call():
		n -= 1
		if int(_combat._state) == 1 and _tm._fase == _tm.Fase.MOVIENDO and Engine.get_process_frames() % 10 == 0:
			_combat.acciones._accion_esperar()
		await get_tree().process_frame
