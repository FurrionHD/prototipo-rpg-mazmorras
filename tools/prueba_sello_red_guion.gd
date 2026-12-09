# EL SELLO ARCANO POR RED (07/12): la pelea la lleva la SALA y yo la veo en ESPEJO, como en el juego. Le pido a la sala (con
# las ordenes de su sonda, tools/sonda_sala.gd) que el Pulso le ponga el Sello a un bicho y que le den un golpe por turno, y
# miro en MI pantalla: el estado y sus runas me llegan (viajan en sus extras), la corona sale sobre el bicho con esas runas,
# y al sexto golpe ESTALLA (la sala quita el estado y mi corona se va con su estallido).
#   <godot> --headless --path . res://tools/prueba_sello_red.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const ORDEN := "user://sonda_orden.txt"
const RATA := "res://scenes/actors/enemy/rata.tres"
var _n_orden := 0


func _ready() -> void:
	prefijo = ""
	slot = 96
	puerto = 24628
	if FileAccess.file_exists(ORDEN):
		DirAccess.remove_absolute(_ruta(ORDEN))
	if not preparar_mundo(GRUPO_A, CASA_A, GRUPO_B, CASA_B) or not await abrir_sala_y_entrar():
		await _acabar()
		return
	await _guion()
	await _acabar()


func _ordenar(orden: String, nombre := "") -> String:
	_n_orden += 1
	var f := FileAccess.open(ORDEN, FileAccess.WRITE)
	f.store_string("%d %s %s" % [_n_orden, orden, nombre])
	f.close()
	var clave := "orden_%d" % _n_orden
	await hasta_sala(clave, func(v): return v != "", 10.0)
	return dato_sala(clave)


func _hasta(cond: Callable, plazo: float) -> float:
	var t := 0.0
	while not cond.call() and t < plazo:
		await _esperar(0.1)
		t += 0.1
	return t


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	var t0 := await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	if not _ok_y(Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, "estoy en la arena (%.1f s)" % t0):
		return
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(0, 140), {})
	Net.pisos.pedir_spawn_arena(RATA, yo.global_position + Vector2(30, 140), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 2, 15.0)
	await pelear_con(await esperar_corro(2))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	_ok(Net.peleas.espejando() and Net.peleas.ejecutor_de(Net.peleas._pelea_sigo) == 1, "la lleva la SALA y yo la veo en espejo")
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida (que no acabe sola)")
	var r := await _ordenar("sello_poner")
	if not _ok_y(r.begins_with("ok:"), "la sala: el Pulso le pone el Sello a un bicho (%s)" % r):
		return
	var nombre: String = r.substr(3)
	var sv = p.turno_mapa.pixel_bichos.sello_visual
	var sellado: Array = [null]   # (las dos ratas se llaman igual: el que lleva el Sello, y se recuerda)
	var bicho := func() -> Combatant:
		if sellado[0] == null:
			for e in p._enemies:
				if (e as Combatant).nombre == nombre and (e as Combatant).has_status(StatusEffects.Id.SELLO_ARCANO):
					sellado[0] = e
		return sellado[0]
	var runas_mias := func() -> int:
		var b: Combatant = bicho.call()
		var st = b.get_status(StatusEffects.Id.SELLO_ARCANO) if b != null else null
		return roundi(st.magnitude) if st != null else -1   # (al espejo las runas le llegan en la magnitud)
	var corona := func() -> int:
		var b: Combatant = bicho.call()
		var s = sv._coronas.get(b) if b != null else null
		return int(s["runas"]) if s != null and is_instance_valid(s["nodo"]) else -1
	var t := await _hasta(func(): return runas_mias.call() == 0 and corona.call() == 0, 10.0)
	_ok(runas_mias.call() == 0 and corona.call() == 0, "en MI pantalla: el bicho lleva el Sello y su corona, sin runas (%.1f s)" % t)
	for k in 5:
		var rk := await _ordenar("sello_golpe")
		t = await _hasta(func(): return runas_mias.call() == k + 1 and corona.call() == k + 1, 10.0)
		_ok(rk == "runas:%d" % (k + 1) and corona.call() == k + 1,
			"golpe %d: la sala suma una runa y mi corona la enseña (%s; la mia %d; %.1f s)" % [k + 1, rk, corona.call(), t])
	var re := await _ordenar("sello_golpe")
	_ok(re == "estalla", "el sexto golpe: la sala la hace estallar (%s)" % re)
	t = await _hasta(func(): return runas_mias.call() == -1 and corona.call() == -1, 10.0)
	_ok(runas_mias.call() == -1 and corona.call() == -1, "y en mi pantalla se va el Sello con su estallido (%.1f s)" % t)


func _acabar() -> void:
	if FileAccess.file_exists(ORDEN):
		DirAccess.remove_absolute(_ruta(ORDEN))
	for linea in _texto(registro_sala).split("\n"):
		if linea.contains("SCRIPT ERROR") or linea.begins_with("[sello]") or linea.begins_with("[S] dato orden_"):
			print("[sala] ", linea)
	Net.desconectar()
	var t := 0.0
	while OS.is_process_running(_pid_sala) and t < 20.0:
		await _esperar(0.5)
		t += 0.5
	if proceso_vivo(_pid_sala):
		OS.kill(_pid_sala)
	if _nube_id != "":
		await Nube.partida_borrar(_nube_id)
	_borrar_ranura()
	print("[dev] RESULTADO: ", "TODO PASA" if fallos.is_empty() else "FALLAN %d" % fallos.size())
	get_tree().quit(0 if fallos.is_empty() else 1)
