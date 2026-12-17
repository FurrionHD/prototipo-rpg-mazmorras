extends "res://tools/unitarias/caso.gd"
# (17/12, playtest: "con 1 de vida se ve como un 17 %") El relleno de las barras de pixel mide lo que le queda: Godot no lo
# pinta mas corto que los margenes de su caja.

const _Estilo := preload("res://scripts/ui/hud_estilo.gd")


func test_el_relleno_no_tiene_ancho_minimo() -> void:
	var caja: StyleBox = _Estilo.caja_barra_relleno()
	cierto(caja.get_minimum_size().x <= 4.0, "lo minimo que pinta: %.0f px" % caja.get_minimum_size().x)


func test_el_alto_de_las_barras_no_cambia() -> void:
	igual(_Estilo.caja_barra_relleno().get_minimum_size().y, 20.0 if _Estilo.es_pixel() else 0.0, "el alto que pide la barra")
