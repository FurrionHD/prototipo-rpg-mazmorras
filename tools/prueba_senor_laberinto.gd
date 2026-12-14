# LAS HABILIDADES DEL SEÑOR DEL LABERINTO (14/12; memoria minotauro-mutante), con una pelea de verdad en la sala:
#   1) la ficha: sus 5 habilidades y el Muro que para al 50 %.
#   2) LA ENCERRONA: 8 trozos (entidades), se enfria, y con una puesta no la repite.
#   3) LOS PASILLOS: 2 muros altos sin entidad, paralelos; dentro no se sale.
#   4) EL PISOTON EN SU PASILLO sin nadie a mano: el encauzado, por las bocas (pega al de la boca, no al de detras del muro).
#   5) EN SU PASILLO con alguien a mano: el de piedra, solo pinchos (sin losas).
#   6) EN CAMPO ABIERTO: losas con huecos mirando al mas cercano; los pinchos se hunden al turno siguiente.
#   7) MURO QUE PARA: se come el golpe (y el resto de ese hechizo), pone su muro y espera 3 turnos suyos.
# Sin ventana:
#   godot --headless --path . res://tools/prueba_senor_laberinto.tscn
extends Node

const MINO := "res://scenes/actors/enemy/guardian_rango.tres"

var sala = null
var _mal: int = 0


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


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _contar(mu, tipo: int) -> int:
	var n: int = 0
	for id in mu.lista:
		if int(mu.lista[id]["tipo"]) == tipo:
			n += 1
	return n


func _limpiar(mu) -> void:
	for id in mu.lista.keys():
		mu._caer(id)
	mu.lista.clear()


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_senor_laberinto", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	sala.poner(MINO, Vector2(170, 0), {"mutacion": "laberinto"})
	await _esperar(25)
	if (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)) == null:
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(8)
	var combat: Node = null
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var tm = combat.turno_mapa
	var mu = tm.muros
	var mh = tm.muros_hab
	var e: Combatant = combat._enemies[0]
	var al: Combatant = combat._aliados[0]
	var cu_al: Node2D = tm.cuerpo_de(al)
	var ENC: AbilityData = load("res://resources/abilities/senor_encerrona.tres")
	var PAS: AbilityData = load("res://resources/abilities/senor_pasillos.tres")
	var PIS: AbilityData = load("res://resources/abilities/senor_pisoton_piedra.tres")
	al.max_hp = 1.0e7
	al.current_hp = al.max_hp
	e.max_hp = 1.0e6
	e.current_hp = e.max_hp
	var poner_al = func(p: Vector2) -> void: cu_al.global_position += p - tm.pies_de(al)

	print("1) la ficha")
	var md: MutacionData = (tm.cuerpo_de(e).get("data") as EnemyData).mutacion_de(&"laberinto")
	_ver(md != null and md.habilidades.size() == 5 and md.nombre == "Señor del laberinto", "Señor del laberinto, 5 habilidades")
	# SU CUERPO «Muralla» (14/12), con alzar los muros, y el de la RABIA (cuerno partido), que no es el del minotauro normal
	var ed_s: EnemyData = tm.cuerpo_de(e).get("data")
	var sf_s: SpriteFrames = SpritesEnemigo.frames_de(ed_s, 0.5, true, &"laberinto")
	var sf_r: SpriteFrames = SpritesEnemigo.frames_variante(ed_s, &"laberinto", &"roto")
	_ver(sf_s != null and sf_s != SpritesEnemigo.frames_de(ed_s, 0.5) and sf_s.has_animation(&"mino_alzar_0"), "su cuerpo propio, con mino_alzar")
	_ver(sf_r != null and sf_r != sf_s and sf_r.has_animation(&"mino_alzar_3"), "y el de la rabia, el suyo")
	tm.pasivas_vista._sprite_roto(tm.cuerpo_de(e))
	_ver((tm.cuerpo_de(e).get("_sprite") as AnimatedSprite2D).sprite_frames == sf_r, "en rabia se le pone el suyo")
	_ver(e.mutacion == &"laberinto" and is_equal_approx(e.muro_para, 0.5), "lleva el Muro que para al 50 %% (%.2f)" % e.muro_para)

	print("2) la Encerrona")
	var pe: Vector2 = tm.pies_de(e)
	poner_al.call(pe + Vector2(-90, 0))
	_ver(mh.sirve(e, ENC), "le sirve con alguien cerca")
	combat.enemigos._enemy_use_ability(e, ENC, al)
	var trozos: int = 0
	for id in mu.lista:
		if mu.lista[id]["entidad"] != null:
			trozos += 1
	_ver(trozos == 8, "8 trozos con entidad (%d)" % trozos)
	_ver(int(e.ability_cooldowns.get(ENC, 0)) > 0, "se enfria")
	_ver(not mh.sirve(e, ENC), "con una puesta no la repite")
	_limpiar(mu)

	print("3) los Pasillos")
	poner_al.call(pe + Vector2(-110, 0))
	_ver(mh.sirve(e, PAS), "le sirven")
	combat.enemigos._enemy_use_ability(e, PAS, al)
	var altos: Array = []
	for id in mu.lista:
		if mu.lista[id]["alto"] and mu.lista[id]["entidad"] == null:
			altos.append(mu.lista[id])
	_ver(altos.size() == 2, "2 muros altos sin entidad (%d)" % altos.size())
	if altos.size() == 2:
		var d1: Vector2 = (altos[0]["b"] - altos[0]["a"]).normalized()
		var d2: Vector2 = (altos[1]["b"] - altos[1]["a"]).normalized()
		_ver(absf(d1.dot(d2)) > 0.99 and absf(d1.dot(Vector2.RIGHT)) > 0.99, "paralelos y hacia su presa")
	_ver(mh.en_su_pasillo(e), "esta en su pasillo")
	_ver(mh.no_sale(e, pe + Vector2(60, 0)) and not mh.no_sale(e, pe + Vector2(0, 80)), "anda por dentro, no se sale")

	print("4) el Pisoton en su pasillo, sin nadie a mano: encauzado")
	poner_al.call(pe + Vector2(-140, 0))   # en la boca, fuera del circulo de 70
	var ab2: AbilityData = mh.sustituir(e, PIS, false)
	_ver(ab2 != PIS and ab2.muro_hab == 4, "sale el encauzado")
	var f = tm.formas_golpe.forma_de(ab2, e, tm.pies_de(al))
	_ver(f.tipo == CombatFormas.Tipo.RECTANGULO and absf(f.dir.dot(Vector2.RIGHT)) > 0.99, "rectangulo a lo largo del pasillo")
	_ver(tm.formas_golpe._reparto_en(ab2, e, f).size() == 1, "le pega al de la boca")
	poner_al.call(pe + Vector2(0, 90))   # al lado, tras el muro
	_ver(tm.formas_golpe._reparto_en(ab2, e, tm.formas_golpe.forma_de(ab2, e, tm.pies_de(al))).is_empty(),
		"al de detras del muro, no")

	print("5) en su pasillo, con alguien a mano: solo pinchos")
	poner_al.call(pe + Vector2(-50, 0))
	_ver(mh.sustituir(e, PIS, false) == PIS, "sale el de piedra")
	combat.enemigos._enemy_use_ability(e, PIS, al)
	await _esperar(4)
	_ver(_contar(mu, mu.Tipo.LOSA) == 0 and _contar(mu, mu.Tipo.PINCHOS) == 1, "pinchos sin losas (%d losas)" % _contar(mu, mu.Tipo.LOSA))
	_limpiar(mu)
	mh.olvidar()

	print("6) en campo abierto: losas con huecos")
	tm.cuerpo_de(e).global_position += Vector2(0, -150)   # lejos del borde de la arena (alli no pone losas)
	pe = tm.pies_de(e)
	poner_al.call(pe + Vector2(-50, 0))
	combat.enemigos._enemy_use_ability(e, PIS, al)
	await _esperar(4)
	var losas: int = _contar(mu, mu.Tipo.LOSA)
	_ver(losas >= 15 and losas <= 21, "anillo con 3 huecos (%d losas de 30)" % losas)
	_ver(_contar(mu, mu.Tipo.PINCHOS) == 1, "y los pinchos")
	var hacia: Vector2 = tm.pies_de(al) + (tm.pies_de(al) - tm.pies_de(e)).normalized() * 60.0
	_ver(not mu.tapa_caja(Rect2(tm.pies_de(e).lerp(hacia, 0.9) - Vector2(3, 3), Vector2(6, 6))), "el hueco mira a su presa")
	_ver(mu.ve(al, e), "las losas no tapan la vista")
	tm.marcar_inicio_turno(al)
	_ver(_contar(mu, mu.Tipo.PINCHOS) == 0 and _contar(mu, mu.Tipo.LOSA) == losas, "los pinchos se hunden; las losas siguen")
	_limpiar(mu)

	print("7) Muro que para")
	e.muro_para = 1.0
	_ver(mh.mult_para(e, al, false) == 1.0, "el cuerpo a cuerpo no lo para")
	_ver(mh.mult_para(e, al) == 0.0 and _contar(mu, mu.Tipo.PARA) == 1, "para el golpe y brota su muro")
	_ver(mh.mult_para(e, al) == 0.0, "el resto de ese hechizo tambien")
	await _esperar(2)
	_ver(mh.mult_para(e, al) == 1.0, "el siguiente ya no (espera)")
	for _k in 3:
		mu.turno_de(e)
	_ver(_contar(mu, mu.Tipo.PARA) == 0, "su muro cae a su turno")
	await _esperar(2)
	_ver(mh.mult_para(e, al) == 0.0, "a los 3 turnos suyos, vuelve a parar")

	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
