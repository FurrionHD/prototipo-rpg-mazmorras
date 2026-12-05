# PRUEBA (05/12): EL ARBOL DE LA DESCARGA en una pelea de verdad (sala propia, cinco slimes en fila a un salto de cadena).
# Mira lo que hace cada nodo que cambia la pelea (nodos_magia.gd): la cadena de siempre, Ensañarse, Vuelta al primero,
# Mas saltos, Sobretension, Espasmo, Paraiso del mazon, Descarga a tierra, Descarga doble; y la ficha de cada nodo
# (texto_nodo_magia.gd) y su coste de mana (x2,5 por nivel).
#   godot --headless --path . res://tools/prueba_arbol_descarga.tscn
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const TEXTO = preload("res://scripts/ui/arbol/texto_nodo_magia.gd")
const DESCARGA := "res://resources/spells/descarga.tres"

var sala
var _mal := 0


func _ready() -> void:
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


# Golpes DE VERDAD que recibe 'a' (de quien sea: los rebotes salen de la victima anterior).
func _golpes_a(combat, a: Combatant) -> int:
	var bv = combat._bloque_de(a)
	var n := 0
	for ev in combat._fx._cola:
		if is_same(ev["bv"], bv) and not bool(ev.get("solo_dibujo", false)):
			n += 1
	return n


func _colocar(t, c: Combatant, pies: Vector2) -> void:
	t._colocar(c, t.cuerpo_de(c), pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))


func _soltar(combat, quien: Combatant, sp: SpellData, punto: Vector2, otros: Array) -> Array:
	await _esperar_a(func() -> bool: return not combat._fx.ocupado(), 6.0)
	var antes: Array = otros.map(func(o): return _golpes_a(combat, o))
	combat._player = quien
	combat._casteos[quien] = {"spell": sp, "idx": sp.longitud(), "punto": punto}
	combat.magia._resolver_hechizo(sp, otros[0])
	combat._casteos.erase(quien)
	var out: Array = []
	for k in otros.size():
		out.append(_golpes_a(combat, otros[k]) - int(antes[k]))
	return out


# Sin el SALPICON de la ficha (el 50 % al de al lado): aqui se mira solo la cadena.
func _montar(ids: Array) -> SpellData:
	var sp: SpellData = (Mejoras.montar(load(DESCARGA), ids) as SpellData).duplicate()
	sp.dano_salpicon = 0.0
	return sp


func _limpiar(enes: Array) -> void:
	for e in enes:
		var c: Combatant = e
		c.statuses.clear()
		c.ctrl_cargas.clear()


func _correr() -> void:
	# --- LA FICHA DE CADA NODO, sin pelea ---
	var base: SpellData = load(DESCARGA)
	_ver(base.arbol.size() == 25, "la Descarga lleva su arbol: 14 nodos y la linea (%d)" % base.arbol.size())
	for n in base.arbol:
		var falta: Array = []
		for c in (n.cambios as Dictionary):
			if not (String(c) in base):
				falta.append(c)
		_ver(falta.is_empty(), "%s: todo lo que cambia existe en la ficha %s" % [n.nombre, str(falta)])
		if String(n.id).begins_with("linea_"):
			continue
		var lineas: Array = preload("res://scripts/ui/arbol_mejoras_ui.gd").texto_cambios(base, n, [])
		var cruda: bool = lineas.any(func(l): return String(l).contains("_"))
		_ver(lineas.size() >= 2 and not cruda, "%s: su ficha -> %s" % [n.nombre, " | ".join(lineas)])
	var nv2: SpellData = _montar(["ensanarse"])
	_ver(nv2.coste_mana == 15, "el mana sube x2,5 por nivel: 6 -> %d en el nivel 2" % nv2.coste_mana)

	# --- EN LA PELEA ---
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_arbol_descarga", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	for k in 5:
		sala.poner("res://scenes/actors/enemy/slime.tres", Vector2(-200 - 40 * k, 60), {})
	await _esperar(25)
	var combat: Node = await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)
	if combat == null:
		print("MAL: no se abre la pelea tactica")
		get_tree().quit(1)
		return
	var t = combat.turno_mapa
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0):
		print("MAL: no llego un turno de los tuyos")
		get_tree().quit(1)
		return
	var quien: Combatant = combat._aliados[0]
	var enes: Array = combat._enemies.duplicate()
	if enes.size() < 5:
		print("MAL: no estan los cinco (%d)" % enes.size())
		get_tree().quit(1)
		return
	for c in combat._aliados + combat._enemies:
		c.max_hp = 999999.0
		c.current_hp = 999999.0
		c.max_mp = 99999.0
		c.current_mp = 99999.0
	var centro: Vector2 = t._arena().rect.get_center()
	for k in range(1, combat._aliados.size()):
		_colocar(t, combat._aliados[k], centro + Vector2(-120 + 40 * k, 160))
	_colocar(t, quien, centro + Vector2(-120, 0))
	# Entre cuerpos, 52 px: fuera del salpicon (SALPICON_MIN 45) y dentro del salto de la cadena (60).
	# El hueco que mide la cadena va de los pies del uno al cuerpo del otro: se mide con dos puestos y se corrige.
	_colocar(t, enes[0], centro)
	_colocar(t, enes[1], centro + Vector2(100.0, 0))
	await _esperar(3)
	var resta: float = 100.0 - t.hueco_entre(enes[0], enes[1])
	var paso: float = 53.0 + resta
	for k in 5:
		_colocar(t, enes[k], centro + Vector2(paso * k, 0))
	await _esperar(3)
	print("  (hueco entre vecinos: %.1f)" % t.hueco_entre(enes[0], enes[1]))
	var a: Combatant = enes[0]
	var punto: Vector2 = t.bulto_de(a).get_center()

	_limpiar(enes)
	var g: Array = await _soltar(combat, quien, _montar([]), punto, enes)
	_ver(g[0] == 1 and g[1] == 1 and g[2] == 1 and g[3] == 1 and g[4] == 0, "la de siempre: el primero y 3 saltos a los de al lado %s" % str(g))

	g = await _soltar(combat, quien, _montar(["ensanarse"]), punto, enes)
	_ver(g[0] == 4 and g[1] == 0, "Ensañarse: los 3 rebotes vuelven al primero %s" % str(g))

	g = await _soltar(combat, quien, _montar(["ensanarse", "sobretension", "vuelta_al_primero"]), punto, enes)
	_ver(g[0] == 5 and g[1] == 0, "Vuelta al primero: uno mas al primero %s" % str(g))

	g = await _soltar(combat, quien, _montar(["cadena_viva", "mas_saltos"]), punto, enes)
	_ver(g == [1, 1, 1, 1, 1], "Mas saltos: llega a los cinco y el que sobra no repite %s" % str(g))

	# SOBRETENSION: +30 % al electrizado
	var sobre: SpellData = _montar(["ensanarse", "sobretension"])
	_limpiar(enes)
	var m0: float = combat.magia.nodos_magia.mult_golpe(sobre, a)
	a.apply_status(StatusEffects.Id.RAYO)
	var m1: float = combat.magia.nodos_magia.mult_golpe(sobre, a)
	_ver(is_equal_approx(m0, 1.0) and is_equal_approx(m1, 1.3), "Sobretension: x%.2f sin electrizar, x%.2f electrizado" % [m0, m1])

	# ESPASMO: con Ensañarse, cada golpe al electrizado le mete una carga de Aturdido
	_limpiar(enes)
	a.apply_status(StatusEffects.Id.RAYO)
	await _soltar(combat, quien, _montar(["ensanarse", "sobretension", "espasmo"]), punto, enes)
	_ver(a.has_status(StatusEffects.Id.ATURDIDO) or a.cargas_control(StatusEffects.Id.ATURDIDO) >= 2,
		"Espasmo: el electrizado acaba Aturdido o con cargas (%s)" % a.texto_barra(StatusEffects.Id.ATURDIDO))

	# PARAISO DEL MAZON: el Electrizado le baja mas la resistencia al control
	_limpiar(enes)
	a.apply_status(StatusEffects.Id.RAYO)
	var r0: float = a._resist_control_extra()
	await _soltar(combat, quien, _montar(["ensanarse", "sobretension", "espasmo", "paraiso_del_mazon"]), punto, enes)
	var r1: float = a._resist_control_extra()
	_ver(r1 < r0 - 0.1, "Paraiso del mazon: resistencia al control %.2f -> %.2f" % [r0, r1])

	# DESCARGA A TIERRA (con probabilidad entera, para no depender de la suerte): el de al lado, a 40 px
	_limpiar(enes)
	_colocar(t, enes[1], centro + Vector2(resta + 30.0, 0))
	await _esperar(3)
	var tierra: SpellData = _montar(["cadena_viva", "mas_saltos", "cadena_creciente", "descarga_a_tierra"]).duplicate()
	tierra.a_tierra_prob = 1.0
	tierra.rebote_estados = false
	tierra.prob_estado = 0.0
	tierra.rebotes = 0
	tierra.rebotes_nuevos = 0
	await _soltar(combat, quien, tierra, punto, enes)
	_ver(enes[1].has_status(StatusEffects.Id.RAYO), "Descarga a tierra: el de al lado del ultimo queda electrizado")

	# DESCARGA DOBLE (con probabilidad entera): la vida que le quita, el doble que sin ella
	_colocar(t, enes[1], centro + Vector2(paso, 0))
	await _esperar(3)
	_limpiar(enes)
	var una: SpellData = _montar(["ensanarse", "sobretension", "vuelta_al_primero", "descarga_doble"]).duplicate()
	una.doble_prob = 0.0
	var doble: SpellData = una.duplicate()
	doble.doble_prob = 1.0
	var hp0: float = a.current_hp
	await _soltar(combat, quien, una, punto, enes)
	var p1: float = hp0 - a.current_hp
	_limpiar(enes)
	hp0 = a.current_hp
	await _soltar(combat, quien, doble, punto, enes)
	var p2: float = hp0 - a.current_hp
	_ver(p2 > p1 * 1.6, "Descarga doble: sale dos veces (le quita %.0f, sin ella %.0f)" % [p2, p1])

	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)
