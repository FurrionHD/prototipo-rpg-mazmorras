# LAMINA (13/12): LA HERIDA DEL VACIO en la barra de vida (scripts/ui/tramo_herida.gd), para que el jefe la vea antes de
# programarla. Izquierda: tu barra, la de un enemigo y la de encima de un bicho, con 10 %, 30 % y 50 % (el tope), y con escudo.
# Derecha: en marcha (mordisco, cura que no pasa de la herida, otro mordisco, el hogar la cierra).
#   godot --path . res://tools/lamina_herida.tscn
extends Control

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Herida = preload("res://scripts/ui/tramo_herida.gd")
var _viva: ProgressBar
var _num: Label
var _que: Label
var _t: float = 0.0
# [segundo, vida, herida, que]
const GUION := [[0.0, 100.0, 0.0, "Sin herida"], [1.5, 62.0, 4.0, "Mordisco del Vacío: pierde vida y vida máxima"],
	[4.0, 96.0, 4.0, "Curación: solo llega hasta la herida"], [6.5, 40.0, 9.0, "Otro mordisco"],
	[8.0, 18.0, 14.0, "Y otro"], [10.5, 86.0, 14.0, "Poción: no la cura"],
	[13.0, 86.0, 14.0, "Se acaba la pelea y sigue ahí"], [15.5, 100.0, 0.0, "Vuelves al hogar: se cierra"]]
const FIN := 18.5


func _ready() -> void:
	get_window().content_scale_factor = 2.0
	var f := ColorRect.new()
	f.color = Color(0.16, 0.15, 0.18)
	f.size = Vector2(700, 400)
	add_child(f)
	var casos := [["10 %", 70.0, 10.0, false], ["30 %", 45.0, 30.0, false], ["50 % (el tope)", 38.0, 50.0, false],
		["30 % con escudo", 50.0, 30.0, true]]
	for k in casos.size():
		var c: Array = casos[k]
		var x: float = 12.0 + 156.0 * k
		_texto(String(c[0]), Vector2(x, 8), 10)
		for tam in [[Vector2(140, 18), 34.0, "la tuya"], [Vector2(140, 14), 74.0, "ficha del enemigo"], [Vector2(60, 8), 110.0, "encima del bicho"]]:
			var b := _barra(Vector2(x, tam[1]), tam[0], float(c[1]))
			if c[3]:
				TramoEscudo.poner(b, float(c[1]), 100.0, 22.0, false, false, Elementos.Elemento.AGUA)
			Herida.poner(b, float(c[2]), 100.0)
			_texto(String(tam[2]), Vector2(x, float(tam[1]) - 11.0), 7)
	_texto("En marcha", Vector2(12, 142), 10)
	_viva = _barra(Vector2(12, 160), Vector2(300, 18), 100.0)
	_num = _texto("", Vector2(12, 159), 12, _viva)
	_num.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_que = _texto("", Vector2(12, 186), 10)


func _texto(s: String, p: Vector2, tam: int, padre: Node = self) -> Label:
	var l := Label.new()
	l.text = s
	l.position = p
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	padre.add_child(l)
	return l


func _barra(p: Vector2, tam: Vector2, vida: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.add_theme_font_size_override("font_size", 1)   # (si no, no baja de la altura de la letra)
	b.position = p
	b.max_value = 100.0
	b.step = 0.01
	b.value = vida
	HudEstilo.vestir_barra(b, HudEstilo.VIDA)
	add_child(b)
	b.size = tam
	return b


func _process(d: float) -> void:
	_t = fmod(_t + d, FIN)
	var paso: Array = GUION[0]
	for g in GUION:
		if _t >= float(g[0]):
			paso = g
	_viva.value = move_toward(_viva.value, float(paso[1]), d * 120.0)

	Herida.poner(_viva, float(paso[2]), 100.0)
	_num.text = "%s / %s" % [Preferencias.fijo(_viva.value * 2.4, 2), Preferencias.fijo((100.0 - float(paso[2])) * 2.4, 2)]
	_que.text = String(paso[3])
