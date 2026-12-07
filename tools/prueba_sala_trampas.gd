# PRUEBA (04/12): UN JUEGO MODIFICADO NO LE CUELA NADA A LA SALA (vale_sala.gd). Desde dentro de un piso se le manda lo que un tramposo
# mandaria: que un enemigo ha muerto, que el jefe ha caido, que estoy en otro piso, lo vivido por otro. Y lo que solo manda ella
# (revivir vetas, soltar cosas al suelo...) el motor ni lo deja pasar: va con "authority" (test_red_quien_manda).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_trampas.tscn -- nube_local
extends Node

const NOMBRE := "prueba_sala_trampas"
var j = null
var malos := 0


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL: ") + t)
	if not c:
		malos += 1


func _registro() -> String:
	return FileAccess.get_file_as_string(OS.get_user_data_dir().path_join("logs/%s_sala.log" % NOMBRE))


func _rechaza(que: String, texto: String) -> void:
	await j._hasta(func(): return _registro().contains("RECHAZADO " + texto), 6.0)
	_ok(_registro().contains("RECHAZADO " + texto), "%s: la sala lo rechaza" % que)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar(NOMBRE, 98, 1):
		_ok(false, "entro en el piso 1")
		await _fin()
		return
	await j._hasta(func(): return not Net.enemigos._enem_nodos.is_empty(), 15.0)
	var ids: Array = Net.enemigos._enem_nodos.keys()
	_ok(not ids.is_empty(), "hay enemigos en el piso (%d)" % ids.size())
	if not ids.is_empty():
		var bicho = Net.enemigos._enem_nodos[ids[0]]
		Net.peleas._pedir_resultado.rpc_id(1, int(ids[0]), true, 0.0, "piso:1")
		await _rechaza("dar por muerto a un enemigo", "el resultado de una pelea")
		_ok(is_instance_valid(bicho) and not (bicho.has_method("esta_muerto") and bicho.esta_muerto()), "y sigue vivo")
	var abiertos: Array = Game.reloj_jefes.pisos_desbloqueados()
	Net.jefes._pedir_sellar_boss.rpc_id(1, 6)
	await _rechaza("decir que ha caido el jefe del 6", "un jefe caido")
	_ok(Game.reloj_jefes.pisos_desbloqueados() == abiertos, "y los atajos siguen como estaban")
	Net._rel_lugar.rpc_id(1, "piso:12")
	await _rechaza("decir que estoy en el piso 12", "el peer")
	Net.partida._desgaste_de_ausente.rpc_id(1, "otro", [{"uid": "x", "ability_internal": {"fuerza": 999.0}}])
	await _rechaza("apuntar lo vivido por otro", "lo vivido por otro")
	Net.hogar._apuntar_tomo.rpc_id(1, "tomo_inventado")
	await _rechaza("leer un libro sin tenerlo", "un tomo leido")
	# y lo normal sigue yendo
	Net.mover.salto_de_prueba = true   # (07/12) piso a mano, como el panel (si no, solo por la escalera)
	Net.pisos.solicitar_piso(2, false)
	_ok(await j._hasta(func(): return Net.pisos.mi_piso() == 2, 40.0), "bajar al 2 de verdad, si")
	await j._esperar(2.0)
	_ok(not _registro().contains("esta en piso:2"), "y ese sitio si me lo da por bueno")
	await _fin()


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
