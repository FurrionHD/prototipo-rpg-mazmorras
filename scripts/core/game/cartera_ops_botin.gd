# ============================================================
#  cartera_ops_botin.gd  (sin class_name: lo usa cartera_ops.gd por preload)
#  LO QUE ENTRA Y SALE DE LA BOLSA POR EL MAPA, decidido por la SALA (SALA DUENA, tanda 1, 04/12): extraer un cuerpo,
#  picar/talar/segar, cobrar un pez, recoger y soltar. El jugador dice COMO le salio el minijuego; la sala mira que ese
#  cuerpo, veta o pez sea suyo AHORA MISMO (los candados de siempre) y que es lo que da, en SU copia del piso.
#  Net.cartera.peticionario = quien lo pide. Mismas respuestas que cartera_ops.gd; "no_es_tuyo" = ya no lo tenias cogido.
# ============================================================
extends RefCounted

const _Cuerpo := preload("res://scripts/core/game/botin_cuerpo.gd")
const _R := preload("res://scripts/core/game/cartera_datos.gd")
const SOLTAR_LEJOS := 240.0   # lo mas lejos de tu cuerpo que puede caer lo que sueltas (con margen para el retraso)


# [id de red del cuerpo, calidad que saco, modificadores]
static func extraer(a: Array) -> Dictionary:
	var id: int = _R.entero(a, 0, 1, 0x7fffffff)
	var cal: int = _R.entero(a, 1, 0, Cristal.Calidad.ROTO)
	var quien: int = Net.cartera.peticionario
	if id < 0 or cal < 0 or a.size() < 3 or not (a[2] is Dictionary):
		return _R.no("datos")
	var reg: Dictionary = Net.enemigos._enemigos.get(id, {})
	var cuerpo = reg.get("nodo")
	if quien == 0 or int(Net.extraccion._extrayendo.get(id, 0)) != quien or not is_instance_valid(cuerpo) \
			or cuerpo.extracted or cuerpo.data == null:
		return _R.no("no_es_tuyo")
	var n: int = _Cuerpo.extraer(cuerpo, cal, _Cuerpo.limpiar(a[2], _pasiva("reco_extraccion")),
		String(reg.get("lugar", "")))
	Net.extraccion._consumir_cadaver(id)
	return _R.si(n)


# [celda, piso, calidad que saco]
static func recolectar(a: Array) -> Dictionary:
	var piso: int = _R.entero(a, 1, 1, 9999)
	var cal: int = _R.entero(a, 2, 0, MaterialItem.Calidad.ROTO)
	var quien: int = Net.cartera.peticionario
	if piso < 0 or cal < 0 or not (a[0] is Vector2i):
		return _R.no("datos")
	var celda: Vector2i = a[0]
	if quien == 0 or int(Net.recoleccion._vetas_ocupadas.get(Net.recoleccion._sitio(piso, celda), 0)) != quien:
		return _R.no("no_es_tuyo")
	var nodo: Node = null
	var pv: PisoVivo = Net.recoleccion._piso_vivo_de(piso)
	for n in (pv.nodos(&"recolectable") if pv != null else []):
		if is_instance_valid(n) and n.celda == celda and not n.agotado:
			nodo = n
			break
	if nodo == null or nodo.material_data == null:
		return _R.no("no_es_tuyo")
	var item := MaterialItem.crear(nodo.material_data, cal as MaterialItem.Calidad)
	var retraso: float = Game.recolectar.RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0
	if not item.se_pierde():
		embolsar_recogido(item, _pasiva(pasiva_de(nodo)))
	Net.recoleccion._registrar_agotado(celda, piso, retraso)
	return _R.si()


static func pasiva_de(nodo: Node) -> String:
	return "reco_mineria" if nodo.es_veta() else ("reco_talado" if nodo.es_madera() else "reco_herboristeria")


# La pieza, y con la pasiva del oficio OTRA: de la misma calidad, o PURA a veces si la tuya salio perfecta (INTACTO). La
# tuya nunca sube: la que te has ganado con la mano es tuya tal cual.
static func embolsar_recogido(item: MaterialItem, pasiva: bool) -> void:
	Game.bolsa_pesca.guardar_material(item)
	Game.materiales_taller.descubrir(item.data)
	Game.recolectar._aviso_recogida(item.nombre(), 1, item.calidad_texto())
	if not pasiva:
		return
	var cal: int = int(item.calidad)
	if cal == MaterialItem.Calidad.INTACTO and randf() < Game.recolectar.PASIVA_RECO_PURO:
		cal = MaterialItem.Calidad.PURO
		Game.recolectar._aviso_recogida(item.nombre(), 1, "¡PURO!")
	Game.bolsa_pesca.guardar_material(MaterialItem.crear(item.data, cal as MaterialItem.Calidad))


# [numero del pez, ruta del cebo puesto ("" = a pelo)]. res = true si con este se acabo el cebo.
static func pescar(a: Array) -> Dictionary:
	if a.size() < 2 or not (a[0] is int) or not (a[1] is String):
		return _R.no("datos")
	var quien: int = Net.cartera.peticionario
	var charco: Node = Net.pesca._charco_de(_lugar(quien))
	var i: int = charco.pesca_red._idx_por_nonce(a[0]) if charco != null else -1
	if quien == 0 or i < 0 or int(charco._peces[i].get("de", 0)) != quien:
		return _R.no("no_es_tuyo")
	var data: MaterialData = charco._peces[i]["data"]
	var cm: float = float(charco._peces[i]["cm"])
	charco.resolver_pez_remoto(quien, a[0], true)   # fuera del agua y del banco
	Game.recolectar._embolsar_pez(data, cm)
	if _pasiva("reco_pesca"):   # la de mas se sortea entera: puede salir mas grande que la que acabas de sacar
		Game.recolectar._embolsar_pez(data, data.talla_desde(MaterialData.tirada_talla()))
	# (06/12) EL CEBO QUE GASTA ES EL QUE TIENE APUNTADO LA SALA (consumo.poner_cebo), no el que diga su juego: con "a pelo"
	# se ahorraba el gasto. a[1] se sigue mandando (juegos viejos), pero no se mira.
	var cebo: Resource = Game.cebo_activo
	if cebo is ConsumableData and (cebo as ConsumableData).es_cebo() and randf() < Game.consumo.CEBO_GASTO \
			and Game.consumo.gastar_consumible(cebo):
		return _R.si(int(Game.consumables.get(cebo, 0)) <= 0)
	return _R.si(false)


# SOLO LA SALA (net_suelo._resolver_recogida): lo que acabas de ganar del suelo. [el drop como viaja por la red]
static func embolsar(a: Array) -> Dictionary:
	var item: Resource = Net.suelo._item_de_dict(a[0])
	if item == null:
		return _R.no("datos")
	Game.al_suelo.embolsar(item, int(a[0].get("n", 1)))
	return _R.si()


# [la cosa como viaja por la red, cuantas, donde cae, delante]. Cae en TU sitio y cerca de ti, se diga lo que se diga.
static func soltar(a: Array) -> Dictionary:
	var n: int = _R.entero(a, 1, 1, 9999)
	if n < 0 or a.size() < 4 or not (a[0] is Dictionary) or not (a[2] is Vector2) or not (a[2] as Vector2).is_finite():
		return _R.no("datos")
	var modelo: Resource = Net.suelo._item_de_dict(a[0])
	var quien: int = Net.cartera.peticionario
	var lugar: String = _lugar(quien)
	if modelo == null or lugar == "":
		return _R.no("datos")
	var pos: Vector2 = a[2]
	var cuerpo = Net.pesca.cuerpo_de(quien)
	if cuerpo != null and cuerpo.global_position.distance_to(pos) > SOLTAR_LEJOS:
		pos = cuerpo.global_position
	var sueltas: int = Game.al_suelo.soltar_desde(modelo, n, pos, 6.0 if bool(a[3]) else 18.0, lugar)
	return _R.si(sueltas) if sueltas > 0 else _R.no("no_tienes")


# EL FAROLILLO: se ha acabado el trozo y prende el siguiente. res = lo que dura, en segundos.
static func prender(_a: Array) -> Dictionary:
	return _R.si(Game.lampara_llama) if Game.utiles.prender_de_la_carbonera() else _R.no("no_tienes")


# SOLO LA SALA (net_pisos._pedir_muerte): lo que se queda abajo al caer. a = [fraccion] (sin ella, la normal; en las
# ruinas, todo: net_ruinas.fraccion_de).
static func perder_botin(a: Array) -> Dictionary:
	return _R.si(Game.muerte.perder_botin_por_muerte(float(a[0]) if a.size() > 0 else Game.muerte.MUERTE_PERDIDA))


# SOLO LA SALA: la municion que quitaste cargando otra encima, al acabar la pelea. [[ruta, calidad], ...]
static func devolver_municion(a: Array) -> Dictionary:
	var lista: Array = []
	for par in a:
		lista.append([load(String(par[0])) as MunicionData, int(par[1])])
	Game.consumo.devolver_municion_a_bolsa(lista)
	return _R.si()


# EL COFRE DE POCIONES DEL HOGAR (del mundo). [ruta, cuantas]
static func meter_cofre(a: Array) -> Dictionary:
	var c: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, 9999)
	if not (c is ConsumableData) or n < 0:
		return _R.no("datos")
	var quita: int = Game.consumo.quitar_consumible(c, n)
	if quita <= 0:
		return _R.no("no_tienes")
	Net.hogar._apuntar_consumible(c.resource_path, quita)
	return _R.si(quita)


# [ruta, cuantas, venderlas]. Vender NO pasa por la bolsa: add_consumable descarta tochos leidos y copias de mas, y lo
# que sale del cofre se cobra entero. res = lo cobrado (0 si no se vende).
static func sacar_cofre(a: Array) -> Dictionary:
	var c: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, 9999)
	if not (c is ConsumableData) or n < 0 or a.size() < 3:
		return _R.no("datos")
	var ruta: String = c.resource_path
	var da: int = mini(int(Game.cofre_consumibles.get(ruta, 0)), n)
	if da <= 0:
		return _R.no("no_tienes")
	if int(Game.cofre_consumibles[ruta]) == da:
		Game.cofre_consumibles.erase(ruta)
	else:
		Game.cofre_consumibles[ruta] = int(Game.cofre_consumibles[ruta]) - da
	Net.hogar._difundir_cofre_consumibles()
	if not bool(a[2]):
		Game.consumo.add_consumable(c, da)
		return _R.si(0)
	var cobrado: int = Game.tienda.precio_venta_consumible(c) * da
	Game.tienda.ingresar(cobrado)
	return _R.si(cobrado)


static func _lugar(peer: int) -> String:
	return String(Net._peers.get(peer, {}).get("lugar", ""))


# ¿Tiene esa pasiva el que va EN CABEZA del que pide? En su ficha de la sala. Si no, tira por conseguirla (se revela en el altar).
static func _pasiva(id: String) -> bool:
	var p: PersonajeData = Net.cartera.lider_de(Net.cartera.peticionario)
	if p == null:
		return false
	if Game.excelia.tiene_pasiva(id, p):
		return true
	Game.excelia.rodar_pasiva(id, p)
	return false
