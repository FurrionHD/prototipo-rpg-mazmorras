# LO COMUN DE LAS PRUEBAS DE LOS ARBOLES DE MAGIAS (05/12): prueba_arbol_descarga, prueba_arbol_rocio... la extienden.
# Abre una pelea tactica de verdad en una sala propia con 'n' slimes, deja todo con vida y mana de sobra, y da las
# herramientas: soltar un hechizo ya recitado hacia un punto, contar los golpes, montar con nodos y mirar sus fichas.
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const UI_ARBOL = preload("res://scripts/ui/arbol_mejoras_ui.gd")

var sala
var combat: Node
var t
var quien: Combatant
var enes: Array = []
var centro: Vector2
var _mal := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _correr() -> void:
	pass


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


func _fin() -> void:
	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


# LAS FICHAS DE SUS NODOS, sin pelea: lo que cambia existe en SpellData y su texto sale con numeros (sin nombres de campo).
func _fichas(ruta: String, n_arbol: int) -> void:
	var base: SpellData = load(ruta)
	_ver(base.arbol.size() == n_arbol, "%s lleva su arbol (%d nodos con la linea)" % [base.nombre, base.arbol.size()])
	for n in base.arbol:
		var falta: Array = []
		for c in (n.cambios as Dictionary):
			if not (String(c) in base):
				falta.append(c)
		_ver(falta.is_empty(), "%s: todo lo que cambia existe en la ficha %s" % [n.nombre, str(falta)])
		if String(n.id).begins_with("linea_"):
			continue
		var lineas: Array = UI_ARBOL.texto_cambios(base, n, [])
		var cruda: bool = lineas.any(func(l): return String(l).contains("_"))
		_ver(lineas.size() >= 2 and not cruda, "%s: su ficha -> %s" % [n.nombre, " | ".join(lineas)])


func _montar(ruta: String, ids: Array) -> SpellData:
	return (Mejoras.montar(load(ruta), ids) as SpellData).duplicate()


# Abre la pelea con 'n' slimes. false = no se pudo (ya lo ha dicho).
func _abrir(nombre: String, n: int) -> bool:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar(nombre, Game.reloj_pisos.PISO_ARENA):
		_ver(false, "arranca la sala")
		return false
	for k in n:
		sala.poner("res://scenes/actors/enemy/slime.tres", Vector2(-200 - 40 * k, 60), {})
	await _esperar(25)
	combat = await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)
	if combat == null:
		_ver(false, "se abre la pelea tactica")
		return false
	t = combat.turno_mapa
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0):
		_ver(false, "llega un turno de los tuyos")
		return false
	quien = combat._aliados[0]
	enes = combat._enemies.duplicate()
	if enes.size() < n:
		_ver(false, "estan los %d (%d)" % [n, enes.size()])
		return false
	for c in combat._aliados + combat._enemies:
		c.max_hp = 999999.0
		c.current_hp = 999999.0
		c.max_mp = 99999.0
		c.current_mp = 99999.0
	centro = t._arena().rect.get_center()
	for k in range(1, combat._aliados.size()):
		_colocar(combat._aliados[k], centro + Vector2(-120 + 40 * k, 160))
	return true


func _colocar(c: Combatant, pies: Vector2) -> void:
	t._colocar(c, t.cuerpo_de(c), pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))


# Golpes DE VERDAD que recibe 'a' (de quien sea: los rebotes salen de la victima anterior).
func _golpes_a(a: Combatant) -> int:
	var bv = combat._bloque_de(a)
	var n := 0
	for ev in combat._fx._cola:
		if is_same(ev["bv"], bv) and not bool(ev.get("solo_dibujo", false)):
			n += 1
	return n


# Suelta 'sp' (ya recitada) de 'quien' hacia 'punto'. Devuelve los golpes que recibe cada uno de 'otros'.
func _soltar(sp: SpellData, punto: Vector2, otros: Array) -> Array:
	await _esperar_a(func() -> bool: return not combat._fx.ocupado(), 6.0)
	# (06/12) La cola, vacia: aqui los lanzamientos no se animan y se iba llenando de una comprobacion a otra; con su tope
	# (CombatFX.MAX_EVENTOS, 40) los golpes de mas no se apuntaban y la cuenta salia corta (la Descarga doble, 8 de 10).
	combat._fx.cancelar()
	var antes: Array = otros.map(func(o): return _golpes_a(o))
	combat._player = quien
	combat._casteos[quien] = {"spell": sp, "idx": sp.longitud(), "punto": punto}
	combat.magia._resolver_hechizo(sp, otros[0])
	combat._casteos.erase(quien)
	var out: Array = []
	for k in otros.size():
		out.append(_golpes_a(otros[k]) - int(antes[k]))
	return out


func _limpiar() -> void:
	for e in enes:
		var c: Combatant = e
		c.statuses.clear()
		c.ctrl_cargas.clear()
