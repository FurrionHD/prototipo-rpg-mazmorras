# ============================================================
#  combat_enemigos.gd  (tema de la pantalla de combate: combat.enemigos)
#  EL TURNO DE LOS ENEMIGOS: a quien atacan, sus habilidades (cargas, invocaciones, golpes y estados),
#  los adornos de efecto y los CONTRAATAQUES de los tuyos (riposte, bloqueo, escolta). Lo demas, a _pantalla.
# ============================================================
extends RefCounted

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Tope de golpes esquivados que cuentan para la Agilidad dentro de UNA habilidad enemiga multi-golpe.
# Sin tope, una habilidad de cinco golpes esquivada entera rendiria cinco veces lo que un ataque
# normal esquivado; con el, esquivar un chaparron sigue valiendo mas que esquivar un golpe suelto
# (es mas dificil) pero no se dispara.
const ESQUIVA_HAB_MAX := 2.0
# LA CAMADA que trae la Llamada (31/10, los mutantes del rey rata): la rata de siempre, o la acorazada si quien llama la
# arma (el Rey del desguace).
const RATA_CAMADA: EnemyData = preload("res://scenes/actors/enemy/rata.tres")
const RATA_ACORAZADA: EnemyData = preload("res://resources/enemigos_invocados/rata_chatarra.tres")


# Empieza una accion enemiga: se abre el cupo de gasto DEFENSIVO de las imbuiciones. Cada accion
# puede costarle a los tuyos UNA carga como mucho, aunque les salve de un estado Y les recorte el
# daño elemental a la vez, y aunque traiga cinco golpes. Ver Combatant.gastar_imbue_defensiva.
# EN EL MAPA, el sorteo de a quien pega ha salido vacio con los tuyos en pie: es que no llega. Se
# dice, y por el registro, que es lo que le llega al espejo: asi el otro jugador ve lo mismo.
func _no_llega(e: Combatant, ab: AbilityData = null) -> void:
	if not _pantalla.tactico or _pantalla._aliados_vivos().is_empty():
		return
	# (10/10, logs del 09/10: la Cornada cargada "se perdia" sin dejar rastro en godot.log) Tambien al registro.
	print("[habilidad enemigo] %s suelta %s y no llega a nadie" % [e.nombre, ab.nombre if ab != null else "su turno"])
	if ab != null:
		_pantalla._set_log("%s suelta %s, pero no llega a nadie. 💨" % [_pantalla._etq(e), ab.nombre])
	else:
		_pantalla._set_log("%s no llega a nadie y se queda a la espera." % _pantalla._etq(e))


func _abrir_turno_enemigo() -> void:
	for c in _pantalla._aliados:
		c.imbue_def_gastada = false
	_pantalla._camada_hecha = false   # la camada salta una vez por accion del rey
	_pantalla._pasiva_hecha.clear()   # sus pasivas de al recibir golpe: una tirada por accion


# Turno de UN enemigo. 'e' es el que ACTUA (no "el enemigo" a secas): con varios en la
# pelea, cada uno gasta su barra, tiene sus cooldowns y carga lo suyo por separado.
func _enemy_turn(e: Combatant) -> void:
	# LA HABILIDAD QUE ESPERABA (CombatPantalla.RETRASO_HABILIDAD): sale ahora, sin turno nuevo (ni estados ni
	# cooldowns). Aturdido no: va por el turno de siempre, que se la interrumpe.
	if e.retrasando and e.charging != null and not e.aturdido():
		_pantalla.registro.abrir(e)
		_abrir_turno_enemigo()
		_llega_retrasada(e)
		return
	if _pantalla._dps_on:
		_pantalla._turnos_enemigo += 1
	_abrir_turno_enemigo()
	if e.has_meta(&"sin_esquiva"):
		e.remove_meta(&"sin_esquiva")   # (02/12) Suelo traicionero: le llega su turno y recupera el pie
	# Sus CHARCOS (la Savia del trent) se secan un turno suyo mas (CombatTactico.charcos_turno_enemigo).
	if _pantalla.tactico:
		_pantalla.turno_mapa.charcos_turno_enemigo(e)
		if not e.is_alive():   # (02/12) lo ha tumbado el Temblor que sigue (ya dado por caido en golpe_de_zona)
			if _pantalla._vivos().is_empty():
				_pantalla._end(true)
			else:
				_pantalla._pausa_lectura()
			return
	e.tick_cooldowns()   # habilidades del enemigo (KAN-58): baja 1 turno los cooldowns
	# (09/11) TU PERSONAJE FLORECIDO: el uso de imbuicion de su ultimo ataque se cobra ahora (blandir gasta uno, acierte o
	# falle; se cobra al empezar el turno siguiente para que el ultimo uso cuente en el golpe que lo gasta).
	if e.energia_de_jugador and e.get_meta(&"gasta_imbue", false):
		e.remove_meta(&"gasta_imbue")
		_gastar_imbue_florecido(e)
	# (tanda 3b) Y BAJA LA GUARDIA, como tu al empezar tu turno (CombatPantalla._begin_player_turn): la defensa y la postura
	# duran hasta su proxima accion; la cobertura, sus turnos (mientras cubre, sigue defendiendo).
	if e.energia_de_jugador:
		_pantalla._defendiendo.erase(e)
		e.salir_de_guardia()
		# (tanda 4) su Provocacion baja un turno; al acabarse, los tuyos quedan libres
		if e.provocar_turnos > 0:
			e.provocar_turnos -= 1
			if e.provocar_turnos <= 0:
				e.provocados.clear()
		if e.proteger_turnos > 0:
			e.proteger_turnos -= 1
			if e.proteger_turnos <= 0:
				_pantalla.objetivos._romper_cobertura(e)
		if e.proteger_turnos > 0:
			_pantalla._defendiendo[e] = true
	costra_vuelve(e)
	_chupar_enraizados(e)
	_luz_que_atrae(e)
	_tentaculos_que_cuelgan(e)
	_soltar_cria(e)
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	if _pantalla.tactico:
		_pantalla.turno_mapa.nube_infecta(e)
	# Estados alterados (KAN-58): tick al inicio del turno del enemigo.
	var ev: Dictionary = e.tick_statuses()
	_pantalla._log_tick(e, ev)
	_pantalla.habilidades.tiro.tras_tick(e)   # (03/12) el detonador que se acaba, De un tiron
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	_pantalla.registro.abrir(e)   # (06/11) lo de despues es de SU accion: una fila en el registro
	_pantalla._dps_add("DoT (estados)", float(ev.get("damage", 0.0)))   # sangrado/veneno/quemadura que le pusiste
	_pantalla._update_hp()
	if not e.is_alive():
		_pantalla._set_log("%s cae por el daño de sus estados. ☠" % _pantalla._etq(e))
		_pantalla._morir_enemigo(e)   # el DoT lo remata: cae EL, no acaba el combate
		if _pantalla._vivos().is_empty():
			_pantalla._end(true)
		else:
			_pantalla._pausa_lectura()
		return
	# EL CAPULLO no juega: es una cosa que se rompe.
	if e.capullo_madre != null:
		_pantalla._pausa_lectura()
		return
	_regenerar(e)
	e.enfriar_amenaza()   # su tabla de amenaza se enfria un poco cada turno suyo
	# LAS CARGAS: la de su turno, si no le han quitado el turno. Si llena, estalla ahora y juega su turno igual.
	if not ev.stunned:
		sumar_carga(e)
		if _pantalla._state == _pantalla.State.FINISHED:
			return
	# EL SIGILO DE VERDAD (30/10, la rata sombria): al empezar su turno, su probabilidad de fundirse con las sombras
	# (si no esta ya; aturdida, no). Lo decide quien lleva la pelea; el estado viaja a los espejos como los demas.
	if e.sigilo_prob > 0.0 and not ev.stunned and not e.en_sombras() and not _pantalla._espejo \
			and randf() < e.sigilo_prob:
		e.apply_status(StatusEffects.Id.EN_SOMBRAS)
		_pantalla._set_log("%s se funde con las sombras. 🌑" % _pantalla._etq(e))
	fase_de_luna(e)
	paciencia_al_empezar(e, bool(ev.stunned))
	# BARRO COCIDO: se le va secando (o enfriando) turno a turno.
	if e.ablandado > 0:
		e.ablandado -= 1
		if e.ablandado == 0:
			_pantalla._set_log("La arcilla de %s vuelve a secarse." % _pantalla._etq(e))
	if e.cocido > 0:
		e.cocido -= 1
		if e.cocido == 0:
			_pantalla._set_log("La arcilla de %s se enfria y pierde lo cocido." % _pantalla._etq(e))
	# POSADA: su turno empieza donde esta; si acaba sin moverse, vuelve a ser piedra.
	if e.posada_mult != 1.0 and _pantalla.tactico:
		_pantalla.turno_mapa.marcar_inicio_turno(e)
	if ev.stunned:
		# Aturdir a un enemigo que se estaba CARGANDO cancela su ataque (interrupcion).
		if e.charging != null:
			var interrumpida: String = e.charging.nombre
			e.charging = null
			e.charge_left = 0
			if _pantalla.tactico:
				_pantalla.turno_mapa.olvidar_carga(e)   # su huella roja se va con ella
			print("[habilidad enemigo] %s ATURDIDO: se le INTERRUMPE %s" % [e.nombre, interrumpida])
			_pantalla._set_log("A %s se le interrumpe %s: está %s. 💫" % [_pantalla._etq(e), interrumpida,
				"Paralizado" if ev.paralizado else "Aturdido"])
		else:
			_pantalla._set_log("%s pierde el turno: está %s. 💫" % [_pantalla._etq(e),
				"Paralizado" if ev.paralizado else "Aturdido"])
		_pantalla._pausa_lectura()   # ya se le resto la barra ATB en _process; pierde la accion
		return

	# A MI ESPALDA (31/10, los mutantes del rey rata): con poca vida, recula detras de sus ratas y le cede el turno a una.
	if not _pantalla._dps_on and _a_mi_espalda(e):
		return

	# ATAQUE DE CARGA en curso: consume un turno cargando; al llegar a 0, se dispara.
	if e.charging != null:
		e.charge_left -= 1
		if e.charge_left > 0:
			if e.charging.has_meta(&"hechizo"):
				_pantalla._set_log("%s sigue recitando %s... 🔮 (le quedan %d turno%s)" % [_pantalla._etq(e), e.charging.nombre,
					e.charge_left, "" if e.charge_left == 1 else "s"])
			else:
				_pantalla._set_log("%s sigue cargando %s... ⚡ (prepárate)" % [_pantalla._etq(e), e.charging.nombre])
			_pantalla._pausa_lectura()
			return
		var cargada: AbilityData = e.charging
		e.charging = null
		_enemy_use_ability(e, cargada)
		return

	# ENROSCADO (el Enrosque del ciempies, 29/09): mientras tenga a alguien enroscado no hace otra cosa que
	# apretarle. Ni ataca a nadie mas ni se suelta solo (ver CombatTactico.empezar_enrosque).
	if _pantalla.tactico:
		var enroscada: Combatant = _pantalla.turno_mapa.enrosque_de(e)
		if enroscada != null:
			_enemy_apretar_turno(e)
			return
		# PEGADA (el Adherirse del chupasimas, 30/09): mientras lleve a alguien pegado, cada turno suyo le chupa (su
		# habilidad que roba vida, el Drenaje, este o no en espera) sin andar ni cambiar de presa. Cuenta sus turnos.
		var pegada: Combatant = _pantalla.turno_mapa.pegada_de(e)
		if pegada != null and e.suelta_con_rayo and e.mana_bebido >= e.rayo_tope - 0.001:
			_pantalla.turno_mapa.soltar_pegada(e, "⚡ %s, llena de maná, se despega de %s." % [_pantalla._etq(e), pegada.nombre])
			pegada = null
		if pegada != null:
			var chupa: AbilityData = null
			for ab in e.habilidades:
				if ab.robo_vida > 0.0 and ab.robo_vida_fase < 0:
					chupa = ab
			if chupa != null:
				_enemy_use_ability(e, chupa, pegada)
			else:
				_pantalla._set_log("%s sigue pegada a %s. 🩸" % [_pantalla._etq(e), pegada.nombre])
				_pantalla._pausa_lectura()
			_pantalla.turno_mapa.gastar_turno_pegada(e)
			return

	# ORDEN REAL (07/10, el Rey tirano): al empezar su turno, si le caben subditos, saca uno GRATIS y sigue con su turno.
	if not _pantalla._dps_on:
		_orden_real(e)

	# INVOCACION (Rey Slime): tiene PRIORIDAD sobre todo lo demas. Si el Rey trae una habilidad de
	# invocacion lista y hay sitio para meter slimes, la lanza SIEMPRE (telegrafiada). Va antes del
	# roll normal para que "siempre que la tenga sin cd" se cumpla, y el gate evita malgastarla con
	# el sequito ya lleno.
	if not _pantalla._dps_on:
		var inv: AbilityData = _invocacion_lista(e)
		if inv != null:
			if _pantalla.retrasa(inv):
				_enemy_begin_retraso(e, inv)   # primero el retraso; al llegar, la carga de siempre
			else:
				_enemy_begin_charge(e, inv)   # carga_turnos > 0 -> se anuncia; aturdirlo la interrumpe
			return

	# Decision: usar una HABILIDAD (si tiene alguna lista y sale la tirada) o atacar normal.
	# En modo muñeco (Saco/Pegador) NO usa habilidades: mantiene limpias las pruebas de DPS/armadura.
	var listas: Array = []
	# SILENCIADO: se queda sin habilidades, igual que tu te quedas sin el boton. Le queda pegar.
	if not _pantalla._dps_on and not e.silenciado():
		for ab in e.habilidades:
			if e.ability_ready(ab) and ab.invoca_cantidad <= 0 \
					and not (ab.pide_dos_cabezas and e.una_cabeza_este_turno()) \
					and not (e.desarmado() and not ab.es_magico):   # (27/11) DESARMADO: solo las magicas
				listas.append(ab)
	# (09/11) TU PERSONAJE FLORECIDO: solo las que le llegan con su energia (como cuando lo llevabas tu).
	if e.energia_de_jugador:
		listas = listas.filter(func(ab): return e.has_energy(ab.coste(e.ability_manos(ab))) and _le_llega_el_mana(e, ab))
	# A QUIEN va: uno de los tuyos que siga en pie (ver _elegir_objetivo_enemigo). Se decide AQUI,
	# en el momento de pegar, y no al empezar el turno: entre medias puede haber caido alguien.
	var obj: Combatant = _pantalla.objetivos._elegir_objetivo_enemigo()
	# EN EL MAPA solo valen las que llegan desde donde esta: las de huella si pillan a alguien (aunque no
	# tenga a nadie a tiro de su basico: un escupitajo llega mas lejos), las demas si hay a quien pegar.
	var decidida: AbilityData = null
	if _pantalla.tactico:
		decidida = _pantalla.turno_mapa.sacar_decidida(e)
		listas = listas.filter(func(ab):
			if _es_apoyo_florecido(e, ab):
				return not _destinos_apoyo(e, ab).is_empty()
			if e.energia_de_jugador and ab.paso:
				return _pantalla.turno_mapa.paso_llega(e, ab, obj)
			return _pantalla.turno_mapa.sirve_en_mapa(e, ab, obj))
	else:
		listas = listas.filter(func(ab): return not _es_apoyo_florecido(e, ab) or not _destinos_apoyo(e, ab).is_empty())
	# EL RAYO DE MANA (18/11, la Vidriada y la Madre): lleno lo suelta SEGURO; con rayo_min o mas, con su tirada; sin carga,
	# no (no tiene que soltar). Va por encima de la tirada de habilidad normal.
	for ab_r in listas.duplicate():
		if (ab_r as AbilityData).rayo_mana:
			if rayo_listo(e):
				decidida = ab_r
			else:
				listas.erase(ab_r)
	if obj == null and listas.is_empty():
		# No queda nadie de los tuyos a quien pegar -- o, en el mapa, nadie A SU ALCANCE: se ha
		# acercado todo lo que le deja su radio y no llega, asi que pierde el ataque (la misma regla
		# que tu). Sale con _pausa_lectura (no con un return pelado): el enemigo YA perdio su barra en
		# _process, asi que sin devolver el estado a ADVANCING la pelea se quedaba parada.
		_no_llega(e)
		_pantalla._pausa_lectura()
		return
	# ENRAIZADO: la otra mitad de lo que le pasa al jugador (ver _accion_disponible). A el le quitamos
	# el boton de atacar; al bicho hay que quitarle el ataque basico AQUI, o el estado seria mitad
	# mecanica y mitad decorado -- y sin dar ningun error, que es como se pierden estas cosas.
	# Si tiene tecnica lista la usa (para conjurar no hacen falta los pies) y si no, pierde el turno.
	# Sin nadie a tiro del basico (obj nulo en el mapa), lo que le queda es la habilidad que si llega.
	# EN EL MAPA NO (29/09, decision del usuario): enraizado solo le clava en el sitio (CombatTactico no le deja
	# andar) y pega con lo que le llegue desde ahi, como a los tuyos.
	var atado: bool = e.enraizado() and not _pantalla.tactico
	# IR A INTERRUMPIR (30/09): si su objetivo esta cargando o recitando y tiene con que cortarselo, lo usa (salvo que
	# le provoque otro: CombatObjetivos.habilidad_para_interrumpir).
	var corta: AbilityData = _pantalla.objetivos.habilidad_para_interrumpir(e, obj)
	if corta != null and listas.has(corta):
		decidida = corta
	var elegida: AbilityData = decidida if decidida != null and listas.has(decidida) else null
	# (el florecido no tira: con energia para alguna, la usa)
	if elegida == null and not listas.is_empty() and (atado or obj == null or e.energia_de_jugador or (
			_pantalla.turno_mapa.sacar_tirada(e) if _pantalla.tactico else randf() < e.prob_habilidad)):
		elegida = listas[randi() % listas.size()]
	if elegida != null:
		if e.energia_de_jugador:
			e.spend_energy(elegida.coste(e.ability_manos(elegida)))
			# (fase 3) un hechizo se paga al empezar a recitarlo (el turno que lo elige)
			if elegida.has_meta(&"hechizo"):
				e.spend_mana(float((elegida.get_meta(&"hechizo") as SpellData).coste_mana))
			if elegida.dano_mult > 0.0:
				e.set_meta(&"gasta_imbue", true)
		if _pantalla.retrasa(elegida):
			_enemy_begin_retraso(e, elegida, obj)
		elif elegida.carga_turnos > 0:
			_enemy_begin_charge(e, elegida, obj)
		else:
			_enemy_use_ability(e, elegida, obj)
		return
	if atado:
		_pantalla._set_log("🌱 %s está enraizado y no llega a atacar." % e.nombre)
		_pantalla._pausa_lectura()
		return

	# SU BASICO ES UNA HABILIDAD (05/11, el Bicefalo: las dos cabezas al mismo). Con una dormida, muerde solo con la otra.
	if e.basico_propio != null and not _pantalla._dps_on:
		_enemy_use_ability(e, e.basico_una_cabeza if e.una_cabeza_este_turno() and e.basico_una_cabeza != null \
			else e.basico_propio, obj)
		return

	var pj_obj: PersonajeData = Game.estados_mapa.pj_de_combatant(obj)   # a quien se le apunta la excelia
	# La postura de guardia del estoque reduce el daño como el Defender (rama defending). En el mapa, las
	# dos SOLO si el golpe viene de delante (CombatTactico.cubre_de_frente).
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(obj, false)) or obj.en_guardia) \
		and _pantalla.turno_mapa.cubre_de_frente(obj, e)
	# COMO PEGA ESTE BICHO a secas. Este es EL OTRO CAMINO del golpe enemigo: sin habilidad de por
	# medio, asi que el estilo sale entero del Combatant (EnemyData.fx_basico). Hay que ponerlo en
	# las dos ramas de aqui abajo -la que falla y la que acierta- igual que hace la de habilidades.
	var estilo_bas: int = _pantalla.efectos._estilo_de_habilidad(null, e)
	# (09/11) TU PERSONAJE FLORECIDO: el basico le REPONE energia, como a ti (acierte o falle: ha dado el golpe).
	if e.energia_de_jugador:
		e.regen_energy(e.energia_regen if e.energia_regen > 0.0 else _pantalla.ATTACK_ENERGY_REGEN)
		e.set_meta(&"gasta_imbue", true)
	var m_pac: float = _paciencia_mult(e, obj)   # (20/11) la Paciencia del cazador, tambien en el basico
	var result := StatsMath.resolve_attack(e, obj, defendiendo, -1.0, 0.0, 0.0,
		not (e.orbita and obj.has_status(StatusEffects.Id.IMANTADO)))
	_pantalla._aplicar_pasivas(result, e, obj)
	_pantalla._debug_ataque(e, obj, result, defendiendo)
	if result.evaded:
		# El "FALLA" se apunta aqui arriba y no en cada rama: por debajo esto se bifurca en
		# esquiva a secas y esquiva-con-contraataque, y el golpe fallado es el mismo en las dos.
		_pantalla.efectos._fx_golpe(e, obj, 0.0, false, true, e.elemento_ataque, estilo_bas, 1.0, false, "",
			AbilityData.Gesto.AUTO, e.anim_basico)
		# Excelia: esquivar un golpe entrena Agilidad (en vez de correr en circulos). La entrena
		# EL QUE ESQUIVA, no el que llevas delante.
		Game.excelia.ganar("agilidad", _pantalla._reto(e, pj_obj), Game.GAIN_AGILIDAD_ESQUIVAR,
			Game.recolectar.RETO_MAX_FISICO, pj_obj)
		Game.contadores.contar_esquiva(pj_obj)   # contador oculto de Reflejos
		# CONTRAATAQUE (estoque, KAN-57): en guardia, cada golpe esquivado lo devuelves.
		# Se lo devuelves A QUIEN TE HA ATACADO, no a tu objetivo seleccionado.
		if obj.en_guardia:
			al_esquivar_en_guardia(obj, e)
		if obj.en_guardia and _devuelve_en_guardia(obj, e):
			var msg_ev := _contraatacar(e, obj)
			_pantalla._update_hp()
			if not e.is_alive():
				_pantalla._morir_enemigo(e)
				_pantalla._set_log(msg_ev)
				if _pantalla._vivos().is_empty():
					_pantalla._end(true)
				else:
					_pantalla._pausa_lectura()
				return
			_pantalla._set_log(msg_ev)
			_pantalla._pausa_lectura()
			return
		_pantalla._set_log("%s esquiva el ataque de %s. 💨" % [obj.nombre, _pantalla._etq(e)])
		_pantalla._update_hp()
		_pantalla._pausa_lectura()
		return

	var dmg: float = result.damage * e.dummy_dmg_out_mult * m_pac   # Saco = 0 (no pega)
	if e.paciencia_turnos > 0 and obj.has_status(StatusEffects.Id.MARCA_LUNA):
		e.paciencia_marca = true   # (20/11) el basico ha acertado al marcado: +1 a la Paciencia al acabar el turno
	# El MISMO golpe sin defensa, armadura ni bloqueo (ver StatsMath 'mitig'). Se calcula AQUI y no mas
	# abajo porque lo miran dos cosas: el contador de bloqueo (justo debajo) y la excelia de Resistencia.
	var dmg_bruto: float = float(result.get("dmg_sin_mitigar", dmg / m_pac)) * m_pac
	dmg *= _runa_corona_mult(obj)
	dmg = _escolta_reparte(e, obj, dmg)
	dmg = _muro_encaja(e, obj, dmg)
	obj.take_damage(dmg)
	_runas_al_encajar(e, obj, true)
	_carne_al_encajar(e, obj, dmg)
	_muro_al_encajar(e, obj)
	_prov_al_encajar(e, obj)
	# LO QUE PARA le sube en la tabla de este enemigo (el tanque sube aguantando).
	_pantalla.objetivos.amenaza_por_parar(obj, e, dmg_bruto - dmg)
	_pega_y_se_va(e, obj)
	_pantalla.efectos._fx_golpe(e, obj, dmg, result.crit, false, e.elemento_ataque, estilo_bas,
		1.0, false, "", AbilityData.Gesto.AUTO, e.anim_basico, 0, float(result.get("mult_elem", 1.0)))
	# El MANTO ha recortado el golpe por su elemento: se le cobra la carga (tope de una por accion).
	if obj.resiste_por_afinidad(e.elemento_ataque):
		obj.gastar_imbue_defensiva()
	Game.desgaste.desgastar_armadura(pj_obj)   # DURABILIDAD: encajar un golpe gasta un poco SU armadura
	Game.contadores.contar_dano_recibido(dmg, pj_obj)   # daño encajado (informe; ya no gatea ningun desarrollo)
	# AUTORREGENERACION: solo cuenta lo que paras habiendo LEVANTADO LA GUARDIA. El bruto va aqui con
	# el dummy_dmg_out_mult puesto (que 'dmg' ya lleva): contra el Saco, que pega 0, si no se
	# multiplicara se estaria regalando el bloqueo del golpe entero por cada porrazo de mentira.
	if defendiendo:
		Game.contadores.contar_dano_bloqueado(dmg_bruto * e.dummy_dmg_out_mult, dmg, pj_obj)
		Game.desgaste.desgastar_escudo(pj_obj)   # DURABILIDAD: parar el golpe gasta el escudo
	if _pantalla._dps_on:
		_pantalla._dmg_taken_total += dmg
		_pantalla._dmg_taken_hits += 1
	# Excelia: la Resistencia sube por la PELIGROSIDAD del enemigo (como el
	# ataque), modulada por el DAÑO recibido (golpe gordo entrena mas). Asi
	# tambien sube bien al principio, cuando el enemigo es un gran reto.
	# Se mide con el golpe SIN MITIGAR ('dmg_bruto', calculado arriba): lo que te enseña es la fuerza de
	# lo que paras, no el arañazo que queda despues de pararlo. Con el mitigado, el tanque vivia clavado
	# en el suelo 0.5 del clamp -mucha vida Y mucha mitigacion, doble castigo por hacer su trabajo- y
	# encajar golpes rendia la decima parte que echar el sedal.
	var dmg_mult: float = clampf(dmg_bruto / maxf(1.0, float(obj.max_hp) * 0.1), 0.5, 2.0)
	# El reparto por AGGRO va en el 'base', NO en el reto_val: el reto_val lo capa RETO_MAX_FISICO
	# dentro de ganar(), y con un enemigo duro el bono se lo comeria el techo sin dejar rastro.
	var aggro_mult: float = _pantalla.objetivos._mult_resistencia_aggro(obj)
	Game.excelia.ganar("resistencia", _pantalla._reto(e, pj_obj) * dmg_mult, Game.GAIN_RESISTENCIA_GOLPE * aggro_mult,
		Game.recolectar.RETO_MAX_FISICO, pj_obj)
	# Excelia: si BLOQUEAS (Defender), entrenas Resistencia EXTRA segun cuanto
	# bloquees (escudo grande entrena mas). Formaliza KAN-81 y premia el escudo.
	if bool(_pantalla._defendiendo.get(obj, false)):
		Game.excelia.ganar("resistencia", _pantalla._reto(e, pj_obj) * obj.defend_block,
			Game.GAIN_RESISTENCIA_BLOQUEO * aggro_mult, Game.recolectar.RETO_MAX_FISICO, pj_obj)
	var msg: String
	if result.crit:
		msg = "¡Crítico! %s ataca a %s y le inflige %s de daño. 💥" % [_pantalla._etq(e), obj.nombre, _pantalla._n(dmg)]
	else:
		msg = "%s ataca a %s y le inflige %s de daño." % [_pantalla._etq(e), obj.nombre, _pantalla._n(dmg)]
	msg += _pantalla.magia._elem_golpe_txt(result, e.elemento_ataque)
	if bool(_pantalla._defendiendo.get(obj, false)):
		msg += "  %s estaba en guardia y recibe menos. 🛡️" % obj.nombre
	# Aturdir/retrasar del enemigo (si algun dia lleva arma contundente).
	if result.aturde:
		msg += _pantalla._aplicar_aturdir(obj, result.crit)
	# Estados "al golpear" del enemigo (pegajoso/veneno de slimes, KAN-58 Fase 3).
	for nom in e.roll_on_hit(obj):
		msg += "  Causa %s a %s." % [nom, obj.nombre]
	# (09/11) TU PERSONAJE FLORECIDO: tambien su IMBUICION, como tu basico.
	if e.energia_de_jugador and obj.is_alive():
		var imb_b: String = e.roll_imbue(obj)
		if imb_b != "":
			msg += "  ⚡ Causa %s a %s." % [imb_b, obj.nombre]
	# RIPOSTE AL BLOQUEAR (escudo pequeño): el golpe ha conectado y lo has parado con la guardia
	# arriba, asi que puede volver. Va DESPUES del mensaje del golpe enemigo para que el log se lea
	# en orden (primero te pegan, luego respondes); el FX lo encola _contras_pendientes y sale tras
	# la accion del bicho. Esta es UNA de las dos ramas: la otra esta en _enemy_resolver_golpes, y
	# si solo se toca una, el escudo ripostea contra los ataques a secas y no contra las tecnicas.
	var fac_parar: String = al_parar(e, obj, dmg, defendiendo)
	if fac_parar != "":
		msg += fac_parar
	var contra_bloq: String = _riposte_bloqueo(e, obj, defendiendo)
	# (23/11) RESPUESTA (arbol del basico del estoque): en respuesta, al encajar el golpe contraataca una vez con su basico.
	if contra_bloq == "" and obj.fac_respuesta and obj.is_alive():
		obj.fac_respuesta = false
		contra_bloq = _contraatacar(e, obj, 1.0, true)
	_pantalla._set_log(msg)
	# REY DE LA CAMADA: sus ratas saltan detras de el.
	var camada: String = _pantalla._camada_salta(e, obj)
	if camada != "":
		_pantalla._set_log(camada)
	# Como ENTRADA APARTE del log, no pegado con un \n al golpe del bicho: cada linea del log es una
	# entrada, y metiendo dos en una se cuentan como una sola para el tope y para el anti-repetido.
	if contra_bloq != "":
		_pantalla._set_log(contra_bloq)
	# (tanda 3b) TU PERSONAJE FLORECIDO entra detras (Escolta, Oportunista) del que acaba de pegar.
	if obj.is_alive():
		_seguimientos_hongo(e, obj)
	_pantalla._update_hp()
	e.advance_hand()  # (sin efecto ahora; los enemigos aun no llevan 2 armas)

	# El riposte puede haberlo MATADO en mitad de su propio turno: la misma rama que ya existe en
	# el contraataque por esquiva, unas lineas mas arriba.
	if not e.is_alive():
		_pantalla._morir_enemigo(e)
		if _pantalla._vivos().is_empty():
			_pantalla._end(true)
			return
	if not obj.is_alive():
		_pantalla.altas._caer_aliado(obj)
		if _pantalla.altas.derrota():
			_pantalla._end(false)
			return
	_pantalla._pausa_lectura()


# ============================================================
#  HABILIDADES DEL ENEMIGO (KAN-58)
# ------------------------------------------------------------

# Empieza a cargar un ataque telegrafiado: no pega este turno, lo anuncia. El cooldown
# arranca YA (para que no reintente cargar en cuanto dispare). Aturdirlo mientras carga
# lo cancela (ver _enemy_turn). Te da tus turnos para defender/curarte/reventarlo.
# Devuelve la habilidad de INVOCACION lista de 'e' (Rey Slime) si toca lanzarla, o null. "Toca" =
# la tiene fuera de cooldown Y hay sitio para meter slimes (sequito no lleno). El Rey la prioriza.
# EL DIBUJO DE LAS QUE NO PEGAN. Una habilidad con dano_mult 0 no entra en el reparto de golpes, o
# sea que NO PASA POR _fx_golpe EN SU VIDA: si pide un fx_estilo y nadie lo pinta aqui, sale sin
# efecto y sin dar ningun error. Le paso ya dos veces -- primero con el aura de la Ignicion y
# despues con el Bramido del Minotauro y el Alarido de la Aberracion --, asi que en vez de ir
# apuntando estilos uno a uno, la regla es general: SIN DAÑO + CON ESTILO = adorno.
#
# Va como 'solo_dibujo' (el ultimo true): sale el efecto y nada mas, ni numero ni temblor ni barra.
#
# DONDE se pinta depende del estilo. Los de CombatFX.SOBRE_SI_MISMO (un aura, una coraza, un muro)
# van en la tarjeta del propio bicho. El resto -un grito, una mirada- van sobre A QUIEN alcanzan, y
# por eso se recorre la misma lista de objetivos que usaria si pegara: asi un grito que coge a tres
# se funde en UNO solo (ver _ESTILOS_DE_GRUPO) igual que lo haria un area con daño.
#
# LA USAN LOS DOS BANDOS (el bicho desde _enemy_use_ability y el jugador desde _usar_habilidad), asi
# que 'e' es "el que la lanza" y no "el bicho". OJO con el area: los objetivos salen de
# _objetivos_area_aliados, o sea de la fila de los ALIADOS DEL JUGADOR. Para un bicho eso es a quien
# ataca y para el jugador es a quien BUFA (Grito de guerra, Muro de aliados), que es justo lo que se
# quiere en los dos casos. Una habilidad de jugador sin daño que apuntase a los ENEMIGOS en area se
# pintaria en el sitio equivocado; hoy no existe ninguna, pero cuando la haya hay que partir esto.
# LO QUE EL QUE ATACA SE ECHA ENCIMA (AbilityData.fx_sobre_mi): la postura del Voto de guardia y lo
# que venga. Se pinta sobre SU tarjeta, no sobre la del enemigo, y en su propia tanda para que salga
# DESPUES del golpe -- primero pegas, luego te cubres.
#
# Va como 'solo_dibujo': no es un impacto, no lleva numero ni temblor ni toca ninguna barra.
# EL ELEMENTO QUE LLEVA ENCIMA el que lanza, para los dibujos que NO son un golpe (una postura, un
# escudo adelantado, un adorno). Sin esto las dos rutas de adorno pasaban NINGUNO -- una a pelo y la
# otra por elemento_ataque, que en el jugador es siempre NINGUNO --, asi que el arma en alto y el
# escudo salian con el COLOR de la imbuicion pero sin que el elemento hiciera nada encima.
#
# Vale para los dos bandos: los bichos llevan imbue_usos a 0 y se quedan con su elemento_ataque de
# siempre.
# CARNE QUE SE CIERRA (la aberracion, 30/09, EnemyData.regen_turno): al empezar su turno, aturdida o no, se cura su
# fraccion de vida maxima. Si le entro luz (Combatant.marcar_regen_cortada) gasta un turno de los que le quedan sin
# curarse.
# ============================================================
#  TU PERSONAJE FLORECIDO (09/11, fase 2, tanda 3a): sus APOYOS van a SU bando (los bichos) y lo que se hace a si mismo
#  (imbuir su arma, recortar sus esperas), como en tu camino (CombatHabilidades._usar_habilidad) pero del otro lado.
# ============================================================
# LAS ENTRADAS POR DETRAS DEL FLORECIDO (Escolta: detras del bicho al que sigue; Oportunista: detras de cualquiera, a la
# espalda si le pilla a tiro): las de tus escoltas (CombatPantalla._seguimientos), del otro lado. Sin lo que es de los tuyos:
# no entrena excelia ni gasta su arma (te esta pegando a ti con tu personaje).
func _seguimientos_hongo(quien: Combatant, obj: Combatant) -> void:
	if obj == null or not obj.is_alive() or not _pantalla._aliados.has(obj):
		return
	for esc in _pantalla._vivos():
		if esc == quien or not esc.energia_de_jugador or not obj.is_alive():
			continue
		var pct: float = 0.0
		var inst = null
		var oport = null
		for st in esc.statuses:
			if st.id() == StatusEffects.Id.OPORTUNISTA:
				var alc: float = float(st.d.get("alcance_mapa", 0.0))
				if not _pantalla.tactico or alc <= 0.0 						or _pantalla.turno_mapa.pies_de(esc).distance_to(_pantalla.turno_mapa.pies_de(obj)) <= alc:
					oport = st
			elif st.id() == StatusEffects.Id.ESCOLTA and (esc.escoltando_a == null or esc.escoltando_a == quien):
				pct = maxf(pct, float(st.d.get("seguimiento_pct", 0.0)))
				inst = st
		if oport != null:
			inst = oport
			pct = float(oport.d.get("seguimiento_pct", 0.0))
		if pct <= 0.0:
			continue
		if not esc.puede_atacar():
			_pantalla._log_extra("%s no llega a entrar detrás." % _pantalla._etq(esc))
			continue
		if inst != null and inst.gastar_uso():
			esc.quitar_estado(inst.id())
		var crit_extra: float = float(oport.d.get("crit_extra", 0.0)) if oport != null else 0.0
		if oport != null and _pantalla.tactico:
			_pantalla.turno_mapa.pedir_salto(esc, obj, quien)
		var manos: int = 2 if esc.hands.size() >= 2 else 1
		for i in manos:
			if not obj.is_alive():
				break
			esc.set_active_hand(i)
			var estilo: int = CombatFX.Estilo.PUNALADA if oport != null else _pantalla.efectos._estilo_de_habilidad(null, esc)
			var m_mano: float = 1.0 if i == 0 else _pantalla.DUAL_SEGUIMIENTO_MULT
			_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1 if _pantalla._fx != null else i)
			var defiende: bool = bool(_pantalla._defendiendo.get(obj, false)) and _pantalla.turno_mapa.cubre_de_frente(obj, esc)
			var r := StatsMath.resolve_attack(esc, obj, defiende, -1.0, crit_extra)
			_pantalla._aplicar_pasivas(r, esc, obj)
			if r.evaded:
				_pantalla._log_extra("%s entra detrás pero %s lo esquiva. 💨" % [_pantalla._etq(esc), obj.nombre])
				_pantalla.efectos._fx_golpe(esc, obj, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo)
				continue
			var dmg: float = float(r.damage) * pct * m_mano
			obj.take_damage(dmg)
			_pantalla.efectos._fx_golpe(esc, obj, dmg, r.crit, false, Elementos.Elemento.NINGUNO, estilo)
			var linea: String = "%s entra detrás con %s e inflige %s de daño%s" % [_pantalla._etq(esc),
				esc.current_hand_name(), _pantalla._n(dmg), " 💥" if r.crit else ""]
			var imb: String = esc.roll_imbue(obj)
			if imb != "":
				linea += "  ⚡ Causa %s a %s." % [imb, obj.nombre]
			_pantalla._log_extra(linea)


# La Guardia rota de tu personaje florecido: a quien le cae el tajo y a quien el escudazo (los de su ultima habilidad).
var _tajo_florecido: Array = []
var _escudazo_florecido: Array = []

func _es_apoyo_florecido(e: Combatant, ab: AbilityData) -> bool:
	return e.energia_de_jugador and ab != null and ab.forma_a_aliados


# A quien ayuda: en el mapa, los de su huella (CombatTactico.apoyo_de_enemigo); en la fila, todo su bando o el que mas lo
# necesita. [] = no hay a quien (y no la usa).
func _destinos_apoyo(e: Combatant, ab: AbilityData) -> Array:
	if _pantalla.tactico:
		return _pantalla.turno_mapa.apoyo_de_enemigo(e, ab)
	var suyos: Array = _pantalla._vivos().filter(func(o): return not (ab.excluye_al_lanzador() and o == e))
	if ab.limpia_debuffs > 0:
		suyos = suyos.filter(func(o): return (o as Combatant).debuffs_count() > 0)
	if ab.objetivo_aliado != AbilityData.Objetivo.ALIADO or suyos.is_empty():
		return suyos
	suyos.sort_custom(func(x, y):
		if ab.limpia_debuffs > 0:
			return x.debuffs_count() > y.debuffs_count()
		return x.current_hp / maxf(1.0, x.max_hp) < y.current_hp / maxf(1.0, y.max_hp))
	return [suyos[0]]


func _apoyo_florecido(e: Combatant, ab: AbilityData) -> void:
	e.start_cooldown(ab)
	var destinos: Array = _destinos_apoyo(e, ab)
	var de_uno: bool = ab.objetivo_aliado == AbilityData.Objetivo.ALIADO
	var estados_log: Array = []
	# (fase 3) SU HECHIZO DE CURA, a los bichos: como el tuyo (CombatMagia._curar_con_hechizo), la de grupo reparte.
	var sp_c: SpellData = ab.get_meta(&"hechizo") if ab.has_meta(&"hechizo") else null
	if sp_c != null and sp_c.tipo == SpellData.TipoEfecto.CURACION:
		var a_curar: Array = destinos.slice(0, 1) if de_uno else destinos
		var parte: float = StatsMath.resolve_heal(e, sp_c)
		for d in a_curar:
			var dc: Combatant = d
			if not dc.is_alive():
				continue
			var cura: float = sp_c.cura_de(dc.max_hp, parte, 1 if de_uno else a_curar.size())
			dc.heal(cura)
			_pantalla.efectos._fx_golpe(e, dc, -cura * dc.status_heal_recv_mult(), false, false, int(sp_c.elemento),
				sp_c.fx_estilo if sp_c.fx_estilo >= 0 else CombatFX.Estilo.CURACION_LUZ, 1.5, false)
			estados_log.append("%s +%.0f" % [_pantalla._etq(dc), cura])
	for a in ab.efectos:
		if a == null or a.estado < 0 or a.en_objetivo:
			continue
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		var a_quien: Array = destinos if (a.a_todo_el_grupo or not de_uno) else destinos.slice(0, 1)
		# LA ESCOLTA (sigue_al_aliado): el estado es SUYO (entra detras); el elegido es a quien sigue.
		if ab.sigue_al_aliado:
			if destinos.is_empty() or destinos[0] == e:
				continue
			e.escoltando_a = destinos[0]
			a_quien = [e]
		var mag: float = StatusEffects.app_magnitude(a, e.atk(), e.motion_value, e.atk())
		var recibe: Array = []
		for d in a_quien:
			var dc: Combatant = d
			if not dc.is_alive() or dc.es_inmune(a.estado):
				continue
			for _s in maxi(1, a.stacks):
				dc.apply_status(a.estado, e.runa_turnos(a.estado, a.turns), e.runa_mag(a.estado, mag, dc), 1, false, a.cap,
					a.mult)
			recibe.append(_pantalla._etq(dc))
		if not recibe.is_empty():
			estados_log.append("%s %s %s" % [", ".join(recibe), "recibe" if recibe.size() == 1 else "reciben", nom])
	# (tanda 3b) LAS DEFENSAS de grupo, a los suyos:
	# EL MURO (protege_turnos): se planta delante del bicho elegido y le cubre (tus golpes a el le llegan a el), defendiendo.
	if ab.protege_turnos > 0 and not destinos.is_empty() and destinos[0] != e:
		var a_cubrir: Combatant = destinos[0]
		_pantalla.objetivos._romper_cobertura(e)
		_pantalla.objetivos._romper_cobertura(a_cubrir)
		e.protegiendo_a = a_cubrir
		a_cubrir.protegido_por = e
		e.proteger_turnos = ab.protege_turnos
		_pantalla._defendiendo[e] = true
		if _pantalla.tactico:
			_pantalla.turno_mapa.pedir_ponerse_delante(e, a_cubrir, _pantalla._aliados_vivos())
		estados_log.append("se pone delante de %s" % _pantalla._etq(a_cubrir))
	# EL VOTO DE GUARDIA (defensa_a_aliados): los de su huella, en defensa.
	if ab.defensa_a_aliados:
		for d in destinos:
			_pantalla._poner_en_defensa(d)
		if not destinos.is_empty():
			estados_log.append("en guardia: %s" % ", ".join(destinos.map(func(o): return _pantalla._etq(o))))
	# EL MURO DE ALIADOS (junta_aliados): los de su huella se le arriman un paso.
	if ab.junta_aliados > 0.0 and _pantalla.tactico:
		for d in destinos:
			if d != e:
				_pantalla.turno_mapa.pedir_juntar(d, e, ab.junta_aliados)
	# Y lo que le deja a EL (la guardia de los de escudo: el Muro, el Voto).
	if ab.bloqueo_turnos > 0 and ab.protege_turnos <= 0:
		_pantalla._poner_en_defensa(e)
	if ab.limpia_debuffs > 0:
		for d in (destinos.slice(0, 1) if de_uno else destinos):
			var quitados: Array = (d as Combatant).limpiar_debuffs(ab.limpia_debuffs)
			if not quitados.is_empty():
				estados_log.append("%s se quita %s" % [_pantalla._etq(d), ", ".join(quitados)])
	# Como se ve: el apoyo le llega a cada uno (el mismo dibujo de apoyo que los tuyos).
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(ab, e)
	var sfx: String = _pantalla.efectos._clave_sfx(ab)
	for k in destinos.size():
		_pantalla.efectos._fx_tanda(0)
		_pantalla.efectos._fx_golpe(e, destinos[k], 0.0, false, false, Elementos.Elemento.NINGUNO, estilo, 1.0, true, sfx)
	print("[habilidad enemigo] %s usa %s (apoyo) sobre %s" % [e.nombre, ab.nombre,
		", ".join(destinos.map(func(o): return o.nombre))])
	var msg: String = "%s usa %s." % [_pantalla._etq(e), ab.nombre]
	if not estados_log.is_empty():
		msg += "  " + ".  ".join(estados_log) + "."
	_pantalla._set_log(msg)
	_pantalla._update_hp()
	_pantalla._pausa_lectura()


# Lo que se hace a si mismo al usarla: imbuir su arma (el veneno de la daga) y recortar las esperas de las OTRAS.
func _propio_florecido(e: Combatant, ab: AbilityData, tocados: Array = []) -> Array:
	var out: Array = []
	# (10/11, tanda 4) SU PROVOCACION: los tuyos que pille su huella quedan PROVOCADOS (el jefe: "objetivo fijado"). Mientras
	# dure, lo que lancen contra enemigos tiene que alcanzarle a EL (un golpe a uno solo, a el; un area, con el dentro).
	# Curar, apoyar y moverse, libre. Lo mira tu pantalla al apuntar y la sala al recibir la accion
	# (CombatObjetivos.provocador_mio / CombatPantalla.provocado_bloquea). Baja al empezar su turno, como la tuya.
	if ab.provoca_turnos > 0:
		var suyos: Array = tocados.filter(func(t): return t != null and t.is_alive() and _pantalla._aliados.has(t))
		if not suyos.is_empty():
			e.provocar_turnos = ab.provoca_turnos
			e.provocados = suyos
			out.append("provoca a %s: durante %d turno%s, sus ataques tienen que alcanzarle a él" % [
				_y_nombres(suyos), ab.provoca_turnos, "" if ab.provoca_turnos == 1 else "s"])
	if ab.es_imbuicion():
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(e)
		var tier: int = maxi(1, Game.desgaste.equip_tier("main", pj)) if pj != null else 1
		e.aplicar_imbue(ab.imbue_elemento, ab.imbue_pct, ab.imbue_usos, false, ab.imbue_estado, ab.imbue_prob,
			Elementos.INTENSIDAD_IMBUIDO, ab.imbue_prob_doble, ab.imbue_por_destreza, 1.0, false,
			ab.imbue_tope(tier), ab.imbue_reparto(tier))
		out.append("su arma puede causar %s durante %d ataques" % [
			str(StatusEffects.def(ab.imbue_estado).get("nombre", "?")), ab.imbue_usos])
	# (tanda 3b) SE PONE EN GUARDIA: el golpe de escudo, la Embestida (bloqueo_turnos)...
	if ab.bloqueo_turnos > 0:
		_pantalla._poner_en_defensa(e)
		out.append("se queda en guardia")
	# ...y la POSTURA de contraataque (En guardia, Postura de rodela): hasta su proxima accion esquiva mas, va mas lento y
	# devuelve lo que esquiva (con el escudo, en la de rodela).
	if ab.postura_contraataque:
		e.en_guardia = true
		e.guardia_spd_mult = ab.guardia_spd_mult
		e.guardia_capa = ab.evasion_bonus   # (25/11) como CAPA de esquiva, no sumada
		e.guardia_contra_mult = ab.contra_mult
		e.guardia_contra_escudo = ab.contra_con_escudo
		out.append("se pone en guardia: devolverá lo que esquive")
		# (26/11) En guardia con rodela: el escudo arriba tambien (ver CombatHabilidades.poner_guardia).
		if _pantalla.CombatHabilidades.lleva_rodela(e) and not ab.contra_con_escudo:
			_pantalla._poner_en_defensa(e)
	# (fase 3) SU FILO / SU MANTO: el hechizo de imbuir, a si mismo.
	var sp_imb: SpellData = ab.get_meta(&"hechizo") if ab.has_meta(&"hechizo") else null
	if sp_imb != null and sp_imb.es_imbuicion():
		e.aplicar_imbue(sp_imb.elemento_imbuido(), sp_imb.imbue_pct, sp_imb.imbue_usos, sp_imb.imbue_tipo == 2,
			sp_imb.imbue_estado, sp_imb.imbue_prob, sp_imb.imbue_intensidad, 0.0, false, sp_imb.imbue_spd_mult,
			sp_imb.imbue_prisma)
		out.append("se imbuye %s de %s: +%d %% de daño de %s durante %d ataques" % [
			"el cuerpo" if sp_imb.imbue_tipo == 2 else "el arma", Elementos.nombre(sp_imb.elemento_imbuido()),
			roundi(sp_imb.imbue_pct * 100.0), Elementos.nombre(sp_imb.elemento_imbuido()), sp_imb.imbue_usos])
	if ab.reduce_cooldowns > 0:
		e.reducir_cooldowns(ab.reduce_cooldowns, ab)
		out.append("sus demás habilidades se recargan %d turno%s antes" % [ab.reduce_cooldowns,
			"" if ab.reduce_cooldowns == 1 else "s"])
	return out


# (fase 3) SUELTA SU HECHIZO: hacia donde dejo apuntada la carga (su huella roja), por CombatMagia.lanzar_de_enemigo.
# Luego, como cualquier golpe suyo, los tuyos que caigan.
func _hechizo_florecido(e: Combatant, ab: AbilityData, victima: Combatant) -> void:
	var sp: SpellData = ab.get_meta(&"hechizo")
	e.start_cooldown(ab)
	var obj: Combatant = victima if victima != null and victima.is_alive() and _pantalla._aliados.has(victima) \
		else _pantalla.objetivos._elegir_objetivo_enemigo()
	if obj == null:
		var vivos: Array = _pantalla._aliados_vivos()
		obj = vivos[0] if not vivos.is_empty() else null
	if obj == null:
		_pantalla._pausa_lectura()
		return
	var punto = null
	if _pantalla.tactico:
		var cg = _pantalla.turno_mapa._cargas.get(e)
		if cg is Array and (cg as Array).size() >= 2 and cg[1] is Vector2:
			punto = cg[1]
		if punto == null:
			punto = _pantalla.turno_mapa.mejor_apunte(e, ab, obj)["punto"]
		_pantalla.turno_mapa.olvidar_carga(e)
		_pantalla.turno_mapa.circulo_acaba(e, true, sp)
	print("[hechizo enemigo] %s suelta %s hacia %s" % [e.nombre, sp.nombre, str(punto)])
	var tocados: Array = _pantalla.magia.lanzar_de_enemigo(e, sp, punto, obj)
	_pantalla._update_hp()
	var alguno_cayo: bool = false
	for t in tocados:
		if t is Combatant and _pantalla._aliados.has(t) and not (t as Combatant).is_alive():
			_pantalla.altas._caer_aliado(t)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla._end(false)
		return
	_pantalla._pausa_lectura()


# (fase 3) ¿Le llega el MANA para este hechizo? (lo que no es un hechizo, si)
func _le_llega_el_mana(e: Combatant, ab: AbilityData) -> bool:
	if not ab.has_meta(&"hechizo"):
		return true
	var sp: SpellData = ab.get_meta(&"hechizo")
	# una imbuicion que ya lleva puesta no la repite
	if sp.es_imbuicion() and e.imbue_usos > 0:
		return false
	return e.has_mana(float(sp.coste_mana))


# "Ana", "Ana y Luis", "Ana, Luis y Eva".
static func _y_nombres(lista: Array) -> String:
	var n: Array = lista.map(func(c): return String(c.nombre))
	if n.size() <= 1:
		return "" if n.is_empty() else String(n[0])
	return ", ".join(n.slice(0, n.size() - 1)) + " y " + String(n[-1])


# (09/11) La imbuicion de tu personaje florecido dura ATAQUES, como la tuya (CombatMagia._gastar_imbue): uno por ataque.
func _gastar_imbue_florecido(e: Combatant) -> void:
	if e.consumir_imbue():
		_pantalla._set_log("Se agota la imbuición de %s. ✨" % _pantalla._etq(e))


func _regenerar(e: Combatant) -> void:
	if e.regen_turno <= 0.0 or not e.is_alive():
		return
	if e.regen_cortada > 0:
		e.regen_cortada -= 1
		_pantalla._set_log("La carne de %s no se cierra: la luz se la ha quemado. ✨" % _pantalla._etq(e))
		return
	if e.current_hp >= e.max_hp:
		return
	var antes: float = e.current_hp
	e.heal(e.max_hp * e.regen_turno)
	_pantalla._update_hp()
	_pantalla._set_log("La carne de %s se cierra (+%d). 🩹" % [_pantalla._etq(e), roundi(e.current_hp - antes)])


func _elem_encima(e: Combatant) -> int:
	if e == null:
		return Elementos.Elemento.NINGUNO
	if e.imbue_usos > 0 and e.imbue_elemento != Elementos.Elemento.NINGUNO:
		return e.imbue_elemento
	return e.elemento_ataque


func _fx_sobre_mi(ab: AbilityData) -> void:
	if ab == null or ab.fx_sobre_mi < 0 or _pantalla._fx == null:
		return
	_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(_pantalla._player, _pantalla._player, 0.0, false, false, _elem_encima(_pantalla._player),
		ab.fx_sobre_mi, 1.3, true)


func _fx_adorno(e: Combatant, ab: AbilityData, obj: Combatant, lista_area = null) -> void:
	if ab == null or ab.dano_mult > 0.0:
		return
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(ab, e)
	if estilo == CombatFX.Estilo.MELEE:
		return   # sin dibujo propio: un empujon de tarjeta sin golpe no se ve, y mejor asi
	# Estas son las que MAS piden sonido: un bramido o un caparazon no hacen ni un punto de daño y
	# aun asi tienen que oirse. Por eso CombatFX dispara el sonido ANTES de descartar los adornos.
	var sfx: String = _pantalla.efectos._clave_sfx(ab)
	var el: int = _elem_encima(e)
	if CombatFX.SOBRE_SI_MISMO.has(estilo):
		_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, el, estilo, 1.3, true, sfx)
		return
	# LAS DE APOYO (objetivo_aliado ALIADO/GRUPO -- Muro de aliados, Grito de aliento, Purificar...)
	# van sobre QUIEN LAS RECIBE, no sobre 'obj'. 'obj' es el enemigo que tengas seleccionado (el que
	# usaría un ataque normal), y una habilidad de apoyo no depende de eso para nada -- se puede
	# lanzar con cualquier enemigo marcado, o ninguno. Sin este gate caía en el 'else' de mas abajo
	# y el adorno (el muro, el grito) se dibujaba encima del ENEMIGO, que es justo el sitio contrario
	# al que dice la propia descripcion de la habilidad. Estas NO pasan por _objetivos_area_aliados
	# porque esa reparte SEGUN LA HUELLA de un area (adyacentes al principal); un apoyo de grupo no
	# tiene "principal" que golpear, va a TODOS por igual.
	if ab.objetivo_aliado == AbilityData.Objetivo.GRUPO:
		# EN EL MAPA, solo los tuyos que pillo su huella (combat_habilidades._aliados_mapa).
		var grupo_ad = _pantalla.habilidades._aliados_mapa
		for al in (grupo_ad if grupo_ad != null else _pantalla._aliados_vivos()):
			_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, el, estilo, 1.0, true, sfx)
		return
	if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
		_pantalla.efectos._fx_golpe(e, _pantalla._hab_objetivo_aliado(), 0.0, false, false, el, estilo, 1.0, true, sfx)
		return
	if obj == null:
		return
	if lista_area != null or ab.es_area():
		for o in (lista_area if lista_area != null else _pantalla.objetivos._objetivos_area_aliados(ab, obj)):
			_pantalla.efectos._fx_golpe(e, o["c"], 0.0, false, false, el, estilo,
				float(o["escala"]), true, sfx)
	else:
		_pantalla.efectos._fx_golpe(e, obj, 0.0, false, false, el, estilo, 1.0, true, sfx)


# ORDEN REAL (07/10, el Rey tirano, ver MutacionData): cada orden_cada turnos suyos, si le caben subditos (los mismos
# huecos que el Brote), saca UNO de su orden_pool sin gastar el turno ni cargar: lo hace y luego actua como siempre. Va
# en su propia tanda de efectos (la gota sale de el y cae donde nace el subdito, con su gesto de brote).
func _orden_real(e: Combatant) -> void:
	if not e.orden_real or e.orden_pool.is_empty() or _pantalla._espejo:
		return
	if e.orden_espera > 0:
		e.orden_espera -= 1
		return
	if not _hay_sitio_para_invocar(e):
		return
	var pick: EnemyData = e.orden_pool[randi() % e.orden_pool.size()]
	var cria: Combatant = _pantalla.altas._invocar_slime(pick)
	if cria == null:
		return
	e.orden_espera = maxi(0, e.orden_cada - 1)
	# EN EL MAPA la escupe en arco DETRAS de los tuyos (09/10, el 16: sitio_cria_acorrala); su "gota" es ella volando.
	if _pantalla.tactico:
		_pantalla.turno_mapa.lanzar_cria(cria, pick, _pantalla.turno_mapa.pos_de(e),
			_pantalla.turno_mapa.sitio_cria_acorrala(e, pick), true)
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, e.elemento_ataque,
		CombatFX.Estilo.CRIA_LANZADA if _pantalla.tactico else CombatFX.Estilo.ESCUPITAJO, 1.2, true,
		"", AbilityData.Gesto.AUTO, &"brote")
	_pantalla._update_hp()
	_pantalla._log_extra("👑 %s da una orden: ¡un %s se le pone delante!" % [_pantalla._etq(e), pick.enemy_name.to_lower()])


# LA LLAMADA (31/10, los mutantes del rey rata, ver MutacionData): de llamada_min a llamada_max ratas, sin pasar de
# llamada_tope suyas vivas. EN EL MAPA el suelo se raja junto a el (la grieta de los brotes) y cada rata salta fuera
# (CombatTactico.lanzar_cria con de_grieta); van en su propia tanda, despues del chillido. El Rey del desguace las arma:
# mas vida y mas lentas (en la barra y en el mapa).
func _llamada(e: Combatant) -> void:
	var vivas: int = 0
	for c in _pantalla._enemies:
		if c != e and c.is_alive() and c.familia == e.familia:
			vivas += 1
	var n: int = mini(randi_range(e.llamada_min, e.llamada_max), e.llamada_tope - vivas)
	if n <= 0:
		return
	var data: EnemyData = RATA_ACORAZADA if e.camada_acorazada else RATA_CAMADA
	var hoyo: Vector2 = _pantalla.turno_mapa.sitio_grieta(e, data) if _pantalla.tactico else Vector2.ZERO
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	var salen: int = 0
	for k in n:
		var cria: Combatant = data.crear_combatant(0.2, false, false, &"", _pantalla.altas._piso())
		if e.camada_acorazada:
			cria.max_hp *= e.acorazada_vida
			cria.current_hp = cria.max_hp
			cria.velocidad_mult *= e.acorazada_lenta
			cria.mov_mult = e.acorazada_lenta
		if _pantalla.altas._meter_enemigo(cria, true) < 0:
			break   # no cabe ninguna mas
		salen += 1
		if _pantalla.tactico:
			_pantalla.turno_mapa.lanzar_cria(cria, data, hoyo, _pantalla.turno_mapa.sitio_salida_grieta(hoyo, data, k),
				true, Color(0, 0, 0, 0), true)
			_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, Elementos.Elemento.NINGUNO,
				CombatFX.Estilo.REY_LLAMADA, 1.0, true, "", AbilityData.Gesto.QUIETO, &"")
	if salen <= 0:
		return
	_pantalla._update_hp()
	_pantalla._log_extra("🐀 ¡%s llama a su camada! %s del suelo." % [_pantalla._etq(e),
		"Sale una rata" if salen == 1 else "Salen %d ratas" % salen])


# LA COSTRA DE AMBAR ROTA (02/11, el Tocon ambarino, ver MutacionData): suelta UNO al azar de sus bichos, sin pasar de
# costra_tope vivos de los suyos. EN EL MAPA sale de el de un salto, como las crias del Rey (CombatTactico.lanzar_cria).
func costra_rota(e: Combatant) -> void:
	e.costra_rota = false
	if not e.is_alive() or _pantalla._espejo:
		return
	_pantalla._log_extra("🍯 ¡Se le rompe la costra de ámbar a %s!" % _pantalla._etq(e))
	if e.costra_bichos.is_empty():
		return
	var vivos: int = 0
	for c in _pantalla._enemies:
		if c.is_alive() and c.sprite_res != "" and e.costra_bichos.any(func(b): return b.resource_path == c.sprite_res):
			vivos += 1
	if vivos >= e.costra_tope:
		return
	var data: EnemyData = e.costra_bichos[randi() % e.costra_bichos.size()]
	var bicho: Combatant = data.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	if _pantalla.altas._meter_enemigo(bicho, true) < 0:
		return   # no cabe
	if _pantalla.tactico:
		# Salta del ambar roto a su lado, hacia los tuyos (sin gota ni grieta: cae por tiempo, como la cria del brotado).
		_pantalla.turno_mapa.lanzar_cria(bicho, data, _pantalla.turno_mapa.pos_de(e),
			_pantalla.turno_mapa.sitio_grieta(e, data))
	_pantalla._update_hp()
	_pantalla._log_extra("🪲 Del ámbar roto sale %s." % data.enemy_name.to_lower())


# EL RACIMO SUELTA UNA CRIA (18/11, la Piña negra, ver MutacionData): al empezar CADA turno suyo, sin gastarlo, una cria
# (cria_data), si tiene menos de crias_tope suyas vivas. Su vida, cria_vida de la de un mutante cria_vida_de de su enemigo
# en este piso (el 35 % de un Apagaluces); Bebe la luz, la de la madre. EN EL MAPA la de abajo del racimo se suelta (su
# gesto 'soltar') y cae a su lado, hacia los tuyos (CombatTactico.lanzar_cria). Al morir se lo cuenta: _pantalla._cria_muerta.
func _soltar_cria(e: Combatant) -> void:
	if e.cria_data == null or e.crias_tope <= 0 or not e.is_alive() or _pantalla._espejo:
		return
	var vivas: int = 0
	for c in _pantalla._enemies:
		if c.is_alive() and c.madre_cria == e:
			vivas += 1
	if vivas >= e.crias_tope:
		return
	var data: EnemyData = e.cria_data
	var cria: Combatant = data.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	var vida: float = vida_de_cria(e, _pantalla.altas._piso())
	if vida > 0.0:
		cria.max_hp = vida
		cria.current_hp = vida
	cria.madre_cria = e
	cria.bebe_luz_vel = e.bebe_luz_vel
	cria.bebe_luz_dano = e.bebe_luz_dano
	if e.bebe_luz_vel > 0.0 or e.bebe_luz_dano > 0.0:
		cria.apply_status(StatusEffects.Id.BEBE_LUZ, 999)
	if _pantalla.altas._meter_enemigo(cria, true) < 0:
		return   # no cabe
	_pantalla.efectos.golpe_al_aire(e, &"soltar")
	if _pantalla.tactico:
		_pantalla.turno_mapa.lanzar_cria(cria, data, _pantalla.turno_mapa.pos_de(e),
			_pantalla.turno_mapa.sitio_grieta(e, data))
	_pantalla._update_hp()
	_pantalla._log_extra("🍇 Del racimo de %s se suelta una cría." % _pantalla._etq(e))


# La vida de la cria que suelta 'e': cria_vida de la de su mutante cria_vida_de (de su mismo enemigo) en ese piso. -1 = la
# de su ficha. Suelta para la prueba.
static func vida_de_cria(e: Combatant, piso: int) -> float:
	if e.cria_vida_de == &"" or e.sprite_res == "":
		return -1.0
	var ed: EnemyData = load(e.sprite_res) as EnemyData
	if ed == null or ed.mutacion_de(e.cria_vida_de) == null:
		return -1.0
	return ed.crear_combatant(0.5, true, false, e.cria_vida_de, piso).max_hp * e.cria_vida


# CHUPAR A LOS ENRAIZADOS (02/11, el Espantajo, ver MutacionData): a cada uno de los tuyos clavado al suelo le quita
# chupa_enraizados de su vida MAXIMA (sin armadura que valga: no es un golpe) y se cura justo lo que le ha quitado.
func _chupar_enraizados(e: Combatant) -> void:
	if e.chupa_enraizados <= 0.0 or not e.is_alive() or _pantalla._espejo:
		return
	var total: float = 0.0
	var nombres: Array = []
	for al in _pantalla._aliados_vivos():
		if not al.enraizado():
			continue
		var antes: float = al.current_hp
		al.take_damage(minf(al.max_hp * e.chupa_enraizados, al.current_hp), true)
		var quitado: float = antes - al.current_hp
		if quitado <= 0.0:
			continue
		total += quitado
		nombres.append(al.nombre)
		# los hilos violeta de el hasta sus pies (TrentAire.CHUPAR): solo el dibujo, el daño ya va puesto
		_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.TRENT_CHUPAR,
			1.0, true)
		if not al.is_alive():
			_pantalla.altas._caer_aliado(al)
	if total <= 0.0:
		return
	e.heal(total)
	print("[chupar] %s chupa %.2f a %s y se cura" % [e.nombre, total, ", ".join(nombres)])
	_pantalla._log_extra("🖤 %s chupa de las raíces de %s y recupera %s de vida." % [_pantalla._etq(e), ", ".join(nombres), _pantalla._n(total)])
	_pantalla._update_hp()


# LA INFECCION A LOS SUYOS (09/11, el Aventurero florecido): cada enemigo vivo (menos el) a forma_radio de sus pies tira
# infecta_suyos de quedar INFECTADO. Solo en el mapa y en quien lleva la pelea (el estado viaja con los demas).
func _infectar_suyos(e: Combatant, ab: AbilityData) -> void:
	if not _pantalla.tactico or _pantalla._espejo:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var nombres: Array = []
	for o in _pantalla._vivos():
		if o == e or t.cuerpo_de(o) == null or t.pies_de(o).distance_to(t.pies_de(e)) > ab.forma_radio:
			continue
		if infectar(o, ab.infecta_suyos):
			nombres.append(_pantalla._etq(o))
	if not nombres.is_empty():
		_pantalla._log_extra("🦠 Las esporas de %s se le meten dentro a %s." % [_pantalla._etq(e), ", ".join(nombres)])


# Tira 'prob' de dejar a 'c' INFECTADO (o le renueva los turnos). true si le entra.
func infectar(c: Combatant, prob: float) -> bool:
	if c == null or not c.is_alive() or randf() >= prob:
		return false
	c.apply_status(StatusEffects.Id.INFECTADO)
	return c.has_status(StatusEffects.Id.INFECTADO)   # (los micónidos son inmunes: son el hongo)


# LUZ QUE ATRAE (09/11, la Campana palida y el Aventurero florecido, ver MutacionData): al empezar su turno, a cada uno de
# los tuyos que este a atrae_radio px o menos lo acerca atrae_px hacia el (el tiron de siempre: viaja por red). Los
# enraizados no se mueven (pedir_desliz ya lo mira).
func _luz_que_atrae(e: Combatant) -> void:
	if e.atrae_radio <= 0.0 or not e.is_alive() or _pantalla._espejo or not _pantalla.tactico:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var nombres: Array = []
	for al in _pantalla._aliados_vivos():
		if t.cuerpo_de(al) == null or t.pies_de(e).distance_to(t.pies_de(al)) > e.atrae_radio:
			continue
		t.pedir_juntar(al, e, e.atrae_px)
		nombres.append(_pantalla._etq(al))
		# (10/11) las motas de luz que vuelven a su campana (en pixel: TacticoMapa._miconido_pixel, SIMA_ATRAE)
		_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SIMA_ATRAE, 1.0, true)
	if nombres.is_empty():
		return
	print("[luz] %s atrae a %s" % [e.nombre, ", ".join(nombres)])
	# (12/11) el Insomnio de la Polilla insomne: sus ojos, no una luz
	if e.mutacion == &"insomne":
		_pantalla._log_extra("👁 Los ojos de %s tiran de %s." % [_pantalla._etq(e), ", ".join(nombres)])
	else:
		_pantalla._log_extra("☀ La luz de %s atrae a %s." % [_pantalla._etq(e), ", ".join(nombres)])


# TENTACULOS QUE CUELGAN (13/11, el Ojo de la tormenta, ver MutacionData): al empezar su turno, un latigazo automatico a
# todos los tuyos que tenga pegados (hueco <= tentaculos_hueco: el del cuerpo a cuerpo, debajo o al lado). Es su golpe
# MAGICO del elemento de sus tentaculos por tentaculos_mult, resuelto como el corte de viento (se esquiva, lo para la
# Voluntad y la armadura magica). Solo en el mapa (en la fila no hay "debajo") y quien lleva la pelea: el daño y los
# numeros llegan a los espejos por el camino de siempre.
func _tentaculos_que_cuelgan(e: Combatant) -> void:
	if e.tentaculos_hueco <= 0.0 or not e.is_alive() or _pantalla._espejo or not _pantalla.tactico:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var partes: Array = []
	var esquivan: Array = []
	var tocados: Array = []
	for al in _pantalla._aliados_vivos():
		if t.cuerpo_de(al) == null or t.hueco_entre(al, e) > e.tentaculos_hueco:
			continue
		# El primero lleva su gesto (los tentaculos que restallan); los demas, solo el golpe.
		var d: float = golpe_elemental(e, al, e.tentaculos_mult, e.tentaculos_elem, CombatFX.Estilo.ABERRACION_CUELGAN,
			&"tentaculos" if partes.is_empty() and esquivan.is_empty() else &"")
		if d > 0.0:
			partes.append("%s de daño a %s" % [_pantalla._n(d), al.nombre])
			tocados.append(al)
		else:
			esquivan.append(al.nombre)
	if partes.is_empty() and esquivan.is_empty():
		return
	_pantalla._update_hp()
	var linea: String = "⚡ Los tentáculos de %s azotan a quien tiene debajo" % _pantalla._etq(e)
	if not partes.is_empty():
		linea += " e infligen " + ", ".join(partes)
	if not esquivan.is_empty():
		linea += ("; " if not partes.is_empty() else ": ") + ", ".join(esquivan) + (" lo esquiva" if esquivan.size() == 1
			else " lo esquivan")
	_pantalla._log_extra(linea)
	print("[tentaculos] %s: %s" % [e.nombre, linea])
	# Los que caen, caen como con cualquier golpe (CombatEnemigos, los hechizos de enemigo); si no queda nadie, se acaba.
	var alguno_cayo: bool = false
	for al in tocados:
		if not (al as Combatant).is_alive():
			_pantalla.altas._caer_aliado(al)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla._end(false)


# Un golpe MAGICO de 'e' a 't' fuera de habilidad, de un elemento dado y por 'frac' de lo normal (el corte de viento de la
# Segadora y los tentaculos del Ojo de la tormenta). Devuelve el daño (0 si lo esquiva).
func golpe_elemental(e: Combatant, t: Combatant, frac: float, elem: int, estilo: int, anim: StringName = &"") -> float:
	if e == null or t == null or frac <= 0.0 or not t.is_alive() or not e.is_alive():
		return 0.0
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = elem
	var r: Dictionary = StatsMath.resolve_magico_enemigo(e, t, true, defiende_de(t, e))
	var dano: float = 0.0
	if r.get("evaded", false):
		_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, elem, estilo, 0.8, true, "", AbilityData.Gesto.AUTO,
			anim if anim != &"" else null)
	else:
		dano = float(r["damage"]) * frac * e.dummy_dmg_out_mult
		t.take_damage(dano)
		_pantalla.efectos._fx_golpe(e, t, dano, bool(r.get("crit", false)), false, elem, estilo,
			0.8, false, "", AbilityData.Gesto.AUTO, anim if anim != &"" else null, 0, float(r.get("mult_elem", 1.0)))
	e.elemento_ataque = suyo
	return dano


# Y VUELVE A BROTAR ENTERA a los costra_turnos turnos suyos (al empezar el que toca). Tambien la CAPA DE AMBAR de los
# tuyos con el set Ambar (03/11), que es la misma costra: la llama CombatPantalla al empezar su turno.
func costra_vuelve(e: Combatant) -> void:
	if e.costra_max <= 0.0 or e.costra > 0.0 or e.costra_espera <= 0 or _pantalla._espejo:
		return
	e.costra_espera -= 1
	if e.costra_espera > 0:
		_pantalla._update_hp()   # (el contador de puntos, tambien en el espejo)
		return
	e.costra = e.costra_max
	e.costra_rota = false
	if _pantalla._enemies.has(e):
		_pantalla._log_extra("🍯 A %s le vuelve a brotar la costra de ámbar." % _pantalla._etq(e))
	else:
		_pantalla._log_extra("🍯 A %s se le vuelve a formar la capa de ámbar." % _pantalla._etq(e))
	_pantalla._update_hp()


# EL CAPULLO DE CENIZA (03/11): si la habilidad entra, nace un enemigo de verdad sobre el golpeado, con su barra y
# seleccionable, con esta parte de la vida maxima de quien lo teje. El atrapado queda clavado; al romperse, al acabarse
# sus turnos o al morir la Tejedora, se suelta. Solo quien lleva la pelea.
const CAPULLO_VIDA := 0.35
const CAPULLO: EnemyData = preload("res://resources/enemigos_invocados/capullo_ceniza.tres")

func poner_capullo(e: Combatant, presa: Combatant) -> void:
	if _pantalla._espejo or not e.is_alive() or not presa.is_alive() or presa.has_status(StatusEffects.Id.ENCAPULLADO):
		return
	var c: Combatant = CAPULLO.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	c.max_hp = e.max_hp * CAPULLO_VIDA
	c.current_hp = c.max_hp
	c.capullo_madre = e
	c.capullo_presa = presa
	if _pantalla.altas._meter_enemigo(c, true) < 0:
		return   # no cabe
	presa.apply_status(StatusEffects.Id.ENCAPULLADO)
	if _pantalla.tactico:
		var donde: Vector2 = _pantalla.turno_mapa.pos_de(presa)
		_pantalla.turno_mapa.lanzar_cria(c, CAPULLO, donde, donde)
	_pantalla._update_hp()
	_pantalla._log_extra("🕸️ %s envuelve a %s en un capullo de seda ardiendo." % [_pantalla._etq(e), presa.nombre])


# Lo que se revisa al morir un enemigo: si era un capullo, suelta a su presa; si era la que los teje, se deshacen.
func al_morir_capullo(muerto: Combatant) -> void:
	if _pantalla._espejo:
		return
	if muerto.capullo_presa != null:
		muerto.capullo_presa.quitar_estado(StatusEffects.Id.ENCAPULLADO)
		_pantalla._log_extra("🕸️ Se rompe el capullo: %s queda libre." % muerto.capullo_presa.nombre)
		muerto.capullo_presa = null
	for c in _pantalla._enemies.duplicate():
		if c.capullo_madre == muerto and c.is_alive():
			c.current_hp = 0.0
			_pantalla._morir_enemigo(c)


# Al empezar el turno de uno de los tuyos: el capullo cuya presa ya no esta encapullada (se le ha acabado) se deshace.
func revisar_capullos() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._enemies.duplicate():
		if c.capullo_presa != null and c.is_alive() and (not c.capullo_presa.has_status(StatusEffects.Id.ENCAPULLADO) \
				or not c.capullo_presa.is_alive()):
			c.current_hp = 0.0
			_pantalla._morir_enemigo(c)


# LOS MUTANTES DEL ESCARABAJO (04/11, memoria escarabajo-mutante). Cada fotograma, en quien lleva la pelea: lo que depende
# de como esten las cosas ahora mismo (baja del aire, Orbita, Coraza), para no tener que tocar cada salida.
const LIMADURAS_MULT := 0.06   # + daño por limadura en la habilidad que las gasta

func tick_escarabajo() -> void:
	var imantado: bool = _pantalla._aliados.any(func(a): return a.is_alive() and a.has_status(StatusEffects.Id.IMANTADO))
	for e in _pantalla._enemies:
		if not e.is_alive():
			continue
		if e.limaduras_gastadas:
			e.limaduras_gastadas = false
			e._quitar_status(StatusEffects.Id.LIMADURAS)
		var vuela: bool = e.charging != null and e.charging.en_vuelo
		if e.has_status(StatusEffects.Id.EN_VUELO) and not vuela:
			e._quitar_status(StatusEffects.Id.EN_VUELO)
		if e.derribado:
			e.derribado = false
			if vuela:
				var linea: String = _pantalla.interrumpir(e, null, true)
				if linea != "":
					_pantalla._log_extra("🪽 ¡%s cae del aire y pierde el ataque!" % _pantalla._etq(e))
				_pantalla._update_hp()
		if e.orbita and imantado != e.has_status(StatusEffects.Id.ORBITA):
			if imantado:
				e.apply_status(StatusEffects.Id.ORBITA)
			else:
				e._quitar_status(StatusEffects.Id.ORBITA)
		var coraza: bool = e.has_status(StatusEffects.Id.CORAZA_IMAN)
		if coraza and not e.imparable:
			e.imparable = true
			e.imparable_coraza = true
		elif not coraza and e.imparable_coraza:
			e.imparable = false
			e.imparable_coraza = false


func _limaduras_mult(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.gasta_limaduras:
		return 1.0
	var lim = e.get_status(StatusEffects.Id.LIMADURAS)
	if lim == null:
		return 1.0
	e.limaduras_gastadas = true
	return 1.0 + LIMADURAS_MULT * float(lim.stacks)


# EL RAYO DE MANA (18/11): el daño sale de lo bebido (AbilityData.RAYO_BASE + RAYO_POR_MANA x mana, hasta RAYO_TOPE).
# Su dano_mult en el .tres es 1: esto es TODO su multiplicador.
static func _rayo_mult(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.rayo_mana:
		return 1.0
	return minf(AbilityData.RAYO_BASE + AbilityData.RAYO_POR_MANA * e.mana_bebido, AbilityData.RAYO_TOPE)


# LO CARGADO QUE VA SE VE (18/11): el peso del golpe del rayo lleva su carga (AbilityData.peso_rayo).
static func peso_rayo(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.rayo_mana:
		return 1.0
	return AbilityData.peso_rayo(e.mana_bebido, e.rayo_tope)


# ¿Suelta el rayo este turno? Lleno, si; con rayo_min o mas, con rayo_prob; sin carga, no.
static func rayo_listo(e: Combatant) -> bool:
	if e.mana_bebido >= e.rayo_tope - 0.001:
		return true
	return e.mana_bebido >= e.rayo_min and randf() < e.rayo_prob


# PEGA Y SE VA: acabados sus golpes, se aleja de 't'. El Iman errante, con alguien Imantado, se queda encima (Orbita).
func _pega_y_se_va(e: Combatant, t: Combatant) -> void:
	if e.pega_y_se_va <= 0.0 or not _pantalla.tactico or _pantalla._espejo:
		return
	if e.orbita and _pantalla._aliados.any(func(a): return a.is_alive() and a.has_status(StatusEffects.Id.IMANTADO)):
		return
	_pantalla.turno_mapa.pedir_retirada(e, t, e.pega_y_se_va)


# ADHERENCIA: si el turno de 'c' empieza a su lado, mueve la mitad (Id.ADHERIDO se va al empezar el siguiente).
func turno_junto_al_iman(c: Combatant) -> void:
	if not _pantalla.tactico or _pantalla._espejo or c == null or not c.is_alive():
		return
	for e in _pantalla._enemies:
		if e.is_alive() and e.adherencia_radio > 0.0 \
				and _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(c)) <= e.adherencia_radio:
			c.apply_status(StatusEffects.Id.ADHERIDO)
			_pantalla._log_extra("🧲 %s está tan cerca de %s que le cuesta moverse." % [c.nombre, _pantalla._etq(e)])
			_pantalla._update_hp()
			return


# EL SET CAMPO MAGNETICO: cada tantos turnos de 'c', los enemigos pegados a el pierden parte de su barra.
func campo_magnetico(c: Combatant) -> void:
	if c == null or c.runa_campo_cada <= 0 or not _pantalla.tactico or _pantalla._espejo:
		return
	c.runa_campo_cuenta += 1
	if c.runa_campo_cuenta < c.runa_campo_cada:
		return
	c.runa_campo_cuenta = 0
	var n: int = 0
	for e in _pantalla._enemies:
		if e.is_alive() and _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(c)) <= c.runa_campo_radio:
			_pantalla._gauge[e] = maxf(0.0, float(_pantalla._gauge.get(e, 0.0)) - _pantalla.UMBRAL * c.runa_campo_barra)
			n += 1
	if n > 0:
		_pantalla._log_extra("🧲 El campo magnético de %s frena a %d enemigo%s." % [c.nombre, n, "" if n == 1 else "s"])


# LAS CARGAS (03/11, las arañas mutantes, ver MutacionData). Una mas; en cuanto llega al tope, estalla. Solo quien lleva la pelea.
# (20/11) LAS FASES DE LA LUNA (el Cazador lunar), al EMPEZAR su turno: la siguiente (la primera, nueva). La fase va en
# la magnitud de su pasiva a la vista (FASES_LUNA), que viaja a los espejos como cualquier estado. En MENGUANTE se cura.
const NOMBRE_FASE := ["🌑 Luna nueva", "🌒 Luna creciente", "🌕 Luna llena", "🌘 Luna menguante"]

func fase_de_luna(e: Combatant) -> void:
	if not e.fases_luna or _pantalla._espejo:
		return
	e.fase_luna = e.turnos_luna % 4
	e.turnos_luna += 1
	e.apply_status(StatusEffects.Id.FASES_LUNA, 999, float(e.fase_luna))
	_pantalla._log_extra("%s sobre %s." % [NOMBRE_FASE[e.fase_luna], _pantalla._etq(e)])
	if e.fase_luna == Combatant.FASE_MENGUANTE and e.is_alive() and e.current_hp < e.max_hp:
		var antes: float = e.current_hp
		e.heal(e.max_hp * e.luna_cura)
		_pantalla._update_hp()
		_pantalla._set_log("La luz de la luna le cierra las heridas a %s (+%d). 🌘" % [_pantalla._etq(e),
			roundi(e.current_hp - antes)])


# (20/11) EL SET NOCHE DE LUNA (runas del acechador), al EMPEZAR el turno de uno de los tuyos que lo lleve: lo mismo que al
# Cazador, con los numeros del set (Runas.aplicar). La fase va en la magnitud de su estado NOCHE_LUNA (su chip, con la
# lunita de la fase), que viaja a los espejos.
func fase_de_luna_runa(c: Combatant) -> void:
	if not c.runa_luna or _pantalla._espejo:
		return
	c.fase_luna = c.turnos_luna % 4
	c.turnos_luna += 1
	c.apply_status(StatusEffects.Id.NOCHE_LUNA, 999, float(c.fase_luna))
	_pantalla._log_extra("%s sobre %s (Noche de luna)." % [NOMBRE_FASE[c.fase_luna], _pantalla._etq(c)])
	if c.fase_luna == Combatant.FASE_MENGUANTE and c.is_alive() and c.current_hp < c.max_hp:
		var antes: float = c.current_hp
		c.heal(c.max_hp * c.luna_cura)
		_pantalla._update_hp()
		_pantalla._set_log("La luz de la luna le cierra las heridas a %s (+%d). 🌘" % [_pantalla._etq(c),
			roundi(c.current_hp - antes)])


# (20/11) PACIENCIA DEL CAZADOR (el acechador mutante), al EMPEZAR su turno: empezarlo AUN escondido = un turno entero en
# las sombras (+1). Con la cuenta llena, el golpe de este turno sale desde las sombras (_enemy_resolver_golpes_).
func paciencia_al_empezar(e: Combatant, aturdido: bool) -> void:
	if e.paciencia_turnos <= 0 or _pantalla._espejo:
		return
	e.paciencia_golpe = false
	e.paciencia_soltada = false
	e.paciencia_marca = false
	if e.en_sombras() and not aturdido:
		e.paciencia_carga = mini(e.paciencia_carga + 1, e.paciencia_turnos)
		print("[paciencia] %s: %d/%d" % [e.nombre, e.paciencia_carga, e.paciencia_turnos])
	if e.paciencia_carga >= e.paciencia_turnos and e.en_sombras():
		e.paciencia_golpe = true


# (20/11) PACIENCIA DEL CAZADOR en su golpe (el basico y las habilidades): con la cuenta llena, x(1 + paciencia_extra) a
# todo lo de esa accion (a todos los que pille); y atacar le saca de las sombras. Se suelta aunque falle.
func _paciencia_mult(e: Combatant, t: Combatant = null) -> float:
	var m: float = 1.0
	if e.paciencia_golpe:
		m = 1.0 + e.paciencia_extra
		if not e.paciencia_soltada:
			e.paciencia_soltada = true
			_pantalla._log_extra("🌑 %s ataca desde las sombras: +%d %% de daño." % [_pantalla._etq(e),
				roundi(e.paciencia_extra * 100.0)])
	if e.paciencia_turnos > 0 and e.en_sombras() and not _pantalla._espejo:
		e.salir_de_sombras()
	return m


# (20/11) AL ACABAR SU TURNO (lo llama CombatPantalla al dar el turno al siguiente): PACIENCIA DEL CAZADOR. Si soltó el
# golpe desde las sombras, la cuenta vuelve a 0; y se funde en las sombras SIEMPRE (vivo y si no lo esta ya).
func fin_de_turno(e: Combatant) -> void:
	if e == null or e.paciencia_turnos <= 0 or _pantalla._espejo or not _pantalla._enemies.has(e):
		return
	if e.paciencia_soltada:
		e.paciencia_carga = 0
	# (20/11, el jefe: "algo menos roto") LA MARCA DE LA LUNA: si este turno su ataque ha ACERTADO a alguien con la marca,
	# +1 a la Paciencia (UNO por ataque, aunque pille a varios o de varios golpes). Despues de vaciarla: si ese mismo golpe
	# soltaba el +50 %, el +1 ya cuenta para la siguiente.
	if e.paciencia_marca:
		e.paciencia_carga = mini(e.paciencia_carga + 1, e.paciencia_turnos)
		print("[paciencia] %s: le da al marcado -> %d/%d" % [e.nombre, e.paciencia_carga, e.paciencia_turnos])
	e.paciencia_golpe = false
	e.paciencia_soltada = false
	e.paciencia_marca = false
	if e.is_alive() and not e.en_sombras():
		e.apply_status(StatusEffects.Id.EN_SOMBRAS)
		_pantalla._set_log("%s se funde con las sombras. 🌑" % _pantalla._etq(e))


func sumar_carga(e: Combatant) -> void:
	if e == null or e.carga_elemento < 0 or _pantalla._espejo or not e.is_alive():
		return
	e.cargas += 1
	print("[cargas] %s gana una carga -> %d/%d" % [e.nombre, e.cargas, e.carga_tope])
	if e.cargas >= e.carga_tope:
		_estallar(e)


# LE DAN CON SU ELEMENTO: en vez de hacerle daño (su resist_elemental casi lo anula) la cura la cuarta parte de lo que
# habria hecho y le da una carga, aunque este aturdida. Si la llena, estalla en ese instante, en mitad del turno de otro.
const CARGA_ABSORBE_CURA := 0.25

func absorber_elemento(e: Combatant, elem: int, dmg: float) -> void:
	if e == null or e.carga_elemento < 0 or elem != e.carga_elemento or _pantalla._espejo or not e.is_alive():
		return
	var habria: float = dmg / maxf(float(e.resist_elemental.get(elem, 1.0)), 0.01)
	e.heal(habria * CARGA_ABSORBE_CURA)
	_pantalla._log_extra("✨ %s absorbe %s y recupera %s de vida." % [_pantalla._etq(e), Elementos.nombre(elem), _pantalla._n(habria * CARGA_ABSORBE_CURA)])
	_pantalla._update_hp()
	sumar_carga(e)


# EL ESTALLIDO: sale sin gastar turno ni avisar con una carga, a los tuyos que pille su circulo, y el contador vuelve a 0.
# El daño es magico del elemento de sus cargas y lo que pone, lo de la habilidad.
func _estallar(e: Combatant) -> void:
	e.cargas = 0
	var ab: AbilityData = e.carga_estallido
	if ab == null:
		return
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, e.carga_elemento, ab.fx_estilo, 1.0, true, "", AbilityData.Gesto.AUTO, ab)
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = e.carga_elemento
	var nombres: Array = []
	for v in _pantalla._aliados:
		if not v.is_alive():
			continue
		if _pantalla.tactico and _pantalla.turno_mapa.pies_de(v).distance_to(_pantalla.turno_mapa.pies_de(e)) \
				> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(v):
			continue
		var res: Dictionary = StatsMath.resolve_magico_enemigo(e, v, false, defiende_de(v, e))
		var d: float = float(res.damage) * ab.dano_mult
		v.take_damage(d)
		var puestos: Array = _enemy_tirar_efectos(e, ab, v, 1.0, "objetivo")
		nombres.append(v.nombre + ((" (%s)" % ", ".join(puestos)) if not puestos.is_empty() else ""))
		_pantalla.efectos._fx_golpe(e, v, d, bool(res.crit), false, e.carga_elemento, CombatFX.Estilo.SLIME_GOLPE, 1.0, false)
		if not v.is_alive():
			_pantalla.altas._caer_aliado(v)
	e.elemento_ataque = suyo
	_pantalla._update_hp()
	_pantalla._log_extra("💥 %s suelta %s%s" % [_pantalla._etq(e), ab.nombre,
		(": %s." % ", ".join(nombres)) if not nombres.is_empty() else "."])
	if _pantalla.altas.derrota():
		_pantalla._end(false)


# A MI ESPALDA (31/10, ver MutacionData): con menos de espalda_vida de su vida, sin nada cargando y con ratas suyas
# vivas, espalda_prob de esconderse. Devuelve la rata que le cubre (la mas cercana a los tuyos) o null. EN EL MAPA lo
# decide CombatTactico al empezar su turno (recula de un salto detras de ella); aqui, si no hay mapa.
func rata_para_recular(e: Combatant) -> Combatant:
	if e.espalda_vida <= 0.0 or e.max_hp <= 0.0 or e.current_hp / e.max_hp >= e.espalda_vida or e.charging != null \
			or e.aturdido() or _pantalla._espejo:
		return null
	var ratas: Array = []
	for c in _pantalla._enemies:
		if c != e and c.is_alive() and c.familia == e.familia:
			ratas.append(c)
	if ratas.is_empty() or randf() >= e.espalda_prob:
		return null
	if not _pantalla.tactico:
		return ratas[randi() % ratas.size()]
	return _pantalla.turno_mapa.mas_cerca_de_los_tuyos(ratas)


# Su turno, si se esconde: la rata que le cubre actua YA (se le llena la barra) y el se queda detras.
func _a_mi_espalda(e: Combatant) -> bool:
	var rata: Combatant = _pantalla.turno_mapa.cede_de(e) if _pantalla.tactico else rata_para_recular(e)
	if rata == null or not rata.is_alive():
		return false
	_pantalla._gauge[rata] = _pantalla.UMBRAL
	_pantalla._set_log("🐀 %s se esconde detrás de %s: «¡Tú, por tu rey!»" % [_pantalla._etq(e), _pantalla._etq(rata)])
	_pantalla._pausa_lectura()
	return true


# EL DECRETO (07/10, el Rey tirano): marca a uno de los tuyos (el que mas le pesa de su tabla, este donde este) con el
# estado DECRETO, sin tirada: es una orden a sus subditos (van solo a por el y le pegan decreto_mult). Sin daño.
func _decreto(e: Combatant, ab: AbilityData) -> void:
	e.start_cooldown(ab)
	var marcado: Combatant = null
	var w_mejor: float = -1.0
	for c in _pantalla._aliados_vivos():
		var w: float = _pantalla.objetivos._peso_aggro(c, e)
		if w > w_mejor:
			w_mejor = w
			marcado = c
	if marcado == null:
		_no_llega(e, ab)
		_pantalla._pausa_lectura()
		return
	marcado.apply_status(StatusEffects.Id.DECRETO, ab.decreto_turnos)
	marcado.decreto_mult = ab.decreto_mult
	_pantalla.efectos._fx_golpe(e, marcado, 0.0, false, false, Elementos.Elemento.NINGUNO,
		ab.fx_estilo if ab.fx_estilo >= 0 else CombatFX.Estilo.PASIVA_DESTELLO, 1.0, true, "", AbilityData.Gesto.AUTO,
		ab)
	_pantalla._set_log("👑 %s usa %s: ¡%s queda señalado! Sus súbditos van a por él %d turnos." % [_pantalla._etq(e),
		ab.nombre, marcado.nombre, ab.decreto_turnos])
	_pantalla._update_hp()
	_pantalla._pausa_lectura()


func _invocacion_lista(e: Combatant) -> AbilityData:
	for ab in e.habilidades:
		if ab.invoca_cantidad > 0 and e.ability_ready(ab) and _hay_sitio_para_invocar(e):
			return ab
	return null


# ¿Cabe invocar mas slimes al lado de 'e'? False si el escudo ya esta al tope (MAX_ENEMIGOS-1 = 3
# slimes vivos aparte del Rey) o si no hay hueco (ni cadaver reutilizable ni sitio para uno nuevo).
func _hay_sitio_para_invocar(e: Combatant) -> bool:
	var escolta_viva: int = 0
	var hay_hueco: bool = _pantalla._enemies.size() < _pantalla.MAX_ENEMIGOS
	for c in _pantalla._enemies:
		if c == e:
			continue
		if not c.is_alive():
			hay_hueco = true   # cadaver: se puede reutilizar su slot
		elif c.es_slime:
			escolta_viva += 1
	return escolta_viva < _pantalla.MAX_ENEMIGOS - 1 and hay_hueco


# EL RETRASO del enemigo (CombatPantalla.RETRASO_HABILIDAD): elige la habilidad y el sitio YA (huella roja en el
# suelo, como sus cargas) y se le echa atras la barra; sale al volver a llegar (_llega_retrasada). Las que no tienen
# huella recuerdan a QUIEN iban: si al llegar ya no le alcanza (se ha ido andando), busca otro o no llega.
var _victima_retraso: Dictionary = {}   # Combatant -> Combatant

func _enemy_begin_retraso(e: Combatant, ab: AbilityData, obj: Combatant = null) -> void:
	e.charging = ab
	if ab.en_vuelo:
		e.apply_status(StatusEffects.Id.EN_VUELO)
	e.charge_left = 0
	e.retrasando = true
	e.start_cooldown(ab)
	if _pantalla.turno_mapa.usa_huella(ab):
		_pantalla.turno_mapa.guardar_carga_enemigo(e, ab, obj)
	else:
		_victima_retraso[e] = obj
	_pantalla.echar_atras(e)
	print("[habilidad enemigo] %s prepara %s: sale al volver a llegar a la barra" % [e.nombre, ab.nombre])
	_pantalla._set_log("⏳ %s prepara %s. ¡Apártate! Si queda Aturdido, se interrumpe." % [_pantalla._etq(e), ab.nombre])
	_pantalla._update_hp()   # el chip ⏳ en su tarjeta
	_pantalla._pausa_lectura()


func _llega_retrasada(e: Combatant) -> void:
	var ab: AbilityData = e.charging
	e.retrasando = false
	var victima = _victima_retraso.get(e)
	_victima_retraso.erase(e)
	# DE CARGA: ahora empieza la carga de siempre (con la huella que ya eligio, si la tiene). En LUNA LLENA (el Cazador
	# lunar, 20/11) no espera: sale ya, tras el retraso de todas.
	if ab.carga_turnos > 0 and e.fase_luna == Combatant.FASE_LLENA:
		_pantalla._log_extra("🌕 Con la luna llena, %s no necesita cargar %s." % [_pantalla._etq(e), ab.nombre])
	elif ab.carga_turnos > 0:
		_enemy_begin_charge(e, ab, victima if victima is Combatant else null, true)
		return
	e.charging = null
	e.charge_left = 0
	if victima is Combatant and _pantalla.tactico and not _pantalla.turno_mapa.solo_a_si_mismo(ab) 			and not ((victima as Combatant).is_alive() and _pantalla.turno_mapa.llega(e, victima)):
		victima = null   # se le ha ido: a quien tenga a tiro ahora (el sorteo ya mira el alcance)
	_enemy_use_ability(e, ab, victima if victima is Combatant else null)


func _enemy_begin_charge(e: Combatant, ab: AbilityData, obj: Combatant = null, tras_retraso: bool = false) -> void:
	e.charging = ab
	if ab.en_vuelo:
		e.apply_status(StatusEffects.Id.EN_VUELO)
	e.charge_left = ab.carga_turnos
	if not tras_retraso:
		e.start_cooldown(ab)   # tras el retraso ya lo arranco al elegirla
	# EN EL MAPA elige YA donde va a caer y lo deja pintado en rojo: tienes la carga para salirte (tras el retraso,
	# el sitio ya esta elegido y pintado desde que la eligio).
	if _pantalla.tactico and _pantalla.turno_mapa.usa_huella(ab) 			and not (tras_retraso and _pantalla.turno_mapa.tiene_carga(e)):
		_pantalla.turno_mapa.guardar_carga_enemigo(e, ab, obj)
	print("[habilidad enemigo] %s empieza a cargar %s (%d turno%s)" % [
		e.nombre, ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	if ab.has_meta(&"hechizo"):
		_pantalla._set_log("🔮 %s empieza a recitar %s (%d turno%s). ¡Prepárate! Si queda Aturdido, se interrumpe." % [
			_pantalla._etq(e), ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	else:
		_pantalla._set_log("⚡ %s se prepara para %s. ¡Prepárate! Si queda Aturdido, se interrumpe." % [_pantalla._etq(e), ab.nombre])
	_pantalla._update_hp()   # pinta YA el chip ⚡ en SU tarjeta (si no, no saldria hasta el proximo refresco)
	_pantalla._pausa_lectura()


# Ejecuta una habilidad del enemigo: multi-golpe con dano_mult + sus estados (StatusApplication).
# SU EFECTO POR EL SUELO (el surco, el charco, la Marea...), con el COLOR del slime en la semilla (SlimeAire).
# (La Carga acorazada lleva en el nucleo el radio de su PISOTON: la linea no usa nucleo. FieraAire.area.)
func _suelo_de_habilidad(e: Combatant, ab: AbilityData) -> void:
	if ab.suelo_roto < 0 or _pantalla.turno_mapa.ultima_forma_enemigo == null:
		return
	_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.ultima_forma_enemigo,
		SlimeAire.semilla_con_color(randi(), ab.color_fx if ab.color_fx.a > 0.0 else e.color_visual),
		ab.pisoton_final if ab.pisoton_final > 0.0 else (float(ab.estrellas_fugaces) if ab.estrellas_fugaces > 0
			else ab.forma_nucleo))


# Espejo compacto de _usar_habilidad del jugador (sin energia/dual/excelia de ataque).
# 'victima' = el aliado que se la come. Viene por parametro (no se lee de un global) porque con
# varios de los tuyos en pie cada accion enemiga elige a quien va, y una habilidad CARGADA se
# resuelve turnos despues de anunciarse: para entonces su presa puede haber cambiado.
func _enemy_use_ability(e: Combatant, ab: AbilityData, victima: Combatant = null) -> void:
	# (31/10) LOS COLMILLOS ROTOS del jabali: con ellos partidos, su Cornada de cristal es la de los muñones (la de cristal
	# se enfria igual, o la volveria a elegir cada turno). Y al usar la de cristal, se le parten.
	if ab.rota != null and e.has_status(StatusEffects.Id.COLMILLOS_ROTOS):
		e.start_cooldown(ab)
		ab = ab.rota
	elif ab.rompe_colmillos > 0 and not _pantalla._espejo:
		e.apply_status(StatusEffects.Id.COLMILLOS_ROTOS, ab.rompe_colmillos)
		_pantalla._log_extra("💥 A %s se le parten los colmillos de cristal en la Cornada." % _pantalla._etq(e))
	# (09/11) LAS ESPORAS DE INFECCION tambien a los suyos que esten dentro (ver AbilityData.infecta_suyos).
	if ab.infecta_suyos > 0.0:
		_infectar_suyos(e, ab)
	# (09/11) LOS APOYOS DE TU PERSONAJE FLORECIDO: a los suyos (los bichos), no a los tuyos.
	if _es_apoyo_florecido(e, ab):
		_apoyo_florecido(e, ab)
		return
	# (10/11, fase 3) SU HECHIZO de daño o de debilitar: por la MISMA resolucion que los tuyos (CombatMagia), con rebotes,
	# dispersion, cadena, salpicon, tirones y todo ("las magias tienen que funcionar igual contra nosotros").
	if ab.has_meta(&"hechizo") and not (ab.get_meta(&"hechizo") as SpellData).es_imbuicion() and not ab.forma_a_aliados:
		_hechizo_florecido(e, ab, victima)
		return
	# (07/10) EL DECRETO del Rey tirano: no pega, señala.
	if ab.decreto_turnos > 0:
		_decreto(e, ab)
		return
	# LAS BURBUJAS FLOTANTES (06/10, el slime pestilente): no pegan a nadie al soltarlas; se quedan flotando por el suelo
	# hasta que alguien las atraviesa o revientan solas (CombatTactico.poner_burbujas). Solo en el mapa.
	if _pantalla.tactico and ab.burbujas_max > 0:
		e.start_cooldown(ab)
		var n_b: int = _pantalla.turno_mapa.poner_burbujas(e, ab)
		# Su gesto (se sacude y se le van las burbujas de la piel), que viaja a los espejos con el golpe.
		_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
			true, "", AbilityData.Gesto.AUTO, ab)
		_pantalla._set_log("🫧 %s suelta %d burbuja%s pestilente%s que se quedan flotando." % [_pantalla._etq(e), n_b,
			"" if n_b == 1 else "s", "" if n_b == 1 else "s"])
		_pantalla._pausa_lectura()
		return
	# EN EL MAPA, con su forma en la ficha: le cae a quien pille la huella (la de su carga, o la mejor desde
	# donde esta), no a la fila. [{c, escala}], el principal el primero. null = como en la fila.
	var lista_mapa = null
	var obj: Combatant = null
	var con_forma := false   # acaba de apuntar su forma en el mapa (turno_mapa.ultima_forma_enemigo es ESTA)
	# (06/10, el abisal) LOS RAYOS de la Constelacion y de la Mirada estelar: a quien crucen (con su dibujo).
	if _pantalla.tactico and (ab.constelacion or ab.mirada):
		lista_mapa = _pantalla.turno_mapa.reparto_rayos(e, ab, victima)
		obj = (lista_mapa as Array)[0]["c"] if not (lista_mapa as Array).is_empty() else null
	elif _pantalla.tactico and e.energia_de_jugador and ab.paso:
		# (09/11) EL PASO de tu personaje florecido: su circulo es DONDE ATERRIZA, no donde pega (como tu plan_paso). Le pega
		# al que tenia a tiro (CombatTactico.paso_llega) y el movimiento lo hace mover_enemigo.
		var presa_p: Combatant = victima if victima != null and victima.is_alive() 			else _pantalla.objetivos._elegir_objetivo_enemigo()
		lista_mapa = []
		if presa_p != null and _pantalla.turno_mapa.paso_llega(e, ab, presa_p):
			lista_mapa = [{"c": presa_p, "escala": 1.0}]
			_pantalla.turno_mapa.ultima_forma_enemigo = _pantalla.turno_mapa.forma_de(ab, e, _pantalla.turno_mapa.pies_de(presa_p))
		obj = presa_p if not (lista_mapa as Array).is_empty() else null
	elif _pantalla.tactico and _pantalla.turno_mapa.usa_huella(ab):
		lista_mapa = _pantalla.turno_mapa.reparto_enemigo(e, ab, victima)
		con_forma = true
		# LA LLUVIA DE ESTRELLAS: no a todos los de la huella, a los que les cae una cerca (y una vez por estrella).
		if ab.estrellas_fugaces > 0:
			lista_mapa = _pantalla.turno_mapa.reparto_lluvia(e, ab)
		obj = (lista_mapa as Array)[0]["c"] if not (lista_mapa as Array).is_empty() else null
	else:
		obj = victima if victima != null and victima.is_alive() else _pantalla.objetivos._elegir_objetivo_enemigo()
		# LAS QUE SOLO SE ECHA ENCIMA (la Ignicion) no necesitan a nadie a tiro. Ni LA INVOCACION (30/10, playtest: el
		# Brote del Rey "no llegaba a nadie" con los tuyos lejos y no sacaba ni una cria): saca las suyas igual.
		if _pantalla.tactico and (_pantalla.turno_mapa.solo_a_si_mismo(ab) or (ab.invoca_cantidad > 0 and ab.dano_mult <= 0.0)) \
				and (obj == null or ab.invoca_cantidad > 0):
			obj = e
	if obj == null:
		e.start_cooldown(ab)   # la solto igual (contra el suelo): no vale repetirla al turno siguiente
		# LA LLUVIA DE ESTRELLAS cae igual aunque no pille a nadie (con su gesto): se ve donde ha caido.
		if lista_mapa != null and ab.estrellas_fugaces > 0 and ab.suelo_roto >= 0 \
				and _pantalla.turno_mapa.ultima_forma_enemigo != null:
			_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
				true, _pantalla.efectos._clave_sfx(ab), AbilityData.Gesto.AUTO, ab)
			_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.ultima_forma_enemigo, randi(),
				float(ab.estrellas_fugaces))
			_pantalla.efectos.soltar_suelo()
		# SALE AUNQUE NO HAYA NADIE, como si le diera a alguien pero sin golpes. Primero fue la embestida (10/10, el jefe:
		# "se desplazara de todas formas aunque no haya nadie dentro"); ahora TODA la que tiene forma en el mapa (29/10, el
		# jefe: el Reventon salta y cae en su sitio, la Llamarada y las raices del Trent salen igual): se mueve si es de
		# moverse (el salto, la embestida), echa su efecto por el suelo sobre la forma que ha apuntado, deja lo que se
		# queda en el suelo (el charco de la Savia, los pedazos) y hace su gesto. Lo mismo que el camino de los golpes.
		elif con_forma and _pantalla.turno_mapa.ultima_forma_enemigo != null:
			var forma_suelta = _pantalla.turno_mapa.ultima_forma_enemigo
			_pantalla.turno_mapa.mover_enemigo(e, ab, [], 1)
			if ab.suelo_roto >= SueloRoto.Tipo.INSECTO_TELARANA:
				_pantalla.turno_mapa.desde_quien_lanza(e, forma_suelta)
			_suelo_de_habilidad(e, ab)
			if ab.charco_turnos > 0:
				_pantalla.turno_mapa.poner_charco(e, ab, forma_suelta)
			if ab.piezas > 0:
				_pantalla.turno_mapa.poner_piezas(e, ab, forma_suelta)
			_pantalla.efectos.golpe_al_aire(e, ab, _pantalla.efectos._clave_sfx(ab))
			_pantalla.efectos.soltar_suelo()
		_no_llega(e, ab)
		# LO QUE SE ECHA ENCIMA no depende de pillar a nadie (30/10: el Bramido cargado con los tuyos ya apartados se
		# quedaba sin su Furia). Igual que al acertar, donde los "self" van aparte de los golpes.
		var propios: Array = _enemy_tirar_efectos(e, ab, e, 1.0, "self")
		if not propios.is_empty():
			_pantalla._log_extra(_estados_txt(e, propios).strip_edges())
			_pantalla._update_hp()
		_pantalla._pausa_lectura()   # mismo motivo que en _enemy_turn: su barra ya se gasto, hay que reanudar
		return
	e.start_cooldown(ab)   # instantaneas: cooldown al usar (las cargadas ya lo arrancaron)
	print("[habilidad enemigo] %s usa %s contra %s" % [e.nombre, ab.nombre, obj.nombre])
	# Los que pilla el area: los de la huella en el mapa, o el principal y sus vecinos de fila.
	var lista_area = lista_mapa if lista_mapa != null \
		else (_pantalla.objetivos._objetivos_area_aliados(ab, obj) if ab.es_area() else null)
	_fx_adorno(e, ab, obj, lista_area)
	var total: float = 0.0
	var golpes: int = 0
	var estados_log: Array = []
	# CONTRAATAQUE del estoque (postura "En guardia"): responde a las habilidades UNA vez (no por
	# golpe). Con varios objetivos, el primero en guardia que esquive es quien contesta.
	var contra_txt: String = ""
	# Aliados que han recibido ALGO (para procesar caidas al final, sean uno o varios).
	var tocados: Array[Combatant] = []
	# Quien encajo la habilidad EN GUARDIA: se dice en el log (si no, con multi-golpe parece que
	# defender no sirvio de nada, cuando en realidad ha tapado todos los golpes).
	var defendieron: Array[Combatant] = []
	# Desglose para el log (como en tus habilidades): rastro golpe a golpe y reparto por aliado.
	var rastro: Array = []
	var dano_por_obj: Dictionary = {}
	# Y el multiplicador ELEMENTAL con el que le entro a cada uno: un area de fuego sobre el grupo
	# puede pegar x1.5 a uno y x0.5 al que lleva el manto, y eso hay que poder contarlo por separado.
	var mult_por_obj: Dictionary = {}
	var robado_total: float = 0.0   # lo que se ha curado chupando (AbilityData.robo_vida)
	if ab.dano_mult > 0.0:
		golpes = ab.num_golpes(1)   # los enemigos usan una sola "mano"
		# (09/11) TU PERSONAJE FLORECIDO pega como pegabas tu: con SUS manos (dual, arma+escudo) y, en las que suman
		# golpes por multitud, contando a los que pilla su huella. A la espalda (Oportunista): a uno solo, como tu.
		if e.energia_de_jugador:
			if lista_mapa != null and ab.salto_espalda and (lista_mapa as Array).size() > 1:
				lista_mapa = (lista_mapa as Array).slice(0, 1)
				lista_area = lista_mapa
			var n_pilla: int = (lista_mapa as Array).size() if lista_mapa != null and not (lista_mapa as Array).is_empty() else 1
			golpes = ab.num_golpes(e.ability_manos(ab), n_pilla)
			# LA GUARDIA ROTA (forma_escudo_largo): sus golpes de ESCUDO van por SU linea (CombatTactico.forma_escudazo), los
			# de arma por el tajo; a quien solo pilla el escudazo, solo le llegan los de escudo.
			_tajo_florecido = []
			_escudazo_florecido = []
			if ab.forma_escudo_largo > 0.0 and lista_mapa != null and _pantalla.turno_mapa.ultima_forma_enemigo != null:
				_tajo_florecido = (lista_mapa as Array).map(func(o): return o["c"])
				var f_esc = _pantalla.turno_mapa.forma_escudazo(ab, e, _pantalla.turno_mapa.ultima_forma_enemigo.centro)
				_escudazo_florecido = _pantalla.turno_mapa._reparto_en(ab, e, f_esc).map(func(o): return o["c"])
				for c_esc in _escudazo_florecido:
					if not _tajo_florecido.has(c_esc):
						(lista_mapa as Array).append({"c": c_esc, "escala": 1.0})
				lista_area = lista_mapa
		# EN EL MAPA el salto y la embestida mueven al bicho con su gesto (antes de encolar los golpes).
		if lista_mapa != null:
			_pantalla.turno_mapa.mover_enemigo(e, ab, lista_mapa, golpes)
			# Y SU EFECTO POR EL SUELO (el charco del Reventon, la Marea...): desde aqui a cada uno de los tuyos
			# el golpe le llega cuando el frente le alcanza. Con el COLOR del slime en la semilla (SlimeAire).
			if ab.suelo_roto >= SueloRoto.Tipo.INSECTO_TELARANA:
				_pantalla.turno_mapa.desde_quien_lanza(e, _pantalla.turno_mapa.ultima_forma_enemigo)
			_suelo_de_habilidad(e, ab)
			# Y EL CHARCO QUE SE QUEDA (la Savia): varios turnos suyos en el suelo, envenenando al que lo pise.
			if ab.charco_turnos > 0 and _pantalla.turno_mapa.ultima_forma_enemigo != null:
				_pantalla.turno_mapa.poner_charco(e, ab, _pantalla.turno_mapa.ultima_forma_enemigo)
			# (07/10, el Rey destronado) LAS PIEZAS que se quedan: los pedazos de la Escision, las esquirlas clavadas.
			if ab.piezas > 0 and _pantalla.turno_mapa.ultima_forma_enemigo != null:
				_pantalla.turno_mapa.poner_piezas(e, ab, _pantalla.turno_mapa.ultima_forma_enemigo)
		# LOS GOLPES SE REPARTEN por la huella (forma_reparte: la Tromba, la Escision): uno a cada uno de
		# los de dentro, por turnos y del mas cercano al centro al mas lejano. Va por la rama del reparto.
		var reparte_mapa: bool = lista_mapa != null and ab.forma_reparte
		if lista_area != null and not reparte_mapa:
			# AREA (SPLASH sobre tu grupo): el principal encaja los golpes al 100%; los adyacentes,
			# a area_secundario. Los estados llegan a los lados solo si area_efectos_secundarios.
			# EN EL MAPA, lo que no es area en la fila (un placaje en linea, una rociada en cono) les da a
			# todos los que pilla por igual, estados incluidos.
			for o in lista_area:
				var t: Combatant = o["c"]
				var esc: float = float(o["escala"])
				var es_princ: bool = t == obj or not ab.es_area()
				var esc_prob: float = 1.0 if es_princ else ab.area_prob_secundario
				# Los tramos lejanos prenden menos (AbilityData.tramos_bajan_prob: el Aleteo de la polilla).
				if lista_mapa != null and ab.tramos_bajan_prob:
					esc_prob *= esc
				var sub: Dictionary
				if lista_mapa != null and ab.forma_mitades:
					# LA DOBLE GUADAÑA: a cada uno, el golpe de la mitad (o las dos) en la que esta.
					sub = _enemy_resolver_mitades(e, ab, t, esc, contra_txt == "",
						es_princ or ab.area_efectos_secundarios, esc_prob)
				else:
					# (cada uno con SUS golpes si el reparto los dice: la Lluvia de estrellas, la Mirada estelar)
					sub = _enemy_resolver_golpes(e, ab, t, int(o.get("golpes", golpes)), esc, contra_txt == "",
						es_princ or ab.area_efectos_secundarios, esc_prob)
				# EL AGUJERO NEGRO (06/10, el abisal): al que le entra, se lo traga hacia su centro.
				# LA EMBESTIDA IMANTADA (04/11): al primero que pilla se lo lleva hasta el final de su linea.
				if lista_mapa != null and ab.arrastra_primero and es_princ and int(sub["conecto"]) > 0 and t.is_alive() \
						and _pantalla.turno_mapa.ultima_forma_enemigo != null:
					var fl = _pantalla.turno_mapa.ultima_forma_enemigo
					_pantalla.turno_mapa.pedir_atraccion(t, e, fl.centro + fl.dir * fl.radio, fl.radio)
				if lista_mapa != null and ab.atrae > 0.0 and int(sub["conecto"]) > 0 and t.is_alive() \
						and _pantalla.turno_mapa.ultima_forma_enemigo != null:
					_pantalla.turno_mapa.pedir_atraccion(t, e, _pantalla.turno_mapa.ultima_forma_enemigo.centro, ab.atrae)
				# EL EMPUJON (la Marea corrosiva, 28/09): al que le entra, cuando se ve llegar el golpe.
				if lista_mapa != null and not is_zero_approx(ab.tiron) and int(sub["conecto"]) > 0:
					_pantalla.turno_mapa.pedir_tiron(t, e, ab.tiron)
					# Y lo que le hace el empujon: grande, le corta lo que prepare; pequeño, le retrasa.
					var dsp: String = _pantalla.desplazado(t, ab.tiron, e)
					if dsp != "":
						_pantalla._set_log(dsp)
				# LA CARGA QUE ARROLLA (la acorazada) es un desplazamiento grande para el que pilla por medio.
				elif lista_mapa != null and ab.carga and ab.atraviesa and int(sub["conecto"]) > 0:
					var dsp2: String = _pantalla.desplazado(t, _pantalla.DESPLAZA_CORTA, e)
					if dsp2 != "":
						_pantalla._set_log(dsp2)
				# Y LA QUE SE PEGA (el Adherirse del chupasimas, 30/09): al primero al que le entre, se le queda encima.
				if lista_mapa != null and ab.pega and int(sub["conecto"]) > 0 and t.is_alive() and e.is_alive() \
						and _pantalla.turno_mapa.empezar_pegada(e, t):
					sub["estados"].append(str(StatusEffects.def(StatusEffects.Id.PEGADO).get("nombre", "?")))
				# Y EL QUE LOS APARTA A LOS LADOS (la Embestida del jabali, 28/09).
				# La embestida que te cruza te quita de en medio (10/10): eso es un desplazamiento, con lo que te corta o te
				# retrasa (la Cornada aparta 40 px: grande, te corta).
				# Y al que la ESQUIVA tambien se le quita de en medio (se aparta de un salto), sin el desplazamiento: el bicho
				# ya cuenta con que no estara ahi al llegar al final (CombatTactico.mover_enemigo).
				var cruzado: bool = ab.carga and not ab.forma_solo_primero
				if lista_mapa != null and ab.aparta_lados > 0.0 and (int(sub["conecto"]) > 0 or cruzado) and t.is_alive():
					_pantalla.turno_mapa.pedir_apartar(t, e, ab.aparta_lados, ab.carga)
					if ab.carga and not ab.atraviesa and int(sub["conecto"]) > 0:
						var dsp3: String = _pantalla.desplazado(t, ab.aparta_lados, e)
						if dsp3 != "":
							_pantalla._set_log(dsp3)
				total += float(sub["total"]); estados_log += sub["estados"]
				rastro += sub["rastro"]; dano_por_obj[t] = float(dano_por_obj.get(t, 0.0)) + float(sub["total"])
				mult_por_obj[t] = float(sub["mult_elem"]); robado_total += float(sub["robado"])
				if not tocados.has(t): tocados.append(t)
				if bool(sub["defendio"]) and not defendieron.has(t): defendieron.append(t)
				if String(sub["contra"]) != "": contra_txt = String(sub["contra"])
				if not e.is_alive(): break
		elif ab.reparto_por_golpe or reparte_mapa:
			# REPARTO POR GOLPE: cada golpe elige un aliado vivo al azar (pueden repetir objetivo).
			# El PRIMER golpe es el principal y va con el peso ENTERO (el aggro y la provocacion
			# mandan igual que en un turno normal: ~80% al que provoca). Los golpes ADICIONALES son
			# metralla: van con el peso ATENUADO, asi que tienden al tanque pero solo un poco. Sin
			# esto, el tanque se comia la tanda entera (~5 de 6) por acumulacion de tiradas.
			# OJO con 'aplicar_efectos': aqui hay UNA llamada a _enemy_resolver_golpes POR GOLPE, asi
			# que su rama de "efectos NO por golpe" (la que debe tirarse una sola vez por habilidad)
			# se disparaba una vez por golpe. Con el Doble Embate del slime (2 golpes x stacks 2)
			# salian 4 stacks de Pegajoso de un solo ataque en vez de 2. Aqui solo se dejan pasar los
			# efectos POR GOLPE; los de la habilidad se tiran una vez, fuera del bucle.
			var principal: Combatant = null
			var conecto_algo: int = 0
			for i in golpes:
				var t: Combatant = null
				var esc_t: float = 1.0
				if reparte_mapa:
					# Por turnos entre los de la huella que sigan en pie.
					var en_pie: Array = (lista_mapa as Array).filter(func(o): return (o["c"] as Combatant).is_alive())
					if en_pie.is_empty(): break
					t = en_pie[i % en_pie.size()]["c"]
					esc_t = float(en_pie[i % en_pie.size()]["escala"])
				else:
					t = _pantalla.objetivos._elegir_objetivo_enemigo(i > 0)
				if t == null: break
				if principal == null: principal = t
				var sub := _enemy_resolver_golpes(e, ab, t, 1, esc_t, contra_txt == "",
					ab.efectos_por_golpe, 1.0, i)
				total += float(sub["total"]); estados_log += sub["estados"]
				conecto_algo += int(sub["conecto"])
				rastro += sub["rastro"]; dano_por_obj[t] = float(dano_por_obj.get(t, 0.0)) + float(sub["total"])
				mult_por_obj[t] = float(sub["mult_elem"]); robado_total += float(sub["robado"])
				if not tocados.has(t): tocados.append(t)
				if bool(sub["defendio"]) and not defendieron.has(t): defendieron.append(t)
				if String(sub["contra"]) != "": contra_txt = String(sub["contra"])
				if not e.is_alive(): break
			# Efectos de la HABILIDAD (no por golpe): una sola tirada, sobre el objetivo PRINCIPAL (el
			# del primer golpe, el que eligio el aggro con peso entero). Mismas condiciones que dentro
			# de _enemy_resolver_golpes: hay que haber conectado algo y seguir vivos los dos.
			if not ab.efectos_por_golpe and conecto_algo > 0 and principal != null \
					and principal.is_alive() and e.is_alive():
				estados_log += _enemy_tirar_efectos(e, ab, principal, 1.0, "objetivo")
		else:
			# SINGLE (de siempre): todos los golpes al mismo objetivo.
			var sub := _enemy_resolver_golpes(e, ab, obj, golpes, 1.0, true, true)
			total = float(sub["total"]); estados_log = sub["estados"]; contra_txt = String(sub["contra"])
			rastro = sub["rastro"]; dano_por_obj[obj] = float(sub["total"])
			mult_por_obj[obj] = float(sub["mult_elem"]); robado_total += float(sub["robado"])
			tocados.append(obj)
			if bool(sub["defendio"]): defendieron.append(obj)
			# EL CAPULLO (la Tejedora de brasas): si ha entrado, nace sobre el golpeado.
			if ab.capullo and int(sub["conecto"]) > 0:
				poner_capullo(e, obj)
			# EL ENROSQUE (el ciempies, en el mapa): si ha entrado, se queda enroscado en el.
			if _pantalla.tactico and ab.enrosca and int(sub["conecto"]) > 0 and obj.is_alive() and e.is_alive() \
					and _pantalla.turno_mapa.empezar_enrosque(e, obj):
				estados_log.append(str(StatusEffects.def(StatusEffects.Id.ENROSCADO).get("nombre", "?")))
		_pantalla.efectos.soltar_suelo()
		print("        total: %.2f de daño en %d golpe%s (%d objetivo%s)" % [
			total, golpes, "" if golpes == 1 else "s", tocados.size(), "" if tocados.size() == 1 else "s"])
	else:
		# Habilidad de PURO ESTADO (sin daño): tira sus efectos a-objetivo. Si es de area (Bramido,
		# Alarido), el debuff cae sobre TODA la fila alcanzada; si no, solo sobre el objetivo.
		# (06/10, el Eclipse del abisal) EN EL MAPA, con su dibujo por el suelo y su gesto (sin golpes no salian).
		if lista_mapa != null and ab.suelo_roto >= 0 and _pantalla.turno_mapa.ultima_forma_enemigo != null:
			_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1 if _pantalla._fx != null else 0)
			_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
				true, _pantalla.efectos._clave_sfx(ab), AbilityData.Gesto.AUTO, ab)
			_pantalla.turno_mapa.desde_quien_lanza(e, _pantalla.turno_mapa.ultima_forma_enemigo)
			_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.ultima_forma_enemigo,
				SlimeAire.semilla_con_color(randi(), ab.color_fx if ab.color_fx.a > 0.0 else e.color_visual), ab.forma_nucleo)
			_pantalla.efectos.soltar_suelo()
		if lista_area != null:
			for o in lista_area:
				var t: Combatant = o["c"]
				estados_log += _enemy_tirar_efectos(e, ab, t, 1.0, "objetivo")
				if not tocados.has(t): tocados.append(t)
		elif obj == e:
			pass   # solo se echa algo encima (la Ignicion en el mapa): lo suyo va en los "self" de abajo
		else:
			estados_log += _enemy_tirar_efectos(e, ab, obj, 1.0, "objetivo")
			tocados.append(obj)

	# BUFFS PROPIOS (en_objetivo=false: Furia del minotauro, Fortaleza...): UNA vez por uso, no por
	# objetivo ni por golpe. Van aparte para que un area no los aplique varias veces.
	estados_log += _enemy_tirar_efectos(e, ab, e, 1.0, "self")
	if e.energia_de_jugador:
		# Lo suyo va como frase entera con su nombre ("Catalardio se queda en guardia"), no como "Causa ...": marca ¶.
		estados_log += _propio_florecido(e, ab, tocados).map(func(f): return "¶" + String(f))

	# INVOCACION (Rey Slime): saca hasta invoca_cantidad slimes al azar del pool. Para si se queda
	# sin hueco (sequito lleno / tope de 4). Va aparte del daño/estados: una habilidad podria pegar
	# Y invocar, aunque la del Rey es de pura invocacion (dano_mult 0).
	var invocados: int = 0
	if ab.invoca_cantidad > 0 and not ab.invoca_pool.is_empty():
		for _k in range(ab.invoca_cantidad):
			var pick: EnemyData = ab.invoca_pool[randi() % ab.invoca_pool.size()]
			var cria: Combatant = _pantalla.altas._invocar_slime(pick)
			if cria == null:
				break   # no cabe ninguno mas
			invocados += 1
			# EN EL MAPA nace con CUERPO y la escupe en arco DETRAS de los tuyos, para acorralarlos (09/10, el 16 del playtest
			# 08/10: antes salia ENTRE el Rey y los tuyos, medido desde el centro de su dibujo, y a veces DENTRO de el).
			if _pantalla.tactico:
				_pantalla.turno_mapa.lanzar_cria(cria, pick, _pantalla.turno_mapa.pos_de(e),
					_pantalla.turno_mapa.sitio_cria_acorrala(e, pick), true)
			# EL BROTE SE VE SALIR DE EL. Una gota gorda se DESPRENDE de la tarjeta del Rey y cae en
			# el hueco donde nace el secuaz, con su mismo color. Sin esto los slimes aparecian de la
			# nada y no se leia que habian salido de su masa, que es toda la gracia de la habilidad.
			# Cada gota en SU tanda, para que las dos no salgan pegadas.
			_pantalla.efectos._fx_tanda(_k)
			_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, e.elemento_ataque,
				CombatFX.Estilo.CRIA_LANZADA if _pantalla.tactico else CombatFX.Estilo.ESCUPITAJO, 1.2, true,
				"", ab.gesto, ab)   # el cuerpo del Rey hace SU brote (su fx_anim), no la embestida por defecto
		_pantalla._update_hp()   # refresca los bloques revividos/nuevos (nombre + barra)

	# LA LLAMADA (31/10, los mutantes del rey rata): su Chillido, ademas, trae a la camada por una grieta.
	if ab.llama_camada and e.llamada_max > 0 and not _pantalla._espejo:
		_llamada(e)

	# Mensaje: con daño va el DESGLOSE de dos lineas (mismo helper que tus habilidades: rastro golpe
	# a golpe + reparto por aliado); de puro estado, la cabecera simple (no hay golpes que contar).
	var msg: String
	if ab.dano_mult > 0.0:
		var titulo: String = "%s usa %s" % [_pantalla._etq(e), ab.nombre]
		if tocados.size() <= 1:
			titulo += " → %s" % _pantalla._etq(obj)
		var sin_dar: String = "… falla el golpe." if rastro.size() == 1 else "… falla los %d golpes." % rastro.size()
		msg = _pantalla.magia._log_desglose(titulo, rastro, tocados, dano_por_obj, total, sin_dar)
	else:
		msg = "%s usa %s" % [_pantalla._etq(e), ab.nombre]
		# SOLO SOBRE SI MISMO (la Ignicion): sin daño y sin nada que vaya al objetivo. Decia "usa Ignición contra
		# Daniel" porque 'obj' es a quien apuntaba ese turno (06/11, lo vio el jefe). Ahora: "usa Ignición y recibe
		# Encendido."
		var solo_propia: bool = true
		for a in ab.efectos:
			if a != null and a.estado >= 0 and a.en_objetivo:
				solo_propia = false
		var propios_txt: Array = []
		for s in estados_log:
			if String(s).ends_with(" (a sí mismo)"):
				propios_txt.append(String(s).trim_suffix(" (a sí mismo)"))
		if solo_propia and not propios_txt.is_empty():
			msg += " y recibe %s." % ", ".join(propios_txt)
			estados_log = estados_log.filter(func(s): return not String(s).ends_with(" (a sí mismo)"))
		elif obj == e or solo_propia:
			msg += "."
		else:
			msg += " y alcanza a %d de los tuyos." % tocados.size() if tocados.size() > 1 \
				else " contra %s." % _pantalla._etq(obj)
	if not defendieron.is_empty():
		# La guardia tapa TODOS los golpes del turno; si no se dice, con una habilidad multi-golpe
		# parece que defender no ha servido de nada.
		var nombres_def: Array = []
		for c in defendieron:
			nombres_def.append(c.nombre)
		msg += "  🛡️ %s aguanta%s en guardia (menos daño)." % [
			", ".join(nombres_def), "" if defendieron.size() == 1 else "n"]
	msg += _pantalla.magia._elem_reparto_txt(e.elemento_ataque, mult_por_obj)
	# Que se CHUPA lo que te saca. Sin decirlo, un bicho que drena se lee como un bicho que
	# simplemente no baja de vida, y eso parece un fallo en vez de su mecanica.
	# EL RAYO SE VACIA al acabar la habilidad ENTERA (no por objetivo: el segundo de la linea recibe la misma carga).
	if ab.rayo_mana:
		e.mana_bebido = 0.0
	if robado_total > 0.0:
		msg += "  🩸 Recupera %s de vida con lo que chupa." % _pantalla._n(robado_total)
		# LA GARRAPATA ENGORDA con cada chupada (EnemyData.hincha_tope).
		if e.hincha_tope > 0 and e.hinchazon < e.hincha_tope:
			e.hinchazon += 1
			msg += "  Se hincha (%d/%d)." % [e.hinchazon, e.hincha_tope]
	if not estados_log.is_empty():
		# "Causa X" lo que le pone a los tuyos; "<el bicho> recibe Y" lo suyo (las entradas propias traen "(a sí mismo)").
		msg += _estados_txt(e, estados_log)
	if invocados > 0:
		msg += "  ¡Brotan %d slime%s a su lado! 🟢" % [invocados, "" if invocados == 1 else "s"]
	if contra_txt != "":
		msg += "  " + contra_txt
	_pantalla._set_log(msg)
	_pantalla._update_hp()

	if not e.is_alive():
		# El contraataque de la postura lo ha matado en mitad de su propia habilidad: cae EL,
		# el combate solo acaba si era el ultimo que quedaba en pie.
		_pantalla._morir_enemigo(e)
		if _pantalla._vivos().is_empty():
			_pantalla._end(true)
		else:
			_pantalla._pausa_lectura()
		return
	# (tanda 3b) TU PERSONAJE FLORECIDO entra detras (Escolta, Oportunista) del que acaba de pegar.
	if ab.dano_mult > 0.0 and obj != null and obj.is_alive() and tocados.has(obj):
		_seguimientos_hongo(e, obj)
	# Caidas de TODOS los aliados tocados (el area puede tumbar a varios de golpe).
	var alguno_cayo: bool = false
	for t in tocados:
		if not t.is_alive():
			_pantalla.altas._caer_aliado(t)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla._end(false)
		return
	_pantalla._pausa_lectura()


# Resuelve 'n_golpes' de la habilidad 'ab' del enemigo 'e' sobre UN aliado 't', con 'escala' de daño
# (1.0 = pleno; area_secundario en los adyacentes). 'permitir_contra' deja que t (en guardia)
# devuelva UN golpe. 'aplicar_efectos' decide si t recibe los estados (el principal siempre; los
# adyacentes solo si la habilidad lo pide). Devuelve {total, conecto, estados, contra}.
# 'tanda_base' = por que golpe de la habilidad va esta llamada. Sirve SOLO para la animacion: los
# golpes con el mismo numero caen a la vez, y asi un area enemiga se ve como un barrido aunque
# aqui se siga resolviendo victima a victima (ver _fx_tanda). En el area vale 0 (cada llamada
# recorre sus golpes desde el principio); en reparto_por_golpe, donde el que llama trae un golpe
# suelto por vuelta, hay que pasarle el indice o los dos embates del slime caerian encima.
# (06/10) Con el ELEMENTO de la habilidad si lo pide (las estrellas del abisal son de luz): se le cambia al que la lanza
# mientras resuelve y se le devuelve el suyo.
func _enemy_resolver_golpes(e: Combatant, ab: AbilityData, t: Combatant, n_golpes: int,
		escala: float, permitir_contra: bool, aplicar_efectos: bool, escala_prob: float = 1.0,
		tanda_base: int = 0) -> Dictionary:
	# (09/11, el jefe: "que el enemigo tenga un elemento no significa que sus ataques sean de ese elemento") el elemento de
	# la FICHA es solo el de su BASICO (ab == null); una habilidad pega del que lleve ESCRITO y, si no lleva, sin elemento.
	if ab == null:
		return _enemy_resolver_golpes_(e, ab, t, n_golpes, escala, permitir_contra, aplicar_efectos, escala_prob,
			tanda_base)
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = ab.elemento_golpe if ab.elemento_golpe >= 0 else Elementos.Elemento.NINGUNO
	var r: Dictionary = _enemy_resolver_golpes_(e, ab, t, n_golpes, escala, permitir_contra, aplicar_efectos,
		escala_prob, tanda_base)
	e.elemento_ataque = suyo
	return r


func _enemy_resolver_golpes_(e: Combatant, ab: AbilityData, t: Combatant, n_golpes: int,
		escala: float, permitir_contra: bool, aplicar_efectos: bool, escala_prob: float = 1.0,
		tanda_base: int = 0) -> Dictionary:
	var pj_t: PersonajeData = Game.estados_mapa.pj_de_combatant(t)
	# LO MAGICO (AbilityData.es_magico) TAMBIEN se para defendiendo desde el 17/11: la Defensa magica del escudo, una
	# parte del bloqueo y el critico a la mitad (StatsMath.resolve_magico_enemigo). Pararlo entrena la VOLUNTAD (no la
	# Resistencia) y NO salta el riposte (paras el hechizo, no se lo devuelves).
	var magico: bool = ab != null and ab.es_magico
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(t, false)) or t.en_guardia) \
		and _pantalla.turno_mapa.cubre_de_frente(t, e)
	var total: float = 0.0
	var total_bruto: float = 0.0   # el mismo daño SIN mitigar, para la excelia de Resistencia
	var conecto: int = 0
	var estados: Array = []
	var contra: String = ""
	var rastro: Array = []   # un token por golpe para el desglose del log (mismo formato que el jugador)
	var esquivados: int = 0  # para la excelia de Agilidad, que se paga UNA vez al final
	var robado: float = 0.0  # vida que se ha chupado con esta tanda (AbilityData.robo_vida)
	var costra_hecha: float = 0.0   # (la costra de sangre) lo que se le ha endurecido con lo que chupa
	# EL ASPECTO lo pide la habilidad y, si no pide nada, el propio bicho (ver _estilo_de_habilidad).
	# Por aqui pasan LOS DOS caminos: con 'ab' cuando lanza tecnica y con 'ab' nulo cuando pega su
	# ataque basico, asi que pasarle el atacante es lo que hace que la rata muerda tambien sin
	# tecnica. Se saca UNA vez, fuera del bucle: es el mismo para todos sus golpes. Tambien se usa
	# en los que FALLAN, para que un escupitajo esquivado se vea salir y pasar de largo en vez de
	# convertirse en un empujon de tarjeta.
	var estilo_ab: int = _pantalla.efectos._estilo_de_habilidad(ab, e)
	# Y EL SONIDO igual: el suyo si lo tiene, y si no el generico de su estilo. Tambien fuera del
	# bucle, y tambien en los que fallan -- un escupitajo esquivado se oye salir.
	var sfx_ab: String = _pantalla.efectos._clave_sfx(ab)
	# QUE HACE SU CUERPO. Tambien fuera del bucle: el gesto es de la ACCION entera, no de cada golpe
	# (el Frenesi es una racha de seis mordiscos, pero la rata ataca desde su sitio UNA vez, no seis
	# veces cada una a su aire).
	var gesto_ab: int = _pantalla.efectos._gesto_de_habilidad(ab)
	var anim_ab: AbilityData = ab   # de ella sale la animacion (su fx_anim)
	# DESDE LAS SOMBRAS (30/10, el Mordisco sombrio: AbilityData.primero_infalible_en_sombras): el primer bocado no se ve
	# venir, asi que no se esquiva.
	var desde_sombras: bool = ab != null and ab.primero_infalible_en_sombras and e.en_sombras() and tanda_base == 0
	escala *= _paciencia_mult(e, t)
	# (20/11) LA LUNA LLENA del Cazador lunar: +luna_magia a lo magico que inflige.
	if magico and e.fase_luna == Combatant.FASE_LLENA:
		escala *= 1.0 + e.luna_magia
	# POR LA ESPALDA (30/10, el Mordisco a traicion): si su salto le dejo detras de 't', duele mas.
	if ab != null and ab.extra_espalda > 0.0 and _pantalla.tactico and _pantalla.turno_mapa.por_la_espalda(e, t):
		escala *= 1.0 + ab.extra_espalda
		print("        [%s] por la espalda: +%d %%" % [t.nombre, roundi(ab.extra_espalda * 100.0)])
	# (09/11) TU PERSONAJE FLORECIDO, golpe a golpe como en tu camino (CombatHabilidades._resolver_golpe_hab): cada golpe
	# con SU mano y su multiplicador (el dual intercala, arma+escudo alterna), el de escudo con la DEFENSA (y se ve como
	# escudazo), el critico y la penetracion que pone la habilidad, y con dos armas A LA VEZ todos en la misma tanda.
	var como_jugador: bool = ab != null and e.energia_de_jugador
	var manos_j: int = e.ability_manos(ab) if como_jugador else 1
	var plan_j: Array = ab.plan_golpes(n_golpes, manos_j) if como_jugador else []
	var idxs_j: Array = e.ability_hand_indices(ab) if como_jugador else []
	for i in n_golpes:
		var m_golpe: float = 1.0
		var atk_ov: float = -1.0
		var estilo_g: int = estilo_ab
		if como_jugador and ab.forma_escudo_largo > 0.0 and not _tajo_florecido.is_empty():
			var de_escudo: bool = ab.golpe_es_de_escudo(i)
			if (de_escudo and not _escudazo_florecido.has(t)) or (not de_escudo and not _tajo_florecido.has(t)):
				continue
		if como_jugador:
			m_golpe = float(plan_j[i]["mult"])
			if not idxs_j.is_empty():
				e.set_active_hand(int(idxs_j[mini(int(plan_j[i]["hand"]), idxs_j.size() - 1)]))
			if ab.golpe_es_de_escudo(i):
				atk_ov = e.atk_escudo()
				if not (ab.es_toda_de_escudo() and ab.fx_estilo >= 0):
					estilo_g = CombatFX.Estilo.ESCUDAZO
		_pantalla.efectos._fx_tanda(tanda_base + (0 if como_jugador and ab.dual_a_la_vez and manos_j >= 2 else i))
		# (la Mirada estelar NO FALLA: AbilityData.infalible)
		var esquivable: bool = (ab == null or not ab.infalible) and not (desde_sombras and i == 0) \
			and not (e.orbita and t.has_status(StatusEffects.Id.IMANTADO))
		var result := StatsMath.resolve_magico_enemigo(e, t, esquivable, defendiendo) if magico \
			else StatsMath.resolve_attack(e, t, defendiendo, atk_ov, ab.crit_extra if como_jugador else 0.0,
				ab.penetracion_extra if como_jugador else 0.0, esquivable)
		_pantalla._aplicar_pasivas(result, e, t)
		if result.evaded:
			print("        [%s] golpe %d: esquivado 💨" % [t.nombre, i + 1])
			Game.contadores.contar_esquiva(pj_t)   # contador oculto de Reflejos
			esquivados += 1
			rastro.append({"t": "falla", "c": t})
			_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, e.elemento_ataque, estilo_g, peso_rayo(e, ab), false, sfx_ab, gesto_ab,
				anim_ab)
			if t.en_guardia:
				al_esquivar_en_guardia(t, e)
			if t.en_guardia and permitir_contra and contra == "" and _devuelve_en_guardia(t, e):
				contra = _contraatacar(e, t)
				if not e.is_alive():
					break
		else:
			var dmg: float = result.damage * ab.dano_mult * escala * e.dummy_dmg_out_mult * m_golpe
			# Lo MISMO sin defensa, armadura ni bloqueo, con los MISMOS factores que 'dmg' (incluido
			# el dummy_dmg_out_mult, o el Saco regalaria bloqueo a cada porrazo de mentira). Lo miran
			# dos cosas: el contador de bloqueo de aqui y la excelia de Resistencia de mas abajo.
			var dmg_bruto: float = float(result.get("dmg_sin_mitigar", result.damage)) \
				* ab.dano_mult * escala * e.dummy_dmg_out_mult * m_golpe
			dmg *= _runa_corona_mult(t)
			dmg = _escolta_reparte(e, t, dmg)
			dmg *= _runa_musgo_mult(t, ab)
			dmg = _muro_encaja(e, t, dmg)
			dmg *= _limaduras_mult(e, ab)
			dmg *= _rayo_mult(e, ab)
			# CORTES DE VIENTO (05/11, el Vendaval rojo): su cuerpo a cuerpo pega menos, porque te llega ademas el corte.
			if e.cortes_viento > 0.0 and not magico:
				dmg *= e.cortes_melee_mult
			t.take_damage(dmg)
			_runas_al_encajar(e, t, false)
			_carne_al_encajar(e, t, dmg)
			_muro_al_encajar(e, t)
			_prov_al_encajar(e, t)
			# (23/11) RESPUESTA (arbol del basico del estoque): contraataca una vez con su basico.
			if t.fac_respuesta and t.is_alive() and permitir_contra and contra == "":
				t.fac_respuesta = false
				contra = _contraatacar(e, t, 1.0, true)
				if not e.is_alive():
					break
			_pantalla.objetivos.amenaza_por_parar(t, e, dmg_bruto - dmg)
			# ROBO DE VIDA del bicho (el Drenaje del chupasimas). Sobre el daño YA MITIGADO: contra
			# alguien con armadura, drenar le rinde poco, y esa es la gracia -- va a por el que va
			# ligero. Se acumula para decirlo UNA vez en el log y no una por golpe.
			if ab.robo_vida_en(e.fase_luna) > 0.0 and e.costra_sangre > 0.0:
				# LA COSTRA DE SANGRE (18/11): lo que chupa no le cura, se le vuelve costra (x costra_sangre del daño, hasta
				# su vida maxima). La capa es la del Tocon: se come los golpes antes que la vida.
				var antes_c: float = e.costra
				e.costra = minf(e.costra + dmg * e.costra_sangre, e.costra_max)
				e.costra_rota = false
				costra_hecha += e.costra - antes_c
			elif ab.robo_vida_en(e.fase_luna) > 0.0:   # (20/11: la Caida de la luna, solo en la menguante)
				var cur: float = dmg * ab.robo_vida_en(e.fase_luna)
				e.heal(cur)
				robado += cur
			_pantalla.efectos._fx_golpe(e, t, dmg, result.crit, false, e.elemento_ataque, estilo_g, peso_rayo(e, ab), false,
				sfx_ab, gesto_ab, anim_ab, 0, float(result.get("mult_elem", 1.0)))
			# Igual que en el golpe basico: si el manto ha recortado el daño, se cobra la carga.
			# El tope por accion hace que una habilidad de cinco golpes cueste una, no cinco.
			if t.resiste_por_afinidad(e.elemento_ataque):
				t.gastar_imbue_defensiva()
			Game.desgaste.desgastar_armadura(pj_t)   # DURABILIDAD: cada golpe encajado gasta las piezas
			Game.contadores.contar_dano_recibido(dmg, pj_t)   # daño encajado (informe; ya no gatea ningun desarrollo)
			# AUTORREGENERACION: solo lo que paras con la guardia arriba, igual que en el golpe basico.
			if defendiendo:
				Game.contadores.contar_dano_bloqueado(dmg_bruto, dmg, pj_t)
				Game.desgaste.desgastar_escudo(pj_t)   # DURABILIDAD: cada golpe parado gasta el escudo
			total += dmg
			# El bruto se acumula golpe a golpe: es con lo que se mide la Resistencia (abajo), igual
			# que en el golpe basico.
			total_bruto += dmg_bruto
			conecto += 1
			if e.paciencia_turnos > 0 and t.has_status(StatusEffects.Id.MARCA_LUNA):
				e.paciencia_marca = true   # (20/11) le ha dado al marcado: +1 a la Paciencia al acabar el turno
			rastro.append({"t": "💥" + _pantalla._n(dmg) if result.crit else _pantalla._n(dmg), "c": t})
			var et := "[%s] golpe %d: %s %.2f" % [t.nombre, i + 1, ("CRITICO 💥" if result.crit else "acierta"), dmg]
			if ab.efectos_por_golpe and aplicar_efectos:
				var ap: Array = _enemy_tirar_efectos(e, ab, t, escala, "objetivo", escala_prob)
				estados += ap
				if not ap.is_empty():
					et += "  -> " + ", ".join(ap)
			# (09/11) TU PERSONAJE FLORECIDO: su IMBUICION (el veneno del Filo emponzoñado), golpe a golpe como en tu camino.
			if como_jugador and t.is_alive():
				var imb_f: String = e.roll_imbue(t)
				if imb_f != "":
					estados.append(imb_f)
					et += "  ⚡ " + imb_f
			print("        " + et)
			# RIPOSTE AL BLOQUEAR (escudo pequeño). La OTRA punta del de _enemy_turn. Va en el
			# 'else' del evaded a proposito: el de esquiva es de la POSTURA y ya esta arriba.
			# Comparte la MISMA cuota que aquel ('contra == ""'): uno por accion. Sin eso, una
			# habilidad de seis golpes contra una rodela al 35% devolveria dos estocadas por turno
			# y el escudo pequeño pasaria a ser el que mas daño hace del juego.
			var fac_p: String = al_parar(e, t, dmg, defendiendo and not magico)
			if fac_p != "":
				et += fac_p
				_pantalla._log_extra(fac_p.strip_edges())
			if permitir_contra and contra == "":
				contra = _riposte_bloqueo(e, t, defendiendo and not magico)
				if not e.is_alive():
					break
		if not t.is_alive():
			break
	# Efectos NO por golpe: una tirada si conecto algo y siguen vivos ambos (un contraataque puede
	# haber matado al enemigo a mitad de su propia habilidad: un muerto no te envenena).
	# (Guardia rota del florecido) lo que aplica es del escudo: solo a quien se ha comido el escudazo
	var sin_escudazo: bool = como_jugador and ab.forma_escudo_largo > 0.0 and not _tajo_florecido.is_empty() 		and not _escudazo_florecido.has(t)
	if aplicar_efectos and not ab.efectos_por_golpe and conecto > 0 and t.is_alive() and e.is_alive() and not sin_escudazo:
		estados += _enemy_tirar_efectos(e, ab, t, escala, "objetivo", escala_prob)
	# CORTES DE VIENTO (05/11, el Vendaval rojo): tras su golpe de arma, el corte sale de la garra y sigue de largo.
	if e.cortes_viento > 0.0 and not magico and e.is_alive():
		cortes_tras_golpe(e, t)
	# REY DE LA CAMADA: tras su habilidad, sus ratas saltan detras de el (una vez por accion).
	if conecto > 0:
		_pega_y_se_va(e, t)
	# (18/11, los mutantes de la chupasimas) BEBE MANA, una vez por uso; SE APARTA (el Sorbo); el RAYO se vacia al soltarlo.
	if ab != null and conecto > 0 and ab.roba_mana > 0.0:
		var bebido: float = e.beber_mana(t, ab.roba_mana)
		if bebido > 0.0:
			_pantalla._log_extra("💧 %s le bebe %s de maná a %s." % [_pantalla._etq(e), _pantalla._n(bebido), t.nombre])
	if ab != null and conecto > 0 and ab.se_aparta > 0.0 and _pantalla.tactico and not _pantalla._espejo:
		_pantalla.turno_mapa.pedir_retirada(e, t, ab.se_aparta)
	if costra_hecha > 0.0:
		_pantalla._log_extra("🩸 A %s se le endurece la costra de sangre (+%s)." % [_pantalla._etq(e), _pantalla._n(costra_hecha)])
	if conecto > 0 and e.camada_salto > 0.0 and t.is_alive():
		var camada: String = _pantalla._camada_salta(e, t)
		if camada != "":
			_pantalla._set_log(camada)
	# Excelia: encajar el golpe entrena la Resistencia de QUIEN lo encaja, modulada por el daño.
	# Mismo trato que el ataque BASICO (ver _enemy_turn): que el enemigo use una habilidad en vez de
	# pegar de frente no puede cambiar lo que aprendes de comertelo. Antes esta rama solo pagaba la
	# parte del GOLPE, asi que defender contra las habilidades —justo cuando mas falta hace— no
	# entrenaba nada, y con lo aficionados que son los bichos a las habilidades eso era un agujero
	# gordo en la Resistencia del que hace de tanque.
	var aggro_mult: float = _pantalla.objetivos._mult_resistencia_aggro(t)
	if total > 0.0:
		var dmg_mult: float = clampf(total_bruto / maxf(1.0, float(t.max_hp) * 0.1), 0.5, 2.0)
		Game.excelia.ganar("resistencia", _pantalla._reto(e, pj_t) * dmg_mult,
			Game.GAIN_RESISTENCIA_GOLPE * aggro_mult, Game.recolectar.RETO_MAX_FISICO, pj_t)
		# Y si era MAGICO, ademas la Voluntad (lo dijo el usuario: la Resistencia no puede subir menos que antes).
		if magico:
			Game.excelia.ganar_voluntad_golpe_magico(_pantalla._reto(e, pj_t), total_bruto, float(t.max_hp), pj_t)
		if not magico and bool(_pantalla._defendiendo.get(t, false)):
			Game.excelia.ganar("resistencia", _pantalla._reto(e, pj_t) * t.defend_block,
				Game.GAIN_RESISTENCIA_BLOQUEO * aggro_mult, Game.recolectar.RETO_MAX_FISICO, pj_t)
		# Y PARAR MAGIA defendiendo entrena la VOLUNTAD (17/11), el espejo de lo de arriba.
		if magico and defendiendo and bool(_pantalla._defendiendo.get(t, false)):
			Game.excelia.ganar_voluntad_bloqueo_magico(_pantalla._reto(e, pj_t), t, aggro_mult, pj_t)
	# Y esquivar entrena Agilidad, igual que en el basico. Se paga UNA sola vez por habilidad y no
	# por golpe esquivado: una de cinco golpes no puede rendir cinco veces mas que un ataque normal.
	# Los golpes de mas suben el reto (aguantar un chaparron es mas dificil que un golpe suelto) pero
	# con tope, para que la habilidad larga sea mejor que la corta sin ser cinco veces mejor.
	if esquivados > 0:
		Game.excelia.ganar("agilidad", _pantalla._reto(e, pj_t) * minf(float(esquivados), ESQUIVA_HAB_MAX),
			Game.GAIN_AGILIDAD_ESQUIVAR, Game.recolectar.RETO_MAX_FISICO, pj_t)
	# 'defendio' sube al log: la guardia dura TODO el turno y tapa todos los golpes, pero si no se
	# dice, con una habilidad multi-golpe parece que el escudo no ha hecho nada.
	# El multiplicador ELEMENTAL de este atacante contra ESTE objetivo. Es constante para el par
	# (e, t) -- sale del perfil del defensor, no del golpe -- asi que se saca una vez y sube al
	# que llama, que es quien monta el mensaje y sabe cuantos objetivos hubo.
	return {"total": total, "conecto": conecto, "estados": estados, "contra": contra,
		"defendio": defendiendo, "rastro": rastro, "robado": robado,
		"mult_elem": Elementos.mult_recibido(e.elemento_ataque, t)}


# ============================================================
#  LOS CORTES DE VIENTO (05/11, los mutantes de la Segadora; plan elegant-popping-firefly)
# ============================================================
# UN CORTE DE VIENTO de 'e' a 't': MAGICO (de su Magia, contra la defensa magica, StatsMath.resolve_magico_enemigo), de
# elemento VIENTO (su multiplicador por material, el aire y lo quemado, Elementos.mult_recibido) y de 'frac' x ese golpe.
# Se esquiva como un hechizo. Devuelve el daño hecho.
func corte_viento(e: Combatant, t: Combatant, frac: float) -> float:
	return golpe_elemental(e, t, frac, Elementos.Elemento.VIENTO, CORTE_ESTILO)

# Como se ve el corte (el de la Segadora; sus cortes en pixel van con los efectos, paso 6 del plan).
const CORTE_ESTILO := CombatFX.Estilo.INSECTO_VIENTO
# Lo que SIGUE el corte por detras del cuerpo de quien lo encaja (px): pilla a quien este justo detras.
const CORTE_SIGUE := 70.0
const CORTE_ANCHO := 18.0

# ¿'t' SE DEFIENDE de lo que le tira 'e'? Defendiendo (o En guardia) y de cara: la guardia solo cubre por delante. La
# usan los golpes MAGICOS sueltos (17/11: el estallido, el golpe elemental, los rebotes, las burbujas), que antes no
# miraban la guardia; los fisicos de cada sitio la escriben a mano igual.
func defiende_de(t: Combatant, e: Combatant) -> bool:
	if t == null or e == null:
		return false
	return (bool(_pantalla._defendiendo.get(t, false)) or t.en_guardia) and _pantalla.turno_mapa.cubre_de_frente(t, e)


# EL TAJO DE LA ZONA DE SIEGA (la de sierra, CombatTactico._zona_siega): un golpe de arma suyo de zona_siega x lo normal,
# fuera de turno, a quien se ha metido en su alcance. Se esquiva y se para como cualquier golpe; con sus efectos (el
# sangrado de su basico) por la puerta comun. Si es el Vendaval, tambien suelta su corte.
func tajo_zona_siega(e: Combatant, t: Combatant) -> void:
	if e == null or t == null or not e.is_alive() or not t.is_alive():
		return
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(t, false)) or t.en_guardia) \
		and _pantalla.turno_mapa.cubre_de_frente(t, e)
	var r: Dictionary = StatsMath.resolve_attack(e, t, defendiendo)
	_pantalla._aplicar_pasivas(r, e, t)
	if r.get("evaded", false):
		_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, e.elemento_ataque, CombatFX.Estilo.INSECTO_TAJO, 1.0, false)
		_pantalla._log_extra("✱ %s se mete en la Zona de siega de %s y esquiva el tajo" % [t.nombre, _pantalla._etq(e)])
		return
	var dmg: float = float(r["damage"]) * e.zona_siega * e.dummy_dmg_out_mult
	if e.cortes_viento > 0.0:
		dmg *= e.cortes_melee_mult
	t.take_damage(dmg)
	_pantalla.efectos._fx_golpe(e, t, dmg, bool(r.get("crit", false)), false, e.elemento_ataque, CombatFX.Estilo.INSECTO_TAJO, 1.0, false,
		"", AbilityData.Gesto.AUTO, null, 0, float(r.get("mult_elem", 1.0)))
	var puestos: Array = []
	if not e.on_hit.is_empty():
		var ab := AbilityData.new()
		ab.efectos = e.on_hit
		puestos = _enemy_tirar_efectos(e, ab, t, 1.0, "objetivo")
	_pantalla._update_hp()
	_pantalla._log_extra("✱ %s se mete en la Zona de siega de %s: el tajo le inflige %s de daño%s" % [t.nombre, _pantalla._etq(e), _pantalla._n(dmg),
		(" (" + ", ".join(puestos) + ")") if not puestos.is_empty() else ""])
	if e.cortes_viento > 0.0 and e.is_alive():
		cortes_tras_golpe(e, t)


# Tras un golpe de arma del Vendaval rojo a 't': su corte a 't' y a quien este en la linea que sigue detras de el.
func cortes_tras_golpe(e: Combatant, t: Combatant) -> void:
	var a_quien: Array = [t]
	if _pantalla.tactico:
		for o in _pantalla.turno_mapa.en_linea_detras(e, t, CORTE_SIGUE, CORTE_ANCHO):
			if not a_quien.has(o):
				a_quien.append(o)
	var partes: Array = []
	for v in a_quien:
		var d: float = corte_viento(e, v, e.cortes_viento)
		partes.append("%s %s" % [(v as Combatant).nombre, _pantalla._n(d)] if d > 0.0 else "%s lo esquiva" % (v as Combatant).nombre)
	_pantalla._update_hp()
	_pantalla._log_extra("💨 El corte de viento de %s sigue de largo: %s" % [_pantalla._etq(e), ", ".join(partes)])


# LA DOBLE GUADAÑA en el mapa (AbilityData.forma_mitades): a 't' le caen los golpes de las mitades del cono en
# las que esta (CombatTactico.mitades_que_toca), cada uno en SU tanda (0 la izquierda, 1 la derecha). Devuelve lo
# mismo que _enemy_resolver_golpes, sumado.
func _enemy_resolver_mitades(e: Combatant, ab: AbilityData, t: Combatant, escala: float,
		permitir_contra: bool, aplicar_efectos: bool, escala_prob: float) -> Dictionary:
	var out: Dictionary = {"total": 0.0, "conecto": 0, "estados": [], "contra": "", "defendio": false,
		"rastro": [], "robado": 0.0, "mult_elem": Elementos.mult_recibido(e.elemento_ataque, t)}
	for k in _pantalla.turno_mapa.mitades_que_toca(t):
		if not t.is_alive() or not e.is_alive():
			break
		var sub := _enemy_resolver_golpes(e, ab, t, 1, escala, permitir_contra and String(out["contra"]) == "",
			aplicar_efectos, escala_prob, int(k))
		out["total"] = float(out["total"]) + float(sub["total"])
		out["conecto"] = int(out["conecto"]) + int(sub["conecto"])
		out["estados"] += sub["estados"]
		out["rastro"] += sub["rastro"]
		out["robado"] = float(out["robado"]) + float(sub["robado"])
		out["defendio"] = bool(out["defendio"]) or bool(sub["defendio"])
		if String(sub["contra"]) != "":
			out["contra"] = String(sub["contra"])
	return out


# EL APRETON del Enrosque (29/09): el turno del ciempies que tiene a alguien enroscado. El daño de un basico que
# no se esquiva (le tiene rodeado) ni se para con la guardia (no hay por donde).
func _enemy_apretar(e: Combatant, presa: Combatant, cerrar: bool = true) -> void:
	var result := StatsMath.resolve_attack(e, presa, false, -1.0, 0.0, 0.0, false)
	# APRIETA MAS (el Nudo carmesi): cuantos mas turnos lleva, mas fuerte.
	var dmg: float = result.damage * e.dummy_dmg_out_mult * _pantalla.turno_mapa.mult_apreton(e)
	presa.take_damage(dmg)
	# EL APRETON (29/09): su dibujo propio en el mapa; el sprite enroscado aprieta a la vez (CombatTactico).
	var estilo_ap: int = CombatFX.Estilo.INSECTO_APRETON if _pantalla.tactico else _pantalla.efectos._estilo_de_habilidad(null, e)
	_pantalla.efectos._fx_golpe(e, presa, dmg, result.crit, false, e.elemento_ataque,
		estilo_ap, 1.0, false, "", AbilityData.Gesto.EN_SITIO, null, 0,
		float(result.get("mult_elem", 1.0)))
	var pj_p: PersonajeData = Game.estados_mapa.pj_de_combatant(presa)
	Game.desgaste.desgastar_armadura(pj_p)
	Game.contadores.contar_dano_recibido(dmg, pj_p)
	_pantalla._set_log("🐛 %s aprieta a %s y le inflige %s de daño." % [_pantalla._etq(e), presa.nombre, _pantalla._n(dmg)])
	_pantalla._update_hp()
	if not presa.is_alive():
		_pantalla.altas._caer_aliado(presa)
		if _pantalla.altas.derrota():
			_pantalla._end(false)
			return
	if cerrar:
		_pantalla._pausa_lectura()


# EL TURNO DEL QUE ENROSCA (05/11): aprieta a todas sus presas (el Nudo puede tener dos) y, si le queda una cabeza
# libre y despierta, esa muerde a otro que tenga a tiro. El ciempies normal solo aprieta, como siempre.
func _enemy_apretar_turno(e: Combatant) -> void:
	_pantalla.turno_mapa.contar_apreton(e)
	for presa in _pantalla.turno_mapa.presas_de(e):
		_enemy_apretar(e, presa, false)
		if _pantalla._state == _pantalla.State.FINISHED:
			return
	_morder_con_la_libre(e)
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	_pantalla._pausa_lectura()


# LA CABEZA QUE NO ENROSCA (el Bicefalo): su mordisco a otro. A nadie a tiro, nada: no anda, esta atado a la presa.
func _morder_con_la_libre(e: Combatant) -> void:
	if e.cabeza_libre_mult <= 0.0 or bool(e.cabezas_este_turno[1]) or _pantalla.turno_mapa.presas_de(e).size() != 1:
		return
	var obj: Combatant = _pantalla.turno_mapa.a_tiro_de_la_libre(e)
	if obj == null:
		return
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(obj, false)) or obj.en_guardia) \
		and _pantalla.turno_mapa.cubre_de_frente(obj, e)
	var result := StatsMath.resolve_attack(e, obj, defendiendo)
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, e)
	if result.evaded:
		_pantalla.efectos._fx_golpe(e, obj, 0.0, false, true, e.elemento_ataque, estilo, 1.0, false, "", AbilityData.Gesto.EN_SITIO)
		_pantalla._set_log("%s esquiva la otra cabeza de %s. 💨" % [obj.nombre, _pantalla._etq(e)])
		return
	var dmg: float = result.damage * e.cabeza_libre_mult * e.dummy_dmg_out_mult
	obj.take_damage(dmg)
	_pantalla.efectos._fx_golpe(e, obj, dmg, result.crit, false, e.elemento_ataque, estilo, 1.0, false, "",
		AbilityData.Gesto.EN_SITIO, null, 0, float(result.get("mult_elem", 1.0)))
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(obj)
	Game.desgaste.desgastar_armadura(pj)
	Game.contadores.contar_dano_recibido(dmg, pj)
	_pantalla._set_log("🐛 La otra cabeza de %s muerde a %s y le inflige %s de daño." % [_pantalla._etq(e), obj.nombre, _pantalla._n(dmg)])
	_pantalla._update_hp()
	if not obj.is_alive():
		_pantalla.altas._caer_aliado(obj)
		if _pantalla.altas.derrota():
			_pantalla._end(false)


# Tira los estados (StatusApplication) de una habilidad del enemigo 'e'. Respeta 'en_objetivo':
#   true  = al JUGADOR (debuff/DoT; tu resistencia a estados baja la probabilidad).
#   false = A SI MISMO (buff, p.ej. Fortaleza del slime de fuego): siempre prende.
# "A si mismo" es el ENEMIGO QUE LANZA, de ahi que 'e' venga por parametro: con varios bichos,
# leer un campo global haria que un slime se buffease a otro slime.
# N stacks por tirada (a.stacks). Devuelve los nombres aplicados para el log.
# filtro: "todos" = self + a-objetivo; "objetivo" = solo los que van a QUIEN encaja (debuff/DoT, se
# aplican por objetivo del area); "self" = solo los buffs propios (en_objetivo=false), UNA vez por uso.
# Los estados de una habilidad del bicho, en frases (06/11, pase de textos): lo que le pone a los tuyos -> "Causa X";
# lo suyo (las entradas con "(a sí mismo)") -> "<el bicho> recibe Y".
func _estados_txt(e: Combatant, lista: Array) -> String:
	var a_otros: Array = []
	var propios: Array = []
	for s in lista:
		var t: String = String(s)
		if t.ends_with(" (a sí mismo)"):
			propios.append(t.trim_suffix(" (a sí mismo)"))
		elif t.begins_with("¶"):
			a_otros.append("%s %s" % [_pantalla._etq(e), t.substr(1)])
		else:
			a_otros.append("·" + t)
	if not propios.is_empty():
		a_otros.append("%s recibe %s" % [_pantalla._etq(e), ", ".join(propios)])
	return _pantalla._frase_estados(a_otros)


func _enemy_tirar_efectos(e: Combatant, ab: AbilityData, victima: Combatant, escala_mag: float = 1.0,
		filtro: String = "todos", escala_prob: float = 1.0) -> Array:
	var out: Array = []
	for a in ab.efectos:
		if a.estado < 0:
			continue
		# (20/11) los de UNA FASE DE LA LUNA (la Caida del Cazador lunar), solo si la lanza en esa fase
		if int(a.solo_fase_luna) >= 0 and e.fase_luna != int(a.solo_fase_luna):
			continue
		var al_jugador: bool = a.en_objetivo
		if filtro == "objetivo" and not al_jugador:
			continue   # los buffs propios no se reparten por objetivo (se aplican una vez aparte)
		if filtro == "self" and al_jugador:
			continue   # aqui solo van los buffs a si mismo
		# A QUIEN cae. Los buffs propios pueden ir a TODO SU BANDO (a_todo_el_grupo), igual que en la
		# rama del jugador: hoy ningun bicho lo usa, pero las dos ramas tienen que contestar lo mismo
		# — desincronizarlas es exactamente lo que dejo ocho habilidades del jugador sin funcionar.
		var destinos_e: Array = []
		if al_jugador:
			destinos_e.append(victima)
		elif bool(a.a_todo_el_grupo):
			for otro in _pantalla._vivos():
				destinos_e.append(otro)
		else:
			destinos_e.append(e)
		var objetivo: Combatant = destinos_e[0]
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		if objetivo.es_inmune(a.estado):   # incluye la inmunidad derivada de su AFINIDAD elemental
			# Si lo que te ha librado es el MANTO, se le cobra una carga (no te queman, no te mojan,
			# no te electrizan). Las otras vias de es_inmune no son suyas y no le gastan nada.
			if al_jugador and objetivo.inmune_por_afinidad(a.estado):
				objetivo.gastar_imbue_defensiva()
			if al_jugador:
				_pantalla.aviso_inmune(objetivo, e)
			continue   # apply_status ya lo avisaria, pero asi no ensucia el log de aplicados
		# Solo los estados que te LANZAN a ti se resisten; los buffs propios siempre prenden.
		# escala_prob < 1.0 en los SECUNDARIOS del area cuando la habilidad lo pide (el lento pilla
		# menos a los lados). No toca a los buffs propios (siempre prenden).
		var p: float = a.prob
		var p_pelada: float = p   # la misma probabilidad SIN el descuento del manto
		if al_jugador:
			# Por la puerta comun, igual que las vias del jugador: la eficacia DEL BICHO contra tu
			# resistencia. Su afinidad, tu stun_resist y el Rayo entran ya dentro.
			p = StatusEffects.prob_final(a.prob * escala_prob, e, victima, a.estado)
			p_pelada = StatusEffects.prob_final(a.prob * escala_prob, e, victima, a.estado, false)
		var tirada: float = randf()
		if al_jugador:
			victima.anotar_intento_estado(e, a.estado, tirada < p)   # entrena Voluntad, entre o no
		if tirada >= p:
			# ¿Te ha salvado el manto? Solo si esta tirada HABRIA entrado sin su descuento.
			if al_jugador and tirada < p_pelada:
				victima.gastar_imbue_defensiva()
			continue
		# escala_mag < 1.0 en los SECUNDARIOS del area: el fuego/veneno que salpica a los lados es
		# de la mitad (misma prob). 1.0 en el principal y en single/reparto.
		# (el fuego arde un % del golpe: su ataque por lo que pega la habilidad)
		# (10/10) del golpe REAL que le acaba de entrar a la victima, si viene de uno (ya lleva su escala: el de los lados pega
		# menos); si no (una pasiva, un charco), como siempre
		var mag_real: float = StatusEffects.magnitud_del_golpe(int(a.estado), victima if al_jugador else null,
			float(a.fraccion_golpe)) if a.magnitud < 0.0 else -1.0
		var mag: float = mag_real if mag_real >= 0.0 else StatusEffects.app_magnitude(a, e.atk(), e.motion_value,
			e.atk() * (ab.dano_mult if ab != null and ab.dano_mult > 0.0 else 1.0)) * escala_mag
		# Aplica los stacks de uno en uno (los independientes/merge suben stack por llamada).
		var solo_barra: String = ""   # (01/12) un control que solo ha llenado parte de la barra del tuyo
		for d_e in destinos_e:
			if d_e == null or not d_e.is_alive():
				continue
			for _s in maxi(1, a.stacks):
				d_e.apply_status(a.estado, a.turns, mag, 1, false, a.cap, a.mult)
			if al_jugador and d_e.ultimo_control_cargas:
				solo_barra = d_e.texto_barra(int(a.estado))
		out.append(solo_barra if solo_barra != "" else (nom if al_jugador else "%s (a sí mismo)" % nom))
	# SUS REFUERZOS (Avivado, Afilado): lo que añaden sus golpes mientras los lleve (06/10).
	if victima != null and _pantalla._aliados.has(victima) and ab != null and ab.dano_mult > 0.0:
		out.append_array(e.tirar_refuerzo(victima, e.atk() * ab.dano_mult))
	return out


# LOS CONTRAATAQUES SE VEN AL FINAL, no en mitad del golpe del bicho. El riposte se RESUELVE en el
# instante de la esquiva (tiene que ser asi: el bicho puede morirse y dejar de pegar), pero su
# DIBUJO se guarda aqui y se suelta cuando la accion enemiga ha terminado.
#
# Sin esto se encolaba en la misma tanda que el golpe que acababa de esquivar y las dos cosas caian
# juntas: no se leia "me ataca, lo esquivo, le devuelvo", se veia un unico borron. Y no basta con
# darle un numero de tanda alto -- CombatFX ordena las tandas por el ORDEN EN QUE APARECEN en la
# cola, no por su numero (ver arrancar_cola) --, hay que encolarlo de verdad mas tarde.
var _contras_pendientes: Array = []


# Suelta los dibujos guardados, cada uno en su propia tanda, DETRAS de todo lo del bicho.
func _soltar_contraataques() -> void:
	if _contras_pendientes.is_empty() or _pantalla._fx == null:
		return
	for c in _contras_pendientes:
		# Una tanda nueva por contraataque: caen uno detras de otro, no todos a la vez.
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
		_pantalla.efectos._fx_golpe(c["a"], c["v"], float(c["dmg"]), bool(c["crit"]), bool(c["evadido"]),
			int(c["elem"]), int(c["estilo"]))
	_contras_pendientes.clear()


# RIPOSTE AL BLOQUEAR (escudo pequeño). El hermano del de esquivar: aquel es de la POSTURA del
# estoque, este es del ESCUDO que llevas. Devuelve "" si no salta.
#
# TRES CONDICIONES, y ninguna es el daño:
#   - 'defendiendo': solo con la guardia ARRIBA. Es lo que lo convierte en una decision (gastas el
#     turno en Defender, o lo traes de gorra con el Golpe de escudo) y no en un peaje pasivo.
#   - probabilidad: devolver CADA golpe que paras es roto. Por eso la rodela va al 35% y no al 100%.
#   - los dos vivos. Un riposte puede matar al bicho en mitad de su propio turno.
# OJO CON EL MUÑECO: el Saco pega con dummy_dmg_out_mult = 0, asi que su golpe hace 0 de daño pero
# SE RESUELVE igual. Si esto se gateara por 'dmg > 0' no saltaria nunca contra el, y probarlo ahi
# daria un falso negativo. Se gatea por defendiendo + acierto, que es lo que de verdad pasa.
#
# NO pasa por StatusEffects.prob_final: esa es la puerta de los ESTADOS. Meter aqui la resistencia
# del bicho significaria que un jefe "resiste" que le devuelvas el golpe, y eso no quiere decir nada.
func _riposte_bloqueo(atacante: Combatant, victima: Combatant, defendiendo: bool) -> String:
	if not defendiendo or atacante == null or victima == null:
		return ""
	if not atacante.is_alive() or not victima.is_alive():
		return ""
	var p: float = victima.escudo_contra_prob
	if p > 0.0:
		p += victima.escudo_contra_extra   # (26/11) Escudo que devuelve
	if p <= 0.0 or randf() >= p:
		return ""
	return _contraatacar(atacante, victima, victima.escudo_contra_mult, true)


# (30/11) LAS FACULTADES DEL BOTON DEFENDER QUE SALTAN AL PARAR UN GOLPE (arbol del basico del escudo): solo si defiendes
# con el boton y el golpe ha conectado. Pequeño: Parada y respuesta, Desviar, Golpe del umbo, Atar la hoja. Grande: Castigo.
# Devuelve lo que añadir al registro del golpe ("" si nada).
func al_parar(atacante: Combatant, victima: Combatant, dmg: float, defendiendo: bool) -> String:
	if not defendiendo or atacante == null or victima == null:
		return ""
	if victima.en_guardia:   # (30/11, Postura de rodela) parar tambien cuenta
		victima.guardia_tocada = true
		if victima.guardia_lee > 0.0:
			victima.crit_siguiente = maxf(victima.crit_siguiente, victima.guardia_lee)
			victima.crit_siguiente_vivo = false
	# (01/12, Aplastamiento) REBOTAR EL GOLPE: cubierto tras el, al que te pega y se lo paras, menos barra.
	var rec_txt: String = ""
	if victima.rebota_cubierto > 0.0 and atacante.is_alive() and _pantalla._gauge.has(atacante) 			and not atacante.plantado_por_muro() and not atacante.carne_plantado():
		_pantalla._gauge[atacante] = float(_pantalla._gauge[atacante]) - _pantalla.UMBRAL * victima.rebota_cubierto
		rec_txt += "  El golpe rebota en la maza: %s se retrasa." % _pantalla._etq(atacante)
	# (30/11, Golpe de escudo) GUARDIA QUE RECUPERA: en la guardia que te deja, energia por cada golpe parado.
	if victima.guardia_recupera > 0.0 and victima.guardia_recupera_quedan > 0 and victima.is_alive():
		victima.guardia_recupera_quedan -= 1
		victima.regen_energy(victima.guardia_recupera * victima.max_energy)
		rec_txt += "  Recupera aliento tras el escudo."
	if not victima.defiende_boton or victima.fac_escudo.is_empty():
		return rec_txt
	if not atacante.is_alive() or not victima.is_alive() or not _pantalla._enemies.has(atacante):
		return ""
	var txt: String = ""
	# PARADA Y RESPUESTA: tu siguiente ataque, +v por golpe parado (hasta 'cargas' veces).
	var pr: float = victima.fac_e("parada_respuesta")
	if pr > 0.0:
		var tope: float = pr * victima.fac_e_param("parada_respuesta", "cargas")
		victima.extra_siguiente = minf(victima.extra_siguiente + pr, maxf(tope, victima.extra_siguiente))
		txt += "  Parada: su siguiente ataque, +%d %%." % roundi(victima.extra_siguiente * 100.0)
	# DESVIAR: un % de lo que traia el golpe (antes de tu bloqueo) a otro enemigo pegado.
	var dv: float = victima.fac_e("desviar")
	if dv > 0.0:
		var otro: Combatant = null
		for en in _pantalla._vivos():
			if en != atacante and (_pantalla.turno_mapa.llega(victima, en) if _pantalla.tactico else true):
				otro = en
				break
		if otro != null:
			var d: float = dv * dmg / maxf(0.1, 1.0 - victima.defend_block)
			otro.take_damage(d)
			_pantalla._apuntar_dano(otro, d, victima)
			txt += "  Lo desvía hacia %s (%s)." % [_pantalla._etq(otro), _pantalla._n(d)]
			if not otro.is_alive():
				_pantalla._morir_enemigo(otro)
	# GOLPE DEL UMBO: retrasa al que te ha pegado.
	var gu: float = victima.fac_e("golpe_umbo")
	if gu > 0.0 and randf() < StatusEffects.prob_final(gu, victima, atacante, StatusEffects.Id.ATURDIDO):
		if _pantalla._gauge.has(atacante):
			_pantalla._gauge[atacante] -= _pantalla.UMBRAL * victima.fac_e_param("golpe_umbo", "retraso")
		txt += "  El umbo le retrasa."
	# ATAR LA HOJA: Hoja trabada (-20 % de ataque 1 turno).
	var ah: float = victima.fac_e("atar_hoja")
	if ah > 0.0 and randf() < StatusEffects.prob_final(ah, victima, atacante, StatusEffects.Id.HOJA_TRABADA):
		atacante.apply_status(StatusEffects.Id.HOJA_TRABADA, 1)
		txt += "  Le traba la hoja."
	# CASTIGO (grande): se come un % de tu defensa, una vez por enemigo y turno tuyo.
	var ca: float = victima.fac_e("castigo")
	if ca > 0.0 and not victima.fac_castigados.has(atacante.get_instance_id()):
		victima.fac_castigados[atacante.get_instance_id()] = true
		var dc: float = StatsMath.damage(ca * (victima.def_value() + victima.defend_defense), atacante.def_value())
		atacante.take_damage(dc)
		_pantalla._apuntar_dano(atacante, dc, victima)
		txt += "  Castigo: %s se come %s." % [_pantalla._etq(atacante), _pantalla._n(dc)]
	return rec_txt + txt


# EN GUARDIA SOLO DEVUELVE LO QUE LLEGA: en el mapa, el que esquiva tiene que tener al atacante a su
# alcance. Lo que te tiran desde lejos lo esquivas y ya (24/09, lo pidio el). En la fila, siempre.
func _devuelve_en_guardia(quien: Combatant, atacante: Combatant) -> bool:
	if not _pantalla.tactico:
		return true
	if _pantalla.turno_mapa.llega(quien, atacante):
		return true
	# (25/11) SALIR AL PASO (En guardia): si con un paso corto le alcanzas, lo das y se la devuelves.
	if quien.guardia_paso > 0.0 and _pantalla.turno_mapa.hueco_entre(quien, atacante) \
			<= _pantalla.turno_mapa.alcance_de(quien) + quien.guardia_paso:
		_pantalla.turno_mapa.pedir_juntar(quien, atacante, quien.guardia_paso)
		return true
	return false


# (25/11) CADA GOLPE ESQUIVADO EN GUARDIA (los del arbol de En guardia): RESPIRO (energia) y PACIENCIA (Al acecho).
func al_esquivar_en_guardia(quien: Combatant, atacante: Combatant = null) -> void:
	if quien == null or not quien.is_alive():
		return
	# (30/11, Postura de rodela) BAILAR, FUERA DE ALCANCE, LEER EL GOLPE; y la postura ya no es "barata"
	quien.guardia_tocada = true
	if quien.guardia_baila > 0.0 and _pantalla._gauge.has(quien):
		_pantalla._gauge[quien] = float(_pantalla._gauge[quien]) + _pantalla.UMBRAL * quien.guardia_baila
	if quien.guardia_aparta > 0.0 and atacante != null and _pantalla.tactico and not _pantalla._espejo:
		_pantalla.turno_mapa.pedir_retirada(quien, atacante, quien.guardia_aparta)
	if quien.guardia_lee > 0.0:
		quien.crit_siguiente = maxf(quien.crit_siguiente, quien.guardia_lee)
		quien.crit_siguiente_vivo = false
	if quien.guardia_respiro > 0.0:
		quien.regen_energy(quien.guardia_respiro * quien.max_energy)
	if quien.guardia_paciencia:
		quien.apply_status(StatusEffects.Id.AL_ACECHO, -1)


# CONTRAATAQUE: devuelves el golpe con el arma principal. Aplica el daño al enemigo y devuelve el
# texto para el log.
# 'atacante' es QUIEN TE HA GOLPEADO, y no tu objetivo seleccionado: el riposte responde al
# que se te ha echado encima. Si pegase a tu objetivo, con varios enemigos estarias hiriendo
# a uno que no te ha tocado, y a la vez dejando ileso al que si.
# 'quien' es EL QUE HA PARADO O ESQUIVADO, no necesariamente el que tiene el turno: el enemigo pega
# a cualquiera de los tuyos y el riposte es de quien encaja el golpe.
#
# HAY DOS RIPOSTES Y ESTA FUNCION SIRVE A LOS DOS. Son cosas distintas y conviven:
#   - AL ESQUIVAR: la postura del estoque (en_guardia, KAN-57). Es el original.
#   - AL BLOQUEAR: el escudo PEQUEÑO, por probabilidad (ver _riposte_bloqueo).
# Un mismo golpe nunca dispara los dos: result.evaded bifurca antes.
# 'mult' < 0 = usa el de la postura (comportamiento historico del estoque, cero regresion).
# 'al_bloquear' solo elige la frase del log: es la unica pista de cual de los dos ha saltado.
func _contraatacar(atacante: Combatant, quien: Combatant, mult: float = -1.0,
		al_bloquear: bool = false) -> String:
	quien.set_active_hand(0)   # se devuelve con la mano PRINCIPAL (el estoque, la espada...)
	# EL GESTO DEL ARMA que contraataca. Se lee DESPUES de fijar la mano principal, que es la que
	# devuelve el golpe. Sin esto, el riposte caia en el MELEE de siempre, o sea que no dibujaba
	# NADA: el bicho fallaba, se comia un contraataque y en pantalla no pasaba nada.
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, quien)
	# EN LA POSTURA DE RODELA lo que devuelves es un ESCUDAZO (25/09): se ve como tal y pega con tu Defensa.
	var con_escudo: bool = quien.en_guardia and quien.guardia_contra_escudo
	if con_escudo:
		estilo = CombatFX.Estilo.ESCUDAZO
	# (25/11) RIPOSTE PERFECTO: la contra de la guardia siempre critea.
	var result := StatsMath.resolve_attack(quien, atacante, false, quien.atk_escudo() if con_escudo else -1.0,
		5.0 if (quien.en_guardia and quien.guardia_contra_critico and not al_bloquear) else 0.0)
	_pantalla._aplicar_pasivas(result, quien, atacante)
	_pantalla._debug_ataque(quien, atacante, result, false)
	# COMO EMPIEZA LA FRASE. Se arma aqui y no en cada return porque las dos ramas (el riposte que
	# conecta y el que le esquivan) cuentan lo mismo: como paraste el golpe.
	var abrir: String = "%s para el golpe y responde" % quien.nombre if al_bloquear \
		else "%s esquiva y contraataca" % quien.nombre
	if result.evaded:
		_contras_pendientes.append({"a": quien, "v": atacante, "dmg": 0.0, "crit": false,
			"evadido": true, "elem": Elementos.Elemento.NINGUNO, "estilo": estilo})
		return "%s, pero %s lo esquiva. 💨" % [abrir, atacante.nombre]
	# El multiplicador manda desde fuera cuando el riposte es del ESCUDO; si no viene, el de la
	# postura. Nunca se suman los dos: un golpe lo devuelves de UNA manera.
	var dmg: float = result.damage * (mult if mult >= 0.0 else quien.guardia_contra_mult)
	atacante.take_damage(dmg)
	# (30/11, Postura de rodela) CONTRA QUE ATURDE y DESEQUILIBRAR (la contra de la postura, esquives o pares)
	var extra_pos: String = ""
	if quien.en_guardia and atacante.is_alive():
		if quien.guardia_contra_aturde > 0.0 and randf() < StatusEffects.prob_final(quien.guardia_contra_aturde, quien, atacante,
				StatusEffects.Id.ATURDIDO):
			atacante.apply_status(StatusEffects.Id.ATURDIDO)
			extra_pos += (" Se marea (%s)." % atacante.texto_barra(StatusEffects.Id.ATURDIDO)) if atacante.ultimo_control_cargas 				else " Queda Aturdido."
		if quien.guardia_contra_retrasa > 0.0 and _pantalla._gauge.has(atacante):
			_pantalla._gauge[atacante] = float(_pantalla._gauge[atacante]) - _pantalla.UMBRAL * quien.guardia_contra_retrasa
			extra_pos += " Pierde el paso."
	# Golpe INVERTIDO: aqui el que embiste es el tuyo y el que tiembla es el bicho, en mitad de la
	# accion del bicho. Sale solo porque se pasan los dos combatientes y la direccion la calcula
	# CombatFX de los centros reales de las dos tarjetas.
	_contras_pendientes.append({"a": quien, "v": atacante, "dmg": dmg, "crit": result.crit,
		"evadido": false, "estilo": estilo,
		"elem": quien.imbue_elemento if float(result.get("dmg_imbue", 0.0)) > 0.0 \
			else Elementos.Elemento.NINGUNO})
	_pantalla._pasiva_al_golpearle(atacante, quien, dmg)
	# (09/11) SI CONTESTA UN ENEMIGO (tu personaje florecido en guardia), sin lo que es de los tuyos: ni el contador de
	# Cazador, ni el mana del que tiene el turno, ni la excelia (no entrena a tu personaje mientras te pega).
	if not _pantalla._enemies.has(quien):
		_pantalla._apuntar_dano(atacante, dmg, quien)   # contador oculto de Cazador
		_pantalla._dps_add("Contraataque", dmg)
		_pantalla.boca_simas_golpe(quien, dmg)
		_pantalla._ganar_mana_golpe()   # el riposte es un golpe de arma que conecta: repone maná como los demas
		# Excelia: el contraataque golpea, entrena como un ataque normal (Fuerza, o Destreza si es de distancia).
		var pj_contra: PersonajeData = Game.estados_mapa.pj_de_combatant(quien)
		Game.excelia.ganar_golpe(_pantalla._reto(atacante, pj_contra) * quien.motion_value, pj_contra, quien)
	var extra := "un crítico 💥 " if result.crit else ""
	# EL ARMA SALE DEL COMBATIENTE, no escrita a mano. Decia "el estoque" siempre, y desde que el
	# escudo pequeño tambien ripostea eso mentia con cualquier otra arma. set_active_hand(0) de
	# arriba ya ha fijado la principal, asi que current_hand_name() es exactamente con lo que pega.
	var arma: String = "el escudo" if con_escudo else quien.current_hand_name()
	if arma == "":
		arma = "lo que tiene a mano"
	return "%s con %s: %s%s de daño! %s%s" % [abrir, arma, extra, _pantalla._n(dmg),
		"🛡️⚔" if al_bloquear else "🤺", extra_pos]


# ------------------------------------------------------------
#  LAS RUNAS AL ENCAJAR UN GOLPE (08/10/2026, fase 5). La rama del enemigo es la que pega a los tuyos, asi que los
#  efectos de los sets de ARMADURA viven aqui.
# ------------------------------------------------------------
# SET CORONA: lo que le entra a 't' si tiene pegado a un aliado con la Corona puesta (-10 %). Solo en el mapa: "pegado"
# es estar cuerpo a cuerpo.
# MUSGO VIEJO (31/10, el set del jabali): los golpes de AREA de los enemigos (circulos y conos en el mapa, areas en la
# fila) le hacen a 't' su parte menos, salvo si esta QUEMADO.
func _runa_musgo_mult(t: Combatant, ab: AbilityData) -> float:
	if t == null or ab == null or t.runa_musgo_reduce <= 0.0 or t.has_status(StatusEffects.Id.QUEMADURA):
		return 1.0
	if not (ab.es_area() or int(ab.forma) == CombatFormas.Tipo.CIRCULO or int(ab.forma) == CombatFormas.Tipo.CONO):
		return 1.0
	return 1.0 - t.runa_musgo_reduce


func _runa_corona_mult(t: Combatant) -> float:
	if not _pantalla.tactico or t == null:
		return 1.0
	for a in _pantalla._aliados_vivos():
		if a != t and a.runa_corona_aliados > 0.0 \
				and _pantalla.turno_mapa.hueco_entre(a, t) <= _pantalla.HUECO_CUERPO_A_CUERPO:
			return 1.0 - a.runa_corona_aliados
	return 1.0


# Tras encajar: Pegajoso al que te pega de cerca (Masa gelatinosa), el escudo de agua roto moja a quien lo rompio
# (Marea) y, si 't' se queda tiritando, el de la Corona se los lleva (una vez por pelea). 'basico' = su golpe a secas.
# (30/11) LA ESCOLTA, del lado del escoltado (su arbol): RECIBIR POR EL (parte del golpe a quien le escolta, con su guardia
# si la tiene), GUARDIA COMPARTIDA (si el escolta defiende, media capa suya), LO QUE ENCAJO ME ANIMA y CUERPO A TIERRA (bajo
# el 30 %, el golpe entero al escolta, una vez). Devuelve lo que le entra al escoltado.
func _escolta_reparte(e: Combatant, t: Combatant, dmg: float) -> float:
	if t == null or dmg <= 0.0 or not _pantalla._aliados.has(t):
		return dmg
	for esc in _pantalla._aliados_vivos():
		if esc == t or esc.escoltando_a != t:
			continue
		var ge = esc.get_status(StatusEffects.Id.ESCOLTA)
		if ge == null:
			continue
		var defiende: bool = bool(_pantalla._defendiendo.get(esc, false))
		if bool(ge.extra("esc_guardia", false)) and defiende:
			dmg *= 1.0 - esc.capa_escudo_nodo() * 0.5
		var parte: float = 0.0
		if bool(ge.extra("esc_tierra", false)) and not bool(ge.extra("esc_tierra_hecho", false)) \
				and t.current_hp / maxf(1.0, t.max_hp) < AbilityData.ESC_TIERRA_VIDA:
			ge.extras["esc_tierra_hecho"] = true
			parte = dmg
			_pantalla._log_extra("🛡 %s se tira delante de %s." % [esc.nombre, t.nombre])
		elif float(ge.extra("esc_recibe")) > 0.0:
			parte = dmg * float(ge.extra("esc_recibe"))
		if parte <= 0.0:
			continue
		dmg -= parte
		var le_entra: float = parte * ((1.0 - esc.defend_block) if defiende else 1.0)
		esc.take_damage(le_entra)
		if float(ge.extra("esc_anima")) > 0.0:
			esc.regen_energy(float(ge.extra("esc_anima")) * esc.max_energy)
		if not esc.is_alive():
			_pantalla.altas._caer_aliado(esc)
	return dmg


# (30/11) EL MURO, del que cubre (su arbol): la CORAZA ALZADA (cada golpe una carga, un % menos; PINCHOS al que la gasta) y
# EL MURO NO CAE (mientras cubre, el golpe que le tumbaria le deja a 1, una vez). Devuelve lo que le entra.
func _muro_encaja(e: Combatant, t: Combatant, dmg: float) -> float:
	if t == null or dmg <= 0.0:
		return dmg
	var cor = t.get_status(StatusEffects.Id.CORAZA_ALZADA)
	if cor != null and cor.usos > 0:
		dmg *= 1.0 - float(cor.extra("muro_v"))
		var pinchos: float = float(cor.extra("muro_pinchos"))
		if cor.gastar_uso():
			t.quitar_estado(StatusEffects.Id.CORAZA_ALZADA)
		if pinchos > 0.0 and e != null and e.is_alive() and _pantalla._enemies.has(e):
			var dp: float = StatsMath.damage(pinchos * (t.def_value() + t.defend_defense), e.def_value())
			e.take_damage(dp)
			_pantalla._apuntar_dano(e, dp, t)
			_pantalla._log_extra("🧱 %s se pincha con la coraza (%s)." % [_pantalla._etq(e), _pantalla._n(dp)])
	if t.muro_no_cae and not t.muro_no_cae_usado and t.proteger_turnos > 0 and dmg >= t.current_hp:
		t.muro_no_cae_usado = true
		dmg = maxf(0.0, t.current_hp - 1.0)
		_pantalla._log_extra("🧱 %s no cae: el muro sigue en pie." % t.nombre)
	return dmg


# (30/11) LA PROVOCACION, al pegarle a quien provoca (su arbol): CASTIGO, ESPINAS, IRA EN EL ESCUDO y SIN ESCAPATORIA (este,
# solo al que le ataca provocado o retado por el).
func _prov_al_encajar(e: Combatant, t: Combatant) -> void:
	if e == null or t == null or t.provocar_turnos <= 0 or not t.is_alive() or not _pantalla._enemies.has(e):
		return
	if t.prov_ira > 0.0:
		t.extra_siguiente = minf(t.extra_siguiente + t.prov_ira, maxf(AbilityData.PROV_IRA_TOPE, t.extra_siguiente))
	if not e.is_alive():
		return
	if t.prov_castigo > 0.0 and not t.prov_castigados.has(e.get_instance_id()):
		t.prov_castigados[e.get_instance_id()] = true
		var dc: float = StatsMath.damage(t.prov_castigo * (t.def_value() + t.defend_defense), e.def_value())
		e.take_damage(dc)
		_pantalla._apuntar_dano(e, dc, t)
		_pantalla._log_extra("🛡 Castigo: %s se come %s." % [_pantalla._etq(e), _pantalla._n(dc)])
	if t.prov_espinas > 0.0 and e.is_alive() \
			and randf() < StatusEffects.prob_final(t.prov_espinas, t, e, StatusEffects.Id.DEBIL):
		e.apply_status(StatusEffects.Id.DEBIL, 2)
	var provocado: bool = t.provocados.is_empty() or e in t.provocados
	if t.prov_escapa > 0.0 and provocado and _pantalla._gauge.has(e):
		_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * t.prov_escapa


# (30/11) LA GUARDIA DE CARNE al encajar un golpe (su arbol, dentro del estado): Carne que cierra, Devolver, Sangre por
# sangre; y cuenta los golpes (Furia contenida).
func _carne_al_encajar(e: Combatant, t: Combatant, dmg: float) -> void:
	if e == null or t == null or not t.is_alive():
		return
	var g = t.get_status(StatusEffects.Id.GUARDIA_CARNE)
	if g == null:
		return
	var n: int = int(g.extra("carne_golpes")) + 1
	g.extras["carne_golpes"] = n
	var cierra: float = float(g.extra("carne_cierra"))
	var clave: String = "carne_vio_%d_%d" % [e.get_instance_id(), e.turnos_propios]
	if cierra > 0.0 and not g.extras.has(clave):
		g.extras[clave] = true
		t.heal(cierra * t.max_hp)
	var sangre: float = float(g.extra("carne_sangre"))
	if sangre > 0.0:
		g.extras["m_atk_mult"] = 1.0 + sangre * float(mini(n, AbilityData.CARNE_SANGRE_TOPE))
		t._invalidar_hab()
	var dev: float = float(g.extra("carne_devuelve"))
	if dev > 0.0 and dmg > 0.0 and e.is_alive() and _pantalla._enemies.has(e):
		var d: float = dmg * dev
		e.take_damage(d)
		_pantalla._apuntar_dano(e, d, t)
		_pantalla._log_extra("🫀 %s le devuelve %s a %s." % [t.nombre, _pantalla._n(d), _pantalla._etq(e)])


# (01/12, la maza) EL MURO DE ALIADOS al encajar un golpe uno de los tuyos (su arbol, dentro del Baluarte): el CASTIGO (quien
# pega a un protegido, no a quien levanto el Muro salvo Castigo para todos, se come un mazazo del % de su ataque, una vez
# por enemigo y turno suyo; con Mareo y retraso si toca) y CERRAR LA BRECHA (bajo el 30 % de vida, una cura, una vez).
func _muro_al_encajar(e: Combatant, t: Combatant) -> void:
	if e == null or t == null:
		return
	var b = t.get_status(StatusEffects.Id.BALUARTE)
	if b == null:
		return
	var yo: Combatant = b.autor
	var pct: float = float(b.extra("muro_castigo", 0.0))
	if pct > 0.0 and yo != null and yo.is_alive() and e.is_alive() and _pantalla._enemies.has(e) 			and (t != yo or bool(b.extra("muro_castigo_todos", false))):
		var clave: String = "castigo_%d_%d" % [e.get_instance_id(), e.turnos_propios]
		if not b.extras.has(clave):
			b.extras[clave] = true
			var dc: float = StatsMath.damage(pct * yo.atk(), e.def_value())
			e.take_damage(dc)
			_pantalla._apuntar_dano(e, dc, yo)
			var txt: String = "🛡 Castigo del muro: %s se come %s." % [_pantalla._etq(e), _pantalla._n(dc)]
			if int(b.extra("muro_castigo_mareo", 0)) > 0 and e.is_alive():
				var m: String = _pantalla.habilidades._marear(e, int(b.extra("muro_castigo_mareo", 0)))
				if m != "":
					txt += " " + m + "."
			if float(b.extra("muro_ojo", 0.0)) > 0.0 and e.is_alive() and _pantalla._gauge.has(e) 					and not e.plantado_por_muro() and not e.carne_plantado():
				_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * float(b.extra("muro_ojo", 0.0))
				txt += " Ojo por ojo: se retrasa."
			_pantalla._log_extra(txt)
	var brecha: float = float(b.extra("muro_brecha", 0.0))
	if brecha > 0.0 and t.is_alive() and t.current_hp < t.max_hp * AbilityData.MURO_BRECHA_UMBRAL 			and not bool(b.extra("brecha_usada", false)):
		b.extras["brecha_usada"] = true
		t.heal(brecha * t.max_hp)
		_pantalla._log_extra("🧱 El muro cierra la brecha: %s se cura." % t.nombre)


func _runas_al_encajar(e: Combatant, t: Combatant, basico: bool) -> void:
	if e == null or t == null:
		return
	var de_cerca: bool = _pantalla.turno_mapa.hueco_entre(e, t) <= _pantalla.HUECO_CUERPO_A_CUERPO \
		if _pantalla.tactico else basico
	if t.runa_pegajoso > 0.0 and de_cerca and e.is_alive():
		var p: float = StatusEffects.prob_final(t.runa_pegajoso, t, e, StatusEffects.Id.PEGAJOSO)
		if randf() < p:
			e.apply_status(StatusEffects.Id.PEGAJOSO)
			_pantalla._log_extra("🟢 %s se queda pegado a la masa de %s." % [_pantalla._etq(e), t.nombre])
	if t.runa_agua_rota:
		t.runa_agua_rota = false
		if e.is_alive():
			e.apply_status(StatusEffects.Id.MOJADO)
		_pantalla._log_extra("💧 Revienta el escudo de agua de %s y empapa a %s." % [t.nombre, _pantalla._etq(e)])
	if not t.is_alive() or float(t.current_hp) >= float(t.max_hp) * 0.999:
		return
	for a in _pantalla._aliados_vivos():
		if a == t or a.runa_corona_turnos <= 0 or a.runa_corona_usada:
			continue
		if float(t.current_hp) < float(t.max_hp) * a.runa_corona_umbral:
			a.runa_corona_usada = true
			a.provocar_turnos = maxi(a.provocar_turnos, a.runa_corona_turnos)
			a.provocados = _pantalla._vivos() if _pantalla.tactico else []
			_pantalla.objetivos.provocar_amenaza(a, a.provocados)
			_pantalla._log_extra("👑 %s alza la corona y se lleva las miradas de los enemigos." % a.nombre)
			return
