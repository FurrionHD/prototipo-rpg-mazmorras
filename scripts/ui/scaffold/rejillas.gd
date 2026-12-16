# ============================================================
# STEPPER Y REJILLAS: tramos, probabilidades, rejilla de objetos y la perezosa
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# ALTO DE UN BOTON DE MENU. 44 es el minimo que se acierta con un pulgar, y ya era la medida de las
# pestañas y de las celdas de la cuadricula; lo que pasaba es que cada menu se inventaba la suya para
# los botones sueltos (32 en la tienda, 34 en el pescador, 36 en el crafteo) y quedaban finos justo
# donde hay que pulsar. Va tambien en escritorio: dos medidas del mismo menu no las quiere nadie.
const ALTO_BOTON := 44.0



# Stepper editable: −  [ n ]  +  con el numero ESCRIBIBLE (no solo con los botones). −/+ y escribir +
# Enter (o salir del campo) actualizan el numero, CAPADO a [minv, maxv]. Si `on_set` es valido, se
# llama con el nuevo valor en cada cambio (para guardar en la seleccion y rebuildear: OJO, que ese
# on_set NO rebuildee si el valor no cambia, o focus_exited durante el rebuild se realimenta).
# Si maxv <= minv no hay nada que elegir: todo va disabled (gris). DEVUELVE el LineEdit, para los
# casos (refinar) que leen la cantidad en el momento de pulsar "Crear" en vez de guardarla.
#
# LO ESCRITO VALE AL MOMENTO, sin Enter. Antes solo se leia con Enter o al salir del campo, y los botones
# de accion (Vender, Comprar...) no cogen el foco: escribias 40, pulsabas Vender y vendias el numero
# viejo. Ahora cada tecla avisa: a `al_escribir` si se pasa, y si no a `on_set`. Quien REPINTA el panel
# en su on_set tiene que pasar `al_escribir` (que solo guarde): repintar a cada tecla destruye el campo
# y te echa de el a mitad de escribir.
static func stepper(parent: Node, valor: int, minv: int, maxv: int, on_set: Callable = Callable(),
		al_escribir: Callable = Callable()) -> LineEdit:
	var vacio: bool = maxv <= minv
	var v: int = clampi(valor, minv, maxv) if not vacio else minv
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 4)

	var campo := LineEdit.new()
	var menos := Button.new()
	var mas := Button.new()

	var aplicar := func(nuevo: int) -> void:
		# Si el campo se esta destruyendo, callar. Su focus_exited salta EN MITAD del vaciado del
		# panel (al sacarlo del arbol pierde el foco), y avisar entonces reconstruye el menu por
		# dentro de su propia reconstruccion: el panel salia pintado dos veces. Ademas escribiria el
		# valor viejo encima de la seleccion que acabas de elegir con el Auto. Ver vaciar().
		if Mod.muriendo(campo):
			return
		var c: int = clampi(nuevo, minv, maxv)
		campo.text = str(c)
		menos.disabled = vacio or c <= minv
		mas.disabled = vacio or c >= maxv
		if on_set.is_valid():
			on_set.call(c)

	# −, el numero y + a tamaño de DEDO (44). Eran de 30 de ancho y sin alto minimo: en movil se
	# fallaba mas de lo que se acertaba, y este es el control que mas se repite del juego (comprar,
	# vender, fabricar, refinar, depositar).
	menos.text = "−"
	menos.custom_minimum_size = Vector2(ALTO_BOTON, ALTO_BOTON)
	menos.disabled = vacio or v <= minv
	menos.focus_mode = Control.FOCUS_NONE
	menos.pressed.connect(func() -> void: aplicar.call(int(campo.text) - 1))
	caja.add_child(menos)

	campo.text = str(v)
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.custom_minimum_size = Vector2(72, ALTO_BOTON)
	campo.add_theme_font_size_override("font_size", 18)
	campo.editable = not vacio
	campo.select_all_on_focus = true
	campo.max_length = 6
	campo.text_submitted.connect(func(t: String) -> void: aplicar.call(int(t)))
	campo.focus_exited.connect(func() -> void: aplicar.call(int(campo.text)))
	campo.text_changed.connect(func(t: String) -> void:
		if Mod.muriendo(campo):
			return
		var s: String = t.strip_edges()
		# Vacio o a medias ("", "-"): aun estas escribiendo, no se toca nada.
		if not s.is_valid_int():
			return
		var c: int = clampi(int(s), minv, maxv)
		# Por ENCIMA del maximo se corrige en el campo (no tienes mas). Por debajo NO: borrar para escribir
		# otra cifra pasa por numeros pequeños, y reescribirlos te pisaria lo que tecleas.
		if int(s) > maxv:
			campo.text = str(c)
			campo.caret_column = campo.text.length()
		menos.disabled = vacio or c <= minv
		mas.disabled = vacio or c >= maxv
		var avisar: Callable = al_escribir if al_escribir.is_valid() else on_set
		if avisar.is_valid():
			avisar.call(c))
	caja.add_child(campo)

	mas.text = "+"
	mas.custom_minimum_size = Vector2(ALTO_BOTON, ALTO_BOTON)
	mas.disabled = vacio or v >= maxv
	mas.focus_mode = Control.FOCUS_NONE
	mas.pressed.connect(func() -> void: aplicar.call(int(campo.text) + 1))
	caja.add_child(mas)

	parent.add_child(caja)
	return campo


# Parte una lista de valores (uno por PIEZA de una tanda) en tramos de piezas consecutivas que
# valen lo mismo. Con lotes por pieza, una tanda de 8 platos puede tener 8 probabilidades distintas
# y pintarlas una a una llena el panel; casi siempre son dos o tres tramos ("las 3 primeras al 25%,
# las 4 siguientes al 12%"), que es como se lee de un vistazo.
# Devuelve [{desde, hasta, i}] en base 1 (`i` = indice del primero del tramo, base 0).
static func tramos_iguales(claves: Array) -> Array:
	var out: Array = []
	for i in claves.size():
		if not out.is_empty() and str(claves[i]) == str(claves[int(out[out.size() - 1]["i"])]):
			out[out.size() - 1]["hasta"] = i + 1
		else:
			out.append({"desde": i + 1, "hasta": i + 1, "i": i})
	return out


# "Pieza 3" o "Piezas 1-3", segun el tramo. `nombre` para decir plato/poción/pieza en su oficio.
static func etiqueta_tramo(tramo: Dictionary, nombre: String = "Pieza", plural: String = "Piezas") -> String:
	var d: int = int(tramo["desde"])
	var h: int = int(tramo["hasta"])
	return "%s %d" % [nombre, d] if d == h else "%s %d-%d" % [plural, d, h]


# ------------------------------------------------------------
#  REJILLA DE PROBABILIDADES POR PIEZA (tandas)
#  La usan los tres oficios que fabrican de varias en varias: forjar (armas/armaduras), forjar
#  herramientas y coser mochilas. Una COLUMNA por tramo de piezas que salen iguales y una FILA por
#  rareza; apiladas en tablas sueltas, una tanda de catorce piezas eran catorce tablas.
# ------------------------------------------------------------

# `cabeceras` = lo que va encima de cada columna (los numeros de pieza: "1-3", "4"...).
# `filas` = [{etiqueta, color (Variant), valores: Array[String], extra: String}], una por rareza (o
# por lo que sea). Las celdas con GUION se pintan apagadas: es "esto no puede salir", no un cero.
#
# `extra` es la ULTIMA columna, la que dice QUE DA esa rareza ("afinidad +13, -1 golpe", "+29 de
# carga"). Va aqui dentro y no en una tabla aparte debajo: separada, la lista de rarezas salia dos
# veces en la misma pantalla. Si ninguna fila trae extra, esa columna es el hueco que empuja las
# demas a la izquierda.
#
# La letra se encoge con el numero de columnas porque el panel de detalle NO tiene scroll horizontal
# (ver construir): esto tiene que caber si o si. Medido a su ancho real (498 px): 14 columnas a
# letra 9 son 460 px, y 20 ya se salen -- por eso quien llama agrupa antes de pasarse de doce.
const GUION := "—"

static func rejilla_probs(vb: VBoxContainer, etiqueta_izq: String, cabeceras: Array,
		filas: Array, cabecera_extra: String = "", ancho_disp: float = 0.0) -> void:
	var n: int = cabeceras.size()
	if n <= 0:
		return
	# El tamaño MAS GRANDE que quepa, no uno fijo por numero de columnas: la pestaña de forjar tiene
	# el panel a 498 px (comparte fila con la cuadricula de piezas) pero herramientas y mochilas lo
	# tienen entero, 848, y ahi encoger la letra por tener siete columnas no venia a cuento.
	# Sin ancho (primer pintado, aun sin layout) se asume el panel estrecho, que es el que aprieta.
	var libre: float = ancho_disp if ancho_disp > 100.0 else 498.0
	if cabecera_extra != "":
		libre -= 150.0   # la columna de "aporta"
	var tam: int = 10
	var ancho_nombre: int = 88
	var ancho_col: int = 38
	# Ancho de columna FIJO y corto a proposito: las columnas van pegadas entre si y a la izquierda,
	# no repartidas por todo el panel (con tres, media pantalla se iba en huecos y no se comparaban).
	for opcion in [[14, 110, 52], [12, 96, 46]]:
		if float(int(opcion[1]) + n * (int(opcion[2]) + 4)) <= libre:
			tam = int(opcion[0])
			ancho_nombre = int(opcion[1])
			ancho_col = int(opcion[2])
			break

	var grid := GridContainer.new()
	# Una columna de mas al final: un hueco vacio que se come el ancho sobrante y empuja el resto a
	# la izquierda. Sin ella, el grid reparte el sobrante entre las columnas de datos.
	grid.columns = 2 + n
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_celda(grid, etiqueta_izq, ancho_nombre, tam, Mod.GRIS, false)
	for c in cabeceras:
		_celda(grid, str(c), ancho_col, tam, Color(0.7, 0.8, 0.95), true)
	_ultima(grid, cabecera_extra, tam, Mod.GRIS)
	for f in filas:
		var fila: Dictionary = f
		_celda(grid, str(fila.get("etiqueta", "")), ancho_nombre, tam, fila.get("color"), false)
		for v in (fila.get("valores", []) as Array):
			var txt: String = str(v)
			_celda(grid, txt, ancho_col, tam, Mod.GRIS if txt == GUION else fila.get("color"), true)
		_ultima(grid, str(fila.get("extra", "")), tam, fila.get("color"))
	vb.add_child(grid)


# La ultima columna: el texto de "que da" esta rareza, o (si viene vacio) el hueco que se lleva el
# ancho sobrante para que las columnas de numeros queden juntas y a la izquierda.
static func _ultima(grid: GridContainer, txt: String, tam: int, color: Variant) -> void:
	if txt == "":
		_relleno(grid)
		return
	var l := Label.new()
	l.text = "   " + txt
	l.add_theme_font_size_override("font_size", tam)
	if color is Color:
		l.add_theme_color_override("font_color", color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	grid.add_child(l)


# Una celda de la rejilla. `derecha` = las cifras, alineadas a la derecha para que las columnas se
# lean como una tabla; el resto (nombres) a la izquierda con su ancho minimo. Las cifras NO expanden:
# con expand, tres columnas se repartian el panel entero y quedaban a media pantalla unas de otras.
static func _celda(grid: GridContainer, txt: String, ancho: int, tam: int, color: Variant,
		derecha: bool) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", tam)
	if color is Color:
		l.add_theme_color_override("font_color", color)
	if ancho > 0:
		l.custom_minimum_size = Vector2(ancho, 0)
	if derecha:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.clip_text = true
	grid.add_child(l)


# La celda vacia del final de cada fila: se lleva el ancho que sobra.
static func _relleno(grid: GridContainer) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(c)


# Parte una tanda de `piezas` en tramos por su calidad de material, agrupando las que darian la MISMA
# columna. Si aun asi salen mas de `tope` columnas, redondea mas grueso (de 1 en 1 por ciento a 5,
# 10, 20...) hasta que quepan: mas alla de una docena ni encogiendo la letra entra, y comparar veinte
# columnas de tres digitos tampoco se lee.
static func tramos_por_calidad(materiales: Array, tope: int) -> Array:
	var tramos: Array = []
	for paso in [1, 2, 5, 10, 20, 50]:
		var claves: Array = []
		for m in materiales:
			claves.append(roundi(float(m) * 100.0 / float(paso)))
		tramos = tramos_iguales(claves)
		if tramos.size() <= tope:
			break
	return tramos


# La cabecera de una columna: solo los NUMEROS de pieza ("1-3", "14"). La palabra "pieza" se dice una
# vez, en la esquina de la izquierda.
static func numeros_tramo(tramo: Dictionary) -> String:
	var d: int = int(tramo["desde"])
	var h: int = int(tramo["hasta"])
	return str(d) if d == h else "%d-%d" % [d, h]



# ============================================================
#  LA CARA NUEVA (rework del inventario)
#  Todo lo que hay de aqui abajo es AÑADIDO y no lo llama nadie salvo quien ya este migrado. Se
#  monto asi a proposito: cuadricula() la llaman 15 veces desde 8 menus, y darle el aspecto nuevo
#  ahi dentro habria cambiado la tienda, el herrero, el peletero y el hogar de golpe y sin verlos.
#  Los menus se van pasando de uno en uno, mirando cada uno.
# ============================================================

# REJILLA DE OBJETOS: la cuadricula de celdas del inventario (ver celda_objeto.gd), que sustituye a
# la de botones de texto. La diferencia no es de adorno -- en la de texto habia que LEER el nombre de
# cada monton para encontrar algo, y con 40 montones eso es barrer la pantalla palabra por palabra.
# Con celdas, el color dice la calidad y la forma dice la clase, asi que se busca con el ojo.
#
# 'piezas' es una lista de diccionarios, uno por celda:
#     item     el objeto (lo pinta IconoItem)
#     pie      lo que va en la banda de abajo: "x12", "Casco", "" si no lleva nada
#     marca    la etiqueta de esquina: quien lo lleva, "PUESTA"
#     tooltip  el texto largo (el nombre entero, la ficha corta)
#     activo   false = apagada y no responde
#     tenue    true = se VE apagada pero responde (lo que se mira pero no se puede hacer)
#     plus     OPCIONAL: el +N de la esquina. Sin ponerlo, la celda lo saca del propio objeto (que
#              es lo que se quiere casi siempre); un 0 lo apaga en esa pantalla.
#
# Van en un diccionario y no en cuatro arrays paralelos por lo mismo que colores_de(): cuatro listas
# que hay que mantener alineadas a mano se descuelgan en cuanto alguien filtra una de ellas.
#
# 'estirar' = false: las celdas NUNCA se estiran (se quedan de 'lado' x 'lado'), aunque la fila vaya llena.
# Lo usan las rejillas estrechas (el cofre, con dos columnas), donde el hueco sobrante es casi una celda.
static func rejilla_objetos(vb: VBoxContainer, piezas: Array, sel: int, pulsado: Callable,
		columnas: int = 8, lado: float = 96.0, estirar: bool = true) -> void:
	var grid := GridContainer.new()
	grid.columns = maxi(1, columnas)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.set_meta(META_SEL_REJILLA, sel)   # la seleccion VIVA (ver marcar_en_rejilla)
	vb.add_child(grid)
	# LAS QUE SE VEN, YA; EL RESTO, EN LOS FOTOGRAMAS SIGUIENTES. Crear seiscientas celdas de golpe (el
	# baul lleno) eran ~100 ms de cambio de pestaña, y a la vez solo caben unas cuarenta en pantalla:
	# esas salen en el acto y las de abajo se van creando de tanda en tanda, fuera de la vista. Para
	# cuando bajas con el scroll ya estan.
	var de_golpe: int = mini(piezas.size(), maxi(1, columnas) * CELDAS_FILAS_AL_ABRIR)
	# CON MENOS OBJETOS QUE COLUMNAS, las celdas NO se estiran. Con la fila llena, el hueco que sobra se
	# reparte entre todas y no se nota; con una sola mochila, esa celda se quedaba con todo el hueco y
	# salia el doble de ancha que de alta, en vez de cuadrada como las demas.
	grid.set_meta(META_ESTIRAR_REJILLA, estirar and piezas.size() >= maxi(1, columnas))
	for i in de_golpe:
		_celda_de_rejilla(grid, piezas[i], i, sel, pulsado, lado)
	if de_golpe >= piezas.size():
		return
	var por_tanda: int = maxi(1, columnas) * CELDAS_FILAS_POR_TANDA
	var scroll: ScrollContainer = _scroll_de(vb)
	if scroll == null:
		_resto_de_rejilla(grid, piezas, de_golpe, sel, pulsado, lado, por_tanda)
		return
	# DENTRO DE UN SCROLL, EL RESTO SOLO CUANDO SE VA A VER. Con el baul lleno (702 montones) crear las
	# de abajo aunque nadie bajara eran 14 fotogramas de +4-6 ms cada uno. Ahora un ESPACIADOR ocupa el
	# alto de las filas que faltan (la barra del scroll ya mide la lista entera) y se van creando tandas
	# al acercarse al borde de abajo; el espaciador encoge lo mismo que crece la rejilla, asi que el
	# scroll no salta. Se crean y NO se reciclan: el hijo i de la rejilla sigue siendo la pieza i (lo
	# usan marcar_en_rejilla, los arrastres del hogar y las pruebas).
	var hueco := Control.new()
	hueco.name = "HuecoRejilla"
	hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hueco)
	vb.move_child(hueco, grid.get_index() + 1)
	grid.set_meta(META_HUECO_REJILLA, hueco)
	_rejilla_perezosa(grid, hueco, scroll, piezas, de_golpe, sel, pulsado, lado, por_tanda)


const CELDAS_FILAS_AL_ABRIR := 8    # filas que se crean en el acto (una pantalla y algo)
const META_SEL_REJILLA := "rejilla_sel"
const META_ESTIRAR_REJILLA := "rejilla_estirar"


# CAMBIAR LA SELECCION SIN REHACER LA REJILLA. Devuelve false si en 'vb' no hay rejilla que marcar (y
# entonces toca pintarla con rejilla_objetos).
#
# Existe por el SCROLL: rehacer la rejilla al pulsar una celda la dejaba sin altura un instante (las
# filas de abajo se crean a tandas, ver _resto_de_rejilla), el ScrollContainer se recolocaba arriba del
# todo y pulsar algo de muy abajo te subia al principio de la lista. Asi la rejilla no se toca.
static func marcar_en_rejilla(vb: VBoxContainer, sel: int) -> bool:
	if vb == null:
		return false
	for h in vb.get_children():
		if h is GridContainer and not Mod.muriendo(h):
			h.set_meta(META_SEL_REJILLA, sel)   # las celdas que aun esten por crear, con la nueva
			var i: int = 0
			for c in h.get_children():
				if c is BaseButton:
					# button_pressed (no set_pressed_no_signal): emite 'toggled', que es lo que repinta la celda.
					(c as BaseButton).button_pressed = (i == sel)
				i += 1
			return true
	return false
const CELDAS_FILAS_POR_TANDA := 6   # y las que se añaden en cada fotograma despues


static func _resto_de_rejilla(grid: GridContainer, piezas: Array, desde: int, sel: int,
		pulsado: Callable, lado: float, por_tanda: int) -> void:
	var i: int = desde
	while i < piezas.size():
		await grid.get_tree().process_frame
		# La rejilla puede haberse ido mientras tanto (cambias de pestaña a media carga): se para.
		if not is_instance_valid(grid) or not grid.is_inside_tree() or Mod.muriendo(grid):
			return
		var hasta: int = mini(piezas.size(), i + por_tanda)
		while i < hasta:
			_celda_de_rejilla(grid, piezas[i], i, sel, pulsado, lado)
			i += 1


const META_HUECO_REJILLA := "rejilla_hueco"
const CELDAS_FILAS_MARGEN := 2   # filas de mas por debajo de la vista: al bajar ya estan


# El ScrollContainer que contiene a 'n' (o null).
static func _scroll_de(n: Node) -> ScrollContainer:
	var p: Node = n
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	return p as ScrollContainer


# Sondeo por fotograma (sin señales: muere con la rejilla). Una tanda por fotograma como mucho, asi
# que arrastrar la barra al fondo es lo mismo que antes: tandas seguidas.
static func _rejilla_perezosa(grid: GridContainer, hueco: Control, scroll: ScrollContainer,
		piezas: Array, desde: int, sel: int, pulsado: Callable, lado: float, por_tanda: int) -> void:
	var cols: int = maxi(1, grid.columns)
	var alto_fila: float = lado + float(grid.get_theme_constant("v_separation"))
	var i: int = desde
	var recien: bool = false
	hueco.custom_minimum_size.y = ceilf(float(piezas.size() - i) / cols) * alto_fila
	while i < piezas.size() or recien:
		await grid.get_tree().process_frame
		if not is_instance_valid(grid) or not grid.is_inside_tree() or Mod.muriendo(grid) \
				or not is_instance_valid(hueco) or not is_instance_valid(scroll):
			return
		# LA TANDA DE ANTES, A PINTAR. Una celda que nace con el scroll quieto intenta pintarse antes de que la
		# rejilla la coloque, se ve "fuera de la vista" y se apunta a esperar un movimiento del scroll que no llega
		# (ver CeldaObjeto._apuntarse): ya colocada, se la avisa aqui.
		if recien:
			recien = false
			CeldaObjeto._despertar(scroll)
			if i >= piezas.size():
				break
		if not grid.is_visible_in_tree():
			continue
		# Lo que falta de rejilla por debajo del borde de abajo de la vista, en pixeles de la rejilla.
		var escala: float = grid.get_global_transform().get_scale().y
		var falta: float = (grid.get_global_rect().end.y - scroll.get_global_rect().end.y) / maxf(0.001, escala)
		if falta > alto_fila * CELDAS_FILAS_MARGEN:
			continue
		var hasta: int = mini(piezas.size(), i + por_tanda)
		while i < hasta:
			_celda_de_rejilla(grid, piezas[i], i, sel, pulsado, lado)
			i += 1
		recien = true
		hueco.custom_minimum_size.y = ceilf(float(piezas.size() - i) / cols) * alto_fila
	if is_instance_valid(hueco):
		hueco.queue_free()
	if is_instance_valid(grid):
		grid.remove_meta(META_HUECO_REJILLA)


static func _celda_de_rejilla(grid: GridContainer, p: Dictionary, i: int, sel: int,
		pulsado: Callable, lado: float) -> void:
	var c := CeldaObjeto.new()
	c.custom_minimum_size = Vector2(lado, lado)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if bool(grid.get_meta(META_ESTIRAR_REJILLA, true)) 		else Control.SIZE_FILL
	# La seleccion se lee de la rejilla y no de 'sel': una celda creada a tandas despues de cambiar la
	# seleccion (ver marcar_en_rejilla) tiene que salir con la de ahora.
	c.button_pressed = (i == int(grid.get_meta(META_SEL_REJILLA, sel)))
	c.tooltip_text = String(p.get("tooltip", ""))
	c.tenue = bool(p.get("tenue", false))
	if bool(p.get("activo", true)):
		Mod._TPiezasMenu.siempre_una(c)   # pulsar la elegida no la quita
		c.pressed.connect(pulsado.bind(i))
	else:
		c.disabled = true
	grid.add_child(c)
	# DESPUES de meterla en el arbol: configurar() repinta, y repintar un nodo suelto no sirve
	# de nada porque aun no tiene tamaño (ver el guardia de _draw).
	c.configurar(p.get("item") as Resource, String(p.get("pie", "")), String(p.get("marca", "")),
		int(p.get("plus", -1)))
