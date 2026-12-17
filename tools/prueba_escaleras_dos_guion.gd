# VER AL COMPAÑERO METERSE POR UNA ESCALERA Y SALIR POR LA OTRA (17/12, el jefe: "mi hermano tiene que ver desde fuera como
# estan entrando si esta cerca y viceversa"). Guion de A, que mira; B (prueba_escaleras_dos_b_guion.gd) entra y sale.
#   1) B entra por la caracol de la plaza: A ve sus muñecos irse por ella y quedar sin ver antes de que se vaya su cuerpo.
#   2) A baja. B sale del piso 1 y vuelve: A le ve meterse por la pared y luego salir andando de ella hasta su puesto.
#   3) A sube al pueblo y luego B: A le ve salir por la caracol.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_escaleras_dos.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")


func _ready() -> void:
	slot = 84
	puerto = 24621
	registro_b = "user://logs/prueba_escaleras_dos_b.log"
	if not await empezar("prueba_escaleras_dos_b"):
		await _fin()
		return
	await _guion()
	await _fin()


func _hasta(cond: Callable, tope: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < tope * 1000.0:
		await get_tree().process_frame
	return cond.call()


func _nodo(nombre: String) -> Node:
	return get_tree().root.find_child(nombre + "*", true, false)


func _avatar() -> Node2D:
	for id in Net._avatares:
		if is_instance_valid(Net._avatares[id]):
			return Net._avatares[id]
	return null


func _se_mete(donde: String) -> void:
	if not _ok_y(await _hasta(func() -> bool: return _nodo("MeterseAjeno") != null, 60.0), "%s: B se va andando" % donde):
		return
	var n: Node = _nodo("MeterseAjeno")
	var av: Node2D = n._cuerpos[0]
	var cuantos: int = n._cuerpos.size()
	var desde: Vector2 = av._muneco.global_position
	var lejos: float = 0.0
	var pasos: int = 0
	var oscuro: bool = false
	while is_instance_valid(av) and is_instance_valid(av._muneco):
		lejos = maxf(lejos, av._muneco.global_position.distance_to(desde))
		pasos += 1
		oscuro = oscuro or not av._muneco.visible
		await get_tree().process_frame
		if pasos > 4000:
			break
	print("[dev] %s: %d cuerpos, %.0f px, %d fotogramas" % [donde, cuantos, lejos, pasos])
	_ok(lejos > 40.0, "%s: su dibujo anda hasta dentro (%.0f px)" % [donde, lejos])
	_ok(oscuro, "%s: se pierde dentro antes de que se vaya su cuerpo" % donde)
	_ok(await _hasta(func() -> bool: return _nodo("MeterseAjeno") == null, 5.0), "%s: y no queda nada suelto" % donde)


func _sale(donde: String) -> void:
	if not _ok_y(await _hasta(func() -> bool: return _nodo("SalirEscalera") != null and _avatar() != null, 60.0), "%s: B llega andando" % donde):
		return
	var av := _avatar()
	var lejos: float = av._muneco.global_position.distance_to(av.global_position)
	_ok(lejos > 30.0, "%s: sale de la escalera, no de su puesto (a %.0f px)" % [donde, lejos])
	_ok(await _hasta(func() -> bool: return _nodo("SalirEscalera") == null, 8.0), "%s: acaban de salir" % donde)
	_ok(is_instance_valid(av) and av._muneco.visible and av._muneco.position.length() < 20.0 and av._muneco.modulate == Color.WHITE,
		"%s: y se queda en su puesto, a la vista" % donde)


func _guion() -> void:
	var yo := get_tree().get_first_node_in_group("player") as Node2D
	_ok(await _hasta(func() -> bool: return _avatar() != null, 30.0), "veo a B en la plaza")
	print("[dev] B a %.0f px del pozo, yo a %.0f" % [_avatar().global_position.distance_to(_Caracol.centro_px()), yo.global_position.distance_to(_Caracol.centro_px())])
	escribir_fase(1)
	await _se_mete("plaza")
	Net.pisos.solicitar_entrar(1)
	_ok(await _hasta(func() -> bool: return Net._mi_lugar == "piso:1" and get_tree().get_first_node_in_group("dungeon_floor") != null and _avatar() != null, 60.0), "bajo con B")
	await _hasta(func() -> bool: return _nodo("SalirEscalera") == null, 10.0)   # la mia
	await _esperar(2.0)
	escribir_fase(2)   # B sube al pueblo
	await _se_mete("piso")
	escribir_fase(3)   # y vuelve a bajar
	await _sale("piso")
	Net.pisos.viajar_al_pueblo(true)
	_ok(await _hasta(func() -> bool: return Net._mi_lugar == "pueblo" and get_tree().get_first_node_in_group("luz_pueblo") != null, 30.0), "subo al pueblo")
	await _esperar(3.0)
	escribir_fase(4)
	await _sale("plaza")
	escribir_fase(9)
	await _esperar(1.0)
