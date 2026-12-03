# ============================================================
# SUBMENUS: la rejilla de botones, el alto del panel y cerrar/ocultar cajas
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted


var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


var _panel_acciones: VBoxContainer = null  # la columna de la derecha donde viven todas

# FICHA DE DETALLE (estilo HSR): se crea a la primera y se reusa. Y el contador del "mantener
# pulsado" que la abre sobre un combatiente (1 s quieto, como ficha_tactil pero con mas margen).
var _detalle: CombateDetalle = null


# El PANEL DE ACCIONES, a la derecha de la pantalla. Los seis botones eran una fila de texto pequeño
# abajo del todo, pegada al log: con el pulgar era una loteria.
#
# Y los SUBMENUS (habilidades, magia, objetos, recitado) viven en el mismo panel, no debajo del log.
# Encaja solo porque ya se pintaban a dos columnas (ver _rejilla_submenu): al abrir uno se sustituye
# una rejilla de 2 por otra de 2 en el MISMO sitio, asi que la pantalla no salta ni hay que
# rediseñarlos.
# La rejilla va a DOS columnas x tres filas, dentro de la columna de la derecha. Antes eran tres
# columnas, porque los botones ocupaban la franja de abajo a lo ancho de la pantalla; en 460 px
# esas tres NO CABEN y, lo que es peor, un GridContainer no encoge por debajo del minimo de sus
# hijos: 3 x 168 + separaciones son 524 px de minimo, o sea que se saldrian por la derecha.
const COLUMNAS_ACCION := 2
const FILAS_ACCION := 3.0           # las que ocupan las seis acciones a COLUMNAS_ACCION columnas
const ANCHO_BOTON_ACCION := 200.0   # minimo; los botones se reparten el ancho sobrante
const ALTO_BOTON_ACCION := 76.0
# Las FRASES del recitado van una por fila (el texto es largo y necesita el ancho entero), asi que
# son mas bajas que un boton de accion: cuatro de 76 + el Volver no caben en pantalla. 60 px sigue
# estando por encima del minimo comodo para un pulgar, que es lo que se buscaba: fallar una frase
# duele (backfire), y se estaban fallando por el TAMAÑO del boton, no por no saberse la frase.
const ALTO_BOTON_VOLVER := 56.0
# Hasta donde puede crecer el panel hacia ARRIBA. Con las acciones a tres filas y los submenus
# largos (diez hechizos a dos columnas son cinco filas: 5 x 76 + separaciones + el Volver, casi
# 490 px) el tope de 420 de antes recortaba la lista por abajo.
const ALTO_PANEL_MAX := 520.0


# Los submenus (habilidades, magia, objetos) se pintan a DOS COLUMNAS: en una sola columna cada
# boton ocupaba el ancho entero y con 4 habilidades + los hechizos la lista se salia del hueco que
# deja el log. Devuelve el GridContainer donde van los botones.
#
# El grid va DENTRO del VBox y no en su lugar: el "◄ Volver" tiene que ir debajo, a lo ancho, y un
# GridContainer no tiene colspan — metido en la rejilla se quedaria como media celda torcida.
# Quien llame a esto ya ha vaciado la caja (los hijos del VBox, grid incluido, se van de una).
func _rejilla_submenu(caja: VBoxContainer, columnas: int = COLUMNAS_ACCION) -> GridContainer:
	var grid := GridContainer.new()
	# Por defecto, las MISMAS columnas que la rejilla de acciones: los submenus comparten panel con
	# ella, y con un numero distinto la franja cambiaria de forma al abrir uno. El recitado pide
	# menos columnas a proposito (ver _pintar_test): sus botones llevan una frase entera dentro.
	grid.columns = columnas
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.add_child(grid)
	return grid


# Deja el boton listo para una celda de la rejilla: media anchura, alto fijo y el texto recortado
# en vez de estirando la columna. Lo que no cabe en el texto esta en el tooltip, que es largo y
# lleva el motivo del bloqueo (ver TooltipButton).
func _celda_submenu(b: Button) -> void:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Del mismo alto que los seis botones de accion, que ahora comparten panel: si un submenu tuviera
	# celdas mas bajas, abrirlo se sentiria como que la pantalla encoge.
	b.custom_minimum_size = Vector2(ANCHO_BOTON_ACCION, ALTO_BOTON_ACCION)
	b.clip_text = true


# El panel de acciones CRECE hacia arriba segun lo que tenga que enseñar. Antes era de alto fijo (dos
# filas), y por eso todo lo que no fuera la rejilla de seis se pintaba apretado: las cuatro frases del
# recitado y los "◄ Volver" salian del alto por defecto de un Button, pegados unos a otros. En el
# movil eso es fallar la frase sin querer.
#
# El panel esta anclado ABAJO, asi que mover offset_top solo le da sitio; los botones no se mueven de
# donde estaban. Quien abre un submenu pide su alto; _ocultar_cajas lo devuelve a la rejilla pelada.
#
# El SUELO del clamp son las FILAS_ACCION que ocupa la rejilla de seis. Tiene que seguir a
# COLUMNAS_ACCION: con el 2.0 fijo que habia aqui, pasar la rejilla a dos columnas dejaba el panel
# a la altura de dos filas y la tercera (Defender / Objeto / Huir) quedaba cortada por abajo.
func _alto_panel(alto: float) -> void:
	if _panel_acciones == null:
		return
	_panel_acciones.offset_top = _panel_acciones.offset_bottom \
		- clampf(alto, ALTO_BOTON_ACCION * FILAS_ACCION, ALTO_PANEL_MAX) - 20.0


# Cierra un submenu: le pone el "◄ Volver" a lo ancho, ajusta el alto del panel a lo que ocupa su
# rejilla y lo enseña. 'n' = cuantos botones lleva la rejilla, 'cols' = a cuantas columnas se pinto
# (de esos dos salen las filas), 'al' = a donde vuelve el boton.
#
# 'cols' viene por parametro y no de COLUMNAS_ACCION porque no todas las rejillas usan esa: el
# recitado se pinta a las suyas (ver _pintar_test). Leyendo la constante, un submenu con otro
# numero de columnas pedia un alto que no era el suyo y se cortaba solo.
func _cerrar_submenu(caja: VBoxContainer, n: int, al: Callable,
		cols: int = COLUMNAS_ACCION) -> void:
	# Separacion entre la rejilla y el Volver: pegado a las celdas se pulsa por accidente.
	caja.add_theme_constant_override("separation", 12)
	var volver := Button.new()
	volver.text = "◄ Volver"
	volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volver.custom_minimum_size = Vector2(0, ALTO_BOTON_VOLVER)
	volver.add_theme_font_size_override("font_size", 18)
	volver.pressed.connect(al)
	caja.add_child(volver)
	var filas: int = maxi(1, ceili(n / float(maxi(1, cols))))
	_alto_panel(filas * ALTO_BOTON_ACCION + (filas - 1) * 10.0 + 12.0 + ALTO_BOTON_VOLVER)
	caja.visible = true


# Oculta las cajas del turno del jugador (acciones / submenu magia / recitado / habilidades /
# objetos). Todos los cierres pasan por aqui (_fin_de_eleccion, etc.).
#
# YA NO toca la visibilidad del registro. Cuando el log era un Label suelto, esto lo devolvia a la
# vista con `_log.visible = true`; ahora el registro es un panel propio con su boton, y forzarlo
# desde aqui significaba ESTIRARLO solo cada vez que se cerraba un submenu.
func _ocultar_cajas() -> void:
	if _pantalla._actions_box != null: _pantalla._actions_box.visible = false
	if _pantalla._spell_box != null: _pantalla._spell_box.visible = false
	if _pantalla._cast_box != null: _pantalla._cast_box.visible = false
	if _pantalla._ability_box != null: _pantalla._ability_box.visible = false
	if _pantalla._objeto_box != null: _pantalla._objeto_box.visible = false
	_alto_panel(0.0)   # vuelve a la rejilla de acciones pelada (el clamp lo sube al minimo)
	# El boton "i" y el mantener pulsado solo valen en tu turno: al ocultar la barra de acciones
	# (animacion, turno de otro) se apaga el boton y se corta cualquier hold a medias.
	_pantalla._hold_c = null
	if _pantalla.turno_jugador._boton_detalle != null and is_instance_valid(_pantalla.turno_jugador._boton_detalle):
		_pantalla.turno_jugador._boton_detalle.disabled = true
	if _detalle != null and is_instance_valid(_detalle) and _detalle.abierta():
		_detalle.cerrar()


# RECOGE el registro si estaba estirado. Lo llaman los submenus altos (magia, frases, habilidades,
# objetos) antes de abrirse: un registro a pantalla completa les taparia la lista justo cuando hay
# que elegir. Recogido a sus LOG_LINEAS no estorba a nadie, asi que no hace falta cerrarlo del todo.
#
# Antes esto era un no-op (el log vivia en su columna y no le quitaba sitio a nada). Se ha quedado
# con el nombre y con sus mismas llamadas, que siguen queriendo decir exactamente lo mismo.
func _ocultar_log() -> void:
	if _pantalla.montaje._log_abierto:
		_pantalla._alternar_log()
