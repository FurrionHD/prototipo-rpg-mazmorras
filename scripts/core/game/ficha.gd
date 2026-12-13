# ============================================================
# LA FICHA DE COMBATE: mochila, armas y armaduras puestas, y el Combatant que sale de ellas
# ============================================================
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
const HAB_CARGAR: AbilityData = preload("res://resources/abilities/cargar.tres")
const HAB_UNTAR: AbilityData = preload("res://resources/abilities/untar.tres")


# REPARTO DE LA RESISTENCIA EN GRUPO. El aggro (escudo x2, Provocar x4) desviaba casi todos los
# golpes al tanque, y sin querer congelaba la Resistencia del grupo entero: los demas apenas
# encajaban golpes, y el tanque los encajaba MUY reducidos. Asi que la ganancia por golpe se
# multiplica segun lo lejos que este tu cuota REAL de aggro de tu cuota JUSTA (1 / nº de aliados):
#   deficit = 1 - cuota/justa   (te pegan MENOS de lo que te tocaria: el mago)
#   exceso  = 1 - justa/cuota   (te pegan MAS de lo que te tocaria: el del escudo)
#   mult    = 1 + K * pow(desvio, RESIS_APORTE_EXP)
# Ambos desvios estan normalizados a 0..1, asi que el bono esta acotado por su K y la curva queda
# ANCLADA: sin escudo ni Provocar todos van a cuota justa, desvio 0, mult 1.0 (nada cambia).
# K y el exponente estan calibrados para dar, en grupo de 4 con un escudero, +25% a los otros tres
# sin provocar y +50% provocando (los dos numeros pedidos en el playtest). Al tanque se le da un
# empujon MUCHO menor a proposito: ya entrena mas por FRECUENCIA (se come casi todos los golpes),
# esto solo compensa que le lleguen mermados. Ver combat.gd._mult_resistencia_aggro.
# SUELO de resistencia a estados de todo personaje, vaya como vaya vestido. Sin esto, ir sin
# armadura significaba tragarse TODOS los estados que te tirasen: cada veneno prendia, siempre, y no
# habia nada que jugarse. No salva de nada por si solo, solo abre la puerta a que a veces no te
# pegue. El tope sigue siendo RESISTENCIA_CAP.
#
# BAJADO DE 0.15 A 0.05 al hacer que la armadura aporte siempre (ver Upgrades.resist_de_armadura).
# Con el suelo en 0.15 y la armadura en 0, ir desnudo daba EXACTAMENTE la misma resistencia que una
# armadura T2 epica a +9 completa: el suelo era toda la resistencia que existia, o sea que vestirse
# no protegia de un veneno lo mas minimo. Ahora el grueso lo pone lo que llevas puesto y esto vuelve
# a ser lo que dice ser: un suelo.
const RESIST_ESTADOS_BASE := 0.05
# Cuanto mas mana dan las armas magicas de lo que dice su ficha. Sube a la vez el goteo por turno y
# el mana por victoria (ver loadout_mods). Vive AQUI y no en los .tres porque las armas ya forjadas
# son copias congeladas en la partida y no verian el cambio.
const MAGIA_REGEN_BONUS := 1.25
# Dual-wield: llevar arma en la secundaria acelera el ataque (mas turnos). La
# velocidad final tiene DOS componentes (ver loadout_mods):
#  1) Un bonus fijo por llevar dos armas, DECRECIENTE segun lo rapida que ya sea
#     la principal (a la daga, ya en el tope de 1 mano, se le da menos empujon
#     extra que a un arma lenta) para no desbordar frente a las armas a 2 manos.
#  2) Un extra que suma la PROPIA velocidad de la secundaria por encima de la
#     linea base (ONE_HAND_VEL_MIN): una daga de secundaria aporta velocidad de
#     verdad; una maza (vel base, ONE_HAND_VEL_MIN) no aporta nada extra, ni
#     tampoco resta - solo dejar de restar/promediar ya evita que te frene.
#
# La rampa entera se BAJO (0.30/0.10/0.5 -> 0.20/0.05/0.35) porque el dual se comia a las armas a
# dos manos: doble espada corta rendia 1.20 de MV×velocidad y un mandoble 1.04, o sea el mismo daño
# pegando el triple de veces. Y un turno vale MAS que su daño: son mas criticos, mas aturdires y mas
# veces que puedes usar una habilidad o una pocion, y eso el MV×velocidad no lo mide. Asi que el dual
# tiene que quedar POR DEBAJO de las 2 manos en daño bruto (~1.00-1.11 contra ~1.16), no empatado.
const DUAL_BONUS_SLOW := 0.20      # bonus (1) cuando la principal = ONE_HAND_VEL_MIN
const DUAL_BONUS_FAST := 0.05      # bonus (1) cuando la principal = ONE_HAND_VEL_MAX
const ONE_HAND_VEL_MIN := 1.0      # velocidad_mult del arma a 1 mano mas lenta (maza/espada larga)
const ONE_HAND_VEL_MAX := 1.35     # velocidad_mult del arma a 1 mano mas rapida (daga)
const OFF_HAND_SPEED_WEIGHT := 0.35 # cuanto de la velocidad "extra" de la secundaria se suma (2)
# Cuanto cuenta la mejora de RAPIDEZ de la mano SECUNDARIA. La de la principal cuenta ENTERA; esta,
# la mitad. Es una mano, no un adorno: antes se ignoraba del todo (se leia el velocidad_mult crudo
# del .tres para el punto (2) y el vel_mult resuelto solo se cogia de la principal), asi que mejorar
# en Rapidez el arma de la izquierda era tirar el dinero... mientras la ficha te pintaba el numero
# mejorado en las dos manos.
const OFF_HAND_RAPIDEZ_PESO := 0.5
# Bloqueo base al Defender (sin secundaria); la secundaria/escudo suma encima.
const DEFEND_BLOCK_BASE := 0.20   # (30/11) la CAPA de Defender (antes 0.30 sumado): ver StatsMath.capa

# --- Peso / capacidad de carga ---
# De serie llevas un ZURRON pequeño (base_capacity). La Fuerza sube la capacidad.
var base_capacity: float = 25.0        # zurron de serie

# Cuanto suma ESTA mochila, con su tier y su rareza. El TIER es el eje gordo (bajar a por metal
# mejor tiene que notarse), y el salto se ACELERA: sobre la basica de +25, un T2 da +42 y un T3
# +67. Es una tabla y no una formula a proposito: los saltos son una decision de diseño (25/42/67),
# no el resultado de una curva que haya que adivinar. Nada de tier_mult del combate, que es
# geometrico y dispararia la carga.
# El PRIMER valor tiene que ser el mismo que la 'capacidad' de mochila_basica.tres: de ahi salen
# los factores de tier (T1 = x1 por definicion), y si se descuadran, todas las mochilas mienten.
const MOCHILA_CAPACIDAD_TIER := [25.0, 42.0, 67.0]

# Factor del tier respecto a la mochila base: sale de la tabla de arriba, nunca a mano.
func mochila_tier_factor(tier: int) -> float:
	var t: int = clampi(tier, 1, MOCHILA_CAPACIDAD_TIER.size())
	return float(MOCHILA_CAPACIDAD_TIER[t - 1]) / float(MOCHILA_CAPACIDAD_TIER[0])

# HASTA QUE FUERZA te premia cada mochila. El multiplicador de Fuerza tiene un tope duro (+50%,
# fuerza_capacity_bonus_max) y esta tabla dice a que Fuerza MEDIA se toca ese tope: pasado ese
# punto, ser mas fuerte no te hace cargar mas.
#
# Es del TIER DE LA MOCHILA y no un 999 global a proposito. Con el 999 fijo, un guerrero llegaba
# al tope antes del nivel 3 (el interno acumula el nivel 1: ~1200 de Fuerza) y a partir de ahi
# toda la Fuerza que ganase no le daba ni un gramo mas de carga — pero tampoco queremos que
# escale infinito. Asi que el limite se COMPRA: una mochila mejor vuelve a poner tu Fuerza a
# contar. T1 y T2 son las de los pisos de nivel 1 y saturan en 999; la T3 (pisos 13+) aguanta
# hasta 1700, que es un nivel 2 bien jugado (subes con ~700 y acumulas otros 999) sin llegar al
# maximo teorico de 1998.
# El TECHO no cambia por tier (siempre +50%): lo que compras es DONDE saturas, no cuanto.
#
# LA REGLA para los tiers que vengan (DOS tiers de mochila por NIVEL de jugador). OJO: NO es
# lineal, porque subir de nivel INFLA el acumulado oculto un NIVEL_SPIKE (x1.10) y eso se COMPONE
# (ver subir_nivel). El interno con el que empiezas cada nivel y lo que llegas a tener:
#     B(1) = 0                          sat(N) = B(N) + 999   <- exprimir el nivel entero
#     B(N+1) = (B(N) + subida) * 1.10   subida = con cuanto asciendes de verdad
#
# Y 'subida' NO es RANGO_C_MIN (600): ese es solo el requisito para PODER subir. Renta mas
# acumular antes de ascender, asi que la gente sube con bastante mas. Los dos extremos:
#     sube pronto (~700)          sube exprimido (999)
#     Nv.1 ->  999                Nv.1 ->  999
#     Nv.2 -> 1769                Nv.2 -> 2098
#     Nv.3 -> 2616                Nv.3 -> 3307
#     Nv.4 -> 3548                Nv.4 -> 4636
#
# La tabla se queda A PROPOSITO por DEBAJO de esa horquilla (Nv.2 -> 1700 y no 1769-2098): asi al
# final de cada nivel siempre sobra algo de Fuerza que no da carga, y eso es lo que empuja a
# comprar la mochila del tier siguiente. Si se igualara al maximo, la mochila nueva no se
# necesitaria nunca. Para los tiers futuros, mismo criterio: un pelin por debajo de B(N) + 999.
#
# Al añadir un tier hay que alargar ESTA tabla Y MOCHILA_CAPACIDAD_TIER a la vez: si una es mas
# corta que la otra, el clampi sujeta el indice y la mochila nueva se comporta como la ultima que
# exista (no peta, pero miente).
const MOCHILA_FUERZA_SATURACION := [999.0, 999.0, 1700.0]

# Sin mochila (zurron pelado) saturas como una T1: el zurron no es una mejora.
const SATURACION_SIN_MOCHILA := 999.0

# La Fuerza a la que satura la mochila que lleva HOY el grupo.
func mochila_fuerza_saturacion(m: BackpackData = null) -> float:
	var mo: BackpackData = m if m != null else Game.mochila_equipo
	if mo == null:
		return SATURACION_SIN_MOCHILA
	var t: int = clampi(int(Game.desgaste.meta_de(mo)["tier"]), 1, MOCHILA_FUERZA_SATURACION.size())
	return float(MOCHILA_FUERZA_SATURACION[t - 1])

func capacidad_mochila(m: BackpackData = null) -> float:
	var mo: BackpackData = m if m != null else Game.mochila_equipo
	if mo == null:
		return 0.0
	var meta: Dictionary = Game.desgaste.meta_de(mo)
	return mo.capacidad * mochila_tier_factor(int(meta["tier"])) \
		* Upgrades.rareza_mult_capacidad(int(meta["rareza"]))

# Equipar la mochila del grupo (null = quitarla y quedarse con el zurron de serie). Sin dueño: no
# hay que quitarsela a nadie porque no es de nadie.
func equipar_mochila(m: BackpackData) -> void:
	Game.mochila_equipo = m

# Lo que llevarias CON esta mochila puesta (para comparar en el menu antes de equiparla). No es
# una suma a pelo: la Fuerza multiplica el contenedor entero, mochila incluida.
func capacidad_con_mochila(m: BackpackData) -> float:
	return _capacidad_con(base_capacity + capacidad_mochila(m), mochila_fuerza_saturacion(m))
# La Fuerza MULTIPLICA la capacidad del contenedor (zurron+mochila) hasta un
# maximo (a Fuerza 999 = +50%). Asi no puedes llevar de todo con un zurron.
var fuerza_capacity_bonus_max: float = 0.5  # +50% a Fuerza maxima

# Velocidad al ir SIN una pieza de armadura (slot vacio): ir ligero da un pelin de
# ventaja de velocidad, sin flipar. Se pondera por cobertura de slot (ir del todo
# desnudo = este valor). Ver armor_mods().
const SIN_ARMADURA_VEL_MULT := 1.08


# Las cinco habilidades de una ficha, en un Abilities. PersonajeData NO tiene un campo 'abilities':
# las guarda por separado (ability_consolidado y compañia) y las expone sueltas, asi que hay que
# montarlo. Existe como funcion propia porque hay varios sitios que necesitan un Combatant de usar y
# tirar (comer un plato, leer la imbuicion para el HUD) y ahi es facil escribir 'p.abilities' de
# memoria — que no existe y revienta EN EJECUCION, no al compilar.
func abilities_de(p: PersonajeData) -> Abilities:
	var a := Abilities.new()
	if p == null:
		return a
	a.fuerza = p.fuerza
	a.resistencia = p.resistencia
	a.destreza = p.destreza
	a.agilidad = p.agilidad
	a.magia = p.magia
	a.voluntad = p.voluntad
	return a


# Las MISMAS habilidades, pero con los estados encima (el 10% del plato). Un plato no es un bonus a
# una cosa concreta: son puntos de esa habilidad, temporales. Todo lo que cuelgue de ella tiene que
# notarlo — la Resistencia sube la vida maxima Y la defensa, la Agilidad la velocidad Y el critico.
# Antes esto solo pasaba DENTRO de la pelea (Combatant.abilities_eff), asi que comer un plato de
# Resistencia no te subia ni un punto de vida y parecia que la comida no hacia nada.
#
# Lee de la cache p.estados_hab (la llena refrescar_cache_estados): sin estados que toquen
# habilidades devuelve el objeto de abilities_de tal cual, sin copias ni trabajo.
func abilities_eff_de(p: PersonajeData) -> Abilities:
	var a := abilities_de(p)
	if p == null or p.estados_hab.is_empty():
		return a
	for clave in p.estados_hab:
		a.set(clave, int(round(float(a.get(clave)) * float(p.estados_hab[clave]))))
	return a


# Crea el Combatant de UN personaje del grupo con sus stats actuales (manteniendo la vida).
# Sin argumento = el que va en cabeza, que es el que pelea mientras el combate sea 1vN.
func crear_player_combatant(pj: PersonajeData = null) -> Combatant:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# CRUDAS: los estados se le restauran al Combatant unas lineas mas abajo (restaurar_estados_de_ficha)
	# y a partir de ahi es EL quien aplica el hab_mult, en abilities_eff(). Metersélas ya multiplicadas
	# aqui contaria el plato dos veces.
	var a := abilities_de(p)
	var c := Combatant.new(p.nombre, p.level, a,
		p.base_hp, p.base_attack, p.base_defense, p.base_speed)
	c.uid_formacion = String(p.uid)   # su sitio en la fila del combate sale de la formacion (ver pos_formacion)
	c.base_magic = p.base_magic
	# Bakeos de nivel: crítico plano (Destreza), factor de daño mágico y maná base (Magia).
	c.crit_flat = p.base_crit
	c.eficacia_bake = p.base_eficacia
	c.resist_voluntad_bake = p.base_resist_voluntad
	c.magia_base_factor = p.base_magia_factor
	c.base_attack_des = p.base_ataque_destreza()   # la base de las armas de Destreza (arco, ballesta)
	# El JUGADOR usa las formulas MULTIPLICATIVAS (la stat multiplica su base): es lo que hace que
	# el bakeo de subir de nivel se note (un punto nuevo multiplica una base mayor). Vida y maná se
	# recalculan aqui porque el Combatant los computo en su _init con las aditivas.
	c.stats_multiplicativas = true
	# ...pero la VIDA y el MANA MAXIMOS si van con los estados puestos, y aqui no hay doble conteo:
	# Combatant los congela en este momento y nunca los recalcula (por eso abilities_eff no los toca).
	# Sin esto, comer un plato de Resistencia te subia la defensa y no un solo punto de vida.
	var a_eff := abilities_eff_de(p)
	c.max_hp = StatsMath.max_hp_jugador(a_eff, p.base_hp) * Runas.vida_mult(p)   # + la Vida % de las runas
	c.herida = p.herida_vacio   # (13/12) la del Vacio entra con el (herida_vacio.gd)
	c.max_hp *= 1.0 - c.herida
	c.max_mp = StatsMath.max_mp_jugador(a_eff, p.base_mp)
	if p.current_hp < 0.0:
		p.current_hp = float(c.max_hp)  # primera vez: vida llena
	c.current_hp = clampf(p.current_hp, 0.0, float(c.max_hp))

	# Mana y hechizos (KAN-56). El mana persiste como la vida (-1 = lleno).
	if p.current_mp < 0.0:
		p.current_mp = float(c.max_mp)
	c.current_mp = clampf(p.current_mp, 0.0, float(c.max_mp))
	# SIN los huecos: el combatiente solo quiere saber QUE puede lanzar. Los submenus de magia se
	# pintan seguidos (a 3 columnas), asi que un null aqui saldria como un boton fantasma.
	c.spells = Game.saber.hechizos_equipados(p).map(func(s): return Mejoras.para_combate(p, s))

	_aplicar_loadout(c, p)
	# El ESCUDO DE AGUA del set Marea: se monta con la pelea (esta fabrica es la de los dos caminos de entrada).
	c.runa_escudo_agua = float(c.max_hp) * c.runa_marea
	c.runa_escudo_max = c.runa_escudo_agua
	if c.runa_escudo_agua > 0.0:   # (11/12) es de AGUA: se ve y resiste como tal
		preload("res://scripts/ui/magia/nodos_mantos.gd").marcar_escudo(c, Elementos.Elemento.AGUA)
	# Y LA CAPA DE AMBAR del set Ambar (03/11): es la costra del Tocon ambarino (se la come antes que la vida, viaja al
	# espejo, su tramo en la barra); rota, vuelve a los runa_ambar_turnos turnos suyos (CombatEnemigos.costra_vuelve).
	c.costra_max = float(c.max_hp) * c.runa_ambar
	c.costra = c.costra_max
	c.costra_turnos = c.runa_ambar_turnos
	Game.excelia._aplicar_pasivas_slayer(c, p)   # multiplicadores de daño por familia (pasivas RNG)
	# La IMBUICION que traia puesta del combate anterior. Va aqui, en la fabrica del combatiente, y
	# no en _abrir_pelea, porque asi la recuperan TAMBIEN los que se unen a mitad de pelea
	# (unir_aliado_al_combate pasa por esta misma funcion).
	Game.estados_mapa.restaurar_imbue_de_ficha(c, p)
	# La MUNICION que quedo cargada en la anterior (como la imbuicion), si es de esta arma.
	if Game.consumo.lleva_arma_distancia(p):
		c.poner_municion_de_ficha(p.municion_cargada, int((p.equipped_main as WeaponData).tipo))
	# Y los ESTADOS con los que salio de la anterior: el veneno sigue corriendo, el buff sigue
	# puesto. Aqui por lo mismo que la imbuicion: es la fabrica por la que pasan los dos caminos de
	# entrada a una pelea (_abrir_pelea y unir_aliado_al_combate).
	Game.estados_mapa.restaurar_estados_de_ficha(c, p)
	return c


# Aplica al Combatant los modificadores del LOADOUT actual (armas + armadura):
# habilidades de combate, manos, bloqueo/evasion, velocidad, defensa de armadura y
# magia del equipo. Se usa al CREAR el combatiente y tambien para REAPLICAR el loadout
# en caliente cuando cambias de arma DURANTE el combate (dev, teclas K/L). No toca
# vida/mana/energia ni las stats base, solo lo que depende del equipo.
func _aplicar_loadout(c: Combatant, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# Habilidades del loadout (KAN-57): NO todo lo que dan las armas, sino las que este
	# personaje SABE y lleva EQUIPADAS (como mucho MAX_HABILIDADES). El pool crudo del equipo
	# y el saneo del set viven en habilidades_equipadas(); aqui solo se recogen.
	# CON LOS HUECOS (los null incluidos): el orden en que las arrastraste es el orden en que salen en
	# el submenu de combate, y eso solo se sostiene si el indice del hueco llega hasta aqui. Quien
	# recorra abilities_combate tiene que saltarse los null.
	# (22/11) Con los nodos de su arbol (Mejoras): la copia montada solo vive en la pelea.
	var abils: Array = Game.saber.habilidades_con_huecos(p).map(func(ab): return Mejoras.para_combate(p, ab))
	# CARGAR, con arco o ballesta: siempre, detras de las cuatro (no ocupa hueco).
	if Game.consumo.lleva_arma_distancia(p):
		abils = abils.duplicate()
		abils.append(HAB_CARGAR)
		abils.append(HAB_UNTAR)
	c.abilities_combate = abils
	# Mapa habilidad -> indices de MANO (arma) que la aportan. El dual de una habilidad
	# SOLO se activa si AMBAS armas la traen (daga+daga), no daga+estoque: cada arma tiene
	# SUS habilidades. Mano 0 = principal, 1 = secundaria (solo si es arma). Las de
	# escudo/varita no cuelgan de una mano -> mano principal (0). Ver Combatant/_usar_habilidad.
	var ability_hands: Dictionary = {}
	for ab in abils:
		if ab == null:
			continue
		var idxs: Array = []
		# Por la PLANTILLA (habilidades_de_item): con la lista de la copia guardada, una habilidad
		# nueva no aparecia en NINGUNA mano y caia siempre a la principal, perdiendo el dual.
		if p.equipped_main is WeaponData and Game.saber.habilidades_de_item(p.equipped_main).has(ab):
			idxs.append(0)
		if p.equipped_off is WeaponData and Game.saber.habilidades_de_item(p.equipped_off).has(ab):
			idxs.append(1)
		if idxs.is_empty():
			idxs.append(0)
		ability_hands[ab] = idxs
	c.ability_hands = ability_hands

	# Aplicar los modificadores del loadout. Las MANOS (1 o 2) se alternan por
	# golpe en combate; set_hands activa la primera. El resto son del loadout entero.
	var m := loadout_mods(p)
	c.set_hands(m["hands"])
	c.defend_block = m["defend_block"]
	c.fac_escudo = (m.get("fac_escudo", {}) as Dictionary).duplicate()
	c.fac_escudo_rangos = (m.get("fac_escudo_rangos", {}) as Dictionary).duplicate()
	c.fac_escudo_tipo = BasicoArbol.tipo_escudo(int((p.equipped_off as ShieldData).tamano)) if p.equipped_off is ShieldData else -1
	c.evasion_penal = m["evasion_penal"]
	c.defend_defense = m["defend_defense"]   # la del escudo: solo cuenta el turno que Defiendes
	c.defend_mdef = m["defend_mdef"]         # y su defensa MAGICA, igual (17/11)
	c.defend_bloqueo_magia = m["bloqueo_magia_frac"]   # y cuanto de su bloqueo vale contra la magia
	# AGGRO PASIVO: llevar ESCUDO ya te hace mas apetecible como objetivo, sin gastar turno (el que
	# va tapado y plantado delante se come mas golpes). defend_defense > 0 <=> hay escudo en la off.
	# La Provocacion multiplica esto durante unos turnos. Ver combat.gd._elegir_objetivo_enemigo.
	# El x2 es la BASE de llevar escudo; el aggro_mult del TAMAÑO lo inclina (0.6/1.0/1.6 -> 1.2/2.0/
	# 3.2). La rodela te deja escurrirte y la torre se planta delante: es lo que separa al duelista
	# del defensor definitivo. Ver ShieldData.aggro_mult.
	c.aggro_base = Combatant.AGGRO_ESCUDO * float(m["aggro_mult"]) if float(m["defend_defense"]) > 0.0 else 1.0
	# LA AMENAZA QUE GENERA (30/09): la del escudo que lleve (ShieldData.amenaza_mult), 1 sin escudo.
	c.amenaza_gen = float(m["amenaza_mult"]) if float(m["defend_defense"]) > 0.0 else 1.0
	# RIPOSTE AL BLOQUEAR: la rodela devuelve el golpe que para, por probabilidad y solo con la
	# guardia arriba. Ver combat.gd (las DOS ramas del golpe enemigo: basico y habilidad).
	c.escudo_contra_prob = float(m["contra_prob"])
	c.escudo_contra_mult = float(m["contra_mult"])
	# QUE ESCUDO SE LE DIBUJA. Sale del objeto y no de los mods porque es el TAMAÑO, que no lo toca
	# ni el tier ni la rareza (ver ShieldData.Tamano): un escudo pequeño mejorado sigue siendo
	# pequeño, y tiene que seguir viendose redondo.
	c.fx_escudo = int((p.equipped_off as ShieldData).tamano) if p.equipped_off is ShieldData else -1

	# Armadura: DEF plana aditiva + % de reduccion (media ponderada, acotada) +
	# velocidad + esquiva (Evasion) + resist. criticos (ResistCrit).
	var am := armor_mods(p)
	c.extra_defense = am["def_bonus"]
	c.extra_magic_def = am["mdef_bonus"]
	c.armor_reduction = am["reduction"]
	c.armor_reduction_magica = am["reduction_magica"]
	c.velocidad_mult = float(m["velocidad_mult"]) * float(am["velocidad_mult"])
	c.crit_resist = float(am["crit_resist"])
	# Resist. a estados: un SUELO propio de la carne (RESIST_ESTADOS_BASE) mas la de la armadura
	# (mejora Resistencia, KAN-58) mas la del escudo, todo bajo el mismo tope global.
	# El suelo va aqui y NO en Combatant: es del jugador y sus companeros, no de los bichos (ellos
	# tienen su EnemyData.status_resist, que es un rasgo de diseño de cada uno).
	#
	# SIN TOPE. Lo tenia porque la formula era una resta y el 100% era inmunidad literal; con el
	# cociente de StatusEffects.prob_final la resistencia es ilimitada y nunca hace inmune, que es lo
	# que deja la escalera abierta hasta las armaduras de tier alto sin romper nada.
	c.status_resist = RESIST_ESTADOS_BASE + float(am["resist_estados"]) + float(m["resist_estados"])
	# Y su espejo ofensivo: la EFICACIA que aporta el arma (rareza + nivel de mejora + la mejora
	# dedicada). Ver Upgrades.eficacia_de_arma.
	c.eficacia = float(m.get("eficacia", 0.0))
	# La esquiva de armadura BAJA el evasion_penal (negativo = bonus de esquiva).
	c.evasion_penal = float(m["evasion_penal"]) - float(am["evasion_bonus"])
	# Magia del equipo (KAN-95): amplificador, regen extra, eficiencia y velocidad de
	# casteo. Ni la armadura ni el SOBREPESO frenan el RECITADO (a diferencia del ataque): recitas al
	# mismo ritmo lleves lo que lleves puesto y cargues lo que cargues, porque no hablas mas despacio
	# por pesar mas. Solo el arma mágica (varita/bastón) cambia la velocidad de casteo, vía
	# m["cast_velocidad_mult"]. Ojo: la penalización de armadura (am["velocidad_mult"]) SIGUE
	# aplicando al ataque normal (c.velocidad_mult, arriba), y el sobrepeso también — pero ese vive
	# en el bucle de ATB (ver combat.gd, Combatant.overload_factor), no aquí.
	c.magic_amp = float(m["magic_amp"])
	c.amp_cura_corr = float(m.get("amp_cura_corr", 1.0))
	c.mp_regen_turno = float(m["mp_regen_turno"])
	c.mana_golpe_pct = float(m.get("mana_golpe_pct", 0.0))
	c.marca_varita = float(m.get("marca_varita", 0.0))
	c.mana_reduccion = float(m["mana_reduccion"])
	c.cast_velocidad_mult = float(m["cast_velocidad_mult"])
	# CRITICO MAGICO: va del loadout entero y no por mano (recitar no se hace con una mano), por eso
	# se pone aqui y no en _hand_from. Ver StatsMath.resolve_spell.
	c.crit_magico = float(m["crit_magico"])
	c.crit_dmg_magico = float(m["crit_dmg_magico"])

	# PERKS de combate (habilidades de desarrollo). Van los ULTIMOS, encima de lo que dan el equipo
	# y la armadura: son tuyos, no del loadout, asi que no dependen de lo que lleves puesto. Se leen
	# en vivo del RANGO de cada desarrollo (factor 0 = no lo tienes; escala hasta rango S).
	c.evasion_penal -= REFLEJOS_EVASION * Game.desarrollos.factor_desarrollo("reflejos", p)   # esquiva como PENAL: negativo = esquivas mas
	c.magic_amp *= 1.0 + ERUDITO_MAGIA * Game.desarrollos.factor_desarrollo("erudito", p)
	c.cast_velocidad_mult *= 1.0 + ENCANT_RAPIDO * Game.desarrollos.factor_desarrollo("encantamiento_rapido", p)
	# LAS RUNAS (08/10/2026): sub-stats y sets de lo que lleva puesto. Las ultimas, encima de todo.
	Runas.aplicar(c, p)


# Combina la mano principal + la secundaria en los modificadores finales de
# combate. La secundaria aporta VELOCIDAD (dual) o BLOQUEO/penalizacion (escudo).
func loadout_mods(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var main: WeaponData = Game.numeros_jugador.arma_main(p)   # sin arma equipada -> los puños
	# Mods del arma principal ya RESUELTOS (base × rareza + mejoras): de aqui salen la evasion y
	# el bloqueo escalados por rareza, en vez de los campos crudos del .tres. Antes la rareza no
	# tocaba la esquiva ni el bloqueo (una daga obra maestra esquivaba igual que una comun).
	var main_wm := Upgrades.weapon_mods(main, Game.desgaste.tier_mult(Game.desgaste.equip_tier("main", p)),
		Game.desgaste.equip_rareza("main", p), Game.desgaste.equip_mejoras("main", p))
	# Mods COMPARTIDOS (del loadout entero) + lista de MANOS (armas que alternan).
	var m := {
		"velocidad_mult": main.velocidad_mult,
		"defend_block": DEFEND_BLOCK_BASE,
		# DEFENSA del escudo: solo la del escudo, y solo al Defender (ver Combatant.defend_defense).
		# 0 = sin escudo (un arma no te tapa).
		"defend_defense": 0.0,
		"defend_mdef": 0.0,   # la MAGICA del escudo (17/11), igual: solo al Defender
		"bloqueo_magia_frac": StatsMath.DEFEND_BLOQUEO_MAGIA,   # sin escudo, la mitad del bloqueo contra la magia
		"resist_estados": 0.0,
		# PERSONALIDAD DEL ESCUDO (ver shield_data.gd). Los defaults viven AQUI y no solo en la rama
		# del escudo: sin escudo (dos manos, dual, mano libre) estas claves tienen que existir igual,
		# o el que las lee revienta. 1.0 = aggro normal, 0.0 = no ripostas al bloquear.
		"aggro_mult": 1.0,
		"amenaza_mult": 1.0,   # sin escudo, la amenaza de lo que haces a secas
		"contra_prob": 0.0,
		"contra_mult": 0.0,
		"fac_escudo": {},   # (30/11) las facultades del boton Defender (arbol del basico del escudo): id -> valor
		# EFICACIA del loadout: la mayor de las dos manos, NO la suma. Es una propiedad del golpe
		# (con que fuerza empujas los estados), no algo que se acumule por llevar dos armas: sumandola
		# el dual metia estados el doble de bien solo por serlo.
		"eficacia": float(main_wm.get("eficacia", 0.0)),
		# El arma principal define lo escurridizo que eres (daga = +esquiva). Un
		# evasion_penal NEGATIVO = bonus de esquiva (los escudos suman penal, encima).
		"evasion_penal": -float(main_wm["evasion"]),
		"hands": [_hand_from(main, "main", p)],   # mano principal siempre
	}
	# Lo que aporta la mejora de RAPIDEZ de la mano secundaria (1.0 = nada / sin arma en la off).
	var off_rapidez: float = 1.0
	if main.dos_manos:
		# Arma grande a dos manos: sin secundaria, pero bloquea decente por su tamaño.
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(main_wm["bloqueo"]))
	elif p.equipped_off is ShieldData:
		var sh: ShieldData = p.equipped_off
		# Por Upgrades, como las otras dos ramas: aqui se leian los campos crudos del .tres y por
		# eso el tier y la rareza del escudo no hacian NADA (mientras la tienda te cobraba el tier).
		var sh_m := Upgrades.shield_mods(sh, Game.desgaste.tier_mult(Game.desgaste.equip_tier("off", p)),
			Game.desgaste.equip_rareza("off", p), Game.desgaste.equip_mejoras("off", p))
		m["velocidad_mult"] *= float(sh_m["vel_mult"])   # el escudo te frena algo
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(sh_m["bloqueo"]))   # pero bloquea mucho (su capa)
		m["evasion_penal"] += float(sh_m["evasion_penal"])
		m["defend_defense"] = float(sh_m["def"])         # lo que de verdad distingue a un escudo
		m["defend_mdef"] = float(sh_m["mdef"])           # y lo que para de la magia (17/11)
		m["bloqueo_magia_frac"] = float(sh_m["bloqueo_magia_frac"])
		m["resist_estados"] = float(sh_m["resist_estados"])
		# Lo que hace que este escudo no sea otro con otros numeros: cuanto atrae los golpes y si
		# devuelve los que para. Se ASIGNAN (no se acumulan): solo cabe un escudo en la off.
		m["aggro_mult"] = float(sh_m["aggro_mult"])
		m["amenaza_mult"] = float(sh_m["amenaza_mult"])
		m["contra_prob"] = float(sh_m["contra_prob"])
		m["contra_mult"] = float(sh_m["contra_mult"])
		# LA LINEA DEL ESCUDO (23/11, arbol del basico): un paso por nivel, cada tamaño lo suyo (nunca el bloqueo).
		# (30/11) el arbol del boton Defender: cada nivel cogido es un paso de su linea, y sus facultades van a la pelea.
		var tipo_e: int = BasicoArbol.tipo_escudo(int(sh.tamano))
		var arbol_e: Dictionary = Game.saber.basico_de(tipo_e, p)
		var lin_e: int = maxi(Game.saber.linea_extra("escudo_%d" % int(sh.tamano), p), (arbol_e.get("elec", []) as Array).size())
		m["fac_escudo"] = BasicoArbol.de_mano(arbol_e, tipo_e)["fac"]
		m["fac_escudo_rangos"] = (arbol_e.get("fac", {}) as Dictionary).duplicate()
		var por_e: Dictionary = BasicoArbol.ESCUDO_POR_NIVEL.get(int(sh.tamano), {})
		if lin_e > 0 and not por_e.is_empty():
			var campo_e: String = String(por_e["campo"])
			if por_e.has("suma"):
				m[campo_e] = float(m[campo_e]) + float(por_e["suma"]) * lin_e
			else:
				m[campo_e] = float(m[campo_e]) * (1.0 + float(por_e["mult"]) * lin_e)
	elif p.equipped_off is WeaponData:
		var off: WeaponData = p.equipped_off
		# Mods de la secundaria ya resueltos: de aqui salen su bloqueo y su RAPIDEZ (mas abajo).
		var off_wm := Upgrades.weapon_mods(off, Game.desgaste.tier_mult(Game.desgaste.equip_tier("off", p)),
			Game.desgaste.equip_rareza("off", p), Game.desgaste.equip_mejoras("off", p))
		# Base: la velocidad de la PRINCIPAL con el bonus fijo de dual (decreciente
		# si la principal ya es rapida) + lo que aporte de mas la SECUNDARIA sobre
		# la linea base (una maza de secundaria no resta ni suma; una daga si suma).
		# Ese extra va con el velocidad_mult CRUDO a proposito: es la velocidad por TAMAÑO del arma
		# (daga 1.35 / maza 1.00), que es cosa del tipo. Lo que aporte su MEJORA de Rapidez se aplica
		# aparte, al final, para que la de la principal y la de la off no pesen lo mismo.
		var frac := clampf((main.velocidad_mult - ONE_HAND_VEL_MIN) / (ONE_HAND_VEL_MAX - ONE_HAND_VEL_MIN), 0.0, 1.0)
		var dual_bonus := lerpf(DUAL_BONUS_SLOW, DUAL_BONUS_FAST, frac)
		var off_extra := maxf(0.0, off.velocidad_mult - ONE_HAND_VEL_MIN) * OFF_HAND_SPEED_WEIGHT
		m["velocidad_mult"] = main.velocidad_mult * (1.0 + dual_bonus) + off_extra
		# RAPIDEZ de la secundaria, a mitad de peso (ver OFF_HAND_RAPIDEZ_PESO). Se guarda para
		# aplicarlo abajo junto con el de la principal.
		off_rapidez = 1.0 + (float(off_wm["vel_mult"]) - 1.0) * OFF_HAND_RAPIDEZ_PESO
		# La eficacia del dual = la MEJOR de las dos manos (ver la nota de arriba).
		m["eficacia"] = maxf(float(m["eficacia"]), float(off_wm.get("eficacia", 0.0)))
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(off_wm["bloqueo"]))   # bloqueo mediocre con arma
		# Dual: la secundaria es la 2ª mano -> se alterna con la principal golpe a
		# golpe. Cada arma conserva su MV/crit/aturdir propios (no se promedian).
		(m["hands"] as Array).append(_hand_from(off, "off", p))
	elif p.equipped_off == null and main.agarre_motion > 0.0:
		# (27/11) EL AGARRE A DOS MANOS (espada larga): la otra mano vacia coge tambien la empuñadura. Pega mas y algo mas
		# lento; sin escudo, sin su bloqueo (el del arma de una mano no cuenta, como siempre). Las habilidades de "mano libre"
		# salen y las de escudo no (Game.pool_habilidades).
		m["velocidad_mult"] = float(m["velocidad_mult"]) * main.agarre_velocidad
		((m["hands"] as Array)[0] as Dictionary)["motion_value"] = main.agarre_motion
		m["a_dos_manos"] = true
	# else: mano secundaria vacia -> una sola mano (la principal).
	# RAPIDEZ: la de la principal cuenta entera; la de la secundaria, la mitad (y antes, nada).
	m["velocidad_mult"] = float(m["velocidad_mult"]) * float(main_wm["vel_mult"]) * off_rapidez

	# --- MAGIA (KAN-95): magic_amp, regen de maná, eficiencia y velocidad de CASTEO ---
	# El baston (main.es_magica) y/o la varita (off = WandData) aportan estos mods.
	# La varita no añade mano de ataque (bloqueo/evasion ~0) -> se ignora en lo fisico.
	var magic_amp := 1.0
	var amp_cura_corr := 1.0   # (22/11) ver Upgrades.magic_mods
	var mp_regen_turno := 0.0
	var mana_reduccion := 0.0
	var cast_vel_add := 0.0
	# CRITICO MAGICO (29/07): lo aporta la mejora de Precision del baston y/o la varita. Se SUMAN los
	# dos (llevar las dos cosas no es posible hoy —el baston ocupa las dos manos— pero si algun dia
	# lo fuera, sumar es lo coherente con el resto de mods magicos).
	var crit_magico := 0.0
	var crit_dmg_magico := 0.0
	# Recitar un encantamiento no se hace con el arma: por defecto va a velocidad NORMAL (1.0).
	# Solo las armas MAGICAS (baston / varita) la tocan, y con su campo PROPIO cast_vel_mult:
	# lo rapido que RECITAS con un arma no tiene por que ser lo rapido que la BLANDES.
	var cast_base := 1.0
	if main.es_magica:
		cast_base = main.cast_vel_mult
		var mm := Upgrades.magic_mods(main.magic_amp, Game.desgaste.tier_mult(Game.desgaste.equip_tier("main", p)), Game.desgaste.equip_rareza("main", p), Game.desgaste.equip_mejoras("main", p))
		magic_amp *= float(mm["magic_amp"])
		amp_cura_corr *= float(mm.get("amp_cura_corr", 1.0))
		mp_regen_turno += main.mp_regen_turno * float(mm["regen_mult"])
		mana_reduccion += float(mm["mana_reduccion"])
		cast_vel_add += float(mm["cast_vel_add"])
		crit_magico += main.crit_bonus + float(mm["crit_magico"])
		crit_dmg_magico += float(mm["crit_dmg_magico"])
	if p.equipped_off is WandData:
		var wand: WandData = p.equipped_off
		var mo := Upgrades.magic_mods(wand.magic_amp, Game.desgaste.tier_mult(Game.desgaste.equip_tier("off", p)), Game.desgaste.equip_rareza("off", p), Game.desgaste.equip_mejoras("off", p))
		magic_amp *= float(mo["magic_amp"])
		amp_cura_corr *= float(mo.get("amp_cura_corr", 1.0))
		mp_regen_turno += wand.mp_regen_turno * float(mo["regen_mult"])
		mana_reduccion += float(mo["mana_reduccion"])
		cast_vel_add += float(mo["cast_vel_add"])
		crit_magico += wand.crit_bonus + float(mo["crit_magico"])
		crit_dmg_magico += float(mo["crit_dmg_magico"])
		cast_base = wand.cast_vel_mult   # al castear, la barra usa la velocidad de la varita
	m["magic_amp"] = magic_amp
	m["amp_cura_corr"] = amp_cura_corr
	# El BONO va aqui, en la MECANICA, y no en el mp_regen_turno de baston.tres/varita.tres: los
	# items son COPIAS (crear_item hace base.duplicate() y la copia se guarda en la partida), asi
	# que tocar el .tres solo afectaria a los que se forjaran a partir de ahora. Puesto aqui vale
	# tambien para el baston que ya llevas encima, porque esto se recalcula en cada
	# crear_player_combatant.
	# Un solo numero sube los DOS momentos en que el arma magica da mana: el goteo por turno en
	# combate y el mana al ganarlo, porque StatsMath.mp_por_kill se calcula desde este mismo valor.
	m["mp_regen_turno"] = mp_regen_turno * MAGIA_REGEN_BONUS
	# Mana al acertar el basico, de la FICHA BASE (ver mana_golpe_pct_de).
	m["mana_golpe_pct"] = (Game.plantillas_item.mana_golpe_pct_de(main) if main.es_magica else 0.0) 		+ (Game.plantillas_item.mana_golpe_pct_de(p.equipped_off) if p.equipped_off is WandData else 0.0)
	# LA MARCA DEL BASICO (23/11): la del baston va en su mano (arbol); con VARITA, el basico del arma principal deja la
	# marca a la mitad desde su primer paso (piso 12 del nivel 1, al subir a nivel 2).
	m["marca_varita"] = BasicoArbol.MARCA_VARITA if p.equipped_off is WandData and Game.saber.linea_extra("varita", p) > 0 else 0.0
	m["mana_reduccion"] = minf(0.25, mana_reduccion)
	m["cast_velocidad_mult"] = cast_base * (1.0 + cast_vel_add)
	m["crit_magico"] = crit_magico
	m["crit_dmg_magico"] = crit_dmg_magico
	return m


# PODER MAGICO de un personaje: lo que MULTIPLICA el daño de un hechizo, igual que fuerza_factor
# multiplica el raw de un golpe. = su Magia × el bakeo de nivel × la amplificacion del arma
# (baston en la main y/o varita en la off). 1.0 = ni Magia ni arma magica.
#
# NO incluye StatsMath.SPELL_DAMAGE_MULT: ese es un multiplicador GLOBAL de todos los hechizos de
# todo el mundo, no dice nada de ESTE personaje, y vive en SpellData.dano_mostrado(). Mezclarlos
# hacia que un tio sin magia leyera "poder ×1.50" en su ficha.
#
# Vive aqui (y no en el menu, que es donde nacio) porque lo necesitan DOS pantallas: la ficha de
# Estadisticas y la de cada hechizo. Con la cuenta duplicada, tarde o temprano dirian cosas distintas.
func poder_magico(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# + el Daño magico % de las runas (09/10): en la pelea va en magic_amp (Runas.aplicar) y aqui no salia.
	return StatsMath.magia_factor(float(p.magia)) * p.base_magia_factor \
		* float(loadout_mods(p)["magic_amp"]) * (1.0 + float(Runas.totales(p).get("dano_magico_pct", 0.0)))


# Extrae los datos POR MANO de un arma (lo que cambia golpe a golpe en dual). Todo sale ya
# RESUELTO de Upgrades.weapon_mods (base × rareza + mejoras × tier del slot): el crit y el
# aturdir ya llevan dentro el campo base del arma, no se le suman aparte (antes se cogian en
# crudo del .tres y la rareza no los tocaba -> obra maestra daba el mismo critico que comun).
func _hand_from(w: WeaponData, slot: String, pj: PersonajeData = null) -> Dictionary:
	var wm := Upgrades.weapon_mods(w, Game.desgaste.tier_mult(Game.desgaste.equip_tier(slot, pj)),
		Game.desgaste.equip_rareza(slot, pj), Game.desgaste.equip_mejoras(slot, pj))
	# DURABILIDAD: un arma gastada pega menos (con tope), y rota se va a los suelos. Solo toca
	# el raw (su daño); no altera motion_value/crit/identidad. Los puños (main null) no se gastan.
	var dur_mult: float = Game.desgaste.durabilidad_mult(Game.desgaste.durabilidad_slot(slot, pj)) if w != null else 1.0
	return {
		"nombre": w.nombre,
		"slot": slot,   # para saber que arma desgastar al golpear (main/off)
		"motion_value": w.motion_value,
		"ataque_arma": float(wm["raw"]) * dur_mult,
		# Con que stat escala (0 Fuerza, 1 Destreza): por mano, como todo lo del arma.
		"escala_des": w.escala_destreza,
		# Si DISPARA (arco, ballesta) y si el virote atraviesa (ballesta): ver CombatTactico.blancos_del_disparo.
		"distancia": Forge.es_de_distancia(w),
		"perfora": int(w.tipo) == WeaponData.Tipo.BALLESTA,
		# Defensa que ignora. Por mano: en dual cada arma trae la suya.
		"penetracion": Upgrades.penetracion_arma(w),
		"crit_bonus": float(wm["crit"]),
		"crit_dmg": float(wm["crit_dmg"]),
		"precision": wm["precision"],
		"dano_tipo": int(w.dano_tipo),
		"aturdir_base": float(wm["aturdir"]),
		# Energia que repone el basico con esta arma (0 = default global de combate). Las pesadas
		# la suben (pegan menos veces). No la escala tier/rareza: es identidad del arma, no potencia.
		"energia_regen": w.energia_ataque,
		# QUE GESTO hace al pegar. Va POR MANO y no en el Combatant a secas porque en dual cada mano
		# lleva su arma: con una daga y una espada corta, cada golpe tiene que verse el suyo. Lo
		# reparte _apply_hand cuando toca esa mano (ver Combatant.advance_hand).
		"fx": int(CombatFX.FX_ARMA.get(int(w.tipo), CombatFX.Estilo.MELEE)),
		# Hasta donde llega en la pelea del mapa. Por mano: en dual cada golpe llega lo que su arma.
		"alcance": w.alcance_real(),
		# EL ARBOL DEL BASICO de este TIPO de arma (23/11): por mano, cada golpe con las mejoras de SU arma.
		"arbol": BasicoArbol.de_mano(Game.saber.basico_de(int(w.tipo), pj), int(w.tipo)) if int(w.tipo) != WeaponData.Tipo.PUNOS else {},
	}


# True si ESTE loadout (con 'main' de principal) admite 'item' en la secundaria.
# Escudo o vacio: siempre (si la principal no es a 2 manos). Arma: debe permitir
# dual y, si la principal solo admite off-hand ligera (espada larga), ser ligera.
# Ademas, no puedes llevar en las dos manos el MISMO objeto: para ir a dual
# necesitas dos armas distintas en el baul.
# 'main' puede ser null (MANOS VACIAS): entonces solo se admite escudo, varita o nada. Un
# arma en la secundaria con la principal vacia seria un descuido, no una jugada: si quieres
# esa espada, va en la PRINCIPAL.
func _secundaria_valida(main: WeaponData, item: Resource) -> bool:
	if main == null:
		return item == null or item is ShieldData or item is WandData
	if main.dos_manos:
		return false
	if item != null and item == main:
		return false   # la misma arma fisica no puede ocupar las dos manos
	if item is WandData:
		# La varita (soporte) va con armas LIGERAS (daga / espada corta / maza peq / estoque)
		# Y con la ESPADA LARGA (que si no solo admite escudo): buena combinacion de soporte.
		# Y a PUÑOS (26/09, lo dijo el: "tiene poca utilidad, pero se puede"), como con las manos vacias.
		return int(main.tipo) in [WeaponData.Tipo.DAGA, WeaponData.Tipo.ESPADA_CORTA,
			WeaponData.Tipo.MAZA_PEQ, WeaponData.Tipo.ESPADA_LARGA, WeaponData.Tipo.ESTOQUE, WeaponData.Tipo.PUNOS]
	if item is WeaponData:
		var w: WeaponData = item
		if not w.puede_dual:
			return false
		if main.off_hand_solo_escudo:
			return false   # este main (espada larga) no admite NINGUN arma en off
	return true   # ShieldData o null

# Equipa un arma en la mano principal; null = DESEQUIPAR (manos vacias, peleas a puños).
# Revalida la secundaria: si la nueva principal no la admite (2 manos, solo-ligera, o manos
# vacias con un arma en la off), la quita.
func equipar_arma(w: WeaponData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if equipo_bloqueado_por_encargo(w, p):
		return
	var prestado_antes: SpellData = Game.saber.hechizo_del_arma(p)   # hay que leerlo ANTES de cambiar de manos
	_quitar_a_los_demas(w, p)
	p.equipped_main = w
	p.equip_meta["main"] = Game.desgaste.meta_de(w)   # null -> meta por defecto: el puño no se mejora
	# La municion que llevaba cargada, si la nueva arma no la dispara, vuelve a la bolsa.
	Game.consumo._soltar_municion_que_no_encaja(p)
	if not _secundaria_valida(w, p.equipped_off):
		p.equipped_off = null
		p.equip_meta["off"] = Game.desgaste._meta_por_defecto()
	# El baston trae su hechizo de serie puesto -- y al soltarlo se lo lleva. Ojo: esta llamada va
	# DESPUES de revalidar la secundaria, porque un main de dos manos tira la varita y con ella su
	# hechizo prestado.
	Game.saber._sincronizar_hechizo_del_arma(p, prestado_antes)

# Equipa la mano secundaria (arma dual o escudo); null = vacia.
func equipar_secundaria(item: Resource, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if not _secundaria_valida(p.equipped_main as WeaponData, item) or equipo_bloqueado_por_encargo(item, p):
		return false
	var prestado_antes: SpellData = Game.saber.hechizo_del_arma(p)
	_quitar_a_los_demas(item, p)
	p.equipped_off = item
	p.equip_meta["off"] = Game.desgaste.meta_de(item)
	Game.saber._sincronizar_hechizo_del_arma(p, prestado_antes)   # la varita trae su hechizo de serie
	return true

# Equipa una pieza de armadura en su slot ("casco", "pecho", ...); null = vacio.
func equipar_armadura(slot: String, pieza: ArmorData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if equipo_bloqueado_por_encargo(pieza, p):
		return
	_quitar_a_los_demas(pieza, p)
	p.set("equipped_" + slot, pieza)
	p.equip_meta[slot] = Game.desgaste.meta_de(pieza)


# EL QUE ESTA DE ENCARGO SE LLEVA SU EQUIPO: ni se le cambia, ni se le quita una pieza para ponersela
# a otro (el _quitar_a_los_demas de arriba lo haria en silencio). Lo miran las funciones de equipar
# como red de seguridad; la UI ya desactiva los botones antes.
func equipo_bloqueado_por_encargo(item: Resource, p: PersonajeData) -> bool:
	if Game.encargos_grupo.esta_de_encargo(p):
		return true
	var quien: PersonajeData = Game.mejora.quien_lleva(item)
	return quien != null and quien != p and Game.encargos_grupo.esta_de_encargo(quien)


# UN objeto, UNA persona. El baul es comun a todo el grupo, asi que al ponerle a alguien una
# espada hay que quitarsela a quien la llevara antes: si no, dos personajes irian con LA MISMA
# instancia y compartirian mejoras, durabilidad y desgaste (pegar con una gastaria la de la otra).
# Se le quita al otro en silencio, que es lo que espera cualquiera al mover una pieza de sitio.
func _quitar_a_los_demas(item: Resource, dueno: PersonajeData) -> void:
	if item == null:
		return
	for otro in Game.plantilla:
		if otro == dueno:
			continue
		for slot in Game.mejora.EQUIP_SLOTS:
			if otro.get("equipped_" + slot) == item:
				otro.set("equipped_" + slot, null)
				if otro.equip_meta.has(slot):
					otro.equip_meta[slot] = Game.desgaste._meta_por_defecto()
				print("[equipo] %s le cede %s a %s" % [otro.nombre, Game.escaparate.item_display_name(item), dueno.nombre])


# Recorre los 5 slots de armadura y combina:
#  - def_bonus: DEF plana SUMADA (defensa_base × motion_def × tier). SIN techo.
#  - reduction: % de reduccion como MEDIA PONDERADA por cobertura (slot vacio = 0),
#    acotada por StatsMath.ARMOR_REDUCTION_MAX.
#  - velocidad_mult: velocidad combinada por cobertura (como las armas). Un slot
#    VACIO aporta el bonus de "sin armadura" (ir ligero); set completo de una
#    categoria = su velocidad; mezclar interpola. Afecta a combate Y mapa.
func armor_mods(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var def_bonus := 0.0
	var mdef_bonus := 0.0    # DEF MAGICA de la armadura (08/10/2026), como la fisica
	var reduction := 0.0
	var reduction_magica := 0.0   # % contra la magia, al reves que la fisica (ver ArmorData)
	var vel_delta := 0.0     # suma ponderada de (velocidad_mult - 1)
	var evasion := 0.0       # esquiva de armadura (mejora Evasion, ligeras/medias)
	var crit_resist := 0.0   # resist. criticos (mejora ResistCrit, pesadas)
	var resist_estados := 0.0  # resist. a estados alterados (mejora Resistencia, KAN-58)
	var rareza_max := 0        # la mejor rareza entre las piezas: escala los topes agregados
	# Tope de esquiva, ponderado por cobertura segun la CLASE de cada pieza (ver EVASION_CAP_TIPO).
	# Un slot vacio no aporta tope: ir sin peto no te hace mas escurridizo que llevar cuero.
	var cap_evasion := 0.0
	var slots := [
		[p.equipped_casco, "casco"], [p.equipped_pecho, "pecho"], [p.equipped_manos, "manos"],
		[p.equipped_pantalones, "pantalones"], [p.equipped_botas, "botas"],
	]
	for s in slots:
		var pieza: ArmorData = s[0]
		# La cobertura sale de cobertura_slot y no de una constante escrita aqui: la ficha de la
		# pieza usa esa misma funcion para decir lo que aporta, y con dos copias podrian discrepar.
		var cob: float = Game.desgaste.cobertura_slot(str(s[1]))
		if pieza == null:
			# Slot vacio: bonus de ir ligero (ponderado por cobertura).
			vel_delta += cob * (SIN_ARMADURA_VEL_MULT - 1.0)
			continue
		var slot: String = str(s[1])
		var meta: Dictionary = Game.desgaste._meta(slot, p)   # tier, rareza y mejoras de una vez (antes, 5 lecturas por pieza)
		var tier: int = int(meta["tier"])
		var rareza: int = int(meta["rareza"])
		rareza_max = maxi(rareza_max, rareza)
		var pm := Upgrades.armor_piece_mods(pieza, Game.desgaste.tier_mult(tier), rareza, meta["mejoras"], tier)
		# DURABILIDAD: una pieza gastada protege menos (con tope), y rota se va a los suelos.
		# Solo toca lo defensivo (DEF y reduccion), no la esquiva/velocidad/identidad.
		var dur_mult: float = Game.desgaste.durabilidad_mult(Game.desgaste.durabilidad_slot(slot, p))
		def_bonus += float(pm["def"]) * dur_mult             # DEF (tier×rareza×mejoras), sin techo
		mdef_bonus += float(pm["mdef"]) * dur_mult           # DEF magica, igual
		reduction += cob * float(pm["reduccion"]) * dur_mult # media ponderada (cobertura suma 1.0)
		reduction_magica += cob * float(pm["reduccion_magica"]) * dur_mult
		vel_delta += cob * (float(pm["vel_mult"]) - 1.0)     # velocidad ponderada
		evasion += float(pm["evasion"])
		cap_evasion += cob * Upgrades.cap_evasion_tipo(int(pieza.tipo))
		crit_resist += float(pm["crit_resist"])
		# PONDERADA POR COBERTURA, como la reduccion: es lo que hace que la armadura completa valga
		# mas que dos piezas sueltas. Sin esto, unos guanteletes rendian lo mismo que un peto y
		# vestirse entero no se notaba en absoluto (ver Upgrades.resist_de_armadura).
		resist_estados += cob * float(pm["resist_estados"])
	# Los topes agregados suben con la MEJOR rareza equipada (la reduccion NO: es de tipo, y su
	# techo es de balance, no de calidad).
	reduction = clampf(reduction, 0.0, StatsMath.ARMOR_REDUCTION_MAX)
	reduction_magica = clampf(reduction_magica, 0.0, StatsMath.ARMOR_REDUCTION_MAX)
	# El tope de esquiva depende de la CLASE de lo que llevas puesto (ver Upgrades.EVASION_CAP_TIPO),
	# ponderado por cobertura: mezclar cuero y hierro da un tope intermedio en vez de regalarte el de
	# la ligera por llevar un guantelete.
	evasion = clampf(evasion, 0.0, Upgrades.cap_rareza(cap_evasion, rareza_max))
	crit_resist = clampf(crit_resist, 0.0, Upgrades.cap_rareza(Upgrades.RESIST_CRIT_CAP, rareza_max))
	# La resist. a ESTADOS NO SE CAPA, y es la excepcion de las cinco: con el cociente de
	# StatusEffects.prob_final no hay ningun valor que haga inmune, asi que un techo solo serviria
	# para que a partir de cierto punto mejorar la armadura dejara de hacer nada. Cada punto rinde
	# menos que el anterior por la propia formula (1/(1+r)), que es el freno bueno.
	resist_estados = maxf(resist_estados, 0.0)
	return {"def_bonus": def_bonus, "mdef_bonus": mdef_bonus, "reduction": reduction,
		"reduction_magica": reduction_magica, "velocidad_mult": 1.0 + vel_delta,
		"evasion_bonus": evasion, "crit_resist": crit_resist, "resist_estados": resist_estados}


# Multiplicador de velocidad de la armadura (para el movimiento en mapa; en combate
# ya va dentro de Combatant.velocidad_mult). 1.0 = neutro.
func armor_speed_mult(pj: PersonajeData = null) -> float:
	return float(armor_mods(pj)["velocidad_mult"])


# --- Peso / capacidad ---
# Cuanto MAS carga el grupo por cada acompañante. Son manos de mas para repartirse los sacos, no un
# zurron entero por cabeza: bajar de tres tiene que dar algo, pero si cada uno sumara su contenedor
# la carga se iria al triple y el peso dejaria de significar nada.
const CARGA_POR_ACOMPANANTE := 0.15

# La capacidad de un contenedor (zurron + mochila) para el GRUPO que baja hoy.
# La Fuerza que lo multiplica es la MEDIA del equipo, no la del que va en cabeza: asi el numero no
# BAILA al cambiar de lider con las teclas 1/2/3 (que es lo que pasaba antes, y encima con una cache
# que ni se recalculaba). Media y no SUMA a proposito: sumando, tres personajes a 333 ya tocarian el
# tope de 999 y a partir de ahi subir Fuerza no daria ni un kilo mas.
# 'saturacion' = la Fuerza media a la que se toca el tope del multiplicador. La pone la MOCHILA
# (ver MOCHILA_FUERZA_SATURACION), asi que el mismo grupo con la misma Fuerza rinde distinto segun
# lo que lleve a la espalda.
# 'grupo' = quienes cargan. Por defecto el equipo que baja hoy, que es el caso de siempre; los
# ENCARGOS pasan su propia cuadrilla, que no tiene por que solaparse con el party.
func _capacidad_con(contenedor: float, saturacion: float, grupo: Array = []) -> float:
	var quienes: Array = Game.party if grupo.is_empty() else grupo
	var suma: float = 0.0
	var n: int = 0
	for pj in quienes:
		# Fuerza CONSOLIDADA, no la visible: si no, al subir de nivel perderias capacidad de carga (el
		# visible vuelve a 0). La consolidada tampoco se desploma al ascender, asi que cumple igual —
		# y ademas espera al altar, como todos los efectos. Mismo criterio que el aguante y la
		# recoleccion (antes esto leia la INTERNA y la carga te subia sin haber descansado).
		#
		# Y con los ESTADOS puestos (_eff). El plato de Fuerza entra por DOS vias distintas y es a
		# proposito: aqui multiplica -eres mas fuerte, luego cargas mas- y ademas suma su mochila_extra
		# plana mas abajo. Antes solo llegaba la plana, y por eso parecia que la Fuerza del plato no
		# hacia nada mas que un saco de regalo.
		suma += Game.excelia.stat_consolidado_eff("fuerza", pj)
		n += 1
	var media: float = suma / float(maxi(1, n))
	var mult: float = 1.0 + clampf(media / maxf(1.0, saturacion), 0.0, 1.0) * fuerza_capacity_bonus_max
	var manos: float = 1.0 + CARGA_POR_ACOMPANANTE * float(maxi(0, n - 1))
	# CARGA EXTRA por ir comido (plato de Fuerza). Va PLANA y al FINAL, fuera de los multiplicadores:
	# es un "cargo un saco mas", no un aumento de lo fuerte que eres, asi que ni la escala la Fuerza
	# ni la multiplica el numero de manos. Y SUMA por persona (cada uno carga lo suyo), por eso sale
	# de la cache estados_mochila de cada ficha y no del lider.
	var extra: float = 0.0
	for pj in quienes:
		extra += pj.estados_mochila
	return contenedor * mult * manos + extra

func capacidad_carga() -> float:
	return _capacidad_con(base_capacity + capacidad_mochila(), mochila_fuerza_saturacion())

func peso_actual() -> float:
	# EL CARBON NO PESA: vive en la carbonera, que no entra en la cuenta (la luz no es equipo opcional sino el
	# requisito para ver, asi que cobrar carga por llevar con que ver seria cobrar dos veces). Cada Monton guarda
	# su peso en cache y solo lo rehace cuando cambia: antes esto recorria la bolsa entera varias veces por frame.
	return Game.cristales.peso() + Game.bolsa.peso()

# Lo que cabe sin empezar a ir lento (nunca negativo).
func peso_libre() -> float:
	return maxf(0.0, capacidad_carga() * Game.overload_threshold - peso_actual())

func ratio_carga() -> float:
	var cap: float = capacidad_carga()
	return 0.0 if cap <= 0.0 else peso_actual() / cap

func esta_sobrecargado() -> bool:
	return ratio_carga() >= Game.overload_threshold
const REFLEJOS_EVASION := 0.05    # Reflejos: +esquiva (baja el evasion_penal)
const ERUDITO_MAGIA := 0.10       # Erudito: +% al amplificador de daño magico
const ENCANT_RAPIDO := 0.15       # Encantamiento rapido: +% de velocidad de casteo
