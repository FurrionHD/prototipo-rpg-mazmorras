# ============================================================
# DETECTAR: intentar, a quien, todo lo ve, aliados, piso vivo, el mas cercano y la linea de vision
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


func _try_detect() -> void:
	for aliado in _aliados():
		if _detecta_a(aliado):
			_bicho._objetivo = aliado
			_bicho.esquivar._olvidar_orbita()
			_bicho._state = Mod.State.CHASE
			return


# ¿Ve u oye a ESTE? Si lo pilla, deja ya el _facing girado hacia el.
func _detecta_a(quien: Node2D) -> bool:
	var to_p: Vector2 = quien.global_position - _bicho.global_position
	var dist: float = to_p.length()
	if dist < 0.01:
		return false
	var dir: Vector2 = to_p / dist

	# Vision: alcance + angulo del cono. Los dos chequeos BARATOS van primero; el raycast
	# (que es lo caro) solo se tira si ya has pasado los dos.
	var en_cono: bool = dist <= _bicho.vision_range \
		and (absf(_bicho._facing.angle_to(dir)) <= deg_to_rad(_bicho.vision_half_angle_deg) or _todo_lo_ve())

	# ¿Hay roca de por medio? Se calcula UNA vez y la usan la vista y el oido.
	# Solo hace falta saberlo si estas en el cono o dentro del alcance del oido; si no, ni se
	# tira el rayo (un piso con 20 bichos son 20 rayos por frame como mucho).
	# El RUIDO que hace. Normalmente es su velocidad, pero el lider puede estar haciendo ruido sin
	# moverse (cantando un hechizo, o con un conjuro estallandole en la cara): quien tenga
	# ruido_oido() manda, y quien no (un companero, el avatar de otro humano) se mide por su
	# velocidad como toda la vida.
	var player_speed: float = 0.0
	if quien.has_method("ruido_oido"):
		player_speed = float(quien.ruido_oido())
	elif "velocity" in quien:
		player_speed = (quien.velocity as Vector2).length()
	var hear_radius: float = minf(player_speed * _bicho.hearing_factor, _bicho.hearing_max)

	var tapado: bool = false
	if en_cono or dist <= hear_radius:
		tapado = not _linea_de_vision_libre(quien.global_position)

	# La VISTA no atraviesa la roca. Punto.
	var seen: bool = en_cono and not tapado

	# El OIDO si la atraviesa, pero AMORTIGUADO: un muro no es una cabina insonorizada, pero
	# tampoco deja pasar tus pasos igual que el aire. Sin esta amortiguacion (oir igual a
	# traves de la pared) el sigilo no serviria de nada en interiores; y cortando el sonido
	# del todo, pegarte al otro lado de un muro te volveria literalmente indetectable.
	if tapado:
		hear_radius *= Mod.OIDO_TRAS_PARED
	var heard: bool = dist <= hear_radius

	if seen or heard:
		_bicho._facing = dir  # se gira hacia el
		return true
	return false


# TODO LO VE (06/10, el slime de mil ojos, MutacionData.todo_lo_ve): ve en redondo, no solo delante.
func _todo_lo_ve() -> bool:
	if not _bicho.mutante or _bicho.data == null:
		return false
	var m: MutacionData = _bicho.data.mutacion_de(_bicho.mutacion)
	return m != null and m.todo_lo_ve


# Todo el grupo (lider + companeros), que es a quien puede cazar. Filtra invalidos de un frame
# suelto: el sequito se rehace cuando cambias de equipo o de piso.
# UNA lista para TODOS los bichos y UNA vez por fotograma de fisica (optimizacion 1B, 16/10): cada bicho la pedia hasta
# cinco veces por fotograma (detectar, a tiro, contacto, el mas cercano, los rayos). Quien la use solo la RECORRE.
# Lo que se borre a mitad de fotograma sigue valido hasta el final (queue_free), asi que no hay nada muerto dentro.
# (Fase 2, 19/10) La lista es la de SU PISO (PisoVivo.lista_fisica): con varios pisos en el servidor, la de antes era
# estatica y mezclaba los de todos. OJO, AL CAMBIAR DE ESCENA la vieja se libera de golpe y los bichos de la nueva
# nacen en el MISMO fotograma de fisica: lista_fisica mira que lo de dentro siga valido y si no la rehace.
func _aliados() -> Array[Node2D]:
	var p: PisoVivo = _piso_vivo()
	if p != null:
		return p.lista_fisica(&"aliado")
	var out: Array[Node2D] = []
	for n in _bicho.get_tree().get_nodes_in_group("aliado"):
		if is_instance_valid(n) and n is Node2D:
			out.append(n as Node2D)
	return out


# Mi piso (PisoVivo), recordado. null si me han montado suelto (pruebas, visores): entonces el arbol entero.
var _pv: PisoVivo = null

func _piso_vivo() -> PisoVivo:
	if _pv == null or not is_instance_valid(_pv):
		_pv = PisoVivo.de(_bicho)
	return _pv


# El miembro del grupo que tiene mas a mano. Es a quien va por defecto (al nacer, o si pierde de
# vista al que perseguia).
func _aliado_mas_cercano() -> Node2D:
	var best: Node2D = null
	var mejor_d: float = INF
	for n in _aliados():
		var d: float = _bicho.global_position.distance_to(n.global_position)
		if d < mejor_d:
			mejor_d = d
			best = n
	return best


# ¿Se ve el punto desde aqui, sin roca de por medio? Rayo contra la capa de los muros.
#
# OJO CON EL JUGADOR: esta en la capa 1, la MISMA que la roca. Si no se le excluye del rayo,
# el rayo que lanzamos HACIA EL choca con el en cuanto llega, damos la linea por cortada, y
# ningun bicho volveria a verte en su vida. Los otros enemigos no estorban (capa 2).
func _linea_de_vision_libre(punto: Vector2) -> bool:
	var espacio: PhysicsDirectSpaceState2D = _bicho.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(_bicho.global_position, punto, Mod.CAPA_OBSTACULOS)
	query.exclude = _excluir_del_rayo()
	return espacio.intersect_ray(query).is_empty()


# Cuerpos que un rayo de vision NUNCA debe considerar un obstaculo: TODO el grupo (el jugador
# comparte capa con la roca, y los companeros tienen su propio cuerpo) y uno mismo. Sin esto se
# taparian unos a otros: el que va delante le haria de escudo al de detras contra el cono que lo
# esta mirando.
# UNA VEZ POR FOTOGRAMA DE FISICA (optimizacion 1B, 16/10): persiguiendo se tiran hasta 3 rayos por angulo probado y
# cada uno rehacia esta lista (el grupo "aliado" entero). Dentro de un mismo fotograma no cambia; un RID de alguien
# que se acabe de ir no estorba en una lista de excluidos.
var _excl: Array[RID] = []
var _excl_frame: int = -1

func _excluir_del_rayo() -> Array[RID]:
	var f: int = Engine.get_physics_frames()
	if f == _excl_frame:
		return _excl
	_excl_frame = f
	var out: Array[RID] = [_bicho.get_rid()]
	for n in _aliados():
		if n is CollisionObject2D:
			out.append((n as CollisionObject2D).get_rid())
	_excl = out
	return out


# La consulta de los rayos, UNA por bicho y reutilizada (antes una nueva por rayo).
var _rayo := PhysicsRayQueryParameters2D.new()

func _rayo_de(desde: Vector2, hasta: Vector2) -> PhysicsRayQueryParameters2D:
	_rayo.from = desde
	_rayo.to = hasta
	_rayo.collision_mask = Mod.CAPA_OBSTACULOS
	_rayo.exclude = _excluir_del_rayo()
	return _rayo
