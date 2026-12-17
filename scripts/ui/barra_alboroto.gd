# ============================================================
#  barra_alboroto.gd  (sin class_name: por preload)  --  LA BARRA DEL ALBOROTO (17/12, PROVISIONAL, la pidio el jefe).
#  Cuando se llena, la mazmorra responde con una emboscada. Despues hay un respiro en el que no sube: cuenta atras en azul.
#  Solo en la mazmorra, explorando y peleando (combat_montaje). Los numeros los manda la sala (net_alboroto.gd). Para quitarla: borrar su linea en hud.gd.
# ============================================================
extends Control

const _E := preload("res://scripts/ui/hud_estilo.gd")
const LLENA := Color(0.85, 0.38, 0.28)
const A_MEDIAS := Color(0.86, 0.68, 0.32)
const RESPIRO := Color(0.36, 0.56, 0.80)

var margen: float = 16.0   # desde la izquierda (en la pelea, pasada la linea de turnos)
var _barra: ProgressBar
var _txt: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	position += Vector2(margen, -54)
	_txt = Label.new()
	_txt.add_theme_font_size_override("font_size", 12)
	_txt.add_theme_color_override("font_outline_color", Color.BLACK)
	_txt.add_theme_constant_override("outline_size", 4)
	_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_txt)
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.max_value = 1.0
	_barra.step = 0.001
	_barra.position = Vector2(0, 20)
	_barra.size = Vector2(180, 20)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_E.vestir_barra(_barra, A_MEDIAS)
	add_child(_barra)


func _process(_delta: float) -> void:
	var n = Net.alboroto
	visible = n != null and n.lleno >= 0.0 and String(Net._mi_lugar).begins_with("piso:")
	if not visible:
		return
	var en_respiro: bool = n.respiro > 0
	var k: float = float(n.respiro) / Game.reloj_pisos.ALBOROTO_ENFRIAMIENTO if en_respiro else n.lleno
	_barra.value = k
	_barra.self_modulate = RESPIRO if en_respiro else A_MEDIAS.lerp(LLENA, n.lleno)
	_txt.text = "Respiro %d:%02d" % [n.respiro / 60, n.respiro % 60] if en_respiro else "Alboroto %d %%" % roundi(n.lleno * 100.0)
