# EL REY INMORTAL (14/12; memoria minotauro-mutante), con una pelea de verdad en la sala:
#   1) la ficha (3 hechizos, baston, alma = 15 %, su pasiva con texto) y que pega con la Magia lo que el otro con la Fuerza
#   2) EL ALMA: luz entera al alma, contundente a medias, corte a la vida, lo que sobra a la vida
#   3) SE DESMORONA con alma, no se le puede hacer nada, en su turno se levanta con el 35 % y sin alma; la segunda vez muere
#   4) LAS FORMAS: centro 60, anillo 60-130 (dentro a salvo), 6 calles sin sumarse, la Caida al mas lejano y le persigue 30 px
#   5) tras el centro se le queda cargando el de fuera; LA RED: alma, desmoronado y el hueco del anillo
#   6) su circulo se pinta en vez de la marca roja; su cuerpo cambia con el alma
#   godot --headless --path . res://tools/prueba_rey_inmortal.tscn
extends Node

const MINO := "res://scenes/actors/enemy/guardian_rango.tres"
const _TAlma = preload("res://scripts/core/combatant/alma.gd")
var sala: Node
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


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_rey_inmortal", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	sala.poner(MINO, Vector2(150, 0), {"mutacion": "inmortal"})
	await _esperar(25)
	var combat = await sala.pelear(get_tree().get_nodes_in_group("enemy"), false)
	if combat == null:
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(8)
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var tm = combat.turno_mapa
	var e: Combatant = combat._enemies[0]
	var a: Combatant = combat._aliados[0]
	print("1) LA FICHA")
	_ver(e.nombre.contains("Rey inmortal") and e.habilidades.size() == 3 and e.basico_propio != null, "%s, 3 hechizos y su baston" % e.nombre)
	_ver(is_equal_approx(e.alma_max, e.max_hp * 0.15) and e.alma == e.alma_max, "alma = 15 %% de su vida (%.0f de %.0f)" % [e.alma, e.max_hp])
	var normal: Combatant = (load(MINO) as EnemyData).crear_combatant(e.sprite_t, true, true, &"laberinto", 12)
	var rey: Combatant = (load(MINO) as EnemyData).crear_combatant(e.sprite_t, true, true, &"inmortal", 12)
	print("     ataque: Señor %.1f (fisico), Rey %.1f (magico)" % [normal.atk(), rey.atk_magico()])
	_ver(rey.atk_magico() >= normal.atk() * 0.95, "su Ataque magico no es menos que el fisico del Señor")
	var ins = e.get_status(StatusEffects.Id.ALMA_INMORTAL)
	_ver(ins != null, "lleva su pasiva a la vista")
	for t in preload("res://scripts/core/estados/tabla_estados_minotauro.gd").texto(StatusEffects.Id.ALMA_INMORTAL, e):
		print("     «%s»" % t)
	print("2) EL ALMA")
	e.max_hp = 1000.0
	e.current_hp = 1000.0
	e.alma_max = 150.0
	e.alma = 150.0
	_TAlma.elem(e, Elementos.Elemento.LUZ)
	e.take_damage(40.0)
	_ver(e.alma == 110.0 and e.current_hp == 1000.0, "luz: todo al alma (alma %.0f, vida %.0f)" % [e.alma, e.current_hp])
	_TAlma.apuntar(e, 0.0, true)
	e.take_damage(40.0)
	_ver(e.alma == 90.0 and e.current_hp == 980.0, "contundente: la mitad a cada una")
	_TAlma.apuntar(e, 0.0, false)
	e.take_damage(40.0)
	e.take_damage(10.0)
	e.take_damage(10.0, true)
	_ver(e.alma == 90.0 and e.current_hp == 920.0, "corte, sin apuntar y con el tiempo: a la vida")
	var g: Dictionary = StatsMath.resolve_attack(a, e, false, 100.0, 0.0, 0.0, false)
	var esperada: float = 0.5 if a.dano_tipo == 1 else 0.0
	_ver(is_equal_approx(e.alma_parte, esperada), "el golpe de verdad lo apunta (arma tipo %d -> %.1f)" % [a.dano_tipo, e.alma_parte])
	_TAlma.elem(e, Elementos.Elemento.LUZ)
	e.take_damage(100.0)
	_ver(e.alma == 0.0 and e.current_hp == 910.0, "lo que sobra al romperse, a la vida")
	e.take_damage(0.0)
	var m: Combatant = rey
	m.alma = 0.0
	m.take_damage(m.max_hp * 2.0)
	_ver(not m.is_alive(), "sin alma, muere a la primera")
	print("3) SE DESMORONA Y SE LEVANTA")
	e.alma = 30.0
	e.take_damage(5000.0)
	_ver(e.is_alive() and e.recompone == 1 and e.no_elegible(), "con alma no muere: desmoronado y no se le puede elegir")
	e.take_damage(500.0)
	e.apply_status(StatusEffects.Id.ATURDIDO, 2)
	_ver(e.current_hp == 1.0 and not e.aturdido() and tm.radio_de(e) == 0.0, "no recibe daño ni estados, ni anda")
	await _esperar(5)
	combat.enemigos._enemy_turn(e)
	_ver(e.recompone == 0 and is_equal_approx(e.current_hp, 350.0) and e.alma == 0.0, "en su turno: 35 %% de vida y sin alma (%.0f)" % e.current_hp)
	print("4) LAS FORMAS")
	e.alma = 150.0
	e.current_hp = 1000.0
	var pies: Vector2 = tm.pies_de(e)
	var ani: AbilityData = e.habilidades[0]
	var f1 = tm.formas_golpe.forma_de(ani, e, pies + Vector2(10, 0))
	var f2 = tm.formas_golpe.forma_de(ani.sigue_con, e, pies + Vector2(10, 0))
	_ver(f1.radio == 60.0 and f1.hueco() == 0.0 and f2.radio == 130.0 and f2.hueco() == 60.0, "centro 60 y anillo 60-130")
	var caja := func(d: float) -> Rect2: return Rect2(pies + Vector2(d, 0) - Vector2(7, 7), Vector2(14, 14))
	_ver(f1.toca(caja.call(40.0)) and not f2.toca(caja.call(40.0)), "a 40 px: el centro pega y el anillo no")
	_ver(not f1.toca(caja.call(95.0)) and f2.toca(caja.call(95.0)) and not f2.toca(caja.call(150.0)), "a 95 px: al reves; a 150, nada")
	var esp: AbilityData = e.habilidades[1]
	var f3 = tm.formas_golpe.forma_de(esp, e, pies + Vector2(0, 50))
	var en := func(g_: float, d: float) -> Rect2: return Rect2(pies + Vector2.from_angle(deg_to_rad(g_)) * d - Vector2(6, 6), Vector2(12, 12))
	var todas := true
	for k in 6:
		todas = todas and f3.toca(en.call(30.0 + 60.0 * k, 120.0)) and not f3.toca(en.call(60.0 * k, 120.0))
	_ver(todas, "Espectros: pega en las 6 calles y entre ellas no")
	tm._colocar(a, tm.cuerpo_de(a), tm.cuerpo_de(e).global_position + Vector2(14, 8))
	var rep: Array = tm.formas_golpe._reparto_en(esp, e, f3)
	var esc_a: float = 0.0
	for d in rep:
		if d["c"] == a:
			esc_a = float(d["escala"])
	_ver(is_equal_approx(esc_a, 1.0), "pegado a el se come uno, no seis (x%.1f)" % esc_a)
	var cai: AbilityData = e.habilidades[2]
	combat.enemigos.invocar._enemy_begin_charge(e, cai)
	await _esperar(2)
	var lejos: Combatant = tm.rey_hab._mas_lejano(e)
	var c0: Vector2 = tm.caidos._cargas[e][2].centro
	_ver(c0.distance_to(tm.pies_de(lejos)) < 1.0, "la Caida se marca bajo el mas lejano (%s)" % lejos.nombre)
	var hacia: Vector2 = (tm.pies_de(e) - tm.pies_de(lejos)).normalized()
	tm._colocar(lejos, tm.cuerpo_de(lejos), tm.cuerpo_de(lejos).global_position + hacia * 60.0)
	await _esperar(3)
	var c1: Vector2 = tm.caidos._cargas[e][2].centro
	_ver(absf(c1.distance_to(c0) - 30.0) < 1.5, "le persigue 30 px y no mas (%.1f)" % c1.distance_to(c0))
	print("5) UNA TRAS OTRA, Y LA RED")
	var s: Dictionary = tm.alma_vista._de[e]
	_ver(is_instance_valid(s["circulo"]) and (s["circulo"] as Node2D).position.distance_to(c1) < 1.5, "su circulo, donde va a caer")
	_ver(tm._arena().huellas_con_dibujo.has(e), "y la marca roja de siempre no se pinta")
	tm.ataque_enemigo.olvidar_carga(e)
	e.charging = null
	await _esperar(2)
	_ver(not is_instance_valid(s["circulo"]), "al soltar, el circulo se va")
	combat.enemigos._enemy_use_ability(e, ani)
	tm.rey_hab.sigue(e, ani)
	await _esperar(2)
	_ver(e.charging == ani.sigue_con and e.charge_left == 1 and tm.ataque_enemigo.tiene_carga(e), "tras el centro, se le queda cargando el de fuera")
	var paq: PackedFloat32Array = tm._THuellasRed._empaquetar(3, 1, f2, 0.0)
	var de_vuelta = tm._THuellasRed._desempaquetar(paq, 0)[2]
	_ver(de_vuelta.hueco() == 60.0 and de_vuelta.radio == 130.0, "el hueco del anillo viaja con su huella")
	e.alma = 70.0
	var fila: Array = combat.espejo.instantanea_red._valores(combat._enemies)[0]
	_ver((fila[12] as Array).size() >= 13 and is_equal_approx(float(fila[12][10]), 70.0), "el alma viaja en la instantanea")
	print("6) SU CUERPO")
	var ed: EnemyData = tm.cuerpo_de(e).get("data")
	var sf = {}
	for v in [&"", &"medio", &"sin_alma"]:
		sf[v] = SpritesEnemigo.frames_de(ed, 0.5, true, &"inmortal") if v == &"" else SpritesEnemigo.frames_variante(ed, &"inmortal", v)
	_ver(sf[&""] != null and sf[&"medio"] != null and sf[&"sin_alma"] != null and sf[&""] != sf[&"medio"], "tiene los tres")
	for an in ["idle_0", "rey_vara_1", "rey_canaliza_2", "rey_suelta_3", "rey_desmorona_4", "rey_monton_5", "rey_recompone_6", "muerte_7", "cadaver_0", "derribado_1"]:
		if not sf[&""].has_animation(an):
			_ver(false, "le falta %s" % an)
	_ver(is_instance_valid(s["cadena"]), "lleva la cadena de calaveras en su barra")
	e.charging = null
	e.vis_alma = -1.0
	e.alma = 0.0
	await _esperar(20)
	_ver(StringName(s["variante"]) == &"sin_alma", "con el alma rota, el cuerpo apagado (%s)" % s["variante"])
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
