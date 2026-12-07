# El JUGADOR de prueba_mudanza_red.gd (MA o MB): cuelga el guion de root, porque entrar al pueblo libera esta escena.
extends Node


func _ready() -> void:
	var r := Node.new()
	r.set_script(load("res://tools/prueba_mudanza_red_guion.gd"))
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(r)
