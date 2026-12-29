# ============================================================
#  subida_mundo.gd -- LA SUBIDA DE NIVEL, EN EL PUEBLO DE VERDAD (18/12, tercera version).
#  El jefe: "esta animacion la tiene que poder ver desde fuera otros jugadores en el multi, asi que tus otros personajes
#  se tendran que apartar primero para que no esten en medio... pueden quedarse al lado mirandote"; "demasiado rapida"
#  (unos 7 s); "el nivel debe aparecer en cuanto se hace el zoom justo encima del personaje y empezar a temblar; que se
#  empiece a agrietar al mismo tiempo que la crisalida"; "la crisalida no tiene forma de crisalida, solo es una capa por
#  encima del personaje; tiene que ser dorada, que salga luz desde las grietas".
#  Como va (todo en pixel, a escalones):
#   - va andando al centro del circulo tallado (runas_altar.gd); sus compañeros se apartan a los lados y le miran;
#   - las 5 runas se encienden moradas una a una, con su latido; luego el anillo; se eleva;
#   - en cuanto se acerca la camara sale "NIVEL N-1" encima de su cabeza, temblando;
#   - un CAPULLO dorado (forma de capullo: ancho por el medio y en punta arriba y abajo, de facetas) le envuelve de los pies
#     arriba; el capullo y el numero se agrietan A LA VEZ y por las grietas sale luz;
#   - se rompen los dos a la vez: pedazos dorados, pilar de luz, onda por el suelo, grito, y entra "NIVEL N".
#  Lo ven TODOS los del pueblo: la sala, al subir (net_ficha.ejecutar), se lo manda a cada uno (net_ficha._subida). Al que
#  sube se lo lanza su menu del altar (altar_menu.mostrar_subida), con la camara y el sonido; los demas lo ven sin tocar su
#  camara. Solo el que sube puede saltarlo (clic).
#  Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const _Runas = preload("res://scripts/town/runas_altar.gd")
const _Hilos = preload("res://scripts/town/subida_hilos.gd")
const _Estallido = preload("res://scripts/town/subida_estallido.gd")
const _Colocar = preload("res://scripts/town/altar_colocar.gd")   # (18/12) al elegirle en el altar ya va al circulo

const _Sdf = preload("res://scripts/town/subida_sdf.gd")   # (29/12) los gestos de los personajes nuevos
const SONIDO := "altar_subir_nivel"
const P := 2.0                        # el pixel del mundo

# --- LOS TIEMPOS (s) ---
const ANDA := 1.0                     # llega al centro (y los suyos a los lados)
const RUNA_T := [1.2, 1.65, 2.1, 2.55, 3.0]
const ANILLO := 3.2
const SUBE := 3.3                     # se eleva; la camara se acerca y sale el numero
const CAPULLO := 3.35                 # el capullo empieza a cerrarse (de los pies arriba)
const CERRADO := 4.6
const CRUJE := 4.6                    # grietas del capullo y del numero, a la vez
const BRILLO := 5.4                    # se pone blanco justo antes (asi las grietas se ven en el oro)
const ESTALLA := 5.5
const BAJA := 6.3
const ACERCA := [SUBE - 0.2, 0.6]       # la camara se acerca poco a poco (21/12, el jefe: "no hay zoom, es pum directo"): desde cuando y cuanto
const FUNDE := 6.4                    # las runas se apagan; la camara vuelve
const FIN := 7.6                       # (el del que sube acaba en negro, con la camara encima de el)
const SONIDO_T := ESTALLA - 4.855     # (18/12) la mezcla 21 (con coro y musica; tools/audio/mezclar_subida_pueblo.py): preparada, su estallido cae a 4,855 s

const ELEVA := 8.0
const ZOOM_MENU := 2.81               # el final del que sube: su muñeco del tamaño y en el sitio del del menu del altar
const OFF_MENU := Vector2(15.8, -21.5)
const ALTO_CAP := 70.0                # el capullo: alto y medio ancho (px de mundo)
const ANCHO_CAP := 19.0
const TAM_NUM := 14                   # el numero (px de mundo)

const C_ORO := [Color(1.0, 0.90, 0.56), Color(0.95, 0.72, 0.30), Color(0.78, 0.52, 0.18)]
const C_CANTO := Color(0.46, 0.27, 0.08)
const C_JUNTA := Color(0.62, 0.38, 0.12)
const C_GRIETA := Color(1.0, 0.99, 0.88)
const C_LUZ := [Color(1.0, 0.97, 0.84), Color(1.0, 0.84, 0.42), Color(0.92, 0.62, 0.24)]
const C_NUM := Color(1.0, 0.95, 0.84)

var _t: float = 0.0
var _nivel: int = 1
var _mia: bool = false
var _al_acabar: Callable
var _actor: Node2D
var _mu: Node2D
var _base_mu := Vector2.ZERO
var _runas: Node2D
var _cam: Camera2D
var _z0 := Vector2.ONE
var _off0 := Vector2.ZERO
var _anda: Array = []                 # [cuerpo, mu, base, desde, mira, el_actor]
var _pose: String = ""
var _rng := RandomNumberGenerator.new()
var _celdas: Array = []               # el capullo: [ix, iy, tono, junta, canto]
var _grietas_cap: Array = []          # cada una: Array de Vector2i (celdas)
var _grietas_num: Array = []          # cada una: Array de Vector2 (desde el centro del numero)
var _pedazos: Array = []              # [desde, vel, tono]
var _trozos: Array = []               # [desde, vel, tono]: los del numero viejo
var _chispas: Array = []              # [vel, dura, tono, lado]
var _piedras: Array = []              # [x, y, nace, sube]
var _pies := Vector2.ZERO             # donde pisa (local), sin elevar
var _roto := false
var _apartados := false
var _negro: Node2D                    # el fundido a negro del final (solo el que sube)
var _oscuro: float = 0.0
var _acabado := false


# 'actor' = el cuerpo que sube (tu jugador, o el remote_player de otro). 'mia' = la mia: camara, sonido, apartar a los mios.
static func ver(arbol: SceneTree, actor: Node2D, nivel: int, mia: bool, al_acabar: Callable = Callable()) -> Node:
	if actor == null or not is_instance_valid(actor) or actor.get("_muneco") == null:
		if al_acabar.is_valid():
			al_acabar.call()
		return null
	var n: Node2D = load("res://scripts/town/subida_mundo.gd").new()
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES
	actor.get_parent().add_child(n)
	n._montar(arbol, actor, nivel, mia, al_acabar)
	return n


func _montar(arbol: SceneTree, actor: Node2D, nivel: int, mia: bool, al_acabar: Callable) -> void:
	_actor = actor
	_nivel = nivel
	_mia = mia
	_al_acabar = al_acabar
	_mu = actor.get("_muneco")
	_base_mu = _mu.position
	_runas = _Runas.de(arbol)
	var centro: Vector2 = _Runas.centro() if _runas != null else actor.global_position + Vector2(0, PoseJugador.PIES_BAJO_NODO)
	global_position = centro
	_rng.seed = nivel * 7919 + 13
	if mia:
		_ir_al_centro(centro)
		# (18/12) si ya esta en el centro (se coloco al elegirle en el altar, altar_colocar.gd) no hay paseo que esperar:
		# se empieza justo antes del sonido, para que siga cuadrando con la animacion.
		if actor.global_position.distance_to(centro - Vector2(0, PoseJugador.PIES_BAJO_NODO)) < 3.0:
			_t = SONIDO_T - 0.001
		_cam = actor.get_node_or_null("Camera2D") as Camera2D
		if _cam != null:
			_z0 = _cam.zoom
			_off0 = _cam.offset
		_negro = Node2D.new()
		_negro.z_as_relative = false
		_negro.z_index = Game.Z_ENCIMA_PERSONAJES + 10
		_negro.draw.connect(func() -> void:
			if _oscuro > 0.0:
				_negro.draw_rect(Rect2(-2000, -1500, 4000, 3000), Color(12.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, _oscuro)))
		add_child(_negro)
	_hacer_capullo()
	_hacer_grietas()
	for i in 90:
		var a: float = _rng.randf() * TAU
		_chispas.append([Vector2(cos(a), sin(a) * 0.8) * _rng.randf_range(30.0, 140.0), _rng.randf_range(0.6, 1.4), _rng.randi() % 3,
			float(_rng.randi_range(1, 2)) * P])
	for i in 14:
		var a: float = _rng.randf() * TAU
		_piedras.append([cos(a) * _rng.randf_range(10.0, 30.0), sin(a) * _rng.randf_range(4.0, 14.0), _rng.randf_range(SUBE, CRUJE),
			_rng.randf_range(10.0, 26.0)])
	_poner()


# El que sube va ANDANDO al centro de verdad (su posicion, no solo el dibujo: asi viaja por la red y los demas le ven
# andar); los suyos le siguen como siempre y, al llegar el, se apartan andando a los lados del circulo, mirandole.
func _ir_al_centro(centro: Vector2) -> void:
	var nodo: Vector2 = centro - Vector2(0, PoseJugador.PIES_BAJO_NODO)
	_anda.append([_actor, _mu, _actor.global_position, nodo, Vector2.DOWN, true, 0.0, ANDA])


func _apartar_a_los_mios() -> void:
	var sequito: Node = _actor.get("_sequito") as Node
	if sequito == null:
		return
	var cuerpos: Array = sequito.get("_cuerpos")
	var lados: Array = _Colocar.LADOS   # los mismos sitios que al elegirle en el altar: si ya estan, no andan
	var puestos: Array = []
	var antes: Array = []
	for i in cuerpos.size():
		puestos.append(global_position + lados[mini(i, lados.size() - 1)] - Vector2(0, PoseJugador.PIES_BAJO_NODO))
		antes.append((cuerpos[i] as Node2D).global_position)
	# formacion los deja QUIETOS en su puesto mientras el lider no se mueva (party_trail); se les devuelve a donde estaban
	# y van andando hasta alli.
	if sequito.has_method("formacion"):
		sequito.call("formacion", puestos, Vector2.DOWN)
	for i in cuerpos.size():
		var c: Node2D = cuerpos[i]
		c.global_position = antes[i]
		var mira: Vector2 = (global_position - (puestos[i] as Vector2) - Vector2(0, PoseJugador.PIES_BAJO_NODO)).normalized()
		c.set("_facing", mira)
		var mu = c.get("_muneco")
		if mu != null:
			_anda.append([c, mu, antes[i], puestos[i], mira, false, ANDA, ANDA + 0.8])


# EL CAPULLO: la forma (ancho por el medio, en punta arriba y abajo) en celdas de P, con sus facetas.
func _hacer_capullo() -> void:
	var filas: int = int(ALTO_CAP / P)
	var mitad: int = int(ANCHO_CAP / P) + 1
	var dentro: Dictionary = {}
	for iy in filas + 1:
		var yy: float = (float(iy) * P - ALTO_CAP * 0.5) / (ALTO_CAP * 0.5)
		var hw: float = ANCHO_CAP * pow(maxf(0.0, 1.0 - yy * yy), 0.6)
		for ix in range(-mitad, mitad):
			if absf((float(ix) + 0.5) * P) <= hw:
				dentro[Vector2i(ix, iy)] = true
	for c in dentro:
		var id: Vector2i = _faceta(c)
		var tono: int = posmod(id.x * 7 + id.y * 13, 3)
		if c.x < -2:
			tono = maxi(0, tono - 1)   # la luz le da por la izquierda
		elif c.x > 3:
			tono = mini(2, tono + 1)
		var junta: bool = _faceta(c + Vector2i(1, 0)) != id or _faceta(c + Vector2i(0, 1)) != id
		var canto: bool = not (dentro.has(c + Vector2i(1, 0)) and dentro.has(c + Vector2i(-1, 0)) \
			and dentro.has(c + Vector2i(0, 1)) and dentro.has(c + Vector2i(0, -1)))
		_celdas.append([c.x, c.y, tono, junta, canto])


# La faceta de una celda: la semilla mas cercana de una rejilla de 4 celdas, cada una movida un poco (siempre la misma).
func _faceta(c: Vector2i) -> Vector2i:
	var g := Vector2i(floori(c.x / 4.0), floori(c.y / 4.0))
	var mejor := Vector2i.ZERO
	var d_min: float = INF
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var s: Vector2i = g + Vector2i(ox, oy)
			var h: int = absi(s.x * 73856093 ^ s.y * 19349663)
			var p := Vector2(s.x * 4 + (h % 4), s.y * 4 + ((h / 4) % 4))
			var d: float = p.distance_squared_to(Vector2(c))
			if d < d_min:
				d_min = d
				mejor = s
	return mejor


# Las grietas del capullo (paseos de celda en celda hacia fuera) y las del numero (zigzag desde el centro).
func _hacer_grietas() -> void:
	var filas: int = int(ALTO_CAP / P)
	for k in 7:
		var c := Vector2i(_rng.randi_range(-3, 3), _rng.randi_range(filas / 4, filas * 3 / 4))
		var hacia := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		var camino: Array = [c]
		for paso in _rng.randi_range(9, 16):
			var d := Vector2(hacia.x + _rng.randf_range(-0.9, 0.9), hacia.y + _rng.randf_range(-0.9, 0.9))
			c += Vector2i(signi(roundi(d.x)), signi(roundi(d.y)))
			camino.append(c)
		_grietas_cap.append(camino)
	for k in 4:
		var a: float = TAU * float(k) / 4.0 + _rng.randf_range(-0.5, 0.5)
		var pts: Array = [Vector2.ZERO]
		var p := Vector2.ZERO
		for j in 4:
			p += Vector2(cos(a), sin(a) * 0.45) * _rng.randf_range(4.0, 7.0) + Vector2(_rng.randf_range(-2, 2), _rng.randf_range(-1.5, 1.5))
			pts.append(p)
		_grietas_num.append(pts)


func _process(delta: float) -> void:
	if _acabado:
		return
	if not is_instance_valid(_actor) or not is_instance_valid(_mu):
		_acabar()
		return
	var antes: float = _t
	_t += minf(delta, 0.05)
	if antes < SONIDO_T and _t >= SONIDO_T:
		if _mia:
			Sonido.menus.pedir(SONIDO)
		else:
			_sonar_desde_fuera()
	_poner()
	queue_redraw()
	if _t >= FIN:
		_acabar()


# (18/12, el jefe: "como lo vera otro jugador desde fuera?" -> que lo oiga tambien, mas bajo y segun lo lejos que este)
# La misma mezcla, pero en el mundo: sale del circulo y se apaga con la distancia. Va colgada del pueblo (no de esto, que
# se borra al acabar y la cola de la musica aun suena) y se borra sola al terminar.
const FUERA_DB := -8.0
const FUERA_LEJOS := 700.0


func _sonar_desde_fuera() -> void:
	var st: AudioStream = load("res://audio/ui/ui_%s_v1.wav" % SONIDO) as AudioStream
	if st == null or get_parent() == null:
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = st
	p.bus = "SFX"
	p.volume_db = FUERA_DB
	p.max_distance = FUERA_LEJOS
	p.attenuation = 1.5
	get_parent().add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	p.play()


func _input(ev: InputEvent) -> void:
	if not _mia or _acabado or _t < 0.3:
		return
	var salta: bool = (ev is InputEventMouseButton and ev.pressed) or ev.is_action_pressed("ui_accept") \
		or ev.is_action_pressed("ui_cancel")
	if salta:
		get_viewport().set_input_as_handled()
		Sonido.menus.callar(SONIDO)
		_acabar()


static func _escalon(x: float, n: float = 6.0) -> float:
	return ceilf(clampf(x, 0.0, 1.0) * n) / n


func _elevado() -> float:
	if _t < SUBE:
		return 0.0
	if _t < BAJA:
		return roundf(ELEVA * _escalon((_t - SUBE) / 0.6, 4.0) / P) * P
	return roundf(ELEVA * (1.0 - _escalon((_t - BAJA) / 0.5, 4.0)) / P) * P


# Cuanto tiembla (px): los latidos de las runas, el crujir y el estallido.
func _temblor() -> float:
	var f: float = 0.0
	for rt in RUNA_T:
		var d: float = _t - float(rt)
		if d >= 0.0 and d < 0.15:
			f = maxf(f, 1.0)
	if _t >= CRUJE and _t < ESTALLA:
		f = maxf(f, ceilf((_t - CRUJE) / (ESTALLA - CRUJE) * 2.0))
	var de: float = _t - ESTALLA
	if de >= 0.0 and de < 0.45:
		f = maxf(f, ceilf(6.0 * (1.0 - de / 0.45)))
	return f


func _sacudida(f: float) -> Vector2:
	if f <= 0.0:
		return Vector2.ZERO
	return Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1)) * f


func _poner_pose(mu: Node2D, nombre: String) -> void:
	mu.set("mandado", false)
	mu.call("animar", nombre)
	mu.set("mandado", true)


func _poner() -> void:
	# --- LOS QUE ANDAN ---
	if _mia and not _apartados and _t >= ANDA:
		_apartados = true
		_apartar_a_los_mios()
	for k in range(_anda.size() - 1, -1, -1):
		var q: Array = _anda[k]
		if not is_instance_valid(q[0]) or not is_instance_valid(q[1]):
			_anda.remove_at(k)
			continue
		var cuerpo: Node2D = q[0]
		var mu: Node2D = q[1]
		var desde: Vector2 = q[2]
		var hasta: Vector2 = q[3]
		var u: float = clampf((_t - float(q[6])) / (float(q[7]) - float(q[6])), 0.0, 1.0)
		if u < 1.0 and desde.distance_to(hasta) > 2.0:
			cuerpo.global_position = desde.lerp(hasta, u)
			_poner_pose(mu, "walk_%d" % SpriteLienzo.dir8(hasta - desde))
			continue
		cuerpo.global_position = hasta
		cuerpo.set("_facing", q[4])
		if not bool(q[5]):
			_poner_pose(mu, "idle_%d" % SpriteLienzo.dir8(q[4]))
			mu.set("mandado", false)
		_anda.remove_at(k)
	# --- EL QUE SUBE ---
	_pies = to_local(_actor.global_position + Vector2(0, PoseJugador.PIES_BAJO_NODO))
	if _t >= ANDA or not _mia:
		var pose: String = "grito_0" if (_t >= ESTALLA and _t < BAJA + 0.3) else "idle_0"
		if _t >= ANDA and _Sdf.pose_que_sube(_mu, _t, SUBE, ESTALLA, BAJA):
			_pose = ""
		elif _t >= ANDA and pose != _pose:
			_pose = pose
			_poner_pose(_mu, pose)
		if _t >= ANDA:
			# sale del capullo BLANCO un instante (y vuelve a su color a escalones)
			var de: float = _t - ESTALLA
			var fl: float = (1.0 - _escalon(de / 0.25, 3.0)) if (de >= 0.0 and de < 0.25) else 0.0
			_mu.modulate = Color(1.0 + 1.6 * fl, 1.0 + 1.5 * fl, 1.0 + 1.2 * fl)
			var tiembla := Vector2.ZERO
			if _t >= CRUJE and _t < ESTALLA:
				tiembla = _sacudida(1.0)
			_mu.position = _base_mu + Vector2(0, -_elevado()) + tiembla
	_Sdf.celebran(_actor, _t, ESTALLA)
	# --- LAS RUNAS ---
	if _runas != null and is_instance_valid(_runas):
		var apaga: float = 1.0 - _escalon((_t - FUNDE) / (FIN - FUNDE), 4.0)
		for i in _Runas.N:
			_runas.luz[i] = _escalon((_t - float(RUNA_T[i])) / 0.25, 3.0) * apaga
		_runas.anillo = _escalon((_t - ANILLO) / 0.3, 3.0) * apaga
		_runas.blanco = (1.0 - _escalon((_t - ESTALLA) / 0.6, 4.0)) if _t >= ESTALLA else 0.0
		var lat: float = 0.0
		for rt in RUNA_T:
			var d: float = _t - float(rt)
			if d >= 0.0 and d < 0.4:
				lat = maxf(lat, 1.0 - d / 0.4)
		_runas.latido = _escalon(lat, 3.0)
		_runas.refrescar()
	# --- LA CAMARA (solo la del que sube) ---
	if _mia and _cam != null and is_instance_valid(_cam):
		var plano: int = 0
		var z: Vector2 = _z0
		var off := Vector2(0, -14)
		if _t < ANDA:
			z = _z0 * lerpf(1.0, 1.3, _t / ANDA)
		elif _t < ESTALLA:
			var c: float = smoothstep(0.0, 1.0, (_t - float(ACERCA[0])) / float(ACERCA[1]))
			z = _z0 * lerpf(1.3, 2.1, c)
			off = Vector2(0, lerpf(-14.0, -30.0, c))
			plano = 1 if _t < SUBE else 2
		elif _t < FUNDE:
			# (18/12, el jefe: "se le quita el zoom en el momento mas importante, cuando explota la crisalida") sigue cerca,
			# con un golpe de zoom al reventar que se asienta
			var g: float = 1.0 - _escalon((_t - ESTALLA) / 0.35, 4.0)
			z = _z0 * (2.1 + 0.25 * g)
			off = Vector2(0, -30)
			plano = 3
		else:
			# (18/12, el jefe: "en vez de echarse para atras la camara, que se le haga zoom al personaje y el fondo se vaya
			# poniendo negro, para que sea una transicion mas limpia" hasta el menu, que le tiene a el sobre negro)
			var u: float = clampf((_t - FUNDE) / (FIN - FUNDE - 0.1), 0.0, 1.0)
			# acaba JUSTO donde y como esta el muñeco grande del menu del altar (medido en el video: "que cuando se funde en
			# negro ya se este colocando en la posicion final; sigue saliendo un poco mas a la derecha y hay un salto")
			var e: float = u * u * (3.0 - 2.0 * u)
			z = (_z0 * 2.1).lerp(_z0 * ZOOM_MENU, e)
			off = Vector2(0, -30).lerp(OFF_MENU, e)
			plano = 4
		_cam.zoom = z
		_cam.offset = _off0 + off + _sacudida(_temblor())
		# el fondo a negro y el, por encima (Game le da su banda en cada fotograma antes que esto: se le sube despues)
		_oscuro = _escalon((_t - FUNDE) / (FIN - FUNDE - 0.15), 6.0) if _t >= FUNDE else 0.0
		if _negro != null:
			_negro.queue_redraw()
		if _oscuro > 0.0:
			_mu.z_index = Game.Z_ENCIMA_PERSONAJES + 20


func _acabar() -> void:
	if _acabado:
		return
	_acabado = true
	for q in _anda:
		if is_instance_valid(q[0]):
			(q[0] as Node2D).global_position = q[3]
		if is_instance_valid(q[1]):
			q[1].set("mandado", false)
	if is_instance_valid(_mu):
		_mu.position = _base_mu
		_mu.modulate = Color.WHITE
		_poner_pose(_mu, "idle_0")
		_mu.set("mandado", false)
	if _runas != null and is_instance_valid(_runas):
		for i in _Runas.N:
			_runas.luz[i] = 0.0
		_runas.anillo = 0.0
		_runas.blanco = 0.0
		_runas.latido = 0.0
		_runas.refrescar()
	if _mia and _cam != null and is_instance_valid(_cam):
		_cam.zoom = _z0
		_cam.offset = _off0
	if _al_acabar.is_valid():
		_al_acabar.call()
	queue_free()


# ============================================================
#  EL DIBUJO (local: el origen es el centro del circulo)
# ============================================================

func _q(v: Vector2) -> Vector2:
	return (v / P).floor() * P


func _draw() -> void:
	_dibujar_piedras()
	_dibujar_capullo()
	_dibujar_estallido()
	_dibujar_numero()


# Piedrecitas que suben del circulo mientras se eleva.
func _dibujar_piedras() -> void:
	if _t < SUBE or _t > ESTALLA + 0.1:
		return
	for p in _piedras:
		var d: float = _t - float(p[2])
		if d < 0.0:
			continue
		var y: float = -minf(float(p[3]), d * 16.0)
		draw_rect(Rect2(_q(Vector2(float(p[0]), float(p[1]) + y)), Vector2(P, P)), Color(0.50, 0.48, 0.50))


# La esquina de arriba a la izquierda de la celda (0,0) del capullo: centrado en el, con la punta de abajo en sus pies.
func _origen_cap() -> Vector2:
	return _q(_pies + Vector2(0, -_elevado() + P - ALTO_CAP))


func _dibujar_capullo() -> void:
	if _t < CAPULLO or _t >= ESTALLA:
		return
	var o: Vector2 = _origen_cap()
	var filas: int = int(ALTO_CAP / P)
	var avance: float = clampf((_t - CAPULLO) / (CERRADO - CAPULLO), 0.0, 1.0)
	var blanco: float = _escalon((_t - BRILLO) / (ESTALLA - BRILLO), 3.0) if _t >= BRILLO else 0.0
	# Se cierra por donde ya han pasado los hilos (subida_hilos.gd), a trozos.
	for c in _celdas:
		var iy: int = int(c[1])
		if avance < 1.0 and not _Hilos.tejida(int(c[0]), iy, filas, avance):
			continue
		var col: Color = C_ORO[int(c[2])]
		if bool(c[4]):
			col = C_CANTO
		elif bool(c[3]):
			col = C_JUNTA
		if blanco > 0.0:
			col = col.lerp(Color.WHITE, blanco)
		draw_rect(Rect2(o + Vector2(float(c[0]) * P, float(iy) * P), Vector2(P, P)), col)
	# Los hilos: de las runas a el, enroscandose; tejido ya, se quedan tenues por encima, como costuras.
	if blanco < 1.0:
		var runas: Array = []
		for i in _Runas.N:
			runas.append(_Runas.sitio(i))
		var brillo: float = 1.0 if avance < 1.0 else 0.45
		_Hilos.dibujar(self, avance, runas, o + Vector2(0, ALTO_CAP), ALTO_CAP, ANCHO_CAP, P, _q, brillo * (1.0 - blanco))
	_dibujar_grietas_cap(o)


# Las grietas del capullo, a la vez que las del numero, y la luz que sale de ellas.
func _dibujar_grietas_cap(o: Vector2) -> void:
	if _t < CRUJE:
		return
	var cr: float = clampf((_t - CRUJE) / (ESTALLA - CRUJE), 0.0, 1.0)
	var centro: Vector2 = o + Vector2(0, ALTO_CAP * 0.5)
	var parpadeo: bool = int(_t * 16.0) % 2 == 0
	for g in _grietas_cap:
		var cam: Array = g
		var hasta: int = int(ceilf(cr * float(cam.size())))
		for j in hasta:
			var c: Vector2i = cam[j]
			var p: Vector2 = o + Vector2(c.x * P, c.y * P)
			draw_rect(Rect2(p - Vector2(P, P), Vector2(P * 3, P * 3)), Color(C_LUZ[0], 0.35 + 0.25 * cr))   # el halo
			draw_rect(Rect2(p + Vector2(P, 0), Vector2(P, P)), C_CANTO)   # el canto de la raja, oscuro
			draw_rect(Rect2(p, Vector2(P, P)), C_GRIETA)
			# la luz que se escapa: rayos hacia fuera, cada vez mas largos
			if j % 2 == 0:
				var dir: Vector2 = (p - centro).normalized()
				var largo: int = int(2.0 + cr * 8.0) + (1 if parpadeo else 0)
				for r in range(1, largo + 1):
					var a: float = 0.75 * (1.0 - float(r) / float(largo + 1))
					draw_rect(Rect2(_q(p + dir * float(r) * P), Vector2(P, P)), Color(C_LUZ[0], a))


func _dibujar_estallido() -> void:
	var d: float = _t - ESTALLA
	if d < 0.0:
		return
	var pecho: Vector2 = _pies + Vector2(0, -ALTO_CAP * 0.5 - ELEVA)
	var runas: Array = []
	for i in _Runas.N:
		runas.append(_Runas.sitio(i))
	_Estallido.dibujar(self, d, pecho, _pies, runas, P, _q)   # rayos, tres ondas y columnas en las runas
	# El fogonazo (solo en la pantalla del que sube: a los demas no se les ciega)
	if _mia and d < 0.22:
		draw_rect(Rect2(pecho - Vector2(900, 600), Vector2(1800, 1200)), Color(1.0, 0.96, 0.84, 0.6 * (1.0 - _escalon(d / 0.22, 3.0))))
	# EL PILAR: de sus pies al cielo, ancho al empezar y cada vez mas fino.
	if d < 0.9:
		var u: float = d / 0.9
		var ancho: float = maxf(P, floorf(lerpf(28.0, 2.0, u) / P) * P)
		var x: float = _q(Vector2(_pies.x - ancho * 0.5, 0)).x
		draw_rect(Rect2(x, _pies.y - 700, ancho, 700), Color(C_LUZ[1], 0.5 * (1.0 - u)))
		draw_rect(Rect2(x + floorf(ancho * 0.3 / P) * P, _pies.y - 700, maxf(P, floorf(ancho * 0.4 / P) * P), 700),
			Color(C_LUZ[0], 0.85 * (1.0 - u)))
	# LA ONDA que barre el suelo (aplastada, como el circulo).
	if d < 0.8:
		var u: float = d / 0.8
		_elipse(_pies, Vector2(12.0 + u * 160.0, (12.0 + u * 160.0) * 0.5), Color(C_LUZ[0], 0.85 * (1.0 - _escalon(u, 4.0))))
		_elipse(_pies, Vector2(6.0 + u * 110.0, (6.0 + u * 110.0) * 0.5), Color(C_LUZ[1], 0.55 * (1.0 - _escalon(u, 4.0))))
	# Los PEDAZOS del capullo: de cada celda hacia fuera, y caen.
	if not _roto:
		_roto = true
		var o: Vector2 = _origen_cap()
		var centro: Vector2 = o + Vector2(0, ALTO_CAP * 0.5)
		for c in _celdas:
			var p: Vector2 = o + Vector2(float(c[0]) * P, float(c[1]) * P)
			var v: Vector2 = (p - centro).normalized() * _rng.randf_range(40.0, 130.0) + Vector2(0, -40)
			_pedazos.append([p, v, int(c[2])])
		var num: Vector2 = _sitio_numero()
		for i in 36:
			var desde := Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-5, 5))
			_trozos.append([num + desde, desde.normalized() * _rng.randf_range(30.0, 80.0) + Vector2(0, -30), _rng.randi() % 2])
	if d < 1.2:
		var ve: bool = not (d > 0.75 and int(_t * 24.0) % 2 == 0)
		if ve:
			for pz in _pedazos:
				var p: Vector2 = (pz[0] as Vector2) + (pz[1] as Vector2) * d + Vector2(0, 140.0 * d * d)
				draw_rect(Rect2(_q(p), Vector2(P, P)), C_ORO[int(pz[2])])
	# Las chispas, del pecho.
	for ch in _chispas:
		var dura: float = float(ch[1])
		if d >= dura:
			continue
		var u: float = d / dura
		if u > 0.75 and int(_t * 24.0) % 2 == 0:
			continue
		var p: Vector2 = pecho + (ch[0] as Vector2) * (1.0 - pow(1.0 - u, 2.0)) + Vector2(0, 50.0 * u * u)
		draw_rect(Rect2(_q(p), Vector2(P, P)), C_LUZ[int(ch[2])])


func _elipse(c: Vector2, r: Vector2, col: Color) -> void:
	var hechos: Dictionary = {}
	var n: int = int(maxf(24.0, r.x * 1.2))
	for k in n:
		var a: float = TAU * float(k) / float(n)
		var p: Vector2 = _q(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		if hechos.has(p):
			continue
		hechos[p] = true
		draw_rect(Rect2(p, Vector2(P, P)), col)


# ============================================================
#  EL NUMERO: encima de su cabeza (por encima del capullo)
# ============================================================

func _sitio_numero() -> Vector2:
	return _pies + Vector2(0, -ALTO_CAP - 16.0 - ELEVA)


func _dibujar_numero() -> void:
	if _t < SUBE:
		return
	var f: Font = ThemeDB.fallback_font
	if f == null:
		return
	var c: Vector2 = _sitio_numero()
	var d: float = _t - ESTALLA
	if d < 0.0:
		# Sale en cuanto se acerca la camara y tiembla; desde CRUJE, mas, y le crecen las grietas (a la vez que al capullo).
		var cr: float = clampf((_t - CRUJE) / (ESTALLA - CRUJE), 0.0, 1.0)
		var tiembla := Vector2.ZERO
		if int(_t * 12.0) % 3 == 0 or cr > 0.0:
			tiembla = Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1)) * (1.0 + ceilf(cr * 2.0))
		var entra: float = _escalon((_t - SUBE) / 0.15, 3.0)
		_letrero(f, "NIVEL %d" % (_nivel - 1), c + tiembla, int(round(lerpf(6.0, float(TAM_NUM), entra))), C_NUM)
		if cr > 0.0:
			_grietas_numero(c + tiembla, cr)
		return
	# Los trozos del viejo, despedidos.
	if d < 0.7:
		for tr in _trozos:
			var p: Vector2 = (tr[0] as Vector2) + (tr[1] as Vector2) * d + Vector2(0, 150.0 * d * d)
			draw_rect(Rect2(p.floor(), Vector2(1, 1) * P * 0.5), C_NUM if int(tr[2]) > 0 else C_LUZ[2])
	# El nuevo: cae grande y se asienta.
	if d >= 0.12 and _t < FIN - 0.15:
		var e: float = _escalon((d - 0.12) / 0.16, 4.0)
		_letrero(f, "NIVEL %d" % _nivel, c, int(round(lerpf(20.0, float(TAM_NUM) + 2.0, e))), C_LUZ[1])


func _grietas_numero(c: Vector2, cr: float) -> void:
	for g in _grietas_num:
		var pts: Array = g
		var hasta: float = cr * float(pts.size() - 1)
		for k in pts.size() - 1:
			if float(k) >= hasta:
				break
			var a: Vector2 = c + (pts[k] as Vector2)
			var b: Vector2 = c + (pts[k + 1] as Vector2)
			var n: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
			var u_max: float = minf(1.0, hasta - float(k))
			for j in n:
				var u: float = float(j) / float(n)
				if u > u_max:
					break
				var p: Vector2 = a.lerp(b, u).floor()
				draw_rect(Rect2(p, Vector2.ONE), Color(0.08, 0.05, 0.03))
				draw_rect(Rect2(p + Vector2(0, -1), Vector2.ONE), Color(C_GRIETA, 0.9))


func _letrero(f: Font, txt: String, centro: Vector2, tam: int, col: Color) -> void:
	var an: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos: Vector2 = (centro + Vector2(-an * 0.5, tam * 0.35)).floor()
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, maxi(2, tam / 4), Color(0.10, 0.06, 0.02))
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, col)
