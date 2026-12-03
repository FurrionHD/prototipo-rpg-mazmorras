# ============================================================
#  weapon_data.gd
#  RECURSO (Resource) con los DATOS de un ARMA. Se guarda como .tres.
#
#  Modelo estilo Monster Hunter: daño del golpe = (base + ataque_base del arma)
#  × factor_fuerza × MOTION_VALUE. El ataque_base es el MISMO para todas las
#  armas del mismo tier (la Fuerza lo multiplica); lo que diferencia a las armas
#  es su MOTION VALUE (% de raw por golpe) × VELOCIDAD (cuantos turnos consigue).
#  El equilibrio sale de MOTION_VALUE × velocidad ≈ constante: la daga pega
#  poquito pero muchas veces; el mandobles pega un pepino pero lento.
#
#  Ademas modula critico, bloqueo (si va en la mano secundaria) y, si es
#  CONTUNDENTE, la probabilidad de aturdir/retrasar (menos daño, no corta).
#  El "loadout" son DOS manos (principal + secundaria); ver Game.ficha.loadout_mods().
# ============================================================

extends Resource
class_name WeaponData

enum Tipo {
	PUNOS, DAGA, ESPADA_CORTA, ESPADA_LARGA, MANDOBLE,
	ESTOQUE, HACHA_GRANDE, MAZA_PEQ, MARTILLO_GRANDE,   # ESTOQUE (idx 5) sustituye al viejo HACHA_MANO
	BASTON,   # arma de mago (KAN-95): pega poco, potencia la magia
	ARCO, BALLESTA,   # A DISTANCIA (02/10): al final, que los .tres guardan el enum como numero
}
enum DanoTipo { CORTE, CONTUNDENTE }

@export var nombre: String = "Puños"
@export var tipo: Tipo = Tipo.PUNOS

# Manejo: un arma a DOS MANOS ocupa las dos manos (sin secundaria); puede_dual
# indica que vale como mano SECUNDARIA (dual-wield).
@export var dos_manos: bool = false
@export var puede_dual: bool = true
# off_hand_solo_escudo = como PRINCIPAL, en la otra mano SOLO admite escudo (o
# nada); nunca otra arma. La espada larga: ya pega mucho de una mano, asi que su
# unica combinacion es espada + escudo (o sola). No dual.
@export var off_hand_solo_escudo: bool = false

# --- Modificadores de combate ---
# ataque_base = RAW que APORTA el arma (el "Attack" del arma en MH). Se SUMA al
# raw del jugador (base + Fuerza×coef). Por eso equipar un arma SIEMPRE sube el
# daño respecto a ir a puños. IMPORTANTE (estilo MHW): TODAS las armas del MISMO
# tier comparten el MISMO ataque_base; la diferencia entre armas la hace SOLO el
# motion_value × velocidad, NO el raw. Las de principiante = 3 (puños = 0).
@export var ataque_base: float = 0.0
# motion_value = % del RAW total que aporta CADA golpe (reparte el raw por golpe,
# estilo MH). Rapidas < 1 (poco por golpe, muchos golpes); grandes > 1 (pepino
# lento). Daño del ataque basico = (raw_jugador + ataque_base) × motion_value.
@export var motion_value: float = 0.5     # arma_factor para Excelia (KAN-82); contundentes algo menor
@export var velocidad_mult: float = 1.0   # por TAMAÑO; se aplica MULTIPLICATIVO a la velocidad
@export var crit_bonus: float = 0.0       # se SUMA a la prob. de critico (≈ "afinidad" de MH)
# CON QUE STAT ESCALA EL DAÑO (02/10, armas a distancia): 0 = todo Fuerza (todas las de cuerpo a
# cuerpo), 1 = todo Destreza (el arco), 0.5 = mitad y mitad (la ballesta). Escala igual de lineal que la
# Fuerza (ver StatsMath.ataque_factor), asi ninguna se queda atras al subir. Y la base que se congela al
# subir de nivel tambien se mezcla igual (PersonajeData.base_attack_des): un arquero no pierde lo suyo.
@export_range(0.0, 1.0) var escala_destreza: float = 0.0
@export var evasion_bonus: float = 0.0    # +esquiva propia (armas agiles: daga). Se aplica de la mano principal
# Aporte al Defender si el arma es a DOS MANOS (main) o va en la mano SECUNDARIA (dual). A PROPOSITO
# por debajo del bloqueo del escudo mas pequeno (0.10): un ESCUDO siempre bloquea mas que cualquier
# arma. El 2 manos es ofensivo, casi no bloquea. Ver Game.ficha.loadout_mods y ShieldData.bloqueo.
@export var bloqueo: float = 0.0
# (27/11, el jefe) EL AGARRE A DOS MANOS de un arma de una mano (la espada larga = espada bastarda): con la otra mano VACIA se
# coge con las dos y el golpe pega con este motion_value (0 = no tiene agarre) a esta velocidad. Por debajo del mandoble
# (motion x velocidad: espada larga 1,0; a dos manos 1,2 x 0,92 = 1,10; mandoble 1,55 x 0,75 = 1,16). Game.ficha.loadout_mods.
@export var agarre_motion: float = 0.0
@export var agarre_velocidad: float = 1.0

# --- ALCANCE en el combate del mapa ---
# Hasta donde llega el golpe, en px de HUECO entre los dos cuerpos (borde a borde, la misma cuenta que
# el golpe por el mapa: Cuerpos.hueco). Medido por el hueco y no de centro a centro para que un jefe
# enorme y una rata se alcancen igual sin casos escritos. 0 = el de su TIPO (ALCANCE_POR_TIPO): solo
# se rellena en la ficha el arma que se salga de lo de su familia. Solo lo mira la pelea en el mapa.
@export var alcance: float = 0.0

# Lo de cada familia, de corto a largo. DEFINITIVO (cerrado jugandolo, ver abajo). De referencia,
# el espadazo por el mapa llega 24 (Player.ZONA_GOLPE_FONDO).
# LOS DOS EXTREMOS los marco el usuario el 23/09 sobre capturas: la DAGA, la mas corta, y las tres
# grandes ("minimo hasta aqui el martillo, el hacha y el mandoble"). Lo de en medio, repartido; los
# puños, como la daga. OJO al medir sobre una captura suya: va a ~x2,3 (su personaje, que mide ~55 px
# de mundo, ocupa ~125). La primera vez lo medi a x1,6 y todo salio un 45% largo.
# Y luego, jugandolo, lo quiso A LA MITAD en todas las armas (23/09): "me sigue pareciendo mucho".
# Y despues un 50% mas sobre eso, y ESTE ES EL PUNTO DEFINITIVO (23/09): no tocar sin que lo pida.
# 09/10 (el jefe y su hermano: "el rango de golpear del personaje es muy corto"): MINIMO 34 desde el CENTRO de tu
# caja (los puños y la daga) y a las demas se les SUMA lo mismo (+19), no se multiplica: "ha sumado mucho rango a las
# armas de 2 manos". Ahora se mide desde el centro de tu caja, no desde el borde de lo que pisas.
const ALCANCE_POR_TIPO := {
	Tipo.PUNOS: 34.0,
	Tipo.DAGA: 34.0,
	Tipo.ESPADA_CORTA: 37.75,
	Tipo.MAZA_PEQ: 37.75,
	Tipo.BASTON: 40.0,
	Tipo.ESPADA_LARGA: 42.25,
	# El estoque, casi como el mandoble (24/09, lo pidio el): "estiras el brazo para las estocadas".
	Tipo.ESTOQUE: 51.25,
	Tipo.HACHA_GRANDE: 51.25,
	Tipo.MARTILLO_GRANDE: 51.25,
	Tipo.MANDOBLE: 53.5,
	# A DISTANCIA (02/10, provisional hasta su paso 1 en el tactico): disparan de lejos; lo que les
	# cuesta es el quemarropa, no el alcance.
	Tipo.ARCO: 160.0,
	Tipo.BALLESTA: 200.0,
}


# El alcance que vale de verdad: el de la ficha, o el de su familia.
func alcance_real() -> float:
	return alcance if alcance > 0.0 else float(ALCANCE_POR_TIPO.get(tipo, 22.0))

# --- Tipo de daño / aturdir (contundentes) ---
@export var dano_tipo: DanoTipo = DanoTipo.CONTUNDENTE
@export var aturdir_base: float = 0.05    # 0 si CORTE; >0 = prob. base de aturdir/retrasar

# --- Energia (KAN-57) ---
# Energia que REPONE el ataque basico con esta arma. 0 = usar el default global de combate
# (ATTACK_ENERGY_REGEN). Se sube en las armas PESADAS (mandobles/hacha/martillo): pegan muchas
# menos veces por su baja cadencia, asi que cada golpe carga mas para poder soltar habilidades a un
# ritmo parecido al de las ligeras. Lo lee combat.gd en el golpe basico (via Combatant.energia_regen).
@export var energia_ataque: float = 0.0

# --- HABILIDADES (KAN-57): las que aporta ESTA arma al loadout (Array[AbilityData]) ---
@export var habilidades: Array = []

# PRECIO base de la tienda (lo que cuesta comprarla a T1/Comun, que es lo unico que vende
# el tendero). Vendersela de vuelta paga solo una fraccion; ver Game.tienda.precio_venta_equipo.
@export var valor_base: int = 400

# --- MAGIA (KAN-95): armas de mago (bastón) ---
# es_magica marca las armas que potencian hechizos. magic_amp MULTIPLICA el daño
# de los hechizos (1.0 = neutro; bastón alto). La varita (WandData) lleva estos mismos
# campos en la off.
@export var es_magica: bool = false
@export var magic_amp: float = 1.0
# REGEN de maná por turno de combate, en maná PLANO (no en % del maximo). Plano porque un
# hechizo cuesta un numero FIJO (Brasa 6): el regen compite contra ESE numero, no contra tu
# deposito, asi que 0.5/turno paga el mismo trozo de una Brasa con Magia 0 que con Magia 900.
# Lo escalan el TIER y la RAREZA (ver Upgrades.magic_mods), que antes no lo tocaban: un baston
# T3 legendario regeneraba exactamente lo mismo que uno de madera.
# Referencia para tunearlo: una corta cuesta 6 y tarda 2 turnos = 3 de maná/turno para
# encadenarlas. El baston T1 comun paga ~1/6 de eso, y ni el mejor baston posible llega a
# pagarlo entero (si lo pagara, la pocion de maná sobraria).
@export var mp_regen_turno: float = 0.0
# MANA AL ACERTAR EL BASICO, en % del mana MAXIMO (23/11, el jefe; memoria rangos-magias-y-habilidades): el baston 0,04.
# En % del maximo a proposito: las mejoras de las magias cuestan x2,5 por nivel y el maximo sube x2,46, asi que esto
# crece a la par sin retocarlo. Solo el BASICO (no cada golpe de una habilidad). Se lee de la FICHA BASE del arma
# (Game.plantillas_item.mana_golpe_pct_de), no de la copia guardada: asi vale tambien para los bastones que ya llevas.
@export var mana_golpe_pct: float = 0.0
# Velocidad de CASTEO (multiplica la barra mientras recitas). Es un campo APARTE de
# velocidad_mult a proposito: esa es lo rapido que BLANDES el arma, y no tiene por que ser
# lo rapido que recitas con ella. Solo cuenta si es_magica (a las demas se les ignora: sin
# arma magica se recita a velocidad normal, un mandoble no te frena el conjuro).
@export var cast_vel_mult: float = 1.0
# HECHIZO DE SERIE del arma: lo puedes lanzar MIENTRAS la lleves puesta, sin haberlo aprendido.
# Es el gemelo de 'habilidades' (el arma es la fuente de verdad del pool), y existe porque un mago
# recien hecho no tiene de donde sacar su primer hechizo: los grimorios ya no se compran.
# NO se aprende: al soltar el arma se va, y la ranura se vacia sola (ver Game.saber.hechizos_disponibles).
# Se puede quitar de la ranura a mano como cualquier otro, y entonces NO vuelve solo.
@export var hechizo_base: SpellData = null

# --- Desgaste / mantenimiento (FASE futura, sustituye al "filo" de MH) ---
# El arma se desgasta con el uso; al bajar, pega menos, y en el pueblo pagas
# mantenimiento (dinero de los cristales) para restaurarla. durabilidad_max =
# cuanto aguanta antes de necesitar repaso. El desgaste ACTUAL (que se gasta y
# se repara) se guardara aparte, por arma equipada, no en este .tres compartido.
@export var durabilidad_max: float = 100.0
