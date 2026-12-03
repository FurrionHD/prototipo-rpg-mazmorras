# ============================================================
# LOS LEJANOS Y LOS CADAVERES: congelar lejos, tintar y pudrir cadaveres
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# Donde estan TODOS los que me importan en este piso: mi jugador (salvo en la sala, que no tiene)
# y todo el grupo "aliado" (companeros y jugadores remotos). Es la vara de medir del congelado y del
# reciclado.
func _posiciones_de_jugadores() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var player := PisoVivo.primero_de(_piso, &"player")
	if player is Node2D:
		out.append((player as Node2D).global_position)
	for a in PisoVivo.nodos_de(_piso, "aliado"):
		if is_instance_valid(a) and a is Node2D:
			out.append((a as Node2D).global_position)
	return out


func _congelar_lejanos(referencias: Array[Vector2]) -> void:
	for e in PisoVivo.nodos_de(_piso, "enemy"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		# Los ESPEJOS no se tocan: no tienen IA que apagar (su _physics_process es la interpolacion
		# que los hace moverse suaves), y apagarsela los dejaria dando tirones.
		if e.has_meta("es_espejo"):
			continue
		# A los que estan EN una pelea no se les toca la fisica: encendersela aqui les devolveria
		# la IA en mitad del combate. Hoy lo tapa el early-return de enemy._physics_process, pero
		# eso es una dependencia fragil y sin la pausa global (multi) este barrido corre siempre.
		if e.get("_combat_triggered"):
			continue
		var pos_e: Vector2 = (e as Node2D).global_position
		var lejos: bool = true
		for r in referencias:
			if r.distance_to(pos_e) <= _piso.dist_congelar:
				lejos = false
				break
		e.set_physics_process(not lejos)


# Los cadaveres a los que se les paso el arroz se van solos (ver Enemy.CADAVER_SEGUNDOS). Va aqui y
# no en el propio bicho porque morir() le apaga el _physics_process: un cadaver no tiene bucle.
#
# MULTIJUGADOR: lo decide el DUEÑO del piso y punto. El espejo no cuenta cadaveres por su cuenta —su
# reloj de expedicion es otro y se irian en momentos distintos—; se entera porque desvanecer() acaba
# en queue_free() y el _exit_tree del bicho ya llama a Net.enemigos.baja_enemigo, que difunde el despawn.
# EL TINTE RANCIO (12/10): en TODAS las maquinas que lo ven (tambien los espejos), segun lo que le queda a cada cuerpo.
func _tintar_cadaveres() -> void:
	for c in PisoVivo.nodos_de(_piso, "corpse"):
		if is_instance_valid(c) and c.has_method("pintar_podrido"):
			c.pintar_podrido()


func _pudrir_cadaveres() -> void:
	if not Net.pisos.simulo_el_piso_de(_piso):
		return
	for c in PisoVivo.nodos_de(_piso, "corpse"):
		if not is_instance_valid(c) or c.has_meta("es_espejo"):
			continue
		if not ("sello_pudre" in c):
			continue
		var sello: float = float(c.sello_pudre)
		if sello < 0.0 or Game.tiempo_mazmorra < sello:
			continue
		# El BOSS no se pudre: su cuerpo es el hito que dice que el piso esta abierto, y su vuelta la
		# lleva su propio reloj (Game.reloj_jefes.BOSS_RESPAWN), no este.
		if c.get("es_boss"):
			continue
		# Su cristal se queda en el suelo, DAÑADO (ver Enemy.cristal_podrido). Por soltar_en_suelo y no
		# plantado a mano: asi entra en la memoria del piso y en multi lo reparte el host como todo el suelo.
		var cri: Cristal = c.cristal_podrido()
		if cri != null:
			var pv: PisoVivo = PisoVivo.de(_piso)
			Game.al_suelo.soltar_en_suelo(cri, c.global_position, 1, pv.lugar if pv != null else "")
		c.desvanecer()
