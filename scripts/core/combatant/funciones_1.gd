# ============================================================
# FUNCIONES DE combatant.gd, capa 1 (03/12): solo llaman a funciones de esta capa o de las de debajo.
# ============================================================
extends "res://scripts/core/combatant/campos.gd"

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

# ---- EL ARBOL DEL BASICO EN LA PELEA (23/11, basico_arbol.gd) ----
# Lo de la mano ACTIVA (Game.ficha._hand_from -> "arbol"): {"tipo", "dano", "energia", "mana_extra", "marca", "fac" {id: valor},
# "rangos" {id: rango}}. Vacio en los enemigos y con los puños.
func arbol_mano() -> Dictionary:
	return hands[_hand_idx].get("arbol", {}) if hands.size() > 0 else {}

# El valor de una facultad en la mano activa (0 = no la tiene).
func fac(id: String) -> float:
	return float((arbol_mano().get("fac", {}) as Dictionary).get(id, 0.0))

func fac_e(id: String) -> float:
	return float(fac_escudo.get(id, 0.0))
# La capa de los nodos de escudo para el escudo que lleva (0 sin escudo): ShieldData.CAPA_NODO por su tamaño.
func capa_escudo_nodo() -> float:
	if fac_escudo_tipo < 0:
		return 0.0
	return float(ShieldData.CAPA_NODO[clampi(fac_escudo_tipo - BasicoArbol.ESCUDO_TIPO, 0, 2)])

# Lo que lleva de la Recarga rapida en su Presteza.
func nido(clave: String, defecto = 0.0):
	var pr = get_status(StatusEffects.Id.PRESTEZA)
	return pr.extra(clave, defecto) if pr != null else defecto


# (01/12) GRITO DE GUERRA (Grito de aliento): con su Fortaleza, sus golpes aturden este tanto mas (probabilidad base).
func aturdir_de_estados() -> float:
	var f = get_status(StatusEffects.Id.FORTALEZA)
	return float(f.extra("grito_guerra", 0.0)) if f != null else 0.0

# (30/11) PLANTADO EN CARNE (Guardia de carne): ni empujones ni retrasos.
func carne_plantado() -> bool:
	var g = get_status(StatusEffects.Id.GUARDIA_CARNE)
	return g != null and bool(g.extra("carne_plantado", false))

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

# Multiplicador de daño del hechizo por Foco arcano: 1+FOCO_BONUS si tienes carga (la GASTA),
# 1.0 si no. Lo llama combat.gd al disparar un hechizo OFENSIVO (los de buff/debuff no gastan).
func consumir_foco() -> float:
	if foco_cargas > 0:
		foco_cargas -= 1
		return 1.0 + FOCO_BONUS
	return 1.0

# En rabia: vivo y por debajo de su umbral de vida. Sale de la vida, que ya viaja al espejo: lo ven igual todas las
# pantallas sin mandar nada. (No vuelve atras aunque se cure: el umbral lo cruza la vida, y curarse por encima es raro;
# si pasa, se le pasa la rabia.)
func en_rabia() -> bool:
	return rabia_umbral > 0.0 and is_alive() and max_hp > 0.0 and current_hp / max_hp < rabia_umbral

# EN EL AIRE (la gargola cargando su Picado, 30/09): los golpes cuerpo a cuerpo de los tuyos no le llegan; la magia (y
# las armas a distancia, cuando las haya) si. Lo marca la habilidad que carga (AbilityData.eleva).
func volando() -> bool:
	return charging != null and charging.eleva

func en_el_aire() -> bool:
	return vuela or volando()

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


# La Esquiva de mas en LUNA NUEVA del set (StatsMath, como un buff de esquiva).
func luna_esquiva() -> float:
	return runa_luna_esq if runa_luna and fase_luna == FASE_NUEVA else 0.0


# El daño magico de mas en LUNA LLENA del set (StatsMath, el de los hechizos). El del Cazador va por su lado.
func mult_luna_magia_runa() -> float:
	return 1.0 + luna_magia if runa_luna and fase_luna == FASE_LLENA else 1.0


# ¿Recita dos frases este turno? (LUNA LLENA del set)
func luna_dos_frases() -> bool:
	return runa_luna and fase_luna == FASE_LLENA

# Los tramos de rabia que lleva ahora (sale de la vida, que ya viaja al espejo: lo ven igual todas las maquinas).
func rabia_tramos() -> int:
	if rabia_tramo <= 0.0 or max_hp <= 0.0 or not is_alive():
		return 0
	return mini(rabia_tramos_max, floori((1.0 - current_hp / max_hp) / rabia_tramo + 0.0001))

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
	if es_muro:
		return true   # (14/12) un trozo de muro es piedra
	if inmune_estados.has(id) or Elementos.inmunidades_de(elemento).has(id):
		return true
	if (id == StatusEffects.Id.MIEDO or id == StatusEffects.Id.DEBIL) and has_status(StatusEffects.Id.FORTALEZA) \
			and bool(get_status(StatusEffects.Id.FORTALEZA).extra("sin_miedo", false)):
		return true   # (10/12) SIN MIEDO (arbol de Fortaleza)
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


# (20/11) LA LUNA CRECIENTE del Cazador lunar: mas rapido ese turno.
func mult_luna_vel() -> float:
	return 1.0 + luna_vel if fase_luna == FASE_CRECIENTE else 1.0


# ¿Sus stats van por la formula MULTIPLICATIVA? El jugador siempre; los enemigos solo con las reglas nuevas encendidas
# (StatsMath.reglas_nuevas, de serie apagadas). Ojo: stats_multiplicativas TAMBIEN significa "es personaje" (Voluntad,
# fichas...): por eso no se toca, se pregunta aqui.
func _multiplicativa() -> bool:
	return stats_multiplicativas or StatsMath.reglas_nuevas

# Penalizacion de velocidad de la postura de guardia (1.0 = sin postura).
func _guardia_spd() -> float: return guardia_spd_mult if en_guardia else 1.0

func is_alive() -> bool:
	return current_hp > 0.0

func golpe_de_ahora() -> float:
	return _golpe_recibido if _golpe_frame == Engine.get_process_frames() else -1.0

func vida_vista() -> float:
	return vis_hp if vis_hp >= 0.0 else current_hp

func costra_vista() -> float:
	return vis_costra if vis_costra >= 0.0 else costra

func agua_vista() -> float:
	return vis_agua if vis_agua >= 0.0 else runa_escudo_agua

# ¿El escudo de la capa de agua es el de la JAULA DE FARADAY (13/11)? Para pintarlo violeta con nervios (burbuja y tramo).
func escudo_es_jaula() -> bool:
	return runa_jaula > 0.0 and not escudo_luz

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


func en_sombras() -> bool:
	return has_status(StatusEffects.Id.EN_SOMBRAS)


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


# Deshace TODOS los escalados de vida que sigan puestos, dejando max_hp/current_hp en su escala de
# verdad. Se llama AL CERRAR la pelea, antes de volcar la vida en la ficha: si la Guardia de carne
# sigue activa al terminar, la vida del combatiente esta al doble y sin esto se guardaba asi -- y en
# el siguiente combate el clamp contra el max_hp real te la recortaba (o entrabas "curado" del todo).
# El estado en si se queda: es el escalado lo que no puede salir de la pelea.
func deshacer_escalados_hp() -> void:
	for e in statuses:
		if _hp_escalado_por.has(e.id()):
			_al_quitar_status(e)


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


func has_status(id: int) -> bool:
	for e in statuses:
		if e.id() == id:
			return true
	return false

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

func _eficacia_flat() -> float:
	var s: float = 0.0
	for e in statuses:
		s += e.flat_de("eficacia_flat")
	return s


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


# Empezar de cero (otra pelea, o una prueba que quiere un bicho limpio).
func reiniciar_control() -> void:
	ctrl_cargas.clear()
	_ctrl_caidas.clear()
	_ctrl_frio.clear()
	_ctrl_recibio.clear()



# LA CABEZA A LA QUE LE TOCA EL PROXIMO: primero la que queda libre (la B), luego la que enrosca.
func _cabeza_siguiente() -> int:
	return 0 if bool(cabezas_dormidas[1]) else 1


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

func _invalidar_hab() -> void:
	_abilities_eff = null

func _hab_mult(clave: String) -> float:
	var m: float = 1.0
	for e in statuses:
		m *= e.hab_mult(clave)
	return m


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


# Resumen para la UI: "☠x2·3t 🔥·2t". Cadena vacia si no tiene estados.
func status_summary() -> String:
	if statuses.is_empty():
		return ""
	var partes: Array = []
	for e in statuses:
		partes.append(e.etiqueta())
	return " ".join(partes)
