# LAMINA (13/12): EL NUMERO DEL DAÑO VERDADERO (plata arcoiris), debajo del normal, con cada elemento; el ultimo, el Vacio.
# Suben como los de combate (numeros_fx.gd). El «todo en uno» (un solo numero con el arcoiris encima) se probo y se descarto.
#   godot --path . res://tools/lamina_numero_verdadero.tscn
extends Node2D

const SH = preload("res://scripts/fx/fx_combate/numero_verdadero.gdshader")
const SH_V = preload("res://scripts/fx/fx_combate/numero_vacio.gdshader")
const CONTORNO_V := Color(0.45, 0.4, 1.0)
const COLS := [["Físico", -1], ["Fuego", Elementos.Elemento.FUEGO], ["Agua", Elementos.Elemento.AGUA],
	["Rayo", Elementos.Elemento.RAYO], ["Hielo", Elementos.Elemento.HIELO], ["Viento", Elementos.Elemento.VIENTO],
	["Luz", Elementos.Elemento.LUZ], ["Oscuridad", Elementos.Elemento.OSCURIDAD], ["Vacío", Elementos.Elemento.VACIO]]
const X0 := 160.0
const PASO := 88.0
var _t: float = 0.0
var _nums: Array = []


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.19, 0.22)
	fondo.size = Vector2(1280, 800)
	add_child(fondo)
	_titulo("APARTE, debajo", Vector2(10, 108))
	for k in COLS.size():
		_titulo(String(COLS[k][0]), Vector2(X0 + PASO * k, 20))


func _titulo(s: String, p: Vector2) -> void:
	var l := Label.new()
	l.text = s
	l.position = p
	l.add_theme_font_size_override("font_size", 16)
	add_child(l)


# modo: 0 el del golpe, 1 el verdadero
func _num(texto: String, elem: int, tam: int, modo: int, p: Vector2) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_constant_override("outline_size", 4)
	var vacio: bool = elem == Elementos.Elemento.VACIO and modo != 1
	var col: Color = Color(0.9, 0.92, 0.96) if elem < 0 else Elementos.color(elem)
	l.add_theme_color_override("font_color", Color.WHITE if vacio or modo == 1 else col)
	l.add_theme_color_override("font_outline_color", CONTORNO_V if vacio else Color(0, 0, 0, 0.9))
	if vacio or modo > 0:
		var m := ShaderMaterial.new()
		m.shader = SH_V if vacio else SH
		l.material = m
	add_child(l)
	_nums.append({"l": l, "p": p})


func _lanzar() -> void:
	for n in _nums:
		(n["l"] as Label).queue_free()
	_nums.clear()
	for k in COLS.size():
		var x: float = X0 + PASO * k
		var e: int = int(COLS[k][1])
		_num("226,48", e, 19, 0, Vector2(x, 130))
		_num("56,62", e, 15, 1, Vector2(x + 10, 152))


func _process(delta: float) -> void:
	_t += delta
	var c: float = fmod(_t, 2.4)
	if c < delta or _nums.is_empty():
		_lanzar()
	var k: float = clampf(c / 2.1, 0.0, 1.0)   # (mas lento que en la pelea, para mirarlo)
	for n in _nums:
		var l: Label = n["l"]
		l.position = ((n["p"] as Vector2) - Vector2(0, 45.0 * (1.0 - pow(1.0 - k, 2.0)))).round()
		l.modulate.a = 1.0 if k < 0.75 else maxf(0.0, 1.0 - (k - 0.75) / 0.25)
