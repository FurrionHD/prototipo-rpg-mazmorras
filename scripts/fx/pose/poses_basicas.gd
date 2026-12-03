# ============================================================
# POSES DE SIEMPRE: quieto, sigilo, andar, correr, golpes, picar, talar, segar, a dos manos, grito, mirada y extraer
# (tema de pose_jugador.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/pose_jugador.gd")


# Quieto: respira. Nada mas. La tentacion es animarlo mas, y es un error -- el idle es lo que mas
# tiempo esta en pantalla y cualquier gesto llamativo cansa en diez segundos.
static func _pose_idle(t: float) -> Dictionary:
	return {"bote": 0.36 * sin(TAU * t), "brazo": 0.035 * sin(TAU * t),
		"inclina": 0.02 * sin(TAU * t)}


# Agachado. Es informacion de juego y no un adorno: de un vistazo tienes que saber si vas escondido,
# porque de eso depende que el bicho te oiga. Por eso se agacha DE VERDAD (la silueta baja un tercio)
# en vez de insinuarlo, y el paso va corto y pegado al suelo.
#
# Y se agacha MENOS de lo que pedia el cuerpo. El primer intento iba a 0,82 de agachado con el tronco
# muy echado adelante, y a este tamaño de pixel eso no es un personaje agazapado: es un bulto: la
# cabeza baja hasta la altura del pecho, el pecho tapa las piernas y la silueta pierde el cuello y
# los hombros, que son justo lo que dice que eso es una persona. Agachado tiene que seguir
# leyendose, asi que baja lo justo para que se note al lado del andar normal.
#
# Y OJO CON LA INCLINACION, que es lo que de verdad estropea esta pose: 'inclina' hace girar el
# tronco sobre la cadera, asi que cada grado saca la cabeza casi treinta centimetros hacia delante --
# la cabeza esta a veinte unidades del pivote y los pies a ninguna. Con el tronco muy echado, la
# cabeza acaba por DELANTE del pecho, sin cuello visible que las una, y el personaje deja de leerse
# como alguien agachado para leerse como un ganso. Poco agachado y poco inclinado; lo que dice
# "sigilo" es el conjunto bajando, no la postura forzada.
static func _pose_sigilo(t: float) -> Dictionary:
	return {"agacha": 0.44, "inclina": 0.18, "bote": 0.13 * sin(TAU * t),
		"paso": 0.20 * sin(TAU * t), "brazo": 0.10 * sin(TAU * t)}


# Andando. Los brazos van en contrafase con las piernas y el cuerpo sube dos veces por ciclo (una
# por pisada), no una: es lo que separa un paso de un balanceo de barca.
static func _pose_walk(t: float) -> Dictionary:
	return {"paso": 0.42 * sin(TAU * t), "brazo": 0.30 * sin(TAU * t),
		"bote": 0.55 * absf(sin(TAU * t)), "inclina": 0.05}


# Corriendo. No es "andar mas rapido": el tronco se echa adelante, la zancada se abre y el bote sube.
# Poner la animacion de andar a x1.7 se ve mal y ademas miente sobre lo que estas haciendo -- correr
# gasta aguante y hace ruido, asi que tiene que notarse.
static func _pose_correr(t: float) -> Dictionary:
	# El brazo se queda por debajo de la zancada: pasado de medio radian la mano sube por encima del
	# hombro y lo que se ve es alguien haciendo aspavientos, no corriendo. Las piernas si se abren.
	return {"paso": 0.62 * sin(TAU * t), "brazo": 0.48 * sin(TAU * t),
		"bote": 1.13 * absf(sin(TAU * t)), "inclina": 0.26,
		"agacha": 0.08 + 0.05 * sin(TAU * t * 2.0)}


# EL GOLPE DEL MAPA. Tomar impulso -> descargar -> recomponerse, por tramos.
#
# Solo se mueve el brazo DERECHO (el de la mano principal): el izquierdo se queda donde esta, que es
# lo que sujeta el escudo. Si se movieran los dos, el escudo saldria volando con el tajo y la
# Guardia dejaria de leerse.
#
# El paso adelante es corto y vuelve: el jugador no se desplaza de verdad al atacar -- lo hace el
# cono de ataque de player.gd --, asi que la animacion no puede dejarlo descolocado al acabar.
static func _pose_golpe(t: float) -> Dictionary:
	# EN RADIANES, y con un recorrido MUCHO mayor que el de andar: el brazo se va hacia atras y hacia
	# arriba (negativo, casi un cuarto de vuelta larga) y de ahi baja de golpe hacia delante. Con el
	# giro no hay que subir la mano a mano como antes: levantarla ES el mismo angulo pasado de largo.
	var brazo_keys := [[0.0, 0.0], [0.30, -2.35], [0.45, -2.15], [0.62, 0.95], [0.80, 0.55], [1.0, 0.0]]
	var avance_keys := [[0.0, 0.0], [0.30, -1.3], [0.45, -1.0], [0.62, 3.6], [0.80, 2.3], [1.0, 0.0]]
	var inclina_keys := [[0.0, 0.05], [0.30, -0.16], [0.45, -0.12], [0.62, 0.34], [0.80, 0.22], [1.0, 0.05]]
	return {"brazo_der": SpriteLienzo.tramos(t, brazo_keys),
		# El izquierdo apenas acompaña: es el que sujeta el escudo.
		"brazo_izq": -0.08 * SpriteLienzo.tramos(t, brazo_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"inclina": SpriteLienzo.tramos(t, inclina_keys),
		"agacha": 0.10}


# EL GOLPE CON LA MANO IZQUIERDA. Espejo de _pose_golpe: el arco grande se lo lleva el brazo
# izquierdo y el derecho hace de acompañante. Es la mano "mala" del dual -- se alterna con la
# principal golpe a golpe (ver player.gd._elegir_golpe y AbilityData.plan_golpes).
#
# Y CON 'rumbo': el brazo malo es el que queda en el lado LEJANO a la camara (mirando al este, el
# costado izquierdo mira al norte), asi que el tajo pasaba por detras del tronco y la daga -- que es
# corta -- se escorzaba a nada. Un cuarto de radian de torsion lleva el hombro que golpea hacia la
# camara y el arma se ve. Rampado (0 en las puntas) para empalmar con la guardia.
static func _pose_golpe_izq(t: float) -> Dictionary:
	var brazo_keys := [[0.0, 0.0], [0.30, -2.35], [0.45, -2.15], [0.62, 0.95], [0.80, 0.55], [1.0, 0.0]]
	var avance_keys := [[0.0, 0.0], [0.30, -1.3], [0.45, -1.0], [0.62, 3.6], [0.80, 2.3], [1.0, 0.0]]
	var inclina_keys := [[0.0, 0.05], [0.30, -0.16], [0.45, -0.12], [0.62, 0.34], [0.80, 0.22], [1.0, 0.05]]
	var rumbo_keys := [[0.0, 0.0], [0.30, 0.20], [0.62, 0.34], [1.0, 0.0]]
	return {"brazo_izq": SpriteLienzo.tramos(t, brazo_keys),
		"brazo_der": -0.08 * SpriteLienzo.tramos(t, brazo_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"inclina": SpriteLienzo.tramos(t, inclina_keys),
		"rumbo": SpriteLienzo.tramos(t, rumbo_keys),
		"agacha": 0.10}


# EL TAJO A DOS MANOS (hacha grande / martillo grande / mandoble). Los DOS brazos van juntos, con
# las manos en el astil, y el golpe cae de arriba abajo: se arma alto y se descarga.
#
# EL PICO DEL WINDUP SE QUEDA EN -1.90 y no en el -2.35 del golpe a una mano: un arma a dos manos es
# la mas larga del juego y, levantada del todo en diagonal, se salia del lienzo (lo canta
# hornear_sprites._avisar_recortes). El 'avance' tambien va mas corto por lo mismo.
#
# LA DESCARGA, EN CAMBIO, BAJA HASTA CASI VERTICAL (+1.45): el hachazo tiene que LEERSE de arriba
# abajo. Con el +0.75 de antes el brazo se quedaba a mitad y el arco salia "de reves" (arma detras,
# por el z de _ordenar, + brazo que no acaba de bajar). Abajo-delante el arma NO recorta (compacto);
# el limite del horno es el extremo ATRAS-ARRIBA.
#
# Y UN 'rumbo' PEQUEÑO, RAMPADO: mirando al sur el plano del tajo queda de canto a la camara y se
# escorza a nada (misma trampa que _pose_muerte). Un cuarto de radian largo lo saca de ahi. Rampado
# (0 en las puntas) para no dar un tiron al entrar/salir desde guardia.
static func _pose_golpe_2m(t: float) -> Dictionary:
	# EL ARCO VA POR ENCIMA DE LA CABEZA (su abanico del 24/09): atras-arriba, arriba, delante, abajo. Se
	# escribia de -1.90 a +1.45, y eso pasa por el 0 -- el brazo COLGANDO --: el arma cruzaba por abajo,
	# entre las piernas. Pasado de pi (4.0 = -2.28) el mismo giro sube por detras y baja por delante.
	var brazo_keys := [[0.0, 0.40], [0.25, 3.9], [0.38, 4.0], [0.5, 3.3], [0.6, 2.6], [0.7, 1.9],
		[0.8, 1.4], [0.9, 1.1], [1.0, 0.40]]
	var avance_keys := [[0.0, 0.0], [0.32, -0.8], [0.50, -0.5], [0.68, 2.0], [0.85, 1.2], [1.0, 0.0]]
	var inclina_keys := [[0.0, 0.06], [0.32, -0.12], [0.50, -0.08], [0.68, 0.30], [0.85, 0.20], [1.0, 0.06]]
	# El golpe cae a TU DERECHA (rumbo mas grande en la descarga): mirando al norte, delante de los pies es
	# detras del cuerpo para la camara, y el arma desaparecia (antes se forzaba por encima de todo, y
	# entonces se veia pintada ENCIMA del personaje).
	var rumbo_keys := [[0.0, 0.0], [0.32, 0.22], [0.68, 0.85], [0.85, 0.7], [1.0, 0.0]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"inclina": SpriteLienzo.tramos(t, inclina_keys),
		"rumbo": SpriteLienzo.tramos(t, rumbo_keys),
		"agacha": 0.12, "junta": 1.0}


# PICAR UNA VETA. A dos manos, de arriba abajo, siempre mirando al este (ver ANIMS). Sus ocho
# fotogramas NO se reproducen de corrido: la faena FIJA el 0-3 segun lo que llevas cargado (el pico
# sube mientras mantienes ESPACIO) y al soltar arranca desde el 4, que es la descarga.
#
# EL GOLPE ACABA ABAJO Y DELANTE (+0.95): la veta esta al pie de la pared, a ras de suelo, y el pico
# tiene que llegarle ahi. Con +1.15 (y no digamos el +1.45 del hachazo de combate) bajaba tan
# empinado que se clavaba en el suelo delante de los pies, a medio camino de la veta.
# 'rumbo' FIJO y hacia la camara (+0.28): de perfil puro el brazo lejano queda escondido detras del
# cercano y el mango parece salir de una sola mano.
static func _pose_picar(t: float) -> Dictionary:
	# EN ALTO DE VERDAD (-2.75, las manos por encima de la coronilla). Con -2.10 el pico se quedaba a la
	# altura de la cabeza y, con la camara a 45 grados y la cabeza tan grande, el pelo lo tapaba entero:
	# no se leia que lo levantara. Y en reposo va por DELANTE (+0.5), en guardia, no colgando a los pies.
	var brazo_keys := [[0.0, 0.50], [0.143, -0.70], [0.286, -1.90], [0.429, -2.75],
		[0.571, -2.10], [0.714, -0.10], [0.857, 0.95], [1.0, 0.80]]
	var inclina_keys := [[0.0, 0.10], [0.429, -0.18], [0.571, -0.10], [0.857, 0.34], [1.0, 0.28]]
	var avance_keys := [[0.0, 0.0], [0.429, -0.8], [0.571, -0.4], [0.857, 1.6], [1.0, 1.2]]
	var agacha_keys := [[0.0, 0.10], [0.429, 0.04], [0.857, 0.22], [1.0, 0.18]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"inclina": SpriteLienzo.tramos(t, inclina_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		# Pies abiertos, el de delante adelantado: se planta para dar el golpe.
		"paso": 0.18, "rumbo": 0.28}


# TALAR. El hachazo es LATERAL y a dos manos, "desde la derecha hacia el arbol" (el jefe): los brazos
# van al frente, casi en horizontal, y lo que barre es el TRONCO girando sobre la cadera ('torsion',
# ver ang_en) con los pies plantados. Los brazos solos no pueden: son rigidos y solo giran hacia
# delante y hacia atras.
#
# Se arma a la DERECHA (+torsion) y no a la izquierda: mirando al este, el costado derecho es el que
# da a la camara, asi que el hacha armada queda a la vista en vez de escondida detras del cuerpo.
# El fotograma 0 y el 7 son la misma pose (el remate) para que el compas empalme: tras cada hachazo la
# faena vuelve a armar del 0 al 3 y espera ahi.
static func _pose_talar(t: float) -> Dictionary:
	# ARMADA, EL HACHA APUNTA A LA CAMARA Y ALGO HACIA ABAJO. Es cuestion de proyeccion y costo tres
	# intentos: con la camara a 45 grados, "hacia la camara" baja en pantalla y "hacia arriba" sube, asi
	# que un hacha armada a la altura del hombro (o mas alta) apuntando a la camara se ANULA y queda en
	# un muñon pegado a la cara. Por debajo de la horizontal las dos cosas suman y el hacha se ve
	# entera, apuntando abajo; el barrido la lleva en un cuarto de vuelta hasta el tronco.
	# Tampoco se arma pasado el cuarto de vuelta: de espaldas a la camara el cuerpo la tapa.
	var tor_keys := [[0.0, -0.30], [0.143, 0.45], [0.286, 1.10], [0.429, 1.45],
		[0.571, 1.40], [0.714, 0.65], [0.857, -0.15], [1.0, -0.30]]
	# El golpe a la altura de la CINTURA y con el astil algo caido: en horizontal puro y a la altura del
	# pecho, el hacha al frente se leia como alguien apuntando con un FUSIL.
	var brazo_keys := [[0.0, 1.05], [0.143, 1.10], [0.286, 1.15], [0.429, 1.15],
		[0.571, 1.15], [0.714, 1.15], [0.857, 1.12], [1.0, 1.05]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"inclina": 0.12, "agacha": 0.12, "paso": 0.22}


# SEGAR. Agachado de verdad junto a la mata: la mano IZQUIERDA la agarra (quieta, al frente y abajo) y
# la DERECHA da tajos cortos y bajos con la hoz, de su lado hacia el centro. El barrido lo hace una
# torsion PEQUEÑA del tronco, como el hachazo pero en corto: una hoz no se lanza, se tira.
#
# Mucho mas agachado que el sigilo (0,78 frente a 0,44) porque la hierba esta a ras de suelo, pero con
# la inclinacion CONTENIDA: echar mucho el tronco adelante saca la cabeza por delante del pecho y la
# silueta pasa a leerse como un ganso (ver _pose_sigilo).
static func _pose_segar(t: float) -> Dictionary:
	var tor_keys := [[0.0, -0.40], [0.143, 0.05], [0.286, 0.40], [0.429, 0.60],
		[0.571, 0.55], [0.714, 0.15], [0.857, -0.30], [1.0, -0.40]]
	var der_keys := [[0.0, 0.85], [0.143, 0.95], [0.286, 1.05], [0.429, 1.10],
		[0.571, 1.08], [0.714, 0.95], [0.857, 0.82], [1.0, 0.85]]
	# LOS PIES JUNTOS (paso 0,10). Las piernas son rigidas, no hay rodilla que doblar: lo unico que dice
	# "agachado" es la silueta aplastada, y con las piernas abiertas (0,34) eso se leia como una ZANCADA,
	# alguien corriendo. Juntas y bien aplastado (0,78) es una sentadilla.
	return {"brazo_der": SpriteLienzo.tramos(t, der_keys), "brazo_izq": 0.80,
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"agacha": 0.78, "inclina": 0.20, "paso": 0.10}


# ------------------------------------------------------------
#  LAS HABILIDADES A DOS MANOS (martillo y mandoble en el mapa, 24/09)
# ------------------------------------------------------------
# EL ARMA EN ALTO, cargando (Martillo de guerra, Tajo del verdugo: "que mantenga el martillo en alto
# hasta que golpea el suelo"). Los dos brazos arriba y un poco atras, el pecho abierto y los pies
# plantados; respira despacio para que se vea vivo mientras espera su turno. Un pelo de 'rumbo' para
# que el arma no quede de canto mirando al sur.
static func _pose_en_alto(t: float) -> Dictionary:
	return {"brazo_der": 4.03 + 0.04 * sin(TAU * t), "brazo_izq": 4.03 + 0.04 * sin(TAU * t),
		"inclina": -0.06, "agacha": 0.14, "bote": 0.25 * sin(TAU * t), "paso": 0.18, "rumbo": 0.35,
		"junta": 1.0}


# EL TAJO QUE BAJA DE ARRIBA: sale de 'en_alto' (su fotograma 0 es esa pose), coge un pelo mas de aire
# y lo baja todo de golpe hasta el suelo, "pum". Se queda ABAJO, cargado: no se recompone (eso lo hace
# la guardia al acabar el gesto), porque un golpe asi no rebota.
static func _pose_tajo_2m(t: float) -> Dictionary:
	# La bajada repartida en VARIOS fotogramas (de lado se veia arriba-detras y al siguiente ya en el
	# suelo), y cayendo a TU DERECHA (rumbo) para que al norte no se esconda detras del cuerpo.
	# Por ENCIMA de la cabeza (ver _pose_golpe_2m): de 4.03 (= en_alto) baja pasando por pi.
	var brazo_keys := [[0.0, 4.03], [0.15, 4.25], [0.32, 3.6], [0.45, 3.0], [0.57, 2.4],
		[0.68, 1.8], [0.78, 1.5], [1.0, 1.45]]
	var incl_keys := [[0.0, -0.06], [0.15, -0.14], [0.62, 0.36], [1.0, 0.32]]
	var agacha_keys := [[0.0, 0.14], [0.15, 0.10], [0.62, 0.34], [1.0, 0.30]]
	var avance_keys := [[0.0, 0.0], [0.15, -0.6], [0.62, 2.6], [1.0, 2.2]]
	var rumbo_keys := [[0.0, 0.35], [0.6, 0.85], [1.0, 0.8]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"rumbo": SpriteLienzo.tramos(t, rumbo_keys), "paso": 0.2, "junta": 1.0}


# CLAVAR EL MARTILLO A TUS PIES (el Temblor, su dibujo del 23/09: el mango vertical y la cabeza en el
# suelo). Lo sube y lo hunde de canto delante de los pies, agachandose con el: los brazos acaban casi
# colgando, asi que el eje del arma (hombro -> mano) apunta al suelo.
static func _pose_clavar(t: float) -> Dictionary:
	# Lo SUBE POR DELANTE hasta arriba y lo hunde otra vez por delante (nunca por abajo-atras).
	var brazo_keys := [[0.0, 0.40], [0.25, 2.6], [0.4, 2.9], [0.52, 2.2], [0.62, 1.4],
		[0.72, 0.5], [0.8, 0.22], [1.0, 0.2]]
	var agacha_keys := [[0.0, 0.10], [0.4, 0.05], [0.72, 0.40], [1.0, 0.38]]
	var incl_keys := [[0.0, 0.06], [0.25, -0.12], [0.72, 0.30], [1.0, 0.28]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	# Clavado a TU DERECHA (rumbo): delante de los pies, mirando al norte, quedaba escondido detras.
	return {"brazo_der": b, "brazo_izq": b,
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys), "paso": 0.22, "rumbo": 0.8, "junta": 1.0}


# EL MOLINETE: la espada EXTENDIDA DELANTE, a dos manos y un pelo por debajo de la horizontal, las
# piernas abiertas. Solo la postura: el giro (dos vueltas) lo da el juego pasando por las ocho
# direcciones, asi la cara y el orden de las piezas estan bien en cada una.
static func _pose_molinete(_t: float) -> Dictionary:
	return {"brazo_der": 1.3, "brazo_izq": 1.3, "agacha": 0.18, "inclina": 0.10, "paso": 0.24,
		"junta": 1.0}


# EL SEGAR: el arma extendida al frente y baja, y el TRONCO la barre (torsion, como talar): primero
# hacia TU derecha y luego de vuelta a la izquierda. Dos barridos, uno por golpe.
static func _pose_barrido_2m(t: float) -> Dictionary:
	var tor_keys := [[0.0, -1.0], [0.4, 1.0], [0.5, 1.05], [0.9, -1.0], [1.0, -1.0]]
	return {"brazo_der": 1.25, "brazo_izq": 1.25,
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"agacha": 0.24, "inclina": 0.14, "paso": 0.24, "junta": 1.0}


# EL GRITO DE GUERRA: levanta el arma a dos manos, echa el pecho atras y aguanta TEMBLANDO mientras
# grita.
static func _pose_grito(t: float) -> Dictionary:
	var brazo_keys := [[0.0, 0.40], [0.35, 2.9], [1.0, 2.9]]
	var incl_keys := [[0.0, 0.08], [0.35, -0.22], [1.0, -0.20]]
	var tiembla: float = 0.0 if t < 0.35 else 0.35 * sin(t * 40.0)
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"bote": tiembla, "agacha": 0.10, "paso": 0.25, "junta": 1.0}


# ------------------------------------------------------------
#  EL HACHA GRANDE (24/09): "el hacha hace golpes LATERALES" (el jefe). Parten todas de la guardia a dos
#  manos (guardia_2m: brazos a 0.40, junta) y los barridos los da el TRONCO (torsion), como el Segar.
# ------------------------------------------------------------
# LA HENDEDURA: sube el hacha por encima de la cabeza desde la guardia y la baja de golpe al suelo
# delante, y ahi se queda, hundida (como el tajo_2m, pero sin venir de la carga).
static func _pose_hendedura_2m(t: float) -> Dictionary:
	var brazo_keys := [[0.0, 0.40], [0.3, 3.9], [0.42, 4.1], [0.52, 3.3], [0.6, 2.2], [0.66, 1.6],
		[0.75, 1.42], [1.0, 1.45]]
	var incl_keys := [[0.0, 0.10], [0.42, -0.14], [0.66, 0.38], [1.0, 0.34]]
	var agacha_keys := [[0.0, 0.22], [0.42, 0.10], [0.66, 0.36], [1.0, 0.32]]
	var avance_keys := [[0.0, 0.0], [0.42, -0.8], [0.66, 2.4], [1.0, 2.0]]
	var rumbo_keys := [[0.0, 0.0], [0.42, 0.3], [0.66, 0.85], [1.0, 0.8]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"rumbo": SpriteLienzo.tramos(t, rumbo_keys), "paso": 0.26, "junta": 1.0}


# EL HACHAZO BRUTAL: se arma a la IZQUIERDA con todo el tronco torcido y el hacha un pelo alzada, y la
# suelta de lado a lado: lenta al arrancar, rapidisima al final (como su media luna, que va a s^2), y
# SE CLAVA al otro lado, quieta, antes de recomponerse. El barrido empieza en 0,45 (su impacto: el
# efecto sale en el golpe y le llega a cada uno al pasar).
static func _pose_hachazo_2m(t: float) -> Dictionary:
	var tor_keys := [[0.0, 0.0], [0.35, -1.3], [0.45, -1.35], [0.55, -0.95], [0.62, -0.1], [0.70, 1.25],
		[0.88, 1.25], [1.0, 1.0]]
	var brazo_keys := [[0.0, 0.40], [0.35, 1.7], [0.45, 1.75], [0.70, 1.3], [0.88, 1.25], [1.0, 1.2]]
	var incl_keys := [[0.0, 0.10], [0.45, -0.04], [0.70, 0.30], [1.0, 0.24]]
	var agacha_keys := [[0.0, 0.22], [0.45, 0.20], [0.70, 0.34], [1.0, 0.30]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys), "paso": 0.32, "junta": 1.0}


# LA CARNICERIA: tres barridos (dcha, izda, dcha) y ninguno limpio: cada uno a una altura (como sus tres
# medias lunas, que van a 4, 11 y 6,5 de alto) y el cuerpo dando tumbos entre ellos. Cada golpe cae al
# ACABAR su barrido, a 0,2 s uno de otro (CombatFX.T_ENCADENADO): en 0,3 / 0,55 / 0,8 de la animacion.
static func _pose_carniceria_2m(t: float) -> Dictionary:
	var tor_keys := [[0.0, 0.0], [0.19, -1.05], [0.30, 1.05], [0.44, 1.0], [0.55, -1.05], [0.69, -1.0],
		[0.80, 1.05], [0.9, 0.9], [1.0, 0.5]]
	var brazo_keys := [[0.0, 0.40], [0.19, 1.2], [0.30, 1.15], [0.44, 1.65], [0.55, 1.55], [0.69, 1.3],
		[0.80, 1.35], [1.0, 1.1]]
	var incl_keys := [[0.0, 0.10], [0.30, 0.28], [0.44, 0.10], [0.55, 0.30], [0.69, 0.14], [0.80, 0.32],
		[1.0, 0.24]]
	var avance_keys := [[0.0, 0.0], [0.30, 1.2], [0.44, 0.4], [0.55, 1.6], [0.69, 0.8], [0.80, 2.0],
		[1.0, 1.4]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"agacha": 0.26, "paso": 0.30, "junta": 1.0}


# EL DESGARRO: "extender hacia delante y luego tirar hacia nosotros" (el jefe). Echa el hacha atras un
# momento, la LANZA al frente estirandose entero (el cuerpo se va detras del arma) y, enganchado, TIRA:
# se echa hacia atras, el hacha baja y se recoge hacia el. El golpe (y el tiron) en 0,5: con el brazo
# estirado del todo, justo cuando engancha.
static func _pose_gancho_2m(t: float) -> Dictionary:
	var brazo_keys := [[0.0, 0.40], [0.2, 0.9], [0.38, 1.45], [0.5, 1.5], [0.68, 0.95], [0.82, 0.7],
		[1.0, 0.6]]
	var avance_keys := [[0.0, 0.0], [0.2, -1.0], [0.38, 3.4], [0.5, 3.8], [0.68, -1.4], [0.82, -1.8],
		[1.0, -1.2]]
	var incl_keys := [[0.0, 0.10], [0.2, -0.04], [0.45, 0.40], [0.5, 0.42], [0.68, -0.20], [0.82, -0.24],
		[1.0, -0.10]]
	var agacha_keys := [[0.0, 0.22], [0.45, 0.14], [0.68, 0.36], [1.0, 0.30]]
	var tor_keys := [[0.0, 0.0], [0.2, 0.25], [0.5, -0.1], [0.75, 0.35], [1.0, 0.2]]
	var b: float = SpriteLienzo.tramos(t, brazo_keys)
	return {"brazo_der": b, "brazo_izq": b,
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"torsion": SpriteLienzo.tramos(t, tor_keys), "paso": 0.34, "junta": 1.0}


# LA MIRADA ASESINA (Sed de sangre): no ataca. Baja la cabeza y se ENCORVA hacia delante como quien va a
# embestir, da medio paso, aprieta el hacha (la baja y la recoge) y RESPIRA fuerte, con un temblor de
# rabia contenida. Que no se quede tieso mirando (lo pidio el jefe). En guardia de dos manos todo el rato.
static func _pose_mirada(t: float) -> Dictionary:
	# Encorvado LO JUSTO: mas, y la cabeza (que es enorme) baja y tapa el hacha de la guardia.
	var incl_keys := [[0.0, 0.10], [0.3, 0.22], [0.85, 0.21], [1.0, 0.12]]
	var agacha_keys := [[0.0, 0.22], [0.3, 0.32], [0.85, 0.31], [1.0, 0.24]]
	var avance_keys := [[0.0, 0.0], [0.3, 1.3], [0.85, 1.2], [1.0, 0.2]]
	# A la altura de la guardia: mas abajo el hacha se escondia detras de las piernas.
	var brazo_keys := [[0.0, 0.40], [0.3, 0.46], [0.85, 0.46], [1.0, 0.40]]
	# La respiracion (dos golpes de aire) y el temblor, solo mientras aguanta encorvado.
	var dentro: float = clampf((t - 0.25) / 0.1, 0.0, 1.0) * clampf((0.95 - t) / 0.1, 0.0, 1.0)
	var respira: float = 0.5 * absf(sin(TAU * t * 2.0))
	var tiembla: float = 0.18 * sin(t * 55.0)
	var b: float = SpriteLienzo.tramos(t, brazo_keys) + 0.03 * sin(t * 55.0) * dentro
	return {"brazo_der": b, "brazo_izq": b,
		"inclina": SpriteLienzo.tramos(t, incl_keys) + 0.03 * respira * dentro,
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"bote": (respira + tiembla) * dentro, "paso": 0.36, "junta": 1.0,
		"eje_2m": Mod._TPosesGuardias.GUARDIA_EJE_FRENTE}


# EXTRAER EL CRISTAL. De rodillas (mas bajo que segar: el cuerpo esta tirado en el suelo), el tronco
# echado sobre el cadaver y la izquierda apoyada en el. La derecha sube el cuchillo y lo mete de arriba
# abajo, en corto: es trabajo fino, no una puñalada. Un pelo de 'rumbo' hacia la camara para que la
# mano del cuchillo no quede tapada detras de la cabeza.
static func _pose_extraer(t: float) -> Dictionary:
	# RECORRIDO GRANDE (de 2,15 a 0,55): el cuchillo va en la linea del antebrazo -- no hay muñeca que
	# doblar --, asi que lo unico que lo hace bajar a cortar es el brazo entero bajando. Con un vaiven
	# corto (0,7-1,4) el cuchillo se quedaba casi en horizontal y parecia que APUNTABA al cadaver.
	var der_keys := [[0.0, 0.62], [0.143, 1.15], [0.286, 1.75], [0.429, 2.15],
		[0.571, 2.05], [0.714, 1.30], [0.857, 0.55], [1.0, 0.62]]
	var incl_keys := [[0.0, 0.28], [0.429, 0.20], [0.857, 0.32], [1.0, 0.28]]
	return {"brazo_der": SpriteLienzo.tramos(t, der_keys), "brazo_izq": 0.95,
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"agacha": 0.86, "paso": 0.08, "rumbo": 0.30}
