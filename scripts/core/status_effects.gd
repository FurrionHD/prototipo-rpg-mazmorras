# ============================================================
#  status_effects.gd  (KAN-58)
#  Catalogo DATA-DRIVEN de estados alterados + la clase Instance (un estado
#  ACTIVO sobre un combatiente). El MOTOR vive en Combatant (apply/tick/agregadores);
#  aqui estan las DEFINICIONES (que hace cada estado) y sus magnitudes.
#
#  Un estado ACTIVO (Instance) lleva DATOS PROPIOS POR APLICACION:
#   - magnitude: daño por turno BASE (DoT, nivel 1). Lo calcula QUIEN lo aplica:
#       * Veneno  -> base FIJO; cada STACK DUPLICA el daño (dot = base x 2^(stacks-1)),
#                    asi subir de stack = "tier siguiente". Un solo veneno para todo;
#                    las habilidades/enemigos capan hasta que stack pueden subirlo (stack_cap).
#       * Sangrado-> ESCALA con el ATAQUE del aplicador (aplicador fuerte = sangra mas).
#         Lo aplican solo ciertas HABILIDADES con armas cortantes (KAN-57/Fase 3).
#       * Quemadura-> por ahora un valor por defecto (lo afinaran los hechizos).
#     Ambos bandos pueden usar cualquiera; la diferencia es la MECANICA, no quien lo usa.
#   - turns: duracion propia (distintos ataques/bichos pueden traer duraciones distintas).
#   - stack_mode: como apila el estado al re-aplicarse:
#       * "none"        -> una sola instancia; re-aplicar RESETEA duracion y sube al
#                          mas fuerte (magnitud=max). Ej: buffs/debuffs, Quemadura.
#       * "merge"       -> una sola instancia con CUENTA de stacks (MISMA duracion para
#                          todos); el efecto escala con los stacks: dot x2 por stack
#                          (Veneno, via dot_stack_mult) o -X%/stack (Pegajoso/Lento).
#       * "independent" -> cada aplicacion es un STACK con su PROPIA duracion (varias
#                          instancias); las heridas viejas expiran solas. Ej: Sangrado.
#                          Una habilidad puede pasar refresh_all=true para reiniciar la
#                          duracion de TODOS los stacks a la vez.
#
#  Otros efectos del catalogo: mult de atk/def/spd (buffs/debuffs), is_stun (pierde
#  turno) y stun_prob_mult (RAYO: x1.5 a la prob. de aturdir que recibe, estilo MH).
#
#  MAGNITUDES/DURACIONES = PROVISIONALES (afinar con Excel). Ver [[ajuste-curvas-holistico]].
# ============================================================

extends RefCounted
class_name StatusEffects

# EL SUELO (26/11, el jefe: "aunque tengas un total de -100 % de reduccion de ataque nunca llega a 0"): los estados se
# ACUMULAN MULTIPLICANDO (cada uno sobre lo que dejo el anterior) y un stat NUNCA baja de este multiplo de lo que era. Vale
# por estado (las cargas de uno se suman y podian pasar de -100 %) y para el total (Combatant.status_atk_mult...).
const SUELO_STAT := 0.20

# OJO: esto se amplia SOLO POR EL FINAL. Los .tres guardan `estado` como el ENTERO del enum, asi
# que meter uno en medio renumera y corrompe todas las habilidades y hechizos que ya existen.
enum Id { VENENO, SANGRADO, QUEMADURA, LENTO, DEBIL, VULNERABLE, FORTALEZA, ATURDIDO, RAYO, PEGAJOSO, REGENERACION, REGEN_MANA, MOJADO,
	PRESTEZA, BALUARTE, MARCA, HERIDA_PROFUNDA, CORROSION, SILENCIO, MIEDO, SIGILO, GUARDIA_CARNE,
	ESCOLTA,
	PLATO_GUARDIA, PLATO_BRIO, PLATO_FURIA, PLATO_ARCANO, PLATO_NUCLEO, PLATO_REMEDIO,
	PLATO_ESTOMAGO, PLATO_FORTUNA,
	ENRAIZADO,
	RESGUARDO,
	CEGUERA,
	OPORTUNISTA,
	ENROSCADO,
	PEGADO,
	RESCOLDO,
	ENCENDIDO, AVIVADO, AFILADO,
	CONGELACION,
	DECRETO,
	EN_SOMBRAS, FURIA_REY, COLMILLOS_ROTOS, MUSGO_QUEMADO,
	RESINADO, SAVIA_NEGRA,
	PICOR, PRINGADO,
	PARALISIS, ENCAPULLADO,
	IMANTADO, ADHERIDO, LIMADURAS, EN_VUELO, ORBITA, CORAZA_IMAN, ELITROS, UNA_CABEZA,
	INFECTADO, FLORECIDO,
	CONGELADO, DESHIELO,   # (05/12) el DESHIELO ya no existe (la barra del Congelado hace su papel); su hueco se queda: los demas guardan su numero
	OJOS_INSOMNES, CONCENTRACION,
	COSTRA_SANGRE, SED_MANA,
	A_OSCURAS, BEBE_LUZ, RACIMO,
	PACIENCIA, MARCA_LUNA, FASES_LUNA, LUZ_LUNA,
	NOCHE_LUNA,
	GUARDIA_LEIDA,
	ESQUIVO,
	AL_ACECHO,
	FURIA_FILO,
	HUECO_SENALADO,
	DESJARRETADO,
	NERVIO_TOCADO,
	VELO_HUMO,
	PIES_LIGEROS,
	COMPAS,
	A_CONTRATIEMPO,
	GUARDIA_BUEY,
	JURAMENTO,
	VOZ_MANDO,
	GRITO_VICTORIA,
	DESARMADO,
	GUARDIA_VENCIDA,
	SEGUNDO_ALIENTO,
	HOJA_TRABADA,
	AL_ABRIGO,
	PROMESA_ROTA,
	CORAZA_ALZADA,
	RETADO,
	DERRIBADO,
	COJERA,
	FLECHAS_CLAVADAS,
	CORAZA_ABIERTA,
	DETONADOR,
	PRESA,
	A_LA_VISTA,
	SENALADO,
	GARFIOS,
	SELLO_ARCANO,
	FUERZA_ROBADA,
	HOGUERA,
	PACTO,
	CRISTAL,
	ROIDO,
	ALMA_INMORTAL, MURO_PARA }   # (14/12, 115 y 116) las pasivas de los mutantes del minotauro: tabla_estados_minotauro.gd. Y (13/12) Roído: tabla_estados_vacio.gd

# Veneno: base de daño (nivel 1) + tope global de stacks. Cada stack DUPLICA el daño
# (base x 2^(stacks-1)); las habilidades/enemigos capan a que stack llegan. PROVISIONAL.
const VENENO_BASE_DMG := 3.0
const VENENO_TURNS := 4
# (24/11, el jefe) TOPE 3 DOSIS (antes 5: con x2 por dosis se disparaba).
const VENENO_MAX_STACKS := 3
# (30/11, el jefe) DOSIS CARGADAS del Filo: "una dosis mas" de verdad, hasta una CUARTA (solo esa aplicacion la trae: tope propio).
const VENENO_MAX_DOSIS_FILO := 4
# (24/11) UN VENENO POR NIVEL (pisos 1-12, 13-24...), con nombre propio y FUERZA FIJA por dosis, que pone QUIEN LO SUFRE:
# los enemigos escalan mucha mas vida que tus personajes, asi que hay dos tablas. Nivel 1 = lo de siempre (3). Las demas
# suben como la vida del que lo sufre (la del enemigo normal y la tuya, medianas del simulador 23/11): a 3 dosis, ~7-8 %
# de la vida de un enemigo normal por turno, ~13 % de la tuya. PROVISIONAL: afinar con el simulador.
const VENENO_NOMBRES := ["Veneno", "Ponzoña", "Toxina", "Hiel negra", "Pudrición"]
# (24/11, el jefe: "un numero mas alto tipo 5 para empezar... con 20 se sigue notando en los pisos 7-12") el que pones tu
# empieza en 5 y el resto sube en la misma proporcion.
# (30/11, tanda veneno_tramos: la primera con el Filo de verdad; el piloto no lo usaba) el Veneno (pisos 1-12) estaba en la
# media; los demas se pasaban al empezar su tramo (Ponzoña x1,8 la Puñalada ... Pudricion x4,5). El jefe: "no bajar todo igual".
# Bajados por nivel: x0,8 / x0,7 / x0,55 / x0,45 (antes 70, 500, 4000, 32500).
const VENENO_A_ENEMIGOS := [5.0, 56.0, 350.0, 2200.0, 14625.0]
# (02/12, el jefe) EL VENENO DEL FILO SALE DEL BASICO: cada dosis = esta parte de lo que le haria TU ataque basico a ESE enemigo
# (con su defensa), x la fuerza de su arbol. Asi vale lo mismo lo metas con lo que lo metas, crece piso a piso como todo lo demas
# (con la tabla fija por nivel una dosis era el 90 % de un basico al empezar el nivel y el 20 % al acabarlo) y 2-3 dosis son el
# x2 y x4 de algo controlado (la 4ª del Filo suma una: x5). 0,30 (el jefe, tras la tanda veneno_tramos6 con 0,25: el Filo x0,9-1,2 la Puñalada en todos los pisos, "que pegue algo mas"): 1 dosis 30 % de un basico por turno, 2 dosis 60 %, 3 dosis 120 %, 4 dosis 150 %. El nombre (Veneno, Ponzoña...) sigue por el tier del arma.
# Lo que te meten los enemigos a ti NO cambia (VENENO_A_PERSONAJES).
const VENENO_FRACCION_BASICO := 0.30
const VENENO_A_PERSONAJES := [3.0, 10.0, 36.0, 130.0, 470.0]


# El nivel del veneno que le entra a 'victima': el de su piso si es un enemigo; si es de los tuyos, el del piso donde
# pelea (10/12: antes su nivel de personaje; ver estados/veneno_piso.gd).
# 'forzado' > 0 = el tipo que dice quien lo pone (el Filo: por el TIER DE SU ARMA, ver veneno_de_tier).
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/core/estados/. LO NUEVO VA EN SU TEMA, no aqui.
const _TInstancias = preload("res://scripts/core/estados/instancias.gd")   # instancias
const _TTextosEstado = preload("res://scripts/core/estados/textos_estado.gd")   # textos
const _TVenenoPiso = preload("res://scripts/core/estados/veneno_piso.gd")   # el nivel del veneno que te entra
# <<< FIN DE LOS TEMAS >>>


static func veneno_nivel(victima, forzado: int = 0) -> int:
	if forzado > 0:
		return clampi(forzado, 1, VENENO_NOMBRES.size())
	if victima == null:
		return 1
	var n: int = int(victima.nivel_piso) if bool(victima.es_enemigo) else _TVenenoPiso.nivel(victima)
	return clampi(n, 1, VENENO_NOMBRES.size())


static func veneno_base(victima, forzado: int = 0) -> float:
	var tabla: Array = VENENO_A_ENEMIGOS if victima != null and bool(victima.es_enemigo) else VENENO_A_PERSONAJES
	return float(tabla[veneno_nivel(victima, forzado) - 1])


static func veneno_nombre(victima, forzado: int = 0) -> String:
	return String(VENENO_NOMBRES[veneno_nivel(victima, forzado) - 1])


# (24/11, el jefe) EL VENENO DEL FILO POR EL TIER DEL ARMA: cada 2 tiers un tipo nuevo (T1-T2 Veneno, T3-T4 Ponzoña...);
# en el tier impar mete 1-2 dosis y en el par 2-3 (eso lo dice su escalera, AbilityData.imbue_escalera).
static func veneno_de_tier(tier: int) -> int:
	return clampi((maxi(tier, 1) + 1) / 2, 1, VENENO_NOMBRES.size())

# Sangrado: APILABLE. Cada stack = fraccion BAJA del ATAQUE del aplicador (no 1:1);
# machacar con armas cortantes sube el daño total (dot = magnitud x stacks). PROVISIONAL.
const SANGRADO_FRACCION_ATK := 0.30
# (10/10, el jefe tras el playtest del 09/10: "aunque la armadura reduzca el daño que recibo los sangrados hacen daño fijo
# de el ataque de el enemigo; en el minotauro mete un daño que no tiene ningun puto sentido"). Ahora el sangrado, como el
# fuego, sale del GOLPE REAL que lo abre (lo que de verdad te ha quitado, ya con defensa, armadura y bloqueo): un golpe
# flojo, sangrado flojo. Por turno, el 15 % (el fuego, el 30 %): uno solo hace menos que el fuego, pero dura 3 turnos y
# se APILA hasta 5 ("si uno dura mas ya son diferentes a su manera"). SANGRADO_FRACCION_ATK queda para cuando no hay golpe.
const SANGRADO_FRACCION_GOLPE := 0.15
const SANGRADO_TURNS := 3
const SANGRADO_MAX_STACKS := 5

# El sangrado premia las armas RAPIDAS (muchos cortes), no las pesadas: usa el motion_value
# A LA INVERSA. atk() ya HORNEA el motion_value del arma (una GS pega ~1.55x), lo que inflaba
# su sangrado de forma desproporcionada. Dividimos por mv^(1+EXP): el primer mv quita el peso
# ya horneado (queda neutro) y el EXP restante lo INVIERTE, de modo que una daga (mv bajo)
# sangra mas y un mandoble (mv alto) sangra menos. Sigue escalando con Fuerza y ataque base
# (un cortador fuerte abre mas herida): solo se invierte el PESO del arma.
#
# SANGRADO_MV_EXP = cuanto se invierte (la inversion completa era demasiado bestia). La ventaja
# de la ligera sobre la pesada sale de (mv_pesada/mv_ligera)^EXP; con daga 0.65 vs mandoble 1.55
# eso es 2.385^EXP:
#   0.0 -> neutro (el sangrado no depende del arma)
#   0.3 -> la daga sangra ~1.30x el mandoble  <- actual
#   0.5 -> la daga sangra ~1.55x el mandoble
#   1.0 -> inversion COMPLETA: la daga sangra ~2.4x el mandoble
const SANGRADO_MV_EXP := 0.3

# EL FUEGO (06/10, criterio del jefe: "el fuego es un poco random... deberiamos poner un criterio"). Antes la Quemadura
# hacia 6 fijos (o 4-12 fijos en las magias), la pusiera quien la pusiera. Ahora ARDE UN % DEL GOLPE QUE LA PRENDE: desde
# el 10/10 el golpe REAL (lo que de verdad le quita, ver Combatant.golpe_de_ahora; antes, el de sobre el papel); sin golpe
# real a mano, el de sobre el papel; y si no hay golpe (una pasiva, un charco), del ataque de quien la pone. Una daga con fuego quema poco y un martillo mucho.
# NO SE SUMAN (modo "brasas"): cada quemadura va por su cuenta con sus turnos y cada turno arde SOLO LA MAS FUERTE; las
# flojas se van gastando a la vez por debajo. Su ejemplo: turno 1 un fuego de 8, turno 2 uno de 3 -> arde el 8; turno 3
# se va el 8 y arde el 3 (le queda uno); turno 4, nada.
const QUEMADURA_FRACCION := 0.30
# EL RESCOLDO (06/10, la ceniza y brasa, mutante del slime de fuego): brasa y ceniza en la cara. La MITAD por turno que la
# Quemadura pero dura 3, y ademas fallas un 8 % mas (la Ceguera, un 12 %). El agua lo apaga.
const RESCOLDO_FRACCION := 0.15
# LA CONGELACION (07/10): lo que te deja andar en tu turno (la mitad).
const CONGELACION_MOV := 0.5
# EL PICOR (02/11, el mosquito del ambar): la parte de la energia que TE QUEDA que pierdes al empezar cada turno tuyo (de la
# que queda y no de la maxima, decision del jefe: "con poca no te afecta tanto; con la maxima te destroza la energia").
const PICOR_ENERGIA := 0.10
# Cuantas quemaduras sueltas puede llevar uno a la vez (si no, una lluvia de chispas llenaria la lista).
const BRASAS_MAX := 6

static func sangrado_magnitude(applier_atk: float, motion_value: float = 1.0) -> float:
	var mv: float = maxf(motion_value, 0.1)
	return applier_atk * SANGRADO_FRACCION_ATK / pow(mv, 1.0 + SANGRADO_MV_EXP)


# ============================================================
#  ¿PRENDE O NO? — LA UNICA PUERTA
# ============================================================
# TODA probabilidad de meter un estado sale de aqui: golpes al_golpear, imbuiciones, hechizos,
# habilidades del jugador, habilidades del enemigo y el aturdir del arma contundente. Eran SEIS
# copias de la misma cuenta y cada una se habia desviado por su lado — el aturdir, de hecho, corria
# por un carril entero aparte con su propia resistencia y su propio tope.
#
# LA FORMA ES UN COCIENTE, no una resta, y es lo que pediste: que la Resistencia a efectos siga
# notandose por encima del 100% sin llegar nunca a la inmunidad.
#
#     p = prob_base × (1 + eficacia) / (1 + resistencia)
#
#   resistencia 0%    -> p = base          (parte de cero)
#   resistencia 100%  -> p = base / 2
#   resistencia 200%  -> p = base / 3
#   resistencia 300%  -> p = base / 4      <- se sigue notando, y NO eres inmune
#
# Con una resta (lo de antes) el 100% ya era inmunidad y todo lo de mas arriba no valia nada: por eso
# habia que caparlo al 95% y por eso una armadura T2 a tope ya se comia el juego. Asi la escalera
# sigue abierta hasta las armaduras T10 sin romper nada, porque cada punto rinde menos que el
# anterior (1/(1+r) es una hiperbola) pero ninguno rinde cero.
#
# La EFICACIA es su espejo exacto: multiplica por (1+ef), asi que 100% de eficacia contra 100% de
# resistencia devuelve la probabilidad base. Nadie gana la carrera de forma definitiva.
const PROB_TECHO := 0.95     # nunca es SEGURO meter un estado
static var techo: float = PROB_TECHO   # (04/12) SOLO lo cambian las pruebas (a 1.0): miran que el nodo haga lo suyo, no la tirada
const PROB_SUELO_FRAC := 0.05  # ...ni imposible: la resistencia nunca quita mas del 95% de la tirada


# 'id' importa: hay resistencias que solo valen para una FAMILIA (los de piedra aguantan el mazazo
# pero no el veneno). 'atacante' puede ser null (efectos sin dueño: una trampa, un entorno).
static func prob_final(prob_base: float, atacante, objetivo, id: int,
		con_afinidad: bool = true) -> float:
	if prob_base <= 0.0 or objetivo == null:
		return 0.0
	# INMUNE es inmune: binario y por delante de todo (afinidad elemental, inmunidad a medida del
	# bicho, o un estado que lleve encima). Aqui no hay cociente que valga.
	if objetivo.es_inmune(id):
		return 0.0
	# (01/12) Ya no hay decaimiento de control en la tirada: lo que frena encadenar controles son las BARRAS DE CONTROL
	# (Combatant.UMBRAL_CONTROL): la tirada que entra mete cargas, y el estado solo entra al llenarla.
	var ef: float = 0.0
	if atacante != null:
		ef = atacante.eficacia_estados()
		# RUNAS (08/10): el set Ignicion prende mas la Quemadura.
		if id == Id.QUEMADURA and atacante is Combatant:
			prob_base += (atacante as Combatant).runa_ignicion_prob
		# y el set Alcantarilla (30/10) abre mas el Sangrado.
		if id == Id.SANGRADO and atacante is Combatant:
			prob_base += (atacante as Combatant).runa_alcantarilla_prob
	# La resistencia puede ser NEGATIVA (Rayo te hace mas facil de aturdir). Con suelo, para que no
	# se pueda dividir por cero ni por un numero minusculo.
	var re: float = maxf(objetivo.resist_estados(id, con_afinidad), -0.9)
	var p: float = prob_base * (1.0 + maxf(ef, 0.0)) / (1.0 + re)
	return clampf(p, prob_base * PROB_SUELO_FRAC, techo)


# ============================================================
#  FAMILIA DE CONTROL: lo que te quita el turno
# ============================================================
# Los que te impiden JUGAR, no los que te hacen daño o te bajan una stat. Son los unicos que van por BARRA (01/12; antes
# por la escalera de decaimiento): encadenarlos es lo que convertia una pelea de jefe en "dos aturdimientos y a casa"
# (el Rey Slime no llegaba a castear ni su invocacion ni su ola). Ver Combatant.UMBRAL_CONTROL.
#
# El Enraizado NO esta: deja pegar y lanzar hechizos, es control PARCIAL. Si algun dia se le sube a
# control total, entra aqui.
# La PARALISIS (03/11) tambien: resiste como un control y gasta su escalon, pero solo te quita el turno si falla la
# tirada; por eso no lleva is_stun, y una carga solo se corta el turno que la falla (ver Combatant.tick_statuses).
const CONTROL := [Id.ATURDIDO, Id.MIEDO, Id.PARALISIS, Id.DERRIBADO, Id.CONGELADO]   # (01/12) el Derribado y (05/12) el Congelado, tambien por barra

static func es_control(id: int) -> bool:
	return CONTROL.has(id)

# Magnitud EFECTIVA de un StatusApplication segun el aplicador. Si trae magnitud fija
# (>=0) se usa esa; si es Sangrado sin magnitud, escala con el ataque del aplicador
# (con el motion_value del arma invertido, ver sangrado_magnitude); si no, -1 (que
# apply_status traduce al dot_default del catalogo).
# 'objetivo' = a quien se le pone: si acaba de encajar un golpe (Combatant.golpe_de_ahora), el sangrado y el fuego salen
# de ESE golpe, el real (magnitud_del_golpe).
static func app_magnitude(app, applier_atk: float, motion_value: float = 1.0, golpe: float = -1.0, objetivo = null) -> float:
	var m: float = float(app.magnitud)
	if m >= 0.0:
		return m
	var frac: float = float(app.get("fraccion_golpe")) if app.get("fraccion_golpe") != null else -1.0
	var real: float = magnitud_del_golpe(int(app.estado), objetivo, frac)
	if real >= 0.0:
		return real
	if int(app.estado) == Id.SANGRADO:
		return sangrado_magnitude(applier_atk, motion_value)
	return magnitud_por_golpe(int(app.estado), applier_atk, golpe)


# EL SANGRADO Y EL FUEGO DEL GOLPE REAL (10/10): el % (el de la ficha, 'frac' >= 0, o el del catalogo) de lo que el golpe
# que los prende le acaba de quitar a 'objetivo'. -1 si no es de esos o si no viene de un golpe (una pasiva, un charco).
static func magnitud_del_golpe(id: int, objetivo, frac: float = -1.0) -> float:
	if objetivo == null or not objetivo.has_method("golpe_de_ahora"):
		return -1.0
	var base: float = float(objetivo.golpe_de_ahora())
	if base < 0.0:
		return -1.0
	match id:
		Id.SANGRADO: return maxf(base * (frac if frac >= 0.0 else SANGRADO_FRACCION_GOLPE), 0.5)
		Id.QUEMADURA: return maxf(base * (frac if frac >= 0.0 else QUEMADURA_FRACCION), 0.5)
		Id.RESCOLDO: return maxf(base * (frac if frac >= 0.0 else RESCOLDO_FRACCION), 0.5)
	return -1.0


# Para los que no traen StatusApplication (la imbuicion, los refuerzos): del golpe real si lo hay; si no, como siempre.
static func magnitud_de(id: int, applier_atk: float, golpe: float, objetivo, motion_value: float = 1.0) -> float:
	var real: float = magnitud_del_golpe(id, objetivo)
	if real >= 0.0:
		return real
	if id == Id.SANGRADO:
		return sangrado_magnitude(applier_atk, motion_value)
	return magnitud_por_golpe(id, applier_atk, golpe)


# De una lista de instancias: para cada estado "brasas" (Quemadura, Rescoldo), la que ARDE (la mas fuerte). Las demas
# no hacen daño mientras esa siga. La usan los ticks de fuera de combate (el de dentro lo hace Combatant.tick_statuses).
static func brasas_que_arden(insts: Array) -> Dictionary:
	var arde: Dictionary = {}
	for e in insts:
		if e != null and String(e.d.get("stack_mode", "")) == "brasas" 				and (not arde.has(e.id()) or e.magnitude > arde[e.id()].magnitude):
			arde[e.id()] = e
	return arde


# LA QUEMADURA Y EL RESCOLDO (06/10): un % del GOLPE que la prende ('golpe' <= 0 = no hay golpe: del ataque de quien la
# pone). Para cualquier otro estado, -1 (el de su catalogo).
static func magnitud_por_golpe(id: int, applier_atk: float, golpe: float = -1.0) -> float:
	var base: float = golpe if golpe > 0.0 else applier_atk
	if id == Id.QUEMADURA:
		return maxf(base * QUEMADURA_FRACCION, 0.5)
	if id == Id.RESCOLDO:
		return maxf(base * RESCOLDO_FRACCION, 0.5)
	return -1.0

const PLATO_SEGUNDOS := 20.0 * 60.0
# (07/12, el jefe: "20 minutos son 20 minutos, y que se vea bien") LOS PLATOS CUENTAN SEGUNDOS: en un estado de 'tiempo_real'
# los "turns" son SEGUNDOS que quedan, y bajan de uno en uno por el reloj (scripts/core/game/platos_reloj.gd en el mapa,
# combat._tick_platos en la pelea), no a saltos de 5 s.
const PLATO_TURNOS := int(PLATO_SEGUNDOS)

# Catalogo. Cada entrada trae solo los campos que usa (el resto = neutro por defecto,
# ver los get(...) del motor). 'turns' = duracion base por defecto; 'dot' = es DoT;
# 'dot_default' = magnitud por defecto si el aplicador no pasa una (util para dev).
const _TTablaEstados = preload("res://scripts/core/estados/tabla_estados.gd")   # el catalogo
static var _defs: Dictionary = _TTablaEstados.DEFS.merged(preload("res://scripts/core/estados/tabla_estados_vacio.gd").DEFS).merged(preload("res://scripts/core/estados/tabla_estados_minotauro.gd").DEFS)   # (13/12) los del Vacío, aparte


# Definicion (Dictionary) de un estado por su Id.
# ¿Se le puede QUITAR este estado con algo que disipe (12/11)? Las PASIVAS no: son del bicho, no un efecto que lleve
# encima. Cualquier habilidad o magia que algun dia quite buffs (o estados en general) tiene que pasar por aqui.
static func se_puede_disipar(id: int) -> bool:
	return not bool(def(id).get("pasiva", false))



static func def(id: int) -> Dictionary:
	return _defs.get(id, {})


# Lista de todos los Ids del catalogo.
static func all_ids() -> Array:
	return _defs.keys()


# ¿A este estado le CORRE EL RELOJ fuera del combate?
#
# LA REGLA: fuera de la pelea solo se gastan los ESTORBOS y lo que te esta curando. Los BUFFS se
# quedan ÍNTEGROS para el siguiente combate — te has puesto Fortaleza, sales al pasillo y sigues
# teniendo tus 3 turnos de Fortaleza para el bicho de la vuelta de la esquina. Si se gastaran
# andando, un buff de 3 turnos no llegaria vivo ni a la puerta y las habilidades de apoyo solo
# valdrian a mitad de pelea.
#
# Corre fuera si:
#   - es un DEBUFF (veneno, sangrado, lento...): te lo quitas de encima con el tiempo;
#   - CURA vida o maná: la Regeneración sigue goteando (de hecho sale por heal_left);
#   - es de TIEMPO REAL (los platos de cocina): duran 20 minutos de reloj, ese es su sentido;
#   - o lleva 'baja_fuera' a mano (Mojado: no es debuff pero es un estorbo, ver su entrada).
#
# El DEFAULT es CONGELARSE, y eso es a proposito: un estado nuevo que sea un buff se comporta bien
# sin que nadie se acuerde de tocar esta lista. Si el nuevo es un estorbo, se marca 'debuff' — que
# es lo que hay que marcar de todas formas para que limpiar_debuffs se lo lleve.
static func corre_fuera(def_: Dictionary) -> bool:
	if def_.is_empty():
		return true   # sin definicion: que caduque, mejor perderlo que dejarlo eterno
	return bool(def_.get("debuff", false)) \
		or bool(def_.get("heal", false)) \
		or bool(def_.get("mana_heal", false)) \
		or bool(def_.get("tiempo_real", false)) \
		or bool(def_.get("baja_fuera", false))


# ------------------------------------------------------------
#  Instance: un estado ACTIVO sobre un combatiente (magnitud + turnos + stacks).
# ------------------------------------------------------------
class Instance extends RefCounted:
	var d: Dictionary          # definicion (referencia al catalogo)
	var turns: int = 0
	var stacks: int = 1
	var magnitude: float = 0.0  # daño por turno (DoT); la fija QUIEN lo aplica
	# NIVEL del estado de stat (Vulnerable/Debil/Lento): multiplicador propio que SUSTITUYE
	# al del catalogo. 0.0 = usar el del catalogo. Ej: Vulnerable 0.70 = -30% def (el hacha
	# raja mas que el -20% base). Lo pasa QUIEN lo aplica (StatusApplication.mult).
	var mult_override: float = 0.0
	# Solo BUFFS/DEBUFFS de stat (no DoT ni stun): se saltan el PRIMER decremento del tick,
	# para seguir ACTIVOS durante la accion del turno en que se aplican / expiran (si no, un
	# buff de 3 turnos solo se usa en 2). Los DoT aplican daño y se van normal. Ver Combatant.
	var fresh: bool = true
	# TIER del plato: escala el BONUS, no el valor. 1.2 sube un +10% a +12% y un +5% a +6%.
	# Va aparte de mult_override porque un plato toca VARIAS claves a la vez (+10% Fuerza y +5% daño)
	# y el override las aplastaria todas al mismo numero.
	var escala: float = 1.0
	# CARGAS. Lo que le queda por GASTARSE, para los estados que no se miden en turnos sino en veces
	# que se usan (la Escolta: cinco ataques de seguimiento y se acabo, duren lo que duren). 0 = este
	# estado no va por cargas y vive por sus turnos, como todos los demas.
	#
	# Los turnos siguen contando ademas de las cargas: son el tope de arriba para que un estado con
	# cargas sin gastar no se quede puesto la pelea entera.
	var usos: int = 0
	# (26/11) LOS ESTADOS CON NOMBRE PROPIO (los "con_extras" del catalogo): lo que le añaden los nodos del arbol de la
	# habilidad que lo puso (clave -> numero o bool; ver StatusEffects._TInstancias.EXTRAS), QUIEN lo puso y CON QUE habilidad. Los
	# extras viajan (red, guardado) y salen en la ficha; autor y fuente son referencias de esta pelea y no viajan.
	#
	# VARIOS AUTORES (26/11, el jefe: "que se sumen, apuntando a los dos personajes como marcadores, pero que cada uno se lleve
	# solo su parte"): el estado es UNO (lo de todos va una vez), pero cada uno que lo pone queda apuntado en 'autores' con SUS
	# extras y SU habilidad. 'extras' es la SUMA (lo de todos: bool = alguno, numero = el mas fuerte) y lleva "por_autor"
	# (nombre -> sus extras) para la ficha y la red; las partes PERSONALES (StatusEffects._TInstancias.EXTRAS_PERSONALES) se miran por
	# autor (de_autor). 'autor' y 'fuente' = el ultimo que lo puso.
	var extras: Dictionary = {}
	var autor = null
	var fuente = null
	var autores: Array = []   # [{"c": Combatant, "ab": AbilityData, "ex": Dictionary}]
	var vinculo = null   # los que comparten algo con este (Presa facil: los Desjarretados del mismo corte)

	func extra(clave: String, defecto = 0.0):
		return extras.get(clave, defecto)

	# Lo PERSONAL de un autor (el Ojo de duelista solo vale para quien lo puso).
	func de_autor(c, clave: String, defecto = 0.0):
		for a in autores:
			if a["c"] == c:
				return (a["ex"] as Dictionary).get(clave, defecto)
		return defecto

	# Lo pone (o lo renueva) 'c' con 'ab': queda apuntado con sus extras (si ya estaba, se cambian los suyos) y se rehace la suma.
	func sumar_autor(c, ab, ex: Dictionary) -> void:
		autor = c
		fuente = ab
		var hecho := false
		for a in autores:
			if a["c"] == c:
				a["ab"] = ab
				a["ex"] = ex.duplicate()
				hecho = true
		if not hecho:
			autores.append({"c": c, "ab": ab, "ex": ex.duplicate()})
		var suma: Dictionary = {}
		var por: Dictionary = {}
		for a in autores:
			var exa: Dictionary = a["ex"]
			por[str(a["c"].nombre) if a["c"] != null else "?"] = exa.duplicate()
			for k in exa:
				var v = exa[k]
				if v is bool:
					suma[k] = bool(suma.get(k, false)) or v
				elif str(k).begins_with("m_"):   # la fuerza de un stat: la que mas se aleja de x1 (x0,65 en un debuff, x1,10 en un buff)
					var ya: float = float(suma.get(k, 1.0))
					suma[k] = float(v) if absf(float(v) - 1.0) > absf(ya - 1.0) else ya
				elif str(k).begins_with("f_"):   # un plano (+ o -): el que mas pesa, sea del signo que sea
					suma[k] = float(v) if absf(float(v)) > absf(float(suma.get(k, 0.0))) else float(suma.get(k, 0.0))
				else:
					suma[k] = maxf(float(suma.get(k, 0.0)), float(v))
		suma["por_autor"] = por
		extras = suma

	func _init(def_: Dictionary, turns_: int, stacks_: int = 1) -> void:
		d = def_
		turns = turns_
		stacks = stacks_
		usos = int(def_.get("usos", 0))

	# Gasta una carga. Devuelve true si con esta se ha AGOTADO (quien lo llama tiene que quitarlo).
	# Un estado sin cargas nunca se agota por aqui.
	func gastar_uso() -> bool:
		if usos <= 0:
			return false
		usos -= 1
		return usos <= 0

	func id() -> int:
		return int(d.get("id", -1))

	# Daño por turno de este estado (0 si no es DoT). Los stacks escalan el daño segun
	# dot_stack_mult: por defecto 1.0 (cada instancia = magnitud; Sangrado suma varias
	# instancias). Veneno usa 2.0 -> base x 2^(stacks-1) (cada stack "sube de tier").
	func dot_damage() -> float:
		if is_heal() or is_mana_heal():
			return 0.0   # Regeneración: la magnitud es CURA/MANÁ, no daño (ver heal/mana_amount)
		# Solo los que SON DoT ('dot' en el catalogo). (10/10, logs del 09/10) El Vulnerable del Estallido solar y el Débil de
		# la Vorágine llevan magnitud 0,2 en su ficha y quitaban 0,2 por turno como si sangraran.
		if not bool(d.get("dot", false)):
			return 0.0
		var mult: float = float(d.get("dot_stack_mult", 1.0))
		# (30/11, tanda veneno_tramos2) LA 4ª DOSIS del Filo (Dosis cargadas) SUMA una dosis, no duplica: duplicar lo hacia
		# pegar el doble que el resto de caminos. Las 3 primeras, como siempre (x2 cada una).
		if id() == Id.VENENO and stacks > VENENO_MAX_STACKS:
			return magnitude * (pow(mult, float(VENENO_MAX_STACKS - 1)) + float(stacks - VENENO_MAX_STACKS))
		return magnitude * pow(mult, float(maxi(stacks, 1) - 1))

	# CURA de VIDA por turno de este estado (0 si no es de cura). Espejo de dot_damage.
	func is_heal() -> bool: return bool(d.get("heal", false))
	func heal_amount() -> float:
		if not is_heal():
			return 0.0
		var mult: float = float(d.get("dot_stack_mult", 1.0))
		return magnitude * pow(mult, float(maxi(stacks, 1) - 1))

	# MANÁ restaurado por turno de este estado (0 si no es de maná).
	func is_mana_heal() -> bool: return bool(d.get("mana_heal", false))
	func mana_amount() -> float:
		if not is_mana_heal():
			return 0.0
		var mult: float = float(d.get("dot_stack_mult", 1.0))
		return magnitude * pow(mult, float(maxi(stacks, 1) - 1))

	# Multiplicadores de stat (1.0 = neutro). Apilado LINEAL por stacks.
	func atk_mult() -> float: return _stat_mult("atk_mult")
	func def_mult() -> float: return _stat_mult("def_mult")
	func spd_mult() -> float: return _stat_mult("spd_mult")

	# Multiplicador GENERICO de cualquier clave del catalogo, apilado como los de stat. Los tres de
	# arriba (atk/def/spd) tienen metodo propio porque los usa medio motor; este vale para los que
	# no necesitan uno: dmg_taken_mult, heal_recv_mult, aggro_mult...
	func mult_de(clave: String) -> float:
		if not d.has(clave) and not extras.has("m_" + clave):
			return 1.0
		return _stat_mult(clave)

	func _stat_mult(clave: String) -> float:
		var m: float = float(d.get(clave, 1.0))
		if mult_override > 0.0 and d.has(clave):   # nivel propio (solo al stat que modifica)
			m = mult_override
		if extras.has("m_" + clave):   # (26/11) la fuerza de ESE stat que le dio un nodo (Nervio del brazo, de la pierna)
			m = float(extras["m_" + clave])
		return maxf(1.0 + (m - 1.0) * float(stacks) * escala, SUELO_STAT)

	# --- PLATOS ---
	# MULTIPLICADOR DE UNA HABILIDAD BASE ("fuerza", "resistencia", "destreza", "agilidad", "magia").
	# 1.0 = neutro. Sale del sub-dict 'hab_mult' del catalogo y pasa por la misma escala/stacks que
	# el resto, para que el T2 de un plato suba el bonus igual que sube los demas.
	func hab_mult(clave: String) -> float:
		var hm: Dictionary = d.get("hab_mult", {})
		if not hm.has(clave):
			return 1.0
		return 1.0 + (float(hm[clave]) - 1.0) * float(stacks) * escala

	# BONUS ADITIVO de una clave del catalogo (crit_flat, evade_flat, status_resist_flat,
	# mochila_extra). Espejo de _stat_mult pero para lo que SUMA en vez de multiplicar: un +5% de
	# critico no es un x1.05, es cinco puntos porcentuales.
	func flat_de(clave: String) -> float:
		# (27/11) lo que le pone un nodo ("f_<clave>": Mano temblorosa, Buey vigilante...) se SUMA a lo del catalogo
		var de_nodo: float = float(extras.get("f_" + clave, 0.0))
		if not d.has(clave):
			return de_nodo
		return float(d[clave]) * float(stacks) * escala + de_nodo

	# ¿Es un plato de cocina? (para la exclusion mutua y para pintar mm:ss en vez de turnos)
	func familia() -> String: return str(d.get("familia", ""))
	func es_tiempo_real() -> bool: return bool(d.get("tiempo_real", false))

	# Lo que le queda, en mm:ss. Solo para los estados de 'tiempo_real' (platos): un buff de 20
	# minutos en "1200t" no lo lee nadie.
	func tiempo_restante() -> String:
		var seg: int = maxi(0, turns)   # (07/12) son segundos (ver PLATO_TURNOS)
		@warning_ignore("integer_division")
		var mins: int = seg / 60
		return "%d:%02d" % [mins, seg % 60]

	# Lo que le queda, ya formateado segun el tipo de estado ("4t" o "19:32").
	func duracion_texto() -> String:
		# LO QUE DE VERDAD LE QUEDA. Un estado por cargas se acaba cuando se gastan, no cuando se
		# cumple el plazo, asi que enseñar sus turnos seria mentir: la Escolta pondria "30t" y se te
		# iria a la quinta entrada.
		if usos > 0:
			return "x%d" % usos
		# El Enroscado no se va por turnos: dura hasta que te sueltan (CombatTactico). Las PASIVAS no se van nunca.
		if bool(d.get("enrosca", false)) or bool(d.get("pega", false)) or bool(d.get("pasiva", false)) \
				or bool(d.get("de_la_pelea", false)):
			return "∞"
		return tiempo_restante() if es_tiempo_real() else "%dt" % turns

	# Multiplicador BASE del estado de stat (override o catalogo), SIN contar stacks.
	# 1.0 si el estado no modifica stats (DoT/stun). Para el label y comparar niveles.
	func base_stat_mult() -> float:
		for k in ["atk_mult", "def_mult", "spd_mult",
				"dmg_taken_mult", "heal_recv_mult", "aggro_mult", "mdef_mult"]:
			if d.has(k):
				return mult_override if mult_override > 0.0 else float(d.get(k, 1.0))
		return 1.0

	func is_stun() -> bool:
		return bool(d.get("is_stun", false))

	# Multiplicador de la prob. de aturdir que RECIBE el objetivo (RAYO). 1.0 = neutro.
	func stun_prob_mult() -> float:   # (05/12) el que lo pone puede dejarlo mas fuerte: mult_override (Paraiso del mazon)
		return mult_override if mult_override > 0.0 and d.has("stun_prob_mult") else float(d.get("stun_prob_mult", 1.0))

	# True si tener ESTE estado te hace INMUNE al estado 'id' (Mojado -> Quemadura).
	func inmuniza_a(id_estado: int) -> bool:
		return (d.get("inmune", []) as Array).has(id_estado)

	# Estados que este estado APAGA al aplicarse (Mojado apaga la Quemadura).
	func limpia() -> Array:
		return d.get("limpia", [])

	# Texto corto para la UI. DoT: muestra el daño/turno REAL (ya escalado por stacks).
	# Ej "☠12·4t" (veneno x3), "☠x3(12)·4t", "🩸5·3t", "🐌x3·3t", "💫·1t".
	func etiqueta() -> String:
		# CORTO. El chip es un ICONO y un numero, nada mas — como el del Foco arcano, que es el
		# formato que funciona: se lee de un vistazo y no ensancha el bloque. Todo lo demas (el daño
		# por turno, el porcentaje que sube o baja, a que te hace inmune) va al TOOLTIP, que para eso
		# esta: si necesitas el detalle, pasas el raton por encima.
		#
		# Antes ponia cosas como "☠x3(12)·4t" o "🔻x2-25%·3t": tres datos apretados en un chip que
		# nadie lee a media pelea, y el numero que de verdad importa —cuanto le queda— se perdia
		# entre los otros dos.
		var ic: String = str(d.get("icono", "?"))
		var stk: String = "x%d" % stacks if stacks > 1 else ""
		return "%s%s %s" % [ic, stk, duracion_texto()]

	# FICHA COMPLETA del estado (para el tooltip del combate). TODOS los numeros salen de los
	# campos de esta instancia y de su definicion: la 'descripcion' del catalogo es solo
	# SABOR y no repite ni una cifra (si lo hiciera, se quedaria vieja al tocar el balance).
	# 'quien' = el que lo lleva (lo pasa el chip del combate): lo necesitan las pasivas con "texto_portador".
	func resumen(quien = null) -> String:
		var de_un_enemigo: bool = quien != null and bool(quien.es_enemigo)   # (16/12) su Ataque es fisico y magico a la vez
		# Cabecera: icono, nombre y lo que le queda, todo en una linea. Debajo, QUE TE HACE en
		# frases cortas. Nada de parentesis explicando la mecanica por dentro: el tooltip se lee
		# de un vistazo en mitad de un turno, no es documentacion.
		var lineas: PackedStringArray = []
		if usos > 0:
			lineas.append("%s  %s  ·  queda%s %d uso%s" % [
				str(d.get("icono", "?")), str(d.get("nombre", "?")), "" if usos == 1 else "n", usos, "" if usos == 1 else "s"])
		elif es_tiempo_real():
			lineas.append("%s  %s  ·  quedan %s" % [
				str(d.get("icono", "?")), str(d.get("nombre", "?")), tiempo_restante()])
		elif bool(d.get("pasiva", false)):
			lineas.append("%s  %s  ·  pasiva (no se puede disipar)" % [str(d.get("icono", "?")), str(d.get("nombre", "?"))])
		else:
			lineas.append("%s  %s  ·  %d turno%s" % [
				str(d.get("icono", "?")), str(d.get("nombre", "?")), turns, "" if turns == 1 else "s"])

		# QUE LE HACE, con la magnitud REAL de esta instancia (stacks ya dentro). EN TERCERA PERSONA (06/11, pase de
		# textos): el chip lo llevan tambien los enemigos y los compañeros, asi que "Te quita..." mentia en cuanto no
		# eras tu. Como HSR: "reciben un Daño de Rayo con el tiempo... al comienzo de cada turno", "no puede actuar".
		if dot_damage() > 0.0:
			lineas.append("Recibe %s de daño al comienzo de cada turno." % StatusEffects._TTextosEstado.num(dot_damage()))
		if heal_amount() > 0.0:
			lineas.append("Recupera %s de vida al comienzo de cada turno." % StatusEffects._TTextosEstado.num(heal_amount()))
		if mana_amount() > 0.0:
			lineas.append("Recupera %s de maná al comienzo de cada turno." % StatusEffects._TTextosEstado.num(mana_amount()))
		# LOS BONUS, en el formato corto de la guia ("Ataque -20 %"), con la magnitud de ESTA instancia. Salen de la misma
		# tabla que las fichas de habilidades y platos (BONUS_MULT / BONUS_FLAT): asi no se vuelven a separar.
		for clave in (d.get("hab_mult", {}) as Dictionary):
			var pct_h: int = roundi((hab_mult(str(clave)) - 1.0) * 100.0)
			if pct_h != 0:
				lineas.append("%s %+d %%" % [StatusEffects._TTextosEstado.NOMBRE_HABILIDAD.get(clave, str(clave)), pct_h])
		for e in StatusEffects._TTextosEstado.BONUS_MULT:
			if d.has(e[0]) or extras.has("m_" + str(e[0])):
				var pct: int = roundi((mult_de(str(e[0])) - 1.0) * 100.0)
				if pct != 0:
					lineas.append("%s %+d %%" % [StatusEffects._TTextosEstado.etiqueta(e, de_un_enemigo), pct])
		for e in StatusEffects._TTextosEstado.BONUS_FLAT:
			if d.has(e[0]) or extras.has("f_" + str(e[0])):
				var pct_f: int = roundi(flat_de(str(e[0])) * 100.0)
				if pct_f != 0:
					lineas.append("%s %+d %%" % [e[1], pct_f])
		if d.has("mochila_extra"):
			lineas.append("Carga %+d" % roundi(flat_de("mochila_extra")))
		lineas.append_array(StatusEffects._TInstancias.texto_extras(extras))
		if is_stun():
			lineas.append("No puede actuar.")
		if bool(d.get("silencia", false)):
			lineas.append("No puede usar habilidades ni hechizos.")
		if bool(d.get("enraiza", false)):
			lineas.append("No puede atacar ni usar habilidades, pero sí lanzar hechizos.")
		if bool(d.get("enrosca", false)):
			lineas.append("No puede moverse ni hacer nada más que pasar el turno.")
		if bool(d.get("pega", false)):
			lineas.append("Pierde vida en cada turno hasta que se la quitan de encima.")
		if float(d.get("paralisis", 0.0)) > 0.0:
			lineas.append("Al comienzo de cada turno, tiene un %d %% de probabilidad de perderlo." % roundi(float(d["paralisis"]) * 100.0))
		if float(d.get("picor", 0.0)) > 0.0:
			lineas.append("Al comienzo de su turno, pierde un %d %% de la energía que le quede." % roundi(float(d["picor"]) * 100.0))
		# (12/11) LO QUE LE RESTA A LA MAGIA (la Polilla insomne): la magnitud es la parte que se queda fuera, la de su
		# Combatant.resiste_magia (asi el numero sale del dato y no del texto).
		if bool(d.get("menos_magia", false)) and magnitude > 0.0:
			lineas.append("El daño mágico que recibe se reduce en un %d %%." % roundi(magnitude * 100.0))
		# (18/11) LAS PASIVAS DE LA CHUPASIMAS, con los numeros de quien la lleva.
		if bool(d.get("texto_portador", false)) and quien != null:
			lineas.append_array(StatusEffects._TTextosEstado.texto_pasiva_portador(id(), quien))
		if bool(d.get("sin_objetos", false)):
			lineas.append("No puede usar objetos.")
		# (18/11) A OSCURAS (el Chillido de oscuridad del chillon): el farolillo al minimo, y lo que dura fuera.
		if bool(d.get("apaga_luz", false)):
			lineas.append("Su farolillo alumbra lo mínimo.")
			lineas.append("Fuera del combate, dura %s s por cada turno que le quede." % StatusEffects._TTextosEstado.num(float(d.get("seg_fuera", 30.0))))
		# LO QUE ANDA en su turno (el Congelado: 05/11, el jefe, "no tiene descripcion": salia mudo en la ficha).
		if d.has("mov_mult") and float(d["mov_mult"]) < 1.0:
			lineas.append("En su turno, solo recorre un %d %% de la distancia normal." % roundi(float(d["mov_mult"]) * 100.0))
		# ESCOLTA, igual: era un chip mudo.
		if float(d.get("seguimiento_pct", 0.0)) > 0.0:
			lineas.append("Cada vez que ataca el aliado al que escolta, lo acompaña con un golpe al mismo objetivo que inflige un %d %% de su propio Ataque físico como Daño Físico." % roundi(
				float(d["seguimiento_pct"]) * 100.0))
		var stun_m: float = stun_prob_mult()
		if not is_equal_approx(stun_m, 1.0):
			lineas.append("La probabilidad de quedar Aturdido %s en un %d %%." % [
				"aumenta" if stun_m > 1.0 else "se reduce", absi(roundi((stun_m - 1.0) * 100.0))])
		var inm: Array = []
		for id_inm in (d.get("inmune", []) as Array):
			inm.append(str(StatusEffects.def(id_inm).get("nombre", "?")))
		if inm.size() == 1:
			lineas.append("Es inmune %s." % StatusEffects._TTextosEstado.con_articulo(String(inm[0]), true))
		elif inm.size() > 1:
			lineas.append("Es inmune a estos estados: %s y %s." % [", ".join(inm.slice(0, inm.size() - 1)), String(inm[inm.size() - 1])])

		# Stacks: solo el contador, si de verdad apila. El COMO apila es cocina interna.
		var maxs: int = int(d.get("max_stacks", 1))
		if maxs > 1:
			lineas.append("Acumulaciones: %d de %d." % [stacks, maxs])

		# La frase de SABOR ('descripcion' del catalogo) NO se pinta aqui: en mitad de un turno lo
		# que hace falta es saber que te esta pasando, no leerse un parrafo. Se queda en el catalogo
		# para donde tenga sentido (ficha/bestiario), que es donde se lee con calma.
		# SALVO si no ha salido NADA que diga que hace: un estado mudo es peor que un parrafo (05/11, el Congelado). Un
		# estado nuevo con una mecanica que aqui no se traduce dice al menos su frase del catalogo.
		var dice_algo: bool = lineas.size() > (2 if maxs > 1 else 1)
		if not dice_algo and str(d.get("descripcion", "")) != "":
			lineas.insert(1, str(d["descripcion"]))
		return "\n".join(lineas)
