# ============================================================
# LOS GOLPES EN EL MAPA: elegir golpe, su estilo, el tick de ataque, la zona y los enemigos a tiro
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/player/player.gd")

var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# Cuanto llevas MANTENIENDO el boton de atacar. -1 = este mantenido ya se gasto (o ya entraste en
# combate con el flanco), asi que hay que soltar y volver a pulsar. Ver _tick_ataque.
var _atk_hold: float = 0.0


func _elegir_golpe() -> int:
	var m = Game.equipped_main
	if m is WeaponData and bool(m.dos_manos):
		return 2
	if Game.equipped_off is WeaponData:
		_jug._ultima_mano_golpe = 1 - _jug._ultima_mano_golpe
		return _jug._ultima_mano_golpe
	return 0


# CON QUE SUENA el espadazo del mapa: el gesto del arma de la mano que pega, por la MISMA tabla
# (CombatFX.FX_ARMA) con la que se decide dentro del combate. Sin arma, MELEE -- el puñetazo.
#
# Se mira _golpe_variante porque en dual las dos manos pueden llevar armas distintas: el golpe de
# la izquierda tiene que sonar a lo que hay en la izquierda.
func _estilo_del_golpe() -> int:
	var arma = Game.equipped_off if _jug._golpe_variante == 1 else Game.equipped_main
	if not (arma is WeaponData):
		return CombatFX.Estilo.MELEE
	return int(CombatFX.FX_ARMA.get(int(arma.tipo), CombatFX.Estilo.MELEE))


func _tick_ataque(delta: float) -> void:
	var atk: bool = Input.is_action_pressed(&"atacar")
	_jug.casteo_jug._tick_conjuro_cargado()
	# Mientras recitas, el boton no hace nada mas: las frases se tocan en la banda de abajo.
	if is_instance_valid(_jug._casteo):
		_jug._attack_was = atk
		_atk_hold = 0.0
		_jug._golpe_diferido = false
		return
	if atk and not _jug._attack_was:
		_atk_hold = 0.0
		# El golpe NO se resuelve aqui: sale el espadazo y se pega cuando el filo llega (ver
		# _golpe_pendiente). Solo se mira si hay alguien delante para saber si la pulsacion va a por
		# alguien o se queda en el buffer esperando a que alguien entre.
		if not _enemigos_a_tiro().is_empty():
			_arrancar_golpe()
			_jug._golpe_pendiente = true
			_atk_hold = -1.0   # va a por alguien: este mantenido no cuenta
		elif _jug.casteo_jug._mantener_recita():
			# Puede ser un TOQUE o el principio de un recitado: todavia no se sabe, asi que no sale
			# el bastonazo. Sale al soltar (toque) o no sale (recitado). Ver _golpe_diferido.
			_jug._golpe_diferido = true
			_jug._atk_buffer = Mod.ATK_BUFFER
		else:
			_arrancar_golpe()
			_jug._atk_buffer = Mod.ATK_BUFFER
	elif atk and _atk_hold >= 0.0:
		_atk_hold += delta
		if _atk_hold >= Mod.CASTEO_MANTENER:
			_atk_hold = -1.0   # un canto por pulsacion: hay que soltar y volver a mantener
			var diferido: bool = _jug._golpe_diferido
			_jug._golpe_diferido = false
			_jug._atk_buffer = 0.0   # recitar no deja un espadazo esperando
			var deshace: bool = Game.conjuros.conjuro_cargado() != null
			_jug.casteo_jug._abrir_casteo()
			# No se ha podido abrir: el golpe que se guardaba sale ahora, al aire, para que el boton no parezca muerto.
			if diferido and not deshace and not is_instance_valid(_jug._casteo):
				_arrancar_golpe()
	if not atk:
		if _jug._golpe_diferido:
			# Era un TOQUE: ahora si, el espadazo. Y el buffer cuenta desde aqui, como si acabaras de pulsar.
			_jug._golpe_diferido = false
			_arrancar_golpe()
			if not _enemigos_a_tiro().is_empty():
				_jug._golpe_pendiente = true
				_jug._atk_buffer = 0.0
			else:
				_jug._atk_buffer = Mod.ATK_BUFFER
				# Toque corto a distancia de CONJURO: no ha llegado el espadazo, pero algo se puede
				# hacer. Se dice, que si no el boton esta encendido y parece que no responde.
				if Game.consumo.lleva_arma_magica(Game.grupo.lider()) and not _enemigos_a_tiro(Mod.RANGO_CASTEO).is_empty():
					_jug._toast("Está demasiado lejos: mantén pulsado para recitar un hechizo.")
		_atk_hold = 0.0
	# El ESPACIO que no encontro a nadie se RECUERDA y se reintenta (ver ATK_BUFFER). Ojo: esto corre
	# tambien mientras mantienes, y es lo que quieres — si el bicho llega hasta ti a mitad del
	# mantenido, le pegas y el canto no llega a abrirse.
	# Con el golpe DIFERIDO (manteniendo con baston) el buffer no caduca: la intencion de pegar sigue
	# ahi mientras no sueltes, y es lo que mantiene vivo el contra (quiere_atacarme) durante el mantenido.
	if not (atk and not _jug._attack_was) and _jug._atk_buffer > 0.0:
		if not _jug._golpe_diferido:
			_jug._atk_buffer -= delta
		if not _enemigos_a_tiro().is_empty():
			# Alguien ha entrado a tiro con el espacio recordado. Si el espadazo aun no ha llegado, este
			# mismo lo alcanza; si ya paso (o nunca salio, por diferido), sale uno nuevo. En los dos
			# casos pega al contactar.
			# Solo sale un espadazo NUEVO si no hay ninguno en el aire. Antes la condicion era
			# "_golpe_sfx_t < 0.0", o sea "ya ha pasado el momento de pegar"; ahora ese momento es el
			# FINAL del gesto, asi que un golpe al que solo le falta la segunda mitad todavia sirve y
			# rearrancarlo solo conseguia cortar la animacion por la mitad.
			if _jug._golpe_t <= 0.0 or _jug._golpe_diferido:
				_arrancar_golpe()
			_jug._golpe_diferido = false
			_jug._golpe_pendiente = true
			_jug._atk_buffer = 0.0
			_atk_hold = -1.0
	_jug._attack_was = atk


# Arranca el ESPADAZO del mapa: la animacion, la red y el reloj del instante en que el filo llega.
#
# EL ESPADAZO SE VE Y SE OYE AUNQUE NO ACIERTE, y ese es justo el caso que importa: golpear al aire es
# lo que el jugador necesita distinguir de "el boton no ha respondido". Pero NO suena al pulsar: ahi
# el brazo apenas se echa hacia atras. Se apunta CUANDO tiene que sonar y lo suelta el reloj de
# _actualizar_animacion.
#
# DOS RELOJES, NO UNO: _golpe_sfx_t es el fotograma en que el arma contacta (suena) y _golpe_t es el
# final del gesto (se resuelve el golpe y se entra en combate). Iban juntos y eran cosas distintas.
func _arrancar_golpe() -> void:
	_jug._golpe_variante = _elegir_golpe()
	_jug._golpe_t = Mod.DUR_GOLPE_2M if _jug._golpe_variante == 2 else Mod.DUR_GOLPE
	# CON ARCO O BALLESTA el gesto es su disparo (MunecoJugador lo cambia) y la flecha sale cuando SUELTA: se
	# acaba ahi, no a los 0,8 s del hachazo.
	if Game.consumo.lleva_arma_distancia(Game.grupo.lider()):
		var ballesta: bool = Game.equipped_main is WeaponData \
			and int((Game.equipped_main as WeaponData).tipo) == WeaponData.Tipo.BALLESTA
		_jug._golpe_t = PoseDistancia.SUELTA_BALLESTA if ballesta else PoseDistancia.SUELTA_ARCO
	_jug._golpe_seq = (_jug._golpe_seq + 1) & 0xFF   # que los demas vean el espadazo (ver _pose_red)
	_jug._golpe_sfx_t = _jug._golpe_t * (Mod.CONTACTO_GOLPE_2M if _jug._golpe_variante == 2 else Mod.CONTACTO_GOLPE)


# Busca un enemigo VIVO en la zona del espadazo; si lo hay, inicia el combate con NUESTRA iniciativa.
#
# SE LLAMA AL TERMINAR EL GESTO (ver _actualizar_animacion), asi que esta busqueda es la del ULTIMO
# fotograma: el bicho que se aparto durante tu arco NO entra en combate. 'golpe_restante' es lo que
# le queda a la animacion (0 en el caso normal: ya no queda nada que esperar y la pelea abre en el
# acto); se conserva por si algun dia vuelve a hacer falta pegar a media animacion.
func _try_attack(golpe_restante: float = -1.0) -> bool:
	if golpe_restante < 0.0:
		golpe_restante = _jug._golpe_t
	var candidatos: Array = _enemigos_a_tiro()
	# CON ARCO O BALLESTA (02/10): sale un disparo hacia el mas cercano y la pelea se abre CUANDO LE LLEGA, igual
	# que el conjuro. Empiezas lejos, que es justo la gracia.
	if Game.consumo.lleva_arma_distancia(Game.grupo.lider()):
		for par in candidatos:
			if par[1].has_method("atacado_por_jugador"):
				_jug.casteo_jug._disparar_en_mapa(par[1])
				return true
		return false
	for par in candidatos:
		var e = par[1]
		if not e.has_method("atacado_por_jugador"):
			continue
		# El resultado MANDA. Antes esto era `e.atacado_por_jugador(); return true`, o sea que la
		# pulsacion se daba por gastada aunque el otro lado no hubiera hecho NADA (el caso tipico: un
		# espejo que se niega). Y como se salia del bucle, ni se probaba el siguiente: por eso "entrar
		# en una pelea ya empezada" obligaba a recolocarse y repulsar hasta acertar.
		#
		# _golpe_t: lo que queda del espadazo en el mapa. El bicho se paraliza ese rato antes de que
		# la pantalla de combate se lleve la escena -- antes se cortaba el mismo fotograma y el
		# espadazo (que YA se planta y dura lo suyo, ver _tick_ataque) no se llegaba a ver nunca.
		if bool(e.atacado_por_jugador(golpe_restante)):
			return true
	# Habia bichos a tiro pero ninguno ha admitido la pelea: decirlo. Callarse era lo que dejaba al
	# jugador pensando que estaba mal colocado.
	if not candidatos.is_empty():
		_jug._avisar_no_puedo_entrar()
	return false


# Los enemigos a los que PODRIA pegar ahora mismo, ORDENADOS del mas cercano al mas lejano, como
# [hueco, nodo]. El orden importa: antes se cogia el primero de get_nodes_in_group("enemy"), que va en
# un orden arbitrario, asi que con 2-5 bichos apelotonados (o sea, en cualquier pelea) le pegabas al
# que no querias.
# 'alcance' = de centro a centro, como attack_range (el filtro real es el HUECO, que le resta los
# dos medios cuerpos). Se le pasa otro numero para el CANTO, que llega mucho mas lejos que un
# espadazo: el filtro (hueco + cono + pared) tiene que ser el mismo, solo cambia la distancia.
func _enemigos_a_tiro(alcance: float = -1.0) -> Array:
	if alcance <= 0.0:
		# Con arco o ballesta, "a tiro" es su ALCANCE (en hueco, como en la pelea), con el mismo cono y la misma
		# pared que el conjuro. Sin eso, el boton se encenderia a distancia de espadazo.
		if Game.consumo.lleva_arma_distancia(Game.grupo.lider()):
			return _enemigos_a_tiro(_jug.casteo_jug._rango_disparo())
		return _enemigos_en_zona_golpe()
	var rango: float = alcance
	var out: Array = []
	for e in PisoVivo.nodos_de(_jug, &"enemy"):
		if not is_instance_valid(e):
			continue
		var to_e: Vector2 = e.global_position - _jug.global_position
		var dist: float = to_e.length()
		if dist <= 0.01:
			continue
		# El alcance se mide por el HUECO entre los dos cuerpos, no entre sus centros: dos
		# cuadrados de 32x32 tocandose POR LA ESQUINA tienen los centros a 45.2 px, o sea mas
		# de lo que era attack_range (44) -> estabas pegado al slime y no podias pegarle. Con un elite
		# (1.6x de tamaño) la esquina son ~59 px: era intocable en diagonal. Ver enemy.hueco_hasta().
		var hueco: float = _jug.interaccion._hueco_hasta(e)
		# 'rango' es de CENTRO A CENTRO y 'hueco' es entre cuerpos, asi que hay que descontar los dos
		# medios cuerpos para poder compararlos. Sale de la caja y no de un 32 escrito a mano
		# como estaba: escrito a mano, el dia que cambie el cuerpo del jugador este filtro se queda
		# con el numero viejo y el alcance del espadazo se desplaza sin que nadie lo pida.
		if hueco > rango - (PoseJugador.CAJA_CUERPO.size.x * 0.5 + Cuerpos.MEDIO_BASE):
			continue
		# El CONO sigue mandando: atacar exige mirar al bicho, es una accion deliberada.
		if absf(_jug._facing.angle_to(to_e / dist)) > deg_to_rad(_jug.attack_half_angle_deg):
			continue
		# PARED EN MEDIO. Con los 12 px de hueco de antes daba igual; con 68 es de lo mas normal tener
		# un muro entre los dos, y encender el boton ahi seria prometer una pelea que no existe.
		# Va el ULTIMO porque es lo unico que cuesta (un rayo): el hueco y el cono ya han descartado a
		# casi todos. Y solo se pregunta FUERA del cuerpo a cuerpo de siempre: si el bicho esta
		# encima, se acepta sin rayo — asi el alcance nuevo es el unico que paga la comprobacion y no
		# hay forma de que un corte raro del rayo estropee lo que hoy ya funciona.
		if hueco > Mod.HUECO_CUERPO_A_CUERPO and not _jug.huida_ruido._vision_libre(e.global_position):
			continue
		out.append([hueco, e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out


# El ESPADAZO: los que tocan la zona de delante (zona_golpe), ordenados del mas cercano a la punta del
# filo al mas lejano. Formato [hueco, nodo] como el de _enemigos_a_tiro. La pared en medio sigue
# mandando, igual que antes, salvo con el bicho encima.
func _enemigos_en_zona_golpe() -> Array:
	var zona: Rect2 = _jug.zona_golpe()
	var punta: Vector2 = zona.get_center()
	var out: Array = []
	for e in PisoVivo.nodos_de(_jug, &"enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if Cuerpos.hueco_entre(zona, Cuerpos.caja_de(e)) > 0.0:
			continue
		var hueco: float = _jug.interaccion._hueco_hasta(e)
		if hueco > Mod.HUECO_CUERPO_A_CUERPO and not _jug.huida_ruido._vision_libre(e.global_position):
			continue
		out.append([punta.distance_to((e as Node2D).global_position), e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out
