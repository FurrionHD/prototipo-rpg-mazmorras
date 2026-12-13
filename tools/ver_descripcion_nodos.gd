# HERRAMIENTA (13/12): la descripcion de una magia con UNOS nodos concretos. MAGIA=tormenta NODOS=supercelula,cielo_entero
#   godot --headless --path . res://tools/ver_descripcion_nodos.tscn
extends Node

func _ready() -> void:
	var base = load("res://resources/spells/%s.tres" % OS.get_environment("MAGIA"))
	var ids: Array = Array(OS.get_environment("NODOS").split(",", false))
	print("\n>>>\n" + preload("res://scripts/core/mejoras.gd").montar(base, ids).descripcion_mecanica() + "\n<<<")
	get_tree().quit(0)
