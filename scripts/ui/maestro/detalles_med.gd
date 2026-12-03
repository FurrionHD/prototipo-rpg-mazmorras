# ============================================================
# PROBABILIDADES Y DETALLES: la tabla, el modal, el reparto y el historial con su paginador
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Libros = preload("res://scripts/core/libros.gd")
const GachaBanner = preload("res://scripts/ui/gacha_banner.gd")
const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# Los tochos que pueden caer. Del manifiesto y no de escanear la carpeta, por lo mismo que los
# grimorios: en el .exe un escaneo de res:// no es de fiar (ver Libros).
func _pool_tochos() -> Array:
	var out: Array = []
	for ruta in Libros.TOCHOS:
		var c: ConsumableData = _menu._cargar(ruta) as ConsumableData
		if c != null:
			out.append(c)
	return out


# 20000 -> "20.000". El punto de los miles, que es como se escriben aqui los precios.
func _con_puntos(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	var c: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return out


# LA TABLA. No lleva ni un numero escrito a mano: sale de Game.gacha.probs_grimorio con el pool y el
# personaje de verdad. Una pantalla de porcentajes copiada a mano es la que miente en cuanto alguien
# toca un peso, y encima nadie se entera hasta que se juega.
#
# Recibe el VBox DONDE pintar en vez de escribir en _lista: la misma tabla se enseña ahora dentro
# del modal de detalles, y duplicarla para cambiarle el destino era garantizar que una de las dos
# se quedase atras.
func _tabla_probs(pj: PersonajeData, vb: VBoxContainer) -> void:
	var pool: Array = _menu.biblioteca_med._pool_grimorios()
	if pool.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, "(no hay ningún grimorio en el repertorio)")
		return
	var probs: Dictionary = Game.gacha.probs_grimorio(pool, pj)

	# POR BANDA, no hechizo a hechizo: dieciseis lineas de porcentaje no se leen. Lo que se viene a
	# saber aqui es "cuanto cuesta un legendario", y eso es una fila por rareza.
	var por_banda := {}
	for s in probs:
		var r: int = int(s.rareza)
		var d: Dictionary = por_banda.get(r, {"total": 0.0, "cuantos": 0, "sabidos": 0})
		d["total"] = float(d["total"]) + float(probs[s])
		d["cuantos"] = int(d["cuantos"]) + 1
		if Game.saber.hechizos_sabidos(pj).has(s):
			d["sabidos"] = int(d["sabidos"]) + 1
		por_banda[r] = d

	var bandas: Array = por_banda.keys()
	bandas.sort()
	for r in bandas:
		var d2: Dictionary = por_banda[r]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		vb.add_child(fila)
		var nom := Label.new()
		nom.text = _menu.biblioteca_med._nombre_rareza(int(r))
		nom.add_theme_color_override("font_color", Upgrades.rareza_color(int(r)))
		nom.custom_minimum_size.x = 130
		fila.add_child(nom)
		var pct := Label.new()
		# El total de la BANDA y, entre parentesis, lo que sale CADA UNO: es la cuenta que hay que
		# ver junta, porque una banda gorda repartida entre muchos da hechizos individuales raros.
		pct.text = "%s %%   (cada uno, %s %%)" % [
			StatusEffects._TTextosEstado.num(float(d2["total"]) * 100.0), StatusEffects._TTextosEstado.num(float(d2["total"]) / float(d2["cuantos"]) * 100.0)]
		fila.add_child(pct)
		var cuantos := Label.new()
		var n: int = int(d2["cuantos"])
		cuantos.text = "  ·  %d %s" % [n, "hechizo" if n == 1 else "hechizos"] + (
			"  ·  %d ya sabidos" % int(d2["sabidos"]) if int(d2["sabidos"]) > 0 else "")
		cuantos.add_theme_color_override("font_color", MenuScaffold.GRIS)
		fila.add_child(cuantos)

	vb.add_child(HSeparator.new())
	MenuScaffold._TPiezasMenu.nota(vb, "Estas cuentas salen del reparto de verdad, no están escritas aquí: "
		+ "si cambia el reparto, cambia esta tabla.")


# ------------------------------------------------------------
#  EL MODAL DE DETALLES: dos pestañas, "Probabilidades" e "Historial".
#
#  Va SUPERPUESTO sobre la pantalla del maestro (hijo de _root, que es el Control de pantalla
#  completa del scaffold) y no como una seccion mas de la columna: lo que se consulta de vez en
#  cuando no puede quedarse ocupando el sitio de lo que se usa siempre.
#
#  Se monta y se destruye entero en cada apertura. Es una pantalla de consultar, sin estado que
#  conservar, y un panel que se esconde en vez de morir es un panel que se queda con datos viejos
#  el dia que alguien cambie de personaje con el abierto.
# ------------------------------------------------------------

const MODAL_TABS := ["Probabilidades", "Historial"]

var _modal: Control = null
var _modal_tab: int = 0

func _abrir_detalles() -> void:
	_modal_tab = 0
	_menu._hist_pagina = 0
	_montar_modal()


func _cerrar_detalles() -> void:
	if _modal != null:
		# SE SACA DEL ARBOL EN EL ACTO, y ademas se libera. queue_free() no borra hasta el final del
		# frame, asi que al cambiar de pestaña el modal viejo seguia dibujandose DEBAJO del nuevo: se
		# veian los dos superpuestos y medio pisados, con el titulo de uno asomando por detras del
		# otro. Con remove_child el sitio queda libre ya, y el queue_free solo se ocupa de la memoria.
		if _modal.get_parent() != null:
			_modal.get_parent().remove_child(_modal)
		_modal.queue_free()
		_modal = null


func _modal_abierto() -> bool:
	return _modal != null and is_instance_valid(_modal)


func _on_modal_tab(i: int) -> void:
	_modal_tab = i
	_montar_modal()


func _montar_modal() -> void:
	_cerrar_detalles()
	var pj: PersonajeData = _menu._pj()

	_modal = Control.new()
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# EL Z A TOPE, y no basta con ser el ultimo hijo. Los RETRATOS llevan dentro un MunecoJugador,
	# que va con z_as_relative = false y se reparte z_index de hasta 2048 para ordenar sus propias
	# capas (ver muneco_jugador.gd): con z absoluto, esas caras se dibujan por encima de CUALQUIER
	# Control de z 0 aunque este detras en el arbol. Sin esto, las cuatro cabezas salian flotando
	# sobre el panel y tapaban el titulo del modal.
	# 4096 es el tope que acepta Godot; pasarse no lo recorta, lo rechaza y deja el valor anterior.
	_modal.z_index = 4096
	_menu._root.add_child(_modal)

	# EL VELO. Ademas de oscurecer, COME LOS CLICS (MOUSE_FILTER_STOP): sin el se podia pulsar
	# "Meditar" a traves del modal, que es gastarse 2.000 monedas sin ver lo que sale.
	var velo := ColorRect.new()
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.color = Color(0, 0, 0, 0.6)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(velo)

	var panel := PanelContainer.new()
	panel.theme = MenuScaffold.tema()
	# POR MARGENES Y NO POR TAMAÑO FIJO. Con PRESET_CENTER y un custom_minimum_size, el panel se
	# queda anclado a su centro pero el CONTENIDO lo estira: la primera version tenia la pestaña
	# "Probabilidades" saliendose por el borde izquierdo y cortada a la mitad. Atado a los cuatro
	# lados, el que se tiene que apañar con el hueco es el contenido, que para eso lleva scroll.
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = MODAL_MARGEN_X
	panel.offset_right = -MODAL_MARGEN_X
	panel.offset_top = MODAL_MARGEN_Y
	panel.offset_bottom = -MODAL_MARGEN_Y
	_modal.add_child(panel)

	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 16)
	panel.add_child(margen)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margen.add_child(col)

	var cabecera := HBoxContainer.new()
	cabecera.add_theme_constant_override("separation", 8)
	col.add_child(cabecera)
	MenuScaffold._TPiezasMenu.pestanas(cabecera, MODAL_TABS, _modal_tab, _on_modal_tab, MODAL_TAB_ANCHO)
	var empuja := Control.new()
	empuja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(empuja)
	MenuScaffold._TPiezasMenu.boton(cabecera, "✕", _cerrar_detalles)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	scroll.add_child(vb)

	if _modal_tab == 0:
		_pintar_detalles_probs(pj, vb)
	else:
		_pintar_detalles_historial(vb)


# Lo que el modal deja ver de la pantalla de debajo, por lado. Sobre las unidades logicas de
# 1280x720 (ver project.godot) esto es un panel de 1040x580: casi toda la pantalla, como en el
# molde del que se copia. Deja el marco justo para que se siga entendiendo que hay algo detras.
const MODAL_MARGEN_X := 120.0
const MODAL_MARGEN_Y := 70.0
# Las pestañas del modal son mas anchas que las de 120 por defecto: "Probabilidades" no cabe.
const MODAL_TAB_ANCHO := 180


# PESTAÑA 1: que puede caer y con que probabilidad. Dos tablas, y en este orden a proposito:
# primero QUE CLASE de libro (que es el reparto que mas manda y el que nadie se espera: nueve de
# cada diez tiradas NO son un grimorio) y despues, dentro del grimorio, que rareza.
func _pintar_detalles_probs(pj: PersonajeData, vb: VBoxContainer) -> void:
	MenuScaffold.titulo(vb, "QUÉ PUEDE CAER", 14)
	MenuScaffold._TPiezasMenu.nota(vb, "Cada tirada saca un libro. Primero se decide de qué clase es:")
	_fila_reparto(vb, "Grimorio", Game.gacha.GACHA_P_GRIMORIO, "enseña un hechizo", Mod.AMBAR)
	_fila_reparto(vb, "Tomo de sabiduría", Game.gacha.GACHA_P_TOMO_SABIO, "da excelia mágica al leerlo",
		Mod._TBibliotecaMed.VERDE)
	_fila_reparto(vb, "Curiosidad", 1.0 - Game.gacha.GACHA_P_GRIMORIO - Game.gacha.GACHA_P_TOMO_SABIO,
		"para la biblioteca", Mod._TBibliotecaMed.GRIS)
	MenuScaffold._TPiezasMenu.nota(vb, "Las curiosidades que ya te has leído no vuelven a salir.")

	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "Y SI SALE GRIMORIO, DE QUÉ RAREZA", 14)
	MenuScaffold._TPiezasMenu.nota(vb, "Para %s. A cada uno le sale menos lo que ya se sabe." % pj.nombre)
	_tabla_probs(pj, vb)

	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "GARANTIZADOS", 14)
	# DERIVADO de la ficha del banner y recorriendo los escalones: escribirlos a mano aqui es la forma
	# clasica de que la pantalla siga prometiendo lo de antes cuando se muevan.
	var b: Dictionary = Game.gacha.banner(_menu._banner_idx)
	var cupo: int = int(b.get("cupo", 0))
	if cupo > 0:
		MenuScaffold._TPiezasMenu.nota(vb, "Este rito se abre %d veces en todo el mundo, y se acabó. "
			% cupo + "Las gaste quien las gaste: son del mundo, no de cada uno.")
		var g: int = int(b.get("cupo_garantiza", -1))
		if g >= 0:
			MenuScaffold._TPiezasMenu.nota(vb, "La última de las %d garantiza un grimorio %s o mejor."
				% [cupo, _menu.biblioteca_med._nombre_rareza(g).to_lower()])
		# LA BIENVENIDA, en el mismo sitio que la despedida: son las dos puntas del mismo cupo.
		var free: int = int(b.get("gratis", 0))
		if free > 0:
			var txt: String = ("La primera de las %d no cuesta nada" % cupo) if free == 1 \
				else ("Las %d primeras de las %d no cuestan nada" % [free, cupo])
			if int(b.get("gratis_garantiza", -1)) >= 0:
				txt += ", y cae grimorio seguro: la rareza ya es cosa del azar"
			MenuScaffold._TPiezasMenu.nota(vb, txt + ". Y también es del mundo: la regala el primero que se siente.")
	else:
		for r in Game.gacha._pity_por_rareza(b.get("pity", {})):
			MenuScaffold._TPiezasMenu.nota(vb, "Cada %d tiradas, un grimorio %s o mejor."
				% [int(b["pity"][r]), _menu.biblioteca_med._nombre_rareza(int(r)).to_lower()])
		MenuScaffold._TPiezasMenu.nota(vb, "Se cuentan tiradas, no la racha: que te salga uno bueno por suerte no "
			+ "retrasa el garantizado. Van por personaje y por rito: meditar aquí no acerca los "
			+ "garantizados del de al lado.")
		MenuScaffold._TPiezasMenu.nota(vb, "Y si vencen varios en la misma tirada, se cobran todos: el mejor cae "
			+ "ahí y los demás en las siguientes tiradas, aunque las tires otro día.")


func _fila_reparto(vb: VBoxContainer, que: String, p: float, para_que: String, color: Color) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	vb.add_child(fila)
	var nom := Label.new()
	nom.text = que
	nom.add_theme_color_override("font_color", color)
	nom.custom_minimum_size.x = 180
	fila.add_child(nom)
	var pct := Label.new()
	pct.text = "%.0f%%" % (p * 100.0)
	pct.custom_minimum_size.x = 70
	fila.add_child(pct)
	var q := Label.new()
	q.text = "·  " + para_que
	q.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
	fila.add_child(q)


# PESTAÑA 2: EL HISTORIAL. Una fila por tirada, lo mas nuevo arriba, con el nombre del color de su
# rareza -- que es lo que hace que se pueda barrer con la vista buscando los buenos.
# 16 y no 10: con diez filas el modal se quedaba medio vacio -- media pantalla de nada debajo de la
# tabla. El modal mide 580 de alto y una fila ronda los 24, asi que dieciseis lo llenan sin apretar.
const HIST_POR_PAGINA := 16

func _pintar_detalles_historial(vb: VBoxContainer) -> void:
	var pj: PersonajeData = _menu._pj()
	# SOLO LAS DE QUIEN ESTA ELEGIDO ARRIBA. El pity ya va por personaje, asi que el historial de
	# todos mezclado no respondia a la pregunta que se viene a hacer aqui ("¿cómo le está yendo a
	# ESTE?"). Y filtrando sobra la columna "Quién", que era la misma palabra repetida diez veces.
	#
	# Se compara por NOMBRE porque es lo que guarda gacha_apuntar. Dos compañeros con el mismo nombre
	# compartirian historial; es un mal menor frente a guardar una referencia al Resource, que no
	# sobrevive a guardar y cargar.
	var mias: Array = []
	for e in Game.gacha_historial:
		if String(e.get("quien", "")) == pj.nombre:
			mias.append(e)

	MenuScaffold.titulo(vb, "LO QUE LE HA IDO SALIENDO A %s" % pj.nombre.to_upper(), 14)
	if mias.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, "%s todavía no ha meditado." % pj.nombre)
		return

	var paginas: int = int(ceil(float(mias.size()) / float(HIST_POR_PAGINA)))
	_menu._hist_pagina = clampi(_menu._hist_pagina, 0, paginas - 1)
	MenuScaffold._TPiezasMenu.nota(vb, "%d tiradas, la más reciente arriba." % mias.size())
	vb.add_child(HSeparator.new())

	# EN REJILLA Y NO EN FILAS DE HBox. Con HBox las columnas se corrian: un ancho minimo solo es un
	# MINIMO, asi que un nombre largo ("Reconocimiento de la piedra por el tacto") empujaba su fila y
	# la de al lado quedaba desalineada. Un GridContainer reparte por COLUMNA, que es lo que hace que
	# una tabla se pueda barrer con la vista.
	var tabla := GridContainer.new()
	tabla.columns = 4
	tabla.add_theme_constant_override("h_separation", 18)
	tabla.add_theme_constant_override("v_separation", 4)
	tabla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(tabla)

	for cab in ["Qué", "", "De qué", "Cuándo"]:
		var h := Label.new()
		h.text = cab
		h.add_theme_color_override("font_color", Mod.AMBAR)
		tabla.add_child(h)

	var desde: int = _menu._hist_pagina * HIST_POR_PAGINA
	var hasta: int = mini(desde + HIST_POR_PAGINA, mias.size())
	for i in range(desde, hasta):
		var e: Dictionary = mias[i]
		var nom := Label.new()
		var r: int = int(e.get("rareza", -1))
		# El "★" delante marca el garantizado. Va PEGADO al nombre y no en una columna aparte porque
		# lo que se busca al abrir esto es "¿qué me salió?", y una columna casi siempre vacia solo
		# roba ancho a la que se lee.
		var seccion: String = String(e.get("seccion", ""))
		# > 0 Y NO >= 0, y aqui SI importa: en el historial se mezclan DOS formatos. Las entradas de
		# antes de los banners guardaban el numero de tiradas (0 = normal, 50, 200) y las de ahora
		# guardan la rareza (-1 = normal, 2..5). El unico corte que acierta en los dos es "> 0", y
		# vale porque ningun banner garantiza comun (que es justo la rareza 0).
		nom.text = ("★ " if int(e.get("pity", -1)) > 0 else "") + String(e.get("nombre", ""))
		# El color ES la informacion de esta tabla: es lo que deja encontrar los buenos sin leer.
		nom.add_theme_color_override("font_color", _color_entrada(r, seccion))
		# ANCHO MINIMO, NO EXPAND_FILL: expandiendo, la columna del nombre se comia todo el ancho del
		# modal y las otras tres se iban al borde derecho, con medio palmo de vacio en medio. Con un
		# minimo, la tabla queda junta y las columnas siguen alineadas.
		nom.custom_minimum_size.x = 330
		tabla.add_child(nom)

		# LAS ESTRELLAS, en columna propia: es lo que distingue un GRIMORIO (aunque sea comun) de un
		# tocho de un vistazo, sin tener que leer la seccion.
		var est := Label.new()
		est.text = _estrellas(r)
		est.add_theme_color_override("font_color", _color_entrada(r, seccion))
		tabla.add_child(est)

		var sec := Label.new()
		sec.text = seccion
		sec.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
		tabla.add_child(sec)

		var cuando := Label.new()
		cuando.text = _fecha_corta(int(e.get("cuando", 0)))
		cuando.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
		tabla.add_child(cuando)

	if paginas > 1:
		_pintar_paginador(vb, paginas)


# LAS FLECHAS DE PAGINA, centradas debajo de la tabla. Se apagan solas en los extremos en vez de dar
# la vuelta: en una lista ordenada por fecha, saltar de la primera pagina a la ultima desorienta.
func _pintar_paginador(vb: VBoxContainer, paginas: int) -> void:
	var centro := CenterContainer.new()
	vb.add_child(centro)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	centro.add_child(fila)

	var izq: Button = MenuScaffold._TPiezasMenu.boton(fila, "◀", _hist_anterior, _menu._hist_pagina > 0)
	izq.custom_minimum_size = Vector2(52, 34)
	var n := Label.new()
	n.text = "%d / %d" % [_menu._hist_pagina + 1, paginas]
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.custom_minimum_size = Vector2(70, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fila.add_child(n)
	var der: Button = MenuScaffold._TPiezasMenu.boton(fila, "▶", _hist_siguiente, _menu._hist_pagina < paginas - 1)
	der.custom_minimum_size = Vector2(52, 34)


func _hist_anterior() -> void:
	_menu._hist_pagina -= 1
	_montar_modal()


func _hist_siguiente() -> void:
	_menu._hist_pagina += 1
	_montar_modal()


# EL GRIS DE LOS TOCHOS, y por que no vale el GRIS de la casa: el comun de la escala de rareza es
# Color(0.70,0.72,0.76) y el GRIS de los menus es (0.6,0.63,0.7) -- practicamente el mismo color. Con
# eso, un GRIMORIO COMUN (que es un premio, aunque flojo) se veia exactamente igual que una
# curiosidad de relleno, y encima sin estrellas: parecia un libro normal. Este gris esta bastante mas
# apagado para que la diferencia se vea de un vistazo.
const TOCHO_GRIS := Color(0.44, 0.46, 0.53)

# Y EL DE LOS TOMOS DE SABIDURIA, que tampoco pueden ir del mismo gris que las curiosidades: los dos
# son tochos y se veian identicos, pero uno te sube la magia al leerlo y el otro solo tiene texto.
#
# TEAL y no un dorado: el dorado se confunde con el amarillo del legendario y el verde con el del
# poco comun. Este frio no lo usa ninguna banda de rareza, asi que no puede leerse como "una rareza
# mas" -- que es justo lo que no es.
#
# Y VA APAGADO A PROPOSITO. La primera version era (0.35, 0.72, 0.74), un teal vivo, y el resultado
# fue que un tomo de sabiduria LLAMABA MAS que un grimorio comun (que va en el gris palido de su
# banda) -- o sea, el premio peor parecia el mejor. Cualquier grimorio vale mas que un tocho, asi
# que ningun tocho puede brillar por encima del comun.
const SABIO_TEAL := Color(0.30, 0.50, 0.53)

# La seccion que devuelve ConsumableData.seccion_biblioteca para los tomos de sabiduria. Se compara
# por ese texto porque es lo unico que guarda el historial de cada tirada.
const SEC_SABIDURIA := "Sabiduría"


# El color de una entrada del gacha. Las TRES familias tienen que distinguirse de un vistazo:
#   grimorio   -> el color de su rareza (y lleva estrellas)
#   sabiduria  -> teal (sin estrellas: no esta en la escala)
#   curiosidad -> gris apagado
func _color_entrada(r: int, seccion: String = "") -> Color:
	if r >= 0:
		return Upgrades.rareza_color(r)
	return SABIO_TEAL if seccion == SEC_SABIDURIA else TOCHO_GRIS


# La familia para el dibujo (ver GachaBanner.FAM_*). Sale de la rareza y la seccion, que es lo unico
# que guarda el historial: un grimorio siempre tiene rareza, y los dos tochos se separan por seccion.
func _familia_de(r: int, seccion: String) -> int:
	if r >= 0:
		return GachaBanner.FAM_GRIMORIO
	return GachaBanner.FAM_SABIDURIA if seccion == SEC_SABIDURIA else GachaBanner.FAM_CURIOSIDAD


# Las estrellas de una rareza: cuentan desde 1, asi que el comun saca UNA y el mitico seis. Un tocho
# (r < 0) se queda sin ninguna, que es la verdad: no esta en la escala.
func _estrellas(r: int) -> String:
	return "★".repeat(r + 1) if r >= 0 else ""


# El sello de una tirada, en corto: "07-09 09:45". Sin año ni segundos -- esto se mira para situar
# una tirada dentro de la sesion ("esto fue antes o despues de comer"), no para fecharla.
func _fecha_corta(unix: int) -> String:
	if unix <= 0:
		return ""
	# EN HORA LOCAL. get_datetime_dict_from_unix_time devuelve UTC, asi que hay que sumarle el huso
	# a mano: sin esto, en España las tiradas salian fechadas una o dos horas antes de haberlas
	# hecho, que es de las cosas que se miran una vez y se dan por buenas.
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var t: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%02d-%02d %02d:%02d" % [int(t["day"]), int(t["month"]), int(t["hour"]), int(t["minute"])]


# EL NOMBRE Y EL POOL DE CADA BANNER viven en Game.gacha.BANNERS, junto al precio y al pity: son lo que
# define un banner y no tienen por que estar repartidos entre el motor y la pantalla. Aqui solo se
# leen.
#
# EL NOMBRE ES PROPIO, no una formula del tipo "el circulo de <el tomo mas raro>". Se probo derivarlo
# y no vale: cada banner se llama como se llama, igual que en cualquier gacha.
func _banner_nombre() -> String:
	return String(Game.gacha.banner(_menu._banner_idx).get("nombre", ""))
