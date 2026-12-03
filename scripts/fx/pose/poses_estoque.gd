# ============================================================
# ESTOQUE, DEFENSAS Y MUERTE: el fondo, estocadas, finta, pinchazo, ponerse en guardia, defensas, encaje y muerte
# (tema de pose_jugador.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const _TPosesGuardias = preload("res://scripts/fx/pose/poses_guardias.gd")   # guardias y desenvainar
const Mod = preload("res://scripts/fx/pose_jugador.gd")


# ------------------------------------------------------------
#  EL ESTOQUE (24/09). SU REFERENCIA (esgrima): la guardia de ataque es el EN GARDE -- de perfil, rodillas
#  flexionadas y piernas abiertas, el brazo del arma ESTIRADO al frente con la punta ADELANTE y un pelo
#  arriba, y la otra mano ALZADA DETRAS de la cabeza. La estocada es el FONDO: la pierna de delante sale,
#  la de atras se estira, el brazo llega entero y la mano de atras cae hacia atras. La DEFENSIVA (En
#  guardia) es mas BAJA y con el estoque PEGADO al cuerpo, la hoja en diagonal delante del pecho.
#  El estoque no va a dos manos: la izquierda va libre (o con escudo/varita).
# ------------------------------------------------------------
const ESTOQUE_EJE := Vector3(0.0, 1.0, 0.22)           # la punta al frente y un pelo arriba
const ESTOQUE_EJE_DEF := Vector3(0.10, 0.70, 0.70)     # pegada: en diagonal, adelante y arriba
const ESTOQUE_EJE_ALTO := Vector3(0.05, 0.15, 1.0)     # en vertical delante de la cara (el saludo)


# EL FONDO (la estocada de siempre): recoge un pelo, y la pierna de delante SALE con el brazo llegando
# entero; la de atras se estira, el tronco se echa encima y la mano de atras cae hacia atras. Aguanta un
# instante y vuelve a la guardia. Golpe en 0,5 (brazo estirado del todo).
static func _fondo(t: float, t_rec: float, t_imp: float, t_aguanta: float, hondo: float) -> Dictionary:
	var g: Dictionary = _TPosesGuardias._pose_guardia_estoque(0.0)
	var p: Dictionary = g.duplicate()
	var av_keys := [[0.0, 0.0], [t_rec, -1.5 * hondo], [t_imp, 7.0 * hondo], [t_aguanta, 6.4 * hondo], [1.0, 0.0]]
	var paso_keys := [[0.0, 0.45], [t_rec, 0.40], [t_imp, 0.95 + 0.15 * (hondo - 1.0)], [t_aguanta, 0.9], [1.0, 0.45]]
	var agacha_keys := [[0.0, 0.26], [t_rec, 0.22], [t_imp, 0.36], [t_aguanta, 0.36], [1.0, 0.26]]
	var incl_keys := [[0.0, 0.05], [t_rec, -0.04], [t_imp, 0.30], [t_aguanta, 0.28], [1.0, 0.05]]
	var brazo_keys := [[0.0, 1.35], [t_rec, 1.15 - 0.15 * (hondo - 1.0)], [t_imp, 1.57], [t_aguanta, 1.55], [1.0, 1.35]]
	var izq_keys := [[0.0, 3.7], [t_rec, 3.8], [t_imp, -0.9], [t_aguanta, -0.85], [1.0, 3.7]]
	var tor_keys := [[0.0, 0.55], [t_rec, 0.55 + 0.3 * hondo], [t_imp, 0.75], [t_aguanta, 0.72], [1.0, 0.55]]
	p["avance"] = SpriteLienzo.tramos(t, av_keys)
	p["paso"] = SpriteLienzo.tramos(t, paso_keys)
	p["agacha"] = SpriteLienzo.tramos(t, agacha_keys)
	p["inclina"] = SpriteLienzo.tramos(t, incl_keys)
	p["brazo_der"] = SpriteLienzo.tramos(t, brazo_keys)
	p["brazo_izq"] = SpriteLienzo.tramos(t, izq_keys)
	p["torsion"] = SpriteLienzo.tramos(t, tor_keys)
	p["bote"] = 0.0
	# En el fondo la hoja va recta, en la linea del brazo estirado.
	p["eje_der"] = ESTOQUE_EJE.lerp(Vector3(0.0, 1.0, 0.0), SpriteLienzo.tramos(t,
		[[0.0, 0.0], [t_imp, 1.0], [t_aguanta, 1.0], [1.0, 0.0]]))
	return p


static func _pose_estocada_estoque(t: float) -> Dictionary:
	return _fondo(t, 0.3, 0.5, 0.7, 1.0)


# LA PENETRANTE: el mismo fondo pero HONDO -- se recoge mas (el tronco se enrosca) y llega mas lejos. Golpe
# en 0,55, y aguanta estirado mas rato (la hoja atraviesa).
static func _pose_estocada_honda(t: float) -> Dictionary:
	return _fondo(t, 0.35, 0.55, 0.82, 1.3)


# LAS FINTAS: el AMAGO (medio fondo que se queda a medias y vuelve) y el fondo de verdad. Amago en 0,2,
# golpe en 0,62. Una por golpe (se repite, ver CombatTactico._REPITE_POR_GOLPE).
static func _pose_finta_estoque(t: float) -> Dictionary:
	if t < 0.38:
		# Medio fondo: sale hasta la mitad y se recoge.
		var u: float = t / 0.38
		var p: Dictionary = _fondo(0.5 * sin(PI * u) * 0.9, 0.3, 0.5, 0.7, 0.55)
		p["brazo_izq"] = 3.7
		return p
	return _fondo(0.3 + (t - 0.38) / 0.62 * 0.7, 0.3, 0.5, 0.7, 1.0)


# EL PINCHAZO de la Danza: sin fondo (las piernas ya van avanzando por la linea), solo el brazo que entra y
# sale rapido con el tronco detras. Golpe en 0,45.
static func _pose_pinchazo_estoque(t: float) -> Dictionary:
	var g: Dictionary = _TPosesGuardias._pose_guardia_estoque(0.0)
	var p: Dictionary = g.duplicate()
	p["brazo_der"] = SpriteLienzo.tramos(t, [[0.0, 1.35], [0.25, 1.15], [0.45, 1.6], [0.65, 1.55], [1.0, 1.35]])
	p["avance"] = SpriteLienzo.tramos(t, [[0.0, 0.0], [0.25, -0.6], [0.45, 2.4], [1.0, 0.0]])
	p["inclina"] = SpriteLienzo.tramos(t, [[0.0, 0.05], [0.45, 0.2], [1.0, 0.05]])
	p["torsion"] = SpriteLienzo.tramos(t, [[0.0, 0.55], [0.25, 0.75], [0.45, 0.6], [1.0, 0.55]])
	p["eje_der"] = ESTOQUE_EJE.lerp(Vector3(0.0, 1.0, 0.0), SpriteLienzo.tramos(t,
		[[0.0, 0.0], [0.45, 1.0], [0.65, 1.0], [1.0, 0.0]]))
	p["bote"] = 0.0
	return p


# PONERSE EN GUARDIA: sube la hoja en vertical delante de la cara (el saludo, el destello corre por ella en
# 0,4) y baja a la guardia DEFENSIVA, asentandose mas bajo. El ultimo fotograma ES la defensiva.
static func _pose_ponerse_en_guardia(t: float) -> Dictionary:
	var g: Dictionary = _TPosesGuardias._pose_guardia_estoque(0.0)
	var d: Dictionary = _TPosesGuardias._pose_guardia_estoque_def(0.0)
	var p: Dictionary = g.duplicate()
	p["brazo_der"] = SpriteLienzo.tramos(t, [[0.0, float(g["brazo_der"])], [0.4, 1.25], [0.6, 1.2],
		[1.0, float(d["brazo_der"])]])
	p["agacha"] = SpriteLienzo.tramos(t, [[0.0, float(g["agacha"])], [0.4, 0.2], [1.0, float(d["agacha"])]])
	p["paso"] = SpriteLienzo.tramos(t, [[0.0, float(g["paso"])], [0.6, 0.4], [1.0, float(d["paso"])]])
	p["inclina"] = SpriteLienzo.tramos(t, [[0.0, float(g["inclina"])], [0.4, 0.0], [1.0, float(d["inclina"])]])
	p["brazo_izq"] = SpriteLienzo.tramos(t, [[0.0, float(g["brazo_izq"])], [1.0, float(d["brazo_izq"])]])
	p["torsion"] = SpriteLienzo.tramos(t, [[0.0, float(g["torsion"])], [0.4, 0.3], [1.0, float(d["torsion"])]])
	var alto: float = SpriteLienzo.tramos(t, [[0.0, 0.0], [0.4, 1.0], [0.6, 1.0], [1.0, 0.0]])
	var fin: float = clampf((t - 0.6) / 0.4, 0.0, 1.0)
	p["eje_der"] = ESTOQUE_EJE.lerp(ESTOQUE_EJE_ALTO, alto) if t < 0.6 else ESTOQUE_EJE_ALTO.lerp(ESTOQUE_EJE_DEF, fin)
	p["bote"] = 0.0
	return p


# ------------------------------------------------------------
#  LA POSTURA DE DEFENSA (el Defender, 24/09). Todas BAJAS y cerradas, respirando despacio: esperan el
#  golpe. Una por combinacion de manos (la elige MunecoJugador._variante_defensa).
# ------------------------------------------------------------
# UNA MANO (espada, maza, puños...): el arma atravesada delante del pecho y la otra mano apoyando.
static func _pose_defensa_1m(t: float) -> Dictionary:
	return {"bote": 0.12 * sin(TAU * t), "agacha": 0.32, "paso": 0.42, "inclina": -0.04, "torsion": 0.3,
		"brazo_der": 1.45 + 0.02 * sin(TAU * t), "brazo_izq": 1.25, "junta_izq": 0.55,
		"eje_der": Vector3(-1.0, 0.25, 0.35)}


# CON ESCUDO: el escudo ARRIBA delante (a la altura de la cara), el hombro del escudo adelantado, agachado
# detras de el, y el arma recogida atras, lista.
static func _pose_defensa_escudo(t: float) -> Dictionary:
	return {"bote": 0.12 * sin(TAU * t), "agacha": 0.38, "paso": 0.5, "inclina": 0.08, "torsion": -0.25,
		"brazo_izq": 1.35 + 0.02 * sin(TAU * t), "junta_izq": 0.3,
		"brazo_der": 0.35, "eje_der": Vector3(0.0, 0.5, 0.85)}


# A DOS MANOS: el arma ATRAVESADA en horizontal delante del pecho, con las dos manos (parar con el astil
# o la hoja plana).
static func _pose_defensa_2m(t: float) -> Dictionary:
	return {"bote": 0.12 * sin(TAU * t), "agacha": 0.3, "paso": 0.45, "inclina": -0.03,
		"brazo_der": 1.5 + 0.02 * sin(TAU * t), "brazo_izq": 1.5 + 0.02 * sin(TAU * t), "junta": 1.0,
		"eje_2m": Vector3(-1.0, 0.15, 0.3)}


# LA DAGA (sola o dos): los brazos CRUZADOS delante del pecho con las hojas hacia fuera y arriba, en X.
static func _pose_defensa_daga(t: float) -> Dictionary:
	return {"bote": 0.12 * sin(TAU * t), "agacha": 0.36, "paso": 0.4, "inclina": 0.02, "torsion": 0.1,
		"brazo_der": 1.35 + 0.02 * sin(TAU * t), "brazo_izq": 1.35 + 0.02 * sin(TAU * t),
		"junta_der": 0.9, "junta_izq": 0.9,
		"eje_der": Vector3(-0.6, 0.3, 0.75), "eje_izq": Vector3(0.6, 0.3, 0.75)}


# EL ESTOQUE solo: parando con la hoja en VERTICAL delante (la mano a la altura del pecho, la punta
# arriba), de perfil y la mano de atras alzada, como en su guardia.
static func _pose_defensa_estoque(t: float) -> Dictionary:
	return {"bote": 0.12 * sin(TAU * t), "agacha": 0.34, "paso": 0.5, "inclina": -0.02, "torsion": 0.55,
		"brazo_der": 1.1 + 0.02 * sin(TAU * t), "junta_der": 0.4, "brazo_izq": 3.6,
		"eje_der": Vector3(0.15, 0.3, 1.0)}


# ENCAJAR UN GOLPE. Cuatro marcos, una direccion, y EMPEZANDO YA GOLPEADO: el frame 0 es el impacto,
# no la pose de reposo. Un golpe no tiene anticipacion, y con cuatro marcos un fotograma de espera
# se comeria la animacion entera.
#
# Se echa hacia atras y se encoge. Sin llegar a lo de la rata (que sale despedida porque pesa poco):
# el personaje encaja mucho durante un combate y una sacudida grande repetida veinte veces marea.
static func _pose_encaje(t: float) -> Dictionary:
	var retro_keys := [[0.0, 1.0], [0.34, 0.52], [0.67, 0.16], [1.0, 0.0]]
	var agacha_keys := [[0.0, 0.55], [0.34, 0.24], [0.67, 0.08], [1.0, 0.0]]
	var incl_keys := [[0.0, -0.38], [0.34, -0.16], [0.67, 0.06], [1.0, 0.0]]
	return {"avance": -SpriteLienzo.tramos(t, retro_keys) * 3.6,
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"brazo_der": -0.35 * SpriteLienzo.tramos(t, retro_keys),
		"brazo_izq": -0.35 * SpriteLienzo.tramos(t, retro_keys)}


# MORIRSE. Ocho marcos en UNA direccion (en combate se te ve de frente).
#
# Se desploma HACIA ATRAS girando sobre los pies, no rueda de costado como la rata: una persona que
# cae se va para atras. Y con un rebote al tocar el suelo -- sin el, la vuelta se lee como el giro de
# una maquina y no como un cuerpo que se cae.
#
# Y GIRA A PERFIL MIENTRAS CAE ('rumbo'). Es la trampa de camara que descubrio la rata y que hay que
# repetir aqui: de frente, el eje sobre el que te desplomas apunta justo a la camara, asi que la
# vuelta no cambia la silueta -- el muerto salia igual que el vivo, solo que mas bajo. Puesto de
# lado, la caida se ve.
static func _pose_muerte(t: float) -> Dictionary:
	# El ultimo valor es 1.0, o sea NOVENTA GRADOS CLAVADOS: acaba tumbado de espaldas, plano. Iba a
	# 1.40 (126 grados, pasado de largo y boca abajo) y eso no se lee como un cuerpo caido sino como
	# un cuerpo doblado hacia atras. El respingo del principio y el rebote del final si se pasan a
	# proposito -- sin ellos la vuelta se lee como el giro de una maquina --, pero el reposo no.
	# EN NEGATIVO: hacia atras. Positivo seria caerse de bruces, y una persona a la que matan se va
	# para atras. El unico valor positivo es el respingo del principio (0.14), que es el ultimo
	# impulso hacia delante antes de venirse abajo.
	var caida_keys := [[0.0, 0.0], [0.14, 0.10], [0.30, -0.26], [0.48, -0.70],
		[0.66, -0.94], [0.80, -1.08], [0.90, -0.97], [1.0, -1.0]]
	# El apoyo es lo que hay que subirlo para que acabe TUMBADO SOBRE el suelo y no medio enterrado.
	# Va a mano y no calculado: lo que sobresale por abajo cambia de pieza segun el angulo.
	var apoyo_keys := [[0.0, 0.0], [0.14, 0.0], [0.30, 1.6], [0.48, 4.2],
		[0.66, 5.8], [0.80, 6.6], [0.90, 6.3], [1.0, 6.5]]
	var agacha_keys := [[0.0, 0.10], [0.14, 0.55], [0.30, 0.30], [0.48, 0.05], [1.0, 0.0]]
	var rumbo_keys := [[0.0, 0.0], [0.14, 0.12], [0.30, 0.48], [0.48, 0.82], [0.66, 0.96], [1.0, 1.0]]
	# Y SE RECOLOCA MIENTRAS CAE, que no es un adorno sino lo que hace que quepa en el lienzo.
	#
	# El giro es sobre los PIES, asi que al acabar tumbado la cabeza queda a la altura entera del
	# cuerpo -- 60 unidades, o sea 52 celdas -- de un solo lado del origen, mientras que a cada lado
	# solo hay medio lienzo. El cadaver se salia por la izquierda y se le cortaba la cabeza en seco
	# (lo caza el validador de recortes del horno, que es de donde salio esto).
	#
	# Se podia arreglar agrandando el lienzo, pero el lienzo lo pagan las ~35 capas y su coste va con
	# el CUADRADO del lado. Desplazar el cuerpo media longitud segun se tumba cuesta un numero y
	# ademas se ve mejor: un cuerpo que se desploma no se queda con los pies clavados donde estaban.
	var avance_keys := [[0.0, 0.0], [0.30, 2.4], [0.48, 9.7], [0.66, 18.6], [1.0, 26.6]]
	# Los brazos se quedan flojos: dejan de acompañar en cuanto empieza la caida.
	var flojo: float = 1.0 - clampf(t * 2.0, 0.0, 1.0)
	return {"caida": SpriteLienzo.tramos(t, caida_keys) * PI * 0.5,
		"avance": SpriteLienzo.tramos(t, avance_keys),
		"apoyo": SpriteLienzo.tramos(t, apoyo_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"rumbo": SpriteLienzo.tramos(t, rumbo_keys) * PI * 0.5,
		"brazo_der": -0.45 * (1.0 - flojo), "brazo_izq": -0.32 * (1.0 - flojo),
		"paso": 0.22 * flojo}
