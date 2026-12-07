# ============================================================
#  VER LOS COMPAÑEROS AL ENTRAR EN UNA PELEA (03/12, el jefe: "los compañeros desaparecen al entrar en la pelea").
#  Arena de pruebas con la partida de referencia, un bicho cerca, y CAPTURAS antes de la pelea y a los 0,3 / 1 / 3 s de
#  abrirla, mas lo que dice cada cuerpo (visible, donde, su padre). Con ventana:
#    godot --path . res://tools/ver_companeros_pelea.tscn      (las fotos en user://ver_companeros/)
#  Se cierra sola.
# ============================================================
extends Node

var _salida: String = "user://ver_companeros"


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	_correr()


func _esperar(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_tree().root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_salida, nombre])
	print("[ver] foto ", nombre)


func _informe(cuando: String, combat: Node) -> void:
	print("[ver] ---- ", cuando)
	for n in get_tree().get_nodes_in_group("aliado"):
		var c := n as CanvasItem
		print("[ver] compañero del mapa %s visible=%s en_arbol=%s pos=%s padre=%s" % [n.name, c.visible if c else "?",
			c.is_visible_in_tree() if c else "?", str((n as Node2D).global_position.round()) if n is Node2D else "?",
			n.get_parent().name if n.get_parent() else "-"])
	var jug := get_tree().get_first_node_in_group("player") as Node2D
	if jug:
		print("[ver] jugador visible=%s pos=%s" % [jug.is_visible_in_tree(), str(jug.global_position.round())])
	if combat != null and combat.get("turno_mapa") != null:
		var tm = combat.turno_mapa
		for al in combat._aliados:
			var cu: Node2D = tm.cuerpo_de(al)
			print("[ver] aliado %s cuerpo=%s visible=%s pos=%s padre=%s modulate=%s" % [al.nombre, cu.name if cu else "NINGUNO",
				cu.is_visible_in_tree() if cu else "-", str(cu.global_position.round()) if cu else "-",
				cu.get_parent().name if cu and cu.get_parent() else "-", str(cu.modulate) if cu else "-"])


func _correr() -> void:
	DirAccess.make_dir_recursive_absolute(_salida)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Game.semilla_mundo = 4016831469
	var j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar("ver_companeros", 85, 0):
		print("[ver] no se pudo entrar en el mundo")
		get_tree().quit(1)
		return
	await _esperar(60)
	Net.pisos.solicitar_entrar(6)
	await _hasta_piso(6)
	for p in [7, 8]:
		Net.mover.salto_de_prueba = true   # (07/12) piso a mano, como el panel (si no, solo por la escalera)
		Net.pisos.solicitar_piso(p, true)
		await _hasta_piso(p)
	await _esperar(90)
	for vez in 1:
		if not await _salir_de_pelea(j):
			print("[ver] no pude salir de la pelea")
			break
		await _esperar(60)
		await _una_pelea(j, vez + 1)
	print("[ver] fotos en ", ProjectSettings.globalize_path(_salida))
	await j.cerrar()
	get_tree().quit(0)


func _una_pelea(j, n: int) -> void:
	var jug: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var presa: Node2D = null
	var mejor: float = INF
	for nid in Net.enemigos._enem_nodos:
		var e = Net.enemigos._enem_nodos[nid]
		if is_instance_valid(e) and not e.esta_muerto() and int(e.get("pelea_de")) == 0:
			var d: float = (e as Node2D).global_position.distance_to(jug.global_position)
			if String(e.data.resource_path).contains("chillon"):
				d -= 100000.0   # el murcielago del caso del jefe, primero
			if d < mejor:
				mejor = d
				presa = e
	if presa == null:
		print("[ver] no hay enemigo")
		return
	_informe("PELEA %d: ANTES" % n, null)
	await _foto("p%d_1_antes" % n)
	j.pelear_con(presa)
	var combat: Node = null
	var k: int = 0
	for _i in 900:
		await _esperar(1)
		k += 1
		if n == 1 and k % 3 == 0 and k <= 60:   # RAFAGA de la entrada (la 1a pelea): una foto cada 3 fotogramas
			var vis: Array = []
			for c in get_tree().get_nodes_in_group("aliado"):
				vis.append("%s%s" % ["V" if (c as CanvasItem).is_visible_in_tree() else "-", str((c as Node2D).global_position.round())])
			print("[ver] rafaga f%d pantalla=%s %s" % [k, j.pantalla() != null, " ".join(vis)])
			await _foto("p1_rafaga_%02d" % k)
		combat = j.pantalla()
		if combat != null and Net.peleas.espejando() and (n != 1 or k > 60):
			break
	await get_tree().create_timer(0.3, true, false, true).timeout
	_informe("PELEA %d: 0,3 s DENTRO" % n, combat)
	await _foto("p%d_2_dentro_0s3" % n)
	await get_tree().create_timer(1.7, true, false, true).timeout
	_informe("PELEA %d: 2 s DENTRO" % n, combat)
	await _foto("p%d_3_dentro_2s" % n)


# Como medir_tirones: huir (Pasar arrimado al borde) hasta que se cierre.
func _salir_de_pelea(j) -> bool:
	var t := 0.0
	while (Game.en_pelea.hay_pelea_en_pantalla() or Net.peleas.espejando()) and t < 60.0:
		var p: Node = j.pantalla()
		if p != null and int(p.get("_state")) == 1:
			var arena = p.turno_mapa._arena()
			var cuerpo = p.turno_mapa.get("_cuerpo")
			if arena != null and is_instance_valid(cuerpo):
				var tramo: Dictionary = arena._tramo_cercano(cuerpo.global_position)
				if not tramo.is_empty():
					var q: Vector2 = tramo["q"]
					cuerpo.global_position = q + (cuerpo.global_position - q).limit_length(2.0)
			j.pulsar(5)
		if p != null and p.acabada():
			p.acciones._on_continue_pressed()
		await j._esperar(0.25)
		t += 0.25
	return not Game.en_pelea.hay_pelea_en_pantalla()


func _hasta_piso(p: int) -> void:
	for _i in 900:
		await _esperar(1)
		if Game.current_floor == p and get_tree().get_first_node_in_group("player") != null and not get_tree().paused:
			return
