# ============================================================
#  fishing_spot.gd
#  EL CHARCO. Una sala por piso lleva uno (ver DungeonFloor._TEstanqueRecolectables._elegir_estanque) y es el unico sitio
#  donde se pesca. A diferencia de una veta, el charco NO SE AGOTA: los peces vuelven.
#
#  Lo que lo separa de los otros tres oficios es que su minijuego NO TAPA EL MUNDO. Picar una veta
#  abre una pantalla negra y te saca de la mazmorra; pescar te deja plantado en la orilla, viendo
#  el agua, el hilo y al pez resistiendose. Por eso el ciclo vive AQUI, en un nodo del mundo, y la
#  barra de tension (fishing.gd) es solo una capa encima que no esconde nada.
#
#  EL CICLO:
#    LIBRE     no estas pescando. F abre el MENU DE PESCA (hace falta CAÑA equipada: sin ella no hay
#              pesca). Ahi eliges cebo y tiras la caña; el menu es tambien donde el cebo significa
#              algo, porque es el unico sitio del juego donde ponerlo hace efecto.
#    APUNTANDO eliges DONDE cae el corcho: A/D giran la mira (una linea de puntos) y MANTENER
#              ESPACIO llena el medidor de fuerza. Sueltas y sale. La fuerza es DISTANCIA, no
#              punteria: media barra cae a media travesia del charco y la barra llena casi en la
#              orilla de enfrente. El punto SIEMPRE cae dentro del agua — no se recorta a posteriori,
#              es que la mira solo admite angulos cuyo rayo corta la balsa (ver _tramo_de_agua).
#    LANZANDO  el hilo vuela en ARCO desde el personaje hasta el agua (~0.4 s).
#    ESPERA    el corcho flota. Los peces nadan. El PRIMERO que choca con el corcho se engancha.
#    PICANDO   2-4 toques flojos: el corcho tiembla y vuelve. Pulsar aqui ESPANTA al pez.
#    TIRON     temblor fuerte y el corcho SE HUNDE. ESPACIO en esta ventana -> a la lucha.
#    LUCHA     la barra de tension (fishing.gd). El mundo sigue viendose.
#    COBRO     el pez viaja por el hilo hasta tus manos. El aviso de "has conseguido X" sale
#              cuando LLEGA, no cuando se llena la barra: el pez no es tuyo hasta que lo tienes.
#
#  Y ES UN BUCLE: cobrar la pieza, perderla o recoger el sedal NO te echan de la pesca, te devuelven
#  a APUNTANDO con el cebo todavia puesto (ver _volver_a_apuntar). Antes cada pez te soltaba al mundo
#  y repetir la accion que acababas de hacer costaba F + menu + "Tirar la caña": tres pantallas para
#  volver a lo mismo. De la pesca se sale cuando lo pides tu — F o ESC apuntando, ESC directamente
#  con el sedal echado — o cuando el charco se queda seco y ya no hay nada que sacar.
#
#  UN PEZ A LA VEZ: mientras hay uno enganchado, los demas rebotan contra el corcho y siguen
#  nadando. Sin esa regla, con 6 peces dando vueltas en un charco de 4x3 celdas la mordida seria
#  instantanea y continua, y la espera -que es media pesca- desapareceria.
#
#  EL CEBO (Game.cebo_activo) es lo unico que hace que los peces VENGAN: dentro de su radio viran
#  hacia el corcho en vez de deambular. SIN CEBO NO HAY ATRACCION NINGUNA, a proposito — la pesca a
#  pelo es la de siempre y el cebo es lo que compras cuando quieres elegir tu sitio y que el charco
#  acuda. Lo que NO toca el cebo es quien muerde: la mordida sigue siendo por colision (_paso_espera)
#  y el minijuego sigue siendo cosa de la caña. Ver ConsumableData.cebo_radio.
#
#  EL BANCO: el charco NO es una fuente infinita. Guarda hasta 10 peces y solo enseña 4-6 a la vez;
#  cada pieza que te llevas tarda 10 minutos en volver, con su propio contador. Dentro de una visita
#  la reposicion es rapida (4 s) y no te quedas mirando el agua vacia; el freno lo pone el banco, no
#  el temporizador. Ver el bloque de constantes para el porque de los dos relojes.
#
#  MULTIJUGADOR: el charco lo SIMULA el dueño del piso y los demas lo ven en espejo, igual que los
#  bichos. Antes cada maquina corria su propio charco, y eso significaba que dos personas en la misma
#  orilla sacaban veinte peces de un sitio que tiene diez, cada uno viendo un banco distinto.
#
#  El reparto de trabajo:
#    - EL DUEÑO simula: los peces nadan, el banco baja, los sellos de 10 minutos corren y se guardan
#      en SU save. Y decide las mordidas de TODOS, porque una mordida es una colision y las
#      colisiones solo existen donde hay simulacion.
#    - EL ESPEJO no simula nada: recibe la foto del banco (~10 Hz) y coloca sus rectangulos. Cuando
#      echa el sedal, le manda al dueño donde ha caido el corcho y espera a que le diga que ha picado.
#
#  UN PEZ SOLO LO PESCA UNO: el que esta enganchado lleva de QUIEN es. Para los demas rebota como si
#  no estuviera, y en el espejo se pinta mas claro — ves como tu compañero lo esta peleando.
#
#  EL AGUA NO SE PINTA AQUI. La pinta el TileMapLayer del piso, con la MISMA capa "agua" que el
#  riachuelo (ver Decorado._trazar_lago): por eso el charco tiene forma, ondas y orilla, y por eso
#  la junta con el riachuelo no existe en vez de disimularse. Lo que queda aqui es la FORMA como
#  dato (`celdas`, y hay_agua() para preguntarle), la colision, los peces, el hilo y el corcho.
#
#  Y LOS PECES tienen silueta propia por especie (PezSprites): se hornean a todo color y aqui se les
#  pone el tinte del agua con un modulate, asi que la misma hoja vale para el charco y para el libro
#  de pesca. La talla se redondea a un escalon horneado -- nada de `scale`, que rompe la rejilla de
#  pixeles. Todo eso pasa por _crear_sprite_pez, que es el UNICO sitio donde se decide como se ve
#  un pez: el dueño y el espejo de red llaman los dos ahi.
# ============================================================

extends Node2D

enum { LIBRE, APUNTANDO, LANZANDO, ESPERA, PICANDO, TIRON, LUCHA, COBRO }

# --- Lo que le pone DungeonFloor al crearlo ---
var celda: Vector2i = Vector2i.ZERO
var tam_celdas: Vector2i = Vector2i(4, 3)
# LA FORMA DEL AGUA, en celdas absolutas del mapa (la calcula Decorado.forma_lago). El charco dejo
# de ser un rectangulo, asi que esta es la unica fuente de verdad de "¿aqui hay agua?": la MISMA
# rejilla que dibuja las baldosas, y por eso nunca puede haber desacuerdo entre lo que se ve y
# donde se puede pescar.
var celdas: Dictionary = {}
# El corazon del lago: donde el agua es honda y donde un pez cabe seguro. Ahi nacen.
var celdas_hondas: Dictionary = {}
var campo_agua: Image = null   # (08/12) el contorno curvo del agua del piso (agua_forma.gd), si lo hay
const _TAguaForma := preload("res://scripts/world/piso/agua_forma.gd")
var tabla: MaterialTable = null

# --- Peces nadando: [{rect: ColorRect, data, cm, vel: Vector2, largo, alto}] ---
var _peces: Array = []
var _estado: int = LIBRE
var _pez: Dictionary = {}        # el enganchado (vacio si ninguno)
var _t: float = 0.0              # cronometro del estado actual
var _press_was: bool = false
# La F del frame anterior, para recoger el sedal con una pulsacion NUEVA. Arranca en true porque la
# F con la que lanzas sigue apretada en el primer frame: sin esto, echar el sedal y recogerlo serian
# la misma pulsacion y no llegarias a pescar nunca.
var _f_was: bool = true
# La ESC del frame anterior, con la misma trampa que la F. ESC sale de la pesca de un tiron desde
# cualquier punto con el sedal echado; la F hace los dos pasos (recoger -> apuntando -> salir).
var _esc_was: bool = true
# ¿Se ha soltado el ESPACIO desde que estamos apuntando? El medidor no empieza a cargar hasta que si.
# Sin esto, la MISMA pulsacion que espanta a un pez (o que gana la pelea) seguia cargando el tiro
# siguiente y se te escapaba un lanzamiento flojo sin haberlo pedido. Es el patron de "pulsacion
# NUEVA" que ya usan la mineria (mining.gd, estado READY) y la extraccion.
var _espacio_libre: bool = false
var _lbl: Label = null
var _cana: CanaPesca = null

# --- La MIRA del lanzamiento (solo existe mientras APUNTANDO) ---
var _mira: Node2D = null              # contenedor de la linea de puntos, el aro y el medidor
var _ang: float = 0.0                 # hacia donde apunta la caña ahora mismo
var _ang_base: float = 0.0            # de ti al centro del agua: el centro de la apertura
var _fuerza: float = 0.0              # 0..1, lo que lleva cargado el medidor

# --- Numeros del ciclo ---
# CUANTOS peces se VEN nadando a la vez. Es el aforo del agua, no lo que hay: el charco guarda hasta
# STOCK_MAX y solo saca a la superficie hasta el aforo (ver el bloque de EL BANCO).
const PECES_MIN := 4
const PECES_MAX := 6
# Velocidad de crucero de un pez, px/s. El grande no nada mas rapido: nada mas RECTO (gira menos),
# que es lo que lo hace dificil de cruzarte y facil de ver venir.
const VEL_PEZ := 18.0
const VEL_PEZ_VAR := 10.0
# Cada cuanto un pez decide un rumbo nuevo (segundos, se tira entre los dos).
const GIRO_MIN := 1.2
const GIRO_MAX := 3.5
# Escala de la silueta: px de largo por centimetro de pez. Un gobio de 12 cm son ~7 px y un espejo
# abisal de 150 cm son ~90: se distinguen desde la otra punta de la sala, que es el objetivo.
const PX_POR_CM := 0.6
# SUELO del largo. Subio de 6 a 10 al llegar las siluetas: en 7x3 px no hay pez que dibujar --
# cabeza, cola y aleta caen en el mismo pixel y vuelve a salir la mancha que esto venia a quitar.
# Los peces mas chicos se ven un pelin mas grandes de lo que les tocaria por sus centimetros; a
# cambio TODOS tienen forma.
const LARGO_MIN := 10.0
# TECHO del largo, en fraccion del lado corto del charco. Sin el, un espejo abisal de 165 cm sale de
# 99 px y no CABE en un charco de 128x96: se quedaba clavado contra los bordes o asomando fuera.
# Los tamaños siguen distinguiendose (un gobio son 7 px y el trofeo llena media balsa), pero el
# charco manda: nada nada mas grande que el agua en la que nada.
const LARGO_MAX_FRAC := 0.42
# Frames de coleteo por pixel recorrido. A la velocidad de crucero (18 px/s) sale un ciclo completo
# cada 1.4 s, que es un bateo tranquilo; el que se tira a por el cebo bate al doble.
const ALETEO_POR_PX := 0.155

# El vuelo del hilo al lanzar, y lo alto que sube el arco por encima del jugador.
const VUELO := 0.4
const ARCO_ALTO := 46.0

# ============================================================
#  EL LANZAMIENTO: apuntar y cargar
# ============================================================
# Rad/s que gira la mira con A/D, y cuanto puede abrirse a cada lado de la linea que va de ti al
# centro del agua. La apertura no es para que no te salgas —de eso ya se encarga _tramo_de_agua, que
# solo admite angulos que corten la balsa— sino para que no puedas apuntar HACIA ATRAS y quedarte
# mirando a la pared con la caña en la mano.
const GIRO_MIRA := 2.2
const ANGULO_MAX := 1.25
# De 0 a 1 en ~1.1 s. La barra NO rebota al llegar arriba: se queda llena. La fuerza es una eleccion
# de distancia, no una prueba de reflejos — quien quiera el borde de enfrente lo tiene mantiendo, y
# lo que cuesta de verdad es acertar el sitio donde estan los peces.
const CARGA_VEL := 0.9
# Lo que el corcho se queda del borde del agua, en px. Sin este margen la fuerza maxima dejaba el
# corcho pegado a la pared y los peces (que rebotan a medio largo del borde) no llegaban nunca.
const MIRA_MARGEN := 6.0
# Que fraccion del tramo de agua cubre ya la fuerza MINIMA. No es 0: soltar el medidor de inmediato
# tiene que dejar el corcho en el agua, no en la orilla.
const TIRO_MIN := 0.18
# Cuantos puntos dibuja la linea de la mira.
const MIRA_PUNTOS := 14

# Rad/s a los que un pez atraido por el cebo se gira hacia el corcho. Es un VIRAJE, no un iman: el
# pez conserva su velocidad y va nadando hasta alli, asi que uno grande y lento llega despues que un
# gobio. Con un giro instantaneo todos caian encima del corcho a la vez y la espera desaparecia.
#
# El numero NO es libre: un perseguidor que solo puede girar a GIRO_CEBO y nunca frena describe
# circulos alrededor de su presa con un radio de hasta 2*v/GIRO_CEBO. Con 2.6 rad/s y un pez rapido
# (VEL_PEZ + VEL_PEZ_VAR = 28 px/s) eso son 21 px: medido, el pez se quedaba ORBITANDO el corcho a
# 13 px sin llegar a morder nunca. A 4.5 la orbita peor cae a ~12 px, por debajo de EMBESTIDA.
const GIRO_CEBO := 4.5
# Y a partir de aqui el pez ya no vira: SE TIRA al cebo en linea recta. Es lo que remata la escena
# (el ultimo tramo tiene que ser una embestida, no una curva) y lo que garantiza la mordida: sin
# ella, el que orbite un poco mas ancho de la cuenta no la cruza nunca.
const EMBESTIDA := 16.0

# PICOTEO: cada toque flojo dura esto y separa al siguiente. Es el aviso de que hay algo ahi.
const TOQUE_DUR := 0.35
const TOQUE_AMP := 2.0
# TIRON: la ventana base para clavarlo, y lo que la ALARGA cada punto de la caña (tool_mods).
# El mismo numero vive en MenuScaffold._TFilasArmas.VENTANA_TIRON_POR_PUNTO, que es quien lo enseña en la ficha.
const VENTANA_BASE := 1.1
const VENTANA_POR_PUNTO := 0.15
const TIRON_AMP := 7.0
# Lo que tarda el pez en llegar a tus manos por el hilo.
const COBRO_DUR := 0.55
# ============================================================
#  EL BANCO: cuantos peces hay de verdad, y cada cuanto vuelven
# ============================================================
#  Dos numeros distintos, y confundirlos es lo que hacia que la pesca fuese barra libre:
#
#    STOCK   lo que HAY en el charco. Hasta 10. Es el presupuesto de verdad.
#    AFORO   lo que se VE nadando a la vez. Entre 4 y 6. Es solo la superficie.
#
#  Los visibles SALEN del stock: no son peces aparte. Asi una visita da como mucho 10 piezas, se
#  vean 4 o 6 a la vez.
#
#  Los dos relojes:
#    - REPONER (4 s reales): sale uno del banco al agua. RAPIDO a proposito -- dentro de una visita
#      no quiero que estes mirando el agua vacia, quiero que el limite lo ponga el banco.
#    - STOCK_REGEN (10 min de reloj de pared): cada pez PESCADO vuelve al banco, con SU PROPIO
#      contador. Diez minutos despues del ultimo que sacaste, el charco vuelve a estar lleno.
#      Este es el gate de verdad, y usa el reloj de la mazmorra (que corre TAMBIEN en el pueblo,
#      igual que el respawn de las vetas): irte a vender no lo congela.
#
#  El AFORO se vuelve a sortear cada 10 min y NO mata a nadie: si baja de 6 a 4 con cinco nadando,
#  simplemente no repone hasta que queden menos de cuatro. El charco cambia de humor sin que
#  desaparezca nada delante de tus narices.
#
#  Y todo esto se PERSISTE por piso y celda (Game.mapa_visto.persistente_piso -> "charcos"), como los sellos de
#  las vetas agotadas. Sin eso el gate de 10 minutos no valdria nada: bastaria con bajar un piso y
#  subir para encontrarte el charco lleno otra vez.
const STOCK_MAX := 10
# RELOJ DE PARED los dos (Game.reloj_pisos.reloj_mundo), no tiempo_mazmorra. Aqui importaba mas que en ningun
# otro sitio: pescar ES estar quieto abriendo menus, y tiempo_mazmorra se congela con cualquiera de
# ellos, asi que el banco no se reponia justo mientras pescabas. Y el sorteo del aforo va sembrado
# con el TRAMO de reloj para que las dos maquinas vean el mismo humor: con un reloj local eso no
# podia funcionar (cada una lleva el suyo), con el de pared si.
const STOCK_REGEN := 600.0      # segundos de reloj que tarda en volver UN pez pescado
const AFORO_REVISION := 600.0   # cada cuanto el charco vuelve a sortear su aforo

# Lo que tarda en salir al agua el siguiente pez del banco.
const REPONER := 4.0
# Peces que HAY (los que nadan mas los que esperan turno).
var _stock: int = STOCK_MAX
# Cuantos se ven a la vez ahora mismo. Se re-sortea cada AFORO_REVISION.
var _aforo: int = PECES_MIN

# --- MULTIJUGADOR ---
# Cada cuanto el dueño manda la foto del banco. 10 Hz: los peces van despacio y el espejo interpola,
# asi que subirlo solo gastaria red. (Los bichos van a 20 porque persiguen y hay que ver el amago.)
const RED_TICK := 0.1
var _t_red: float = 0.0
# ESPEJO: hacia donde va cada pez segun la ultima foto, para moverlo suave entre paquete y paquete.
var _destinos: Array = []
const SUAVIZADO_RED := 12.0
# DUEÑO: el corcho de cada pescador remoto -> {pos: Vector2 local, activo: bool}. Con esto el dueño
# puede resolver la mordida del otro sin que el otro simule nada.
var _corchos: Dictionary = {}
# El pez que YO tengo enganchado, por indice en _peces. Solo lo usa el espejo: el dueño trabaja con
# el diccionario del pez directamente (_pez).
var _idx_enganchado: int = -1
# ESPEJO: ¿estoy esperando a que el dueño me diga si ha picado algo? Evita mandarle el corcho como
# "nuevo" en cada frame.
var _espero_mordida: bool = false
# ESPEJO: lo ultimo que le dije al dueño sobre mi corcho, para no repetirselo cada frame (ver
# _publicar_mi_corcho). El latido lo reenvia igual de vez en cuando por si se perdio el paquete.
const CORCHO_LATIDO := 0.5


# ¿Simulo YO este charco? En solitario siempre. En multi, solo el dueño del piso.
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/world/pesca/. LO NUEVO VA EN SU TEMA, no aqui.
const _TAguaLago = preload("res://scripts/world/pesca/agua_lago.gd")
var agua_lago: _TAguaLago = _TAguaLago.new(self)   # el agua del lago
const _TPeces = preload("res://scripts/world/pesca/peces.gd")
var peces: _TPeces = _TPeces.new(self)   # los peces
const _TLanzar = preload("res://scripts/world/pesca/lanzar.gd")
var lanzar: _TLanzar = _TLanzar.new(self)   # apuntar y lanzar
const _TLucha = preload("res://scripts/world/pesca/lucha.gd")
var lucha: _TLucha = _TLucha.new(self)   # la lucha y el cobro
const _TDibujoPesca = preload("res://scripts/world/pesca/dibujo_pesca.gd")
var dibujo_pesca: _TDibujoPesca = _TDibujoPesca.new(self)   # el dibujo
const _TPescaRed = preload("res://scripts/world/pesca/pesca_red.gd")
var pesca_red: _TPescaRed = _TPescaRed.new(self)   # la pesca en red
# <<< FIN DE LOS TEMAS >>>


func _soy_dueno() -> bool:
	return Net.pisos.simulo_el_piso_de(self)


func _ready() -> void:
	add_to_group("recolectable")
	# Y ademas en su propio grupo, para el MAPA. En "recolectable" el charco es el raro: no tiene
	# material_data (su pez se sortea en cada captura), y Game.mapa_visto.capturar_mapa filtra justo por eso, asi
	# que el estanque se caia del plano — el unico sitio del piso al que vuelves a proposito y el
	# unico que no salia marcado. Con grupo propio se cartografia como lo que es: un hito, no un nodo.
	add_to_group("estanque")
	# El ciclo tiene que seguir corriendo con el arbol PAUSADO: en solitario, plantarse a pescar
	# empuja un modal (ver interactuar) y eso para el arbol entero. Sin esto, el corcho se
	# congelaria en el aire y no habria pesca que jugar. Misma trampa que los menus (Game.menus_juego.abrir_menu).
	process_mode = Node.PROCESS_MODE_ALWAYS
	agua_lago._crear_aspecto()
	# EL AGUA SE OYE al acercarte. Va colgado del charco y no de una capa global a proposito: es lo
	# que hace que se note DONDE esta sin tener que verlo.
	Ambiente.pegar(self, "charco", -3.0, 340.0)
	# MULTI: Net necesita saber cual es el charco de este piso para encaminarle los paquetes.
	Net.pesca.registrar_charco(self)
	# El ESPEJO no puebla: sus peces llegan en la primera foto del dueño. Poblar aqui crearia peces
	# que no existen para nadie mas y que la primera foto tendria que borrar (parpadeo garantizado).
	if _soy_dueno():
		agua_lago._poblar()


func _exit_tree() -> void:
	Net.pesca.olvidar_charco(self)


# ------------------------------------------------------------
#  ASPECTO
# ------------------------------------------------------------
func tam_px() -> Vector2:
	return Vector2(tam_celdas) * float(DungeonGenerator.CELDA)


# ============================================================
#  LA FORMA DEL AGUA
# ============================================================
# El charco tiene forma, asi que "¿esto esta dentro del agua?" ya no se contesta con un Rect2. Se
# contesta MIRANDO LA CELDA, que es la misma rejilla con la que se pintan las baldosas: lo que se
# ve y lo que se puede pescar no pueden discrepar porque son el mismo dato.
#
# Todo lo de aqui trabaja en PIXELES LOCALES (el origen es el centro del charco). El +0.5 del
# redondeo no es cosmetico: `position = gen.centro_px(celda)`, o sea que el origen local cae en el
# CENTRO de su celda y no en su esquina. Sin ese medio pixel, la rejilla logica sale corrida media
# celda de la que se dibuja.
var _centro_agua: Vector2 = Vector2.ZERO    # centroide del agua, pegado a una celda mojada


func hay_agua(p: Vector2) -> bool:
	# (08/12, el jefe: "los peces nadan por cuadrados, algunos en la piedra") tambien DENTRO DEL CONTORNO que se ve (cueva)
	return celdas.has(agua_lago._celda_de(p)) and (campo_agua == null or _TAguaForma.dentro(campo_agua, position + p))


func hay_hondo(p: Vector2) -> bool:
	return celdas_hondas.has(agua_lago._celda_de(p))


# Cuanto SOBRESALE el charco de su centro. Lo lee player.interaccion._mas_cercano_en_grupo para medir la
# distancia contra el BORDE del agua y no contra su centro: si no, un charco de 4x3 celdas te
# obligaria a meterte dentro para que la F llegase.
var radio_extra: float:
	get: return tam_px().length() * 0.5


# EL TINTE DEL AGUA. La hoja se hornea a todo color y es esto lo que lo apaga: multiplicar conserva
# la silueta entera -- contorno, cola, barbillones -- y a la vez lo vira al azul, asi que sigue
# leyendose "esta sumergido" pero ya tiene forma. Antes el pez ERA el color oscuro, y por eso todos
# se veian igual.
#
# La PROFUNDIDAD sale del nonce y no de una tirada: el espejo la reproduce sin gastar numero del
# stream sembrado, que es lo unico que no se puede tocar sin descuadrarle la especie al invitado.
const TONO_SUMERGIDO := Color(0.42, 0.55, 0.72, 0.88)
# El que esta peleando un compañero se pinta MAS CLARO: se ve que alguien lo tiene en el anzuelo.
const TONO_OCUPADO := Color(0.72, 0.82, 0.95, 0.95)
# Cuanto puede llegar a apagarse un pez por nadar hondo.
const HONDURA_MIN := 0.74


# Por donde prueba a salir un pez que choca: 30 grados a un lado, al otro, 60, ... hasta la media vuelta.
const RUMBOS_DE_ESCAPE := [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]
# Cuanto tiempo deja de hacerle caso al cebo un pez que acaba de chocar con la orilla (s).
const BLOQUEO_CEBO := 0.6


# ------------------------------------------------------------
#  ENTRADA: la F del jugador
# ------------------------------------------------------------
# Lo que dice el boton flotante del HUD al tenerlo a mano (ver player.texto_interaccion).
func texto_interaccion() -> String:
	return "Pescar"


func interactuar() -> void:
	if _estado != LIBRE:
		return
	# Sin CAÑA no se pesca, y punto. Es la unica herramienta sin version "de serie" (ver Game.utiles.cana):
	# picar a mano se puede, pescar sin sedal no.
	if Game.utiles.cana() == null:
		lanzar._decir("Necesitas una caña de pescar. Se forja en la herrería.")
		return
	if _peces.is_empty():
		# Puede ser por dos motivos y conviene distinguirlos: o lo has vaciado (y toca esperar a que
		# el banco se reponga) o simplemente aun no ha salido el siguiente.
		if _stock <= 0:
			lanzar._decir("Has dejado el charco seco. Dale un rato y volverán.")
		else:
			lanzar._decir("El agua está quieta. Espera un momento.")
		return
	# La F ya no lanza: abre el MENU DE PESCA, que es donde eliges cebo y desde donde se tira. El
	# menu vuelve por empezar_apuntado(). Si por lo que sea no esta montado, se apunta directamente:
	# quedarse sin poder pescar por un menu que falta seria peor que no tener cebos.
	var menu: Node = get_tree().get_first_node_in_group("fishing_menu")
	if menu != null and menu.has_method("abrir"):
		menu.abrir(self)
	else:
		empezar_apuntado()


# ------------------------------------------------------------
#  EL CICLO
# ------------------------------------------------------------
# Lo llama el MENU DE PESCA al darle a "Tirar la caña" (o interactuar(), si el menu no esta). A
# partir de aqui mandan A/D y ESPACIO, y el mundo se queda quieto.
func empezar_apuntado() -> void:
	if _estado != LIBRE:
		return
	var jugador = get_tree().get_first_node_in_group("player")
	if jugador == null:
		return
	# El modal BLOQUEA al jugador (player consulta Game.modales.hay_modal para no moverse ni atacar) y en
	# solitario ademas pausa el arbol, que es justo lo que quiero: los bichos se paran mientras
	# peleas con el pez. Ojo: por eso este nodo es PROCESS_MODE_ALWAYS.
	Game.modales.entrar_modal(Game.menus_juego.Modal.RECOLECCION, self)

	# La mira nace mirando de TI al centro del agua, que es el tiro que siempre vale. A/D la abren
	# desde ahi hasta ANGULO_MAX a cada lado.
	# Al CENTRO DEL AGUA y no al origen local (que es el centro del rectangulo): con forma organica
	# ese punto puede caer en una cala seca, y la apertura de la mira se abriria centrada en tierra.
	_ang_base = (_centro_agua - dibujo_pesca._origen_hilo()).angle()
	_ang = _ang_base
	_fuerza = 0.0
	_estado = APUNTANDO
	_t = 0.0
	# Ni la F con la que has abierto el menu ni el click de "Tirar la caña" pueden contar como el
	# ESPACIO de cargar o como la F de cancelar.
	_press_was = Input.is_action_pressed(&"recolectar")
	_f_was = true
	_esc_was = true
	_espacio_libre = false
	_mira.visible = true
	lucha._montar_tactil()
	dibujo_pesca._pintar_mira()


func _process(delta: float) -> void:
	# EL BANCO: lo mueve el dueño y lo copia el espejo. Todo lo de abajo (la caña, el corcho, las
	# teclas) es IGUAL para los dos: cada uno maneja su sedal, lo unico que cambia es quien decide
	# donde estan los peces y quien muerde.
	if _soy_dueno():
		peces._nadar(delta)
		lanzar._reponer(delta)
		pesca_red._caducar_candados()
		pesca_red._mordidas_remotas()
		_t_red += delta
		if _t_red >= RED_TICK:
			_t_red = 0.0
			Net.pesca.difundir_charco(estado_red(), self)
	else:
		pesca_red._interpolar_peces(delta)
	# EL CORCHO SE PUBLICA SIEMPRE, tambien si el piso es mio: es lo que los demas pintan para verme
	# pescar (ver Net.pesca.publicar_corcho). Y los sedales ajenos se repintan siempre, este yo pescando o
	# no: ver a tu compañero con la caña echada desde la orilla es medio motivo de que esto exista.
	pesca_red._publicar_mi_corcho(delta)
	pesca_red._pintar_sedales(delta)
	# QUE HACE EL DEDO depende de la fase, y las fases cambian desde media docena de sitios (lanzar,
	# picar, recoger, volver a la mira tras cobrar un pez). Se refresca aqui, que es el unico punto
	# por el que pasan todas: engancharlo a cada transicion es la clase de lista a la que se le
	# escapa una, y la que se escape deja el dedo apuntando cuando tendria que estar peleando.
	lucha._refrescar_tactil()
	if _estado == LIBRE:
		_cana.visible = false
		return
	dibujo_pesca._pintar_cana()
	# RECOGER EL SEDAL con la misma F con la que lo echaste. Mientras esperas estas dentro de un
	# modal, asi que la F no le llega al jugador y sin esto te quedabas plantado en la orilla para
	# siempre si el pez no picaba (o si te habias equivocado de sitio).
	#
	# Solo hasta el TIRON incluido: a partir de LUCHA manda la barra de tension, que tiene su propio
	# final, y en COBRO el pez ya es tuyo y viene por el hilo. Recoger no espanta a nadie ni gasta
	# stock: no has llegado a sacar nada.
	if _estado in [APUNTANDO, LANZANDO, ESPERA, PICANDO, TIRON]:
		# ESC ES LA PUERTA: sale de la pesca de un tiron desde donde estes, sin pasar por la mira. No
		# choca con el menu de pausa porque ese se planta si Game.modales.hay_modal(), y pescar mantiene un
		# modal RECOLECCION puesto de principio a fin (ver pause_menu._unhandled_input).
		var esc_ahora: bool = Input.is_action_pressed(&"cancelar")
		if esc_ahora and not _esc_was:
			_esc_was = true
			lucha._guardar_cana()
			return
		_esc_was = esc_ahora

		var f_ahora: bool = Input.is_action_pressed(&"interactuar")
		if f_ahora and not _f_was:
			_f_was = true
			lucha._recoger_sedal()
			return
		_f_was = f_ahora
	_t += delta
	match _estado:
		APUNTANDO: lanzar._paso_apuntando(delta)
		LANZANDO: lanzar._paso_lanzando()
		ESPERA: lanzar._paso_espera()
		PICANDO: lanzar._paso_picando()
		TIRON: lanzar._paso_tiron()
		# Mientras luchas, el hilo VIBRA: es lo que hace que la barra de tension de la capa de
		# arriba se lea como algo que esta pasando en el agua y no como un widget suelto.
		LUCHA: dibujo_pesca._pintar_corcho(Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 3.0)))
		COBRO: lucha._paso_cobro(delta)
	_press_was = Input.is_action_pressed(&"recolectar")


# Lo llama Game al terminar el minijuego. 'logrado' = has llenado la barra de tension.
func terminar_lucha(logrado: bool) -> void:
	if _estado != LUCHA:
		return
	if not logrado:
		lucha._escapar("El pez se suelta y se va al fondo.")
		return
	_estado = COBRO
	_t = 0.0


# ------------------------------------------------------------
#  LA CAPA TACTIL de la pesca (solo en el movil)
#  Vive de empezar_apuntado() a _soltar(), o hasta que empieza la lucha (que trae la suya). Lleva
#  la zona de arrastre para apuntar y los DOS botones que resuelven lo que sin teclado no tenia
#  salida: "Recoger" (la F: clava el tiron si ha picado, y si no recoge el sedal) y "Salir" (el ESC).
# ------------------------------------------------------------
const _TOUCH_PAD := preload("res://scripts/ui/touch_pad.gd")


# EL TRAMO DE AGUA que atraviesa un tiro en ese angulo: (t de entrada, t de salida) en px desde la
# punta de la caña. Devuelve (-1, -1) si ese angulo NO corta la balsa.
#
# Era la interseccion rayo-RECTANGULO por slabs. Ahora el agua tiene forma, asi que se recorre el
# rayo a pasos cortos preguntandole a hay_agua(). Sigue siendo la pieza de la que cuelga todo el
# lanzamiento: como el punto se elige DENTRO del tramo, el corcho no puede caer fuera del agua por
# construccion, sin ningun clamp que falsee la mira.
#
# SE DEVUELVE EL PRIMER TRAMO CONTIGUO, no de la primera a la ultima gota de agua del rayo. Es lo
# que hace falta ahora que hay calas: si un tiro roza una lengua de tierra y vuelve a entrar al agua
# por detras, con el tramo entero la barra llena mandaria el corcho al otro lado de la tierra.
const MARCHA_PASO := 3.0
const MARCHA_MAX := 900.0


# ============================================================
#  MULTIJUGADOR
#  El dueño del piso simula el charco entero; los demas lo ven en espejo y le mandan su corcho.
#  Ver la cabecera del archivo para el reparto completo.
# ============================================================

# Color del pez que esta peleando OTRO. Mas claro que el resto: es la señal de "eso ya lo tiene tu
# compañero". No hace falta mas: el charco es pequeño y el contraste con el agua ya canta.
# El sedal de OTRO: mas apagado que el tuyo, para que de un vistazo sepas cual es el tuyo.
const COLOR_HILO_AJENO := Color(0.75, 0.72, 0.60, 0.55)
const CABECEO_VEL := 14.0    # rad/s del corcho ajeno cuando a ese le ha picado
const CABECEO_ALTO := 2.5    # px de sube-y-baja


# ESPEJO: le mando al dueño donde tengo el corcho, y solo mientras de verdad este pescando. Fuera de
# ESPERA no hay nada que pescar (o ya tengo pieza), y mandarlo igual haria que me picase un pez
# mientras peleo con otro.
#
# SOLO CUANDO CAMBIA (mas un latido de seguridad): esto corre en CADA frame del espejo, y el corcho
# no se mueve mientras esperas —solo cabecea, y eso es pintura, no _corcho_base—. Mandarlo 60 veces
# por segundo era un RPC por frame para repetir el mismo Vector2. El latido esta porque el transporte
# es unreliable: si se pierde el unico paquete del cambio, el dueño no sabria que estoy pescando.
#
# TRES MODOS y no un si/no (playtest: "al picar el pez, el que no pesca deja de ver el hilo"). Un solo flag
# queria decir a la vez "puede picarme" y "pintadme el hilo": en cuanto picaba ya no podia picar, se mandaba
# false y el otro borraba el sedal justo cuando empezaba lo bonito (tirar, luchar, cobrar).
#   CORCHO_NADA      no hay sedal en el agua
#   CORCHO_VISIBLE   hay sedal pero ya tengo pieza: se pinta, NO se decide mordida con el
#   CORCHO_PESCANDO  esperando mordida: se pinta y el dueño decide con el
const CORCHO_NADA := 0
const CORCHO_VISIBLE := 1
const CORCHO_PESCANDO := 2


# LA PUERTA UNICA del corcho de otro. Dos cosas distintas y no hay que confundirlas:
#   - PINTARLO lo hace todo el mundo (asi se ve quien esta pescando y donde tiene el corcho).
#   - DECIDIR con el (mordidas) solo el dueño del piso, ahi abajo en corcho_remoto.
# Y el mio no cuenta por ninguna de las dos: ese lo pinta el sedal de siempre y sus mordidas las
# resuelve _paso_espera.
func corcho_de(peer: int, pos: Vector2, modo: int) -> void:
	if peer == Net.mi_peer():
		return
	pesca_red._corcho_visual(peer, pos, modo != CORCHO_NADA)
	corcho_remoto(peer, pos, modo == CORCHO_PESCANDO)


# DUEÑO: llega el corcho de un pescador remoto (o el aviso de que lo ha recogido).
#
# ⚠️ UN CORCHO INACTIVO NO SUELTA SUS PECES, y esto era EL bug de la pesca en multi. La secuencia:
# le reservo el pez y le aviso -> en su maquina entra en PICANDO -> al frame siguiente su corcho ya
# no esta "pescando" (correcto: no puede enganchar un segundo pez mientras pelea con este) y publica
# activo=false -> y aqui se le soltaba el candado del pez que acababa de morder. A partir de ahi el
# pez volvia a nadar en el dueño (por eso no se quedaba quieto en la caña), se lo podia enganchar
# otro a la vez, y al cobrarlo resolver_pez_remoto lo rechazaba por 'de != peer': la pieza no salia
# nunca del agua ni del banco, o sea el "se auto-sustituyen por ellos mismos".
#
# Soltar el candado es cosa de resolver_pez_remoto (acabo la pelea), de soltar_todo_de (se fue o se
# desconecto) y del caducado de abajo (red de seguridad).
func corcho_remoto(peer: int, pos: Vector2, activo: bool) -> void:
	if not _soy_dueno():
		return
	if not activo and not _corchos.has(peer):
		return
	if not _corchos.has(peer):
		_corchos[peer] = {}
	_corchos[peer]["pos"] = pos
	_corchos[peer]["activo"] = activo


# DUEÑO: red de seguridad de los candados. Un pez reservado a alguien que nunca contesta -su juego se
# cerro a mitad de la pelea, o se perdio el aviso- se quedaria bloqueado para siempre: sin nadar,
# sin poder pescarlo nadie y ocupando sitio en el aforo. Es el hermano de la reserva de bichos.
const CANDADO_MAX := 180.0   # segundos de reloj; una pelea con un pez dura unos pocos


# ESPEJO: el dueño me dice que me ha picado el pez 'idx'. A partir de aqui el minijuego es MIO y va
# en local (el picoteo, el tiron y la barra de tension): lo unico que el dueño necesita saber es como
# acaba, y eso se lo digo en Net.pesca.resolver_pesca.
#
# Llega el NONCE del pez, no su indice: el indice del dueño y el mio no tienen por que coincidir (una
# fila que no se pudo reconstruir en aplicar_red desalinea el array entero), y el nonce es la
# identidad del animal en las dos maquinas.
func me_ha_picado(nonce: int) -> void:
	if _soy_dueno() or _estado != ESPERA:
		return
	var idx: int = pesca_red._idx_por_nonce(nonce)
	if idx < 0:
		return
	_idx_enganchado = idx
	_espero_mordida = false
	lanzar._morder(_peces[idx])


# DUEÑO: un pescador remoto ha terminado con su pez. Es el unico sitio donde el banco baja por culpa
# de otro, y por eso pasa por aqui y no por _quitar_pez: el que cobra es EL, con su charco espejado;
# aqui solo se apunta el resultado en el banco de verdad.
# Cruza por NONCE (ver _quitar_pez): por indice llegaba apuntando a otro pez en cuanto el array del
# dueño hubiera cambiado entre la foto y la respuesta, y el cobro se perdia sin decir nada.
func resolver_pez_remoto(peer: int, nonce: int, cobrado: bool) -> void:
	if not _soy_dueno():
		return
	var idx: int = pesca_red._idx_por_nonce(nonce)
	if idx < 0:
		pesca_red._soltar_peces_de(peer)   # ese pez ya no esta: al menos que no se quede ningun candado suyo
		return
	var p: Dictionary = _peces[idx]
	if int(p.get("de", 0)) != peer:
		return   # no era suyo: llega tarde (ya se lo solto la desconexion o el caducado)
	p["de"] = 0
	if not cobrado:
		return
	# Se lo lleva: fuera del agua y fuera del banco, con su sello de diez minutos.
	(p["spr"] as Sprite2D).queue_free()
	_peces.remove_at(idx)
	lucha._cobrar_del_banco()
	lanzar._armar_reposicion()


func soltar_todo_de(peer: int) -> void:
	if not _soy_dueno():
		return
	_corchos.erase(peer)
	pesca_red._soltar_peces_de(peer)


# La FOTO del charco que viaja a los espejos. Un pez son cuatro cosas y ninguna sobra:
#   nonce -> con el, el espejo saca especie y talla del MISMO sorteo determinista que el dueño, asi
#            que no hace falta mandar ni el MaterialData ni los centimetros.
#   pos   -> donde nada (lo unico que cambia en cada foto).
#   ang   -> hacia donde mira, para que el rectangulo no vaya de lado.
#   de    -> quien lo tiene enganchado, 0 = libre. Es lo que el espejo pinta distinto.
func estado_red() -> Array:
	var lista: Array = []
	for p in _peces:
		lista.append([int(p.get("nonce", 0)), p["pos"], (p["vel"] as Vector2).angle(),
			int(p.get("de", 0))])
	return empaquetar_peces(lista, _stock, _aforo)


# EMPAQUETADA (fase 3, 28/10): ~344 B por foto con un diccionario y una lista por pez, y es lo que mas viajaba despues
# de los enemigos (10 fotos por segundo). Ahora un Array de cinco:
#   [stock, aforo, nonces (PackedInt32), x/y/angulo de cada pez seguidos (PackedFloat32), enganchados (PackedInt32:
#    nonce y peer de cada uno, casi siempre vacio)]
# 'filas' = [[nonce, pos, ang, de], ...]; peces_de_red lo deshace en esa misma forma.
static func empaquetar_peces(filas: Array, stock: int = 0, aforo: int = 0) -> Array:
	var n := PackedInt32Array()
	var xya := PackedFloat32Array()
	var de := PackedInt32Array()
	for f in filas:
		n.append(int(f[0]))
		xya.append((f[1] as Vector2).x)
		xya.append((f[1] as Vector2).y)
		xya.append(float(f[2]))
		if int(f[3]) != 0:
			de.append(int(f[0]))
			de.append(int(f[3]))
	return [stock, aforo, n, xya, de]


static func peces_de_red(snap: Array) -> Array:
	if snap.size() < 5:
		return []
	var n: PackedInt32Array = snap[2]
	var xya: PackedFloat32Array = snap[3]
	var de: PackedInt32Array = snap[4]
	var enganchados: Dictionary = {}
	for k in range(0, de.size() - 1, 2):
		enganchados[de[k]] = de[k + 1]
	var filas: Array = []
	for i in mini(n.size(), xya.size() / 3):
		filas.append([n[i], Vector2(xya[i * 3], xya[i * 3 + 1]), xya[i * 3 + 2], int(enganchados.get(n[i], 0))])
	return filas


# Hasta donde se manda la foto (fase 3): mas alla nadie ve los peces. La pantalla a zoom 1 son 1280x720 (media
# diagonal ~735 px); con margen, y medido desde el charco mas lo que mide su agua.
const RED_VISTA := 1000.0

func lo_ve_desde(pos: Vector2) -> bool:
	return se_ve_desde(pos, global_position, tam_px())


# Sin saber donde esta (Vector2.INF) se le manda: mejor una foto de mas que un charco sin peces.
static func se_ve_desde(pos: Vector2, centro: Vector2, tam: Vector2) -> bool:
	return pos == Vector2.INF or pos.distance_to(centro) <= RED_VISTA + tam.length()


# ESPEJO: llega la foto. Se reconcilia POR NONCE y no por indice: si se pierde un paquete y el banco
# ha cambiado, por indice cada pez heredaria los datos del que ocupaba su sitio (una anguila pasaria
# a ser un gobio sin avisar). Con el nonce, cada uno sigue siendo quien es.
func aplicar_red(snap: Array) -> void:
	if _soy_dueno() or snap.size() < 5:
		return   # el dueño no se aplica su propia foto
	_stock = int(snap[0])
	_aforo = int(snap[1])
	var filas: Array = peces_de_red(snap)

	var mios: Dictionary = {}
	for p in _peces:
		mios[int(p.get("nonce", 0))] = p

	var nuevos: Array = []
	var destinos: Array = []
	for f in filas:
		var nonce: int = int(f[0])
		var p: Dictionary = mios.get(nonce, {})
		if p.is_empty():
			p = pesca_red._nacer_pez_espejo(nonce, f[1])
			if p.is_empty():
				continue
		else:
			mios.erase(nonce)
		p["de"] = int(f[3])
		# El enganchado por OTRO se pinta mas claro: es la señal de "eso lo esta peleando tu
		# compañero, no le tires encima". El que engancho YO se queda como esta.
		p["pos"] = f[1]
		(p["spr"] as Sprite2D).modulate = peces._tono_pez(p)
		nuevos.append(p)
		destinos.append([f[1], f[2]])

	# Lo que ya no viene en la foto se ha ido del agua (lo pesco alguien, o se retiro).
	for sobra in mios.values():
		if peces._pez_es(sobra):
			_pez = {}   # me lo han quitado de debajo: suelto la referencia antes de liberarlo
		(sobra["spr"] as Sprite2D).queue_free()
	_peces = nuevos
	_destinos = destinos
	_idx_enganchado = _peces.find(_pez) if not _pez.is_empty() else -1
