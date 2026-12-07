# PRUEBA (04/12): LA BETA LLEGA AL PISO 12. La escalera del 12 enseña el cartel y no baja; pedirselo a la sala a pelo, tampoco; y
# subir al 11 (y volver a bajar al 12) funciona como siempre.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_tope_piso.tscn -- nube_local
extends Node

const _Pisos := preload("res://scripts/world/pisos_abiertos.gd")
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
	_ok(not _Pisos.cerrado(1) and not _Pisos.cerrado(12) and _Pisos.cerrado(13) and not _Pisos.cerrado(Game.reloj_pisos.PISO_ARENA), "del 1 al 12 y la arena, abiertos; el 13 no")
	if not await j.arrancar("prueba_tope_piso", 86, 12):
		_ok(false, "entro en el piso 12")
		await _fin()
		return
	# (06/12) EL PISO MAS HONDO LO APUNTA LA SALA (sala_cuenta.piso_hondo): en red mi juego ya no lo toca, asi que si llega
	# el 12 es que me lo ha mandado ella.
	_ok(await j._hasta(func(): return int(Game.grupo.lider().piso_hondo) == 12, 20.0),
		"el piso mas hondo lo apunta la sala al llegar (%d)" % int(Game.grupo.lider().piso_hondo))
	var bajas: Array = get_tree().get_nodes_in_group("escalera").filter(func(e): return not e.sube)
	var baja: Node = bajas[0] if not bajas.is_empty() else null
	if baja == null:   # (el guardian, sin vencer, aun no la deja ver)
		baja = preload("res://scripts/world/stairs.gd").new()
		baja.piso_abajo = 13
		get_tree().current_scene.add_child(baja)
	_ok(baja.hundida() and baja.has_node("ChoqueDerrumbe"), "la bajada del 12 esta bajo el derrumbe (%s)" % baja.texto_interaccion())
	baja.interact_with_player()
	await get_tree().process_frame
	var cartel: Node = get_tree().get_first_node_in_group("aviso_pisos")
	_ok(cartel != null, "la escalera del 12 enseña el cartel")
	baja.interact_with_player()
	await get_tree().process_frame
	_ok(get_tree().get_nodes_in_group("aviso_pisos").size() == 1, "una sola vez")
	if cartel != null:
		cartel.cerrar()
	await j._esperar(1.0)
	_ok(not get_tree().paused and get_tree().get_first_node_in_group("aviso_pisos") == null, "se cierra y el mundo sigue")
	Net.mover.salto_de_prueba = true   # (07/12) piso a mano, como el panel (si no, solo por la escalera)
	Net.pisos.solicitar_piso(13, false)
	await j._esperar(4.0)
	_ok(Game.current_floor == 12 and Net.pisos.mi_piso() == 12, "pedirselo a la sala a pelo no me baja (piso %d)" % Game.current_floor)
	Net.mover.salto_de_prueba = true   # (07/12) piso a mano, como el panel (si no, solo por la escalera)
	Net.pisos.solicitar_piso(11, true)
	_ok(await j._hasta(func(): return Net.pisos.mi_piso() == 11, 40.0), "subir al 11, si")
	await j._esperar(3.0)
	_ok(get_tree().get_nodes_in_group("escalera").any(func(e): return not e.sube and not e.hundida()), "la del 11 esta abierta")
	_ok(int(Game.grupo.lider().piso_hondo) == 12, "al subir al 11 el piso mas hondo sigue en el 12")
	Net.mover.salto_de_prueba = true   # (07/12) piso a mano, como el panel (si no, solo por la escalera)
	Net.pisos.solicitar_piso(12, false)
	_ok(await j._hasta(func(): return Net.pisos.mi_piso() == 12, 40.0), "y volver a bajar al 12")
	await _fin()


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
