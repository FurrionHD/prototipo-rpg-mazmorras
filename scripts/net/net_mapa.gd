# ============================================================
#  net_mapa.gd  (hijo de Net: /root/Net/Mapa)
#  LA LIBRETA DEL MUNDO en sesion: el mapa y la niebla que se van descubriendo se apuntan en el mundo
#  del HOST y no en el save del invitado. Se llama como Net.mapa.<funcion>.
# ============================================================
extends Node

# El canal de cada mensaje (ver net_canales.gd: por que va cada uno en el suyo).
const _Vale := preload("res://scripts/net/vale_sala.gd")
const Canal := preload("res://scripts/net/net_canales.gd")

# --- MAPA DE LA SESION (la libreta del mundo del HOST) ----------------------------------------
#
# Se juega en el mundo del HOST, asi que la libreta que hay que mirar es la de SU mundo. Antes el
# mapa (tecla M) dibujaba Game.mapa_snapshot a pelo, que en el invitado es el de SU mundo (otra
# semilla): abrias el mapa y veias una mazmorra que no era la que estabas pisando. Y la NIEBLA se
# escribia en Game.mazmorra_persistente incluso en sesion, o sea que el save del invitado se iba
# llenando de niebla de un mundo ajeno.
#
# Ahora hay UNA libreta de sesion, autoritativa en el host, y NADA de esto toca el save del invitado.
#
# REGLA DE REFRESCO (decision del usuario): la exploracion se comparte, pero cada uno actualiza su
# copia SOLO CUANDO SUBE EL al pueblo. Si yo subo con una zona nueva, mi compañero no la ve hasta que
# suba el. Por eso el host, al fusionar lo que le trae alguien, le devuelve la libreta entera SOLO A
# EL: los demas se quedan con su copia vieja hasta que les toque. Al entrar en la sesion, el invitado
# recoge de golpe lo que el host tenga descubierto.
var _mapa_sesion: Dictionary = {}    # piso -> snapshot (mismo formato que Game.mapa_snapshot)
var _vistas_sesion: Dictionary = {}  # piso -> {zona_idx: true}  (la niebla)


# Solo host, al abrir sala: la libreta de la sesion empieza siendo la del mundo del host.
func _sembrar_mapa_sesion() -> void:
	_mapa_sesion = Game.mapa_snapshot.duplicate(true)
	_vistas_sesion = {}
	for p in Game.mazmorra_persistente:
		var vistas: Dictionary = (Game.mazmorra_persistente[p] as Dictionary).get("zonas_vistas", {})
		if not vistas.is_empty():
			_vistas_sesion[p] = vistas.duplicate()


# Lo que DIBUJA el mapa (lo lee Game.mapa_visto.mapa_visible).
func mapa_sesion() -> Dictionary:
	return _mapa_sesion


# La niebla de un piso, creandola vacia si no existe. Es la que se escribe EN VIVO al andar
# (DungeonFloor) y la que lee la captura de la libreta (Game.mapa_visto.capturar_mapa).
func vistas_sesion(piso: int) -> Dictionary:
	if not _vistas_sesion.has(piso):
		_vistas_sesion[piso] = {}
	return _vistas_sesion[piso]


# Los pisos que tienen niebla en MI copia (para el baseline de la expedicion).
func vistas_sesion_todas() -> Array:
	return _vistas_sesion.keys()


# Al MORIR: mi copia de la niebla vuelve a como estaba al bajar. Lo que ya estaba COMPROMETIDO en el
# host no se pierde -- alli sigue, y me llega entero la proxima vez que suba al pueblo con vida.
func revertir_vistas_sesion(baseline: Dictionary) -> void:
	for p in _vistas_sesion.keys():
		var vb: Dictionary = baseline.get(p, {})
		_vistas_sesion[p] = vb.duplicate()


# Lo llama Game.mapa_visto.comprometer_mapa al SUBIR AL PUEBLO con vida: mando lo que he cartografiado esta
# bajada y, de vuelta, recibo la libreta fusionada. El host fusiona y me la devuelve solo a mi.
func comprometer_mapa_sesion(trabajo: Dictionary) -> void:
	if not Net.activo or multiplayer.multiplayer_peer == null:
		return
	if Net.es_host:
		_fusionar_mapa(trabajo, _vistas_sesion)
		return
	_pedir_fusion_mapa.rpc_id(1, libreta_a_red(trabajo, _vistas_sesion))


@rpc("any_peer", "call_remote", "reliable", Canal.MUNDO)
func _pedir_fusion_mapa(z: Array) -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	var libreta: Array = libreta_de_red(z)
	if libreta.is_empty():
		return
	if Net.soy_sala and Net.mover.MANDA:
		# (07/12, posicion paso 6) LO QUE HA VISTO LO SABE LA SALA: las zonas por donde ha andado su sombra y lo que ella ha
		# capturado en ellas (net/red/mapa_sala.gd). Lo que trae su juego no se mira.
		var mio: Array = Net.mover.mapa.sacar(quien)
		if not mio.is_empty():
			_fusionar_mapa(mio[0], mio[1])
	else:
		_fusionar_mapa(_Vale.libreta(quien, libreta[0]), _Vale.libreta(quien, libreta[1]))
	# Solo A EL: los demas siguen con su copia vieja hasta que suban ellos.
	_set_mapa_sesion.rpc_id(quien, libreta_a_red(_mapa_sesion, _vistas_sesion))


# LA LIBRETA ENTERA POR LA RED (mapa + niebla), en los dos sentidos. Ademas del suelo en bits (mapa_a_red), va
# comprimida (Net.zip, 29/10): lo que queda son los enemigos vistos y las vetas agotadas de cada piso, diccionarios con
# las mismas claves repetidas, ~8 KB por piso y ~200 KB con 24 pisos explorados. Era el unico mensaje gordo sin zip.
static func libreta_a_red(mapa: Dictionary, vistas: Dictionary) -> Array:
	return Net.zip([mapa_a_red(mapa), vistas])


# [mapa, vistas] ya deshechos, o [] si el paquete no vale.
static func libreta_de_red(z: Array) -> Array:
	var v = Net.unzip(z)
	if not (v is Array) or (v as Array).size() != 2 or not (v[0] is Dictionary) or not (v[1] is Dictionary):
		return []
	return [mapa_de_red(v[0]), v[1]]


# EL MAPA POR LA RED (fase 3, 28/10): el "suelo" de cada piso es la lista de celdas descubiertas (Vector2i, ~12 B cada
# una, miles por piso) y era casi todo lo que pesaba la libreta: 273 KB al entrar con la partida grande. Por la red va
# como un mapa de bits del piso (ancho x alto, un bit por celda) en "suelo_bits", y al llegar se deshace en la lista
# de siempre. Solo ese campo: los demas viajan tal cual (ver _fundir_snap, campo a campo). El orden de las celdas no
# importa: el mapa las pinta como conjunto y _unir_celdas quita las repetidas.
static func mapa_a_red(mapa: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for p in mapa:
		var snap = mapa[p]
		out[p] = snap_a_red(snap) if snap is Dictionary else snap
	return out


static func mapa_de_red(mapa: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for p in mapa:
		var snap = mapa[p]
		out[p] = snap_de_red(snap) if snap is Dictionary else snap
	return out


static func snap_a_red(snap: Dictionary) -> Dictionary:
	var ancho: int = int(snap.get("ancho", 0))
	var alto: int = int(snap.get("alto", 0))
	var suelo = snap.get("suelo", null)
	if ancho <= 0 or alto <= 0 or not (suelo is Array):
		return snap
	var bits := PackedByteArray()
	bits.resize((ancho * alto + 7) / 8)
	for c in (suelo as Array):
		var v: Vector2i = Vector2i(c)
		if v.x < 0 or v.y < 0 or v.x >= ancho or v.y >= alto:
			return snap   # una celda fuera del piso: va como siempre, que no se pierda
		var i: int = v.y * ancho + v.x
		bits[i >> 3] |= 1 << (i & 7)
	var out: Dictionary = snap.duplicate()
	out.erase("suelo")
	out["suelo_bits"] = bits
	return out


static func snap_de_red(snap: Dictionary) -> Dictionary:
	if not snap.has("suelo_bits"):
		return snap
	var ancho: int = int(snap.get("ancho", 0))
	var bits: PackedByteArray = snap["suelo_bits"]
	var suelo: Array = []
	for b in bits.size():
		var byte: int = bits[b]
		if byte == 0:
			continue
		for k in 8:
			if byte & (1 << k):
				var i: int = b * 8 + k
				suelo.append(Vector2i(i % ancho, i / ancho))
	var out: Dictionary = snap.duplicate()
	out.erase("suelo_bits")
	out["suelo"] = suelo
	return out


# Solo host: mete en la libreta de la sesion lo que trae uno que acaba de subir al pueblo.
func _fusionar_mapa(trabajo: Dictionary, vistas: Dictionary) -> void:
	for p in vistas:
		var mia: Dictionary = vistas_sesion(int(p))
		for z in (vistas[p] as Dictionary):
			mia[z] = true
	for p in trabajo:
		var piso: int = int(p)
		if not _mapa_sesion.has(piso):
			_mapa_sesion[piso] = (trabajo[p] as Dictionary).duplicate(true)
			continue
		_fundir_snap(_mapa_sesion[piso], trabajo[p] as Dictionary)


# Fusiona DOS snapshots del mismo piso. Se puede porque los dos salen de la MISMA geometria (misma
# semilla): lo que cambia es cuanto ha visto cada uno, asi que la union es exacta. Se hace campo a
# campo y no reemplazando el snapshot entero, porque el que sube solo ha horneado SU niebla y
# reemplazar borraria del plano las zonas que descubrio el otro.
#
# ¡OJO! CAMPO A CAMPO SIGNIFICA QUE ESTA LISTA HAY QUE MANTENERLA. Lo que Game.mapa_visto.capturar_mapa meta en
# el snapshot y no se copie AQUI se pierde en cada fusion, y solo en MULTIJUGADOR: en solitario
# comprometer_mapa reemplaza el diccionario entero y el campo nuevo llega igual. Asi se perdio
# "estanques" -- el plano pintaba los charcos en el editor y no en la partida con un compañero, que
# es el sitio donde nadie lo mira dos veces. Si añades una clave al snapshot, añadela abajo.
func _fundir_snap(base: Dictionary, nuevo: Dictionary) -> void:
	base["ancho"] = nuevo.get("ancho", base.get("ancho", 0))
	base["alto"] = nuevo.get("alto", base.get("alto", 0))
	_unir_celdas(base, nuevo, "suelo")
	_unir_por_celda(base, nuevo, "vivos")
	# (08/12, el jefe: "hay dos subidas al pueblo en el mapa, la de caracol y la nueva") las ESCALERAS y las SALIDAS son
	# fijas en cada piso: si la captura nueva trae alguna, SUSTITUYE (sumando, la de un sitio viejo se quedaba para siempre)
	for clave in ["escaleras", "salidas"]:
		if not (nuevo.get(clave, []) as Array).is_empty():
			base[clave] = (nuevo[clave] as Array).duplicate(true)
		elif not base.has(clave):
			base[clave] = []
	# y un recolectable viejo que cae en suelo que la captura nueva HA VISTO y ya no esta, fuera (se movio de sitio)
	var vistas_nuevas: Dictionary = {}
	for c in (nuevo.get("suelo", []) as Array):
		vistas_nuevas[c] = true
	var siguen: Dictionary = {}
	for n in (nuevo.get("vivos", []) as Array):
		siguen[n["cell"]] = true
	for c in (nuevo.get("agotados", {}) as Dictionary):
		siguen[c] = true
	var limpios: Array = []
	for n in (base.get("vivos", []) as Array):
		if not vistas_nuevas.has(n["cell"]) or siguen.has(n["cell"]):
			limpios.append(n)
	base["vivos"] = limpios
	# EL CHARCO SE REEMPLAZA, no se suma: hay UNO por piso, y la captura nueva sale del piso tal como es. Sumando
	# por celda, un charco capturado de un piso mal generado (cuando el espejo generaba otro trazado) se quedaba
	# para siempre y viajaba en el guardado: el plano del piso 6 enseñaba DOS lagos (playtest). Asi se corrige
	# solo la proxima vez que alguien pase por ese piso.
	if not (nuevo.get("estanques", []) as Array).is_empty():
		base["estanques"] = (nuevo["estanques"] as Array).duplicate(true)
	# AGOTADOS: gana el sello mas NUEVO (es una cuenta atras de respawn; el ultimo picado es la verdad).
	var ag: Dictionary = base.get("agotados", {})
	for celda in (nuevo.get("agotados", {}) as Dictionary):
		var e = (nuevo["agotados"] as Dictionary)[celda]
		if not ag.has(celda) or _sello_de(e) >= _sello_de(ag[celda]):
			ag[celda] = e
	base["agotados"] = ag


# Union de una lista de CELDAS sueltas (suelo, salidas), sin repetir.
func _unir_celdas(base: Dictionary, nuevo: Dictionary, clave: String) -> void:
	var vistas: Dictionary = {}
	var out: Array = []
	for lista in [base.get(clave, []), nuevo.get(clave, [])]:
		for c in (lista as Array):
			if not vistas.has(c):
				vistas[c] = true
				out.append(c)
	base[clave] = out


# Union de una lista de DICTS que llevan su celda en "cell" (vivos, escaleras): una entrada por celda.
#
# Cuando la celda esta en las dos listas MANDA LA NUEVA, que es la lectura mas reciente de ese piso.
# Antes ganaba la de la base (se recorria primero y la otra se descartaba), asi que una celda que
# habia cambiado de material conservaba para siempre el color y el tipo de la primera vez que
# alguien paso por alli: el plano se quedaba anclado a la epoca -o al build- mas viejo de la sesion.
func _unir_por_celda(base: Dictionary, nuevo: Dictionary, clave: String) -> void:
	var por_celda: Dictionary = {}
	var orden: Array = []
	for lista in [base.get(clave, []), nuevo.get(clave, [])]:
		for d in (lista as Array):
			var c = (d as Dictionary).get("cell")
			if not por_celda.has(c):
				orden.append(c)
			por_celda[c] = d
	var out: Array = []
	for c in orden:
		out.append(por_celda[c])
	base[clave] = out


# El sello de tiempo de un 'agotado'. Los snapshots viejos guardaban solo el float; los nuevos, un
# dict con color y tipo (misma tolerancia que map_menu._dibujar).
func _sello_de(e) -> float:
	return float((e as Dictionary)["t"]) if e is Dictionary else float(e)


@rpc("authority", "call_remote", "reliable", Canal.MUNDO)
func _set_mapa_sesion(z: Array) -> void:
	var libreta: Array = libreta_de_red(z)
	if libreta.is_empty():
		return
	_mapa_sesion = libreta[0]
	_vistas_sesion = libreta[1]
