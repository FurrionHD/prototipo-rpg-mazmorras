# PRUEBA (13/12): UN BICHO TE EMBISTE CON UN MINIJUEGO DELANTE. La sala te lo reserva, tu juego no puede pelear y se lo
# devuelve. La sala rechazaba la devolucion y el bicho se quedaba congelado y reservado para siempre: con eso te creia
# peleando, y ni te goteaban las pociones ni te corrian los estados (asomaba 1 de cada 3 veces en prueba_sala_botin).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_devolver_bicho.tscn -- nube_local
extends Node

const NOMBRE := "prueba_devolver_bicho"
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
	if not await j.arrancar(NOMBRE, 86):
		_ok(false, "entro en la arena")
		await _fin()
		return
	var bicho: Node2D = await j.poner("res://scenes/actors/enemy/rata.tres", Vector2(60, 0), {"modo": 1, "hp": 50.0})
	_ok(bicho != null, "hay una rata a mi lado")
	if bicho == null:
		await _fin()
		return
	# El minijuego delante (una capa cualquiera: es lo que mira llegada._llega_pelea).
	var capa := CanvasLayer.new()
	add_child(capa)
	Game._active_layer = capa
	var id: int = int(bicho.get_meta("net_id"))
	Net.peleas.solicitar_pelea(id)
	await j._esperar(2.0)
	var dice: String = _registro()
	_ok("devuelve el bicho %d sin pelear" % id in dice, "con el minijuego delante, se lo devuelvo a la sala y lo suelta")
	_ok(not "RECHAZADO el resultado" in dice, "y no me lo rechaza")
	_ok(j.pantalla() == null or j.pantalla() == capa, "no se abre ninguna pelea")
	Game._active_layer = null
	capa.queue_free()
	await j._esperar(1.0)
	_ok(bicho.pelea_de == 0, "el bicho esta libre (pelea de %d)" % bicho.pelea_de)
	# Ni una muerte ni unas heridas cuelan por ahi: eso lo lleva la sala.
	Net.peleas.resultado_bicho(id, true, 0.0)
	await j._esperar(1.0)
	_ok("RECHAZADO el resultado" in _registro() and is_instance_valid(bicho) and not bicho.muerto, "decir que lo he matado no cuela")
	await j._esperar(3.0)   # (los segundos que se queda quieto al soltarlo)
	_ok(await j.pelear(bicho) != null, "y ya sin el minijuego, peleo con el")
	await _fin()


func _registro() -> String:
	var f := FileAccess.open(OS.get_user_data_dir().path_join("logs/%s_sala.log" % NOMBRE), FileAccess.READ)
	return f.get_as_text() if f != null else ""


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
