# ============================================================
# MONTAR EL ESQUELETO: montar las piezas, codos y giros de los miembros
# (tema de pose_jugador.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/pose_jugador.gd")


# ============================================================
#  LAS MEDIDAS DEL CUERPO, EN REPOSO Y MIRANDO AL SUR
# ============================================================
# Estos son los puntos que publica 'esqueleto', y por tanto el contrato con las capas: una hombrera
# se cuelga de HOMBRO y una bota de PIE. Cambiar un numero de aqui mueve el cuerpo Y todo lo que
# lleve puesto a la vez, que es justo lo que se quiere.
#
# EL REPARTO ES CABEZON, no anatomico, y esta MEDIDO de las referencias (ver dev_medir_ref.gd):
#
#     cabeza 43%   ·   tronco 22%   ·   piernas 35%
#
# LAS PIERNAS SON LA MITAD DEL CUERPO, y eso es lo que se hacia mal: estaban en el 25% con un tronco
# del 33%, o sea justo al reves, y el personaje salia rechoncho -- una cabeza enorme sobre un barril
# con dos muñones. En este estilo el tronco es CORTO y las piernas LARGAS. Es la proporcion de las referencias del
# genero, y no es un capricho de estilo -- a este tamaño de pixel la cabeza es lo unico que
# identifica al personaje desde arriba, asi que darle sitio a ella y quitarselo al tronco es repartir
# los pixeles donde se miran.

const PIE_X := 3.0                                  # separacion de cada pie respecto al eje
const PIE := Vector3(PIE_X, 1.2, 2.4)
const RODILLA := Vector3(PIE_X, 0.0, 12.0)
const TORSO := Vector3(0.0, 0.0, 28.5)
# LOS HOMBROS VAN JUSTO POR FUERA DEL ANCHO DEL PECHO, y esto ESTUVO AL REVES.
#
# La version anterior los metia DENTRO (4.9 de hombro contra 5.1 de medio pecho) para que los brazos
# no salieran como dos apendices pegados de canto. Lo que conseguia de verdad era que el brazo del
# fondo quedara ENTERRADO en la elipse del tronco: en reposo no se veia, y al andar iba asomando un
# trozo distinto en cada fotograma. El sintoma no se parecia a la causa -- se leia como "el brazo de
# atras cambia de largo", cuando lo que cambiaba era cuanto se lo tragaba el pecho.
#
# Con el hombro un pelin por fuera del pecho (9.8 contra 8.8 de CuerpoSprites.R_TORSO.x), el brazo
# asoma SIEMPRE por el costado y su longitud visible deja de depender de la pose. Lo que hacia falta
# para poder permitirselo era el tamaño: a 37 unidades ese margen medio era medio pixel y no separaba
# nada.
const HOMBRO := Vector3(9.8, 0.0, 32.5)
const CODO := Vector3(10.2, 0.8, 26.5)
# La mano en reposo cae por delante del cuerpo, no pegada al muslo: es de donde cuelga el arma, y
# pegada al costado el arma se metia DENTRO de la pierna en cuanto el personaje se giraba de lado.
#
# PERO EL BRAZO TIENE QUE ROZAR EL CUERPO. Una persona lleva los brazos con un dedo de aire entre el
# codo y el costado, y eso, dibujado, es UN PIXEL de fondo entre el brazo y el tronco -- o sea un
# brazo suelto flotando al lado del personaje. No hay termino medio a esta escala: o toca o esta
# despegado. Asi que la mano va mas metida de lo que estaria en una persona de verdad.
#
# Y "casi toca" ES ESTAR DESPEGADO, con un sintoma que no se parece a la causa: la mano cae a la
# altura de la CADERA, que es la parte estrecha del tronco, asi que quedaba un hueco de menos de un
# pixel entre las dos. Lo que se veia no era un hueco sino UNA MOTA OSCURA en cada cadera -- porque
# 'contornear' rodea de borde todo agujero, y un agujero de un pixel es un punto negro. Parecian dos
# lunares simetricos y eran dos manos sin agarrar.
const MANO := Vector3(8.6, 2.6, 21.5)
# Donde quedan las manos con 'junta' = 1: juntas en el mango, a un pelo del centro.
const JUNTA_X := 1.4
# EL CUELLO ES CASI TODO INTERIOR: solo asoman dos unidades entre el pecho y la barbilla.
#
# ASOMABA SEIS Y ERA UN CUELLO DE JIRAFA. Los hombros estaban en 33 y la barbilla en 39,4, o sea que
# entre los dos quedaba una columna de 5,6 de ancho por 6,4 de alto: sobre un cuerpo de 60, eso es la
# mitad del tronco. En este estilo la cabeza se apoya CASI ENCIMA de los hombros -- basta con que se
# vea la juntura para que no parezca clavada.
#
# Ojo con pasarse al otro lado: puesto donde estaria en una persona, el cuello se quedaba a seis
# centesimas del pecho -- solidos en el papel, un pixel de aire en la pantalla --, y al correr, con
# el tronco inclinado, ese pixel se abria y la cabeza se iba flotando. Sale en el validador de islas
# del horno como un trozo suelto, que es la cabeza entera. Tiene que SOLAPAR, no rozar.
const CUELLO := Vector3(0.0, 0.0, 34.0)
const CABEZA := Vector3(0.0, 0.5, 47.2)
# LA CABEZA SE LLEVA EL 43% DEL ALTO. Una persona de verdad es un septimo; esto son DOS CABEZAS Y
# MEDIA de cuerpo, o sea proporcion de muñeco. Es deliberado y por tres motivos que apuntan al mismo
# sitio:
#   * es lo que IDENTIFICA al personaje en el mapa, donde de un vistazo solo se ve la coronilla;
#   * es donde va TU IMAGEN (ver MunecoJugador.poner_cara), y en un circulo pequeño no se ve nada;
#   * es donde ira el pelo y el casco, que es de donde sacan su silueta los personajes de este
#     estilo -- en las referencias, el volumen de la cabeza es sobre todo PELO.
#
# EL 43% NO ES A OJO: ESTA MEDIDO. Se pasaron cuatro hojas de referencia del estilo que se busca
# (cuerpos base desnudos, sin pelo ni ropa) y se midieron una a una:
#
#     vista        alto    ancho   cabeza
#     3/4          60 px   25 px    42%
#     de frente    63 px   31 px    43%
#     de perfil    54 px   24 px    43%
#     de frente    51 px   28 px    47%
#
# Antes esto estaba en el 35%, con el razonamiento de que las referencias llegan al 40% "porque
# incluyen el PELO" y aqui el pelo no existe todavia. Era falso, y medirlo lo dejo claro: esas
# referencias son cuerpos DESNUDOS y aun asi van al 43%. El pelo suma volumen por encima, no
# sustituye a la cabeza.
#
# Moraleja para la proxima: una referencia se MIDE (ver dev_medir_ref.gd), no se estima mirandola.
#
# Y es lo que permite que el cuerpo entero sea mas pequeño sin perder nada (ver ALTO_MUNDO): la
# cabeza a 12 de radio sobre 60 es MAS grande en pixeles que la de 9.2 sobre 74.
const CABEZA_R := 12.8                              # 47.2 + 12.8 = 60.0, o sea ALTO_MUNDO

# Nombres de los puntos que publica 'esqueleto'. Van como StringName y no como texto suelto para
# que una errata sea un fallo al momento y no un punto en el (0,0,0) -- que es lo que se ve cuando
# una hombrera aparece flotando a los pies del personaje.
const P_PIE_IZQ := &"pie_izq"
const P_PIE_DER := &"pie_der"
const P_RODILLA_IZQ := &"rodilla_izq"
const P_RODILLA_DER := &"rodilla_der"
const P_CADERA := &"cadera"
const P_TORSO := &"torso"
const P_CODO_IZQ := &"codo_izq"
const P_CODO_DER := &"codo_der"
const P_MANO_IZQ := &"mano_izq"
const P_CUELLO := &"cuello"
const P_CABEZA := &"cabeza"
# LA NUCA: la cabeza, pero por DETRAS. No es una parte del cuerpo que dibuje nadie -- es un punto de
# ANCLAJE, y existe por una razon muy concreta.
#
# Una capa se ordena delante o detras del cuerpo por la profundidad de su ancla (ver
# MunecoJugador._ordenar), y la cabeza esta en x=0, y=0.5: su profundidad es casi cero en las ocho
# direcciones, asi que quien cuelgue de ella se ordena por el redondeo. Eso vale para lo que va
# PEGADO al craneo (el casquete del pelo, y manda su z a mano), pero no para lo que CUELGA: una
# melena tiene que irse por la espalda cuando miras de frente y verse encima cuando miras de espaldas.
# Colgandola de aqui, esa regla sale sola y sin un caso por direccion.
#
# La querran tambien la capucha y el casco con cola, y por eso vive en el esqueleto y no calculada a
# ojo dentro de una capa: el esqueleto es el contrato.
const P_NUCA := &"nuca"


# ============================================================
#  LAS OCHO DIRECCIONES
# ============================================================
# Mismo orden y mismos vectores que los bichos: 0=S 1=SE 2=E 3=NE 4=N 5=NW 6=W 7=SW. No es una
# copia por comodidad -- el jugador y el enemigo se cruzan en el mapa y tienen que mirarse a la
# cara, asi que la convencion es del JUEGO. Quien traduzca un Vector2 a un indice debe usar
# SpriteLienzo.dir8, que es la unica funcion que lo hace.
const DIR_VECS := [
	Vector2(0, 1), Vector2(0.7, 0.7), Vector2(1, 0), Vector2(0.7, -0.7),
	Vector2(0, -1), Vector2(-0.7, -0.7), Vector2(-1, 0), Vector2(-0.7, 0.7),
]


# El esqueleto a partir de una pose ya calculada. Separado de 'esqueleto' para que el visor pueda
# pedir poses a medias (con la 't' en un valor cualquiera) sin pasar por la rejilla de fotogramas.
static func montar(pose: Dictionary, dir: int, esc: float = 1.0) -> Dictionary:
	var agacha: float = float(pose.get("agacha", 0.0))
	# LOS MIEMBROS SE MUEVEN EN ANGULO, EN RADIANES, Y NO EN DISTANCIA.
	#
	# El primer intento balanceaba los brazos moviendo la MANO hacia delante y hacia atras. Parece lo
	# mismo y no lo es: el hombro se queda donde esta, asi que adelantar la mano cuatro unidades
	# ALARGA el brazo y atrasarla lo encoge. Andando de lado se veia clarisimo -- un brazo un 16% mas
	# largo que el otro, y el adelantado casi tan largo como una pierna. Girando sobre el hombro la
	# longitud se conserva sola, no hay nada que compensar, y de propina la mano describe un arco y
	# sube un poco al final del recorrido, que es lo que hace de verdad un brazo.
	#
	# Positivo = hacia DELANTE, igual que 'inclina' y 'caida'. Las piernas, lo mismo sobre la cadera.
	var paso: float = float(pose.get("paso", 0.0))
	var brazo: float = float(pose.get("brazo", 0.0))
	var brazo_der: float = float(pose.get("brazo_der", brazo))
	var brazo_izq: float = float(pose.get("brazo_izq", -brazo))
	var bote: float = float(pose.get("bote", 0.0))
	var avance: float = float(pose.get("avance", 0.0))
	var inclina: float = float(pose.get("inclina", 0.0))
	var caida: float = float(pose.get("caida", 0.0))
	var apoyo: float = float(pose.get("apoyo", 0.0))
	# LAS DOS MANOS EN EL MANGO (24/09). Los brazos son rigidos y solo giran adelante-atras, asi que cada
	# mano se queda delante de SU hombro, a un palmo de la otra: el arma a dos manos, colgada del punto
	# medio, flotaba en el aire entre las dos ("las armas vuelan", el jefe). 'junta' (0..1) lleva las
	# manos (y medio codo) hacia el centro, hasta agarrar el mismo mango.
	var junta: float = clampf(float(pose.get("junta", 0.0)), 0.0, 1.0)

	# AGACHARSE encoge en vertical y ensancha, como cualquier cuerpo que se comprime. El tope de 1.0
	# es duro a proposito: por encima la altura se vuelve negativa y las piezas dejan de pintarse SIN
	# DAR ERROR -- el personaje desaparece a trozos. Es el mismo agujero que ya se documento en la
	# rata, y aqui se cierra en vez de dejarlo a la buena fe de quien escriba una pose.
	agacha = clampf(agacha, 0.0, 1.0)
	var alto: float = 1.0 - 0.34 * agacha
	var ancho: float = 1.0 + 0.10 * agacha

	# --- Los puntos en reposo, ya con el balanceo de brazos y piernas ---
	# Las piernas van en contrafase entre si, y los brazos en contrafase con las piernas: es lo que
	# hace que andar se lea como andar y no como un muñeco deslizandose.
	var p: Dictionary = {}
	p[P_CADERA] = Mod._TProyeccion.CADERA
	p[P_TORSO] = TORSO
	p[P_CUELLO] = CUELLO
	p[P_CABEZA] = CABEZA
	# Detras de la cabeza, a ocho decimos de su radio: lo justo para que su profundidad tenga SIGNO
	# claro en las ocho direcciones (ver P_NUCA). No se dibuja nada ahi.
	p[P_NUCA] = CABEZA - Vector3(0.0, CABEZA_R * 0.8, 0.0)

	# LOS BRAZOS: giran RIGIDOS sobre su hombro. Rigidos (codo y mano giran lo mismo) y no articulados
	# porque a este tamaño de pixel un codo doblado son dos celdas de diferencia que nadie ve, y a
	# cambio la longitud queda garantizada por construccion en vez de depender de que los numeros
	# cuadren. Un brazo que cambia de largo es lo primero que se nota, y no hay forma de no verlo una
	# vez visto.
	for lado in 2:
		var s: float = 1.0 if lado == 0 else -1.0          # 0 = izquierdo (+x), 1 = derecho (-x)
		var a: float = brazo_izq if lado == 0 else brazo_der
		var hombro := Vector3(s * HOMBRO.x, HOMBRO.y, HOMBRO.z)
		p[Mod._TProyeccion.P_HOMBRO_IZQ if lado == 0 else Mod._TProyeccion.P_HOMBRO_DER] = hombro
		p[P_CODO_IZQ if lado == 0 else P_CODO_DER] = _girar_miembro(
			Vector3(s * CODO.x, CODO.y, CODO.z), hombro, a)
		p[P_MANO_IZQ if lado == 0 else Mod._TProyeccion.P_MANO_DER] = _girar_miembro(
			Vector3(s * MANO.x, MANO.y, MANO.z), hombro, a)
		# 'abre_izq' / 'abre_der' (25/09): el brazo gira TAMBIEN en horizontal sobre el hombro (positivo = la
		# mano hacia FUERA de su lado, negativo = cruza por delante del cuerpo). Sin esto la unica forma de
		# llevar la mano de lado era la torsion del tronco, y un tajo de 120 grados se quedaba en 40: la mano
		# de delante no barria nada ("el brazo se mueve a lo mucho 40 y el ataque es de ciento y pico").
		var ab: float = float(pose.get("abre_izq" if lado == 0 else "abre_der", 0.0))
		if not is_zero_approx(ab):
			for pk in [P_CODO_IZQ if lado == 0 else P_CODO_DER, P_MANO_IZQ if lado == 0 else Mod._TProyeccion.P_MANO_DER]:
				p[pk] = _girar_xy(p[pk], hombro, -s * ab)
		# 'junta_izq' / 'junta_der': lo mismo pero de UNA mano (la guardia de la daga recoge la izquierda
		# junto al pecho y deja la derecha estirada).
		var jn: float = clampf(float(pose.get("junta_izq" if lado == 0 else "junta_der", junta)), 0.0, 1.0)
		if jn > 0.0:
			var mn: Vector3 = p[P_MANO_IZQ if lado == 0 else Mod._TProyeccion.P_MANO_DER]
			var cd: Vector3 = p[P_CODO_IZQ if lado == 0 else P_CODO_DER]
			mn.x = lerpf(mn.x, s * JUNTA_X, jn)
			cd.x = lerpf(cd.x, s * HOMBRO.x * 0.55, jn * 0.6)
			p[P_MANO_IZQ if lado == 0 else Mod._TProyeccion.P_MANO_DER] = mn
			p[P_CODO_IZQ if lado == 0 else P_CODO_DER] = cd
		# 'mano_izq_en' / 'mano_der_en' (03/10, el arco y la ballesta): la mano A ESE PUNTO, doblando el codo. Tensar
		# un arco es llevar la mano a la cara, y con el brazo rigido no llega. El codo sale hacia 'codo_*_hacia' (por
		# defecto, hacia fuera y abajo) y los dos tramos guardan su largo. Las demas poses no lo usan.
		var k_en: String = "mano_izq_en" if lado == 0 else "mano_der_en"
		if pose.has(k_en):
			var hacia: Vector3 = pose.get("codo_izq_hacia" if lado == 0 else "codo_der_hacia", Vector3(s, 0.0, -0.6))
			var ik: Array = _codo_hacia(hombro, pose[k_en], hacia)
			p[P_CODO_IZQ if lado == 0 else P_CODO_DER] = ik[0]
			p[P_MANO_IZQ if lado == 0 else Mod._TProyeccion.P_MANO_DER] = ik[1]

	# LAS PIERNAS: lo mismo sobre la cadera de su lado. Y aqui la rotacion trae de regalo algo que
	# antes habia que falsear a mano: el pie SUBE al final de la zancada, porque va por un arco y no
	# por una linea recta. Estaba puesto con un 'maxf(0, paso) * 1.5' que era justo eso, aproximado.
	for lado in 2:
		var s2: float = 1.0 if lado == 0 else -1.0
		var a2: float = paso if lado == 0 else -paso
		var cad := Vector3(s2 * PIE_X, 0.0, Mod._TProyeccion.CADERA.z)
		p[P_RODILLA_IZQ if lado == 0 else P_RODILLA_DER] = _girar_miembro(
			Vector3(s2 * RODILLA.x, RODILLA.y, RODILLA.z), cad, a2)
		p[P_PIE_IZQ if lado == 0 else P_PIE_DER] = _girar_miembro(
			Vector3(s2 * PIE.x, PIE.y, PIE.z), cad, a2)

	# --- Puntos de anclaje del ARMA ---
	# Van AQUI, antes del bucle de deformaciones de abajo, para que hereden inclina / caida /
	# ancho / alto / avance como cualquier otro punto: una espada envainada tiene que tumbarse con
	# el cadaver, no quedarse flotando de pie. La empuñadura cae dentro del puño (un pelo adelante y
	# abajo); la "punta" es un punto en la direccion del antebrazo -> de ahi saca la capa hacia
	# donde mira la hoja. Envainadas: a la cadera de su lado y a la espalda para las de dos manos.
	p[Mod._TProyeccion.P_EMPUNADURA_IZQ] = p[P_MANO_IZQ] + Vector3(0.0, 1.0, -0.6)
	p[Mod._TProyeccion.P_EMPUNADURA_DER] = p[Mod._TProyeccion.P_MANO_DER] + Vector3(0.0, 1.0, -0.6)
	var _d_izq: Vector3 = (p[P_MANO_IZQ] - p[P_CODO_IZQ])
	var _d_der: Vector3 = (p[Mod._TProyeccion.P_MANO_DER] - p[P_CODO_DER])
	_d_izq = _d_izq.normalized() if _d_izq.length() > 0.01 else Vector3(0.0, 1.0, -0.3)
	_d_der = _d_der.normalized() if _d_der.length() > 0.01 else Vector3(0.0, 1.0, -0.3)
	p[Mod._TProyeccion.P_PUNTA_IZQ] = p[Mod._TProyeccion.P_EMPUNADURA_IZQ] + _d_izq * 4.0
	p[Mod._TProyeccion.P_PUNTA_DER] = p[Mod._TProyeccion.P_EMPUNADURA_DER] + _d_der * 4.0
	p[Mod._TProyeccion.P_CADERA_DER] = Vector3(-(PIE_X + 3.0), 1.5, Mod._TProyeccion.CADERA.z + 1.0)
	p[Mod._TProyeccion.P_CADERA_IZQ] = Vector3(PIE_X + 3.0, 1.5, Mod._TProyeccion.CADERA.z + 1.0)
	# A LA ESPALDA: la empuñadura asoma por encima del hombro derecho y la hoja cruza en diagonal
	# hacia la cadera izquierda. Recta y centrada quedaba escondida entre el cuerpo (delante) y el
	# pelo (mas delante todavia): no se veia por ningun lado.
	p[Mod._TProyeccion.P_ESPALDA] = Vector3(-4.0, -4.0, 34.0)
	p[Mod._TProyeccion.P_ESPALDA_PUNTA] = p[Mod._TProyeccion.P_ESPALDA] + Vector3(9.0, 0.0, -22.0)

	# --- Deformaciones que afectan al cuerpo entero ---
	# INCLINARSE es una vuelta del TRONCO sobre la cadera; CAERSE es una vuelta de TODO sobre los
	# pies. Son dos cosas distintas y por eso son dos parametros: al correr se echa el pecho adelante
	# pero los pies siguen en el suelo, y al morir se desploma el conjunto.
	#
	# Que el jugador se caiga girando sobre el eje IZQUIERDA-DERECHA (o sea, hacia delante o hacia
	# atras) y no sobre el eje morro-cola como la rata no es un capricho: una persona se desploma, no
	# rueda de costado. Y encima sale mas barato -- no hace falta intercambiar los radios de las
	# elipses, que es de donde salen la mitad de los fallos raros de la rata patas arriba.
	for k in p.keys():
		var v: Vector3 = p[k]
		if not is_zero_approx(inclina) and v.z > Mod._TProyeccion.CADERA.z:
			v = _girar_yz(v, Mod._TProyeccion.CADERA, inclina)
		if not is_zero_approx(caida):
			v = _girar_yz(v, Vector3.ZERO, caida)
		# El estirado y el achatado van DESPUES de las vueltas. Al reves, agacharse mientras caes
		# aplastaba el cuerpo en el eje equivocado y el cadaver salia con las piernas mas cortas que
		# los brazos.
		v = Vector3(v.x * ancho, v.y, v.z * alto)
		v.y += avance
		v.z += bote + apoyo
		p[k] = v

	# El giro en planta: la direccion, mas el rumbo extra que pide la muerte (ver _pose_muerte).
	var ang: float = DIR_VECS[dir].angle() - DIR_VECS[0].angle() + float(pose.get("rumbo", 0.0))

	# EL CADAVER SE PONE ATRAVESADO A LA CAMARA, SIEMPRE.
	#
	# Un cuerpo tumbado es una figura LARGA, y una figura larga que apunta a la camara desaparece: se
	# proyecta sobre si misma y queda un monton corto y vertical. Con el cadaver eso no es que se vea
	# feo, es que MIENTE -- se leia como un personaje de pie, agachado. En dos de las ocho direcciones
	# el muerto parecia estar vivo.
	#
	# No hay ningun rumbo fijo que lo evite: gires lo que gires, con ocho direcciones a 45 grados
	# siempre hay dos que caen sobre el eje de la camara. Asi que el cadaver no hereda el giro de la
	# direccion: se le pone el angulo atravesado MAS CERCANO al que le tocaria, que conserva hacia que
	# lado tiene la cabeza (que es lo unico que se distingue de un cuerpo tirado) y garantiza que se
	# vea tumbado en las ocho.
	#
	# Ojo: esto NO se le aplica a 'muerte', que se ve caer entera en combate y necesita su rumbo
	# propio para que la caida se aprecie. Son la misma pose y dos problemas distintos.
	# El eje de delante del cuerpo, girado, es horizontal en pantalla cuando cos(ang) = 0, o sea con
	# ang = +90 o -90. Se coge el de los dos que caiga mas cerca del natural.
	if bool(pose.get("atravesado", false)):
		ang = PI * 0.5 if fposmod(ang, TAU) < PI else -PI * 0.5
	return {
		"puntos": p, "ang": ang, "dir": dir, "esc": esc, "pose": pose,
		"ancho": ancho, "alto": alto, "caida": caida,
		"torsion": float(pose.get("torsion", 0.0)),
		"origen": Mod.origen(esc), "u": Mod.u(esc), "lienzo": Mod.lienzo(esc),
	}


# Vuelta de un punto en el plano PROFUNDIDAD-ALTURA (los ejes Y y Z) alrededor de un pivote. Es
# "echarse hacia delante": el eje del giro es la linea que une los dos hombros.
#
# ANGULO POSITIVO = HACIA DELANTE, o sea hacia donde mira. El primer intento lo tenia al reves --
# la cuenta salio de copiar una rotacion estandar sin pensar que aqui +Y es "hacia donde mira" -- y
# el resultado fue que el personaje corria echado hacia ATRAS, con el pecho sacado. Se ve enseguida
# cuando lo sabes y no se ve en absoluto cuando no: parece una postura rara y no un signo cambiado.
# Lo mismo, pero para un MIEMBRO QUE CUELGA, y con el signo puesto del derecho.
#
# Existe por una trampa de signos que garantiza un fallo si no se le pone nombre: 'girar_yz' gira el
# cuerpo rigido alrededor del pivote, asi que un angulo positivo lleva hacia delante lo que esta
# ARRIBA del pivote (el tronco sobre la cadera, que es para lo que nacio). Un brazo cuelga POR
# DEBAJO del hombro, asi que ese mismo angulo positivo le manda la mano hacia ATRAS. Es correcto y
# es lo contrario de lo que espera quien escribe una pose.
#
# Aqui positivo = la mano o el pie van HACIA DELANTE, que es lo unico que se quiere pensar al
# escribir un ciclo de andar.
# EL CODO PARA LLEGAR A UN PUNTO (ver 'mano_*_en'): los dos tramos del brazo con su largo de siempre; si el
# punto no se alcanza, la mano se queda en la recta, lo mas cerca que llegue. Devuelve [codo, mano].
static func _codo_hacia(hombro: Vector3, destino: Vector3, hacia: Vector3) -> Array:
	var l1: float = (CODO - HOMBRO).length()
	var l2: float = (MANO - CODO).length()
	var d: Vector3 = destino - hombro
	var largo: float = clampf(d.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.05)
	var u: Vector3 = d.normalized() if d.length() > 0.01 else Vector3(0.0, 0.0, -1.0)
	var a: float = (l1 * l1 - l2 * l2 + largo * largo) / (2.0 * largo)
	var h: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var w: Vector3 = hacia - u * hacia.dot(u)
	w = w.normalized() if w.length() > 0.01 else Vector3(0.0, 0.0, -1.0)
	return [hombro + u * a + w * h, hombro + u * largo]


static func _girar_miembro(v: Vector3, pivote: Vector3, ang: float) -> Vector3:
	return _girar_yz(v, pivote, -ang)


# Vuelta en PLANTA (los ejes X e Y) alrededor de un pivote: la del brazo que barre en horizontal ('abre_*').
static func _girar_xy(v: Vector3, pivote: Vector3, ang: float) -> Vector3:
	var dx: float = v.x - pivote.x
	var dy: float = v.y - pivote.y
	var c: float = cos(ang)
	var s: float = sin(ang)
	return Vector3(pivote.x + dx * c - dy * s, pivote.y + dx * s + dy * c, v.z)


static func _girar_yz(v: Vector3, pivote: Vector3, ang: float) -> Vector3:
	var dy: float = v.y - pivote.y
	var dz: float = v.z - pivote.z
	var c: float = cos(ang)
	var s: float = sin(ang)
	return Vector3(v.x, pivote.y + dy * c + dz * s, pivote.z + dz * c - dy * s)
