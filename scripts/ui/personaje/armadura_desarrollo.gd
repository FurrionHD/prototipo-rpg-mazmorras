# ============================================================
# ARMADURA Y DESARROLLO: la armadura, los desarrollos, pasivas y de quien es cada cosa
# (tema de character_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/character_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


const ARMOR_SLOTS := ["casco", "pecho", "manos", "pantalones", "botas"]
const ARMOR_SLOT_LABELS := {
	"casco": "Casco", "pecho": "Pecho", "manos": "Manos",
	"pantalones": "Pantalones", "botas": "Botas"}


# ============================================================
#  4 · ARMADURA   (las cinco piezas)
# ============================================================

func _sec_armadura() -> void:
	if _menu._cambiando:
		_menu.arma_pj._cambiar_arma()   # la misma pantalla de cambiar que las armas
		return
	var pj: PersonajeData = _menu._pj()
	_menu._sel = clampi(_menu._sel, 0, ARMOR_SLOTS.size() - 1)

	# CENTRO: una celda por slot. El baul es COMUN a todo el grupo, asi que la misma pieza aparece en
	# el catalogo de los tres: por eso las celdas del cambio llevan el nombre de quien la lleva.
	var piezas: Array = []
	for slot in ARMOR_SLOTS:
		var pieza: Resource = pj.get("equipped_" + slot) as Resource
		piezas.append(_menu.stats_pj._celda_equipo(pieza, ARMOR_SLOT_LABELS[slot],
			Game.escaparate.item_display_name(pieza) if pieza != null else "(sin pieza)"))
	MenuScaffold._TRejillas.rejilla_objetos(_menu._lista, piezas, _menu._sel, _menu._pick, _menu._columnas(), Mod.LADO_CELDA)
	# Los SETS DE RUNAS de la armadura que llevas (x/5; en verde desde 2, que es cuando empieza a dar).
	_menu._lista.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_menu._lista, pj, RunaSetData.Tipo.ARMADURA)

	# DERECHA: la pieza elegida.
	var slot_sel: String = ARMOR_SLOTS[_menu._sel]
	var actual: Resource = pj.get("equipped_" + slot_sel) as Resource
	if actual == null:
		_menu.stats_pj._title(ARMOR_SLOT_LABELS[slot_sel])
		_menu.stats_pj._note("Sin pieza. Va ligero: más velocidad y ninguna defensa en esta ranura.")
	else:
		MenuScaffold.titulo_item(_menu._content, Game.escaparate.item_display_name(actual),
			Game.escaparate.color_rareza_de(actual), Game.escaparate.intensidad_rareza_de(actual), 17)
		MenuScaffold._TPastillasModal.banner_item(_menu._content, actual, Game.escaparate.item_plus(actual),
			ARMOR_SLOT_LABELS[slot_sel])
		_menu.stats_pj._resumen_pieza(_menu._content, actual)   # lo importante + runas; lo demas en ⌕ Información

	var pueblo: bool = _se_puede_tocar()
	_nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	MenuScaffold.pie(_menu._content).add_child(fila)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Cambiar", _menu.arma_pj._abrir_cambio, true, pueblo)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# ============================================================
#  5 · DESARROLLO   (desarrollos y pasivas)
#
#  Las dos capas de perks de este personaje, cada una con su regla:
#    - DESARROLLO: lo eliges tu al subir de nivel, y sube de rango (I..S) solo, con su contador
#      OCULTO. Lo que NO se enseña nunca es cuanto te falta para desbloquear uno (ver el comentario
#      de Game.excelia.DESARROLLOS): el contador es secreto a proposito.
#    - PASIVAS: no se eligen. Caen solas, rarisimo, y solo aparecen al actualizar el estado en el
#      altar. Aqui se ven las que YA tienes; las pendientes no salen, que para eso son pendientes.
# ============================================================

func _sec_desarrollo() -> void:
	var pj: PersonajeData = _menu._pj()
	var desarrollos: Array = _mis_desarrollos(pj)
	var pasivas: Array = _mis_pasivas(pj)

	# Las subpestañas SOLO si tienes de las dos clases. Con una sola, se ve esa; SIN NINGUNA sale
	# Desarrollo vacio con su explicacion, que es lo que se pidio: el hueco tiene que decir que ahi
	# va a haber algo algun dia.
	var las_dos: bool = not desarrollos.is_empty() and not pasivas.is_empty()
	if las_dos:
		MenuScaffold._TPiezasMenu.subpestanas(_menu._barra_sub, ["Desarrollo", "Pasivas"], ["engranaje", "flor"],
			_menu._sub, _menu._on_sub)
	elif pasivas.is_empty():
		_menu._sub = 0
	else:
		_menu._sub = 1   # solo pasivas: se enseñan sin preguntar

	if _menu._sub == 1:
		_lista_desarrollo(pasivas, "HABILIDADES PASIVAS",
			"No se eligen: aparecen solas al actualizar el estado en el altar.",
			"Ninguna. Caen por sí solas, muy de vez en cuando, haciendo lo que sea que las despierta.")
		return
	_lista_desarrollo(desarrollos, "HABILIDADES DE DESARROLLO",
		"Eliges una al subir de nivel. Suben de rango (I → S) haciendo lo suyo.",
		"Ninguna todavía. Se elige una al subir de nivel, en el altar.",
		"Sin nada elegido")


# Los desarrollos que este personaje TIENE (rango > 0), cada uno ya con su rango leido.
func _mis_desarrollos(pj: PersonajeData) -> Array:
	var out: Array = []
	for d in Game.excelia.DESARROLLOS:
		var rango: int = Game.desarrollos.desarrollo_rango(str(d["id"]), pj)
		if rango <= 0:
			continue
		out.append({"nombre": str(d["nombre"]), "desc": str(d["desc"]),
			"pie": "rango %s" % Game.desarrollos.letra_rango(rango), "color": Mod.AMBAR, "brillo": 0.0})
	return out


func _mis_pasivas(pj: PersonajeData) -> Array:
	var out: Array = []
	for p in Game.excelia.PASIVAS_RNG:
		if not Game.excelia.tiene_pasiva(str(p["id"]), pj):
			continue
		# Amarillo legendario y centelleando, igual que cuando aparecio en el altar: es lo mas raro
		# que hay en el juego y tiene que seguir cantando cada vez que abres la ficha.
		out.append({"nombre": str(p["nombre"]), "desc": Game.excelia.pasiva_desc(p),
			"pie": "pasiva", "color": Upgrades.rareza_color(4), "brillo": 1.0})
	return out


# 'vacio' es la explicacion de por que no hay nada, y va SOLO en la columna del centro: repetirla en
# la ficha de la derecha era decir dos veces la misma frase en la misma pantalla. La derecha se queda
# con 'titulo_vacio', que dice OTRA cosa (que no hay nada elegido, no por que).
func _lista_desarrollo(nodos: Array, titulo: String, nota: String, vacio: String,
		titulo_vacio: String = "Nada todavía") -> void:
	MenuScaffold.titulo(_menu._lista, titulo, 15)
	MenuScaffold._TPiezasMenu.nota(_menu._lista, nota)
	if nodos.is_empty():
		MenuScaffold._TPiezasMenu.nota(_menu._lista, vacio)
		_menu.stats_pj._title(titulo_vacio)
		return
	_menu._sel = clampi(_menu._sel, 0, nodos.size() - 1)
	var labels: Array = []
	var colores: Array = []
	var intens: Array = []
	for n in nodos:
		labels.append("%s\n%s" % [n["nombre"], n["pie"]])
		colores.append(n["color"])
		intens.append(float(n["brillo"]))
	var grid := VBoxContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._lista.add_child(grid)
	# Con celda_item y no con cuadricula: estas llevan COLOR y BRILLO (una pasiva legendaria tiene
	# que cantar), y eso es justo lo que celda_item añade encima de un boton normal.
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(g)
	for i in labels.size():
		MenuScaffold._TCarruselItems.celda_item(g, String(labels[i]), Vector2(0, 66), i == _menu._sel, _menu._pick.bind(i),
			colores[i], float(intens[i]))

	var nodo: Dictionary = nodos[_menu._sel]
	MenuScaffold.titulo_item(_menu._content, String(nodo["nombre"]), nodo["color"],
		float(nodo["brillo"]), 17)
	# El rango NO se repite aqui: ya lo pone la celda que acabas de pulsar, y una fila "Estado: rango
	# I" al lado de un boton que dice "rango I" es decir dos veces lo mismo en dos palmos.
	_menu._content.add_child(HSeparator.new())
	var l := Label.new()
	l.text = String(nodo["desc"])
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(l)


# ============================================================
#  ¿QUIEN LLEVA ESTO?
#  El baul es COMUN a todo el grupo, asi que la misma espada aparece en el catalogo de los tres.
#  Equiparsela a uno se la quita al otro (Game.ficha._quitar_a_los_demas): es lo que se quiere, pero tiene
#  que VERSE antes de pulsar, o le dejas a alguien en pelotas sin enterarte.
# ============================================================

# El companero que lleva PUESTO este objeto, o null si no lo lleva nadie mas. Nunca devuelve al
# personaje que estas mirando: que lo lleve el no es un conflicto, es el estado normal.
func _quien_lleva(item: Resource) -> PersonajeData:
	var otro: PersonajeData = Game.mejora.quien_lleva(item)
	return null if otro == _menu._pj() else otro


# ¿Se le puede cambiar algo (equipo, habilidades, magias) al que estoy mirando? Solo en el pueblo, y
# solo si no esta DE ENCARGO: quien esta fuera se ha llevado lo que tiene puesto. Se le sigue pudiendo
# mirar la ficha, que es solo consulta.
func _se_puede_tocar() -> bool:
	return Game.en_pueblo() and not Game.encargos_grupo.esta_de_encargo(_menu._pj())


# La nota que explica por que no se puede tocar. 'fuera_del_pueblo' es la de cada seccion.
func _nota_no_se_toca(fuera_del_pueblo: String) -> void:
	if Game.encargos_grupo.esta_de_encargo(_menu._pj()):
		_menu.stats_pj._note_en(MenuScaffold.pie(_menu._content), "Está de encargo: no se le puede cambiar nada hasta que recojas el encargo.")
	elif not Game.en_pueblo():
		_menu.stats_pj._note_en(MenuScaffold.pie(_menu._content), fuera_del_pueblo)


func _etiqueta_con_dueno(item: Resource, base: String) -> String:
	var otro: PersonajeData = _quien_lleva(item)
	return base if otro == null else "%s\n🔒 %s" % [base, otro.nombre]


# Linea de aviso en la FICHA (en rojo): quien lo lleva puesto. Va en la ficha ademas de en la celda
# porque la celda solo tiene sitio para el nombre, y aqui es donde el jugador se para a mirar antes
# de pulsar Equipar.
func _aviso_dueno(item: Resource) -> void:
	var otro: PersonajeData = _quien_lleva(item)
	if otro == null:
		return
	var l := Label.new()
	l.text = "🔒 Lo lleva puesto %s. Si lo equipas, se lo quitas." % otro.nombre
	if Game.encargos_grupo.esta_de_encargo(otro):
		l.text = "🔒 Lo lleva %s, que está de encargo: no se le puede quitar." % otro.nombre
	l.add_theme_color_override("font_color", Color(0.9, 0.5, 0.5))
	l.add_theme_font_size_override("font_size", 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(l)


# Modal de "esto lo lleva puesto Fulano, ¿se lo quito?". Es un si/no y no un aviso pasivo a
# proposito: desnudar a un companero por un clic de mas es justo el error que hay que evitar, y al
# volver a la mazmorra ya no hay forma de deshacerlo.
func _confirmar_robo(item: Resource, al_aceptar: Callable) -> void:
	var otro: PersonajeData = _quien_lleva(item)
	if otro == null:
		al_aceptar.call()   # no lo lleva nadie: no hay nada que preguntar
		return
	_menu.paginas_pj._cerrar_modal()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "Lo lleva puesto %s" % otro.nombre, MenuScaffold._TPastillasModal.ANCHO_MODAL, _menu.paginas_pj._cerrar_modal)
	_menu._modal = m["capa"]
	_menu.paginas_pj._ver_muneco(false)
	var cuerpo: VBoxContainer = m["cuerpo"]
	var d := Label.new()
	d.text = "%s se lo quitará a %s, que se quedará con ese hueco vacío." % [_menu._pj().nombre, otro.nombre]
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_color_override("font_color", Mod.GRIS)
	cuerpo.add_child(d)
	MenuScaffold.titulo_item(cuerpo, Game.escaparate.item_display_name(item), Game.escaparate.color_rareza_de(item),
		Game.escaparate.intensidad_rareza_de(item), 16)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cancelar", _menu.paginas_pj._cerrar_modal, false)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Sí, quitárselo", func():
		_menu.paginas_pj._cerrar_modal()
		al_aceptar.call()).set_meta(&"sonido_menu", "")   # suena la pieza al ponersela
