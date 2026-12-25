# ============================================================
# FORMAS Y EFECTOS: forma alargada, daño contra, filo de aire y tirar los efectos
# (tema de combat_habilidades.gd: combat.habilidades.efectos_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _PorNivel = preload("res://scripts/items/habilidad/habilidad_por_nivel.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Resuelve UN golpe de habilidad sobre 'objetivo' con 'escala' extra (área: salpicón o falloff
# del barrido; 1.0 = golpe pleno). Aplica daño, imbuición, maná por golpe y —si la habilidad es
# efectos_por_golpe— sus estados. Devuelve un dict con lo necesario para acumular y loguear.
# 'etq' etiqueta el objetivo en el log cuando hay varios ("" en single-target).
# LA MUNICION DE LA HABILIDAD que se esta soltando (arco y ballesta): su bonus, de que es la punta (la semilla de
# los golpes, ver DistanciaAire.semilla_con_punta), los tiros gastados y a quien le ha entrado cada golpe (para
# clavarlas y recogerlas al final, ver cerrar_tiros_hab).
var _mult_mun: float = 1.0
var _sin_aturdir_ahora: bool = false   # (01/12) Golpe demoledor: este golpe es a uno de alrededor, no aturde
# (26/11, espada corta) PRESA FACIL: los enemigos Lentos de un Corte de tendones con el nodo (la lista es la MISMA en todos: la
# mira StatsMath.critico_espada para contar cuantos siguen Lentos).
var _presas: Array = []


# Tira los efectos de una habilidad sobre 'objetivo' (cada uno con su prob y la resistencia a
# estados del rival). El objetivo va por PARAMETRO, y es el que capturo la accion al lanzarse:
# asi los estados caen sobre el mismo bicho que esta recibiendo los golpes.
# Devuelve los NOMBRES de los que prenden.
# Tira los efectos de una habilidad TUYA. Espejo de _enemy_tirar_efectos, con el que tiene que
# mantenerse a la par: durante mucho tiempo esta rama ignoraba en_objetivo y mandaba TODO al
# enemigo, asi que un auto-buff en un arma se lo quedaba el bicho.
#
#   filtro: "todos" | "objetivo" (solo lo que va al rival) | "self" (solo los buffs propios).
#           Un area llama con "objetivo" por cada enemigo tocado y con "self" UNA sola vez, para
#           que el buff propio no se aplique una vez por bicho.
#   escala_prob / escala_mag: < 1.0 en los SECUNDARIOS de un area. Salen de la FRACCION DE DAÑO que
#           ha encajado ese objetivo, no de un numero a mano: si encaja el 40% del golpe, tiene el
#           40% de la probabilidad. Asi al tocar area_secundario esto se ajusta solo.
# ============================================================
#  EL SET FILO DE AIRE (05/11, la segadora; plan elegant-popping-firefly)
# ============================================================
# Tras un golpe DE ARMA de 'p' (una habilidad 'ab', o el basico con ab = null): la misma forma, ALARGADA, y un corte de
# VIENTO de runa_filo_dano x su golpe a cada enemigo que la alargada toca y la normal NO ('ya'). Cono y circulo: radio
# +runa_filo_mas; linea: +runa_filo_linea de largo; un golpe a uno (o sin forma): una linea de runa_filo_detras px detras
# de 'obj'. Una vez por habilidad. Solo en el mapa y quien lleva la pelea. Devuelve a quien le ha dado (para rematarlos).
const FILO_ANCHO := 18.0


# LA FORMA ALARGADA del Filo de aire: cono y circulo +runa_filo_mas de radio, linea +runa_filo_linea de largo, con la misma
# direccion y lo demas de la normal (de ahi arrancan los giros y los barridos). null si no es una de esas.
static func forma_alargada(f, p: Combatant):
	if f == null or p == null:
		return null
	var f2 = null
	match f.tipo:
		CombatFormas.Tipo.CONO:
			f2 = CombatFormas.cono(f.origen, f.dir, f.radio * (1.0 + p.runa_filo_mas), f.apertura)
		CombatFormas.Tipo.CIRCULO:
			f2 = CombatFormas.circulo(f.centro, f.radio * (1.0 + p.runa_filo_mas))
		CombatFormas.Tipo.LINEA:
			f2 = CombatFormas.linea(f.origen, f.dir, f.largo * (1.0 + p.runa_filo_linea), f.ancho)
	if f2 != null:
		f2.dir = f.dir
		f2.origen = f.origen
		f2.dentro = f.dentro
		f2.tramos = f.tramos
		f2.cortes = f.cortes
		f2.cunas = f.cunas
	return f2

# LO QUE LA HABILIDAD 'ab' DE 'p' LE HARIA A 'v' si fuera su objetivo (06/11, el Filo de aire): sus golpes contra UNO,
# con el plan de manos y de escudo, cada uno con su esquiva y su critico, x dano_mult, el multiplicador del golpe, la
# municion y el Daño de habilidades (lo mismo que _resolver_golpe_hab, sin escudos de subditos ni efectos). Sin habilidad
# (el basico), un golpe de arma. -1 si los esquiva todos. 'sin_esquiva' (01/12): la esquiva ya se ha tirado aparte (el
# estampado) o no toca.
func dano_de_habilidad_contra(p: Combatant, ab: AbilityData, v: Combatant, sin_esquiva: bool = false) -> float:
	if ab == null:
		var rb: Dictionary = StatsMath.resolve_attack(p, v, _pantalla.pasivas_mult.enemigo_defiende(v, p))
		return -1.0 if rb.get("evaded", false) else float(rb["damage"])
	var idxs: Array = p.ability_hand_indices(ab)
	var manos: int = maxi(1, idxs.size())
	var golpes: int = ab.num_golpes(manos, 1)
	var plan: Array = ab.plan_golpes(golpes, manos)
	var total: float = 0.0
	var alguno: bool = false
	for i in golpes:
		if not idxs.is_empty():
			p.set_active_hand(idxs[mini(int(plan[i]["hand"]), idxs.size() - 1)])
		var atk_ov: float = p.atk_escudo() if ab.golpe_es_de_escudo(i) else -1.0
		# (01/12) MANO SEGURA tambien aqui: sin esto, el Choque en cadena / Aplastado / Filo de aire de una habilidad que no
		# falla se podian esquivar (la prueba de la Embestida fallaba 1 de cada 5).
		var r: Dictionary = StatsMath.resolve_attack(p, v, _pantalla.pasivas_mult.enemigo_defiende(v, p), atk_ov, ab.crit_extra,
			ab.penetracion_extra, not ab.infalible and not sin_esquiva)
		if r.get("evaded", false):
			continue
		alguno = true
		total += float(r["damage"]) * ab.dano_mult * float(plan[i]["mult"]) * _mult_mun * (1.0 + p.runa_dano_hab)
	return total if alguno else -1.0

func filo_de_aire(p: Combatant, ab: AbilityData, ya: Array, obj: Combatant) -> Array:
	var out: Array = []
	if p == null or p.runa_filo_dano <= 0.0 or _pantalla._espejo \
			or not _pantalla._aliados.has(p) or not p.is_alive():
		return out
	if ab != null and (ab.dano_mult <= 0.0 or ab.forma_a_aliados or ab.es_magico):
		return out
	var t = _pantalla.turno_mapa
	var nuevos: Array = []
	var f = t.formas_golpe.forma_de(ab, p, t.apunte) if ab != null and int(ab.forma) >= 0 else null
	var f2 = forma_alargada(f, p) if f != null else null
	if f2 != null:
		for e in _pantalla._vivos():
			if not ya.has(e) and not (e as Combatant).no_elegible() and t.cuerpo_de(e) != null and f2.toca(t.bulto_de(e)):
				nuevos.append(e)
	elif obj != null and t.cuerpo_de(obj) != null:
		for e in t.charcos.en_linea_detras(p, obj, p.runa_filo_detras, FILO_ANCHO):
			if not ya.has(e) and not (e as Combatant).no_elegible():
				nuevos.append(e)
	var partes: Array = []
	# SE PINTA CON EL GOLPE DE SU ARMA, tenido de viento (CombatTactico._TDibujos._on_dibujo_mapa lo reconoce por el elemento).
	var est: int = _pantalla.efectos._estilo_de_habilidad(ab, p)
	for e in nuevos:
		var v: Combatant = e
		# (06/11, lo pidio el jefe) De LO QUE LA HABILIDAD LE HARIA, no de un basico: una habilidad cara y fuerte
		# alarga un corte fuerte.
		var base: float = dano_de_habilidad_contra(p, ab, v)
		if base < 0.0:
			_pantalla.efectos._fx_golpe(p, v, 0.0, false, true, Elementos.Elemento.VIENTO, est, 0.7, false)
			partes.append("%s lo esquiva" % _pantalla._etq(v))
			continue
		var mult: float = Elementos.mult_recibido(Elementos.Elemento.VIENTO, v)
		var d: float = maxf(0.1, base * p.runa_filo_dano * mult)
		v.take_damage(d)
		_pantalla.efectos._fx_golpe(p, v, d, false, false, Elementos.Elemento.VIENTO, est, 0.7, false,
			"", AbilityData.Gesto.AUTO, null, 0, mult)
		_pantalla.efectos.verdadero.de_golpe(p, v, d, false)   # (13/12)
		_pantalla.pasivas_mult._apuntar_dano(v, d, p)
		out.append(v)
		partes.append("%s %s" % [_pantalla._etq(v), _pantalla._n(d)])
	if not partes.is_empty():
		_pantalla._update_hp()
		_pantalla._log_extra("💨 Filo de aire: el corte de %s sigue de largo (%s)" % [p.nombre, ", ".join(partes)])
	return out


func _tirar_efectos_habilidad(ab: AbilityData, objetivo: Combatant, fue_critico: bool = false,
		filtro: String = "todos", escala_prob: float = 1.0, escala_mag: float = 1.0) -> Array:
	var out: Array = []
	for a in ab.efectos:
		if a.estado < 0:
			continue
		if a.solo_crit and not fue_critico:
			continue   # efecto reservado al critico (p.ej. 2o sangrado de la Punalada)
		var al_enemigo: bool = a.en_objetivo
		if filtro == "objetivo" and not al_enemigo:
			continue
		if filtro == "self" and al_enemigo:
			continue
		# A QUIEN cae. Los buffs propios pueden ir a todo el grupo (grito del tanque) o a UN aliado
		# que has elegido tu (Égida menor, Chispa vinculada): eso lo sabe _hab_objetivo_aliado, que
		# devuelve al que lanza cuando la habilidad no pregunta por nadie. Antes ponia `_player` a
		# pelo, asi que el escudo que le echabas al tanque te lo quedabas tu.
		var destinos: Array = []
		if al_enemigo:
			destinos.append(objetivo)
		elif a.a_todo_el_grupo:
			for al in (_hab._aliados_mapa if _hab._aliados_mapa != null else _pantalla._aliados_vivos()):
				destinos.append(al)
		elif _hab._aliados_mapa != null and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO \
				and _pantalla._hab_aliado == null:
			pass   # en el mapa, apuntada a uno de los tuyos que ya no estaba: no se cae al que la lanza
		elif ab.sigue_al_aliado:
			# La Escolta: el estado es TUYO (entras tu detras); el elegido es a quien sigues.
			var seguido: Combatant = _pantalla._hab_objetivo_aliado()
			if seguido != null and seguido != _pantalla._player:
				destinos.append(_pantalla._player)
				_pantalla._player.escoltando_a = seguido
		else:
			destinos.append(_pantalla._hab_objetivo_aliado())
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		for d in destinos:
			if d == null or not d.is_alive() or d.es_inmune(a.estado):
				if al_enemigo and d != null and d.is_alive():
					_pantalla.control_golpe.aviso_inmune(d, _pantalla._player)
				continue
			# Solo lo que le LANZAS a alguien se resiste; un buff tuyo siempre prende (igual que
			# en los hechizos, ver _aplicar_estado_hechizo).
			var p: float = ab.prob_de_efecto(a) if ab != null else a.prob   # (25/11) la que le pongan los nodos
			# (02/12) RUGIDO DE RACHA (Grito de guerra): si este grito llena la racha, su primer estado entra seguro
			var seguro: bool = al_enemigo and _hab.grandes.prob_segura and ab != null and not ab.efectos.is_empty() and a == ab.efectos[0]
			if al_enemigo:
				# ATURDIR: la probabilidad de la habilidad es solo la BASE; encima suma el aturdir
				# del ARMA (que ya viene con Peso y rareza aplicados, ver Game.ficha._hand_from). Sin esto,
				# mejorar Peso no le hacia nada a Golpe sismico ni a Aplastamiento.
				var base: float = p
				if a.estado == StatusEffects.Id.ATURDIDO:
					if _sin_aturdir_ahora:
						continue   # (01/12) Golpe demoledor: a los de alrededor no los aturde, solo al del centro
					base += _pantalla._player.aturdir_base + _pantalla._player.aturdir_de_estados()
				# Y de ahi a la puerta comun, como todo lo demas: la resistencia del bicho al control,
				# su afinidad y el estado Rayo entran ya dentro (ver Combatant.resist_estados).
				p = StatusEffects.prob_final(base * escala_prob * (ab.efectos_prob_mult if ab != null else 1.0),
					_pantalla._player, d, a.estado)
				if seguro:
					p = 1.0
			# CADA CARGA SU TIRADA (Arteria): las cargas de mas que le da el arbol tiran cada una por su cuenta.
			var cargas: int = maxi(1, a.stacks)
			var por_carga: bool = al_enemigo and ab != null and ab.efectos_cargas_extra > 0
			if por_carga:
				cargas += ab.efectos_cargas_extra
				var entran: int = 0
				for _k in cargas:
					if randf() < p:
						entran += 1
				if entran == 0:
					continue
				cargas = entran
			elif randf() >= p:
				continue
			# (10/10) del golpe REAL que le acaba de entrar (ya lleva su escala); si no viene de un golpe, como siempre
			var mag_real: float = StatusEffects.magnitud_del_golpe(int(a.estado), d if al_enemigo else null,
				float(a.fraccion_golpe)) if a.magnitud < 0.0 else -1.0
			var mag: float = mag_real if mag_real >= 0.0 else StatusEffects.app_magnitude(a, _pantalla._player.atk(),
				_pantalla._player.motion_value,
				_pantalla._player.atk() * (ab.dano_mult if ab != null and ab.dano_mult > 0.0 else 1.0)) * escala_mag
			# (02/12) HERIDA QUE NO CIERRA (Segar): lo que hace por turno, x esto
			if ab != null and ab.efectos_mag_de.has(int(a.estado)) and mag > 0.0:
				mag *= float(ab.efectos_mag_de[int(a.estado)])
			# N stacks por tirada, igual que la rama enemiga. Antes se aplicaba siempre 1 e
			# ignoraba a.stacks: la primera habilidad que lo use tiene que funcionar sin acordarse.
			# DOS MENTES: un aturdir que pilla un area le da a las dos cabezas.
			d.aturdir_en_area = ab != null and (ab.es_area() or (ab.forma >= 0 and not ab.forma_solo_primero))
			# (24/11) SOMBRA LARGA: los estados que se pone quien la usa duran mas.
			var turnos_a: int = a.turns
			# (25/11) HERIDA QUE SE ABRE: los que causa a los enemigos, turnos de mas.
			if al_enemigo and ab != null and ab.efectos_turnos_enemigo > 0:
				turnos_a = (a.turns if a.turns > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + ab.efectos_turnos_enemigo
			# (03/12) DE UN TIRON (Virote de clavo): su Sangrado tiene que aguantar mas que el Enraizado que lo arranca.
			if al_enemigo and ab != null and ab.clav_tiron and int(a.estado) == StatusEffects.Id.SANGRADO:
				turnos_a = (turnos_a if turnos_a > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + AbilityData.TIRON_SANGRA
			if not al_enemigo and ab != null and ab.efectos_turnos_extra > 0:
				turnos_a = (a.turns if a.turns > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + ab.efectos_turnos_extra
			var mv: Array = preload("res://scripts/core/estados/veneno_jugador.gd").mag_y_nivel(a.estado, _pantalla._player, d, _pantalla._player.runa_mag(a.estado, mag, d))   # (25/12) de tu basico
			for _s in cargas:
				d.apply_status(a.estado, _pantalla._player.runa_turnos(a.estado, turnos_a), mv[0], 1, false, a.cap,
					ab.mult_de_efecto(a) if ab != null else a.mult, 1.0, -1, mv[1])
			# (02/12) AL ENTRARLE ESE ESTADO (El miedo debilita, Pierden la guardia; Alimentarse del miedo, Sangre que alimenta).
			if al_enemigo and ab != null and int(a.estado) == ab.al_entrar_estado and d.has_status(int(a.estado)) \
					and not d.ultimo_control_cargas:
				if ab.al_entrar_pone >= 0 and not d.es_inmune(ab.al_entrar_pone):
					d.apply_status(ab.al_entrar_pone, ab.al_entrar_turnos)
					out.append("·" + str(StatusEffects.def(ab.al_entrar_pone).get("nombre", "?")))
				if ab.al_entrar_cura > 0.0:
					_pantalla._player.heal(ab.al_entrar_cura * _pantalla._player.max_hp)
			# (26/11, espada corta) APROVECHAR EL HUECO: energia por cada enemigo al que le entra el estado de la habilidad.
			if al_enemigo and ab != null and ab.energia_por_estado > 0.0 and not ab.efectos.is_empty() and a == ab.efectos[0]:
				_pantalla._player.regen_energy(ab.energia_por_estado * _pantalla._player.max_energy)
				out.append("%s recupera %d de energía" % [_pantalla._player.nombre,
					roundi(ab.energia_por_estado * _pantalla._player.max_energy)])
			# (26/11) ESTADO CON NOMBRE PROPIO: lleva dentro quien lo puso, con que habilidad y lo de sus nodos (Instance.extras).
			if ab != null and bool(StatusEffects.def(a.estado).get("con_extras", false)):
				var inst_e = d.get_status(int(a.estado))
				if inst_e != null:
					inst_e.sumar_autor(_pantalla._player, ab, ab.extras_de_estado(int(a.estado)))
					_PorNivel.vida_carne(d, inst_e)
			# ORDEN DE ATAQUE (Señalar el hueco): al señalado se le quita el sigilo.
			if al_enemigo and ab != null and int(a.estado) == StatusEffects.Id.HUECO_SENALADO:
				if ab.marca_orden:
					for sg in [StatusEffects.Id.SIGILO, StatusEffects.Id.VELO_HUMO, StatusEffects.Id.EN_SOMBRAS]:
						if d.has_status(sg):
							d.quitar_estado(sg)
							out.append("%s queda a la vista" % d.nombre)
			# PRESA FACIL (Corte de tendones): los Desjarretados de ESTE corte se cuentan juntos (Instance.vinculo).
			if al_enemigo and ab != null and int(a.estado) == StatusEffects.Id.DESJARRETADO and ab.presa_facil > 0.0:
				if not _presas.has(d):
					_presas.append(d)
				var inst_p = d.get_status(StatusEffects.Id.DESJARRETADO)
				if inst_p != null:
					inst_p.vinculo = _presas
			# (25/11) TEMBLOR (Punzada): su Nervio tocado le baja tambien el critico (en SU copia del estado, como el Oportunista).
			if al_enemigo and ab != null and ab.debil_quita_critico > 0.0 and int(a.estado) == StatusEffects.Id.NERVIO_TOCADO:
				var inst = d.get_status(StatusEffects.Id.NERVIO_TOCADO)
				if inst != null:
					var dd: Dictionary = (inst.d as Dictionary).duplicate()
					dd["crit_flat"] = -ab.debil_quita_critico
					inst.d = dd
			# "·" = causado al golpeado (CombatPantalla._frase_estados lo junta en "Causa X"). El buff que se pone el que la
			# usa y se llama como ella (Guardia de carne) no se repite: "usa Guardia de carne" ya lo dice.
			if al_enemigo and int(a.estado) == StatusEffects.Id.ATURDIDO and d.has_status(StatusEffects.Id.ATURDIDO) \
					and not d.ultimo_control_cargas:
				_hab._aturdio_hab = true
				out.append_array(_hab.maza_hab.animo_por_aturdir(_pantalla._player))
			if al_enemigo:
				# (01/12) un control que solo ha llenado parte de su barra: lo que lleva, no "Causa Aturdido"
				out.append("·" + (d.texto_barra(int(a.estado)) if d.ultimo_control_cargas else nom))
			elif not (d == _pantalla._player and ab != null and nom == ab.nombre):
				out.append("%s recibe %s" % [d.nombre, nom])
	# (25/11) CLAVADO / CLAVARLO: si queda con el estado de la habilidad (Nervio tocado, Desjarretado), una tirada de Enraizado 1
	# turno (con su escala, como los demas estados).
	if filtro != "self" and ab != null and ab.enraiza_si_lento > 0.0 and objetivo != null and objetivo.is_alive() 			and not ab.efectos.is_empty() and ab.efectos[0] != null and objetivo.has_status(int(ab.efectos[0].estado)) and not objetivo.es_inmune(StatusEffects.Id.ENRAIZADO) 			and randf() < StatusEffects.prob_final(ab.enraiza_si_lento * escala_prob, _pantalla._player, objetivo,
				StatusEffects.Id.ENRAIZADO):
		objetivo.apply_status(StatusEffects.Id.ENRAIZADO, 1)
		out.append("·" + str(StatusEffects.def(StatusEffects.Id.ENRAIZADO).get("nombre", "?")))
	return out
