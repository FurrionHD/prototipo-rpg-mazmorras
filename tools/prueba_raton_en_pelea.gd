# EL RATON EN LA PELEA (playtest 16/12, puntos 8 y 9). Pelea por la sala, como la ve el jugador, y el raton de verdad
# (push_input): mantener pulsado 1 s sobre un enemigo, sobre mi cuerpo y sobre mi barra de arriba abre SU ficha de
# detalle; y el raton sobre un icono de estado de mi barra cae en el icono (si no, su descripcion no sale).
#   godot --headless --path . res://tools/prueba_raton_en_pelea.tscn -- nube_local
extends Node

var j = null   # el jugador con su sala: tools/prueba_con_jugador.gd
var _mal: int = 0


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	await _correr()
	await j.cerrar()
	print("FIN: TODO BIEN" if _mal == 0 else "FIN: %d MAL" % _mal)
	get_tree().quit(0 if _mal == 0 else 1)


func _esperar_a(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > tope_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


# Por la puerta de la ventana, como el raton de verdad (con su escala), no directo a la pantalla.
func _meter(e: InputEventMouse) -> void:
	e.position = get_tree().root.get_final_transform() * e.position
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mover(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	_meter(m)


func _boton(p: Vector2, abajo: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if abajo else 0
	b.pressed = abajo
	b.position = p
	b.global_position = p
	_meter(b)


func _quien(n: Node) -> String:
	if n == null:
		return "NADIE"
	return "%s [%s] %s" % [n.get_path(), n.get_class(), n.get_script().resource_path.get_file() if n.get_script() else "-"]


func _mantener(combat, p: Vector2, quien: Combatant, que: String) -> void:
	_mover(p)
	await get_tree().process_frame
	print("     %s en %s: encima esta %s" % [que, p, _quien(get_viewport().gui_get_hovered_control())])
	_boton(p, true)
	print("     al pulsar: hold=%s inspeccionar=%s apuntando=%s" % [combat._hold_c.nombre if combat._hold_c else "-",
		combat.figuras._puedo_inspeccionar(), combat.turno_mapa._apuntando != null])
	await _esperar_a(func() -> bool:
		var f = combat.submenus._detalle
		return f != null and is_instance_valid(f) and f.abierta(), 2.5)
	_boton(p, false)
	var d = combat.submenus._detalle
	var abierta: bool = d != null and is_instance_valid(d) and d.abierta()
	_ver(abierta, "mantener pulsado sobre %s abre la ficha" % que)
	if abierta:
		_ver(d._actual() == quien, "y es la de %s" % quien.nombre)
		d.cerrar()
	await get_tree().process_frame


func _correr() -> void:
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar("prueba_raton_en_pelea", 72):
		_ver(false, "arranca la sala")
		return
	var nodo: Node2D = await j.poner("res://scenes/actors/enemy/slime.tres", Vector2(60, 0), {})
	if nodo != null:
		nodo.atacado_por_jugador(0.3)
		await j._hasta(func(): return j.pantalla() != null and Net.peleas.espejando(), 10.0)
	var combat = j.pantalla()
	_ver(combat != null, "la pelea se abre")
	if combat == null:
		return
	var t = combat.turno_mapa
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO and combat._actions_box.visible, 20.0):
		_ver(false, "llega un turno de los mios")
		return
	for i in 5:
		await get_tree().process_frame
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var malo: Combatant = combat._enemies[0]
	await _mantener(combat, xf * t.bulto_visual(malo).get_center(), malo, "un enemigo")
	var yo: Combatant = combat._player
	await _mantener(combat, xf * t.bulto_visual(yo).get_center(), yo, "mi personaje")
	var jug: Node = get_tree().get_first_node_in_group("player")
	var fila: Dictionary = jug._barras[0]
	var hp: Control = fila["hp"]
	await _mantener(combat, hp.get_global_transform_with_canvas() * (hp.size * 0.5), yo, "mi barra de arriba")
	# TRAS ABRIR Y VOLVER DE UN MENU, y EN EL SIGUIENTE TURNO.
	combat._action_buttons[combat.acciones.Action.HABILIDAD].pressed.emit()
	await get_tree().process_frame
	print("     en habilidades: acciones %s, habilidades %s" % [combat._actions_box.visible, combat._ability_box.visible])
	await _mantener(combat, xf * t.bulto_visual(malo).get_center(), malo, "un enemigo (con las habilidades abiertas)")
	combat.turno_jugador._mostrar_acciones()
	combat._action_buttons[combat.acciones.Action.FLEE].pressed.emit()
	await _esperar_a(func() -> bool: return not combat._actions_box.visible, 3.0)
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO and combat._actions_box.visible, 30.0):
		_ver(false, "llega mi segundo turno")
		return
	xf = get_viewport().get_canvas_transform()
	await _mantener(combat, xf * t.bulto_visual(malo).get_center(), malo, "un enemigo (segundo turno)")
	# LOS ICONOS DE MI BARRA
	var caja: HBoxContainer = fila["estados"]
	jug._chips_de_pelea = func(_pj): return [["☠", "☠  Veneno  ·  3 turnos", "☠", Color.GREEN, false, "veneno"]]
	for i in 5:
		await get_tree().process_frame
	var chip: Control = caja.get_child(caja.get_child_count() - 1) if caja.get_child_count() > 0 else null
	_ver(chip != null, "sale el icono bajo mi barra")
	if chip == null:
		return
	var p: Vector2 = chip.get_global_transform_with_canvas() * (chip.size * 0.5)
	_mover(p)
	await get_tree().process_frame
	var encima: Control = get_viewport().gui_get_hovered_control()
	print("     icono en %s: encima esta %s" % [p, _quien(encima)])
	_ver(encima == chip, "el raton sobre el icono cae en el icono")
	# Pulsar mi barra en la pelea no cambia de lider (antes el clic ni le llegaba).
	var lider: PersonajeData = Game.grupo.lider()
	var otra: Control = jug._barras[jug._barras.size() - 1]["hp"]
	var q: Vector2 = otra.get_global_transform_with_canvas() * (otra.size * 0.5)
	_mover(q)
	_boton(q, true)
	_boton(q, false)
	await get_tree().process_frame
	_ver(jug._barras.size() > 1 and Game.grupo.lider() == lider, "pulsar la barra de otro en la pelea no cambia de lider")
