# PRUEBA (playtest del 15/12): RECOGER EN EL PUEBLO Y SUBIR POR LA ESCALERA, por la sala de verdad.
#  1) En el pueblo suelto algo y lo recojo: la sala no monta el pueblo, asi que no sabia donde estaba y callaba.
#  2) Bajo del 1 al 2 y vuelvo a subir: tengo que aparecer junto a la BAJADA del 1, no en su boca. Los pasos del piso de
#     antes llegaban ya en el nuevo y la sala me ponia en la boca.
# Lo que mira el jugador va en prueba_escalera_pueblo_guion.gd. Cubre: alcance_sala.gd, net_jugadores.gd (_rel_estado),
# net_mover.gd (_pasos, cambio_de_sitio) y net_suelo.gd (_resolver_recogida).
# Usa la RANURA 86 (no existe en el juego) y tu identidad.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_escalera_pueblo.tscn -- nube_local
extends Node

const Sala = preload("res://scripts/net/sala.gd")
const SLOT := 86
const PUERTO := 24586
const CODIGO := "abc"
const LOG_SALA := "prueba_escalera_pueblo_sala.log"
const LOG_P := "prueba_escalera_pueblo_P.log"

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


func _borrar_ranura() -> void:
	Perfil._cerrar_bd()
	PartidaBD.borrar(Perfil.ruta_bd(SLOT))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Nube.es_remota():
		print("Esta prueba tiene que ir con `-- nube_local` (si no, escribe en la nube de verdad).")
		get_tree().quit(1)
		return
	Identidad.clave()
	Perfil.nube_activa = false
	_borrar_ranura()
	for l in [LOG_SALA, LOG_P]:
		DirAccess.remove_absolute(OS.get_user_data_dir().path_join("logs/" + l))

	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (ref is SaveData):
		print("FALLO: no esta tools/huellas/mundo_ref.tres")
		get_tree().quit(1)
		return
	var d: SaveData = ref
	d.mundo_compartido = false
	d.jugadores = {}
	d.en_mazmorra = false
	d.trazado = SaveData.TRAZADO_ACTUAL
	ok(Perfil._guardar_bd(SLOT, d), "ranura de prueba hecha")
	Perfil._cerrar_bd()
	ok(Perfil.convertir_a_mundo(SLOT).get("ok", false), "convertida a formato de mundo")
	var bd := PartidaBD.new()
	bd.abrir(Perfil.ruta_bd(SLOT))
	var pid: String = Perfil._nube_id_de(bd)
	bd.cerrar()

	var clave: String = Mundos.clave_de_ranura(SLOT)
	DirAccess.make_dir_recursive_absolute(Sala.CARPETA)
	var f := FileAccess.open(Sala.ruta_pedido(clave), FileAccess.WRITE)
	f.store_string(CODIGO)
	f.close()
	var p_sala := _lanzar(["--", "sala", clave, str(PUERTO), Identidad.id, "nube_local", "sala_vacia=3",
		"sala_espera=30", "sonda"], LOG_SALA)
	var est: Dictionary = {}
	for i in 400:
		await get_tree().create_timer(0.1).timeout
		est = Sala.leer_estado(clave)
		if String(est.get("estado", "")) in ["lista", "error"]:
			break
	ok(String(est.get("estado", "")) == "lista", "la sala esta lista (%s)" % str(est.get("mensaje", "")))

	var p_p := _lanzar(PackedStringArray(["res://tools/prueba_escalera_pueblo_cliente.tscn", "--", "cliente_pisos",
		str(PUERTO), CODIGO, Identidad.id, LOG_SALA, "nube_local"]), LOG_P)
	var t := 0.0
	while (OS.is_process_running(p_p) or OS.is_process_running(p_sala)) and t < 240.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	ok(not OS.is_process_running(p_p), "el jugador ha terminado")
	ok(not OS.is_process_running(p_sala), "y la sala se ha cerrado sola al quedarse vacia")
	for p in [p_p, p_sala]:
		if OS.is_process_running(p):
			OS.kill(p)
	var txt := _registro(LOG_P)
	for linea in txt.split("\n"):
		if linea.begins_with("[P]"):
			print("    " + linea)
	ok(txt.contains("[P] RESULTADO: TODO PASA"), "el jugador acaba bien")
	var sala_txt := _registro(LOG_SALA)
	ok(not sala_txt.contains("donde no se puede llegar"), "la sala no me ha recolocado al cambiar de piso")
	ok(not sala_txt.contains("SCRIPT ERROR"), "sin errores de script en la sala")
	# (16/12) NINGUNA PELEA LEJOS DE MI: la sala me ponia un momento en el piso nuevo con la posicion del de antes.
	var lejos := 0
	for linea in sala_txt.split("\n"):
		if linea.contains("empieza fuera de la zona: entra andando ") and int(linea.get_slice("entra andando ", 1)) > 600:
			lejos += 1
	ok(lejos == 0, "ninguna pelea me ha pillado lejos de donde estoy (%d)" % lejos)
	await Nube.partida_borrar(pid)
	_borrar_ranura()
	print("TODO BIEN" if fallos == 0 else "%d FALLOS" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)
