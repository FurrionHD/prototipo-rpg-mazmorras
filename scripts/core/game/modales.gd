# ============================================================
# PANTALLAS Y MODALES: cual hay abierta, entrar/salir, fijar, menus del jugador, escribir y la pausa
# ============================================================
extends Node


# ¿Hay una pantalla modal por encima del mapa (combate o extraccion)? Lo consulta el menu de
# PAUSA: ahi no se guarda. Guardar a mitad de un combate seria guardar un estado que luego no
# se puede reconstruir (media pelea, un bicho a medio matar).
func hay_pantalla_abierta() -> bool:
	return Game._active_layer != null and is_instance_valid(Game._active_layer)

var _modal_stack: Array = []   # cada item: {"tipo": Modal, "fuente": Object}

func entrar_modal(tipo: int, fuente) -> void:
	# fuente sin tipar a proposito: puede ser un CanvasLayer (combate/extraccion) o el token de
	# texto MENU_TOKEN de los menus. Solo se usa como identidad para emparejar en salir_modal.
	_modal_stack.append({"tipo": tipo, "fuente": fuente})
	if not (fuente is String and fuente != Game.menus_juego.MENU_TOKEN):   # la carga de piso no es un menu
		Sonido.menus.modal(tipo, true)
	_refrescar_pausa()

func salir_modal(fuente) -> void:
	# Quita la entrada MAS RECIENTE de esa fuente. Como todos los modales pausan igual, lo que
	# importa para la pausa es cuantos quedan, no cual: si por lo que sea la fuente no esta,
	# no se toca nada (evita despausar de mas).
	for i in range(_modal_stack.size() - 1, -1, -1):
		# is_same (no ==): la pila mezcla tokens de texto (menus) y objetos (capas de combate);
		# comparar String con Object via == LANZA error en GDScript. is_same da false sin petar.
		if is_same(_modal_stack[i]["fuente"], fuente):
			if not (fuente is String and fuente != Game.menus_juego.MENU_TOKEN):
				Sonido.menus.modal(int(_modal_stack[i]["tipo"]), false)
			_modal_stack.remove_at(i)
			break
	_refrescar_pausa()

func limpiar_modales() -> void:
	# Vacia la pila de golpe. Se usa al cambiar de escena (salir al menu principal): el arbol se
	# despausa y no queda ningun residuo en el singleton, que persiste entre escenas.
	_modal_stack.clear()
	Game.menus_juego._menus_abiertos.clear()   # sus nodos se van con la escena vieja
	_refrescar_pausa()

func hay_modal_de(tipo: int) -> bool:
	for m in _modal_stack:
		if m["tipo"] == tipo:
			return true
	return false

# Version IDEMPOTENTE para menus con _set_open(bool): garantiza que la fuente esta (activo=true)
# o no esta (activo=false) en la pila, sin duplicar ni dejar residuos si se llama dos veces con
# el mismo valor. Reproduce exactamente el viejo "get_tree().paused = abierto".
func fijar_modal(tipo: int, fuente, activo: bool) -> void:
	var presente := false
	for m in _modal_stack:
		if is_same(m["fuente"], fuente):
			presente = true
			break
	if activo and not presente:
		entrar_modal(tipo, fuente)
	elif not activo and presente:
		salir_modal(fuente)

# ¿Hay algun modal abierto? Lo consulta el Player en multi: con un menu delante no se camina ni
# se atacan cosas, aunque el arbol siga corriendo.
func hay_modal() -> bool:
	return not _modal_stack.is_empty()


# ¿Tiene el jugador un MENU delante (inventario, personaje, pausa, ayuda...)? Es lo que, jugando uno solo por la sala,
# para el mundo entero (Net.pausa_solo). No cuentan la pelea (para solo el mapa) ni la pantalla de carga de un piso:
# mientras viajas, la sala tiene que poder montar el piso nuevo.
func menu_de_jugador_abierto() -> bool:
	for m in _modal_stack:
		if m["tipo"] == Game.menus_juego.Modal.COMBATE or m["tipo"] == Game.menus_juego.Modal.EXTRACCION or m["tipo"] == Game.menus_juego.Modal.RECOLECCION:
			continue
		if is_same(m["fuente"], Cargando._TOKEN_PISO):
			continue
		return true
	return false


# ¿El jugador esta ESCRIBIENDO en un campo de texto ahora mismo? Lo consulta todo el que escucha
# teclas de LETRA (las de dev, y las que abren menus): mientras escribes, una tecla es una letra y no
# un atajo. Escribir "Rodrigo" en el nombre de un compañero no puede recargar la escena (R) ni
# mandarte al sandbox (T) ni abrirte el mapa (M).
#
# La primera linea de defensa es escuchar en _unhandled_key_input (un LineEdit con el foco consume las
# teclas imprimibles y alli no llegan). Esto es el CINTURON explicito encima: deja la intencion escrita
# en el codigo en vez de depender de un detalle de despacho del motor.
func escribiendo() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var foco: Control = vp.gui_get_focus_owner()
	return foco is LineEdit or foco is TextEdit


# El UNICO sitio que escribe get_tree().paused: asi la pila y el booleano nunca se descuadran.
# Un modal NO pausa el arbol (etapa 4: ya no hay juego sin red) — tu menu es asunto TUYO y el mundo
# compartido sigue vivo (ves a tu companero moverse mientras compras). Lo que no debes hacer tu
# mientras tanto (moverte, atacar) lo corta el Player consultando hay_modal(), no la pausa.
# Nota asumida: las pociones/colas SI tiquean con el menu abierto — inherente a que el tiempo no se
# pare. Net llama a esto al abrir/cerrar sesion para aplicar el regimen que toque.
func _refrescar_pausa() -> void:
	# Y en multi, si la sala se ha quedado sin nube (Net.pausa_red): todos quietos hasta que vuelva.
	# JUGANDO UNO SOLO POR LA SALA (Net.pausa_solo): como en solitario. El juego del humano se para solo con un menu (con
	# la pelea, sus enemigos del mapa se mueven por la red y tienen que verse).
	var solo: bool = Net.pausa_solo >= Net.PAUSA_SOLO_TODO and not Net.soy_sala
	get_tree().paused = Net.pausa_red or solo
	Net.avisar_modales()
