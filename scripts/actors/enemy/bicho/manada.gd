# ============================================================
# LA MANADA: separacion, compañeros, objetivo de manada, corros, unirse, celdas pisables, deambular, zona y vecinos
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


var _manada_tirada_con: int = -1
# True mientras se muda a la sala de un corro (no de paseo por su sala).
var _migrando: bool = false


func _separacion() -> Vector2:
	var out: Vector2 = Vector2.ZERO
	var min2: float = Mod.SEPARACION_MIN * Mod.SEPARACION_MIN
	for n in _bicho._enemigos():
		if n == _bicho or not is_instance_valid(n):
			continue
		var d: Vector2 = _bicho.global_position - n.global_position
		# Lejos primero (sin raiz cuadrada): casi todos los del piso estan lejos (1B, 16/10).
		if d.length_squared() >= min2:
			continue
		var dist: float = d.length()
		if dist < 0.01:
			# Exactamente encima (han nacido en el mismo punto): se aparta hacia donde sea, o la
			# division de abajo seria entre cero y se quedarian pegados para siempre.
			var a: float = randf() * TAU
			out += Vector2(cos(a), sin(a))
			continue
		out += (d / dist) * (1.0 - dist / Mod.SEPARACION_MIN)
	return out.limit_length(1.0)


# Los vecinos vivos que tiene a mano AHORA, sin contarse el: los que estan dentro de
# RADIO_REFUERZO, que es EXACTAMENTE lo que dibuja la linea del mapa y lo que entra al combate. Es
# lo que usa para saber si aun le falta compañia y tiene que mudarse a otra sala.
func _companeros_de_manada() -> Array:
	var out: Array = []
	for n in _bicho._enemigos():
		if n == _bicho or not is_instance_valid(n):
			continue
		if n.esta_muerto() or n._combat_triggered:
			continue
		if _bicho.global_position.distance_to(n.global_position) <= Mod.RADIO_REFUERZO:
			out.append(n)
	return out


# Tira (o re-tira) cuanta compañia quiere este bicho. Se re-tira solo si ha cambiado el tamaño de
# tu equipo: si se tirase cada dos por tres, todos acabarian en la media y no habria variedad.
func _actualizar_manada_objetivo() -> void:
	# EL JEFE NO SE MUDA NUNCA. Su sala esta excluida de los partos a proposito, asi que siempre
	# esta solo: pidiendo compañia como cualquiera, cada re-eleccion de destino lo mandaba a buscar
	# corro, y unirse_a le reescribia _home y zona_puntos con los de OTRA sala -- adios al radio de
	# merodeo del jefe--. Encadenado, acababa a varias salas de la suya (visto en el piso 6).
	# Queriendo 1 no entra nunca en esa rama. Que se junten los demas YENDO A SU SALA: eso sigue
	# permitido (_corro_al_que_unirse puede elegirlo a el como destino).
	if _bicho.es_boss:
		_bicho.manada_objetivo = 1
		return
	var grupo: int = clampi(Game.party.size(), 1, 4)
	if grupo == _manada_tirada_con:
		return
	_manada_tirada_con = grupo
	var tabla: Array = Mod.MANADA_POR_GRUPO[grupo]
	var total: int = 0
	for fila in tabla:
		total += int(fila[1])
	var tirada: int = randi() % maxi(1, total)
	for fila in tabla:
		tirada -= int(fila[1])
		if tirada < 0:
			_bicho.manada_objetivo = int(fila[0])
			return
	_bicho.manada_objetivo = int(tabla[0][0])


# El corro incompleto mas cercano al que podria MUDARSE, o null si no hay ninguno que le convenga.
# Reglas, y cada una arregla un bug concreto:
#   - A tiro de RADIO_MIGRACION y con LINEA DE VISION libre: si no, tiraria en recta contra un muro
#     y el anti-atasco lo mandaria de vuelta a casa en bucle. Yendo solo a lo que VE, el camino
#     existe siempre.
#   - NO cuenta a los que ya tiene al lado (dentro de RADIO_REFUERZO): esos ya son su manada. Sin
#     esto, dos bichos que quieren un corro de 3 y solo se tienen el uno al otro se apuntaban
#     MUTUAMENTE para siempre y acababan orbitando pegados en un punto en vez de merodear la sala.
#   - Solo a corros que aun tienen sitio (no llenos, no mas grandes de lo que el quiere).
func _corro_al_que_unirse():
	var ya_conmigo: Array = _companeros_de_manada()   # los que ya cuentan como mi corro
	# El piso lleva el aforo de cada sala: no me mudo a una que ya este llena (asi el tope por
	# tamaño de sala se respeta tambien migrando, no solo pariendo). Sin piso (arena/dev) no filtra.
	var piso: Node = PisoVivo.primero_de(_bicho, &"dungeon_floor")
	var mejor = null
	var best: float = INF
	for n in _bicho._enemigos():
		if n == _bicho or not is_instance_valid(n):
			continue
		if n.esta_muerto() or n._combat_triggered:
			continue
		if ya_conmigo.has(n):
			continue   # ya lo tengo al lado: no hay a donde mudarse
		var d: float = _bicho.global_position.distance_to(n.global_position)
		if d > Mod.RADIO_MIGRACION or d >= best:
			continue
		# No se le mete en un corro que ya esta lleno (ni en uno mas grande de lo que el quiere).
		var suyos: int = n.manada._companeros_de_manada().size() + 1
		if suyos >= mini(_bicho.manada_objetivo, Mod.MAX_COMBATIENTES):
			continue
		# Ni en una SALA que ya este a tope de aforo (aunque el corro concreto tenga hueco): dos
		# corros pequeños en la misma sala grande sumaban un amontonamiento igual de feo.
		if piso != null and n.zona_idx >= 0:
			var aforo: int = piso.poblacion.aforo_de_zona(n.zona_idx)
			if aforo > 0 and piso.poblacion.enemigos_en_zona(n.zona_idx) >= aforo:
				continue
		if not _bicho.deteccion._linea_de_vision_libre(n.global_position):
			continue
		best = d
		mejor = n
	return mejor


# La celda PISABLE de su zona mas cercana a un punto. El punto del corro se calcula como el centro
# de la manada mas un pellizco, y ese resultado puede caer perfectamente dentro de la roca: sin
# esto, el bicho tiraria contra un muro y el anti-atasco lo mandaria de vuelta a casa, deshaciendo
# el corro que acababa de formar. Sin zona asignada (spawner de dev) se devuelve el punto tal cual.
func _celda_pisable_cerca(p: Vector2) -> Vector2:
	if _bicho.zona_puntos.is_empty():
		return p
	var mejor: Vector2 = p
	var best: float = INF
	for c in _bicho.zona_puntos:
		var d: float = p.distance_squared_to(c)
		if d < best:
			best = d
			mejor = c
	return mejor


# Elige el siguiente destino. La idea es simple a proposito: no hay imanes ni orbitas que hagan
# que se muevan raro. Solo dos casos:
#   1) Le falta compañia -> se MUDA a la sala del corro incompleto mas cercano que vea, y punto.
#      Una vez alli, merodea normal (caso 2): el corro se forma porque COMPARTEN sala, no porque
#      se persigan. Compartir una sala pequeña ya los deja dentro del radio de la linea del mapa.
#   2) Merodeo normal -> una celda pisable al azar de su zona. Sin zona asignada (spawner de dev,
#      arena), un punto al azar alrededor de su sitio.
func _pick_wander_target() -> void:
	_actualizar_manada_objetivo()
	_migrando = false

	if _companeros_de_manada().size() + 1 < _bicho.manada_objetivo:
		var destino = _corro_al_que_unirse()
		if destino != null:
			_bicho.unirse_a(destino)   # adopta SU sala; a partir de aqui es un bicho mas de esa zona
			# Entra a la sala por su celda pisable mas cercana al corro. No apunta al bicho (que se
			# mueve): apunta a un sitio FIJO de la sala nueva, y de ahi ya merodea normal.
			_bicho.atascos._wander_target = _celda_pisable_cerca(destino.global_position)
			_migrando = true
			return

	if not _bicho.zona_puntos.is_empty():
		_bicho.atascos._wander_target = _bicho.zona_puntos[randi() % _bicho.zona_puntos.size()]
		return
	var ang: float = randf() * TAU
	var rad: float = randf_range(_bicho.wander_radius * 0.3, _bicho.wander_radius)
	_bicho.atascos._wander_target = _bicho._home + Vector2(cos(ang), sin(ang)) * rad


# LA EMBESTIDA CONECTO PERO NO HAY PELEA. Se deja al bicho suelto (no esta en ninguna pelea, asi que
# no se le puede marcar) pero SIN poder volver a cargar durante REBOTE_ESPERA. Sin esto reintentaba
# al frame siguiente, y cada intento arrastra su porrazo (ver _golpe_alcanza): con el dueño del
# piso metido en su pantalla de combate, eso son golpes sonando solos indefinidamente.
func _rebotar() -> void:
	_bicho.velocity = Vector2.ZERO
	_bicho._state = Mod.State.CHASE
	# El descanso se pone DESPUES de cancelar: _cancelar_aviso pone _embiste_espera a 0 (deshace el
	# aviso entero), asi que al reves se anulaba a si mismo y el rebote no servia de nada.
	_bicho._cancelar_aviso()
	_bicho._embiste_espera = Mod.REBOTE_ESPERA
