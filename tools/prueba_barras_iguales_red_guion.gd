# LAS BARRAS DE DOS BICHOS IGUALES MIDEN LO MISMO (08/12, el jefe con dos ratas: "una se ve mas estrecha por la puta cara
# y eso no esta bien"). La pelea la lleva la SALA y yo la veo en ESPEJO. Dos ratas: en MI pantalla la barra de vida de las
# dos (la que tengo apuntada y la otra) tiene el mismo ancho. Con -- fotos (y ventana) deja una captura en material/barras.
#   <godot> --headless --path . res://tools/prueba_barras_iguales_red.tscn -- nube_local
extends "res://tools/prueba_sello_red_guion.gd"


func _ready() -> void:
	prefijo = ""
	slot = 66
	puerto = 24643
	if FileAccess.file_exists(ORDEN):
		DirAccess.remove_absolute(_ruta(ORDEN))
	if not preparar_mundo(GRUPO_A, CASA_A, GRUPO_B, CASA_B) or not await abrir_sala_y_entrar():
		await _acabar()
		return
	await _guion()
	await _acabar()


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	var t0 := await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	if not _ok_y(Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, "estoy en la arena (%.1f s)" % t0):
		return
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(-40, 140), {})
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(60, 140), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 2, 15.0)
	await pelear_con(await esperar_corro(2))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida (que no acabe sola)")
	await _esperar(4.0)
	if OS.get_cmdline_user_args().has("fotos"):
		# (que salga una cargando, para ver su chip: paso mis turnos hasta que alguna prepare lo suyo)
		var t_c := 0.0
		while t_c < 20.0 and not p._enemies.any(func(e): return e.charging != null):
			pasar_turno()
			await _esperar(0.3)
			t_c += 0.3
		await _esperar(0.5)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://material/barras"))
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://material/barras/barras.png"))
	var anchos: Array = []
	for i in p._bloques.size():
		var b: Dictionary = p._bloques[i]
		var hp: Control = b.get("hp")
		var wrap: Control = b.get("wrap")
		var col: Control = b.get("columna")
		var cu: Node2D = p.turno_mapa.cuerpo_de(p._enemies[i])
		print("[barras] %d %s apuntada=%s ficha %.0f wrap %.0f barra %.0f mirada=%s" % [i, p._enemies[i].nombre,
			i == p._target_idx, col.size.x if col else -1.0, wrap.size.x if wrap else -1.0, hp.size.x if hp else -1.0,
			(cu.get_node_or_null("AnimatedSprite") as AnimatedSprite2D).animation if cu and cu.get_node_or_null("AnimatedSprite") else "?"])
		var arbol := func(n: Control, f: Callable, nivel: int) -> void:
			if n == null or not n.visible:
				return
			print("[barras]   %s%s %s size %s min %s esc %s" % ["  ".repeat(nivel), n.name, n.get_class(), str(n.size.round()),
				str(n.get_combined_minimum_size().round()), str(n.scale)])
			for h in n.get_children():
				if h is Control and nivel < 6:
					f.call(h, f, nivel + 1)
		arbol.call(b.get("panel"), arbol, 0)
		if hp != null and p._enemies[i].is_alive():
			anchos.append(hp.size.x)
	_ok(anchos.size() == 2 and absf(float(anchos[0]) - float(anchos[1])) < 2.0,
		"las dos ratas llevan la barra del mismo ancho (%s)" % str(anchos))
