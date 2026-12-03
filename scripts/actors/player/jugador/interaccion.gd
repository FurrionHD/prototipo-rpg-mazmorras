# ============================================================
# INTERACCION: el hueco, que hay que tocar, textos e iconos, a tiro, interactuar, recolocar y el mas cercano del grupo
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted


var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# Hueco entre el cuerpo del jugador y el de 'otro' (0 = tocandose, de lado o de esquina).
#
# Delega en Cuerpos, que es EL MISMO sitio del que sale el hueco cuando lo pregunta el bicho. Aqui
# habia una copia de la formula y ya se habia separado de la otra (esta llevaba un 32 escrito a mano
# donde aquella usaba su constante). Con la caja del jugador desplazada eso deja de ser un detalle:
# la cuenta es un AABB contra AABB y dos versiones de ella se van a desincronizar seguro.
func _hueco_hasta(otro: Node) -> float:
	if not (otro is Node2D):
		return INF
	return Cuerpos.hueco(_jug, otro as Node2D)


# Hace lo que diga objetivo_interaccion (que es quien lleva el orden de prioridad).
func _try_interact() -> void:
	var n: Node = _jug.objetivo_interaccion()
	if n == null:
		return
	# 1) NPCs interactuables (altar, tienda, puerta, etc).
	if n.is_in_group("interactable"):
		n.interact_with_player()
	# 2) Cadaver para extraer.
	elif n.is_in_group("corpse"):
		Game.recolectar.start_extraction(n)
	# 3) Item del suelo para recoger (lo que solto el monstruo, o algo que tiraste tu).
	elif n.is_in_group("pickup"):
		# MULTIJUGADOR: un drop replicado (con net_id) no se coge a pelo: se le PIDE al host,
		# que arbitra la carrera (el primero se lo lleva; a los demas, silencio). El item
		# llegara por Net.suelo._recoger_concedido -> Game.al_suelo.embolsar si me lo dan.
		if Net.activo and n.has_meta("net_id"):
			Net.suelo.solicitar_recoger(n.get_meta("net_id"))
			return
		var cuantos: int = int(n.cantidad)
		Game.al_suelo.embolsar(n.recoger(), cuantos)
	# 4) Veta, planta o, lo ultimo de todo, el estanque: abre su minijuego. El ESTANQUE va el ultimo
	# (ver objetivo_interaccion): ocupa 5x4 celdas y mide la distancia desde su BORDE (radio_extra), asi
	# que a igualdad de cercania le ganaria a cualquier veta de la sala.
	else:
		n.interactuar()


# Devuelve el nodo mas cercano del grupo dentro del rango de interaccion.
# Si skip_extracted, ignora los cadaveres ya extraidos.
# Si excluir != "", se salta los nodos que ademas esten en ESE grupo (lo usa la F para dejar el
# estanque fuera del reparto de "recolectable" y probarlo aparte, al final).
func _mas_cercano_en_grupo(grupo: String, skip_extracted: bool, excluir: String = "") -> Node:
	var nearest: Node = null
	var best: float = INF
	for n in PisoVivo.nodos_de(_jug, grupo):
		if not is_instance_valid(n):
			continue
		if excluir != "" and n.is_in_group(excluir):
			continue
		if skip_extracted and "extracted" in n and n.extracted:
			continue
		# MULTIJUGADOR: un cuerpo que ya esta trabajando tu compañero no es un objetivo valido. Sin
		# esto, los dos juntos con dos cuerpos al lado apuntaban al MISMO (el mas cercano de cada uno)
		# y el segundo se comia un "esta ocupado" creyendo que iba al otro cuerpo. Ahora se salta y la
		# F cae en el siguiente, que es lo que el jugador creia estar haciendo.
		if skip_extracted and n.has_meta("net_id") and Net.extraccion.cuerpo_ocupado_por_otro(n.get_meta("net_id")):
			continue
		# Los cuerpos GRANDES (elites) te empujan mas lejos de su centro con su propia
		# colision, asi que descontamos lo que sobresalen: la distancia se mide contra el
		# BORDE del bicho, no su centro. Tamaño normal -> radio_extra 0 (nada cambia).
		var extra: float = float(n.radio_extra) if "radio_extra" in n else 0.0
		var d: float = maxf(0.0, _jug.global_position.distance_to(n.global_position) - extra)
		if d <= _jug.interact_range and d < best:
			best = d
			nearest = n
	return nearest
