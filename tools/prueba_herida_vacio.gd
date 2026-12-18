# PRUEBA (13/12): LA HERIDA DEL VACIO en una pelea de verdad (scripts/core/combatant/herida_vacio.gd): el 30 % del daño de Vacio se
# come vida maxima, con sus topes (10 % por golpe, 50 % en total); la cura no pasa; el herido recibe mas Vacio y solo Vacio; los
# escudos la paran; va tambien contra los tuyos. SIGUE en la ficha al salir y la cierra la onda del altar (18/12). Y LLEGA
# al otro jugador (instantanea, montaje y barra).
#   godot --headless --path . res://tools/prueba_herida_vacio.tscn
extends "res://tools/arbol_magia_comun.gd"

const H = preload("res://scripts/core/combatant/herida_vacio.gd")
const FAUCES := "res://resources/spells/eclipse.tres"
const VACIO := Elementos.Elemento.VACIO


func _sano(c: Combatant, vida: float = 1000.0) -> void:
	c.herida = 0.0
	c.vis_herida = -1.0
	c.max_hp = vida
	c.current_hp = vida
	c.statuses.clear()
	c.runa_escudo_agua = 0.0


func _pega(c: Combatant, d: float, elem: int = VACIO) -> void:
	c.take_damage(d)
	combat.efectos._fx_golpe(quien, c, d, false, false, elem)


func _correr() -> void:
	if not await _abrir("prueba_herida_vacio", 1):
		_fin()
		return
	var o: Combatant = enes[0]
	o.inmune_estados = []

	# --- LA REGLA ---
	_sano(o)
	_pega(o, 200.0)
	_ver(absf(o.herida - 0.06) < 0.0001 and absf(o.max_hp - 940.0) < 0.01 and absf(o.current_hp - 800.0) < 0.01, "200 de Vacío sobre 1000: 6 %% de herida, vida máxima 940 (%.1f / %.1f)" % [o.current_hp, o.max_hp])
	o.heal(5000.0)
	_ver(absf(o.current_hp - 940.0) < 0.01, "La cura llega solo hasta la herida (%.1f)" % o.current_hp)
	_sano(o)
	_pega(o, 900.0)
	_ver(absf(o.herida - 0.10) < 0.0001, "Tope por golpe: 10 %% (%.3f)" % o.herida)
	for _i in 20:
		o.current_hp = o.max_hp
		_pega(o, o.max_hp * 0.9)
		combat._fx.cancelar()
	_ver(is_equal_approx(o.herida, 0.5) and absf(o.max_hp - 500.0) < 0.01, "Tope en total: 50 %% (%.2f)" % o.herida)
	_sano(o)
	_pega(o, 300.0, Elementos.Elemento.FUEGO)
	_ver(o.herida == 0.0, "Los demas elementos no hieren")
	_sano(o)
	o.runa_escudo_agua = 10000.0
	_pega(o, 300.0)
	_ver(o.herida == 0.0, "Lo que para un escudo no hiere")

	# --- EL HERIDO RECIBE MAS VACIO ---
	_sano(o)
	H.fijar(o, 0.30)
	_ver(is_equal_approx(Elementos.mult_recibido(VACIO, o), 1.3), "Con un 30 %% de herida, +30 %% de daño de Vacío (x%.2f)" % Elementos.mult_recibido(VACIO, o))
	var fuego: float = Elementos.mult_recibido(Elementos.Elemento.FUEGO, o)
	_sano(o)
	_ver(is_equal_approx(fuego, Elementos.mult_recibido(Elementos.Elemento.FUEGO, o)) and is_equal_approx(Elementos.mult_recibido(VACIO, o), 1.0), "...y de los demas, lo mismo")

	# --- EL HECHIZO DE VERDAD ---
	_sano(o, 100000.0)
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	_colocar(o, desde + Vector2(120, 0))
	await _esperar(3)
	await _soltar(_montar(FAUCES, []), desde + Vector2(120, 0), [o])
	_ver(o.herida > 0.0, "Fauces del Vacío deja herida (%.5f)" % o.herida)

	# --- UN BUFO QUE SUBE LA VIDA MAXIMA LA ARRASTRA Y VUELVE ---
	_sano(quien)
	H.fijar(quien, 0.20)
	quien.apply_status(StatusEffects.Id.GUARDIA_CARNE)
	var con: float = quien.max_hp
	quien.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	_ver(con > 800.0 and absf(quien.max_hp - 800.0) < 0.01, "Guardia de carne: sube y vuelve a 800 (%.0f -> %.0f)" % [con, quien.max_hp])

	# --- LA BARRA: entera, con el numero de lo que queda ---
	combat._fx.cancelar()
	quien.vis_herida = quien.herida
	var b: Dictionary = {"hp": ProgressBar.new(), "hp_lbl": Label.new()}
	add_child(b["hp"])
	(b["hp"] as ProgressBar).add_child(b["hp_lbl"])
	combat.efectos.fijar_vida(b, quien)
	_ver(absf((b["hp"] as ProgressBar).max_value - 1000.0) < 0.01 and absf(float(b["hp_tope"]) - 800.0) < 0.01, "La barra mide la vida entera y el numero, la que queda")
	_ver((b["hp"] as ProgressBar).get_node_or_null("TramoHerida") != null, "La barra lleva la grieta")
	_ver(combat.efectos._chips_de(quien).any(func(x): return String(x[0]).begins_with("🛸")), "Tiene su icono con lo que hace")
	b["hp"].queue_free()

	# --- LA RED: la otra pantalla ---
	var filas: Array = combat.espejo.instantanea_red._valores([quien], true)
	_sano(quien)
	combat.espejo.volcado_red._volcar([quien], bytes_to_var(var_to_bytes(filas)))
	_ver(absf(quien.herida - 0.20) < 0.001 and absf(quien.max_hp - 800.0) < 0.5, "Viaja en la instantanea (%.2f, %.0f)" % [quien.herida, quien.max_hp])
	var m: Combatant = combat.espejo.montaje_espejo._maniqui_de_fila({"nombre": "x", "max_hp": 800.0, "hp": 500.0, "herida": 0.2})
	_ver(absf(H.entera(m) - 1000.0) < 0.01, "...y en el montaje del que se une")
	_ver(Net.peleas._VUELVE.has("herida_vacio"), "...y vuelve a su dueño al acabar")

	# --- LA FICHA: sigue al salir, entra en la siguiente y se cierra en casa ---
	var pj := PersonajeData.new()
	pj.asegurar_stats()
	var llena: float = Game.numeros_jugador.player_max_hp(pj)
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	H.fijar(c, 0.25)
	Game.estados_mapa.guardar_estados_en_ficha(c, pj)
	_ver(is_equal_approx(pj.herida_vacio, 0.25) and absf(Game.numeros_jugador.player_max_hp(pj) - llena * 0.75) < 0.01, "Sale de la pelea con ella: en el mapa tampoco se cura mas")
	_ver(Game.estados_mapa.chips_estados(pj).any(func(x): return String(x[0]).begins_with("🛸")), "En el mapa, su icono")
	pj.current_hp = -1.0
	var c2: Combatant = Game.ficha.crear_player_combatant(pj)
	_ver(is_equal_approx(c2.herida, 0.25) and absf(c2.max_hp - llena * 0.75) < 0.01, "Entra en la siguiente con ella (y no se aplica dos veces)")
	_ver(is_equal_approx(Net.partida.ficha_de_dict({"herida_vacio": 0.25}).herida_vacio, 0.25), "La ficha que viaja la lleva")
	# (18/12) Ya no se cierra al llegar al pueblo: la cierra la ONDA DEL ALTAR (altar_cura.gd, la lanza la sala).
	var Cura = load("res://scripts/core/game/altar_cura.gd")
	var vista: Dictionary = Cura.curar([pj], true)
	_ver(bool(vista["herida"]) and is_equal_approx(pj.herida_vacio, 0.25), "El altar la ve antes de curar (y mirar no la toca)")
	var hecha: Dictionary = Cura.curar([pj])
	_ver(bool(hecha["herida"]) and pj.herida_vacio == 0.0 and absf(Game.numeros_jugador.player_max_hp(pj) - llena) < 0.01 and Game.estados_mapa.chips_estados(pj).is_empty(), "La onda del altar la cierra")
	_ver(String(Cura.texto(1, 0, true)).contains("herida del Vacío"), "Y lo dice")

	# --- EL TEXTO ---
	var t_d: String = (load(FAUCES) as SpellData).descripcion_mecanica()
	_ver(t_d.contains("pierde vida máxima"), "La descripcion de Fauces explica la herida:\n%s" % t_d)
	_fin()
