extends "res://tools/unitarias/caso.gd"
# LOS BICHOS DE LAS RUINAS AL CERRARSE (scripts/world/piso/ruinas_bichos.gd, 09/12): fuera todos los de la ruina, menos los
# que estan en una pelea (la pelea guarda sus nodos); a esos los quita barrer() en cuanto la pelea los suelta, vivos o
# cadaver. Los de la ruina que sigue abierta no se tocan.

const _Bichos := preload("res://scripts/world/piso/ruinas_bichos.gd")


func _bicho(padre: Node, ruina: int, grupo: String = "enemy") -> Node2D:
	var e := Node2D.new()
	e.set_meta(_Bichos.META, ruina)
	e.add_to_group(grupo)
	padre.add_child(e)
	return e


func test_al_cerrar_se_quedan_los_de_la_pelea() -> void:
	var suelo := Node2D.new()
	Game.add_child(suelo)   # (de Game y no de la raiz: las unitarias corren mientras la raiz monta a sus hijos)
	var libre := _bicho(suelo, 0)
	var peleando := _bicho(suelo, 0)
	var cadaver := _bicho(suelo, 0, "corpse")
	var de_otra := _bicho(suelo, 1)
	var en_pelea := [peleando]
	var quita: Callable = func(e): return en_pelea.has(e)
	igual(_Bichos.quitar(suelo, 0, quita), 2, "se van el libre y el cadaver")
	cierto(libre.is_queued_for_deletion() and cadaver.is_queued_for_deletion(), "fuera los dos")
	cierto(not peleando.is_queued_for_deletion(), "el de la pelea se queda (la pelea guarda su nodo)")
	cierto(not de_otra.is_queued_for_deletion(), "los de otra ruina, ni tocarlos")
	igual(_Bichos.barrer(suelo, 1, quita), 0, "mientras pelea, barrer no lo quita")
	en_pelea.clear()
	igual(_Bichos.barrer(suelo, 1, quita), 1, "acabada la pelea, barrer lo quita")
	cierto(peleando.is_queued_for_deletion(), "fuera")
	cierto(not de_otra.is_queued_for_deletion(), "los de la ruina abierta (la 1) se quedan")
	igual(_Bichos.barrer(suelo, -1, quita), 1, "si se cierra tambien la 1, fuera los suyos")
	suelo.queue_free()
