# PRUEBA: EN LA PELEA SE CHOCA COMO ANDANDO, Y LA ARENA NO PASA DE UNA VERJA (16/12/2026, playtest 0.16 puntos 8 y 7).
# En la sala de verdad, sin ventana. 1) Los troncos, menas, agua, lago y cofres existen TAMBIEN en la sala (es quien mueve
# a los enemigos). 2) Una pelea al lado de cada cosa: ni el jugador ni el enemigo se meten; a su lado si se puede estar, y el
# que ya estaba dentro puede salir. 3) La arena pegada a los barrotes echados no coge la sala del cofre, y con ellos
# hundidos si; lo mismo con el tapon de la ruina cerrada. Y el trazado queda como estaba.
#   godot --headless --path . res://tools/prueba_choque_combate.tscn
extends Node

const _ACC := preload("res://scripts/world/arena_accesible.gd")
const PISOS := [2, 3, 5, 8, 11]
var sala = null
var _fallos: int = 0
var _visto: Dictionary = {}   # que cosas se han probado ya


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _afirmar(ok: bool, que: String) -> void:
	_fallos += 0 if ok else 1
	print("[PASA] " if ok else "[FALLA] ", que)


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_choque_combate", PISOS[0]):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var verjas: int = 0
	for k in PISOS.size():
		if k > 0 and not await sala.remontar(PISOS[k]):
			_afirmar(false, "se monta el piso %d" % PISOS[k])
			continue
		await _esperar(40)
		var piso: Node = sala.piso.primero(&"dungeon_floor")
		verjas += _verjas(piso, PISOS[k])
		await _cosas(piso, PISOS[k])
	_afirmar(verjas > 0, "se ha probado alguna verja (%d)" % verjas)
	for q in ["ChoqueTronco", "ChoqueMena", "ChoqueAgua"]:
		_afirmar(_visto.has(q), "se ha probado %s" % q)
	print("[choque] vistos: %s" % str(_visto.keys()))
	print("[choque] RESULTADO: %s (%d fallos)" % ["TODO BIEN" if _fallos == 0 else "HAY FALLOS", _fallos])
	get_tree().quit(1 if _fallos > 0 else 0)


# ---- 3) LA VERJA Y EL TAPON
func _verjas(piso: Node, n: int) -> int:
	var gen: DungeonGenerator = piso.gen
	var geo: Node = piso._geo
	var tapon = geo.get_node_or_null("RuinasTapon")
	var barr = geo.get_node_or_null("RuinasBarrotes")
	if tapon == null or barr == null:
		return 0
	var hechas: int = 0
	var solido: PackedByteArray = gen.solido.duplicate()
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		# el tapon cerrado, desde la cueva (la celda de suelo de fuera pegada a el)
		var dentro: Dictionary = {}
		for c in r["celdas"]:
			dentro[c] = true
		var fuera: Vector2i = _fuera_de(gen, r["tapon"], dentro)
		if fuera.x >= 0:
			_afirmar(_de_dentro(piso, fuera, dentro) == 0, "piso %d ruina %d: con la ruina CERRADA la arena no entra en ella" % [n, i])
		if not barr.lleva_puzle(i):
			continue
		tapon.abierta_ya(i)
		var cofre: Dictionary = {}
		var sr: Rect2i = r["salas"][int(r["cofre"])]
		for c in r["celdas"]:
			if sr.has_point(c):
				cofre[c] = true
		var con_abierta: int = 0
		for e in r["entradas"]:
			var f: Vector2i = _fuera_de(gen, e["celdas"], cofre)
			if f.x < 0:
				continue
			barr.cerrar_ya(i)
			var ech: int = _de_dentro(piso, f, cofre)
			_afirmar(ech == 0, "piso %d ruina %d: verja ECHADA, %d celdas de la sala del cofre en la arena" % [n, i, ech])
			barr.abiertos_ya(i)
			con_abierta = maxi(con_abierta, _de_dentro(piso, f, cofre))
			barr.cerrar_ya(i)
			hechas += 1
		print("[choque] piso %d ruina %d: con la verja abierta la arena coge %d celdas del cofre" % [n, i, con_abierta])
	_afirmar(gen.solido == solido, "piso %d: el trazado queda como estaba" % n)
	return hechas


# La celda de suelo pegada a 'puerta' que no es de ella ni de 'dentro'.
func _fuera_de(gen: DungeonGenerator, puerta: Array, dentro: Dictionary) -> Vector2i:
	for c in puerta:
		for d in _ACC.CRUZ:
			var v: Vector2i = (c as Vector2i) + d
			if gen.es_suelo(v) and not puerta.has(v) and not dentro.has(v):
				return v
	return Vector2i(-1, -1)


func _de_dentro(piso: Node, semilla: Vector2i, dentro: Dictionary) -> int:
	var f: Dictionary = _ACC.forma(piso, piso.gen.centro_px(semilla), ArenaCalculo.tam_deseado(6), [])
	var rect: Rect2i = f["rect"]
	var n: int = 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if dentro.has(Vector2i(x, y)) and ArenaCalculo.en_forma(rect, f["mascara"], Vector2i(x, y)):
				n += 1
	return n


# ---- 1) y 2) LAS COSAS QUE CHOCAN
func _cosas(piso: Node, n: int) -> void:
	var cuenta: Dictionary = {}
	for b in sala.piso.find_children("*", "StaticBody2D", true, false):
		var q: String = String(b.name)
		if q.begins_with("@"):
			q = "suelto de %s" % String(b.get_parent().name).rstrip("0123456789@")
		if q == "Muros" or q == "Choque":
			continue
		cuenta[q] = int(cuenta.get(q, 0)) + 1
		if _visto.has(q):
			continue
		for col in b.get_children():
			if col is CollisionShape2D and not col.disabled and await _pelea_junto_a(piso, col, "%s (piso %d)" % [q, n]):
				_visto[q] = true
				break
	print("[choque] piso %d: %s" % [n, str(cuenta)])


# Una pelea con el jugador pegado a 'col'. false = ahi no hay sitio para probar.
func _pelea_junto_a(piso: Node, col: CollisionShape2D, que: String) -> bool:
	var centro: Vector2 = col.global_position
	var lado: Vector2 = col.shape.get_rect().size
	var jug: Node2D = sala.jugador
	var sitio := Vector2.INF
	var libre = preload("res://scripts/ui/tactico/choque_mapa.gd")
	for k in 16:
		var p: Vector2 = centro + Vector2.RIGHT.rotated(TAU * k / 16.0) * (lado.length() * 0.5 + 34.0) - Vector2(0, 11)
		if libre.libre(piso, Rect2(p + Vector2(-13, 4), Vector2(26, 14))) and piso.actores._pisable_px(p) and piso.actores._pisable_px(p + Vector2(0, 18)) \
				and piso.actores._pisable_px(centro):
			sitio = p
			break
	if sitio == Vector2.INF:
		return false
	var e: Node2D = null
	for x in sala.piso.nodos(&"enemy"):
		if is_instance_valid(x) and not x.esta_muerto():
			if e == null:
				e = x
			else:
				(x as Node2D).global_position = Vector2(-99999, -99999)
	if e == null:
		return false
	jug.global_position = sitio
	e.global_position = sitio + (sitio - centro).normalized() * 40.0
	await _esperar(3)
	await sala.pelear([e], true)
	await _esperar(10)
	var combat: Node = null
	for x in get_tree().root.get_children() + sala.capas():
		if x is CanvasLayer:
			for h in x.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	if combat == null:
		_afirmar(false, "%s: se abre la pelea" % que)
		return true
	var tm = combat.turno_mapa
	jug.global_position = sitio
	_afirmar(tm._sobre_suelo(sitio, jug), "%s: al lado se puede estar" % que)
	var enc: Vector2 = centro - Vector2(0, 11)
	_afirmar(not tm._sobre_suelo(enc, jug), "%s: el jugador no se mete" % que)
	var he: Rect2 = tm._huella(e)
	_afirmar(not tm._sobre_suelo(centro - he.get_center(), e), "%s: el enemigo no se mete" % que)
	jug.global_position = enc
	_afirmar(tm._sobre_suelo(enc + (sitio - enc).normalized() * 3.0, jug), "%s: el que ya estaba dentro puede salir" % que)
	jug.global_position = sitio
	for c in combat._enemies:
		c.current_hp = 0.0
	combat.final_pelea._player_won = true
	combat._state = combat.State.FINISHED
	combat.acciones._on_continue_pressed()
	await _esperar(20)
	return true
