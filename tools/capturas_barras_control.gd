# HERRAMIENTA. No forma parte del juego. CON VENTANA (las capturas necesitan pintar):
#
#   godot --path . res://tools/capturas_barras_control.tscn -- nube_local
#
# 01/12: LAS BARRAS DE CONTROL (barras_control.gd) en la pantalla del JUGADOR (el espejo: la sala no pinta), en una pelea
# tactica en la arena con tres guardianes. Como la pelea la lleva la sala (otro Godot), las cargas de muestra se ponen en
# el espejo en cada fotograma (process_priority alto: despues de que llegue la instantanea): el normal con Mareo 1/3, el
# segundo como mutante con Mareo 3/5 y Miedo 3/4, el tercero como JEFE con Mareo 6/9, Miedo 3/6 y Paralisis 3/6, y tu
# personaje con Mareo 2/3. En el Escritorio, carpeta barras_control.
extends Node

const CARPETA := "C:/Users/dasui/Desktop/barras_control"
const AT := StatusEffects.Id.ATURDIDO
const MI := StatusEffects.Id.MIEDO
const PA := StatusEffects.Id.PARALISIS

var j = null
var combat: Node = null
var _muestra: Array = []   # [combatiente, {id: [cargas, pide]}]


func _ready() -> void:
	process_priority = 1000
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _process(_d: float) -> void:
	for m in _muestra:
		var c: Combatant = m[0]
		if c == null:
			continue
		for id in m[1]:
			c.ctrl_cargas[id] = int(m[1][id][0])
			c.ctrl_umbral_red[id] = int(m[1][id][1])


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _esperar_a(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > tope_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _foto(nombre: String) -> void:
	await _esperar(20)
	await RenderingServer.frame_post_draw
	var ruta: String = "%s/%s.png" % [CARPETA, nombre]
	get_tree().root.get_viewport().get_texture().get_image().save_png(ruta)
	print("[capturas] ", ruta)


func _salir(cod: int) -> void:
	await j.cerrar()
	get_tree().quit(cod)


func _correr() -> void:
	DirAccess.make_dir_recursive_absolute(CARPETA)
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar("capturas_barras_control", 79):
		print("MAL: no arranca la sala o no entro")
		await _salir(1)
		return
	var nodos: Array = []
	for i in 3:
		nodos.append(await j.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(-200 - 45 * i, 70 + 30 * i),
			{"modo": 1, "hp": 50.0}))
	combat = await j.pelear(nodos[0]) if nodos[0] != null else null
	if combat == null:
		print("MAL: la pelea no se abre")
		await _salir(1)
		return
	await _esperar(60)
	var es: Array = combat._enemies
	print("[capturas] enemigos en la pelea: %d" % es.size())
	var tabla: Array = [{AT: [1, 3]}, {AT: [3, 5], MI: [3, 4]}, {AT: [6, 9], MI: [3, 6], PA: [3, 6]}]
	for i in mini(es.size(), 3):
		_muestra.append([es[i], tabla[i]])
	if not combat._aliados.is_empty():
		_muestra.append([combat._aliados[0], {AT: [2, 3]}])
	await _foto("1_pelea")
	# (01/12) LA COLOCACION: el examen de frases de la magia con un enemigo apuntado (la ficha del objetivo a la derecha).
	combat._target_idx = 1
	combat.magia.canto._pintar_test(0, ["Arde", "Brasa", "Ceniza", "Humo"], "Prueba corta", 3, "")
	await _foto("3_frases_cortas")
	combat.magia.canto._pintar_test(0, ["Que el fuego de las profundidades responda a mi voz",
		"Ceniza que vuelve a ser llama en mis manos", "Por la brasa que nunca se apaga del todo",
		"Humo que se enrosca alrededor del que me mira"], "Prueba larga", 3, "")
	await _foto("4_frases_largas")
	# Y EL PANEL AL MAXIMO (la ballesta con sus pernos, una lista larga): la ficha del objetivo no puede tapar nada.
	combat.submenus._alto_panel(combat.submenus.ALTO_PANEL_MAX)
	await _foto("5_panel_maximo")
	print("[capturas] FIN")
	await _salir(0)
