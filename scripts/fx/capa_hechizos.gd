# ============================================================
#  capa_hechizos.gd  (class_name CapaHechizos)
#  LO QUE VUELA entre las tarjetas de la pantalla de combate: el rayo que sale disparado, la bola
#  de fuego, las gotas y los rayos de la tormenta cayendo del cielo, la ola que barre la fila y
#  el rombo arcano. Y los arcos de los rebotes, que saltan de una victima a la siguiente.
#
#  Existe porque la embestida de tarjeta (CombatFX) esta bien para un tajo y fatal para un
#  conjuro: un mago no se lanza contra el bicho, se queda quieto y lo que viaja es la magia.
#
#  UN SOLO NODO CON UNA LISTA, no un nodo por proyectil. Un turno de Tormenta son ~32 impactos:
#  con un nodo cada uno serian 32 creados y liberados en dos segundos, y limpiar la pantalla tras
#  un desatasco (la tecla P) seria una caceria de huerfanos. Con una lista es _efectos.clear().
#  Ademas el orden de dibujo pasa a ser el orden de la lista -- o sea, el orden de la cola de
#  impactos -- y no el orden de los hermanos en el arbol, que es mucho mas facil de razonar.
#
#  Las FORMAS son las de scripts/actors/player/proyectil_hechizo.gd, el proyectil que ya vuela por
#  la mazmorra: se copian y no se reutiliza el nodo porque aquel es un Node2D que da por hecho que
#  vive en el mundo (z_index absoluto, y al reventar cuelga la chispa de su padre).
#
#  Dos reglas que parecen detalles y no lo son:
#   - Los puntos A y B se CONGELAN al nacer el efecto. Si se leyeran cada frame, el proyectil
#     temblaria con la sacudida de la tarjeta a la que va, y reventaria si esa tarjeta se libera
#     a mitad de vuelo.
#   - El azar (rehacer el zigzag) va en _process, NUNCA en _draw: _draw puede llamarse cero o
#     varias veces en el mismo frame, y el rayo bailaria de forma distinta cada vez.
# ============================================================

extends Control
class_name CapaHechizos

const ZIGZAG_CADA := 0.04    # cada cuanto se rehace el chisporroteo
# Lo que dura el impacto del SHOCK TERMICO despues de llegar la bola. Es una sola constante y la
# miran los DOS sitios que tienen que decir lo mismo: cuanto vive el efecto (_vida) y sobre que
# ventana se calcula su animacion. Con dos numeros distintos, el efecto se cortaba antes de acabar
# o se quedaba clavado esperando.
const COLETA_SHOCK := 0.34
# LO GORDO que es el Shock termico comparado con un proyectil normal. Sube de 2.6 a 3.4: el
# reventon se veia pequeño para lo que es el hechizo. Lo miran la bola, el anillo de fuego y el
# vapor, asi que crecen los tres a la vez y no se descuadran entre si.
const RADIO_SHOCK := 3.4
# Lo que dura el destello de luz / la voragine despues de llegar, y el Eclipse (que son los dos
# seguidos, asi que necesita casi el doble).
const COLETA_LUZ := 0.30
# LA VORAGINE Y EL ECLIPSE DURAN MUCHO MAS que un destello, y no es capricho: son de los que pintan
# UNA sola animacion para TODOS sus golpes (SpellData.fx_unico). Si la animacion se apaga antes que
# el ultimo golpe, se ven numeros saliendo de un sitio donde ya no hay nada.
# La cura se queda un poco en pantalla: tiene que dar tiempo a ver subir la barra de vida.
const COLETA_CURA := 1.25
const COLETA_SOMBRA := 0.95
const COLETA_ECLIPSE := 1.30
const FUERA := -20.0         # de que altura caen los rayos y las gotas (por encima del techo)

# Cada efecto vivo. Se reciclan los diccionarios: en una tormenta se dan de alta 32 en dos
# segundos y no hace falta que el recolector se entere.
var _efectos: Array[Dictionary] = []
var _pool: Array[Dictionary] = []

# El ritmo al que corren los dibujos. Lo mantiene igualado CombatFX (ver su escala_tiempo).
var escala_tiempo: float = 1.0


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/hechizos/. LO NUEVO VA EN SU TEMA, no aqui.
const _TMagias = preload("res://scripts/fx/hechizos/magias.gd")
var magias: _TMagias   # magias
const _TLuzSombra = preload("res://scripts/fx/hechizos/luz_sombra.gd")
var luz_sombra: _TLuzSombra   # luz y sombra
const _TBichos = preload("res://scripts/fx/hechizos/bichos.gd")
var bichos: _TBichos   # ataques de bichos
const _TMordiscos = preload("res://scripts/fx/hechizos/mordiscos.gd")
var mordiscos: _TMordiscos   # mordiscos y chillidos
const _TBestias = preload("res://scripts/fx/hechizos/bestias.gd")
var bestias: _TBestias   # bestias
const _TCorazas = preload("res://scripts/fx/hechizos/corazas.gd")
var corazas: _TCorazas   # corazas y trucos de bicho
const _TPiezasArma = preload("res://scripts/fx/hechizos/piezas_arma.gd")
var piezas_arma: _TPiezasArma   # piezas de arma
const _TDaga = preload("res://scripts/fx/hechizos/daga.gd")
var daga: _TDaga   # daga
const _TEstoque = preload("res://scripts/fx/hechizos/estoque.gd")
var estoque: _TEstoque   # estoque
const _TEspadas = preload("res://scripts/fx/hechizos/espadas.gd")
var espadas: _TEspadas   # espada corta y larga
const _TEscudos = preload("res://scripts/fx/hechizos/escudos.gd")
var escudos: _TEscudos   # escudos
const _TMandoble = preload("res://scripts/fx/hechizos/mandoble.gd")
var mandoble: _TMandoble   # mandoble
const _TMaza = preload("res://scripts/fx/hechizos/maza.gd")
var maza: _TMaza   # maza
const _THacha = preload("res://scripts/fx/hechizos/hacha.gd")
var hacha: _THacha   # hacha
const _TMartillo = preload("res://scripts/fx/hechizos/martillo.gd")
var martillo: _TMartillo   # martillo
const _TBaston = preload("res://scripts/fx/hechizos/baston.gd")
var baston: _TBaston   # baston
const _TDefensa = preload("res://scripts/fx/hechizos/defensa.gd")
var defensa: _TDefensa   # puños, embestida y apoyos
# <<< FIN DE LOS TEMAS >>>


func _init() -> void:
	defensa = _TDefensa.new(self)
	baston = _TBaston.new(self)
	martillo = _TMartillo.new(self)
	hacha = _THacha.new(self)
	maza = _TMaza.new(self)
	mandoble = _TMandoble.new(self)
	escudos = _TEscudos.new(self)
	espadas = _TEspadas.new(self)
	estoque = _TEstoque.new(self)
	daga = _TDaga.new(self)
	piezas_arma = _TPiezasArma.new(self)
	corazas = _TCorazas.new(self)
	bestias = _TBestias.new(self)
	mordiscos = _TMordiscos.new(self)
	bichos = _TBichos.new(self)
	luz_sombra = _TLuzSombra.new(self)
	magias = _TMagias.new(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false   # un rayo que cae del cielo empieza FUERA de la capa
	# OBLIGATORIO: en solitario el arbol del juego esta pausado durante el combate (en multi no).
	# Sin esto los conjuros se ven jugando con un compañero y se congelan jugando solo.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# Da de alta un efecto. 'a' = de donde sale (la tarjeta del que lanza, o de la victima anterior en
# un rebote), 'b' = donde impacta. 'dur' es el tiempo de vuelo que le ha reservado la cola, para
# que el impacto aterrice justo cuando salen el numero y el temblor.
func alta(estilo: int, a: Vector2, b: Vector2, color: Color, peso: float, dur: float,
		ancho_destino: float, elem: int = 0, golpe: int = 0, escudo: int = -1) -> void:
	var e: Dictionary = _pool.pop_back() if not _pool.is_empty() else {}
	e.clear()
	e["estilo"] = estilo
	e["b"] = b
	e["col"] = color
	e["t"] = 0.0
	e["dur"] = maxf(dur, 0.05)
	e["semilla"] = randf() * TAU
	# El tamaño tambien lleva informacion: el que come el golpe entero recibe una bola mas gorda
	# que el que solo se lleva la salpicadura.
	e["r"] = lerpf(7.0, 16.0, clampf(peso, 0.0, 1.5) / 1.5)
	e["ancho"] = ancho_destino
	e["elem"] = elem
	# QUE GOLPE de la accion es este (0 el primero). Casi ningun gesto lo mira; los que encadenan una
	# figura entre varios golpes, si.
	e["golpe"] = golpe
	# QUE ESCUDO lleva el que pega (ShieldData.Tamano; -1 = ninguno, y entonces se dibuja el mediano
	# por defecto). Lo miran los gestos que pintan una chapa.
	e["escudo"] = escudo
	e["zig"] = PackedVector2Array()
	e["prox"] = 0.0
	e["curva"] = false
	e["gotas"] = []

	match estilo:
		CombatFX.Estilo.CAIDA_RAYO, CombatFX.Estilo.CAIDA_GOTA:
			# Del cielo: el origen es el techo de la pantalla, justo encima del objetivo.
			e["a"] = Vector2(b.x + randf_range(-14.0, 14.0), FUERA)
		CombatFX.Estilo.AURA, CombatFX.Estilo.CAPARAZON, CombatFX.Estilo.MURALLA, \
		CombatFX.Estilo.ESCUDO, CombatFX.Estilo.IMBUIR_FILO, CombatFX.Estilo.EN_GUARDIA, \
		CombatFX.Estilo.VOTO_GUARDIA, CombatFX.Estilo.VOZ_MANDO, CombatFX.Estilo.ACERO_EN_ALTO, \
		CombatFX.Estilo.DESVANECER, \
		CombatFX.Estilo.GRITO_ALIENTO, CombatFX.Estilo.MURO_ALIADOS, \
		CombatFX.Estilo.SED_SANGRE, CombatFX.Estilo.MARTILLO_EN_ALTO, \
		CombatFX.Estilo.FOCO_ARCANO, CombatFX.Estilo.VELO_UMBRIO, \
		CombatFX.Estilo.VIENTO_LIMPIO, \
		CombatFX.Estilo.PROVOCACION_FX, CombatFX.Estilo.GUARDIA_CARNE_FX, \
		CombatFX.Estilo.COBERTURA, \
		CombatFX.Estilo.PURIFICAR, CombatFX.Estilo.EGIDA_MENOR, \
		CombatFX.Estilo.POSTURA_RODELA, CombatFX.Estilo.ESCOLTA_FX, \
		CombatFX.Estilo.MURO_GUARDIAN:
			# No viajan: nacen y mueren sobre la misma tarjeta (el bicho se lo echa ENCIMA, y el
			# picaro se unta el filo).
			e["a"] = b
		CombatFX.Estilo.MORDISCO, CombatFX.Estilo.COLMILLAZO, CombatFX.Estilo.YUGULAR, \
		CombatFX.Estilo.ZARPAZO, CombatFX.Estilo.PLACAJE, CombatFX.Estilo.CORNADA, \
		CombatFX.Estilo.PISOTON, CombatFX.Estilo.GOLPETAZO, \
		CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA, \
		CombatFX.Estilo.PUNALADA, \
		CombatFX.Estilo.ESTOQUE_PUNZADA, CombatFX.Estilo.ESTOCADA_PENETRANTE, \
		CombatFX.Estilo.FINTAS, CombatFX.Estilo.PASO_LIGERO, \
		CombatFX.Estilo.PUNZADA_NERVIO, CombatFX.Estilo.DANZA_ACERO, \
		CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.TAJO_QUEBRANTADOR, \
		CombatFX.Estilo.DOBLE_TAJO, CombatFX.Estilo.CAMBIO_RITMO, \
		CombatFX.Estilo.SENALAR_HUECO, CombatFX.Estilo.CORTE_TENDONES, \
		CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_PESADO, \
		CombatFX.Estilo.TAJO_DESARMANTE, CombatFX.Estilo.GUARDIA_ROTA, \
		CombatFX.Estilo.ESTOCADA_MARCIAL, CombatFX.Estilo.ESCUDAZO, \
		CombatFX.Estilo.MANDOBLE_TAJO, CombatFX.Estilo.TAJO_DEVASTADOR, \
		CombatFX.Estilo.MOLINETE, \
		CombatFX.Estilo.TAJO_VERDUGO, CombatFX.Estilo.SEGAR, \
		CombatFX.Estilo.MAZA_GOLPE, CombatFX.Estilo.GOLPE_DEMOLEDOR, \
		CombatFX.Estilo.ROMPEPIERNAS, CombatFX.Estilo.APLASTAMIENTO, \
		CombatFX.Estilo.CULATAZO, \
		CombatFX.Estilo.HACHA_TAJO, CombatFX.Estilo.HENDEDURA, \
		CombatFX.Estilo.HACHAZO_BRUTAL, CombatFX.Estilo.CARNICERIA, \
		CombatFX.Estilo.DESGARRO, \
		CombatFX.Estilo.MARTILLO_GOLPE, CombatFX.Estilo.GOLPE_SISMICO, \
		CombatFX.Estilo.ONDA_EXPANSIVA, CombatFX.Estilo.ROMPECORAZAS, \
		CombatFX.Estilo.MARTILLO_GUERRA, CombatFX.Estilo.TEMBLOR_SUELO, \
		CombatFX.Estilo.BASTON_GOLPE, CombatFX.Estilo.BASTONAZO, \
		CombatFX.Estilo.SELLO_ARCANO, \
		CombatFX.Estilo.PUNOS_GOLPE, CombatFX.Estilo.EMBESTIDA_ESCUDO, \
		CombatFX.Estilo.MICELIO, \
		CombatFX.Estilo.VENTOSA, CombatFX.Estilo.DRENAR, \
		CombatFX.Estilo.GUADANA, CombatFX.Estilo.ENSARTE:
			# Tampoco viajan, pero por el motivo CONTRARIO al aura: lo que se desplaza es la tarjeta
			# del que muerde (embiste, ver CombatFX), asi que las fauces tienen que estar ya donde
			# van a cerrarse. Si salieran del atacante se veria un par de dientes cruzando la
			# pantalla por su cuenta mientras el bicho llega por detras.
			e["a"] = b
		CombatFX.Estilo.BARRIDO, CombatFX.Estilo.OLA_IGNEA:
			# RECTA, NUNCA EN DIAGONAL. Un frente de agua avanza de una fila a la otra; si sale de la
			# tarjeta del que lanza y va al centro de lo barrido, cuando esos dos no estan alineados
			# la lamina cruza la pantalla torcida y se ve rarisimo -- ademas de que una ola inclinada
			# no "barre" nada. Se le hace nacer JUSTO DEBAJO del destino: conserva la distancia (o
			# sea el tiempo de viaje) y sube derecha.
			e["a"] = Vector2(b.x, a.y)
		CombatFX.Estilo.ARCO:
			e["a"] = a
			# Un rebote puede caer OTRA VEZ en el mismo bicho (pasa siempre en 1v1). Entonces no hay
			# trayecto que dibujar, asi que el arco sale de la tarjeta, da la vuelta por arriba y
			# vuelve a ella. El lado alterna al azar, para que cinco rebotes seguidos sobre el mismo
			# se vean como cinco arcos distintos y se puedan contar.
			if a.distance_to(b) < 4.0:
				e["curva"] = true
				e["ctrl"] = a + Vector2(randf_range(60.0, 90.0) * (1.0 if randf() < 0.5 else -1.0), -70.0)
		_:
			# Si no hay tarjeta de origen (pasa en el espejo cuando el lanzador no esta en el
			# roster que le llego), el conjuro saldria de la esquina de la pantalla. Se le hace
			# nacer por debajo del objetivo, que es de donde viene lo tuyo: tu fila esta abajo.
			e["a"] = a if a != Vector2.ZERO else b + Vector2(0.0, 180.0)

	if estilo == CombatFX.Estilo.CAIDA_GOTA:
		# Un chaparron no es UNA gota: son varias, cada una con su desfase y su desvio.
		var n: int = 3 + (randi() % 3)
		for i in n:
			e["gotas"].append([randf_range(-e["r"] * 2.2, e["r"] * 2.2), randf() * 0.35])

	_efectos.append(e)


# Vacia la pantalla YA. La llama CombatFX.cancelar (o sea, la tecla P y el final de la pelea): sin
# esto se quedarian bolas y rayos pintados en el aire para siempre.
func limpiar() -> void:
	for e in _efectos:
		_pool.append(e)
	_efectos.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _efectos.is_empty():
		return
	# AL MISMO RITMO QUE EL RESTO. Esta capa lleva su propio reloj, asi que si no se escala aqui
	# tambien, al bajar la velocidad las tarjetas se movian despacio pero los conjuros seguian
	# volando igual de rapido, y el impacto dejaba de coincidir con el golpe. Lo pone CombatFX.
	var d: float = delta * escala_tiempo
	var i: int = _efectos.size() - 1
	while i >= 0:
		var e: Dictionary = _efectos[i]
		e["t"] = float(e["t"]) + d
		# El chisporroteo del rayo se rehace AQUI y no en _draw (ver cabecera).
		if _es_rayo(int(e["estilo"])) and float(e["t"]) >= float(e["prox"]):
			e["prox"] = float(e["t"]) + ZIGZAG_CADA
			e["zig"] = magias._nuevo_zigzag(e)
		if float(e["t"]) >= _vida(e):
			_pool.append(e)
			_efectos.remove_at(i)
		i -= 1
	queue_redraw()


# Lo que dura el efecto ENTERO: el vuelo mas la coleta de despues (el reventon, el resplandor del
# rayo apagandose, la salpicadura de la gota).
func _vida(e: Dictionary) -> float:
	var es: int = int(e["estilo"])
	# Los mordiscos casi no tienen vuelo (van con la embestida), asi que TODO lo suyo pasa en la
	# coleta: cerrarse, el rebote de la mandibula y la marca quedandose un instante. Con los 0.12 de
	# siempre la dentellada era un parpadeo y no se llegaba a leer.
	# SHOCK TERMICO: su impacto no es un fogonazo, es una SECUENCIA -- el fuego revienta, se comprime
	# hacia dentro, y despues hierve el vapor. Con la coleta de 0.12 de siempre se cortaba a la
	# mitad: la bola llegaba, se veia medio anillo y desaparecia, o sea que lo que hace especial al
	# hechizo no se llegaba a ver nunca.
	if es == CombatFX.Estilo.SHOCK_TERMICO or es == CombatFX.Estilo.SHOCK_VAPOR:
		return float(e["dur"]) + COLETA_SHOCK
	if es == CombatFX.Estilo.CURACION_LUZ or es == CombatFX.Estilo.CURACION_LUZ_MAYOR:
		return float(e["dur"]) + COLETA_CURA
	if es == CombatFX.Estilo.LUZ_ESTALLIDO:
		return float(e["dur"]) + COLETA_LUZ
	if es == CombatFX.Estilo.SOMBRA_VORAGINE:
		return float(e["dur"]) + COLETA_SOMBRA
	# El Eclipse son los DOS seguidos: si se le da la coleta de uno, el destello final se corta.
	if es == CombatFX.Estilo.ECLIPSE:
		return float(e["dur"]) + COLETA_ECLIPSE
	if es == CombatFX.Estilo.MORDISCO:
		return float(e["dur"]) + 0.30
	if es == CombatFX.Estilo.COLMILLAZO:
		return float(e["dur"]) + 0.38   # fauces mas grandes, cierran mas despacio
	if es == CombatFX.Estilo.YUGULAR:
		return float(e["dur"]) + 0.40   # y ademas tiene que apagarse el destello
	if es == CombatFX.Estilo.CHILLIDO:
		return float(e["dur"]) + 0.34   # lo que tarda el ultimo anillo en salir de la fila
	if es == CombatFX.Estilo.ZARPAZO:
		return float(e["dur"]) + 0.34   # las cuatro garras entran escalonadas, no a la vez
	if es == CombatFX.Estilo.PLACAJE:
		return float(e["dur"]) + 0.32   # chafarse y escurrirse lleva su tiempo
	if es == CombatFX.Estilo.CORNADA:
		return float(e["dur"]) + 0.30
	if es == CombatFX.Estilo.CARGA:
		return float(e["dur"]) + 0.30   # la polvareda del choque se queda un poco
	if es == CombatFX.Estilo.PISOTON:
		return float(e["dur"]) + 0.38   # la grieta abre y la onda tiene que llegar a los lados
	if es == CombatFX.Estilo.GOLPETAZO:
		return float(e["dur"]) + 0.26   # un porrazo es seco: entra y se va
	# Los de ponerse a cubierto AGUANTAN puestos un buen rato: son un buff que dura turnos, y si se
	# cerraran y desaparecieran en tres cuartos de segundo no se leeria que el bicho se ha protegido.
	if es == CombatFX.Estilo.CAPARAZON or es == CombatFX.Estilo.MURALLA \
			or es == CombatFX.Estilo.ESCUDO:
		return float(e["dur"]) + 0.70
	if es == CombatFX.Estilo.MIRADA:
		return float(e["dur"]) + 0.30
	if es == CombatFX.Estilo.LATIGAZO:
		return float(e["dur"]) + 0.32
	if es == CombatFX.Estilo.PONZONA:
		return float(e["dur"]) + 0.34
	if es == CombatFX.Estilo.TELARANA:
		return float(e["dur"]) + 0.42   # se despliega y se queda tirante un momento
	if es == CombatFX.Estilo.ENROSQUE:
		return float(e["dur"]) + 0.42   # apretar lleva su tiempo
	if es == CombatFX.Estilo.PATAS:
		return float(e["dur"]) + 0.30
	if es == CombatFX.Estilo.RODADA:
		return float(e["dur"]) + 0.34
	if es == CombatFX.Estilo.RAICES:
		return float(e["dur"]) + 0.34   # brotan y se quedan un momento antes de ceder el relevo
			# al dibujo del estado, que ya las mantiene puestas mientras dure
	# EL AURA SE CORTABA A UN TERCIO. Su painter se anima sobre `dur + 0.55` ("un buff tiene que
	# lucir", dice alli), pero aqui caia en el 0.12 de por defecto: el efecto se retiraba en 0.22
	# cuando llevaba un 34% de su animacion y todavia estaba al 80% de opacidad, o sea que la
	# Ignicion del slime de fuego desaparecia de golpe en vez de apagarse. Los dos numeros tienen
	# que ser EL MISMO.
	if es == CombatFX.Estilo.AURA:
		return float(e["dur"]) + 0.55
	# LAS DEL JUGADOR. Los numeros tienen que ser LOS MISMOS que usan sus painters para dividir la
	# coleta, por lo que le paso al aura ahi arriba.
	#
	# La daga va CORTA a proposito: es el arma rapida del juego, y una coleta larga la hacia parecer
	# pesada. La RAFAGA todavia menos, que son dos tajos seguidos y con 0.26 el segundo entraba antes
	# de que el primero se hubiera ido, y se veian pisados.
	if es == CombatFX.Estilo.DAGA_CORTE:
		return float(e["dur"]) + 0.24
	if es == CombatFX.Estilo.DAGA_RAFAGA:
		return float(e["dur"]) + 0.20
	if es == CombatFX.Estilo.PUNALADA:
		return float(e["dur"]) + 0.34   # entra, se hunde y se queda un momento clavada
	if es == CombatFX.Estilo.DESVANECER:
		return float(e["dur"]) + 0.30   # la sombra tarda en deshacerse
	if es == CombatFX.Estilo.IMBUIR_FILO:
		return float(e["dur"]) + COLETA_IMBUIR
	# EL ESTOQUE. Una estocada es SECA: entra y sale, asi que sus coletas son cortas. Las unicas
	# largas son la que atraviesa (hay que ver la hoja al otro lado) y la postura, que es un buff.
	if es == CombatFX.Estilo.ESTOQUE_PUNZADA:
		return float(e["dur"]) + COLETA_ESTOCADA
	if es == CombatFX.Estilo.FINTAS:
		return float(e["dur"]) + COLETA_FINTAS
	if es == CombatFX.Estilo.ESTOCADA_PENETRANTE:
		return float(e["dur"]) + COLETA_PENETRANTE
	if es == CombatFX.Estilo.PASO_LIGERO:
		return float(e["dur"]) + COLETA_PASO
	if es == CombatFX.Estilo.PUNZADA_NERVIO:
		return float(e["dur"]) + COLETA_NERVIO
	if es == CombatFX.Estilo.DANZA_ACERO:
		return float(e["dur"]) + COLETA_DANZA
	if es == CombatFX.Estilo.EN_GUARDIA:
		return float(e["dur"]) + COLETA_GUARDIA
	# LA ESPADA CORTA. Mas larga que la de la daga: el trazo es mas amplio y tiene que recorrerse.
	if es == CombatFX.Estilo.ESPADA_TAJO:
		return float(e["dur"]) + COLETA_ESPADA
	if es == CombatFX.Estilo.CAMBIO_RITMO:
		return float(e["dur"]) + COLETA_ESPADA_RAPIDA
	if es == CombatFX.Estilo.DOBLE_TAJO:
		return float(e["dur"]) + COLETA_DOBLE_TAJO
	if es == CombatFX.Estilo.TAJO_QUEBRANTADOR:
		return float(e["dur"]) + COLETA_QUEBRANTADOR
	if es == CombatFX.Estilo.SENALAR_HUECO:
		return float(e["dur"]) + COLETA_SENALAR
	if es == CombatFX.Estilo.CORTE_TENDONES:
		return float(e["dur"]) + COLETA_TENDONES
	# LA ESPADA LARGA (y el escudo).
	if es == CombatFX.Estilo.ESPADA_LARGA_TAJO:
		return float(e["dur"]) + COLETA_LARGA
	if es == CombatFX.Estilo.TAJO_PESADO:
		return float(e["dur"]) + COLETA_PESADO
	if es == CombatFX.Estilo.TAJO_DESARMANTE:
		return float(e["dur"]) + COLETA_DESARMANTE
	if es == CombatFX.Estilo.GUARDIA_ROTA:
		return float(e["dur"]) + COLETA_GUARDIA_ROTA
	if es == CombatFX.Estilo.VOTO_GUARDIA:
		return float(e["dur"]) + COLETA_VOTO
	if es == CombatFX.Estilo.ESTOCADA_MARCIAL:
		return float(e["dur"]) + COLETA_MARCIAL
	if es == CombatFX.Estilo.VOZ_MANDO:
		return float(e["dur"]) + COLETA_VOZ
	if es == CombatFX.Estilo.ESCUDAZO:
		return float(e["dur"]) + COLETA_ESCUDAZO
	# LOS MANDOBLES.
	if es == CombatFX.Estilo.MANDOBLE_TAJO:
		return float(e["dur"]) + COLETA_MANDOBLE
	if es == CombatFX.Estilo.TAJO_DEVASTADOR:
		return float(e["dur"]) + COLETA_DEVASTADOR
	if es == CombatFX.Estilo.MOLINETE:
		return float(e["dur"]) + COLETA_MOLINETE
	if es == CombatFX.Estilo.GRITO_GUERRA:
		return float(e["dur"]) + COLETA_GRITO
	if es == CombatFX.Estilo.TAJO_VERDUGO:
		return float(e["dur"]) + COLETA_VERDUGO
	if es == CombatFX.Estilo.SEGAR:
		return float(e["dur"]) + COLETA_SEGAR
	if es == CombatFX.Estilo.ACERO_EN_ALTO:
		return float(e["dur"]) + COLETA_ACERO_ALTO
	# LA MAZA PEQUEÑA.
	if es == CombatFX.Estilo.MAZA_GOLPE:
		return float(e["dur"]) + COLETA_MAZA
	if es == CombatFX.Estilo.GOLPE_DEMOLEDOR:
		return float(e["dur"]) + COLETA_DEMOLEDOR
	if es == CombatFX.Estilo.ROMPEPIERNAS:
		return float(e["dur"]) + COLETA_ROMPEPIERNAS
	if es == CombatFX.Estilo.APLASTAMIENTO:
		return float(e["dur"]) + COLETA_APLASTAMIENTO
	if es == CombatFX.Estilo.CULATAZO:
		return float(e["dur"]) + COLETA_CULATAZO
	if es == CombatFX.Estilo.GRITO_ALIENTO:
		return float(e["dur"]) + COLETA_ALIENTO
	if es == CombatFX.Estilo.MURO_ALIADOS:
		return float(e["dur"]) + COLETA_MURO
	# EL HACHA GRANDE.
	if es == CombatFX.Estilo.HACHA_TAJO:
		return float(e["dur"]) + COLETA_HACHA
	if es == CombatFX.Estilo.HENDEDURA:
		return float(e["dur"]) + COLETA_HENDEDURA
	if es == CombatFX.Estilo.HACHAZO_BRUTAL:
		return float(e["dur"]) + COLETA_BRUTAL
	if es == CombatFX.Estilo.CARNICERIA:
		return float(e["dur"]) + COLETA_CARNICERIA
	if es == CombatFX.Estilo.DESGARRO:
		return float(e["dur"]) + COLETA_DESGARRO
	if es == CombatFX.Estilo.SED_SANGRE:
		return float(e["dur"]) + COLETA_SED
	# EL MARTILLO GRANDE.
	if es == CombatFX.Estilo.MARTILLO_GOLPE:
		return float(e["dur"]) + COLETA_MARTILLO
	if es == CombatFX.Estilo.GOLPE_SISMICO:
		return float(e["dur"]) + COLETA_SISMICO
	if es == CombatFX.Estilo.ONDA_EXPANSIVA:
		return float(e["dur"]) + COLETA_ONDA
	if es == CombatFX.Estilo.ROMPECORAZAS:
		return float(e["dur"]) + COLETA_ROMPECORAZAS
	if es == CombatFX.Estilo.MARTILLO_GUERRA:
		return float(e["dur"]) + COLETA_MARTILLO_GUERRA
	if es == CombatFX.Estilo.MARTILLO_EN_ALTO:
		return float(e["dur"]) + COLETA_MARTILLO_ALTO
	if es == CombatFX.Estilo.TEMBLOR_SUELO:
		return float(e["dur"]) + COLETA_TEMBLOR
	# EL BASTON.
	if es == CombatFX.Estilo.BASTON_GOLPE:
		return float(e["dur"]) + COLETA_BASTON
	if es == CombatFX.Estilo.BASTONAZO:
		return float(e["dur"]) + COLETA_BASTONAZO
	if es == CombatFX.Estilo.FOCO_ARCANO:
		return float(e["dur"]) + COLETA_FOCO
	if es == CombatFX.Estilo.SELLO_ARCANO:
		return float(e["dur"]) + COLETA_SELLO
	if es == CombatFX.Estilo.VELO_UMBRIO:
		return float(e["dur"]) + COLETA_VELO
	if es == CombatFX.Estilo.VIENTO_LIMPIO:
		return float(e["dur"]) + COLETA_VIENTO
	# LOS PUÑOS Y EL RESTO DEL ESCUDO.
	if es == CombatFX.Estilo.PUNOS_GOLPE:
		return float(e["dur"]) + COLETA_PUNOS
	if es == CombatFX.Estilo.EMBESTIDA_ESCUDO:
		return float(e["dur"]) + COLETA_EMBESTIDA
	if es == CombatFX.Estilo.PROVOCACION_FX:
		return float(e["dur"]) + COLETA_PROVOCACION
	if es == CombatFX.Estilo.GUARDIA_CARNE_FX:
		return float(e["dur"]) + COLETA_GUARDIA_CARNE
	if es == CombatFX.Estilo.COBERTURA:
		return float(e["dur"]) + COLETA_COBERTURA
	# LA VARITA.
	if es == CombatFX.Estilo.PURIFICAR:
		return float(e["dur"]) + COLETA_PURIFICAR
	if es == CombatFX.Estilo.CHISPA_VINCULADA:
		return float(e["dur"]) + COLETA_CHISPA
	if es == CombatFX.Estilo.EGIDA_MENOR:
		return float(e["dur"]) + COLETA_EGIDA
	# LA PERSONALIDAD DE CADA ESCUDO.
	if es == CombatFX.Estilo.POSTURA_RODELA:
		return float(e["dur"]) + COLETA_RODELA
	if es == CombatFX.Estilo.ESCOLTA_FX:
		return float(e["dur"]) + COLETA_ESCOLTA
	if es == CombatFX.Estilo.MURO_GUARDIAN:
		return float(e["dur"]) + COLETA_MURO_GUARDIAN
	# LOS HONGOS. Las dos llevan coleta LARGA, y es lo que las define: una nube de esporas no pasa, se
	# QUEDA flotando ("basta con estar dentro"), y un cordon de micelio no azota, se ENGANCHA. Con la
	# coleta corta de 0,12 las dos se leerian como un golpe que pasa, que es justo lo contrario.
	if es == CombatFX.Estilo.NUBE_ESPORAS:
		return float(e["dur"]) + COLETA_ESPORAS
	if es == CombatFX.Estilo.ALETEO:
		return float(e["dur"]) + COLETA_ALETEO
	if es == CombatFX.Estilo.MICELIO:
		return float(e["dur"]) + COLETA_MICELIO
	# LA SANGUIJUELA. Las dos con coleta larga: "se pega y no la despegas".
	if es == CombatFX.Estilo.VENTOSA:
		return float(e["dur"]) + COLETA_VENTOSA
	if es == CombatFX.Estilo.DRENAR:
		return float(e["dur"]) + COLETA_DRENAR
	# LA SEGADORA. El ensarte dura mas que la guadaña: su agujero se queda despues de la hoja.
	if es == CombatFX.Estilo.GUADANA:
		return float(e["dur"]) + COLETA_GUADANA
	if es == CombatFX.Estilo.ENSARTE:
		return float(e["dur"]) + COLETA_ENSARTE
	var extra: float = 0.18 if _es_rayo(es) else 0.12
	return float(e["dur"]) + extra


func _es_rayo(estilo: int) -> bool:
	return estilo == CombatFX.Estilo.RAYO or estilo == CombatFX.Estilo.CAIDA_RAYO \
		or estilo == CombatFX.Estilo.ARCO


# ------------------------------------------------------------
#  DIBUJO
# ------------------------------------------------------------

func _draw() -> void:
	for e in _efectos:
		match int(e["estilo"]):
			CombatFX.Estilo.PROYECTIL: magias._pintar_fuego(e)
			CombatFX.Estilo.SHOCK_TERMICO: magias._pintar_shock(e)
			CombatFX.Estilo.CURACION_LUZ: luz_sombra._pintar_curacion(e, 1.0)
			CombatFX.Estilo.CURACION_LUZ_MAYOR: luz_sombra._pintar_curacion(e, 2.1)
			CombatFX.Estilo.LUZ_ESTALLIDO: luz_sombra._pintar_luz(e)
			CombatFX.Estilo.SOMBRA_VORAGINE: luz_sombra._pintar_sombra(e)
			CombatFX.Estilo.ECLIPSE: luz_sombra._pintar_eclipse(e)
			CombatFX.Estilo.SHOCK_VAPOR: magias._pintar_vapor(e["b"], float(e["r"]) * RADIO_SHOCK,
				clampf(float(e["t"]) / (float(e["dur"]) + COLETA_SHOCK), 0.0, 1.0),
				float(e["semilla"]), Color(0.4, 0.7, 1.0))
			CombatFX.Estilo.RAYO, CombatFX.Estilo.CAIDA_RAYO, CombatFX.Estilo.ARCO: magias._pintar_rayo(e)
			CombatFX.Estilo.CAIDA_GOTA: magias._pintar_gotas(e)
			CombatFX.Estilo.BARRIDO: magias._pintar_ola(e)
			CombatFX.Estilo.OLA_IGNEA: magias._pintar_ola_ignea(e)
			CombatFX.Estilo.ARCANO: magias._pintar_arcano(e)
			CombatFX.Estilo.EXPLOSION: magias._pintar_explosion(e)
			CombatFX.Estilo.SPLAT: bichos._pintar_splat(e)
			CombatFX.Estilo.ESCUPITAJO: bichos._pintar_escupitajo(e)
			CombatFX.Estilo.AURA: bichos._pintar_aura(e)
			CombatFX.Estilo.VORTICE: bichos._pintar_vortice(e)
			CombatFX.Estilo.ARRASTRE: bichos._pintar_arrastre(e)
			CombatFX.Estilo.MORDISCO: mordiscos._pintar_mordisco(e)
			CombatFX.Estilo.COLMILLAZO: mordiscos._pintar_colmillazo(e)
			CombatFX.Estilo.YUGULAR: mordiscos._pintar_yugular(e)
			CombatFX.Estilo.CHILLIDO: mordiscos._pintar_chillido(e)
			CombatFX.Estilo.ZARPAZO: bestias._pintar_zarpazo(e)
			CombatFX.Estilo.PLACAJE: bestias._pintar_placaje(e)
			CombatFX.Estilo.CORNADA: bestias._pintar_cornada(e)
			CombatFX.Estilo.CARGA: bestias._pintar_carga(e)
			CombatFX.Estilo.PISOTON: bestias._pintar_pisoton(e)
			CombatFX.Estilo.GOLPETAZO: bestias._pintar_golpetazo(e)
			CombatFX.Estilo.RAICES: bestias._pintar_raices(e)
			CombatFX.Estilo.CAPARAZON: corazas._pintar_caparazon(e)
			CombatFX.Estilo.MURALLA: corazas._pintar_muralla(e)
			CombatFX.Estilo.ESCUDO: corazas._pintar_escudo(e)
			CombatFX.Estilo.PONZONA: mordiscos._pintar_ponzona(e)
			CombatFX.Estilo.TELARANA: corazas._pintar_telarana(e)
			CombatFX.Estilo.ENROSQUE: corazas._pintar_enrosque(e)
			CombatFX.Estilo.PATAS: corazas._pintar_patas(e)
			CombatFX.Estilo.RODADA: corazas._pintar_rodada(e)
			CombatFX.Estilo.MIRADA: corazas._pintar_mirada(e)
			CombatFX.Estilo.LATIGAZO: corazas._pintar_latigazo(e)
			CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA: daga._pintar_daga_corte(e)
			CombatFX.Estilo.PUNALADA: daga._pintar_punalada(e)
			CombatFX.Estilo.IMBUIR_FILO: daga._pintar_imbuir_filo(e)
			CombatFX.Estilo.DESVANECER: daga._pintar_desvanecer(e)
			CombatFX.Estilo.ESTOQUE_PUNZADA, CombatFX.Estilo.FINTAS, \
			CombatFX.Estilo.ESTOCADA_PENETRANTE: estoque._pintar_estocada(e)
			CombatFX.Estilo.EN_GUARDIA: estoque._pintar_en_guardia(e)
			CombatFX.Estilo.PASO_LIGERO: estoque._pintar_paso_ligero(e)
			CombatFX.Estilo.PUNZADA_NERVIO: estoque._pintar_punzada_nervio(e)
			CombatFX.Estilo.DANZA_ACERO: estoque._pintar_danza_acero(e)
			CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.CAMBIO_RITMO: espadas._pintar_espada_tajo(e)
			CombatFX.Estilo.DOBLE_TAJO: mandoble._pintar_doble_tajo(e)
			CombatFX.Estilo.TAJO_QUEBRANTADOR: espadas._pintar_quebrantador(e)
			CombatFX.Estilo.SENALAR_HUECO: espadas._pintar_senalar_hueco(e)
			CombatFX.Estilo.CORTE_TENDONES: espadas._pintar_corte_tendones(e)
			CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_PESADO, 			CombatFX.Estilo.GUARDIA_ROTA: espadas._pintar_espada_larga(e)
			CombatFX.Estilo.TAJO_DESARMANTE: espadas._pintar_desarmante(e)
			CombatFX.Estilo.VOTO_GUARDIA: escudos._pintar_voto_guardia(e)
			CombatFX.Estilo.ESTOCADA_MARCIAL: escudos._pintar_estocada_marcial(e)
			CombatFX.Estilo.VOZ_MANDO: escudos._pintar_voz_mando(e)
			CombatFX.Estilo.ESCUDAZO: escudos._pintar_escudazo(e)
			CombatFX.Estilo.MANDOBLE_TAJO: mandoble._pintar_mandoble_tajo(e)
			CombatFX.Estilo.TAJO_DEVASTADOR: mandoble._pintar_devastador(e)
			CombatFX.Estilo.MOLINETE: mandoble._pintar_molinete(e)
			CombatFX.Estilo.GRITO_GUERRA: mandoble._pintar_grito_guerra(e)
			CombatFX.Estilo.TAJO_VERDUGO: mandoble._pintar_verdugo(e)
			CombatFX.Estilo.SEGAR: mandoble._pintar_segar(e)
			CombatFX.Estilo.ACERO_EN_ALTO: mandoble._pintar_acero_en_alto(e)
			CombatFX.Estilo.MAZA_GOLPE, CombatFX.Estilo.CULATAZO: maza._pintar_maza_golpe(e)
			CombatFX.Estilo.GOLPE_DEMOLEDOR: maza._pintar_demoledor(e)
			CombatFX.Estilo.ROMPEPIERNAS: maza._pintar_rompepiernas(e)
			CombatFX.Estilo.APLASTAMIENTO: maza._pintar_aplastamiento(e)
			CombatFX.Estilo.GRITO_ALIENTO: maza._pintar_grito_aliento(e)
			CombatFX.Estilo.MURO_ALIADOS: maza._pintar_muro_aliados(e)
			CombatFX.Estilo.HACHA_TAJO: hacha._pintar_hacha_tajo(e)
			CombatFX.Estilo.HENDEDURA: hacha._pintar_hendedura(e)
			CombatFX.Estilo.HACHAZO_BRUTAL: hacha._pintar_hachazo_brutal(e)
			CombatFX.Estilo.CARNICERIA: hacha._pintar_carniceria(e)
			CombatFX.Estilo.DESGARRO: hacha._pintar_desgarro(e)
			CombatFX.Estilo.SED_SANGRE: hacha._pintar_sed_sangre(e)
			CombatFX.Estilo.MARTILLO_GOLPE: martillo._pintar_martillo_golpe(e)
			CombatFX.Estilo.GOLPE_SISMICO: martillo._pintar_golpe_sismico(e)
			CombatFX.Estilo.ONDA_EXPANSIVA: martillo._pintar_onda_expansiva(e)
			CombatFX.Estilo.TEMBLOR_SUELO: martillo._pintar_temblor(e)
			CombatFX.Estilo.ROMPECORAZAS: martillo._pintar_rompecorazas(e)
			CombatFX.Estilo.MARTILLO_GUERRA: martillo._pintar_martillo_guerra(e)
			CombatFX.Estilo.MARTILLO_EN_ALTO: martillo._pintar_martillo_en_alto(e)
			CombatFX.Estilo.BASTON_GOLPE, CombatFX.Estilo.BASTONAZO: baston._pintar_bastonazo(e)
			CombatFX.Estilo.FOCO_ARCANO: baston._pintar_foco_arcano(e)
			CombatFX.Estilo.SELLO_ARCANO: baston._pintar_sello_arcano(e)
			CombatFX.Estilo.VELO_UMBRIO: baston._pintar_velo_umbrio(e)
			CombatFX.Estilo.VIENTO_LIMPIO: baston._pintar_viento_limpio(e)
			CombatFX.Estilo.PUNOS_GOLPE: defensa._pintar_punos(e)
			CombatFX.Estilo.EMBESTIDA_ESCUDO: defensa._pintar_embestida_escudo(e)
			CombatFX.Estilo.PROVOCACION_FX: defensa._pintar_provocacion(e)
			CombatFX.Estilo.GUARDIA_CARNE_FX: defensa._pintar_guardia_carne(e)
			CombatFX.Estilo.COBERTURA: defensa._pintar_cobertura(e)
			CombatFX.Estilo.PURIFICAR: defensa._pintar_purificar(e)
			CombatFX.Estilo.CHISPA_VINCULADA: defensa._pintar_chispa_vinculada(e)
			CombatFX.Estilo.EGIDA_MENOR: defensa._pintar_egida_menor(e)
			CombatFX.Estilo.POSTURA_RODELA: defensa._pintar_postura_rodela(e)
			CombatFX.Estilo.ESCOLTA_FX: defensa._pintar_escolta(e)
			CombatFX.Estilo.MURO_GUARDIAN: defensa._pintar_muro_guardian(e)
			CombatFX.Estilo.NUBE_ESPORAS: bichos._pintar_esporas(e)
			CombatFX.Estilo.ALETEO: bichos._pintar_aleteo(e)
			CombatFX.Estilo.MICELIO: bichos._pintar_micelio(e)
			CombatFX.Estilo.VENTOSA: bichos._pintar_ventosa(e)
			CombatFX.Estilo.DRENAR: bichos._pintar_drenar(e)
			CombatFX.Estilo.GUADANA: bichos._pintar_guadana(e)
			CombatFX.Estilo.ENSARTE: bichos._pintar_ensarte(e)


# ============================================================
#  LA SEGADORA: LA GUADAÑA Y EL ENSARTE
# ============================================================
# Los dos entraron con la mantis. Hasta hoy su basico y su Doble guadaña pedian ZARPAZO -- CUATRO
# surcos diagonales dentados, o sea la marca de una zarpa con dedos -- y su Ensarte pedia YUGULAR,
# que es un mordisco.
#
# UNA MANTIS NO ARAÑA: CORTA. Tiene DOS hojas, y cada una deja UN tajo limpio, no cuatro rayas
# paralelas. Esa es toda la diferencia entre estos dos estilos y la familia del zarpazo, y es la que
# pidio el autor viendo el bicho: "que sea de una garra unica y no de garras de depredador".

const COLETA_GUADANA := 0.34
const COLETA_ENSARTE := 0.40


# ============================================================
#  LA SANGUIJUELA: LA VENTOSA Y EL DRENAJE
# ============================================================
# Los dos entraron con el chupasimas. Hasta hoy sus tres ataques pedian MORDISCO (el basico y el
# Drenaje) y ENROSQUE (Adherirse), o sea DOS HILERAS DE PALETOS DE ROEDOR y los anillos del ciempies.
#
# UNA SANGUIJUELA NO MUERDE CON MANDIBULAS. No hay arriba y abajo: su boca es un ANILLO -- una
# ventosa redonda con los dientes apuntando hacia DENTRO por todo el borde y la garganta negra en
# medio -- y se clava entera de golpe. Toda la familia de dentelladas del juego (_dentellada, con sus
# dos hileras que se acercan) es justo lo que aqui no vale, asi que estos dos no la reusan.

# Cuanto se quedan despues del impacto. La ventosa aguanta -- "se pega y no la despegas" -- y el
# drenaje mas todavia, porque son tres o cuatro bombeos seguidos.
const COLETA_VENTOSA := 0.42
const COLETA_DRENAR := 0.52


# ============================================================
#  LOS HONGOS: LA NUBE DE ESPORAS Y EL MICELIO
# ============================================================
# Los dos entraron con el miconido de los pisos 7-12. Ver la nota del enum en CombatFX: hasta hoy las
# dos habilidades de NUBE del juego (la Bocanada del miconido y la Nube de la polilla) se pintaban
# con PONZONA, que es una dentellada de araña -- no habia ninguna nube que elegir.

# Cuanto se quedan despues del impacto. Largas las dos a proposito, y es lo que las define: la nube
# no pasa, SE POSA; el micelio no azota, se ENGANCHA.
const COLETA_ESPORAS := 0.55
# El aleteo pasa: es una rafaga, no una nube que se queda.
const COLETA_ALETEO := 0.30
const COLETA_MICELIO := 0.48

# LO QUE DURA UNTAR LA HOJA, en tiempo de animacion (los segundos de reloj salen de dividirlo por
# CombatFX.RITMO_BASE, o sea que 1.10 son ~1.6 s). Va LARGO a proposito: no es un golpe, es un gesto
# que hay que ver entero -- el bote recorriendo la hoja y el veneno quedandose detras. Con la coleta
# corta de un ataque, el frasco cruzaba de un lado a otro antes de que te diera tiempo a mirarlo.
#
# ESTE NUMERO Y EL DE _vida TIENEN QUE SER EL MISMO: por eso es una constante y no dos literales.
# Descuadrarlos es lo que le corto la animacion al aura a un tercio (ver la nota en _vida).
const COLETA_IMBUIR := 1.10


# ============================================================
#  EL ESTOQUE: todo de punta
# ============================================================
# La daga CORTA (arcos que cruzan) y el estoque PINCHA: su hoja entra en linea recta y lo que se lee
# es la profundidad y lo seco de la entrada. Por eso ninguno de estos usa _tajo.
#
# LAS COLETAS VIVEN AQUI ARRIBA porque _vida tiene que devolver EXACTAMENTE lo mismo que use el
# painter para dividir su reloj. Con dos literales sueltos, el dia que se toque uno el efecto se
# corta a media animacion sin dar ningun error (le paso al aura, ver la nota en _vida).
const COLETA_ESTOCADA := 0.26
const COLETA_FINTAS := 0.30      # son dos pinchazos: hace falta sitio para los dos
const COLETA_PENETRANTE := 0.42  # entra hasta el fondo y hay que verla salir por detras
const COLETA_PASO := 0.34        # el rastro del que se aparta tarda en irse
const COLETA_NERVIO := 0.38      # el latigazo recorre al bicho despues del pinchazo
const COLETA_DANZA := 0.40       # tres tiempos encadenados
const COLETA_GUARDIA := 0.85     # es una postura, no un golpe: tiene que quedarse puesta


# ============================================================
#  LA ESPADA CORTA: cortar con cuerpo
# ============================================================
# Corta como la daga, pero la hoja pesa: trazos mas amplios, mas anchos y menos nerviosos. Reusa el
# mismo _tajo (la cinta combada que cruza la tarjeta) con otros numeros -- que es justo para lo que
# se hizo parametrizable.
#
# Las coletas, en constantes, porque _vida tiene que devolver EXACTAMENTE lo mismo que divida el
# painter (ver la nota del aura en _vida).
const COLETA_ESPADA := 0.30
const COLETA_ESPADA_RAPIDA := 0.24   # Cambio de ritmo: encadena, no puede pisarse
const COLETA_DOBLE_TAJO := 0.52      # los dos cortes, la cruz cerrandose y el destello
const COLETA_QUEBRANTADOR := 0.42    # hay que ver saltar la guardia
const COLETA_SENALAR := 0.40         # los dos cortes y la diana que se queda
const COLETA_TENDONES := 0.36


# ============================================================
#  LA ESPADA LARGA (y el escudo)
# ============================================================
# Los tajos de la espada larga CAEN, no barren: pesan, y lo que se lee es la caida. Por eso casi
# todos van de arriba abajo en vez de cruzar en diagonal como los de la corta.
const COLETA_LARGA := 0.34
const COLETA_PESADO := 0.46        # tiene que verse caer, y el polvo se queda
const COLETA_DESARMANTE := 0.40
const COLETA_GUARDIA_ROTA := 0.34
const COLETA_VOTO := 0.85          # postura: se queda puesta
const COLETA_MARCIAL := 0.34
const COLETA_VOZ := 0.55
const COLETA_ESCUDAZO := 0.30


# ============================================================
#  LOS MANDOBLES: ancho y lento
# ============================================================
# El arma grande. Todo lo suyo es mas ancho, mas lento y con mas cola que las demas, y tres de sus
# tecnicas cogen a VARIOS: esas usan e["ancho"], que en un estilo de grupo trae el ancho de TODO lo
# alcanzado (ver _marcar_efectos_de_grupo). Por eso un molinete a tres sale grande de verdad y no
# tres molinetes pequeños.
const COLETA_MANDOBLE := 0.40
const COLETA_DEVASTADOR := 0.52
const COLETA_MOLINETE := 0.46
const COLETA_GRITO := 0.44
const COLETA_VERDUGO := 0.60      # el mas largo del juego: se anuncia y hay que verlo caer
const COLETA_SEGAR := 0.44
const COLETA_ACERO_ALTO := 0.60   # el acero se queda en alto mientras dura el grito


# ============================================================
#  LA MAZA PEQUEÑA: lo romo
# ============================================================
# La primera arma del jugador que NO CORTA, y por eso es la primera que no usa _tajo ni una sola vez.
# Un tajo se cuenta con POR DONDE HA PASADO el filo -- una cinta que cruza la tarjeta --, y un mazazo
# no pasa por ningun sitio: llega a un punto, revienta ahi y se para. Lo suyo es el PUNTO, no la
# linea.
#
# TAMPOCO DIBUJA EL ARMA (decidido con el usuario). Una maza si se para donde golpea, o sea que
# entraria en la excepcion que ya admite la regla (la hoja untando veneno, la estocada clavada), pero
# se ha dejado fuera: las cinco armas anteriores no enseñan acero y esta tampoco.
#
# Y NO PINTA NI UNA ESTRELLITA DE ATURDIMIENTO, que es lo primero que pide el cuerpo tratandose del
# arma que aturde. Ya esta contado: el estado Aturdido saca el corro de estrellitas girando sobre la
# cabeza (familia "control" de las particulas, ver CombatFX). Repetirlo aqui seria decirlo dos veces
# -- y encima mentir las tres de cada cuatro veces que el aturdir NO prende, porque es probabilidad.
# Lo que dice el gesto es el PESO.
const COLETA_MAZA := 0.28            # el basico: sale mucho por pelea, corto y seco
const COLETA_DEMOLEDOR := 0.46       # el gordo: hay que oir la resonancia entera
const COLETA_ROMPEPIERNAS := 0.40    # el porrazo y luego la pierna cediendo
const COLETA_APLASTAMIENTO := 0.42   # el porrazo y la guardia saltando
const COLETA_CULATAZO := 0.22        # el mas corto del arma: es un mangazo, entra y se va
const COLETA_ALIENTO := 0.55         # es un buff: tiene que quedarse puesto un rato
const COLETA_MURO := 0.62            # y este mas, que las placas se cierran una a una


# ============================================================
#  EL HACHA GRANDE: muerde y sangra
# ============================================================
# NO ES UN MANDOBLE MAS PEQUEÑO, y ese es todo el problema de esta arma: las dos son a dos manos,
# las dos son lentas y las dos cortan, asi que si sus trazos se dibujan igual son la misma arma con
# otro nombre. Lo que las separa es COMO ACABA EL GOLPE:
#
#   el mandoble ATRAVIESA -- su trazo cruza la tarjeta entera y sale por el otro lado
#   el hacha MUERDE       -- el suyo entra y SE PARA dentro, gordo en la cabeza y cortado en seco
#
# Eso lo hace _mordisco_de_filo, que no es mas que _tajo colocado de forma que el FINAL del recorrido
# caiga dentro de la tarjeta en vez de fuera. No hay dibujo nuevo: hay un sitio distinto donde parar.
#
# Y SANGRA. Tres de sus cinco tecnicas dejan Sangrado o Herida profunda, asi que es la primera con
# _salpicadura. Ojo con lo que NO es: no es una marca de herida pintada sobre el bicho (eso se probo
# en la daga y sobra, ver la nota larga de _tajo) -- es lo que sale VOLANDO cuando el filo frena.
const COLETA_HACHA := 0.34
const COLETA_HENDEDURA := 0.44      # hay que ver la brecha abrirse
const COLETA_BRUTAL := 0.52         # el golpe gordo del arma
const COLETA_CARNICERIA := 0.42     # tres hachazos encadenados
const COLETA_DESGARRO := 0.46       # entra, tira, y lo que arranca tarda en caer
const COLETA_SED := 0.60            # es un buff: se queda puesto


# ============================================================
#  EL MARTILLO GRANDE: lo suyo pasa en el suelo
# ============================================================
# COMPARTE ARMA CON LA MAZA -- las dos son romas y las dos usan _porrazo -- asi que el peligro aqui
# es sacar "una maza mas grande". No se separan por el tamaño, se separan por CONTRA QUE PEGAN:
#
#   la maza     golpea AL BICHO   -- el porrazo pasa en su tarjeta y ahi se acaba
#   el martillo golpea EL SUELO   -- revienta abajo y lo que hace daño es lo que SE PROPAGA
#
# Por eso casi todos sus gestos nacen ABAJO (en `suelo`, no en el centro de la tarjeta) y tiran de
# _reventon_de_suelo, que se saco del Tajo del verdugo justo para esta arma. Y por eso tres de las
# cinco son de grupo: un terremoto es UNO.
#
# LA UNICA QUE PEGA ARRIBA es el Rompecorazas, y es a proposito: "no busca la carne, busca la chapa".
# Que sea la excepcion es lo que la hace reconocible entre cuatro demoliciones.
const COLETA_MARTILLO := 0.42          # el basico, y aun asi mas largo que el de la maza
const COLETA_SISMICO := 0.56
const COLETA_ONDA := 0.50
const COLETA_ROMPECORAZAS := 0.36      # el seco del arma
const COLETA_MARTILLO_GUERRA := 0.62   # empata con el Tajo del verdugo
const COLETA_MARTILLO_ALTO := 0.62     # el martillo se queda arriba mientras dura la carga
const COLETA_TEMBLOR := 0.66           # la mas larga: lo suyo es que NO PARA


# ============================================================
#  EL BASTON: barre romo, y lo demas es arcano
# ============================================================
# NO SE PARECE A NINGUNA DE LAS OCHO ANTERIORES, y no por capricho: es el arma del mago y lo suyo
# casi no es pegar. motion_value 0.4, el mas flojo del juego. Eso hay que dibujarlo -- sus dos golpes
# tienen que verse POCA COSA al lado de un hachazo, porque es lo que son.
#
# El problema al empezar era que no cabia en ninguno de los dos lenguajes que ya habia:
#   con el trazo de las armas de corte (_tajo) sale un canto brillante y pasa a ser una ESPADA;
#   con el porrazo de la maza (_porrazo) sale una masa que revienta y pasa a ser un MAZAZO.
# Un palo es lo de en medio: BARRE, pero no corta. De ahi _barrido_romo -- la misma cinta pero mate,
# sin canto -- y una marquita al final.
#
# La otra mitad del kit es ARCANA y no toca a nadie: el Foco, el Sello, el Velo y el Viento. Ninguna
# embiste (un mago no se lanza contra nadie) y esa quietud es la mitad de su personalidad.
const COLETA_BASTON := 0.24        # corto y sin gracia: es lo que es
const COLETA_BASTONAZO := 0.34
const COLETA_FOCO := 0.75          # hay que ver los signos juntarse
const COLETA_SELLO := 0.55         # trazar el signo y cerrarlo de golpe
const COLETA_VELO := 0.80          # es un buff largo: el velo se queda puesto
const COLETA_VIENTO := 0.60


# ============================================================
#  LOS PUÑOS Y EL RESTO DEL ESCUDO
# ============================================================
# LOS PUÑOS no tienen ni una habilidad: son el arma de cuando no llevas arma, asi que solo hay que
# darles el basico. Y lo unico que tiene que decir ese basico es "vas a mano limpia", que se dice
# haciendolo PEQUEÑO: al lado de cualquiera de los otros nueve gestos tiene que quedarse corto.
#
# DEL ESCUDO ya estaba el ESCUDAZO (60) -- que es el Golpe de escudo tal cual, y por eso esa
# habilidad no pide dibujo propio: se queda con el respaldo. Faltaban sus otras cuatro, y tres de
# ellas ni siquiera pegan: esta arma es la del que aguanta, no la del que reparte.
const COLETA_PUNOS := 0.20             # lo mas corto del juego: es un puñetazo
const COLETA_EMBESTIDA := 0.44
const COLETA_PROVOCACION := 0.60
const COLETA_GUARDIA_CARNE := 0.85     # es una postura: se queda puesta
const COLETA_COBERTURA := 0.70


# ============================================================
#  LA VARITA: soporte puro
# ============================================================
# LA UNICA COSA DEL JUEGO DE LA QUE NO SALE NI UN GOLPE. Sus cuatro tecnicas tienen dano_mult 0 y
# ninguna apunta a un enemigo: se las echas a los tuyos y ya. Eso es lo que hay que dibujar -- nada
# de impactos, nada de cintas, nada que entre en nadie.
#
# Su Foco arcano REUSA el del baston (FOCO_ARCANO, 90): es la misma habilidad con menos cargas, y
# tener dos gemelos con distinto numero solo sirve para que un dia se descuadren.
const COLETA_PURIFICAR := 0.85     # "cuesta caro y TARDA": tiene que verse durar
const COLETA_CHISPA := 0.70
const COLETA_EGIDA := 0.70


# ============================================================
#  LA PERSONALIDAD DE CADA ESCUDO
# ============================================================
# Los tres escudos eran el mismo con otros numeros. Ahora cada tamaño trae una tecnica que los
# otros no tienen, y aqui es donde eso tiene que VERSE -- si las tres se dibujaran parecido, el
# jugador seguiria sin notar que ha cambiado de escudo.
#
# Se separan por lo mismo que las separa en el combate, el VERBO:
#   POSTURA_RODELA  "yo devuelvo los golpes"  -> la guardia que se MUEVE. Nada se planta.
#   ESCOLTA_FX      "yo voy contigo"          -> DOS marcas, y ninguna es un escudo.
#   MURO_GUARDIAN   "yo recibo tus golpes"    -> la torre plantada. Nada se mueve.
# La rodela y el muro son deliberadamente opuestos: giro contra quietud, pequeño contra enorme,
# ligero contra pesado. Son los dos extremos del mismo objeto.
const COLETA_RODELA := 0.55
const COLETA_ESCOLTA := 0.70
const COLETA_MURO_GUARDIAN := 0.95     # la mas larga del juego: una torre tarda en plantarse Y en quitarse
