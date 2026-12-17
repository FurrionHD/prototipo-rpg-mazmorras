# ============================================================
# ESQUIVAR Y DEAMBULAR: direccion esquivando, orbitas, lados, recorridos, huecos y deambular
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


var _wander_timer: float = 0.0
# ANTI-ORBITA (ver _vigilar_orbita): lo mas cerca que ha llegado a estar de su presa en ESTA
# persecucion, y cuanto lleva sin mejorarlo.
var _orbita_record: float = 99999.0
var _orbita_t: float = 0.0
var _orbita_cambios: int = 0
var _despejado_frame: int = -1000
var _despejado_dir: Vector2 = Vector2.ZERO

func _direccion_esquivando(hacia: Vector2) -> Vector2:
	if hacia.length_squared() < 0.0001:
		return hacia
	var dir: Vector2 = hacia.normalized()
	var f: int = Engine.get_physics_frames()
	if f - _despejado_frame < Mod.DESPEJADO_FOTOGRAMAS and dir.dot(_despejado_dir) >= Mod.DESPEJADO_COS:
		return dir
	var sonda: float = maxf(Mod.SONDA_MIN, _bicho.current_move_speed * Mod.SONDA_SEG)
	if _cabe_por(dir, sonda):
		_despejado_frame = f
		_despejado_dir = dir
		return dir
	_despejado_frame = -1000
	# Bloqueado: se recarga la memoria (mientras haya pared delante, el compromiso no caduca).
	var comprometido: bool = _bicho._lado_desvio != 0 and _bicho._desvio_t > 0.0
	_bicho._desvio_t = Mod.DESVIO_MEMORIA
	var salida: Vector2 = _buscar_hueco(dir, sonda, [_bicho._lado_desvio]) if comprometido \
		else _elegir_lado(dir, sonda, hacia)
	# Si por su lado no hay nada (ha llegado al fondo yendo por ahi), suelta el compromiso y mira
	# tambien por el otro: mas vale desdecirse que empotrarse.
	if salida == Vector2.ZERO and comprometido:
		salida = _buscar_hueco(dir, sonda, [-_bicho._lado_desvio])
	if salida != Vector2.ZERO:
		_bicho._dir_desvio = salida
		return salida
	# Sin salida por delante (fondo de saco): que siga empujando, y de eso ya se encarga el
	# desatasco reactivo, que es justo el caso para el que sirve.
	return dir
func _vigilar_orbita(delta: float, dist: float) -> void:
	if _orbita_record >= 99998.0:
		_orbita_record = dist   # primera vuelta de esta persecucion: el record es donde empieza
	if dist < _orbita_record - Mod.ORBITA_MARGEN:
		_orbita_record = dist
		_orbita_t = 0.0
		_orbita_cambios = 0
		return
	_orbita_t += delta
	if _orbita_t < Mod.ORBITA_T:
		return
	_orbita_t = 0.0
	_orbita_cambios += 1
	if _orbita_cambios == 1 and _bicho._lado_desvio != 0:
		# Por aqui no era: al otro lado, y con la cuenta A CERO. Si se le dejara el record de la
		# primera mitad, la segunda nace ya "sin progresar" desde donde acabo la primera (que suele
		# ser el punto mas lejano del rodeo) y se rinde antes de haber tenido opcion.
		_bicho._lado_desvio = -_bicho._lado_desvio
		_bicho._desvio_t = Mod.DESVIO_MEMORIA
		_orbita_record = 99999.0
		return
	# Ni por un lado ni por el otro. Lo deja estar.
	_olvidar_orbita()
	_bicho._cancelar_aviso()
	_bicho._objetivo = null
	_bicho._state = Mod.State.RETURN
	_bicho.velocity = Vector2.ZERO


# Persecucion nueva, cuenta nueva. Sin esto el record de la anterior (que pudo acabar pegado a ti)
# haria que la siguiente naciera ya "sin progresar" y se rindiera a los dos segundos.
func _olvidar_orbita() -> void:
	_orbita_record = 99999.0
	_orbita_t = 0.0
	_orbita_cambios = 0
	_bicho._lado_desvio = 0
	_bicho._dir_desvio = Vector2.ZERO
	_bicho._desvio_t = 0.0
func _elegir_lado(dir: Vector2, sonda: float, hacia: Vector2) -> Vector2:
	var objetivo: Vector2 = _bicho.global_position + hacia
	# Se ojea, como mucho, lo que hay hasta el: mirar mas lejos que la presa no dice nada util.
	var ojeada: float = clampf(hacia.length(), sonda * Mod.OJEADA_MIN, sonda * Mod.OJEADA_MAX)
	for g in Mod.DESVIOS:
		var rad: float = deg_to_rad(g)
		var mejor: Vector2 = Vector2.ZERO
		var mejor_lado: int = 0
		var mejor_falta: float = INF
		for s in [1, -1]:
			var cand: Vector2 = dir.rotated(rad * float(s))
			if not _cabe_por(cand, sonda):
				continue
			var corrida: float = _recorrido_libre(cand, ojeada)
			var falta: float = (_bicho.global_position + cand * corrida).distance_to(objetivo)
			if falta < mejor_falta:
				mejor = cand
				mejor_lado = s
				mejor_falta = falta
		if mejor != Vector2.ZERO:
			_bicho._lado_desvio = mejor_lado
			return mejor
	return Vector2.ZERO


# Cuanto se puede andar en esa direccion antes de comerse la roca (tope: 'largo'). Es solo para
# comparar un lado con el otro, asi que con el rayo del centro basta -- que quepa el cuerpo ya lo
# ha comprobado _cabe_por.
func _recorrido_libre(dir: Vector2, largo: float) -> float:
	var espacio: PhysicsDirectSpaceState2D = _bicho.get_world_2d().direct_space_state
	var hit: Dictionary = espacio.intersect_ray(_bicho.deteccion._rayo_de(_bicho.global_position, _bicho.global_position + dir * largo))
	if hit.is_empty():
		return largo
	return _bicho.global_position.distance_to(hit["position"])


# El desvio mas pequeño que deja pasar el cuerpo, probando solo los lados que se le pidan.
# Vector2.ZERO = por ahi no hay nada.
func _buscar_hueco(dir: Vector2, sonda: float, lados: Array) -> Vector2:
	for g in Mod.DESVIOS:
		var rad: float = deg_to_rad(g)
		for s in lados:
			if int(s) == 0:
				continue
			var cand: Vector2 = dir.rotated(rad * float(s))
			if _cabe_por(cand, sonda):
				_bicho._lado_desvio = int(s)
				return cand
	return Vector2.ZERO

func _cabe_por(dir: Vector2, sonda: float) -> bool:
	var espacio: PhysicsDirectSpaceState2D = _bicho.get_world_2d().direct_space_state
	var media: float = Mod._MEDIO_CUERPO + _bicho.radio_extra + Mod.MARGEN_CUERPO
	var lado: Vector2 = Vector2(-dir.y, dir.x) * media
	for off in [Vector2.ZERO, lado, -lado]:
		var desde: Vector2 = _bicho.global_position + off
		if not espacio.intersect_ray(_bicho.deteccion._rayo_de(desde, desde + dir * sonda)).is_empty():
			return false
	return true


func _wander(delta: float) -> void:
	# En pausa: quieto, contando. Al que va de mudanza NO se le hace esperar: se pone en marcha.
	if _wander_timer > 0.0 and not _bicho.manada._migrando:
		_wander_timer -= delta
		_bicho.velocity = Vector2.ZERO
		return

	var to_t: Vector2 = _bicho.atascos._wander_target - _bicho.global_position
	if to_t.length() <= 5.0:
		# Llegamos: pausa y nuevo destino.
		_wander_timer = randf_range(_bicho.wander_pause_min, _bicho.wander_pause_max)
		_bicho.manada._pick_wander_target()
		_bicho.velocity = Vector2.ZERO
		return

	# De mudanza anda con un pelin mas de intencion (no de paseo), pero sin llegar al esprint de
	# perseguirte: no es a ti a quien va, solo se cambia de sala.
	# (17/12) SOLO HACIA DONDE SE LLEGA: de paseo, en recto y con el camino libre; de mudanza, rodeando (camino_paseo.gd).
	var vel: float = _bicho.current_move_speed * (Mod.MIGRAR_VEL_MULT if _bicho.manada._migrando else 1.0)
	_bicho.velocity = Vector2.ZERO
	match _bicho.camino.andar(_bicho.atascos._wander_target, delta, vel, _bicho.manada._migrando):
		_bicho.camino.ANDA:
			_bicho.velocity = _bicho.camino.dir * vel
		_bicho.camino.LLEGO:
			_wander_timer = randf_range(_bicho.wander_pause_min, _bicho.wander_pause_max)
			_bicho.manada._pick_wander_target()
		_bicho.camino.NO_HAY:
			_bicho.manada._migrando = false
			var p: Vector2 = _bicho.camino.sitio_a_la_vista(_bicho.zona_puntos, _bicho.wander_radius)
			if p == Vector2.INF:
				_wander_timer = randf_range(1.0, 2.0)
				return
			_bicho.atascos._wander_target = p
