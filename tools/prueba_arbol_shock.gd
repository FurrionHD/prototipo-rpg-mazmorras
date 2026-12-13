# PRUEBA (13/12): EL ARBOL DEL SHOCK TERMICO FULMINANTE en una pelea de verdad (sala propia; memoria arboles-magia-shock-termico).
# La ficha (Centro al rojo, Siempre prende, comunes del Nv5), EL SHOCK (el golpe de Agua sobre la Quemadura) y lo que cuelga de
# el: Shock mas fuerte, Vidrio roto, Escarcha, Tercer golpe (el doble al del shock) y CRISTAL (el doble del siguiente golpe, se
# rompe, se va al empezar su turno, no a los jefes); el suelo que se queda (Vapor, Obsidiana que corta) y que todo LLEGA al
# jugador (la huella del suelo y el estado Cristal). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_shock.tscn
extends "res://tools/arbol_magia_comun.gd"

const SHOCK := "res://resources/spells/shock_termico.tres"
const QUEMA := StatusEffects.Id.QUEMADURA
const CRISTAL := StatusEffects.Id.CRISTAL


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(SHOCK, ids)
	sp.efectos = []   # sin tiradas: la Quemadura la pone la prueba
	return sp


func _sanos() -> void:
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp


# Lo que le quita el hechizo a 'o' (con o sin Quemadura puesta antes).
func _quita(sp: SpellData, o: Combatant, punto: Vector2, con_quema: bool) -> float:
	_limpiar()
	_sanos()
	seed(77)
	if con_quema:
		o.apply_status(QUEMA)
	var hp: float = o.current_hp
	await _soltar(sp, punto, [o])
	return hp - o.current_hp


func _correr() -> void:
	_fichas(SHOCK, 27)
	# --- LA FICHA ---
	var rojo: SpellData = _montar(SHOCK, ["centro_al_rojo"])
	_ver(is_equal_approx(rojo.forma_radio, 52.5) and rojo.forma_caida == [1.6, 1.1], "Centro al rojo: 1,5 casillas, borde x1,1")
	_ver(is_equal_approx(_montar(SHOCK, ["centro_al_rojo", "siempre_prende_a"]).prob_estado, 0.95), "Siempre prende: 95 % (el techo)")
	var a5: Array = ["centro_al_rojo", "siempre_prende_a", "vidrio_roto_a"]
	_ver(is_equal_approx(_montar(SHOCK, a5 + ["mas_alcance_a"]).forma_rango, 245.0), "Mas alcance: 7 casillas")
	_ver(is_equal_approx(_montar(SHOCK, a5 + ["circulo_mas_grande_a"]).forma_radio, 70.0), "Circulo mas grande: +0,5 casillas")

	if not await _abrir("prueba_arbol_shock", 3):
		_fin()
		return
	var desde: Vector2 = centro + Vector2(-140, 0)
	var punto: Vector2 = desde + Vector2(120, 0)
	_colocar(quien, desde)
	_colocar(enes[0], punto)
	_colocar(enes[1], desde + Vector2(0, 300))
	_colocar(enes[2], desde + Vector2(60, 330))
	for e in enes:   # que aguanten: se mide el daño
		(e as Combatant).max_hp = 1000000.0
		(e as Combatant).inmune_estados = []   # (los slimes no sangran; aqui se mira la obsidiana)
	_sanos()
	await _esperar(3)
	var o: Combatant = enes[0]

	# --- EL SHOCK ---
	var seco: float = await _quita(_quieta([]), o, punto, false)
	var con: float = await _quita(_quieta([]), o, punto, true)
	_ver(con > seco * 1.1 and not o.has_status(QUEMA), "El shock: con Quemadura pega mas (%.0f -> %.0f) y la gasta" % [seco, con])
	var flojo: float = await _quita(_quieta(["centro_al_rojo"]), o, punto, true)
	var fuerte: SpellData = _quieta(["centro_al_rojo"])
	fuerte.shock_mult = _montar(SHOCK, ["centro_al_rojo", "shock_mas_fuerte"]).shock_mult
	var mas: float = await _quita(fuerte, o, punto, true)
	_ver(is_equal_approx(fuerte.shock_mult, 0.8) and mas > flojo * 1.05, "Shock mas fuerte: pega mas (%.0f -> %.0f)" % [flojo, mas])

	# --- VIDRIO ROTO y ESCARCHA ---
	var vid: SpellData = _quieta(a5)
	await _quita(vid, o, punto, false)
	_ver(not o.has_status(StatusEffects.Id.VULNERABLE), "Vidrio roto: sin shock, nada")
	await _quita(vid, o, punto, true)
	_ver(o.has_status(StatusEffects.Id.VULNERABLE), "Vidrio roto: con shock, Vulnerable")
	await _quita(_quieta(["centro_al_rojo", "siempre_prende_a", "escarcha"]), o, punto, true)
	_ver(o.has_status(StatusEffects.Id.CONGELADO) or o.cargas_control(StatusEffects.Id.CONGELADO) >= 3, "Escarcha: 3 cargas de Congelado (%d)" % o.cargas_control(StatusEffects.Id.CONGELADO))

	# --- TERCER GOLPE ---
	var ter: SpellData = _quieta(["tercer_golpe"])
	var sin3: SpellData = ter.duplicate()
	sin3.tercer_golpe = 0.0
	var extra_seco: float = await _quita(ter, o, punto, false) - await _quita(sin3, o, punto, false)
	var extra_shock: float = await _quita(ter, o, punto, true) - await _quita(sin3, o, punto, true)
	_ver(extra_seco > 0.0, "Tercer golpe: uno mas de Hielo (%.0f)" % extra_seco)
	_ver(absf(extra_shock / maxf(extra_seco, 1.0) - 2.0) < 0.35, "Tercer golpe: el doble al que sufre el shock (x%.2f)" % (extra_shock / maxf(extra_seco, 1.0)))

	# --- CRISTAL (con el tercer golpe: no se lo rompe el mismo hechizo) ---
	var cri: SpellData = _quieta(["tercer_golpe", "vapor", "siempre_prende_b", "cristal_b"])
	await _quita(cri, o, punto, true)
	_ver(o.has_status(CRISTAL), "Cristal: el que sufre el shock queda dentro (y el tercer golpe no se lo rompe)")
	_ver(not o.statuses.any(func(x): return x.id() == CRISTAL and x.is_stun()), "Cristal: no quita el turno")
	combat._fx.cancelar()   # (aqui los golpes no se animan: con la cola vacia, lo que lleva se ve ya)
	var vis = t.pixel_bichos.cristal_visual
	var sale: bool = await _esperar_a(func() -> bool: return vis._costras.has(o) and is_instance_valid(vis._costras[o]), 5.0)
	_ver(sale, "Cristal: se dibuja sobre el cuerpo")
	var nodo = vis._costras.get(o)
	var hp: float = o.current_hp
	o.take_damage(100.0, true)
	_ver(o.has_status(CRISTAL) and is_equal_approx(hp - o.current_hp, 100.0), "Cristal: el daño con el tiempo ni lo rompe ni se dobla")
	hp = o.current_hp
	o.take_damage(100.0)
	_ver(is_equal_approx(hp - o.current_hp, 200.0) and not o.has_status(CRISTAL), "Cristal: el siguiente golpe hace el doble y lo rompe (%.0f)" % (hp - o.current_hp))
	hp = o.current_hp
	o.take_damage(100.0)
	_ver(is_equal_approx(hp - o.current_hp, 100.0), "Cristal: el de despues, normal")
	var estalla: bool = await _esperar_a(func() -> bool: return not is_instance_valid(nodo) or nodo._rompe_t >= 0.0, 5.0)
	_ver(sale and estalla and not vis._costras.has(o), "Cristal: al romperse, estalla en esquirlas")
	o.apply_status(CRISTAL, 1)
	o.tick_statuses()
	_ver(not o.has_status(CRISTAL), "Cristal: si no le golpean, se rompe solo al empezar su turno")
	o.es_jefe = true
	await _quita(cri, o, punto, true)
	_ver(not o.has_status(CRISTAL), "Cristal: a un jefe no")
	o.es_jefe = false
	_ver(not combat.magia.nodos_magia.shock._no_cabe(o), "Cristal: un slime normal si cabe")
	o.inmune_estados = [CRISTAL]
	_ver(combat.magia.nodos_magia.shock._no_cabe(o), "Cristal: el que lo dice en su ficha (el Trent), no")
	o.inmune_estados = []
	_ver((load("res://scenes/actors/enemy/trent.tres").inmune_estados as Array).has(CRISTAL), "Cristal: el Trent lo lleva en su ficha")
	# LLEGA AL JUGADOR: va en la instantanea, que es de donde lo lee la otra pantalla para dibujarlo
	o.apply_status(CRISTAL, 1)
	_ver(combat.espejo.instantanea_red._estados_red(o).any(func(x): return int(x[0]) == CRISTAL), "Cristal: viaja a los jugadores en la instantanea")
	_ver(ResourceLoader.exists("res://assets/ui/estados/cristal.png"), "Cristal: con su icono")

	# --- EL SUELO QUE SE QUEDA (y su huella en la red) ---
	for caso in [["vapor", 27, StatusEffects.Id.CEGUERA], ["obsidiana_que_corta", 26, StatusEffects.Id.SANGRADO]]:
		t._charcos.clear()
		t.huellas_red._huellas_red.clear()
		var su: SpellData = _quieta(["tercer_golpe", caso[0]])
		su.suelo_prob = 1.0
		await _quita(su, o, punto, false)
		var zonas: Array = t._charcos.values().filter(func(z): return String(z.get("grande", "")) == "suelo_magia")
		_ver(zonas.size() == 1 and int(zonas[0]["turnos"]) == 2 and roundi(zonas[0]["f"].apertura) == int(caso[1]), "%s: el suelo se queda 2 turnos con su dibujo" % caso[0])
		var viaja: bool = t.huellas_red._huellas_red.values().any(func(h): return roundi(float(h[10])) == int(caso[1]))
		_ver(viaja, "%s: el suelo viaja a los jugadores" % caso[0])
		_limpiar()
		hp = o.current_hp
		var puesto: bool = false
		for _i in 20:   # (la probabilidad tiene techo: 95 %)
			combat.magia.nodos_magia.poco.suelo.turno_enemigo(o)
			puesto = puesto or o.has_status(caso[2])
		_ver(puesto, "%s: al empezar su turno dentro, %s" % [caso[0], StatusEffects.def(caso[2])["nombre"]])
		_ver((hp - o.current_hp > 0.0) == (caso[0] == "obsidiana_que_corta"), "%s: daño solo la obsidiana (%.0f)" % [caso[0], hp - o.current_hp])
	_fin()
