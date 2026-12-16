# ============================================================
#  niebla.gd
#  El nodo que APAGA LA MAZMORRA. Junta las tres piezas:
#    1. recoge los farolillos que hay en el piso (el tuyo, los de tu grupo, los de los demas),
#    2. le pide a Vision la mascara de lo que se ve,
#    3. la pinta con shaders/oscuridad.gdshader y apaga los nodos que caen fuera.
#
#  Cuelga de DungeonFloor, asi que solo existe en la mazmorra: el pueblo y los minijuegos siguen
#  con la luz dada.
#
# ------------------------------------------------------------
#  POR QUE HAY QUE APAGAR NODOS Y NO BASTA LA CAPA NEGRA
# ------------------------------------------------------------
#  La capa negra tapa el TERRENO, pero los Label de nombre de los jugadores remotos, el "[F]" de
#  las vetas y las particulas de los destellos son nodos del mundo con su propio dibujado, y
#  varios van en CanvasLayer por encima. Sin apagarlos, en una sala a oscuras seguirias viendo
#  flotar los nombres y los destellos de todo el piso: sabrias donde esta cada cosa sin verla.
#
# ------------------------------------------------------------
#  MULTIJUGADOR: NADA NUEVO POR LA RED
# ------------------------------------------------------------
#  La mascara es de CLIENTE y cada uno calcula la suya: ya recibe las posiciones de todos los del
#  piso (la relevancia va por 'lugar', ver net.gd). Lo unico que hace falta saber de los demas es
#  el RADIO de su farolillo, y eso viaja por el canal lento de grupo, no en el tick de posiciones.
#
#  OJO con la tentacion de "no calcular la niebla en multi para no desincronizar": no hay nada que
#  sincronizar. Que cada uno vea una cosa distinta es EL PUNTO.
# ============================================================

extends Node2D

# Cada cuanto se recalcula. A 15 Hz el corro de luz sigue al jugador sin que se note el escalon
# (entre recalculos la capa no se mueve, pero el difuminado del shader lo disimula) y cuesta la
# decima parte que hacerlo por frame.
const CADA := 1.0 / 15.0

# Grupos cuyos nodos se apagan si no les llega luz. El propio jugador y sus compañeros NO estan:
# van pegados a ti y llevan tu farolillo encima.
const GRUPOS_A_APAGAR := ["enemy", "corpse", "pickup", "recolectable", "escalera",
	"salida_pueblo", "aliado"]
# Lo que tiene esta marca lo esconde la PELEA (una cria antes de su vuelo, ver combat_tactico._esconder_cria): la niebla
# no le toca la visibilidad mientras la lleve.
const OCULTA_PELEA := &"oculta_pelea"

var vision := Vision.new()

var _capa: CanvasLayer = null
var _lienzo: ColorRect = null
var _mat: ShaderMaterial = null
var _tex: ImageTexture = null
var _tex_tinte: ImageTexture = null
var _t: float = 0.0
var _piso: Node2D = null

# Lo de la pasada anterior, para saltarse la siguiente si nada se ha movido (ver _process).
var _ojo_previo := Vector2(INF, INF)
var _focos_previos: Array = []
var _vista_previa := Rect2(INF, INF, 0.0, 0.0)

# Cuanto se puede mover algo sin que la mascara cambie: media subcelda. Por debajo de esto el
# calculo daria exactamente lo mismo, porque la mascara no tiene mas resolucion que la subcelda.
const HOLGURA := float(DungeonGenerator.CELDA) / float(Vision.SUB) * 0.5


# Se me ha quedado la memoria de la pasada anterior sin valor: la siguiente se calcula SI O SI.
# Lo llama preparar(). Ver la nota de ahi: es lo que impide que el atajo de "nadie se ha movido" se
# coma la primera pasada de un piso nuevo.
func _olvidar_pasada() -> void:
	_ojo_previo = Vector2(INF, INF)
	_focos_previos.clear()
	_vista_previa = Rect2(INF, INF, 0.0, 0.0)


# ¿Ha cambiado algo desde la ultima pasada? Cambia si te has movido, si un compañero se ha movido,
# si ha entrado o salido alguien del grupo, o si el radio del farolillo ha variado (se acaba el
# carbon, lo enciendes, bajas de piso).
#
# ⚠️ Esto solo mira A LA GENTE, no al MAPA. Un piso nuevo tiene otra roca y la mascara vieja no vale
# aunque estes en las mismas coordenadas -- por eso preparar() llama a _olvidar_pasada().
func _algo_se_movio(ojo: Vector2, focos: Array, vista: Rect2) -> bool:
	if _focos_previos.size() != focos.size():
		return true
	if _ojo_previo.distance_squared_to(ojo) > HOLGURA * HOLGURA:
		return true
	# LA CAMARA CUENTA COMO MOVIMIENTO, aunque no se haya movido nadie. Fuera de 'vista' no se calcula
	# nada (es el recorte que abarata la pasada), asi que si la ventana se desplaza, el trozo nuevo se
	# queda a oscuras hasta que se rehaga. Y la camara SE MUEVE SOLA respecto al jugador: al aparecer
	# en un piso nuevo va detras, persiguiendote. Ahi la mascara se calculaba alrededor de donde
	# estaba la camara EN EL PISO ANTERIOR -- y como nadie se movia, no se volvia a calcular nunca:
	# el piso entero NEGRO hasta que dabas un paso. Con la misma holgura que lo demas, o sea que
	# quieto de verdad (camara quieta incluida) el atajo sigue valiendo igual.
	if _vista_previa.position.distance_squared_to(vista.position) > HOLGURA * HOLGURA:
		return true
	if _vista_previa.size.distance_squared_to(vista.size) > HOLGURA * HOLGURA:
		return true
	for i in focos.size():
		var a: Dictionary = focos[i]
		var b: Dictionary = _focos_previos[i]
		if not is_equal_approx(float(a["radio"]), float(b["radio"])):
			return true
		if (a["pos"] as Vector2).distance_squared_to(b["pos"] as Vector2) > HOLGURA * HOLGURA:
			return true
	return false


func _ready() -> void:
	add_to_group("niebla")
	_piso = get_parent() as Node2D
	# La capa 3 no es un numero al azar: el mundo va en la 0 y el HUD en la 5 (ver hud.gd), asi
	# que la niebla tiene que caer justo en medio. Por encima del HUD taparia la vida y el mapa.
	_capa = CanvasLayer.new()
	_capa.layer = 3
	add_child(_capa)

	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/oscuridad.gdshader")

	_lienzo = ColorRect.new()
	_lienzo.material = _mat
	_lienzo.color = Color(1, 1, 1, 1)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capa.add_child(_lienzo)


# --- LAS FLORES QUE ALUMBRAN ---
# Radio corto y luz FLOJA: junto a una flor se distingue lo que hay -- un bicho, una veta, el
# suelo -- pero no con el detalle del farolillo, que es lo que pidio el usuario ("no solo teñir,
# tambien iluminar un poco"). Y con esta intensidad el halo sigue por encima de LUZ_MINIMA hasta
# casi el borde, o sea que los bichos que caigan dentro SE ENCIENDEN: si no, la flor teñiria el
# suelo y lo que importa seguiria invisible, que es justo lo contrario de lo que se busca.
# Medido con Vision.luz_en, que es como se calibra esto y no a ojo: a 0 celdas da 0,45 (el 45% de
# lo que da el farolillo), a 1 celda 0,30 y a 2 celdas 0,15 -- todo por encima del 0,06 con el que
# la niebla enciende a los bichos, o sea que lo que caiga dentro del halo SE VE. A 3 celdas, cero.
# Con radio 2,2 el halo util era de una sola celda y se quedaba corto.
const FLOR_RADIO := 3.0
const FLOR_INTENSIDAD := 0.45

func poner_flores(celdas: Dictionary) -> void:
	vision.poner_flores(celdas, FLOR_RADIO, FLOR_INTENSIDAD)


# LOS BROTES DE LA SALA DEL JEFE. Misma maquinaria que las flores (luz estatica precalculada una vez,
# coste cero por frame) pero con SU radio y SU intensidad, que los pone cada jefe en su EnemyData:
# lo que crece en la sala del Rey Slime alumbra mas que una flor de cueva. Va con acumular=true
# porque se pone DESPUES de las flores del piso y no puede borrarlas.
func poner_brotes(celdas: Dictionary, radio: float, intensidad: float) -> void:
	vision.poner_flores(celdas, radio, intensidad, true)


# Lo llama DungeonFloor cada vez que rehace el piso: la rejilla de roca es otra.
func preparar(gen: DungeonGenerator) -> void:
	vision.preparar(gen)
	_tex = null
	_tex_tinte = null
	_mat.set_shader_parameter("mapa_origen", Vector2.ZERO)
	_mat.set_shader_parameter("mapa_tam", gen.tam_px())
	_mat.set_shader_parameter("con_campo", false)   # (quien monta el piso da el suyo: seguir_roca)
	_t = CADA      # que la primera pasada salga ya, sin un frame en negro
	# ...y que esa primera pasada NO se la salte el atajo de "nadie se ha movido". Este nodo
	# sobrevive al cambio de piso a proposito (ver dungeon_floor: no cuelga de _geo), asi que la
	# memoria de la pasada anterior es la del piso que acabas de dejar. Si aparecias mas o menos
	# donde estabas, se daba por bueno lo de antes y no se recalculaba nada -- pero la textura se
	# acaba de tirar dos lineas mas arriba, o sea que no habia mascara: el piso entero en NEGRO
	# hasta que dabas un paso.
	_olvidar_pasada()


# (16/12) LA OSCURIDAD SIGUE LA CURVA DE LA ROCA: se le da la MISMA textura con la que se dibuja (si una ruina se abre, la
# cambia ruinas_tapon y aqui se ve igual). Sin roca suave (la arena), por celdas como siempre.
func seguir_roca(geo: Node) -> void:
	var rect := geo.find_child("RocaSuave", true, false) as ColorRect
	var campo = (rect.material as ShaderMaterial).get_shader_parameter("campo") if rect != null else null
	if campo != null:
		_mat.set_shader_parameter("campo", campo)
	_mat.set_shader_parameter("con_campo", campo != null)


func _process(delta: float) -> void:
	# El carbon se quema AQUI, en un _process normal y sin process_mode = ALWAYS. Los menus paran
	# el arbol a proposito (ver Game.menus_juego.abrir_menu), asi que con ALWAYS revisar el inventario o
	# pararte en la forja te iria quemando el carbon: cobrarte luz por no estar jugando.
	Game.utiles.gastar_llama(delta)
	_seguir(delta)


# LA NIEBLA CON EL ARBOL EN PAUSA. Lo llama la FAENA (scripts/world/faena.gd), que se juega en el mapa
# con el juego parado igual que la pesca: ahi la camara se ACERCA y el jugador da un paso hasta su
# sitio, y con la niebla congelada el circulo de luz se quedaba del tamaño y en el sitio de antes --
# todo negro menos un redondel. No se pone la niebla entera en ALWAYS porque entonces quemaria el
# carbon con cualquier menu abierto (ver arriba): esto refresca la mascara y la camara, y el carbon
# se queda quieto, igual que mientras pescas.
func seguir_en_pausa(delta: float) -> void:
	if get_tree().paused:
		_seguir(delta)


func _seguir(delta: float) -> void:
	_t += delta
	if _t < CADA:
		# La CAMARA si se refresca cada frame: si no, la niebla se arrastra por detras del
		# jugador y se ve el desfase en cuanto te mueves rapido.
		_refrescar_camara()
		return
	_t = 0.0
	var jugador: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if jugador == null:
		return
	var focos: Array = _focos(jugador)
	var vista: Rect2 = _vista()
	# SI NADA SE HA MOVIDO, NO SE RECALCULA. La pasada es lo caro de todo esto (ver Vision.calcular:
	# el coste sube con el CUBO del radio del farolillo), y buena parte del tiempo de juego se pasa
	# quieto: mirando el inventario no, que el arbol esta parado, pero si hablando con un oficio,
	# pescando, picando una veta, leyendo un cartel o simplemente parado pensando. Ahi la mascara
	# anterior sigue siendo exacta, asi que recalcularla es tirar el trabajo.
	#
	# Se compara con la holgura de MEDIA SUBCELDA: por debajo de eso la mascara saldria idéntica
	# (su resolucion es la subcelda), asi que no hay nada que ganar.
	if not _algo_se_movio(jugador.global_position, focos, vista):
		_refrescar_camara()
		# La MASCARA sigue valiendo, pero los ENEMIGOS si se mueven: uno que entra a tu luz mientras
		# estas parado tiene que aparecer (antes seguia invisible hasta que dabas un paso). Es barato
		# comparado con la pasada: solo lee la mascara ya hecha. Prueba: tools/prueba_niebla_quieto
		_apagar_lo_que_no_se_ve(_vista_previa)
		return
	_ojo_previo = jugador.global_position
	_focos_previos = focos.duplicate(true)
	_vista_previa = vista
	vision.calcular(focos, jugador.global_position, vista, _ojos_de_mi_grupo(jugador))
	_tex = vision.volcar(_tex)
	_mat.set_shader_parameter("mascara", _tex)
	_tex_tinte = vision.volcar_tinte(_tex_tinte)
	_mat.set_shader_parameter("tinte", _tex_tinte)
	_refrescar_camara()
	_apagar_lo_que_no_se_ve(vista)


# Lo que se esta viendo, con un margen generoso. El margen no es un adorno: entre pasada y pasada
# la camara se mueve, y sin holgura el borde de la pantalla se calcularia DESPUES de que ya se
# vea, con lo que asomaria una franja negra al correr.
const MARGEN := 8 * DungeonGenerator.CELDA

func _vista() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return Rect2()
	var tam: Vector2 = get_viewport_rect().size / cam.zoom
	var r := Rect2(cam.get_screen_center_position() - tam * 0.5, tam)
	return r.grow(MARGEN)


func _refrescar_camara() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	_mat.set_shader_parameter("cam_centro", cam.get_screen_center_position())
	_mat.set_shader_parameter("cam_zoom", cam.zoom)
	_mat.set_shader_parameter("pantalla", get_viewport_rect().size)


# ------------------------------------------------------------
#  QUIEN LLEVA FAROLILLO
# ------------------------------------------------------------
# CADA UNO CON SU RADIO. Aqui habia un solo `radio_actual()` repartido a todos los del grupo
# "aliado", y ese grupo incluye a los JUGADORES REMOTOS (net.gd reusa remote_player.gd tambien para
# sus acompañantes): en multijugador el compañero alumbraba exactamente lo que alumbrabas tu, con su
# farolillo apagado o con uno mejor. Se notaba justo cuando importa.
#
# El motor de vision ya sabia hacer esto (vision.gd lee 'radio' e 'intensidad' foco a foco); lo que
# faltaba era rellenar la lista bien, y que el radio ajeno VIAJARA (ver Net.jugadores.anunciar_luz).
# (16/11, LucesSombra) Los farolillos de la ultima pasada: [{pos, radio (celdas)}]. Solo leer.
func focos_luz() -> Array:
	return _focos_previos


func _focos(jugador: Node2D) -> Array:
	var r: float = radio_actual()
	# Y de paso se lo cuento a los demas. Va aqui y no colgado de los seis sitios que mueven el radio
	# (encender, acabarse el trozo, prender el siguiente, cambiar de farolillo, bajar un piso) porque
	# a esa lista siempre se le olvida uno; anunciar_luz solo manda cuando el numero cambia de verdad.
	if Net.activo:
		Net.jugadores.anunciar_luz()
	var out: Array = [{"pos": jugador.global_position, "radio": r}]
	# (20/11) LA LUNA DEL CIELO del Cazador lunar: la luz de la pelea, tenue (LunaCielo.foco).
	for l in get_tree().get_nodes_in_group(LunaCielo.GRUPO):
		if is_instance_valid(l):
			out.append((l as LunaCielo).foco())
	# Los compañeros de tu grupo van pegados a ti, pero su luz cuenta: en una esquina, el que va
	# detras te alumbra el trozo que tu ya has dejado atras.
	for a in get_tree().get_nodes_in_group("aliado"):
		var n := a as Node2D
		if n == null or not is_instance_valid(n):
			continue
		# EL JUGADOR LOCAL ESTA EN ESE GRUPO (ver player.gd), asi que entraba DOS veces. Con un radio
		# comun daba igual -se combinan con MAX-, pero ahora ya no es el mismo numero para todos.
		if n == jugador:
			continue
		out.append({"pos": n.global_position, "radio": _radio_de(n, r)})
	return out


# LOS OJOS DE MI GRUPO: mis compañeros (no los jugadores de otra maquina: esos ven lo suyo en su pantalla).
func _ojos_de_mi_grupo(jugador: Node2D) -> Array:
	var out: Array = []
	for a in get_tree().get_nodes_in_group("aliado"):
		var n := a as Node2D
		if n == null or not is_instance_valid(n) or n == jugador or ("radio_luz" in n):
			continue
		out.append(n.global_position)
	return out


# El radio de UN aliado. Los mios (acompañantes) van con mi farolillo, que es el que se equipa; los
# de otro humano traen el suyo, anunciado por la red. Un remoto que aun no lo ha dicho (radio_luz
# negativo) se pinta con el suelo duro de vision y no con el mio: es el lado seguro del error.
func _radio_de(n: Node2D, mio: float) -> float:
	if not ("radio_luz" in n):
		return mio            # un acompañante de mi grupo: mi lampara es la suya
	var suyo: float = float(n.radio_luz)
	return suyo if suyo >= 0.0 else Vision.RADIO_MINIMO


# EL RADIO, en celdas. Sale del farolillo equipado, de si le queda carbon y de la profundidad del
# piso (ver Lampara). Sin farolillo, apagado o sin carbon devuelve el suelo duro: ves tu corro y
# nada mas, que es la promesa de que la oscuridad no te deja ciego del todo.
func radio_actual() -> float:
	return Game.utiles.radio_lampara()


# ------------------------------------------------------------
#  APAGAR LO QUE NO SE VE
# ------------------------------------------------------------
# Un pelin de margen sobre el cero: si se apagara justo al llegar a 0.0, los bichos parpadearian
# en el borde de la niebla al moverse un pixel.
const LUZ_MINIMA := 0.06

# SEGURO: al irse la niebla (volver al pueblo, cerrar el piso) se devuelve la visibilidad a todo
# lo que quedara apagado. Sin esto, cualquier nodo que sobreviva al cambio de escena se quedaria
# invisible para siempre, y es un fallo de los que no se relacionan con su causa ni de broma.
func _exit_tree() -> void:
	for grupo in GRUPOS_A_APAGAR:
		for n in get_tree().get_nodes_in_group(grupo):
			var nodo := n as Node2D
			if nodo != null and is_instance_valid(nodo):
				nodo.visible = true


# 'vista' = el mismo rectangulo con el que se calculo la mascara. Lo de fuera de ahi no se calcula
# (ver Vision.calcular), asi que su luz es 0 por construccion y el resultado seria `visible = false`
# igual: preguntarlo es gastar una consulta por nodo para llegar a la respuesta que ya sabemos. En
# un piso poblado son cientos de nodos, quince veces por segundo, y la mayoria estan fuera de la
# pantalla. Con un Rect2 vacio no se recorta nada (lo que quieren las pruebas).
func _apagar_lo_que_no_se_ve(vista: Rect2 = Rect2()) -> void:
	var recorta: bool = vista.size.x > 0.0
	for grupo in GRUPOS_A_APAGAR:
		for n in get_tree().get_nodes_in_group(grupo):
			var nodo := n as Node2D
			if nodo == null or not is_instance_valid(nodo) or nodo.has_meta(OCULTA_PELEA):
				continue
			if recorta and not vista.has_point(nodo.global_position):
				# Ojo con los GRANDES: el charco mide cinco celdas y su centro puede caer fuera de la
				# ventana con media orilla dentro. A quien sabe decir cuanto ocupa se le da su margen
				# antes de descartarlo, que es la misma cautela que ya tiene _le_llega_luz.
				if not nodo.has_method("tam_px"):
					nodo.visible = false
					continue
				var media: Vector2 = (nodo.tam_px() as Vector2) * 0.5
				if not vista.grow(maxf(media.x, media.y)).has_point(nodo.global_position):
					nodo.visible = false
					continue
			nodo.visible = _le_llega_luz(nodo)


# ¿Le llega luz a este nodo? Para casi todos es una sola muestra en su centro, que es lo correcto:
# una veta o un cadaver ocupan poco mas que un punto.
#
# PERO UN NODO GRANDE NO SE PUEDE DECIDIR POR SU CENTRO, y eso costo un fallo que no se parecia a su
# causa. El charco de pescar mide 160x128 px (cinco celdas por cuatro) y esta en este mismo grupo, y
# ademas monta un muro invisible alrededor que impide acercarse a menos de dos celdas y media de su
# centro -- con el radio minimo de luz en tres celdas, te plantabas en la orilla, con la orilla
# perfectamente iluminada, y el centro seguia a oscuras: el charco ENTERO desaparecia. Lo que se veia
# no era un charco a oscuras sino el riachuelo desembocando en la nada.
#
# Asi que a quien sabe decir cuanto ocupa se le muestrean tambien las cuatro esquinas, y basta con
# que a UNA le llegue luz. Que se encienda entero viendo solo un borde no queda mal: es una mancha
# plana y el shader la oscurece por pixel igual que al suelo, asi que el fondo se sigue viendo a
# oscuras. Lo que se arregla es que deje de existir de golpe.
func _le_llega_luz(nodo: Node2D) -> bool:
	if vision.luz_en(nodo.global_position) > LUZ_MINIMA:
		return true
	if not nodo.has_method("tam_px"):
		return false
	var media: Vector2 = (nodo.tam_px() as Vector2) * 0.5
	if media.x <= 0.0 or media.y <= 0.0:
		return false
	for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		if vision.luz_en(nodo.global_position + media * e) > LUZ_MINIMA:
			return true
	return false
