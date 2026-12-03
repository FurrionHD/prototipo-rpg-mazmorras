# ============================================================
# EL RESUMEN DEL RESULTADO: destapar ya, el resumen y el mini resumen
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# ------------------------------------------------------------
#  TIRAR
# ------------------------------------------------------------

# Lo que ha salido en la ULTIMA tirada, para pintarlo a la derecha. Es de la pantalla y no de la
# partida: al cerrar el menu se olvida (lo que perdura es el historial, que si se guarda).
var _revelado: Array = []

var _zona_res: Control = null
var _carta_actual: Control = null      # el dibujo de la carta que se esta enseñando
var _caja_actual: Control = null       # su etiqueta (nombre y estrellas), oculta hasta el volteo
var _tweens_res: Array = []
var _bt_continuar: Button = null


# Termina el giro de golpe (un toque impaciente a media vuelta). Mata el tween ANTES: si se deja
# correr, sigue escalando y deja la carta a media anchura para siempre.
func _destapar_ya() -> void:
	_matar_tweens_res()
	if _carta_actual == null or not is_instance_valid(_carta_actual):
		return
	_carta_actual.scale.x = 1.0
	# SI ESTABA FINGIENDO, el toque adelanta la transformacion en vez de repetir el destape: volver a
	# _destapar la dejaria fingiendo otra vez y armando una espera nueva, o sea que a base de clics
	# el amago no terminaria nunca.
	if bool(_carta_actual.get_meta("volteada", false)) \
			and bool(_carta_actual.get_meta("finge", false)):
		_menu.cartas_res._transformar_carta(_carta_actual, _caja_actual,
			int(_carta_actual.get_meta("rareza", -1)),
			_carta_actual.get_meta("color", Color.WHITE))
		return
	_menu.cartas_res._destapar(_carta_actual, _caja_actual,
		int(_carta_actual.get_meta("rareza", -1)),
		_carta_actual.get_meta("color", Color.WHITE))


# EL RESUMEN de la tanda, al final: las diez juntas, que es lo unico que se ve de un vistazo. Aqui ya
# no hay misterio, asi que van todas destapadas y pequeñas.
func _pintar_resumen_res() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 40
	col.offset_bottom = -24
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_zona_res.add_child(col)

	var tit := Label.new()
	tit.text = "TE HA SALIDO"
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 20)
	tit.add_theme_color_override("font_color", Mod.AMBAR)
	col.add_child(tit)

	# CINCO POR FILA: con diez en una sola fila las cartas salen a 110 px y el nombre no cabe debajo.
	var centro := CenterContainer.new()
	col.add_child(centro)
	var rejilla := GridContainer.new()
	rejilla.columns = 5
	rejilla.add_theme_constant_override("h_separation", 14)
	rejilla.add_theme_constant_override("v_separation", 12)
	centro.add_child(rejilla)
	for t in _revelado:
		_mini_resumen(rejilla, t)

	var nota := Label.new()
	nota.text = "Los libros van a la bolsa: se leen desde el inventario."
	nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nota.add_theme_font_size_override("font_size", 11)
	nota.add_theme_color_override("font_color", Mod._TBibliotecaMed.GRIS)
	col.add_child(nota)

	var pie := CenterContainer.new()
	col.add_child(pie)
	_bt_continuar = MenuScaffold._TPiezasMenu.boton(pie, "Continuar", _menu.cartas_res._cerrar_resultados)
	_bt_continuar.custom_minimum_size = Vector2(240, 46)


const MINI_RES_ANCHO := 150.0
const MINI_RES_ALTO := 200.0

func _mini_resumen(rejilla: GridContainer, t: Dictionary) -> void:
	var c: ConsumableData = t.get("item")
	if c == null:
		return
	var s: SpellData = t.get("spell")
	var r: int = int(s.rareza) if s != null else -1
	var seccion: String = c.seccion_biblioteca()
	var color: Color = _menu.detalles_med._color_entrada(r, seccion)
	var familia: int = _menu.detalles_med._familia_de(r, seccion)

	var caja := VBoxContainer.new()
	caja.custom_minimum_size = Vector2(MINI_RES_ANCHO, 0)
	caja.add_theme_constant_override("separation", 2)
	rejilla.add_child(caja)

	var dib := Control.new()
	dib.custom_minimum_size = Vector2(MINI_RES_ANCHO, MINI_RES_ALTO)
	dib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(dib)
	var gordo: bool = r >= Upgrades.Rareza.EPICO
	dib.draw.connect(_menu._banner.dibujar_tomo.bind(dib, color, gordo, familia, c.tomo_id))

	# LAS ESTRELLAS TAMBIEN AQUI. Sin ellas, un GRIMORIO comun se veia igual que una curiosidad
	# -- mismo dibujo, y el gris del comun y el de los menus son casi el mismo color -- asi que un
	# premio pasaba por un libro cualquiera. Las estrellas son lo que dice "esto va en la escala".
	var est := Label.new()
	est.text = _menu.detalles_med._estrellas(r)
	est.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	est.add_theme_font_size_override("font_size", 12)
	est.add_theme_color_override("font_color", color)
	est.visible = est.text != ""
	caja.add_child(est)

	var nom := Label.new()
	nom.text = c.nombre
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.add_theme_font_size_override("font_size", 12)
	nom.add_theme_color_override("font_color", color)
	caja.add_child(nom)

	if int(t.get("pity", -1)) >= 0:
		var g := Label.new()
		g.text = "★ garantizado"
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.add_theme_font_size_override("font_size", 10)
		g.add_theme_color_override("font_color", Mod.AMBAR)
		caja.add_child(g)


func _matar_tweens_res() -> void:
	for tw in _tweens_res:
		if tw != null and is_instance_valid(tw) and tw.is_valid():
			tw.kill()
	_tweens_res.clear()
