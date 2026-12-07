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
const _Cuenta := preload("res://scripts/core/game/cartera_cuenta.gd")
const _Ops := preload("res://scripts/core/game/cartera_ops.gd")

# LO DECLARADO: si la cartera cambia en el juego del jugador SIN pasar por la sala, le llega como DIFERENCIA ("+1 pocion, -50
# monedas"), numerada (cartera_cuenta.gd). Desde que todo se pide (04/12) ya no deberia pasar nunca: la sala NO LA ACEPTA, lo
# apunta como RECHAZADO y le devuelve su cartera. Solo vale con trampas: el panel de desarrollo y las pruebas (net_ficha.PANEL_DESARROLLO).
const DECLARA_CADA := 0.25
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
var _sincro := false                   # la sala ya me ha dado mi ficha: hay una cuenta de partida
var _base: Dictionary = {}             # la cuenta que la sala tiene o va a tener (con lo ya declarado)
var _sello: Array = []
var _declarado: Array = []             # [numero, diferencia] mandadas y sin acuse
var _n_declarado: int = 0
var _t_declara: float = 0.0

# --- SALA ---
var _sala_id: String = ""
var _version: Dictionary = {}          # identidad -> version de su cartera
var _acuse: Dictionary = {}            # identidad -> [sesion, ultima diferencia sumada]
var _arena: Dictionary = {}            # identidad -> {"jd": copia de su ficha, "peer"}: la cartera de mentira de la arena
var _arena_salio: Dictionary = {}      # identidad -> true: ha dicho que sale y su lugar aun no lo dice
var peticionario: int = 0              # el peer de la operacion en curso (0 = ninguno): lo leen las operaciones del mapa
var jd_actual: JugadorData = null      # y su ficha
var _avisos = null                     # Array mientras una operacion corre en la sala: los avisos de "has recogido"
var _recuerdo: Dictionary = {}         # identidad -> {id: respuesta}
var _recuerdo_orden: Dictionary = {}   # identidad -> [ids], para olvidar las viejas


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	_sesion = "%x" % r.randi()
	_sala_id = "%x" % r.randi()
	multiplayer.peer_disconnected.connect(func(peer: int):   # se fue desde la arena: lo de alli se tira
		for k in _arena.keys():
			if int(_arena[k]["peer"]) == peer:
				_arena.erase(k))


# ============================================================
#  EL CLIENTE PIDE
# ============================================================

# Pide una operacion de la cartera y ESPERA a la sala. Devuelve {"ok": bool, "msg": String, "res": Variant}.
# "msg" es el motivo si no se pudo (sin dinero, no esta a la venta, sin respuesta...).
func pedir(op: String, args: Array = []) -> Dictionary:
	if not _hay_sala():
		if Net.activo and not Net.es_host and Net.mundo_compartido:
			return {"ok": false, "msg": "sin_jugador", "res": null}   # entrando: aun no tengo mi ficha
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
	declarar()   # lo mio sin contar va por delante, en el mismo canal
	Net.ficha.declarar()
	_pedir_op.rpc_id(1, id, op, Net.zip(args))
	var limite: float = Time.get_ticks_msec() / 1000.0 + PLAZO
	while not bool(espera["hecho"]) and Time.get_ticks_msec() / 1000.0 < limite and _hay_sala():
		await get_tree().process_frame
	_esperando.erase(id)
	_cola.pop_front()
	if not bool(espera["hecho"]):
		push_warning("[cartera] la sala no contesto a %s (%s)" % [op, id])
		return {"ok": false, "msg": "sin_respuesta", "res": null}
	return espera["r"]


# Pedir algo del BAUL del hogar: si otro esta a mitad de una accion, se reintenta un rato antes de decir que no.
func pedir_baul(op: String, args: Array = []) -> Dictionary:
	var limite: int = Time.get_ticks_msec() + int(Net.hogar.PERMISO_ESPERA * 1000.0)
	var r: Dictionary = await pedir(op, args)
	while String(r.get("msg", "")) == "ocupado" and Time.get_ticks_msec() < limite:
		await get_tree().create_timer(0.1).timeout
		r = await pedir(op, args)
	return r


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


func _hay_sala() -> bool:
	return _sincro and Net.activo and not Net.es_host and multiplayer.multiplayer_peer != null


# LA SALA ME HA DADO MI FICHA (net_partida._tu_jugador): de esta cuenta se parte. Va con lo que MANDO ELLA, antes de
# adoptarla: lo que cambie al adoptarla (migraciones) se declara como cualquier otra diferencia.
func empezar(jd: JugadorData) -> void:
	_base = _Cuenta.de_jd(jd)
	_sello = []
	_declarado.clear()
	_version_pintada = -1
	_sala_pintada = ""
	_sincro = true


func olvidar() -> void:
	_sincro = false
	_declarado.clear()


func _process(delta: float) -> void:
	_t_declara += delta
	if _t_declara >= DECLARA_CADA:
		_t_declara = 0.0
		declarar()


# LA ARENA NO DEJA HUELLA (Game.dev, arena_foto.gd: al salir todo vuelve a como estaba). En la sala tampoco: mientras
# estoy dentro trabaja con una COPIA de mi ficha, y al salir la tira y me manda la de verdad. Va por este canal para ir en
# orden con las peticiones.
func arena(dentro: bool) -> void:
	if not _hay_sala():
		return
	if dentro:
		declarar()
		Net.ficha.declarar()
	else:   # Game ya es el de antes de entrar: de ahi se parte
		_base = _Cuenta.de_game()
		_sello = []
		_declarado.clear()
		Net.ficha.rebase()
	_en_arena.rpc_id(1, dentro)


# Le cuento a la sala lo que ha cambiado aqui sin pasar por ella.
func declarar() -> void:
	if not _hay_sala():
		return
	var ahora: Array = _Cuenta.sello()
	if ahora == _sello:
		return
	_sello = ahora
	var cuenta: Dictionary = _Cuenta.de_game()
	var dif: Dictionary = _Cuenta.restar(cuenta, _base)
	if dif.is_empty():
		return
	_n_declarado += 1
	_base = cuenta
	_declarado.append([_n_declarado, dif])
	_declaro.rpc_id(1, _sesion, _n_declarado, Net.zip(dif), Net.ficha.trampas)


@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _respuesta(id: String, r: Dictionary, cartera_z: Array, version: int, sala: String, acuse: int = 0) -> void:
	# La cartera se pinta SOLO si es mas nueva que la ultima pintada (o es de otra sala: la sala se reinicio).
	if _sincro and version >= 0 and (sala != _sala_pintada or version > _version_pintada):
		_sala_pintada = sala
		_version_pintada = version
		_pintar(Net.unzip_dict(cartera_z), acuse)
		cambiada.emit()
	Net.ficha.recibir(r.get("dif", {}))   # lo que ha cambiado en mi ficha, antes de soltar a quien espera
	for a in r.get("avisos", []):
		Game.recolectar._aviso_recogida(String(a[0]), int(a[1]), String(a[2]))
	if _esperando.has(id):
		_esperando[id]["r"] = r
		_esperando[id]["hecho"] = true


# Mi cartera = la de la sala + lo declarado que aun no habia sumado + lo que acaba de cambiar aqui sin declarar.
func _pintar(d: Dictionary, acuse: int) -> void:
	_declarado = _declarado.filter(func(x): return int(x[0]) > acuse)
	var sin_declarar: Dictionary = _Cuenta.restar(_Cuenta.de_game(), _base)
	_base = d.get("cuenta", {})
	for x in _declarado:
		_base = _Cuenta.sumar(_base, x[1])
	_Cuenta.a_game(_Cuenta.sumar(_base, sin_declarar))
	Game.materiales_vistos.merge(d.get("vistos", {}))
	Game.registro_pesca = (d.get("pesca", {}) as Dictionary).duplicate(true)
	if d.has("cebo"):
		Game.consumo._cargar_cebo(String(d["cebo"]))
	if d.has("llama"):
		Game.lampara_llama = float(d["llama"][0])
		Game.lampara_llama_total = float(d["llama"][1])


# ============================================================
#  LA SALA DECIDE
# ============================================================

# La ficha con la que se trabaja: la suya, o la copia si esta en la ARENA. null = no se puede ahora.
func _jd_de(peer: int) -> JugadorData:
	var identidad := String(Net._identidades.get(peer, ""))
	var en: bool = String(Net._peers.get(peer, {}).get("lugar", "")) == "piso:%d" % Game.reloj_pisos.PISO_ARENA
	if not en:
		_arena_salio.erase(identidad)
	elif _arena_salio.has(identidad):
		return null   # ha dicho que sale y sigue alli: lo de la arena no puede caer en su ficha de verdad
	elif not _arena.has(identidad):
		_abrir_arena(identidad, peer)
	return _ficha(identidad)


func _ficha(identidad: String) -> JugadorData:
	if _arena.has(identidad):
		return _arena[identidad]["jd"]
	return (Game.grupo.jugadores_mundo.get(identidad) as JugadorData) if identidad != "" else null


func _abrir_arena(identidad: String, peer: int) -> void:
	var suya: JugadorData = Game.grupo.jugadores_mundo.get(identidad) as JugadorData
	if suya == null:
		return
	_arena[identidad] = {"jd": preload("res://scripts/core/game/ficha_montar.gd").copia(suya), "peer": peer}


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _en_arena(dentro: bool) -> void:
	if not Net.es_host:
		return
	var peer := multiplayer.get_remote_sender_id()
	var identidad := String(Net._identidades.get(peer, ""))
	if not (Game.grupo.jugadores_mundo.get(identidad) is JugadorData):
		return
	if dentro:
		if not preload("res://scripts/net/vale_sala.gd").desarrollo():
			print("[cartera] %d dice que entra en la arena sin el panel: no" % peer)   # (pasada 07/12: lo gastado no contaria)
			return
		if not _arena.has(identidad):
			_arena_salio.erase(identidad)
			_abrir_arena(identidad, peer)
		return
	_arena.erase(identidad)
	_arena_salio[identidad] = true
	_version[identidad] = int(_version.get(identidad, 0)) + 1
	_mandar(peer, "", {"ok": true, "msg": "", "res": null}, _ficha(identidad))


# El que va en cabeza del grupo de ese jugador, en su ficha de la sala (null si no hay).
func lider_de(peer: int) -> PersonajeData:
	var jd: JugadorData = _jd_de(peer)
	if jd == null or jd.equipo.is_empty():
		return null
	return jd.equipo[clampi(jd.lider_pos, 0, jd.equipo.size() - 1)] as PersonajeData


# Le mando su cartera a un jugador, con la respuesta a su peticion (id "" = no la pidio: se la empujo).
func _contestar(peer: int, id: String, r: Dictionary) -> void:
	var jd: JugadorData = _jd_de(peer)
	if jd == null:
		_respuesta.rpc_id(peer, id, r, Net.zip({}), -1, _sala_id)
		return
	_mandar(peer, id, r, jd)


func _mandar(peer: int, id: String, r: Dictionary, jd: JugadorData) -> void:
	var ac: Array = _acuse.get(jd.id, ["", 0])
	_respuesta.rpc_id(peer, id, r, Net.zip(_Cartera.a_red(jd)), int(_version.get(jd.id, 0)), _sala_id, int(ac[1]))


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _pedir_op(id: String, op: String, args_z: Array) -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	var jd: JugadorData = _jd_de(quien)
	if jd == null:
		_contestar(quien, id, {"ok": false, "msg": "sin_jugador", "res": null})
		return
	if _Ops.SOLO_SALA.has(op):   # las de la pelea las pide la sala al resolver tu turno, no tu
		_contestar(quien, id, {"ok": false, "msg": "op_desconocida", "res": null})
		return
	# REPETIDA: la misma respuesta de antes, sin volver a hacerla.
	var mias: Dictionary = _recuerdo.get(jd.id, {})
	if not mias.has(id):
		_recordar(jd.id, id, ejecutar_para(jd, op, Net.unzip_array(args_z), quien))
		mias = _recuerdo[jd.id]
	_contestar(quien, id, mias[id])


# Una diferencia que el jugador hizo en su juego: se rechaza y se le manda la buena. Con trampas (desarrollo) se SUMA, una vez.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _declaro(sesion: String, n: int, z: Array, con_trampas: bool = false) -> void:
	if not Net.es_host:
		return
	var peer := multiplayer.get_remote_sender_id()
	var jd: JugadorData = _jd_de(peer)
	var dif: Dictionary = Net.unzip_dict(z)
	if jd == null or dif.is_empty():
		return
	var ac: Array = _acuse.get(jd.id, ["", 0])
	if String(ac[0]) == sesion and n <= int(ac[1]):
		return
	_acuse[jd.id] = [sesion, n]
	_version[jd.id] = int(_version.get(jd.id, 0)) + 1
	if not (con_trampas and Net.ficha.PANEL_DESARROLLO):
		print("[cartera] %s RECHAZADO %s" % [jd.id, _Cuenta.texto(dif)])
		_contestar(peer, "", {"ok": false, "msg": "rechazado", "res": null})
		return
	_Cartera.de_jd(jd)
	_Cuenta.a_game(_Cuenta.sumar(_Cuenta.de_game(), dif))
	_Cartera.a_jd(jd)
	_vaciar_game()
	print("[cartera] %s DECLARADO %s" % [jd.id, _Cuenta.texto(dif)])


# LA OPERACION SOBRE UN JUGADOR: montar su cartera en Game, hacerla con la funcion de siempre, y guardarla en su
# JugadorData SOLO si salio bien. Sin awaits: nada se puede colar en medio. Game se queda vacio al acabar (en la sala
# no es de nadie): asi la cartera de uno nunca se le queda puesta al siguiente.
func ejecutar_para(jd: JugadorData, op: String, args: Array, peer: int = 0) -> Dictionary:
	return con_cartera(jd, op + " " + str(args).left(120), _Ops.ejecutar.bind(op, args), peer)


func con_cartera(jd: JugadorData, que: String, hacer: Callable, peer: int = 0) -> Dictionary:
	var antes: int = jd.dinero
	_Cartera.de_jd(jd)
	peticionario = peer
	jd_actual = jd
	_avisos = []
	var r: Variant = hacer.call()
	if not (r is Dictionary):
		r = {"ok": false, "msg": "error", "res": null}
	var ok: bool = bool((r as Dictionary).get("ok", false))
	if ok:
		_Cartera.a_jd(jd)
		_version[jd.id] = int(_version.get(jd.id, 0)) + 1
		if not (_avisos as Array).is_empty():
			r["avisos"] = _avisos
	_avisos = null
	peticionario = 0
	jd_actual = null
	_vaciar_game()
	print("[cartera] %s %s -> %s · dinero %d -> %d" % [jd.id, que,
		"ok" if ok else "NO (%s)" % str((r as Dictionary).get("msg", "")), antes, jd.dinero])
	return r


# Los avisos de "has recogido X" que salen mientras la sala hace la operacion: van con la respuesta, a SU pantalla
# (los pide Game.recolectar._aviso_recogida). Devuelve si se lo ha quedado.
func captura_aviso(nombre: String, cantidad: int, calidad: String) -> bool:
	if _avisos == null:
		return false
	(_avisos as Array).append([nombre, cantidad, calidad])
	return true


# LA SALA COBRA O DA POR SU CUENTA (la pelea: beber, untar, cargar; lo que recoges del suelo) y le EMPUJA la cartera.
# peer 0/1 o sin red = mi propia cartera (las pruebas sin red).
func cobrar_de(peer: int, op: String, args: Array) -> Dictionary:
	if not Net.activo or not Net.es_host or peer <= 1:
		return _Ops.ejecutar(op, args)
	var jd: JugadorData = _jd_de(peer)
	if jd == null:
		return {"ok": false, "msg": "sin_jugador", "res": null}
	var r: Dictionary = ejecutar_para(jd, op, args, peer)
	_contestar(peer, "", r)
	return r


# La municion que vuelve de una pelea va a SU bolsa (la de la sala), este conectado o no: sale del lote de desgaste.
func devolver_municion(identidad: String, lote: Array) -> void:
	Net.ficha.vivido(identidad, lote)
	var lista: Array = []
	for d in lote:
		for par in (d as Dictionary).get("municion", []):
			lista.append([IdsRed.ruta(int(par[0])), int(par[1])])
		(d as Dictionary).erase("municion")
	var jd: JugadorData = _ficha(identidad)
	if lista.is_empty() or jd == null:
		return
	var peer: int = Net.peer_de_identidad(identidad)
	var r: Dictionary = ejecutar_para(jd, "devolver_municion", lista, peer)
	if peer > 1:
		_contestar(peer, "", r)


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
