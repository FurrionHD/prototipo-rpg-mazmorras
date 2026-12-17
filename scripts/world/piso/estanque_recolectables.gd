# ============================================================
# ESTANQUE Y RECOLECTABLES: sala central, el estanque, pasillos, rondas, vetas, salas y el material de cada sitio
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


var _reco_script: GDScript = preload("res://scripts/world/resource_node.gd")
var _fishing_script: GDScript = preload("res://scripts/world/fishing_spot.gd")
# Tamaño del charco EN CELDAS. Fijo a proposito (no escala con el piso): el minijuego se juega
# contra el charco, y un charco de tamaño variable cambiaria el tiempo que tardan los peces en
# cruzarlo de un piso a otro sin que nadie lo haya decidido.
const ESTANQUE_CELDAS := Vector2i(9, 6)   # (07/12, el jefe: "el lago muy pequeño para lo que dijimos"; era 5x4. OJO: el ritmo de la pesca)
# EL LAGO, aparte de _celdas_agua aunque este dentro de ella: `agua` es lo que se PINTA (y ahi el
# lago y el riachuelo son lo mismo), `lago` es donde se PESCA. Ver Decorado.
var _celdas_lago: Dictionary = {}
var _celdas_hondo: Dictionary = {}
var _lago_d1: Dictionary = {}


# La sala mas CENTRADA del mapa. El boss no se esconde en un rincon: se planta en medio y hay
# que pasar por encima de el.
func _sala_central() -> Rect2i:
	var mejor := Rect2i()
	var best_d: float = INF
	var centro_mapa := Vector2(float(_piso.gen.ancho), float(_piso.gen.alto)) * 0.5
	for s in _piso.gen.salas:
		var d: float = centro_mapa.distance_to(Vector2(s.get_center()))
		if d < best_d:
			best_d = d
			mejor = s
	return mejor


# ------------------------------------------------------------
#  ESTANQUE: la sala con el charco de pescar. UNO por piso.
# ------------------------------------------------------------
#  Se elige con RNG PROPIO (sembrado aparte, como los recolectables) para que cambiar esto no
#  altere el trazado del piso ni la colocacion de las vetas. Determinista: el mismo piso pone el
#  charco en la misma sala, siempre, y el invitado lo calcula igual sin que viaje por la red.
#
#  "Uno por piso, SIEMPRE" vive entero AQUI: el dia que quiera que sea probabilistico, o que solo
#  aparezca a partir del piso N, es esta funcion y nada mas.
# (07/12, el jefe) ¿TIENE LAGO el piso 'piso'? Con 'prob' de la semilla del mundo ('base') y NUNCA EN DOS SEGUIDOS: se mira
# piso a piso desde el 1 (cada uno sabe si el de arriba lo tuvo sin que nada viaje por la red: todos ven lo mismo).
static func hay_lago(base: int, piso: int, prob: float) -> bool:
	var antes: bool = false
	var ahora: bool = false
	for n in range(1, maxi(piso, 1) + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = base + n * 7919 + 3141
		ahora = not antes and rng.randf() < prob
		antes = ahora
	return ahora


func _elegir_estanque() -> void:
	if _piso.gen == null or _piso.gen.salas.is_empty():
		return
	var base: int = _piso.geometria._semilla_del_piso() - _piso._numero() * 7919
	if not hay_lago(base, _piso._numero(), float(_piso.lago_prob)):
		print("[mazmorra] piso ", _piso._piso_construido, ": este piso no tiene lago (", int(_piso.lago_prob * 100.0), " %, nunca dos seguidos)")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _piso.geometria._semilla_del_piso() + 2027

	# Ni la boca, ni la del fondo (escalera/salida), ni la del jefe. Las tres tienen ya su papel y
	# meterles un charco encima solo estorba.
	var entrada: Rect2i = _piso.gen.salas[0]
	var escalera: Rect2i = _piso.zonas_piso._sala_mas_lejana(entrada)
	var candidatas: Array[Rect2i] = []
	for s in _piso.gen.salas:
		if s == entrada or s == escalera:
			continue
		if _piso.gen.zona_en(s.get_center()) == _piso._sala_boss:
			continue
		# Que quepa el charco con un anillo de suelo alrededor: si no, se pesca desde dentro del agua.
		if s.size.x < ESTANQUE_CELDAS.x + 4 or s.size.y < ESTANQUE_CELDAS.y + 4:
			continue
		candidatas.append(s)
	if candidatas.is_empty():
		print("[mazmorra] piso ", _piso._piso_construido, ": sin sala para el estanque")
		return

	var sala: Rect2i = candidatas[rng.randi_range(0, candidatas.size() - 1)]
	_piso._zona_estanque = _piso.gen.zona_en(sala.get_center())
	_piso._celda_estanque = sala.get_center()


# El charco, ya con el arbol montado (lo llama _colocar_recolectables, que va diferido por el mismo
# motivo). Marca sus celdas como ocupadas para que no le brote una veta dentro.
func _crear_estanque() -> void:
	if _piso._zona_estanque < 0 or _piso._celda_estanque == Vector2i.MAX or _piso.tabla_peces == null:
		return
	var mitad := Vector2i(ESTANQUE_CELDAS.x / 2, ESTANQUE_CELDAS.y / 2)
	for dx in range(ESTANQUE_CELDAS.x):
		for dy in range(ESTANQUE_CELDAS.y):
			_piso.salon_jefe._ocupada[_piso._celda_estanque - mitad + Vector2i(dx, dy)] = true

	var n: Node2D = _fishing_script.new()
	n.celda = _piso._celda_estanque
	n.tam_celdas = ESTANQUE_CELDAS
	# LA FORMA DEL AGUA, que ya no es el rectangulo: el charco la necesita para saber donde puede
	# caer el corcho y por donde nadan los peces. La reserva de _ocupada de arriba SI se queda con
	# el rectangulo entero -- reservar de mas no rompe nada y evita que una veta caiga en una cala
	# seca de dos celdas donde luego no cabe.
	n.celdas = _celdas_lago
	n.celdas_hondas = _celdas_hondo
	n.campo_agua = _piso.get_meta("campo_agua", null)   # (08/12) que los peces no naden fuera del agua que se ve
	n.tabla = _piso.tabla_peces
	n.position = _piso.gen.centro_px(_piso._celda_estanque)
	# Cuelga del PADRE (Main) y no del piso: el piso va a z_index -1 y el agua tiene que verse por
	# encima del suelo, igual que las vetas.
	_piso.get_parent().add_child(n)
	print("[mazmorra] estanque en la zona ", _piso._zona_estanque, " (celda ", _piso._celda_estanque, ")")


# ¿Esta celda es agua (o su orilla inmediata)? La consulta el MERODEO de los bichos
# (Enemy.manada._pick_wander_target) para no elegir un destino dentro del charco.
#
# El agua ya tiene colision, asi que fisicamente no entran; el problema era que SI la elegian como
# destino, se quedaban empujando contra el borde hasta que saltaba el anti-atasco y los teletransportaba
# a casa. Desde fuera parecia que el bicho se metia en el estanque. Ahora ni lo intentan.
#
# El MARGEN de 1 celda es a proposito: sin el, el destino cae justo pegado al agua y el bicho acaba
# igualmente rozandola. Y esto NO lo mira _chase(): el que te persigue entra detras de ti.
#
# Ya NO es un rectangulo: el lago tiene forma, asi que la pregunta se le hace a sus celdas de
# verdad. El margen de 1 va por _lago_d1, precalculado en _decorar, porque esto lo consulta cada
# bicho del piso cada vez que elige a donde ir.
func celda_en_estanque(celda: Vector2i, margen: int = 1) -> bool:
	if _celdas_lago.is_empty():
		return false
	if margen <= 0:
		return _celdas_lago.has(celda)
	if margen == 1:
		return _lago_d1.has(celda)
	return Decorado._dilatar(_celdas_lago, margen).has(celda)


# ------------------------------------------------------------
#  RECOLECTABLES: vetas (pico/Fuerza) y plantas (hoz/Destreza).
#  DETERMINISTAS: el mismo piso pone siempre las mismas vetas, del mismo material y en la
#  misma celda. Por eso la memoria del piso solo tiene que recordar cuales YA PICASTE
#  (_agotados) y no la lista entera: lo demas se rehace igual desde la semilla.
# ------------------------------------------------------------
func _colocar_recolectables() -> void:
	if _piso.gen == null or _piso.gen.salas.is_empty():
		return
	# RNG propio, sembrado aparte del generador: asi tocar la colocacion de las vetas no
	# cambia el TRAZADO del piso (que ya esta hecho y no se toca).
	var rng := RandomNumberGenerator.new()
	rng.seed = _piso.geometria._semilla_del_piso() + 1013
	# El piso se rehace: ni las celdas ocupadas ni los sitios del piso viejo valen.
	_piso.salon_jefe._ocupada.clear()
	_piso._sitios.clear()

	# El charco PRIMERO: reserva sus celdas en _ocupada antes de que nadie reparta vetas.
	_crear_estanque()
	# Y el CAUCE igual: por el riachuelo corre agua, asi que ahi no crece un arbol ni asoma una
	# veta. Sin esto salian matas y troncos plantados en mitad de la corriente.
	# No gasta ni una tirada del rng, asi que no le corre el sitio a nada de lo de abajo.
	for c in _piso.avisos_piso._celdas_agua:
		_piso.salon_jefe._ocupada[c] = true
	for c in _piso.avisos_piso._celdas_sumidero:
		_piso.salon_jefe._ocupada[c] = true

	# (08/12, el jefe: "las plantas de grietas en el suelo de PIEDRA") nunca sobre el musgo: mientras se reparten,
	# sus celdas cuentan como cogidas (y luego se sueltan para lo demas)
	var tapado: Array = []
	for c in _piso.geometria._celdas_musgo:
		if not _piso.salon_jefe._ocupada.has(c):
			_piso.salon_jefe._ocupada[c] = true
			tapado.append(c)
	var plantas: int = _colocar_en_pasillos(rng, _piso.tabla_plantas, _piso.max_plantas_piso, 1, true, true)
	for c in tapado:
		_piso.salon_jefe._ocupada.erase(c)
	# (08/12, el jefe) la MADERA, en bosquecillos sobre su tierra, no suelta por los pasillos (piso/bosquecillos.gd)
	var maderas: int = await _TBosques.colocar(self, _piso, rng)
	var vetas: int = _colocar_vetas(rng)
	# La DESPENSA va la ULTIMA, y el orden importa por DOS razones:
	#   1) es la que sobra: si el piso se queda sin celdas junto a pared, que la que falte sea una
	#      cebolla y no el mineral;
	#   2) TODAS estas tiradas salen del MISMO rng, asi que meterla en medio le habria corrido el
	#      sitio a las vetas de las partidas que YA EXISTEN. Puesta al final, el piso de siempre
	#      sigue siendo el piso de siempre y esto solo AÑADE (comprobado celda a celda contra la
	#      version anterior en los pisos 1, 3 y 5).
	# Quien meta un recolectable nuevo, que lo ponga detras de este por lo mismo.
	var sal: int = _colocar_en_salas(rng, _piso.tabla_sal, 3,
		rng.randi_range(_piso.sal_min_piso, _piso.sal_max_piso), 1, 1)
	var silvestres: int = _colocar_en_pasillos(rng, _piso.tabla_silvestres,
		rng.randi_range(_piso.silvestres_min_piso, _piso.silvestres_max_piso), 4, false)
	# EL CARBON, EL ULTIMO DE TODOS. No es preferencia estetica: todas estas tiradas salen del
	# MISMO rng, asi que meterlo en medio le habria corrido el sitio a las vetas (y a la sal) de
	# las partidas que YA EXISTEN. Puesto al final, el piso de siempre sigue siendo el de siempre
	# y esto solo AÑADE. Quien meta un recolectable nuevo, que lo ponga detras de este.
	var carbon: int = _colocar_en_salas(rng, _piso.tabla_carbon, 5,
		rng.randi_range(_piso.carbon_min_piso, _piso.carbon_max_piso), 1, 1)
	print("[mazmorra] recolectables: ", vetas, " vetas, ", plantas, " plantas y ",
		maderas, " enredaderas (", _piso._agotados.size(), " ya recolectadas)")
	print("[mazmorra] despensa: ", sal, " de sal y ", silvestres, " silvestres")
	print("[mazmorra] carbon: ", carbon, " vetas")
	await _TAmbiente.pintar(_piso)   # (08/12) y la ambientacion, ya con el musgo y lo cogido (piso/ambiente.gd)
	await preload("res://scripts/world/piso/a_trozos.gd").pausa()
	preload("res://scripts/world/piso/ruinas_ambiente.gd").pintar(_piso)   # (09/12) y la de las ruinas
	if _piso.tabla_vetas != null:
		print("[mazmorra] vetas del piso: ", _piso.tabla_vetas.resumen(_piso._numero()))
	if _piso.tabla_plantas != null:
		print("[mazmorra] plantas del piso: ", _piso.tabla_plantas.resumen(_piso._numero()))
	if _piso.tabla_maderas != null:
		print("[mazmorra] maderas del piso: ", _piso.tabla_maderas.resumen(_piso._numero()))
	if _piso.tabla_silvestres != null:
		print("[mazmorra] silvestres del piso: ", _piso.tabla_silvestres.resumen(_piso._numero()))


# PLANTAS y ENREDADERAS: en los PASILLOS. Es el botin del transito: los pisas yendo a
# cualquier parte. El TOPE del piso manda sobre el reparto: se van llenando pasillos hasta
# agotarlo. Las dos cosas se reparten igual (y _ocupada impide que caigan en la misma celda),
# asi que comparten funcion: lo unico que cambia es la tabla, el tope y el tipo de nodo.
#
# OJO: lo que cuenta contra el tope son los SITIOS (los huecos que el piso tiene), no los
# nodos que acaban naciendo. Si contara solo los nacidos, cada planta que ya recolectaste
# liberaria su cupo y brotaria OTRA en el siguiente hueco: volver a un piso lo repoblaria de
# plantas nuevas y recolectar no serviria de nada.
#
# 'escalar' = si el tope crece con el AREA del piso. Lo de siempre (plantas y enredaderas) si: son
# densidad, y un piso el doble de grande tiene que dar el doble. La despensa NO: su tope es un cupo
# contado (2-3 silvestres y punto), y escalarlo lo convertiria en seis en un piso grande.
func _colocar_en_pasillos(rng: RandomNumberGenerator, tabla: MaterialTable,
		tope_base: int, tipo: int, escalar: bool = true, abierto: bool = false) -> int:
	if tabla == null:
		return 0
	var tope: int = _piso.escala_piso.escalar_con_el_piso(tope_base) if escalar else tope_base
	var zonas: Array = []
	var cupos: Array = []
	for i in range(_piso.gen.zonas.size()):
		var z: Dictionary = _piso.gen.zonas[i]
		if z["tipo"] != "pasillo":
			continue
		zonas.append(i)
		cupos.append(clampi((z["celdas"] as Array).size() / maxi(1, _piso.celdas_por_planta), 0, _piso.max_plantas_pasillo))
	return _repartir_por_rondas(rng, zonas, cupos, tope, tipo, abierto)


# EL REPARTO POR RONDAS, para que el tope del piso llegue a TODO el mapa. Antes se llenaba cada zona
# hasta su cupo, en orden, y se cortaba al agotar el tope: los pasillos se crean de izquierda a derecha
# (ver DungeonGenerator._trazar_pasillos), asi que los de la izquierda se lo comian todo y el centro y
# la derecha se quedaban sin nada (lo vio el usuario en el mapa del piso 7).
#
# Ahora las zonas se BARAJAN y en cada ronda recibe UNO cada zona a la que aun le quede cupo: primero
# uno en cada sitio, luego el segundo... hasta el tope. 'zonas' = indices de gen.zonas, 'cupos' = cuantos
# caben como mucho en cada una (en paralelo).
func _repartir_por_rondas(rng: RandomNumberGenerator, zonas: Array, cupos: Array, tope: int,
		tipo: int, abierto: bool = false) -> int:
	var orden: Array = range(zonas.size())
	for i in range(orden.size() - 1, 0, -1):   # Fisher-Yates con el rng del piso: determinista
		var j: int = rng.randi_range(0, i)
		var tmp = orden[i]
		orden[i] = orden[j]
		orden[j] = tmp
	var cupo_max: int = 0
	for n in cupos:
		cupo_max = maxi(cupo_max, int(n))
	var llenas: Dictionary = {}   # zonas sin celda libre junto a pared: no se vuelven a mirar
	var sitios: int = 0
	var puestas: int = 0
	for ronda in range(cupo_max):
		for k in orden:
			if sitios >= tope:
				return puestas
			if int(cupos[k]) <= ronda or llenas.has(k):
				continue
			var celdas_z: Array = _piso.gen.zonas[int(zonas[k])]["celdas"]
			# (08/12) las PLANTAS salen de una grieta EN EL SUELO: celda con suelo alrededor, no pegada a la pared
			var c: Vector2i = _celda_abierta(celdas_z, rng) if abierto else _piso.salon_jefe._celda_junto_a_pared(celdas_z, rng)
			if c == Vector2i.MAX:
				llenas[k] = true
				continue
			sitios += 1
			if _crear_recolectable(tipo, c):
				puestas += 1
	return puestas


# Una celda de 'celdas' con sus 8 vecinas de suelo y sin coger (la apunta como cogida); MAX si no la encuentra.
func _celda_abierta(celdas: Array, rng: RandomNumberGenerator) -> Vector2i:
	if celdas.is_empty():
		return Vector2i.MAX
	for _i in 24:
		var c: Vector2i = celdas[rng.randi_range(0, celdas.size() - 1)]
		if _piso.salon_jefe._ocupada.has(c):
			continue
		var vale: bool = true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if _piso.gen.es_solido(c + Vector2i(dx, dy)):
					vale = false
		if vale:
			_piso.salon_jefe._ocupada[c] = true
			return c
	return Vector2i.MAX


# VETAS: en las salas MAS LEJANAS, y NUNCA en la de entrada ni en la de la escalera de
# bajar. Picar tiene que costarte meterte en la mazmorra; si la veta estuviera en la boca
# del piso, farmear mineral seria entrar, picar y salir, sin cruzarte con nada.
func _colocar_vetas(rng: RandomNumberGenerator) -> int:
	return _colocar_en_salas(rng, _piso.tabla_vetas, 0, _piso.escala_piso.escalar_con_el_piso(_piso.max_vetas_piso),
		_piso.vetas_min_sala, _piso.vetas_max_sala)


# El reparto EN SALAS, que comparten las vetas y la sal (las dos son roca y las dos tienen que
# quedar hondas). Lo unico que cambia entre las dos es la tabla, el tipo de nodo, el tope y cuantas
# caben por sala; el criterio de QUE salas y en que orden es el mismo, y por eso vive en un sitio.
#
# El TOPE llega ya resuelto: las vetas lo escalan con el area del piso y la sal no (ver los @export
# de la despensa). Que lo decida quien llama y no esta funcion.
func _colocar_en_salas(rng: RandomNumberGenerator, tabla: MaterialTable, tipo: int,
		tope: int, min_sala: int, max_sala: int) -> int:
	if tabla == null or tope <= 0:
		return 0
	var entrada: Rect2i = _piso.gen.salas[0]
	var escalera: Rect2i = _piso.zonas_piso._sala_mas_lejana(entrada)

	# TODAS las salas menos las dos seguras (la boca y la de la bajada). Antes solo la MITAD MAS LEJANA
	# de la entrada, y con eso la roca caia siempre en el mismo lado del mapa -- y encima el lado de las
	# plantas, que tambien se amontonaban ahi (ver _repartir_por_rondas). Picar sigue costando meterse:
	# en la sala de entrada no hay nada.
	var zonas: Array = []
	var cupos: Array = []
	for s in _piso.gen.salas:
		if s == entrada or s == escalera:
			continue
		var idx: int = _piso.gen.zona_en(s.get_center())
		if idx < 0:
			continue
		zonas.append(idx)
		cupos.append(rng.randi_range(min_sala, max_sala))
	if zonas.is_empty():
		return 0
	# Igual que con las plantas: lo que se cuenta contra el tope son los SITIOS, no las vetas
	# que nacen. Si no, una veta ya picada dejaria su hueco libre para otra mas alla.
	return _repartir_por_rondas(rng, zonas, cupos, tope, tipo)


# Instancia un recolectable (ver ResourceNode.Tipo: 0 veta, 1 planta, 2 madera, 3 sal, 4 huerto).
# Devuelve false si esa celda
# esta agotada y AUN NO le toca reaparecer (respawn por tiempo), o si la tabla no tiene nada
# para esta profundidad.
func _crear_recolectable(tipo: int, celda: Vector2i) -> bool:
	# El SITIO queda apuntado nazca o no el nodo: es lo que permite que una celda picada vuelva a
	# brotar EN VIVO mas tarde (revivir_celda). Se guarda la TABLA, no el material ya elegido,
	# porque el material se vuelve a tirar en cada respawn (ver _material_del_sitio).
	_piso._sitios[celda] = {"tipo": tipo}
	# MULTIJUGADOR: lo agotado en ESTA expedicion no vuelve a nacer al reconstruir el piso
	# (p. ej. al bajar y volver a subir): el sello de sesion vive en Net, no en mi save.
	if Net.recoleccion.celda_agotada_sesion(celda, _piso._piso_construido):
		return false
	# ¿Agotada? Reaparece cuando han pasado RESPAWN_SEGUNDOS de RELOJ DE PARED desde que la picaste.
	# le toca, se limpia el sello y nace como nueva; si no, no nace todavia.
	if _piso._agotados.has(celda):
		if Game.reloj_pisos.reloj_mundo() - float(_piso._agotados[celda]) < Game.recolectar.RESPAWN_SEGUNDOS:
			return false
		_olvidar_agotado(celda)
	var m: MaterialData = _material_del_sitio(celda, _nonce_del_sitio(celda))
	if m == null:
		return false
	_instanciar_nodo(tipo, celda, m, false)
	return true


# El nonce del brote VIVO de este sitio: el de la sesion (el mundo es de la sala). 0 = nunca ha rebrotado,
# sale lo que puso la epoca.
func _nonce_del_sitio(celda: Vector2i) -> int:
	return Net.recoleccion.nonce_celda_sesion(celda, _piso._piso_construido)


# QUE material sale en esta celda, AHORA. No se guarda: se deriva.
#
# Antes el material era DETERMINISTA POR CELDA (salia de la semilla del piso), asi que una veta que
# te toco de cobre veteado lo seria para siempre, en todas las bajadas. Con los sub-tiers eso
# convierte la mezcla del piso en una loteria de una sola tirada: si tu piso 4 salio con mal
# reparto, te lo comes toda la partida. Asi que se paso a tirar de verdad en cada nacimiento.
#
# Y ESO ROMPIO EL MULTIJUGADOR (29/07): la tirada iba al randf() GLOBAL, o sea que cada maquina
# sacaba la suya y dos jugadores veian materiales DISTINTOS en la misma veta (uno cobre normal, otro
# veteado). Peor todavia: al picarla cada uno DESCUBRIA su sub-tier, y por ahi se colaban en el
# herrero del invitado metales que en el mundo del host no habian salido nunca.
#
# La solucion se queda con las dos cosas: la tirada es de verdad (cada nacimiento vuelve a rodar)
# pero SEMBRADA, con la semilla del piso —que en multi es la del host— + la celda + un 'nonce' que
# identifica ESTE nacimiento. Al construir el piso el nonce es 0 en todas las maquinas; al revivir,
# el host manda el suyo por RPC (ver Net.recoleccion._revivir_celda). Mismos tres numeros = mismo material, sin
# necesidad de transportar la ruta del .tres ni de mantener una tabla sincronizada.
#
# Lo que sigue saliendo de la semilla a secas es DONDE hay sitios de recoleccion (la forma del piso).
#
# Y AUN ASI SEGUIA SIENDO ETERNO (16/08): al CONSTRUIR el piso el nonce valia 0 en todas las
# bajadas, asi que una celda daba el mismo material y el mismo sub-tier durante toda la partida —
# la "tirada de verdad" solo pasaba en los respawns en caliente. Se arregla por los dos lados:
#   - la EPOCA (Game.reloj_pisos.epoca_actual) entra en la semilla: cada expedicion nueva rebaraja el piso entero;
#   - el nonce del ultimo brote se GUARDA (Net.recoleccion, nonce_celda_sesion), asi que dentro de una expedicion bajar y
#     volver a subir encuentra lo mismo, pero lo que rebrote puede traer otro sub-tier.
func _material_del_sitio(celda: Vector2i, nonce: int = 0) -> MaterialData:
	var tabla: MaterialTable = _tabla_de_tipo(int((_piso._sitios.get(celda, {}) as Dictionary).get("tipo", -1)))
	if tabla == null:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_piso.geometria._semilla_del_piso(), Game.reloj_pisos.epoca_actual(), celda.x, celda.y, nonce])
	return tabla.elegir(_piso._numero(), rng)


func _tabla_de_tipo(tipo: int) -> MaterialTable:
	match tipo:
		0: return _piso.tabla_vetas
		1: return _piso.tabla_plantas
		2: return _piso.tabla_maderas
		3: return _piso.tabla_sal
		4: return _piso.tabla_silvestres
		5: return _piso.tabla_carbon
	return null


# Planta el nodo en el mundo. Separado de _crear_recolectable porque lo llaman DOS sitios: la
# generacion del piso y el respawn en vivo. 'brotando' = aparece con un fundido (si naciera de
# golpe delante del jugador cantaria mucho); al generar el piso no hace falta.
const _TMena := preload("res://scripts/world/mena_aspecto.gd")
const _TDespensa := preload("res://scripts/world/despensa_aspecto.gd")
const _TBosques := preload("res://scripts/world/piso/bosquecillos.gd")
const _TAmbiente := preload("res://scripts/world/piso/ambiente.gd")


func _instanciar_nodo(tipo: int, celda: Vector2i, m: MaterialData, brotando: bool) -> void:
	var nodo = _reco_script.new()   # sin tipar: asi GDScript deja escribirle lo suyo
	nodo.tipo = tipo
	nodo.material_data = m
	nodo.celda = celda
	nodo.brotando = brotando
	if tipo == 1:   # (08/12) la planta, de su grieta en la piedra de SU tramo (scripts/world/planta_aspecto.gd)
		nodo.set_meta("tramo", TerrenoSprites.tramo_de(_piso._piso_estilo()))
	if tipo == 0 or tipo == 5:   # (08/12) la veta y el carbon salen de SU pared (scripts/world/mena_aspecto.gd)
		nodo.mena = _TMena.preparar(_piso.gen, celda, _piso._piso_estilo())
		if tipo == 5:
			nodo.mena["metal"] = "carbon"
	if tipo == 3 or tipo == 4:   # (08/12) la sal y los silvestres: los de pared, pegados como una veta (despensa_aspecto.gd)
		nodo.set_meta("tramo", TerrenoSprites.tramo_de(_piso._piso_estilo()))
		# todos miran de que lado esta la pared: los de pared para pegarse a ella y los del suelo para apartarse
		nodo.mena = _TMena.preparar(_piso.gen, celda, _piso._piso_estilo())
	# Cuelgan del PADRE del piso (junto al jugador), no del piso: si no, heredan su z_index
	# de -1 y se dibujan por debajo del suelo.
	var mundo: Node = _piso.get_parent()
	if mundo == null:
		mundo = _piso
	# (08/12, el jefe: "problema con este arbol y su ordenacion") los ARBOLES, en un contenedor que los ordena por su pie:
	# el de mas abajo se pinta delante (si no, iban en el orden en que nacian y uno de atras tapaba al de delante).
	if tipo == 2:
		var bosque: Node = mundo.get_node_or_null("ArbolesOrdenados")
		if bosque == null:
			bosque = Node2D.new()
			bosque.name = "ArbolesOrdenados"
			(bosque as Node2D).y_sort_enabled = true
			mundo.add_child(bosque)
		mundo = bosque
	mundo.add_child(nodo)
	nodo.global_position = _piso.gen.centro_px(celda)


# Borra el sello de una celda agotada.
func _olvidar_agotado(celda: Vector2i) -> void:
	_piso._agotados.erase(celda)
