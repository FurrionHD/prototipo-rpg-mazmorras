# ============================================================
# PERSEGUIR Y EMBESTIR: la caza, aliados en contacto, embestidas, su sonido, golpe y cierre
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const _RemotoJugador = preload("res://scripts/actors/player/remote_player.gd")   # los umbrales de oido
const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


func _chase(delta: float) -> void:
	if _bicho._objetivo == null or not is_instance_valid(_bicho._objetivo):
		_bicho._state = Mod.State.RETURN
		return
	var to_p: Vector2 = _bicho._objetivo.global_position - _bicho.global_position
	var dist: float = to_p.length()

	if dist > _bicho.lose_range:
		# Antes de rendirse mira si le queda ALGUIEN del grupo cerca: el que perseguia se le ha ido,
		# pero puede tener a un companero al lado. Rendirse teniendo a uno pegado era absurdo.
		var otro: Node2D = _bicho.deteccion._aliado_mas_cercano()
		if otro != null and _bicho.global_position.distance_to(otro.global_position) <= _bicho.lose_range:
			_bicho._objetivo = otro
			to_p = _bicho._objetivo.global_position - _bicho.global_position
			dist = to_p.length()
		else:
			_bicho._state = Mod.State.RETURN  # te perdio, vuelve a su sitio
			_bicho.velocity = Vector2.ZERO
			_bicho._cancelar_aviso()
			return

	if dist > 0.01:
		_bicho._facing = to_p / dist  # mira a su presa

	# INTERCEPCION: se mira a TODO el grupo, no solo a la presa fijada. Antes solo contaba _objetivo,
	# asi que un bicho que te habia fichado a TI se paseaba por encima de tus companeros sin
	# engancharse: podias tener a uno pegado al morro y no pasaba nada hasta que te alcanzaba a ti.
	# Ahora el que se cruza en su camino se lo come, que es para lo que sirve ir en grupo.
	var presa: Node2D = _aliado_a_tiro()
	if _bicho._embiste_espera > 0.0:
		_bicho._embiste_espera -= delta   # descansando tras fallar una carga: persigue pero no monta otra
	if presa != null and _bicho._embiste_espera <= 0.0:
		# A tiro: se PLANTA y avisa. Ojo: a partir de aqui NO se cancela aunque te salgas del rango
		# (eso es lo que hacia que huyendo no te enganchara nunca). El aviso va hasta el final y
		# termina en EMBESTIDA. Si el grupo va agotado, carga sin avisar (aviso = 0).
		_bicho.velocity = Vector2.ZERO
		if _bicho._windup_timer < 0.0:
			_bicho._windup_timer = 0.0 if _bicho._player_exhausted() else _bicho.attack_windup
		_bicho._winding = true
		_bicho._facing = (presa.global_position - _bicho.global_position).normalized()
		_bicho._windup_timer -= delta
		if _bicho._windup_timer <= 0.0:
			_lanzar_embestida(presa)
	elif _bicho._winding:
		# Ya estaba comprometido con el aviso: lo termina aunque te hayas salido del rango.
		_bicho.velocity = Vector2.ZERO
		_bicho._windup_timer -= delta
		if _bicho._windup_timer <= 0.0:
			_lanzar_embestida(_bicho._objetivo)
	else:
		# Aun lejos: a por ti. Perseguir NO va a la velocidad de merodear (ver chase_speed_mult).
		# Y si hay pared en el camino, la BORDEA sin frenar (ver _direccion_esquivando): antes iba
		# derecho, se empotraba, y solo se despegaba tras casi un segundo pegado a la roca.
		_bicho.esquivar._vigilar_orbita(delta, dist)
		_bicho.velocity = _bicho.esquivar._direccion_esquivando(to_p) * _bicho._chase_speed()


# El miembro del grupo que tiene A TIRO ahora mismo (dentro del margen de ataque), o null. Mira a
# TODOS: cualquiera que se le ponga a huevo vale, no solo al que venia persiguiendo.
func _aliado_en_contacto() -> Node2D:
	var mia: Rect2 = Cuerpos.caja_de(_bicho)   # una vez, no una por miembro (= hueco_hasta)
	for n in _bicho.deteccion._aliados():
		if Cuerpos.hueco_entre(mia, Cuerpos.caja_de(n)) <= Mod.CONTACTO:
			return n
	return null


# ¿La pelea que estoy a punto de abrir es en realidad un CONTRA suyo? Lo es si 'quien' tenia la
# intencion de atacarme puesta (su buffer de ESPACIO) y me estaba mirando.
#
# Existe porque quien inicia se lleva media barra de ATB (combat.INICIATIVA_VENTAJA), y sin esto eso
# se decidia por el ORDEN DE FRAME: si mi _physics_process corria antes que el suyo, la iniciativa era
# mia aunque el hubiera pulsado a tiempo. Golpear una embestida tiene que premiar leer el
# telegrafiado, no ganar una carrera invisible. Solo el jugador contesta a esto: un companero (NPC)
# no tiene intencion propia y devuelve false por no tener el metodo.
func _es_contra(quien: Node2D) -> bool:
	if quien == null or not is_instance_valid(quien):
		return false
	if not quien.has_method("quiere_atacarme"):
		return false
	return bool(quien.quiere_atacarme(_bicho))


func _aliado_a_tiro() -> Node2D:
	var margen: float = _bicho.margen_ataque()
	var best: Node2D = null
	var mejor: float = INF
	# Mi caja UNA vez, no una por miembro del grupo (= hueco_hasta(n), optimizacion 1B, 16/10).
	var mia: Rect2 = Cuerpos.caja_de(_bicho)
	for n in _bicho.deteccion._aliados():
		var h: float = Cuerpos.hueco_entre(mia, Cuerpos.caja_de(n))
		if h <= margen and h < mejor:
			mejor = h
			best = n
	return best


# Arranca la carga: FIJA la direccion hacia donde esta la presa AHORA y se lanza. No se corrige por
# el camino a proposito: esa es justo la ventana para esquivarla.
func _lanzar_embestida(hacia: Node2D) -> void:
	_bicho._winding = false
	_bicho._windup_timer = -1.0
	var dir: Vector2 = _bicho._facing
	if hacia != null and is_instance_valid(hacia):
		var d: Vector2 = hacia.global_position - _bicho.global_position
		if d.length() > 0.01:
			dir = d.normalized()
	_bicho._embiste_dir = dir
	# CONTRA QUIEN va. Si el aviso termino sin presa (te saliste del rango a mitad), se queda con el
	# que venia persiguiendo: el golpe sale igual, es un golpe comprometido.
	_bicho._embiste_presa = hacia if (hacia != null and is_instance_valid(hacia)) else _bicho._objetivo
	# EL GESTO DURA LO QUE DURA SU DIBUJO. Se mide aqui y no al vuelo porque la direccion queda
	# comprometida en este mismo instante: la animacion que se va a ver ya esta decidida.
	_bicho._embiste_dur = _bicho._dur_anim(SpritesEnemigo.animacion(_bicho._embiste_dir, true, false))
	_bicho._embiste_t = _bicho._embiste_dur
	_bicho._embiste_sfx_t = _bicho._embiste_dur * Mod.CONTACTO_EMBESTIDA
	# Un rodeo a medias pisa la velocidad en _physics_process y torceria la carga recien lanzada.
	_bicho._bordeo = Vector2.ZERO
	_bicho._bordeo_t = 0.0
	_bicho._state = Mod.State.EMBESTIDA


func _embestida(delta: float) -> void:
	_bicho._embiste_t -= delta
	# EL PORRAZO, EN EL FOTOGRAMA EN QUE EL ARMA CONTACTA -- acierte o falle, igual que tu espadazo.
	# Antes sonaba al conectar, que con el sprite ya congelado en su ultimo fotograma se oia como si
	# el ruido llegara DESPUES del ataque (playtest: "el sonido no suena al atacar sino al acabar").
	var contacta: bool = false
	if _bicho._embiste_sfx_t >= 0.0:
		_bicho._embiste_sfx_t -= delta
		contacta = _bicho._embiste_sfx_t < 0.0
		if contacta:
			_sonar_embestida()
			# Y AHI SE MIRA SI TE HA DADO (08/10, playtest: "si me golpea me ha golpeado; si me llega a hacer contacto no
			# hace falta que termine la animacion"). Una sola vez, en el porrazo: si en ese fotograma no te alcanza, ha
			# fallado y el resto del gesto es solo la recuperacion.
			if _golpe_alcanza():
				return
	# EL DESPLAZAMIENTO VA DENTRO DEL GESTO, Y ANTES DEL GOLPE. Es el tramo que va del primer fotograma
	# al de contacto: el avance es lo que LLEVA el golpe hasta ti. Estuvo un rato al final del gesto y
	# se veia justo al reves -- el bicho atacaba al aire en el sitio y DESPUES se deslizaba hasta ti
	# ("se supone que el desplazamiento es durante la animacion del ataque, no despues"). De ahi hasta
	# el ultimo fotograma se queda plantado: eso es la recuperacion.
	#
	# Y FRENA EN SECO AL ALCANZARTE, aunque le quede tramo: si no, con el gesto lento (el avance dura
	# el 55 % del gesto, no 0,35 s) se te pasaria de largo y el golpe caeria a tu espalda.
	var alcanzada: bool = _bicho._embiste_presa != null and is_instance_valid(_bicho._embiste_presa) \
		and _bicho.hueco_hasta(_bicho._embiste_presa) <= Mod.CONTACTO
	if _bicho._embiste_sfx_t > 0.0 and not alcanzada:
		_bicho.velocity = _bicho._embiste_dir * _bicho._chase_speed() * Mod.EMBESTIDA_VEL_MULT
	else:
		_bicho.velocity = Vector2.ZERO
	if _bicho._embiste_t <= 0.0:
		_cerrar_embestida()


# EL SONIDO de embestir, con su golpe de siempre (EnemyData.fx_basico): el minotauro embiste con su
# cornada y la rata con su mordisco.
func _sonar_embestida() -> void:
	if _bicho.data == null:
		return
	# EL CONTADOR, antes y fuera del filtro de oido: lo que se cuenta es que HA ATACADO, se oiga aqui
	# o no. Viaja en el tick (estado_visual_red) y es lo que hace sonar al espejo en los demas PCs.
	# Sin el, con el piso en un trabajador (que no tiene audio) las embestidas eran mudas para todos
	# los humanos (playtest del 15/09).
	_bicho._embiste_seq = (_bicho._embiste_seq + 1) & 0xFFFF
	# POR DISTANCIA A MI JUGADOR, con los umbrales del espadazo de otro jugador: quien simula el piso
	# lleva a TODOS los enemigos, y sin esto oia a volumen de lleno cada embestida contra su compañero,
	# en la otra punta del piso ("estoy lejos de mi compa y escucho los golpes de los enemigos").
	var peso: float = _RemotoJugador.peso_de_oido(_bicho)
	if peso > 0.0:
		Sonido.golpe("", _bicho.data.fx_basico if _bicho.data.fx_basico >= 0 else CombatFX.Estilo.MELEE, peso)


# EL PORRAZO: se mira el hitbox UNA sola vez, en el fotograma en que el golpe contacta (CONTACTO_EMBESTIDA). Historia:
#  - Hasta el 20/09 se miraba CADA fotograma de la carga y bastaba un roce para meterte en combate huyendo.
#  - Del 20/09 al 08/10 se miraba al ACABAR el gesto: justo, pero tarde. Seguias andando el resto de la animacion (y
#    lo que tardaba en llegar por la red) y entrabas fuera de la zona ("tarda mucho en detectar que me ha golpeado").
#  - Ahora, en el porrazo: el mismo instante en que suena. Apartarse antes sigue sirviendo para esquivar.
# true = ha dado y la pelea ya esta pedida (el gesto se cierra aqui mismo).
#
# Contacto = cuerpos TOCANDOSE (con la holgura de CONTACTO, que los cuerpos que colisionan nunca llegan a solaparse), o
# dentro de la zona de DELANTE: un golpe tiene que llegar un palmo antes que el cuerpo, o se lee como un empujon. Y
# GOLPEA A QUIEN TENGA DELANTE, sea o no el que venia fijando ("si no le da al que eligio al principio no entra en
# combate, asi que mal").
func _golpe_alcanza() -> bool:
	var zona: Rect2 = _bicho.zona_embestida()
	for n in _bicho.deteccion._aliados():
		if _bicho.hueco_hasta(n) <= Mod.CONTACTO or Cuerpos.hueco_entre(zona, Cuerpos.caja_de(n)) <= 0.0:
			_cerrar_embestida()
			_bicho._objetivo = n
			# Iniciativa del enemigo: te ha embestido... SALVO que tu ya tuvieras el golpe puesto y le
			# estuvieras mirando. Entonces es un CONTRA y la media barra de ATB es tuya (ver _es_contra).
			_bicho._start_combat(not _es_contra(n))
			return true
	return false


# EL GESTO SE CIERRA, haya dado o no, y se cierra ANTES de intentar la pelea. _start_combat tiene media docena de
# salidas que no abren nada (la pelea esta llena, el piso es de otro, hay un minijuego delante, la ejecuta la sala
# fuera): si el bicho se quedara en EMBESTIDA, el frame siguiente volveria a mirar y estaria reintentando la pelea 60
# veces por segundo. Las salidas que SI tienen que insistir ya se encargan solas (_esperando_hueco se atrapa arriba del
# _physics_process, y _rebotar pone su propio descanso, mas largo). Si falló, se queda en CHASE con su descanso.
func _cerrar_embestida() -> void:
	_bicho.velocity = Vector2.ZERO
	_bicho._embiste_sfx_t = -1.0
	_bicho._embiste_t = 0.0
	_bicho._state = Mod.State.CHASE
	_bicho._embiste_espera = Mod.EMBESTIDA_ESPERA
	_bicho._embiste_presa = null
