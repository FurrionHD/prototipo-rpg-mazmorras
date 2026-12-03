# ============================================================
#  wand_data.gd
#  RECURSO (Resource) con los DATOS de una VARITA. Se guarda como .tres.
#  Va en la mano SECUNDARIA del mago HIBRIDO (arma ligera + varita). NO se ataca
#  con ella: solo potencia la magia (magic_amp medio), da algo de regen de maná
#  (poco) y, sobre todo, define la VELOCIDAD DE CASTEO: al lanzar hechizos la
#  barra ATB se llena a la velocidad de la varita (no la del arma principal).
#  Solo compatible con armas ligeras (daga / espada corta / maza pequeña).
#  Ver Game.ficha.loadout_mods() / _secundaria_valida().
# ============================================================

extends Resource
class_name WandData

@export var nombre: String = "Varita"

# Potencia magica (multiplica el daño de hechizos). Media (menos que el bastón).
@export var magic_amp: float = 1.4
# Regen de maná por turno, PLANO (ver WeaponData.mp_regen_turno). Un 66% del baston: menos, pero
# no mucho menos — la varita deja una mano libre para un arma y el baston se come las dos, asi
# que dos tercios del goteo por la mitad del compromiso es el trato.
@export var mp_regen_turno: float = 0.33
# MANA AL ACERTAR EL BASICO con el arma PRINCIPAL (la varita no pega), en % del mana maximo (23/11, el jefe): 2/3 del
# baston, como su regen. Ver WeaponData.mana_golpe_pct.
@export var mana_golpe_pct: float = 0.0
# VELOCIDAD DE CASTEO: mientras casteas, la barra ATB usa esta velocidad. Se llama igual que
# en WeaponData (cast_vel_mult) y NO 'velocidad_mult': la varita no se blande, no tiene
# velocidad fisica, y tener el mismo nombre para dos cosas distintas se prestaba a liarla.
@export var cast_vel_mult: float = 1.2
# La varita apenas bloquea/estorba (va casi neutra en lo defensivo).
@export var bloqueo: float = 0.0
@export var evasion_penal: float = 0.0
# Prob. de critico MAGICO que aporta la varita de fabrica, igual que WeaponData.crit_bonus hace con
# el fisico. Hoy todas van a 0 y el critico magico sale entero de la mejora de Precision; existe
# para que algun dia pueda haber una varita con identidad de critico, como la daga entre las melee.
@export var crit_bonus: float = 0.0

# HABILIDADES (KAN-57) que aporta la varita al loadout (Array[AbilityData]). Como es de
# soporte y se lleva con OTRAS armas, su Canalizar da maná a peor ratio que el bastón.
@export var habilidades: Array = []

# HECHIZO DE SERIE de la varita (ver WeaponData.hechizo_base): se puede lanzar mientras la lleves,
# no se aprende, y al soltarla se va.
@export var hechizo_base: SpellData = null

# PRECIO base de la tienda (ver WeaponData.valor_base).
@export var valor_base: int = 480
