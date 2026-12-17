# ============================================================
# LOS CAMPOS DE combatant.gd (03/12): la clase base de sus capas. Nadie de fuera la nombra: se usa como Combatant.
# ============================================================
extends RefCounted

const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")

var nombre: String = ""
var level: int = 1
var abilities: Abilities = null

# Stats BASE del combatiente (lo que tiene "de serie", sin habilidades).
var base_hp: float = 0.0
var base_attack: float = 0.0
# La base de las armas que escalan con DESTREZA (PersonajeData.base_attack_des). -1 = la misma que
# base_attack (enemigos y fichas sin ella).
var base_attack_des: float = -1.0
# Con que escala la MANO ACTIVA (WeaponData.escala_destreza): 0 Fuerza, 1 Destreza. Lo pone _apply_hand.
var escala_des: float = 0.0
# La MANO ACTIVA DISPARA (arco, ballesta): en el mapa el basico necesita linea de tiro y le da al primero
# que se cruce (CombatTactico.blancos_del_disparo). 'perfora' = la ballesta, que sigue al de detras.
var a_distancia: bool = false
var perfora: bool = false
# LA MUNICION CARGADA (Cargar, 02/10): de que es y la calidad de cada una, en el orden en que se disparan.
# Las de la bolsa se SACAN al cargar; lo que no se dispare vuelve a la bolsa de su dueño al acabar la pelea
# (municion_sin_disparar). 'municion_disparada' apunta cada disparo hecho, para clavarlas y recogerlas.
var municion: MunicionData = null
var municion_cals: Array = []
var municion_devolver: Array = []    # [[MunicionData, calidad]]: lo que se quito al cargar otra encima
var municion_disparada: Array = []   # [{md, cal, en (Combatant o null = suelo)}]
var base_defense: float = 0.0
var base_speed: float = 0.0
# DEFENSA MAGICA base: lo que mitiga los hechizos que RECIBES, aunque tu Magia sea 0. Es el
# espejo de base_defense (que hace lo propio con los golpes fisicos). Sin esto, un bicho sin
# Magia recibe los hechizos a raw limpio, y la magia siempre gana. Ver StatsMath.resolve_spell.
var base_magic: float = 0.0

# Vida actual / maxima (se calculan al crear). current_hp es FLOAT para no perder
# precision con el daño decimal (asi ves mejoras pequeñas golpe a golpe).
var max_hp: float = 0.0
var current_hp: float = 0.0
var herida: float = 0.0   # (13/12) la del Vacio: la parte (0..0,5) de su vida maxima que ha perdido; max_hp ya va sin ella (herida_vacio.gd)

# --- ENERGIA DE COMBATE (KAN-57) ---
# Es la MISMA stamina/aguante de exploracion: entras al combate con la que tengas y
# al salir lo que quede vuelve a tu stamina. Solo el JUGADOR la usa (enemigos = 0).
# Las HABILIDADES y DEFENDER la GASTAN; el ataque basico la REGENERA.
var max_energy: float = 0.0
var current_energy: float = 0.0

# --- MAGIA (KAN-56) ---
# Mana (maximo por Magia; enemigos = 0). current_mp es FLOAT por el regen fino.
var max_mp: float = 0.0
var current_mp: float = 0.0
# Hechizos equipados (Array[SpellData]). Vacio = no lanza magia (enemigos, o el
# jugador sin hechizos equipados).
var spells: Array = []
# Habilidades de combate disponibles (Array[AbilityData]), del loadout (KAN-57).
var abilities_combate: Array = []
# Amplificador de daño magico del arma (bastones/varitas, KAN-95). Neutro por defecto.
var magic_amp: float = 1.0
# (22/11) Lo que devuelve el magic_amp a la curva vieja del baston, SOLO para las curas (ver Upgrades.magic_mods).
var amp_cura_corr: float = 1.0
# Maná por turno que aporta el arma magica (KAN-95), PLANO y ya resuelto (base del arma ×
# tier × rareza × mejoras). 0 = sin arma magica: no regeneras por turno, y ademas los nucleos
# de los enemigos te cunden lo minimo (ver StatsMath.mp_por_kill).
var mp_regen_turno: float = 0.0
# Mana al acertar el BASICO, en % del maximo (baston / varita; Game.ficha.loadout_mods). 0 = el pellizco plano de siempre.
var mana_golpe_pct: float = 0.0
# Reduccion PORCENTUAL del coste de maná (mejora Eficiencia, KAN-95). 0 = sin descuento.
var mana_reduccion: float = 0.0
# Velocidad de CASTEO: al lanzar hechizos la barra ATB usa esta (la varita del mago
# hibrido la cambia respecto a la del arma principal). Por defecto = velocidad_mult.
var cast_velocidad_mult: float = 1.0

# --- Modificadores del LOADOUT (arma + secundaria). Neutros por defecto, asi un
# combatiente SIN equipo (p.ej. enemigos) se comporta como antes. El jugador los
# rellena en Game.ficha.crear_player_combatant() con Game.ficha.loadout_mods(). ---
# Estos son los del ARMA ACTIVA (la mano con la que golpeas AHORA). En dual-wield
# alternan entre las dos manos golpe a golpe (ver hands / advance_hand).
var ataque_arma: float = 0.0     # RAW que aporta el arma (se suma al raw del jugador)
var motion_value: float = 1.0    # % del raw por golpe (arma). 1.0 = neutro
var crit_bonus: float = 0.0      # se suma a la prob. de critico
# Critico PLANO del jugador acumulado al SUBIR DE NIVEL (bakeo de la Destreza, que es un contest y
# no tiene base propia). Se suma a la prob. de critico. Los enemigos lo dejan en 0.
var crit_flat: float = 0.0
# Multiplicador de daño MAGICO bakeado al subir de nivel (congela el magia_factor de tu Magia de
# niveles anteriores; tu Magia actual multiplica encima). 1.0 = neutro (enemigos).
var magia_base_factor: float = 1.0
# UN MULTIPLICADOR EXTRA del basico, aparte de su arbol (el arbol va POR MANO: arbol_mano()). Lo usaba el simulador
# antes de que existiera el arbol de verdad; se deja a 1. 1 = nada.
var mult_arbol_basico: float = 1.0

# (30/11) LAS FACULTADES DEL BOTON DEFENDER (arbol del basico del escudo): id -> valor a su rango (0 = no la tiene). Son
# del loadout, no de la mano. fac_escudo_tipo = BasicoArbol.tipo_escudo(tamaño), -1 sin escudo (para sus parametros).
var fac_escudo: Dictionary = {}
var fac_escudo_tipo: int = -1

var fac_escudo_rangos: Dictionary = {}

# Lo que dejan puesto en la pelea (30/11). 'defiende_boton': has DEFENDIDO con el boton (las facultades son de ese boton, no
# de cualquier guardia); dura hasta tu turno (CombatPantalla lo limpia al empezarlo, fac_al_empezar_turno).
var defiende_boton: bool = false
var fac_coraza_cargas: int = 0        # grande, Coraza por cargas: golpes que aun te recortan
var fac_anula_lista: bool = false     # normal, Cargas que anulan: la capa extra espera al primer golpe
var fac_anula_espera: int = 0         # y los turnos tuyos que faltan para volver a tenerla
var fac_capa_lado: float = 0.0        # normal, Cubrir al de al lado: la capa que TE pone un compañero que defiende
var fac_cubiertos: Array = []         # (el que defiende) a quien le ha puesto esa capa
var fac_castigados: Dictionary = {}   # grande, Castigo: instance_id del enemigo -> ya castigado este turno
var fac_resist_def: float = 0.0       # normal, Firme: resistencia a estados mientras defiendes
# (30/11, Golpe de escudo) GUARDIA QUE RECUPERA: energia por golpe parado en esa guardia, y las veces que quedan.
var guardia_recupera: float = 0.0
var guardia_recupera_quedan: int = 0
# (30/11, Postura de rodela) lo de su arbol, copiado al ponerse en la postura (ver CombatHabilidades.poner_guardia).
var guardia_contra_aturde: float = 0.0
var guardia_contra_retrasa: float = 0.0
var guardia_baila: float = 0.0
var guardia_aparta: float = 0.0
var guardia_lee: float = 0.0
var guardia_barata: float = 0.0      # energia que devuelve si nadie la toca
var guardia_tocada: bool = false
var guardia_mas: int = 0             # acciones tuyas de mas que aguanta (Postura larga)
# LEER EL GOLPE: critico de mas TU SIGUIENTE TURNO (se pone al esquivar/parar; vale el turno que viene y se va).
var crit_siguiente: float = 0.0
var crit_siguiente_vivo: bool = false
# (30/11) FILAS CERRADAS: se le acabo el Al abrigo de la Cobertura con ese nodo: la pelea le pone en guardia.
var filas_pendiente: bool = false
# (30/11, Muro) lo de su arbol mientras cubres: el segundo cubierto, la capa que se queda, Relevo, Inamovible, No cae.
var protegiendo_b: Combatant = null
var muro_capa: float = 0.0
var muro_relevo: bool = false
var muro_inamovible: bool = false
var muro_no_cae: bool = false
var muro_no_cae_usado: bool = false

# (30/11, Provocacion) lo de su arbol mientras provocas (provocar_turnos > 0).
var prov_castigo: float = 0.0
var prov_ira: float = 0.0
var prov_espinas: float = 0.0
var prov_escapa: float = 0.0
var prov_peso: float = 0.0
var prov_castigados: Dictionary = {}


# ============================================================
#  EL ARCO Y LA BALLESTA (03/12; las reglas, en scripts/ui/combat_tiro.gd)
# ============================================================
# ¿HA ESTADO QUIETO en su turno? -1 = aun no ha elegido accion; 1 = quieto; 0 = se ha movido. Lo fija CombatTiro.fijar_quieto al
# elegir la accion y vale hasta que empiece su siguiente turno (tambien para la habilidad que sale con retraso).
var quieto_turno: int = -1
# Como va AHORA, mientras anda (para el precio y los botones). En la pelea de fila nadie se mueve: siempre quieto.
var quieto_ahora: bool = true
# CADA VEZ MAS FIRME (Recarga rapida): turnos seguidos plantado con su Presteza.
var firme_turnos: int = 0
# AFIANZAR (Perno de impacto): hasta su siguiente turno.
var afianzado: bool = false
# TOMAR DISTANCIA (Salto atras): lo que pega de mas su siguiente habilidad.
var extra_huida: float = 0.0
# Lo que espera a que acabe el tick de sus estados (CombatTiro.tras_tick): el detonador que se le ha acabado encima y el Sangrado
# que le arranca DE UN TIRON (Virote de clavo) el Enraizado que se le ha ido.
var detonador_acabado = null
var tiron_sangrado: bool = false


# (01/12) REBOTAR EL GOLPE (Aplastamiento): cubierto tras usarla, al que te pega y se lo paras, este % menos de barra.
var rebota_cubierto: float = 0.0
# (01/12) AQUI ESTOY YO (Grito de aliento): te eligen x aggro_extra durante aggro_extra_turnos turnos tuyos.
var aggro_extra: float = 0.0
var aggro_extra_turnos: int = 0

# La marca de la VARITA (el basico del arma principal la deja a la mitad). La del baston va en su mano.
var marca_varita: float = 0.0
# ENFRIAMIENTOS de las facultades: id -> turnos que faltan (se descuentan al empezar cada turno tuyo).
var fac_enf: Dictionary = {}
# Estado de las facultades durante la pelea:
var fac_respuesta: bool = false       # estoque: el proximo golpe que te den, contraatacas con un basico
var fac_firmeza: float = 0.0          # espada larga: el proximo golpe que recibas, x(1 - esto)
var fac_cubierto: float = 0.0         # maza (Cerrojo): cubierto hasta tu turno; +bloqueo (y +def. del escudo, en %)
var fac_eco: float = 0.0              # baston (Eco arcano): el siguiente hechizo cuesta x(1 - esto)
var fac_martilleo_obj: Combatant = null   # maza (Martilleo): a quien le vas pegando seguido
var fac_martilleo_n: int = 0
var fac_golpeado: bool = false        # arco (Sangre fria): te han golpeado (lo pone resolve_attack)
var fac_golpeado_antes: bool = false  # ...y si te golpearon entre tu turno anterior y este (lo que mira Sangre fria)
var fac_sed_turno: float = 0.0        # hacha (Sed): lo curado este turno (tope)
# EN EL QUE LAS RECIBE (el enemigo):
var marca_basico_n: int = 0           # baston/varita: marcas puestas (hasta BasicoArbol.MARCA_TOPE)
var marca_basico_valor: float = 0.0   # lo que vale cada una (+5 % baston, +2,5 % varita: la mas alta)
var rompe_armadura_n: int = 0         # hacha (Rompearmadura): cargas de -defensa
var rompe_armadura_valor: float = 0.0
var rompe_armadura_turnos: int = 0
# SUBIR DE NIVEL: true SOLO en el jugador. Hace que vida/defensa/velocidad/def. magica/maná
# MULTIPLIQUEN su base (StatsMath.*_jugador) en vez de sumarse, para que el bakeo de nivel haga
# que cada punto nuevo rinda mas. Los enemigos lo dejan en false (formulas aditivas de siempre).
var stats_multiplicativas: bool = false
var crit_dmg: float = 0.0        # se suma al MULTIPLICADOR de daño critico (StatsMath.CRIT_MULT).
                                 # Sale del arma (base × rareza + Precision). Los enemigos no
                                 # llevan arma-con-rareza: se quedan en el ×1.25 base.
var precision: float = 0.0       # ACIERTO (mejora Precision): baja la evasion del rival
# CRITICO MAGICO (29/07). Van APARTE de crit_bonus/crit_dmg y no por mano a proposito: recitar un
# hechizo no se hace con una mano concreta, asi que no puede alternar en dual-wield. Salen de la
# mejora de Precision del BASTON y/o la VARITA, sumados en Game.ficha.loadout_mods(). Un guerrero que
# lance un hechizo los deja en 0 y critea solo con lo que le da su Destreza. Ver
# StatsMath.resolve_spell.
var crit_magico: float = 0.0     # se suma a la prob. de critico de los HECHIZOS
var crit_dmg_magico: float = 0.0 # se suma al multiplicador de daño critico de los HECHIZOS
var dano_tipo: int = 0           # 0 CORTE, 1 CONTUNDENTE (WeaponData.DanoTipo)
var aturdir_base: float = 0.0    # prob. base de aturdir/retrasar (contundentes)
var energia_regen: float = 0.0   # energia que repone el basico con esta arma (0 = default global)
# Estos NO cambian por mano (son del loadout entero):
var velocidad_mult: float = 1.0  # multiplica la velocidad de combate (turnos)
# Penalizacion por SOBREPESO del loadout (1.0 = sin sobrepeso, <1 mas lento). Es POR HUMANO: la
# comparten los combatientes de un mismo jugador, y en multi cada humano trae la suya (no la del
# anfitrion). La aplica el bucle de ATB de combat.gd. Ver Game.overload_speed_factor().
var overload_factor: float = 1.0
var defend_block: float = 0.2    # reduccion al Defender (base sin secundaria; capas: StatsMath.capa)
var evasion_penal: float = 0.0   # baja la esquiva propia (escudos)
# DEFENSA extra que solo cuenta el turno que eliges DEFENDER: la del escudo. No es armadura (esa
# va en extra_defense y protege siempre): un escudo solo para lo que le pones delante. Es lo que
# escala con el tier y la rareza del escudo, porque va por la mitigacion normal K/(K+DEF) y no
# tiene techo (a diferencia de defend_block). Ver Upgrades.shield_mods y StatsMath.resolve_attack.
var defend_defense: float = 0.0
# Y LA DEFENSA MAGICA del escudo (17/11), igual: solo el turno que Defiendes (o En guardia), y solo contra los golpes
# MAGICOS (StatsMath.resolve_magico_enemigo). Ver ShieldData.DEF_MAGICA_FRAC.
var defend_mdef: float = 0.0
# Cuanto de defend_block vale contra un golpe MAGICO: la mitad sin escudo, y con escudo lo de su tamaño
# (ShieldData.BLOQUEO_MAGIA_FRAC: la torre, que mas bloquea, la que menos para la magia).
var defend_bloqueo_magia: float = 0.5

# --- POSTURA DE CONTRAATAQUE del estoque ("En guardia", KAN-57). Flag TRANSITORIO que dura
# hasta tu proxima accion (como _player_defending, lo limpia el combate). Lleva sus propios
# numeros, copiados del AbilityData al activarla (data-driven). Neutros = sin postura. ---
var en_guardia: bool = false        # true = estas en la postura de guardia/contraataque
var guardia_spd_mult: float = 1.0   # multiplica tu velocidad mientras aguantas (< 1 = lento)
var guardia_contra_mult: float = 1.0    # daño del riposte al esquivar (vs un básico)
# (25/11) LA CAPA DE ESQUIVA DE LA GUARDIA: mientras estas en guardia, segunda tirada si el golpe pasa tu esquiva normal
# (antes se SUMABA en evasion_bonus y subia el techo al 65 %). Ver capas_esquiva y StatsMath.resolve_attack.
var guardia_capa: float = 0.0
# (25/11) ENCADENAR (Paso ligero): tu SIGUIENTE habilidad cuesta este % menos de energia (se gasta al pagarla).
var descuento_hab: float = 0.0
# (27/11, espada larga) INERCIA (Corte en cruz): tu siguiente ataque (basico o habilidad) hace este % de mas; se gasta al usarlo.
var extra_siguiente: float = 0.0
# (27/11) PARED (Tajo desarmante) y GUARDIA SOLIDA (Guardia rota): bloqueo de mas hasta su siguiente turno (lo quita el
# empezar su turno, CombatPantalla). (30/11) Va como CAPAS encima del defend_block: sumar con StatsMath.capa.
var bloqueo_extra: float = 0.0
# (27/11) LECCION MARCIAL (Estocada marcial): tu siguiente uso de ESA habilidad (ruta de su ficha -> % de mas) pega mas.
var extra_proxima_hab: Dictionary = {}
# (25/11) LO QUE TRAE LA GUARDIA DE SU ARBOL (AbilityData.guardia_*): solo mientras dura (salir_de_guardia lo quita).
var guardia_todos_lados: bool = false
var guardia_contra_critico: bool = false
var guardia_paso: float = 0.0
var guardia_respiro: float = 0.0
var guardia_paciencia: bool = false
var guardia_no_cae: bool = false
var guardia_contra_escudo: bool = false # lo que devuelves en la postura es un ESCUDAZO (Postura de rodela)

# Esquiva EXTRA por HABILIDADES/BUFFS (0 = ninguna). Generico: la suben la postura del
# estoque y (futuro) cualquier buff de esquiva. Si > 0, rompe el tope normal de esquiva
# (EVADE_MAX 0.35 -> EVADE_MAX_BUFF 0.65) en StatsMath.resolve_attack.
var evasion_bonus: float = 0.0
# (24/11) DE QUE BANDO Y DE QUE NIVEL DE PISO es (lo pone EnemyData.crear_combatant): el veneno que le entra va por la tabla
# de su bando y el nivel de su piso (StatusEffects.veneno_base). Los tuyos usan su nivel.
var es_enemigo: bool = false
var nivel_piso: int = 1


# --- RIPOSTE AL BLOQUEAR (la personalidad del escudo PEQUEÑO) ---
# El estoque ripostea al ESQUIVAR (en_guardia, arriba); la rodela ripostea al BLOQUEAR. Son dos
# cosas distintas y pueden convivir en el mismo personaje: result.evaded bifurca, asi que un mismo
# golpe nunca dispara las dos.
# NO es permanente: solo salta con la guardia arriba (Defender o bloqueo_turnos), igual que la
# autorregeneracion. Y va por PROBABILIDAD porque devolver CADA golpe parado es roto.
# Estos dos los pone Game desde el escudo equipado; 0 = este escudo no ripostea.
var escudo_contra_prob: float = 0.0   # probabilidad de devolver el golpe que paras
var escudo_contra_mult: float = 0.0   # fraccion del daño con la que lo devuelves
# (26/11) ESCUDO QUE DEVUELVE (Avance cubierto): probabilidad DE MAS hasta su siguiente turno (la quita el empezar su turno).
var escudo_contra_extra: float = 0.0
# (26/11) LLEGAR CUBIERTO (Avance cubierto): turnos SUYOS de mas que sigue en guardia (los gasta el empezar su turno).
var guardia_turnos_quedan: int = 0

# --- COBERTURA / CUBRIR A UN ALIADO (la personalidad del escudo GRANDE) ---
# "Yo recibo tus golpes": mientras dure, los golpes que el sorteo manda al PROTEGIDO llegan a
# ESTE combatiente. No es un estado de status_effects porque no tiene magnitud ni stacks ni corre
# fuera de combate: es una relacion entre dos combatientes y punto.
# El golpe se resuelve entero contra el que cubre, asi que su defensa, su defend_defense y su
# bloqueo entran solos -- que es justo lo que se busca: te tapa con SU escudo.
# Ver combat.gd._elegir_objetivo_enemigo (la redireccion) y AbilityData.protege_turnos.
# La pareja va en LOS DOS SENTIDOS a proposito. El de vuelta ('protegido_por') es el que lee la
# redireccion, que corre en cada sorteo de objetivo: asi es mirar un campo y no recorrer a todos
# los aliados preguntando "¿cubres a este?". Y tenerlos los dos deja romper la pareja entera desde
# cualquiera de las dos puntas cuando uno cae, que es la mitad de los bugs de puntero colgado.
# Quien los toca, los toca por pares: ver combat.gd._romper_cobertura.
var protegiendo_a: Combatant = null   # a QUIEN cubro (null = a nadie)
# A QUIEN ESCOLTA (la Escolta del escudo): solo entra detras de los golpes de ese. null = de cualquiera de los
# tuyos (lo de antes, por si algo le pone el estado sin pasar por la habilidad).
var escoltando_a: Combatant = null
var protegido_por: Combatant = null   # QUIEN se pone delante de mi
var proteger_turnos: int = 0          # turnos que me quedan cubriendole. Baja 1 por turno mio.

# --- AGGRO / PROVOCACION (rol de tanque) ---
# Peso PASIVO al sortear a quien pega el enemigo (1.0 = uno mas del monton). Llevar ESCUDO lo sube
# SIN gastar turno: el que va tapado y plantado delante se come mas golpes de forma natural. Lo pone
# Game al montar el combatiente (ver crear_player_combatant). Los enemigos se quedan en 1.0.
var aggro_base: float = 1.0
const AGGRO_ESCUDO := 2.0   # llevar escudo = el doble de probable que te elijan a ti

# Turnos que le quedan a ESTE combatiente PROVOCANDO. Mientras > 0, MULTIPLICA su aggro (ver
# combat.gd.PROVOCA_PESO y _elegir_objetivo_enemigo). Estado POR COMBATE (un Combatant nuevo por
# combate -> arranca a 0). Lo pone la habilidad de escudo; baja 1 por turno suyo.
var provocar_turnos: int = 0
# EN EL MAPA, A QUIEN provoca: los enemigos que pillo la huella de la Provocacion (25/09). Vacio = a todos
# (la fila, donde no hay huella). Solo lo mira quien lleva la pelea, que es quien mueve a los enemigos.
var provocados: Array = []
var menos_por_nivel: Dictionary = {}   # (10/12) Provocacion y Muro por nivel (habilidad_por_nivel.gd)

# --- FOCO ARCANO (Canalización reworkeada, KAN-56/57) ---
# Cargas que amplifican tus HECHIZOS: cada hechizo OFENSIVO que lanzas gasta 1 y pega
# +FOCO_BONUS. No expiran por turnos (aguantan el canto largo); se resetean por combate.
var foco_cargas: int = 0
const FOCO_BONUS := 0.30   # +30% de daño al hechizo con carga de Foco arcano

# --- ARMADURA (loadout de 5 piezas, ver Game.ficha.armor_mods()). Neutros por defecto,
# asi un combatiente SIN armadura (enemigos) se comporta igual que antes. ---
var extra_defense: float = 0.0   # DEF plana ADITIVA de la armadura (sube la mitigacion)
var armor_reduction: float = 0.0 # % de reduccion de dano (SIEMPRE activo, acotado)
# Lo MISMO contra la MAGIA (08/10/2026): DEF magica plana de la armadura (entra en la base que
# multiplica la Voluntad, como extra_defense con la Resistencia) y su % propio, al reves que el fisico.
var extra_magic_def: float = 0.0
var armor_reduction_magica: float = 0.0
var crit_resist: float = 0.0     # RESIST. CRITICOS (armadura pesada): baja el crit del atacante

# MANOS del loadout: 1 (arma sola / 2 manos / con escudo) o 2 (dual-wield). Cada
# mano es un Dictionary {nombre, motion_value, ataque_arma, crit_bonus, dano_tipo,
# aturdir_base}. Se ALTERNAN por golpe (advance_hand). Vacio = enemigos (sin arma).
var hands: Array = []
var _hand_idx: int = 0
# De la mano activa: fraccion de la defensa del objetivo que ignora (ligeras). Sin arma (enemigos)
# se queda en 0. Ver Upgrades.PENETRACION_POR_TIPO.
var penetracion: float = 0.0
# Mapa AbilityData -> [indices de mano que la aportan] (KAN-57). Lo rellena Game.
# Sirve para el DUAL: una habilidad solo usa su version dual si AMBAS armas la traen.
var ability_hands: Dictionary = {}
# HASTA DONDE LLEGA SU GOLPE en la pelea del mapa, en px de hueco entre cuerpos (ver
# WeaponData.alcance). El jugador lo coge de la MANO ACTIVA (_apply_hand), el enemigo de su ficha
# (EnemyData.crear_combatant). 0 = nadie lo ha dicho: la pelea usa su minimo.
var alcance: float = 0.0

# --- MODO PRUEBA (dev): muñeco de DPS / pegador de armadura ---
# es_dummy = este combatiente es un muñeco de pruebas (el combate loguea el DPS).
var es_dummy: bool = false
# dummy_dmg_out_mult multiplica el daño que HACE (Saco = 0: no pega). Neutro = 1.
var dummy_dmg_out_mult: float = 1.0
# Si >= 0, spd() devuelve esto (velocidad ESTANDAR fija, para cadencia de turnos regular).
var dummy_speed_override: float = -1.0
# invulnerable = no pierde vida (tests largos sin morir); el daño recibido se sigue logueando.
var invulnerable: bool = false

# --- ESTADOS ALTERADOS (KAN-58) ---
# Estados ACTIVOS sobre este combatiente (Array[StatusEffects.Instance]). El motor
# (apply/tick/agregadores) vive aqui; las definiciones en status_effects.gd.
var statuses: Array = []

# Estados que este combatiente aplica AL GOLPEAR (KAN-58 Fase 3). Array[StatusApplication].
# Lo rellena EnemyData (slimes: pegajoso/veneno) o el arma del jugador (futuro: sangrado).
var on_hit: Array = []
# Y lo que devuelve AL SER GOLPEADO de cerca (EnemyData.al_ser_golpeado): estados, probabilidad y su dibujo.
var al_ser_golpeado: Array = []
var al_ser_golpeado_prob: float = 0.0
var al_ser_golpeado_fx: int = -1
# Las pasivas de las bestias (EnemyData.caparazon_frente y compañia). 'regen_cortada' = turnos suyos que le quedan
# sin curarse (lo pone el elemento que se la corta, ver marcar_regen_cortada).
var caparazon_frente: float = 1.0
var volteo_mult: float = 1.0
var olor_sangre_mult: float = 1.0
# Contra las flechas que se le clavan (EnemyData.dureza / rompe_flechas). Los tuyos no los usan.
var dureza: float = 2.0
var rompe_flechas: float = 0.0
var regen_turno: float = 0.0
var regen_corta_elem: int = 0
var regen_corta_turnos: int = 2
# (02/11, la garrapata del ambar, ver EnemyData) ENGORDA Y REVIENTA: lo hinchada que va (0..hincha_tope) y su reventon.
var hinchazon: int = 0
var hincha_tope: int = 0
var revienta_radio: float = 30.0
var revienta_mult: float = 0.4
var revienta_veneno: float = 0.5
var regen_cortada: int = 0
# Las del repaso de pasivas (30/09): ver EnemyData.
var camada_mult: float = 1.0
# RABIA DEL GUARDIAN (el Minotauro, 01/10): ver EnemyData.rabia_umbral.
var rabia_umbral: float = 0.0
var rabia_mult: float = 1.3
var rabia_velocidad: float = 1.25

var camada_salto: float = 0.0
var camada_radio: float = 80.0
var emboscada_mult: float = 1.0
var reflejo_prob: float = 0.0
var ecolocaliza: bool = false
var evita_tanque: bool = false
# Los constructos (30/09): ver EnemyData.
var ablanda_elem: int = 0
var ablanda_mult: float = 1.3
var ablanda_turnos: int = 2
var ablandado: int = 0            # turnos suyos que le quedan blando (Barro cocido: el agua)
var cuece_elem: int = 0
var cuece_mult: float = 0.7
var cocido: int = 0               # turnos suyos que le quedan cocido (Barro cocido: el fuego)
var posada_mult: float = 1.0
var posada: bool = true           # lo pone CombatTactico._tick_posadas (no se ha movido desde que empezo su turno)
var imparable: bool = false
var anim_basico: StringName = &""   # ver EnemyData.anim_basico

# VUELA SIEMPRE (05/11, polilla y chillon): el cuerpo a cuerpo les llega igual (eso es volando()), pero el viento les da de lleno.
var vuela: bool = false
var al_ser_golpeado_texto: String = ""

# LA TABLA DE AMENAZA de este enemigo (30/09, como en el WoW): cuanta le ha generado cada uno de los tuyos
# (Combatant -> float). La sube el daño que le hacen (Pantalla._apuntar_dano), las curas (a todos, la mitad y
# repartida) y la Provocacion (te pone arriba); se enfria al empezar cada turno suyo. La lee su reparto de objetivo
# (CombatObjetivos._peso_aggro). Solo la lleva quien resuelve la pelea (y se guarda con ella: CombatEspejo._volatil).
var amenaza: Dictionary = {}
# Cuanta amenaza genera ESTE (si es de los tuyos) por cada punto que pega o cura: la del escudo que lleve
# (ShieldData.amenaza_mult: 2,5 / 3,25 / 4), 1 sin escudo. Lo pone Game al montar su combatiente.
var amenaza_gen: float = 1.0
# (12/12) RENACE (Manto aureo, nodos_mantos): si cae con esto > 0, se levanta con esa parte de su vida (una vez) y avisa.
var renace: float = 0.0
var al_renacer: Callable
var pacto: int = 0          # (12/12, Manto umbrio) PACTO: si cae, aguanta estos turnos suyos como sombra (ultimo_aliento.gd)
var en_pacto: int = 0       # los que le quedan de sombra (+1: el ultimo es el de la cuenta); 0 = no esta en pacto
var al_pactar: Callable
const AMENAZA_ENFRIA := 0.8

# HABILIDADES del enemigo (Array[AbilityData]) y probabilidad de usar una cada turno.
# Las rellena EnemyData; el jugador no las usa por aqui (tira de su loadout). Ver combat.gd.
# OJO: se llama 'habilidades' (no 'abilities') para no chocar con 'abilities' (las 5 stats).
var habilidades: Array = []
var prob_habilidad: float = 0.5
# (09/11) TU PERSONAJE FLORECIDO: juega en el bando del hongo pero con la ENERGIA de jugador (no con prob_habilidad):
# en su turno usa una habilidad de 'habilidades' si le llega la energia (la gasta) y si no pega el basico (la repone).
var energia_de_jugador: bool = false
var prob_apartarse: float = 0.33   # (enemigos) ver EnemyData.prob_apartarse

# Resistencia a ESTADOS alterados (0..1): MULTIPLICA a la baja la probabilidad de que
# te apliquen un estado negativo. La aporta la mejora Resistencia de la armadura (KAN-58).
var status_resist: float = 0.0

# Resistencia al ATURDIR/RETRASO (0..1): baja la probabilidad de que un arma contundente
# (martillo/maza) te aturda o te retrase el turno. 1 = casi inmune. Es un RASGO del bicho
# (los de piedra: gólems, gárgolas, colosos, aguantan el mazazo sin descomponerse). Ver
# stun_taken_mult() y EnemyData.resist_aturdir.
var stun_resist: float = 0.0

# --- SISTEMA ELEMENTAL (KAN-58) ---
# Afinidad propia; su perfil por defecto (Elementos.PERFIL_DEFECTO) define que resiste/le
# duele. resist_elemental = override arbitrario (Elemento -> mult), gana a la tabla (un
# minotauro puede resistir Fuego sin ser de fuego). inmune_estados = ids de StatusEffects.Id
# que este combatiente NO puede recibir (slime de fuego: inmune a Quemadura). Los rellena
# EnemyData; el jugador los deja neutros por ahora.
var elemento: int = Elementos.Elemento.NINGUNO
# COLOR con el que se ve este combatiente en el mapa. Lo rellena EnemyData.crear_combatant()
# con su color_visual(t). Es dato de PRESENTACION, no de combate: existe aqui porque la
# pantalla de combate solo recibe Combatants, y necesita pintar el marcador de la barra de
# accion con el mismo color que tiene el bicho en la mazmorra. El JUGADOR no lo usa (su
# aspecto sale de Game.player_color / Game.caras.material_cuerpo()).
var color_visual: Color = Color(0.9, 0.35, 0.3)
# JEFE que se queda SIEMPRE en el centro de la fila (ver EnemyData.centrado_en_fila). Como el
# color, es dato de PRESENTACION que viaja aqui porque la pantalla de combate solo ve Combatants.
var centrado_en_fila: bool = false
# DE QUIEN ES este aliado (el uid de su personaje), para colocarlo en la fila segun la FORMACION comun
# (ver net_formacion.gd y combat_altas._fila_visual_aliados). Vacio en los enemigos. Dato de
# presentacion como el de arriba: viaja al espejo en el roster.
var uid_formacion: String = ""
# DE DONDE SACAR SU SPRITE: la ruta del .tres de su EnemyData, y la 't' con la que se genero (que
# es la que decide su variante, ver SpritesEnemigo.clave_de). Vacia = sin sprite, se queda con la
# figura de color.
#
# Va la RUTA y no el recurso porque esto tiene que cruzar la red: el espejo monta maniquis que
# nunca han visto un EnemyData, asi que con la ruta la carga el solo y ve los mismos bichos que
# quien lleva la pelea. Mismo motivo que color_visual y fx_basico para vivir aqui.
var sprite_res: String = ""
var sprite_t: float = 0.5
# ES UN JEFE. Dato de presentacion, aqui por lo mismo que color_visual: lo pone Game al montar la
# pelea desde el nodo del mundo (la bandera es del nodo, la reparte dungeon_floor). Existe porque la
# MUSICA de jefe se decidia mirando _active_enemies, que en la maquina que solo ESPEJA la pelea esta
# vacio: quien se unia a la pelea de un jefe la peleaba con la musica de rata. Viajando en el roster,
# el espejo sabe a que se enfrenta.
var es_jefe: bool = false
# ES UN MUTANTE (el "mini-jefe"): el mismo bicho de siempre pero mucho mas bruto. Lo pone
# EnemyData.crear_combatant desde la bandera del nodo del mundo, igual que es_jefe y por lo mismo
# (el que solo ESPEJA la pelea no tiene el nodo). Sus multiplicadores ya vienen aplicados en las
# stats; esto queda para lo que necesita saberlo DESPUES: cuanta excelia da (ver
# combat._poder_enemigo) y como se presenta.
var mutante: bool = false
# CUAL (06/10, el arbol de mutaciones: brotado, punzante...). Vacio = el mutante generico (o ninguno).
var mutacion: StringName = &""
# Su GRADO (0 normal, 1 mutante, 2 la siguiente): elige la tabla de multiplicadores (poder, escala).
var grado_mut: int = 0
# LAS PASIVAS DE SU MUTACION (06/10, ver MutacionData): espinas al recibir un golpe cuerpo a cuerpo, y dividirse al morir.
var espinas: bool = false
var espinas_prob: float = 0.0
var espinas_dano: float = 0.0
var se_divide: bool = false
var _dividido: bool = false
# (06/10, el miasma y el pestilente) REVIENTA AL MORIR (la nube que deja) y ACIDO EN LA PIEL (Debil al que le pega).
var revienta_al_morir: AbilityData = null
var _reventado: bool = false
var acido_piel: bool = false
var acido_prob: float = 0.0
var acido_efectos: Array = []
# (06/10, los del slime de fuego) Su pasiva al ser golpeado (Cuerpo ardiente, la ceniza) se APAGA si esta MOJADO.
var pasiva_se_apaga_mojado: bool = false
# La OBSIDIANA: le hacen mas daño las armas CONTUNDENTES (x esto) y, a veces, te DEVUELVE un CORTE (una fraccion del daño).
var fragil_contundente: float = 1.0
var devuelve_corte_prob: float = 0.0
var devuelve_corte_frac: float = 0.0
# (30/10, los mutantes de la rata) RESISTE MAGIA (la drusa: x esto el daño magico que le entra), SIGILO DE VERDAD al
# empezar su turno (la sombria: prob. de quedar EN_SOMBRAS) y el SALTO AL ESQUIVAR cuerpo a cuerpo (px). Ver MutacionData.
var resiste_magia: float = 1.0
var sigilo_prob: float = 0.0
var salto_esquiva: float = 0.0
# (20/11, los del acechador) PACIENCIA DEL CAZADOR (ver MutacionData): turnos que hacen falta, el extra del golpe, lo que
# lleva cargado y si el golpe de ESTE turno sale desde las sombras (y si llego a soltarlo).
var paciencia_turnos: int = 0
var paciencia_extra: float = 0.5
var paciencia_carga: int = 0
var paciencia_golpe: bool = false
var paciencia_soltada: bool = false
var paciencia_marca: bool = false   # este turno su ataque ha acertado a alguien con la Marca de la luna (+1 al acabar)
# (20/11, el Cazador lunar) FASES DE LA LUNA (ver MutacionData): la de ESTE turno suyo (-1 = no tiene) y cuantas lleva.
const FASE_NUEVA := 0
const FASE_CRECIENTE := 1
const FASE_LLENA := 2
const FASE_MENGUANTE := 3
var fases_luna: bool = false
var fase_luna: int = -1
var turnos_luna: int = 0
var luna_vel: float = 0.2
var luna_magia: float = 0.4
var luna_cura: float = 0.06
# (20/11) EL SET NOCHE DE LUNA (runas del acechador, Runas.aplicar): los turnos del portador ciclan las mismas fases (fase_luna,
# turnos_luna; luna_vel, luna_magia y luna_cura con los numeros del set) y ademas: Esquiva en NUEVA (runa_luna_esq) y, en
# LLENA, el daño magico y recitar dos frases (CombatMagia._responder_frase). runa_vel_recitado: sus 2 piezas.
var runa_luna: bool = false
var runa_luna_esq: float = 0.0
var runa_vel_recitado: float = 0.0
# (05/11, los de la Segadora, ver MutacionData) ZONA DE SIEGA, CORTES DE VIENTO y VUELO CORTO.
var zona_siega: float = 0.0
var cortes_viento: float = 0.0
var cortes_melee_mult: float = 1.0
var vuelo_corto_prob: float = 0.0
# (31/10, los mutantes del rey rata, ver MutacionData) LLAMADA, ESCUDO DE CARNE, FURIA DE REY, A MI ESPALDA, FRENTE
# BLINDADO y ARMA A LA CAMADA.
var llamada_min: int = 0
var llamada_max: int = 0
var llamada_tope: int = 4
var escudo_carne_prob: float = 0.0
var escudo_carne_frac: float = 0.5
var furia_por_muerte: float = 0.0
var furia_max: int = 3
var furia_turnos: int = 3
var espalda_vida: float = 0.0
var espalda_prob: float = 0.5
var frente_blindado: float = 0.0
var frente_angulo: float = 120.0
var camada_acorazada: bool = false
var acorazada_vida: float = 1.5
var acorazada_lenta: float = 0.75
# (31/10, el Jabali ancestral, ver MutacionData) ESPORAS, DRUSAS QUE REFLEJAN y CHEPA QUE AGUANTA.
var esporas_prob: float = 0.0
var esporas_radio: float = 40.0
var esporas_veneno: float = 0.6
var reflejo_magia: float = 0.0
var reflejo_angulo: float = 120.0
var chepa_areas: float = 0.0
# (02/11, el Tocon ambarino, ver MutacionData) LA COSTRA DE AMBAR: lo que le queda, con lo que empieza (0 = no tiene),
# cuantos turnos suyos le faltan para volver a brotar rota, y la marca de que se acaba de romper (la recoge la pelea al
# acabar la accion: combat.final_pelea._tras_accion_jugador_varios suelta el bicho).
# LAS CARGAS (03/11, las arañas mutantes, ver MutacionData): quien lleva la pelea las suma y suelta el estallido.
var cargas: int = 0
var carga_tope: int = 0
var carga_elemento: int = -1
var carga_estallido: AbilityData = null
# EL CAPULLO DE CENIZA (03/11): a quien tiene dentro y quien lo ha tejido. Con madre = es un capullo: no juega turnos.
var capullo_presa: Combatant = null
var capullo_madre: Combatant = null
# (14/12) UN TROZO DE MURO de la Encerrona (muros.gd): no juega turnos, no sale en la barra de acciones, no le entra ningun estado.
var es_muro: bool = false
var muro_para: float = 0.0   # (14/12) MURO QUE PARA del Señor del laberinto: prob de parar la magia o la flecha (muros_hab.gd)
# (14/12) LA BARRA DE ALMAS del Rey inmortal (ver combatant/alma.gd). 'recompone' > 0 = desmoronado, hasta su turno.
var alma: float = 0.0
var alma_max: float = 0.0
var alma_vuelve: float = 0.35
var recompone: int = 0
var vis_alma: float = -1.0
var alma_parte: float = 0.0
var alma_frame: int = -1
var rebote_mult: float = 0.0   # el rebote de la Araña tormentosa (ver MutacionData)
var rebote_radio: float = 0.0
var costra: float = 0.0
var costra_max: float = 0.0
var costra_turnos: int = 3
var costra_espera: int = 0
var costra_tope: int = 2
var costra_bichos: Array = []
var costra_rota: bool = false
# (02/11, el Espantajo, ver MutacionData) CHUPAR A LOS ENRAIZADOS: lo que les quita de su vida maxima cada turno suyo.
var chupa_enraizados: float = 0.0
# (09/11, los mutantes del MICONIDO, ver MutacionData) LUZ QUE ATRAE: a quien acerca al empezar su turno, y cuanto.
var atrae_radio: float = 0.0
var atrae_px: float = 15.0
# (13/11, el Ojo de la tormenta) TENTACULOS QUE CUELGAN: ver MutacionData. 0 = no.
var tentaculos_hueco: float = 0.0
var tentaculos_mult: float = 0.35
var tentaculos_elem: int = 3
# Lo que anda en el mapa en su turno, por esto (la rata acorazada: CombatTactico.radio_de).
var mov_mult: float = 1.0
# (06/10, los del slime ABISAL) DEJA ESTRELLAS al moverse en la pelea (las piezas de sus ataques, ver
# CombatTactico.poner_estrella) y TODO LO VE (el de mil ojos: sin emboscada contra el, ve el sigilo, mas precision).
var deja_estrellas: bool = false
var estrellas_max: int = 6
var todo_lo_ve: bool = false
# (07/10, la escarcha, ver MutacionData) el aura fria. (Su 'mojado se hiela' es desde el 12/11 la ley del hielo para
# todos: golpe de Hielo sobre un Mojado = Congelado, CombatEfectos._reacciones.)
var aura_fria: bool = false
var aura_prob: float = 0.0
var aura_efectos: Array = []
# (07/10, los mutantes del Rey Slime, ver MutacionData) ORDEN REAL, ESCUDO DE SUBDITOS y TRIBUTO (el tirano); RABIA POR
# TRAMOS (el destronado). 'orden_espera' = los turnos suyos que le faltan para la siguiente Orden real (0 = ya).
var orden_real: bool = false
# EL REY (el de la corona, mute o no): nunca es subdito de otro rey (ni le cubre, ni le paga tributo, ni obedece el Decreto).
var es_rey: bool = false
var orden_cada: int = 2
var orden_pool: Array = []
var orden_espera: int = 0
var escudo_subditos_prob: float = 0.0
var tributo_cura: float = 0.0
var rabia_tramo: float = 0.0
var rabia_por_tramo: float = 0.0
var rabia_tramos_max: int = 0
var rabia_tramos_velocidad: bool = true   # (02/11) el Espantajo: sus tramos no le dan velocidad, solo daño
# EL DECRETO (el tirano): el marcado (estado DECRETO) se lleva este extra de daño de los subditos.
var decreto_mult: float = 1.0
# FICHA DE ESCAPARATE para pintar el muñeco de un aliado ESPEJADO. Solo la rellena combat.gd al
# montar un maniqui desde el roster; en la maquina que ejecuta la pelea es null y el muñeco sale de
# Game.estados_mapa.pj_de_combatant, como siempre. Es Resource y no PersonajeData para no atar Combatant (que es
# puro modelo de combate) a la ficha del jugador.
var pj_escaparate: Resource = null
# COMO PEGA cuando NO usa habilidad. Las habilidades piden su dibujo por AbilityData.fx_estilo,
# pero el ataque basico no pasa por ninguna habilidad, asi que su aspecto tiene que venir del
# propio bicho: sin esto una rata lanza dentelladas al usar tecnica y da empujones de tarjeta el
# resto del turno. -1 = MELEE de siempre. Igual que color_visual, es dato de PRESENTACION que
# viaja aqui porque la pantalla de combate solo ve Combatants.
var fx_basico: int = -1
var fx_basico_mapa: int = -1   # EnemyData.fx_basico_mapa: lo que pinta su basico en el mapa
# QUE ESCUDO LLEVA, para dibujarlo: un ShieldData.Tamano (-1 = ninguno). Los tres escudos del juego
# se distinguen por el TAMAÑO -- es su eje de balance, el bloqueo va por ahi y ni el tier ni la
# rareza lo tocan -- asi que tienen que distinguirse tambien de un vistazo, y hasta ahora los tres
# pintaban la misma chapa.
#
# Va aqui por lo mismo que fx_basico y color_visual: la pantalla de combate solo ve Combatants, y
# ademas asi NO hay que mandarlo por red -- el espejo resuelve al atacante con _de_codigo y ese
# Combatant ya trae el suyo, igual que ya pasa con el color.
var fx_escudo: int = -1
# FRANJA de la afinidad: 1.0 = PURO (una criatura hecha del elemento: ×0.5 / ×1.5), menos =
# mas suave. Un cuerpo imbuido va a INTENSIDAD_IMBUIDO (0.4 -> ×0.8 / ×1.2): no es lo mismo
# SER de fuego que haberte echado un manto por encima. No afecta a inmunidades (son binarias).
var elemento_intensidad: float = Elementos.INTENSIDAD_PURA
var resist_elemental: Dictionary = {}
# --- LAS RUNAS (08/10/2026, fase 5): las rellena Runas.aplicar con lo que lleva puesto. Cero en los enemigos. ---
var runa_dano_elem: Dictionary = {}     # {Elemento: +%} a la porcion imbuida y a los hechizos de ese elemento
var runa_resist_elem: Dictionary = {}   # {Elemento: -%} de lo que te entra de ese elemento
var runa_def_pct: float = 0.0          # Defensa % y Defensa magica %, sobre la de verdad (def_value / mdef_value)
var runa_mdef_pct: float = 0.0
var runa_vel: float = 0.0              # Velocidad plana, sumada a la base (en _spd_base)
var runa_dano_hab: float = 0.0          # +% a las habilidades
var runa_dano_jefes: float = 0.0        # +% contra mutantes y jefes
var runa_final_fis: float = 0.0         # daño final: un % del golpe ENCIMA, sin mitigar
var runa_final_mag: float = 0.0
var runa_cura_recibida: float = 0.0
var runa_menos_dot: float = 0.0         # -% del daño de los estados (veneno, quemadura...)
var runa_crit_ciego: float = 0.0        # set Cielo nocturno: prob. de cegar al critear
var runa_ignicion_prob: float = 0.0     # set Ignicion: + prob. de prender Quemadura...
var runa_ignicion_dano: float = 0.0     # ...y lo que arde de mas
var runa_alcantarilla_prob: float = 0.0  # set Alcantarilla (30/10): + prob. de abrir Sangrado...
var runa_alcantarilla_dano: float = 0.0  # ...y + este % del golpe que lo abre
var runa_estampida_prob: float = 0.0    # set Estampida (14/12, estampida.gd): prob. de soltar el toro, su % de Ataque y lo que empuja
var runa_estampida_dano: float = 0.0
var runa_estampida_empuja: float = 0.0
var runa_hilo_prob: float = 0.0         # set Hilo conductor (03/11): prob. de que el golpe rebote en rayo...
var runa_hilo_dano: float = 0.0         # ...con este % del golpe...
var runa_hilo_radio: float = 0.0        # ...a un enemigo a esta distancia del golpeado
# set FILO DE AIRE (05/11, la segadora): tus golpes de arma se alargan con un corte de VIENTO de runa_filo_dano x LO QUE SU HABILIDAD LE HARIA (06/11; CombatHabilidades.dano_de_habilidad_contra) a
# quien la forma normal no toco: conos y circulos +runa_filo_mas de radio, lineas +runa_filo_linea, a uno runa_filo_detras px.
var runa_filo_dano: float = 0.0
# set CONTAGIO (10/11, el micónido): al derrotar a un enemigo envenenado, revienta en esporas: a cada enemigo a menos de
# runa_contagio_radio del borde de su cuerpo, Veneno con runa_contagio_prob (sin daño; en cadena).
var runa_contagio_radio: float = 0.0
var runa_contagio_prob: float = 0.0
# set CONCENTRACION (12/11, la Polilla insomne): cada frase bien recitada, una carga de Id.CONCENTRACION (+ este % de daño
# magico cada una) hasta runa_concentracion_max; fallar una frase las quita todas (CombatMagia).
var runa_concentracion_por: float = 0.0
var runa_concentracion_max: int = 0
var runa_filo_mas: float = 0.0
var runa_filo_linea: float = 0.0
var runa_filo_detras: float = 0.0
var runa_musgo_reduce: float = 0.0     # set Musgo viejo (31/10): -% de los golpes de AREA (no quemado)
var runa_ambar: float = 0.0            # set Ambar (03/11): capa de ambar (fraccion de tu vida) = la COSTRA de arriba...
var runa_ambar_turnos: int = 3         # ...que, rota, vuelve a los tantos turnos tuyos
var runa_sangre_real_carga: float = 0.0  # set Sangre real (31/10): +% de daño por carga de Sangrado de TODOS los enemigos...
var runa_sangre_real_max: float = 0.0    # ...hasta este extra
var runa_miasma_carga: float = 0.0      # set Miasma: +% de daño por carga de veneno del objetivo...
var runa_miasma_max: int = 0            # ...hasta tantas cargas...
var runa_miasma_turnos: int = 0         # ...y el veneno que pones dura mas
var runa_gordo_umbral: float = 0.0      # set Masa gelatinosa: el primer golpe de mas de este % de tu vida...
var runa_gordo_reduce: float = 0.0      # ...entra esto menos (una vez por pelea)
var runa_gordo_usado: bool = false
var runa_pegajoso: float = 0.0          # ...y a quien te pega cuerpo a cuerpo le deja Pegajoso
var runa_marea: float = 0.0             # set Marea: escudo de agua al empezar (fraccion de tu vida)
var runa_escudo_agua: float = 0.0       # lo que le queda al escudo
var escudo_luz: bool = false            # (06/12) el escudo de esa capa es el ESCUDO DE LUZ (Luz restauradora): halo y alas
var runa_escudo_max: float = 0.0        # con lo que empezo (para la burbuja y el tramo azul de su barra, 09/10)
var runa_agua_paradas: int = 0          # cuantos Lento/Congelacion ha parado (la burbuja destella al subir)
var runa_agua_rota: bool = false        # se acaba de romper (quien lo rompio se moja: combat_enemigos)
# (13/11) set JAULA DE FARADAY: al LANZAR un hechizo, escudo = su coste de maná base x esto, en la MISMA capa que el de
# agua (las dos son de armadura: nunca juntas). Lo propio de la Marea (parar Lento/Frio, mojar al que lo rompe) no va aqui.
var runa_jaula: float = 0.0
# (18/11) set BOCA DE LAS SIMAS (la chupasimas): sus golpes FISICOS le curan runa_boca_vida del daño hecho y sus hechizos le
# devuelven runa_boca_mana de su coste de maná, con un TOPE FIJO por turno suyo (no un %: al subir de nivel se queda corto
# y empuja a buscar algo mejor). Lo ya restaurado este turno, en boca_*_turno (se vacia al empezar su turno).
var runa_boca_vida: float = 0.0
var runa_boca_mana: float = 0.0
var runa_boca_tope_vida: float = 0.0
var runa_boca_tope_mana: float = 0.0
var boca_vida_turno: float = 0.0
var boca_mana_turno: float = 0.0
var runa_corona_aliados: float = 0.0    # set Corona: -% a los aliados pegados a ti...
var runa_corona_umbral: float = 0.0     # ...y si uno baja de esta vida, provocas
var runa_corona_turnos: int = 0
var runa_corona_usada: bool = false
var inmune_estados: Array = []
# Vulnerabilidad/aguante a UN estado concreto: {StatusEffects.Id: delta_de_resistencia}.
# Negativo = le prende mas facil. Lo rellena EnemyData; ver el comentario de resist_estados().
var resist_estado: Dictionary = {}

# Elemento del que va tu GOLPE ENTERO (lo usan los enemigos: el slime de fuego pega fuego).
# En el JUGADOR se queda siempre NINGUNO: su daño elemental sale de la IMBUICION (abajo), no
# de teñir el golpe entero — si no, contra un enemigo resistente se le partiria el daño base.
var elemento_ataque: int = Elementos.Elemento.NINGUNO

# --- SEQUITO (mecanica del Rey Slime, jefe del piso 6) ---
# es_slime: etiqueta de familia (lo cuenta el escudo del Rey). sequito_reduccion_* : config del
# escudo (0 = sin mecanica, solo el Rey los pone). battle_enemies: referencia al roster ENTERO de
# la pelea (vivos y muertos), que inyecta combat.gd en setup para poder contar slimes vivos en el
# instante del golpe. Sin roster (fuera de combate / tests) la reduccion es 0.
var es_slime: bool = false
var sequito_reduccion_por_slime: float = 0.0
var sequito_reduccion_max: float = 0.0
var battle_enemies: Array = []

# --- PASIVAS SLAYER (del jugador) ---
# familia: a que familia pertenece ESTE combatiente (EnemyData.Familia; 0 = NINGUNA). Los slayer del
# jugador leen la del defensor (para pegar mas) y la del atacante (para encajar menos).
# mult_vs_familia / mult_from_familia: {familia: mult} que sella Game en el Combatant del JUGADOR por
# cada slayer que tenga (los enemigos los dejan vacios -> 1.0, sin efecto). Ver resolve_attack.
var familia: int = 0
var mult_vs_familia: Dictionary = {}
var mult_from_familia: Dictionary = {}

# --- IMBUICION (buff por combate, como foco_cargas) ---
# Añade una PORCION de daño elemental a tus golpes de arma: daño × (1 + imbue_pct × mult_elem).
# Es porcentual a proposito: escala sola con Fuerza/arma/mejoras/criticos y nunca hay que
# retunearla. La de CUERPO ademas fija tu 'elemento' (afinidad) -> resistencias, debilidades
# e inmunidades por la tabla; al expirar vuelve a NINGUNO.
var imbue_elemento: int = Elementos.Elemento.NINGUNO
var imbue_pct: float = 0.0
# Dura ATAQUES, no turnos: se gasta un uso por cada ATAQUE que lanzas (basico o habilidad),
# no por cada turno que pasa. Si durase turnos, recitar un conjuro largo te la fundiria antes
# de llegar a pegar un solo golpe con ella.
var imbue_usos: int = 0
var imbue_cuerpo: bool = false
# PRISMATICA (el Manto prismatico, 26/09: "que pegue de un elemento aleatorio cada vez y defienda de random
# tambien, es mas gracioso asi"): el elemento se SORTEA en cada golpe que das y en cada uno que recibes
# (rodar_prisma). imbue_elemento guarda el ultimo que salio.
var imbue_prisma: bool = false
var imbue_cod_red: int = -1   # (13/12) en el espejo: como se ve su imbuicion (ImbueVisual), que llega en la instantanea
var heraldo_corona: int = 0   # (13/12) la corona del Heraldo del Vacío: 0-6 esquirlas, 8 + n = despierto (nodos_heraldo.gd)
# ESTADO que aplican tus golpes imbuidos (Quemadura / Rayo / Mojado) y su probabilidad BASE
# (en igualdad de poder). La prob. real la escala un contest de tu Magia vs su Resistencia.
var imbue_estado: int = -1
var imbue_prob: float = 0.0
# SEGUNDO ESCALON: probabilidad de meter DOS stacks de golpe en vez de uno (0 = no lo tiene).
# Es lo que permite decir "60% un stack, 10% dos" sin dos efectos separados. Se tira ANTES que
# imbue_prob (ver roll_imbue): el escalon gordo tiene prioridad.
var imbue_prob_doble: float = 0.0
# ¿La probabilidad escala con DESTREZA en vez de con Magia? Las imbuiciones de HECHIZO son cosa de
# tu Magia; las que pone un ARMA (el veneno de la daga) son cosa de tu mano, y un picaro no tiene
# Magia que valga. Ver Game / AbilityData.imbue_por_destreza.
var imbue_por_destreza: bool = false
# TOPE de acumulaciones que pueden dejar tus golpes imbuidos (-1 = el del estado). Sin el, el Filo
# emponzoñado subia el veneno hasta el tope GLOBAL (5): con varios personajes se plantaba en 5 (48/turno).
# Lo pone la habilidad segun el tier del arma (AbilityData.imbue_tope).
var imbue_tope: int = -1
# LA ESCALERA del tier del arma (AbilityData.imbue_escalera): si prende, reparto[i] = prob. de sumar i+1
# dosis. Vacia = la tirada vieja de dos escalones (imbue_prob +1 / imbue_prob_doble +2).
var imbue_reparto: Array = []
# SEGUNDO ESTADO (las unturas, 03/10): solo se tira si el primero ha prendido (la ponzona de ciempies: Veneno y,
# cuando entra, Lento). -1 = no lleva.
var imbue_extra_estado: int = -1
var imbue_extra_prob: float = 0.0
# ¿Ya se ha cobrado la carga DEFENSIVA de esta accion enemiga? (ver gastar_imbue_defensiva)
var imbue_def_gastada: bool = false
# VELOCIDAD mientras la imbuicion siga puesta (1.0 = no la toca). Vive aqui y no como estado a
# proposito: tiene que apagarse cuando se agoten los USOS, y un estado se apagaria por turnos.
# Lo lee spd() igual que lee los estados, y consumir_imbue lo devuelve a 1.0.
var imbue_spd_mult: float = 1.0
# (24/11) LO QUE LE PONE EL ARBOL DEL FILO EMPONZOÑADO a su imbuicion (lo fija la habilidad tras aplicar_imbue, que lo
# devuelve a lo normal): el TIPO de veneno (por el tier del arma), su fuerza, Acido, Ponzoña y sangre, Toxina que revienta y
# Señal del veneno. Ver roll_imbue.
var imbue_veneno_nivel: int = 0
var imbue_fuerza: float = 1.0
var imbue_acido: float = 0.0
var imbue_con_sangre: float = 0.0
var imbue_revienta: bool = false
var imbue_senal: float = 0.0
# (30/11) VENENO VIVO (Filo): cada golpe a un envenenado le aviva el veneno (ver avivar_dots).
var imbue_aviva: bool = false
# (30/11, tanda veneno_tramos2: avivar cada turno era el doble de ticks) lo avivado por Veneno vivo, medio tick.
const VENENO_VIVO_MULT := 0.5
# (30/11, tanda veneno_tramos3: reventaba 22-29 veces por pelea) TOXINA QUE REVIENTA: en la VICTIMA, los turnos suyos que
# faltan para poder reventar otra vez.
const TOXINA_ESPERA := 4   # (02/12, el jefe) antes 3: adelantaba el veneno y volvia a llenarlo enseguida (x3-9 la Puñalada)
const TOXINA_FRACCION := 0.5   # (02/12) adelanta LA MITAD de lo que le quedaba (antes todo)
var toxina_espera: int = 0
# (30/11) AVIVAR (daga): los turnos que lleva este (los cuenta tick_statuses) y, en la VICTIMA, en que turno de cada autor
# la avivaron ya (una vez por turno tuyo a cada enemigo: la Rafaga que pilla a cuatro aviva a los cuatro, ninguno dos veces).
var turnos_propios: int = 0
var _avivado_en: Dictionary = {}
# (30/11) DETONADOR (Hueco señalado): en que turno de cada atacante le salto ya (una vez por ataque de cada uno).
var _detonado_en: Dictionary = {}
# PONZOÑA Y SANGRE en la VICTIMA: si lleva veneno Y sangrado, los dos le hacen este % de mas (lo deja el golpe impregnado).
var ponzona_sangre: float = 0.0

# EL GOLPE QUE ACABA DE ENCAJAR (10/10): lo que de verdad le ha quitado el ultimo golpe directo (ya con defensa, armadura,
# bloqueo, escudos), y en que fotograma. El sangrado y el fuego que entran CON ese golpe arden un % de el
# (StatusEffects.magnitud_del_golpe): todo golpe pasa por aqui y sus estados se tiran en el mismo fotograma, justo despues.
var _golpe_recibido: float = -1.0
var _golpe_frame: int = -1


# SOLO HERRAMIENTAS (tools/simulador_peleas.gd, 19/11): si esta puesto, se le avisa de la vida que quita cada daño que entra
# (ya con defensa, armadura, escudos y costras). En el juego esta siempre vacio.
static var al_recibir: Callable = Callable()
# (07/12) A QUIEN AVISAR cuando ESTE encaja un golpe (no los de con el tiempo): lo pone el Sello arcano del Pulso
# (scripts/ui/magia/sello_pulso.gd) mientras lleva la corona, para sumarle una runa o hacerla estallar.
var al_encajar: Callable = Callable()
# (10/12) LOS QUE ESCUCHAN TODOS LOS GOLPES que se encajan (los campos de los Filos: scripts/ui/magia/campo_filo.gd). Cada uno
# se llama con (quien lo recibe, cuanto) y mira si es de su pelea (la sala lleva varias). Se limpian solos al irse.
static var oyentes_golpe: Array = []
# Lo que pegaba entero el ultimo golpe que ha entrado (antes de recortarlo por la vida que quedaba). Solo para el simulador.
static var golpe_entero: float = 0.0
# Y EL ELEMENTO del golpe que esta entrando (20/11): lo ponen los golpes de hechizo (CombatMagia) justo antes de
# take_damage y lo quitan despues, para que el simulador parta el daño de un hechizo de varios elementos (la Tormenta: agua y
# rayo) golpe a golpe. -1 = no lo dice (golpes de arma, DoT...). En el juego no lo lee nadie.
static var elem_golpe: int = -1
# Y DE QUE ESTADO venia cada parte del ultimo DoT ({nombre: daño antes de aguantes}), para repartirlo. Solo se rellena con el
# gancho puesto.
var ultimo_dot: Dictionary = {}
var _dot_desglose: Dictionary = {}


# LO QUE SE VE (04/11, playtest: "la capa de ambar se rompe al pulsar el boton"). El daño se resuelve al pulsar y el golpe
# se ve despues; la barra de vida ya lo esperaba, pero la capa no. Solo para pintar: lo escribe cada fotograma
# CombatEfectos.tick_capas. -1 = nadie lo pinta (sin pantalla): vale lo de verdad.
var vis_hp: float = -1.0
var vis_costra: float = -1.0
var vis_agua: float = -1.0
var vis_herida: float = -1.0


# (18/11, los mutantes de la chupasimas: MutacionData)
var costra_sangre: float = 0.0
var costra_fisico: float = 0.5
var costra_resist: Dictionary = {}
var sed_de_mana: bool = false
var rayo_tope: float = 12.5
var rayo_min: float = 4.0
var rayo_prob: float = 0.25
var suelta_con_rayo: bool = false
var mana_bebido: float = 0.0   # lo que lleva bebido (carga el Rayo de mana)

# (18/11, los mutantes del chillon: MutacionData) BEBE LA LUZ (+velocidad y +daño por cada uno de sus rivales A oscuras) y el
# RACIMO de la Piña (menos daño recibido, que pierde con cada cria que le matan; una cria por turno, con tope).
var bebe_luz_vel: float = 0.0
var bebe_luz_dano: float = 0.0
var racimo_reduce: float = 0.0
var racimo_por_cria: float = 0.0
var crias_tope: int = 0
var crias_muertas: int = 0
var runa_eco: bool = false          # (18/11) el set ECOLOCALIZACION a 5 piezas (Runas.aplicar)
var runa_eco_dano: float = 0.0
var cria_data: EnemyData = null       # la cria que suelta (MutacionData.cria)
var cria_vida: float = 0.35
var cria_vida_de: StringName = &""
var madre_cria: Combatant = null      # en la CRIA: quien la solto (para contarle la muerte: crias_muertas)
var bebe_luz_n: int = 0   # cuantos de sus rivales estan A oscuras ahora (lo escribe Combat._contar_a_oscuras)


# (04/11, los mutantes del escarabajo: MutacionData)
var adherencia_radio: float = 0.0
var limaduras_tope: int = 0
var pega_y_se_va: float = 0.0
var orbita: bool = false
var derribado: bool = false          # un area le ha dado en el aire: la pelea le corta el Picado
var limaduras_gastadas: bool = false # su Embestida ya las ha usado: la pelea se las quita al acabar el fotograma
var imparable_coraza: bool = false   # el imparable se lo ha puesto la Coraza (no es suyo de siempre)
# (05/11, los mutantes del ciempies: MutacionData)
var dos_mentes: bool = false
var basico_propio: AbilityData = null
var basico_una_cabeza: AbilityData = null
var cabeza_libre_mult: float = 0.0
var cabeza_libre_radio: float = 70.0
var enrosque_pegados_radio: float = 0.0
var aprieta_por_turno: float = 0.0
var aprieta_max: float = 0.0
# LAS DOS CABEZAS: 0 = la A, la que enrosca; 1 = la B, la que queda libre. Un aturdimiento suelto va primero a la B.
var cabezas_dormidas: Array = [false, false]
var cabezas_este_turno: Array = [false, false]   # las que no actuan este turno suyo (tick_statuses las despierta)
var _cabeza_control: Array = [0, 0]              # el decaimiento de cada cabeza por su cuenta
var _cabeza_frio: Array = [0, 0]
# El aturdimiento que viene ahora es de AREA: pilla a las dos cabezas. Lo pone quien lo lanza y se gasta al usarlo.
var aturdir_en_area: bool = false
# Y el set Dos mentes: el primer aturdimiento que te entra no te para; se recarga a los runa_mentes_turnos turnos tuyos.
var runa_mentes_turnos: int = 0
var runa_mentes_espera: int = 0
# Lo que hay que avisar en pantalla (lo recoge la pelea, CombatTactico._tick_avisos_mentes): 1 = el set ha parado un
# aturdimiento, 2 = una cabeza se ha dormido.
var aviso_mentes: int = 0
# Y el set Campo magnetico.
var runa_campo_cada: int = 0
var runa_campo_radio: float = 0.0
var runa_campo_barra: float = 0.0
var runa_campo_cuenta: int = 0

# ¿Es ahora el turno de uno de los tuyos con el set ECOLOCALIZACION (5 piezas)? Lo escribe la pelea cada fotograma
# (Combat._process); en el espejo igual, que tambien sabe de quien es el turno. Solo cuenta para elegir y ver.
static var ve_sombras: bool = false


# --- Cooldowns de habilidades (KAN-57) ---
# Turnos restantes por AbilityData. Se decrementa al inicio de cada turno (tick_cooldowns);
# es estado POR COMBATE (un Combatant nuevo por combate -> arranca vacio).
var ability_cooldowns: Dictionary = {}

# --- ATAQUE DE CARGA (habilidad telegrafiada en curso) ---
# Vive AQUI y no en combat.gd porque con varios enemigos a la vez cada uno carga lo suyo por
# su cuenta: es estado POR COMBATIENTE, igual que los cooldowns o el foco. Aturdirlo mientras
# carga se la cancela. null = no esta cargando.
var charging: AbilityData = null:
	set(v):
		charging = v
		if v == null:
			retrasando = false   # cortada, interrumpida o soltada: el retraso se va con ella
var charge_left: int = 0

# EL RETRASO DE LAS HABILIDADES (06/10, decision suya): al elegir una habilidad (menos el basico) se te echa
# atras en la barra (CombatPantalla.RETRASO_HABILIDAD) y la habilidad sale CUANDO VUELVES A LLEGAR. Mientras
# espera va en 'charging' (con su huella, su chip y su interrupcion, como una carga) y esto lo distingue: al
# llegar, si es de carga EMPIEZA la carga; si no, SE SUELTA. Ni se tira el turno entero (estados, cooldowns).
var retrasando: bool = false

# ============================================================
#  LAS TRES ARMAS GRANDES (02/12; lo que hacen va en scripts/ui/combat_armas_grandes.gd)
# ============================================================
# EL IMPULSO DEL MANDOBLE: cada habilidad del mandoble usada seguida suma (AbilityData.impulso_suma); con IMPULSO_LLENO, accion
# extra y se vacia. Si en un turno tuyo no usas ninguna del mandoble, se vacia (impulso_ok: este turno ya has usado una).
var impulso: int = 0
var impulso_ok: bool = false
# RABIA CONTENIDA: los golpes que ha encajado mientras carga (se cuentan en take_damage; los pone a 0 al empezar a cargar).
var carga_golpes: int = 0
# CONTRA EL QUE SE CURA: turnos suyos que le quedan de "se acaba de curar" (lo pone heal, lo baja tick_statuses).
var curado_turnos: int = 0
# LO QUE PIERDE, LO GANAS: quien le hizo sangrar con el nodo -> % de SU vida maxima que se cura cada turno que sangre.
var sangre_cura_de: Dictionary = {}
# ACIERTO PARA LA SIGUIENTE (Molinete): precision de mas para su siguiente habilidad (la suma y la gasta CombatArmasGrandes).
var acierto_siguiente: float = 0.0

# {id de estado -> factor que le aplico a la vida}. Hace falta guardarlo para poder deshacerlo
# exactamente igual aunque el catalogo cambie a media partida.
var _hp_escalado_por: Dictionary = {}


var _conmocion_pendiente: int = 0


# EFICACIA: lo que empuja MIS estados sobre el de enfrente, el espejo exacto de la resistencia. 0 =
# nada; 1.0 = +100%, que devuelve a la probabilidad base a alguien con 100% de resistencia.
#
# Sin tope por arriba, por lo mismo que la resistencia: es el eje que tiene que seguir creciendo
# cuando el equipo llegue a tiers altos. Lo rellena Game al montar el combatiente (equipo) y
# EnemyData (rasgo del bicho + curva del piso).
var eficacia: float = 0.0
# Lo que la DESTREZA y la VOLUNTAD de niveles anteriores dejaron grabado al ascender (el mismo truco
# que base_crit): el visible vuelve a 0 al subir de nivel y sin esto perderias la eficacia de golpe.
# Los pone Game desde PersonajeData; los enemigos no ascienden y se quedan en 0.
var eficacia_bake: float = 0.0
var resist_voluntad_bake: float = 0.0


# ============================================================
#  LAS BARRAS DE CONTROL (01/12, idea del jefe; sustituyen a la escalera 100/50/25/0)
# ============================================================
# Ningun control (los de StatusEffects.CONTROL) entra directo: cada uno tiene SU barra. Un control que prende mete
# CARGAS_POR_CONTROL cargas; los nodos de Mareo meten cargas sueltas (sumar_cargas_control). Cuando la barra se llena,
# entra el estado de verdad, la barra se vacia y la siguiente vez pide un CONTROL_SUBE mas (redondeando hacia arriba:
# 3 -> 4 -> 5 -> 6 -> 8). Lo que pide de base depende de quien es (UMBRAL_CONTROL: normal / mutante 1 / mutante 2 / jefe).
# - Las cargas bajan 1 en cada turno suyo en el que no ha recibido ninguna.
# - Si pasan CONTROL_RESET turnos suyos sin caer, la barra vuelve un escalon atras.
# Por que: contra un jefe aturdir era suerte (o entraba o no, y la escalera lo cerraba); asi cada intento suma, hay que
# juntarlos para tumbarlo y elegir cuando gastarlo para cortarle la habilidad gorda. Vale para los DOS lados: a los tuyos
# tambien les protege de que los dejen sin jugar.
const CARGAS_POR_CONTROL := 3
const UMBRAL_CONTROL := {
	StatusEffects.Id.ATURDIDO: [3, 5, 7, 9],
	StatusEffects.Id.MIEDO: [3, 4, 5, 6],
	StatusEffects.Id.PARALISIS: [3, 4, 5, 6],
	StatusEffects.Id.DERRIBADO: [3, 4, 5, 6],
	StatusEffects.Id.CONGELADO: [3, 4, 5, 6],   # (05/12) antes entraba directo y lo frenaba el Deshielo
}
const CONTROL_SUBE := 1.25
const CONTROL_RESET := 4   # turnos suyos sin caer para que su barra vuelva un escalon atras

var ctrl_cargas: Dictionary = {}     # id -> cargas que lleva en su barra
var _ctrl_caidas: Dictionary = {}    # id -> veces que ha caido (cada una, la barra pide un 25 % mas)
var _ctrl_frio: Dictionary = {}      # id -> turnos suyos sin caer
var _ctrl_recibio: Dictionary = {}   # id -> true si este turno suyo ha recibido alguna carga
var _ctrl_lleno: bool = false        # la barra ya se ha llenado: el apply_status que viene entra de verdad
var ultimo_control_cargas: bool = false   # el ultimo apply_status solo metio cargas (el control no ha entrado)
var derribo_pendiente: bool = false  # (01/12) le acaban de derribar: el combate le quita media barra (_cortar_por_control)
var ctrl_umbral_red: Dictionary = {}  # EN EL ESPEJO: lo que pide cada barra, como llega de la sala (no sabe sus caidas)


# --- HABILIDADES BASE modificadas por estados (platos) ---
# Los platos suben la HABILIDAD (Fuerza/Resistencia/Agilidad/Magia), no la stat derivada, asi que
# hay que leerlas por aqui en vez de tocar 'abilities'. Dos accesos:
#   - hab("fuerza")   -> el valor de UNA habilidad, ya multiplicado (para los sitios que leen una).
#   - abilities_eff() -> una copia de Abilities con todas aplicadas, para las formulas de StatsMath
#     que reciben el objeto entero (defense_jugador, speed_jugador, magic_jugador).
#
# OJO con lo que NO pasa por aqui, y es a proposito:
#   - max_hp / max_mp: se calculan UNA vez en _init. Si la Resistencia del plato entrara ahi, comer
#     te subiria la vida maxima y al caducar te la bajaria — que es justo el lio del 'hp_mult' de la
#     Guardia de carne, y por eso ese estado no puede salir de la pelea.
#   - Game.excelia.poder_jugador_eff / poder_jugador_nivel: el denominador del reto sale de PersonajeData,
#     no de Combatant, asi que no lo tocan solos. Que siga asi: un plato NO puede falsear la excelia.
var _abilities_eff = null   # cache; null = hay que recalcularla


# LAS PUERTAS QUE MANDA QUIEN EJECUTA LA PELEA (espejo). -1 = no soy un maniqui: mando yo con mis
# statuses, que es el caso de siempre.
#
# El maniqui del espejo NO tiene estados (la instantanea manda los chips ya PINTADOS, no los estados:
# ver combat_espejo._valores), asi que silenciado() y enraizado() decian que no y los botones de
# Magia y Habilidad salian encendidos aunque te acabaran de silenciar. Es el mismo agujero que se
# llevo el dual, el foco y los cooldowns: un campo que el maniqui no tiene devuelve su valor por
# defecto y MIENTE en silencio. Por eso viajan como dos banderas en la instantanea, y no se recalculan.
const PUERTA_SILENCIO := 1
const PUERTA_ENRAIZADO := 2
const PUERTA_ENROSCADO := 4
const PUERTA_PEGADO := 8
const PUERTA_CONGELADO := 16
const PUERTA_PRINGADO := 32
var puertas_remotas: int = -1
# (10/11) EN EL ESPEJO: quien tiene PROVOCADO a este de los tuyos, como indice en _enemies (-1 nadie). -2 = no viene por
# red (quien lleva la pelea lo mira en los provocados del enemigo): ver CombatObjetivos.provocador_mio.
var provocador_remoto: int = -2

# NOTA: aqui vivia stun_taken_mult(), el multiplicador propio del aturdimiento. Se retiro al
# unificar: su contenido (stun_resist, la afinidad y el estado Rayo) es ahora resistencia de FAMILIA
# y se calcula en _resist_control_extra, para que el aturdir pase por la misma formula que todo lo
# demas en vez de tener carril propio.


# Tira los estados "al golpear" de este combatiente sobre 'target' (tras un golpe que
# acierta). Cada uno con su propia probabilidad. Devuelve los NOMBRES aplicados (para
# el log); vacio si ninguno prendio.
#
# ⚠️ NO COMPRUEBA SI EL GOLPE ACERTO: da por hecho que quien llama ya lo ha mirado (result.evaded).
# Un golpe fallado NO debe meter estados, asi que todo call site nuevo tiene que gatearse el mismo.
# Ya paso una vez: en las habilidades de area se aplicaban los efectos a los que habian esquivado.
# Lo mismo vale para roll_imbue y para combat.control_golpe._aplicar_aturdir.
# EL CALOR DE LA TEJEDORA (03/11): por cada carga, esta parte de su veneno sale como Quemadura. La probabilidad total del
# golpe no cambia: lo sustituye, no se suma.
const CALOR_QUEMA := 0.10

# (17/12) EN UN ESPEJO, [atk, atk_escudo] de este aliado calculados por quien ejecuta la pelea. El maniqui tiene las
# habilidades a cero y los textos de daño salian de el ("un 90 % (7,2)" con 33 de ataque). Lo lee AbilityData._ref_de.
var ataques_vistos: Array = []
