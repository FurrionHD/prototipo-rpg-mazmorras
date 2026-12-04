# PRUEBA (SALA DUENA, tanda 1, 04/12): LA CARTERA LA DECIDE LA SALA, con red de verdad (la sala es otro proceso).
# Este proceso es el jugador: entra en su ranura por su sala y pide cosas con Net.cartera.pedir:
#   1) Comprar 2 pociones: la sala cobra lo justo y me devuelve la cartera (la pinto tal cual).
#   2) Pedir 99 (no me llegan): NO, y nada cambia.
#   3) Lo que no esta a la venta (un grimorio que no vende nadie) y datos trucados (precio negativo, ruta rara): NO.
#   4) LA MISMA PETICION DOS VECES (mismo numero, como si la red la reenviara): se cobra UNA vez.
#   5) DOS A LA VEZ con dinero para una sola: una sale y la otra no (nadie gasta el mismo dinero dos veces).
#   6) Vender lo comprado: la sala paga.
#   7) Salir: la sala se cierra y lo que decidio la sala esta EN LA RANURA.
# Usa la RANURA 91 (no existe en el juego) y tu identidad.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_cartera.tscn -- nube_local sala_vacia=6
extends Node

const SLOT := 91
const MENU := "res://scenes/ui/main_menu.tscn"
const POCION := "res://resources/consumables/pocion_menor.tres"
const GRIMORIO := "res://resources/consumables/grimorio_eclipse.tres"   # no se vende en ninguna tienda
const DINERO := 1000

var fallos := 0
var _respuestas: Dictionary = {}


func ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  FALLO ") + t)
	if not c:
		fallos += 1


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(0.1)
		t += 0.1
	return cond.call()


func _pociones() -> int:
	return int(Game.consumables.get(load(POCION), 0))


func _dinero_en_la_ranura() -> int:
	var d: SaveData = Perfil._inspeccionar_bd(SLOT, BDFilas.Ids.new()).get("datos")
	var jd = d.jugadores.get(Identidad.id) if d != null else null
	return (jd as JugadorData).dinero if jd is JugadorData else -1


# Manda una peticion A MANO con el numero que yo diga (para repetirla) y apunta la respuesta cuando llegue.
func _a_mano(id: String, op: String, args: Array) -> void:
	Net.cartera._esperando[id] = {"hecho": false, "r": {}}
	Net.cartera._pedir_op.rpc_id(1, id, op, Net.zip(args))


func _respuesta(id: String) -> Dictionary:
	await _hasta(func(): return bool(Net.cartera._esperando.get(id, {}).get("hecho", false)), 10.0)
	var r: Dictionary = Net.cartera._esperando.get(id, {}).get("r", {})
	Net.cartera._esperando.erase(id)
	return r


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Nube.es_remota():
		print("Esta prueba tiene que ir con `-- nube_local` (si no, escribe en la nube de verdad).")
		get_tree().quit(1)
		return
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	Identidad.clave()
	Perfil.nube_activa = false
	Perfil._cerrar_bd()
	PartidaBD.borrar(Perfil.ruta_bd(SLOT))

	# --- Una ranura de solo en el pueblo, con DINERO monedas y sin pociones ---
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (ref is SaveData):
		print("FALLO: no esta tools/huellas/mundo_ref.tres")
		get_tree().quit(1)
		return
	var d: SaveData = ref
	d.mundo_compartido = false
	d.jugadores = {}
	d.trazado = SaveData.TRAZADO_ACTUAL
	d.en_mazmorra = false
	d.money = DINERO
	d.consumibles = {}
	ok(Perfil._guardar_bd(SLOT, d), "ranura de prueba hecha")
	Perfil._cerrar_bd()

	var arbol := get_tree()
	arbol.change_scene_to_file(MENU)
	await arbol.process_frame
	await arbol.process_frame
	arbol.current_scene._cargar(SLOT)
	ok(await _hasta(func(): return Net.activo and not Net.es_host and Net._mi_lugar == "pueblo" \
		and Game.grupo.lider() != null, 60.0), "entro por mi sala, al pueblo")
	var pid_sala: int = int(Mundos._SALA.leer_estado(Mundos.clave_de_ranura(SLOT)).get("pid", 0))
	await _esperar(1.0)
	ok(Game.money == DINERO, "con mis %d monedas (%d)" % [DINERO, Game.money])
	var precio: int = Game.tienda.precio_compra(load(POCION))

	# --- 1) Comprar 2 ---
	var r: Dictionary = await Net.cartera.pedir("comprar_consumible", [POCION, 2])
	ok(bool(r.get("ok", false)), "la sala me vende 2 pociones")
	ok(Game.money == DINERO - precio * 2, "y me cobra lo justo (%d)" % Game.money)
	ok(_pociones() == 2, "y tengo 2 (%d)" % _pociones())
	var dinero: int = Game.money

	# --- 1b) BOTIN: lo que acaba de entrar en mi bolsa no se puede perder porque la sala me conteste a una compra ---
	var crist: int = Game.cristales.total()
	Game.cristales.anadir_cristal(1, 2, 3)   # como recolectar.gd, por el camino LOCAL de hoy
	r = await Net.cartera.pedir("comprar_consumible", [POCION, 1])
	ok(Game.cristales.total() == crist + 3, "los 3 cristales siguen tras comprar (%d, esperaba %d)" % [Game.cristales.total(), crist + 3])
	r = await Net.cartera.pedir("vender_consumible", [POCION, 1])
	dinero = Game.money

	# --- 2) No me llega ---
	r = await Net.cartera.pedir("comprar_consumible", [POCION, 99])
	ok(String(r.get("msg", "")) == "sin_dinero", "99 no me llegan (%s)" % r.get("msg", ""))
	ok(Game.money == dinero and _pociones() == 2, "y no cambia nada")

	# --- 3) No esta a la venta / trucado ---
	r = await Net.cartera.pedir("comprar_consumible", [GRIMORIO, 1])
	ok(String(r.get("msg", "")) == "no_a_la_venta", "un grimorio que no vende nadie: no se puede comprar")
	for malos in [[POCION, -5], [POCION, 1.5], ["res://project.godot", 1]]:
		r = await Net.cartera.pedir("comprar_consumible", malos)
		ok(String(r.get("msg", "")) == "datos", "la sala rechaza %s" % str(malos))
	ok(Game.money == dinero, "y nada de eso me cobra")

	# --- 4) La misma peticion dos veces ---
	_a_mano("prueba:repetida", "comprar_consumible", [POCION, 1])
	var r1: Dictionary = await _respuesta("prueba:repetida")
	_a_mano("prueba:repetida", "comprar_consumible", [POCION, 1])
	var r2: Dictionary = await _respuesta("prueba:repetida")
	ok(bool(r1.get("ok", false)) and bool(r2.get("ok", false)), "las dos dicen que si (es la misma)")
	ok(Game.money == dinero - precio, "pero se cobra UNA vez (%d, esperaba %d)" % [Game.money, dinero - precio])
	ok(_pociones() == 3, "y me llevo UNA (%d)" % _pociones())
	dinero = Game.money

	# --- 5) Dos a la vez con dinero para una sola ---
	var cuantas: int = int(dinero / precio)
	_a_mano("prueba:a", "comprar_consumible", [POCION, cuantas])
	_a_mano("prueba:b", "comprar_consumible", [POCION, cuantas])
	var ra: Dictionary = await _respuesta("prueba:a")
	var rb: Dictionary = await _respuesta("prueba:b")
	ok(int(bool(ra.get("ok", false))) + int(bool(rb.get("ok", false))) == 1,
		"de dos a la vez con dinero para una, sale UNA (%s / %s)" % [ra.get("msg", "ok"), rb.get("msg", "ok")])
	ok(Game.money == dinero - precio * cuantas, "y se cobra una vez (%d)" % Game.money)
	ok(_pociones() == 3 + cuantas, "con sus pociones (%d)" % _pociones())

	# --- 5b) Usar una fuera de la pelea, con DOS clics seguidos: se gasta una ---
	var lider: PersonajeData = Game.grupo.lider()
	lider.heal_left = 0.0
	lider.current_hp = 1.0
	var habia: int = _pociones()
	Game.consumo.usar_consumible(load(POCION), lider)
	Game.consumo.usar_consumible(load(POCION), lider)
	await _hasta(func(): return not Net.cartera._gastando, 10.0)
	ok(_pociones() == habia - 1, "dos clics gastan UNA pocion (%d de %d)" % [_pociones(), habia])
	ok(lider.heal_left > 0.0 or lider.current_hp > 1.0, "y me cura")

	# --- 6) Vender ---
	var antes: int = Game.money
	var tengo: int = _pociones()
	r = await Net.cartera.pedir("vender_consumible", [POCION, tengo])
	ok(bool(r.get("ok", false)) and _pociones() == 0, "vendo todas")
	ok(Game.money == antes + Game.tienda.precio_venta_consumible(load(POCION)) * tengo, "y la sala me paga (%d)" % Game.money)
	var final_: int = Game.money

	# --- 7) Salir: lo de la sala, en la ranura ---
	await Ventana.pedir_guardado_al_anfitrion()
	await _esperar(0.3)
	Game.modales.limpiar_modales()
	Net.desconectar()
	ok(await _hasta(func(): return pid_sala <= 0 or not OS.is_process_running(pid_sala), 40.0), "la sala se cierra sola")
	ok(_dinero_en_la_ranura() == final_, "en la ranura queda lo que dijo la sala (%d)" % _dinero_en_la_ranura())

	var logs: String = OS.get_user_data_dir().path_join("logs")
	DirAccess.copy_absolute(logs.path_join("sala.log"), logs.path_join("prueba_sala_cartera_sala.log"))
	var bd := PartidaBD.new()
	if bd.abrir(Perfil.ruta_bd(SLOT)):
		var pid: String = Perfil._nube_id_de(bd)
		bd.cerrar()
		if pid != "":
			await Nube.partida_borrar(pid)
	Perfil._cerrar_bd()
	PartidaBD.borrar(Perfil.ruta_bd(SLOT))
	if pid_sala > 0 and OS.is_process_running(pid_sala):
		OS.kill(pid_sala)
	print("TODO BIEN" if fallos == 0 else "%d FALLOS" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)
