# ============================================================
# LA SUBIDA DE HABILIDADES (excelia), el nivel y las pasivas
# ============================================================
extends Node


# Rendimientos decrecientes RELATIVOS AL TOPE, medidos SOBRE EL PROGRESO DE ESTE NIVEL
# (interno - base_nivel), NO sobre el total de por vida:
#   factor = max(FLOOR, (1 - progreso_del_nivel/999)^POWER)
#
# CADA NIVEL ES SU PROPIA ARENA. Al ascender el rango VISIBLE vuelve a I, asi que la curva de
# aprendizaje tiene que volver a empezar con el: si midiera el total de por vida, arrancarias el
# nivel 2 viendo rango I pero ganando ya al 48% de ritmo (interno 600), camino del suelo del 15%.
# La barra diria "empiezas de cero" y la formula diria "estas casi tope".
#
# Y NO, esto no regala excelia con bichos viejos: quien decide si algo es un reto es reto(), que
# contra contenido de niveles ANTERIORES divide por el acumulado oculto (ver mas abajo). Son dos
# frenos SEPARADOS a proposito y se multiplican:
#   - el factor dice "cuanto me queda por aprender de esta habilidad EN ESTE NIVEL"
#   - el reto dice   "esto es un reto para mi poder REAL"
# Un slime de piso 1 a nivel 2 sale a ~125 golpes por punto de Fuerza aunque el factor sea 1.0.
#
# La escala sigue siendo 999 (ABILITY_CAP) porque es la misma que usan las letras de rango I-S:
# el tramo 0->600 (el que juegas cada nivel) recorre factor 1.00 -> 0.48, y exprimir un nivel mas
# alla de C sigue decayendo hasta DIMINISH_FLOOR.
const ABILITY_CAP := 999.0
const DIMINISH_POWER := 0.8        # <1 = curva mas suave (aguanta mas arriba)
const DIMINISH_FLOOR := 0.15       # suelo de la zona media-alta
# Y EL ULTIMO TRAMO, EL DE RANGO S, ES OTRA HISTORIA. El suelo de arriba era PLANO hasta el infinito:
# a partir del punto en que la curva lo tocaba (~906) el ritmo se quedaba clavado en el 15% y ya no
# bajaba nunca mas. Resultado: el tramo 900-999 costaba lo mismo que cualquier otro tramo de 99
# puntos, y ademas nada frenaba al pasarse del tope -- el usuario se planto en 1024 de Resistencia
# "sin hacer tantisimo".
#
# Ahora, desde ese mismo punto, el factor baja EN LINEA RECTA hasta DIMINISH_FIN al llegar a 999.
# Dos propiedades que importan:
#   - EL TRAMO 0-906 NO CAMBIA NI UN DECIMAL. El punto de corte no es un numero a ojo: se calcula
#     como el sitio exacto donde la curva vale DIMINISH_FLOOR, asi que las dos mitades empalman sin
#     escalon y toda la calibracion anterior sigue en pie (ver la memoria del ajuste holistico).
#   - No llega a cero: rematar una habilidad tiene que ser duro, no imposible.
# Cuesta unas 2,7 veces mas que antes recorrer el ultimo tramo.
const DIMINISH_FIN := 0.02

# --- SUBIR DE NIVEL ---
const NIVEL_SPIKE := 0.10          # +10% al bakear las stats en la base (para que el salto se note)
const RANGO_C_MIN := 600           # rango C (Abilities.rank_letter: 600-699 = C). Umbral para poder subir.
# Suelo de PODER del jugador (solo lo usa reto() -> stats fisicas). A nivel 0 tu
# poder real es ~0; este suelo evita que CUALQUIER bicho te parezca amenaza
# maxima al arrancar (con 40, el slime por defecto de 125 da reto ~3, graduado).
# OJO: el minijuego de Destreza usa OTRO piso (EXTRACTION_DESTREZA_FLOOR), aparte.
const PODER_JUGADOR_SUELO := 40.0
# Ganancias base por fuente (ajustables).
const GAIN_FUERZA_ATAQUE := 0.15

# ============================================================
#  VOLUNTAD (08/10/2026): de donde sale su excelia. Las cuatro fuentes las eligio el usuario:
#   1) ENCAJAR DAÑO MAGICO. Sube la Resistencia como cualquier golpe Y ADEMAS la Voluntad: estas
#      recibiendo daño, asi que la Resistencia no puede subir menos que antes. (Se engancha en la
#      fase 3, cuando los slimes peguen magico: ganar_voluntad_golpe_magico.)
#   2) AGUANTAR ESTADOS: cada intento de un enemigo de meterte uno. Resistirlo enseña mas que
#      comertelo. Todos los estados valen lo mismo.
#   3) CADA TICK de daño en el tiempo (veneno, quemadura, sangrado...) que encajas.
#   4) LA OSCURIDAD: andar por la mazmorra con poca luz. Cuanto menos alumbra tu farolillo, mas; con
#      el corro al maximo, nada. Jugar sin farolillo es muy duro y esto es lo que te llevas.
# TODOS PROVISIONALES: se afinan con la tabla de antes/despues y el playtest.
# ============================================================
const GAIN_VOLUNTAD_GOLPE_MAGICO := 0.345   # = GAIN_RESISTENCIA_GOLPE: un golpe es un golpe
const GAIN_VOLUNTAD_BLOQUEO := 0.375        # = GAIN_RESISTENCIA_BLOQUEO (17/11): parar magia con el escudo entrena Voluntad
const GAIN_VOLUNTAD_ESTADO := 0.3           # por intento RESISTIDO
const VOLUNTAD_ESTADO_ENTRA := 0.5          # x si te entra (aguantarlo dentro enseña menos)
const GAIN_VOLUNTAD_DOT := 0.1              # por tick de daño en el tiempo (x el peso del tick)
const GAIN_VOLUNTAD_OSCURIDAD := 0.12       # por tramo andado a oscuras del todo (ver player._tick_oscuridad)


# Cuanto acelera (o frena) el andar la AGILIDAD del que va en cabeza. El grupo se mueve al paso del
# que lleva delante, asi que cambiar de lider (teclas 1/2/3) tambien se nota fuera del combate:
# mandar delante al agil es ir mas rapido, y al tanque acorazado es ir mas lento (eso ya lo hace
# armor_speed_mult por su lado).
#
# Va sobre el TOTAL acumulado (oculto) y no sobre el visible, por lo mismo que el aguante y la
# carga: el visible vuelve a 0 al subir de nivel y te quedarias mas lento por ascender.
#
# CADA PISO PIDE MAS. Antes esto era un +20% fijo medido contra 999, o sea que se corria igual en el
# piso 1 que en el 20 y bajar salia gratis. Ahora la profundidad mueve DOS listones:
#
#   mult = 1.00 + AGILIDAD_VEL_MAX  * min(agi / alto(piso), 1)          <- el BONUS
#               - AGILIDAD_VEL_PENAL * (1 - min(agi / esperada(piso), 1)) <- la PENALIZACION
#
# Las dos curvas son INDEPENDIENTES a proposito. Si compartieran escala (un solo liston donde abajo
# es -20% y arriba +50%), con Agilidad 0 estarias penalizado hasta en el piso 1, y ahi todavia no
# has tenido ocasion de entrenar nada. Separadas, 'esperada' es lo que se da por hecho que llevas a
# ese piso (30 en el primero: se consigue corriendo un rato) y 'alto' es la meta que da la punta.
#
# El multiplicador queda entre x0.80 y x1.30. Corriendo eso es 136 - 221 px/s, y los que persiguen
# van a 56-220: por debajo del liston te cazan, cumpliendolo no te alcanza ninguno. Ese es el
# punto — la Agilidad decide si puedes huir, y para quien la ignore esta el sigilo (Ctrl).
#
# El techo del bonus bajo de +50% a +30% (y walk_speed de 120 a 100) porque la banda de arriba se
# habia desbocado: a 306-330 px/s no habia bicho que te rozara y huir era gratis, asi que la
# dificultad de la fuga (huida_dificultad_mult) se quedaba siempre en su suelo.
#
# EXCEPCION DELIBERADA: el ACECHADOR (176-220). Contra su tirada alta el margen es de 1 px/s, o sea
# que aunque cumplas el liston no lo sueltas corriendo en ningun tiempo util. Es a proposito: es el
# bicho que TIENE que ponerte en apuros, y la respuesta a el no es correr mas, es el sigilo (Ctrl)
# o pelear. Si algun dia se quiere que vuelva a ser esquivable, su move_speed_max es el mando.
const AGILIDAD_VEL_MAX := 0.30    # techo del bonus (Agilidad >= alto(piso))
const AGILIDAD_VEL_PENAL := 0.20  # suelo del castigo (Agilidad 0 frente a esperada(piso))

# El liston ESPERADO, lineal por piso como la franja de habilidades de los enemigos
# (enemy_ability_sum_band): constantes nombradas, no una curva que haya que adivinar.
const AGI_ESPERADA_F1 := 30.0     # lo que se da por hecho en el piso 1
const AGI_ESPERADA_STEP := 57.0   # ~660 al piso 12, el ultimo antes de la franja T3

# ...mas un ESCALON al cambiar de nivel. Cada guardian de nivel (el del piso 12 desbloquea el Nv2,
# el del 24 el Nv3, el del 36 el Nv4) te da un ascenso, y ascender INFLA tus stats internas un
# NIVEL_SPIKE (ver subir_nivel): si el liston no lo acusara, el primer piso de cada franja seria de
# golpe mas facil que el anterior. Se reutiliza NIVEL_SPIKE a proposito: si algun dia se toca, esto
# se mueve solo.
#
# El escalon se SUMA una vez y la pendiente vuelve a AGI_ESPERADA_STEP. NO se multiplica la recta
# entera por 1.10^ascensos: eso encarecia tambien la pendiente (57 -> 63 -> 69 por piso) y el liston
# se despegaba del jugador piso a piso, cuando lo unico que hay que compensar es el salto puntual
# del ascenso. El corte cae DESPUES del guardian: el 12 va sin escalon (aun no lo has matado) y el
# 13 ya lo lleva; el 24 tampoco y el 25 si.
const PISOS_POR_NIVEL := 12

func _ascensos_del_piso(piso: int) -> int:
	return (maxi(1, piso) - 1) / PISOS_POR_NIVEL

# Los dos DELTAS: cuantos PUNTOS de Agilidad por encima del liston hay que ir para el +50%, y
# cuantos por debajo para comerse el -20% entero. Son distancias en puntos, no porcentajes, asi que
# valen igual en el piso 1 que en el 36.
#
# Deltas DISTINTOS a proposito: el castigo esta cerca (150) y el premio lejos (250). Asi cada punto
# de Agilidad que subes cunde — te aleja del castigo antes de acercarte al premio — y la velocidad
# maxima cuesta de verdad. Con los dos a 150 el tope se tocaba demasiado facil.
#
# El liston alto NO es una recta propia: con su propia pendiente pedia ~1500 de Agilidad al piso 12,
# que es de otro planeta (la Agilidad solo sube corriendo cerca de bichos y nadie la entrena en
# exclusiva). Como delta sobre lo esperado, la punta es ir unos pisos por delante: se gana
# entrenando y se pierde si dejas de hacerlo al bajar.
const AGI_ALTO_DELTA := 250.0    # +250 sobre lo esperado = +30% (el techo, AGILIDAD_VEL_MAX)
const AGI_PENAL_DELTA := 150.0   # -150 por debajo = -20%

# 'piso' < 0 = el actual. current_floor vuelve a 1 al salir al pueblo, asi que alli se usa el
# liston del piso 1 sin tener que mirar en que escena estamos.
func agilidad_alto_piso(piso: int = -1) -> float:
	return agilidad_esperada_piso(piso) + AGI_ALTO_DELTA

func agilidad_esperada_piso(piso: int = -1) -> float:
	var f: int = maxi(1, Game.current_floor if piso < 0 else piso)
	# Un escalon por cada guardian de nivel ya superado: el NIVEL_SPIKE de lo que pedia el liston
	# EN EL PISO DE ESE GUARDIAN. Se acumulan (el del 24 se calcula ya con el del 12 encima), pero
	# entre escalon y escalon la recta sube su AGI_ESPERADA_STEP de siempre.
	var extra: float = 0.0
	for i in _ascensos_del_piso(f):
		var pg: int = (i + 1) * PISOS_POR_NIVEL   # piso donde estaba ese guardian
		extra += NIVEL_SPIKE * (AGI_ESPERADA_F1 + AGI_ESPERADA_STEP * float(pg - 1) + extra)
	return AGI_ESPERADA_F1 + AGI_ESPERADA_STEP * float(f - 1) + extra

# 'pj' = de QUIEN sale el paso (null = el lider, que es quien manda cuando el grupo va entero). Si
# alguien va sin fuelle, player.gd pasa a ESE: el que se arrastra impone su ritmo, no el de cabeza.
func agilidad_speed_mult(pj: PersonajeData = null, piso: int = -1) -> float:
	# La CONSOLIDADA, con el plato de Agilidad puesto: andar mas rapido es un efecto, y los efectos
	# esperan al altar (ver stat_consolidado_eff). Iba con la interna, asi que la excelia sin
	# consolidar ya te aceleraba.
	var agi: float = stat_consolidado_eff("agilidad", pj)
	var esperada: float = agilidad_esperada_piso(piso)
	# Todo se mide en PUNTOS de distancia al liston, nunca en porcentaje: 150 por encima es el
	# +50%, 150 por debajo es el -20%, y da igual el piso en el que estes. En porcentaje pasaba lo
	# de siempre con los numeros grandes — faltarte 272 puntos en el piso 36 costaba lo mismo que
	# faltarte 34 en el piso 6 (un -2%), asi que ir cada vez mas justo no se notaba en nada.
	var bonus: float = AGILIDAD_VEL_MAX * clampf((agi - esperada) / AGI_ALTO_DELTA, 0.0, 1.0)
	var penal: float = AGILIDAD_VEL_PENAL * clampf((esperada - agi) / AGI_PENAL_DELTA, 0.0, 1.0)
	return 1.0 + bonus - penal


# --- Subida de habilidades ---

# Suma una ganancia al INTERNO de una habilidad, con rendimientos decrecientes.
# max_reto = tope del reto para ESTA ganancia. Por defecto RETO_MAX (8, el de
# Destreza); las stats fisicas pasan RETO_MAX_FISICO (5) para no dispararse.
#
# El factor decreciente mira el PROGRESO DE ESTE NIVEL (interno - base_nivel), no el total de por
# vida: cada nivel vuelve a empezar su curva de aprendizaje igual que vuelve a empezar el rango
# visible. Ver el bloque de ABILITY_CAP arriba para el porque completo. Lo que SE SUMA sigue siendo
# el interno de por vida: esa es la fuente de verdad (la leen reto(), stat_total() y la recoleccion).
# 'pj' = QUIEN entrena (null = el lider). En el combate en grupo cada uno entrena LO SUYO: el que
# pega sube su Fuerza y el que encaja el golpe su Resistencia, aunque no sea el que llevas delante.
# Sin el parametro, todo lo que hicieran los companeros engordaria la ficha del lider.
# EL RITMO AL QUE SE APRENDE, segun lo que llevas avanzado EN ESTE NIVEL. Publica y en su propia
# funcion porque la usan dos sitios que tienen que decir LO MISMO: ganar() (que es quien la aplica) y
# cualquier herramienta que quiera dibujar la curva para calibrarla.
#
# Dos tramos que empalman sin escalon (ver DIMINISH_FIN):
#   0 .. x_suelo   la curva de siempre, (1 - x)^POWER, de 1.00 hasta DIMINISH_FLOOR
#   x_suelo .. 1   recta desde DIMINISH_FLOOR hasta DIMINISH_FIN: el tramo de rango S se gana
func diminish_factor(del_nivel: float) -> float:
	var x: float = clampf(del_nivel / ABILITY_CAP, 0.0, 1.0)
	# DONDE EMPALMAN, calculado y no a ojo: el punto en que (1 - x)^POWER vale exactamente el suelo.
	# Sacandolo de las propias constantes, tocar FLOOR o POWER no puede abrir un escalon por descuido.
	var x_suelo: float = 1.0 - pow(DIMINISH_FLOOR, 1.0 / DIMINISH_POWER)
	if x <= x_suelo:
		return pow(1.0 - x, DIMINISH_POWER)
	return lerpf(DIMINISH_FLOOR, DIMINISH_FIN, (x - x_suelo) / maxf(1.0 - x_suelo, 0.0001))


# EL PODER DEL PISO: la mitad de la franja de habilidades de sus enemigos. Es el "contra que" de lo que
# no tiene un enemigo delante (la oscuridad, un veneno que sigue mordiendo): un piso hondo enseña mas.
func poder_piso(piso: int = -1) -> float:
	var b: Vector2 = Game.enemy_ability_sum_band(Game.current_floor if piso < 0 else piso)
	return (b.x + b.y) * 0.5


# (1) Un golpe MAGICO encajado. dmg_bruto = SIN mitigar, como la Resistencia: lo que enseña es la
# fuerza de lo que paras. Mismo peso del golpe que ella (dmg_mult entre x0,5 y x2).
func ganar_voluntad_golpe_magico(reto_val: float, dmg_bruto: float, vida_max: float, pj: PersonajeData) -> void:
	var dmg_mult: float = clampf(dmg_bruto / maxf(1.0, vida_max * 0.1), 0.5, 2.0)
	ganar("voluntad", reto_val * dmg_mult, GAIN_VOLUNTAD_GOLPE_MAGICO, Game.recolectar.RETO_MAX_FISICO, pj)


# (1b) PARAR MAGIA DEFENDIENDO (17/11, su decision: «bloquear magia deberia subir voluntad»). El espejo de la Resistencia
# por bloquear un golpe fisico: el reto por lo que bloqueas, que contra la magia es la parte de tu bloqueo que vale
# (Combatant.defend_bloqueo_magia). 'aggro_mult' = el mismo reparto por aggro que la Resistencia.
func ganar_voluntad_bloqueo_magico(reto_val: float, c: Combatant, aggro_mult: float, pj: PersonajeData) -> void:
	ganar("voluntad", reto_val * c.defend_block * c.defend_bloqueo_magia, GAIN_VOLUNTAD_BLOQUEO * aggro_mult,
		Game.recolectar.RETO_MAX_FISICO, pj)


# (2) Un estado que un enemigo intenta meterte (ver Combatant.anotar_intento_estado).
func ganar_voluntad_estado(poder_enemigo: float, nivel_enemigo: int, id: int, entro: bool,
		pj: PersonajeData) -> void:
	var base: float = GAIN_VOLUNTAD_ESTADO * (VOLUNTAD_ESTADO_ENTRA if entro else 1.0)
	ganar("voluntad", reto(poder_enemigo, nivel_enemigo, pj), base, Game.recolectar.RETO_MAX_FISICO, pj)


# (3) Un tick de daño en el tiempo. Pesa como un golpe (x0,5 a x2 segun lo que muerde contra tu vida)
# y el reto es el del PISO: el veneno ya no sabe quien te lo puso.
func ganar_voluntad_dot(dmg: float, vida_max: float, pj: PersonajeData) -> void:
	var peso: float = clampf(dmg / maxf(1.0, vida_max * 0.1), 0.5, 2.0)
	ganar("voluntad", reto(poder_piso(), 1, pj) * peso, GAIN_VOLUNTAD_DOT, Game.recolectar.RETO_MAX_FISICO, pj)


# (4) Un tramo andado a oscuras. 'oscuridad' 0..1 = lo que le falta a tu luz para el corro maximo.
func ganar_voluntad_oscuridad(oscuridad: float, pj: PersonajeData) -> void:
	if oscuridad <= 0.0:
		return
	ganar("voluntad", reto(poder_piso(), 1, pj), GAIN_VOLUNTAD_OSCURIDAD * oscuridad, Game.recolectar.RETO_MAX_FISICO, pj)


# Lo que te falta de luz, de 0 (corro al maximo) a 1 (el suelo duro: sin farolillo o sin llama).
func oscuridad_actual() -> float:
	var minimo: float = Vision.RADIO_MINIMO
	var tope: float = Lampara.RADIO_TOPE
	return clampf(1.0 - (Game.utiles.radio_lampara() - minimo) / maxf(tope - minimo, 0.001), 0.0, 1.0)


func ganar(abil: String, reto_val: float, base: float, max_reto: float = Game.recolectar.RETO_MAX,
		pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	p.asegurar_stats()
	if not p.ability_internal.has(abil):
		return
	var interno: float = p.ability_internal[abil]
	var del_nivel: float = maxf(0.0, interno - float(p.ability_base_nivel[abil]))
	var factor: float = diminish_factor(del_nivel)
	var gain: float = base * clampf(reto_val, 0.0, max_reto) * factor * Game.desarrollos.desarrollo_gain_mult(abil, p)
	p.ability_internal[abil] = interno + gain
	if desglose_excelia:
		# LOS TRES FACTORES POR SEPARADO, que es lo unico que deja distinguir "esto es un bug" de
		# "esto es la curva". Un encargo de 8 horas que paga +1 de Fuerza puede ser cualquiera de las
		# dos cosas, y desde fuera se ven igual: la base es la que es, pero el reto la multiplica por
		# 0.3 y los rendimientos decrecientes por otro 0.1, y el resultado son 20 puntos convertidos
		# en uno. Sin verlo escrito no hay forma de saber cual de los dos numeros hay que mover.
		print("[excelia] %s · %s: base %.2f × reto %.2f × dimin %.2f × desarrollo %.2f = +%.3f" % [
			p.nombre, abil, base, clampf(reto_val, 0.0, max_reto), factor,
			Game.desarrollos.desarrollo_gain_mult(abil, p), gain])

# La excelia de UN GOLPE DE ARMA: entrena la stat con la que escala esa arma (WeaponData.escala_destreza).
# Cuerpo a cuerpo, toda a la Fuerza como siempre; el arco, a la Destreza; la ballesta, mitad y mitad. Se
# reparte la BASE y no el reto, para que el tope del reto pese igual en las dos.
func ganar_golpe(reto_val: float, pj: PersonajeData, c: Combatant) -> void:
	var w: float = c.escala_des if c != null else 0.0
	if w < 1.0:
		ganar("fuerza", reto_val, GAIN_FUERZA_ATAQUE * (1.0 - w), Game.recolectar.RETO_MAX_FISICO, pj)
	if w > 0.0:
		ganar("destreza", reto_val, GAIN_FUERZA_ATAQUE * w, Game.recolectar.RETO_MAX_FISICO, pj)

# ¿Se imprime el desglose de cada ganancia de excelia? Lo enciende la tecla de dev del panel (y las
# herramientas de balance). Apagado por defecto: en combate esto son varias lineas por golpe.
var desglose_excelia: bool = false


# Fraccion de la excelia de un MINIJUEGO DE RECOLECCION que se llevan los que NO lo estan jugando.
# Ver ganar_recoleccion.
const RECO_REPARTO_GRUPO := 0.4

# Excelia de los CUATRO minijuegos de recoleccion (extraccion, mineria, herboristeria, talado).
# Es la unica ganancia del juego que se dispara fuera del combate, y hasta el 29/07 se la quedaba
# ENTERA el lider, porque es el que maneja el pico: en el playtest eso hacia que el que llevabas
# delante se despegara del resto sin remedio (una tala vale como ~16 fugas, y el de detras no veia
# ni una). Cambiar de lider a mano para repartirlo no es jugar, es contabilidad.
#
# Ahora lo cobra el GRUPO, pero NO por igual: el que trabaja se lleva la parte entera y los demas
# una fraccion (RECO_REPARTO_GRUPO). Es la version honesta del reparto: mirar como talan enseña
# algo —vas con ellos, cargas la madera, haces el relevo— pero no lo mismo que dar los hachazos.
# El reto y los rendimientos decrecientes se calculan por persona dentro de ganar(), asi que al mas
# flojo del grupo la misma veta le sigue enseñando mas.
#
# 'progreso' = cuanto de la tarea llegaste a completar (0..1: aciertos / los que hacian falta), y
# 'logrado' = si te llevaste la pieza. Hasta el 29/07 la ganancia NO miraba tus aciertos en absoluto:
#   - talado, mineria y herboristeria pagaban el 100% pasara lo que pasara, asi que plantarse en un
#     arbol duro y fallar los tres tiempos a proposito rendia lo mismo que talarlo entero. Farmeo
#     gratis, y ademas hacia que jugar bien el minijuego no valiera nada en excelia.
#   - la extraccion hacia lo contrario y no pagaba NADA al fallar, asi que un cristal de tier alto
#     que se te rompia en la ultima pulsacion no enseñaba nada pese a ser lo mas dificil que habias
#     hecho en toda la partida.
# Ahora las cuatro van igual: si lo LOGRAS cobras entero, y si fallas cobras la parte que hiciste.
# Nueve hachazos y clavas siete = el 78%, aunque el tronco se raje. Fallar de entrada = nada.
func ganar_recoleccion(abil: String, reto_val: float, base: float, max_reto: float = Game.recolectar.RETO_MAX,
		progreso: float = 1.0, logrado: bool = true) -> void:
	var parte: float = 1.0 if logrado else clampf(progreso, 0.0, 1.0)
	if parte <= 0.0:
		return
	var quien: PersonajeData = Game.lider()   # el que juega el minijuego es siempre el que va delante
	for pj in Game.party:
		var suyo: float = base if pj == quien else base * RECO_REPARTO_GRUPO
		ganar(abil, reto_val, suyo * parte, max_reto, pj)

# Poder del jugador DE POR VIDA (suma de los totales ocultos) con un suelo para no dividir por 0.
# Es el baremo contra el contenido de niveles ANTERIORES: no se resetea al ascender y ademas crece
# un NIVEL_SPIKE extra en cada ascenso (ver subir_nivel), asi que lo viejo se hunde mas con cada
# nivel que subes. Sin exploit de farmear piso 1.
func poder_jugador_eff(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	var suma: float = float(stat_total("fuerza", p) + stat_total("resistencia", p)
		+ stat_total("destreza", p) + stat_total("agilidad", p) + stat_total("magia", p))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Poder del jugador PUESTO: lo mismo, pero sobre lo CONSOLIDADO en el altar. Es "lo fuerte que es
# hoy", que es otra magnitud que "lo que ha vivido" y por eso son dos funciones y no un flag —el
# mismo motivo por el que stat_total y stat_consolidado van separadas.
#
# Quien mide DIFICULTAD (reto, excelia, recoleccion) tiene que seguir usando poder_jugador_eff: ahi
# cuenta todo lo vivido y da igual que hayas descansado. Quien mide FUERZA (el Poder de la ficha, el
# desenlace de un encargo) tiene que usar esta: la excelia sin consolidar NO pelea, porque las stats
# que pelean salen de ability_consolidado (ver _derivar_visible).
#
# Sin esto se colaba por partida doble: cuatro personajes de nivel 1 con las stats visibles a 0 y el
# mismo equipo salian con Poder 33 y 68 segun quien volviera de un encargo, y esa excelia pendiente
# ademas les ganaba el encargo siguiente sin haber pasado por el altar.
func poder_jugador_puesto(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	var suma: float = float(stat_consolidado("fuerza", p) + stat_consolidado("resistencia", p)
		+ stat_consolidado("destreza", p) + stat_consolidado("agilidad", p)
		+ stat_consolidado("magia", p))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Poder del jugador EN ESTE NIVEL: suma del progreso desde el ultimo ascenso. Es el baremo contra el
# contenido de TU nivel o superior — cada nivel es su propia arena y arranca en cero, asi que recien
# ascendido el contenido nuevo te mide como a un novato (y te entrena como a uno).
func poder_jugador_nivel(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	var suma: float = 0.0
	for s in Abilities.NOMBRES_PODER:
		suma += maxf(0.0, float(p.ability_internal.get(s, 0.0)) - float(p.ability_base_nivel.get(s, 0.0)))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Dificultad relativa: enemigo/accion facil respecto a ti = poco.
#
# El DENOMINADOR depende del TIER del bicho (EnemyData.level, que ya existia y viaja al Combatant;
# hoy todos los enemigos son de nivel 1):
#   - nivel_enemigo >= tu nivel -> te mides por lo que llevas andado EN ESTE NIVEL.
#   - nivel_enemigo <  tu nivel -> te mides por el acumulado de por vida, que es enorme: el
#     contenido que ya superaste deja de entrenarte, y cada ascenso lo hunde un poco mas.
#
# A NIVEL 1 los dos denominadores son IDENTICOS por construccion (ability_base_nivel vale 0), asi
# que esto no rebalancea nada de la partida actual: solo despierta al ascender.
func reto(poder_enemigo: float, nivel_enemigo: int = 1, pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	var denom: float = poder_jugador_nivel(p) if nivel_enemigo >= p.level else poder_jugador_eff(p)
	return clampf(poder_enemigo / denom, 0.0, Game.recolectar.RETO_MAX)

# Reto RELATIVO A UNA STAT concreta (no al poder TOTAL): deja subir una habilidad rezagada aunque
# el resto ya sean altas. Lo usa la MAGIA: el primer grimorio llega tarde (ya no se compra; lo dan
# el maestro y los cofres), cuando ya tienes cuerpo, asi que con el reto por poder total la magia
# arrancaba a 0 y nunca despegaba. Con esto,
# una magia baja entrena rapido hasta ponerse a la altura del piso que farmeas y se frena sola
# despues (para subir mas hacen falta pisos mas profundos: mismo techo por piso que cualquier stat,
# no es exploit). Mismo criterio de denominador que reto(), pero con la stat suelta.
func reto_stat(poder_enemigo: float, stat: String, nivel_enemigo: int = 1,
		pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	p.asegurar_stats()
	var s: float = float(stat_total(stat, p))
	if nivel_enemigo >= p.level:
		s = maxf(0.0, float(p.ability_internal[stat]) - float(p.ability_base_nivel[stat]))
	return clampf(poder_enemigo / maxf(s, PODER_JUGADOR_SUELO), 0.0, Game.recolectar.RETO_MAX)


# FORMA DE LA CURVA de aprendizaje de los MINIJUEGOS (extraccion, mineria, herboristeria).
# La comparten las tres para que compararlas sea honesto: si una diera mas por la forma de
# su curva y no por su ganancia base, tunear el reparto seria imposible.
#   - reto <= pivote: curva ^2 que HUNDE lo facil (un experto sacando de una veta de piso 1
#     no aprende nada; es trabajo, no entrenamiento).
#   - reto  > pivote: SIGUE subiendo (lineal, comprimido por slope) hasta el tope. Meterte
#     con algo muy por encima de ti enseña de verdad, y no se queda capado.
func curva_reto(reto_bruto: float, pivote: float, slope: float, tope: float) -> float:
	var d: float
	if reto_bruto <= pivote:
		d = reto_bruto * reto_bruto / pivote
	else:
		d = pivote + (reto_bruto - pivote) * slope
	return clampf(d, 0.0, tope)

# "Actualizar estado" (altar / tu dios): CONSOLIDA lo interno y lo aplica a lo VISIBLE. El VISIBLE
# es el progreso de ESTE nivel = consolidado - base_nivel (tras subir de nivel arranca en 0/rango I
# aunque el total oculto siga alto). Recoleccion y reto NO usan esto: usan el total (stat_total()).
#
# Consolidar es lo que HACE el altar, y por eso vive en su propia funcion aparte de derivar: cargar
# la partida tiene que derivar (poner las player_* a partir de lo que ya estaba consolidado) SIN
# consolidar, o descansar seria gratis con solo guardar y volver a entrar.
# Devuelve lo que ha SALIDO A LA LUZ al actualizar, para que el altar pueda cantarlo:
#   {"pasivas": [dict de PASIVAS_RNG...], "desarrollos": [[nombre, rango_antes, rango_despues]...]}
# Las dos cosas ya pasaban aqui dentro; lo unico nuevo es que se cuentan. Actualizar el estado es
# EL momento en que te enteras de lo que ha cambiado en ti, asi que todo lo que cambia se lista.
func actualizar_estado(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.lider()
	var rangos_antes: Dictionary = p.desarrollos_rango.duplicate()
	p.asegurar_stats()
	for s in p.ability_internal:
		p.ability_consolidado[s] = p.ability_internal[s]
	_derivar_visible(p)   # de paso sube el rango de los desarrollos cuyo contador ya llega
	var pasivas: Array = consolidar_pasivas(p)
	print("=== ESTADO ACTUALIZADO: ", p.nombre, " (Nv ", p.level, ") ===  F:", p.fuerza,
		" R:", p.resistencia, " D:", p.destreza, " A:", p.agilidad, " M:", p.magia, " V:", p.voluntad)
	return {"pasivas": pasivas, "desarrollos": _desarrollos_subidos(p, rangos_antes)}


# Que desarrollos han subido de rango en esta consolidacion. Va por el CATALOGO y no por las claves
# del dict para que el orden sea siempre el mismo (el de DESARROLLOS), no el de insercion.
func _desarrollos_subidos(p: PersonajeData, antes: Dictionary) -> Array:
	var out: Array = []
	for d in DESARROLLOS:
		var id: String = str(d["id"])
		var r_antes: int = int(antes.get(id, 0))
		var r_hoy: int = int(p.desarrollos_rango.get(id, 0))
		if r_hoy > r_antes:
			out.append([str(d["nombre"]), r_antes, r_hoy])
	return out

# DESCANSAR de verdad: en el altar consolida TODO EL GRUPO, no solo al que va delante. Los tres
# bajan y los tres se cansan, asi que los tres descansan: si solo consolidara el lider, tendrias
# que ir cambiando de cabeza y volver a pulsar para no dejarte a nadie la excelia colgando.
func actualizar_estado_grupo() -> void:
	actualizar_estado_de(Game.party)

# Consolida a QUIEN LE DIGAS. Existe aparte de actualizar_estado_grupo porque los ENCARGOS dan
# excelia a gente que NO baja contigo, y hasta que no se consolida no se ve en ningun sitio: el
# altar tiene que poder llegar tambien al banquillo.
func actualizar_estado_de(grupo: Array) -> void:
	for pj in grupo:
		if pj is PersonajeData:
			actualizar_estado(pj as PersonajeData)

# ¿Tiene algo SIN CONSOLIDAR? Es lo que decide la marca ambar de la pestaña del altar: si no, la
# excelia de un encargo se queda invisible y el jugador no sabe ni que tiene que pasarse por aqui.
func tiene_pendiente(pj: PersonajeData) -> bool:
	if pj == null:
		return false
	for s in pj.ability_internal:
		if float(pj.ability_internal[s]) - float(pj.ability_consolidado.get(s, 0.0)) > 0.005:
			return true
	return false

# Pone las stats visibles a partir de lo CONSOLIDADO. No consolida nada: es solo la lectura.
func _derivar_visible(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	p.asegurar_stats()
	p.fuerza = _visible_nivel("fuerza", p)
	p.resistencia = _visible_nivel("resistencia", p)
	p.destreza = _visible_nivel("destreza", p)
	p.agilidad = _visible_nivel("agilidad", p)
	p.magia = _visible_nivel("magia", p)
	p.voluntad = _visible_nivel("voluntad", p)
	Game.desarrollos._subir_rangos_desarrollo(p)   # los desarrollos elegidos suben de rango si su contador ya llega

# Progreso VISIBLE de este nivel para una habilidad (consolidado - base del nivel, minimo 0).
# Lee lo CONSOLIDADO y no el interno a proposito: la excelia ganada desde el ultimo altar esta
# pendiente hasta que descanses.
func _visible_nivel(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.lider()
	# CAPADO A 999, que es el tope de verdad y no una forma de hablar: la escala visible ES la de las
	# letras (900-999 = S, ver Abilities.rango), asi que un 1024 no tiene rango que enseñar -- salia
	# como S igualmente porque rango() capa por su cuenta, y la ficha cantaba un numero imposible.
	#
	# Aqui solo se capa lo VISIBLE. El interno sigue creciendo sin tope a proposito: es el total de
	# por vida y es la fuente de verdad del reto y de la excelia (ver stat_total), asi que capar ahi
	# haria que al llegar al tope de un nivel dejaras de "saber mas" para lo que viene despues.
	return clampi(floori(float(p.ability_consolidado[s]) - float(p.ability_base_nivel[s])),
		0, int(ABILITY_CAP))

# TOTAL acumulado (oculto) de una habilidad: el interno, lo ganado hasta el ultimo golpe, este o no
# consolidado. Es la de RETO y EXCELIA, y SOLO esa — lo que mide cuanto te queda por aprender.
#
# Va SIN los estados a proposito, y por eso no tiene gemela con plato: si la comida entrara aqui, un
# plato te bajaria el reto (menos excelia) o te subiria el poder del numerador. Comer tiene que
# facilitarte la accion, no cambiar lo que aprendes de ella. Mismo aviso en Combatant (_hab_mult).
# Para armar un minijuego o cualquier otro EFECTO, la que toca es stat_consolidado_eff.
func stat_total(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.lider()
	return floori(float(p.ability_internal.get(s, 0.0)))

# CONSOLIDADO de una habilidad: lo que quedo fijado en el ULTIMO altar. A diferencia de
# stat_total (el interno oculto, que crece con cada golpe), esto solo cambia al descansar. Y a
# diferencia del VISIBLE (consolidado - base_nivel, que cae a 0 al subir de nivel), NO se resetea:
# por eso sirve para magnitudes que deben crecer solo al consolidar pero sin desplomarse al ascender.
# EL AGUANTE MAXIMO (= la energia maxima con la que entras a pelear), de lo CONSOLIDADO (ver player._calc_max_aguante).
# UNA SOLA COPIA (23/11): antes las constantes vivian en el jugador y el simulador las copiaba; y como sus personajes no
# tenian consolidado, entraban siempre con 100 (en el juego ~175 al final del nivel 1).
const AGUANTE_BASE := 100.0
const AGUANTE_POR_RESISTENCIA := 0.075   # (bajado: la energia ya la gastan habilidades)
const AGUANTE_POR_AGILIDAD := 0.025

func max_aguante_de(pj: PersonajeData = null) -> float:
	return AGUANTE_BASE + stat_consolidado("resistencia", pj) * AGUANTE_POR_RESISTENCIA \
		+ stat_consolidado("agilidad", pj) * AGUANTE_POR_AGILIDAD


func stat_consolidado(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.lider()
	return floori(float(p.ability_consolidado.get(s, 0.0)))

# LA STAT DE EFECTO FUERA DE COMBATE: el consolidado con los estados encima (el 10% del plato).
# Es la que arma los minijuegos, los oficios, cuanto cargas, cuanto aguantas y como de rapido andas
# — todo lo que se hace CON el cuerpo. Hermana de abilities_eff_de, que es la de DENTRO del combate
# (esa va por el visible, que se resetea al ascender; aqui no puede, la recoleccion no se endurece
# al subir de nivel).
#
# LEE LO CONSOLIDADO A PROPOSITO. Antes todos estos sitios llamaban a stat_total_eff, que va sobre
# el INTERNO, asi que la excelia sin consolidar ya te facilitaba los minijuegos y te subia la carga
# sin haber pasado por el altar. Descansar es lo que hace tuyo lo aprendido: hasta entonces no
# cuenta para nada mas que para tu propio progreso.
func stat_consolidado_eff(s: String, pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.lider()
	return float(stat_consolidado(s, p)) * float(p.estados_hab.get(s, 1.0))


# ============================================================
#  SUBIR DE NIVEL (estilo DanMachi)
#  Al subir: se BAKEA el efecto derivado de tus basicas visibles en las stats base (×1.10) y el
#  VISIBLE se resetea a 0 (rango I) SIN borrar el total oculto. Asi el poder de combate se conserva
#  (base grande) y ademas cada punto nuevo pega mas (multiplica sobre esa base). Recoleccion/reto
#  usan el total oculto (stat_total), asi no se rompen.
# ============================================================

# ¿Puedes subir de nivel? Haber vencido al enemigo disparador Y tener rango C (600) en alguna
# habilidad. El orden no importa: si lo venciste antes de tener el rango, cuenta.
#
# El rango se mira en lo VISIBLE (lo consolidado de ESTE nivel, lo que enseña la ficha) y NO en el
# total oculto. Hasta el 15/09 iba por stat_total, y eso fallaba por los dos lados:
#   - te salia "Subir de nivel" con un 300 en la ficha solo porque por dentro ya llevabas 600: sin
#     haber actualizado el estado, aun no los tienes (lo pidio asi el usuario).
#   - a partir del nivel 2 el total oculto ya pasa de 600 PARA SIEMPRE (arrastra lo de los niveles de
#     antes), asi que el rango C dejaba de pedirse y bastaba con el guardian. La curva (ver
#     MOCHILA_FUERZA_SATURACION) cuenta con que en cada nivel se vuelve a llegar a C.
func puede_subir_nivel() -> bool:
	if not Game.guardianes_vencidos.get(Game.player_level + 1, false):
		return false   # aún no has vencido al guardián de tu SIGUIENTE nivel
	return tiene_rango_c(Game.lider())


# ¿Alguna basica VISIBLE en rango C? La comparten la regla de arriba y la lista del altar, para que
# el ✓ y el boton no puedan decir cosas distintas.
func tiene_rango_c(pj: PersonajeData) -> bool:
	for s in Abilities.NOMBRES:
		if int(pj.get(s)) >= RANGO_C_MIN:
			return true
	return false

# Sube de nivel: consolida, bakea las stats derivadas en la base (×1.10), resetea el visible,
# sube el nivel y aplica la habilidad de desarrollo elegida. desarrollo_id es OBLIGATORIO.
func subir_nivel(desarrollo_id: String) -> bool:
	if not puede_subir_nivel():
		return false
	actualizar_estado()   # consolida lo pendiente en el visible antes de bakear
	# Abilities con las basicas VISIBLES actuales, para derivar las stats intrinsecas.
	var a := Abilities.new()
	a.fuerza = Game.player_fuerza
	a.resistencia = Game.player_resistencia
	a.destreza = Game.player_destreza
	a.agilidad = Game.player_agilidad
	a.magia = Game.player_magia
	a.voluntad = Game.player_voluntad
	# (21/11, apagado de serie) lo guardado cuenta a medias por encima de StatsMath.bakeo_suave (ver alli).
	if StatsMath.bakeo_suave >= 0.0:
		for s in Abilities.NOMBRES:
			a.set(s, int(StatsMath.stat_para_bakeo(float(a.get(s)))))
	# BAKEAR ×(1+NIVEL_SPIKE): el efecto de tus basicas se congela en la base del nivel nuevo.
	var spike: float = 1.0 + NIVEL_SPIKE
	# Lo que se congela en las bases: UNA sola copia, la comparte el simulador (PersonajeData.bakear_subida).
	Game.lider().bakear_subida(a, spike)
	# Resetear el VISIBLE sin borrar el total oculto: la marca del nivel sube al total actual.
	#
	# Y antes de marcarla, INFLAR el total oculto por el mismo spike (x1.10). Ese total ya no toca
	# ataque ni vida —se acaban de congelar arriba en las bases—, asi que subirlo no te hace pegar
	# mas: solo alimenta la RECOLECCION (su dificultad es exigencia/(stat_total x PESO + suelo)) y el
	# denominador del contenido VIEJO. O sea que hace dos cosas buenas de una: tu oficio se nota
	# mejorado por haber ascendido, y los bichos de niveles anteriores se hunden un escalon mas.
	#
	# Al aplicarse en CADA ascenso se compone solo (x1.10 al Nv2, x1.21 al Nv3...) encima del
	# crecimiento normal del acumulado: ese es el nerfeo escalable del contenido viejo, y por eso NO
	# hace falta ninguna constante aparte que lo replique.
	#
	# SIN clamp a 999 a proposito: 999 es el tope del RANGO VISIBLE, no del total de por vida.
	#
	# El consolidado se sincroniza tambien porque _visible_nivel() calcula consolidado - base_nivel:
	# si se quedara sin inflar, esa resta saldria negativa hasta la siguiente visita al altar.
	Game.lider().inflar_total_al_subir(spike)
	Game.player_fuerza = 0; Game.player_resistencia = 0; Game.player_destreza = 0; Game.player_agilidad = 0; Game.player_magia = 0
	Game.player_voluntad = 0
	Game.player_level += 1
	Game.desarrollos.aplicar_desarrollo(desarrollo_id)
	# RESET selectivo: los contadores de los desarrollos que NO tienes vuelven a 0 (hay que ganarse
	# cada desbloqueo dentro de un nivel). Los YA elegidos NO se resetean (acumulan para subir de rango).
	# Solo los TUYOS: el que asciende es el líder (subir_nivel va por sus stats), y borrarle el
	# contador a otro por haber subido tú no tiene sentido ninguno.
	Game.desarrollos._reset_contadores_no_elegidos(Game.lider())
	Game.player_current_hp = -1.0; Game.player_current_mp = -1.0   # despiertas a tope tras el ascenso
	print("[nivel] ¡Subes a nivel ", Game.player_level, "! Base -> atk %.1f def %.1f hp %.1f spd %.1f mag %.1f" % [
		Game.player_base_attack, Game.player_base_defense, Game.player_base_hp, Game.player_base_speed, Game.player_base_magic])
	Game.partidas.guardar_mi_partida()   # variante de invitado si toca (ver guardar_mi_partida)
	return true


# ============================================================
#  PASIVAS RNG (binarias): recompensas ULTRA-raras que caen haciendo cosas. La tienes o no la
#  tienes (sin rangos, a diferencia de los desarrollos). Prob 1/500.000 por accion: casi nadie las
#  ve, y como hay muchas, no se acaban consiguiendo todas. Se guardan en pasivas_rng (save_data).
#    - SLAYER de familia: +25% de daño a esa familia de bichos, -10% del que te hacen. Rueda al
#      matar un bicho de la familia (ver EnemyData.Familia).
#    - RECOLECCION: +1 al botin de esa recoleccion. Rueda al terminar el minijuego.
#  BESTIA y HUMANOIDE existen como familia pero aun no tienen slayer (reservadas a futuro).
# ============================================================
const PASIVA_PROB := 0.000002   # 1 entre 500.000

const PASIVAS_RNG: Array = [
	# Slayer (familia = EnemyData.Familia). dmg_vs = daño que HACES; dmg_from = daño que ENCAJAS.
	{"id": "slayer_slime", "nombre": "Cazador de slimes", "tipo": "slayer", "familia": 1,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los slimes", "desc": ""},
	{"id": "slayer_roedor", "nombre": "Cazador de alimañas", "tipo": "slayer", "familia": 2,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los roedores", "desc": ""},
	{"id": "slayer_insecto", "nombre": "Exterminador", "tipo": "slayer", "familia": 3,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los insectos", "desc": ""},
	{"id": "slayer_piedra", "nombre": "Rompepiedras", "tipo": "slayer", "familia": 4,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a las criaturas de piedra", "desc": ""},
	# Recoleccion (reco = qué minijuego). Cada una da +1 pieza al botin de LO SUYO. Las tres de
	# MATERIAL llevan ademas "puro": ver PASIVA_RECO_PURO. La de extraccion no, y no es un olvido —
	# un Cristal no tiene escalon PURO en su calidad (ver cristal.gd), asi que no hay a que subirlo.
	{"id": "reco_mineria", "nombre": "Buen ojo para el mineral", "tipo": "reco", "reco": "mineria",
		"puro": true, "desc": "Quien la tiene saca una pieza de más de cada veta que pica."},
	{"id": "reco_herboristeria", "nombre": "Mano de herbolario", "tipo": "reco", "reco": "herboristeria",
		"puro": true, "desc": "Quien la tiene recoge una planta de más cada vez que cosecha."},
	{"id": "reco_talado", "nombre": "Leñador nato", "tipo": "reco", "reco": "talado",
		"puro": true, "desc": "Quien la tiene saca una madera de más cada vez que tala."},
	# La de PESCA no lleva "puro" y no es un olvido: un pez no tiene calidad que subir (sale siempre
	# NORMAL), su eje es el TAMAÑO. Por eso su pieza extra no pasa por _botin_extra_reco sino por
	# cobrar_pesca, que le sortea su propia talla — y esa talla puede batirte el record.
	{"id": "reco_pesca", "nombre": "Muñeca de pescador", "tipo": "reco", "reco": "pesca",
		"desc": "Quien la tiene saca un pez de más cada vez que cobra una pieza."},
	{"id": "reco_extraccion", "nombre": "Pulso de joyero", "tipo": "reco", "reco": "extraccion",
		"joyero": true, "desc": "Quien la tiene extrae un cristal de más de cada cadáver."},
]

# La descripcion de una pasiva, con lo que le añadan sus CAMPOS. El texto del catalogo es solo el
# sabor; los porcentajes salen de las constantes, para que cambiar una constante cambie lo que lee
# el jugador y no queden dos numeros distintos diciendo lo mismo.
func pasiva_desc(d: Dictionary) -> String:
	var t: String = str(d.get("desc", ""))
	# SLAYER: la frase entera sale de dmg_vs/dmg_from, que son los que de verdad aplica el combate.
	if str(d.get("tipo", "")) == "slayer":
		t = "Quien la tiene inflige un %d %% más de daño %s y recibe un %d %% menos de daño de ellos." % [
			roundi((float(d.get("dmg_vs", 1.0)) - 1.0) * 100.0), str(d.get("contra", "")),
			roundi((1.0 - float(d.get("dmg_from", 1.0))) * 100.0)]
	if bool(d.get("puro", false)):
		t += " Si la recogida sale perfecta, esa pieza de más tiene un %d %% de probabilidad de salir pura." % roundi(Game.recolectar.PASIVA_RECO_PURO * 100.0)
	if bool(d.get("joyero", false)):
		# SUMA (no multiplica): ver la tirada de extraccion, `mas` y `mas_n`.
		t += " Suma un %d %% a la probabilidad de que el cuerpo suelte su material y un %d %% a la de que suelte su núcleo. Con una extracción perfecta, cada pieza que suelte tiene un %d %% de probabilidad de salir pura." % [
			roundi(Game.recolectar.PASIVA_JOYERO_DROP * 100.0), roundi(Game.recolectar.PASIVA_JOYERO_NUCLEO * 100.0),
			roundi(Game.recolectar.PASIVA_RECO_PURO * 100.0)]
	return t

func tiene_pasiva(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.lider()
	return bool(p.pasivas_rng.get(id, false))

# ¿Le ha tocado ya, pero aun no lo sabe? Solo lo consulta rodar_pasiva, para no volver a tirar por
# algo que ya esta esperando en el altar. NO se enseña en ninguna UI: enseñarlo seria contarlo antes
# de tiempo y cargarse el momento de la actualizacion de estado.
func pasiva_pendiente(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.lider()
	return bool(p.pasivas_pendientes.get(id, false))

func pasiva_por_id(id: String) -> Dictionary:
	for p in PASIVAS_RNG:
		if str(p["id"]) == id:
			return p
	return {}

# Tira por la pasiva `id` (si no la tienes ni la tienes pendiente). true = te ha tocado.
# Ultra-raro (PASIVA_PROB).
#
# Que te toque NO te la da todavia: la deja PENDIENTE y en silencio. Una pasiva es un cambio en tu
# estado, y tu estado no lo lees tu picando piedra -- se lee en el ALTAR, al actualizarlo, igual
# que la excelia. Hasta entonces no hace efecto, no sale en la ficha y no hay aviso ninguno: la
# gracia es encontrartela ahi. Ver consolidar_pasivas.
#
# Tira EL QUE HACE LA ACCION, no el que va en cabeza. Hasta el 05/08 esto escribia siempre en
# lider(), asi que un compañero no podia sacar una pasiva NUNCA -- ni matando el bicho, ni de
# expedicion. Por eso lleva `pj`: quien pica la veta sigue siendo el lider (es quien juega el
# minijuego), pero quien mata al bicho y quien se pasa ocho horas de encargo son otros.
func rodar_pasiva(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if tiene_pasiva(id, p) or pasiva_pendiente(id, p):
		return false
	if randf() >= PASIVA_PROB:
		return false
	p.pasivas_pendientes[id] = true
	print("[pasiva] %s gana la tirada de '%s': PENDIENTE hasta su proxima actualizacion de estado."
		% [p.nombre, id])
	return true


# Pasa a REALES las pasivas que este personaje tenia pendientes. Devuelve la lista de las que se
# han revelado (sus dicts de PASIVAS_RNG), en el orden del catalogo, para que el altar las cante.
# Solo la llama actualizar_estado: no hay otra forma de enterarte de que tienes una.
func consolidar_pasivas(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if p.pasivas_pendientes.is_empty():
		return []
	var nuevas: Array = []
	for d in PASIVAS_RNG:
		var id: String = str(d["id"])
		if not bool(p.pasivas_pendientes.get(id, false)):
			continue
		p.pasivas_pendientes.erase(id)
		if bool(p.pasivas_rng.get(id, false)):
			continue   # ya la tenia por otra via: no se anuncia dos veces
		p.pasivas_rng[id] = true
		nuevas.append(d)
		print("[pasiva] ¡%s consigue la pasiva '%s'!" % [p.nombre, str(d.get("nombre", id))])
	return nuevas

# Al matar un bicho de familia `fam`, tira por su slayer (si esa familia tiene uno). Tira QUIEN LO
# MATO: un slayer se gana matando, y el que va en cabeza no tiene por que ser el que remata.
func rodar_slayer_por_familia(fam: int, pj: PersonajeData = null) -> void:
	if fam <= 0:
		return
	for p in PASIVAS_RNG:
		if str(p.get("tipo", "")) == "slayer" and int(p.get("familia", 0)) == fam:
			rodar_pasiva(str(p["id"]), pj)
			return

# Pasiva de una RECOLECCION: tira por conseguirla y, si ya la tienes, mete UNA pieza extra en la
# bolsa. Lo llaman las finales de mineria/herboristeria/talado.
#
# La extra sale con la MISMA calidad que la que acabas de recoger, salvo cuando la recogida ha sido
# PERFECTA (INTACTO): ahi tira por PASIVA_RECO_PURO y puede salir PURA. Sube SOLO la extra y nunca
# la original: la pieza que te has ganado con la mano es tuya tal cual, y lo que regala la pasiva se
# ve aparte. Devuelve la calidad de la extra para que quien llama pueda cantarla.
func _botin_extra_reco(pasiva_id: String, data: MaterialData, calidad: int) -> int:
	rodar_pasiva(pasiva_id)
	if not tiene_pasiva(pasiva_id) or data == null:
		return -1
	var d: Dictionary = pasiva_por_id(pasiva_id)
	var cal: int = calidad
	if bool(d.get("puro", false)) and calidad == int(MaterialItem.Calidad.INTACTO) \
			and randf() < Game.recolectar.PASIVA_RECO_PURO:
		cal = int(MaterialItem.Calidad.PURO)
	Game.guardar_material(MaterialItem.crear(data, cal as MaterialItem.Calidad))
	if cal == int(MaterialItem.Calidad.PURO):
		print("[pasiva] ¡%s sale PURO por '%s'!" % [data.nombre, str(d.get("nombre", pasiva_id))])
	else:
		print("[pasiva] +1 %s por '%s'." % [data.nombre, str(d.get("nombre", pasiva_id))])
	return cal

# Sella en el Combatant del JUGADOR los multiplicadores de daño de sus slayer (vs/from familia).
# Los enemigos NO llaman a esto: sus dicts quedan vacios (mult 1.0). Ver Combatant.mult_vs/from.
func _aplicar_pasivas_slayer(c: Combatant, pj: PersonajeData = null) -> void:
	c.mult_vs_familia = {}
	c.mult_from_familia = {}
	for p in PASIVAS_RNG:
		if str(p.get("tipo", "")) != "slayer" or not tiene_pasiva(str(p["id"]), pj):
			continue
		var fam: int = int(p["familia"])
		c.mult_vs_familia[fam] = float(p["dmg_vs"])
		c.mult_from_familia[fam] = float(p["dmg_from"])
# Los desarrollos que llevan `rango_mult` usan el suyo en vez del de arriba. Hoy solo los de VECES
# (esquivas/hechizos/frases): ver la nota de las DOS ESCALERAS en el catalogo.
const RANGO_MULT_COMBATE := 1.6

# --- HABILIDADES DE DESARROLLO (eliges 1 al subir de nivel) ---
# Catalogo: 4 OFICIOS (encienden los interruptores ya sembrados: mejoran lo que crafteas) + 5
# perks de COMBATE, cada uno con un efecto DISTINTO (antes eran tres veces el mismo +30%).
#
# Ninguno sale "porque si": cada uno tiene un REQUISITO (`req`) y hay que habertelo ganado
# HACIENDO lo suyo. El progreso vive en un contador OCULTO (mezcla_exp, esquivas_exp...) que sube
# solo y que no se enseña en ninguna UI: el que lleve mil lingotes fundidos ya se ha ganado la
# Metalurgia sin saberlo, y el dia que suba de nivel le aparecera. Ver _req_cumplido.
#   "exp"            -> el contador `contador` tiene que llegar a `umbral`.
#   "primer_ascenso" -> solo en la PRIMERA subida (nivel 1 -> 2), y nunca mas.
#
# UMBRALES: PROVISIONALES -> Excel. Los de oficio van en "veces" (cada refinado/forja/poción suma
# 1.0; ver Forge.OFICIO_POR_REFINADO / HERRERIA_POR_PIEZA / MEZCLA_EXP_POR_POCION). Los de combate
# tambien, salvo Cazador y Autorregeneracion, que van en DAÑO (hecho / parado) y por eso sus numeros
# son tan grandes.
# UMBRAL = requisito del RANGO I (primer desbloqueo). Los rangos siguientes piden base × mult^(rango-1)
# (ver req_de_rango). solo_nivel_1 = solo se puede DESBLOQUEAR a nivel 1 (Cazador/Autorregen: sus
# contadores van por DAÑO y a nivel 2+ se llenan solos, así que su base dejaría de significar nada).
#
# DOS ESCALERAS (`rango_mult`, ver RANGO_MULT_COMBATE): los contadores que van por VECES (esquivas,
# hechizos, frases) suben a ritmo casi constante toda la partida, asi que con el ×2.5 de los oficios
# el rango S pedia 1.144.409 esquivas y los rangos altos sencillamente no existian. Esos bajan a
# ×1.6. Los que van por DAÑO se quedan en ×2.5 porque ya llevan un escalado implicito encima: un
# golpe del piso 13 vale muchisimo mas que uno del 1, asi que su contador se acelera solo.
const DESARROLLOS: Array = [
	{"id": "peleteria", "nombre": "Peletería", "tipo": "oficio",
		"desc": "Al curtir piel, quien la tiene puede subirle la calidad un escalón.",
		"req": "exp", "contador": "peleteria_exp", "umbral": 100.0},
	{"id": "herreria", "nombre": "Herrería", "tipo": "oficio",
		"desc": "Al fundir y batir metal, quien la tiene le sube la calidad; al forjar, tiene más probabilidad de sacar una rareza mejor.",
		"req": "exp", "contador": "herreria_exp", "umbral": 60.0},
	{"id": "carpinteria", "nombre": "Carpintería", "tipo": "oficio",
		"desc": "Al aserrar tablones, quien la tiene les sube la calidad; al forjar armas mágicas, tiene más probabilidad de sacar una rareza mejor.",
		"req": "exp", "contador": "carpinteria_exp", "umbral": 120.0},
	{"id": "mezcla", "nombre": "Mezcla", "tipo": "oficio",
		"desc": "Al fabricar pociones, quien la tiene puede sacarlas dobles y subirlas de escalón.",
		"req": "exp", "contador": "mezcla_exp", "umbral": 500.0},
	# COCINA: el hermano de Mezcla en el otro fogón. Umbral mas bajo que el de la boticaria porque un
	# plato se hace de uno en uno y rinde dos raciones, mientras que las pociones salen a tandas.
	{"id": "cocina", "nombre": "Cocina", "tipo": "oficio",
		"desc": "Al cocinar, quien la tiene puede sacar ración doble, y lo que prepara alimenta más.",
		"req": "exp", "contador": "cocina_exp", "umbral": 250.0},
	# CAZADOR y AUTORREGEN: solo se DESBLOQUEAN a nivel 1 (solo_nivel_1). Su contador va por DAÑO
	# (hecho / encajado); una vez tuyos, suben de rango con el daño acumulado como los demas.
	{"id": "cazador", "nombre": "Cazador", "tipo": "combate", "solo_nivel_1": true,
		"desc": "Todo lo que entrena quien la tiene cunde un poco más.",
		"req": "exp", "contador": "dano_infligido_exp", "umbral": 150000.0},
	{"id": "reflejos", "nombre": "Reflejos", "tipo": "combate",
		"desc": "Quien la tiene esquiva mejor en combate.",
		"req": "exp", "contador": "esquivas_exp", "umbral": 1000.0,
		"rango_mult": RANGO_MULT_COMBATE},
	{"id": "erudito", "nombre": "Erudito", "tipo": "combate",
		"desc": "Los hechizos de quien la tiene infligen más daño.",
		"req": "exp", "contador": "hechizos_exp", "umbral": 1000.0,
		"rango_mult": RANGO_MULT_COMBATE},
	# El de recitado va mas alto que el de hechizos porque su contador corre MUCHO mas rapido: cada
	# conjuro lanzado suma 1 a hechizos_exp y UNA POR FRASE a recitado_exp (ver contar_frase_recitada),
	# asi que con conjuros de 3-4 lineas sube 3-4 veces mas deprisa. Con el mismo umbral, este perk
	# saldria siempre antes que Erudito.
	{"id": "encantamiento_rapido", "nombre": "Encantamiento rápido", "tipo": "combate",
		"desc": "Quien la tiene recita los conjuros más rápido.",
		"req": "exp", "contador": "recitado_exp", "umbral": 1500.0,
		"rango_mult": RANGO_MULT_COMBATE},
	# Va por daño BLOQUEADO (lo que paras defendiendo), no por daño encajado: es el perk del tanque y
	# tiene que ganarselo levantando la guardia. Ver contar_dano_bloqueado.
	{"id": "autorregeneracion", "nombre": "Autorregeneración", "tipo": "combate", "solo_nivel_1": true,
		"desc": "Quien la tiene recupera algo de vida al principio de cada turno.",
		"req": "exp", "contador": "dano_bloqueado_exp", "umbral": 20000.0},
]
