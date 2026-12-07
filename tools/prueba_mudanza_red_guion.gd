# Guion de los dos jugadores de prueba_mudanza_red.gd (07/12, la MUDANZA a un mundo ajeno: scripts/net/red/mudanza_sala.gd).
#   MA: Ana, dentro. Le deja entrar a B; a su PRIMERA mudanza dice que no (viendo lo que trae); a la segunda, que si.
#   MB: Berto, nuevo. Trae una partida INFLADA (nivel 500, un billon de monedas, Fuerza 99999, 50000 pociones): la primera vez
#       no le dejan y le vuelven a pedir personaje; la segunda entra, y con todo RECORTADO a lo posible.
# Se lanza desde prueba_mudanza_red.gd (no a mano): "-- cliente_sala <puerto> <clave> <identidad> <rol> nube_local".
extends Node

const PASO := 0.25
const POCION := "res://resources/consumables/pocion_mana_menor.tres"

var rol := ""
var fallos := 0
var _entrado := false
var _pedidas := 0


func ok(c: bool, t: String) -> void:
	print("[%s] %s %s" % [rol, "OK   " if c else "FALLO", t])
	if not c:
		fallos += 1


func _esperar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(PASO)
		t += PASO
	return cond.call()


func _boton(texto: String) -> Button:
	for n in get_tree().root.find_children("*", "Button", true, false):
		if (n as Button).text == texto and n.is_visible_in_tree():
			return n
	return null


# El texto de la pregunta que tengo delante (la etiqueta junto a Aceptar).
func _pregunta() -> String:
	var b := _boton("Aceptar")
	if b == null:
		return ""
	for l in b.get_parent().get_parent().find_children("*", "Label", true, false):
		return (l as Label).text
	return ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("cliente_sala")
	var puerto := int(args[i + 1])
	var clave_sala: String = args[i + 2]
	Identidad.id = args[i + 3]
	rol = args[i + 4]
	Identidad.nombre = "Ana" if rol == "MA" else "Berto"
	Net.partida.entrada_lista.connect(func():
		var arbol := get_tree()
		arbol.change_scene_to_file("res://scenes/levels/town.tscn")
		await arbol.process_frame
		Net.anunciar_lugar("pueblo")
		_entrado = true)
	# MB: cada vez que el mundo le pide personaje, intenta MUDARSE con su partida inflada.
	Net.partida.pedir_personaje.connect(func(_n: String):
		_pedidas += 1
		Net.partida.mandar_alta_jugador(_inflado()))
	await _esperar(0.5)
	ok(Net.unirse("127.0.0.1", clave_sala, puerto, true) == OK, "me conecto a la sala")
	ok(await _hasta(func(): return _entrado, 150.0), "entro en el mundo")
	await _esperar(1.0)
	if rol == "MA":
		await _guion_a()
	else:
		await _guion_b()
	print("[%s] %s" % [rol, "TODO BIEN" if fallos == 0 else "%d FALLOS" % fallos])
	get_tree().quit(0 if fallos == 0 else 1)


func _inflado() -> JugadorData:
	var jd := JugadorData.new()
	var pj := PersonajeData.new()
	pj.nombre = "Bruto"
	Game.grupo.asegurar_uid(pj)
	pj.asegurar_stats()
	pj.level = 500
	pj.ability_internal["fuerza"] = 99999.0
	pj.ability_consolidado["fuerza"] = 99999.0
	jd.personajes = [pj]
	jd.equipo = [pj]
	jd.dinero = 1_000_000_000_000
	jd.consumibles = {POCION: 50000}
	return jd


func _guion_a() -> void:
	ok(await _hasta(func(): return _boton("Aceptar") != null, 60.0), "me preguntan si dejo entrar a Berto")
	_boton("Aceptar").pressed.emit()
	# 1) Su primera mudanza: la veo y digo que no.
	ok(await _hasta(func(): return _pregunta().contains("quiere traer"), 60.0), "me preguntan si le dejo traer su partida")
	var txt: String = _pregunta()
	ok(txt.contains("Bruto") and txt.contains("Nv.500"), "y veo lo que trae (%s)" % txt)
	_boton("Rechazar").pressed.emit()
	# 2) La segunda: que si.
	await _esperar(1.0)
	ok(await _hasta(func(): return _pregunta().contains("quiere traer"), 60.0), "me lo vuelve a preguntar")
	_boton("Aceptar").pressed.emit()
	ok(await _hasta(func(): return Net._num_humanos == 2, 60.0), "Berto ya esta dentro")
	ok(await _hasta(func(): return Net._num_humanos == 1, 90.0), "Berto se ha ido")
	Net.desconectar()


func _guion_b() -> void:
	ok(_pedidas >= 2, "la primera no me la dejaron traer: me volvieron a pedir personaje (%d)" % _pedidas)
	var l: PersonajeData = Game.grupo.lider()
	ok(l != null and l.nombre == "Bruto", "entro con Bruto, el de mi partida")
	if l != null:
		ok(l.level <= 99, "con el nivel recortado (%d)" % l.level)
		ok(float(l.ability_internal.get("fuerza", 0.0)) <= float(l.ability_base_nivel.get("fuerza", 0.0)) + 999.0,
			"y la Fuerza a lo posible (%.0f)" % float(l.ability_internal.get("fuerza", 0.0)))
	ok(Game.money <= 99_999_999, "el dinero, a lo posible (%d)" % Game.money)
	ok(int(Game.consumables.get(load(POCION), 0)) <= 9999, "las pociones tambien (%d)" % int(Game.consumables.get(load(POCION), 0)))
	await _esperar(2.0)
	Net.desconectar()
