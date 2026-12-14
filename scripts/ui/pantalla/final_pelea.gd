# ============================================================
# TRAS LA ACCION Y EL FINAL: lo que pasa despues de actuar, el boton de continuar y acabar la pelea
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# INVOCADOS (Rey Slime): indices de _enemies que son slimes INVOCADOS a mitad de combate. No tienen
# nodo en la mazmorra (existen solo en la pelea), asi que al cerrar se reportan SIEMPRE como muertos
# (ver _on_continue_pressed): reusar el hueco de un cadaver no debe reanimar al nodo original, y un
# invocado nunca deja rastro en el mapa. Tambien se descuentan del maná-al-matar (ver _end).
var _slots_invocados: Dictionary = {}
var _player_won: bool = false
# UNA TIRADA POR ACCION Y POR ENEMIGO (09/10, playtest 08/10: "la Rafaga me devolvio 4"): las pasivas de al recibir un
# golpe (espinas, devolver corte, acido, filo de reflejo, al_ser_golpeado) se tiran con el PRIMER golpe que le entra en
# cada accion, no con cada golpe de una habilidad de varios. Se vacia donde golpeados_en_la_accion y al abrir el turno
# de un enemigo (_abrir_turno_enemigo).
var _pasiva_hecha: Dictionary = {}   # Combatant -> true
# Los que ha tocado un rebote del set Hilo conductor en esta accion (CombatEfectos._rebote_hilo): se rematan con los demas.
var _caidos_de_rebote: Array = []

# Los enemigos a los que un golpe de los tuyos ha hecho daño en la accion que se esta cerrando (lo apunta
# efectos._fx_golpe). Se vacia al cerrar cada accion.
var golpeados_en_la_accion: Array = []
# (30/11, Escolta) la accion que se esta cerrando era una HABILIDAD (Doble entrada); la pone la habilidad, se baja al cerrar.
var _tras_habilidad: bool = false


func _tras_accion_jugador_varios(objs: Array) -> void:
	# Los seguimientos van ANTES de rematar a los caidos: si el golpe del escolta es el que lo mata,
	# tiene que contar como muerto en esta misma accion y no quedarse "vivo con 0".
	# Detras del primero que de verdad ha encajado un golpe tuyo (en un area el principal puede no ser
	# uno de ellos). Y la lista se vacia aqui: es de ESTA accion.
	for o in objs:
		if o is Combatant and golpeados_en_la_accion.has(o):
			_pantalla.muertes._disparar_seguimientos(o)
			break
	_pantalla.habilidades.tiro.presa_tras_accion(_pantalla._player, golpeados_en_la_accion.duplicate())   # (03/12) LA PRESA (Flecha clavadora)
	_tras_habilidad = false   # (30/11) Doble entrada: es de esta accion
	# (25/11) AL ACECHO (Paciencia de En guardia): se gasta con la accion que golpea.
	if _pantalla._player != null and not golpeados_en_la_accion.is_empty() and _pantalla._player.has_status(StatusEffects.Id.AL_ACECHO):
		_pantalla._player.quitar_estado(StatusEffects.Id.AL_ACECHO)
	golpeados_en_la_accion.clear()
	_pasiva_hecha.clear()
	var vistos: Dictionary = {}   # el mismo enemigo puede venir por el area Y por un rebote
	_pantalla.estampida.al_acabar()   # (14/12) el toro del set Estampida, detras de los golpes y antes de rematar
	var caidos_rebote: Array = _caidos_de_rebote
	_caidos_de_rebote = []
	# EL SET CONTAGIO: los envenenados que caen por tu accion revientan en esporas (antes de darlos por caidos: sus pies).
	for o in objs + caidos_rebote:
		if o is Combatant and not o.is_alive() and _pantalla._enemies.has(o):
			_pantalla.pasivas_golpe._contagio(o, _pantalla._player)
	for o in objs + caidos_rebote:
		if o != null and not o.is_alive() and not vistos.has(o):
			vistos[o] = true
			_pantalla.muertes._morir_enemigo(o)
	if _pantalla._vivos().is_empty():
		_end(true)
		return
	# LA COSTRA DE AMBAR que se ha roto en esta accion (el Tocon ambarino): suelta su bicho. Aqui y no al romperse, para no
	# meter un enemigo nuevo con los golpes de un area a medias (es el mismo motivo del remate de arriba).
	for e in _pantalla._enemies.duplicate():
		if e.costra_rota:
			_pantalla.enemigos.crias_costras.costra_rota(e)
	# EL QUE ACTUABA PUEDE HABER CAIDO en su propia accion (el Filo de reflejo de la segadora, 30/09).
	if _pantalla._player != null and not _pantalla._player.is_alive():
		_pantalla.altas._caer_aliado(_pantalla._player)
		if _pantalla.altas.derrota():
			_end(false)
			return
	# El turno TUYO tambien dura lo que dure su animacion. Antes volvia a ADVANCING en el acto,
	# y con la embestida puesta eso significaba que un combo de ocho golpes se quedaba a medias
	# porque el bicho de al lado ya tenia la barra llena y le montaba su turno encima.
	# Se reutiliza PAUSED (que es lo que congela el ATB); si no hubo golpes, todo sigue igual
	# que siempre y no se añade ni un frame de espera.
	var dur: float = _pantalla._fx.arrancar_cola() if _pantalla._fx != null else 0.0
	_pantalla.espejo.impactos_red._soltar_impactos_red()
	if dur > 0.0:
		_pantalla._pause_left = dur
		_pantalla._state = Mod.State.PAUSED
	else:
		_pantalla._state = Mod.State.ADVANCING


# EL "CONTINUAR" ESPERA A QUE SE VEA EL ULTIMO GOLPE (30/10, playtest: "el juego ya sabe cuando has matado al enemigo y
# finaliza el combate: te sale el continuar antes de que siquiera veas la animacion del golpe ni le baje la barra de
# vida"). La pelea se acaba al RESOLVER el golpe mortal, y su animacion va despues por la cola de efectos: el boton sale
# cuando la cola ha acabado y las barras han llegado a su sitio (con un tope, por si algo se quedara colgado). Visible Y
# habilitado Y con su texto (solo 'visible' no bastaba si venia deshabilitado). Lo usan _end y el espejo.
const CONTINUAR_TOPE_MS := 6000
const CONTINUAR_RESPIRO := 0.35   # s todo quieto tras el ultimo golpe antes de que salga el boton
var _continuar_esperando := false

# ¿Se esta viendo todavia algo de la pelea? La cola de efectos, una barra viajando o (en el espejo) golpes esperando turno.
func _animando_algo() -> bool:
	if _pantalla._fx == null:
		return false
	return _pantalla._fx.ocupado() or not _pantalla._fx.barras_fx.barras_quietas() or (_pantalla._espejo and _pantalla.espejo.impactos_red.impactos_en_espera())


func mostrar_continuar() -> void:
	if _continuar_esperando or _pantalla._continue_button.visible:
		return
	_continuar_esperando = true
	var t0: int = Time.get_ticks_msec()
	# QUIETO DE SEGUIDO durante el respiro, no solo un momento (banco 30/10, town_dos_peleas): en el espejo el aviso de fin
	# puede llegar ANTES que los golpes del remate; mirando un instante, el boton salia y el golpe llegaba justo detras.
	var quieto_desde: int = -1
	while _pantalla.is_inside_tree() and Time.get_ticks_msec() - t0 < CONTINUAR_TOPE_MS:
		var ahora: int = Time.get_ticks_msec()
		if _animando_algo():
			quieto_desde = -1
		elif quieto_desde < 0:
			quieto_desde = ahora
		elif ahora - quieto_desde >= int(CONTINUAR_RESPIRO * 1000.0):
			break
		await _pantalla.get_tree().process_frame
	if not _pantalla.is_inside_tree():
		return
	_continuar_esperando = false
	if not _pantalla.is_inside_tree() or _pantalla._state != Mod.State.FINISHED:
		return
	_pantalla._continue_button.visible = true
	_pantalla._continue_button.disabled = false
	_pantalla._continue_button.text = "Continuar"


func _end(player_won: bool, fled: bool = false) -> void:
	# El GOLPE MORTAL tambien se ve: la cola se suelta igual aunque la pelea acabe aqui. No se
	# cancela nada -- la animacion se queda corriendo sobre la pantalla de resultado, que es
	# justo lo que se quiere ver. Lo unico que no puede pasar es que se quede sin mandar a los
	# espejos, de ahi el volcado de impactos.
	# EL RIPOSTE QUE REMATA tambien se ve. Los contraataques se guardan para soltarlos al final de la
	# accion enemiga (ver _soltar_contraataques), y si el que mata al ultimo bicho es uno de ellos, la
	# pelea se cierra por aqui sin pasar por _pausa_lectura: sin esta linea, el golpe que gana el
	# combate era justo el unico que no se veia.
	_pantalla.enemigos.defensa_jugador._soltar_contraataques()
	if _pantalla._fx != null:
		_pantalla._fx.arrancar_cola()
	_pantalla.espejo.impactos_red._soltar_impactos_red()
	_pantalla.salidas._dps_resumen()
	_player_won = player_won
	_pantalla._acabo_huyendo = fled
	# PASIVA RNG SLAYER: cada bicho ABATIDO de verdad tira por su slayer de familia (ultra-raro), a nombre
	# de quien le dio el ultimo golpe. Va AL ACABAR y no al pulsar Continuar: en multi, quien sale de su
	# espejo antes se lleva su lote en ese momento (y en la pelea de la sala, que no pulsa nada, se
	# van todos antes), asi que tirada despues se quedaba en la copia de su personaje.
	if not _pantalla._espejo and _pantalla._state != Mod.State.FINISHED:
		for e in _pantalla._enemies:
			if not e.is_alive():
				Game.excelia.rodar_slayer_por_familia(int(e.familia), _pantalla._ultimo_en_golpear.get(e))
		Game.en_pelea.credito_guardian(_pantalla)
		_pantalla.acciones._recoger_flechas()
	_pantalla._state = Mod.State.FINISHED
	# (06/11) Un conjuro a medias se queda en el registro: cual era y que frases llevaba.
	for c in _pantalla._casteos:
		var sp_c = (_pantalla._casteos[c] as Dictionary).get("spell")
		if sp_c is SpellData:
			var dichas_c: String = _pantalla.magia.estado_magia.frases_txt(c)
			_pantalla._set_log("🔮 %s se queda con %s a medias: la pelea ha terminado.%s" % [c.nombre, (sp_c as SpellData).nombre,
				("  Llevaba: " + dichas_c) if dichas_c != "" else ""], "f")
	_pantalla.magia.estado_magia._limpiar_casteo()
	_pantalla._casteos.clear()   # y los conjuros a medias de los demas: la pelea ha terminado para todos
	_pantalla.submenus._ocultar_cajas()
	mostrar_continuar()
	# EL REMATE SUENA AQUI, con el "Continuar" en pantalla, que es cuando el jugador esta leyendo el
	# resultado. Estaba en Game.en_pelea._on_combat_finished, o sea al PULSAR el boton: la fanfarria empezaba
	# justo cuando te ibas y se quedaba sonando encima del mapa. Al pulsar se corta (Musica.desapilar).
	#
	# HUIR NO LLEVA REMATE: no has ganado, pero tampoco es para tocar la marcha funebre.
	if player_won:
		Musica.remate("victoria")
	elif not fled:
		Musica.remate("derrota")
	if player_won:
		# MANÁ AL MATAR: el nucleo de CADA enemigo se disuelve en ti, asi que va POR BICHO caido
		# (si ganaste, han caido todos: _enemies los guarda a todos, vivos y muertos) y escala con
		# tu ARMA MAGICA, que es la que sabe sacarle jugo al nucleo. Es la otra mitad del modelo
		# (la primera es el maná por golpe): recuperar magia sale de PELEAR, no de esperar. Huir
		# no lo da: hay que rematar. Va antes de combat_finished, que arrastra el maná.
		var mp_vic: float = 0.0
		# Solo cuentan los enemigos con NUCLEO real (los del mundo): los slimes INVOCADOS por el Rey
		# no dan maná, o el Rey seria un grifo infinito de maná para un mago (invoca -> matas -> maná).
		var kills_reales: int = _pantalla._enemies.size() - _slots_invocados.size()
		# Lo absorbe CADA UNO de los que siguen en pie, con su propia arma magica: el nucleo se
		# disuelve en el grupo, no solo en el que llevabas delante. Al que cayo no le llega nada.
		for c in _pantalla._aliados_vivos():
			if c.max_mp <= 0.0 or c.current_mp >= c.max_mp or kills_reales <= 0:
				continue
			var antes: float = c.current_mp
			# El plato de Maná multiplica lo que le saca CADA UNO a los nucleos, asi que va por
			# combatiente y no sobre el total: si solo uno ha comido, solo a el le cunde mas.
			c.regen_mana(StatsMath.mp_por_kill(c.mp_regen_turno, kills_reales) * c.status_mp_kill_mult())
			mp_vic += c.current_mp - antes
			print("[combate] maná de los nucleos para %s: +%.2f (%d enemigo%s, regen del arma %.2f) -> %.2f/%.2f" % [
				c.nombre, c.current_mp - antes, kills_reales, "" if kills_reales == 1 else "s",
				c.mp_regen_turno, c.current_mp, c.max_mp])
		if mp_vic > 0.0:
			_pantalla._update_hp()
		var caidos: String = _pantalla._enemies[0].nombre if _pantalla._enemies.size() == 1 \
			else "%d enemigos" % _pantalla._enemies.size()
		_pantalla._set_log("¡Victoria contra " + caidos + "! 🎉"
			+ ("" if mp_vic <= 0.0 else "  Recupera %s de maná. 🔷" % Mod._n(mp_vic)), "f")
	elif fled:
		# Al huir se dice a cuantos dejas atras: si te llevaste a alguno por delante, cuenta.
		var quedan: int = _pantalla._vivos().size()
		_pantalla._set_log("Habéis escapado. 🏃  (Dejáis atrás %d enemigo%s en pie)" % [
			quedan, "" if quedan == 1 else "s"], "f")
	else:
		_pantalla._set_log("Todo el grupo ha caído en combate... 💀", "f")

	# Marca de FIN en consola (cierra el bloque del combate para los Excel).
	var desenlace: String = "huye el grupo" if fled else \
		("gana el grupo" if player_won else "ganan los enemigos")
	var estado_rivales: PackedStringArray = []
	for e in _pantalla._enemies:
		estado_rivales.append("%s HP %.2f%s" % [e.nombre, e.current_hp, "" if e.is_alive() else " ☠"])
	var estado_mios: PackedStringArray = []
	for c in _pantalla._aliados:
		estado_mios.append("%s HP %.2f%s" % [c.nombre, c.current_hp, "" if c.is_alive() else " 💀"])
	print("[combate] ===== FIN: %s | %s | %s =====" % [
		desenlace, " | ".join(estado_mios), " | ".join(estado_rivales)])

	# Y SE AVISA A LOS ESPEJOS DE QUE ESTO SE HA ACABADO. Va aqui, al final y SIN condicion: el flag
	# "fin" viaja dentro de la instantanea y es lo unico que enciende el boton Continuar al otro lado.
	# Antes la unica instantanea que salia de _end era la del `if mp_vic > 0.0: _update_hp()` de mas
	# arriba, o sea que el aviso solo llegaba cuando alguien ganaba mana. Si el combate acababa por
	# HUIDA, por DERROTA, o por victoria sin mana (nadie con arma magica, o todos a tope), el espejo
	# no se enteraba y "Continuar" le salia solo al que llevaba la pelea. Al ir despues del reparto de
	# mana, la foto que se manda ya lleva las vidas y el mana definitivos.
	_pantalla.espejo.atb_red._difundir()
