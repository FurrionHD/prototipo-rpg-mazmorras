# ============================================================
#  net_cartera.gd  (hijo de Net: Net.cartera; sin class_name, net.gd lo carga por preload)
#  LA CARTERA LA DECIDE LA SALA (SALA DUENA, tanda 1, 04/12). Dinero, bolsa, cristales, carbon, pociones, cebo, llama.
#
#  LA REGLA (del jefe, 04/12): TODO es de la sala y el cliente ESPERA. El cliente nunca cambia su cartera: manda QUE
#  quiere hacer (pedir("comprar_consumible", [ruta, n])), la sala lo comprueba y lo hace sobre SU copia del jugador
#  (Game.grupo.jugadores_mundo[identidad]) y le contesta con la cartera ENTERA, que el cliente pinta tal cual.
#
#  COMO UN SERVIDOR DE VERDAD:
#  - CADA PETICION LLEVA UN NUMERO UNICO (sesion de este proceso + contador). Si la misma llega dos veces, la sala
#    devuelve la respuesta que ya dio y NO la vuelve a aplicar: nada se compra ni se cobra dos veces.
#  - LA SALA LO COMPRUEBA TODO: el cliente solo dice QUE quiere; precios, cantidades, si lo tienes y si esta a la venta
#    los mira la sala (cartera_ops.gd). Un cliente trucado no consigue nada que no pudiera conseguir jugando.
#  - UNA A LA VEZ: la sala es un solo hilo y cada peticion se hace entera sin esperas (montar, hacer, desmontar): dos
#    jugadores que compran lo ultimo a la vez no se pisan; el segundo ve que ya no hay.
#  - VERSION: cada respuesta lleva la version de la cartera; el cliente tira la que llegue mas vieja que la ultima que
#    pinto. Y el numero de la SALA (cambia si la sala se reinicia) para no comparar versiones de dos salas distintas.
#  - SI NO CONTESTA A TIEMPO (PLAZO), no se cambia nada: el que pidio recibe "sin respuesta" y la cartera sigue como
#    la ultima que dijo la sala.
#  - SI LA OPERACION FALLA A MEDIAS (devuelve no, o un error del script la corta), la cartera del jugador se queda
#    EXACTAMENTE como estaba: solo se guarda en su JugadorData si salio bien.
#  - REGISTRO: cada movimiento sale en el log de la sala ([cartera] quien, que, con que, dinero antes -> despues).
#
#  SIN RED (pruebas, herramientas) o EN LA PROPIA SALA: pedir() hace la operacion aqui mismo, sobre Game, con la misma
#  respuesta. Asi el juego y las pruebas usan el MISMO camino.
#
#  Canal PARTIDA: va en orden con el estado (_mi_estado) y el guardado del jugador, que tambien son de su cartera.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Cartera := preload("res://scripts/core/game/cartera_jd.gd")
const _Ops := preload("res://scripts/core/game/cartera_ops.gd")

# EL PUENTE (TEMPORAL, 04/12): mientras quede UNA entrada a la bolsa que se haga en el juego del jugador (minar, extraer,
# pescar, recoger, hogar, taller...), la copia de la sala va atrasada hasta el siguiente _mi_estado, y contestar con ella
# BORRABA ese botin. Con el puente, cada peticion lleva la cartera del cliente y la sala parte de ella: se fia igual que
# ya se fia de _mi_estado, asi que LA SALA AUN NO MANDA DE VERDAD. La tanda 1 no esta cerrada hasta ponerlo a false
# (con todas las entradas por la sala y _mi_estado sin cartera) y borrarlo.
const PUENTE := true
const PLAZO := 10.0            # segundos esperando a la sala antes de dar la peticion por perdida
const RECUERDA := 64           # respuestas que la sala recuerda por jugador (para las peticiones repetidas)

# Se emite en el CLIENTE cada vez que la sala le cambia la cartera (para repintar menus y HUD).
signal cambiada

# --- CLIENTE ---
var _sesion: String = ""               # numero de este proceso: las peticiones de antes de reiniciar no se confunden
var _contador: int = 0
var _esperando: Dictionary = {}        # id -> {"hecho": bool, "r": Dictionary}
var _version_pintada: int = -1
var _sala_pintada: String = ""
var _cola: Array = []                  # una peticion a la vez: las demas esperan su turno, en orden

# --- SALA ---
var _sala_id: String = ""
var _version: Dictionary = {}          # identidad -> version de su cartera
var _recuerdo: Dictionary = {}         # identidad -> {id: respuesta}
var _recuerdo_orden: Dictionary = {}   # identidad -> [ids], para olvidar las viejas


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	_sesion = "%x" % r.randi()
	_sala_id = "%x" % r.randi()


# ============================================================
#  EL CLIENTE PIDE
# ============================================================

# Pide una operacion de la cartera y ESPERA a la sala. Devuelve {"ok": bool, "msg": String, "res": Variant}.
# "msg" es el motivo si no se pudo (sin dinero, no esta a la venta, sin respuesta...).
func pedir(op: String, args: Array = []) -> Dictionary:
	if not _hay_sala():
		return _Ops.ejecutar(op, args)
	# UNA A LA VEZ: si ya hay una en vuelo, espero mi turno (en orden de llegada).
	var turno := {}
	_cola.append(turno)
	while _cola.front() != turno:
		await get_tree().process_frame
	_contador += 1
	var id := "%s:%d" % [_sesion, _contador]
	var espera := {"hecho": false, "r": {}}
	_esperando[id] = espera
	_pedir_op.rpc_id(1, id, op, Net.zip(args), mia())
	var limite: float = Time.get_ticks_msec() / 1000.0 + PLAZO
	while not bool(espera["hecho"]) and Time.get_ticks_msec() / 1000.0 < limite and _hay_sala():
		await get_tree().process_frame
	_esperando.erase(id)
	_cola.pop_front()
	if not bool(espera["hecho"]):
		push_warning("[cartera] la sala no contesto a %s (%s)" % [op, id])
		return {"ok": false, "msg": "sin_respuesta", "res": null}
	return espera["r"]


# GASTAR UNO de mi bolsa fuera de la pelea (pocion, plato, libro, piedra). Con cerrojo: el segundo clic mientras la sala
# contesta no gasta otro.
var _gastando := false

func gastar(c: ConsumableData) -> bool:
	if c == null or _gastando:
		return false
	_gastando = true
	var r: Dictionary = await pedir("gastar_consumible", [c.resource_path])
	_gastando = false
	return bool(r.get("ok", false))


# Mi cartera de ahora, para el PUENTE ([] cuando se quite).
func mia() -> Array:
	if not PUENTE:
		return []
	var jd := JugadorData.new()
	_Cartera.a_jd(jd)
	return Net.zip(_Cartera.a_red(jd))


func _adoptar(jd: JugadorData, cartera_z: Array) -> void:
	if PUENTE and not cartera_z.is_empty():
		var d: Dictionary = Net.unzip_dict(cartera_z)
		if d.has("dinero"):
			_Cartera.de_red(d, jd)


func _hay_sala() -> bool:
	return Net.activo and not Net.es_host and multiplayer.multiplayer_peer != null


@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _respuesta(id: String, r: Dictionary, cartera_z: Array, version: int, sala: String) -> void:
	# La cartera se pinta SOLO si es mas nueva que la ultima pintada (o es de otra sala: la sala se reinicio).
	if sala != _sala_pintada or version > _version_pintada:
		_sala_pintada = sala
		_version_pintada = version
		_Cartera.aplicar_red(Net.unzip_dict(cartera_z))
		cambiada.emit()
	if _esperando.has(id):
		_esperando[id]["r"] = r
		_esperando[id]["hecho"] = true


# Al entrar a otra sala (o volver a entrar), la version vuelve a empezar.
func olvidar_versiones() -> void:
	_version_pintada = -1
	_sala_pintada = ""


# ============================================================
#  LA SALA DECIDE
# ============================================================

@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _pedir_op(id: String, op: String, args_z: Array, cartera_z: Array = []) -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	var identidad := String(Net._identidades.get(quien, ""))
	var jd = Game.grupo.jugadores_mundo.get(identidad) if identidad != "" else null
	if not (jd is JugadorData):
		_respuesta.rpc_id(quien, id, {"ok": false, "msg": "sin_jugador", "res": null}, Net.zip({}), -1, _sala_id)
		return
	if _Ops.SOLO_SALA.has(op):   # las de la pelea las pide la sala al resolver tu turno, no tu
		_respuesta.rpc_id(quien, id, {"ok": false, "msg": "op_desconocida", "res": null}, Net.zip(_Cartera.a_red(jd)),
			int(_version.get(identidad, 0)), _sala_id)
		return
	# REPETIDA: la misma respuesta de antes, sin volver a hacerla.
	var mias: Dictionary = _recuerdo.get(identidad, {})
	var r: Dictionary
	if mias.has(id):
		r = mias[id]
	else:
		_adoptar(jd as JugadorData, cartera_z)
		r = ejecutar_para(jd as JugadorData, op, Net.unzip_array(args_z))
		_recordar(identidad, id, r)
	_respuesta.rpc_id(quien, id, r, Net.zip(_Cartera.a_red(jd)), int(_version.get(identidad, 0)), _sala_id)



# LA OPERACION SOBRE UN JUGADOR: montar su cartera en Game, hacerla con la funcion de siempre, y guardarla en su
# JugadorData SOLO si salio bien. Sin awaits: nada se puede colar en medio. Game se queda vacio al acabar (en la sala
# no es de nadie): asi la cartera de uno nunca se le queda puesta al siguiente.
func ejecutar_para(jd: JugadorData, op: String, args: Array) -> Dictionary:
	var antes: int = jd.dinero
	_Cartera.de_jd(jd)
	var r: Variant = _Ops.ejecutar(op, args)
	var ok: bool = r is Dictionary and bool((r as Dictionary).get("ok", false))
	if ok:
		_Cartera.a_jd(jd)
		_version[jd.id] = int(_version.get(jd.id, 0)) + 1
	_vaciar_game()
	if not (r is Dictionary):
		r = {"ok": false, "msg": "error", "res": null}
	print("[cartera] %s %s %s -> %s · dinero %d -> %d" % [jd.id, op, str(args).left(120),
		"ok" if ok else "NO (%s)" % str((r as Dictionary).get("msg", "")), antes, jd.dinero])
	return r


# LA SALA COBRA POR SU CUENTA (la pelea: beber, untar, cargar municion al resolver el turno de 'peer') y le EMPUJA la
# cartera nueva (sin peticion pendiente: entra por la version). peer 0/1 o sin red = mi propia cartera (el anfitrion
# que juega en el LAN de antes, o las pruebas sin red).
func cobrar_de(peer: int, op: String, args: Array, cartera_z: Array = []) -> Dictionary:
	if not Net.activo or not Net.es_host or peer <= 1:
		return _Ops.ejecutar(op, args)
	var identidad := String(Net._identidades.get(peer, ""))
	var jd = Game.grupo.jugadores_mundo.get(identidad) if identidad != "" else null
	if not (jd is JugadorData):
		return {"ok": false, "msg": "sin_jugador", "res": null}
	_adoptar(jd as JugadorData, cartera_z)
	var r: Dictionary = ejecutar_para(jd as JugadorData, op, args)
	_respuesta.rpc_id(peer, "", r, Net.zip(_Cartera.a_red(jd)), int(_version.get(identidad, 0)), _sala_id)
	return r


func _recordar(identidad: String, id: String, r: Dictionary) -> void:
	var mias: Dictionary = _recuerdo.get(identidad, {})
	var orden: Array = _recuerdo_orden.get(identidad, [])
	mias[id] = r
	orden.append(id)
	while orden.size() > RECUERDA:
		mias.erase(orden.pop_front())
	_recuerdo[identidad] = mias
	_recuerdo_orden[identidad] = orden


func _vaciar_game() -> void:
	_Cartera.de_jd(JugadorData.new())
