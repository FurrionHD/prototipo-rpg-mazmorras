# ============================================================
# FUNCIONES DE ability_data.gd, capa 1 (03/12): solo llaman a funciones de esta capa o de las de debajo.
# ============================================================
extends "res://scripts/items/habilidad/campos.gd"
const _PorNivel = preload("res://scripts/items/habilidad/habilidad_por_nivel.gd")

# Lo que roba con la fase de la luna de quien la lanza (-1 = no tiene fases).
func robo_vida_en(fase: int) -> float:
	return robo_vida if robo_vida_fase < 0 or fase == robo_vida_fase else 0.0


static func peso_rayo(bebido: float, tope: float) -> float:
	return PESO_RAYO_MIN + (clampf(bebido / tope, 0.0, 1.0) if tope > 0.0 else 0.0)


static func carga_de_peso(peso: float) -> float:
	return clampf(peso - PESO_RAYO_MIN, 0.0, 1.0)

# ¿Este golpe (0-indexado) se da con el escudo?
func golpe_es_de_escudo(i: int) -> bool:
	if escudo_solo_golpe >= 0:   # (01/12) Tres tiempos: solo ESE es de escudo (mazazo, escudazo, mazazo)
		return i == escudo_solo_golpe
	return (escudo_desde_golpe >= 0 and i >= escudo_desde_golpe) or (escudo_hasta_golpe >= 0 and i <= escudo_hasta_golpe)


# ¿Alguno de sus golpes es de escudo? (para decir en el log con QUE pega cada uno)
func tiene_golpe_de_escudo() -> bool:
	return escudo_desde_golpe >= 0 or escudo_hasta_golpe >= 0 or escudo_solo_golpe >= 0


# ¿TODOS sus golpes son de escudo? Es decir: ¿es una tecnica de escudo entera, y no un ataque de arma
# que ademas remata con el?
#
# Solo lo mira el DIBUJO (ver _resolver_golpe_hab en combat.gd). Un golpe de escudo se pinta como un
# ESCUDAZO por defecto, y esta bien para la Guardia rota o el Aplastamiento -- alli el golpe 0 es del
# arma y el 1 del escudo, y con el estilo de la habilidad para los dos salian dos tajos iguales.
#
# Pero cuando la habilidad ENTERA se da con el escudo, ese respaldo estorba: la Embestida ("bajas el
# hombro detras del escudo y le entras encima") no es un empujon de plancha, es una carga, y sin esto
# no habia forma de que pidiera su propio gesto. La regla queda: el escudazo es el respaldo de un
# golpe de escudo SUELTO; si la tecnica es toda suya y pide dibujo, manda el suyo.
func es_toda_de_escudo() -> bool:
	return escudo_desde_golpe == 0

# La fila de la escalera con un arma de 'tier' ([] = sin escalera).
func imbue_reparto(tier: int) -> Array:
	if imbue_escalera.is_empty():
		return []
	return imbue_escalera[clampi(tier, 1, imbue_escalera.size()) - 1]

# (30/11) DOSIS CARGADAS: la fila de su tier corrida 'peldano' dosis a la derecha, con TOPE 3 (VENENO_MAX_STACKS): 1-2 -> 2-3 y
# 2-3 -> siempre 3. Antes cogia la fila del tier SIGUIENTE, y en los tiers pares eso era el veneno del tramo siguiente (x6-11):
# el Filo con arbol pegaba hasta 37 veces la Puñalada (tanda veneno_tramos). El TIPO de veneno, siempre el del arma.
func imbue_reparto_con(tier: int, peldano: int) -> Array:
	var fila: Array = imbue_reparto(tier).duplicate()
	if fila.is_empty() or peldano <= 0:
		return fila
	for _i in peldano:
		fila.push_front(0.0)
	var tope: int = StatusEffects.VENENO_MAX_DOSIS_FILO   # (30/11, el jefe: "asi no es solo 3, hay prob de una dosis mas")
	while fila.size() > tope:
		var sobra: float = float(fila.pop_back())
		fila[fila.size() - 1] = float(fila[fila.size() - 1]) + sobra
	return fila

# El tope con un arma de 'tier' (-1 = sin tope propio).
func imbue_tope(tier: int) -> int:
	var fila: Array = imbue_reparto(tier)
	return fila.size() if not fila.is_empty() else -1

# "1 acumulación (60 %), 2 (30 %) o 3 (10 %)" (lo usan la ficha y el chip de la imbuicion; pase de textos 06/11).
static func texto_reparto(fila: Array) -> String:
	var partes: Array = []
	for i in fila.size():
		if float(fila[i]) <= 0.0:
			continue   # (24/11) en los tiers pares no se mete 1 sola: no se nombra
		partes.append("%d%s (%d %%)" % [i + 1, ("" if not partes.is_empty() else (" acumulación" if i == 0 else " acumulaciones")),
			roundi(float(fila[i]) * 100.0)])
	if partes.size() <= 1:
		return "1 acumulación" if partes.is_empty() else String(partes[0])
	return ", ".join(partes.slice(0, partes.size() - 1)) + " o " + String(partes[partes.size() - 1])

func es_imbuicion() -> bool:
	return imbue_estado >= 0 and imbue_usos > 0

# PREPARACION (03/10, su decision): Cargar (y Untar) NO acaban el turno. Despues de una solo te deja la OTRA
# preparacion, el basico, Defender o Pasar: nada de habilidades, magia ni objetos (ver combat._preps_turno).
# (26/11) LO QUE ESTA HABILIDAD LE METE DENTRO a su estado con nombre propio (StatusEffects "con_extras"): los numeros de sus
# nodos, en las claves de StatusEffects._TInstancias.EXTRAS. {} si el estado no es suyo o no lleva nada de mas.
# El nombre del estado que pone (el primero de sus efectos), para los textos de los nodos.
func _nombre_estado_principal() -> String:
	if efectos.is_empty() or efectos[0] == null:
		return "?"
	return str(StatusEffects.def(int(efectos[0].estado)).get("nombre", "?"))


# Lo que hace de serie a ESE stat el estado que pone (para el "antes" de Nervio del brazo / de la pierna).
func _stat_base_del_estado(clave: String) -> float:
	if efectos.is_empty() or efectos[0] == null:
		return 1.0
	return float(StatusEffects.def(int(efectos[0].estado)).get(clave, 1.0))


func extras_de_estado(id_estado: int) -> Dictionary:
	var out: Dictionary = {}
	match id_estado:
		StatusEffects.Id.RETADO:   # (30/11) el Duelo de la Provocacion
			if duelo_entre > 0.0:
				out["duelo_entre"] = duelo_entre
			if duelo_mirada > 0.0:
				out["m_atk_mult"] = 1.0 - duelo_mirada
		StatusEffects.Id.CORAZA_ALZADA:   # (30/11) el Muro
			out["muro_v"] = muro_coraza_v
			if muro_pinchos > 0.0:
				out["muro_pinchos"] = muro_pinchos
			if muro_rehace:
				out["muro_rehace"] = muro_coraza_cargas
		StatusEffects.Id.ESCOLTA:   # (30/11) su arbol
			for k in ["esc_pct", "esc_recibe", "esc_anima", "esc_remate", "esc_dos"]:
				if float(get(k)) > 0.0:
					out[k] = float(get(k))
			for k in ["esc_guardia", "esc_tierra", "esc_doble", "esc_jura"]:
				if bool(get(k)):
					out[k] = true
		StatusEffects.Id.AL_ABRIGO:   # (30/11) la Cobertura
			if abrigo_cargas > 0:
				out["abrigo_cargas"] = abrigo_cargas
			if abrigo_anima > 0.0:
				out["abrigo_anima"] = abrigo_anima
			if abrigo_ultima > 0.0:
				out["abrigo_ultima"] = abrigo_ultima
			if abrigo_filas:
				out["abrigo_filas"] = true
			if abrigo_def > 0.0:
				out["m_def_mult"] = abrigo_def
		StatusEffects.Id.FORTALEZA:   # (01/12) el Grito de aliento (la maza)
			if grito_sin_miedo:
				out["grito_sin_miedo"] = true
			if grito_anima:
				out["grito_anima"] = true
			if grito_guerra > 0.0:
				out["grito_guerra"] = grito_guerra
			# (02/12) la Sed de sangre (el hacha): cura con el daño, critico y la que crece con la vida que te falta
			if sed_cura > 0.0:
				out["sed_cura"] = sed_cura
			if sed_critico > 0.0:
				out["f_crit_flat"] = sed_critico
			if sed_peor > 0.0:
				out["sed_peor"] = sed_peor
		# (03/12) EL ARCO Y LA BALLESTA (scripts/ui/combat_tiro.gd)
		StatusEffects.Id.ENRAIZADO:
			for k in ["clav_facil", "clav_tieso"]:
				if float(get(k)) > 0.0:
					out[k] = float(get(k))
			if clav_tiron:
				out["clav_tiron"] = true
		StatusEffects.Id.PRESA:
			out["presa_pct"] = presa_pct
			if presa_barra > 0.0:
				out["presa_barra"] = presa_barra
			if presa_salta:
				out["presa_salta"] = true
		StatusEffects.Id.A_LA_VISTA:
			out["vista_crit"] = vista_critico
		StatusEffects.Id.SENALADO:
			out["senal"] = senala
		StatusEffects.Id.GARFIOS:
			out["garfio"] = clav_garfio
		StatusEffects.Id.DETONADOR:
			out["deto_dano"] = deto_dano
			out["deto_radio"] = deto_radio
			out["deto_empuje"] = deto_empuje
			if deto_coraza:
				out["deto_coraza"] = true
			if deto_cadena > 0.0:
				out["deto_cadena"] = deto_cadena
		StatusEffects.Id.PRESTEZA:
			for k in ["nido_margen", "nido_pies", "nido_firme", "nido_tengo"]:
				if float(get(k)) > 0.0:
					out[k] = float(get(k))
			if nido_raices:
				out["nido_raices"] = true
		StatusEffects.Id.BALUARTE:   # (01/12) el Muro de aliados (la maza)
			for k in ["muro_castigo", "muro_ojo", "muro_capa", "muro_brecha"]:
				if float(get(k)) > 0.0:
					out[k] = float(get(k))
			if muro_castigo_mareo > 0:
				out["muro_castigo_mareo"] = muro_castigo_mareo
			for k in ["muro_castigo_todos", "muro_no_cede"]:
				if bool(get(k)):
					out[k] = true
			if muro_hierro > 0.0:
				out["f_status_resist_flat"] = muro_hierro
		StatusEffects.Id.MARCA:   # (01/12) el Culatazo (Todos a una)
			if marca_crit > 0.0:
				out["marca_crit"] = marca_crit
		StatusEffects.Id.GUARDIA_CARNE:   # (30/11) su arbol, dentro del estado
			for k in ["carne_cierra", "carne_queda", "carne_devuelve", "carne_sangre", "carne_furia", "carne_viva"]:
				if float(get(k)) > 0.0:
					out[k] = float(get(k))
			if carne_capa:
				out["carne_capa"] = true
			if carne_plantado:
				out["carne_plantado"] = true
			if carne_aggro > 0.0:
				out["m_aggro_mult"] = carne_aggro
		StatusEffects.Id.HUECO_SENALADO:
			if marca_ojo_critico > 0.0:
				out["ojo"] = marca_ojo_critico
			if marca_energia_aliados > 0.0:
				out["energia"] = marca_energia_aliados
			if marca_orden:
				out["orden"] = true
			if recarga_si_cae_marcado:
				out["caza"] = true
			if marca_detona > 0.0:
				out["detona"] = marca_detona
		StatusEffects.Id.HERIDA_PROFUNDA:   # (02/12) Cura que duele (Desgarro)
			if herida_cura_duele > 0.0:
				out["herida_duele"] = herida_cura_duele
		StatusEffects.Id.DESJARRETADO:
			if herida_cura_duele > 0.0:
				out["cura_duele"] = herida_cura_duele
			if presa_facil > 0.0:
				out["presa"] = presa_facil
		StatusEffects.Id.NERVIO_TOCADO:
			for k in estado_stat_mult:
				out["m_" + str(k)] = float(estado_stat_mult[k])
			if debil_quita_critico > 0.0:
				out["temblor"] = debil_quita_critico
			if nervio_calambre > 0.0:
				out["calambre"] = nervio_calambre
		StatusEffects.Id.VELO_HUMO:
			if sigilo_esquiva > 0.0:
				out["sig_esquiva"] = sigilo_esquiva
			if sigilo_energia > 0.0:
				out["sig_energia"] = sigilo_energia
			if sigilo_golpe > 0.0:
				out["sig_golpe"] = sigilo_golpe
		StatusEffects.Id.GUARDIA_BUEY:
			if buey_firme:
				out["m_dmg_taken_mult"] = 1.0
			if buey_esquiva > 0.0:
				out["f_evade_flat"] = buey_esquiva
			if buey_paciencia > 0.0:
				out["buey_paciencia"] = buey_paciencia
			if buey_coste > 0.0:
				out["buey_coste"] = buey_coste
			if buey_salpica > 0.0:
				out["buey_salpica"] = buey_salpica
		StatusEffects.Id.JURAMENTO:
			if juramento_def > 0.0:
				out["m_def_mult"] = juramento_def
			if juramento_firmes:
				out["firmes"] = true
			if juramento_aguante > 0.0:
				out["aguante"] = juramento_aguante
			if juramento_piel:
				out["piel"] = true
		StatusEffects.Id.VOZ_MANDO:
			if voz_ataque > 0.0:
				out["m_atk_mult"] = 1.0 + voz_ataque
				out["m_spell_dmg_mult"] = 1.0 + voz_ataque
			if voz_penetra > 0.0:
				out["voz_penetra"] = voz_penetra
		StatusEffects.Id.GUARDIA_VENCIDA:
			if mano_temblorosa > 0.0:
				out["f_precision_flat"] = -mano_temblorosa
			if abre_paso > 0.0:
				out["abre_paso"] = abre_paso
		StatusEffects.Id.OPORTUNISTA:
			if oport_cadena > 0:
				out["op_cadena"] = float(oport_cadena)
			if oport_oculto > 0:
				out["op_oculto"] = float(oport_oculto)
			if oport_energia > 0.0:
				out["op_energia"] = oport_energia
			if oport_dual_entero:
				out["op_dual"] = true
	_PorNivel.extras(self, id_estado, out)
	return out

func es_preparacion() -> bool:
	return cargar_municion > 0 or untar

# ¿SALE DIRECTA, sin el retraso de media barra (CombatPantalla.RETRASO_HABILIDAD)? (26/11, el jefe: "las que se tiran
# instant como esta [Voz de mando] se tiran directo sin ese 50 % de barra hacia atras"). Las imbuiciones, las POSTURAS
# (En guardia, la de la rodela) y las de BUFF: no pegan y todo lo que ponen cae sobre ti o sobre los tuyos.
func sale_directa() -> bool:
	if es_imbuicion() or postura_contraataque:
		return true
	if dano_mult > 0.0:
		return false
	if objetivo_aliado != Objetivo.ENEMIGO or forma_a_aliados:
		return true
	var alguno := false
	for a in efectos:
		if a == null:
			continue
		if a.en_objetivo:
			return false   # pone algo a un enemigo: no es un buff
		alguno = true
	return alguno

# ¿Golpea en área? (modo distinto de NINGUNO). Atajo para la UI y el core de combate.
func es_area() -> bool:
	return area_modo != AreaModo.NINGUNO


# Fracción de daño que recibe cada SECUNDARIO de un SPLASH según cuántos enemigos hay EN TOTAL
# (incluido el principal). Sin decay es fija; con decay baja por cada enemigo por encima de 2, con
# suelo en 0 (nunca daño negativo). El principal no pasa por aquí: siempre pega al 100%.
func secundario_para(n_enemigos: int) -> float:
	var extra: int = maxi(0, n_enemigos - 2)
	return maxf(0.0, area_secundario - area_secundario_decay * float(extra))

func iconos_requisito() -> String:
	var out: String = "✋" if requiere_off_libre else ""
	if requiere_escudo or requiere_off_libre:
		if escudos_tamanos.is_empty():
			out += "" if requiere_off_libre else "🛡"
		else:
			for t in escudos_tamanos:
				out += String(ICONO_TAMANO.get(int(t), "🛡"))
	return out


func texto_requisito() -> String:
	var escudos: Array = []
	for t in escudos_tamanos:
		escudos.append(String(NOMBRE_TAMANO.get(int(t), "un escudo")))
	var de_escudo: String = " o ".join(escudos)
	if requiere_off_libre:
		return "Pide la otra mano libre (a dos manos)%s." % ("" if escudos.is_empty() else " o " + de_escudo)
	if requiere_escudo:
		return "Pide %s en la otra mano." % ("un escudo" if escudos.is_empty() else de_escudo)
	return ""


# ¿Sale con ESTO en la otra mano? La misma regla que Game.saber.pool_habilidades (la mano libre = vacia o con varita).
func vale_con_otra_mano(off) -> bool:
	var libre: bool = off == null or off is WandData
	var escudo_ok: bool = off is ShieldData and vale_con_escudo(off)
	if requiere_escudo and not escudo_ok:
		return false
	if requiere_off_libre and not libre and not escudo_ok:
		return false
	return true


# ¿Vale con este escudo? (para requiere_escudo / requiere_off_libre; ver escudos_tamanos)
func vale_con_escudo(sh: ShieldData) -> bool:
	if sh == null:
		return false
	if escudos_tamanos.is_empty():
		return requiere_escudo
	return escudos_tamanos.has(int(sh.tamano))

# ¿Se puede usar sobre UNO MISMO? No, si lo que hace es ponerse delante de otro: cubrirte a ti mismo
# no mitiga nada y te cobraba la energia igual (playtest del 11/09/2026, el Muro). Sale del campo y no
# de una bandera aparte para que ninguna habilidad nueva de cobertura se olvide de marcarla.
func excluye_al_lanzador() -> bool:
	return protege_turnos > 0 or sigue_al_aliado   # ni cubrirte ni escoltarte a ti mismo


# Nº de impactos (aleatorio dentro del rango; dual usa su rango si lo tiene). 'enemigos' = nº de
# rivales VIVOS: si la habilidad escala por multitud (golpes_extra_por_enemigo), suma golpes
# extra por cada enemigo adicional al primero, con tope (golpes_extra_max).
func num_golpes(manos: int, enemigos: int = 1) -> int:
	var base: int
	if manos >= 2 and golpes_dual_max > 0:
		base = randi_range(maxi(1, golpes_dual_min), maxi(golpes_dual_min, golpes_dual_max))
	else:
		base = randi_range(maxi(1, golpes_min), maxi(golpes_min, golpes_max))
	var por: float = golpes_extra_por_enemigo
	if manos >= 2 and golpes_extra_por_enemigo_dual > 0.0:
		por = golpes_extra_por_enemigo_dual
	if por > 0.0 and enemigos > 1:
		base += mini(golpes_extra_max, int(floor(por * float(enemigos - 1))))
	return base

# Multiplicador del golpe 'i' (0-indexado) segun el loadout. Los primeros golpes_max (el
# tope del rango a UNA mano) van al 100%; los que vengan detras son los que pone la segunda
# arma, y valen dual_golpe_mult. Con 1 mano siempre 1.0.
func mult_golpe(i: int, manos: int) -> float:
	if not mults_golpe.is_empty():
		return float(mults_golpe[mini(i, mults_golpe.size() - 1)])
	if manos >= 2 and golpes_dual_max > 0 and i >= golpes_max:
		return dual_golpe_mult
	return 1.0

# PLAN de golpes: para cada golpe (0..total-1) devuelve {hand, mult}. 'hand' = índice DENTRO de la
# lista de manos que aporta la habilidad (0 = principal/arma, 1 = segunda mano); 'mult' = su
# multiplicador de daño. INTERCALA las manos del dual (principal, segunda, principal, segunda...) en
# vez de agrupar todos los flojos al final: el jugador ve "der izq der izq", no dos fuertes y luego
# dos flojos. El NÚMERO de golpes de cada mano no cambia (mismo daño total), solo el orden. Para
# arma+escudo (mults_golpe) va por índice con una sola mano; con una mano normal, todo al 100%.
func plan_golpes(total: int, manos: int) -> Array:
	var plan: Array = []
	if not mults_golpe.is_empty():
		for i in total:
			plan.append({"hand": 0, "mult": float(mults_golpe[mini(i, mults_golpe.size() - 1)])})
		return plan
	if manos >= 2 and golpes_dual_max > 0:
		var p: int = mini(golpes_max, total)   # golpes de mano PRINCIPAL (100%)
		var s: int = total - p                 # los que pone la SEGUNDA mano (dual_golpe_mult)
		var quiere_principal: bool = true      # se empieza por la principal
		while plan.size() < total:
			if quiere_principal and p > 0:
				plan.append({"hand": 0, "mult": 1.0}); p -= 1
			elif not quiere_principal and s > 0:
				plan.append({"hand": 1, "mult": dual_golpe_mult}); s -= 1
			elif p > 0:                          # se acabó una: se vacía la otra en orden
				plan.append({"hand": 0, "mult": 1.0}); p -= 1
			else:
				plan.append({"hand": 1, "mult": dual_golpe_mult}); s -= 1
			quiere_principal = not quiere_principal
		return plan
	for i in total:
		plan.append({"hand": 0, "mult": 1.0})
	return plan

# Coste de energia segun el loadout (dual gasta mas si tiene coste propio).
# (25/11) LA FUERZA Y LA PROBABILIDAD DE UN ESTADO DE ESTA HABILIDAD, con lo que le hayan puesto los nodos (efectos_*_de).
func mult_de_efecto(a) -> float:
	return float(efectos_mult_de.get(int(a.estado), a.mult)) if a != null else 0.0


func prob_de_efecto(a) -> float:
	return float(efectos_prob_de.get(int(a.estado), a.prob)) if a != null else 0.0


func coste(manos: int) -> float:
	if manos >= 2 and coste_energia_dual > 0.0:
		return coste_energia_dual
	return coste_energia


static func _turnos_txt(n: int) -> String:
	return "%d turno%s" % [n, "" if n == 1 else "s"]


static func _clavadas_max() -> int:
	return int(StatusEffects.def(StatusEffects.Id.FLECHAS_CLAVADAS).get("max_stacks", 5))


# Texto del ÁREA de las que aun se resuelven como en la FILA (sin huella en el mapa: forma_apunte o forma < 0). "" si no
# golpea en area. 'rec' = como se llama a quien la recibe ("enemigo" / "objetivo").
func _area_txt(rec: String = "enemigo") -> String:
	match area_modo:
		AreaModo.SPLASH:
			var alcance: String = "todos los %ss" % rec if area_max >= 99 else "hasta %d %ss" % [area_max, rec]
			var base: String = "Salpica a %s: los adyacentes reciben un %s de ese daño." % [
				alcance, _pct_txt(area_secundario)]
			if area_secundario_decay > 0.0:
				return base + " Ese daño se reduce en un %s por cada %s de más." % [_pct_txt(area_secundario_decay), rec]
			return base
		AreaModo.BARRIDO:
			var alcance2: String = "todos los %ss" % rec if area_max >= 99 else "hasta %d %ss" % [area_max, rec]
			return "Alcanza a %s a la vez; el daño se reduce en un %s por cada %s de más." % [
				alcance2, _pct_txt(1.0 - area_falloff), rec]
	return ""


static func _oport_usos_de(a: AbilityData) -> int:
	return a.oport_usos if a.oport_usos > 0 else int(StatusEffects.def(StatusEffects.Id.OPORTUNISTA).get("usos", 5))


static func _oport_pct_de(a: AbilityData) -> float:
	return a.oport_seguimiento if a.oport_seguimiento > 0.0 \
		else float(StatusEffects.def(StatusEffects.Id.OPORTUNISTA).get("seguimiento_pct", 0.75))

# «escudo», «escudo pequeño», «escudo normal o escudo grande»
func _escudos_txt() -> String:
	if escudos_tamanos.is_empty():
		return "escudo"
	var n: Array = []
	for tm in escudos_tamanos:
		n.append(_NOMBRE_TAMANO_ESCUDO[clampi(int(tm), 0, _NOMBRE_TAMANO_ESCUDO.size() - 1)])
	return " o ".join(PackedStringArray(n))


# (01/12) "1 carga" / "2 cargas"
static func _cargas_txt(n: int) -> String:
	return "%d carga%s" % [n, "" if n == 1 else "s"]


# (01/12) un numero corto: 2 -> "2", 1,5 -> "1,5"
static func _num_txt_corto(f: float) -> String:
	return str(int(f)) if is_equal_approx(f, roundf(f)) else ("%.1f" % f).replace(".", ",")


static func _pct_entero(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func casillas_txt(px: float) -> String:
	var v: float = maxf(0.5, roundf(px / CASILLA_PX * 2.0) / 2.0)
	if is_equal_approx(v, 0.5):
		return "media casilla"
	if is_equal_approx(v, 1.0):
		return "1 casilla"
	var t: String = str(roundi(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v).replace(".", ",")
	return "%s casillas" % t


# El ELEMENTO DEL ARMA (17/11, su peticion: "no lo descartes"): hoy todas las armas son fisicas sin elemento, asi que
# NINGUNO. Si algun dia hay armas elementales, se mira aqui y todas las fichas lo dicen solas.
static func elemento_de_arma(_quien = null) -> int:
	return Elementos.Elemento.NINGUNO


# «del Ataque de quien la usa» / «de su Ataque» (y el magico y la Defensa del escudazo).
func _base_txt(de_enemigo: bool, escudo: bool) -> String:
	var stat: String = "Defensa física" if escudo else ("Ataque mágico" if es_magico else "Ataque físico")
	if de_enemigo:
		return "de su %s" % stat
	return ("de la %s de quien la usa" % stat) if escudo else ("del %s de quien la usa" % stat)


static func _solo_numero(ref: float) -> bool:
	return ref > 0.0 and modo_cifras == ModoCifras.NUMERO


# Un numero de daño: sin decimales si es grande, con uno y coma si es pequeño («48», «3,5»).
static func num_txt(v: float) -> String:
	if v >= 10.0 or is_equal_approx(v, roundf(v)):
		return str(roundi(v))
	return ("%.1f" % v).replace(".", ",")


# Lo que vale el 100 % de la stat de la que sale el daño, con 'quien' (un Combatant): su Ataque, su Ataque magico o lo
# que pega con el escudo. 0 sin nadie delante.
func _ref_de(quien, escudo: bool) -> float:
	if quien == null or not (quien is Object) or not quien.has_method("atk"):
		return 0.0
	var vistos = quien.get("ataques_vistos")   # (17/12) en el espejo, los de quien ejecuta la pelea
	if vistos is Array and vistos.size() > 1 and not es_magico:
		return float(vistos[1]) / StatsMath.ESCUDO_DEF_A_ATAQUE if escudo else float(vistos[0])
	if escudo:
		return float(quien.atk_escudo()) / StatsMath.ESCUDO_DEF_A_ATAQUE if quien.has_method("atk_escudo") else 0.0
	if es_magico:
		return float(quien.atk_magico()) if quien.has_method("atk_magico") else 0.0
	return float(quien.atk())


# Tope de golpes que da con esas manos (sin contar los extra por multitud). Las frases de la ficha
# lo necesitan: mirando maxi(golpes_max, golpes_dual_max) se decia "en cada golpe" en una habilidad
# que a UNA mano da uno solo.
func num_golpes_max(manos: int) -> int:
	if manos >= 2 and golpes_dual_max > 0:
		return golpes_dual_max
	return golpes_max


# Rango de golpes como texto ("1", "2", "1-2") para el 'manos' dado.
func _golpes_txt(manos: int) -> String:
	var lo: int = golpes_min
	var hi: int = golpes_max
	if manos >= 2 and golpes_dual_max > 0:
		lo = golpes_dual_min
		hi = golpes_dual_max
	return str(lo) if lo == hi else "%d-%d" % [lo, hi]


# Con la primera letra en mayuscula (las frases que empiezan por un sujeto que puede ir callado).
static func _mayus(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t


# "150 %", "37,5 %": coma decimal y espacio antes del % (guia de textos).
static func _pct_txt(f: float) -> String:
	var v: float = f * 100.0
	if is_equal_approx(v, roundf(v)):
		return "%d %%" % roundi(v)
	return "%s %%" % ("%.1f" % v).replace(".", ",")


# Los golpes de mas por enemigo, sin medios golpes: 0,5 por enemigo = "1 golpe más por cada 2 enemigos de más".
func _extra_por_enemigo_txt(por: float) -> String:
	if por < 1.0:
		var cada: int = maxi(2, roundi(1.0 / por))
		return "Da 1 golpe más por cada %d enemigos de más en el combate" % cada
	var n: int = roundi(por)
	return "Da %d golpe%s más por cada enemigo de más en el combate" % [n, "" if n == 1 else "s"]


# LO QUE HACE UN ESTADO QUE SOLO CAMBIA STATS, como HSR (17/11): «reducir el Ataque de ese enemigo en un 20 %» (infinitivo)
# o «aumenta la Velocidad de quien la usa en un 25 %». 'quien' vacio = «su» («reducir su Velocidad...»). "" si el estado
# hace algo mas que cambiar stats (Sangrado, Aturdido...): ese va por su nombre.
static func accion_stats(id: int, mult: float, quien: String, infinitivo: bool) -> String:
	var bonus: Array = StatusEffects._TTextosEstado._bonus(id, mult, 1.0)
	if bonus.is_empty():
		return ""
	var trozos: Array = []
	var signo_antes: int = 0
	for i in bonus.size():
		var p: Array = bonus[i]
		var v: float = float(p[1])
		var signo: int = 1 if v >= 0.0 else -1
		var cuanto: String = ("en un %d %%" if bool(p[2]) else "en %d") % absi(roundi(v))
		var verbo: String = ("aumentar" if signo > 0 else "reducir") if infinitivo else ("aumenta" if signo > 0 else "reduce")
		var s: String
		if i == 0 and quien != "":
			s = "%s %s %s de %s %s" % [verbo, String(p[3]), String(p[0]), quien, cuanto]
		elif i == 0 or signo != signo_antes:
			s = "%s su %s %s" % [verbo, String(p[0]), cuanto]
		else:
			s = "su %s %s" % [String(p[0]), cuanto]
		trozos.append(s)
		signo_antes = signo
	var t: String = String(trozos[0]) if trozos.size() == 1 \
		else ", ".join(trozos.slice(0, trozos.size() - 1)) + " y " + String(trozos[-1])
	if int(StatusEffects.def(id).get("max_stacks", 1)) > 1:
		t += " por acumulación"
	return t


# Con UN efecto va todo en una frase; con varios, uno por linea con vineta.
func _lista_efectos(cabecera: String, cosas: Array) -> String:
	if cosas.size() == 1:
		return "%s: %s." % [cabecera, cosas[0]]
	var l: Array = ["%s:" % cabecera]
	for c in cosas:
		l.append("   · %s" % c)
	return "\n".join(l)


func _algun_efecto_al_grupo() -> bool:
	for a in efectos:
		if a != null and not a.en_objetivo and bool(a.get("a_todo_el_grupo")):
			return true
	return false


# "a, b y c" — para que las frases se lean como frases y no como listas separadas por comas.
func _y(cosas) -> String:
	var v: Array = []
	for c in cosas:
		v.append(str(c))
	if v.size() <= 1:
		return "" if v.is_empty() else v[0]
	return "%s y %s" % [", ".join(v.slice(0, v.size() - 1)), v[v.size() - 1]]
