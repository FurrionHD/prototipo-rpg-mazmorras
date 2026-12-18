# ============================================================
# EL KIT: habilidades y magias del kit, rejilla, arrastrar, fichas de habilidad y de hechizo
# (tema de character_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/character_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# ============================================================
#  3 · HABILIDADES   (las que llevas equipadas por el arma)
# ============================================================

func _sec_kit() -> void:
	var pj: PersonajeData = _menu._pj()
	# LAS SUBPESTAÑAS SOLO SI HAY MAGIAS. Con una sola lista, una fila de un icono solo no elige
	# nada: la fila entera desaparece y el kit del arma ocupa la pantalla.
	var con_magia: bool = Game.numeros_jugador.tiene_hechizos(pj)
	if con_magia:
		MenuScaffold._TPiezasMenu.subpestanas(_menu._barra_sub, ["Habilidades", "Hechizos"], ["espada", "varita"],
			_menu._sub, _menu._on_sub)
	else:
		_menu._sub = 0
	if con_magia and _menu._sub == 1:
		_kit_magias(pj)
		return
	_kit_habilidades(pj)

func _kit_habilidades(pj: PersonajeData) -> void:
	# CON LOS HUECOS. Con la lista compactada (habilidades_equipadas) la posicion que se ve no era la
	# posicion real: dejando el hueco 1 vacio, lo del 2 se pintaba en el 1 -- y como _soltar_kit usa la
	# posicion VISUAL como indice al soltar, arrastrar apuntaba al hueco equivocado.
	var puestas: Array = Game.saber.habilidades_con_huecos(pj)
	var arma: WeaponData = Game.numeros_jugador.arma_main(pj)
	var tipo: String = Mod._TStatsPj.WEAPON_TIPO_LABELS[clampi(int(arma.tipo), 0,
		Mod._TStatsPj.WEAPON_TIPO_LABELS.size() - 1)]
	# El rotulo dice con QUE arma es este kit porque el set se guarda por TIPO de arma (ver
	# Game.saber.clave_loadout): cambiar de espada a hacha cambia lo que sale aqui, y es a proposito.
	MenuScaffold.titulo(_menu._kit_fijo, "Kit de %s" % tipo.to_lower(), 15)
	_pista_arrastre()

	# Lo que su equipo le PERMITE y ademas se sabe. El pool sale del arma y del escudo; el filtro de
	# "desbloqueada" es lo que le ha enseñado el maestro (las `inicial` se saben siempre).
	var disponibles: Array = []
	for ab in Game.saber.pool_habilidades(pj):
		if not puestas.has(ab) and Game.saber.habilidad_desbloqueada(ab, pj):
			disponibles.append(ab)
	_pintar_kit(puestas, disponibles, Game.saber.MAX_HABILIDADES, "hueco",
		"Lo que su equipo le permite", "Su arma no aporta ninguna técnica que sepa usar. "
		+ "El maestro de armas enseña las que faltan.")

	# LA FICHA. El ataque basico va SIEMPRE arriba: no ocupa hueco y es lo que haces cuando no haces
	# nada, asi que callarlo dejaba la pantalla sin la mitad de lo que puedes hacer.
	_menu.stats_pj._title("Ataque básico")
	_menu.stats_pj._note("Golpea con lo que lleve en las manos. No cuesta energía: la recupera.")
	_menu._content.add_child(HSeparator.new())
	_ficha_kit(pj, false)


func _kit_magias(pj: PersonajeData) -> void:
	MenuScaffold.titulo(_menu._kit_fijo, "Hechizos", 15)
	MenuScaffold._TPiezasMenu.nota(_menu._kit_fijo, "Se lanzan recitando su encantamiento, una frase por turno. Si se falla "
		+ "una, el hechizo se vuelve contra quien lo recita.")
	_pista_arrastre()
	# CON LOS HUECOS, por lo mismo que las habilidades: la ranura donde sueltas es la ranura donde
	# se guarda (ver Game.saber._set_hechizos). Con la lista compacta de antes, soltar en la 2 con la 1
	# vacia acababa pintandolo en la 1.
	var puestas: Array = Game.saber.hechizos_con_huecos(pj)
	# DISPONIBLES y no sabidos: aqui tiene que salir tambien el hechizo que presta el arma (el pulso
	# menor del baston / la varita), que se puede lanzar sin haberlo aprendido. Si se quita de la
	# ranura cae a este pool y se puede volver a poner; al soltar el arma desaparece de los dos.
	var disponibles: Array = []
	for s in Game.saber.hechizos_disponibles(pj):
		if not puestas.has(s):
			disponibles.append(s)
	_pintar_kit(puestas, disponibles, Game.saber.MAX_HECHIZOS, "ranura",
		"Se las sabe, pero no las lleva",
		"Se sabe todas las que lleva puestas. Los grimorios enseñan más.")
	_ficha_kit(pj, true)


# Pinta las dos rejillas y deja '_kit' con lo que hay, en orden. 'puestas' son las que lleva,
# 'disponibles' las que puede meter, 'topes' cuantas ranuras hay.
#
# Las celdas son CeldaKit y no botones normales: se pueden ARRASTRAR de un sitio a otro, que es la
# unica forma comoda de decidir en que hueco va cada cosa (ver celda_kit.gd). El boton de la ficha
# sigue estando para quien no descubra el gesto.
func _pintar_kit(puestas: Array, disponibles: Array, topes: int, palabra: String,
		titulo_pool: String, vacio_pool: String) -> void:
	_menu._kit = []
	# LAS RANURAS, en la zona fija (no se van con el scroll); lo que puedes meter, abajo en la lista.
	_menu._kit_fijo.visible = true
	var grid := _rejilla_kit(_menu._kit_fijo)
	for i in topes:
		var it: Resource = puestas[i] if i < puestas.size() else null
		_menu._kit.append({"item": it, "puesto": true})
		_celda_kit(grid, it, i, true,
			_nombre_kit(it) if it != null else "— %s %d —" % [palabra, i + 1])

	_menu._kit_fijo.add_child(HSeparator.new())
	MenuScaffold.titulo(_menu._lista, titulo_pool.to_upper(), 14)
	if disponibles.is_empty():
		MenuScaffold._TPiezasMenu.nota(_menu._lista, vacio_pool)
	else:
		var grid2 := _rejilla_kit()
		for j in disponibles.size():
			var it2: Resource = disponibles[j]
			_menu._kit.append({"item": it2, "puesto": false})
			_celda_kit(grid2, it2, j, false, _nombre_kit(it2))
	_menu._sel = clampi(_menu._sel, 0, maxi(_menu._kit.size() - 1, 0))


# El gesto hay que CONTARLO: arrastrar no se ve, y quien no lo sepa se queda con el boton de la
# ficha —que funciona, pero mete siempre en el primer hueco libre y no deja ordenar—. Solo en el
# pueblo, que es donde se puede tocar algo.
func _pista_arrastre() -> void:
	if _menu.armadura_desarrollo._se_puede_tocar():
		MenuScaffold._TPiezasMenu.nota(_menu._kit_fijo, "Arrastra para colocarlas donde quieras: una encima de otra las "
			+ "cambia de sitio, y sacar una de su ranura y soltarla fuera la quita.")


func _rejilla_kit(donde: Container = null) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(donde if donde != null else _menu._lista).add_child(g)
	return g


# UNA celda del kit. 'pos' es su sitio dentro de SU bloque (el hueco si es ranura, el orden si es
# del pool); el indice de _kit se calcula desde ahi para no llevar dos numeraciones a la vez.
func _celda_kit(grid: GridContainer, it: Resource, pos: int, es_ranura: bool, txt: String) -> void:
	var idx: int = pos if es_ranura else _topes_kit() + pos
	var c := CeldaKit.new()
	c.item = it
	c.indice = pos
	c.es_ranura = es_ranura
	c.arrastrable = (it != null)   # de una ranura vacia no hay nada que coger
	c.text = txt
	c.clip_text = true
	c.custom_minimum_size = Vector2(0, 62)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.toggle_mode = true
	MenuScaffold._TPiezasMenu.siempre_una(c)
	c.button_pressed = (idx == _menu._sel)
	c.tooltip_text = txt if it != null else "Ranura libre  ·  arrastra una aquí"
	c.pressed.connect(_menu._pick.bind(idx))
	c.al_soltar = _soltar_kit.bind(pos, es_ranura)
	grid.add_child(c)


# Cuantas RANURAS tiene la subpestaña abierta. Sale de la seccion y no de un parametro porque lo
# preguntan tres sitios distintos y con tres copias acaban discrepando.
func _topes_kit() -> int:
	return Game.saber.MAX_HECHIZOS if _es_magia() else Game.saber.MAX_HABILIDADES


func _es_magia() -> bool:
	return _menu._sec == Mod.SEC_HABILIDADES and _menu._sub == 1


# SE HA SOLTADO algo encima de la celda (destino_pos, destino_ranura). 'it' es lo que venia y
# 'origen_ranura' dice de donde salio. Los cuatro casos:
#
#   pool  -> ranura : se coloca AHI (no en el primer hueco libre): el sitio lo eliges tu.
#   ranura-> ranura : se cruzan, que es lo que espera quien arrastra una encima de otra.
#   ranura-> pool   : se quita de las manos (sigue sabida).
#   pool  -> pool   : nada. El monton de abajo no tiene orden que defender.
func _soltar_kit(it: Resource, _origen_pos: int, origen_ranura: bool,
		destino_pos: int, destino_ranura: bool) -> void:
	if it == null or not _menu.armadura_desarrollo._se_puede_tocar():
		return
	var pj: PersonajeData = _menu._pj()
	if destino_ranura:
		if _es_magia():
			await Net.ficha.hacer("saber.colocar_hechizo", [it, destino_pos, pj])
		else:
			await Net.ficha.hacer("saber.colocar_habilidad", [it, destino_pos, pj])
	elif origen_ranura:
		if _es_magia():
			await Net.ficha.hacer("saber.quitar_hechizo", [it, pj])
		else:
			await Net.ficha.hacer("saber.desequipar_habilidad", [it, pj])
	else:
		return   # de abajo a abajo: no hay nada que cambiar
	Sonido.menus.pedir("inv_ligera" if destino_ranura else "inv_quitar")   # (18/12) los del cuero de la mochila
	if not is_instance_valid(_menu) or not _menu.is_inside_tree():
		return
	_menu._rebuild()


# El nombre corto de lo que va en una celda del kit: un hechizo lleva ademas su coste, que es lo
# que decide si lo puedes lanzar hoy.
func _nombre_kit(it: Resource) -> String:
	if it == null:
		return ""
	if it is SpellData:
		return "%s\n%d de maná" % [it.nombre, (it as SpellData).coste_mana]
	return str(it.get("nombre"))


# LA FICHA de lo elegido en el kit, con su boton de poner o quitar.
func _ficha_kit(pj: PersonajeData, es_magia: bool) -> void:
	if _menu._sel < 0 or _menu._sel >= _menu._kit.size():
		return
	var e: Dictionary = _menu._kit[_menu._sel]
	var it: Resource = e["item"] as Resource
	var puesto: bool = bool(e["puesto"])

	if it == null:
		_menu.stats_pj._title("Ranura libre")
		_menu.stats_pj._note("Elige abajo una de las que se sabe y ponla aquí." if es_magia
			else "Elige abajo una de las que su equipo le permite.")
		return

	if es_magia:
		_ficha_hechizo(it as SpellData)
	else:
		_menu.stats_pj._title(str(it.get("nombre")))
		if it.has_method("es_area"):
			_menu.stats_pj._row("Alcance", "Área" if it.es_area() else "Individual")
		var l := Label.new()
		l.text = it.resumen(Game.saber.manos_de(it, pj), false, null, Game.saber.tier_de(it, pj)) if it.has_method("resumen") \
			else str(it.get("descripcion"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_menu._content.add_child(l)

	# EL BOTON. Solo en el pueblo, como el resto del equipo.
	var pueblo: bool = _menu.armadura_desarrollo._se_puede_tocar()
	var lleno: bool = Game.saber.hechizos_llenos(pj) if es_magia else Game.saber.habilidades_llenas(pj)
	if not pueblo:
		_menu.armadura_desarrollo._nota_no_se_toca("Solo se cambia en el pueblo. Aquí es solo consulta.")
	elif not puesto and lleno:
		# El motivo, no un boton apagado a secas: con las ranuras llenas hay que decir QUE hacer.
		_menu.stats_pj._note_en(MenuScaffold.pie(_menu._content), "No le quedan ranuras libres: quítale una de arriba para poder poner esta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	MenuScaffold.pie(_menu._content).add_child(fila)
	var puede: bool = pueblo and (puesto or not lleno)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Quitar" if puesto else "Poner",
		_alternar_kit.bind(it, puesto, es_magia), true, puede)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Mete o saca lo elegido. Al hacerlo la lista cambia de tamaño, asi que la seleccion se lleva a la
# ranura donde ha acabado (o a la primera): dejarla en el indice viejo apuntaba a otra cosa.
func _alternar_kit(it: Resource, puesto: bool, es_magia: bool) -> void:
	if it == null or not _menu.armadura_desarrollo._se_puede_tocar():
		return
	var pj: PersonajeData = _menu._pj()
	if es_magia:
		if puesto:
			await Net.ficha.hacer("saber.quitar_hechizo", [it, pj])
		else:
			await Net.ficha.hacer("saber.equipar_hechizo", [it, pj])
	else:
		if puesto:
			await Net.ficha.hacer("saber.desequipar_habilidad", [it, pj])
		else:
			await Net.ficha.hacer("saber.equipar_habilidad", [it, pj])
	Sonido.menus.pedir("inv_quitar" if puesto else "inv_ligera")
	if not is_instance_valid(_menu) or not _menu.is_inside_tree():
		return
	_menu._sel = 0
	_menu._rebuild()


# Ficha de un hechizo. TODO sale de sus campos: si tocas un numero en el .tres, esto se actualiza
# solo (la 'descripcion' es solo SABOR y no repite ninguna cifra).
func _ficha_hechizo(s: SpellData) -> void:
	_menu.stats_pj._title(str(s.nombre))
	_menu.stats_pj._row("Encantamiento", "%s (%d frase%s)" % [
		s.longitud_texto(), s.longitud(), "" if s.longitud() == 1 else "s"])
	_menu.stats_pj._row("Coste", "%d de maná" % s.coste_mana)
	if s.elemento != Elementos.Elemento.NINGUNO:
		_menu.stats_pj._row("Elemento", Elementos.nombre(s.elemento))

	# DAÑO: el de ESTE personaje, ya multiplicado por su poder magico. Es el numero que va a salir en
	# el combate, no una cifra de catalogo. La etiqueta lleva el "(100%)" porque este numero es la
	# REFERENCIA de la que salen todos los porcentajes de la frase de abajo, y NO el daño total que
	# reparte el hechizo (la Andanada pone 43 y luego dice 150% + 75%, que suman bastante mas).
	var ref: float = s.dano_mostrado() * Game.ficha.poder_magico(_menu._pj())
	if s.tipo == SpellData.TipoEfecto.ATAQUE and s.dano_base > 0.0:
		_menu.stats_pj._row("Daño base (100 %)", "%.0f" % ref)
	# CURA: lo que pone ESTE personaje (su Magia y su baston), aparte del % de vida. La cura no escala
	# como el daño (ver StatsMath.resolve_heal), por eso no sale de 'ref'.
	var cura_magica: float = Game.estados_mapa.cura_magica_de(s, _menu._pj())
	if s.tipo == SpellData.TipoEfecto.CURACION:
		_menu.stats_pj._row("Cura", "%s + %s por su Magia, de la vida máxima, + %.0f" % [s._pct(s.cura_pct),
			s._pct(Game.estados_mapa.pct_magia_de(s, _menu._pj())), cura_magica])

	var mecanica: String = s.descripcion_mecanica(ref, cura_magica)
	if mecanica != "":
		_menu._content.add_child(HSeparator.new())
		var l := Label.new()
		l.text = mecanica
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_menu._content.add_child(l)
	# (Sin coletilla de "el daño es el tuyo, con tu Magia y el arma": el numero de arriba YA es el
	# suyo, y explicar de donde sale es lo que sobra.)
	# La AFINIDAD de un imbue de cuerpo sigue en tabla: son varios elementos con su multiplicador
	# cada uno, y eso es una lista de verdad, no una frase.
	if s.es_imbuicion() and s.imbue_tipo == 2:
		_afinidad_hechizo(s)

	_menu._content.add_child(HSeparator.new())
	_menu.stats_pj._title("Encantamiento")
	for i in s.frases.size():
		var f := Label.new()
		f.text = "  %d. «%s»" % [i + 1, s.frases[i]]
		f.add_theme_color_override("font_color", Color(0.85, 0.8, 0.95))
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_menu._content.add_child(f)

	if s.descripcion != "":
		_menu._content.add_child(HSeparator.new())
		_menu.stats_pj._note(s.descripcion)

	# LO QUE TE PRESTA EL ARMA. Hay que decirlo: en la rejilla se pinta igual que las demas, asi que
	# sin esta linea el dia que cambias de arma la magia desaparece de la ficha y parece un fallo del
	# juego. Solo sale si NO te lo has aprendido: leido el grimorio ya es tuyo y deja de ser prestado.
	var p_pres: PersonajeData = _menu._pj()
	if s == Game.saber.hechizo_del_arma(p_pres) and not Game.saber.hechizos_sabidos(p_pres).has(s):
		var fuente = p_pres.equipped_main
		if not (fuente is WeaponData and fuente.hechizo_base == s):
			fuente = p_pres.equipped_off
		_menu._content.add_child(HSeparator.new())
		# Se habla de "el arma" y no del nombre para lo demas: en femenino (Varita) y en masculino
		# (Baston) tiene que leerse igual, y encadenar generos aqui es como suenan las traducciones malas.
		_menu.stats_pj._note("Viene de serie con su %s: puede lanzarlo mientras lleve el arma, pero no "
			% (str(fuente.nombre) if fuente != null else "arma")
			+ "lo ha aprendido. Si la suelta, lo pierde; su grimorio se lo dejaría para siempre.")


# Lo que te da y lo que te cuesta la afinidad de un imbue de CUERPO. Los % se DERIVAN de la tabla y
# de la franja de intensidad del hechizo, asi que nunca mienten.
func _afinidad_hechizo(s: SpellData) -> void:
	var resiste: Array = []
	var debil: Array = []
	for e in Elementos.PERFIL_DEFECTO.get(s.elemento, {}):
		var puro: float = float(Elementos.PERFIL_DEFECTO[s.elemento][e])
		var m: float = Elementos.escalar_intensidad(puro, s.imbue_intensidad)
		# En positivo y sin restas mentales: "20% de resistencia" / "+20% de daño".
		if m < 0.99:
			resiste.append("%s (%d%% de resistencia)" % [Elementos.nombre(e), roundi((1.0 - m) * 100.0)])
		elif m > 1.01:
			debil.append("%s (+%d%% de daño recibido)" % [Elementos.nombre(e), roundi((m - 1.0) * 100.0)])
	if not resiste.is_empty():
		_menu.stats_pj._row("🛡 Resiste", ", ".join(resiste))
	var inm: Array = []
	for id in Elementos.inmunidades_de(s.elemento):
		inm.append(String(StatusEffects.def(id).get("nombre", "?")))
	if not inm.is_empty():
		_menu.stats_pj._row("Inmune a", ", ".join(inm))
	var st: float = Elementos.stun_taken_por_afinidad(s.elemento)
	if st < 0.99:
		_menu.stats_pj._row("Aturdimiento", "%d%% menos de probabilidad de quedar Aturdido" % roundi((1.0 - st) * 100.0))
	if not debil.is_empty():
		_menu.stats_pj._row("⚠ Débil a", ", ".join(debil))
