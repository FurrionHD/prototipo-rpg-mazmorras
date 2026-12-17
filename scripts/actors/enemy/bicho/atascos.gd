# ============================================================
# ATASCOS Y VUELTA A CASA: vigilar atascos, desatascarse bordeando y volver al hogar
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


var _wander_target: Vector2 = Vector2.ZERO
var _bordeos: int = 0                     # rodeos seguidos sin llegar a despegarse
func _vigilar_atasco(delta: float, antes: Vector2, vel_pedida: Vector2) -> void:
	# EMBISTIENDO NO. La carga es un gesto COMPROMETIDO (direccion fijada, animacion corriendo) y
	# desviarla con un rodeo la convertiria en otra cosa; si acaba contra la roca, el porrazo
	# (_golpe_alcanza) no alcanza a nadie y _cerrar_embestida la da por fallada al terminar el dibujo. Antes daba igual porque la carga duraba 0,35 s y se
	# abortaba al primer choque; ahora el gesto llega a 2 s y si no, el rodeo se lo comeria.
	# Y yendo a un cristal tampoco: lleva su propio camino y sabe rendirse (ir_al_cristal.gd).
	if _bicho._state == Mod.State.EMBESTIDA or _bicho._state == Mod.State.COMER:
		_bicho._stuck_time = 0.0
		return
	# Si no pide moverse (esta plantado haciendo el aviso, o esperando) no hay atasco que valer.
	# 'vel_pedida' es la de ANTES de move_and_slide: leyendo la de despues, un bicho de morros contra
	# la roca salia con velocity ~0 y entraba justo por aqui, rearmando el contador a cero para
	# siempre. Ver la nota en _physics_process.
	var pedido: float = vel_pedida.length() * delta
	if pedido < 0.5 or _bicho._bordeo != Vector2.ZERO:
		if _bicho._bordeo == Vector2.ZERO:
			_bicho._stuck_time = 0.0
		return
	var avance: float = _bicho.global_position.distance_to(antes)
	if avance >= pedido * Mod.ATASCO_AVANCE:
		_bicho._stuck_time = 0.0
		_bordeos = 0
		return
	_bicho._stuck_time += delta
	if _bicho._stuck_time < Mod.ATASCO_T:
		return
	_bicho._stuck_time = 0.0
	_bordeos += 1
	if _bordeos > Mod.BORDEOS_MAX:
		# No hay manera. Se vuelve a casa ANDANDO, venga de donde venga: merodeando esto era un salto
		# seco a _home, y desde fuera eso se ve como un bicho cruzando la roca -- que es justo lo que
		# el jugador reporto ("no recorren los pasillos, aparecen al otro lado de la pared").
		# Persiguiendote tampoco se le teletransporta delante de las narices: suelta la presa y se
		# vuelve, que ademas te da la salida.
		#
		# EL SALTO SIGUE EXISTIENDO, pero solo como ULTIMO RECURSO: si ya venia de vuelta y ni asi
		# avanza, es que esta metido dentro de la roca, y de ahi no se sale andando. Sin esa salida
		# se quedaria clavado para siempre.
		_bordeos = 0
		if _bicho._state == Mod.State.RETURN:
			_bicho.global_position = _bicho._home
			_bicho.manada._pick_wander_target()
			_bicho._state = Mod.State.WANDER
			return
		_bicho._cancelar_aviso()
		_bicho._objetivo = null
		_bicho._state = Mod.State.RETURN
		return
	_desatascar_bordeando()


# Sigue la pared en vez de empujarla. De la normal del choque salen las dos tangentes; se coge la
# que mas acerca a donde quiere ir. Es wall-following de andar por casa, pero es lo que saca de un
# rincon concavo, y no hace falta navegacion para eso (en el proyecto no hay ninguna).
func _desatascar_bordeando() -> void:
	var destino: Vector2 = _wander_target
	if _bicho._state == Mod.State.CHASE and _bicho._objetivo != null and is_instance_valid(_bicho._objetivo):
		destino = _bicho._objetivo.global_position
	elif _bicho._state == Mod.State.RETURN:
		destino = _bicho._home
	var hacia: Vector2 = (destino - _bicho.global_position)
	hacia = hacia.normalized() if hacia.length() > 0.01 else _bicho._facing
	# La normal de la roca contra la que empuja. Sin colision este frame (roce intermitente), se
	# usa la propia direccion de marcha como si fuera de frente.
	var normal: Vector2 = -hacia
	if _bicho.get_slide_collision_count() > 0:
		normal = _bicho.get_slide_collision(0).get_normal()
	var t1: Vector2 = Vector2(-normal.y, normal.x)
	var t2: Vector2 = -t1
	# POR EL LADO QUE YA VENIA. Elegir "la tangente que mas acerca a la presa" es lo natural y es
	# justo lo que no vale en una esquina: si el hueco esta arriba y la presa abajo, esa cuenta
	# manda para abajo, deshace lo que la esquiva llevaba ganado, y el bicho se queda subiendo y
	# bajando delante del hueco sin entrar nunca. Si _direccion_esquivando ya se habia decidido por
	# un lado, se respeta; solo sin nada decidido se mira hacia donde esta la presa.
	# Se compara contra la ULTIMA direccion que dio la esquiva, no contra un signo de giro: son dos
	# sistemas distintos (uno gira sobre la marcha, el otro sobre la normal de la roca) y traducir
	# de uno a otro era pedir un error de signo.
	var referencia: Vector2 = _bicho._dir_desvio if _bicho._dir_desvio != Vector2.ZERO else hacia
	_bicho._bordeo = t1 if t1.dot(referencia) >= t2.dot(referencia) else t2
	_bicho._bordeo_t = Mod.BORDEO_T


func _return() -> void:
	var to_home: Vector2 = _bicho._home - _bicho.global_position
	if to_home.length() <= 5.0:
		_bicho.global_position = _bicho._home
		_bicho.velocity = Vector2.ZERO
		_bicho._state = Mod.State.WANDER
		_bicho.manada._pick_wander_target()
	else:
		# Volviendo a casa tampoco se esquiva, por lo mismo que al merodear: nadie mira si vuelve
		# rapido o lento, y bordear sin llegar es peor que chocar y que el desatasco lo resuelva.
		_bicho.velocity = to_home.normalized() * _bicho.current_move_speed
