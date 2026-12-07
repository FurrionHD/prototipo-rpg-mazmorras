# PRUEBA (07/12, 2 JUGADORES): LA MUDANZA A UN MUNDO AJENO solo si la acepta alguien de dentro, viendo lo que trae, y con
# TOPES DE CORDURA (scripts/net/red/mudanza_sala.gd). Tres procesos: la sala, MA (Ana, dentro) y MB (Berto, que trae una
# partida inflada). Guion de los dos en prueba_mudanza_red_guion.gd.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_mudanza_red.tscn -- nube_local
extends Node

const Sala = preload("res://scripts/net/sala.gd")
const A_ID := "aaaaaaaaaaaaaaaaaaaaaaaa"
const B_ID := "bbbbbbbbbbbbbbbbbbbbbbbb"
const PUERTO := 24640
const CLAVE_SALA := "clave"

var fallos := 0


func ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  FALLO ") + t)
	if not c:
		fallos += 1


func _lanzar(args: PackedStringArray, log_: String) -> int:
	var base: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", OS.get_user_data_dir().path_join("logs/" + log_)]
	base.append_array(args)
	return OS.create_process(OS.get_executable_path(), base)


func _registro(log_: String) -> String:
	var f := FileAccess.open(OS.get_user_data_dir().path_join("logs/" + log_), FileAccess.READ)
	return f.get_as_text() if f != null else ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Nube.es_remota():
		print("Esta prueba tiene que ir con `-- nube_local` (si no, escribe en la nube de verdad).")
		get_tree().quit(1)
		return

	# --- Un mundo con Ana dentro (y nadie mas: este proceso no se mete) ---
	Identidad.id_cerrojo = A_ID   # el mundo es de Ana: ella es su miembro
	var clave: String = Nube.nuevo_id()
	ok((await Nube.crear_mundo(clave, CLAVE_SALA)).get("ok", false), "mundo creado (miembro: Ana)")
	Mundos._escribir_entrada(clave, {"nombre": "prueba mudanza", "mio": true, "id_nube": clave,
		"contrasena": CLAVE_SALA, "direccion": "", "fecha": "", "cab": ""})
	Game.partidas.nueva_partida()
	Game.grupo.sin_jugador = true
	Game.plantilla.clear()
	Game.party.clear()
	var ana := JugadorData.new()
	ana.id = A_ID
	ana.nombre_visible = "Ana"
	var pj := PersonajeData.new()
	pj.nombre = "Ana"
	pj.dueno = A_ID
	pj.es_original = true
	Game.grupo.asegurar_uid(pj)
	ana.personajes = [pj]
	ana.equipo = [pj]
	ana.dinero = 100
	Game.grupo.jugadores_mundo[A_ID] = ana
	Game.partidas.sala_dueno = A_ID
	ok(Mundos.estrenar(clave), "mundo escrito con Ana")
	Game.grupo.sin_jugador = false
	Mundos.abandonar()
	Identidad.id_cerrojo = ""

	# --- La sala ---
	DirAccess.make_dir_recursive_absolute(Sala.CARPETA)
	var f := FileAccess.open(Sala.ruta_pedido(clave), FileAccess.WRITE)
	f.store_string(CLAVE_SALA)
	f.close()
	var p_sala := _lanzar(["--", "sala", clave, str(PUERTO), A_ID, "nube_local", "sala_vacia=3",
		"sala_espera=30"], "prueba_mudanza_sala.log")
	var est: Dictionary = {}
	for i in 1200:   # (06/12) hasta 120 s a que la sala este lista: con el banco cargado tardaba mas de 40
		await get_tree().create_timer(0.1).timeout
		est = Sala.leer_estado(clave)
		if String(est.get("estado", "")) in ["lista", "error"]:
			break
	ok(String(est.get("estado", "")) == "lista", "la sala esta lista")

	# --- A entra; B un poco despues (A tiene que estar dentro para dejarle pasar) ---
	var args_cli := ["res://tools/prueba_mudanza_red_cliente.tscn", "--", "cliente_sala", str(PUERTO), CLAVE_SALA]
	var p_a := _lanzar(PackedStringArray(args_cli + [A_ID, "MA", "nube_local"]), "prueba_mudanza_A.log")
	await get_tree().create_timer(12.0).timeout
	var p_b := _lanzar(PackedStringArray(args_cli + [B_ID, "MB", "nube_local"]), "prueba_mudanza_B.log")
	var t := 0.0
	while (OS.is_process_running(p_a) or OS.is_process_running(p_b)) and t < 240.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	for pid in [p_a, p_b, p_sala]:
		if OS.is_process_running(pid):
			OS.kill(pid)
	for rol in ["A", "B"]:
		var txt := _registro("prueba_mudanza_%s.log" % rol)
		for linea in txt.split("
"):
			if linea.begins_with("[M%s]" % rol):
				print("    " + linea)
		ok(txt.contains("[M%s] TODO BIEN" % rol), "el jugador M%s acaba bien" % rol)
	Mundos.borrar(clave)
	print("TODO BIEN" if fallos == 0 else "%d FALLOS" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)
