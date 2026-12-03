# ============================================================
# PROYECTAR Y AGARRAR: poner, proyectar, cadenas, profundidad, angulos y como se agarran arma y escudo
# (tema de pose_jugador.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/pose_jugador.gd")


const CADERA := Vector3(0.0, 0.0, 24.0)             # el pivote de todo el tronco
const P_HOMBRO_IZQ := &"hombro_izq"
const P_HOMBRO_DER := &"hombro_der"
const P_MANO_DER := &"mano_der"

# LOS PUNTOS DEL ARMA. Solo anclaje, como la nuca: aqui no se dibuja ninguna espada -- eso es la
# capa ArmaSprites. Lo que vive aqui es DONDE se agarra el arma y HACIA DONDE apunta en este
# fotograma, para que la capa cuelgue su hoja de ahi sin recalcular la pose.
#
#   EMPUNADURA / PUNTA  el arma EMPUÑADA: la empuñadura cae dentro del puño y la "punta" es un
#                       punto de referencia en la direccion del antebrazo (la hoja apunta por ahi).
#   CADERA_DER/IZQ      el arma ENVAINADA al costado (las de una mano). La derecha del personaje
#                       es -X, ojo con el signo.
#   ESPALDA / ESPALDA_PUNTA   el arma colgada a la ESPALDA (las de dos manos): un punto detras del
#                       torso y su extremo lejano, para la direccion.
const P_EMPUNADURA_DER := &"empunadura_der"
const P_EMPUNADURA_IZQ := &"empunadura_izq"
const P_PUNTA_DER := &"punta_der"
const P_PUNTA_IZQ := &"punta_izq"
const P_CADERA_DER := &"cadera_der"
const P_CADERA_IZQ := &"cadera_izq"
const P_ESPALDA := &"espalda"
const P_ESPALDA_PUNTA := &"espalda_punta"


# ============================================================
#  COLOCAR UNA PIEZA (lo que usan TODAS las capas)
# ============================================================
# Coge un punto en el sistema del cuerpo, lo gira por la direccion y lo proyecta a la celda que le
# toca. Es el unico sitio donde se aplica la camara, asi que ninguna capa puede verse desde otro
# angulo que las demas.
#
#     pantalla_x = origen.x + x * u
#     pantalla_y = origen.y + (y * cos(45) - z * sin(45)) * u
#
# Ese "- z" es lo que pone la cabeza por encima de los pies y hace que de perfil se vea el COSTADO y
# no la planta. Es la misma proyeccion que los bichos, y tiene que serlo: comparten suelo.
#
# 'r' son los semiejes en unidades de mundo (x a lo ancho, y de FONDO, z de alto).
#
# LA FORMA GIRA, NO SOLO LA POSICION. Esto es lo que costo el primer intento entero: colocando la
# pieza en su sitio girado pero dibujandola siempre con los mismos radios, el pecho medida su ancho
# de frente TAMBIEN visto de perfil. Y como todas las piezas hacian lo mismo, el personaje salia
# igual de gordo mirara adonde mirara -- un bulto que no acababa de girar nunca, por mucho que los
# brazos y las piernas si se movieran.
#
# Se resuelve proyectando los TRES semiejes en vez de dos, que es lo que de verdad hace la camara:
#     horizontal = |(rx·cos, ry·sen)|          lo que la pieza ocupa a lo ancho de la pantalla
#     fondo      = |(rx·sen, ry·cos)|          lo que le queda de profundidad tras girar
#     vertical   = |(fondo·cos45, rz·sen45)|   profundidad aplastada + altura levantada
# De frente el pecho sale ancho, de perfil estrecho, y una esfera sale redonda mire por donde mire,
# que es la comprobacion de que la cuenta esta bien.
#
# Y sale ademas la elipse SIN GIRAR (los ejes son los de la rejilla), asi que entra por la ruta
# rapida por filas de SpriteLienzo.elipse. No es un detalle: la rata dejo medido que la ruta general
# multiplica por diez el tiempo de generar, y aqui hay ~35 capas que hornear.
#
# La sombra del suelo (rz = 0) sale correcta sola por la misma formula -- vertical = fondo·cos45 --,
# asi que no necesita ni un caso aparte ni una constante a ojo.
static func poner(piezas: Array, esq: Dictionary, local: Vector3, r: Vector3, tono: int,
		opts: Dictionary = {}) -> void:
	var pr: Dictionary = proyectar(esq, local, r, opts)
	piezas.append({
		"pos": pr["pos"], "radio": pr["radio"],
		"persp": 1.0, "tono": tono, "ang": 0.0, "gira_forma": false,
		"solo_sobre": opts.get("solo_sobre", []),
	})


# DONDE CAE EN PANTALLA un punto del cuerpo, y CUANTO OCUPA ahi. Devuelve {pos, radio} en CELDAS.
#
# Es la cuenta de arriba, sacada de 'poner' para poder preguntarla sin dibujar nada. La necesita
# MunecoJugador para pegar tu imagen a la cabeza: la cara no es una elipse horneada sino un PNG que
# se recoloca en el juego, asi que tiene que saber donde esta la cabeza en ESTE fotograma.
#
# Y esta separada en vez de copiada porque copiar la proyeccion es exactamente el fallo que la
# cabecera de este archivo dice que hay que evitar: dos versiones de la camara se separan en cuanto
# alguien toque una, y el sintoma seria que tu cara flota medio pixel por delante de tu cabeza en
# algunas direcciones y no en otras.
static func proyectar(esq: Dictionary, local: Vector3, r: Vector3,
		opts: Dictionary = {}) -> Dictionary:
	var org: Vector2 = esq["origen"]
	var uu: float = esq["u"]
	# 'z_torsion': la altura con la que se decide cuanto gira la pieza con la torsion. Por defecto la
	# suya; el ARMA EN LA MANO pasa la de las manos para girar ENTERA -- si no, el trozo del astil que
	# baja de la cadera giraba menos que el que agarras y el hacha salia doblada como un sable.
	var ang: float = ang_en(esq, float(opts.get("z_torsion", local.z)))
	var an: float = esq["ancho"]
	var al: float = esq["alto"]
	# 'en_suelo' se salta la altura: es para la sombra de contacto, que es una mancha en el suelo y
	# el suelo no se levanta cuando el personaje bota. Esa separacion entre el cuerpo que sube y la
	# sombra que se queda es justo lo que se lee como un salto.
	var en_suelo: bool = bool(opts.get("en_suelo", false))
	var gira: bool = bool(opts.get("gira", true))

	var plano := Vector2(local.x, local.y)
	var rot: Vector2 = plano.rotated(ang) if gira else plano
	var z: float = 0.0 if en_suelo else local.z

	var rx: float = r.x * an
	var ry: float = r.y
	var rz: float = r.z * al

	# AL CAERSE, EL RADIO TAMBIEN GIRA. Es la trampa que ya mordio en la rata y que aqui salio con el
	# cadaver partido en dos: los PUNTOS se tumban -- la cabeza se va al suelo, el cuello detras --,
	# pero si las elipses conservan el grosor que tenian de pie, el cuello sigue siendo una pieza
	# fina en el eje equivocado y deja de llegar de la cabeza al torso. Lo que se ve es un cuerpo
	# tirado y una cabeza suelta a un palmo, y no da ningun error: lo caza el validador de islas del
	# horno, que fue exactamente como aparecio.
	#
	# Lo que era ALTO pasa a ser FONDO y al reves, mezclado por el angulo de la caida. La inclinacion
	# del tronco NO entra aqui a proposito: como mucho son 15 grados y a esa escala no mueve ni un
	# pixel, mientras que meterla obligaria a saber que puntos giraron sobre la cadera y cuales no.
	var caida: float = float(esq.get("caida", 0.0))
	if not is_zero_approx(caida) and not en_suelo:
		var cc: float = cos(caida)
		var ss: float = sin(caida)
		var ry2: float = sqrt(ry * ry * cc * cc + rz * rz * ss * ss)
		var rz2: float = sqrt(ry * ry * ss * ss + rz * rz * cc * cc)
		ry = ry2
		rz = rz2

	var ca: float = cos(ang) if gira else 1.0
	var sa: float = sin(ang) if gira else 0.0
	var ex: float = sqrt(rx * rx * ca * ca + ry * ry * sa * sa)
	var fondo: float = sqrt(rx * rx * sa * sa + ry * ry * ca * ca)
	var ey: float = sqrt(fondo * fondo * SpriteLienzo.COS_CAM * SpriteLienzo.COS_CAM
		+ rz * rz * SpriteLienzo.SIN_CAM * SpriteLienzo.SIN_CAM)

	var sx: float = org.x + rot.x * uu
	var sy: float = org.y + (rot.y * SpriteLienzo.COS_CAM - z * SpriteLienzo.SIN_CAM) * uu
	return {
		"pos": Vector2(sx, sy),
		"radio": Vector2(maxf(0.02, ex * uu), maxf(0.02, ey * uu)),
	}


# Une dos puntos con una cadena de elipses. Es lo que dibuja un brazo, una pierna o la hoja de una
# espada, y esta aqui porque lo necesitan casi todas las capas.
#
# EL PASO TIENE QUE SER MENOR QUE EL GROSOR o la cadena sale a TROZOS SUELTOS flotando. Es la misma
# trampa que ya mordio en la cola de la rata, y el validador de islas de hornear_sprites.gd la caza,
# pero solo si alguien mira el aviso: mejor no meterla.
static func cadena(piezas: Array, esq: Dictionary, a: Vector3, b: Vector3, r0: float, r1: float,
		tono: int, opts: Dictionary = {}) -> void:
	var largo: float = a.distance_to(b)
	var pasos: int = maxi(2, int(ceil(largo / maxf(0.35, minf(r0, r1) * 0.85))))
	for i in pasos + 1:
		var f: float = float(i) / float(pasos)
		var r: float = lerpf(r0, r1, f)
		poner(piezas, esq, a.lerp(b, f), Vector3(r, r, r), tono, opts)


# La PROFUNDIDAD de un punto del cuerpo una vez girado: cuanto se aleja de la camara.
#
# ES LA RESPUESTA A LO DEL CASCO, y sale gratis. El compositor coge el punto del que cuelga cada
# capa, pregunta aqui y ordena. Lo que queda detras del torso se dibuja detras, sin una sola tabla
# de casos: de espaldas tu icono de la cara tiene profundidad negativa y no se dibuja; de frente la
# tiene positiva y se ve. Mirando al este, la mano izquierda (y el escudo con ella) se va detras del
# cuerpo sola.
static func profundidad(esq: Dictionary, punto: StringName) -> float:
	var p: Vector3 = esq["puntos"].get(punto, Vector3.ZERO)
	return profundidad_de(esq, p)


# Lo mismo para un punto suelto (p. ej. el MEDIO de un arma a dos manos, que no es un punto del esqueleto).
static func profundidad_de(esq: Dictionary, p: Vector3) -> float:
	return Vector2(p.x, p.y).rotated(ang_en(esq, p.z)).y


# EL GIRO EN PLANTA DE UNA PIEZA, contando la TORSION (girar el tronco sobre la cadera con los pies
# plantados: el hachazo lateral de 'talar').
#
# POR QUE AQUI Y NO GIRANDO LOS PUNTOS en 'montar', como 'inclina'. Porque el pecho es una ELIPSE ancha
# de hombro a hombro (CuerpoSprites.R_TORSO: 8,8 de ancho y 5,6 de fondo): girando solo los puntos, al
# torcer el tronco tres cuartos de vuelta los hombros se quedaban FUERA del pecho, que seguia de frente.
# Girando la pieza entera al proyectarla -- posicion Y forma --, el pecho, los brazos, la cabeza, el
# pelo, la armadura y el arma giran juntos, y sin tocar ni una capa: todas pasan por aqui.
#
# Cuanto gira cada pieza sale de su ALTURA: nada por debajo de la cadera (las piernas se quedan
# plantadas), todo por encima del pecho, y un tramo corto entre medias para que la cintura no se parta.
const TORSION_TRAMO := 4.5   # de la cadera (z 24) al pecho (z 28,5)

static func ang_en(esq: Dictionary, z: float) -> float:
	var ang: float = float(esq["ang"])
	var tor: float = float(esq.get("torsion", 0.0))
	if is_zero_approx(tor):
		return ang
	var base: float = CADERA.z * float(esq.get("alto", 1.0))
	return ang + tor * clampf((z - base) / TORSION_TRAMO, 0.0, 1.0)


# ============================================================
#  DONDE VA EL ARMA (lo unico que sabe de armas este archivo)
# ============================================================
# Devuelve donde se agarra el arma y hacia donde apunta, EN EL SISTEMA DEL CUERPO (sin girar por la
# direccion -- de eso se encarga 'poner' cuando la capa del arma coloca sus elipses).
#
#   mano:   0 = derecha, 1 = izquierda, 2 = las dos (arma a dos manos)
#   estado: "mano" (empuñada), "cadera" (envainada al costado), "espalda" (colgada a la espalda)
#
# 'atras' dice si el agarre queda por detras del cuerpo (para que la capa se ordene detras). La
# capa ArmaSprites es la unica que llama aqui.
static func agarre_arma(esq: Dictionary, mano: int, estado: String) -> Dictionary:
	var p: Dictionary = esq["puntos"]
	match estado:
		"cadera":
			var emp: Vector3 = p[P_CADERA_DER] if mano == 0 else p[P_CADERA_IZQ]
			# Empuñadura arriba, hoja cayendo por el muslo y un pelo hacia delante.
			return {"empunadura": emp, "eje": Vector3(0.0, 0.35, -1.0).normalized(), "atras": false}
		"espalda":
			return {"empunadura": p[P_ESPALDA],
				"eje": (p[P_ESPALDA_PUNTA] - p[P_ESPALDA]).normalized(), "atras": true}
		_:
			# "mano": empuñada. A dos manos el agarre es el punto medio de las dos manos, y el eje va
			# del HOMBRO derecho a la mano: la palanca larga (hombro->mano) barre un arco mucho mas
			# amplio que el antebrazo (codo->mano), asi el hachazo se lee de arriba abajo y no como un
			# meneo corto. Como brazo_izq == brazo_der en el golpe_2m, esa recta sigue pasando por los
			# dos puños, no se despega del astil.
			var pose_a: Dictionary = esq.get("pose", {})
			if mano == 2:
				# CON 'junta' en la pose (las anims hechas para dos manos y las guardias): el agarre va en
				# las manos de verdad -- juntas, su punto medio; separadas (guardia, 0), la DERECHA -- y el
				# eje sale del medio de los hombros, que es de donde tiran los dos brazos. 'eje_2m' lo fija
				# a mano (la guardia: el arma APOYADA EN EL HOMBRO, su boceto del 24/09). Sin 'junta' (las
				# faenas, ya aprobadas asi) se queda como estaba.
				# EL BASTON (26/09): las manos SEPARADAS en el palo. Va de la derecha hacia la izquierda (y la
				# cabeza, mas alla), y 'palo' es lo que asoma por detras de la derecha: asi pasa por las dos manos.
				if pose_a.has("palo"):
					var d_palo: Vector3 = p[P_EMPUNADURA_IZQ] - p[P_EMPUNADURA_DER]
					if d_palo.length() < 0.5:
						d_palo = Vector3(0.0, 0.3, 1.0)
					d_palo = d_palo.normalized()
					# En los golpes el palo va a donde diga 'eje_2m', por el MEDIO de las manos; 'eje_k' (0..1) mezcla
					# desde el de la guardia (el de las manos) para que no salte al empezar ni al acabar.
					var base_palo: Vector3 = p[P_EMPUNADURA_DER]
					var k_palo: float = clampf(float(pose_a.get("eje_k", 0.0)), 0.0, 1.0)
					if pose_a.has("eje_2m") and k_palo > 0.0:
						d_palo = d_palo.lerp((pose_a["eje_2m"] as Vector3).normalized(), k_palo).normalized()
						base_palo = base_palo.lerp(p[P_EMPUNADURA_DER].lerp(p[P_EMPUNADURA_IZQ], 0.5), k_palo)
					return {"empunadura": base_palo - d_palo * float(pose_a["palo"]), "eje": d_palo,
						"atras": false}
				var jun: float = float(pose_a.get("junta", -1.0))
				if jun >= 0.0:
					var agarre: Vector3 = p[P_EMPUNADURA_DER].lerp(p[P_EMPUNADURA_IZQ], 0.5 * jun)
					var hombros: Vector3 = (p[P_HOMBRO_DER] + p[P_HOMBRO_IZQ]) * 0.5
					var eje2: Vector3 = agarre - hombros
					if pose_a.has("eje_2m"):
						eje2 = pose_a["eje_2m"]
					return {"empunadura": agarre, "eje": eje2.normalized(), "atras": false}
				var medio: Vector3 = p[P_EMPUNADURA_DER].lerp(p[P_EMPUNADURA_IZQ], 0.5)
				return {"empunadura": medio,
					"eje": (p[P_MANO_DER] - p[P_HOMBRO_DER]).normalized(), "atras": false}
			var e: Vector3 = p[P_EMPUNADURA_DER] if mano == 0 else p[P_EMPUNADURA_IZQ]
			var pu: Vector3 = p[P_PUNTA_DER] if mano == 0 else p[P_PUNTA_IZQ]
			var eje1: Vector3 = (pu - e).normalized()
			# LA MUÑECA (24/09): el arma iba siempre en la linea del antebrazo, asi que con la mano a la
			# cintura la hoja apuntaba al suelo. 'muneca' la levanta hacia arriba (radianes): la guardia
			# de su boceto, la hoja en diagonal hacia arriba y hacia delante.
			# EL AGARRE AL REVES (la daga, 24/09): 'eje_der' / 'eje_izq' fijan hacia donde va la hoja de esa
			# mano, en el sistema del cuerpo (como 'eje_2m'). Hoja hacia abajo = la daga agarrada al reves.
			var clave_eje: String = "eje_der" if mano == 0 else "eje_izq"
			if pose_a.has(clave_eje):
				return {"empunadura": e, "eje": (pose_a[clave_eje] as Vector3).normalized(), "atras": false}
			var mu: float = float(pose_a.get("muneca", 0.0))
			if not is_zero_approx(mu):
				eje1 = Vector3(eje1.x, eje1.y * cos(mu) - eje1.z * sin(mu),
					eje1.z * cos(mu) + eje1.y * sin(mu)).normalized()
			return {"empunadura": e, "eje": eje1, "atras": false}


# Donde va el ESCUDO. Mismo espiritu que agarre_arma (mismas claves 'empunadura'/'eje', para poder
# reusar tal cual su interpolacion de 'sac' al desenvainar), pero mas simple: el escudo solo tiene
# dos sitios -- "espalda" (envainado, comparte P_ESPALDA con las armas a dos manos: nunca chocan,
# equipped_off es null si el arma principal es a dos manos) y "mano" (el antebrazo izquierdo,
# SIEMPRE -- un escudo nunca va en la mano principal). La capa EscudoSprites es la unica que llama
# aqui.
static func agarre_escudo(esq: Dictionary, estado: String) -> Dictionary:
	var p: Dictionary = esq["puntos"]
	if estado == "espalda":
		return {"empunadura": p[P_ESPALDA], "eje": (p[P_ESPALDA_PUNTA] - p[P_ESPALDA]).normalized()}
	# "mano": en el antebrazo, de pie sobre el (eje casi vertical, un pelo hacia delante).
	return {"empunadura": p[P_EMPUNADURA_IZQ], "eje": Vector3(0.0, 0.15, 1.0).normalized()}
