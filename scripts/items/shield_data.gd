# ============================================================
#  shield_data.gd
#  RECURSO (Resource) con los DATOS de un ESCUDO. Se guarda como .tres.
#  Va en la mano SECUNDARIA: aporta MUCHO bloqueo al Defender (mas que
#  cualquier arma), pero penaliza algo la velocidad de combate y la esquiva.
#  Un escudo grande protege mas pero pesa/estorba mas.
#  Ver Game.ficha.loadout_mods(), que lo combina con la mano principal.
#
#  QUE ESCALA Y QUE NO (lo que arregla el "todos los escudos son iguales"):
#   - La DEFENSA es lo que crece con tier, rareza y mejoras. Es el numero del escudo.
#   - El BLOQUEO (la % de reduccion) es del TAMAÑO: un escudo grande T1 reduce lo mismo que uno
#     grande T3, y uno pristino lo mismo que uno comun. Solo lo sube el Refuerzo, y de forma
#     DECRECIENTE (sin tope: la propia curva asintota en +0.25). Se hace asi porque el bloqueo
#     tiene un techo duro (StatsMath.DEFEND_TAKEN_MIN: max. 80% entre base y escudo): si lo
#     multiplicaran el tier o la rareza, un escudo bueno lo saturaria y volverian a no notarse.
#   - La velocidad y la penalizacion de esquiva son del TAMAÑO y NO escalan: lo que estorba un
#     escudo grande es que es grande, no que este mal hecho.
#  Ver Upgrades.shield_mods(), que es donde vive esa math.
#
#  LA PERSONALIDAD DE CADA TAMAÑO (lo que arregla el "los tres son el mismo escudo"):
#   - PEQUEÑO (rodela)  = DUELISTA:            "yo devuelvo los golpes". aggro bajo + riposte.
#   - NORMAL  (heater)  = GUARDIAN:            "yo te pongo fuerte y te limpio". apoya sin comerselo.
#   - GRANDE  (torre)   = DEFENSOR DEFINITIVO: "yo recibo tus golpes". aggro alto + cover real.
#  Se separan por el VERBO, no por el numero: el reparto de stats de arriba NO se toca. Parte va
#  en campos de aqui (aggro_mult, contra_*) y parte en la lista de `habilidades`, que ahora es
#  DISTINTA en cada tamaño (nucleo comun + 2 propias).
# ============================================================

extends Resource
class_name ShieldData

enum Tamano { PEQUENO, NORMAL, GRANDE }  # GRANDE = escudos de tanque
# EL ANCHO DEL ESCUDAZO en el mapa, por tamaño (AbilityData.forma_escudo_largo): la linea de la Guardia rota
# es mas gorda cuanto mas escudo (25/09, lo pidio el). Indice = Tamano.
const ANCHO_ESCUDAZO := [14.0, 20.0, 28.0]
# LA DEFENSA MAGICA del escudo (17/11, su decision), como fraccion de su Defensa, por tamaño (indice = Tamano). Solo
# cuenta al Defender, como la otra. El de CABALLERO es el antimagia (el guardian): la torre para lo fisico, la rodela
# poca de las dos. Va aqui y no en cada .tres porque es del TAMAÑO, como el ancho del escudazo. Escala con lo mismo que
# la Defensa (tier, rareza, Dureza): ver Upgrades.shield_mods.
# La torre al 30 % (y no al 60 % del primer intento): con su bloqueo, que es el mas alto, empataba con el caballero.
const DEF_MAGICA_FRAC := [0.4, 1.0, 0.3]
# CUANTO DE SU BLOQUEO vale contra la magia, por tamaño (17/11, su decision: «invierte el bloqueo vs magia»). La torre,
# que es la que mas bloquea, es la que menos para la magia: rodela 22 %, caballero 24,75 %, torre 20 % sin Refuerzo
# (y 35,75 / 38,5 / 30 % con todo), asi que el orden se queda igual subas lo que subas. Sin escudo vale la mitad
# (StatsMath.DEFEND_BLOQUEO_MAGIA).
const BLOQUEO_MAGIA_FRAC := [0.55, 0.55, 0.4]
# (30/11, el jefe: "que las mejoras de la forja no le den la misma cantidad de bloqueo a cada escudo") lo que rinde el
# REFUERZO segun el tamaño: tope +15 / +25 / +35 puntos de su capa. Ver Upgrades.shield_mods.
const REFUERZO_MULT := [0.6, 1.0, 1.4]
# (30/11) LA CAPA DE BLOQUEO DE LOS NODOS de sus arboles (Guardia solida, Llegar cubierto, Escudo alto...), por tamaño: "las
# capas siempre en base al tipo de escudo, los pequeños menos y los grandes mas" (el jefe). Ver StatsMath.capa.
const CAPA_NODO := [0.10, 0.15, 0.20]


func def_magica_frac() -> float:
	return float(DEF_MAGICA_FRAC[clampi(int(tamano), 0, DEF_MAGICA_FRAC.size() - 1)])


func bloqueo_magia_frac() -> float:
	return float(BLOQUEO_MAGIA_FRAC[clampi(int(tamano), 0, BLOQUEO_MAGIA_FRAC.size() - 1)])


func refuerzo_mult() -> float:
	return float(REFUERZO_MULT[clampi(int(tamano), 0, REFUERZO_MULT.size() - 1)])

@export var nombre: String = "Escudo pequeño"
@export var tamano: Tamano = Tamano.PEQUENO

# DEFENSA que aporta, pero SOLO el turno que eliges Defender (no es armadura: es un escudo, solo
# para lo que paras con el). Va por la mitigacion normal K/(K+DEF), asi que no tiene techo y se
# puede escalar con tier/rareza/mejoras sin romper nada. Es LO QUE distingue a un escudo bueno.
@export var defensa_base: float = 2.0
# % que reduce al Defender: SU CAPA de bloqueo (30/11: 0.25/0.30/0.35, encima de la capa de Defender). Es la marca del
# TAMAÑO y no la toca ni el tier ni la rareza; el Refuerzo suma encima (decreciente, x REFUERZO_MULT). Ver shield_mods.
@export var bloqueo: float = 0.10
# Aguantar detras del escudo tambien tapa del veneno. Sube de 0.05 a 0.12: el escudero es el que
# se come los golpes (aggro x2, x4 provocando) y era justo el que mas estados acumulaba. Ahora que
# RESISTENCIA_CAP es 1.0 no hay riesgo de que armadura + escudo den inmunidad por acumulacion.
@export var resist_estados_base: float = 0.12
@export var velocidad_mult: float = 0.95  # penaliza algo la velocidad de combate (<1). NO escala
@export var evasion_penal: float = 0.03   # baja la esquiva (grande penaliza mas). NO escala

# --- PERSONALIDAD DEL TAMAÑO ---
# Los tres escudos eran el MISMO escudo con otros numeros: mismas habilidades, mismo aggro, y solo
# cambiaba la magnitud. Con todo igualado el grande es siempre el correcto y los otros dos son
# escalones de una escalera, no opciones. Estos campos son lo que cada tamaño HACE y los otros no.
# Van CRUDOS (sin tier ni rareza), como velocidad_mult y evasion_penal: son del tamaño, y un
# escudo pristino no atrae mas golpes por ser pristino.

# CUANTO ATRAE LOS GOLPES, sobre el x2 de base por llevar escudo (Combatant.AGGRO_ESCUDO).
# 0.6 / 1.0 / 1.6 -> aggro efectivo 1.2 / 2.0 / 3.2. Sin esto el pequeño era "el grande peor":
# se comia los mismos golpes y paraba menos. Ahora la rodela te deja escurrirte.
@export var aggro_mult: float = 1.0
# CUANTA AMENAZA GENERAS con el (30/09, decision del usuario): lo que pegas y curas se multiplica por esto en la tabla
# de amenaza de cada enemigo (CombatObjetivos.generacion_amenaza). 2,5 / 3,25 / 4 del pequeño al grande: el tanque
# actua menos y pega menos, y con un x2 los DPS le quitaban la amenaza en dos turnos. Distinto de aggro_mult, que es
# lo que atraes SIN HACER NADA.
@export var amenaza_mult: float = 2.5
# RIPOSTE AL BLOQUEAR: probabilidad de devolver el golpe que paras, y con que fraccion del daño.
# Por PROBABILIDAD a proposito: contraatacar en CADA bloqueo es roto. Solo salta con la guardia
# arriba (igual que la autorregeneracion), asi que hay que gastar el turno en Defender o traerlo
# de gorra con el Golpe de escudo, que ya deja bloqueo_turnos = 1.
# Es la identidad del PEQUEÑO: el duelista que devuelve los golpes.
@export var contra_prob: float = 0.0
@export var contra_mult: float = 0.0

# --- HABILIDADES (KAN-57): las que aporta ESTE escudo (golpe de escudo...) ---
@export var habilidades: Array = []

# PRECIO base de la tienda (ver WeaponData.valor_base).
@export var valor_base: int = 400
