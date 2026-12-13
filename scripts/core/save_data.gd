# ============================================================
#  save_data.gd
#  UNA PARTIDA GUARDADA. Es un Resource a proposito, no un JSON: asi lo serializa GODOT,
#  y eso resuelve gratis el problema gordo de este juego.
#
#  El estado esta lleno de Resources de dos clases distintas:
#    - Los .tres del proyecto (una AbilityData, un EnemyData): Godot los guarda como una
#      REFERENCIA a su ruta. Ocupan nada y al cargar apuntan al mismo fichero.
#    - Los duplicados de RUNTIME (tu espada +2, que sale de crear_item() -> base.duplicate();
#      un Cristal que acabas de extraer): Godot los INCRUSTA enteros en el fichero.
#  Y, lo mas importante: mantiene la IDENTIDAD COMPARTIDA. Tu arma equipada y esa misma arma
#  en el baul son EL MISMO objeto; al cargar lo siguen siendo. Un serializador JSON a mano
#  tendria que reimplementar todo eso, y habria que retocarlo cada vez que se le añada un
#  campo a WeaponData.
#
#  OJO con los diccionarios indexados por Resource (item_meta, consumables): no me fio de que
#  sobrevivan a la ida y vuelta como CLAVES, asi que se guardan "desmontados" en arrays
#  paralelos y Game los rearma al cargar (ver Game.partidas.exportar_partida / importar_partida).
# ============================================================

extends Resource
class_name SaveData

# Si algun dia cambia la estructura, esto evita cargar a medias una partida vieja y dejar el
# juego en un estado imposible: se avisa y se ignora la ranura.
# v2: los materiales dejan de ser el MonsterDrop pobre (un String y una calidad) y pasan a
# ser MaterialItem (plantilla + calidad, con familia y tipo). Una partida v1 lleva dentro
# objetos de una clase que ya no existe: no se puede convertir, se ignora la ranura.
const VERSION_ACTUAL := 2
@export var version: int = VERSION_ACTUAL

# ============================================================
#  MUNDO COMPARTIDO: la segunda version, la de lo que solo existe en un mundo de varios humanos
#  Un mundo compartido guarda DENTRO a todos los jugadores (ver el campo `jugadores`), y eso es un
#  esquema aparte que va a crecer. Necesita su propio numero porque la convencion de este proyecto
#  es añadir @export con default SIN subir VERSION_ACTUAL: si el sello fuera solo VERSION_ACTUAL,
#  dos builds distintos declararian lo mismo, el cerrojo los dejaria pasar y una ida y vuelta por
#  el build viejo se comeria los campos nuevos EN SILENCIO (Godot descarta lo que no conoce y lo
#  reescribe sin ello). Con esto, el build viejo se NIEGA a abrir y lo dice.
#  Subir VERSION_ACTUAL no valia: convertiria en "ilegibles" las partidas de un jugador que ya
#  existen, que no tienen nada que ver con esto.
# ------------------------------------------------------------
const VERSION_MUNDO := 1
# 0 = esta partida NO es un mundo compartido (todas las de un jugador). Ver `mundo_compartido`.
@export var version_mundo: int = 0

# --- Cabecera: lo que se pinta en la lista de ranuras SIN tener que adivinar nada ---
# El nombre y el color los ELIGE el jugador al crear la partida (ver main_menu.gd). El color
# tiñe su cuerpo por el mapa (el ColorRect de player.tscn). Son de la PARTIDA, no del perfil:
# cada ranura es un personaje distinto. Un @export nuevo con default NO invalida las partidas
# viejas (Godot rellena el default), asi que esto no toca VERSION_ACTUAL.
@export var nombre: String = "Aventurero"
@export var color: Color = Color(1, 1, 1)
# Acabado METALICO del cuerpo (0 = mate, 1 = pulido). Lo pinta shaders/metal.gdshader.
@export var metalico: float = 0.0
# IMAGEN del cuerpo: los BYTES de un PNG ya encogido y CUADRADO (vacio = sin imagen, cuerpo de
# color plano). Van los bytes y no la ruta al fichero original a proposito: asi la ranura es
# AUTONOMA y no se queda sin cara porque el jugador moviera la foto de sitio. Ver Game.caras.png_cuadrado.
@export var imagen: PackedByteArray = PackedByteArray()
# Cuanto tiñe el color por encima de esa imagen (0 = imagen limpia, 1 = solo color). Sin imagen
# no pinta nada. Default 1 = como se comportaba antes de que existieran las imagenes.
@export var color_alpha: float = 1.0

# EL ASPECTO DEL LIDER: que lleva puesto pieza a pieza (ver PersonajeData.aspecto). Aqui van el
# peinado, la cara, la ropa, la barba y el gorro; el color, la foto y el alpha ya van sueltos arriba.
#
# ESTO FALTABA, y no es una pieza nueva: el pelo del lider NO SE GUARDABA. Creabas un personaje con
# melena, guardabas, cargabas y volvia con el corte de serie -- porque los compañeros viajan enteros
# dentro de `plantilla` (son Resources y Godot los incrusta) pero el LIDER va desmontado en campos
# planos, y de su aspecto no se desmontaba nada. Se cazo al añadir la barba, comprobando si la
# barba sobrevivia a guardar y cargar: no sobrevivia, y el pelo tampoco.
#
# VACIO ES LO NORMAL en una partida anterior a esto: PersonajeData.pieza() rellena lo que falte, asi
# que el personaje sale con el traje de serie -- que es exactamente lo que se veia antes.
@export var player_aspecto: Dictionary = {}
# UID del LIDER. Los compañeros llevan el suyo dentro de su PersonajeData (@export), pero el que va
# en cabeza viaja en los campos planos de aqui y al cargar se reconstruye entero: sin este campo
# estrenaria identificador en cada carga. Vacio en los saves viejos -> Game.grupo.asegurar_uids() le pone
# uno al importar.
@export var player_uid: String = ""
# ¿El que iba EN CABEZA al guardar era el personaje ORIGINAL (el que creaste al empezar)?
#
# Hace falta por lo mismo que player_uid: el lider no esta en `plantilla`, se desmonta en estos
# campos planos, y al cargar se reconstruye. Antes se le clavaba es_original = true a pelo, asi que
# si guardabas llevando en cabeza a un contratado acababas con DOS marcados (el reconstruido y el
# original de verdad, que va en `plantilla` con su flag serializado) y Game.grupo.original() devolvia el
# primero de la lista: la identidad de "original" se transferia sola a quien llevaras delante.
#
# El default FALSE es el que hace que los saves viejos migren bien EN LOS DOS CASOS:
#   - el lider ERA el original -> no queda nadie marcado -> _sanear_originales() marca al lider. Es
#     exactamente lo que hacia el codigo viejo.
#   - el lider NO era el original -> solo queda marcado el de `plantilla`, que es el correcto.
@export var player_es_original: bool = false
@export var fecha: String = ""          # "12/07/2026 20:31"
@export var cab_nivel: int = 1
@export var cab_piso: int = 1
@export var cab_dinero: int = 0
@export var cab_lugar: String = "Pueblo"

# --- El MUNDO de esta partida ---
# La semilla vive AQUI y no en el perfil: cada partida estrena mazmorra, asi que dos ranuras
# distintas tienen mapas distintos.
@export var semilla_mundo: int = 0
# ÉPOCA de la mazmorra: que reparto de materiales y de peces rige esta expedicion (ver
# Game.reloj_pisos.epoca_mazmorra). Va al save porque la mazmorra ya no se cierra al volver al pueblo: si se
# perdiera al guardar y cargar, bajar otra vez rebarajaria los tiers a media expedicion. Un 0 (o una
# partida vieja, que no trae el campo) significa "estrena epoca al arrancar".
@export var epoca_mazmorra: int = 0

# --- Personaje ---
# ability_internal es la FUENTE DE VERDAD de las stats (las player_* se derivan de ella con
# Game.excelia.actualizar_estado()). Guardar solo las visibles perderia el progreso a medio cocer.
@export var ability_internal: Dictionary = {}
# Lo que YA esta CONSOLIDADO: el interno en el momento del ultimo descanso. Las player_* se
# derivan de ESTO, no del interno, asi que lo ganado desde el ultimo altar queda pendiente.
#
# Sin este campo el modelo no se sostenia entre sesiones: como el .tres solo guardaba el interno,
# al cargar no habia forma de saber que parte ya estaba consolidada y importar_partida tenia que
# llamar a actualizar_estado() -> cargar la partida te consolidaba GRATIS todo lo pendiente y el
# altar dejaba de ser el unico sitio donde se descansa.
#
# VACIO = partida vieja (guardada antes de que esto existiera): Game lo iguala al interno, que es
# exactamente como se comportaban. Nadie pierde progreso al actualizar.
@export var ability_consolidado: Dictionary = {}
@export var player_level: int = 1
# SUBIR DE NIVEL: marca del nivel (el visible = interno - esto), stats base BAKEADAS al ascender
# (antes eran vars fijas, ahora crecen al subir de nivel), habilidades de desarrollo elegidas y el
# disparador. @export con default: no invalida partidas viejas (empiezan a nivel 1 con base fija).
@export var ability_base_nivel: Dictionary = {}
@export var player_base_hp: float = 50.0
@export var player_base_attack: float = 5.0
@export var player_base_defense: float = 5.0
@export var player_base_magic: float = 5.0
@export var player_base_speed: float = 5.0
@export var player_base_mp: float = 20.0
@export var player_base_magia_factor: float = 1.0
@export var player_base_crit: float = 0.0
@export var player_base_eficacia: float = 0.0
@export var player_base_resist_voluntad: float = 0.0
@export var desarrollos_rango: Dictionary = {}   # {id: rango 1..10} de las habilidades de desarrollo
@export var pasivas_rng: Dictionary = {}         # {id: true} de las pasivas RNG conseguidas (binarias)
# Las que te han tocado pero aun no te han LEIDO en el altar (ver PersonajeData.pasivas_pendientes).
# Se guardan: la tirada es de 1 entre 500.000 y perderla al cerrar el juego seria una crueldad.
@export var pasivas_pendientes: Dictionary = {}
# La MUNICION que el lider lleva cargada en el arco/ballesta (ver PersonajeData.municion_cargada). Los
# compañeros la llevan dentro de su Resource en plantilla; el lider va desmontado, asi que va aqui.
@export var lider_municion_cargada: Dictionary = {}
@export var guardianes_vencidos: Dictionary = {}
# --- EL GRUPO ---
# plantilla = TODA la gente que has contratado en la taberna; equipo = los que BAJAN contigo
# (como mucho Game.grupo.PARTY_MAX). Los dos guardan PersonajeData, y `equipo` guarda las MISMAS
# instancias que estan en `plantilla`: Godot conserva la identidad dentro de un .tres, igual que
# hace con el arma equipada y su copia del baul, asi que al cargar siguen siendo los mismos.
#
# En las dos listas falta el que va EN CABEZA: ese sigue siendo el "jugador" de toda la vida y se
# guarda en los campos planos de arriba (nombre, ability_internal, equipped_main...). Asi las
# partidas de antes del grupo cargan tal cual, sin migracion ni cambio de VERSION_ACTUAL: traen
# estas listas vacias, que es exactamente "vas solo".
#
# Ojo a la simetria: si te cambias a llevar delante a un companero (teclas 1/2/3), es EL quien
# acaba en los campos planos y tu en estas listas. Es coherente con como funciona Game (las
# player_* SON las del lider), y al cargar el grupo vuelve en el mismo orden.
@export var plantilla: Array = []
@export var equipo: Array = []
# En que HUECO del equipo estaba el que iba en cabeza (0 = el primero). El lider no va en `equipo`
# (va en los campos planos), asi que sin esto, al cargar, la cabeza volveria siempre al hueco 1 y
# se perderia quien iba en cada posicion. Default 0: las partidas viejas cargan con el lider primero.
@export var lider_pos: int = 0

# --- MUNDO COMPARTIDO: varios humanos dentro de UN save ---------------------------------------
# `mundo_compartido` es el interruptor de TODO lo de multijugador de save unico: con el en false
# (las 3 ranuras de un jugador y cualquier partida que ya existiera) `jugadores` esta vacio y no se
# ejecuta ni una linea del camino nuevo. La ruta de un jugador queda intacta por construccion.
#
# `jugadores` va indexado por la IDENTIDAD de cada persona (Identidad.id, un id aleatorio de su
# maquina) y NO por su nombre ni por su peer_id: el nombre lo cambia cuando quiere y el peer_id se
# reasigna en cada conexion. Es lo que permite que el mundo lo abra cualquiera de los dos y que
# cada uno se encuentre SU personaje: al cargar, el que juega en esta maquina adopta su JugadorData
# y los demas se quedan aparcados tal cual (ver Game.grupo.jugadores_mundo).
#
# Los campos planos de arriba siguen siendo, como siempre, los del que juega AQUI.
@export var mundo_compartido: bool = false
@export var jugadores: Dictionary = {}   # identidad -> JugadorData

# ESTADOS del LIDER. Los compañeros los llevan dentro de su PersonajeData (que ya viaja en
# plantilla/equipo y los tiene @export), pero el que va en cabeza no viaja como PersonajeData sino
# en estos campos planos, asi que necesita los suyos. Se guardan por los PLATOS DE COCINA: duran 20
# minutos reales y cuestan ingredientes, asi que perderlos al guardar y salir seria robarle al
# jugador. De paso, un veneno tampoco se cura ya cerrando el juego.
# Vacio por defecto: las partidas de antes cargan sin estados, que es lo correcto.
@export var player_estados: Array = []
@export var player_estados_reloj: float = 0.0

@export var player_current_hp: float = -1.0
@export var player_herida_vacio: float = 0.0   # (13/12) PersonajeData.herida_vacio del lider
@export var player_current_mp: float = -1.0
@export var stamina: float = -1.0
@export var money: int = 0
# Los contadores OCULTOS de los OFICIOS (調合 y compañia): suben solos al craftear pociones
# (mezcla), fundir/batir (metalurgia), curtir (peleteria) y forjar (herreria). Son lo que
# DESBLOQUEA su habilidad de desarrollo al subir de nivel (ver Game.excelia.DESARROLLOS/_req_cumplido).
# El interruptor de cada oficio NO se guarda aparte: se re-enciende al importar iterando
# desarrollos_elegidos.
@export var mezcla_exp: float = 0.0
@export var metalurgia_exp: float = 0.0   # solo se LEE: fusionada en Herreria (Game.bolsa_pesca._migrar_metalurgia)
@export var peleteria_exp: float = 0.0
@export var herreria_exp: float = 0.0
# CARPINTERIA no estaba, y por eso su desarrollo era imposible de conseguir: el contador se
# evaporaba al guardar. COCINA es nueva (antes los platos sumaban a mezcla_exp).
@export var carpinteria_exp: float = 0.0
@export var cocina_exp: float = 0.0
# Los contadores OCULTOS de los perks de COMBATE, hermanos de los de oficio: cada perk se gana
# haciendo lo suyo. Un @export nuevo con default NO invalida las partidas viejas (Godot rellena
# el default), asi que esto no toca VERSION_ACTUAL: una partida de antes arranca a 0.
# El Cazador no lleva contador (solo sale en el primer ascenso).
@export var esquivas_exp: float = 0.0        # Reflejos
@export var hechizos_exp: float = 0.0        # Erudito
@export var recitado_exp: float = 0.0        # Encantamiento rapido
@export var dano_recibido_exp: float = 0.0   # ya no lo usa ningun desarrollo; se enseña en el informe
@export var dano_infligido_exp: float = 0.0  # Cazador (daño hecho; solo nivel 1)
@export var dano_bloqueado_exp: float = 0.0  # Autorregeneracion (lo que paras DEFENDIENDO)
# PACK INICIAL de la tienda (arma gratis + pociones): una sola vez por partida. Un @export
# nuevo con valor por defecto NO invalida las partidas viejas (Godot rellena el default), asi
# que esto no toca VERSION_ACTUAL: una partida de antes de la tienda arranca sin reclamar.
@export var pack_inicial: bool = false
# VELOCIDAD DE COMBATE elegida (1.0 = normal, 2.0 = doble). Es una preferencia del jugador y se
# guarda, para no tener que volver a pulsarla en cada pelea.
@export var velocidad_combate: float = 1.0
# BOSSES ya derrotados ({piso: true}). Es un HITO de la partida, no del piso: memoria_pisos se
# borra en cada expedicion, pero lo que abre un boss (bajada, salida y atajo) no se pierde.
@export var bosses_derrotados: Dictionary = {}
# LA BIBLIOTECA: {tomo_id: true} de los tochos ya leidos (ver Game.biblioteca). Va aqui y no en
# JugadorData —al reves que registro_pesca— porque el texto lo lee EL JUGADOR, no el personaje.
#
# Y NO viaja en el snapshot del mundo del host (Net.partida._congelar_mi_mundo) ni se borra al entrar en un
# mundo ajeno (Game.partidas.limpiar_mundo_heredado), a diferencia de bosses_derrotados: no es progreso DEL
# MUNDO. Lo que has leido lo has leido, juegues donde juegues, y la coleccion del host no es la tuya.
@export var biblioteca: Dictionary = {}

# CUANTAS TIRADAS SE HAN GASTADO YA en el banner de novato. Este SI es progreso DEL MUNDO, al reves
# que la biblioteca de aqui arriba: viaja en el snapshot del host y se borra al entrar en un mundo
# ajeno. Las 30 son 30 para todo el mundo, y una visita no te da otras 30.
@export var tiradas_novato: int = 0

# EL HISTORIAL DE LA MEDITACION: lo ultimo que ha salido en el gacha, lo mas nuevo primero. Cada
# entrada es {"quien": String, "nombre": String, "seccion": String, "rareza": int, "pity": int,
# "cuando": int (unix)}. Ver Game.gacha.GACHA_HISTORIAL_MAX: se corta, no crece sin fin.
#
# Va SUELTO y no dentro de cada PersonajeData aunque el pity si sea por persona: la pantalla lo
# enseña como UNA lista con la columna de quien meditaba, que es como se lee ("¿que me ha salido
# hoy?"), y repartido en cinco fichas habria que recomponerlo y reordenarlo por fecha cada vez.
@export var gacha_historial: Array = []

# EL PITY DEL LIDER, desmontado. Los compañeros se guardan enteros dentro de `plantilla`, asi que
# sus contadores viajan solos con el Resource; el lider NO esta en plantilla (vive en estos campos
# planos), asi que los suyos hay que escribirlos y leerlos A MANO en las dos puntas del guardado.
# Sin esto, el unico personaje al que se le olvidaria el pity al cargar seria justo el principal.
#
# player_gacha_pity es el de VERDAD desde que hay banners: {banner_id: {"n": {...}, "cola": [...]}}.
# Los otros tres son de cuando habia una sola ruleta; se siguen escribiendo y leyendo porque una
# partida vieja los trae, y Game.gacha.gacha_migrar_pity los vuelca al banner de ataque al leerlos.
@export var player_gacha_pity: Dictionary = {}
@export var player_gacha_n50: int = 0
@export var player_gacha_n200: int = 0
@export var player_gacha_total: int = 0

# --- Cosas ---
@export var crystals: Array = []            # Cristal (runtime -> se incrustan)
@export var materiales: Array = []          # MaterialItem de la BOLSA (runtime)
# LA CARBONERA: el combustible del farolillo. Va aparte de materiales a proposito (ver Game.carbon):
# no pesa y no se mezcla con el material de oficio al guardar en el hogar.
@export var carbon: Array = []
# EL TROZO QUE ESTABA ARDIENDO al guardar: segundos que le quedaban y lo que duraba entero (para la
# fraccion del farol del HUD). Solo dos floats: NO se guarda de que material era, que es justo lo
# que hacia caro guardarlo. Sin esto, salir y volver dentro de la mazmorra tiraba el trozo empezado
# y prendia otro de la carbonera nada mas cargar: el carbon se gastaba con el juego cerrado.
# Saves viejos entran con 0.0 y se comportan como antes (prenden uno al entrar).
@export var lampara_llama: float = 0.0
@export var lampara_llama_total: float = 0.0
@export var almacen_materiales: Array = []  # MaterialItem guardados en el Hogar
# ALMACEN del hogar (baul de equipo + hucha de dinero). Persisten SIEMPRE (solo y multi). Campos
# nuevos con default vacio: los saves viejos cargan solos sin migracion ni subir la version.
@export var bote_dinero: int = 0
@export var cofre_equipo: Array = []        # entradas {id, dict, clase, desc} (equipo serializado)
@export var cofre_consumibles: Dictionary = {}   # ruta -> cantidad
# ENCARGOS en marcha: la gente que has mandado a recolectar por RELOJ REAL. Array de diccionarios
# de primitivos (ver el molde en encargos.gd), nunca Resources: apuntan a las personas por `uid` y a
# las herramientas por el `id` de su entrada en cofre_equipo, asi que aqui no se incrusta nada.
# Son del MUNDO, no de una persona: un encargo puede llevar gente de dos jugadores y bloquea piezas
# del cofre comun, igual que el bote y el propio cofre.
@export var encargos: Array = []
@export var encargo_next_id: int = 1
@export var owned_weapons: Array = []       # baul (instancias propias, con su identidad)
@export var owned_armor: Array = []
# MOCHILAS: van aparte del equipo de combate (solo suben la carga). La equipada es del GRUPO
# (Game.mochila_equipo) y por eso este campo esta aqui arriba y no dentro de cada personaje. Cuando
# la mochila era de una persona, aqui se guardaba la del LIDER (que era la que marcaba la
# capacidad), asi que las partidas viejas cargan en el sitio correcto sin migracion.
@export var owned_mochilas: Array = []
@export var equipped_mochila: Resource = null

# Equipo puesto. Son referencias a objetos que TAMBIEN estan en el baul: Godot conserva que
# sean el mismo, que es justo lo que hace que mejorar el arma equipada mejore la del baul.
@export var equipped_main: Resource = null
@export var equipped_off: Resource = null
@export var equipped_casco: Resource = null
@export var equipped_pecho: Resource = null
@export var equipped_manos: Resource = null
@export var equipped_pantalones: Resource = null
@export var equipped_botas: Resource = null
@export var equip_meta: Dictionary = {}

# item_meta DESMONTADO: dos arrays en paralelo (item[i] <-> meta[i]).
@export var meta_items: Array = []
@export var meta_datos: Array = []

# Consumibles: {ruta del .tres -> cantidad}. Son ficheros del proyecto, asi que basta la ruta.
@export var consumibles: Dictionary = {}
# El CEBO puesto en el anzuelo, por su ruta ("" = pescas a pelo). Es una eleccion, no una cantidad,
# asi que no cabe en el diccionario de arriba. Las partidas anteriores a los cebos llegan con "".
@export var cebo: String = ""

@export var equipped_spells: Array = []     # .tres de los hechizos que el lider LLEVA PUESTOS
# Y los que SABE, que ya no son los mismos: aprender no tiene tope y llevar puesto si (MAX_HECHIZOS).
# Las partidas anteriores al reparto llegan con esto vacio y se reparan solas al leerlas -- lo que
# hubiera en equipped_spells era justo lo que se sabia (ver Game.saber.hechizos_sabidos).
@export var hechizos_aprendidos: Array = []
# HABILIDADES de arma del LIDER (los compañeros las llevan dentro de su PersonajeData, que ya
# viaja en `plantilla`). Ver PersonajeData.habilidades_aprendidas / loadout_habilidades.
@export var habilidades_aprendidas: Array = []
@export var loadout_habilidades: Dictionary = {}
# Los ARBOLES del lider (ver PersonajeData.nodos_elegidos): los compañeros los llevan en su PersonajeData.
@export var nodos_elegidos: Dictionary = {}
@export var dominio: Dictionary = {}
@export var sin_mejoras: Dictionary = {}
@export var basico_arbol: Dictionary = {}   # (23/11) el arbol del basico (ver PersonajeData.basico_arbol)
@export var basico_lineas: Dictionary = {}
@export var piso_hondo: int = 1
# LEGACY: el hueco que guardaba el sitio al cuchillo de extraccion antes de que existiera. Nadie los
# subio nunca de 0; ya no se escriben ni se leen (el cuchillo de verdad va en tool_cuchillo).
# Se conservan para que un save viejo cargue sin quejarse, como los pico/hoz/hacha de abajo.
@export var tool_hit_reduction: int = 0
@export var tool_destreza_bonus: int = 0

# LEGACY (partidas anteriores al 29/07). Cuando las herramientas eran .tres del proyecto sin
# identidad propia bastaba su RUTA. Ya no se ESCRIBEN; se conservan los campos para que un save
# viejo cargue sin quejarse. Ver el bloque de migracion en Game.partidas.importar_partida: la unica ruta que
# pueden contener es la de una de las tres basicas (no habia forma de conseguir ninguna otra
# herramienta en el juego), asi que descartarlas no pierde absolutamente nada.
@export var pico: String = ""
@export var hoz: String = ""
@export var hacha: String = ""

# HERRAMIENTAS forjadas: ya son instancias con identidad (tier/rareza/banda en meta_items), como
# las armas. Mismo patron que las mochilas: el baul es del jugador y las equipadas son del GRUPO,
# por eso van en la raiz y no dentro de cada PersonajeData.
#
# Tres campos planos y no un Dictionary: es lo que hace equipped_mochila, y evita dudas sobre como
# serializa Godot un sub-recurso metido dentro de un diccionario.
@export var owned_tools: Array = []
@export var tool_pico: Resource = null
@export var tool_hoz: Resource = null
@export var tool_hacha: Resource = null
@export var tool_cana: Resource = null
@export var tool_lampara: Resource = null
@export var tool_cuchillo: Resource = null

# El LIBRO DEL PESCADOR: id del pez -> {capturas, cm_min, cm_max}. Ver Game.registro_pesca.
@export var registro_pesca: Dictionary = {}

# Que materiales has visto alguna vez (id -> true). Es lo que decide QUE te enseña el herrero:
# un metal que no conoces no aparece en su menu. Ver Game.materiales_vistos.
@export var materiales_vistos: Dictionary = {}

# --- Donde estabas ---
@export var en_mazmorra: bool = false
@export var current_floor: int = 1
@export var pos_jugador: Vector2 = Vector2.ZERO

# --- La mazmorra tal y como la dejaste ---
# Mismo formato que Game.memoria_pisos: piso -> {"enemigos": [...], "suelo": [...]}. Incluye
# el piso en el que estas AHORA (Game se encarga de pedirle al DungeonFloor que se vuelque
# antes de guardar; si no, guardarias vacio el piso que estas pisando).
@export var memoria_pisos: Dictionary = {}

# Estado PERSISTENTE de la mazmorra (piso -> {agotados, zonas_vistas}) y el reloj de expedicion.
# A diferencia de memoria_pisos, duran mas que una expedicion: los nodos agotados (con su
# sello de tiempo para el respawn) y las zonas exploradas (niebla del mapa). Las partidas
# viejas los rellenan a vacio/0, asi que NO hace falta subir VERSION_ACTUAL.
@export var mazmorra_persistente: Dictionary = {}

# --- LA MAZMORRA VIVA DE UN MUNDO COMPARTIDO (fase 4 de la BD, 07/10/2026) ---
# Lo que la SALA llevaba solo en memoria y moria con ella (ver Net, net_pisos): ahora va al guardado
# del mundo y se siembra al volver a abrirlo. Solo lo escribe la sala (o un host de mundo).
#   sesion_fotos_piso  piso -> foto de Net._fotos_piso (los pisos congelados) y de los que estaban
#                      vivos en la sala al guardar (su foto periodica)
#   sesion_suelo       id -> drop de Net.suelo._suelo ({d, pos, lugar}); y el siguiente id
#   sesion_bosses      piso -> instante (reloj de pared) en que cayo su jefe (Net.jefes._bosses_sello)
#   sesion_nonces      sitio (Vector3i) -> nonce con el que renacio cada veta (Net.recoleccion._nonces_sesion)
#   posiciones         identidad -> {lugar, pos}: donde estaba cada jugador (cada pocos segundos)
#   sesion_peleas      las PELEAS A MEDIAS de la sala (etapa 3, paso 7): [{lugar, base, estado}], ver
#                      Net.peleas.peleas_para_guardar. Cada aliado del estado lleva su identidad y su ficha.
@export var sesion_fotos_piso: Dictionary = {}
@export var sesion_suelo: Dictionary = {}
@export var sesion_suelo_id: int = 1
@export var sesion_bosses: Dictionary = {}
@export var sesion_nonces: Dictionary = {}
@export var posiciones: Dictionary = {}
@export var sesion_peleas: Array = []

# --- LA PELEA A MEDIAS de una partida de un jugador (fase 6 de la BD) ---
# Si se guarda (o se cierra el juego) en mitad de una pelea, su foto: lo de cada combatiente (vida, mana,
# energia, estados, barra, defensa, conjuros a medias), los enemigos por su "id_pelea" (lo lleva su
# entrada en memoria_pisos) y el registro. Ya no se escribe: solo la traen las
# ranuras viejas de solo, y al pasarlas a mundo se convierte en la pelea guardada de la sala (Net.peleas.guardada_de_solo).
# Vacia = no habia pelea. Ver combat_espejo.estado_para_guardar.
@export var pelea_a_medias: Dictionary = {}
# La LIBRETA PERMANENTE del mapa (piso -> snapshot congelado). Solo se comete al volver a casa vivo.
@export var mapa_snapshot: Dictionary = {}
# Estado de la EXPEDICION en curso: el snapshot de TRABAJO (cartografia sin cometer) y el baseline
# de la niebla, para que guardar+recargar a media bajada no cometa ni pierda mapa por error. Con
# default {} no invalida partidas viejas (arrancan sin expedicion pendiente), asi que no sube VERSION.
@export var mapa_trabajo: Dictionary = {}
@export var vistas_baseline: Dictionary = {}
@export var tiempo_mazmorra: float = 0.0
# {piso: unix time en que cayo el jefe}. Va al save y NO a la RAM porque su reloj es el de PARED
# (ver Game.reloj_jefes.bosses_sello): un jefe muerto sigue rehaciendose con el juego cerrado, asi que apagar y
# volver a entrar ya no lo resucita de golpe. Con default {} no invalida partidas viejas -arrancan
# con todos los jefes de pie, que es lo que pasaba antes al cerrar-, asi que no sube VERSION.
@export var bosses_sello: Dictionary = {}

# ============================================================
#  SELLO DEL TRAZADO
#  La FORMA de un piso no se guarda: sale de su semilla, o sea del CODIGO del generador. Cuando ese
#  codigo cambia, un piso ya visitado se rehace con otro trazado, y todo lo que la partida guardaba
#  de el POR CELDA o POR POSICION (vetas picadas, niebla del mapa, bichos y lo que dejaste por el
#  suelo) apunta a un sitio que ya no existe: botin dentro de un muro, niebla levantada en salas
#  equivocadas, relojes de respawn de vetas fantasma.
#
#  Este numero es la version del trazado. Si el del save no es el de este build, Game tira lo
#  guardado de los pisos afectados y los rehace de cero (ver Game.cargar_datos). Se sube A MANO
#  cada vez que se toque la generacion de una forma que mueva las celdas.
#    1 = la sala del jefe pasa a ser reservada, grande y con los accesos mas anchos.
#    2 = (09/10) los pasillos, un bloque mas anchos de base: cambia el trazado de TODOS los pisos.
#    3 = (08/12) la CUEVA: roca suave, arroyo y lago nuevos; cambia el trazado de TODOS los pisos.
#    4 = (09/12) las RUINAS: franjas de 30 celdas en los lados con ruina; la cueva se desplaza en TODOS los pisos.
#  Con default 0 (= "de antes de que esto existiera") las partidas viejas cargan solas y se rehacen
#  la primera vez, asi que NO sube VERSION_ACTUAL.
# ============================================================
const TRAZADO_ACTUAL := 4
@export var trazado: int = 0

# ============================================================
#  SELLO DE LOS RECOLECTABLES
#  Hermano del anterior, pero para DONDE se ponen los sitios de recoleccion (vetas, plantas,
#  maderas, sal, silvestres, carbon: ver DungeonFloor._TEstanqueRecolectables._repartir_por_rondas y los topes de al lado).
#  Esa colocacion tampoco se guarda, sale del codigo, y el trazado no la cubre: cambiando solo el
#  reparto, el piso sigue teniendo la misma forma pero los nodos se mueven, y lo que la partida
#  guardaba POR CELDA de ellos se queda apuntando a sitios vacios. Se ve en el MAPA, que pinta la
#  libreta congelada: marcas de material en celdas donde ya no hay nada.
#
#  Si el del save no es el de este build, Game borra las marcas de nodos de la libreta y los sellos
#  de agotado, y deja intacto lo demas (el suelo explorado, las escaleras, las salidas, los
#  charcos): la exploracion no se pierde, solo hay que volver a pasar para que se marquen los
#  sitios nuevos. Se sube A MANO al tocar la colocacion.
#    1 = reparto por rondas de los sitios de recoleccion.
#  Con default 0 las partidas viejas se limpian solas la primera vez, asi que NO sube VERSION_ACTUAL.
# ============================================================
const RECOLECTABLES_ACTUAL := 1
@export var recolectables: int = 0


# Resumen de una linea para la lista de ranuras.
func resumen() -> String:
	return "%s  ·  Nv.%d  ·  %s  ·  %d monedas  ·  %s" % [
		nombre, cab_nivel, cab_lugar, cab_dinero, fecha]
