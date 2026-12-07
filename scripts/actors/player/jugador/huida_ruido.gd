# ============================================================
# HUIDA, OSCURIDAD Y RUIDO: el tick de huida, perseguidores, el ruido, la vision y el poder de los bichos cercanos
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/player/player.gd")

var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# Excelia de AGILIDAD: HUIR de un enemigo que te persigue (ver _tick_huida).
#   _huida_perseguidor = el bicho que nos persigue AHORA (null = no estamos huyendo).
#   _huida_record      = la mayor distancia que le hemos sacado en ESTA persecucion (marca de
#                        agua). Solo se cobra lo que la supera: es lo que impide farmear dandole
#                        vueltas alrededor o dejandose alcanzar para volver a huir (yo-yo).
#   _huida_acum        = hueco nuevo acumulado, pendiente de convertirse en ticks.
var _huida_perseguidor: Node2D = null
# A QUIEN persigue: tu o un companero. La distancia (y por tanto el hueco que se paga) se mide entre
# el bicho y ESTE, no siempre desde el lider.
var _huida_presa: Node2D = null
var _huida_record: float = 0.0
var _huida_acum: float = 0.0
# Px de hueco NUEVO por cada "tick" de ganancia. Se probo a 35 y pagaba de sobra (4 ticks en una sola
# fuga), asi que vuelve a 55: con lose_range en 300 la ventana ya da para 2-3 ticks por fuga, que es
# el ritmo que se busca. Ver tambien Enemy.lose_range, que es lo que abre la ventana.
const _HUIDA_TICK := 55.0
# LA OSCURIDAD ENSEÑA VOLUNTAD: px andados (ya pesados por lo oscuro que esta, ver _tick_oscuridad)
# por cada tick de ganancia. Va por DISTANCIA y no por tiempo para que quedarse quieto a oscuras con
# el juego abierto no pague nada: lo que enseña es atreverse a avanzar sin ver.
const _OSCURIDAD_TICK := 160.0
var _oscuridad_acum: float = 0.0


# ============================================================
#  EXCELIA DE AGILIDAD: HUIR
#  Huir no es "correr con un bicho al lado": es ABRIR HUECO con uno que te esta persiguiendo a TI.
#  La diferencia importa, porque lo primero se farmea trivialmente dandole vueltas alrededor.
#
#  La regla es una MARCA DE AGUA: se guarda la mayor distancia que le has sacado al perseguidor en
#  esta misma persecucion y solo se cobra lo que la SUPERA. De ahi salen las dos garantias:
#   - Dar vueltas en circulo: la distancia oscila pero nunca bate el record -> no paga nada.
#   - Yo-yo (dejarse alcanzar y volver a huir): el tramo ya cobrado no se vuelve a pagar, porque
#     el record NO se reinicia mientras el mismo bicho te siga persiguiendo.
#  El techo lo pone el propio bicho: al pasar de su lose_range te pierde y la persecucion acaba.
#
#  Y hay que estar CORRIENDO: huir andando no es huir. Eso ademas lo cose con el aguante, que se
#  gasta justo cuando tienes a alguien dentro de _PELIGRO_RANGE.
#
#  Lo que se cobra tiene DOS ejes que se multiplican, y no hay que confundirlos:
#   - CONTRA QUE huyes: Game.excelia.reto(poder, nivel) del perseguidor (hasta x5). Un bicho de un nivel
#     por debajo del tuyo te mide contra tu poder de por vida, o sea que no da casi nada: es lo
#     que impide farmear el piso 1 cuando ya has ascendido.
#   - CUANTO TE COSTO: Game.huida_dificultad_mult(vel_del_bicho, tu_velocidad_real). Dejar atras a
#     un lento siendo un rayo no entrena; despegarte de uno que te pisa los talones, si.
#
#  Y lo cobra el GRUPO ENTERO, cada uno con SU reto: corriendo va todo el mundo y el aguante lo
#  pagan todos, asi que la Agilidad no puede quedarsela el que va en cabeza.
# ============================================================

# Solo en la MAZMORRA (en el pueblo no hay farolillo que valga), fuera de pelea, y lo cobra el GRUPO
# entero: a oscuras va todo el mundo. Cuanto menos alumbre tu luz, mas pesa cada paso
# (Game.excelia.oscuridad_actual: 0 con el corro al maximo, 1 sin luz).
func _tick_oscuridad(delta: float) -> void:
	if Game.current_floor <= 0 or Game.en_pelea.combate_activo():
		return
	if Net.cartera._hay_sala():
		return   # (07/12, posicion paso 6) con sala la cuenta ELLA con la sombra (net/red/excelia_andar_sala.gd)
	var paso: float = _jug.velocity.length() * delta
	if paso <= 0.0:
		return
	var osc: float = Game.excelia.oscuridad_actual()
	if osc <= 0.0:
		return
	_oscuridad_acum += paso * osc
	while _oscuridad_acum >= _OSCURIDAD_TICK:
		_oscuridad_acum -= _OSCURIDAD_TICK
		for pj in Game.party:
			Game.excelia.ganar_voluntad_oscuridad(1.0, pj)


func _tick_huida() -> void:
	# ¿Nos sigue persiguiendo el mismo? (O(1): no hace falta barrer el grupo entero.)
	if _huida_perseguidor != null and (not is_instance_valid(_huida_perseguidor) \
			or _huida_presa == null or not is_instance_valid(_huida_presa) \
			or not _huida_perseguidor.persigue_a(_huida_presa)):
		_reset_huida()

	# Sin perseguidor, buscamos uno nuevo, pero solo si estamos corriendo (es cuando puede pagar).
	if _huida_perseguidor == null:
		if _jug.movement_mode != 2:
			return
		var par: Array = _perseguidor()
		var nuevo: Node2D = par[0]
		if nuevo == null:
			return
		_huida_perseguidor = nuevo
		_huida_presa = par[1]
		# El record arranca en la distancia ACTUAL: lo que ya tenias de ventaja no se te paga.
		_huida_record = _dist_huida()
		_huida_acum = 0.0
		return

	# Solo se cobra corriendo, y solo el hueco que bate el record.
	if _jug.movement_mode != 2:
		return
	var d: float = _dist_huida()
	if d < 0.0:
		return
	if d <= _huida_record:
		return
	_huida_acum += d - _huida_record
	_huida_record = d
	if _huida_acum < _HUIDA_TICK:
		return
	# Lo que COSTO la fuga (velocidad del bicho contra la tuya real) multiplica la base; el reto por
	# poder del enemigo va aparte y dice contra QUE huias. Son los dos ejes y se acumulan.
	var vel_bicho: float = 0.0
	if _huida_perseguidor.has_method("vel_persecucion"):
		vel_bicho = _huida_perseguidor.vel_persecucion()
	var poder: float = _poder_enemigo_nodo(_huida_perseguidor)
	var nivel: int = _nivel_enemigo_nodo(_huida_perseguidor)
	while _huida_acum >= _HUIDA_TICK:
		_huida_acum -= _HUIDA_TICK
		if Net.cartera._hay_sala():
			continue   # (07/12, posicion paso 6) con sala la paga ELLA con la sombra (net/red/excelia_andar_sala.gd)
		# Entrena el GRUPO ENTERO, no solo el lider: huir corre todo el mundo y el aguante lo pagan
		# los tres (ver _tick_aguante_companeros), asi que seria absurdo que la Agilidad se la
		# quedara el que va delante. Mismo criterio que el combate, que ya reparte por persona.
		#
		# Y los DOS ejes se calculan para CADA UNO:
		#   - el RETO, contra su propio poder: al mas flojo el mismo bicho le exige mas.
		#   - la DIFICULTAD, contra SU velocidad maxima real y no la del grupo. El grupo va al paso
		#     del lider, pero eso es prestado: al que va arrastrado esta misma fuga le habria
		#     costado la vida yendo solo, y es lo que tiene que aprender. Si se midiera con la
		#     velocidad del grupo, llevar de lider a un rayo le robaria el aprendizaje a los demas.
		for pj in Game.party:
			var base_pj: float = Game.GAIN_AGILIDAD_HUIDA \
				* Game.huida_dificultad_mult(vel_bicho, _vel_carrera_de(pj))
			Game.excelia.ganar("agilidad", Game.excelia.reto(poder, nivel, pj), base_pj, Game.recolectar.RETO_MAX_FISICO, pj)


# Velocidad de carrera que tendria ESTE personaje si fuera el que marca el paso. No es a la que se
# mueve ahora (el grupo va al ritmo del lider): es SU tope real, con su Agilidad y su armadura. La
# carga si es comun a todos, porque la mochila es una sola.
func _vel_carrera_de(pj: PersonajeData) -> float:
	return _jug.walk_speed * _jug.run_multiplier \
		* Game.excelia.agilidad_speed_mult(pj) \
		* Game.ficha.armor_speed_mult(pj) \
		* Game.overload_speed_factor()


func _reset_huida() -> void:
	_huida_perseguidor = null
	_huida_presa = null
	_huida_record = 0.0
	_huida_acum = 0.0


# El enemigo que persigue a ALGUIEN DEL GRUPO, y a quien persigue: [enemigo, presa]. [null, null] si
# ninguno. Cuenta el grupo ENTERO y no solo el lider: la Excelia de la huida ya se reparte entre
# todos (ver _tick_huida), asi que si el bicho va a por el que llevas detras estais huyendo igual.
# Antes solo miraba persigue_a(self) y por eso huir de algo que perseguia a un companero no pagaba
# NADA, aunque acabaras en combate con el.
func _perseguidor() -> Array:
	for e in PisoVivo.nodos_de(_jug, &"enemy"):
		if not (is_instance_valid(e) and e.has_method("persigue_a")):
			continue
		if e.persigue_a(_jug):
			return [e as Node2D, _jug as Node2D]
		for c in PisoVivo.nodos_de(_jug, &"aliado"):
			if c == _jug or not is_instance_valid(c) or not (c is Node2D):
				continue
			# MULTIJUGADOR: los cuerpos de OTROS JUGADORES estan en "aliado" (para que los bichos
			# los persigan, hito 5.4), pero su huida es SUYA: si contaran aqui, entrenarias
			# Agilidad porque a tu compañero lo persiguen. Solo cuentan tus acompañantes.
			if c.has_meta("peer_id"):
				continue
			if e.persigue_a(c):
				return [e as Node2D, c as Node2D]
	return [null, null]


# La distancia que de verdad manda: la que hay entre el bicho y LA PRESA que persigue (que puede ser
# un companero, no tu). Si midiera siempre desde el lider, correr tu mientras el bicho alcanza al de
# atras contaria como "abrir hueco", que es justo lo contrario de lo que pasa.
func _dist_huida() -> float:
	if _huida_presa == null or not is_instance_valid(_huida_presa) \
			or _huida_perseguidor == null or not is_instance_valid(_huida_perseguidor):
		return -1.0
	return _huida_presa.global_position.distance_to(_huida_perseguidor.global_position)


# Desinfla el pico de ruido. Se llama desde _physics_process.
func _tick_ruido(delta: float) -> void:
	if _jug._ruido_pico_t <= 0.0:
		return
	_jug._ruido_pico_t -= delta
	if _jug._ruido_pico_t <= 0.0:
		_jug._ruido_pico = 0.0
		_jug._ruido_pico_t = 0.0
		return
	# Baja en rampa: el estallido se apaga, no se corta de cuajo.
	_jug._ruido_pico *= _jug._ruido_pico_t / maxf(_jug._ruido_pico_t + delta, 0.001)



func _vision_libre(punto: Vector2) -> bool:
	var espacio: PhysicsDirectSpaceState2D = _jug.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(_jug.global_position, punto, Mod.CAPA_ROCA)
	query.exclude = _excluir_del_rayo()
	return espacio.intersect_ray(query).is_empty()


# Cuerpos que el rayo de vision NUNCA debe tomar por pared: todo el grupo (grupo "aliado" = lider
# + companeros), que comparte capa con la roca. Los enemigos no estan en CAPA_ROCA, asi que el
# rayo ya no los ve: solo detecta muros.
func _excluir_del_rayo() -> Array[RID]:
	var out: Array[RID] = []
	for n in PisoVivo.nodos_de(_jug, &"aliado"):
		if n is CollisionObject2D:
			out.append((n as CollisionObject2D).get_rid())
	return out


# Enemigo VIVO mas cercano y a que distancia esta: [Node, float]. Sin nadie cerca devuelve
# [null, INF]. Se barre UNA vez por frame y el resultado lo comparten los dos radios que lo
# necesitan (el aguante con _PELIGRO_RANGE y la Excelia de Agilidad con _AGILIDAD_RANGE), que
# antes hacian su propia pasada. Los cadaveres no cuentan: enemy.morir() los saca del grupo.
func _enemigo_mas_cercano() -> Array:
	var best: float = INF
	var nearest: Node = null
	for e in PisoVivo.nodos_de(_jug, &"enemy"):
		if not is_instance_valid(e):
			continue
		var d: float = _jug.global_position.distance_to(e.global_position)
		if d < best:
			best = d
			nearest = e
	return [nearest, best]


# Poder de un enemigo (suma de habilidades segun su 't') para el "reto".
func _poder_enemigo_nodo(e: Node) -> float:
	if e == null or not is_instance_valid(e) or e.data == null:
		return 0.0
	var t: float = 0.5
	if "current_t" in e:
		t = e.current_t
	return float(e.data.suma_habilidades(t))


# NIVEL (tier de contenido) de un enemigo del mapa. Game.excelia.reto() lo necesita para saber contra que
# medirte: el progreso de tu nivel actual, o el acumulado de por vida si el bicho es de uno anterior.
func _nivel_enemigo_nodo(e: Node) -> int:
	if e == null or not is_instance_valid(e) or e.data == null:
		return 1
	return e.data.level

# QUE GOLPE toca: a dos manos si el arma principal es de dos manos; si llevas arma en la otra mano
# (dual) alterna derecha/izquierda golpe a golpe; si no, siempre la derecha. Es solo el DIBUJO --
# el cono y el daño de _try_attack no cambian (el combate va aparte).
# LO QUE HAY QUE MANDAR PARA QUE ME DIBUJEN HACIENDO ALGO: como ando, si llevo el arma fuera y el
# espadazo en curso. Va empaquetado en un int dentro del paquete de posicion (ver Net.jugadores.empaquetar_pose
# y remote_player.aplicar_pose): sin esto los demas me ven cruzar la mazmorra a paso de andar, sin
# arma en la mano y sin dar un solo golpe.
func _pose_red() -> int:
	return Net.jugadores.empaquetar_pose(_jug.movement_mode, _jug._desenvainado, _jug._golpe_variante, _jug._golpe_seq,
		_jug._faena_red, _jug._faena_volteo, _jug._faena_tier, _jug._faena_golpe_tipo)
