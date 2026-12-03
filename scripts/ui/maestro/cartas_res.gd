# ============================================================
# LAS CARTAS DEL RESULTADO: la mejor de la tanda, mostrar, el velo, pintar, voltear, destapar y transformar
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


const MUS_FINAL := {
	Upgrades.Rareza.COMUN: "gacha_final_comun",
	Upgrades.Rareza.POCO_COMUN: "gacha_final_comun",
	Upgrades.Rareza.RARO: "gacha_final_raro",
	Upgrades.Rareza.EPICO: "gacha_final_epico",
	Upgrades.Rareza.LEGENDARIO: "gacha_final_god",
	Upgrades.Rareza.MITICO: "gacha_final_god",
}
# Lo que la carta se queda fingiendo antes de romperse. Es el tiempo de tragarse la decepcion: mas
# corto y no da tiempo ni a leerla, mas largo y quien ya ha visto veinte se impacienta.
const AMAGO_ESPERA := 0.75
# Y lo que tarda en volver del fogonazo blanco a su color.
const AMAGO_FOGONAZO := 0.35

# LA RAREZA QUE FINGE ESTA TANDA, o -1 si no hay amago. Es UNA para toda la tirada: no hay "la carta
# del amago", hay un TECHO FINGIDO, y todo lo que lo pase sale disfrazado y se rompe al destaparse.
var _amago_falso: int = -1

# Y el volteo de cada carta, por su propia rareza (no la de la tanda): relleno, bueno y god.
const SFX_VOLTEA := {
	Upgrades.Rareza.RARO: "gacha_voltea_bueno",
	Upgrades.Rareza.EPICO: "gacha_voltea_bueno",
	Upgrades.Rareza.LEGENDARIO: "gacha_voltea_god",
	Upgrades.Rareza.MITICO: "gacha_voltea_god",
}


# Con 'visto' en true se mira la tanda POR LO QUE SE VE y no por lo que es: la carta que finge
# cuenta con su rareza fingida. Es lo que decide la luz de entrada del ritual (ver _mostrar_ritual);
# el resto de la pantalla la pide por lo que ES, que es lo que se guarda y se entrega.
func _mejor_de_la_tanda(visto: bool = false) -> Array:
	var mejor: int = -1
	var seccion: String = ""
	for i in _menu.resumen_res._revelado.size():
		var t: Dictionary = _menu.resumen_res._revelado[i]
		var c: ConsumableData = t.get("item")
		if c == null:
			continue
		var s: SpellData = t.get("spell")
		var r: int = int(s.rareza) if s != null else -1
		if visto and _amago_falso >= 0 and r > _amago_falso:
			r = _amago_falso
		if r > mejor:
			mejor = r
			seccion = c.seccion_biblioteca()
	return [mejor, seccion]

# Destruir y REPINTAR van separados a proposito: _rebuild tambien tiene que poder tirar los
# resultados (al cambiar de pestaña), y si tirarlos llamara a _rebuild seria una recursion. La
# guardia _reconstruyendo la cortaria, pero calladamente y dejando a medias el repintado de fuera.
func _tirar_resultados() -> void:
	# LOS TWEENS PRIMERO, siempre. Un tween sigue vivo aunque su nodo se libere, y al llegar a su
	# tween_property sobre un Control muerto revienta. Cerrar los resultados a media animacion (Esc,
	# o cambiar de pestaña) es justo el caso que lo provoca.
	for tw in _menu.resumen_res._tweens_res:
		if tw != null and is_instance_valid(tw) and tw.is_valid():
			tw.kill()
	_menu.resumen_res._tweens_res.clear()
	_menu.resumen_res._carta_actual = null
	_menu.resumen_res._zona_res = null
	_menu.resumen_res._bt_continuar = null
	_res_idx = 0
	if _menu._resultados == null:
		return
	# remove_child ADEMAS de queue_free: queue_free no saca del arbol hasta el final del frame, y
	# dos tandas seguidas se dibujaban superpuestas (la misma trampa que el modal de detalles).
	if _menu._resultados.get_parent() != null:
		_menu._resultados.get_parent().remove_child(_menu._resultados)
	_menu._resultados.queue_free()
	_menu._resultados = null


func _cerrar_resultados() -> void:
	_tirar_resultados()
	_menu.meditar._musica_gacha_fuera()
	_menu._rebuild()


func _mostrar_resultados() -> void:
	# _tirar_resultados y NO _cerrar_resultados: cerrar repinta, y aqui venimos justo de un repintado.
	# Ademas hay que pasar por aqui SIEMPRE y no solo si quedaba una pantalla abierta, porque es lo
	# que vacia las cartas y los tweens de la tanda anterior.
	_tirar_resultados()
	# Y LA ANIMACION PREVIA, que es justo quien nos ha llamado: se destruye AQUI y no dentro de ella
	# misma. Un nodo que se libera a si mismo desde dentro de su propio _process deja el resto del
	# fotograma corriendo sobre un objeto muerto, y el ultimo sitio donde uno quiere eso es en el
	# camino que acaba de cobrar 2.000 monedas. Ademas es lo que devuelve la visibilidad a los
	# retratos, que ella escondio (ver _mostrar_ritual).
	_menu.meditar._tirar_ritual()
	if _menu.resumen_res._revelado.is_empty():
		_menu.meditar._musica_gacha_fuera()
		return
	# LA MUSICA CAMBIA DE CIMA, que es un cruce de 1,5 s: la del ritual da paso a la de abrir cartas
	# sin cortarse. Cambiar la CIMA y no apilar otra vez es lo que hace que al cerrar baste con un
	# desapilar para volver a la del pueblo.
	_menu.meditar._musica_gacha_dentro()   # por si se llego aqui sin pasar por el ritual
	Musica.cambiar_cima("gacha_abriendo")
	_menu._resultados = Control.new()
	_menu._resultados.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Por encima de los muñecos de los retratos, igual que el cartel (ver gacha_banner.montar).
	_menu._resultados.z_index = 3000
	_menu._root.add_child(_menu._resultados)

	# EL VELO se come los clics: sin el se podia pulsar "Meditar" a traves de los resultados, que es
	# gastarse otras 2.000 monedas sin haber visto lo que salio.
	var velo := ColorRect.new()
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 0.94 y no 0.88: con 0.88 se colaba el naranja del cartel por detras de las cartas y competia
	# con ellas, que son lo unico que hay que mirar en este momento.
	velo.color = Color(0.02, 0.02, 0.04, 0.94)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu._resultados.add_child(velo)

	# EL CLIC ES EL MANDO: cada toque pasa a la siguiente carta. En un gacha se le da a la pantalla,
	# no se busca un boton.
	velo.gui_input.connect(_velo_pulsado)

	# LA ZONA donde se pinta lo de cada momento (una carta, o el resumen del final). Se vacia y se
	# vuelve a llenar en cada paso; el velo y la capa se quedan.
	_menu.resumen_res._zona_res = Control.new()
	_menu.resumen_res._zona_res.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.resumen_res._zona_res.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu._resultados.add_child(_menu.resumen_res._zona_res)

	_res_idx = 0
	_pintar_paso_res()


# ------------------------------------------------------------
#  EL REVELADO, UNA CARTA POR CLIC
#
#  Asi lo pidio y asi es en el molde: NO una rejilla que se voltea sola. Sale una carta a pantalla
#  completa, con su nombre y sus estrellas AL LADO (la cinta del tipo encima, como en la referencia),
#  y cada toque pasa a la siguiente. Al acabar las diez se enseña el resumen de la tanda entera, que
#  es lo unico que se ve de un vistazo.
#
#  El VOLTEO de cada carta es un escalado en X: se cierra hasta quedar de canto, ahi se cambia el
#  dibujo, y se vuelve a abrir. Ni 3D ni shader, y se lee perfectamente como "se ha dado la vuelta".
# ------------------------------------------------------------

const CARTA_RES_ANCHO := 250.0
const CARTA_RES_ALTO := 340.0
const VOLTEO_MEDIO := 0.13       # lo que tarda en cerrarse (y otro tanto en abrirse)
var _res_idx: int = 0


# ¿La carta de ahora esta ya destapada? Es lo que decide si un clic la voltea o pasa a la siguiente.
# UNA CARTA QUE FINGE NO CUENTA COMO DESTAPADA aunque ya este del derecho: si contara, un toque
# impaciente durante el amago pasaria a la siguiente y te saltarias justo la transformacion, que es
# lo unico que habia que ver. Con esto, ese toque la ROMPE en el acto (ver _destapar_ya).
func _carta_destapada() -> bool:
	return _menu.resumen_res._carta_actual == null or not is_instance_valid(_menu.resumen_res._carta_actual) \
		or (bool(_menu.resumen_res._carta_actual.get_meta("volteada", false))
			and not bool(_menu.resumen_res._carta_actual.get_meta("finge", false)))


func _velo_pulsado(e: InputEvent) -> void:
	# Solo el BOTON PULSADO, y no cualquier evento: un clic manda dos eventos (abajo y arriba) y sin
	# esto un solo toque se comeria DOS cartas.
	if not (e is InputEventMouseButton and (e as InputEventMouseButton).pressed):
		return
	_menu.get_viewport().set_input_as_handled()
	# Si la de ahora esta a medio voltear, el toque la termina en vez de saltarsela: si no, un
	# impaciente se salta justo la carta buena sin verla.
	if not _carta_destapada():
		_menu.resumen_res._destapar_ya()
		return
	_res_idx += 1
	_pintar_paso_res()


func _pintar_paso_res() -> void:
	if _menu.resumen_res._zona_res == null or not is_instance_valid(_menu.resumen_res._zona_res):
		return
	_menu.resumen_res._matar_tweens_res()
	for h in _menu.resumen_res._zona_res.get_children():
		_menu.resumen_res._zona_res.remove_child(h)
		h.queue_free()
	_menu.resumen_res._carta_actual = null
	if _res_idx < _menu.resumen_res._revelado.size():
		_pintar_carta_res(_menu.resumen_res._revelado[_res_idx])
	else:
		_menu.resumen_res._pintar_resumen_res()
# UNA CARTA, a pantalla completa. La carta al centro-derecha y su ETIQUETA a la izquierda: cinta con
# el tipo de libro, el nombre en grande y las estrellas debajo. Es el reparto de la referencia, y el
# motivo de que el nombre vaya al lado y no debajo es el mismo que en el cartel: debajo hay que
# estrechar la carta para que quepa, y la carta es lo que se ha venido a ver.
func _pintar_carta_res(t: Dictionary) -> void:
	var c: ConsumableData = t.get("item")
	if c == null:
		return
	var s: SpellData = t.get("spell")
	var r: int = int(s.rareza) if s != null else -1
	var seccion: String = c.seccion_biblioteca()
	var color: Color = _menu.detalles_med._color_entrada(r, seccion)
	var familia: int = _menu.detalles_med._familia_de(r, seccion)

	var dib := Control.new()
	dib.set_anchors_preset(Control.PRESET_CENTER)
	dib.custom_minimum_size = Vector2(CARTA_RES_ANCHO, CARTA_RES_ALTO)
	dib.size = Vector2(CARTA_RES_ANCHO, CARTA_RES_ALTO)
	dib.offset_left = -CARTA_RES_ANCHO * 0.5 + 150.0
	dib.offset_right = CARTA_RES_ANCHO * 0.5 + 150.0
	dib.offset_top = -CARTA_RES_ALTO * 0.5
	dib.offset_bottom = CARTA_RES_ALTO * 0.5
	dib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# EL PIVOTE EN EL CENTRO: el volteo encoge la carta en X hasta cero y la vuelve a abrir, y con el
	# pivote en la esquina (el de fabrica) la carta se iria hacia la izquierda en vez de girar sobre
	# si misma.
	dib.pivot_offset = Vector2(CARTA_RES_ANCHO, CARTA_RES_ALTO) * 0.5
	# EL ESTADO VIVE EN EL PROPIO NODO (set_meta) y no en una variable de fuera: el dibujo se dispara
	# cuando a Godot le apetece redibujar, y una variable de fuera es lo que se queda desfasado
	# cuando la carta se libera a media animacion.
	dib.set_meta("volteada", false)
	# La rareza y el color van tambien en el nodo: los necesita _destapar_ya, que entra por un clic y
	# no tiene de donde sacarlos.
	dib.set_meta("rareza", r)
	dib.set_meta("color", color)
	dib.set_meta("seccion", seccion)
	# LO QUE SE PINTA VA EN EL NODO Y NO ATADO AL 'draw', y es lo que hace posible el amago: con el
	# color pegado a la conexion (bind), una carta no puede cambiar de aspecto sin volver a crearla.
	# Aqui 'col/gordo/familia' es lo que se VE ahora mismo, y arriba 'rareza/color' lo que ES.
	var finge: bool = _amago_falso >= 0 and r > _amago_falso
	var vista: int = _amago_falso if finge else r
	dib.set_meta("finge", finge)
	dib.set_meta("col", _menu.detalles_med._color_entrada(vista, seccion) if finge else color)
	dib.set_meta("gordo", vista >= Upgrades.Rareza.EPICO)
	dib.set_meta("familia", _menu.detalles_med._familia_de(vista, seccion))
	# EL LIBRO EN PIXEL que se ve (06/11). Mientras finge, un SEÑUELO: otro grimorio de la rareza que
	# aparenta. Con el suyo propio el emblema y el color de la tapa destaparian el amago antes de tiempo.
	dib.set_meta("tomo_real", c.tomo_id)
	dib.set_meta("tomo", _menu.biblioteca_med._senuelo(vista, c.tomo_id) if finge else c.tomo_id)
	dib.draw.connect(_dibujar_carta_res.bind(dib))
	_menu.resumen_res._zona_res.add_child(dib)
	_menu.resumen_res._carta_actual = dib

	# LA ETIQUETA, oculta hasta que la carta se da la vuelta: enseñar el nombre antes de voltear seria
	# contar el final.
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	caja.offset_left = 150.0
	caja.offset_right = 560.0
	caja.offset_top = -50.0
	caja.offset_bottom = 50.0
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 4)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.visible = false
	_menu.resumen_res._zona_res.add_child(caja)
	_menu.resumen_res._caja_actual = caja

	var cinta := Label.new()
	cinta.text = "  %s  " % seccion
	cinta.add_theme_font_size_override("font_size", 11)
	cinta.add_theme_color_override("font_color", Color(0.06, 0.07, 0.10))
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(3)
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	cinta.add_theme_stylebox_override("normal", HudEstilo.a_pixel(sb))
	cinta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caja.add_child(cinta)

	var nom := Label.new()
	nom.text = c.nombre
	nom.add_theme_font_size_override("font_size", 26)
	nom.add_theme_color_override("font_color", Color(0.95, 0.96, 0.99))
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(nom)

	var est := Label.new()
	est.text = _menu.detalles_med._estrellas(r)
	est.add_theme_font_size_override("font_size", 15)
	est.add_theme_color_override("font_color", color)
	est.visible = est.text != ""
	caja.add_child(est)

	# -1 = tirada limpia. Se compara con >= 0 y no con > 0 porque el valor es LA RAREZA garantizada,
	# y la rareza 0 es COMUN: con > 0, el dia que un banner garantizara un comun la marca no saldria.
	if int(t.get("pity", -1)) >= 0:
		var g := Label.new()
		g.text = "★ garantizado (%s)" % _menu.biblioteca_med._nombre_rareza(int(t["pity"])).to_lower()
		g.add_theme_font_size_override("font_size", 11)
		g.add_theme_color_override("font_color", Mod.AMBAR)
		caja.add_child(g)

	# EL CONTADOR y la pista del gesto, abajo del todo.
	var pie := Label.new()
	pie.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pie.offset_top = -70.0
	pie.offset_bottom = -40.0
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie.text = "%d de %d      ·      pulsa para seguir" % [_res_idx + 1, _menu.resumen_res._revelado.size()]
	pie.add_theme_font_size_override("font_size", 12)
	pie.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
	_menu.resumen_res._zona_res.add_child(pie)

	_voltear_carta(dib, caja, r, color)


func _dibujar_carta_res(c: Control) -> void:
	if bool(c.get_meta("volteada", false)):
		_menu._banner.dibujar_tomo(c, c.get_meta("col", Color.WHITE),
			bool(c.get_meta("gordo", false)), int(c.get_meta("familia", 0)),
			StringName(c.get_meta("tomo", &"")))
	else:
		_menu._banner.dibujar_dorso(c)


# EL GIRO de la carta que acaba de salir. El tween lo crea ESTE nodo, que va con
# PROCESS_MODE_ALWAYS: el menu para el arbol entero al abrirse (Game.menus_juego.abrir_menu), y un tween de un
# nodo pausado no avanza -- la carta se quedaria boca abajo para siempre.
func _voltear_carta(dib: Control, caja: Control, r: int, color: Color) -> void:
	# EL SONIDO DEL VOLTEO ARRANCA CON EL GESTO, no en el destape: es el papel girando, y llega antes
	# de que se vea nada. La carta buena suena distinta de la de relleno, asi que se sabe que ha
	# caido algo antes de poder leerlo -- que es medio chiste de un gacha.
	#
	# Y SUENA LA RAREZA QUE SE VE, no la que es: en una carta con amago, el volteo dorado sobre una
	# carta que se ve comun canta el truco antes de que la imagen llegue a contarlo.
	var visible: int = _amago_falso if bool(dib.get_meta("finge", false)) else r
	Sonido.ui(String(SFX_VOLTEA.get(visible, "gacha_voltea")))
	var tw: Tween = _menu.create_tween()
	_menu.resumen_res._tweens_res.append(tw)
	tw.tween_property(dib, "scale:x", 0.0, VOLTEO_MEDIO)
	tw.tween_callback(_destapar.bind(dib, caja, r, color))
	tw.tween_property(dib, "scale:x", 1.0, VOLTEO_MEDIO)


# El momento del cambio, con la carta de canto: se cambia el dibujo y sale la etiqueta.
func _destapar(dib: Control, caja: Control, r: int, color: Color) -> void:
	if not is_instance_valid(dib):
		return
	dib.set_meta("volteada", true)
	dib.queue_redraw()
	# LA QUE FINGE SE PARA AQUI. Sale con la cara del comun -- sin etiqueta, sin plines y sin
	# destellos, porque cualquiera de las tres delataria lo que hay debajo -- y a los AMAGO_ESPERA
	# segundos se rompe. Esa espera es el rato de tragarse la decepcion, que es la mecanica entera.
	if bool(dib.get_meta("finge", false)):
		var esp: Tween = _menu.create_tween()
		_menu.resumen_res._tweens_res.append(esp)
		esp.tween_interval(AMAGO_ESPERA)
		esp.tween_callback(_transformar_carta.bind(dib, caja, r, color))
		return
	_rematar_carta(dib, caja, r, color)


# LO QUE PASA AL VER DE VERDAD UNA CARTA: su etiqueta, sus plines y su destello. Esta aparte porque
# lo hacen DOS caminos -- el destape normal y el final del amago -- y si se copiara, el dia que se
# toque uno la carta transformada dejaria de sonar como las demas.
func _rematar_carta(dib: Control, caja: Control, r: int, color: Color) -> void:
	if is_instance_valid(caja):
		caja.visible = true
	# LOS PLINES: uno por estrella, y las estrellas son rareza+1 (comun una, mitico seis). El numero
	# de plines ES la noticia, asi que van aqui -- con la carta ya destapada -- y no con el gesto.
	Sonido.estrellas(r + 1)
	# Y LA ALFOMBRA, solo de epico para arriba: los plines solos se quedan finos cuando la cosa es
	# gorda. Entra por debajo y los deja resonando. Mismo umbral que el destello de abajo, que es la
	# misma idea: si suena en todas, no significa nada en ninguna.
	if r >= Upgrades.Rareza.EPICO:
		Sonido.ui("gacha_remate")
	# EL DESTELLO, solo en las buenas. Si centellea todo no centellea nada: es la misma idea que el
	# brillo relativo del equipo.
	if r >= Upgrades.Rareza.EPICO and is_instance_valid(dib):
		var p: CPUParticles2D = Particulas.destellos(dib, color,
			Vector2(CARTA_RES_ANCHO, CARTA_RES_ALTO), 1.0)
		# PROCESS_MODE_ALWAYS obligatorio, por lo mismo que el tween: con el arbol parado las
		# particulas no emiten ni una.
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.position = Vector2(CARTA_RES_ANCHO, CARTA_RES_ALTO) * 0.5


# EL MOMENTO DEL AMAGO: la carta que se veia comun revienta en blanco y sale la de verdad.
#
# EL FOGONAZO NO ES ADORNO. Cambiar el color a secas se lee como que la pantalla se ha corregido;
# con el blanco de por medio se lee como que la carta se ha ROTO y ha salido otra cosa, que es lo
# que la mecanica esta contando. Va por 'modulate' y no repintando: el dibujo ya esta hecho, lo
# unico que hace falta es quemarlo un instante.
func _transformar_carta(dib: Control, caja: Control, r: int, color: Color) -> void:
	if not is_instance_valid(dib):
		return
	dib.set_meta("finge", false)
	dib.set_meta("col", color)
	dib.set_meta("gordo", r >= Upgrades.Rareza.EPICO)
	dib.set_meta("familia", _menu.detalles_med._familia_de(r, String(dib.get_meta("seccion", ""))))
	dib.set_meta("tomo", dib.get_meta("tomo_real", &""))
	dib.queue_redraw()
	dib.modulate = Color(2.4, 2.4, 2.4)
	var tw: Tween = _menu.create_tween()
	_menu.resumen_res._tweens_res.append(tw)
	tw.tween_property(dib, "modulate", Color.WHITE, AMAGO_FOGONAZO)
	# EL GOLPE DE LA TRANSFORMACION. Hoy se toma prestado el volteo dorado, que es un estallido de
	# luz y pega: cuando exista un sonido propio del amago, se cambia SOLO aqui.
	Sonido.ui("gacha_voltea_god")
	# Y LA MUSICA DE VERDAD, que en el ritual se quedo sin sonar: alli sono la del suelo fingido.
	Musica.remate(String(MUS_FINAL.get(r, "gacha_final_comun")))
	_rematar_carta(dib, caja, r, color)
