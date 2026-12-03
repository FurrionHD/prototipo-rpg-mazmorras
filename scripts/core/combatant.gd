# ============================================================
#  combatant.gd
#  Representa a UN combatiente dentro de una batalla (jugador o enemigo).
#  Junta: nombre, nivel, habilidades (Abilities) y stats base, y a partir
#  de ahi calcula sus valores reales (ataque, defensa, velocidad, vida).
#  No es un nodo: es un objeto ligero que usa el motor de combate.
# ============================================================

extends RefCounted
class_name Combatant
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

# Carga 'cals' de 'md'. Lo que quedara cargado de antes no se pierde: vuelve a la bolsa al acabar.
func cargar_municion(md: MunicionData, cals: Array) -> void:
	if municion != null:
		for cal in municion_cals:
			municion_devolver.append([municion, int(cal)])
	municion = md if not cals.is_empty() else null
	municion_cals = cals.duplicate()

func municion_quedan() -> int:
	return municion_cals.size() if municion != null else 0

# Gasta UNA cargada (la siguiente). {} si no queda ninguna: entonces se dispara la normal.
func disparar_municion() -> Dictionary:
	if municion == null or municion_cals.is_empty():
		return {}
	var tiro: Dictionary = {"md": municion, "cal": int(municion_cals.pop_front())}
	if municion_cals.is_empty():
		municion = null
	return tiro

# LO QUE SE QUEDA PUESTO para la pelea siguiente (PersonajeData.municion_cargada): {} si no queda nada.
func municion_cargada_dict() -> Dictionary:
	if municion == null or municion_cals.is_empty():
		return {}
	return {"ruta": String(municion.resource_path), "cals": municion_cals.duplicate()}

# Y su vuelta al empezar la pelea (Game.ficha.crear_player_combatant), solo si es de esta arma.
func poner_municion_de_ficha(d: Dictionary, arma: int) -> void:
	if d.is_empty():
		return
	var md: MunicionData = load(String(d.get("ruta", ""))) as MunicionData
	if md == null or md.arma != arma or (d.get("cals", []) as Array).is_empty():
		return
	municion = md
	municion_cals = (d.get("cals", []) as Array).duplicate()

# Lo que vuelve a la bolsa al acabar: lo cargado sin disparar y lo que se quito cargando otra.
func municion_sin_disparar() -> Array:
	var out: Array = municion_devolver.duplicate()
	if municion != null:
		for cal in municion_cals:
			out.append([municion, int(cal)])
	return out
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

# ---- EL ARBOL DEL BASICO EN LA PELEA (23/11, basico_arbol.gd) ----
# Lo de la mano ACTIVA (Game.ficha._hand_from -> "arbol"): {"tipo", "dano", "energia", "mana_extra", "marca", "fac" {id: valor},
# "rangos" {id: rango}}. Vacio en los enemigos y con los puños.
func arbol_mano() -> Dictionary:
	return hands[_hand_idx].get("arbol", {}) if hands.size() > 0 else {}

# El valor de una facultad en la mano activa (0 = no la tiene).
func fac(id: String) -> float:
	return float((arbol_mano().get("fac", {}) as Dictionary).get(id, 0.0))

# (30/11) LAS FACULTADES DEL BOTON DEFENDER (arbol del basico del escudo): id -> valor a su rango (0 = no la tiene). Son
# del loadout, no de la mano. fac_escudo_tipo = BasicoArbol.tipo_escudo(tamaño), -1 sin escudo (para sus parametros).
var fac_escudo: Dictionary = {}
var fac_escudo_tipo: int = -1

func fac_e(id: String) -> float:
	return float(fac_escudo.get(id, 0.0))

var fac_escudo_rangos: Dictionary = {}
# La capa de los nodos de escudo para el escudo que lleva (0 sin escudo): ShieldData.CAPA_NODO por su tamaño.
func capa_escudo_nodo() -> float:
	if fac_escudo_tipo < 0:
		return 0.0
	return float(ShieldData.CAPA_NODO[clampi(fac_escudo_tipo - BasicoArbol.ESCUDO_TIPO, 0, 2)])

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

func plantado_por_muro() -> bool:
	if muro_inamovible and proteger_turnos > 0:
		return true
	# (03/12) AFIANZAR (Perno de impacto) y ECHAR RAICES (Recarga rapida): la ballesta plantada.
	if afianzado or (quieto_turno == 1 and bool(nido("nido_raices", false))):
		return true
	# (01/12) EL MURO NO CEDE (Muro de aliados, la maza): los protegidos tampoco se mueven ni se retrasan.
	var bal = get_status(StatusEffects.Id.BALUARTE)
	return bal != null and bool(bal.extra("muro_no_cede", false))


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

# Lo que lleva de la Recarga rapida en su Presteza.
func nido(clave: String, defecto = 0.0):
	var pr = get_status(StatusEffects.Id.PRESTEZA)
	return pr.extra(clave, defecto) if pr != null else defecto

# Lo que pegan de mas sus disparos por CADA VEZ MAS FIRME.
func mult_firme() -> float:
	if not a_distancia or firme_turnos <= 0 or quieto_turno != 1:
		return 1.0
	return 1.0 + float(nido("nido_firme")) * float(mini(firme_turnos, AbilityData.FIRME_TOPE))


# (01/12) GRITO DE GUERRA (Grito de aliento): con su Fortaleza, sus golpes aturden este tanto mas (probabilidad base).
func aturdir_de_estados() -> float:
	var f = get_status(StatusEffects.Id.FORTALEZA)
	return float(f.extra("grito_guerra", 0.0)) if f != null else 0.0


# (01/12) REBOTAR EL GOLPE (Aplastamiento): cubierto tras usarla, al que te pega y se lo paras, este % menos de barra.
var rebota_cubierto: float = 0.0
# (01/12) AQUI ESTOY YO (Grito de aliento): te eligen x aggro_extra durante aggro_extra_turnos turnos tuyos.
var aggro_extra: float = 0.0
var aggro_extra_turnos: int = 0

# (30/11) PLANTADO EN CARNE (Guardia de carne): ni empujones ni retrasos.
func carne_plantado() -> bool:
	var g = get_status(StatusEffects.Id.GUARDIA_CARNE)
	return g != null and bool(g.extra("carne_plantado", false))

# LA CAPA DE LAS FACULTADES contra un golpe que te llega (StatsMath, defendiendo o no): x lo que dejan pasar. Gasta lo que se
# gasta (la carga de anular, una de coraza). 'defendiendo' = el golpe se resuelve con tu guardia arriba.
func fac_capas_golpe(defendiendo: bool) -> float:
	var f: float = 1.0 - clampf(fac_capa_lado, 0.0, 1.0)
	# (01/12) CAPA DEL MURO (Muro de aliados): los protegidos, su capa mientras dure el Baluarte.
	var bal = get_status(StatusEffects.Id.BALUARTE)
	if bal != null and float(bal.extra("muro_capa", 0.0)) > 0.0:
		f *= 1.0 - clampf(float(bal.extra("muro_capa", 0.0)), 0.0, 1.0)
	# (30/11) AL ABRIGO (Cobertura): las cargas; cada golpe gasta una con su capa (Carga que anima, Ultima carga)
	var ab_g = get_status(StatusEffects.Id.AL_ABRIGO)
	if ab_g != null and int(ab_g.extra("abrigo_cargas", 0)) > 0:
		var n_c: int = int(ab_g.extra("abrigo_cargas", 0)) - 1
		ab_g.extras["abrigo_cargas"] = n_c
		f *= 1.0 - clampf(float(ab_g.extra("abrigo_capa", 0.0)), 0.0, 1.0)
		if float(ab_g.extra("abrigo_anima")) > 0.0:
			regen_energy(float(ab_g.extra("abrigo_anima")) * max_energy)
		if n_c <= 0 and float(ab_g.extra("abrigo_ultima")) > 0.0:
			heal(float(ab_g.extra("abrigo_ultima")) * max_hp)
	# (30/11) CARNE DE GUARDIA: defendiendo (con cualquier guardia) con la Guardia de carne puesta, la capa de su escudo.
	if defendiendo:
		var g = get_status(StatusEffects.Id.GUARDIA_CARNE)
		if g != null and bool(g.extra("carne_capa", false)):
			f *= 1.0 - capa_escudo_nodo()
	if not (defendiendo and defiende_boton):
		return f
	if fac_anula_lista:
		fac_anula_lista = false
		fac_anula_espera = int(fac_e_param("cargas_anulan", "espera"))
		f *= 1.0 - fac_e("cargas_anulan")
	if fac_coraza_cargas > 0:
		fac_coraza_cargas -= 1
		f *= 1.0 - fac_e("coraza_cargas")
	return f

# Al empezar tu turno: lo del boton Defender se acaba (la espera de anular baja 1).
func fac_al_empezar_turno() -> void:
	if fac_anula_espera > 0:
		fac_anula_espera -= 1
	defiende_boton = false
	if crit_siguiente_vivo:   # (Leer el golpe) ya ha tenido su turno
		crit_siguiente = 0.0
		crit_siguiente_vivo = false
	elif crit_siguiente > 0.0:
		crit_siguiente_vivo = true
	guardia_recupera = 0.0
	guardia_recupera_quedan = 0
	rebota_cubierto = 0.0
	fac_coraza_cargas = 0
	fac_anula_lista = false
	fac_resist_def = 0.0
	fac_castigados.clear()
	prov_castigados.clear()
	for al in fac_cubiertos:
		if is_instance_valid(al):
			(al as Combatant).fac_capa_lado = 0.0
	fac_cubiertos.clear()

# Un parametro fijo (o por rango) de una facultad del escudo: BasicoArbol.param con su rango.
func fac_e_param(id: String, clave: String) -> float:
	if fac_escudo_tipo < 0:
		return 0.0
	return BasicoArbol.param(fac_escudo_tipo, fac_escudo_rangos, id, clave)

func fac_rangos() -> Dictionary:
	return arbol_mano().get("rangos", {})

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
var fac_mixta_n: int = 0              # ballesta (Carga mixta): disparos desde el ultimo gasto del segundo virote
# EN EL QUE LAS RECIBE (el enemigo):
var marca_basico_n: int = 0           # baston/varita: marcas puestas (hasta BasicoArbol.MARCA_TOPE)
var marca_basico_valor: float = 0.0   # lo que vale cada una (+5 % baston, +2,5 % varita: la mas alta)
var rompe_armadura_n: int = 0         # hacha (Rompearmadura): cargas de -defensa
var rompe_armadura_valor: float = 0.0
var rompe_armadura_turnos: int = 0

func fac_lista(id: String) -> bool:
	return fac(id) > 0.0 and int(fac_enf.get(id, 0)) <= 0

func fac_enfriar(id: String, turnos: int) -> void:
	if turnos > 0:
		fac_enf[id] = turnos + 1   # +1: se descuenta al empezar tu proximo turno, y quiero 'turnos' turnos enteros sin ella

# Al EMPEZAR cada turno tuyo: corren los enfriamientos y se cae lo que solo dura "hasta tu turno".
func fac_turno() -> void:
	for k in fac_enf.keys():
		fac_enf[k] = int(fac_enf[k]) - 1
		if int(fac_enf[k]) <= 0:
			fac_enf.erase(k)
	fac_cubierto = 0.0
	fac_golpeado_antes = fac_golpeado
	fac_golpeado = false
	fac_sed_turno = 0.0
	if rompe_armadura_turnos > 0:
		rompe_armadura_turnos -= 1
		if rompe_armadura_turnos <= 0:
			rompe_armadura_n = 0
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

# LO QUE TRAE EL VELO DE HUMO DE DESAPARECER (24/11, su arbol; 26/11 dentro de su estado con nombre): "esquiva" (Pies en la
# niebla), "energia" (Recarga en las sombras: % de su energia maxima al empezar cada turno) y "golpe" (Salir de las sombras: su
# primer ataque oculto pega este % de mas y le quita el velo). 0 sin el Velo.
func sigilo(que: String) -> float:
	var v = get_status(StatusEffects.Id.VELO_HUMO)
	return float(v.extra("sig_" + que)) if v != null else 0.0


# ¿ESTA OCULTO? (26/11) El Sigilo y los estados que cuentan como el ("oculta": el Velo de humo de Desaparecer).
func en_sigilo() -> bool:
	for e in statuses:
		if bool(e.d.get("oculta", false)):
			return true
	return false


# Le quita todo lo que le oculta (pegar desde las sombras, Orden de ataque...).
func quitar_sigilo() -> void:
	for id_s in [StatusEffects.Id.SIGILO, StatusEffects.Id.VELO_HUMO]:
		if has_status(id_s):
			quitar_estado(id_s)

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

# --- FOCO ARCANO (Canalización reworkeada, KAN-56/57) ---
# Cargas que amplifican tus HECHIZOS: cada hechizo OFENSIVO que lanzas gasta 1 y pega
# +FOCO_BONUS. No expiran por turnos (aguantan el canto largo); se resetean por combate.
var foco_cargas: int = 0
const FOCO_BONUS := 0.30   # +30% de daño al hechizo con carga de Foco arcano

# Multiplicador de daño del hechizo por Foco arcano: 1+FOCO_BONUS si tienes carga (la GASTA),
# 1.0 si no. Lo llama combat.gd al disparar un hechizo OFENSIVO (los de buff/debuff no gastan).
func consumir_foco() -> float:
	if foco_cargas > 0:
		foco_cargas -= 1
		return 1.0 + FOCO_BONUS
	return 1.0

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

# En rabia: vivo y por debajo de su umbral de vida. Sale de la vida, que ya viaja al espejo: lo ven igual todas las
# pantallas sin mandar nada. (No vuelve atras aunque se cure: el umbral lo cruza la vida, y curarse por encima es raro;
# si pasa, se le pasa la rabia.)
func en_rabia() -> bool:
	return rabia_umbral > 0.0 and is_alive() and max_hp > 0.0 and current_hp / max_hp < rabia_umbral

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

# EN EL AIRE (la gargola cargando su Picado, 30/09): los golpes cuerpo a cuerpo de los tuyos no le llegan; la magia (y
# las armas a distancia, cuando las haya) si. Lo marca la habilidad que carga (AbilityData.eleva).
func volando() -> bool:
	return charging != null and charging.eleva

# VUELA SIEMPRE (05/11, polilla y chillon): el cuerpo a cuerpo les llega igual (eso es volando()), pero el viento les da de lleno.
var vuela: bool = false

func en_el_aire() -> bool:
	return vuela or volando()
var al_ser_golpeado_texto: String = ""

# LA TABLA DE AMENAZA de este enemigo (30/09, como en el WoW): cuanta le ha generado cada uno de los tuyos
# (Combatant -> float). La sube el daño que le hacen (Pantalla._apuntar_dano), las curas (a todos, la mitad y
# repartida) y la Provocacion (te pone arriba); se enfria al empezar cada turno suyo. La lee su reparto de objetivo
# (CombatObjetivos._peso_aggro). Solo la lleva quien resuelve la pelea (y se guarda con ella: CombatEspejo._volatil).
var amenaza: Dictionary = {}
# Cuanta amenaza genera ESTE (si es de los tuyos) por cada punto que pega o cura: la del escudo que lleve
# (ShieldData.amenaza_mult: 2,5 / 3,25 / 4), 1 sin escudo. Lo pone Game al montar su combatiente.
var amenaza_gen: float = 1.0
const AMENAZA_ENFRIA := 0.8

func sumar_amenaza(quien: Combatant, cant: float) -> void:
	if quien == null or cant <= 0.0:
		return
	amenaza[quien] = float(amenaza.get(quien, 0.0)) + cant


func enfriar_amenaza() -> void:
	for k in amenaza.keys():
		amenaza[k] = float(amenaza[k]) * AMENAZA_ENFRIA


# Quien va el primero en su tabla (null si nadie le ha hecho nada todavia).
func primero_en_amenaza() -> Combatant:
	var mejor: Combatant = null
	var v: float = 0.0
	for k in amenaza.keys():
		if is_instance_valid(k) and (k as Combatant).is_alive() and float(amenaza[k]) > v:
			v = float(amenaza[k])
			mejor = k
	return mejor

# LE HA ENTRADO un golpe o un hechizo de 'elem' (StatsMath, en los dos caminos): lo que le hace a sus pasivas.
# Le quita una carga (aturdirla, asustarla, retrasarla; y el agua a la de fuego). Sin tope: a cada una que le entre.
func frenar_carga() -> void:
	if cargas > 0:
		cargas -= 1
		print("[cargas] %s pierde una carga -> %d/%d" % [nombre, cargas, carga_tope])


func recibe_elemento(elem: int) -> void:
	marcar_regen_cortada(elem)
	# BARRO COCIDO: el agua le deshace lo endurecido y le deja blando; el fuego lo cuece (se endurece solo).
	if ablanda_elem != 0 and elem == ablanda_elem:
		if has_status(StatusEffects.Id.FORTALEZA):
			quitar_estado(StatusEffects.Id.FORTALEZA)
		ablandado = ablanda_turnos
		cocido = 0
	elif cuece_elem != 0 and elem == cuece_elem:
		apply_status(StatusEffects.Id.FORTALEZA, ablanda_turnos)
		cocido = ablanda_turnos
		ablandado = 0


# LO QUE RECIBE DE MAS O DE MENOS por sus pasivas (sobre el daño ya mitigado, golpes y hechizos): blando, o posada.
func mult_pasiva_recibido() -> float:
	var m: float = 1.0
	if ablandado > 0:
		m *= ablanda_mult
	elif cocido > 0:
		m *= cuece_mult
	# (En el aire, cargando el Picado, NO esta posada: no se ha movido de sitio, pero ya no es piedra.)
	if posada_mult != 1.0 and posada and not volando():
		m *= posada_mult
	# (18/11) EL RACIMO de la Piña negra: menos de TODO el daño, golpes y hechizos.
	if racimo_reduce > 0.0:
		m *= 1.0 - racimo_ahora()
	return m


# Le ha entrado un golpe o un hechizo de 'elem': si es el que le corta la regeneracion, se queda sin ella.
func marcar_regen_cortada(elem: int) -> void:
	if regen_turno > 0.0 and regen_corta_elem != 0 and elem == regen_corta_elem:
		regen_cortada = regen_corta_turnos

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


# La Esquiva de mas en LUNA NUEVA del set (StatsMath, como un buff de esquiva).
func luna_esquiva() -> float:
	return runa_luna_esq if runa_luna and fase_luna == FASE_NUEVA else 0.0


# El daño magico de mas en LUNA LLENA del set (StatsMath, el de los hechizos). El del Cazador va por su lado.
func mult_luna_magia_runa() -> float:
	return 1.0 + luna_magia if runa_luna and fase_luna == FASE_LLENA else 1.0


# ¿Recita dos frases este turno? (LUNA LLENA del set)
func luna_dos_frases() -> bool:
	return runa_luna and fase_luna == FASE_LLENA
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
# acabar la accion: combat._tras_accion_jugador_varios suelta el bicho).
# LAS CARGAS (03/11, las arañas mutantes, ver MutacionData): quien lleva la pelea las suma y suelta el estallido.
var cargas: int = 0
var carga_tope: int = 0
var carga_elemento: int = -1
var carga_estallido: AbilityData = null
# EL CAPULLO DE CENIZA (03/11): a quien tiene dentro y quien lo ha tejido. Con madre = es un capullo: no juega turnos.
var capullo_presa: Combatant = null
var capullo_madre: Combatant = null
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

# Los tramos de rabia que lleva ahora (sale de la vida, que ya viaja al espejo: lo ven igual todas las maquinas).
func rabia_tramos() -> int:
	if rabia_tramo <= 0.0 or max_hp <= 0.0 or not is_alive():
		return 0
	return mini(rabia_tramos_max, floori((1.0 - current_hp / max_hp) / rabia_tramo + 0.0001))

# Lo que le suma la rabia por tramos a su ataque y a su velocidad (1 = nada).
func mult_rabia_tramos() -> float:
	return 1.0 + rabia_por_tramo * float(rabia_tramos())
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

# Multiplicador de daño del jugador CONTRA un objetivo de familia `fam` (1.0 si no hay slayer).
func mult_vs(fam: int) -> float:
	return float(mult_vs_familia.get(fam, 1.0))

# Multiplicador de daño que ESTE combatiente encaja de un atacante de familia `fam` (1.0 por defecto).
func mult_from(fam: int) -> float:
	return float(mult_from_familia.get(fam, 1.0))

# Reduccion de daño DIRECTO por el sequito: por cada OTRO slime vivo del roster, un escalon, hasta
# el tope. 0 para todos salvo el Rey (que trae sequito_reduccion_por_slime > 0). Se recalcula aqui
# cada vez, asi que refleja los slimes vivos AHORA (matar al sequito baja el escudo al momento).
func _reduccion_sequito() -> float:
	if sequito_reduccion_por_slime <= 0.0:
		return 0.0
	var n: int = 0
	for e in battle_enemies:
		if e != self and e.es_slime and e.is_alive():
			n += 1
	return minf(sequito_reduccion_max, float(n) * sequito_reduccion_por_slime)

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


# Un golpe de 'elem' GASTA los estados que lo amplificaban: el rayo evapora el Mojado al
# caer sobre el. Si no, una sola tirada afortunada (mojas en el golpe 1) cobraria el x1.5 en
# TODOS los rayos que vinieran detras; asi cada amplificacion se cobra UNA vez y hay que
# volver a mojar. Es generico: no sabe nada de Mojado ni de Rayo, solo lee la tabla
# AMPLIFICA_POR_ESTADO. Devuelve los nombres de los estados gastados (para el log).
func consumir_amplificadores(elem: int) -> Array:
	var gastados: Array = []
	for i in range(statuses.size() - 1, -1, -1):
		var e = statuses[i]
		var tabla: Dictionary = Elementos.AMPLIFICA_POR_ESTADO.get(e.id(), {})
		if float(tabla.get(elem, 1.0)) != 1.0:
			gastados.append(String(e.d.get("nombre", "?")))
			statuses.remove_at(i)
	return gastados


# True si este combatiente NO puede recibir el estado 'id'. Tres vias:
#  - inmunidad a medida (inmune_estados): un minotauro peludo inmune a algo sin ser de ese elemento.
#  - su AFINIDAD elemental: un ser de fuego no se quema.
#  - un ESTADO que lleve encima: si estas Mojado no puedes arder.
func es_inmune(id: int) -> bool:
	if inmune_estados.has(id) or Elementos.inmunidades_de(elemento).has(id):
		return true
	# (27/11, espada larga) FIRMES (Voto de guardia): con su Juramento, no se queda Aturdido.
	if id == StatusEffects.Id.ATURDIDO:
		var jur = get_status(StatusEffects.Id.JURAMENTO)
		if jur != null and bool(jur.extra("firmes", false)):
			return true
	# (18/11) ECOLOCALIZACION (5 piezas): ni Cegado ni A oscuras.
	if runa_eco and (id == StatusEffects.Id.CEGUERA or id == StatusEffects.Id.A_OSCURAS):
		return true
	# Las arañas mutantes: la Tejedora no se quema (y la Tormentosa, de rayo, ya lo tiene por su elemento).
	if carga_elemento == Elementos.Elemento.FUEGO and id == StatusEffects.Id.QUEMADURA:
		return true
	# (01/12) SIN MIEDO (Grito de aliento): con su Fortaleza, el Miedo no le entra.
	if id == StatusEffects.Id.MIEDO:
		var fz = get_status(StatusEffects.Id.FORTALEZA)
		if fz != null and bool(fz.extra("grito_sin_miedo", false)):
			return true
	for e in statuses:
		if e.inmuniza_a(id):
			return true
	return false


# ¿Es la AFINIDAD (y solo ella) la que te libra de este estado? Separado de es_inmune porque la
# imbuicion de CUERPO se cobra una carga cuando te salva, y las otras dos vias (inmunidad a medida
# del bicho, o un estado que lleves encima) no son suyas y no deben gastarle nada.
func inmune_por_afinidad(id: int) -> bool:
	return Elementos.inmunidades_de(elemento).has(id) and not inmune_estados.has(id)


# ¿Mi AFINIDAD recorta el daño de este elemento? (el x0.8 del manto). Mira solo el perfil de la
# afinidad, no resist_elemental ni los estados: es para saber si le toca pagar al manto.
func resiste_por_afinidad(elem: int) -> bool:
	if elemento == Elementos.Elemento.NINGUNO or elem == Elementos.Elemento.NINGUNO:
		return false
	return Elementos.mult_afinidad_pura(elemento, elem) < 1.0


# Imbuye el arma (cuerpo = false) o el CUERPO (cuerpo = true) con un elemento.
func aplicar_imbue(elem: int, pct: float, usos: int, cuerpo: bool,
		estado: int = -1, prob: float = 0.0,
		intensidad: float = Elementos.INTENSIDAD_IMBUIDO,
		prob_doble: float = 0.0, por_destreza: bool = false,
		spd_mult: float = 1.0, prisma: bool = false, tope: int = -1, reparto: Array = [],
		extra_estado: int = -1, extra_prob: float = 0.0) -> void:
	imbue_elemento = elem
	# (24/11) lo del arbol del Filo, a lo normal: si lo pone el Filo, lo vuelve a fijar justo despues
	imbue_veneno_nivel = 0
	imbue_fuerza = 1.0
	imbue_acido = 0.0
	imbue_con_sangre = 0.0
	imbue_revienta = false
	imbue_senal = 0.0
	imbue_aviva = false
	imbue_extra_estado = extra_estado
	imbue_extra_prob = extra_prob
	imbue_prisma = prisma
	imbue_tope = tope
	imbue_reparto = reparto.duplicate()
	imbue_pct = pct
	imbue_usos = maxi(1, usos)
	imbue_cuerpo = cuerpo
	imbue_estado = estado
	imbue_prob = prob
	imbue_prob_doble = prob_doble
	imbue_por_destreza = por_destreza
	imbue_def_gastada = false
	imbue_spd_mult = maxf(0.01, spd_mult)
	# La afinidad ANTERIOR se limpia SIEMPRE, aunque la nueva sea de arma. Antes solo se tocaba
	# cuando la nueva era de cuerpo, asi que ponerse un Filo encima de un Manto dejaba la afinidad
	# del Manto pegada -- y al agotarse el Filo tampoco se limpiaba (imbue_cuerpo ya era false):
	# resistencias e inmunidades gratis el resto del combate.
	elemento = Elementos.Elemento.NINGUNO
	elemento_intensidad = Elementos.INTENSIDAD_PURA
	if cuerpo:
		# Afinidad: resistencias/debilidades/inmunidades por la tabla, pero en la franja
		# SUAVE del imbuido (no eres el elemento, te lo has puesto encima).
		elemento = elem
		elemento_intensidad = intensidad


# EL SORTEO DEL PRISMATICO: otro elemento de los cinco para el golpe que va a salir (o a entrar). En un
# manto, la afinidad cambia con el. Lo llama quien resuelve (StatsMath al pegar, Elementos al recibir).
func rodar_prisma() -> void:
	if not imbue_prisma or imbue_usos <= 0:
		return
	var e: int = Elementos.AZAR_MAGIA[randi() % Elementos.AZAR_MAGIA.size()]
	imbue_elemento = e
	# Y deja el ESTADO de ese elemento (03/10, su decision), como los mantos de uno solo.
	imbue_estado = int(Elementos.ESTADO_DE_IMBUIR.get(e, -1))
	if imbue_cuerpo:
		elemento = e


# GASTO DEFENSIVO de la imbuicion de CUERPO: se cobra una carga cuando la afinidad te ha servido de
# algo (te libra de un estado, de un aturdimiento, o te recorta el daño de su elemento).
#
# Tope de UNA por accion enemiga: si el mismo ataque te salva de un estado Y te pega con el
# elemento, se cobra una sola. La bandera la limpia el combate al empezar cada accion de enemigo
# (ver _abrir_turno_enemigo), asi que todos los golpes de esa accion comparten carga.
func gastar_imbue_defensiva() -> bool:
	if not imbue_cuerpo or imbue_usos <= 0 or imbue_def_gastada:
		return false
	imbue_def_gastada = true
	return consumir_imbue()


# ¿Lleva imbuicion puesta? Hay DOS clases y la segunda no tiene elemento: el Filo emponzoñado (el
# veneno de la daga) va con elemento NINGUNO y solo mete ESTADO. Preguntar solo por el elemento la
# dejaba fuera — el mismo error que ya se arreglo una vez en Game.estados_mapa.guardar_imbue_en_ficha, que aqui
# hacia que el chip no saliera nunca: envenenabas el arma y no habia forma de saber si seguia puesta.
func tiene_imbue() -> bool:
	return imbue_usos > 0 and (imbue_elemento != Elementos.Elemento.NINGUNO or imbue_estado >= 0)


# Etiqueta de la IMBUICION activa para el HUD ("" si no hay ninguna). DERIVADA de los campos:
# el icono dice si es de ARMA (🗡) o de CUERPO (🛡), y detras van el elemento (o el ESTADO, si es de
# las que no llevan), el bonus y los ATAQUES que le quedan. Ej: "🗡💧Agua +30%·4 ataques".
func imbue_etiqueta() -> String:
	if not tiene_imbue():
		return ""
	# CORTO: los dos iconos (donde va puesta y de que es) y las cargas que quedan. El nombre, el
	# porcentaje y la explicacion van al TOOLTIP. Antes ponia "🗡☠Veneno·3 ataques", que al lado del
	# chip del Foco ("🔮x2") era un parrafo — y no decia nada que el icono no dijera ya.
	var mano: String = "🛡" if imbue_cuerpo else "🗡"
	var que: String = Elementos.icono(imbue_elemento) if imbue_elemento != Elementos.Elemento.NINGUNO \
		else str(StatusEffects.def(imbue_estado).get("icono", ""))
	return "%s%sx%d" % [mano, que, imbue_usos]


# FICHA de la imbuicion activa, para el tooltip del combate ("" si no hay ninguna). Todos los
# numeros salen de los campos, como en StatusEffects.Instance.resumen().
func imbue_resumen() -> String:
	if not tiene_imbue():
		return ""
	var lineas: PackedStringArray = []
	if imbue_elemento == Elementos.Elemento.NINGUNO:
		# La que no lleva elemento (Filo emponzoñado): su cabecera es el ESTADO, no un elemento.
		var dn: String = str(StatusEffects.def(imbue_estado).get("nombre", "?"))
		lineas.append("%s Arma emponzoñada (%s)" % [
			str(StatusEffects.def(imbue_estado).get("icono", "")), dn])
		lineas.append("Cada golpe que acierta tiene un %d %% de probabilidad base de causar %s." % [
			roundi(imbue_prob * 100.0), dn])
		if not imbue_reparto.is_empty():
			lineas.append("Al causarlo, suma %s (según el tier del arma)." % AbilityData.texto_reparto(imbue_reparto))
		if imbue_tope >= 0:
			lineas.append("Hasta un máximo de %d acumulaciones." % imbue_tope)
		if imbue_extra_estado >= 0:
			lineas.append(_texto_extra())
		lineas.append("Quedan %d ataque%s. Se gasta al atacar, no cuando pasan los turnos." % [
			imbue_usos, "" if imbue_usos == 1 else "s"])
		return "\n".join(lineas)
	var elem: String = Elementos.nombre(imbue_elemento)
	lineas.append("%s Imbuición de %s (%s)" % [
		Elementos.icono(imbue_elemento), elem, "cuerpo" if imbue_cuerpo else "arma"])
	# (06/11, pase de textos) en tercera persona: el chip lo llevan tambien los compañeros.
	# (17/11, repaso) La porcion imbuida sale del Ataque y es MAGICA (StatsMath.resolve_attack), con el numero de quien la lleva.
	lineas.append("Cada golpe inflige además %s." % AbilityData.cuanto_txt(imbue_pct, atk(), "de su Ataque",
		"como Daño Mágico de %s" % elem))
	if imbue_cuerpo:
		lineas.append(_texto_afinidad_imbue())
	if imbue_estado >= 0 and imbue_prob > 0.0:
		# El prismatico cambia de estado con el elemento: nombrar el del ultimo golpe seria mentir.
		var deja: String = "el estado del elemento que salga" if imbue_prisma \
			else str(StatusEffects.def(imbue_estado).get("nombre", "?"))
		lineas.append("Cada golpe que acierta tiene un %d %% de probabilidad base de causar %s." % [
			roundi(imbue_prob * 100.0), deja])
	if imbue_extra_estado >= 0:
		lineas.append(_texto_extra())
	if imbue_spd_mult > 1.0:
		lineas.append("Velocidad +%d %%" % roundi((imbue_spd_mult - 1.0) * 100.0))
	# Se gasta por ATAQUE, no por turno: es la diferencia que hay que entender para no
	# fundirsela recitando un conjuro largo.
	lineas.append("Quedan %d ataque%s. Se gasta al atacar, no cuando pasan los turnos." % [
		imbue_usos, "" if imbue_usos == 1 else "s"])
	return "\n".join(lineas)


func _texto_extra() -> String:
	return "Cuando lo causa, tiene además un %d %% de probabilidad base de causar %s." % [roundi(imbue_extra_prob * 100.0),
		str(StatusEffects.def(imbue_extra_estado).get("nombre", "?"))]


# LA AFINIDAD DEL CUERPO IMBUIDO, con sus numeros (06/11): lo mismo que dice la ficha del Manto (SpellData._texto_afinidad),
# pero con la intensidad que lleva puesta ESTE combatiente. El prismatico cambia de elemento en cada golpe.
func _texto_afinidad_imbue() -> String:
	if imbue_prisma:
		return "En cada golpe que recibe, se defiende como el elemento que salga."
	var menos: Array = []
	var mas: Array = []
	var perfil: Dictionary = Elementos.PERFIL_DEFECTO.get(imbue_elemento, {})
	for e in perfil:
		var m: float = Elementos.escalar_intensidad(float(perfil[e]), elemento_intensidad)
		var txt: String = "un %d %% %s de Daño de %s" % [absi(roundi((1.0 - m) * 100.0)), "menos" if m < 1.0 else "más",
			Elementos.nombre(int(e))]
		if m < 1.0:
			menos.append(txt)
		elif m > 1.0:
			mas.append(txt)
	var partes: Array = menos + mas
	var s: String = "Tiene la afinidad de %s" % Elementos.nombre(imbue_elemento)
	if not partes.is_empty():
		s += ": recibe " + (String(partes[0]) if partes.size() == 1
			else ", ".join(partes.slice(0, partes.size() - 1)) + " y " + String(partes[partes.size() - 1]))
	var inmune: Array = []
	for id in Elementos.inmunidades_de(imbue_elemento):
		inmune.append(str(StatusEffects.def(int(id)).get("nombre", "?")))
	if not inmune.is_empty():
		s += "%s y es inmune a %s" % ["," if partes.size() > 1 else "",
			String(inmune[0]) if inmune.size() == 1 else ", ".join(inmune.slice(0, inmune.size() - 1)) + " y " + String(inmune[inmune.size() - 1])]
	return s + "."


# Tira el ESTADO de la imbuicion tras un golpe que ACIERTA. Devuelve su nombre si prende, ""
# si no. La probabilidad escala con tu Magia RELATIVA a la Resistencia del rival (ver
# StatsMath.imbue_proc_chance) y la baja su resistencia a estados. apply_status() ya corta
# solo si el objetivo es inmune (el slime de fuego no se quema).
func roll_imbue(target: Combatant) -> String:
	if imbue_estado < 0 or target == null:
		return ""
	if imbue_prob <= 0.0 and imbue_prob_doble <= 0.0:
		return ""
	if target.es_inmune(imbue_estado):
		return ""
	# (24/11) SEÑAL DEL VENENO (Filo): pegar a uno que ya esta envenenado te devuelve energia.
	if imbue_senal > 0.0 and target.has_status(StatusEffects.Id.VENENO):
		regen_energy(imbue_senal * max_energy)
	# (30/11) VENENO VIVO (Filo): el veneno que ya llevaba le hace al momento el daño de un turno, sin gastarse.
	if imbue_aviva and target.has_status(StatusEffects.Id.VENENO):
		target.avivar_dots(self, [StatusEffects.Id.VENENO], VENENO_VIVO_MULT)
	# Con QUE stat compite: Magia si viene de un hechizo, DESTREZA si la puso un arma. Un picaro
	# que envenena su daga no tiene Magia, asi que medirlo por Magia lo dejaba sin veneno.
	var stat: float = float(abilities.destreza) if imbue_por_destreza else float(abilities.magia)
	var rival: float = float(target.abilities.resistencia)
	# Por la puerta comun: eficacia mia contra su resistencia (ver StatusEffects.prob_final). Antes
	# esto se restaba a mano aqui, que es como el aturdir acabo funcionando distinto a todo lo demas.
	var p2: float = StatusEffects.prob_final(
		StatsMath.imbue_proc_chance(imbue_prob_doble, stat, rival, imbue_por_destreza),
		self, target, imbue_estado)
	var p1: float = StatusEffects.prob_final(
		StatsMath.imbue_proc_chance(imbue_prob, stat, rival, imbue_por_destreza),
		self, target, imbue_estado)
	# DOS ESCALONES en una sola tirada: el gordo primero. Asi "60% un stack, 10% dos" es exactamente
	# eso -- 10% dos, 60% uno, 30% nada -- y no dos tiradas que se pisan.
	var r: float = randf()
	var stacks: int = 0
	if not imbue_reparto.is_empty():
		# LA ESCALERA: imbue_prob dice si PRENDE (p1, ya con su Resistencia); si prende, la fila del tier
		# reparte cuantas dosis suma. Otra tirada aparte, para que la resistencia no toque el reparto.
		if r < p1:
			stacks = _tirar_reparto(imbue_reparto)
	elif r < p2:
		stacks = 2
	elif r < p2 + p1:
		stacks = 1
	if stacks == 0:
		return ""
	# (24/11) EL VENENO DEL FILO: su tipo (por el tier del arma) y su fuerza (la de su arbol, en proporcion a la de siempre).
	var mag_i: float = StatusEffects.magnitud_de(imbue_estado, atk(), atk(), target, motion_value)
	if imbue_estado == StatusEffects.Id.VENENO and not is_equal_approx(imbue_fuerza, 1.0):
		mag_i = StatusEffects.VENENO_BASE_DMG * imbue_fuerza
	# (02/12) DEL BASICO: la dosis = parte de lo que le haria tu basico a ESE enemigo (ver VENENO_FRACCION_BASICO). Va como
	# magnitud FIJA (nivel en negativo: apply_status no la pasa por la tabla; el nivel solo pone el nombre).
	var nivel_i: int = imbue_veneno_nivel
	if imbue_estado == StatusEffects.Id.VENENO and not es_enemigo and imbue_veneno_nivel > 0:
		mag_i = StatusEffects.VENENO_FRACCION_BASICO * dano_basico_contra(target) * imbue_fuerza
		nivel_i = -imbue_veneno_nivel
	for _s in stacks:
		# duracion/magnitud por defecto del catalogo; el tope, el de la imbuicion
		target.apply_status(imbue_estado, runa_turnos(imbue_estado, -1), runa_mag(imbue_estado, mag_i, target), 1, false,
			imbue_tope, 0.0, 1.0, -1, nivel_i)
	# (24/11) PONZOÑA Y SANGRE, ACIDO y TOXINA QUE REVIENTA (arbol del Filo)
	if imbue_con_sangre > 0.0:
		target.ponzona_sangre = maxf(target.ponzona_sangre, imbue_con_sangre)
	if imbue_acido > 0.0:
		target.rompe_armadura_n = mini(target.rompe_armadura_n + 1, 3)
		target.rompe_armadura_valor = maxf(target.rompe_armadura_valor, imbue_acido)
		target.rompe_armadura_turnos = 3
	if imbue_revienta and imbue_estado == StatusEffects.Id.VENENO and target.toxina_espera <= 0 \
			and target.stacks_de(StatusEffects.Id.VENENO) >= \
			mini(StatusEffects.VENENO_MAX_STACKS, imbue_tope if imbue_tope > 0 else StatusEffects.VENENO_MAX_STACKS):
		var rev: float = target.detonar_estado(StatusEffects.Id.VENENO, TOXINA_FRACCION)
		if rev > 0.0:
			target.toxina_espera = TOXINA_ESPERA
			print("[estado] %s: el veneno revienta (%.1f)" % [target.nombre, rev])
	var nom: String = String(StatusEffects.def(imbue_estado).get("nombre", "?"))
	var txt: String = nom if stacks == 1 else "%s ×%d" % [nom, stacks]
	# EL SEGUNDO ESTADO (unturas): solo si el primero ha entrado, y con su propia tirada contra su Resistencia.
	if imbue_extra_estado >= 0 and imbue_extra_prob > 0.0 and target.is_alive() 			and not target.es_inmune(imbue_extra_estado):
		var pe: float = StatusEffects.prob_final(
			StatsMath.imbue_proc_chance(imbue_extra_prob, stat, rival, imbue_por_destreza),
			self, target, imbue_extra_estado)
		if randf() < pe:
			target.apply_status(imbue_extra_estado, runa_turnos(imbue_extra_estado, -1), runa_mag(imbue_extra_estado, StatusEffects.magnitud_de(imbue_extra_estado, atk(), atk(), target, motion_value), target))
			txt += ", " + String(StatusEffects.def(imbue_extra_estado).get("nombre", "?"))
	return txt


# Cuantas dosis suma un golpe que prende: sortea la fila (que suma 1; si no, lo que sobre va a la ultima).
static func _tirar_reparto(fila: Array) -> int:
	var r: float = randf()
	var acum: float = 0.0
	for i in fila.size():
		acum += float(fila[i])
		if r < acum:
			return i + 1
	return fila.size()


# Gasta UN USO de la imbuicion: lo llama cada ATAQUE que lanzas (basico o habilidad), da igual
# cuantos golpes traiga o si fallan (el filo se desgasta al blandirlo). Los turnos que pases
# recitando, defendiendote o bebiendo NO la gastan.
# Al agotarse limpia el bonus y, si era de CUERPO, la afinidad. True si acaba de agotarse.
func consumir_imbue() -> bool:
	if imbue_usos <= 0:
		return false
	imbue_usos -= 1
	if imbue_usos > 0:
		return false
	if imbue_cuerpo:
		elemento = Elementos.Elemento.NINGUNO
		elemento_intensidad = Elementos.INTENSIDAD_PURA   # vuelve al valor neutro por defecto
	imbue_elemento = Elementos.Elemento.NINGUNO
	imbue_pct = 0.0
	imbue_cuerpo = false
	imbue_prisma = false
	imbue_estado = -1
	imbue_prob = 0.0
	imbue_tope = -1
	imbue_reparto = []
	imbue_extra_estado = -1
	imbue_extra_prob = 0.0
	imbue_spd_mult = 1.0   # la ligereza se va con el manto: por eso no es un estado por turnos
	return true


func _init(nombre_: String, level_: int, abilities_: Abilities,
		base_hp_: float, base_attack_: float, base_defense_: float, base_speed_: float) -> void:
	nombre = nombre_
	level = level_
	abilities = abilities_
	base_hp = base_hp_
	base_attack = base_attack_
	base_defense = base_defense_
	base_speed = base_speed_

	max_hp = StatsMath.max_hp_jugador(abilities, base_hp) if StatsMath.reglas_nuevas \
		else StatsMath.max_hp_value(abilities, level, base_hp)
	current_hp = max_hp
	max_mp = StatsMath.max_mp_value(abilities, level)
	current_mp = max_mp


# Valores reales de combate (calculados con las formulas de StatsMath).
# atk() = (base + arma) × factor_fuerza × motion_value.
#   - base + arma: el raw comun (el arma SUMA ataque, equipar sube el daño).
#   - factor_fuerza (1 + Fuerza/DIV): la Fuerza MULTIPLICA ese raw -> crecer se nota
#     y escala con el arma (estilo MH).
#   - motion_value: reparte el raw por golpe (rapidas < 1, grandes > 1).
# spd() lleva la velocidad del arma (mas/menos turnos).
# (02/12) LO QUE LE HARIA TU ATAQUE BASICO a 'objetivo' (sin azar ni critico): tu ataque x el golpe del arma, con su defensa
# (menos tu penetracion). De aqui sale la dosis del veneno del Filo (StatusEffects.VENENO_FRACCION_BASICO).
func dano_basico_contra(objetivo) -> float:
	var defensa: float = 0.0
	if objetivo != null:
		defensa = float(objetivo.def_value()) * (1.0 - clampf(penetracion, 0.0, 1.0))
	return StatsMath.damage(atk() * motion_value, defensa)


func atk() -> float:
	return (base_ataque() + ataque_arma) * StatsMath.ataque_factor(hab("fuerza"), hab("destreza"), escala_des) \
		* motion_value * status_atk_mult() * mult_bebe_luz_dano()

# EL ATAQUE MAGICO de un ENEMIGO (08/10/2026): su mismo ataque, pero con la MAGIA donde va la Fuerza y la misma curva.
# Asi los dos pesos se comparan 1:1: un slime con tanta Magia como Fuerza pega igual de fuerte con una cosa que con la
# otra, y lo que cambia es contra que defensa entra. El jugador NO lo usa: sus hechizos van por resolve_spell.
func atk_magico() -> float:
	return base_ataque() * StatsMath.fuerza_factor(hab("magia")) * motion_value * status_atk_mult() * mult_bebe_luz_dano()

# El factor de las stats de la MANO ACTIVA con las basicas CRUDAS (sin estados): lo que enseñan las fichas.
func factor_ataque_crudo() -> float:
	return StatsMath.ataque_factor(float(abilities.fuerza), float(abilities.destreza), escala_des)

# La base del ataque de la mano activa: la de Fuerza, la de Destreza o la mezcla (ballesta).
func base_ataque() -> float:
	if escala_des <= 0.0:
		return base_attack
	var des: float = base_attack if base_attack_des < 0.0 else base_attack_des
	return lerpf(base_attack, des, escala_des)
# El "ataque" de un ESCUDAZO. No sale de tu arma sino de tu DEFENSA: la del cuerpo (armadura +
# Resistencia, via def_value) MAS la del propio escudo (defend_defense), que es la chapa con la que
# estas pegando. Por eso un escudo mas grande o de mejor tier pega mas, y por eso el escudazo es la
# jugada del TANQUE: con build de daño y un escudo colgado sale flojo, que es lo suyo.
#
# La constante convierte una escala en la otra (defensa y ataque no viven en el mismo rango).
# Ver StatsMath.ESCUDO_DEF_A_ATAQUE y AbilityData.escudo_desde_golpe.
# EL CRIT DEL ARMA promediado sobre las MANOS. En dual cada mano conserva su propio critico (la
# afinidad va por arma), asi que el campo suelto `crit_bonus` no representa lo que criteas: hay que
# promediar. Vive aqui y no en un menu porque `hands` es de aqui, y porque lo piden las DOS fichas
# (la del menu de personaje y la de detalle del combate) — con una copia en cada una podian
# discrepar justo en el numero que se compara entre pantallas.
func crit_bonus_promedio() -> float:
	if hands.is_empty():
		return crit_bonus
	var total: float = 0.0
	for h in hands:
		total += float(h.get("crit_bonus", 0.0))
	return total / float(hands.size())


func atk_escudo() -> float:
	return (def_value() + defend_defense) * StatsMath.ESCUDO_DEF_A_ATAQUE * status_atk_mult()

func def_value() -> float:
	# La CORROSION solo come la DEF de la ARMADURA (extra_defense), no la de la carne: te abollan
	# la coraza, no los huesos. Por eso va aqui y no multiplicando el resultado como Vulnerable.
	var base: float = base_defense + extra_defense * status_def_flat_mult()
	var ab: Abilities = abilities_eff()
	var d: float = StatsMath.defense_jugador(ab, base) if _multiplicativa() \
		else StatsMath.defense_value(ab, level, base)
	return d * status_def_mult() * (1.0 + runa_def_pct)
func spd() -> float:
	if dummy_speed_override >= 0.0:
		return dummy_speed_override   # modo prueba: velocidad estandar fija
	return _spd_base() * velocidad_mult * status_spd_mult() * _guardia_spd() * imbue_spd_mult * mult_bebe_luz_vel() \
		* mult_luna_vel()


# (20/11) LA LUNA CRECIENTE del Cazador lunar: mas rapido ese turno.
func mult_luna_vel() -> float:
	return 1.0 + luna_vel if fase_luna == FASE_CRECIENTE else 1.0
# La velocidad con la que se decide QUIEN ES EL MAS RAPIDO de la pelea (ver combat._escala_barra):
# la de verdad sin lo pasajero (estados, guardia, imbuicion), para que un Ralentizado frene al que lo
# lleva en vez de acelerar al resto.
func spd_referencia() -> float:
	if dummy_speed_override >= 0.0:
		return dummy_speed_override
	return _spd_base() * velocidad_mult
# Velocidad al CASTEAR (KAN-95): igual que spd() pero con la velocidad de casteo.
# El imbue entra en las DOS igual que los estados: el manto te ligerea entero, no solo al pegar.
func cast_spd() -> float: return _spd_base() * cast_velocidad_mult * status_spd_mult() * _guardia_spd() * imbue_spd_mult * (1.0 + runa_vel_recitado)
# Velocidad "cruda" segun la Agilidad (multiplicativa en el jugador, aditiva en los enemigos).
func _spd_base() -> float:
	var ab: Abilities = abilities_eff()
	return StatsMath.speed_jugador(ab, base_speed + runa_vel) if _multiplicativa() \
		else StatsMath.speed_value(ab, level, base_speed)


# ¿Sus stats van por la formula MULTIPLICATIVA? El jugador siempre; los enemigos solo con las reglas nuevas encendidas
# (StatsMath.reglas_nuevas, de serie apagadas). Ojo: stats_multiplicativas TAMBIEN significa "es personaje" (Voluntad,
# fichas...): por eso no se toca, se pregunta aqui.
func _multiplicativa() -> bool:
	return stats_multiplicativas or StatsMath.reglas_nuevas

# Penalizacion de velocidad de la postura de guardia (1.0 = sin postura).
func _guardia_spd() -> float: return guardia_spd_mult if en_guardia else 1.0

# Sale de la postura de guardia y resetea sus numeros (lo llama el combate al empezar tu
# turno: la postura dura "hasta tu proxima accion", como el Defender).
func salir_de_guardia(al_empezar_turno: bool = false) -> void:
	# (30/11) POSTURA LARGA: al empezar tu turno, aguanta las acciones de mas que le queden.
	if al_empezar_turno and en_guardia and guardia_mas > 0:
		guardia_mas -= 1
		return
	# (30/11) POSTURA BARATA: si nadie la ha tocado, devuelve su parte de energia.
	if al_empezar_turno and en_guardia and guardia_barata > 0.0 and not guardia_tocada:
		regen_energy(guardia_barata)
	guardia_contra_aturde = 0.0
	guardia_contra_retrasa = 0.0
	guardia_baila = 0.0
	guardia_aparta = 0.0
	guardia_lee = 0.0
	guardia_barata = 0.0
	guardia_tocada = false
	guardia_mas = 0
	# (25/11) GUARDIA QUE NO CAE: al salir, la mitad de su capa un turno mas (el estado Esquivo).
	if en_guardia and guardia_no_cae and guardia_capa > 0.0:
		apply_status(StatusEffects.Id.ESQUIVO, 1, -1.0, 1, false, -1, 0.0, guardia_capa * 0.5)
	guardia_todos_lados = false
	guardia_contra_critico = false
	guardia_paso = 0.0
	guardia_respiro = 0.0
	guardia_paciencia = false
	guardia_no_cae = false
	en_guardia = false
	guardia_spd_mult = 1.0
	guardia_contra_mult = 1.0
	guardia_contra_escudo = false
	evasion_bonus = 0.0
	guardia_capa = 0.0

func is_alive() -> bool:
	return current_hp > 0.0

# EL GOLPE QUE ACABA DE ENCAJAR (10/10): lo que de verdad le ha quitado el ultimo golpe directo (ya con defensa, armadura,
# bloqueo, escudos), y en que fotograma. El sangrado y el fuego que entran CON ese golpe arden un % de el
# (StatusEffects.magnitud_del_golpe): todo golpe pasa por aqui y sus estados se tiran en el mismo fotograma, justo despues.
var _golpe_recibido: float = -1.0
var _golpe_frame: int = -1

func golpe_de_ahora() -> float:
	return _golpe_recibido if _golpe_frame == Engine.get_process_frames() else -1.0


func take_damage(amount: float, es_dot: bool = false) -> void:
	# (27/11, espada larga) AGUANTE (Juramento) y PACIENCIA DEL BUEY: cada golpe que encaja (no los de con el tiempo).
	if not es_dot and amount > 0.0:
		var jur = get_status(StatusEffects.Id.JURAMENTO)
		if jur != null and float(jur.extra("aguante")) > 0.0:
			regen_energy(float(jur.extra("aguante")) * max_energy)
		var buey = get_status(StatusEffects.Id.GUARDIA_BUEY)
		if buey != null and float(buey.extra("buey_paciencia")) > 0.0:
			buey.extras["buey_cargas"] = mini(3, int(buey.extra("buey_cargas")) + 1)
		# (30/11) CALAMBRE (Punzada al nervio; la Reverberacion de HSR): el Nervio tocado con el nodo. El siguiente golpe que
		# encaja, venga de quien venga, tira a dejarlo Aturdido 1 turno; si entra, el Nervio tocado se gasta (o lo debilitas
		# o lo paras). Si falla, sigue y lo intenta el siguiente golpe.
		var nerv = get_status(StatusEffects.Id.NERVIO_TOCADO)
		if nerv != null and float(nerv.extra("calambre")) > 0.0 and is_alive():
			var p_cal: float = StatusEffects.prob_final(float(nerv.extra("calambre")), nerv.autor, self, StatusEffects.Id.ATURDIDO)
			if randf() < p_cal:
				quitar_estado(StatusEffects.Id.NERVIO_TOCADO)
				apply_status(StatusEffects.Id.ATURDIDO, 1)
				print("[estado] %s: el calambre le recorre el nervio y queda Aturdido" % nombre)
	# (02/12) MIENTRAS CARGA (Martillo de guerra, Tajo del verdugo): AGUANTE DE HIERRO / FIRME EN LA CARGA, y RABIA CONTENIDA cuenta.
	if not es_dot and amount > 0.0 and charging != null:
		if charging.carga_aguante > 0.0:
			amount *= 1.0 - charging.carga_aguante
		if charging.carga_rabia > 0.0 or charging.carga_pulso > 0.0:   # (03/12) o Pulso quieto (Disparo cargado)
			carga_golpes = mini(carga_golpes + 1, AbilityData.CARGA_RABIA_TOPE)
	# (03/12) CON LOS PIES EN LA TIERRA (Recarga rapida): plantado con su Presteza, menos daño.
	if not es_dot and amount > 0.0 and quieto_turno == 1 and float(nido("nido_pies")) > 0.0:
		amount *= 1.0 - float(nido("nido_pies"))
	if invulnerable:
		if not es_dot:
			_golpe_recibido = maxf(amount, 0.0)
			_golpe_frame = Engine.get_process_frames()
		return   # modo prueba: no pierde vida (el daño recibido se loguea igual)
	# Escudo del sequito (Rey Slime): solo tapa el daño DIRECTO (magia/golpes). El DoT (veneno,
	# quemadura) pega limpio -> los estados son la via para saltarse el escudo. Cero para todos
	# salvo el Rey con slimes vivos al lado.
	if not es_dot:
		amount *= (1.0 - _reduccion_sequito())
		# RUNAS (08/10): el primer golpe gordo de la pelea entra menos (Masa gelatinosa)...
		if runa_gordo_reduce > 0.0 and not runa_gordo_usado and amount >= max_hp * runa_gordo_umbral:
			runa_gordo_usado = true
			amount *= 1.0 - runa_gordo_reduce
			print("[runas] %s: Masa gelatinosa le quita fuerza al golpe gordo" % nombre)
		# ...y el escudo de agua (Marea) se lo come antes que la vida.
		if runa_escudo_agua > 0.0 and amount > 0.0:
			var come: float = minf(runa_escudo_agua, amount)
			runa_escudo_agua -= come
			amount -= come
			if runa_escudo_agua <= 0.0:
				runa_agua_rota = not escudo_es_jaula()   # (mojar al que lo rompe es de la Marea, no de la Jaula)
				print("[runas] %s: se rompe su escudo de agua" % nombre)
		# ...y la costra de ambar (el Tocon ambarino) igual, despues del agua.
		if costra > 0.0 and amount > 0.0:
			var come_c: float = minf(costra, amount)
			costra -= come_c
			amount -= come_c
			if costra <= 0.0:
				costra = 0.0
				costra_rota = true
				# La de SANGRE no rebrota sola: se la vuelve a hacer bebiendo (MutacionData.costra_sangre).
				costra_espera = 0 if costra_sangre > 0.0 else costra_turnos
				print("[costra] %s: se le rompe la costra de %s" % [nombre, "sangre" if costra_sangre > 0.0 else "ambar"])
	else:
		amount *= 1.0 - clampf(runa_menos_dot, 0.0, 0.9)
	if not es_dot:
		# LO QUE LE PASA AL ENCAJAR UN GOLPE DE VERDAD (04/11, el escarabajo): se le pegan limaduras; en el aire, lo bajan.
		if amount > 0.0 and limaduras_tope > 0:
			apply_status(StatusEffects.Id.LIMADURAS)
		if amount > 0.0 and has_status(StatusEffects.Id.EN_VUELO):
			_quitar_status(StatusEffects.Id.EN_VUELO)
			derribado = true
			print("[vuelo] %s: el golpe le baja del aire" % nombre)
		_golpe_recibido = maxf(amount, 0.0)
		_golpe_frame = Engine.get_process_frames()
		# EL QUE ESTA EN LAS SOMBRAS sale al encajar un golpe de verdad (30/10, la rata sombria). El veneno no le saca.
		# (20/11) En LUNA NUEVA (el Cazador lunar) los golpes no le sacan.
		if amount > 0.0 and has_status(StatusEffects.Id.EN_SOMBRAS) and fase_luna != FASE_NUEVA:
			_quitar_status(StatusEffects.Id.EN_SOMBRAS)
			print("[sombras] %s: el golpe le saca de las sombras" % nombre)
	var antes_hp: float = current_hp
	current_hp = maxf(0.0, current_hp - amount)
	if al_recibir.is_valid():
		golpe_entero = amount   # (23/11) lo que pegaba el golpe entero, sin recortar por la vida que le quedaba
		al_recibir.call(self, antes_hp - current_hp, es_dot)


# SOLO HERRAMIENTAS (tools/simulador_peleas.gd, 19/11): si esta puesto, se le avisa de la vida que quita cada daño que entra
# (ya con defensa, armadura, escudos y costras). En el juego esta siempre vacio.
static var al_recibir: Callable = Callable()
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

func vida_vista() -> float:
	return vis_hp if vis_hp >= 0.0 else current_hp

func costra_vista() -> float:
	return vis_costra if vis_costra >= 0.0 else costra

func agua_vista() -> float:
	return vis_agua if vis_agua >= 0.0 else runa_escudo_agua

# ¿El escudo de la capa de agua es el de la JAULA DE FARADAY (13/11)? Para pintarlo violeta con nervios (burbuja y tramo).
func escudo_es_jaula() -> bool:
	return runa_jaula > 0.0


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

# BEBE LA LUZ: lo que multiplica su velocidad y su daño (1 sin nadie a oscuras o sin la pasiva).
func mult_bebe_luz_vel() -> float:
	return 1.0 + bebe_luz_vel * bebe_luz_n

func mult_bebe_luz_dano() -> float:
	return 1.0 + bebe_luz_dano * bebe_luz_n

# EL RACIMO: lo que le quita ahora al daño recibido (menos con cada cria muerta; nunca por debajo de 0).
func racimo_ahora() -> float:
	return maxf(0.0, racimo_reduce - racimo_por_cria * crias_muertas)


# ¿Tiene ahora la COSTRA DE SANGRE puesta? (lo que cambia sus resistencias, golpe a golpe)
func con_costra_sangre() -> bool:
	return costra_sangre > 0.0 and costra > 0.0


# LO QUE BEBE: le quita a 'de' 'frac' de su mana MAXIMO (lo que tenga) y lo suma a su carga del rayo. Devuelve lo bebido.
func beber_mana(de: Combatant, frac: float) -> float:
	if de == null or frac <= 0.0 or de.max_mp <= 0.0:
		return 0.0
	var b: float = minf(de.current_mp, de.max_mp * frac)
	if b <= 0.0:
		return 0.0
	de.current_mp -= b
	mana_bebido = minf(mana_bebido + b, rayo_tope)
	return b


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


# ¿No se le puede elegir de objetivo? En las sombras o en el aire: las areas si le dan.
# (18/11) En las sombras SI, en el turno de quien lleva ECOLOCALIZACION (ve_sombras).
func no_elegible() -> bool:
	return (en_sombras() and not ve_sombras) or has_status(StatusEffects.Id.EN_VUELO)

# ¿Es ahora el turno de uno de los tuyos con el set ECOLOCALIZACION (5 piezas)? Lo escribe la pelea cada fotograma
# (Combat._process); en el espejo igual, que tambien sabe de quien es el turno. Solo cuenta para elegir y ver.
static var ve_sombras: bool = false


# EN LAS SOMBRAS (30/10): ni se le ve ni se le puede elegir de objetivo; las areas si le dan.
# (20/11) Sale de las sombras sin que le peguen (el acechador al atacar desde ellas).
func salir_de_sombras() -> void:
	if has_status(StatusEffects.Id.EN_SOMBRAS):
		_quitar_status(StatusEffects.Id.EN_SOMBRAS)
		print("[sombras] %s sale de las sombras" % nombre)


func en_sombras() -> bool:
	return has_status(StatusEffects.Id.EN_SOMBRAS)

# Cura vida SIN pasarse del maximo (pociones / Regeneración). No revive (si estas a 0
# es que ya perdiste el turno de tick).
# PASO UNICO de toda la curacion (pociones, regeneracion, hechizos): por eso la Herida profunda se
# descuenta aqui y no en cada sitio que cura.
func heal(amount: float) -> void:
	# (26/11, espada corta) SIN PODER CURARSE: Desjarretado con el nodo, la cura le hace daño.
	var desj = get_status(StatusEffects.Id.DESJARRETADO) if amount > 0.0 else null
	if desj != null and float(desj.extra("cura_duele")) > 0.0:
		take_damage(amount * float(desj.extra("cura_duele")))
		return
	# (02/12) CURA QUE DUELE (Desgarro): con su Herida profunda, la cura le cura (a la mitad, la de siempre) y le hace este daño.
	var herida = get_status(StatusEffects.Id.HERIDA_PROFUNDA) if amount > 0.0 else null
	if herida != null and float(herida.extra("herida_duele")) > 0.0:
		take_damage(amount * float(herida.extra("herida_duele")))
	# (02/12) CONTRA EL QUE SE CURA (Desgarro): se acaba de curar.
	if amount > 0.0:
		curado_turnos = AbilityData.CURADO_TURNOS
	current_hp = minf(max_hp, current_hp + maxf(0.0, amount) * status_heal_recv_mult() * (1.0 + runa_cura_recibida))


# LAS RUNAS sobre los estados que pone ESTE combatiente (08/10): la Quemadura arde mas con Ignicion y el veneno dura mas
# con Miasma. Se llaman donde el jugador aplica un estado (imbuicion, on_hit, refuerzos, habilidades, hechizos).
# (30/10) Y el Sangrado sangra mas con ALCANTARILLA: + un % del GOLPE que lo abre ('objetivo' = a quien se le pone, que
# es quien sabe cuanto le acaba de quitar ese golpe; sin golpe, nada: no del ataque, que se iba a numeros ridiculos).
func runa_mag(id: int, mag: float, objetivo = null) -> float:
	if id == StatusEffects.Id.QUEMADURA and runa_ignicion_dano > 0.0 and mag > 0.0:
		return mag * (1.0 + runa_ignicion_dano)
	if id == StatusEffects.Id.SANGRADO and runa_alcantarilla_dano > 0.0 and mag > 0.0 and objetivo != null \
			and objetivo.has_method("golpe_de_ahora") and float(objetivo.golpe_de_ahora()) > 0.0:
		return mag + float(objetivo.golpe_de_ahora()) * runa_alcantarilla_dano
	return mag

func runa_turnos(id: int, turns: int) -> int:
	if id == StatusEffects.Id.VENENO and runa_miasma_turnos > 0:
		return (turns if turns >= 0 else int(StatusEffects.def(id).get("turns", 3))) + runa_miasma_turnos
	return turns

# El extra de daño de las runas contra 'defender' (jefes y mutantes, cargas de veneno con Miasma), como multiplicador.
func runa_mult_contra(defender: Combatant) -> float:
	var m: float = 1.0
	if runa_dano_jefes > 0.0 and defender != null and (defender.es_jefe or defender.mutante):
		m *= 1.0 + runa_dano_jefes
	if runa_miasma_carga > 0.0 and defender != null:
		m *= 1.0 + runa_miasma_carga * float(mini(defender.stacks_de(StatusEffects.Id.VENENO), runa_miasma_max))
	# (18/11) ECOLOCALIZACION: a los que estan en sigilo o en las sombras.
	if runa_eco_dano > 0.0 and defender != null and (defender.en_sombras() or defender.en_sigilo()):
		m *= 1.0 + runa_eco_dano
	# SANGRE REAL: las cargas de Sangrado de todos los enemigos de la pelea (su lista compartida, battle_enemies).
	if runa_sangre_real_carga > 0.0 and defender != null:
		var n: int = 0
		for e in (defender.battle_enemies if not defender.battle_enemies.is_empty() else [defender]):
			if e is Combatant and (e as Combatant).is_alive():
				n += (e as Combatant).stacks_de(StatusEffects.Id.SANGRADO)
		m *= 1.0 + minf(runa_sangre_real_carga * float(n), runa_sangre_real_max)
	return m

# Cuantas cargas de 'id' lleva encima.
func stacks_de(id: int) -> int:
	var n: int = 0
	for e in statuses:
		if e.id() == id:
			n += maxi(1, int(e.stacks))
	return n


# --- Energia de combate (KAN-57) ---
# (25/11) LO QUE TE CUESTA UNA HABILIDAD AHORA: su coste, con el descuento de Encadenar si lo llevas.
func coste_hab(ab: AbilityData, manos: int) -> float:
	var c: float = ab.coste(manos)
	if ab.coste_quieto > 0.0 and quieto_ahora:   # (03/12) PIE EN EL ESTRIBO (Virote pesado)
		c = roundf(c * (1.0 - ab.coste_quieto))
	return roundf(c * (1.0 - descuento_hab)) if descuento_hab > 0.0 else c


func spend_energy(amount: float) -> void:
	current_energy = maxf(0.0, current_energy - amount)

func regen_energy(amount: float) -> void:
	# (27/11) SEGUNDO ALIENTO (Todo el peso): lo que recupera, mas.
	if amount > 0.0:
		for e in statuses:
			amount *= e.mult_de("energia_regen_mult")
	current_energy = minf(max_energy, current_energy + amount)

func has_energy(amount: float) -> bool:
	return current_energy >= amount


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


# FIRME EN LA CARGA (Tajo del verdugo): mientras carga, no le mueven (ni le cortan la carga al moverle).
func firme_cargando() -> bool:
	return charging != null and charging.carga_firme


# LA RABIA DEL HACHA: de 0 (vida llena) a 1 (en el suelo de AbilityData.SUELO_VIDA o por debajo).
func rabia_frac() -> float:
	if max_hp <= 0.0:
		return 0.0
	return clampf((1.0 - current_hp / max_hp) / (1.0 - AbilityData.SUELO_VIDA), 0.0, 1.0)


# TE QUITAS VIDA (Sacrificio, Precio de sangre, Frenesi...): 'frac' de la vida ACTUAL, sin bajar nunca del SUELO_VIDA de la
# maxima (por debajo no quita nada). No es un golpe: ni escudos ni nada que salte al encajarlo. Devuelve lo que se ha quitado.
func quitarse_vida(frac: float) -> float:
	if frac <= 0.0 or not is_alive():
		return 0.0
	var suelo: float = max_hp * AbilityData.SUELO_VIDA
	var q: float = minf(current_hp * frac, maxf(0.0, current_hp - suelo))
	current_hp -= q
	return q

# Turnos que le quedan a una habilidad para volver a estar disponible (0 = lista).
func ability_cd_left(ab) -> int:
	return int(ability_cooldowns.get(ab, 0))

func ability_ready(ab) -> bool:
	return ability_cd_left(ab) <= 0

# Arranca el cooldown de una habilidad tras usarla (si tiene).
func start_cooldown(ab) -> void:
	if ab != null and ab.cooldown > 0:
		ability_cooldowns[ab] = ab.cooldown

# Decrementa todos los cooldowns un turno (al inicio del turno del combatiente).
func tick_cooldowns() -> void:
	for ab in ability_cooldowns.keys():
		ability_cooldowns[ab] = maxi(0, int(ability_cooldowns[ab]) - 1)


# --- Mana (KAN-56) ---
# EL SET BOCA DE LAS SIMAS: lo que le restaura un golpe fisico de 'dmg' de daño (vida) o un hechizo de 'coste' (maná), sin
# pasar del tope de este turno. Devuelve lo restaurado de verdad (con la vida llena, nada; y nada cuenta para el tope).
func boca_vida(dmg: float) -> float:
	if runa_boca_vida <= 0.0 or dmg <= 0.0 or not is_alive():
		return 0.0
	var queda: float = runa_boca_tope_vida - boca_vida_turno
	if queda <= 0.0:
		return 0.0
	var antes: float = current_hp
	heal(minf(dmg * runa_boca_vida, queda))
	current_hp = minf(current_hp, antes + queda)   # (la cura recibida lo puede inflar: el tope manda)
	boca_vida_turno += current_hp - antes
	return current_hp - antes


func boca_mana(coste: float) -> float:
	if runa_boca_mana <= 0.0 or coste <= 0.0 or not is_alive():
		return 0.0
	var antes: float = current_mp
	regen_mana(minf(coste * runa_boca_mana, maxf(runa_boca_tope_mana - boca_mana_turno, 0.0)))
	boca_mana_turno += current_mp - antes
	return current_mp - antes


func spend_mana(amount: float) -> void:
	current_mp = maxf(0.0, current_mp - amount)

func regen_mana(amount: float) -> void:
	current_mp = minf(max_mp, current_mp + amount)

func has_mana(amount: float) -> bool:
	return current_mp >= amount


# Configura las manos del loadout y activa la primera. Cada mano es un Dictionary
# con motion_value/ataque_arma/crit_bonus/dano_tipo/aturdir_base (+ nombre).
func set_hands(hs: Array) -> void:
	hands = hs
	_hand_idx = 0
	if hands.size() > 0:
		_apply_hand(0)

func _apply_hand(i: int) -> void:
	var h: Dictionary = hands[i]
	motion_value = h["motion_value"]
	ataque_arma = h["ataque_arma"]
	escala_des = h.get("escala_des", 0.0)
	a_distancia = h.get("distancia", false)
	perfora = h.get("perfora", false)
	penetracion = h.get("penetracion", 0.0)
	crit_bonus = h["crit_bonus"]
	crit_dmg = h.get("crit_dmg", 0.0)
	precision = h.get("precision", 0.0)
	dano_tipo = h["dano_tipo"]
	aturdir_base = h["aturdir_base"]
	energia_regen = h.get("energia_regen", 0.0)
	# El GESTO del arma que lleva esta mano. Es el mismo campo por el que los bichos dicen como
	# pegan, asi que el basico del jugador sale dibujado por el mismo camino que el de la rata
	# (ver combat.gd._estilo_de_habilidad). Sin arma (-1) se queda como estaba: MELEE.
	fx_basico = int(h.get("fx", -1))
	alcance = float(h.get("alcance", alcance))

# Pasa a la siguiente mano (dual-wield: alterna principal <-> secundaria por golpe).
# Con 1 mano no hace nada.
func advance_hand() -> void:
	if hands.size() > 1:
		_hand_idx = (_hand_idx + 1) % hands.size()
		_apply_hand(_hand_idx)

# Activa una mano CONCRETA por indice (KAN-57: las habilidades golpean con el arma que
# las aporta, no con la que toque por el ciclo del dual). Fuera de rango = no hace nada.
func set_active_hand(i: int) -> void:
	if i >= 0 and i < hands.size():
		_hand_idx = i
		_apply_hand(i)

# Indices de mano (arma) que aportan esta habilidad (dual solo si son 2). Por defecto [0].
func ability_hand_indices(ab) -> Array:
	return ability_hands.get(ab, [0])

func ability_manos(ab) -> int:
	return maxi(1, ability_hand_indices(ab).size())

# Nombre del arma con la que golpeas AHORA (para el log). "" si no hay manos.
func current_hand_name() -> String:
	return hands[_hand_idx]["nombre"] if hands.size() > 0 else ""

# Slot ("main"/"off") del arma con la que golpeas AHORA (para desgastar la durabilidad correcta).
# "" si no hay manos o la mano no trae slot (enemigos: no se les desgasta nada).
func current_hand_slot() -> String:
	return hands[_hand_idx].get("slot", "") if hands.size() > 0 else ""


# ============================================================
#  ESTADOS ALTERADOS (KAN-58) — motor
# ============================================================

# Aplica un estado con su MAGNITUD (daño/turno del DoT, la calcula el aplicador) y
# su DURACION propias. El apilado depende del stack_mode del estado (ver
# status_effects.gd): "none" (1 instancia, resetea+sube al mas fuerte), "merge" (1
# instancia con cuenta de stacks) o "independent" (cada aplicacion = un stack con su
# propia duracion; refresh_all reinicia la duracion de TODOS los stacks existentes).
# turns < 0 = duracion base del def; magnitude < 0 = magnitud por defecto del def.
# stack_cap (>=0) = tope de stacks que ESTA aplicacion puede alcanzar (habilidades/
# enemigos flojos capan a nivel bajo; ataques especiales, mas alto). -1 = tope del def.
# 'usos' = las CARGAS que le quedan a un estado que va por veces y no por turnos (la Escolta). -1 =
# las que diga el catalogo, que es lo normal al echarlo por primera vez.
#
# EXISTE PARA LA VUELTA DE UNA PELEA. Los estados salen del combate serializados (con sus cargas ya
# gastadas dentro) y vuelven a entrar POR AQUI, asi que sin este parametro la instancia se creaba
# con las del catalogo: gastabas una entrada de la Escolta, terminabas la pelea y en la siguiente
# volvias a tener las cinco.
func apply_status(id: int, turns: int = -1, magnitude: float = -1.0,
		stacks_add: int = 1, refresh_all: bool = false, stack_cap: int = -1,
		mult_override: float = 0.0, escala: float = 1.0, usos: int = -1, nivel_veneno: int = 0) -> void:
	var d: Dictionary = StatusEffects.def(id)
	ultimo_control_cargas = false
	var lleno: bool = _ctrl_lleno   # (la marca vale solo para ESTA llamada, salga por donde salga)
	_ctrl_lleno = false
	if d.is_empty():
		return
	# INMUNIDAD a estados (choke point unico): por AFINIDAD (el de fuego no se quema, el
	# imbuido en agua tampoco) o a medida. Cubre TODAS las vias (golpes, hechizos, skills
	# enemigas, teclas dev) porque todas pasan por aqui.
	if es_inmune(id):
		print("[estado] %s es INMUNE a %s" % [nombre, String(d.get("nombre", "?"))])
		return
	# (27/11, espada larga) PIEL DE HIERRO (Voto de guardia): con su Juramento, lo malo dura 1 turno menos (nunca menos de 1).
	if bool(d.get("debuff", false)) and turns > 1:
		var jur_p = get_status(StatusEffects.Id.JURAMENTO)
		if jur_p != null and bool(jur_p.extra("piel", false)):
			turns -= 1
	# El ESCUDO DE AGUA de las runas (set Marea): mientras dura, ni Lento ni Frio (ni Congelado, 12/11).
	if runa_escudo_agua > 0.0 and not escudo_es_jaula() and (id == StatusEffects.Id.LENTO or id == StatusEffects.Id.CONGELACION 			or id == StatusEffects.Id.CONGELADO):
		print("[runas] %s: el escudo de agua para el %s" % [nombre, String(d.get("nombre", "?"))])
		runa_agua_paradas += 1
		return
	# (01/12) LAS BARRAS DE CONTROL: un control que prende no entra directo, mete CARGAS_POR_CONTROL cargas en su barra;
	# entra solo cuando la llena. Va aqui, en el choke point, y no en cada tirada: fallar no mete nada.
	if StatusEffects.es_control(id) and not lleno:
		if not _ctrl_sumar(id, CARGAS_POR_CONTROL):
			ultimo_control_cargas = true
			return
	# EL SET DOS MENTES: lo aguanta tu otra cabeza (cuando el aturdido ya iba a entrar: la barra llena se gasta igual).
	if id == StatusEffects.Id.ATURDIDO and runa_mentes_turnos > 0 and runa_mentes_espera <= 0:
		runa_mentes_espera = runa_mentes_turnos
		aviso_mentes = 1
		print("[runas] %s: Dos mentes aguanta el aturdimiento" % nombre)
		return
	# DOS MENTES (el ciempies): este aturdimiento se queda en una cabeza; solo con las dos dormidas pasa a ser de verdad.
	if id == StatusEffects.Id.ATURDIDO and dos_mentes and not _dormir_cabezas():
		return
	if id == StatusEffects.Id.DERRIBADO:
		derribo_pendiente = true
	# LAS CARGAS: un control que prende le quita una, y el agua a la de fuego.
	if StatusEffects.es_control(id) or (id == StatusEffects.Id.MOJADO and carga_elemento == Elementos.Elemento.FUEGO):
		frenar_carga()
	# FAMILIAS EXCLUYENTES: solo un estado de cada familia a la vez (hoy, los platos de cocina: no
	# puedes ir comido de dos cosas). Va aqui y no en quien da de comer porque por aqui pasan las dos
	# vias —comer en el mapa y comer en combate— y ademas la vuelta del combate
	# (StatusEffects.aplicar_a), que si no reconstruiria los dos platos que se excluian.
	var fam: String = String(d.get("familia", ""))
	if fam != "":
		for e in statuses.duplicate():
			if e.id() != id and e.familia() == fam:
				_quitar_status(e.id())
				print("[estado] %s: %s sustituye a %s (familia '%s')" % [
					nombre, String(d.get("nombre", "?")), String(e.d.get("nombre", "?")), fam])
	# Estados que APAGAN a otros al aplicarse: Mojado te apaga la Quemadura que llevaras.
	for id_apagado in (d.get("limpia", []) as Array):
		var quitados: int = _quitar_status(id_apagado)
		if quitados > 0:
			print("[estado] %s: %s APAGA %s" % [nombre, String(d.get("nombre", "?")),
				String(StatusEffects.def(id_apagado).get("nombre", "?"))])
	if turns < 0:
		turns = int(d.get("turns", 3))
	# (24/11) UN VENENO POR NIVEL, FIJO (el jefe: lo del Ataque se rompia): su fuerza la pone QUIEN LO SUFRE (la tabla de
	# los que pones tu si es un enemigo, la de los que te ponen si es de los tuyos) y su nivel. Lo que traiga de mas una
	# fuente (el Filo mejorado, un veneno mas fuerte de su ficha) va en proporcion a la fuerza de siempre (3 = x1).
	if id == StatusEffects.Id.VENENO:
		# (24/11) EL TIPO: el que diga quien lo pone (el Filo, por el tier de su arma) o, si no dice, el del nivel de la victima.
		if nivel_veneno < 0 and magnitude > 0.0:
			nivel_veneno = -nivel_veneno   # (02/12) el Filo: magnitud ya hecha (del basico); el nivel solo pone el nombre
		else:
			magnitude = StatusEffects.veneno_base(self, nivel_veneno) * (magnitude / StatusEffects.VENENO_BASE_DMG if magnitude > 0.0 else 1.0)
		var nom_v: String = StatusEffects.veneno_nombre(self, nivel_veneno)
		if nom_v != String(d.get("nombre", "")):
			d = d.duplicate()
			d["nombre"] = nom_v
	if magnitude < 0.0:
		magnitude = float(d.get("dot_default", 0.0))
		if magnitude <= 0.0:
			magnitude = float(d.get("heal_default", 0.0))   # Regeneración: cura por defecto (dev)
		if magnitude <= 0.0:
			magnitude = float(d.get("mana_default", 0.0))   # Regen. maná por defecto (dev)
	var mode: String = String(d.get("stack_mode", "none"))
	var maxs: int = int(d.get("max_stacks", 99))
	# (30/11) EL VENENO: 3 dosis para todos; la 4ª solo si ESTA aplicacion trae su tope (el Filo con Dosis cargadas)
	if id == StatusEffects.Id.VENENO and stack_cap < 0:
		maxs = mini(maxs, StatusEffects.VENENO_MAX_STACKS)
	if stack_cap >= 0:
		maxs = mini(maxs, stack_cap)   # esta aplicacion no puede pasar de su tope

	var nombre_estado: String = String(d.get("nombre", "?"))

	# (31/10) LA CHEPA DEL JABALI ANCESTRAL arde con la primera Quemadura que le entra.
	if id == StatusEffects.Id.QUEMADURA:
		quemar_musgo()
	if mode == "brasas":
		# CADA QUEMADURA POR SU CUENTA (06/10): se añade con sus turnos y su fuerza; en tick_statuses arde solo la mas
		# fuerte. Al tope, se va la que menos haria (la mas floja y, a igualdad, la que menos dura).
		if _count_status(id) >= maxs:
			var floja = null
			for e in statuses:
				if e.id() == id and (floja == null or e.magnitude * e.turns < floja.magnitude * floja.turns):
					floja = e
			if floja != null and floja.magnitude * floja.turns < magnitude * turns:
				statuses.erase(floja)
			else:
				return
		var nb := StatusEffects.Instance.new(d, turns, 1)
		nb.magnitude = magnitude
		statuses.append(nb)
		_invalidar_hab()
		print("[estado] %s recibe %s: %.2f/turno, %d turnos (%d a la vez, arde la mas fuerte)" % [
			nombre, nombre_estado, magnitude, turns, _count_status(id)])
		return

	if mode == "independent":
		# Una habilidad puede reiniciar la duracion de TODOS los stacks existentes.
		if refresh_all:
			for e in statuses:
				if e.id() == id:
					e.turns = turns
		# Al tope: refresca el stack mas proximo a expirar (no añade otro).
		if _count_status(id) >= maxs:
			var viejo = _min_turns_status(id)
			if viejo != null:
				viejo.turns = turns
				viejo.magnitude = maxf(viejo.magnitude, magnitude)
			print("[estado] %s: %s al tope (%d stacks) -> refresca el mas viejo (mag %.2f, %d turnos)" % [
				nombre, nombre_estado, maxs, magnitude, turns])
			return
		var ni := StatusEffects.Instance.new(d, turns, 1)
		ni.magnitude = magnitude
		ni.mult_override = mult_override
		ni.escala = escala
		if usos >= 0:
			ni.usos = usos
		statuses.append(ni)
		_invalidar_hab()
		print("[estado] %s recibe %s: +1 stack (%.2f/turno c/u, %d turnos) -> %d stacks" % [
			nombre, nombre_estado, magnitude, turns, _count_status(id)])
		return

	# "none" / "merge": una sola instancia por id.
	for e in statuses:
		if e.id() == id:
			e.turns = turns   # resetea la duracion
			e.fresh = true    # refrescar = como recien aplicado (se salta el proximo decremento)
			# Volver a echarlo REPONE las cargas (vuelves a untar el filo, vuelves a tener cinco
			# entradas); pero rehidratando desde un save manda lo que traiga el dict, o la pelea
			# siguiente empezaria con el estado lleno otra vez.
			e.usos = usos if usos >= 0 else int(e.d.get("usos", 0))
			# (24/11) UN VENENO MAS FUERTE se queda con su nombre (Veneno -> Ponzoña)
			if id == StatusEffects.Id.VENENO and magnitude > e.magnitude:
				e.d = d
			e.magnitude = maxf(e.magnitude, magnitude)   # sube al mas fuerte
			# Nivel de stat: se queda con el MAS FUERTE (mas lejos de 1.0).
			if mult_override > 0.0 and absf(mult_override - 1.0) > absf(e.base_stat_mult() - 1.0):
				e.mult_override = mult_override
			if mode == "merge":
				# El tope de ESTA aplicacion le impide SUBIR, pero no BAJA lo que ya hay: una daga T1
				# (tope 2) sobre un enemigo con 3 lo dejaba en 2.
				e.stacks = maxi(e.stacks, mini(e.stacks + stacks_add, maxs))
			e.escala = maxf(e.escala, escala)   # re-comer: se queda el plato del mejor tier
			_invalidar_hab()
			print("[estado] %s: %s re-aplicado (x%d, %.2f/turno, %d turnos)" % [
				nombre, nombre_estado, e.stacks, e.dot_damage(), turns])
			return
	var inst := StatusEffects.Instance.new(d, turns, mini(stacks_add, maxs) if mode == "merge" else 1)
	inst.magnitude = magnitude
	inst.mult_override = mult_override
	inst.escala = escala
	if usos >= 0:
		inst.usos = usos
	statuses.append(inst)
	_al_poner_status(inst)
	_invalidar_hab()
	print("[estado] %s recibe %s (x%d, %.2f/turno, %d turnos)" % [
		nombre, nombre_estado, inst.stacks, inst.dot_damage(), turns])


# --- Estados que tocan la VIDA MAXIMA (Guardia de carne) ---
# El doble de vida se hace ESCALANDO max_hp y current_hp de verdad, y no con un "max_hp efectivo"
# calculado: max_hp se lee en un monton de sitios (barras, clamps de curacion, la UI del grupo) y un
# multiplicador implicito los romperia todos. Escalar los dos a la vez conserva el PORCENTAJE solo,
# que es justo lo que se quiere: entras al 50% y sigues al 50%, con el doble de numeros.
func _al_poner_status(inst) -> void:
	var m: float = float(inst.d.get("hp_mult", 1.0))
	if m == 1.0 or _hp_escalado_por.has(inst.id()):
		return   # idempotente: dos aplicaciones NO cuadruplican la vida
	_hp_escalado_por[inst.id()] = m
	max_hp *= m
	current_hp *= m

func _al_quitar_status(inst) -> void:
	var id_est: int = inst.id()
	# (30/11) FILAS CERRADAS (Cobertura): al acabarse el Al abrigo, en guardia hasta su siguiente turno (lo pone la pelea).
	if id_est == StatusEffects.Id.AL_ABRIGO and bool(inst.extra("abrigo_filas", false)):
		filas_pendiente = true
	# (03/12, ballesta) el DETONADOR que se acaba solo estalla; DE UN TIRON, al irse el Enraizado (los dos, CombatTiro.tras_tick).
	if id_est == StatusEffects.Id.DETONADOR and inst.turns <= 0:
		detonador_acabado = inst
	if id_est == StatusEffects.Id.ENRAIZADO and bool(inst.extra("clav_tiron", false)):
		tiron_sangrado = true
	if id_est == StatusEffects.Id.CONGELADO:
		_deshielo_pendiente = true   # se pone en _tras_quitar, cuando la lista ya esta escrita (si no, se la comeria)
	# (01/12, Golpe demoledor) CONMOCION: al pasarsele el aturdido, sigue Lento (tambien en _tras_quitar).
	if id_est == StatusEffects.Id.ATURDIDO and int(inst.extra("conmocion", 0)) > 0:
		_conmocion_pendiente = maxi(_conmocion_pendiente, int(inst.extra("conmocion", 0)))
	if not _hp_escalado_por.has(id_est):
		return
	var m: float = float(_hp_escalado_por[id_est])
	_hp_escalado_por.erase(id_est)
	# (30/11) LO QUE QUEDA (Guardia de carne): un % de la vida de mas no se va.
	var de_mas: float = current_hp - current_hp / m
	max_hp = maxf(1.0, max_hp / m)
	# Suelo de 1 HP: al dividir, un moribundo con 1.5 de vida se quedaria en 0 y MORIRIA al
	# expirarle el buff, que seria una forma absurda de palmar.
	current_hp = clampf(current_hp / m, 1.0, max_hp)
	if id_est == StatusEffects.Id.GUARDIA_CARNE:
		var queda: float = float(inst.extra("carne_queda"))
		if queda > 0.0 and de_mas > 0.0:
			current_hp = minf(max_hp, current_hp + de_mas * queda)
		# FURIA CONTENIDA: tu siguiente ataque, por cada golpe encajado
		var furia: float = float(inst.extra("carne_furia"))
		if furia > 0.0:
			extra_siguiente = maxf(extra_siguiente, minf(furia * float(inst.extra("carne_golpes")), AbilityData.CARNE_FURIA_TOPE))

# {id de estado -> factor que le aplico a la vida}. Hace falta guardarlo para poder deshacerlo
# exactamente igual aunque el catalogo cambie a media partida.
var _hp_escalado_por: Dictionary = {}


# Deshace TODOS los escalados de vida que sigan puestos, dejando max_hp/current_hp en su escala de
# verdad. Se llama AL CERRAR la pelea, antes de volcar la vida en la ficha: si la Guardia de carne
# sigue activa al terminar, la vida del combatiente esta al doble y sin esto se guardaba asi -- y en
# el siguiente combate el clamp contra el max_hp real te la recortaba (o entrabas "curado" del todo).
# El estado en si se queda: es el escalado lo que no puede salir de la pelea.
func deshacer_escalados_hp() -> void:
	for e in statuses:
		if _hp_escalado_por.has(e.id()):
			_al_quitar_status(e)


# Quita TODAS las instancias de un estado. Devuelve cuantas quito (0 = no lo tenia).
func _quitar_status(id: int) -> int:
	var antes: int = statuses.size()
	var quedan: Array = []
	for e in statuses:
		if e.id() != id:
			quedan.append(e)
		else:
			_al_quitar_status(e)   # deshace lo que tocara (la vida de la Guardia de carne)
	statuses = quedan
	if antes != statuses.size():
		_invalidar_hab()
	_tras_quitar()
	return antes - statuses.size()


# EL DESHIELO (12/11): se vaya como se vaya el Congelado (se le acaba, se rompe, se derrite), detras viene el Deshielo:
# dos turnos sin poder volver a congelarte. Para ti y para los enemigos.
var _deshielo_pendiente: bool = false

var _conmocion_pendiente: int = 0

func _tras_quitar() -> void:
	if _conmocion_pendiente > 0:
		var t_c: int = _conmocion_pendiente
		_conmocion_pendiente = 0
		if is_alive():
			apply_status(StatusEffects.Id.LENTO, t_c)
			print("[estado] %s: la conmocion le deja Lento %d turno(s)" % [nombre, t_c])
	if not _deshielo_pendiente:
		return
	_deshielo_pendiente = false
	if is_alive():
		apply_status(StatusEffects.Id.DESHIELO)


# Nº de instancias activas de un estado (para el tope de stacks independientes).
func _count_status(id: int) -> int:
	var n: int = 0
	for e in statuses:
		if e.id() == id:
			n += 1
	return n

# Instancia de ese estado mas proxima a expirar (menor 'turns'), o null si ninguna.
func _min_turns_status(id: int):
	var best = null
	for e in statuses:
		if e.id() == id and (best == null or e.turns < best.turns):
			best = e
	return best


# Tick AL INICIO del turno de este combatiente: aplica el DoT de todos sus estados,
# calcula si esta ATURDIDO (pierde el turno) y decrementa/expira duraciones.
# Devuelve {damage, stunned, expired:[nombres], dot:[etiquetas]} para el log.
# DoT y stun: aplican su efecto y decrementan/expiran normal. BUFFS/DEBUFFS de stat:
# se saltan el PRIMER decremento (flag 'fresh'), asi un buff/debuff de 3 turnos sigue
# activo durante la accion de los 3 turnos (si no, se "gasta" uno antes de poder usarlo).
func tick_statuses() -> Dictionary:
	turnos_propios += 1   # (30/11) AVIVAR: una vez por turno de cada autor
	if curado_turnos > 0:
		curado_turnos -= 1   # (02/12) Contra el que se cura: se le va pasando
	# (02/12) LO QUE PIERDE, LO GANAS (Desgarro): mientras sangre, cada turno suyo cura a quien le hizo sangrar con el nodo.
	if not sangre_cura_de.is_empty():
		if has_status(StatusEffects.Id.SANGRADO):
			for quien in sangre_cura_de.keys():
				if is_instance_valid(quien) and (quien as Combatant).is_alive():
					(quien as Combatant).heal((quien as Combatant).max_hp * float(sangre_cura_de[quien]))
		else:
			sangre_cura_de.clear()
	if toxina_espera > 0:
		toxina_espera -= 1   # (30/11) Toxina que revienta: su espera corre en los turnos de la victima
	enfriar_control()   # un turno mas sin que le prenda un control: el decaimiento se va soltando
	# DOS MENTES: las cabezas dormidas pierden ESTE turno y luego se despiertan.
	cabezas_este_turno = cabezas_dormidas.duplicate()
	cabezas_dormidas = [false, false]
	# (a mano: los estados sin efecto se saltan su primer descuento, y el aviso duraba un turno de mas)
	if dos_mentes:
		quitar_estado(StatusEffects.Id.UNA_CABEZA)
	if runa_mentes_espera > 0:
		runa_mentes_espera -= 1
	# (18/11) el tope del set Boca de las simas es POR TURNO suyo
	boca_vida_turno = 0.0
	boca_mana_turno = 0.0
	fac_turno()   # (23/11) el arbol del basico: enfriamientos y lo que dura "hasta tu turno"
	var antes_de_tick: int = statuses.size()
	var total_dmg: float = 0.0
	var total_heal: float = 0.0
	var total_mana: float = 0.0
	var picor: float = 0.0   # fraccion de la energia QUE QUEDA que se pierde (el Picor del mosquito del ambar)
	var stunned: bool = false
	var paralizado: bool = false   # stunned por fallar la tirada de la Paralisis (para contarlo bien)
	var expired: Array = []
	var dot_labels: Array = []
	var heal_labels: Array = []
	var kept: Array = []
	var disipados: Array = []
	# LAS BRASAS (Quemadura, Rescoldo): de cada una, solo arde la mas fuerte (las demas se gastan igual).
	var arde: Dictionary = {}   # id -> la instancia que arde
	for e in statuses:
		if String(e.d.get("stack_mode", "")) == "brasas" and (not arde.has(e.id()) or e.magnitude > arde[e.id()].magnitude):
			arde[e.id()] = e
	for e in statuses:
		# DISIPACION (Miedo): te quita el turno SIEMPRE mientras lo tengas, pero al llegarte el
		# turno se tira a ver si se te pasa. La tirada va ANTES de marcar stunned a proposito: si
		# fuera despues siempre perderias al menos un turno y disiparse no serviria de nada. Por eso
		# el Miedo puede irse a la primera sin haber hecho nada o comerte los dos turnos enteros.
		var p_disipa: float = float(e.d.get("disipa_prob", 0.0))
		if p_disipa > 0.0 and randf() < p_disipa:
			disipados.append(str(e.d.get("nombre", "?")))
			_al_quitar_status(e)
			continue   # fuera de 'kept': se le quita y actua con normalidad
		var dmg: float = e.dot_damage()
		# (24/11) PONZOÑA Y SANGRE (arbol del Filo): con veneno Y sangrado encima, los dos hacen mas.
		if ponzona_sangre > 0.0 and (e.id() == StatusEffects.Id.VENENO or e.id() == StatusEffects.Id.SANGRADO) \
				and has_status(StatusEffects.Id.VENENO) and has_status(StatusEffects.Id.SANGRADO):
			dmg *= 1.0 + ponzona_sangre
		var cura: float = e.heal_amount()
		var mana: float = e.mana_amount()
		# Buff/debuff de stat = ni DoT, ni cura, ni maná, ni stun (se salta el primer decremento).
		# La Paralisis tampoco: sus turnos son fijos, cuenta desde el primero.
		var p_paraliza: float = float(e.d.get("paralisis", 0.0))
		# (01/12) el Derribado ("derriba") tampoco se salta el primero: se levanta al llegarle el turno, como el aturdido
		var es_stat: bool = dmg <= 0.0 and cura <= 0.0 and mana <= 0.0 and not e.is_stun() and p_paraliza <= 0.0 			and not bool(e.d.get("derriba", false))
		if arde.has(e.id()) and arde[e.id()] != e:
			dmg = 0.0   # una brasa floja: no arde mientras haya una mas fuerte, pero se gasta igual
		if e.is_stun():
			stunned = true
		if p_paraliza > 0.0 and randf() < p_paraliza:
			stunned = true
			paralizado = true
		if dmg > 0.0:
			total_dmg += dmg
			dot_labels.append("%s %.1f" % [str(e.d.get("icono", "?")), dmg])
			if al_recibir.is_valid():
				_dot_desglose[str(e.d.get("nombre", "?"))] = float(_dot_desglose.get(str(e.d.get("nombre", "?")), 0.0)) + dmg
		if cura > 0.0:
			total_heal += cura
			heal_labels.append("%s %.1f" % [str(e.d.get("icono", "?")), cura])
		if mana > 0.0:
			total_mana += mana
		picor += float(e.d.get("picor", 0.0))
		if es_stat and e.fresh:
			e.fresh = false   # se salta el primer decremento: activo durante este turno
			kept.append(e)
			continue
		# LOS PLATOS NO SE GASTAN POR TURNOS. Se venden como "20 minutos" y su duracion esta escrita
		# como los turnos que caben en 20 min AL RELOJ DE FUERA (5 s por turno), pero aqui dentro un
		# turno dura uno o dos segundos -- y encima cada combatiente tiene los SUYOS, mas o menos
		# seguidos segun su velocidad. Resultado medido en el playtest: dos personajes comen a la vez
		# y a uno le quedan 6 minutos cuando al otro ya se le ha acabado. Y con la velocidad de
		# combate x2, mas rapido todavia.
		#
		# Se los gasta el reloj DE VERDAD (combat._tick_platos y Game.estados_mapa.tick_estados), que corre igual
		# para todos y no sabe de turnos ni de ATB.
		if e.es_tiempo_real():
			kept.append(e)
			continue
		# LAS PASIVAS QUE SE VEN (12/11, la Polilla insomne): son de su ficha, no se gastan.
		if bool(e.d.get("pasiva", false)) or bool(e.d.get("de_la_pelea", false)):
			kept.append(e)
			continue
		e.turns -= 1
		if e.turns <= 0:
			expired.append(str(e.d.get("nombre", "?")))
			_al_quitar_status(e)   # deshace lo que el estado hubiera tocado (vida de la Guardia)
		else:
			kept.append(e)
	statuses = kept
	if antes_de_tick != statuses.size():
		_invalidar_hab()
	_tras_quitar()
	# Lo que aguanta el estomago (plato de Encurtidos): recorta TODO el daño por turno de una vez,
	# ya sumado, en vez de estado por estado. Es lo mismo (la suma es lineal) y ademas asi el plato
	# no se puede "colar" dentro de la propia reduccion.
	total_dmg *= status_dot_taken_mult()
	if total_dmg > 0.0:
		ultimo_dot = _dot_desglose.duplicate()   # (solo con el gancho del simulador puesto: si no, vacio)
		_dot_desglose.clear()
		take_damage(total_dmg, true)   # DoT: NO lo tapa el escudo del sequito (pega limpio)
		# Y cada tick que AGUANTAS enseña Voluntad (08/10/2026). Solo a los personajes en pelea: fuera
		# de ella no hay ficha a la que apuntarlo (pj_de_combatant devuelve null).
		if stats_multiplicativas:
			var pj_dot: PersonajeData = Game.estados_mapa.pj_de_combatant(self)
			if pj_dot != null:
				Game.excelia.ganar_voluntad_dot(total_dmg, max_hp, pj_dot)
	if total_heal > 0.0:
		heal(total_heal)
	if total_mana > 0.0:
		regen_mana(total_mana)
	var energia_perdida: float = current_energy * minf(picor, 1.0) if picor > 0.0 else 0.0
	if energia_perdida > 0.0:
		spend_energy(energia_perdida)
		print("[estado] %s pierde energía por el picor: %.2f | EN %.2f/%.2f" % [nombre, energia_perdida,
			current_energy, max_energy])
	# Log de consola para montar Excel (combate completo copiable). Un [estado] por
	# tick con el desglose de DoT + la vida resultante, mas expiraciones y aturdido.
	if total_dmg > 0.0:
		print("[estado] %s sufre DoT: %s = %.2f | HP %.2f/%.2f" % [
			nombre, " ".join(dot_labels), total_dmg, current_hp, max_hp])
	if total_heal > 0.0:
		print("[estado] %s se cura: %s = %.2f | HP %.2f/%.2f" % [
			nombre, " ".join(heal_labels), total_heal, current_hp, max_hp])
	if total_mana > 0.0:
		print("[estado] %s recupera maná: %.2f | MP %.2f/%.2f" % [
			nombre, total_mana, current_mp, max_mp])
	for nom in expired:
		print("[estado] %s: expira %s" % [nombre, nom])
	for nom in disipados:
		print("[estado] %s: se le pasa el %s (se disipa) -> actua con normalidad" % [nombre, nom])
	if stunned:
		print("[estado] %s aturdido: pierde el turno" % nombre)
	return {"damage": total_dmg, "heal": total_heal, "mana": total_mana, "energia": energia_perdida, "stunned": stunned, "paralizado": paralizado,
		"expired": expired, "dot": dot_labels, "heal_labels": heal_labels}


# Cura que TODAVIA queda por dar de los estados de Regeneración activos (ticks restantes x
# cura por turno). Al terminar el combate se arrastra a la cura fuera de combate (KAN-57),
# para no malgastar una poción que no acabo de hacer efecto.
func regen_pendiente() -> float:
	var total: float = 0.0
	for e in statuses:
		if e.is_heal():
			total += e.heal_amount() * float(maxi(0, e.turns))
	return total

# Igual que regen_pendiente pero para el MANÁ (Regen. maná): lo que quedaba por restaurar.
func regen_mana_pendiente() -> float:
	var total: float = 0.0
	for e in statuses:
		if e.is_mana_heal():
			total += e.mana_amount() * float(maxi(0, e.turns))
	return total

# TURNOS que le quedan a la Regeneración mas larga (el de mana, en el hermano). Al salir del
# combate la cura pendiente se lleva SUS turnos al mapa, para que si vuelves a entrar siga
# entrando al mismo ritmo por turno en vez de comprimirse. Ver Game.consumo._turnos_de_cola.
func regen_turnos_pendientes() -> int:
	var t: int = 0
	for e in statuses:
		if e.is_heal():
			t = maxi(t, maxi(0, e.turns))
	return t

func regen_mana_turnos_pendientes() -> int:
	var t: int = 0
	for e in statuses:
		if e.is_mana_heal():
			t = maxi(t, maxi(0, e.turns))
	return t


# --- Consultas / agregadores ---
# Le quita un estado, esté como esté. Lo usa lo que se AGOTA por su cuenta y no por el reloj de
# turnos (la Escolta al gastar su ultima carga). Devuelve si habia algo que quitar.
#
# No refresca cachés a proposito: es el mismo trato que consumir_amplificadores. Si algun dia se
# quita por aqui un estado que toque stats, ahi si habra que refrescar la ficha a mano.
# (24/11) DETONAR un daño por turno (Desangrar de la Puñalada, Toxina que revienta del Filo): todo lo que le quedaba por
# hacer (su daño por turno x sus turnos, cada carga), de golpe, y se le quita. Devuelve el daño hecho.
func detonar_estado(id: int, fraccion: float = 1.0) -> float:
	if id < 0 or not is_alive():
		return 0.0
	var queda: float = 0.0
	for e in statuses:
		if e.id() == id:
			queda += e.dot_damage() * float(maxi(0, e.turns))
	queda *= fraccion
	if queda <= 0.0:
		return 0.0
	quitar_estado(id)
	take_damage(queda)
	return queda


# AVIVAR (30/11, la daga: Desangrar, el Remate que aviva y Veneno vivo; idea de HSR): sus DoT (todos, o solo los de 'solo')
# le hacen AHORA el daño de un turno, como en su tick (Ponzoña y sangre, solo la brasa mas fuerte, lo que recorte el daño por
# turno), SIN gastar turnos ni cargas. Una vez por turno de 'autor' a cada uno. Devuelve el daño hecho. 'mult': lo que pega de
# mas al avivarlos CON UNA HABILIDAD (30/11, el jefe: Desangrar y Reabrir x1,4; los ticks normales no cambian, que ya hay runas).
func avivar_dots(autor: Combatant, solo: Array = [], mult: float = 1.0) -> float:
	if not is_alive():
		return 0.0
	var clave: int = autor.get_instance_id() if autor != null else 0
	var marca: int = autor.turnos_propios if autor != null else -1
	if _avivado_en.has(clave) and int(_avivado_en[clave]) == marca:
		return 0.0
	var arde: Dictionary = {}
	for e in statuses:
		if String(e.d.get("stack_mode", "")) == "brasas" and (not arde.has(e.id()) or e.magnitude > arde[e.id()].magnitude):
			arde[e.id()] = e
	var total: float = 0.0
	var etiquetas: Array = []
	for e in statuses:
		if not solo.is_empty() and not solo.has(e.id()):
			continue
		var dmg: float = e.dot_damage()
		if dmg <= 0.0 or (arde.has(e.id()) and arde[e.id()] != e):
			continue
		if ponzona_sangre > 0.0 and (e.id() == StatusEffects.Id.VENENO or e.id() == StatusEffects.Id.SANGRADO) 				and has_status(StatusEffects.Id.VENENO) and has_status(StatusEffects.Id.SANGRADO):
			dmg *= 1.0 + ponzona_sangre
		total += dmg
		etiquetas.append("%s %.1f" % [str(e.d.get("icono", "?")), dmg])
	if total <= 0.0:
		return 0.0
	_avivado_en[clave] = marca
	total *= status_dot_taken_mult() * mult
	take_damage(total, true)   # como un DoT: no lo tapa el escudo del sequito
	print("[estado] %s: le avivan %s = %.2f | HP %.2f/%.2f" % [nombre, " ".join(etiquetas), total, current_hp, max_hp])
	return total


func quitar_estado(id: int) -> bool:
	var fuera: bool = false
	for i in range(statuses.size() - 1, -1, -1):
		if statuses[i].id() == id:
			# (30/11) deshace lo que tocara, como al caducar (la vida de la Guardia de carne se quedaba doble; su arbol: Lo
			# que queda, Furia contenida)
			var inst = statuses[i]
			statuses.remove_at(i)
			_al_quitar_status(inst)
			fuera = true
	if fuera and id == StatusEffects.Id.CONGELADO:
		_deshielo_pendiente = true
		_tras_quitar()
	return fuera


func has_status(id: int) -> bool:
	for e in statuses:
		if e.id() == id:
			return true
	return false

# LE QUEMAN EL MUSGO DE LA CHEPA (31/10, el Jabali ancestral): si lo tiene y aun no se lo han quemado. True si arde ahora.
func quemar_musgo() -> bool:
	if chepa_areas <= 0.0 or has_status(StatusEffects.Id.MUSGO_QUEMADO) or not is_alive():
		return false
	apply_status(StatusEffects.Id.MUSGO_QUEMADO)
	print("[jabali] a %s le arde el musgo de la chepa" % nombre)
	return true

# La instancia de ese estado (la primera), o null. (31/10: las cargas de la Furia de rey.)
func get_status(id: int):
	for e in statuses:
		if e.id() == id:
			return e
	return null

func status_atk_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.atk_mult()
		# (02/12) CUANTO PEOR, MAS FUERTE (Sed de sangre): su Fortaleza sube con la vida que te falta.
		if float(e.extra("sed_peor")) > 0.0:
			m *= 1.0 + float(e.extra("sed_peor")) * rabia_frac()
	return maxf(m, StatusEffects.SUELO_STAT)   # nunca por debajo del suelo

func status_def_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.def_mult()
	return maxf(m, StatusEffects.SUELO_STAT)   # nunca por debajo del suelo

func status_spd_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.spd_mult()
	return maxf(m, StatusEffects.SUELO_STAT)   # nunca por debajo del suelo

# DAÑO QUE RECIBE este combatiente. > 1.0 = le entra mas. Lo suben la Marca (que se la pone otro
# para que TODO el grupo le pegue mas) y la Guardia de carne (que te la pones tu a sabiendas).
# Se aplica al final del golpe, en StatsMath.resolve_attack, sobre el DEFENSOR.
func status_dmg_taken_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("dmg_taken_mult")
	return m

# CURACION QUE RECIBE. < 1.0 = le llega menos (Herida profunda). Se aplica en heal(), que es el
# paso unico de toda la cura (pociones, regeneracion, hechizos).
func status_heal_recv_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("heal_recv_mult")
	return m

# --- PLATOS DE COCINA: multiplicadores y bonus que solo dan ellos (por ahora) ---
# Todos siguen el mismo patron que los de arriba. Los que MULTIPLICAN van por mult_de(); los que
# SUMAN puntos porcentuales (crit/esquiva/resistencia) van por flat_de() y se acumulan sumando,
# porque un +5% de critico no es un x1.05.

# DAÑO QUE HACE este combatiente, encima de todo lo demas (plato de Fuerza). Espejo exacto de
# status_dmg_taken_mult pero del lado del ATACANTE.
func status_dmg_dealt_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("dmg_dealt_mult")
	return m

# DAÑO DE HECHIZO. Hoy nadie lo toca (el plato de Magia sube la Magia, que ya multiplica el daño);
# queda enchufado para los estados de magia que vengan.
func status_spell_dmg_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("spell_dmg_mult")
	return m

# COSTE DE MANA de los hechizos. < 1.0 = mas baratos (plato de Magia).
func status_mana_coste_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("mana_coste_mult")
	return m

# MANA QUE SUELTA CADA BICHO al morir y goteo por turno del arma magica (plato de Maná).
func status_mp_kill_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("mp_kill_mult")
	return m

func status_mp_regen_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("mp_regen_mult")
	return m

# DAÑO POR TURNO que le entra (plato de Estómago). Se aplica sobre el DoT ya sumado en tick_statuses.
func status_dot_taken_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("dot_taken_mult")
	return m

# PUNTOS de critico / esquiva que suman los estados (plato de Reflejos). Se suman a la probabilidad
# ya calculada en StatsMath.resolve_attack.
func status_crit_flat() -> float:
	var s: float = 0.0
	for e in statuses:
		s += e.flat_de("crit_flat")
	return s

# LAS CAPAS DE ESQUIVA (25/11, el jefe): cada una es OTRA tirada si el golpe ha pasado tu esquiva normal (y las de
# antes). Total = 1 - (1-normal)(1-capa1)(1-capa2)...: nunca llega al 100 % y cada punto de mas vale un poco menos, asi
# que no hace falta techo. Fuentes: la guardia mientras dure y los estados con 'capa_esquiva' (Esquivo).
func capas_esquiva() -> Array:
	var out: Array = []
	if en_guardia and guardia_capa > 0.0:
		out.append(guardia_capa)
	for e in statuses:
		var c: float = e.flat_de("capa_esquiva")
		if c > 0.0:
			out.append(c)
	return out


func status_evade_flat() -> float:
	var s: float = sigilo("esquiva")   # (24/11) Pies en la niebla
	for e in statuses:
		s += e.flat_de("evade_flat")
	return s

# ACIERTO que aportan (o quitan) mis estados. La Ceguera lo pone en NEGATIVO, y por eso se suma a
# 'precision' en vez de restarse a la esquiva del otro: cegado fallo yo, no me esquivan mejor a mi.
# Es el espejo exacto de status_evade_flat, y va aqui al lado para que se lean juntos.
func status_precision_flat() -> float:
	return _flat_sin_repetir_brasas("precision_flat")


# Como sumar flat_de(clave) de todos, pero un estado "brasas" (el Rescoldo) cuenta UNA vez aunque lleve varios encima.
func _flat_sin_repetir_brasas(clave: String) -> float:
	var s: float = 0.0
	var vistos: Dictionary = {}
	for e in statuses:
		if String(e.d.get("stack_mode", "")) == "brasas":
			if vistos.has(e.id()):
				continue
			vistos[e.id()] = true
		s += e.flat_de(clave)
	return s


# RESISTENCIA A ESTADOS de este combatiente, TODO junto: la suya de siempre (armadura + base, la
# pone Game al montarlo) mas lo que aporten los estados (plato de Estómago).
#
# Existe para que haya UN solo sitio que conteste "cuanto resiste este", porque la probabilidad de
# meter un estado se calcula en cinco puntos distintos (golpes, hechizos, habilidades del jugador,
# habilidades enemigas, imbuiciones) y si uno se queda leyendo status_resist a pelo el plato
# funciona a medias segun quien te ataque, que es justo el bug que no se ve.
# YA NO SE CAPA AL 95%. El tope existia porque la formula era una RESTA (1 - resistencia) y ahi el
# 100% era inmunidad literal: habia que cortar antes de llegar. Con el cociente de
# StatusEffects.prob_final la resistencia es ilimitada y nunca hace inmune, que es justo lo que hace
# falta para que dentro de ocho tiers de armadura subirla siga significando algo. 3.0 = 300%.
#
# 'id' = para que estado se pregunta. Hay resistencias que solo valen para una FAMILIA: los enemigos
# de piedra aguantan el mazazo (control) pero no el veneno. -1 = "en general", lo que pintan las
# fichas.
#
# 'con_afinidad' = false devuelve lo mismo SIN el descuento del manto elemental. Sirve para saber si
# ha sido la afinidad la que te ha librado (y cobrarle una carga solo entonces): es el mismo servicio
# que daba stun_taken_mult(false).
func resist_estados(id: int = -1, con_afinidad: bool = true) -> float:
	var r: float = status_resist + status_resist_flat() + fac_resist_def   # (30/11) + Firme (defendiendo)
	if id >= 0 and StatusEffects.es_control(id):
		r += _resist_control_extra(con_afinidad)
	# Y lo que este bicho tenga DICHO sobre ESE estado en concreto (al trent el fuego le prende mas
	# facil). Suma, no multiplica, porque el carril de la formula es la resistencia -- meterlo por
	# un multiplicador aparte es justo el lio del que se saco stun_taken_mult en su dia.
	if id >= 0 and resist_estado.has(id):
		r += float(resist_estado[id])
	# LA VOLUNTAD, contra TODOS los estados por igual (decision del usuario, 08/10/2026: "la resistencia
	# a efectos es para todos por igual"). La de este nivel (la habilidad) mas la que grabaste al ascender.
	r += resist_voluntad_bake + StatsMath.resist_de_voluntad(hab("voluntad"))
	return maxf(r, -0.9)


# LO QUE SUMA (o resta) LA RESISTENCIA SOLO CONTRA EL CONTROL. Aqui es donde aterriza todo lo que
# antes vivia en su propio carril multiplicativo (stun_taken_mult) y hacia que el aturdimiento
# funcionara distinto a los demas estados. Se traduce a "resistencia" para que pase por la MISMA
# formula, y la traduccion es exacta: un multiplicador m equivale a una resistencia de (1/m - 1).
#
#   stun_resist 0.5 (golem)      -> antes x0.5   -> ahora +1.0 de resistencia = mitad de prob.  ✔
#   afinidad Rayo x0.8           -> antes x0.8   -> ahora +0.25                                  ✔
#   estado RAYO encima x1.5      -> antes x1.5   -> ahora -0.33 (te aturden MAS facil)           ✔
func _resist_control_extra(con_afinidad: bool = true) -> float:
	var m: float = 1.0 - clampf(stun_resist, 0.0, 0.95)
	if con_afinidad:
		m *= Elementos.stun_taken_por_afinidad(elemento)
	for e in statuses:
		m *= e.stun_prob_mult()
	return 1.0 / maxf(m, 0.05) - 1.0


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

# EL PODER de este combatiente visto como ENEMIGO: el numerador del reto (Game.excelia.reto). La suma de sus
# basicas de PODER (la Voluntad no cuenta, ver Abilities.NOMBRES_PODER).
#
# UN MUTANTE entrena mas, y hay que decirlo aqui porque sus habilidades son las MISMAS que las del
# bicho corriente: sus multiplicadores viven en la vida, el ataque y la defensa (ver EnemyData.MUT_*),
# asi que la suma de stats no se entera de que acabas de tumbar a un mini-jefe. Subirle las
# habilidades en su lugar no vale: el daño ya se calcula con ellas y se cobraria dos veces. El factor
# es lo que cuesta MATARLO, no lo que dice su ficha.
func poder_como_enemigo() -> float:
	if abilities == null:
		return 0.0
	var suma: float = 0.0
	for s in Abilities.NOMBRES_PODER:
		suma += float(abilities.get(s))
	if not mutante:
		return suma
	return suma * float(EnemyData.mult_mutante(es_jefe, grado_mut)["poder"])


# LA VOLUNTAD SE ENTRENA AGUANTANDO ESTADOS (08/10/2026): cada vez que un ENEMIGO intenta meterle uno a
# un PERSONAJE, entre o no. Lo llaman las tiradas de estado contra el jugador (roll_on_hit,
# tirar_refuerzo y combat_enemigos._enemy_tirar_efectos). Solo jugador <- enemigo: los buffs propios y
# lo que tu le echas al bicho no enseñan nada.
func anotar_intento_estado(atacante: Combatant, id: int, entro: bool) -> void:
	if atacante == null or not stats_multiplicativas or atacante.stats_multiplicativas:
		return
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(self)
	if pj != null:
		Game.excelia.ganar_voluntad_estado(atacante.poder_como_enemigo(), atacante.level, id, entro, pj)


# LA DEFENSA MAGICA de este combatiente, en UN sitio: el jugador por la formula multiplicativa (base
# + armadura, por la Voluntad) y el enemigo por la aditiva. La usan los hechizos que recibe, los golpes
# magicos de los enemigos (fase 3) y las fichas: si cada uno la calculara, la armadura se le olvidaria
# a alguno.
func mdef_value() -> float:
	var ab := abilities_eff()
	if stats_multiplicativas:
		return StatsMath.magic_jugador(ab, base_magic + extra_magic_def) * (1.0 + runa_mdef_pct)
	if StatsMath.reglas_nuevas:
		return StatsMath.magic_jugador(ab, base_magic)
	return StatsMath.magic_value(ab, level, base_magic)


func eficacia_estados() -> float:
	return maxf(eficacia + _eficacia_flat() + eficacia_bake
		+ StatsMath.eficacia_de_destreza(hab("destreza")), 0.0)

func _eficacia_flat() -> float:
	var s: float = 0.0
	for e in statuses:
		s += e.flat_de("eficacia_flat")
	return s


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


# 0 normal (y los tuyos), 1 mutante, 2 mutante de grado 2, 3 jefe.
func rango_control() -> int:
	if es_jefe:
		return 3
	if mutante:
		return 2 if grado_mut >= 2 else 1
	return 0


# Las cargas que pide AHORA la barra de 'id' para que entre.
func umbral_control(id: int) -> int:
	if ctrl_umbral_red.has(id):
		return int(ctrl_umbral_red[id])
	var tabla: Array = UMBRAL_CONTROL.get(id, [3, 3, 3, 3])
	var base: float = float(tabla[rango_control()])
	return ceili(base * pow(CONTROL_SUBE, int(_ctrl_caidas.get(id, 0))) - 0.001)


func cargas_control(id: int) -> int:
	return int(ctrl_cargas.get(id, 0))


# Como se llama su barra en los textos: la del Aturdido es el MAREO (asi la llama el jefe); las demas, como su estado.
static func nombre_barra(id: int) -> String:
	return "Mareo" if id == StatusEffects.Id.ATURDIDO else String(StatusEffects.def(id).get("nombre", "?"))


# Para el registro: "Mareo 3/5".
func texto_barra(id: int) -> String:
	return "%s %d/%d" % [nombre_barra(id), cargas_control(id), umbral_control(id)]


# Mete 'n' cargas en la barra de 'id' SIN tirar (los nodos de Mareo: el golpe que no aturde, el escudazo que marea...). Si
# la llena, entra el estado (con su duracion de siempre). Devuelve true si ha entrado.
func sumar_cargas_control(id: int, n: int) -> bool:
	if n <= 0 or not StatusEffects.es_control(id) or es_inmune(id) or not is_alive():
		return false
	if not _ctrl_sumar(id, n):
		return false
	_ctrl_lleno = true
	apply_status(id)
	_ctrl_lleno = false
	return has_status(id)


# Suma a la barra; true si la ha llenado (y entonces la vacia y apunta la caida).
func _ctrl_sumar(id: int, n: int) -> bool:
	# (02/12) IMPARABLE (Martillo de guerra): cargando, cada control mete una carga menos (nunca menos de 1).
	if charging != null and charging.carga_imparable and n > 1:
		n -= 1
	ctrl_cargas[id] = cargas_control(id) + n
	_ctrl_recibio[id] = true
	var pide: int = umbral_control(id)
	if cargas_control(id) < pide:
		print("[control] %s: +%d de %s (%d / %d)" % [nombre, n, String(StatusEffects.def(id).get("nombre", "?")),
			cargas_control(id), pide])
		return false
	ctrl_cargas[id] = 0
	_ctrl_caidas[id] = int(_ctrl_caidas.get(id, 0)) + 1
	_ctrl_frio[id] = 0
	print("[control] %s: se llena la barra de %s (%d): ENTRA; la siguiente pide %d" % [nombre,
		String(StatusEffects.def(id).get("nombre", "?")), pide, umbral_control(id)])
	return true


# Empezar de cero (otra pelea, o una prueba que quiere un bicho limpio).
func reiniciar_control() -> void:
	ctrl_cargas.clear()
	_ctrl_caidas.clear()
	_ctrl_frio.clear()
	_ctrl_recibio.clear()


# (Ya no hay descuento en la tirada: lo frena la barra. Se queda para quien lo pregunte.)
func decaimiento_control(_id: int) -> float:
	return 1.0


# LA CABEZA A LA QUE LE TOCA EL PROXIMO: primero la que queda libre (la B), luego la que enrosca.
func _cabeza_siguiente() -> int:
	return 0 if bool(cabezas_dormidas[1]) else 1


# DOS MENTES (05/11, sus palabras): "se estunee dos veces, o con un ataque de area que golpee a las dos cabezas, y que cada
# cabeza lleve su contador". Duerme una cabeza (o las dos, si es de area). Devuelve true si ya no queda ninguna despierta:
# entonces SI es un Aturdido de los de siempre, y apply_status sigue.
func _dormir_cabezas() -> bool:
	var area: bool = aturdir_en_area
	aturdir_en_area = false
	for _k in (2 if area else 1):
		var c: int = _cabeza_siguiente()
		if bool(cabezas_dormidas[c]):
			break
		cabezas_dormidas[c] = true
		_cabeza_control[c] = int(_cabeza_control[c]) + 1
		_cabeza_frio[c] = 0
	if bool(cabezas_dormidas[0]) and bool(cabezas_dormidas[1]):
		quitar_estado(StatusEffects.Id.UNA_CABEZA)
		return true
	apply_status(StatusEffects.Id.UNA_CABEZA)
	aviso_mentes = 2
	frenar_carga()
	return false


# ¿Le falta una cabeza este turno suyo?
func una_cabeza_este_turno() -> bool:
	return dos_mentes and (bool(cabezas_este_turno[0]) or bool(cabezas_este_turno[1]))


# Un turno mas sin que le prenda ningun control. Lo llama tick_statuses.
func enfriar_control() -> void:
	if dos_mentes:
		for k in 2:
			_cabeza_frio[k] = int(_cabeza_frio[k]) + 1
			if int(_cabeza_frio[k]) >= CONTROL_RESET:
				_cabeza_control[k] = 0
				_cabeza_frio[k] = 0
	# (01/12) LAS BARRAS: sin recibir este turno, pierden una carga; y cada CONTROL_RESET turnos sin caer, un escalon atras.
	for id in ctrl_cargas.keys():
		if int(ctrl_cargas[id]) > 0 and not bool(_ctrl_recibio.get(id, false)):
			ctrl_cargas[id] = int(ctrl_cargas[id]) - 1
	_ctrl_recibio.clear()
	for id in _ctrl_caidas.keys():
		if int(_ctrl_caidas[id]) <= 0:
			continue
		_ctrl_frio[id] = int(_ctrl_frio.get(id, 0)) + 1
		if int(_ctrl_frio[id]) >= CONTROL_RESET:
			_ctrl_caidas[id] = int(_ctrl_caidas[id]) - 1
			_ctrl_frio[id] = 0

func status_resist_flat() -> float:
	var s: float = 0.0
	for e in statuses:
		s += e.flat_de("status_resist_flat")
	return s

# PESO EXTRA que puedes cargar por ir comido (plato de Fuerza). Lo lee Game.ficha.capacidad_carga.
func status_mochila_extra() -> float:
	var s: float = 0.0
	for e in statuses:
		s += e.flat_de("mochila_extra")
	return s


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

func _invalidar_hab() -> void:
	_abilities_eff = null


# RETIRA un estado desde fuera del tick de turnos. Lo usa el reloj de los platos (combat._tick_platos),
# que los gasta por tiempo real y no por turnos: tiene que deshacer lo que el estado tocara (la vida
# de la Guardia) y tirar la cache de habilidades igual que hace tick_statuses al expirar uno.
func retirar_status(inst) -> void:
	var i: int = statuses.find(inst)
	if i < 0:
		return
	statuses.remove_at(i)
	_al_quitar_status(inst)
	_invalidar_hab()

func hab(clave: String) -> float:
	var base: float = float(abilities.get(clave))
	return base * _hab_mult(clave)

func _hab_mult(clave: String) -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.hab_mult(clave)
	return m

# Abilities EFECTIVAS. Si no hay ningun estado que toque habilidades devuelve el objeto original tal
# cual (caso normal: cero copias, cero basura); solo duplica cuando de verdad hace falta.
func abilities_eff() -> Abilities:
	if _abilities_eff != null:
		return _abilities_eff
	var toca: bool = false
	for e in statuses:
		if not (e.d.get("hab_mult", {}) as Dictionary).is_empty():
			toca = true
			break
	if not toca:
		_abilities_eff = abilities
		return _abilities_eff
	var a: Abilities = abilities.duplicate() as Abilities
	for clave in StatusEffects.NOMBRE_HABILIDAD:
		a.set(clave, int(round(float(abilities.get(clave)) * _hab_mult(str(clave)))))
	_abilities_eff = a
	return _abilities_eff


# DEF PLANA de la armadura (Corrosion). A proposito distinto de status_def_mult, que multiplica la
# defensa YA calculada: la Corrosion te come la coraza y Vulnerable te abre la guardia, asi que son
# cosas distintas y se COMBINAN.
func status_def_flat_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("def_flat_mult")
	return m

# Cuanto TIENDEN los enemigos a elegirte (Sigilo lo baja). Es el espejo de la Provocacion: inclina
# la balanza del sorteo, no obliga ni te hace intocable. Ver combat.gd._elegir_objetivo_enemigo.
func status_aggro_mult() -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.mult_de("aggro_mult")
	return m

# LIMPIA hasta 'cuantos' DEBUFFS (99 = todos) y devuelve los nombres de los que ha quitado.
#
# Solo toca lo que el catalogo marca con "debuff": los buffs propios (Fortaleza, Regeneracion,
# Presteza...) se quedan, el Mojado tampoco se limpia (te protege de la Quemadura, quitarlo seria
# un perjuicio) y la Guardia de carne menos (te la has puesto tu a sabiendas, y quitarla a media
# pelea te bajaria la vida de golpe). Si hay mas debuffs que limpiezas, elige AL AZAR: una limpieza
# parcial no puede ir siempre a por el mismo.
# Cuantos estados MALOS distintos lleva (los que limpiar_debuffs le quitaria).
func debuffs_count() -> int:
	var ids: Array = []
	for e in statuses:
		if bool(e.d.get("debuff", false)) and not ids.has(e.id()):
			ids.append(e.id())
	return ids.size()


func limpiar_debuffs(cuantos: int = 99) -> Array:
	if cuantos <= 0:
		return []
	var ids: Array = []
	for e in statuses:
		# (01/12) lo que no se cura (la Cojera: lo que rompe el Rompepiernas, roto se queda)
		if bool(e.d.get("debuff", false)) and not bool(e.d.get("no_se_limpia", false)) and not ids.has(e.id()):
			ids.append(e.id())
	ids.shuffle()
	var out: Array = []
	for id_est in ids:
		if out.size() >= cuantos:
			break
		_quitar_status(id_est)   # se lleva TODAS las instancias de ese estado (sus stacks)
		out.append(str(StatusEffects.def(id_est).get("nombre", "?")))
	if not out.is_empty():
		print("[estado] %s se limpia: %s" % [nombre, ", ".join(out)])
	return out


# Recorta 'turnos' al cooldown de todas las habilidades MENOS 'excepto' (la que lo provoca: si se
# autorredujera saldria gratis). Devuelve cuantas ha destrabado del todo.
func reducir_cooldowns(turnos: int, excepto = null) -> int:
	var listas: int = 0
	for ab in ability_cooldowns.keys():
		if ab == excepto:
			continue
		var antes: int = int(ability_cooldowns[ab])
		if antes <= 0:
			continue
		ability_cooldowns[ab] = maxi(0, antes - turnos)
		if int(ability_cooldowns[ab]) == 0:
			listas += 1
	return listas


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


# ¿No puede lanzar hechizos ni habilidades? (Silencio). Le quedan el golpe basico, Defender,
# los objetos y huir: te corta las jugadas, no el turno.
# (27/11) DESARMADO (Tajo desarmante): sin sus habilidades de arma (las magicas, si).
func desarmado() -> bool:
	for e in statuses:
		if bool(e.d.get("desarmado", false)):
			return true
	return false


func silenciado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_SILENCIO) != 0
	for e in statuses:
		if bool(e.d.get("silencia", false)):
			return true
	return false


# ¿Clavado al suelo? (Enraizado). EL ESPEJO DEL SILENCIO: aquel te deja pegar y te corta la magia,
# este te corta el golpe basico y las habilidades de arma y te deja LOS HECHIZOS -- para conjurar
# no hacen falta los pies. Le quedan tambien Defender, los objetos y huir.
func enraizado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_ENRAIZADO) != 0
	for e in statuses:
		if bool(e.d.get("enraiza", false)):
			return true
	return false


# ¿Enroscado? (el Enrosque del ciempies, 29/09, solo en el mapa). Lo llevan LOS DOS: la presa, que no se mueve
# ni puede hacer nada mas que pasar, y el ciempies que la aprieta, que tampoco se mueve. Ver CombatTactico.
func enroscado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_ENROSCADO) != 0
	for e in statuses:
		if bool(e.d.get("enrosca", false)):
			return true
	return false


# ¿Con una sanguijuela pegada, o siendo la sanguijuela? (el Adherirse del chupasimas, 30/09, solo en el mapa). Lo
# llevan LOS DOS; a la presa no le quita nada (anda y ataca), a la sanguijuela no la deja andar. Ver CombatTactico.
func pegado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_PEGADO) != 0
	for e in statuses:
		if bool(e.d.get("pega", false)):
			return true
	return false


# ¿Congelado? (la Congelacion del slime de escarcha, 07/10, solo en el mapa): anda la MITAD en su turno (ver
# CombatTactico.radio_de). Viaja como puerta: el maniqui del espejo no tiene estados y su radio saldria entero.
func congelado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_CONGELADO) != 0
	for e in statuses:
		if e.mult_de("mov_mult") < 1.0:
			return true
	return false


# ¿Pringado? (la Bola de caca del pelotero del ambar, 02/11): no puede usar objetos. Viaja como puerta (el maniqui del
# espejo no tiene estados y el boton de Objeto saldria encendido).
func pringado() -> bool:
	if puertas_remotas >= 0:
		return (puertas_remotas & PUERTA_PRINGADO) != 0
	for e in statuses:
		if bool(e.d.get("sin_objetos", false)):
			return true
	return false


# Las puertas en un numero, para mandarlas en la instantanea del espejo (ver puertas_remotas).
func puertas() -> int:
	var v: int = 0
	if silenciado():
		v |= PUERTA_SILENCIO
	if enraizado():
		v |= PUERTA_ENRAIZADO
	if enroscado():
		v |= PUERTA_ENROSCADO
	if pegado():
		v |= PUERTA_PEGADO
	if congelado():
		v |= PUERTA_CONGELADO
	if pringado():
		v |= PUERTA_PRINGADO
	return v


# ¿Puede llegar a dar un golpe AHORA MISMO? Junta las dos cosas que se lo impiden:
#   - lo que te quita el turno: Aturdido y Miedo (los dos llevan is_stun)
#   - lo que te clava al suelo: Enraizado
# El SILENCIO no cuenta: te corta las jugadas, no el brazo, y el golpe basico te lo deja.
#
# No lo usan los turnos normales (el del jugador y el del bicho se apoyan en el flag que devuelve
# tick_statuses, que es donde ademas se tira la disipacion del Miedo). Esto es para los golpes que
# saltan FUERA de tu turno -- hoy el ataque de seguimiento de la Escolta --, que no pasan por ningun
# tick y por tanto no se enteraban de nada: entrabas a pegar aturdido, con miedo o enraizado.
func puede_atacar() -> bool:
	if enraizado():
		return false
	return not aturdido()


# ¿Le han quitado el turno? Aturdido y Miedo, que es lo que llevan is_stun. NO incluye Enraizado:
# al enraizado no le han quitado el turno, le han quitado el sitio.
# Vive aparte porque lo miran dos cosas con criterios distintos: puede_atacar() (que ademas exige
# no estar enraizado) y la COBERTURA del escudo grande, que solo pregunta si sigues consciente --
# a un tanque enraizado le han clavado los pies delante de su protegido, que es justamente donde
# lo quieres. Si esto se copiara en los dos sitios, un dia dejarian de decir lo mismo.
func aturdido() -> bool:
	for e in statuses:
		if e.is_stun():
			return true
	return false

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
# Lo mismo vale para roll_imbue y para combat._aplicar_aturdir.
# EL CALOR DE LA TEJEDORA (03/11): por cada carga, esta parte de su veneno sale como Quemadura. La probabilidad total del
# golpe no cambia: lo sustituye, no se suma.
const CALOR_QUEMA := 0.10

func roll_on_hit(target: Combatant) -> Array:
	var aplicados: Array = []
	if target == null:
		return aplicados
	for a0 in on_hit:
		if a0.estado < 0:
			continue
		var a = a0
		if carga_elemento == Elementos.Elemento.FUEGO and a0.estado == StatusEffects.Id.VENENO and a0.prob > 0.0 \
				and randf() < minf(CALOR_QUEMA * cargas, a0.prob) / a0.prob:
			a = a0.duplicate()
			a.estado = StatusEffects.Id.QUEMADURA
		# Mi eficacia contra su resistencia, por la puerta comun (ver StatusEffects.prob_final).
		var p: float = StatusEffects.prob_final(a.prob, self, target, a.estado)
		if randf() >= p:
			target.anotar_intento_estado(self, a.estado, false)
			continue
		target.anotar_intento_estado(self, a.estado, true)
		var mag: float = StatusEffects.app_magnitude(a, atk(), motion_value, atk(), target)   # del golpe real que acaba de encajar
		# N stacks por tirada, igual que la rama de habilidades enemigas. Antes se aplicaba
		# siempre 1 e ignoraba a.stacks: hoy ningun on_hit lo usa, pero el dia que se ponga
		# tiene que hacer lo que dice el dato y no fallar en silencio.
		for _s in maxi(1, a.stacks):
			target.apply_status(a.estado, runa_turnos(a.estado, a.turns), runa_mag(a.estado, mag, target), 1, false, a.cap)
		aplicados.append(str(StatusEffects.def(a.estado).get("nombre", "?")))
	aplicados.append_array(tirar_refuerzo(target, atk()))
	return aplicados


# LOS REFUERZOS (06/10: Avivado, Afilado): lo que añade cada golpe suyo que acierta mientras lleve ese estado. 'golpe' =
# lo que pega ese golpe sobre el papel (el fuego arde un % de el). Devuelve los nombres que han entrado.
func tirar_refuerzo(target: Combatant, golpe: float) -> Array:
	var out: Array = []
	if target == null or not target.is_alive():
		return out
	for e in statuses:
		var est: int = int(e.d.get("golpe_estado", -1))
		if est < 0 or target.es_inmune(est):
			continue
		if randf() >= StatusEffects.prob_final(float(e.d.get("golpe_prob", 1.0)), self, target, est):
			target.anotar_intento_estado(self, est, false)
			continue
		target.anotar_intento_estado(self, est, true)
		var mag: float = StatusEffects.magnitud_de(est, atk(), golpe, target, motion_value)
		target.apply_status(est, runa_turnos(est, -1), runa_mag(est, mag, target))
		out.append(str(StatusEffects.def(est).get("nombre", "?")))
	return out


# Resumen para la UI: "☠x2·3t 🔥·2t". Cadena vacia si no tiene estados.
func status_summary() -> String:
	if statuses.is_empty():
		return ""
	var partes: Array = []
	for e in statuses:
		partes.append(e.etiqueta())
	return " ".join(partes)
