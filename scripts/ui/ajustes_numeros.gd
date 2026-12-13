# ============================================================
#  ajustes_numeros.gd -- EL EJEMPLO de «Números de daño al golpear» (pestaña Juego, 13/12): los numeros de verdad, con el mismo reparto
#  y los mismos colores que en la pelea (numeros_fx.repartir, estilo_numeros.gd). Un golpe con el arma imbuida de Fuego y runas de
#  Daño final.
# ============================================================
extends HBoxContainer

const _TNumeros = preload("res://scripts/fx/fx_combate/numeros_fx.gd")
const _TEstilo = preload("res://scripts/fx/fx_combate/estilo_numeros.gd")
const GOLPE := {"dmg": 152.4, "verdadero_dentro": 12.2, "parte_elemental": 38.6}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	pintar()


func pintar() -> void:
	for h in get_children():
		h.queue_free()
	_texto("Ej.:", Color(0.6, 0.63, 0.7), 11)
	var p: Array = _TNumeros.repartir(GOLPE, Preferencias.numeros_dano)
	var fuego: Color = Elementos.color(Elementos.Elemento.FUEGO)
	_numero(p[0], CombatFX.ACERO if p[1] > 0.0 else fuego, 17)
	if p[1] > 0.0:
		_numero(p[1], fuego, 15)
	if p[2] > 0.0:
		_TEstilo.verdadero(_numero(p[2], Color.WHITE, 15), 15 + _TEstilo.TAM_MENOS)


func _numero(v: float, color: Color, tam: int) -> Label:
	var l: Label = _texto(Preferencias.fijo(v, 2), color, tam)
	l.add_theme_color_override("font_outline_color", _TEstilo.CONTORNO)
	l.add_theme_constant_override("outline_size", 4)
	return l


func _texto(t: String, color: Color, tam: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(l)
	return l
