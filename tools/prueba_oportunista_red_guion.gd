# EL OPORTUNISTA NO TE DEJA DENTRO DE NADIE (playtest 16/12: "a veces te quedas medio metido dentro del enemigo"). Con tres
# bichos alargados de verdad (jabali, ciempies y chupasimas) puestos juntos, la sala calcula el salto a la espalda de cada uno
# llegando de 8 sitios: tu caja no puede tocar la de ninguno.
#   <godot> --headless --path . res://tools/prueba_oportunista_red.tscn -- nube_local
extends "res://tools/prueba_carga_sigue_red_guion.gd"


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var i: int = 0
	for b in ["jabali", "ciempies", "chupasimas"]:
		Net.pisos.pedir_spawn_arena("res://scenes/actors/enemy/%s.tres" % b, yo.global_position + Vector2(-50 + i * 50, 150), {})
		i += 1
	await pelear_con(await esperar_corro(3))
	await _hasta(func(): return pantalla() != null, 10.0)
	if not _ok_y(pantalla() != null, "la pelea se abre en el mapa"):
		return
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida")
	await _hasta(func(): return pantalla()._enemies.size() >= 2, 8.0)
	var r: String = await _ordenar("pos_espalda")
	print("[espalda] %s" % r)
	var d: PackedStringArray = r.split(":")
	if not _ok_y(d.size() == 5 and int(d[4]) >= 16, "la sala calcula los saltos de al menos dos bichos"):
		return
	_ok(int(d[3]) <= int(d[4]) / 4, "casi siempre hay sitio (%s sin sitio de %s)" % [d[3], d[4]])
	_ok(int(d[1]) >= 0, "nunca quedo dentro de nadie: peor hueco %s px (con la cuenta de antes, %s)" % [d[1], d[2]])
