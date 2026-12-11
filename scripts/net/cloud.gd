# ============================================================
#  cloud.gd  (autoload "Nube")
#  EL CERROJO del mundo compartido. Un mundo lo puede abrir cualquiera, pero solo UNO a la vez:
#  quien lo abre se lleva el cerrojo y el save; quien llega despues no abre nada, SE UNE al que lo
#  tiene. O sea que el cerrojo es a la vez el DIRECTORIO DE SALAS, y por eso la direccion del host
#  vive DENTRO del registro del cerrojo (se escribe al abrir, se borra al cerrar): nunca se reparte
#  la IP del que jugo ayer, y como se publica de nuevo en cada apertura, siempre es la de ahora.
#
#  ⚠ ESTO NO SUSTITUYE A HAMACHI. La partida sigue siendo ENet directo entre las dos maquinas
#  (Net.hostear / Net.unirse). Lo que desaparece es ESCRIBIR la IP, no la necesidad de que esa IP
#  sea alcanzable.
#
#  FASE 1: toda la maquina de estados contra un almacen FALSO LOCAL (user://nube_test/), sin cuenta,
#  sin Cloudflare y sin red. FASE 2 (21/09/2026): el mismo objeto hablando HTTP con el Worker de
#  Cloudflare (servidor/nube, un Durable Object por mundo con el save dentro en trozos); solo cambia
#  `almacen` (ver URL_NUBE), porque las operaciones y sus respuestas son las mismas.
#
#  Por eso las funciones publicas son COROUTINES (`await Nube.abrir(...)`) aunque el almacen falso
#  responda al instante: el dia que detras haya un HTTPRequest, quien llama no cambia.
#
#  LAS TRES REGLAS DEL CERROJO, que es donde se falla:
#    1. ARRENDAMIENTO CON LATIDO, no candado eterno. Si solo se soltara al cerrar bien, un cuelgue
#       congelaria el mundo para siempre. Late cada SEGUNDOS_LATIDO y caduca sin latido.
#    2. TOKEN DE VALLADO. A se cuelga -> caduca -> B abre y juega -> A revive y sube, pisando a B.
#       Se evita con un contador que sube en CADA apertura: subir con un token viejo se rechaza.
#    3. SUBIR ANTES DE SOLTAR. Si la subida falla el mundo sigue siendo tuyo, y se avisa fuerte.
# ============================================================

extends Node

const _ALMACEN_LOCAL := preload("res://scripts/net/cloud_store_local.gd")
const _ALMACEN_HTTP := preload("res://scripts/net/cloud_store_http.gd")

# Cada cuanto se manda el latido. Cuatro latidos caben en el arrendamiento
# (NubeAlmacenLocal.SEGUNDOS_ARRENDAMIENTO): un pico de lag no te quita el mundo.
const SEGUNDOS_LATIDO := 30.0

# Este juego entiende los mundos guardados en BASE DE DATOS (filas en la nube, ver servidor/nube). Un
# mundo ya migrado no lo abre un juego que no lo diga: se llevaria el save de antes de migrar.
const FORMATO_BD := 1

# EN QUE ANDO. Es el estado del CERROJO, no de la partida.
enum {
	CERRADA,          # no tengo ningun mundo abierto
	TRABAJANDO,       # hablando con el almacen (abriendo, subiendo...)
	HOST,             # tengo el cerrojo: el mundo es mio y estoy latiendo
	PENDIENTE_SUBIR,  # jugue y la subida FALLO: el cerrojo sigue mio y la partida esta sin subir
	PERDIDO,          # se me caduco el cerrojo y lo tiene otro: lo que juegue ya no se puede subir
}

signal estado_cambiado(nuevo: int)
# El cerrojo se ha ido de las manos en mitad de la partida (sin red demasiado tiempo). Quien
# escuche esto tiene que avisar al jugador FUERTE: siga jugando o no, eso ya no se va a subir.
signal cerrojo_perdido(motivo: String)
# La subida fallo al cerrar. El mundo sigue reservado; se puede reintentar.
signal subida_pendiente(mensaje: String)

var estado: int = CERRADA

# El mundo que tengo entre manos y con que llave.
var mundo_id: String = ""
var _contrasena: String = ""
# El TOKEN DE VALLADO de esta apertura. Es lo unico que autoriza a latir y a subir.
var _token: int = 0

# El almacen: NubeAlmacenHttp (el Worker de Cloudflare, servidor/nube) si hay URL_NUBE, y si no el
# local de pruebas. SIN TIPO a proposito: son dos clases con las mismas operaciones y ninguna hereda
# de la otra. Publico: las pruebas lo cambian por uno suyo y le mueven el reloj.
var almacen = null

# Donde vive la nube: el Worker de servidor/nube, publicado en la cuenta de Cloudflare del proyecto.
# Vacio = el almacen local (user://nube_test), que es con lo que se jugo hasta la Fase 2. Se cambia al
# lanzar el juego con `-- nube_url=http://127.0.0.1:8787` (el `wrangler dev` de servidor/nube) o con
# `-- nube_local`, que es lo que deben usar las pruebas que abran mundos: si no, escriben en la nube.
const URL_NUBE := "https://dungeon-oratoria-nube.dungeon-oratoria.workers.dev"

# Se puede apagar para que las pruebas manden el latido a mano.
var latido_automatico := true
var _desde_ultimo_latido := 0.0

# Lo ultimo que dijo el almacen sobre un mundo ocupado (a quien unirse). Lo lee la UI.
var union: Dictionary = {}


func _ready() -> void:
	# El latido tiene que seguir latiendo con el ARBOL PAUSADO. Los menus de este juego pausan
	# (ver Game.modales._refrescar_pausa), asi que sin esto un jugador quieto dos minutos en el menu de
	# pausa PERDERIA EL CERROJO de su propio mundo. Es lo mismo que hace Net (net.gd:224) y por la
	# misma razon.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var url: String = URL_NUBE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nube_url="):
			url = a.substr(9)
		elif a == "nube_local":
			url = ""
	if url != "":
		almacen = _ALMACEN_HTTP.new(self, url)
		print("[nube] almacen: ", url)
	else:
		almacen = _ALMACEN_LOCAL.new()
	set_process(true)


# ¿Hablo con la nube de verdad (o con su `wrangler dev`) y no con la carpeta de pruebas?
func es_remota() -> bool:
	return almacen is NubeAlmacenHttp


func _process(delta: float) -> void:
	# Solo se late con el cerrojo en la mano. Con la subida pendiente TAMBIEN: el mundo sigue
	# reservado y hay que sostener la reserva hasta que la partida suba.
	if not latido_automatico:
		return
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return
	_desde_ultimo_latido += delta
	if _desde_ultimo_latido < SEGUNDOS_LATIDO:
		return
	_desde_ultimo_latido = 0.0
	await latir()


# ============================================================
#  UN MUNDO NUEVO
#  El id es LARGO Y ALEATORIO a proposito: el Worker de la Fase 2 es publico y un id adivinable es
#  un mundo que cualquiera puede aporrear. No es la seguridad (esa es la contraseña), es no salir
#  en la rifa.
# ------------------------------------------------------------
func nuevo_id() -> String:
	# Con SU dado, al azar de verdad: con la semilla fija de las pruebas (semilla_pruebas) randi() daba el MISMO id en
	# cada prueba, y en la carpeta de un carril del banco la segunda se encontraba "ya existe" (11/12).
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := ""
	for i in 24:
		s += "0123456789abcdef"[rng.randi() % 16]
	return s


func crear_mundo(id: String, contrasena: String) -> Dictionary:
	# Quien lo crea es su primer MIEMBRO: el unico que puede abrirlo estando cerrado hasta que suba un
	# save con mas gente dentro.
	return await almacen.crear(id, contrasena, Identidad.para_cerrojo())


# ============================================================
#  ABRIR (o unirse, que es el mismo boton)
#  Tres desenlaces, y el que manda es r["resultado"]:
#    "host"    el cerrojo es mio: en r["save"] vienen los bytes de la partida (vacios si el mundo
#              es nuevo) y ya estoy latiendo. Quien llama monta el save y hostea con Net.
#    "unirse"  lo tiene otro y esta VIVO: en r["direcciones"] estan las suyas, en orden de
#              preferencia. Quien llama va a Net.unirse con la misma contraseña como codigo de sala.
#    (ok:false) no se puede: r["error"] dice por que ("no_autorizado", "version_nueva"...).
#  La contraseña se pide SIEMPRE, tanto para abrir como para unirse: el que se une la necesita para
#  que el almacen le de la direccion, y la reutiliza como codigo de sala. Se escribe una vez.
# ------------------------------------------------------------
func abrir(id: String, contrasena: String, direcciones: Array = [],
		forzar_build := false) -> Dictionary:
	if estado == HOST or estado == PENDIENTE_SUBIR:
		return {"ok": false, "error": "ya_abierto",
			"mensaje": "Ya tienes un mundo abierto. Ciérralo antes de abrir otro."}
	_cambiar(TRABAJANDO)
	# Mi identidad viaja para que el almacen sepa si un cerrojo cogido es MI propia sesion anterior
	# (cerre con la X, o me colgué) y me lo devuelva en vez de ofrecerme unirme a un host que ya no
	# existe. Ver NubeAlmacenLocal.abrir.
	var r: Dictionary = await almacen.abrir(id, contrasena, direcciones, _sello(), Game.VERSION,
		forzar_build, Identidad.para_cerrojo(), FORMATO_BD)
	if not r.get("ok", false):
		_cambiar(CERRADA)
		return r

	if String(r.get("resultado", "")) == "unirse":
		# No soy host: no tengo cerrojo ni nada que soltar. Solo el sitio al que ir.
		union = r
		_cambiar(CERRADA)
		return r

	mundo_id = id
	_contrasena = contrasena
	_contrasena_abierta = contrasena
	_dirs_abiertas = direcciones.duplicate()
	_token = int(r.get("token", 0))
	_desde_ultimo_latido = 0.0
	union = {}
	_cambiar(HOST)
	print("[nube] mundo ", id, " ABIERTO (token ", _token, ", ", int(r.get("save", PackedByteArray()).size()), " bytes)")
	return r


# ============================================================
#  LATIDO
#  Que lo rechacen NO es un detalle tecnico: es como te enteras de que has perdido el mundo
#  mientras juegas, en vez de descubrirlo al intentar subir dos horas de partida.
# ------------------------------------------------------------
func latir() -> Dictionary:
	if mundo_id == "" or _token == 0:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}
	var id := mundo_id
	var r: Dictionary = await almacen.latido(id, _token)
	if r.get("ok", false):
		_poner_sin_red(false)
		return r
	var error: String = String(r.get("error", ""))
	# SIN RED NO ES PERDER EL MUNDO (fase 5 de la BD). Antes cualquier latido fallido lo daba por perdido;
	# un corte de internet de diez segundos te quitaba el mundo. Ahora se avisa (la sala pausa a todos:
	# "reconectando") y se reintenta mas a menudo; el mundo sigue siendo mio mientras dure el arrendamiento.
	if error in ["sin_red", "respuesta_mala"]:
		_poner_sin_red(true)
		_desde_ultimo_latido = SEGUNDOS_LATIDO - SEGUNDOS_REINTENTO_SIN_RED
		return r
	# CADUCADO: la red volvio pero tarde, y el arrendamiento se paso. Si nadie lo ha cogido, es MIO: se
	# recoge (mi identidad lo reclama) y se sigue. Si lo tiene otro, ahora si se ha perdido.
	if error == "caducado" and _contrasena_abierta != "":
		var re: Dictionary = await almacen.abrir(id, _contrasena_abierta, _dirs_abiertas, _sello(), Game.VERSION,
			true, Identidad.para_cerrojo(), FORMATO_BD)
		if re.get("ok", false) and String(re.get("resultado", "")) == "host":
			_token = int(re.get("token", _token))
			push_warning("[nube] el arrendamiento de %s caduco sin red: recogido otra vez (token %d)" % [id, _token])
			_poner_sin_red(false)
			return {"ok": true, "recogido": true}
	var motivo: String = String(r.get("mensaje", "Se perdió el mundo."))
	push_warning("[nube] latido rechazado: %s" % motivo)
	_poner_sin_red(false)
	_cambiar(PERDIDO)
	cerrojo_perdido.emit(motivo)
	return r


# ¿La ultima vez que se hablo con la nube no hubo red? Lo escucha la sala para pausar a todos.
signal conexion_nube(hay_red: bool)
var sin_red: bool = false
const SEGUNDOS_REINTENTO_SIN_RED := 10.0
var _contrasena_abierta: String = ""
var _dirs_abiertas: Array = []


func _poner_sin_red(sin: bool) -> void:
	if sin == sin_red:
		return
	sin_red = sin
	print("[nube] %s" % ("SIN RED: reintentando" if sin else "red de vuelta"))
	conexion_nube.emit(not sin)


# ============================================================
#  CERRAR: subir y LUEGO soltar
#  Si la subida falla el cerrojo NO se libera y se queda en PENDIENTE_SUBIR (se sigue latiendo,
#  para sostener la reserva). Es mejor un mundo bloqueado que un mundo libre con la partida de ayer
#  dentro.
#  Si el estado es PERDIDO no se intenta ni subir: el token ya no vale y subir seria pisar al que
#  abrio despues. Se dice y se suelta lo local.
# ------------------------------------------------------------
func cerrar(save: PackedByteArray, meta: Dictionary = {}) -> Dictionary:
	return await _subir(save, meta, true)


# ============================================================
#  SUBIR sin soltar: lo que usa el AUTOGUARDADO
#  Mientras juegas, el mundo solo existe en tu disco. Si se te muere el PC, tu arrendamiento caduca
#  y tu compañero abre el mundo con lo ULTIMO SUBIDO: sin esto seria la partida de ayer.
#  Los fallos se tratan igual que al cerrar (PENDIENTE_SUBIR / PERDIDO), porque son los mismos.
# ------------------------------------------------------------
func subir(save: PackedByteArray, meta: Dictionary = {}) -> Dictionary:
	return await _subir(save, meta, false)


func _subir(save: PackedByteArray, meta: Dictionary, soltando: bool) -> Dictionary:
	if estado == PERDIDO:
		var r_perdido := {"ok": false, "error": "token_viejo",
			"mensaje": "Otra persona tiene el mundo abierto: esta partida no se puede subir."}
		_olvidar()
		return r_perdido
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}

	var id := mundo_id
	var token := _token
	_cambiar(TRABAJANDO)
	# if/else y NO un ternario dentro del await: con el almacen de la nube estas llamadas son coroutines,
	# y Godot no espera una coroutine metida en un ternario (la lanza "sin await" y sigue con null).
	var r: Dictionary
	if soltando:
		r = await almacen.cerrar(id, token, save, meta, _sello(), Game.VERSION)
	else:
		r = await almacen.subir(id, token, save, meta, _sello(), Game.VERSION)
	return _tras_subir(r, id, token, soltando, "%d bytes" % save.size())


# ============================================================
#  LA BASE DE DATOS DEL MUNDO (fase 2 de la BD): en vez del fichero entero, las FILAS cambiadas.
#  p = {base, completa, filas, soltar, foto} (ver PartidaBD.pendientes y servidor/nube "sync"). Con
#  soltar es el CIERRE: sube y suelta, y si falla el mundo sigue siendo mio (PENDIENTE_SUBIR), igual que
#  cerrar(). r["rev"] = el rev de la nube tras subir. Error "rev_distinto" = la nube no esta en `base`.
# ------------------------------------------------------------
func sincronizar(p: Dictionary, meta: Dictionary = {}) -> Dictionary:
	var soltando: bool = bool(p.get("soltar", false))
	if estado == PERDIDO:
		_olvidar()
		return {"ok": false, "error": "token_viejo",
			"mensaje": "Otra persona tiene el mundo abierto: esta partida no se puede subir."}
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}
	var id := mundo_id
	var token := _token
	_cambiar(TRABAJANDO)
	var r: Dictionary = await almacen.sync(id, token, p, meta, _sello(), Game.VERSION)
	return _tras_subir(r, id, token, soltando, "%d filas, rev %d" % [(p.get("filas", []) as Array).size(), int(r.get("rev", -1))])


# Las filas de la nube cambiadas desde el rev `desde` (0 = todas): {ok, rev, completa, filas}.
func bajar_bd(desde: int) -> Dictionary:
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}
	return await almacen.bajar_bd(mundo_id, _token, desde)


# EL HISTORIAL del mundo abierto: {ok, fotos: [{id, fecha, rev, bytes, motivo}], legado}.
func fotos() -> Dictionary:
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}
	return await almacen.fotos(mundo_id, _token)


# Vuelve la nube a una foto del historial (id) o al save de antes de migrar ("legado"). Quien llama se
# baja despues la partida entera (bajar_bd(0)), o la vieja si es el legado.
func restaurar(foto) -> Dictionary:
	if estado != HOST and estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "sin_cerrojo", "mensaje": "No tienes ningún mundo abierto."}
	return await almacen.restaurar(mundo_id, _token, foto)


func _tras_subir(r: Dictionary, id: String, token: int, soltando: bool, que: String) -> Dictionary:
	# Una subida tambien dice si hay red (ver latir): sin ella la sala pausa; con ella, se reanuda.
	if r.get("ok", false):
		_poner_sin_red(false)
	elif String(r.get("error", "")) in ["sin_red", "respuesta_mala"] and not soltando:
		_poner_sin_red(true)
	if r.get("ok", false):
		if soltando:
			print("[nube] mundo ", id, " CERRADO y subido (", que, ")")
			_olvidar()
		else:
			# El cerrojo sigue siendo mio: se vuelve a HOST (y si veniamos de una subida pendiente,
			# esta subida la ha resuelto).
			print("[nube] mundo ", id, " al dia (", que, ")")
			_desde_ultimo_latido = 0.0   # la subida ya ha dicho "sigo aqui"
			_cambiar(HOST)
		return r

	if String(r.get("error", "")) == "token_viejo":
		# El escenario de pisado, visto desde el que revive: caduco, otro abrio, y su partida ya
		# esta arriba. Aqui no hay nada que reintentar.
		push_warning("[nube] subida RECHAZADA por vallado: %s" % String(r.get("mensaje", "")))
		_cambiar(PERDIDO)
		cerrojo_perdido.emit(String(r.get("mensaje", "")))
		_olvidar()
		return r

	# Cualquier otro fallo (sin red, disco lleno): el mundo sigue siendo mio, la partida sin subir.
	push_warning("[nube] subida FALLIDA: %s" % String(r.get("mensaje", "")))
	mundo_id = id
	_token = token
	_cambiar(PENDIENTE_SUBIR)
	subida_pendiente.emit(String(r.get("mensaje", "No se ha podido subir la partida.")))
	return r


# Reintentar una subida que fallo. Es exactamente cerrar() otra vez: el cerrojo nunca se solto.
func reintentar_subida(save: PackedByteArray, meta: Dictionary = {}) -> Dictionary:
	if estado != PENDIENTE_SUBIR:
		return {"ok": false, "error": "nada_pendiente", "mensaje": "No hay ninguna subida pendiente."}
	return await cerrar(save, meta)


# ============================================================
#  ESTADO de un mundo, para pintar la lista del menu sin bajarse el save.
#  Ojo con r["caducado"]: el cerrojo esta ahi pero sin latido, o sea que el host se cayo y su
#  direccion esta MUERTA. En ese caso el almacen NO manda direcciones y lo que se le ofrece al
#  jugador es abrirlo el.
# ------------------------------------------------------------
func consultar(id: String, contrasena: String) -> Dictionary:
	# Con mi identidad: la respuesta dice si el cerrojo es MIO (es_mio), p.ej. de mi sala que se cayo.
	return await almacen.estado(id, contrasena, Identidad.para_cerrojo())


# ============================================================
#  EL VINCULO DE STEAM: que tu cuenta de Steam recuerde tu identidad de jugador (ver Identidad,
#  "EL VINCULO CON STEAM"). r["id"] vacio = esa cuenta aun no tiene vinculo.
# ------------------------------------------------------------
func vinculo_leer(steam_id: int) -> Dictionary:
	return await almacen.vinculo_leer(steam_id)


func vinculo_poner(steam_id: int, id: String, clave := "") -> Dictionary:
	return await almacen.vinculo_poner(steam_id, id, "", clave)


# ============================================================
#  LAS PARTIDAS DE UN JUGADOR (fase 3 de la BD): sin cerrojo, con la clave de mi identidad. Ver
#  servidor/nube y Perfil. Si esta identidad no tiene clave (una sala), no se habla con la nube.
#  CUENTA AJENA (fase 2, 20/10): la sala que lleva TU ranura (toda partida va por la sala) sube a TU nube personal,
#  con tu id y tu clave. Las lee del identidad.cfg de este PC, que es el mismo: una ranura solo se abre en el tuyo.
# ------------------------------------------------------------
var cuenta_ajena: String = ""


func _cuenta() -> String:
	return cuenta_ajena if cuenta_ajena != "" else Identidad.id


func _clave_cuenta() -> String:
	return String(Identidad.claves.get(cuenta_ajena, "")) if cuenta_ajena != "" else Identidad.clave()


func cuenta_lista() -> Dictionary:
	if _clave_cuenta() == "":
		return {"ok": false, "error": "sin_clave", "mensaje": "Falta tu clave: no se puede usar la nube."}
	return await almacen.cuenta_lista(_cuenta(), _clave_cuenta())


# p = {base, completa, filas, foto, foto_antes}. r["rev"] = el rev de la nube tras subir.
func partida_sync(partida: String, p: Dictionary, meta: Dictionary) -> Dictionary:
	if _clave_cuenta() == "":
		return {"ok": false, "error": "sin_clave", "mensaje": "Falta tu clave: no se puede usar la nube."}
	return await almacen.p_sync(_cuenta(), _clave_cuenta(), partida, p, meta)


func partida_bajar(partida: String, desde: int) -> Dictionary:
	if _clave_cuenta() == "":
		return {"ok": false, "error": "sin_clave", "mensaje": "Falta tu clave: no se puede usar la nube."}
	return await almacen.p_bajar(_cuenta(), _clave_cuenta(), partida, desde)


func partida_borrar(partida: String) -> Dictionary:
	if _clave_cuenta() == "":
		return {"ok": false, "error": "sin_clave", "mensaje": "Falta tu clave: no se puede usar la nube."}
	return await almacen.p_borrar(_cuenta(), _clave_cuenta(), partida)


# ============================================================
#  LAS DIRECCIONES que se publican al abrir
#  El juego NO puede adivinar cual de las direcciones de la maquina es la de Hamachi
#  (get_local_addresses() las devuelve todas, incluidas las virtuales y la del movil compartiendo).
#  Asi que esto solo LISTA: elegir es del host, una vez, y luego se publica sola en cada apertura.
# ------------------------------------------------------------
func direcciones_locales() -> Array:
	var salida: Array = []
	for ip in IP.get_local_addresses():
		var s := String(ip)
		if s.begins_with("127.") or s == "::1" or s.contains(":"):
			continue   # loopback y IPv6 fuera: ENet aqui va por IPv4
		# 169.254.x.x son LINK-LOCAL: las se pone Windows solo en un adaptador que NO consiguio red
		# (VPN paradas, adaptadores virtuales, un cable sin DHCP). No llevan a ningun sitio y de estas
		# suele haber VARIAS, asi que colarlas seria hacer que el cliente pruebe cuatro direcciones
		# muertas antes de la buena.
		if s.begins_with("169.254."):
			continue
		salida.append(s)
	# Primero las de LAN VIRTUAL: son las que funcionan entre dos casas distintas. Una IP de tu red
	# local solo sirve si estais en la misma casa.
	salida.sort_custom(func(a, b): return _rango(a) < _rango(b))
	return salida


# Que pinta tiene una direccion, para poder ORDENARLAS y para decirselo al jugador. Cuanto mas bajo
# el numero, mas probable es que sirva para jugar con alguien de fuera.
func _rango(ip: String) -> int:
	if ip.begins_with("25."):
		return 0                      # Hamachi
	if ip.begins_with("100."):
		return 1                      # Tailscale (rango 100.64-100.127)
	if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
		return 2                      # red local de casa
	return 3


# Como se le llama a una direccion en la interfaz. El juego NO puede saber con certeza de que es
# cada una (Hamachi no se anuncia), asi que se dice lo que parece y se deja elegir.
func etiqueta_direccion(ip: String) -> String:
	match _rango(ip):
		0:
			return "LAN virtual (Hamachi): la buena para jugar de casa a casa"
		1:
			return "LAN virtual (Tailscale)"
		2:
			return "Tu red local: solo sirve si estáis en la misma casa"
		_:
			return "otra red"


# ============================================================
#  Cosas de dentro
# ------------------------------------------------------------
# EL SELLO de version que este build declara al almacen. Lleva las DOS versiones dentro:
#   VERSION_ACTUAL  = el esquema del save (sube cuando una partida vieja deja de poder cargarse)
#   VERSION_MUNDO   = el esquema de lo que es SOLO de un mundo compartido (los jugadores dentro)
# Hacen falta las dos porque la convencion del proyecto es añadir campos SIN subir VERSION_ACTUAL:
# sin VERSION_MUNDO, dos builds distintos declararian el mismo sello, el almacen los dejaria
# pasar y el ida y vuelta por el build viejo PERDERIA los campos nuevos en silencio.
func _sello() -> int:
	return SaveData.VERSION_ACTUAL * 100 + SaveData.VERSION_MUNDO


func _cambiar(nuevo: int) -> void:
	if estado == nuevo:
		return
	estado = nuevo
	estado_cambiado.emit(nuevo)


# Suelta lo que se sabe del mundo EN LOCAL. No toca el almacen: se llama cuando el cerrojo ya no
# esta (subido y soltado, o perdido).
func _olvidar() -> void:
	mundo_id = ""
	_contrasena = ""
	_contrasena_abierta = ""
	_dirs_abiertas = []
	_poner_sin_red(false)
	_token = 0
	_desde_ultimo_latido = 0.0
	_cambiar(CERRADA)
