# ============================================================
#  stats_math.gd
#  FORMULAS del combate (estilo DanMachi). Convierten las habilidades
#  (0-999) + el nivel + las stats base en valores reales de combate.
#  Todos los COEFICIENTES estan aqui arriba para balancear facil.
#  (Mas adelante podemos moverlos a un Resource de configuracion.)
# ============================================================

extends RefCounted
class_name StatsMath
const _TAlma = preload("res://scripts/core/combatant/alma.gd")   # (14/12) la barra de almas del Rey inmortal

# --- Coeficientes ajustables ---------------------------------
# ATAQUE (nuevo modelo, estilo MH): la Fuerza NO se SUMA, MULTIPLICA el raw
# (base + arma). factor_fuerza = 1 + Fuerza / FUERZA_DIV. Asi crecer en Fuerza
# se nota de verdad y ademas escala con el arma. FUERZA_DIV = cada cuanta Fuerza
# equivale a +100% de daño (250 -> a 250 de Fuerza pegas el DOBLE; a 999, ×5).
# Se aplica IGUAL a jugador y enemigos (usan la misma Combatant.atk()).
const FUERZA_DIV := 250.0

# MAGIA: la Magia MULTIPLICA el raw del hechizo (dano_base), pero con RENDIMIENTOS DECRECIENTES:
# sube rapido al principio y se aplana. Antes era lineal (1 + Magia/250), o sea ×5.0 a Magia 999,
# y a stat maxeada el mago se disparaba (mataba jefes en 3 hechizos con Magia ~900). Ahora el techo
# es ×MAGIA_FACTOR_MAX (×3.5 a 999) y el maxeo se aplana SIN tocar el mid-game: a Magia 250 sigue
# pegando el DOBLE (×2.0), el punto de referencia de siempre. La Fuerza sigue lineal a proposito:
# el guerrero mete su progresion en el arma (tier), el mago la reparte entre la stat y el arma.
const MAGIA_CAP := 999.0         # tope de la stat (como el resto)
const MAGIA_FACTOR_MAX := 3.5    # factor de daño a Magia = cap
# Exponente de la curva (<1 = decreciente). Calibrado para que a Magia 250 el factor sea 2.0:
# ln((2.0-1)/(3.5-1)) / ln(250/999) = 0.661. Si tocas MAGIA_FACTOR_MAX, recalcula este para
# mantener el ancla del ×2 a 250 (o mueve el ancla a proposito).
const MAGIA_FACTOR_EXP := 0.661

# Multiplicador GLOBAL del daño de todos los hechizos (rebalance de magia: los hechizos pegaban
# muy poco, "una decima parte de la vida" y encima con dos turnos de casteo). Centralizado en
# resolve_spell para no tocar cada .tres; el backfire NO lo usa (va por tu vida maxima, no por el daño).
# PROVISIONAL: ×2 se noto excesivo en pruebas -> ×1.5. Revisar en pisos altos (ajuste-curvas-holistico).
const SPELL_DAMAGE_MULT := 1.5

# MANA: maximo = BASE_MP + Magia × MP_FROM_MAGIA. Numeros PROVISIONALES -> Excel.
const BASE_MP := 20.0
const MP_FROM_MAGIA := 0.033   # magia 999 -> +33 (max = 20 + 33 = 53)
# REGEN DE MANÁ: ya NO hay goteo por "estar ahi" (ni por turno de combate ni parado en el
# mapa: eso era esperar, no jugar). El maná se recupera JUGANDO — pegando y matando — y el
# goteo por turno lo pone SOLO el ARMA MAGICA (Combatant.mp_regen_turno): sin baston ni varita
# no regeneras por turno, punto.
#
# TODO ESTO VA EN NUMEROS PLANOS, NO EN % DEL MAXIMO, y el motivo es el que ordena el sistema:
# un hechizo cuesta un numero FIJO (Brasa 6, Tormenta 14). Lo que compite contra un coste fijo
# tiene que medirse contra el, no contra tu deposito. Un 4% del maximo por golpe parecia mas
# "elegante", pero crecia con la Magia mientras los hechizos seguian costando 6: con Magia 0 un
# golpe pagaba el 13% de una Brasa y con Magia 900 el 33%, o sea que el maná se aflojaba solo
# segun subias de nivel hasta dejar de importar. En plano, un golpe paga siempre lo mismo.
#
# MP_BASE es el pellizco "de pelear", sin arma magica de por medio. Se usa en DOS sitios: lo que
# devuelve un golpe que acierta, y la base de lo que suelta un enemigo al morir (ver mp_por_kill).
const MP_BASE := 0.2
# MANÁ POR ENEMIGO MATADO: mult(n) × (MP_BASE + el regen por turno de tu arma magica), por CADA
# bicho. Antes era un 25% del maximo POR COMBATE, y ahi habia dos problemas: el sabor mentia
# (matar a 4 daba lo mismo que matar a 1, cuando lo que se disuelve en ti es el NUCLEO de cada
# bicho) y sobre todo salias LLENO de cualquier pelea, asi que el maná no limitaba nada.
#
# El multiplicador POR BICHO baja cuanto mas grande es el corro: 1 bicho ×2.0, 2 ×1.75, 3 ×1.5,
# 4 (o mas) ×1.25. Asi el corro sigue dando mas maná EN TOTAL (premia la magia de area), pero un
# duelo 1v1 no te deja tirado: si gastaste un hechizo por un solo enemigo, ese nucleo te cunde el
# doble y no malgastas el maná del casteo. Se bajo de la tanda original (3.0/2.5/2.0/1.5) porque
# con la extraccion no es raro pillar un baston epico/legendario pronto, y su regen alto multiplica
# esto: con la curva vieja un baston asi salia LLENO de casi cualquier pelea.
const MP_KILL_MULT_BASE := 2.25  # el mult por bicho es MP_KILL_MULT_BASE - STEP×n_enemigos...
const MP_KILL_MULT_STEP := 0.25  # ...bajando esto por cada bicho del corro...
const MP_KILL_MULT_MIN := 1.25   # ...con suelo aqui (un corro de 4+ ya no baja mas)

# RECORTE del regen de maná (playtest): un mago recien empezado tiraba magias sin fin sin gastar
# una sola pocion. Se baja a la MITAD las DOS fuentes de regen de combate: el goteo por turno del
# arma magica, y el maná que sueltan los bichos al morir (que se cobra al terminar el combate). El
# maná por golpe basico (MP_BASE) NO se toca: es el pellizco de pelear a mano, ya minusculo.
const MP_REGEN_TURNO_MULT := 0.5   # goteo por turno del arma magica EN combate
const MP_KILL_MULT := 0.5          # maná por enemigo matado, AL terminar el combate

# RECORTE 2 (30/07/2026, playtest en otra maquina): un mago seguia sin gastar UNA sola poción de
# maná. El recorte no es plano a proposito: **depende del tamaño del corro**, poco con un bicho y
# mucho con cinco.
#
# El porque: el problema no era el duelo, era la pelea grande. Con el mult por bicho ya decayendo,
# un corro de cinco seguia soltando 3.1 veces lo de un duelo, asi que limpiar una sala te rellenaba
# el deposito y las pociones sobraban. Un recorte plano habria arreglado eso rompiendo el 1v1, que
# es justo donde el maná ya escuece (gastas un hechizo por un solo bicho).
#
# Interpola entre los dos puntos que se pidieron y se queda plano a partir de 5: por encima de eso
# los corros son raros y no hace falta seguir castigando.
const MP_KILL_RECORTE_1 := 0.90   # 1 bicho  -> −10%
const MP_KILL_RECORTE_5 := 0.75   # 5 bichos -> −25%

static func mp_kill_recorte(enemigos: int) -> float:
	var n: float = clampf(float(enemigos), 1.0, 5.0)
	return lerpf(MP_KILL_RECORTE_1, MP_KILL_RECORTE_5, (n - 1.0) / 4.0)

# Maná que devuelve UN golpe de arma que acierta.
static func mp_por_golpe() -> float:
	return MP_BASE

# Multiplicador de maná POR BICHO segun cuantos habia en la pelea (decae con el tamaño del corro).
static func mp_kill_mult(enemigos: int) -> float:
	return maxf(MP_KILL_MULT_MIN, MP_KILL_MULT_BASE - MP_KILL_MULT_STEP * float(enemigos))

# Maná que sueltan los enemigos al caer. 'regen_turno' = el goteo por turno de tu arma magica
# (0 si no llevas): el baston no solo te gotea, tambien hace que los nucleos te cundan mas.
static func mp_por_kill(regen_turno: float, enemigos: int = 1) -> float:
	return MP_KILL_MULT * mp_kill_recorte(enemigos) * mp_kill_mult(enemigos) \
		* (MP_BASE + maxf(regen_turno, 0.0)) * float(maxi(enemigos, 0))

# Resto de stats: siguen el modelo "base + habilidad × coef" (coef crece con el
# nivel). Numeros bajos a proposito: 999 no debe dar 999 de golpe.
# DEFENSA DE LOS ENEMIGOS (solo ellos: el jugador va por defense_jugador/RES_DEF_DIV).
#
# SUBIDOS x2.4 el 03/09/2026. Medido en los pisos hondos, los enemigos no tenian defensa que valiera:
# el Minotauro, jefe del piso 12, se quedaba en 26 contra los ~128 del jugador. Con MITIGATION_K = 30
# eso significa que le entraba el 54% de tu ataque a pelo, o sea que su unica defensa de verdad era
# tener 3.553 de vida. Y ese es el problema de fondo: si la unica forma de que un bicho hondo aguante
# es inflarle la vida, las peleas se hacen LARGAS en vez de PELIGROSAS (el clasico saco de golpes).
#
# Con esto un bicho hondo mitiga de verdad, y su vida se puede recortar despues sin que el tiempo de
# matarlo cambie -- pero el daño de cada golpe pasa a significar algo.
#
# En los pisos de arriba casi no se nota, y es lo que se busca: la parte que sube es la que va con la
# Resistencia del bicho, y un slime del piso 1 apenas tiene.
const DEF_COEF_BASE := 0.048
const DEF_COEF_GROWTH := 0.0144
const MAG_COEF_BASE := 0.02
const MAG_COEF_GROWTH := 0.006
const SPD_COEF_BASE := 0.02
const SPD_COEF_GROWTH := 0.006

# La Resistencia tambien da Vida (ademas de Defensa). Sutil a proposito.
const HP_FROM_RES := 0.15

# "Dureza" de la mitigacion: cuanto MENOR sea, MAS se nota la defensa.
#   daño = ataque × K / (K + defensa)
# Con K=30, una defensa de 6 ya reduce ~17% del daño.
const MITIGATION_K := 30.0

# Variacion aleatoria del daño por golpe (estilo Terraria): cada golpe hace
# ±este % alrededor del valor base, para que no se sienta robotico.
const DAMAGE_VARIANCE := 0.12   # ±12%
# ------------------------------------------------------------


# Calcula el coeficiente de una habilidad para un nivel dado.
static func _coef(base: float, growth: float, level: int) -> float:
	return base + growth * float(level - 1)


# ATAQUE: la Fuerza MULTIPLICA el raw (base + arma). Este es solo el factor;
# la multiplicacion por (base + arma) y por el motion_value se hace en Combatant.atk().
static func fuerza_factor(fuerza: float) -> float:
	return 1.0 + fuerza / FUERZA_DIV

# El factor del ATAQUE segun con que escale el arma (WeaponData.escala_destreza): la mezcla de Fuerza y
# Destreza con la MISMA recta que la Fuerza sola. Con escala 0 es fuerza_factor exacto.
static func ataque_factor(fuerza: float, destreza: float, escala_des: float) -> float:
	return fuerza_factor(lerpf(fuerza, destreza, escala_des))

# MAGIA: multiplica el dano_base del hechizo (paralelo a fuerza_factor). El
# magic_amp del arma (bastones/varitas, KAN-95) se aplica aparte en resolve_spell.
static func magia_factor(magia: float) -> float:
	return 1.0 + (MAGIA_FACTOR_MAX - 1.0) * pow(clampf(magia, 0.0, MAGIA_CAP) / MAGIA_CAP, MAGIA_FACTOR_EXP)

# Mana maximo segun la Magia (+ una base). FLOAT: asi las subidas pequeñas de Magia
# (y otras mejoras) se NOTAN en el maximo (se muestra con decimales).
static func max_mp_value(ab: Abilities, _level: int, base_mp: float = BASE_MP) -> float:
	return base_mp + ab.magia * MP_FROM_MAGIA

# stat efectiva = base + habilidad × coef(nivel)
static func defense_value(ab: Abilities, level: int, base_defense: float) -> float:
	return base_defense + ab.resistencia * _coef(DEF_COEF_BASE, DEF_COEF_GROWTH, level)

# DEFENSA MAGICA (enemigos, aditiva). Desde el 08/10/2026 la da la VOLUNTAD, no la Magia: la Magia es
# para pegar. Al bicho no le cambia nada: su Voluntad sale del mismo peso que tenia su Magia (ver
# EnemyData.peso_voluntad), asi que tus hechizos le entran igual que ayer.
static func magic_value(ab: Abilities, level: int, base_magic: float) -> float:
	return base_magic + ab.voluntad * _coef(MAG_COEF_BASE, MAG_COEF_GROWTH, level)

static func speed_value(ab: Abilities, level: int, base_speed: float) -> float:
	return base_speed + ab.agilidad * _coef(SPD_COEF_BASE, SPD_COEF_GROWTH, level)

# Vida maxima = base + Resistencia × HP_FROM_RES. FLOAT (se muestra con decimales,
# para que las subidas pequeñas de Resistencia se noten en el maximo).
static func max_hp_value(ab: Abilities, _level: int, base_hp: float) -> float:
	return base_hp + ab.resistencia * HP_FROM_RES


# ============================================================
#  FORMULAS DEL JUGADOR (MULTIPLICATIVAS) — SUBIR DE NIVEL
#  Aqui la habilidad MULTIPLICA su base, igual que la Fuerza hace con el ataque. Es lo que hace
#  que SUBIR DE NIVEL valga: al ascender se BAKEAN las bases (ver Game.excelia.subir_nivel), y como el
#  punto multiplica una base mayor, un punto de nivel 4 rinde mucho mas que uno de nivel 1. Con
#  las aditivas de arriba eso NO pasaba: +0.15 de vida por Resistencia daba igual tu base.
#
#  Los ENEMIGOS siguen usando las aditivas (por ahora): esto es solo del jugador (ver
#  Combatant.stats_multiplicativas).
#
#  DIVISORES: elegidos para que a NIVEL 1 (con la base de partida) den EXACTAMENTE los mismos
#  numeros que las aditivas -> cero rebalance al empezar. Sale de base*(stat/DIV) == stat*coef,
#  o sea DIV = base_inicial / coef. Ademas ya no usan el _coef por nivel: el crecimiento por
#  nivel lo aporta la base bakeada (si no, se contaria dos veces).
# ============================================================
const RES_HP_DIV := 333.33    # 50 (base_hp)      / 0.15  (HP_FROM_RES)
const RES_DEF_DIV := 250.0    # 5  (base_defense) / 0.02  (DEF_COEF_BASE)
const AGI_SPD_DIV := 250.0    # 5  (base_speed)   / 0.02  (SPD_COEF_BASE)
const MAG_DEF_DIV := 250.0    # 5  (base_magic)   / 0.02  (MAG_COEF_BASE); la multiplica la VOLUNTAD
const MAG_MP_DIV := 606.06    # 20 (BASE_MP)      / 0.033 (MP_FROM_MAGIA)

static func max_hp_jugador(ab: Abilities, base_hp: float) -> float:
	return base_hp * (1.0 + ab.resistencia / RES_HP_DIV)

static func defense_jugador(ab: Abilities, base_defense: float) -> float:
	return base_defense * (1.0 + ab.resistencia / RES_DEF_DIV)

static func speed_jugador(ab: Abilities, base_speed: float) -> float:
	return base_speed * (1.0 + ab.agilidad / AGI_SPD_DIV)

# DEFENSA MAGICA del jugador: la base (que bakea cada nivel) por la VOLUNTAD. Antes la multiplicaba la
# Magia y por eso solo el mago se protegia de la magia (decision del usuario, 08/10/2026).
static func magic_jugador(ab: Abilities, base_magic: float) -> float:
	return base_magic * (1.0 + ab.voluntad / MAG_DEF_DIV)

# LO QUE EMPUJAN LOS ESTADOS LA DESTREZA Y LA VOLUNTAD (08/10/2026). Las dos son SUMANDOS al carril de
# la formula de StatusEffects.prob_final (eficacia arriba, resistencia abajo), sin tope, como el
# resto de ese carril. Valen para jugador Y enemigo: el bicho mañoso te pega estados con mas tino.
#   - Destreza -> EFICACIA: la mano que encuentra el hueco tambien sabe donde meter el veneno. La
#     pidio el usuario junto con la Voluntad: si solo subiera la resistencia, los estados dejarian
#     de entrar en los dos sentidos.
#   - Voluntad -> RESISTENCIA a efectos, a todos por igual. Es el espejo exacto: a la misma Destreza
#     del que lanza y Voluntad del que recibe, quedan como estaban.
# Lineal y a 999 da el MAX, el mismo en las dos: +0,5 es lo que da un arma cinco rarezas por encima.
# PROVISIONALES: se afinan con la tabla de antes/despues.
const EFICACIA_DESTREZA_MAX := 0.5
const RESIST_VOLUNTAD_MAX := 0.5

static func eficacia_de_destreza(destreza: float) -> float:
	return maxf(destreza, 0.0) / 999.0 * EFICACIA_DESTREZA_MAX

static func resist_de_voluntad(voluntad: float) -> float:
	return maxf(voluntad, 0.0) / 999.0 * RESIST_VOLUNTAD_MAX

static func max_mp_jugador(ab: Abilities, base_mp: float) -> float:
	return base_mp * (1.0 + ab.magia / MAG_MP_DIV)


# GOLPE DE ESCUDO: cuanto "ataque" vale un punto de DEFENSA al dar un escudazo. La defensa y el
# ataque no viven en el mismo rango (un tanque tiene ~2x mas def que atk, un pegador ~0.7x), asi
# que hace falta este puente. Calibrado (2026-07-29) para que quien lleva escudo Y armadura pegue
# algo MAS que antes (que escalaba con el arma) y quien se cuelga un escudo con build de daño pegue
# bastante menos: es lo que convierte el escudazo en la jugada del tanque.
# Ver Combatant.atk_escudo y AbilityData.escudo_desde_golpe.
const ESCUDO_DEF_A_ATAQUE := 0.7


# (26/11, espada corta) LOS CRITICOS DE MAS por lo que lleva puesto el defensor: OJO DE DUELISTA (quien le señalo, contra su
# Hueco señalado) y PRESA FACIL (todos contra los Desjarretados de un Corte de tendones con el nodo, por cada uno de ellos que
# siga Desjarretado).
static func critico_espada(attacker: Combatant, defender: Combatant) -> float:
	var extra: float = 0.0
	var hueco = defender.get_status(StatusEffects.Id.HUECO_SENALADO)
	if hueco != null:
		extra += float(hueco.de_autor(attacker, "ojo"))   # (26/11) cada autor, su Ojo
	var desj = defender.get_status(StatusEffects.Id.DESJARRETADO)
	if desj != null and float(desj.extra("presa")) > 0.0 and desj.vinculo is Array:
		var n: int = (desj.vinculo as Array).filter(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.DESJARRETADO)).size()
		extra += minf(AbilityData.PRESA_TOPE, float(desj.extra("presa")) * float(n))
	return extra


# ORDEN DE ATAQUE: al marcado con el nodo no le valen las capas de esquiva.
static func capas_validas(defender: Combatant) -> Array:
	var hueco = defender.get_status(StatusEffects.Id.HUECO_SENALADO)
	if hueco != null and bool(hueco.extra("orden", false)):
		return []
	return defender.capas_esquiva()


# Daño = ataque mitigado por la defensa (rendimientos decrecientes).
#   daño = ataque × K / (K + defensa)
# Devuelve FLOAT (con decimales) para NO perder precision: asi mejoras pequeñas
# (4.31 -> 4.65) se notan en vez de redondearse ambas a "4". Minimo 0.1.
static func damage(attack: float, defense: float) -> float:
	return maxf(0.1, attack * factor_defensa(defense))


# ============================================================
#  LAS REGLAS NUEVAS (19/11/2026, memoria stats-misma-formula-todos), APAGADAS DE SERIE: solo las enciende el simulador de
#  peleas (tools/simulador_peleas.gd, reglas=nuevas) para compararlas con las de hoy. Hasta que el jefe lo decida, el juego
#  no cambia nada.
#   1. Los ENEMIGOS con la formula MULTIPLICATIVA del jugador (vida, defensa, velocidad, defensa magica): ver
#      Combatant._multiplicativa.
#   2. LA DEFENSA estilo Diablo 3 / WoW: lo que quita = def / (def + K), con K = 30 x 2,2^(tier del piso - 1) (pisos 1-6
#      igual que hoy) y TOPE del 75 %. Fisica y magica igual, en los dos sentidos.
# ============================================================
static var reglas_nuevas := false
static var esquiva_extra_campo: Callable = Callable()   # (11/12) nodos_estallido: (defensor) -> esquiva de mas (Cobijo de la luna)
static var sin_esquiva_campo: Callable = Callable()   # (11/12) campo_filo.gd: (atacante, defensor) -> no puede esquivar
# (21/11) DOS INTERRUPTORES MAS (memoria magias-valoracion-21-11). magia_suma ENCENDIDO EN EL JUEGO desde el 22/11
# (el jefe, tras la investigacion); bakeo_suave apagado (probado: no hace falta por ahora). El simulador los cambia:
#   magia_suma: lo que el mago GUARDA al subir de nivel (magia_base_factor) va como la base del guerrero: SUMA con lo que
#     pone el baston (guardado + (magic_amp - 1)) en vez de multiplicarlo todo. En el nivel 1 (guardado 1) da lo mismo
#     que hoy; arriba quita el salto de x2,8 por nivel que tenia el mago y el guerrero no.
#   bakeo_suave: lo que se guarda al subir cuenta ENTERO hasta este valor de stat y a BAKEO_SUAVE_PESO por encima
#     (-1 = apagado). Para que subir con 600 o con 900 no separe para siempre la vida/defensa/velocidad.
static var magia_suma := true
static var bakeo_suave := -1.0
# El AJUSTE GENERAL del daño de las magias (22/11, EN EL JUEGO): con magia_suma y el baston por tier como un arma, 0,54
# deja la magia TIPICA (mediana de las 14, cada una en su papel) en x1,8 del arma TIPICA en todos los pisos (tanda
# inv_14_ajuste). Las fuertes siguen fuertes: baja todas por igual. El simulador lo cambia con 'magia_mult'.
static var magia_dano_mult := 0.54
const BAKEO_SUAVE_PESO := 0.5

static func stat_para_bakeo(v: float) -> float:
	if bakeo_suave < 0.0 or v <= bakeo_suave:
		return v
	return bakeo_suave + (v - bakeo_suave) * BAKEO_SUAVE_PESO

# El multiplicador del baston con lo guardado del mago (los dos modos de arriba).
static func amp_con_guardado(amp: float, guardado: float) -> float:
	return guardado + amp - 1.0 if magia_suma else amp * guardado
static var tier_forzado := -1          # el tier del piso para la K (el simulador lo fija; -1 = el del piso actual)
#   3. ENEMIGOS CON NIVEL ("espejo del jugador", cada nivel = PISOS_NIVEL pisos): el que nace con nivel_enemigos > 1 bakea
#      sus bases como el jugador al subir (EnemyData._bakear_nivel). Va en EnemyData.crear_combatant para que lo cojan
#      TODOS los que entran en la pelea, tambien las crias, invocados y refuerzos que llegan a mitad (19/11: antes solo
#      lo hacia el simulador con los que abrian la pelea). Hoy lo fija solo el simulador; de serie 1 = nada.
#      vel_enemigos_factor > 0: su velocidad no se bakea, se queda la de nacer x esto (la "relativa" del simulador).
const PISOS_NIVEL := 12
static var nivel_enemigos := 1
static var vel_enemigos_factor := 0.0
#   4. EL AGUANTE POR NIVEL (23/11, memoria rangos-magias-y-habilidades): con los arboles, las habilidades y magias suben
#      ~40 % de daño por tier, y el jefe quiere que los enemigos aguanten algo MAS (~50 %) para que las peleas se alarguen
#      poco a poco y haya que prepararse. Va en la SUBIDA DE NIVEL de los enemigos (EnemyData._bakear_nivel), no en sus
#      fichas: asi lo cogen todos, los de hoy y los que se hagan, sin un multiplicador suelto por ficha. SOLO vida y
#      defensa (su daño ya esta bien); mucho mas en vida que en defensa (la defensa hunde los golpes pequeños y ya se
#      doblo el 20/11). 1 = como hoy. Hoy lo cambia solo el simulador (aguante_vida= / aguante_def=).
static var aguante_vida_nivel := 1.0
static var aguante_def_nivel := 1.0
#   5. EL AGUANTE POR ESCALON DE 6 PISOS (23/11 noche, el jefe: "que cada escalon de 6 pisos pida minimo 1 golpe mas, tambien
#      con las habilidades mejoradas"): una TABLA, un multiplicador por escalon (1-6, 7-12, 13-18... hasta el 55-60), a la
#      vida de cada enemigo segun el PISO DE VERDAD en que sale (no el local). Va aparte del aguante por nivel para poder
#      calibrar escalon a escalon. Y otra al DAÑO de los enemigos (por si las peleas largas te matan). Vacias = nada.
#      Hoy las pone solo el simulador (aguante_tabla= / dano_tabla=).
static var aguante_escalon: Array = []
# (23/11 noche) LOS JEFES Y LOS MUTANTES con su propia tabla (vacia = la de los normales). Solo el simulador.
static var aguante_jefes: Array = []
static var dano_jefes: Array = []
static var aguante_mut: Array = []
static var dano_mut: Array = []
static var dano_escalon: Array = []

static func escalon_de(piso_real: int) -> int:
	return maxi(0, (maxi(1, piso_real) - 1) / 6)

static func de_tabla(tabla: Array, piso_real: int) -> float:
	if tabla.is_empty():
		return 1.0
	return float(tabla[clampi(escalon_de(piso_real), 0, tabla.size() - 1)])
const K_CRECE_POR_TIER := 2.2
const TOPE_DEFENSA := 0.75

static func k_defensa() -> float:
	if not reglas_nuevas:
		return MITIGATION_K
	var tier: int = tier_forzado if tier_forzado > 0 else int(ceil(float(maxi(1, Game.current_floor)) / 6.0))
	return MITIGATION_K * pow(K_CRECE_POR_TIER, float(tier - 1))

# Lo que deja pasar la defensa 'def' (1 = todo): K / (K + def); con las reglas nuevas, nunca menos de 1 - TOPE_DEFENSA.
static func factor_defensa(defense: float) -> float:
	var k: float = k_defensa()
	var f: float = k / (k + maxf(defense, 0.0))
	return maxf(f, 1.0 - TOPE_DEFENSA) if reglas_nuevas else f


# ============================================================
#  CRITICOS Y EVASION (KAN-52 / KAN-53)
#  Se calculan como un CONTEST entre dos habilidades, o sea un RATIO:
#     frac  = propia / (propia + rival)             -> 0.5 en igualdad
#     chance = parity + (frac - 0.5) × 2 × spread   (capado suelo/techo)
#  Al ser un ratio (adimensional) se AUTO-EQUILIBRA al subir de nivel: contra
#  enemigos igual de escalados la probabilidad no cambia; solo sacas ventaja
#  contra los que se quedan atras. Por eso NO necesita coeficiente por nivel.
#  Reparto de stats: Destreza = precision (crit), Agilidad = esquiva.
#
#  SUELO (CONTEST_BASE): frac = propia/(propia+rival) se SATURA cuando una stat
#  es ~0 (0 vs 14 se trata igual que 0 vs 999). Sumamos una base a AMBAS stats:
#     frac = (propia+BASE) / (propia+BASE + rival+BASE)
#  Asi al principio (stats bajas) todo queda cerca de la paridad (mas margen), y
#  al subir de nivel (stats de cientos) la base es despreciable -> contest real.
# ------------------------------------------------------------
const CONTEST_BASE := 40.0  # suelo comun a ambas stats (suaviza el arranque)

const CRIT_PARITY := 0.10   # prob. de critico con Destreza = Agilidad rival
const CRIT_SPREAD := 0.35   # cuanto sube/baja por ventaja de habilidad
const CRIT_MIN := 0.02
const CRIT_MAX := 0.40      # tope: un enemigo bestial nunca te critea mas de esto
# Multiplicador BASE de daño critico. Encima se suma el crit_dmg del ATACANTE (KAN-52), que sale
# del arma: base comun × RAREZA + mejoras de Precision (ver Upgrades.CRIT_DMG_BASE). Un arma comun
# sin mejoras deja el critico en ×1.50; una obra maestra muy afinada se acerca al ×2.05. Los
# enemigos no llevan arma con rareza -> critean al ×1.25 pelado.
#
# BAJADO de 1.5 a 1.25 el 29/07, a la vez que la MAGIA estrenaba critico propio (resolve_spell).
# Meter criticos en una via nueva sin tocar la base habria subido el daño global del juego; con el
# recorte, lo que se gana por un lado se compensa por el otro. Es la fuente UNICA: la usan el golpe
# fisico, el hechizo y las cuatro fichas de la UI que lo enseñan.
const CRIT_MULT := 1.25

const EVADE_PARITY := 0.05
const EVADE_SPREAD := 0.30
const EVADE_MIN := 0.03     # siempre queda algo de esquiva (nunca casi 0)
const EVADE_MAX := 0.35     # tope normal: nunca te esquivan mas de esto (peleable)
const EVADE_MAX_BUFF := 0.65  # tope ELEVADO cuando una HABILIDAD o BUFF sube tu esquiva (rompe el 0.35)

# Defender: el daño recibido se multiplica por (1 - defend_block) del defensor,
# donde defend_block viene del loadout (base 0.3 + escudo/arma secundaria).
# Capamos la reduccion entre estos limites (nunca 0 daño, nunca casi todo).
# (30/11, el jefe) EL BLOQUEO VA POR CAPAS, como la esquiva: Defender es una capa, el escudo otra y cada extra (nodos,
# facultades, Cerrojo, Pared...) otra; cada una para su parte de LO QUE PASA de las anteriores (ver capa()). Antes se
# SUMABA con techo del 80 % y los extras se perdian contra el techo con el escudo grande. Ahora cada capa se nota siempre,
# cada vez un poco menos, y el techo es solo de seguridad.
const DEFEND_TAKEN_MIN := 0.1   # como maximo bloquea el 90% (seguridad: nunca inmune)
const DEFEND_TAKEN_MAX := 0.9   # como minimo bloquea el 10%


# UNA CAPA MAS de bloqueo sobre lo ya bloqueado: para 'capa' de lo que pasa. capa(0.2, 0.3) = 0.44.
static func capa(bloqueado: float, capa_nueva: float) -> float:
	return 1.0 - (1.0 - clampf(bloqueado, 0.0, 1.0)) * (1.0 - clampf(capa_nueva, 0.0, 1.0))
# Defender REDUCE los criticos en tu contra, pero NO los anula. Antes los ponia a cero, y una
# inmunidad absoluta es siempre demasiado: Defender apagaba de golpe la mecanica entera del
# critico -- ni la afinidad del arma del bicho ni su Destreza contaban para nada ese turno, y las
# habilidades que dejan en guardia (golpe de escudo, postura del estoque) heredaban gratis esa
# inmunidad. A la mitad sigue siendo una razon de peso para Defender contra quien pega criticos,
# pero el rival conserva su jugada.
const DEFEND_CRIT_MULT := 0.5
# Cuanto del BLOQUEO vale contra un golpe MAGICO SIN ESCUDO (17/11): la mitad. Con escudo, lo de su tamaño
# (ShieldData.BLOQUEO_MAGIA_FRAC). Ver resolve_magico_enemigo.
const DEFEND_BLOQUEO_MAGIA := 0.5

# Armadura: reduccion PORCENTUAL SIEMPRE activa (aparte de la DEF plana, que va por
# la mitigacion K/(K+DEF)). Se aplica a TODO golpe recibido, criticos incluidos.
# Tope para que ni con set pesado de tier alto te vuelvas invulnerable (la DEF
# plana NO tiene techo; el % SI). Ver Game.ficha.armor_mods() (media ponderada por slot).
const ARMOR_REDUCTION_MAX := 0.20

# El aturdir YA NO TIENE TOPE PROPIO. Tenia uno (0.6) porque corria por su carril: probabilidad del
# arma x contest de Fuerza x su propia resistencia, sin pasar por la resistencia a efectos. Hoy va por
# StatusEffects.prob_final como cualquier otro estado -- techo comun del 95% -- y lo que impide
# encadenarlo es el DECAIMIENTO DE CONTROL (Combatant.decaimiento_control), que es una respuesta mejor:
# el primero entra igual de bien, el cuarto no entra.

# HUIR (KAN-55): probabilidad de escapar = CONTEST de Agilidad propia vs la del
# rival (mismo modelo que esquiva/crit). 50% en igualdad; la ventaja de Agilidad
# sube/baja hasta los topes. Al ser un ratio se auto-equilibra al escalar de nivel.
const FLEE_PARITY := 0.5
const FLEE_SPREAD := 0.45
const FLEE_MIN := 0.10
const FLEE_MAX := 0.95
# ------------------------------------------------------------


static func _contest(own: float, rival: float, parity: float, spread: float,
		lo: float, hi: float) -> float:
	# Base comun a ambas stats: evita la saturacion cuando una es ~0 y da margen
	# al arranque (se vuelve despreciable con stats altas -> contest real).
	var o := own + CONTEST_BASE
	var r := rival + CONTEST_BASE
	var frac := o / (o + r)
	return clampf(parity + (frac - 0.5) * 2.0 * spread, lo, hi)

# Factor RELATIVO 0..2: 1.0 en igualdad, >1 si superas al rival, <1 si te supera.
# Sirve para escalar efectos por dificultad (p.ej. el aturdir). Mismo suelo.
static func _ratio_factor(own: float, rival: float) -> float:
	var o := own + CONTEST_BASE
	var r := rival + CONTEST_BASE
	return clampf((o / (o + r)) / 0.5, 0.0, 2.0)

# Prob. de que el ATACANTE haga critico: su Destreza vs Agilidad del defensor.
static func crit_chance(attacker_destreza: float, defender_agilidad: float) -> float:
	return _contest(attacker_destreza, defender_agilidad,
		CRIT_PARITY, CRIT_SPREAD, CRIT_MIN, CRIT_MAX)

# Prob. de que el DEFENSOR esquive: su Agilidad vs Destreza del atacante.
static func evade_chance(defender_agilidad: float, attacker_destreza: float) -> float:
	return _contest(defender_agilidad, attacker_destreza,
		EVADE_PARITY, EVADE_SPREAD, EVADE_MIN, EVADE_MAX)


# Prob. de HUIR (KAN-55): tu Agilidad vs la Agilidad del enemigo.
static func flee_chance(own_agilidad: float, rival_agilidad: float) -> float:
	return _contest(own_agilidad, rival_agilidad,
		FLEE_PARITY, FLEE_SPREAD, FLEE_MIN, FLEE_MAX)


# ------------------------------------------------------------
# RADIO DE MOVIMIENTO EN EL COMBATE TACTICO: cuanto puede andar alguien en SU turno, en px de mundo.
# Sale de la AGILIDAD contra el liston del piso (Game.excelia.agilidad_esperada_piso), el mismo que manda en
# la velocidad por el mapa: quien cumple el liston anda RADIO_MOV_BASE, y el suelo y el techo lo
# acotan para que ni el torpe se quede clavado ni el agil cruce la arena de una zancada.
#
# LA MISMA REGLA PARA LOS DOS BANDOS (decision del usuario): el bicho tambien anda lo que le da su
# Agilidad. Asi puedes contar distancias y quedarte fuera de su alcance, que es lo que hace que
# colocarse signifique algo.
#
# El SOBREPESO va encima, fuera del clamp: el que va cargado anda menos aunque sea agil, y se
# explica solo. Una celda del suelo son 32 px.
const RADIO_MOV_BASE := 96.0   # 3 celdas: lo que anda quien va justo en el liston
const RADIO_MOV_MIN := 48.0    # 1,5 celdas: nadie se queda sin paso
const RADIO_MOV_MAX := 160.0   # 5 celdas: el techo, para que la arena siga siendo un tablero

static func radio_movimiento(agilidad: float, agilidad_ref: float, sobrepeso: float = 1.0) -> float:
	var r: float = RADIO_MOV_BASE * (maxf(agilidad, 0.0) / maxf(agilidad_ref, 1.0))
	return clampf(r, RADIO_MOV_MIN, RADIO_MOV_MAX) * clampf(sobrepeso, 0.0, 1.0)


# IMBUICION (KAN-58): prob. de que tus golpes imbuidos PRENDAN su estado (quemadura, rayo,
# mojado). Es la 'base' del hechizo escalada por un CONTEST de tu Magia contra la Resistencia
# del rival: 1.0 en igualdad (te quedas en la base), sube contra debiles y baja contra bestias.
# Asi escala con tu Magia de forma RELATIVA y nunca se infla ni se queda obsoleta.
const IMBUE_PROC_MAX := 0.60
# Tope de las imbuiciones que pone un ARMA (no un hechizo). Mas alto porque su base ya lo es: la
# daga envenena al 60% en igualdad, y con el tope de los hechizos no habria margen para que la
# Destreza subiera nada. Sigue por debajo de 1.0 a proposito: nunca es seguro.
const IMBUE_PROC_MAX_ARMA := 0.85
# 'de_arma' = la imbuicion la puso un ARMA (el veneno de la daga) y no un hechizo. Cambia el TOPE:
# el 0.60 de los hechizos capaba en su propia base el escalon de 1 stack de la daga (0.60), asi que
# subir Destreza no habria hecho absolutamente nada. Con IMBUE_PROC_MAX_ARMA crece con la stat pero
# sigue sin poder ser seguro. Ver Combatant.roll_imbue.
static func imbue_proc_chance(base: float, stat: float, rival_resistencia: float,
		de_arma: bool = false) -> float:
	var tope: float = IMBUE_PROC_MAX_ARMA if de_arma else IMBUE_PROC_MAX
	return clampf(base * _ratio_factor(stat, rival_resistencia), 0.0, tope)


# Resuelve un ataque completo: esquiva -> critico -> mitigacion/defensa -> aturdir.
# defending: true si el DEFENSOR eligio Defender este turno (mitiga el daño, suma la defensa de su
# escudo y deja los criticos en tu contra a la mitad; NO los anula, ver DEFEND_CRIT_MULT).
# Usa los mods del loadout guardados en el Combatant (crit_bonus, evasion_penal,
# defend_block, dano_tipo, aturdir_base). motion_value ya va dentro de atacante.atk().
# Devuelve { "damage": float, "evaded": bool, "crit": bool, "aturde": bool,
#            "evade_p": float, "crit_p": float, "aturde_p": float } (las _p para logs).
# atk_override >= 0 -> el daño NO sale de attacker.atk() sino de ese valor. Lo usa el GOLPE DE
# ESCUDO, que pega con la DEFENSA del que lo da (Combatant.atk_escudo) y no con su arma. Solo
# cambia la MAGNITUD: esquiva, critico y aturdir se siguen resolviendo igual, porque quien pega
# sigue siendo el mismo con su misma Destreza.
# (01/12, Culatazo) TODOS A UNA: a quien lleva su Marca, mas critico de todo el que le pegue.
# (03/12) OS VEN EL BULTO (Lluvia de flechas): los compañeros de quien lo dejo A la vista. BLANCO FACIL (Flecha clavadora): las flechas
# de quien lo clavo, mientras siga Enraizado.
static func critico_tiro(attacker: Combatant, defender: Combatant) -> float:
	var extra: float = blanco_facil(attacker, defender)
	var vi = defender.get_status(StatusEffects.Id.A_LA_VISTA)
	if vi != null:
		var mejor: float = 0.0
		for a in vi.autores:
			if a["c"] != attacker:
				mejor = maxf(mejor, float((a["ex"] as Dictionary).get("vista_crit", 0.0)))
		extra += mejor
	return extra


static func blanco_facil(attacker: Combatant, defender: Combatant) -> float:
	if not attacker.a_distancia or attacker.perfora:
		return 0.0
	var en = defender.get_status(StatusEffects.Id.ENRAIZADO)
	return float(en.de_autor(attacker, "clav_facil")) if en != null else 0.0


static func marca_crit_de(defender: Combatant) -> float:
	var mk = defender.get_status(StatusEffects.Id.MARCA)
	return float(mk.extra("marca_crit", 0.0)) if mk != null else 0.0


# LA ESQUIVA FISICA de 'defender' contra 'attacker' (la de resolve_attack, sacada aqui el 01/12 para el Choque en cadena).
static func prob_esquiva(attacker: Combatant, defender: Combatant) -> float:
	# Esquiva EXTRA de HABILIDADES/BUFFS (0 = ninguna). Si hay, SUMA a la esquiva y ademas
	# ROMPE el tope normal: puedes pasar del EVADE_MAX de 0.35 hasta EVADE_MAX_BUFF (0.65).
	# Generico: hoy lo alimenta la postura del estoque, manana cualquier buff de esquiva.
	var evasion_extra := defender.evasion_bonus + defender.status_evade_flat() + defender.luna_esquiva()   # (20/11) + la luna nueva del set Noche de luna
	evasion_extra += float(esquiva_extra_campo.call(defender)) if esquiva_extra_campo.is_valid() else 0.0   # (11/12) Cobijo de la luna
	var evade_cap := EVADE_MAX_BUFF if evasion_extra > 0.0 else EVADE_MAX
	# ACIERTO del atacante mas lo que le pongan sus ESTADOS. La Ceguera va aqui en negativo, con lo
	# que sube la esquiva del otro sin tocarsela: pega peor EL, contra todo el mundo. Como esto es la
	# funcion unica de las dos ramas, cegar vale igual contra el jugador que contra un enemigo.
	var acierto := attacker.precision + attacker.status_precision_flat()
	return clampf(evade_chance(defender.hab("agilidad"), attacker.hab("destreza")) - defender.evasion_penal - acierto
		+ evasion_extra, 0.0, evade_cap)


# SOLO LA TIRADA DE ESQUIVA (la normal y sus capas), sin daño ni nada mas: lo que le pasa a quien se puede APARTAR de
# algo que no es un golpe de arma (el cuerpo que le estampan encima, 01/12). true = se aparta.
static func tira_esquiva(attacker: Combatant, defender: Combatant) -> bool:
	if randf() < prob_esquiva(attacker, defender):
		return true
	for capa in capas_validas(defender):
		if randf() < float(capa):
			return true
	return false


static func resolve_attack(attacker: Combatant, defender: Combatant,
		defending: bool = false, atk_override: float = -1.0, crit_extra: float = 0.0,
		penetra_extra: float = 0.0, puede_esquivar: bool = true) -> Dictionary:
	# Por hab() y no por abilities.*: los platos suben la HABILIDAD BASE, asi que la Destreza/
	# Agilidad que se usan aqui son las EFECTIVAS (ver Combatant.hab).
	var atk_dex := attacker.hab("destreza")
	var def_agi := defender.hab("agilidad")
	# (23/11) CERROJO (arbol del basico de la maza): cubierto hasta su turno = bloquea como si defendiera, con mas
	# bloqueo y mas defensa del escudo. Si ya defendia, no se dobla: es el mismo bloqueo con lo extra encima.
	var cubierto: float = defender.fac_cubierto
	if cubierto > 0.0:
		defending = true

	# Probabilidades (se calculan SIEMPRE, para poder loguearlas aunque no apliquen).
	# ACIERTO del atacante (mejora Precision) baja la evasion del defensor. La esquiva
	# de armadura del defensor ya entra via su evasion_penal (negativo = bonus).
	# Esquiva EXTRA de HABILIDADES/BUFFS (0 = ninguna). Si hay, SUMA a la esquiva y ademas
	# ROMPE el tope normal: puedes pasar del EVADE_MAX de 0.35 hasta EVADE_MAX_BUFF (0.65).
	# Generico: hoy lo alimenta la postura del estoque, manana cualquier buff de esquiva.
	var evade_p := prob_esquiva(attacker, defender)
	# RESIST. CRITICOS del defensor (armadura pesada) baja el crit del atacante.
	# Defender NO anula el critico: lo deja a la MITAD (DEFEND_CRIT_MULT). El x0.5 va DESPUES del
	# clamp, sobre la probabilidad ya resuelta, para que reduzca lo que de verdad te iban a sacar.
	var crit_p := clampf(crit_chance(atk_dex, def_agi) + attacker.crit_bonus + attacker.crit_flat
		+ attacker.status_crit_flat() + crit_extra + critico_espada(attacker, defender) - defender.crit_resist
		+ attacker.crit_siguiente + marca_crit_de(defender) + critico_tiro(attacker, defender), 0.0, 1.0)   # (30/11) + Leer el golpe (Postura de rodela)
	if defending:
		crit_p *= DEFEND_CRIT_MULT
	# EL ATURDIR VA POR DONDE VAN TODOS LOS ESTADOS. Hasta ahora tenia carril propio -- su propio
	# contest de Fuerza, su propia resistencia (stun_taken_mult) y su propio tope (ATURDIR_MAX) --, y
	# eso era justo lo que lo hacia funcionar distinto a los demas y lo que dejaba a los jefes
	# indefensos: ni la eficacia ni la resistencia a efectos le decian nada.
	#
	# Ahora `aturdir_base` es solo la PROBABILIDAD BASE que aporta el arma (su identidad: un martillo
	# aturde y una daga no) y de ahi manda StatusEffects.prob_final, con la resistencia al control del
	# defensor -- que ya incluye su stun_resist, su afinidad y el Rayo que lleve encima -- contra la
	# eficacia del atacante. Lo que evita el encadenado ya no es un tope, es el decaimiento de control.
	var aturde_p := 0.0
	if attacker.aturdir_base > 0.0:
		# (01/12) + el Grito de guerra (Grito de aliento) que lleve encima
		aturde_p = StatusEffects.prob_final(attacker.aturdir_base + attacker.aturdir_de_estados(), attacker, defender,
			StatusEffects.Id.ATURDIDO)

	# (01/12, Culatazo) ABRIRLE LA GUARDIA: el siguiente golpe de un compañero del que se la abrio no se puede esquivar.
	if puede_esquivar and defender.has_meta(&"guardia_abierta") and defender.get_meta(&"guardia_abierta") != attacker:
		defender.remove_meta(&"guardia_abierta")
		puede_esquivar = false
		print("[maza] %s tiene la guardia abierta: este golpe no se esquiva" % defender.nombre)
	# (02/12, Golpe sismico) SUELO TRAICIONERO: con el suelo roto bajo los pies, hasta su turno no esquiva.
	if puede_esquivar and defender.has_meta(&"sin_esquiva"):
		puede_esquivar = false
	# (11/12) CAMPO DE CLARIDAD (Filo radiante): lo pone campo_filo.gd; dentro, los tuyos no fallan.
	if puede_esquivar and sin_esquiva_campo.is_valid() and bool(sin_esquiva_campo.call(attacker, defender)):
		puede_esquivar = false
	# (03/12, Flecha clavadora) BLANCO FACIL: clavado no esquiva las flechas de quien lo clavo.
	if puede_esquivar and blanco_facil(attacker, defender) > 0.0:
		puede_esquivar = false
	# 1) Esquiva: base − penalizacion de esquiva del defensor (escudo estorba). Sin 'puede_esquivar' (el apreton
	# del Enrosque: te tiene rodeado) no hay a donde apartarse.
	if puede_esquivar and randf() < evade_p:
		return {"damage": 0.0, "evaded": true, "crit": false, "aturde": false,
			"evade_p": evade_p, "crit_p": crit_p, "aturde_p": aturde_p}
	# (25/11) LAS CAPAS DE ESQUIVA: ha pasado la normal; otra tirada por cada capa (solo si las hay: sin capas no se tira
	# nada mas y las peleas sin guardia salen igual que antes).
	if puede_esquivar:
		for capa in capas_validas(defender):
			if randf() < float(capa):
				return {"damage": 0.0, "evaded": true, "crit": false, "aturde": false, "capa": true,
					"evade_p": evade_p, "crit_p": crit_p, "aturde_p": aturde_p}

	# 2) Daño base (raw×motion_value en atk()) mitigado por la defensa. FLOAT.
	# Si esta DEFENDIENDO, su escudo suma su defensa aqui (defend_defense): un escudo solo protege
	# de lo que paras con el, asi que no puede ir en def_value() como la armadura.
	# La PENETRACION del arma (ligeras) come una parte de la defensa del CUERPO, no la del escudo con
	# el que te paran. Un escudazo (atk_override) no pega con el arma, asi que no la lleva.
	# 'penetra_extra' = la que pone la habilidad encima (AbilityData.penetracion_extra).
	# (27/11, espada larga) ¡POR LOS HUECOS! (Voz de mando): con la Voz, ignoran un poco mas.
	var voz = attacker.get_status(StatusEffects.Id.VOZ_MANDO)
	if voz != null:
		penetra_extra += float(voz.extra("voz_penetra"))
	var penetra := clampf(attacker.penetracion + penetra_extra, 0.0, 1.0) if atk_override < 0.0 else 0.0
	# (23/11) ROMPEARMADURA (arbol del basico del hacha): las cargas que lleva le quitan defensa contra TODOS.
	var rompe: float = clampf(float(defender.rompe_armadura_n) * defender.rompe_armadura_valor, 0.0, 0.9)
	var def_val := defender.def_value() * (1.0 - penetra) * (1.0 - rompe) 		+ (defender.defend_defense * (1.0 + cubierto) if defending else 0.0)
	var atk_crudo: float = atk_override if atk_override >= 0.0 else attacker.atk()
	var dmg := damage(atk_crudo, def_val)
	# CUANTO SE HA COMIDO LA MITIGACION, como un solo factor. Se va acumulando en los TRES sitios
	# que mitigan (defensa, armadura, bloqueo) y sale por 'dmg_sin_mitigar': el golpe que te habrian
	# metido a pelo. Lo usa la excelia de Resistencia — lo que te enseña es la fuerza del golpe que
	# paras, no el arañazo que te queda despues de pararlo, porque si no el tanque vive clavado en el
	# suelo del clamp: tiene mucha vida Y mucha mitigacion, o sea doble castigo por hacer su trabajo.
	# Va como factor acumulado y NO repitiendo el pipeline aparte: dos copias se desincronizan.
	var mitig := factor_defensa(def_val)
	# Variacion aleatoria por golpe (±DAMAGE_VARIANCE), estilo Terraria.
	var variacion: float = randf_range(1.0 - DAMAGE_VARIANCE, 1.0 + DAMAGE_VARIANCE)
	dmg *= variacion

	# 3) Critico (Defender lo ANULA). El multiplicador = base + el crit_dmg del arma del atacante
	# (base × rareza + Precision). Sin arma con rareza (enemigos) se queda en el CRIT_MULT pelado.
	var is_crit := false
	if crit_p > 0.0 and randf() < crit_p:
		is_crit = true
		dmg *= CRIT_MULT + attacker.crit_dmg

	# 3.5) Armadura: reduccion porcentual SIEMPRE activa (afecta tambien al critico).
	var f_armadura := (1.0 - clampf(defender.armor_reduction, 0.0, ARMOR_REDUCTION_MAX))
	dmg *= f_armadura
	mitig *= f_armadura
	# 3.55) LA COSTRA DE SANGRE (18/11, el Coagulo y la Madre): con la costra puesta el golpe fisico le entra a medias. Se
	# mira en ESTE golpe: si el anterior se la rompio, este ya entra entero.
	if defender.con_costra_sangre():
		dmg *= defender.costra_fisico
		mitig *= defender.costra_fisico

	# 3.6) PASIVAS SLAYER (del jugador): +daño a una familia, −daño de ella. Los dicts van vacios en
	# los enemigos (mult 1.0), asi que esto solo tiene efecto cuando el jugador tiene el slayer.
	dmg *= attacker.mult_vs(defender.familia)     # el jugador pega mas a esa familia
	dmg *= defender.mult_from(attacker.familia)   # y encaja menos de ella

	# 4) Defensa activa: reduce el daño segun el bloqueo del loadout del defensor.
	if defending:
		var f_bloqueo := clampf((1.0 - defender.defend_block) * (1.0 - defender.bloqueo_extra) * (1.0 - cubierto), DEFEND_TAKEN_MIN, DEFEND_TAKEN_MAX)
		dmg *= f_bloqueo
		mitig *= f_bloqueo
	# (30/11) LAS CAPAS DE LAS FACULTADES DEL BOTON DEFENDER (Cargas que anulan, Coraza por cargas, la de Cubrir al de al
	# lado que te pone un compañero): capas tambien, encima de lo de arriba, con el mismo techo de seguridad del 90 %.
	var f_fac: float = defender.fac_capas_golpe(defending)
	if f_fac < 1.0:
		f_fac = maxf(f_fac, DEFEND_TAKEN_MIN)
		dmg *= f_fac
		mitig *= f_fac

	# 4.5) ELEMENTOS (KAN-58). Dos cosas distintas, a proposito:
	#  a) El golpe ENTERO va del elemento del atacante (enemigos: el slime de fuego pega fuego).
	#     El jugador tiene elemento_ataque NINGUNO -> mult 1.0, no le afecta.
	#  b) La IMBUICION añade una PORCION de daño elemental encima, que SI sufre la
	#     resistencia/debilidad del objetivo. Nunca penaliza el daño base: solo el extra.
	var mult_elem := Elementos.mult_recibido(attacker.elemento_ataque, defender)
	dmg *= mult_elem
	# LAS PASIVAS DEL QUE RECIBE (los constructos, 30/09): se miran ANTES de que este golpe las cambie (el agua que
	# ablanda al golem no se cobra a si misma el x1,3).
	var mult_pasiva := defender.mult_pasiva_recibido()
	var mult_imbue := 1.0
	var dmg_imbue := 0.0   # la PORCION elemental, aparte: para poder ENSEÑARLA en el log
	# El PRISMATICO sortea su elemento en cada golpe (lo que se enseña despues lee el que ha salido).
	if attacker.imbue_prisma:
		attacker.rodar_prisma()
	# LA PORCION IMBUIDA ES MAGICA (08/10/2026, fase 4): sale del golpe CRUDO (antes de la defensa fisica) y va contra
	# la DEFENSA MAGICA y la reduccion magica del que la recibe. Comparte con el golpe la variacion, el critico y los
	# slayer; la guardia no la para (como lo magico de los enemigos). Asi rinde contra los acorazados (golem, coloso) y
	# poco contra quien tiene mucha Voluntad. Antes era un % del golpe YA mitigado: la armadura fisica la frenaba.
	var bruto_imbue := 0.0   # la misma porcion sin mitigar, para 'dmg_sin_mitigar'
	if attacker.imbue_pct > 0.0 and attacker.imbue_elemento != Elementos.Elemento.NINGUNO:
		mult_imbue = Elementos.mult_recibido(attacker.imbue_elemento, defender)
		var raw_imbue: float = atk_crudo * attacker.imbue_pct
		var f_comun: float = variacion * ((CRIT_MULT + attacker.crit_dmg) if is_crit else 1.0) \
			* attacker.mult_vs(defender.familia) * defender.mult_from(attacker.familia) * mult_imbue \
			* (1.0 + float(attacker.runa_dano_elem.get(attacker.imbue_elemento, 0.0)))   # runas: daño de ese elemento
		dmg_imbue = damage(raw_imbue, defender.mdef_value()) \
			* (1.0 - clampf(defender.armor_reduction_magica, 0.0, ARMOR_REDUCTION_MAX)) * f_comun * defender.resiste_magia
		bruto_imbue = raw_imbue * f_comun
		dmg += dmg_imbue
		defender.recibe_elemento(attacker.imbue_elemento)
	# El golpe entero de un elemento (o la porcion imbuida, arriba) le corta la regeneracion a quien la tenga.
	defender.recibe_elemento(attacker.elemento_ataque)

	# 4.5) DAÑO QUE RECIBE el defensor por sus estados: Marca (se la ha puesto alguien para que
	# TODO el grupo le pegue mas) y Guardia de carne (el doble de vida a cambio del doble de daño).
	# Va al FINAL, sobre el daño ya mitigado, para que multiplique lo que de verdad le entra.
	var mult_final: float = defender.status_dmg_taken_mult() * mult_pasiva
	# Y lo que pega DE MAS el atacante por sus estados (plato de Fuerza). Espejo del de arriba: uno
	# es "cuanto te entra", el otro "cuanto sacas", y por eso son dos claves y no una.
	mult_final *= attacker.status_dmg_dealt_mult()
	# FRAGIL (06/10, la obsidiana): un arma CONTUNDENTE le hace mas daño (corta mucho pero se rompe).
	if attacker.dano_tipo == 1:
		mult_final *= defender.fragil_contundente
	# RUNAS (08/10): contra jefes y mutantes, y por las cargas de veneno (set Miasma).
	mult_final *= attacker.runa_mult_contra(defender)
	dmg *= mult_final
	var sin_runa: float = dmg
	# DAÑO FINAL de las runas: un % de lo que ya le haces, ENCIMA y sin mitigar (daño verdadero).
	dmg *= 1.0 + attacker.runa_final_fis
	_runa_crit_ciego(attacker, defender, is_crit)
	# (23/11) EL ARBOL DEL BASICO, del lado del que recibe: FIRMEZA (espada larga) le quita al proximo golpe y se gasta;
	# y que le han golpeado (SANGRE FRIA del arco lo mira).
	if defender.fac_firmeza > 0.0:
		dmg *= 1.0 - defender.fac_firmeza
		defender.fac_firmeza = 0.0
	defender.fac_golpeado = true

	# 5) Aturdir/retrasar (solo armas CONTUNDENTES).
	var aturde := aturde_p > 0.0 and randf() < aturde_p
	if defender.alma > 0.0:   # (14/12) la barra de almas: que parte es de luz, y si el arma es contundente
		_TAlma.apuntar(defender, 1.0 if attacker.elemento_ataque == Elementos.Elemento.LUZ else (dmg_imbue * mult_final / maxf(0.0001, sin_runa) \
			if attacker.imbue_elemento == Elementos.Elemento.LUZ else 0.0), attacker.dano_tipo == 1)

	return {"damage": maxf(0.1, dmg), "evaded": false, "crit": is_crit, "aturde": aturde,
		"evade_p": evade_p, "crit_p": crit_p, "aturde_p": aturde_p,
		"mult_elem": mult_elem, "mult_imbue": mult_imbue, "dmg_imbue": dmg_imbue,
		"parte_imbue": dmg_imbue * mult_final / maxf(0.0001, sin_runa),   # (13/12) que parte del golpe es del elemento (su numero aparte)
		# El mismo golpe SIN defensa, armadura ni bloqueo (ver 'mitig' arriba). Solo lo mira la
		# excelia de Resistencia; el daño que se aplica sigue siendo 'damage'. La porcion imbuida va
		# aparte: su mitigacion es la magica, no 'mitig'.
		"dmg_sin_mitigar": maxf(0.1, (dmg - dmg_imbue * mult_final) / maxf(0.0001, mitig)
			+ bruto_imbue * mult_final)}


# SET CIELO NOCTURNO (runas, 08/10): tus criticos pueden dejar CEGUERA (con la resistencia del que la recibe).
static func _runa_crit_ciego(attacker: Combatant, defender: Combatant, is_crit: bool) -> void:
	if not is_crit or attacker.runa_crit_ciego <= 0.0 or not defender.is_alive():
		return
	var p: float = StatusEffects.prob_final(attacker.runa_crit_ciego, attacker, defender, StatusEffects.Id.CEGUERA)
	if randf() < p:
		defender.apply_status(StatusEffects.Id.CEGUERA)
		print("[runas] %s deja ciego a %s con el critico" % [attacker.nombre, defender.nombre])


# GOLPE MAGICO DE UN ENEMIGO (08/10/2026, fase 3): las habilidades AbilityData.es_magico. Es resolve_attack con
# tres cambios y nada mas, para que todo lo demas (esquiva, critico, elementos, pasivas, estados) siga igual:
#   - el ataque sale de su MAGIA (Combatant.atk_magico) y no de su Fuerza;
#   - contra tu DEFENSA MAGICA (mdef_value: Voluntad + armadura) y la reduccion MAGICA de la armadura;
#   - DEFENDIENDO (17/11, para que los tanques sirvan contra magia): suma la Defensa MAGICA del escudo (defend_mdef), una
#     PARTE del bloqueo (defend_bloqueo_magia, segun el tamaño del escudo) y los criticos a la mitad, como lo fisico.
#     Antes la guardia no paraba nada.
# Tampoco lleva penetracion (es del arma) ni imbuicion (los enemigos no imbuyen). Devuelve lo mismo que resolve_attack.
static func resolve_magico_enemigo(attacker: Combatant, defender: Combatant, puede_esquivar: bool = true,
		defending: bool = false) -> Dictionary:
	var atk_dex := attacker.hab("destreza")
	var def_agi := defender.hab("agilidad")
	# (23/11) CERROJO tambien contra la magia: cubierto = como si defendiera (con su parte del bloqueo contra la magia).
	var cubierto: float = defender.fac_cubierto
	if cubierto > 0.0:
		defending = true
	var evasion_extra := defender.evasion_bonus + defender.status_evade_flat() + defender.luna_esquiva()   # (20/11) + la luna nueva del set Noche de luna
	evasion_extra += float(esquiva_extra_campo.call(defender)) if esquiva_extra_campo.is_valid() else 0.0   # (11/12) Cobijo de la luna
	var evade_cap := EVADE_MAX_BUFF if evasion_extra > 0.0 else EVADE_MAX
	var acierto := attacker.precision + attacker.status_precision_flat()
	var evade_p := clampf(evade_chance(def_agi, atk_dex) - defender.evasion_penal - acierto + evasion_extra, 0.0, evade_cap)
	var crit_p := clampf(crit_chance(atk_dex, def_agi) + attacker.crit_bonus + attacker.crit_flat
		+ attacker.status_crit_flat() - defender.crit_resist, 0.0, 1.0)
	if defending:
		crit_p *= DEFEND_CRIT_MULT   # como lo fisico: el critico a la mitad, no anulado
	if puede_esquivar and randf() < evade_p:
		return {"damage": 0.0, "evaded": true, "crit": false, "aturde": false,
			"evade_p": evade_p, "crit_p": crit_p, "aturde_p": 0.0, "magico": true}
	if puede_esquivar:
		for capa in capas_validas(defender):
			if randf() < float(capa):
				return {"damage": 0.0, "evaded": true, "crit": false, "aturde": false, "capa": true,
					"evade_p": evade_p, "crit_p": crit_p, "aturde_p": 0.0, "magico": true}
	var mdef := defender.mdef_value() + (defender.defend_mdef if defending else 0.0)
	var dmg := damage(attacker.atk_magico(), mdef)
	var mitig := factor_defensa(mdef)
	dmg *= randf_range(1.0 - DAMAGE_VARIANCE, 1.0 + DAMAGE_VARIANCE)
	var is_crit := false
	if crit_p > 0.0 and randf() < crit_p:
		is_crit = true
		dmg *= CRIT_MULT + attacker.crit_dmg
	var f_armadura := 1.0 - clampf(defender.armor_reduction_magica, 0.0, ARMOR_REDUCTION_MAX)
	dmg *= f_armadura
	mitig *= f_armadura
	# RESISTE MAGIA (30/10, la rata drusa): va con lo mitigado, como la armadura magica.
	dmg *= defender.resiste_magia
	mitig *= defender.resiste_magia
	dmg *= attacker.mult_vs(defender.familia)
	dmg *= defender.mult_from(attacker.familia)
	# EL BLOQUEO, UNA PARTE contra la magia (17/11, su decision): defender a un mago sirve, pero menos que a un guerrero,
	# y la torre (la que mas bloquea) es la que menos para la magia (Combatant.defend_bloqueo_magia).
	if defending:
		var f_bloqueo := clampf(1.0 - capa(defender.defend_block, cubierto) * defender.defend_bloqueo_magia, DEFEND_TAKEN_MIN, DEFEND_TAKEN_MAX)
		dmg *= f_bloqueo
		mitig *= f_bloqueo
	var f_fac_m: float = defender.fac_capas_golpe(defending)   # (30/11) facultades de Defender, tambien contra la magia
	if f_fac_m < 1.0:
		f_fac_m = maxf(f_fac_m, DEFEND_TAKEN_MIN)
		dmg *= f_fac_m
		mitig *= f_fac_m
	var mult_elem := Elementos.mult_recibido(attacker.elemento_ataque, defender)
	dmg *= mult_elem
	var mult_pasiva := defender.mult_pasiva_recibido()
	defender.recibe_elemento(attacker.elemento_ataque)
	dmg *= defender.status_dmg_taken_mult() * mult_pasiva
	dmg *= attacker.status_dmg_dealt_mult()
	# (23/11) FIRMEZA tambien contra la magia, y que le han golpeado (Sangre fria).
	if defender.fac_firmeza > 0.0:
		dmg *= 1.0 - defender.fac_firmeza
		defender.fac_firmeza = 0.0
	defender.fac_golpeado = true
	return {"damage": maxf(0.1, dmg), "evaded": false, "crit": is_crit, "aturde": false,
		"evade_p": evade_p, "crit_p": crit_p, "aturde_p": 0.0,
		"mult_elem": mult_elem, "mult_imbue": 1.0, "dmg_imbue": 0.0, "magico": true,
		"dmg_sin_mitigar": maxf(0.1, dmg / maxf(0.0001, mitig))}


# ============================================================
#  MAGIA (KAN-56): hechizos por encantamientos
#  El "acierto" del hechizo NO es RNG: depende de recitar bien las frases (test
#  en combat.gd). Aqui solo va el DAÑO. Sigue SIN esquiva —recitado bien, el hechizo
#  entra— pero desde el 29/07 SI hay critico (ver resolve_spell).
# ------------------------------------------------------------
# Backfire: lo que te haces a TI MISMO al fallar una frase, como FRACCION DE TU VIDA MAXIMA por cada
# frase que llevabas cantada. PROVISIONAL -> Excel.
#
# Antes era una fraccion del dano_base del hechizo, y eso se quedaba en nada segun crecias: el
# dano_base de un conjuro es un numero fijo del .tres, asi que a los 500 de vida fallar costaba un
# arañazo y el examen dejaba de dar miedo. Atado a TU vida, un fallo duele lo mismo el primer dia que
# el ultimo.
const BACKFIRE_PCT := 0.08


# Daño de un hechizo: dano_base × magia_factor(Magia) × magic_amp (arma), mitigado
# por la "defensa magica" del objetivo (su Magia via magic_value). ±variacion.
#
# MULTI-GOLPE: un hechizo de N golpes llama a esto N veces con dano_frac = 1/N y el
# elemento de CADA golpe (elem_override). Repartir el daño NO cambia el total mitigado
# (damage() es lineal en el ataque); lo que cambia es que cada golpe pasa por la tabla de
# tipos con su elemento y ve el estado del defensor TAL COMO ESTA en ese instante: si un
# golpe anterior lo mojo, este rayo ya cobra el ×1.5.
# LO QUE CURA un hechizo de CURACION. Es la primera mitad EXACTA de resolve_spell —el mismo raw por
# el mismo magia_factor, magic_amp y SPELL_DAMAGE_MULT— y ahi se para: no hay defensa que restar,
# porque a un aliado no se le mitiga la cura.
#
# Va aqui al lado y no en combat.gd para que la magia de curar escale IGUAL que la de pegar. Si la
# cuenta viviera en la pantalla, el dia que se toque el escalado de la magia se moveria el daño y la
# cura se quedaria como estaba, sin que nadie se entere.
#
# El multiplicador de "cuanta cura RECIBES" no se aplica aqui: eso es del que la recibe y vive en
# Combatant.heal (status_heal_recv_mult), que es el paso unico de toda la cura del juego.
#
# PERO LA MAGIA Y EL BASTON PESAN LA MITAD (decision del usuario, 21/09/2026). Con el escalado entero
# de la magia de pegar, un Vendaje con bastón común y Magia 800 curaba 103 con 199 de vida maxima: el
# daño lo frena la defensa magica del bicho, y la cura no tiene nada que la frene. Por eso aqui la
# Magia se mira al 50 % (como si tuvieras la mitad) y del bastón cuenta la mitad de lo que SUMA.
const CURA_MAGIA_PESO := 0.5
const CURA_BASTON_PESO := 0.5
const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")

static func resolve_heal(attacker: Combatant, spell: SpellData, frac: float = 1.0) -> float:
	var raw: float = spell.dano_base * frac
	# (22/11) LAS CURAS SE QUEDAN COMO ESTABAN (su tabla del 21/09): el baston con su curva vieja (amp_cura_corr) y lo
	# guardado multiplicando, como antes de magia_suma. El cambio del 22/11 era para el DAÑO.
	var baston: float = 1.0 + (attacker.magic_amp * attacker.amp_cura_corr - 1.0) * CURA_BASTON_PESO
	# (06/12) SUAVIZADA (formula_cura.gd): subia ~x10 por nivel y la vida ~x3.
	return raw * _TFormulaCura.suavizar(magia_factor(attacker.hab("magia") * CURA_MAGIA_PESO) * baston \
		* attacker.magia_base_factor * SPELL_DAMAGE_MULT) * attacker.status_spell_dmg_mult()


static func resolve_spell(attacker: Combatant, defender: Combatant, spell: SpellData,
		elem_override: int = -1, dano_frac: float = 1.0) -> Dictionary:
	var elem: int = elem_override if elem_override >= 0 else spell.elemento
	var raw := spell.dano_base * dano_frac
	var magic_atk := raw * magia_factor(attacker.hab("magia")) * amp_con_guardado(attacker.magic_amp, attacker.magia_base_factor) \
		* SPELL_DAMAGE_MULT * magia_dano_mult * attacker.status_spell_dmg_mult()
	# Defensa MAGICA del objetivo, espejo exacto de la fisica: una BASE propia del bicho +
	# lo que aporte su Magia. Antes se pasaba 0.0 a pelo, y como ademas ningun enemigo tenia
	# Magia, la defensa magica era CERO: los hechizos entraban a raw limpio mientras los
	# golpes fisicos si se mitigaban. Por eso la magia parecia rota (lo estaba).
	var magic_def := defender.mdef_value()
	var dmg := damage(magic_atk, magic_def)
	# Y el % de la armadura CONTRA LA MAGIA (08/10/2026), con el mismo techo que el fisico.
	dmg *= 1.0 - clampf(defender.armor_reduction_magica, 0.0, ARMOR_REDUCTION_MAX)
	# RESISTE MAGIA (30/10, la rata drusa: los cristales la desvian).
	dmg *= defender.resiste_magia
	dmg *= randf_range(1.0 - DAMAGE_VARIANCE, 1.0 + DAMAGE_VARIANCE)
	# CRITICO MAGICO. Mismo CONTEST que el fisico (tu Destreza contra la Agilidad del que lo recibe):
	# el critico es "encontrar el hueco", y eso no cambia porque lo que lances sea una bola de fuego.
	# Tener un solo sistema tambien evita que la resistencia a criticos de la armadura pesada dejara
	# de valer contra magos por la puerta de atras.
	#
	# Lo que SI es propio de la magia son los DOS bonus del atacante: crit_magico y crit_dmg_magico
	# salen de la mejora de Precision del BASTON y/o la VARITA (loadout_mods), no de las manos. Un
	# guerrero que lance un hechizo critea con lo que le de su Destreza y nada mas, que es lo justo.
	#
	# Y sigue SIN esquiva: si has recitado bien, el hechizo entra.
	var crit_p := clampf(crit_chance(attacker.hab("destreza"), defender.hab("agilidad"))
		+ attacker.crit_magico + attacker.status_crit_flat() - defender.crit_resist, 0.0, 1.0)
	var is_crit := crit_p > 0.0 and randf() < crit_p
	if is_crit:
		dmg *= CRIT_MULT + attacker.crit_dmg_magico
	# Multiplicador ELEMENTAL segun la resistencia/debilidad del objetivo (KAN-58).
	var mult_elem := Elementos.mult_recibido(elem, defender)
	dmg *= mult_elem
	# Las pasivas del que recibe (el golem blando, la gargola posada), antes de que este hechizo las cambie.
	dmg *= defender.mult_pasiva_recibido()
	# RUNAS (08/10): daño de ese elemento, contra jefes/mutantes y por cargas de veneno, y el daño final magico.
	dmg *= (1.0 + float(attacker.runa_dano_elem.get(elem, 0.0))) * attacker.runa_mult_contra(defender) \
		* (1.0 + attacker.runa_final_mag) * attacker.mult_luna_magia_runa()
	_runa_crit_ciego(attacker, defender, is_crit)
	# La luz le corta la regeneracion a la aberracion; el agua ablanda al golem (Combatant.recibe_elemento).
	defender.recibe_elemento(elem)
	_TAlma.elem(defender, elem)   # (14/12) la barra de almas
	return {"damage": maxf(0.1, dmg), "mult_elem": mult_elem, "elemento": elem,
		"crit": is_crit, "crit_p": crit_p}


# Backfire: daño que te haces al fallar una frase. Ignora defensa (es un descontrol interno) y
# PUEDE MATARTE: quien lo llama decide si te tumba, aqui solo sale el numero.
#
#   daño = BACKFIRE_PCT × vida_maxima × (frase que has fallado, contando desde 1)
#
# O sea: fallar la 1ª frase cuesta el 8% de tu vida; la 4ª, el 32%. Los conjuros LARGOS duelen mas
# sin que el numero de frases entre en la formula — para llegar a fallar la 4ª hay que estar
# cantando uno de cuatro. Eso es justo lo que se buscaba: el conjuro gordo expone mas, y casi
# terminarlo y fallar es lo que mas escuece.
#
# El hechizo ya no pinta nada (antes iba por su dano_base y se quedaba en un arañazo segun crecias).
# Se le sigue pasando para el log y por si algun dia una escuela quiere su propio riesgo.
static func backfire_damage(_spell: SpellData, cast_index: int, _n_frases: int,
		vida_maxima: float) -> float:
	return maxf(1.0, BACKFIRE_PCT * maxf(1.0, vida_maxima) * float(cast_index + 1))
