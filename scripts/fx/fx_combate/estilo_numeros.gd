# ============================================================
#  estilo_numeros.gd -- LOS NUMEROS CON DIBUJO PROPIO (13/12, el jefe): el de VACIO (negro con estrellitas y el contorno violeta
#  azulado) y el del DAÑO VERDADERO (plata con un toque de arcoiris, mas pequeño y debajo del golpe). Los viste y los desnuda
#  numeros_fx.gd, que recicla los Labels. Los materiales se comparten entre todos.
# ============================================================
extends RefCounted

const SH_VERDADERO = preload("res://scripts/fx/fx_combate/numero_verdadero.gdshader")
const SH_VACIO = preload("res://scripts/fx/fx_combate/numero_vacio.gdshader")
const CONTORNO := Color(0, 0, 0, 0.9)
const CONTORNO_VACIO := Color(0.66, 0.62, 1.0)   # (13/12) claro y gordo: casi siempre sale ENCIMA de la grieta, negro sobre negro
const GROSOR := 4
const GROSOR_VACIO := 7
const TAM_MENOS := 4      # lo que encoge el verdadero respecto al golpe que lo trae

static var _mat_verdadero: ShaderMaterial
static var _mat_vacio: ShaderMaterial


# Como sale de la reserva: sin dibujo, con el contorno negro de siempre.
static func limpio(lbl: Label) -> void:
	lbl.material = null
	lbl.add_theme_color_override("font_outline_color", CONTORNO)
	lbl.add_theme_constant_override("outline_size", GROSOR)


static func vacio(lbl: Label) -> void:
	if _mat_vacio == null:
		_mat_vacio = ShaderMaterial.new()
		_mat_vacio.shader = SH_VACIO
	lbl.material = _mat_vacio
	lbl.add_theme_color_override("font_color", Color.WHITE)   # el relleno lo pinta el shader
	lbl.add_theme_color_override("font_outline_color", CONTORNO_VACIO)
	lbl.add_theme_constant_override("outline_size", GROSOR_VACIO)


static func verdadero(lbl: Label, tam: int) -> void:
	if _mat_verdadero == null:
		_mat_verdadero = ShaderMaterial.new()
		_mat_verdadero.shader = SH_VERDADERO
	lbl.material = _mat_verdadero
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_font_size_override("font_size", tam - TAM_MENOS)
