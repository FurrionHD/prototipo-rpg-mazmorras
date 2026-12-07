# ============================================================
# LA LIBRETA DEL MAPA: lo explorado de cada piso y lo que se pierde al morir
# ============================================================
extends Node

const _Captura := preload("res://scripts/core/game/mapa_captura.gd")   # (07/12) la captura, tambien para la sala


# CIERRA la mazmorra: se olvida como quedaron los pisos y todo vuelve a nacer poblado.
#
# OJO con QUIEN llama a esto, que es la mitad del sistema: la mazmorra ya NO se cierra al volver al
# pueblo (bajar a recoger lo que te dejaste es el punto), asi que solo la cierran MORIR
# (morir_jugador), SALIR POR LA PUERTA DEL JEFE (dungeon_exit) y cerrar el juego (al cargar solo
# vuelve el piso que estabas pisando, ver cargar_datos). Meter esto otra vez en door.gd o en el menu
# de atajos deshace la funcion entera.
func olvidar_mazmorra() -> void:
	Game.memoria_pisos.clear()
	# Los sellos de los jefes son de la expedicion, como la memoria: cerrada la mazmorra, el jefe
	# vuelve a estar de pie sin esperar su reloj (ver BOSS_RESPAWN).
	Game.reloj_jefes.bosses_sello.clear()
	# EPOCA NUEVA: la mazmorra vuelve a nacer, asi que se rebaraja QUE hay en ella (tiers de los
	# materiales, especies del charco). Las UBICACIONES no se mueven: eso lo decide la semilla, que
	# no se toca. Ver epoca_mazmorra.
	Game.reloj_pisos.renovar_epoca()
	# Y los nonces de los sitios de recoleccion, que son de la expedicion que se cierra: con la
	# epoca nueva ya no significan nada, y dejarlos ahi congelaria el sub-tier de las celdas que se
	# picaron en la bajada anterior.
	for p in Game.mazmorra_persistente:
		(Game.mazmorra_persistente[p] as Dictionary)["nonces"] = {}
	# mazmorra_persistente NO se toca por lo demas: los nodos agotados y las zonas vistas duran mas
	# que una expedicion (esa es justo la gracia). El reloj tampoco se reinicia.
	#
	# LAS MARCAS DEL MAPA SI se borran, que son otra cosa: la libreta guarda el color y el tipo
	# CONGELADOS de lo que habia en cada celda, y con la epoca nueva lo que sale ahi ya es otro
	# material. Dejarlas era pintar un plano que miente (y el agotado al que le vence el respawn se
	# repinta como vivo con el material viejo). El suelo explorado, las escaleras, las salidas y los
	# charcos se quedan: eso no lo rebaraja la epoca.
	Game.partidas._borrar_marcas_de_nodos(Game.mapa_snapshot)
	Game.partidas._borrar_marcas_de_nodos(Game.mapa_trabajo)


# La NIEBLA de un piso (zona_idx -> true): las zonas que ya has pisado. Es lo que escribe el piso
# vivo al andar y lo que lee la captura de la libreta.
#
# MULTIJUGADOR: vive en la SESION, no en mazmorra_persistente. Estas en el mundo del HOST, asi que
# apuntarla en tu save le metia niebla de un mundo ajeno (y el mapa del invitado dibujaba su propia
# mazmorra, que es otra semilla). Mismo criterio que marcar_agotado, que ya tenia su guardia de red.
func vistas_de_piso(piso: int) -> Dictionary:
	return Net.mapa.vistas_sesion(piso)


# Lo que DIBUJA el mapa (tecla M): en sesion, la libreta del mundo del host; en solitario, la tuya.
func mapa_visible() -> Dictionary:
	return Net.mapa.mapa_sesion()


# El estado persistente del piso (agotados + zonas_vistas), creandolo vacio si no existe.
func persistente_piso(piso: int) -> Dictionary:
	if not Game.mazmorra_persistente.has(piso):
		Game.mazmorra_persistente[piso] = {"agotados": {}, "zonas_vistas": {}, "nonces": {}}
	# 'nonces' llego despues: las partidas guardadas antes no traen la clave (celda -> nonce del
	# nacimiento vivo de ese sitio; ver DungeonFloor._TEstanqueRecolectables._material_del_sitio).
	var d: Dictionary = Game.mazmorra_persistente[piso]
	if not d.has("nonces"):
		d["nonces"] = {}
	return d

# NOTA: el mapa (tecla M) dibuja SOLO mapa_snapshot (lo comprometido). mapa_trabajo es un buffer
# invisible que acumula la bajada en curso y solo se hace visible al cometerse (comprometer_mapa)
# al volver al pueblo con vida. Asi bajar/subir de piso NO pinta nada nuevo en el mapa.

# Copia la geometria + estado explorado del piso vivo al snapshot de TRABAJO. La llaman las salidas
# del piso (al bajar/subir en _cambiar_piso, y las salidas al pueblo door.gd/dungeon_exit.gd) ANTES
# de irse: en ese momento el DungeonFloor aun esta vivo y current_floor es el piso que abandonas.
func capturar_mapa() -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or piso.gen == null:
		return
	var snap: Dictionary = _Captura.capturar(piso, Game.current_floor, vistas_de_piso(Game.current_floor))
	if snap.is_empty():
		return
	Game.mapa_trabajo[Game.current_floor] = snap
	print("[mapa] trabajo al dia: piso ", Game.current_floor, " (", (snap["vivos"] as Array).size(), " nodos, ",
		(snap["escaleras"] as Array).size(), " escaleras, ", (snap["salidas"] as Array).size(), " salidas, ",
		(snap["estanques"] as Array).size(), " estanques, ", (snap["suelo"] as Array).size(), " celdas)")


# De pixeles del mundo a celda del mapa: la vuelta de DungeonGenerator.centro_px.
func _celda_de(pos: Vector2) -> Vector2i:
	return Vector2i((pos / float(DungeonGenerator.CELDA)).floor())


# Al EMPEZAR una expedicion desde el pueblo: estrena el snapshot de TRABAJO (vacio) y guarda el
# baseline de la NIEBLA para poder revertirla si mueres. Lo que cartografies a partir de aqui va al
# trabajo y solo se comete al volver vivo. La llaman door.gd (entrar) y floor_select_menu (atajo).
func iniciar_expedicion_mapa() -> void:
	Game.mapa_trabajo.clear()
	Game.partidas._vistas_baseline = {}
	# MULTIJUGADOR: la niebla es de la SESION, no de mi save. Morir revierte MI copia de la libreta de
	# sesion a como estaba al bajar (lo que ya estuviera comprometido en el host no se pierde: alli
	# sigue, y me llega entero la proxima vez que suba al pueblo con vida).
	for p in Net.mapa.vistas_sesion_todas():
		Game.partidas._vistas_baseline[p] = (Net.mapa.vistas_sesion(int(p))).duplicate()


# COMETE el snapshot de trabajo al permanente (al volver al pueblo CON VIDA). Cada piso tocado esta
# bajada sobrescribe su entrada en el permanente: como la captura rebakea el piso ENTERO explorado
# (zonas_vistas es persistente), no se pierde nada de lo ya comprometido. Luego vacia el trabajo.
func comprometer_mapa() -> void:
	# MULTIJUGADOR: la libreta es del mundo del HOST, asi que no se comete en MI save (seria mapa de
	# otra semilla): se le manda al host, que la fusiona y me devuelve la libreta entera de la sesion.
	# Este es el UNICO momento en que mi copia se refresca -- y por eso lo que descubra mi compañero no
	# me aparece cuando sube EL, sino cuando subo YO (decision del usuario).
	Net.mapa.comprometer_mapa_sesion(Game.mapa_trabajo)
	Game.mapa_trabajo.clear()


# Descarta lo cartografiado esta expedicion (al MORIR): tira el snapshot de trabajo (el permanente
# ni se toca, no habia nada comprometido de esta bajada) y devuelve la niebla al baseline de inicio.
# NO toca 'agotados' (el anti-farmeo de nodos dura mas que la expedicion).
func revertir_mapa_expedicion() -> void:
	Game.mapa_trabajo.clear()
	Net.mapa.revertir_vistas_sesion(Game.partidas._vistas_baseline)
