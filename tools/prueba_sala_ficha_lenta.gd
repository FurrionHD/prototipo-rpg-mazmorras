# PRUEBA (SALA DUENA, 04/12): LO MISMO QUE prueba_sala_ficha CON MALA RED: 120 ms en cada sentido (240 de ida y vuelta) y un 5 %
# de paquetes perdidos. Nada se hace dos veces, nada se pierde y las fichas siguen iguales.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_ficha_lenta.tscn -- nube_local
extends "res://tools/prueba_sala_ficha.gd"


func _mala_red() -> void:
	j.rele_ms = 120
	j.rele_pierde = 0.05


func _ranura() -> int:
	return 99
