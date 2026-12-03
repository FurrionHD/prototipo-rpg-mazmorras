# ============================================================
# LA LIBRETA DEL MAPA: lo explorado de cada piso y lo que se pierde al morir
# ============================================================
extends Node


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
	var gen = piso.gen
	var vistas: Dictionary = vistas_de_piso(Game.current_floor)
	# Los AGOTADOS salen del piso VIVO y no de mazmorra_persistente: en sesion ese diccionario es del
	# mundo PROPIO del invitado (marcar_agotado no lo toca en multi), asi que leerlo pintaba en el mapa
	# del mundo del host las vetas picadas de otro mundo.
	var agotados: Dictionary = piso.agotados_vivos() if piso.has_method("agotados_vivos") \
		else (persistente_piso(Game.current_floor)["agotados"] as Dictionary)
	if vistas.is_empty():
		return   # nada explorado en este piso: no se cartografia (no aparece en el selector de pisos)
	# SUELO: todas las celdas de las zonas EXPLORADAS. Se hornea la geometria en la libreta (antes se
	# leia del piso vivo al dibujar; asi el mapa funciona tambien en el pueblo o mirando otro piso).
	var suelo: Array = []
	for i in range(gen.zonas.size()):
		if not vistas.has(i):
			continue
		for c in (gen.zonas[i]["celdas"] as Array):
			suelo.append(c)
	# SOLO los nodos de las zonas que has EXPLORADO. Si no, el mapa marca vetas y plantas en
	# salas por las que no has pasado (te chiva materiales que no has descubierto).
	var vivos: Array = []
	for nodo in get_tree().get_nodes_in_group("recolectable"):
		if not is_instance_valid(nodo):
			continue
		# Por get() y no por nodo.material_data: en "recolectable" no solo hay vetas y plantas. El
		# CHARCO de pesca tambien esta (se recolecta con la caña) y NO tiene material_data, porque su
		# material se sortea en cada captura y no antes. Leerselo a pelo petaba al bajar de piso.
		var mat_nodo = nodo.get("material_data")
		if mat_nodo == null:
			continue
		if not vistas.has(gen.zona_en(nodo.celda)):
			continue
		# El 'tipo' es lo que le deja al mapa dibujar una marca distinta por veta/planta/madera.
		vivos.append({"cell": nodo.celda, "color": (mat_nodo as MaterialData).color, "tipo": nodo.tipo})
	# AGOTADOS: no basta con el sello de tiempo. Cuando a una celda le vence el respawn, el mapa
	# tiene que poder pintarla como nodo VIVO — pero el nodo no existia al cartografiar, asi que
	# no esta en 'vivos'. Sin color ni tipo la celda se quedaba sin dibujar de ninguna forma:
	# material listo para picar que no aparecia en el plano. Se los sacamos al piso vivo.
	var agotados_snap: Dictionary = {}
	for celda in agotados:
		if not vistas.has(gen.zona_en(celda)):
			continue
		var e: Dictionary = {"t": float(agotados[celda])}
		# El sitio guarda solo el TIPO (el material se re-tira en cada brote), asi que el color se
		# pide aparte. Antes esto leia sitio["material"], una clave que el sitio NUNCA tuvo: petaba
		# al salir de la mazmorra con un nodo picado en una zona ya explorada.
		var sitio: Dictionary = piso.sitio_de(celda)
		var mat: MaterialData = piso.material_de_sitio(celda)
		if mat != null:
			e["color"] = mat.color
			e["tipo"] = int(sitio.get("tipo", -1))
		agotados_snap[celda] = e
	# ESCALERAS y SALIDAS al pueblo. Misma regla de niebla que los nodos: solo las de zonas
	# EXPLORADAS (si no, el mapa te chiva donde esta la bajada de un piso que no has recorrido).
	# Ninguna guarda su celda: se plantan por pixeles, asi que se convierte aqui (centro_px es la
	# ida; _celda_de es la vuelta).
	var escaleras: Array = []
	for nodo in get_tree().get_nodes_in_group("escalera"):
		if not is_instance_valid(nodo):
			continue
		var celda: Vector2i = _celda_de(nodo.global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		escaleras.append({"cell": celda, "sube": bool(nodo.sube)})
	# La vuelta al pueblo son DOS nodos distintos: la puerta de la boca en el piso 1 (door.gd) y la
	# que abre el boss en su piso (dungeon_exit.gd). Para el plano son lo mismo: por ahi se sale.
	# En los pisos 2+ la puerta esta apartada fuera del mapa -> zona_en da -1 y se cae sola aqui.
	var salidas: Array = []
	for nodo in get_tree().get_nodes_in_group("salida_pueblo"):
		if not is_instance_valid(nodo) or not (nodo is Node2D):
			continue
		var celda: Vector2i = _celda_de((nodo as Node2D).global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		salidas.append(celda)
	# EL ESTANQUE es un HITO, no un nodo de recoleccion: ocupa 4x3 celdas, no se agota y vuelves a el
	# a proposito. Por eso va en su propia lista y con su TAMAÑO — en el plano se pinta la balsa
	# entera, no un puntito. Va aparte de 'vivos' porque el charco no tiene material_data (su pez se
	# sortea en cada captura) y el filtro de arriba lo descartaba: el sitio al que mas quieres volver
	# era el unico que no salia dibujado.
	var estanques: Array = []
	for nodo in get_tree().get_nodes_in_group("estanque"):
		if not is_instance_valid(nodo):
			continue
		if not vistas.has(gen.zona_en(nodo.celda)):
			continue
		# LAS CELDAS y no solo el rectangulo: el charco tiene forma, y en el plano hay que reconocer
		# la balsa por su mancha. El "tam" se sigue guardando porque es de lo que tiran los mapas ya
		# cartografiados antes de esto (ver MapMenu._estanque).
		estanques.append({"cell": nodo.celda, "tam": nodo.tam_celdas,
			"celdas": PackedVector2Array(nodo.celdas.keys())})
	Game.mapa_trabajo[Game.current_floor] = {
		"ancho": gen.ancho, "alto": gen.alto,
		"suelo": suelo,
		"vivos": vivos,
		"escaleras": escaleras,
		"salidas": salidas,
		"estanques": estanques,
		"agotados": agotados_snap,
	}
	print("[mapa] trabajo al dia: piso ", Game.current_floor, " (", vivos.size(), " nodos, ",
		escaleras.size(), " escaleras, ", salidas.size(), " salidas, ", estanques.size(),
		" estanques, ", suelo.size(), " celdas)")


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
