# ============================================================
#  floor_select_menu.gd  (CanvasLayer creada por codigo desde el jugador)
#  ELEGIR PISO al entrar en la mazmorra. Lo abre la puerta del pueblo (door.gd -> abrir()).
#
#  Solo aparece si hay a donde saltar: al empezar la partida el unico destino es el piso 1, asi
#  que la puerta te mete directamente y este menu ni se abre. Cada BOSS que matas añade su piso
#  a la lista (Game.reloj_jefes.pisos_desbloqueados): ese es su premio, no volver a caminar lo ya caminado.
#
#  Saltar a un piso es EMPEZAR UNA EXPEDICION ahi: la mazmorra se repuebla igual que si
#  entraras por el piso 1.
# ============================================================

extends CanvasLayer


var _root: Control = null
var _content: VBoxContainer = null


func _ready() -> void:
	layer = 93   # por encima del resto de menus del pueblo
	process_mode = Node.PROCESS_MODE_ALWAYS   # el arbol se para: hay que seguir respondiendo
	add_to_group("floor_menu")

	# LA INTERFAZ SE MONTA AL ABRIRLO (_construir): el jugador crea este menu en CADA escena y montarlo eran ~1,2 ms
	# de cada cambio de escena (medido 16/10).


var _construido := false

func _construir() -> void:
	if _construido:
		return
	_construido = true
	var m: Dictionary = MenuScaffold.construir(self, "BAJAR A LA MAZMORRA",
		"Cada jefe que derrotas abre un acceso directo a su piso. Los demás hay que caminarlos.",
		_cerrar)
	_root = m["root"]
	_content = m["content"]
	MenuScaffold.solo_detalle(m)   # sin cuadricula: el detalle solo, centrado y legible


func abrir() -> void:
	_construir()
	if Game._active_layer != null or Game.partidas.debug_panel_open:
		return
	_root.visible = true
	Game.menus_juego.abrir_menu(self)   # para el mundo entero mientras el menu esta abierto
	_rebuild()


func _cerrar() -> void:
	if _root == null:
		return   # sin montar: nunca se abrio
	_root.visible = false
	Game.menus_juego.cerrar_menu(self)


func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_cerrar()
			get_viewport().set_input_as_handled()


# Guardia de REENTRADA. Un _rebuild puede entrar mientras otro esta a medias (el focus_exited de un
# stepper al liberarlo, las señales de red, un _on_* que espera en un await), y entonces el de dentro
# pinta su panel y el de fuera apila el suyo debajo: el menu salia DUPLICADO. Es el mismo guardia que
# lleva el herrero desde que se cazo alli.
var _reconstruyendo := false

func _rebuild() -> void:
	_construir()
	if _reconstruyendo:
		return
	_reconstruyendo = true
	_rebuild_real()
	_reconstruyendo = false


func _rebuild_real() -> void:
	MenuScaffold.vaciar(_content)

	MenuScaffold.titulo(_content, "¿POR DÓNDE ENTRAS?")
	_content.add_child(HSeparator.new())

	for piso in Game.reloj_jefes.pisos_desbloqueados():
		var b := Button.new()
		b.text = "Piso %d" % piso
		if piso > 1:
			b.text += "   (acceso abierto por el jefe)"
		b.custom_minimum_size = Vector2(0, MenuScaffold._TRejillas.ALTO_BOTON)
		b.pressed.connect(_bajar.bind(piso))
		_content.add_child(b)

	MenuScaffold._TPiezasMenu.nota(_content, "La mazmorra sigue como la dejaste: los mismos bichos y lo que se te cayó por el suelo. Solo morir (o cerrar el juego) la reinicia.")


func _bajar(piso: int) -> void:
	# MULTIJUGADOR: mismo destino, pero el viaje lo concede el host (reparte quien simula el piso y
	# devuelve su foto si estaba congelado). Todo lo de abajo lo hace _entrar_ok en su sitio:
	# current_floor, entrada_por_atajo, olvidar_mazmorra y el cambio de escena.
	_cerrar()   # (17/12) y la pantalla fuera: tapaba como bajas por las escaleras
	Net.pisos.solicitar_entrar(maxi(1, piso))
