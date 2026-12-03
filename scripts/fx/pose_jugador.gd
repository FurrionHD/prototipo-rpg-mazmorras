# ============================================================
#  pose_jugador.gd  (class_name PoseJugador)
#  EL ESQUELETO DEL PERSONAJE: la UNICA definicion de como se mueve. No dibuja nada.
#
#  POR QUE EXISTE, Y POR QUE ES LO PRIMERO QUE SE ESCRIBIO. El personaje no es un dibujo, son
#  MUCHOS apilados: el cuerpo, cinco piezas de armadura, el arma de cada mano y tu icono en la
#  cabeza. Hornear cada combinacion es imposible (4 categorias x 5 ranuras x 10 armas x 3 escudos
#  x 8 direcciones x 8 animaciones son millones de imagenes), asi que se hornea cada CAPA por
#  separado y se apilan en el juego.
#
#  Y eso solo funciona si todas las capas se mueven EXACTAMENTE igual. No "parecido": igual al
#  pixel. Si el peto calculara su propio balanceo y el cuerpo el suyo, en el tercer fotograma la
#  coraza iria medio pixel por delante del torso y el personaje se veria descosido -- un fallo que
#  no da error, que solo se ve en movimiento y que es dificilisimo de localizar mirando codigo.
#
#  De ahi la regla: aqui viven los PUNTOS (donde cae la cadera, el hombro, la mano en este
#  fotograma) y cada capa se limita a colgar sus elipses de ellos. La coraza no baila respecto al
#  torso porque no es que se hayan dibujado a juego: es que comparten el punto.
#
#  Y de ahi tambien lo demas que vive aqui aunque parezca de otro sitio: el LIENZO, la lista de
#  ANIMACIONES y la PROYECCION. Son las tres cosas que todas las capas tienen que hacer igual, asi
#  que tenerlas en un solo sitio no es orden, es lo que hace que apilar funcione. Una capa con otro
#  lienzo o con un fotograma de mas ya no encaja, y no habria como notarlo hasta verlo torcido.
#
#  EL SISTEMA DE COORDENADAS, que es lo que hay que tener en la cabeza para leer los numeros:
#     * origen  = el suelo, entre los dos pies.
#     * +X      = a la DERECHA DE LA PANTALLA cuando el personaje mira al sur (o sea, hacia ti).
#                 Ojo con esto: si te mira de frente, SU mano derecha te queda a la IZQUIERDA, y
#                 por eso MANO_DER tiene la x negativa. Los nombres son del personaje, no tuyos.
#     * +Y      = hacia donde mira (la profundidad).
#     * +Z      = arriba.
#  Todo en unidades de MUNDO, las mismas que usan los bichos (ver SpriteLienzo.UNIDADES_POR_CELDA).
#  Nada de pixeles hasta el ultimo paso, que es 'proyectar'.
#
#  LO QUE NO ESTA AQUI: como se dibuja cada cosa. Este archivo no sabe que es un peto ni que es una
#  espada; sabe donde esta la mano. Los tonos, las elipses y las paletas son de cada capa.
# ============================================================

extends RefCounted
class_name PoseJugador


# ============================================================
#  EL TAMAÑO
# ============================================================
# De la planta a la coronilla, en unidades de mundo. Referencias para no perder el sitio: la rata
# mide 24 de largo, el jabali 28 y el slime 34 de diametro.
#
# EMPEZO EN 37, SE DOBLO A 74, Y BAJO A 60. Los dos movimientos tienen su motivo y conviene tener
# los dos, porque el segundo parece deshacer el primero y no lo hace:
#
#   1. A 37, EL PERSONAJE NO ERA MAS GRANDE QUE UNA RATA. Una rata de 24 unidades de largo, tumbada
#      y vista a 45 grados, ocupa en pantalla casi lo mismo que una persona de 37 de pie. El bicho
#      dejaba de leerse como un bicho: parecia otro humanoide. El tamaño relativo es informacion de
#      juego -- dice si lo que se te acerca es una alimaña o un rival --, y estaba mintiendo.
#
#   2. A 37, NO CABIA EL DIBUJO. 37 unidades son 32 celdas de alto, y de ahi un brazo salia de tres
#      o cuatro pixeles de ancho: todo contorno y nada de relleno (ver cuerpo_sprites.gd). No es que
#      los brazos estuvieran mal dibujados, es que a esa resolucion no hay brazo que dibujar.
#
#   3. Y A 74 SOBRABA TRONCO. Lo que hacia falta no era un personaje grande sino una CABEZA grande:
#      es lo que se ve desde arriba en el mapa, donde va tu imagen y donde ira el casco. Al pasar a
#      proporcion cabezona (ver CABEZA_R) la cabeza se lleva el 40% del alto, asi que se puede bajar
#      el total a 60 y AUN ASI la cabeza sale mas grande que a 74:
#
#         alto total        37      74      60
#         diametro cabeza    8      18      24
#         veces una rata   1,5x    3,1x    2,5x
#
#      O sea que bajar de 74 a 60 no deshace nada de 1 ni de 2: la cara se ve mejor que nunca y el
#      personaje le sigue sacando dos cabezas y media a una rata. Lo unico que se pierde es alto de
#      tronco, que es justo lo que sobraba.
#
# EL PIXEL NO CRECE, CRECE LA REJILLA. Es la regla de todo el proyecto (ver
# SpriteLienzo.UNIDADES_POR_CELDA y la cabecera de rata_sprites.gd): un personaje mas grande se
# dibuja con MAS CELDAS, nunca con celdas mas gordas. Por eso 'escala_sprite' no se toca al mover
# esto: lo unico que cambia es el lado del lienzo (60 -> 84 celdas).
const ALTO_MUNDO := 60.0

# El lienzo es CUADRADO y del mismo lado para TODAS las capas. Cuadrado porque al girar manda la
# diagonal, y del mismo lado porque si no, no se pueden apilar.
#
# Sale de MEDIR, no de calcular: tiene que caber el personaje entero con el arma mas larga
# (el mandoble en alto), girado en diagonal, desplazado por el paso adelante del golpe y volcado en
# la caida de la muerte. El validador de recortes de hornear_sprites.gd es el que dice si se queda
# corto, y avisa por capa.
const LIENZO_FACTOR := 1.60


# ============================================================
#  LA TABLA DE ANIMACIONES
# ============================================================
# La lista es UNA para todas las capas. Que el peto tenga las mismas animaciones que el cuerpo no
# se comprueba: es que las dos las sacan de aqui.
#
# 'dirs' y 'marcos' no son iguales en todas, y el reparto es el mismo que ya tienen los bichos por
# los mismos motivos:
#   * 'encaje' y 'muerte' van en UNA sola direccion. Solo se ven en la pantalla de combate, y ahi
#     al personaje se le mira siempre de frente; las otras siete serian imagenes que no mira nadie.
#   * 'cadaver' es justo lo contrario -- UN marco por cada una de las ocho -- porque en el mapa no
#     se te ve morir, pero puedes haber caido mirando a cualquier lado.
#   * 'encaje' a 18 fps NO ES NEGOCIABLE: es lo que espera CombatFX.T_ENCAJE (0,22 s x 4 marcos).
#     Con cualquier otro numero el golpe se reproduce estirado o comprimido.
const ANIMS := [
	{"n": "idle", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "sigilo", "loop": true, "fps": 5.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "walk", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "correr", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "golpe", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# CON EL ARMA FUERA (cerca de un enemigo). 'guardia*' son idle/andar/correr con el arma en alto,
	# NO se bifurca idle/walk/correr para no doblar el atlas del cuerpo y la ropa. 'desenvainar' es
	# la transicion (envaina -> mano). 'golpe_izq' es el golpe con la mano mala (dual), 'golpe_2m'
	# el tajo con las dos manos (hacha/martillo/mandoble).
	{"n": "guardia", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 5, "ultimo": true},
	# El de MARTILLO y MANDOBLE (24/09): acaba EXACTO en su guardia (guardia_2m), o el arma saltaba al pasar
	# de una a otra. 8 marcos a 22 fps = lo mismo que el de siempre (player._DESENVAINAR_DUR, 5/14 s).
	{"n": "desenvainar_2m", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "golpe_izq", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "golpe_2m", "loop": false, "fps": 15.0, "dirs": 8, "marcos": 12, "ultimo": true},
	# LAS HABILIDADES A DOS MANOS en el combate del mapa (24/09, pedidas por el jefe). Ocho direcciones:
	# en el mapa se golpea hacia donde se apunta. 'en_alto' es la CARGA (Martillo de guerra, Tajo del
	# verdugo: el arma arriba hasta soltarla) y 'tajo_2m' lo que la suelta (y el Tajo devastador);
	# 'clavar' el Temblor; 'molinete' la espada extendida (el GIRO no esta aqui: lo da el juego cambiando
	# de direccion, ver CombatTactico._girar_molinete); 'barrido_2m' el Segar; 'grito' el Grito de guerra.
	{"n": "guardia_2m", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_2m_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_2m_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "en_alto", "loop": true, "fps": 3.0, "dirs": 8, "marcos": 4, "ultimo": false},
	{"n": "tajo_2m", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "clavar", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "molinete", "loop": true, "fps": 2.0, "dirs": 8, "marcos": 1, "ultimo": false},
	# 17,5 fps: los dos barridos acaban a 0,2 s uno del otro, como sus dos golpes (CombatFX.T_ENCADENADO).
	{"n": "barrido_2m", "loop": false, "fps": 17.5, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "grito", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# EL HACHA GRANDE (24/09). 'hendedura_2m' el hachazo vertical desde la guardia (sin carga); 'hachazo_2m'
	# el Hachazo brutal (un barrido enorme que se clava); 'carniceria_2m' sus tres barridos a 0,2 s uno de
	# otro (20 fps x 16 marcos); 'gancho_2m' el Desgarro (estira y tira hacia ti); 'mirada' la Sed de sangre.
	# Sus impactos, en CombatFX.IMPACTO_ANIM_MAPA: retocar una = retocar su impacto.
	{"n": "hendedura_2m", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "hachazo_2m", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "carniceria_2m", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 16, "ultimo": true},
	{"n": "gancho_2m", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "mirada", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 12, "ultimo": true},
	# LA DAGA (24/09): su guardia (la de su referencia: brazo estirado al frente y la daga AL REVES) y el
	# desenvainar que acaba en ella (mismo ritmo que el de dos manos).
	{"n": "guardia_daga", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_daga_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_daga_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_daga", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# Sus golpes (24/09). 'tajo_daga' se REPITE en cada puñalada (Rafaga, basico), alternando manos con
	# dos dagas; 'tajo_daga_solo' es el de Desaparecer, con la otra daga envainada; 'lanzar_humo' tira la
	# bomba; 'punalada_daga' la estocada (Puñalada, Oportunista); 'afilar_veneno' el Filo emponzoñado.
	# Sus impactos, en CombatFX.IMPACTO_ANIM_MAPA: retocar una = retocar su impacto.
	{"n": "tajo_daga", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "tajo_daga_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "tajo_daga_solo", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "punalada_daga", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 9, "ultimo": true},
	{"n": "punalada_daga_izq", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 9, "ultimo": true},
	{"n": "lanzar_humo", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "afilar_veneno", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 10, "ultimo": true},
	# EL ESTOQUE (24/09). Sus DOS guardias (su referencia de esgrima): la de siempre, en garde de ataque, y
	# la DEFENSIVA mientras dura En guardia ('guardia_estoque_def', mas baja y con la hoja pegada). Sus
	# golpes: 'estocada_estoque' el fondo (basico, Paso ligero, Punzada al nervio), 'estocada_honda' la
	# Penetrante, 'finta_estoque' amago + fondo (Fintas, una por golpe), 'pinchazo_estoque' el pinchazo corto
	# sin fondo de la Danza (uno por golpe, avanzando) y 'ponerse_en_guardia' el gesto de En guardia.
	# Sus impactos, en CombatFX.IMPACTO_ANIM_MAPA: retocar una = retocar su impacto.
	{"n": "guardia_estoque", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_def", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_estoque", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "estocada_estoque", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "estocada_honda", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "finta_estoque", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "pinchazo_estoque", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "ponerse_en_guardia", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# LA ESPADA CORTA (25/09): con una ('_espada'), con dos ('_espada2', y '_izq' si pega la izquierda) y con
	# escudo ('_esc'). Sus impactos, en CombatFX.IMPACTO_ANIM_MAPA: retocar una = retocar su impacto.
	{"n": "guardia_espada", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_espada", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_espada", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "reves_espada", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "barrido_espada", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_bajo_espada", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_paso_espada", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "defensa_espada", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada2", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada2_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada2_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_espada2", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_espada2", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_espada2_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "reves_espada2", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "reves_espada2_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "barrido_espada2", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "barrido_espada2_izq", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_bajo_espada2", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_bajo_espada2_izq", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_paso_espada2", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "tajo_paso_espada2_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "defensa_espada2", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada_esc", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada_and_esc", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_espada_cor_esc", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_espada_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_espada_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "reves_espada_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "barrido_espada_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_bajo_espada_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "tajo_paso_espada_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	# LA MAZA PEQUEÑA (26/09): con una ('_maza'), con dos ('_maza2', y '_izq' si pega la izquierda) y con escudo
	# ('_maza_esc'). Todas en _pose_maza. El Aplastamiento solo va con escudo; con dos no hay.
	{"n": "guardia_maza", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_maza", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "mazazo_maza", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rompe_maza", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "culatazo_maza", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "demoledor_maza", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "aliento_maza", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "muro_maza", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "defensa_maza", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "aplasta_maza", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "guardia_maza2", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza2_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza2_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_maza2", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "mazazo_maza2", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "mazazo_maza2_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rompe_maza2", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "rompe_maza2_izq", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "culatazo_maza2", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "culatazo_maza2_izq", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "demoledor_maza2", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "aliento_maza2", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "muro_maza2", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "defensa_maza2", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza_esc", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza_and_esc", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_maza_cor_esc", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_maza_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "mazazo_maza_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rompe_maza_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "culatazo_maza_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "demoledor_maza_esc", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "aplasta_maza_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "aliento_maza_esc", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "muro_maza_esc", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# LA ESPADA LARGA (25/09, PoseLarga): sin escudo ('_larga') y con el ('_larga_esc').
	# EL BASTON (26/09, PoseBaston): cruzado en diagonal a dos manos, y sus habilidades.
	{"n": "guardia_baston", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_baston_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_baston_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_baston", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "defensa_baston", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "golpe_baston", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "bastonazo_baston", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "sello_baston", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "viento_baston", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "foco_baston", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "velo_baston", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "conjuro_baston", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	# EL ARCO Y LA BALLESTA (03/10, PoseDistancia).
	{"n": "guardia_arco", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_arco_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_arco_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_arco", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "guardia_ballesta", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_ballesta_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_ballesta_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_ballesta", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# Los basicos: el arco suelta en el marco 8 y la ballesta dispara en el 4 y recarga (CombatFX.IMPACTO_ANIM_MAPA).
	{"n": "disparo_arco", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "disparo_ballesta", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 14, "ultimo": true},
	# Las habilidades (03/10). Las del arco sueltan en t = 0,72 (salvo la que suelta desde tenso); las de la ballesta
	# disparan en t = 0,3, y la Andanada en 0,45. Sus segundos en CombatFX.IMPACTO_ANIM_MAPA.
	{"n": "perfora_arco", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "clava_arco", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "lluvia_arco", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 18, "ultimo": true},
	{"n": "salto_arco", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "tensar_arco", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 9, "ultimo": true},
	{"n": "suelta_arco", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tensado_arco", "loop": true, "fps": 6.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "defensa_arco", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "pesado_ballesta", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 14, "ultimo": true},
	{"n": "perno_ballesta", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 14, "ultimo": true},
	{"n": "clavo_ballesta", "loop": false, "fps": 18.0, "dirs": 8, "marcos": 14, "ultimo": true},
	{"n": "andanada_ballesta", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "recarga_ballesta", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "defensa_ballesta", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	# LA FLORITURA DE LA VARITA (26/09, PoseBaston): la izquierda con la varita; la derecha en la guardia de lo que lleve.
	{"n": "floritura", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "floritura_daga", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "floritura_estoque", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "floritura_espada", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "floritura_larga", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "floritura_maza", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "guardia_larga", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_larga_and", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_larga_cor", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_larga", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_larga", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rota_larga", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "pesado_larga", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "desarme_larga", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "estocada_larga", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "voto_larga", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "voz_larga", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "defensa_larga", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_larga_esc", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_larga_and_esc", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_larga_cor_esc", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_larga_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "tajo_larga_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rota_larga_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "pesado_larga_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "desarme_larga_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "estocada_larga_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "voto_larga_esc", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "voz_larga_esc", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# LAS DE ESCUDO (25/09, PoseLarga), con cualquier arma de una mano.
	{"n": "golpe_escudo", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "embestida_escudo", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "provoca_escudo", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "amparo_escudo", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "rodela_escudo", "loop": false, "fps": 14.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "carne_escudo", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "escolta_escudo", "loop": false, "fps": 16.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# LA POSTURA DE DEFENSA (el Defender, 24/09: "se nos olvido en todas las armas"). Una por combinacion;
	# MunecoJugador elige cual ('defensa_N' -> la suya) y se queda en ella hasta su turno.
	{"n": "defensa_1m", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "defensa_escudo", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "defensa_2m", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "defensa_daga", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "defensa_estoque", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	# Y las mismas CON ESCUDO (el escudo delante, ver _pose): MunecoJugador las pone si lleva escudo.
	{"n": "guardia_estoque_esc", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_and_esc", "loop": true, "fps": 8.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_cor_esc", "loop": true, "fps": 11.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "guardia_estoque_def_esc", "loop": true, "fps": 4.0, "dirs": 8, "marcos": 8, "ultimo": false},
	{"n": "desenvainar_estoque_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 8, "ultimo": true},
	{"n": "estocada_estoque_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 10, "ultimo": true},
	{"n": "estocada_honda_esc", "loop": false, "fps": 20.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "finta_estoque_esc", "loop": false, "fps": 22.0, "dirs": 8, "marcos": 12, "ultimo": true},
	{"n": "pinchazo_estoque_esc", "loop": false, "fps": 24.0, "dirs": 8, "marcos": 7, "ultimo": true},
	{"n": "ponerse_en_guardia_esc", "loop": false, "fps": 12.0, "dirs": 8, "marcos": 8, "ultimo": true},
	# 'ancla': la unica direccion que se hornea de una anim de 'dirs': 1. Encaje y muerte van al
	# NORTE (4, de espaldas): en combate el jugador mira a los enemigos, no a la camara. Sin 'ancla'
	# la de una direccion es la 0 (sur), que es lo que valia cuando "se te veia de frente".
	{"n": "encaje", "loop": false, "fps": 18.0, "dirs": 1, "ancla": 4, "marcos": 4, "ultimo": true},
	{"n": "muerte", "loop": false, "fps": 10.0, "dirs": 1, "ancla": 4, "marcos": 8, "ultimo": true},
	{"n": "cadaver", "loop": false, "fps": 1.0, "dirs": 8, "marcos": 1, "ultimo": false},
	# LAS FAENAS de recolectar (ver scripts/world/faena.gd). UNA sola direccion, el ESTE (2): el
	# personaje se coloca siempre a un lado del recurso, y el otro lado es este mismo dibujo VOLTEADO
	# (idea del jefe: asi no se dibujan ocho direcciones de cada faena). De lado es ademas donde mejor
	# se lee un golpe de arriba abajo: el arco entero cae en el plano de la pantalla.
	# 'picar': 0 guardia, 1-3 alzar (los fija la CARGA del minijuego), 4-7 descarga (impacto en el 6).
	{"n": "picar", "loop": false, "fps": 14.0, "dirs": 1, "ancla": 2, "marcos": 8, "ultimo": true},
	# 'talar': 0 remate (= el 7, para que empalme), 1-3 armar el hachazo a la derecha, 4-7 el barrido
	# lateral hasta el tronco (impacto en el 6). Ver _pose_talar.
	{"n": "talar", "loop": false, "fps": 14.0, "dirs": 1, "ancla": 2, "marcos": 8, "ultimo": true},
	# 'segar': agachado, la mano izquierda sujeta la mata y la derecha da el tajo corto con la hoz.
	# Mismo reparto que talar (0 = 7 remate, 1-3 armar, 4-7 tajo con el corte en el 6).
	{"n": "segar", "loop": false, "fps": 16.0, "dirs": 1, "ancla": 2, "marcos": 8, "ultimo": true},
	# 'extraer': de rodillas junto al cadaver, la izquierda apoyada en el cuerpo y la derecha metiendo
	# el cuchillo de arriba abajo. Mismo reparto (0 = 7 remate, 1-3 alzar, 4-7 el corte en el 6).
	{"n": "extraer", "loop": false, "fps": 16.0, "dirs": 1, "ancla": 2, "marcos": 8, "ultimo": true},
]

# Las faenas, por su nombre base. Las capas que se ven "envainadas" (la espada a la cadera) tambien
# salen en ellas, y cada herramienta en la mano sale SOLO en la suya (ver ArmaSprites.HERRAMIENTA_ANIM).
const FAENAS := ["picar", "talar", "segar", "extraer"]
# En que fotograma de cada faena empieza la DESCARGA y en cual pega. La faena arranca la animacion
# desde el primero al soltar el golpe, y del segundo sale cuando saltan las esquirlas.
const FAENA_DESCARGA := {"picar": 4, "talar": 4, "segar": 4, "extraer": 4}
const FAENA_IMPACTO := {"picar": 6, "talar": 6, "segar": 6, "extraer": 6}
# Las que se ARMAN CON LA CARGA del minijuego (el pico sube mientras mantienes). Las demas van de
# COMPAS: tras cada golpe se vuelven a armar solas y esperan armadas al siguiente.
const FAENA_CARGA := ["picar"]


# El nombre de animacion que le toca a un estado del mapa. Vive aqui, y no en player.gd, por lo
# mismo que SpritesEnemigo.animacion no vive en enemy.gd: la necesitan el jugador, el compañero, el
# jugador remoto y el visor, y cuatro copias de la misma regla acaban divergiendo -- en una
# pantalla el personaje corre y en la otra pasea.
#
# 'modo' es el movement_mode de player.gd: 0 sigilo, 1 andar, 2 correr.
# 'desenvainado' = lleva el arma FUERA (hay un enemigo cerca). 'golpe_variante': 0 mano derecha,
# 1 mano izquierda (dual), 2 a dos manos.
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/pose/. LO NUEVO VA EN SU TEMA, no aqui.
const _TMontajeEsqueleto = preload("res://scripts/fx/pose/montaje_esqueleto.gd")   # montar el esqueleto
const _TProyeccion = preload("res://scripts/fx/pose/proyeccion.gd")   # proyectar y agarrar
const _TPosesBasicas = preload("res://scripts/fx/pose/poses_basicas.gd")   # poses de siempre
const _TPosesGuardias = preload("res://scripts/fx/pose/poses_guardias.gd")   # guardias y desenvainar
const _TPosesEstoque = preload("res://scripts/fx/pose/poses_estoque.gd")   # estoque, defensas y muerte
const _TPosesEspada = preload("res://scripts/fx/pose/poses_espada.gd")   # espada
const _TPosesMaza = preload("res://scripts/fx/pose/poses_maza.gd")   # maza
# <<< FIN DE LOS TEMAS >>>


static func animacion(mirada: Vector2, modo: int, moviendose: bool, golpeando: bool = false,
		desenvainado: bool = false, golpe_variante: int = 0) -> String:
	var d: int = SpriteLienzo.dir8(mirada)
	if golpeando:
		return "%s_%d" % [["golpe", "golpe_izq", "golpe_2m"][clampi(golpe_variante, 0, 2)], d]
	# Agachado manda sobre todo lo demas: en sigilo el arma se queda envainada (no delatas la
	# silueta de guardia) y la pose es la de siempre. Poner el idle de pie al pararte delataba el
	# sigilo: se te veia levantarte cada vez que soltabas la tecla.
	if modo == 0:
		return "sigilo_%d" % d
	if desenvainado:
		if not moviendose:
			return "guardia_%d" % d
		return "guardia_cor_%d" % d if modo == 2 else "guardia_and_%d" % d
	if not moviendose:
		return "idle_%d" % d
	return "correr_%d" % d if modo == 2 else "walk_%d" % d


# La pose de estar tirado en el suelo, hermana de la de arriba. Un marco por direccion.
static func cadaver(mirada: Vector2) -> String:
	return "cadaver_%d" % SpriteLienzo.dir8(mirada)


# ============================================================
#  EL LIENZO Y LA PROYECCION
# ============================================================

# Cuantas celdas de lado. Par, para que el centro caiga limpio entre dos pixeles y no medio dentro
# de uno (si no, el personaje cojea medio pixel al girar).
static func celdas(esc: float = 1.0) -> int:
	var lado: int = int(ceil(ALTO_MUNDO * esc * LIENZO_FACTOR / SpriteLienzo.UNIDADES_POR_CELDA))
	return lado + (lado % 2)


static func lienzo(esc: float = 1.0) -> Vector2i:
	var l: int = celdas(esc)
	return Vector2i(l, l)


# El origen (los pies) dentro del lienzo. Centrado a lo ancho y BAJO a lo alto: por debajo de los
# pies solo hace falta sitio para la sombra y para lo que asome al caerse, mientras que por arriba
# tiene que caber el personaje entero con el arma levantada.
static func origen(esc: float = 1.0) -> Vector2:
	var l: float = float(celdas(esc))
	return Vector2(l * 0.5, l * 0.80)


# A que altura del NODO caen los pies, en pixeles de mundo.
#
# El nodo del personaje esta en el centro de su caja de colision de 32x32, y esa caja es el sitio
# que ocupa EN EL SUELO. Los pies no van en el centro de esa caja sino cerca de su borde de abajo:
# asi el cuerpo queda por encima del hueco que ocupa, que es como se lee la profundidad en una vista
# a 45 grados. Puestos en el centro, el personaje parece hundido hasta las rodillas en su propia
# casilla; puestos en el borde justo, flota.
#
# Los bichos hacen lo mismo, solo que a la callada: cada generador lo mete en la proporcion de su
# lienzo (el slime deja un 40% de aire por debajo del origen). Aqui va como un numero con nombre
# porque lo comparten las ~35 capas y una capa que lo entienda distinto se dibuja desplazada.
const PIES_BAJO_NODO := 14.0


# ============================================================
#  LOS DOS CUERPOS: la huella y el bulto
# ============================================================
# El personaje tiene DOS tamaños de colision y no uno, porque en una vista a 45 grados chocar con
# una pared y recibir un golpe no son el mismo problema:
#
#   * LA HUELLA es lo que ocupa EN EL SUELO: con eso se choca contra los muros. Va baja y pegada a
#     los pies, asi que la cabeza y el tronco pueden solaparse con lo que hay detras -- que es
#     justo lo que se lee como profundidad. Si la huella fuera el cuerpo entero, el personaje se
#     quedaria clavado un palmo antes de tocar la pared y todo pareceria de goma.
#   * EL BULTO es el cuerpo entero: contra eso te pegan. Ojo, NO ES UN NODO -- en todo el proyecto
#     no hay un solo Area2D, y el contacto se resuelve con una caja calculada desde el centro (ver
#     Enemy.hueco_hasta). Este es el numero del que sale esa caja.
#
# Viven aqui, y no en player.gd, porque los comparten los TRES cuerpos que hay de una persona: el
# que llevas, los compañeros del sequito y el otro humano en multijugador. Con una copia en cada
# uno, el mismo pasillo se pasaria o no segun quien lo intentase, y a un compañero le pegarian
# desde mas lejos que a ti.
#
# LA HUELLA NO SE PUEDE DOBLAR AUNQUE EL DIBUJO CREZCA, y es un tope duro del mapa: los pasillos
# miden 3 celdas (96 px, ver DungeonFloor.ancho_pasillo) y existen para que "quepais tu y un bicho,
# y puedas esquivarlo". Con 64 px de huella quedan 32 libres, o sea que un enemigo normal tapona el
# pasillo -- y el Rey Slime, que mide 83, lo hace intransitable.
#
# VA BAJA Y PEGADA A LOS PIES: con HUELLA_Y = 11 y 14 de alto, ocupa de +4 a +18 respecto al nodo, y
# los pies del dibujo caen en +14 (ver PIES_BAJO_NODO). Asi solo los pies chocan contra el muro y la
# cabeza y el tronco pueden pasar por delante de lo que hay detras, que es lo que se lee como
# profundidad en una vista a 45 grados.
const HUELLA := Vector2(26.0, 14.0)
const HUELLA_Y := 11.0

# EL BULTO CON EL QUE SE PELEA, en coordenadas RELATIVAS AL NODO. No es cuadrado ni esta centrado, y
# las dos cosas son el punto.
#
# ESTABA CENTRADO EN EL NODO Y EL DIBUJO NO LO ESTA: los pies caen en +14 y la coronilla en -46, o
# sea que el personaje esta casi entero POR ENCIMA de su nodo. Una caja centrada cubria las piernas
# y un palmo de suelo vacio, y no cubria ni el pecho ni la cabeza. Ahora va de -24 a +18: de los
# pies a un pelo por encima de los hombros (que estan en -19).
#
# NO LLEGA A LA CORONILLA A PROPOSITO. En una vista a 45 grados "mas alto en pantalla" es "mas lejos
# en profundidad", asi que una caja que subiera hasta -46 dejaria que te pegaran desde casi dos
# casillas por encima. El borde de arriba es el numero a mover si al jugar los bichos conectan antes
# o despues de lo que se ve.
#
# Y ES ESTRECHA (22 de ancho, como el dibujo) SIN QUE ESO TE QUITE ALCANCE: attack_range se mide de
# CENTRO A CENTRO y el filtro lo convierte a hueco restando los dos medios cuerpos, asi que al
# estrechar la caja el hueco permitido crece lo mismo y llegas igual de lejos. Ver
# Player.golpes_jug._enemigos_a_tiro.
# 09/10: la marco el jefe sobre la lamina de cuerpos: la parte de ABAJO (cadera y piernas), lo que pisa, y no el
# cuerpo entero (era Rect2(-11, -24, 22, 42)). Es donde te pegan, en el mapa y en la pelea.
const CAJA_CUERPO := Rect2(-12.0, 6.0, 24.0, 13.0)


# Lo que hay que ponerle de 'offset' al nodo del sprite (con centered = false) para que los pies
# caigan donde tienen que caer. En celdas, que es en lo que trabaja el offset antes de escalar.
static func offset_sprite(esc: float = 1.0) -> Vector2:
	var o: Vector2 = origen(esc)
	return Vector2(-o.x, -o.y + PIES_BAJO_NODO / SpriteLienzo.UNIDADES_POR_CELDA)


# Cuanto hay que escalar la textura para que una celda mida lo que debe. Es el mismo numero para
# todo el juego (ver SpriteLienzo.UNIDADES_POR_CELDA): un personaje mas grande se dibujaria con mas
# celdas, nunca con celdas mas gordas.
static func escala_sprite() -> float:
	return SpriteLienzo.UNIDADES_POR_CELDA


# Unidades de mundo -> celdas. El tamaño del pixel es el mismo para todo el juego: un personaje mas
# grande se dibuja con MAS CELDAS, nunca con celdas mas gordas.
static func u(esc: float = 1.0) -> float:
	return esc / SpriteLienzo.UNIDADES_POR_CELDA


# ============================================================
#  EL ESQUELETO DE UN FOTOGRAMA
# ============================================================
# Devuelve los puntos del cuerpo YA DEFORMADOS por la pose, pero AUN SIN GIRAR por la direccion.
#
# Esto ultimo es a proposito y conviene entenderlo antes de usarlo: dejando los puntos en el
# sistema del CUERPO, una capa puede decir "la hombrera va dos unidades por fuera del hombro" y eso
# significa lo mismo mire el personaje adonde mire. Si se devolvieran ya girados, cada capa tendria
# que deshacer el giro para colocar sus adornos, y ahi es donde se cuela el error de signo que deja
# el escudo en la mano equivocada cuando miras al noroeste.
#
# El giro y la proyeccion los hace 'poner', que es por donde pasan todas las capas.
static func esqueleto(anim: String, marco: int, dir: int, esc: float = 1.0) -> Dictionary:
	var fila: Dictionary = _anim(anim)
	var marcos: int = int(fila["marcos"])
	var divisor: float = float(marcos - 1) if bool(fila["ultimo"]) else float(marcos)
	var t: float = 0.0 if divisor <= 0.0 else float(marco) / divisor
	var pose: Dictionary = _pose(anim, t)
	var d: Dictionary = _TMontajeEsqueleto.montar(pose, dir, esc)
	# El NOMBRE BASE de la animacion ("idle", "golpe_2m"), para las capas que dibujan distinto
	# segun la anim -- hoy solo el arma (ArmaSprites): envainada en 'idle', en mano en 'guardia'.
	# 'montar' no lo recibe (el visor le pasa poses sueltas sin anim), asi que se pone aqui.
	d["anim"] = anim
	return d


# ============================================================
#  LAS POSES
# ============================================================
# Una funcion por animacion. Las CICLICAS van con sin(TAU*t) -- se repiten y tienen que empalmar sin
# salto --, y las que NO son periodicas van por TRAMOS: un golpe es tomar impulso, descargar y
# recomponerse, no una onda.
#
# CUIDADO CON LAS UNIDADES, que aqui conviven dos y no se distinguen mirandolas:
#   * 'paso', 'brazo', 'inclina', 'caida' y 'rumbo' van en RADIANES, y 'agacha' en fraccion. Son
#     independientes del tamaño del personaje: un brazo que gira un cuarto de vuelta gira lo mismo
#     mida lo que mida.
#   * 'bote', 'avance' y 'apoyo' van en UNIDADES DE MUNDO. Esas SI escalan con ALTO_MUNDO, y hay que
#     acordarse de ellas el dia que se toque el tamaño: al doblarlo, un bote de 0,34 se queda en la
#     mitad de alto relativo y el paso deja de notarse. Los numeros de abajo estan a escala de
#     ALTO_MUNDO = 60.

static func _anim(nombre: String) -> Dictionary:
	for a in ANIMS:
		if a["n"] == nombre:
			return a
	return ANIMS[0]


# La direccion en la que se hornea una anim de una sola direccion (0 = sur salvo que la fila diga
# otra). La usan el horno (CapaJugador.generar), el fallback de MunecoJugador y el visor.
static func ancla_de(base: String) -> int:
	return int(_anim(base).get("ancla", 0))


# Los fotogramas por segundo de una animacion. La faena lo necesita para saber cuanto tarda el pico en
# llegar desde que sueltas (ver FAENA_IMPACTO).
static func fps_de(base: String) -> float:
	return float(_anim(base).get("fps", 12.0))


static func _pose(anim: String, t: float) -> Dictionary:
	# EL ARCO Y LA BALLESTA (PoseDistancia, 03/10).
	if anim.ends_with("_arco") or anim.contains("_arco_") or anim.contains("ballesta"):
		var pd: Dictionary = PoseDistancia.pose(anim, t)
		if not pd.is_empty():
			return pd
	# EL BASTON y LA FLORITURA DE LA VARITA (PoseBaston): antes que nada ('floritura_espada' lleva "espada").
	if anim.contains("baston") or anim.begins_with("floritura"):
		var pb: Dictionary = PoseBaston.pose(anim, t)
		if not pb.is_empty():
			return pb
	# LA ESPADA LARGA y LAS DE ESCUDO (PoseLarga): antes que el '_esc' de abajo, que su guardia con escudo es otra.
	if anim.contains("_larga") or anim.ends_with("_escudo"):
		var pl: Dictionary = PoseLarga.pose(anim, t)
		if not pl.is_empty():
			return pl
	# EL ESTOQUE CON ESCUDO ('<anim>_esc'): la misma pose, pero la izquierda lleva el escudo DELANTE en vez
	# de ir alzada detras de la cabeza (con el escudo ahi arriba no se veia ni tenia sentido).
	if anim.ends_with("_esc"):
		var p: Dictionary = _pose(anim.trim_suffix("_esc"), t)
		p["brazo_izq"] = 1.0
		p["junta_izq"] = 0.3
		return p
	# LA MAZA PEQUEÑA: todas sus variantes salen de una funcion (ver _pose_maza).
	if anim.contains("_maza"):
		var pm: Dictionary = _TPosesMaza._pose_maza(anim, t)
		if not pm.is_empty():
			return pm
	# LA ESPADA CORTA: todas sus variantes salen de una funcion (ver _pose_espada).
	if anim.contains("espada"):
		var pe: Dictionary = _TPosesEspada._pose_espada(anim, t)
		if not pe.is_empty():
			return pe
	match anim:
		"idle": return _TPosesBasicas._pose_idle(t)
		"sigilo": return _TPosesBasicas._pose_sigilo(t)
		"walk": return _TPosesBasicas._pose_walk(t)
		"correr": return _TPosesBasicas._pose_correr(t)
		"golpe": return _TPosesBasicas._pose_golpe(t)
		"golpe_izq": return _TPosesBasicas._pose_golpe_izq(t)
		"golpe_2m": return _TPosesBasicas._pose_golpe_2m(t)
		"guardia": return _TPosesGuardias._pose_guardia(t)
		"guardia_and": return _TPosesGuardias._pose_guardia_and(t)
		"guardia_cor": return _TPosesGuardias._pose_guardia_cor(t)
		"guardia_2m": return _TPosesGuardias._pose_guardia_2m(t)
		"guardia_2m_and": return _TPosesGuardias._pose_guardia_2m_and(t)
		"guardia_2m_cor": return _TPosesGuardias._pose_guardia_2m_cor(t)
		"desenvainar": return _TPosesGuardias._pose_desenvainar(t)
		"desenvainar_2m": return _TPosesGuardias._pose_desenvainar_2m(t)
		"encaje": return _TPosesEstoque._pose_encaje(t)
		"muerte": return _TPosesEstoque._pose_muerte(t)
		"picar": return _TPosesBasicas._pose_picar(t)
		"talar": return _TPosesBasicas._pose_talar(t)
		"segar": return _TPosesBasicas._pose_segar(t)
		"extraer": return _TPosesBasicas._pose_extraer(t)
		"en_alto": return _TPosesBasicas._pose_en_alto(t)
		"tajo_2m": return _TPosesBasicas._pose_tajo_2m(t)
		"clavar": return _TPosesBasicas._pose_clavar(t)
		"molinete": return _TPosesBasicas._pose_molinete(t)
		"barrido_2m": return _TPosesBasicas._pose_barrido_2m(t)
		"grito": return _TPosesBasicas._pose_grito(t)
		"hendedura_2m": return _TPosesBasicas._pose_hendedura_2m(t)
		"hachazo_2m": return _TPosesBasicas._pose_hachazo_2m(t)
		"carniceria_2m": return _TPosesBasicas._pose_carniceria_2m(t)
		"gancho_2m": return _TPosesBasicas._pose_gancho_2m(t)
		"mirada": return _TPosesBasicas._pose_mirada(t)
		"guardia_daga": return _TPosesGuardias._pose_guardia_daga(t)
		"guardia_daga_and": return _TPosesGuardias._pose_guardia_daga_and(t)
		"guardia_daga_cor": return _TPosesGuardias._pose_guardia_daga_cor(t)
		"desenvainar_daga": return _TPosesGuardias._pose_desenvainar_daga(t)
		"tajo_daga": return _TPosesGuardias._pose_tajo_daga(t, false)
		"tajo_daga_izq": return _TPosesGuardias._pose_tajo_daga(t, true)
		"tajo_daga_solo": return _TPosesGuardias._pose_tajo_daga_solo(t)
		"punalada_daga": return _TPosesGuardias._pose_punalada_daga(t, false)
		"punalada_daga_izq": return _TPosesGuardias._pose_punalada_daga(t, true)
		"lanzar_humo": return _TPosesGuardias._pose_lanzar_humo(t)
		"afilar_veneno": return _TPosesGuardias._pose_afilar_veneno(t)
		"guardia_estoque": return _TPosesGuardias._pose_guardia_estoque(t)
		"guardia_estoque_and": return _TPosesGuardias._pose_guardia_estoque_and(t)
		"guardia_estoque_cor": return _TPosesGuardias._pose_guardia_estoque_cor(t)
		"guardia_estoque_def": return _TPosesGuardias._pose_guardia_estoque_def(t)
		"desenvainar_estoque": return _TPosesGuardias._pose_desenvainar_estoque(t)
		"estocada_estoque": return _TPosesEstoque._pose_estocada_estoque(t)
		"estocada_honda": return _TPosesEstoque._pose_estocada_honda(t)
		"finta_estoque": return _TPosesEstoque._pose_finta_estoque(t)
		"pinchazo_estoque": return _TPosesEstoque._pose_pinchazo_estoque(t)
		"ponerse_en_guardia": return _TPosesEstoque._pose_ponerse_en_guardia(t)
		"defensa_1m": return _TPosesEstoque._pose_defensa_1m(t)
		"defensa_escudo": return _TPosesEstoque._pose_defensa_escudo(t)
		"defensa_2m": return _TPosesEstoque._pose_defensa_2m(t)
		"defensa_daga": return _TPosesEstoque._pose_defensa_daga(t)
		"defensa_estoque": return _TPosesEstoque._pose_defensa_estoque(t)
		"cadaver":
			# La MISMA pose final de la muerte, sacada de la misma funcion. Escribir los numeros otra
			# vez aqui seria garantizar que el dia que se retoque la caida el cadaver se quede como
			# estaba, y que el cuerpo pegue un salto al pasar de una a otro.
			var fin: Dictionary = _TPosesEstoque._pose_muerte(1.0)
			fin["atravesado"] = true
			return fin
	return _TPosesBasicas._pose_idle(t)
