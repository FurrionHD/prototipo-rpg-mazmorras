# ============================================================
# USAR UN OBJETO: candidatos, bloqueos, avisos, el modal de usar, grimorios, tarjetas de persona y barras
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted
const _Suena := preload("res://scripts/ui/inventario/sonidos_inv.gd")

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/ui/inventory_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# ============================================================
#  EL MODAL DE "¿A QUIEN SE LO DAS?"
#
#  Antes esto era una pila de botones dentro de la ficha, uno por compañero, con el estado metido
#  en el propio texto del boton ("Fulano  (45/90 ♥  12/40 🔷)"). Con cuatro en el grupo eran cuatro
#  botones larguisimos que empujaban al resto de la ficha fuera de pantalla, y ademas obligaban a
#  LEER cuatro lineas para contestar una pregunta que es visual: quien esta mas tocado.
#
#  Ahora son tarjetas con el muñeco de cada uno y su barra de vida. La barra se compara de un
#  vistazo; el numero sigue estando, pero ya no hace falta leerlo para decidir.
#
#  Y lo importante, que es lo que hace la referencia y aqui no habia: cuando NO se puede usar, se
#  dice POR QUE en una franja roja sobre los botones y el de confirmar se apaga. Antes el boton
#  salia en gris sin mas y no habia forma de saber si era porque estaba a tope de vida, porque ya
#  se sabia el hechizo o porque no le cabian mas.
# ============================================================

var _usar_cons: ConsumableData = null   # el consumible del modal abierto
var _usar_sel: int = 0                  # a quien apunta (indice en _usar_lista)
var _usar_lista: Array[PersonajeData] = []   # a quienes se les puede dar, en el orden de las tarjetas


# A QUIEN se le puede dar. El grupo siempre; con un GRIMORIO, ademas los que se han quedado en el hogar
# (decision del usuario, 21/09/2026): un libro se estudia en casa, y obligar a meter en el grupo al que
# lo tiene que aprender acababa con el libro gastado en el que iba equipado por error.
func _candidatos_uso(c: ConsumableData) -> Array[PersonajeData]:
	var out: Array[PersonajeData] = []
	for pj in Game.party:
		out.append(pj)
	if c != null and c.es_grimorio():
		for pj in Game.plantilla:
			if not out.has(pj):
				out.append(pj)
	return out


# POR QUE no se le puede dar esto a esta persona. "" = si se puede.
#
# Es una sola funcion y no una rama por cada sitio a proposito: el motivo lo pintan el modal Y el
# boton directo del grupo de uno, y si cada uno lo dedujera por su cuenta acabarian discrepando.
func _motivo_bloqueo(c: ConsumableData, pj: PersonajeData) -> String:
	if c.es_grimorio():
		if Game.saber.hechizos_sabidos(pj).has(c.spell):
			return "%s ya se sabe este hechizo." % pj.nombre
		# El tope YA NO BLOQUEA aprender: aprender no tiene limite, lo tiene lo que se lleva puesto
		# (ver Game.consumo.aprender_de_grimorio). Con la cabeza llena se aprende igual y se coloca luego
		# desde la ficha del personaje.
		return ""
	if c.es_plato():
		return ""   # un plato nuevo pisa al que llevara puesto: se avisa, pero no se prohibe
	# TOCHO. Va explicito y no colandose por el "no cura nada" de abajo, que es la clase de silencio
	# que luego cuesta una tarde entender.
	#
	# El de RELLENO repetido SE BLOQUEA, con su motivo: todo lo que tenia era el texto, ya lo tienes
	# en la biblioteca, y dejarte quemarlo para nada seria una trampa. El de SABIDURIA no, porque lo
	# que da es la excelia y esa se cobra cada vez que lo lees.
	if c.es_tocho():
		if Game.gacha.tocho_aporta_algo(c):
			return ""
		return "Ya lo has leído. Lo tienes en tu biblioteca."
	# POCIONES. Se bloquea solo si NO PUEDE HACER NADA: una que cura vida y da maná sigue valiendo
	# con la vida llena si le falta maná, asi que se miran las dos y basta con que una sirva.
	var sirve: bool = false
	if c.cura_hp() and Game.numeros_jugador.player_hp(pj) < Game.numeros_jugador.player_max_hp(pj):
		sirve = true
	if c.da_mana() and Game.numeros_jugador.player_mp(pj) < Game.numeros_jugador.player_max_mp(pj):
		sirve = true
	if sirve or not (c.cura_hp() or c.da_mana()):
		return ""
	if c.cura_hp() and c.da_mana():
		return "%s ya tiene la vida y el maná al máximo." % pj.nombre
	return "%s ya tiene %s al máximo." % [pj.nombre, "la vida" if c.cura_hp() else "el maná"]


# Lo que conviene saber aunque NO bloquee (el plato que va a pisar al que lleva puesto).
func _aviso_uso(c: ConsumableData, pj: PersonajeData) -> String:
	# GRIMORIO con la cabeza llena: se aprende igual (aprender no tiene tope), pero no se coloca
	# solo. Es un AVISO y no un bloqueo, y hay que darlo: si no, el libro se gasta y el hechizo no
	# aparece en las manos, que parece que se ha perdido.
	if c.es_grimorio():
		if Game.saber.hechizos_llenos(pj):
			return "%s ya lleva %d hechizos puestos: lo aprenderá, pero tendrá que colocarlo en su ficha." % [
				pj.nombre, Game.saber.MAX_HECHIZOS]
		return ""
	# TOMO DE SABIDURIA repetido: releerlo SI merece la pena (vuelve a dar excelia), pero gasta el
	# ejemplar. Hay que decirlo antes, no despues: el que colecciona da por hecho que un repetido no
	# sirve para nada y aqui es justo al reves.
	if c.es_tocho():
		if c.es_tomo_sabio() and Game.gacha.tomo_leido(c.tomo_id):
			return "Ya está en tu biblioteca, pero releerlo vuelve a enseñar. Gasta el ejemplar."
		return ""
	if not c.es_plato():
		return ""
	var puesto: String = Game.consumo.plato_puesto(pj)
	return "" if puesto == "" else "%s lleva %s: se le quitará." % [pj.nombre, puesto]


func _verbo_usar(c: ConsumableData) -> String:
	if c.es_grimorio():
		return "Estudiar"
	if c.es_tocho():
		return "Leer"
	return "Comer" if c.es_plato() else "Usar"


func _abrir_modal_usar(c: ConsumableData) -> void:
	_menu.filtros_inv._cerrar_modal_barra()
	_usar_cons = c
	_usar_lista = _candidatos_uso(c)
	# Arranca apuntando a quien MAS LO NECESITA, no al lider: con cuatro en el grupo, la respuesta
	# correcta casi siempre es "el que esta peor", y dejarla ya elegida ahorra el paso mas comun.
	_usar_sel = _mejor_objetivo(c)
	_pintar_modal_usar()


# A quien apunta el modal al abrirse. Para una poción, el que tenga la fraccion de vida (o de maná)
# mas baja de los que PUEDEN recibirla; para un grimorio o un plato, el primero que pueda.
func _mejor_objetivo(c: ConsumableData) -> int:
	var mejor: int = 0
	var peor_frac: float = 2.0
	for i in _usar_lista.size():
		var pj: PersonajeData = _usar_lista[i]
		if _motivo_bloqueo(c, pj) != "":
			continue
		var frac: float = 1.0
		if c.cura_hp():
			frac = Game.numeros_jugador.player_hp(pj) / maxf(Game.numeros_jugador.player_max_hp(pj), 1.0)
		elif c.da_mana():
			frac = Game.numeros_jugador.player_mp(pj) / maxf(Game.numeros_jugador.player_max_mp(pj), 1.0)
		if frac < peor_frac:
			peor_frac = frac
			mejor = i
	return mejor


# Se repinta ENTERO en cada toque (elegir a otro) en vez de retocar la tarjeta que cambia: son
# cuatro tarjetas y se reconstruyen en nada, y asi no hay dos caminos que mantener sincronizados
# -- el mismo error que ya se pago en la rejilla del herrero.
func _pintar_modal_usar() -> void:
	_menu.filtros_inv._cerrar_modal_barra()
	var c: ConsumableData = _usar_cons
	if c == null:
		return
	var quedan: int = int(Game.consumables.get(c, 0))
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, c.nombre, 640.0, _menu.armas_inv._cerrar_modal)
	_menu._modal_capa = m["capa"]
	var vb: VBoxContainer = m["cuerpo"]

	var restantes := Label.new()
	restantes.text = "Restantes:  %d" % quedan
	restantes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	restantes.add_theme_font_size_override("font_size", 12)
	restantes.add_theme_color_override("font_color", Mod.AMBAR)
	vb.add_child(restantes)

	# EN FLUJO y no en una fila: con los del hogar pueden ser mas de los que caben a lo ancho.
	var fila := HFlowContainer.new()
	fila.alignment = FlowContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("h_separation", 10)
	fila.add_theme_constant_override("v_separation", 10)
	vb.add_child(fila)
	for i in _usar_lista.size():
		_tarjeta_persona(fila, c, i)

	# QUE HACE, una vez y en el centro, en vez de repetido en cada boton como antes.
	var efecto := Label.new()
	efecto.text = _texto_efecto(c)
	efecto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	efecto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	efecto.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	vb.add_child(efecto)

	var pj: PersonajeData = _usar_lista[clampi(_usar_sel, 0, _usar_lista.size() - 1)]
	var motivo: String = _motivo_bloqueo(c, pj)
	var aviso: String = _aviso_uso(c, pj)
	if motivo != "" or aviso != "":
		_franja(vb, motivo if motivo != "" else aviso, motivo != "")

	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cancelar", _menu.filtros_inv._cerrar_modal_barra, false)
	# EL MODAL SE QUEDA ABIERTO al usar, y solo se cierra cuando se acaban las unidades o cuando lo
	# cierras tu. Antes se cerraba en cada uso, y con cinco copias de un grimorio eso son cinco viajes
	# de ida y vuelta -- abrir la bolsa, buscar el libro, abrir el modal, elegir persona -- para hacer
	# LO MISMO cinco veces. El caso normal de un grimorio repetido es justo ese: enseñarselo a varios.
	#
	# 'quedan' se vuelve a leer dentro y no se usa el de fuera: es de ANTES de gastar (ver
	# lambdas-capturan-por-valor -- la lambda se lleva el valor viejo y el contador se quedaba clavado).
	var usar := func():
		_menu.consumibles_mat._on_usar(c, pj)
		if int(Game.consumables.get(c, 0)) > 0:
			_pintar_modal_usar()      # repinta con el nuevo "Restantes" y las barras ya cambiadas
		else:
			_menu.filtros_inv._cerrar_modal_barra()
	# UN GRIMORIO SE PREGUNTA ANTES (decision del usuario, 21/09/2026): se gasta y no hay vuelta atras, y
	# ya se perdio uno por pulsar con el personaje equivocado elegido.
	var b: Button = MenuScaffold._TPastillasModal.pastilla(m["acciones"], _verbo_usar(c),
		(func(): _confirmar_grimorio(c, pj, usar)) if c.es_grimorio() else usar,
		true, motivo == "" and quedan > 0)
	if c.es_grimorio():
		b.set_meta(&"sonido_menu", "pulsar")   # solo abre la pregunta: el libro suena al decir que si
	else:
		_Suena.callar_si_usa(b, c)


# ¿Seguro? Solo para los grimorios: dice QUIEN va a aprender QUE, que es justo lo que fallo.
func _confirmar_grimorio(c: ConsumableData, pj: PersonajeData, al_aceptar: Callable) -> void:
	_menu.filtros_inv._cerrar_modal_barra()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "¿Estudiar %s?" % c.spell.nombre, 520.0, _menu.armas_inv._cerrar_modal)
	_menu._modal_capa = m["capa"]
	var vb: VBoxContainer = m["cuerpo"]
	var l := Label.new()
	l.text = "¿Seguro que quieres que %s aprenda %s?\nEl grimorio se gasta." % [pj.nombre, c.spell.nombre]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(0.9, 0.92, 0.96))
	vb.add_child(l)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "No, volver", _pintar_modal_usar, false)
	_Suena.callar(MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Sí, que lo aprenda", al_aceptar))


# LA FRANJA DE MOTIVO, sobre los botones. Roja si impide usarlo, ambar si solo avisa. Va pegada al
# pie del modal a proposito: es lo ultimo que se lee antes de pulsar Confirmar.
func _franja(vb: VBoxContainer, texto: String, bloquea: bool) -> void:
	var caja := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.20, 0.22, 0.92) if bloquea else Color(0.45, 0.34, 0.12, 0.92)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	caja.add_theme_stylebox_override("panel", sb)
	if HudEstilo.es_pixel():   # (06/11) la franja con marco de pixel teñido de su color
		var px: StyleBox = HudEstilo.marco_px(sb.bg_color.darkened(0.35), false, sb.bg_color.lightened(0.2))
		caja.add_theme_stylebox_override("panel", px)
	vb.add_child(caja)
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(1, 0.96, 0.94))
	caja.add_child(l)


func _texto_efecto(c: ConsumableData) -> String:
	if c.es_grimorio():
		return "Enseña %s  ·  %d de maná por lanzamiento." % [c.spell.nombre, c.spell.coste_mana]
	if c.es_plato() or c.es_brebaje_de_estado():
		return c.resumen_plato()
	return c.resumen(Game.numeros_jugador.player_max_hp(), Game.numeros_jugador.player_max_mp(), Game.grupo.lider().nombre)


const ANCHO_TARJETA := 116.0
const ALTO_TARJETA := 182.0

# UNA TARJETA: el muñeco del personaje, su nombre y sus barras. Es un Button para no reescribir el
# foco ni el hover, con el estilo quitado y el dibujo a mano, igual que CeldaObjeto.
func _tarjeta_persona(fila: Container, c: ConsumableData, i: int) -> void:
	var pj: PersonajeData = _usar_lista[i]
	var en_casa: bool = not Game.party.has(pj)
	var motivo: String = _motivo_bloqueo(c, pj)
	var elegida: bool = (i == _usar_sel)

	var b := Button.new()
	b.custom_minimum_size = Vector2(ANCHO_TARJETA, ALTO_TARJETA)
	b.clip_contents = true
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	# Una persona a la que NO se le puede dar se deja PULSABLE igual: al elegirla sale la franja
	# roja diciendo por que. Apagarla dejaria la pregunta sin respuesta, que es justo lo que pasaba
	# con el boton en gris de antes.
	b.pressed.connect(func():
		_usar_sel = i
		_pintar_modal_usar())
	fila.add_child(b)

	b.draw.connect(func() -> void:
		var w: float = b.size.x
		var h: float = b.size.y
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.14, 0.19, 1.0) if elegida else Color(0.08, 0.09, 0.12, 1.0)
		sb.border_color = Mod.AMBAR if elegida else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2 if elegida else 1)
		sb.set_corner_radius_all(8)
		# (06/11) En pixel: marco fino de hierro; la elegida, de bronce.
		b.draw_style_box(HudEstilo.marco_px(sb.bg_color, elegida) if HudEstilo.es_pixel() else sb, Rect2(Vector2.ZERO, Vector2(w, h)))
		var f: Font = b.get_theme_font(&"font")
		# El nombre arriba, con la corona si es quien va en cabeza.
		var nombre: String = ("* " if pj == Game.grupo.lider() else "") + pj.nombre
		var an: float = f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		b.draw_string(f, Vector2((w - an) * 0.5, 18.0), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Mod.AMBAR if elegida else Color(0.86, 0.89, 0.94))
		# Los que NO van en el grupo lo dicen: se quedaron en el hogar.
		if en_casa:
			var casa: String = "en el hogar"
			var ac: float = f.get_string_size(casa, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			b.draw_string(f, Vector2((w - ac) * 0.5, 31.0), casa, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
				Color(0.62, 0.66, 0.74))
		# Las barras del pie.
		var dos: bool = c.da_mana() or c.es_grimorio()
		var y: float = h - (46.0 if dos else 26.0)
		_barra(b, Rect2(10.0, y, w - 20.0, 8.0), Game.numeros_jugador.player_hp(pj), Game.numeros_jugador.player_max_hp(pj),
			Color(0.85, 0.30, 0.32), f, pj.herida_vacio)
		if dos:
			_barra(b, Rect2(10.0, y + 22.0, w - 20.0, 8.0), Game.numeros_jugador.player_mp(pj),
				Game.numeros_jugador.player_max_mp(pj), Color(0.32, 0.55, 0.92), f)
		# Y el velo de "a este no": encima de todo, para que se vea que la tarjeta esta apagada sin
		# dejar de poder pulsarla.
		if motivo != "":
			b.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.05, 0.05, 0.07, 0.55)))

	# EL MUÑECO, hijo del boton (asi se recorta con el y se mueve con el). Va DESPUES de conectar el
	# draw: los hijos de un CanvasItem se dibujan despues del padre, o sea por encima del fondo de
	# la tarjeta y por debajo de nada -- por eso el nombre y las barras se pintan en el draw del
	# padre y quedarian TAPADOS. Se colocan fuera de la silueta a proposito (arriba del todo y en el
	# pie), donde el muñeco no llega.
	# HORNEADO si ya lo esta (1D, 16/10: ver RetratoHorneado), del tamaño de la tarjeta entera.
	var tarjeta := Vector2(ANCHO_TARJETA, ALTO_TARJETA)
	var horneado: Dictionary = RetratoHorneado.de_modo(pj, "tarjeta_inv")
	if not horneado.is_empty():
		var r := RetratoHorneado.crear(horneado)
		r.set_anchors_preset(Control.PRESET_TOP_LEFT)
		r.size = tarjeta
		b.add_child(r)
		return
	var m := MunecoJugador.new()
	m.montar(pj)
	m.tenir(pj.color, 0.0)
	m.poner_cara(pj.textura())
	if m.hay_dibujo():
		_colocar_en_tarjeta(m, tarjeta)
		m.animar("idle_4")
		b.add_child(m)
		RetratoHorneado.pedir_modo(pj, "tarjeta_inv", tarjeta, -1, _colocar_en_tarjeta, "idle_4")
	else:
		m.queue_free()


# Escala para que quepa entre el nombre y las barras. Los pies del muñeco son su propio origen, asi que se apoya
# donde empiezan las barras. La usan el vivo y el horneado.
static func _colocar_en_tarjeta(m: MunecoJugador, tarjeta: Vector2) -> void:
	var alto_util: float = tarjeta.y - 84.0
	m.scale = Vector2.ONE * (alto_util / PoseJugador.ALTO_MUNDO)
	m.position = Vector2(tarjeta.x * 0.5, tarjeta.y - 54.0)


# Una barra de N/M con su numero encima. Devuelve nada: se dibuja en el CanvasItem que se le pasa.
func _barra(ci: CanvasItem, r: Rect2, valor: float, tope: float, col: Color, f: Font, herida: float = 0.0) -> void:
	ci.draw_rect(r, Color(0.04, 0.05, 0.07, 0.95))
	var frac: float = clampf(valor / maxf(tope, 1.0), 0.0, 1.0) * (1.0 - herida)
	if frac > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), col)
	preload("res://scripts/ui/tramo_herida.gd").pintar_en(ci, r, herida)   # (13/12) la del Vacio
	# El numero ENCIMA de la barra, con sombra. A cuerpo 9 y sin sombra no se leia: media cifra caia
	# sobre el relleno rojo y la otra media sobre el hueco oscuro, y el ojo no separaba ninguna de
	# las dos. La sombra lo despega de los dos fondos a la vez, que es lo que hacia falta.
	var tam: int = 10
	var txt: String = "%d/%d" % [roundi(valor), roundi(tope)]
	var an: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var p := Vector2(r.position.x + (r.size.x - an) * 0.5, r.position.y + r.size.y + float(tam) + 1.0)
	ci.draw_string(f, p + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam,
		Color(0, 0, 0, 0.85))
	ci.draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.95, 0.96, 0.98))
