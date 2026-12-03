# ============================================================
# LOS ENCARGOS: mandar, repasar y recoger
# ============================================================
extends Node


var _encargo_next_id: int = 1

# --- MATERIALES DE BICHO de un piso (para los encargos de caza) ---
# NO es una tabla nueva: se deriva de la spawn table que ya decide que sale de las paredes. Por cada
# bicho del piso y su probabilidad absoluta, sus TRES punteros de botin con su chance real. Asi, el
# dia que se retoque un peso de spawn o un drop_chance, esto se entera solo.
#
# Los BOSSES quedan fuera a proposito: viven en BOSSES, no en la spawn table. Un encargo no te trae
# baba de Rey Slime; eso hay que ir a ganarselo.
const TABLA_SPAWNS := "res://resources/spawns/piso_comun.tres"

# Las FAMILIAS de bicho que salen en ese piso, con su peso. Lo usan los encargos para saber por que
# slayer tirar cuando abaten algo ahi abajo: la pelea de un encargo no tiene enemigos concretos, solo
# el piso al que los mandaste.
func familias_de_bichos_en(piso: int) -> Array:
	var tabla: SpawnTable = load(TABLA_SPAWNS) as SpawnTable
	if tabla == null:
		return []
	var pesos: Dictionary = {}
	for fila in tabla.aplanar(piso):
		var data: EnemyData = fila["data"]
		var fam: int = int(data.familia)
		if fam <= 0:
			continue
		pesos[fam] = float(pesos.get(fam, 0.0)) + float(fila["prob"])
	var out: Array = []
	for f in pesos:
		out.append({"familia": int(f), "peso": float(pesos[f])})
	return out


func materiales_de_bicho_en(piso: int) -> Array:
	var tabla: SpawnTable = load(TABLA_SPAWNS) as SpawnTable
	if tabla == null:
		return []
	# {MaterialData: peso}: un mismo material puede venir de dos bichos distintos y hay que sumarlo.
	var pesos: Dictionary = {}
	for fila in tabla.aplanar(piso):
		var data: EnemyData = fila["data"]
		var p: float = float(fila["prob"])
		var f: float = data.drop_factor_piso(piso)
		if data.drop_material != null:
			var n: float = float(maxi(1, data.drop_cantidad_min) + maxi(1, data.drop_cantidad_max)) * 0.5
			pesos[data.drop_material] = float(pesos.get(data.drop_material, 0.0)) \
				+ p * data.drop_chance * f * n
		if data.nucleo != null:
			pesos[data.nucleo] = float(pesos.get(data.nucleo, 0.0)) + p * data.nucleo_chance * f
		if data.drop_extra != null:
			# La carne NO lleva factor de piso (asi esta en _tirar_drop): se respeta.
			var nx: float = float(maxi(1, data.drop_extra_min) + maxi(1, data.drop_extra_max)) * 0.5
			pesos[data.drop_extra] = float(pesos.get(data.drop_extra, 0.0)) \
				+ p * data.drop_extra_chance * nx
	var out: Array = []
	for m in pesos:
		if float(pesos[m]) > 0.0:
			out.append({"material": m, "peso": float(pesos[m])})
	return out


# El encargo con ese id, o un dict vacio.
func encargo_por_id(id: int) -> Dictionary:
	for e in Game.encargos:
		if int((e as Dictionary).get("id", 0)) == id:
			return e as Dictionary
	return {}

# ¿Esta persona esta ahora mismo fuera, en un encargo? Se pregunta por uid porque el PersonajeData
# de un compañero de otro jugador ni siquiera vive en esta maquina.
# Se mira la lista VISIBLE, no Game.encargos: en un cliente esa es la suya apartada y la de verdad es
# el espejo que difunde el host. Con la SALA todos son clientes, y mirando Game.encargos esto daba
# siempre "no" (se podia equipar, craftear y entrenar con alguien que estaba fuera).
func uid_de_encargo(uid: String) -> int:
	if uid.is_empty():
		return 0
	for e in Net.hogar.encargos_visibles():
		for m in ((e as Dictionary).get("miembros", []) as Array):
			if String((m as Dictionary).get("uid", "")) == uid:
				return int((e as Dictionary).get("id", 0))
	return 0

func esta_de_encargo(pj: PersonajeData) -> bool:
	return pj != null and uid_de_encargo(String(pj.uid)) != 0

# Las entradas del cofre que tiene reservadas un encargo.
func _entradas_de_encargo(e: Dictionary) -> Array:
	var out: Array = []
	for id in (e.get("cofre_ids", []) as Array):
		for entrada in Game.cofre_equipo:
			if int((entrada as Dictionary).get("id", -1)) == int(id):
				out.append(entrada)
				break
	return out

# Los PersonajeData de los miembros. En solitario todos estan en la plantilla; en un mundo
# compartido los del compañero viven en jugadores_mundo (los busca tambien ahi).
func pjs_de_encargo(e: Dictionary) -> Array:
	var out: Array = []
	for m in (e.get("miembros", []) as Array):
		var uid: String = String((m as Dictionary).get("uid", ""))
		var pj: PersonajeData = Game.grupo.pj_por_uid(uid)
		if pj == null:
			for jd in Game.grupo.jugadores_mundo.values():
				for otro in (jd as JugadorData).personajes:
					if otro is PersonajeData and String((otro as PersonajeData).uid) == uid:
						pj = otro
						break
				if pj != null:
					break
		if pj != null:
			out.append(pj)
	return out


# POR QUE no salio el ultimo encargo, o "" si salio. Antes enviar_encargo devolvia 0 a secas y la
# pantalla ya habia dicho "En marcha": el jugador veia la lista vacia sin saber que habia pasado.
var motivo_encargo: String = ""

func _no_encargo(motivo: String) -> int:
	motivo_encargo = motivo
	print("[encargos] no sale: ", motivo)
	return 0

func _nombre_de_uid(uid: String) -> String:
	var pj: PersonajeData = Game.grupo.pj_por_uid(uid)
	if pj == null:
		pj = Game.grupo._pj_en_mundo(uid)
	return pj.nombre if pj != null else "Alguien"


# --- MANDAR un encargo. Devuelve el id, o 0 si no se pudo (y el motivo en motivo_encargo). ---
# 'grupos' es el OBJETIVO: {Encargos.Grupo: porcentaje}. 'faenas' es {uid: [grupos]} y 'clases'
# {uid: int}: a que va cada uno y con que clase pelea. Pueden venir vacios, y en multi vienen de la
# maquina del INVITADO, asi que todo se recomprueba aqui: un cliente puede mandar lo que quiera.
func enviar_encargo(piso: int, grupos: Dictionary, duracion: int, uids: Array, cofre_ids: Array,
		faenas: Dictionary = {}, clases: Dictionary = {}) -> int:
	var tt: Dictionary = Encargos.grupos_validos(grupos)
	motivo_encargo = ""
	if uids.is_empty() or uids.size() > Encargos.MIEMBROS_MAX:
		return _no_encargo("Elige entre una y %d personas." % Encargos.MIEMBROS_MAX)
	# Nadie puede ir a dos sitios a la vez, ni estar bajando contigo.
	for uid in uids:
		if uid_de_encargo(String(uid)) != 0:
			return _no_encargo("%s ya está de encargo." % _nombre_de_uid(String(uid)))
		# 'party' es la del HOST, asi que esto solo caza a los suyos. La disponibilidad de verdad —la
		# del equipo de CADA dueño, en vivo— la comprueba Net.hogar._motivo_no_disponible antes de llegar
		# aqui; esto queda como la valla de casa.
		var pj: PersonajeData = Game.grupo.pj_por_uid(String(uid))
		if pj != null and Game.party.has(pj):
			return _no_encargo("%s va en el equipo: mándalo a casa antes." % pj.nombre)
	# Y los utiles tienen que estar libres en el cofre.
	var reserva: Array = []
	for id in cofre_ids:
		for entrada in Game.cofre_equipo:
			var d := entrada as Dictionary
			if int(d.get("id", -1)) == int(id):
				if int(d.get("encargo", 0)) != 0:
					return _no_encargo("Uno de los útiles ya está en otro encargo.")
				reserva.append(d)
				break
	# A pescar no se va sin caña, una mochila por persona y una herramienta de cada tipo.
	var pega: String = Encargos.motivo_no_puede(tt, reserva, uids.size())
	if not pega.is_empty():
		return _no_encargo(pega)

	var miembros: Array = []
	for uid in uids:
		# pj_por_uid solo mira MI plantilla. Para un personaje del compañero devolvia null, y entonces
		# el miembro se apuntaba con dueño "" y nombre "?" -- y con el dueño vacio, Encargos._dueno_de
		# no encuentra a quien mandarle la excelia al volver: OCHO HORAS DE TRABAJO PERDIDAS EN
		# SILENCIO. Con el fallback a jugadores_mundo, el dueño y el nombre salen bien.
		var pj: PersonajeData = Game.grupo.pj_por_uid(String(uid))
		if pj == null:
			pj = Game.grupo._pj_en_mundo(String(uid))
		miembros.append({
			"dueno": String(pj.dueno) if pj != null else "",
			"uid": String(uid),
			"nombre": pj.nombre if pj != null else "?",
			# Puede ir a VARIOS grupos (pescado y cuero, por ejemplo). Vacia = a lo que haga falta.
			"faenas": Encargos.faenas_validas(faenas.get(String(uid), []), tt),
			"clase": Encargos.clase_valida(pj, int(clases.get(String(uid), Encargos.Clase.GUERRERO))),
		})

	# EL PISO LO CIERRA EL ANFITRION. El selector del menu ya lo topa a lo explorado, pero esa era
	# la UNICA valla del sistema: por Net.hogar.solicitar_encargo un cliente podia pedir la profundidad
	# que le diera la gana. Mismo tope que la UI: la libreta de pisos traidos a salvo al pueblo.
	var tope_piso: int = 1
	for p in Game.mapa_visto.mapa_visible().keys():
		tope_piso = maxi(tope_piso, int(p))
	var e: Dictionary = {
		"id": _encargo_next_id,
		"quien_manda": Identidad.id,
		"piso": clampi(piso, 1, tope_piso),
		"grupos": tt,
		"t_inicio": Encargos.ahora(),
		"duracion": maxi(60, duracion),
		"miembros": miembros,
		"cofre_ids": cofre_ids.duplicate(),
		"estado": Encargos.ESTADO_EN_CURSO,
		"semilla": randi(),
		# `partes` es el parte de trabajo por persona: lo que hizo cada uno ahi abajo, para las
		# pasivas RNG y los contadores de desarrollo. Lo rellena Encargos.resolver, como el botin.
		"botin": [], "cristales": [], "dinero": 0, "excelia": [], "partes": [], "desenlace": 0,
		"ratio": 0.0, "trabajadas": 0, "rotos": 0, "perdido": 0, "perdido_desenlace": 0,
		"bichos": 0, "peleas": 0, "kg": 0.0,
	}
	_encargo_next_id += 1
	Game.encargos.append(e)
	for d in reserva:
		d["encargo"] = int(e["id"])
	# Si alguno estaba en el equipo no deberia llegar aqui, pero por si acaso: el encargo manda.
	for m in miembros:
		var pj: PersonajeData = Game.grupo.pj_por_uid(String(m["uid"]))
		if pj != null and Game.party.has(pj):
			Game.grupo.sacar_del_equipo(pj)
	print("[encargos] #%d: %d persona(s) al piso %d durante %d h." % [
		e["id"], miembros.size(), e["piso"], int(e["duracion"]) / 3600])
	return int(e["id"])


# --- TRAER DE VUELTA antes de tiempo. Vuelven con LO QUE YA LLEVAN. ---
# No es cancelar: el trabajo hecho es suyo. Se resuelve como un encargo de la duracion que de verdad
# han estado fuera, asi que a media faena traen la mitad. Como todo sale de las horas (las unidades,
# la excelia y hasta el desgaste), no hace falta ninguna regla nueva: basta con acortar el encargo.
func traer_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
		return false
	var transcurrido: int = clampi(Encargos.ahora() - int(e.get("t_inicio", 0)), 0,
		int(e.get("duracion", 0)))
	e["duracion"] = maxi(60, transcurrido)   # el minimo evita un encargo de duracion 0
	_resolver_encargo(e)
	return true


# --- CANCELAR: libera gente y utiles, y NO trae nada. Lo usa la resolucion cuando algo va mal; el
# jugador tiene "Traer de vuelta", que es lo mismo pero honrado con lo que ya han currado. ---
func cancelar_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty():
		return false
	_soltar_utiles(e)
	Game.encargos.erase(e)
	return true


# --- DEV: como si hubiera pasado el tiempo entero. Para poder probar sin esperar 8 horas. ---
#
# OJO A LA DIFERENCIA CON traer_encargo(): aquel ACORTA la duracion (vuelven con lo proporcional a
# lo que han estado fuera, que es una mecanica de verdad); este RETRASA EL INICIO, asi que el
# encargo cuenta como completo y el resultado es EXACTAMENTE el mismo que si hubieras esperado.
# Por eso sirve para mirar el balance y no solo la UI.
func dev_terminar_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
		return false
	e["t_inicio"] = Encargos.ahora() - int(e.get("duracion", 0))
	_resolver_encargo(e)
	return true


# --- DEV: ¿traerlos a la mitad paga la mitad? ---
#
# Existe por el playtest: "los mande 8 horas, los devolvi a las 4 y me dio 1 en Fuerza". Leyendo el
# codigo la proporcionalidad esta bien (traer_encargo ACORTA la duracion, y de las horas salen las
# unidades, las peleas y la excelia), pero "esta bien" leyendo no es lo mismo que medido, y el
# numero que se ve desde el mando es el de despues de la curva de aprendizaje, no la base.
#
# Esto resuelve EL MISMO encargo -misma semilla, misma gente- a su duracion entera y a la mitad, y
# enseña las dos excelias al lado. Si la segunda es ~la mitad, no hay bug y lo que hay que mover son
# las palancas de balance; si no lo es, el fallo esta ahi y se ve en una linea.
#
# NO aplica nada: solo llama a Encargos.resolver, que no toca Game.
func dev_comparar_traer(id: int) -> void:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty():
		print("[encargos] no hay encargo #%d" % id)
		return
	var pjs: Array = pjs_de_encargo(e)
	var utiles: Array = _entradas_de_encargo(e)
	var entera: int = int(e.get("duracion", 3600))
	for parte in [entera, maxi(60, entera / 2)]:
		var copia: Dictionary = e.duplicate(true)
		copia["duracion"] = parte
		var inf: Dictionary = Encargos.resolver(copia, pjs, utiles)
		var total: Dictionary = {}
		for g in (inf.get("excelia", []) as Array):
			var d := g as Dictionary
			var clave: String = "%s·%s" % [String(d.get("uid", "")), String(d.get("abil", ""))]
			total[clave] = float(total.get(clave, 0.0)) + float(d.get("base", 0.0))
		var suma: float = 0.0
		for k in total:
			suma += float(total[k])
		print("[encargos] #%d a %d h: %s, %d recogidas, %d bichos, base de excelia TOTAL %.2f" % [
			id, parte / 3600, Encargos.NOMBRE_DESENLACE[int(inf.get("desenlace", 0))],
			int(inf.get("trabajadas", 0)), int(inf.get("bichos", 0)), suma])


func dev_terminar_encargos() -> int:
	var n: int = 0
	for e_ in Game.encargos.duplicate():
		var e := e_ as Dictionary
		if int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
			continue
		if dev_terminar_encargo(int(e.get("id", 0))):
			n += 1
	return n


func _soltar_utiles(e: Dictionary) -> void:
	for entrada in _entradas_de_encargo(e):
		(entrada as Dictionary)["encargo"] = 0


# --- REPASAR: resuelve los que ya han vencido. Devuelve cuantos. ---
# Se llama al cargar la partida, al abrir el Hogar y por el tick del reloj.
func repasar_encargos() -> int:
	var n: int = 0
	for e_ in Game.encargos:
		var e := e_ as Dictionary
		if int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
			continue
		# El reloj del sistema ha ido HACIA ATRAS: la cuenta vuelve a empezar. Atrasarlo penaliza,
		# nunca acelera. Adelantarlo si acelera y no hay defensa honesta offline: se asume.
		if Encargos.ahora() < int(e.get("t_inicio", 0)):
			e["t_inicio"] = Encargos.ahora()
			continue
		if not Encargos.vencido(e):
			continue
		_resolver_encargo(e)
		n += 1
	return n


func _resolver_encargo(e: Dictionary) -> void:
	var pjs: Array = pjs_de_encargo(e)
	if pjs.is_empty():
		# No queda ni uno (¿un save descuadrado?): se cierra sin premio en vez de dejarlo colgado
		# bloqueando utiles del cofre para siempre.
		push_warning("[encargos] #%d no encuentra a sus miembros: se cierra en vacio" % int(e["id"]))
		_soltar_utiles(e)
		Game.encargos.erase(e)
		return
	var informe: Dictionary = Encargos.resolver(e, pjs, _entradas_de_encargo(e))
	for clave in informe:
		e[clave] = informe[clave]
	e["estado"] = Encargos.ESTADO_LISTO
	print("[encargos] #%d de vuelta: %s, %d recogidas, %d bichos, %d rotos, -%d por el desenlace, -%d por peso, %d monedas en cristales." % [
		int(e["id"]), Encargos.NOMBRE_DESENLACE[int(e["desenlace"])], int(e["trabajadas"]),
		int(e["bichos"]), int(e["rotos"]), int(e["perdido_desenlace"]), int(e["perdido"]),
		int(e["dinero"])])


# --- RECOGER: el material al almacen del hogar, la excelia a cada uno. Devuelve el informe. ---
func recoger_encargo(id: int) -> Dictionary:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_LISTO:
		return {}
	# En mundo compartido el almacen es COMUN, asi que escribir en el sin el candado del taller lo
	# desincroniza (Net.hogar._set_almacen se niega a pisar el baul de quien lo tiene prestado, y
	# saltarselo es peor). Si esta ocupado NO se fuerza: el encargo se queda en LISTO y se recoge
	# luego, que no caduca.
	if Net.activo and Net.es_host and Net.hogar.taller_ocupado():
		return {"ocupado": true}

	var n_mat: int = 0
	# El material entra en el baul COMUN: en multi, como una accion de taller mas (solo viaja lo que llega).
	var en_red: bool = Net.hogar.abrir_taller_host_ya()
	for b in (e.get("botin", []) as Array):
		var data: MaterialData = load(String((b as Dictionary)["ruta"])) as MaterialData
		if data == null:
			continue
		# Entra CONTADO: antes se creaba un objeto por unidad (de aqui salian casi todos los 19.000).
		# Los peces llevan su talla: de ella salen el valor y la corona (ver MaterialItem.cm).
		var cuantos_b: int = int((b as Dictionary)["n"])
		Game.baul.anadir_de(data, int((b as Dictionary)["calidad"]), cuantos_b, float((b as Dictionary).get("cm", 0.0)))
		n_mat += maxi(0, cuantos_b)
		Game.materiales_taller.descubrir(data)
	if en_red:
		Net.hogar.cerrar_taller()

	# LOS CRISTALES SE VENDEN AL RECOGER, al precio de la tienda, y el dinero va a la HUCHA del hogar:
	# es de la casa, no de ningun jugador (asi no hay que repartir por quien mando a quien). Solo lo
	# ingresa el host, que es quien guarda el bote.
	var dinero: int = int(e.get("dinero", 0))
	var n_cristales: int = 0
	for c in (e.get("cristales", []) as Array):
		n_cristales += int((c as Dictionary).get("n", 0))
	if dinero > 0:
		Game.bote_dinero += dinero
		Net.hogar._difundir_bote()

	# La excelia, a cada uno por su uid. ganar() escribe en ability_internal y NO consolida: hay que
	# pasar por el altar, igual que con todo lo demas.
	#
	# EN MULTI HAY DOS VIAS Y SOLO SE TOMA UNA, nunca las dos:
	#   - el dueño esta CONECTADO -> se le manda por RPC y la aplica EL en su maquina. Escribirla
	#     tambien aqui, sobre jugadores_mundo, seria trabajo tirado: Net.partida._mi_estado sobrescribe ese
	#     snapshot entero en el siguiente autoguardado. O peor, doble contabilidad si llega antes.
	#   - el dueño NO esta -> su JugadorData en jugadores_mundo ES la copia buena, y se aplica aqui.
	var para_otros: Dictionary = {}   # identidad -> [entradas]
	for g in (e.get("excelia", []) as Array):
		var d := g as Dictionary
		if bool(d.get("aplicada", false)):
			continue
		var pj: PersonajeData = Game.grupo.pj_por_uid(String(d.get("uid", "")))
		if pj != null:
			Game.excelia.ganar(String(d["abil"]), float(d["reto"]), float(d["base"]), float(d["max_reto"]), pj)
			d["aplicada"] = true
			continue
		# No esta en MI plantilla: es de otro humano.
		var dueno: String = String(d.get("dueno", ""))
		if Net.activo and Game.grupo.es_host_de_encargos() and Net.peer_de_identidad(dueno) != 0:
			if not para_otros.has(dueno):
				para_otros[dueno] = []
			(para_otros[dueno] as Array).append(d)
			d["aplicada"] = true
		else:
			# Desconectado (o sin red): su JugadorData es la copia autoritativa ahora mismo.
			var otro: PersonajeData = Game.grupo._pj_en_mundo(String(d.get("uid", "")))
			if otro != null:
				Game.excelia.ganar(String(d["abil"]), float(d["reto"]), float(d["base"]), float(d["max_reto"]), otro)
				d["aplicada"] = true
			else:
				# NI EN MI PLANTILLA, NI CONECTADO, NI APARCADO EN EL MUNDO: esa excelia se pierde. Antes
				# esto era un `else` vacio y ahi se fue el premio de ocho horas sin una sola linea de log
				# (playtest del 23/09). Si esto salta, el encargo pago a alguien que no existe.
				push_warning("[encargos] excelia perdida: %s de %s no tiene dueño (%s)" % [
					String(d.get("abil", "?")), String(d.get("uid", "?")),
					"sin dueño apuntado" if dueno == "" else "dueño %s no encontrado" % dueno])
	for dueno in para_otros:
		Net.hogar.mandar_excelia(String(dueno), para_otros[dueno])

	# EL PARTE DE TRABAJO (pasivas RNG y contadores de desarrollo) va por LAS MISMAS DOS VIAS que la
	# excelia y por el mismo motivo: solo la maquina del dueño tiene su PersonajeData. Se manda junto
	# a la excelia para que no puedan llegar por separado.
	var partes_otros: Dictionary = {}
	for p_ in (e.get("partes", []) as Array):
		var parte := p_ as Dictionary
		if bool(parte.get("aplicada", false)):
			continue
		var piso_e: int = int(e.get("piso", 1))
		var mio: PersonajeData = Game.grupo.pj_por_uid(String(parte.get("uid", "")))
		if mio != null:
			aplicar_parte_encargo(parte, piso_e, mio)
			parte["aplicada"] = true
			continue
		var dueno2: String = String(parte.get("dueno", ""))
		if Net.activo and Game.grupo.es_host_de_encargos() and Net.peer_de_identidad(dueno2) != 0:
			parte["piso"] = piso_e
			if not partes_otros.has(dueno2):
				partes_otros[dueno2] = []
			(partes_otros[dueno2] as Array).append(parte)
			parte["aplicada"] = true
		else:
			var otro2: PersonajeData = Game.grupo._pj_en_mundo(String(parte.get("uid", "")))
			if otro2 != null:
				aplicar_parte_encargo(parte, piso_e, otro2)
				parte["aplicada"] = true
	for dueno in partes_otros:
		Net.hogar.mandar_partes_encargo(String(dueno), partes_otros[dueno])

	_soltar_utiles(e)
	var informe: Dictionary = {
		"desenlace": int(e.get("desenlace", 0)),
		"materiales": n_mat,
		"cristales": n_cristales,
		"dinero": dinero,
		"rotos": int(e.get("rotos", 0)),
		"perdido": int(e.get("perdido", 0)),
		"perdido_desenlace": int(e.get("perdido_desenlace", 0)),
		"miembros": (e.get("miembros", []) as Array).duplicate(true),
	}
	Game.encargos.erase(e)
	return informe


# Aplica a UN personaje lo que hizo en la expedicion, mas alla de la excelia: las tiradas de pasiva
# RNG y los contadores ocultos de los desarrollos.
#
# Las pasivas se tiran UNA VEZ POR UNIDAD TRABAJADA, con la misma PASIVA_PROB de siempre: currar
# ocho horas de encargo cuenta como currar, no como un caso aparte con su propia loteria. Y el
# slayer, una vez por bicho abatido, contra una familia sacada de la tabla de spawns del piso.
#
# La llaman las DOS vias del reparto (aqui y Net.hogar._set_partes_encargo), como la excelia.
func aplicar_parte_encargo(parte: Dictionary, piso: int, pj: PersonajeData) -> void:
	if pj == null:
		return
	for grupo in (parte.get("unidades", {}) as Dictionary):
		var id: String = String(PASIVA_POR_FAENA.get(int(grupo), ""))
		if id == "":
			continue
		for i in int((parte["unidades"] as Dictionary)[grupo]):
			Game.excelia.rodar_pasiva(id, pj)
	# Cada cristal que saca es una extraccion, igual que jugando.
	for i in int(parte.get("extracciones", 0)):
		Game.excelia.rodar_pasiva("reco_extraccion", pj)
	# Slayer. Desde el rework los encargos pelean contra bichos DE VERDAD y el parte trae sus familias;
	# los partes de antes solo traen el numero y se sortea la familia con los pesos del piso.
	var suyas: Dictionary = parte.get("familias", {})
	for fam in suyas:
		for i in int(suyas[fam]):
			Game.excelia.rodar_slayer_por_familia(int(fam), pj)
	var fams: Array = familias_de_bichos_en(piso) if suyas.is_empty() else []
	if not fams.is_empty():
		var total: float = 0.0
		for f in fams:
			total += float((f as Dictionary)["peso"])
		for i in int(parte.get("bichos", 0)):
			var t: float = randf() * total
			for f in fams:
				t -= float((f as Dictionary)["peso"])
				if t <= 0.0:
					Game.excelia.rodar_slayer_por_familia(int((f as Dictionary)["familia"]), pj)
					break
	# Contadores ocultos de los desarrollos. Los de magia solo si de verdad lleva con que lanzar.
	Game.contadores.contar_dano_infligido(float(parte.get("dano_dado", 0.0)), pj)
	Game.contadores.contar_dano_recibido(float(parte.get("dano_recibido", 0.0)), pj)
	# El bloqueo ya viene calculado del parte (alli no hay golpes, solo un total por pelea), asi que
	# entra como 'bruto' con 'aplicado' a 0 y la resta lo deja tal cual.
	Game.contadores.contar_dano_bloqueado(float(parte.get("dano_bloqueado", 0.0)), 0.0, pj)
	for i in int(round(float(parte.get("esquivas", 0.0)))):
		Game.contadores.contar_esquiva(pj)
	if Game.numeros_jugador.tiene_hechizos(pj):
		for i in int(round(float(parte.get("hechizos", 0.0)))):
			Game.contadores.contar_hechizo(pj)
			Game.contadores.contar_frase_recitada(pj)
	# EL DESGASTE: lo que gastan peleando ahi abajo, con las mismas constantes que el combate. Va de una
	# vez y no golpe a golpe (serian cientos de avisos de durabilidad), y respeta las mismas reglas:
	# los puños no se gastan y cada pieza de armadura puesta pierde lo suyo por golpe encajado.
	var dados: float = float(parte.get("golpes_dados", 0.0))
	if dados > 0.0 and pj.equipped_main != null:
		Game.desgaste._desgastar_slot("main", Game.desgaste.DESGASTE_ARMA * dados, pj)
	# Y LA SECUNDARIA, que no estaba en ninguna de las dos listas y volvia INTACTA del encargo.
	#
	# Aqui se gasta tambien SI ES UN ESCUDO o una VARITA (decision del usuario, 20/09). Peleando tu, desde
	# el 09/10, tambien: el escudo al parar un golpe (desgastar_escudo) y la varita al soltar un conjuro
	# (desgastar_por_magia); y los dos se reparan en el herrero.
	if dados > 0.0 and pj.equipped_off != null:
		Game.desgaste._desgastar_slot("off", Game.desgaste.DESGASTE_ARMA * dados, pj)
	var recibidos: float = float(parte.get("golpes_recibidos", 0.0))
	if recibidos > 0.0:
		for slot in ["casco", "pecho", "manos", "pantalones", "botas"]:
			if Game.desgaste._pieza_equipada(slot, pj) != null:
				Game.desgaste._desgastar_slot(slot, Game.desgaste.DESGASTE_ARMOR * recibidos, pj)


# Repaso periodico. Se mira UNA VEZ POR MINUTO y no cada frame: comparar unos pocos enteros es
# barato, pero resolver no lo es y no hace falta la precision del frame para algo que dura horas.
# En un mundo compartido manda el HOST: si lo resolviera cada maquina, cada uno veria un botin
# distinto (la resolucion tira dados).
const SEG_TICK_ENCARGOS := 60.0
var _acum_encargos: float = 0.0

func _tick_encargos(delta: float) -> void:
	if Game.encargos.is_empty():
		return
	if Net.activo and not Net.es_host:
		return
	_acum_encargos += delta
	if _acum_encargos < SEG_TICK_ENCARGOS:
		return
	_acum_encargos = 0.0
	if repasar_encargos() > 0:
		_avisar_encargos_listos()


func _avisar_encargos_listos() -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("Han vuelto de un encargo: pásate por el hogar a recoger lo que traen.")

# Suelta las piezas del cofre marcadas para un encargo que ya no existe. Un cierre sucio (o un save
# de una version anterior) dejaria un pico bloqueado PARA SIEMPRE, sin forma de que el jugador lo
# desatasque. Se llama en cada carga: es barato y no hay excusa para no hacerlo.
func _barrer_encargos_huerfanos() -> void:
	var vivos := {}
	for e in Game.encargos:
		vivos[int((e as Dictionary).get("id", 0))] = true
	var sueltas: int = 0
	for entrada in Game.cofre_equipo:
		var d := entrada as Dictionary
		var id_e: int = int(d.get("encargo", 0))
		if id_e != 0 and not vivos.has(id_e):
			d["encargo"] = 0
			sueltas += 1
	if sueltas > 0:
		print("[encargos] %d pieza(s) del cofre estaban marcadas para encargos que ya no existen: liberadas." % sueltas)

# La pasiva de recoleccion que le toca a cada grupo que se RECOGE en un encargo. Lo de caza tira por
# la de extraccion una vez por cristal sacado (ver aplicar_parte_encargo).
const PASIVA_POR_FAENA := {
	Encargos.Grupo.MINERAL: "reco_mineria",
	Encargos.Grupo.PLANTA: "reco_herboristeria",
	Encargos.Grupo.COMIDA: "reco_herboristeria",   # la despensa se recoge con la hoz
	Encargos.Grupo.MADERA: "reco_talado",
	Encargos.Grupo.PESCADO: "reco_pesca",
}
