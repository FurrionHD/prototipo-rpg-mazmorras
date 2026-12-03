# ============================================================
#  sala.gd  (hijo de Net: /root/Net/Sala, SOLO en el proceso de la sala)
#  LA SALA: un Godot SIN VENTANA que tiene el MUNDO COMPARTIDO abierto (fase 3). Es el anfitrion de la
#  sesion y no es ningun jugador: el que abre el mundo entra como un cliente mas, igual que su hermano,
#  y la sala sigue viva mientras quede alguien dentro aunque quien la lanzo cierre su juego.
#
#  Como se lanza (lo hace el menu de multijugador):
#     <juego> --headless -- sala <clave_mundo> <puerto> <identidad_de_quien_la_lanza>
#  La CONTRASEÑA no va en la linea de ordenes (la veria cualquiera que listara los procesos): se deja en
#  user://salas/<clave>.pedido y la sala la lee y lo borra nada mas arrancar.
#
#  Lo que cuenta hacia fuera va en user://salas/<clave>.json, que es lo que mira quien la lanzo:
#     {"estado": "arrancando" | "lista" | "error" | "unirse" | "cerrando", "puerto", "pid",
#      "humanos", "mensaje", "direcciones"}
#  Al cerrarse, lo borra.
#
#  QUIEN ES: su Identidad.id es "sala:<clave>" (no se hace pasar por nadie al saludar ni al guardar),
#  pero el CERROJO de la nube va a nombre de quien la lanzo (Identidad.id_cerrojo): es su sesion, y la
#  nube solo deja abrir el mundo a sus miembros.
#
#  SE CIERRA SOLA: sin humanos durante SEG_VACIA (o si nadie llega a entrar en SEG_ESPERA), guarda, sube,
#  suelta el cerrojo y termina.
# ============================================================
extends Node

const ARG := "sala"
const _TUNEL = preload("res://scripts/net/tunel_steam.gd")
const CARPETA := "user://salas"
# A 60 desde la etapa 2 de la fase 2 (21/10): la sala lleva los PISOS (sus enemigos, su fisica), no solo la red y el
# reloj. A 20 cada fotograma hacia 3 pasos de fisica seguidos y los enemigos andaban a saltos. Medido con
# tools/medir_servidor_pisos (sin dibujar): 1 piso ~10 ms por fotograma y +200 MB; 4 pisos ~10 ms y +364 MB; 8 pisos
# (119 enemigos) ~15 ms y +740 MB; con 8 sigue a 60.
const FPS := 60
const SEG_VACIA := 10.0        # sin nadie dentro este rato -> se cierra
const SEG_ESPERA := 60.0       # nadie ha llegado a entrar en este rato -> se cierra
const SONDA := "res://tools/sonda_sala.gd"

var clave: String = ""
var puerto: int = 0
var _seg_vacia := SEG_VACIA
var _seg_espera := SEG_ESPERA
var _lista := false
var _hubo_alguien := false
var _t_vacia := 0.0
var _cerrando := false
var _humanos := -1
var _direcciones: Array = []   # las publicadas al abrir: van en CADA escritura del estado, no solo en la primera


# ¿Me han lanzado como sala? Lo que va detras de "--": sala <clave> <puerto> <identidad>.
static func argumentos() -> PackedStringArray:
	var args := OS.get_cmdline_user_args()
	var i := args.find(ARG)
	if i < 0 or args.size() < i + 4:
		return PackedStringArray()
	return args.slice(i + 1, i + 4)


static func ruta_estado(clave_: String) -> String:
	return "%s/%s.json" % [CARPETA, clave_]


static func ruta_pedido(clave_: String) -> String:
	return "%s/%s.pedido" % [CARPETA, clave_]


# Lo que la sala cuenta de si misma, leido desde FUERA (el menu). Vacio = no hay fichero.
# La sala lo reescribe (_escribir) vaciandolo y escribiendo despues: pillado en medio sale vacio o a
# medias, y eso NO es "no hay sala" (el menu lo borraba y lanzaba otra; banco 02/11). Se vuelve a leer.
static func leer_estado(clave_: String) -> Dictionary:
	var ruta := ruta_estado(clave_)
	for intento in 10:
		if not FileAccess.file_exists(ruta):
			return {}
		var f := FileAccess.open(ruta, FileAccess.READ)
		if f != null:
			var texto := f.get_as_text()
			f.close()
			var j := JSON.new()
			if texto != "" and j.parse(texto) == OK and j.data is Dictionary:
				return j.data
		OS.delay_msec(20)
	return {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func arrancar(args: PackedStringArray) -> void:
	clave = args[0]
	puerto = int(args[1])
	var lanza: String = args[2]
	# Plazos cambiables para las pruebas (sala_vacia=3 sala_espera=5).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sala_vacia="):
			_seg_vacia = float(a.substr(11))
		elif a.begins_with("sala_espera="):
			_seg_espera = float(a.substr(12))
	Net.soy_sala = true
	Engine.max_fps = FPS
	DirAccess.make_dir_recursive_absolute(CARPETA)
	_escribir({"estado": "arrancando"})
	print("[sala] arrancando el mundo %s en el puerto %d (lo lanza %s)" % [clave, puerto, lanza])
	# Nadie delante: fuera el menu principal.
	get_tree().change_scene_to_node(Node.new())
	Identidad.id = "sala:" + clave
	Identidad.id_cerrojo = lanza
	Game.grupo.sin_jugador = true
	Game.partidas.sala_dueno = lanza

	var contrasena := _leer_pedido()
	# TU RANURA (fase 2, 20/10: toda partida va por la sala, tambien la de solo): la sala sube a TU nube personal, con
	# tu cuenta (Nube.cuenta_ajena). Y sin Steam: a una ranura se entra desde este PC o por la red de casa.
	var es_ranura: bool = Mundos.ranura_de(clave) > 0
	if es_ranura:
		Nube.cuenta_ajena = lanza
	# POR STEAM (sin Hamachi): la sala entra como servidor de juego anonimo ANTES de abrir el mundo,
	# porque su SteamID va en las direcciones que se publican al abrir. Sin Steam, sigue por Hamachi.
	var id_steam := 0
	if not es_ranura and not OS.get_cmdline_user_args().has("sin_steam"):
		id_steam = await _TUNEL.iniciar_servidor(get_tree(), puerto)
	if id_steam != 0:
		Mundos.direccion_steam = _TUNEL.PREFIJO + str(id_steam)
	var r: Dictionary = await Mundos.abrir(clave, contrasena, OS.get_cmdline_user_args().has("forzar_build"))
	if not r.get("ok", false):
		_acabar({"estado": "error", "error": String(r.get("error", "")),
			"mensaje": String(r.get("mensaje", "No se ha podido abrir el mundo."))})
		return
	match String(r.get("resultado", "")):
		"unirse":
			# Otro lo ha abierto justo ahora: no hay nada que llevar. Quien me lanzo se une a el.
			_acabar({"estado": "unirse", "direcciones": r.get("direcciones", []),
				"quien": String(r.get("quien", ""))})
			return
		"nuevo":
			# Mundo recien creado: se estrena VACIO (sin nadie dentro). El primero que entre se hace el
			# personaje por el camino de siempre, como quien entra por primera vez al mundo de otro.
			Game.partidas.nueva_partida()
			Game.plantilla.clear()
			Game.party.clear()
			if not Mundos.estrenar(clave):
				_acabar({"estado": "error", "mensaje": "No se ha podido guardar el mundo nuevo."})
				return
		_:
			if not Mundos.cargar(clave):
				_acabar({"estado": "error", "mensaje": "No se ha podido cargar el mundo."})
				return
	# Mi LUGAR no es ninguno de los del juego: asi ningun "¿estoy yo en ese piso?" del anfitrion me cuenta,
	# y a los clientes no les sale mi cuerpo (me presento con este lugar y nadie esta nunca en el).
	Net._mi_lugar = ARG
	# LOS PISOS los lleva la sala (etapa 2): cada uno en su mundo, montado al bajar alguien.
	Net.servidor = preload("res://scripts/net/servidor_pisos.gd").new()
	Net.servidor.name = "Pisos"
	Net.add_child(Net.servidor)
	if Net.hostear(contrasena, puerto) != OK:
		await Mundos.cerrar_y_subir()
		_acabar({"estado": "error", "mensaje": "No se ha podido abrir el puerto %d (¿otro juego abierto?)." % puerto})
		return
	if id_steam != 0:
		Net.tunel.abrir_sala(_TUNEL.TransporteSteam.new(Engine.get_singleton("SteamServer")), puerto)
	_lista = true
	_direcciones = r.get("direcciones", [])
	_escribir({"estado": "lista"})
	print("[sala] lista: esperando jugadores")
	# Las pruebas town_* (paso 6) leen lo de dentro de la sala de su registro: ver tools/sonda_sala.gd.
	if OS.get_cmdline_user_args().has("sonda") and ResourceLoader.exists(SONDA):
		add_child((load(SONDA) as GDScript).new())


func _process(delta: float) -> void:
	if not _lista or _cerrando:
		return
	Net.pisos.sala_reloj(delta)   # los pisos vacios que toca congelar
	var n := humanos()
	if n != _humanos:
		_humanos = n
		_escribir({"estado": "lista"})
	if n > 0:
		_hubo_alguien = true
		_t_vacia = 0.0
		return
	_t_vacia += delta
	if _t_vacia >= (_seg_vacia if _hubo_alguien else _seg_espera):
		print("[sala] %s: me cierro" % ("sin nadie dentro" if _hubo_alguien else "no ha entrado nadie"))
		cerrar()


# Los HUMANOS conectados (los que estan en la puerta si cuentan).
func humanos() -> int:
	var n := 0
	n = multiplayer.get_peers().size()
	return n


# Guardar, subir, soltar el cerrojo y terminar.
func cerrar() -> void:
	if _cerrando:
		return
	_cerrando = true
	_escribir({"estado": "cerrando"})
	var r: Dictionary = await Mundos.cerrar_y_subir()
	if not r.get("ok", false):
		push_warning("[sala] al cerrar: %s" % String(r.get("mensaje", "")))
	Net.desconectar()
	_acabar({})


func _acabar(estado: Dictionary) -> void:
	if estado.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta_estado(clave)))
	else:
		_escribir(estado)
		push_warning("[sala] termino: %s" % str(estado))
	# Un respiro para que salga lo que haya en la red antes de cortar.
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()


func _leer_pedido() -> String:
	var ruta := ruta_pedido(clave)
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	var s := f.get_as_text()
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	return s


func _escribir(campos: Dictionary) -> void:
	var d := {"puerto": puerto, "pid": OS.get_process_id(), "humanos": maxi(0, _humanos),
		"direcciones": _direcciones}
	d.merge(campos, true)
	var f := FileAccess.open(ruta_estado(clave), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
