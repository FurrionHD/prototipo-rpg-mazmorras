extends "res://tools/unitarias/caso.gd"
# Los campos planos que un MUNDO guarda de serie (scripts/core/game/planos_mundo.gd) tienen que existir en
# SaveData: un nombre mal escrito solo sacaba un push_error y el campo se seguia guardando duplicado.

const _PlanosMundo := preload("res://scripts/core/game/planos_mundo.gd")


func test_todos_los_campos_existen() -> void:
	var d := SaveData.new()
	for campo in _PlanosMundo.CAMPOS_PERSONALES:
		cierto(campo in d, "SaveData tiene '%s'" % campo)


func test_vaciar_deja_lo_del_mundo() -> void:
	var d := SaveData.new()
	d.money = 500
	d.bote_dinero = 77
	d.nombre = "Cabecera"
	_PlanosMundo.vaciar_personales(d)
	igual(d.money, 0, "el dinero personal queda de serie")
	igual(d.bote_dinero, 77, "el bote del mundo se queda")
	igual(d.nombre, "Cabecera", "la cabecera se queda")
