# ============================================================
#  party_trail.gd
#  EL SEQUITO: los companeros que van detras de ti por el mapa.
#
#  No tienen IA: van por un RASTRO. Se apuntan las posiciones por las que pasa el que va en
#  cabeza y cada companero camina hacia el punto por el que pasaste hace X pixeles. Es la
#  solucion de siempre para los seguidores (Pokemon, Chrono Trigger, Lost Vikings) y da justo lo
#  que se quiere aqui: van en fila india por sitio pisable (porque pisan donde ya pisaste tu) y
#  no hay que resolver nada de pathfinding.
#
#  Los cuerpos SI son fisicos (companion.gd, CharacterBody2D): chocan con la roca y estan en el
#  grupo "aliado", asi que un bicho puede ir a por ellos y empezar el combate. Este nodo no los
#  teletransporta: les dice a que punto ir y ellos se mueven con move_and_slide.
#
#  Se pintan con el MISMO ColorRect + shader que el cuerpo del lider (Game.caras.material_de), asi que
#  cada uno se ve con SU color, SU brillo y SU imagen: los distingues de un vistazo.
#
#  Cuelga del jugador pero es top_level: sus hijos viven en coordenadas de MUNDO, o se moverian
#  pegados a el y el rastro no serviria de nada.
# ============================================================

extends Node2D

# Cada cuantos pixeles se apunta un punto del rastro. Fino = la fila se curva bien en los
# pasillos; demasiado fino = un array enorme para nada.
const PASO := 6.0
# A que distancia (en pixeles de recorrido, no en linea recta) va cada companero.
#
# Iba a 34 px, que era "lo justo para no solaparse con el lider, que mide 32". Ese 32 era el ColorRect
# de antes; el cuerpo DIBUJADO mide 60 de alto, asi que con 34 el de detras se te metia dentro --
# literalmente: en un pasillo vertical se veian dos personajes ocupando el mismo sitio. Va a 44, que
# no es el alto entero a proposito: separarlos 60 px deja la fila tan estirada que en una sala normal
# el ultimo del grupo se queda fuera de la pantalla.
const SEPARACION := 44.0
# Cuanto rastro se guarda. Da para PARTY_MAX-1 companeros con holgura de sobra.
const RASTRO_MAX := 256

const LADO := 60.0   # el cuerpo mide lo mismo que el del jugador (ver PoseJugador.ALTO_MUNDO)

const CompanionScript := preload("res://scripts/actors/player/companion.gd")

var _rastro: PackedVector2Array = PackedVector2Array()
var _cuerpos: Array[CharacterBody2D] = []
# A quien esta pintando cada cuerpo. Se guarda para no rehacer el material en cada frame: solo
# se repinta cuando de verdad cambia la gente (contratar, cambiar de lider, gestor de equipo).
var _pintados: Array[PersonajeData] = []


func _ready() -> void:
	top_level = true   # coordenadas de mundo: el rastro es absoluto
	# Este nodo NO pinta nada (solo lleva la cuenta del rastro), y su z_index tampoco manda ya: los
	# cuerpos se pintan con z ABSOLUTO, a la altura del jugador y de los bichos (ver companion.gd).
	_sembrar_rastro()
	refrescar()
	# (08/12) recien llegado por una escalera ANTES de que yo existiera: a la formacion (llegada_formacion.gd)
	var lider: Node = get_parent()
	if lider != null and lider.has_meta("llegada_formacion"):
		var f: Dictionary = lider.get_meta("llegada_formacion")
		lider.remove_meta("llegada_formacion")
		formacion(f["puestos"], f["mira"])


# MULTIJUGADOR: donde esta cada uno de mis acompañantes, para que los demas los vean en su mundo
# (Net.jugadores.enviar_estado). En el mismo ORDEN que Game.grupo.companeros(), que es como los espera el receptor.
# OJO: no confundir con posiciones() (mas abajo), que devuelve un Dictionary por PersonajeData y la
# usa el cambio de lider.
func posiciones_red() -> Array:
	var out: Array = []
	for c in _cuerpos:
		if is_instance_valid(c):
			out.append(c.global_position)
	return out


# Rehace los cuerpos para la gente que haya AHORA en el equipo. Lo llama el jugador cuando cambia
# el lider o vuelves de un menu donde has podido tocar el equipo.
func refrescar() -> void:
	var comps: Array[PersonajeData] = Game.grupo.companeros()
	# Sobran cuerpos (alguien se ha quedado en casa): fuera los de mas.
	while _cuerpos.size() > comps.size():
		_cuerpos.pop_back().queue_free()
		_pintados.pop_back()
	# Faltan cuerpos (alguien nuevo baja contigo): se crean YA colocados en su hueco del rastro
	# (si nacieran en el origen, cruzarian el mapa entero corriendo hasta su sitio).
	while _cuerpos.size() < comps.size():
		var c: CharacterBody2D = CompanionScript.new()
		add_child(c)
		c.plantar(_punto_a_distancia(SEPARACION * float(_cuerpos.size() + 1)))
		if _quietos_en != Vector2.INF and _cuerpos.size() < _puestos.size():   # (08/12) recien llegados en formacion
			c.plantar(_puestos[_cuerpos.size()])
			c.set("_facing", _mira)
		_cuerpos.append(c)
		_pintados.append(null)
	# Y el aspecto de cada uno, SIEMPRE, no solo si ha cambiado de dueño.
	#
	# Ese candado era la causa de "la armadura solo se le ve al lider": equiparle un peto a un
	# companero no cambia QUIEN ocupa el hueco de la fila, asi que no se repintaba y su cuerpo
	# seguia siendo el de antes hasta que cambiabas el grupo o volvias a entrar en la mazmorra.
	#
	# Y quitarlo no cuesta nada, porque el candado de verdad esta una capa mas abajo: MunecoJugador
	# .montar compara la FIRMA de las capas y se sale sin hacer nada si no ha cambiado ninguna (ver
	# su nota). Este de aqui solo tapaba ese, y ademas tapaba de menos -- por eso hubo que inventar
	# refrescar_imbue() aparte, que era este mismo problema con la imbuicion.
	for i in comps.size():
		_pintados[i] = comps[i]
		_cuerpos[i].pintar(comps[i])


# El cuerpo que lleva a este compañero, o null si no va en la fila.
func cuerpo_de(pj: PersonajeData) -> Node2D:
	var i: int = _pintados.find(pj)
	if i < 0 or i >= _cuerpos.size() or not is_instance_valid(_cuerpos[i]):
		return null
	return _cuerpos[i]


# Solo los rastros de imbuicion de la fila. Hace falta APARTE de refrescar() porque aquella se salta
# a quien no ha cambiado de dueño, y una imbuicion cambia con la misma gente en los mismos huecos.
func refrescar_imbue() -> void:
	for c in _cuerpos:
		if is_instance_valid(c) and c.has_method("refrescar_imbue"):
			c.refrescar_imbue()


# El rastro arranca EXTENDIDO desde donde estas, para que nazcan ya en fila detras de ti y se vean
# desde el primer frame (amontonados en tu mismo punto, y con z_index -1, serian invisibles hasta
# que anduvieras: parece que no te sigue nadie).
#
# Pero la direccion ya NO es "hacia arriba" a ciegas. Con cuerpos fantasma daba igual; ahora son
# cuerpos con colision, y sembrar hacia la roca los planta DENTRO de la piedra, de donde no pueden
# salir: bajabas al piso y te habias quedado solo. Asi que se prueban los cuatro lados y se coge
# el primero que este despejado de verdad (un rayo contra la capa de la roca). Si no hay ninguno
# -naces en un hueco de tu tamaño-, se amontonan en tu punto, que es pisable siempre porque estas
# tu de pie en el; ya se desplegaran al andar.
const CAPA_ROCA := 1


func _sembrar_rastro() -> void:
	var p: Vector2 = _pos_lider()
	var largo: float = SEPARACION * float(maxi(1, Game.grupo.PARTY_MAX - 1)) + LADO
	var dir: Vector2 = Vector2.ZERO
	for candidata in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if _despejado(p, p + candidata * largo):
			dir = candidata
			break
	_rastro = PackedVector2Array()
	for i in RASTRO_MAX:
		_rastro.append(p + dir * (PASO * float(i)))


# ¿Se llega del punto a al b sin roca de por medio? Mismo criterio que el cono de vision del
# enemigo (ver enemy.deteccion._linea_de_vision_libre): un rayo contra la capa de los muros.
func _despejado(a: Vector2, b: Vector2) -> bool:
	var mundo: World2D = get_world_2d()
	if mundo == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(a, b, CAPA_ROCA)
	# El propio jugador comparte capa con la roca: sin excluirlo, el rayo choca contigo al salir.
	var padre := get_parent()
	if padre is CollisionObject2D:
		query.exclude = [(padre as CollisionObject2D).get_rid()]
	return mundo.direct_space_state.intersect_ray(query).is_empty()


func _pos_lider() -> Vector2:
	var padre := get_parent()
	return (padre as Node2D).global_position if padre is Node2D else Vector2.ZERO


# Va en _physics_process y no en _process porque el jugador se mueve con move_and_slide, que es
# fisica: leyendo su posicion en el frame de dibujo se lee a destiempo y el sequito tiembla.
func _physics_process(delta: float) -> void:
	if _cuerpos.is_empty():
		return
	# EN UNA PELEA TACTICA CADA UNO ANDA EN SU TURNO, no detras del lider. En solitario esto ya no
	# corria (el arbol se pausa con la pelea), pero en multi si, y los compañeros seguian al lider
	# cada vez que este andaba su turno.
	if Game.arena_mapa.pelea_tactica_en_curso():
		return
	var p: Vector2 = _pos_lider()
	# (08/12) RECIEN LLEGADOS POR UNA ESCALERA, en formacion (llegada_formacion.gd): quietos en su puesto hasta que el
	# lider se mueva; entonces el rastro se siembra desde ahi y vuelven a la fila andando.
	if _quietos_en != Vector2.INF:
		if p.distance_to(_quietos_en) < 6.0:
			return
		_quietos_en = Vector2.INF
		# (08/12, el jefe: "cuando empiezas a andar no se mueven desde donde estan, se teletransportan detras tuyo") la
		# fila NO se siembra de golpe hacia cualquier lado (sus puntos quedaban lejos y el rescate los plantaba alli de un
		# salto): el rastro pasa por donde esta CADA UNO, en orden, y desde ahi echan a andar detras de ti.
		_rastro = PackedVector2Array([p])
		var previo: Vector2 = p
		for c in _cuerpos:
			_tender_rastro(previo, c.global_position)
			previo = c.global_position
		for i in 8:   # y un poco mas alla del ultimo, para que el rastro no se acabe en seco
			_rastro.append(previo)
	# Un punto nuevo solo cuando te has movido lo suficiente. Si se apuntara cada frame, el rastro
	# se llenaria de puntos pegados estando quieto y los companeros se te echarian encima.
	if _rastro.is_empty() or p.distance_to(_rastro[0]) >= PASO:
		_rastro.insert(0, p)
		if _rastro.size() > RASTRO_MAX:
			_rastro.resize(RASTRO_MAX)
	# Colocar SIEMPRE, no solo al añadir un punto: el rastro avanza a saltos de PASO, pero tu te
	# mueves de forma continua, y si los companeros solo se recolocaran al añadir punto irian a
	# tirones. Lo caro no es esto (dos interpolaciones), era el temblor.
	_colocar(delta)


# Manda a cada companero al punto que le toca: a una distancia FIJA por detras de ti, medida A LO
# LARGO del rastro. El punto es un DESTINO, no una posicion: el cuerpo va andando (con su colision)
# y si hay una esquina de por medio, se despega de la fila hasta rodearla.
#
# Antes esto cogia el punto numero N del array (idx = SEPARACION/PASO) y ahi estaba el temblor:
# al insertar un punto nuevo, TODOS los indices se corren uno, asi que el punto N pasaba a ser
# otro y el companero daba un salto de hasta PASO pixeles hacia atras. Como se insertaba un punto
# cada PASO pixeles recorridos, el salto se repetia sin parar: vibracion pura.
#
# Ahora se recorre el rastro sumando distancias reales hasta llegar a la que toca y se INTERPOLA
# entre los dos puntos que la rodean. El resultado no depende de donde caigan los puntos del
# array, asi que insertar uno nuevo no mueve a nadie: la posicion es continua.
func _colocar(delta: float) -> void:
	for i in _cuerpos.size():
		# i+1 companeros detras: el primero a SEPARACION, el segundo al doble...
		_cuerpos[i].seguir(_punto_a_distancia(SEPARACION * float(i + 1)), delta)


# Colocacion DURA de toda la fila sobre el rastro (teletransporte, cambio de piso, cambio de
# lider): aqui no se anda, se aparece.
func _plantar_en_rastro() -> void:
	for i in _cuerpos.size():
		_cuerpos[i].plantar(_punto_a_distancia(SEPARACION * float(i + 1)))


# El punto que esta a 'dist' pixeles por detras de ti, recorriendo el camino tramo a tramo.
# Si el rastro se acaba antes (recien sembrado), devuelve el ultimo que haya.
#
# El recorrido arranca en tu posicion VIVA, no en _rastro[0], y eso importa: el rastro solo gana
# un punto cada PASO pixeles, asi que su cabeza se queda vieja entre insercion e insercion. Si se
# midiera desde ella, el camino no crece mientras tanto y los companeros se quedan clavados... para
# pegar un tiron de PASO pixeles justo al insertar el punto siguiente. Metiendo tu posicion actual
# como primer tramo, el camino crece de forma continua y ellos avanzan a tu mismo ritmo.
func _punto_a_distancia(dist: float) -> Vector2:
	if _rastro.is_empty():
		return _pos_lider()
	var recorrido: float = 0.0
	var a: Vector2 = _pos_lider()
	for i in _rastro.size():
		var b: Vector2 = _rastro[i]
		var tramo: float = a.distance_to(b)
		if tramo > 0.0:
			if recorrido + tramo >= dist:
				# El objetivo cae DENTRO de este tramo: se interpola por donde toque.
				return a.lerp(b, (dist - recorrido) / tramo)
			recorrido += tramo
		a = b
	return a


# Al cambiar de piso (o al teletransportarte) el rastro viejo no vale: sin esto, los companeros
# cruzarian el mapa nuevo en linea recta desde donde estaban en el anterior.
#
# EN DOS TIEMPOS. Casi siempre se llama justo despues de CREAR el mapa (el piso nuevo, el pueblo), y los
# choques creados en ese mismo fotograma no los ve el rayo de _despejado hasta el siguiente paso de
# fisica. Sembrando a ciegas, los cuatro lados parecian libres y la fila salia hacia ARRIBA: en el pueblo
# nacian dentro de la escalera de caracol y salian andando a traves de la piedra. Asi que primero se
# amontonan sobre ti (tu punto es pisable siempre) y, con la fisica ya al dia, se tiende la fila.
var _despliegue: int = 0
var _quietos_en: Vector2 = Vector2.INF   # (08/12) donde se planto el lider al llegar en formacion
var _puestos: Array = []                 # y el puesto de cada compañero (los que se creen luego, a su puesto)
var _mira: Vector2 = Vector2.DOWN


# Cuantos compañeros hay (para la formacion de llegada).
func cuantos() -> int:
	return _cuerpos.size()


# LLEGADA EN FORMACION (llegada_formacion.gd): cada compañero a su puesto, mirando hacia 'mira', y quietos hasta que el
# lider se mueva. Cancela el despliegue en fila que haya pendiente (el de teletransportar).
func formacion(puestos: Array, mira: Vector2) -> void:
	_despliegue += 1
	_quietos_en = _pos_lider()
	_puestos = puestos
	_mira = mira
	for i in _cuerpos.size():
		if i < puestos.size():
			_cuerpos[i].plantar(puestos[i])
		_cuerpos[i].set("_facing", mira)
		if _cuerpos[i].has_method("_animar"):
			_cuerpos[i].call("_animar", false)

func teletransportar() -> void:
	_amontonar()
	_despliegue += 1
	_desplegar.call_deferred(_despliegue)


func _desplegar(cual: int) -> void:
	await get_tree().physics_frame
	# Si entretanto ha habido OTRO teletransporte, manda el ultimo.
	if cual != _despliegue or not is_inside_tree():
		return
	_sembrar_rastro()
	_plantar_en_rastro()


func _amontonar() -> void:
	_rastro = PackedVector2Array()
	var p: Vector2 = _pos_lider()
	for i in RASTRO_MAX:
		_rastro.append(p)
	_plantar_en_rastro()


# ============================================================
#  CAMBIO DE LIDER (teclas 1/2/3)
#  El cuerpo que TU mueves es uno solo: cambiar de lider lo planta donde estaba el elegido. Para
#  que eso no se lea como un pestañeo, los demas tienen que quedarse EXACTAMENTE donde estaban y
#  empezar a seguir al nuevo desde ahi (el ex-lider incluido, que hereda el sitio que dejas).
#  Estas dos funciones son las dos mitades de esa maniobra; las usa player.refrescar_lider().
# ============================================================

# Donde esta ahora mismo cada companero: {PersonajeData: posicion}. Se pide ANTES de cambiar nada.
func posiciones() -> Dictionary:
	var out: Dictionary = {}
	for i in _cuerpos.size():
		if i < _pintados.size() and _pintados[i] != null:
			out[_pintados[i]] = _cuerpos[i].global_position
	return out


# Recoloca la fila tras el cambio de lider. A cada companero se le devuelve la posicion que ya
# tenia ('previas') y el rastro se resiembra como la POLILINEA que los une, EN SU ORDEN DE HUECO
# (el de party, no el de cercania): los huecos son fijos, y tender el rastro por cercania hacia
# que el hueco 1 recibiera el punto del que estaba mas cerca del lider aunque fuera el hueco 2 ->
# la fila se cruzaba y el que se quedaba atras salia disparado hacia delante.
#
# Nadie da un salto (cada cuerpo se planta donde ya estaba) y desde ahi caminan hasta su sitio en
# la formacion: eso es "empiezan a seguir al nuevo desde donde estaban".
func reordenar(previas: Dictionary) -> void:
	refrescar()   # los cuerpos ya son los de AHORA (el ex-lider tiene el suyo, el nuevo ya no)
	var lider_pos: Vector2 = _pos_lider()
	# A quien no le conozcamos posicion (acaba de entrar al equipo) se le manda al sitio del lider:
	# nace pegado a el y se descuelga andando, en vez de aparecer en el origen del mapa.
	var puntos: Array = []
	for i in _cuerpos.size():
		var pj: PersonajeData = _pintados[i] if i < _pintados.size() else null
		var p: Vector2 = previas[pj] if pj != null and previas.has(pj) else lider_pos
		_cuerpos[i].plantar(p)
		puntos.append(p)
	# El rastro: del lider a cada companero, hueco a hueco.
	_rastro = PackedVector2Array()
	var anterior: Vector2 = lider_pos
	for p in puntos:
		_tender_rastro(anterior, p)
		anterior = p
	# Y detras del ultimo, mas rastro en linea recta: si el array se quedara corto, el que va en
	# la cola se agolparia sobre el de delante en cuanto empieces a andar.
	_tender_rastro(anterior, anterior + (anterior - lider_pos).normalized() * SEPARACION)
	while _rastro.size() < RASTRO_MAX:
		_rastro.append(_rastro[_rastro.size() - 1] if not _rastro.is_empty() else lider_pos)


# Añade al rastro el tramo a->b picado en pasos de PASO (el rastro se mide por distancia real
# recorrida, asi que un tramo largo tiene que llevar sus puntos intermedios).
func _tender_rastro(a: Vector2, b: Vector2) -> void:
	var largo: float = a.distance_to(b)
	var n: int = maxi(1, ceili(largo / PASO))
	for i in range(1, n + 1):
		if _rastro.size() >= RASTRO_MAX:
			return
		_rastro.append(a.lerp(b, float(i) / float(n)))
