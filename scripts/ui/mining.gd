# ============================================================
#  mining.gd
#  Minijuego de MINERIA (veta -> pico -> FUERZA). Nada que ver con el del cristal:
#  aqui no hay marcador que rebota, hay una CARGA que tu decides cuando soltar.
#
#  MANTIENES ESPACIO: la barra de carga sube. SUELTAS: golpeas.
#    - Sueltas dentro de la franja optima -> GOLPE BUENO: la veta cede (+1 de progreso).
#    - Te quedas corto             -> GOLPE FLOJO: el pico rebota. NO avanza nada.
#    - Te pasas (o la carga llena)  -> GOLPE BRUTO: la veta cede igual, pero AGRIETAS el
#      mineral (+1 grieta). Eso es lo que te destroza el botin.
#  Y la veta NO aguanta golpes infinitos: tienes un MARGEN de golpes por encima de los que
#  hacen falta, y al pasarte la roca se viene abajo entera (pieza rota). Sin ese margen, el
#  golpe flojo seria gratis y bastaba con dar toquecitos hasta sacar la pieza intacta.
#  La franja se re-sortea tras cada golpe: la veta no cede dos veces por el mismo sitio.
#
#  La FUERZA no golpea por ti: hace la franja mas ANCHA y mas BAJA (un brazo fuerte no
#  necesita cargar tanto) y baja los golpes necesarios. Sigues teniendo que soltar tu.
#  Se crea por codigo (sin .tscn), como extraction.gd.
#
#  YA NO ES UNA PANTALLA: es un MEDIDOR pequeño que va al lado del personaje mientras se le ve picar
#  en el mapa (ver scripts/world/faena.gd, que lo coloca y anima el muñeco con las señales de abajo).
#  La mecanica de arriba no se ha tocado: solo como se ve.
# ============================================================

extends Control

signal mineria_finished(item: MaterialItem, progreso: float)
enum Golpe { FLOJO, LIMPIO, BRUTO }
signal golpe(tipo: int)
enum { READY, RUNNING, FINISHED }

# (07/12) LA LOGICA ES DEL MODELO (scripts/core/faena/modelo_mineria.gd), a pasos fijos y con la semilla de quien manda:
# asi la sala la puede REPETIR con mis pulsaciones. Aqui solo se dibuja y se le pasa la tecla en cada paso.
const _Modelo := preload("res://scripts/core/faena/modelo_mineria.gd")
const GRIETAS_ROTO := _Modelo.GRIETAS_ROTO

var _m = _Modelo.new()
var _acum: float = 0.0          # tiempo de pantalla aun sin convertir en pasos
var _pasos: int = 0             # pasos jugados
var _cambios: Array = []        # en que pasos CAMBIA la tecla (lo que se manda a la sala)
var _pulsado_modelo := false
var _ultimo: String = ""       # texto del ultimo golpe (para el HUD)
var _ultimo_t: float = 0.0     # cuanto le queda en pantalla a ese texto
var _state: int = READY        # empieza en espera: no arranca hasta pulsar ESPACIO
var _result: MaterialItem = null
var _press_was: bool = false


func setup(material: MaterialData, prm: Dictionary, semilla: int) -> void:
	_m.setup(material, prm, semilla)


# Las pulsaciones de esta partida (para que la sala la repita).
func cambios() -> Array:
	return _cambios.duplicate()


const _TOUCH_PAD := preload("res://scripts/ui/touch_pad.gd")

func _ready() -> void:
	size = Vector2(MedidorFaena.ANCHO, MedidorFaena.ALTO)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Tactil.activo:
		_montar_pad.call_deferred()


func _montar_pad() -> void:
	var capa: Node = get_parent()
	if capa == null:
		return
	var pad: Control = _TOUCH_PAD.new()
	capa.add_child(pad)
	pad.anadir_boton("Salir", Color(0.42, 0.20, 0.22)).pressed.connect(_abandonar)


func carga() -> float:
	return _m.carga if _m.cargando else 0.0


func terminado() -> bool:
	return _state == FINISHED


# Largarse a medias ABANDONA la veta: sales sin la pieza, igual que si se hubiera roto. Sin ese
# precio bastaria con salirse cada vez que la franja cayera mal y volver a entrar hasta sacarla
# perfecta. Si la veta ya estaba resuelta, el boton solo recoge lo que hubiera.
func _abandonar() -> void:
	mineria_finished.emit(_result if _state == FINISHED else null, progreso_frac())
	queue_free()


func _process(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(&"recolectar")
	_ultimo_t = maxf(0.0, _ultimo_t - delta)

	if _state == FINISHED:
		# Se sale con una pulsacion NUEVA (no con la que acabo de romper la veta).
		if pressed and not _press_was:
			mineria_finished.emit(_result, progreso_frac())
			queue_free()
		_press_was = pressed
		return

	# En espera: arranca al SOLTAR el primer ESPACIO (pulsar-y-soltar), para que el toque de arranque no cuente como un
	# golpe flojo. El modelo empieza a contar pasos desde aqui.
	if _state == READY:
		if _press_was and not pressed:
			_state = RUNNING
		_press_was = pressed
		queue_redraw()
		return

	_acum += delta
	while _acum >= _Modelo.DT and not _m.acabado:
		_acum -= _Modelo.DT
		if pressed != _pulsado_modelo:
			_pulsado_modelo = pressed
			_cambios.append(_pasos)
		var tipo: int = _m.paso(pressed)
		_pasos += 1
		if tipo >= 0:
			_ultimo = ["Flojo: rebota", "¡Limpio!", "Bruto: se agrieta"][tipo]
			_ultimo_t = 1.4
			golpe.emit(tipo)
	if _m.acabado:
		_terminar()
	_press_was = pressed
	queue_redraw()


# Fraccion de la tarea que llegaste a COMPLETAR (0..1). La usa Game para pagar la excelia aunque falles (ver
# Game.excelia.ganar_recoleccion).
func progreso_frac() -> float:
	return _m.progreso_frac()


func _terminar() -> void:
	_state = FINISHED
	_result = MaterialItem.crear(_m.material, _m.calidad() as MaterialItem.Calidad)
	queue_redraw()


# EL MEDIDOR, al lado del personaje (ver MedidorFaena para el estilo comun):
#   arriba el nombre de la veta; en medio el CARRIL DE CARGA vertical (0 abajo), con la franja buena
#   en ambar y lo que te pasa en rojo; debajo, las marcas de lo que ha cedido la veta (azul) y de las
#   grietas (rojo), y una linea de estado.
func _draw() -> void:
	var w: float = size.x
	MedidorFaena.panel(self, Rect2(Vector2.ZERO, size))
	var nombre: String = _m.material.nombre if _m.material != null else "Veta"
	MedidorFaena.texto(self, 25.0, 4.0, w - 8.0, nombre, 16)

	var cr: Rect2 = MedidorFaena.CARRIL
	MedidorFaena.carril(self, cr)
	# Lo que te PASA (encima de la franja) en rojo tenue: es lo que agrieta la pieza.
	var tope_franja: float = cr.position.y + cr.size.y * (1.0 - _m.opt_ini - _m.opt_ancho)
	draw_rect(Rect2(cr.position, Vector2(cr.size.x, tope_franja - cr.position.y)),
		Color(MedidorFaena.ROJO, 0.30))
	# La franja buena.
	var franja := Rect2(cr.position.x, tope_franja, cr.size.x, cr.size.y * _m.opt_ancho)
	MedidorFaena.zona(self, franja, MedidorFaena.AMBAR)
	# La carga: una columna que sube desde abajo y una raya blanca que la remata, que sobresale del
	# carril por los dos lados para que se lea aunque la columna caiga dentro de la franja.
	var c: float = carga()
	if c > 0.0:
		var cy: float = cr.position.y + cr.size.y * (1.0 - c)
		draw_rect(Rect2(roundf(cr.position.x) + 6.0, roundf(cy), roundf(cr.size.x) - 12.0, roundf(cr.end.y - cy)),
			Color(0.95, 0.93, 0.86, 0.55))
		MedidorFaena.marcador(self, cr, cy)

	# Lo que ha cedido la veta y las grietas que lleva.
	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS, _m.golpes_necesarios, int(_m.progreso), MedidorFaena.AZUL)
	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS_2, GRIETAS_ROTO, _m.grietas, MedidorFaena.ROJO)

	var estado: String
	var col: Color = MedidorFaena.TEXTO_SUAVE
	if _state == READY:
		estado = "[Espacio]: empezar"
	elif _state == RUNNING:
		estado = _ultimo if _ultimo_t > 0.0 else "Mantén y suelta"
		if _ultimo_t > 0.0:
			col = MedidorFaena.TEXTO
	else:
		estado = "Escombro" if _result.se_pierde() else _result.calidad_texto()
		col = MedidorFaena.ROJO if _result.se_pierde() else MedidorFaena.AMBAR
	MedidorFaena.texto(self, MedidorFaena.Y_ESTADO, 4.0, w - 8.0, estado, 16, col)
