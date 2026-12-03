# ============================================================
# IMBUICION Y BARRAS DEL MAPA: refrescar la imbuicion, su firma, columnas y retratos, rehacer las barras
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const RETRATO_COMBATE = preload("res://scripts/ui/retrato_combate.gd")
const Mod = preload("res://scripts/actors/player/player.gd")

var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# Las imbuiciones del grupo, en orden. Por el CODIGO entero (ImbueVisual) y no solo el elemento: el
# Filo emponzoñado no tiene elemento, y pasar de Filo a Manto del mismo elemento tambien se ve.
func _firma_imbue() -> Array:
	var out: Array = []
	for pj in Game.party:
		out.append(ImbueVisual.de_ficha(pj as PersonajeData))
	return out

func _rehacer_barras() -> void:
	for fila in _jug._barras:
		(fila["raiz"] as Node).queue_free()
	_jug._barras.clear()
	if _jug.barras_fila._barras_layer == null:
		return
	# LOS DEL OTRO JUGADOR (10/10, playtest 09/10): detras de la mochila y el farol, mas pequeños y de solo mirar.
	if _jug._barras_otros == null:
		_jug._barras_otros = BarrasOtros.new()
		_jug._barras_otros.medidas = {"Y_NOMBRE": Mod.Y_NOMBRE, "Y_HP": Mod.Y_HP, "ALTO_HP": Mod.ALTO_HP, "Y_EN": Mod.Y_EN,
			"ALTO_EN": Mod.ALTO_EN, "Y_MP": Mod.Y_MP, "ALTO_MP": Mod.ALTO_MP}
		_jug._barras_otros.ancho_cambiado.connect(_jug.barras_fila._ajustar_escala_fila)
		_jug.barras_fila._barras_layer.add_child(_jug._barras_otros)
	_jug._barras_otros.position = Vector2(_jug.x_otros(), Tactil.borde.y)
	var lider: PersonajeData = Game.grupo.lider()
	for i in Game.party.size():
		var pj: PersonajeData = Game.party[i]
		var raiz := Control.new()
		# La y tambien baja por el borde seguro: la muesca y la esquina redondeada se comen la fila
		# de arriba igual que el canto lateral.
		raiz.position = Vector2(Mod.x_columna(i), Tactil.borde.y)
		raiz.size = Vector2(Mod.ANCHO_COL + Mod.ancho_retrato(), Mod.ALTO_BLOQUE)
		# LA TARJETA ENTERA ES EL BOTON de cambiar de lider: las tres barras, el nombre y el hueco
		# entre medias. Sale por el mismo sitio que las teclas 1/2/3 (cambiar_lider + refrescar), asi
		# que no hay una segunda version de la regla.
		#
		# Se pulsa TAMBIEN con el raton, y no solo con los dedos: la tarjeta se ve igual en las dos, y
		# tener una zona que responde en el movil y no en el escritorio no hay quien lo adivine. Las
		# teclas siguen igual.
		raiz.mouse_filter = Control.MOUSE_FILTER_STOP
		raiz.gui_input.connect(func(event: InputEvent) -> void:
			var toque: bool = (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
				or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
					and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
			# EN PELEA NO: ahi mantenerla pulsada abre la ficha de detalle (combat_tactico.combatiente_en_pantalla),
			# y en multi el arbol no se pausa, asi que el toque cambiaba de lider a media pelea.
			if toque and not Game.modales.hay_modal_de(Game.menus_juego.Modal.COMBATE) and Game.grupo.cambiar_lider(i):
				_jug.refrescar_lider()
		)
		_jug.barras_fila._barras_layer.add_child(raiz)
		# (06/11) EL RETRATO, a la izquierda (RetratoCombate: tu foto o tu cara sin casco), y lo demas en 'cuerpo',
		# corrido lo que mide. Sin retratos 'cuerpo' esta en 0 y todo queda donde siempre.
		var cuerpo := Control.new()
		cuerpo.position = Vector2(Mod.ancho_retrato(), 0)
		cuerpo.size = Vector2(Mod.ANCHO_COL, Mod.ALTO_BLOQUE)
		cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(cuerpo)
		if HudEstilo.retratos:
			var marco := PanelContainer.new()
			marco.position = Vector2(0, Mod.Y_NOMBRE)
			marco.size = Vector2(Mod.LADO_RETRATO, Mod.LADO_RETRATO)
			marco.add_theme_stylebox_override("panel", HudEstilo.caja_retrato())
			marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
			raiz.add_child(marco)
			var cara := Control.new()
			cara.clip_contents = true
			cara.custom_minimum_size = Vector2(Mod.LADO_RETRATO - 8.0, Mod.LADO_RETRATO - 8.0)
			cara.size = cara.custom_minimum_size
			cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marco.add_child(cara)
			RETRATO_COMBATE.poner_pj(cara, pj)
		var tarjeta: Control = raiz   # la de verdad (la que se pulsa y se borra); lo de dentro cuelga de cuerpo
		raiz = cuerpo

		# El cuadradito de color y el nombre encima, lo unico que distingue una columna de otra.
		var punto := ColorRect.new()
		punto.size = Vector2(9, 9)
		punto.position = Vector2(0, Mod.Y_NOMBRE + 1.0)
		punto.color = pj.color
		punto.material = Game.caras.material_de(pj)
		punto.mouse_filter = Control.MOUSE_FILTER_IGNORE   # que el toque llegue a la tarjeta
		raiz.add_child(punto)

		# La CORONA va aparte del nombre (mismo Label lleva el emoji + el texto): asi al cambiar de
		# lider solo hay que reescribir el text, sin recrear la columna.
		var nombre := Label.new()
		nombre.text = ("👑 " if pj == lider else "") + pj.nombre
		nombre.position = Vector2(12, Mod.Y_NOMBRE - 4.0)
		nombre.add_theme_font_size_override("font_size", 10)
		nombre.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		nombre.add_theme_constant_override("outline_size", 3)
		nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(nombre)

		# Las tres barras, iguales para todos (vida, aguante, mana).
		var hp: ProgressBar = _barra_col(raiz, Mod.Y_HP, Mod.ALTO_HP, HudEstilo.VIDA)
		var hp_lbl: Label = _jug.barras_fila._crear_label_barra(hp)
		var en: ProgressBar = _barra_col(raiz, Mod.Y_EN, Mod.ALTO_EN, HudEstilo.ENERGIA)
		var en_lbl: Label = _jug.barras_fila._crear_label_barra(en)
		var mp: ProgressBar = _barra_col(raiz, Mod.Y_MP, Mod.ALTO_MP, HudEstilo.MANA)
		var mp_lbl: Label = _jug.barras_fila._crear_label_barra(mp)

		# EL CUADRO DE EQUIPO, pegado a la derecha de las tres barras y con su mismo alto (de la de
		# vida al fondo de la de mana). Alterna solo entre armadura y armas; ver cuadro_equipo.gd.
		var equipo := CuadroEquipo.new()
		equipo.pj = pj
		equipo.position = Vector2(Mod.ANCHO_BARRA + Mod.SEP_EQUIPO, Mod.Y_NOMBRE)
		equipo.size = Vector2(Mod.LADO_EQUIPO, Mod.ALTO_EQUIPO)
		raiz.add_child(equipo)

		# Los ESTADOS que lleva puestos, en una fila de CHIPS debajo de las barras. Los estados duran
		# fuera del combate (el veneno sigue corriendo, el Pegajoso te frena, el plato de cocina dura
		# 20 minutos), asi que hace falta poder verlos sin abrir nada: si no, la vida baja sola y no
		# hay forma de saber por que.
		var estados := HBoxContainer.new()
		estados.position = Vector2(0, Mod.Y_ESTADOS)
		# El ancho ENTERO de la columna: el cuadro de equipo acaba en la linea de las barras
		# (Y_LINEA_BAJA), asi que por debajo no estorba y los chips tienen todo el sitio.
		estados.size = Vector2(Mod.ANCHO_COL, Mod.ALTO_ESTADOS)
		estados.add_theme_constant_override("separation", 3)
		estados.clip_contents = true
		# La FILA no atrapa el toque (asi el hueco entre chips sigue cambiando de lider); los chips que
		# van dentro si lo hacen, que cada uno tiene su tooltip.
		estados.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(estados)

		# La FIRMA de lo que hay pintado ahora mismo. _refrescar_barras corre en CADA frame y los
		# chips son nodos: sin esto se reconstruirian sesenta veces por segundo para pintar lo mismo.
		_jug._barras.append({"pj": pj, "raiz": tarjeta, "nombre": nombre, "hp": hp, "hp_lbl": hp_lbl,
			"en": en, "en_lbl": en_lbl, "mp": mp, "mp_lbl": mp_lbl, "equipo": equipo,
			"estados": estados, "estados_firma": ""})

	# La fila acaba de cambiar de ancho (un companero mas o uno menos): puede que ya no quepa.
	_jug.barras_fila._ajustar_escala_fila()


# Una barra de una columna (mismo ancho para las tres, solo cambian el alto y el color).
func _barra_col(raiz: Control, y: float, alto: float, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(Mod.ANCHO_BARRA, alto)
	b.size = Vector2(Mod.ANCHO_BARRA, alto)
	b.position = Vector2(0, y)
	# OPACAS (06/11, rework del HUD): con las cajas de serie, semitransparentes, el borde de la arena y lo que hubiera
	# detras se veia a traves de las barras (unas rayas claras cruzando la energia). Las cajas y el color, del estilo.
	HudEstilo.vestir_barra(b, color)
	# UNA BARRA NO SE PULSA: se deja pasar el toque a la tarjeta, que es la que cambia de lider. Un
	# Control atrapa el raton por defecto, y como las tres barras ocupan casi toda la tarjeta, lo
	# unico que quedaba vivo era la tira del nombre y los huecos entre barras.
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(b)
	return b
