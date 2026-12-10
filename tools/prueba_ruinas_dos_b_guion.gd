# LAS RUINAS CON DOS JUGADORES, guion del JUGADOR B (ver prueba_ruinas_dos_guion.gd). Apunta lo que ve con "[B] dato" y
# A lo lee de su registro.
extends "res://tools/prueba_town_dos_comun.gd"

const C := preload("res://tools/prueba_ruinas_dos_comun.gd")


func _ready() -> void:
	prefijo = "[B] "
	preload("res://scripts/world/ruinas_trazado.gd").encendidas = true
	await _esperar(0.5)
	if (await entrar_en_la_sala()).is_empty():
		print("[B] RESULTADO: FALLAN %d" % maxi(1, fallos.size()))
		get_tree().quit(1)
		return
	var arbol := get_tree()
	await esperar_fase(1, 180.0)
	Net.pisos.solicitar_entrar(1)
	var ok: bool = await _hasta(func(): return Net._mi_lugar == "piso:1" and C.tapon(arbol) != null, 60.0)
	print("[B] dato en_piso=%d" % (1 if ok else 0))
	await _hasta(func(): return C.abierta(arbol) >= 0, 40.0)
	print("[B] dato abierta=%d" % C.abierta(arbol))
	var f: Array = await esperar_fase(2, 180.0)
	var j: int = int(f[1]) if f.size() > 1 else -1
	Net.ruinas.puzle.tirar(j, 20)   # (10/12) un mecanismo desde fuera de la ruina: la sala no tiene que dejar
	print("[B] dato lejos=1")
	var ba := await _hasta(func(): return C.abiertos(arbol, j), 40.0)
	print("[B] dato barrotes=%d" % (1 if ba else 0))
	await _hasta(func(): return C.cofres_vistos(arbol, j)[0] >= 1, 20.0)
	Net.ruinas.abrir_cofre(j, 0)   # (6d) desde fuera: la sala no tiene que dejar
	print("[B] dato cofre_lejos=1")
	var co := await _hasta(func(): return C.cofres_vistos(arbol, j)[1] >= 1, 30.0)
	print("[B] dato cofre_abierto=%d" % (1 if co else 0))
	var vi := await _hasta(func(): return C.avisando(arbol, j), 40.0)
	print("[B] dato aviso=%d" % (1 if vi else 0))
	var ce := await _hasta(func(): return C.tapon(arbol) != null and C.tapon(arbol).estado(j) == C.CERRADA, 40.0)
	print("[B] dato cerrada=%d" % (1 if ce else 0))
	print("[B] dato vivo=%d" % (1 if Net._mi_lugar == "piso:1" else 0))
	var n_antes: int = arbol.get_nodes_in_group("enemy").size()   # (10/12) el boton "Brote" del panel, a la sala
	Net.dev_piso.pedir_brote()
	var br := await _hasta(func(): return arbol.get_nodes_in_group("enemy").size() > n_antes, 15.0)
	print("[B] dato brote=%d" % (1 if br else 0))
	await esperar_fase(9, 180.0)
	Net.pisos.viajar_al_pueblo()
	await _hasta(func(): return Net._mi_lugar == "pueblo", 20.0)
	print("[B] RESULTADO: ", "TODO PASA" if fallos.is_empty() else "FALLAN %d" % fallos.size())
	Net.desconectar()
	await _esperar(1.0)
	get_tree().quit(0 if fallos.is_empty() else 1)


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(0.25)
		t += 0.25
	return cond.call()
