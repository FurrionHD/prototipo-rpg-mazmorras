# HERRAMIENTA DE VIDEO (14/12, el jefe: "me haces un video de como se ve levantando los muros?"). Una pelea DE VERDAD en la
# arena con el Señor del laberinto: primero la Encerrona, luego los Pasillos, y se espera a que caigan (se ve el polvo al brotar
# y al romperse). Los tuyos pasan solos y no mueren. Se cierra sola (si no, el video no se termina de escribir).
#   python tools/fuera_de_pantalla.py 240 x.log --path . --resolution 1280x720 --write-movie X.avi --fixed-fps 30 res://tools/ver_muros_senor.tscn
extends Node

const T_MAX_MS := 150000
const ETAPAS := ["res://resources/abilities/senor_encerrona.tres", "res://resources/abilities/senor_pasillos.tres"]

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
	if not await sala.arrancar("ver_muros_senor", Game.reloj_pisos.PISO_ARENA):
		print("[ver] no arranca la sala")
		get_tree().quit(1)
		return
	# LA SALA PINTA EL PISO EN SU SubViewport (cada piso en su mundo): a la ventana, como ver_cazador
	var vp: SubViewport = sala.piso.get_parent() as SubViewport
	if vp != null:
		vp.size = get_tree().root.size
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var fondo := CanvasLayer.new()
		fondo.layer = 110
		get_tree().root.add_child(fondo)
		var tr := TextureRect.new()
		tr.texture = vp.get_texture()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		fondo.add_child(tr)
	sala.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(140, 0), {"mutacion": "laberinto"})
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
	for sp in get_tree().root.find_children("*", "", true, false):
		if sp.get_script() != null and String(sp.get_script().resource_path).ends_with("spawner.gd"):
			sp.set("visible", false)
	_mino = _combat._enemies[0]
	Cargando.ocultar()
	# EN UN HUECO LIBRE, a 140 px del primero de los tuyos, con sitio de sobra para el anillo de la Encerrona.
	var cu_m: Node2D = _tm.cuerpo_de(_mino)
	var bajo_m: Vector2 = _tm.deslices._bajo_de(_mino)
	var p_al: Vector2 = _tm.pies_de(_combat._aliados[0])
	for k in 16:
		var cand: Vector2 = p_al + Vector2.from_angle(PI * 0.5 + TAU * float(k) / 16.0) * 140.0
		var ok: bool = true
		for esq in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var q: Vector2 = cand - bajo_m + esq * 150.0
			if not _tm._sobre_suelo(q, cu_m) or not _tm._en_arena(q):
				ok = false
		if ok:
			_tm._colocar(_mino, cu_m, cand - bajo_m)
			print("[ver] el Señor, en %s" % cand)
			break
	print("[ver] mutacion: %s" % _mino.mutacion)
	_mino.prob_habilidad = 1.0
	_mino.dummy_speed_override = 300.0
	_mino.max_hp = 999999.0
	_mino.current_hp = 999999.0
	for al in _combat._aliados:
		al.dummy_speed_override = 1.0
		al.max_hp = 999999.0
		al.current_hp = 999999.0
	var etapa: int = 0
	var habia: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < T_MAX_MS:
		var hay: int = _tm.muros.lista.size()
		# una etapa por muro nuevo: Encerrona -> Pasillos -> se espera a que se vaya todo
		if hay > habia and etapa < ETAPAS.size():
			print("[ver] etapa %d hecha (%d muros)" % [etapa, hay])
			etapa += 1
		habia = hay
		if etapa < ETAPAS.size():
			_mino.habilidades = [load(ETAPAS[etapa])]
		else:
			_mino.habilidades = []
			if hay == 0:
				break
		_mino.ability_cooldowns.clear()
		if int(_combat._state) == 1 and _tm._fase == _tm.Fase.MOVIENDO and Engine.get_process_frames() % 20 == 0:
			_combat.acciones._accion_esperar()
		await get_tree().process_frame
	print("[ver] FIN etapa %d" % etapa)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0)
