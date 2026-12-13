# ============================================================
# EL TURNO DEL JUGADOR: empezar, pedir la accion, botones disponibles y por que no
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const CombatTactico = preload("res://scripts/ui/combat_tactico.gd")
const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# AUTORREGENERACION (habilidad de desarrollo): vida que recuperas al empezar tu turno, en % de
# tu vida MAXIMA. En % y no plano a proposito: si fuera plano, se volveria irrelevante en cuanto
# la vida escale. PROVISIONAL -> Excel. Ver _begin_player_turn.
const AUTORREGEN_PCT := 0.04
var _boton_detalle: Button = null


func _begin_player_turn() -> void:
	_pantalla._state = Mod.State.WAITING_PLAYER
	# LA HABILIDAD QUE ESPERABA (RETRASO_HABILIDAD): sale ahora. Aturdido no: va por el turno de siempre, que se lo
	# come y se la interrumpe (la rama del aturdido, mas abajo).
	if _pantalla._player.retrasando and _pantalla._player.charging != null and not _pantalla._player.aturdido():
		_pantalla.final_pelea.golpeados_en_la_accion.clear()
		_pantalla.final_pelea._pasiva_hecha.clear()
		_pantalla._llega_retrasada()
		return
	_pantalla._preps_turno.clear()   # las preparaciones (Cargar, Untar) son de este turno
	_pantalla.final_pelea.golpeados_en_la_accion.clear()   # un contraataque de antes no abre hueco para esta accion
	_pantalla.final_pelea._pasiva_hecha.clear()
	if _pantalla._dps_on:
		_pantalla.salidas._turnos_jugador += 1
	_pantalla._player_defending = false  # la guardia solo dura hasta tu proximo turno
	# (26/11) LLEGAR CUBIERTO: la del Avance cubierto aguanta estos turnos tuyos de mas. ESCUDO QUE DEVUELVE: hasta aqui.
	if _pantalla._player.guardia_turnos_quedan > 0:
		_pantalla._player.guardia_turnos_quedan -= 1
		_pantalla._player_defending = true
	_pantalla._player.escudo_contra_extra = 0.0
	_pantalla._player.bloqueo_extra = 0.0   # (27/11) Pared / Guardia solida: hasta su turno
	_pantalla._player.fac_al_empezar_turno()   # (30/11) lo del boton Defender (sus facultades) dura hasta aqui
	var carne_t = _pantalla._player.get_status(StatusEffects.Id.GUARDIA_CARNE)   # (30/11) CARNE VIVA
	if carne_t != null and float(carne_t.extra("carne_viva")) > 0.0:
		_pantalla._player.heal(float(carne_t.extra("carne_viva")) * _pantalla._player.max_hp)
	_pantalla._player.salir_de_guardia(true) # la postura de contraataque tambien dura hasta tu proxima accion (o mas: Postura larga)
	_pantalla._player.tick_cooldowns()   # habilidades (KAN-57): baja 1 turno los cooldowns activos
	# Provocacion (escudo): dura N turnos SUYOS. Baja 1 al empezar su turno (entre medias, los
	# enemigos ya la han "sentido" al elegir objetivo). Al llegar a 0 deja de atraer golpes.
	if _pantalla._player.provocar_turnos > 0:
		_pantalla._player.provocar_turnos -= 1
	if _pantalla._player.aggro_extra_turnos > 0:   # (01/12) Aqui estoy yo (Grito de aliento), igual: turnos SUYOS
		_pantalla._player.aggro_extra_turnos -= 1
	# COBERTURA (escudo grande): igual que la Provocacion, dura N turnos SUYOS y baja al empezarlos.
	# Al llegar a 0 se rompe la pareja por los dos lados, o el protegido se queda con un protector
	# que ya no le tapa nada y la redireccion tendria que estar comprobandolo en cada sorteo.
	# La guardia sigue arriba mientras cubres: ver mas abajo, donde se marca _defendiendo.
	if _pantalla._player.proteger_turnos > 0:
		_pantalla._player.proteger_turnos -= 1
		if _pantalla._player.proteger_turnos <= 0:
			_pantalla.objetivos._romper_cobertura(_pantalla._player)
	# Mientras CUBRES, cuentas como que estas defendiendo. Si no, "los recibes con tu escudo" seria
	# mentira salvo que ademas gastaras el turno en Defender -- y el turno ya te lo ha costado poner
	# la cobertura. Va sobre el DICT y no sobre _player_defending, que solo vale dentro del turno
	# del que actua (con grupo, ese flag es del que le toca, no del que encaja el golpe).
	if _pantalla._player.proteger_turnos > 0:
		_pantalla._defendiendo[_pantalla._player] = true
		# (30/11, Muro) ESCUDO ALTO: su capa, mientras cubre (el bloqueo_extra se acaba cada turno)
		if _pantalla._player.muro_capa > 0.0:
			_pantalla._player.bloqueo_extra = StatsMath.capa(_pantalla._player.bloqueo_extra, _pantalla._player.muro_capa)
		# REHACER LA CORAZA: una carga por turno suyo
		var cor = _pantalla._player.get_status(StatusEffects.Id.CORAZA_ALZADA)
		if cor != null and int(cor.extra("muro_rehace", 0)) > cor.usos:
			cor.usos += 1
	# (10/11, tanda 4) PROVOCADO por tu personaje florecido: el objetivo marcado es el (que se vea a quien vas fijado).
	var prov_t: Combatant = _pantalla.objetivos.provocador_mio(_pantalla._player)
	if prov_t != null and _pantalla._enemies.find(prov_t) != _pantalla._target_idx:
		_pantalla.figuras._seleccionar(_pantalla._enemies.find(prov_t))
	# La IMBUICION ya NO baja aqui: dura ATAQUES, no turnos. Ver _gastar_imbue().
	# LA CAPA DE AMBAR del set Ambar (03/11): rota, vuelve a los tantos turnos suyos (la costra del Tocon, ver alli).
	_pantalla.enemigos.rarezas.costra_vuelve(_pantalla._player)
	# Estados alterados (KAN-58): tick al inicio del turno (DoT, expira, aturdido).
	var ev: Dictionary = _pantalla._player.tick_statuses()
	if _pantalla._player.filas_pendiente:   # (30/11) FILAS CERRADAS (Cobertura)
		_pantalla._player.filas_pendiente = false
		_pantalla.acciones._poner_en_defensa(_pantalla._player)
		_pantalla._log_extra("%s cierra filas: en guardia hasta su siguiente turno." % _pantalla._player.nombre)
	# (24/11) RECARGA EN LAS SOMBRAS (Desaparecer): oculto, cada turno repone un % de la energia maxima.
	if _pantalla._player.sigilo("energia") > 0.0:
		_pantalla._player.regen_energy(_pantalla._player.sigilo("energia") * _pantalla._player.max_energy)
	# (23/11) donde empieza tu turno: PLANTADO (arbol del basico de la ballesta) mira si te has movido desde aqui.
	_pantalla.turno_mapa.marcar_inicio_turno(_pantalla._player)
	_pantalla.habilidades.tiro.empieza_turno(_pantalla._player)   # (03/12) PLANTADO y AFIANZADO duran hasta aqui
	_pantalla.magia.nodos_magia.pulso.empieza_turno(_pantalla._player)   # (06/12) el Martilleo se pierde si no le diste
	_pantalla.enemigos.rarezas.revisar_capullos()
	_log_tick(_pantalla._player, ev)
	# (02/12) LA REPLICA (Golpe sismico, Temblor): al empezar tu turno, el suelo vuelve a sacudir donde cayo.
	var rep_g: Array = _pantalla.turno_mapa.charcos.zonas_grandes_dueno(_pantalla._player)
	rep_g = rep_g.filter(func(x): return String(x) != "")
	if not rep_g.is_empty():
		_pantalla._log_extra("El suelo replica: " + "; ".join(rep_g))
		if _pantalla._vivos().is_empty():   # la replica tumbo al ultimo
			_pantalla.final_pelea._end(true)
			return
	_pantalla.magia.nodos_magia.luz.zona_empezar_turno(_pantalla._player)   # (06/12) la Luz que se queda le cura
	_pantalla.magia.nodos_magia.fortaleza.empieza_turno(_pantalla._player)   # (10/12) dentro del campo de fuerza
	if _pantalla.magia.nodos_magia.poco.empieza_turno(_pantalla._player):   # (10/12) la Bola rezagada tumbo al ultimo
		_pantalla.final_pelea._end(true)
		return
	if _pantalla.magia.nodos_magia.mar.empieza_turno(_pantalla._player):   # (11/12) la Segunda ola tumbo al ultimo
		_pantalla.final_pelea._end(true)
		return
	if _pantalla.magia.nodos_magia.estallido.empieza_turno(_pantalla._player):   # (11/12) el sol, la luna o el eclipse tumbo al ultimo
		_pantalla.final_pelea._end(true)
		return
	if _pantalla.magia.nodos_magia.voragine.empieza_turno(_pantalla._player):   # (11/12) el pozo que se queda tumbo al ultimo
		_pantalla.final_pelea._end(true)
		return
	if _pantalla.magia.nodos_magia.tormenta.empieza_turno(_pantalla._player):   # (13/12) la Supercelula tumbo al ultimo
		_pantalla.final_pelea._end(true)
		return
	# (06/11) Desde aqui, todo lo que pase es de SU accion: una fila en el registro (ver combat_registro.gd).
	_pantalla.registro.abrir(_pantalla._player)
	_pantalla.enemigos.rarezas.turno_junto_al_iman(_pantalla._player)
	_pantalla.enemigos.rarezas.campo_magnetico(_pantalla._player)
	# (20/11) EL SET NOCHE DE LUNA: la fase de este turno (y en menguante, se cura).
	_pantalla.enemigos.rarezas.fase_de_luna_runa(_pantalla._player)
	preload("res://scripts/ui/magia/nodos_umbrio.gd").empezar_turno(_pantalla, _pantalla._player)   # (12/12) el Pacto
	_pantalla._update_hp()
	if not _pantalla._player.is_alive():
		_pantalla._set_log("%s cae por el daño de sus estados. ☠" % _pantalla._player.nombre, "s")
		_pantalla.altas._caer_aliado(_pantalla._player)   # el DoT (veneno...) puede tumbarlo
		if _pantalla.altas.derrota():
			_pantalla.final_pelea._end(false)
		else:
			_pantalla.salidas._pausa_lectura()
		return
	# AUTORREGENERACION (habilidad de desarrollo): cura un % de tu vida MAXIMA al empezar tu
	# turno. Va DESPUES del DoT (el veneno te pega igual, esto solo lo compensa un poco) pero
	# ANTES del corte por aturdido: es pasiva, y un turno perdido no la apaga. El rango es el de
	# SU ficha: cada uno tiene sus desarrollos.
	var autoreg: float = Game.desarrollos.factor_desarrollo("autorregeneracion", Game.estados_mapa.pj_de_combatant(_pantalla._player))
	if autoreg > 0.0:
		var antes: float = _pantalla._player.current_hp
		_pantalla._player.heal(_pantalla._player.max_hp * AUTORREGEN_PCT * autoreg)
		var curado: float = _pantalla._player.current_hp - antes
		if curado > 0.0:
			_pantalla._set_log("%s recupera %s de vida por su regeneración. ♻" % [_pantalla._player.nombre, Mod._n(curado)], "s")
			_pantalla._update_hp()
	if ev.stunned:
		# Aturdirte mientras CARGAS te interrumpe, igual que a los bichos (ver el mismo bloque en
		# _enemy_turn). La energia no se devuelve: el riesgo de comerte un aturdido es justo el precio
		# de una habilidad que se telegrafia.
		if _pantalla._player.charging != null:
			var interrumpida: String = _pantalla._player.charging.nombre
			_pantalla._player.charging = null
			_pantalla._player.charge_left = 0
			_pantalla.turno_mapa.ataque_enemigo.olvidar_carga(_pantalla._player)
			print("[habilidad] %s ATURDIDO: se le INTERRUMPE %s" % [_pantalla._player.nombre, interrumpida])
			_pantalla._set_log("A %s se le interrumpe %s: está %s. 💫" % [_pantalla._player.nombre, interrumpida,
				"Paralizado" if ev.paralizado else "Aturdido"], "s")
		else:
			_pantalla._set_log("%s pierde el turno: está %s. 💫" % [_pantalla._player.nombre, "Paralizado" if ev.paralizado else "Aturdido"], "s")
		_pantalla.salidas._pausa_lectura()
		return

	# ATAQUE DE CARGA en curso: este turno se va en seguir cargando; al llegar a 0, LA SUELTA SU DUEÑO.
	# Va ANTES de mirar el recitado de hechizos y de sacar los botones: mientras cargas no eliges nada,
	# que es lo que hace que la carga se pague.
	#
	# YA NO SE DISPARA SOLA. Antes, al llegar a 0, se llamaba a _usar_habilidad y el objetivo salia de
	# _target_idx, que es una variable DE PANTALLA: en multi eso era el ultimo clic del ANFITRION, no
	# el del dueño del personaje, asi que el martillazo caia donde le tocara. Ahora se pide la orden,
	# con su objetivo, igual que el disparo de un conjuro.
	#
	# El descuento y la comprobacion van SEPARADOS para que esto sea idempotente: al rehacer una pelea
	# guardada la carga vuelve en _volatil con charge_left ya a 0, y no se debe restar otra vez.
	if _pantalla._player.charging != null:
		if _pantalla._player.charge_left > 0:
			_pantalla._player.charge_left -= 1
		if _pantalla._player.charge_left > 0:
			_pantalla._set_log("%s sigue cargando %s... ⚡" % [_pantalla._player.nombre, _pantalla._player.charging.nombre], "s")
			_pantalla.submenus._ocultar_cajas()
			_pantalla.salidas._pausa_lectura()
			return
		# LISTA. 'charging' se queda puesto hasta que de verdad se suelte: es lo que hace que el estado
		# sobreviva a guardar la pelea, a un reenvio del heartbeat y a que su dueño se vaya de la pelea.
		# EN EL MAPA no se pregunta nada: el sitio se eligio al empezar a cargar y cae ahi, este quien
		# este (lo que se haya ido, se ha librado). Lo suelta esta maquina aunque el personaje sea de
		# otro humano: el sitio ya viajo sellado con la accion que empezo la carga.
		if _pantalla.turno_mapa.ataque_enemigo.tiene_carga(_pantalla._player):
			_pantalla.turno_mapa.ataque_enemigo.recuperar_carga(_pantalla._player)
			_pantalla.habilidades.municion_hab._soltar_la_carga()
			return
		_pantalla.habilidades.municion_hab._pedir_soltar_carga(_pantalla._player.charging)
		return

	# (02/12) EL IMPULSO DEL MANDOBLE: si el turno anterior no usaste ninguna del mandoble, se va.
	_pantalla.habilidades.grandes.al_empezar_turno(_pantalla._player)
	# Regen de maná POR TURNO: ya solo la del ARMA MAGICA (mejora Regeneración, KAN-95). La
	# base por Magia se quito: el maná se gana PEGANDO (_ganar_mana_golpe) y GANANDO, no por
	# dejar pasar turnos. Sin arma mágica, este turno no repone nada.
	if _pantalla._player.mp_regen_turno > 0.0:
		_pantalla._player.regen_mana(_pantalla._player.mp_regen_turno * StatsMath.MP_REGEN_TURNO_MULT
			* _pantalla._player.status_mp_regen_mult())
	_pantalla._update_hp()
	# EN EL MAPA, aqui empieza a poder andar: el turno ya se juega (ni aturdido ni cargando).
	_pantalla.turno_mapa.empezar_turno(_pantalla._player)
	# Si empieza el turno DENTRO de un charco (la Savia del trent), lo pisa (CombatTactico.charcos_empezar_turno).
	_pantalla.turno_mapa.charcos.charcos_empezar_turno(_pantalla._player)
	# Si estas casteando un hechizo, el turno va al recitado / disparo, NO a las
	# acciones normales (por diseño no puedes hacer otra cosa mientras cantas).
	if _pantalla._cast_spell != null:
		if _pantalla._cast_index < _pantalla._cast_spell.longitud():
			_pantalla.magia.canto._mostrar_test(_pantalla._cast_index)
		else:
			_pantalla.magia.disparo_magia._mostrar_disparo()
	else:
		_pedir_accion_del_turno()


# Le da el turno a quien toca: los botones aqui si el personaje es de esta pantalla, y si no, se le
# piden a su dueño. Vive aparte porque hay DOS momentos que reparten turno: el turno normal y el
# volver atras de un conjuro cancelado (ver _cancelar_casteo), que devuelve la accion sin gastar nada.
#
# MULTI (hito 5.4-C): el ATB no corre mientras se espera (estamos en WAITING_PLAYER), asi que nadie
# pierde turnos por pensar.
func _pedir_accion_del_turno() -> void:
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(_pantalla._player, 0))
	# SE LE HA CAIDO LA CONEXION y esta en su rato de cortesia (fase 5 de la BD): juega solo.
	if dueno != 0 and Net.peleas.esta_caido(dueno):
		_pantalla.salidas.turno_automatico()
		return
	if dueno != 0 and not Net.peleas.esta_en_mi_pelea(dueno, _pantalla.pelea):
		# Ya no esta en la pelea (se fue, o su pantalla dejo de espejarme): pedirle la accion
		# seria esperar para siempre. Sus personajes salen y la pelea sigue.
		_pantalla.salidas.sacar_a(dueno)
		return
	if dueno != 0:
		_pantalla.submenus._ocultar_cajas()
		_pantalla._set_log("Turno de %s. Esperando su acción..." % _pantalla._player.nombre, "a")
		# Con el RADIO que puede andar en el mapa: lo calculo yo, que tengo su Agilidad (ver
		# turno_mapa.empezar_turno, que ya lo ha dejado puesto). En la pelea de fila va a 0.
		_pantalla.espejo.peticiones_red._pedir_a_remoto(dueno, {"tipo": "accion", "idx": _pantalla._aliados.find(_pantalla._player),
			"radio": _pantalla.turno_mapa.radio_del_turno(),
			"margen": _pantalla.turno_mapa.margen_de(_pantalla._player),   # (03/12) Un paso de margen
			# Las preparaciones ya hechas: con alguna, su pantalla sigue el MISMO turno (no vuelve a andar entero).
			"preps": _pantalla._preps_turno.duplicate()})
	else:
		_mostrar_acciones()


# TRAS UNA PREPARACION (Cargar, Untar; 03/10): el turno NO acaba. Se apunta y se vuelve a pedir la accion, que ya
# sale recortada (_accion_disponible). Lo llama quien lleva la pelea, sea el personaje suyo o de un espejo.
func seguir_tras_preparacion(ab: AbilityData) -> void:
	var ruta: String = String(ab.resource_path)
	if not _pantalla._preps_turno.has(ruta):
		_pantalla._preps_turno.append(ruta)
	_pantalla._update_hp()   # los chips (la municion cargada)
	_pantalla._state = Mod.State.WAITING_PLAYER
	_pedir_accion_del_turno()


# Apila en el log los eventos del tick de estados: DoT sufrido (con iconos) y
# estados que se disipan. No hace nada si el turno no traia eventos.
func _log_tick(c: Combatant, ev: Dictionary) -> void:
	if float(ev.damage) > 0.0:
		_pantalla._set_log("%s sufre %s de daño por %s." % [c.nombre, Mod._n(float(ev.damage)), ", ".join(ev.dot)], "s")
	if float(ev.get("heal", 0.0)) > 0.0:
		_pantalla._set_log("%s recupera %s de vida por %s. ✚" % [c.nombre, Mod._n(float(ev.heal)), ", ".join(ev.get("heal_labels", []))], "s")
	if float(ev.get("mana", 0.0)) > 0.0:
		_pantalla._set_log("%s recupera %s de maná. 🔷" % [c.nombre, Mod._n(float(ev.mana))], "s")
	if float(ev.get("energia", 0.0)) > 0.0:
		_pantalla._set_log("A %s el picor le quita %s de energía. 🦟" % [c.nombre, Mod._n(float(ev.energia))], "s")
	if not (ev.expired as Array).is_empty():
		var acabados: Array = []   # dos Pegajosos que se acaban a la vez salen una vez
		for x in ev.expired:
			if not acabados.has(x):
				acabados.append(x)
		_pantalla._set_log("A %s se le %s %s." % [c.nombre, "acaba" if acabados.size() == 1 else "acaban", ", ".join(acabados)], "s")


# Muestra la barra de acciones normales (Atacar/Magia/Defender/Huir).
func _mostrar_acciones() -> void:
	_pantalla.submenus._ocultar_cajas()
	_pantalla._actions_box.visible = true
	_refresh_actions()
	# Se nombra a QUIEN le toca: con tres bloques iguales, "tu turno" no dice de quien es la
	# accion que estas eligiendo (su bloque tambien lo marca con ▶).
	_pantalla._set_log("¡Turno de %s! Elige una acción." % _pantalla._player.nombre, "a")


# Que hace cada accion. El coste de Defender NO se escribe a mano: sale de la constante.
func _ayuda_accion(id: int) -> String:
	match id:
		Mod._TAcciones.Action.ATTACK:
			return "Golpe básico con lo que lleves en las manos. No cuesta energía: la recupera, así que es lo que te permite volver a lanzar habilidades."
		Mod._TAcciones.Action.HABILIDAD:
			return "Técnicas que te dan tus armas. Cuestan energía y tienen enfriamiento."
		Mod._TAcciones.Action.MAGIC:
			return "Recitas un hechizo, frase a frase. Cuesta maná (se paga al empezar) y fallar una frase lo malogra: cuantas más frases, más potente y más te expones."
		Mod._TAcciones.Action.DEFEND:
			return "Te cubres: recibes mucho menos daño en el próximo golpe y entrenas Resistencia. Cuesta %.0f de energía." % Mod._TSalidas.DEFEND_ENERGY_COST
		Mod._TAcciones.Action.OBJETO:
			return "Una poción, para ti o para quien elijas del grupo. Empieza a curar en este mismo turno, pero el resto llega poco a poco: te toca aguantar mientras hace efecto."
		Mod._TAcciones.Action.FLEE:
			if _pantalla._player != null and _pantalla._player.enroscado():
				return "Forcejeas para que te suelte y cedes el turno: un %d%% de las veces te sueltas." % roundi(
					CombatTactico._TAgarres.PROB_SOLTARSE * 100.0)
			if _huir_es_pasar():
				return "Te quedas donde has andado y cedes el turno. Recuperas algo de energía, menos que atacando. Pegado al borde de la arena, este botón se convierte en Huir."
			return "Abandonas el combate. Te llevas lo que ya tengas, pero el enemigo sigue vivo."
	return ""


# Habilita/inhabilita cada accion segun disponibilidad (en tu turno). Cada boton explica QUE
# HACE; si esta bloqueado, el motivo va DELANTE (y no en lugar de) la explicacion.
func _refresh_actions() -> void:
	for id in _pantalla._action_buttons:
		var disponible: bool = _accion_disponible(id)
		_pantalla._action_buttons[id].disabled = not disponible
		var ayuda: String = _ayuda_accion(id)
		var motivo: String = "" if disponible else _motivo_bloqueo(id)
		_pantalla._action_buttons[id].tooltip_text = ayuda if motivo == "" else "⛔ %s\n\n%s" % [motivo, ayuda]
	# EL BASICO SE CONVIERTE EN "PASAR" MIENTRAS ESTES ENRAIZADO. No es un adorno: es lo que evita
	# que te quedes SIN NINGUNA JUGADA. Antes del Enraizado, Atacar estaba siempre disponible y hacia
	# de suelo; en cuanto se lo quitas, un personaje sin hechizos, sin objetos y sin energia se queda
	# solo con Huir. Y es peor de lo que parece, porque la energia se recupera ATACANDO: enraizado te
	# corta justo lo que necesitas para poder Defender, asi que no puedes ni salir del apuro solo.
	# EN EL MAPA NO: ahi el sexto boton ya es "Pasar" siempre (ver _huir_es_pasar), asi que Atacar solo
	# pega o se apaga. Que Atacar se convirtiera en ceder el turno hacia que lo perdieras sin querer.
	if _pantalla._action_buttons.has(Mod._TAcciones.Action.ATTACK):
		_pantalla._action_buttons[Mod._TAcciones.Action.ATTACK].text ="Atacar"
	if _pantalla._action_buttons.has(Mod._TAcciones.Action.FLEE):
		_pantalla._action_buttons[Mod._TAcciones.Action.FLEE].text = "Pasar" if _huir_es_pasar() else "Huir"
	if _boton_detalle != null and is_instance_valid(_boton_detalle):
		_boton_detalle.disabled = not _pantalla.figuras._puedo_inspeccionar()


func _motivo_bloqueo(id: int) -> String:
	# ENROSCADO (el ciempies, solo en el mapa): manda sobre todo lo demas, solo te queda pasar.
	if _pantalla._player != null and _pantalla._player.enroscado() and id != Mod._TAcciones.Action.FLEE:
		return "Te tienen enroscado: solo puedes forcejear (Pasar)"
	# El Silencio manda sobre el otro motivo: si estas silenciado, da igual que tengas hechizos.
	if _pantalla._player != null and _pantalla._player.silenciado() and (id == Mod._TAcciones.Action.MAGIC or id == Mod._TAcciones.Action.HABILIDAD):
		return "Estás silenciado"
	# Y el Enraizado igual, pero al reves: te corta el brazo, no la boca. El BASICO no se bloquea
	# nunca -- se convierte en "Pasar" (ver _refresh_actions), que es lo que garantiza que siempre
	# tengas una jugada.
	if _pantalla._player != null and _pantalla._player.pringado() and id == Mod._TAcciones.Action.OBJETO:
		return "Estás pringado: no puedes usar objetos"
	if not _pantalla._preps_turno.is_empty() and id in [Mod._TAcciones.Action.MAGIC, Mod._TAcciones.Action.OBJETO, Mod._TAcciones.Action.HABILIDAD]:
		return "Ya te has preparado este turno: te quedan el básico, Defender, Pasar o la otra preparación"
	if id == Mod._TAcciones.Action.ATTACK and _objetivo_fuera_de_alcance():
		var prov: Combatant = _pantalla.objetivos.provocador_mio(_pantalla._player)
		if prov != null:
			return "Provocado por %s: tu golpe solo puede ir a por él, y no llegas. Acércate" % prov.nombre
		if _pantalla.turno_mapa.disparos.tapado_por_pared(_pantalla._player, _pantalla._objetivo()):
			return "Sin línea de tiro: muévete"
		if not _pantalla.turno_mapa.disparos.llega_a_alguno(_pantalla._player):
			return "No tienes a ningún enemigo a tu alcance: acércate andando"
		return "Fuera de alcance: acércate o elige a otro"
	match id:
		Mod._TAcciones.Action.MAGIC: return "No tienes hechizos equipados"
		Mod._TAcciones.Action.DEFEND: return "Sin energía (el ataque básico la recupera)"
		Mod._TAcciones.Action.HABILIDAD: return "Tu equipo no aporta habilidades"
		Mod._TAcciones.Action.OBJETO: return "No tienes objetos"
	return ""


# ¿El boton de Atacar es ahora mismo un "Pasar"? UN SOLO SITIO lo decide, y lo miran los tres que
# tienen que estar de acuerdo: el rotulo del boton, su tooltip y lo que hace al pulsarlo. Con la
# condicion escrita tres veces, cambiarla en dos de los tres deja un boton que dice una cosa y hace
# otra -- y eso no da ningun error.
# EN EL MAPA el enraizado ya no te quita golpear (29/09, decision del usuario): solo te clava en el sitio
# (CombatTactico no te deja andar) y pegas con lo que llegue desde ahi; lo que no llega sale en gris, y para
# ceder el turno esta el boton de Pasar.


# EN EL MAPA, ¿el sexto boton (el de Huir) es ahora un "Pasar"? Lo es salvo pegado al muro de la
# arena, que es donde se huye. Es el SUELO del menu en el mapa: sin el, un personaje sin energia ni
# hechizos lejos de todos se quedaria sin ninguna jugada. Antes hacia de suelo Atacar convertido en
# "Esperar", y se perdian turnos sin querer (lo pidio cambiar el usuario el 24/09). Lo miran los
# mismos tres que _pasa_el_turno: el rotulo, su tooltip y lo que hace al pulsarlo.
func _huir_es_pasar() -> bool:
	# Enroscado tampoco se huye, aunque estes en el borde: te tienen agarrado.
	return _pantalla._player != null and (not _pantalla.turno_mapa.en_el_borde() or _pantalla._player.enroscado())


# EN EL MAPA, ¿tu objetivo elegido esta fuera de tu alcance? (con nadie a tiro, tambien)
func _objetivo_fuera_de_alcance() -> bool:
	return _pantalla._player != null and not _pantalla.turno_mapa.llega(_pantalla._player, _pantalla._objetivo())


func _accion_disponible(id: int) -> bool:
	# ENROSCADO (el Enrosque del ciempies, 29/09): "como no puedes atacar con el que esta enroscado", solo pasar.
	if _pantalla._player != null and _pantalla._player.enroscado() and id != Mod._TAcciones.Action.FLEE:
		return false
	# TRAS UNA PREPARACION (Cargar, Untar): ni magia ni objetos, y de Habilidades solo la otra preparacion.
	if not _pantalla._preps_turno.is_empty():
		if id == Mod._TAcciones.Action.MAGIC or id == Mod._TAcciones.Action.OBJETO:
			return false
		if id == Mod._TAcciones.Action.HABILIDAD:
			return _pantalla._queda_preparacion() and not _pantalla._player.silenciado()
	match id:
		# En la fila, SIEMPRE disponible: es el suelo del menu. Enraizado no lo desactiva, lo convierte
		# en "Pasar" (ver _refresh_actions y _accion_atacar). En el mapa el suelo es el sexto boton
		# (_huir_es_pasar), asi que Atacar se apaga enraizado o sin llegar a tu objetivo.
		Mod._TAcciones.Action.ATTACK: return not _objetivo_fuera_de_alcance()
		Mod._TAcciones.Action.DEFEND: return _pantalla._player.has_energy(Mod._TSalidas.DEFEND_ENERGY_COST)   # Defender cuesta energia
		Mod._TAcciones.Action.FLEE: return true
		# El SILENCIO corta las dos jugadas, no el turno: te quedan atacar, Defender, objeto y huir.
		Mod._TAcciones.Action.MAGIC: return _hay_hechizos() and not _pantalla._player.silenciado()
		# is_empty() ya NO sirve: abilities_combate mide siempre MAX_HABILIDADES y los huecos vacios
		# van como null, asi que un array de cuatro nulls "no esta vacio" y el boton se habilitaba
		# para abrir un submenu sin nada dentro.
		Mod._TAcciones.Action.HABILIDAD: return _tiene_alguna_habilidad() \
			and not _pantalla._player.silenciado()
		Mod._TAcciones.Action.OBJETO: return Game.consumo.consumibles_total() > 0 and not _pantalla._player.pringado()
	return false


# ¿Lleva puesta alguna habilidad? Los huecos vacios de abilities_combate son null (ver
# Game.saber.habilidades_con_huecos), asi que hay que mirar el contenido, no el tamaño.
func _tiene_alguna_habilidad() -> bool:
	for ab in _pantalla._player.abilities_combate:
		if ab != null:
			return true
	return false


# ¿El jugador tiene hechizos equipados? (KAN-56)
func _hay_hechizos() -> bool:
	return _pantalla._player != null and _pantalla._player.spells.size() > 0


# Oculta la barra tras elegir y consume una "accion lenta" si entraste agotado.
func _fin_de_eleccion() -> void:
	_pantalla.habilidades.tiro.fijar_quieto(_pantalla._player)   # (03/12) PLANTADO: lo que no pasa por Atacar ni por una habilidad (Defender, Pasar...)
	_pantalla.submenus._ocultar_cajas()
	# Los tiros de municion que gasto una habilidad (arco, ballesta): a donde fue cada uno (ver cerrar_tiros_hab).
	if not _pantalla._espejo:
		_pantalla.habilidades.municion_hab.cerrar_tiros_hab()
	# LO QUE HA ANDADO este turno pasa por encima de algun charco (la Savia del trent)? Solo quien lleva la pelea.
	if not _pantalla._espejo:
		_pantalla.turno_mapa.charcos.charcos_tras_andar(_pantalla._player)
		_pantalla.magia.nodos_magia.fortaleza.fin_turno(_pantalla._player)   # (10/12) el Aguante del campo, o fuera pierde la fuerza
		_pantalla.pasivas_golpe._aura_fria(_pantalla._player)
	if _pantalla._slow_actions_left > 0:
		_pantalla._slow_actions_left -= 1
	# Los CHIPS se repintan aqui, al cerrar CUALQUIER accion, y no solo cuando cambia la vida.
	# Colgaban de _update_hp, asi que todo lo que no hace daño no los tocaba: echabas un Grito de
	# aliento (Fortaleza a todo el grupo) o un Filo emponzoñado y no aparecia nada, porque nadie
	# habia perdido un solo punto de vida. Este es el sitio por el que pasan TODAS las acciones.
	_pantalla._update_hp()
