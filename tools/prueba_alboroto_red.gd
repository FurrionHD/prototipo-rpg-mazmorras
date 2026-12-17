# ============================================================
#  prueba_alboroto_red.gd  --  EL ALBOROTO Y SU BARRA, con su sala (17/12): el ruido llega a la barra del jugador, al llenarse
#  sale la emboscada y empieza el respiro, y durante el respiro no sube. Con ventana saca fotos (VER_FOTOS=<carpeta>).
# ============================================================
extends Node

var j = null


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	process_mode = Node.PROCESS_MODE_ALWAYS
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	j.con_sonda = true
	if not await j.arrancar("prueba_alboroto_red", 79, 1):
		print("FALLA no entro al piso")
		get_tree().quit(1)
		return
	var mal: int = 0
	await j._esperar(2.0)
	Cargando.ocultar()
	mal += _ve("hay medidor en el piso (%.2f)" % Net.alboroto.lleno, Net.alboroto.lleno >= 0.0)
	_foto("1_al_entrar")
	var antes: float = Net.alboroto.lleno
	Net.pisos.aportar_alboroto(45.0)
	await j._esperar(1.6)
	mal += _ve("el ruido se ve en la barra (%.2f -> %.2f)" % [antes, Net.alboroto.lleno], Net.alboroto.lleno >= antes + 0.1)
	_foto("2_con_ruido")
	mal += await _entre_pisos()
	mal += await _por_el_pueblo()   # (antes de la emboscada: en mitad de una pelea no se viaja)
	var t := 0.0
	while Net.alboroto.respiro == 0 and t < 60.0:   # (la sala solo deja subir 12 por segundo)
		Net.pisos.aportar_alboroto(12.0)
		await j._esperar(1.0)
		t += 1.0
	mal += _ve("se llena, sale la emboscada y empieza el respiro (%d s)" % Net.alboroto.respiro, Net.alboroto.respiro > 150)
	_foto("3_respiro")
	Net.pisos.aportar_alboroto(40.0)
	await j._esperar(1.6)
	mal += _ve("en el respiro no sube (%.2f)" % Net.alboroto.lleno, Net.alboroto.lleno == 0.0)
	mal += await _en_pelea()
	print("RESULTADO: %s" % ("TODO BIEN" if mal == 0 else "%d MAL" % mal))
	await j.cerrar() if j.has_method("cerrar") else null
	get_tree().quit(0 if mal == 0 else 1)


# (17/12, playtest) EL ALBOROTO NO SE REINICIA POR PISO.
func _entre_pisos() -> int:
	var antes: float = Net.alboroto.lleno
	Net.mover.salto_de_prueba = true   # (a mano, como el panel: si no, solo por la escalera)
	Net.pisos.solicitar_piso(2, false)
	var bien: bool = await j._hasta(func(): return Net._mi_lugar == "piso:2" and get_tree().get_first_node_in_group("dungeon_floor") != null \
		and not Cargando.visible_ahora(), 40.0)
	await Cargando.hasta_montado()
	await j._esperar(2.0)
	return _ve("bajo al 2 y el alboroto viene conmigo (%.2f -> %.2f)" % [antes, Net.alboroto.lleno],
		bien and Net.alboroto.lleno > 0.05 and antes - Net.alboroto.lleno < 0.12)


# Peleando se sigue viendo: la barra de la pelea, fuera de la linea de turnos.
func _en_pelea() -> int:
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var cerca: Node2D = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if cerca == null or yo.global_position.distance_to(e.global_position) < yo.global_position.distance_to(cerca.global_position):
			cerca = e
	var pant = j.pantalla()
	if pant == null and cerca != null:
		pant = await j.pelear(cerca)
	if pant == null:
		return _ve("se abre una pelea", false)
	await j._esperar(1.5)
	var barra: Control = null
	for h in pant.get_children():
		if h.get_script() != null and String(h.get_script().resource_path).ends_with("barra_alboroto.gd"):
			barra = h
	_foto("4_en_pelea")
	return _ve("en la pelea tambien esta la barra (%s)" % (barra.get_global_rect() if barra != null else "no"),
		barra != null and barra.is_visible_in_tree() and barra.get_global_rect().position.x > pant.montaje.ANCHO_TIMELINE)


# Al pueblo: empieza de cero. Y elegir piso cierra su pantalla en el acto (tapaba la bajada).
func _por_el_pueblo() -> int:
	var mal: int = 0
	Net.pisos.viajar_al_pueblo()
	mal += _ve("llego al pueblo", await j._hasta(func(): return Net._mi_lugar == "pueblo" and get_tree().get_first_node_in_group("floor_menu") != null, 40.0))
	await j._esperar(1.5)
	var menu = get_tree().get_first_node_in_group("floor_menu")
	menu.abrir()
	var abierto: bool = menu._root != null and menu._root.visible
	menu._bajar(1)
	mal += _ve("elegir piso cierra su pantalla", abierto and not menu._root.visible)
	var bien: bool = await j._hasta(func(): return Net._mi_lugar == "piso:1" and Net.alboroto.lleno >= 0.0, 40.0)
	await Cargando.hasta_montado()
	await j._esperar(1.2)
	mal += _ve("y tras el pueblo, de cero y sin respiro (%.2f, %d s)" % [Net.alboroto.lleno, Net.alboroto.respiro],
		bien and Net.alboroto.lleno < 0.03 and Net.alboroto.respiro == 0)
	return mal


func _ve(que: String, bien: bool) -> int:
	print("%s %s" % ["ok " if bien else "MAL", que])
	return 0 if bien else 1


func _foto(nombre: String) -> void:
	var d: String = OS.get_environment("VER_FOTOS")
	if d != "" and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(d + "/alb_%s.png" % nombre)
