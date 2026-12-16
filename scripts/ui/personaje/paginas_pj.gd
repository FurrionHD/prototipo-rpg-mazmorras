# ============================================================
# DETALLES Y PAGINAS: la seccion de detalles, atributos, habilidades, el muñeco grande y el modal de atributos
# (tema de character_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/character_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# Alto reservado al muñeco. Va FIJO y no expansivo: la columna vive dentro de un ScrollContainer, y
# ahi un size_flags_vertical EXPAND no estira nada (no hay alto que repartir, lo pone el contenido).
const ALTO_MUNECO := 430.0
# TOPE de aumento del muñeco. El cuerpo se dibuja a PoseJugador.ALTO_MUNDO px (60), asi que sin tope
# se estira a lo que mida la caja. Se sube hasta donde el sprite aguanta sin verse reventado: es el
# protagonista de esta columna y a x3 se quedaba en un monigote en medio de un descampado.
const ESCALA_MUNECO := 6.0
# El aire que se le deja al muñeco por arriba y por abajo dentro de su caja.
const MARGEN_MUNECO := 20.0
# A que altura han quedado los PIES del muñeco dentro de su caja. Lo escribe la colocacion y lo lee
# el dibujo de la sombra: son dos lambdas distintas y con dos cuentas parecidas la sombra acababa
# flotando por debajo de los talones.
var _pies_y: float = 0.0



# ============================================================
#  1 · DETALLES
# ============================================================

func _sec_detalles() -> void:
	var pj: PersonajeData = _menu._pj()
	var c: Combatant = _menu.stats_pj._combatiente()

	# --- CENTRO: el muñeco y sus barras ---
	# EL MUÑECO SOLO. Sin barras debajo: son NUMEROS, y los numeros van todos juntos en la ficha de la
	# derecha (la vida y el maná estan ahi, con el resto). Aqui lo unico que se mira es a la persona,
	# asi que se le deja la columna entera y se pinta lo mas grande que quepa.
	_muneco_grande(pj)

	# --- DERECHA: nombre, nivel y las dos paginas ---
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var n := Label.new()
	n.text = pj.nombre
	n.add_theme_font_size_override("font_size", 20)
	n.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(n)
	var nv := Label.new()
	nv.text = "Nv. %d" % pj.level
	nv.add_theme_font_size_override("font_size", 15)
	nv.add_theme_color_override("font_color", Mod.AMBAR)
	cab.add_child(nv)
	_menu._content.add_child(cab)

	# Las dos pastillas, como en la referencia: la activa blanca y la otra hueca.
	var paginas := HBoxContainer.new()
	paginas.add_theme_constant_override("separation", 8)
	paginas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(paginas)
	for i in 2:
		# "Básicas" y no "Habilidades" a secas: en la columna de la izquierda hay una seccion que se
		# llama asi (las del ARMA), y dos cosas distintas con el mismo nombre en la misma pantalla no
		# las distingue nadie. Las cinco de DanMachi son las "habilidades basicas" en todo el juego.
		var txt: String = "Atributos" if i == 0 else "Básicas"
		var p: Button = MenuScaffold._TPastillasModal.pastilla(paginas, txt, _pagina_a.bind(i), i == _menu._pagina)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(HSeparator.new())

	if _menu._pagina == 0:
		_pagina_atributos(c)
	else:
		_pagina_habilidades(c)


func _pagina_a(i: int) -> void:
	if i == _menu._pagina:
		return
	_menu._pagina = i
	_menu._rebuild()


# LOS ATRIBUTOS PRINCIPALES, SEGUN EL ARMA. Con baston o varita no se enseña el ataque fisico ni el
# critico fisico, sino sus gemelos MAGICOS: son los numeros con los que de verdad peleas, y el
# "Ataque total" de un baston (motion value 0.4) no dice nada de lo que haces con el.
#
# Lo que NO se esconde nunca: vida, defensa y defensa magica. La defensa magica no es una stat de
# mago -- es lo que te protege cuando el que lanza el hechizo es el otro.
#
# El resto (las cuatro filas de la otra mitad, la esquiva, los estados) sale en la LUPA, que las
# enseña todas lleves lo que lleves: es el sitio donde el mago mira sus numeros fisicos.
#
# Cada cuenta es la MISMA llamada que hace combate_detalle._rejilla_stats. Ninguna se reescribe aqui.
func _pagina_atributos(c: Combatant) -> void:
	var pj: PersonajeData = _menu._pj()
	var magico: bool = Game.consumo.lleva_arma_magica(pj)
	_menu.stats_pj._row("Vida máxima", "%.0f" % c.max_hp)
	# MANA Y ENERGIA aqui, con el resto de numeros: son atributos como los demas y las barras de
	# debajo del muñeco se fueron (ver _sec_detalles). El maná solo si lo tiene.
	if c.max_mp > 0.0:
		_menu.stats_pj._row("Maná máximo", "%.0f" % c.max_mp)
	_menu.stats_pj._row("Energía máxima", "%.0f" % _energia_max(pj))
	if magico:
		_menu.stats_pj._row("Ataque mágico", "%.0f" % MenuScaffold._TFilasDefensa.dano_magico(pj))
	else:
		_menu.stats_pj._row("Ataque físico", "%.0f" % _menu.stats_pj._ataque_total(c))
	_menu.stats_pj._row("Defensa física", "%.0f" % c.def_value())
	_menu.stats_pj._row("Defensa mágica", "%.0f" % c.mdef_value())
	if magico:
		_menu.stats_pj._row("Velocidad de recitado", "%.1f" % c.cast_spd())
		_menu.stats_pj._row("Probabilidad de crítico mágico", _menu.stats_pj._fmt_pct(_menu.stats_pj._crit_magico(c)))
		_menu.stats_pj._row("Daño crítico mágico", _menu.stats_pj._crit_dmg_txt(c.crit_dmg_magico))
	else:
		_menu.stats_pj._row("Velocidad", "%.0f" % c.spd())
		_menu.stats_pj._row("Probabilidad de crítico", _menu.stats_pj._fmt_pct(_menu.stats_pj._crit_fisico(c)))
		_menu.stats_pj._row("Daño crítico", _menu.stats_pj._crit_dmg_txt(c.crit_dmg))
	if c.mp_regen_turno > 0.0:
		_menu.stats_pj._row("Regeneración de maná", "%.2f/turno" % c.mp_regen_turno)
	# Sus SETS DE RUNAS, de arma y de armadura (en verde los que funcionan).
	_menu._content.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_menu._content, pj)

	# LA LUPA. Nada puede quedar por debajo: es el final de la lista. Y sin coletilla debajo: lo que
	# hace el boton se entiende pulsandolo, y un parrafo explicando el critico en cada apertura de la
	# ficha es texto que se lee una vez y estorba las otras cien.
	var lupa := HBoxContainer.new()
	lupa.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu._content.add_child(HSeparator.new())
	_menu._content.add_child(lupa)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(lupa, "⌕  Información", _abrir_modal_atributos, false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# LA ENERGIA MAXIMA no sale del Combatant: crear_player_combatant la deja a CERO y se la inyecta
# _abrir_pelea leyendo el aguante del mapa (ver game.gd, donde se hace lo mismo para quien se une a
# mitad de pelea). Por eso la lupa ponia siempre "0". Aqui se pide por la misma via.
func _energia_max(pj: PersonajeData) -> float:
	var pl: Node = _menu.get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("aguante_de_grupo"):
		return 0.0
	return maxf(0.0, (pl.aguante_de_grupo(pj) as Vector2).y)


# LAS 6 HABILIDADES, con su rango por letra y lo que aporta cada una AHORA MISMO.
#
# Los aportes salen por DIFERENCIA (ver _sin_habilidad) y no reescribiendo formulas, que es de donde
# venia el desfase viejo: la pagina calculaba con las formulas ADITIVAS (las de los enemigos) y el
# jugador usa las MULTIPLICATIVAS. Por diferencia da igual cual sea la formula: sale la de verdad.
#
# Las EFECTIVAS (con los platos puestos) y no las crudas: es lo que el juego usa de verdad, asi que
# si aqui se leyeran las crudas la ficha diria un numero y el combate haria otro.
func _pagina_habilidades(c: Combatant) -> void:
	var ab: Abilities = c.abilities_eff()

	# FUERZA -> ataque fisico. Como fuerza_factor(0) == 1, lo que aporta es todo lo que el ataque
	# total tiene por encima del raw pelado (base + arma).
	_fila_habilidad("Fuerza", "fuerza", ab)
	var atk_sin: float = (c.base_ataque() + c.ataque_arma) * c.motion_value * c.status_atk_mult()
	_aporte("+%.1f de Ataque físico" % (_menu.stats_pj._ataque_total(c) - atk_sin))

	# RESISTENCIA -> vida y defensa.
	_fila_habilidad("Resistencia", "resistencia", ab)
	var ab_sin_res: Abilities = _menu.stats_pj._sin_habilidad(ab, "resistencia")
	var hp_de_res: float = c.max_hp - StatsMath.max_hp_jugador(ab_sin_res, _menu._pj().base_hp)
	var def_base: float = c.base_defense + c.extra_defense
	var def_de_res: float = (StatsMath.defense_jugador(ab, def_base)
		- StatsMath.defense_jugador(ab_sin_res, def_base)) * c.status_def_mult()
	_aporte("+%.1f de vida  ·  +%.1f de Defensa física" % [hp_de_res, def_de_res])

	# DESTREZA -> critico. Es un DUELO (tu Destreza contra la Agilidad del que recibe el golpe), asi
	# que sin rival delante se mide contra un maniqui con tus mismas stats.
	# Y la EFICACIA (que prendan tus estados): la de este nivel, sin la grabada al ascender.
	_fila_habilidad("Destreza", "destreza", ab)
	_aporte("%s de probabilidad de crítico  ·  +%s de eficacia" % [_menu.stats_pj._fmt_pct(StatsMath.crit_chance(float(ab.destreza),
		float(ab.agilidad))), _menu.stats_pj._fmt_pct(StatsMath.eficacia_de_destreza(float(ab.destreza)))])

	# AGILIDAD -> esquiva (el duelo espejo del critico) y velocidad de turno.
	_fila_habilidad("Agilidad", "agilidad", ab)
	var evade_espejo: float = StatsMath.evade_chance(float(ab.agilidad), float(ab.destreza))
	# Lo que aporta a la VELOCIDAD, no la velocidad total. Todo lo que multiplica detras de
	# _spd_base() (arma, armadura, estados, guardia) es comun a las dos ramas, asi que basta la
	# proporcion entre la velocidad cruda con y sin Agilidad.
	var spd_con: float = StatsMath.speed_jugador(ab, c.base_speed)
	var spd_sin: float = StatsMath.speed_jugador(_menu.stats_pj._sin_habilidad(ab, "agilidad"), c.base_speed)
	var vel_de_agi: float = c.spd() * (1.0 - (spd_sin / spd_con if spd_con > 0.0 else 1.0))
	_aporte("%s de probabilidad de esquiva  ·  +%.1f de velocidad" % [_menu.stats_pj._fmt_pct(evade_espejo), vel_de_agi])

	# MAGIA -> daño de hechizos y maná. La defensa magica ya no es suya: es de la Voluntad.
	_fila_habilidad("Magia", "magia", ab)
	var ab_sin_mag: Abilities = _menu.stats_pj._sin_habilidad(ab, "magia")
	var mp_de_mag: float = c.max_mp - StatsMath.max_mp_jugador(ab_sin_mag, _menu._pj().base_mp)
	_aporte("×%.2f al daño de los hechizos  ·  +%.1f de maná" % [
		StatsMath.magia_factor(float(ab.magia)), mp_de_mag])

	# VOLUNTAD -> defensa magica y resistencia a efectos (a todos por igual).
	_fila_habilidad("Voluntad", "voluntad", ab)
	var ab_sin_vol: Abilities = _menu.stats_pj._sin_habilidad(ab, "voluntad")
	var mdef_base: float = c.base_magic + c.extra_magic_def   # la armadura tambien la multiplica
	var mdef_de_vol: float = StatsMath.magic_jugador(ab, mdef_base) \
		- StatsMath.magic_jugador(ab_sin_vol, mdef_base)
	_aporte("+%.1f de Defensa mágica  ·  +%s de resistencia a estados" % [
		mdef_de_vol, _menu.stats_pj._fmt_pct(StatsMath.resist_de_voluntad(float(ab.voluntad)))])


# LO QUE ESA HABILIDAD TE ESTA DANDO AHORA MISMO, en una linea y sin explicar de donde sale. La
# version larga (un parrafo por habilidad contando que hace cada una) se leia una vez y estorbaba
# las otras cien: lo que se viene a mirar aqui es el numero.
func _aporte(txt: String) -> void:
	var l := Label.new()
	l.text = MenuScaffold._TPiezasMenu.valor_es(txt)   # coma decimal y espacio antes del %
	l.add_theme_color_override("font_color", Color(0.55, 0.78, 0.6))
	l.add_theme_font_size_override("font_size", 12)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(l)


# Una fila de habilidad: el valor, su LETRA de rango y, si hay platos puestos, lo que suman entre
# parentesis ("180 (+18)  ·  H").
#
# El parentesis existe porque no habia forma de saber si un plato hacia algo: te lo comias, la ficha
# seguia diciendo el mismo numero y solo cambiaba el peso que podias cargar. Sale por DIFERENCIA
# contra la stat cruda para que no haya dos formulas que puedan discrepar. Y en rojo si es negativa,
# porque por aqui pasan tambien los debuffs.
func _fila_habilidad(nombre: String, clave: String, ab_eff: Abilities) -> void:
	var crudo: int = int(_menu._pj().get(clave))
	var eff: int = int(ab_eff.get(clave))
	var rango: String = Abilities.rank_letter(eff)
	if eff == crudo:
		_menu.stats_pj._row(nombre, "%d   ·   %s" % [crudo, rango])
		return
	var delta: int = eff - crudo
	_menu.stats_pj._row(nombre, "%d (%+d)   ·   %s" % [crudo, delta, rango],
		Color(0.5, 0.9, 0.5) if delta > 0 else Color(0.95, 0.45, 0.45))


# EL MUÑECO EN GRANDE, con su sombra. Es lo mismo que hacen las tarjetas del modal de "a quien se lo
# das" del inventario, en grande: escala contra PoseJugador.ALTO_MUNDO y se apoya por los pies, que
# son su propio origen.
func _muneco_grande(pj: PersonajeData) -> void:
	var caja := Control.new()
	caja.custom_minimum_size = Vector2(0, ALTO_MUNECO)
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.clip_contents = true
	_menu._lista.add_child(caja)

	# El SUELO: una elipse tenue bajo los pies. Sin ella la figura flota en un rectangulo vacio y no
	# hay forma de saber a que altura esta apoyada.
	caja.draw.connect(func() -> void:
		var w: float = caja.size.x
		var h: float = caja.size.y
		if w <= 1.0:
			return
		var pies: float = _pies_y if _pies_y > 0.0 else h - MARGEN_MUNECO
		for i in 3:
			var t: float = 1.0 - float(i) / 3.0
			caja.draw_set_transform(Vector2(w * 0.5, pies), 0.0, Vector2(1.0, 0.22))
			caja.draw_circle(Vector2.ZERO, w * 0.20 * (0.6 + t * 0.6), Color(0.55, 0.62, 0.80, 0.05))
		caja.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	caja.resized.connect(caja.queue_redraw)

	# REUTILIZADO entre clics (1D, 16/10: ver MunecosReusables): montarlo de cero eran ~3 ms en cada repintado.
	var mu := MunecosReusables.dar("ficha", pj)
	if not mu.hay_dibujo():
		MunecosReusables.soltar("ficha")
		return
	caja.add_child(mu)
	# MIRANDO AL SUR ("idle_0"). Es la unica dirección en la que se te ve la cara de frente: ver
	# MunecoJugador.CARA_DIRS, donde 0 = S y 4 = N. Estaba puesto el 4, o sea de espaldas.
	mu.animar("idle_0")
	_menu._caja_muneco = caja
	# El tamaño real de la caja no se sabe hasta que el contenedor la coloca (mismo motivo por el que
	# brillo_en se reajusta en resized), asi que la colocacion se rehace con el layout.
	var colocar := func() -> void:
		# LA ESCALA SALE DE LO QUE MIDE EL DIBUJO ENTERO, no solo del cuerpo. El muñeco ocupa
		# ALTO_MUNDO por encima de su origen y PIES_BAJO_NODO por debajo (ver pose_jugador.gd: lo
		# comparten sus ~35 capas), asi que lo que tiene que caber son las dos cosas. Midiendo solo
		# con ALTO_MUNDO, los pies se salian de la caja -- que recorta -- y la figura quedaba cortada
		# por los tobillos.
		var alto_dibujo: float = PoseJugador.ALTO_MUNDO + PoseJugador.PIES_BAJO_NODO
		var esc: float = minf(maxf(caja.size.y - MARGEN_MUNECO * 2.0, 120.0) / alto_dibujo,
			ESCALA_MUNECO)
		mu.scale = Vector2.ONE * esc
		# El ORIGEN (los pies) queda justo debajo del cuerpo: margen + lo que mide de origen hacia
		# arriba. Asi la cabeza cae en el margen de arriba y los pies, con su cola, en el de abajo.
		_pies_y = MARGEN_MUNECO + PoseJugador.ALTO_MUNDO * esc
		mu.position = Vector2(caja.size.x * 0.5, _pies_y)
		caja.queue_redraw()   # la sombra se pinta a la altura de los pies, que acaba de cambiar
	caja.resized.connect(colocar)
	colocar.call()


# ============================================================
#  LA LUPA: informacion de los atributos
#  Aqui sale TODO -- fisico y magico --, lleves baston o no. La pagina de fuera enseña la mitad que
#  te toca; esta es la otra respuesta: la del mago que quiere ver sus numeros fisicos y la del
#  guerrero que quiere saber cuanto le entra un hechizo.
#
#  Es hermana de combate_detalle._abrir_modal_atributos y dice los MISMOS numeros con las MISMAS
#  llamadas. Si se toca una cuenta, hay que tocar las dos.
# ============================================================

func _abrir_modal_atributos() -> void:
	_cerrar_modal()
	var pj: PersonajeData = _menu._pj()
	var c: Combatant = _menu.stats_pj._combatiente()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "Información de los atributos", 640.0, _cerrar_modal)
	_menu._modal = m["capa"]
	_ver_muneco(false)

	# Con scroll: son mas de veinte filas y en una ventana baja no caben. El alto se acota para que
	# el modal no crezca hasta comerse la pantalla entera.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 420)
	(m["cuerpo"] as VBoxContainer).add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)

	MenuScaffold.titulo(vb, "Atributos base", 13, Mod.GRIS)
	MenuScaffold._TPiezasMenu.fila(vb, "  Vida máxima", "%.0f" % c.max_hp, 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Ataque físico", "%.0f" % _menu.stats_pj._ataque_total(c), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Ataque mágico", "%.0f" % MenuScaffold._TFilasDefensa.dano_magico(pj), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Defensa física", "%.0f" % c.def_value(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Defensa mágica",
		"%.0f" % c.mdef_value(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Velocidad", "%.0f" % c.spd(), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Velocidad de recitado", "%.1f" % c.cast_spd(), 210)
	if c.max_mp > 0.0:
		MenuScaffold._TPiezasMenu.fila(vb, "  Maná máximo", "%.0f" % c.max_mp, 210)
	# Por _energia_max y NO por c.max_energy: el combatiente recien creado la trae a cero (se la
	# inyecta _abrir_pelea), asi que esta fila ponia "0" siempre.
	MenuScaffold._TPiezasMenu.fila(vb, "  Energía máxima", "%.0f" % _energia_max(pj), 210)

	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "Atributos avanzados", 13, Mod.GRIS)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de crítico", _menu.stats_pj._fmt_pct(_menu.stats_pj._crit_fisico(c)), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Daño crítico", _menu.stats_pj._crit_dmg_txt(c.crit_dmg), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de crítico mágico", _menu.stats_pj._fmt_pct(_menu.stats_pj._crit_magico(c)), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Daño crítico mágico", _menu.stats_pj._crit_dmg_txt(c.crit_dmg_magico), 210)
	# La esquiva contra el mismo espejo, con su tope: con bonus de esquiva el techo sube
	# (StatsMath.EVADE_MAX_BUFF), y sin decirlo el numero parecia clavado.
	var cap: float = StatsMath.EVADE_MAX_BUFF if c.evasion_bonus > 0.0 else StatsMath.EVADE_MAX
	var evade: float = clampf(StatsMath.evade_chance(float(c.abilities.agilidad),
		float(c.abilities.destreza)) - c.evasion_penal + c.evasion_bonus, 0.0, cap)
	MenuScaffold._TPiezasMenu.fila(vb, "  Probabilidad de esquiva", _menu.stats_pj._fmt_pct(evade), 210)
	# El aporte del EQUIPO a la esquiva: va en evasion_penal (negativo = bonus de daga/estoque o de
	# armadura ligera; positivo = lo que estorba un escudo). Sin esta linea se fundia en el total.
	if absf(c.evasion_penal) > 0.001:
		MenuScaffold._TPiezasMenu.fila(vb, "     · del equipo", "%+.0f%%" % (-c.evasion_penal * 100.0), 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Reducción de daño", _menu.stats_pj._fmt_pct(c.armor_reduction), 210)
	if c.crit_resist > 0.001:
		MenuScaffold._TPiezasMenu.fila(vb, "  Resistencia a críticos", _menu.stats_pj._fmt_pct(c.crit_resist), 210)
	# OJO con la unidad: NO es "el % de veces que resistes". La formula es un cociente (ver
	# StatusEffects.prob_final), asi que 100% quiere decir "me entran a la mitad" y puede pasar del
	# 100% sin volverte inmune nunca. Por eso va el "×" al lado: es lo que multiplica.
	MenuScaffold._TPiezasMenu.fila(vb, "  Resistencia a estados", "%s   (probabilidad de sufrirlos ×%.2f)" % [
		_menu.stats_pj._fmt_pct(c.resist_estados()), 1.0 / (1.0 + c.resist_estados())], 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Eficacia", "%s   (probabilidad de causarlos ×%.2f)" % [
		_menu.stats_pj._fmt_pct(c.eficacia_estados()), 1.0 + c.eficacia_estados()], 210)
	MenuScaffold._TPiezasMenu.fila(vb, "  Regeneración de maná", "%.2f/turno" % c.mp_regen_turno, 210)
	# El COSTE DE MANA se queda (es un numero que te cambia lo que puedes lanzar), pero el bloque de
	# "Poder mágico" y su desglose se fueron: el ataque mágico ya sale arriba en la misma moneda que
	# el físico, y el multiplicador en crudo solo servia para explicar de donde salia ese numero.
	var lm: Dictionary = Game.ficha.loadout_mods(pj)
	if float(lm["mana_reduccion"]) > 0.0:
		MenuScaffold._TPiezasMenu.fila(vb, "  Coste de maná",
			"-%.0f%%" % (float(lm["mana_reduccion"]) * 100.0), 210)
	# Lo de las runas que no tiene fila propia (solo si lo llevas; lo demas ya va sumado arriba).
	MenuScaffold._TRunasSets.filas_runas(vb, pj, 200, "  ")

	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cerrar", _cerrar_modal)


func _cerrar_modal() -> void:
	if _menu._modal != null and is_instance_valid(_menu._modal):
		_menu._modal.queue_free()
	_menu._modal = null
	_ver_muneco(true)


# Esconde o enseña TODOS los muñecos de la pantalla: el grande y los de los retratos. Ver
# _caja_muneco: su z_index es absoluto y se cuela por delante de cualquier modal, asi que la unica
# forma de que no tapen es no dibujarlos. Los retratos entran por lo mismo -- se dibujaban encima de
# la cabecera del modal de la lupa.
func _ver_muneco(visible_: bool) -> void:
	if _menu._caja_muneco != null and is_instance_valid(_menu._caja_muneco):
		_menu._caja_muneco.visible = visible_
	# Dentro de Cambiar los retratos van escondidos de por si (ver _rebuild_real): cerrar el modal de
	# "lo lleva puesto Fulano" no puede sacarlos otra vez.
	if _menu._scroll_retratos != null and is_instance_valid(_menu._scroll_retratos):
		_menu._scroll_retratos.visible = visible_ and not _menu._cambiando
