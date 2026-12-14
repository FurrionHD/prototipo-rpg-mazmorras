# LOS MUROS DE LA PELEA (14/12, el Señor del laberinto; memoria minotauro-mutante). Con una pelea de verdad:
#   1) un muro ALTO entre los dos: no se ven, no se llega ni de cerca ni a distancia, un area grande no le pega.
#   2) no se puede estar encima del muro; al lado si.
#   3) por la BOCA (un muro corto que no esta en medio): se ven y el area le pega.
#   4) una LOSA baja: corta el paso pero no la vista.
#   5) la flecha que pasa de largo se queda en el muro.
#   6) caen a los turnos de su dueño; y si su dueño cae, tambien.
# Sin ventana:
#   godot --headless --path . res://tools/prueba_muros.tscn
extends Node

var sala = null

var _mal: int = 0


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


func _ver(ok: bool, que: String) -> void:
	print("  %s: %s" % ["BIEN" if ok else "MAL", que])
	if not ok:
		_mal += 1


func _correr() -> void:
	sala = preload("res://tools/prueba_sala_propia.gd").new()
	add_child(sala)
	if not await sala.arrancar("prueba_muros", Game.reloj_pisos.PISO_ARENA):
		print("MAL: no arranca la sala")
		get_tree().quit(1)
		return
	sala.poner("res://scenes/actors/enemy/slime.tres", Vector2(150, 0), {})
	await _esperar(25)
	var nodo = get_tree().get_nodes_in_group("enemy")[0]
	if not (await sala.pelear([nodo], false) != null):
		print("MAL: no se abre la pelea")
		get_tree().quit(1)
		return
	await _esperar(8)
	var combat: Node = null
	for n in get_tree().root.get_children() + sala.capas():
		if n is CanvasLayer:
			for h in n.get_children():
				if h.get("turno_mapa") != null:
					combat = h
	var tm = combat.turno_mapa
	var mu = tm.muros
	var e: Combatant = combat._enemies[0]
	var al: Combatant = combat._aliados[0]
	var pa: Vector2 = tm.pies_de(al)
	var pe: Vector2 = tm.pies_de(e)
	print("tu: %s  slime: %s" % [pa, pe])
	var medio: Vector2 = (pa + pe) * 0.5
	var normal: Vector2 = (pe - pa).normalized().orthogonal()
	al.alcance = (pe - pa).length() + 200.0   # que llegue de sobra: solo manda el muro
	var area := AbilityData.new()
	var circulo = CombatFormas.circulo(pe, 60.0)

	print("0) sin muros")
	_ver(mu.ve(al, e) and tm.llega(al, e), "se ven y llega")
	_ver(tm.formas_golpe._reparto_en(area, al, circulo).size() == 1, "el area le pega")

	print("1) un muro ALTO en medio")
	var id: int = mu.poner(medio - normal * 120.0, medio + normal * 120.0, 12.0, true, 3, e)
	_ver(not mu.ve(al, e), "no se ven")
	_ver(not tm.llega(al, e), "no llega de cerca")
	al.a_distancia = true
	_ver(not tm.llega(al, e) and not tm.disparos.linea_de_tiro_libre(al, e), "ni a distancia")
	al.a_distancia = false
	_ver(tm.formas_golpe._reparto_en(area, al, circulo).is_empty(), "el area no le pega")

	print("2) andar")
	var cu: Node2D = tm.cuerpo_de(al)
	var junto_al_muro: Vector2 = cu.global_position + (medio - pa) * 0.9   # su huella pisaria el muro
	_ver(not tm._puede_estar(junto_al_muro, cu), "no se puede meter en el muro")
	_ver(tm._sobre_suelo(cu.global_position, cu), "donde esta, si")

	print("5) la flecha que pasa de largo se queda en el muro")
	var dir: Vector2 = (pe - pa).normalized()
	var hasta: float = mu.largo_hasta(pa, dir, 400.0)
	_ver(hasta <= pa.distance_to(medio) + 7.0, "se queda en el muro (%.0f, muro a %.0f)" % [hasta, pa.distance_to(medio)])

	print("9) LO APUNTADO, CORTADO POR EL MURO: el circulo se mueve libre y sale cortado; la linea se corta")
	var f_det = CombatFormas.circulo(pe, 40.0)
	mu.recortar_forma(f_det, pa)
	_ver(f_det.centro == pe and f_det.origen == pa, "el circulo se queda donde apuntas y sabe de donde sale")
	_ver(mu.visibles(f_det) is Array and (mu.visibles(f_det) as Array).is_empty(), "todo detras del muro: tapado entero")
	_ver(tm.formas_golpe._reparto_en(area, al, f_det).is_empty(), "y no le pega al de detras")
	var f_c = CombatFormas.circulo(medio, 40.0)   # a caballo del muro
	mu.recortar_forma(f_c, pa)
	var trozos: Array = mu.visibles(f_c)
	var area_vis: float = 0.0
	for t in trozos:
		var pts: PackedVector2Array = t
		for k in pts.size():
			area_vis += pts[k].cross(pts[(k + 1) % pts.size()]) * 0.5
	area_vis = absf(area_vis)
	_ver(area_vis > PI * 1600.0 * 0.3 and area_vis < PI * 1600.0 * 0.7, "a caballo: se pinta la MITAD de tu lado (%.0f de %.0f px2)" % [area_vis, PI * 1600.0])
	var f_lejos = CombatFormas.circulo(pa + (pa - pe), 20.0)
	mu.recortar_forma(f_lejos, pa)
	_ver(mu.visibles(f_lejos) == null, "uno que no toca el muro se pinta entero")
	var f_l = CombatFormas.linea(pa, (pe - pa).normalized(), 300.0, 10.0)
	mu.recortar_forma(f_l, pa)
	_ver(f_l.largo < pa.distance_to(pe) - 10.0 and f_l.largo >= pa.distance_to(medio) - 6.0, "la linea llega al muro y se corta ahi (%.0f, muro a %.0f)" % [f_l.largo, pa.distance_to(medio)])

	print("6) caen a los 3 turnos de su dueño")
	tm.charcos.charcos_turno_enemigo(e)
	tm.charcos.charcos_turno_enemigo(e)
	_ver(mu.lista.has(id), "a los 2 sigue")
	tm.charcos.charcos_turno_enemigo(e)
	_ver(not mu.lista.has(id), "a los 3 se cae")

	print("3) por la BOCA: un muro que no esta en medio")
	var id2: int = mu.poner(medio + normal * 30.0, medio + normal * 150.0, 12.0, true, 0, e)
	_ver(mu.ve(al, e), "se ven")
	_ver(tm.formas_golpe._reparto_en(area, al, circulo).size() == 1, "el area le pega")
	mu.quitar(id2)

	print("4) una LOSA baja en medio")
	mu.poner(medio - normal * 120.0, medio + normal * 120.0, 12.0, false, 0, e)
	_ver(mu.ve(al, e) and tm.llega(al, e), "se ven y llega por encima")
	_ver(not tm._puede_estar(junto_al_muro, cu), "pero no se cruza andando")

	print("7) si su dueño cae, se van sus muros")
	e.current_hp = 0.0
	combat.muertes._morir_enemigo(e)
	_ver(not mu.hay(), "sin muros (%d)" % mu.lista.size())

	print("8) por la red: el JUGADOR los recibe en el paquete de las huellas y le tapan igual")
	mu.poner(Vector2(0, 0), Vector2(10, 0), 12.0, true, 0, null)
	mu.poner(Vector2(5, 5), Vector2(40, 5), 9.0, false, 0, null, al)   # uno con entidad (vale cualquiera para el codigo)
	var paq: PackedFloat32Array = tm.huellas_red.estado_huellas()
	_ver(int(paq[0]) == 2 * mu.FLOATS_MURO, "delante van los 2 muros (%d floats)" % int(paq[0]))
	combat._espejo = true   # como si fuera la pantalla del jugador
	mu.lista.clear()
	tm.huellas_red.aplicar_huellas(paq)
	var recibidos: Array = mu.lista.values()
	_ver(recibidos.size() == 2, "le llegan los 2")
	_ver(recibidos.any(func(m): return m["alto"] and is_equal_approx(m["b"].x, 10.0)), "el alto, en su sitio")
	_ver(recibidos.any(func(m): return not m["alto"] and m["entidad"] == al), "la losa, con su entidad")
	combat._espejo = false
	print("10) SE VEN: tramos en pixel que entran en el orden por altura; tambien en el jugador; al irse, rotos")
	var mv = tm.muros_vista
	mv.olvidar()
	mu.lista.clear()
	combat._espejo = false
	mu.poner(pa + Vector2(0, -60), pa + Vector2(100, -60), 12.0, true, 0, null)   # 100 px: 4 tramos de 32
	mu.poner(pa + Vector2(0, 60), pa + Vector2(28, 60), 9.0, false, 0, null)    # una losa de 28: 2 losas de 14
	var paq2: PackedFloat32Array = tm.huellas_red.estado_huellas()
	mv.tick(0.5)
	var n_piezas: int = 0
	for k in mv._vivos:
		n_piezas += (mv._vivos[k]["piezas"] as Array).size()
	_ver(mv._vivos.size() == 2 and n_piezas == 6, "en la sala: 2 muros, 6 piezas (%d, %d)" % [mv._vivos.size(), n_piezas])
	var pz = (mv._vivos.values()[0]["piezas"] as Array)[0]
	_ver(pz["nodo"] is PiezaPueblo and (pz["nodo"] as Node).is_in_group(PiezaPueblo.GRUPO), "cada pieza entra en el orden por altura")
	mv.olvidar()
	combat._espejo = true
	mu.lista.clear()
	mu._ultimo_red = PackedFloat32Array()
	tm.huellas_red.aplicar_huellas(paq2)
	mv.tick(0.5)
	_ver(mv._vivos.size() == 2, "en el JUGADOR, los mismos 2 muros dibujados (%d)" % mv._vivos.size())
	tm.huellas_red.aplicar_huellas(PackedFloat32Array([0.0]))   # la sala ya no tiene muros
	mv.tick(0.1)
	_ver(mv._vivos.is_empty() and mv._cayendo.size() == 2, "al irse, se rompen y caen")
	mv.tick(1.0)
	_ver(mv._cayendo.is_empty(), "y desaparecen")
	combat._espejo = false
	print("11) LA ENCERRONA CON UN TROZO ROTO (el dibujo del jefe): desde fuera, por el lado del muro entero, no le cuela")
	mu.lista.clear()
	mv.olvidar()
	var e3: Combatant = null
	for x in combat._enemies:
		e3 = x
	e3.current_hp = e3.max_hp   # el slime vuelve a la vida: hace de Minotauro dentro
	combat._gauge[e3] = 0.0   # (al morir en el 7 salio de la barra de accion: se le devuelve)
	var cen: Vector2 = tm.pies_de(e3)
	var R: float = 115.0
	var hueco: int = 5   # el trozo ROTO: el de detras a la derecha (visto desde abajo a la derecha, queda al fondo)
	for k in 8:
		if k == hueco:
			continue
		var a0: float = TAU * k / 8.0
		var a1: float = TAU * (k + 1) / 8.0
		mu.poner(cen + Vector2.from_angle(a0) * R, cen + Vector2.from_angle(a1) * R, 12.0, true, 0, null)
	var ang_hueco: float = TAU * (hueco + 0.5) / 8.0
	var lanzador: Combatant = al
	var cu2: Node2D = tm.cuerpo_de(al)
	# DESDE ABAJO A LA DERECHA, LEJOS, con el muro de delante en medio (el hueco queda al otro lado)
	cu2.global_position += (cen + Vector2.from_angle(ang_hueco + PI) * 220.0) - tm.pies_de(al)
	var f_t = CombatFormas.circulo(cen, 30.0)
	mu.recortar_forma(f_t, tm.pies_de(lanzador))
	_ver(not mu.ve(lanzador, e3), "no le ve (el muro de delante corta)")
	_ver(tm.formas_golpe._reparto_en(area, lanzador, f_t).is_empty(), "el circulo encima de el NO le pega")
	var vis_t = mu.visibles(f_t)
	_ver(vis_t is Array and (vis_t as Array).is_empty(), "y se pinta tapado entero")
	# EN LINEA CON EL HUECO, desde fuera: ahi si
	cu2.global_position += (cen + Vector2.from_angle(ang_hueco) * 220.0) - tm.pies_de(al)
	var f_h = CombatFormas.circulo(cen, 30.0)
	mu.recortar_forma(f_h, tm.pies_de(lanzador))
	_ver(mu.ve(lanzador, e3), "en linea con el hueco, si le ve")
	_ver(tm.formas_golpe._reparto_en(area, lanzador, f_h).size() == 1, "y le pega")
	print("FIN: %s (%d MAL)" % ["TODO BIEN" if _mal == 0 else "HAY FALLOS", _mal])
	get_tree().quit(1 if _mal > 0 else 0)
