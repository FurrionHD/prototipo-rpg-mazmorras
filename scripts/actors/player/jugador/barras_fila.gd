# ============================================================
# LAS BARRAS DE LA FILA: capa, escala, etiquetas, barras de pelea, maximos, refrescarlas y chips
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/actors/player/player.gd")
const _THerida = preload("res://scripts/core/combatant/herida_vacio.gd")   # (13/12) la herida del Vacio
const _TTramoHerida = preload("res://scripts/ui/tramo_herida.gd")

var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# La CAPA de las barras (la crea _crear_capa_barras): aqui cuelgan todas las columnas.
var _barras_layer: CanvasLayer = null


# Crea la CAPA donde viven las columnas de barras (arriba a la izquierda). Va en su propia
# CanvasLayer para que no la mueva la camara. Las columnas las monta _rehacer_barras (una por
# personaje) cuando el grupo ya esta listo.
func _crear_capa_barras() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	# SIEMPRE VIVA (05/11, el jefe: "en combate no sale el modal de los estados"): la pelea apaga al jugador
	# (pausa en solitario, process_mode en el tactico) y en Godot 4 un Control apagado no recibe el raton, asi
	# que los chips se pintaban pero su ficha no salia nunca. El cambio de lider ya mira que no haya pelea.
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_jug.add_child(layer)
	_barras_layer = layer
	# LA FILA SE AJUSTA A LA VENTANA. Con cuatro companeros la fila mide ~850 px, asi que en una
	# ventana pequeña se metia debajo de la botonera y se solapaba todo. En vez de recortar lo que
	# se enseña, la fila entera se ENCOGE hasta caber: se ve mas pequeña, pero se ve TODA y no pisa
	# nada. Hay que rehacerlo cada vez que cambia el tamaño de la ventana.
	_jug.get_viewport().size_changed.connect(_ajustar_escala_fila)


# Aplica esa escala a la capa de barras y le pide al HUD que recoloque la mochila, que va detras de
# la ultima columna y tiene que encogerse con ellas.
func _ajustar_escala_fila() -> void:
	if _barras_layer == null:
		return
	var f: float = _jug.escala_fila()
	_barras_layer.scale = Vector2(f, f)
	if _jug._barras_otros != null:
		_jug._barras_otros.position.x = _jug.x_otros()   # (cambia al entrar y salir de la pelea tactica)
	var hud: Node = _jug.get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("recolocar"):
		hud.recolocar()


# Crea un Label centrado que cubre toda la barra, para pintar el numero DENTRO.
# Con outline oscuro para leerse sobre cualquier color de relleno.
func _crear_label_barra(bar: ProgressBar, tam: int = 11) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(l)
	return l

func _freno_armadura() -> float:
	var f: int = Engine.get_physics_frames()
	if f - int(_jug._freno[0]) >= Mod.MAXIMOS_FOTOGRAMAS:
		_jug._freno = [f, Game.ficha.armor_speed_mult()]
	return float(_jug._freno[1])

func _maximos_de(pj: PersonajeData) -> Array:
	var f: int = Engine.get_physics_frames()
	var m: Array = _jug._maximos.get(pj, [])
	if m.is_empty() or f - int(m[0]) >= Mod.MAXIMOS_FOTOGRAMAS:
		m = [f, Game.numeros_jugador.player_max_hp(pj), _jug.aguante_jug._calc_max_aguante(pj), Game.numeros_jugador.player_max_mp(pj)]
		_jug._maximos[pj] = m
	return m


# Refresca TODAS las columnas (vida, aguante y mana de cada miembro del grupo). Se llama cada
# frame. Sirve tanto explorando como con el inventario abierto (la vida sube con la cura de
# pociones, el aguante se recupera con el tiempo...).
func _refrescar_barras() -> void:
	# El aguante y el cansancio del LIDER viven en las variables vivas (current_stamina/_exhausted)
	# porque los usa el movimiento; aqui se vuelcan a SU ficha para que (a) su columna se pinte con
	# el mismo codigo que las demas y (b) el valor persista al cambiar de piso o de escena.
	if _jug._pj_actual != null:
		_jug._pj_actual.stamina = _jug.current_stamina
		_jug._pj_actual.set_meta("sin_fuelle", _jug._exhausted)
	var para_red: Array = []   # lo que ve esta barra, para el otro jugador (Net.jugadores.mis_barras)
	var lider_red: PersonajeData = Game.grupo.lider()
	for fila in _jug._barras:
		var pj: PersonajeData = fila["pj"]
		# EN PELEA, LO VIVO ESTA EN SU COMBATIENTE: la ficha solo se pone al dia al cerrar la pelea
		# (Game.estados_mapa.volcar_desgaste_en_ficha / _on_combat_finished). En el combate tactico estas son LAS
		# barras de tu grupo (no hay tarjetas de aliados abajo), y leyendo la ficha se quedaban
		# congeladas toda la pelea (lo vio el usuario el 24/09). La del medio es entonces la ENERGIA
		# de combate, que nace del aguante y es la que gastan las habilidades. Quien es su combatiente
		# lo dice la pelea (combat_tactico.combatiente_de_mi_pj): en el espejo no pasa por Game.
		var c: Combatant = _jug._combatiente_de.call(pj) if _jug._combatiente_de.is_valid() else null
		var maximos: Array = _maximos_de(pj) if c == null else []
		# El maximo UNA vez (optimizacion 1B, 16/10): player_hp(pj) lo volvia a calcular entero cuando la vida esta llena
		# (current_hp = -1), y es lo mas caro de las barras (stats con estados + runas). Mismo resultado que player_hp.
		var maxhp_c: float = c.max_hp if c != null else float(maximos[1])
		var hp_c: float = c.vida_vista() if c != null else (pj.current_hp if pj.current_hp >= 0.0 else maxhp_c)
		# (13/12) LA HERIDA DEL VACIO: la barra mide su vida maxima ENTERA; el numero dice la que le queda.
		var herida_c: float = _THerida.vista(c) if c != null else pj.herida_vacio
		var todo_c: float = _THerida.entera(c) if c != null else maxhp_c / (1.0 - herida_c)
		maxhp_c = todo_c * (1.0 - herida_c)
		_TTramoHerida.poner(fila["hp"] as ProgressBar, herida_c, 1.0)
		(fila["hp"] as ProgressBar).max_value = maxf(1.0, todo_c)
		(fila["hp"] as ProgressBar).value = hp_c
		# EL ESCUDO DE AGUA (set Marea, 09/10): su tramo azul encima de la vida, solo en la pelea.
		var escudo_c: float = c.agua_vista() if c != null else 0.0
		# Y LA CAPA DE AMBAR (set Ambar, 03/11): su tramo dorado, como la costra del Tocon.
		var costra_c: float = c.costra_vista() if c != null else 0.0
		(fila["hp_lbl"] as Label).text = Preferencias.barra("%.1f/%.1f", hp_c, maxhp_c) \
			+ TramoEscudo.poner(fila["hp"] as ProgressBar, hp_c, todo_c, escudo_c, c != null and c.escudo_es_jaula(), c != null and c.escudo_luz, TramoEscudo.manto_de(c)) \
			+ TramoEscudo.poner_costra(fila["hp"] as ProgressBar, hp_c, todo_c, costra_c)
		var en_bar: ProgressBar = fila["en"]
		var maxen_c: float = c.max_energy if c != null else float(maximos[2])
		var en_c: float = c.current_energy if c != null else (maxen_c if pj.stamina < 0.0 else clampf(pj.stamina, 0.0, maxen_c))   # = _aguante_de
		en_bar.max_value = maxf(1.0, maxen_c)
		en_bar.value = en_c
		# Rojiza cuando ese se ha quedado sin fuelle (el lider por _exhausted, via el meta de arriba).
		en_bar.self_modulate = HudEstilo.SIN_FUELLE if c == null and bool(pj.get_meta("sin_fuelle", false)) \
			else HudEstilo.ENERGIA
		(fila["en_lbl"] as Label).text = Preferencias.barra("%.0f/%.0f", en_c, maxen_c)
		var mp_bar: ProgressBar = fila["mp"]
		var maxmp_c: float = c.max_mp if c != null else float(maximos[3])
		var mp_c: float = c.current_mp if c != null else (pj.current_mp if pj.current_mp >= 0.0 else maxmp_c)   # = player_mp
		mp_bar.max_value = maxf(1.0, maxmp_c)
		mp_bar.value = mp_c
		(fila["mp_lbl"] as Label).text = Preferencias.barra("%.2f/%.2f", mp_c, maxmp_c)
		para_red.append([String(pj.uid), pj.nombre, pj.color, snappedf(hp_c, 0.1), snappedf(maxhp_c, 0.1),
			snappedf(en_c, 1.0), snappedf(maxen_c, 1.0), snappedf(mp_c, 0.01), snappedf(maxmp_c, 0.01), pj == lider_red, snappedf(herida_c, 0.001)])
		# Los estados que lleva encima fuera del combate (y las cargas de Foco), como chips.
		#
		# Esto corre en CADA FRAME y los chips son nodos, asi que se comparan primero por su FIRMA
		# (el texto ya montado, que lleva dentro lo que le queda a cada estado): solo se reconstruyen
		# cuando de verdad cambia algo, o serian sesenta reconstrucciones por segundo para pintar lo
		# mismo. Los estados solo cambian cada SEG_POR_TURNO_FUERA, asi que casi siempre no hay nada
		# que hacer aqui.
		# El cuadro de equipo (armadura / armas y su desgaste). Se refresca con el mismo criterio que
		# los chips: el se guarda su propia firma y solo se repinta si algo ha cambiado de verdad.
		var eq = fila.get("equipo")
		if eq != null and is_instance_valid(eq):
			eq.refrescar_si_toca()
		var caja: HBoxContainer = fila["estados"]
		if c != null and _jug._chips_de_pelea.is_valid():
			_pintar_chips_pelea(fila, caja, _jug._chips_de_pelea.call(pj))
			continue
		var firma: String = Game.estados_mapa.etiqueta_estados(pj)
		if firma != String(fila["estados_firma"]):
			fila["estados_firma"] = firma
			for viejo in caja.get_children():
				viejo.queue_free()
			for chip in Game.estados_mapa.chips_estados(pj):
				caja.add_child(StatusChip.de_par(chip))
	Net.jugadores.mis_barras(para_red)
	if _jug._barras_otros != null:
		_jug._barras_otros.refrescar()


# Los chips de la PELEA bajo la barra de uno de los tuyos. Mismo formato que los pinta la pantalla de combate
# (combat_efectos._refrescar_chips): los de estado traen [texto, tooltip, icono, color, ultimo turno]; los de mecanica
# (cargando, recitando...) solo [texto, tooltip] y van en gris. Misma firma que los de fuera: solo se rehacen si cambian.
func _pintar_chips_pelea(fila: Dictionary, caja: HBoxContainer, pares: Array) -> void:
	var firma: String = "pelea|" + str(pares)
	if firma == String(fila["estados_firma"]):
		return
	fila["estados_firma"] = firma
	for viejo in caja.get_children():
		viejo.queue_free()
	for par in pares:
		caja.add_child(StatusChip.de_par(par))


# Bebe la PRIMERA poción del inventario (tecla Q, fuera de combate). Arranca la
# cura-por-tiempo de Game (no hace nada si no tienes pociones o ya estas a tope).
func _beber_pocion() -> void:
	# Q = recuperación óptima (auto). Para ELEGIR una poción concreta, abre el inventario (I).
	Game.consumo.beber_optima()
