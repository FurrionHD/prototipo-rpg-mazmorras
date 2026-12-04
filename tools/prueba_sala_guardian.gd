# PRUEBA (04/12): VENCER AL GUARDIAN DEL RANGO DESBLOQUEA EL NIVEL, con la pelea en la sala. Se apuntaba "al lider" de la sala,
# que no es nadie, y nadie podia ascender. Y lo aprendido en la pelea (excelia, dominio) queda en la ficha de la sala sin que
# tenga que corregirme. En la arena, con el guardian a 1 de vida.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_guardian.tscn -- nube_local
extends Node

const NOMBRE := "prueba_sala_guardian"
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
	if not await j.arrancar(NOMBRE, 82):
		_ok(false, "entro en la arena")
		await _fin()
		return
	var lider: PersonajeData = Game.grupo.lider()
	var da: int = int((load("res://scenes/actors/enemy/guardian_rango.tres") as EnemyData).nivel_que_otorga)
	for pj in Game.party:
		pj.guardianes_vencidos.erase(da)
	Net.ficha.trampas = true   # (preparar la prueba: que aun no lo hayan vencido)
	Net.ficha.declarar()
	Net.ficha.trampas = false
	var exc: float = 0.0
	for pj in Game.party:
		for s in pj.ability_internal:
			exc += float(pj.ability_internal[s])
	var g: Node2D = await j.poner("res://scenes/actors/enemy/guardian_rango.tres", Vector2(90, 0), {"modo": 1, "hp": 1.0})
	_ok(g != null and await j.pelear(g) != null, "peleo con el guardian (otorga el nivel %d)" % da)
	_ok(await j.pelear_hasta_el_final(120.0), "y lo venzo")
	await j._hasta(func(): return lider.guardianes_vencidos.get(da, false), 10.0)
	_ok(bool(lider.guardianes_vencidos.get(da, false)), "el nivel %d queda desbloqueado" % da)
	var exc2: float = 0.0
	for pj in Game.party:
		for s in pj.ability_internal:
			exc2 += float(pj.ability_internal[s])
	_ok(exc2 > exc, "y he aprendido algo (+%.2f)" % (exc2 - exc))
	Net.ficha.declarar()
	await j._esperar(2.0)
	var f := FileAccess.open(OS.get_user_data_dir().path_join("logs/%s_sala.log" % NOMBRE), FileAccess.READ)
	var no: Array = Array(f.get_as_text().split("\n")).filter(func(l): return "RECHAZADO" in l)
	_ok(no.is_empty(), "la sala no me rechaza nada: %s" % str(no).left(300))
	await _fin()


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
