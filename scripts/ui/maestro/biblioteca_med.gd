# ============================================================
# BIBLIOTECA Y TECNICAS: grimorios, rarezas, la biblioteca, sus libros, las tecnicas, la ficha y aprender
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Libros = preload("res://scripts/core/libros.gd")
const GachaBanner = preload("res://scripts/ui/gacha_banner.gd")
const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


const VERDE := Color(0.55, 0.85, 0.55)
const GRIS := Color(0.6, 0.63, 0.7)


# TODO el catalogo: los hechizos que tienen grimorio. Sale del manifiesto y no de escanear la carpeta
# porque en el .exe un escaneo de res:// no es de fiar (ver Libros).
# EL SEÑUELO DEL AMAGO: un grimorio de rareza 'r' que no sea el de verdad, el mismo cada vez para la misma
# carta (sale del id del real, no del azar: la carta se repinta muchas veces mientras finge). Si no hay
# ninguno de esa rareza, sin libro (&""): la carta cae al tomo generico con el rombo.
func _senuelo(r: int, real: StringName) -> StringName:
	var ids: Array = []
	for s in _todos_los_grimorios():
		var id: StringName = GachaBanner.LibrosPixel.id_de_magia(s)
		if int(s.rareza) == r and id != real:
			ids.append(id)
	if ids.is_empty():
		return &""
	return ids[absi(hash(real)) % ids.size()]


func _todos_los_grimorios() -> Array:
	return preload("res://scripts/core/game/meditacion.gd").grimorios()   # la misma lista que tira la sala


# Los que pueden salir EN EL BANNER ABIERTO. El filtro es de Game (pool_banner), no de aqui: es la
# misma cuenta que usa el sorteo, y tenerla dos veces es como la tabla de probabilidades acaba
# prometiendo una cosa y la ruleta dando otra.
func _pool_grimorios() -> Array:
	return Game.gacha.pool_banner(_todos_los_grimorios(), _menu._banner_idx)


func _nombre_rareza(r: int) -> String:
	var n := ["Común", "Poco común", "Raro", "Épico", "Legendario", "Mítico", "Obra maestra",
		"Prístino"]
	return n[r] if r >= 0 and r < n.size() else "?"


# ============================================================
#  BIBLIOTECA
#
#  Molde del libro del Pescador: una entrada por libro, y lo que aun no has leido en gris y sin
#  texto. El libro es tambien la lista de lo que te falta.
# ============================================================

func _pintar_biblioteca(_pj: PersonajeData) -> void:
	var todos: Array = Libros.todos()
	var leidos: int = 0
	# Por SECCION, que es como se pidio: Grimorios / Sabiduria / Curiosidades. La seccion la DERIVA
	# el propio libro (ConsumableData.seccion_biblioteca), no una lista de aqui.
	var secciones := {}
	for ruta in todos:
		var c: ConsumableData = _menu._cargar(ruta) as ConsumableData
		if c == null or not c.en_biblioteca():
			continue
		var s: String = c.seccion_biblioteca()
		if not secciones.has(s):
			secciones[s] = []
		(secciones[s] as Array).append(c)
		if Game.gacha.tomo_leido(c.tomo_id):
			leidos += 1

	MenuScaffold.titulo(_menu._lista, "BIBLIOTECA", 14)
	MenuScaffold._TPiezasMenu.nota(_menu._lista, "Llevas %d de %d. Lo que leas se queda aquí aunque gastes el libro."
		% [leidos, todos.size()])

	# Orden fijo y no el del diccionario: un menu que reordena sus secciones entre pasadas marea.
	for nombre in ["Grimorios", "Sabiduría", "Curiosidades"]:
		if not secciones.has(nombre):
			continue
		var libros: Array = secciones[nombre]
		var n_leidos: int = 0
		for c in libros:
			if Game.gacha.tomo_leido(c.tomo_id):
				n_leidos += 1
		_menu._lista.add_child(HSeparator.new())
		MenuScaffold.titulo(_menu._lista, "%s   %d / %d" % [nombre.to_upper(), n_leidos, libros.size()], 13)
		var grid := GridContainer.new()
		grid.columns = _columnas()
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 4)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_menu._lista.add_child(grid)
		for c in libros:
			_celda_libro(grid, c)

	# LA FICHA DE LA DERECHA: el texto del libro que hayas abierto. Es el sitio donde se LEE, que es
	# para lo que existe la biblioteca — el libro se gasta, el texto no.
	if _libro_abierto == null or not Game.gacha.tomo_leido(_libro_abierto.tomo_id):
		MenuScaffold._TPiezasMenu.nota(_menu._content, "Elige un libro de la lista para releerlo.")
		return
	var c2: ConsumableData = _libro_abierto
	MenuScaffold.titulo_item(_menu._content, c2.nombre,
		Upgrades.rareza_color(int(c2.spell.rareza)) if c2.es_grimorio() else MenuScaffold.AMBAR,
		Upgrades.rareza_intensidad(int(c2.spell.rareza)) if c2.es_grimorio() else 0.0)
	var sub := Label.new()
	sub.text = c2.seccion_biblioteca()
	sub.add_theme_color_override("font_color", MenuScaffold.GRIS)
	sub.add_theme_font_size_override("font_size", 11)
	_menu._content.add_child(sub)
	# (06/11) EL LIBRO EN GRANDE, el de pixel a x3: es el que se esta leyendo.
	if GachaBanner.LibrosPixel.tiene(c2.tomo_id):
		var tapa := Control.new()
		tapa.custom_minimum_size = Vector2(0, 104)
		tapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tapa.draw.connect(func() -> void:
			GachaBanner.LibrosPixel.pintar(tapa, Vector2(48.0, tapa.size.y * 0.5), 96.0, c2.tomo_id))
		_menu._content.add_child(tapa)
	_menu._content.add_child(HSeparator.new())
	var txt := Label.new()
	txt.text = c2.descripcion
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(txt)


# Una entrada de la biblioteca. Sin leer sale en gris y SIN TITULO: enseñar el titulo de lo que no
# has leido es medio spoiler del chiste, y ademas quita las ganas de buscarlo.
func _celda_libro(grid: GridContainer, c: ConsumableData) -> void:
	var leido: bool = Game.gacha.tomo_leido(c.tomo_id)
	var b := Button.new()
	# 38 y no 34 (06/11): cabe el libro de 32 px, y los no leidos miden lo mismo para que las filas casen.
	b.custom_minimum_size = Vector2(0, 38)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "  " + (c.nombre if leido else "— — —")
	b.disabled = not leido
	# (06/11) SU LIBRO a la izquierda del nombre, a tamaño real (32 px) y nitido. El que no has leido no lo
	# enseña: la gracia de la coleccion es no saber que te falta.
	if leido:
		var tex: Texture2D = GachaBanner.LibrosPixel.textura(c.tomo_id)
		if tex != null:
			b.icon = tex
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if leido:
		b.add_theme_color_override("font_color", MenuScaffold.AMBAR
			if c.es_grimorio() else Color(0.86, 0.89, 0.94))
		b.pressed.connect(_ver_libro.bind(c))
	# EL LIBRO ABIERTO, MARCADO. Con veinticuatro botones iguales y el texto a la derecha, no habia
	# forma de saber cual de ellos estabas leyendo: pulsabas uno, cambiaba el panel y la lista se
	# quedaba tal cual. El marco ambar es el mismo con el que se marca el retrato elegido y la celda
	# del inventario, asi que no hay que aprenderse nada nuevo.
	if leido and _libro_abierto == c:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.13, 0.08, 1.0)
		sb.border_color = MenuScaffold.AMBAR
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		# LOS TRES ESTADOS o el marco se cae al pasar el raton por encima, que es justo cuando lo
		# estas mirando: el tema repone con su gris cualquiera que no se sobreescriba.
		for estado in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(estado, HudEstilo.a_pixel(sb))
	grid.add_child(b)


func _ver_libro(c: ConsumableData) -> void:
	_libro_abierto = c
	_menu._rebuild()


var _libro_abierto: ConsumableData = null


func _pintar_tecnicas(pj: PersonajeData, arma: Resource) -> void:
	var lleva: bool = _la_lleva(pj, arma)
	# Solo "TÉCNICAS": el nombre del arma ya esta arriba, en grande, y repetirlo en la misma pantalla
	# gasta una linea para no decir nada nuevo.
	MenuScaffold.titulo(_menu._lista, "TÉCNICAS", 14)
	MenuScaffold._TPiezasMenu.nota(_menu._lista, ("%s lleva esta arma: lo que aprenda aquí lo usa ya." % pj.nombre)
		if lleva else ("No hace falta llevar el arma puesta para aprender sus técnicas, "
		+ "pero sí para usarlas."))
	var tecnicas: Array = _menu._tecnicas()
	if tecnicas.is_empty():
		# Las columnas se apuntan TAMBIEN sin rejilla (ver taller_menu.grid_detail): si no, el
		# 'resized' siguiente pide otro rebuild, que vuelve a no pintar, y la pantalla se repinta sin
		# parar dentro del mismo fotograma. Un arma sin tecnicas propias colgaria el juego.
		_cols_pintadas = _columnas()
		MenuScaffold._TPiezasMenu.nota(_menu._lista, "Esta arma no tiene técnicas propias.")
		return
	_menu._sel = clampi(_menu._sel, 0, tecnicas.size() - 1)
	# EN DOS COLUMNAS. Cada arma trae hoy cinco o seis tecnicas y en una sola columna ya llegaban
	# abajo del todo; segun se vayan añadiendo, la lista empezaria con scroll -- y una lista de la
	# que solo se ve media no deja comparar, que es justo lo que uno viene a hacer aqui.
	#
	# Una sola columna cuando no hay ancho (movil en vertical): a menos de ANCHO_DOS px, dos celdas
	# dejan el nombre y el estado pisandose.
	var grid := GridContainer.new()
	grid.columns = _columnas()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._lista.add_child(grid)
	_cols_pintadas = grid.columns
	for i in tecnicas.size():
		_fila_tecnica(grid, pj, tecnicas[i], i)


# Cuantas columnas caben AHORA. Se mide en vez de fijarlo porque el ancho depende de la ventana (y
# en movil, de la orientacion), igual que en la rejilla del inventario.
const ANCHO_DOS := 520.0

func _columnas() -> int:
	var ancho: float = _menu._lista.size.x
	if ancho <= 1.0:
		ancho = Mod.ANCHO_LISTA_MIN   # primera pasada: aun no esta colocado
	return 2 if ancho >= ANCHO_DOS else 1


# Repintar SOLO si cambia el numero de columnas. Sin el guardia, cada pixel de resize dispara un
# rebuild entero y arrastrar el borde de la ventana se vuelve un tiron.
var _cols_pintadas: int = 0

func _on_lista_redimensionada() -> void:
	if not _menu._root.visible:
		return
	# EL ARBOL se estira al ancho (ver ArbolUI): si la columna cambia de ancho, se repinta.
	if _menu._tab == Mod.TAB_ARBOL or _menu._tab == Mod.TAB_ARBOL_MAGIA:
		var sc: Control = _menu._lista.get_parent() as Control
		if _menu._arbol_ui != null and sc != null and absf(sc.size.x - 16.0 - _menu._arbol_ui.ancho_pintado) > 24.0:
			_menu._rebuild()
		return
	if _columnas() == _cols_pintadas:
		return
	_menu._rebuild()


func _fila_tecnica(grid: GridContainer, pj: PersonajeData, ab: AbilityData, i: int) -> void:
	var b := TooltipButton.new()   # tooltip multilinea: el de Godot no parte lineas
	b.custom_minimum_size = Vector2(0, MenuScaffold._TRejillas.ALTO_BOTON)
	# Que las dos columnas midan lo mismo: sin esto cada boton pide el ancho de SU texto y la rejilla
	# sale con una columna gorda y otra flaca segun lo largo que sea el nombre de la primera tecnica.
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	MenuScaffold._TPiezasMenu.siempre_una(b)
	b.button_pressed = (i == _menu._sel)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 0)
	# (27/11, el jefe) LO QUE PIDE EN LA OTRA MANO, delante del nombre (escudo mediano, rodela, mano libre: los pinta la
	# fuente de iconos). Antes de comprarla, que se vea con que se puede usar.
	var req: String = ab.iconos_requisito()
	b.text = "  " + (req + " " if req != "" else "") + ab.nombre
	b.tooltip_text = ab.resumen(Game.saber.manos_de(ab, pj), false, null, Game.saber.tier_de(ab, pj))
	if req != "":
		b.tooltip_text = ab.texto_requisito() + "\n\n" + b.tooltip_text
	if ab.descripcion != "":
		b.tooltip_text += "\n\n" + ab.descripcion
	b.pressed.connect(_menu._pick.bind(i))
	grid.add_child(b)

	# EL ESTADO, pegado al borde derecho del mismo boton. Va dibujado y no en otra etiqueta porque
	# un Label encima de un Button se come el clic y la fila dejaria de poder elegirse.
	var estado: String = _estado_de(pj, ab)
	var col: Color = _color_estado(pj, ab)
	b.draw.connect(func() -> void:
		var f: Font = b.get_theme_font(&"font")
		var an: float = f.get_string_size(estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		b.draw_string(f, Vector2(b.size.x - an - 12.0, b.size.y * 0.5 + 5.0), estado,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col))


func _estado_de(pj: PersonajeData, ab: AbilityData) -> String:
	if ab.inicial:
		return "viene con el arma"
	if Game.saber.habilidad_desbloqueada(ab, pj):
		return "ya la sabe"
	if not Game.tienda.puede_pagar(ab.precio):
		return "te faltan %d" % (ab.precio - Game.money)
	return "%d monedas" % ab.precio


func _color_estado(pj: PersonajeData, ab: AbilityData) -> Color:
	if ab.inicial or Game.saber.habilidad_desbloqueada(ab, pj):
		return VERDE
	return GRIS if not Game.tienda.puede_pagar(ab.precio) else Mod.AMBAR


# LA FICHA de la tecnica elegida, con su boton. Todo sale de resumen(), asi que tocar un numero en
# el .tres se ve aqui sin escribir nada (ver AbilityData.resumen).
func _pintar_ficha(pj: PersonajeData) -> void:
	var tecnicas: Array = _menu._tecnicas()
	if tecnicas.is_empty() or _menu._sel < 0 or _menu._sel >= tecnicas.size():
		return
	var ab: AbilityData = tecnicas[_menu._sel]
	MenuScaffold.titulo(_menu._content, String(ab.nombre), 17)
	# (27/11, el jefe) LO QUE PIDE EN LA OTRA MANO y, si con lo que lleva ahora no le saldria, el aviso en rojo.
	if ab.iconos_requisito() != "":
		var lr := Label.new()
		lr.text = ab.iconos_requisito() + "  " + ab.texto_requisito()
		lr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lr.add_theme_color_override("font_color", Color(0.67, 0.8, 1.0))
		_menu._content.add_child(lr)
		if not ab.vale_con_otra_mano(pj.equipped_off):
			var la := Label.new()
			la.text = ("Ahora no lleva nada en la otra mano" if pj.equipped_off == null
				else "Ahora lleva %s en la otra mano" % _otra_mano_txt(pj)) + ": así esta técnica no le sale en combate."
			la.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			la.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
			_menu._content.add_child(la)
	if ab.has_method("es_area"):
		MenuScaffold._TPiezasMenu.fila(_menu._content, "Alcance", "Área" if ab.es_area() else "Individual")
	var l := Label.new()
	l.text = ab.resumen(Game.saber.manos_de(ab, pj), false, null, Game.saber.tier_de(ab, pj))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._content.add_child(l)
	if ab.descripcion != "":
		MenuScaffold._TPiezasMenu.nota(_menu._content, ab.descripcion)
	var pie: VBoxContainer = MenuScaffold.pie(_menu._content)   # el boton y por que no se puede, siempre a la vista

	var sabida: bool = ab.inicial or Game.saber.habilidad_desbloqueada(ab, pj)
	var fuera: bool = Game.encargos_grupo.esta_de_encargo(pj)
	if fuera:
		MenuScaffold._TPiezasMenu.nota(pie, "%s está de encargo: volverá cuando recojas el encargo." % pj.nombre)
	elif sabida:
		MenuScaffold._TPiezasMenu.nota(pie, ("%s ya se la sabe. Los %d huecos se ordenan en su ficha "
			+ "[C], arrastrando.") % [pj.nombre, Game.saber.MAX_HABILIDADES])
	elif not Game.tienda.puede_pagar(ab.precio):
		MenuScaffold._TPiezasMenu.nota(pie, "Te faltan %d monedas." % (ab.precio - Game.money))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	pie.add_child(fila)
	var texto: String = "Ya la sabe" if sabida else "Aprender por %d" % ab.precio
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, texto, _aprender.bind(ab), true,
		not sabida and not fuera and Game.tienda.puede_pagar(ab.precio))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Con los dedos no hay "pasar el raton por encima", asi que la ficha completa necesita su boton.
	MenuScaffold.info(fila, b, String(ab.nombre))


func _aprender(ab: AbilityData) -> void:
	var pj: PersonajeData = _menu._pj()
	if _menu._de_encargo_avisa(pj):
		return
	var ok: bool = await Net.ficha.hacer("saber.aprender_habilidad", [ab, pj])   # (04/12) lo hace la sala
	if not is_instance_valid(_menu) or not _menu.is_inside_tree():
		return
	if not ok:
		_menu._aviso = Net.ficha.motivo() if Net.ficha.motivo() != "" else "No te llega el dinero."
		_menu._aviso_ok = false
		_menu._rebuild()
		return
	# APRENDER LA PONE SOLA si le cabe (lo hace Game.saber.aprender_habilidad, igual que un grimorio con
	# las magias). El aviso dice cual de las dos cosas ha pasado: pagar por una tecnica y que no
	# aparezca en ningun sitio es lo que hace pensar que se ha perdido.
	if Game.saber.habilidades_con_huecos(pj).has(ab):
		_menu._aviso = "%s aprende %s y se la prepara." % [pj.nombre, ab.nombre]
	else:
		_menu._aviso = "%s aprende %s, pero tendrá que colocarla en su ficha [C]." % [pj.nombre, ab.nombre]
	_menu._aviso_ok = true
	Sonido.menus.pedir("habilidad_aprender")
	_menu._rebuild()


# Lo que lleva en la otra mano, dicho para el aviso de la ficha.
func _otra_mano_txt(pj: PersonajeData) -> String:
	var off = pj.equipped_off
	if off == null:
		return "la mano libre"
	if off is ShieldData:
		return String(AbilityData.NOMBRE_TAMANO.get(int((off as ShieldData).tamano), "un escudo"))
	return String(off.nombre) if "nombre" in off else "algo"


# ¿Lleva puesta ESTA arma (la plantilla, no la copia)? Ver _pintar_armas.
func _la_lleva(pj: PersonajeData, arma: Resource) -> bool:
	var ruta: String = String(arma.resource_path)
	for it in [pj.equipped_main, pj.equipped_off]:
		if it != null and Game.plantillas_item.ruta_base_de(it) == ruta:
			return true
	return false
