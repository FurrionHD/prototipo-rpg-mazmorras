# ============================================================
#  combat.gd
#  Pantalla de combate por turnos INTERACTIVA (N enemigos contra TU GRUPO, hasta MAX_ENEMIGOS
#  por bando). Recibe los combatientes reales (los tuyos y los enemigos) desde Game via setup().
#  Si se abre sola (F6), usa combatientes de PRUEBA (tres aliados y tres slimes).
#  Orden de turnos ATB (cada uno llena su barra a ritmo de su velocidad); cuando le toca a uno de
#  los tuyos se pausa y esperas a elegir SU accion; los enemigos actuan solos.
#
#  COMBATE EN GRUPO: bajan contigo hasta PARTY_MAX personas y pelean TODAS. Cada una tiene su
#  barra ATB, su equipo, sus habilidades y sus hechizos, y las controlas tu (ninguna actua sola).
#  La pieza que lo hace posible sin reescribir la pantalla entera es que `_player` dejo de ser
#  "el jugador" para ser EL ALIADO QUE ACTUA AHORA: todo el codigo de acciones, magia,
#  habilidades y objetos sigue leyendo `_player` y opera sobre quien tenga el turno.
#  Lo que era estado global del jugador (defendiendo, conjuro a medias, acciones lentas) es ahora
#  UNO POR ALIADO; se guarda en diccionarios y se lee con las mismas variables de siempre gracias
#  a que son propiedades con get/set (ver mas abajo).
#
#  Las POCIONES ya se pueden apuntar a otro aliado (submenu Objeto -> pocion -> a quien): el que
#  la usa gasta SU turno, pero la cura va a quien elijas. Fuera de alcance por ahora: apuntar un
#  HECHIZO a un aliado; los ataques siguen yendo al enemigo marcado.
#
#  La escena solo trae el esqueleto: TODO lo demas se genera por codigo (convencion del
#  proyecto), incluidos los BLOQUES de combatiente (nombre + estados + barra de vida), que
#  no pueden ser nodos fijos porque su numero depende de cuantos bichos entren.
#
#    Combat (Control)  <- este script
#    └── VBox (VBoxContainer, pantalla completa)
#        ├── _bloques_box (HBox)  <- los N enemigos, EN FILA y con ANCHO_BLOQUE fijo
#        ├── _aliados_box (HBox)  <- los tuyos, en el mismo formato y con el mismo ancho
#        ├── Log (Label)
#        ├── AttackButton (Button)   <- reutilizado como "Continuar" al terminar
#        └── barra de acciones + submenus (magia / habilidades / objetos)
# ============================================================

extends Control

# --- LOS TEMAS de esta pantalla, cada uno en su archivo (ver su cabecera) ---
# Aqui se queda el MOTOR: preparar la pelea (setup), el estado por aliado, el ATB y los turnos
# (_process, _begin_player_turn), las acciones basicas (atacar, defender, huir), cerrar la pelea (_end)
# y los ayudantes que usa todo lo demas (_update_hp, _vivos, _set_log...). Cada tema es un RefCounted
# con esta pantalla en _pantalla, y se llama como <tema>.<funcion>:
#   objetos      pociones y a quien se las das          habilidades  submenu, cargas y resolucion
#   magia        hechizos, recitado y disparo            enemigos     su turno, habilidades y contraataques
#   objetivos    a quien se pega (amenaza, cobertura)    figuras      tarjetas, sprites y poses
#   geo          a quien MAS alcanza (la geometria)
#   altas        quien entra y sale a media pelea        efectos      barras, golpes y chips de estado
#   diagnostico  tecla P y herramientas de dev           montaje      construir la pantalla una vez
#   espejo       la pelea compartida en multi
# Lo que la red o Game llaman por su nombre queda como PUENTE al final de este archivo. Comprobar tras
# tocar: tools/verificar_pantalla.py y la huella del combate (tools/prueba_huella_combate.tscn).
const CombatObjetos = preload("res://scripts/ui/combat_objetos.gd")
const _TArbolGuardado = preload("res://scripts/ui/magia/arbol_guardado.gd")
# RELOJ DE LA PELEA (03/12): tiempo de JUEGO en ms (la suma de los delta). Las esperas de la pelea (impactos, chips, crias,
# el latido del ATB...) van con el y no con Time.get_ticks_msec: jugando es lo mismo, y con --fixed-fps la huella sale exacta.
var reloj_ms: int = 0
var _reloj_s: float = 0.0
var objetos = CombatObjetos.new(self)
const CombatHabilidades = preload("res://scripts/ui/combat_habilidades.gd")
var habilidades = CombatHabilidades.new(self)
const CombatMagia = preload("res://scripts/ui/combat_magia.gd")
var magia = CombatMagia.new(self)
const CombatEnemigos = preload("res://scripts/ui/combat_enemigos.gd")
var enemigos = CombatEnemigos.new(self)
const CombatObjetivos = preload("res://scripts/ui/combat_objetivos.gd")
var objetivos = CombatObjetivos.new(self)
const CombatGeometria = preload("res://scripts/ui/combat_geometria.gd")
var geo = CombatGeometria.new(self)
const CombatFiguras = preload("res://scripts/ui/combat_figuras.gd")
var figuras = CombatFiguras.new(self)
const CombatAltas = preload("res://scripts/ui/combat_altas.gd")
var altas = CombatAltas.new(self)
const CombatEfectos = preload("res://scripts/ui/combat_efectos.gd")
var efectos = CombatEfectos.new(self)
# Las REACCIONES elementales (12/11): congelar, romper, derretir, la sobrecarga, lo que extiende el viento.
const CombatReacciones = preload("res://scripts/ui/combat_reacciones.gd")
var reacciones = CombatReacciones.new(self)
const CombatBasico = preload("res://scripts/ui/combat_basico.gd")
var arbol_basico = CombatBasico.new(self)   # (23/11) el arbol del basico en la pelea
const CombatDiagnostico = preload("res://scripts/ui/combat_diagnostico.gd")
var diagnostico = CombatDiagnostico.new(self)
const CombatMontaje = preload("res://scripts/ui/combat_montaje.gd")
var montaje = CombatMontaje.new(self)
const CombatRegistro = preload("res://scripts/ui/combat_registro.gd")
var registro = CombatRegistro.new(self)
# EL MONTAJE ALTERNATIVO: la misma pelea, puesta en escena sobre el mapa en vez de en dos filas de
# tarjetas. Hereda del de arriba y solo cambia tres funciones (ver su cabecera). Se enchufa en
# _ready cuando la pelea es TACTICA.
const CombatFigurasMapa = preload("res://scripts/ui/combat_figuras_mapa.gd")
var figuras_mapa = CombatFigurasMapa.new(self)
const CombatFichaObjetivo = preload("res://scripts/ui/combat_ficha_objetivo.gd")
var ficha_objetivo = CombatFichaObjetivo.new(self)
# EL TURNO EN EL MAPA: quien anda y cuanto (tu circulo de movimiento, el acercamiento del enemigo y
# el borde que propone huir). Solo lo miran _process y el reparto de turno; no resuelve daño.
const CombatTactico = preload("res://scripts/ui/combat_tactico.gd")
var turno_mapa = CombatTactico.new(self)

# LA PELEA DE ESTA PANTALLA (etapa 3, 22/10): su estado (enemigos, aliados, cola, participantes...). La pone Game al
# montarla; lo que la pantalla y sus piezas piden a Game y a Net.peleas va con ella. Sin poner (una pantalla montada
# suelta, en las pruebas), la de la maquina.
var _pelea: PeleaViva = null
var pelea: PeleaViva:
	get: return _pelea if _pelea != null else Game.pelea
	set(v): _pelea = v

# ¿Esta pelea se juega EN EL MAPA? Lo pone Game antes de setup(). Es lo unico que distingue los dos
# combates, y solo puede mirarlo la GEOMETRIA y la PUESTA EN ESCENA: si acaba dentro de una funcion
# que resuelve daño, la costura esta en el sitio equivocado.
# La arena de la pelea tactica, en CELDAS. La pone quien la calcula (Game.en_pelea._abrir_pelea) y viaja a los
# espejos en el roster: la calcula UNA maquina, nunca cada una la suya.
var arena_celdas: Rect2i = Rect2i()
# Y su FORMA (03/10, en la mazmorra): fila a fila, 1 = arena (ver ArenaCalculo.forma_de_arena). Vacia = el
# rectangulo entero. Viaja con el rectangulo.
var arena_mascara: PackedByteArray = PackedByteArray()
const CombatEspejo = preload("res://scripts/ui/combat_espejo.gd")
var espejo = CombatEspejo.new(self)

const UMBRAL := 100.0          # cuanto llenar la barra para actuar
# EL RETRASO DE LAS HABILIDADES (06/10, decision suya, "para un juego mas tactico"): al elegir una habilidad (menos
# el basico y las preparaciones) se te ECHA ATRAS esta parte de la barra, y la habilidad SALE CUANDO VUELVES A LLEGAR.
# Mientras, los demas se mueven y actuan (salirse de la huella, ponerse delante, aturdirte). Enemigos y aliados igual.
# Las de carga: primero el retraso y, al llegar, empieza la carga de siempre. Los conjuros: UNA vez, al decir la primera
# frase (no al elegirlos: elegir y echarse atras no cuesta nada). Ver Combatant.retrasando.
const RETRASO_HABILIDAD := 0.5
# EL MAS RAPIDO DE LA PELEA llena la barra en este tiempo (a x1), y los demas en proporcion a su
# velocidad. Antes el ritmo era fijo (velocidad x 10) y en los primeros pisos, con todos lentos, una
# barra tardaba casi 4 s: lo pidio el usuario.
const SEGUNDOS_BARRA_MAS_RAPIDO := 1.0
const INICIATIVA_VENTAJA := 50.0  # media barra de ventaja para quien inicia

# Si entras AGOTADO, tus primeras acciones van mas lentas.
const EXHAUSTED_SLOW_ACTIONS := 2   # cuantas acciones afectadas
const EXHAUSTED_RATE := 0.5         # a que ritmo (0.5 = la mitad)


@onready var _log: RichTextLabel = $VBox/Log
# La escena trae un unico boton (AttackButton). Ahora las 4 acciones se crean por
# codigo (barra de acciones, KAN-55) y ESE boton se reutiliza como "Continuar" al
# terminar el combate.
@onready var _continue_button: Button = $VBox/AttackButton

# Fila de los ENEMIGOS: van uno AL LADO DEL OTRO, no apilados.
var _bloques_box: HBoxContainer = null


# --- EL REPARTO DE LA PANTALLA ---------------------------------------------------------------
const MARGEN_UI := 16.0
# El SITIO del sprite dentro de la columna. Solo fija el ALTO: el ancho lo hereda de la columna,
# que lo marca la tarjeta.
#
# Y tiene que ser asi. Con un ancho minimo propio, la columna no podia encoger por debajo de el:
# al tope de cinco enemigos la tarjeta se aprieta a 130 px, el hueco del sprite seguia exigiendo
# 136, y las cinco columnas ya no cabian entre la barra de accion y el registro -- la quinta se
# metia por debajo del panel de la derecha.
const ALTO_ACTOR := 208.0
# EL PRESUPUESTO VERTICAL, que va justo y hay que cuadrarlo a mano. Cada banda se ancla a SU borde
# con una altura fija; si se dejara que la marcara el contenido, un Container anclado por un solo
# lado se queda con altura cero y se va de la pantalla (la banda de abajo desaparecia entera).
#
#   16 + 306 (ellos) + ... 44 de aire ... + 338 (los tuyos) + 16 = 720
#
# Las tarjetas: la enemiga son ~94 px (nombre + una fila de estados + vida) y la tuya ~126, que
# lleva ademas las barras de energia y maná. Si alguna crece, lo que se come es el aire del medio.
const ALTO_TARJETA_ENE := 94.0
const ALTO_TARJETA_ALI := 126.0
const SEP_COLUMNA := 4.0
var _actions_box: Container = null       # rejilla 2x3 de las seis acciones
var _action_buttons: Dictionary = {}   # Action(int) -> Button
var _ability_box: VBoxContainer = null   # submenu de habilidades (KAN-57)
var _objeto_box: VBoxContainer = null    # submenu de objetos/pociones (KAN-57)

# BLOQUES de combatiente. Uno por enemigo (mismo orden e indice que _enemies) y uno por aliado
# (mismo orden e indice que _aliados). Cada bloque es un Dictionary {panel, nombre, chips, hp,
# hp_lbl, vbox} — ver _crear_bloque. Los chips llevan tooltip por estado activo: antes los estados
# iban como texto DENTRO de la etiqueta del nombre, y un Label no se puede señalar por trozos
# (veias "☠x2·3t" sin forma de saber que hacia eso ni cuanto).
var _bloques: Array[Dictionary] = []   # indice = indice en _enemies
var _bloques_aliados: Array[Dictionary] = []   # indice = indice en _aliados

# TODO lo que se mueve y brilla (particulas de estado, tinte, embestidas, numeros de daño).
# Es una capa PASIVA: no decide nada de la pelea, solo pinta lo que le cuentan desde aqui. Ver
# scripts/fx/combat_fx.gd.
var _fx: CombatFX = null

# --- Casteo de hechizos (KAN-56) ---
# Submenu de hechizos (al pulsar Magia) y caja dinamica del recitado/disparo.
var _spell_box: VBoxContainer = null
var _cast_box: VBoxContainer = null

# Linea de ORDEN DE TURNOS (estilo Epic Seven), creada por codigo.
var _timeline: Control = null

# Se emite al cerrar el combate (lo escucha Game para reanudar la mazmorra).
# Los tres primeros arrays van POR ALIADO, en el mismo orden en que llegaron a setup(): la vida,
# el maná (KAN-56) y la energia = stamina de exploracion (KAN-57) con los que sale cada uno.
# 'muertos' = INDICES (en la lista que paso setup()) de los enemigos que han caido, y 'enemy_hp_left'
# la vida que le queda a cada uno, tambien por indice. Van indices y no Combatants para no
# filtrar objetos de combate a Game, que solo necesita saber a que NODO matar o dejar herido.
# OJO: los muertos son la unica fuente de verdad, y NO se deducen de player_won: si huyes tras
# matar a dos de cuatro, esos dos estan muertos igual y tienen que dejar su cadaver.
# 'enemy_estados_left' va tambien por indice: los estados con los que se queda cada superviviente
# (el veneno le sigue corriendo por el mapa, ver Enemy.muerte_bicho._tick_estados_fuera).
# EL RELOJ DE LA BARRA (19/11, el simulador de peleas): lo que ha avanzado la barra en toda la pelea, en "puntos por punto
# de velocidad" (quien tenga velocidad V ha juntado V x esto). No cambia nada del juego: es para medir en CICLOS (1 ciclo
# = lo que tarda alguien con velocidad 5, la base del jugador, en actuar dos veces = 40 de este reloj).
var reloj_barra: float = 0.0

# A quien le llega el turno por la barra (lo escucha el simulador de peleas, tools/simulador_peleas.gd).
signal turno_empieza(c: Combatant)
var _ultimo_turno: Combatant = null   # (20/11) el ultimo que jugo turno (para cerrarlo al dar el siguiente)
signal combat_finished(player_won: bool, hp_left: Array, mp_left: Array,
	energy_left: Array, muertos: Array, enemy_hp_left: Array, duenos: Array,
	enemy_estados_left: Array)

# TU GRUPO. Orden FIJO (el que mando Game: el lider primero y detras los companeros), igual que
# _enemies: es el orden de los bloques y el indice con el que vuelve todo en combat_finished.
# Los KO se quedan en la lista con su bloque apagado; quien se filtra es _gauge y _aliados_vivos().
var _aliados: Array[Combatant] = []
# EL ALIADO QUE ACTUA AHORA. Se llama _player porque ES el jugador desde el punto de vista de
# todas las acciones: cuando eliges Atacar, atacas con el que tiene el turno.
var _player: Combatant
# ENEMIGOS de la pelea (1..MAX_ENEMIGOS). Guarda a los VIVOS Y A LOS MUERTOS, y en orden FIJO:
# ese orden es la numeracion que ve el jugador (bloque nº1 arriba = marcador "1" en la barra de
# accion). Por eso un muerto no se saca de aqui: si la lista se compactara, al caer el nº2 el
# nº3 pasaria a ser el 2 y se te movaria el objetivo bajo el dedo en mitad del combate.
# Quien SI se filtra es _gauge (orden de turnos) y _vivos().
var _enemies: Array[Combatant] = []
var _target_idx: int = 0
# El panel de volumen que abre la ESC (ver _alternar_ajustes). Se monta la primera vez que se pide.
var _ajustes: Control = null

var _hold_c: Combatant = null
var _hold_t: float = 0.0
var _hold_pos: Vector2 = Vector2.ZERO
const HOLD_MOV_MAX := 14.0
var _gauge: Dictionary = {}   # SOLO vivos: al morir uno se le hace erase (sale del orden de turnos)

# Tope de enemigos en una pelea. Lo aplica enemy.gd al reclutar vecinos (MAX_COMBATIENTES);
# aqui sirve de contrato para la UI (bloques y numeracion).
const MAX_ENEMIGOS := 5
# EN EL MAPA NO HAY TOPE (12/10, lo decidio el jefe tras el playtest 11/10: "estos pensaba que estaban dentro, les
# golpee pero entraron mas tarde y malgaste una habilidad"). Lo que esta DENTRO de la zona pelea: con el tope de 5 el
# sexto se quedaba en la cola, de pie dentro de la arena y sin poder recibir golpes. MAX_ENEMIGOS sigue valiendo para
# la pelea de fila y para el escudo de invocaciones del Rey (combat_enemigos._hay_sitio_para_invocar).
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/pantalla/. LO NUEVO VA EN SU TEMA, no aqui.
const _TPasivasGolpe = preload("res://scripts/ui/pantalla/pasivas_golpe.gd")
var pasivas_golpe: _TPasivasGolpe = _TPasivasGolpe.new(self)   # pasivas al golpear
const _TPasivasMult = preload("res://scripts/ui/pantalla/pasivas_mult.gd")
var pasivas_mult: _TPasivasMult = _TPasivasMult.new(self)   # pasivas que multiplican
const _TSubmenus = preload("res://scripts/ui/pantalla/submenus.gd")
var submenus: _TSubmenus = _TSubmenus.new(self)   # submenus
const _TTurnoJugador = preload("res://scripts/ui/pantalla/turno_jugador.gd")
var turno_jugador: _TTurnoJugador = _TTurnoJugador.new(self)   # el turno del jugador
const _TAcciones = preload("res://scripts/ui/pantalla/acciones.gd")
var acciones: _TAcciones = _TAcciones.new(self)   # las acciones
const _TSalidas = preload("res://scripts/ui/pantalla/salidas.gd")
var salidas: _TSalidas = _TSalidas.new(self)   # el grupo en la pelea
const _TMuertes = preload("res://scripts/ui/pantalla/muertes.gd")
var muertes: _TMuertes = _TMuertes.new(self)   # muertes y seguimientos
const _TFinalPelea = preload("res://scripts/ui/pantalla/final_pelea.gd")
const _TEstampida = preload("res://scripts/ui/pantalla/estampida.gd")
var estampida: _TEstampida = _TEstampida.new(self)   # (14/12) el set de runas del Minotauro
var final_pelea: _TFinalPelea = _TFinalPelea.new(self)   # tras la accion y el final
const _TControlGolpe = preload("res://scripts/ui/pantalla/control_golpe.gd")
var control_golpe: _TControlGolpe = _TControlGolpe.new(self)   # control
# <<< FIN DE LOS TEMAS >>>


func tope_enemigos() -> int:
	return 1 << 20
# Tope de ALIADOS en pantalla (hito 5.4-C, peleas compartidas). 4 es el techo real por dos motivos
# que coinciden: el cupo de personajes en sesion ya topa a 4 EN TOTAL (Net.cupo_party), y la fila
# de bloques NO hace wrap -216 px cada uno en un viewport de 1152-, asi que un quinto se saldria.
const MAX_ALIADOS := 4

# --- MODO ESPEJO (hito 5.4-C): peleas COMPARTIDAS -------------------------------------------
# La pelea la EJECUTA una sola maquina (la de quien la abrio). Los demas participantes abren esta
# misma pantalla en modo ESPEJO: no simulan nada -ni ATB, ni dados, ni resolucion- y se limitan a
# pintar las instantaneas que les llegan. Es el mismo principio que remote_enemy con el mundo, pero
# aplicado a una pelea entera, y es lo que permite reusar TODA la interfaz (bloques, barras, log,
# marcador de turnos) sin tocarla.
var _espejo := false

# --- VELOCIDAD DE ESTA PELEA -----------------------------------------------------------------
# 1.0 o 2.0. Manda SIEMPRE el DUEÑO de la pelea: el que la simula. Si te unes a la de un compañero
# que juega a x2, la ves a x2 para ir a su ritmo; cuando el se une a la tuya, la ve a la tuya.
#
# Por eso el espejo NO la elige (su boton va deshabilitado) y la recibe en cada instantanea: si el
# dueño la cambia a mitad de pelea, al otro le cambia sola. Guardarla por tu lado y aplicarla en la
# pelea de otro descuadraria las dos pantallas -- uno veria el turno resuelto y el otro aun
# animando-, que es justo la clase de desincronizacion que cuesta horas de encontrar.
var _vel_pelea: float = 1.0
var ritmo_aliados = preload("res://scripts/ui/pantalla/ritmo_aliados.gd").new()   # (07/12) los ataques de los tuyos, mas despacio
var _boton_vel: Control = null
# Los que se HAN IDO por su propio pie (huida). No se sacan de _aliados -ese array se cruza por
# INDICE con Game._active_player_pjs y combat_finished devuelve por posicion-, se apartan aqui: se
# filtran en _aliados_vivos(), que es el embudo de a quien pegan, quien recibe area, cuando se
# pierde y quien cobra el mana de la victoria.
var _huidos: Dictionary = {}
# COBERTURAS que llegaron por red y todavia son un INDICE, no un puntero (Combatant -> int). Vive
# entre _aplicar_volatil y _reenlazar_coberturas, y se vacia ahi mismo. Solo se llena al rehacer una
# pelea guardada (retomar): en una pelea normal esta siempre vacio.
var _cobertura_pendiente: Dictionary = {}
# Estoy parado esperando la accion de otro (el ATB no corre, ver _process y State.WAITING_PLAYER).
var _esperando_a: int = 0

# TRAZA DEL TRAFICO DE TURNOS: las ultimas TRAZA_MAX cosas que han pasado con las peticiones y las
# respuestas, cada una con su marca de tiempo. No se pinta en pantalla: se vuelca con la tecla P
# (ver _volcado_p) para poder leer DESPUES por que se colgo un turno. Un cuelgue de estos no se
# reproduce a voluntad, asi que la unica forma de cazarlo es que la partida vaya dejando el rastro.
const TRAZA_MAX := 60
var _traza: Array[String] = []
var _t0: float = 0.0   # cuando empezo la pelea, para que los tiempos de la traza sean relativos

func _traza_add(que: String) -> void:
	var t: float = (Time.get_ticks_msec() / 1000.0) - _t0
	_traza.append("[%7.2fs] %s" % [t, que])
	while _traza.size() > TRAZA_MAX:
		_traza.pop_front()


enum State { ADVANCING, WAITING_PLAYER, PAUSED, FINISHED }
var _state: State = State.ADVANCING
var _pause_left: float = 0.0

var _injected: bool = false       # true si Game nos paso los combatientes
var _enemy_initiated: bool = false
# Si acabo HUYENDO (26/10): viaja al espejo en la instantanea final, que el jugador aplica su huida al cerrarlo (Game).
var _acabo_huyendo: bool = false

# --- MODO PRUEBA / medicion de DPS (dev) ---
var _dps_on: bool = false             # el enemigo es un muñeco de pruebas


# ============================================================
#  ESTADO POR ALIADO
#  Defender, el conjuro a medias y las acciones lentas por agotamiento son de CADA UNO: si fueran
#  globales, defender con la guerrera protegeria tambien a la maga, y recitar con una te dejaria
#  el recitado colgado de la otra.
#
#  Se guardan en diccionarios (Combatant -> valor), pero se leen y se escriben con las MISMAS
#  variables de siempre, que son propiedades enganchadas al aliado que tiene el turno. Por eso las
#  ~2700 lineas de acciones, magia y habilidades no se han tocado: siguen diciendo
#  `_cast_spell = x` y cada una escribe en la ficha de quien esta jugando.
#  Cuando hace falta el valor de OTRO (el enemigo pega a quien no tiene el turno), se consulta el
#  diccionario directamente: _defendiendo.get(victima, false).
# ============================================================
var _defendiendo: Dictionary = {}   # Combatant -> bool (dura hasta SU proximo turno)
var _casteos: Dictionary = {}       # Combatant -> {"spell": SpellData, "idx": int}
var _lentas: Dictionary = {}        # Combatant -> acciones lentas que le quedan por agotamiento

# true si elegiste Defender con el que tiene el turno (dura hasta su proxima accion)
var _player_defending: bool:
	get: return bool(_defendiendo.get(_player, false))
	set(v): _defendiendo[_player] = v

# Conjuro EN CURSO del que actua: hechizo elegido + cuantas frases lleva recitadas OK. Persiste
# entre turnos (recita una por turno). null = no esta casteando.
var _cast_spell: SpellData:
	get: return (_casteos[_player]["spell"] as SpellData) if _casteos.has(_player) else null
	set(v):
		if v == null:
			_casteos.erase(_player)
		else:
			_casteos[_player] = {"spell": v, "idx": int(_cast_index)}

var _cast_index: int:
	get: return int(_casteos[_player]["idx"]) if _casteos.has(_player) else 0
	set(v):
		if _casteos.has(_player):
			_casteos[_player]["idx"] = v

# A QUIEN va el conjuro cuando es de los que caen sobre un aliado (Filos, Mantos, Fortaleza).
# Vive en _casteos con el resto del conjuro porque el recitado dura 2-3 turnos y tiene que
# sobrevivirlos (y a guardar la pelea y rehacerla). Si el elegido cae mientras recitas, se cae al que
# lanza: el conjuro no se pierde por eso.
# A QUIEN va una HABILIDAD de las que caen sobre un aliado (Purificar, Égida menor). No puede
# reutilizar _cast_aliado: ese vive dentro de _casteos y solo existe mientras recitas un conjuro,
# asi que para una habilidad su setter no hace nada y el getter siempre devolveria _player.
# Una habilidad se resuelve en el acto, asi que basta con guardarlo hasta que se resuelva.
var _hab_aliado: Combatant = null

# El aliado elegido para la habilidad en curso, o el que la lanza si no hay o ya no esta en pie.
func _hab_objetivo_aliado() -> Combatant:
	if _hab_aliado == null or not _hab_aliado.is_alive() or _huidos.has(_hab_aliado):
		return _player
	return _hab_aliado


var _cast_aliado: Combatant:
	get:
		if not _casteos.has(_player):
			return _player
		var a = _casteos[_player].get("aliado")
		if a == null or not (a as Combatant).is_alive() or _huidos.has(a):
			return _player
		return a
	set(v):
		if _casteos.has(_player):
			_casteos[_player]["aliado"] = v

# LAS PREPARACIONES hechas en ESTE turno (rutas de AbilityData: Cargar, Untar). Con alguna dentro, el turno sigue
# pero solo con el basico, Defender, Pasar/Huir o la otra preparacion. Se vacia al empezar cada turno; al espejo
# se la manda quien lleva la pelea con la peticion de accion (turno_mio).
var _preps_turno: Array = []
var _turnos_extra: Array = []   # (25/12) los que tienen un TURNO EXTRA pendiente (scripts/ui/pantalla/turno_extra.gd)

# ¿Esta preparacion ya se ha hecho este turno?
func prep_hecha(ab: AbilityData) -> bool:
	return _preps_turno.has(String(ab.resource_path))

# ¿Le queda alguna preparacion por hacer este turno? (para dejar abierto el boton de Habilidades)
func _queda_preparacion() -> bool:
	for ab in _player.abilities_combate:
		if ab != null and (ab as AbilityData).es_preparacion() and not prep_hecha(ab):
			return true
	return false

# Acciones lentas que le quedan al que actua (entro agotado -> sus primeras acciones van a medio
# ritmo). Ver EXHAUSTED_SLOW_ACTIONS.
var _slow_actions_left: int:
	get: return int(_lentas.get(_player, 0))
	set(v): _lentas[_player] = v

# El ATAQUE DE CARGA del enemigo (habilidad telegrafiada) ya no vive aqui: es estado POR
# COMBATIENTE (Combatant.charging / charge_left), porque con varios bichos cada uno carga lo
# suyo por su cuenta.


# Lo llama Game ANTES de añadir esta escena al arbol.
# 'enemy_cs' viene ORDENADO: el [0] es el bicho que disparo el combate (el que tocaste o el que
# te emboscó) y detras sus vecinos. Ese orden es la numeracion que vera el jugador.
# 'player_cs' viene con el LIDER el primero y detras los companeros en su orden de equipo. Ese
# orden es el de los bloques y el de los arrays que devuelve combat_finished.
# 'exhausted' es un bool POR ALIADO (el que baje sin fuelle empieza lento; ver _lentas).
# QUIEN DIO EL ULTIMO GOLPE a cada enemigo. Existe por el slayer: un slayer se gana MATANDO, y al
# terminar la pelea (donde se tira el dado) ya no hay forma de saber quien remato a quien. Antes se
# lo llevaba siempre el que iba en cabeza, aunque el bicho lo hubiera matado otro.
var _ultimo_en_golpear: Dictionary = {}   # Combatant -> PersonajeData

# EL SET BOCA DE LAS SIMAS (18/11, la chupasimas): cada golpe FISICO de 'quien' que hace daño le cura una parte (con su
# tope por turno, Combatant.boca_vida). Lo llaman el basico, el seguimiento, las habilidades no magicas y el riposte.
func boca_simas_golpe(quien: Combatant, dmg: float) -> void:
	if quien == null or not _aliados.has(quien):
		return
	var r: float = quien.boca_vida(dmg)
	if r > 0.0:
		_log_extra("🩸 La Boca de las simas le devuelve %s de vida a %s." % [_n(r), quien.nombre])
		_update_hp()
var _en_detona: bool = false   # (30/11) el daño del Detonador no vuelve a detonar


# (30/11, espada corta) DETONADOR (Señalar el hueco; el Detonated/Prey de HSR): al señalado con el nodo, cada ataque que le
# entra (de quien sea, tu incluido) le mete ademas un % del ataque de QUIEN LO SEÑALO, con su defensa. Una vez por turno de
# cada atacante (la Rafaga entera, o el golpe y lo que venga detras en ese turno, cuentan como un ataque).
func _detonar_hueco(objetivo: Combatant, quien: Combatant) -> void:
	if _en_detona or objetivo == null or quien == null or not objetivo.is_alive() or not _enemies.has(objetivo):
		return
	var h = objetivo.get_status(StatusEffects.Id.HUECO_SENALADO)
	if h == null:
		return
	var clave: int = quien.get_instance_id()
	if objetivo._detonado_en.has(clave) and int(objetivo._detonado_en[clave]) == quien.turnos_propios:
		return
	var hubo: bool = false
	for a in h.autores:
		var pct: float = float((a["ex"] as Dictionary).get("detona", 0.0))
		var autor: Combatant = a["c"]
		if pct <= 0.0 or autor == null or not is_instance_valid(autor):
			continue
		hubo = true
		var d: float = StatsMath.damage(autor.atk() * pct, objetivo.def_value())
		_en_detona = true
		objetivo.take_damage(d)
		efectos._fx_golpe(quien, objetivo, d, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.ARBOL_HUECO, 1.0, true)
		_log_extra("💥 el Hueco señalado de %s estalla: +%d" % [_etq(objetivo), roundi(d)])
		pasivas_mult._apuntar_dano(objetivo, d, autor)
		_en_detona = false
		if not objetivo.is_alive():
			break
	if hubo:
		objetivo._detonado_en[clave] = quien.turnos_propios


# LOS DIBUJOS DE LAS CRIAS, YA (09/10, "parece que se laguea un poco"): cargar los de un tipo de slime por primera vez
# (su hoja horneada y miles de recortes, ~11 MB) costaba ~150 ms justo en mitad del Brote. Se cargan al montar la pelea
# los de todo lo que pueden sacar sus enemigos (Brote, Orden real, dividirse), con sus parpados; quedan en la cache
# de SpritesEnemigo.
const T_CRIA := 0.2   # el de Game.en_pelea.dar_cuerpo_a_cria
# Lo precalentado se queda AQUI mientras dure la pelea: si no, la limpieza de hojas sin usar lo soltaria
# (SpriteLienzo.soltar_sin_usar) antes de que salga la primera cria.
var _precalentado: Array = []

func _precalentar_crias() -> void:
	var datos: Array = []
	for e in _enemies:
		for ab in e.habilidades:
			if ab is AbilityData and ab.invoca_cantidad > 0:
				datos.append_array(ab.invoca_pool)
		datos.append_array(e.orden_pool)
		if e.se_divide and e.sprite_res != "":
			datos.append(load(e.sprite_res))
	var hechos: Dictionary = {}
	for d in datos:
		if d is EnemyData and not hechos.has(d):
			hechos[d] = true
			_precalentado.append(SpritesEnemigo.frames_de(d, T_CRIA))
			_precalentado.append(SpritesEnemigo.parpados_de(d, T_CRIA))          # y sus parpados (otras dos hojas)
			_precalentado.append_array(SpritesEnemigo.parpados_extra_de(d, T_CRIA))


# LOS SONIDOS DE LAS HABILIDADES, YA (09/10): era lo unico que aun se cargaba la primera vez que salia cada habilidad
# (medido con --verbose). Los de todas las de los que estan en la pelea, y el de su basico; Sonido los guarda.
func _precalentar_sonidos() -> void:
	if efectos == null:
		return
	for c in _aliados + _enemies:
		if c == null:
			continue
		Sonido._resolver("", efectos._estilo_de_habilidad(null, c))
		for ab in c.habilidades:
			if ab is AbilityData:
				Sonido._resolver(efectos._clave_sfx(ab), efectos._estilo_de_habilidad(ab, c))


func setup(player_cs: Array, enemy_cs: Array, enemy_initiated: bool,
		exhausted: Array = [], player_overload_factor: float = 1.0) -> void:
	# El sobrepeso es POR COMBATIENTE (ver Combatant.overload_factor): estos son los del anfitrion,
	# asi que todos llevan SU factor. Los dobles de otros humanos traen el suyo (unir_aliado_al_combate).
	for c in player_cs:
		c.overload_factor = player_overload_factor
	_aliados.assign(player_cs)
	_ultimo_en_golpear.clear()
	# Dos personajes con el mismo nombre se quedaban indistinguibles (en el log y en los bloques).
	for c in _aliados:
		altas._desambiguar(c)
		_TArbolGuardado.enganchar(self, c)   # (12/12) lo del arbol de su Filo / Manto que trae de la pelea anterior
	_player = _aliados[0] if not _aliados.is_empty() else null
	_enemies.assign(enemy_cs)
	# El escudo del Rey Slime cuenta slimes vivos del roster: cada enemigo necesita ver a los
	# demas. Les paso la MISMA lista (vivos y muertos); is_alive() filtra en el instante del golpe.
	for e in _enemies:
		e.battle_enemies = _enemies
	_precalentar_crias()
	call_deferred("_precalentar_sonidos")   # diferido: los ayudantes (efectos) y 'tactico' ya puestos
	_enemy_initiated = enemy_initiated
	# Las acciones lentas se apuntan YA, una ficha por aliado: quien llego agotado las arrastra.
	for i in _aliados.size():
		if i < exhausted.size() and bool(exhausted[i]):
			_lentas[_aliados[i]] = EXHAUSTED_SLOW_ACTIONS
	_injected = true
	# ¿Es una prueba de muñeco? Basta con que lo sea el primero: la conversion es de la pelea
	# entera (ver Game.en_pelea.volver_muneco), refuerzos incluidos. Ya NO es 1v1 -- en la arena se entra en
	# grupo como en cualquier combate --, asi que con varios el DPS por turno enemigo va repartido
	# entre todos los que peguen (el resumen final lo avisa).
	_dps_on = not _enemies.is_empty() and _enemies[0].es_dummy


# (10/11, tanda 4) ¿LA PROVOCACION le deja soltar esto a 'quien'? 'tocados' = los ENEMIGOS a los que va a dar (la huella, o
# el objetivo de un golpe a uno solo). Si le tiene provocado un florecido, tiene que estar entre ellos ("mientras el
# provocador quede dentro"). Devuelve "" si vale, o la frase de por que no. Curar, apoyar y moverse no pasan por aqui.
func provocado_bloquea(quien: Combatant, tocados: Array) -> String:
	var prov: Combatant = objetivos.provocador_mio(quien) if objetivos != null else null
	if prov == null or tocados.has(prov):
		return ""
	return "Provocado por %s: tiene que quedar dentro" % prov.nombre


# El OBJETIVO de tus acciones: el enemigo que tienes seleccionado. Si el indice apunta a un
# muerto (o a nada), cae al primer vivo, para que una accion nunca se lance al vacio.
func _objetivo() -> Combatant:
	# (10/11, tanda 4) PROVOCADO por tu personaje florecido: tu objetivo es EL, no hay otro.
	var prov: Combatant = objetivos.provocador_mio(_player) if objetivos != null else null
	if prov != null:
		return prov
	# EN LAS SOMBRAS (30/10, la rata sombria): no se le puede elegir. Si no queda otro, el primero vivo igual (para
	# que nada se quede sin objetivo), pero llega() no le alcanza: solo le dan las areas.
	if _target_idx >= 0 and _target_idx < _enemies.size() and _enemies[_target_idx].is_alive() 			and not _enemies[_target_idx].no_elegible():
		return _enemies[_target_idx]
	for e in _enemies:
		if e.is_alive() and not e.no_elegible():
			return e
	for e in _enemies:
		if e.is_alive():
			return e
	return _enemies[0] if not _enemies.is_empty() else null
# Los que siguen en pie. Es la lista que manda en el orden de turnos y en la victoria.
func _vivos() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e in _enemies:
		if e.is_alive():
			out.append(e)
	return out
# ETIQUETA de un combatiente para el LOG: "2. Slime" en los enemigos (el MISMO numero que lleva su
# bloque, ver _crear_bloque) y el nombre pelado en los tuyos. Con tres slimes delante, "Slime usa
# Aplastamiento" no dice cual de los tres: el numero es lo unico que lo ata a la tarjeta que ves.
# El numero es cosa de la UI (es la posicion en _enemies), por eso vive aqui y no en Combatant.
func _etq(c: Combatant) -> String:
	if c == null:
		return "?"
	var i: int = _enemies.find(c)
	return "%d. %s" % [i + 1, c.nombre] if i >= 0 else c.nombre
# Los TUYOS que siguen en pie. Manda en el orden de turnos y en la derrota: se pierde cuando cae
# el ultimo, no cuando cae el que llevabas delante.
func _aliados_vivos() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in _aliados:
		if c.is_alive() and not _huidos.has(c):
			out.append(c)
	return out
# Lo que se multiplica por la velocidad de cada uno para llenar su barra: el mas rapido de los que
# siguen en pie la llena en SEGUNDOS_BARRA_MAS_RAPIDO. Se mira cada fotograma, asi que si cae el mas
# rapido (o entra uno nuevo) el ritmo se reajusta solo.
#
# El mas rapido se mide con la velocidad de REFERENCIA (sin estados, guardia ni imbuicion; ver
# Combatant.spd_referencia): si contara el Ralentizado, frenar al mas rapido no lo frenaria a el,
# aceleraria a todos los demas.
func _escala_barra() -> float:
	var vmax: float = 0.0
	for c in _aliados_vivos():
		vmax = maxf(vmax, c.spd_referencia())
	for e in _vivos():
		vmax = maxf(vmax, e.spd_referencia())
	return UMBRAL / (SEGUNDOS_BARRA_MAS_RAPIDO * maxf(vmax, 0.01))


# Al cerrarse la pantalla, los cuerpos del mapa vuelven a animarse como antes de la pelea (ver
# combat_tactico.montar, que les dio permiso para animarse con el arbol en pausa).
func _exit_tree() -> void:
	Combatant.ve_sombras = false
	turno_mapa.desmontar()


func _ready() -> void:
	ritmo_aliados.montar(self)   # (07/12) los ataques de los tuyos, mas despacio
	# El reloj de la traza (ver _traza_add) arranca AQUI y no en setup(): hay dos caminos de entrada
	# al combate (setup y setup_espejo) y lo que solo se escribe en uno se pierde para el otro.
	_t0 = Time.get_ticks_msec() / 1000.0
	_traza.clear()
	# Forzamos que esta pantalla ocupe toda la ventana, aunque se abra como
	# overlay encima de la mazmorra (si no, sale descentrada/pequeña).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Y que siga ocupandola si la ventana cambia a mitad de pelea (ver _on_viewport_cambia).
	get_viewport().size_changed.connect(_on_viewport_cambia)
	# La foto de un aliado del espejo que llega con la pelea ya montada (ver combat_espejo.repintar_foto).
	Net.fotos.llegada.connect(espejo.montaje_espejo.repintar_foto)

	# ANTES que nada: _crear_bloque le cuelga a cada tarjeta su capa de efectos, asi que el nodo
	# de FX tiene que existir antes de que se monte la primera.
	_fx = CombatFX.new()
	add_child(_fx)
	_fx.tinte_cambiado.connect(figuras._on_tinte_cambiado)
	# EL SPRITE SE MUEVE CON EL CUERPO. CombatFX lleva el reloj y avisa; el dueño de los sprites es
	# esta pantalla, asi que el cambio de animacion se hace aqui.
	# El salto del Oportunista va ANTES que el gesto: aparece a la espalda y el gesto sale ya mirandole.
	_fx.gesto_iniciado.connect(turno_mapa.deslices._on_gesto_salto)
	_fx.gesto_iniciado.connect(turno_mapa.deslices._on_gesto_desliz)   # el paso y el avance del estoque
	_fx.suelo_lanzado.connect(turno_mapa.deslices._on_suelo_lanzado)
	_fx.gesto_iniciado.connect(figuras._on_gesto_iniciado)
	_fx.gesto_terminado.connect(figuras._on_gesto_terminado)
	_fx.golpe_encajado.connect(figuras._on_golpe_encajado)
	# El tiron del Desgarro arrastra al enemigo justo cuando se ve el golpe (ver turno_mapa.tirones.pedir_tiron).
	_fx.golpe_encajado.connect(turno_mapa.impactos._on_golpe_encajado)
	# La sangre del hacha sale sobre el cuerpo que encaja el golpe (ver turno_mapa.impactos._on_impacto).
	_fx.impacto_visto.connect(turno_mapa.impactos._on_impacto)
	# Los golpes de la daga se pintan sobre el cuerpo de verdad (ver turno_mapa.dibujos._on_dibujo_mapa).
	_fx.dibujo_en_mapa.connect(turno_mapa.dibujos._on_dibujo_mapa)
	_fx.numeros_fx.marca_numero = turno_mapa.pasivas_vista.marca_numero
	_fx.numeros_fx.color_numero = turno_mapa.pasivas_vista.color_numero
	# Y quien esquiva se aparta de lado (ver turno_mapa.impactos._on_esquiva).
	_fx.esquiva_vista.connect(turno_mapa.impactos._on_esquiva)
	# El gris del cadaver espera a que se vea el golpe que lo mata (ver _apagar_diferido).
	_fx.apagar_ahora.connect(func(b: Dictionary) -> void:
		altas._apagar_visual(b, bool(b.get("fx_apagar_aliado", false))))

	# LA VELOCIDAD, antes de montar nada: si la pelea es MIA vale la mia; si estoy espejando la de
	# otro, la suya llegara en la primera instantanea (ver aplicar_instantanea).
	_aplicar_velocidad(1.0 if _espejo else Game.velocidad_combate)

	# EN EL MAPA se monta otra puesta en escena. Se cambia AQUI, antes de construir nada y despues de
	# que setup() haya dejado la pelea preparada: de aqui en adelante todo el montaje pasa por el
	# tema que toque sin que el resto de la pantalla sepa cual es.

	montaje._montar_columna()  # el combate pasa a una columna de ancho fijo, centrada

	if not _injected:
		# Combatientes de PRUEBA (para abrir combat.tscn directamente con F6). Se monta EL CASO
		# PEOR: MAX_ALIADOS contra MAX_ENEMIGOS, con velocidades distintas. Al tope es cuando la
		# pantalla aprieta -las tarjetas se encogen, la barra de accion se llena de marcadores-,
		# asi que es el caso que hay que poder mirar de un vistazo.
		var nombres: Array[String] = ["Heroe", "Bibi", "Coco", "Dado"]
		for j in MAX_ALIADOS:
			var pab := Abilities.new()
			pab.fuerza = 120; pab.resistencia = 90; pab.destreza = 60
			pab.agilidad = 110 - j * 20   # velocidades distintas: los turnos se alternan
			pab.magia = 20
			var aliado := Combatant.new(nombres[j], 1, pab, 50, 5, 5, 5)
			aliado.max_energy = 100.0
			aliado.current_energy = 100.0
			# CON ARMA, cada uno la suya. Sin esto pegan a puño limpio, que es MELEE, y MELEE tiene
			# T_VUELO 0 -> no dibuja NADA: la prueba enseñaba los golpes de los bichos pero del lado
			# de aca solo salia el numero, como si los gestos del jugador no existieran.
			aliado.fx_basico = [CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.DAGA_CORTE,
				CombatFX.Estilo.MANDOBLE_TAJO, CombatFX.Estilo.MAZA_GOLPE][j]
			_aliados.append(aliado)
		_player = _aliados[0]
		var colores: Array[Color] = [Color(0.9, 0.3, 0.3), Color(0.4, 0.8, 0.4),
			Color(0.5, 0.5, 0.95), Color(0.9, 0.8, 0.35), Color(0.7, 0.45, 0.9)]
		# Uno de cada de los que ya tienen sprite, para que la prueba enseñe el escenario de verdad
		# y no cinco cuadrados. Los .tres son los de siempre: de ahi salen el aspecto y el nombre.
		var muestras: Array[String] = ["res://scenes/actors/enemy/slime.tres",
			"res://scenes/actors/enemy/rata.tres", "res://scenes/actors/enemy/jabali.tres",
			"res://scenes/actors/enemy/trent.tres", "res://scenes/actors/enemy/slime_veneno.tres"]
		for i in MAX_ENEMIGOS:
			var ed: EnemyData = load(muestras[i]) as EnemyData
			var e: Combatant = null
			if ed != null:
				# EL BICHO DE VERDAD, con su fabrica de siempre: asi sale con SUS habilidades, su
				# elemento y su fx_basico. Construyendolo a mano se quedaba sin nada de eso y pegaba
				# como MELEE, que tiene T_VUELO 0 y por tanto NO DIBUJA: la prueba enseñaba enemigos
				# que golpeaban sin que se viera un solo efecto.
				e = ed.crear_combatant(0.5)
			if e == null:
				var eab := Abilities.new()
				eab.fuerza = 80; eab.resistencia = 70; eab.destreza = 30
				eab.magia = 0
				e = Combatant.new("Slime", 1, eab, 40, 4, 5, 4)
			# Velocidades distintas, para que se vea moverse el orden de turnos.
			e.abilities.agilidad = 40 + i * 20
			e.color_visual = colores[i]
			_enemies.append(e)

	# La barra de TODOS: los tuyos y los de enfrente, en la misma linea de salida. Nadie arranca a
	# cero pelado, sino con un pellizco al azar. No es balance, es LECTURA: sin esto, cuatro bichos
	# identicos avanzan pegados y la barra de accion es un marcador con tres escondidos detras;
	# ademas actuarian siempre en fila india. Con los aliados pasa igual entre ellos.
	_gauge = {}
	for c in _aliados:
		_gauge[c] = randf_range(0.0, INICIATIVA_VENTAJA * 0.25)
	for e in _enemies:
		_gauge[e] = randf_range(0.0, INICIATIVA_VENTAJA * 0.25)
	# Iniciativa: SOLO el bicho que disparo el combate (_enemies[0]) se lleva la media barra.
	# Los vecinos acuden a la pelea, no te han emboscado: darsela a los cuatro serian cuatro
	# acciones enemigas gratis antes de tu primer turno, o sea muerte sin jugar.
	# Y del lado de aca, solo el LIDER (_aliados[0]): es el que ha dado el espadazo, los demas
	# vienen detras.
	if _enemy_initiated:
		if not _enemies.is_empty():
			_gauge[_enemies[0]] = INICIATIVA_VENTAJA
	elif _injected:
		# TODO LO VE (el slime de mil ojos): a el no se le embosca.
		if not _enemies.any(func(x): return (x as Combatant).todo_lo_ve):
			_gauge[_aliados[0]] = INICIATIVA_VENTAJA

	_continue_button.text = "Continuar"
	_continue_button.visible = false
	_continue_button.pressed.connect(acciones._on_continue_pressed)
	montaje._crear_acciones()
	montaje._setup_ui()
	montaje._crear_timeline()
	montaje._crear_boton_velocidad()   # x1 / x2, arriba a la derecha
	diagnostico._crear_estados_dev()  # herramienta de test de estados (KAN-58 Fase 1)
	var primero: Combatant = _enemies[0] if not _enemies.is_empty() else null
	var intro: String
	if _enemy_initiated:
		intro = "¡" + primero.nombre + " te sorprende! Tiene la iniciativa."
	elif _injected:
		intro = "¡Ataque por la espalda! Tienes la iniciativa. 🗡️"
	else:
		intro = "¡Empieza el combate contra " + primero.nombre + "!"
	# Que no te pillen contando bloques: si acuden mas, se dice.
	if _enemies.size() > 1:
		intro += "  ¡Le acompañan %d más! ⚔️" % (_enemies.size() - 1)
	if not _lentas.is_empty():
		var cansados: PackedStringArray = []
		for c in _lentas:
			cansados.append(c.nombre)
		intro += "  (Agotados: %s empiezan más lentos)" % ", ".join(cansados)
	# EL ESPEJO NO LA ESCRIBE (07/11, playtest del .exe: "siempre sale esto dos veces"): la frase de inicio le llega del
	# anfitrion como la primera de su registro, asi que la suya propia salia repetida. Y ademas mentia: setup_espejo
	# pone _injected a true siempre, y al que espejaba le salia "¡Ataque por la espalda!" aunque el bicho le sorprendiera.
	if not _espejo:
		_set_log(intro, "f")

	# Marca de INICIO en consola (para separar combates al montar los Excel). La vida y el mana con los que EMPIEZA cada
	# uno, sobre su maximo (08/10: solo salia el maximo, y en el log parecia que cada pelea empezaba a tope).
	# (09/10) El ESPEJO que entra en una pelea ya empezada trae a los caidos en su hueco (el roster del que la lleva): se
	# marcan, que en el log del hermano parecia una pelea que empezaba contra un Slime venenoso con 0 de vida.
	var quien: String = "enemigo" if _enemy_initiated else "jugador"
	if _espejo:
		quien += " (espejo de una pelea ya empezada)"
	var rivales: PackedStringArray = []
	for e in _enemies:
		rivales.append("%s (Nv.%d) HP %.2f/%.2f%s" % [e.nombre, e.level, e.current_hp, e.max_hp,
			"" if e.is_alive() else " ☠ ya caido"])
	var mios: PackedStringArray = []
	for c in _aliados:
		mios.append("%s HP %.2f/%.2f%s" % [c.nombre, c.current_hp, c.max_hp,
			("" if c.max_mp <= 0.0 else " MP %.2f/%.2f" % [c.current_mp, c.max_mp])])
	print("[combate] ===== INICIO vs %s | %s | iniciativa: %s =====" % [
		" + ".join(rivales), " + ".join(mios), quien])


# La ventana ha cambiado de tamaño.
func _on_viewport_cambia() -> void:
	if not is_inside_tree():
		return
	figuras._ajustar_zoom_sprites()
func _update_hp() -> void:
	# MULTI: repintar es exactamente "ha cambiado algo que se ve", asi que es el sitio natural para
	# mandarles la foto a los espejos. NO se llama desde _process (solo tras cambios de verdad), asi
	# que esto no inunda la red.
	espejo.atb_red._difundir()
	# Un bloque por enemigo. Los muertos se siguen refrescando (su barra a 0): su bloque no
	# desaparece, se queda apagado en su sitio.
	for i in _bloques.size():
		var e: Combatant = _enemies[i]
		var b: Dictionary = _bloques[i]
		# El MAXIMO se refresca en cada vuelta (lo hace _fijar_barra_num). Se fijaba solo al crear el
		# bloque, asi que cualquier cosa que mueva max_hp en vivo (Guardia de carne, que lo duplica)
		# dejaba la barra midiendo contra un tope viejo: el numero decia 130/150 y la barra se
		# pintaba llena como si fuera 75.
		# La barra se DESLIZA hasta la vida nueva (lo mueve CombatFX) y EL NUMERO VIAJA CON ELLA.
		efectos.fijar_vida(b, e)
		TramoEscudo.poner_costra(b["hp"] as ProgressBar, e.current_hp, (b["hp"] as ProgressBar).max_value, e.costra_vista())   # el Tocon ambarino
		# La etiqueta se queda SOLO con el nombre; los estados van en su fila de chips, porque ahi
		# cada uno se puede señalar y explicarse solo. El nivel se cayo de aqui: en una tarjeta que
		# al tope se aprieta a 130 px se comia el sitio del nombre, que es lo unico que hay que
		# poder leer de un vistazo para saber a quien estas apuntando.
		b["nombre"].text = e.nombre
		if e.is_alive():
			efectos._refrescar_chips(e, b, i)

	# Y un bloque por aliado, con SUS tres barras. Los KO se siguen refrescando (barra a 0) igual
	# que los cadaveres de enfrente: su bloque se queda apagado en su sitio, no desaparece.
	# Los NUMEROS van dentro de su barra (vida, energia y mana), no amontonados en la etiqueta del
	# nombre: cada cifra al lado de la barra a la que pertenece.
	for i in _bloques_aliados.size():
		var c: Combatant = _aliados[i]
		var b: Dictionary = _bloques_aliados[i]
		# Los tres maximos en cada refresco, por lo mismo que arriba: son numeros que se mueven en
		# mitad de la pelea y la barra tiene que medir contra el de AHORA.
		efectos.fijar_vida(b, c)
		efectos._fijar_barra_num(b, "en", c.current_energy, c.max_energy, "Energía  %.1f / %.1f")
		efectos._fijar_barra_num(b, "mp", c.current_mp, c.max_mp, "Maná  %.2f / %.2f")
		# La coronita marca a QUIEN LE TOCA: con tres bloques iguales hace falta saber de un
		# vistazo de quien es la accion que estas eligiendo.
		b["nombre"].text = "%s%s" % [("▶ " if c == _player else ""), c.nombre]
		if c.is_alive():
			efectos._refrescar_chips(c, b, -1)
	# EN EL MAPA estas tarjetas no se ven: las de tu grupo son las barras de ARRIBA, del jugador.
	turno_mapa.vista_grupo.refrescar_barras_grupo()
# La tarjeta de un combatiente, sea de los tuyos o de enfrente. Vacia si no tiene (un invitado a
# medio entrar, o alguien que ya no esta en la pelea).
func _bloque_de(c: Combatant) -> Dictionary:
	if c == null:
		return {}
	var i: int = _aliados.find(c)
	if i >= 0 and i < _bloques_aliados.size():
		return _bloques_aliados[i]
	i = _enemies.find(c)
	if i >= 0 and i < _bloques.size():
		return _bloques[i]
	return {}
# Teclas de DESARROLLO DENTRO del combate. El combate corre con el arbol en PAUSA, asi
# que el _input de Game (autoload, pausable) no llega aqui; esta escena es
# PROCESS_MODE_ALWAYS, por eso reproducimos las teclas utiles sobre el combate en curso:
#   H = curacion total (vida/mana/energia al 100%)
#   K = cambiar arma principal   L = cambiar mano secundaria
# Y una que NO es de desarrollo: P = desatascar (ver _desatascar), disponible en partida normal.
func _input(event: InputEvent) -> void:
	if _state == State.FINISHED:
		return
	# EN EL MAPA, apuntando una habilidad: el clic es del suelo (confirmar) y el derecho vuelve.
	if turno_mapa.apuntado.input_apuntando(event):
		get_viewport().set_input_as_handled()
		return
	# Al salir Lanzar, arrastrando la huella del conjuro para recolocarla (turno_mapa.hechizos_mapa.input_recolocar).
	if turno_mapa.hechizos_mapa.input_recolocar(event):
		get_viewport().set_input_as_handled()
		return
	# MANTENER PULSADO sobre un combatiente -> ficha de detalle (solo en tu turno). El contador
	# lo lleva _process; aqui solo se arma, se cancela si el puntero se va, y se suelta al levantar.
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed and figuras._puedo_inspeccionar():
			_hold_c = figuras._combatiente_bajo(mb.position)
			_hold_t = 0.0
			_hold_pos = mb.position
		elif not mb.pressed:
			_hold_c = null
		return
	if event is InputEventMouseMotion:
		if _hold_c != null and (event as InputEventMouseMotion).position.distance_to(_hold_pos) > HOLD_MOV_MAX:
			_hold_c = null
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# ESC = LOS AJUSTES. El menu de pausa no se abre con una pelea delante (ahi no se guarda: ver
	# pause_menu.alternar), y eso dejaba el volumen sin tocar justo donde mas se nota, que es donde
	# suenan los golpes. Asi que aqui se abre el MISMO panel de ajustes, el solo, sin guardar ni
	# salir: es el unico trozo de la pausa que tiene sentido en mitad de un combate.
	if event.is_action_pressed(&"cancelar"):
		_alternar_ajustes()
		get_viewport().set_input_as_handled()
		return
	# Se MARCA COMO CONSUMIDA la que atendemos aqui. Game escucha las suyas en _unhandled_key_input,
	# que corre DESPUES de este _input: sin esto, en multi (donde el arbol no se pausa) una P dentro
	# del combate disparaba ademas el test de spawns de Game, y una H la cura del mundo.
	match (event as InputEventKey).keycode:
		KEY_H:
			diagnostico._dev_heal_full()
		KEY_K:
			diagnostico._dev_swap_weapon(true)
		KEY_L:
			diagnostico._dev_swap_weapon(false)
		KEY_P:
			diagnostico._desatascar()
		_:
			return
	get_viewport().set_input_as_handled()


# Abre o cierra el panel de volumen. Se monta la primera vez que hace falta y se queda: es un
# Control con tres mandos, no cuesta nada tenerlo ahi.
#
# EN SU PROPIA CanvasLayer y por encima de la del combate (100), o saldria por debajo del tablero y
# no se veria. Y con PROCESS_MODE_ALWAYS, como todo lo que tiene que responder con el arbol parado.
func _alternar_ajustes() -> void:
	if _ajustes == null:
		var capa := CanvasLayer.new()
		capa.layer = 110
		capa.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(capa)
		_ajustes = preload("res://scripts/ui/settings_menu.gd").new()
		# EL PANEL NACE VISIBLE (settings_menu no lo esconde en su _ready: de eso se encarga quien
		# lo cuelga). Sin esta linea, la primera ESC lo encontraba ya abierto y lo CERRABA -- o sea
		# que la tecla no hacia nada la primera vez.
		_ajustes.visible = false
		# El mismo velo oscuro que el menu de pausa. El panel es opaco y se leeria igual, pero sin
		# el velo no queda claro que el resto de la pantalla esta esperando.
		var velo := ColorRect.new()
		velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		velo.color = Color(0.0, 0.0, 0.0, 0.65)
		velo.mouse_filter = Control.MOUSE_FILTER_STOP
		_ajustes.add_child(velo)
		_ajustes.move_child(velo, 0)   # por DEBAJO de los mandos, o los tapa
		capa.add_child(_ajustes)
		# Es un MENU: jugando uno solo por la sala, la pelea espera mientras esta abierto (Net.pausa_solo). Se cierre
		# por donde se cierre, o se vaya con la pelea.
		var aj: Control = _ajustes
		aj.visibility_changed.connect(func() -> void: Game.modales.fijar_modal(Game.menus_juego.Modal.SISTEMA, aj, aj.visible))
		aj.tree_exiting.connect(func() -> void: Game.modales.fijar_modal(Game.menus_juego.Modal.SISTEMA, aj, false))
	if _ajustes.visible:
		_ajustes.cerrar()   # es quien escribe en disco lo que hayas movido
	else:
		_ajustes.abrir()


# LOS PLATOS SE GASTAN POR RELOJ, tambien dentro de la pelea. Un plato se vende como "20 minutos" y
# su duracion esta escrita como los turnos que caben en 20 min al ritmo de FUERA (5 s por turno,
# Game.estados_mapa.SEG_POR_TURNO_FUERA). Bajarselos por turno de combate rompia eso por partida doble:
#   - un turno de pelea dura uno o dos segundos, no cinco: la comida se evaporaba;
#   - y cada combatiente tiene los SUYOS, mas o menos seguidos segun su velocidad, asi que dos que
#     comieron a la vez acababan con tiempos MUY distintos (medido en el playtest: a uno le quedaban
#     6 minutos cuando al otro ya se le habia pasado).
# Encima la velocidad de pelea x2 dobla los turnos, o sea que el ajuste del menu te comia la comida.
#
# Aqui va el reloj de VERDAD (delta pelado, sin _vel_pelea): un minuto de pelea gasta un minuto de
# plato, igual que un minuto andando. Ver Combatant.tick_statuses, que ahora se los salta.
var _t_plato: float = 0.0

func _tick_platos(delta: float) -> void:
	_t_plato += delta
	if _t_plato < 1.0:   # (07/12) de segundo en segundo: los platos cuentan segundos (StatusEffects.PLATO_TURNOS)
		return
	_t_plato -= 1.0
	var hubo: bool = false   # (07/12) se repinta solo si alguien lleva un plato (antes, cada 5 s aunque no hubiera ninguno)
	for c in _aliados + _enemies:
		if not c.is_alive():
			continue
		# Sobre una COPIA: retirar_status toca el array de verdad, y recorrer el que se esta
		# modificando se salta entradas.
		for e in c.statuses.duplicate():
			if not e.es_tiempo_real():
				continue
			hubo = true
			e.turns -= 1
			if e.turns > 0:
				continue
			c.retirar_status(e)
			_set_log("A %s se le pasa el efecto de %s." % [_etq(c), str(e.d.get("nombre", "?"))], "s")
	if hubo:
		_update_hp()


# EL RATON SOBRE MIS BARRAS DE ARRIBA ES SUYO (playtest 16/12): viven en la capa del HUD, por debajo de esta pantalla,
# que ocupa la ventana entera y se lo quedaba: la ficha de sus estados no salia.
func _has_point(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(p) and not (figuras_mapa != null and figuras_mapa.sobre_mis_barras(p))


func _process(delta: float) -> void:
	_reloj_s += delta
	reloj_ms = int(_reloj_s * 1000.0)
	# (18/11) ECOLOCALIZACION: en el turno de uno de los tuyos con el set, los de las sombras se ven y se pueden elegir.
	Combatant.ve_sombras = _state == State.WAITING_PLAYER and _player != null and _player.runa_eco
	# ESPEJO: acercar las barras a su objetivo ANTES de pintar, para que la linea de tiempo salga
	# suave y no a escalones de 20 Hz.
	if _espejo:
		espejo.atb_red._interpolar_atb_espejo(delta)
	_update_timeline()  # refleja el orden de turnos siempre
	efectos.tick_capas()   # lo que se ve de las capas y de la vida va con el golpe, no con el boton
	# EN EL MAPA las fichas van pegadas a su cuerpo: hay que recolocarlas cada fotograma. Va aqui
	# arriba, antes del return del espejo, porque en el espejo los cuerpos tambien se mueven.
	figuras_mapa.seguir()
	ficha_objetivo.refrescar()   # la pestaña del apuntado, en la columna derecha
	figuras._tick_hold_detalle(delta)   # el "mantener pulsado" que abre la ficha de detalle
	# Los cadaveres de enfrente que se estan yendo. VA AQUI ARRIBA, antes del return del espejo y de
	# los de PAUSED/ADVANCING: en el espejo tambien se muere gente, y una tarjeta a medio desvanecer
	# durante la pausa de lectura se quedaria congelada a medio alpha.
	altas._avanzar_retiradas(delta)
	efectos.soltar_chips_retenidos()   # los iconos de estado que esperaban a que aterrizara su golpe (tambien en el espejo)
	# ESPEJO (hito 5.4-C): esta pantalla no SIMULA nada, solo pinta la pelea que lleva otra
	# maquina. Ni ATB, ni turnos, ni resolucion: todo eso llega por instantaneas.
	if _espejo:
		# ...salvo ANDAR: en el mapa, mis personajes los muevo yo aunque la pelea la lleve otro (su
		# posicion le llega por el canal del jugador y sellada con mi accion).
		turno_mapa.tick(delta)
		return
	# JUGANDO UNO SOLO POR LA SALA con un menu abierto: la pelea espera, como el resto del mundo (ver Net.pausa_solo).
	# Lo que ya estaba en el aire (una embestida a medias) acaba; el turno siguiente no llega.
	if Net.pausa_solo >= Net.PAUSA_SOLO_TODO:
		return
	_tick_platos(delta)   # los buffs de comida se gastan por RELOJ, no por turnos (ver mas abajo)
	control_golpe._cortar_por_control()   # aturdido o con miedo a media carga: se le corta YA, no en su turno
	espejo.atb_red._difundir_atb(delta)
	espejo.peticiones_red._heartbeat_remoto(delta)   # que un turno de otro no pueda quedarse colgado para siempre
	# EN EL MAPA: el que tiene el turno anda. Si es un enemigo acercandose, el fotograma es suyo (el
	# ATB esta parado y la pausa de lectura no cuenta hasta que actue).
	if turno_mapa.tick(delta):
		return
	# Pausa de lectura tras la accion del enemigo: cuenta atras y reanuda el ATB.
	if _state == State.PAUSED:
		_pause_left -= delta
		if _pause_left <= 0.0:
			_state = State.ADVANCING
		return
	if _state != State.ADVANCING:
		return
	if preload("res://scripts/ui/pantalla/turno_extra.gd").toca(self):   # (25/12) un turno extra: antes de que corra ninguna barra
		return

	# LA BARRA DE ACCION TAMBIEN VA A LA VELOCIDAD ELEGIDA: acelerar la pelea es acelerarla ENTERA,
	# no solo los dibujos. A x2 las barras se llenan al doble y los turnos llegan al doble.
	#
	# Ojo: aqui va _vel_pelea PELADA, sin el RITMO_BASE que llevan los efectos. Lo que se pidio
	# lento son las ANIMACIONES (no daba tiempo a leer el golpe); frenar ademas los turnos haria la
	# pelea mas lenta de JUGAR, que es lo contrario de lo que se busca. La pausa de lectura tampoco
	# se escala aqui: ya sale acortada de arrancar_cola, que devuelve segundos de verdad.
	var datb: float = delta * _vel_pelea
	var escala: float = _escala_barra()
	reloj_barra += datb * escala

	# CADA aliado llena SU barra con SU velocidad: el grupo no actua a la vez, se van alternando
	# segun quien sea mas rapido (por eso meter a alguien agil cambia el ritmo de la pelea).
	# Al CASTEAR (KAN-95) se llena a la velocidad de casteo (la varita del mago hibrido la cambia
	# respecto al arma principal); si no, la velocidad normal. Y quien entro agotado va a medio
	# ritmo sus primeras acciones.
	for c in _aliados_vivos():
		var casteando: bool = _casteos.has(c)
		var rate: float = escala
		# El SOBREPESO es de cada uno (ver Combatant.overload_factor): en multi, el que va cargado va
		# lento EL, no todo el grupo.
		#
		# Y NO frena el RECITADO, por lo mismo que no lo frena la armadura (ver loadout_mods): no
		# hablas mas despacio por ir cargado. Antes se colaba igual, porque el factor multiplicaba el
		# 'rate' de la barra ANTES de mirar si estabas casteando, asi que la exencion de la armadura
		# estaba hecha y la del peso no. Al mago cargado se le frenaba el conjuro sin que nada en la
		# ficha lo dijera (Vel. recitado nunca ha llevado el sobrepeso dentro).
		if not casteando:
			rate *= c.overload_factor
		# El AGOTAMIENTO si frena las dos cosas, y es a proposito: eso no es lo que cargas, es como
		# estas tu. Recitar sin aliento cuesta tanto como blandir sin aliento.
		if int(_lentas.get(c, 0)) > 0:
			rate *= EXHAUSTED_RATE
		var cspeed: float = c.cast_spd() if casteando else c.spd()
		_gauge[c] += cspeed * datb * rate
	pasivas_mult._contar_a_oscuras()
	for e in _vivos():
		if e.es_muro:
			continue   # (14/12) un trozo de muro no juega turnos
		_gauge[e] += e.spd() * datb * escala * (e.rabia_velocidad if e.en_rabia() else 1.0) \
			* (e.mult_rabia_tramos() if e.rabia_tramos_velocidad else 1.0)

	# Actua el que tenga la barra MAS llena por encima del umbral. Se arranca por los TUYOS y se
	# compara con > estricto, asi los empates caen de tu lado (es lo mismo que hacia el
	# "if _gauge[_player] >= _gauge[_enemy]" del 1v1: el desempate no cambia de manos).
	var mejor: Combatant = null
	for c in _aliados_vivos():
		if mejor == null or _gauge[c] > _gauge[mejor]:
			mejor = c
	if mejor == null:
		return   # no queda nadie de los tuyos: el combate ya se esta cerrando
	for e in _vivos():
		if _gauge[e] > _gauge[mejor]:
			mejor = e
	if _gauge[mejor] >= UMBRAL:
		_gauge[mejor] -= UMBRAL
		# (20/11) EL QUE ACABA DE JUGAR cierra su turno (la Paciencia del cazador: se funde en las sombras).
		if _ultimo_turno != null:
			enemigos.rarezas.fin_de_turno(_ultimo_turno)
		_ultimo_turno = mejor
		turno_empieza.emit(mejor)
		if _aliados.has(mejor):
			_player = mejor   # a partir de aqui, "el jugador" es este
			turno_jugador._begin_player_turn()
		else:
			turno_mapa.ia_mapa.turno_enemigo(mejor)   # se acerca a su presa y DESPUES hace su turno de siempre


# ¿Esta habilidad se retrasa? Todas menos las preparaciones (Cargar, Untar: no gastan el turno). Tambien en la pantalla
# de siempre (06/10: "ya solo deberia existir el tactico"; la de fila queda de reserva donde no cabe la arena).
func retrasa(ab: AbilityData) -> bool:
	# (02/12) SIN AVISO (Martillo de guerra): sin la media barra; empieza a cargar al elegirla.
	return ab != null and not ab.es_preparacion() and not ab.sale_directa() and not ab.sin_aviso


# ¿Y este conjuro? Todos (una vez, al decir la primera frase), menos las imbuiciones y los de buff (SpellData.sale_directa).
func retrasa_hechizo(spell: SpellData) -> bool:
	return spell != null and not spell.sale_directa()


# EL RETRASO DE LA MAGIA: tras decir la primera frase, media barra mas hasta la siguiente.
func retrasar_tras_frase(c: Combatant) -> void:
	if c != null and _gauge.has(c):
		_gauge[c] = float(_gauge[c]) - UMBRAL * RETRASO_HABILIDAD
		print("[magia] %s dice la primera frase: la siguiente tarda media barra mas" % c.nombre)


# Le echa atras la barra a 'c': como si acabara de llegar y tuviera que recorrer otra vez RETRASO_HABILIDAD de ella.
# Se suma a lo que le sobro al llegar (el turno ya le resto UMBRAL en _process).
func echar_atras(c: Combatant) -> void:
	if c != null and _gauge.has(c):
		_gauge[c] = maxf(float(_gauge[c]), 0.0) + UMBRAL * (1.0 - RETRASO_HABILIDAD)


# LLEGA LA HABILIDAD RETRASADA del que tiene el turno: si es de carga, empieza a cargar como siempre; si no, sale
# (en el mapa al sitio que apunto al elegirla; sin sitio, se le pide el objetivo a su dueño como al soltar una carga).
# No es un turno nuevo: ni estados ni cooldowns ni andar (eso fue en el turno en que la eligio).
func _llega_retrasada() -> void:
	var ab: AbilityData = _player.charging
	_player.retrasando = false
	# (02/12) SIN ESPERAR (Tajo del verdugo): si es la que llena la racha del mandoble, sale sin cargar.
	if ab.carga_turnos > 0 and not habilidades.ArmasGrandes.sale_sin_cargar(_player, ab):
		habilidades.aliados_hab._empezar_carga_jugador(ab)
		return
	_player.charge_left = 0
	if turno_mapa.ataque_enemigo.tiene_carga(_player):
		turno_mapa.ataque_enemigo.recuperar_carga(_player)
		habilidades.municion_hab._soltar_la_carga()
		return
	habilidades.municion_hab._pedir_soltar_carga(ab)


# Una linea suelta al log sin tocar el mensaje principal de la accion.
func _log_extra(txt: String) -> void:
	print("        [escolta] " + txt)
	_set_log(txt, "x")


# Log-HISTORIAL: cada evento se apila como una frase nueva (antes era una sola linea que se
# sobrescribia y no daba tiempo a leer los DoT / lo que aplicabas). Evita duplicar la misma
# consecutiva.
#
# SIN TOPE: la pelea ENTERA se puede leer, dure lo que dure (decision del usuario del 15/09: hay
# peleas mucho mas largas que 200 frases). Vive lo que la pantalla: al cerrar la pelea se va con ella.
#
# Y POR ESO SE AÑADE, NO SE RECOMPONE. Antes era un Label al que se le hacia "\n".join de todo en
# cada frase; medido con 3000 frases, cada una nueva costaba 70 ms (un tiron por golpe). Con un
# RichTextLabel y add_text cuesta 1,3 ms a esa altura.
#
# En el ESPEJO las frases de la pelea llegan con la instantanea (ver espejo.instantanea_red.aplicar_instantanea) y
# entran por _pintar_linea_log, sin pasar por el filtro de repetidas: ese filtro ya lo paso el
# anfitrion, y aqui se comeria dos golpes iguales seguidos.
var _log_lines: Array[String] = []

# (06/11) 'tipo' dice como va en el registro agrupado (ver combat_registro.gd): "" la de siempre (principal de su
# accion si es la primera), "x" un extra de la accion, "s" un estado del tick, "a" un aviso de ahora ("Turno de X"),
# "f" una frase suelta fuera de cualquier accion (empieza o acaba la pelea).
func _set_log(texto: String, tipo: String = "") -> void:
	if _log_lines.size() > 0 and _log_lines[_log_lines.size() - 1] == texto:
		return
	registro.apuntar(texto, registro.meta_nueva(tipo))


# UN NUMERO DEL REGISTRO (06/11, pase de textos; lo eligio el jefe): coma decimal, hasta 2 decimales y sin los ceros
# que sobran. 5.69 -> "5,69", 4.10 -> "4,1", 3.00 -> "3".
# SIEMPRE con hasta 2 decimales, sea cual sea el ajuste: la frase viaja ESCRITA por la red a los espejos, y cada uno
# la recorta con SU ajuste de decimales al pintarla (Preferencias.en_texto, en combat_registro).
static func _n(x: float) -> String:
	var s: String = "%.2f" % x
	s = s.rstrip("0").rstrip(".")
	if s == "-0":
		s = "0"
	return s.replace(".", ",")


# LOS ESTADOS DE UNA ACCION, EN FRASES (06/11, pase de textos). Las entradas que empiezan por "·" son estados causados
# a quien recibe el golpe y se juntan en "Causa Veneno, Pegajoso ×2"; las demas ya son frases ("Daniel recibe Furia")
# y van cada una con su punto. Los "<quien> recibe <estado>" del mismo estado se juntan: "Daniel, Dasui y Coco reciben Furia".
static func _frase_estados(lista: Array) -> String:
	var causa: Array = []
	var cuenta: Dictionary = {}
	var frases: Array = []
	var reciben: Dictionary = {}   # estado -> [quien, ...] en orden
	for s in lista:
		var t: String = String(s)
		if t.begins_with("·"):
			t = t.substr(1)
			if not cuenta.has(t):
				causa.append(t)
				cuenta[t] = 0
			cuenta[t] = int(cuenta[t]) + 1
		elif t.contains(" recibe "):
			var quien: String = t.get_slice(" recibe ", 0)
			var que: String = t.substr(quien.length() + " recibe ".length())
			if not reciben.has(que):
				reciben[que] = []
				frases.append("\u0001" + que)   # su sitio en el orden; se escribe abajo
			if not (reciben[que] as Array).has(quien):
				(reciben[que] as Array).append(quien)
		elif t != "" and not frases.has(t):
			frases.append(t.substr(0, 1).to_upper() + t.substr(1))
	var out: String = ""
	if not causa.is_empty():
		var nombres: Array = []
		for c in causa:
			nombres.append(c if int(cuenta[c]) == 1 else "%s ×%d" % [c, int(cuenta[c])])
		out += "  Causa %s." % ", ".join(nombres)
	for i in frases.size():
		var f: String = String(frases[i])
		if f.begins_with("\u0001"):
			var que2: String = f.substr(1)
			var q: Array = reciben[que2]
			var lista_q: String = String(q[0]) if q.size() == 1 \
				else ", ".join(q.slice(0, q.size() - 1)) + " y " + String(q[q.size() - 1])
			frases[i] = "%s %s %s" % [lista_q, "recibe" if q.size() == 1 else "reciben", que2]
	for f in frases:
		out += "  %s." % f
	return out


# Una frase que llega del anfitrion (el espejo), CODIFICADA con su grupo (combat_registro.codificar).
func _pintar_linea_log(texto: String) -> void:
	var d: Array = registro.decodificar(texto)
	registro.apuntar(String(d[0]), d[1])


# El registro entero de golpe: al rehacer una pelea guardada, o cuando el espejo pide el log
# completo porque le falta un trozo (ver espejo.instantanea_red.aplicar_log_entero). Frases codificadas.
func _rehacer_log(lineas: Array) -> void:
	registro.rehacer(lineas)


# Log de DESARROLLO (consola): probabilidades reales de esquiva/crit/aturdir de
# CADA ataque, con las stats implicadas, para afinar la curva en cada situacion.
func _debug_ataque(atacante: Combatant, defensor: Combatant, r: Dictionary, bloqueando: bool = false) -> void:
	var outcome: String = "esquivado" if r.evaded else ("CRITICO" if r.crit else "golpe")
	if r.aturde:
		outcome += "+ATURDE"
	if bloqueando and not r.evaded:
		outcome += "+BLOQUEO"
	var mano: String = atacante.current_hand_name()
	var quien: String = atacante.nombre + ("[" + mano + "]" if mano != "" else "")
	# Desglose de la IMBUICION: cuanto del dmg es la porcion elemental y con que multiplicador
	# (x1.5 contra un debil, x0.5 contra un resistente). Sin esto el bonus era invisible.
	var imb: String = ""
	var d_imb: float = float(r.get("dmg_imbue", 0.0))
	if d_imb > 0.0:
		# El daño elemental va DENTRO del dmg, no encima: por eso se resta para sacar el fisico.
		imb = " (%.2f fis + %.2f %s x%.2f)" % [
			maxf(0.0, float(r.damage) - d_imb), d_imb,
			Elementos.nombre(atacante.imbue_elemento), float(r.get("mult_imbue", 1.0))]
	print("[combate] %s(Dex %d) -> %s(Agi %d) | esquiva:%.1f%% crit:%.1f%% aturdir:%.1f%% | ATK:%.2f dmg:%.2f%s | %s" % [
		quien, atacante.abilities.destreza,
		defensor.nombre, defensor.abilities.agilidad,
		r.evade_p * 100.0, r.crit_p * 100.0, r.aturde_p * 100.0,
		atacante.atk(), r.damage, imb, outcome])


# Poder de UN enemigo (suma de sus habilidades) para la dificultad relativa de la excelia.
# El enemigo va por PARAMETRO y no leyendo un campo: con varios a la vez, "el enemigo" no es
# uno solo, y quien entrena la stat es el bicho CONCRETO con el que acabas de medirte (al que
# has pegado, o el que te ha pegado a ti). Sin esto, entrenarias con el reto del que no era.
func _poder_enemigo(c: Combatant) -> float:
	# La cuenta vive en Combatant (poder_como_enemigo) para que la Voluntad, que se entrena dentro del
	# propio Combatant al resistir un estado, mida el reto con la MISMA vara que todo lo demas.
	return 0.0 if c == null else c.poder_como_enemigo()


# Dificultad relativa contra ESTE bicho. Pasa su NIVEL (el tier del contenido, de EnemyData.level)
# ademas de su poder: Game.excelia.reto() lo necesita para saber contra que medirte (tu progreso de este
# nivel si el bicho es de tu nivel o superior, tu acumulado de por vida si es de uno anterior).
# 'pj' = contra QUIEN se mide el reto (null = el lider). Cada aliado tiene su propio poder
# acumulado, asi que el mismo slime es un reto distinto para la veterana que para el novato: al
# que va flojo le entrena mas, que es justo lo que hace que un companero nuevo se ponga al dia.
func _reto(c: Combatant, pj: PersonajeData = null) -> float:
	if c == null:
		return 0.0
	return Game.excelia.reto(_poder_enemigo(c), c.level, pj)


# LA FICHA DEL QUE HACE MAGIA, con la lupa puesta. Los contadores de hechizo/frase son los UNICOS
# que sacan su personaje de `_player` -estado de PANTALLA, que se presta y se devuelve en
# hechizo_de_entrada y en Escolta-, mientras que los que funcionan bien (esquiva, daño) lo sacan del
# combatiente del evento. Ese es el unico sospechoso que queda del tanque con hechizos_exp = 140 sin
# haber llevado un conjuro en su vida.
#
# INSTRUMENTACION TEMPORAL (16/08/2026): escribe en el log a QUIEN se le apunta cada cosa, y si la
# ficha no aparece, todo lo que hace falta para saber por que. Se quita cuando el log conteste.
func _pj_de_magia(c: Combatant, que: String) -> PersonajeData:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	if pj == null:
		var nom: String = c.nombre if c != null else "(nadie)"
		push_warning("[magia] '%s' sin ficha: %s no esta en la pelea de Game" % [que, nom])
		print("[magia] SIN FICHA al %s | combatiente='%s' | espejo=%s | es_aliado=%s | huido=%s | aliados=%d" % [
			que, nom, str(_espejo), str(_aliados.has(c)), str(_huidos.has(c)), _aliados.size()])
	else:
		print("[magia] %s -> se le apunta a %s" % [que, pj.nombre])
	return pj


# Crea la linea de orden de turnos (banda horizontal en la zona media).
# EL ASPECTO de un aliado en el marcador de turnos: su color y su cara, los mismos con los que lo
# llevas por la mazmorra. Sale de su ficha si la tengo; si no la tengo -en el ESPEJO no hay fichas
# locales-, del aspecto que vino en el roster. Sin esto, en el espejo TODOS salian de un gris casi
# blanco (el caso de "prueba F6, sin ficha detras") y no se distinguia a nadie.
func _color_de(c: Combatant) -> Color:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	if pj != null:
		return pj.color
	return c.color_visual


func _material_de(c: Combatant) -> ShaderMaterial:
	# En el espejo tambien: la ficha de escaparate del roster lleva su cara (ver combat_espejo).
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	return Game.caras.material_de(pj) if pj != null else null


func _update_timeline() -> void:
	if _timeline == null:
		return
	var ratios: Dictionary = {}
	for c in _gauge:
		ratios[c] = _gauge[c] / UMBRAL
	_timeline.set_ratios(ratios)
# Deja la pelea corriendo a 'v'. Un solo sitio: lo llaman el arranque, el boton y las instantaneas
# que llegan del dueño, y los tres tienen que tocar exactamente lo mismo.
func _aplicar_velocidad(v: float) -> void:
	_vel_pelea = clampf(v, 0.5, 4.0)
	if _fx != null:
		# Los EFECTOS llevan ademas el ritmo base (mas lentos de lo que dicen sus constantes); la
		# barra de accion no (ver _process). Por eso se multiplican aqui y no en el ATB.
		_fx.escala_tiempo = CombatFX.RITMO_BASE * _vel_pelea * ritmo_aliados.factor
	if _boton_vel != null and is_instance_valid(_boton_vel):
		_boton_vel.queue_redraw()
# Estirar / recoger el registro. Estirado llega hasta donde empiezan los botones, que es todo el
# sitio que hay sin taparlos: leer la pelea entera no puede costarte el turno.
func _alternar_log() -> void:
	montaje._log_abierto = not montaje._log_abierto
	montaje._log_boton.text = "📜 Registro  ▲" if montaje._log_abierto else "📜 Registro  ▼"
	var alto: float = montaje.ALTO_LINEA_LOG * float(montaje.LOG_LINEAS)
	if montaje._log_abierto:
		var tope: float = get_viewport_rect().size.y - montaje._alto_zona_botones() \
			- MARGEN_UI * 3.0 - Tactil.borde.y * 2.0 - 28.0
		alto = maxf(alto, tope)
	montaje._log_scroll.custom_minimum_size.y = alto
	# El alto acaba de cambiar: hay que volver a pegarse al final o se queda mirando a media pelea.
	_log_al_final()
# Pega la vista al ULTIMO renglon. Se llama tras cada linea nueva: lo que acaba de pasar es lo que
# hay que estar viendo. Con un frame de espera porque el ScrollContainer no conoce su alto nuevo
# hasta que el Label se ha vuelto a medir.
func _log_al_final() -> void:
	if montaje._log_scroll == null:
		return
	await get_tree().process_frame
	if not is_instance_valid(montaje._log_scroll):
		return
	montaje._log_scroll.scroll_vertical = int(montaje._log_scroll.get_v_scroll_bar().max_value)
# --- PUENTES a habilidades: lo llaman desde fuera por su nombre (ver combat_habilidades.gd) ---
func soltar_carga(nombre: String, seq: int = 0) -> void:
	habilidades.municion_hab.soltar_carga(nombre, seq)


# --- PUENTES a magia: lo llaman desde fuera por su nombre (ver combat_magia.gd) ---
func aplicar_casteo_entrante(idx_aliado: int, d: Dictionary) -> void:
	magia.apoyo_magia.aplicar_casteo_entrante(idx_aliado, d)

func hechizo_de_entrada(spell: SpellData, idx_enemigo: int, idx_lanzador: int) -> void:
	magia.apoyo_magia.hechizo_de_entrada(spell, idx_enemigo, idx_lanzador)

func lanzar_conjuro(nombre: String, seq: int = 0, reelegir: bool = false, apuntar: String = "") -> void:
	magia.disparo_magia.lanzar_conjuro(nombre, seq, reelegir, apuntar)

func recitar_frase(idx: int, opciones: Array, nombre: String, largo: int, seq: int = 0, apuntar: String = "") -> void:
	magia.canto.recitar_frase(idx, opciones, nombre, largo, seq, apuntar)

func retomar_canto(spell: SpellData, idx_frase: int, idx_lanzador: int) -> void:
	magia.apoyo_magia.retomar_canto(spell, idx_frase, idx_lanzador)


# --- PUENTES a altas: lo llaman desde fuera por su nombre (ver combat_altas.gd) ---
func acabada() -> bool:
	return altas.acabada()

func anadir_aliado(c: Combatant, agotado: bool = false) -> bool:
	return altas.anadir_aliado(c, agotado)

func anadir_enemigo(data: EnemyData, t: float, hp: float = -1.0, estados: Array = [], es_jefe: bool = false, mutante: bool = false, hueco: int = -1, muneco: Dictionary = {}, mutacion: StringName = &"") -> int:
	return altas.anadir_enemigo(data, t, hp, estados, es_jefe, mutante, hueco, muneco, mutacion)

func esperar_refuerzo(si: bool) -> void:
	altas.esperar_refuerzo(si)

func fijar_cola(n: int) -> void:
	altas.fijar_cola(n)

func hueco_huido_de(uid: String) -> int:
	return altas.hueco_huido_de(uid)

func readmitir_aliado(idx: int, c: Combatant, agotado: bool = false) -> bool:
	return altas.readmitir_aliado(idx, c, agotado)


# --- PUENTES a efectos: lo llaman desde fuera por su nombre (ver combat_efectos.gd) ---
func _chips_de(c: Combatant) -> Array:
	return efectos._chips_de(c)



# --- PUENTES a espejo: lo llaman desde fuera por su nombre (ver combat_espejo.gd) ---
func aplicar_accion_remota(accion: Dictionary, emisor: int = 0) -> void:
	espejo.peticiones_red.aplicar_accion_remota(accion, emisor)

func aplicar_atb(paq: PackedByteArray) -> void:
	espejo.atb_red.aplicar_atb(paq)

# Las huellas del mapa (lo que se apunta y lo que se carga): ver turno_mapa.huellas_red.estado_huellas.
func aplicar_huellas(datos: PackedFloat32Array) -> void:
	turno_mapa.huellas_red.aplicar_huellas(datos)

func huella_de_espejo(datos: PackedFloat32Array, emisor: int = 0) -> void:
	turno_mapa.huellas_red.huella_de_espejo(datos, emisor)

func aplicar_impactos(datos: PackedInt32Array) -> void:
	espejo.impactos_red.aplicar_impactos(datos)

func aplicar_instantanea(snap: Dictionary) -> void:
	espejo.instantanea_red.aplicar_instantanea(snap)

# CODIFICADO (con el grupo de cada frase delante): es lo que viaja al espejo. El texto sigue dentro tal cual.
func log_entero() -> Array:
	return registro.entero_codificado()

func aplicar_log_entero(lineas: Array) -> void:
	espejo.instantanea_red.aplicar_log_entero(lineas)

func aplicar_roster(roster: Dictionary) -> void:
	espejo.montaje_espejo.aplicar_roster(roster)

func cerrar_espejo() -> void:
	espejo.cerrar_espejo()

func indice_de_aliado(c: Combatant) -> int:
	return espejo.guardado_espejo.indice_de_aliado(c)

func marcar_dueno(c: Combatant, peer: int) -> void:
	espejo.guardado_espejo.marcar_dueno(c, peer)

func retomar(estado: Dictionary, cs: Array, filas_e: Array, texto := "La pelea sigue donde la dejasteis.") -> void:
	espejo.guardado_espejo.retomar(estado, cs, filas_e, texto)

func estado_para_guardar(base: int = 0) -> Dictionary:
	return espejo.guardado_espejo.estado_para_guardar(base)

func roster_para_espejo() -> Dictionary:
	return espejo.montaje_espejo.roster_para_espejo()

func setup_espejo(roster: Dictionary) -> void:
	espejo.montaje_espejo.setup_espejo(roster)

func turno_mio(idx: int, seq: int = 0, radio: float = 0.0, preps: Array = [], margen: float = 0.0) -> void:
	espejo.guardado_espejo.turno_mio(idx, seq, radio, preps, margen)
