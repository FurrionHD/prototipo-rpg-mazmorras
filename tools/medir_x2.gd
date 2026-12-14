# MEDIR EL x2 (14/12, el jefe: "todo el combate se tiene que poder poner a x2"; "empezamos con el repaso del x2").
# Lanza cada habilidad (de los enemigos, de tus armas y las magias de ataque) al aire, primero a x1 y luego a x2, y mide en
# FOTOGRAMAS (con --fixed-fps 60 no depende de lo rapido que vaya el PC):
#   - COLA: hasta que la pelea queda libre (cola de efectos vacia y nadie deslizandose/saltando): lo que se espera de verdad.
#   - VISTO: el ultimo fotograma en que DESAPARECE algo de la pantalla (efectos sueltos, numeros...): lo que se ve.
# A x2 las dos tienen que bajar a la mitad. Lo que se queda por encima de x0,7 NO respeta el x2 y sale en la lista.
#   godot --headless --fixed-fps 60 --path . res://tools/medir_x2.tscn
#   (con -- solo=<texto> mide solo las que llevan ese texto en la ruta)
extends Node

const TOPE := 60 * 12         # fotogramas como mucho por medida (12 s a x1)
const QUIETO := 60 * 5        # si en 5 s no se va nada y la cola esta libre, ya ha acabado
const UMBRAL := 0.7           # x2 / x1 por encima de esto = no respeta el x2
const MINIMO := 12            # lo que dura menos de 0,2 s a x1 no se mira (no da para medir)

var sala
var _filas: Array = []        # [nombre, cola1, cola2, visto1, visto2]
var _solo := ""
var _ver := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("solo="):
			_solo = a.substr(5)
		if a == "ver":
			_ver = true
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _esperar_a(cond: Callable, tope_f: int) -> void:
	var f := 0
	while not cond.call() and f < tope_f:
		f += 1
		await get_tree().process_frame


func _rutas_en(carpetas: Array) -> Array:
	var out: Dictionary = {}
	var re := RegEx.new()
	re.compile("res://resources/abilities/[a-z_0-9]+\\.tres")
	for carpeta in carpetas:
		var d := DirAccess.open(carpeta)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".tres"):
				for m in re.search_all(FileAccess.get_file_as_string(carpeta.path_join(f))):
					out[m.get_string()] = true
	var l: Array = out.keys()
	l.sort()
	return l


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("medir_x2", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	sala.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(-220, 70), {})
	await _esperar(25)
	if await sala.pelear(get_tree().get_nodes_in_group("enemy"), false) == null:
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	var combat: Node = null
	await _esperar(5)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	if combat == null:
		print("MAL: la pelea no es tactica")
		get_tree().quit(1)
		return
	var t = combat.turno_mapa
	await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 60 * 30)
	var al: Array = combat._aliados
	var e: Combatant = combat._enemies[0]

	for ruta in _rutas_en(["res://scenes/actors/enemy"]):
		await _par(combat, t, e, al, load(ruta), true)
	for ruta in _rutas_en(["res://resources/weapons", "res://resources/shields", "res://resources/wands"]):
		await _par(combat, t, al[0], [e], load(ruta), false)
	var d := DirAccess.open("res://resources/spells")
	for f in d.get_files():
		if f.ends_with(".tres"):
			var sp = load("res://resources/spells/" + f)
			if sp is SpellData and (sp as SpellData).tipo == SpellData.TipoEfecto.ATAQUE:
				await _par(combat, t, al[0], [e], sp, false)
	combat._aplicar_velocidad(1.0)

	print("\n=== MEDIDAS (fotogramas a 60: x1 -> x2, y x2/x1) ===")
	var malas: Array = []
	for r in _filas:
		var rc: float = float(r[2]) / maxf(1.0, float(r[1]))
		var rv: float = float(r[4]) / maxf(1.0, float(r[3]))
		var mala: bool = (r[1] >= MINIMO and rc > UMBRAL) or (r[3] >= MINIMO and rv > UMBRAL)
		print("%s %-46s cola %4d -> %4d (%.2f)   visto %4d -> %4d (%.2f)  %s" % ["!!" if mala else "  ", r[0], r[1], r[2], rc, r[3], r[4], rv, r[5]])
		if mala:
			malas.append(r[0])
	print("\nNO RESPETAN EL x2 (%d de %d): %s" % [malas.size(), _filas.size(), ", ".join(malas)])
	print("=== FIN ===")
	get_tree().quit(0)


func _separar(t, quien: Combatant, otros: Array) -> void:
	var ar = t._arena()
	var centro: Vector2 = ar.rect.get_center() if ar != null else t.pies_de(quien)
	var lejos := Vector2.LEFT if t._en_arena(centro + Vector2(-300, 0)) else Vector2.RIGHT
	t._colocar(quien, t.cuerpo_de(quien), centro - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	for i in otros.size():
		var o: Combatant = otros[i]
		var s: Vector2 = centro + lejos * (300 + 25 * (i % 2)) + Vector2(0, -60 + 40 * i)
		t._colocar(o, t.cuerpo_de(o), s - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))


# Que no coja turno nadie mas mientras se mide (la pausa de lectura, sin fin): lo suyo se mide solo.
func _congelar(combat) -> void:
	if combat._state == combat.State.ADVANCING or combat._state == combat.State.PAUSED:
		combat._state = combat.State.PAUSED
		combat._pause_left = 999.0


func _libre(combat, t) -> bool:
	return (combat._fx == null or not combat._fx.ocupado()) and t.crias._deslices.is_empty() and t.deslices._saltos.is_empty()


func _par(combat, t, quien: Combatant, otros: Array, cosa: Resource, enemigo: bool) -> void:
	if cosa == null or (_solo != "" and not cosa.resource_path.contains(_solo)):
		return
	if cosa is AbilityData:
		var ab: AbilityData = cosa
		if not t.formas_golpe.usa_huella(ab) or ab.forma_a_aliados or ab.constelacion or ab.mirada:
			return
	elif not t.hechizos_mapa.usa_huella_hechizo(cosa):
		return
	var m1: Array = await _medir(combat, t, quien, otros, cosa, enemigo, 1.0)
	var m2: Array = await _medir(combat, t, quien, otros, cosa, enemigo, 2.0)
	var nombre: String = "%s (%s)" % [cosa.get("nombre"), cosa.resource_path.get_file().get_basename()]
	_filas.append([nombre, m1[0], m2[0], m1[1], m2[1], m2[2]])


# [cola, visto] en fotogramas desde que se lanza.
func _medir(combat, t, quien: Combatant, otros: Array, cosa: Resource, enemigo: bool, vel: float) -> Array:
	combat._aplicar_velocidad(1.0)
	await _esperar_a(func() -> bool: return _libre(combat, t), 60 * 10)
	await _esperar(30)
	for c in combat._aliados + combat._enemies:
		c.max_hp = 999999.0
		c.current_hp = 999999.0
		c.max_mp = 99999.0
		c.current_mp = 99999.0
		c.current_energy = 99999.0
		c.statuses.clear()
	_separar(t, quien, otros)
	await _esperar(3)
	combat._aplicar_velocidad(vel)
	await _esperar(2)
	# Lo que nace MIENTRAS dura la accion (antes de quedar libre) es suyo; lo de despues, del turno siguiente.
	var suyos: Dictionary = {}
	var estado := {"abierto": true, "f": 0, "ultimo": 0, "quien": ""}
	# Los botones del menu (se rehacen al cambiar de turno) no son efectos.
	var al_nacer := func(n: Node): if estado["abierto"] and not (n is BaseButton or n.get_parent() is BaseButton): suyos[n.get_instance_id()] = true
	var al_irse: Callable
	var _avisa := func(n: Node): if suyos.has(n.get_instance_id()) and _ver and n.get_script() != null and n is Node2D:
		print("     se va f%d %s ritmo=%s modo=%s" % [estado["f"], n.get_script().resource_path.get_file(), n.get("_ritmo"), n.get("modo")])
	al_irse = func(n: Node): if suyos.erase(n.get_instance_id()):
		estado["ultimo"] = estado["f"]
		estado["quien"] = (n.get_script().resource_path.get_file() if n.get_script() != null else n.get_class())
		if n is EfectoPixel and not (n as EfectoPixel)._capas.is_empty() and (n as EfectoPixel)._capas[0].texture != null:
			estado["quien"] += " " + (n as EfectoPixel)._capas[0].texture.resource_path.get_file() + " r%.2f fps%.0f" % [n._ritmo, n._fps]
	get_tree().node_added.connect(al_nacer)
	get_tree().node_removed.connect(_avisa)
	get_tree().node_removed.connect(al_irse)
	var lejos: Vector2 = (t.pies_de(quien) - t.pies_de(otros[0])).normalized()
	if cosa is AbilityData:
		quien.ability_cooldowns.erase(cosa)
		if enemigo:
			combat.enemigos._enemy_use_ability(quien, cosa, otros[0])
		else:
			combat._player = quien
			combat._state = combat.State.WAITING_PLAYER
			t.ataque_enemigo.anotar_apunte([t.pies_de(quien).x + lejos.x * 40.0, t.pies_de(quien).y + lejos.y * 40.0])
			combat.habilidades._usar_habilidad(cosa, true)
	else:
		combat._player = quien
		combat._casteos[quien] = {"spell": cosa, "idx": 0, "punto": t.pies_de(quien) + lejos * 60.0}
		combat.magia._resolver_hechizo(cosa, otros[0])
	var cola := -1
	var seguidas := 0
	for f in TOPE:
		estado["f"] = f
		_congelar(combat)
		await get_tree().process_frame
		var libre: bool = _libre(combat, t)
		if _ver and f % 20 == 0:
			print("   f%d x%.0f fx=%s deslices=%d saltos=%d" % [f, vel, combat._fx.ocupado(), t.crias._deslices.size(), t.deslices._saltos.size()])
		seguidas = seguidas + 1 if libre else 0
		if cola < 0 and seguidas >= 3:
			cola = f - 1
			estado["abierto"] = false
		if cola >= 0 and (suyos.is_empty() or f - maxi(cola, int(estado["ultimo"])) >= QUIETO):
			break
	get_tree().node_added.disconnect(al_nacer)
	get_tree().node_removed.disconnect(al_irse)
	get_tree().node_removed.disconnect(_avisa)
	var visto: int = estado["ultimo"]   # lo que se QUEDA (charcos, estados) no cuenta: solo lo ultimo que se fue
	if cosa is SpellData:
		combat._casteos.erase(quien)
	return [cola if cola >= 0 else TOPE, visto, estado["quien"]]
