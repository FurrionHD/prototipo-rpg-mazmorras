# ============================================================
# LA CAPTURA DE LA LIBRETA DEL MAPA de un piso (sacada de mapa_visto.capturar_mapa, 07/12): lo que se ha visto de 'piso' con
# las zonas pisadas 'vistas'. Sin leer globales: la usan su juego (capturar_mapa, al dejar el piso) y la SALA (posicion
# competitiva, paso 6: la libreta la hace ella con las zonas por donde ha andado tu sombra, net/red/mapa_sala.gd).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


static func _celda(pos: Vector2) -> Vector2i:
	return Vector2i((pos / float(DungeonGenerator.CELDA)).floor())


static func capturar(piso: Node, numero: int, vistas: Dictionary) -> Dictionary:
	if piso == null or piso.gen == null:
		return {}
	var gen = piso.gen
	# Los AGOTADOS salen del piso VIVO y no de mazmorra_persistente: en sesion ese diccionario es del
	# mundo PROPIO del invitado (marcar_agotado no lo toca en multi), asi que leerlo pintaba en el mapa
	# del mundo del host las vetas picadas de otro mundo.
	var agotados: Dictionary = piso.agotados_vivos() if piso.has_method("agotados_vivos") \
		else (Game.mapa_visto.persistente_piso(numero)["agotados"] as Dictionary)
	if vistas.is_empty():
		return {}   # nada explorado en este piso: no se cartografia (no aparece en el selector de pisos)
	# SUELO: todas las celdas de las zonas EXPLORADAS. Se hornea la geometria en la libreta (antes se
	# leia del piso vivo al dibujar; asi el mapa funciona tambien en el pueblo o mirando otro piso).
	var suelo: Array = []
	for i in range(gen.zonas.size()):
		if not vistas.has(i) or String(gen.zonas[i]["tipo"]).begins_with("ruina"):
			continue   # (09/12) las ruinas no se cartografian (el jefe: "esta zona no se marcara en el mapa")
		for c in (gen.zonas[i]["celdas"] as Array):
			suelo.append(c)
	# SOLO los nodos de las zonas que has EXPLORADO. Si no, el mapa marca vetas y plantas en
	# salas por las que no has pasado (te chiva materiales que no has descubierto).
	var vivos: Array = []
	for nodo in PisoVivo.nodos_de(piso, &"recolectable"):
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
		vivos.append({"cell": nodo.celda, "color": (mat_nodo as MaterialData).color, "tipo": nodo.tipo,
			"nombre": (mat_nodo as MaterialData).nombre})   # (08/12) el nombre, para el tooltip del mapa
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
			e["nombre"] = mat.nombre
		agotados_snap[celda] = e
	# ESCALERAS y SALIDAS al pueblo. Misma regla de niebla que los nodos: solo las de zonas
	# EXPLORADAS (si no, el mapa te chiva donde esta la bajada de un piso que no has recorrido).
	# Ninguna guarda su celda: se plantan por pixeles, asi que se convierte aqui (centro_px es la
	# ida; _celda_de es la vuelta).
	var escaleras: Array = []
	for nodo in PisoVivo.nodos_de(piso, &"escalera"):
		if not is_instance_valid(nodo):
			continue
		var celda: Vector2i = _celda(nodo.global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		escaleras.append({"cell": celda, "sube": bool(nodo.sube)})
	# La vuelta al pueblo son DOS nodos distintos: la puerta de la boca en el piso 1 (door.gd) y la
	# que abre el boss en su piso (dungeon_exit.gd). Para el plano son lo mismo: por ahi se sale.
	# En los pisos 2+ la puerta esta apartada fuera del mapa -> zona_en da -1 y se cae sola aqui.
	var salidas: Array = []
	for nodo in PisoVivo.nodos_de(piso, &"salida_pueblo"):
		if not is_instance_valid(nodo) or not (nodo is Node2D):
			continue
		var celda: Vector2i = _celda((nodo as Node2D).global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		salidas.append(celda)
	# EL ESTANQUE es un HITO, no un nodo de recoleccion: ocupa 4x3 celdas, no se agota y vuelves a el
	# a proposito. Por eso va en su propia lista y con su TAMAÑO — en el plano se pinta la balsa
	# entera, no un puntito. Va aparte de 'vivos' porque el charco no tiene material_data (su pez se
	# sortea en cada captura) y el filtro de arriba lo descartaba: el sitio al que mas quieres volver
	# era el unico que no salia dibujado.
	var estanques: Array = []
	for nodo in PisoVivo.nodos_de(piso, &"estanque"):
		if not is_instance_valid(nodo):
			continue
		if not vistas.has(gen.zona_en(nodo.celda)):
			continue
		# LAS CELDAS y no solo el rectangulo: el charco tiene forma, y en el plano hay que reconocer
		# la balsa por su mancha. El "tam" se sigue guardando porque es de lo que tiran los mapas ya
		# cartografiados antes de esto (ver MapMenu._estanque).
		estanques.append({"cell": nodo.celda, "tam": nodo.tam_celdas,
			"celdas": PackedVector2Array(nodo.celdas.keys())})
	return {
		"ancho": gen.ancho, "alto": gen.alto,
		"suelo": suelo,
		"vivos": vivos,
		"escaleras": escaleras,
		"salidas": salidas,
		"estanques": estanques,
		"agotados": agotados_snap,
	}
