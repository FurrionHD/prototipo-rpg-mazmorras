# ============================================================
#  net_hogar.gd  (hijo de Net: /root/Net/Hogar)
#  EL HOGAR COMPARTIDO en multi: bote, cofres de equipo y consumibles, cupo del banner de novato,
#  biblioteca, recetas descubiertas, ENCARGOS y quien hay en casa (roster), el baul de materiales con
#  su candado de taller y las reservas en vivo. Manda el host; el cliente ve espejos (*_visible).
#  Se llama como Net.hogar.<funcion>. Las SEÑALES hogar_cambiado y reservas_cambiadas siguen en Net:
#  los menus preguntan por ellas con Net.has_signal.
# ============================================================
extends Node

# El canal de cada mensaje (ver net_canales.gd: por que va cada uno en el suyo).
const Canal := preload("res://scripts/net/net_canales.gd")


func _ready() -> void:
	Net.fotos.llegada.connect(_on_foto_llegada)   # Net monta las fotos antes que el hogar


# Lo que la UI del hogar debe MOSTRAR: en solitario/host, lo de Game; de cliente, el mirror del host.
func bote_visible() -> int:
	return _bote_mirror if Net._soy_cliente() else Game.bote_dinero
func cofre_visible() -> Array:
	return _cofre_mirror if Net._soy_cliente() else Game.cofre_equipo
func cofre_consumibles_visible() -> Dictionary:
	return _cofre_consum_mirror if Net._soy_cliente() else Game.cofre_consumibles
func encargos_visibles() -> Array:
	return _encargos_mirror if Net._soy_cliente() else Game.encargos
# Las tiradas ya gastadas del banner de novato. La pantalla del maestro lee SIEMPRE de aqui y nunca
# de Game.tiradas_novato: un cliente que mirase su propia copia creeria tener 30 cuando el host las
# tiene gastadas, y le dejaria darle al boton para nada.
func tiradas_novato_visibles() -> int:
	return _tiradas_novato_mirror if Net._soy_cliente() else Game.tiradas_novato

# --- ALMACEN del hogar (bote/cofre): viven en Game (PERSISTEN en la partida, solo y multi). En
# solitario son tu almacen personal; en multi los del HOST son los compartidos. Aqui solo guardo
# el MIRROR de lo del host para cuando soy CLIENTE (asi no piso mis propios Game.* : no se pierde
# nada al entrar/salir de una sesion). Las lecturas de la UI pasan por *_visible().
var _bote_mirror: int = 0
var _cofre_mirror: Array = []
var _cofre_consum_mirror: Dictionary = {}
# ENCARGOS: la lista es del MUNDO y la lleva el host. El cliente solo tiene el reflejo.
# Y el ROSTER: quien hay en el hogar de TODOS (con su poder y si esta fuera), porque el invitado
# tiene Game.jugadores_mundo vacio a proposito -- los demas jugadores son cosa del host -- y sin
# esta lista no podria ni ver a los personajes de su compañero para mandarlos.
var _encargos_mirror: Array = []
var _roster_mirror: Array = []
# El CUPO del banner de novato del mundo del host. Mismo papel que _bote_mirror.
var _tiradas_novato_mirror: int = 0
# SOLO HOST: identidad -> las filas del hogar de ESE jugador, EN VIVO, calculadas por el.
#
# Antes las filas de los demas se sacaban de Game.jugadores_mundo, que es una FOTO que solo se
# refresca con el autoguardado (~60 s). Con eso, el invitado veia sus PROPIOS personajes a traves de
# una copia rancia del host: si acababa de meter a alguien en su equipo, al compañero le seguia
# apareciendo libre, y los suyos se le caian del selector por un 'en_equipo' desfasado. Ahora cada
# uno publica lo suyo, que ademas es lo correcto: Encargos.poder y las stats de efecto dependen del
# equipo PUESTO, y eso solo lo sabe su dueño.
var _roster_ajeno: Dictionary = {}
# Hay que republicar/redifundir el hogar en el proximo frame. Es un FLAG y no un envio directo a
# proposito: _difundir_hogar -> _set_encargos -> Game.sacar_del_equipo marcaria sucio DENTRO de la
# recepcion de una difusion, y con envio inmediato eso son dos clientes difundiendose en bucle.
# Agrupado por frame, meter y sacar a cuatro personas seguidas es UNA sola publicacion.
var _hogar_sucio: bool = false
# Baul de MATERIALES: como el crafteo trabaja sobre Game.baul, al ser cliente se
# guarda aparte el mio y se restaura al desconectar (durante la sesion veo/uso el del host).
var _almacen_solo: Array = []
var _almacen_guardado := false

# --- BAUL de materiales COMPARTIDO (hito 4) ---
# El baul "de verdad" es el del host (Game.baul). Los clientes tienen un MIRROR en el suyo. Desde el
# 08/10/2026 cada uno craftea sobre su copia AL INSTANTE y solo viaja lo que cambia (ver "EL TALLER, AL INSTANTE",
# abrir_taller / cerrar_taller). Antes habia un candado que prestaba el baul ENTERO y tardaba segundos.
var _taller_dueno: int = 0     # mi id mientras dura una accion de taller (tengo_taller); 0 = ninguna

# --- RESERVA de materiales EN VIVO (profesiones concurrentes) --------------------------------
# Los dos entran a la vez en el herrero/peletero/boticaria. Mientras uno tiene material SELECCIONADO
# en un crafteo (la forja), esas unidades se APARTAN del pool del otro: cada peer publica su
# seleccion en curso y el host la difunde. Todos pintan "disponible = baul - reservado_por_otros" y
# capan sus selecciones a eso, asi el consumo (que solo gasta lo seleccionado, y va serializado por
# el candado por-accion) respeta lo reservado sin tocar el codigo de crafteo. Es coordinacion VISUAL;
# la garantia DURA contra doble-gasto es el candado (como el "ocupado" de las vetas). El host valida
# cada reserva contra baul - reservas_de_otros, asi que suma(reservas) <= baul siempre.
var _reservas: Dictionary = {}   # peer_id -> {"mat_id|calidad": count}
# Lo ULTIMO que publiqué yo. Sirve para NO reenviar la misma reserva (los menus la re-publican en
# cada rebuild, y el rebuild lo dispara reservas_cambiadas: sin esto seria un bucle).
var _mi_reserva_local: Dictionary = {}



# --- BOTE de dinero del hogar (hito 4) -------------------------------------------------------
#
# El dinero de bolsillo es de cada uno; el BOTE es un fondo comun. Depositar: el que deposita
# YA descuenta su money (local) y avisa al host de que sume al bote. Retirar: el host valida que
# hay tanto en el bote, lo resta, y le dice al que pide que ingrese esa cantidad. Host-autoritativo.

# La UI llama a estas dos. El dinero de bolsillo (Game.money) sale/entra en LOCAL siempre; el
# bote vive en Game (persiste) y en multi es el del host. Devuelve false si no tienes tanto.
func depositar_bote(n: int) -> bool:
	if n <= 0:
		return false
	if not Game.tienda.gastar(n):   # el dinero sale de MI bolsillo ya (personal, local)
		return false
	if Net._soy_cliente():
		_pedir_depositar.rpc_id(1, n)
	else:
		Game.bote_dinero += n
		_difundir_bote()
	return true


func retirar_bote(n: int) -> void:
	if n <= 0:
		return
	if Net._soy_cliente():
		_pedir_retirar.rpc_id(1, n)
	else:
		_resolver_retiro(n, 1)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_depositar(n: int) -> void:
	if not Net.es_host or n <= 0:
		return
	Game.bote_dinero += n
	_difundir_bote()


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_retirar(n: int) -> void:
	if not Net.es_host:
		return
	_resolver_retiro(n, multiplayer.get_remote_sender_id())


# Host o solitario: hay tanto en el bote? -> se lo lleva quien lo pide; si no, aviso. quien=1 =
# yo mismo (host o solitario); otro id = un cliente.
func _resolver_retiro(n: int, quien: int) -> void:
	if n <= 0 or Game.bote_dinero < n:
		if quien == 1:
			_retiro_fallido()
		else:
			_retiro_fallido.rpc_id(quien)
		return
	Game.bote_dinero -= n
	_difundir_bote()
	if quien == 1:
		Game.tienda.ingresar(n)
	else:
		_retiro_ok.rpc_id(quien, n)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _retiro_ok(n: int) -> void:
	Game.tienda.ingresar(n)   # el dinero entra en MI bolsillo


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _retiro_fallido() -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("No hay tanto dinero en el bote del hogar.")


# El host le dice a UN cliente por que no ha podido hacer algo. Generico a proposito: el motivo lo
# escribe quien lo rechaza, que es el unico que lo sabe.
@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _aviso_remoto(texto: String) -> void:
	Net._aviso_esquina(texto)


# Difunde el bote a los clientes (solo si hay sesion) y refresca la UI.
func _difundir_bote() -> void:
	if Net.activo:
		_set_bote.rpc(Game.bote_dinero)
	Net.hogar_cambiado.emit()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_bote(v: int) -> void:
	_bote_mirror = v   # cliente: reflejo del bote del host
	Net.hogar_cambiado.emit()


# --- EL CUPO DEL BANNER DE NOVATO ------------------------------------------------------------
#
# 30 tiradas para TODO EL MUNDO, no por persona ni por personaje. Es el bote del hogar del reves: en
# vez de "¿hay bastante para retirar?", "¿queda cupo para gastar?". Y como todo lo que es del mundo,
# lo lleva el HOST: si cada cliente contara las suyas, dos jugadores tirando a la vez se gastarian 60.
#
# SE CONCEDE LO QUE HAYA, NO TODO O NADA. Pides x10 y quedan 3 -> te da 3, y la pantalla cobra 3. La
# otra opcion era apagar el boton del x10 al bajar de 10, y eso deja el final del cupo inalcanzable
# salvo de una en una. El que llama TIENE QUE MIRAR lo que se le concede y cobrar por eso, nunca por
# lo que pidio.
signal tiradas_novato_concedidas(n: int)


# La pantalla llama aqui y espera la señal. En solitario y de host llega en el mismo frame; de
# cliente, cuando conteste el host. Por eso se pide ANTES de cobrar: al reves, un cliente podria
# pagar 4500 y que el host le dijera que no quedan.
func pedir_tiradas_novato(n: int) -> void:
	if Net._soy_cliente():
		_pedir_tiradas_novato.rpc_id(1, n)
	else:
		_resolver_tiradas_novato(n, 1)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_tiradas_novato(n: int) -> void:
	if not Net.es_host:
		return
	_resolver_tiradas_novato(n, multiplayer.get_remote_sender_id())


# Host o solitario: cuantas de las que pide caben en lo que queda. quien=1 = yo mismo.
func _resolver_tiradas_novato(n: int, quien: int) -> void:
	var cupo: int = int(Game.gacha.banner(Game.BANNER_NOVATO).get("cupo", 0))
	var quedan: int = maxi(0, cupo - Game.tiradas_novato)
	var k: int = mini(maxi(0, n), quedan)
	if k > 0:
		# SE APUNTAN AL CONCEDER, no al tirar. El que las tiene concedidas ya las ha gastado aunque
		# tarde un segundo en darle al boton: si se apuntaran despues, dos clientes pidiendo a la vez
		# se llevarian los dos las mismas ultimas tiradas.
		Game.tiradas_novato += k
		_difundir_tiradas_novato()
	if quien == 1:
		tiradas_novato_concedidas.emit(k)
	else:
		_tiradas_novato_ok.rpc_id(quien, k)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _tiradas_novato_ok(k: int) -> void:
	tiradas_novato_concedidas.emit(k)


func _difundir_tiradas_novato() -> void:
	if Net.activo:
		_set_tiradas_novato.rpc(Game.tiradas_novato)


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_tiradas_novato(v: int) -> void:
	_tiradas_novato_mirror = v


# --- LA BIBLIOTECA DEL MUNDO -----------------------------------------------------------------
#
# COMUN MIENTRAS JUGAIS JUNTOS, y de cada uno al volver a su partida. Lo que lea cualquiera queda
# leido para todos: es una estanteria compartida, y si tu hermano ya se ha leido el del kebab el
# texto esta desbloqueado -- no tiene sentido que a ti te lo siga dando el gacha.
#
# NO SE PISA, SE SUMA. Es lo que hace que valga para las dos direcciones: el invitado entra con lo
# que el host tenga leido, y lo que el invitado traiga de su casa tambien queda disponible en la
# sesion. Sustituir en vez de sumar le borraria al invitado su coleccion en cuanto entrara.
#
# Lo que NO hace es quedarse: al desconectar, exportar_partida_invitado devuelve la biblioteca a como
# estaba al entrar (ver Net.partida._congelar_mi_mundo). Una tarde con tu hermano no te completa la coleccion.
@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_biblioteca(v: Dictionary) -> void:
	for k in v:
		Game.biblioteca[k] = true


# Alguien ha leido un tomo: se apunta en todas las estanterias de la sesion. Lo llama Game al leer
# (leer_tocho y aprender_de_grimorio), y va por el host para que el reparto sea el mismo que el del
# resto del estado del hogar.
@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _apuntar_tomo(id: String) -> void:
	if id == "":
		return
	Game.biblioteca[StringName(id)] = true
	# El host lo reparte a los demas; un cliente solo se lo apunta. Sin esto, lo que leyera un
	# invitado solo lo sabria el host y el otro invitado seguiria recibiendolo del gacha.
	if Net.es_host:
		_apuntar_tomo.rpc(id)


# Avisa a la sesion de que este tomo ya esta leido. Lo llama Game; aqui vive el reparto.
func apuntar_tomo_en_la_sesion(id: StringName) -> void:
	if not Net.activo or id == &"":
		return
	if Net.es_host:
		_apuntar_tomo.rpc(String(id))
	else:
		_apuntar_tomo.rpc_id(1, String(id))


# --- LO DESCUBIERTO EN EL MUNDO (recetas del crafteo) -----------------------------------------
#
# El herrero, el carpintero, el peletero y la boticaria enseñan lo que has VISTO (Game.materiales_taller.material_visto).
# Eso es por persona, y en el playtest del 11/09/2026 el invitado solo veia T1 aunque el host ya forjaba
# T2. Decision del usuario: lo que descubra CUALQUIERA se desbloquea para TODOS. Mismo patron que la
# biblioteca: se SUMA, nunca se pisa, y va por el host.
#
# Lo propio de cada uno sigue en su materiales_vistos (y en su JugadorData); lo de los demas vive en
# Game.materiales_taller.vistos_mundo, que es de la sesion. Asi nadie se lleva a su partida lo que descubrio otro.
@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_vistos_mundo(v: Dictionary) -> void:
	for k in v:
		Game.materiales_taller.vistos_mundo[String(k)] = true
	Net.hogar_cambiado.emit()   # los menus de crafteo abiertos se repintan con lo nuevo


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _apuntar_visto(id: String) -> void:
	if id == "" or Game.materiales_taller.vistos_mundo.has(id):
		return
	Game.materiales_taller.vistos_mundo[id] = true
	Net.hogar_cambiado.emit()
	if Net.es_host:
		_apuntar_visto.rpc(id)   # el host lo reparte a los demas (en estrella no se ven entre ellos)


# Lo llama Game.materiales_taller.descubrir cuando alguien ve un material por primera vez.
func apuntar_visto_en_la_sesion(id: String) -> void:
	if not Net.activo or id == "":
		return
	if Net.es_host:
		_apuntar_visto.rpc(id)
	else:
		_apuntar_visto.rpc_id(1, id)


# Todo lo que sabe el mundo, para ponerle al dia al que entra: lo mio, lo que me han contado en esta
# sesion y lo que tenga guardado cada jugador del mundo (aunque hoy no este).
func _vistos_de_todos() -> Dictionary:
	var out: Dictionary = Game.materiales_vistos.duplicate()
	for k in Game.materiales_taller.vistos_mundo:
		out[k] = true
	for ident in Game.jugadores_mundo:
		var jd = Game.jugadores_mundo[ident]
		if jd is JugadorData:
			for k in (jd as JugadorData).materiales_vistos:
				out[k] = true
	return out


# --- COFRE de armas/armaduras (hito 4) -------------------------------------------------------
#
# Meter: el que deposita saca la pieza de SU baul (local) y manda su serializacion; el host la
# apunta en el cofre. Sacar: el host la quita del cofre y se la manda al que la pide, que la
# reconstruye en su baul. Host-autoritativo: el cofre "de verdad" es el del host, los demas lo
# reflejan.

# La UI llama a esta con una pieza de owned_* NO equipada. false si no se puede serializar/sacar.
func meter_en_cofre(item: Resource) -> bool:
	var d: Dictionary = Game.escaparate.serializar_equipo(item)
	if d.is_empty():
		return false
	if not Game.escaparate.sacar_de_baul(item):   # se va de MI baul ya
		return false
	if Net._soy_cliente():
		_pedir_meter_cofre.rpc_id(1, d)
	else:
		_apuntar_en_cofre(d)
	return true


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_meter_cofre(d: Dictionary) -> void:
	if not Net.es_host:
		return
	_apuntar_en_cofre(d)


# Host o solitario: apunta la pieza en el cofre (Game.cofre_equipo, que persiste).
func _apuntar_en_cofre(d: Dictionary) -> void:
	# "encargo": id del encargo que la esta usando ahi abajo, o 0 si esta libre. Vive DENTRO de la
	# entrada y no en un diccionario aparte porque asi persiste y viaja gratis: cofre_equipo ya es
	# @export en SaveData y ya se difunde entero con _set_cofre.
	Game.cofre_equipo.append({"id": Game.partidas._cofre_next_id, "dict": d,
		"clase": str(d.get("clase", "arma")), "desc": str(d.get("desc", "?")), "encargo": 0})
	Game.partidas._cofre_next_id += 1
	_difundir_cofre()


# La UI llama a esta con el id de una entrada del cofre. El host la concede al que la pide.
# vender=true: la TIENDA. Sale del cofre por el mismo camino (manda el host, el primero se la lleva, las
# de encargo no salen) y quien la pidio la vende al recibirla en vez de guardarla. Se vende en SU maquina
# porque el dinero y el mostrador de recompra son suyos.
func sacar_de_cofre(id: int, vender: bool = false) -> void:
	if Net._soy_cliente():
		_pedir_sacar_cofre.rpc_id(1, id, vender)
	else:
		_resolver_saca_cofre(id, 1, vender)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_sacar_cofre(id: int, vender: bool) -> void:
	if not Net.es_host:
		return
	_resolver_saca_cofre(id, multiplayer.get_remote_sender_id(), vender)


# Host o solitario: el primero que la pide se la lleva; el resto, silencio (ya no esta). quien=1 =
# yo mismo (host/solitario); otro id = un cliente al que hay que enviarsela.
func _resolver_saca_cofre(id: int, quien: int, vender: bool = false) -> void:
	var idx := -1
	for i in Game.cofre_equipo.size():
		if int(Game.cofre_equipo[i]["id"]) == id:
			idx = i
			break
	if idx < 0:
		return
	# EN USO en un encargo: no se la lleva nadie, ni el que la metio. La UI ya deshabilita el boton,
	# pero el que manda es el host: un cliente con la lista desfasada podria pedirla igual.
	if int(Game.cofre_equipo[idx].get("encargo", 0)) != 0:
		if quien == 1:
			Net._aviso_esquina("Esa pieza está en un encargo")
		else:
			_aviso_remoto.rpc_id(quien, "Esa pieza está en un encargo")
		return
	var d: Dictionary = Game.cofre_equipo[idx]["dict"]
	Game.cofre_equipo.remove_at(idx)
	_difundir_cofre()
	if quien == 1:
		_recibir_del_cofre(d, vender)
	else:
		_cofre_concedido.rpc_id(quien, d, vender)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _cofre_concedido(d: Dictionary, vender: bool) -> void:
	_recibir_del_cofre(d, vender)
	Net.hogar_cambiado.emit()


# La pieza se reconstruye en MI baul; si era para vender, se vende ahi mismo (y queda en Recomprar, como
# cualquier venta de equipo: si te equivocas, vuelve a tu baul, no al cofre).
func _recibir_del_cofre(d: Dictionary, vender: bool) -> void:
	var item: Resource = Game.escaparate.deserializar_equipo(d)
	if not vender or item == null:
		return
	var nombre: String = Game.escaparate.item_display_name(item)
	var cobrado: int = Game.tienda.vender_equipo(item)
	Net.venta_cofre.emit("Vendes %s por %d monedas." % [nombre, cobrado])


func _difundir_cofre() -> void:
	if Net.activo and _cambio("cofre", Game.cofre_equipo):
		_set_cofre.rpc(Net.zip(Game.cofre_equipo))


# LO QUE YA SE DIFUNDIO NO SE REPITE (fase 3, 28/10): el hogar se difundia entero (roster ~18 KB, cofre ~12 KB) en cada
# repaso de encargos, aunque no hubiera cambiado nada. Quien entra despues lo recibe entero al entrar (Net, al
# admitirle), asi que nadie se queda sin su copia. 'que' -> hash de lo ultimo difundido.
var _hash_difundido: Dictionary = {}

func _cambio(que: String, valor) -> bool:
	var h: int = hash(valor)
	if _hash_difundido.has(que) and int(_hash_difundido[que]) == h:
		return false
	_hash_difundido[que] = h
	return true
	Net.hogar_cambiado.emit()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_cofre(z: Array) -> void:
	var lista: Array = Net.unzip_array(z)
	_cofre_mirror = lista   # cliente: reflejo del cofre del host
	Net.hogar_cambiado.emit()


# ============================================================
#  ENCARGOS (mandar gente del hogar a recolectar por reloj real)
#
#  EL HOST ES LA AUTORIDAD, y aqui no es una manía: resolver un encargo TIRA DADOS. Si lo resolviera
#  cada maquina, cada uno veria un botin distinto del mismo encargo. El host resuelve una vez y
#  difunde el resultado YA COCIDO.
#
#  Patron de siempre: la UI llama a solicitar_*(), el cliente lo manda por RPC, el host resuelve y
#  difunde la lista entera. Calcado del cofre y del bote.
# ============================================================

# Devuelve "" si ha salido (o, de cliente, si la peticion va de camino: la respuesta llega luego por
# _aviso_remoto) y si no, EL MOTIVO, para que la pantalla lo diga en su linea de aviso. Antes el host
# lo cantaba en un toast que el propio menu tapaba, y la pantalla ya habia dicho "En marcha".
func solicitar_encargo(piso: int, grupos: Dictionary, duracion: int, uids: Array, cofre_ids: Array,
		faenas: Dictionary = {}, clases: Dictionary = {}) -> String:
	if Net._soy_cliente():
		_pedir_encargo.rpc_id(1, piso, grupos, duracion, uids, cofre_ids, faenas, clases)
		return ""
	# El host tambien pasa por la aduana: el que se le puede haber ido del selector es un
	# personaje DEL COMPAÑERO, y eso Game.encargos_grupo.enviar_encargo no lo sabe mirar (su party es la de aqui).
	if Net.activo:
		var motivo: String = _motivo_no_disponible(uids)
		if not motivo.is_empty():
			_difundir_hogar()
			return motivo
	if Game.encargos_grupo.enviar_encargo(piso, grupos, duracion, uids, cofre_ids, faenas, clases) == 0:
		return Game.encargos_grupo.motivo_encargo if not Game.encargos_grupo.motivo_encargo.is_empty() else "No se ha podido mandar ese encargo."
	_difundir_hogar()
	return ""


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_encargo(piso: int, grupos: Dictionary, duracion: int, uids: Array, cofre_ids: Array,
		faenas: Dictionary = {}, clases: Dictionary = {}) -> void:
	if not Net.es_host:
		return
	var quien: int = multiplayer.get_remote_sender_id()
	# ¿SIGUEN LIBRES? El cliente pinta con el roster que le llego, y entre su clic y este RPC su
	# compañero ha podido meter a ese personaje en su equipo. Se comprueba contra el roster EN VIVO,
	# que es la unica verdad, y se le redifunde el hogar para que su selector se repinte con ella.
	var motivo: String = _motivo_no_disponible(uids)
	if not motivo.is_empty():
		_aviso_remoto.rpc_id(quien, motivo)
		_difundir_hogar()
		return
	# enviar_encargo revalida la clase contra el equipo real: lo que mande el cliente es una peticion.
	var id: int = Game.encargos_grupo.enviar_encargo(piso, grupos, duracion, uids, cofre_ids, faenas, clases)
	if id == 0:
		_aviso_remoto.rpc_id(quien, Game.encargos_grupo.motivo_encargo if not Game.encargos_grupo.motivo_encargo.is_empty()
			else "No se ha podido mandar ese encargo.")
		return
	# Quien lo manda es el que lo pidio, no el host: es quien puede traerlos de vuelta.
	var e: Dictionary = Game.encargos_grupo.encargo_por_id(id)
	if not e.is_empty():
		e["quien_manda"] = Net._identidad_de_peer(quien)
	_difundir_hogar()


# SOLO HOST: ¿se puede mandar a toda esa gente AHORA? Devuelve "" si si, y si no, el motivo con el
# nombre del que falla (que es lo que el jugador necesita para entenderlo).
#
# Se construye el roster UNA vez y se indexa: es la misma foto para los N uids, asi que no puede
# contestar que si a uno y que no a otro por haberse movido algo entre medias.
func _motivo_no_disponible(uids: Array) -> String:
	var por_uid: Dictionary = {}
	for f in _construir_roster():
		por_uid[String((f as Dictionary).get("uid", ""))] = f   # el roster ya no repite uids
	for u in uids:
		var fila = por_uid.get(String(u))
		if fila == null:
			return "Uno de los elegidos ya no está en el hogar."
		var d := fila as Dictionary
		if bool(d.get("en_equipo", false)):
			return "%s ya no está disponible: lo han metido en su equipo." % String(d.get("nombre", "?"))
		if bool(d.get("de_encargo", false)):
			return "%s ya no está disponible: se ha ido de encargo." % String(d.get("nombre", "?"))
	return ""


func solicitar_traer_encargo(id: int) -> void:
	if Net._soy_cliente():
		_pedir_traer_encargo.rpc_id(1, id)
	else:
		if Game.encargos_grupo.traer_encargo(id):
			_difundir_hogar()


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_traer_encargo(id: int) -> void:
	if Net.es_host and Game.encargos_grupo.traer_encargo(id):
		_difundir_hogar()


# DEV (temporal): terminar UNO al 100%, como si hubiera pasado su tiempo entero. Va por la red como
# los demas para que tambien sirva probando en multi.
func solicitar_dev_terminar_encargo(id: int) -> void:
	if Net._soy_cliente():
		_pedir_dev_terminar_encargo.rpc_id(1, id)
	elif Game.encargos_grupo.dev_terminar_encargo(id):
		_difundir_hogar()


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_dev_terminar_encargo(id: int) -> void:
	if Net.es_host and Game.encargos_grupo.dev_terminar_encargo(id):
		_difundir_hogar()


func solicitar_recoger_encargo(id: int) -> void:
	if Net._soy_cliente():
		_pedir_recoger_encargo.rpc_id(1, id)
	else:
		var inf: Dictionary = Game.encargos_grupo.recoger_encargo(id)
		if not inf.is_empty():
			_difundir_hogar()


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_recoger_encargo(id: int) -> void:
	if not Net.es_host:
		return
	var inf: Dictionary = Game.encargos_grupo.recoger_encargo(id)
	var quien: int = multiplayer.get_remote_sender_id()
	if inf.is_empty():
		return
	if bool(inf.get("ocupado", false)):
		_aviso_remoto.rpc_id(quien, "El taller está ocupado: inténtalo en un momento.")
		return
	_aviso_remoto.rpc_id(quien, "Han vuelto: %d material(es) al almacén y %d monedas a la hucha." % [
		int(inf.get("materiales", 0)), int(inf.get("dinero", 0))])
	_difundir_hogar()


# Repasar (¿ha vencido alguno?). Lo pide la UI al abrir el Hogar; en cliente se lo pide al host,
# que es el unico que puede resolver.
func pedir_repasar_encargos() -> void:
	if Net._soy_cliente():
		_pedir_repaso_encargos.rpc_id(1)
	elif Game.encargos_grupo.repasar_encargos() > 0:
		_difundir_hogar()


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_repaso_encargos() -> void:
	if Net.es_host and Game.encargos_grupo.repasar_encargos() > 0:
		_difundir_hogar()


# UNA sola difusion para las tres cosas del hogar que van juntas (encargos, cofre y roster), en
# ORDEN FIJO. Publicar dos valores distintos del mismo estado en un mismo rebuild es lo que cuelga
# al invitado, asi que el roster se construye UNA vez y se manda esa copia.
func _difundir_hogar() -> void:
	if Net.activo and Net.es_host:
		var roster: Array = _construir_roster()
		if _cambio("encargos", Game.encargos):
			_set_encargos.rpc(Game.encargos)
		if _cambio("cofre", Game.cofre_equipo):
			_set_cofre.rpc(Net.zip(Game.cofre_equipo))
		if _cambio("roster", roster):
			_set_roster_hogar.rpc(Net.zip(roster))
		_roster_mirror = roster
		# LA FORMACION va con el roster del que sale (ver net_formacion.gd), y DESPUES de el.
		Net.formacion.reconciliar()
		Net.formacion.difundir()
	Net.hogar_cambiado.emit()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_encargos(lista: Array) -> void:
	_encargos_mirror = lista
	# EL ENCARGO GANA, EL EQUIPO CEDE. Si uno de los MIOS acaba de salir de encargo, se va del
	# equipo aqui mismo. Es lo que hace _aplicar_cupo con el cupo de sesion: nada de handshakes,
	# gana el estado que difunde el host y cada maquina se ajusta sola.
	for pj in Game.plantilla.duplicate():
		if Game.party.has(pj) and Game.encargos_grupo.esta_de_encargo(pj):
			Game.sacar_del_equipo(pj)
	Net.hogar_cambiado.emit()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_roster_hogar(z: Array) -> void:
	var lista: Array = Net.unzip_array(z)
	_roster_mirror = lista
	Net.hogar_cambiado.emit()


# QUIEN HAY EN EL HOGAR, de todos los jugadores. Solo lectura: lo justo para pintar la fila y decidir
# si se le puede mandar. El invitado no tiene los PersonajeData de su compañero (Game.jugadores_mundo
# esta vacio en su maquina a proposito), asi que sin esto no podria mandar a nadie que no sea suyo.
func _construir_roster() -> Array:
	var out: Array = []
	# CADA PERSONAJE UNA VEZ. En mundos donde tu identidad cambio (ver identity.gd, 15/09/2026) tu
	# JugadorData viejo sigue guardado con COPIAS RANCIAS de tus personajes, con el mismo uid. Salian
	# repetidos en "Quien va", y peor: la comprobacion de si siguen libres se quedaba con la copia rancia
	# -- que podia decir "en su equipo" -- y el encargo no salia. Los tuyos van primero y los conectados
	# en vivo antes que las fotos, asi que quedarse con la PRIMERA aparicion es quedarse con la buena.
	var vistos: Dictionary = {}
	# Los mios, calculados aqui: mi party es la de verdad.
	for pj in Game.plantilla:
		if String(pj.uid).is_empty():
			push_warning("[hogar] %s no tiene uid: fuera del selector de encargos" % pj.nombre)
			continue   # sin uid no se le puede mandar ni cobrar: es el personaje fantasma
		if vistos.has(String(pj.uid)):
			continue
		vistos[String(pj.uid)] = true
		out.append(_fila_roster(pj, Identidad.id, Identidad.nombre))
	# Y los de los demas. Si su dueño esta conectado, sus filas llegan EN VIVO (_roster_ajeno); si no
	# —desconectado—, se sacan de la foto de jugadores_mundo, que para alguien que no esta jugando es
	# perfectamente buena.
	# DOS PASADAS: primero los conectados (en vivo) y despues las fotos, para que una copia rancia nunca
	# llegue antes que la fila buena del mismo personaje.
	for id in Game.jugadores_mundo:
		var jd: JugadorData = Game.jugadores_mundo[id]
		if jd == null or not _roster_ajeno.has(id):
			continue
		for f in (_roster_ajeno[id] as Array):
			var fila: Dictionary = (f as Dictionary).duplicate()
			# 'de_encargo' lo sella el HOST y solo el: Game.encargos vive aqui, y el dueño no puede
			# saber si a uno suyo lo ha mandado ya el compañero.
			fila["de_encargo"] = Game.encargos_grupo.uid_de_encargo(String(fila.get("uid", ""))) != 0
			if String(fila.get("dueno_nombre", "")).is_empty():
				fila["dueno_nombre"] = jd.nombre_visible
			if vistos.has(String(fila.get("uid", ""))):
				continue
			vistos[String(fila.get("uid", ""))] = true
			out.append(fila)
	for id in Game.jugadores_mundo:
		var jd: JugadorData = Game.jugadores_mundo[id]
		if jd == null or _roster_ajeno.has(id):
			continue
		for pj in jd.personajes:
			if pj is PersonajeData and not String((pj as PersonajeData).uid).is_empty() and not vistos.has(String((pj as PersonajeData).uid)):
				vistos[String((pj as PersonajeData).uid)] = true
				out.append(_fila_roster(pj as PersonajeData, String(jd.id), jd.nombre_visible))
	return out


# MIS filas del hogar, para mandarselas al host. Las calculo YO porque soy el unico que tiene mi
# party y mi equipo puesto (de ahi salen Encargos.poder, las stats de efecto y las clases).
# 'de_encargo' va como venga: lo pisa el host al construir el roster, que es quien tiene Game.encargos.
func _mis_filas_hogar() -> Array:
	var out: Array = []
	for pj in Game.plantilla:
		if String(pj.uid).is_empty():
			continue
		out.append(_fila_roster(pj, Identidad.id, Identidad.nombre))
	return out


# Mi hogar ha cambiado (he metido o sacado a alguien del equipo, o he fichado). No manda nada aqui:
# lo agrupa _process. Lo llaman Game.meter_en_equipo / sacar_del_equipo / fichar, que son el embudo
# por el que pasan las teclas, la taberna, el Hogar y el cupo de sesion.
func marcar_hogar_sucio() -> void:
	if Net.activo:
		_hogar_sucio = true


# Corre en EL HOST: un jugador me dice como esta su hogar AHORA.
@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _mi_hogar(z: Array) -> void:
	if not Net.es_host:
		return
	var filas: Array = Net.unzip_array(z)
	var quien := multiplayer.get_remote_sender_id()
	var identidad: String = Net._identidad_de_peer(quien)
	if identidad.is_empty():
		return
	var limpias: Array = []
	for f in filas:
		var fila := (f as Dictionary).duplicate()
		if String(fila.get("uid", "")).is_empty():
			continue
		# El dueño NO se cree lo que venga en el paquete: se pone el de quien lo manda. Mismo criterio
		# que en el resto de altas — si no, cualquiera podria colar filas a nombre de otro.
		fila["dueno"] = identidad
		limpias.append(fila)
	# Si no ha cambiado nada, NO se redifunde. Es la otra mitad del cerrojo del bucle: sin esto, dos
	# clientes en la misma sala se turnarian difundiendose para siempre.
	if _roster_ajeno.get(identidad) == limpias:
		return
	_roster_ajeno[identidad] = limpias
	_difundir_hogar()


func _fila_roster(pj: PersonajeData, dueno: String, dueno_nombre: String) -> Dictionary:
	# En_equipo se mira contra el equipo de SU dueño. Para los mios es Game.party; para los demas,
	# el `equipo` de su JugadorData, que puede ir hasta 60 s desfasado -- por eso la regla es que el
	# encargo gana y el equipo cede (ver _set_encargos) en vez de fiarse de este dato.
	var en_equipo: bool = Game.party.has(pj)
	if dueno != Identidad.id:
		var jd: JugadorData = Game.jugadores_mundo.get(dueno)
		# POR UID, no por instancia (10/10): el pj de la foto y los de su 'equipo' no son el mismo objeto al cargar.
		en_equipo = jd != null and jd.equipo.any(func(o) -> bool:
			return o is PersonajeData and String((o as PersonajeData).uid) == String(pj.uid))
	return {
		"uid": String(pj.uid), "nombre": pj.nombre, "level": pj.level,
		"dueno": dueno, "dueno_nombre": dueno_nombre,
		"en_equipo": en_equipo, "de_encargo": Game.encargos_grupo.esta_de_encargo(pj),
		# El poder viaja YA CALCULADO (el invitado no tiene el equipo del compañero para sacarlo) y
		# las STATS DE EFECTO van sueltas, porque el pronostico de recoleccion necesita la stat del
		# oficio persona a persona. Son cinco numeros: sale mas barato que pedirselas al host cada
		# vez que marcas una casilla.
		# TIENEN que ser las MISMAS que usa Encargos.resolver para la calidad (consolidado + su
		# plato): si aqui viajara otra cosa, el invitado veria una calidad prevista y le llegaria otra.
		"poder": int(round(Encargos.poder(pj))),
		"stats": {
			"fuerza": Game.excelia.stat_consolidado_eff("fuerza", pj),
			"resistencia": Game.excelia.stat_consolidado_eff("resistencia", pj),
			"destreza": Game.excelia.stat_consolidado_eff("destreza", pj),
			"agilidad": Game.excelia.stat_consolidado_eff("agilidad", pj),
			"magia": Game.excelia.stat_consolidado_eff("magia", pj),
		},
		# Las CLASES de combate que puede elegir hoy, tambien ya calculadas. Salen de lo que lleve
		# puesto (escudo, dagas, magias...) y el invitado no tiene su equipo, asi que si no viajan aqui
		# el desplegable de clase le sale vacio o mentiroso para los personajes del compañero.
		"clases": Encargos.clases_de(pj),
		"color": pj.color,
		# Su sitio en el equipo de SU dueño (-1 = no va): es lo que ordena a los nuevos al entrar en la
		# formacion comun. Para los de otro no se sabe desde aqui, y lo pisa la fila que manda su dueño.
		"pos_equipo": Game.party.find(pj) if dueno == Identidad.id else -1,
		# El ASPECTO de TODOS, porque el invitado no tiene los PersonajeData del compañero: los de equipo
		# con lo que llevan puesto (la formacion los dibuja de cuerpo entero) y los de casa solo la cara
		# (Encargos los pinta en su tarjeta; antes no viajaba y salian como un punto de color).
		# La FOTO no va aqui: pesa decenas de KB y el roster se difunde con cada cambio del hogar. Va su
		# huella, y la foto viaja UNA vez por maquina (Net.fotos: publicarla aqui es lo que la sube a la sala, o la
		# deja lista en ella para quien la pida).
		"aspecto": _aspecto_sin_foto(pj, en_equipo),
		"imagen_huella": Net.fotos.publicar_pj(pj),
	}


static func _aspecto_sin_foto(pj: PersonajeData, con_equipo: bool) -> Dictionary:
	var d: Dictionary = Game.escaparate.pj_a_dict(pj) if con_equipo else pj.aspecto_completo()
	d.erase("imagen")
	d.erase("imagen_huella")   # va una vez, en la fila (pj_de_fila)
	d["nombre"] = pj.nombre
	return d


# El PersonajeData de mentira de una fila del roster, con su foto si esta maquina la tiene. Es lo que
# pintan la formacion y Encargos para los personajes que no son de esta maquina. null si no trae aspecto.
func pj_de_fila(ficha: Dictionary) -> PersonajeData:
	var asp: Dictionary = ficha.get("aspecto", {})
	if asp.is_empty():
		return null
	var pj: PersonajeData = Game.escaparate.pj_de_dict(asp)
	# La foto, si esta maquina la tiene; si no, se pide y al llegar se repinta el hogar (_on_foto_llegada).
	var png: PackedByteArray = Net.fotos.pedir(int(ficha.get("imagen_huella", 0)))
	if not png.is_empty():
		pj.set_imagen(png)
	return pj


# Ha llegado una foto que sale en el roster: quien pinte el hogar, que se repinte con ella.
func _on_foto_llegada(huella: int) -> void:
	for f in roster_hogar():
		if int((f as Dictionary).get("imagen_huella", 0)) == huella:
			Net.hogar_cambiado.emit()
			return


# Lo que la UI del hogar tiene que listar como "gente disponible". En solitario se construye al
# vuelo; de cliente, el reflejo de lo que mando el host.
func roster_hogar() -> Array:
	if Net._soy_cliente():
		return _roster_mirror
	return _construir_roster()


func _identidad_de_peer(peer: int) -> String:
	return String(Net._identidades.get(peer, ""))


# El peer de una identidad, o 0 si no esta conectada. Es lo que decide cual de las DOS VIAS de la
# excelia se toma (ver Game.encargos_grupo.recoger_encargo): mandarsela, o escribirla en su JugadorData.
func peer_de_identidad(identidad: String) -> int:
	if identidad.is_empty() or not Net.activo:
		return 0
	for peer in Net._identidades:
		if String(Net._identidades[peer]) == identidad:
			return int(peer)
	return 0


# El host le manda a un jugador la excelia que se han ganado SUS personajes en un encargo.
func mandar_excelia(identidad: String, entradas: Array) -> void:
	var peer: int = Net.peer_de_identidad(identidad)
	if peer != 0:
		_set_excelia_encargo.rpc_id(peer, entradas)


# Corre en el DUEÑO. Aplica lo suyo a sus propios PersonajeData: son los unicos autoritativos.
@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_excelia_encargo(entradas: Array) -> void:
	var tocados: int = 0
	for g in entradas:
		var d := g as Dictionary
		var pj: PersonajeData = Game.pj_por_uid(String(d.get("uid", "")))
		if pj == null:
			# Puede pasar si el save de este jugador es anterior al uid y el backfill le puso otro.
			# Se avisa en vez de callarlo: perder excelia en silencio es de lo peor que puede hacer
			# un sistema que tarda ocho horas en dar su premio.
			push_warning("[encargos] llega excelia para un uid que no tengo: %s" % String(d.get("uid", "")))
			continue
		Game.excelia.ganar(String(d["abil"]), float(d["reto"]), float(d["base"]), float(d["max_reto"]), pj)
		tocados += 1
	if tocados > 0:
		Net._aviso_esquina("Los tuyos han vuelto de un encargo")


# Y el PARTE DE TRABAJO: las pasivas RNG y los contadores ocultos de los desarrollos. Va por su
# propio RPC pero por la MISMA via y el mismo motivo que la excelia — solo esta maquina tiene sus
# PersonajeData. Si esto solo se enganchara en Game.encargos_grupo.recoger_encargo, el compañero conectado se
# quedaria sin pasivas y sin contadores y no habria ni un error que lo dijera.
func mandar_partes_encargo(identidad: String, partes: Array) -> void:
	var peer: int = Net.peer_de_identidad(identidad)
	if peer != 0:
		_set_partes_encargo.rpc_id(peer, partes)


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_partes_encargo(partes: Array) -> void:
	for p in partes:
		var parte := p as Dictionary
		var pj: PersonajeData = Game.pj_por_uid(String(parte.get("uid", "")))
		if pj == null:
			push_warning("[encargos] llega un parte de trabajo para un uid que no tengo: %s"
				% String(parte.get("uid", "")))
			continue
		Game.encargos_grupo.aplicar_parte_encargo(parte, int(parte.get("piso", 1)), pj)


# --- COFRE de CONSUMIBLES (pociones/grimorios): stackeable, ruta -> cantidad -----------------

func meter_consumible_cofre(ruta: String, n: int) -> void:
	var quita: int = Game.consumo.quitar_consumible(load(ruta), n)   # sale de MI inventario
	if quita <= 0:
		return
	if Net._soy_cliente():
		_pedir_meter_consumible.rpc_id(1, IdsRed.de(ruta), quita)
	else:
		_apuntar_consumible(ruta, quita)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_meter_consumible(id: int, n: int) -> void:
	var ruta: String = IdsRed.ruta(id)   # por la red, su id (IdsRed)
	if ruta.is_empty():
		return
	if Net.es_host:
		_apuntar_consumible(ruta, n)


# Host o solitario: apunta en Game.cofre_consumibles (persiste).
func _apuntar_consumible(ruta: String, n: int) -> void:
	Game.cofre_consumibles[ruta] = int(Game.cofre_consumibles.get(ruta, 0)) + n
	_difundir_cofre_consumibles()


# vender=true: la TIENDA, igual que sacar_de_cofre.
func sacar_consumible_cofre(ruta: String, n: int, vender: bool = false) -> void:
	if Net._soy_cliente():
		_pedir_sacar_consumible.rpc_id(1, IdsRed.de(ruta), n, vender)
	else:
		_resolver_saca_consumible(ruta, n, 1, vender)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_sacar_consumible(id: int, n: int, vender: bool) -> void:
	var ruta: String = IdsRed.ruta(id)
	if ruta.is_empty():
		return
	if Net.es_host:
		_resolver_saca_consumible(ruta, n, multiplayer.get_remote_sender_id(), vender)


func _resolver_saca_consumible(ruta: String, n: int, quien: int, vender: bool = false) -> void:
	var hay: int = int(Game.cofre_consumibles.get(ruta, 0))
	var da: int = mini(hay, maxi(0, n))
	if da <= 0:
		return
	if hay - da <= 0:
		Game.cofre_consumibles.erase(ruta)
	else:
		Game.cofre_consumibles[ruta] = hay - da
	_difundir_cofre_consumibles()
	if quien == 1:
		_recibir_consumible(ruta, da, vender)
	else:
		_consumible_concedido.rpc_id(quien, IdsRed.de(ruta), da, vender)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _consumible_concedido(id: int, n: int, vender: bool) -> void:
	_recibir_consumible(IdsRed.ruta(id), n, vender)
	Net.hogar_cambiado.emit()


# Para vender NO pasa por el inventario: add_consumable descarta tochos leidos y copias de mas, y lo que
# ha salido del cofre tiene que cobrarse entero, unidad por unidad.
func _recibir_consumible(ruta: String, n: int, vender: bool) -> void:
	var c: Resource = load(ruta)
	if not vender:
		Game.consumo.add_consumable(c, n)
		return
	if not (c is ConsumableData):
		return
	var cobrado: int = Game.tienda.precio_venta_consumible(c) * n
	Game.tienda.ingresar(cobrado)
	Net.venta_cofre.emit("Vendes %s ×%d por %d monedas." % [(c as ConsumableData).nombre, n, cobrado])


func _difundir_cofre_consumibles() -> void:
	if Net.activo:
		_set_cofre_consumibles.rpc(IdsRed.claves_a_red(Game.cofre_consumibles))
	Net.hogar_cambiado.emit()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_cofre_consumibles(d: Dictionary) -> void:
	_cofre_consum_mirror = IdsRed.claves_de_red(d)   # {ruta: cuantas}, por la red con ids   # cliente: reflejo del cofre del host
	Net.hogar_cambiado.emit()


# --- BAUL de materiales compartido + candado del taller (hito 4) ------------------------------

# CONTADO: un dict por monton con su "n" (unas 700 entradas en vez de 19.000; PROTOCOLO 40).
func _almacen_dicts() -> Array:
	var out: Array = []
	for m in Game.baul.montones():
		out.append(Net.suelo._item_a_dict(m))
	return out


func _cargar_almacen(arr: Array) -> void:
	Game.baul.vaciar()
	for d in arr:
		var it := Net.suelo._item_de_dict(d)
		if it is MaterialItem:
			Game.baul.anadir(it)   # con su n
# ------------------------------------------------------------
#  EL TALLER, AL INSTANTE Y SIN DUPLICADOS (08/10/2026, lo pidio el usuario: "tiene que ser instant incluso por red", y
#  luego: "¿eso no hace que se pueda duplicar?").
#  Antes, cada accion de un CLIENTE cogia el candado y ESPERABA a que el host le prestara el baul ENTERO; al soltarlo lo
#  devolvia entero y el host lo repartia entero a todos: tres viajes de ~19.000 materiales por gastar 6 babas (~5 s).
#
#  Ahora el cliente tiene SIEMPRE el espejo al dia (le llegan los cambios en delta) y por cada accion:
#    1) pide PERMISO al host: un mensaje diminuto; el host lo da si nadie mas esta a mitad de una accion (si lo esta, se
#       reintenta solo un rato). Solo uno toca el baul a la vez -> nadie gasta lo mismo que otro, cero duplicados;
#    2) hace la accion sobre SU copia, al momento;
#    3) al soltar, manda SOLO LO QUE HA CAMBIADO (foto al abrir, diferencia al cerrar) y el host lo aplica y lo reparte.
#  La espera es un ping (~0,05-0,1 s) en vez de ~5 s. Los mensajes van por el mismo canal fiable y ORDENADO, asi que el
#  permiso llega siempre detras de los cambios que hubiera pendientes: con el permiso en la mano, el espejo esta al dia.
#
#  Los menus no cambian: siguen con 'await abrir_taller()' / cerrar_taller(). Lo que NO se puede es tener el permiso
#  cogido mientras un menu esta abierto (bloquearia al compañero): el hogar y la tienda lo piden por accion.
#  Si alguien se cae con el permiso en la mano, el host lo suelta solo a los PERMISO_MAX s.
# ------------------------------------------------------------
var _foto_taller: Dictionary = {}   # clave -> [cuantos, un MaterialItem de muestra] al abrir el taller
var _foto_activa := false
var _permiso_resp: int = 0          # cliente: 0 esperando, 1 concedido, -1 ocupado
var _permiso_desde: float = 0.0     # host: cuando se dio el permiso que esta en curso
const PERMISO_MAX := 5.0            # s que aguanta el host un permiso sin soltar (alguien que se cayo)
const PERMISO_ESPERA := 3.0         # s que reintenta un cliente (o el host) si esta ocupado


# ¿Lo tiene OTRO ahora mismo? (solo tiene sentido en el host). Lo usa el cobro de encargos para no meterse en medio.
func taller_ocupado() -> bool:
	return Net.activo and Net.es_host and _taller_dueno != 0 and _taller_dueno != 1


func abrir_taller() -> bool:
	if not Net.activo:
		return true   # solitario: el baul es tuyo y punto
	# Nada toca el baul sin tenerlo (ver EL BAUL, SOLO A QUIEN LO MIRA): la foto de abajo seria de un baul vacio.
	if not await necesito_baul():
		return false
	if _foto_activa:
		cerrar_taller()   # una accion anterior que no cerro: lo suyo se manda antes de empezar otra
	var t := 0.0
	if Net.es_host:
		# Si un cliente esta a mitad de una accion, el host espera a que suelte (un ping, normalmente).
		while taller_ocupado() and t < PERMISO_ESPERA:
			await get_tree().process_frame
			t += get_process_delta_time()
		if taller_ocupado():
			return false
		_taller_dueno = 1
	else:
		var concedido := false
		while not concedido and t < PERMISO_ESPERA:
			_permiso_resp = 0
			_pedir_permiso.rpc_id(1)
			while _permiso_resp == 0 and t < PERMISO_ESPERA:
				await get_tree().process_frame
				t += get_process_delta_time()
			concedido = _permiso_resp == 1
			if not concedido and _permiso_resp == -1:
				await get_tree().create_timer(0.05).timeout   # ocupado: reintenta en un momento
				t += 0.05
		if not concedido:
			return false
		_taller_dueno = multiplayer.get_unique_id()
	_foto_taller = _conteo_almacen()
	_foto_activa = true
	# LOS REPINTADOS DE RED APUNTADOS, YA: la accion que va a gastar tiene que ver el baul de ahora (la ficha del
	# taller recorta la seleccion al repintar). Ver MenuScaffold.repintar_al_final.
	MenuScaffold.repintar_pendientes()
	return true


# El permiso del HOST sin esperar (para quien no puede hacer 'await', como el cobro de encargos): false si un cliente
# esta a mitad de una accion.
func abrir_taller_host_ya() -> bool:
	if not Net.activo or not Net.es_host or taller_ocupado():
		return false
	if _foto_activa:
		cerrar_taller()
	_taller_dueno = 1
	_foto_taller = _conteo_almacen()
	_foto_activa = true
	MenuScaffold.repintar_pendientes()   # igual que abrir_taller
	return true


# Al acabar la accion: manda lo que ha cambiado y suelta el permiso (en el mismo mensaje).
func cerrar_taller() -> void:
	if not Net.activo:
		return
	if not _foto_activa:
		# Sin accion en curso no hay nada que soltar. OJO: no tocar _taller_dueno si es de OTRO (el host que cierra su
		# hogar mientras un cliente gasta le quitaria el permiso a media accion).
		if _taller_dueno == (1 if Net.es_host else multiplayer.get_unique_id()):
			_taller_dueno = 0
		return
	_foto_activa = false
	var delta: Dictionary = _delta(_foto_taller, _conteo_almacen())
	_foto_taller = {}
	if Net.es_host:
		_taller_dueno = 0
		if not ((delta["quitar"] as Array).is_empty() and (delta["poner"] as Array).is_empty()):
			for p in _con_baul:   # a los espejos: los que tienen el baul
				_aplicar_delta.rpc_id(p, IdsRed.a_red(delta["quitar"]), IdsRed.a_red(delta["poner"]))
			Net.hogar_cambiado.emit()
	else:
		_taller_dueno = 0
		_delta_al_host.rpc_id(1, IdsRed.a_red(delta["quitar"]), IdsRed.a_red(delta["poner"]))   # (vacio = solo soltar el permiso)


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _pedir_permiso() -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	if _taller_dueno != 0 and _taller_dueno != quien:
		_permiso_no.rpc_id(quien)
		return
	_taller_dueno = quien
	_permiso_desde = Time.get_ticks_msec() / 1000.0
	_permiso_ok.rpc_id(quien)


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _permiso_ok() -> void:
	_permiso_resp = 1


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _permiso_no() -> void:
	_permiso_resp = -1


# HOST: si alguien se queda con el permiso (se cayo a media accion), se suelta solo.
func _vigilar_permiso() -> void:
	if not Net.activo or not Net.es_host or not taller_ocupado():
		return
	if Time.get_ticks_msec() / 1000.0 - _permiso_desde > PERMISO_MAX:
		print("[hogar] %d no ha soltado el permiso del baul en %.0f s: lo suelto" % [_taller_dueno, PERMISO_MAX])
		_taller_dueno = 0


# La CLAVE de un material en el baul: lo que lo distingue de otro (su ficha, su calidad y su talla si es un pez).
static func _clave(m: MaterialItem) -> String:
	return Monton.clave_de(m)   # la del baul contado: ficha, calidad y talla a 0,1 cm


# La FOTO del baul para el delta del taller: ya va contado, asi que es leer los montones (antes, recorrer 19.000).
func _conteo_almacen() -> Dictionary:
	var out: Dictionary = {}
	for m in Game.baul.montones():
		if m == null:
			continue
		var uno: MaterialItem = Monton._copia(m)   # el modelo del delta, de UNA pieza (el n va aparte)
		out[_clave(m)] = [int(m.n), uno]
	return out


# {quitar: [[dict, n]], poner: [[dict, n]]} de 'antes' a 'despues'.
func _delta(antes: Dictionary, despues: Dictionary) -> Dictionary:
	var quitar: Array = []
	var poner: Array = []
	for k in antes:
		var n: int = int(antes[k][0]) - int(despues.get(k, [0])[0])
		if n > 0:
			quitar.append([Net.suelo._item_a_dict(antes[k][1]), n])
	for k in despues:
		var n: int = int(despues[k][0]) - int(antes.get(k, [0])[0])
		if n > 0:
			poner.append([Net.suelo._item_a_dict(despues[k][1]), n])
	return {"quitar": quitar, "poner": poner}


# Aplica un delta a MI baul. Devuelve cuantas unidades no se pudieron quitar (no habia; con el permiso no deberia pasar).
func _aplicar_delta_local(quitar: Array, poner: Array) -> int:
	var faltan: int = 0
	for q in quitar:
		var it: MaterialItem = Net.suelo._item_de_dict(q[0]) as MaterialItem
		if it == null:
			continue
		var pide: int = int(q[1])
		faltan += pide - Game.baul.quitar(it, pide)
	for p in poner:
		var it: MaterialItem = Net.suelo._item_de_dict(p[0]) as MaterialItem
		if it != null:
			Game.baul.anadir(it, int(p[1]))
	return faltan


# HOST: lo que ha gastado/añadido el cliente que tenia el permiso. Se aplica al baul bueno, se reparte a los DEMAS (el
# que lo manda ya lo tiene) y se suelta el permiso. Si algo no cuadra (no deberia, con el permiso), se le corrige entero.
@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _delta_al_host(quitar: Array, poner: Array) -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	if _taller_dueno == quien:
		_taller_dueno = 0
	if quitar.is_empty() and poner.is_empty():
		return
	quitar = IdsRed.de_red(quitar)
	poner = IdsRed.de_red(poner)
	var faltan: int = _aplicar_delta_local(quitar, poner)
	for p in _con_baul:
		if p != quien:
			_aplicar_delta.rpc_id(p, IdsRed.a_red(quitar), IdsRed.a_red(poner))
	if faltan > 0:
		push_warning("[hogar] %d unidades que gasto %d ya no estaban: le corrijo el baul" % [faltan, quien])
		_set_almacen.rpc_id(quien, Net.zip(_almacen_dicts()))
	Net.hogar_cambiado.emit()


# CLIENTE: un delta del host (lo que ha hecho otro).
@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _aplicar_delta(quitar: Array, poner: Array) -> void:
	_aplicar_delta_local(IdsRed.de_red(quitar), IdsRed.de_red(poner))
	Net.hogar_cambiado.emit()


# ¿Tengo YO el candado del taller ahora mismo? (o estoy en solitario). Lo consulta Game antes de
# tocar el baul compartido, como red de seguridad contra desincronizar desde una UI despistada.
func tengo_taller() -> bool:
	if not Net.activo:
		return true
	return _taller_dueno == multiplayer.get_unique_id()


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_almacen(z: Array) -> void:
	var bag: Array = Net.unzip_array(z)
	# No piso mi baul si soy YO quien tiene el taller prestado (estoy crafteando con el).
	if _taller_dueno == multiplayer.get_unique_id():
		return
	_cargar_almacen(bag)
	_baul_al_dia = true
	Net.hogar_cambiado.emit()


# ------------------------------------------------------------
#  EL BAUL, SOLO A QUIEN LO MIRA (29/10/2026, decision del jefe: "al abrirlo")
#  El baul son ~700 montones (~110 KB). Antes se mandaba ENTERO a cada uno al entrar, aunque bajara directo a la
#  mazmorra, y despues cada cambio a todos. Ahora el cliente lo PIDE la primera vez que abre algo que lo lee
#  (necesito_baul: los talleres, el hogar, la tienda, la pestaña Materiales del inventario) y abrir_taller, por donde
#  pasa todo lo que lo toca. Desde entonces la sala le manda sus cambios (_con_baul); a quien no lo ha pedido, nada.
# ------------------------------------------------------------
const PLAZO_BAUL := 5.0
var _baul_al_dia := false     # CLIENTE: me ha llegado el baul y me llegan sus cambios
var _baul_pedido := false     # CLIENTE: ya lo he pedido (no se pide dos veces)
var _con_baul: Dictionary = {}   # SALA: peer -> true, a quien se le mandan los cambios del baul


# ¿Tengo el baul? En solitario y en la sala, siempre (es el suyo).
func baul_al_dia() -> bool:
	return not Net._soy_cliente() or _baul_al_dia


# CLIENTE: el baul, pidiendolo la primera vez. Devuelve si lo tengo (false si la sala no contesta en PLAZO_BAUL).
func necesito_baul() -> bool:
	if baul_al_dia():
		return true
	if not _baul_pedido:
		_baul_pedido = true
		_quiero_baul.rpc_id(1)
	var t := 0.0
	while not _baul_al_dia and t < PLAZO_BAUL and Net._soy_cliente():
		await get_tree().process_frame
		t += get_process_delta_time()
	if not baul_al_dia():
		_baul_pedido = false   # que el siguiente intento lo vuelva a pedir
		Net._toast("El baúl de casa no responde: inténtalo de nuevo en un momento.")
	return baul_al_dia()


# SALA: alguien quiere el baul. Se le manda entero y desde ahora tambien sus cambios.
@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func _quiero_baul() -> void:
	var quien := multiplayer.get_remote_sender_id()
	if not Net.es_host or not Net._peers.has(quien):
		return
	_con_baul[quien] = true
	_set_almacen.rpc_id(quien, Net.zip(_almacen_dicts()))


func _olvidar_baul() -> void:
	_baul_al_dia = false
	_baul_pedido = false
	_con_baul.clear()


# --- RESERVA de materiales EN VIVO (profesiones concurrentes) --------------------------------

# Cuantas unidades de (mat_id, calidad) tiene reservadas OTRA gente ahora mismo (no cuento las mias:
# las mias ya estan reflejadas en mi propia seleccion). Lo consulta la UI: disponible = baul - esto.
func reservado_por_otros(mat_id: String, calidad: int) -> int:
	if not Net.activo:
		return 0
	var yo := multiplayer.get_unique_id()
	var clave := "%s|%d" % [mat_id, calidad]
	var total := 0
	for peer in _reservas:
		if peer != yo:
			total += int((_reservas[peer] as Dictionary).get(clave, 0))
	return total


# Publica MI seleccion en curso como reserva. 'claim' = {"mat_id|calidad": count}. En el host se
# aplica en local; en el cliente se le pide al host. En solitario no hace nada. Si no ha CAMBIADO
# respecto a lo ultimo que publiqué, no reenvia nada (los menus llaman esto en cada rebuild, y el
# rebuild lo dispara reservas_cambiadas: sin la deduplicacion seria un bucle).
func reservar(claim: Dictionary) -> void:
	if not Net.activo:
		return
	if _misma_reserva(claim, _mi_reserva_local):
		return
	_mi_reserva_local = claim.duplicate()
	if Net.es_host:
		_aplicar_reserva(multiplayer.get_unique_id(), claim)
	else:
		pedir_reserva.rpc_id(1, claim)


func _misma_reserva(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if int(b.get(k, -1)) != int(a[k]):
			return false
	return true


# Suelto todo lo que tenia reservado (al cerrar el menu o tras craftear).
func liberar_mis_reservas() -> void:
	reservar({})


@rpc("any_peer", "call_remote", "reliable", Canal.HOGAR)
func pedir_reserva(claim: Dictionary) -> void:
	if not Net.es_host:
		return
	_aplicar_reserva(multiplayer.get_remote_sender_id(), claim)


# Solo host: guarda la reserva de 'quien' CAPADA a lo que de verdad queda libre (baul menos lo que
# reservan los demas), y difunde el mapa entero. El capado mantiene la invariante suma(reservas)<=baul.
func _aplicar_reserva(quien: int, claim: Dictionary) -> void:
	var limpio: Dictionary = {}
	for clave in claim:
		var pide := int(claim[clave])
		if pide <= 0:
			continue
		var libre := _en_baul(String(clave)) - _reservado_por_otros_host(quien, String(clave))
		var dado := clampi(pide, 0, maxi(0, libre))
		if dado > 0:
			limpio[clave] = dado
	if limpio.is_empty():
		_reservas.erase(quien)
	else:
		_reservas[quien] = limpio
	_set_reservas.rpc(_reservas)
	Net.reservas_cambiadas.emit()


# Solo host: cuantas de 'clave' hay en el baul autoritativo (Game.baul).
func _en_baul(clave: String) -> int:
	var partes := clave.split("|")
	if partes.size() != 2:
		return 0
	var mat_id := partes[0]
	var cal := int(partes[1])
	var n := 0
	for m in Game.baul.montones():
		if m != null and m.data != null and String(m.data.id) == mat_id and int(m.calidad) == cal:
			n += int(m.n)
	return n


# Solo host: lo reservado por todos MENOS 'salvo', para 'clave' (usado al capar).
func _reservado_por_otros_host(salvo: int, clave: String) -> int:
	var total := 0
	for peer in _reservas:
		if peer != salvo:
			total += int((_reservas[peer] as Dictionary).get(clave, 0))
	return total


@rpc("authority", "call_remote", "reliable", Canal.HOGAR)
func _set_reservas(todas: Dictionary) -> void:
	# El ECO de mi propia reserva vuelve por aqui: yo la pido, el host la aplica y me difunde el mapa
	# entero, que ya incluye lo que acabo de mandar. Si NADA ha cambiado respecto a lo que ya tenia,
	# emitir despertaria un rebuild en cada menu abierto por nada — y ese rebuild puede volver a
	# publicar. Es un cortafuegos: el bucle de verdad se corta en quien publica (ver forge_menu
	# _claim_reserva), pero esto lo hace imposible desde el otro lado.
	if _mismas_reservas(todas, _reservas):
		return
	_reservas = todas.duplicate(true)
	Net.reservas_cambiadas.emit()


# ¿Los dos mapas de reservas dicen lo MISMO? peer a peer, reusando la comparacion de una sola
# reserva. Las claves son ids de peer, asi que basta con que coincidan los peers y sus dicts.
func _mismas_reservas(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for peer in a:
		if not b.has(peer):
			return false
		if not _misma_reserva(a[peer] as Dictionary, b[peer] as Dictionary):
			return false
	return true


# EL HOGAR, agrupado por frame (ver _hogar_sucio): publicar tu equipo no tiene nada que ver con estar en
# la mazmorra, asi que no mira ni si soy host ni si hay expedicion.
func _process(delta: float) -> void:
	_vigilar_permiso()   # el permiso del baul que nadie suelta (ver EL TALLER, AL INSTANTE)
	if not _hogar_sucio:
		return
	_hogar_sucio = false
	if Net._soy_cliente():
		# Al hacer sus filas sube las fotos que falten (_fila_roster). Solo si han CAMBIADO (29/10: ~9 KB cada vez; la
		# sala ya las tiraba si eran iguales, pero viajaban) y comprimidas.
		var filas: Array = _mis_filas_hogar()
		if _cambio("mi_hogar", filas):
			_mi_hogar.rpc_id(1, Net.zip(filas))
	elif Net.es_host:
		_difundir_hogar()
