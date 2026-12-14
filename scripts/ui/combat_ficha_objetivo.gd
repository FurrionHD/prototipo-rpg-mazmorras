# ============================================================
#  combat_ficha_objetivo.gd  (tema de la pantalla de combate: combat.ficha_objetivo)
#  LA PESTAÑA DEL ENEMIGO APUNTADO, cuando se pelea en el mapa. Nombre, numero, vida con cifras y
#  sus estados, en SITIO FIJO: el hueco de la columna derecha que queda entre el registro y la barra
#  de acciones.
#
#  POR QUE EN SITIO FIJO Y NO SOBRE EL BICHO. Se probo flotando encima del apuntado y el problema es
#  que la ficha entera mide mas que el bicho: se plantaba justo en el trozo de tablero por el que
#  vienen los demas, que es lo que de verdad estas mirando cuando eliges a quien pegar. En la
#  columna derecha no tapa nada, porque ahi no se pelea.
#
#  Y SOBRE EL BICHO SE QUEDA SU BARRITA, tambien el apuntado. Asi la fila de barras del tablero no
#  cambia de forma segun a quien mires: siempre son barras a la medida de cada cuerpo, y el detalle
#  esta siempre en el mismo sitio.
#
#  NO REUSA EL BLOQUE del apuntado, y es el unico sitio de la pantalla que pinta un combatiente sin
#  reusarlo: no se puede: el bloque solo hay uno y tiene que seguir siendo la barrita de encima del
#  bicho. Lo que si se reusa es todo lo que hay debajo -- _chips_de para saber que estados lleva
#  (que es lo que ademas hace que en el espejo salga lo mismo) y StatusChip para dibujarlos.
#
#  DEBAJO, LOS DEMAS (B6, playtest 11/10: "solo veo al que apunto"): una fila corta por cada enemigo
#  vivo que no es el apuntado, con su numero, nombre y una barrita de vida. Pulsar una = apuntarle.
#  Cabe lo que deja libre la barra de acciones; si no caben todos, se desplaza.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Montaje = preload("res://scripts/ui/combat_montaje.gd")
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const _THerida = preload("res://scripts/core/combatant/herida_vacio.gd")   # (13/12) la herida del Vacio
const _TTramoHerida = preload("res://scripts/ui/tramo_herida.gd")

var _pantalla: Pantalla = null

# El aire entre el registro y esta pestaña.
const SEP_REGISTRO := 8.0
const ALTO_BARRA := 17.0
const ALTO_CHIPS := 26.0

var _caja: PanelContainer = null
var _nombre: Label = null
var _hp: ProgressBar = null
var _hp_lbl: Label = null
var _almas: Control = null
var _barras: Control = null     # (01/12) las barras de control, enteras (en el mapa solo cabe la del Aturdido)
var _chips: HFlowContainer = null
var _lista_scroll: ScrollContainer = null
var _lista: VBoxContainer = null
var _filas: Array = []          # [{c, hp, nombre}] en el orden de la lista
var _ultima_lista: Array = []   # los Combatant que se pintaron, para rehacer solo cuando cambian
const ALTO_FILA := 20.0
const SEP_ACCIONES := 8.0       # el aire entre la lista y la barra de acciones

# Lo ultimo que se pinto, para no rehacer los chips (que se borran y se recrean) en cada fotograma.
var _ultimo_c: Combatant = null
var _ultimos_pares: Array = []


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func montar() -> void:
	_caja = PanelContainer.new()
	_caja.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# La MISMA columna que el registro y los botones: los tres anclados igual, para que el dia que
	# la columna cambie de ancho no se quede uno de los tres descolgado.
	_caja.offset_left = -Montaje.ANCHO_COL_DER - _pantalla.MARGEN_UI - Tactil.borde.x
	_caja.offset_right = -_pantalla.MARGEN_UI - Tactil.borde.x
	_caja.mouse_filter = Control.MOUSE_FILTER_PASS
	_caja.visible = false   # sin nadie apuntado no hay pestaña
	# (06/11) La misma caja que el registro, la del estilo del HUD (hud_estilo.gd).
	_caja.add_theme_stylebox_override("panel", HudEstilo.caja_panel())
	_pantalla.add_child(_caja)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	_caja.add_child(vb)

	_nombre = Label.new()
	_nombre.clip_text = true
	_nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_nombre)

	_almas = preload("res://scripts/ui/cadena_almas.gd").new()   # (14/12) la cadena del Rey inmortal, encima de su vida
	_almas.visible = false
	vb.add_child(_almas)
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.custom_minimum_size = Vector2(0, ALTO_BARRA)
	HudEstilo.vestir_barra(_hp, HudEstilo.VIDA)
	_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hp)
	_hp_lbl = _pantalla.efectos._crear_label_barra(_hp, 13)
	_barras = preload("res://scripts/ui/barras_control.gd").new()
	vb.add_child(_barras)

	# Mismo envoltorio de alto fijo que en la tarjeta: entrar o salir un estado no mueve nada.
	var chips_wrap := Control.new()
	chips_wrap.custom_minimum_size = Vector2(0, ALTO_CHIPS)
	chips_wrap.clip_contents = true
	chips_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(chips_wrap)

	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 4)
	_chips.add_theme_constant_override("v_separation", 4)
	_chips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips.mouse_filter = Control.MOUSE_FILTER_PASS
	chips_wrap.add_child(_chips)

	_lista_scroll = ScrollContainer.new()
	_lista_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lista_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(_lista_scroll)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 2)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.mouse_filter = Control.MOUSE_FILTER_PASS
	_lista_scroll.add_child(_lista)


# Cada fotograma, desde la pantalla. Barato: lo unico que se rehace son los chips, y solo cuando de
# verdad cambian.
func refrescar() -> void:
	if not is_instance_valid(_caja):
		return
	var c: Combatant = _apuntado()
	_caja.visible = c != null
	if c == null:
		_ultimo_c = null
		return

	# DEBAJO DEL REGISTRO, midiendolo: el registro se estira y se encoge al desplegarlo (ver
	# combat._alternar_log), asi que su alto no se puede suponer.
	var y: float = _pantalla.MARGEN_UI + Tactil.borde.y
	var log_caja: Control = _pantalla.montaje._log_caja
	if is_instance_valid(log_caja):
		y = log_caja.position.y + log_caja.size.y + SEP_REGISTRO
	_caja.offset_top = y

	var idx: int = _pantalla._enemies.find(c)
	_nombre.text = "%d. %s" % [idx + 1, c.nombre] if idx >= 0 else c.nombre
	# Mismo formato que la barra de la tarjeta (ver combat._update_hp), que es donde se decidio.
	var todo: float = _THerida.entera(c)   # (13/12) la barra mide la vida entera; la herida del Vacio se come el final
	_hp.max_value = todo
	# Lo que SE VE (la barra de su ficha, que espera al golpe), no lo ya resuelto.
	var hp_v: float = c.vida_vista()
	_hp.value = hp_v
	_TTramoHerida.poner(_hp, _THerida.vista(c), 1.0)
	_hp_lbl.text = Preferencias.barra("%.2f / %.2f", hp_v, _THerida.tope_visto(c)) \
		+ TramoEscudo.poner_costra(_hp, hp_v, todo, c.costra_vista())   # la costra de ambar (el Tocon ambarino)
	_barras.c = c
	_almas.c = c if c != null and c.alma_max > 0.0 else null
	_almas.visible = _almas.c != null

	# LOS CHIPS se borran y se recrean enteros, asi que solo cuando cambian de verdad: si no, esto
	# estaria creando y tirando botones sesenta veces por segundo.
	var pares: Array = _pantalla.efectos._chips_de(c)
	if c != _ultimo_c or pares != _ultimos_pares:
		_ultimo_c = c
		_ultimos_pares = pares.duplicate(true)
		for hijo in _chips.get_children():
			hijo.queue_free()
		for par in pares:
			_chips.add_child(StatusChip.de_par(par))
	_refrescar_lista(c, y)
	# (01/12, el jefe: "nunca tapa un boton", sobre todo con la ballesta y sus pernos) Y SI AUN SIN LISTA LLEGA AL PANEL DE
	# ACCIONES (que crece hacia arriba con las frases o las listas largas), la ficha se esconde mientras tanto: el objetivo
	# sigue marcado en el mapa con su barra. Por encima de los botones se comia sus clics.
	var acciones: Control = _pantalla.submenus._panel_acciones
	if is_instance_valid(acciones) and acciones.visible:
		var abajo: float = y + _caja.get_combined_minimum_size().y
		if abajo > acciones.global_position.y - SEP_ACCIONES:
			_caja.visible = false


# LOS DEMAS ENEMIGOS VIVOS, debajo de la ficha. Las filas se rehacen solo si cambia quien sale; la vida, siempre.
func _refrescar_lista(apuntado: Combatant, y: float) -> void:
	var otros: Array = []
	for e in _pantalla._enemies:
		if e != apuntado and e.is_alive() and not e.en_sombras():   # (el que esta en las sombras no se ve: ni en la lista)
			otros.append(e)
	if otros != _ultima_lista:
		_ultima_lista = otros.duplicate()
		for hijo in _lista.get_children():
			hijo.queue_free()
		_filas.clear()
		for e in otros:
			_filas.append(_crear_fila(e))
	for f in _filas:
		var e: Combatant = f["c"]
		(f["hp"] as ProgressBar).max_value = maxf(_THerida.entera(e), 1.0)
		(f["hp"] as ProgressBar).value = e.vida_vista()
		_TTramoHerida.poner(f["hp"] as ProgressBar, _THerida.vista(e), 1.0)
		(f["nombre"] as Label).text = "%d. %s" % [_pantalla._enemies.find(e) + 1, e.nombre]
	_lista_scroll.visible = not otros.is_empty()
	# El alto: el de todas las filas, sin pasar de lo que deja libre la barra de acciones.
	var alto: float = otros.size() * (ALTO_FILA + 2.0)
	var acciones: Control = _pantalla.submenus._panel_acciones
	if is_instance_valid(acciones) and acciones.visible:
		var libre: float = acciones.global_position.y - SEP_ACCIONES - (y + _caja.size.y - _lista_scroll.size.y)
		# (01/12, el jefe) SI NO CABE NI UNA FILA, FUERA LA LISTA: antes se quedaba siempre una y tapaba los botones.
		if libre < ALTO_FILA:
			alto = 0.0
		else:
			alto = minf(alto, libre)
	_lista_scroll.visible = _lista_scroll.visible and alto > 0.0
	_lista_scroll.custom_minimum_size.y = alto


func _crear_fila(e: Combatant) -> Dictionary:
	var fila := HBoxContainer.new()
	fila.custom_minimum_size = Vector2(0, ALTO_FILA)
	fila.add_theme_constant_override("separation", 6)
	fila.mouse_filter = Control.MOUSE_FILTER_STOP
	fila.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fila.tooltip_text = "Apuntar a %s" % e.nombre
	fila.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_pantalla.figuras._seleccionar(_pantalla._enemies.find(e)))
	_lista.add_child(fila)
	var nombre := Label.new()
	nombre.clip_text = true
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.size_flags_stretch_ratio = 1.4
	nombre.add_theme_font_size_override("font_size", 13)
	nombre.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(nombre)
	var hp := ProgressBar.new()
	hp.show_percentage = false
	hp.custom_minimum_size = Vector2(0, 8)
	hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	HudEstilo.vestir_barra(hp, HudEstilo.VIDA)
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(hp)
	return {"c": e, "hp": hp, "nombre": nombre}


# El enemigo apuntado, o null. VIVO: mismo criterio que el recuadro de seleccion; a un cadaver no se
# le apunta, asi que tampoco tiene pestaña.
func _apuntado() -> Combatant:
	var i: int = _pantalla._target_idx
	if i < 0 or i >= _pantalla._enemies.size():
		return null
	var c: Combatant = _pantalla._enemies[i]
	return c if c.is_alive() else null
