# ============================================================
# LLEGA LA PELEA, IMPACTOS, REFUERZOS Y RESERVAS: abrirla al llegar, avisar impactos, refuerzos, devolver bichos, reasignar y resultados
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted


var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


var _fichas_emboscada: bool = false   # si la ultima pelea que pedi fue una emboscada (la miran las pruebas)

func _llega_pelea(ids: Array, emboscada: bool, anfitrion: int, ejecutor: int) -> void:
	if ids.is_empty():
		# Ese bicho ya lo pelea alguien: en vez de rebotar, ME UNO A SU PELEA. Es lo que espera el
		# jugador al ver a su compañero peleando e ir a ayudarle. ('anfitrion' es el id de esa pelea.)
		if anfitrion != 0:
			_np.unirse_pelea.solicitar_unirse(anfitrion)
		else:
			# NO HAY PELEA QUE DAR (etapa 3, paso 5): el golpe se queda en golpe, SIN aviso. La peticion sale al
			# pulsar, asi que esto llega con el espadazo aun en el aire; antes salia "Ese enemigo ya esta peleando
			# con otro" despues de pegar, que es justo lo que no se quiere.
			print("[pelea] no hay pelea que dar con ese enemigo: el golpe se queda en golpe")
			Game.en_pelea.soltar_entrando_en_pelea()
		return
	# ESTOY ESPEJANDO una pelea: estos bichos me han alcanzado a MI, pero la pelea la ejecuta la sala y los
	# combatientes son suyos. Se los paso para que los meta en ella. Asi un enemigo puede entrar por CUALQUIERA de
	# los que estan dentro, no solo por quien la abrio.
	if _np.espejando():
		if _np._pelea_anfitrion != 0:
			_np._refuerzos_para_mi_pelea.rpc_id(_np._pelea_anfitrion, ids)
		return
	# ME LA EJECUTA LA SALA: le mando mis fichas y espero su espejo. Si ahora no puedo pelear (un minijuego delante,
	# o esperando lo de la pelea anterior), los bichos vuelven a su dueño como siempre.
	if ejecutor != 0:
		# OTRA VEZ (la primera no pudo): el conjuro que viajaba con las fichas de antes vuelve a su nota para salir
		# otra vez con estas.
		if _np._fichas_mandadas_a != 0:
			Game.conjuros.devolver_casteo_en_vuelo()
		if Game._active_layer != null or _np.ocupado_en_pelea():
			_devolver_bichos(ids)
			return
		# QUIETO YA (playtest 08/10): hasta que la sala conteste pasan varios saltos de red, y te daba tiempo a
		# irte andando; luego la pelea te pillaba fuera de la zona. Se suelta solo al abrirse la pantalla.
		Game.en_pelea.marcar_entrando_en_pelea()
		_avisar_impacto_de(ids)   # y el compañero que este cerca, tambien (ver Game.arena_mapa.impacto_ajeno)
		_np._fichas_mandadas_a = ejecutor
		_fichas_emboscada = emboscada
		_np._abre_mi_pelea.rpc_id(ejecutor, ids, emboscada, Net.zip(Net.partida.fichas_a_red(_np._fichas_de_mi_grupo())), Game.velocidad_combate, _np._espera_golpe())
		return
	# NINGUNA PELEA EN EL PC DE UN JUGADOR (etapa 3, paso 4): todas las ejecuta la sala, y aqui solo hay espejos.
	# Lo que llegue sin a quien mandarle las fichas vuelve al piso (y el conjuro que viajaba, a su nota).
	if _np._fichas_mandadas_a != 0:
		_np._fichas_mandadas_a = 0
		_np._mis_en_pelea.clear()
		Game.conjuros.devolver_casteo_en_vuelo()
	Game.en_pelea.soltar_entrando_en_pelea()
	_devolver_bichos(ids)


# EL IMPACTO, a los de mi piso (11/10): donde esta el primer bicho de la pelea, o yo si no lo tengo aqui.
func _avisar_impacto_de(ids: Array) -> void:
	var pos := Vector2.INF
	for i in ids:
		var n = _nodo_de_id(int(i))
		if n == null or not is_instance_valid(n):
			n = Net.enemigos._enem_nodos.get(int(i))
		if n != null and is_instance_valid(n) and n is Node2D:
			pos = (n as Node2D).global_position
			break
	if pos == Vector2.INF:
		var yo: Node2D = _np.get_tree().get_first_node_in_group("player") as Node2D
		if yo == null:
			return
		pos = yo.global_position
	Game.arena_mapa.avisar_impacto(pos)


# El nodo que YO tengo para un net_id: el de verdad si simulo el piso, mi espejo si no.
func _nodo_de_id(id: int):
	if _np._soy_servidor():
		var e: Dictionary = Net.enemigos._enemigos.get(id, {})
		return e.get("nodo") if not e.is_empty() else null
	return Net.enemigos._enem_nodos.get(id)


# Devolver bichos reservados que al final no entran en ninguna pelea (si no, se quedan congelados
# para siempre: el bug de las estatuas por red).
func _devolver_bichos(ids: Array) -> void:
	for i in ids:
		var n = _nodo_de_id(int(i))
		if n == null or not is_instance_valid(n):
			continue
		if n.has_method("salir_de_pelea"):
			n.salir_de_pelea()   # el espejo ya avisa al dueño por resultado_bicho
		else:
			_np._enem_ocupados.erase(int(i))
			if not n.esta_muerto():
				n.reanudar_tras_combate(-1.0)


func _encaminar_reasignacion(ids: Array, lugar: String, para: int) -> void:
	if PisoVivo.dueno_de(lugar):
		_aplicar_reasignacion(ids, para)


func _aplicar_reasignacion(ids: Array, para: int) -> void:
	for i in ids:
		if _np._enem_ocupados.has(int(i)):
			_np._enem_ocupados[int(i)] = para


func _encaminar_resultado(id: int, ha_muerto: bool, hp: float, lugar: String) -> void:
	if PisoVivo.dueno_de(lugar):
		_aplicar_resultado(id, ha_muerto, hp)


# SOLO el dueño: lo que paso en la pelea de otro se aplica sobre el bicho DE VERDAD. morir() ya se
# encarga de difundir el cadaver a todos (y de abrir las salidas si era el jefe).
func _aplicar_resultado(id: int, ha_muerto: bool, hp: float) -> void:
	_np._enem_ocupados.erase(id)
	var e: Dictionary = Net.enemigos._enemigos.get(id, {})
	var nodo = e.get("nodo") if not e.is_empty() else null
	if nodo == null or not is_instance_valid(nodo):
		return
	if ha_muerto:
		nodo.morir()
	elif not (nodo.has_method("esta_muerto") and nodo.esta_muerto()):
		nodo.reanudar_tras_combate(hp)   # (09/10) a un cadaver devuelto no se le reanuda


# --- PELEAS COMPARTIDAS: unirse a la pelea de otro (hito 5.4-C) -------------------------------
#
# Quien abre una pelea la EJECUTA. Los demas se unen: reciben el roster, abren la pantalla en
# ESPEJO y a partir de ahi les llegan instantaneas. Cuando le toca el turno a un personaje SUYO,
# el anfitrion le pide la accion; el la elige en su pantalla y vuelve. Asi el ATB, los dados y la
# resolucion pasan en UN solo sitio y no hay dos verdades.

# La pantalla de combate que tengo delante (la mia o el espejo), o null.
func _pantalla_combate(pe: PeleaViva = null) -> Node:
	if pe == null:
		pe = Game.pelea
	if not is_instance_valid(pe.capa) or pe.capa.get_child_count() == 0:
		return null
	return pe.capa.get_child(0)
