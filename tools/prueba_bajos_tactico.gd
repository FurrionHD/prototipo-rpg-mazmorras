# LOS ENEMIGOS DE LOS PISOS BAJOS EN EL TACTICO (28/09): rata, rey rata, jabali y trent. Sin ventana:
#   godot --headless --path . res://tools/prueba_bajos_tactico.tscn
# Para cada uno pone a dos de los tuyos delante (a su alcance) y a un tercero lejos, y dice a quien pilla
# cada habilidad. Y la Embestida del jabali: arrolla y APARTA a los lados. Acaba con BIEN/MAL.
extends Node

var sala = null   # su sala: tools/prueba_sala_propia.gd

const ENEMIGOS := ["rata", "rey_rata", "jabali", "trent"]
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


func _correr() -> void:
	# EN SU SALA (etapa 4, 26/10): la prueba es la sala y la pelea se abre por donde la abre ella.
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_bajos_tactico", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	# Muy separados: cada uno se prueba en su sitio, sin que los otros estorben.
	for i in ENEMIGOS.size():
		sala.poner("res://scenes/actors/enemy/%s.tres" % ENEMIGOS[i],
			Vector2(-150 + 100 * i, 60), {})
	await _esperar(25)
	if not (await sala.pelear(get_tree().get_nodes_in_group("enemy"), false) != null):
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
	if not await _esperar_a(func() -> bool: return t._fase == t.Fase.MOVIENDO, 20.0):
		print("MAL: no llego un turno de los tuyos")
		get_tree().quit(1)
		return
	var al: Array = combat._aliados
	for a in al:
		a.max_hp = 99999.0
		a.current_hp = 99999.0
	var por_nombre: Dictionary = {}
	for e in combat._enemies:
		por_nombre[String(e.nombre)] = e
	print("enemigos: %s" % str(por_nombre.keys()))

	# Lo que se espera de cada uno: [habilidad, a cuantos de los dos de delante, o -1 = no se mira]
	var casos := {
		"rata": [["rata_frenesi_dentelladas", 2]],
		"rey_rata": [["rey_rata_dentellada_real", 2], ["rey_rata_chillido", 2], ["rey_rata_yugular", 1]],
		"jabali": [["jabali_embestida", 2], ["jabali_pisoton", 2], ["jabali_cornada", -1]],
		"trent": [["trent_savia_corrosiva", -1], ["trent_ramazo", 2], ["trent_raices_atenazantes", 2]],
	}
	for e in combat._enemies:
		var ed: EnemyData = t.cuerpo_de(e).get("data") if t.cuerpo_de(e) != null else null
		if ed == null:
			continue
		var clave: String = String(ed.resource_path).get_file().get_basename()
		if not casos.has(clave):
			continue
		# EN EL CENTRO DE LA ZONA (30/10): los tuyos se ponen alrededor de el, y desde que la zona no pasa de 13x11 (ArenaCalculo
		# .TAM_MAX) uno de los de la fila quedaba pegado al borde y los tuyos FUERA: ni el empujon ni el salto los sacaban de ahi.
		var cuerpo_e: Node2D = t.cuerpo_de(e)
		t._colocar(e, cuerpo_e, cuerpo_e.global_position + (t._arena().rect.get_center() - t.pies_de(e)))
		await _esperar(2)
		print("--- %s (alcance %.0f; sus pies %s, dentro de la zona: %s) ---" % [clave, t.alcance_de(e), str(t.pies_de(e).round()),
			t._en_arena(t.pies_de(e))])
		# Dos delante, a su alcance (uno un poco arriba y otro abajo), el tercero lejos; el resto, mas lejos.
		var pe: Vector2 = t.pies_de(e)
		# (09/10) Desde su centro, como el juego, y siempre FUERA de su cuerpo (con los cuerpos marcados, el 70 % del alcance
		# del trent caia dentro de el).
		var borde_x: float = t.bulto_de(e).end.x - pe.x
		var hueco: float = maxf(t._resta_al_hueco(e) + t.alcance_de(e) * 0.7, borde_x + 8.0)
		var sitios: Array = [pe + Vector2(hueco, -8), pe + Vector2(hueco + 2, 10), pe + Vector2(-190, 0)]
		for i in al.size():
			var s: Vector2 = sitios[i] if i < sitios.size() else pe + Vector2(-200 - 40 * i, 70)
			t._colocar(al[i], t.cuerpo_de(al[i]), s - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
		await _esperar(2)
		for caso in casos[clave]:
			var ab: AbilityData = load("res://resources/abilities/%s.tres" % caso[0])
			var plan: Dictionary = t.ataque_enemigo.mejor_apunte(e, ab, al[0])
			var f = t.formas_golpe.forma_de(ab, e, plan["punto"])
			var rep: Array = t.formas_golpe._reparto_en(ab, e, f)
			var quienes: Array = []
			for d in rep:
				quienes.append("%s x%.2f" % [d["c"].nombre, float(d["escala"])])
			print("  %s: %s, pilla %d [%s]" % [caso[0], str(f), rep.size(), ", ".join(quienes)])
			if int(caso[1]) >= 0:
				_ver(rep.size() == int(caso[1]), "%s pilla a %d (y no al de lejos)" % [caso[0], int(caso[1])])

		# LA EMBESTIDA: los aparta a los lados de su linea.
		if clave == "jabali":
			var emb: AbilityData = load("res://resources/abilities/jabali_embestida.tres")
			var antes: Array = [t.pies_de(al[0]), t.pies_de(al[1])]   # (09/10) con los PIES, que es con lo que decide el lado
			# (07/10) Con punteria: si uno la esquiva no se le aparta (bien hecho), y la prueba fallaba a ratos por eso.
			var precision0: float = e.precision
			e.precision = 5.0
			combat.enemigos._enemy_use_ability(e, emb, al[0])
			combat._fx.arrancar_cola()
			await get_tree().create_timer(3.5, true, false, true).timeout
			e.precision = precision0   # (y se le devuelve la suya)
			var f_emb = t.tirones.ultima_forma_enemigo
			var perp := Vector2(-f_emb.dir.y, f_emb.dir.x)
			for k in 2:
				var mov: Vector2 = t.pies_de(al[k]) - Vector2(antes[k])
				# Lo lejos que esta del eje de la embestida, antes y despues: tiene que haberse alejado.
				var eje_antes: float = absf((Vector2(antes[k]) - f_emb.origen).dot(perp))
				var eje_despues: float = absf((t.pies_de(al[k]) - f_emb.origen).dot(perp))
				print("  %s: se movio %s; del eje %.1f -> %.1f; hacia delante %.2f" % [al[k].nombre, str(mov.round()), eje_antes,
					eje_despues, mov.dot(f_emb.dir)])
				_ver(eje_despues > eje_antes + 10.0 and absf(mov.dot(f_emb.dir)) < 3.0,
					"la Embestida aparta a %s hacia SU lado (de lado, no hacia delante)" % al[k].nombre)

		# EL TRENT (29/09): la Savia deja CHARCO (y pisarlo cuenta), y el Enraizado solo te clava en el sitio.
		if clave == "trent":
			var savia: AbilityData = load("res://resources/abilities/trent_savia_corrosiva.tres")
			combat.enemigos._enemy_use_ability(e, savia, al[0])
			combat._fx.arrancar_cola()
			await get_tree().create_timer(1.0, true, false, true).timeout
			_ver(t._charcos.has("savia_%d" % t.huellas_red._cod(e)), "la Savia deja un charco en el suelo")
			if t._charcos.has("savia_%d" % t.huellas_red._cod(e)):
				var fc = t._charcos["savia_%d" % t.huellas_red._cod(e)]["f"]
				# Uno que empieza el turno DENTRO lo pisa; otro que pasa andando por encima, tambien.
				t._colocar(al[1], t.cuerpo_de(al[1]), fc.centro - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
				await _esperar(2)
				t.charcos.charcos_empezar_turno(al[1])
				_ver(t.charcos_vista._pisado.has(al[1]), "empezar el turno dentro del charco lo pisa")
				t.charcos.charcos_empezar_turno(al[2])
				t._colocar(al[2], t.cuerpo_de(al[2]), fc.centro * 2.0 - t.pies_de(al[2]) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
				await _esperar(2)
				t.charcos.charcos_tras_andar(al[2])
				_ver(t.charcos_vista._pisado.has(al[2]), "cruzar el charco andando lo pisa")
				# Se seca en tres turnos suyos.
				for _k in 3:
					t.charcos.charcos_turno_enemigo(e)
				_ver(not t._charcos.has("savia_%d" % t.huellas_red._cod(e)), "el charco se seca a los 3 turnos del trent")
			var raices: AbilityData = load("res://resources/abilities/trent_raices_atenazantes.tres")
			al[0].apply_status(StatusEffects.Id.ENRAIZADO, 2)
			_ver(t.radio_de(al[0]) == 0.0, "enraizado no anda")
			var antes_r: Vector2 = t.pos_de(al[0])
			t.deslices.pedir_desliz(al[0], antes_r + Vector2(40, 0), 0, 1)
			await _esperar(20)
			_ver(t.pos_de(al[0]).distance_to(antes_r) < 1.0, "enraizado no se mueve ni empujado")
			combat._player = al[0]
			_ver(combat.turno_jugador._motivo_bloqueo(combat.acciones.Action.HABILIDAD) != "Estás enraizado (puedes lanzar hechizos)",
				"enraizado en el mapa puede atacar y usar tecnicas si llega")
			await _esperar(3)
			_ver(t.dibujos._raices.has(al[0]), "enraizado lleva las raices en las piernas")
			var _r = raices

	print("=== FIN (%s) ===" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)
