# ============================================================
# RECOLECTAR: extraccion, mineria, herboristeria, talado y pesca
# ============================================================
extends Node

const _FAENA_SCRIPT := preload("res://scripts/world/faena.gd")


const RETO_MAX := 8.0              # tope de dificultad relativa (enemigo muy superior = mas ganancia)
# Tope de reto SOLO para las stats FISICAS (Fuerza/Resistencia/Agilidad): mas
# bajo que el de Destreza (8) para que no se disparen contra enemigos superiores.
const RETO_MAX_FISICO := 5.0
# SUBIDA DE PRUEBA (20/07): la RECOLECCION rendia demasiado poca stat por pieza — un material base
# daba ~0.6, y farmear se hacia largo. Se multiplica x2.5 la ganancia de los TRES minijuegos de
# recoleccion (mineria, herboristeria, talado), SIN tocar su dificultad (curva_reto y las formulas
# de reto se quedan igual): el minijuego cuesta lo mismo, solo paga mas. La extraccion del cristal
# sube solo x1.5, porque cae de CADA bicho que matas y a x2.5 dispararia la Destreza sobre todo lo
# demas. Numeros a revisar en el playtest -> Excel.
#
# DESTREZA: se entrena en DOS sitios (extraccion del cristal + herboristeria). La planta pesa mas
# POR PIEZA porque es mas escasa y menos perdonable (una pasada por tallo); el cristal cae de cada
# bicho, por eso su multiplicador es el mas bajo.
# Recortadas un 35% (x0.65): la Destreza subia mas que el resto de stats en el playtest, asi
# que se baja la recompensa de sus DOS fuentes por igual (la dificultad del minijuego no se toca).
const GAIN_DESTREZA_MINIJUEGO := 0.88  # extraccion del cristal (era 1.35, x0.65)
const GAIN_DESTREZA_PLANTA := 1.79     # herboristeria, hoz (era 2.75, x0.65)
# FUERZA: la mineria es la primera fuente de Fuerza que no es pegarse con algo.
const GAIN_FUERZA_MINERIA := 2.25      # (0.9 x2.5)
# AGILIDAD: el talado. Talar NO va de fuerza bruta (si fuese Fuerza, entre la mina y la madera
# la Fuerza se dispararia y las demas se quedarian atras): va de COMPAS, o sea de Agilidad. Y
# de paso le da a la Agilidad una fuente fuera del combate, que le faltaba.
const GAIN_AGILIDAD_TALA := 2.5        # (1.0 x2.5; ver GAIN_AGILIDAD_HUIDA sobre el x1.5 deshecho)
# --- Dificultad de la extraccion ---
# La exigencia sale del TIER (categoria) del cristal, NO del enemigo ni del piso: un cristal de
# tier alto es dificil de sacar lo consigas donde lo consigas. Dificultad relativa =
# exigencia_del_tier / (tu Destreza x PESO + SUELO). ~1 = a la par (comodo, sacas intacto); >1
# mas dificil (zona mas pequeña + mas pulsaciones + marcador mas rapido).
#
# EXTRACTION_REQ_POR_TIER[tier] = exigencia de ese tier. Curva elegida por el usuario: suave abajo
# (t1-t3) y subiendo parejo hasta el techo t6 = 420 de Destreza. La Destreza a la que cada tier
# queda "al punto" (dificultad 1.0) es (req - SUELO) / PESO: t1~10, t2~60, t3~120, t4~220, t5~320,
# t6~420. Indice 0 = reserva. PROVISIONAL.
# Categorias 7-10 (t2/t3 profundo y jefes: el minotauro es cat 10) siguen la misma pendiente;
# PROVISIONALES hasta que exista la escalera de enemigos de pisos 7-12. Por ENCIMA de la tabla la
# exigencia se EXTRAPOLA con EXTRACTION_REQ_STEP (ver _extraction_req): escala a cualquier categoria
# sin tener que escribir cientos de entradas a mano.
const EXTRACTION_REQ_POR_TIER: Array = [35.0, 35.0, 70.0, 130.0, 220.0, 320.0, 420.0, 520.0, 620.0, 720.0, 820.0]
const EXTRACTION_REQ_STEP := 100.0   # exigencia extra por cada categoria por encima de la tabla
const EXTRACTION_BASE_ZONE := 0.16      # tamaño de zona a dificultad 1
const EXTRACTION_HITS_MIN := 2          # por bien que se te de, dos toques (uno seria "y listo")
const EXTRACTION_DESTREZA_FLOOR := 30.0 # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO: mantiene la dificultad del novato)
const EXTRACTION_BASE_MARKER := 0.75    # velocidad del marcador a dificultad 1
# TECHO de la velocidad del marcador (recorridos de la barra por segundo).
#
# Es el minijuego mas VIEJO y el unico que no tenia tope: la dificultad lo aceleraba, el piso
# lo aceleraba, y ademas CADA ACIERTO lo acelera otra vez (speed_step). Con la barra midiendo
# ~1150 px, a 0.8 ya iban ~920 px/s, y tras un par de aciertos se ponia en el doble: a esas
# velocidades el marcador salta decenas de pixeles por frame y se ve BORROSO por muchos FPS
# que haya (a 144 estables seguia sin verse nitido). Lo dificil tiene que ser acertar en una
# zona ESTRECHA, no perseguir con la vista algo que ya no se puede seguir.
const EXTRACTION_MARKER_MAX := 1.3

# SUELO del reto A EFECTOS DE VELOCIDAD, comun a los tres minijuegos. La dificultad relativa
# tambien ensancha o estrecha la ventana, y ahi si tiene sentido que baje de 1 (si eres muy
# superior al material, aciertas mas facil). Pero dejarla bajar por debajo de 1 en la VELOCIDAD
# era un error: hacia que el marcador de un veterano fuese al 60-70% de su velocidad base, o
# sea que cuanto mejor eras, mas LENTO y mas aburrido se volvia el minijuego. Justo al reves de
# lo que tiene que pasar. Con el suelo a 1.0, la velocidad base es el MINIMO: lo que la pericia
# te regala es la ventana, no el tedio.
const RECOLECCION_VEL_RETO_MIN := 1.0
const RECOLECCION_VEL_RETO_MAX := 2.5
# PESO de la stat en la DIFICULTAD de la recoleccion (los 4 minijuegos: dificultad =
# exigencia / (stat × PESO + suelo)). Antes la stat entraba 1:1 y la recoleccion se volvia
# trivial en cuanto subias un poco -> "se facilita demasiado rapido". Con un peso < 1, mejorar
# la stat sigue ayudando pero MUCHO mas despacio (tardas en notarlo). Los suelos se subieron a
# la par (20 -> 30) para que el NOVATO conserve su dificultad de arranque; lo que cambia es la
# PENDIENTE de mejora, no el punto de partida. PROVISIONAL (afinar con pruebas/Excel).
const RECOLECCION_STAT_PESO := 0.5
# Pivote para la GANANCIA de Destreza: solo aprendes de verdad si la extraccion
# fue dura PARA TI. Por debajo de este reto la ganancia cae en picado (curva ^2);
# por encima se mantiene. Sube el pivote para castigar mas las extracciones
# faciles (experto sacando de bichos flojos ~0); bajalo para lo contrario.
const EXTRACTION_DESTREZA_PIVOTE := 1.5
# Por ENCIMA del pivote la Destreza SIGUE subiendo con el reto (extraccion
# durisima = novato vs bicho superior = mucha mas Destreza), pero COMPRIMIDA por
# esta pendiente para no dispararse, y con un tope PROPIO mas alto que el global
# RETO_MAX (una extraccion brutal enseña mucho mas que una "solo dificil").
const EXTRACTION_DESTREZA_SLOPE := 0.65
const EXTRACTION_DESTREZA_RETO_MAX := 8.0

# --- RECOLECCION: dificultad de los dos minijuegos ---
# Misma idea que la extraccion (dificultad RELATIVA: lo que exige el material contra la
# stat que lo trabaja), pero cada actividad mira SU stat: la veta pide FUERZA, la planta
# pide DESTREZA.
#
# APAGADO (era 1.10, o sea +10% COMPUESTO por piso). Existia porque solo habia TRES minerales
# para quince pisos: sin el, picar en el piso 12 era igual de facil que en el 1. Con los
# sub-tiers el propio material ya codifica la profundidad (cobre -> veteado -> profundo ->
# hierro -> templado -> negro), asi que el factor pasaba a contar lo mismo DOS VECES.
#
# Y se le iba de las manos: al piso 12 multiplicaba por 2.85 y al 13 por 3.14, con lo que el acero
# pedia una Fuerza de ~2500. Ojo con la lectura facil de ese numero: 999 (ABILITY_CAP) es el tope
# del RANGO VISIBLE de un nivel, NO del total de por vida — el total (stat_total), que es lo que
# mira la recoleccion, no se resetea nunca y encima crece un NIVEL_SPIKE extra en cada ascenso, asi
# que pasar de 999 acumulado es normal. Aun asi 2500 no era "imposible", era peor: como la ganancia
# la frena la curva de ESE nivel, era farmear eternamente para picar la veta de tu propio piso.
#
# Si algun dia vuelve a hacer falta, la pregunta correcta es "¿le falta un sub-tier a este tramo?"
# antes que subir esto.
const RECOLECCION_PISO_FACTOR := 1.0

# MINERIA (pico, Fuerza). La Fuerza ensancha la franja optima Y la baja: un brazo fuerte
# rompe la veta sin tener que cargar el pico hasta arriba.
const MINERIA_FUERZA_FLOOR := 30.0      # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const MINERIA_BASE_VENTANA := 0.22      # ancho de la franja optima a dificultad 1
const MINERIA_BASE_CARGA := 1.15        # velocidad de la barra de carga a dificultad 1 (subida: no dar tanto margen para clavar la banda a stat baja)
const MINERIA_CARGA_MIN := 0.8          # suelo duro: por debajo de esto cargar es esperar
# TECHO de la barra de carga: por encima de esto la barra deja de ser un reto y pasa a ser un
# borron (ver EXTRACTION_MARKER_MAX, que es donde se noto el problema).
const MINERIA_CARGA_MAX := 2.2
const MINERIA_GOLPES_BASE := 3.0        # golpes necesarios a dificultad 1
const MINERIA_PIVOTE := 1.5             # por debajo de este reto, la Fuerza casi no sube
const MINERIA_SLOPE := 0.65
const MINERIA_RETO_MAX := 5.0           # tope FISICO (como el resto de la Fuerza)

# HERBORISTERIA (hoz, Destreza). El nucleo del corte limpio es FINO: aqui no se machaca,
# se acierta. La Destreza lo ensancha y frena la pasada.
const HERB_DESTREZA_FLOOR := 30.0       # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const HERB_BASE_NUCLEO := 0.06          # semiancho del corte limpio a dificultad 1
const HERB_BORDE_MULT := 2.2            # el borde (corte sucio) es este multiplo del nucleo
const HERB_BASE_VEL := 0.9              # pasadas/seg a dificultad 1
# TECHO de la pasada (mismo motivo que MINERIA_CARGA_MAX): lo que hace dificil un tallo es que
# el NUCLEO sea fino, no que el marcador sea imposible de seguir con la vista. Bajado de 1.6:
# con Destreza insuficiente para un material de tier alto la pasada se disparaba y, al ser UNA
# pasada por tallo sin repesca, era literalmente inacertable. Ahora se compensa con mas cortes
# (ver start_herboristeria): el reto se mantiene, pero cada pasada se puede seguir. PROVISIONAL.
const HERB_VEL_MAX := 1.1
const HERB_PIVOTE := 1.5
const HERB_SLOPE := 0.65
const HERB_RETO_MAX := 8.0              # mismo tope que la extraccion: las dos son Destreza

# TALADO (hacha, Agilidad). Aqui no hay punteria: hay COMPAS. La Agilidad ensancha la ventana
# del hachazo y frena el tempo; el resto lo pones tu no perdiendo el ritmo (ver talado.gd).
const TALA_AGILIDAD_FLOOR := 30.0       # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const TALA_BASE_VENTANA := 0.14         # ancho de la ventana a dificultad 1 (bajado de 0.20: a stat baja era demasiado ancha)
const TALA_BASE_TEMPO := 0.75           # vueltas/seg a dificultad 1 (subido de 0.55: el barrido base era muy lento)
# TECHO del tempo: por el mismo motivo que en los otros dos (una ventana que cruza la banda
# tres veces por segundo no es dificil, es ilegible). Y ojo, que los aciertos ACELERAN encima.
const TALA_TEMPO_MAX := 1.2
const TALA_HACHAZOS_BASE := 4.0         # hachazos limpios necesarios a dificultad 1
const TALA_PIVOTE := 1.5
const TALA_SLOPE := 0.65
const TALA_RETO_MAX := 5.0              # tope FISICO (la Agilidad es fisica, como la Fuerza)

# PESCA (caña, RESISTENCIA). La cuarta profesion, y la unica que no se mide en aciertos: se mide en
# AGUANTE. No hay golpes que clavar ni ventanas que acertar; hay que mantener al pez dentro de tu
# tramo mientras el forcejea, y eso dura lo que dure. Por eso paga Resistencia y no Destreza: es la
# stat de sostener el pulso, y hasta ahora solo se entrenaba comiendo golpes en combate.
const PESCA_RESISTENCIA_FLOOR := 30.0   # suelo de skill, como en las otras tres
# Alto del TRAMO VERDE (el que arrastra el pez) a dificultad 1, en fraccion de la barra.
#
# DOS playtests, y el segundo corrigio al primero. Primero se bajo de 0.30 a 0.17 porque el pez de
# inicio no se podia fallar; con eso, un pez de exigencia 150 a Resistencia 150 (o sea CUMPLIENDO su
# requisito) se quedaba en un tramo del 12% de la barra y era incapturable. El error fue recortar el
# ANCHO y la SUBIDA de tension a la vez: son las dos palancas y se movieron en el mismo sentido.
#
# El reparto correcto es este: el ANCHO manda si algo es POSIBLE, y `sube` manda cuanto DURA. Lo que
# hacia trivial al pez de inicio era que se sacaba en 1.9 s, no que el tramo fuera comodo. Asi que el
# ancho vuelve a ser generoso (0.28) y la dureza se la queda `sube`, que se queda en 0.20.
#
# Calibrado para que al cumplir el requisito de un pez el tramo ronde el 0.20 de la barra:
# exigencia 150 con Resistencia 150 -> reto 1.43 -> tramo 0.196.
const PESCA_BASE_TRAMO := 0.28
# El MINIMO sube de 0.06 a 0.10: por debajo de un decimo de barra la linea no se puede pilotar (tiene
# inercia), asi que era un "imposible" disfrazado de dificil.
const PESCA_TRAMO_MIN := 0.10
const PESCA_TRAMO_MAX := 0.30
const PESCA_BASE_VEL := 0.42            # lo que recorre el pez por segundo a dificultad 1
const PESCA_VEL_MAX := 1.15             # techo: un pez que cruza la barra 3 veces/seg no es dificil, es ilegible
const PESCA_BASE_ERRATICO := 0.85       # cada cuanto cambia de idea a dificultad 1
const PESCA_ERRATICO_MAX := 2.4
# Ritmo de la barra de TENSION. Sube despacio y baja mas despacio todavia: la pelea tiene que durar
# lo bastante para que se note el pulso, pero un despiste no puede costarte el pez de golpe.
#
# SUBE: el knob de "cuanto dura la pelea". Fue 0.34 (un pez se sacaba en un parpadeo), luego 0.20
# (demasiado lento: la barra no avanzaba) y se queda en 0.30.
#
# El numero de abajo es el tiempo IDEAL, con la linea clavada dentro del tramo todo el rato, y en la
# practica se tarda bastante mas: para no perder terreno hay que estar dentro entre el 45% y el 60%
# del tiempo segun el reto, asi que la pelea real es facil que dure dos o tres veces eso. Por eso el
# ideal tiene que quedarse CORTO — si el ideal ya son 5 s, la pelea de verdad se hace eterna, que es
# justo lo que paso con 0.20.
const PESCA_SUBE_BASE := 0.30
# Y el SUELO sube de 0.09 a 0.14: contra un pez muy por encima de ti la barra iba tan despacio que
# la pelea no se perdia, se abandonaba.
const PESCA_SUBE_MIN := 0.14
# BAJA: lo que se DESTENSA con la linea fuera del tramo. Contra `sube`, estas dos deciden EL RATIO
# que de verdad manda: la fraccion de tiempo que hay que estar dentro solo para no perder terreno,
# que es `baja / (sube + baja)`.
#
# Bajado de 0.20/0.42 a 0.10/0.16 en dos pasos del mismo playtest. Con 0.24 de techo, un pez con el
# requisito CUMPLIDO exigia estar dentro el 53% del tiempo y uno duro el 63%: a esos niveles no
# estas siguiendo al pez, es que no puedes fallar ni una vez, y la pesca se volvia imposible aunque
# tuvieras la Resistencia que pedia.
#
# Ahora: requisito cumplido -> ~40% dentro; pez muy por encima de ti -> ~53%. La DIFICULTAD no se ha
# tocado y sigue donde debe estar —el tramo, lo rapido que se mueve el pez y lo erratico que es—,
# o sea en SEGUIRLO. Lo que cambia es que seguirlo bien ahora gana, que antes no.
const PESCA_BAJA_BASE := 0.10
const PESCA_BAJA_MAX := 0.16
const PESCA_PIVOTE := 1.5
const PESCA_SLOPE := 0.65
const PESCA_RETO_MAX := 5.0             # tope FISICO (la Resistencia es fisica)
# A UN TERCIO desde el 16/08/2026. Estaba a 2.25 (a la par que la mineria, mismo esfuerzo por nodo),
# pero medido contra el combate salia disparatado: en el tramo del log del playtest, DOS peces daban
# ~2,4 de Resistencia y 23 GOLPES ENCAJADOS daban ~0,5. Un pez valia once golpes, o sea que el tanque
# entrenaba mas echando el sedal que haciendo de tanque. Con 0.75 esos dos peces dan ~0,8 y el
# combate (ya con el daño sin mitigar) ~1,7: pelear pasa a rendir mas que pescar, que es lo suyo.
const GAIN_RESISTENCIA_PESCA := 0.75

# Dificultad CRUDA del ultimo minijuego de extraccion (para la ganancia de Destreza). Es el mismo
# numero que _last_reco_reto en las otras tres profesiones: exigencia / (stat*peso + suelo).
#
# Antes se guardaban la ZONA y las PULSACIONES con que se abrio la pantalla y el reto se reconstruia
# de ahi. Eso era medir el aprendizaje con la REGLA DE LA PRESENTACION, y la presentacion esta
# topada por jugabilidad (la zona no pasa de 0.35 de la barra y las pulsaciones tienen minimo):
# en cuanto superabas al bicho, los dos topes se activaban y el reto se CONGELABA en 0.139 para
# siempre. Un cadaver de rata seguia enseñando lo mismo con Destreza 100 que con 2000, y ademas
# daba igual el tier: los topes borraban la diferencia. Ahora se mide la dificultad de verdad y
# baja hasta cero como las plantas, la mineria y la tala.
var _last_extraction_reto: float = 1.0
# MULTIJUGADOR: net_id del cuerpo que estoy extrayendo (0 = ninguno o partida en solitario). Hace
# falta para DEVOLVER el candado si la extraccion se auto-cancela: en ese caso el nodo del cadaver ya
# esta liberado y no se le puede preguntar su id (ver _on_extraction_finished).
var _extraccion_net_id: int = 0
# Cuanto multiplica el CUCHILLO el botin del cuerpo que estoy extrayendo (1.0 = nada). Se fija al
# abrir (start_extraction, que es donde se sabe la exigencia del cristal) y lo lee _tirar_drop.
var _extraccion_drop_mult: float = 1.0
var _extraction_script: GDScript = preload("res://scripts/ui/extraction.gd")
var _mining_script: GDScript = preload("res://scripts/ui/mining.gd")
var _harvest_script: GDScript = preload("res://scripts/ui/harvest.gd")
var _talado_script: GDScript = preload("res://scripts/ui/talado.gd")
var _fishing_script: GDScript = preload("res://scripts/ui/fishing.gd")

# Tiempo de JUEGO que tarda un nodo de recoleccion picado en reaparecer (~5 min). Vive AQUI y no
# en DungeonFloor porque el mapa (tecla M) tambien lo necesita, y el mapa se abre en el PUEBLO,
# donde no hay piso vivo del que leerlo. PROVISIONAL -> Excel.
const RESPAWN_SEGUNDOS := 300.0

# La DESPENSA (sal y silvestres) tarda el DOBLE. Es el freno de la comida: son pocos por piso
# (1-2 y 2-3) y encima lentos, asi que llenar la despensa es bajar, no plantarse en un pasillo a
# dar vueltas. PROVISIONAL -> Excel, junto con el de arriba.
#
# COMO se aplica, que no es obvio: la cuenta atras se comprueba en CUATRO sitios que solo tienen la
# celda a mano y no saben de que tipo es el nodo (dungeon_floor al construir y al barrer, Net en el
# barrido del host, y el contador del mapa). En vez de cambiar la forma del sello —que viaja por RPC,
# vive en el save y lo lee el plano—, se DESPLAZA el sello: al agotar un nodo lento se guarda
# 'tiempo_mazmorra + RESPAWN_RETRASO_DESPENSA', y todas esas restas contra RESPAWN_SEGUNDOS dan
# entonces los 10 minutos sin tocar ni una. El precio es que el valor guardado ya NO es literalmente
# "cuando lo picaste": es "cuando lo habrias picado si fuera una veta normal".
const RESPAWN_LENTO_SEGUNDOS := 600.0
const RESPAWN_RETRASO_DESPENSA := RESPAWN_LENTO_SEGUNDOS - RESPAWN_SEGUNDOS
const ALBOROTO_RECOLECTAR := 12.0   # picar / talar / recolectar (al cerrar el minijuego)

# PRUEBAS: fuerza el drop al 100%. Poner en false para usar drop_chance real.
var dev_force_drop: bool = false

# La pieza EXTRA de una pasiva de recoleccion puede salir PURA, pero solo si la recogida ha salido
# PERFECTA (INTACTO: cero grietas en la veta, cero fallos en la pasada). Es la segunda via a un
# material puro que existe en el juego — la otra es fundir bien — y por tanto al escalon PRISTINO
# del oficio, que hasta ahora solo abrian el metal bien fundido o la Herreria.
#
# Las dos condiciones son a proposito: la pasiva es 1 entre 500.000, pero una vez la tienes lo que
# decide es tu mano. Recoger regular no da puros ni con la pasiva puesta.
const PASIVA_RECO_PURO := 0.25

# PULSO DE JOYERO ("joyero"), sobre lo que suelta el CUERPO al extraerle el cristal. Van SUMADOS a
# la probabilidad del bicho, no multiplicados: el nucleo de un bicho corriente anda por el 5%, y un
# ×1.05 sobre eso (un 5.25%) no lo notaria nadie. Sumando, ese mismo nucleo pasa al 10% -- el doble.
# Por eso el numero del nucleo es la MITAD que el del material: sumar pesa mucho mas donde la
# probabilidad de partida es pequeña, y con +10 en los dos el nucleo raro dejaba de ser raro.
const PASIVA_JOYERO_DROP := 0.10     # material corriente (babas, pieles)
const PASIVA_JOYERO_NUCLEO := 0.05   # nucleo


# Exigencia de extraccion de una CATEGORIA de cristal. Dentro de la tabla, el valor afinado a mano;
# por ENCIMA de la tabla se extrapola con pendiente fija (EXTRACTION_REQ_STEP), asi escala a
# cualquier categoria (10, 50, 100...) sin escribir cientos de entradas.
func exigencia_extraccion(categoria: int) -> float:
	return _extraction_req(categoria)

func _extraction_req(categoria: int) -> float:
	var cat: int = maxi(1, categoria)
	var ultimo: int = EXTRACTION_REQ_POR_TIER.size() - 1
	if cat <= ultimo:
		return float(EXTRACTION_REQ_POR_TIER[cat])
	return float(EXTRACTION_REQ_POR_TIER[ultimo]) + EXTRACTION_REQ_STEP * float(cat - ultimo)


# Abre el minijuego de extraccion sobre el cuerpo de un enemigo.
func start_extraction(corpse: Node) -> void:
	if Game._active_layer != null or corpse == null:
		return
	var data: EnemyData = corpse.data
	if data == null:
		return
	# MULTIJUGADOR: un cuerpo, un extractor. Se pide el candado a quien simula el piso; si es de
	# otro, avisa y no se abre nada. Cuando hay que esperar respuesta, la pantalla la abre despues
	# Net.extraccion._extraccion_concedida llamando aqui otra vez (ya con el permiso dado).
	if Net.activo and corpse.has_meta("net_id") and not corpse.has_meta("permiso_extraccion"):
		if not Net.extraccion.solicitar_extraccion(corpse.get_meta("net_id")):
			return
		corpse.set_meta("permiso_extraccion", true)

	# Categoria ponderada por el poder del bicho (t).
	var t: float = 0.5
	if corpse.has_method("poder_normalizado"):
		t = corpse.poder_normalizado()
	# El +1 del MUTANTE va dentro (ver EnemyData.categoria_cristal: la comparte el cadaver podrido).
	var categoria: int = data.categoria_cristal(t, bool(corpse.get("mutante")),
		StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &"")
	# Destreza CONSOLIDADA (la del ultimo altar) y con el plato puesto si lo llevas: es la stat de
	# efecto fuera de combate. No se endurece al subir de nivel (a diferencia de la visible, que cae
	# a 0) y no se mueve con la excelia que aun no has descansado. Ver stat_consolidado_eff.
	var eff_destreza: int = int(round(Game.excelia.stat_consolidado_eff("destreza")))
	var cu: ToolData = Game.utiles.cuchillo()
	var tm: Dictionary = Game.utiles.tool_mods(cu)

	# Exigencia por TIER del cristal (no por enemigo ni por piso): un t4 cuesta lo mismo lo saques
	# donde lo saques. La tabla cubre las categorias bajas y por encima se extrapola (ver _extraction_req).
	var req: float = maxf(1.0, _extraction_req(categoria))

	# Dificultad RELATIVA: exigencia del tier / tu DESTREZA (solo Destreza, con peso y suelo).
	# ~1 = a la par; >1 mas dificil. Subir Destreza sigue facilitando los tiers altos.
	var difficulty: float = req / (float(eff_destreza) * RECOLECCION_STAT_PESO + EXTRACTION_DESTREZA_FLOOR)
	# EL CUCHILLO SOLO ENSANCHA LA ZONA: su afinidad entra en el denominador de ESTA dificultad y de
	# ninguna otra. El marcador y las pulsaciones salen de la de arriba, como si no lo llevaras (asi lo
	# pidio el jefe: margen para acertar, no un minijuego mas lento ni mas corto). Por ir dividiendo,
	# el alivio decae solo con el tier del cristal, igual que en los otros minijuegos.
	var d_zona: float = _reto_recoleccion(req, float(eff_destreza), EXTRACTION_DESTREZA_FLOOR,
		float(tm["afinidad"]))
	var zone_ratio: float = clampf(EXTRACTION_BASE_ZONE / d_zona, 0.05, 0.35)

	# Pulsaciones: base del enemigo, ajustadas por la DIFICULTAD:
	#   dificil (enemigo muy superior) -> MAS pulsaciones (~2x = +1, ~3x = +2...);
	#   facil (tu muy superior) -> MENOS. El cuchillo NO resta (ver arriba).
	# El minimo baja a DOS: superar a un bicho tiene que notarse en que lo despachas rapido, y con
	# el suelo en tres, a un carnicero veterano una rata le costaba lo mismo que el primer dia. En
	# uno no se queda a proposito: una extraccion no puede ser un "toque y listo".
	var ajuste_hits: int = 0
	if difficulty >= 1.0:
		ajuste_hits = floori(difficulty) - 1
	else:
		ajuste_hits = -(floori(1.0 / difficulty) - 1)
	var required_hits: int = maxi(EXTRACTION_HITS_MIN,
		data.extraction_hits + ajuste_hits)
	# LA QUE ENSEÑA, aparte: con la Destreza INTERNA (lo ganado hasta el ultimo golpe) y SIN el plato.
	# Y SIN el cuchillo, al reves que la afinidad en los otros minijuegos: alli entra en la excelia
	# porque la herramienta quita golpes y asi la excelia POR GOLPE sale plana (ver _reto_recoleccion).
	# El cuchillo no quita ninguna pulsacion, asi que cada extraccion cuesta lo mismo y paga lo mismo.
	# Ni la zona ni las pulsaciones entran aqui: las dos estan topadas por jugabilidad y con ellas el
	# aprendizaje se congelaba.
	_last_extraction_reto = req / (float(Game.excelia.stat_total("destreza"))
		* RECOLECCION_STAT_PESO + EXTRACTION_DESTREZA_FLOOR)
	# Lo que hace falta al CERRAR para el botin (ver _tirar_drop): el multiplicador del cuchillo se
	# fija aqui, con la exigencia del cristal que sale, y se lee alli.
	_extraccion_drop_mult = Upgrades.cuchillo_drop_mult(float(tm["afinidad"]), req)
	# Marcador: mas rapido cuanto mas DIFICIL (ahora la dificultad la pone el TIER, no el piso),
	# con TECHO y con SUELO (ver RECOLECCION_VEL_RETO_MIN: ser bueno no puede frenar el marcador).
	var marker_speed: float = EXTRACTION_BASE_MARKER \
		* clampf(difficulty, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX)
	marker_speed = minf(marker_speed, EXTRACTION_MARKER_MAX)
	var speed_step: float = 0.15
	print("[reco] extraccion tier %d (req %.0f) · Destreza %.0f (crudo %d) -> reto %.2f (zona con cuchillo %.2f, paga %.2f)  (zona %.3f, marcador %.2f, pulsaciones %d)%s, perdona %d, drop x%.2f" % [
		categoria, req, Game.excelia.stat_consolidado_eff("destreza"), Game.excelia.stat_total("destreza"),
		difficulty, d_zona, _last_extraction_reto, zone_ratio, marker_speed, required_hits,
		_log_herramienta(cu, tm), int(tm["perdona"]), _extraccion_drop_mult])

	var ex: Control = _extraction_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(categoria, required_hits, zone_ratio, marker_speed, speed_step, corpse,
		int(tm["perdona"]))
	ex.extraction_finished.connect(_on_extraction_finished.bind(corpse))
	# MULTIJUGADOR: el net_id del cuerpo, para poder DEVOLVER el candado si la extraccion se cancela
	# sola. Se guarda aqui porque en ese caso el nodo ya esta liberado cuando toca soltarlo.
	_extraccion_net_id = int(corpse.get_meta("net_id")) if corpse.has_meta("net_id") else 0
	# De rodillas junto al cuerpo, en el mapa (ver scripts/world/faena.gd).
	_abrir_faena("extraer", corpse, ex, cu, Game.menus_juego.Modal.EXTRACCION)


# 'corpse' SIN tipar a proposito: al salir del piso a media extraccion se libera con la escena, y
# pasar una instancia liberada a un parametro TIPADO revienta en Godot 4 (la trampa de net.gd). Se
# lee siempre con is_instance_valid() antes de tocarlo.
func _on_extraction_finished(cristal: Cristal, progreso: float, corpse) -> void:
	Game.modales.salir_modal(Game._active_layer)
	_cerrar_faena()
	# El minijuego se juega con ESPACIO, que ahora es TAMBIEN la tecla de atacar/interactuar:
	# sin esto, la ultima pulsacion del minijuego te lanzaria contra el bicho que tengas al
	# lado nada mas volver al mapa.
	Game.menus_juego._bloquear_interaccion_jugador()
	var net_id: int = _extraccion_net_id
	_extraccion_net_id = 0
	if is_instance_valid(corpse):
		corpse.extracted = true  # ya no se puede volver a extraer
		# MULTIJUGADOR: avisar a quien simula el piso para que consuma el cuerpo DE VERDAD y suelte
		# el candado. Su baja despawnea los espejos de todos, asi que el cadaver desaparece para
		# todo el mundo y nadie puede volver a extraerlo.
		if Net.activo and corpse.has_meta("net_id"):
			Net.extraccion.notificar_extraido(corpse.get_meta("net_id"))
		if corpse.has_method("desvanecer"):
			corpse.desvanecer()  # el cuerpo se desvanece y desaparece
	elif Net.activo and net_id != 0:
		# MULTIJUGADOR: la extraccion se AUTO-CANCELO (el cuerpo se libero con el piso viejo porque
		# alguien me saco de aqui; ver extraction.gd). El cuerpo NO se ha consumido, asi que hay que
		# devolver el candado: si no, ese cuerpo se queda diciendo "lo trabaja tu compañero" para
		# siempre. El net_id se guarda al abrir porque aqui el nodo ya no existe para preguntarselo.
		Net.extraccion.soltar_extraccion(net_id)
	if is_instance_valid(Game._active_layer):
		Game._active_layer.queue_free()
	Game._active_layer = null

	if cristal != null and not cristal.se_pierde():
		Game.cristales.anadir(cristal)
		# Pasiva RNG de extraccion: tira por conseguirla y, si la tienes, un cristal extra igual.
		Game.excelia.rodar_pasiva("reco_extraccion")
		if Game.excelia.tiene_pasiva("reco_extraccion"):
			var extra := Cristal.new()
			extra.categoria = cristal.categoria
			extra.calidad = cristal.calidad
			Game.cristales.anadir(extra)
			print("[pasiva] +1 cristal por 'Pulso de joyero'.")
		print("Obtienes cristal categoria ", cristal.categoria,
			" (", cristal.calidad_texto(), "). Total: ", Game.cristales.total())
		var cant_cristal: int = 2 if Game.excelia.tiene_pasiva("reco_extraccion") else 1
		_aviso_recogida("Cristal T%d" % cristal.categoria, cant_cristal, cristal.calidad_texto())
		# Destreza: subes mas cuanto mas dificil era el cuerpo PARA TI. Mismo trato exacto que las
		# otras tres profesiones (ver _on_herboristeria_finished y sus hermanas): la dificultad
		# cruda -> curva_reto -> ganar, con los mismos pivote/pendiente/tope. Asi un veterano
		# destripando ratas deja de aprender, y un tier alto le sigue enseñando.
		Game.excelia.ganar_recoleccion("destreza", Game.excelia.curva_reto(_last_extraction_reto, EXTRACTION_DESTREZA_PIVOTE,
			EXTRACTION_DESTREZA_SLOPE, EXTRACTION_DESTREZA_RETO_MAX), GAIN_DESTREZA_MINIJUEGO)
	else:
		print("El cristal se rompio: lo has perdido.")
		# Y AUN ASI entrena, en proporcion a las pulsaciones que clavaste. Esta era la unica de las
		# cuatro profesiones que al fallar no pagaba NADA (el ganar estaba dentro del bloque de
		# exito), asi que un cristal de tier alto que se te partia en la ultima pulsacion —lo mas
		# dificil que habias hecho— no enseñaba nada. Ver ganar_recoleccion.
		if cristal != null:
			Game.excelia.ganar_recoleccion("destreza", Game.excelia.curva_reto(_last_extraction_reto, EXTRACTION_DESTREZA_PIVOTE,
				EXTRACTION_DESTREZA_SLOPE, EXTRACTION_DESTREZA_RETO_MAX), GAIN_DESTREZA_MINIJUEGO,
				RETO_MAX, progreso, false)

	# Lo que deja el bicho (probabilidad baja; en pruebas, 100%). La CALIDAD del material
	# la hereda de TU cristal: si lo sacaste intacto, el material sale intacto (premia el
	# minijuego, no el grindeo).
	if cristal != null and is_instance_valid(corpse) and corpse.data != null:
		_tirar_drop(corpse, _calidad_material_de_cristal(cristal.calidad))


# Tira (o no) lo que suelta el monstruo. Son DOS tiradas independientes, y esa separacion
# es justo el punto del modelo de familias:
#   - el material CORRIENTE (la baba): frecuente, va a las pociones.
#   - el NUCLEO: raro de verdad, va a mejorar el equipo.
# Un bicho puede dejar los dos, uno, o ninguno. Aparecen en el SUELO (se recogen con F)
# DESPUES de que el cuerpo se desvanezca.
# Calidad de UNA pieza que suelta el cuerpo, con el Pulso de joyero puesto. Se tira POR PIEZA (una
# piel puede salir pura y su nucleo no), y solo si la extraccion fue PERFECTA: la calidad del
# material la hereda del cristal (ver _calidad_material_de_cristal), asi que INTACTO aqui significa
# exactamente "sacaste el cristal sin una grieta".
func _calidad_joyero(calidad: MaterialItem.Calidad, joyero: bool) -> MaterialItem.Calidad:
	if not joyero or calidad != MaterialItem.Calidad.INTACTO:
		return calidad
	if randf() >= PASIVA_RECO_PURO:
		return calidad
	return MaterialItem.Calidad.PURO


func _tirar_drop(corpse: Node, calidad: MaterialItem.Calidad) -> void:
	var data: EnemyData = corpse.data
	var caidos: Array[MaterialItem] = []

	# Factor por PROFUNDIDAD: el mismo bicho rinde menos en los pisos donde acaba de aparecer y
	# llega al 100% mas abajo. Es lo que hace que bajar a por SU material compense. Afecta a las
	# dos tiradas por igual, y los jefes salen a 1.0 solos (ver EnemyData.drop_factor_piso).
	# EL PISO DEL CADAVER, no el de la maquina (30/10): en la sala, que lleva varios pisos, current_floor no es el suyo.
	var f_piso: float = data.drop_factor_piso(PisoVivo.numero_de(corpse))

	# PULSO DE JOYERO: sube las DOS probabilidades (ver PASIVA_JOYERO_*) y, si la extraccion salio
	# perfecta, cada pieza que caiga puede salir PURA. El bonus se suma DESPUES del factor de piso:
	# es tu pulso, no el bicho, asi que no se diluye por bajar a un piso donde ese bicho rinde poco.
	var joyero: bool = Game.excelia.tiene_pasiva("reco_extraccion")
	var mas: float = PASIVA_JOYERO_DROP if joyero else 0.0
	var mas_n: float = PASIVA_JOYERO_NUCLEO if joyero else 0.0

	# PLATO DE LA FORTUNA (🍀). Dos palancas distintas y las dos del LIDER: el botin cae al suelo para
	# el grupo entero, asi que no tiene sentido promediar quien ha comido que.
	#   - suerte: MULTIPLICA las probabilidades. Va antes del clamp para que no regale un 100%.
	#   - doble:  cuando el material ya ha salido, a veces sale el doble. Se tira aparte a proposito —
	#     asi el golpe de suerte se ve (sale el DOBLE de baba, no un 3% mas de nada).
	# La tirada de cocina de mas abajo NO las lleva, por lo mismo que no lleva el factor de piso.
	var lid: PersonajeData = Game.grupo.lider()
	var suerte: float = lid.estados_drop_mult if lid != null else 1.0
	var doble: float = lid.estados_drop_doble if lid != null else 0.0

	# MUTANTE (mini-jefe): suelta como dos. Se aplica a las dos tiradas de material y NO a la de
	# cocina: lo que tiene que compensar de pelear un mini-jefe es su NUCLEO, que es lo que va al
	# equipo; que un bicho enorme deje el doble de filetes no le interesa a nadie.
	var mut: float = float(EnemyData.mult_mutante(bool(corpse.get("es_boss")), corpse.data.grado_de(true,
		StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &""))["botin"]) \
		if bool(corpse.get("mutante")) else 1.0

	# CUCHILLO DE DESOLLAR: multiplica, como la suerte, lo que ya tiene el bicho (ver
	# Upgrades.cuchillo_drop_mult). Solo material y nucleo: la carne se queda como esta, lo pidio el jefe.
	var cuchillo_m: float = _extraccion_drop_mult
	_extraccion_drop_mult = 1.0
	var chance: float = 1.0 if dev_force_drop else clampf(data.drop_chance * f_piso * suerte * mut * cuchillo_m + mas, 0.0, 1.0)
	if data.drop_material != null and randf() < chance:
		var cuantos: int = randi_range(maxi(1, data.drop_cantidad_min), maxi(1, data.drop_cantidad_max))
		if doble > 0.0 and randf() < doble:
			cuantos *= 2
		for _i in range(cuantos):
			caidos.append(MaterialItem.crear(data.drop_material, _calidad_joyero(calidad, joyero)))

	var chance_n: float = 1.0 if dev_force_drop else clampf(data.nucleo_chance * f_piso * suerte * mut * cuchillo_m + mas_n, 0.0, 1.0)
	if data.nucleo != null and randf() < chance_n:
		caidos.append(MaterialItem.crear(data.nucleo, _calidad_joyero(calidad, joyero)))
		# El nucleo tambien puede salir doble: es lo caro, y dejarlo fuera haria que el plato solo se
		# notase en la baba, que es justo lo que menos falta te hace.
		if doble > 0.0 and randf() < doble:
			caidos.append(MaterialItem.crear(data.nucleo, _calidad_joyero(calidad, joyero)))

	# LA RUNA (08/10/2026): casi nunca del normal, mucho de sus mutantes (Runas.DROP_RUNA por grado). Sin factor de
	# piso, suerte ni cuchillo: es lo que se gana por PELEARSE con el mutante, no por desollar bien.
	if data.drop_runa != null:
		var grado: int = data.grado_de(bool(corpse.get("mutante")),
			StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &"")
		var p_runa: float = 1.0 if dev_force_drop else float(Runas.DROP_RUNA[clampi(grado, 0, Runas.DROP_RUNA.size() - 1)])
		if randf() < p_runa:
			caidos.append(MaterialItem.crear(data.drop_runa, MaterialItem.Calidad.NORMAL))

	# TERCERA tirada, la de COCINA (carne, y mañana pescado). Va aparte de las dos de arriba y no la
	# tocan ni el factor de piso ni el Pulso de joyero, a proposito:
	#   - el factor de piso existe para que bajar a por EL MATERIAL de un bicho compense; la carne es
	#     un ingrediente, y una rata del piso 1 tiene la misma que la del 4.
	#   - el joyero es una pasiva de EXTRACCION de cristales: no hace mejor carnicero a nadie.
	var chance_x: float = 1.0 if dev_force_drop else clampf(data.drop_extra_chance, 0.0, 1.0)
	if data.drop_extra != null and randf() < chance_x:
		var cuantos_x: int = randi_range(maxi(1, data.drop_extra_min), maxi(1, data.drop_extra_max))
		for _i in range(cuantos_x):
			caidos.append(MaterialItem.crear(data.drop_extra, calidad))

	if caidos.is_empty():
		return

	var pos: Vector2 = corpse.global_position
	var parent: Node = corpse.get_parent()

	# Esperamos a que el cuerpo termine de desvanecerse, y entonces dejamos lo suyo
	# en el suelo donde estaba.
	await get_tree().create_timer(0.7).timeout
	if parent == null or not is_instance_valid(parent):
		return
	for item in caidos:
		var donde: Vector2 = pos + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		# MULTIJUGADOR: por la red, para que el suelo sea el MISMO para todos y lo arbitre el host
		# (quien llega primero se lo lleva). Era el unico drop del juego que se plantaba en local
		# saltandose Net: el compañero no llegaba a ver el botin siquiera. Misma via que soltar_item.
		Net.suelo.solicitar_soltar(item, donde)
		print("El monstruo deja en el suelo: ", item.nombre(), " (", item.calidad_texto(), ")")


# Calidad del material que cae, HEREDADA de la del cristal que extrajiste (mismo enum en
# Cristal y MaterialItem). Asi lo que dejas el bicho refleja como te salio el minijuego:
# cristal intacto -> material intacto. Unico matiz: un cristal ROTO (se pierde) no deja el
# material tambien roto (seria doble castigo y ademas ROTO se descarta): baja a DAÑADO, que
# el material bruto -baba, cuero- es mas resistente que el cristal fragil y sobrevive pobre.
func _calidad_material_de_cristal(cal: int) -> MaterialItem.Calidad:
	return mini(int(cal), int(MaterialItem.Calidad.DANADO))


# ============================================================
#  RECOLECCION: mineria (veta -> pico -> FUERZA) y herboristeria (planta -> hoz -> DESTREZA)
#  Los dos abren su pantalla igual que la extraccion (CanvasLayer + arbol en pausa), pero
#  el minijuego de dentro NO se parece: ver mining.gd y harvest.gd.
# ============================================================

# Cuanto exige un material A ESA PROFUNDIDAD (la roca esta mas apretada abajo).
# El piso es parametro (y no siempre current_floor) porque los ENCARGOS calculan lo que pasaria en un
# piso al que no estas: se manda gente al 5 desde el pueblo.
func _exigencia_material(m: MaterialData, piso: int = -1) -> float:
	if m == null:
		return 1.0
	var p: int = Game.current_floor if piso < 0 else piso
	return maxf(1.0, m.exigencia * pow(RECOLECCION_PISO_FACTOR, float(p - 1)))


# DIFICULTAD de un minijuego de recoleccion: lo duro que es el material contra tu stat (con suelo).
# ~1 = a la par. La comparten los cinco, por eso vive aqui y no copiada en cada start_*.
#
# CADA MINIJUEGO LA LLAMA DOS VECES, y la diferencia esta solo en la stat que le pasa:
#   - la 'd' que ARMA el minijuego  -> stat_consolidado_eff(): lo del ultimo altar, CON el plato.
#     Comer te facilita la accion, y la excelia que aun no has consolidado no cuenta todavia.
#   - la 'd_reto' que PAGA la excelia -> stat_total(): el interno crudo y SIN plato. Lo que aprendes
#     no puede depender de lo que hayas cenado (ver el aviso de stat_total).
# Antes era UNA sola sobre stat_total_eff (interno + plato), que juntaba los dos errores.
#
# 'afinidad' es lo que aporta la HERRAMIENTA (Upgrades.tool_mods) y entra en el DENOMINADOR, o sea
# que una herramienta mejor te mide como si fueras mas bueno en ese oficio. Ver el bloque de
# TOOL_AFINIDAD_TIER en upgrades.gd para el porque va aqui y no ensanchando la ventana. Y va en LAS
# DOS: eso NO se separa. Estuvo separado (con herramienta para el minijuego, sin ella para la
# excelia) con la idea de que craftear un pico no te recortara la Fuerza por veta, y MEDIDO hacia lo
# contrario de lo que decia querer: como el pico ademas quita GOLPES, el nodo pagaba lo mismo pero
# costaba menos, o sea un +50% de excelia POR GOLPE DADO — la herramienta regalaba entrenamiento,
# justo lo que la cabecera de tool_data.gd dice que no debe hacer. Acopladas, la excelia por golpe
# se queda PLANA (~0.5 con y sin pico).
#
# 'stat' va en FLOAT y no en int: el plato sale con decimales, y redondearlo aqui se comia buena
# parte del bonus en las stats bajas, que es justo donde se tiene que notar.
func _reto_recoleccion(exigencia: float, stat: float, suelo: float, afinidad: float = 0.0) -> float:
	return exigencia / (stat * RECOLECCION_STAT_PESO + suelo + afinidad)


# Coletilla de la herramienta para el log de los tres minijuegos. Es EL instrumento con el que se
# mide el balance de las herramientas: si no sale por consola, ajustar TOOL_AFINIDAD_TIER es a ciegas.
func _log_herramienta(t: ToolData, tm: Dictionary) -> String:
	if not Game.utiles.es_herramienta_forjada(t):
		return "  ·  sin herramienta (basica)"
	var m: Dictionary = Game.desgaste.meta_de(t)
	return "  ·  %s T%d %s (banda %d): afinidad +%.0f, -%d" % [
		t.tipo_texto(), int(m.get("tier", 1)),
		Upgrades.rareza_nombre(int(m.get("rareza", 0))), int(m.get("banda", 0)),
		float(tm["afinidad"]), int(tm["golpes_menos"])]


# --- MINERIA ---
# 'nodo' va SIN TIPAR (es un ResourceNode, que no tiene class_name): asi GDScript deja
# leerle lo suyo (material_data, celda) sin pelearse con el tipo estatico.
func start_mineria(nodo) -> void:
	if Game._active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var p: ToolData = Game.utiles.pico()
	var tm: Dictionary = Game.utiles.tool_mods(p)

	# DOS dificultades: la que ARMA el minijuego y la que PAGA la excelia. Ver _reto_recoleccion para
	# el reparto (consolidado+plato vs interno crudo) y por que la afinidad del pico va en LAS DOS.
	var d: float = _reto_recoleccion(_exigencia_material(m), Game.excelia.stat_consolidado_eff("fuerza"),
		MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(Game.excelia.stat_total("fuerza")),
		MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))

	# La Fuerza ensancha la franja optima Y la baja (no necesitas cargar tanto el pico).
	var ancho: float = clampf(MINERIA_BASE_VENTANA / d, 0.06, 0.30)
	var ini: float = clampf(0.45 * d, 0.15, 1.0 - ancho - 0.05)
	var carga: float = MINERIA_BASE_CARGA \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.06 * float(Game.current_floor - 1)
	# El techo se aplica AL FINAL, con el piso ya dentro: si se aplicara antes, la profundidad
	# volveria a colarse por encima de el.
	carga = clampf(carga, MINERIA_CARGA_MIN, MINERIA_CARGA_MAX)
	var golpes: int = clampi(roundi(MINERIA_GOLPES_BASE * d), 2, 8) - int(tm["golpes_menos"])
	golpes = maxi(2, golpes)

	_last_reco_reto = d_reto
	print("[reco] mineria %s · piso %d · Fuerza %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (franja %.3f, carga %.2f, golpes %d)%s" % [
		m.nombre, Game.current_floor, Game.excelia.stat_consolidado_eff("fuerza"), Game.excelia.stat_total("fuerza"),
		_exigencia_material(m), d, d_reto, ancho, carga, golpes,
		_log_herramienta(p, tm)])
	var ex: Control = _mining_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, golpes, ini, ancho, carga)
	ex.mineria_finished.connect(_on_mineria_finished.bind(nodo))
	_abrir_faena("picar", nodo, ex, p)


func _on_mineria_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		Game.bolsa_pesca.guardar_material(item)
		Game.materiales_taller.descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = Game.excelia._botin_extra_reco("reco_mineria", item.data, int(item.calidad))
		print("Sacas ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", Game.bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("La veta se deshace en escombro: no sacas nada.")
	# La FUERZA se entrena aunque la pieza salga rota (has picado igual), pero en proporcion a los
	# golpes que llegaste a dar bien: ver ganar_recoleccion.
	Game.excelia.ganar_recoleccion("fuerza", Game.excelia.curva_reto(_last_reco_reto, MINERIA_PIVOTE, MINERIA_SLOPE, MINERIA_RETO_MAX),
		GAIN_FUERZA_MINERIA, RETO_MAX_FISICO, progreso, not item.se_pierde())


# --- HERBORISTERIA ---
func start_herboristeria(nodo) -> void:
	if Game._active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var h: ToolData = Game.utiles.hoz()
	var tm: Dictionary = Game.utiles.tool_mods(h)

	# La que arma el minijuego y la que paga la excelia. Ver _reto_recoleccion.
	var d: float = _reto_recoleccion(_exigencia_material(m), Game.excelia.stat_consolidado_eff("destreza"),
		HERB_DESTREZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(Game.excelia.stat_total("destreza")),
		HERB_DESTREZA_FLOOR, float(tm["afinidad"]))

	var nucleo: float = clampf(HERB_BASE_NUCLEO / d, 0.015, 0.14)
	var borde: float = nucleo * HERB_BORDE_MULT
	# El techo (HERB_VEL_MAX) estaba declarado pero NO se aplicaba: la pasada podia dispararse
	# con el piso y volverse imposible de seguir con la vista, que es justo lo que el techo
	# existia para evitar. Ahora se aplica, y con el suelo comun al otro lado.
	var vel: float = HERB_BASE_VEL \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.05 * float(Game.current_floor - 1)
	vel = minf(vel, HERB_VEL_MAX)
	# Mas cortes (tope 8, antes 5) para compensar el techo de velocidad mas bajo (HERB_VEL_MAX):
	# un material exigente pide mas tallos seguibles en vez de una sola pasada imposible.
	var cortes: int = clampi(2 + floori(d), 2, 8) - int(tm["golpes_menos"])
	cortes = maxi(2, cortes)

	_last_reco_reto = d_reto
	print("[reco] herboristeria %s · piso %d · Destreza %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (nucleo %.3f, vel %.2f, cortes %d)%s" % [
		m.nombre, Game.current_floor, Game.excelia.stat_consolidado_eff("destreza"), Game.excelia.stat_total("destreza"),
		_exigencia_material(m), d, d_reto, nucleo, vel, cortes,
		_log_herramienta(h, tm)])
	var ex: Control = _harvest_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, cortes, nucleo, borde, vel)
	ex.recoleccion_finished.connect(_on_herboristeria_finished.bind(nodo))
	_abrir_faena("segar", nodo, ex, h)


func _on_herboristeria_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		Game.bolsa_pesca.guardar_material(item)
		Game.materiales_taller.descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = Game.excelia._botin_extra_reco("reco_herboristeria", item.data, int(item.calidad))
		print("Recoges ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", Game.bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("La planta queda hecha jirones: no sirve.")
	# Como sus hermanas: entrena aunque la planta quede hecha jirones, en proporcion a los cortes
	# limpios que le llegaste a dar (ver ganar_recoleccion).
	Game.excelia.ganar_recoleccion("destreza", Game.excelia.curva_reto(_last_reco_reto, HERB_PIVOTE, HERB_SLOPE, HERB_RETO_MAX),
		GAIN_DESTREZA_PLANTA, RETO_MAX, progreso, not item.se_pierde())


# --- TALADO ---
func start_talado(nodo) -> void:
	if Game._active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var a: ToolData = Game.utiles.hacha()
	var tm: Dictionary = Game.utiles.tool_mods(a)

	# La que arma el minijuego y la que paga la excelia. Ver _reto_recoleccion.
	var d: float = _reto_recoleccion(_exigencia_material(m), Game.excelia.stat_consolidado_eff("agilidad"),
		TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(Game.excelia.stat_total("agilidad")),
		TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))

	# La Agilidad ensancha la ventana del hachazo y frena el tempo. El hacha, al bajar la dificultad,
	# hace las dos cosas a la vez y ademas quita hachazos: por eso se nota como "esta hacha va
	# conmigo" y no como un numerito suelto (ver Upgrades.TOOL_AFINIDAD_TIER).
	var ancho: float = clampf(TALA_BASE_VENTANA / d, 0.05, 0.26)
	var tempo: float = TALA_BASE_TEMPO \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.05 * float(Game.current_floor - 1)
	tempo = minf(tempo, TALA_TEMPO_MAX)
	# SUELO 2, como la mineria y la herboristeria. Era 4, y sin ninguna razon escrita: el talado era
	# el unico de los tres con suelo propio. Lo malo no era el tronco de inicio, era que ese 4 se
	# comia el -N de la herramienta justo arriba — una hacha EPICA y una PRISTINA de veta profunda
	# daban los mismos 4 hachazos en las CUATRO maderas, o sea que la mejor del juego no se
	# distinguia de una decente. Con 2 se separan, y el material facil se despacha igual de rapido
	# que una veta de cobre o un tallo, que es lo coherente.
	var hachazos: int = clampi(roundi(TALA_HACHAZOS_BASE * d), 2, 9) - int(tm["golpes_menos"])
	hachazos = maxi(2, hachazos)

	_last_reco_reto = d_reto
	print("[reco] talado %s · piso %d · Agilidad %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (ventana %.3f, tempo %.2f, hachazos %d)%s" % [
		m.nombre, Game.current_floor, Game.excelia.stat_consolidado_eff("agilidad"), Game.excelia.stat_total("agilidad"),
		_exigencia_material(m), d, d_reto, ancho, tempo, hachazos,
		_log_herramienta(a, tm)])
	var ex: Control = _talado_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, hachazos, ancho, tempo)
	ex.talado_finished.connect(_on_talado_finished.bind(nodo))
	_abrir_faena("talar", nodo, ex, a)


func _on_talado_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		Game.bolsa_pesca.guardar_material(item)
		Game.materiales_taller.descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = Game.excelia._botin_extra_reco("reco_talado", item.data, int(item.calidad))
		print("Sacas ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", Game.bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("El tronco se raja en astillas: no sacas nada.")
	# Como en la mineria: la Agilidad se entrena aunque el tronco se raje, pero SEGUN LO QUE HICISTE
	# (ver ganar_recoleccion): siete hachazos limpios de nueve enseñan, aunque no te lleves la madera.
	Game.excelia.ganar_recoleccion("agilidad", Game.excelia.curva_reto(_last_reco_reto, TALA_PIVOTE, TALA_SLOPE, TALA_RETO_MAX),
		GAIN_AGILIDAD_TALA, RETO_MAX_FISICO, progreso, not item.se_pierde())


# --- PESCA ---
# El cuarto minijuego, y el unico que NO esconde el mundo. 'nodo' va sin tipar (es un FishingSpot,
# que no tiene class_name), como en los otros tres.
#
# Ojo con lo que NO hace esto: no llama a _abrir_pantalla ni a esconder_mundo. La pantalla se monta
# a mano, en una capa que se pega a un lado y deja ver el charco, el hilo y al pez agitandose. Y el
# MODAL ya lo empujo el estanque al lanzar la caña (fishing_spot._lanzar): el bloqueo del jugador
# empieza cuando echas el sedal, no cuando aparece la barra.
func start_pesca(nodo, data: MaterialData, cm: float) -> void:
	if Game._active_layer != null or nodo == null or data == null:
		return
	var c: ToolData = Game.utiles.cana()
	var tm: Dictionary = Game.utiles.tool_mods(c)

	# Misma tuberia de dificultad que las otras tres: una arma el minijuego y otra paga la excelia,
	# con la afinidad de la caña DENTRO de las dos (ver el bloque largo de _reto_recoleccion).
	var d: float = _reto_recoleccion(_exigencia_material(data), Game.excelia.stat_consolidado_eff("resistencia"),
		PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(data), float(Game.excelia.stat_total("resistencia")),
		PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))

	# La Resistencia ENSANCHA tu tramo (aguantas al pez con mas margen) y CALMA la barra: el pez se
	# mueve mas despacio para ti y la tension sube mas rapido. No pesca por ti: sigues teniendo que
	# seguirlo con la mano.
	var tramo: float = clampf(PESCA_BASE_TRAMO / d, PESCA_TRAMO_MIN, PESCA_TRAMO_MAX)
	var vel: float = minf(PESCA_BASE_VEL * clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX)
		+ 0.03 * float(Game.current_floor - 1), PESCA_VEL_MAX)
	var erratico: float = minf(PESCA_BASE_ERRATICO * d, PESCA_ERRATICO_MAX)
	var sube: float = maxf(PESCA_SUBE_BASE / d, PESCA_SUBE_MIN)
	var baja: float = minf(PESCA_BAJA_BASE * d, PESCA_BAJA_MAX)

	_last_reco_reto = d_reto
	print("[reco] pesca %s (%.0f cm) · piso %d · Resistencia %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (tramo %.3f, vel %.2f, err %.2f, +%.2f/-%.2f)%s" % [
		data.nombre, cm, Game.current_floor, Game.excelia.stat_consolidado_eff("resistencia"), Game.excelia.stat_total("resistencia"),
		_exigencia_material(data), d, d_reto,
		tramo, vel, erratico, sube, baja, _log_herramienta(c, tm)])

	var ex: Control = _fishing_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(data, cm, tramo, vel, erratico, sube, baja)
	ex.pesca_finished.connect(_on_pesca_finished.bind(nodo))

	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(ex)
	Game._active_layer = layer


# La barra ha terminado. AQUI NO SE COBRA EL PEZ: solo se cierra la capa y se le dice al estanque
# como fue. El pez es tuyo cuando LLEGA A TUS MANOS por el hilo (ver cobrar_pesca), ni un frame
# antes -- que es justo lo que se pidio: nada de "has conseguido X" con el bicho aun en el agua.
func _on_pesca_finished(logrado: bool, progreso: float, nodo) -> void:
	if is_instance_valid(Game._active_layer):
		Game._active_layer.queue_free()
	Game._active_layer = null
	# La RESISTENCIA se entrena aunque se te escape, en proporcion a lo que aguantaste: ver
	# ganar_recoleccion. Se paga aqui (y no en cobrar_pesca) porque el esfuerzo fue la pelea.
	Game.excelia.ganar_recoleccion("resistencia", Game.excelia.curva_reto(_last_reco_reto, PESCA_PIVOTE, PESCA_SLOPE, PESCA_RETO_MAX),
		GAIN_RESISTENCIA_PESCA, RETO_MAX_FISICO, progreso, logrado)
	# Pescar hace ruido: el mismo alboroto que picar una veta.
	Game.reloj_pisos.sumar_alboroto(ALBOROTO_RECOLECTAR)
	if is_instance_valid(nodo) and nodo.has_method("terminar_lucha"):
		nodo.terminar_lucha(logrado)


# EL PEZ YA ESTA EN TUS MANOS. Lo llama el estanque cuando el bicho termina de venir por el hilo.
# Es el unico sitio donde el pez entra en la bolsa y donde salta el aviso de material obtenido.
func cobrar_pesca(data: MaterialData, cm: float) -> void:
	print("Pescas %s de %.1f cm." % [data.nombre, cm])
	_embolsar_pez(data, cm)
	# Pasiva RNG de recoleccion. No pasa por _botin_extra_reco (que clona la calidad de la pieza
	# original) porque el eje del pez no es la calidad sino la TALLA: la pieza extra se sortea entera,
	# asi que puede salirte mas grande que la que acabas de sacar. Y con eso, batirte el record.
	Game.excelia.rodar_pasiva("reco_pesca")
	if Game.excelia.tiene_pasiva("reco_pesca"):
		print("[pasiva] +1 %s por 'Muñeca de pescador'." % data.nombre)
		_embolsar_pez(data, data.talla_desde(MaterialData.tirada_talla()))


func _embolsar_pez(data: MaterialData, cm: float) -> void:
	var item := MaterialItem.crear(data, MaterialItem.Calidad.NORMAL)
	item.cm = cm
	# El REGISTRO va ANTES de embolsar: es lo que decide si esta pieza lleva corona, y el inventario
	# se lo pregunta al registro (MaterialItem.es_record).
	var record: bool = Game.bolsa_pesca.apuntar_pesca(data.id, cm)
	var corona: int = item.corona()
	# La CORONA es lo gordo y va primero: es un premio permanente de la especie, no un "por ahora".
	var nueva: bool = corona != MaterialData.Corona.NINGUNA and not Game.bolsa_pesca.tiene_corona(data.id, corona)
	Game.bolsa_pesca.apuntar_corona(data.id, corona)
	Game.bolsa_pesca.guardar_material(item)
	Game.materiales_taller.descubrir(data)
	_aviso_recogida(item.nombre(), 1, "%s cm" % StatusEffects._TTextosEstado.num(snappedf(cm, 0.1)))
	if corona != MaterialData.Corona.NINGUNA:
		print("[pesca] %s: %s (%.1f cm)" % [data.nombre, MaterialData.corona_texto(corona), cm])
		_aviso_recogida(item.nombre(), 1, "¡%s%s!" % [
			MaterialData.corona_texto(corona).to_upper(), "  (NUEVA)" if nueva else ""])
	elif record:
		_aviso_recogida(item.nombre(), 1, "tu mayor hasta ahora")


# Dificultad del ultimo minijuego de recoleccion (para la ganancia de stat al terminar).
var _last_reco_reto: float = 1.0


# Aviso de RECOGIDA a la izquierda (el feed de pildoras del HUD). No bloqueante; si no hay HUD en
# escena (p.ej. en pruebas) no pasa nada. Mismo patron que los toasts de pasivas: via grupo "hud".
func _aviso_recogida(nombre: String, cantidad: int = 1, calidad_txt: String = "") -> void:
	if Net.cartera.captura_aviso(nombre, cantidad, calidad_txt):   # en la sala: sale en la pantalla de quien recoge
		return
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_recogida"):
		hud.mostrar_recogida(nombre, cantidad, calidad_txt)


# Monta la pantalla de un minijuego encima del mapa y congela el mundo. Lo comparten la
# mineria y la herboristeria (la extraccion lo hace a mano por su cuenta, ya estaba escrito).
func _abrir_pantalla(pantalla: Control, modal: int = Game.menus_juego.Modal.RECOLECCION) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(pantalla)
	Game._active_layer = layer
	Game.modales.entrar_modal(modal, layer)
	esconder_mundo(true)
	# Ahora el minijuego es un medidor pequeño (ver MedidorFaena): en esta pantalla de respaldo se
	# centra, que es donde iba cuando ocupaba la pantalla entera.
	pantalla.position = ((pantalla.get_viewport_rect().size - pantalla.size) * 0.5).round()


# LA FAENA EN EL MAPA (ver scripts/world/faena.gd): el hermano de _abrir_pantalla para los minijuegos
# que ya se ven jugando. NO esconde el mundo -- es justo lo que se quiere ver --, y el medidor del
# minijuego va en una capa como siempre, pero pequeño y al lado del personaje. El modal es el mismo
# (pausa el arbol en solitario, como la pesca). Si no hay jugador en el mapa (una escena de pruebas),
# cae a la pantalla de siempre y el minijuego se juega igual.
var _faena: Node = null
var _cerro_una_faena: bool = false   # ¿lo que se esta cerrando era una faena? (ver _cerrar_recoleccion)

func _abrir_faena(nombre: String, nodo, pantalla: Control, herramienta: ToolData,
		modal: int = Game.menus_juego.Modal.RECOLECCION) -> void:
	var jugador: Node = get_tree().get_first_node_in_group("player")
	if jugador == null or not jugador.has_method("empezar_faena"):
		_abrir_pantalla(pantalla, modal)
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(pantalla)
	Game._active_layer = layer
	Game.modales.entrar_modal(modal, layer)
	var meta: Dictionary = Game.objetos.item_meta.get(herramienta, {}) if herramienta != null else {}
	_faena = _FAENA_SCRIPT.new()
	layer.add_child(_faena)
	_faena.empezar(nombre, nodo, jugador, pantalla, layer, int(meta.get("tier", 1)),
		Game.mejora.mejoras_actuales(herramienta) if Game.utiles.es_herramienta_forjada(herramienta) else 0)


# Deshace lo de _abrir_faena (o lo de _abrir_pantalla, si se cayo a ella). Lo llaman los dos cierres:
# el de la recoleccion y el de la extraccion.
func _cerrar_faena() -> void:
	if _faena != null and is_instance_valid(_faena):
		_faena.cerrar()
	else:
		esconder_mundo(false)
	_faena = null


# ESCONDE (o devuelve) el mapa mientras hay una pantalla modal encima.
#
# Pausar el arbol congela la LOGICA, pero no el DIBUJADO: la mazmorra entera (miles de
# ColorRect de suelo y muro, los bichos, sus conos de vision) se seguia RENDERIZANDO cada
# frame por detras de una pantalla opaca que la tapa entera. Godot no descarta lo que queda
# oculto en 2D. O sea: pagabamos el coste de pintar el piso completo para no verlo, y quien
# lo pagaba era el minijuego, que es lo unico que se mueve rapido y donde se nota.
#
# El HUD y las barras NO se van con esto: cuelgan de CanvasLayer, que no es un CanvasItem y
# no hereda la visibilidad del mundo. Y tapados por la pantalla modal quedan igual que antes.
func esconder_mundo(esconder: bool) -> void:
	var escena: Node = get_tree().current_scene
	if escena is CanvasItem:
		(escena as CanvasItem).visible = not esconder


# Cierra el minijuego y AGOTA el recolectable: la veta picada no vuelve a estar entera, ni
# ahora ni cuando vuelvas al piso (su celda queda apuntada en la memoria del piso).
func _cerrar_recoleccion(nodo) -> void:
	Game.modales.salir_modal(Game._active_layer)
	_cerro_una_faena = _faena != null and is_instance_valid(_faena)
	_cerrar_faena()
	Game.menus_juego._bloquear_interaccion_jugador()   # el minijuego se juega a ESPACIAZOS: que no ataque al salir
	if is_instance_valid(nodo):
		# CUANTO tarda ESTE en volver. Se decide AQUI porque es el unico punto de la cadena que
		# tiene el nodo delante: de aqui en adelante solo viaja la celda (ver
		# RESPAWN_RETRASO_DESPENSA para el porque de un retraso y no una duracion).
		var retraso: float = RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0
		# MULTIJUGADOR: el agotado pasa por el host, que suelta el lock de la veta y lo difunde
		# a TODOS (Net.recoleccion._agotar_celda hace aqui mismo el marcar_agotado + agotar del nodo).
		if Game.arena_mapa.es_arena():
			# La arena no recuerda nada: el nodo se gasta y ya (ver resource_node.interactuar).
			if nodo.has_method("agotar"):
				nodo.agotar()
		else:
			Net.recoleccion.notificar_agotado(nodo.celda, Game.current_floor, retraso)
		# ALBOROTO: picar y talar suenan. Menos que pelear, pero un rato dando golpes a una veta
		# tambien te delata y ayuda a cebar un brote. CON FAENA se suma POR GOLPE (ver
		# faena.REACCION), que es lo que deja contarlo tambien a la maquina que simula el piso cuando
		# el que trabaja es otro; aqui solo queda el respaldo de la pantalla sin jugador.
		if not _cerro_una_faena:
			Game.reloj_pisos.sumar_alboroto(ALBOROTO_RECOLECTAR)
	if is_instance_valid(Game._active_layer):
		Game._active_layer.queue_free()
	Game._active_layer = null
