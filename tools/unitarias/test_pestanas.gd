extends "res://tools/unitarias/caso.gd"
# (16/12, el jefe) Siempre hay una pestaña elegida, y el texto no se mueve al pasar el raton por la elegida.

const _Piezas = preload("res://scripts/ui/scaffold/piezas_menu.gd")


func _lateral(ruta: String) -> Array:
	var m: Object = load(ruta).new()
	var b: Button = m._pestana_lateral("espada", "Armas")
	return [m, b]


func test_no_se_deselecciona() -> void:
	var icono: Button = _Piezas.pestana_icono("espada", "Armas")
	var casos: Array = [[null, icono], _lateral("res://scripts/ui/character_menu.gd"), _lateral("res://scripts/ui/creador_personaje.gd")]
	for c in casos:
		var b: Button = c[1]
		b.button_pressed = true
		b.button_pressed = false   # lo que hace el segundo clic antes de avisar con 'pressed'
		b.pressed.emit()
		igual(b.button_pressed, true, "sigue elegida")
		b.button_pressed = false   # y por codigo si se puede quitar (al irse a otra)
		igual(b.button_pressed, false, "por codigo se quita")
		igual(b.get_theme_stylebox("hover_pressed").content_margin_left, b.get_theme_stylebox("normal").content_margin_left,
			"el texto no se mueve con el raton encima")
		b.free()
		if c[0] is Node:
			c[0].free()
