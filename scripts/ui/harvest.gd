# ============================================================
#  harvest.gd
#  Minijuego de HERBORISTERIA (planta -> hoz -> DESTREZA). Ni carga ni marcador que
#  rebota: aqui hay PULSO. Cada tallo pasa UNA vez y no vuelve.
#
#  Por cada tallo, un marcador cruza la banda de un lado al otro, UNA SOLA pasada. En
#  medio hay una linea de corte con dos anillos:
#    - NUCLEO (fino)  -> CORTE LIMPIO: la pieza sale entera.
#    - BORDE          -> corte sucio: magullas la planta (+1 destrozo).
#    - Fuera, o dejar pasar el marcador sin pulsar -> TALLO DESTROZADO (+2) y la planta
#      se agita: los tallos que quedan pasan mas rapido.
#  No hay segunda oportunidad por tallo: si fallas, fallaste. Eso es lo que lo hace fino
#  y no un machaque de espacio como el del cristal.
#
#  La DESTREZA ensancha el nucleo y frena la pasada. Se crea por codigo (sin .tscn).
#
#  YA NO ES UNA PANTALLA: es un MEDIDOR vertical al lado del personaje mientras se le ve segar en el
#  mapa (ver scripts/world/faena.gd). El marcador BAJA por el carril hacia la raya de corte; la
#  mecanica de arriba es la misma, solo girada.
# ============================================================

extends Control

signal recoleccion_finished(item: MaterialItem, progreso: float)
# Para la FAENA: cada tajo que se da. Dejar pasar el tallo sin pulsar NO lo emite (no hay tajo).
enum Golpe { FALLO, LIMPIO, SUCIO }
signal golpe(tipo: int)

enum { READY, RUNNING, FINISHED }

# (07/12) LA LOGICA ES DEL MODELO (modelo_cosecha.gd), a pasos fijos y con la semilla de quien manda: asi la sala la puede
# REPETIR con mis pulsaciones. Aqui solo se dibuja y se le pasa la tecla en cada paso (pasos_pantalla.gd).
const _Modelo := preload("res://scripts/core/faena/modelo_cosecha.gd")
const _Pasos := preload("res://scripts/core/faena/pasos_pantalla.gd")
const TEXTOS := ["En falso", "¡Limpio!", "Sucio: magulla", "Se te pasa"]   # lo que pone cada tipo de golpe del modelo

var _m = _Modelo.new()
var _reloj = _Pasos.new(_m)
var _ultimo: String = ""
var _ultimo_t: float = 0.0   # cuanto le queda en pantalla a ese texto
var _state: int = READY   # empieza en espera: no arranca hasta pulsar ESPACIO
var _result: MaterialItem = null
var _press_was: bool = true   # true al abrir: exige una pulsacion NUEVA para empezar


func setup(material: MaterialData, prm: Dictionary, semilla: int) -> void:
	_m.setup(material, prm, semilla)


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


# Largarse a medias ABANDONA lo que estabas sacando (sales sin la pieza).
func _abandonar() -> void:
	recoleccion_finished.emit(_result if _state == FINISHED else null, progreso_frac())
	queue_free()


func _process(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(&"recolectar")
	var edge: bool = pressed and not _press_was
	_press_was = pressed
	_ultimo_t = maxf(0.0, _ultimo_t - delta)
	if _state == FINISHED:
		if edge:
			recoleccion_finished.emit(_result, progreso_frac())
			queue_free()
		return
	# En espera: no empieza hasta que pulsas ESPACIO (el modelo empieza con esa tecla aun pulsada).
	if _state == READY:
		if edge:
			_state = RUNNING
		queue_redraw()
		return
	for tipo in _reloj.avanzar(delta, pressed):
		_ultimo = TEXTOS[tipo]
		_ultimo_t = 1.4
		if tipo < TEXTOS.size() - 1:   # (el ultimo, "se te pasa", no es un golpe)
			golpe.emit(tipo)
	if _m.acabado:
		_state = FINISHED
		_result = MaterialItem.crear(_m.material, _m.calidad() as MaterialItem.Calidad)
	queue_redraw()


# Fraccion de la tarea que llegaste a COMPLETAR (0..1): la excelia parcial (ver Game.excelia.ganar_recoleccion).
func progreso_frac() -> float:
	return _m.progreso_frac()


# EL MEDIDOR, al lado del personaje (ver MedidorFaena para el estilo comun): el carril vertical con la
# raya de corte y sus dos franjas (el nucleo del corte limpio en verde vivo, el borde del sucio mas
# apagado), y el marcador que BAJA de una pasada. Debajo, los tallos (azul) y el destrozo (rojo).
const VERDE_VIVO := Color(0.62, 0.95, 0.42)
const VERDE_BORDE := Color(0.42, 0.66, 0.30, 0.65)

func _draw() -> void:
	var w: float = size.x
	MedidorFaena.panel(self, Rect2(Vector2.ZERO, size))
	var nombre: String = _m.material.nombre if _m.material != null else "Planta"
	MedidorFaena.texto(self, 25.0, 4.0, w - 8.0, nombre, 16)

	var cr: Rect2 = MedidorFaena.CARRIL
	MedidorFaena.carril(self, cr)
	if _state == RUNNING:
		var yb: float = cr.position.y + (_m.linea - _m.borde) * cr.size.y
		MedidorFaena.zona(self, Rect2(cr.position.x, yb, cr.size.x, 2.0 * _m.borde * cr.size.y), VERDE_BORDE)
		var yn: float = cr.position.y + (_m.linea - _m.nucleo) * cr.size.y
		MedidorFaena.zona(self, Rect2(cr.position.x, yn, cr.size.x, 2.0 * _m.nucleo * cr.size.y), VERDE_VIVO)
		# La raya de corte, fina, en el centro exacto.
		var yl: float = cr.position.y + _m.linea * cr.size.y
		draw_rect(Rect2(roundf(cr.position.x), roundf(yl / 2.0) * 2.0 - 1.0, roundf(cr.size.x), 2.0), Color(1, 1, 1, 0.55))
		# El marcador: la hoja de la hoz que baja por el tallo, sobresaliendo del carril.
		var ym: float = cr.position.y + _m.marker * cr.size.y
		MedidorFaena.marcador(self, cr, ym)

	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS, _m.cortes, _m.corte_actual, MedidorFaena.AZUL)
	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS_2, _Modelo.DESTROZO_ROTO, _m.destrozo, MedidorFaena.ROJO)

	var estado: String
	var col: Color = MedidorFaena.TEXTO_SUAVE
	if _state == READY:
		estado = "[Espacio]: empezar"
	elif _state == RUNNING:
		estado = _ultimo if _ultimo_t > 0.0 else "Pulsa en la raya"
		if _ultimo_t > 0.0:
			col = MedidorFaena.TEXTO
	else:
		estado = "Hecha jirones" if _result.se_pierde() else _result.calidad_texto()
		col = MedidorFaena.ROJO if _result.se_pierde() else MedidorFaena.AMBAR
	MedidorFaena.texto(self, MedidorFaena.Y_ESTADO, 4.0, w - 8.0, estado, 16, col)
