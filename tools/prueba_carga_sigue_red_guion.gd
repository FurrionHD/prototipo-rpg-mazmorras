# TU GOLPE CARGADO VA CONTIGO, POR RED (08/12, el jefe: "movi al jugador y su marca de golpe no se movio con el; si te
# desplazan tu golpe se mueve tambien, sale desde el personaje, menos magias"). La pelea la lleva la SALA y yo la veo en
# ESPEJO. Le pido a la sala (sonda) que el primero de los mios empiece a cargar el Disparo cargado (una LINEA que sale de
# el) y luego que algo le empuje 60 px hacia abajo; en MI pantalla su huella de carga tiene que bajar con el.
#   <godot> --headless --path . res://tools/prueba_carga_sigue_red.tscn -- nube_local
extends "res://tools/prueba_sello_red_guion.gd"



func _ready() -> void:
	prefijo = ""
	slot = 65
	puerto = 24642
	if FileAccess.file_exists(ORDEN):
		DirAccess.remove_absolute(_ruta(ORDEN))
	if not preparar_mundo(GRUPO_A, CASA_A, GRUPO_B, CASA_B) or not await abrir_sala_y_entrar():
		await _acabar()
		return
	await _guion()
	await _acabar()


# El origen de la huella de CARGA que se ve en mi arena (Vector2.INF si no hay).
func _origen_carga(p: Node) -> Vector2:
	var arena = p.turno_mapa._arena()
	if arena == null:
		return Vector2.INF
	for h in arena.huellas.values():
		var f = (h as Dictionary).get("forma")
		if f != null and f.tipo == CombatFormas.Tipo.LINEA:
			return f.origen
	return Vector2.INF


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	var t0 := await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	if not _ok_y(Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, "estoy en la arena (%.1f s)" % t0):
		return
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(0, 160), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 1, 15.0)
	await pelear_con(await esperar_corro(1))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida (que no acabe sola)")
	var r := await _ordenar("aliado_cargar")
	if not _ok_y(r.begins_with("ok:"), "la sala: uno de los mios empieza a cargar el Disparo cargado (%s)" % r):
		return
	var t := await _hasta(func(): return _origen_carga(p) != Vector2.INF, 5.0)
	var antes: Vector2 = _origen_carga(p)
	if not _ok_y(antes != Vector2.INF, "en mi pantalla sale su huella de carga (%.1f s)" % t):
		return
	r = await _ordenar("aliado_empujar")
	_ok(r.begins_with("ok:"), "la sala: algo le empuja 60 px hacia abajo (%s)" % r)
	t = await _hasta(func(): return _origen_carga(p).y - antes.y > 50.0, 5.0)
	var despues: Vector2 = _origen_carga(p)
	print("[carga] huella de %s a %s" % [str(antes.round()), str(despues.round())])
	_ok(despues != Vector2.INF and despues.y - antes.y > 50.0 and absf(despues.x - antes.x) < 10.0,
		"y su huella baja con el (de %s a %s, %.1f s)" % [str(antes.round()), str(despues.round()), t])
