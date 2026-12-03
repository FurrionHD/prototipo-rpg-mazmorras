# ============================================================
#  combat_fx.gd  (class_name CombatFX)
#  TODO lo que se MUEVE y BRILLA en la pantalla de combate. Vive aparte de combat.gd por dos
#  razones: ese archivo ya pasa de 5800 lineas, y porque esto es una capa PASIVA -- no decide
#  nada de la pelea, solo pinta lo que le cuentan.
#
#  Hace cuatro cosas, y las cuatro cuelgan de las TARJETAS que crea _crear_bloque:
#
#   1. ESTADOS       particulas y tinte del recuadro segun lo que sufre cada uno (arde si esta
#                    quemado, centellea si esta pegajoso, borde dorado si esta potenciado).
#   2. BARRAS        la vida no salta: se desliza hasta su destino.
#   3. IMPACTOS      la tarjeta del atacante EMBISTE a la del objetivo, pum, y la otra tiembla.
#   4. NUMEROS       el daño flotando encima de quien lo ha comido.
#
#  DOS DECISIONES DE FONDO, las dos con motivo:
#
#  * NADA de Tween ni de await, todo se evalua en _process restando delta. Es el mismo motor que
#    ya lleva el combate (_pause_left) y, sobre todo, hace IMPOSIBLE el bug feo: con un await vivo,
#    la tecla P (_desatascar) puede forzar el estado del turno por debajo de la corrutina y dejarte
#    un turno duplicado o perdido. Una cola pasiva que solo pinta no puede romper el orden de turnos
#    ni queriendo.
#
#  * Los estados se leen del ARRAY DE CHIPS YA RESUELTO, nunca de c.has_status(). En multijugador
#    el que ESPEJA la pelea tiene maniquis con statuses vacio: lo unico que le llega son los chips
#    que resolvio el anfitrion (ver _chips_de en combat.gd). Leyendo de ahi, esto funciona igual en
#    las dos pantallas y sin mandar un solo byte de mas.
#
#  Todo nodo que cuelgue de aqui va en PROCESS_MODE_ALWAYS. En SOLITARIO el arbol del juego esta
#  PAUSADO durante el combate y en multijugador NO (ver game.gd, _modal_stack): sin eso, los
#  efectos funcionan con un compañero y se quedan congelados jugando solo.
# ============================================================

extends Node
class_name CombatFX

# El tinte de un recuadro ha cambiado. Se avisa por señal en vez de repintar el estilo aqui:
# quien sabe si esa tarjeta esta SELECCIONADA (borde blanco) o APAGADA (cadaver gris) es
# combat.gd, y el stylebox tiene que salir de un solo sitio o el borde de seleccion se perderia
# en cuanto te entrara un veneno.
signal tinte_cambiado(bloque: Dictionary)

# A esta tarjeta ya le ha caido el ULTIMO golpe que tenia pendiente, asi que ya se puede apagar
# (el gris del cadaver). Existe porque los muertos se rematan al final de la accion, o sea antes
# de que la animacion haya reproducido un solo golpe: sin esto el bicho se ponia gris y despues
# le llegaba volando el hechizo que lo mataba.
signal apagar_ahora(bloque: Dictionary)

# EL CUERPO EMPIEZA (y termina) SU GESTO. Lo escucha combat.gd, que es el dueño de los sprites:
# aqui solo se lleva el reloj. 'dir' es la direccion del sprite (0 = mirando a camara) y 'dur' lo
# que dura el gesto EN SEGUNDOS REALES, para que la animacion se ajuste a el y no al reves.
# 'mano': la del golpe que se avisa (0 derecha, 1 izquierda; -1 = no se sabe). Ver efectos._fx_golpe.
signal gesto_iniciado(bloque: Dictionary, dir: int, dur: float, anim: StringName, mano: int)
# La direccion de verdad (sin redondear a 8) del ultimo gesto de cada bloque: el que se gira a mirar a su victima en el
# mapa la lee al empezar el gesto (combat_figuras._on_gesto_iniciado). Va aparte de la señal para no cambiar su firma.
var _dir_gesto: Dictionary = {}

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/fx/fx_combate/. LO NUEVO VA EN SU TEMA, no aqui.
const _TEstadosFx = preload("res://scripts/fx/fx_combate/estados_fx.gd")
var estados_fx: _TEstadosFx = _TEstadosFx.new(self)   # iconos de estado y emisores
const _TBarrasFx = preload("res://scripts/fx/fx_combate/barras_fx.gd")
var barras_fx: _TBarrasFx = _TBarrasFx.new(self)   # barras
const _TSueloFx = preload("res://scripts/fx/fx_combate/suelo_fx.gd")
var suelo_fx: _TSueloFx = _TSueloFx.new(self)   # el suelo
const _TGestosFx = preload("res://scripts/fx/fx_combate/gestos_fx.gd")
var gestos_fx: _TGestosFx = _TGestosFx.new(self)   # gestos
const _TNumerosFx = preload("res://scripts/fx/fx_combate/numeros_fx.gd")
var numeros_fx: _TNumerosFx = _TNumerosFx.new(self)   # numeros de daño
# <<< FIN DE LOS TEMAS >>>


func dir_del_gesto(bloque: Dictionary) -> Vector2:
	return _dir_gesto.get(bloque, Vector2.ZERO)
signal gesto_terminado(bloque: Dictionary)

# LA OTRA MITAD DEL GOLPE: al que se lo comen tambien se le mueve el cuerpo. Va APARTE de los
# gestos, y no es un detalle de implementacion: un plan de gesto es por ATACANTE Y ACCION (uno
# decide adonde va y cuanto se hincha), mientras que esto es por VICTIMA Y GOLPE. Una racha del
# Frenesi es UN gesto de la rata y SEIS encajes del que los recibe.
#
# No cuesta ni un byte de red: el compañero llega al mismo encolar() por aplicar_impactos, asi que
# lo deriva de lo que ya recibe.
signal golpe_encajado(bloque: Dictionary, dur: float)

# EL GOLPE QUE ENTRA, entero (el evento de la cola: atacante, victima, estilo, tanda, critico, peso...).
# Sale con el encaje, solo si no lo esquiva y sin el filtro de golpes juntos. Lo escucha el combate del
# mapa para lo que va SOBRE EL CUERPO de verdad: la sangre del hacha (SangreMapa).
signal impacto_visto(ev: Dictionary)
# Y el que se ESQUIVA, en el mismo instante. Lo escucha el mapa para la esquiva En guardia del estoque
# (ev["guardia"]: el que esquivaba estaba en guardia).
signal esquiva_vista(ev: Dictionary)
# EN EL MAPA, los golpes con DIBUJO PROPIO (la daga, 24/09) no pintan el de la tarjeta: avisan, en el
# instante en que saldria su dibujo ('vuelo' antes del golpe, en tiempo de la pelea), y el combate del
# mapa lo pinta sobre el cuerpo de verdad (CombatTactico._on_dibujo_mapa -> DagaAire). Tambien los esquivados.
signal dibujo_en_mapa(ev: Dictionary, vuelo: float)
# El suelo pedido de la accion acaba de salir; su frente arranca dentro de 'espera' segundos de verdad.
# Lo oye el avance de la Danza de acero (SueloRoto.Tipo.DANZA) para ir al compas de sus golpes.
signal suelo_lanzado(tipo: int, espera: float)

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
		LUNA_MEDIA = 237, LUNA_MARCA = 238, LUNA_CAIDA = 239 }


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

# --- ritmo de un impacto -------------------------------------------------------------------
# Manda la ANIMACION: el turno dura lo que dura esto, no hay espera muerta detras. Un golpe
# suelto (0.55) sale mas rapido que el segundo fijo que habia antes; una racha se nota.
const T_IDA := 0.22          # la tarjeta se lanza hacia el objetivo
const T_PUM := 0.12          # el instante del impacto (flash + sacudida)
const T_VUELTA := 0.21       # y se vuelve a su sitio
const T_ENCADENADO := 0.20   # separacion entre impactos de una misma racha
const TOPE_RACHA := 0.75     # techo de lo que suman TODOS los extras de una racha
const TOPE_TOTAL := 1.40     # techo duro: ninguna accion puede comerse mas turno que esto

# LOS HECHIZOS VAN A SU AIRE. Una racha de magia no es una racha de espada: los impactos se
# encadenan MUCHO mas apretados (una tormenta es un chaparron, no veinte tajos) pero el conjunto
# puede durar mas, porque es el momentazo del mago. Tormenta son ~32 impactos -> ~1.9s.
# El melee no se entera de nada de esto: sigue con las constantes de arriba.
const TOPE_TOTAL_MAGIA := 2.00
const TOPE_RACHA_MAGIA := 1.30
const T_ENCADENADO_MAGIA := 0.075
const T_ARRANQUE_MAGIA := 0.22   # lo que tarda en llegar el efecto mas lento (el barrido)
const T_COLA_MAGIA := 0.25       # margen para que la ultima sacudida y salpicadura terminen

# Del 7º impacto en adelante ya no hay embestida (seria un temblor ilegible): solo numero y
# sacudida. Solo afecta al melee -- la magia no embiste nunca.
const MAX_IMPACTOS_ANIMADOS := 6
# A partir de aqui se descartan: son cosmeticos. 40 y no 24 porque Tormenta encola ~32 impactos
# (20 golpes, y los de RAYO ademas salpican a los adyacentes) y con el tope viejo los ultimos
# desaparecian EN SILENCIO: el daño se aplicaba igual, solo faltaba el dibujo.
const MAX_EVENTOS := 40

const DIST_EMBESTIDA := 26.0   # cuanto se desplaza la tarjeta que pega
const AMP_SACUDIDA := 7.0      # y cuanto tiembla la que la recibe
const T_SACUDIDA := 0.22
const T_FLASH := 0.06

# --- RITMO ------------------------------------------------------------------------------------
# EL RITMO BASE. Por debajo de 1.0 = todo mas despacio de lo que dicen las constantes de arriba.
# Las animaciones iban demasiado rapidas para verlas: un golpe se resolvia antes de que te diera
# tiempo a leer lo que habia pasado. No se toca cada constante (son quince y se descuadran entre
# ellas): se escala el DELTA en _process y ya.
const RITMO_BASE := 0.70

# Lo que multiplica al ritmo base. Lo pone combat.gd desde la velocidad elegida (x1 o x2), y en
# multijugador desde la del DUEÑO de la pelea. 1.0 = RITMO_BASE pelado.
#
# OJO: 'arrancar_cola' devuelve la duracion en segundos DE VERDAD (dividida por esto), porque ese
# numero es el que se convierte en la pausa del turno. Si devolviera la duracion sin escalar, a x2
# el turno esperaria el doble de lo que dura la animacion y a x1 se cortaria por la mitad.
# Se la pasa a la capa de dibujos en el mismo momento: los dos relojes tienen que ir igualados o el
# impacto deja de coincidir con el golpe.
var escala_tiempo: float = RITMO_BASE:
	set(v):
		escala_tiempo = maxf(v, 0.05)
		if _capa_fx != null and is_instance_valid(_capa_fx):
			_capa_fx.escala_tiempo = escala_tiempo

# La capa donde vuelan los numeros. La monta combat.gd por encima de todo (si colgaran de la
# tarjeta, el clip_contents de la zona de chips se los comeria).
#
# Al asignarla se crea DENTRO la capa de hechizos, por debajo de los numeros. Se hace aqui y no
# en _ready porque el orden de arranque manda: este nodo nace al principio de combat._ready (las
# tarjetas necesitan registrarse en el) y la capa de numeros no existe hasta _montar_columna.
var capa_numeros: Control = null:
	set(v):
		capa_numeros = v
		if v == null or _capa_fx != null:
			return
		_capa_fx = CapaHechizos.new()
		# Nace con el ritmo que ya este puesto: la capa se crea DESPUES de que combat.gd fije la
		# velocidad, asi que sin esto la primera pelea corria los dibujos a otro ritmo que las
		# tarjetas hasta el siguiente cambio.
		_capa_fx.escala_tiempo = escala_tiempo
		v.add_child(_capa_fx)
		# El PRIMERO de la capa: los rayos y las bolas van por DEBAJO de los numeros de daño, que
		# son lo que hay que poder leer pase lo que pase.
		v.move_child(_capa_fx, 0)

var _capa_fx: CapaHechizos = null

var _tarjetas: Array[Dictionary] = []   # las mismas Dictionary que maneja combat.gd
var _cola: Array[Dictionary] = []       # impactos de la accion en curso
var _t := 0.0                           # reloj de la racha
var _dur := 0.0                         # lo que dura la racha entera
var _activa := false
# LA TANDA de un impacto: los que comparten numero caen A LA VEZ (ver arrancar_cola). Un molinete
# a cuatro bichos son DOS tandas de cuatro golpes, no ocho golpes seguidos.
var _tanda_pedida := -1                 # la que ha fijado quien resuelve, o -1 si no ha dicho nada
var _tanda_auto := -1                   # la ultima estampada: sin peticion, cada golpe va a la suya
var _numeros: Array[Dictionary] = []    # los que estan volando ahora
# {actor -> figura} de los MUTANTES. Su carmesi late, asi que hay que repintarlo cada frame desde
# _aplicar; esta lista es lo unico que hace falta recordar. Lo da de alta combat._marcar_mutante.
var _mutantes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# EL NODO SOBRE EL QUE OCURRE TODO: de donde salen los golpes, adonde llegan, quien embiste, quien
# se sacude y donde nacen los numeros. Es la FIGURA del escenario, no la tarjeta: los porrazos se
# ven encima del enemigo, que es donde uno esta mirando, y no encima de su ficha.
#
# Sin fallback a "la tarjeta si no hay figura" a proposito. Un fallback deja dos caminos, uno de
# ellos casi nunca recorrido: al primer combatiente que se quedara sin figura, sus golpes se irian
# a la ficha y nadie se enteraria hasta verlo en la pantalla. Todos tienen figura (ver
# combat._crear_bloque), aunque de momento sea un placeholder.
func _visual(bloque: Dictionary) -> Control:
	if bloque.is_empty():
		return null
	var v: Control = bloque.get("actor")
	return v if v != null and is_instance_valid(v) else null


# ============================================================
#  EL CARMESI DEL MUTANTE
# ============================================================
# Lo da de alta combat._marcar_mutante al montar la figura de un mini-jefe, y lo repinta _aplicar en
# cada frame porque el color LATE (EnemyData.tinte_mutante). Aqui solo se lleva la lista.
#
# 'actor' es el nodo que maneja _aplicar; 'fig' es a quien se le pone el color (ver la nota de alli
# sobre por que no se tiñe el actor entero).
func marcar_mutante(fig: Control, si: bool = true) -> void:
	if fig == null or not is_instance_valid(fig):
		return
	var actor: Node = fig.get_parent()
	if actor == null:
		return
	if si:
		_mutantes[actor] = fig
	else:
		_mutantes.erase(actor)


func _latir_mutantes() -> void:
	if _mutantes.is_empty():
		return
	var col: Color = EnemyData.tinte_mutante()
	for actor in _mutantes.keys():
		var fig = _mutantes[actor]
		# La referencia se puede quedar colgando (un hueco reestrenado, la pelea que se cierra): se
		# limpia sola en cuanto se nota, sin que nadie tenga que acordarse de darla de baja.
		if fig == null or not is_instance_valid(fig):
			_mutantes.erase(actor)
			continue
		(fig as CanvasItem).modulate = col


# ============================================================
#  TARJETAS
# ============================================================

# Da de alta una tarjeta recien creada y le cuelga su capa de efectos. Se llama desde los TRES
# sitios que crean bloques (_setup_ui, _anadir_bloque_aliado y _meter_enemigo).
#
# La capa es el ULTIMO hijo del panel a proposito: los hermanos se dibujan en orden, asi que
# las particulas caen POR ENCIMA del nombre y de las barras. Y va en IGNORE para no robarle a
# la tarjeta el clic de seleccion, que es del panel.
func registrar(bloque: Dictionary) -> void:
	if bloque.is_empty() or bloque.has("fx_capa"):
		return
	var panel: Control = bloque.get("panel")
	if panel == null or not is_instance_valid(panel):
		return
	# La PELICULA va primero (debajo): es una capa sobre la tarjeta, y las particulas caen encima.
	var pelicula := CapaEstado.new()
	panel.add_child(pelicula)
	bloque["fx_pelicula"] = pelicula

	var capa := Control.new()
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_child(capa)
	bloque["fx_capa"] = capa
	bloque["fx_emisores"] = {}
	bloque["fx_firma"] = ""
	bloque["tinte"] = Color.WHITE
	if not _tarjetas.has(bloque):
		_tarjetas.append(bloque)


# ============================================================
#  IMPACTOS
# ============================================================

# A QUE TANDA pertenece el proximo golpe que se encole. Lo dice quien resuelve la accion, con el
# indice del golpe que ya tiene a mano: un molinete de dos golpes a cuatro bichos llama con 0 para
# los cuatro primeros y con 1 para los cuatro siguientes, y esos cuatro caen A LA VEZ.
#
# Solo vale para UN encolar: en cuanto se estampa, se olvida. Asi lo que NO pase por aqui (un
# basico, los rebotes encadenados de un rayo) sigue yendo golpe a golpe como siempre, que es como
# tiene que verse: un rebote es justamente una cosa DESPUES de otra.
func tanda(n: int) -> void:
	_tanda_pedida = maxi(0, n)


# EL SUELO QUE SE ROMPE (martillo en el mapa). Se pide ANTES de encolar los golpes de la accion y sale
# al arrancar la cola, en el instante del martillazo (ver arrancar_cola). 'padre' = la arena, que esta
# en coordenadas de mundo.
var _suelo: Dictionary = {}


# Apunta UN golpe. No lo reproduce todavia: la accion puede tener 8 y hasta que no estan todos
# no se sabe cuanto tiene que durar la racha (ver arrancar_cola).
#
# 'peso' = QUE FRACCION del golpe principal se lleva este objetivo (1.0 el principal, 0.5 un
# adyacente de Brasa, 0.55 un rebote de Rayo). Manda el tamaño del temblor y del efecto: si el
# del medio come 100 y los de los lados 50, los de los lados tiemblan la mitad. Se pasa la
# FRACCION y no el daño a proposito -- el daño ya lleva dentro el critico y las resistencias, y
# entonces un objetivo que RESISTE el fuego temblaria menos que uno que no, justo al reves.
#
# 'solo_dibujo' = esto NO es un golpe, es UN ADORNO. Sale el efecto y nada mas: ni numero, ni
# temblor, ni barra. Es como se pintan las cosas que no pegan -- el aura de un buff, las gotas del
# Brote del Rey al desprenderse-- sin tener que inventarles un daño de cero, que sacaba un "0"
# flotando y una sacudida por un golpe que no existe.
#
# 'sfx' = la clave del sonido PROPIO de la habilidad ("" = ninguna, y entonces suena el generico de
# su estilo). Ver Sonido.golpe y el disparo en _process.
# 'retraso_suelo' = el golpe viene con el SUELO QUE SE ROMPE (ver pedir_suelo): segundos desde que el
# martillo toca el suelo hasta que la rotura alcanza a esta victima. -1 = golpe normal.
func encolar(b_atacante: Dictionary, b_victima: Dictionary, dmg: float, crit: bool,
		evadido: bool, color_elem: Color, estilo: int = Estilo.MELEE, peso: float = 1.0,
		solo_dibujo: bool = false, sfx: String = "", elem: int = 0, escudo: int = -1,
		gesto: int = -1, anim: StringName = &"", semilla: int = 0,
		mult_elem: float = 1.0, retraso_suelo: float = -1.0, mano: int = -1) -> void:
	if b_victima.is_empty() or _cola.size() >= MAX_EVENTOS:
		_tanda_pedida = -1
		return
	# La tanda que hayan pedido, o una nueva para este golpe solo. Nunca hacia atras: si alguien
	# mezcla golpes con tanda y sin ella, los de despues no pueden caer ANTES.
	var t_ev: int = _tanda_auto + 1 if _tanda_pedida < 0 else maxi(_tanda_pedida, 0)
	_tanda_auto = maxi(_tanda_auto, t_ev)
	_tanda_pedida = -1
	_cola.append({
		"ba": b_atacante, "bv": b_victima, "dmg": dmg, "crit": crit,
		"evadido": evadido, "color": color_elem, "t": 0.0, "lanzado": false,
		# CUANTO ha multiplicado la debilidad/resistencia elemental del que lo encaja. Va al numero
		# que vuela (ver _soltar_numero_de). 1.0 = neutro, que es lo que llega DEL ESPEJO: no viaja
		# por red a proposito -- el paquete de impactos ya manda el daño final, y el marcador es una
		# ayuda de lectura, no una cuenta. Si algun dia hace falta, se deriva en el espejo igual que
		# el color.
		"mult_elem": mult_elem,
		"estilo": estilo, "peso": clampf(peso, 0.2, 1.5), "fx_lanzado": false,
		"tanda": t_ev, "solo_dibujo": solo_dibujo,
		"sfx": sfx, "sfx_lanzado": false,
		# LA SEMILLA DEL SONIDO. Una clave puede tener varias versiones y cada disparo lleva ademas
		# su pizca de tono; las dos cosas salen de AQUI y no de un randf en Sonido, porque si no
		# cada maquina sortearia lo suyo y el mismo mandoble sonaria distinto en cada pantalla. La
		# tira el anfitrion, viaja en el paquete de impactos y el espejo la reproduce tal cual.
		# 0 = no viene de red, que la sortee Sonido.
		"semilla": semilla,
		# EL ELEMENTO, aparte del color. El color solo dice de que tono va; el elemento dice COMO SE
		# COMPORTA: el rayo centellea y se quiebra, el fuego ondea y suelta chispas, el agua gotea.
		# Pintar los tres del mismo modo y cambiarles el tinte no cuela -- no parecian ni fuego ni
		# agua ni rayo, parecian el mismo tajo de tres colores.
		"elem": elem,
		# QUE ESCUDO lleva el que pega (ShieldData.Tamano, -1 = ninguno). Lo miran los gestos que
		# dibujan una chapa: el escudazo, la Provocacion, la Cobertura... Sin esto los tres escudos
		# del juego salian con la misma silueta, cuando el tamaño es justo lo que los diferencia.
		"escudo": escudo,
		# QUE HACE EL CUERPO del que pega (AbilityData.Gesto; -1 = AUTO, lo de siempre). Lo lee
		# _marcar_gestos al arrancar la cola, que es cuando ya se sabe a quienes alcanza la accion
		# entera y se puede decidir adonde va el bicho.
		"gesto": gesto,
		# QUE ANIMACION pide (vacio = su gesto de atacar de siempre). Ver AbilityData.fx_anim. Las del
		# JUGADOR en el mapa salen de su estilo (ANIM_CUERPO_MAPA): asi el espejo, que recibe el estilo en
		# el paquete de impactos, pone al cuerpo la misma sin que viaje nada mas.
		"anim": anim if anim != &"" else (&"lanzar" if is_same(b_atacante, _lanza_bloque) else _anim_mapa(estilo)),
		# EL SUELO QUE SE ROMPE: el golpe llega cuando la rotura alcanza a esta victima (ver
		# arrancar_cola), y su dibujo de siempre no sale -- el dibujo ES el suelo.
		"retraso_suelo": retraso_suelo,
		# CON QUE MANO pega este golpe (efectos._fx_golpe): el muñeco la usa en vez de alternar a ciegas.
		"mano": mano,
	})
	# LA VIDA NO PUEDE BAJAR ANTES QUE EL GOLPE. Se apunta AQUI, en el mismo instante en que el
	# golpe se resuelve, y no al arrancar la cola: entre una cosa y otra combat.gd llama a
	# _update_hp varias veces y desde sitios distintos segun la accion, asi que hacerlo al final
	# dependia de en que orden cayeran las llamadas. Aqui no hay orden que valga.
	#
	# Lo apuntado se le DEVUELVE a la barra: mientras quede pendiente, su destino es "la vida
	# final MAS lo que aun no se ha visto caer", o sea justo donde estaba antes de la accion.
	# Cada impacto le descuenta lo suyo al aterrizar (ver _descontar).
	if not evadido and dmg > 0.0:
		b_victima["hp_pend"] = float(b_victima.get("hp_pend", 0.0)) + dmg
		barras_fx._recalcular_meta(b_victima, "hp")
	# UNA CURA viaja como un golpe con daño NEGATIVO (asi pasa por la red sin tocar el paquete). Mismo
	# principio al reves: la barra no sube hasta que la cura aterriza, y entonces sube DESPACIO, lo que
	# dura la espiral (ver _mover_barras y 'hp_vel_subida').
	elif dmg < 0.0:
		b_victima["hp_cura_pend"] = float(b_victima.get("hp_cura_pend", 0.0)) - dmg
		barras_fx._recalcular_meta(b_victima, "hp")


# LANZAR UN HECHIZO (27/09): mientras se resuelve un conjuro, los golpes de su lanzador llevan el gesto 'lanzar'
# (el muñeco lo hace floritura de varita o conjuro de baston: MunecoJugador._con_su_guardia_base). Los hechizos
# pegan con estilos de todo tipo (hasta MELEE), asi que no sale del estilo: lo marca quien resuelve
# (combat_magia) y al espejo le llega en el paquete de impactos (CombatEspejo.MARCA_LANZA). Se suelta al
# arrancar la cola.
var _lanza_bloque = null

func lanza_hechizo(bloque: Dictionary) -> void:
	if rect_en_mapa.is_valid() and not bloque.is_empty():
		_lanza_bloque = bloque


# LA ANIMACION DEL CUERPO de un estilo en el mapa. Las puñaladas de DESAPARECER son un DAGA_CORTE como el
# basico, pero llegan con la bomba de humo (el suelo pedido es HUMO): su gesto empieza tirandola.
func _anim_mapa(estilo: int) -> StringName:
	if estilo == Estilo.DAGA_CORTE and not _suelo.is_empty() \
			and int(_suelo.get("tipo", -1)) == SueloRoto.Tipo.HUMO:
		return &"lanzar_humo"
	return StringName(ANIM_CUERPO_MAPA.get(estilo, ""))


# Cierra la racha y la echa a andar. Devuelve LO QUE VA A DURAR: ese numero es el que se convierte
# en la duracion del turno (ver _pausa_lectura en combat.gd). 0.0 = no habia nada que animar, y
# entonces manda quien llama (un turno aturdido se queda su pausa corta de lectura).
# ¿Hay una racha a medias? Y lo que le queda, en segundos de verdad. Lo pregunta el espejo de multi antes de arrancar
# la siguiente: arrancar encima reiniciaba el reloj y volvia a lanzar lo que ya habia salido (o lo cortaba).
func ocupada() -> bool:
	return _activa and _t < _dur

func restante_real() -> float:
	return maxf(0.0, (_dur - _t) / maxf(escala_tiempo, 0.05)) if ocupada() else 0.0


func arrancar_cola() -> float:
	# El gesto de lanzar ya va apuntado en cada golpe (encolar): la marca no pasa a la accion siguiente.
	_lanza_bloque = null
	if _cola.is_empty():
		# El martillo al suelo sin pillar a nadie: la rotura sale igual (es lo que se ve del golpe), y el
		# turno dura lo que tarda en abrirse.
		if not _suelo.is_empty():
			suelo_fx._lanzar_suelo(0.0)
			return SueloRoto.T_SALIR
		return 0.0
	var n: int = _cola.size()
	# ¿Es una racha de MAGIA? Se deduce de la propia cola en vez de recibirlo por parametro, y eso
	# importa: a esta funcion la llama TAMBIEN el espejo de multijugador (aplicar_impactos), asi
	# que dedurciendolo aqui las dos pantallas sacan la misma duracion sin sincronizar nada.
	var magia: bool = false
	for ev in _cola:
		var est_ev: int = int(ev.get("estilo", Estilo.MELEE))
		# EN EL MAPA los golpes de arma con cuerpo propio (ANIM_CUERPO_MAPA) no son magia: con el reparto de
		# la magia sus golpes caian a 0,075 s y ni la estela ni el muñeco (dos vueltas, dos barridos)
		# podian ir con ellos.
		if est_ev != Estilo.MELEE and not (rect_en_mapa.is_valid() and ANIM_CUERPO_MAPA.has(est_ev)):
			magia = true
			break
	# (Lo que le queda por bajar a cada barra ya se apunto al ENCOLAR cada golpe, no aqui: ver
	# encolar. Hacerlo en este punto dependia de si combat.gd llamaba a _update_hp antes o
	# despues, y eso cambia segun la accion.)
	var t_enc: float = T_ENCADENADO_MAGIA if magia else T_ENCADENADO
	var arranque: float = T_ARRANQUE_MAGIA if magia else T_IDA
	# EL TIEMPO SE REPARTE ENTRE TANDAS, NO ENTRE IMPACTOS. Un golpe de area es UN golpe aunque
	# alcance a cuatro: los cuatro tienen que caer en el mismo instante. Escalonando por indice de
	# evento, un molinete de 2 golpes a 4 bichos salian 8 instantes distintos y se leia como ocho
	# golpecitos en fila en vez de dos barridos. De paso el turno dura lo que dura DE VERDAD (dos
	# tandas), que es bastante menos.
	var orden: Dictionary = {}   # numero de tanda -> su posicion (0, 1, 2...)
	for ev in _cola:
		var tv: int = int(ev.get("tanda", 0))
		if not orden.has(tv):
			orden[tv] = orden.size()
	var n_tandas: int = maxi(1, orden.size())
	# Los extras TOPAN: 32 impactos de una tormenta no pueden durar cinco segundos. Lo que hacen
	# es encadenarse mas apretados dentro de la misma ventana.
	var extra: float = minf(t_enc * float(n_tandas - 1), TOPE_RACHA_MAGIA if magia else TOPE_RACHA)
	var paso: float = extra / maxf(1.0, float(n_tandas - 1))
	# EN EL MAPA, LOS GESTOS QUE SE REPITEN POR GOLPE necesitan que cada golpe les deje llegar a tocar: si
	# el siguiente aviso llega antes, la animacion se reinicia a medias y se ve UNA estocada donde hay dos
	# (25/09, las Fintas: su finta clava a 0,34 s y los golpes iban a 0,20). Aqui no manda el tope.
	if rect_en_mapa.is_valid() and n_tandas > 1:
		var minimo: float = 0.0
		for ev in _cola:
			var a_ev: String = String(ev.get("anim", ""))
			if a_ev in ANIM_REPITE_MAPA:
				# Lo que cuenta es lo que tarda en tocar la que SIGUE (la finta sigue a pinchazos).
				var a_sig_ev: String = String(ANIM_SIGUIENTE_MAPA.get(a_ev, a_ev))
				minimo = maxf(minimo, float(IMPACTO_ANIM_MAPA.get(a_sig_ev, 0.0)) + T_RESPIRO_REPITE)
		# (26/11) UNA ACCION CON DOS GESTOS (el Avance cubierto: rodelazo y estocada): el golpe que trae OTRA animacion
		# tambien tiene que dejarla tocar, o el daño sale antes de que llegue la hoja.
		var a_prim: Dictionary = {}   # bloque que pega -> la animacion de su primer golpe
		for ev in _cola:
			var a_ev2: String = String(ev.get("anim", ""))
			if a_ev2 == "":
				continue
			if not a_prim.has(ev["ba"]):
				a_prim[ev["ba"]] = a_ev2
			elif a_ev2 != String(a_prim[ev["ba"]]):
				minimo = maxf(minimo, float(IMPACTO_ANIM_MAPA.get(a_ev2, 0.0)) + T_RESPIRO_REPITE)
		if minimo > paso:
			paso = minimo
			extra = paso * float(n_tandas - 1)
	# (21/11) LAS MAGIAS MAS DESPACIO (MagiaAire/MagiaMayor.LENTO): sus golpes de despues (los tirones de la Voragine, el agua
	# del Shock, la luz del Eclipse) se separan en la misma proporcion que su dibujo, o caerian antes que el tiron que los pinta.
	paso *= suelo_fx._lento_del_suelo()
	for i in n:
		var pos: int = int(orden[int(_cola[i].get("tanda", 0))])
		_cola[i]["t"] = arranque + paso * float(pos)
		_cola[i]["pos_tanda"] = pos
		_cola[i]["lanzado"] = false
		_cola[i]["fx_lanzado"] = false
		_cola[i]["sfx_lanzado"] = false
	gestos_fx._marcar_efectos_de_grupo()
	# LOS GESTOS DEL CUERPO, aqui y no antes: es el primer punto en el que la cola esta COMPLETA, o
	# sea en el que se sabe a quienes alcanza la accion entera. Un salto que tiene que caer sobre
	# cuatro necesita saberlo para elegir adonde va y cuanto se infla.
	gestos_fx._marcar_gestos()
	_embisten.clear()
	# Los encajes del turno anterior no cuentan: _t vuelve a cero aqui abajo, asi que una marca vieja
	# de 0,9 s contra un _t nuevo de 0,05 daria un hueco NEGATIVO y se tragaria el primer golpe.
	_ult_encaje.clear()
	# EL SITIO QUE PIDE EL GESTO. Se retrasan TODOS los impactos por igual, asi que los tiempos
	# relativos entre tandas quedan intactos; y va DESPUES del bucle de arriba a proposito, porque
	# tocar los 't' antes descuadraria pos_tanda y el reparto de sin_dibujo.
	var desfase: float = maxf(gestos_fx._adelanto_de_gestos() - arranque, 0.0)
	if rect_en_mapa.is_valid():
		for ev in _cola:
			var est_v: int = int(ev.get("estilo", Estilo.MELEE))
			if est_v in VUELO_ESPERA:
				desfase = maxf(desfase, float(T_VUELO.get(est_v, 0.0)) - float(ev["t"]))
	if desfase > 0.0:
		desfase = minf(desfase, TOPE_GESTO)
		for i in n:
			_cola[i]["t"] = float(_cola[i]["t"]) + desfase
		for p in _gestos:
			p["t_ini"] = float(p["t_ini"]) + desfase
			p["t_imp"] = float(p["t_imp"]) + desfase
			p["t_fin"] = float(p["t_fin"]) + desfase
	for p in _gestos:
		p["t_ini"] = maxf(float(p["t_ini"]), 0.0)
	_t = 0.0
	if magia:
		_dur = minf(arranque + T_PUM + extra + T_COLA_MAGIA, TOPE_TOTAL_MAGIA)
	else:
		_dur = minf(arranque + T_PUM + extra + T_VUELTA, TOPE_TOTAL)
	# EL TOPE DE ARRIBA ES PARA LA CADENA DE IMPACTOS, no para el gesto. Existe para que 32 golpes
	# de una tormenta no duren cinco segundos, y por eso se aplica ANTES de sumar nada del cuerpo:
	# si el gesto entrara en el recorte, el Rey Slime saltaria, el turno se cortaria a los 2 s y el
	# ATB reanudaria con el bicho todavia en el aire.
	_dur += desfase
	_dur = maxf(_dur, gestos_fx._cola_de_gestos() + T_PUM)
	# EL SUELO QUE SE ROMPE: el martillo toca el suelo en el instante de su golpe (el de la tanda, sin
	# retraso), la rotura sale de ahi, y a cada victima le llega su golpe cuando la alcanza. El SONIDO
	# se queda en el instante del martillazo. Lo que cuenta aqui es tiempo de ANIMACION (escala_tiempo);
	# SueloRoto va en segundos de verdad, asi que se convierte en las dos direcciones.
	var t_golpe: float = -1.0
	for ev in _cola:
		var rs: float = float(ev.get("retraso_suelo", -1.0))
		if rs < 0.0:
			continue
		if t_golpe < 0.0:
			t_golpe = float(ev["t"])
		ev["t_sfx"] = float(ev["t"])
		# (21/11, prueba_magias_lentas) EN QUE RELOJ VA el retraso: lo que dibujan las clases *Aire (magias, armas, enemigos)
		# corre al RITMO DE LA PELEA (BarridoAire.ritmo = escala_tiempo), asi que su retraso ya es tiempo de animacion; solo
		# el SueloRoto propio (las grietas del martillo...) va en segundos de verdad. Antes se convertian todos: el golpe de una
		# magia salia con su dibujo al 70 % del camino (a x2, tarde).
		ev["t"] = float(ev["t"]) + (rs if SueloRoto.al_ritmo_de_pelea(int(_suelo.get("tipo", -1))) else rs * escala_tiempo)
		_dur = maxf(_dur, float(ev["t"]) + T_PUM + T_VUELTA)
	# LA BOMBA DE DESAPARECER: su gesto se planto en el instante del humo, pero las puñaladas llegan
	# despues (el retraso de arriba). Sus avisos siguen a las de verdad, TODAS (la primera tambien: la
	# del arranque fue la bomba), y el gesto no se cierra hasta la ultima.
	for p in _gestos:
		if String(p.get("anim", "")) != "lanzar_humo":
			continue
		var nuevos: Array[float] = []
		for ev in _cola:
			if ev["ba"] == p["bloque"] and not bool(ev.get("solo_dibujo", false)):
				nuevos.append(float(ev["t"]))
		nuevos.sort()
		if not nuevos.is_empty():
			p["golpes"] = nuevos
			p["sig"] = 0
			p["tras_suelo"] = true
			p["t_fin"] = maxf(float(p["t_fin"]), nuevos[nuevos.size() - 1] + T_ANIM_COLA)
			_dur = maxf(_dur, float(p["t_fin"]) + T_PUM)
	if not _suelo.is_empty():
		suelo_fx._lanzar_suelo(maxf(t_golpe, 0.0) / maxf(escala_tiempo, 0.01))
	# La accion se ha cerrado: la numeracion de tandas empieza de cero en la siguiente.
	_tanda_auto = -1
	_tanda_pedida = -1
	_activa = true
	# En SEGUNDOS DE VERDAD: _dur esta en tiempo de animacion y _process avanza a escala_tiempo.
	return _dur / maxf(escala_tiempo, 0.01)


# ============================================================
#  LOS GESTOS DEL CUERPO
# ------------------------------------------------------------
# Que hace el bicho al atacar: quedarse, dar un paso, ir hasta la victima, saltarle encima. Lo pide
# la habilidad (AbilityData.Gesto) y llega en cada impacto.
#
# SE CALCULA UN PLAN POR ATACANTE Y ACCION, no uno por impacto, y ese es el punto entero de que esto
# viva aparte de la cola. Con reparto_por_golpe hay seis impactos con seis victimas distintas: la
# regla de la embestida de siempre -que se queda con el desplazamiento MAS LARGO- haria dar tumbos
# al bicho de una punta a otra de la fila. Un plan por accion decide UNA vez adonde va.
var _gestos: Array[Dictionary] = []
# Tope de lo que un gesto puede alargar el turno. Es el cinturon: un plan mal calculado no puede
# dejar la pelea colgada esperando a un bicho.
const TOPE_GESTO := 1.20
# LOS DIBUJOS LARGOS A LOS QUE EL GOLPE ESPERA ENTEROS (20/11, la Caida de la luna): el turno se retrasa lo que haga falta para
# que su T_VUELO quepa antes del golpe. Sin esto, un vuelo mas largo que el arranque (0,22) salia a la vez que el turno y el
# golpe caia antes de que llegara la luna. Solo los de la lista: a los demas les vale el arranque de siempre.
const VUELO_ESPERA := [Estilo.LUNA_CAIDA]
# EL GESTO DE ATACAR de toda la vida: cuanto antes del golpe arranca (el brazo que se echa atras)
# y cuanto tarda en recogerse despues del ultimo.
# LA ANIMACION DEL CUERPO de las habilidades del jugador en el combate del MAPA (24/09), por su estilo.
# Las que no estan, el golpe de siempre de su arma. Los nombres son los de PoseJugador.ANIMS.
const ANIM_CUERPO_MAPA := {
	Estilo.TAJO_DEVASTADOR: "tajo_2m", Estilo.TAJO_VERDUGO: "tajo_2m", Estilo.MARTILLO_GUERRA: "tajo_2m",
	Estilo.MOLINETE: "molinete", Estilo.SEGAR: "barrido_2m", Estilo.GRITO_GUERRA: "grito",
	Estilo.TEMBLOR_SUELO: "clavar",
	# El Caparazon del escarabajo (29/09): no pega, y cerrarse es todo lo que hace (un buff sobre si mismo no tiene
	# gesto de atacar: sin esto se quedaba quieto mientras le salia el reflejo).
	Estilo.INSECTO_CAPARAZON: "caparazon",
	# Los golpes de siempre del martillo y el mandoble, con nombre para que se sepa cuando tocan (abajo).
	Estilo.MANDOBLE_TAJO: "golpe_2m", Estilo.MARTILLO_GOLPE: "golpe_2m", Estilo.GOLPE_SISMICO: "golpe_2m",
	Estilo.ONDA_EXPANSIVA: "golpe_2m", Estilo.ROMPECORAZAS: "golpe_2m",
	# El HACHA GRANDE (24/09). Sin estar aqui sus golpes contaban como magia (a 0,075 s) y la Carniceria no
	# iba con sus tres barridos. La Sed de sangre no pega: su gesto sale del adorno sobre ti (fx_sobre_mi).
	Estilo.HACHA_TAJO: "golpe_2m", Estilo.HENDEDURA: "hendedura_2m", Estilo.HACHAZO_BRUTAL: "hachazo_2m",
	Estilo.CARNICERIA: "carniceria_2m", Estilo.DESGARRO: "gancho_2m", Estilo.SED_SANGRE: "mirada",
	# LA DAGA (24/09). El tajo se REPITE en cada golpe (CombatTactico.gesto_en_mapa): la Rafaga da uno por
	# puñalada. Las puñaladas de Desaparecer empiezan tirando la bomba (ver encolar: 'lanzar_humo').
	Estilo.DAGA_CORTE: "tajo_daga", Estilo.DAGA_RAFAGA: "tajo_daga", Estilo.PUNALADA: "punalada_daga",
	Estilo.IMBUIR_FILO: "afilar_veneno",
	# EL ESTOQUE (24/09). El fondo para el basico, el Paso ligero, la Punzada y el contraataque; la finta y
	# el pinchazo de la Danza se REPITEN en cada golpe (CombatTactico._REPITE_POR_GOLPE). En guardia no pega:
	# su gesto sale de su adorno sobre ti.
	Estilo.ESTOQUE_PUNZADA: "estocada_estoque", Estilo.PASO_LIGERO: "estocada_estoque",
	Estilo.PUNZADA_NERVIO: "estocada_estoque", Estilo.ESTOCADA_PENETRANTE: "estocada_honda",
	Estilo.FINTAS: "finta_estoque", Estilo.DANZA_ACERO: "pinchazo_estoque",
	Estilo.EN_GUARDIA: "ponerse_en_guardia",
	# LA ESPADA CORTA (25/09). Todas se REPITEN en cada golpe (con dos espadas, alternando de mano); el tajo
	# sigue con el reves (ANIM_SIGUIENTE_MAPA). Sin estar aqui sus golpes contaban como magia (a 0,075 s).
	Estilo.ESPADA_TAJO: "tajo_espada", Estilo.SENALAR_HUECO: "tajo_espada", Estilo.DOBLE_TAJO: "tajo_espada",
	Estilo.TAJO_QUEBRANTADOR: "barrido_espada", Estilo.CORTE_TENDONES: "tajo_bajo_espada",
	Estilo.CAMBIO_RITMO: "tajo_paso_espada",
	# LA ESPADA LARGA (25/09): PROVISIONALES hasta sus animaciones (paso 3), para que sus golpes no cuenten
	# como magia. El escudazo, la defensa (sube el escudo; ademas te deja en guardia).
	Estilo.ESPADA_LARGA_TAJO: "tajo_larga", Estilo.TAJO_PESADO: "pesado_larga",
	Estilo.TAJO_DESARMANTE: "desarme_larga", Estilo.GUARDIA_ROTA: "rota_larga",
	Estilo.ESTOCADA_MARCIAL: "estocada_larga", Estilo.VOTO_GUARDIA: "voto_larga", Estilo.VOZ_MANDO: "voz_larga",
	# Las de ESCUDO (PoseLarga), con cualquier arma de una mano.
	Estilo.ESCUDAZO: "golpe_escudo", Estilo.EMBESTIDA_ESCUDO: "embestida_escudo",
	Estilo.PROVOCACION_FX: "provoca_escudo", Estilo.COBERTURA: "amparo_escudo", Estilo.MURO_GUARDIAN: "amparo_escudo",
	Estilo.POSTURA_RODELA: "rodela_escudo", Estilo.GUARDIA_CARNE_FX: "carne_escudo", Estilo.ESCOLTA_FX: "escolta_escudo",
	# El Defender de cualquier arma: 'defensa' lo cambia el muñeco por la de su combinacion.
	Estilo.DEFENSA: "defensa",
	# LA MAZA PEQUEÑA (26/09). El mazazo, el Rompepiernas y el Culatazo se REPITEN en cada golpe (con dos mazas,
	# alternando de mano); el Demoledor con dos, UN gesto de las dos manos. El Aplastamiento sigue con el escudazo.
	Estilo.MAZA_GOLPE: "mazazo_maza", Estilo.ROMPEPIERNAS: "rompe_maza", Estilo.CULATAZO: "culatazo_maza",
	Estilo.GOLPE_DEMOLEDOR: "demoledor_maza", Estilo.APLASTAMIENTO: "aplasta_maza",
	Estilo.GRITO_ALIENTO: "aliento_maza", Estilo.MURO_ALIADOS: "muro_maza",
	# EL BASTON (26/09): PROVISIONALES hasta sus animaciones (paso 3), para que sus golpes no cuenten como magia.
	Estilo.BASTON_GOLPE: "golpe_baston", Estilo.BASTONAZO: "bastonazo_baston", Estilo.SELLO_ARCANO: "sello_baston",
	Estilo.VIENTO_LIMPIO: "viento_baston", Estilo.VELO_UMBRIO: "velo_baston",
	# El Foco: con baston, plantarlo; con la varita, la floritura (lo cambia el muñeco: _con_su_guardia_base).
	Estilo.FOCO_ARCANO: "foco_baston",
	# EL ARCO Y LA BALLESTA (03/10): el basico. Las habilidades, con las suyas (paso siguiente).
	Estilo.FLECHA: "disparo_arco", Estilo.VIROTE: "disparo_ballesta", Estilo.VIROTE_PASA: "disparo_ballesta",
	Estilo.FLECHA_CARGADA: "suelta_arco", Estilo.TENSA_ARCO: "tensar_arco", Estilo.FLECHA_PERFORA: "perfora_arco",
	Estilo.FLECHA_CLAVA: "clava_arco", Estilo.FLECHA_LLUVIA: "lluvia_arco", Estilo.FLECHA_SALTO: "salto_arco",
	Estilo.VIROTE_PESADO: "pesado_ballesta", Estilo.VIROTE_PERNO: "perno_ballesta", Estilo.VIROTE_CLAVO: "clavo_ballesta",
	Estilo.ANDANADA: "andanada_ballesta", Estilo.RECARGA_FX: "recarga_ballesta",
	# LA VARITA (26/09): sus habilidades, la floritura (una generica para todo, lo dijo el).
	Estilo.PURIFICAR: "floritura", Estilo.CHISPA_VINCULADA: "floritura", Estilo.EGIDA_MENOR: "floritura",
}
# CUANDO TOCA EL ARMA en cada una, en segundos desde que empieza la animacion (sale de sus claves y su fps
# en PoseJugador: el fotograma del impacto / fps). EN EL MAPA el gesto arranca eso antes del golpe, y
# como la cola se retrasa lo que haga falta para darle tiempo (_adelanto_de_gestos), el suelo que se
# rompe, los numeros y el daño llegan cuando el arma llega -- no antes (lo pregunto el jefe el 24/09:
# "el golpe sismico es cuando el martillo ya ha golpeado, no?"). Retocar una animacion = retocar esto.
const IMPACTO_ANIM_MAPA := {
	# La rata y el rey rata (29/09): la sacudida del Frenesi muerde a 0,4x5/20; el cabezazo de la Dentellada a 0,5x7/13.
	"frenesi": 0.10, "dentellada": 0.27,
	# El jabali (29/09): el Pisoton estampa la pezuña a 0,571x7/12.
	"pisoton": 0.33,
	# El escarabajo (29/09): ya es BOLA cuando suelta la Embestida rodante (su pose de carga), asi que rueda desde el
	# primer marco, a la vez que sale el rastro y que la pelea lo mueve por la linea. El Caparazon se aplasta del todo
	# a 0,571x7/9.
	"rodar": 0.0, "caparazon": 0.44,
	# Sus mutantes (04/11): el Pulso da el golpe seco a 0,33x6/14 y el Picado toca a 0,6x8/14; la Embestida imantada y la
	# Pasada ya vienen lanzadas desde el primer marco, como la bola.
	"pulso": 0.14, "picado": 0.34, "embestir": 0.0, "pasada": 0.0,
	# El ciempies (29/09): cada sacudida de la Oleada pica a 0,5x5/18.
	"oleada": 0.14,
	# Sus mutantes (05/11): el basico en U muerde a 0,31x7/14, la Pinza cierra a 0,5x6/14 y el Derrumbe cae a 0,29x6/12.
	"basico_u": 0.155, "pinza": 0.21, "derrumbe": 0.145,
	# La segadora (29/09): las dos guadañas caen a 0,5x7/13.
	"guadanas": 0.27,
	# y el Ensarte, que ya esta dentro a 3/13 (despues de sus tres marcos clavada).
	"ensarte": 0.23,
	# El miconido (30/09): el sombrero revienta a 0,571x7/12; el brazo se lanza a 0,286x7/12 = 0,17 y el latigo
	# tarda 0,2 en llegar.
	"esporas": 0.33, "micelio": 0.37,
	# El chupasimas: planta la ventosa a 0,286x7/11 (el Adherirse, que ademas salta); cada tiron del Drenaje, a su
	# escalon (se repite por golpe: ANIM_REPITE_MAPA no, el Drenaje es una sola anim que bombea).
	"adherirse": 0.18,
	# La polilla: el batido grande de la Nube suelta el polvo a 0,571x7/10.
	"nube": 0.4,
	# La acorazada (30/09): la primera garra del Zarpazo toca a 4/20; la Carga arremete desde el primer marco (como la
	# bola del escarabajo: la pelea la lleva por la linea y el pisoton cae a 5/12, con las losas).
	"zarpazo": 0.2, "arremeter": 0.0,
	# El acechador (30/09): la Yugular muerde a 0,74x13/16 (se agazapa 0,2 s y vuela lo que dura el salto, 0,4); cada
	# desgarro de la Dentellada a 0,36x11/18.
	"yugular": 0.6, "desgarrar": 0.22,
	# El golem (30/09): sube los brazos y los deja caer; con su 'embestida' (8 marcos) el puño toca en el 6.
	"golem_golpe": 0.5,
	# (03/10, en 3D) su basico es un puño ('basico') y la Machaca, los dos ('golem_machaca'): los dos tocan en el 6.
	"golem_machaca": 0.5,
	# La gargola (30/09): el Picado cae desde el vuelo de su carga ('picar', 8 marcos) y las garras tocan en el 6.
	"picar": 0.5,
	# El coloso (01/10): su manotazo ('basico', 8 marcos) y el Pisoton ('sismico') tocan en el 6.
	"coloso_golpe": 0.5, "sismico": 0.5,
	# El Minotauro (01/10, rehecho en 3D): el hachazo ('basico', 8 marcos a 10 fps) clava el hacha en el 6.
	"mino_hachazo": 0.5,
	# y el barrido ('mino_barrido', 8 marcos a 10 fps) pasa por delante en el 5 (la habilidad minotauro_barrido). Con 0,3
	# y no 0,4: la media luna del Hachazo brutal arranca EN el golpe y tarda en llegar al frente; asi el hacha del sprite
	# y el filo pasan por delante juntos (02/10, visto en la hoja).
	"mino_barrido": 0.3,
	# y la cornada ('mino_cornada', 8 marcos a 12 fps) engancha con los cuernos en el 3, al acabar el desliz.
	"mino_cornada": 0.17,
	# y el pisoton ('mino_pisoton', 8 marcos a 12 fps) cae en el 5.
	"mino_pisoton": 0.33,
	# y el bramido ('mino_bramido', 8 marcos a 8 fps) brama en el 4.
	"mino_bramido": 0.375,
	# LA REVISION DE SINCRONIA (30/09, tools/ver_sincro, lo pidio el usuario tras el golem): los basicos que tocan mas
	# tarde que a mitad de su animacion (con el adelanto de siempre, 0,16, el efecto salia un marco o dos antes que el
	# golpe). El nombre dice en que marco toca: el 5 de 8, el 6 de 8, el 4 de 6. Lo usan por EnemyData.anim_basico.
	"golpe_5_8": 0.23, "golpe_6_8": 0.40, "golpe_4_6": 0.25,
	# Y las habilidades que tambien tocaban tarde: la cornada del jabali (sube la cabeza en el 5) y el enrosque del
	# ciempies (se cierra en el 5). (Los SALTOS -el Picado del chillon- no: el golpe llega con el cuerpo que salta, y
	# con fx_anim puesto la pelea dejaria de moverlo.)
	"cornada": 0.23, "enrosque": 0.23,
	# Los mutantes del profundo (07/10): el arrecife suelta las Esquirlas al dar el respingo (0,58 de 10 marcos a 12 fps);
	# la escarcha sopla el Aliento al vaciarse (0,5) y suelta los Carambanos al caer del bote (0,62).
	"sacudir": 0.48, "soplar": 0.42, "carambanos": 0.52,
	# Los mutantes del Rey Slime (07/10): el tirano alza la corona del Decreto (0,40 de 12 marcos a 10 fps); el
	# destronado suelta las Esquirlas con el respingo (0,58 de 10 marcos a 12 fps).
	"decreto": 0.48, "esquirlas": 0.48,
	# EL ARCO Y LA BALLESTA (03/10): el golpe llega cuando suelta MAS lo que vuela (CombatFX.vuelo del estilo): el
	# arco suelta en el 8 de 12 a 18 fps (0,44) y la flecha tarda 0,20; la ballesta dispara en el 4 (0,22) + 0,15.
	"disparo_arco": 0.64, "disparo_ballesta": 0.37,
	# Las habilidades: las del arco con la receta del basico sueltan igual (0,72 de 12 a 18 fps = 0,44, + vuelo); la
	# Lluvia (tres tiros en una), la primera suelta en 0,24 x 17 / 22 = 0,19 + 0,25; desde tenso, en el marco 1 de 8 a 16 fps (0,06) + 0,22; tensar, a los 0,5
	# (el adorno de tensar sale cuando ya tira de la cuerda). La ballesta dispara en 0,3 x 13 / 18 = 0,22 (+ vuelo);
	# la Andanada en 0,45 x 7 / 22 = 0,14 + 0,15; la Recarga rapida engancha la cuerda a los 0,4.
	"perfora_arco": 0.64, "clava_arco": 0.64, "salto_arco": 0.64, "lluvia_arco": 0.44, "suelta_arco": 0.28,
	"tensar_arco": 0.5, "pesado_ballesta": 0.38, "perno_ballesta": 0.37, "clavo_ballesta": 0.37,
	"andanada_ballesta": 0.29, "recarga_ballesta": 0.4,
	"golpe_2m": 0.55, "tajo_2m": 0.40, "clavar": 0.46, "barrido_2m": 0.16, "molinete": 0.20,
	"grito": 0.20,
	# El hacha: su clave del golpe / fps (hendedura 0,66x12/18; hachazo 0,45x12/18 = arranca el barrido;
	# carniceria 0,3x16/20 = acaba el primero; gancho 0,5x12/18 = engancha; mirada 0,3x12/12 = encorvado).
	"hendedura_2m": 0.44, "hachazo_2m": 0.30, "carniceria_2m": 0.24, "gancho_2m": 0.33, "mirada": 0.30,
	# La daga: tajo 0,45x6/24; estocada 0,5x8/22; bomba en el suelo 0,62x11/16; veneno 0,3x9/12.
	"tajo_daga": 0.11, "tajo_daga_izq": 0.11, "tajo_daga_solo": 0.11, "punalada_daga": 0.18,
	"punalada_daga_izq": 0.18, "lanzar_humo": 0.43, "afilar_veneno": 0.22,
	# El estoque: fondo 0,5x10/22; honda 0,55x12/20; finta 0,62x12/22; pinchazo 0,45x7/24; saludo 0,4x8/12.
	"estocada_estoque": 0.23, "estocada_honda": 0.33, "finta_estoque": 0.34, "pinchazo_estoque": 0.13,
	"ponerse_en_guardia": 0.27, "defensa": 0.1,
	# La espada corta: tajo y reves 0,42x8/24 (a 0,14: el Doble tajo encadena sus barridos a 0,2 s, no
	# subirlo de 0,14); barrido y tajo bajo 0,45x10/20; tajo a la carrera 0,45x7/24.
	"tajo_espada": 0.14, "reves_espada": 0.14, "barrido_espada": 0.225, "tajo_bajo_espada": 0.225,
	"tajo_paso_espada": 0.13,
	# La espada larga y las de escudo (PoseLarga): clave del golpe x marcos / fps.
	"tajo_larga": 0.14, "rota_larga": 0.14, "pesado_larga": 0.31, "desarme_larga": 0.225, "estocada_larga": 0.2,
	"voto_larga": 0.17, "voz_larga": 0.23, "golpe_escudo": 0.16, "embestida_escudo": 0.3, "provoca_escudo": 0.15,
	"amparo_escudo": 0.2, "rodela_escudo": 0.2, "carne_escudo": 0.23, "escolta_escudo": 0.17,
	# La maza (26/09): mazazo 0,45x8/24; rompe 0,45x10/20; culatazo 0,45x7/24; demoledor 0,55x10/18; aplasta
	# 0,42x8/24 (como la Guardia rota: el escudazo va 0,2 detras); aliento 0,3x8/12; muro 0,45x8/16.
	"mazazo_maza": 0.15, "rompe_maza": 0.225, "culatazo_maza": 0.13, "demoledor_maza": 0.31, "aplasta_maza": 0.14,
	"aliento_maza": 0.2, "muro_maza": 0.225,
	# El baston (26/09): golpe 0,45x8/20; bastonazo 0,45x10/20 (arranca el barrido); sello 0,25x12/16 (empieza a
	# trazar: el suelo se cierra T_CIERRA despues, con el palo clavado); viento 0,5x10/16; foco 0,45x10/12; velo
	# 0,3x10/12. La floritura de la varita: suelta la punta en 0,72x12/16.
	"golpe_baston": 0.18, "bastonazo_baston": 0.225, "sello_baston": 0.19, "viento_baston": 0.31,
	"foco_baston": 0.375, "velo_baston": 0.25, "floritura": 0.54,
	# LANZAR UN HECHIZO: la floritura suelta la punta y el conjuro del baston apunta el orbe en 0,72x12/16.
	"lanzar": 0.54, "conjuro_baston": 0.54,
}
# Tras el primer golpe, con que animacion sigue cada gesto (para adelantar el aviso de los siguientes lo
# que tarda ESA en tocar): la bomba de Desaparecer sigue a puñaladas.
# Y las FINTAS (25/09, idea suya): el amago solo en la primera; las demas, estocadas rapidas.
const ANIM_SIGUIENTE_MAPA := {"lanzar_humo": "tajo_daga_solo", "finta_estoque": "pinchazo_estoque",
	"tajo_espada": "reves_espada",
	# La Guardia rota: el tajo y, en su segundo golpe, el escudazo (25/09: "que se vea cada golpe").
	"rota_larga": "golpe_escudo",
	# El Aplastamiento (26/09): el mazazo y, en su segundo golpe, el escudazo.
	"aplasta_maza": "golpe_escudo",   # la espada: tajo y, de vuelta, el reves
	# El Frenesi de la rata (29/09): salta, y cada mordisco de despues es una sacudida.
	"salto_rata": "frenesi",
	# El Ramazo del trent (29/09): barre y, en el segundo golpe, vuelve.
	"barrido_raiz": "barrido_vuelta"}
# Las que el cuerpo REPITE en cada golpe (las mismas que CombatTactico._REPITE_POR_GOLPE): entre golpe y
# golpe se les deja lo que tardan en tocar mas este respiro (ver arrancar_cola).
const ANIM_REPITE_MAPA := ["tajo_daga", "punalada_daga", "finta_estoque", "pinchazo_estoque", "rota_larga",
	"estocada_honda", "estocada_estoque",
	"tajo_espada", "reves_espada", "barrido_espada", "tajo_bajo_espada", "tajo_paso_espada",
	"mazazo_maza", "rompe_maza", "culatazo_maza", "aplasta_maza",
	# La Andanada (03/10): un disparo por virote (uno a cada uno de los tres primeros).
	"andanada_ballesta"]
const T_RESPIRO_REPITE := 0.06
const T_ANIM_COLA := 0.18


# LAS EMBESTIDAS DE LA ACCION (10/10): [bloque, segundos REALES que tarda en cruzar su linea]. Las apunta CombatTactico al
# pedir el desliz (Desliz.EMBISTE, aqui y en el espejo al leerlo) y su gesto dura hasta que llega: el desliz arranca
# en el golpe y el turno no se cierra con el bicho a medio camino. Se gastan al montar los gestos.
var _embisten: Array = []

func alargar_embestida(bloque: Dictionary, dur_real: float) -> void:
	if not bloque.is_empty():
		_embisten.append([bloque, dur_real])


# Lo que tarda en cruzar la embestida de 'bloque' (en tiempo de animacion), o -1 si no embiste.
func _embestida_de(bloque) -> float:
	for x in _embisten:
		if is_same(x[0], bloque):
			return float(x[1]) * maxf(escala_tiempo, 0.01)
	return -1.0

# Cuando encajo cada victima por ultima vez, para el hueco de arriba. La clave es el Control y no el
# bloque: un Dictionary de GDScript se hashea por CONTENIDO, asi que un bloque al que le cambie un
# campo (y le cambian todo el rato) seria una clave distinta cada frame.
var _ult_encaje: Dictionary = {}


# UN SOLO EFECTO POR TANDA para los estilos que son UNA COSA GRANDE, no un proyectil por cabeza.
#
# LA REGLA, que vale para todos: si un ataque es de area, el efecto no se REPITE, se hace MAS
# GRANDE hasta cubrir a los que alcanza. Repetirlo convierte una cosa enorme en varias pequeñas.
#   BARRIDO    una ola es UN frente que pasa por delante de varios; repetida salian olitas en fila.
#   SPLAT      un bicho que salta encima es UN cuerpo; repetido caian bolas sueltas sobre cada uno.
#   VORTICE    un remolino que se traga a tres es UNO ancho, no tres remolinos pequeños.
#   EXPLOSION  la bola revienta UNA vez y la onda alcanza a los lados; repetida son tres petardos.
#   ARRASTRE   el bicho embiste UNA vez llevandose la llama por delante. Repetido salia una llama
#              por cabeza, o sea "un proyectil a cada uno", que es justo lo contrario de la
#              Combustion: el slime se pone al rojo y ARRASA de lado a lado, en grande.
#
# De cada tanda se queda UNA como portadora del dibujo y a las demas se les apaga (siguen dando su
# numero, su temblor y su parte de barra: lo unico que pierden es repetir el efecto). La portadora
# recibe el ANCHO de todo lo alcanzado -del borde izquierdo del primero al derecho del ultimo- y el
# CENTRO, asi que el efecto se adapta solo a 2, 3 o 4 objetivos sin que nadie le pase el numero.
#   CHILLIDO   un grito es UNA onda que se abre y coge a todo el que pilla. Repetido serian tres
#              gritos a la vez, que ademas es justo lo que NO es: el Rey chilla una sola vez.
#
# Los MORDISCOS no entran aqui A PROPOSITO. El Frenesi y la Dentellada real reparten golpe a golpe
# (cada impacto es una dentellada entera sobre quien le toque, no la salpicadura de una comun), asi
# que fundirlos en uno se cargaria justo lo que hay que leer: cuantas veces te han mordido y a quien.
#   PISOTON    una onda por el suelo alcanza a varios y es UNA. Repetida serian tres pisotones
#              simultaneos, que ademas es imposible: el bicho tiene dos patas.
#   RODADA     una bola que rueda y arrolla a tres es UNA bola que pasa por encima de los tres, no
#              tres bolas. Igual que el ARRASTRE, y por el mismo motivo.
#   CARGA      lo mismo: el bicho embiste UNA vez y arrolla lo que pilla por el camino. Repetida
#              salian tres embestidas simultaneas, cada una con sus lineas de velocidad apuntando a
#              una victima distinta, y se leia como tres bichos cargando a la vez.
# La OLEADA DE PATAS no entra: reparte golpe a golpe, asi que cada impacto es su propia tanda de
# patas sobre quien le toque -- lo mismo que los mordiscos.


# LOS QUE SON CUERPO A CUERPO. Manda dos cosas a la vez, y por eso esta en UNA lista y no repartido
# en dos condiciones: estos EMBISTEN (la tarjeta del que pega se lanza contra la del que lo recibe)
# y estos NO encienden la tarjeta al canalizar (no sale nada de tu mano: vas tu).
#
# El MELEE de siempre y el ARRASTRE (un melee que se lleva una llama por delante) entran aqui igual
# que los de los bichos. Era una cadena de diez `estilo == ...` encadenados con `or`, duplicada al
# derecho en la embestida y al reves en la canalizacion: cada familia nueva habia que acordarse de
# tocar las dos, y olvidar la segunda dejaba al bicho embistiendo Y encendido como un mago.
const _CUERPO_A_CUERPO := [Estilo.MELEE, Estilo.ARRASTRE, Estilo.MORDISCO, Estilo.COLMILLAZO,
	Estilo.YUGULAR, Estilo.ZARPAZO, Estilo.PLACAJE, Estilo.CORNADA, Estilo.CARGA,
	Estilo.PISOTON, Estilo.GOLPETAZO, Estilo.PONZONA, Estilo.ENROSQUE, Estilo.PATAS,
	Estilo.RODADA, Estilo.LATIGAZO,
	Estilo.VENTOSA, Estilo.DRENAR,
	Estilo.GUADANA, Estilo.ENSARTE,
	# Los del jugador van aqui por lo mismo que los mordiscos: para dar un tajo hay que LLEGAR, y es
	# la embestida la que lleva el arma al sitio. El IMBUIR_FILO no, que es sobre uno mismo.
	Estilo.DAGA_CORTE, Estilo.DAGA_RAFAGA, Estilo.PUNALADA,
	# El estoque tiene MAS alcance, pero sigue habiendo que llegar: embiste igual. El EN_GUARDIA no,
	# que es una postura y va sobre uno mismo.
	Estilo.ESTOQUE_PUNZADA, Estilo.ESTOCADA_PENETRANTE, Estilo.FINTAS, Estilo.PASO_LIGERO,
	Estilo.PUNZADA_NERVIO, Estilo.DANZA_ACERO,
	Estilo.ESPADA_TAJO, Estilo.TAJO_QUEBRANTADOR, Estilo.DOBLE_TAJO, Estilo.CAMBIO_RITMO,
	Estilo.SENALAR_HUECO, Estilo.CORTE_TENDONES,
	Estilo.ESPADA_LARGA_TAJO, Estilo.TAJO_PESADO, Estilo.TAJO_DESARMANTE, Estilo.GUARDIA_ROTA,
	Estilo.ESTOCADA_MARCIAL, Estilo.ESCUDAZO,
	Estilo.MANDOBLE_TAJO, Estilo.TAJO_DEVASTADOR, Estilo.MOLINETE, Estilo.TAJO_VERDUGO,
	Estilo.SEGAR,
	# La maza es de una mano y de alcance corto: para dar un mazazo hay que llegar mas que con
	# ninguna. Los dos gritos NO -- esos se los echas a los tuyos desde donde estas.
	Estilo.MAZA_GOLPE, Estilo.GOLPE_DEMOLEDOR, Estilo.ROMPEPIERNAS, Estilo.APLASTAMIENTO,
	Estilo.CULATAZO,
	# El hacha es a dos manos y de alcance corto: hay que echarse encima. La Sed de sangre NO -- eso
	# es lo que te pasa a TI, y va sobre tu tarjeta.
	Estilo.HACHA_TAJO, Estilo.HENDEDURA, Estilo.HACHAZO_BRUTAL, Estilo.CARNICERIA,
	Estilo.DESGARRO,
	# El martillo tambien hay que llevarlo hasta alli, incluidas las que pegan al suelo: el suelo que
	# revientas es el de DEBAJO del bicho.
	Estilo.MARTILLO_GOLPE, Estilo.GOLPE_SISMICO, Estilo.ONDA_EXPANSIVA, Estilo.ROMPECORAZAS,
	Estilo.MARTILLO_GUERRA, Estilo.TEMBLOR_SUELO,
	# Los dos golpes del baston: para dar un palo tambien hay que llegar. Lo arcano NO embiste -- un
	# mago no se lanza contra nadie, y ese contraste es medio kit del arma.
	Estilo.BASTON_GOLPE, Estilo.BASTONAZO,
	# Los puños son lo mas corto de alcance que hay, y la Embestida es literalmente ir hacia el.
	Estilo.PUNOS_GOLPE, Estilo.EMBESTIDA_ESCUDO]
# NOTA: la CARGA esta en _ESTILOS_DE_GRUPO y aun asi embiste. No es contradictorio: embestir es del
# ATACANTE (su tarjeta se lanza) y agruparse es del DIBUJO (uno solo para todo lo alcanzado).


# LOS QUE SE PINTAN SOBRE UNO MISMO. El bicho se echa la cosa ENCIMA (un aura, una coraza, un muro):
# atacante y victima son el mismo y el dibujo va en SU tarjeta, no en la de enfrente. Los demas
# estilos de una habilidad SIN DAÑO se pintan sobre los objetivos (ver combat.gd._fx_adorno).
const SOBRE_SI_MISMO := [Estilo.AURA, Estilo.CAPARAZON, Estilo.MURALLA, Estilo.ESCUDO,
	Estilo.RECARGA_FX, Estilo.TENSA_ARCO,
	Estilo.IMBUIR_FILO, Estilo.EN_GUARDIA, Estilo.VOTO_GUARDIA, Estilo.ACERO_EN_ALTO,
	Estilo.DESVANECER, Estilo.SED_SANGRE, Estilo.MARTILLO_EN_ALTO,
	Estilo.FOCO_ARCANO, Estilo.VELO_UMBRIO,
	Estilo.PROVOCACION_FX, Estilo.GUARDIA_CARNE_FX,
	# LA POSTURA DE RODELA es tuya, como el resto de posturas de aqui arriba.
	# EL MURO NO ESTA: va sobre el PROTEGIDO (decision del usuario del 15/09/2026). Estuvo aqui,
	# pintado sobre quien lo lanza, para que no se leyera como que el protegido se tapaba solo; el
	# usuario lo quiere al reves: que el escudo aparezca encima de a quien estas defendiendo.
	Estilo.POSTURA_RODELA,
	# EL CAPARAZON del escarabajo en el mapa (29/09): el reflejo va sobre el que se cierra.
	Estilo.INSECTO_CAPARAZON]
const _ESTILOS_DE_GRUPO := [Estilo.BARRIDO, Estilo.OLA_IGNEA, Estilo.SPLAT, Estilo.VORTICE, Estilo.EXPLOSION,
	Estilo.ARRASTRE, Estilo.CHILLIDO, Estilo.PISOTON, Estilo.RAICES, Estilo.RODADA,
	Estilo.CARGA,
	# Los del mandoble que alcanzan a varios: un molinete es UN giro que coge a tres, no tres
	# molinetes pequeños; y lo mismo el barrido bajo de Segar y la onda del Grito.
	Estilo.MOLINETE, Estilo.SEGAR, Estilo.GRITO_GUERRA,
	# Las tres del martillo que sacuden el SUELO. Un terremoto es UNO y coge a los que coge: pintar
	# uno por bicho serian tres temblores pequeños al lado, que es justo lo contrario.
	Estilo.GOLPE_SISMICO, Estilo.ONDA_EXPANSIVA, Estilo.TEMBLOR_SUELO,
	# LA NUBE DE ESPORAS, por lo mismo: es UNA nube que cubre a los que cubre. Pintada por victima
	# saldrian tres nubecitas pequeñas una al lado de otra, que es justo lo contrario de lo que dice
	# la habilidad de la polilla ("no hay donde apartarse"). El MICELIO no va aqui: es un latigazo a
	# uno, y cada uno se lleva el suyo.
	Estilo.NUBE_ESPORAS]


# La tanda del ULTIMO golpe encolado, o -1 si no hay ninguno. La pregunta combat.gd justo despues
# de encolar, para contarle al espejo cuando empieza una tanda nueva sin tener que llevar la
# cuenta por su lado (y arriesgarse a que las dos cuentas se separen).
func ultima_tanda() -> int:
	return int(_cola[-1].get("tanda", 0)) if not _cola.is_empty() else -1


func ocupado() -> bool:
	return _activa


# Deja todo como estaba, YA. La llama _desatascar (tecla P) y el final de la pelea. Como la cola
# no decide turnos, cortarla no puede perder ni duplicar ninguno: se descarta lo que quedaba de
# animacion y punto.
func cancelar() -> void:
	_cola.clear()
	_suelo = {}
	gestos_fx._cerrar_gestos()   # lo mismo que al terminar de forma normal: nadie se queda a medio ataque
	_activa = false
	_t = 0.0
	_dur = 0.0
	_tanda_auto = -1
	_tanda_pedida = -1
	for b in _tarjetas:
		_reposo(b)
	for n in _numeros:
		numeros_fx._soltar_numero(n)
	_numeros.clear()
	# Y los rayos y bolas que estuvieran en el aire, o se quedan pintados para siempre.
	if _capa_fx != null and is_instance_valid(_capa_fx):
		_capa_fx.limpiar()
	barras_fx._saldar_barras()   # los golpes que no se llegaron a ver ya han pasado: la vida, a la real
	barras_fx._snap_barras()


func diagnostico() -> String:
	return "fx: %d impactos en cola (%.2fs de %.2fs), %d numeros, %d tarjetas" % [
		_cola.size(), _t, _dur, _numeros.size(), _tarjetas.size()]


func _reposo(bloque: Dictionary) -> void:
	var v: Control = _visual(bloque)
	if v == null:
		return
	v.position = Vector2.ZERO
	v.scale = Vector2.ONE
	v.rotation = 0.0
	# EL ORDEN DE DIBUJO tambien vuelve a cero. Lo sube el que VIAJA, para pasar por delante de la
	# fila de enfrente; si se quedara puesto al cortar una animacion (tecla P, fin de pelea), ese
	# bicho se quedaria pintado por encima de la interfaz para el resto de la partida.
	v.z_index = 0
	# modulate y NO self_modulate: ver la nota de _aplicar.
	v.modulate = Color.WHITE


func _process(delta: float) -> void:
	# TODO el combate corre a esta escala: las embestidas, los dibujos, las barras y los numeros.
	# Escalando el DELTA en un solo sitio no hay que tocar ni una de las constantes de tiempo, y no
	# se puede quedar una parte a otro ritmo (que es lo que pasaria ajustandolas una a una).
	var dt: float = delta * escala_tiempo
	barras_fx._mover_barras(dt)
	numeros_fx._mover_numeros(dt)
	# EL CARMESI DEL MUTANTE, ARRIBA DEL TODO. Va con las barras y los numeros -- lo que corre SIEMPRE
	# -- y no ahi abajo con _aplicar, que solo se ejecuta mientras hay una racha de animacion en
	# curso. Puesto dentro de _aplicar el mutante solo latia mientras alguien pegaba, y en reposo (que
	# es cuando te lo quedas mirando para decidir si peleas) se veia como un bicho corriente.
	_latir_mutantes()
	if not _activa:
		return
	_t += dt

	# Lo que le toca a cada figura ESTE frame. Se acumula en un diccionario y se aplica al final:
	# un mismo atacante puede tener varios impactos solapados y hay que quedarse con uno, no
	# sumarlos (se iria a tomar viento).
	#
	# OJO CON LA CLAVE: estos diccionarios los teclea ESTE bucle y los lee _aplicar. Son las dos
	# mitades de lo mismo, asi que el nodo tiene que salir del mismo sitio (_visual) en las dos. Si
	# una se cambiara sin la otra, los get() de _aplicar fallarian y el movimiento, el destello y
	# el punch DESAPARECERIAN ENTEROS sin dar un solo error.
	var mov: Dictionary = {}      # figura -> Vector2
	var flash: Dictionary = {}    # figura -> float 0..1
	var punch: Dictionary = {}    # figura -> float 0..1
	var aura: Dictionary = {}     # figura -> [Color, float 0..1]: el brillo del que CANALIZA
	var esc: Dictionary = {}      # figura -> Vector2: lo que la infla su gesto
	var zorden: Dictionary = {}   # figura -> int: por delante de quien se dibuja

	# LOS GESTOS PRIMERO, antes de la cola: quien tiene plan propio no pasa por la embestida de
	# siempre (la salta con _gesto_manda), asi que lo que escriba aqui es lo unico que le mueve.
	gestos_fx._aplicar_gestos(mov, esc, zorden)

	for i in _cola.size():
		var ev: Dictionary = _cola[i]
		var t_imp: float = ev["t"]
		var estilo: int = int(ev.get("estilo", Estilo.MELEE))
		var peso: float = float(ev.get("peso", 1.0))
		var pa: Control = _visual(ev["ba"])
		var pv: Control = _visual(ev["bv"])
		if pv == null or not is_instance_valid(pv):
			continue

		# EL DIBUJO sale ANTES que el golpe, lo que tarde en volar, para que llegue justo a tiempo.
		# OJO con el `vuelo > 0.0`: es lo que hace que el MELEE no pinte nada, o sea que un estilo
		# SIN entrada en T_VUELO (o con un 0.0) queda mudo para siempre y sin dar ningun error. Si
		# añades un estilo, dale vuelo aunque su efecto no viaje. Ver la nota en T_VUELO.
		var vuelo: float = float(T_VUELO.get(estilo, 0.0))
		if not ev["fx_lanzado"] and vuelo > 0.0 and _t >= t_imp - vuelo:
			ev["fx_lanzado"] = true
			# 'sin_dibujo' lo pone _marcar_efectos_de_grupo: de una tanda de ola o de splat solo se
			# dibuja UNO (son una cosa grande, no un proyectil por cabeza). Los demas siguen con su
			# numero y su temblor.
			# Y los del SUELO QUE SE ROMPE no pintan su efecto de siempre: su dibujo es la rotura.
			# (La Sed de sangre en el mapa tampoco: su dibujo es la mirada de HachaAire; el adorno solo trae
			# el gesto del cuerpo.)
			if rect_en_mapa.is_valid() and estilo in DIBUJO_MAPA:
				dibujo_en_mapa.emit(ev, vuelo)
			elif (estilo >= Estilo.PASIVA_LLAMADA and estilo <= Estilo.AVISO_INMUNE) or estilo == Estilo.AVISO_REACCION 					or estilo == Estilo.PROFUNDO_ANEMONA or estilo == Estilo.PROFUNDO_HELADA \
					or estilo == Estilo.REY_DECRETO or estilo == Estilo.REY_TRIBUTO:
				pass   # las pasivas y los avisos (PasivaAire), y los del profundo (ProfundoAire), solo se pintan en el mapa
			elif _capa_fx != null and not bool(ev.get("sin_dibujo", false)) \
					and float(ev.get("retraso_suelo", -1.0)) < 0.0 \
					and not (rect_en_mapa.is_valid() and estilo == Estilo.SED_SANGRE):
				# El portador cubre TODO lo alcanzado: va al centro del grupo y con el ancho de
				# todos. Lo demas apunta a su tarjeta y lleva el ancho de una.
				var destino: Vector2 = _punto(ev["bv"])
				var ancho: float = _ancho_tarjeta(ev["bv"])
				if ev.has("ancho_grupo"):
					destino.x = float(ev["centro_grupo"])
					ancho = float(ev["ancho_grupo"])
				# EL ELEMENTO Y EL INDICE DE GOLPE, que estaban AQUI Y NO SE PASABAN. Los dos ultimos
				# argumentos tienen valor por defecto, asi que la llamada corta compilaba y funcionaba
				# -- solo que con elem 0 y golpe 0 SIEMPRE. Sin dar un error, eso apagaba dos cosas
				# enteras en la partida de verdad:
				#
				#   - el COMPORTAMIENTO del elemento (el rayo que se quiebra, el fuego que ondea, el
				#     agua que gotea): todo salia como si no hubiera elemento, solo con el tinte.
				#   - y TODOS los gestos multi-golpe pintaban su primer golpe una y otra vez. El Doble
				#     tajo no cerraba nunca la cruz, la Carniceria daba tres veces el mismo hachazo en
				#     el mismo sitio, el Molinete repetia barrido, y el mazazo y el escudazo del
				#     Aplastamiento volvian a caer uno encima del otro.
				#
				# En el VISOR se veian bien porque alli el indice se pasa a mano, que es justo la
				# trampa que ya estaba apuntada para los colores: una tira de contactos no prueba el
				# camino de verdad.
				#
				# 'tanda' ES el indice del golpe: _tanda_auto vuelve a -1 al cerrar cada accion (ver
				# arrancar_cola) y _resolver_golpe_hab llama a _fx_tanda(i) con el indice antes de
				# cada uno.
				_capa_fx.alta(estilo, _punto(ev["ba"]), destino, ev["color"], peso, vuelo, ancho,
					int(ev.get("elem", 0)), int(ev.get("tanda", 0)), int(ev.get("escudo", -1)))

		# EL SONIDO, en el mismo frame que el dibujo. Tiene su propio guardian y NO copia el `if` de
		# arriba, por tres motivos:
		#
		#   - SIN el `vuelo > 0.0`. Esa condicion es justo la que deja al MELEE sin dibujo, y un
		#     puñetazo si tiene que sonar. Con vuelo 0 se queda en `_t >= t_imp`, o sea el instante
		#     del impacto, que es cuando suena un golpe que no viaja.
		#   - SI respeta 'sin_dibujo': de una marea que coge a cuatro suena UNA, igual que se dibuja
		#     una sola (ver _marcar_efectos_de_grupo).
		#   - Va ANTES del 'continue' de aqui abajo, porque los adornos -el Bramido, el Alarido, la
		#     Ignicion, los caparazones- son precisamente los que mas piden sonido.
		# (Con el suelo que se rompe, suena en el MARTILLAZO -- t_sfx -- y no cuando la rotura llega.)
		if not ev["sfx_lanzado"] and _t >= float(ev.get("t_sfx", t_imp)) - vuelo:
			ev["sfx_lanzado"] = true
			if not bool(ev.get("sin_dibujo", false)):
				# El ELEMENTO va tambien: Sonido le monta encima su capa (el chisporroteo del
				# fuego, el chapoteo del agua). Es el mismo dato que el dibujo usa mas arriba.
				Sonido.golpe(String(ev.get("sfx", "")), estilo, peso, bool(ev["crit"]),
					int(ev.get("elem", 0)), int(ev.get("semilla", 0)))

		# UN ADORNO no impacta: se ha pintado y ya. Ni numero, ni barra, ni sacudida (el 'continue'
		# se salta tambien la embestida y el temblor de mas abajo). Ver 'solo_dibujo' en encolar.
		if bool(ev.get("solo_dibujo", false)):
			continue

		# EL IMPACTO: se dispara una vez, justo al cruzar su instante.
		if not ev["lanzado"] and _t >= t_imp:
			ev["lanzado"] = true
			# EL ENCAJE VA ANTES DE _descontar, y el orden importa: es este mismo golpe el que puede
			# matarlo. Con la muerte disparandose despues, la prioridad la resuelve sola (la muerte
			# pisa al encaje); al reves, el bicho moriria y DESPUES sacudiria la cabeza.
			if float(ev["dmg"]) < 0.0:
				# LA CURA ATERRIZA: sale su «+N», se suelta la barra y sube lo que dura la espiral.
				numeros_fx._soltar_numero_de(ev)
				barras_fx._aterrizar_cura(ev["bv"], -float(ev["dmg"]))
				continue
			gestos_fx._encajar(ev)
			numeros_fx._soltar_numero_de(ev)
			# Y ESTE golpe le quita SU parte a la barra, justo ahora: lo que baja la vida es
			# exactamente el numero que acaba de salir volando.
			barras_fx._descontar(ev["bv"], float(ev["dmg"]) if not bool(ev["evadido"]) else 0.0)

		# EMBESTIDA del atacante. SOLO EN MELEE: un mago no se lanza contra el bicho para tirarle
		# una bola de fuego, se queda donde esta y lo que viaja es el conjuro. De la 7ª TANDA en
		# adelante tampoco se mueve nadie: con esa densidad el movimiento se lee como ruido.
		#
		# Cuenta la TANDA y no el indice del evento: si no, un molinete a cuatro bichos gastaba el
		# cupo con el primer barrido y el atacante se quedaba plantado en el segundo.
		# Quien EMBISTE sale de _CUERPO_A_CUERPO: son los estilos en los que el bicho tiene que
		# llegar hasta ti (morder, cornear, placar, pisar), y de hecho es la embestida la que lleva
		# el efecto al sitio -- por eso su T_VUELO es casi cero.
		# Y NO SI SU HABILIDAD PIDE OTRA COSA: un gesto propio manda sobre esto. El Frenesi es el
		# caso: su estilo es MORDISCO, que es cuerpo a cuerpo, asi que la rata daba un paso hacia
		# CADA una de sus seis victimas -- se teletransportaba de una punta a otra de la fila a cada
		# bocado. Con EN_SITIO muerde desde su puesto.
		if pa != null and is_instance_valid(pa) and pa != pv \
				and _CUERPO_A_CUERPO.has(estilo) \
				and not gestos_fx._gesto_manda(ev) \
				and int(ev.get("pos_tanda", i)) < MAX_IMPACTOS_ANIMADOS:
			var dir: Vector2 = _direccion(pa, pv)
			var d: float = 0.0
			# Con el suelo que se rompe, el que pega embiste en el MARTILLAZO, no cuando la rotura llega.
			var t_emb: float = float(ev.get("t_sfx", t_imp))
			if _t < t_emb and _t >= t_emb - T_IDA:
				# Acelerando (u*u): un lanzamiento arranca despacio y llega lanzado.
				var u: float = (_t - (t_emb - T_IDA)) / T_IDA
				d = DIST_EMBESTIDA * u * u
			elif _t >= t_emb and _t < t_emb + T_VUELTA:
				var u2: float = (_t - t_emb) / T_VUELTA
				d = DIST_EMBESTIDA * (1.0 - u2 * u2)
			if d > 0.0:
				var v: Vector2 = dir * d
				if not mov.has(pa) or v.length() > (mov[pa] as Vector2).length():
					mov[pa] = v

		# CANALIZACION: lo que hace el lanzador en vez de embestir. Su tarjeta se enciende del
		# color del elemento mientras el conjuro esta en el aire. Los de CAIDA no la encienden: de
		# un rayo que cae del cielo no sale nada de tu mano.
		# Los de CAIDA y el SPLAT no la encienden (no sale de tu mano, viene de arriba); el ARCO
		# tampoco (salta de una victima a otra); ni el AURA, que es fuego SOBRE el propio bicho y ya
		# se ve de sobra sin encenderle ademas la tarjeta. Y NINGUNO de los de cuerpo a cuerpo: esos
		# ya embisten, y encenderlos encima los convertiria en un conjuro.
		# El CHILLIDO si se queda dentro -- el grito SALE del Rey, y que se le encienda la tarjeta
		# mientras la onda viaja es exactamente lo que se quiere leer.
		if pa != null and is_instance_valid(pa) and not _CUERPO_A_CUERPO.has(estilo) \
				and estilo != Estilo.CAIDA_RAYO and estilo != Estilo.CAIDA_GOTA \
				and estilo != Estilo.ARCO and estilo != Estilo.SPLAT \
				and estilo != Estilo.AURA \
				and _t >= t_imp - vuelo and _t < t_imp:
			var k: float = 1.0 - (t_imp - _t) / maxf(vuelo, 0.001)
			if not aura.has(pa) or k > float(aura[pa][1]):
				aura[pa] = [ev["color"], k]

		# SACUDIDA + FLASH + PUNCH de la victima, desde el instante del golpe.
		# Los de CAIDA pegan mas fuerte y mas rato: un rayo del cielo es un pisoton, no un empujon.
		# El SPLAT entra aqui de cabeza: que te caiga un slime entero encima es el pisoton por
		# excelencia, mas que un rayo.
		var cae: bool = estilo == Estilo.CAIDA_RAYO or estilo == Estilo.CAIDA_GOTA \
			or estilo == Estilo.SPLAT
		var t_sac: float = T_SACUDIDA * (1.2 if cae else 1.0)
		# (Una cura no sacude a nadie: no es un golpe.)
		if _t >= t_imp and _t < t_imp + t_sac and not bool(ev["evadido"]) and float(ev["dmg"]) >= 0.0:
			var u3: float = (_t - t_imp) / t_sac
			# El PESO es lo que hace que el adyacente que come la mitad tiemble la mitad.
			var amp: float = AMP_SACUDIDA * peso * (1.15 if cae else 1.0) \
				* (1.0 - u3) * (1.5 if bool(ev["crit"]) else 1.0)
			# Deterministico y de frecuencias distintas en X e Y: parece un golpe, no una vibracion.
			var s: Vector2 = Vector2(sin(u3 * 71.0), cos(u3 * 53.0)) * amp
			if not mov.has(pv) or s.length() > (mov[pv] as Vector2).length():
				mov[pv] = s
			if _t < t_imp + T_FLASH:
				flash[pv] = 1.0 - (_t - t_imp) / T_FLASH
			var t_punch: float = T_PUM
			if _t < t_imp + t_punch:
				punch[pv] = (1.0 - (_t - t_imp) / t_punch) * peso

	_aplicar(mov, flash, punch, aura, esc, zorden)

	if _t >= _dur:
		_activa = false
		_cola.clear()
		gestos_fx._cerrar_gestos()   # que nadie se quede congelado en su pose de ataque
		barras_fx._saldar_barras()
		for b in _tarjetas:
			_reposo(b)


# Un frame de animacion sobre las figuras. Las que no participan vuelven a reposo: es lo que
# garantiza que nadie se quede torcido si una racha se corta a medias.
func _aplicar(mov: Dictionary, flash: Dictionary, punch: Dictionary, aura: Dictionary,
		esc: Dictionary, zorden: Dictionary) -> void:
	for b in _tarjetas:
		var v: Control = _visual(b)
		if v == null:
			continue
		v.position = mov.get(v, Vector2.ZERO)
		# EL ORDEN DE DIBUJO: lo sube el que sale de su fila (ver _marcar_gestos). Va aqui, con lo
		# demas, para que se resetee solo en cuanto el gesto termina.
		v.z_index = int(zorden.get(v, 0))
		var f: float = flash.get(v, 0.0)
		# modulate y NO self_modulate. Cuando esto se pintaba sobre la TARJETA valia self_modulate,
		# porque un PanelContainer se dibuja a si mismo (y ademas habia que dejarle modulate al gris
		# del cadaver). La figura no dibuja nada: lo dibuja su hijo, y self_modulate NO baja a los
		# hijos -- se quedaria sin destellar y sin un solo error. El gris del cadaver y el
		# desvanecido de la retirada se han mudado un nivel por encima, a la columna, asi que
		# modulate aqui es solo nuestro.
		#
		# El aura del que canaliza se pliega AQUI, en la misma expresion, y no se escribe aparte:
		# esta linea corre cada frame para todas las figuras, asi que cualquier otro que tocara
		# modulate por su cuenta se lo comeria al frame siguiente.
		var col: Color = Color(1.0 + 0.6 * f, 1.0 + 0.6 * f, 1.0 + 0.6 * f)
		if aura.has(v):
			col = col.lerp((aura[v][0] as Color) * 1.35, 0.35 * float(aura[v][1]))
		v.modulate = col
		# EL PIVOTE, EN LOS PIES, SIEMPRE. La figura esta apoyada en el suelo del escenario, asi que
		# cualquier escalado tiene que hundirla o estirarla desde ahi, no desde su centro. Estaba
		# dentro del 'if p > 0.0' de abajo, y con eso un inflado SIN golpe (el del Aplastamiento)
		# encontraba el pivote en la esquina y el bicho crecia en diagonal.
		v.pivot_offset = Vector2(v.size.x * 0.5, v.size.y)
		var p: float = punch.get(v, 0.0)
		# LA ESCALA DEL GESTO MULTIPLICA, no se pisa con la del golpe: el que se ha inflado para
		# caerte encima sigue inflado mientras encaja el porrazo. La rama 'else' ponia Vector2.ONE
		# a secas y se comia el inflado entero.
		var e: Vector2 = esc.get(v, Vector2.ONE)
		if p > 0.0:
			v.scale = e * (1.0 + 0.06 * p)
			v.rotation = deg_to_rad(1.5 * p)
		else:
			v.scale = e
			v.rotation = 0.0


# El centro de una figura en coordenadas de la capa de efectos. Si el bloque esta vacio (un
# hechizo que "cae del cielo" no tiene origen) devuelve un punto por encima del techo, que es justo
# de donde tiene que venir.
func _punto(bloque: Dictionary) -> Vector2:
	if bloque.is_empty() or capa_numeros == null or not is_instance_valid(capa_numeros):
		return Vector2.ZERO
	var rm: Rect2 = _rect_mapa(bloque)
	if rm.has_area():
		return rm.get_center() - capa_numeros.global_position
	var v: Control = _visual(bloque)
	if v == null:
		return Vector2.ZERO
	return v.get_global_rect().get_center() - capa_numeros.global_position


# EN EL MAPA (combate tactico) la figura de cada uno no es su tarjeta: la tarjeta se ha mudado o esta
# escondida en una fila que no se ve, y su 'actor' se queda donde lo dejo el montaje. Lo que manda es
# el CUERPO TAL COMO SE VE (el mismo que decide a quien le pega un golpe: turno_mapa.bulto_de), en
# coordenadas de pantalla. Lo da la pantalla de combate; sin el (en la fila), Rect2() y manda la tarjeta.
var rect_en_mapa: Callable = Callable()

func _rect_mapa(bloque: Dictionary) -> Rect2:
	if not rect_en_mapa.is_valid():
		return Rect2()
	return rect_en_mapa.call(bloque)


# Lo ANCHO que es un objetivo, que es de donde sale el tamaño de los efectos de area (la ola, el
# splat: ver _marcar_efectos_de_grupo). Se mide el HUECO reservado en la columna y no la figura:
# la figura es bastante mas estrecha que su sitio, y midiendola los barridos y los pisotones
# encogian hasta parecer otro efecto.
func _ancho_tarjeta(bloque: Dictionary) -> float:
	var hueco: Control = bloque.get("actor_wrap")
	if hueco != null and is_instance_valid(hueco) and hueco.size.x > 1.0:
		return hueco.size.x
	var v: Control = _visual(bloque)
	return v.size.x if v != null else 120.0


# Hacia donde se lanza el que pega. La horizontal sale de los centros reales de las dos tarjetas;
# la vertical es fija por bando (los enemigos van arriba y tu abajo), porque dos tarjetas de la
# MISMA fila estan a la misma altura y sin esto un golpe entre vecinos no se veria ir a ningun sitio.
# HACIA DONDE PEGA, para el giro de antes del gesto (dir_del_gesto). EN EL MAPA, de cuerpo a cuerpo (13/10, playtest
# 11/10: las crias pegaban mirando al lado contrario y luego se quedaban bien). Con las tarjetas, que en el mapa estan
# escondidas o en su fila de siempre, salia una direccion que no tenia nada que ver con donde estaba la victima, y en el
# espejo era lo unico que lo giraba; la orientacion buena llegaba despues, por red. Sin mapa, la de las tarjetas.
func _direccion_golpe(ev: Dictionary, pa: Control, pv: Control) -> Vector2:
	var ra: Rect2 = _rect_mapa(ev["ba"])
	var rv: Rect2 = _rect_mapa(ev["bv"])
	if ra.has_area() and rv.has_area():
		var d: Vector2 = rv.get_center() - ra.get_center()
		return d.normalized() if d.length() >= 1.0 else Vector2.DOWN
	return _direccion(pa, pv)


func _direccion(pa: Control, pv: Control) -> Vector2:
	var ca: Vector2 = pa.get_global_rect().get_center()
	var cv: Vector2 = pv.get_global_rect().get_center()
	var d: Vector2 = cv - ca
	if d.length() < 1.0:
		return Vector2.DOWN
	return d.normalized()
