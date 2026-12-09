# ============================================================
# GUARDAR Y RESTAURAR EL PISO: volcar a memoria, adoptar foto y el estado entero
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


var _pickup_script: GDScript = preload("res://scripts/items/drop_pickup.gd")
# La sala del jefe, entera. Hace falta para darle puntos de merodeo DE VERDAD (ver _mandarlo_al_hueco).
var _boss_sala: Rect2i = Rect2i()
# Cuanto se aleja el jefe de su sitio al MERODEAR. Se guarda junto a la posicion porque los dos
# caminos que lo paren lo necesitan: el parto inicial y el respawn por reloj (_repoblar_boss), que
# ya no tiene la sala a mano. 0 = jefe clavado, que es justo lo que habia y lo que se arregla.
var _boss_radio: float = 0.0


# ------------------------------------------------------------
#  MEMORIA DEL PISO: lo dejas como lo dejas, y al volver sigue igual.
#  Solo se guardan las COSAS (bichos, cadaveres, loot del suelo). La FORMA del piso no hace
#  falta: se rehace identica desde la semilla, asi que esto no crece con el tamaño del mapa.
# ------------------------------------------------------------
# Vuelca el piso ACTUAL a la memoria sin abandonarlo. Lo llama el guardado de partida: un
# piso solo se volcaba al salir de el, asi que guardar estando dentro dejaba el piso que
# estas pisando VACIO en el fichero.
func volcar_a_memoria() -> void:
	_guardar_estado()


# MULTIJUGADOR (hito 5.2): heredo la simulacion de ESTE piso, estando ya de pie en el (el dueño se
# fue por una escalera). Los cuerpos espejados ya los ha quitado Net; aqui nacen los bichos DE
# VERDAD en las mismas posiciones y con las mismas stats, reusando la restauracion de siempre.
func adoptar_foto(mem: Dictionary) -> void:
	if _piso._piso_construido <= 0:
		return
	Game.memoria_pisos[_piso._piso_construido] = mem
	_restaurar_estado()


func _guardar_estado() -> void:
	if _piso._piso_construido <= 0 or _piso.gen == null:
		return

	var enemigos: Array = []
	# Vivos y CADAVERES. Los cadaveres tambien: llevan tu cristal dentro y perderlos por subir
	# un piso es justo lo que escuece. (Los ya extraidos no estan: se desvanecen al extraerlos.)
	for grupo in ["enemy", "corpse"]:
		for e in PisoVivo.nodos_de(_piso, grupo):
			if not is_instance_valid(e) or e.data == null:
				continue
			# MULTIJUGADOR: los cuerpos ESPEJADOS (remote_enemy) tambien estan en estos grupos para
			# poder pelearlos y extraerlos, pero NO son mios: meterlos en la foto del piso seria
			# duplicar los bichos de quien lo simula. La foto la saca solo el dueño, con los suyos.
			if e.has_meta("es_espejo"):
				continue
			if e.has_meta(&"ruina"):   # (09/12) los de las ruinas: al congelarse el piso se cierran (piso/ruinas_bichos.gd)
				continue
			enemigos.append({
				"data": e.data,
				"pos": e.global_position,
				# La 't' es lo que fija sus stats dentro de la franja del piso: sin guardarla,
				# el mismo slime reaparece con otras stats (mas flojo o mas bestia).
				"t": e.current_t,
				"zona": e.zona_idx,
				# Si era MUTANTE. Por lo mismo que la 't': sin guardarlo, el mini-jefe del que te
				# escapaste vuelve convertido en un bicho normal (o uno normal en mini-jefe) por el
				# mero hecho de subir y bajar la escalera.
				"mut": bool(e.get("mutante")),
				"mutid": String(e.get("mutacion")) if e.get("mutacion") != null else "",
				# Los CRISTALES QUE LLEVA COMIDOS (ver ComerCristales). Sin esto, el que iba camino de mutar
				# volvia en blanco al subir y bajar la escalera. Un espejo no tiene 'comer' -> 0.
				"carga": float(e.comer.carga) if "comer" in e else 0.0,
				"muerto": grupo == "corpse",
				# Las HERIDAS que le dejaste al huir. Sin esto, subir y bajar la escalera curaba
				# del todo al bicho del que acababas de escapar a duras penas.
				"hp": float(e.hp_restante) if "hp_restante" in e else -1.0,
				# CUANDO se pudre este cuerpo (ver Enemy.CADAVER_SEGUNDOS). Sin guardarlo, subir y
				# bajar la escalera le reiniciaba los 5 minutos y los cadaveres volvian a ser eternos
				# para cualquiera que cambie de piso a menudo.
				"pudre": float(e.sello_pudre) if "sello_pudre" in e else -1.0,
				# Si esta en una PELEA que se esta guardando: con que numero, para reconocerlo al
				# rehacer la pelea al cargar (Net.peleas, la pelea guardada de la sala).
				"id_pelea": int(e.get_meta("id_pelea", -1)),
			})

	var suelo: Array = []
	for p in PisoVivo.nodos_de(_piso, "pickup"):
		if is_instance_valid(p) and p.item != null:
			# "n": un monton (flechas recuperadas) vuelve con las que tenia, no como 1 (prueba_suelo_monton)
			suelo.append({"item": p.item, "pos": p.global_position, "n": int(p.cantidad)})

	# Los recolectables agotados YA NO van aqui: viven en Game.mazmorra_persistente (con su sello
	# de tiempo para el respawn), que marcar_agotado escribe en el momento de picar y que
	# sobrevive a la expedicion. memoria_pisos solo guarda lo de scope de expedicion: bichos y
	# cosas del suelo. Ninguno de los dos guarda la FORMA del piso: sale de la semilla.
	Game.memoria_pisos[_piso._piso_construido] = {"enemigos": enemigos, "suelo": suelo}
	print("[mazmorra] guardado el piso ", _piso._piso_construido, ": ", enemigos.size(),
		" bichos (vivos+cadaveres), ", suelo.size(), " cosas por el suelo")


func _restaurar_estado() -> void:
	var mem: Dictionary = Game.memoria_pisos.get(_piso._piso_construido, {})
	if mem.is_empty():
		return

	var data_boss: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	for d in (mem.get("enemigos", []) as Array):
		# zona < 0 = la foto no sabe de que sala era (la rehizo un espejo tras caerse su dueño,
		# ver Net.pisos._foto_de_mis_espejos): se le busca la mas cercana, o la sala no lo contaria en su
		# aforo y pariria bichos de mas encima de los que ya estan.
		var zona = _piso.poblacion._zona(int(d["zona"]))
		if zona == null and int(d["zona"]) < 0:
			zona = _piso.poblacion._zona_mas_cercana(d["pos"])
		var radio: float = zona.wander_radius if zona != null else 90.0
		# La mutacion vuelve IMPUESTA (1/0) y no a dados: si no, cada vuelta al piso re-sortearia
		# quien es mini-jefe. Las fotos viejas no la traen -> 0, o sea bicho normal.
		# Que el boss siga siendo el boss al volver al piso: si no, se lo llevaria el reciclador
		# y su muerte no abriria nada. Va COMO PARAMETRO (antes se asignaba despues) porque su
		# _ready lo necesita para saber cuanto agrandarlo si venia mutado.
		var era_boss: bool = data_boss != null and d["data"] == data_boss
		# El jefe no tiene zona (su sala se excluye del spawn a proposito), asi que sin esto se
		# quedaba con el radio de respaldo y volvia del piso anterior merodeando distinto.
		if era_boss and _boss_radio > 0.0:
			radio = _boss_radio
		var e = _piso.crear_enemigo(d["data"], d["pos"], radio, float(d["t"]),
			1 if bool(d.get("mut", false)) else 0, era_boss, {}, StringName(d.get("mutid", "")))
		if e == null:
			continue
		e.zona_idx = int(d["zona"])
		# Vuelve con las heridas que le dejaste (los saves viejos no lo traen -> -1 = intacto).
		e.hp_restante = float(d.get("hp", -1.0))
		if int(d.get("id_pelea", -1)) >= 0:
			e.set_meta("id_pelea", int(d["id_pelea"]))
		e.comer.carga = float(d.get("carga", 0.0))   # fotos viejas -> 0, sin comer
		if bool(d["muerto"]):
			# El sello va ANTES de morir(): morir() solo lo pone si venia a -1, justo para que
			# revivir un cadaver de la foto no le regale otros cinco minutos. Saves viejos -> -1, y
			# entonces morir() se lo pone ahora (empiezan a contar desde que vuelves, no se quedan).
			e.sello_pudre = float(d.get("pudre", -1.0))
			e.morir()   # vuelve a ser un cadaver: gris, sin IA y con su cristal dentro
		elif era_boss and _boss_sala.size != Vector2i.ZERO:
			# EL JEFE VUELVE A SU SALA. No tiene zona (zona_idx -1), asi que caia en _zona_mas_cercana y
			# la adoptaba: se lo llevaba a merodear por otra sala. Se le dan los puntos de la suya, los
			# mismos que al parirlo.
			_piso.actores._mandarlo_al_hueco(e, _piso._boss_pos)
		elif zona != null:
			zona.adoptar(e)   # la zona lo cuenta como suyo, o parira por encima de su aforo

	for d in (mem.get("suelo", []) as Array):
		var pickup: Node2D = _pickup_script.new()
		pickup.setup(d["item"], int(d.get("n", 1)))   # sin "n" (guardado de antes): uno, como entonces
		var mundo: Node = _piso.get_parent()
		if mundo == null:
			mundo = _piso
		mundo.add_child(pickup)
		pickup.global_position = d["pos"]
