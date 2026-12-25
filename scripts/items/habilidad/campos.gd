# ============================================================
# LOS CAMPOS DE ability_data.gd (03/12): la clase base de sus capas. Nadie de fuera la nombra: se usa como AbilityData.
# ============================================================
extends Resource

@export var nombre: String = "Habilidad"
@export_multiline var descripcion: String = ""

# --- APRENDIZAJE (maestro de habilidades) ---
# El arma define su POOL entero, pero de ese pool solo puedes usar lo que SABES y lo que
# llevas EQUIPADO (Game.saber.MAX_HABILIDADES a la vez). Estos dos campos son la parte de "lo que
# sabes": inicial = viene de fabrica con el arma (si no, comprar un arma nueva te dejaria sin
# nada que pulsar); el resto te las tiene que enseñar el maestro del pueblo por `precio`.
# Las habilidades de ENEMIGO se quedan con los valores por defecto: no pasan por aqui.
@export var inicial: bool = false
@export var precio: int = 0

# Energia que gasta al usarla (KAN-57). El DUAL gasta mas (mete mas golpes con la
# misma arma), en vez de bajar el daño por golpe. coste_energia_dual = 0 -> igual que base.
@export var coste_energia: float = 20.0
@export var coste_energia_dual: float = 0.0

# --- GOLPES (daño): rango ALEATORIO de impactos. El dual usa su propio rango (una
# Ráfaga con dos dagas da mas tajos). Si golpes_dual_max = 0, el dual usa el rango normal.
@export var golpes_min: int = 1
@export var golpes_max: int = 1
@export var golpes_dual_min: int = 0
@export var golpes_dual_max: int = 0

# ESCALA DE GOLPES POR MULTITUD (flurries 1H): golpes EXTRA por cada enemigo vivo ADICIONAL al
# primero. Es la respuesta multi-target de las armas de una mano: en grupo meten MÁS tajos (que
# la redirección al matar reparte solos entre los enemigos). Las dagas escalan más que el resto
# (más rápidas): Ráfaga 1.15/enemigo, Fintas/Doble tajo 0.70. El dual mete aún más (variante
# propia; 0 = usa el valor base). Todo redondeado hacia abajo y con tope (que no se dispare).
@export var golpes_extra_por_enemigo: float = 0.0
@export var golpes_extra_por_enemigo_dual: float = 0.0
@export var golpes_extra_max: int = 4

# Daño por impacto respecto a un ataque normal (1.0 = como un básico; <1 = flurry).
@export var dano_mult: float = 1.0

# ROBO DE VIDA: fracción del daño HECHO que se cura el que pega. 0 = ninguno (lo normal).
# 0.5 = se cura la mitad de lo que saca.
#
# Se mide sobre el daño que de verdad ha ENTRADO (ya mitigado por la defensa y la armadura), no
# sobre el daño teórico: contra un tanque, drenar tiene que rendir poco — que es justo lo que hace
# que valga la pena ir a por el que va ligero.
#
# Vale para las DOS ramas. Lo estrena el Drenaje del chupasimas, pero está en AbilityData y no en
# el enemigo a propósito: el día que una técnica del jugador robe vida, funciona sola.
@export var robo_vida: float = 0.0
# (20/11, el Cazador lunar) El robo de vida SOLO en esa fase de la luna de quien la lanza (-1 = siempre): la Caida de la
# luna en la menguante. Ver robo_vida_en().
@export var robo_vida_fase: int = -1

const FASES_LUNA_TXT := ["luna nueva", "luna creciente", "luna llena", "luna menguante"]
# (18/11, los mutantes de la chupasimas) BEBE MANA: le quita a quien muerde esta parte de su mana MAXIMO, una vez por uso
# (si conecta algun golpe), y lo que bebe CARGA el Rayo de mana de quien la usa (Combatant.mana_bebido).
@export var roba_mana: float = 0.0
# EL RAYO DE MANA: su daño sale de lo bebido (RAYO_BASE + RAYO_POR_MANA x mana, hasta RAYO_TOPE) y al soltarlo se vacia.
# Cuando lo suelta lo decide MutacionData (rayo_tope / rayo_min / rayo_prob).
@export var rayo_mana: bool = false
const RAYO_BASE := 0.5
const RAYO_POR_MANA := 0.12
const RAYO_TOPE := 2.0
# LO CARGADO QUE VA SE VE (18/11): el haz engorda con la carga (0..1 de su tope). Viaja en el PESO del golpe, que ya va en
# el paquete de impactos (0..1,98 en pasos de 1/64): el espejo pinta el mismo grosor sin mandar nada mas. El peso de
# siempre es 1; el del rayo, PESO_RAYO_MIN + la carga (CombatTactico._chupasimas_pixel lo deshace con carga_de_peso).
const PESO_RAYO_MIN := 0.2
# SE APARTA (el Sorbo de la Vidriada): acabados sus golpes se aleja esto de su victima. 0 = se queda.
@export var se_aparta: float = 0.0

# Lo que aporta la SEGUNDA MANO pega ALGO MENOS: los golpes EXTRA que solo existen porque
# llevas dos armas (los que pasan del rango de UNA mano) pegan a este multiplicador. A 0.6 el
# dual vale ~1.6x la version a una mano (subido de 0.5/~1.5x: las ligeras/dual iban ~8% bajo el
# techo y se les acerca un pelin sin PASARLO, que romperia el eje "dual < 2 manos en bruto").
# PROVISIONAL: al tocarlo hay que RE-MEDIR la tabla de armas contra el techo, no fiarse (ver
# memoria ajuste-curvas-holistico). Todas las armas que van a dual son ligeras, asi que sube el
# grupo entero por igual y su balance INTERNO no cambia.
@export var dual_golpe_mult: float = 0.6
# MULTIPLICADOR EXPLICITO POR GOLPE (índice 0-based). Vacío = manda la regla del dual (arriba).
# Lo usan las técnicas de ARMA + ESCUDO (Aplastamiento, Guardia rota): el 1er golpe es con el ARMA
# (más daño) y el 2º con el ESCUDO (menos). Cada golpe se simula distinto sin dos armas de por
# medio. Si el índice pasa del array, se repite el último valor.
@export var mults_golpe: Array = []
# Tipo de daño forzado: -1 = el del arma; 0 CORTE, 1 CONTUNDENTE (golpe de escudo).
@export var dano_tipo_override: int = -1

# GOLPES CON EL ESCUDO: indice del primer golpe que se da con el ESCUDO (-1 = ninguno).
# Del indice en adelante, el golpe NO escala con tu ATAQUE sino con tu DEFENSA (ver
# Combatant.atk_escudo). Es lo que hace que un escudazo sea del ESCUDO y no del arma que llevas
# en la otra mano: antes, un golpe de escudo con mandobles pegaba mas que con daga, que no tiene
# ningun sentido — el escudo es el mismo.
#
# Ademas convierte el escudazo en la jugada del TANQUE: quien va con armadura pesada y Resistencia
# alta pega fuerte con el, y quien se cuelga un escudo llevando build de daño, no. Se combina con
# mults_golpe: en Guardia rota / Aplastamiento el golpe 0 es del ARMA (con tu Ataque) y el 1 del
# ESCUDO (con tu Defensa), cada uno con su atributo.
@export var escudo_desde_golpe: int = -1
# Y AL REVES (26/11, el Avance cubierto del estoque con rodela): del golpe 0 HASTA este (incluido) van con el ESCUDO y
# los de despues con el arma: primero el rodelazo y luego la estocada. -1 = ninguno.
@export var escudo_hasta_golpe: int = -1


# ============================================================
#  IMBUICION DESDE EL ARMA (el veneno de la daga)
#  Hasta ahora solo imbuian los HECHIZOS (SpellData.imbue_*). Estos campos son su espejo, y
#  reutilizan toda la maquinaria que ya existe: Combatant.aplicar_imbue, el gasto de UNA carga por
#  ATAQUE (no por golpe), la persistencia entre combates en PersonajeData.imbue y los chips.
#
#  La diferencia esta en la TIRADA: dos escalones (60% un stack, 10% dos) y por DESTREZA en vez de
#  por Magia, porque un picaro que envenena su daga no tiene Magia que valga. Ver roll_imbue.
# ============================================================
@export var imbue_estado: int = -1        # StatusEffects.Id (-1 = esta habilidad no imbuye)
@export var imbue_usos: int = 0           # duracion en ATAQUES, no en turnos
@export var imbue_pct: float = 0.0        # fraccion de daño elemental extra (0 = no añade daño)
@export var imbue_elemento: int = 0       # Elementos.Elemento; NINGUNO si solo mete estado
@export var imbue_prob: float = 0.0       # prob. de UN stack, en igualdad de stat vs Resistencia
@export var imbue_prob_doble: float = 0.0 # prob. de DOS stacks de golpe (se tira antes)
@export var imbue_por_destreza: bool = false
# LA ESCALERA POR TIER (03/10, su decision). Dos tiradas: imbue_prob dice si PRENDE (la unica que tocan
# Destreza/Resistencia, eficacia y resistencia a estados); si prende, la fila del TIER del arma reparte
# cuantas dosis SUMA: fila[i] = prob. de +(i+1). Ej. T2 [0.6, 0.3, 0.1] = 60% +1, 30% +2, 10% +3.
# El TOPE del tier es el largo de su fila (T1 2, T2 3, T3 4, T4 5), y es el del ENEMIGO en total: cuatro
# dagas envenenadas no lo suben. Un tier por encima de la ultima fila usa la ultima. Vacia = la tirada
# vieja (imbue_prob +1 / imbue_prob_doble +2, sin tope propio).
@export var imbue_escalera: Array = []


# ============================================================
#  APOYO: apuntar a un ALIADO, limpiar debuffs y recortar cooldowns
# ============================================================
# A QUIEN va la habilidad. 0 = al enemigo (lo de siempre). 1 = a UN ALIADO que eliges (pasa por el
# mismo selector que los Filos, ver combat.gd._elegir_objetivo_aliado). 2 = a TODO el grupo.
# Es lo que permite curaciones y limpiezas sin un camino aparte por habilidad.
enum Objetivo { ENEMIGO, ALIADO, GRUPO }
@export var objetivo_aliado: int = Objetivo.ENEMIGO

# Cuantos DEBUFFS quita a cada objetivo (0 = ninguno, 99 = todos). Solo toca lo que el catalogo
# marca con "debuff": un buff tuyo (Fortaleza, Regeneracion) NO se limpia, ni el Mojado (que te
# protege de la quemadura) ni la Guardia de carne (te la has puesto tu, y quitarla te bajaria la
# vida de golpe). Si quita menos de los que hay, elige AL AZAR.
@export var limpia_debuffs: int = 0

# Turnos que le quita al cooldown de tus OTRAS habilidades. Nunca al suyo propio: si se
# autorredujera saldria gratis y el cooldown dejaria de significar nada.
@export var reduce_cooldowns: int = 0

# ============================================================
#  ÁREA / MULTI-OBJETIVO (habilidades melee). Dos modos distintos:
#   SPLASH  -> el PRINCIPAL recibe todos los golpes al 100%; cada SECUNDARIO los recibe
#              x area_secundario. El TOTAL CRECE con cada enemigo tocado (martillazo/cleave
#              que reparte de más). Golpe sísmico/Onda: 100/50 a toda la fila; Hendedura: 100/60
#              a como mucho 2 (area_max=2).
#   BARRIDO -> TODOS los objetivos reciben TODOS los golpes, pero cada golpe se multiplica por
#              area_falloff^(n-1), con n = enemigos VIVOS alcanzados EN ESE golpe (se recalcula
#              golpe a golpe). Así "cada objetivo extra baja el daño por golpe" y, si uno cae,
#              n baja y los golpes que quedan pegan más fuerte al que sobrevive (Molinete).
# Ambos limitados por area_max (tope de enemigos, incluido el principal; 99 = toda la fila viva).
enum AreaModo { NINGUNO, SPLASH, BARRIDO }
@export var area_modo: int = AreaModo.NINGUNO
@export var area_max: int = 99            # tope de enemigos alcanzados (incl. principal)
@export var area_secundario: float = 0.5  # SPLASH: fracción de daño a cada secundario (con 2 enemigos)
# SPLASH que se DILUYE con la multitud: el % de los secundarios BAJA esto por cada enemigo por
# encima de 2 (más cuerpos que absorben la onda = menos toca a cada uno). 0 = fijo (area_secundario
# siempre). Ej. 0.6 base con decay 0.10: 2 enemigos 60%, 3 → 50%, 4 → 40%, 5 → 30%. El principal
# siempre al 100%. Ver secundario_para().
@export var area_secundario_decay: float = 0.0
@export var area_falloff: float = 0.7     # BARRIDO: cada golpe x falloff^(n-1)
# ¿El AREA aplica también los ESTADOS de la habilidad a los secundarios (adyacentes)? (solo enemigos)
# false = los estados se quedan en el principal, los lados solo encajan el DAÑO reducido (Aplastamiento:
#         50% a los lados, pero el aturdir/pegajoso solo al de debajo).
# true  = los lados también reciben los estados, con la MISMA prob y la magnitud escalada por
#         area_secundario (Combustión: fuego de la mitad a los adyacentes con la misma probabilidad).
@export var area_efectos_secundarios: bool = false
# Multiplicador de la PROBABILIDAD de los estados en los SECUNDARIOS (adyacentes/fila), independiente
# del daño. 1.0 = misma prob que el principal (Combustión: el fuego a los lados prende igual);
# < 1.0 = menos probable a los lados (Pisotón sísmico: el lento pilla menos a los de al lado).
@export var area_prob_secundario: float = 1.0

# --- LA FORMA EN EL MAPA (combate tactico) -----------------------------------------------------
# QUE TROZO DE SUELO tapa esta habilidad cuando se pelea en el mapa. En la pantalla de fila esto no
# se usa para nada: alli "al lado" es la columna de al lado y basta con area_max.
#
#   -1 = DEDUCELA (lo que hace hoy cada habilidad sin tocar su ficha)
#    0 = PUNTO        un objetivo y ya
#    1 = CIRCULO      cae redondo. Sobre el objetivo (golpe sismico) o sobre TI (molinete):
#                     lo decide forma_desde_quien_ataca
#    2 = CONO         abanico hacia donde apuntas (hachazo brutal, alientos)
#    3 = LINEA        la franja recta entre tu y el fondo (lanza, estocada, rayo)
#    4 = RECTANGULO   una caja (huellas de cuerpo que cae)
# Van como ENTEROS y no como un enum importado a proposito: esto es scripts/items y no tiene por
# que saber nada de la pantalla de combate. Los nombres viven en CombatFormas.Tipo.
#
# LA FICHA MANDA. La deduccion es solo el valor por defecto para no tener que tocar las 120
# habilidades de golpe: la idea es ir rellenando esto UNA A UNA, que es donde se decide de verdad
# como se siente cada habilidad.
@export var forma: int = -1
# HACEN FALTA LAS DOS CABEZAS (05/11, la Pinza del Bicefalo): con una dormida (Dos mentes) no la puede usar.
@export var pide_dos_cabezas: bool = false
# El tamaño de la forma en px (0 = el de por defecto). Radio en CIRCULO y CONO, largo en LINEA,
# lado en RECTANGULO.
@export var forma_radio: float = 0.0
# El abanico ENTERO del cono, en grados (0 = el de por defecto).
@export var forma_apertura: float = 0.0
# ¿La forma nace en QUIEN ATACA o donde apunta? Es la diferencia entre el molinete (sales tu en el
# centro) y el golpe sismico (cae donde pegas). Solo lo miran CIRCULO y RECTANGULO: el cono y la
# linea salen siempre del que ataca.
@export var forma_desde_quien_ataca: bool = false
# COMO SE APUNTA EN EL MAPA (combate tactico). -1 = todavia no se ha hecho esta habilidad para el
# mapa: se resuelve como en la fila. Se rellena UNA A UNA, arma por arma (decision del usuario):
#    0 = OBJETIVO     pulsas a un enemigo
#    1 = DELANTE      la forma cae en la PUNTA DE TU ARMA (su alcance), hacia donde apuntas con el
#                     raton: el golpe sismico, el martillo de guerra
#    2 = ALREDEDOR    centrada en ti: el temblor
#    3 = LIBRE        un punto del suelo dentro de un rango (la magia)
# Los nombres viven en CombatFormas.Apunte. En el mapa NO hay tope de enemigos: le da a todo lo que
# la huella roce (area_max es cosa de la fila).
@export var forma_apunte: int = -1
# EL NUCLEO de un circulo: la zona de impacto, con el daño entero. Lo de fuera (el anillo) cobra
# area_secundario. 0 = sin nucleo, todo el circulo al daño entero. Es el golpe sismico que dibujo el
# usuario: un punto de impacto y los alrededores con menos.
@export var forma_nucleo: float = 0.0
# SIN NUCLEO, con cuanto le entra a TODOS los que pilla la huella (1.0 = el daño entero). Es el Temblor:
# un circulo grande que les da a todos al 70%. Con nucleo no se mira: fuera del nucleo manda
# area_secundario.
@export var forma_escala: float = 1.0
# LOS TROZOS DE UN CONO (0 o 1 = uno solo). El cono se parte en tantos tramos iguales a lo largo y cada
# uno pega forma_tramo_baja menos que el anterior: con 3 y 0.25, 100% / 75% / 50%. Es la Onda
# expansiva, que se va apagando al alejarse (lo pidio el usuario). La probabilidad de los estados baja
# con el daño, como en todas las areas. Cada uno cobra el tramo MAS CERCANO que le toque.
@export var forma_tramos: int = 0
# (17/12) UN CIRCULO EN ANILLOS QUE NO SON IGUALES: donde acaban el primero y el segundo (parte de lo que hay del cuerpo al
# borde). La Marea del Rey: el de dentro, ancho; los otros dos, estrechos. ZERO = todos iguales.
@export var forma_cortes: Vector2 = Vector2.ZERO
# SE ELEVA mientras la carga (el Picado de la gargola, 30/09): ahi arriba no le llegan los golpes cuerpo a cuerpo
# (Combatant.volando, Pantalla._aplicar_pasivas y CombatTactico.llega). La magia si.
@export var eleva: bool = false
@export var forma_tramo_baja: float = 0.25
# EL ANCHO DE UNA LINEA, al salir de ti y al llegar al fondo (0 = el de por defecto; el del fondo < 0 =
# igual que al salir). Con el del fondo a casi 0 es el Tajo del verdugo: un cono al reves, ancho pegado
# a ti y afilado hasta una punta (su dibujo, 24/09). Los TRAMOS de arriba valen tambien para la linea.
@export var forma_ancho: float = 0.0
@export var forma_ancho_fin: float = -1.0
# (-2 = CombatFormas.BOLAS: no una franja sino una FILA DE CIRCULOS de forma_ancho, uno cada 35 px; los Carambanos.)
# EL SUELO SE ROMPE (solo en el mapa): -1 = no; 0 = GRIETAS (Temblor), 1 = LOSAS (Golpe sismico, Onda
# expansiva), 2 = ESTALLIDO (Martillo de guerra: geiser de polvo y grietas), 3 = ESTELA (Rompecorazas:
# no rompe nada, es la estela del arma; pega en el instante del golpe), 4 = CORTE (Tajo del verdugo: una
# cuchilla de aire que corre por la linea), 5 = GIRO (Molinete), 6 = SIEGA (Segar), 7 = GRITO (Grito de guerra).
# El HACHA GRANDE (HachaAire): 9 = HACHAZO (Hachazo brutal), 10 = CARNICERIA, 11 = DESGARRO, 12 = HENDEDURA,
# 13 = MIRADA (Sed de sangre). 14 = HUMO (Desaparecer de la daga). 15 = DANZA (Danza de acero: no pinta
# nada, es el compas al que avanza el cuerpo y caen las estocadas).
# Ver SueloRoto.Tipo. Con esto el golpe NO cae a la vez sobre todos: a cada uno le llega
# cuando la rotura alcanza su cuerpo, saliendo del centro de la huella (del que golpea, en el cono).
@export var suelo_roto: int = -1
# LOS GOLPES SE REPARTEN por la huella (solo en el mapa): en vez de caerle cada golpe a TODOS los que
# pilla, cada uno va a UNO, por turnos y del mas cercano al centro al mas lejano (golpe 1 al primero,
# golpe 2 al segundo... y vuelta a empezar). Con uno solo dentro, se los come todos. Es la Carniceria:
# tres hachazos repartidos por el cono, cada uno por su lado (24/09).
@export var forma_reparte: bool = false
# EL TIRON (solo en el mapa): px que se ARRASTRA hacia quien golpea a cada enemigo que encaja el golpe,
# en el instante en que se ve llegar. Nunca hasta meterselo encima. 0 = no tira. El Desgarro (24/09).
# NEGATIVO = EMPUJA, alejandolo de quien golpea (la Embestida, 25/09).
@export var tiron: float = 0.0
# APARTA A LOS LADOS (solo en el mapa, con LINEA): px que se lleva a un lado de la linea, al suyo, a cada uno
# que encaja el golpe. La Embestida del jabali (28/09): "que empuje hacia los lados a los que choca".
@export var aparta_lados: float = 0.0
# HASTA DONDE SE APUNTA una forma LIBRE, en px desde el borde de lo que pisas (0 = el alcance del arma,
# como DELANTE). El Oportunista de la daga se pone hasta 150 px lejos (24/09).
@export var forma_rango: float = 0.0
# A LA ESPALDA (solo en el mapa): la huella elige UN enemigo (el mas cercano a su centro) y el que la
# lanza aparece detras de el antes de golpear. Detras = del otro lado del que viene. Sin nadie dentro no
# hay salto ni golpe. El Oportunista de la daga (24/09).
@export var salto_espalda: bool = false
# SOLO AL PRIMERO (solo en el mapa): de todo lo que pilla la huella, le pega solo al MAS CERCANO a quien
# ataca. La Punzada al nervio (24/09): una linea larga, "que llega", pero la punta se clava en uno.
@export var forma_solo_primero: bool = false
# EL PASO (solo en el mapa): la huella LIBRE marca a donde das el paso (se recorta si hay pared o un
# enemigo en medio) y la estocada va a UNO, segun su regla (24/09, el Paso ligero):
#   - si al empezar tienes a alguien al alcance -> le pegas y DESPUES das el paso (para irte);
#   - si no, das el paso y, si al llegar tienes a alguien al alcance, le pegas a ese;
#   - si no hay nadie ni antes ni despues, solo el paso (y lo que te ponga a ti, la Presteza).
@export var paso: bool = false
# EL AVANCE (solo en el mapa, con LINEA): cruzas la linea entera ATRAVESANDO a los enemigos y los golpes
# caen por el camino, del primero al ultimo. La linea se corta donde haya pared o el borde, y nunca
# acabas encima de nadie. La Danza de acero (24/09).
@export var avance: bool = false
# LA HUELLA ES PARA LOS TUYOS (solo en el mapa): lo que pilla no son enemigos sino aliados, contando al que
# la lanza si queda dentro. Con objetivo ALIADO es el mas cercano al centro (Escolta, Muro: se apunta a
# uno); con buffs a_todo_el_grupo, solo los de dentro (Voz de mando, Cobertura). En la fila, como siempre.
# La espada larga y el escudo (25/09).
@export var forma_a_aliados: bool = false
# SIGUE AL ALIADO (la Escolta, 25/09): su estado propio va AL QUE LA LANZA, no al elegido, y le engancha a
# el (Combatant.escoltando_a): solo entra detras de los golpes de ESE. "Te pegas a uno de los tuyos".
@export var sigue_al_aliado: bool = false
# PONE EN DEFENSA (como el boton Defender) a los tuyos: en el mapa, a los que pilla la huella; en la fila,
# a todo el grupo. El Voto de guardia (25/09): "que todos entren en posicion de defensa cerca de ti".
@export var defensa_a_aliados: bool = false
# CIERRA FILAS (solo en el mapa): los tuyos que pilla la huella dan un paso de estos px HACIA el que la lanza,
# sin meterse encima de nadie. 0 = nadie se mueve. El Muro de aliados de la maza (25/09): "cierras la formacion".
@export var junta_aliados: float = 0.0
# LAS DOS A LA VEZ (con dos armas): sus golpes caen JUNTOS, en un solo gesto de las dos manos, en vez de uno con
# cada mano por turnos. El Golpe demoledor a dos mazas (25/09). Con un arma no cambia nada.
@export var dual_a_la_vez: bool = false
# EL ESCUDAZO TIENE SU PROPIA HUELLA (solo en el mapa): los golpes de escudo (escudo_desde_golpe) no caen
# en la forma de la habilidad sino en una LINEA de este largo, hacia donde apuntas, y los estados que no
# son por golpe van solo a los que se comen el escudazo. El ancho lo pone el escudo (ShieldData.
# ANCHO_ESCUDAZO). 0 = no hay. La Guardia rota (25/09): el cono del tajo y, dentro, la linea del escudo.
@export var forma_escudo_largo: float = 0.0
# CARGAR MUNICION (02/10, arco y ballesta): no pega; abre la lista de flechas (o virotes) que llevas en la bolsa y
# carga hasta ESTAS. Los proximos disparos pegan con su bonus. 0 = no es Cargar. Va siempre con el arma, fuera de
# los cuatro huecos (ver Game.ficha._aplicar_loadout). Es una PREPARACION (ver es_preparacion): no acaba el turno.
@export var cargar_municion: int = 0

# UNTAR (03/10, arco y ballesta): abre la lista de UNTURAS de la bolsa (ConsumableData.es_untura) y pone la elegida
# como imbuicion del arma. Va siempre con el arma, fuera de los cuatro huecos, y es una PREPARACION como Cargar.
@export var untar: bool = false
# CUANTA MUNICION CARGADA GASTA al soltarse (arco y ballesta, 02/10): una por proyectil. La Lluvia (3 flechas) y la
# Andanada (3 virotes) gastan 3; las que no disparan, 0. Si quedan menos, gasta las que haya y pega con su bonus.
@export var municion_por_uso: int = 1
# LA CARGA (solo en el mapa, con LINEA): corres por la linea hasta el PRIMERO que pille y le pegas; sin
# nadie, hasta el final. La Embestida del escudo (25/09).
@export var carga: bool = false
# EL CHARCO QUE SE QUEDA (solo en el mapa, 29/09, la Savia del trent): su huella se queda en el suelo estos TURNOS
# DE QUIEN LA LANZA (0 = nada), y a los del otro bando que la pisen -al pasar andando o al empezar su turno dentro-
# les tira los estados de 'efectos', una vez por turno como mucho. Ver CombatTactico.poner_charco.
@export var charco_turnos: int = 0
# Lo que se lee en el log cuando alguien lo pisa ("X pisa <esto>"). La Telaraña de la araña (29/09) es el segundo.
@export var charco_texto: String = "la savia"
# COMO SE VE lo que se queda: 0 = el charco de savia (BestiaAire.charco), 1 = la telaraña (InsectoAire.red). Viaja en la
# 'apertura' de su huella (el circulo no la usa): ver CombatTactico.poner_charco.
@export var charco_estilo: int = 0
# (06/10, las mutaciones del slime normal) 3 = charco de BABA del color del slime; 4 = baba con PINCHOS de cristal.
# (03/11) 11 = el charco de SAVIA NEGRA del Espantajo (BestiaAire.vestir_savia_negra).
# EL RASTRO: lo que se queda no es un charco donde cae sino la LINEA que ha recorrido (el Placaje del slime brotado).
@export var rastro: bool = false
# Los estados que mete el charco/rastro al pisarlo. Vacio = los de 'efectos' (como la Savia de siempre).
@export var charco_efectos: Array = []
# DAÑO al pisarlo, en fraccion de su ataque (0 = nada): el rastro de pinchos del brotado punzante, 0,5.
@export var charco_dano: float = 0.0
# (06/10, los mutantes del slime venenoso) 5 = NUBE DE MIASMA (la nube de esporas del miconido, en verde: se respira).
# EN QUE HUECO va el charco (0 = el de siempre). Un enemigo puede tener uno vivo por hueco: el miasma deja a la vez la
# nube del Escupitajo (1), la del Exhalar (2) y el rastro de su Placaje (el rastro va aparte, por 'rastro').
@export var charco_hueco: int = 0
# El RADIO del charco/nube que se queda, si no es el de su huella (0 = el de la huella): el Escupitajo del miasma pega en
# un circulo pequeño y deja una nube mas grande.
@export var charco_radio: float = 0.0
# EL COLOR DE SU EFECTO en el mapa, si no es el de quien la lanza (alfa 0 = el suyo): la ceniza escupe brasas naranjas
# pero su Sacudida y su Nube son de ceniza GRIS (06/10).
@export var color_fx: Color = Color(0, 0, 0, 0)
# LAS BURBUJAS FLOTANTES (06/10, idea del jefe para el slime pestilente): sin carga, suelta entre burbujas_min y
# burbujas_max burbujas a sitios AL AZAR alrededor suyo (entre burbuja_cerca y burbuja_lejos px de sus pies). Se quedan
# flotando: si uno de los tuyos la ATRAVIESA, revienta encima (burbuja_dano de su ataque + 'efectos'); si nadie la toca,
# revienta SOLA al cabo de burbuja_turnos_min..max turnos suyos, en un circulo de burbuja_estalla. 0 = no suelta.
@export var burbujas_max: int = 0
@export var burbujas_min: int = 2
@export var burbuja_cerca: float = 30.0
@export var burbuja_lejos: float = 140.0
@export var burbuja_radio: float = 22.0
@export var burbuja_estalla: float = 35.0
@export var burbuja_dano: float = 0.6
@export var burbuja_turnos_min: int = 1
@export var burbuja_turnos_max: int = 3
# (07/10, los mutantes del REY SLIME, numeros aprobados; solo en el mapa)
# PIEZAS QUE SE QUEDAN EN EL SUELO tras pegar: 'piezas' charquitos de charco_radio al azar dentro de su huella, durante
# pieza_turnos turnos suyos. Al pisarlos: charco_dano de su ataque + charco_efectos (como un charco), y la pieza se
# acaba (la aplastas). PIEZA_PEDAZO = los pedazos de la Escision del destronado: los que queden al acabarse sus turnos
# SE LE VUELVEN A JUNTAR (le curan pieza_cura de su vida cada uno). PIEZA_ESQUIRLA = las esquirlas de su corona, que se
# quedan clavadas (trampas: no se recogen).
enum Pieza { NINGUNA, PEDAZO, ESQUIRLA }
@export var pieza: int = Pieza.NINGUNA
@export var piezas: int = 0
@export var pieza_turnos: int = 2
@export var pieza_cura: float = 0.0
# EL DECRETO (el Rey tirano): sin daño; marca a uno de los tuyos 'decreto_turnos' (estado DECRETO, sin tirada): sus
# subditos solo van a por el y le hacen decreto_mult de daño.
@export var decreto_turnos: int = 0
@export var decreto_mult: float = 1.2
# (06/10, los mutantes del slime ABISAL, solo en el mapa)
# LLUVIA DE ESTRELLAS: 'estrellas_fugaces' caen AL AZAR dentro de su circulo (los puntos salen de la huella:
# AbisalAire.puntos_lluvia); a cada uno de los tuyos le pega cada una que caiga a 'fugaz_radio' de su cuerpo.
@export var estrellas_fugaces: int = 0
@export var fugaz_radio: float = 20.0
# CONSTELACION: rayos de luz que unen SUS ESTRELLAS en orden (de la mas vieja a la mas nueva) y la ultima con el; a quien
# cruce un rayo le pega (una vez). Necesita 'min_estrellas'.
@export var constelacion: bool = false
@export var min_estrellas: int = 0
# MIRADA ESTELAR: rayo de el a su PRESA (la que fijo al cargar, carga_persigue) y uno de CADA ESTRELLA a ella. La presa se
# lleva un golpe por rayo; a los demas que crucen un rayo, 'rayo_otros' por rayo. Si alguien se pone DELANTE en el rayo
# principal, se lo come el (y la presa no).
@export var mirada: bool = false
@export var rayo_ancho: float = 12.0
@export var rayo_otros: float = 0.5
# ATRAE hacia el centro de su huella estos px a quien le entre (el Agujero negro; como la Voragine).
@export var atrae: float = 0.0
# (04/11, el escarabajo) EN EL AIRE: mientras la carga no se le puede elegir (Id.EN_VUELO); un area lo baja y la pierde.
@export var en_vuelo: bool = false
# ARRASTRA AL PRIMERO hasta el final de su linea (la Embestida imantada).
@export var arrastra_primero: bool = false
# GASTA LAS LIMADURAS: +limaduras_mult de daño por cada una que lleve, y se quedan a cero (la Embestida imantada).
@export var gasta_limaduras: bool = false
# NO FALLA: sus golpes no se esquivan (la Mirada estelar).
@export var infalible: bool = false
# DESDE LAS SOMBRAS (30/10, el Mordisco sombrio): si quien la lanza esta EN LAS SOMBRAS, su PRIMER golpe no se esquiva.
@export var primero_infalible_en_sombras: bool = false
# POR LA ESPALDA (30/10, el Mordisco a traicion): + este % de daño si quien la lanza pega desde detras de su presa (la
# mitad de atras de hacia donde mira).
@export var extra_espalda: float = 0.0
# EL ELEMENTO DE SUS GOLPES si no es el de quien la lanza (-1 = el suyo): las estrellas del abisal son de LUZ.
@export var elemento_golpe: int = -1
# MAGICA (08/10/2026, de momento solo las de los slimes): pega con la MAGIA del que la lanza contra tu DEFENSA MAGICA y
# la reduccion magica de tu armadura. Defendiendo con escudo (17/11) tambien su Defensa magica, el bloqueo a medias y el
# critico a la mitad. Ver StatsMath.resolve_magico_enemigo.
@export var es_magico: bool = false
# (09/11, las Esporas de infeccion del Aventurero florecido, memoria miconido-mutante) LA INFECCION TAMBIEN A LOS SUYOS: a
# cada enemigo (de su bando) dentro de su area al soltarla, y a los que empiecen su turno dentro de su nube, esta prob. de
# quedar INFECTADO (sin daño: son los suyos). Si caen asi, se levantan con hongos.
@export var infecta_suyos: float = 0.0
# EN ABANICO (05/11, el Vendaval de cortes del Vendaval rojo): una LINEA se lanza 'lineas_abanico' veces, repartidas en
# 'lineas_angulo' grados (el abanico ENTERO). Quien quede donde se cruzan se come varias. 0/1 = una sola.
@export var lineas_abanico: int = 0
@export var lineas_angulo: float = 40.0
# ATRAVIESA (solo en el mapa, con LINEA y 'carga'): no se para en el primero, rueda hasta el final de la linea
# arrollando a todos por el camino; el primero se lleva el golpe entero y los demas area_secundario, hasta
# area_max. La Embestida rodante del escarabajo (29/09).
@export var atraviesa: bool = false
# EL PISOTON DEL FINAL (solo en el mapa, con 'atraviesa'): radio del circulo que cae donde acaba la linea; a quien pille
# le entra el golpe ENTERO (fuera del tope de area_max). Se pinta en rojo con la linea mientras carga. La Carga
# acorazada de la bestia (30/09): arrolla y al pararse pisa.
@export var pisoton_final: float = 0.0
# RECORRE SU LINEA (solo en el mapa, con LINEA y sin carga): el enemigo va por ella hasta el final, sin pararse, mientras
# pega; a cada uno le llegan sus golpes cuando el cuerpo le pasa por encima (lo retrasa su suelo). La Oleada de patas
# del ciempies (29/09, idea del usuario: "te pasa por encima o por el lado mientras te golpea con las patas").
@export var recorre: bool = false
# LAS DOS MITADES (solo en el mapa, con CONO de 2 golpes): el golpe 1 cae en la mitad IZQUIERDA del cono y el
# 2 en la DERECHA (vistas desde quien lo lanza); el que quede en medio se come los dos. La Doble guadaña de la
# segadora (29/09, idea suya: "uno por cada lado").
@export var forma_mitades: bool = false
# PERSIGUE A SU PRESA (solo en el mapa, carga de un ENEMIGO con LINEA): al empezar a cargar no pinta la huella
# en el suelo, MARCA A UNO de los tuyos (nunca al de mas aggro si hay otro) y al soltar la linea sale hacia
# donde este entonces. Apartarse no sirve: se evita aturdiendole o metiendo a otro en medio (la linea es de
# forma_solo_primero). El Ensarte de la segadora (29/09).
@export var carga_persigue: bool = false
# ENROSCA (solo en el mapa): si el golpe entra, el que la lanza se queda enroscado en su victima y los dos
# clavados (CombatTactico.empezar_enrosque). El Enrosque del ciempies (29/09).
@export var enrosca: bool = false
# CAPULLO (03/11, la Tejedora de brasas): si el golpe entra, teje un Capullo de ceniza alrededor del golpeado (ver
# CombatEnemigos.poner_capullo).
@export var capullo: bool = false
# (14/12) EL SEÑOR DEL LABERINTO: 1 Encerrona, 2 Pasillos, 3 Pisoton de piedra, 4 Pisoton encauzado (ver tactico/muros_hab.gd).
@export var muro_hab: int = 0
# (14/12) EL REY INMORTAL: 1 centro de los Anillos, 2 su anillo, 3 Espectros, 4 Lanzamiento corto, 5 baston (tactico/rey_hab.gd).
@export var rey_hab: int = 0
# El HUECO de un circulo (px): dentro no pega. El anillo de fuera de los Anillos.
@export var forma_hueco: float = 0.0
# AL SOLTARLA empieza a cargar esta otra, en el mismo sitio (los Anillos: el centro y luego el de fuera).
@export var sigue_con: AbilityData = null
# PEGA (solo en el mapa): si el golpe entra, el que la lanza se queda PEGADO encima de su victima y va con ella a donde
# vaya, chupandole cada turno suyo (CombatTactico.empezar_pegada). El Adherirse del chupasimas (30/09).
@export var pega: bool = false
# VUELVE (solo en el mapa, con 'salta'): acabados los golpes, el que la lanza vuelve de otro salto a donde estaba. El
# Picado del chillon (30/09): "cae, muerde y ya esta otra vez arriba" (CombatTactico.mover_enemigo).
@export var vuelve: bool = false
# LOS TRAMOS BAJAN TAMBIEN LA PROBABILIDAD de sus estados (solo en el mapa, con forma_tramos): cuanto mas lejos, menos
# daño Y menos probable que prenda. El Aleteo cegador de la polilla (30/09, idea del usuario).
@export var tramos_bajan_prob: bool = false
# EL SALTO (solo en el mapa, con CIRCULO): el que la lanza se echa por el aire y cae en el centro de su huella,
# sin quedar encima de nadie. El Reventon del slime y el Aplastamiento del Rey (28/09): "el slime hinchandose
# y saltando sobre los personajes".
@export var salta: bool = false
# CAE ENCIMA (17/12, con 'salta'): cae donde apunta y a los que pilla debajo los echa a un lado (tactico/caer_encima.gd).
# Sin esto, se queda en el hueco libre mas cercano. El Aplastamiento del Rey Slime.
@export var cae_encima: bool = false
# CRITICO DE MAS de esta habilidad, sumado a la probabilidad de siempre (0.3 = +30 puntos).
@export var crit_extra: float = 0.0
# DEFENSA QUE IGNORA DE MAS esta habilidad, sumada a la penetracion del arma (0.2 = un 20% mas de la
# defensa del cuerpo). La Estocada penetrante (24/09, idea suya: "por algo es penetrante").
@export var penetracion_extra: float = 0.0

# REPARTO POR GOLPE (solo ENEMIGOS, multi-golpe a un solo objetivo): cada golpe elige objetivo al
# azar entre TU grupo vivo, en vez de descargarlos todos sobre el mismo. Con 2 golpes pueden caer
# los dos al mismo aliado o uno a cada uno; con más, se reparten. Es distinto del área: no salpica
# a los lados, cada golpe es un impacto pleno sobre quien le toque. No hace nada en las armas del
# jugador (ahi los golpes ya se redirigen al matar). Ver combat.gd._enemy_use_ability.
@export var reparto_por_golpe: bool = false

# REDIRECCIÓN AL MATAR (flurries a un solo objetivo, area_modo NINGUNO): si el objetivo cae y
# aún quedan golpes, en vez de perderlos saltan al siguiente enemigo VIVO y siguen pegando ahí.
# Es la identidad multi-target de las armas de una mano/dagas: nunca desperdician overkill y
# esparcen sus estados (sangrado, aturdido...) al rematar. Solo tiene efecto en multi-golpe.
@export var redirige_al_morir: bool = false


# Estados que aplica al enemigo (Array[StatusApplication], con su prob).
@export var efectos: Array = []
# EL ARBOL de esta ficha (22/11, memoria rangos-magias-y-habilidades): sus nodos (scripts/items/nodo_mejora.gd), que
# la van modificando. Lo monta Mejoras.montar para la pelea con los que haya cogido cada personaje.
@export var arbol: Array = []
# LA POTENCIA DEL NIVEL (24/11, el prestamo): la fijan los nodos con ["presupuesto", parte] y Mejoras la hornea al montar
# (daño x potencia, energia x potencia_coste) y la deja en 1. En la ficha, siempre 1.
@export var potencia: float = 1.0
@export var potencia_coste: float = 1.0
# COMO SE LLAMA SU GOLPE en la ficha de los nodos de su arbol ("de cada tajo", "del salto"): «Daño del salto: 70 % -> 77 %».
# Vacio = «de cada golpe».
@export var golpe_txt: String = ""
# --- LO QUE TOCAN LOS NODOS DE LOS ARBOLES (24/11; memoria empezar-habilidades-24-11) ---
# x la probabilidad base de los estados que le pone al ENEMIGO (Mil cortes de la Rafaga, Herida abierta de la Puñalada).
@export var efectos_prob_mult: float = 1.0
# CARGAS DE MAS por cada estado que le pone al enemigo, y CADA CARGA CON SU TIRADA (Arteria de la Puñalada: 2 cargas, cada
# una con su 90 %). Con 0 va como siempre: una tirada y entran todas sus cargas o ninguna.
@export var efectos_cargas_extra: int = 0
# LOS QUE CAEN A MITAD (Tajos que persiguen): por cada enemigo que tumba esta habilidad, los golpes que le quedan pegan
# este % de MAS (multiplica la habilidad entera), hasta bonus_por_baja_max bajas.
@export var bonus_por_baja: float = 0.0
@export var bonus_por_baja_max: int = 3
# EL REMATE (Remate de la Rafaga): el ULTIMO golpe pega x remate_mult a quien lleve el estado remate_estado (-1 = nada).
@export var remate_estado: int = -1
@export var remate_mult: float = 1.0
# HASTA EL MANGO (Puñalada): sus golpes CRITICOS pegan x esto (multiplica, sobre el critico de siempre).
@export var crit_dano_mult: float = 1.0
# ASESINATO (Puñalada): + este % de daño a enemigos por debajo de vida_baja_umbral de su vida maxima.
@export var bonus_vida_baja: float = 0.0
@export var vida_baja_umbral: float = 0.3
# DESANGRAR (Puñalada): si el golpe le entra y ya lleva este estado (un daño por turno), le inflige YA todo lo que le
# quedaba por hacer (cada carga: su daño por turno x sus turnos) y se lo quita. -1 = nada.
@export var detona_estado: int = -1
# EJECUCION (Puñalada): si derriba a alguien, se recarga al instante (el enfriamiento vuelve a 0).
@export var recarga_al_matar: bool = false
# --- DESAPARECER (24/11, su arbol) ---
# SOMBRA LARGA: turnos de mas de los estados que se pone quien la usa (el Sigilo).
@export var efectos_turnos_extra: int = 0
# Lo que trae su Velo de humo mientras dure (Combatant.sigilo, del estado): PIES EN LA NIEBLA (esquiva), RECARGA EN LAS SOMBRAS (% de
# la energia maxima al empezar cada turno oculto) y SALIR DE LAS SOMBRAS (el primer ataque oculto pega este % de mas).
@export var sigilo_esquiva: float = 0.0
@export var sigilo_energia: float = 0.0
@export var sigilo_golpe: float = 0.0
# DESVIO: los enemigos te olvidan (tu amenaza en sus tablas, a 0) y buscan a otro.
@export var desvia_amenaza: bool = false
# HUMO PARA TODOS: los aliados que pilla su huella tambien quedan en Sigilo estos turnos (0 = nadie).
@export var oculta_aliados_turnos: int = 0
# HUMO ESPESO: deja la nube en el suelo estos turnos (solo en el mapa); el enemigo que empieza su turno dentro se lleva
# nube_estado (la Ceguera) con nube_prob.
@export var nube_turnos: int = 0
@export var nube_estado: int = -1
@export var nube_prob: float = 0.0
# ESCABULLIRSE: tras usarla, quien la usa se mueve hasta esto (solo en el mapa) hacia el sitio de un SEGUNDO clic al
# lanzarla (combat_tactico: _eligiendo_retirada, apunte_mueve, pedir_escabullirse).
@export var se_mueve: float = 0.0
# --- FILO EMPONZOÑADO (24/11, su arbol): lo que lleva la imbuicion que pone (Combatant.imbue_*) ---
@export var imbue_fuerza: float = 1.0        # x la fuerza del veneno (su "daño": la potencia de los nodos va aqui)
@export var imbue_peldano: int = 0           # DOSIS CARGADAS: la escalera de dosis, como la de un arma de mas tier
@export var imbue_comparte_usos: int = 0     # COMPARTIR EL FRASCO: el aliado mas cercano tambien, con estos ataques
@export var imbue_acido: float = 0.0         # ACIDO: cada golpe impregnado que acierta, -esto de defensa (hasta 3, 3 turnos)
@export var imbue_con_sangre: float = 0.0    # PONZOÑA Y SANGRE: envenenado y sangrando, los dos hacen este % de mas
@export var imbue_aviva: bool = false   # (30/11) VENENO VIVO: cada golpe a un envenenado le aviva el veneno (Combatant.avivar_dots)
@export var aviva_dots: bool = false   # (30/11) DESANGRAR: tras el golpe, todos sus DoT le hacen el daño de un turno sin gastarse
@export var rompe_coraza: float = 0.0   # (30/11) CORAZA ROTA (Guardia rota): cada golpe, una carga de -defensa de este valor (hasta 3, 3 t)
@export var marca_detona: float = 0.0   # (30/11) DETONADOR (Señalar el hueco): % de tu ataque que le entra al señalado con cada ataque que recibe
@export var nervio_calambre: float = 0.0   # (30/11) CALAMBRE (Punzada): prob base de que el siguiente golpe lo Aturda (gasta el Nervio tocado)
@export var aviva_mult: float = 1.0   # (30/11) lo que pega de mas el daño AVIVADO por esta habilidad (Desangrar, Reabrir: x1,4)
@export var remate_aviva: bool = false   # (30/11) REABRIR (Rafaga): el ultimo golpe aviva veneno y Sangrado a cada uno que pille
@export var imbue_revienta: bool = false     # TOXINA QUE REVIENTA: al tope de dosis, todo lo que le quedaba de golpe
@export var imbue_senal: float = 0.0         # SEÑAL DEL VENENO: golpe a un envenenado, este % de tu energia maxima
# --- OPORTUNISTA (24/11, su arbol): cambian el estado Oportunista que se pone (0 = lo del catalogo) ---
@export var oport_usos: int = 0              # MAS HUECOS / ENTRAR A FONDO: entradas que tiene
@export var oport_seguimiento: float = 0.0   # ENTRAR A FONDO: el seguimiento, en fraccion de un basico
@export var oport_alcance: float = 0.0       # OJO DE HALCON: hasta donde entra (px en el mapa)
@export var oport_cadena: int = 0            # CRITICO EN CADENA: cada seguimiento que critea, +1 entrada (hasta esto)
@export var oport_oculto: int = 0            # SIN DEJAR RASTRO: tras cada seguimiento, Sigilo estos turnos
@export var oport_energia: float = 0.0       # APROVECHADO: cada seguimiento repone este % de la energia maxima
@export var oport_dual_entero: bool = false  # ENTRAR LOS DOS: con dos armas, el 2o golpe del seguimiento pega entero
# DESEQUILIBRAR (Oportunista) y cualquier otra: el golpe que acierta deja este estado (-1 = nada) con su prob y turnos.
@export var estado_golpe: int = -1
@export var estado_golpe_prob: float = 1.0
@export var estado_golpe_turnos: int = 1
# --- ESTOCADA PENETRANTE (25/11, su arbol) ---
# ENSARTAR: en su linea, cada enemigo detras del primero (por cercania a quien la usa) recibe esto de daño MAS que el
# anterior (0,15: el 2o +15 %, el 3o +30 %...). Solo el daño: la probabilidad de sus estados no sube.
@export var bonus_tras_primero: float = 0.0
# HERIDA QUE SE ABRE: los estados que causa a los ENEMIGOS duran estos turnos de mas (efectos_turnos_extra es para los
# que se pone quien la usa).
@export var efectos_turnos_enemigo: int = 0
# DESEQUILIBRIO: si un golpe es critico, echa atras en la barra de turno a quien lo recibe (CombatPantalla.echar_atras).
@export var retrasa_si_critico: bool = false
# ESTOCADA DOBLE: los golpes despues del primero pegan x esto (0,5 = la segunda punzada a la mitad).
@export var golpe_siguiente_mult: float = 1.0
# --- EN GUARDIA (25/11, su arbol): lo que lleva la postura (Combatant.guardia_*, se quita en salir_de_guardia) ---
# La CAPA de esquiva de la guardia es evasion_bonus (la sube cada nivel) + esto (GUARDIA ALTA).
@export var guardia_capa_extra: float = 0.0
@export var guardia_todos_lados: bool = false   # OJOS EN LA ESPALDA: la guardia cubre tambien por los lados y la espalda
@export var guardia_reto: bool = false          # RETO: al ponerte en guardia, los enemigos de cerca van a por ti
@export var guardia_contra_critico: bool = false  # RIPOSTE PERFECTO: la contra siempre critea
@export var guardia_paso: float = 0.0           # SALIR AL PASO: hasta esto (px) hacia el que no llegas, para devolversela
@export var guardia_respiro: float = 0.0        # RESPIRO: cada golpe esquivado en guardia, este % de tu energia maxima
@export var guardia_paciencia: bool = false     # PACIENCIA: cada golpe esquivado en guardia, una carga de Al acecho
@export var guardia_no_cae: bool = false        # GUARDIA QUE NO CAE: al salir, la mitad de su capa 1 turno (Esquivo)
# Al USAR la habilidad (la postura), te quita tus efectos de mas velocidad (el jefe: para que la guardia dure de verdad).
@export var guardia_quita_prisa: bool = false
# --- PASO LIGERO (25/11, su arbol) ---
# AL COSTADO: la estocada pega este % de mas si le entra de lado o por la espalda (fuera de su frente; solo en el mapa).
@export var extra_costado: float = 0.0
# PASAR CORTANDO: a los que cruzas con el paso (sin contar al de la estocada), un corte de este % (0 = nada).
@export var corte_al_pasar: float = 0.0
# ENCADENAR: tu SIGUIENTE habilidad cuesta este % menos de energia (Combatant.descuento_hab).
@export var descuento_siguiente: float = 0.0
# PASO QUE DESPISTA: al acabar, tu amenaza en la tabla de cada enemigo x esto (0,5 = la mitad). 1 = nada.
@export var amenaza_tras_usar: float = 1.0
# PASO DE GUARDIA: si no le entra a nadie, entras en guardia (la de tu En guardia) SIN frenar tu barra ni quitarte la prisa.
@export var guardia_si_no_golpea: bool = false
# --- PUNZADA AL NERVIO (25/11, su arbol) ---
# TEMBLOR: el Debil que pone baja ademas la probabilidad de critico de quien lo lleva en esto (0,1 = -10 puntos).
@export var debil_quita_critico: float = 0.0
# CLAVADO: si tras el golpe el enemigo queda Lento, esta probabilidad base de Enraizado 1 turno.
@export var enraiza_si_lento: float = 0.0
# CADENA NERVIOSA: salta al enemigo mas cercano al primero (hasta CombatTactico.CADENA_RADIO), con esta escala de daño (y
# la probabilidad de sus estados con ella, como un secundario). 0 = no salta.
@export var salto_cadena: float = 0.0
# SOBRE LO TOCADO: este % de mas a quien ya este Debil o Lento.
@export var extra_si_tocado: float = 0.0
# LEÑA AL CAIDO: la fuerza del estado_golpe (como StatusApplication.mult; 0 = la del catalogo). La Marca, x1,10.
@export var estado_golpe_mult: float = 0.0
# --- AVANCE CUBIERTO (26/11, estoque + rodela, su arbol) ---
# PESO DE LA CARRERA: los golpes de ARMA pegan hasta este % de mas, segun lo que hayas corrido de la linea (entera = todo).
@export var carga_peso_max: float = 0.0
# ABRIRLE LA GUARDIA: al que le entra un golpe de ESCUDO, los de arma que le sigan son criticos seguro.
@export var escudo_abre_critico: bool = false
# RETO: al que le entra, va solo a por ti estos turnos tuyos (te deja provocandole a EL; Combatant.provocar_turnos).
@export var reto_turnos: int = 0
# ESCUDO QUE DEVUELVE: hasta tu siguiente turno, tu escudo devuelve el golpe que paras con esta probabilidad de mas.
@export var escudo_contra_extra: float = 0.0
# LLEGAR CUBIERTO: la guardia que te deja (bloqueo_turnos) te dura estos turnos tuyos de mas.
@export var guardia_turnos_extra: int = 0
# --- LA ESPADA CORTA (26/11, sus arboles) ---
# ROMPER LA GUARDIA / SOBRE LO MARCADO / AL QUE COJEA: los golpes pegan este % de mas a quien ya lleva ESTE estado (-1 = nada).
@export var extra_si_estado: int = -1
@export var extra_si_estado_mult: float = 0.0
# HUECO ABIERTO: esta probabilidad de critico de mas contra quien lleva ESTE estado (-1 = nada).
@export var crit_si_estado: int = -1
@export var crit_si_estado_extra: float = 0.0
# APROVECHAR EL HUECO: por cada enemigo al que le entra el estado de la habilidad (efectos[0]), este % de tu energia maxima.
@export var energia_por_estado: float = 0.0
# PRESTEZA (Cambio de ritmo): al usarla, quien la usa se pone ESTE estado estos turnos (-1 = nada).
@export var estado_propio: int = -1
@export var estado_propio_turnos: int = 2
# A POR EL (Señalar el hueco): mientras le dure la Marca que pone, los compañeros que le peguen recuperan este % de su energia
# maxima por golpe (CombatHabilidades.energia_por_marca).
@export var marca_energia_aliados: float = 0.0
# CAZA (Señalar el hueco): si cae el que marco, la habilidad vuelve a estar lista al instante.
@export var recarga_si_cae_marcado: bool = false
# SEÑALAR DESDE LEJOS: la huella delante (forma_apunte DELANTE) cae estos px mas lejos, sin moverte.
@export var alcance_extra: float = 0.0
# ARRODILLAR (Corte de tendones): al que YA llevaba este estado al golpearle, lo echa atras en la barra de turno (-1 = nada).
@export var retrasa_si_estado: int = -1
# --- LOS GANCHOS DE LA ESPADA CORTA (26/11, el jefe: "builds especificas") ---
# FURIA DE FILO (Doble tajo): por cada enemigo de mas al que le entra, una carga de Furia de filo para quien la usa.
@export var furia_por_enemigo: bool = false
# REMATE EN CRUZ (Doble tajo): si el ULTIMO golpe mata, un golpe mas (al 100 %) al enemigo vivo mas cercano al alcance de la
# habilidad (forma_radio).
@export var golpe_si_mata_ultimo: bool = false
# OJO DE DUELISTA (Señalar el hueco): mientras dure la Marca que pone, quien la puso tiene esta probabilidad de critico de mas
# contra el marcado (StatsMath.resolve_attack).
@export var marca_ojo_critico: float = 0.0
# ORDEN DE ATAQUE (Señalar el hueco): el marcado pierde el sigilo y, mientras le dure la Marca, no le valen las capas de esquiva.
@export var marca_orden: bool = false
# SIN PODER CURARSE (Corte de tendones): al que le pone la Herida profunda, cada cura le hace ESTA fraccion de daño en vez de
# curarle (Combatant.heal).
@export var herida_cura_duele: float = 0.0
# PRESA FACIL (Corte de tendones): a los que deja Lentos, cada enemigo Lento de los cortados da esta prob de critico a todos
# los tuyos contra los Lentos (hasta PRESA_TOPE).
@export var presa_facil: float = 0.0
const PRESA_TOPE := 0.20
# --- LA FUERZA Y LA PROBABILIDAD DE CADA ESTADO, por nodo (25/11: Presteza mayor, Nervio del brazo/pierna, Pulso firme).
# Estado (StatusEffects.Id) -> valor, por encima de lo que diga su StatusApplication (mult = el nivel del estado de stat,
# como StatusApplication.mult; prob = la probabilidad base). Los nodos los juntan con "add" (Mejoras mezcla diccionarios).
@export var efectos_mult_de: Dictionary = {}
@export var efectos_prob_de: Dictionary = {}
# --- LA ESPADA LARGA A DOS MANOS (27/11, el jefe) ---
# CORTE EN CRUZ: los golpes despues del primero, x esto al que ya le entro uno de ESTA habilidad (1.0 = nada).
@export var tras_acierto_mult: float = 1.0
# TAJO ASCENDENTE / CRUZ DEL BUEY: cada golpe que entra echa atras en la barra de turno (como Desequilibrio, sin critico).
@export var retrasa_golpe: bool = false
# LA FORMA DEL BUEY: lo que cambia esta habilidad si la usas desde la Guardia del buey (StatusEffects.Id.GUARDIA_BUEY), en
# el formato de los cambios de un nodo ({campo: [op, valor]}, ver Mejoras._aplicar), y como se llama asi. {} = no tiene.
@export var forma_buey: Dictionary = {}
@export var forma_buey_nombre: String = ""
# GUARDIA DEL BUEY (la postura): al usarla, quien la usa se pone GUARDIA_BUEY (ver CombatHabilidades).
@export var pone_buey: bool = false
# --- LOS ARBOLES DE LA ESPADA LARGA (27/11, cerrados con el jefe) ---
# TODO EL PESO (Tajo pesado, dos manos): gasta hasta esta fraccion MAS de su coste si le sobra energia; la que gasta de mas sube el daño en proporcion, y los 2 turnos siguientes recupera +20 % de energia.
@export var todo_el_peso: float = 0.0
# GOLPE QUE ANIMA (Tajo pesado, escudo): si derriba a alguno, sus compañeros recuperan este % de su energia maxima.
@export var energia_aliados_al_matar: float = 0.0
# ONDA DEL GOLPE (Tajo pesado, dos manos): a los enemigos a salpica_radio px de uno golpeado (y que no golpeo), esta fraccion del daño.
@export var salpica_frac: float = 0.0
@export var salpica_radio: float = 0.0
# GRITO DE VICTORIA (Tajo pesado, escudo): si derriba a alguno, todo tu grupo gana Grito de victoria (+10 % de ataque y de ataque magico, 2 turnos).
@export var grito_victoria: bool = false
# MANO TEMBLOROSA (Tajo desarmante, escudo): al que deja Debil, su punteria baja esta fraccion.
@export var mano_temblorosa: float = 0.0
# PARED (Tajo desarmante, escudo): por cada enemigo que deja Debil, este % de bloqueo de mas hasta su siguiente turno.
@export var pared_bloqueo: float = 0.0
# ABRIR PASO (Tajo desarmante, escudo): tus compañeros hacen este % mas a los que dejo Debil.
@export var abre_paso: float = 0.0
# DESARMADO (Tajo desarmante): al que YA estaba Debil le pone Desarmado (no puede usar sus habilidades de arma).
@export var desarma: bool = false
# CONTRA EL QUE SE CUBRE (Estocada marcial, escudo): este % mas al que esta defendiendo o en guardia.
@export var extra_si_defiende: float = 0.0
# LECCION MARCIAL (Estocada marcial, dos manos): si deja a alguno Vulnerable, tu siguiente Tajo pesado hace este % mas.
@export var leccion_marcial: float = 0.0
# CARGA CONJUNTA (Estocada marcial, escudo): tras la estocada, los compañeros que tengan al objetivo a su alcance le dan un ataque basico.
@export var carga_conjunta: bool = false
# ¡AHORA! (Guardia rota): mientras dure el Aturdido que causa, tus compañeros le hacen este % mas.
@export var aliados_extra_si_estado: float = 0.0
# SEÑAL DE CARGA (Guardia rota): si aturde a alguno, tus compañeros recuperan este % de su energia maxima.
@export var energia_aliados_si_aturde: float = 0.0
# GUARDIA SOLIDA (Guardia rota): mientras dure la guardia en la que te deja, este % de bloqueo de mas.
@export var guardia_bloqueo_extra: float = 0.0
# --- LOS ESCUDOS (30/11, sus arboles; memoria arboles-escudos) ---
# GUARDIA SOLIDA / LLEGAR CUBIERTO / ESCUDO ALTO...: la guardia en la que te deja lleva una CAPA de bloqueo de mas, la de
# tu TAMAÑO de escudo (ShieldData.CAPA_NODO: 10/15/20 %) por esto (0 = nada).
@export var guardia_capa_tamano: float = 0.0
# GUARDIA QUE RECUPERA (Golpe de escudo): en esa guardia, cada golpe que paras te devuelve este % de tu energia maxima,
# hasta GUARDIA_RECUPERA_TOPE veces.
@export var guardia_recupera: float = 0.0
const GUARDIA_RECUPERA_TOPE := 3
# EMBESTIDA (30/11): GANAR LA INICIATIVA = si echa atras al golpeado, tu avanzas este % de tu barra.
@export var avanza_si_retrasa: float = 0.0
# CONTRA LA PARED: si el empujon lo estampa (pared, roca u otro enemigo), queda Aturdido con esta probabilidad (0,95 = el
# techo de siempre). APLASTADO: el estampado se come ademas este % del golpe. CHOQUE EN CADENA: el enemigo contra el que lo
# estampas se come este % del golpe y tira el aturdido de la habilidad.
@export var pared_aturde: float = 0.0
@export var aplastado: float = 0.0
@export var choque_cadena: float = 0.0
# GUARDIA DE CARNE (30/11, su arbol): lo que va DENTRO del estado (extras, ver extras_de_estado). CIERRA: cada golpe que
# encajas te cura este % de tu vida maxima (una vez por enemigo y turno suyo). QUEDA: al acabar conservas este % de la vida
# de mas. CAPA: si defiendes con ella puesta, la capa de tu escudo (ShieldData.CAPA_NODO). PLANTADO: ni empujones ni
# retrasos. AGGRO: te eligen x esto. DEVUELVE: quien te pega se come este % de lo que te ha hecho. SANGRE: +% de ataque por
# golpe encajado (hasta 5). FURIA: al acabar, tu siguiente ataque +% por golpe encajado (hasta +40 %). VIVA: cada turno
# tuyo te curas este % de tu vida maxima.
@export var carne_cierra: float = 0.0
@export var carne_queda: float = 0.0
@export var carne_capa: bool = false
@export var carne_plantado: bool = false
@export var carne_aggro: float = 0.0
@export var carne_devuelve: float = 0.0
@export var carne_sangre: float = 0.0
@export var carne_furia: float = 0.0
@export var carne_viva: float = 0.0
const CARNE_SANGRE_TOPE := 5
# ============================================================
#  LA MAZA (01/12, sus seis arboles con el jefe; memoria arboles-maza)
# ============================================================
# EL MAREO es la barra del Aturdido (Combatant.UMBRAL_CONTROL). MAREO POR GOLPE (Mareo por cargas, Mango que marea): cada
# golpe que entra y NO lo deja aturdido le mete tantas cargas. ECO DEL MAREO: a los de alrededor (no el principal), tantas.
@export var mareo_por_golpe: int = 0
# GOLPE DEMOLEDOR (base, el jefe): el aturdido solo al del CENTRO (el golpe directo); a los de alrededor no.
@export var aturde_solo_principal: bool = false
# APLASTAMIENTO, TRES TIEMPOS: solo el golpe de este indice es de escudo (los demas, de arma). -1 = no manda.
@export var escudo_solo_golpe: int = -1
@export var mareo_secundarios: int = 0
# GOLPE DEMOLEDOR. CONMOCION: el Aturdido que causa, al pasarsele, le deja Lento tantos turnos. RETUMBAR: si aturde al
# principal, los demas de la huella pierden este % de barra. TEMBLOR: los de alrededor, Lento con esta prob. CONTRA EL
# ATURDIDO: +% a los que ya estaban Aturdidos o Lentos. ROMPER LA CORAZA: el principal, este % menos de defensa (Vulnerable de
# esta fuerza) ROMPE_DEF_TURNOS turnos. MAZAZO DE GRACIA: al que este golpe le llena el Mareo, este % mas de su daño.
@export var conmocion: int = 0
@export var retumbar: float = 0.0
@export var lento_secundarios: float = 0.0
@export var extra_si_control: float = 0.0
@export var rompe_def: float = 0.0
const ROMPE_DEF_TURNOS := 2
@export var gracia: float = 0.0
# ROMPEPIERNAS. RODILLA ROTA: al que YA iba Lento, Enraizado 1 turno (con esta prob). PASO TORPE: al que se queda Lento con
# ella, este % menos de barra. PIERNA FLOJA: cada Lento que pone, tantas cargas de Mareo. DERRIBA: al que ya iba Lento, lo
# DERRIBA (3 cargas de su barra). COJERA: cada golpe que entra, una carga de Cojera (toda la pelea).
@export var enraiza_si_ya_lento: float = 0.0
@export var retrasa_si_lento: float = 0.0
@export var mareo_si_lento: int = 0
@export var derriba_si_ya_lento: bool = false
@export var cojera: bool = false
# APLASTAMIENTO. ESCUDAZO QUE MAREA: el golpe de escudo mete tantas cargas de Mareo. ESCUDAZO MULT: el golpe de escudo, x esto.
# AL SUELO CON EL: el escudazo DERRIBA al que ya estaba Aturdido o Lento. CAPA A LOS PEGADOS (Detras de la maza, Muro tras la
# maza): mientras estas cubierto, los compañeros pegados a ti con esta capa de bloqueo. REBOTA: cubierto, al que te pega
# (y se lo paras) este % menos de barra. EXTRA SI DERRIBADO (Rematar en el suelo): +% a los Derribados.
@export var mareo_escudazo: int = 0
@export var escudazo_mult: float = 1.0
@export var derriba_escudazo: bool = false
@export var capa_pegados: float = 0.0
@export var rebota_cubierto: float = 0.0
@export var extra_si_derribado: float = 0.0
# CULATAZO. GOLPE RAPIDO: tras usarla avanzas este % de tu barra. ¡AHORA!: si aturde, el compañero mas lejos de su turno
# avanza este %. ABRIR LA GUARDIA: el siguiente golpe de un compañero contra el no se puede esquivar. MANGO Y A OTRO: si
# aturde, su espera vuelve a 0 (una vez por pelea). TODOS A UNA: su Marca, +% de critico a todo el que le pegue.
@export var avanza_tras_usar: float = 0.0
@export var barra_al_rezagado: float = 0.0
@export var abre_guardia: bool = false
@export var recarga_si_aturde: bool = false
@export var marca_crit: float = 0.0
# GRITO DE ALIENTO (lo que va DENTRO de su Fortaleza, ver extras_de_estado, menos lo que pasa al gritar). Al gritar: CURA
# (% de vida max a cada uno), BARRA (+% de barra a cada uno), RUGIDO (-% de barra a los enemigos del circulo), ENERGIA (% de
# energia max), AGGRO (a ti te eligen x esto GRITO_AGGRO_TURNOS turnos). NO ESTAIS SOLOS: la cura, doble a quien va por
# debajo de la mitad. En la Fortaleza: SIN MIEDO (le quita el Miedo y no le entra), ANIMA (un aturdido tuyo la alarga 1
# turno, UNA vez), GUERRA (+% de aturdir a sus golpes).
@export var grito_cura: float = 0.0
@export var grito_barra: float = 0.0
@export var grito_rugido: float = 0.0
@export var grito_energia: float = 0.0
@export var grito_aggro: float = 0.0
const GRITO_AGGRO_TURNOS := 2
@export var grito_no_solos: bool = false
@export var grito_sin_miedo: bool = false
@export var grito_anima: bool = false
@export var grito_guerra: float = 0.0
# MURO DE ALIADOS (dentro de su Baluarte). CASTIGO: quien pega a un protegido (no a ti) se come un mazazo de este % de tu
# ataque (una vez por enemigo y turno suyo); CASTIGO_MAREO: y tantas cargas de Mareo; OJO: y este % menos de barra; TODOS:
# tambien al que te pega a ti. CAPA: los protegidos, una capa de bloqueo de este %. NO CEDE: ni empujar ni retrasar a los
# protegidos. BRECHA: si uno baja del 30 % de vida, se cura este % (una vez por Muro). HIERRO: +resistencia a estados.
@export var muro_castigo: float = 0.0
@export var muro_castigo_mareo: int = 0
@export var muro_ojo: float = 0.0
@export var muro_castigo_todos: bool = false
@export var muro_capa: float = 0.0
@export var muro_no_cede: bool = false
@export var muro_brecha: float = 0.0
const MURO_BRECHA_UMBRAL := 0.30
@export var muro_hierro: float = 0.0
# ============================================================
#  LAS TRES ARMAS GRANDES (02/12, cerrados con el jefe; memorias arboles-martillo, arboles-hacha, arboles-mandoble). Lo que
#  hacen va en scripts/ui/combat_armas_grandes.gd (CombatArmasGrandes), menos lo que tiene que ir en el Combatant.
# ============================================================
# --- COMUNES ---
# RETRASA A LOS TOCADOS (Barra atras, Onda de choque, Se les va el turno): cada uno al que le entra, este % menos de barra.
@export var retrasa_tocados: float = 0.0
# DERRIBA AL PRINCIPAL (Todos al suelo, Aplastar): al del centro (el nucleo), las cargas de su barra del Derribado (3 = cae).
@export var derriba_principal: bool = false
# AL YA LENTO, CARGAS DE DERRIBADO (Sin pie firme, Caer segado): al que ya iba Lento, tantas cargas de su barra del Derribado.
@export var derribo_si_lento: int = 0
# ROMPE LA DEFENSA A TODOS (Onda que agrieta): como rompe_def, a TODOS los que pilla y estos turnos.
@export var rompe_def_todos: float = 0.0
@export var rompe_def_todos_turnos: int = 2
# LA FUERZA DE LO QUE CAUSA, por estado: el DAÑO por turno x esto (Herida que no cierra: el Sangrado +50 % = 1,5).
@export var efectos_mag_de: Dictionary = {}
# AL ENTRARLE UN ESTADO (el de al_entrar_estado): le pones ESTE otro estos turnos (El miedo debilita: Miedo -> Debil 2; Pierden
# la guardia: Miedo -> Vulnerable 2), y te curas este % de TU vida maxima por cada uno (Alimentarse del miedo: 3 %, Sangre que
# alimenta: 2 % por Sangrado).
@export var al_entrar_estado: int = -1
@export var al_entrar_pone: int = -1
@export var al_entrar_turnos: int = 2
@export var al_entrar_cura: float = 0.0
# --- EL MARTILLO ---
# SUELO TRAICIONERO (Golpe sismico): los que pilla no pueden esquivar hasta que les llegue su turno.
@export var sin_esquiva_hasta_turno: bool = false
# REPLICA (Golpe sismico, Temblor): al empezar tu siguiente turno, este % del golpe a los que sigan dentro de su huella.
@export var replica: float = 0.0
# TEMBLOR QUE SIGUE: el suelo sigue temblando estos turnos tuyos; el enemigo que empieza su turno dentro se lleva este % del
# golpe y el Lento de nuevo.
@export var temblor_sigue_turnos: int = 0
@export var temblor_sigue: float = 0.0
# SEGUNDA ONDA (Temblor): acabado el golpe, otro con el radio x SEGUNDA_ONDA_RADIO, a este % del golpe.
@export var segunda_onda: float = 0.0
const SEGUNDA_ONDA_RADIO := 1.3
# TRAMO EXTRA (Onda expansiva): un tramo MAS, pegado a ti, que pega x esto (los demas siguen como estaban).
@export var tramo_cerca: float = 0.0
# CONTRA LA PARED (Onda expansiva): si el empujon lo estampa, este % mas de su golpe y tantas cargas de Mareo.
@export var pared_extra: float = 0.0
@export var pared_mareo: int = 0
# ABRIR PARA TODOS (Rompecorazas): los pegados al golpeado (a PEGADOS_RADIO de su cuerpo) tiran tambien sus estados, con esta
# parte de la probabilidad.
@export var estados_a_pegados: float = 0.0
const PEGADOS_RADIO := 25.0
# CONTRA EL ACORAZADO (Rompecorazas): + esto x lo que le BLOQUEA su defensa (1 - StatsMath.factor_defensa), hasta ACORAZADO_TOPE.
@export var contra_acorazado: float = 0.0
const ACORAZADO_TOPE := 0.40
# CONTRA EL CAIDO (Martillo de guerra): + este % a los Derribados y a los Aturdidos.
@export var extra_si_caido: float = 0.0
# MIENTRAS CARGAS (Martillo de guerra, Tajo del verdugo; lo mira el Combatant con 'charging'). AGUANTE: este % menos de daño
# recibido. FIRME: y no te mueven. IMPARABLE: cada control que te entra mete una carga menos en su barra (minimo 1). RABIA
# CONTENIDA: + este % por golpe que encajas cargando (hasta CARGA_RABIA_TOPE golpes). SIN AVISO: sin la media barra de retraso
# (empieza a cargar al elegirla). LO VEN VENIR: al empezar a cargar, los de su huella este % menos de barra.
@export var carga_aguante: float = 0.0
@export var carga_firme: bool = false
@export var carga_imparable: bool = false
@export var carga_rabia: float = 0.0
const CARGA_RABIA_TOPE := 5
@export var sin_aviso: bool = false
@export var carga_retrasa: float = 0.0
# --- EL HACHA (su esencia: perder y recuperar vida; nada de lo que te quitas te baja del SUELO_VIDA de tu vida maxima) ---
const SUELO_VIDA := 0.30
# RABIA (Sangre en los ojos y la comun del hacha): mas daño cuanta menos vida te queda, hasta + esto al SUELO_VIDA.
@export var rabia: float = 0.0
# SACRIFICIO / PRECIO DE SANGRE / TODO O NADA: antes de los golpes, te quitas este % de tu vida ACTUAL (sin bajar del suelo).
@export var sacrificio: float = 0.0
# FRENESI (Carniceria): cada golpe que das te quita este % de tu vida actual (sin bajar del suelo).
@export var frenesi: float = 0.0
# FESTIN / NO SE FRENA (Hachazo): si derriba a alguien, te curas este % de tu vida maxima / recuperas este % de su coste.
@export var cura_al_matar: float = 0.0
@export var energia_al_matar: float = 0.0
# EJECUCION (Hachazo): el enemigo normal que se queda por debajo de este % de su vida, cae; a jefes y mutantes, en su lugar,
# EJECUCION_JEFE mas de daño por debajo de ese %.
@export var ejecucion: float = 0.0
const EJECUCION_JEFE := 0.30
# CUANTOS MAS, MEJOR (Carniceria): + este % por cada enemigo de su huella, hasta POR_ENEMIGO_TOPE.
@export var extra_por_enemigo: float = 0.0
const POR_ENEMIGO_TOPE := 0.25
# CONTRA EL QUE SE CURA (Desgarro): + este % a quien ha recibido una cura en sus ultimos CURADO_TURNOS turnos.
@export var extra_si_curado: float = 0.0
const CURADO_TURNOS := 3
# LO QUE PIERDE, LO GANAS (Desgarro): cada turno que sangre su Sangrado, te curas este % de tu vida maxima.
@export var sangre_cura: float = 0.0
# SED DE SANGRE (dentro de su Fortaleza, ver extras_de_estado). CURA: te curas este % del daño que haces. CRITICO: + esto.
# PEOR: la Fortaleza sube hasta esto mas cuanta menos vida te queda (al SUELO_VIDA, todo).
@export var sed_cura: float = 0.0
@export var sed_critico: float = 0.0
@export var sed_peor: float = 0.0
# ESTADO PROPIO CON SU FUERZA (Sangre caliente: Fortaleza +15 % = 1,15). 0 = la del catalogo.
@export var estado_propio_mult: float = 0.0
# --- EL MANDOBLE (su esencia: el IMPULSO; ver Combatant.impulso) ---
# Cuanto IMPULSO suma al usarla (las del mandoble, 1; Grito que llena, 2). 0 = no es del mandoble: no suma y lo vacia.
@export var impulso_suma: int = 0
const IMPULSO_LLENO := 3
# CARGAR EL IMPULSO (Tajo devastador): si le entra a alguien, tanto de mas.
@export var impulso_si_acierta: int = 0
# REMOLINO / RACHA DE SIEGA: si pilla a IMPULSO_ALCANZA o mas, +1.
@export var impulso_si_alcanza: bool = false
const IMPULSO_ALCANZA := 3
# DESCARGAR EL IMPULSO / DESCARGAR EN LA HOJA: gasta TODO el que tengas al usarla, + este % por carga.
@export var descarga_impulso: float = 0.0
# GIRO QUE NO PARA (Molinete): con IMPULSO_GIRO o mas, + este %.
@export var extra_con_impulso: float = 0.0
const IMPULSO_GIRO := 2
# RUGIDO DE RACHA (Grito) / SIN ESPERAR (Verdugo): si ESTA es la que llena la racha, su primer estado entra seguro / sale
# sin cargar.
@export var racha_estado_seguro: bool = false
@export var racha_sin_cargar: bool = false
# COMPROMETIDO (Tajo devastador): si al principal no le entra, pierdes este % de tu barra.
@export var fallo_cuesta_barra: float = 0.0
# CORTE QUE SIGUE (Tajo devastador): si tumba a uno, los de detras en su linea se lo llevan entero (y +1 de Impulso, una vez).
@export var corte_sigue: bool = false
# ACIERTO PARA LA SIGUIENTE (Molinete): tu siguiente HABILIDAD (el basico no lo gasta) con este de precision mas.
@export var acierto_siguiente: float = 0.0
# QUE OS OIGAN (Grito): los compañeros a OIDO_RADIO, este % de barra.
@export var barra_aliados_cerca: float = 0.0
const OIDO_RADIO := 150.0
# SENTENCIA (Verdugo): mas daño cuanta menos vida le queda, hasta + esto por debajo de SENTENCIA_UMBRAL.
@export var sentencia: float = 0.0
const SENTENCIA_UMBRAL := 0.30
# CABEZA FUERA (Verdugo): si derriba a alguien, Miedo con esta prob a los que esten cerca (CombatHabilidades._asustar_cerca).
@export var miedo_al_matar: float = 0.0
# SIEGA QUE SIGUE (Segar): + este % por cada enemigo de su huella que ya sangra, hasta POR_ENEMIGO_TOPE.
@export var extra_por_sangrando: float = 0.0
# ============================================================
#  EL ARCO Y LA BALLESTA (03/12, cerrados con el jefe; memorias arboles-arco y arboles-ballesta). Lo que hacen va en
#  scripts/ui/combat_tiro.gd (CombatTiro), menos lo que tiene que ir en el Combatant, en la pelea o en el mapa.
# ============================================================
# --- EL ARCO (su esencia: las FLECHAS CLAVADAS, la PRESA, la distancia y que no te toquen) ---
# CUANTO MAS LEJOS, PEOR (Disparo cargado): mas daño cuanto mas lejos, hasta + esto al final de su alcance.
@export var extra_lejos: float = 0.0
# PULSO QUIETO (Disparo cargado): + este % si nadie te ha golpeado mientras cargabas (Combatant.carga_golpes).
@export var carga_pulso: float = 0.0
# DESDE LA SOMBRA (Disparo cargado): en Sigilo sale sin cargar (ArmasGrandes.sale_sin_cargar).
@export var sigilo_sin_cargar: bool = false
# CLAVADO A LA PARED (Disparo cargado): si su empujon lo estampa, Enraizado estos turnos (CombatHabilidades._estampar).
@export var pared_enraiza: int = 0
# TODOS LO VEN (Disparo cargado): mientras cargas, el primero de su linea queda Señalado: tus compañeros le hacen + este %.
@export var senala: float = 0.0
# NO SE PARA (Disparo cargado): si derriba al primero, la flecha sigue ENTERA hasta el siguiente de la linea, y asi mientras mate.
@export var sigue_si_mata: bool = false
# SIGUE LLOVIENDO / SUELO DE FLECHAS (Lluvia): donde cayo se queda una zona estos turnos tuyos: al enemigo que empieza su turno
# dentro le cae otra flecha / los enemigos que andan desde dentro llegan la mitad de lejos (ZONA_FRENA).
@export var lluvia_turnos: int = 0
@export var zona_frena_turnos: int = 0
const ZONA_FRENA := 0.5
# OS VEN EL BULTO (Lluvia): los que toca quedan A la vista: tus compañeros, + esta probabilidad de critico contra ellos.
@export var vista_critico: float = 0.0
# LO QUE PEGAN LOS GOLPES DE MAS de golpes_si_uno (Todas para ti al 50 %, Los tres al mismo al 30 %).
@export var golpes_si_uno_mult: float = 1.0
# ERIZO (Lluvia): + este % por cada flecha que YA llevara clavada.
@export var extra_por_clavada: float = 0.0
# EL TOPE de bonus_tras_primero (Ensartados): 0 = sin tope.
@export var bonus_tras_tope: float = 0.0
# HUECO EN LA CORAZA (Disparo perforante): ignora este % de su defensa por flecha clavada (no las gasta).
@export var pen_por_clavada: float = 0.0
# ARRANCARLAS (Disparo perforante): le quita todas las flechas clavadas y, por cada una, este % de tu energia maxima (Vuelven al
# carcaj, hasta ARRANCA_ENERGIA_TOPE entre todos) y/o + este % a este golpe (Arrancar de cuajo).
@export var arranca_energia: float = 0.0
const ARRANCA_ENERGIA_TOPE := 0.12
@export var arranca_extra: float = 0.0
# LA PRESA (Flecha clavadora): marca al que golpea (estado PRESA). Cuando un compañero lo golpea en su turno, le sueltas una flecha
# a este % de tu basico (una por accion, hasta tantas flechas). BARRA: cada una le quita este % de barra. SALTA: si cae, la marca
# pasa al mas cercano con las que quedaban.
@export var presa_flechas: int = 0
@export var presa_pct: float = 0.0
@export var presa_barra: float = 0.0
@export var presa_salta: bool = false
# BLANCO FACIL (Flecha clavadora, dentro de su Enraizado): no esquiva tus flechas y + esta probabilidad de critico contra el.
@export var clav_facil: float = 0.0
# AL QUE NO SE MUEVE (Flecha clavadora): + este % al que ya estaba Enraizado o Lento.
@export var extra_si_parado: float = 0.0
# PATADA DE SALIDA (Salto atras): al saltar, empuja tantos px al enemigo que tengas pegado (a PEGADOS_RADIO).
@export var patada: float = 0.0
# AL QUE TE PERSIGUE (Salto atras): + este % al que tenias pegado antes de saltar.
@export var extra_si_pegado: float = 0.0
# TOMAR DISTANCIA (Salto atras): tu siguiente habilidad, hasta + este % segun lo lejos que quedes del enemigo mas cercano (entero a
# HUIDA_LEJOS px).
@export var extra_por_huida: float = 0.0
const HUIDA_LEJOS := 160.0
# DOS CUERDAS (Salto atras): sus flechas van a los DOS mas cercanos que te queden a tiro (si solo hay uno, las dos a el).
@export var paso_dos: bool = false
# --- LA BALLESTA (su esencia: el DETONADOR, PLANTADO y ABRIR LA CORAZA) ---
# PLANTADO = no te has movido en tu turno (CombatTiro.fijar_quieto; con Un paso de margen, sin salir del circulo pequeño).
# EL ULTIMO PAGA (Virote pesado): + este % al ultimo de los que atraviesa (si son dos o mas).
@export var extra_ultimo: float = 0.0
# PIE EN EL ESTRIBO (Virote pesado): cuesta este % menos de energia si no te has movido.
@export var coste_quieto: float = 0.0
# ABRIR LA CORAZA (Agujero para todos, Todos por el agujero): a cada uno que golpea, tantas cargas de Coraza abierta.
@export var abre_coraza: int = 0
# PLANTADO (Virote pesado): + este % si no te has movido. TODO PARA UNO: + este % si solo pilla a uno.
@export var extra_si_quieto: float = 0.0
@export var extra_si_uno: float = 0.0
# POR EL MISMO AGUJERO (Virote pesado): + este % por carga de Coraza abierta que ya llevara, sin gastarlas. REVENTAR LA CORAZA
# (Perno): igual, pero las gasta.
@export var extra_por_coraza: float = 0.0
@export var revienta_coraza: float = 0.0
# EL DETONADOR (Virote de clavo): deja un virote que estalla con el siguiente golpe que reciba, de quien sea, o al acabarse: este %
# de tu ataque a el y a los enemigos a 'radio' px, y empuja a todos los de ahi, compañeros tambien (a estos sin daño). CORAZA:
# abre la coraza a los que pilla. CADENA: si derriba a alguien, ese tambien estalla con este % de la fuerza (una vez).
@export var deto_dano: float = 0.0
@export var deto_radio: float = 40.0
@export var deto_empuje: float = 40.0
@export var deto_coraza: bool = false
@export var deto_cadena: float = 0.0
# LO DEJA TIESO (Virote de clavo, dentro de su Enraizado): tus disparos le hacen + este %. DE UN TIRON: al acabarsele, recibe de
# golpe el Sangrado que le quedaba. MOVERSE VA A DOLER (estado GARFIOS): mientras sangre, moverse le cuesta este % de tu ataque.
@export var clav_tieso: float = 0.0
@export var clav_tiron: bool = false
const TIRON_SANGRA := 2   # y su Sangrado dura estos turnos mas (si no, se acababa antes que el Enraizado)
@export var clav_garfio: float = 0.0
# CONTRA EL QUE PREPARA (Perno): + este % a quien esta cargando un ataque o recitando.
@export var extra_si_prepara: float = 0.0
# BOLA DE BOLERA (Perno): si lo estampa contra otro, este % del golpe a los dos y al otro lo empuja BOLERA_EMPUJE px.
@export var bola_bolera: float = 0.0
const BOLERA_EMPUJE := 30.0
# A BOCAJARRO (Perno): mas daño cuanto mas cerca, hasta + esto pegado a ti. CABEZA DE PLOMO: si no te has movido, tantas cargas de
# Mareo. AFIANZAR: hasta tu turno, ni te empujan ni te retrasan.
@export var extra_cerca: float = 0.0
@export var mareo_quieto: int = 0
@export var afianza: bool = false
# DE CERCA, PEOR (Andanada): + este % a los de la mitad de cerca de su huella. SEGUNDA ANDANADA: si no te has movido, se repite con
# este % del daño.
@export var extra_mitad: float = 0.0
@export var repite_quieto: float = 0.0
# EL NIDO (Recarga rapida, dentro de su Presteza). MARGEN: el circulo pequeño en el que moverte no cuenta, en px. PIES: este %
# menos de daño recibido plantado. RAICES: plantado, ni te empujan ni te retrasan. FIRME: + este % a tus disparos por turno seguido
# plantado (hasta FIRME_TOPE turnos). TENGO: al primero que se te pegue, un virote a este % de tu basico y TENGO_EMPUJE px.
@export var nido_margen: float = 0.0
# (25/12, el jefe) TURNO EXTRA y ADELANTO, que son distintos (scripts/ui/pantalla/turno_extra.gd): turnos_extra = vuelve a
# actuar justo despues SIN tocar su barra (la Recarga rapida); adelanta_barra = su barra sube este tanto (1,0 = le toca ya).
@export var turnos_extra: int = 0
@export var adelanta_barra: float = 0.0
@export var nido_pies: float = 0.0
@export var nido_raices: bool = false
@export var nido_firme: float = 0.0
const FIRME_TOPE := 3
@export var nido_tengo: float = 0.0
const TENGO_EMPUJE := 30.0
# AL USARLA PLANTADO (Recarga rapida): APROVECHAR EL PARON, este % de tu energia maxima; NIDO PREPARADO, la Presteza tantos turnos mas.
@export var energia_quieto: float = 0.0
@export var nido_turnos: int = 0
# TODOS A UNA (Recarga rapida): tu Presteza, estos turnos a los compañeros a ALIADOS_CERCA px. SACUDIRSE: te quita Lento y Enraizado.
@export var presteza_aliados: int = 0
const ALIADOS_CERCA := 80.0
@export var quita_lentos: bool = false
# POSTURA DE RODELA (30/11, su arbol). En la contra de la postura: ATURDE (prob) y DESEQUILIBRA (-% de barra). Al esquivar en
# ella: BAILA (+% de tu barra) y SE APARTA (px del que te atacaba). LEE EL GOLPE: tras esquivar o parar, +% de critico tu
# siguiente turno. BARATA: si nadie te ha tocado, al acabar te devuelve este % de su coste. LARGA: dura N acciones tuyas mas.
@export var guardia_contra_aturde: float = 0.0
@export var guardia_contra_retrasa: float = 0.0
@export var guardia_baila: float = 0.0
@export var guardia_aparta: float = 0.0
@export var guardia_lee: float = 0.0
@export var postura_barata: float = 0.0
@export var postura_larga: int = 0
# COBERTURA (30/11, su arbol; el estado AL ABRIGO). CARGAS: cada cubierto tantas; cada golpe que le llega gasta una y se
# encuentra la capa de tu escudo. ANIMA: energia por carga gastada. ULTIMA: cura al gastar la ultima. DEF: la defensa del
# estado (1,25 de serie; Baluarte fuerte). JUNTOS: +% de defensa por compañero dentro (hasta 3). LIMPIA: estados malos a cada
# cubierto. DETRAS: a ti te eligen x esto mientras dura. FILAS: al acabarse, cada cubierto en guardia hasta su turno.
@export var abrigo_cargas: int = 0
@export var abrigo_anima: float = 0.0
@export var abrigo_ultima: float = 0.0
@export var abrigo_def: float = 0.0
@export var abrigo_juntos: float = 0.0
@export var abrigo_limpia: int = 0
@export var abrigo_detras: float = 0.0
@export var abrigo_filas: bool = false
const ABRIGO_JUNTOS_TOPE := 3
# ESCOLTA (30/11, su arbol; dentro del estado ESCOLTA). PCT: lo que pega cada entrada (0,75 de serie). USOS: entradas (5).
# RECIBE: % de lo que le hacen al escoltado que encajas tu. GUARDIA: si defiendes, el escoltado para con media capa tuya.
# ANIMA: energia por golpe encajado por el. TIERRA: bajo el 30 %, el siguiente golpe entero a ti (una vez). REMATE: +% si su
# ataque deja un estado malo. DOBLE: tras sus habilidades, dos entradas. DOS: los dos +% al recien golpeado, hasta tu turno.
# JURA: si cae, la Promesa rota.
@export var esc_pct: float = 0.0
@export var esc_usos: int = 0
@export var esc_recibe: float = 0.0
@export var esc_guardia: bool = false
@export var esc_anima: float = 0.0
@export var esc_tierra: bool = false
@export var esc_remate: float = 0.0
@export var esc_doble: bool = false
@export var esc_dos: float = 0.0
@export var esc_jura: bool = false
const ESC_TIERRA_VIDA := 0.30
# MURO (30/11, su arbol). CORAZA: cargas del estado CORAZA ALZADA y el % de cada una; REHACE: +1 por turno tuyo; PINCHOS: %
# de tu defensa al que gasta una. DOS: cubres a dos. RELEVO: al acabarse o romperse, Baluarte 2 t a los cubiertos. INAMOVIBLE:
# mientras cubres, ni empujones ni retrasos. NO CAE: mientras cubres, el golpe que te tumbaria te deja a 1 (una vez).
@export var muro_coraza_cargas: int = 0
@export var muro_coraza_v: float = 0.0
@export var por_nivel: float = 0.0   # (10/12) +1 % por nivel de mas (habilidad_por_nivel.gd)
@export var muro_rehace: bool = false
@export var muro_pinchos: float = 0.0
@export var muro_dos: bool = false
@export var muro_relevo: bool = false
@export var muro_inamovible: bool = false
@export var muro_no_cae: bool = false
# PROVOCACION (30/11, su arbol). Mientras provocas, a quien te pega: CASTIGO (% de tu defensa, una vez por enemigo y turno),
# ESPINAS (prob de Debil 2 t), SIN ESCAPATORIA (-% de su barra); y a ti IRA (+% a tu siguiente ataque por golpe, hasta
# PROV_IRA_TOPE). PESO: lo que inclina (4 de serie). DUELO: a UNO solo, con el estado RETADO (ENTRE: tu le pegas +%; MIRADA:
# el pega -%).
@export var prov_castigo: float = 0.0
@export var prov_ira: float = 0.0
@export var prov_espinas: float = 0.0
@export var prov_escapa: float = 0.0
@export var prov_peso: float = 0.0
@export var duelo: bool = false
@export var duelo_entre: float = 0.0
@export var duelo_mirada: float = 0.0
const PROV_IRA_TOPE := 0.25
const CARNE_FURIA_TOPE := 0.40
# CUBRIR AL DE AL LADO (Guardia rota): mientras dure su guardia, los golpes al compañero pegado a ti los encajas tu.
@export var cubre_al_lado: bool = false
# CONTRA EL GRANDE (Media espada): este % mas a jefes, mutantes y enemigos grandes.
@export var extra_contra_grandes: float = 0.0
# ATRAVESAR (Media espada): ademas del primero, al SIGUIENTE de la linea (solo a uno mas) con esta fraccion del daño.
@export var atraviesa_uno: float = 0.0
# HERIDA EN CRUZ (Corte en cruz): su estado_golpe solo lo tira el golpe que entra al que ya se llevo uno de esta habilidad.
@export var estado_golpe_tras_acierto: bool = false
# INERCIA (Corte en cruz): por cada enemigo al que le entran los dos tajos, tu siguiente ataque este % mas (hasta 5 veces).
@export var inercia: float = 0.0
# BUEY FIRME: en la postura ya no recibes mas daño.
@export var buey_firme: bool = false
# BUEY VIGILANTE: en la postura, este % de esquiva de mas.
@export var buey_esquiva: float = 0.0
# PACIENCIA DEL BUEY: cada golpe que encajas en la postura, tu forma del buey este % mas (hasta 3).
@export var buey_paciencia: float = 0.0
# MIRADA DEL BUEY: al ponerte, esta prob. de Miedo 1 turno a los enemigos de cerca.
@export var buey_mirada: float = 0.0
# PESO DEL BUEY: tu forma del buey cuesta este % menos.
@export var buey_coste: float = 0.0
# HOJA QUE CAE: tu forma del buey hace este % de su daño a los pegados al objetivo.
@export var buey_salpica: float = 0.0
# BUEY DOBLE: la postura vale para tantas habilidades seguidas (0 = una).
@export var buey_usos: int = 0
# BALUARTE A TODOS: el Juramento tambien a los tuyos del circulo.
@export var juramento_a_todos: bool = false
# BALUARTE FUERTE: la defensa del Juramento (0 = la del catalogo).
@export var juramento_def: float = 0.0
# FIRMES: con el Juramento, no pueden quedar Aturdidos.
@export var juramento_firmes: bool = false
# CERRAR FILAS: por cada compañero en el circulo, este % de defensa de mas para ti.
@export var juramento_filas: float = 0.0
# AGUANTE: cada golpe que encajas con el Juramento, este % de tu energia maxima.
@export var juramento_aguante: float = 0.0
# RESPIRO: los del circulo se curan este % de su vida maxima.
@export var juramento_cura: float = 0.0
# LIMPIAR: quita tantos estados malos a cada uno del circulo.
@export var juramento_limpia: int = 0
# PIEL DE HIERRO: con el Juramento, los estados que te ponen duran 1 turno menos (nunca menos de 1).
@export var juramento_piel: bool = false
# ¡A POR ELLOS!: la Voz de mando da tambien este % de ataque y de ataque magico.
@export var voz_ataque: float = 0.0
# LIDERAZGO: por cada compañero que recibe la Voz, tus golpes hacen este % de mas como daño verdadero.
@export var voz_liderazgo: float = 0.0
# ¡POR LOS HUECOS!: con la Voz, ignoran este % de la defensa.
@export var voz_penetra: float = 0.0
# ¡ARRIBA!: quita un estado malo al azar a cada uno.
@export var voz_limpia: bool = false
# BANDERA: los compañeros cerca de ti se llevan la mitad de tu Liderazgo.
@export var voz_bandera: bool = false
# VOZ QUE ASUSTA: esta prob. de Miedo 1 turno a los enemigos de cerca.
@export var voz_miedo: float = 0.0
# AL MAS LENTO: el compañero con la barra mas atrasada avanza esta fraccion.
@export var voz_al_lento: float = 0.0
# ORDEN RAPIDA: tu siguiente turno llega esta fraccion antes.
@export var orden_rapida: float = 0.0

# (26/11) LA FUERZA DE CADA STAT de su estado con nombre propio que junta varios (Nervio tocado: {"atk_mult": 0.65} = Nervio
# del brazo). Va a Instance.extras como "m_<stat>".
@export var estado_stat_mult: Dictionary = {}
# --- COMPARTIDAS DEL ESTOQUE (25/11: Fintas, Danza de acero, Paso ligero...) ---
# BUSCAR EL HUECO / COMPAS: cada golpe pega esto MAS que el anterior (0,1: el 2o +10 %, el 3o +20 %...).
@export var golpe_creciente: float = 0.0
# ULTIMA ESTOCADA / REMATE DEL BAILE: el ULTIMO golpe pega x esto (a quien sea; Remate de la Rafaga pide un estado).
@export var ultimo_golpe_mult: float = 1.0
# ACOSO (Fintas): con UN solo enemigo en la huella, estos golpes de mas.
@export var golpes_si_uno: int = 0
# NINGUNO SE LIBRA (Fintas): por lo menos un golpe a cada uno de los que pilla (golpes = max(golpes, enemigos)).
@export var golpe_a_cada_uno: bool = false
# FINTA ENGAÑOSA: estado_golpe solo al PRINCIPAL (al primero), no a cada uno que toca.
@export var estado_golpe_solo_principal: bool = false
# HERIDA EN CRUZ (Danza de acero): al ULTIMO que golpea (si sigue en pie) este estado estos turnos (-1 = nada).
@export var estado_al_ultimo: int = -1
@export var estado_al_ultimo_turnos: int = 2
# SIN GUARDIA (Danza de acero): a los que les entra, se les quita la guardia, el Defender y el Baluarte.
@export var quita_guardia: bool = false
# LA ENERGIA que devuelve, en % de la maxima de quien la usa: RESPIRACION (por cada golpe critico), BAILE QUE ALIMENTA
# (por cada enemigo distinto al que le entra) y RECOBRAR ALIENTO (si no le entra a nadie).
@export var energia_por_critico: float = 0.0
@export var energia_por_enemigo: float = 0.0
@export var energia_sin_golpe: float = 0.0
# BAILAR ESQUIVANDO / ESQUIVA EN EL PASO: al acabar, una CAPA de esquiva de esto (segunda tirada si el golpe pasa tu
# esquiva normal, como la de En guardia) estos turnos: el estado Esquivo (Combatant.capas_esquiva).
@export var capa_esquiva: float = 0.0
@export var capa_esquiva_turnos: int = 1
# ENTRAR BAILANDO (Rafaga): antes de golpear se acerca hasta esto hacia donde apunta, y su huella sale de alli (solo en
# el mapa; combat_tactico.pies_tras_acercarse / pedir_acercarse).
@export var acercarse: float = 0.0
# true  -> se tiran en CADA golpe que acierta (Ráfaga: cada tajo 40% de sangrado ->
#          mas golpes = mas sangrado, cada hit con su tirada, mas realista).
# false -> UNA sola tirada tras la habilidad si conecto algo (golpe de escudo: 1 stun).
@export var efectos_por_golpe: bool = false

# Activa la GUARDIA (Defender) durante N turnos tras usarla (golpe de escudo).
@export var bloqueo_turnos: int = 0

# MANÁ FIJO que RECUPERA al usarla (0 = ninguno). Una habilidad de PURA UTILIDAD (sin
# daño) se marca con dano_mult = 0: no golpea, solo su efecto.
@export var mana_gain: float = 0.0
# Y en % del mana MAXIMO, una vez por uso si algun golpe CONECTA (23/11: el Bastonazo, 0,08, el doble que el basico del
# baston: lo pagas con energia).
@export var mana_gain_pct: float = 0.0

# CONVERSION energía->maná (LEGACY, ya no lo usa Canalizar; reemplazado por foco_cargas): si
# > 0, la habilidad GASTA TODA la energía y da 1 de maná por cada 'energia_a_mana'. Se deja
# por si alguna habilidad futura quiere el modelo de conversion directa.
@export var energia_a_mana: float = 0.0

# FOCO ARCANO (Canalización reworkeada, KAN-56/57): si > 0, la habilidad NO da maná; concede
# N CARGAS de Foco arcano (Combatant.foco_cargas). Cada hechizo ofensivo gasta 1 carga y pega
# +30%. No se puede volver a usar mientras te queden cargas (recuperacion por hechizos, no
# por turnos). Utilitaria: dano_mult = 0. Coste alto de energia (es una jugada de pico).
@export var foco_cargas: int = 0

# ATAQUE DE CARGA (telegrafiado): N > 0 = la habilidad NO pega el turno que la anuncia;
# se "carga" durante N turnos (el enemigo pierde esos turnos preparandola) y se dispara al
# terminar. Te da margen para defender, curarte o interrumpirla ATURDIENDO al enemigo (un
# stun cancela la carga). Pensada para golpes MUY fuertes (dano_mult alto). Solo la usan los
# enemigos de momento (el jugador no tiene cargas). 0 = ataque instantaneo normal.
@export var carga_turnos: int = 0

# INVOCACION (Rey Slime, jefe piso 6): habilidad que mete slimes VIVOS en el combate en curso.
# invoca_cantidad > 0 la marca como "de invocacion" (como dano_mult marca las de daño); es de pura
# utilidad (dano_mult = 0). invoca_pool = EnemyData entre los que elige al azar cada slime que saca.
# Suele ir telegrafiada (carga_turnos) para dar contrajuego. Ver combat.gd._invocar_slime.
@export var invoca_pool: Array = []      # Array[EnemyData]; vacio = no invoca nada
@export var invoca_cantidad: int = 0     # cuantos slimes por lanzamiento (el Rey saca 2)
# LA LLAMADA (31/10, los mutantes del rey rata): esta habilidad (el Chillido) trae a la camada SI quien la usa tiene
# Llamada (Combatant.llamada_max > 0; el rey rata normal no). Ver CombatEnemigos._llamada.
@export var llama_camada: bool = false
# LOS COLMILLOS QUE SE ROMPEN (31/10, la Cornada de cristal de los mutantes del jabali): al usarla, a quien la usa se
# le parten los colmillos (StatusEffects.Id.COLMILLOS_ROTOS, 'rompe_colmillos' turnos suyos) y, mientras los tenga
# rotos, en su lugar usa 'rota' (la de los muñones). Ver CombatEnemigos._enemy_use_ability.
@export var rompe_colmillos: int = 0
@export var rota: AbilityData = null

# --- HUELLA: para las de CUERPO QUE CAE ------------------------------------------------------
# El area normal es "el objetivo y sus vecinos". Para un bicho que se deja caer eso no vale: lo que
# manda es DONDE ATERRIZA y CUANTO MIDE. Cayendo pegado al borde de la fila tapa a tres (media
# huella se pierde fuera); cayendo centrado los tapa a los cuatro.
#
# area_centrada = la huella no cae sobre el objetivo, sino CENTRADA en el grupo vivo. Es lo del
# Aplastamiento del Rey: es tan grande que da igual a quien mirase, cae en medio y los pilla a
# todos. El Reventon del slime comun NO la lleva: es pequeño y cae donde cae.
@export var area_centrada: bool = false

# COMO SE REPARTE el daño segun A CUANTOS alcanza. Una entrada por numero de alcanzados: la de
# indice 0 es para cuando alcanza a 1, la de indice 1 para 2, etc. Cada entrada es un Array de
# fracciones, de MAS a MENOS, que se reparten por cercania al centro de la huella.
#
# Existe porque "100% al principal y 50% a todos los demas" hace pequeño a un bicho enorme: si el
# Rey te cae encima a ti y a otro, a los dos os tiene que aplastar igual. La tabla del Rey es
# [[1.0], [1.0, 1.0], [1.0, 0.8, 0.8], [1.0, 1.0, 0.5, 0.5]]: con dos, los dos al 100%; con cuatro,
# el 100% para los dos que le caen mas cerca.
#
# VACIO = se comporta como siempre (area_secundario para todos los que no son el principal), asi que
# ninguna otra habilidad del juego cambia por esto.
@export var area_escalas: Array = []


# --- COMO SE VE (solo presentacion; no toca una sola cuenta) ----------------------------------
# QUE DIBUJO lleva esta habilidad. -1 = lo de siempre (la tarjeta embiste, CombatFX.Estilo.MELEE);
# cualquier otro valor es un CombatFX.Estilo.
#
# Existe porque TODOS los ataques enemigos se veian igual: daba lo mismo que te escupieran acido,
# que te cayera un slime encima o que te barriera una marea, era el mismo empujon de tarjeta. La
# maquinaria de dibujos ya estaba montada (CapaHechizos) pero solo la usaban los hechizos del
# jugador; esto es lo que deja que un bicho pida la suya.
# EL COLOR no se pide aqui: lo decide combat.gd._color_golpe. Manda el elemento si lo hay y, si no,
# el color del propio bicho. Con eso los slimes ya atacan de su color (ninguno lleva elemento salvo
# el de fuego, que es naranja de todas formas) sin necesidad de un campo aparte -- y sobre todo sin
# tener que mandarlo por red, porque el espejo deriva el mismo color de su propio Combatant.
@export var fx_estilo: int = -1

# QUE HACE EL CUERPO del que ataca. Hermano de fx_estilo: aquel dice que se DIBUJA, este dice como se
# MUEVE el bicho. Son cosas distintas y hasta ahora solo existia la primera, asi que un mordisco, una
# embestida y un aplastamiento eran el mismo empujoncito de 26 px.
#
#   AUTO      lo de siempre: un paso adelante si el estilo es cuerpo a cuerpo, y quieto si no. Es el
#             valor por defecto A PROPOSITO -- asi las ~70 habilidades que ya existen y todo el
#             camino del jugador siguen viendose exactamente igual sin tocar un solo .tres.
#   QUIETO    no se mueve nada (lo que sale de el ya viaja solo: escupitajos, auras).
#   EN_SITIO  hace el gesto de atacar, UNA VEZ POR GOLPE, pero sin ir a por nadie. Es lo que pide el
#             Frenesi de dentelladas: muerde seis veces desde su puesto. Con el paso de siempre se
#             teletransportaba a cada victima, que es lo que se veia raro.
#   PASO      el empujon de 26 px hacia la victima.
#   VIAJE     va HASTA la victima y vuelve (la Embestida del jabali).
#   SALTO     coge aire, se infla hasta cubrir a los que va a golpear, salta y cae encima
#             (el Aplastamiento del Rey Slime).
#   ATRAVESAR reservado: cruzar la fila golpeando a varios de paso (la Embestida acorazada, que
#             todavia no tiene sprite). Declarado para que el diseño lo admita; sin implementar.
#
# Los gestos que SUSTITUYEN al dibujo de su estilo son SALTO y ATRAVESAR: ahi lo que te golpea es el
# cuerpo, asi que pintar ademas el efecto seria contar el mismo golpe dos veces. Los demas conviven
# con el suyo -- los mordiscos del Frenesi siguen saliendo igual.
enum Gesto { AUTO = -1, QUIETO, EN_SITIO, PASO, VIAJE, SALTO, ATRAVESAR }
@export var gesto: int = Gesto.AUTO

# QUE ANIMACION del bicho se reproduce al hacerlo. Vacio = "embestida", que es el gesto de atacar
# que tienen todos. Se pide por nombre porque hay habilidades que necesitan la SUYA: el Rey Slime
# coge aire antes de saltar ("inflar"), el trent clava los brazos en el suelo antes de que broten
# las raices ("raices"). El nombre es el de la animacion en el generador del bicho, sin la
# direccion (el "_0" lo pone el combate segun hacia donde mire).
#
# Si el bicho no tiene esa animacion se cae a su embestida, asi que pedir una que no existe no
# rompe nada: simplemente ataca como siempre.
#
# EN CADENA (28/09, los slimes en el mapa): "hinchado>aplaston>deshincharse". La primera se ajusta al
# gesto; las demas salen detras, cada una a su ritmo. Va en el mismo nombre para que viaje por red tal
# cual en el paquete de impactos. En la fila (la tarjeta) solo cuenta la primera.
@export var fx_anim: StringName = &""
# LO QUE HACE SU CUERPO MIENTRAS CARGA (solo en el mapa): cadena como la de arriba y la ULTIMA se
# queda en bucle hasta que suelta ("inflar>hinchado" en el Reventon). Vacio = nada, como siempre.
# Lo lee el combate mirando 'charging', que ya viaja al espejo: no hace falta mandar nada mas.
@export var fx_anim_carga: StringName = &""
# Y si le INTERRUMPEN la carga (aturdido): el Reventon se deshincha. Vacio = vuelve a reposo.
@export var fx_anim_interrumpe: StringName = &""
# EL DIBUJO EN EL MAPA si es otro que el de la fila (-1 = el mismo, fx_estilo). Los slimes (28/09): en la fila el
# escupitajo es su ESCUPITAJO de tarjeta; en el mapa, SLIME_ESCUPE sobre el cuerpo. Solo lo lee el mapa.
@export var fx_estilo_mapa: int = -1

# QUE TE ECHAS TU ENCIMA, aparte de lo que le hagas al enemigo. -1 = nada.
#
# Existe porque hay habilidades que hacen LAS DOS COSAS: el Voto de guardia pega un tajo Y te deja
# en guardia. Con un solo campo no salia: el dibujo de una habilidad que hace daño se pinta sobre el
# OBJETIVO, asi que poniendole aqui la postura defensiva, el escudo aparecia sobre el bicho -- como
# si le estuvieras pegando con el escudo en vez de cubrirte tu.
#
# La lista CombatFX.SOBRE_SI_MISMO no basta: solo la mira _fx_adorno, que es la ruta de las que NO
# hacen daño. Estas si lo hacen.
#
# El dibujo sale al FINAL de la accion (ver _fx_sobre_mi en combat.gd), que es el orden que se lee:
# primero pegas, y despues te cubres.
@export var fx_sobre_mi: int = -1

# COOLDOWN (KAN-57): turnos que debes ESPERAR para volver a usarla. 0 = sin cooldown
# (usable cada turno). N = tras usarla, no vuelve a estar disponible hasta N turnos
# tuyos despues. El estado (turnos restantes) vive en el Combatant, no aqui (recurso
# compartido). Junto al coste, convierte las habilidades en jugadas de COMPROMISO.
@export var cooldown: int = 0

# true -> tecnica de ARMA + ESCUDO: solo aparece en el loadout si llevas un ESCUDO
# equipado (Game filtra estas si equipped_off no es ShieldData). Ej: la espada larga,
# que se combina a menudo con escudo, trae "Guardia rota" (bash + tajo + guardia).
@export var requiere_escudo: bool = false

# true -> tecnica de UNA MANO LIBRE: solo aparece si la mano secundaria esta VACIA o lleva
# una VARITA (WandData, que no pesa ni estorba). Inverso de requiere_escudo. Ej: el estoque,
# que trae "En guardia" (postura de contraataque de duelo). Game la filtra en el loadout.
@export var requiere_off_libre: bool = false
# QUE ESCUDOS VALEN (26/11, el jefe: "estoque con rodela; la espada larga, mediano; la maza, mediano y grande"), por
# ShieldData.Tamano. Con requiere_escudo: solo con estos (vacio = cualquiera). Con requiere_off_libre: con la mano libre
# O con uno de estos (En guardia, tambien con rodela). Lo mira Game.saber.pool_habilidades.
@export var escudos_tamanos: Array = []
# LAS QUE TAPA (26/11): si esta sale, estas no (En guardia con rodela se come la Postura de rodela: serian dos posturas
# casi iguales; la suya ya hace lo de la rodela, ver CombatHabilidades.poner_guardia).
@export var sustituye: Array = []


# (27/11, el jefe) LO QUE PIDE EN LA OTRA MANO, para enseñarlo ANTES de comprarla (el maestro): un icono por cada cosa que
# vale (escudo mediano 🔰, rodela 🥏, grande o cualquiera 🛡, mano libre ✋), y la frase. "" si no pide nada.
const ICONO_TAMANO := {0: "🥏", 1: "🔰", 2: "🛡"}
const NOMBRE_TAMANO := {0: "una rodela", 1: "un escudo mediano", 2: "un escudo grande"}

# PROVOCACION (taunt de escudo): N > 0 = al usarla, quien la lanza queda PROVOCANDO N turnos suyos.
# Mientras dure, los enemigos TIENDEN a pegarle mas a el (pesa mas en su sorteo de objetivo), pero
# NO todos los golpes van a el: solo inclina la balanza. De pura utilidad (dano_mult = 0). El estado
# (turnos restantes) vive en el Combatant (recurso compartido). Ver combat.gd._elegir_objetivo_enemigo.
@export var provoca_turnos: int = 0

# --- POSTURA DE CONTRAATAQUE (estoque, "En guardia"): dura hasta tu proxima accion, como
# el Defender. Bajas tu velocidad a cambio de mas reduccion de daño (rama defending) y mas
# evasion; cada golpe que ESQUIVAS lo devuelves (riposte). Marca dano_mult = 0 (utilitaria). ---
@export var postura_contraataque: bool = false
# Multiplicador de velocidad mientras aguantas en guardia (< 1.0 = mas lento). El estoque
# es rapido de base, asi que la postura pega un frenazo fuerte (0.5 = mitad de velocidad).
@export var guardia_spd_mult: float = 0.5
# Esquiva EXTRA que da la habilidad (se suma a tu esquiva). Si > 0, rompe el tope normal
# de esquiva (0.35 -> 0.65). Generico: cualquier habilidad/buff de esquiva puede usarlo.
@export var evasion_bonus: float = 0.0
# Daño del contraataque (riposte) respecto a un básico (1.0 = golpe normal).
@export var contra_mult: float = 1.0
# Mientras dure la postura, lo que devuelves (al esquivar Y al parar) es un ESCUDAZO: pega con tu Defensa
# y se ve como un golpe de escudo. La Postura de rodela (25/09): "que devuelva los escudazos y ya".
@export var contra_con_escudo: bool = false

# --- COBERTURA REAL (escudo torre, "Muro"): te plantas DELANTE de un aliado N turnos suyos y los
# golpes que el sorteo le manda a el te llegan a TI. Es lo unico del juego que MUEVE un golpe de
# un objetivo a otro; la Provocacion solo inclina la balanza del sorteo.
# El golpe se resuelve entero contra el que cubre, asi que su defensa, su defend_defense y su
# bloqueo entran solos: te tapa con SU escudo, sin tocar StatsMath.
# Pide objetivo_aliado = ALIADO (a alguien hay que ponerse delante). El estado (a quien y cuantos
# turnos) vive en el Combatant, como provocar_turnos. Ver combat.gd._elegir_objetivo_enemigo.
@export var protege_turnos: int = 0


# ------------------------------------------------------------
#  LA FICHA AL ESTILO HSR (17/11, repaso de frases; docs/guia_textos.md). El daño sale de la STAT (StatsMath.damage es
#  proporcional al Ataque: dano_mult = «un X % del Ataque»), no «del daño de un ataque basico». Las de los personajes:
#  «del Ataque de quien la usa ... a un enemigo»; las de los enemigos: «de su Ataque ... a un objetivo». La FORMA (la
#  huella del mapa) en su propia linea, en CASILLAS (DungeonGenerator.CELDA = 32 px = el personaje).
# ------------------------------------------------------------
const CASILLA_PX := 32.0
# Los tamaños por defecto de CombatFormas (R_BASE, APERTURA_BARRIDO, PASO), repetidos aqui porque scripts/items no
# conoce la pantalla de combate (ver la cabecera de 'forma'). Los vigila tools/unitarias/test_resumen_habilidad.
const _R_BASE := 40.0
const _APERTURA_BASE := 110.0
const _PASO_RADIO := 28.0
const _NOMBRE_FORMA := ["", "círculo", "cono", "línea", "rectángulo"]
# «del círculo», «de la línea».
const _DEL_FORMA := ["", "del círculo", "del cono", "de la línea", "del rectángulo"]


const _NOMBRE_TAMANO_ESCUDO := ["escudo pequeño", "escudo normal", "escudo grande"]


# ------------------------------------------------------------
#  LAS CIFRAS DE LAS FICHAS (17/11, su decision): el % y, al lado, el numero con el personaje que la lleva («un 200 %
#  (48) del Ataque de quien la usa»), en habilidades y hechizos por igual. Lo elige el jugador en Ajustes (el menu de
#  opciones, por hacer): 0 = solo el %, 1 = solo el numero («Inflige 48 de Daño Físico»), 2 = los dos. Sin personaje
#  delante (ref <= 0) va siempre solo el %.
# ------------------------------------------------------------
enum ModoCifras { PORCENTAJE, NUMERO, LOS_DOS }
static var modo_cifras: int = ModoCifras.LOS_DOS
