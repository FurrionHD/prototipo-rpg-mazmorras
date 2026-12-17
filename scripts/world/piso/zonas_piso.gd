# ============================================================
# ZONAS: las seguras, la sala mas lejana, crear zonas, precalentar sprites y poblar el piso
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# El aforo por zona TAMBIEN se escala con la profundidad (AFORO_ZONA_GROWTH, su propia rampa): si
# solo creciera el numero de bichos del piso, un piso hondo seria el mismo mapa con mas salas de
# tres, y lo que se quiere es que ABAJO TE ENCUENTRES CORROS MAS GORDOS. Con topes duros, eso si:
#   - la sala se queda en 5 = MAX_COMBATIENTES (Enemy). Mas de cinco no caben en una pelea, asi
#     que el sexto solo serviria para mirar; el sitio para crecer es el numero de salas, no el
#     tamaño del corro. OJO: el aforo es cuantos DEAMBULAN, no cuantos te saltan: eso lo modula la
#     tendencia de manada (escala con tu grupo), asi que un jugador solo no se come 5 por tener sitio.
#   - el pasillo, en 2: un pasillo es un sitio de paso, y peleas a cinco en un tubo de tres
#     celdas de ancho son sitiadas sin escapatoria.
const TOPE_SALA := 5
const TOPE_PASILLO := 2
var _zone_script: GDScript = preload("res://scripts/world/spawn_zone.gd")


# Apunta como SEGURAS las zonas de esas celdas (ver _zonas_seguras). Se llama una sola vez por piso,
# desde _colocar_actores, que es quien sabe donde caen la boca y el fondo.
#
# GUARDA: un piso tiene que poder parir. Si al quitar estas salas quedaran menos de dos zonas con
# paredes propias, no se marca ninguna: mas vale un bicho junto a la escalera que un piso muerto.
# El descuento del jefe se hace a mano porque _sala_boss aun no esta decidido cuando corre esto.
func _marcar_seguras(celdas: Array) -> void:
	var candidatas: Array[int] = []
	for c in celdas:
		var idx: int = _piso.gen.zona_en(c)
		if idx >= 0 and not candidatas.has(idx):
			candidatas.append(idx)

	var paridoras: int = 0
	for i in range(_piso.gen.zonas.size()):
		if candidatas.has(i):
			continue
		if (_piso.gen.zonas[i]["celdas"] as Array).is_empty() or _piso.gen.celdas_de_parto(i).is_empty():
			continue
		paridoras += 1
	if Game.reloj_jefes.BOSSES.has(_piso._piso_construido):
		paridoras -= 1   # la sala central se la queda el jefe y tampoco pare

	if paridoras < 2:
		print("[mazmorra] piso ", _piso._piso_construido, " demasiado pequeño para salas seguras (quedarian ",
			paridoras, " zonas paridoras): se dejan normales")
		return
	_piso._zonas_seguras = candidatas
	print("[mazmorra] salas seguras (sin spawn): zonas ", _piso._zonas_seguras)


# La sala mas lejana a 'desde' SIN CONTAR la del jefe: ahi van la bajada y la puerta al pueblo, y
# las tres puertas del piso tienen que quedar fuera de su terreno (ademas, la sala de una puerta se
# marca SEGURA y la suya no puede serlo).
func _sala_mas_lejana(desde: Rect2i) -> Rect2i:
	var mejor := Rect2i()
	var best_d: float = -1.0
	var origen: Vector2 = Vector2(desde.get_center())
	var suya: Rect2i = _piso.gen.salas[_piso.gen.sala_jefe] if _piso.gen.sala_jefe >= 0 \
		and _piso.gen.sala_jefe < _piso.gen.salas.size() else Rect2i()
	for s in _piso.gen.salas:
		if s == desde or (suya.size != Vector2i.ZERO and s == suya):
			continue
		var d: float = origen.distance_to(Vector2(s.get_center()))
		if d > best_d:
			best_d = d
			mejor = s
	return mejor


# ------------------------------------------------------------
#  ZONAS: una por sala y una por pasillo. Cada una conoce SUS paredes y pare por ellas.
# ------------------------------------------------------------
const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")   # (17/12) montar repartido entre fotogramas

func _crear_zonas() -> void:
	_piso._zonas = Node2D.new()
	_piso._zonas.name = "Zonas"
	_piso.add_child(_piso._zonas)

	# ¿Este piso ya lo habias pisado en esta expedicion? Entonces NO se puebla: se RESTAURA
	# tal y como lo dejaste (mismos bichos, mismos sitios, mismos cadaveres).
	var recordado: bool = Game.memoria_pisos.has(_piso._piso_construido)

	# Zona de la sala donde apareces: se crea igual (sus paredes paren), pero no se puebla. Sale de
	# _colocar_actores, que corre justo antes y es quien sabe donde has caido.
	var zona_entrada: int = _piso._zona_aterrizaje if _piso.entrada_despejada else -1

	# El ritmo de los partos de ESTE piso: cuanto mas hondo, mas seguido pare la pared (ver
	# _factor_spawn_piso). Es el mismo para todas las zonas, asi que se calcula una vez.
	var ritmo: float = _piso.escala_piso._factor_spawn_piso()

	for i in range(_piso.gen.zonas.size()):
		await _Trozos.pausa()
		var z: Dictionary = _piso.gen.zonas[i]
		var celdas: Array = z["celdas"]
		# (17/12) ni de una estalagmita ni de un tronco o un cofre podrido: son roca para el generador, pero no son pared
		var partos: Array = _piso.gen.celdas_de_parto(i).filter(func(p: Dictionary) -> bool: return not _piso._es_formacion.has(p["pared"]))
		if celdas.is_empty() or partos.is_empty():
			continue  # una zona sin paredes propias no puede parir nada

		# La sala del BOSS no pare NADA: el rey slime pelea solo, sin escolta que se te eche
		# encima mientras lo tienes a media vida.
		#
		# Y las SALAS SEGURAS tampoco: las de las puertas del piso (boca, bajada y salida al pueblo)
		# son zona franca. Al no crearles zona se van de una vez del reparto de poblacion, de los
		# partos, de los brotes (provocar_brote recorre _zonas) y de las migraciones de manada
		# (aforo_de_zona da 0 para una zona que no existe). Ver _zonas_seguras.
		#
		# La sala del ESTANQUE entra en el mismo saco por la misma puerta: pescar es pararse quieto
		# un buen rato mirando el agua, y una pared pariendo detras -aunque fuese despacio- convertia
		# eso en una loteria. Ver el comentario de _zona_estanque.
		if i == _piso._sala_boss or _piso._zonas_seguras.has(i) or i == _piso._zona_estanque:
			continue

		var es_sala: bool = z["tipo"] == "sala"
		var zona = _zone_script.new()
		zona.piso = _piso
		zona.zona_idx = i
		zona.tipo = z["tipo"]
		zona.partos = partos
		# Se DIVIDE porque son segundos de ESPERA: mas ritmo = menos espera entre partos.
		zona.intervalo_min = _piso.intervalo_min / ritmo
		zona.intervalo_max = _piso.intervalo_max / ritmo
		# Aforo por AREA: una sala grande sostiene mas bichos que un pasillo. Y el TECHO de ese
		# aforo crece con la profundidad (AFORO_ZONA_GROWTH, su propia rampa): abajo las salas
		# aguantan corros mas gordos, hasta el tope duro (TOPE_SALA = lo que cabe en una pelea).
		var tope: int = maxi(1, celdas.size() / _piso.celdas_por_bicho)
		var techo_base: int = _piso.max_vivos_sala if es_sala else _piso.max_vivos_pasillo
		var techo_duro: int = TOPE_SALA if es_sala else TOPE_PASILLO
		var techo: int = mini(techo_duro, _piso.escala_piso._aforo_zona(techo_base))
		zona.max_vivos = mini(tope, techo)
		# Que deambulen por SU zona y no se vayan a la de al lado.
		var rect: Rect2i = z["rect"]
		var lado: float = float(mini(rect.size.x, rect.size.y)) * float(DungeonGenerator.CELDA)
		zona.wander_radius = clampf(lado * 0.5, 48.0, 160.0)
		# Por donde MERODEAN sus bichos: las celdas pisables de la zona. Antes deambulaban
		# en un circulo alrededor del sitio donde nacian y, como nacen PEGADOS A LA PARED,
		# medio circulo era roca: chocaban y se quedaban clavados contra el muro.
		# El AGUA se cae de la lista: un destino dentro del charco (o pegado a el) deja al bicho
		# empujando contra la colision hasta que el anti-atasco lo manda a casa, y desde fuera parece
		# que se ha metido en el estanque. Filtrar AQUI y no en Enemy vale para los dos caminos que
		# leen esta lista (merodeo normal y unirse_a, que la copia tal cual) y no cuesta nada en vivo.
		# Si una zona fuese TODA agua nos quedariamos sin puntos, asi que hay red de seguridad.
		var pts: Array = []
		var pts_secos: Array = []
		for c in celdas:
			var px: Vector2 = _piso.gen.centro_px(c)
			pts.append(px)
			if not _piso.estanque_recolectables.celda_en_estanque(c):
				pts_secos.append(px)
		zona.puntos = pts_secos if not pts_secos.is_empty() else pts
		zona.hogar = _centro_pisable(pts)
		_piso._zonas.add_child(zona)

	# MULTIJUGADOR (hito 5.2): el DUEÑO del piso puebla/restaura como en solitario (y replica sus
	# bichos por Net). Quien solo lo espeja no puebla NADA en local (recrearia bichos rancios de
	# expediciones viejas de ESTA maquina). En sesion, la memoria que se restaura la siembra Net
	# con la FOTO del piso (ver Net.pisos._viaje_ok), asi que 'recordado' ya sale bien.
	# hay_sitio() ya corta, pero saltarselo ahorra el trabajo entero.
	# LOS SPRITES, ANTES DE QUE NAZCA NADIE. Generarlos cuesta de 0,2 a 1,2 s por tipo, y se pagaba
	# en el _ready del bicho: o sea la primera vez que una pared paria un jabali, en mitad de la
	# partida, se congelaba el juego casi un segundo -- y un BROTE de cinco podia irse a mas de uno.
	# Aqui el tiron cae donde ya se espera, montando el piso, y ademas solo la PRIMERA vez que sale
	# cada tipo en toda la sesion: el cache es estatico (ver SpritesEnemigo.precalentar).
	#
	# Va tambien cuando el piso viene RECORDADO: los bichos restaurados necesitan su sprite igual.
	await _precalentar_sprites()

	var simulo_bichos: bool = Net.pisos.simulo_el_piso_de(_piso)
	if not recordado and simulo_bichos:
		_poblar_el_piso(zona_entrada)

	# DIFERIDO igual que poblar: durante _ready el nodo padre aun se esta montando y Godot
	# rechaza los add_child (los bichos no llegarian a entrar en la escena).
	if recordado and simulo_bichos:
		_piso.memoria_piso.call_deferred("_restaurar_estado")
	call_deferred("_log_poblacion", recordado)


# Deja generados los sprites de TODO lo que puede salir en este piso, jefe incluido.
#
# La lista sale de la propia tabla de spawns (aplanar ya resuelve las familias anidadas), asi que no
# hay una segunda lista que mantener: si mañana entra un bicho nuevo en la tabla, se precalienta
# solo. Lo que no tiene generador (los que aun son un ColorRect) no cuesta nada.
func _precalentar_sprites() -> void:
	var datas: Array = []
	if _piso.spawn_table != null:
		for e in _piso.spawn_table.aplanar(_piso._numero()):
			datas.append(e["data"])
	# El jefe va aparte: no esta en la tabla de partos, y es justo el mas caro de generar.
	var jefe: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._numero())
	if jefe != null:
		datas.append(jefe)
	if datas.is_empty():
		return
	var ms: int = await SpritesEnemigo.precalentar(datas)
	if ms > 0:
		print("[mazmorra] sprites listos para el piso ", _piso._numero(), ": ",
			datas.size(), " tipos en ", ms, " ms")


# POBLACION INICIAL: la fraccion del TOPE DEL PISO que ya esta deambulando cuando llegas.
#
# Antes se aplicaba zona a zona (60% del aforo de CADA zona), y la suma de los aforos se
# pasaba MUY por encima del tope global: el piso nacia lleno a reventar (28/28) y las
# paredes no tenian nada que parir. El goteo de partos, que es EL sistema, no se llegaba a
# ver nunca. Ahora el cupo se calcula sobre el tope del piso y se REPARTE entre las zonas en
# proporcion a su aforo, asi que entrar deja sitio libre a proposito.
#
# La sala de ENTRADA no entra en el reparto: nace limpia (ver entrada_despejada).
func _poblar_el_piso(zona_entrada: int) -> void:
	var cupo: int = int(round(float(_piso.escala_piso.max_vivos()) * _piso.poblacion_inicial))
	if cupo <= 0 or _piso._zonas == null:
		return

	var pobladas: Array = []
	var aforo_total: int = 0
	for hijo in _piso._zonas.get_children():
		if hijo.zona_idx == zona_entrada:
			continue
		pobladas.append(hijo)
		aforo_total += hijo.max_vivos
	if aforo_total <= 0:
		return

	# Reparto proporcional al aforo. El redondeo se hace ACUMULANDO (y no zona a zona) para
	# que los restos no se pierdan: si no, con muchas zonas pequeñas el cupo se quedaba corto.
	var ratio: float = minf(1.0, float(cupo) / float(aforo_total))
	var acumulado: float = 0.0
	var puestos: int = 0
	for zona in pobladas:
		if puestos >= cupo:
			break
		acumulado += float(zona.max_vivos) * ratio
		var n: int = mini(int(round(acumulado)) - puestos, cupo - puestos)
		n = clampi(n, 0, zona.max_vivos)
		if n <= 0:
			continue
		puestos += n
		# DIFERIDO: al construir el piso desde _ready, el nodo padre (Main) aun esta montando
		# sus hijos y Godot rechaza cualquier add_child -> los bichos no llegaban a entrar en
		# la escena. Poblar un frame despues, con el arbol ya montado, los mete sin drama.
		zona.call_deferred("poblar", n)


func _log_poblacion(recordado: bool) -> void:
	print("[mazmorra] ", "RESTAURADO (ya lo habias pisado): " if recordado else "poblacion inicial: ",
		_piso.poblacion._vivos_en_el_piso(), " bichos vivos (tope ", _piso.escala_piso.max_vivos(), ")",
		", ", PisoVivo.nodos_de(_piso, "corpse").size(), " cadaveres")


# El "hogar" de una zona: el punto PISABLE mas cercano a su centro. Se usa el mas cercano
# y no el centro a secas porque un pasillo en L tiene el centro geometrico dentro de la
# roca, y ahi mandariamos a los bichos a empotrarse.
func _centro_pisable(pts: Array) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	var media := Vector2.ZERO
	for p in pts:
		media += p
	media /= float(pts.size())

	var mejor: Vector2 = pts[0]
	var best: float = INF
	for p in pts:
		var d: float = p.distance_squared_to(media)
		if d < best:
			best = d
			mejor = p
	return mejor
