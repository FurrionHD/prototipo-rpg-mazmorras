# ============================================================
#  talado.gd
#  Minijuego de TALADO (enredadera -> hacha -> AGILIDAD). Los otros dos van de PUNTERIA:
#  en el cristal persigues un marcador, en la veta cargas y sueltas. Aqui va de COMPAS.
#
#  El tronco es un punto FIJO en el centro de la banda. Lo que se mueve es la VENTANA, que
#  da vueltas: entra por la izquierda, cruza el tronco y sale por la derecha. Cada vuelta es
#  un TIEMPO del compas, y en cada tiempo tienes que dar UN hachazo:
#    - ESPACIO con la ventana ENCIMA del tronco -> hachazo limpio (+1) y el ritmo ACELERA.
#    - ESPACIO fuera (te adelantas o te retrasas) -> pierdes el compas: +1 astilla.
#    - Dejar pasar la ventana SIN pulsar -> tambien pierdes el compas: +1 astilla.
#  Y cada astilla ENCOGE la ventana: fallar no solo te penaliza, te deja el siguiente tiempo
#  mas dificil. Es una bola de nieve, y de ahi sale la tension.
#
#  A las 3 astillas el tronco se raja y no sacas nada. Un solo hachazo por tiempo: machacar
#  espacio no sirve de nada (el primer toque resuelve el tiempo, acierte o falle).
#
#  La AGILIDAD ensancha la ventana y frena el compas. Se crea por codigo (sin .tscn).
#
#  YA NO ES UNA PANTALLA: es un MEDIDOR vertical que va al lado del personaje mientras se le ve talar
#  en el mapa (ver scripts/world/faena.gd). La franja BAJA por el carril y la raya del tronco esta a
#  media altura; la mecanica de arriba es la misma, solo girada.
# ============================================================

extends Control

signal talado_finished(item: MaterialItem, progreso: float)
# Para la FAENA: cada hachazo que se da (limpio o a destiempo). Dejar pasar la franja sin pulsar NO
# lo emite: ahi no se ha dado ningun golpe, solo se ha perdido el compas.
enum Golpe { FALLO, LIMPIO }
signal golpe(tipo: int)

enum { READY, RUNNING, FINISHED }

# (07/12) LA LOGICA ES DEL MODELO (modelo_tala.gd), a pasos fijos y con la semilla de quien manda: asi la sala la puede
# REPETIR con mis pulsaciones. Aqui solo se dibuja y se le pasa la tecla en cada paso (pasos_pantalla.gd).
const _Modelo := preload("res://scripts/core/faena/modelo_tala.gd")
const _Pasos := preload("res://scripts/core/faena/pasos_pantalla.gd")
const TEXTOS := ["A destiempo", "¡Limpio!", "Se te va el compás"]   # lo que pone cada tipo de golpe del modelo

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
	talado_finished.emit(_result if _state == FINISHED else null, progreso_frac())
	queue_free()


func _process(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(&"recolectar")
	var edge: bool = pressed and not _press_was
	_press_was = pressed
	_ultimo_t = maxf(0.0, _ultimo_t - delta)
	if _state == FINISHED:
		if edge:
			talado_finished.emit(_result, progreso_frac())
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
# raya del _Modelo.TRONCO a media altura y la franja que BAJA por el. Debajo, los hachazos (azul) y las astillas
# (rojo), y una linea de estado.
func _draw() -> void:
	var w: float = size.x
	MedidorFaena.panel(self, Rect2(Vector2.ZERO, size))
	var nombre: String = _m.material.nombre if _m.material != null else "Madera"
	MedidorFaena.texto(self, 25.0, 4.0, w - 8.0, nombre, 16)

	var cr: Rect2 = MedidorFaena.CARRIL
	MedidorFaena.carril(self, cr)
	if _state == RUNNING:
		# La VENTANA, recortada al carril: entra por arriba y sale por abajo.
		var y0: float = cr.position.y + maxf(_m.pos, 0.0) * cr.size.y
		var y1: float = cr.position.y + minf(_m.pos + _m.ancho, 1.0) * cr.size.y
		if y1 > y0:
			MedidorFaena.zona(self, Rect2(cr.position.x, y0, cr.size.x, y1 - y0), MedidorFaena.AMBAR)
	# El _Modelo.TRONCO: fijo, a media altura. Se dibuja SIEMPRE (es la referencia), sobresaliendo del carril.
	var ty: float = cr.position.y + _Modelo.TRONCO * cr.size.y
	MedidorFaena.marcador(self, cr, ty)

	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS, _m.hachazos, _m.progreso, MedidorFaena.AZUL)
	MedidorFaena.marcas(self, w * 0.5, MedidorFaena.Y_MARCAS_2, _Modelo.ASTILLAS_ROTO, _m.astillas, MedidorFaena.ROJO)

	var estado: String
	var col: Color = MedidorFaena.TEXTO_SUAVE
	if _state == READY:
		estado = "[Espacio]: empezar"
	elif _state == RUNNING:
		estado = _ultimo if _ultimo_t > 0.0 else "Pulsa en la raya"
		if _ultimo_t > 0.0:
			col = MedidorFaena.TEXTO
	else:
		estado = "Se raja" if _result.se_pierde() else _result.calidad_texto()
		col = MedidorFaena.ROJO if _result.se_pierde() else MedidorFaena.AMBAR
	MedidorFaena.texto(self, MedidorFaena.Y_ESTADO, 4.0, w - 8.0, estado, 16, col)
