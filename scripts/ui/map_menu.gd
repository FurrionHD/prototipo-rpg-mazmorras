# ============================================================
#  map_menu.gd  (CanvasLayer creada por codigo desde el jugador)
#  MAPA (tecla M). Es una LIBRETA autonoma: dibuja el snapshot congelado
#  (Game.mapa_visto.mapa_visible()[piso] -- tu libreta en solitario, la del mundo del HOST en sesion) que se
#  pone al dia al ABANDONAR cada piso. Nada de GPS en vivo
#  (no pinta TU posicion): es un plano de lo ya recorrido. Como la libreta hornea la geometria,
#  el mapa se puede abrir TAMBIEN en el pueblo y HOJEAR otros pisos ya explorados (◀ ▶).
#
#  Solo aparecen los pisos REALMENTE explorados (los que tienen snapshot). Al morir, lo
#  cartografiado esa expedicion se pierde (ver Game.mapa_visto.revertir_mapa_expedicion).
# ============================================================

extends CanvasLayer
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

# Solo por el enum Tipo (VETA/PLANTA/MADERA/SAL/HUERTO) con el que se elige la forma de cada marca.
# resource_node.gd no tiene class_name, asi que hay que precargar el script para llegar a el.
const ResourceNode := preload("res://scripts/world/resource_node.gd")
# (08/12, el jefe: "pixel art", "pergamino", "la tira tambien", "tooltip al pasar por encima") el estilo y sus piezas
const _TPerg := preload("res://scripts/ui/mapa_pergamino.gd")
const _TPlano := preload("res://scripts/ui/mapa_plano.gd")
const _TZoom := preload("res://scripts/ui/mapa_zoom.gd")
var _zoom := _TZoom.new()   # la rueda y el arrastre
var _tooltip: Label = null
var _hoja: TextureRect = null   # la hoja de pergamino de fondo (mapa_pergamino.poner_hoja)
var _hits: Array = []   # [{pos, r, texto}]: lo que dice el tooltip de cada cosa del plano (lo rellena _dibujar)

const CELDA_MAX := 22.0      # con una sala suelta explorada, que no salga gigante
const MARGEN := 60.0        # px de borde alrededor del mapa
const COLOR_FONDO := Color(0.04, 0.04, 0.06, 0.94)
const COLOR_SUELO := Color(0.24, 0.24, 0.30)      # zona explorada
# Los MISMOS colores que tienen dentro de la mazmorra las escaleras (stairs.gd) y las salidas al
# pueblo (dungeon_exit.gd): lo que ves en el plano y lo que ves en el suelo se reconocen a la primera.
const COLOR_SUBE := Color(0.55, 0.8, 0.35)
const COLOR_BAJA := Color(0.1, 0.7, 0.85)
const COLOR_PUEBLO := Color(0.9, 0.72, 0.3)
# El agua del charco. NO es el color que tiene en el suelo (0.11, 0.19, 0.30): sobre el fondo casi
# negro del plano ese azul no se ve. En un mapa manda que se distinga, no que empareje.
const COLOR_AGUA := Color(0.26, 0.55, 0.82)

# --- LA TIRA DE PISOS (columna de tarjetas a la izquierda) ---
# Ancho de la columna entera. El plano se dibuja a partir de aqui: ver _dibujar.
const ANCHO_TIRA := 132.0
const TARJETA_ALTO := 64.0
const TARJETA_SEP := 8.0
const Y_TIRA := 72.0        # debajo del titulo (08/12: dentro del pergamino)

var _root: Control = null
var _lienzo: Control = null
# EL SUELO DEL PLANO, HORNEADO: una imagen de un pixel por celda que se escala sin suavizar. Va en su propio Control,
# DEBAJO del lienzo y con filtro NEAREST solo el (el lienzo lleva texto, y el texto con NEAREST se ve a dientes).
# Antes eran miles de draw_rect en cada repintado (el piso 8 entero: 3.573).
var _suelo: Control = null
var _suelo_cache: Dictionary = {}   # piso -> {"suelo": el Array de la libreta, "tex": ImageTexture}
var _titulo: Label = null
var _tira: ScrollContainer = null
var _tira_col: VBoxContainer = null
var _tarjetas: Dictionary = {}   # piso (int) -> Control de su tarjeta
var _piso_viendo: int = 1   # piso cuyo mapa se esta MIRANDO (independiente de Game.current_floor)


func _ready() -> void:
	layer = 92   # como el menu de personaje: por encima del HUD
	process_mode = Node.PROCESS_MODE_ALWAYS   # el arbol se para: hay que seguir respondiendo
	add_to_group("menu_mapa")   # lo busca el boton del pergamino del HUD (ver hud.gd)
	# LA INTERFAZ SE MONTA AL ABRIRLO (_construir): el jugador crea este menu en CADA escena y montarlo eran ~0,3 ms
	# de cada cambio de escena (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var fondo := ColorRect.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(fondo)
	_hoja = _TPerg.fondo(fondo)

	_suelo = Control.new()
	_suelo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_suelo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_suelo.draw.connect(_dibujar_suelo)

	_lienzo = Control.new()
	_lienzo.draw.connect(_dibujar)
	_lienzo.gui_input.connect(func(ev: InputEvent) -> void:
		if _zoom.evento(ev):
			_suelo.queue_redraw()
			_lienzo.queue_redraw()
			_tooltip.visible = false   # lo que decia ya no esta ahi
		elif ev is InputEventMouseMotion and not _zoom.arrastrando and _tooltip != null:
			_TPerg.mostrar(_tooltip, _hits, (ev as InputEventMouseMotion).position))
	_lienzo.mouse_exited.connect(func() -> void:
		if _tooltip != null:
			_tooltip.visible = false)
	_zoom.montar(_root, [_suelo, _lienzo])

	_titulo = Label.new()
	_titulo.add_theme_font_size_override("font_size", 18)
	_titulo.position = Vector2(MARGEN, 30.0)
	_TPerg.titulo(_titulo)
	_root.add_child(_titulo)

	# La TIRA DE PISOS: una tarjeta por piso, en una columna que se desliza. Sustituye al hojeo con
	# ◀ ▶, que en el movil no existia (no hay teclas) y que ademas no te decia en cual estabas.
	_tira = ScrollContainer.new()
	_tira.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tira.position = Vector2(30.0, Y_TIRA)   # (08/12) fuera del borde quemado
	_tira.size = Vector2(ANCHO_TIRA, 400.0)   # el alto se ajusta en _refrescar, ya con viewport
	_root.add_child(_tira)
	_tira_col = VBoxContainer.new()
	_tira_col.add_theme_constant_override("separation", int(TARJETA_SEP))
	_tira.add_child(_tira_col)
	ArrastreScroll.enganchar(_tira)
	_TPerg.estilo_barra(_tira)

	# La ✕ de cerrar, arriba a la derecha. Hace falta de verdad: el mapa se cerraba solo con M o
	# ESC, asi que desde el movil se entraba y no se salia. Va tambien en escritorio.
	var cerrar: Control = _TPerg.boton_cerrar(_cerrar)   # (08/12, el jefe: "la x de cerrar, que se integre con el pergamino")
	cerrar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cerrar.offset_left = -40.0 - 56.0   # (08/12) mas adentro: fuera del borde quemado del pergamino
	cerrar.offset_right = -40.0
	cerrar.offset_top = 30.0
	cerrar.offset_bottom = 30.0 + 56.0
	_root.add_child(cerrar)
	_tooltip = _TPerg.crear_tooltip(_root)   # el ultimo: por encima de todo


# ESC va en _input y CONSUME el evento: _input corre SIEMPRE antes que _unhandled_input, asi que el
# menu de PAUSA (que escucha ahi) no llega a ver la tecla y no se abre por detras al cerrar el mapa.
func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not event.is_action_pressed(&"cancelar"):
		return
	_cerrar()
	get_viewport().set_input_as_handled()


# Las teclas de LETRA van en _unhandled_key_input y NO en _input, por lo mismo que las teclas de dev
# (ver la cabecera de Game._unhandled_key_input): _input corre ANTES que la GUI y se comia lo que
# escribias, mientras que un LineEdit con el foco CONSUME la tecla y aqui no llega. Asi escribir en un
# campo de texto (el nombre al reclutar, la cantidad del bote) ya no abre el mapa por encima.
# Game.modales.escribiendo() es el cinturon explicito encima de eso. No lo devuelvas a _input.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if Game.modales.escribiendo():
		return   # con el foco en un campo de texto, una tecla es una LETRA y no un atajo
	if event.is_action_pressed(&"mapa"):
		_toggle()
	elif _root == null or not _root.visible:
		return
	elif event.is_action_pressed(&"move_left"):
		_cambiar_viendo(-1)
	elif event.is_action_pressed(&"move_right"):
		_cambiar_viendo(1)


func _toggle() -> void:
	_construir()
	if _root.visible:
		_cerrar()
		return
	# No sobre un combate/extraccion, ni con el DEBUG abierto, ni encima de OTRO MENU. Lo ultimo era
	# hay que decirlo: en solitario lo tapaba la pausa del arbol, pero en MULTI nada pausa y el mapa se
	# abria encima de la tienda o de la taberna. hay_modal() cubre la pila entera de menus.
	# Ya NO exige piso vivo: se abre tambien en el pueblo (la libreta es autonoma).
	if Game._active_layer != null or Game.partidas.debug_panel_open or Game.modales.hay_modal():
		return
	# Empieza SIEMPRE por el piso en el que estas, lo tengas cartografiado o no. Antes, si el piso
	# era nuevo, saltaba al mas profundo que hubieras traido a salvo: justo lo contrario de lo que
	# hace falta, porque el numero del piso ya no se enseña en el HUD y esta libreta es ahora la
	# forma de saber DONDE estas. Sin mapa se abre en blanco, que ya lo cuenta _dibujar().
	_piso_viendo = Game.current_floor
	_root.visible = true
	_TPerg.poner_hoja(_hoja)
	Game.menus_juego.abrir_menu(self)   # para el mundo entero mientras el menu esta abierto
	# La tira se rehace CADA VEZ: la lista de pisos crece segun juegas, y el que se rehiciera solo al
	# nacer el menu la dejaba congelada con los pisos de la primera vez que lo abriste.
	_rehacer_tira()
	_ver_piso(_piso_viendo)   # pinta y deja la tira ya puesta en tu piso


func _cerrar() -> void:
	if _root == null:
		return   # sin montar: nunca se abrio
	_root.visible = false
	Game.menus_juego.cerrar_menu(self)


# Pisos con mapa (SOLO los comprometidos: lo que has traido vivo al pueblo), ordenados. Es la
# lista por la que se hojea. La cartografia de la bajada en curso (mapa_trabajo) NO se pinta hasta
# que se comete al volver al pueblo con vida: el mapa refleja lo que has puesto a salvo, no lo que
# estas viendo ahora mismo.
func _pisos_disponibles() -> Array:
	var out: Array = Game.mapa_visto.mapa_visible().keys()
	# Y SIEMPRE el piso en el que estas, lo tengas cartografiado o no: si no, el piso al que acabas
	# de bajar no tendria tarjeta y esta libreta —que es como sabes donde estas desde que el numero
	# se fue del HUD— se quedaria justo sin el dato que importa.
	if not out.has(Game.current_floor):
		out.append(Game.current_floor)
	out.sort()
	return out


# ------------------------------------------------------------
#  LA TIRA DE PISOS
#  Dos marcas DISTINTAS, porque son dos cosas distintas y de un vistazo se confunden:
#    - donde ESTAS (Game.current_floor): borde vivo y la etiqueta "AQUI".
#    - lo que MIRAS (_piso_viendo): la tarjeta rellena.
#  Casi siempre coinciden (el mapa abre por tu piso), pero al hojear se separan.
# ------------------------------------------------------------
func _rehacer_tira() -> void:
	for t in _tira_col.get_children():
		t.queue_free()
	_tarjetas.clear()
	for piso in _pisos_disponibles():
		var tarjeta: Control = _crear_tarjeta(int(piso))
		_tira_col.add_child(tarjeta)
		_tarjetas[int(piso)] = tarjeta
	# El alto se fija aqui y no en _ready porque depende del viewport, que al construirse el menu
	# todavia no es el definitivo.
	var alto_util: float = get_viewport().get_visible_rect().size.y - Y_TIRA - 36.0
	_tira.size = Vector2(ANCHO_TIRA, maxf(120.0, alto_util))


func _crear_tarjeta(piso: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(ANCHO_TIRA - 16.0, TARJETA_ALTO)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var font: Font = ThemeDB.fallback_font
	c.draw.connect(func() -> void:
		_TPerg.tarjeta(c, piso, piso == Game.current_floor, piso == _piso_viendo, Game.mapa_visto.mapa_visible().has(piso))
	)
	c.gui_input.connect(func(event: InputEvent) -> void:
		# Solo al SOLTAR, y solo si el gesto no se ha convertido en un arrastre de la tira: si no,
		# deslizar la columna cambiaria de piso a cada dedazo (ver arrastre_scroll.gd).
		var suelta: bool = (event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton and not (event as InputEventMouseButton).pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
		if suelta and not ArrastreScroll.hubo_arrastre(_tira):
			_ver_piso(piso)
	)
	return c


# Cambia el plano que se mira. UNICA puerta: por aqui pasan el toque en la tarjeta y las teclas
# ◀ ▶, para que la marca y el desplazamiento de la tira no dependan de por donde hayas entrado.
func _ver_piso(piso: int) -> void:
	_piso_viendo = piso
	_zoom.reiniciar()
	_refrescar()
	if _tarjetas.has(piso):
		_tira.ensure_control_visible(_tarjetas[piso])


# Salta al piso cartografiado anterior/siguiente (dir = -1/+1). Solo entre los explorados.
func _cambiar_viendo(dir: int) -> void:
	var pisos: Array = _pisos_disponibles()
	var idx: int = pisos.find(_piso_viendo)
	if idx == -1:
		if pisos.is_empty():
			return
		_ver_piso(int(pisos[0]))
	else:
		_ver_piso(int(pisos[clampi(idx + dir, 0, pisos.size() - 1)]))


func _refrescar() -> void:
	# Ni "◀ ▶ pisos" ni "[M] cerrar": la tira de la izquierda ya enseña los pisos y la ✕ ya enseña
	# por donde se sale, asi que nombrar las teclas encima era ruido.
	_titulo.text = "MAPA · Piso %d" % _piso_viendo
	for t in _tira_col.get_children():
		(t as Control).queue_redraw()   # la marca de "lo que miras" se ha movido
	_zoom.colocar(_ventana_plano().grow(8.0), get_viewport().get_visible_rect().size)
	_suelo.queue_redraw()
	_lienzo.queue_redraw()


# Donde empieza el plano por la izquierda: justo despues de la tira de pisos. En un solo sitio
# porque lo miran el dibujo del plano Y el aviso de "sin cartografiar".
func _x_plano() -> float:
	return 30.0 + ANCHO_TIRA + MARGEN * 0.5


# El trozo de pantalla para el plano.
func _ventana_plano() -> Rect2:
	var x0: float = _x_plano()
	return Rect2(Vector2(x0, MARGEN), get_viewport().get_visible_rect().size - Vector2(x0 + MARGEN, MARGEN * 2.0))


# Donde y a que escala va el plano: [offset, celda_px]. Lo comparten el suelo horneado y el lienzo.
func _geometria(snap: Dictionary) -> Array:
	# Escala: que LO EXPLORADO (17/12; antes el piso entero, y dejaba media hoja vacia) quepa en la pantalla con margen,
	# manteniendo proporcion. El ancho
	# util arranca DESPUES de la tira de pisos (_x_plano), o el plano se dibujaria por debajo de las
	# tarjetas y no habria forma de leerlo.
	var r: Rect2 = _ventana_plano()
	var area: Vector2 = r.size
	var visto: Rect2 = _TPlano.explorado(snap)
	var celda_px: float = minf(minf(area.x / visto.size.x, area.y / visto.size.y), CELDA_MAX)
	var offset: Vector2 = r.position \
		+ (area - visto.size * celda_px) * 0.5 - visto.position * celda_px
	return _zoom.aplicar(offset, celda_px, visto.size * celda_px)


# 1) EL SUELO: la imagen horneada del piso, escalada a celda_px por pixel.
func _dibujar_suelo() -> void:
	var snap: Dictionary = Game.mapa_visto.mapa_visible().get(_piso_viendo, {})
	if snap.is_empty() or not snap.has("suelo"):
		return
	var geo: Array = _geometria(snap)
	var tam := Vector2(int(snap["ancho"]), int(snap["alto"]))
	# solo lo que cae en la pantalla (lo sin explorar se sale de la hoja)
	var visto: Rect2 = _TPlano.explorado(snap).intersection(Rect2(Vector2.ZERO, tam))
	_suelo.draw_texture_rect_region(_textura_suelo(_piso_viendo, snap), Rect2(geo[0] + visto.position * float(geo[1]), visto.size * float(geo[1])),
		Rect2(visto.position * float(_TPlano.K), visto.size * float(_TPlano.K)))


# La imagen del suelo de un piso: un pixel por celda (COLOR_SUELO lo explorado, transparente lo demas). Se rehace
# solo si la libreta de ese piso es OTRA (al cartografiar se cambia el Array entero) o cambia de tamaño.
func _textura_suelo(piso: int, snap: Dictionary) -> Texture2D:
	var suelo: Array = snap["suelo"]
	var e: Dictionary = _suelo_cache.get(piso, {})
	if not e.is_empty() and is_same(e["suelo"], suelo) and int(e["n"]) == suelo.size():
		return e["tex"]
	# (08/12) el plano en pergamino y pixel art, con el contorno suave de la cueva (scripts/ui/mapa_plano.gd)
	var tex := ImageTexture.create_from_image(_TPlano.hornear(snap, "pergamino"))
	_suelo_cache[piso] = {"suelo": suelo, "n": suelo.size(), "tex": tex}
	return tex


func _dibujar() -> void:
	_hits.clear()
	var snap: Dictionary = Game.mapa_visto.mapa_visible().get(_piso_viendo, {})
	# Sin snapshot, o uno viejo sin la geometria horneada (saves anteriores): nada que dibujar.
	if snap.is_empty() or not snap.has("suelo"):
		var f0: Font = ThemeDB.fallback_font
		_lienzo.draw_string(f0, Vector2(_x_plano(), 90.0),
			"Aún no has cartografiado este piso. Explóralo y sal con vida.",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _TPerg.PAPEL_CLARO)
		return

	var agotados: Dictionary = snap["agotados"]
	var geo: Array = _geometria(snap)
	var celda_px: float = geo[1]
	var offset: Vector2 = geo[0]
	var radio: float = maxf(10.0, celda_px * 1.2)   # hasta donde "pilla" el tooltip

	# 1) EL SUELO (y el agua) lo pinta _suelo, debajo (ver _dibujar_suelo y scripts/ui/mapa_plano.gd).

	# 2) NODOS que estaban VIVOS al cartografiar: su glifo en pixel art. (17/12, el jefe) SOLO EL TIPO, ni el nombre ni el
	# color del material concreto: eso sera de la Cartografia. La libreta los sigue guardando para entonces.
	for n in (snap["vivos"] as Array):
		var tipo: int = int(n.get("tipo", -1))
		_TPerg.marca(_lienzo, offset, celda_px, n["cell"], _TPerg.color_de_tipo(tipo), _TPerg.glifo_de(tipo))
		_hit(offset, celda_px, n["cell"], radio, _TPerg.nombre_de_tipo(tipo))

	# 3) NODOS AGOTADOS al cartografiar: apagados, y el tooltip dice cuanto les falta. Cuando la cuenta atras VENCE se
	# pintan como VIVOS: el respawn corre en tiempo real, asi que a esa hora el nodo ya ha brotado de verdad.
	for celda in agotados:
		var e = agotados[celda]
		# Saves viejos guardaban solo el sello (float); los nuevos, un dict con color y tipo.
		var sello: float = float(e["t"]) if e is Dictionary else float(e)
		var falta: float = Game.recolectar.RESPAWN_SEGUNDOS - (Game.reloj_pisos.reloj_mundo() - sello)
		var tipo_ag: int = int(e.get("tipo", -1)) if e is Dictionary else -1
		var color: Color = _TPerg.color_de_tipo(tipo_ag)
		var glifo: String = _TPerg.glifo_de(tipo_ag)
		var nombre: String = _TPerg.nombre_de_tipo(tipo_ag)
		_TPerg.marca(_lienzo, offset, celda_px, celda, color, glifo, falta > 0.0)
		_hit(offset, celda_px, celda, radio, nombre if falta <= 0.0 else "%s (vuelve en %d min)" % [nombre, int(ceil(falta / 60.0))])

	# 4) EL LAGO: el agua la pinta el plano; aqui solo lo que dice el tooltip.
	for est in (snap.get("estanques", []) as Array):
		_hit(offset, celda_px, est["cell"], maxf(radio, celda_px * 3.0), "Lago (se puede pescar)")

	# 5) ESCALERAS y SALIDAS: los puntos por los que de verdad te orientas. Los ULTIMOS, para que no los tape nada.
	for esc in (snap.get("escaleras", []) as Array):
		var sube: bool = bool(esc["sube"])
		_TPerg.marca(_lienzo, offset, celda_px, esc["cell"], _TPerg.SUBE if sube else _TPerg.BAJA, "sube" if sube else "baja")
		_hit(offset, celda_px, esc["cell"], radio, ("Subir al piso %d" % (_piso_viendo - 1)) if sube else ("Bajar al piso %d" % (_piso_viendo + 1)))
	for celda_salida in (snap.get("salidas", []) as Array):
		_TPerg.marca(_lienzo, offset, celda_px, celda_salida, _TPerg.PUEBLO, "pueblo")
		_hit(offset, celda_px, celda_salida, radio, "Salida al pueblo")


func _hit(offset: Vector2, celda_px: float, celda: Vector2i, r: float, texto: String) -> void:
	_hits.append({"pos": offset + (Vector2(celda) + Vector2(0.5, 0.5)) * celda_px, "r": r, "texto": texto})
