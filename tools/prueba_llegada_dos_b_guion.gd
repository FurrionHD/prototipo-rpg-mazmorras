# DOS JUGADORES LLEGAN A LOS PISOS, guion del JUGADOR B (ver prueba_llegada_dos_guion.gd). Apunta lo que ve con
# "[B] dato" y A lo lee de su registro.
extends "res://tools/prueba_town_dos_comun.gd"

const C := preload("res://tools/prueba_llegada_dos_comun.gd")


func _ready() -> void:
	prefijo = "[B] "
	await _esperar(0.5)
	if (await entrar_en_la_sala()).is_empty():
		print("[B] RESULTADO: FALLAN %d" % maxi(1, fallos.size()))
		get_tree().quit(1)
		return
	await esperar_fase(1, 180.0)
	Net.pisos.solicitar_entrar(1)
	await _piso(1)
	await esperar_fase(2, 180.0)
	Net.mover.salto_de_prueba = true
	Net.pisos.solicitar_piso(2, false)   # (el 2o es "sube": bajando, false; ver stairs.gd)
	await _piso(2)
	await esperar_fase(9, 180.0)
	Net.pisos.viajar_al_pueblo()
	await _hasta(func(): return Net._mi_lugar == "pueblo", 20.0)
	print("[B] RESULTADO: ", "TODO PASA" if fallos.is_empty() else "FALLAN %d" % fallos.size())
	Net.desconectar()
	await _esperar(1.0)
	get_tree().quit(0 if fallos.is_empty() else 1)


func _piso(n: int) -> void:
	_ok(await _hasta(func(): return Net._mi_lugar == "piso:%d" % n and get_tree().get_first_node_in_group("dungeon_floor") != null, 40.0),
		"bajo al piso %d" % n)
	await _esperar(3.0)
	print("[B] dato boca_%d=%d" % [n, int(minf(C.distancia_a_boca(get_tree()), 99999.0))])
	var antes: Vector2 = C.jugador(get_tree()).global_position
	await _esperar(4.0)
	print("[B] dato quieto_%d=%d" % [n, 1 if C.jugador(get_tree()).global_position.distance_to(antes) < 4.0 else 0])
	print("[B] dato firma_%d=%d" % [n, int(C.firma(get_tree())[2])])


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(0.25)
		t += 0.25
	return cond.call()
