# ============================================================
# GUARDIAS Y DESENVAINAR: de una mano, a dos, la daga (tajos, puñalada, humo, veneno) y el estoque
# (tema de pose_jugador.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/pose_jugador.gd")


# EN GUARDIA: con el arma fuera pero sin atacar. Como el idle (respira) pero con los dos brazos
# recogidos en alto -- el derecho lleva el arma o es la mano principal del dual, el izquierdo
# equilibra o empuña la segunda. Un pelo agachado: peso repartido, listo para soltar el golpe.
#
# (Las de una mano siguen asi, sin tocar. La de las armas a dos manos hechas es _pose_guardia_2m. OJO al
# retocar un eje de arma: "hacia tu derecha" al ir al este es hacia la camara, que baja en pantalla lo
# que "hacia arriba" sube -- se anulan y el arma se queda en un muñon.)

static func _pose_guardia(t: float) -> Dictionary:
	return {"bote": 0.30 * sin(TAU * t),
		"brazo_der": -0.55 + 0.05 * sin(TAU * t),
		"brazo_izq": -0.30 + 0.05 * sin(TAU * t),
		"inclina": 0.08, "agacha": 0.10}


# LA GUARDIA DEL MANDOBLE (24/09, su referencia: un espadachin en guardia baja): PIERNAS ABIERTAS, las
# DOS MANOS JUNTAS en el mango delante de la cadera y la hoja en DIAGONAL hacia delante y hacia arriba,
# apuntando al rival. La MISMA para el martillo ("lo mismo exactamente pero con un martillo").
# MunecoJugador cambia 'guardia*' por 'guardia_2m*' cuando se lleva uno de los dos.
const GUARDIA_EJE_FRENTE := Vector3(0.35, 0.55, 0.85)

static func _pose_guardia_2m(t: float) -> Dictionary:
	return {"bote": 0.25 * sin(TAU * t), "brazo_der": 0.40 + 0.03 * sin(TAU * t),
		"brazo_izq": 0.40 + 0.03 * sin(TAU * t), "inclina": 0.10, "agacha": 0.22, "paso": 0.30,
		"junta": 1.0, "eje_2m": GUARDIA_EJE_FRENTE}


static func _pose_guardia_2m_and(t: float) -> Dictionary:
	return {"paso": 0.10 + 0.40 * sin(TAU * t), "bote": 0.45 * absf(sin(TAU * t)),
		"brazo_der": 0.40 + 0.04 * sin(TAU * t), "brazo_izq": 0.40 + 0.04 * sin(TAU * t),
		"inclina": 0.12, "agacha": 0.18, "junta": 1.0, "eje_2m": GUARDIA_EJE_FRENTE}


static func _pose_guardia_2m_cor(t: float) -> Dictionary:
	return {"paso": 0.55 * sin(TAU * t), "bote": 0.95 * absf(sin(TAU * t)),
		"brazo_der": 0.40 + 0.06 * sin(TAU * t), "brazo_izq": 0.40 + 0.06 * sin(TAU * t),
		"inclina": 0.24, "agacha": 0.12, "junta": 1.0, "eje_2m": GUARDIA_EJE_FRENTE}


# ANDAR CON EL ARMA FUERA. El ciclo de piernas de andar, pero los brazos NO bracean sueltos: se
# quedan recogidos en la guardia mientras las piernas hacen su trabajo.
static func _pose_guardia_and(t: float) -> Dictionary:
	return {"paso": 0.40 * sin(TAU * t), "bote": 0.55 * absf(sin(TAU * t)),
		"brazo_der": -0.55 + 0.10 * sin(TAU * t),
		"brazo_izq": -0.30 + 0.10 * sin(TAU * t),
		"inclina": 0.10, "agacha": 0.06}


# CORRER CON EL ARMA FUERA.
static func _pose_guardia_cor(t: float) -> Dictionary:
	return {"paso": 0.60 * sin(TAU * t), "bote": 1.05 * absf(sin(TAU * t)),
		"brazo_der": -0.60 + 0.12 * sin(TAU * t),
		"brazo_izq": -0.35 + 0.12 * sin(TAU * t),
		"inclina": 0.24, "agacha": 0.10}


# SACAR EL ARMA. Cinco marcos: la mano va al costado (o por encima del hombro, para el arma a la
# espalda), agarra y tira hasta dejarla en guardia. 'sacando' (0..1) se lo pasa a la capa del arma
# para que interpole el agarre entre "envainada" y "en mano" -- el hueso no sabe de armas, solo
# publica el reloj.
# SACAR EL MARTILLO O EL MANDOBLE DE LA ESPALDA y quedarse en guardia. La derecha sube por delante hasta
# por encima del hombro (4.0 = atras-arriba, ver el arco de _pose_golpe_2m), agarra el mango, y lo trae
# por encima y por delante hasta la guardia; la izquierda se une al mango al final (junta). El ultimo
# fotograma ES _pose_guardia_2m(0): sin eso el arma daba un salto al pasar a la guardia.
static func _pose_desenvainar_2m(t: float) -> Dictionary:
	var fin: Dictionary = _pose_guardia_2m(0.0)
	var der_keys := [[0.0, 0.15], [0.3, 3.3], [0.45, 3.5], [0.75, 1.3], [1.0, float(fin["brazo_der"])]]
	var izq_keys := [[0.0, 0.10], [0.6, 0.25], [1.0, float(fin["brazo_izq"])]]
	var junta_keys := [[0.0, 0.0], [0.7, 0.0], [1.0, 1.0]]
	var agacha_keys := [[0.0, 0.08], [1.0, float(fin["agacha"])]]
	var paso_keys := [[0.0, 0.0], [1.0, float(fin["paso"])]]
	var incl_keys := [[0.0, 0.04], [0.45, -0.06], [1.0, float(fin["inclina"])]]
	return {"brazo_der": SpriteLienzo.tramos(t, der_keys),
		"brazo_izq": SpriteLienzo.tramos(t, izq_keys),
		"junta": SpriteLienzo.tramos(t, junta_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"paso": SpriteLienzo.tramos(t, paso_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"bote": float(fin.get("bote", 0.0)) * t,
		"eje_2m": fin["eje_2m"],
		# El arma se queda en la espalda hasta que la mano llega (t ~ 0.4) y de ahi viaja a la guardia.
		# Hasta entonces -1 = envainada de verdad: solo se ve de espaldas (con 0 se pintaba siempre, y
		# mirando al sur salia cruzada por DELANTE del pecho).
		"sacando": -1.0 if t < 0.4 else clampf((t - 0.4) / 0.6, 0.0, 1.0)}


static func _pose_desenvainar(t: float) -> Dictionary:
	var brazo_keys := [[0.0, 0.15], [0.35, 0.55], [0.60, -0.20], [1.0, -0.55]]
	var izq_keys := [[0.0, 0.0], [0.50, 0.10], [1.0, -0.30]]
	var incl_keys := [[0.0, 0.0], [0.40, 1.0], [1.0, 0.4]]
	return {"brazo_der": SpriteLienzo.tramos(t, brazo_keys),
		"brazo_izq": SpriteLienzo.tramos(t, izq_keys),
		"inclina": 0.06 + 0.06 * SpriteLienzo.tramos(t, incl_keys),
		"agacha": 0.10, "sacando": t}


# ------------------------------------------------------------
#  LA DAGA (24/09). Su guardia es la de SU REFERENCIA: el brazo del arma ESTIRADO al frente a la altura del
#  pecho, puño cerrado, y la daga agarrada AL REVES (la hoja sale por debajo del puño, hacia abajo y hacia
#  dentro, cruzando por delante del cuerpo). La otra mano, recogida junto al pecho; con dos dagas lleva la
#  segunda IGUAL, al reves. MunecoJugador cambia 'guardia*' por 'guardia_daga*' si llevas daga.
# ------------------------------------------------------------
const DAGA_EJE_DER := Vector3(0.55, 0.30, -0.78)    # al reves: abajo, hacia dentro y un pelo al frente
const DAGA_EJE_IZQ := Vector3(-0.50, 0.35, -0.80)

static func _pose_guardia_daga(t: float) -> Dictionary:
	return {"bote": 0.25 * sin(TAU * t),
		"brazo_der": 1.30 + 0.04 * sin(TAU * t), "brazo_izq": 0.85 + 0.04 * sin(TAU * t),
		"junta_izq": 0.75, "inclina": 0.12, "agacha": 0.20, "paso": 0.32, "torsion": 0.20,
		"eje_der": DAGA_EJE_DER, "eje_izq": DAGA_EJE_IZQ}


static func _pose_guardia_daga_and(t: float) -> Dictionary:
	return {"paso": 0.10 + 0.40 * sin(TAU * t), "bote": 0.45 * absf(sin(TAU * t)),
		"brazo_der": 1.30 + 0.05 * sin(TAU * t), "brazo_izq": 0.85 + 0.05 * sin(TAU * t),
		"junta_izq": 0.75, "inclina": 0.14, "agacha": 0.16, "torsion": 0.20,
		"eje_der": DAGA_EJE_DER, "eje_izq": DAGA_EJE_IZQ}


static func _pose_guardia_daga_cor(t: float) -> Dictionary:
	return {"paso": 0.58 * sin(TAU * t), "bote": 0.95 * absf(sin(TAU * t)),
		"brazo_der": 1.20 + 0.08 * sin(TAU * t), "brazo_izq": 0.85 + 0.08 * sin(TAU * t),
		"junta_izq": 0.75, "inclina": 0.26, "agacha": 0.10, "torsion": 0.15,
		"eje_der": DAGA_EJE_DER, "eje_izq": DAGA_EJE_IZQ}


# SACAR LA DAGA de la cadera y quedarse en su guardia: la mano baja al costado, agarra y la saca de un tiron
# llevandola al frente. El ultimo fotograma ES _pose_guardia_daga(0) (sin salto al pasar a la guardia).
static func _pose_desenvainar_daga(t: float) -> Dictionary:
	var fin: Dictionary = _pose_guardia_daga(0.0)
	var der_keys := [[0.0, 0.15], [0.35, -0.10], [0.55, 0.30], [1.0, float(fin["brazo_der"])]]
	var izq_keys := [[0.0, 0.10], [0.35, -0.10], [0.6, 0.40], [1.0, float(fin["brazo_izq"])]]
	var jun_keys := [[0.0, 0.0], [0.6, 0.2], [1.0, float(fin["junta_izq"])]]
	var agacha_keys := [[0.0, 0.08], [0.35, 0.14], [1.0, float(fin["agacha"])]]
	var paso_keys := [[0.0, 0.0], [1.0, float(fin["paso"])]]
	var tor_keys := [[0.0, 0.0], [1.0, float(fin["torsion"])]]
	var incl_keys := [[0.0, 0.04], [0.35, 0.14], [1.0, float(fin["inclina"])]]
	return {"brazo_der": SpriteLienzo.tramos(t, der_keys),
		"brazo_izq": SpriteLienzo.tramos(t, izq_keys),
		"junta_izq": SpriteLienzo.tramos(t, jun_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"paso": SpriteLienzo.tramos(t, paso_keys),
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"bote": float(fin.get("bote", 0.0)) * t,
		# En la cadera hasta que la mano llega (0,35); de ahi viaja al puño, ya al reves.
		"eje_der": DAGA_EJE_DER, "eje_izq": DAGA_EJE_IZQ,
		"sacando": -1.0 if t < 0.35 else clampf((t - 0.35) / 0.65, 0.0, 1.0)}


# EL TAJO DE LA DAGA: corto, de revés, desde la guardia. Se arma cruzando el brazo hacia dentro (el
# tronco se tuerce) y lo suelta de lado a lado con el cuerpo detras. Golpe en 0,45. Con la IZQUIERDA es
# el espejo: el brazo recogido se estira al soltar (junta_izq baja) y el tronco va al otro lado.
static func _pose_tajo_daga(t: float, izq: bool) -> Dictionary:
	var g: Dictionary = _pose_guardia_daga(0.0)
	var s: float = -1.0 if izq else 1.0
	var tor_keys := [[0.0, 0.20], [0.3, 0.20 - 0.9 * s], [0.45, 0.20 + 0.25 * s], [0.62, 0.20 + 0.8 * s],
		[1.0, 0.20]]
	var brazo_keys := [[0.0, 1.30], [0.3, 1.05], [0.45, 1.55], [0.62, 1.45], [1.0, 1.30]]
	var izq_keys := [[0.0, 0.85], [0.3, 0.70], [0.45, 1.50], [0.62, 1.40], [1.0, 0.85]]
	var jun_keys := [[0.0, 0.75], [0.3, 0.85], [0.45, 0.25], [0.62, 0.30], [1.0, 0.75]]
	var av_keys := [[0.0, 0.0], [0.3, -0.6], [0.45, 2.0], [0.62, 1.4], [1.0, 0.0]]
	var incl_keys := [[0.0, 0.12], [0.3, 0.06], [0.45, 0.26], [1.0, 0.12]]
	var p: Dictionary = g.duplicate()
	p["torsion"] = SpriteLienzo.tramos(t, tor_keys)
	p["avance"] = SpriteLienzo.tramos(t, av_keys)
	p["inclina"] = SpriteLienzo.tramos(t, incl_keys)
	p["bote"] = 0.0
	if izq:
		p["brazo_izq"] = SpriteLienzo.tramos(t, izq_keys)
		p["junta_izq"] = SpriteLienzo.tramos(t, jun_keys)
	else:
		p["brazo_der"] = SpriteLienzo.tramos(t, brazo_keys)
	return p


# EL TAJO DE DESAPARECER: el mismo, pero la otra mano esta LIBRE (su daga, envainada: ver
# ArmaSprites._ANIM_SOLO_DER) y cuelga suelta, agachado dentro del humo.
static func _pose_tajo_daga_solo(t: float) -> Dictionary:
	var p: Dictionary = _pose_tajo_daga(t, false)
	p["brazo_izq"] = 0.25
	p["junta_izq"] = 0.0
	p["agacha"] = 0.34
	return p


# LA ESTOCADA: echa el brazo atras recogiendo la daga y la LANZA al frente con todo el cuerpo detras. La
# hoja gira del agarre al reves a apuntar al frente justo al estirarse (una puñalada no se da de revés).
# Golpe en 0,5, con el brazo estirado del todo.
const DAGA_EJE_FRENTE_DER := Vector3(0.12, 1.0, 0.05)
const DAGA_EJE_FRENTE_IZQ := Vector3(-0.12, 1.0, 0.05)

static func _pose_punalada_daga(t: float, izq: bool) -> Dictionary:
	var g: Dictionary = _pose_guardia_daga(0.0)
	var s: float = -1.0 if izq else 1.0
	var brazo_keys := [[0.0, 1.30], [0.35, 0.80], [0.5, 1.62], [0.7, 1.55], [1.0, 1.30]]
	var izq_keys := [[0.0, 0.85], [0.35, 0.55], [0.5, 1.62], [0.7, 1.55], [1.0, 0.85]]
	var jun_keys := [[0.0, 0.75], [0.35, 0.60], [0.5, 0.35], [0.7, 0.35], [1.0, 0.75]]
	var av_keys := [[0.0, 0.0], [0.35, -1.6], [0.5, 4.2], [0.7, 3.6], [1.0, 0.0]]
	var incl_keys := [[0.0, 0.12], [0.35, -0.02], [0.5, 0.38], [0.7, 0.32], [1.0, 0.12]]
	var tor_keys := [[0.0, 0.20], [0.35, 0.20 - 0.5 * s], [0.5, 0.20 + 0.35 * s], [1.0, 0.20]]
	# Cuanto apunta al frente la hoja: nada en la guardia, entera en la estocada.
	var giro: float = SpriteLienzo.tramos(t, [[0.0, 0.0], [0.35, 0.3], [0.45, 1.0], [0.72, 1.0], [1.0, 0.0]])
	var p: Dictionary = g.duplicate()
	p["avance"] = SpriteLienzo.tramos(t, av_keys)
	p["inclina"] = SpriteLienzo.tramos(t, incl_keys)
	p["torsion"] = SpriteLienzo.tramos(t, tor_keys)
	p["bote"] = 0.0
	if izq:
		p["brazo_izq"] = SpriteLienzo.tramos(t, izq_keys)
		p["junta_izq"] = SpriteLienzo.tramos(t, jun_keys)
		p["eje_izq"] = DAGA_EJE_IZQ.lerp(DAGA_EJE_FRENTE_IZQ, giro)
	else:
		p["brazo_der"] = SpriteLienzo.tramos(t, brazo_keys)
		p["eje_der"] = DAGA_EJE_DER.lerp(DAGA_EJE_FRENTE_DER, giro)
	return p


# LA BOMBA DE HUMO (Desaparecer): la izquierda va al cinto (con dos dagas, la suya se queda envainada:
# ArmaSprites._ANIM_SOLO_DER), coge la bomba, la echa atras y la estrella contra el suelo a tus pies,
# agachandose. El golpe (la bomba toca el suelo y revienta) en 0,62; de ahi se queda agachado, que es
# cuando empiezan las puñaladas.
static func _pose_lanzar_humo(t: float) -> Dictionary:
	var g: Dictionary = _pose_guardia_daga(0.0)
	var izq_keys := [[0.0, 0.85], [0.2, -0.05], [0.42, -0.75], [0.55, 0.55], [0.62, 0.95], [0.8, 0.5],
		[1.0, 0.25]]
	var jun_keys := [[0.0, 0.75], [0.2, 0.0], [1.0, 0.0]]
	var agacha_keys := [[0.0, 0.20], [0.42, 0.18], [0.62, 0.38], [1.0, 0.34]]
	var incl_keys := [[0.0, 0.12], [0.42, 0.02], [0.62, 0.34], [1.0, 0.26]]
	var tor_keys := [[0.0, 0.20], [0.42, 0.45], [0.62, -0.15], [1.0, 0.0]]
	var p: Dictionary = g.duplicate()
	p["brazo_izq"] = SpriteLienzo.tramos(t, izq_keys)
	p["junta_izq"] = SpriteLienzo.tramos(t, jun_keys)
	p["agacha"] = SpriteLienzo.tramos(t, agacha_keys)
	p["inclina"] = SpriteLienzo.tramos(t, incl_keys)
	p["torsion"] = SpriteLienzo.tramos(t, tor_keys)
	p["bote"] = 0.0
	return p


# EL FILO EMPONZOÑADO: sube la daga delante del pecho con la hoja cruzada y la otra mano pasa DOS veces
# por el filo (el frasco). Sin golpe: el veneno sale en 0,3 (ver IMPACTO_ANIM_MAPA).
static func _pose_afilar_veneno(t: float) -> Dictionary:
	var g: Dictionary = _pose_guardia_daga(0.0)
	var der_keys := [[0.0, 1.30], [0.2, 1.05], [0.85, 1.05], [1.0, 1.30]]
	var pasa: float = sin(clampf((t - 0.2) / 0.65, 0.0, 1.0) * TAU * 2.0)
	var p: Dictionary = g.duplicate()
	p["brazo_der"] = SpriteLienzo.tramos(t, der_keys)
	p["eje_der"] = DAGA_EJE_DER.lerp(Vector3(0.9, 0.35, 0.1), SpriteLienzo.tramos(t,
		[[0.0, 0.0], [0.2, 1.0], [0.85, 1.0], [1.0, 0.0]]))
	var dentro: float = SpriteLienzo.tramos(t, [[0.0, 0.0], [0.2, 1.0], [0.85, 1.0], [1.0, 0.0]])
	p["brazo_izq"] = lerpf(0.85, 1.0 + 0.18 * pasa, dentro)
	p["junta_izq"] = lerpf(0.75, 0.95 - 0.25 * absf(pasa), dentro)
	p["inclina"] = 0.16
	p["bote"] = 0.0
	return p

static func _pose_guardia_estoque(t: float) -> Dictionary:
	return {"bote": 0.2 * sin(TAU * t),
		"brazo_der": 1.35 + 0.03 * sin(TAU * t), "brazo_izq": 3.7 + 0.04 * sin(TAU * t),
		"inclina": 0.05, "agacha": 0.26, "paso": 0.45, "torsion": 0.55,
		"eje_der": Mod._TPosesEstoque.ESTOQUE_EJE}


static func _pose_guardia_estoque_and(t: float) -> Dictionary:
	return {"paso": 0.10 + 0.40 * sin(TAU * t), "bote": 0.35 * absf(sin(TAU * t)),
		"brazo_der": 1.35 + 0.04 * sin(TAU * t), "brazo_izq": 3.7 + 0.05 * sin(TAU * t),
		"inclina": 0.07, "agacha": 0.22, "torsion": 0.55, "eje_der": Mod._TPosesEstoque.ESTOQUE_EJE}


static func _pose_guardia_estoque_cor(t: float) -> Dictionary:
	return {"paso": 0.58 * sin(TAU * t), "bote": 0.9 * absf(sin(TAU * t)),
		"brazo_der": 1.25 + 0.06 * sin(TAU * t), "brazo_izq": 3.5 + 0.08 * sin(TAU * t),
		"inclina": 0.22, "agacha": 0.10, "torsion": 0.4, "eje_der": Mod._TPosesEstoque.ESTOQUE_EJE}


# LA DEFENSIVA (mientras dura En guardia): mas baja y mas abierta, el peso atras, y el estoque recogido
# delante del cuerpo con la hoja en diagonal. Respira mas despacio: esta esperando.
static func _pose_guardia_estoque_def(t: float) -> Dictionary:
	return {"bote": 0.15 * sin(TAU * t),
		"brazo_der": 0.80 + 0.03 * sin(TAU * t), "brazo_izq": 3.4 + 0.03 * sin(TAU * t),
		"inclina": -0.04, "agacha": 0.42, "paso": 0.55, "torsion": 0.5,
		"eje_der": Mod._TPosesEstoque.ESTOQUE_EJE_DEF}


# SACAR EL ESTOQUE: como la daga, de la cadera a la guardia (el ultimo fotograma ES la guardia).
static func _pose_desenvainar_estoque(t: float) -> Dictionary:
	var fin: Dictionary = _pose_guardia_estoque(0.0)
	var der_keys := [[0.0, 0.15], [0.35, -0.10], [0.6, 0.6], [1.0, float(fin["brazo_der"])]]
	var izq_keys := [[0.0, 0.10], [0.45, 0.4], [1.0, float(fin["brazo_izq"])]]
	var agacha_keys := [[0.0, 0.08], [0.35, 0.14], [1.0, float(fin["agacha"])]]
	var paso_keys := [[0.0, 0.0], [1.0, float(fin["paso"])]]
	var tor_keys := [[0.0, 0.0], [1.0, float(fin["torsion"])]]
	var incl_keys := [[0.0, 0.04], [0.35, 0.12], [1.0, float(fin["inclina"])]]
	var giro: float = clampf((t - 0.35) / 0.65, 0.0, 1.0)
	return {"brazo_der": SpriteLienzo.tramos(t, der_keys),
		"brazo_izq": SpriteLienzo.tramos(t, izq_keys),
		"agacha": SpriteLienzo.tramos(t, agacha_keys),
		"paso": SpriteLienzo.tramos(t, paso_keys),
		"torsion": SpriteLienzo.tramos(t, tor_keys),
		"inclina": SpriteLienzo.tramos(t, incl_keys),
		"bote": float(fin.get("bote", 0.0)) * t,
		# Sale colgando (la linea del brazo) y acaba apuntando al frente.
		"eje_der": Vector3(0.0, 0.35, -1.0).normalized().lerp(Mod._TPosesEstoque.ESTOQUE_EJE, giro),
		"sacando": -1.0 if t < 0.35 else giro}
