# DOS JUGADORES LLEGAN A LOS PISOS POR LA SALA (08/12, lo de estos dias: las escaleras en la pared, la llegada en
# formacion, la despensa con dibujo nuevo, los choques con el contorno). Guion de A (el proceso de la prueba); el de B en
# prueba_llegada_dos_b_guion.gd.
#   1) A baja al 1 y luego B: cada uno llega DELANTE DE LA ESCALERA de la pared (actores._pared_boca) y la sala no lo
#      mueve de ahi (sigue en el mismo sitio unos segundos despues; antes lo devolvia al centro de la sala).
#   2) A ve a B junto a la escalera (su espejo).
#   3) Los dos ven LOS MISMOS RECOLECTABLES: celda, material, dibujo y lado de la pared (la firma de cada uno).
#   4) Lo mismo en el piso 2 (por la escalera de bajada).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_llegada_dos.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const C := preload("res://tools/prueba_llegada_dos_comun.gd")


func _ready() -> void:
	slot = 83
	puerto = 24617
	registro_b = "user://logs/prueba_llegada_dos_b.log"
	if not await empezar("prueba_llegada_dos_b"):
		await _fin()
		return
	await _guion()
	await _fin()


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(0.25)
		t += 0.25
	return cond.call()


func _piso(n: int, fase: int) -> void:
	_ok(await _hasta(func(): return Net._mi_lugar == "piso:%d" % n and get_tree().get_first_node_in_group("dungeon_floor") != null, 40.0),
		"bajo al piso %d" % n)
	await _esperar(3.0)
	var d: float = C.distancia_a_boca(get_tree())
	_ok(d < C.DELANTE, "en el %d llego delante de la escalera de la pared (a %.0f px)" % [n, d])
	var antes: Vector2 = C.jugador(get_tree()).global_position
	await _esperar(4.0)
	var movido: float = C.jugador(get_tree()).global_position.distance_to(antes)
	_ok(movido < 4.0, "y la sala no me mueve de ahi (%.1f px)" % movido)
	escribir_fase(fase)   # ahora B
	var bd := await _dato_de_b("boca_%d" % n, 90.0)
	_ok(bd >= 0 and bd < int(C.DELANTE), "B llega delante de la escalera del %d (a %d px)" % [n, bd])
	_ok(await _dato_de_b("quieto_%d" % n, 30.0) == 1, "y a B tampoco lo mueve la sala")
	# su espejo, junto a la escalera
	var b := C.boca(get_tree())
	var visto := false
	for r in get_tree().get_nodes_in_group("aliado"):
		if r.get_script() != null and str(r.get_script().resource_path).ends_with("remote_player.gd"):
			if (r as Node2D).global_position.distance_to(Vector2(b["pos"])) < C.DELANTE * 1.5:
				visto = true
	_ok(visto, "veo a B junto a la escalera")
	var f: Array = C.firma(get_tree())
	var fb := await _dato_de_b("firma_%d" % n, 30.0)
	print("[dev] piso %d: %d recolectables (%d de despensa), firma %d; B: %d" % [n, f[0], f[1], f[2], fb])
	_ok(f[1] > 0, "hay despensa en el piso (%d)" % f[1])
	_ok(fb == int(f[2]), "B ve los mismos recolectables, con los mismos dibujos y lados de pared")


func _guion() -> void:
	Net.pisos.solicitar_entrar(1)
	await _piso(1, 1)
	# los dos bajan al 2 (A primero)
	Net.mover.salto_de_prueba = true
	Net.pisos.solicitar_piso(2, false)   # (el 2o es "sube": bajando, false; ver stairs.gd)
	await _piso(2, 2)
	escribir_fase(9)
	Net.pisos.viajar_al_pueblo()
	await _hasta(func(): return Net._mi_lugar == "pueblo", 20.0)
