extends "res://tools/unitarias/caso.gd"
# (17/12, playtest: "el mapa deja mucho papel vacio") El plano se encaja en lo EXPLORADO, no en el piso entero.

const _Plano := preload("res://scripts/ui/mapa_plano.gd")


func test_la_caja_es_la_de_lo_explorado() -> void:
	var snap := {"ancho": 120, "alto": 90, "suelo": [Vector2i(40, 20), Vector2i(60, 20), Vector2i(50, 35)]}
	var a: float = float(_Plano.AIRE)
	igual(_Plano.explorado(snap), Rect2(40 - a, 20 - a, 21 + 2 * a, 16 + 2 * a), "lo explorado y su aire")


func test_sin_nada_explorado_el_piso_entero() -> void:
	igual(_Plano.explorado({"ancho": 120, "alto": 90, "suelo": []}), Rect2(0, 0, 120, 90), "el piso entero")



class PisoFalso extends Node:
	var gen: DungeonGenerator
	func agotados_vivos() -> Dictionary:
		return {}


# LAS RUINAS SECRETAS, NUNCA (17/12, el jefe: "ni descubiertas se tienen que colar"): pisadas todas las zonas, el plano y su
# tamaño son los de la parte normal.
func test_las_ruinas_ni_descubiertas() -> void:
	var g := DungeonGenerator.new()
	g.generar(120, 90, 777, 14, Vector2i(8, 6), Vector2i(14, 10), 3)
	var p := PisoFalso.new()
	p.gen = g
	arbol.add_child(p)
	var todas: Dictionary = {}
	var normales: Dictionary = {}
	var de_ruina: Dictionary = {}
	for i in g.zonas.size():
		todas[i] = true
		if String(g.zonas[i]["tipo"]).begins_with("ruina"):
			for c in g.zonas[i]["celdas"]:
				de_ruina[c] = true
		else:
			normales[i] = true
	cierto(not de_ruina.is_empty(), "este piso tiene ruinas")
	const _Captura := preload("res://scripts/core/game/mapa_captura.gd")
	var con: Dictionary = _Captura.capturar(p, 1, todas)
	var sin: Dictionary = _Captura.capturar(p, 1, normales)
	igual((con["suelo"] as Array).filter(func(c) -> bool: return de_ruina.has(c)).size(), 0, "celdas de ruina en el mapa")
	igual(_Plano.explorado(con), _Plano.explorado(sin), "el tamaño no cambia al descubrirlas")
	p.free()


# SOLO EL TIPO de material (17/12): dos maderas distintas, la misma marca y el mismo nombre.
func test_el_mapa_dice_solo_el_tipo() -> void:
	const _Perg := preload("res://scripts/ui/mapa_pergamino.gd")
	igual(_Perg.nombre_de_tipo(2), "Madera", "el tipo 2 es la madera (resource_node.Tipo)")
	var codigo: String = FileAccess.get_file_as_string("res://scripts/ui/map_menu.gd")
	cierto(not codigo.contains("get(\"nombre\"") and not codigo.contains("[\"color\"]"), "el mapa no mira el nombre ni el color del material")
