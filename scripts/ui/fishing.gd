# ============================================================
#  fishing.gd
#  Minijuego de PESCA (caña -> RESISTENCIA). El de aguantar, no el de acertar.
#
#  QUIEN MUEVE QUE: tu manejas la LINEA BLANCA (el hilo), y el PEZ arrastra el TRAMO VERDE. No al
#  reves. Es lo que se ve desde fuera: el pez tira y tu persigues, no le pintas una caja encima.
#
#  MANTIENES ESPACIO: tu linea SUBE. SUELTAS: BAJA. Con inercia, no con velocidad plana — la linea
#  acelera mientras pulsas y frena al soltar, y esa demora es todo el juego: la mano se te adelanta
#  o se te queda corta y hay que corregir antes, no cuando ya ha pasado.
#  El TRAMO VERDE se mueve arriba y abajo por su cuenta (lo lleva el pez). Mientras tu linea esta
#  DENTRO del tramo, la barra de TENSION sube; mientras esta fuera, baja.
#    Tension llena  -> lo tienes.
#    Tension vacia  -> se suelta y se va.
#  No hay reloj: la pelea dura lo que dure. Un pez facil se saca en unos segundos y uno grande te
#  tiene un rato con el pulso apretado, que es de donde sale la RESISTENCIA.
#
#  Y LO QUE NO HACE, que es lo importante: NO tapa el mundo. Los otros tres minijuegos abren una
#  pantalla a pantalla completa y esconden la mazmorra (Game.recolectar.esconder_mundo); este se pega a un
#  lado y deja ver el agua, el hilo y al pez forcejeando. Ver Game.recolectar.start_pesca.
#
#  Se crea por codigo (sin .tscn), como sus tres hermanos.
# ============================================================

extends Control

signal pesca_finished(logrado: bool, progreso: float)

enum { READY, RUNNING, FINISHED }

# (07/12) LA LOGICA ES DEL MODELO (scripts/core/faena/modelo_pesca.gd), a pasos fijos y con la semilla de quien manda: asi
# la sala la puede REPETIR con mis pulsaciones. Aqui solo se dibuja y se le pasa la tecla en cada paso.
const _Modelo := preload("res://scripts/core/faena/modelo_pesca.gd")
const _Pasos := preload("res://scripts/core/faena/pasos_pantalla.gd")

var _m = _Modelo.new()
var _reloj = _Pasos.new(_m)
var _cm: float = 0.0
var _state: int = READY
var _press_was: bool = false


func setup(data: MaterialData, cm: float, prm: Dictionary, semilla: int) -> void:
	_cm = cm
	_m.setup(data, prm, semilla)


# Las pulsaciones de esta partida (para que la sala la repita).
func cambios() -> Array:
	return _reloj.cambios.duplicate()


func _ready() -> void:
	# A UN LADO, no a pantalla completa: el mundo tiene que seguir viendose. Es LA diferencia con
	# mining/harvest/talado, que se ponen en PRESET_FULL_RECT y pintan el fondo entero de negro.
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
	custom_minimum_size = Vector2(ANCHO, ALTO)
	size = Vector2(ANCHO, ALTO)
	position = Vector2(position.x - ANCHO - MARGEN, position.y - ALTO * 0.5)
	if Tactil.activo:
		# La zona de toque va en la CAPA, no aqui dentro: este panel ocupa una franja estrecha del
		# lado derecho y hay que poder aguantar el sedal tocando en cualquier sitio. Aqui NO hay boton
		# de salir a proposito: en la lucha ya estas con el pez cogido y eso se gana o se pierde.
		_pad = _TOUCH_PAD.new()
		get_parent().add_child(_pad)


func _exit_tree() -> void:
	# La capa la libera Game, pero el pad es hijo de ella y no mio: si no lo recojo yo, sobrevive a
	# la barra en los caminos que reusan la capa.
	if is_instance_valid(_pad):
		_pad.queue_free()
		_pad = null

const ANCHO := 150.0
const ALTO := 300.0
const MARGEN := 40.0

const _TOUCH_PAD := preload("res://scripts/ui/touch_pad.gd")
var _pad: Control = null


func _process(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(&"recolectar")

	if _state == FINISHED:
		# Se sale con una pulsacion NUEVA, no con la que acabo de sacar el pez.
		if pressed and not _press_was:
			pesca_finished.emit(_m.logrado, progreso_frac())
			queue_free()
		_press_was = pressed
		return

	# Arranca al SOLTAR el ESPACIO con el que clavaste el tiron: si arrancase al pulsar, ese mismo
	# espacio ya estaria empujando el tramo hacia arriba antes de que hayas visto la barra.
	if _state == READY:
		if _press_was and not pressed:
			_state = RUNNING
		_press_was = pressed
		queue_redraw()
		return

	_reloj.avanzar(delta, pressed)
	if _m.acabado:
		_state = FINISHED

	_press_was = pressed
	queue_redraw()


# Lo que llegaste a hacer, 0..1. Paga la excelia aunque el pez se escape (mismo criterio que los
# otros tres minijuegos, ver Game.excelia.ganar_recoleccion): pelear diez segundos y perderlo entrena;
# soltar la caña a la primera, no.
func progreso_frac() -> float:
	return _m.progreso_frac()


func _draw() -> void:
	# El marco de las faenas (MedidorFaena): hierro en pixel con el fondo SEMITRANSPARENTE, que por detras se tiene que
	# seguir viendo el charco.
	MedidorFaena.panel(self, Rect2(Vector2.ZERO, size))

	var bx: float = 26.0
	var bw: float = 46.0
	var by: float = 34.0
	var bh: float = size.y - 64.0

	# La barra: el agua vista de canto.
	var barra := Rect2(bx, by, bw, bh)
	MedidorFaena.carril(self, barra, Color(0.10, 0.17, 0.26))

	# EL TRAMO DEL PEZ. Verde cuando tienes la linea dentro, ambar cuando se te escapa: el color es
	# el unico aviso que puedes leer sin apartar la vista de la barra.
	var th: float = bh * _m.alto_tramo
	var ty: float = by + bh * (1.0 - _m.pez_y) - th * 0.5
	var tramo := Rect2(bx, ty, bw, th).intersection(barra)
	MedidorFaena.zona(self, tramo, Color(0.30, 0.66, 0.36) if _m.dentro else Color(0.70, 0.54, 0.20))

	# EL PEZ dentro de su tramo: el mismo rectangulo alargado que ves en el agua, de canto. Va del
	# color del pez para que se lea de que bicho es la pelea.
	var pw: float = bw * 0.55
	var ph: float = 9.0
	var py: float = by + bh * (1.0 - _m.pez_y) - ph * 0.5
	var col_pez: Color = _m.material.color if _m.material != null else Color(0.8, 0.8, 0.8)
	var rp := Rect2((Vector2(bx + (bw - pw) * 0.5, py) / 2.0).round() * 2.0, Vector2(roundf(pw / 2.0) * 2.0, 10.0))
	draw_rect(rp.grow(2.0), MedidorFaena.CONTORNO)
	draw_rect(rp, col_pez)
	draw_rect(Rect2(rp.position, Vector2(rp.size.x, 2.0)), col_pez.lightened(0.4))
	draw_rect(Rect2(rp.position + Vector2(0, rp.size.y - 2.0), Vector2(rp.size.x, 2.0)), col_pez.darkened(0.35))
	draw_rect(Rect2(rp.position + Vector2(rp.size.x - 6.0, 2.0), Vector2(2.0, 2.0)), MedidorFaena.CONTORNO)   # el ojo

	# TU LINEA: el hilo. Blanca, fina y de lado a lado de la barra, para que se distinga de un
	# vistazo del tramo (que es una banda de color) — es lo unico que mueves tu.
	MedidorFaena.marcador(self, barra, by + bh * (1.0 - _m.y))

	# TENSION, en su propia barra al lado. Se llena de abajo a arriba, como la de tu tramo: dos
	# barras que se leen al reves serian una trampa de lectura.
	var tx: float = bx + bw + 12.0
	var tw: float = 16.0
	MedidorFaena.carril(self, Rect2(tx, by, tw, bh), Color(0.22, 0.20, 0.19))
	var lleno: float = bh * _m.tension
	# Rojo cuando esta a punto de romperse: el jugador tiene que notar el peligro sin contar pixeles.
	var col: Color = Color(0.85, 0.25, 0.20) if _m.tension < 0.22 else Color(0.40, 0.75, 0.95)
	MedidorFaena.zona(self, Rect2(tx, by + bh - lleno, tw, lleno), col)

	var nombre: String = _m.material.nombre if _m.material != null else "algo"
	MedidorFaena.texto(self, 25.0, 8.0, size.x - 16.0, nombre, 16)
	var estado: String = "Suelta para empezar" if _state == READY else ("Mantén [Espacio]" if _state == RUNNING
		else ("¡LO TIENES!" if _m.logrado else "Se ha soltado"))
	var col_e: Color = MedidorFaena.TEXTO
	if _state != READY and _state != RUNNING:
		col_e = MedidorFaena.AMBAR if _m.logrado else MedidorFaena.ROJO
	MedidorFaena.texto(self, size.y - 14.0, 8.0, size.x - 16.0, estado, 16, col_e)
