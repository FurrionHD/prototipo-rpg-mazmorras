# ============================================================
#  combat_enemigos.gd  (tema de la pantalla de combate: combat.enemigos)
#  EL TURNO DE LOS ENEMIGOS: a quien atacan, sus habilidades (cargas, invocaciones, golpes y estados),
#  los adornos de efecto y los CONTRAATAQUES de los tuyos (riposte, bloqueo, escolta). Lo demas, a _pantalla.
# ============================================================
extends RefCounted

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const _Mantos = preload("res://scripts/ui/magia/nodos_mantos.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/enemigos/. LO NUEVO VA EN SU TEMA, no aqui.
const _TFlorecidos = preload("res://scripts/ui/enemigos/florecidos.gd")
var florecidos: _TFlorecidos   # florecidos
const _TAdornos = preload("res://scripts/ui/enemigos/adornos.gd")
var adornos: _TAdornos   # regenerar y adornos
const _TCriasCostras = preload("res://scripts/ui/enemigos/crias_costras.gd")
var crias_costras: _TCriasCostras   # crias y costras
const _TRarezas = preload("res://scripts/ui/enemigos/rarezas.gd")
var rarezas: _TRarezas   # rarezas de bicho
const _TInvocar = preload("res://scripts/ui/enemigos/invocar.gd")
var invocar: _TInvocar   # recular, decretos e invocaciones y empezar retrasos y cargas
const _TGolpesExtra = preload("res://scripts/ui/enemigos/golpes_extra.gd")
var golpes_extra: _TGolpesExtra   # golpes de mas
const _TDefensaJugador = preload("res://scripts/ui/enemigos/defensa_jugador.gd")
var defensa_jugador: _TDefensaJugador   # lo que pasa al encajar
# <<< FIN DE LOS TEMAS >>>


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	defensa_jugador = _TDefensaJugador.new(pantalla)
	golpes_extra = _TGolpesExtra.new(pantalla)
	invocar = _TInvocar.new(pantalla)
	rarezas = _TRarezas.new(pantalla)
	crias_costras = _TCriasCostras.new(pantalla)
	adornos = _TAdornos.new(pantalla)
	florecidos = _TFlorecidos.new(pantalla)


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
	if _pantalla._aliados_vivos().is_empty():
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
	_pantalla.pasivas_golpe._camada_hecha = false   # la camada salta una vez por accion del rey
	_pantalla.final_pelea._pasiva_hecha.clear()   # sus pasivas de al recibir golpe: una tirada por accion


# Turno de UN enemigo. 'e' es el que ACTUA (no "el enemigo" a secas): con varios en la
# pelea, cada uno gasta su barra, tiene sus cooldowns y carga lo suyo por separado.
func _enemy_turn(e: Combatant) -> void:
	# LA HABILIDAD QUE ESPERABA (CombatPantalla.RETRASO_HABILIDAD): sale ahora, sin turno nuevo (ni estados ni
	# cooldowns). Aturdido no: va por el turno de siempre, que se la interrumpe.
	if e.retrasando and e.charging != null and not e.aturdido():
		_pantalla.registro.abrir(e)
		_abrir_turno_enemigo()
		invocar._llega_retrasada(e)
		return
	if _pantalla._dps_on:
		_pantalla.salidas._turnos_enemigo += 1
	_abrir_turno_enemigo()
	if e.has_meta(&"sin_esquiva"):
		e.remove_meta(&"sin_esquiva")   # (02/12) Suelo traicionero: le llega su turno y recupera el pie
	# Sus CHARCOS (la Savia del trent) se secan un turno suyo mas (CombatTactico.charcos_turno_enemigo).
	_pantalla.turno_mapa.charcos.charcos_turno_enemigo(e)
	if not e.is_alive():   # (02/12) lo ha tumbado el Temblor que sigue (ya dado por caido en golpe_de_zona)
		if _pantalla._vivos().is_empty():
			_pantalla.final_pelea._end(true)
		else:
			_pantalla.salidas._pausa_lectura()
		return
	e.tick_cooldowns()   # habilidades del enemigo (KAN-58): baja 1 turno los cooldowns
	if _pantalla.turno_mapa.rey_hab.turno(e):   # (14/12) el Rey inmortal desmoronado: se levanta
		return
	# (09/11) TU PERSONAJE FLORECIDO: el uso de imbuicion de su ultimo ataque se cobra ahora (blandir gasta uno, acierte o
	# falle; se cobra al empezar el turno siguiente para que el ultimo uso cuente en el golpe que lo gasta).
	if e.energia_de_jugador and e.get_meta(&"gasta_imbue", false):
		e.remove_meta(&"gasta_imbue")
		florecidos._gastar_imbue_florecido(e)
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
	rarezas.costra_vuelve(e)
	crias_costras._chupar_enraizados(e)
	crias_costras._luz_que_atrae(e)
	crias_costras._tentaculos_que_cuelgan(e)
	crias_costras._soltar_cria(e)
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	_pantalla.turno_mapa.charcos.nube_infecta(e)
	# Estados alterados (KAN-58): tick al inicio del turno del enemigo.
	var ev: Dictionary = e.tick_statuses()
	_pantalla.turno_jugador._log_tick(e, ev)
	_pantalla.habilidades.tiro.tras_tick(e)   # (03/12) el detonador que se acaba, De un tiron
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	_pantalla.registro.abrir(e)   # (06/11) lo de despues es de SU accion: una fila en el registro
	_pantalla.salidas._dps_add("DoT (estados)", float(ev.get("damage", 0.0)))   # sangrado/veneno/quemadura que le pusiste
	_pantalla._update_hp()
	if not e.is_alive():
		_pantalla._set_log("%s cae por el daño de sus estados. ☠" % _pantalla._etq(e))
		_pantalla.muertes._morir_enemigo(e)   # el DoT lo remata: cae EL, no acaba el combate
		if _pantalla._vivos().is_empty():
			_pantalla.final_pelea._end(true)
		else:
			_pantalla.salidas._pausa_lectura()
		return
	# EL CAPULLO no juega: es una cosa que se rompe.
	if e.capullo_madre != null:
		_pantalla.salidas._pausa_lectura()
		return
	adornos._regenerar(e)
	e.enfriar_amenaza()   # su tabla de amenaza se enfria un poco cada turno suyo
	# LAS CARGAS: la de su turno, si no le han quitado el turno. Si llena, estalla ahora y juega su turno igual.
	if not ev.stunned:
		rarezas.sumar_carga(e)
		if _pantalla._state == _pantalla.State.FINISHED:
			return
	# EL SIGILO DE VERDAD (30/10, la rata sombria): al empezar su turno, su probabilidad de fundirse con las sombras
	# (si no esta ya; aturdida, no). Lo decide quien lleva la pelea; el estado viaja a los espejos como los demas.
	if e.sigilo_prob > 0.0 and not ev.stunned and not e.en_sombras() and not _pantalla._espejo \
			and randf() < e.sigilo_prob:
		e.apply_status(StatusEffects.Id.EN_SOMBRAS)
		_pantalla._set_log("%s se funde con las sombras. 🌑" % _pantalla._etq(e))
	rarezas.fase_de_luna(e)
	rarezas.paciencia_al_empezar(e, bool(ev.stunned))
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
	if e.posada_mult != 1.0:
		_pantalla.turno_mapa.marcar_inicio_turno(e)
	if ev.stunned:
		# Aturdir a un enemigo que se estaba CARGANDO cancela su ataque (interrupcion).
		if e.charging != null:
			var interrumpida: String = e.charging.nombre
			e.charging = null
			e.charge_left = 0
			_pantalla.turno_mapa.ataque_enemigo.olvidar_carga(e)   # su huella roja se va con ella
			print("[habilidad enemigo] %s ATURDIDO: se le INTERRUMPE %s" % [e.nombre, interrumpida])
			_pantalla._set_log("A %s se le interrumpe %s: está %s. 💫" % [_pantalla._etq(e), interrumpida,
				"Paralizado" if ev.paralizado else "Aturdido"])
		else:
			_pantalla._set_log("%s pierde el turno: está %s. 💫" % [_pantalla._etq(e),
				"Paralizado" if ev.paralizado else "Aturdido"])
		_pantalla.salidas._pausa_lectura()   # ya se le resto la barra ATB en _process; pierde la accion
		return

	# A MI ESPALDA (31/10, los mutantes del rey rata): con poca vida, recula detras de sus ratas y le cede el turno a una.
	if not _pantalla._dps_on and invocar._a_mi_espalda(e):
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
			_pantalla.salidas._pausa_lectura()
			return
		var cargada: AbilityData = e.charging
		e.charging = null
		_enemy_use_ability(e, cargada)
		_pantalla.turno_mapa.rey_hab.sigue(e, cargada)   # (14/12) tras el centro de los Anillos, el de fuera
		return

	# ENROSCADO (el Enrosque del ciempies, 29/09): mientras tenga a alguien enroscado no hace otra cosa que
	# apretarle. Ni ataca a nadie mas ni se suelta solo (ver CombatTactico.empezar_enrosque).
	var enroscada: Combatant = _pantalla.turno_mapa.agarres.enrosque_de(e)
	if enroscada != null:
		golpes_extra._enemy_apretar_turno(e)
		return
	# PEGADA (el Adherirse del chupasimas, 30/09): mientras lleve a alguien pegado, cada turno suyo le chupa (su
	# habilidad que roba vida, el Drenaje, este o no en espera) sin andar ni cambiar de presa. Cuenta sus turnos.
	var pegada: Combatant = _pantalla.turno_mapa.agarres.pegada_de(e)
	if pegada != null and e.suelta_con_rayo and e.mana_bebido >= e.rayo_tope - 0.001:
		_pantalla.turno_mapa.agarres.soltar_pegada(e, "⚡ %s, llena de maná, se despega de %s." % [_pantalla._etq(e), pegada.nombre])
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
			_pantalla.salidas._pausa_lectura()
		_pantalla.turno_mapa.agarres.gastar_turno_pegada(e)
		return

	# ORDEN REAL (07/10, el Rey tirano): al empezar su turno, si le caben subditos, saca uno GRATIS y sigue con su turno.
	if not _pantalla._dps_on:
		adornos._orden_real(e)

	# INVOCACION (Rey Slime): tiene PRIORIDAD sobre todo lo demas. Si el Rey trae una habilidad de
	# invocacion lista y hay sitio para meter slimes, la lanza SIEMPRE (telegrafiada). Va antes del
	# roll normal para que "siempre que la tenga sin cd" se cumpla, y el gate evita malgastarla con
	# el sequito ya lleno.
	if not _pantalla._dps_on:
		var inv: AbilityData = invocar._invocacion_lista(e)
		if inv != null:
			if _pantalla.retrasa(inv):
				invocar._enemy_begin_retraso(e, inv)   # primero el retraso; al llegar, la carga de siempre
			else:
				invocar._enemy_begin_charge(e, inv)   # carga_turnos > 0 -> se anuncia; aturdirlo la interrumpe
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
		listas = listas.filter(func(ab): return e.has_energy(ab.coste(e.ability_manos(ab))) and florecidos._le_llega_el_mana(e, ab))
	# A QUIEN va: uno de los tuyos que siga en pie (ver _elegir_objetivo_enemigo). Se decide AQUI,
	# en el momento de pegar, y no al empezar el turno: entre medias puede haber caido alguien.
	var obj: Combatant = _pantalla.objetivos._elegir_objetivo_enemigo()
	# EN EL MAPA solo valen las que llegan desde donde esta: las de huella si pillan a alguien (aunque no
	# tenga a nadie a tiro de su basico: un escupitajo llega mas lejos), las demas si hay a quien pegar.
	var decidida: AbilityData = null
	decidida = _pantalla.turno_mapa.ia_mapa.sacar_decidida(e)
	listas = listas.filter(func(ab):
		if florecidos._es_apoyo_florecido(e, ab):
			return not florecidos._destinos_apoyo(e, ab).is_empty()
		if e.energia_de_jugador and ab.paso:
			return _pantalla.turno_mapa.ataque_enemigo.paso_llega(e, ab, obj)
		return _pantalla.turno_mapa.ataque_enemigo.sirve_en_mapa(e, ab, obj))
	# EL RAYO DE MANA (18/11, la Vidriada y la Madre): lleno lo suelta SEGURO; con rayo_min o mas, con su tirada; sin carga,
	# no (no tiene que soltar). Va por encima de la tirada de habilidad normal.
	for ab_r in listas.duplicate():
		if (ab_r as AbilityData).rayo_mana:
			if rarezas.rayo_listo(e):
				decidida = ab_r
			else:
				listas.erase(ab_r)
	if obj == null and listas.is_empty():
		# No queda nadie de los tuyos a quien pegar -- o, en el mapa, nadie A SU ALCANCE: se ha
		# acercado todo lo que le deja su radio y no llega, asi que pierde el ataque (la misma regla
		# que tu). Sale con _pausa_lectura (no con un return pelado): el enemigo YA perdio su barra en
		# _process, asi que sin devolver el estado a ADVANCING la pelea se quedaba parada.
		_no_llega(e)
		_pantalla.salidas._pausa_lectura()
		return
	# ENRAIZADO: la otra mitad de lo que le pasa al jugador (ver _accion_disponible). A el le quitamos
	# el boton de atacar; al bicho hay que quitarle el ataque basico AQUI, o el estado seria mitad
	# mecanica y mitad decorado -- y sin dar ningun error, que es como se pierden estas cosas.
	# Si tiene tecnica lista la usa (para conjurar no hacen falta los pies) y si no, pierde el turno.
	# Sin nadie a tiro del basico (obj nulo en el mapa), lo que le queda es la habilidad que si llega.
	# EN EL MAPA NO (29/09, decision del usuario): enraizado solo le clava en el sitio (CombatTactico no le deja
	# andar) y pega con lo que le llegue desde ahi, como a los tuyos.
	var atado: bool = false
	# IR A INTERRUMPIR (30/09): si su objetivo esta cargando o recitando y tiene con que cortarselo, lo usa (salvo que
	# le provoque otro: CombatObjetivos.habilidad_para_interrumpir).
	var corta: AbilityData = _pantalla.objetivos.habilidad_para_interrumpir(e, obj)
	if corta != null and listas.has(corta):
		decidida = corta
	var elegida: AbilityData = decidida if decidida != null and listas.has(decidida) else null
	# (el florecido no tira: con energia para alguna, la usa)
	if elegida == null and not listas.is_empty() and (atado or obj == null or e.energia_de_jugador or (
			_pantalla.turno_mapa.ia_mapa.sacar_tirada(e))):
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
			invocar._enemy_begin_retraso(e, elegida, obj)
		elif elegida.carga_turnos > 0:
			invocar._enemy_begin_charge(e, elegida, obj)
		else:
			_enemy_use_ability(e, elegida, obj)
		return
	if atado:
		_pantalla._set_log("🌱 %s está enraizado y no llega a atacar." % e.nombre)
		_pantalla.salidas._pausa_lectura()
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
		and _pantalla.turno_mapa.impactos.cubre_de_frente(obj, e)
	# COMO PEGA ESTE BICHO a secas. Este es EL OTRO CAMINO del golpe enemigo: sin habilidad de por
	# medio, asi que el estilo sale entero del Combatant (EnemyData.fx_basico). Hay que ponerlo en
	# las dos ramas de aqui abajo -la que falla y la que acierta- igual que hace la de habilidades.
	var estilo_bas: int = _pantalla.efectos._estilo_de_habilidad(null, e)
	# (09/11) TU PERSONAJE FLORECIDO: el basico le REPONE energia, como a ti (acierte o falle: ha dado el golpe).
	if e.energia_de_jugador:
		e.regen_energy(e.energia_regen if e.energia_regen > 0.0 else _pantalla.acciones.ATTACK_ENERGY_REGEN)
		e.set_meta(&"gasta_imbue", true)
	var m_pac: float = rarezas._paciencia_mult(e, obj)   # (20/11) la Paciencia del cazador, tambien en el basico
	var result := StatsMath.resolve_attack(e, obj, defendiendo, -1.0, 0.0, 0.0,
		not (e.orbita and obj.has_status(StatusEffects.Id.IMANTADO)))
	_pantalla.pasivas_mult._aplicar_pasivas(result, e, obj)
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
			defensa_jugador.al_esquivar_en_guardia(obj, e)
		if obj.en_guardia and defensa_jugador._devuelve_en_guardia(obj, e):
			var msg_ev := defensa_jugador._contraatacar(e, obj)
			_pantalla._update_hp()
			if not e.is_alive():
				_pantalla.muertes._morir_enemigo(e)
				_pantalla._set_log(msg_ev)
				if _pantalla._vivos().is_empty():
					_pantalla.final_pelea._end(true)
				else:
					_pantalla.salidas._pausa_lectura()
				return
			_pantalla._set_log(msg_ev)
			_pantalla.salidas._pausa_lectura()
			return
		_pantalla._set_log("%s esquiva el ataque de %s. 💨" % [obj.nombre, _pantalla._etq(e)])
		_pantalla._update_hp()
		_pantalla.salidas._pausa_lectura()
		return

	var dmg: float = result.damage * e.dummy_dmg_out_mult * m_pac   # Saco = 0 (no pega)
	if e.paciencia_turnos > 0 and obj.has_status(StatusEffects.Id.MARCA_LUNA):
		e.paciencia_marca = true   # (20/11) el basico ha acertado al marcado: +1 a la Paciencia al acabar el turno
	# El MISMO golpe sin defensa, armadura ni bloqueo (ver StatsMath 'mitig'). Se calcula AQUI y no mas
	# abajo porque lo miran dos cosas: el contador de bloqueo (justo debajo) y la excelia de Resistencia.
	var dmg_bruto: float = float(result.get("dmg_sin_mitigar", dmg / m_pac)) * m_pac
	dmg *= defensa_jugador._runa_corona_mult(obj)
	dmg = defensa_jugador._escolta_reparte(e, obj, dmg)
	dmg = defensa_jugador._muro_encaja(e, obj, dmg)
	dmg = _Mantos.antes_de_encajar(obj, dmg, e.elemento_ataque)   # (11/12) la Piel y el Escudo del elemento
	obj.take_damage(dmg)
	_Mantos.al_encajar(_pantalla, e, obj, dmg)
	defensa_jugador._runas_al_encajar(e, obj, true)
	defensa_jugador._carne_al_encajar(e, obj, dmg)
	defensa_jugador._muro_al_encajar(e, obj)
	defensa_jugador._prov_al_encajar(e, obj)
	# LO QUE PARA le sube en la tabla de este enemigo (el tanque sube aguantando).
	_pantalla.objetivos.amenaza_por_parar(obj, e, dmg_bruto - dmg)
	rarezas._pega_y_se_va(e, obj)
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
		_pantalla.salidas._dmg_taken_total += dmg
		_pantalla.salidas._dmg_taken_hits += 1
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
	msg += _pantalla.magia.textos_magia._elem_golpe_txt(result, e.elemento_ataque)
	if bool(_pantalla._defendiendo.get(obj, false)):
		msg += "  %s estaba en guardia y recibe menos. 🛡️" % obj.nombre
	# Aturdir/retrasar del enemigo (si algun dia lleva arma contundente).
	if result.aturde:
		msg += _pantalla.control_golpe._aplicar_aturdir(obj, result.crit)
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
	var fac_parar: String = defensa_jugador.al_parar(e, obj, dmg, defendiendo)
	if fac_parar != "":
		msg += fac_parar
	var contra_bloq: String = defensa_jugador._riposte_bloqueo(e, obj, defendiendo)
	# (23/11) RESPUESTA (arbol del basico del estoque): en respuesta, al encajar el golpe contraataca una vez con su basico.
	if contra_bloq == "" and obj.fac_respuesta and obj.is_alive():
		obj.fac_respuesta = false
		contra_bloq = defensa_jugador._contraatacar(e, obj, 1.0, true)
	_pantalla._set_log(msg)
	# REY DE LA CAMADA: sus ratas saltan detras de el.
	var camada: String = _pantalla.pasivas_golpe._camada_salta(e, obj)
	if camada != "":
		_pantalla._set_log(camada)
	# Como ENTRADA APARTE del log, no pegado con un \n al golpe del bicho: cada linea del log es una
	# entrada, y metiendo dos en una se cuentan como una sola para el tope y para el anti-repetido.
	if contra_bloq != "":
		_pantalla._set_log(contra_bloq)
	# (tanda 3b) TU PERSONAJE FLORECIDO entra detras (Escolta, Oportunista) del que acaba de pegar.
	if obj.is_alive():
		florecidos._seguimientos_hongo(e, obj)
	_pantalla._update_hp()
	e.advance_hand()  # (sin efecto ahora; los enemigos aun no llevan 2 armas)

	# El riposte puede haberlo MATADO en mitad de su propio turno: la misma rama que ya existe en
	# el contraataque por esquiva, unas lineas mas arriba.
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)
		if _pantalla._vivos().is_empty():
			_pantalla.final_pelea._end(true)
			return
	if not obj.is_alive():
		_pantalla.altas._caer_aliado(obj)
		if _pantalla.altas.derrota():
			_pantalla.final_pelea._end(false)
			return
	_pantalla.salidas._pausa_lectura()


# La Guardia rota de tu personaje florecido: a quien le cae el tajo y a quien el escudazo (los de su ultima habilidad).
var _tajo_florecido: Array = []
var _escudazo_florecido: Array = []
const CAPULLO: EnemyData = preload("res://resources/enemigos_invocados/capullo_ceniza.tres")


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
	# (14/12) EL SEÑOR DEL LABERINTO: la Encerrona y los Pasillos no pegan; el Pisoton en su pasillo sale por las bocas.
	ab = _pantalla.turno_mapa.muros_hab.sustituir(e, ab)
	if _pantalla.turno_mapa.muros_hab.usar(e, ab):
		return
	# (09/11) LAS ESPORAS DE INFECCION tambien a los suyos que esten dentro (ver AbilityData.infecta_suyos).
	if ab.infecta_suyos > 0.0:
		crias_costras._infectar_suyos(e, ab)
	# (09/11) LOS APOYOS DE TU PERSONAJE FLORECIDO: a los suyos (los bichos), no a los tuyos.
	if florecidos._es_apoyo_florecido(e, ab):
		florecidos._apoyo_florecido(e, ab)
		return
	# (10/11, fase 3) SU HECHIZO de daño o de debilitar: por la MISMA resolucion que los tuyos (CombatMagia), con rebotes,
	# dispersion, cadena, salpicon, tirones y todo ("las magias tienen que funcionar igual contra nosotros").
	if ab.has_meta(&"hechizo") and not (ab.get_meta(&"hechizo") as SpellData).es_imbuicion() and not ab.forma_a_aliados:
		florecidos._hechizo_florecido(e, ab, victima)
		return
	# (07/10) EL DECRETO del Rey tirano: no pega, señala.
	if ab.decreto_turnos > 0:
		invocar._decreto(e, ab)
		return
	# LAS BURBUJAS FLOTANTES (06/10, el slime pestilente): no pegan a nadie al soltarlas; se quedan flotando por el suelo
	# hasta que alguien las atraviesa o revientan solas (CombatTactico.poner_burbujas). Solo en el mapa.
	if ab.burbujas_max > 0:
		e.start_cooldown(ab)
		var n_b: int = _pantalla.turno_mapa.charcos.poner_burbujas(e, ab)
		# Su gesto (se sacude y se le van las burbujas de la piel), que viaja a los espejos con el golpe.
		_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
			true, "", AbilityData.Gesto.AUTO, ab)
		_pantalla._set_log("🫧 %s suelta %d burbuja%s pestilente%s que se quedan flotando." % [_pantalla._etq(e), n_b,
			"" if n_b == 1 else "s", "" if n_b == 1 else "s"])
		_pantalla.salidas._pausa_lectura()
		return
	# EN EL MAPA, con su forma en la ficha: le cae a quien pille la huella (la de su carga, o la mejor desde
	# donde esta), no a la fila. [{c, escala}], el principal el primero. null = como en la fila.
	var lista_mapa = null
	var obj: Combatant = null
	var con_forma := false   # acaba de apuntar su forma en el mapa (turno_mapa.tirones.ultima_forma_enemigo es ESTA)
	# (06/10, el abisal) LOS RAYOS de la Constelacion y de la Mirada estelar: a quien crucen (con su dibujo).
	if (ab.constelacion or ab.mirada):
		lista_mapa = _pantalla.turno_mapa.charcos.reparto_rayos(e, ab, victima)
		obj = (lista_mapa as Array)[0]["c"] if not (lista_mapa as Array).is_empty() else null
	elif e.energia_de_jugador and ab.paso:
		# (09/11) EL PASO de tu personaje florecido: su circulo es DONDE ATERRIZA, no donde pega (como tu plan_paso). Le pega
		# al que tenia a tiro (CombatTactico.paso_llega) y el movimiento lo hace mover_enemigo.
		var presa_p: Combatant = victima if victima != null and victima.is_alive() 			else _pantalla.objetivos._elegir_objetivo_enemigo()
		lista_mapa = []
		if presa_p != null and _pantalla.turno_mapa.ataque_enemigo.paso_llega(e, ab, presa_p):
			lista_mapa = [{"c": presa_p, "escala": 1.0}]
			_pantalla.turno_mapa.tirones.ultima_forma_enemigo = _pantalla.turno_mapa.formas_golpe.forma_de(ab, e, _pantalla.turno_mapa.pies_de(presa_p))
		obj = presa_p if not (lista_mapa as Array).is_empty() else null
	elif _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
		lista_mapa = _pantalla.turno_mapa.ataque_enemigo.reparto_enemigo(e, ab, victima)
		con_forma = true
		# LA LLUVIA DE ESTRELLAS: no a todos los de la huella, a los que les cae una cerca (y una vez por estrella).
		if ab.estrellas_fugaces > 0:
			lista_mapa = _pantalla.turno_mapa.charcos.reparto_lluvia(e, ab)
		obj = (lista_mapa as Array)[0]["c"] if not (lista_mapa as Array).is_empty() else null
	else:
		obj = victima if victima != null and victima.is_alive() else _pantalla.objetivos._elegir_objetivo_enemigo()
		# LAS QUE SOLO SE ECHA ENCIMA (la Ignicion) no necesitan a nadie a tiro. Ni LA INVOCACION (30/10, playtest: el
		# Brote del Rey "no llegaba a nadie" con los tuyos lejos y no sacaba ni una cria): saca las suyas igual.
		if (_pantalla.turno_mapa.ataque_enemigo.solo_a_si_mismo(ab) or (ab.invoca_cantidad > 0 and ab.dano_mult <= 0.0)) \
				and (obj == null or ab.invoca_cantidad > 0):
			obj = e
	if obj == null:
		e.start_cooldown(ab)   # la solto igual (contra el suelo): no vale repetirla al turno siguiente
		# LA LLUVIA DE ESTRELLAS cae igual aunque no pille a nadie (con su gesto): se ve donde ha caido.
		if lista_mapa != null and ab.estrellas_fugaces > 0 and ab.suelo_roto >= 0 \
				and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
			_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
				true, _pantalla.efectos._clave_sfx(ab), AbilityData.Gesto.AUTO, ab)
			_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.tirones.ultima_forma_enemigo, randi(),
				float(ab.estrellas_fugaces))
			_pantalla.efectos.soltar_suelo()
		# SALE AUNQUE NO HAYA NADIE, como si le diera a alguien pero sin golpes. Primero fue la embestida (10/10, el jefe:
		# "se desplazara de todas formas aunque no haya nadie dentro"); ahora TODA la que tiene forma en el mapa (29/10, el
		# jefe: el Reventon salta y cae en su sitio, la Llamarada y las raices del Trent salen igual): se mueve si es de
		# moverse (el salto, la embestida), echa su efecto por el suelo sobre la forma que ha apuntado, deja lo que se
		# queda en el suelo (el charco de la Savia, los pedazos) y hace su gesto. Lo mismo que el camino de los golpes.
		elif con_forma and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
			var forma_suelta = _pantalla.turno_mapa.tirones.ultima_forma_enemigo
			_pantalla.turno_mapa.ataque_enemigo.mover_enemigo(e, ab, [], 1)
			if ab.suelo_roto >= SueloRoto.Tipo.INSECTO_TELARANA:
				_pantalla.turno_mapa.ataque_enemigo.desde_quien_lanza(e, forma_suelta)
			invocar._suelo_de_habilidad(e, ab)
			if ab.charco_turnos > 0:
				_pantalla.turno_mapa.charcos.poner_charco(e, ab, forma_suelta)
			if ab.piezas > 0:
				_pantalla.turno_mapa.charcos.poner_piezas(e, ab, forma_suelta)
			_pantalla.efectos.golpe_al_aire(e, ab, _pantalla.efectos._clave_sfx(ab))
			_pantalla.efectos.soltar_suelo()
		_no_llega(e, ab)
		# LO QUE SE ECHA ENCIMA no depende de pillar a nadie (30/10: el Bramido cargado con los tuyos ya apartados se
		# quedaba sin su Furia). Igual que al acertar, donde los "self" van aparte de los golpes.
		var propios: Array = defensa_jugador._enemy_tirar_efectos(e, ab, e, 1.0, "self")
		if not propios.is_empty():
			_pantalla._log_extra(golpes_extra._estados_txt(e, propios).strip_edges())
			_pantalla._update_hp()
		_pantalla.salidas._pausa_lectura()   # mismo motivo que en _enemy_turn: su barra ya se gasto, hay que reanudar
		return
	e.start_cooldown(ab)   # instantaneas: cooldown al usar (las cargadas ya lo arrancaron)
	print("[habilidad enemigo] %s usa %s contra %s" % [e.nombre, ab.nombre, obj.nombre])
	# Los que pilla el area: los de la huella en el mapa, o el principal y sus vecinos de fila.
	var lista_area = lista_mapa if lista_mapa != null \
		else (_pantalla.objetivos._objetivos_area_aliados(ab, obj) if ab.es_area() else null)
	adornos._fx_adorno(e, ab, obj, lista_area)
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
			if ab.forma_escudo_largo > 0.0 and lista_mapa != null and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
				_tajo_florecido = (lista_mapa as Array).map(func(o): return o["c"])
				var f_esc = _pantalla.turno_mapa.formas_golpe.forma_escudazo(ab, e, _pantalla.turno_mapa.tirones.ultima_forma_enemigo.centro)
				_escudazo_florecido = _pantalla.turno_mapa.formas_golpe._reparto_en(ab, e, f_esc).map(func(o): return o["c"])
				for c_esc in _escudazo_florecido:
					if not _tajo_florecido.has(c_esc):
						(lista_mapa as Array).append({"c": c_esc, "escala": 1.0})
				lista_area = lista_mapa
		# EN EL MAPA el salto y la embestida mueven al bicho con su gesto (antes de encolar los golpes).
		if lista_mapa != null:
			_pantalla.turno_mapa.ataque_enemigo.mover_enemigo(e, ab, lista_mapa, golpes)
			# Y SU EFECTO POR EL SUELO (el charco del Reventon, la Marea...): desde aqui a cada uno de los tuyos
			# el golpe le llega cuando el frente le alcanza. Con el COLOR del slime en la semilla (SlimeAire).
			if ab.suelo_roto >= SueloRoto.Tipo.INSECTO_TELARANA:
				_pantalla.turno_mapa.ataque_enemigo.desde_quien_lanza(e, _pantalla.turno_mapa.tirones.ultima_forma_enemigo)
			invocar._suelo_de_habilidad(e, ab)
			# Y EL CHARCO QUE SE QUEDA (la Savia): varios turnos suyos en el suelo, envenenando al que lo pise.
			if ab.charco_turnos > 0 and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
				_pantalla.turno_mapa.charcos.poner_charco(e, ab, _pantalla.turno_mapa.tirones.ultima_forma_enemigo)
			# (07/10, el Rey destronado) LAS PIEZAS que se quedan: los pedazos de la Escision, las esquirlas clavadas.
			if ab.piezas > 0 and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
				_pantalla.turno_mapa.charcos.poner_piezas(e, ab, _pantalla.turno_mapa.tirones.ultima_forma_enemigo)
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
					sub = golpes_extra._enemy_resolver_mitades(e, ab, t, esc, contra_txt == "",
						es_princ or ab.area_efectos_secundarios, esc_prob)
				else:
					# (cada uno con SUS golpes si el reparto los dice: la Lluvia de estrellas, la Mirada estelar)
					sub = _enemy_resolver_golpes(e, ab, t, int(o.get("golpes", golpes)), esc, contra_txt == "",
						es_princ or ab.area_efectos_secundarios, esc_prob)
				# EL AGUJERO NEGRO (06/10, el abisal): al que le entra, se lo traga hacia su centro.
				# LA EMBESTIDA IMANTADA (04/11): al primero que pilla se lo lleva hasta el final de su linea.
				if lista_mapa != null and ab.arrastra_primero and es_princ and int(sub["conecto"]) > 0 and t.is_alive() \
						and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
					var fl = _pantalla.turno_mapa.tirones.ultima_forma_enemigo
					_pantalla.turno_mapa.tirones.pedir_atraccion(t, e, fl.centro + fl.dir * fl.radio, fl.radio)
				if lista_mapa != null and ab.atrae > 0.0 and int(sub["conecto"]) > 0 and t.is_alive() \
						and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
					_pantalla.turno_mapa.tirones.pedir_atraccion(t, e, _pantalla.turno_mapa.tirones.ultima_forma_enemigo.centro, ab.atrae)
				# EL EMPUJON (la Marea corrosiva, 28/09): al que le entra, cuando se ve llegar el golpe.
				if lista_mapa != null and not is_zero_approx(ab.tiron) and int(sub["conecto"]) > 0:
					_pantalla.turno_mapa.tirones.pedir_tiron(t, e, ab.tiron)
					# Y lo que le hace el empujon: grande, le corta lo que prepare; pequeño, le retrasa.
					var dsp: String = _pantalla.control_golpe.desplazado(t, ab.tiron, e)
					if dsp != "":
						_pantalla._set_log(dsp)
				# LA CARGA QUE ARROLLA (la acorazada) es un desplazamiento grande para el que pilla por medio.
				elif lista_mapa != null and ab.carga and ab.atraviesa and int(sub["conecto"]) > 0:
					var dsp2: String = _pantalla.control_golpe.desplazado(t, _pantalla.control_golpe.DESPLAZA_CORTA, e)
					if dsp2 != "":
						_pantalla._set_log(dsp2)
				# Y LA QUE SE PEGA (el Adherirse del chupasimas, 30/09): al primero al que le entre, se le queda encima.
				if lista_mapa != null and ab.pega and int(sub["conecto"]) > 0 and t.is_alive() and e.is_alive() \
						and _pantalla.turno_mapa.agarres.empezar_pegada(e, t):
					sub["estados"].append(str(StatusEffects.def(StatusEffects.Id.PEGADO).get("nombre", "?")))
				# Y EL QUE LOS APARTA A LOS LADOS (la Embestida del jabali, 28/09).
				# La embestida que te cruza te quita de en medio (10/10): eso es un desplazamiento, con lo que te corta o te
				# retrasa (la Cornada aparta 40 px: grande, te corta).
				# Y al que la ESQUIVA tambien se le quita de en medio (se aparta de un salto), sin el desplazamiento: el bicho
				# ya cuenta con que no estara ahi al llegar al final (CombatTactico.mover_enemigo).
				var cruzado: bool = ab.carga and not ab.forma_solo_primero
				if lista_mapa != null and ab.aparta_lados > 0.0 and (int(sub["conecto"]) > 0 or cruzado) and t.is_alive():
					_pantalla.turno_mapa.tirones.pedir_apartar(t, e, ab.aparta_lados, ab.carga)
					if ab.carga and not ab.atraviesa and int(sub["conecto"]) > 0:
						var dsp3: String = _pantalla.control_golpe.desplazado(t, ab.aparta_lados, e)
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
				estados_log += defensa_jugador._enemy_tirar_efectos(e, ab, principal, 1.0, "objetivo")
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
				rarezas.poner_capullo(e, obj)
			# EL ENROSQUE (el ciempies, en el mapa): si ha entrado, se queda enroscado en el.
			if ab.enrosca and int(sub["conecto"]) > 0 and obj.is_alive() and e.is_alive() \
					and _pantalla.turno_mapa.agarres.empezar_enrosque(e, obj):
				estados_log.append(str(StatusEffects.def(StatusEffects.Id.ENROSCADO).get("nombre", "?")))
		_pantalla.efectos.soltar_suelo()
		print("        total: %.2f de daño en %d golpe%s (%d objetivo%s)" % [
			total, golpes, "" if golpes == 1 else "s", tocados.size(), "" if tocados.size() == 1 else "s"])
	else:
		# Habilidad de PURO ESTADO (sin daño): tira sus efectos a-objetivo. Si es de area (Bramido,
		# Alarido), el debuff cae sobre TODA la fila alcanzada; si no, solo sobre el objetivo.
		# (06/10, el Eclipse del abisal) EN EL MAPA, con su dibujo por el suelo y su gesto (sin golpes no salian).
		if lista_mapa != null and ab.suelo_roto >= 0 and _pantalla.turno_mapa.tirones.ultima_forma_enemigo != null:
			_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1 if _pantalla._fx != null else 0)
			_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
				true, _pantalla.efectos._clave_sfx(ab), AbilityData.Gesto.AUTO, ab)
			_pantalla.turno_mapa.ataque_enemigo.desde_quien_lanza(e, _pantalla.turno_mapa.tirones.ultima_forma_enemigo)
			_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.tirones.ultima_forma_enemigo,
				SlimeAire.semilla_con_color(randi(), ab.color_fx if ab.color_fx.a > 0.0 else e.color_visual), ab.forma_nucleo)
			_pantalla.efectos.soltar_suelo()
		if lista_area != null:
			for o in lista_area:
				var t: Combatant = o["c"]
				estados_log += defensa_jugador._enemy_tirar_efectos(e, ab, t, 1.0, "objetivo")
				if not tocados.has(t): tocados.append(t)
		elif obj == e:
			pass   # solo se echa algo encima (la Ignicion en el mapa): lo suyo va en los "self" de abajo
		else:
			estados_log += defensa_jugador._enemy_tirar_efectos(e, ab, obj, 1.0, "objetivo")
			tocados.append(obj)

	# BUFFS PROPIOS (en_objetivo=false: Furia del minotauro, Fortaleza...): UNA vez por uso, no por
	# objetivo ni por golpe. Van aparte para que un area no los aplique varias veces.
	estados_log += defensa_jugador._enemy_tirar_efectos(e, ab, e, 1.0, "self")
	if e.energia_de_jugador:
		# Lo suyo va como frase entera con su nombre ("Catalardio se queda en guardia"), no como "Causa ...": marca ¶.
		estados_log += florecidos._propio_florecido(e, ab, tocados).map(func(f): return "¶" + String(f))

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
			_pantalla.turno_mapa.crias.lanzar_cria(cria, pick, _pantalla.turno_mapa.pos_de(e),
				_pantalla.turno_mapa.crias.sitio_cria_acorrala(e, pick), true)
			# EL BROTE SE VE SALIR DE EL. Una gota gorda se DESPRENDE de la tarjeta del Rey y cae en
			# el hueco donde nace el secuaz, con su mismo color. Sin esto los slimes aparecian de la
			# nada y no se leia que habian salido de su masa, que es toda la gracia de la habilidad.
			# Cada gota en SU tanda, para que las dos no salgan pegadas.
			_pantalla.efectos._fx_tanda(_k)
			_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, e.elemento_ataque,
				CombatFX.Estilo.CRIA_LANZADA, 1.2, true,
				"", ab.gesto, ab)   # el cuerpo del Rey hace SU brote (su fx_anim), no la embestida por defecto
		_pantalla._update_hp()   # refresca los bloques revividos/nuevos (nombre + barra)

	# LA LLAMADA (31/10, los mutantes del rey rata): su Chillido, ademas, trae a la camada por una grieta.
	if ab.llama_camada and e.llamada_max > 0 and not _pantalla._espejo:
		adornos._llamada(e)

	# Mensaje: con daño va el DESGLOSE de dos lineas (mismo helper que tus habilidades: rastro golpe
	# a golpe + reparto por aliado); de puro estado, la cabecera simple (no hay golpes que contar).
	var msg: String
	if ab.dano_mult > 0.0:
		var titulo: String = "%s usa %s" % [_pantalla._etq(e), ab.nombre]
		if tocados.size() <= 1:
			titulo += " → %s" % _pantalla._etq(obj)
		var sin_dar: String = "… falla el golpe." if rastro.size() == 1 else "… falla los %d golpes." % rastro.size()
		msg = _pantalla.magia.textos_magia._log_desglose(titulo, rastro, tocados, dano_por_obj, total, sin_dar)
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
	msg += _pantalla.magia.textos_magia._elem_reparto_txt(e.elemento_ataque, mult_por_obj)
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
		msg += golpes_extra._estados_txt(e, estados_log)
	if invocados > 0:
		msg += "  ¡Brotan %d slime%s a su lado! 🟢" % [invocados, "" if invocados == 1 else "s"]
	if contra_txt != "":
		msg += "  " + contra_txt
	_pantalla._set_log(msg)
	_pantalla._update_hp()

	if not e.is_alive():
		# El contraataque de la postura lo ha matado en mitad de su propia habilidad: cae EL,
		# el combate solo acaba si era el ultimo que quedaba en pie.
		_pantalla.muertes._morir_enemigo(e)
		if _pantalla._vivos().is_empty():
			_pantalla.final_pelea._end(true)
		else:
			_pantalla.salidas._pausa_lectura()
		return
	# (tanda 3b) TU PERSONAJE FLORECIDO entra detras (Escolta, Oportunista) del que acaba de pegar.
	if ab.dano_mult > 0.0 and obj != null and obj.is_alive() and tocados.has(obj):
		florecidos._seguimientos_hongo(e, obj)
	# Caidas de TODOS los aliados tocados (el area puede tumbar a varios de golpe).
	var alguno_cayo: bool = false
	for t in tocados:
		if not t.is_alive():
			_pantalla.altas._caer_aliado(t)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla.final_pelea._end(false)
		return
	_pantalla.salidas._pausa_lectura()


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
		and _pantalla.turno_mapa.impactos.cubre_de_frente(t, e)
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
	escala *= rarezas._paciencia_mult(e, t)
	# (20/11) LA LUNA LLENA del Cazador lunar: +luna_magia a lo magico que inflige.
	if magico and e.fase_luna == Combatant.FASE_LLENA:
		escala *= 1.0 + e.luna_magia
	# POR LA ESPALDA (30/10, el Mordisco a traicion): si su salto le dejo detras de 't', duele mas.
	if ab != null and ab.extra_espalda > 0.0 and _pantalla.turno_mapa.ataque_enemigo.por_la_espalda(e, t):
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
		_pantalla.pasivas_mult._aplicar_pasivas(result, e, t)
		if result.evaded:
			print("        [%s] golpe %d: esquivado 💨" % [t.nombre, i + 1])
			Game.contadores.contar_esquiva(pj_t)   # contador oculto de Reflejos
			esquivados += 1
			rastro.append({"t": "falla", "c": t})
			_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, e.elemento_ataque, estilo_g, rarezas.peso_rayo(e, ab), false, sfx_ab, gesto_ab,
				anim_ab)
			if t.en_guardia:
				defensa_jugador.al_esquivar_en_guardia(t, e)
			if t.en_guardia and permitir_contra and contra == "" and defensa_jugador._devuelve_en_guardia(t, e):
				contra = defensa_jugador._contraatacar(e, t)
				if not e.is_alive():
					break
		else:
			var dmg: float = result.damage * ab.dano_mult * escala * e.dummy_dmg_out_mult * m_golpe
			# Lo MISMO sin defensa, armadura ni bloqueo, con los MISMOS factores que 'dmg' (incluido
			# el dummy_dmg_out_mult, o el Saco regalaria bloqueo a cada porrazo de mentira). Lo miran
			# dos cosas: el contador de bloqueo de aqui y la excelia de Resistencia de mas abajo.
			var dmg_bruto: float = float(result.get("dmg_sin_mitigar", result.damage)) \
				* ab.dano_mult * escala * e.dummy_dmg_out_mult * m_golpe
			dmg *= defensa_jugador._runa_corona_mult(t)
			dmg = defensa_jugador._escolta_reparte(e, t, dmg)
			dmg *= defensa_jugador._runa_musgo_mult(t, ab)
			dmg = defensa_jugador._muro_encaja(e, t, dmg)
			dmg *= rarezas._limaduras_mult(e, ab)
			dmg *= rarezas._rayo_mult(e, ab)
			# CORTES DE VIENTO (05/11, el Vendaval rojo): su cuerpo a cuerpo pega menos, porque te llega ademas el corte.
			if e.cortes_viento > 0.0 and not magico:
				dmg *= e.cortes_melee_mult
			dmg = _Mantos.antes_de_encajar(t, dmg, e.elemento_ataque)   # (11/12) la Piel y el Escudo del elemento
			t.take_damage(dmg)
			_Mantos.al_encajar(_pantalla, e, t, dmg)
			defensa_jugador._runas_al_encajar(e, t, false)
			defensa_jugador._carne_al_encajar(e, t, dmg)
			defensa_jugador._muro_al_encajar(e, t)
			defensa_jugador._prov_al_encajar(e, t)
			# (23/11) RESPUESTA (arbol del basico del estoque): contraataca una vez con su basico.
			if t.fac_respuesta and t.is_alive() and permitir_contra and contra == "":
				t.fac_respuesta = false
				contra = defensa_jugador._contraatacar(e, t, 1.0, true)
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
			_pantalla.efectos._fx_golpe(e, t, dmg, result.crit, false, e.elemento_ataque, estilo_g, rarezas.peso_rayo(e, ab), false,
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
				var ap: Array = defensa_jugador._enemy_tirar_efectos(e, ab, t, escala, "objetivo", escala_prob)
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
			var fac_p: String = defensa_jugador.al_parar(e, t, dmg, defendiendo and not magico)
			if fac_p != "":
				et += fac_p
				_pantalla._log_extra(fac_p.strip_edges())
			if permitir_contra and contra == "":
				contra = defensa_jugador._riposte_bloqueo(e, t, defendiendo and not magico)
				if not e.is_alive():
					break
		if not t.is_alive():
			break
	# Efectos NO por golpe: una tirada si conecto algo y siguen vivos ambos (un contraataque puede
	# haber matado al enemigo a mitad de su propia habilidad: un muerto no te envenena).
	# (Guardia rota del florecido) lo que aplica es del escudo: solo a quien se ha comido el escudazo
	var sin_escudazo: bool = como_jugador and ab.forma_escudo_largo > 0.0 and not _tajo_florecido.is_empty() 		and not _escudazo_florecido.has(t)
	if aplicar_efectos and not ab.efectos_por_golpe and conecto > 0 and t.is_alive() and e.is_alive() and not sin_escudazo:
		estados += defensa_jugador._enemy_tirar_efectos(e, ab, t, escala, "objetivo", escala_prob)
	# CORTES DE VIENTO (05/11, el Vendaval rojo): tras su golpe de arma, el corte sale de la garra y sigue de largo.
	if e.cortes_viento > 0.0 and not magico and e.is_alive():
		golpes_extra.cortes_tras_golpe(e, t)
	# REY DE LA CAMADA: tras su habilidad, sus ratas saltan detras de el (una vez por accion).
	if conecto > 0:
		rarezas._pega_y_se_va(e, t)
	# (18/11, los mutantes de la chupasimas) BEBE MANA, una vez por uso; SE APARTA (el Sorbo); el RAYO se vacia al soltarlo.
	if ab != null and conecto > 0 and ab.roba_mana > 0.0:
		var bebido: float = e.beber_mana(t, ab.roba_mana)
		if bebido > 0.0:
			_pantalla._log_extra("💧 %s le bebe %s de maná a %s." % [_pantalla._etq(e), _pantalla._n(bebido), t.nombre])
	if ab != null and conecto > 0 and ab.se_aparta > 0.0 and not _pantalla._espejo:
		_pantalla.turno_mapa.impactos.pedir_retirada(e, t, ab.se_aparta)
	if costra_hecha > 0.0:
		_pantalla._log_extra("🩸 A %s se le endurece la costra de sangre (+%s)." % [_pantalla._etq(e), _pantalla._n(costra_hecha)])
	if conecto > 0 and e.camada_salto > 0.0 and t.is_alive():
		var camada: String = _pantalla.pasivas_golpe._camada_salta(e, t)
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
