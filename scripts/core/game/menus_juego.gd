# ============================================================
# ABRIR Y CERRAR MENUS: bloquear la interaccion, cambiar de piso, abrir, cerrar y cerrar todos
# ============================================================
extends Node


# --- PILA MODAL: la UNICA duena de get_tree().paused -----------------------------------------
#
# Hoy TODO el que congela el mundo (menus, combate, extraccion, minijuegos) lo hacia con un
# get_tree().paused = true disperso por medio codigo. Aqui se centraliza en una pila: quien
# quiere congelar EMPUJA un modal (entrar_modal) y al cerrarse lo SACA (salir_modal); mientras
# quede algo en la pila, el arbol esta pausado. En UN JUGADOR el comportamiento es IDENTICO al
# de antes: cualquier modal = tiempo parado, como siempre.
#
# La ETIQUETA de tipo no cambia NADA hoy (todos pausan igual). Existe para el FUTURO
# multijugador: sera el metadato con el que se decida que pausas siguen siendo locales de cada
# jugador (MENU, PERSONAJE, SISTEMA) y cuales NO deben congelar el mundo compartido (COMBATE,
# EXTRACCION, RECOLECCION). Hasta que exista la red, es solo una anotacion dormida.
enum Modal { MENU, PERSONAJE, COMBATE, EXTRACCION, RECOLECCION, SISTEMA }

# Fuente comun de todos los menus que pasan por abrir_menu/cerrar_menu (ver mas abajo).
const MENU_TOKEN := "menu"


# Ignora la tecla de actuar (ESPACIO/F) hasta que el jugador la suelte. Se llama al VOLVER
# al mapa desde una pantalla que se cierra con esa misma tecla (combate, extraccion).
func _bloquear_interaccion_jugador() -> void:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("bloquear_interaccion"):
		p.bloquear_interaccion()


func _cambiar_piso(nuevo: int, por_la_bajada: bool) -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or not piso.has_method("regenerar"):
		push_warning("[mazmorra] no hay piso que regenerar (¿escalera fuera de la mazmorra?)")
		return
	# LA PANTALLA DE CARGA (08/10), sin esperar a que se vea: Net.pisos._viaje_ok anuncia el piso nuevo justo despues
	# de llamarme y no se le cambia el orden.
	Cargando.cubrir_piso("Piso %d" % nuevo, "escalera")
	# Cartografia el piso que ABANDONAS antes de cambiar de piso: current_floor y el gen vivo aun
	# son los viejos aqui. Sin esto, la libreta solo se actualizaba al volver al pueblo (piso 1) y
	# el mapa salia "sin cartografiar" del piso 2 en adelante.
	Game.mapa_visto.capturar_mapa()
	Game.reloj_pisos.fijar_piso(nuevo)
	# EL REMATE DE PISO NUEVO. Suena encima de la musica de mazmorra, que sigue como estaba: bajar
	# no cambia de sitio, solo lo hace mas hondo.
	Musica.remate("piso")
	var band: Vector2 = Game.enemy_ability_sum_band(Game.current_floor)
	print("[mazmorra] piso ", Game.current_floor,
		" | stat base x", snappedf(Game.enemy_floor_stat_factor(), 0.01),
		" | franja de habilidades ", roundi(band.x), "-", roundi(band.y))
	piso.regenerar(por_la_bajada)

# --- ABRIR / CERRAR un menu ---
# Un menu abierto PARA EL MUNDO ENTERO, no solo a ti. Antes solo se congelaba al jugador
# (inventory_open, que unicamente lee player._physics_process) y la IA de los bichos seguia a lo
# suyo: abrir la mochila era invitar a que te emboscaran. De paso, el reloj de expedicion deja de
# correr mientras hurgas, que es justo lo que el comentario de DungeonFloor._process lleva todo
# este tiempo prometiendo.
#
# El precio, asumido: con el arbol parado NO tiquean las pociones ni se recupera el aguante. Mejor
# asi: quedarse en la mochila para regenerar gratis era una cheesada.
#
# OJO: quien llame a esto DEBE llevar process_mode = PROCESS_MODE_ALWAYS en su _ready, o con el
# arbol parado su _input no corre y el menu se queda colgado sin poder cerrarse.
func abrir_menu(nodo: Node = null) -> void:
	Game.inventory_open = true
	# QUIEN esta abierto, para poder cerrarlo a la fuerza si te embisten (ver cerrar_menus_abiertos).
	# Es opcional a proposito: quien no lo pase se comporta como siempre.
	# Pasandolo se vuelve ademas IDEMPOTENTE: abrir dos veces el mismo menu apilaba DOS modales y
	# luego un solo cierre no despausaba el arbol (el juego se quedaba clavado).
	if nodo != null:
		if _menus_abiertos.has(nodo):
			return
		_menus_abiertos.append(nodo)
	# El menu empuja su modal en la pila. Fuente = "menu" (token comun): los menus se abren y
	# cierran balanceados, y como todos pausan igual, no hace falta distinguir cual es cual.
	Game.modales.entrar_modal(Modal.MENU, MENU_TOKEN)

func cerrar_menu(nodo: Node = null) -> void:
	Game.inventory_open = false
	if nodo != null:
		if not _menus_abiertos.has(nodo):
			return   # no estaba abierto: no sacar un modal que no es suyo
		_menus_abiertos.erase(nodo)
	# Saca SOLO el modal del menu. Si hay una pantalla modal por debajo (combate/extraccion), su
	# entrada sigue en la pila y _refrescar_pausa mantiene el arbol pausado: esa pausa es SUYA.
	Game.modales.salir_modal(MENU_TOKEN)


# Menus que estan abiertos AHORA (los que se registran al abrirse). Ver cerrar_menus_abiertos.
var _menus_abiertos: Array = []


# CIERRA a la fuerza todo menu abierto. Regla del usuario para el multijugador: como el mundo NO
# se para, un bicho puede embestirte mientras miras el inventario — y no se pelea con un menu
# tapando la pantalla. Se llama ANTES de montar el combate, nunca despues.
# Cada menu se cierra por SU propio camino (_cerrar / _set_open), asi deshace lo suyo (su modal
# sale de la pila, su UI se oculta) sin que Game tenga que saber como esta hecho por dentro.
func cerrar_menus_abiertos() -> void:
	if _menus_abiertos.is_empty():
		return
	# Copia: cerrar un menu modifica la lista mientras se recorre.
	for m in _menus_abiertos.duplicate():
		if not is_instance_valid(m):
			continue
		if m.has_method("_cerrar"):
			m._cerrar()
		elif m.has_method("_set_open"):
			m._set_open(false)
	_menus_abiertos.clear()
