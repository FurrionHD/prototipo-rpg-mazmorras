# LAS RUINAS EN LA SALA CON DOS JUGADORES (fase 4, 09/12; scripts/net/net_ruinas.gd). Guion de A (el proceso de la
# prueba); el de B en prueba_ruinas_dos_b_guion.gd. Con RUINAS=1 y RUINAS_PRUEBA=1 (tiempos cortos y la tirada segura), que
# A pone antes de lanzar la sala y a B.
#   1) Los dos en el piso 1: la sala abre una ruina y LOS DOS ven la misma.
#   1b) (fase 6c) Cuando acaba de abrirse tiene SUS BICHOS y la sala del cofre la guarda una CAMADA de 3: un v2 y dos v1
#      (o, si la especie no tiene v2, el v1 y dos base).
#   2) Nadie entra: se cierra SIN AVISO, y sus bichos se van con ella.
#   3) Se abre otra (o la misma); A entra y B se queda fuera: TIEMBLA (los dos lo ven), A MUERE al cerrarse (al pueblo, con
#      su frase) y B sigue en el piso y la ve cerrarse.
#   3b) (fase 6b) EL PUZLE: B pide la palanca desde fuera y la sala no le deja; A va hasta ella, tira, y los dos ven
#      hundirse los barrotes de la sala del cofre.
#   4) (fase 5) A llevaba botin: al caer dentro de las ruinas lo pierde TODO (lo quita la sala).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_ruinas_dos.tscn -- nube_local
extends "res://tools/prueba_town_sala_comun.gd"

const C := preload("res://tools/prueba_ruinas_dos_comun.gd")


func _ready() -> void:
	OS.set_environment("RUINAS", "1")
	OS.set_environment("RUINAS_PRUEBA", "1")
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
	# 1) se abre una
	var arbol := get_tree()
	_ok(await _hasta(func(): return C.abierta(arbol) >= 0, 40.0), "la sala abre una ruina")
	var i: int = C.abierta(arbol)
	_ok(await _dato_de_b("abierta", 40.0) == i, "B ve abrirse la misma (%d)" % i)
	_ok(await _hasta(func(): return C.bichos(arbol, i)[0] >= 3, 20.0), "la ruina tiene sus bichos (%d)" % C.bichos(arbol, i)[0])
	var b: Array = C.bichos(arbol, i)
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
	_ok(await _dato_de_b("lejos", 30.0) == 1, "B pide la palanca desde fuera")
	await _esperar(2.0)
	_ok(not C.abiertos(arbol, j), "y la sala no le deja: los barrotes siguen echados")
	var pal: Vector2 = (C.barrotes(arbol).palanca_de(j) as Node2D).global_position
	Net.mover.salto_de_prueba = true
	(arbol.get_first_node_in_group("player") as Node).recolocar(pal + Vector2(0, 26))
	await _esperar(1.5)
	Net.ruinas.tirar_palanca(j)
	_ok(await _hasta(func(): return C.abiertos(arbol, j), 10.0), "tiro de la palanca: se hunden los barrotes")
	_ok(await _dato_de_b("barrotes", 20.0) == 1, "B tambien los ve hundirse")
	var aqui: Vector2 = C.dentro(arbol, j)
	_ok(aqui != Vector2.INF, "hay suelo dentro de la ruina %d" % j)
	for k in 5:   # botin (con trampas, como el panel: la sala lo suma)
		Game.al_suelo.embolsar(MaterialItem.crear(load("res://resources/materials/acero.tres"), MaterialItem.Calidad.NORMAL))
		var cri := Cristal.new()
		cri.categoria = 1
		Game.al_suelo.embolsar(cri)
	Net.cartera.declarar()
	await _esperar(1.0)
	_ok(Game.cristales.total() == 5 and Game.bolsa.total() == 5, "llevo 5 cristales y 5 materiales")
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
	escribir_fase(9)
