# ============================================================
#  remote_enemy.gd
#  EL CUERPO de un enemigo del HOST visto en MI mundo (multijugador, hito 5.1).
#
#  Gemelo de remote_player.gd pero para bichos: en multi los enemigos los SIMULA el host
#  (IA, spawns, aforo) y aqui solo se PINTAN. Deliberadamente LIGERO: un ColorRect con el
#  color y el tamaño que el host calculo (data.color_visual / escala_visual), sin IA, sin
#  colision, sin vision, sin combate. NO entra en el grupo "enemy" ni "corpse": es un
#  fantasma visual que se mueve donde diga la red.
#
#  La posicion llega por RPC (Net.enemigos._tick_enemigos) a ritmo de red; entre paquete y paquete se
#  INTERPOLA hacia el ultimo objetivo, igual que remote_player.
#
#  5.1 = SOLO ver los mismos bichos en las mismas posiciones. El combate replicado (barras,
#  turnos, muerte, extraccion) son sub-fases posteriores (ver docs/MULTIJUGADOR.md).
# ============================================================

extends Node2D

const SUAVIZADO := 14.0   # rapidez del lerp hacia el objetivo (igual que remote_player)
const SALTO := 200.0      # salto grande = teletransporte, no cruzar el mapa deslizandose

var _objetivo := Vector2.INF   # ultimo destino recibido; INF = aun no ha llegado ninguno
var _cuerpo: ColorRect = null
var muerto := false            # ya es cadaver (lo dice quien simula el piso)

# --- Lo que lo hace PELEABLE y EXTRAIBLE (hito 5.3) -------------------------------------------
# Con solo un ColorRect no se podia ni pulsar F encima: player.interaccion._mas_cercano_en_grupo busca por
# grupo, y Game.recolectar.start_extraction aborta sin 'data'. Ahora el alta de red trae la RUTA del .tres y
# la 't', que es TODO lo que hace falta para reconstruir sus stats (load() cachea, asi que sale la
# misma instancia de EnemyData que en la maquina que lo simula).
var data: EnemyData = null
var current_t: float = 0.5
var extracted: bool = false    # lo mira player.interaccion._mas_cercano_en_grupo para no ofrecerlo dos veces
var radio_extra: float = 0.0   # los elites son mas gordos: se descuenta al medir la distancia
# Vida arrastrada y bandera de jefe: Game.en_pelea._abrir_pelea las lee con "in", asi que un espejo con
# estos campos se puede pasar TAL CUAL a _abrir_pelea como si fuera un enemigo real.
var hp_restante: float = -1.0
var es_boss: bool = false
# MUTANTE (mini-jefe). Parte del contrato del grupo "enemy" igual que es_boss: Game.en_pelea._abrir_pelea lo
# lee con get() para montarle sus multiplicadores, asi que sin esto el invitado pelearia una rata
# normal donde el anfitrion tiene un mutante con el triple de vida. Llega en el alta (Net.enemigos._datos_enemigo).
var mutante: bool = false
# CUAL de su arbol (06/10): brotado, punzante... Llega en el alta y en el aviso de 'muta'.
var mutacion: StringName = &""
var _aura_mut: CPUParticles2D = null


# Lo que crece su cuerpo por ser mutante (el mismo x de su dibujo).
func _mult_cuerpo() -> float:
	return float(EnemyData.mult_mutante(es_boss, _grado())["escala"]) if mutante else 1.0


# Desde donde mide su golpe (el puntito azul de la lamina), respecto al nodo. Solo si tiene el cuerpo marcado.
func centro_golpe() -> Vector2:
	return data.centro_golpe_en(_mult_cuerpo(), Vector2.from_angle(_mira)) if data != null and data.tiene_cuerpo() else Vector2.ZERO


# SU CAJA para Cuerpos.caja_de, la misma que en enemy.caja_cuerpo: el cuerpo marcado si lo tiene, girado hacia donde mira.
func caja_cuerpo() -> Rect2:
	if data != null and data.tiene_cuerpo():
		return data.cuerpo_en(_mult_cuerpo(), Vector2.from_angle(_mira))
	var m: float = Cuerpos.MEDIO_BASE + float(radio_extra)
	return Rect2(-m, -m, m * 2.0, m * 2.0)


func _grado() -> int:
	return data.grado_de(mutante, mutacion) if data != null else (1 if mutante else 0)
# Los cristales que lleva comidos (ver ComerCristales): solo para pintar su "cargado". La cuenta de verdad
# la lleva quien simula el piso; aqui llega por red (Net.enemigos.carga_enemigo y el alta).
var carga: float = 0.0

# --- DIRECCION (hito 5.4) ---------------------------------------------------------------------
# Mismos numeros y colores que enemy.gd: lo que ve el que simula el piso y lo que ve el que solo
# lo espeja tiene que ser LO MISMO, o uno de los dos juega a ciegas. Por eso el cono de vision se
# dejo de pintar EN LOS DOS SITIOS a la vez (ver enemy._crear_indicadores): aqui solo queda la
# linea de hacia donde mira.
const COLOR_LINEA := Color(1.0, 1.0, 0.0)
const COLOR_LINEA_AVISO := Color(1.0, 0.3, 0.1)

var _linea: Line2D = null
var _mira: float = 0.0            # ultimo angulo recibido
# LA CAJA CON LA QUE CHOCAS (08/10, playtest: "la hitbox de colision entre mi personaje y el Rey Slime esta mal; te metes
# dentro"). El espejo era solo dibujo y en multi se le atravesaba entero. Ahora lleva la misma caja que el bicho de
# verdad (enemy.mutacion_bicho._aplicar_colision): la forma de su generador, o 32 x escala; las alargadas giran con el. Capa 2, la de
# los enemigos, que es la que vigila el jugador. Fuera al quedar cadaver.
var _choque: AnimatableBody2D = null
var _choque_forma: CollisionShape2D = null
var _choque_gira: bool = false
var _avisando: bool = false       # esta telegrafiando el golpe

# --- SPRITE (el mismo que ve quien simula el piso) --------------------------------------------
# Este espejo naciO siendo un ColorRect a proposito, cuando TODOS los bichos lo eran. En cuanto los
# enemigos pasaron a dibujarse por codigo eso dejo de valer: el anfitrion veia slimes, ratas,
# jabalies y trents, y el invitado cuadrados de colores. Mismo bicho, dos juegos distintos.
#
# No hace falta mandar nada nuevo por el cable: el alta ya trae la RUTA del .tres y la 't' (ver
# Net.enemigos._datos_enemigo), que es exactamente lo que necesita el generador para sacar el MISMO sprite,
# pixel por pixel, en las dos maquinas.
var _sprite: AnimatedSprite2D = null
var _anim_actual: String = ""
var _mov: bool = false            # se esta moviendo (se deduce de los paquetes de posicion)
const _AVISO_TINTE := Color(1.0, 0.45, 0.30)     # el mismo que enemy.gd
# --- EL CONTRATO DEL GRUPO "enemy" -----------------------------------------------------------
# Todo esto se llama igual que en enemy.gd A PROPOSITO. Al entrar en el grupo "enemy" hay que
# cumplir su contrato ENTERO, porque varios sistemas recorren el grupo y leen estos campos a pelo:
#   _combat_triggered -> el culling y vecinos() del piso
#   zona_idx          -> dungeon_floor.poblacion.enemigos_en_zona (aforo por sala)
#   es_boss           -> el reciclador, para no borrar al jefe
#   esta_muerto()     -> vecinos() y las manadas
# Si falta alguno, el juego revienta con "Invalid access to property" en cuanto alguien lo mire.
var _combat_triggered: bool = false    # se la reservo el dueño y la estoy peleando yo
# De QUIEN es la pelea en la que esta metido (0 = suelto), segun el tick del dueño. No es lo mismo que
# _combat_triggered: ese es "la peleo YO"; esto es "la pelea alguien", y es lo que dice a que pelea
# unirse al tocarlo y con quien atarlo en las lineas. Ver Net.peleas.pelea_de_enemigo.
var pelea_de: int = 0
var zona_idx: int = -1                 # no soy de ninguna sala: la ocupacion la lleva el dueño
# Espadazo en curso contra este espejo: lo que queda para pedirle la pelea a su dueño (-1 = nada
# pendiente). Ver atacado_por_jugador.
var _peticion_t: float = -1.0
var _pidiendo_pelea: bool = false
# Rastro del elemento (null si no es elemental). Espejo de enemy._fx_elem.
var _fx_elem: CPUParticles2D = null


func _ready() -> void:
	z_as_relative = false
	z_index = Game.Z_PERSONAJES   # a la altura del jugador y los bichos reales (ver Game.Z_PERSONAJES)
	# Marca para que el piso NO me meta en su foto y para que la IA de los bichos DE VERDAD me
	# ignore (no soy compañero suyo, soy el dibujo de otra maquina). Estoy en los grupos
	# enemy/corpse solo para que se me pueda atacar y extraer.
	set_meta("es_espejo", true)

	_cuerpo = ColorRect.new()
	_cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cuerpo)
	_redimensionar(32.0)

	_sprite = AnimatedSprite2D.new()
	_sprite.visible = false
	# El sprite generado va a 1 celda = 1 pixel y lo AMPLIA este nodo: sin filtro NEAREST el
	# escalado lo interpola y el pixel-art sale borroso.
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	# Linea de direccion (hacia donde mira), delante del cuerpo.
	_linea = Line2D.new()
	_linea.add_point(Vector2.ZERO)
	_linea.add_point(Vector2(26.0, 0.0))
	_linea.width = 3.0
	_linea.default_color = COLOR_LINEA
	add_child(_linea)


# Aspecto que ya calculo quien simula el piso: color base+tinte por 't' y lado del cuerpo (los
# elites son mas grandes). Asi se ve IGUAL en las dos maquinas sin tirar otra 't'.
#
# El ELEMENTO llega como id (no como color) y el rastro se monta aqui con la misma paleta que el
# host: ver enemy.aspecto_red. Sin esto el invitado no veia arder al slime de fuego.
func configurar(color: Color, lado: float, elem: int = Elementos.Elemento.NINGUNO,
		einten: float = 1.0) -> void:
	if _cuerpo != null:
		_cuerpo.color = color
		_redimensionar(lado)
	if _linea != null and color.a <= 0.0:
		_linea.visible = false   # (14/12) el invisible a proposito (el trozo de muro), sin raya, como en enemy.gd
	radio_extra = maxf(0.0, (lado - 32.0) * 0.5)
	_pintar_elemento(elem, einten, lado)


# Mismo rastro que el bicho real (ver enemy.mutacion_bicho._crear_fx_elemental), con el alto atado al lado del
# cuerpo para que un elite grande no lleve particulas de enano.
func _pintar_elemento(elem: int, einten: float, lado: float) -> void:
	if _fx_elem != null:
		_fx_elem.queue_free()
		_fx_elem = null
	if not Elementos.tiene_color(elem):
		return
	_fx_elem = Particulas.ascendentes(self, Elementos.color(elem),
		clampf(einten, 0.0, 1.0), maxf(8.0, lado))


# Los datos con los que se puede pelear/extraer. 'ruta' es el .tres del EnemyData.
#
# 'vision' y 'medio_angulo' ya no se usan (eran para dibujar el cono, que se quito): se dejan en la
# firma porque el alta que manda el dueño los sigue trayendo (ver Net.enemigos._datos_enemigo) y quitarlos de
# aqui obligaria a tocar el mensaje — y dos maquinas con builds distintas dejarian de entenderse.
func aplicar_datos(ruta: String, t: float, ya_muerto: bool, _vision: float = 130.0,
		_medio_angulo: float = 50.0, mut: bool = false, mutid: String = "") -> void:
	if not ruta.is_empty():
		data = load(ruta) as EnemyData
	current_t = t
	mutante = mut
	mutacion = StringName(mutid) if mut else &""
	_montar_sprite()
	_marcar_mutante()
	if ya_muerto:
		marcar_cadaver()
	else:
		add_to_group("enemy")
		_montar_choque()


# La caja de choque (ver _choque). Se rehace si cambia el bicho (una mutacion le cambia la escala).
func _montar_choque() -> void:
	if data == null or muerto:
		return
	var tam: Vector2 = SpritesEnemigo.tam_cuerpo(data)
	if tam == Vector2.ZERO:
		tam = Vector2.ONE * (Cuerpos.MEDIO_BASE + radio_extra) * 2.0
	var centro := Vector2.ZERO
	if data.tiene_cuerpo():   # el marcado a mano manda (09/10), igual que en enemy.mutacion_bicho._aplicar_colision
		var rc: Rect2 = data.cuerpo_en(_mult_cuerpo())
		tam = rc.size
		centro = rc.get_center()
	if _choque == null:
		_choque = AnimatableBody2D.new()
		_choque.sync_to_physics = false
		_choque.collision_layer = 2   # la de los enemigos (enemy.gd): la que vigila el jugador
		_choque.collision_mask = 0
		_choque_forma = CollisionShape2D.new()
		_choque_forma.shape = RectangleShape2D.new()
		_choque.add_child(_choque_forma)
		add_child(_choque)
	(_choque_forma.shape as RectangleShape2D).size = tam
	_choque_forma.position = centro
	_choque_gira = maxf(tam.x, tam.y) / maxf(1.0, minf(tam.x, tam.y)) >= 1.3
	_choque_forma.rotation = (_mira - PI * 0.5) if _choque_gira else 0.0


func _quitar_choque() -> void:
	if _choque != null:
		_choque.queue_free()
	_choque = null
	_choque_forma = null


# El sprite, con la MISMA receta que enemy.gd: quien dibuja a quien lo decide SpritesEnemigo (el
# arte de verdad manda; si no, el generador de su familia o de su sprite_gen; si no hay ninguno, se
# queda el ColorRect de siempre). Y como el color y la 't' son los del host, sale identico.
func _montar_sprite() -> void:
	if data == null or _sprite == null:
		return
	var frames: SpriteFrames = SpritesEnemigo.frames_de(data, current_t, mutante, mutacion)
	if frames == null:
		return
	_cuerpo.visible = false
	_sprite.visible = true
	_sprite.sprite_frames = frames
	SpritesEnemigo.poner_parpados(_sprite, data, current_t, mutante, mutacion)   # los mismos que en el mapa
	HumoToxico.poner(_sprite, HumoToxico.modo_de(data, mutante, mutacion), data.color_visual(current_t))
	NeblinaFria.poner(_sprite, NeblinaFria.lleva(data, mutante, mutacion))   # (la neblina del aura fria)
	# Y SU SOMBRA (16/11), igual que en enemy.gd.
	SombraSuelo.poner_en_enemigo(_sprite, SpritesEnemigo.tam_cuerpo(data), SombraSuelo.escala_sin_mutante(data),
		SombraSuelo.vuela_de(data, mutante, mutacion))
	# La textura generada NO es 1 pixel = 1 unidad de mundo: cada generador dice cuanto escalarla.
	# Y NO se vuelve a estirar con escala_visual: los generadores ya dibujan al bicho grande con mas
	# celdas, que es lo que mantiene el pixel del mismo tamaño para todos.
	var esc: float = SpritesEnemigo.escala_de(data)
	if SpritesEnemigo.hay_que_estirar(data):
		esc *= maxf(0.1, data.escala_visual)
	# El x1.2 del MUTANTE va aparte y SIEMPRE, estire o no el resto. Misma excepcion (y mismo
	# porque) que en enemy._marcar_mutante: sin esto, el mini-jefe se veria del tamaño de siempre en
	# la pantalla del invitado y solo el anfitrion sabria que es enorme.
	# (Salvo el que trae SPRITE DE MUTANTE propio, ya dibujado a su tamaño: ver SpritesEnemigo.mutante_propio.)
	if mutante and not SpritesEnemigo.mutante_propio(data, mutacion):
		esc *= float(EnemyData.mult_mutante(es_boss, _grado())["escala"])
	_sprite.scale = Vector2.ONE * esc
	# La linea amarilla es el apaño de los CUADRADOS: quien tiene cara no la necesita, y ademas mide
	# 26 unidades fijas (un mastil en una rata, invisible dentro del Rey Slime). El aviso del golpe,
	# que es lo OTRO que contaba la linea, pasa al tinte -- igual que en enemy.gd.
	if _linea != null:
		_linea.visible = false
	_actualizar_animacion()


# El tinte y el aura roja del MUTANTE, calcados de enemy._marcar_mutante (constantes incluidas: se
# leen de alli para que no puedan discrepar). Lo que ve el que simula el piso y lo que ve el que solo
# lo espeja tiene que ser LO MISMO.
const _ENEMY_GD := preload("res://scripts/actors/enemy/enemy.gd")

func _marcar_mutante() -> void:
	if not mutante:
		return
	_cuerpo.modulate = _tinte_reposo()
	if _sprite != null:
		_sprite.modulate = _tinte_reposo()
	# CON SPRITE PROPIO, sin aura (ver EnemyData.marca_de_mutante); la que llevara de antes, fuera.
	if data == null or not data.marca_de_mutante(true, mutacion):
		if is_instance_valid(_aura_mut):
			_aura_mut.queue_free()
		_aura_mut = null
		return
	if is_instance_valid(_aura_mut):
		return   # (el que pasa a la 2a ya la lleva)
	_aura_mut = Particulas.ascendentes(self, EnemyData.MUT_AURA, 1.0,
		32.0 * maxf(0.1, data.escala_visual
			* float(EnemyData.mult_mutante(es_boss, _grado())["escala"])) if data != null else 32.0)


# El LATIDO del mutante. Sale de EnemyData, que es de donde lo sacan tambien el nodo del mapa y la
# figura de combate. Aqui hace ademas la misma falta que alli: aplicar_estado_visual reescribe el
# modulate del sprite en cada tick de posiciones, asi que un color puesto una sola vez al nacer se
# borra al primer paquete.
func _tinte_reposo() -> Color:
	if not mutante:
		return _ENEMY_GD.tinte_cargado(carga)
	return EnemyData.tinte_mutante() if data != null and data.marca_de_mutante(true, mutacion) else Color.WHITE


# LO QUE HACE AL COMER, visto desde aqui (lo manda quien simula el piso, ver Net.enemigos):
#   'come'  = empieza a comerse un cristal: el picoteo con esquirlas, como en enemy.gesto_comer.
#   'carga' = se lo ha tragado: su carga nueva (el brillo de "cargado").
#   'muta'  = muta en vivo: lo mismo que enemy.mutar, con la transformacion si dur > 0.
func _alto_fotograma() -> float:
	if _sprite == null or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(_sprite.animation):
		return 0.0
	var tx: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
	return float(tx.get_height()) if tx != null else 0.0


func aviso_comer(tipo: String, valor: float, extra: String = "") -> void:
	if muerto or data == null:
		return
	match tipo:
		"come":
			ComerCristales.gesto(self, _sprite, Vector2.RIGHT.rotated(_mira), valor)
		"carga":
			carga = valor
			if _sprite == null or not _sprite.visible:
				_cuerpo.modulate = _tinte_reposo()
		"muta":
			# 'extra' = "<de donde>><a donde>" (06/10; una version vieja manda solo el destino).
			var partes: PackedStringArray = extra.split(">")
			var desde_red: StringName = StringName(partes[0]) if partes.size() > 1 else mutacion
			extra = partes[partes.size() - 1]
			if mutante and StringName(extra) == mutacion:
				return
			var esc_antes: Vector2 = _sprite.scale if _sprite != null else Vector2.ONE
			var alto_antes: float = _alto_fotograma()
			var mult_antes: float = float(EnemyData.mult_mutante(es_boss, _grado())["escala"]) if mutante else 1.0
			mutante = true
			mutacion = StringName(extra)
			# El lado que llego en el alta (radio_extra = (lado - 32) / 2), con la escala de su mutacion nueva.
			var lado: float = (radio_extra * 2.0 + 32.0) / mult_antes \
				* float(EnemyData.mult_mutante(es_boss, _grado())["escala"])
			radio_extra = maxf(0.0, (lado - 32.0) * 0.5)
			_montar_sprite()     # vuelve a sacar el sprite y la escala, ya de mutante
			_montar_choque()
			_marcar_mutante()
			# Que arranque del tamaño que SE VEIA (el sprite nuevo viene dibujado a otro tamaño).
			var alto_ahora: float = _alto_fotograma()
			if alto_antes > 0.0 and alto_ahora > 0.0:
				esc_antes = esc_antes * (alto_antes / alto_ahora)
			if valor > 0.0 and not _ENEMY_GD.gesto_transformacion(self, _sprite, Vector2.RIGHT.rotated(_mira), desde_red, valor):
				_ENEMY_GD.animar_transformacion(_sprite, esc_antes, valor, self)


# SU EMBESTIDA, OIDA DESDE AQUI. El sonido de embestir lo pone enemy.persecucion._sonar_embestida, que solo corre
# donde se simula el piso: con un trabajador de dueño (sin audio) nadie la oia. Llega como un contador
# en el tick, igual que el golpe del jugador espejo (remote_player.aplicar_pose): un contador aguanta
# paquetes perdidos y el primero que llega solo se apunta, para no sonar al aparecer.
var _embiste_seq: int = -1

func aplicar_embestida(seq: int) -> void:
	if seq == _embiste_seq:
		return
	var nueva: bool = _embiste_seq >= 0
	_embiste_seq = seq
	if not nueva or muerto or data == null:
		return
	var peso: float = _RemotoJugador.peso_de_oido(self)
	if peso > 0.0:
		Sonido.golpe("", data.fx_basico if data.fx_basico >= 0 else CombatFX.Estilo.MELEE, peso)


const _RemotoJugador = preload("res://scripts/actors/player/remote_player.gd")


# Hacia donde mira, si esta avisando el golpe y si esta EMBISTIENDO. Llega en cada tick de posiciones.
#
# 'embistiendo' viaja aparte del aviso desde el 20/09: son dos cosas distintas (el aviso dura 0,15 s
# y se apaga cuando el gesto EMPIEZA) y sacar la animacion de ataque del aviso hacia que el invitado
# viera el golpe en un parpadeo. El valor por defecto deja funcionando a un PC con la version vieja
# (mandaria seis campos): se ve como antes, no revienta.
func aplicar_estado_visual(ang: float, avisando: bool, embistiendo: bool = false) -> void:
	_mira = ang
	if _choque_gira and _choque_forma != null:
		_choque_forma.rotation = ang - PI * 0.5
	_avisando = avisando
	_embistiendo = embistiendo
	if muerto:
		return
	if _sprite != null and _sprite.visible:
		# En reposo, lo que diga _tinte_reposo (un mutante late en carmesi); el aviso manda por
		# encima. Igual que en enemy._actualizar_indicadores, y por el mismo motivo.
		_sprite.modulate = _AVISO_TINTE if avisando else _tinte_reposo()
		_actualizar_animacion()
		return
	if mutante or carga > 0.0:
		_cuerpo.modulate = _tinte_reposo()
	if _linea != null:
		_linea.rotation = ang
		_linea.default_color = COLOR_LINEA_AVISO if avisando else COLOR_LINEA


# La animacion que toca. La REGLA la decide SpritesEnemigo, la misma que usa el bicho de verdad:
# dos copias divergen y entonces cada jugador ve al mismo bicho haciendo cosas distintas.
#
# 'embistiendo' viaja en el tick (ver aplicar_estado_visual): el espejo no conoce los estados de la
# IA del host, asi que el host le dice literalmente si esta en mitad del gesto de ataque.
var _embistiendo: bool = false

func _actualizar_animacion() -> void:
	if _sprite == null or not _sprite.visible:
		return
	# EN MITAD DE UN GESTO DE PELEA en el mapa (CombatTactico.gesto_bicho_en_mapa), o COMIENDO: no se le pisa.
	if has_meta("gesto_pelea") or has_meta("gesto_comer"):
		return
	var nombre: String = SpritesEnemigo.animacion(Vector2.RIGHT.rotated(_mira), _embistiendo, _mov)
	if nombre != _anim_actual:
		# GIRAR NO REINICIA EL PASO, igual que en enemy._actualizar_animacion y por el mismo motivo:
		# cada sector de mirada es una animacion distinta y aqui el angulo llega por la red, o sea
		# todavia mas tembloroso. Sin esto el invitado ve a los bichos clavados en el primer marco.
		var mismo_gesto: bool = not _anim_actual.is_empty() \
			and _anim_actual.rsplit("_", true, 1)[0] == nombre.rsplit("_", true, 1)[0]
		var marco: int = _sprite.get_frame()
		var avance: float = _sprite.get_frame_progress()
		_anim_actual = nombre
		# LA VELOCIDAD DEL GESTO, por la misma constante que enemy._actualizar_animacion: si aqui se
		# reprodujera a otro ritmo, el bicho atacaria mas rapido en la pantalla del invitado que en la
		# del que simula el piso -- y la ventana para apartarse dejaria de ser la misma para los dos.
		_sprite.speed_scale = _ENEMY_GD.VEL_ANIM_ATAQUE if nombre.begins_with("embestida") else 1.0
		_sprite.play(nombre)
		if mismo_gesto and marco < _sprite.sprite_frames.get_frame_count(nombre):
			_sprite.set_frame_and_progress(marco, avance)


# Lo mismo que enemy.poder_normalizado(): donde cae dentro de su franja. Lo pide la extraccion
# para decidir la categoria del cristal.
func poder_normalizado() -> float:
	return clampf(current_t, 0.0, 1.0)


func esta_muerto() -> bool:
	return muerto


# Me quito de en medio. Salgo de los grupos AL INSTANTE y no en el queue_free, que no surte efecto
# hasta el final del frame: si no, un enemigo de verdad recien creado (p. ej. al heredar el piso)
# me encontraria todavia en el grupo "enemy" y me preguntaria cosas de su IA que yo no tengo.
func retirar() -> void:
	remove_from_group("enemy")
	remove_from_group("corpse")
	queue_free()


# --- PELEAR CONTRA UN ESPEJO (hito 5.3) -------------------------------------------------------
# Yo no simulo este piso, asi que el bicho de verdad esta en otra maquina. Al atacarlo se le PIDE
# la pelea a su dueño, que reserva el grupo entero (nadie mas puede cogerlo) y me contesta. La
# pelea se juega AQUI, contra estos espejos, y al acabar se le devuelve el resultado para que la
# aplique sobre los bichos reales. Mismo espiritu que el candado de las vetas.
# Devuelve si la pulsacion ha SERVIDO de algo (ver enemy.atacado_por_jugador y player.golpes_jug._try_attack):
# antes no devolvia nada, asi que el jugador daba el espacio por gastado aunque aqui se saliera de
# vacio — y con la salida de vacio de abajo eso era justo lo que pasaba al ir a ayudar al compañero.
#
# ⚠️ LA FIRMA TIENE QUE SER LA DE enemy.atacado_por_jugador. player.golpes_jug._try_attack llama SIEMPRE con
# 'golpe_dur' (lo que le queda al espadazo en el mapa) y no distingue un bicho de su espejo: mientras
# aqui faltaba el parametro, la llamada reventaba en runtime, ningun candidato admitia la pelea y se
# acababa en _avisar_no_puedo_entrar(). O sea: quien NO simulaba el piso no podia entrar en combate
# pegando -- ni abrir una pelea, ni unirse a la del compañero-, solo si un bicho le embestia a el.
# Ese era el fondo de "al segundo del piso no le deja entrar" y de "solo deja pegar al que la inicio".
func atacado_por_jugador(golpe_dur: float = -1.0) -> bool:
	if muerto or not has_meta("net_id"):
		return false
	# Machacar el boton contra el mismo bicho NO reinicia el reloj (igual que enemy.gd): la peticion
	# ya esta en camino y volver a armarla solo retrasaria la pelea.
	if _pidiendo_pelea:
		return true
	_pidiendo_pelea = true
	Medidor.empezar("pelea", "golpe")   # cuanto tarda en abrirse (fase 0 del plan de optimizacion)
	# EL ESPADAZO SE VE ENTERO, tambien contra un espejo: la pantalla no se abre hasta que el golpe TOCA (es el mismo
	# respiro que se da el bicho de verdad en enemy._iniciar_impacto). Ver _tick_peticion.
	_peticion_t = golpe_dur if golpe_dur > 0.0 else 0.0
	# PERO LA PELEA SE PIDE YA, AL PULSAR (etapa 3, paso 5): los viajes a la sala van mientras dura el espadazo. Con la
	# respuesta van mis fichas y lo que le queda al golpe, y la sala la monta justo al tocar (Net.peleas.golpe_hasta).
	# Antes se pedia al acabar el golpe: dos viajes de ida y vuelta DESPUES del toque, y el "ese enemigo ya esta
	# peleando con otro" salia tarde, con el espadazo ya dado.
	Net.peleas.golpe_hasta(_peticion_t)
	_pedir_pelea_ya()
	if _peticion_t <= 0.0:
		_lanzar_peticion()
	return true


func _pedir_pelea_ya() -> void:
	# YA lo esta peleando alguien. Esto era un callejon sin salida: el bicho de verdad si tenia la via
	# para ECHAR UNA MANO (enemy.gd) y el espejo se la habia quedado sin ella, asi que si el piso lo
	# simulaba tu compañero no habia forma de entrar en su pelea pegandole a un bicho.
	if _combat_triggered or pelea_de != 0:
		Net.peleas.unirse_pelea.unirme_a_la_pelea_de(get_meta("net_id"))
		return
	Medidor.marca("pelea", "pedida")
	Game.en_pelea.marcar_entrando_en_pelea()   # le he pegado: quieto hasta que se abra (o me digan que no)
	Net.peleas.solicitar_pelea(get_meta("net_id"))


# Se acabo el espadazo (la pelea ya esta pedida desde la pulsacion): el compañero que este cerca se queda quieto al
# impacto (ver Game.arena_mapa.impacto_ajeno) y se puede volver a pegar.
func _lanzar_peticion() -> void:
	_peticion_t = -1.0
	_pidiendo_pelea = false
	if muerto or not has_meta("net_id"):
		return
	if not Net.peleas.espejando():
		Game.arena_mapa.avisar_impacto(global_position)


# Corre SIEMPRE, tambien antes del primer paquete de posicion (por eso esta arriba del todo de
# _physics_process, delante de la guarda de _objetivo).
func _tick_peticion(delta: float) -> void:
	if _peticion_t < 0.0:
		return
	_peticion_t -= delta
	if _peticion_t <= 0.0:
		_lanzar_peticion()


# Lo llama Net cuando el dueño concede la pelea: a partir de aqui soy un combatiente.
func entrar_en_pelea() -> void:
	_combat_triggered = true


# Me reservaron para una pelea donde al final NO cabia. Se le devuelve al dueño para que lo suelte:
# si no, se quedaria reservado y congelado para siempre (el bug de las estatuas, por red).
func salir_de_pelea() -> void:
	_combat_triggered = false
	if has_meta("net_id"):
		Net.peleas.resultado_bicho(get_meta("net_id"), false, -1.0)


# Ya le han sacado el cristal: se desvanece aqui. El cuerpo DE VERDAD lo desvanece su dueño
# (Net.extraccion.notificar_extraido), y su baja acabara despawnando este espejo de todas formas.
func desvanecer() -> void:
	remove_from_group("corpse")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)


# Game.en_pelea._on_combat_finished llama a esto sobre los que CAYERON. Se pinta el cadaver aqui y se le
# dice al dueño, que es quien lo mata de verdad (y quien lo difunde a los demas).
func morir() -> void:
	_combat_triggered = false
	marcar_cadaver()
	# Si HEREDE el piso a media pelea, ya no hay dueño a quien contarselo: yo soy la autoridad
	# ahora, asi que se queda como cadaver aqui y punto (sin esto se mandaria un resultado a nadie).
	if has_meta("net_id"):
		Net.peleas.resultado_bicho(get_meta("net_id"), true, 0.0)


# ...y a esto sobre los SUPERVIVIENTES, con las heridas que les dejaste. El dueño se las guarda
# para la proxima pelea (vida arrastrada) y lo descongela.
#
# 'estados' se acepta y se IGNORA a proposito: los estados que se lleva un bicho del combate corren
# en la maquina de su DUEÑO, que es la que manda sobre el (igual que el respawn de las vetas). Este
# nodo es solo el espejo; tickearlos aqui tambien seria envenenarlo dos veces. La firma se mantiene
# igual que la de enemy.gd para que Game pueda llamar a los dos sin preguntar cual es cual.
# Lo mismo que enemy.quitar_muerto_en_pelea: se desvanecio al caer en la pelea y como cadaver vuelve a verse.
func quitar_muerto_en_pelea() -> void:
	if not has_meta("muerto_en_pelea"):
		return
	var t = get_meta("muerto_en_pelea")
	if t is Tween and (t as Tween).is_valid():
		(t as Tween).kill()
	remove_meta("muerto_en_pelea")
	if has_meta("muerto_en_pelea_pe"):
		remove_meta("muerto_en_pelea_pe")
	if has_meta("gesto_pelea"):
		remove_meta("gesto_pelea")
	modulate.a = 1.0


func reanudar_tras_combate(hp: float = -1.0, _estados: Array = []) -> void:
	_combat_triggered = false
	hp_restante = hp
	if has_meta("net_id"):
		Net.peleas.resultado_bicho(get_meta("net_id"), false, hp)


# Ha caido en la maquina que simula el piso: aqui pasa a verse como cadaver. Mismo gris apagado
# que enemy.morir(), para que los dos jugadores vean lo mismo.
# CUANDO SE PUDRE, en el reloj de esta maquina (msec; -1 = no se sabe). Solo para el tinte rancio (tinte_podrido.gd):
# quien lo hace desaparecer es el dueño del piso. Si el dueño lo manda (lo que le quedaba, en el alta), se usa eso;
# si no, cuenta desde que lo vi caer.
const _TintePodrido = preload("res://scripts/fx/tinte_podrido.gd")
const _CADAVER_SEGUNDOS := 300.0   # = enemy.CADAVER_SEGUNDOS
var _pudre_hasta_ms: int = -1

func fijar_pudre_quedan(quedan: float) -> void:
	if quedan >= 0.0:
		_pudre_hasta_ms = Time.get_ticks_msec() + int(quedan * 1000.0)


func pudre_quedan() -> float:
	if _pudre_hasta_ms < 0:
		return -1.0
	return maxf(0.0, float(_pudre_hasta_ms - Time.get_ticks_msec()) / 1000.0)


func fraccion_podrida() -> float:
	if _pudre_hasta_ms < 0 or es_boss:
		return 0.0
	var quedan: float = float(_pudre_hasta_ms - Time.get_ticks_msec()) / 1000.0
	return clampf(1.0 - quedan / _CADAVER_SEGUNDOS, 0.0, 1.0)


func pintar_podrido() -> void:
	if _sprite != null:
		_sprite.self_modulate = _TintePodrido.tinte(fraccion_podrida())


func marcar_cadaver() -> void:
	Game.en_pelea.quitar_muerto_o_aplazar(self)   # a mitad de pelea sigue oculto (09/10)
	if muerto:
		return
	muerto = true
	if _pudre_hasta_ms < 0:
		_pudre_hasta_ms = Time.get_ticks_msec() + int(_CADAVER_SEGUNDOS * 1000.0)
	_quitar_choque()   # un cadaver no se interpone: se le pasa por encima
	if _cuerpo != null:
		_cuerpo.color = Color(0.4, 0.4, 0.4)
	# EL SPRITE PASA A SU POSE DE CADAVER, mirando adonde estaba, exactamente igual que en
	# enemy.morir() y por la MISMA funcion (SpritesEnemigo.cadaver): si cada punta decidiera la pose
	# por su cuenta, el bicho acabaria tirado mirando a un lado en una pantalla y a otro en la otra.
	#
	# El modulate a blanco a mano, y el gris solo para quien no tenga la pose (los enemigos que
	# siguen siendo un cuadrado de color): si moria justo mientras avisaba el golpe se quedaba de
	# cadaver en naranja para siempre.
	if _sprite != null and _sprite.visible:
		var pose: String = SpritesEnemigo.cadaver(Vector2.RIGHT.rotated(_mira))
		if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(pose):
			_sprite.modulate = Color.WHITE
			_anim_actual = pose
			_sprite.play(pose)
		else:
			_sprite.modulate = Color(0.45, 0.45, 0.45)
			_sprite.pause()
	# Un cadaver ya no mira a ningun sitio: fuera la linea (igual que enemy.morir).
	if _linea != null:
		_linea.visible = false
	remove_from_group("enemy")
	add_to_group("corpse")   # ahora se le puede pulsar F para extraerle el cristal
	_cadaver_z = true


func _redimensionar(lado: float) -> void:
	if _cuerpo == null:
		return
	var medio: float = maxf(1.0, lado) * 0.5
	_cuerpo.offset_left = -medio
	_cuerpo.offset_top = -medio
	_cuerpo.offset_right = medio
	_cuerpo.offset_bottom = medio


# PUESTO POR LA PELEA (13/10, C3 del playtest 11/10): la cria lanzada se planta donde cae su bola en cuanto empieza a
# volar. Su posicion por red daba tres saltos (trabajador de pelea -> host -> dueño del piso -> aqui) y la del Rey llegaba
# DESPUES de que cayera: se levantaba dentro del Rey y luego salia arrastrada hasta su sitio. Mientras no llegue un
# paquete que la confirme (o pase FIJADA_MS), los paquetes viejos no la mueven.
const FIJADA_MS := 3000
const FIJADA_CERCA := 4.0
var _pos_fijada := Vector2.INF
var _fijada_ms: int = 0

func fijar_en(pos: Vector2) -> void:
	global_position = pos
	_objetivo = pos
	_pos_fijada = pos
	_fijada_ms = Time.get_ticks_msec()


# Nuevo destino recibido de la red (lo llama Net al llegar cada paquete de posicion).
func ir_a(pos: Vector2) -> void:
	if _pos_fijada != Vector2.INF:
		if pos.distance_to(_pos_fijada) > FIJADA_CERCA and Time.get_ticks_msec() - _fijada_ms < FIJADA_MS:
			return
		_pos_fijada = Vector2.INF
	# (Si estoy en la pelea en el mapa que lleva ESTA maquina, ni se me llama: ver
	# net_enemigos._tick_enemigos. Ahi de mi sitio manda el turno, no mi dueño.)
	if _objetivo == Vector2.INF or global_position.distance_to(pos) > SALTO:
		global_position = pos   # primer paquete o salto grande: aparecer alli, sin deslizarse
	elif pos.distance_to(_objetivo) > AVANCE_MIN:
		_t_sin_avanzar = 0.0   # el dueño lo ha movido: sigue andando (ver QUIETO_TRAS)
	_objetivo = pos


# ANDA MIENTRAS LE SIGAN LLEGANDO POSICIONES NUEVAS. Antes se decidia por la distancia que le quedaba
# hasta la ultima recibida (> 1.5 px = anda), y un bicho LENTO la cruzaba arriba y abajo con cada
# paquete: llegan a 20 Hz, el deslizamiento recorre la mitad de lo que falta cada 1/20 s, y a unos 30
# px/s (un slime) eso deja la distancia rondando justo 1.5. Cada cruce cambiaba walk <-> idle y cada
# cambio REINICIA la animacion: el "anda ejecutando solo el principio del paso" (visto en el video del
# 21/09 con un slime rojo). Ahora solo se para si lleva QUIETO_TRAS sin que su dueño lo mueva: las
# pausas de verdad del bicho duran mucho mas que eso.
const QUIETO_TRAS := 0.25
const AVANCE_MIN := 0.3
var _t_sin_avanzar: float = INF


var _cadaver_z: bool = false

func _physics_process(delta: float) -> void:
	# Su z la reparte Game._ordenar_munecos por altura, con los personajes; de cadaver, siempre en el suelo, debajo.
	if _cadaver_z:
		z_index = Game.Z_PERSONAJES + Game.Z_DETRAS_DE_PERSONAJES
	_tick_peticion(delta)
	if _objetivo == Vector2.INF:
		return
	var antes: Vector2 = global_position
	global_position = global_position.lerp(_objetivo, 1.0 - exp(-SUAVIZADO * delta))
	# ANDA O NO ANDA. El espejo no conoce la IA del host, asi que se deduce de lo que le llega: anda si
	# su dueño lo ha movido hace poco (ver QUIETO_TRAS) o si aun le queda trecho hasta donde lo dejo.
	_t_sin_avanzar += delta
	if not muerto:
		var mov: bool = _t_sin_avanzar < QUIETO_TRAS or global_position.distance_to(_objetivo) > 1.5
		if mov != _mov:
			_mov = mov
			_actualizar_animacion()
	if antes == global_position:
		return
