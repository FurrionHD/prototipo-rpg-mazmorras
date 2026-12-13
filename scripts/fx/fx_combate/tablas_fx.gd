# ============================================================
#  LAS TABLAS DE LA COLA DE EFECTOS (03/12, sacadas de combat_fx.gd): el enum Estilo y lo que cuelga de
#  el (FX_ARMA, DIBUJO_MAPA, FX_JUGADOR, FX_SIN_IMBUICION, T_VUELO...). CombatFX los sigue ofreciendo con su
#  nombre de siempre (const Estilo = Tablas.Estilo...): desde fuera nada cambia, CombatFX.Estilo.MELEE.
# ============================================================
extends RefCounted

# COMO se presenta un impacto. MELEE es lo de siempre: la tarjeta del que pega EMBISTE a la del
# que lo recibe. Todos los demas son de hechizo y NINGUNO embiste -- el que lanza se queda en su
# sitio y lo que viaja es el efecto, que es lo que diferencia lanzar un conjuro de dar un tajo.
#
# Caben DOSCIENTOS CINCUENTA Y SEIS: en la red viajan en 8 bits (ver _apuntar_impacto_red en
# combat.gd). Eran ocho y tres bits, luego dieciseis y cuatro al añadir la EXPLOSION, seis al entrar
# los mordiscos y ocho al darle dibujo propio a cada arma y cada habilidad del jugador. Hay que
# tocar las dos puntas a la vez o el compañero ve un efecto distinto al tuyo (y sin dar ningun
# error).
# Del 9 en adelante son los de los ENEMIGOS (los pide cada habilidad por su fx_estilo):
#   SPLAT   cuerpo que cae gordo y redondo y se APLASTA al tocar (Reventon, Aplastamiento)
#   ESCUPITAJO  bola pequeña con PARABOLA (Escupitajo toxico, Rociada, Escision)
#   AURA    resplandor sobre el PROPIO lanzador, no viaja (Ignicion y los buffs)
#   VORTICE espiral oscura que se cierra encima (las del abismo)
#   ARRASTRE  melee que se lleva una llama consigo mientras embiste (Llamarada, Combustion)
#   MORDISCO  dos hileras que se cierran, con los PALETOS anchos de un roedor (las ratas)
#   COLMILLAZO  lo mismo pero con fauces de fiera: dientes irregulares y colmillos largos
#   YUGULAR   un colmillazo seco con un DESTELLO de cuatro puntas encima (la del Rey rata)
#   CHILLIDO  anillos que se abren desde el lanzador y barren la fila; no muerde a nadie
#   ZARPAZO   cuatro surcos diagonales de borde dentado, en punta por los dos extremos
#   PLACAJE   un cuerpo blando que se estampa y se ESCURRE a los lados (los slimes)
#   CORNADA   un cuerno que engancha de abajo arriba y levanta
#   CARGA     la embestida: lineas de velocidad y polvareda en el choque
#   PISOTON   grieta que se abre por el suelo y onda baja de polvo
#   GOLPETAZO porrazo romo: estrella de impacto corta y gorda (puños de piedra, mazas, ramas)
#   RAICES    brotan del suelo y suben ramificandose; te dejan ATADO (el estado Enraizado pinta
#             esta misma forma en la tarjeta, ver CapaEstado._dibujar_raices)
# Del 25 en adelante, los tres de PONERSE A CUBIERTO. Son la misma mecanica (Fortaleza sobre uno
# mismo, 0 de daño) con tres formas distintas, porque lo que se cubre no es lo mismo: un bicho con
# coraza, un coloso de piedra y un muñeco de arcilla.
#   CAPARAZON elitro negro abombado, con costura central y brillo (el escarabajo)
#   MURALLA   muro de ladrillo que se levanta delante (el coloso)
#   ESCUDO    placas que se cierran sobre el (el golem)
# Y los BICHOS (28-32):
#   PONZONA   la dentellada de fauces con un destello VERDE (los queliceros de la araña)
#   TELARANA  una red que cae encima y se queda tirante
#   ENROSQUE  anillos que rodean la tarjeta y APRIETAN (el ciempies)
#   PATAS     muchas patas finas barriendo de arriba abajo
#   RODADA    la carga, pero GIRANDO: una bola con estelas de rotacion
#   MIRADA    un OJO que se abre en el lanzador y suelta una onda hacia el objetivo
#   LATIGAZO  verdugones de azote que aparecen SOBRE EL GOLPEADO
#
# Y LOS DOS DE LA SANGUIJUELA (114-115), que entraron con el chupasimas:
#   VENTOSA   la boca REDONDA: un anillo de dientes hacia dentro que se clava de golpe
#   DRENAR    la misma ventosa ya clavada, LATIENDO, con la sangre entrando hacia el centro
#
# Los dos existen porque una sanguijuela NO MUERDE CON MANDIBULAS y toda la familia de dentelladas
# del juego (MORDISCO, COLMILLAZO, YUGULAR, PONZONA) son dos hileras que se acercan. Sus tres ataques
# pedian MORDISCO y ENROSQUE, o sea paletos de roedor y los anillos del ciempies.
#
# Y LOS DOS DE LOS HONGOS (112-113), que se añadieron con el miconido:
#   NUBE_ESPORAS  un chorro de polvo CASI BLANCO que sale del bicho, cruza y se abre en una nube
#                 que SE QUEDA posandose
#   ALETEO (116)  el golpe de ala de la polilla: dos arcos de ala y una rafaga de polvo por delante
#
# Y LOS DOS DE LA SEGADORA (117-118), que entraron con la mantis:
#   GUADANA   UN tajo largo y curvo cayendo de arriba. El lado sale del numero de golpe, asi que su
#             Doble guadaña -- que tira dos -- cae uno por cada lado sin necesitar estilo propio
#   ENSARTE   una estocada que entra y sale por el mismo sitio, y deja el agujero
#
# Existen porque una MANTIS NO ARAÑA, CORTA. Su basico y su Doble guadaña pedian ZARPAZO, que son
# cuatro surcos dentados en diagonal -- la marca de una zarpa CON DEDOS --, y ella tiene dos hojas
# que dejan un tajo limpio cada una.
#   MICELIO       un cordon blanco que sube del suelo y se enrosca en la pierna
#
# LA NUBE ES EL HUECO MAS VIEJO DE ESTA LISTA. Habia ya DOS habilidades de nube en el juego -- la
# Bocanada del miconido y la Nube de esporas de la polilla -- y las dos pedian PONZONA, que es la
# dentellada de queliceros de la araña: soltabas una nube que cubria la fila entera y lo que se veia
# era un mordisco. No es que estuviera mal elegido, es que no habia ninguna nube que elegir.
#
# Se diseña de una vez PARA LAS DOS: el color sale casi blanco con solo un punto del tono del bicho,
# asi que el miconido la suelta con un dejo pardo y la polilla, blanca. Y el tamaño sale de
# _radio_grupo, no de 'r' a secas -- al contrario que el vapor del Shock termico, que es la otra
# nube del juego y NO crece con a cuantos coge.
#
# Y DEL 35 EN ADELANTE, LO DEL JUGADOR. Hasta ahora TODO lo suyo iba con MELEE, o sea sin dibujo:
# daba lo mismo el arma que llevaras y la habilidad que gastaras, era el mismo empujon de tarjeta.
# Cada arma tiene su gesto (lo pide su tipo, ver FX_ARMA) y cada habilidad puede pedir el suyo por
# fx_estilo, igual que hacen los bichos.
#
# EL COLOR LO PONE LA IMBUICION. Estos se pintan en ACERO cuando no hay elemento (ver _color_golpe
# en combat.gd), y cuando lo hay se tiñen: el mismo corte sale verde con veneno y naranja con fuego.
# Por eso los painters dibujan la hoja en gris metal y usan el color SOLO en el filo y la estela --
# si tiñeran el arma entera, un tajo envenenado parecia una espada de plastico verde.
#   DAGA_CORTE   corte corto y rapido, de dos filos cruzados (el basico de la daga)
#   DAGA_RAFAGA  dos cortes seguidos y nerviosos, el segundo cruzando al primero
#   PUNALADA     APUÑALAMIENTO: la hoja entra recta y se hunde. No corta, atraviesa
#   IMBUIR_FILO  adorno sobre uno mismo: la hoja se moja y gotea (Filo emponzoñado)
#   DESVANECER   LA SOMBRA en la que te metes, sobre TI (Desaparecer). El corte de esa habilidad es
#                un DAGA_CORTE normal contra el enemigo: el que desaparece eres TU, asi que el humo
#                sale en tu tarjeta y no en la suya. Va por fx_sobre_mi.
# EL ESTOQUE es todo de PUNTA, al reves que la daga: no corta, PINCHA. Su hoja es larga y fina y
# entra en linea recta, asi que sus gestos se leen por la profundidad y por lo seco de la entrada.
#   ESTOQUE_PUNZADA  la estocada de siempre: entra, pincha y sale (el basico)
#   ESTOCADA_PENETRANTE  la que ATRAVIESA: entra hasta el fondo y sale por el otro lado
#   FINTAS       dos pinchazos nerviosos con el amago dibujado antes de cada uno
#   EN_GUARDIA   adorno sobre uno mismo: la punta en alto y el arco de la guardia
#   PASO_LIGERO  la estocada se da MIENTRAS te apartas: deja el rastro del que ya no esta ahi
#   PUNZADA_NERVIO  no busca el organo, busca el cable: pinchazo fino y un latigazo que recorre
#   DANZA_ACERO  tres tiempos encadenados sin bajar la punta, en abanico
# LA ESPADA CORTA corta como la daga pero con CUERPO: hoja mas larga y ancha, trazos mas amplios y
# menos nerviosos. Donde la daga da un arañazo rapido, esta abre.
#   ESPADA_TAJO       el tajo de siempre (el basico)
#   TAJO_QUEBRANTADOR el que ABRE LA GUARDIA: el tajo revienta un arco que salta en pedazos
#   DOBLE_TAJO        los dos cortes se quedan puestos formando una CRUZ y, cuando se cierra,
#                     destella entera
#   CAMBIO_RITMO      un tajo corto y las marcas del compas que se rompe
#   SENALAR_HUECO     dos cortes EN EL MISMO SITIO y una diana que se queda puesta
#   CORTE_TENDONES    corte BAJO, a lo que lo sostiene: la herida va abajo y el bicho cede
# LA ESPADA LARGA pesa de verdad: sus tajos CAEN, no barren. Y viene con escudo, asi que aqui entra
# tambien el gesto que faltaba para TODAS las armas: el escudazo.
#   ESPADA_LARGA_TAJO el tajo con peso (el basico)
#   TAJO_PESADO       el mandoble descendente: cae a plomo de arriba abajo y levanta polvo
#   TAJO_DESARMANTE   tajo al BRAZO ARMADO: el corte alto y el arma del bicho saltando
#   GUARDIA_ROTA      el tajo que abre la guardia (su segundo golpe es de escudo: ver ESCUDAZO)
#   VOTO_GUARDIA      postura sobre uno mismo: los pies clavados y la guardia cerrada
#   ESTOCADA_MARCIAL  una punta limpia por encima del escudo
#   VOZ_MANDO         adorno sobre LOS TUYOS: la orden que los mueve antes de pensarla
#   ESCUDAZO          el golpe con el ESCUDO. No es de un arma concreta: lo usa CUALQUIER golpe que
#                     AbilityData marque como de escudo (escudo_desde_golpe), en la espada larga, en
#                     la maza o donde sea. Ver _resolver_golpe_hab en combat.gd.
# LOS MANDOBLES son el arma grande: todo lo suyo es ANCHO y LENTO, y tres de sus cinco tecnicas
# alcanzan a VARIOS -- van en _ESTILOS_DE_GRUPO, o sea que de una tanda se dibuja UNO solo, tan
# ancho como haga falta para cubrir a todos los que alcanza (ver _marcar_efectos_de_grupo).
#   MANDOBLE_TAJO    el tajo enorme (el basico)
#   TAJO_DEVASTADOR  el descendente con toda la masa del espadon, y la onda que levanta
#   MOLINETE         DOS barridos que cruzan la fila entera de lado a lado
#   GRITO_GUERRA     la onda del grito barriendo la fila (el acero en alto va en fx_sobre_mi: se
#                    levanta sobre TI, no sobre el que lo recibe)
#   ACERO_EN_ALTO    el arma levantada por encima de la cabeza, sobre uno mismo. SIN DUEÑO ahora
#                    mismo: se hizo para el Grito de guerra y ahi sobraba (un grito no pega con el
#                    arma). Se queda porque el martillo lo va a querer; el hueco del enum no se
#                    puede reciclar de todas formas, que los numeros viajan por red.
#   TAJO_VERDUGO     el que se anuncia un turno: cae desde MUY arriba y parte el suelo
#   SEGAR            dos barridos BAJOS, a la altura de las piernas, de lado a lado
# LA MAZA PEQUEÑA es la primera arma ROMA del jugador, y eso lo cambia todo: no hay filo, no hay
# trazo y no hay estela. Un mazazo no deja "por donde ha pasado" nada -- deja UN PUNTO donde ha
# reventado. Por eso ninguno de estos usa _tajo: usan _porrazo, que es la estrella corta y gorda del
# GOLPETAZO de los bichos pasada a colores de jugador (acero o imbuicion).
#
# Y NO PINTAN NI UNA ESTRELLITA DE ATURDIMIENTO, aunque sea el arma que aturde. Eso YA lo cuenta el
# juego: el estado Aturdido va en la familia "control" de las particulas (ver _FAMILIAS aqui abajo) y
# saca el corro de estrellitas girando sobre la cabeza. Dibujarlas tambien en el golpe seria decir
# dos veces lo mismo, y ademas mentir cuando el aturdir NO prende (es probabilidad, no seguro). Lo
# que cuenta el gesto es el PESO: la onda que se abre y el impacto resonando.
#
# El ARMA NO SE DIBUJA (decidido con el usuario): solo la marca del porrazo, como en los tajos.
#   MAZA_GOLPE       el porrazo de siempre (el basico). Corto y seco: sale mucho por pelea
#   GOLPE_DEMOLEDOR  el mazazo concusivo: el porrazo GORDO y la resonancia -- anillos escalonados
#                    saliendo del punto y el impacto vibrando, que es lo que dice "esto ha sonado"
#   ROMPEPIERNAS     el mazazo BAJO, a lo que lo sostiene: el porrazo va abajo del todo y de el
#                    salen las rayas del desplome (la pierna cede)
#   APLASTAMIENTO    el que ROMPE LA GUARDIA: porrazo y el arco de la guardia partiendose. Su
#                    SEGUNDO golpe no es esto -- es un ESCUDAZO, que lo pide escudo_desde_golpe
#   GRITO_ALIENTO    adorno sobre LOS TUYOS: no es una orden (eso es VOZ_MANDO), es que se yerguen
#   MURO_ALIADOS     adorno sobre LOS TUYOS: las placas cerrando la formacion hombro con hombro
#   CULATAZO         con el MANGO y ALTO, a la cabeza: el porrazo mas pequeño y mas seco del arma
# EL HACHA GRANDE es a dos manos y la mas lenta del arsenal (velocidad 0.72), pero NO es un mandoble
# mas pequeño: un mandoble ATRAVIESA y un hacha MUERDE. Ese contraste es todo lo que hay que dibujar,
# y se dice con el trazo -- el del mandoble cruza la tarjeta de lado a lado y el del hacha entra, se
# hunde y SE PARA a media tarjeta, gordo en la cabeza y cortado en seco.
#
# Y SANGRA: tres de sus cinco tecnicas dejan Sangrado o Herida profunda. Por eso es la primera arma
# con SALPICADURA (_salpicadura): gotas que salen despedidas siguiendo la marcha del filo. No es una
# marca de herida -- eso ya se probo y sobra (ver la nota de _tajo) -- es lo que SALE VOLANDO, y es
# lo que la separa de las cuatro armas de corte que ya habia.
#   HACHA_TAJO      el hachazo de siempre (el basico): entra en diagonal y se para dentro
#   HENDEDURA       el que RAJA: cae en vertical y parte, y dos labios se separan por donde ha entrado
#   HACHAZO_BRUTAL  el mas gordo del arma (x2.45): un arco enorme con todo el cuerpo detras
#   CARNICERIA      TRES hachazos sucios, uno por golpe, cada uno por su lado y ninguno limpio
#   DESGARRO        entra y TIRA HACIA FUERA: engancha, arrastra y se lleva algo consigo
#   SED_SANGRE      sobre TI (va por fx_sobre_mi): el hachazo es un HACHA_TAJO normal contra el bicho
#                   y lo que se te suelta por dentro se pinta en TU tarjeta
# EL MARTILLO GRANDE es el arma mas lenta y la que mas aturde, y comparte con la maza que es ROMA:
# reusa su _porrazo. Lo que las separa NO es el tamaño (eso solo daria "una maza mas grande"), es
# CONTRA QUE PEGAN:
#
#   la maza    golpea AL BICHO -- el porrazo pasa en su tarjeta y ahi se acaba
#   el martillo golpea EL SUELO -- revienta abajo y lo que hace daño es lo que SE PROPAGA
#
# Tres de sus cinco (Sismico, Onda expansiva, Temblor) son de area y ninguna de las tres toca a
# nadie: sacuden el suelo. Por eso van en _ESTILOS_DE_GRUPO -- un terremoto es UNO, no uno por bicho.
# El lenguaje de lo que pasa abajo esta en _reventon_de_suelo (crater, esquirlas, cascotes), sacado
# del Tajo del verdugo justo para esto.
#   MARTILLO_GOLPE   el mazazo de siempre (el basico): revienta y el suelo se resiente
#   GOLPE_SISMICO    el que parte el suelo y sacude a todo lo que hay alrededor
#   ONDA_EXPANSIVA   martillazo al suelo y la onda BARRIENDO la fila entera
#   ROMPECORAZAS     no busca la carne, busca la chapa: el unico que pega ARRIBA y al cuerpo
#   MARTILLO_GUERRA  se anuncia un turno y cae desde muy arriba (el verdugo del martillo)
#   MARTILLO_EN_ALTO lo que se echa encima el que carga: el martillo aguantado sobre la cabeza
#   TEMBLOR_SUELO    no es un golpe: el suelo NO PARA de temblar y se va abriendo. Se llama asi y no
#                    TEMBLOR porque el enum ya se lee suelto en muchos sitios y "Temblor" a secas no
#                    dice de que va
# EL BASTON es el arma del MAGO y no se parece a ninguna de las ocho anteriores, porque lo suyo casi
# no es pegar: motion_value 0.4, el mas flojo del juego. Eso es lo que hay que dibujar -- sus dos
# golpes tienen que verse POCA COSA al lado de un hachazo, que es exactamente lo que son.
#
# Barre ROMO (_barrido_romo): una cinta mate sin canto brillante. Un palo no tiene filo, asi que
# usar el trazo de las armas de corte lo convertiria en una espada; y no tiene masa, asi que el
# porrazo seco de la maza lo convertiria en un mazazo. Es lo de en medio: barre, pero no corta.
#
# Y lo demas es ARCANO, que en esta arma es la mitad del kit.
#   BASTON_GOLPE   el bastonazo de siempre (el basico): flojo y corto
#   BASTONAZO      el mismo golpe con ganas, y el enemigo frenandose detras
#   FOCO_ARCANO    sobre TI: los signos que se juntan y se meten en el baston
#   SELLO_ARCANO   un signo trazado en el aire sobre el enemigo que se CIERRA de golpe (Silencio)
#   VELO_UMBRIO    sobre TI: el manto de sombra que CAE y te tapa (Sigilo)
#   VIENTO_LIMPIO  sobre LOS TUYOS: la corriente que los recorre y se lleva porqueria
# LOS PUÑOS Y EL RESTO DEL ESCUDO, que es lo que quedaba suelto.
#
# Los puños NO TIENEN NI UNA HABILIDAD: son el arma de cuando no llevas arma, asi que su unico gesto
# es el basico. Y tiene que verse pequeño y rapido -- lo unico que dice "vas a mano limpia" es que el
# golpe ocupe mucho menos que cualquiera de los otros nueve.
#
# Del escudo ya estaba el ESCUDAZO (60), que es el Golpe de escudo tal cual. Lo que faltaba son sus
# otras cuatro tecnicas, y tres de ellas ni siquiera pegan.
#   PUNOS_GOLPE     el puñetazo (el basico de ir desarmado)
#   EMBESTIDA_ESCUDO  el hombro detras del hierro: una CARGA, no un empujon de plancha
#   PROVOCACION     sobre TI: golpeas el escudo, ruges y te cubres detras
#   GUARDIA_CARNE   sobre TI: bajas la guardia A PROPOSITO y te plantas
#   COBERTURA       sobre LOS TUYOS: adelantas el escudo para que quepan otros detras
# LA VARITA es SOPORTE PURO: sus cuatro tecnicas tienen dano_mult 0, ninguna toca a un enemigo. Es
# la unica cosa del juego de la que no sale ni un golpe, y eso es lo que hay que dibujar.
#
# Su Foco arcano es literalmente el del baston (misma habilidad, menos cargas), asi que REUSA
# FOCO_ARCANO en vez de tener un gemelo. Las otras tres si son suyas.
#   PURIFICAR   sobre UN aliado: le sacas todo lo que lleva encima y se evapora
#   CHISPA_VINCULADA  el unico que VIAJA de ti a un compañero: un hilo con gotas cayendo por el
#   EGIDA_MENOR sobre UN aliado: un escudo pequeño de LUZ, pegado a el
#
# LAS TRES DE LA PERSONALIDAD DE CADA ESCUDO. Los tres escudos eran el mismo con otros numeros;
# ahora cada tamaño trae lo suyo, y lo suyo tiene que VERSE distinto o vuelven a ser el mismo:
#   POSTURA_RODELA  (pequeño) sobre TI: rodela alta y suelta, girando. La guardia que se MUEVE
#   ESCOLTA_FX      (normal)  sobre UN aliado: dos marcas emparejadas, la tuya detras de la suya
#   MURO_GUARDIAN   (grande)  sobre EL PROTEGIDO: la torre plantada delante de a quien defiendes
# Hasta el 15/09/2026 el Muro iba sobre quien lo lanzaba; el usuario pidio que el escudo saliera
# encima del aliado defendido, que es lo que se lee como "a este le estan cubriendo".
enum Estilo { MELEE = 0, PROYECTIL = 1, ARCANO = 2, RAYO = 3, CAIDA_RAYO = 4,
		CAIDA_GOTA = 5, BARRIDO = 6, ARCO = 7, EXPLOSION = 8,
		SPLAT = 9, ESCUPITAJO = 10, AURA = 11, VORTICE = 12, ARRASTRE = 13,
		MORDISCO = 14, COLMILLAZO = 15, YUGULAR = 16, CHILLIDO = 17,
		ZARPAZO = 18, PLACAJE = 19, CORNADA = 20, CARGA = 21, PISOTON = 22,
		GOLPETAZO = 23, RAICES = 24,
		CAPARAZON = 25, MURALLA = 26, ESCUDO = 27,
		PONZONA = 28, TELARANA = 29, ENROSQUE = 30, PATAS = 31, RODADA = 32,
		MIRADA = 33, LATIGAZO = 34,
		DAGA_CORTE = 35, DAGA_RAFAGA = 36, PUNALADA = 37, IMBUIR_FILO = 38,
		DESVANECER = 39,
		ESTOQUE_PUNZADA = 40, ESTOCADA_PENETRANTE = 41, FINTAS = 42, EN_GUARDIA = 43,
		PASO_LIGERO = 44, PUNZADA_NERVIO = 45, DANZA_ACERO = 46,
		ESPADA_TAJO = 47, TAJO_QUEBRANTADOR = 48, DOBLE_TAJO = 49, CAMBIO_RITMO = 50,
		SENALAR_HUECO = 51, CORTE_TENDONES = 52,
		ESPADA_LARGA_TAJO = 53, TAJO_PESADO = 54, TAJO_DESARMANTE = 55, GUARDIA_ROTA = 56,
		VOTO_GUARDIA = 57, ESTOCADA_MARCIAL = 58, VOZ_MANDO = 59, ESCUDAZO = 60,
		MANDOBLE_TAJO = 61, TAJO_DEVASTADOR = 62, MOLINETE = 63, GRITO_GUERRA = 64,
		TAJO_VERDUGO = 65, SEGAR = 66, ACERO_EN_ALTO = 67,
		MAZA_GOLPE = 68, GOLPE_DEMOLEDOR = 69, ROMPEPIERNAS = 70, APLASTAMIENTO = 71,
		GRITO_ALIENTO = 72, MURO_ALIADOS = 73, CULATAZO = 74,
		HACHA_TAJO = 75, HENDEDURA = 76, HACHAZO_BRUTAL = 77, CARNICERIA = 78,
		DESGARRO = 79, SED_SANGRE = 80,
		MARTILLO_GOLPE = 81, GOLPE_SISMICO = 82, ONDA_EXPANSIVA = 83, ROMPECORAZAS = 84,
		MARTILLO_GUERRA = 85, MARTILLO_EN_ALTO = 86, TEMBLOR_SUELO = 87,
		BASTON_GOLPE = 88, BASTONAZO = 89, FOCO_ARCANO = 90, SELLO_ARCANO = 91,
		VELO_UMBRIO = 92, VIENTO_LIMPIO = 93,
		PUNOS_GOLPE = 94, EMBESTIDA_ESCUDO = 95, PROVOCACION_FX = 96, GUARDIA_CARNE_FX = 97,
		COBERTURA = 98,
		PURIFICAR = 99, CHISPA_VINCULADA = 100, EGIDA_MENOR = 101,
		POSTURA_RODELA = 102, ESCOLTA_FX = 103, MURO_GUARDIAN = 104,
		SHOCK_TERMICO = 105, SHOCK_VAPOR = 106,
		LUZ_ESTALLIDO = 107, SOMBRA_VORAGINE = 108, ECLIPSE = 109,
		CURACION_LUZ = 110, CURACION_LUZ_MAYOR = 111,
		NUBE_ESPORAS = 112, MICELIO = 113,
		VENTOSA = 114, DRENAR = 115,
		ALETEO = 116,
		GUADANA = 117, ENSARTE = 118,
		# La ola del AGUA, pero de fuego: un frente de ascuas que barre la fila entera. Es un estilo
		# aparte y no el BARRIDO con otro color porque la cresta de una ola es una linea limpia y la
		# de un incendio son lenguas: pintado con el mismo trazo se leia como agua naranja.
		OLA_IGNEA = 119,
		# EL DEFENDER en el mapa (24/09): no pinta nada, solo trae el gesto de ponerse en defensa (su
		# postura la elige el muñeco segun lo que lleve). Sale sobre uno mismo, como un adorno.
		DEFENSA = 120,
		# LAS MAGIAS SIN GOLPE en el mapa (26/09, MagiaAire): la Debilidad sobre cada enemigo, la Fortaleza sobre
		# cada uno de los tuyos y el Filo que viaja de tu mano al arma de tu compañero. Van como solo_dibujo.
		MALDICION = 121, FORTALECER = 122, IMBUIR_ELEM = 123,
		# EL RAYO DE LA TORMENTA en el mapa (26/09, MagiaMayor._TTormenta.rayo_tormenta): del borde del ojo a quien recibe.
		TORMENTA_RAYO = 124,
		# LA COLUMNA DE LUZ de la Luz restauradora en el mapa (26/09, MagiaMayor._TLuzMayor.columna_luz) sobre cada uno que cura.
		CURA_GRUPO = 125,
		# EL MANTO en el mapa (26/09): como IMBUIR_ELEM pero al CUERPO (MagiaAire.filo con cuerpo = true).
		IMBUIR_CUERPO = 126,
		# EL MANTO PRISMATICO en el mapa (27/09): el chorro de petalos de arcoiris (MagiaMayor._TPrisma.petalos_prisma).
		IMBUIR_PRISMA = 127,
		# LOS SLIMES en el mapa (28/09, SlimeAire): el salpicon del basico, el escupitajo en parabola, la columna
		# de la Tromba y el trozo de la Escision. En la fila no salen: solo los pone el mapa (fx_estilo_mapa).
		SLIME_GOLPE = 128, SLIME_ESCUPE = 129, SLIME_TROMBA = 130, SLIME_TROZO = 131,
		# La Ignicion en el mapa: el slime se prende (llamas que le suben del cuerpo).
		SLIME_IGNICION = 132,
		# LAS BESTIAS de los pisos bajos en el mapa (28/09, BestiaAire): las mandibulas de la rata (basico, sangrante y el
		# remolino del Frenesi). Solo las pone el mapa.
		BESTIA_MORDISCO = 133, BESTIA_MORDISCO_SANGRA = 134, BESTIA_FRENESI = 135,
		# Y las del rey rata (29/09): las tres tarascadas de la Dentellada real, la Yugular al cuello y el temblor
		# de los que se comen el Chillido.
		BESTIA_DENTELLADA = 136, BESTIA_YUGULAR = 137, BESTIA_TEMBLOR = 138,
		# Y las del jabali (29/09): el colmillazo del basico, la Cornada que levanta y el choque de la Embestida.
		BESTIA_COLMILLO = 139, BESTIA_CORNADA = 140, BESTIA_CHOQUE = 141,
		# Y las del trent (29/09): el ramalazo del basico y los pegotes de savia del Ramazo.
		BESTIA_RAMALAZO = 142, BESTIA_PEGOTE = 143,
		# LOS INSECTOIDES en el mapa (29/09, InsectoAire): los queliceros de la araña (basico y Mordisco ponzoñoso) y las
		# hebras de la Telaraña en los que pilla. El veneno que entra lo pone CombatTactico._on_impacto.
		INSECTO_QUELICEROS = 144, INSECTO_PONZONA = 145, INSECTO_HEBRAS = 146,
		# Y los del escarabajo (29/09): el palazo del basico, la bola que pasa por encima de cada uno en la Embestida
		# rodante y el reflejo del Caparazon sobre si mismo.
		INSECTO_PALA = 147, INSECTO_ARROLLA = 148, INSECTO_CAPARAZON = 149,
		# Y los del ciempies (29/09): las forcipulas en tijera del basico y la rafaga de patitas de la Oleada.
		INSECTO_FORCIPULAS = 150, INSECTO_PATITAS = 151,
		# Y el apreton del Enrosque (al enroscarse y en cada turno suyo).
		INSECTO_APRETON = 152,
		# Y los de la segadora (29/09): el tajo de hueso del basico y cada guadaña de la Doble (desde el lado de su mitad).
		INSECTO_TAJO = 153, INSECTO_GUADANA = 154,
		# Y la estocada del Ensarte: entra por delante y asoma por detras.
		INSECTO_ESTOCADA = 155,
		# LAS SIMAS en el mapa (30/09, SimaAire): el miconido, su porrazo, la tos de la Bocanada y el Latigazo.
		SIMA_PORRAZO = 156, SIMA_TOS = 157, SIMA_LATIGO = 158,
		# Y el chupasimas: su ventosa (basico y Adherirse) y cada chupada del Drenaje.
		SIMA_VENTOSA = 159, SIMA_CHUPADA = 160,
		# Y el chillon: los oidos en blanco del Chillido y los paletos del basico y del Picado.
		SIMA_OIDOS = 161, SIMA_PALETOS = 162,
		# Y la polilla: el roce de ala del basico, el polvo en la cara (Aleteo, Nube y su pasiva) y el velo si ciega.
		SIMA_ALA = 163, SIMA_POLVO = 164, SIMA_VELO = 165,
		# LAS BESTIAS DE LAS SIMAS en el mapa (30/09, FieraAire): la acorazada, su testarazo, el zarpazo y su caparazon.
		FIERA_TESTARAZO = 166, FIERA_ZARPA = 167, FIERA_PLACA = 168,
		# Y el acechador: sus fauces (basico), el Salto a la yugular (estela de sombra y fauces al cuello) y cada
		# mordisco de la Dentellada desgarradora (tira).
		FIERA_FAUCES = 169, FIERA_YUGULAR = 170, FIERA_DENTELLADA = 171,
		# Y la aberracion: su tentaculo (basico y Latigazo) y el ojo que se abre sobre quien le pilla la Mirada.
		FIERA_TENTACULO = 172, FIERA_MIRADA = 173,
		# LAS PASIVAS DEL REPASO y los AVISOS (30/09, PasivaAire): la llamada del Rey de la camada, la lengua de fuego del
		# Cuerpo ardiente, el destello del Filo de reflejo; y sobre quien le pasa: le cortan la carga, le retrasan la barra
		# (el empujon pequeño; su 'peso' lleva hacia donde: 0,5 + px / 48) o es INMUNE a lo que le echan. Solo en el mapa.
		PASIVA_LLAMADA = 174, PASIVA_ARDE = 175, PASIVA_DESTELLO = 176,
		AVISO_INTERRUMPIDO = 177, AVISO_RETRASO = 178, AVISO_INMUNE = 179,
		# LOS CONSTRUCTOS en el mapa (30/09, ConstructoAire): el golem, su puñetazo de barro y el de la Machaca (mas gordo).
		CONSTRUCTO_PUNO = 180, CONSTRUCTO_MACHACA = 181,
		# Y la gargola: los surcos de su zarpazo, la losa del Picado sobre cada uno y la piedra que sube por las piernas
		# con la Mirada petrea.
		GARGOLA_ZARPA = 182, GARGOLA_PICADO = 183, GARGOLA_PETREA = 184,
		# Y el coloso: su manotazo de sillar, el temblor de quien le pilla el Pisoton y el aviso de que no se le mueve
		# (Imparable).
		COLOSO_MAZO = 185, COLOSO_SISMO = 186, COLOSO_CLAVADO = 187,
		# EL MINOTAURO en el mapa (02/10, MinotauroAire): el hachazo que cae sobre quien lo recibe (o se clava en el suelo
		# si lo esquiva), lo que le llega a cada uno con el Barrido (la sangre; el filo va por el suelo), el enganche de la
		# Cornada y el temblor de quien le pilla el Pisoton.
		MINO_HACHAZO = 188, MINO_BARRIDO = 189, MINO_CORNADA = 190, MINO_SISMO = 191,
		# EL ARCO Y LA BALLESTA (02/10, DistanciaAire): la flecha, el virote y el virote que atraviesa al primero.
		FLECHA = 192, VIROTE = 193, VIROTE_PASA = 194,
		# Y SUS HABILIDADES (02/10): cada una con su comportamiento de DistanciaAire.
		FLECHA_CARGADA = 195, FLECHA_PERFORA = 196, FLECHA_LLUVIA = 197, FLECHA_CLAVA = 198, VIROTE_PESADO = 199, VIROTE_PERNO = 200, VIROTE_CLAVO = 201, RECARGA_FX = 202, TENSA_ARCO = 203,
		# El Salto atras y la Andanada (03/10): el mismo dibujo que la flecha y el virote del basico, con estilo propio
		# para que el cuerpo haga SU gesto (ANIM_CUERPO_MAPA va por estilo).
		FLECHA_SALTO = 204, ANDANADA = 205,
		# LOS MUTANTES DEL SLIME PROFUNDO (07/10, ProfundoAire.sobre_cuerpo): el PINCHAZO de la anemona del arrecife (del slime
		# a quien le pega) y el DESTELLO HELADO del aura fria de la escarcha (en quien se queda congelado).
		PROFUNDO_ANEMONA = 206, PROFUNDO_HELADA = 207,
		# LOS MUTANTES DEL REY SLIME (07/10, ReyAire.sobre_cuerpo): la CORONITA del Decreto sobre el señalado y el TRIBUTO
		# (el cristal del subdito caido que vuela hasta el rey).
		REY_DECRETO = 208, REY_TRIBUTO = 209,
		# LA CRIA LANZADA (09/10, el Brote y la Orden real del Rey): no pinta nada (lo que vuela es la propia cria, en arco:
		# CombatTactico.lanzar_cria); su gesto es el brote del Rey y su impacto, al CAER, la hace levantarse en todas las
		# maquinas. Su vuelo = CombatTactico.T_VUELO_CRIA.
		CRIA_LANZADA = 210,
		# LOS MUTANTES DE LA RATA (30/10, RataAire encima de las mandibulas de BestiaAire): el mordisco y el frenesi con
		# JIRONES de sombra (la sombria; tambien su Mordisco a traicion), con ESQUIRLAS de cristal (la drusa y la de cuarzo
		# ahumado), el CORTE de cristal de la Embestida que atraviesa y el VELO sobre los ojos del Destello.
		RATA_MORDISCO_SOMBRA = 211, RATA_FRENESI_SOMBRA = 212, RATA_MORDISCO_CRISTAL = 213, RATA_FRENESI_CRISTAL = 214,
		RATA_CORTE_CRISTAL = 215, RATA_VELO = 216,
		# LOS MUTANTES DEL REY RATA (31/10, ReyRataAire): la LLAMADA (la grieta de los brotes junto al rey de la que salta
		# cada rata: va del rey a la rata, que espera escondida y salta al abrirse), el CAMPANAZO del Tapazo (el aro de
		# metal y la chatarra en quien lo recibe). (Las chispas del frente blindado salen con el impacto, como la placa
		# de la acorazada: CombatTactico._chispas_si_para.)
		REY_LLAMADA = 217, REY_CAMPANAZO = 218,
		# LOS MUTANTES DEL JABALI (31/10, JabaliAire): las ESPORAS del ancestral (en el, al recibir un golpe cuerpo a
		# cuerpo) y el REFLEJO de sus drusas (del jabali, a, a quien lanzo el hechizo, v). (El estallido de los colmillos
		# y la quema del musgo salen de sus estados: CombatTactico._tick_jabali.)
		JABALI_ESPORAS = 219, JABALI_REFLEJO = 220,
		# LOS MUTANTES DEL TRENT (03/11, TrentAire y AmbarAire): el Espantajo CHUPA a un enraizado (los hilos de el, a, a
		# la victima, v) y la garrapata hinchada REVIENTA al morir (en ella). (Lo demas sale de sus huellas o de sus estados:
		# SueloRoto.Tipo.TRENT_*, TacticoTrent.)
		TRENT_CHUPAR = 221, AMBAR_REVIENTA = 222,
		# LAS ARAÑAS MUTANTES (03/11, AranaAire): el rebote de rayo en SU azul, de pecho a pecho (no el amarillo del ARCO), y
		# lo que sueltan al llenarse las cargas, desde ellas.
		ARANA_ARCO = 223, ARANA_DESCARGA = 224, ARANA_EXPLOSION = 225,
		# el Hilo al rojo y el Capullo: el hilo de ascuas, de ella al golpeado.
		ARANA_HILO = 226,
		# LOS CORTES DE VIENTO (05/11, la Segadora mutante y el set Filo de aire): el impacto verde palido sobre quien lo
		# encaja (InsectoAire.Modo.VIENTO). No es cuerpo a cuerpo: el corte vuela, no embiste nadie.
		INSECTO_VIENTO = 227,
		# EL MICONIDO Y SUS MUTANTES EN PIXEL (10/11): la Estocada del muerto (esquirlas por detras), el velo del Destello y la
		# Luz que atrae (motas a la campana). El resto va por SIMA_PORRAZO / SIMA_TOS / SIMA_LATIGO segun quien ataca.
		SIMA_ESTOCADA = 228, SIMA_DESTELLO = 229, SIMA_ATRAE = 230,
		# LAS REACCIONES ELEMENTALES (12/11, CombatReacciones): su rotulo encima y su efecto; el peso dice cual.
		AVISO_REACCION = 231,
		# (13/11) LA ABERRACION Y SUS MUTANTES EN PIXEL (tools/sprites_sdf/aberracion_efectos_horno.py): el Chispazo del Ojo de la
		# tormenta (del ojo al que recibe), el Rayo del ojo (las chispas en cada uno; el zigzag gordo lo pinta su gesto), los
		# Tentaculos que cuelgan, las chispas del Electrizado (Descarga, Mirada chispeante, El ojo se abre) y la pasiva
		# conductora de la Masa galvanica (la descarga que salta a quien le pega).
		ABERRACION_CHISPAZO = 232, ABERRACION_RAYO = 233, ABERRACION_CUELGAN = 234, ABERRACION_CHISPAS = 235,
		ABERRACION_CONDUCTORA = 236,
		# (20/11) EL CAZADOR LUNAR en pixel: la Media luna (su hoja), la Marca (la creciente la pone _tick_marcas) y la
		# Caida (cae la luna del cielo). Antes iban con CHILLIDO, que no esta en DIBUJO_MAPA: en el juego no salia nada.
		LUNA_MEDIA = 237, LUNA_MARCA = 238, LUNA_CAIDA = 239,
		# (04/12) LOS NODOS DE LOS ARBOLES (ArbolAire), en el orden de ArbolAire.Modo.
		ARBOL_EXPLOSION = 240, ARBOL_HUECO = 241, ARBOL_SUELO = 242, ARBOL_ONDA = 243, ARBOL_GARFIO = 244, ARBOL_ANILLO = 245,
		# (11/12) EL GEISER de Mar de brasas (scripts/fx/geiser_lava.gd): no es de ArbolAire, lo pinta pasivas_vista aparte.
		ARBOL_GEISER = 246,
		# (11/12) LOS DEL VENABLO (scripts/fx/venablo_rayos.gd): el Trueno final, la Chispa y la Lanza clavada (peso 0 = la quita).
		ARBOL_TRUENO = 247, ARBOL_CHISPA = 248, ARBOL_CLAVADA = 249,
		# (12/12) EL ESTALLIDO DEL MANTO al acabarse (scripts/fx/manto_estalla.gd; su elemento va en "elem").
		ARBOL_MANTO = 250,
		ARBOL_SOL = 251, ARBOL_CIELO = 252, ARBOL_LUNA = 253, ARBOL_HALO = 254,   # (12/12) el cielo del Estallido (cielo_vista)
		# (13/12) UN GUSANITO DEL VACIO que sale de un sitio y muerde: el Hambre (del que ha caido) y el de la grieta que se queda
		# (peso 1 = del suelo, junto a quien muerde). eclipse_abismo.salto. EL ULTIMO: por la red son 8 bits.
		ARBOL_GUSANO = 255 }


# QUE GESTO hace cada arma con su golpe basico. La clave es WeaponData.Tipo.
#
# Vive aqui y no en weapon_data.gd porque es una tabla de PRESENTACION, y aqui estan los estilos:
# el .tres de un arma habla de daño, alcance y durabilidad, no de como se ve el mandoble.
#
# El que no este en la tabla se queda en MELEE (el empujon de tarjeta de siempre), asi que un arma
# nueva no revienta -- simplemente no dibuja hasta que se le ponga aqui.
const FX_ARMA := {
	1: Estilo.DAGA_CORTE,        # DAGA
	5: Estilo.ESTOQUE_PUNZADA,   # ESTOQUE
	2: Estilo.ESPADA_TAJO,       # ESPADA_CORTA
	3: Estilo.ESPADA_LARGA_TAJO, # ESPADA_LARGA
	4: Estilo.MANDOBLE_TAJO,     # MANDOBLE
	7: Estilo.MAZA_GOLPE,        # MAZA_PEQ
	6: Estilo.HACHA_TAJO,        # HACHA_GRANDE
	8: Estilo.MARTILLO_GOLPE,    # MARTILLO_GRANDE
	9: Estilo.BASTON_GOLPE,      # BASTON
	0: Estilo.PUNOS_GOLPE,       # PUNOS (ir a mano limpia tambien tiene su dibujo)
	# A DISTANCIA (02/10): la flecha y el virote (DistanciaAire).
	10: Estilo.FLECHA,           # ARCO
	11: Estilo.VIROTE,           # BALLESTA
}


# Los que en el MAPA pintan su dibujo propio sobre el cuerpo (ver la señal dibujo_en_mapa): la daga.
const DIBUJO_MAPA := [Estilo.CRIA_LANZADA, Estilo.DAGA_CORTE, Estilo.DAGA_RAFAGA, Estilo.PUNALADA, Estilo.IMBUIR_FILO,
	# el arco y la ballesta (DistanciaAire, 02/10): del pecho del que tira al cuerpo que recibe.
	Estilo.FLECHA, Estilo.VIROTE, Estilo.VIROTE_PASA,
	Estilo.FLECHA_CARGADA, Estilo.FLECHA_PERFORA, Estilo.FLECHA_LLUVIA, Estilo.FLECHA_CLAVA, Estilo.VIROTE_PESADO, Estilo.VIROTE_PERNO, Estilo.VIROTE_CLAVO, Estilo.RECARGA_FX, Estilo.TENSA_ARCO,
	Estilo.FLECHA_SALTO, Estilo.ANDANADA,
	# los mutantes del slime profundo (ProfundoAire, 07/10): el pinchazo de la anemona y el destello helado.
	Estilo.PROFUNDO_ANEMONA, Estilo.PROFUNDO_HELADA,
	# los mutantes del Rey Slime (ReyAire, 07/10): el Decreto y el Tributo.
	Estilo.REY_DECRETO, Estilo.REY_TRIBUTO,
	# los mutantes de la rata (RataAire, 30/10).
	Estilo.RATA_MORDISCO_SOMBRA, Estilo.RATA_FRENESI_SOMBRA, Estilo.RATA_MORDISCO_CRISTAL, Estilo.RATA_FRENESI_CRISTAL,
	Estilo.RATA_CORTE_CRISTAL, Estilo.RATA_VELO,
	# los mutantes del rey rata (ReyRataAire, 31/10).
	Estilo.REY_LLAMADA, Estilo.REY_CAMPANAZO,
	# los mutantes del jabali (JabaliAire, 31/10).
	Estilo.JABALI_ESPORAS, Estilo.JABALI_REFLEJO,
	# los mutantes del trent (TrentAire, AmbarAire, 03/11).
	Estilo.TRENT_CHUPAR, Estilo.AMBAR_REVIENTA,
	# las arañas mutantes (AranaAire, 03/11).
	Estilo.ARANA_ARCO, Estilo.ARANA_DESCARGA, Estilo.ARANA_EXPLOSION, Estilo.ARANA_HILO,
	# los slimes (SlimeAire, 28/09): sobre el cuerpo que recibe.
	Estilo.SLIME_GOLPE, Estilo.SLIME_ESCUPE, Estilo.SLIME_TROMBA, Estilo.SLIME_TROZO, Estilo.SLIME_IGNICION,
	# las bestias (BestiaAire, 28/09): sobre el cuerpo que recibe.
	Estilo.BESTIA_MORDISCO, Estilo.BESTIA_MORDISCO_SANGRA, Estilo.BESTIA_FRENESI,
	Estilo.BESTIA_DENTELLADA, Estilo.BESTIA_YUGULAR, Estilo.BESTIA_TEMBLOR,
	Estilo.BESTIA_COLMILLO, Estilo.BESTIA_CORNADA, Estilo.BESTIA_CHOQUE,
	Estilo.BESTIA_RAMALAZO, Estilo.BESTIA_PEGOTE,
	# los insectoides (InsectoAire, 29/09): sobre el cuerpo que recibe.
	Estilo.INSECTO_QUELICEROS, Estilo.INSECTO_PONZONA, Estilo.INSECTO_HEBRAS,
	Estilo.INSECTO_PALA, Estilo.INSECTO_ARROLLA, Estilo.INSECTO_CAPARAZON, Estilo.INSECTO_FORCIPULAS, Estilo.INSECTO_PATITAS,
	Estilo.INSECTO_TAJO, Estilo.INSECTO_GUADANA, Estilo.INSECTO_ESTOCADA, Estilo.INSECTO_VIENTO,
	# las simas (SimaAire, 30/09).
	Estilo.SIMA_PORRAZO, Estilo.SIMA_TOS, Estilo.SIMA_LATIGO, Estilo.SIMA_VENTOSA, Estilo.SIMA_CHUPADA,
	Estilo.SIMA_OIDOS, Estilo.SIMA_PALETOS, Estilo.SIMA_ALA, Estilo.SIMA_POLVO, Estilo.SIMA_VELO,
	Estilo.SIMA_ESTOCADA, Estilo.SIMA_DESTELLO, Estilo.SIMA_ATRAE,
	# y las bestias de las simas (FieraAire, 30/09).
	Estilo.FIERA_TESTARAZO, Estilo.FIERA_ZARPA, Estilo.FIERA_PLACA,
	Estilo.FIERA_FAUCES, Estilo.FIERA_YUGULAR, Estilo.FIERA_DENTELLADA, Estilo.FIERA_TENTACULO, Estilo.FIERA_MIRADA,
	Estilo.INSECTO_APRETON,
	# y la aberracion en pixel (13/11).
	Estilo.ABERRACION_CHISPAZO, Estilo.ABERRACION_RAYO, Estilo.ABERRACION_CUELGAN, Estilo.ABERRACION_CHISPAS,
	Estilo.ABERRACION_CONDUCTORA,
	# y el Cazador lunar (20/11).
	Estilo.LUNA_MEDIA, Estilo.LUNA_MARCA, Estilo.LUNA_CAIDA,
	# y las pasivas del repaso y los avisos (PasivaAire, 30/09).
	Estilo.PASIVA_LLAMADA, Estilo.PASIVA_ARDE, Estilo.PASIVA_DESTELLO,
	Estilo.AVISO_INTERRUMPIDO, Estilo.AVISO_RETRASO, Estilo.AVISO_INMUNE, Estilo.AVISO_REACCION,
	Estilo.ARBOL_EXPLOSION, Estilo.ARBOL_HUECO, Estilo.ARBOL_SUELO, Estilo.ARBOL_ONDA, Estilo.ARBOL_GARFIO, Estilo.ARBOL_ANILLO, Estilo.ARBOL_GEISER, Estilo.ARBOL_TRUENO, Estilo.ARBOL_CHISPA, Estilo.ARBOL_CLAVADA, Estilo.ARBOL_MANTO, Estilo.ARBOL_SOL, Estilo.ARBOL_CIELO, Estilo.ARBOL_LUNA, Estilo.ARBOL_HALO, Estilo.ARBOL_GUSANO,
	# y los constructos (ConstructoAire, 30/09).
	Estilo.CONSTRUCTO_PUNO, Estilo.CONSTRUCTO_MACHACA,
	Estilo.GARGOLA_ZARPA, Estilo.GARGOLA_PICADO, Estilo.GARGOLA_PETREA,
	Estilo.COLOSO_MAZO, Estilo.COLOSO_SISMO, Estilo.COLOSO_CLAVADO,
	# y el Minotauro (MinotauroAire, 02/10).
	Estilo.MINO_HACHAZO, Estilo.MINO_BARRIDO, Estilo.MINO_CORNADA, Estilo.MINO_SISMO,
	# y el estoque (EstoqueAire): todo de punta, sobre cada cuerpo.
	Estilo.ESTOQUE_PUNZADA, Estilo.ESTOCADA_PENETRANTE, Estilo.FINTAS, Estilo.PASO_LIGERO,
	Estilo.PUNZADA_NERVIO, Estilo.DANZA_ACERO, Estilo.EN_GUARDIA, Estilo.DEFENSA,
	# y la espada corta (EspadaAire): tajos con cuerpo, sobre cada cuerpo.
	Estilo.ESPADA_TAJO, Estilo.TAJO_QUEBRANTADOR, Estilo.DOBLE_TAJO, Estilo.CAMBIO_RITMO,
	Estilo.SENALAR_HUECO, Estilo.CORTE_TENDONES,
	# y la espada larga (EspadaAire / EstoqueAire) y el escudazo (EscudoAire), 25/09.
	Estilo.ESPADA_LARGA_TAJO, Estilo.TAJO_PESADO, Estilo.TAJO_DESARMANTE, Estilo.GUARDIA_ROTA,
	Estilo.ESTOCADA_MARCIAL, Estilo.ESCUDAZO, Estilo.EMBESTIDA_ESCUDO,
	# y las de apoyo (ApoyoAire): lo de la huella sale por el suelo; esto es lo de cada cuerpo.
	Estilo.VOTO_GUARDIA, Estilo.VOZ_MANDO, Estilo.PROVOCACION_FX, Estilo.COBERTURA, Estilo.ESCOLTA_FX,
	Estilo.MURO_GUARDIAN, Estilo.GUARDIA_CARNE_FX, Estilo.POSTURA_RODELA,
	# y la maza pequeña (MazaAire), 25/09: porrazos sobre cada cuerpo y lo de los tuyos en las de apoyo. El Golpe
	# demoledor y el Aplastamiento NO (26/09, lo dijo el: "pegas uno que golpea a todos"): como el Golpe sismico, un
	# solo mazazo al suelo; su dibujo es la rotura, sin nada en cada cuerpo.
	Estilo.MAZA_GOLPE, Estilo.ROMPEPIERNAS, Estilo.CULATAZO, Estilo.GRITO_ALIENTO, Estilo.MURO_ALIADOS,
	# y el baston y la varita (BastonAire), 26/09: el palo en cada cuerpo, lo de los tuyos y lo que te echas encima.
	# El Sello arcano NO: se cierra en el suelo y alcanza a todos a la vez (un golpe de area = un impacto).
	Estilo.BASTON_GOLPE, Estilo.BASTONAZO, Estilo.VIENTO_LIMPIO, Estilo.FOCO_ARCANO, Estilo.VELO_UMBRIO,
	Estilo.PURIFICAR, Estilo.CHISPA_VINCULADA, Estilo.EGIDA_MENOR,
	# y el ARCO de las cadenas de rayo (MagiaAire, 26/09): de pecho a pecho, del ultimo tocado al siguiente.
	Estilo.ARCO,
	# y el Vendaje de luz sobre el aliado (MagiaAire.cura).
	Estilo.CURACION_LUZ,
	# y las magias sin golpe (MagiaAire): maldicion, fortaleza y el filo que viaja.
	Estilo.MALDICION, Estilo.FORTALECER, Estilo.IMBUIR_ELEM,
	# y el rayo de la Tormenta (MagiaMayor), del borde del ojo a cada uno.
	Estilo.TORMENTA_RAYO,
	# y la columna de luz de la cura de grupo (MagiaMayor), sobre cada uno de los tuyos.
	Estilo.CURA_GRUPO,
	# y el manto que llega al cuerpo de un aliado (MagiaAire.filo, cuerpo).
	Estilo.IMBUIR_CUERPO,
	# y el chorro de petalos del prismatico (MagiaMayor).
	Estilo.IMBUIR_PRISMA]

# LOS GESTOS DEL JUGADOR, para lo que hay que tratar distinto por ser suyo. Hoy es una cosa: el
# COLOR. Un bicho tiñe su golpe con su color_visual, pero un arma es de ACERO mientras no la imbuyan
# (ver _color_golpe en combat.gd), y sin esta lista los tajos salian del rojo de bicho.
const FX_JUGADOR := [Estilo.DAGA_CORTE, Estilo.DAGA_RAFAGA, Estilo.PUNALADA,
	Estilo.FLECHA, Estilo.VIROTE, Estilo.VIROTE_PASA,
	Estilo.FLECHA_CARGADA, Estilo.FLECHA_PERFORA, Estilo.FLECHA_LLUVIA, Estilo.FLECHA_CLAVA, Estilo.VIROTE_PESADO, Estilo.VIROTE_PERNO, Estilo.VIROTE_CLAVO, Estilo.RECARGA_FX, Estilo.TENSA_ARCO,
	Estilo.FLECHA_SALTO, Estilo.ANDANADA,
	Estilo.IMBUIR_FILO, Estilo.DESVANECER,
	Estilo.ESTOQUE_PUNZADA, Estilo.ESTOCADA_PENETRANTE, Estilo.FINTAS, Estilo.EN_GUARDIA,
	Estilo.PASO_LIGERO, Estilo.PUNZADA_NERVIO, Estilo.DANZA_ACERO,
	Estilo.ESPADA_TAJO, Estilo.TAJO_QUEBRANTADOR, Estilo.DOBLE_TAJO, Estilo.CAMBIO_RITMO,
	Estilo.SENALAR_HUECO, Estilo.CORTE_TENDONES,
	Estilo.ESPADA_LARGA_TAJO, Estilo.TAJO_PESADO, Estilo.TAJO_DESARMANTE, Estilo.GUARDIA_ROTA,
	Estilo.VOTO_GUARDIA, Estilo.ESTOCADA_MARCIAL, Estilo.VOZ_MANDO, Estilo.ESCUDAZO,
	Estilo.MANDOBLE_TAJO, Estilo.TAJO_DEVASTADOR, Estilo.MOLINETE, Estilo.GRITO_GUERRA,
	Estilo.TAJO_VERDUGO, Estilo.SEGAR, Estilo.ACERO_EN_ALTO,
	Estilo.MAZA_GOLPE, Estilo.GOLPE_DEMOLEDOR, Estilo.ROMPEPIERNAS, Estilo.APLASTAMIENTO,
	Estilo.GRITO_ALIENTO, Estilo.MURO_ALIADOS, Estilo.CULATAZO,
	Estilo.HACHA_TAJO, Estilo.HENDEDURA, Estilo.HACHAZO_BRUTAL, Estilo.CARNICERIA,
	Estilo.DESGARRO, Estilo.SED_SANGRE,
	Estilo.MARTILLO_GOLPE, Estilo.GOLPE_SISMICO, Estilo.ONDA_EXPANSIVA, Estilo.ROMPECORAZAS,
	Estilo.MARTILLO_GUERRA, Estilo.MARTILLO_EN_ALTO, Estilo.TEMBLOR_SUELO,
	Estilo.BASTON_GOLPE, Estilo.BASTONAZO, Estilo.FOCO_ARCANO, Estilo.SELLO_ARCANO,
	Estilo.VELO_UMBRIO, Estilo.VIENTO_LIMPIO,
	Estilo.PUNOS_GOLPE, Estilo.EMBESTIDA_ESCUDO, Estilo.PROVOCACION_FX, Estilo.GUARDIA_CARNE_FX,
	Estilo.COBERTURA,
	Estilo.PURIFICAR, Estilo.CHISPA_VINCULADA, Estilo.EGIDA_MENOR,
	Estilo.POSTURA_RODELA, Estilo.ESCOLTA_FX, Estilo.MURO_GUARDIAN]

# LO QUE **NO** TIÑE LA IMBUICION. La regla es: si en el dibujo aparece TU metal -- el arma o el
# escudo --, lleva el elemento; si no, no.
#
# Existe porque _color_golpe teñia CUALQUIER estilo de FX_JUGADOR, o sea los 67: con la daga
# emponzoñada se te ponian verdes el Voto de guardia, el Muro de aliados, el Sello arcano, los gritos
# y la Cobertura. El veneno esta en el filo, no en tu voz.
#
# QUE SE QUEDA FUERA y por que:
#   los GRITOS y las ondas          no son metal, son aire
#   el MURO DE ALIADOS              son las placas de LOS DEMAS, no las tuyas
#   lo ARCANO del baston y la varita  un signo no es la punta del palo
#   las SOMBRAS y la SED DE SANGRE  ya llevan su propio color a mano
#
# Y lo que NO esta aqui -- los golpes, el Filo emponzoñado, las posturas que enseñan el arma y todo
# lo que pinta TU escudo -- si se tiñe, y ademas el elemento se le COMPORTA encima (ver
# CapaHechizos._elemento_en_metal).
const FX_SIN_IMBUICION := [Estilo.GRITO_GUERRA, Estilo.VOZ_MANDO, Estilo.GRITO_ALIENTO,
	Estilo.MURO_ALIADOS, Estilo.SED_SANGRE, Estilo.DESVANECER, Estilo.VELO_UMBRIO,
	Estilo.FOCO_ARCANO, Estilo.SELLO_ARCANO, Estilo.VIENTO_LIMPIO,
	Estilo.PURIFICAR, Estilo.CHISPA_VINCULADA, Estilo.EGIDA_MENOR,
	# La ESCOLTA es un vinculo entre dos, no metal tuyo: no lleva el elemento. Las otras dos SI
	# pintan tu escudo (rodela y torre), asi que se tiñen como todo lo demas que enseña tu hierro.
	Estilo.ESCOLTA_FX]


# EL GRIS DE UN ARMA SIN IMBUIR. Vive aqui porque lo necesitan los dos lados: combat.gd lo manda
# como color del golpe y CapaHechizos lo compara para saber si el arma lleva algo encima o no.
#
# Y SE COMPARA POR IGUALDAD, no "a ojo" por la saturacion del color. Se intento adivinar con un
# `|g - b| > 0.06` y este mismo gris lo colaba como imbuido: 0.82 - 0.76 da 0.06000000000000005 en
# coma flotante, o sea MAYOR que 0.06 por un pelo, y el fogonazo de la Puñalada salia gris en vez de
# rojo. Comparar con el color exacto que manda combat.gd no tiene ese problema.
const ACERO := Color(0.72, 0.76, 0.82)

# Cuanto tarda cada efecto en llegar desde que nace. Se usa para dar de alta el dibujo ANTES del
# instante del golpe, de forma que el impacto aterrice EXACTAMENTE cuando salen el numero y la
# sacudida: si el rayo llegara despues del temblor, se leeria al reves.
const T_VUELO := {
	# EL SHOCK TERMICO es el vuelo mas largo del juego, y a proposito: es una bola gorda que tiene
	# que verse CRUZAR. El doble que un proyectil normal.
	#
	# Y ojo, que este es el sitio donde se rompio: al nacer el estilo no se apunto aqui, se quedo en
	# el 0.0 por defecto -- que significa "no se dibuja nada" -- y el hechizo salia SIN NINGUN
	# efecto en el juego, mientras en el visor de la capa se veia perfecto (alli se da de alta a
	# mano y esta tabla no pinta nada). Es la misma piedra que se llevo por delante los mordiscos.
	Estilo.SHOCK_TERMICO: 0.42,
	# EL VAPOR no viaja: es lo que le llega a un VECINO cuando revienta en el principal, igual que la
	# EXPLOSION de la Brasa. Un pelin de vuelo para que la nube haya empezado a abrirse cuando entran
	# el numero y el temblor -- y porque un 0.0 aqui significa "no se dibuja nada".
	Estilo.SHOCK_VAPOR: 0.10,
	# LUZ y SOMBRA no viajan: nacen encima del objetivo (el destello revienta ahi, la voragine se
	# abre ahi). El vuelo es solo el adelanto con el que empiezan antes del numero y el temblor.
	# Y recuerda: un 0.0 aqui significa "no se dibuja nada".
	Estilo.LUZ_ESTALLIDO: 0.10, Estilo.SOMBRA_VORAGINE: 0.14,
	# El ECLIPSE se abre antes que los otros dos: la voragine tiene que estar girando ya cuando
	# entra el golpe, porque el destello -- que es el remate -- va DESPUES.
	Estilo.ECLIPSE: 0.18,
	# La CURACION nace encima del que se cura, no viaja. Un pelin de adelanto para que el halo ya
	# este abierto cuando sube la barra de vida. (Y un 0.0 aqui seria "no se dibuja nada".)
	Estilo.CURACION_LUZ: 0.12, Estilo.CURACION_LUZ_MAYOR: 0.14,
	Estilo.MALDICION: 0.1, Estilo.FORTALECER: 0.1, Estilo.IMBUIR_ELEM: 0.6, Estilo.TORMENTA_RAYO: 0.06, Estilo.CURA_GRUPO: 0.12, Estilo.IMBUIR_CUERPO: 0.6, Estilo.IMBUIR_PRISMA: 0.6,
	# LOS DE LOS HONGOS. Ninguno viaja: la nube brota encima del alcanzado y el micelio sale del
	# suelo, asi que su vuelo es solo el ADELANTO con el que empieza a dibujarse. La nube lo lleva
	# largo porque tiene que verse ABRIRSE antes del impacto -- ahi esta toda la habilidad.
	Estilo.NUBE_ESPORAS: 0.26, Estilo.MICELIO: 0.10,
	# LOS DE LA SANGUIJUELA. Ninguno viaja: la tarjeta embiste y la boca llega con ella, asi que el
	# vuelo es solo el ADELANTO con el que empieza a dibujarse. El drenaje lo lleva mas corto porque
	# son tres o cuatro golpes seguidos y con adelantos largos se pisan unos a otros.
	Estilo.VENTOSA: 0.07, Estilo.DRENAR: 0.05,
	# EL ALETEO VIAJA DE VERDAD, y la NUBE tambien (antes nacia encima de la victima): el polvo sale de
	# las alas de la polilla y cruza hasta la cara. Si no se ve salir, no se entiende de donde viene.
	Estilo.ALETEO: 0.22,
	# LOS DE LA SEGADORA. No viajan: la tarjeta embiste y la hoja llega con ella.
	Estilo.GUADANA: 0.06, Estilo.ENSARTE: 0.06,
	Estilo.MELEE: 0.0, Estilo.PROYECTIL: 0.20, Estilo.ARCANO: 0.18, Estilo.RAYO: 0.10,
	Estilo.CAIDA_RAYO: 0.16, Estilo.CAIDA_GOTA: 0.22, Estilo.BARRIDO: 0.26, Estilo.ARCO: 0.14,
	# El mismo vuelo que la ola de agua: las dos son un frente que cruza la fila, y si una tardara
	# menos que la otra el fuego llegaria antes que el numero.
	Estilo.OLA_IGNEA: 0.26,
	# La EXPLOSION no viaja: nace donde revienta. Un pelin de vuelo para que la onda haya empezado
	# a abrirse cuando entran el numero y el temblor, y no salga toda de golpe con ellos.
	Estilo.EXPLOSION: 0.08,
	# El SPLAT cae de MAS ARRIBA que un rayo y pesa mas: se ve venir, que es media gracia.
	Estilo.SPLAT: 0.34, Estilo.ESCUPITAJO: 0.26, Estilo.AURA: 0.10,
	# Los del slime en el mapa: el escupitajo y el trozo VIAJAN (su vuelo es el viaje), la columna cae.
	Estilo.CRIA_LANZADA: 0.45,
	# La LLAMADA: se abre la grieta y la rata sale de un salto (ReyRataAire.t_abierto + CombatTactico.T_SALTO_GRIETA).
	Estilo.REY_LLAMADA: 0.9,
	Estilo.REY_CAMPANAZO: 0.04,
	Estilo.JABALI_ESPORAS: 0.05, Estilo.JABALI_REFLEJO: 0.5,
	Estilo.TRENT_CHUPAR: 0.05, Estilo.AMBAR_REVIENTA: 0.05,
	Estilo.ARANA_ARCO: 0.14, Estilo.ARANA_DESCARGA: 0.05, Estilo.ARANA_EXPLOSION: 0.05, Estilo.ARANA_HILO: 0.14,
	Estilo.SLIME_GOLPE: 0.05, Estilo.SLIME_ESCUPE: 0.26, Estilo.SLIME_TROMBA: 0.16, Estilo.SLIME_TROZO: 0.22, Estilo.SLIME_IGNICION: 0.10,
	# Las mandibulas se cierran en ese tiempo: se juntan justo en el golpe.
	Estilo.BESTIA_MORDISCO: 0.14, Estilo.BESTIA_MORDISCO_SANGRA: 0.14, Estilo.BESTIA_FRENESI: 0.08,
	Estilo.BESTIA_DENTELLADA: 0.18, Estilo.BESTIA_YUGULAR: 0.14,
	# El temblor del Chillido empieza EN el golpe (cuando le pasa la onda): un pelin de vuelo solo para que se dibuje.
	Estilo.BESTIA_TEMBLOR: 0.02,
	# El colmillo sube en ese tiempo y llega arriba en el golpe; el choque sale EN el golpe.
	Estilo.BESTIA_COLMILLO: 0.12, Estilo.BESTIA_CORNADA: 0.18, Estilo.BESTIA_CHOQUE: 0.02,
	# La raiz del ramalazo brota, se alza y cae: sale bastante antes del golpe.
	Estilo.BESTIA_RAMALAZO: 0.3, Estilo.BESTIA_PEGOTE: 0.02,
	# Los colmillos de la araña llegan abiertos y se clavan en el golpe; las hebras salen EN el golpe (al caer la red).
	Estilo.INSECTO_QUELICEROS: 0.14, Estilo.INSECTO_PONZONA: 0.14, Estilo.INSECTO_HEBRAS: 0.02,
	# La pala llega y se aplasta en el golpe; la bola y el reflejo salen EN el golpe (la bola, cuando le pasa por encima).
	Estilo.INSECTO_PALA: 0.12, Estilo.INSECTO_ARROLLA: 0.02, Estilo.INSECTO_CAPARAZON: 0.02,
	# Las forcipulas llegan abiertas y se cruzan en el golpe; las patitas empiezan a clavarse justo antes.
	Estilo.INSECTO_FORCIPULAS: 0.14, Estilo.INSECTO_PATITAS: 0.06,
	# La hoja de la segadora cruza el cuerpo en el viaje y corta en el golpe.
	Estilo.INSECTO_TAJO: 0.12, Estilo.INSECTO_GUADANA: 0.12, Estilo.INSECTO_ESTOCADA: 0.1, Estilo.INSECTO_VIENTO: 0.02,
	# El porrazo y la tos salen EN el golpe; el latigo sale de la mano y tarda en llegar (SimaAire.T_LATIGO_VA).
	Estilo.SIMA_PORRAZO: 0.02, Estilo.SIMA_TOS: 0.02, Estilo.SIMA_LATIGO: 0.2,
	Estilo.SIMA_ESTOCADA: 0.1, Estilo.SIMA_DESTELLO: 0.02, Estilo.SIMA_ATRAE: 0.02,
	# La boca llega abierta y se cierra en el golpe; las gotas suben EN el golpe.
	Estilo.SIMA_VENTOSA: 0.12, Estilo.SIMA_CHUPADA: 0.02, Estilo.SIMA_OIDOS: 0.02, Estilo.SIMA_PALETOS: 0.1,
	Estilo.SIMA_ALA: 0.12, Estilo.SIMA_POLVO: 0.02, Estilo.SIMA_VELO: 0.02, Estilo.INSECTO_APRETON: 0.02,
	# El testarazo y el caparazon salen EN el golpe; la garra llega cruzando (FieraAire._zarpa).
	Estilo.FIERA_TESTARAZO: 0.02, Estilo.FIERA_ZARPA: 0.1, Estilo.FIERA_PLACA: 0.02,
	# Las fauces llegan abiertas y se cierran en el golpe; la Yugular sale AL DESPEGAR (lo que dura el salto,
	# CombatTactico.T_SALTO_BICHO): la estela de sombra va con el por el aire.
	Estilo.FIERA_FAUCES: 0.14, Estilo.FIERA_YUGULAR: 0.4, Estilo.FIERA_DENTELLADA: 0.18,
	# El tentaculo brota mientras llega el golpe; el ojo se abre EN el golpe (cuando le llega la Mirada por su cono).
	Estilo.FIERA_TENTACULO: 0.16, Estilo.FIERA_MIRADA: 0.02,
	# (13/11) la aberracion en pixel: el chispazo y la descarga que salta tardan un pelo; las chispas, EN el golpe.
	Estilo.ABERRACION_CHISPAZO: 0.06, Estilo.ABERRACION_RAYO: 0.02, Estilo.ABERRACION_CUELGAN: 0.04,
	Estilo.ABERRACION_CHISPAS: 0.02, Estilo.ABERRACION_CONDUCTORA: 0.04,
	# (20/11) la hoja de luna sale del zarpazo un pelo antes; la luna del cielo se ALZA y CAE en lo que dura (LunaCielo.T_ALZA +
	# T_CAE, en segundos reales: 1,1 s x RITMO_BASE; el jefe: "es muy epico, lo suyo es que dure un poco mas"). VUELO_ESPERA.
	Estilo.LUNA_MEDIA: 0.12, Estilo.LUNA_MARCA: 0.02, Estilo.LUNA_CAIDA: 0.8,
	# Las pasivas y los avisos salen EN el golpe (la lengua de fuego sale del golpe y viaja por su cuenta).
	Estilo.PASIVA_LLAMADA: 0.02, Estilo.PASIVA_ARDE: 0.02, Estilo.PASIVA_DESTELLO: 0.02,
	Estilo.ARBOL_EXPLOSION: 0.02, Estilo.ARBOL_HUECO: 0.02, Estilo.ARBOL_SUELO: 0.02, Estilo.ARBOL_ONDA: 0.02,
	Estilo.ARBOL_GARFIO: 0.02, Estilo.ARBOL_ANILLO: 0.02, Estilo.ARBOL_GEISER: 0.02, Estilo.ARBOL_TRUENO: 0.02, Estilo.ARBOL_CHISPA: 0.02, Estilo.ARBOL_CLAVADA: 0.02, Estilo.ARBOL_MANTO: 0.02, Estilo.ARBOL_SOL: 0.02, Estilo.ARBOL_CIELO: 0.02, Estilo.ARBOL_LUNA: 0.02, Estilo.ARBOL_HALO: 0.02, Estilo.ARBOL_GUSANO: 0.5,
	Estilo.AVISO_INTERRUMPIDO: 0.02, Estilo.AVISO_RETRASO: 0.02, Estilo.AVISO_INMUNE: 0.02, Estilo.AVISO_REACCION: 0.02,
	# Los tentaculos de la anemona se estiran mientras llega el golpe (ProfundoAire.T_ESTIRA); el hielo, EN el golpe.
	Estilo.PROFUNDO_ANEMONA: 0.12, Estilo.PROFUNDO_HELADA: 0.02,
	# (el Decreto se forma cuando alza la corona -IMPACTO_ANIM_MAPA 'decreto'-; el Tributo sale al caer el subdito)
	Estilo.REY_DECRETO: 0.0, Estilo.REY_TRIBUTO: 0.0,
	# Los mutantes de la rata: las mandibulas como las de la rata (llegan abiertas y se cierran en el golpe); el corte y el
	# velo, EN el golpe.
	Estilo.RATA_MORDISCO_SOMBRA: 0.14, Estilo.RATA_FRENESI_SOMBRA: 0.08, Estilo.RATA_MORDISCO_CRISTAL: 0.14,
	Estilo.RATA_FRENESI_CRISTAL: 0.08, Estilo.RATA_CORTE_CRISTAL: 0.02, Estilo.RATA_VELO: 0.02,
	# El puño lo lleva su sprite: el barro revienta EN el golpe.
	Estilo.CONSTRUCTO_PUNO: 0.02, Estilo.CONSTRUCTO_MACHACA: 0.02,
	# La garra la lleva su sprite y los surcos se abren EN el golpe; la losa cae EN el golpe; la piedra sube cuando le
	# llega la onda por su cono.
	Estilo.GARGOLA_ZARPA: 0.02, Estilo.GARGOLA_PICADO: 0.02, Estilo.GARGOLA_PETREA: 0.02,
	# El brazo del coloso lo lleva su sprite (cae EN el golpe); el temblor, cuando le llega su anillo; el aviso, ya.
	Estilo.COLOSO_MAZO: 0.02, Estilo.COLOSO_SISMO: 0.02, Estilo.COLOSO_CLAVADO: 0.02,
	# El hacha del Minotauro la lleva su sprite: el filo baja EN el golpe (MinotauroAire.T_BAJA antes); lo demas, ya.
	Estilo.MINO_HACHAZO: 0.08, Estilo.MINO_BARRIDO: 0.02, Estilo.MINO_CORNADA: 0.02, Estilo.MINO_SISMO: 0.02,
	Estilo.VORTICE: 0.24, Estilo.ARRASTRE: 0.18,
	# CERO SIGNIFICA "NO SE DIBUJA NADA". No es solo que el efecto salga sin adelanto: el `vuelo > 0`
	# de mas abajo (donde se llama a CapaHechizos.alta) es justo lo que hace que el MELEE no pinte
	# nada, asi que un estilo a 0.0 no llega a darse de alta en su vida. Ya mordio una vez: los
	# mordiscos estaban a 0.0 "porque no viajan, van con la embestida" y las tres habilidades de
	# rata no sacaban ningun efecto.
	#
	# Los mordiscos no viajan de verdad (la tarjeta es la que se lanza y las fauces se cierran donde
	# aterriza), asi que su vuelo es solo el adelanto con el que se abre la boca antes del golpe.
	Estilo.MORDISCO: 0.05, Estilo.COLMILLAZO: 0.06, Estilo.YUGULAR: 0.07,
	Estilo.CHILLIDO: 0.14, Estilo.ZARPAZO: 0.06,
	# Los cinco de cuerpo a cuerpo tampoco viajan: su vuelo es el adelanto con el que empieza el
	# dibujo. La CARGA lleva el mas largo porque tiene que verse VENIR (las lineas de velocidad
	# entran antes que el choque) y el PISOTON un pelin, para que la grieta abra con el temblor.
	Estilo.PLACAJE: 0.05, Estilo.CORNADA: 0.06, Estilo.CARGA: 0.08,
	Estilo.PISOTON: 0.07, Estilo.GOLPETAZO: 0.05,
	# Las RAICES no las lanza nadie: brotan del suelo. El vuelo es lo que tardan en salir, y va largo
	# a proposito -- tienen que verse SUBIR, que es lo que dice "te estan atrapando".
	Estilo.RAICES: 0.16,
	# Los de ponerse a cubierto no viajan (nacen sobre el propio bicho), pero llevan vuelo LARGO a
	# proposito: es lo que tardan en cerrarse encima, y eso es justo lo que hay que ver. El muro va
	# el que mas porque se levanta hilada a hilada.
	Estilo.CAPARAZON: 0.18, Estilo.MURALLA: 0.24, Estilo.ESCUDO: 0.16,
	# La TELARAÑA es lo unico de los bichos que VIAJA de verdad (se la lanza), de ahi el vuelo largo.
	# Los demas van con la embestida, asi que su vuelo es solo el adelanto del dibujo.
	Estilo.PONZONA: 0.06, Estilo.TELARANA: 0.24, Estilo.ENROSQUE: 0.10,
	Estilo.PATAS: 0.05, Estilo.RODADA: 0.10,
	# La MIRADA es de las pocas que de verdad VIAJA: el ojo se abre en el lanzador y la onda cruza,
	# asi que necesita vuelo para que se vea salir. El LATIGAZO va con el golpe.
	Estilo.MIRADA: 0.26, Estilo.LATIGAZO: 0.06,
	# LO DEL JUGADOR. Ninguno viaja: la tarjeta embiste y el arma llega con ella, asi que el vuelo es
	# solo el ADELANTO con el que empieza el gesto. La daga los tiene CORTOS a proposito -- es un arma
	# rapida, y con adelantos largos el corte parecia un mandoble a camara lenta.
	#
	# La PUÑALADA lleva algo mas: la hoja se arma antes de entrar, y ese instante de espera es lo que
	# la hace leerse como un golpe apuntado y no como un corte mas.
	Estilo.DAGA_CORTE: 0.04, Estilo.DAGA_RAFAGA: 0.05, Estilo.PUNALADA: 0.09,
	# EL ARCO Y LA BALLESTA SI VIAJAN: es lo que tarda en cruzar (DistanciaAire se queda con lo que de su velocidad,
	# con esto de tope). El virote, mas rapido.
	Estilo.FLECHA: 0.20, Estilo.VIROTE: 0.15, Estilo.VIROTE_PASA: 0.15, Estilo.FLECHA_SALTO: 0.20, Estilo.ANDANADA: 0.15,
	Estilo.FLECHA_CARGADA: 0.22, Estilo.FLECHA_PERFORA: 0.20, Estilo.FLECHA_LLUVIA: 0.25, Estilo.FLECHA_CLAVA: 0.20,
	Estilo.VIROTE_PESADO: 0.16, Estilo.VIROTE_PERNO: 0.15, Estilo.VIROTE_CLAVO: 0.15,
	# Los de sobre uno mismo no viajan: su vuelo es lo que tardan en verse antes del numero (no hay numero).
	Estilo.RECARGA_FX: 0.10, Estilo.TENSA_ARCO: 0.10,
	# IMBUIR_FILO no viaja (te la echas encima) y va largo: hay que ver la hoja mojarse.
	Estilo.IMBUIR_FILO: 0.30, Estilo.DESVANECER: 0.10,
	# EL ESTOQUE. Su vuelo es el ARMADO: la punta se echa atras antes de salir disparada, y eso es
	# justo lo que hace que una estocada se lea como apuntada y no como un manotazo. Las rapidas
	# (basico, fintas, danza) apenas se arman; las gordas se toman su tiempo.
	Estilo.ESTOQUE_PUNZADA: 0.07, Estilo.ESTOCADA_PENETRANTE: 0.13, Estilo.FINTAS: 0.06,
	Estilo.PASO_LIGERO: 0.08, Estilo.PUNZADA_NERVIO: 0.10, Estilo.DANZA_ACERO: 0.06,
	# La postura no viaja: se abre sobre uno mismo y hay que verla montarse.
	Estilo.EN_GUARDIA: 0.22,
	# LA ESPADA CORTA. Un pelin mas de adelanto que la daga: la hoja pesa mas y el brazo tarda mas en
	# arrancar. El QUEBRANTADOR es el que mas, porque hay que ver venir el golpe que abre la guardia.
	Estilo.ESPADA_TAJO: 0.06, Estilo.TAJO_QUEBRANTADOR: 0.11, Estilo.DOBLE_TAJO: 0.05,
	Estilo.CAMBIO_RITMO: 0.06, Estilo.SENALAR_HUECO: 0.07, Estilo.CORTE_TENDONES: 0.07,
	# LA ESPADA LARGA. Los adelantos mas largos de todas las armas hasta ahora: la hoja pesa y hay que
	# verla CAER. El TAJO_PESADO es el que mas, que es literalmente su gracia.
	Estilo.ESPADA_LARGA_TAJO: 0.09, Estilo.TAJO_PESADO: 0.16, Estilo.TAJO_DESARMANTE: 0.10,
	Estilo.GUARDIA_ROTA: 0.09, Estilo.ESTOCADA_MARCIAL: 0.11, Estilo.ESCUDAZO: 0.07,
	# Los dos que no son golpes: la postura se monta y la orden sale de ti.
	Estilo.VOTO_GUARDIA: 0.24, Estilo.VOZ_MANDO: 0.18,
	# LOS MANDOBLES: los adelantos mas largos del juego. Este arma es LENTA y esa es su identidad --
	# lo que la hace temible es que la ves venir. El VERDUGO se lleva el record: se anuncia un turno
	# entero (carga_turnos) y encima tarda en bajar.
	Estilo.MANDOBLE_TAJO: 0.13, Estilo.TAJO_DEVASTADOR: 0.20, Estilo.MOLINETE: 0.14,
	Estilo.GRITO_GUERRA: 0.16, Estilo.TAJO_VERDUGO: 0.30, Estilo.SEGAR: 0.12,
	Estilo.ACERO_EN_ALTO: 0.20,
	# LA MAZA PEQUEÑA. Su adelanto es lo que tarda la cabeza en LLEGAR, y en un arma roma eso pesa
	# mas que en una espada corta (0.06) aunque las dos sean de una mano: lo que hace daño aqui es la
	# masa, y la masa se ve venir. El CULATAZO es la excepcion y va el mas corto del arma -- es un
	# mangazo seco a la cabeza, y con adelanto largo parecia otro mazazo mas.
	Estilo.MAZA_GOLPE: 0.08, Estilo.GOLPE_DEMOLEDOR: 0.15, Estilo.ROMPEPIERNAS: 0.10,
	Estilo.APLASTAMIENTO: 0.13, Estilo.CULATAZO: 0.05,
	# Los dos que no son golpes: se los echas a LOS TUYOS y hay que verlos montarse.
	Estilo.GRITO_ALIENTO: 0.18, Estilo.MURO_ALIADOS: 0.20,
	# EL HACHA GRANDE. Adelantos largos: es la mas lenta del arsenal (velocidad 0.72) y su gracia,
	# como la del mandoble, es que la ves venir. El BRUTAL se lleva el mas largo del arma -- es su
	# golpe gordo y hay que verlo cargar.
	#
	# LA CARNICERIA ES LA EXCEPCION y va la mas corta de TODO el juego (0.04): son tres hachazos
	# atropellados, y con el adelanto largo del resto del arma se veian venir uno a uno, o sea
	# ordenados. Lo que cuenta esa habilidad es justo que ha dejado de apuntar.
	Estilo.HACHA_TAJO: 0.12, Estilo.HENDEDURA: 0.17, Estilo.HACHAZO_BRUTAL: 0.22,
	Estilo.CARNICERIA: 0.04, Estilo.DESGARRO: 0.13,
	# Lo que se te suelta por dentro no viaja: nace sobre ti y hay que verlo subir.
	Estilo.SED_SANGRE: 0.20,
	# EL MARTILLO GRANDE: los adelantos mas largos del juego junto con el mandoble, porque es el arma
	# mas lenta que hay (velocidad 0.68). Las tres de suelo llevan ademas el tiempo de que la cabeza
	# LLEGUE abajo, que es de donde sale todo lo demas.
	Estilo.MARTILLO_GOLPE: 0.15, Estilo.GOLPE_SISMICO: 0.20, Estilo.ONDA_EXPANSIVA: 0.18,
	# El Rompecorazas es el rapido del arma: es un golpe seco y apuntado a la chapa, no una demolicion.
	Estilo.ROMPECORAZAS: 0.12,
	# El Martillo de guerra empata con el Tajo del verdugo: los dos se anuncian un turno entero
	# (carga_turnos) y encima tardan en bajar.
	Estilo.MARTILLO_GUERRA: 0.30, Estilo.MARTILLO_EN_ALTO: 0.24,
	# El Temblor va largo porque lo suyo es que NO PARA: el adelanto es el primer martillazo y el
	# resto pasa en la coleta, que es la mas larga del arma.
	Estilo.TEMBLOR_SUELO: 0.16,
	# EL BASTON. Sus dos golpes van CORTOS: es un palo, no pesa, y con los adelantos largos de las
	# armas grandes parecian solemnes -- justo lo contrario de lo que son.
	Estilo.BASTON_GOLPE: 0.06, Estilo.BASTONAZO: 0.09,
	# Lo arcano va LARGO, que es lo contrario: un signo hay que verlo trazarse. Y el velo tiene que
	# verse CAER, o no se entiende que te tapa.
	Estilo.SELLO_ARCANO: 0.24, Estilo.FOCO_ARCANO: 0.26, Estilo.VELO_UMBRIO: 0.28,
	Estilo.VIENTO_LIMPIO: 0.22,
	# LOS PUÑOS: el adelanto MAS CORTO del juego. No hay arma que llevar hasta alli, solo el brazo, y
	# eso es medio gesto -- un puñetazo que se ve venir no es un puñetazo.
	Estilo.PUNOS_GOLPE: 0.03,
	# LA EMBESTIDA se ve VENIR (es una carga: lo que la hace temible es el trecho que recorre), y las
	# tres que no pegan van largas porque hay que verlas montarse.
	Estilo.EMBESTIDA_ESCUDO: 0.16, Estilo.PROVOCACION_FX: 0.20,
	Estilo.GUARDIA_CARNE_FX: 0.24, Estilo.COBERTURA: 0.22,
	# LA VARITA. Nada de esto es un golpe, asi que su "vuelo" es lo que tarda en MONTARSE, y va largo.
	# La CHISPA es la unica que viaja de verdad -- de tu mano a la suya -- y por eso lleva el vuelo mas
	# largo de las tres: es un trayecto, no un adelanto.
	Estilo.PURIFICAR: 0.28, Estilo.CHISPA_VINCULADA: 0.32, Estilo.EGIDA_MENOR: 0.24,
	# LAS TRES DE LA PERSONALIDAD DEL ESCUDO, y las tres tardan lo que tardan por lo que SON:
	# la rodela es la mas corta de las posturas (es ligera, ese es su tema entero), la escolta viaja
	# a otro y el muro es lo mas lento del juego -- una torre plantandose no se hace deprisa.
	Estilo.POSTURA_RODELA: 0.14, Estilo.ESCOLTA_FX: 0.26, Estilo.MURO_GUARDIAN: 0.30,
}
