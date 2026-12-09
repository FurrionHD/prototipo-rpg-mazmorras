# EL BROTADO POR RED (08/12, el jefe probando: "murio antes de que le bajase la barra de vida y no tiene animacion... lo
# golpee y al instante salieron las bolas volando sin bajar la vida ni animacion de morir"). La pelea la lleva la SALA y yo
# la veo en ESPEJO. La sala deja al slime a 1 de vida y que se divida (sonda: brotar); yo le pego de verdad (pulsando) y
# miro en MI pantalla: sus crias salen volando DESPUES de que se le vea empezar a morir (su bloque con 'muerte_queda').
#   <godot> --headless --path . res://tools/prueba_brotado_red.tscn -- nube_local
extends "res://tools/prueba_sello_red_guion.gd"

const SLIME := "res://scenes/actors/enemy/slime.tres"


func _ready() -> void:
	prefijo = ""
	slot = 64
	puerto = 24641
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
	Net.pisos.pedir_spawn_arena(SLIME, yo.global_position + Vector2(0, 60), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 1, 15.0)
	await pelear_con(await esperar_corro(1))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	var r := await _ordenar("brotar")
	if not _ok_y(r.begins_with("ok:"), "la sala: el slime se dividira al morir y esta a 1 de vida (%s)" % r):
		return
	var bicho: Combatant = p._enemies[0] if not p._enemies.is_empty() else null
	var b: Dictionary = p._bloque_de(bicho) if bicho != null else {}
	var t := 0.0
	var t_muere := -1.0
	var t_bola := -1.0
	while t < 40.0 and (t_muere < 0.0 or t_bola < 0.0):
		if t_muere < 0.0 and t_bola < 0.0:
			apuntar_a_tiro(p)
			if not pulsar(0):
				if not (acercarme(p) and pulsar(0)):
					pasar_turno()
		for _k in 15:
			await get_tree().process_frame
			t += get_process_delta_time()
			if t_muere < 0.0 and float(b.get("muerte_queda", 0.0)) > 0.0:
				t_muere = t
			if t_bola < 0.0:
				for d in p.turno_mapa.crias._deslices:
					if bool((d as Dictionary).get("cria", false)) and float(d["t"]) >= 0.0:
						t_bola = t
	print("[brotado] vivo=%s hp=%.1f mismo_bloque=%s claves=%s enemigos=%s" % [bicho.is_alive(), bicho.current_hp,
		is_same(p._bloque_de(bicho), b), str(b.keys()), str(p._enemies.map(func(x): return x.nombre))])
	print("[brotado] empieza a morir a %.2f s; sus crias salen a %.2f s" % [t_muere, t_bola])
	_ok(t_muere >= 0.0, "en mi pantalla se le ve morir (%.2f s)" % t_muere)
	_ok(t_bola >= 0.0, "y le salen sus crias volando (%.2f s)" % t_bola)
	_ok(t_muere >= 0.0 and t_bola >= t_muere + 0.2,
		"las crias salen DESPUES de que empiece a morir (%.2f s despues)" % (t_bola - t_muere))
