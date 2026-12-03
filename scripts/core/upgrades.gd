# ============================================================
#  upgrades.gd
#  RAREZAS + MEJORAS del equipo (armas y armaduras). Centraliza (como StatsMath)
#  los enums, tablas y la MATH de las mejoras. Es estatico: game.gd le pasa el
#  tier_mult ya calculado para no depender del autoload.
#
#  Modelo (cerrado con el usuario):
#   - RAREZA: (1) % pasivo sobre la base (comun x1.00 ... obra maestra x1.15) y
#     (2) nº de MEJORAS que admite el item (comun 3 ... obra maestra 12).
#   - Cada MEJORA sube el numero base (raw de arma / DEF de armadura) un +0.3 FIJO
#     (x tier), elijas la categoria que elijas. ENCIMA, la categoria da un extra
#     DECRECIENTE (dim_sum). En un arma, por tanto, CADA mejora sube el daño raw.
#   - Categorias DISTINTAS por tipo, con GATING por clase de armadura. Durabilidad
#     (mantenimiento) y Resistencia a estados ya estan ACTIVAS. La Durabilidad no da un
#     stat de combate: sube el MAXIMO de durabilidad del item (ver Game.desgaste.max_durabilidad).
# ============================================================

extends RefCounted
class_name Upgrades

# PRISTINO va el ULTIMO y es el techo. Aqui el orden del enum SI es el de calidad (a diferencia
# de MaterialItem.Calidad), asi que basta con añadirlo al final: los indices ya guardados en las
# partidas y los .tres no se mueven.
enum Rareza { COMUN, POCO_COMUN, RARO, EPICO, LEGENDARIO, MITICO, OBRA_MAESTRA, PRISTINO }

# COMUN = 1.00 (regresion exacta: rareza comun + 0 mejoras = como antes). La obra maestra a
# 1.55 se NOTA: antes iba a 1.15 (un +15% de risa) y ademas solo tocaba el raw/DEF. Ahora la
# rareza multiplica TODAS las stats de combate (crit, evasion, aturdir, bloqueo, el bonus de
# rapidez) y ademas hace que cada mejora rinda mas (sube los topes). Lo unico que NO toca es el
# motion_value del arma (su equilibrio) ni la reduccion/velocidad de tipo de la armadura.
#
# El PRISTINO se sale de la escala a proposito (x1.75 y 15 huecos, contra x1.55 y 12): es el
# techo del OFICIO, no del botin. No se puede sacar con material recolectado por bueno que sea
# (ver Forge.PESOS_*): hay que forjar con lingotes PUROS, que solo salen de fundir con la
# Metalurgia alta. Es la punta de una cadena entera de oficio, y por eso se nota.
const RAREZA_MULT := [1.00, 1.08, 1.16, 1.25, 1.35, 1.45, 1.55, 1.75]
const RAREZA_SLOTS := [3, 4, 5, 6, 8, 10, 12, 15]
const RAREZA_NOMBRE := ["Común", "Poco común", "Raro", "Épico", "Legendario", "Mítico", "Obra maestra", "Prístino"]

# COLOR de cada rareza, alineado 1:1 con RAREZA_NOMBRE. Tiñe el texto de rareza en los menus y
# alimenta los destellos de la ficha del objeto (ver Particulas.destellos).
#
# Los cinco primeros son la escala de siempre (gris/verde/azul/morado/amarillo). Arriba de ahi
# hacen falta tres tonos mas que se sigan leyendo como "por encima": naranja y rojo para el mitico
# y la obra maestra, y el PRISTINO en blanco-cian.
#
# El pristino no lleva otro tono saturado a proposito: seria "un rojo distinto" y no se leeria
# como el techo. En blanco-cian se lee como fuera de la escala, y ademas ya tiene tratamiento
# propio -- el barrido especular de shaders/metal.gdshader es blanco, asi que el color del texto
# y el brillo de la pieza dicen lo mismo.
const RAREZA_COLOR := [
	Color(0.70, 0.72, 0.76),   # Comun         gris
	Color(0.55, 0.85, 0.55),   # Poco comun    verde
	Color(0.40, 0.65, 1.00),   # Raro          azul
	Color(0.70, 0.45, 0.95),   # Epico         morado
	Color(0.98, 0.85, 0.30),   # Legendario    amarillo
	Color(1.00, 0.55, 0.15),   # Mitico        naranja
	Color(0.95, 0.30, 0.28),   # Obra maestra  rojo
	Color(0.85, 1.00, 1.00),   # Pristino      blanco-cian
]

# Lo que sube el numero PRIMARIO (raw del arma / DEF de la armadura) por CADA mejora. Es un
# PORCENTAJE de la base del PROPIO objeto, no un flat.
#
# Antes era un +0.3 plano, y ahi habia un bug de escala gordo: el ataque de un arma es 3.0
# (asi que +0.3 = +10%, razonable) pero la defensa de un peto de cuero es 0.5x0.5 = 0.25 (asi
# que +0.3 = +120%: dos mejoras TRIPLICABAN la pieza). Y ademas la misma mejora valia cuatro
# veces menos en placas (base 1.1) que en cuero. Con un %, cada pieza sube en SU escala y las
# dos ramas quedan coherentes. En las armas el resultado es identico al de antes: 0.3 sobre
# 3.0 ya era justo el 10%.
const UPGRADE_PCT := 0.10   # +10% de la base por CADA mejora
const DECAY := 0.8          # rendimientos decrecientes de las categorias

# --- Claves de categoria (en el dict de mejoras {categoria: nº}) ---
# Armas:
const AGUDEZA := "agudeza"
const PRECISION := "precision"
const PESO := "peso"
const RAPIDEZ := "rapidez"
# EFICACIA: lo contrario de la Resistencia de la armadura. Empuja TODOS los estados que metes --
# venenos, sangrados, aturdimientos, debuffs-- contra la resistencia del de enfrente. Va en el arma
# porque es el eje ofensivo del sistema de estados, y vale igual para melee y para magica.
const EFICACIA := "eficacia"
# Armas MAGICAS (baston/varita, KAN-95):
const POTENCIA := "potencia"            # +daño magico directo (magic_amp), como Agudeza
const EFICIENCIA := "eficiencia"        # -% coste de maná
const CELERIDAD := "celeridad"          # +velocidad de casteo
const REGENERACION := "regeneracion"    # +% sobre el regen de maná del arma
# Armaduras:
const DUREZA := "dureza"
const EVASION := "evasion"
const RESIST_CRIT := "resist_crit"
const RESISTENCIA := "resistencia"    # -prob. de estados alterados (KAN-58, activa)
# Escudos:
const REFUERZO := "refuerzo"          # +bloqueo del escudo (la unica via para subirlo)
# Generica (arma y armadura):
const DURABILIDAD := "durabilidad"    # ACTIVA: sube el maximo de durabilidad (mantenimiento)
# FAROLILLO (la primera herramienta mejorable). Es la UNICA categoria de su pieza y por eso el
# farolillo se mejora "a secas": no hay nada que elegir, cada punto sube la potencia de luz. Se
# implementa como categoria (y no como un contador aparte) para heredar tal cual todo el aparato
# que ya existe -- el tope por rareza, el coste en nucleos, deshacer y reparar.
const LUMINOSIDAD := "luminosidad"

# Nombres legibles para la UI.
const CAT_NOMBRE := {
	"agudeza": "Agudeza", "precision": "Precisión", "peso": "Peso", "rapidez": "Rapidez",
	"potencia": "Potencia", "eficiencia": "Eficiencia", "celeridad": "Celeridad", "regeneracion": "Regeneración",
	"dureza": "Dureza", "evasion": "Evasión", "resist_crit": "Resistencia a críticos",
	"resistencia": "Resistencia a estados", "eficacia": "Eficacia",
	"durabilidad": "Durabilidad",
	"refuerzo": "Refuerzo (bloqueo)",
	"luminosidad": "Luminosidad",
}

# --- Steps de cada categoria (extra DECRECIENTE por punto) ---
const AGUDEZA_STEP := 0.05        # +raw, en % de la base del arma (decreciente)
const PRECISION_CRIT_STEP := 0.02 # +prob. critico
const PRECISION_HIT_STEP := 0.02  # +acierto (baja evasion rival)
# DAÑO critico (KAN-52). Se SUMA al multiplicador base (StatsMath.CRIT_MULT ×1.25) y lo escala la
# RAREZA, como todo lo que hace mejor a un arma. De momento la base es IGUAL para todas: lo que
# diferencia a un arma es su PROBABILIDAD de critico (crit_bonus), no lo fuerte que pega al
# critear; el daño critico lo pones TU con rareza + mejoras de Precision. Asi Precision deja de
# ser "la mejora del %" y pasa a ser la mejora de critico ENTERA (prob + acierto + daño).
const CRIT_DMG_BASE := 0.25          # todas las armas parten de ×1.50 de critico (comun, sin mejoras)
const PRECISION_CRITDMG_STEP := 0.06 # +daño critico por punto de Precision (decreciente)
const PESO_STEP := 0.03           # +aturdir/stun (solo contundentes)
const RAPIDEZ_STEP := 0.03        # +velocidad arma
const RAPIDEZ_CAP := 0.08         # tope del bonus de rapidez
# La Rapidez suma velocidad PLANA, no un porcentaje: un +8% le rinde MAS a un arma lenta que a una
# rapida. Con un porcentaje pasaba lo contrario de lo que parece: el mismo +8% le daba +0.108 de
# velocidad a una daga (1.35) y solo +0.054 a un martillo (0.68), o sea que la mejora de velocidad
# aceleraba el doble justo al arma que ya era el doble de rapida. Aliñar un martillo tiene que ser
# lo que lo saque de lento, no un redondeo.
#
# Se hace escalando el bonus por REF/velocidad_del_arma, con lo que el arma acaba en
#   vel × (1 + r × REF/vel) = vel + r × REF
# es decir, los mismos PUNTOS de velocidad para todas. En % eso es +11.8% al martillo y +5.9% a la
# daga, que es exactamente el reparto que se quiere.
const RAPIDEZ_VEL_REF := 1.0      # velocidad de referencia (la espada larga / la maza: el arma "normal")
const RAPIDEZ_ESCALA_MIN := 0.6   # topes por si algun dia entra un arma exageradamente lenta o rapida
const RAPIDEZ_ESCALA_MAX := 1.8
const DUREZA_STEP := 0.05         # +DEF, en % de la base de la pieza (decreciente)
const EVASION_STEP := 0.02        # +esquiva (ligeras/medias)
# TOPE DE ESQUIVA, POR CLASE DE ARMADURA. Era UNO SOLO para todas, y ahi estaba el problema: la
# ligera (cuero) y la media (hierro) pueden mejorar Evasion las dos, asi que las dos llegaban al
# MISMO 30% -- y el hierro encima tiene un 60% mas de defensa. Medido contra el Acechador del piso
# 12, el cuero comia 19.7 de daño por turno y el hierro 14.8: la ligera estaba estrictamente
# DOMINADA y no habia ninguna razon para llevarla.
#
# Con un tope por clase, la esquiva vuelve a ser la identidad de la ligera: el cuero llega al 30% y
# el hierro se queda en la mitad. Indices = ArmorData.tipo (0 cuero, 1 hierro, 2 hierro completo,
# 3 placas); las dos pesadas no tienen Evasion (su eje es Resist. criticos), por eso van a 0.
const EVASION_CAP_TIPO := [0.20, 0.10, 0.0, 0.0, 0.20]   # la TELA (4), como el cuero
# Respaldo para quien pregunte el tope "en general" (la ficha de una pieza suelta).
const EVASION_CAP := 0.20


# El tope de esquiva de una CLASE de armadura (ArmorData.tipo). Fuera de rango -> 0.
static func cap_evasion_tipo(tipo: int) -> float:
	if tipo < 0 or tipo >= EVASION_CAP_TIPO.size():
		return 0.0
	return float(EVASION_CAP_TIPO[tipo])
const RESIST_CRIT_STEP := 0.02    # -crit rival (pesadas)
const RESIST_CRIT_CAP := 0.25     # tope de resistencia a criticos
const RESISTENCIA_STEP := 0.03    # -prob. de estados: la mejora dedicada en un ESCUDO (KAN-58)

# ============================================================
#  RESISTENCIA A ESTADOS DE LA ARMADURA
# ============================================================
# La armadura aporta resistencia SIEMPRE, con o sin la mejora dedicada. Antes no: `resist_estados`
# salia solo de la categoria Resistencia, asi que una armadura T2 epica a +9 completa daba
# exactamente lo mismo que ir DESNUDO (medido: los dos al 15%, que era el suelo de la carne). Un
# equipo entero no puede valer cero en un eje del juego, y menos uno que se compra con el tier.
#
# Tres sumandos, y los tres se PONDERAN POR COBERTURA de slot en Game.ficha.armor_mods (igual que la
# reduccion de daño). Eso es lo que hace que la armadura COMPLETA valga mas que dos piezas sueltas,
# que es justo lo que no pasaba: sin ponderar, un guantelete con la mejora rendia como un peto.
#
#  1) Por LLEVARLA PUESTA. Cubrirte protege de que te prenda un veneno aunque la pieza sea comun.
#  2) Por RAREZA. Espejo de la eficacia del arma (EFICACIA_BASE_RAREZA), a la mitad de ritmo: la
#     armadura tiene cinco piezas donde el arma tiene una, asi que sube por mas sitios.
#  3) Por cada +N, por lo mismo.
#  4) Por TIER. Es el sumando gordo, y hace falta que lo sea: la eficacia de los bichos crece con
#     la profundidad (EnemyData.EFICACIA_POR_PISO), asi que sin el, bajar al piso 12 con armadura
#     T2 te dejaba PEOR contra los estados que estar en el 6 con T1 -- medido antes de meterlo. El
#     tier es lo unico que puede compensar eso, porque la rareza y el +N los tienes igual arriba
#     que abajo. Un tier pesa como tres escalones de rareza, en linea con lo que pesa en todo lo
#     demas (TIER_GROWTH).
const RESIST_BASE_COBERTURA := 0.10    # armadura completa, comun, sin mejorar
const RESIST_BASE_RAREZA := 0.04       # por escalon de rareza (comun 0 ... pristino 7 -> +0.28)
const RESIST_BASE_POR_MEJORA := 0.006  # por cada +N
const RESIST_BASE_TIER := 0.12         # por cada tier POR ENCIMA del 1

# La mejora DEDICADA en una pieza de armadura. Tiene step propio (y no el 0.03 del escudo) porque
# ahora se pondera por cobertura: antes se sumaban las cinco piezas ENTERAS, o sea que 3 puntos en
# cada pieza daban 5 x 8.5% = 42.5% de golpe -- un acantilado que hacia que el resto del eje diera
# igual. Con la cobertura eso pasa a valer un quinto, y el step se sube para compensar: en el hito
# de referencia (piso 6, completa +6 con 3 puntos) el total queda donde estaba calibrado.
const RESISTENCIA_STEP_ARMADURA := 0.10


# Lo que una PIEZA de armadura aporta de resistencia a estados SI CUBRIERA EL CUERPO ENTERO. Quien
# la llama la pondera por la cobertura de su slot (Game.ficha.armor_mods, y la ficha en
# MenuScaffold.filas_armadura): aqui no se puede hacer porque una pieza no sabe cuanto tapa.
static func resist_de_armadura(rareza: int, mejoras: Dictionary, tier: int = 1) -> float:
	var base: float = RESIST_BASE_COBERTURA + RESIST_BASE_RAREZA * float(maxi(rareza, 0)) \
		+ RESIST_BASE_POR_MEJORA * float(mejoras_combate(mejoras)) \
		+ RESIST_BASE_TIER * float(maxi(tier - 1, 0))
	return base + dim_sum(RESISTENCIA_STEP_ARMADURA, _count(mejoras, RESISTENCIA)) * rareza_mult(rareza)
# ============================================================
#  EFICACIA: el espejo de la Resistencia, en el ARMA
# ============================================================
# La armadura te DEFIENDE de los estados; el arma te ayuda a METERLOS. Va por dos vias, y las dos
# a proposito:
#
#  1) DE BASE, con la rareza y el nivel de mejora. Sin tener que elegir nada: un arma epica a +9
#     mete estados mejor que una comun a +0, igual que pega mas fuerte. Es lo que hace que el arma
#     que te acabas de forjar SE NOTE tambien en esto.
#  2) Una mejora DEDICADA (EFICACIA) para quien quiera especializarse. Rinde bastante mas que la
#     base, y compite por los mismos huecos que Agudeza o Precision.
#
# No lleva tope, igual que la Resistencia: son los dos lados de la misma balanza y el que uno crezca
# sin techo mientras el otro lo tiene es exactamente como se rompe (ver StatusEffects.prob_final).
const EFICACIA_BASE_POR_MEJORA := 0.012   # por cada +N del arma, sin elegir nada
const EFICACIA_BASE_RAREZA := 0.10        # por escalon de rareza (comun 0, epica 3 -> +0.30)
const EFICACIA_STEP := 0.05               # la mejora DEDICADA, decreciente como las demas


# La eficacia que da un arma por su rareza y su nivel de mejora, sin contar la mejora dedicada.
# Suelta porque la piden weapon_mods y magic_mods, y son la misma cuenta.
static func eficacia_de_arma(rareza: int, mejoras: Dictionary) -> float:
	var base: float = EFICACIA_BASE_RAREZA * float(maxi(rareza, 0)) \
		+ EFICACIA_BASE_POR_MEJORA * float(mejoras_combate(mejoras))
	return base + dim_sum(EFICACIA_STEP, _count(mejoras, EFICACIA)) * rareza_mult(rareza)
# Tope de resistencia a estados. Era 0.50 y se sube al 100%: el techo artificial dejaba la mejora
# Resistencia muerta en cuanto juntabas armadura mejorada + escudo, y a partir de ahi subirla no
# hacia nada. Quien la deja de mandar es el RESISTENCIA_STEP (0.03 por punto, decreciente), que ya
# hace inalcanzable el 100% en la practica. Un 1.0 literal seria inmunidad, y para eso ya esta
# Combatant.es_inmune(), que es la via explicita y deliberada.
const RESISTENCIA_CAP := 1.0
# ESCUDOS. El Refuerzo es la unica via para subir el bloqueo (ni el tier ni la rareza lo tocan:
# ver shield_mods). No tiene tope propio: el dim_sum asintota en STEP/(1-DECAY) = +0.25, por el REFUERZO_MULT de su
# tamaño (30/11: x0,6/x1/x1,4 = +15/+25/+35), asi que la capa del escudo va de 0.25/0.30/0.35 a 0.40/0.55/0.70. Con la
# capa de Defender (0.20) eso son 52/64/76 % de bloqueo (StatsMath.capa).
const REFUERZO_STEP := 0.05       # +bloqueo por punto (decreciente, sin tope: lo capa la asintota)
# Armas MAGICAS (KAN-95). Todos PROVISIONALES -> Excel.
const MAGIC_AMP_FLAT := 0.02      # +magic_amp por CADA mejora (primario del arma magica)
const POTENCIA_STEP := 0.05       # +magic_amp de la categoria Potencia (extra, decreciente)
const POTENCIA_CAP := 0.25        # tope del bonus de Potencia
# TIER de las armas magicas: escala el magic_amp = tmult^POWER. Calibrado para que cada tier sea
# ×1.90 (2.2^0.8141), contra el ×2.20 CLAVADO de una melee (weapon_mods usa el tmult entero).
#
# Estaba en 0.14 = solo ×1.12 por tier, con el argumento de que "subir de tier en magia no debe
# valer tanto como en fisico" (el magic_amp multiplica un daño que ya compone con tu Magia). El
# argumento tenia sentido pero el numero mataba al mago: MEDIDO por turno (una Brasa tarda 2
# turnos en salir, un espadazo 1), con stat 500 y el mismo muñeco, un mago hacia el 42% del daño
# de un guerrero YA EN T3, que es el tier tope de hoy. Y a T20, el 0.0004%. Un ×1.12 contra un
# ×2.20 compone en contra en cada tier: (1.12/2.2)^19 ≈ 0.
#
# El ×1.90 y no el ×2.20 NO es un capricho: el mago escala por DOS sitios (su arma y las magias
# nuevas, que iran costando mas maná y pegando mas) y el guerrero solo por UNO (el arma). La regla
# es que entre los dos sumen lo que el guerrero saca de uno:
#
#     baston (×1.90/tier) × magias (×1.16/tier) = ×2.20   <- el ritmo del guerrero
#
# O sea que CADA generacion de magias tiene que pegar un ~16% mas que la anterior. Si pegan menos,
# el mago se hunde despacio; si pegan mas, se dispara. Es lo que hay que respetar al meter magias
# nuevas, y es la mitad del sistema que todavia no existe.
const MAGIC_TIER_POWER := 0.8141
const EFICIENCIA_STEP := 0.05     # -% coste de maná (dim_sum asintota a 0.25 -> hay que invertir MUCHO)
const EFICIENCIA_CAP := 0.25
# CELERIDAD (+velocidad de recitado) SIN TOPE y con rendimientos decrecientes SUAVES (decision del usuario del
# 15/09/2026): con el paso de 0.03, el DECAY comun de 0.8 y un tope del 10%, tres mejoras ya lo llenaban y el
# resto no servian. Ahora cada mejora da un poco menos que la anterior pero nunca se para (asintota 0.3125
# x rareza): comun 3 -> +6.9%, epico 6 -> +15%, pristino 15 -> +39%. Multiplica la velocidad BASE del arma,
# asi que respeta los recortes de recitado del baston y la varita.
const CELERIDAD_STEP := 0.025
const CELERIDAD_DECAY := 0.92
const REGENERACION_STEP := 0.08   # +% sobre el regen de maná del arma
const REGENERACION_CAP := 0.40
# TIER del REGEN de maná: curva PROPIA y mas empinada que la del daño magico (MAGIC_TIER_POWER
# 0.14). Calibrada para que CADA tier sea exactamente +38% (2.2^0.408 = 1.38): t2 ×1.38, t3
# ×1.90, t4 ×2.63... y asi para siempre.
#
# MULTIPLICATIVA y SIN TECHO a proposito. Se probo acotarla (que el bonus tendiera a un maximo)
# para que un T20 no se disparase, y era un error de bulto: el tier de este juego YA es
# multiplicativo (tier_mult = 2.2^(tier-1), o sea que un T20 lleva x2.2 millones), asi que el dia
# que existan T20 los hechizos costaran otra cosa y los depositos seran otros. Un techo fijo hoy
# seria basura entonces. El regen tiene que poder escalar con lo que escale el mundo.
#
# Lo que SI esta medido es que con esto el tope de HOY no se pasa: una magia corta pide 3.0 de
# maná/turno para encadenarse sin parar, y el mejor baston posible (T3 pristino con los 12 huecos
# en Regeneración) se queda en 2.83. Nadie castea gratis, o sea que la pocion siempre hace falta.
const REGEN_TIER_POWER := 0.408


# La rareza de COMBATE apenas mueve los numeros (x1.00 a x1.15): un arma legendaria lo es por
# sus huecos de mejora, no por su base. Pero la MOCHILA no tiene mejoras, asi que su rareza es
# lo UNICO que la diferencia -> necesita su propia tabla, y una que se note: de comun a obra
# maestra hay un +50% de carga (no el +15% de risa del combate).
const RAREZA_CAPACIDAD := [1.00, 1.07, 1.15, 1.23, 1.32, 1.41, 1.50, 1.65]

static func rareza_mult_capacidad(r: int) -> float:
	return RAREZA_CAPACIDAD[clampi(r, 0, RAREZA_CAPACIDAD.size() - 1)]


# ============================================================
#  HERRAMIENTAS DE RECOLECCION (pico / hoz / hacha)
#
#  Una herramienta NO sube tu stat y NO te da mas excelia: solo hace el minijuego menos hostil
#  (ver la cabecera de tool_data.gd, y Game.start_* que calcula el reto SIN ella a proposito).
#  Da dos cosas, y cada una sale de un eje distinto del objeto:
#
#    AFINIDAD   <- el TIER del metal.   Baja la DIFICULTAD del minijuego.
#    -N GOLPES  <- la RAREZA y la BANDA (sub-tier) del metal.
#
#  POR QUE LA AFINIDAD BAJA LA DIFICULTAD Y NO ENSANCHA LA VENTANA. Los campos viejos del .tres
#  (compas, ventana_bonus, filo) se SUMABAN al ancho ya calculado, y eso hacia lo contrario de lo
#  que interesa: como el ancho se estrecha con la exigencia del material, un +0.08 plano valia
#  +31% en madera comun y +95% en madera anillada. O sea que un hacha T1 ayudaba MAS en el
#  material T3 que en el suyo. Metiendola en el DENOMINADOR de la dificultad
#  (d = exigencia / (stat*0.5 + suelo + AFINIDAD)) el alivio decae solo segun sube el material:
#  el alivio decae solo segun sube el material. Sin capar nada a mano. Ademas toca a la vez la
#  ventana, el tempo y el numero de golpes, que es lo que hace que se note como "esta herramienta va
#  conmigo" y no como un numerito.
#
#  Precedente en el codigo: tool_destreza_bonus hace justo esto en Game.recolectar.start_extraction.
#
#  BAJADO A LA MITAD (de [20,32,46]) el 29/07: con 20 de suelo, una herramienta COMUN ya se comia el
#  grueso del problema y lo que quedaba por delante era poco. Con 10 la de andar por casa ayuda un
#  poco y el margen se lo reparten la rareza y la veta, que es donde estan las decisiones. La
#  escalera entre tiers se divide por dos ENTERA para no tocar la relacion entre ellos, que estaba
#  calibrada para dar un alivio parecido en el material de cada tier.
#
#  Medido en madera de veta (exig 150) con Agilidad 150 — sin hacha son 6 hachazos y 91 ms:
#     Comun / bruto        5 hachazos / 110 ms
#     Legendario/veteado   3 hachazos / 119 ms
#     Pristino / profundo  2 hachazos / 131 ms
const TOOL_AFINIDAD_TIER := [10.0, 16.0, 23.0]   # T1, T2, T3

# Y la escalan TAMBIEN la rareza y la veta, no solo el tier. Al principio la afinidad era plana por
# tier y el unico premio de una buena tirada era el -N golpes, y eso dejaba el sistema sin sentido:
# un pico COMUN de cobre en bruto abria exactamente la misma ventana que un PRISTINO de cobre
# profundo, o sea que no habia razon para gastar el material bueno ni para querer una tirada alta.
# Peor aun, el -N se lo come el suelo del minijuego (2 golpes en los tres) en cuanto el
# material pide pocos golpes: alli un -2 y un -3 dan LO MISMO. Entre las dos cosas, los dos ejes que
# el jugador decide -que metal quemas y que sale de la forja- no pagaban nada.
#
# La tabla de rareza es la MISMA que la de la mochila (RAREZA_CAPACIDAD) y por la misma razon: son
# las dos unicas piezas del juego sin mejoras, asi que su rareza tiene que notarse de verdad y no
# con el +15% de risa del combate.
const TOOL_AFINIDAD_RAREZA := [1.00, 1.07, 1.15, 1.23, 1.32, 1.41, 1.50, 1.65]
# Veta del metal (bruto / veteado / profundo). Mas floja que la rareza a proposito: la veta ya tiene
# su premio propio y gordo en TOOL_GOLPES_MENOS, esto solo evita que se quede en nada cuando el
# suelo se come ese -N.
const TOOL_AFINIDAD_VETA := [1.00, 1.12, 1.25]

# -N GOLPES/CORTES/HACHAZOS. Filas = rareza 0..7 (Comun..Pristino), columnas = BANDA del metal
# (bruto / veteado / profundo). Que el sub-tier del mineral decida la columna es LA razon de ser
# de esta tabla: hasta ahora el sub-tier solo servia para gatear mejoras y no se podia fabricar
# nada con el (ver Game.materiales_taller.lingotes_herramienta, que es la excepcion deliberada a esa regla).
#
# Los topes los fijo el usuario: bruto llega a -2 en Mitico; veteado a -2 ya en Legendario;
# profundo empieza a -2 en Epico y es el UNICO que llega a -3, en Obra maestra y Pristino.
# El relleno de abajo es creciente para que forjar una comun no sea tirar el material.
#
# NO puede trivializar el material facil: los minijuegos tienen suelo duro de golpes
# (maxi(2,...) en los tres), asi que en lo facil este -N no hace nada y
# solo se nota donde el material pide muchos golpes. Es deseado, no un efecto colateral.
const TOOL_GOLPES_MENOS := [
	[0, 0, 1],   # Comun
	[0, 1, 1],   # Poco comun
	[1, 1, 1],   # Raro
	[1, 1, 2],   # Epico
	[1, 2, 2],   # Legendario
	[2, 2, 2],   # Mitico
	[2, 2, 3],   # Obra maestra
	[2, 2, 3],   # Pristino
]

# BANDA -> columna. La banda es el mejora_min del MINERAL: 0 = en bruto, 3 = veteado, 9 = profundo
# (ver resources/materials/cobre*.tres). Se traduce por umbrales y no por un diccionario para que
# un sub-tier nuevo con otro mejora_min caiga en la columna que le toca sin tocar esto.
static func banda_columna(mejora_min: int) -> int:
	if mejora_min >= 9:
		return 2
	if mejora_min >= 3:
		return 1
	return 0

# Lo que aporta una herramienta forjada. 'tipo' es ToolData.Tipo: pico, hoz, hacha y caña comparten
# tabla porque los minijuegos comparten la forma de la dificultad. El que diverge es el CUCHILLO
# (sin golpes_menos, con 'perdona'; ver CUCHILLO_PERDONA), y por eso el tipo esta en la firma.
#
# La CAÑA es la que mas se aleja del molde: su 'golpes_menos' no descuenta golpes (no los hay), lo
# gasta en ALARGAR la ventana del tiron (ver fishing_spot.VENTANA_POR_PUNTO). La afinidad si entra
# igual que en los otros tres, por el denominador de Game.recolectar._reto_recoleccion.
static func tool_mods(tipo: int, tier: int, rareza: int, banda: int) -> Dictionary:
	var t: int = clampi(tier - 1, 0, TOOL_AFINIDAD_TIER.size() - 1)
	var r: int = clampi(rareza, 0, TOOL_GOLPES_MENOS.size() - 1)
	var col: int = banda_columna(banda)
	var afinidad: float = float(TOOL_AFINIDAD_TIER[t]) * float(TOOL_AFINIDAD_RAREZA[r]) \
		* float(TOOL_AFINIDAD_VETA[col])
	if tipo == ToolData.Tipo.CUCHILLO:
		return {"afinidad": afinidad, "golpes_menos": 0,
			"perdona": int(CUCHILLO_PERDONA[clampi(rareza, 0, CUCHILLO_PERDONA.size() - 1)])}
	return {
		"afinidad": afinidad,
		"golpes_menos": int((TOOL_GOLPES_MENOS[r] as Array)[col]),
	}


# EL CUCHILLO DE DESOLLAR (la extraccion del cristal). Comparte la AFINIDAD de las demas, pero la
# gasta distinto porque asi lo pidio el jefe (11/09/2026): quitar pulsaciones le parecio demasiado
# roto para esto. Lo que da:
#
#   afinidad  -> SOLO ensancha la zona. Entra en el denominador de la dificultad con la que se
#                calcula el ANCHO (Game.recolectar.start_extraction), no en la del marcador ni en la de las
#                pulsaciones: te da margen, no te frena el minijuego.
#   perdona   -> fallos que no cuentan, por RAREZA (Epico+ uno, Obra maestra y Pristino dos).
#   drop      -> ver cuchillo_drop_mult.
#
# Y NO lleva golpes_menos: tool_mods se lo deja a 0 y le añade 'perdona', asi que todo el que lee
# tool_mods (la ficha, la forja, el log) lo ve bien sin tener que saber que es un cuchillo.
const CUCHILLO_PERDONA := [0, 0, 0, 1, 1, 1, 2, 2]   # Comun..Pristino

# DROP DEL CUERPO: MULTIPLICA la probabilidad del material y del nucleo por (1 + bono), con el bono
# = min(TOPE, K x afinidad / exigencia del cristal). Dos cosas que pidio el jefe:
#   - PORCENTUAL sobre lo que ya tiene el bicho (un 10% con el tope sale 20%), nunca un +X plano
#     que acabaria regalando el 100%.
#   - Que dependa del CRISTAL: un cuchillo flojo en un tier alto casi no da nada, y en un t1 si.
#     Dividir por la exigencia del tier lo hace solo, sin tablas.
# K esta puesto para que el MEJOR cuchillo (T3 Pristino de veta profunda, afinidad ~47) toque el
# tope justo en los cristales t1 (exigencia 35). Un T1 Comun ahi da +21%, y en un t4 un +3%.
const CUCHILLO_DROP_K := 0.75
const CUCHILLO_DROP_TOPE := 1.0

static func cuchillo_drop_mult(afinidad: float, exigencia: float) -> float:
	if afinidad <= 0.0 or exigencia <= 0.0:
		return 1.0
	return 1.0 + minf(CUCHILLO_DROP_TOPE, CUCHILLO_DROP_K * afinidad / exigencia)


static func rareza_mult(r: int) -> float:
	return RAREZA_MULT[clampi(r, 0, RAREZA_MULT.size() - 1)]

static func rareza_slots(r: int) -> int:
	return RAREZA_SLOTS[clampi(r, 0, RAREZA_SLOTS.size() - 1)]

static func rareza_nombre(r: int) -> String:
	return RAREZA_NOMBRE[clampi(r, 0, RAREZA_NOMBRE.size() - 1)]

static func rareza_color(r: int) -> Color:
	return RAREZA_COLOR[clampi(r, 0, RAREZA_COLOR.size() - 1)]

# Lo ALTO que esta esta rareza en su escala, 0..1. Alimenta el brillo de los destellos del titulo
# (ver MenuScaffold.titulo_item): un comun apenas centellea y un pristino centellea de verdad.
# Se normaliza con el tope de ESTA escala (8 escalones) para que sea comparable con la de los
# materiales (5), que tiene su propio MaterialData.rango_intensidad.
static func rareza_intensidad(r: int) -> float:
	var ultima: float = float(RAREZA_COLOR.size() - 1)
	return clampf(float(r) / ultima, 0.0, 1.0)

static func cat_nombre(cat: String) -> String:
	return CAT_NOMBRE.get(cat, cat)

# Suma DECRECIENTE de k puntos: step·(1-decay^k)/(1-decay).
# dim_sum con su propio decaimiento (la Celeridad decae mas despacio que el resto).
static func dim_sum_suave(step: float, k: int, decay: float) -> float:
	if k <= 0:
		return 0.0
	return step * (1.0 - pow(decay, float(k))) / (1.0 - decay)

static func dim_sum(step: float, k: int) -> float:
	if k <= 0:
		return 0.0
	return step * (1.0 - pow(DECAY, float(k))) / (1.0 - DECAY)

# El TOPE de una mejora sube con la rareza: si no, una obra maestra muy mejorada choca contra
# el mismo techo que una comun y toda su ventaja se evapora justo donde mas inviertes.
static func cap_rareza(cap: float, rareza: int) -> float:
	return cap * rareza_mult(rareza)

# Mejora un valor con la rareza SIEMPRE hacia lo bueno. Para casi todo (raw, evasion, aturdir)
# "bueno" es mas grande, asi que se multiplica. Pero el CRITICO de las contundentes es negativo
# a proposito (una maza no critica): multiplicar ×rareza lo hundiria mas, y una maza obra
# maestra saldria PEOR de critico que una comun. Con esto, lo positivo sube y lo negativo se
# SUAVIZA hacia cero: la obra maestra nunca es peor en nada.
static func mejor_con_rareza(val: float, rmult: float) -> float:
	return val * rmult if val >= 0.0 else val / rmult

static func _count(mejoras: Dictionary, cat: String) -> int:
	return int(mejoras.get(cat, 0))

static func total_mejoras(mejoras: Dictionary) -> int:
	var n := 0
	for k in mejoras:
		n += int(mejoras[k])
	return n

# Mejoras que cuentan para el +10% universal de raw/DEF: TODAS menos Durabilidad. La Durabilidad
# es mantenimiento (sube el maximo de aguante, no el daño/defensa), asi que no debe buffear los
# numeros de combate por la puerta de atras. Sigue ocupando hueco y contando para venta/reparacion.
static func mejoras_combate(mejoras: Dictionary) -> int:
	return total_mejoras(mejoras) - _count(mejoras, DURABILIDAD)


# Categorias VALIDAS de un arma (para el gating y la UI). Peso solo si contundente.
# Las armas MAGICAS (baston) usan las categorias magicas, NO las fisicas.
static func weapon_categories(w: WeaponData) -> Array:
	if w != null and w.es_magica:
		# El baston lleva LAS MISMAS que la varita (decision del usuario del 15/09/2026): Agudeza y Peso,
		# las de cuerpo a cuerpo, "molestaban y lo hacian confuso". Las que ya tuviera se devuelven al
		# cargar la partida (Game.mejora._devolver_mejoras_melee_de_baston).
		return wand_categories()
	var cats: Array = [AGUDEZA, PRECISION]
	if w != null and int(w.dano_tipo) == 1:  # CONTUNDENTE
		cats.append(PESO)
	cats.append(RAPIDEZ)
	cats.append(EFICACIA)     # empuja los estados que metes (el espejo de Resistencia en la armadura)
	cats.append(DURABILIDAD)  # sube el maximo de durabilidad
	return cats

# Categorias magicas base (potencia + gestion de maná + critico). Baston y varita llevan estas mas
# Eficacia y Durabilidad (wand_categories).
#
# PRECISION entro aqui el 29/07, cuando los hechizos estrenaron critico: es la mejora de critico del
# juego y no tenia sentido que un mago no pudiera tocarla. En un baston sube ADEMAS su critico
# fisico (el bastonazo), que es la misma mejora bien entendida; en una varita solo el magico.
static func magic_categories() -> Array:
	return [POTENCIA, EFICIENCIA, CELERIDAD, REGENERACION, PRECISION]

# Categorias VALIDAS de una varita (magicas + durabilidad reservada).
static func wand_categories() -> Array:
	return magic_categories() + [EFICACIA, DURABILIDAD]

# Categorias VALIDAS de una pieza de armadura (GATING por clase):
#  ligera(CUERO=0)/media(HIERRO=1) -> Evasion; pesada(HIERRO_COMPLETO=2/PLACAS=3) -> ResistCrit.
static func armor_categories(a: ArmorData) -> Array:
	var cats: Array = [DUREZA]
	if a != null:
		if ArmorData.es_ligera(int(a.tipo)):
			cats.append(EVASION)
		else:
			cats.append(RESIST_CRIT)
	cats.append(RESISTENCIA)   # resist. estados (activa, KAN-58)
	cats.append(DURABILIDAD)   # sube el maximo de durabilidad
	return cats

# Categorias VALIDAS de un ESCUDO. Dureza sube su DEFENSA (el numero del escudo) y Refuerzo su
# BLOQUEO hasta el tope de la pieza; sin Refuerzo no se llega a ese tope. No hay Evasion ni
# ResistCrit: un escudo no te hace mas escurridizo, y lo que hace con los criticos ya lo hace
# parandolos.
static func shield_categories() -> Array:
	return [DUREZA, REFUERZO, RESISTENCIA, DURABILIDAD]


# DEFENSA QUE IGNORA cada arma de base. Es la ventaja propia de las LIGERAS: dan muchos golpes
# flojos, y contra un bicho acorazado cada uno pasa mas entero. Ojo con el porque: la mitigacion es
# PROPORCIONAL (K/(K+def)), asi que hoy la defensa no castiga mas a los golpes flojos -- esto no
# arregla un castigo, les da una identidad. Espada larga y maza, a medio camino; las grandes, nada.
# Solo come la defensa del CUERPO (def_value): ni el escudo con el que te paran ni la reduccion % de
# la armadura, que son otra cosa.
# (20/11, el jefe: "una reduccion de defensa mas el ignorar ya te hacen la vida muy god... vamos a bajar a 12 % las que mas
# ignoran y poner 5 % a las que tienen 0"): con la defensa nueva (tope del 75 %) se bajan. Las ligeras 25 -> 12 %, la
# ballesta 20 -> 10 %, espada larga y maza 12 -> 8 % (para que sigan por debajo de las ligeras) y las que no tenian, 5 %.
# El baston no: es arma magica y penetracion_arma ya le da 0.
const PENETRACION_POR_TIPO := {
	WeaponData.Tipo.DAGA: 0.12,
	WeaponData.Tipo.ESTOQUE: 0.12,
	WeaponData.Tipo.ESPADA_CORTA: 0.12,
	WeaponData.Tipo.ESPADA_LARGA: 0.08,
	WeaponData.Tipo.MAZA_PEQ: 0.08,
	# La BALLESTA: el virote atraviesa la chapa (02/10).
	WeaponData.Tipo.BALLESTA: 0.10,
	WeaponData.Tipo.PUNOS: 0.05,
	WeaponData.Tipo.MANDOBLE: 0.05,
	WeaponData.Tipo.HACHA_GRANDE: 0.05,
	WeaponData.Tipo.MARTILLO_GRANDE: 0.05,
	WeaponData.Tipo.ARCO: 0.05,
}

static func penetracion_arma(w: WeaponData) -> float:
	if w == null or w.es_magica:
		return 0.0
	return float(PENETRACION_POR_TIPO.get(w.tipo, 0.0))


# Agregados de un ARMA (por mano). tmult = tier_mult(tier) ya calculado.
#
# La RAREZA multiplica TODO lo que hace mejor a un arma, no solo el raw: cada stat sale como
# (base_del_arma + aporte_de_mejoras) × rareza. Antes el crit/evasion/aturdir/bloqueo se cogian
# en crudo del .tres y la rareza no los rozaba, asi que una daga obra maestra daba el MISMO
# critico que una comun. Lo unico que la rareza NO toca es el motion_value (el equilibrio del
# arma) ni la velocidad base por TAMAÑO (w.velocidad_mult): esos no son "calidad".
#
# 'crit'/'evasion'/'aturdir'/'bloqueo' salen ya RESUELTOS (base incluida): _hand_from y
# loadout_mods los toman de aqui en vez de leer los campos del .tres a pelo.
static func weapon_mods(w: WeaponData, tmult: float, rareza: int, mejoras: Dictionary) -> Dictionary:
	var rmult := rareza_mult(rareza)
	# Arma MAGICA (baston): la potencia magica va aparte (magic_mods). Aqui solo lo
	# FISICO del golpe: base × rareza + Agudeza (raw), y Peso (aturdir) si contundente.
	# El resto de mejoras magicas NO tocan el daño fisico.
	if w != null and w.es_magica:
		var raw_mag := w.ataque_base * rmult \
			* (1.0 + dim_sum(AGUDEZA_STEP, _count(mejoras, AGUDEZA))) * tmult
		var aturdir_mag := 0.0
		if int(w.dano_tipo) == 1:  # CONTUNDENTE
			aturdir_mag = (w.aturdir_base + dim_sum(PESO_STEP, _count(mejoras, PESO))) * rmult
		# La PRECISION del baston cuenta tambien para su golpe FISICO, con las mismas formulas que
		# un arma normal. Antes esta rama devolvia precision 0.0 porque el baston no podia mejorarla;
		# desde que la Precision es categoria magica (magic_categories) si puede, y capar el golpe
		# seria arbitrario: es la misma mejora en la misma arma.
		var kp_mag := _count(mejoras, PRECISION)
		return {"raw": raw_mag,
			"crit": mejor_con_rareza(w.crit_bonus + dim_sum(PRECISION_CRIT_STEP, kp_mag), rmult),
			"precision": dim_sum(PRECISION_HIT_STEP, kp_mag) * rmult,
			"crit_dmg": (CRIT_DMG_BASE + dim_sum(PRECISION_CRITDMG_STEP, kp_mag)) * rmult,
			"aturdir": aturdir_mag, "evasion": w.evasion_bonus * rmult,
			"bloqueo": w.bloqueo * rmult, "vel_mult": 1.0,
			"eficacia": eficacia_de_arma(rareza, mejoras)}
	var n := mejoras_combate(mejoras)   # la Durabilidad no cuenta para el +10% de daño
	# +10% de la base por CADA mejora (universal) + extra de Agudeza (decreciente, tambien en %
	# de la base). Todo sobre la base × rareza, y el conjunto × tier.
	var subida := UPGRADE_PCT * float(n) + dim_sum(AGUDEZA_STEP, _count(mejoras, AGUDEZA))
	var raw := w.ataque_base * rmult * (1.0 + subida) * tmult
	var kp := _count(mejoras, PRECISION)
	var aturdir := 0.0
	if int(w.dano_tipo) == 1:  # solo contundentes
		aturdir = (w.aturdir_base + dim_sum(PESO_STEP, _count(mejoras, PESO))) * rmult
	# El bonus de rapidez y su TOPE escalan con la rareza; la velocidad base por tamaño no. Y el
	# bonus se reparte en PUNTOS de velocidad, no en %: ver rapidez_escala().
	var rapidez := minf(cap_rareza(RAPIDEZ_CAP, rareza), dim_sum(RAPIDEZ_STEP, _count(mejoras, RAPIDEZ)) * rmult) \
		* rapidez_escala(w.velocidad_mult)
	return {
		"raw": raw,
		"crit": mejor_con_rareza(w.crit_bonus + dim_sum(PRECISION_CRIT_STEP, kp), rmult),
		"precision": dim_sum(PRECISION_HIT_STEP, kp) * rmult,
		# DAÑO critico: base comun a todas + lo que aporte Precision, todo × rareza (como el resto).
		"crit_dmg": (CRIT_DMG_BASE + dim_sum(PRECISION_CRITDMG_STEP, kp)) * rmult,
		"aturdir": aturdir,
		"evasion": w.evasion_bonus * rmult,
		"bloqueo": w.bloqueo * rmult,
		"vel_mult": 1.0 + rapidez,
		# EFICACIA: lo que empuja los estados que metes. De base por rareza y +N, mas la mejora
		# dedicada si la eligio. Ver eficacia_de_arma.
		"eficacia": eficacia_de_arma(rareza, mejoras),
	}

# Cuanto le rinde la mejora de RAPIDEZ a un arma segun lo rapida que YA sea: mas a las lentas,
# menos a las rapidas. Ver el bloque de RAPIDEZ_VEL_REF: el efecto neto es que el bonus se cobra en
# PUNTOS de velocidad y no en porcentaje. Con velocidad 0 (no deberia existir) devuelve el tope, que
# es lo unico sensato sin dividir por cero.
static func rapidez_escala(vel_arma: float) -> float:
	if vel_arma <= 0.0:
		return RAPIDEZ_ESCALA_MAX
	return clampf(RAPIDEZ_VEL_REF / vel_arma, RAPIDEZ_ESCALA_MIN, RAPIDEZ_ESCALA_MAX)


# Agregados MAGICOS de un arma de mago (baston o varita), por slot.
#   base_amp = magic_amp base del item (baston 1.7 / varita 1.4).
# El TIER entra en dos sitios y con DOS curvas distintas: el magic_amp con una muy suave
# (magic_tier_ratio) y el regen de maná con una mas empinada (regen_tier_ratio). La Eficiencia
# y la Celeridad son porcentajes con tope y no lo llevan: son topes de balance.
# Factor por el que el TIER escala el magic_amp (curva suave, muy por debajo del melee).
# (21/11; ENCENDIDO EN EL JUEGO desde el 22/11, el simulador lo cambia con 'baston_tier'): el baston crece por tier COMO UN ARMA (x2,2) y sin el
# recorte de MAGIA_RECORTE_T2. La curva suave y el recorte compensaban que lo guardado del mago lo multiplicaba todo; con
# StatsMath.magia_suma ya no hace falta (memoria magias-valoracion-21-11).
static var baston_tier_arma := true

static func magic_tier_ratio(tmult: float) -> float:
	return tmult if baston_tier_arma else pow(tmult, MAGIC_TIER_POWER)

# Lo mismo para el REGEN de maná, con su curva propia (mas empinada). Ver REGEN_TIER_POWER.
static func regen_tier_ratio(tmult: float) -> float:
	return pow(tmult, REGEN_TIER_POWER)

# LAS ARMAS MAGICAS (baston y varita), DEL T2 EN ADELANTE, un 25% por debajo de la curva de siempre (decision
# del usuario del 15/09/2026: "mi hermano va muy chetado"). El T1 no cambia; la curva sigue igual de forma,
# solo mas baja. Va aqui, en la unica cuenta magica, para que combate, tienda, forja, fichas y las armas ya
# guardadas digan lo mismo.
const MAGIA_RECORTE_T2 := 0.75

static func magic_mods(base_amp: float, tmult: float, rareza: int, mejoras: Dictionary) -> Dictionary:
	var n := mejoras_combate(mejoras)   # la Durabilidad no cuenta para el +flat de magic_amp
	var rmult := rareza_mult(rareza)
	# magic_amp = base×rareza + flat universal por CADA mejora + extra de Potencia (decreciente, tope).
	# El TIER lo multiplica todo por el mismo factor de daño que una melee (magic_tier_ratio).
	# El APORTE de cada mejora magica va × rareza (como en armas/armaduras: antes eran las UNICAS
	# que no escalaban con la rareza, solo les subia el tope). El tope tambien sube con la rareza.
	var potencia := minf(cap_rareza(POTENCIA_CAP, rareza), dim_sum(POTENCIA_STEP, _count(mejoras, POTENCIA)) * rmult)
	var amp := (base_amp * rmult + MAGIC_AMP_FLAT * float(n) + potencia) * magic_tier_ratio(tmult)
	if tmult > 1.0001 and not baston_tier_arma:   # tier_mult(1) = 1: del T2 en adelante
		amp *= MAGIA_RECORTE_T2
	return {
		"magic_amp": amp,
		# LAS CURAS NO CAMBIAN con el baston por tier como un arma (22/11): lo que hay que multiplicarle al magic_amp para
		# volver al de la curva vieja (la suave y el recorte del T2). Ver StatsMath.resolve_heal.
		"amp_cura_corr": (pow(tmult, MAGIC_TIER_POWER) * (MAGIA_RECORTE_T2 if tmult > 1.0001 else 1.0) / tmult)
			if baston_tier_arma else 1.0,
		"mana_reduccion": minf(cap_rareza(EFICIENCIA_CAP, rareza), dim_sum(EFICIENCIA_STEP, _count(mejoras, EFICIENCIA)) * rmult),
		"cast_vel_add": dim_sum_suave(CELERIDAD_STEP, _count(mejoras, CELERIDAD), CELERIDAD_DECAY) * rmult,
		# REGEN de maná: multiplicador COMPLETO del regen base del arma, no solo el de la mejora.
		# Lleva rareza y TIER (curva propia) como el magic_amp, porque antes no llevaba ninguno de
		# los dos: un baston T3 legendario regeneraba exactamente lo mismo que uno T1 comun, y sin
		# mejoras de Regeneracion esto valia 1.0 clavado. La potencia era el UNICO atributo magico
		# al que el tier y la rareza tocaban.
		"regen_mult": rmult * regen_tier_ratio(tmult)
			* (1.0 + minf(cap_rareza(REGENERACION_CAP, rareza),
				dim_sum(REGENERACION_STEP, _count(mejoras, REGENERACION)) * rmult)),
		# CRITICO MAGICO (29/07): lo da la mejora de PRECISION, con las MISMAS formulas y los mismos
		# steps que en un arma fisica. La Precision es la mejora de critico entera, tambien aqui: lo
		# unico que no aporta en magia es el ACIERTO (un hechizo bien recitado no se esquiva).
		# La base comun (CRIT_DMG_BASE) se cobra igual que en el arma fisica, asi que un baston sin
		# mejoras ya critea al ×1.50 y no al ×1.25 pelado.
		"crit_magico": dim_sum(PRECISION_CRIT_STEP, _count(mejoras, PRECISION)) * rmult,
		"crit_dmg_magico": (CRIT_DMG_BASE
			+ dim_sum(PRECISION_CRITDMG_STEP, _count(mejoras, PRECISION))) * rmult,
	}


# Agregados de una PIEZA de armadura. tmult = tier_mult(tier). La reduccion y la
# velocidad de la pieza salen de la base (el tier/rareza/mejoras solo tocan DEF,
# evasion y resist. criticos). game.gd combina las 5 piezas por cobertura.
static func armor_piece_mods(a: ArmorData, tmult: float, rareza: int, mejoras: Dictionary,
		tier: int = 1) -> Dictionary:
	var n := mejoras_combate(mejoras)   # la Durabilidad no cuenta para el +10% de DEF
	# Mismo modelo que el arma: la mejora sube un % de la DEF de ESTA pieza, no un flat. Asi un
	# peto de cuero (base 0.25) y una coraza de placas (base 1.1) suben lo mismo EN PROPORCION,
	# en vez de que dos mejoras tripliquen el cuero y apenas se noten en las placas.
	var rmult := rareza_mult(rareza)
	var subida := UPGRADE_PCT * float(n) + dim_sum(DUREZA_STEP, _count(mejoras, DUREZA))
	var deff := a.defensa_base * a.motion_def * rmult * (1.0 + subida) * tmult
	# La DEFENSA MAGICA sube exactamente igual que la fisica (tier, rareza, +N y Dureza): solo cambia el
	# motion de su categoria (ver ArmorData.MOTION_MDEF_TIPO).
	var mdef := a.defensa_base * a.mdef_motion() * rmult * (1.0 + subida) * tmult
	# La rareza tambien empuja la evasion / resist. criticos / resist. estados (como en las armas).
	# La reduccion y la velocidad de la pieza NO: son de tipo/tamaño, no de calidad.
	var evasion := 0.0
	var crit_resist := 0.0
	if ArmorData.es_ligera(int(a.tipo)):
		evasion = dim_sum(EVASION_STEP, _count(mejoras, EVASION)) * rmult
	else:
		crit_resist = dim_sum(RESIST_CRIT_STEP, _count(mejoras, RESIST_CRIT)) * rmult
	# Resistencia a ESTADOS alterados (KAN-58): la da TODA armadura por llevarla puesta, mas la
	# rareza, el +N y la mejora dedicada. SIN ponderar por cobertura: eso lo hace quien la use
	# (ver resist_de_armadura).
	var resist_estados := resist_de_armadura(rareza, mejoras, tier)
	return {
		"def": deff,
		"mdef": mdef,
		"reduccion": a.reduccion,
		"reduccion_magica": a.reduccion_magia(),
		"vel_mult": a.velocidad_mult,
		"evasion": evasion,
		"crit_resist": crit_resist,
		"resist_estados": resist_estados,
	}


# Agregados de un ESCUDO. tmult = tier_mult(tier). Mismo modelo que armor_piece_mods: lo que es
# CALIDAD (la defensa) escala con tier/rareza/mejoras, y lo que es del TAMAÑO (velocidad, esquiva)
# sale crudo del .tres.
#
# Hasta ahora esto no existia y Game.ficha.loadout_mods() leia los tres campos del .tres a pelo: era la
# UNICA rama del loadout que no pasaba por aqui (un arma a dos manos, e incluso una daga en la
# secundaria, si escalaban su bloqueo). De ahi que todos los escudos rindieran igual por mucho que
# la ficha enseñara T3 Pristino... y que la tienda cobrara el tier igual que a todo lo demas.
#
# El reparto entre DEFENSA y BLOQUEO no es un capricho: el bloqueo tiene techo duro
# (StatsMath.DEFEND_TAKEN_MIN, max. 80% contando el 0.3 de base), asi que si lo multiplicara el
# tier, un T3 lo saturaria y volveriamos al punto de partida: todos los escudos iguales, ahora en
# el cap. La defensa va por la mitigacion K/(K+DEF), que no tiene techo: ahi el tier se nota
# siempre y no rompe nada.
#
# Y por lo MISMO el bloqueo tampoco lleva RAREZA. Antes la llevaba solo en el APORTE del Refuerzo
# (dim_sum × rareza) mientras el techo salia crudo del .tres, y eso dejaba a la rareza haciendo
# una sola cosa en la stat insignia del escudo: SATURAR ANTES. Un escudo grande comun aprovechaba
# ~8 puntos de Refuerzo y uno pristino ~3, para acabar los dos clavados en el mismo 40%: la
# rareza te quitaba margen y no te subia el techo. Era justo lo que cap_rareza existe para evitar.
# Ahora el bloqueo es del TAMAÑO + Refuerzo, como la velocidad y la esquiva: la rareza y el tier
# se notan en la DEF (sin techo) y en los HUECOS de mejora, que es donde caben.
static func shield_mods(sh: ShieldData, tmult: float, rareza: int, mejoras: Dictionary) -> Dictionary:
	var n := mejoras_combate(mejoras)   # la Durabilidad no cuenta para el +10% de DEF
	var rmult := rareza_mult(rareza)
	var subida := UPGRADE_PCT * float(n) + dim_sum(DUREZA_STEP, _count(mejoras, DUREZA))
	return {
		# Lo que hace bueno a un escudo. Solo cuenta al Defender (ver Combatant.defend_defense).
		"def": sh.defensa_base * rmult * (1.0 + subida) * tmult,
		# Y LA MAGICA (17/11): la misma Defensa por la fraccion de su tamaño (rodela 40 %, caballero 100 %, torre 60 %).
		# Asi la Dureza, el tier y la rareza suben las dos a la vez, sin mejora aparte (su decision).
		"mdef": sh.defensa_base * rmult * (1.0 + subida) * tmult * sh.def_magica_frac(),
		# Cuanto de su bloqueo vale contra la magia (del tamaño, crudo como el bloqueo).
		"bloqueo_magia_frac": sh.bloqueo_magia_frac(),
		# Del TAMAÑO + Refuerzo, sin tier ni rareza (arriba el porque). Y sin tope propio: el
		# dim_sum ya asintota solo en STEP/(1-DECAY) = +0.25, asi que el escudo grande se planta
		# en 0.45 (0.75 con el 0.30 de base) y nunca llega a morder el 80% global. Un tope duro
		# ademas convertia el Refuerzo en un acantilado: subia y de golpe cada punto valia CERO.
		# Asi cada punto SIEMPRE suma algo, cada vez menos, como en el resto del juego.
		"bloqueo": sh.bloqueo + dim_sum(REFUERZO_STEP, _count(mejoras, REFUERZO)) * sh.refuerzo_mult(),
		"vel_mult": sh.velocidad_mult,        # del tamaño: crudo a proposito
		"evasion_penal": sh.evasion_penal,    # del tamaño: crudo a proposito
		# PERSONALIDAD del tamaño (ver la cabecera de shield_data.gd). Crudos por el mismo motivo
		# que los dos de arriba: son lo que ES el escudo, no lo bien hecho que esta. Un escudo
		# pristino no atrae mas golpes ni ripostea mas a menudo -- pega mas fuerte y para mejor.
		"aggro_mult": sh.aggro_mult,
		"amenaza_mult": sh.amenaza_mult,
		"contra_prob": sh.contra_prob,
		"contra_mult": sh.contra_mult,
		"resist_estados": (sh.resist_estados_base + dim_sum(RESISTENCIA_STEP, _count(mejoras, RESISTENCIA))) * rmult,
	}
