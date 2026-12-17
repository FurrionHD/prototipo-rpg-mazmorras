# ============================================================
# ACTORES Y JEFE: colocar actores, el jefe, formaciones, radios, parir y emerger
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/dungeon_floor.gd")

var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


var _stairs_script: GDScript = preload("res://scripts/world/stairs.gd")
var _exit_script: GDScript = preload("res://scripts/world/dungeon_exit.gd")
const _TEsc := preload("res://scripts/world/piso/escaleras_pared.gd")   # (08/12) las escaleras en la pared de la cueva
var _pared_bajada: Dictionary = {}
var _sala_bajada: Rect2i = Rect2i()
var _pared_salida: Dictionary = {}
var _pared_boca: Dictionary = {}     # (08/12) la subida (o la del pueblo) de la sala de entrada, en la pared   # (08/12) la salida al pueblo de un piso de jefe, en la pared



# ------------------------------------------------------------
#  ACTORES: jugador, puerta al pueblo y escalera de bajada.
#  El jugador y la puerta ya existen en la escena: aqui solo se los MUEVE a la sala de
#  entrada, que cambia con cada piso.
# ------------------------------------------------------------
func _colocar_actores(por_la_bajada: bool = false) -> void:
	if _piso.gen.salas.is_empty():
		push_warning("[mazmorra] el generador no saco ninguna sala")
		return

	var entrada: Rect2i = _piso.gen.salas[0]
	var centro: Vector2 = _piso.gen.centro_px(entrada.get_center())
	var lejana: Rect2i = _piso.zonas_piso._sala_mas_lejana(entrada)
	var fondo: Vector2 = _piso.gen.centro_px(lejana.get_center()) if lejana.size != Vector2i.ZERO else centro
	# (08/12, el jefe: "hay que arreglar como aparecen los personajes al subir y bajar de piso") LAS ESCALERAS EN LA
	# PARED se buscan YA, antes de decidir donde apareces: bajando llegas DELANTE de la de subir del piso nuevo, y
	# subiendo, delante de la de bajar. Antes caias en el centro de la sala, que con la cueva puede ser ROCA y que
	# ademas ya no esta junto a la escalera. Siempre en una celda de SUELO (escaleras_pared.suelo_cerca).
	var tramo: String = TerrenoSprites.tramo_de(_piso._piso_estilo())
	var pared_boca: Dictionary = _TEsc.buscar(_piso.gen, entrada)
	_pared_boca = pared_boca
	_sala_bajada = lejana
	_pared_bajada = _TEsc.buscar(_piso.gen, lejana) if lejana.size != Vector2i.ZERO else {}
	if not _pared_bajada.is_empty():
		_pared_bajada["tramo"] = tramo
	# (08/12, el jefe: "al bajar al piso 6 directo he salido en la bajada al 7, no en la puerta al pueblo") la SALIDA AL
	# PUEBLO de un piso de jefe tambien se busca YA: por el atajo se llega delante de ella
	_pared_salida = {}
	if not _pared_bajada.is_empty() and Game.reloj_jefes.BOSSES.has(_piso._numero()):
		_pared_salida = _TEsc.buscar(_piso.gen, lejana, [_pared_bajada["boca"]])
	var cel: float = float(DungeonGenerator.CELDA)
	centro = _TEsc.suelo_cerca(_piso.gen, (Vector2(pared_boca["pos"]) + Vector2(pared_boca["normal"]) * 1.5 * cel) if not pared_boca.is_empty() else centro)
	fondo = _TEsc.suelo_cerca(_piso.gen, (Vector2(_pared_bajada["pos"]) + Vector2(_pared_bajada["normal"]) * 1.5 * cel) if not _pared_bajada.is_empty() else fondo)

	# DONDE APARECES:
	#  - Si CARGAS una partida hecha dentro de la mazmorra: en el sitio EXACTO donde guardaste.
	#  - Si vienes de abajo (has SUBIDO): por la escalera del fondo, no en la boca del piso.
	#    Subir no puede ser un atajo a la salida: hay que rehacer el camino.
	#  - Si entras por el ATAJO a un piso de boss: por SU puerta al pueblo, que esta en el fondo.
	#    Ese es el premio del jefe; dejarte en la boca te obligaria a cruzar el piso otra vez.
	#  - Si no: en la boca del piso.
	# El recado del atajo se consume SIEMPRE (aunque mande pos_cargada): es de un solo uso y no
	# puede quedarse encendido para el siguiente piso que se construya.
	var por_atajo: bool = Game.entrada_por_atajo
	Game.entrada_por_atajo = false
	var destino: Vector2 = fondo if (por_la_bajada or por_atajo) else centro
	var cargada: bool = Game.partidas.pos_cargada != Vector2.INF
	if Game.partidas.pos_cargada != Vector2.INF:
		# (10/12) solo si hoy es suelo y no de una ruina (un piso de otro trazado o una ruina cerrada): si no, la boca
		if preload("res://scripts/net/red/llegada_sala.gd").guardado_vale(_piso.gen, Game.partidas.pos_cargada):
			destino = Game.partidas.pos_cargada
		else:
			print("[mazmorra] donde guardaste ya es roca (o una ruina): apareces en la boca del piso")
			cargada = false
		Game.partidas.pos_cargada = Vector2.INF   # de un solo uso: solo al cargar la partida

	# La zona en la que caes, sea cual sea el camino por el que has llegado (boca, fondo o el sitio
	# exacto de una partida cargada): _crear_zonas la lee para NO poblarla. Se saca del destino YA
	# resuelto y no de gen.salas[0], que solo acertaba cuando entrabas por la boca.
	_piso._zona_aterrizaje = _piso.gen.zona_en(Vector2i((destino / float(DungeonGenerator.CELDA)).floor()))

	# SALAS SEGURAS: la de la BOCA y la del FONDO. Con esas dos quedan cubiertas las tres puertas del
	# piso, sin tener que ir puerta por puerta: la salida al pueblo se planta 3 celdas al lado de la
	# bajada (ver abrir_salidas), y en el piso 1 la puerta al pueblo esta en la propia boca.
	# Se marcan aunque este piso no tenga bajada todavia (jefe sin matar): la sala del fondo es la
	# misma, y si la matas se abre ahi.
	_piso.zonas_piso._marcar_seguras([entrada.get_center(), lejana.get_center() if lejana.size != Vector2i.ZERO else entrada.get_center()])

	var player := PisoVivo.primero_de(_piso, &"player")
	# (08/12, el jefe) llegando POR UNA ESCALERA DE LA PARED: el grupo en formacion delante de su boca, mirando hacia
	# dentro de la sala (llegada_formacion.gd). Una partida cargada o la escalera de suelo de siempre: como antes.
	var llega_por: Dictionary = {}
	if not cargada:
		llega_por = _pared_bajada if por_la_bajada else pared_boca
		if por_atajo:
			llega_por = _pared_salida if not _pared_salida.is_empty() else _pared_bajada
	if player != null and not llega_por.is_empty():
		preload("res://scripts/actors/player/llegada_formacion.gd").colocar(player, _piso.gen, Vector2(llega_por["boca"]), Vector2(llega_por["normal"]), por_la_bajada)
	elif player != null and player.has_method("recolocar"):
		player.recolocar(destino)  # recolocar, no mover a pelo: no regala excelia de distancia

	# Que hay en la BOCA del piso, 2 celdas por encima de ti:
	#  - piso 1: la PUERTA al pueblo (el pueblo esta en la entrada de la mazmorra, no en
	#    cada piso: si te sigue hacia abajo, del piso 5 sales al pueblo de un paso).
	#  - piso 2+: una escalera de SUBIR al piso anterior. La puerta se aparta y se esconde.
	var boca: Vector2 = _TEsc.suelo_cerca(_piso.gen, centro + Vector2(0.0, -2.0 * float(DungeonGenerator.CELDA)))
	# (08/12) EN LA PARED de la sala de entrada si tiene un tramo recto (piso/escaleras_pared.gd); si no, la de suelo
	if not pared_boca.is_empty():
		boca = pared_boca["pos"]
	var puerta: Node = _piso.get_node_or_null(_piso.puerta_pueblo)
	if puerta is Node2D:
		var en_superficie: bool = _piso._numero() <= 1
		(puerta as Node2D).visible = en_superficie
		# Fuera del alcance del jugador (la interaccion va por distancia): si solo la
		# ocultamos, seguiria siendo pulsable con F desde la sala de entrada.
		(puerta as Node2D).global_position = boca if en_superficie else Vector2(-1e6, -1e6)
		if en_superficie and not pared_boca.is_empty():
			_TEsc.vestir_puerta(puerta as Node2D, pared_boca, tramo)

	if _piso._numero() > 1:
		var subir = _stairs_script.new()
		subir.sube = true
		subir.position = boca
		if not pared_boca.is_empty():
			subir.set_meta("pared", pared_boca)
			subir.set_meta("tramo", tramo)
		_piso._geo.add_child(subir)

	# El BOSS del piso (si lo hay) guarda la sala central. Se coloca ANTES que la escalera,
	# porque mientras siga sin caer la primera vez no hay escalera que colocar.
	_colocar_boss()

	# La escalera de BAJAR, en la sala mas LEJANA a la entrada: descender obliga a cruzar la
	# mazmorra, que es justo donde el sistema de spawns se tiene que sostener. Va 2 celdas
	# por encima del centro (igual que la boca) para no aterrizar ENCIMA de ella al subir.
	#
	# EXCEPCION: en un piso con boss SIN MATAR no hay bajada ni salida. Es un callejon: o lo
	# matas, o te vuelves por donde has venido.
	_piso._salida_pos = _TEsc.suelo_cerca(_piso.gen, fondo + Vector2(0.0, -2.0 * float(DungeonGenerator.CELDA)))
	if not _pared_bajada.is_empty():
		_piso._salida_pos = _pared_bajada["pos"]
	if lejana.size != Vector2i.ZERO and not Game.reloj_jefes.piso_bloqueado(_piso._numero()):
		abrir_salidas()


# La bajada al piso siguiente y, si el piso tiene BOSS, una salida al pueblo a su lado. Se
# llama al construir un piso ya abierto, y en caliente cuando cae el boss (enemy.gd:morir).
func abrir_salidas() -> void:
	if _piso._salidas_puestas or _piso._salida_pos == Vector2.INF:
		return
	_piso._salidas_puestas = true

	var bajar = _stairs_script.new()
	bajar.position = _piso._salida_pos
	if not _pared_bajada.is_empty():
		bajar.set_meta("pared", _pared_bajada)
		bajar.set_meta("tramo", String(_pared_bajada["tramo"]))
	bajar.piso_abajo = _piso._numero() + 1
	_piso._geo.add_child(bajar)

	# Salida al PUEBLO junto a la bajada: el premio del boss es no tener que desandar el
	# camino. Van separadas 3 celdas porque el jugador solo puede interactuar con el
	# interactable MAS CERCANO (player.interaccion._try_interact): pegadas, una taparia a la otra.
	if not Game.reloj_jefes.BOSSES.has(_piso._numero()):
		return
	var puerta = _exit_script.new()
	puerta.position = _piso._salida_pos + Vector2(3.0 * float(DungeonGenerator.CELDA), 0.0)
	if not _pared_bajada.is_empty():   # (08/12) la bajada esta en la pared: la salida, 3 celdas hacia dentro de la sala
		puerta.position = _piso._salida_pos + Vector2(_pared_bajada["normal"]) * 3.0 * float(DungeonGenerator.CELDA)
		# (08/12, el jefe: "en el piso 12 estaban las de caracol: pon en una de las paredes de al lado las de subir al
		# pueblo") en otro tramo recto de la misma sala, lejos de la bajada; si no lo hay, la caracol de siempre
		var otra: Dictionary = _pared_salida
		if not otra.is_empty():
			puerta.position = otra["pos"]
			puerta.set_meta("pared", otra)
			puerta.set_meta("tramo", String(_pared_bajada["tramo"]))
	_piso._geo.add_child(puerta)


# ------------------------------------------------------------
#  BOSS: guarda la sala central y bloquea la bajada hasta que cae (la primera vez).
# ------------------------------------------------------------
func _colocar_boss() -> void:
	# EL PISO QUE SE ESTA CONSTRUYENDO, no Game.current_floor. Era el unico sitio de todo el bloque
	# del jefe que preguntaba por current_floor (los demas -las lineas de abajo, _repoblar_boss y la
	# restauracion de memoria- ya usan _piso_construido), y los dos pueden ir desacompasados: una
	# transicion de escalera, una construccion diferida desde _ready, o el piso de otro jugador en
	# multi. Cuando divergen se planta el jefe EQUIVOCADO, o ninguno -- y como piso_bloqueado() cierra
	# la bajada y la salida hasta que cae, el piso se queda en callejon sin salida.
	var data: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	if data == null:
		return
	# LA SALA RESERVADA del generador (la grande del centro, ver SALA_JEFE_MULT). _sala_central se
	# queda de respaldo: es lo que valia antes y sigue valiendo si por lo que sea no hubo reserva
	# (un piso demasiado pequeño para la sala grande).
	var sala: Rect2i = _piso.estanque_recolectables._sala_central()
	if _piso.gen.sala_jefe >= 0 and _piso.gen.sala_jefe < _piso.gen.salas.size():
		sala = _piso.gen.salas[_piso.gen.sala_jefe]
	if sala.size == Vector2i.ZERO:
		return
	# La ZONA se marca AQUI MISMO (sincrono): _crear_zonas la lee justo despues para NO poblar la
	# sala del boss. Diferir esto le pondria escolta al jefe.
	#
	# Y se marca ANTES de los dos "return" de abajo a proposito: la sala del jefe es suya SIEMPRE,
	# tambien cuando el piso se restaura de memoria o cuando el jefe esta muerto esperando su reloj.
	# Antes esto colgaba del caso "piso nuevo", asi que un piso ya pisado le llenaba la sala de
	# escolta; con la mazmorra persistente eso pasaria casi siempre.
	_piso._sala_boss = _piso.gen.zona_en(sala.get_center())   # su zona NO parira bichos (ver _crear_zonas)
	_piso.memoria_piso._boss_sala = sala
	_piso._boss_pos = _piso.gen.centro_px(sala.get_center())  # donde renace si su reloj cumple (ver _repoblar_boss)
	_piso.memoria_piso._boss_radio = _radio_merodeo_boss(sala)

	# MULTIJUGADOR (hito 5.2): el BICHO lo pare el DUEÑO del piso, que es quien lo simula; el que
	# solo espeja lo ve por Net. Pero la SALA de arriba se marca en TODAS las maquinas: el estanque,
	# el rio, el musgo y el decorado del jefe la leen, y con este corte encima del marcado el espejo
	# se quedaba sin sala del jefe, la metia en el sorteo del estanque y dibujaba OTRO mapa (playtest
	# del 11/09/2026: agua, musgo y peces en sitios distintos para cada uno).
	if not Net.pisos.simulo_el_piso_de(_piso):
		return

	# Si el piso se RESTAURA de memoria, el boss ya vendra con los demas enemigos: no duplicar.
	if Game.memoria_pisos.has(_piso._piso_construido):
		return
	# Y si esta MUERTO y su reloj no ha cumplido, no se planta: la mazmorra ya no se olvida al pasar
	# por el pueblo, asi que el jefe vuelve por tiempo (ver Game.reloj_jefes.BOSS_RESPAWN).
	if not Game.reloj_jefes.boss_disponible(_piso._piso_construido):
		print("[mazmorra] el jefe del piso ", _piso._piso_construido, " sigue muerto: aun le queda reloj")
		return
	# Y se le abre hueco en el aforo, igual que en el respawn por reloj (ver _hacer_sitio_al_jefe).
	_piso.salon_jefe._hacer_sitio_al_jefe()
	# El BICHO, en cambio, DIFERIDO, por lo mismo que poblar()/_colocar_recolectables:
	# crear_enemigo cuelga al enemigo de Main (get_parent()), y si el piso se construye desde
	# _ready (entrar por el ATAJO, o cargar una partida en este piso) Main aun esta montando sus
	# hijos y Godot RECHAZA el add_child: el boss se creaba y no entraba en la escena. Bajando por
	# la escalera nunca se noto, porque regenerar() corre con todo montado.
	call_deferred("_parir_boss", data, _piso.gen.centro_px(sala.get_center()), _piso._piso_construido)


# ============================================================
#  FORMACIONES DE CUEVA
#  Columnas de piedra sueltas en medio de las salas, a partir del tramo de cueva. Son ROCA DE
#  VERDAD: chocas con ellas y TAPAN LA LUZ, asi que detras de una columna no se ve y puede haber
#  algo esperando. Por eso se marcan en el generador y no como un adorno pintado encima: asi la
#  colision, la vision, la IA y el aforo se enteran solos, sin que ninguno tenga que saber que
#  existen las formaciones.
#
#  LA REGLA QUE NO SE PUEDE ROMPER: una columna NUNCA puede cerrar un paso. Una piedra en un
#  pasillo o en la boca de una sala te deja sin poder bajar, y encima por sorteo. No se confia en
#  que "casi nunca" pase: se comprueba.
# ============================================================
# Pocas: una o dos por sala, que es lo que rompe la sala vacia sin estorbar de verdad.
const FORMACION_MIN := 1
const FORMACION_MAX := 2
# Celdas libres que se dejan hasta el borde de la sala. Una columna pegada a la pared estrangula la
# boca del pasillo igual que una puesta dentro de el.
const FORMACION_MARGEN := 2
# Separacion minima entre dos formaciones: dos juntas hacen un tapon aunque cada una por separado
# se pueda rodear.
const FORMACION_SEPARACION := 5
# Hueco central que se respeta en las salas donde CABE UN CHARCO, porque el estanque se elige mas
# tarde -- cuando estas piedras ya estan puestas -- y siempre va al centro de su sala. En las salas
# pequeñas no se respeta nada: ahi no puede caer un charco (ver _elegir_estanque, que exige el
# tamaño del charco mas cuatro), y reservarles el centro las dejaba sin un solo sitio valido.
# Ese era el motivo de que salieran 2 columnas por PISO en vez de 1-2 por SALA.
const FORMACION_CENTRO_LIBRE := Vector2i(8, 7)


func _sembrar_formaciones() -> void:
	# LO PRIMERO, VACIAR: esto se llama en cada piso, y los dos "return" de abajo son lo normal en
	# los pisos de arriba. Sin limpiar aqui, subir del 7 al 6 se traia las columnas del 7 puestas y
	# se pintarian estalagmitas en celdas que ahi son suelo llano.
	_piso._celdas_formacion.clear()
	_piso._es_formacion.clear()
	if _piso.gen == null or _piso.gen.salas.is_empty():
		return
	if not TerrenoSprites.hay_formaciones(_piso._piso_construido):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _piso.geometria._semilla_del_piso() + 5501   # de la SEMILLA: host e invitado ven las mismas piedras

	# Las tres salas con papel propio se quedan limpias: la boca (donde apareces), la del fondo
	# (escalera y salida) y la del jefe.
	var entrada: Rect2i = _piso.gen.salas[0]
	var fondo: Rect2i = _piso.zonas_piso._sala_mas_lejana(entrada)
	var central: Rect2i = _piso.estanque_recolectables._sala_central()

	var referencia: Vector2i = entrada.get_center()
	var antes: int = _piso.gen.alcanzables(referencia)
	var puestas: Array[Vector2i] = []
	for sala in _piso.gen.salas:
		await preload("res://scripts/world/piso/a_trozos.gd").pausa()
		if sala == entrada or sala == fondo or sala == central:
			continue
		var cuantas: int = rng.randi_range(FORMACION_MIN, FORMACION_MAX)
		for _i in range(cuantas):
			var c: Vector2i = _sitio_para_formacion(sala, puestas, rng)
			if c == Vector2i.MAX:
				continue
			_piso.gen.poner_roca(c)
			# LA COMPROBACION: si al ponerla se puede llegar andando a menos sitios que antes, esa
			# piedra tapaba el unico paso. Se retira y no se discute.
			if _piso.gen.alcanzables(referencia) != antes - 1:
				_piso.gen.solido[c.y * _piso.gen.ancho + c.x] = 0
				_piso.gen.zona_de[c.y * _piso.gen.ancho + c.x] = _piso.gen.zona_en(sala.get_center())
				(_piso.gen.zonas[_piso.gen.zona_en(sala.get_center())]["celdas"] as Array).append(c)
				continue
			antes -= 1        # esa celda ya no es suelo: el recuento baja con ella
			puestas.append(c)
	_piso._celdas_formacion = puestas
	_piso._es_formacion.clear()
	for c in puestas:
		_piso._es_formacion[c] = true
	if not puestas.is_empty():
		print("[mazmorra] piso %d: %d formaciones de piedra" % [_piso._piso_construido, puestas.size()])


# Un sitio valido para una columna dentro de esta sala, o Vector2i.MAX si no lo hay.
func _sitio_para_formacion(sala: Rect2i, puestas: Array[Vector2i],
		rng: RandomNumberGenerator) -> Vector2i:
	var centro: Vector2i = sala.get_center()
	for _intento in range(24):
		var c := Vector2i(
			rng.randi_range(sala.position.x + FORMACION_MARGEN,
				sala.position.x + sala.size.x - FORMACION_MARGEN - 1),
			rng.randi_range(sala.position.y + FORMACION_MARGEN,
				sala.position.y + sala.size.y - FORMACION_MARGEN - 1))
		# El centro libre, SOLO en las salas donde cabria un charco (ver FORMACION_CENTRO_LIBRE).
		if sala.size.x >= Mod._TEstanqueRecolectables.ESTANQUE_CELDAS.x + 4 and sala.size.y >= Mod._TEstanqueRecolectables.ESTANQUE_CELDAS.y + 4:
			if absi(c.x - centro.x) <= FORMACION_CENTRO_LIBRE.x / 2 \
					and absi(c.y - centro.y) <= FORMACION_CENTRO_LIBRE.y / 2:
				continue
		# AISLADA: sus ocho vecinas tienen que ser suelo. Asi es una piedra en medio de la sala y no
		# un bulto pegado a la pared, que es lo que estrecharia un paso sin parecerlo.
		var libre: bool = true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if _piso.gen.es_solido(c + Vector2i(dx, dy)):
					libre = false
					break
			if not libre:
				break
		if not libre:
			continue
		var lejos: bool = true
		for p in puestas:
			if absi(p.x - c.x) < FORMACION_SEPARACION and absi(p.y - c.y) < FORMACION_SEPARACION:
				lejos = false
				break
		if lejos:
			return c
	return Vector2i.MAX


# Cuanto merodea el jefe dentro de su sala. MISMO criterio que las zonas normales (medio lado corto,
# ver _crear_zonas) porque el problema es el mismo: que no se salga de lo suyo. Lo unico distinto es
# el techo, mas alto: una zona corriente comparte sala con mas corros y el jefe tiene la suya
# entera para el, asi que capandolo a lo mismo se quedaria dando vueltas en un pañuelo en el centro.
#
# Nace en el CENTRO de la sala (no pegado a una pared como la morralla), asi que un circulo a su
# alrededor cae dentro de la sala y no hace falta darle la lista de celdas pisables.
# Lo que ocupa medio jefe. Es una estimacion a ojo y generosa a proposito: el tamaño de verdad sale
# del sprite (SpritesEnemigo.tam_cuerpo) y aqui todavia no hay bicho -- el radio se decide al colocar
# la sala, antes de parirlo. Pasarse un poco solo le quita unos pixeles de paseo; quedarse corto lo
# encajona contra la pared, que es lo que se venia a arreglar.
const BOSS_BULTO := 52.0


# ============================================================
#  EL AGUJERO DE UN JEFE SE MIDE POR EL JEFE
# ============================================================
# Nada de esto puede ser una constante. El Rey Slime ocupa 2,8 celdas; el dia que haya un jefe que
# ocupe once, un corro fijo de 5x5 le quedaria pequeño para nacer y su parte solida lo dejaria
# emparedado. Todo sale de su cuerpo, asi que un jefe nuevo funciona sin tocar una linea.

# Lo que mide de ancho, en celdas. Cero si no se puede saber (sprite de fichero en vez de generado).
func _celdas_de_ancho(data: EnemyData) -> int:
	if data == null:
		return 0
	var t: Vector2 = SpritesEnemigo.tam_cuerpo(data)
	if t == Vector2.ZERO:
		return 0
	return int(ceil(maxf(t.x, t.y) / float(DungeonGenerator.CELDA)))


# EL CORRO QUE REVIENTA: EL DEL BICHO, ni mas ni menos. Su medio cuerpo, o sea un agujero del ancho
# justo por el que sale.
#
# Estuvo con una celda de holgura de mas y salia demasiado grande -- el Rey Slime, que ocupa tres
# celdas, reventaba un corro de 7x7 en una sala que a veces no da ni para eso. Un agujero del tamaño
# del bicho es lo que se lee bien: por ahi ha salido ESO. Y crece solo con el que venga: uno que
# ocupe once celdas se lleva por delante once.
func _radio_aviso_de(data: EnemyData) -> int:
	var anchas: int = _celdas_de_ancho(data)
	if anchas <= 0:
		return BOSS_AVISO_RADIO
	return maxi(1, int(float(anchas) * 0.5))


# Y LO QUE DE ESE CORRO CORTA EL PASO: TODO EL AGUJERO. Ahora que el corro es del tamaño del bicho y
# no mas, cabe entero dentro de su sala y le queda sitio de sobra para rodearlo -- que era el
# problema de verdad, no el hecho de que fuera solido: un hoyo de 5x5 (o 7x7) en una sala de siete
# celdas no deja por donde pasar a un bicho de tres.
func _radio_solido_de(data: EnemyData) -> int:
	return _radio_aviso_de(data)

func _radio_merodeo_boss(sala: Rect2i) -> float:
	var lado: float = float(mini(sala.size.x, sala.size.y)) * float(DungeonGenerator.CELDA)
	# LA MITAD DEL LADO CORTO ES DEMASIADO para un bicho del tamaño del jefe: el radio se mide desde
	# el CENTRO del bicho, asi que con medio lado su borde acaba METIDO EN LA PARED -- deambulaba
	# hacia abajo y se quedaba sin sitio para moverse, encajonado contra el muro.
	#
	# Se le descuenta su propio cuerpo (BOSS_BULTO, una estimacion generosa del radio de un jefe:
	# escala 2,8 sobre una celda de 32 son unos 45 px de medio cuerpo, y se redondea hacia arriba para
	# que le quede holgura). El suelo de 64 px se respeta igual: una sala minima le deja poco, pero
	# clavarlo en el sitio es peor.
	return clampf(lado * 0.5 - BOSS_BULTO, 64.0, 220.0)


# El parto del boss, ya con el arbol montado. Lleva el piso al que pertenece: si entre el diferido y
# esta llamada el piso ha cambiado, este jefe ya no es de aqui y no se planta.
func _parir_boss(data: EnemyData, pos: Vector2, piso: int) -> void:
	if piso != _piso._piso_construido:
		return
	# t = 1.0 (el techo de su franja) y la mutacion A DADOS como cualquier otro (-1): un jefe TAMBIEN
	# puede salir mutante, solo que con multiplicadores mucho mas suaves -- los suyos los elige
	# EnemyData.mult_mutante por la bandera de jefe, que ya va puesta desde crear_enemigo.
	# El RADIO es lo que le deja merodear por su sala. Estaba a 0, y por eso el Rey Slime se quedaba
	# clavado en el centro y solo se movia para perseguirte: sin radio no hay a donde deambular.
	var e = _piso.crear_enemigo(data, pos, _piso.memoria_piso._boss_radio, 1.0, -1, true)
	# Sale TREPANDO hacia fuera: _mandarlo_al_hueco decide por donde hay sitio y devuelve el hogar, y
	# _emerger lo lleva del centro del agujero hasta el borde mientras se estira.
	# La SALIDA sale de _mandarlo_al_hueco: un punto de su sala que YA se ha comprobado que es suelo
	# y que le cabe el cuerpo. No una cuenta.
	var salida: Vector2 = _mandarlo_al_hueco(e, pos)
	_emerger(e, pos, salida)


func _mandarlo_al_hueco(e: Node2D, centro: Vector2) -> Vector2:
	if e == null or not is_instance_valid(e) or _piso.gen == null:
		return centro
	var data: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	var cel_centro: Vector2i = _piso.avisos_piso.celda_de_px(centro)
	var radio_b: int = _radio_aviso_de(data)
	var anchas: int = maxi(1, _celdas_de_ancho(data))
	# Celdas libres que tiene que haber a su alrededor para que QUEPA: medio cuerpo a cada lado.
	var holgura: int = int(ceil(float(anchas) * 0.5))

	# LAS CELDAS DE SU SALA, como cualquier otro bicho. Antes los puntos salian de sondas radiales --
	# puntos sueltos sobre unos rayos, sin mirar si el bicho cabia ahi --, y por eso el jefe se pasaba
	# la vida andando contra las paredes mientras el resto de enemigos no: ellos deambulan por las
	# celdas de su zona (SpawnZone.puntos), que son suelo de verdad y con sitio. Ahora hace lo mismo.
	var puntos: Array = []
	var sala: Rect2i = _piso.memoria_piso._boss_sala
	if sala.size == Vector2i.ZERO:
		sala = Rect2i(cel_centro - Vector2i(3, 3), Vector2i(7, 7))
	for y in range(sala.position.y, sala.position.y + sala.size.y):
		for x in range(sala.position.x, sala.position.x + sala.size.x):
			var c := Vector2i(x, y)
			# NI EL AGUJERO NI SU ORILLA. No basta con salirse del corro: el jefe mide varias celdas, y
			# con el centro justo en el borde su CUERPO sigue tapando el hoyo -- se le veia "dentro del
			# agujero" aunque su celda estuviera fuera. Se aparta ademas su medio cuerpo.
			if maxi(absi(c.x - cel_centro.x), absi(c.y - cel_centro.y)) <= radio_b + holgura:
				continue
			if not _hueco_libre(c, holgura):
				continue
			puntos.append(_piso.gen.centro_px(c))

	# El hogar: el punto valido MAS LEJANO del agujero, que es el que mas despejado tiene alrededor.
	# Y LA SALIDA: el MAS CERCANO, que es adonde se le lleva al terminar de trepar.
	var mejor := centro
	var mejor_d: float = -1.0
	var salida := centro
	var salida_d: float = INF
	for p in puntos:
		var d: float = (p as Vector2).distance_to(centro)
		if d > mejor_d:
			mejor_d = d
			mejor = p
		if d < salida_d:
			salida_d = d
			salida = p
	if puntos.is_empty():
		puntos.append(centro)
	if e.has_method("asignar_zona"):
		e.call("asignar_zona", puntos, mejor)
	return salida


# ¿Le caben 'holgura' celdas de suelo alrededor a esa celda? Es lo que separa un sitio por el que un
# bicho GRANDE puede pasar de uno donde solo cabe una rata.
func _hueco_libre(c: Vector2i, holgura: int) -> bool:
	var suelo: TileMapLayer = _piso.avisos_piso._tm.get("suelo", null)
	if suelo == null:
		return true
	for dy in range(-holgura, holgura + 1):
		for dx in range(-holgura, holgura + 1):
			if suelo.get_cell_source_id(c + Vector2i(dx, dy)) < 0:
				return false
	return true


# ¿Se puede pisar ese punto? Se le pregunta a la CAPA DEL SUELO, que es lo que se ve: si ahi hay
# baldosa de suelo, se anda.
func _pisable_px(p: Vector2) -> bool:
	var suelo: TileMapLayer = _piso.avisos_piso._tm.get("suelo", null)
	if suelo == null:
		return true
	return suelo.get_cell_source_id(_piso.avisos_piso.celda_de_px(p)) >= 0


# EL JEFE SALE DEL AGUJERO, no aparece plantado encima de el. Se abre el boquete, y del boquete sale
# el bicho: sin esto el agujero quedaba de adorno y el jefe se materializaba a su lado, que era como
# contar la historia y ensenar el final por separado.
#
# El truco es el de siempre en pixel art para lo que emerge: se ESTIRA DESDE LOS PIES. El sprite
# arranca aplastado contra el suelo (casi sin alto) y crece hasta el suyo, asi que la silueta va
# asomando de abajo arriba como si trepara. No hace falta recortarlo contra el borde del hueco --
# que obligaria a una mascara y a meterse en el orden de dibujo del piso -- porque el ojo lee el
# estiramiento como salir.
#
# Y sale OSCURO: viene de dentro del agujero, donde no da la luz, y va cogiendo su color segun
# asoma. Es lo que hace que no parezca que se ha escalado un dibujo.
const EMERGER_DUR := 0.75
const EMERGER_APLASTADO := 0.12   # el alto con el que arranca, en fraccion del suyo

# 'hogar' aqui es LA SALIDA: un punto ya validado (suelo y con holgura para su cuerpo) al que se le
# lleva mientras trepa. Ver _mandarlo_al_hueco.
func _emerger(e: Node2D, centro: Vector2, hogar: Vector2) -> void:
	if e == null or not is_instance_valid(e):
		return
	var suyo: Vector2 = e.scale
	# QUIETO MIENTRAS SALE. El bicho MERODEA: su propio proceso le escribe la posicion cada frame, y
	# una animacion de posicion compite con el y pierde -- el jefe acababa saliendo desplazado del
	# agujero, en cualquier sitio menos en su boca. Se le congela el proceso mientras emerge y se le
	# devuelve al terminar, que ademas es lo que tiene sentido: todavia no ha salido, no puede andar.
	var proc: bool = e.is_processing()
	var fis: bool = e.is_physics_processing()
	e.set_process(false)
	e.set_physics_process(false)
	var t: Tween = _piso.create_tween()
	t.set_parallel(true)
	t.tween_property(e, "scale", suyo, EMERGER_DUR).from(
		Vector2(suyo.x, suyo.y * EMERGER_APLASTADO)).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT)
	# Y SE SALE DEL AGUJERO. Antes solo se estiraba, y el jefe se quedaba merodeando ENCIMA del negro
	# -- flotando sobre el vacio por el que acababa de salir -- porque hasta su hogar hay que ANDAR y
	# eso tarda. Aqui se le lleva del centro al borde mientras trepa, que es un paso y se ve.
	#
	# La posicion SI se puede animar ahora: durante esto tiene el proceso congelado, asi que su IA no
	# esta escribiendola en paralelo (que fue lo que hizo que el primer intento saliera desplazado).
	# EL DESTINO VIENE YA COMPROBADO. Antes se calculaba aqui a ojo -- "tantas celdas del centro en la
	# direccion del hogar" --, y como el tween mueve la posicion IGNORANDO LA COLISION, esa cuenta
	# podia dejar al jefe DENTRO DE UN MURO. Y ahi no lo saca nadie: se quedaba enganchado en el borde
	# para siempre, incluso despues de que el agujero se cerrara.
	t.tween_property(e, "global_position", hogar, EMERGER_DUR).from(centro).set_trans(
		Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# Del negro del hueco a su color: viene de dentro, donde no da la luz. Mas rapido que el
	# estiramiento, asi que lo ultimo que se ve es la forma asentandose.
	t.tween_property(e, "modulate", Color.WHITE, EMERGER_DUR * 0.7).from(
		Color(0.15, 0.15, 0.18))
	await t.finished
	if is_instance_valid(e):
		e.set_process(proc)
		e.set_physics_process(fis)
		e.scale = suyo
		e.modulate = Color.WHITE
# El corro por defecto, para un jefe del que no se sepa el tamaño: 5x5. Los que si tienen sprite
# generado se miden (ver _celdas_de_ancho), porque el corro TIENE QUE CRECER CON EL BICHO -- un jefe
# que ocupa once celdas no puede salir por un agujero de cinco.
const BOSS_AVISO_RADIO := 2
