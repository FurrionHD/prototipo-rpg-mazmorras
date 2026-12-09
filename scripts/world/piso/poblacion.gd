# ============================================================
# POBLACION: zona mas cercana, elegir enemigo, hay sitio, aforo y reciclar el lejano
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# La zona cuyo centro cae mas cerca de 'pos' (null si no hay zonas). Solo para restaurar bichos de
# una foto que no trae zona; el resto del codigo usa el indice, que es exacto.
func _zona_mas_cercana(pos: Vector2):
	if _piso._zonas == null:
		return null
	var mejor = null
	var mejor_d: float = INF
	for hijo in _piso._zonas.get_children():
		# Contra su HOGAR, no contra global_position: las zonas son nodos sin posicion (todas en 0,0),
		# asi que medir el nodo devolvia siempre la PRIMERA zona.
		var d: float = (hijo.hogar as Vector2).distance_squared_to(pos)
		if d < mejor_d:
			mejor_d = d
			mejor = hijo
	return mejor


func _zona(idx: int):
	if _piso._zonas == null or idx < 0:
		return null
	for hijo in _piso._zonas.get_children():
		var z = hijo
		if z.zona_idx == idx:
			return z
	return null


# ------------------------------------------------------------
#  SPAWNER DEL PISO (lo llaman las zonas)
# ------------------------------------------------------------

# Que bicho toca parir, segun la tabla del piso y la profundidad.
func elegir_enemigo() -> EnemyData:
	if _piso.spawn_table == null:
		return null
	return _piso.spawn_table.elegir(_piso._numero())


# ¿Cabe un bicho mas en el piso? Si estamos al tope, se intenta hacer sitio reciclando al
# vivo mas LEJANO. Sin esto, "toda la mazmorra pare siempre" acaba con el piso lleno de
# bichos dormidos en la otra punta y la sala donde estas TU esteril.
# Al POBLAR el piso al entrar se llama con reciclar=false: si no, las ultimas zonas en
# poblarse se pondrian a borrar los bichos de las primeras para hacerse sitio.
func hay_sitio(reciclar: bool = true, forzar: bool = false) -> bool:
	# MULTIJUGADOR (hito 5.2): este es el embudo por el que pasan la poblacion inicial, el goteo y
	# los brotes (SpawnZone._nacer pregunta aqui antes de crear nada). Solo crea bichos el DUEÑO
	# del piso; el que solo lo espeja no crea ninguno en local (los ve por Net).
	if not Net.pisos.simulo_el_piso_de(_piso):
		return false
	if _vivos_en_el_piso() < _piso.escala_piso.max_vivos():
		return true
	return reciclar and _reciclar_lejano(forzar)


func _vivos_en_el_piso() -> int:
	var n: int = 0
	for e in PisoVivo.nodos_de(_piso, "enemy"):
		if not e.has_meta(&"ruina"):   # (09/12) los de las ruinas son dotacion aparte (piso/ruinas_bichos.gd)
			n += 1
	return n


# Cuantos bichos VIVOS estan asignados AHORA a una zona (por su zona_idx), contando tanto los
# que pario ella como los que se le han MUDADO (manadas). Es la ocupacion REAL de la sala: la
# lista _vivos de la SpawnZone solo ve lo que ella misma pario, no los migrantes, asi que una
# sala podia rebosar de bichos mudados sin que su aforo se enterara. Esta es la cuenta buena.
func enemigos_en_zona(idx: int) -> int:
	var n: int = 0
	for e in PisoVivo.nodos_de(_piso, "enemy"):
		if is_instance_valid(e) and int(e.zona_idx) == idx:
			n += 1
	return n


# El aforo (max_vivos) de la SpawnZone de esa zona, o 0 si no hay zona con ese idx (pasillo sin
# paredes, sala del boss...). Lo usa la manada para no mudarse a una sala ya llena.
func aforo_de_zona(idx: int) -> int:
	if _piso._zonas == null:
		return 0
	for hijo in _piso._zonas.get_children():
		if hijo.zona_idx == idx:
			return int(hijo.max_vivos)
	return 0


# Despawnea al enemigo vivo mas lejano al jugador. Normal: SOLO si esta lejisimos (mas de
# dist_reciclar), para no borrar algo que puedas estar viendo. FORZAR (brote masivo): borra al mas
# lejano SEA CUAL SEA su distancia, para hacer aforo si o si -> un brote entra siempre completo, y
# lo que se cae es lo que tienes mas lejos (lo menos molesto). Los CADAVERES no se tocan jamas:
# llevan tu loot dentro y morir() ya los saca del grupo "enemy", asi que ni aparecen por aqui.
#
# LEJOS DE TODOS, no solo de mi jugador: el piso lo simulo para todos los que estan en el, asi que
# medir solo desde mi cuerpo podia borrarle al compañero el bicho que tenia delante. Y la sala ni
# siquiera tiene jugador.
func _reciclar_lejano(forzar: bool = false) -> bool:
	var refs: Array[Vector2] = _piso.lejanos._posiciones_de_jugadores()
	if refs.is_empty():
		return false

	var lejano: Node = null
	# Forzando, el liston de distancia se cae: vale cualquiera (arranca en -1 para aceptar hasta el
	# de distancia 0). Sin forzar, solo los que esten mas lejos que dist_reciclar.
	var best: float = -1.0 if forzar else _piso.dist_reciclar
	for e in PisoVivo.nodos_de(_piso, "enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		# Ya marcado para borrar en este mismo frame (varios _nacer seguidos de un brote): no lo
		# vuelvas a elegir o "reciclarias" al mismo una y otra vez sin liberar huecos nuevos.
		if e.is_queued_for_deletion():
			continue
		# El BOSS no se recicla NUNCA: guarda su sala hasta que lo maten. Sin esto, alejarse lo
		# suficiente lo borraria y el piso se quedaria cerrado para siempre.
		if e.get("es_boss"):
			continue
		# Los ESPEJOS tampoco: no son mios. Borrarlos aqui haria desaparecer de mi pantalla un bicho
		# que sigue vivisimo en la maquina que simula el piso.
		if e.has_meta("es_espejo"):
			continue
		if e.has_meta(&"ruina"):   # (09/12) los de las ruinas tampoco: se van al cerrarse
			continue
		var pos_e: Vector2 = (e as Node2D).global_position
		var d: float = INF
		for r in refs:
			d = minf(d, r.distance_to(pos_e))
		if d > best:
			best = d
			lejano = e
	if lejano == null:
		return false
	lejano.queue_free()
	return true
