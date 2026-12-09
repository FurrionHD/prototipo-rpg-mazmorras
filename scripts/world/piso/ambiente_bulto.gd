# (08/12) UN OBJETO GRANDE DE AMBIENTACION (estalagmita, cofre podrido, rodal de setas): choca (su celda es roca en el
# generador, ver piso/ambiente.gd) y, como el arbol, tapa a quien pasa por detras y queda detras de quien pasa por delante.
extends Node2D

var cerca := Vector2(40.0, 64.0)


func _ready() -> void:
	z_as_relative = false


func _process(_delta: float) -> void:
	z_index = preload("res://scripts/world/arbol_aspecto.gd").z_frente(self, cerca, 4.0)   # (tambien con los enemigos)
