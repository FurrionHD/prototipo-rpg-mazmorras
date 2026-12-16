# (08/12) UN OBJETO GRANDE DE AMBIENTACION (estalagmita, cofre podrido, rodal de setas, columna de ruina): choca (su celda es
# roca en el generador, ver piso/ambiente.gd) y, como el arbol, tapa a quien pasa por detras y queda detras de quien pasa por
# delante: se ordena por su pie con todos (scripts/world/orden_por_pie.gd). Su origen es su pie.
extends Node2D


func _ready() -> void:
	preload("res://scripts/world/orden_por_pie.gd").apuntar(self, 0.0)
