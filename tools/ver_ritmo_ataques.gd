# HERRAMIENTA (CON VENTANA): EL RITMO DE LOS ATAQUES DE LOS TUYOS (07/12; el jefe: "algunos duran 0,36 y no da tiempo a ver
# nada"). Una pelea DE VERDAD en la arena de pruebas, en local (como ver_cornada_ventana: la de la sala de prueba no pinta),
# con el mandoble y tres guardianes: el lider lanza varios ataques, uno por turno, y se cierra sola. Se graba dos veces y se
# comparan: como ahora y con LENTO_ALIADOS=n (scripts/ui/pantalla/ritmo_aliados.gd).
#   LENTO_ALIADOS=1.6 godot --path . --write-movie X.avi --fixed-fps 30 res://tools/ver_ritmo_ataques.tscn
extends Node

const ATAQUES := ["tajo_del_verdugo", "segar", "tajo_devastador", "molinete"]
const Mejoras = preload("res://scripts/core/mejoras.gd")

var _combat: Node = null
var _tm = null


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


func _hasta(cond: Callable, tope_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > int(tope_s * 1000.0):
			return false
		await get_tree().process_frame
	return true


func _correr() -> void:
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if ref is SaveData:
		Game.partidas.importar_partida(ref)
	Game.semilla_mundo = 424242
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		pj.equipped_main = load("res://resources/weapons/mandobles.tres")
		pj.equipped_off = null
	get_tree().change_scene_to_file("res://scenes/levels/town.tscn")
	await _esperar(5)
	Game.dev.entrar_arena_de_pruebas()
	await _esperar(15)
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	for i in 3:
		Net.pisos.pedir_spawn_arena("res://scenes/actors/enemy/guardian_rango.tres", jug.global_position + Vector2(-50 + 50 * i, 130), {})
	await _esperar(25)
	preload("res://tools/pelea_local.gd").abrir(get_tree().get_nodes_in_group("enemy"))
	await _esperar(20)
	for n in get_tree().root.get_children():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					_combat = h
	if _combat == null:
		print("[ritmo] no se abre la pelea")
		get_tree().quit(1)
		return
	_tm = _combat.turno_mapa
	Cargando.ocultar()
	for e in _combat._enemies:
		(e as Combatant).max_hp = 999999.0
		(e as Combatant).current_hp = 999999.0
		(e as Combatant).dummy_speed_override = 1.0   # (casi quietos: que los turnos sean de los tuyos)
	for nom in ATAQUES:
		if not await _hasta(func() -> bool: return int(_combat._state) == 1 and _tm._fase == _tm.Fase.MOVIENDO \
				and (_combat._fx == null or not _combat._fx.ocupado()), 30.0):
			print("[ritmo] no llega un turno de los tuyos")
			break
		var yo: Combatant = _combat._player
		yo.max_energy = 1000.0
		yo.current_energy = 1000.0
		yo.ability_cooldowns.clear()
		await _esperar(30)
		var ab: AbilityData = Mejoras.montar(load("res://resources/abilities/%s.tres" % nom), []) as AbilityData
		var obj: Vector2 = _tm.pies_de(_combat._enemies[0])
		print("[ritmo] %s (escala %.2f)" % [nom, _combat._fx.escala_tiempo])
		_combat._state = _combat.State.WAITING_PLAYER
		_tm.ataque_enemigo.anotar_apunte([obj.x, obj.y])
		_combat.habilidades._usar_habilidad(ab, true)
		await _hasta(func() -> bool: return _combat._fx == null or not _combat._fx.ocupado(), 10.0)
		await _esperar(45)
	get_tree().quit(0)
