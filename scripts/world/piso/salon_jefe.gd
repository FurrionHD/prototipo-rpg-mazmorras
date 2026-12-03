# ============================================================
# LA SALA DEL JEFE: repoblarlo, hacerle sitio, el cartel, anunciarlo y revivir celdas
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted

const _FX_PARTO := preload("res://scripts/world/wall_birth_fx.gd")

var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# Cada cuanto se mira si a algun nodo picado le toca ya reaparecer. No hace falta afinar mas:
# el respawn son minutos, y barrer el diccionario de agotados cada frame seria tirar CPU.
const RESPAWN_CHECK_CADA := 2.0
var _t_boss: float = RESPAWN_CHECK_CADA   # el mismo latido, para el respawn del jefe


# RESPAWN DEL JEFE, EN CALIENTE. Por el mismo motivo que el de las vetas (Net.recoleccion._barrer_respawns): el jefe ya no
# vuelve porque la mazmorra se olvide al pasar por el pueblo (ya no se olvida), vuelve por reloj (ver
# Game.reloj_jefes.BOSS_RESPAWN), y hay que poder verlo volver estando plantado en su sala.
#
# Quien decide si "toca" es Game.reloj_jefes.boss_disponible, que en sesion pregunta al host: aqui solo se planta.
# Lleva su propio latido (_t_boss) y se comprueba lo minimo, que esto corre en cada frame.
func _repoblar_boss(delta: float) -> void:
	if _piso._boss_pos == Vector2.INF or _piso._boss_naciendo:
		# Ya viene de camino: el cartel sobra (y dejarlo puesto lo congelaria en "vuelve en 0:00"
		# durante todo el temblor del aviso).
		if _piso._boss_cartel != null:
			_piso._boss_cartel.visible = false
		return   # este piso no tiene jefe, o el suyo ya viene de camino (ver _anunciar_boss)
	# EL CARTEL LLEVA SU PROPIO LATIDO, mas corto. Colgado del de abajo (2 s) el contador iba a
	# saltos de dos en dos segundos, que en un reloj se ve fatal: parece que va mal, que es justo lo
	# contrario de lo que este cartel viene a demostrar. Va ademas ANTES de los guardias de abajo,
	# porque el que solo espeja el piso no planta al jefe pero tiene el mismo derecho a ver la cuenta.
	_t_cartel -= delta
	if _t_cartel <= 0.0:
		_t_cartel = CARTEL_BOSS_CADA
		_refrescar_cartel_boss()
	_t_boss -= delta
	if _t_boss > 0.0:
		return
	_t_boss = RESPAWN_CHECK_CADA
	# MULTIJUGADOR: lo planta el DUEÑO del piso, el mismo que lo coloca al construirlo. El que espeja
	# lo vera aparecer por red.
	if not Net.pisos.simulo_el_piso_de(_piso) or not Game.reloj_jefes.boss_disponible(_piso._piso_construido):
		return
	# ¿Ya hay uno de pie? Los cadaveres estan en el grupo "corpse", asi que basta con mirar "enemy".
	for n in PisoVivo.nodos_de(_piso, "enemy"):
		if is_instance_valid(n) and n.es_boss:
			return
	var data: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	if data == null:
		return
	_hacer_sitio_al_jefe()
	print("[mazmorra] el jefe del piso ", _piso._piso_construido, " vuelve a su sala")
	_anunciar_boss(data)


# Le abre un hueco en el aforo ANTES de plantarlo. El jefe es el unico bicho que no pasa por
# hay_sitio() -- se plantaba a pelo y dejaba el piso por encima del tope (28 vivos con tope 27), y
# entonces el reciclado se ponia a despawnear cosas justo cuando llegabas a la pelea.
#
# OJO CON LA INVARIANTE: esto NO es un permiso, es una cortesia. El valor que devuelve hay_sitio se
# IGNORA y el jefe nace pase lo que pase. Un jefe que no naciera por aforo dejaria el piso tapiado
# para siempre, porque Game.reloj_jefes.piso_bloqueado() cierra la bajada y la salida hasta que caiga.
#
# Se fuerza (el segundo true) como hacen los brotes gordos: se recicla al vivo mas lejano sea cual
# sea su distancia. _reciclar_lejano ya se salta al propio boss y a los espejos, y los cadaveres
# (que llevan tu botin dentro) estan fuera del grupo "enemy", asi que no puede tocar nada de eso.
func _hacer_sitio_al_jefe() -> void:
	_piso.poblacion.hay_sitio(true, true)


# ============================================================
#  EL CARTEL DE LA SALA DEL JEFE
# ============================================================
# Cuanto le falta al jefe para volver, plantado en el centro de su sala. Solo se ve estando DENTRO de
# la sala y solo mientras el jefe esta caido: no es un HUD, es un letrero que hay en un sitio.
#
# Existe porque el respawn del jefe es lo unico del juego que tarda diez minutos sin dar ninguna
# señal, y cuando fallo no habia forma de distinguir "va lento" de "esta roto" sin leer el log. Con el
# numero bajando, que el reloj corre se ve de un vistazo.
#
# Es PLACEHOLDER por codigo, como el resto de la UI: el pase visual va al final.
const BOSS_CARTEL_MARGEN := 1.35   # se ve un poco antes de entrar del todo en el radio de merodeo
# Cada cuanto se repinta. Cuatro veces por segundo: el numero solo tiene segundos, asi que basta de
# sobra para que el salto de un segundo al siguiente se vea limpio, y no se repinta un Label en cada
# frame por un texto que casi nunca cambia.
const CARTEL_BOSS_CADA := 0.25
var _t_cartel: float = 0.0

func _refrescar_cartel_boss() -> void:
	var falta: float = Game.reloj_jefes.boss_restante(_piso._piso_construido)
	# -1 = el piso no tiene jefe; 0 = ya toca (y entonces esta a punto de plantarse, o ya esta de pie).
	var mostrar: bool = falta > 0.0 and _piso._boss_pos != Vector2.INF and _jugador_en_la_sala_del_jefe()
	if not mostrar:
		if _piso._boss_cartel != null:
			_piso._boss_cartel.visible = false
		return
	if _piso._boss_cartel == null:
		_piso._boss_cartel = Label.new()
		_piso._boss_cartel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_piso._boss_cartel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_piso._boss_cartel.offset_left = -90.0
		_piso._boss_cartel.offset_right = 90.0
		_piso._boss_cartel.offset_top = -30.0
		_piso._boss_cartel.offset_bottom = 30.0
		# Del PADRE del piso, no del piso: el piso va con z_index -1 y un hijo suyo se pintaria por
		# debajo del suelo. Es la misma razon por la que crear_enemigo cuelga a los bichos ahi.
		var mundo: Node = _piso.get_parent()
		if mundo == null:
			mundo = _piso
		mundo.add_child(_piso._boss_cartel)
		Game.elevar_letrero(_piso._boss_cartel)
	_piso._boss_cartel.position = _piso._boss_pos
	_piso._boss_cartel.visible = true
	var m: int = int(falta) / 60
	var s: int = int(falta) % 60
	_piso._boss_cartel.text = "vuelve en %d:%02d" % [m, s]


func _jugador_en_la_sala_del_jefe() -> bool:
	var player := PisoVivo.primero_de(_piso, &"player")
	if not (player is Node2D):
		return false
	# El mismo radio con el que merodea (lo calcula _colocar_boss): su sala, ni mas ni menos.
	return (player as Node2D).global_position.distance_to(_piso._boss_pos) <= _piso.memoria_piso._boss_radio * BOSS_CARTEL_MARGEN


# ============================================================
#  EL PARTO DEL JEFE, ANUNCIADO
# ============================================================
# Antes el jefe aparecia DE GOLPE en mitad de su sala: estabas dentro, parpadeabas y ya estaba ahi.
# Ahora tiembla primero, como un brote de pared, pero MAS GORDO: mas rato y mas amplitud, y sobre un
# corro de celdas en vez de un tramo de muro. Es la misma pieza que usa SpawnZone (WallBirthFx), asi
# que el lenguaje visual es el que ya conoces -- "el suelo late, viene algo".
#
# LO QUE NO HACE ES EMBESTIR. El brote llama a nacer_embistiendo() y los bichos salen disparados
# hacia ti; el jefe no. Nace y se queda merodeando su sala, como siempre: es el dueño del sitio, no
# una emboscada. (Regla del usuario, y ademas su sala es lo bastante grande como para que salir
# corriendo hacia el jugador fuese solo un susto barato.)
const BOSS_AVISO_DUR := 2.6    # el brote gordo anda por 2.6 s (1.2 x 2.2); el jefe iguala y se queda
const BOSS_AVISO_AMP := 9.0    # y tiembla mas: 3 x el brote normal (2.5 x 3.0 = 7.5)
const BOSS_AVISO_COLOR := Color(0.85, 0.15, 0.10)   # mas oscuro y mas rojo que el naranja del brote


func _anunciar_boss(data: EnemyData) -> void:
	_piso._boss_naciendo = true
	# La inversa de centro_px: de pixeles a celda. floor() y no int(), que con coordenadas negativas
	# int() trunca hacia cero y el corro saldria corrido una celda.
	var centro := Vector2i(
		int(floor(_piso._boss_pos.x / float(DungeonGenerator.CELDA))),
		int(floor(_piso._boss_pos.y / float(DungeonGenerator.CELDA))))
	# EL CORRO, A LA MEDIDA DE ESTE JEFE (ver _radio_aviso_de): uno que ocupe once celdas no sale por
	# un agujero de cinco.
	var radio: int = _piso.actores._radio_aviso_de(data)
	var celdas: Array = []
	var rejilla: Array = []
	for dy in range(-radio, radio + 1):
		for dx in range(-radio, radio + 1):
			rejilla.append(centro + Vector2i(dx, dy))
			celdas.append(_piso.gen.centro_px(centro + Vector2i(dx, dy)))
	if celdas.is_empty():
		celdas.append(_piso._boss_pos)
		rejilla.append(centro)
	var fx: Node2D = _FX_PARTO.new()
	fx.position = celdas[0]
	_piso.add_child(fx)
	# EL JEFE NO SALE DE UNA PARED, SALE DEL SUELO de su sala: aqui lo que tiembla, se raja y revienta
	# es el suelo, y montar_aviso coge la capa que toque mirando donde hay baldosa. Se quedo sin
	# enganchar cuando el resto paso a la piedra de verdad, asi que el jefe seguia sacando el
	# rectangulo rojo de color plano mientras los brotes ya reventaban la roca.
	#
	# Su corro son veinticinco celdas, asi que la reparacion tarda casi el doble que la de un brote
	# (ver WallBirthFx.romper) y se cierra de fuera hacia dentro, por las esquinas.
	# Y SOLO EL CENTRO CORTA EL PASO, para que le quede anillo por donde rodear (ver _radio_solido_de).
	fx.set("solido_radio", _piso.actores._radio_solido_de(data))
	fx.set("solido_centro", centro)
	if not _piso.avisos_piso.montar_aviso(fx, rejilla, BOSS_AVISO_DUR, BOSS_AVISO_AMP, BOSS_AVISO_COLOR):
		fx.iniciar_tramo(float(DungeonGenerator.CELDA), BOSS_AVISO_DUR, BOSS_AVISO_AMP,
			BOSS_AVISO_COLOR, celdas)
	# El que solo ESPEJA este piso no tiene nada de esto (los bichos no nacen en su maquina), asi que
	# veria al jefe aparecer de la nada. Es puro FX y viaja por el mismo canal que el brote.
	if Net.activo:
		var pv_jefe: PisoVivo = PisoVivo.de(_piso)
		Net.pisos.anunciar_brote(celdas, BOSS_AVISO_DUR, BOSS_AVISO_AMP, BOSS_AVISO_COLOR, pv_jefe.lugar if pv_jefe != null else "")
	# Y el jefe, cuando acaba el aviso. El piso viaja en la llamada por lo mismo que en _colocar_boss:
	# si entre medias te has ido a otro piso, este jefe ya no es de aqui.
	var piso: int = _piso._piso_construido
	await _piso.get_tree().create_timer(BOSS_AVISO_DUR).timeout
	if not is_instance_valid(_piso):
		return
	_piso._boss_naciendo = false
	if piso != _piso._piso_construido:
		return
	# ROMPER, no borrar: el suelo se queda con su boquete y se cierra solo (ver WallBirthFx.romper).
	# El jefe no sale de una pared, sale del SUELO de su sala, asi que lo que se agrieta es el suelo --
	# y como su corro son veinticinco celdas, la reparacion tarda casi el doble que la de un brote.
	if is_instance_valid(fx):
		fx.romper()
	# Alguien pudo plantarlo mientras temblaba (otro jugador entrando al piso, una carga de memoria):
	# se comprueba otra vez, que dos jefes en la misma sala no los quita nadie.
	for n in PisoVivo.nodos_de(_piso, "enemy"):
		if is_instance_valid(n) and n.es_boss:
			return
	_piso.actores._parir_boss(data, _piso._boss_pos, piso)


# Hace BROTAR otra vez la celda: levanta el sello y planta el nodo con el material RE-TIRADO.
# La llama Net.recoleccion._revivir_celda cuando el host decide que a ese sitio le toca volver.
#
# 'nonce' identifica ESTE nacimiento y es lo que hace que la tirada del material sea la misma en
# todas las maquinas: en solitario lo pone quien llama (un numero al azar, para que revivir vuelva a
# rodar de verdad) y en multi viene del HOST por RPC. Ver _material_del_sitio.
func revivir_celda(celda: Vector2i, nonce: int = 0) -> void:
	_piso.estanque_recolectables._olvidar_agotado(celda)
	var sitio: Dictionary = _piso._sitios.get(celda, {})
	if sitio.is_empty():
		return   # sello de una partida vieja, sin sitio apuntado: se limpia y ya brotara al regenerar
	# Si ya hay algo plantado ahi, no se duplica (un mensaje repetido no debe dar dos vetas).
	for n in PisoVivo.nodos_de(_piso, "recolectable"):
		if is_instance_valid(n) and n.celda == celda and not n.agotado:
			return
	var m: MaterialData = _piso.estanque_recolectables._material_del_sitio(celda, nonce)
	if m == null:
		return   # la tabla no tiene nada para esta profundidad: la celda se queda vacia
	# Se APUNTA el nonce con el que ha brotado: asi este sub-tier es el que se vera tambien cuando el
	# piso se reconstruya, en vez de volver al que puso la epoca al principio.
	_piso.estanque_recolectables._instanciar_nodo(int(sitio["tipo"]), celda, m, true)


# Una celda de la zona que TOQUE pared (las vetas salen de la roca, y una planta en mitad
# del paso se ve peor que una arrimada al muro). Vector2i.MAX = no hay ninguna libre.
func _celda_junto_a_pared(celdas: Array, rng: RandomNumberGenerator) -> Vector2i:
	if celdas.is_empty():
		return Vector2i.MAX
	# Se tantea desde un punto al azar y se avanza en circulo: barato y sin repetir celda.
	var n: int = celdas.size()
	var ini: int = rng.randi_range(0, n - 1)
	for k in range(n):
		var c: Vector2i = celdas[(ini + k) % n]
		if _ocupada.has(c):
			continue
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if _piso.gen.es_solido(c + d):
				_ocupada[c] = true
				return c
	return Vector2i.MAX


# Celdas que ya tienen algo puesto (para no apilar dos vetas en el mismo sitio). NO se libera al
# picar: la celda sigue siendo "de" ese nodo, que es lo que hace que el respawn la devuelva ahi.
var _ocupada: Dictionary = {}
