# PRUEBA (07/12): LA POSICION COMO LOS COMPETITIVOS, PASOS 2a-2c. Ando por la arena (tambien contra las paredes y corriendo) y la
# SALA mueve una sombra con lo que le mando (net_mover.gd, el modelo de scripts/core/mover/): tiene que quedarse pegada a mi.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sombra_red.tscn -- nube_local
extends Node

var j = null
var malos := 0


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL: ") + t)
	if not c:
		malos += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	# En la ARENA, que empieza sin enemigos: apartarlos solo los quitaria de MI juego, y en la sala la sombra chocaria con ellos.
	if not await j.arrancar("prueba_sombra_red", 87):
		_ok(false, "entro en la arena")
		await _fin()
		return
	# Un rato andando en cada direccion (las paredes pararan alguna), corriendo y con sigilo.
	for paso in [[&"move_right", ""], [&"move_down", "correr"], [&"move_left", ""], [&"move_up", "sigilo"], [&"move_right", "correr"],
			[&"move_down", ""], [&"move_left", "correr"]]:
		Input.action_press(paso[0])
		if paso[1] != "":
			Input.action_press(StringName(paso[1]))
		await j._esperar(1.5)
		Input.action_release(paso[0])
		if paso[1] != "":
			Input.action_release(StringName(paso[1]))
	await j._hasta(func(): return int(Net.mover.ultimo.get("n", 0)) >= 30, 10.0)
	await j._esperar(2.5)
	var u: Dictionary = Net.mover.ultimo
	print("  sombra: %s" % str(u))
	_ok(int(u.get("n", 0)) >= 30, "la sala ha movido mi sombra con lo que le mando (%d lotes)" % int(u.get("n", 0)))
	# (2b, 2c) lo que frena y el agotado los saca la sala de mi ficha y de su aguante: tienen que coincidir SIEMPRE.
	_ok(int(u.get("distinto", -1)) == 0, "la sala saca el mismo freno que yo (%d pasos distintos)" % int(u.get("distinto", -1)))
	_ok(int(u.get("agot_distinto", -1)) == 0, "y el mismo agotado (%d pasos distintos)" % int(u.get("agot_distinto", -1)))
	# (07/12) Y PEGADA: se separaba en la arena porque la sala montaba en SU arena la caracol de la puerta, con su choque
	# (door.gd miraba el global). Al entrar al piso se coloca una vez (la sonda de net_mover la recoloca): no cuenta.
	_ok(float(u.get("medio", 999.0)) < 1.0, "la sombra va pegada a mi: media %.2f px" % float(u.get("medio", 999.0)))
	_ok(float(u.get("max", 999.0)) < 2.0, "como mucho %.2f px" % float(u.get("max", 999.0)))
	await _fin()


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
