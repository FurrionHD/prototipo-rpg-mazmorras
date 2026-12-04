# BASE DE LAS PRUEBAS DE ARBOLES (02/12, sacada de tools/prueba_arbol_maza.gd para las tres armas grandes): una pelea tactica
# de verdad en su sala, el grupo con el arma de la prueba y tres guardianes (normales). La prueba hija dice el arma
# (_arma_main / _arma_off) y lo que comprueba (_pruebas). No empieza por "prueba_": no es una prueba suelta.
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const HAB := "res://resources/abilities/%s.tres"
const AT := StatusEffects.Id.ATURDIDO
const LE := StatusEffects.Id.LENTO

var sala
var combat: Node = null
var t = null
var es: Array = []
var lado := Vector2.LEFT
var centro := Vector2.ZERO
var _mal := 0


func _nombre() -> String:
	return "prueba_arbol"


func _arma_main() -> String:
	return ""


func _arma_off() -> String:
	return ""


func _pruebas() -> void:
	pass


func _ready() -> void:
	StatusEffects.techo = 1.0   # sin el techo del 95 %: con el, un estado de cada 20 no entraba y fallaba la prueba
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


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


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _montar(hab: String, ids: Array) -> AbilityData:
	var base: AbilityData = load(HAB % hab)
	for id in ids:
		if Mejoras.nodo(base, StringName(id)) == null:
			print("  MAL: %s no tiene el nodo %s" % [hab, id])
			_mal += 1
	var ab: AbilityData = Mejoras.montar_sin_nombre(base, (base.arbol as Array).filter(func(n): return ids.has(String(n.id)))) as AbilityData
	ab.infalible = true
	return ab


func _turno() -> Combatant:
	await _esperar_a(func() -> bool: return combat._fx == null or not combat._fx.ocupado(), 10.0)
	await _esperar_a(func() -> bool: return t.crias._deslices.is_empty(), 5.0)
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 5.0)
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 30.0):
		print("MAL: no llego un turno de los tuyos")
		return null
	var yo: Combatant = combat._player
	yo.max_energy = 1000.0
	yo.current_energy = 1000.0
	yo.current_hp = yo.max_hp
	yo.salir_de_guardia()
	yo.statuses.clear()
	yo.ability_cooldowns.clear()
	yo.impulso = 0
	yo.charging = null
	return yo


# El del centro a 'seps[0]' de ti, los otros detras de el a 'seps[1]' y 'seps[2]' (limpios: sin estados, sin barras).
func _colocar(yo: Combatant, seps: Array) -> void:
	t._colocar(yo, t.cuerpo_de(yo), centro - Vector2(0, PoseJugador.PIES_BAJO_NODO))
	for i in 3:
		var e: Combatant = es[i]
		var pe: Vector2 = centro + lado * (t.radio_pisa(yo) + t.radio_pisa(e) + float(seps[i]))
		t._colocar(e, t.cuerpo_de(e), pe - (t.pies_de(e) - t.pos_de(e)))
		_limpiar(e)
	await _esperar(3)


# La separacion de _colocar que deja los PIES de 'e' a 'd' px de los tuyos. Para lo que va justo (tramos, lineas): el ancho de
# un guardian cambia segun a donde mire, y con una separacion fija caia unas veces en un tramo y otras en otro.
func _sep_a(yo: Combatant, e: Combatant, d: float) -> float:
	return d - t.radio_pisa(yo) - t.radio_pisa(e)


func _limpiar(e: Combatant) -> void:
	e.statuses.clear()
	e.charging = null   # una habilidad a medias o esperando (retrasando): su llegada no es un turno nuevo
	e.current_hp = e.max_hp
	e.reiniciar_control()
	e.sangre_cura_de.clear()
	e.curado_turnos = 0
	if e.has_meta(&"sin_esquiva"):
		e.remove_meta(&"sin_esquiva")
	combat._gauge[e] = combat.UMBRAL * 0.5


func _lanzar(ab: AbilityData, punto: Vector2) -> void:
	combat._state = combat.State.WAITING_PLAYER
	t.ataque_enemigo.anotar_apunte([punto.x, punto.y])
	combat.habilidades._usar_habilidad(ab, true)


# Lanza hasta que 'cond' se cumpla (los estados no entran seguros: StatusEffects.PROB_TECHO 0,95). Devuelve los intentos.
func _lanzar_hasta(ab: AbilityData, punto: Vector2, cond: Callable, tope: int = 8) -> int:
	var n: int = 0
	while n < tope:
		_lanzar(ab, punto)
		n += 1
		if cond.call():
			break
	return n


# Uno de los tuyos que NO es el que tiene el turno.
func _otro(yo: Combatant) -> Combatant:
	for al in combat._aliados:
		if al != yo and al.is_alive():
			return al
	return null


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar(_nombre(), Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		pj.equipped_main = load(_arma_main())
		pj.equipped_off = load(_arma_off()) if _arma_off() != "" else null
	for i in 3:
		sala.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(-220 - 40 * i, 70), {})
	await _esperar(25)
	if not (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(5)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	if combat == null or combat._enemies.size() < 3:
		print("MAL: la pelea no es tactica o no estan los tres")
		get_tree().quit(1)
		return
	t = combat.turno_mapa
	es = combat._enemies.slice(0, 3)
	for c in combat._aliados + es:
		c.max_hp = 9999999.0
		c.current_hp = 9999999.0
	centro = t._arena().rect.get_center()
	lado = Vector2.LEFT if t._en_arena(centro + Vector2(-200, 0)) else Vector2.RIGHT
	await _pruebas()
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)
