# ============================================================
#  extraction.gd
#  Minijuego de EXTRACCION del cristal (Fase 5). Barra horizontal con una
#  ZONA verde en posicion ALEATORIA; un marcador la recorre y pulsas ESPACIO
#  cuando esta dentro. Pulsas un TOTAL fijo de veces (N); cada pulsacion es
#  acierto o fallo, y cada ACIERTO acelera un poco el marcador.
#  La calidad sale de la PROPORCION de fallos (asi vale para 2, 3, 4, 5...):
#    0 fallos = INTACTO, <=1/3 = NORMAL, <=2/3 = DAÑADO, mas = ROTO.
#  El CUCHILLO de rareza alta perdona los primeros fallos (ver _perdones): no cuentan para nada.
#  Se crea por codigo (sin .tscn). Devuelve el Cristal por la señal.
# ============================================================

extends Control

signal extraction_finished(cristal: Cristal, progreso: float)
# Para la FAENA (ver scripts/world/faena.gd): cada corte, con como ha salido. SALVADO es el fallo que
# perdona el cuchillo: se ve como un fallo, pero el cristal no se entera.
enum Golpe { FALLO, ACIERTO, SALVADO }
signal golpe(tipo: int)

enum { READY, RUNNING, FINISHED }

# (07/12) LA LOGICA ES DEL MODELO (scripts/core/faena/modelo_extraccion.gd), a pasos fijos y con la semilla de quien manda:
# asi la sala la puede REPETIR con mis pulsaciones. Aqui solo se dibuja y se le pasa la tecla en cada paso.
const _Modelo := preload("res://scripts/core/faena/modelo_extraccion.gd")
const _Pasos := preload("res://scripts/core/faena/pasos_pantalla.gd")

var _m = _Modelo.new()
var _reloj = _Pasos.new(_m)
var _aviso_salvado: float = 0.0   # segundos que queda en pantalla el "¡el cuchillo lo salva!"
var _state: int = READY   # empieza en espera: no arranca hasta que pulsas ESPACIO
var _result: Cristal = null
var _press_was: bool = true   # true al abrir: exige una pulsacion NUEVA para empezar (no la de abrir)
var _corpse = null
var _tiene_corpse := false   # ¿me pasaron cadaver? (distingue "no habia" de "lo liberaron")


func setup(prm: Dictionary, semilla: int, corpse = null) -> void:
	_m.setup(null, prm, semilla)
	_corpse = corpse
	_tiene_corpse = corpse != null


# Las pulsaciones de esta partida (para que la sala la repita).
func cambios() -> Array:
	return _reloj.cambios.duplicate()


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


func terminado() -> bool:
	return _state == FINISHED


func _abandonar() -> void:
	extraction_finished.emit(_result if _state == FINISHED else null, progreso_frac())
	queue_free()


func _process(delta: float) -> void:
	# AUTO-CANCELACION: si me han sacado del piso (el cadaver murio con la escena vieja), cierro sin premio.
	if _tiene_corpse and not is_instance_valid(_corpse):
		_tiene_corpse = false
		extraction_finished.emit(null, 0.0)
		queue_free()
		return
	var pressed: bool = Input.is_action_pressed(&"recolectar")
	var edge: bool = pressed and not _press_was
	_press_was = pressed
	_aviso_salvado = maxf(0.0, _aviso_salvado - delta)
	if _state == FINISHED:
		if edge:
			extraction_finished.emit(_result, progreso_frac())
			queue_free()
		elif _aviso_salvado > 0.0:
			queue_redraw()   # que el aviso del cuchillo se apague aunque la pulsacion fuese la ultima
		return
	if _state == READY:
		if edge:
			_state = RUNNING
		queue_redraw()
		return
	for tipo in _reloj.avanzar(delta, pressed):
		if tipo == _Modelo.Golpe.SALVADO:
			_aviso_salvado = 1.2
		golpe.emit(tipo)
	if _m.acabado:
		_state = FINISHED
		var c := Cristal.new()
		c.categoria = _m.categoria
		c.calidad = _m.calidad()
		_result = c
	queue_redraw()


# Fraccion de la tarea que llegaste a COMPLETAR (0..1): la excelia parcial (ver Game.excelia.ganar_recoleccion).
func progreso_frac() -> float:
	return _m.progreso_frac()


# EL MEDIDOR, al lado del personaje (ver MedidorFaena para el estilo comun): el carril vertical con la
# zona buena en el violeta de los cristales y el marcador que sube y baja. Debajo, las pulsaciones que
# llevas (azul), los fallos (rojo) y, si el cuchillo perdona, los perdones que le quedan (ambar).
const VIOLETA := Color(0.70, 0.48, 0.95)

func _draw() -> void:
	var w: float = size.x
	MedidorFaena.panel(self, Rect2(Vector2.ZERO, size))
	MedidorFaena.texto(self, 25.0, 4.0, w - 8.0, "Categoría %d" % _m.categoria, 16)

	var cr: Rect2 = MedidorFaena.CARRIL
	MedidorFaena.carril(self, cr)
	var zona := Rect2(cr.position.x, cr.position.y + _m.zona_ini * cr.size.y,
		cr.size.x, _m.zona * cr.size.y)
	MedidorFaena.zona(self, zona, VIOLETA)
	# Marcador GRUESO y sobresaliendo del carril: en movimiento, una raya fina se lee mucho peor.
	var my: float = cr.position.y + _m.marker * cr.size.y
	MedidorFaena.marcador(self, cr, my)

	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS, _m.presses, _m.hechas - _m.fallos, MedidorFaena.AZUL)
	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS_2, mini(3, _m.presses), _m.fallos, MedidorFaena.ROJO)
	if _m.perdones > 0:
		MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS_3, _m.perdones, _m.perdones, MedidorFaena.AMBAR, 6.0)

	var estado: String
	var col: Color = MedidorFaena.TEXTO_SUAVE
	if _aviso_salvado > 0.0:
		estado = "¡El cuchillo salva!"
		col = MedidorFaena.AMBAR
	elif _state == READY:
		estado = "[Espacio]: empezar"
	elif _state == RUNNING:
		estado = "Pulsa en la zona"
	else:
		estado = "Roto: perdido" if _result.se_pierde() else _result.calidad_texto()
		col = MedidorFaena.ROJO if _result.se_pierde() else MedidorFaena.AMBAR
	MedidorFaena.texto(self, MedidorFaena.Y_ESTADO, 4.0, w - 8.0, estado, 16, col)
