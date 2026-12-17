# DONDE CREE LA SALA QUE ESTAS (17/12, el jefe: "el del hacha es el de arriba y mira donde ha salido el area"). Algo te mueve
# (empujon, salto del Oportunista) y te toca enseguida: la copia de tu cuerpo en la sala aun va de camino. Andas casi todo tu
# circulo y cargas un golpe: la sala tiene que tenerte donde te ves tu, y la marca de la carga salir de tus pies.
#   <godot> --headless --path . res://tools/prueba_pos_turno_red.tscn -- nube_local
extends "res://tools/prueba_carga_sigue_red_guion.gd"


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(0, 160), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 1, 15.0)
	await pelear_con(await esperar_corro(1))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida")
	var tm = p.turno_mapa
	var r := await _ordenar("pos_empujar_y_turno")
	if not _ok_y(r.begins_with("ok:"), "la sala me mueve 70 px y me da el turno (%s)" % r):
		return
	var al: Combatant = p._aliados[0]
	await _hasta(func(): return p._state == p.State.WAITING_PLAYER and p._player == al and tm._fase == tm.Fase.MOVIENDO, 8.0)
	await _esperar(1.0)   # que acabe el empujon en mi pantalla
	var cuerpo: Node2D = tm.cuerpo_de(al)
	var radio: float = tm._radio
	# Casi todo el circulo, hacia donde quepa en la arena (para el otro lado de donde le empujan, si cabe: es lo que se recortaba).
	var fin: Vector2 = tm._inicio
	for dir in [Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2(1, -1).normalized(), Vector2.UP, Vector2.DOWN, Vector2.LEFT]:
		var q: Vector2 = tm._inicio + dir * radio * 0.9
		if tm._en_arena(q):
			fin = q
			break
	_ok(fin != tm._inicio, "hay sitio para andar casi todo el circulo")
	tm._colocar(al, cuerpo, fin)
	await _esperar(0.3)
	tm.apunte = tm.pies_de(al) + Vector2(0.0, 100.0)
	tm._hay_apunte = true
	p.espejo.volcado_red._responder_al_anfitrion({"tipo": "habilidad", "ruta": "res://resources/abilities/disparo_cargado.tres",
		"obj": 0, "apunte": tm.apuntado.apunte_para_red()})
	await _esperar(1.5)
	var d: PackedStringArray = (await _ordenar("pos_donde")).split(":")
	var sala := Vector2(float(d[1]), float(d[2]))
	var mio: Vector2 = cuerpo.global_position
	print("[pos] radio %.0f | yo %s | la sala %s" % [radio, str(mio.round()), str(sala)])
	_ok(mio.distance_to(sala) < 3.0, "la sala me tiene donde me veo (a %.0f px)" % mio.distance_to(sala))
	_ok(sala.distance_to(fin) < 3.0, "y es donde estaba al elegir (a %.0f px)" % sala.distance_to(fin))
	var b: PackedStringArray = (await _ordenar("pos_borde")).split(":")
	_ok(b.size() == 3 and int(b[1]) <= 1, "si empece fuera del borde, la sala no me mete dentro (%s)" % str(b))
	_ok(b.size() == 3 and int(b[2]) > 30, "y si estaba dentro, sigue sin dejarme salir")
