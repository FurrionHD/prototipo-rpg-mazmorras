# ============================================================
#  debug_panel.gd  (CanvasLayer creada por codigo desde el jugador)
#  Panel de DEBUG clicable, disponible en CUALQUIER sala. Herramientas:
#   - STATS: escribir las 5 habilidades y aplicarlas.
#   - ENEMIGO: presets Base/200/500/Cheto + selector de PISO.
#   - FORJA: crear un objeto (que + cual + tier + rareza + mejoras) y meterlo
#     en el baul. Equipar se hace desde el menu de personaje [C].
#   - MEJORAS: mejorar el objeto YA EQUIPADO en un slot (segun su rareza).
#  Todo por codigo (UI placeholder). Mientras esta abierto congela al jugador.
# ============================================================

extends CanvasLayer

const ARMOR_PREFIX := ["cuero", "hierro", "hierro_completo", "placas", "tela"]  # idx -> material
const ARMOR_LABELS := ["Cuero", "Hierro", "Hierro compl.", "Placas", "Tela"]
# FORJA: que se puede crear. [etiqueta, clave]. Las claves de armadura son el slot.
const FORJA_CATS := [["Arma", "arma"], ["Escudo", "escudo"], ["Varita", "varita"],
	["Herramienta", "herramienta"], ["Mochila", "mochila"],
	["Casco", "casco"], ["Pecho", "pecho"], ["Manos", "manos"],
	["Pantalon", "pantalones"], ["Botas", "botas"]]
# Las claves que NO son un slot de armadura. Se comprueba contra ESTA lista (y no "todo lo que no
# sea arma/escudo/varita") porque al meter categorias nuevas lo segundo las manda a ARMOR_LABELS y
# rompe el indice del desplegable.
const FORJA_NO_ARMADURA := ["arma", "escudo", "varita", "herramienta", "mochila"]
# La VETA del metal con el que se forja una herramienta (su item_meta["banda"]). Solo las
# herramientas la usan: sube la afinidad y el ahorro de golpes (ver Upgrades.tool_mods).
const FORJA_VETAS := ["En bruto", "Veteado", "Profundo"]
const FORJA_SHIELDS := ["res://resources/shields/escudo_pequeno.tres",
	"res://resources/shields/escudo_normal.tres",
	"res://resources/shields/escudo_grande.tres"]
const FORJA_WANDS := ["res://resources/wands/varita.tres"]
const ENEMY_PRESETS := [["Base", -1], ["200", 200], ["500", 500], ["Cheto", 999]]
# Slots para el selector de MEJORAS: [etiqueta, clave].
const MEJ_SLOTS := [["Principal", "main"], ["Secundaria", "off"], ["Casco", "casco"],
	["Pecho", "pecho"], ["Manos", "manos"], ["Pantalones", "pantalones"], ["Botas", "botas"]]

var _panel: PanelContainer = null
var _open: bool = false

var _stat_edits: Dictionary = {}
var _enemy_edits: Dictionary = {}   # habilidades del enemigo, una LineEdit por stat
var _enemy_buttons: Array = []
var _floor_edit: LineEdit = null
var _desarrollo_list: VBoxContainer = null   # contadores ocultos de los desarrollos
# FORJA
var _forja_cat_opt: OptionButton = null
var _forja_item_opt: OptionButton = null
var _forja_tier: int = 1
var _forja_rareza: int = Upgrades.Rareza.COMUN
var _forja_banda: int = 0                # veta del metal, SOLO herramientas (ver FORJA_VETAS)
var _forja_veta_opt: OptionButton = null  # se oculta en las categorias que no la usan
var _forja_mejoras: Dictionary = {}      # categoria -> nº de mejoras
var _forja_rows: VBoxContainer = null
var _forja_nombre: Label = null
# HECHIZOS (KAN-56)
var _spell_checks: Dictionary = {}       # path .tres -> CheckBox
# MATERIALES (baul del Hogar, para probar la boticaria)
var _mat_cat_opt: OptionButton = null
var _mat_material_opt: OptionButton = null
var _mat_calidad_opt: OptionButton = null
var _mat_cantidad_spin: SpinBox = null
var _mat_cats: Array = []   # [{nombre:String, rutas:Array}] (Todos + una por categoria)
var _obj_cat_opt: OptionButton = null
var _obj_opt: OptionButton = null
var _obj_cantidad_spin: SpinBox = null
var _obj_cats: Array = []   # igual que _mat_cats, pero de consumibles
# MEJORAS
var _mej_slot_opt: OptionButton = null
var _mej_info: Label = null
var _mej_rows: VBoxContainer = null


# OptionButton de tier (T1..T3). El callback recibe el TIER (1..3).
func _make_tier_opt(cb: Callable) -> OptionButton:
	var opt := OptionButton.new()
	for t in [1, 2, 3]:
		opt.add_item("T%d" % t, t)
	opt.item_selected.connect(func(idx): cb.call(idx + 1))
	return opt

# OptionButton de rareza (0..6). El callback recibe la rareza (0..6).
func _make_rareza_opt(cb: Callable) -> OptionButton:
	var opt := OptionButton.new()
	for i in Upgrades.RAREZA_NOMBRE.size():
		opt.add_item(Upgrades.RAREZA_NOMBRE[i], i)
	opt.item_selected.connect(func(idx): cb.call(idx))
	return opt


func _ready() -> void:
	layer = MenuScaffold.CAPA_DEV
	add_to_group("panel_dev")   # para que los tres paneles de dev se ordenen entre si
	# Quien lo abre es el icono de consola de la botonera del HUD, que lo busca por este grupo (ver
	# hud._montar_botonera). Ya no hay boton propio: era un "DEBUG" de texto con el estilo por
	# defecto de Godot, abajo a la izquierda y lejos del resto de la interfaz.
	add_to_group("debug_panel")

	# El panel cuelga de la esquina de arriba a la derecha, DEBAJO de la botonera: se abre donde
	# esta el boton que lo abre. Antes salia por la esquina de abajo a la izquierda.
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_right = -Hud.ICONO_MARGEN - Tactil.borde.x
	_panel.offset_top = Hud.ICONO_MARGEN + Tactil.borde.y + Hud.icono_lado() + 8.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_panel.visible = false
	add_child(_panel)
	# EL CONTENIDO SE MONTA AL ABRIRLO (_construir), no aqui: el jugador crea este panel en CADA escena (pueblo y cada
	# piso) y montarlo eran ~190 ms de cada cambio de escena para un panel que casi nunca se abre (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(margin)

	# Scroll para que no se salga por arriba con tantas secciones.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(380, 560)
	margin.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)

	_build_atajos(vb)
	_sep(vb)
	_build_hora(vb)
	_sep(vb)
	_build_stats(vb)
	_sep(vb)
	_build_desarrollo(vb)
	_sep(vb)
	_build_enemy(vb)
	_sep(vb)
	_build_dinero(vb)
	_sep(vb)
	_build_forja(vb)
	_sep(vb)
	_build_spells(vb)
	_sep(vb)
	_build_mejoras(vb)
	_sep(vb)
	_build_objetos(vb)
	_sep(vb)
	_build_materiales(vb)
	_sep(vb)
	_build_encargos(vb)


# --- Secciones -----------------------------------------------

func _header(vb: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	vb.add_child(l)

func _sep(vb: VBoxContainer) -> void:
	vb.add_child(HSeparator.new())


# ENCARGOS: saltarse la espera. Un encargo dura entre 1 y 8 HORAS DE RELOJ REAL, asi que sin esto
# probar el ciclo entero o mirar el balance del boton seria inviable.
# LOS ATAJOS QUE ANTES ERAN TECLAS (U/H/R/T/P/B/N). Vivian sueltos en la build normal y cualquiera
# los pulsaba sin querer: en el playtest del 16/08 una U a media mazmorra CONSOLIDO el estado y
# falseo la medicion de la sesion entera (parecia que un tanque habia subido 3 cuando habia subido
# 31). Aqui hay que venir a buscarlos, que es justo lo que se queria.
#
# La Ñ (informe) sigue siendo tecla: solo lee, y es el instrumento con el que se diagnostica.
func _build_atajos(vb: VBoxContainer) -> void:
	_header(vb, "ATAJOS DE DEV (antes eran teclas)")

	# El mas peligroso primero y con su aviso: consolidar fuera del altar cambia la partida.
	var cons := Button.new()
	cons.text = "Consolidar estado (era U)"
	cons.tooltip_text = "Vuelca lo ganado al visible, como el altar pero desde donde estes. " \
		+ "OJO: cambia la partida de verdad y falsea cualquier medicion a medias."
	cons.pressed.connect(func():
		Game.excelia.actualizar_estado()
		_sync_from_game())
	vb.add_child(cons)

	var fila1 := HBoxContainer.new()
	fila1.add_theme_constant_override("separation", 6)
	vb.add_child(fila1)
	_atajo(fila1, "Curar (H)", "Vida y maná llenos en el próximo combate.", Game.dev.dev_curar)
	_atajo(fila1, "Respawn (R)", "La sala vuelve a poblar TU piso y rebrotan los nodos picados. No te mueve.", Game.dev.dev_respawn)

	var fila2 := HBoxContainer.new()
	fila2.add_theme_constant_override("separation", 6)
	vb.add_child(fila2)
	# La arena de pruebas ya no esta aqui: se entra por su porton del pueblo.
	_atajo(fila2, "Brote", "La sala revienta la pared más a mano de ti y suelta un brote de bichos.", Game.dev.dev_brote)

	var fila3 := HBoxContainer.new()
	fila3.add_theme_constant_override("separation", 6)
	vb.add_child(fila3)
	_atajo(fila3, "Tabla spawns (P)", "Tira 200 veces la tabla del piso y cuenta qué sale (consola).",
		Game.dev.dev_test_spawns)
	_atajo(fila3, "+10 min (N)", "La sala adelanta 10 min el reloj de los nodos picados de tu piso (los que toquen rebrotan para todos).",
		Game.dev.dev_saltar_reloj)

	# EL JEFE, YA. Un jefe caido tarda diez minutos de RELOJ DE PARED en volver (Game.reloj_jefes.BOSS_RESPAWN):
	# probar dos veces seguidas su pelea costaba mas espera que juego. El boton lo planta por el camino
	# normal (temblor, boquete, salida del agujero), asi que lo que se prueba es la escena de verdad.
	var jefe := Button.new()
	jefe.text = "Traer al jefe ahora (pisos %s)" % ", ".join(
		Game.reloj_jefes.BOSSES.keys().map(func(p): return str(p)))
	jefe.tooltip_text = "Planta el jefe de ESTE piso sin esperar sus 10 minutos, y le levanta el " \
		+ "sello (el cartel de la sala deja de contar).\n\nSolo en un piso de jefe, y solo si no " \
		+ "hay uno de pie ya."
	jefe.pressed.connect(func():
		var motivo: String = Game.dev.dev_forzar_jefe()
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("mostrar_toast"):
			hud.mostrar_toast("[dev] " + ("el jefe está saliendo" if motivo.is_empty() else motivo))
		if motivo.is_empty():
			_toggle())   # el panel tapa la sala: se cierra para ver salir al bicho
	vb.add_child(jefe)
	_atajo(fila3, "Abrir ruina", "La sala abre YA la ruina de este piso más cerca de ti (temblor, bichos y cofres).",
		func(): Net.ruinas.get_node("Dev").pedir())

	var inf := Button.new()
	inf.text = "Informe de la partida (sigue en la tecla Ñ)"
	inf.tooltip_text = "Vuelca al log y a un fichero el estado de todos los personajes. Solo LEE."
	inf.pressed.connect(Game.dev.dev_informe)
	vb.add_child(inf)

	_build_hitboxes(vb)


# VER LAS CAJAS. Va con leyenda porque son CUATRO cosas de colores y sin ella el mapa se llena de
# rayas que no dicen nada.
#
# El interruptor esta aqui y no en una tecla por lo mismo que los demas atajos: una tecla suelta se
# pulsa sin querer, y ademas esto hay que poder dejarlo encendido un rato mientras se juega, que es
# justo lo contrario de un atajo de una pulsacion.
func _build_hitboxes(vb: VBoxContainer) -> void:
	var cb := CheckButton.new()
	cb.text = "Ver las cajas (hitboxes)"
	cb.tooltip_text = "Dibuja las dos cajas de cada personaje y el hueco hasta cada enemigo.\n" \
		+ "El visor de colisiones de Godot NO sirve aquí: la caja con la que te pegan " \
		+ "no es un nodo, es un rectángulo calculado."
	cb.set_pressed_no_signal(Game.dev_hitboxes)
	cb.toggled.connect(func(on: bool): Game.dev_hitboxes = on)
	vb.add_child(cb)

	var leyenda := Label.new()
	leyenda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leyenda.add_theme_font_size_override("font_size", 11)
	leyenda.text = "Cian: la huella de los pies (choca con muros).  " \
		+ "Rosa: el cuerpo con el que te pegan, y el hueco en px (rojo = tocándose).  " \
		+ "Amarillo: el cono del espadazo.  Verde: alcance de la F.  Gris: la roca."
	leyenda.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	vb.add_child(leyenda)


# LA HORA DEL PUEBLO (CicloDia). Un dia entero son 40 minutos reales: sin esto, ver la noche o el
# atardecer era esperar. Nada de esto se guarda: al cerrar el juego vuelve la hora de verdad.
#
# ELEGIR UN MOMENTO NO CONGELA LA HORA: salta ahi y sigue corriendo. La primera version la congelaba y
# el usuario se quedo esperando la noche en un atardecer eterno. Congelar es una casilla aparte.
var _hora_slider: HSlider = null
var _hora_label: Label = null
var _hora_congelar: CheckButton = null
var _hora_rapido: CheckButton = null

func _build_hora(vb: VBoxContainer) -> void:
	_header(vb, "HORA DEL PUEBLO (día y noche)")
	_hora_label = Label.new()
	vb.add_child(_hora_label)

	_hora_slider = HSlider.new()
	_hora_slider.min_value = 0.0
	_hora_slider.max_value = CicloDia.CICLO - 1.0
	_hora_slider.step = 5.0
	_hora_slider.tooltip_text = "Arrastra para saltar a otro momento del ciclo."
	_hora_slider.value_changed.connect(func(v: float):
		CicloDia.saltar_a(v)
		_refrescar_hora())
	vb.add_child(_hora_slider)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	vb.add_child(fila)
	# Al PRINCIPIO de cada tramo (un poco antes del atardecer y del amanecer, para verlos enteros).
	var momentos := [["Amanecer", CicloDia.CICLO - 20.0],
		["Día", CicloDia.T_DIA + 10.0],
		["Atardecer", CicloDia.T_ATARDECER - 20.0],
		["Noche", CicloDia.T_NOCHE + 10.0]]
	for m in momentos:
		var s: float = m[1]
		_atajo(fila, m[0], "Salta al %s; la hora sigue corriendo desde ahí." % String(m[0]).to_lower(),
			func():
				CicloDia.saltar_a(s)
				_refrescar_hora())
	# LOS GUARDIAS cambian de turno cada 20 minutos (GuardiasPlan.TURNO): salta a 3 s antes del siguiente
	# cambio para ver el relevo entero (sale de casa, cuartel, relevo en el porton, vuelta a casa).
	_atajo(fila, "Cambio de turno", "Salta a 3 s antes del siguiente cambio de guardia; la hora sigue corriendo.",
		func():
			var ahora: float = CicloDia.segundo()
			var cambio: float = GuardiasPlan.TURNO if ahora < GuardiasPlan.TURNO else CicloDia.CICLO
			CicloDia.saltar_a(fposmod(cambio - 3.0, CicloDia.CICLO))
			_refrescar_hora())

	var fila2 := HBoxContainer.new()
	fila2.add_theme_constant_override("separation", 6)
	vb.add_child(fila2)
	_hora_congelar = CheckButton.new()
	_hora_congelar.text = "Congelar"
	_hora_congelar.tooltip_text = "Para la hora donde está."
	_hora_congelar.toggled.connect(func(on: bool):
		var s: float = CicloDia.segundo()
		CicloDia.hora_forzada = s if on else -1.0
		if not on:
			CicloDia.saltar_a(s)
		_refrescar_hora())
	fila2.add_child(_hora_congelar)
	_hora_rapido = CheckButton.new()
	_hora_rapido.text = "Rápido (40 s)"
	_hora_rapido.tooltip_text = "El día entero en 40 segundos, en bucle."
	_hora_rapido.toggled.connect(func(on: bool):
		var s: float = CicloDia.segundo()
		CicloDia.acelerado = on
		CicloDia.saltar_a(s)
		_refrescar_hora())
	fila2.add_child(_hora_rapido)
	_atajo(fila2, "Hora real", "Quita saltos, congelado y rápido: vuelve al reloj de verdad.", func():
		CicloDia.hora_forzada = -1.0
		CicloDia.acelerado = false
		CicloDia.salto_debug = 0.0
		_hora_congelar.set_pressed_no_signal(false)
		_hora_rapido.set_pressed_no_signal(false)
		_refrescar_hora())
	_refrescar_hora()


func _refrescar_hora() -> void:
	if _hora_label == null:
		return
	var s: float = CicloDia.segundo()
	var modo: String = "congelada" if CicloDia.hora_forzada >= 0.0 \
		else ("rápido" if CicloDia.acelerado else "corriendo")
	_hora_label.text = "%s  (min %d:%02d de 40, %s)" % [CicloDia.momento(s), int(s / 60.0), int(s) % 60, modo]
	_hora_slider.set_value_no_signal(s)


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		_refrescar_hora()


func _atajo(fila: HBoxContainer, txt: String, ayuda: String, accion: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = ayuda
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(accion)
	fila.add_child(b)


func _build_encargos(vb: VBoxContainer) -> void:
	_header(vb, "ENCARGOS (%d en marcha)" % Game.encargos.size())

	var b := Button.new()
	b.text = "Terminar TODOS los encargos ya"
	b.tooltip_text = "Como si hubiera pasado su tiempo entero: el resultado es el mismo que si " \
		+ "hubieras esperado de verdad, así que sirve para mirar el balance y no solo la UI."
	b.pressed.connect(func():
		var n: int = Game.encargos_grupo.dev_terminar_encargos()
		print("[dev] %d encargo(s) terminados: pásate por el Hogar a recogerlos." % n)
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("mostrar_toast"):
			hud.mostrar_toast("[dev] %d encargo(s) listos para recoger." % n))
	vb.add_child(b)

	# Saltar el reloj del sistema es lo que de verdad prueba que cuentan CON EL JUEGO CERRADO:
	# adelanta el reloj de los encargos sin resolver nada, y el tick de siempre hace el resto.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	for horas in [1, 4, 8]:
		var s := Button.new()
		s.text = "+%d h" % horas
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.tooltip_text = "Adelanta el reloj de pared %d hora(s). No resuelve nada: lo hace " \
			% horas + "el repaso normal, igual que al volver de haber cerrado el juego.\n\n" \
			+ "Mueve TODO lo que va por reloj real: los encargos, el respawn de los jefes, las " \
			+ "vetas picadas y el banco de peces."
		s.pressed.connect(func():
			Encargos.desfase_prueba += horas * 3600
			print("[dev] reloj de pared +%d h (desfase total: %d h)" % [
				horas, Encargos.desfase_prueba / 3600]))
		row.add_child(s)

	# ¿TRAERLOS A LA MITAD PAGA LA MITAD? La pregunta del playtest ("los mande 8 h, los devolvi a las
	# 4 y me dio 1 de Fuerza"). Resuelve cada encargo dos veces -entero y a la mitad- sin aplicar
	# nada, y de paso enciende el desglose de ganar() para ver los tres factores por separado.
	var cmp := Button.new()
	cmp.text = "Medir: encargo entero vs traído a la mitad"
	cmp.tooltip_text = "No aplica nada ni toca los encargos: los resuelve aparte, con su misma " \
		+ "semilla, a su duración entera y a la mitad. Si la segunda no es ~la mitad, ahí está el " \
		+ "fallo.\n\nEnciende también el desglose de excelia (base × reto × rendimientos " \
		+ "decrecientes) en la consola."
	cmp.pressed.connect(func():
		Game.excelia.desglose_excelia = true
		for e_ in Game.encargos:
			Game.encargos_grupo.dev_comparar_traer(int((e_ as Dictionary).get("id", 0)))
		if Game.encargos.is_empty():
			print("[dev] no hay encargos en marcha que medir."))
	vb.add_child(cmp)


func _build_desarrollo(vb: VBoxContainer) -> void:
	_header(vb, "SUBIR DE NIVEL (Nv %d)" % Game.player_level)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)

	var b_trig := Button.new()
	b_trig.text = "Marcar guardián vencido"
	b_trig.pressed.connect(func():
		Game.guardianes_vencidos[Game.player_level + 1] = true
		print("[debug] Guardián del nivel ", Game.player_level + 1, " marcado como vencido."))
	row.add_child(b_trig)

	var b_c := Button.new()
	b_c.text = "Fuerza a rango C (600)"
	b_c.pressed.connect(func():
		Game.dev.debug_set_abilities(600, Game.player_resistencia, Game.player_destreza,
			Game.player_agilidad, Game.player_magia)
		print("[debug] Fuerza fijada a 600 (rango C)."))
	row.add_child(b_c)

	var b_up := Button.new()
	b_up.text = "Forzar subida (elegir desarrollo)"
	b_up.pressed.connect(func():
		if not Game.excelia.puede_subir_nivel():
			Game.guardianes_vencidos[Game.player_level + 1] = true
			if not Game.excelia.tiene_rango_c(Game.grupo.lider()):
				Game.dev.debug_set_abilities(600, Game.player_resistencia, Game.player_destreza,
					Game.player_agilidad, Game.player_magia)
		_toggle()   # cierra el panel de debug
		var menu: Node = get_tree().get_first_node_in_group("desarrollo_menu")
		if menu != null and menu.has_method("abrir"):
			menu.abrir())
	vb.add_child(b_up)

	# --- Contadores OCULTOS de los desarrollos ---
	# Este es el UNICO sitio del juego donde se ven. En la forja/peleteria/boticaria no se pintan
	# a proposito: el jugador se gana la habilidad sin saber que la esta ganando.
	# SON DEL QUE VA EN CABEZA. Todos (los de oficio tambien) viven en su ficha, asi que cambiando de
	# lider y reabriendo el panel se ven los de otro. Ojo: NO se pide por Game, que para los de
	# combate apunta al lider y para los de oficio al ARTESANO elegido; pidiendolo asi salia la
	# Herreria del artesano clavada al lado de los numeros del lider, y parecia que el oficio fuese
	# del grupo entero. Ver Game.desarrollos.contador_de.
	_sep(vb)
	_header(vb, "Contadores ocultos del LÍDER (no se ven en el juego)")
	_desarrollo_list = VBoxContainer.new()
	vb.add_child(_desarrollo_list)

	var b_fill := Button.new()
	b_fill.text = "Rellenar contadores del líder (desbloquear todo)"
	b_fill.pressed.connect(func():
		var pj: PersonajeData = Game.grupo.lider()
		for d in Game.excelia.DESARROLLOS:
			if str(d.get("req", "")) != "exp":
				continue
			Game.desarrollos.poner_contador(pj, str(d["contador"]), float(d["umbral"]))
		print("[debug] Contadores de desarrollo de %s al umbral: todo desbloqueado." % pj.nombre)
		_sync_desarrollo())
	vb.add_child(b_fill)


# Pinta cada desarrollo con su contador y su umbral. Se refresca al abrir el panel.
func _sync_desarrollo() -> void:
	if _desarrollo_list == null:
		return
	MenuScaffold.vaciar(_desarrollo_list)
	var quien: PersonajeData = Game.grupo.lider()
	for d in Game.excelia.DESARROLLOS:
		var p: Dictionary = Game.desarrollos.desarrollo_progreso(d, quien)
		var rango: int = int(p["rango"])
		var estado: String
		var col: Color
		if rango >= 1:
			estado = "rango %s (%d/10)" % [str(p["letra"]), rango]
			col = Color(0.6, 0.8, 0.6)
		elif bool(p["cumplido"]):
			estado = "disponible"
			col = Color(1.0, 0.85, 0.4)
		else:
			estado = "bloqueado"
			col = Color(0.6, 0.6, 0.6)
		# valor / umbral del SIGUIENTE rango (o el desbloqueo si aun no lo tienes).
		var detalle: String = "%s %s / %s" % [str(p["contador"]),
			str(snappedf(float(p["valor"]), 0.1)), str(snappedf(float(p["umbral"]), 0.1))]
		var l := Label.new()
		l.text = "  %-22s %-34s %s" % [str(d["nombre"]), detalle, estado]
		l.add_theme_color_override("font_color", col)
		_desarrollo_list.add_child(l)


func _build_stats(vb: VBoxContainer) -> void:
	_header(vb, "STATS (escribe y Aplicar)")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)
	var keys := [["F", "fuerza"], ["R", "resistencia"], ["D", "destreza"],
		["A", "agilidad"], ["M", "magia"], ["V", "voluntad"]]
	for k in keys:
		var lbl := Label.new()
		lbl.text = k[0]
		row.add_child(lbl)
		var e := LineEdit.new()
		e.custom_minimum_size = Vector2(48, 0)
		e.alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.text_submitted.connect(func(_t): _apply_stats())
		row.add_child(e)
		_stat_edits[k[1]] = e
	var apply := Button.new()
	apply.text = "Aplicar"
	apply.pressed.connect(_apply_stats)
	row.add_child(apply)


func _build_enemy(vb: VBoxContainer) -> void:
	# Habilidades del ENEMIGO, como las tuyas: se escriben una a una. Lo que dejes VACIO se
	# queda en su valor natural (el reparto por pesos del piso), asi se puede aislar UNA stat.
	_header(vb, "Habilidades del ENEMIGO (vacío = natural)")
	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 4)
	vb.add_child(erow)
	for k in [["F", "fuerza"], ["R", "resistencia"], ["D", "destreza"],
			["A", "agilidad"], ["M", "magia"], ["V", "voluntad"]]:
		var l := Label.new()
		l.text = k[0]
		erow.add_child(l)
		var e := LineEdit.new()
		e.custom_minimum_size = Vector2(48, 0)
		e.alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.placeholder_text = "—"
		e.text_submitted.connect(func(_t): _apply_enemy_stats())
		erow.add_child(e)
		_enemy_edits[k[1]] = e
	var eapply := Button.new()
	eapply.text = "Aplicar"
	eapply.pressed.connect(_apply_enemy_stats)
	erow.add_child(eapply)

	_header(vb, "Presets rápidos")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)
	for preset in ENEMY_PRESETS:
		var b := Button.new()
		b.text = preset[0]
		b.toggle_mode = true
		b.pressed.connect(_set_enemy.bind(preset[1]))
		row.add_child(b)
		_enemy_buttons.append([b, preset[1]])
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 4)
	vb.add_child(frow)
	var flbl := Label.new()
	flbl.text = "Piso"
	frow.add_child(flbl)
	_floor_edit = LineEdit.new()
	_floor_edit.custom_minimum_size = Vector2(48, 0)
	_floor_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_edit.text_submitted.connect(func(_t): _apply_floor())
	frow.add_child(_floor_edit)
	var fapply := Button.new()
	fapply.text = "Aplicar"
	fapply.pressed.connect(_apply_floor)
	frow.add_child(fapply)

	# (El modo prueba -- muñeco de DPS / pegador -- se mudo al panel del SPAWNER: solo tiene
	# sentido en la arena, y estando alli se apaga solo al salir en vez de seguirte a la
	# mazmorra de verdad dejandote invulnerable. Ver spawner.gd.)


# ============================================================
#  FORJA: crear un objeto y meterlo en el baul
# ============================================================
#  Eliges QUE (arma / escudo / varita / pieza de armadura), CUAL dentro de esa
#  categoria, su TIER, su RAREZA (que decide cuantas mejoras admite) y repartes
#  las MEJORAS. "Crear" duplica la plantilla .tres: cada copia es un objeto
#  propio con sus stats, asi que puedes forjar dos espadas cortas y llevar una
#  en cada mano. NO se equipa: se equipa desde el menu de personaje [C].

# ============================================================
#  DINERO: meterse monedas a mano
#
#  POR QUE HACE FALTA, y por que estos numeros: es para probar el GACHA. Una tirada son 2.000
#  monedas y la x10 son 18.000, asi que con los ingresos normales una tarde de pruebas se va en
#  bajar a la mazmorra a por cristales en vez de en mirar lo que se queria mirar. Y el mitico esta
#  a ~1.000.000 de coste esperado: sin un boton de millon, el chase no se puede ver ni una vez.
#
#  Los saltos son x10 a proposito (mil, diez mil, cien mil, millon) y no cantidades "redondas de
#  tienda": lo que se pide aqui no es comprarse una espada, es tener DE SOBRA para no volver.
# ============================================================

const DINERO_SALTOS := [1000, 10000, 100000, 1000000]

var _dinero_lbl: Label = null

func _build_dinero(vb: VBoxContainer) -> void:
	_header(vb, "DINERO (para probar el gacha)")
	_dinero_lbl = Label.new()
	vb.add_child(_dinero_lbl)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	vb.add_child(fila)
	for n in DINERO_SALTOS:
		# EL VALOR SE CAPTURA POR VALOR en la lambda, que es lo que se quiere aqui: cada boton se
		# lleva SU cantidad. Capturando la variable del bucle, los cuatro darian el ultimo salto.
		_atajo(fila, "+%s" % _con_puntos(n), "Te ingresa %s monedas" % _con_puntos(n),
			func() -> void: _dar_dinero(n))
	# Y a cero, para lo contrario: comprobar que la pantalla se comporta SIN dinero (los botones de
	# meditar se apagan, el aviso de "No te llega"...). Sin esto habria que gastarselo a mano.
	_atajo(fila, "A cero", "Te deja sin monedas, para ver la pantalla sin poder pagar",
		func() -> void: _dar_dinero(-Game.money))
	_sync_dinero()


func _dar_dinero(n: int) -> void:
	# NO se usa Game.tienda.ingresar: esa suma solo positivos (maxi(0, n)), asi que no sabe restar y el
	# boton de "A cero" no haria nada. Aqui se toca el campo, que para eso es el panel de trampas.
	Game.money = maxi(0, Game.money + n)
	_sync_dinero()


func _sync_dinero() -> void:
	if _dinero_lbl != null and is_instance_valid(_dinero_lbl):
		_dinero_lbl.text = "Tienes %s monedas" % _con_puntos(Game.money)


# 1234567 -> "1.234.567". El dinero de las pruebas llega a siete cifras y sin los puntos no hay
# forma de leer de un vistazo si te has puesto cien mil o un millon.
func _con_puntos(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _build_forja(vb: VBoxContainer) -> void:
	_header(vb, "FORJA (crear objeto -> baúl)")

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vb.add_child(row1)
	_forja_cat_opt = OptionButton.new()
	for i in FORJA_CATS.size():
		_forja_cat_opt.add_item(FORJA_CATS[i][0], i)
	_forja_cat_opt.item_selected.connect(func(_i): _on_forja_cat())
	row1.add_child(_forja_cat_opt)
	_forja_item_opt = OptionButton.new()
	_forja_item_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forja_item_opt.item_selected.connect(func(_i): _on_forja_item())
	row1.add_child(_forja_item_opt)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vb.add_child(row2)
	row2.add_child(_make_tier_opt(_on_forja_tier))
	row2.add_child(_make_rareza_opt(_on_forja_rareza))
	_forja_veta_opt = OptionButton.new()
	for i in FORJA_VETAS.size():
		_forja_veta_opt.add_item(FORJA_VETAS[i], i)
	_forja_veta_opt.select(0)
	_forja_veta_opt.item_selected.connect(_on_forja_veta)
	row2.add_child(_forja_veta_opt)
	_forja_nombre = Label.new()
	_forja_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_forja_nombre)

	_forja_rows = VBoxContainer.new()
	_forja_rows.add_theme_constant_override("separation", 3)
	vb.add_child(_forja_rows)

	var crear := Button.new()
	crear.text = "Crear"
	crear.pressed.connect(_on_crear)
	vb.add_child(crear)

	_on_forja_cat()


# Clave de la categoria elegida ("arma", "escudo", "varita", o un slot de armadura).
func _forja_cat() -> String:
	return FORJA_CATS[maxi(0, _forja_cat_opt.selected)][1]

# Plantillas .tres disponibles en la categoria elegida.
func _forja_paths() -> Array:
	var cat := _forja_cat()
	if cat == "arma":
		return Game.dev._dev_weapons
	if cat == "escudo":
		return FORJA_SHIELDS
	if cat == "varita":
		return FORJA_WANDS
	if cat == "herramienta":
		# Las tres plantillas salen de la MISMA constante que usa el herrero: si algun dia se añade
		# una cuarta herramienta, aparece aqui sola.
		return Game.forja.HERRAMIENTA_BASE.values()
	if cat == "mochila":
		return [Game.forja.MOCHILA_BASE]
	var res: Array = []
	for pref in ARMOR_PREFIX:
		res.append("res://resources/armor/%s_%s.tres" % [pref, cat])
	return res

func _forja_base() -> Resource:
	var paths := _forja_paths()
	if paths.is_empty():
		return null
	return load(paths[clampi(_forja_item_opt.selected, 0, paths.size() - 1)])


# Cambiar de categoria: repuebla el desplegable de items y resetea las mejoras.
func _on_forja_cat() -> void:
	_forja_item_opt.clear()
	var cat := _forja_cat()
	var paths := _forja_paths()
	var es_armadura: bool = not (cat in FORJA_NO_ARMADURA)
	for i in paths.size():
		var etiqueta: String = ARMOR_LABELS[i] if es_armadura else str(load(paths[i]).get("nombre"))
		_forja_item_opt.add_item(etiqueta, i)
	_forja_item_opt.select(0)
	# La veta solo pinta en las herramientas; en el resto crear_item recibe 0, su default de siempre.
	if _forja_veta_opt != null:
		_forja_veta_opt.visible = cat == "herramienta"
	_on_forja_item()

func _on_forja_item() -> void:
	_forja_mejoras.clear()   # otro item = otras categorias de mejora
	_rebuild_forja()

func _on_forja_tier(t: int) -> void:
	_forja_tier = t
	_rebuild_forja()

func _on_forja_veta(i: int) -> void:
	_forja_banda = clampi(i, 0, FORJA_VETAS.size() - 1)
	_rebuild_forja()

func _on_forja_rareza(r: int) -> void:
	_forja_rareza = clampi(r, 0, Upgrades.RAREZA_SLOTS.size() - 1)
	# La nueva rareza puede admitir MENOS mejoras: recorta el sobrante.
	while Upgrades.total_mejoras(_forja_mejoras) > Upgrades.rareza_slots(_forja_rareza):
		var k: String = _forja_mejoras.keys().back()
		_forja_mejoras[k] = int(_forja_mejoras[k]) - 1
		if int(_forja_mejoras[k]) <= 0:
			_forja_mejoras.erase(k)
	_rebuild_forja()


# Categorias de mejora validas para la plantilla elegida.
func _forja_categorias(base: Resource) -> Array:
	if base is WeaponData:
		return Upgrades.weapon_categories(base as WeaponData)
	if base is WandData:
		return Upgrades.wand_categories()
	if base is ArmorData:
		return Upgrades.armor_categories(base as ArmorData)
	if base is ShieldData:
		return Upgrades.shield_categories()
	return []


func _add_forja_mejora(cat: String, delta: int) -> void:
	var actual: int = int(_forja_mejoras.get(cat, 0))
	if delta > 0 and Upgrades.total_mejoras(_forja_mejoras) >= Upgrades.rareza_slots(_forja_rareza):
		return  # sin slots libres para esta rareza
	var nuevo: int = maxi(0, actual + delta)
	if nuevo == 0:
		_forja_mejoras.erase(cat)
	else:
		_forja_mejoras[cat] = nuevo
	_rebuild_forja()


func _rebuild_forja() -> void:
	if _forja_rows == null:
		return
	MenuScaffold.vaciar(_forja_rows)
	var base := _forja_base()
	var usadas: int = Upgrades.total_mejoras(_forja_mejoras)
	var maxm: int = Upgrades.rareza_slots(_forja_rareza)
	var nombre: String = "?" if base == null else str(base.get("nombre"))
	if usadas > 0:
		nombre += " +%d" % usadas
	_forja_nombre.text = "%s   (%d/%d mejoras)" % [nombre, usadas, maxm]

	var cats := _forja_categorias(base)
	if cats.is_empty():
		var l := Label.new()
		l.text = "(este objeto no admite mejoras)"
		_forja_rows.add_child(l)
		return
	for cat in cats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_forja_rows.add_child(row)
		var name_l := Label.new()
		name_l.text = Upgrades.cat_nombre(cat)
		name_l.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_l)
		var minus := Button.new()
		minus.text = "-"
		minus.pressed.connect(_add_forja_mejora.bind(cat, -1))
		row.add_child(minus)
		var cnt := Label.new()
		cnt.text = str(int(_forja_mejoras.get(cat, 0)))
		cnt.custom_minimum_size = Vector2(24, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cnt)
		var plus := Button.new()
		plus.text = "+"
		plus.pressed.connect(_add_forja_mejora.bind(cat, 1))
		row.add_child(plus)


func _on_crear() -> void:
	var base := _forja_base()
	if base == null:
		return
	# La BANDA solo la usan las herramientas: en las demas categorias el selector esta oculto y vale 0,
	# que es el default con el que crear_item ha nacido siempre.
	var banda: int = _forja_banda if _forja_cat() == "herramienta" else 0
	var item: Resource = Game.objetos.crear_item(base, _forja_tier, _forja_rareza, _forja_mejoras, true, banda)
	print("[dev] Forjado y añadido al baúl: ", Game.escaparate.item_display_name(item))


# OBJETOS (KAN-57): botones para AÑADIR pociones al inventario (Game.consumables).
# El jugador las usa con "Objeto" en combate o con [Q] fuera de combate.
# TODOS los consumibles, sacados de las carpetas (Game.plantillas_item.rutas_consumibles): antes eran seis pociones
# escritas a mano y el resto (grimorios, platos, cebos, antidotos...) no se podia añadir para probar.
# Misma cascada que los materiales: clase -> objeto (o todos) -> cantidad -> Añadir.
func _build_objetos(vb: VBoxContainer) -> void:
	_header(vb, "OBJETOS (añadir a la bolsa)")
	_obj_cats = _categorias_consumibles()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	_obj_cat_opt = OptionButton.new()
	_obj_cat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in _obj_cats.size():
		_obj_cat_opt.add_item("%s (%d)" % [_obj_cats[i]["nombre"], (_obj_cats[i]["rutas"] as Array).size()], i)
	_obj_cat_opt.select(0)
	_obj_cat_opt.item_selected.connect(_poblar_objetos)
	row.add_child(_obj_cat_opt)
	_obj_opt = OptionButton.new()
	_obj_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_obj_opt)
	_poblar_objetos(0)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vb.add_child(row2)
	var lc := Label.new()
	lc.text = "Cantidad (de cada)"
	row2.add_child(lc)
	_obj_cantidad_spin = SpinBox.new()
	_obj_cantidad_spin.min_value = 1
	_obj_cantidad_spin.max_value = 99
	_obj_cantidad_spin.value = 1
	row2.add_child(_obj_cantidad_spin)
	var add := Button.new()
	add.text = "Añadir a la bolsa"
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.pressed.connect(_on_add_objetos)
	row2.add_child(add)


func _poblar_objetos(cat_idx: int) -> void:
	_obj_opt.clear()
	_obj_opt.add_item("Todos de la clase", 0)
	if cat_idx < 0 or cat_idx >= _obj_cats.size():
		return
	var rutas: Array = _obj_cats[cat_idx]["rutas"]
	for i in rutas.size():
		var c: ConsumableData = load(rutas[i]) as ConsumableData
		if c != null:
			_obj_opt.add_item(c.nombre, i + 1)
	_obj_opt.select(0)


func _on_add_objetos() -> void:
	_obj_cantidad_spin.apply()   # lo tecleado no llega a .value hasta confirmarlo (ver _on_add_materiales)
	var n: int = int(_obj_cantidad_spin.value)
	var cat_idx: int = _obj_cat_opt.get_selected_id()
	if cat_idx < 0 or cat_idx >= _obj_cats.size():
		return
	var rutas_cat: Array = _obj_cats[cat_idx]["rutas"]
	var oid: int = _obj_opt.get_selected_id()
	var rutas: Array = rutas_cat if oid == 0 else [rutas_cat[oid - 1]]
	var total: int = 0
	for r in rutas:
		var c: ConsumableData = load(r) as ConsumableData
		if c != null:
			Game.consumo.add_consumable(c, n)
			total += n
	print("[dev] Bolsa: +", total, " consumibles")


# La CLASE de un consumible para el desplegable (el mismo criterio que la pestaña del inventario).
func _clase_de(c: ConsumableData) -> String:
	if c.es_grimorio():
		return "Grimorios"
	if c.es_tocho():
		return "Tochos"
	if c.es_plato():
		return "Platos"
	if c.es_cebo():
		return "Cebos"
	if c.es_vuelta_pueblo():
		return "Piedras de retorno"
	if c.es_brebaje_de_estado():
		return "Antídotos"
	if c.da_mana() and not c.cura_hp():
		return "Pociones de maná"
	if c.cura_hp():
		return "Pociones de vida"
	return "Otros"


func _categorias_consumibles() -> Array:
	var todas: Array = Game.plantillas_item.rutas_consumibles()
	var por: Dictionary = {}
	for r in todas:
		var c: ConsumableData = load(r) as ConsumableData
		if c == null:
			continue
		var k: String = _clase_de(c)
		if not por.has(k):
			por[k] = []
		(por[k] as Array).append(r)
	var out: Array = [{"nombre": "Todos", "rutas": todas}]
	for k in ["Pociones de vida", "Pociones de maná", "Antídotos", "Grimorios", "Tochos", "Platos",
			"Cebos", "Piedras de retorno", "Otros"]:
		if por.has(k):
			out.append({"nombre": k, "rutas": por[k]})
	return out


# MATERIALES: mete materiales de crafteo en el baul del Hogar (para probar todo sin farmear).
# Cascada estilo forja: eliges CATEGORIA (Núcleos arma/armadura, Minerales, Maderas, Cueros...) ->
# MATERIAL de esa categoria (o Todos), calidad y cantidad, y Añadir. La lista se saca ESCANEANDO la
# carpeta de materiales, asi que NUNCA se queda corta: cualquier .tres nuevo sale solo.
func _build_materiales(vb: VBoxContainer) -> void:
	_header(vb, "MATERIALES (baúl del Hogar)")
	_mat_cats = _categorias_materiales()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	# Categoria.
	_mat_cat_opt = OptionButton.new()
	_mat_cat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in _mat_cats.size():
		_mat_cat_opt.add_item("%s (%d)" % [_mat_cats[i]["nombre"], (_mat_cats[i]["rutas"] as Array).size()], i)
	_mat_cat_opt.select(0)
	_mat_cat_opt.item_selected.connect(_on_mat_cat_changed)
	row.add_child(_mat_cat_opt)

	# Material (se rellena segun la categoria).
	_mat_material_opt = OptionButton.new()
	_mat_material_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_mat_material_opt)
	_poblar_materiales(0)

	var row1b := HBoxContainer.new()
	row1b.add_theme_constant_override("separation", 6)
	vb.add_child(row1b)
	_mat_calidad_opt = OptionButton.new()
	_mat_calidad_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# id 0 = TODAS DE VERDAD, el puro incluido (lo pidio el jefe: "todo" tiene que ser todo). El roto
	# no: se pierde al recogerlo, asi que no llega nunca a la bolsa.
	_mat_calidad_opt.add_item("Todas (I/N/D/Puro)", 0)
	_mat_calidad_opt.add_item("Intacto", 1)
	_mat_calidad_opt.add_item("Normal", 2)
	_mat_calidad_opt.add_item("Dañado", 3)
	_mat_calidad_opt.add_item("Puro", 4)
	_mat_calidad_opt.select(0)
	row1b.add_child(_mat_calidad_opt)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	vb.add_child(row2)
	var lc := Label.new()
	lc.text = "Cantidad (de cada)"
	row2.add_child(lc)
	_mat_cantidad_spin = SpinBox.new()
	_mat_cantidad_spin.min_value = 1
	_mat_cantidad_spin.max_value = 999
	_mat_cantidad_spin.step = 1
	_mat_cantidad_spin.value = 10
	row2.add_child(_mat_cantidad_spin)
	var add := Button.new()
	add.text = "Añadir al baúl"
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.pressed.connect(_on_add_materiales)
	row2.add_child(add)


# Rellena el desplegable de material con los de la categoria `cat_idx`: item 0 = "Todos de la
# categoría"; id i+1 = la ruta i de esa categoria.
func _poblar_materiales(cat_idx: int) -> void:
	_mat_material_opt.clear()
	_mat_material_opt.add_item("Todos de la categoría", 0)
	if cat_idx < 0 or cat_idx >= _mat_cats.size():
		return
	var rutas: Array = _mat_cats[cat_idx]["rutas"]
	for i in rutas.size():
		var d: MaterialData = load(rutas[i]) as MaterialData
		if d != null:
			_mat_material_opt.add_item(_etiqueta_material(d), i + 1)
	_mat_material_opt.select(0)


# Etiqueta de un material en el desplegable. Para los NUCLEOS no vale enseñar su `tier` (el grado del
# material, 1..5: sube valor/peso), que confunde: lo util es a qué equipo sirven (tier_equipo) y hasta
# qué + suben. Para el resto (minerales, maderas...) el tier SÍ es el del equipo, y va bien.
func _etiqueta_material(d: MaterialData) -> String:
	if d.mejora_equipo():
		return "%s  ·  equipo T%d  ·  +%d..+%d" % [d.nombre, d.tier_equipo, d.mejora_min, d.mejora_tope()]
	return "%s  ·  T%d" % [d.nombre, d.tier]


func _on_mat_cat_changed(idx: int) -> void:
	_poblar_materiales(idx)


func _on_add_materiales() -> void:
	# apply() ANTES de leer: lo tecleado en un SpinBox no llega a .value hasta que se confirma, y
	# pulsar el boton no lo confirma (mismo fallo que tenia el modal de soltar del inventario).
	_mat_cantidad_spin.apply()
	var n: int = int(_mat_cantidad_spin.value)
	var cat_idx: int = _mat_cat_opt.get_selected_id()
	if cat_idx < 0 or cat_idx >= _mat_cats.size():
		return
	var rutas_cat: Array = _mat_cats[cat_idx]["rutas"]
	# Material: id 0 = todos los de la categoria; id i+1 = la ruta i.
	var rutas: Array = []
	var mid: int = _mat_material_opt.get_selected_id()
	if mid == 0:
		rutas = rutas_cat.duplicate()
	elif mid - 1 < rutas_cat.size():
		rutas = [rutas_cat[mid - 1]]
	# Calidades: id 0 = las tres recolectables; si no, mapear al enum.
	var cals: Array = []
	var cid: int = _mat_calidad_opt.get_selected_id()
	match cid:
		0: cals = [MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO,
			MaterialItem.Calidad.PURO]
		1: cals = [MaterialItem.Calidad.INTACTO]
		2: cals = [MaterialItem.Calidad.NORMAL]
		3: cals = [MaterialItem.Calidad.DANADO]
		4: cals = [MaterialItem.Calidad.PURO]
	# En multi el baul de verdad es el del host (o la sala): meterlo solo en mi copia no valia, el
	# siguiente abrir_taller me la pisaba con la suya y "desaparecia" al craftear. Se pide el taller
	# como cualquier oficio, se añade y se devuelve. En solitario abrir/cerrar no hacen nada.
	# Si YA lo tengo (debug abierto encima de un taller) no se vuelve a pedir: me recargaria el baul
	# del host sin lo que llevo crafteado y lo soltaria con el menu aun abierto.
	var pedido: bool = not Net.hogar.tengo_taller()
	if pedido and not await Net.hogar.abrir_taller():
		print("[dev] Baúl: el taller lo tiene otro jugador, prueba cuando lo suelte.")
		return
	var total: int = 0
	for ruta in rutas:
		var d: MaterialData = load(ruta) as MaterialData
		if d == null:
			continue
		# DESCUBRIR el material (marcarlo como visto): es lo que desbloquea su tier en los menús de
		# oficio (metales_forja_conocidos / maderas_conocidas) y la categoría de medianas de la
		# boticaria. Meterlo solo en el baúl NO bastaba: por eso el T2/T3 no aparecía al sembrarlo.
		Game.materiales_taller.descubrir(d)
		for cal in cals:
			Game.baul.anadir_de(d, cal, n)
			total += n
	print("[dev] Baúl: +", total, " materiales (y descubiertos). Total en casa: ", Game.baul.total())
	if pedido:
		Net.hogar.cerrar_taller()


# --- Escaneo + categorizacion de TODOS los materiales (para el desplegable) ---
# Todos los materiales del juego, por el MANIFIESTO de Game. Antes hacia su propio DirAccess sobre
# res://, que en el .exe exportado no enumera nada (el .pck): en la version compilada esta lista
# salia vacia. El manifiesto ya avisa por consola en el editor si se queda corto.
func _escanear_materiales() -> Array:
	var rutas: Array = Game.plantillas_item.rutas_materiales().duplicate()
	rutas.sort()
	return rutas


# Categoria a la que va un material (por su tipo; los nucleos se parten por a qué sirven).
func _categoria_de(d: MaterialData) -> String:
	match int(d.tipo):
		MaterialData.Tipo.MINERAL: return "Minerales"
		MaterialData.Tipo.MADERA: return "Maderas"
		MaterialData.Tipo.TABLON: return "Tablones"
		MaterialData.Tipo.LINGOTE: return "Refinados (metal)"
		MaterialData.Tipo.CUERO: return "Cueros"
		MaterialData.Tipo.BABA: return "Babas y fluidos"
		MaterialData.Tipo.PLANTA: return "Plantas y hierbas"
		MaterialData.Tipo.CARNE, MaterialData.Tipo.PESCADO, MaterialData.Tipo.DESPENSA:
			return "Cocina"
		MaterialData.Tipo.COMBUSTIBLE: return "Carbón"
		MaterialData.Tipo.NUCLEO:
			match int(d.uso_mejora):
				MaterialData.UsoMejora.ARMA: return "Núcleos (arma)"
				MaterialData.UsoMejora.ARMADURA: return "Núcleos (armadura)"
				_: return "Núcleos (comodín)"
		_: return "Otros"


# Devuelve [{nombre, rutas}] : "Todos" primero y luego una entrada por categoria (en orden fijo,
# saltando las vacias). Cada categoria ordena sus materiales por tier y nombre.
func _categorias_materiales() -> Array:
	var todas: Array = _escanear_materiales()
	var por_cat: Dictionary = {}
	for ruta in todas:
		var d: MaterialData = load(ruta) as MaterialData
		if d == null:
			continue
		var cat: String = _categoria_de(d)
		if not por_cat.has(cat):
			por_cat[cat] = []
		(por_cat[cat] as Array).append(ruta)
	# "Cocina" faltaba en esta lista (la carne y el pescado se quedaban sin pestaña propia y solo
	# salian en "Todos"): quien añada una categoria arriba tiene que apuntarla TAMBIEN aqui.
	var orden: Array = ["Minerales", "Maderas", "Tablones", "Refinados (metal)", "Cueros",
		"Babas y fluidos", "Plantas y hierbas", "Carbón", "Cocina", "Núcleos (arma)", "Núcleos (armadura)",
		"Núcleos (comodín)", "Otros"]
	var out: Array = [{"nombre": "Todos", "rutas": todas}]
	for cat in orden:
		if por_cat.has(cat):
			var rutas: Array = por_cat[cat]
			rutas.sort_custom(func(a, b):
				var da: MaterialData = load(a)
				var db: MaterialData = load(b)
				if int(da.tier) != int(db.tier):
					return int(da.tier) < int(db.tier)
				return da.nombre < db.nombre)
			out.append({"nombre": cat, "rutas": rutas})
	return out


# HECHIZOS (KAN-56): equipar/quitar hechizos (multi-seleccion con checkboxes). El
# jugador empieza SIN hechizos; aqui se le equipan para probar.
func _build_spells(vb: VBoxContainer) -> void:
	_header(vb, "HECHIZOS (equipar/quitar)")
	for i in Game._dev_spells.size():
		var spell: SpellData = load(Game._dev_spells[i])
		var cb := CheckBox.new()
		cb.text = "%s  (%d MP · %d frase%s)" % [
			spell.nombre, spell.coste_mana, spell.longitud(),
			"" if spell.longitud() == 1 else "s"]
		cb.toggled.connect(_set_spell.bind(spell))
		_spell_checks[Game._dev_spells[i]] = cb
		vb.add_child(cb)


func _set_spell(pressed: bool, spell: SpellData) -> void:
	var pj: PersonajeData = Game.grupo.lider()
	if not pressed:
		Game.saber.quitar_hechizo(spell, pj)
		return

	# Marcar la casilla CONCEDE el hechizo: este panel esta justo para eso, para dar contenido y
	# probarlo. Toda la maña esta en Game.saber.conceder_y_equipar_hechizo, y no aqui, porque su visor
	# llama a lo mismo -- con una copia en cada sitio, la prueba seguiria pasando mientras esto se
	# rompe.
	if Game.saber.conceder_y_equipar_hechizo(spell, pj):
		return
	# No ha entrado: la casilla no puede quedarse marcada mintiendo. El motivo se dice de verdad —
	# antes se imprimia "no caben mas" pasara lo que pasara, y con la causa real siendo "no te lo
	# sabes" ese mensaje mandaba a mirar al sitio equivocado.
	var cb: CheckBox = _spell_checks.get(spell.resource_path)
	if cb != null:
		cb.set_pressed_no_signal(false)
	print("[debug] %s no entra: %s lleva %d puestos y el tope es %d." % [
		spell.nombre, pj.nombre, Game.saber.hechizos_equipados(pj).size(), Game.saber.MAX_HECHIZOS])


func _build_mejoras(vb: VBoxContainer) -> void:
	_header(vb, "MEJORAS")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)
	_mej_slot_opt = OptionButton.new()
	for i in MEJ_SLOTS.size():
		_mej_slot_opt.add_item(MEJ_SLOTS[i][0], i)
	_mej_slot_opt.item_selected.connect(func(_i): _rebuild_mejoras())
	top.add_child(_mej_slot_opt)
	_mej_info = Label.new()
	top.add_child(_mej_info)
	_mej_rows = VBoxContainer.new()
	_mej_rows.add_theme_constant_override("separation", 3)
	vb.add_child(_mej_rows)


# --- MEJORAS: reconstruir las filas de categoria del slot elegido ---

func _current_mej_slot() -> String:
	return MEJ_SLOTS[_mej_slot_opt.selected][1]

func _slot_item(slot: String):
	if slot == "main":
		return Game.equipped_main
	if slot == "off":
		return Game.equipped_off
	return Game.get("equipped_" + slot)

func _slot_categories(slot: String) -> Array:
	var item = _slot_item(slot)
	if item is WeaponData:
		return Upgrades.weapon_categories(item)
	if item is WandData:
		return Upgrades.wand_categories()   # varita: mejoras magicas
	if item is ArmorData:
		return Upgrades.armor_categories(item)
	return []   # escudo / vacio: sin mejoras

func _rebuild_mejoras() -> void:
	if _mej_rows == null:
		return
	MenuScaffold.vaciar(_mej_rows)
	var slot := _current_mej_slot()
	var cats := _slot_categories(slot)
	var mj: Dictionary = Game.desgaste.equip_mejoras(slot)
	var maxm: int = Upgrades.rareza_slots(Game.desgaste.equip_rareza(slot))
	_mej_info.text = "  usadas %d / %d" % [Upgrades.total_mejoras(mj), maxm]
	if cats.is_empty():
		var l := Label.new()
		l.text = "(sin mejoras para este item)"
		_mej_rows.add_child(l)
		return
	for cat in cats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_mej_rows.add_child(row)
		var name_l := Label.new()
		name_l.text = Upgrades.cat_nombre(cat)
		name_l.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_l)
		var minus := Button.new()
		minus.text = "-"
		minus.pressed.connect(func(): Game.desgaste.add_mejora(slot, cat, -1); _rebuild_mejoras())
		row.add_child(minus)
		var cnt := Label.new()
		cnt.text = str(int(mj.get(cat, 0)))
		cnt.custom_minimum_size = Vector2(24, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cnt)
		var plus := Button.new()
		plus.text = "+"
		plus.pressed.connect(func(): Game.desgaste.add_mejora(slot, cat, 1); _rebuild_mejoras())
		row.add_child(plus)


# --- Acciones -------------------------------------------------

# (10/12, playtest: "si lo abro y lo uso me deja bloqueado hasta que lo uso de nuevo") si el panel se va ABIERTO (un
# cambio de escena), la marca de abierto se iba con el: el panel nuevo nace cerrado y te quedabas quieto sin saber por que.
func _exit_tree() -> void:
	if _open:
		Game.partidas.debug_panel_open = false


func _toggle() -> void:
	_construir()
	_open = not _open
	_panel.visible = _open
	Net.ficha.trampas = Net.ficha.trampas or _open   # (04/12) toca la ficha a mano: la sala lo acepta (net_ficha.PANEL_DESARROLLO)
	Game.partidas.debug_panel_open = _open
	if _open:
		MenuScaffold.al_frente(self)   # el que se abre manda: en la arena hay otros dos paneles
		_sync_from_game()


func _apply_stats() -> void:
	Game.dev.debug_set_abilities(
		_stat_edits["fuerza"].text.to_int(),
		_stat_edits["resistencia"].text.to_int(),
		_stat_edits["destreza"].text.to_int(),
		_stat_edits["agilidad"].text.to_int(),
		_stat_edits["magia"].text.to_int(),
		_stat_edits["voluntad"].text.to_int())
	_sync_stats()


# Lee las 5 casillas: la que este VACIA no pisa nada (esa stat queda natural).
func _apply_enemy_stats() -> void:
	Game.debug_enemy_override.clear()
	for clave in _enemy_edits:
		var t: String = (_enemy_edits[clave] as LineEdit).text.strip_edges()
		if t != "":
			Game.debug_enemy_override[clave] = clampi(t.to_int(), 0, 999)
	print("[dev] Habilidades del enemigo: ", Game.debug_enemy_override if not Game.debug_enemy_override.is_empty() else "Base (natural)")
	_sync_enemy()


# Presets: Base (-1) limpia los overrides; el resto pone las 5 stats a ese valor plano.
func _set_enemy(valor: int) -> void:
	Game.debug_enemy_override.clear()
	if valor >= 0:
		for clave in _enemy_edits:
			Game.debug_enemy_override[clave] = valor
	_sync_enemy()


func _apply_floor() -> void:
	Game.current_floor = maxi(1, _floor_edit.text.to_int())
	_floor_edit.text = str(Game.current_floor)


# NOTA: la FORJA no equipa: mete el objeto en tu baul (Game.owned_*). Equipar se
# hace desde el menu de personaje [C] (en el pueblo). Las teclas dev K/L/J siguen
# equipando en caliente para probar rapido.


# --- Sincronizar con el estado real de Game ----

func _sync_from_game() -> void:
	_sync_stats()
	_sync_enemy()
	_sync_spells()
	_floor_edit.text = str(Game.current_floor)
	_rebuild_mejoras()
	_sync_desarrollo()
	# El contador de monedas, al abrir: el panel se construye UNA vez y se esconde, asi que sin esto
	# enseña lo que tenias la primera vez que lo abriste -- y justo despues de gastarte 18.000 en una
	# x10 es cuando mas engaña.
	_sync_dinero()

func _sync_spells() -> void:
	for path in _spell_checks:
		var spell: SpellData = load(path)
		(_spell_checks[path] as CheckBox).set_pressed_no_signal(Game.equipped_spells.has(spell))

func _sync_stats() -> void:
	_stat_edits["fuerza"].text = str(Game.player_fuerza)
	_stat_edits["resistencia"].text = str(Game.player_resistencia)
	_stat_edits["destreza"].text = str(Game.player_destreza)
	_stat_edits["agilidad"].text = str(Game.player_agilidad)
	_stat_edits["magia"].text = str(Game.player_magia)
	_stat_edits["voluntad"].text = str(Game.player_voluntad)

func _sync_enemy() -> void:
	var ov: Dictionary = Game.debug_enemy_override
	# Casilla vacia = esa stat va natural.
	for clave in _enemy_edits:
		(_enemy_edits[clave] as LineEdit).text = str(ov[clave]) if ov.has(clave) else ""
	# Un preset esta "activo" si las 5 stats estan pisadas con SU valor. Base = sin overrides.
	for pair in _enemy_buttons:
		var valor: int = int(pair[1])
		var activo: bool = ov.is_empty() if valor < 0 else (
			ov.size() == _enemy_edits.size() and ov.values().all(func(v): return int(v) == valor))
		(pair[0] as Button).button_pressed = activo
