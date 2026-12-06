# ============================================================
#  player.gd
#  Movimiento del jugador en la exploracion (top-down), con TRES velocidades:
#    - Ctrl  : sigilo (despacio y silencioso)
#    - normal: andar
#    - Shift : correr (rapido y ruidoso) -> gasta AGUANTE
#  El aguante maximo depende de Resistencia y Agilidad (stats del jugador,
#  guardadas en el autoload Game). Se vacia al correr y se recupera al parar.
# ============================================================

extends CharacterBody2D

# Velocidad base (andar) y multiplicadores de los otros modos.
# Bajada de 120 a 100 junto con el techo del bonus de Agilidad (Game.excelia.AGILIDAD_VEL_MAX, de +50% a
# +30%): la banda de correr era 163-306 px/s y se habia quedado muy ancha por arriba, con lo que
# huir de casi todo salia gratis. Ahora es 136-221 contra perseguidores de 56-220: la fuga se
# aprieta por los dos lados y la dificultad de huir (Game.huida_dificultad_mult) se nota.
@export var walk_speed: float = 100.0
@export var sneak_multiplier: float = 0.45  # sigilo: ~45 px/s
@export var run_multiplier: float = 1.7     # correr: ~170 px/s antes de Agilidad/armadura/peso

# --- Aguante (stamina) ---
# (el maximo: Game.excelia.max_aguante_de, una sola copia que comparte el simulador)
@export var run_drain: float = 35.0       # aguante/seg al correr
# Recuperacion: base + extra FIJO por nivel (NO escala con stats, a proposito,
# para no desequilibrar: si subiera con Resistencia/Agilidad daria doble ventaja).
@export var stamina_regen: float = 20.0            # aguante/seg a nivel 1
@export var stamina_regen_per_level: float = 2.0   # +/seg por cada nivel extra
var _regen_actual: float = 20.0  # se calcula en _ready segun el nivel

var max_stamina: float = 100.0
var current_stamina: float = 100.0

# Cuando el aguante llega a 0 entras en "agotado": no puedes correr y vas a
# velocidad de sigilo hasta recuperar esta fraccion del aguante (la mitad).
@export var exhausted_recover_ratio: float = 0.5
var _exhausted: bool = false

# Modo de movimiento actual (lo usa el enemigo para el "ruido"):
# 0 = sigilo, 1 = andar, 2 = correr.
var movement_mode: int = 1

# --- RUIDO QUE NO ES ANDAR ---------------------------------------------------------------------
# El oido de los bichos sale de tu VELOCIDAD (enemy.deteccion._detecta_a), asi que quieto eres MUDO. Cantar un
# hechizo en mitad de un pasillo tiene que oirse, y un conjuro que te estalla en la cara, mas: estos
# dos campos se suman a la velocidad cuando el bicho calcula su radio de oido (ver ruido_oido).
#
# Van en "px/s equivalentes" y no en un invento nuevo a proposito: asi el ruido del canto se puede
# comparar de un vistazo con andar (100) y correr (~170), y las paredes lo amortiguan solas.
var ruido_extra: float = 0.0     # sostenido mientras dure algo (cantar): lo pone y lo quita quien canta
var _ruido_pico: float = 0.0     # de golpe (un estallido) y se desinfla solo
var _ruido_pico_t: float = 0.0   # lo que le queda al pico
var _ruido_pico_dur: float = 0.0

# Direccion a la que "mira" el jugador (ultimo movimiento), para atacar.
var _facing: Vector2 = Vector2.DOWN

# El cuerpo dibujado: la pila de capas (ver muneco_jugador.gd). Null hasta _pintar_cuerpo.
var _muneco: MunecoJugador = null
# Lo que le queda al espadazo del mapa. Mientras corre, manda sobre andar y sobre estar quieto.
# Los 8 fotogramas de 'golpe' a 12 fps duran esto exacto: si se acortara, la animacion se cortaria a
# medio tajo, y si se alargara, el personaje se quedaria clavado en el ultimo fotograma.
const DUR_GOLPE := 8.0 / 12.0
# El de dos manos va mas lento (8 fotogramas a 10 fps): un hacha no se blande a la misma cadencia.
const DUR_GOLPE_2M := 8.0 / 10.0
var _golpe_t: float = 0.0
# EN QUE PUNTO DEL GESTO CONTACTA el arma, como fraccion de la animacion. No son numeros a ojo:
# salen de las claves de PoseJugador._TPosesBasicas._pose_golpe, donde el brazo se echa atras hasta 0.45 y de ahi
# cae hasta 0.62 (a dos manos, 0.50 -> 0.68).
#
# El filo pasa por delante DURANTE la bajada, no al final: el 0.62 ya es el remate del arco, la
# inercia. Por eso se pone a media descarga y no en la clave de abajo -- ahi el sonido llega tarde
# y se oye despegado del gesto.
const CONTACTO_GOLPE := 0.55
const CONTACTO_GOLPE_2M := 0.60
# Lo que falta para que el arma contacte, o -1 si no hay golpe en curso. Es el reloj del SONIDO: el
# espadazo no puede sonar al pulsar (ahi el brazo aun se esta echando hacia atras), tiene que sonar
# cuando el filo llega. Ver _tick_ataque.
var _golpe_sfx_t: float = -1.0
# El golpe del mapa alterna de mano con el dual: 0 derecha, 1 izquierda, 2 a dos manos.
var _golpe_variante: int = 0
# CUANTOS espadazos llevo dados. Solo lo usa la red: es lo que distingue "sigue el mismo golpe" de
# "ha empezado otro" en un canal que pierde paquetes (ver _pose_red y remote_player.aplicar_pose).
# Da la vuelta en 256 y da igual: lo unico que se mira es si ha CAMBIADO.
var _golpe_seq: int = 0
var _ultima_mano_golpe: int = 1

# EL ARMA FUERA. Cerca de un enemigo el personaje desenvaina y anda en guardia; al alejarse la
# envaina en seco (te estas yendo, no se ve el gesto). Histeresis de dos radios para que no
# parpadee justo en el borde. '_desenv_t' bloquea la anim mientras corre el gesto de sacarla,
# igual que '_golpe_t' con el espadazo.
var _desenvainado: bool = false
var _desenv_t: float = 0.0
const _ARMA_RANGE := 340.0         # entra en guardia con un enemigo VISIBLE a menos de esto
const _ARMA_RANGE_SALIR := 460.0   # y solo la envaina al pasar de esto
const _DESENVAINAR_DUR := 5.0 / 14.0   # los 5 fotogramas de 'desenvainar' a 14 fps

# Ataque para INICIAR combate, hacia delante. El numero es de CENTRO A CENTRO, pero lo que se filtra
# es el HUECO entre los dos cuerpos (ver _enemigos_a_tiro): attack_range - 32 = 12 px de hueco.
#
# ESTO NO SE TOCA PARA ARREGLAR "EL BOTON SE ENCIENDE TARDE". Ya se probo: subirlo a 100 (68 px de
# hueco) hacia que entraras en combate con el bicho a dos cuerpos, que no es lo que se pedia — y de
# paso se comia el mantenido del mago, porque la pulsacion se gastaba en el espadazo antes de que te
# diera tiempo a nada. Lo que tenia que encenderse antes era el BOTON, no el alcance: eso lo lleva
# hay_algo_que_atacar(), que mira tambien si puedes CANTARLE desde lejos.
@export var attack_range: float = 44.0
@export var attack_half_angle_deg: float = 70.0
# Hueco a partir del cual se considera que ya NO es cuerpo a cuerpo: es el alcance de antes
# (44 - 32). Por debajo de esto el bicho esta literalmente encima y no se le pide linea de vision.
const HUECO_CUERPO_A_CUERPO := 12.0
# LA ZONA DEL ESPADAZO: delante de tu cuerpo, no alrededor. Antes valia cualquier bicho a 17 px del
# cuerpo dentro de un cono de 70 grados, asi que uno pegado a tu costado contaba como golpeado. Fondo =
# hasta donde llega el filo; ancho = lo que barre de lado. Algo mas de alcance hacia delante que antes y
# nada hacia los lados ni detras. Se ve con el visor de hitboxes (Game.dev_hitboxes).
const ZONA_GOLPE_FONDO := 24.0
const ZONA_GOLPE_ANCHO := 34.0
# Hay un espadazo en el aire que ha salido con alguien delante: se resuelve al CONTACTAR el arma
# (cuando salta _golpe_sfx_t), no al pulsar. Si para entonces el bicho se ha apartado, fallas.
var _golpe_pendiente: bool = false
# Con baston o varita y nadie delante, la pulsacion puede ser un TOQUE o el principio de un recitado:
# el espadazo se GUARDA hasta saberlo. Sale al soltar (toque) o no sale nunca (recitado; entonces la
# animacion va al lanzar el hechizo, ver _soltar_conjuro). Ver _tick_ataque.
var _golpe_diferido: bool = false

# Interaccion (F) con cadaveres para extraer el cristal.
@export var interact_range: float = 40.0
var _interact_was: bool = false
var _attack_was: bool = false   # antirrebote de ESPACIO (atacar)
# El panel de recitar en el mapa mientras esta abierto (null = no estas cantando).
var _casteo: Node = null

# BUFFER DE ATAQUE: cuanto se recuerda un ESPACIO que no encontro a nadie a tiro.
#
# Sin esto, atacar era un flanco de UN SOLO FRAME: si pulsabas con el bicho todavia a 20 px, la
# pulsacion se gastaba en balde y mantener el espacio no reintentaba nada (_attack_was se queda en
# true) — habia que soltar y volver a pulsar. Con las EMBESTIDAS eso se volvio injugable: el bicho
# cubre el ultimo tramo en un estallido de 0.35 s a x2.2, asi que el "pulso cuando le veo venir"
# natural cae justo en la ventana que se tiraba a la basura, y para cuando podias repulsar ya te
# habia embestido y la iniciativa (media barra de ATB) era suya.
#
# NO es un auto-ataque: son 0.25 s contados desde UNA pulsacion tuya, el patron de siempre de los
# juegos de accion. Al caducar no pasa nada.
const ATK_BUFFER := 0.25
var _atk_buffer: float = 0.0

# El SEQUITO (los companeros que te siguen por el mapa). Ver party_trail.gd.
var _sequito: Node2D = null
# Quien esta llevando este cuerpo ahora mismo. Se guarda para saber a QUIEN devolverle el aguante
# cuando cambias de lider: cada personaje lleva el suyo, y el que se va atras no puede perderlo.
var _pj_actual: PersonajeData = null
# UNA columna por miembro del grupo, en su ORDEN FIJO de party (no reordenadas por quien manda):
# {"pj", "raiz", "corona", "nombre", "punto", "hp", "hp_lbl", "en", "en_lbl", "mp", "mp_lbl"}. Se
# rehacen cuando cambia el grupo. La columna del lider lleva una coronita; las teclas 1/2/3 solo
# mueven la corona (y el cuerpo del mapa), las columnas no se tocan.
var _barras: Array = []
# Copia del equipo tal y como se pinto la ultima vez. Sirve para darse cuenta de que ha cambiado
# (has contratado a alguien, o lo has movido en el Hogar) sin que nadie tenga que avisar: los
# menus son muchos y cualquiera que se olvidara de llamar dejaria el sequito o las barras a medias.
var _grupo_visto: Array = []
# Las imbuiciones de TODO el grupo (ImbueVisual.de_ficha), en orden, tal y como estaban en el ultimo
# repintado. Es la firma que _comprobar_grupo compara cada frame.
#
# Va el grupo entero y no solo el lider a proposito: puedes echarle el manto a UN COMPANERO sin
# tocarte a ti, y mirando solo lo tuyo su aura no aparecia hasta que cambiaba otra cosa.
var _imbue_visto: Array = []

var _drink_was: bool = false   # antirebote de la tecla Q (beber pocion)
# Antirebote de las teclas 1/2/3 (cambiar de lider), una por posicion del equipo. La 0 no se usa:
# la tecla 1 es "el que ya va en cabeza" y no hace nada, pero se deja el hueco para que el indice
# del array sea el mismo que el de Game.party y no haya que restar 1 en ningun sitio.
var _lider_was: Array[bool] = [false, false, false, false]
# Las acciones que corresponden a cada hueco. Antes esto era KEY_1 + i, que solo funcionaba porque
# los codigos de las teclas 1-4 son consecutivos; con acciones hay que nombrarlas. El tamaño de esta
# lista y el de _lider_was tienen que ir a la par.
const ACCIONES_LIDER: Array[StringName] = [&"lider_1", &"lider_2", &"lider_3", &"lider_4"]

# Radio de PELIGRO: correr solo cuesta aguante si hay un bicho a menos de esto. Correr por el
# pueblo o por un pasillo vacio no tiene riesgo, asi que tampoco debe cansar. Va APARTE de
# _AGILIDAD_RANGE a proposito: aquella es la regla de la Excelia y tiene su propia semantica.
const _PELIGRO_RANGE := 300.0
# Máscara de colisión de las PAREDES (roca), la misma que usa el enemigo para su línea de visión
# (Enemy.CAPA_ROCA). Con ella el rayo de _vision_libre solo choca con muros, no con bichos.
const CAPA_ROCA := 1


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/actors/player/jugador/. LO NUEVO VA EN SU TEMA, no aqui.
const _TAguanteJug = preload("res://scripts/actors/player/jugador/aguante_jug.gd")
var aguante_jug: _TAguanteJug = _TAguanteJug.new(self)   # el aguante
const _TImbueBarras = preload("res://scripts/actors/player/jugador/imbue_barras.gd")
var imbue_barras: _TImbueBarras = _TImbueBarras.new(self)   # imbuicion y barras del mapa
const _THuidaRuido = preload("res://scripts/actors/player/jugador/huida_ruido.gd")
var huida_ruido: _THuidaRuido = _THuidaRuido.new(self)   # huida, oscuridad y ruido
const _TGolpesJug = preload("res://scripts/actors/player/jugador/golpes_jug.gd")
var golpes_jug: _TGolpesJug = _TGolpesJug.new(self)   # los golpes en el mapa
const _TCasteoJug = preload("res://scripts/actors/player/jugador/casteo_jug.gd")
var casteo_jug: _TCasteoJug = _TCasteoJug.new(self)   # conjuros en el mapa
const _TInteraccion = preload("res://scripts/actors/player/jugador/interaccion.gd")
var interaccion: _TInteraccion = _TInteraccion.new(self)   # interaccion
const _TBarrasFila = preload("res://scripts/actors/player/jugador/barras_fila.gd")
var barras_fila: _TBarrasFila = _TBarrasFila.new(self)   # las barras de la fila
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	# CHOCA CON LOS ENEMIGOS (08/10, playtest: "te metes dentro del Rey Slime"). Solo vigilaba la roca: el bicho se frenaba
	# contra ti cuando andaba EL, pero tu le atravesabas, y con uno grande te metias medio cuerpo dentro. Ahora tambien la
	# capa 2 (enemy.gd; en multi la caja del espejo, remote_enemy._montar_choque). Los cadaveres la sueltan al caer. Los
	# compañeros siguen sin vigilarla a proposito (ver enemy.gd: el grupo no se atasca a si mismo).
	collision_mask |= 2
	# FLOTANDO, como los enemigos, los compañeros y los jugadores remotos (13/10, lo destapo prueba_zona_ajena). Estaba en
	# el modo por defecto, el de los juegos de PLATAFORMAS: un cuerpo pegado por debajo (normal hacia arriba) contaba como
	# SUELO, y el jugador heredaba su velocidad como si fuera una plataforma movil. Desde que chocas con los enemigos
	# (arriba), uno que se teletransporta estando "debajo" de ti (recolocar, correccion de red) te lanzaba a ~10.000 px/s
	# contra la pared mas cercana; uno que andaba te arrastraba unos pixeles.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# "aliado" = la lista de objetivos que mira el enemigo. El lider entra en ella igual que los
	# companeros (companion.gd), asi que el bicho no tiene que distinguir quien lleva la corona:
	# va a por el que tenga mas a mano.
	add_to_group("aliado")
	# EL FUEGO DEL FAROLILLO. No hay antorchas puestas por la mazmorra: la luz la llevas TU, asi que
	# el chisporroteo va colgado de ti. Muy flojo, que es un fondo constante y no un efecto.
	Ambiente.pegar(self, "antorcha", -14.0, 220.0)
	barras_fila._crear_capa_barras()
	add_child(preload("res://scripts/ui/hud.gd").new())  # HUD (barras, peso, piso, ayudas)
	if Tactil.activo:
		add_child(preload("res://scripts/ui/touch_controls.gd").new())  # joystick y botones (movil)
		# Mantener pulsado = leer la ficha de lo que sea. Sin esto, en el movil las descripciones
		# (que viven en tooltip_text, o sea en el tooltip del RATON) no se pueden ver de ninguna
		# manera. Ver ficha_tactil.gd.
		add_child(preload("res://scripts/ui/ficha_tactil.gd").new())
	add_child(preload("res://scripts/ui/inventory_menu.gd").new())  # inventario (I)
	add_child(preload("res://scripts/ui/rueda_cristales.gd").new())  # soltar cristales (G)
	add_child(preload("res://scripts/ui/craft_menu.gd").new())      # boticaria (F sobre el NPC)
	var _cocina_menu := preload("res://scripts/ui/craft_menu.gd").new()  # cocinero: mismo menu, modo distinto
	_cocina_menu.modo = _cocina_menu.Modo.COCINA                   # fijar ANTES de add_child: _ready ya lo lee
	add_child(_cocina_menu)                                        # cocinero (F sobre el NPC)
	add_child(preload("res://scripts/ui/shop_menu.gd").new())       # tienda (F sobre el tendero)
	add_child(preload("res://scripts/ui/mercadillo_menu.gd").new()) # puestos del mercadillo (F sobre el vendedor)
	add_child(preload("res://scripts/ui/forge_menu.gd").new())      # herrero (F sobre el NPC)
	var _carpinteria_menu := preload("res://scripts/ui/forge_menu.gd").new()  # carpintero: mismo menu, modo distinto
	_carpinteria_menu.modo = "carpintero"                          # fijar ANTES de add_child: _ready ya lo lee
	add_child(_carpinteria_menu)                                   # carpintero (F sobre el NPC)
	add_child(preload("res://scripts/ui/tannery_menu.gd").new())    # peletero (F sobre el NPC)
	add_child(preload("res://scripts/ui/runas_menu.gd").new())      # taller de runas (F sobre su puerta)
	add_child(preload("res://scripts/ui/tavern_menu.gd").new())     # taberna: contratar (F sobre el NPC)
	add_child(preload("res://scripts/ui/maestro_menu.gd").new())    # maestro: habilidades de arma (F sobre el NPC)
	add_child(preload("res://scripts/ui/fishing_book_menu.gd").new())  # pescador: libro + cebos (F sobre el NPC)
	add_child(preload("res://scripts/ui/fishing_menu.gd").new())    # estanque: cebo y tirar (F sobre el agua)
	add_child(preload("res://scripts/ui/home_menu.gd").new())       # hogar: equipo + almacen (F sobre el NPC)
	add_child(preload("res://scripts/ui/peticion_formacion.gd").new())   # aviso: un compañero pide cambiar el orden del equipo
	add_child(preload("res://scripts/ui/floor_select_menu.gd").new())  # elegir piso (puerta de la mazmorra)
	add_child(preload("res://scripts/ui/character_menu.gd").new())  # menu de personaje (C)
	add_child(preload("res://scripts/ui/map_menu.gd").new())        # mapa del piso (M)
	add_child(preload("res://scripts/ui/altar_menu.gd").new())      # menu del altar (F sobre el altar)
	add_child(preload("res://scripts/ui/retorno_menu.gd").new())    # oferta de subirse a la piedra de otro (multi)
	add_child(preload("res://scripts/ui/desarrollo_menu.gd").new()) # selector de desarrollo (subir de nivel)
	add_child(preload("res://scripts/ui/debug_panel.gd").new())  # panel de debug (cualquier sala)
	# El visor de cajas (dev). Cuelga del jugador como el panel -- muere y renace con la escena --,
	# pero va en top_level, o sea en coordenadas de MUNDO: colgado de verdad, todo lo que dibuja
	# saldria girado y desplazado con el jugador. El interruptor vive en Game.dev_hitboxes, que es
	# lo unico que tiene que sobrevivir al cambio de piso.
	add_child(preload("res://scripts/fx/visor_hitboxes.gd").new())
	add_child(preload("res://scripts/ui/spawner.gd").new())      # spawner de enemigos (dev/test)
	add_child(preload("res://scripts/ui/material_spawner.gd").new())  # spawner de vetas/plantas (dev/test)
	add_child(preload("res://scripts/ui/keys_help.gd").new())    # ayuda de teclas en pantalla (F1)
	add_child(preload("res://scripts/ui/pause_menu.gd").new())   # menu de pausa (ESC): guardar / salir
	add_child(preload("res://scripts/ui/multiplayer_panel.gd").new())  # conexion LAN (desde el menu de pausa)

	# El aguante VIAJA en la ficha del lider (pj.stamina), igual que el de los companeros: por eso
	# cambiar de piso o de escena ya no rellena la barra (sigues como estabas). -1 = a tope (partida
	# nueva). _refrescar_barras lo mantiene sincronizado en la ficha frame a frame.
	#
	# Va ANTES de refrescar_grupo() a proposito: ese refresca las barras, y refrescar las barras
	# VUELCA current_stamina en la ficha del lider. Si se hiciera primero, volcaria el 100 por
	# defecto de la variable y machacaria justo el aguante que veniamos a recuperar.
	_pj_actual = Game.grupo.lider()
	max_stamina = aguante_jug._calc_max_aguante()
	current_stamina = aguante_jug._aguante_de(_pj_actual)
	# Sin la marca (recien cargado: es de sesion y no se guarda, ver bd_filas.METAS_DE_SESION) se deduce
	# del lado prudente: agotado mientras no haya recuperado lo que pide salir. Guardar y cargar no da fuelle.
	_exhausted = bool(_pj_actual.get_meta("sin_fuelle", current_stamina < max_stamina * exhausted_recover_ratio))

	# ASPECTO del personaje: el color y el acabado que eligio al crear la partida (van en el
	# SaveData). El cuerpo es un ColorRect mientras no haya arte; el brillo metalico lo pinta
	# un shader por encima de ese color (null = mate).
	_pintar_cuerpo()

	# EL SEQUITO: los companeros van detras por un rastro (ver party_trail.gd). Se crea siempre,
	# aunque hoy vayas solo: si no hay companeros no pinta nada y no cuesta nada.
	_sequito = preload("res://scripts/actors/player/party_trail.gd").new()
	add_child(_sequito)
	refrescar_grupo()   # sequito y barras del grupo, ya en el primer frame

	# Si llegamos a esta escena con F/Q ya pulsadas (p. ej. justo despues de viajar
	# por una puerta), las marcamos como "ya pulsadas" para NO dispararlas de nuevo
	# hasta que el jugador las suelte y las vuelva a pulsar. Esto evita el rebote
	# entre escenas al mantener F pulsada.
	_interact_was = Input.is_action_pressed(&"interactuar")
	_attack_was = Input.is_action_pressed(&"atacar")
	_drink_was = Input.is_action_pressed(&"curar")

	# Recuperacion segun el nivel (fija, no depende de stats).
	_regen_actual = stamina_regen + stamina_regen_per_level * (Game.player_level - 1)


func _physics_process(delta: float) -> void:
	# Con el inventario abierto: no te mueves ni interactuas (F/ataque). El
	# enemigo sigue su IA aparte, asi que puede emboscarte igualmente. Pero el
	# TIEMPO pasa, asi que el aguante se sigue recuperando.
	_comprobar_grupo()            # ¿ha entrado o salido alguien del equipo? (taberna, Hogar, 1/2/3)
	# La cura/maná de poción gotea FUERA de combate. Con una pelea delante NO: dentro la cola ya se
	# ha convertido en Regeneración por turnos, y dejarla goteando aqui la cobraria dos veces.
	# En solitario esto no llegaba a correr (el árbol se pausa con el combate delante), pero en MULTI
	# el árbol sigue vivo: al que espejaba la pelea de otro se le quemaba la poción al vacío mientras
	# peleaba, y al salir le machacaban la vida con la del doble. Ahí se perdía entera.
	# (07/12) CON SALA, LOS GASTA ELLA (scripts/core/game/reloj_sala.gd) y aqui solo se pintan.
	if not Game.modales.hay_modal_de(Game.menus_juego.Modal.COMBATE) and (not Net.activo or Net.es_host):
		Game.estados_mapa.tick_heal(delta)
		Game.estados_mapa.tick_mana_pocion(delta)
		# Y los ESTADOS que salieron de la ultima pelea: el veneno sigue corriendo por el mapa, a
		# Game.estados_mapa.SEG_POR_TURNO_FUERA segundos por turno. Con una pelea delante NO, por lo mismo que la
		# cola de poción: ahi los estados ya viven en el combatiente y los tiquea el combate.
		Game.estados_mapa.tick_estados(delta)
	elif not Game.modales.hay_modal_de(Game.menus_juego.Modal.COMBATE):
		Game.estados_mapa.tick_oscuras(delta)
	aguante_jug._actualizar_max_aguante()     # el maximo escala con Resistencia/Agilidad (refresca si cambian las stats)
	# hay_modal() cubre TODOS los menus de la pila (personaje, ayuda, pausa, panel multi...),
	# no solo el inventario. En solitario esta rama casi no corria (la pausa congelaba el arbol
	# entero); en MULTI el arbol sigue vivo con menus abiertos y esta rama es la que evita que
	# camines o ataques mientras compras. Solo te corta A TI: tu companero sigue a lo suyo.
	var entrando: bool = Game.en_pelea.entrando_en_pelea()
	if Game.inventory_open or Game.partidas.debug_panel_open or Game.modales.hay_modal() or entrando:
		velocity = Vector2.ZERO
		if entrando:
			_actualizar_animacion(false, delta)   # quieto de verdad, no congelado a media zancada
		_atk_buffer = 0.0   # el golpe pendiente no sobrevive a una pantalla: se pulso para OTRO momento
		_golpe_pendiente = false
		_golpe_diferido = false
		# EN COMBATE NO se regenera aguante. La energia con la que entras a la pelea es la stamina
		# de exploracion ("correr antes de pelear se paga", ver Game.en_pelea._abrir_pelea): en un jugador
		# esto se congelaba con el arbol, pero en multi el arbol sigue vivo y quedarse en una pelea
		# larga te curaria el aguante gratis, incluido salir de _exhausted. Con un menu abierto si
		# regenera, como siempre.
		if not Game.modales.hay_modal_de(Game.menus_juego.Modal.COMBATE):
			current_stamina = minf(max_stamina, current_stamina + _regen_actual * delta)
			aguante_jug._tick_aguante_companeros(delta, false)   # el tiempo pasa para todos, no solo para ti
			if _exhausted and current_stamina >= max_stamina * exhausted_recover_ratio:
				_exhausted = false
		barras_fila._refrescar_barras()
		# EL RUIDO SE DESINFLA TAMBIEN AQUI. Con una faena abierta (picar, talar...) se esta en esta
		# rama, y en multijugador el mundo sigue: sin esto, el primer golpe bruto dejaba el ruido
		# clavado en su pico toda la faena, porque hacer_ruido no acepta uno mas flojo encima.
		huida_ruido._tick_ruido(delta)
		if Net.activo:
			# Que el otro te vea QUIETO, no congelado. Con tu sequito: sus cuerpos tambien viajan.
			Net.jugadores.enviar_estado(global_position, _facing, _sequito.posiciones_red(), huida_ruido._pose_red())
		return

	var direction: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_up", "move_down")
	# Con los dedos manda el joystick de la pantalla, que es ANALOGICO: las cuatro acciones de
	# movimiento son de dentro/fuera y con ellas no habria medias velocidades. Solo pisa al teclado
	# cuando hay un dedo puesto (eje != ZERO), asi que un mando o un teclado enchufado al movil
	# siguen funcionando.
	if Tactil.activo and Tactil.eje != Vector2.ZERO:
		direction = Tactil.eje
	var moving: bool = direction != Vector2.ZERO
	if moving:
		_facing = direction.normalized()  # recordamos hacia donde miramos

	# Modo segun teclas (Ctrl = sigilo tiene prioridad sobre Shift = correr).
	# Si estamos AGOTADOS, no se puede correr (hasta recuperar la mitad).
	var sneaking: bool = Input.is_action_pressed(&"sigilo")
	# El grupo va al paso del MAS CANSADO: basta con que UNO este sin fuelle para que el grupo entero
	# se arrastre, sea el lider o un companero. Antes, si el agotado era un companero, solo se perdia
	# el correr (seguias andando normal) y el que no podia mas te seguia el paso como si nada.
	var agotado: PersonajeData = aguante_jug._pj_agotado()
	var running: bool = Input.is_action_pressed(&"correr") and not sneaking \
		and moving and agotado == null

	var speed: float = walk_speed
	if agotado != null:
		# Alguien sin fuelle: el grupo se arrastra a velocidad de sigilo, corras o no.
		speed = walk_speed * sneak_multiplier
		movement_mode = 0
	elif sneaking:
		speed = walk_speed * sneak_multiplier
		movement_mode = 0
	elif running:
		speed = walk_speed * run_multiplier
		movement_mode = 2
	else:
		movement_mode = 1

	# Enemigo mas cercano. Se calcula UNA vez por frame y lo comparten el aguante, la Excelia de
	# Agilidad y el desenvainar. Antes solo se miraba al correr; ahora el arma tambien lo necesita.
	var cercano: Array = huida_ruido._enemigo_mas_cercano()
	var enemigo_cerca: Node = cercano[0]
	var dist_enemigo: float = float(cercano[1])

	# DESENVAINAR / ENVAINAR segun tengas un enemigo cerca y a la vista. Histeresis: entras dentro
	# de _ARMA_RANGE, sales al pasar de _ARMA_RANGE_SALIR.
	_tick_arma(enemigo_cerca, dist_enemigo)

	# Aguante: baja al correr, pero SOLO con un enemigo dentro del radio de peligro. Correr por el
	# pueblo o por un pasillo vacio ya no cansa (y encima regenera). Ir a por un bicho sigue
	# costando: cruzas los 300 px mucho antes de alcanzarlo, asi que "correr antes de pelear se
	# paga" se mantiene. Los companeros pagan exactamente lo mismo (ver _tick_aguante_companeros).
	var gastando: bool = false
	if running:
		# (A) Te persigue alguien (a ti o a un companero): pagas AUNQUE metas una pared de por medio.
		# Huir es correr con uno pegado a los talones, y cortar la esquina no te libra del esfuerzo.
		var persiguiendo: bool = huida_ruido._perseguidor()[0] != null
		# (B) O un enemigo dentro del radio de peligro al que VES (sin pared en medio). Correr a la
		# vista de un bicho cuesta; al otro lado de un muro que no te ve, correr es gratis.
		var cerca_visible: bool = enemigo_cerca != null and dist_enemigo <= _PELIGRO_RANGE and huida_ruido._vision_libre((enemigo_cerca as Node2D).global_position)
		gastando = persiguiendo or cerca_visible
	if gastando:
		current_stamina -= run_drain * delta
		if current_stamina <= 0.0:
			current_stamina = 0.0
			_exhausted = true  # nos quedamos sin fuelle
	else:
		current_stamina = minf(max_stamina, current_stamina + _regen_actual * delta)
		# Salimos de agotado al recuperar la mitad del aguante.
		if _exhausted and current_stamina >= max_stamina * exhausted_recover_ratio:
			_exhausted = false
	aguante_jug._tick_aguante_companeros(delta, gastando)

	barras_fila._refrescar_barras()

	# Sobrecarga (loot): cuanto mas peso en la mochila, mas lento (gradual).
	speed *= Game.overload_speed_factor()
	# Armadura: la categoria modula la velocidad de movimiento (placas te frenan,
	# ir ligero/sin armadura te acelera un pelin). Igual que en el ATB de combate.
	speed *= barras_fila._freno_armadura()
	# La AGILIDAD del que marca el paso: normalmente el que va en cabeza (por eso cambiar de lider
	# con 1/2/3 se nota tambien fuera del combate), pero si alguien va sin fuelle manda EL, que es
	# quien se arrastra. Con dos agotados, el de menos Agilidad (ver _pj_agotado).
	speed *= Game.excelia.agilidad_speed_mult(agotado)
	# Y lo que FRENAN los estados (Lento, Pegajoso; Presteza acelera). Manda el PEOR del grupo, como
	# con el que se queda sin fuelle: bajais juntos y en fila, asi que la baba que se ha comido el que
	# va detras os frena a todos. Va al final de la cadena, como un multiplicador mas: los modos de
	# movimiento (sigilo/correr) se calculan arriba y NO se tocan, que es lo que mantiene en pie la
	# invariante de que correr es siempre mas rapido que andar, lleves lo que lleves encima.
	speed *= Game.estados_mapa.estados_speed_mult_grupo()
	# Y lo que frena EL SUELO QUE PISAS: hoy, los charcos de limo de la sala del jefe (ver
	# DungeonFloor._TGeometria.freno_en). Va aqui, en la cola de la cadena y no tocando los modos de movimiento,
	# por lo mismo que los estados: correr por el limo sigue siendo mas rapido que andar por el limo.
	var piso: Node = PisoVivo.primero_de(self, &"dungeon_floor")
	if piso != null and (piso.get("geometria") != null):
		speed *= float(piso.geometria.freno_en(global_position))

	# PLANTADO MIENTRAS DAS EL ESPADAZO. Dar y andar a la vez no es que quede feo: es que MIENTE.
	# La animacion de golpe ocupa el cuerpo entero (ver PoseJugador.animacion, que devuelve "golpe_N"
	# y pisa al "walk_N"), asi que mientras atacabas las piernas se quedaban quietas y el personaje se
	# deslizaba por el suelo como si patinara.
	#
	# Se planta el cuerpo entero y no solo las piernas porque la otra salida -- dejar que las piernas
	# sigan andando durante el golpe -- pide una animacion que no existe: son ocho fotogramas de
	# cuerpo completo, no un tren de arriba y otro de abajo.
	#
	# CUESTA DUR_GOLPE (0,67 s) Y SE PAGA TAMBIEN AL FALLAR, que es lo que hay que vigilar al jugarlo:
	# si al golpear al aire se siente pegajoso, el numero a mover son los fps de la animacion 'golpe'
	# en PoseJugador.ANIMS (y DUR_GOLPE con ellos, que es su duracion exacta).
	if _golpe_t > 0.0:
		direction = Vector2.ZERO

	velocity = direction * speed
	var antes_de_andar: Vector2 = global_position
	move_and_slide()
	# LA LINEA DE LA PELEA DE OTRO te frena (y al tocarla te pregunta si entras): ver Game.arena_mapa.frenar_en_zonas_ajenas.
	Game.arena_mapa.frenar_en_zonas_ajenas(self, antes_de_andar)

	# La animacion va DESPUES de mover, con lo que de verdad ha pasado. Puesta antes, un personaje
	# empotrado contra una pared seguiria haciendo el paso: se mueve el que EMPUJA, no el que avanza.
	_actualizar_animacion(velocity.length() > 2.0, delta)

	# ALBOROTO: la mazmorra te oye. Correr mete ruido (llena el medidor de los brotes), ir en
	# sigilo lo baja. El modo ya esta calculado arriba (0 sigilo, 1 andar, 2 correr).
	Game.reloj_pisos.tick_alboroto(delta, movement_mode)
	huida_ruido._tick_ruido(delta)   # desinfla el estallido de un conjuro fallido (ver hacer_ruido)
	Game.conjuros.tick_hechizo_de_entrada(delta)   # devuelve el maná si la pelea del conjuro no llego a abrirse

	# --- Excelia: subida de habilidades por uso (interno; se aplica en el hogar) ---
	# Agilidad: HUIR de verdad. Ver _tick_huida. No le pasamos la velocidad del grupo: cada
	# personaje se mide con la SUYA (_vel_carrera_de), que es lo que de verdad le cuesta la fuga.
	huida_ruido._tick_huida()
	# Voluntad: andar a OSCURAS (08/10/2026). Ver _tick_oscuridad.
	huida_ruido._tick_oscuridad(delta)

	# DOS teclas, y no una: ATACAR y TOCAR COSAS son intenciones distintas y no se pueden
	# confundir. Con una sola tecla, ir a extraer un cristal con un bicho cerca podia
	# lanzarte al combate sin querer.
	#   ESPACIO = atacar al enemigo que tengas ENFRENTE (entra en combate). Va en el pulgar,
	#             que es lo comodo teniendo el WASD ocupado.
	#   F       = interactuar: puerta, escalera, altar, tienda, cadaver, objeto del suelo.
	# El ESPACIO no se tira si no habia nadie a tiro: se RECUERDA (ver ATK_BUFFER) y se reintenta cada
	# frame mientras dure. Es lo que hace que "pulsar cuando le ves venir" funcione contra una embestida
	# en vez de gastarse en balde a 20 px del bicho.
	golpes_jug._tick_ataque(delta)

	var inter: bool = Input.is_action_pressed(&"interactuar")
	if inter and not _interact_was:
		interaccion._try_interact()
	_interact_was = inter

	# Beber una pocion (Q): cura por el tiempo fuera de combate.
	var drink: bool = Input.is_action_pressed(&"curar")
	if drink and not _drink_was:
		barras_fila._beber_pocion()
	_drink_was = drink

	# 1/2/3: quien va EN CABEZA. Cambia el cuerpo que mueves, su aguante y su velocidad, y en
	# combate sera el suyo el combatiente que entra. Es la jugada tactica de fuera de combate:
	# entrar tu primero, o mandar delante al que aguanta.
	# Ahora cada hueco es fijo, asi que la tecla 1 (hueco 0) tambien sirve: pone en cabeza al
	# primero. cambiar_lider no hace nada si ya es el lider.
	for i in range(mini(Game.party.size(), _lider_was.size())):
		var pulsada: bool = Input.is_action_pressed(ACCIONES_LIDER[i])
		if pulsada and not _lider_was[i]:
			if Game.grupo.cambiar_lider(i):
				refrescar_lider()
		_lider_was[i] = pulsada

	# MULTIJUGADOR (hito 1): si hay sesion de red, difunde donde estoy para que el otro me vea
	# moverme. En un jugador (Net.activo == false) esto no hace nada.
	if Net.activo:
		Net.jugadores.enviar_estado(global_position, _facing, _sequito.posiciones_red(), huida_ruido._pose_red())


# ============================================================
#  CAMBIAR DE LIDER (teclas 1/2/3, o el gestor de equipo del Hogar)
#  El cuerpo del mapa es UNO solo: al cambiar de lider no se cambia de nodo, se le cambia la
#  CARA y las stats de las que tira. Lo unico que hay que tener cuidado de no perder es el
#  AGUANTE, que es de cada persona: el que se va atras se lleva el suyo tal y como lo dejo.
#
#  Y NADIE SE MUEVE DE SITIO. Antes el elegido "aparecia" en cabeza (te lo plantaba delante) y se
#  leia como si la fila se reordenara sola: una interaccion forzada. Ahora el cuerpo que llevas se
#  planta DONDE ESTABA EL ELEGIDO, el que deja la cabeza hereda el sitio que tenias tu, y los
#  demas se quedan clavados donde estaban y empiezan a seguir al nuevo desde ahi.
#
#  El viaje lo cuenta la CAMARA: va suavizada (position_smoothing en player.tscn), asi que al NO
#  llamar a reset_smoothing() -al reves que recolocar()- se desplaza sola hasta el nuevo cuerpo.
#  Ese paneo es toda la explicacion que necesita el cambio: la camara te lleva hasta el que has
#  elegido, en vez de traertelo a ti.
# ============================================================
func refrescar_lider() -> void:
	var nuevo: PersonajeData = Game.grupo.lider()
	# Donde esta cada uno JUSTO ANTES de tocar nada: los companeros por su cuerpo del sequito, y
	# el que hasta ahora iba en cabeza, aqui mismo.
	var previas: Dictionary = {}
	if _sequito != null and _sequito.has_method("posiciones"):
		previas = _sequito.posiciones()   # Dictionary por PersonajeData; NO es posiciones_red()
	if _pj_actual != null:
		previas[_pj_actual] = global_position
	# El cuerpo que mueves se va a donde estaba el elegido (la camara hace el viaje detras).
	if previas.has(nuevo):
		global_position = previas[nuevo]
		# Cambiar de lider NO es huir: el cuerpo salta al sitio del que iba delante, y sin esto ese
		# salto contaria como hueco abierto al perseguidor y regalaria excelia de Agilidad.
		huida_ruido._reset_huida()

	# El aguante del que hasta ahora iba delante se queda en SU ficha, incluido si estaba sin
	# fuelle: mandarlo atras no lo descansa.
	if _pj_actual != null:
		_pj_actual.stamina = current_stamina
		_pj_actual.set_meta("sin_fuelle", _exhausted)
	_pj_actual = nuevo
	# Y el del nuevo: -1 = nunca ha corrido (companero recien contratado) -> entra descansado.
	max_stamina = aguante_jug._calc_max_aguante()
	current_stamina = aguante_jug._aguante_de(_pj_actual)
	# El cansancio viaja CON la persona: si el que pones delante venia agotado, sigue agotado.
	_exhausted = bool(_pj_actual.get_meta("sin_fuelle", current_stamina < max_stamina * exhausted_recover_ratio))
	refrescar_grupo()
	# Y la fila, tal y como estaba: cada cuerpo en su sitio y el rastro tendido entre ellos.
	if _sequito != null and _sequito.has_method("reordenar"):
		_sequito.reordenar(previas)


# Repinta TODO lo que depende de quien va en el grupo: el cuerpo del lider, el sequito que va
# detras y las barras de vida de los companeros. No toca el aguante (de eso se encarga
# refrescar_lider), asi que se puede llamar todas las veces que haga falta.
func refrescar_grupo() -> void:
	_grupo_visto = Game.party.duplicate()
	_pj_actual = Game.grupo.lider()
	_pintar_cuerpo()
	if _sequito != null and _sequito.has_method("refrescar"):
		_sequito.refrescar()
	# MULTIJUGADOR: ha cambiado mi equipo, asi que los demas necesitan las caras nuevas. Van las DOS
	# mitades, y en este orden:
	#
	#  1) MI aspecto. Game.player_color/imagen/... son propiedades DELEGADAS al lider, asi que poner
	#     a otro en cabeza cambia mi aspecto. Sin reemitirlo, el otro se quedaba con el del lider
	#     anterior clavado en mi avatar principal -- y como ese mismo personaje aparecia ADEMAS
	#     (bien) en mi sequito, veia dos cuerpos con la misma cara. No era un desfase: el avatar
	#     principal se quedaba con el aspecto del saludo hasta que volvias a poner delante a ese.
	#  2) EL SEQUITO. Va despues para que el avatar principal ya este repintado cuando cambien las
	#     caras de detras: si no, hay un instante con dos iguales.
	#
	# Las dos son no-op sin sesion, y reparten a TODOS los peers (no asumen un solo invitado).
	Net.pisos.anunciar_aspecto()
	Net.jugadores.anunciar_grupo()
	# Y sus imbuiciones: al cambiar el equipo cambia QUIEN va en cada hueco, asi que el paquete de
	# imbuiciones (que va por posicion) se queda desfasado si no se reemite aqui tambien.
	Net.jugadores.anunciar_imbue()
	imbue_barras._rehacer_barras()
	barras_fila._refrescar_barras()
	# La MOCHILA del HUD va detras de la ultima columna de barras: si el grupo crece o mengua,
	# tiene que apartarse. Se le avisa aqui en vez de que ella lo mire cada frame.
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("recolocar"):
		hud.recolocar()


# Si el grupo ha cambiado desde el ultimo repintado, repintar. Se mira cada frame porque cambiar
# de gente pasa desde sitios muy distintos (taberna, Hogar, teclas 1/2/3) y comparar dos arrays
# cortos no cuesta nada; asi ninguno tiene que acordarse de avisar.
#
# La IMBUICION va por el mismo camino y por el mismo motivo: sus cargas se gastan DENTRO del
# combate, asi que al volver al mapa el elemento puede haber desaparecido sin que nadie de aqui se
# haya enterado. Mirar un int del dict cada frame es gratis y evita tener que avisar desde combat.
func _comprobar_grupo() -> void:
	if _grupo_visto != Game.party:
		refrescar_grupo()
	elif _imbue_visto != imbue_barras._firma_imbue():
		# Solo ha cambiado la imbuicion: NO vale llamar a refrescar_grupo, que re-difunde por red el
		# aspecto entero (el PNG de 128x128 de cada uno). Las cargas se gastan en cada combate, asi
		# que eso seria mandar las imagenes del grupo cada dos por tres.
		refrescar_imbue()


# Repinta SOLO los rastros de imbuicion: el tuyo y el de cada companero de la fila. Es el hermano
# ligero de refrescar_grupo, para lo que cambia a menudo.
func refrescar_imbue() -> void:
	_pintar_imbue()
	# refrescar_imbue y NO refrescar: aquella se salta a los companeros que no han cambiado de dueño,
	# que es justo el caso de aqui (misma gente, otra imbuicion).
	if _sequito != null and _sequito.has_method("refrescar_imbue"):
		_sequito.refrescar_imbue()
	# MULTIJUGADOR: canal propio y barato (un int por persona), no el aspecto completo.
	Net.jugadores.anunciar_imbue()


# Las barras de los COMPANEROS, debajo de las tuyas: mas finas y sin numeros gordos, porque son
# informacion de apoyo (¿aguanta el de atras?), no lo que estas mirando todo el rato. Cada una
# lleva delante el cuadradito de su color, que es como los distingues en el mapa.
# Van a la DERECHA, bajo el panel de piso/monedas, y no debajo de tus barras: la esquina de la
# izquierda ya la ocupan tus tres barras Y la caja de ayudas de teclas (hud.gd, en 8,64), asi que
# ahi se pisaban. A la derecha hay sitio de sobra y ademas quedan agrupadas con el resto de
# informacion de estado.
#
# Se anclan a la esquina TOP_RIGHT en vez de ponerles una x fija: asi siguen pegadas al borde
# aunque cambie la resolucion, igual que hace el panel de piso/monedas.
# ============================================================
#  LAS BARRAS DEL GRUPO
#  Cada personaje es una COLUMNA de tres barras (vida, aguante, mana), y las columnas van una al
#  lado de la otra: tu la primera, y los companeros a tu derecha en el orden en que te siguen.
#
#  Las de los companeros son IGUALES que las tuyas (mismo alto, mismo ancho, mismos colores y el
#  mismo orden): son las barras de una persona, y hacerlas distintas obligaria a traducir a cada
#  vistazo. Van SIEMPRE las tres aunque hoy no tenga hechizos, por lo mismo.
#
#  El cuadrado del PESO (la mochila) lo pinta hud.gd y se coloca DESPUES de la ultima columna,
#  asi que se aparta solo segun el tamaño del grupo. Por eso estas medidas son constantes
#  publicas: el HUD las lee para saber donde acaba la fila (ver hud.recolocar).
# ============================================================
const X_COL_BARRAS := 12.0    # donde empieza tu columna (misma sangria que siempre)
const ANCHO_COL := 200.0      # lo que mide una columna ENTERA (barras + cuadro de equipo)
const SEP_COL := 8.0          # aire entre una columna y la siguiente
# EL CUADRO DE EQUIPO, a la derecha de las tres barras de cada uno (ver cuadro_equipo.gd). Las
# barras se encogen para dejarle sitio DENTRO de la columna, asi que la fila sigue siendo una fila
# de columnas iguales y la mochila se coloca detras sola.
#
# Va del NOMBRE al FONDO DE LA ULTIMA BARRA, ni un pixel mas: ver ALTO_EQUIPO abajo.
const LADO_EQUIPO := 68.0
const SEP_EQUIPO := 6.0
const ANCHO_BARRA := ANCHO_COL - LADO_EQUIPO - SEP_EQUIPO
# El NOMBRE va encima de las tres barras, y por eso todo el bloque baja: con las barras pegadas
# al borde de arriba (y=12, como estaban cuando no habia grupo) el nombre se salia de la pantalla.
const Y_NOMBRE := 4.0
const ALTO_NOMBRE := 14.0
# Los tres huecos de una columna. TODOS los personajes usan estos, tu incluido: asi las columnas
# quedan alineadas al pixel y no hay dos sitios que puedan descuadrarse.
const Y_HP := Y_NOMBRE + ALTO_NOMBRE
const ALTO_HP := 18.0
const Y_EN := Y_HP + ALTO_HP + 4.0
const ALTO_EN := 12.0
const Y_MP := Y_EN + ALTO_EN + 4.0
const ALTO_MP := 12.0
# LA LINEA DE ABAJO, y el alto de todo lo que va a su lado. Todo lo que se pinte a la derecha de las
# barras -el cuadro de equipo de cada uno y la mochila del HUD- tiene que empezar en el nombre y
# acabar EXACTAMENTE aqui, en el fondo de la barra de mana. Antes el cuadro llegaba hasta el final
# del bloque (los chips incluidos) y se salia 25 px por debajo de las barras: la fila se veia
# descuadrada por abajo.
#
# Sale UNA SOLA VEZ y de aqui lo lee todo el mundo (hud.recolocar tambien): es lo unico que
# garantiza que sigan cuadrados el dia que una barra cambie de alto.
const Y_LINEA_BAJA := Y_MP + ALTO_MP
const ALTO_EQUIPO := Y_LINEA_BAJA - Y_NOMBRE
# La linea de CHIPS de estados (y las cargas de Foco), debajo de las tres barras. Los estados duran
# entre combates, asi que tienen que verse desde el mapa.
const Y_ESTADOS := Y_MP + ALTO_MP + 3.0
# 22 y no 12: desde que los estados se pintan como CHIPS con recuadro y no como una linea de texto
# recortada, la fila necesita el alto del chip. ALTO_BLOQUE lo recoge solo y hud.recolocar() baja la
# caja de teclas: no hay ningun otro sitio que dependa de esto.
const ALTO_ESTADOS := 22.0
# Donde acaba la fila entera. Lo lee hud.gd para colocar debajo la caja de ayudas de teclas.
const ALTO_BLOQUE := Y_ESTADOS + ALTO_ESTADOS


# La x donde arranca la columna del personaje i (0 = tu). La usa tambien el HUD para saber donde
# poner la mochila, que va detras de la ultima.
static func x_columna(i: int) -> float:
	# El borde seguro se suma aqui, que es el unico sitio que decide donde empieza la fila: en un
	# movil con la pantalla redondeada, la primera columna se comia el canto (ver Tactil.borde).
	return X_COL_BARRAS + Tactil.borde.x + float(i) * (ANCHO_COL + ancho_retrato() + SEP_COL)


# (06/11, rework del HUD) Con RETRATOS (HudEstilo.retratos) la columna lleva la cara a la izquierda y crece eso.
const LADO_RETRATO := 50.0

static func ancho_retrato() -> float:
	return LADO_RETRATO + 6.0 if HudEstilo.retratos else 0.0



# Donde empiezan las columnas del OTRO jugador (BarrasOtros): detras de la mochila y el farol del HUD (hud.recolocar,
# que los pone a partir de x_columna(party) con el lado de ALTO_EQUIPO) y un poco de aire.
func x_otros() -> float:
	# En la pelea tactica no hay mochila ni farol que saltar: pegadas a las tuyas.
	if Game.arena_mapa.pelea_tactica_en_curso():
		return x_columna(Game.party.size()) + 14.0
	return x_columna(Game.party.size()) + 4.0 + ALTO_EQUIPO * 2.0 + Hud.SEPARACION_FAROL + 5.0 + Hud.ANCHO_TEXTO_FAROL + 14.0


# Rehace TODAS las columnas de barras: una por miembro del grupo, en su ORDEN FIJO de party (el
# hueco 0 es siempre el primero del equipo, no "el lider"). La columna del que va en cabeza lleva
# una coronita en el nombre. Se llama al cambiar el grupo o el lider (refrescar_grupo).
var _barras_otros: BarrasOtros = null


# EL CUERPO. Desde que hay arte es un MunecoJugador: la pila de capas (cuerpo, armadura, armas) que
# se tiñe con tu color. El ColorRect de player.tscn se queda de RESPALDO y solo se ve si el muñeco
# no ha podido montarse -- igual que un bicho sin generador sigue saliendo como un cuadrado. Vale la
# pena: si algun dia falta un horneado, el juego se ve raro pero se juega, en vez de moverse un
# personaje invisible.
func _pintar_cuerpo() -> void:
	var cuerpo := get_node_or_null("ColorRect") as ColorRect
	if _muneco == null:
		_muneco = MunecoJugador.new()
		add_child(_muneco)
		_muneco.z_index = Game.Z_PERSONAJES   # por encima de lo del mundo (ver Game.Z_PERSONAJES)
	_muneco.montar(Game.grupo.lider())
	if _muneco.hay_dibujo():
		# El tinte y el metal son los MISMOS que ya elegiste: no hay ajuste nuevo que tocar, solo
		# que ahora en vez de pintar un cuadrado pintan una persona.
		_muneco.tenir(Game.player_color, Game.player_metalico)
		# TU IMAGEN, EN LA CABEZA. Es la misma que ya se pintaba en el ColorRect de respaldo (la
		# linea de abajo), solo que ahora va donde tiene que ir. Sin esta llamada el muñeco tapa el
		# ColorRect y tu retrato deja de verse en el mapa sin que nada de errores: eso es lo que
		# pasaba desde que entro el arte.
		_muneco.poner_cara(Game.caras.textura_cuerpo())
		_muneco.animar(PoseJugador.animacion(_facing, movement_mode, false))
		if cuerpo != null:
			cuerpo.visible = false
	elif cuerpo != null:
		cuerpo.visible = true
		cuerpo.color = Game.player_color
		cuerpo.material = Game.caras.material_cuerpo()
	_pintar_imbue()


# Traduce el estado del movimiento a la animacion que toca. Quien decide QUE animacion es
# PoseJugador, no esto -- la misma regla la necesitan el compañero, el jugador remoto y el visor.
#
# Se llama en cada frame de fisica y solo hace algo cuando la animacion CAMBIA (lo filtra el propio
# muñeco): reiniciarla cada frame la dejaria congelada en el primer fotograma.
func _actualizar_animacion(moviendose: bool, delta: float) -> void:
	if _golpe_t > 0.0:
		_golpe_t -= delta
		# SE ACABO EL GESTO: AHORA se resuelve el golpe, no antes (playtest 20/09). Estaba pegado al
		# sonido, o sea al 55 % del arco, y eso traia las dos quejas de siempre: la pelea se decidia
		# con medio espadazo por dar -- un bicho que se apartaba en la segunda mitad entraba en
		# combate igual -- y encima habia que esperar el resto de la animacion (via el reloj de
		# enemy._iniciar_impacto) hasta que saltaba la pantalla, o sea que se sentia con retraso.
		#
		# Ahora _try_attack mira _enemigos_a_tiro() en el ULTIMO fotograma y corta en el acto: lo que
		# cuenta es donde esta el bicho cuando el golpe termina. (La embestida del enemigo siguio esta
		# misma regla hasta el 08/10; ahora se mira en su porrazo, ver enemy.persecucion._golpe_alcanza.)
		if _golpe_t <= 0.0 and _golpe_pendiente:
			_golpe_pendiente = false
			golpes_jug._try_attack(0.0)
	# EL SONIDO DEL ESPADAZO, en el instante en que el arma contacta y no al pulsar (ver
	# _tick_ataque). Va aqui, pegado al reloj de la animacion, porque es lo que lo hace caer en el
	# fotograma correcto: el gesto y el golpe van al mismo compas. SUENA AUNQUE FALLE: golpear al aire
	# tiene que sonar a golpe al aire, no a nada.
	if _golpe_sfx_t >= 0.0:
		_golpe_sfx_t -= delta
		if _golpe_sfx_t < 0.0:
			Sonido.golpe("", golpes_jug._estilo_del_golpe())
	if _desenv_t > 0.0:
		_desenv_t -= delta
	if _muneco == null or not _muneco.hay_dibujo() or _en_faena:
		return
	# El gesto de sacar el arma manda mientras dura (como el golpe): es una transicion, no se elige
	# desde PoseJugador.animacion.
	if _desenv_t > 0.0:
		_muneco.animar("desenvainar_%d" % SpriteLienzo.dir8(_facing))
		return
	_muneco.animar(PoseJugador.animacion(_facing, movement_mode, moviendose,
		_golpe_t > 0.0, _desenvainado, _golpe_variante))


# PESCANDO: se gira hacia donde apunta la caña. Con el modal puesto el animado de arriba no corre (y en
# solitario el arbol esta en pausa), asi que se le pone la pose aqui mismo. El _facing nuevo viaja solo
# en enviar_estado, que si se manda con el modal.
func mirar_hacia(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	_facing = dir.normalized()
	if _muneco != null and _muneco.hay_dibujo() and not _en_faena:
		_muneco.animar(PoseJugador.animacion(_facing, movement_mode, false, false, _desenvainado, 0))


# Donde tiene la mano, en coordenadas globales (la caña de pescar cuelga de ahi, ver CanaPesca).
func mano_global(izquierda: bool) -> Vector2:
	if _muneco == null or not _muneco.hay_dibujo():
		return global_position + Vector2(0.0, -10.0)
	var m: Vector2 = _muneco.punto_mano(izquierda)
	return global_position + Vector2(0.0, -10.0) if m == Vector2.INF else _muneco.global_position + m


# ¿Lleva un arma que pintar / desenvainar? Puños no cuenta; un escudo en la otra mano tampoco lo
# desenvaina (eso es futuro).
func _arma_equipada() -> bool:
	var m = Game.equipped_main
	if m is WeaponData and int(m.tipo) != WeaponData.Tipo.PUNOS:
		return true
	return Game.equipped_off is WeaponData


# LA MAQUINA DE ESTADO DEL ARMA. Con un enemigo VIVO, VISIBLE (sin pared en medio) y a tiro, el
# personaje desenvaina; se aleja lo bastante y la envaina. En sigilo nunca la saca (PoseJugador
# devuelve 'sigilo' aunque _desenvainado sea true), asi que aqui no hace falta un caso aparte.
func _tick_arma(enemigo: Node, dist: float) -> void:
	if not _arma_equipada():
		if _desenvainado:
			_desenvainado = false
		return
	var visible: bool = enemigo != null and is_instance_valid(enemigo) \
		and huida_ruido._vision_libre((enemigo as Node2D).global_position)
	var quiere: bool
	if _desenvainado:
		quiere = visible and dist <= _ARMA_RANGE_SALIR
	else:
		quiere = visible and dist <= _ARMA_RANGE
	# No cambiar de estado en mitad de un gesto (sacar el arma o dar el golpe).
	if _desenv_t > 0.0 or _golpe_t > 0.0:
		return
	if quiere and not _desenvainado:
		_desenvainado = true
		_desenv_t = _DESENVAINAR_DUR
		_ultima_mano_golpe = 1   # el proximo golpe empieza por la derecha
	elif not quiere and _desenvainado:
		_desenvainado = false


# LA IMBUICION PUESTA, en el cuerpo: aura si es un Manto, el efecto en el arma si es un Filo (ver
# ImbueVisual y MunecoJugador.poner_imbue). Es informacion de juego, no adorno -- la imbuicion dura
# entre combates y se gasta por cargas, asi que saber de un vistazo si la llevas puesta importa.
func _pintar_imbue() -> void:
	# La firma se apunta AQUI (no en refrescar_grupo) porque este es el punto por el que pasan todos
	# los repintados del cuerpo, vengan de donde vengan.
	_imbue_visto = imbue_barras._firma_imbue()
	if _muneco != null:
		_muneco.poner_imbue(ImbueVisual.de_ficha(Game.grupo.lider()))


# True si estamos agotados (lo consulta el enemigo para atacar al instante).
func is_exhausted() -> bool:
	return _exhausted


# El aguante de UN miembro del grupo: (actual, maximo). Lo pide Game al montar el combate, porque
# esa barra es la ENERGIA con la que cada uno entra a pelear (KAN-57). El del que va en cabeza no
# esta en su ficha sino en las variables vivas (las usa el movimiento), de ahi el caso aparte.
# Vuelca a las variables vivas el aguante que la FICHA del lider trae ahora mismo. Lo llama Game
# al salir del combate: alli la energia se gasta y se regenera por persona, y se guarda en las
# fichas; sin esto, el cuerpo del mapa seguiria con el aguante que tenia al entrar y se comeria
# todo lo que paso en la pelea.
func recargar_aguante_lider() -> void:
	_pj_actual = Game.grupo.lider()
	max_stamina = aguante_jug._calc_max_aguante()
	current_stamina = aguante_jug._aguante_de(_pj_actual)
	_exhausted = bool(_pj_actual.get_meta("sin_fuelle", current_stamina < max_stamina * exhausted_recover_ratio))


# El aguante de UN miembro del grupo: (actual, maximo). Lo pide Game al montar el combate, porque
# esa barra es la ENERGIA con la que cada uno entra a pelear (KAN-57). El del que va en cabeza no
# esta en su ficha sino en las variables vivas (las usa el movimiento), de ahi el caso aparte.
func aguante_de_grupo(pj: PersonajeData) -> Vector2:
	if pj == _pj_actual:
		return Vector2(current_stamina, max_stamina)
	return Vector2(aguante_jug._aguante_de(pj), aguante_jug._calc_max_aguante(pj))


# Olvida la persecucion en curso. Se llama al perderla y, MUY importante, en los teletransportes:
# un salto de posicion (cambiar de lider, bajar de piso) dispararia el hueco de golpe y regalaria
# excelia por algo que no has corrido.
# Version publica: la llama Game al SALIR de un combate. En multi el mundo sigue vivo mientras
# peleas, asi que la distancia al perseguidor puede haber dado un salto que no has corrido tu.
func reset_huida() -> void:
	huida_ruido._reset_huida()


# Lo que un bicho "oye" de mi: mi velocidad de verdad + el ruido que estoy haciendo por otras vias
# (cantar, un conjuro que revienta). Lo pregunta enemy.deteccion._detecta_a; quien no tenga este metodo (un
# companero, el avatar de otro humano) sigue midiendose solo por su velocidad, como siempre.
func ruido_oido() -> float:
	return velocity.length() + ruido_extra + _ruido_pico


# Un ruido de GOLPE que se desinfla en 'segundos' (el estallido de un conjuro fallido). No se suma
# al que hubiera: se queda el mas fuerte, que es como funciona un ruido de verdad — dos petardazos
# seguidos no suenan al doble, suena el gordo.
func hacer_ruido(cuanto: float, segundos: float) -> void:
	if cuanto <= _ruido_pico:
		return
	_ruido_pico = cuanto
	_ruido_pico_dur = maxf(0.01, segundos)
	_ruido_pico_t = _ruido_pico_dur


# TODO lo que hace el boton de atacar, que ya no es una sola cosa:
#
#   TOQUE CORTO  -> el ataque de siempre (entrar en combate cuerpo a cuerpo).
#   MANTENER 1 s -> si llevas baston o varita, sacas tus hechizos y recitas AHI MISMO (casteo_mapa). Con uno ya
#                   cargado, mantener lo deshace (ver conjuro_cargado.gd).
#
# TOQUE O MANTENIDO (decision del usuario, 14/09/2026): con enemigo en la zona de golpe, o sin arma
# magica, el espadazo sale en el instante en que pulsas — esperar se sentiria con retraso, y contra una
# embestida eso es la diferencia entre entrar tu o entrar el. Pero con baston o varita y NADIE delante
# el espadazo se guarda (_golpe_diferido): sale al soltar si era un toque, y si mantienes se abre el
# recitado sin bastonazo y el gesto sale al lanzar el hechizo. Si a mitad del mantenido alguien entra
# en la zona, le pegas igual (el buffer no caduca mientras mantienes, y con el el contra).
#
# Solo si el flanco NO ha entrado en combate empieza a contar el mantenido: teniendo al bicho
# pegado, la pulsacion ya se ha gastado en pegarle.
const CASTEO_MANTENER := 1.0   # segundos aguantando el boton para sacar los hechizos


# ============================================================
#  LA FAENA (picar, talar...): ver scripts/world/faena.gd
# ============================================================
# Mientras dura, el muñeco NO lo anima este script: lo lleva la faena, que sabe cuanto has cargado y
# cuando pega el golpe. Aqui solo se le deja correr con el arbol en pausa (en solitario el minijuego
# pausa el juego, igual que la pesca) y se le devuelve todo como estaba al acabar.
var _en_faena: bool = false
# Lo que viaja por red de la faena (ver Net.jugadores.empaquetar_pose): cual es (0 = ninguna, indice en
# PoseJugador.FAENAS + 1), si va volteada y el tier de la herramienta, para que el otro vea el pico
# de su color. Cada golpe sube _golpe_seq, el mismo contador de los espadazos.
var _faena_red: int = 0
var _faena_volteo: bool = false
var _faena_tier: int = 1
var _faena_golpe_tipo: int = 0

func empezar_faena(faena: String, volteado: bool, tier: int) -> MunecoJugador:
	_en_faena = true
	_faena_red = PoseJugador.FAENAS.find(faena) + 1
	_faena_volteo = volteado
	_faena_tier = clampi(tier, 1, 7)
	_golpe_t = 0.0
	_desenv_t = 0.0
	if _muneco != null:
		_muneco.process_mode = Node.PROCESS_MODE_ALWAYS
		_muneco.scale.x = -1.0 if volteado else 1.0
	return _muneco if _muneco != null and _muneco.hay_dibujo() else null


# Un golpe de la faena: para que el otro jugador lo vea caer a la vez y lo OIGA (ver remote_player),
# con como ha salido (el enum Golpe de su minijuego).
func faena_golpe(tipo: int = 0) -> void:
	_faena_golpe_tipo = tipo
	_golpe_seq = (_golpe_seq + 1) & 0xFF


func terminar_faena(mirada: Vector2) -> void:
	_en_faena = false
	_faena_red = 0
	_faena_volteo = false
	if mirada != Vector2.ZERO:
		_facing = mirada.normalized()
	if _muneco != null:
		_muneco.scale.x = 1.0
		_muneco.process_mode = Node.PROCESS_MODE_INHERIT
		_muneco.poner_herramienta({})
		_muneco.animar(PoseJugador.animacion(_facing, movement_mode, false))


func en_faena() -> bool:
	return _en_faena


# La zona que barre el espadazo ahora mismo (ver ZONA_GOLPE_FONDO). La usa tambien el visor de hitboxes.
func zona_golpe() -> Rect2:
	return Cuerpos.zona_delante(self, _facing, ZONA_GOLPE_FONDO, ZONA_GOLPE_ANCHO)


# ¿Tengo la intencion de atacar a ESTE bicho ahora mismo? La pregunta el enemigo antes de abrirse la
# pelea a su nombre: si yo tenia el espacio puesto y le estaba mirando, el CONTRA es mio y la
# iniciativa (media barra de ATB) tambien, aunque su carga haya llegado antes en este frame.
# Golpear una embestida es leer el telegrafiado, no ganar una carrera de frames.
func quiere_atacarme(bicho: Node) -> bool:
	if (_atk_buffer <= 0.0 and not _golpe_pendiente) or bicho == null or not is_instance_valid(bicho):
		return false
	for par in golpes_jug._enemigos_a_tiro():
		if par[1] == bicho:
			return true
	return false


# ============================================================
#  RECITAR UN HECHIZO EN EL MAPA (mantener el boton de atacar)
# ------------------------------------------------------------
# Es la forma que tiene un mago de ABRIR la pelea: recitas aqui fuera, el conjuro se queda CARGADO, andas con el y
# eliges donde cae (conjuro_cargado.gd). Toda la maquina del recitado vive en casteo_mapa.gd; aqui solo esta el
# "puedo o no" y a donde va lo recitado.
const CASTEO_MAPA = preload("res://scripts/ui/casteo_mapa.gd")
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const RETRATO_COMBATE = preload("res://scripts/ui/retrato_combate.gd")
const PROYECTIL_HECHIZO = preload("res://scripts/actors/player/proyectil_hechizo.gd")
const CONJURO_CARGADO = preload("res://scripts/ui/conjuro_cargado.gd")

# A esta distancia un toque corto avisa de que puedes recitar en vez de dar un espadazo al aire.
const RANGO_CASTEO := 200.0


# EL CUERPO DEL MUNDO de uno de mis personajes: yo si va en cabeza, su hueco del sequito si no.
func cuerpo_de(pj: PersonajeData) -> Node2D:
	if pj == null:
		return null
	if pj == Game.grupo.lider():
		return self
	if _sequito != null and is_instance_valid(_sequito) and _sequito.has_method("cuerpo_de"):
		return _sequito.cuerpo_de(pj)
	return null

# Sale el disparo hacia 'objetivo' y, al llegar, abre la pelea. PROVISIONAL: vuela el proyectil de los
# conjuros (sin hechizo, su forma de siempre) hasta que la flecha y el virote tengan su dibujo.
const COLOR_DISPARO := Color(0.82, 0.72, 0.52)


# Algo de fuera se lleva el canto por delante (un bicho que me alcanza y abre la pelea). Lo llama
# quien entra en combate.
#
# El conjuro NO se pierde: se apunta por donde iba y la pantalla de combate lo RETOMA en esa misma
# frase (ver Game.conjuros.apuntar_canto_a_medias). Que te interrumpan a la tercera frase y perderlo todo era
# el peor castigo posible, y encima por algo que no depende de ti.
func interrumpir_casteo() -> void:
	if is_instance_valid(_casteo):
		var a_medias: Dictionary = _casteo.interrumpir()
		if not a_medias.is_empty():
			Game.conjuros.apuntar_canto_a_medias(a_medias.get("spell"), int(a_medias.get("frase", 0)),
				Game.grupo.lider())
	_casteo = null


func _toast(texto: String) -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast(texto)


func _avisar_no_puedo_entrar() -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("No puedes entrar en esa pelea ahora mismo.")


# EL BULTO CON EL QUE SE PELEA, no la caja de colision de player.tscn (esa es la HUELLA DE LOS PIES,
# con la que se choca contra los muros). Son dos cosas distintas a proposito: ver la nota de los dos
# cuerpos en pose_jugador.gd, que es donde viven los numeros.
#
# Va como METODO y no como constante porque es asi como lo pregunta Cuerpos.caja_de (por
# has_method): el bicho no tiene que saber si lo que tiene delante es el jugador, un compañero o el
# otro humano, solo si sabe decir cuanto ocupa. Lo que no lo sepa se queda con el cuerpo base de
# 32x32.
func caja_cuerpo() -> Rect2:
	return PoseJugador.CAJA_CUERPO


# INTERACTUAR (F). El orden NO es por distancia entre categorias, es por lo EFIMERO que es cada
# cosa: primero lo que se te puede escapar, y al final lo que va a seguir ahi dentro de una hora.
#   1) NPC interactuable (altar, tienda, puerta, escalera, hogar).
#   2) EXTRAER el cristal de un cadaver  -> se pudre (ver Enemy.CADAVER_SEGUNDOS).
#   3) RECOGER un item del suelo         -> es lo que acaba de soltar el bicho.
#   4) RECOLECTAR una veta o una planta  -> no se va a ningun sitio.
#
# El pickup subio por delante del recolectable despues de un playtest: matabas un bicho en la orilla
# del estanque y la F abria la caña de pescar en vez de coger tu propio loot, porque el charco es un
# "recolectable" enorme que gana la medida de cercania casi siempre. Mismo motivo por el que el
# cadaver iba ya delante: lo perecedero primero.
#
# ATACAR ya NO esta aqui: tiene su propia tecla (ESPACIO). Asi, acercarte a lootear con un
# bicho al lado no te mete en un combate que no habias pedido.
# Si hay ALGO a mano con lo que interactuar (lo mismo que mira _try_interact). Lo pregunta la barra
# tactil para encender o apagar su boton de interactuar.
#
# Empezo siendo una sola funcion que decidia POR TI cual de las dos cosas hacer (tocar si habia algo,
# pegar si no). Sonaba bien y jugando era malo: con un cadaver o una veta al lado, el boton no
# atacaba nunca y entrar en combate se volvia un baile. Ahora son dos botones y dos preguntas, y cada
# uno se apaga cuando no tiene nada que hacer, que se ve de un vistazo y no hay que adivinarlo.
func hay_algo_que_tocar() -> bool:
	return objetivo_interaccion() != null


# LO QUE HARIA LA F AHORA MISMO, en el mismo orden de prioridad que _try_interact: puertas y oficios,
# cadaver, objeto del suelo, veta o planta y, lo ultimo, el estanque. Un solo sitio para las tres
# preguntas (la F, el boton tactil y el boton flotante del HUD): si cada una buscara por su cuenta, el
# boton podria decir "Talar" y la F abrir la tienda.
func objetivo_interaccion() -> Node:
	var n: Node = interaccion._mas_cercano_en_grupo("interactable", false)
	if n != null and n.has_method("interact_with_player"):
		return n
	n = interaccion._mas_cercano_en_grupo("corpse", true)
	if n != null:
		return n
	n = interaccion._mas_cercano_en_grupo("pickup", false)
	if n != null and n.has_method("recoger"):
		return n
	n = interaccion._mas_cercano_en_grupo("recolectable", false, "estanque")
	if n == null:
		n = interaccion._mas_cercano_en_grupo("estanque", false)
	if n != null and n.has_method("interactuar"):
		return n
	return null


# EL TEXTO DEL BOTON FLOTANTE para ese objetivo ("Entrar en la tienda", "Talar", "Recoger Jabalí").
# Quien sabe decirlo mejor lo dice el (texto_interaccion); lo generico sale de su grupo.
static func texto_interaccion(n: Node) -> String:
	if n == null:
		return ""
	if n.has_method("texto_interaccion"):
		return String(n.texto_interaccion())
	if n.is_in_group("corpse"):
		var d = n.get("data")
		return "Recoger %s" % d.enemy_name if d is EnemyData else "Recoger"
	if n.is_in_group("pickup"):
		var it = n.get("item")
		return "Recoger %s" % Game.escaparate.item_display_name(it) if it is Resource else "Recoger"
	return "Interactuar"


# EL ICONO del boton flotante: el nombre de una funcion de Iconos. La herramienta con la que se hace (el
# pico, el hacha, la hoz, la caña, el cuchillo de desollar) y la mano para lo demas (puertas, oficios).
static func icono_interaccion(n: Node) -> String:
	if n == null:
		return ""
	if n.is_in_group("estanque"):
		return "cana"
	if n.has_method("es_veta"):
		if n.es_veta():
			return "pico"
		return "hacha" if n.es_madera() else "hoz"
	if n.is_in_group("corpse"):
		return "cuchillo"
	if n.is_in_group("pickup"):
		return "bolsa"
	if n.is_in_group("escalera"):
		return "flecha_arriba" if bool(n.get("sube")) else "flecha_abajo"
	return "mano"


func hay_enemigo_a_tiro() -> bool:
	return not golpes_jug._enemigos_a_tiro().is_empty()


# ¿Puedo recitar algo? Con baston o varita y hechizos equipados, siempre: lo de apoyo se lo pones a los tuyos y lo de
# ataque se queda cargado. Va aqui porque un boton APAGADO no acepta el mantenido (ver
# touch_controls._conectar_mantener): sin esto, en el movil seria imposible recitar sin un enemigo delante.
func hay_conjuro_a_tiro() -> bool:
	var pj: PersonajeData = Game.grupo.lider()
	return Game.consumo.lleva_arma_magica(pj) and not Game.saber.hechizos_equipados(pj).is_empty()


# LO QUE DECIDE SI EL BOTON DE ATACAR ESTA ENCENDIDO. No es lo mismo que "puedo dar un espadazo":
# con un arma magica, a media pantalla ya puedes hacer algo (mantener y cantar), y el boton tiene
# que decirtelo. Ademas es NECESARIO: un boton apagado no acepta ni el mantenido (ver
# touch_controls._conectar_mantener), asi que con esto apagado era literalmente imposible ponerse a
# recitar en el movil — te encendia a distancia de espadazo, y ahi la pulsacion ya se va en el
# espadazo.
func hay_algo_que_atacar() -> bool:
	return hay_enemigo_a_tiro() or hay_conjuro_a_tiro()


# ¿Se ha quedado sin fuelle el que marca el paso? Lo mira la barra tactil para apagar el boton de
# correr: el codigo ya deja de correr solo, pero el boton se quedaria hundido diciendo que corres.
func sin_fuelle() -> bool:
	return _exhausted or aguante_jug._pj_agotado() != null


# Recoloca al jugador (lo usa el generador del piso para plantarte en la sala de
# entrada, que cambia con cada mapa). Olvida la persecucion en curso: un
# teletransporte NO es huir y no debe contar como excelia.
func recolocar(pos: Vector2) -> void:
	global_position = pos
	huida_ruido._reset_huida()
	# EL SEQUITO VIENE CONTIGO. Esto no es un detalle: los companeros son cuerpos con colision, y
	# el rastro que traian apunta al sitio del que acabas de salir. Sin rehacerlo aqui se quedaban
	# plantados donde nace el jugador en la escena -que en la mazmorra es roca maciza-, sin poder
	# salir de la piedra ni volver a la fila: bajabas al piso y te encontrabas solo.
	if _sequito != null and _sequito.has_method("teletransportar"):
		_sequito.teletransportar()
	# La camara va suavizada: sin esto, al plantarte en el piso nuevo se vendria detras
	# haciendo una panoramica de media mazmorra en vez de estar YA donde estas.
	var cam: Camera2D = get_node_or_null("Camera2D")
	if cam != null:
		cam.reset_smoothing()


# Ignora ESPACIO y F hasta que las SUELTES. Hace falta porque esas mismas pulsaciones pueden
# venir de cerrar otra pantalla: bajar de piso es pulsar F, y el minijuego de extraccion se
# juega a ESPACIAZOS. Sin esto, el ultimo espacio del minijuego te lanzaria contra el bicho
# que tengas al lado nada mas volver al mapa.
func bloquear_interaccion() -> void:
	_interact_was = true
	_attack_was = true
	_golpe_diferido = false


# Cuanto hay que encoger la fila del grupo para que quepa entre el borde izquierdo y la botonera.
# 1.0 = cabe entera. Nunca agranda (no tiene sentido inflar la interfaz en un monitor grande).
#
# OJO CON LAS UNIDADES: el proyecto estira por 'canvas_items' con aspecto 'expand', asi que el ancho
# LOGICO nunca baja de los 1280 de referencia —el motor ya encoge la ventana entera por su cuenta—
# y aqui se mide en logico. O sea que esto NO salta por cambiar de resolucion, salta por el TAMAÑO
# DEL GRUPO, que es lo que de verdad hacia desbordar la fila: con cuatro companeros y los botones
# grandes de antes, la fila pedia 1280 justos y las tarjetas se metian debajo de la botonera.
#
# Hoy, con PARTY_MAX = 4 y los botones de escritorio, la fila pide ~1227 de 1280: cabe, y esto se
# queda de RED DE SEGURIDAD para el dia que crezca el grupo, la columna o la botonera. El suelo es
# bajo a proposito: entre "se lee pequeño" y "se solapa", lo segundo no es aceptable.
const ESCALA_FILA_MIN := 0.35

func escala_fila() -> float:
	var vp: Viewport = get_viewport()
	if vp == null:
		return 1.0
	# A la derecha, la botonera del HUD; EN LA PELEA TACTICA, la columna del registro y los botones, que es mas ancha
	# (B5, playtest 11/10: las barras del otro grupo se metian debajo del Registro). Lo mismo que descuenta la camara
	# (Game.arena_mapa._rect_util_tactico).
	var derecha: float = Hud.ancho_botonera()
	if Game.arena_mapa.pelea_tactica_en_curso():
		derecha = maxf(derecha, Game.arena_mapa._combat_montaje_script.ANCHO_COL_DER + Game.arena_mapa._combat_script.MARGEN_UI * 2.0 + Tactil.borde.x)
	var disponible: float = float(vp.get_visible_rect().size.x) - derecha - X_COL_BARRAS
	# Lo que ocupa TODO: una columna por miembro del grupo, mas la mochila del HUD detras, mas el
	# FAROLILLO detras de ella.
	#
	# El farol hay que contarlo: sin el, la cuenta daba "cabe" con la fila a escala 1 y luego el
	# cuadro se salia por la derecha, metiendose debajo de la botonera. Con 4 personajes la fila ya
	# pide ~1227 de 1280, asi que 64 px mas no son un detalle -- se ve enseguida en movil, que es
	# donde menos ancho sobra.
	var necesario: float = x_columna(maxi(Game.party.size(), 1)) \
		+ Hud.LADO_MOCHILA + Hud.SEPARACION_FAROL + Hud.LADO_MOCHILA \
		+ Hud.ANCHO_TEXTO_FAROL + 8.0
	# En la pelea tactica la mochila y el farol no estan (el HUD se esconde, Game.arena_mapa._despejar_para_tactico).
	if Game.arena_mapa.pelea_tactica_en_curso():
		necesario = x_columna(maxi(Game.party.size(), 1)) + 8.0
	# Y las del otro jugador, si las hay (BarrasOtros, detras del farol).
	if _barras_otros != null and _barras_otros.ancho() > 0.0:
		necesario = x_otros() + _barras_otros.ancho() + 8.0
	if necesario <= 0.0:
		return 1.0
	return clampf(disponible / necesario, ESCALA_FILA_MIN, 1.0)


# EN LA PELEA TACTICA las barras de arriba leen del combatiente de cada uno (ver _refrescar_barras).
# La pelea lo engancha al montarse y lo suelta (Callable vacio) al desmontarse, y las repinta ella
# tras cada cambio: en solitario el arbol esta en pausa y este _process no corre.
var _combatiente_de: Callable = Callable()
# Y SUS ESTADOS (08/10): en pelea viven en el combatiente, no en la ficha, asi que los chips de debajo de cada barra
# tambien se le piden a la pelea (combat_tactico.chips_de_mi_pj). Sin esto la caja salia vacia toda la pelea.
var _chips_de_pelea: Callable = Callable()

func usar_barras_de_pelea(f: Callable, chips: Callable = Callable()) -> void:
	_combatiente_de = f
	_chips_de_pelea = chips if f.is_valid() else Callable()
	_maximos.clear()
	barras_fila._refrescar_barras()


func refrescar_barras() -> void:
	_maximos.clear()   # quien lo pide acaba de cambiar algo (el equipo, la formacion): los maximos, al dia ya
	_freno[0] = -1000
	barras_fila._refrescar_barras()


# LOS MAXIMOS DE CADA BARRA (vida, aguante, mana), recordados MAXIMOS_FOTOGRAMAS (optimizacion 1E, 19/10/2026): salen
# de las estadisticas, el equipo y las runas de cada uno, y recalcularlos para todo el grupo en cada fotograma era lo
# que mas gastaba el jugador (~80 us). Lo de ahora (la vida que te queda...) se sigue leyendo en cada fotograma; un
# maximo que cambia (una comida, un estado) llega a la barra en 0,1 s, y refrescar_barras() lo pone al momento.
const MAXIMOS_FOTOGRAMAS := 6
# Y EL FRENO DE LA ARMADURA AL ANDAR (Game.ficha.armor_speed_mult recorre las cinco piezas con sus metas, ~40 us): igual.
var _freno: Array = [-1000, 1.0]   # [fotograma, multiplicador]

var _maximos: Dictionary = {}   # PersonajeData -> [fotograma, vida, aguante, mana]


# De quien es la columna de arriba bajo ese punto de la PANTALLA (null = de nadie). Por la transformada
# con canvas: la capa de las barras va escalada (escala_fila) y su rect global no es el de pantalla.
func pj_en_pantalla(pos: Vector2) -> PersonajeData:
	for fila in _barras:
		var raiz: Control = fila["raiz"]
		if not is_instance_valid(raiz) or not raiz.is_visible_in_tree():
			continue
		if (raiz.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, raiz.size)).has_point(pos):
			return fila["pj"]
	return null
