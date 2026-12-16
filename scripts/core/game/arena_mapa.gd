# ============================================================
# LAS ZONAS DE PELEA Y LA ARENA TACTICA en el mapa: la tuya, las de los demas y la camara
# ============================================================
extends Node


# Los DOS de arriba se cargan solo por sus medidas: son las que dicen cuanto sitio de la pantalla se
# queda el HUD de la pelea, y con eso se encuadra la camara del combate en el mapa (ver
# _rect_util_tactico). La escena de combate ya los arrastraba de todas formas.
var _combat_script: GDScript = preload("res://scripts/ui/combat.gd")
var _combat_montaje_script: GDScript = preload("res://scripts/ui/combat_montaje.gd")

func es_arena() -> bool:
	return Game.reloj_pisos.arena_activa


# ============================================================
#  COMBATE TACTICO EN EL MAPA (en obras)
#  La misma pelea de siempre -- mismo motor, mismo daño, misma red -- puesta en escena SOBRE el
#  mapa en vez de en dos filas de tarjetas, con una arena delimitada alrededor del encuentro.
#
#  En la arena de pruebas desde el principio; EN LA MAZMORRA desde el 03/10/2026, con la arena que
#  coge la forma del sitio (ArenaCalculo.forma_de_arena). Las banderas estan para poder apagarlo en
#  un commit si algo se tuerce.
# ============================================================

# DONDE se pelea, siempre con sitio: si alrededor no cabe ni la arena mas pequeña (un piso roto), la minima en el suelo mas cercano.
# (Hasta el 03/12 ahi se abria la pantalla vieja, la de los cinco en fila.)
func _forma_de_arena(enemy_nodes: Array, con_log: bool = false, pe: PeleaViva = null) -> Dictionary:
	var forma: Dictionary = _forma_si_cabe(enemy_nodes, con_log, pe)
	if (forma["rect"] as Rect2i).has_area():
		return forma
	var ref: Node2D = null
	for n in enemy_nodes + [get_tree().get_first_node_in_group("player")]:
		if is_instance_valid(n) and n is Node2D:
			ref = n
			break
	var piso: Node = PisoVivo.primero_de(ref, &"dungeon_floor") if ref != null else null
	return {"rect": ArenaCalculo.minima(piso.get("gen") if piso != null else null, ref.global_position if ref != null else Vector2.ZERO),
		"mascara": PackedByteArray()}


# DONDE se pelearia: {"rect": Rect2i en CELDAS, "mascara": PackedByteArray} (ver
# ArenaCalculo.forma_de_arena; mascara vacia = el rectangulo entero). rect vacio = aqui no cabe.
# Lo calcula SIEMPRE esta maquina y, en multi, viaja al espejo: que cada uno lo recalcule por su
# cuenta es un desincronizado que solo se nota cuando alguien se atasca contra una pared invisible.
func _forma_si_cabe(enemy_nodes: Array, con_log: bool = false, pe: PeleaViva = null) -> Dictionary:
	if pe == null:
		pe = Game.pelea
	var nada: Dictionary = {"rect": Rect2i(), "mascara": PackedByteArray()}
	# EL SUELO Y LOS ALIADOS SON LOS DEL PISO DE LA PELEA (etapa 3): en la sala hay varios. Con uno, los de siempre.
	var ref: Node = null
	for n in enemy_nodes:
		if is_instance_valid(n):
			ref = n
			break
	var piso: Node = PisoVivo.primero_de(ref, &"dungeon_floor") if ref != null 		else get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or piso.get("gen") == null:
		return nada
	# LA SEMILLA: el centro de gravedad de los que empiezan la pelea, los suyos y los mios.
	var puntos: Array = []
	var quien: Array = []   # para el log: quien es cada punto (mismo orden que 'dentro')
	var enemigos: int = 0
	for n in enemy_nodes:
		if is_instance_valid(n) and n is Node2D:
			puntos.append((n as Node2D).global_position)
			quien.append("enemigo %s" % n.name)
			enemigos += 1
	# EL "JUGADOR" DE QUIEN EJECUTA UNA PELEA DE FICHAS NO CUENTA (08/10, log del playtest: casi todas las peleas del
	# piso 6 salian con "TROZOS SEPARADOS"). El Godot de pelea (entonces un trabajador) tenia su nodo "player", quieto donde nace el piso (la sala del
	# baul y la vuelta al pueblo), y se le añadia esa sala entera a la zona. Alli los que pelean son las fichas.
	var yo: Node = get_tree().get_first_node_in_group("player") if pe.puntos_arena_fichas.is_empty() else null
	if yo != null and yo is Node2D:
		puntos.append((yo as Node2D).global_position)
		quien.append("jugador")
	# LA SALA no tiene jugador ni grupo: los que pelean son los cuerpos de red de los
	# humanos que le mandan sus fichas (ver abrir_pelea_de_fichas), y cuentan como el grupo.
	for q in pe.puntos_arena_fichas:
		puntos.append(q)
		quien.append("ficha")
	if puntos.is_empty():
		return nada
	var deseado: Vector2i = ArenaCalculo.tam_deseado(enemigos)
	# LA PELEA ES DONDE PEGAS (05/10, playtest: "pego a un enemigo que esta arriba y se me abre en la sala de abajo"): se
	# ancla en el PRIMER enemigo de la pelea, que es al que se ha pegado (o el que ha embestido). El punto medio de todos
	# solo si ese no esta en suelo: con enemigos a los dos lados de un muro, el punto medio caia en la otra sala (o en la
	# roca, y "el suelo mas cercano" podia ser el de la sala de al lado).
	var semilla: Vector2 = ArenaCalculo.semilla_de(puntos)
	if not enemy_nodes.is_empty() and is_instance_valid(enemy_nodes[0]) and enemy_nodes[0] is Node2D:
		var ancla: Vector2 = (enemy_nodes[0] as Node2D).global_position
		if piso.gen.es_suelo(ArenaCalculo.celda_de_px(ancla)):
			semilla = ancla
	# Y QUE QUEPAN TODOS LOS QUE EMPIEZAN (ver ArenaCalculo.forma_de_arena): los de la pelea y los tuyos de al lado.
	var dentro: Array = puntos.duplicate()
	for a in (PisoVivo.nodos_de(ref, &"aliado") if ref != null else get_tree().get_nodes_in_group("aliado")):
		if not pe.puntos_arena_fichas.is_empty() and is_instance_valid(a) and a.is_in_group("player"):
			continue   # el "jugador" de quien ejecuta (ver arriba): tambien esta en "aliado"
		if is_instance_valid(a) and a is Node2D and (a as Node2D).global_position.distance_to(semilla) <= ALIADOS_EN_ZONA:
			# EL DE OTRO JUGADOR (su avatar o sus compañeros, con 'peer_id'), SOLO SI SE LE VE desde donde empieza
			# la pelea (11/10): ahora estar dentro de la zona le mete en la pelea, y el de la sala de al lado,
			# tras el muro, no puede acabar dentro por estar a menos de 320 px.
			if a.has_meta("peer_id") and not ArenaCalculo.linea_por_suelo(piso.gen, semilla, (a as Node2D).global_position):
				continue
			dentro.append((a as Node2D).global_position)
			quien.append("aliado %s" % a.name)
	# La sala se RECORTA a lo pedido, en la arena de pruebas y en la mazmorra (08/10: la sala entera llegaba a 27x18). Y
	# en las dos se estira hasta los que empiezan la pelea: en la arena no se hacia (su sala de 44x30 se habria metido
	# entera), y con la zona de 11x9 los tuyos se quedaban fuera, sin poder ser empujados ni apartados.
	var forma: Dictionary = preload("res://scripts/world/arena_accesible.gd").forma(piso, semilla, deseado, dentro)   # (sin lo de detras de una verja)
	if con_log:
		_log_forma_arena(piso.gen, forma, dentro, quien)
	return forma


# EL LOG DE LA ZONA DE PELEA (07/10, playtest: a veces salen DOS cuadrados separados, uno en la sala de arriba sin
# pasillo entre medias). Una vez por pelea, en el godot.log: la traza de ArenaCalculo (de donde sale cada trozo,
# quien estaba FUERA y que se añadio por el), los trozos que han salido y el dibujo con quien esta donde.
# Buscar "[zona]" en el log; "TROZOS SEPARADOS" marca el caso malo.
func _log_forma_arena(gen: DungeonGenerator, forma: Dictionary, dentro: Array, quien: Array) -> void:
	var rect: Rect2i = forma["rect"]
	var mascara: PackedByteArray = forma["mascara"]
	var piezas: Array = ArenaCalculo.trozos(rect, mascara)
	print("[zona] ---- pelea en el piso %d: rect %s, %d celdas, %d trozo(s)%s" % [Game.current_floor, rect,
			ArenaCalculo.celdas_de(rect, mascara), piezas.size(), "  <<< TROZOS SEPARADOS" if piezas.size() > 1 else ""])
	# EL DETALLE (la traza, quien es cada punto y el dibujo, ~40 lineas) SOLO EN EL CASO MALO (optimizacion 1E, 19/10/2026):
	# escribirlo en cada pelea eran 8-11 ms de los ~40 que cuesta abrirla. Lo que se buscaba son los trozos separados.
	if piezas.size() <= 1:
		return
	for k in dentro.size():
		print("[zona] punto %d = %s" % [k, quien[k] if k < quien.size() else "?"])
	for l in ArenaCalculo.traza:
		print("[zona] ", l)
	for k in piezas.size():
		print("[zona] trozo %d: %d celdas en %s" % [k, int(piezas[k]["celdas"]), piezas[k]["rect"]])
	if not rect.has_area():
		return
	# Letras: E enemigo, J jugador, A aliado, F ficha (si dos caen en la misma celda, la primera: el jugador tambien
	# esta en el grupo "aliado" y no se le tapa la J).
	var marcas: Dictionary = {}
	for k in dentro.size():
		var q: String = String(quien[k]) if k < quien.size() else "?"
		var c: Vector2i = ArenaCalculo.celda_de_px(dentro[k] as Vector2)
		if not marcas.has(c):
			marcas[c] = q.substr(0, 1).to_upper()
	print("[zona] dibujo: # roca  . suelo  o zona  E enemigo  J jugador  A aliado")
	for fila in ArenaCalculo.dibujo(gen, rect, mascara, marcas):
		print("[zona] ", fila)


# LA MISMA FOTO EN EL LADO DEL JUGADOR (07/10): la zona la calcula la sala (su log es el
# sala_*.log) con las posiciones que ELLA tiene de cada uno. Aqui se escribe la zona que llega y donde estan de
# verdad, en ESTA maquina, el jugador y los enemigos de alrededor: si no casa con el dibujo de la sala, la zona se
# calculo con posiciones viejas.
func _log_zona_recibida(rect: Rect2i, mascara: PackedByteArray) -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var piezas: Array = ArenaCalculo.trozos(rect, mascara)
	print("[zona] ---- zona RECIBIDA en el piso %d: rect %s, %d celdas, %d trozo(s)%s" % [Game.current_floor, rect,
			ArenaCalculo.celdas_de(rect, mascara), piezas.size(), "  <<< TROZOS SEPARADOS" if piezas.size() > 1 else ""])
	# EL DETALLE SOLO EN EL CASO MALO (etapa 5, 28/10), como en _log_forma_arena: escribirlo en cada pelea eran 6-8 ms
	# de los ~35 que cuesta abrir el espejo, y lo que se buscaba son los trozos separados.
	if piezas.size() <= 1:
		return
	for k in piezas.size():
		print("[zona] trozo %d: %d celdas en %s" % [k, int(piezas[k]["celdas"]), piezas[k]["rect"]])
	var marcas: Dictionary = {}
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo is Node2D:
		var c: Vector2i = ArenaCalculo.celda_de_px((yo as Node2D).global_position)
		marcas[c] = "J"
		print("[zona] yo (aqui): %s -> celda %s" % [(yo as Node2D).global_position, c])
	var zona_px: Rect2 = ArenaCalculo.rect_px(rect.grow(3))
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e is Node2D and zona_px.has_point((e as Node2D).global_position):
			var c: Vector2i = ArenaCalculo.celda_de_px((e as Node2D).global_position)
			print("[zona] enemigo (aqui) %s: %s -> celda %s" % [e.name, (e as Node2D).global_position, c])
			if not marcas.has(c):
				marcas[c] = "E"
	if piso == null or piso.get("gen") == null:
		return
	print("[zona] dibujo: # roca  . suelo  o zona  E enemigo  J jugador")
	for fila in ArenaCalculo.dibujo(piso.gen, rect, mascara, marcas):
		print("[zona] ", fila)


# Hasta donde cuentan los tuyos como "los que empiezan la pelea" (ver _forma_de_arena): el grupo que va en fila detras.
const ALIADOS_EN_ZONA := 320.0
var _camara_guardada := {}


# ¿Hay una pelea TACTICA en curso en esta maquina? Mientras la hay, los cuerpos de la pelea los mueve
# el turno (combat_tactico) y nadie mas: en MULTI el arbol no se pausa, y sin preguntar esto el
# rastro del grupo seguia arrastrando a los compañeros detras del lider cada vez que este andaba.
func pelea_tactica_en_curso(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	return is_instance_valid(pe.arena_nodo)


# ============================================================
#  LAS PELEAS DE LOS DEMAS, VISTAS DESDE FUERA (multi, 11/10/2026, lo pidio el usuario)
#
#  1) AL IMPACTO: cuando a un compañero le pega un enemigo (o pega el), el que este cerca y a la vista se
#     queda QUIETO en ese mismo momento (impacto_ajeno). Cuando llega la zona de esa pelea: si le pilla
#     DENTRO, entra solo, con su grupo (Net.peleas.unirse_pelea.solicitar_unirse, el camino de unirse de siempre); si
#     no, se le suelta.
#  2) DESDE FUERA: la zona se pinta en su suelo (ArenaCombate.ajena) y la linea le FRENA. Al chocar se le
#     pregunta si entra: con Si entra por ahi; con No sigue frenado, y se le vuelve a preguntar si se
#     despega y vuelve a chocar.
#  Es una EXCEPCION a "a una pelea ajena se entra pulsando" (14/09), pedida por el: entrar sin querer
#  sigue sin pasar -- o te pilla dentro al empezar, o dices que si.
# ============================================================

# {anfitrion: {"rect": Rect2i, "mascara": PackedByteArray, "de": {emisor: true}, "nodo": ArenaCombate}}.
# 'anfitrion' es quien EJECUTA la pelea (a quien se le pide entrar) y 'de' los jugadores que la anuncian:
# se borra cuando ya no la anuncia ninguno. El nodo se monta cuando hay piso (puede llegar antes que el).
var _zonas_ajenas: Dictionary = {}
# El jugador cuyo IMPACTO me ha dejado quieto (0 = ninguno): su zona dira si entro o me suelto.
var _impacto_de: int = 0
var _pregunta_pelea: Node = null
# LAS PELEAS EN LAS QUE YO ESTABA Y YA HAN ACABADO (12/10, playtest 11/10: "aun habiendo iniciado yo la pelea me sale
# luego el ¿quieres entrar? al terminarla"). Mi compañero sigue anunciando esa zona hasta que pulsa Continuar, y aqui
# se volvia a pintar como AJENA: me frenaba y me preguntaba si entraba en la pelea de la que acababa de salir.
# {anfitrion: {"rect": Rect2i, "hasta": msec}}: sus anuncios rezagados (la misma zona, o una que la pise) no cuentan.
var _zonas_acabadas: Dictionary = {}
# A que pelea he entrado SOLO por pillarme dentro su zona (0 = ninguna). Lo mira prueba_zona_ajena (sin red no hay union).
var _entrada_por_zona: int = 0
const ZONA_ACABADA_MS := 30000


func avisar_impacto(pos: Vector2) -> void:
	if Net.activo:
		Net.jugadores.avisar_impacto(pos)


func impacto_ajeno(emisor: int, pos: Vector2) -> void:
	if Game._active_layer != null or Game.en_pelea.combate_activo() or Net.peleas.ocupado_en_pelea() or Game.en_pelea.entrando_en_pelea():
		return
	Medidor.empezar("pelea_compa", "impacto_ajeno")
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if yo == null or piso == null or piso.get("gen") == null:
		return
	# La misma vara que estira la zona hasta los que empiezan la pelea (ver _forma_de_arena).
	if yo.global_position.distance_to(pos) > ALIADOS_EN_ZONA \
			or not ArenaCalculo.linea_por_suelo(piso.gen, yo.global_position, pos):
		return
	Game.en_pelea.marcar_entrando_en_pelea()
	_impacto_de = emisor
	print("[zona ajena] el golpe de %d me deja quieto: espero su zona" % emisor)


func zona_ajena(emisor: int, anfitrion: int, rect: Rect2i, mascara: PackedByteArray) -> void:
	# 'anfitrion' es el ID DE LA PELEA desde la etapa 3 (todas las de la sala las ejecuta el mismo peer).
	if anfitrion == Net.peleas.mi_pelea() or not rect.has_area():
		return
	if _zona_ya_acabada(anfitrion, rect):
		return
	# Cada jugador esta en UNA pelea: si antes anunciaba otra, ya no.
	_quitar_de_zonas(emisor, anfitrion)
	var z: Dictionary = _zonas_ajenas.get(anfitrion, {})
	var nueva: bool = z.is_empty()
	if z.is_empty() or z["rect"] != rect or z["mascara"] != mascara:
		if not z.is_empty():
			_quitar_nodo_zona(z)
		z = {"rect": rect, "mascara": mascara, "de": z.get("de", {}), "nodo": null}
		_zonas_ajenas[anfitrion] = z
	(z["de"] as Dictionary)[emisor] = true
	_montar_zonas_ajenas()
	if _impacto_de != emisor:
		# ME PILLA DENTRO AUNQUE NO ME HAYA QUEDADO QUIETO (12/10, a mi hermano "a veces no le entraba directo, le
		# proponia entrar"): el aviso del impacto no siempre llega (lejos, sin linea de vista, o tarde por la red), y
		# entonces una zona que le caia ENCIMA solo se apuntaba y luego le frenaba y le preguntaba. La regla es "o te
		# pilla dentro al empezar, o dices que si": si la zona es NUEVA y estoy dentro, entro con mi grupo.
		if nueva and Game._active_layer == null and not Game.en_pelea.combate_activo() and not Game.en_pelea.entrando_en_pelea() \
				and not Net.peleas.ocupado_en_pelea():
			var yo2: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			if yo2 != null and ArenaCalculo.en_forma(rect, mascara, ArenaCalculo.celda_de_px(yo2.global_position)):
				print("[zona ajena] la pelea de %d empieza conmigo dentro: entro con mi grupo" % anfitrion)
				_entrada_por_zona = anfitrion
				Net.peleas.unirse_pelea.solicitar_unirse(anfitrion)
		return
	_impacto_de = 0
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if yo != null and Game.en_pelea.entrando_en_pelea() \
			and ArenaCalculo.en_forma(rect, mascara, ArenaCalculo.celda_de_px(yo.global_position)):
		print("[zona ajena] me pilla dentro de la pelea de %d: entro con mi grupo" % anfitrion)
		Net.peleas.unirse_pelea.solicitar_unirse(anfitrion)
	elif Game._active_layer == null:
		Game.en_pelea.soltar_entrando_en_pelea()


func _zona_ya_acabada(anfitrion: int, rect: Rect2i) -> bool:
	var a: Dictionary = _zonas_acabadas.get(anfitrion, {})
	if a.is_empty():
		return false
	if Time.get_ticks_msec() >= int(a["hasta"]) or not (a["rect"] as Rect2i).intersects(rect):
		_zonas_acabadas.erase(anfitrion)   # ya es otra pelea de ese anfitrion
		return false
	return true


# Se cierra MI pantalla de pelea. Si la pelea ha ACABADO (no me he ido huyendo de una que sigue), su zona deja de
# ser algo a lo que entrar: fuera la que me anunciaba el compañero y sus anuncios rezagados (ver _zonas_acabadas).
func _olvidar_zona_de_mi_pelea(acabada: bool) -> void:
	if not acabada or Game._mi_zona.is_empty():
		return
	var a: int = int(Game._mi_zona.get("anfitrion", 0))
	if a == 0:
		return
	_zonas_acabadas[a] = {"rect": Game._mi_zona["rect"], "hasta": Time.get_ticks_msec() + ZONA_ACABADA_MS}
	if _zonas_ajenas.has(a):
		_quitar_nodo_zona(_zonas_ajenas[a])
		_zonas_ajenas.erase(a)


# ¿La pelea que tengo en pantalla ha acabado? (false si no hay, o si sigue: me estoy yendo huyendo)
# ¿Ese personaje mio ha salido huyendo de la pelea en pantalla? (el espejo lo sabe por las instantaneas de la sala)
func _huyo_en_pantalla(pj: PersonajeData) -> bool:
	if pj == null or Game._active_layer == null or Game._active_layer.get_child_count() == 0:
		return false
	if bool(Game._active_layer.get_child(0).get("_acabo_huyendo")):
		return true   # la pelea acabo porque os fuisteis: el ultimo en irse erais vosotros
	var huidos = Game._active_layer.get_child(0).get("_huidos")
	if not huidos is Dictionary:
		return false
	for c in huidos:
		if Game.grupo.pj_mio_de(c) == pj:
			return true
	return false


func _pelea_en_pantalla_acabada() -> bool:
	if Game._active_layer == null or Game._active_layer.get_child_count() == 0:
		return false
	var c: Node = Game._active_layer.get_child(0)
	return c.has_method("acabada") and bool(c.acabada())


func zona_ajena_cerrada(emisor: int) -> void:
	_quitar_de_zonas(emisor, 0)
	if _impacto_de == emisor:
		_impacto_de = 0
		if Game._active_layer == null:
			Game.en_pelea.soltar_entrando_en_pelea()


func _quitar_de_zonas(emisor: int, salvo: int) -> void:
	for a in _zonas_ajenas.keys():
		if a == salvo:
			continue
		var z: Dictionary = _zonas_ajenas[a]
		(z["de"] as Dictionary).erase(emisor)
		if (z["de"] as Dictionary).is_empty():
			_quitar_nodo_zona(z)
			_zonas_ajenas.erase(a)


func _quitar_nodo_zona(z: Dictionary) -> void:
	var n = z.get("nodo")   # SIN tipar: puede estar ya liberado (cambio de piso)
	if n != null and is_instance_valid(n):
		n.queue_free()
	z["nodo"] = null


# Al viajar: las zonas eran del piso de antes. Las del piso nuevo me las vuelven a anunciar al llegar
# (ver reanunciar_mi_zona, desde Net._cambiar_lugar).
func olvidar_zonas_ajenas() -> void:
	for a in _zonas_ajenas:
		_quitar_nodo_zona(_zonas_ajenas[a])
	_zonas_ajenas.clear()
	_zonas_acabadas.clear()
	_impacto_de = 0


# Cuelga del piso las zonas que aun no tengan nodo, y las esconde mientras peleo yo (ya tengo la mia).
func _montar_zonas_ajenas() -> void:
	if _zonas_ajenas.is_empty():
		return
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var mia: bool = pelea_tactica_en_curso()
	for a in _zonas_ajenas:
		var z: Dictionary = _zonas_ajenas[a]
		var n = z.get("nodo")
		if n == null or not is_instance_valid(n):
			if piso == null:
				continue
			var arena: ArenaCombate = ArenaCombate.montar(piso, z["rect"], z["mascara"])
			if arena == null:
				continue
			arena.ajena = true
			arena.jugador_pregunta.connect(_preguntar_entrar.bind(int(a)))
			z["nodo"] = arena
			n = arena
		n.visible = not mia


# EL FRENO DE LA LINEA, cada paso del jugador (player._physics_process, despues de moverse): si el paso
# le ha metido en la zona de una pelea ajena, vuelve atras (o resbala a lo largo); y si toca el borde,
# la zona emite la pregunta.
func frenar_en_zonas_ajenas(cuerpo: Node2D, antes: Vector2) -> void:
	if _zonas_ajenas.is_empty() or cuerpo == null or Game._active_layer != null:
		return
	_montar_zonas_ajenas()
	for a in _zonas_ajenas:
		var n = _zonas_ajenas[a].get("nodo")
		if n == null or not is_instance_valid(n):
			continue
		cuerpo.global_position = (n as ArenaCombate).frenar(antes, cuerpo.global_position)
		(n as ArenaCombate).vigilar([cuerpo])


func hay_zona_ajena(anfitrion: int) -> bool:
	return _zonas_ajenas.has(anfitrion)


func _preguntar_entrar(_cuerpo: Node2D, anfitrion: int) -> void:
	if (_pregunta_pelea != null and is_instance_valid(_pregunta_pelea)) or Game._active_layer != null or Game.modales.hay_modal():
		return
	var quien: String = "un compañero"
	for e in (_zonas_ajenas.get(anfitrion, {}).get("de", {}) as Dictionary):
		quien = str(Net._peers.get(e, {}).get("nombre", quien))
		break
	_pregunta_pelea = preload("res://scripts/ui/pregunta_pelea.gd").new()
	_pregunta_pelea.preparar(quien, anfitrion)
	get_tree().root.add_child(_pregunta_pelea)


# Dijo que SI: quieto mientras le contestan y por el camino de unirse de siempre. Entra por donde esta (al
# borde): la pelea mete andando hasta dentro a los que empiezan fuera (combat_tactico._entrar_andando).
func entrar_en_pelea_ajena(anfitrion: int) -> void:
	if not _zonas_ajenas.has(anfitrion):
		return
	Game.en_pelea.marcar_entrando_en_pelea()
	Net.peleas.unirse_pelea.solicitar_unirse(anfitrion)


# MI zona, a los de mi piso. 'anfitrion' = quien ejecuta mi pelea (la sala, cuyo
# espejo veo): es a quien le pediran entrar.
func anunciar_mi_zona(anfitrion: int, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if not Net.activo or not pelea_tactica_en_curso(pe) or pe.capa == null or pe.capa.get_child_count() == 0:
		return
	var combat: Node = pe.capa.get_child(0)
	var rect: Rect2i = combat.get("arena_celdas")
	if not rect.has_area():
		return
	pe.zona = {"anfitrion": anfitrion, "rect": rect, "mascara": combat.get("arena_mascara")}
	Net.jugadores.anunciar_zona(anfitrion, rect, pe.zona["mascara"])


func reanunciar_mi_zona(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if not pe.zona.is_empty() and pelea_tactica_en_curso(pe):
		Net.jugadores.anunciar_zona(int(pe.zona["anfitrion"]), pe.zona["rect"], pe.zona["mascara"])


# QUE CUERPO DEL MAPA LLEVA A ESTE PERSONAJE MIO: 0 = el lider (el jugador), k = el compañero k-1 en
# el orden de companeros(), que es el orden en que viajan las posiciones del sequito por la red.
# -1 = no va en el grupo. Es la "direccion" con la que los demas encuentran su cuerpo (ver
# cuerpo_de_red): los PersonajeData no viajan, y el doble de otra maquina es otro objeto.
func indice_de_cuerpo(pj: PersonajeData) -> int:
	if pj == null:
		return -1
	if pj == Game.grupo.lider():
		return 0
	var i: int = Game.grupo.companeros().find(pj)
	return i + 1 if i >= 0 else -1


# EL CUERPO del personaje 'k' del jugador 'peer', en ESTA maquina. Si el peer soy yo (o 0), es mi
# cuerpo de verdad; si es otro, su avatar o el cuerpo de su compañero que me pinta la red. null si
# aqui no existe (esta en otro piso, o todavia no ha llegado su primer paquete).
func cuerpo_de_red(peer: int, k: int) -> Node2D:
	if k < 0:
		return null
	var yo_id: int = Net.multiplayer.get_unique_id() \
		if Net.activo and Net.multiplayer.multiplayer_peer != null else 0
	if peer == 0 or peer == yo_id:
		if k == 0:
			return get_tree().get_first_node_in_group("player") as Node2D
		var comps: Array[PersonajeData] = Game.grupo.companeros()
		return Game.estados_mapa.cuerpo_de(comps[k - 1]) if k - 1 < comps.size() else null
	var n = Net._avatares.get(peer) if k == 0 else null   # SIN tipar: puede estar liberado
	if k > 0:
		var lista: Array = Net._avatares_comp.get(peer, [])
		n = lista[k - 1] if k - 1 < lista.size() else null
	return n as Node2D if n != null and is_instance_valid(n) else null
# EL AIRE alrededor de la arena al encuadrarla, en pixeles de MUNDO. UNA CELDA, y no mas.
#
# ERA 160 -- cinco celdas por lado -- y ES LO QUE DEJABA EL TABLERO PEQUEÑO EN MEDIO DE LA PANTALLA.
# Medido en la pelea tipica, de ocho combatientes: la arena pide 17x15 celdas = 544x480 px, y con
# 160 de aire el zoom sale 0.967, o sea que ocupa el 77% x 75% del hueco libre. Con 32 sube a 1.19 y
# ocupa el 94% x 92%, que es llenarlo.
#
# El aire va en pixeles de mundo y la arena tambien, asi que cuanto MAS PEQUEÑA es la pelea mas le
# pesa: en una arena minima, 160 de aire era mas ancho que media arena.
const AIRE_ARENA := 32.0
# Hasta donde se puede acercar y alejar el encuadre. El MINIMO es para que los sprites no acaben
# siendo hormigas en una pelea multitudinaria. El MAXIMO solo lo tocan las arenas pequeñas: estaba
# en 1.8 y ahi frenaba de verdad (una arena minima pide 2.67), pero en una pelea normal el zoom no
# llega ni a 1.2 -- subirlo NO era lo que hacia falta para llenar el hueco. Eso era el aire.
const ZOOM_ARENA_MIN := 0.75
const ZOOM_ARENA_MAX := 3.0


# LA CAMARA EN LA PELEA (24/09/2026, lo pidio el jefe): SIGUE A TU PERSONAJE con el zoom de siempre, como
# explorando. La fija que encuadraba la arena entera se veia "muy lejos". Se queda detras de este
# interruptor por si se quiere volver a ella.
const CAMARA_FIJA_EN_PELEA := false

# Cuelga la arena del piso y coloca la camara (ver CAMARA_FIJA_EN_PELEA).
func _montar_arena_tactica(rect_celdas: Rect2i, mascara: PackedByteArray = PackedByteArray(), pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	var piso: Node = pe.suelo()
	if piso == null:
		return
	pe.arena_nodo = ArenaCombate.montar(piso, rect_celdas, mascara)
	if pe.arena_nodo != null:
		# La arena tiene que seguir viva y pintando con el arbol en pausa, igual que la pantalla.
		pe.arena_nodo.process_mode = Node.PROCESS_MODE_ALWAYS
	if Net.soy_sala:
		return   # en la sala no hay mesa que despejar, ni zonas ajenas, ni camara
	_montar_zonas_ajenas()   # las de los demas se esconden mientras peleo

	# Y SE DESPEJA LA MESA: mientras peleas en el mapa, lo unico que se mira es el tablero.
	_despejar_para_tactico(true)

	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo == null:
		return
	var cam: Camera2D = yo.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	# NO se reparenta la camara: con el suavizado a 8.0 puesto, cambiarla de padre a media pelea da
	# un latigazo. Se la hace TOP LEVEL, que la suelta de la transformada del jugador sin sacarla de
	# su sitio en el arbol: asi se queda clavada sobre la arena aunque el jugador ANDE en su turno
	# (con el offset de antes, la camara se iba detras de el). Se deshace al acabar.
	_camara_guardada = {
		"cam": cam, "pos": cam.position, "zoom": cam.zoom,
		"suave": cam.position_smoothing_enabled, "top": cam.top_level, "offset": cam.offset,
		"proc": cam.process_mode,
	}
	if not CAMARA_FIJA_EN_PELEA:
		# Te sigue, pero con TU PERSONAJE en el centro del hueco libre y no de la pantalla: sin esto
		# quedabas debajo de la barra de acciones y del registro. El desvio va en pixeles de pantalla
		# y se divide por el zoom porque el offset de la camara es de mundo.
		var util_s: Rect2 = _rect_util_tactico()
		var v_s: Vector2 = get_viewport().get_visible_rect().size
		cam.offset = (v_s * 0.5 - util_s.get_center()) / maxf(cam.zoom.x, 0.01)
		# SUELTA del jugador (top_level): no sigue a tu personaje sino AL QUE TIENE EL TURNO, que puede ser
		# un compañero o un enemigo (ver camara_tactica_sigue). Empieza donde estaba.
		var donde: Vector2 = cam.global_position
		cam.top_level = true
		cam.global_position = donde
		# La pelea PAUSA el arbol, y una camara pausada no sigue a nadie (su suavizado corre en su proceso).
		cam.process_mode = Node.PROCESS_MODE_ALWAYS
		return
	var r: Rect2 = ArenaCalculo.rect_px(rect_celdas)
	# EL HUECO LIBRE, no la pantalla entera. La pantalla mide 1280, pero de esos el HUD se queda casi
	# 600 fijos: la barra de acciones y el registro por la derecha, la linea de turnos por la
	# izquierda, la fila del grupo por arriba. Encuadrando contra la pantalla, la arena salia centrada
	# DEBAJO de los paneles -- medio tablero tapado y una banda muerta abajo.
	var util: Rect2 = _rect_util_tactico()
	# El zoom que hace que quepa la arena entera EN ESE HUECO, con un poco de aire y sin pasarse de
	# lejos: los sprites no pueden acabar siendo hormigas.
	var z: float = minf(util.size.x / (r.size.x + AIRE_ARENA), util.size.y / (r.size.y + AIRE_ARENA))
	z = clampf(z, ZOOM_ARENA_MIN, ZOOM_ARENA_MAX)
	cam.zoom = Vector2.ONE * z
	# Y el centro, al centro DEL HUECO. El desvio se mide en pixeles de pantalla y se divide por el
	# zoom porque la camara se coloca en pixeles de MUNDO: con el zoom a 1.5, moverla 300 px de
	# pantalla son 200 de mundo.
	var v: Vector2 = get_viewport().get_visible_rect().size
	var desvio: Vector2 = (v * 0.5 - util.get_center()) / z
	cam.top_level = true
	cam.global_position = r.get_center() + desvio
	cam.position_smoothing_enabled = false
	cam.reset_smoothing()


# LA CAMARA VA CON EL QUE TIENE EL TURNO (24/09, lo pidio el jefe: "tenia que estar sobre este y seguirle
# a el"). Lo llama CombatTactico cada fotograma con el cuerpo que anda; el suavizado de la camara hace el
# viaje de uno a otro al cambiar de turno.
# ¿La camara ya enseña 'p' (casi en el centro del hueco libre)? La pelea espera a que llegue antes de un golpe (ver
# CombatTactico._tras_camara). Sin camara o con la camara fija, si.
# LA CAMARA GUARDADA, o null si ya no existe (28/10): 'as Camera2D' sobre una camara liberada (cambio de escena a mitad
# de pelea) no da null, lanza "Trying to cast a freed object" en cada fotograma (camara_tactica_sigue va en el tick).
func _cam_guardada() -> Camera2D:
	var cam = _camara_guardada.get("cam")
	return cam as Camera2D if is_instance_valid(cam) else null


func camara_tactica_cerca(p: Vector2, umbral: float = 40.0) -> bool:
	if CAMARA_FIJA_EN_PELEA:
		return true
	var cam: Camera2D = _cam_guardada()
	if not is_instance_valid(cam) or not cam.top_level:
		return true
	return cam.get_screen_center_position().distance_to(p + cam.offset) <= umbral


func camara_tactica_sigue(p: Vector2) -> void:
	if CAMARA_FIJA_EN_PELEA:
		return
	var cam: Camera2D = _cam_guardada()
	if is_instance_valid(cam) and cam.top_level:
		cam.global_position = p


# QUITA DE EN MEDIO LO QUE NO PINTA NADA EN UNA PELEA, y lo devuelve al acabar.
#
# En el combate de siempre esto no hacia falta: la pantalla es opaca y los tapa todos. En el mapa no
# hay pantalla que tape, asi que la botonera del HUD, las ayudas de tecla y los tres paneles de dev
# se quedaban encima del tablero -- y ninguno de ellos se puede ni tocar mientras peleas, porque el
# combate esta en la capa 100 y se come los clics.
#
# LAS BARRAS DEL GRUPO NO SE VAN: cuelgan del JUGADOR y no del HUD (ver player.barras_fila._barras_layer), que
# es justo lo que permite apagar el HUD entero de un golpe sin llevarselas por delante. Ahi es donde
# se leen las vidas de los tuyos mientras peleas.
#
# Se apunta QUE estaba visible, y no se enciende todo al volver: un panel de dev que tenias cerrado
# tiene que seguir cerrado al acabar la pelea.
var _despejado: Array = []

func _despejar_para_tactico(despejar: bool) -> void:
	if despejar:
		# Por si una pelea anterior no llego a devolverlos (cambio de escena a media pelea): primero
		# se devuelve lo que quedara apuntado, y asi la lista nunca guarda dos peleas a la vez.
		_despejar_para_tactico(false)
		var nodos: Array = get_tree().get_nodes_in_group("hud") \
			+ get_tree().get_nodes_in_group("panel_dev")
		for n in nodos:
			if n is CanvasLayer and (n as CanvasLayer).visible:
				_despejado.append(n)
				(n as CanvasLayer).visible = false
		_refila_barras()
		return
	for n in _despejado:
		if is_instance_valid(n) and n is CanvasLayer:
			(n as CanvasLayer).visible = true
	_despejado.clear()
	_refila_barras()


# La fila de barras deja sitio a la columna del registro mientras dura la pelea tactica (player.escala_fila).
func _refila_barras() -> void:
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo != null and (yo.get("barras_fila") != null):
		yo.barras_fila._ajustar_escala_fila()


# EL HUECO QUE LE QUEDA A LA PELEA: la pantalla menos lo que tapa el HUD. En pixeles de PANTALLA.
#
# Los numeros no se escriben aqui: se leen de quien los pone, que es el montaje del combate
# (combat_montaje) y la fila del grupo (player). Copiarlos seria firmar que el dia que alguien
# ensanche la barra de acciones, la camara siga encuadrando contra el ancho viejo.
func _rect_util_tactico() -> Rect2:
	var v: Vector2 = get_viewport().get_visible_rect().size
	# Derecha: el registro y la barra de acciones comparten columna (ver combat_montaje._montar_log y
	# _crear_acciones). Izquierda: la linea de turnos.
	var der: float = _combat_montaje_script.ANCHO_COL_DER \
		+ _combat_script.MARGEN_UI * 2.0 + Tactil.borde.x
	var izq: float = _combat_montaje_script.ANCHO_TIMELINE \
		+ _combat_script.MARGEN_UI + Tactil.borde.x
	# Arriba: la fila del grupo, que se ENCOGE sola cuando no cabe, asi que su alto hay que
	# preguntarlo, no suponerlo (ver player.escala_fila).
	var arriba: float = Tactil.borde.y
	# Se lee igual que lo lee hud.recolocar() para bajar la caja de teclas: alto por escala.
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo != null and yo.has_method("escala_fila"):
		arriba += float(yo.ALTO_BLOQUE) * float(yo.escala_fila()) + _combat_script.MARGEN_UI
	# Abajo no se descuenta nada: ahi ya no hay HUD.
	return Rect2(izq, arriba, maxf(v.x - izq - der, 100.0), maxf(v.y - arriba - Tactil.borde.y, 100.0))


# Deshace lo anterior. Se llama SIEMPRE que se cierra una pelea, sea como sea que acabe: si la
# camara se quedara con el encuadre de la arena, seguirias jugando la mazmorra desde lejos.
func _desmontar_arena_tactica(acabada: bool = false, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if is_instance_valid(pe.arena_nodo):
		pe.arena_nodo.queue_free()
	pe.arena_nodo = null
	if Net.soy_sala:
		pe.zona = {}
		return
	_olvidar_zona_de_mi_pelea(acabada)
	pe.zona = {}
	_montar_zonas_ajenas()   # y vuelven a verse (si me he ido de una que sigue, la veo desde fuera)
	_despejar_para_tactico(false)
	var cam: Camera2D = _cam_guardada()
	if is_instance_valid(cam):
		# Primero vuelve a colgar del jugador, y DESPUES se le devuelve su sitio: la posicion guardada
		# es relativa a el, y con top_level puesto se leeria como coordenada de mundo.
		cam.top_level = bool(_camara_guardada.get("top", false))
		cam.position = _camara_guardada.get("pos", Vector2.ZERO)
		cam.zoom = _camara_guardada.get("zoom", Vector2.ONE)
		cam.offset = _camara_guardada.get("offset", Vector2.ZERO)
		cam.process_mode = int(_camara_guardada.get("proc", Node.PROCESS_MODE_INHERIT))
		cam.position_smoothing_enabled = bool(_camara_guardada.get("suave", true))
		cam.reset_smoothing()
	_camara_guardada = {}
