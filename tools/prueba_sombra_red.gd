# PRUEBA (07/12): LA POSICION COMO LOS COMPETITIVOS, PASOS 2a-2c. Ando por la arena (tambien contra las paredes y corriendo) y la
# SALA mueve una sombra con lo que le mando (net_mover.gd, el modelo de scripts/core/mover/): tiene que quedarse pegada a mi.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sombra_red.tscn -- nube_local
# (paso 7) y con mala red:  ... -- nube_local mala_red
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
	j.con_sonda = true   # (07/12) para leer de la sala el alboroto y los golpes que frena
	add_child(j)
	# (paso 7) MALA RED: con "mala_red" hablo con la sala por un rele con 60 ms por sentido y el 5 % de perdidas.
	if OS.get_cmdline_user_args().has("mala_red"):
		j.rele_ms = 60
		j.rele_pierde = 0.05
		print("  MALA RED: 60 ms por sentido, 5 % de perdidas")
	# En la ARENA, que empieza sin enemigos: apartarlos solo los quitaria de MI juego, y en la sala la sombra chocaria con ellos.
	if not await j.arrancar("prueba_sombra_red", 87):
		_ok(false, "entro en la arena")
		await _fin()
		return
	# (llegada) RECIEN ENTRADO, mi juego se coloca lejos de donde se puede aparecer (300 px por encima del porton): antes la
	# sala se lo creia los primeros 4 s; ahora solo vale cerca de la boca, el fondo o donde guarde.
	if Net.mover.MANDA:
		var yo0: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		var p_llegada: Vector2 = yo0.global_position
		yo0.recolocar(p_llegada + Vector2(0, -300))
		# (16/12) la sala recien arrancada puede tardar ~2 s en contestar (22 lotes sin creer en vez de 3): se espera a que me
		# devuelva y se dice cuanto ha tardado; si no me devuelve, falla igual.
		var t0: int = Time.get_ticks_msec()
		await j._esperar(0.5)
		await j._hasta(func(): return yo0.global_position.distance_to(p_llegada) < 40.0, 8.0)
		print("  la sala me ha devuelto en %d ms" % (Time.get_ticks_msec() - t0))
		_ok(yo0.global_position.distance_to(p_llegada) < 40.0,
			"al entrar no me puedo poner donde quiera: la sala me devuelve (%.0f px de donde llegue)" % yo0.global_position.distance_to(p_llegada))
	var lider: PersonajeData = Game.grupo.lider()
	var vol0: float = float(lider.ability_internal.get("voluntad", 0.0))
	var osc: float = Game.excelia.oscuridad_actual()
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
	# (paso 6) LA OSCURIDAD LA PAGA LA SALA: andando a oscuras sube la Voluntad (su juego ya no la suma por su cuenta).
	var vol1: float = float(lider.ability_internal.get("voluntad", 0.0))
	print("  oscuridad %.2f, Voluntad %.3f -> %.3f" % [osc, vol0, vol1])
	if osc > 0.05:
		_ok(vol1 > vol0, "andando a oscuras la sala me sube la Voluntad (%.3f -> %.3f)" % [vol0, vol1])
	# (2b, 2c) lo que frena y el agotado los saca la sala de mi ficha y de su aguante: tienen que coincidir SIEMPRE.
	_ok(int(u.get("distinto", -1)) == 0, "la sala saca el mismo freno que yo (%d pasos distintos)" % int(u.get("distinto", -1)))
	_ok(int(u.get("agot_distinto", -1)) == 0, "y el mismo agotado (%d pasos distintos)" % int(u.get("agot_distinto", -1)))
	# (07/12) Y PEGADA: se separaba en la arena porque la sala montaba en SU arena la caracol de la puerta, con su choque
	# (door.gd miraba el global). Al entrar al piso se coloca una vez (la sonda de net_mover la recoloca): no cuenta.
	_ok(float(u.get("medio", 999.0)) < 1.0, "la sombra va pegada a mi: media %.2f px" % float(u.get("medio", 999.0)))
	_ok(float(u.get("max", 999.0)) < 2.0, "como mucho %.2f px" % float(u.get("max", 999.0)))
	# (paso 3-4) LA SALA MANDA: solo con el interruptor encendido (net_mover.MANDA; 07/12 apagado hasta cerrarlo).
	if Net.mover.MANDA:
		await _manda()
	await _fin()


# (07/12, TODO AL SERVIDOR) EL GOLPE Y EL RUIDO los decide la sala, no mi juego.
#   - Golpe: ando, y a mitad le pido una pelea (un golpe) sin que mi juego marque los pasos del golpe: la sala los frena
#     y me devuelve; ando bastante menos que sin golpe.
#   - Ruido: corriendo el alboroto del piso SUBE y en sigilo BAJA, sin que mi juego mande nada (lo cuenta con mi sombra).
func _golpe_y_ruido(yo: Node2D) -> void:
	var a: Vector2 = yo.global_position
	Input.action_press(&"move_right")
	await j._esperar(1.0)
	Input.action_release(&"move_right")
	await j._esperar(0.8)
	var d1: float = yo.global_position.x - a.x
	var b: Vector2 = yo.global_position
	Input.action_press(&"move_left")
	await j._esperar(0.2)
	Net.peleas.solicitar_pelea(999999)   # (un golpe a nada: la sala no da pelea, pero el golpe es golpe)
	await j._esperar(0.8)
	Input.action_release(&"move_left")
	await j._esperar(0.8)
	var d2: float = b.x - yo.global_position.x
	var forzados: int = int(j.dato_sala("golpe_forzado_" + Identidad.id))
	print("  golpe: sin el ando %.0f px, con el %.0f (la sala frena %d pasos)" % [d1, d2, forzados])
	_ok(forzados >= 20 and d2 < d1 - 30.0, "al golpear no se anda: lo frena la SALA aunque mi juego no lo diga (%.0f px frente a %.0f; %d pasos)" % [d2, d1, forzados])
	var clave: String = "alboroto_piso_%d" % Game.reloj_pisos.PISO_ARENA
	var r0: int = int(j.dato_sala(clave))
	Input.action_press(&"correr")
	Input.action_press(&"move_right")
	await j._esperar(2.0)
	Input.action_release(&"move_right")
	Input.action_release(&"correr")
	await j._esperar(1.5)
	var r1: int = int(j.dato_sala(clave))
	Input.action_press(&"sigilo")
	await j._esperar(3.0)
	Input.action_release(&"sigilo")
	await j._esperar(1.5)
	var r2: int = int(j.dato_sala(clave))
	print("  alboroto del piso en la sala: %d, corriendo %d, en sigilo %d" % [r0, r1, r2])
	_ok(r1 >= r0 + 5, "corriendo, la SALA sube el alboroto del piso (%d -> %d)" % [r0, r1])
	_ok(r2 < r1, "en sigilo lo baja (%d -> %d)" % [r1, r2])


# (16/12) Si el bicho me ha alcanzado, la pelea seguia abierta y lo siguiente (golpe, ruido, oscuridad) se media DENTRO de
# ella: 4 MAL que no eran del juego. Se acaba, y me pongo donde habria quedado huyendo.
func _salir_de_la_pelea(yo: Node2D, sitio: Vector2) -> void:
	if not (Game.en_pelea.hay_pelea_en_pantalla() or Net.peleas.espejando()):
		return
	var g = preload("res://tools/prueba_town_dos_comun.gd").new()
	add_child(g)
	_ok(await g.pelear_hasta_el_final(90.0), "acabo la pelea con el bicho que me ha alcanzado")
	g.queue_free()
	Net.mover.salto_de_prueba = true
	yo.recolocar(sitio)
	await j._esperar(1.0)
	Net.mover.salto_de_prueba = false


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)


# (paso 3-4) andando normal casi no me corrige; con trampa de velocidad tira de mi; un salto sin motivo no se lo cree.
func _manda() -> void:
	# (paso 3-4) LA SALA MANDA: andando normal casi no me corrige; y si mi juego hace trampa (andar al triple), tira de mi.
	var c0: int = Net.mover.correcciones
	print("  correcciones andando normal: %d (la ultima %.1f px)" % [c0, Net.mover.ultima_correccion])
	_ok(c0 <= 2, "andando normal la sala casi no me corrige (%d)" % c0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var p0: Vector2 = yo.global_position
	yo.walk_speed = 300.0   # TRAMPA: mi juego anda al triple
	Input.action_press(&"move_left")
	await j._esperar(1.5)
	Input.action_release(&"move_left")
	await j._esperar(1.0)
	yo.walk_speed = 100.0
	var andado: float = absf(yo.global_position.x - p0.x)
	_ok(Net.mover.correcciones > c0 and andado < 200.0,
		"con trampa, la sala me devuelve a lo que puedo andar (%.0f px en 1,5 s; al triple serian ~450; %d correcciones)" % [
		andado, Net.mover.correcciones - c0])
	# (saltos) TRAMPA: mi juego se teletransporta 100 px (con recolocar, que marca el salto) sin entrar a un piso ni salir de
	# una pelea. La sala no se lo cree y me devuelve.
	await j._esperar(1.0)
	var antes_salto: Vector2 = yo.global_position
	yo.recolocar(antes_salto + Vector2(100, 0))
	Input.action_press(&"move_up")   # (andar un poco para que salgan pasos)
	await j._esperar(0.3)
	Input.action_release(&"move_up")
	await j._esperar(1.5)
	print("  tras el salto falso: %s (antes %s)" % [str(yo.global_position), str(antes_salto)])
	_ok(absf(yo.global_position.x - antes_salto.x) < 20.0,
		"un salto sin motivo: la sala no se lo cree y me devuelve (%.0f px de donde estaba)" % absf(yo.global_position.x - antes_salto.x))
	# (paso 6) EL AGUANTE LO LLEVA LA SALA: si mi juego se lo cambia (aqui a 1, y agotado), ella me devuelve el suyo.
	var ag_sala: float = yo.current_stamina
	yo.current_stamina = 1.0
	yo._exhausted = true
	await j._esperar(1.0)
	print("  aguante: %.1f antes de la trampa, %.1f despues (agotado %s)" % [ag_sala, yo.current_stamina, str(yo._exhausted)])
	_ok(absf(yo.current_stamina - ag_sala) < 25.0 and not yo._exhausted,
		"mi aguante lo manda la sala: me lo pongo a 1 y me devuelve el suyo (%.1f, antes %.1f)" % [yo.current_stamina, ag_sala])
	await _huida(yo)
	await _golpe_y_ruido(yo)
	# (paso 6) LA OSCURIDAD LA PAGA LA SALA: sin farolillo (se lo pido a ella) ando a oscuras y me sube la Voluntad.
	await Net.ficha.hacer("utiles.desequipar_herramienta", [ToolData.Tipo.LAMPARA])
	var lider: PersonajeData = Game.grupo.lider()
	var vol0: float = float(lider.ability_internal.get("voluntad", 0.0))
	for dir in [&"move_right", &"move_left", &"move_right"]:
		Input.action_press(dir)
		await j._esperar(1.5)
		Input.action_release(dir)
	await j._esperar(1.5)
	var vol1: float = float(lider.ability_internal.get("voluntad", 0.0))
	print("  sin farolillo (oscuridad %.2f): Voluntad %.4f -> %.4f" % [Game.excelia.oscuridad_actual(), vol0, vol1])
	_ok(vol1 > vol0, "andando a oscuras la SALA me sube la Voluntad (%.4f -> %.4f)" % [vol0, vol1])



# (paso 6) LA HUIDA LA PAGA LA SALA: me pone un bicho al lado (el spawner de la arena, que lleva ella), me persigue y corro
# en contra: cada 55 px que le saco, Agilidad (la cuenta la sala con mi sombra; mi juego ya no la suma).
func _huida(yo: Node2D) -> void:
	var lider: PersonajeData = Game.grupo.lider()
	var agi0: float = float(lider.ability_internal.get("agilidad", 0.0))
	# Corriendo hago ruido, me oye y me persigue, y como corro mas que el le saco distancia.
	# Que te OIGA tiene su suerte (y con la mala red mas): hasta 3 intentos, cada uno con un bicho nuevo desde el mismo sitio.
	var inicio: Vector2 = yo.global_position
	var bicho: Node2D = null
	var x_bicho: float = 0.0
	for intento in 3:
		if intento > 0:
			print("  (no me ha oido: otro bicho)")
			Net.pisos.pedir_limpiar_arena()
			await j._hasta(func(): return get_tree().get_nodes_in_group("enemy").is_empty(), 10.0)
			Net.mover.salto_de_prueba = true
			yo.recolocar(inicio)
			await j._esperar(1.0)
			Net.mover.salto_de_prueba = false
		# Ya CORRIENDO, el bicho a 90 px detras: un slime OYE como mucho a 130 (enemy.hearing_max) y a quien corre a ~112; a
		# 200 solo te pillaba si deambulaba hacia ti, y quieto a 100 a veces se echaba encima y abria una PELEA.
		Input.action_press(&"correr")
		Input.action_press(&"move_left")
		await j._esperar(0.25)
		Net.pisos.pedir_spawn_arena("res://scenes/actors/enemy/slime.tres", yo.global_position + Vector2(90, 0), {})
		await j._hasta(func(): return not get_tree().get_nodes_in_group("enemy").is_empty(), 10.0)
		bicho = get_tree().get_nodes_in_group("enemy")[0] as Node2D
		x_bicho = bicho.global_position.x
		print("  bicho en %s, yo en %s" % [str(bicho.global_position), str(yo.global_position)])
		for _k in 6:
			await j._esperar(0.5)
			if _k % 2 == 1:
				print("    corriendo: yo %s, bicho %s (a %.0f px)" % [str(yo.global_position), str(bicho.global_position), yo.global_position.distance_to(bicho.global_position)])
		Input.action_release(&"move_left")
		Input.action_release(&"correr")
		if Game.en_pelea.hay_pelea_en_pantalla():
			print("  (me ha alcanzado: pelea abierta, no hay huida que medir)")
			break
		if bicho.global_position.x < x_bicho - 60.0:
			break
	_ok(bicho.global_position.x < x_bicho - 60.0, "el bicho me persigue (%.0f px hacia mi)" % (x_bicho - bicho.global_position.x))
	await j._esperar(1.5)
	var agi1: float = float(lider.ability_internal.get("agilidad", 0.0))
	print("  huyendo del bicho: Agilidad %.4f -> %.4f" % [agi0, agi1])
	_ok(agi1 > agi0, "huyendo de un bicho la SALA me sube la Agilidad (%.4f -> %.4f)" % [agi0, agi1])
	await _salir_de_la_pelea(yo, inicio + Vector2(-400, 0))
	Net.pisos.pedir_limpiar_arena()
	await j._hasta(func(): return get_tree().get_nodes_in_group("enemy").is_empty(), 10.0)
