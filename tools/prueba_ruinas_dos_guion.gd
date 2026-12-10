# LAS RUINAS EN LA SALA CON DOS JUGADORES (fase 4, 09/12; scripts/net/net_ruinas.gd). Guion de A (el proceso de la
# prueba); el de B en prueba_ruinas_dos_b_guion.gd. Con RUINAS=1 y RUINAS_PRUEBA=1 (tiempos cortos y la tirada segura), que
# A pone antes de lanzar la sala y a B.
#   1) Los dos en el piso 1: sin dado no se abre ninguna; A pulsa "Abrir ruina" del panel de debug y LOS DOS ven la misma.
#   1b) (fase 6c) Cuando acaba de abrirse tiene SUS BICHOS y la sala del cofre la guarda una CAMADA de 3: un v2 y dos v1
#      (o, si la especie no tiene v2, el v1 y dos base).
#   2) Nadie entra: se cierra SIN AVISO, y sus bichos se van con ella.
#   3) Se abre otra (o la misma); A entra y B se queda fuera: TIEMBLA (los dos lo ven), A MUERE al cerrarse (al pueblo, con
#      su frase) y B sigue en el piso y la ve cerrarse.
#   3b) (fase 6b; 10/12 mecanismos) EL PUZLE: B pide un mecanismo desde fuera y la sala no le deja; A anda contra una
#      puerta de la sala del cofre y los barrotes no le dejan pasar; lee la nota y deja las palanquitas en su
#      combinacion (generada al abrirse), los dos ven hundirse los barrotes y ya pasa.
#   3c) (fase 6d) LOS COFRES: al entrar A hay 1 o 2 (2 jugadores); B pide uno desde fuera y no; A abre uno y se lleva
#      4-6 cristales y el saco sellado; no puede abrir otro; B lo ve abierto.
#   4) (fase 5) A llevaba botin: al caer dentro de las ruinas lo pierde TODO (lo quita la sala), saco incluido.
#   5) (fase 6d) En el pueblo, con un saco del piso 1: lo abre desde la bolsa, la sala se lo quita y le da una pieza T1 (epico o mas).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_ruinas_dos.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const C := preload("res://tools/prueba_ruinas_dos_comun.gd")


func _ready() -> void:
	OS.set_environment("RUINAS", "1")
	OS.set_environment("RUINAS_PRUEBA", "1")
	OS.set_environment("RUINAS_PUZLE", "palancas")   # (10/12) las palanquitas con su combinacion (la sala lo lee)
	preload("res://scripts/world/ruinas_trazado.gd").encendidas = true
	slot = 97
	puerto = 24629
	registro_b = "user://logs/prueba_ruinas_dos_b.log"
	if not await empezar("prueba_ruinas_dos_b"):
		await _fin()
		return
	await _guion()
	await _fin()


func _hasta(cond: Callable, tope: float) -> bool:
	var t := 0.0
	while not cond.call() and t < tope:
		await _esperar(0.25)
		t += 0.25
	return cond.call()


func _guion() -> void:
	Net.pisos.solicitar_entrar(1)
	_ok(await _hasta(func(): return Net._mi_lugar == "piso:1" and C.tapon(get_tree()) != null, 60.0), "bajo al piso 1 (con ruinas)")
	escribir_fase(1)
	_ok(await _dato_de_b("en_piso", 120.0) == 1, "B baja al piso 1")
	# 0) (10/12) EL RESPAWN DEL PANEL: lo hace la sala y no me mueve
	var arbol := get_tree()
	await _hasta(func(): return _bichos_del_piso(arbol).size() > 0, 20.0)
	var antes: Array = _bichos_del_piso(arbol)
	var yo: Node2D = arbol.get_first_node_in_group("player")
	var donde: Vector2 = yo.global_position
	Net.dev_piso.pedir()   # el boton "Respawn" del panel de debug
	_ok(await _hasta(func():
		var ahora: Array = _bichos_del_piso(arbol)
		return ahora.size() > 0 and ahora.filter(func(n): return antes.has(n)).is_empty(), 15.0),
		"respawn del panel: la sala vuelve a poblar el piso (antes %d bichos)" % antes.size())
	_ok(yo.global_position.distance_to(donde) < 8.0, "y a mi no me mueve")
	# 1) se abre una
	await _esperar(3.0)
	_ok(C.abierta(arbol) < 0, "sin dado no se abre ninguna")
	Net.ruinas.get_node("Dev").pedir()   # el boton "Abrir ruina" del panel de debug
	_ok(await _hasta(func(): return C.abierta(arbol) >= 0, 10.0), "el panel de debug abre una ruina")

	var i: int = C.abierta(arbol)
	_ok(await _dato_de_b("abierta", 40.0) == i, "B ve abrirse la misma (%d)" % i)
	_ok(await _hasta(func(): return C.bichos(arbol, i)[0] >= 3, 20.0), "la ruina tiene sus bichos (%d)" % C.bichos(arbol, i)[0])
	# (los bichos le llegan a A de la sala uno a uno: se espera a la camada entera, no se mira en cuanto hay 3 cualesquiera)
	var caja: Array = [C.bichos(arbol, i)]   # (en una caja: la lambda captura por valor)
	await _hasta(func():
		caja[0] = C.bichos(arbol, i)
		return caja[0][2] == 3 and caja[0][1] in [1, 3], 10.0)
	var b: Array = caja[0]
	_ok(b[2] == 3 and b[1] in [1, 3], "la sala del cofre la guarda una camada de 3 (%d, %d mutantes)" % [b[2], b[1]])
	# 2) sin nadie, se cierra sin aviso
	var avisada := [false]
	_ok(await _hasta(func():
		avisada[0] = avisada[0] or C.avisando(arbol, i)
		return C.tapon(arbol).estado(i) == C.CERRADA, 40.0), "nadie entra: se cierra")
	_ok(not avisada[0], "y sin aviso")
	_ok(await _hasta(func(): return C.bichos(arbol, i)[0] == 0, 10.0), "y sus bichos se van con ella (quedan %d)" % C.bichos(arbol, i)[0])
	# 3) otra; A entra
	_ok(await _hasta(func(): return C.abierta(arbol) >= 0 and C.tapon(arbol).estado(C.abierta(arbol)) == C.ABIERTA, 40.0),
		"se abre otra")
	var j: int = C.abierta(arbol)
	escribir_fase(2, [j])
	_ok(C.barrotes(arbol) != null and C.barrotes(arbol).lleva_puzle(j), "la ruina %d lleva su puzle" % j)
	_ok(await _dato_de_b("lejos", 30.0) == 1, "B pide un mecanismo desde fuera")
	await _esperar(2.0)
	_ok(not C.abiertos(arbol, j), "y la sala no le deja: los barrotes siguen echados")
	# (6b) los barrotes FRENAN: A anda contra una puerta de la sala del cofre y no entra
	var gen = arbol.get_first_node_in_group("dungeon_floor").gen
	var sala_cofre: Rect2i = gen.ruinas[j]["salas"][int(gen.ruinas[j]["cofre"])]
	var puerta: Array = C.puerta(gen, gen.ruinas[j])
	_ok(not puerta.is_empty(), "la sala del cofre tiene una puerta con suelo delante")
	var jug := arbol.get_first_node_in_group("player") as Node2D
	if not puerta.is_empty():
		Net.mover.salto_de_prueba = true
		jug.recolocar(puerta[0])
		await _esperar(0.8)
		_ok(not await C.andar_hacia(self, jug, puerta[1], sala_cofre, 1.5), "con los barrotes echados no se entra en la sala del cofre")
	await _resolver_puzle(arbol, j)
	_ok(await _hasta(func(): return C.abiertos(arbol, j), 10.0), "puzle resuelto: se hunden los barrotes")
	_ok(await _dato_de_b("barrotes", 20.0) == 1, "B tambien los ve hundirse")
	if not puerta.is_empty():   # y hundidos, si
		Net.mover.salto_de_prueba = true
		jug.recolocar(puerta[0])
		await _esperar(0.8)
		_ok(await C.andar_hacia(self, jug, puerta[1], sala_cofre, 1.5), "con los barrotes hundidos se entra")
	# 3c) los cofres
	_ok(await _hasta(func(): return C.cofres_vistos(arbol, j)[0] >= 1, 10.0), "hay cofres (%d)" % C.cofres_vistos(arbol, j)[0])
	var n_cofres: int = C.cofres_vistos(arbol, j)[0]
	_ok(n_cofres <= 2, "con 2 jugadores, 1 o 2 cofres")
	_ok(await _dato_de_b("cofre_lejos", 20.0) == 1, "B pide un cofre desde fuera")
	await _esperar(1.0)
	_ok(C.cofres_vistos(arbol, j)[1] == 0, "y la sala no le deja")
	var cofre: Vector2 = (C.cofres(arbol).cofre_de(j, 0) as Node2D).global_position
	Net.mover.salto_de_prueba = true
	(arbol.get_first_node_in_group("player") as Node).recolocar(cofre + Vector2(0, -32))   # la fila de encima del cofre siempre es suelo (ruinas_cofres.sitios)
	await _esperar(1.5)
	Net.ruinas.abrir_cofre(j, 0)
	_ok(await _hasta(func(): return C.cofres_vistos(arbol, j)[1] == 1, 8.0), "abro el cofre")
	_ok(await _hasta(func(): return Game.cristales.total() >= 4 and Game.bolsa.total() == 1, 8.0),
		"me llevo 4-6 cristales y el saco (%d cristales, %d en la bolsa)" % [Game.cristales.total(), Game.bolsa.total()])
	var del_cofre: int = Game.cristales.total()
	_ok(Game.cristales.total() <= 6, "no mas de 6 cristales")
	if n_cofres == 2:
		Net.ruinas.abrir_cofre(j, 1)
		await _esperar(1.5)
		_ok(C.cofres_vistos(arbol, j)[1] == 1, "no puedo abrir otro: el segundo es para B")
	_ok(await _dato_de_b("cofre_abierto", 20.0) == 1, "B lo ve abierto")
	var aqui: Vector2 = C.dentro(arbol, j)
	_ok(aqui != Vector2.INF, "hay suelo dentro de la ruina %d" % j)
	for k in 5:   # botin (con trampas, como el panel: la sala lo suma)
		Game.al_suelo.embolsar(MaterialItem.crear(load("res://resources/materials/acero.tres"), MaterialItem.Calidad.NORMAL))
		var cri := Cristal.new()
		cri.categoria = 1
		Game.al_suelo.embolsar(cri)
	Net.cartera.declarar()
	await _esperar(1.0)
	_ok(Game.cristales.total() == 5 + del_cofre and Game.bolsa.total() == 6, "llevo %d cristales y 5 materiales y el saco" % (5 + del_cofre))
	Net.mover.salto_de_prueba = true
	(arbol.get_first_node_in_group("player") as Node).recolocar(aqui)
	_ok(await _hasta(func(): return C.avisando(arbol, j) or Net._mi_lugar != "piso:1", 40.0), "dentro: tiembla antes de cerrarse")
	_ok(await _hasta(func(): return Net._mi_lugar == "pueblo", 40.0), "me quedo dentro: muero y voy al pueblo")
	_ok(Net.ruinas.aplastado, "la sala me dice que me han aplastado las ruinas")
	_ok(await _hasta(func(): return Game.cristales.total() + Game.bolsa.total() == 0, 15.0),
		"caigo dentro de las ruinas: lo pierdo TODO (quedan %d cristales y %d materiales)" % [Game.cristales.total(), Game.bolsa.total()])
	_ok(await _dato_de_b("aviso", 30.0) == 1, "B tambien nota el temblor")
	_ok(await _dato_de_b("cerrada", 40.0) == 1, "B ve cerrarse la ruina")
	_ok(await _dato_de_b("vivo", 10.0) == 1, "y B, que estaba fuera, sigue en el piso")
	# (10/12) EL BROTE DEL PANEL lo pide B al final (los bichos del brote se le echan encima: a mitad de prueba me metian
	# en una pelea y ya no podia tirar de las palancas)
	_ok(await _dato_de_b("brote", 30.0) == 1, "brote del panel: la sala suelta bichos de la pared junto a B")
	# 5) abrir un saco en el pueblo
	Game.al_suelo.embolsar(MaterialItem.crear(load("res://resources/materials/botin_ruinas_p1.tres")))
	Net.cartera.declarar()
	await _esperar(1.0)
	var piezas: int = Game.objetos.item_meta.size()
	_ok(Net.ruinas.botin.se_puede(), "en el pueblo se puede abrir")
	Net.ruinas.botin.abrir(1)
	_ok(await _hasta(func(): return not Net.ruinas.botin.ultimo.is_empty(), 10.0), "la sala me contesta con la pieza")
	var u: Array = Net.ruinas.botin.ultimo
	_ok(u.size() == 3 and int(u[1]) == 1 and int(u[2]) >= Upgrades.Rareza.EPICO, "una pieza T1, epica o mas (%s)" % str(u))
	_ok(await _hasta(func(): return Game.objetos.item_meta.size() == piezas + 1, 10.0), "y la tengo en mi equipo")
	_ok(await _hasta(func(): return Game.bolsa.total() == 0, 10.0), "el saco se gasta")
	escribir_fase(9)


# Los nombres de los bichos del piso que veo (vivos y fuera de las ruinas).
func _bichos_del_piso(arbol: SceneTree) -> Array:
	var out: Array = []
	for e in arbol.get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not e.has_meta("ruina"):
			out.append(String(e.name))
	return out


# (10/12) EL PUZLE DE LAS PALANCAS (generado por la sala al abrirse): A lee la NOTA (como un jugador: "la primera duerme, la
# segunda vela...") y deja cada palanquita como dice; una de mas se sube otra vez. Asi se prueba tambien que la nota es justa.
func _resolver_puzle(arbol: SceneTree, j: int) -> void:
	var mecs: Node = C.barrotes(arbol).mecs
	_ok(await _hasta(func(): return mecs.lleva(j), 10.0), "la sala manda el puzle de esta apertura")
	var pal: Array = []
	for id in mecs.ids(j):
		if int(id) >= 20:
			pal.append(int(id))
	pal.sort()
	_ok(pal.size() >= 3, "salen %d palanquitas seguidas" % pal.size())
	var nota = mecs.nota(j)
	var texto: String = String(nota.texto) if nota != null else ""
	_ok(not texto.is_empty(), "y la nota trae su acertijo: %s" % texto)
	var ordinales: Array = ["la primera", "la segunda", "la tercera", "la cuarta"]
	if pal.size() >= 2:   # primero una que tiene que velar, bajada y subida otra vez (suben y bajan libres)
		for k in pal.size():
			if texto.contains(ordinales[k] + " vela"):
				await _tirar_mec(arbol, mecs, j, pal[k])
				_ok(mecs.nodo(j, pal[k]).abajo, "la palanquita %d baja" % k)
				await _tirar_mec(arbol, mecs, j, pal[k])
				_ok(not mecs.nodo(j, pal[k]).abajo, "y vuelve a subir")
				break
	for k in pal.size():
		if texto.contains(ordinales[k] + " duerme"):
			await _tirar_mec(arbol, mecs, j, pal[k])
	print("[A] puzle de palancas: %s" % texto)


func _tirar_mec(arbol: SceneTree, mecs: Node, j: int, id: int) -> void:
	Net.mover.salto_de_prueba = true
	(arbol.get_first_node_in_group("player") as Node).recolocar(mecs.nodo(j, id).global_position)
	await _esperar(1.0)
	Net.ruinas.puzle.tirar(j, id)
	await _esperar(1.0)
