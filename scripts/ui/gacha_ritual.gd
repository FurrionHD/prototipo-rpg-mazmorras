# ============================================================
#  gacha_ritual.gd  --  LA ANIMACION PREVIA de la Meditacion, EN PIXEL ART (09/12, el jefe: "primera persona hacia la
#  libreria y ver como sale de la estanteria, se gira y se abre como ahora pero en pixel art"; "cuando va a por el libro
#  ya esta el hueco vacio de base"). La de antes (el maestro andando hasta la estanteria, en vector) esta en git.
#
#  LAS FASES (miras la estanteria de frente, a pantalla entera):
#    1. QUIETO   la estanteria con el tomo en su sitio; una chispa en su lomo dice cual es
#    2. SALE     el tomo se separa hacia ti y AHORA se ve el hueco
#    3. GIRA     la estanteria se apaga a escalones y el tomo viene al medio girando: lomo, tres cuartos, tapa
#    4. ZOOM     la tapa de cerca, se abre y se queda abierto
#    5. BRILLO   pasan las paginas y la luz (ui/brillo_pixel.gd) sube de blanco de vela al COLOR que le pasan, a
#                escalones, con estrellas; el fogonazo final, a escalones, tapa el corte con las cartas
#
#  TODO EN PIXEL: los dibujos salen de tools/arte_gacha_libros.py --hornear (assets/sprites/gacha_libros), en una escena
#  de ARTE_W x ARTE_H px de arte ampliada por un ENTERO; las posiciones se redondean a px de arte.
#
#  EL COLOR NO SE DECIDE AQUI (como antes): se lo pasa quien la lanza (meditar.gd), ya resuelto, con el sonido del brillo
#  y el remate. SE SALTA CON UN CLIC, entero. El visor (tools/visores/dev_ritual.tscn) la pone en bucle con plantar().
# ============================================================
extends Control

const _Brillo := preload("res://scripts/ui/brillo_pixel.gd")
const RUTA := "res://assets/sprites/gacha_libros/"
const ARTE_W := 320
const ARTE_H := 180

# --- LOS TIEMPOS (s); suman 5 ---
const T_QUIETO := 0.7
const T_SALE := 0.8
const T_GIRA := 0.9
const T_ZOOM := 1.0
const T_BRILLO := 1.6
const T_FOGONAZO := 0.45   # los ultimos del brillo

# Donde esta el tomo en la estanteria (tools/arte_gacha_libros.py los imprime al hornear).
const TOMO := Rect2i(150, 104, 9, 29)
const CENTRO := Vector2i(160, 90)
const BAJA := 14.0   # cuanto baja el lomo al venirse hacia ti (px de arte)
# Cuantos dibujos tiene cada paso (tools/arte_gacha_libros_pasos.py, N_*): uno por fotograma, no dos por fase.
const N := {"sale": 8, "gira": 10, "cerca": 8, "abre": 10, "pasa": 8}
const CERCA := 0.45      # la parte del ZOOM en que se acerca (el resto, se abre)
const ABRE_DESVIO := 32.0  # la tapa cerrada esta a la derecha del lomo: se corre al medio segun se abre
const PASA := 0.45       # cada hoja: 2/3 pasando, 1/3 quieto

const LUZ_VELA := Color(1.0, 0.94, 0.80)
const AURA := Vector2i(200, 160)   # el lienzo de la luz, en px de arte, centrado en el tomo

var _color: Color = Color.WHITE
var _al_acabar: Callable = Callable()
var _sfx_brillo: String = ""
var _mus_final: String = ""
var _t: float = 0.0
var _hito: int = 0
var _acabado: bool = false
var _tapados: Array = []
var _tex: Dictionary = {}
var _aura: Image
var _tex_aura: ImageTexture


func montar(padre: Control, color: Color, al_acabar: Callable,
		sfx_brillo: String = "", mus_final: String = "") -> void:
	_color = color
	_al_acabar = al_acabar
	_sfx_brillo = sfx_brillo
	_mus_final = mus_final
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Se come los clics: sin esto se podia volver a pulsar "Meditar" a traves de la animacion (2.000 monedas mas).
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2600   # por encima de los muñecos del menu (dibujan con z absoluto hasta 2051)
	process_mode = Node.PROCESS_MODE_ALWAYS
	gui_input.connect(_pulsado)
	for k in ["estanteria", "estanteria_hueco", "abierto"]:
		_tex[k] = load(RUTA + k + ".png")
	for paso in N:
		for i in N[paso]:
			_tex["%s_%d" % [paso, i]] = load(RUTA + "%s_%d.png" % [paso, i])
	_aura = Image.create(AURA.x, AURA.y, false, Image.FORMAT_RGBA8)
	_tex_aura = ImageTexture.create_from_image(_aura)
	padre.add_child(self)
	set_process(true)


# Esconde los Controles que traigan muñecos dentro (dibujan con z absoluto y se colarian por delante).
func tapar(quien: Array) -> void:
	for c in quien:
		if c != null and is_instance_valid(c) and c.visible:
			c.visible = false
			_tapados.append(c)


func _exit_tree() -> void:
	for c in _tapados:
		if c != null and is_instance_valid(c):
			c.visible = true
	_tapados.clear()


func duracion() -> float:
	return T_QUIETO + T_SALE + T_GIRA + T_ZOOM + T_BRILLO


func reloj() -> float:
	return _t


# CLAVA EL RELOJ (el visor): con su sonido, que la mitad del ritmo es el sonido.
func plantar(t: float) -> void:
	_t = clampf(t, 0.0, duracion())
	_sonar_si_toca()
	queue_redraw()


func saltar() -> void:
	_terminar()


func _process(delta: float) -> void:
	_t += delta
	_sonar_si_toca()
	queue_redraw()
	if _t >= duracion():
		_terminar()


# La estanteria y los pasos al empezar; las paginas al venirse encima; el brillo y el remate al virar el color.
# Colgado de _t (no de tiempos propios): en el visor a otra velocidad el sonido sigue a lo que se ve.
func _sonar_si_toca() -> void:
	if _hito == 0:
		_hito = 1
		Sonido.ui("gacha_estante")
	if _hito == 1 and _t >= _ini(3):
		_hito = 2
		Sonido.ui("gacha_paginas")
	if _hito == 2 and _t >= _ini(4):
		_hito = 3
		if _sfx_brillo != "":
			Sonido.ui(_sfx_brillo)
		if _mus_final != "":
			Musica.remate(_mus_final)


func _pulsado(e: InputEvent) -> void:
	# Solo el boton PULSADO: un clic manda dos eventos y con los dos se saltaria ademas la primera carta.
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		get_viewport().set_input_as_handled()
		_terminar()


func _terminar() -> void:
	if _acabado:   # una sola vez (el clic y el reloj en el mismo fotograma)
		return
	_acabado = true
	set_process(false)
	if _al_acabar.is_valid():
		_al_acabar.call_deferred()   # diferido: quien escucha destruye esta capa


# ============================================================
#  EL DIBUJO
# ============================================================
# Cuando empieza la fase f (0 quieto, 1 sale, 2 gira, 3 zoom, 4 brillo).
func _ini(f: int) -> float:
	return [0.0, T_QUIETO, T_QUIETO + T_SALE, T_QUIETO + T_SALE + T_GIRA, T_QUIETO + T_SALE + T_GIRA + T_ZOOM][f]


# 0..1 dentro de la fase f.
func _u(f: int, largo: float) -> float:
	return clampf((_t - _ini(f)) / largo, 0.0, 1.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.05), true)
	var esc: float = maxf(1.0, floorf(minf(size.x / ARTE_W, size.y / ARTE_H)))
	var o: Vector2 = ((size - Vector2(ARTE_W, ARTE_H) * esc) * 0.5).round()
	# LA ESTANTERIA: con el tomo hasta que sale; despues, con su hueco. Se apaga a escalones al girar.
	var apaga: float = 1.0
	if _t >= _ini(2):
		apaga = [1.0, 0.72, 0.5, 0.42][mini(int(_u(2, T_GIRA) * 4.0), 3)]
	var est: Texture2D = _tex["estanteria"] if _t < _ini(1) else _tex["estanteria_hueco"]
	draw_texture_rect(est, Rect2(o, Vector2(ARTE_W, ARTE_H) * esc), false, Color(apaga, apaga, apaga))
	if _t < _ini(1):
		_chispa(o, esc)
		return
	# LA LUZ, detras del tomo (fase 4)
	if _t >= _ini(4):
		_luz(o, esc)
	# EL TOMO: un dibujo por paso y su sitio en cada fotograma (redondeado a px de arte)
	var pieza: String
	var c: Vector2   # el centro del dibujo
	var desde := Vector2(TOMO.position) + Vector2(TOMO.size) * 0.5
	if _t < _ini(2):
		var u: float = _u(1, T_SALE)
		pieza = _paso("sale", u)
		c = desde + Vector2(0.0, BAJA * u)
	elif _t < _ini(3):
		var u: float = _u(2, T_GIRA)
		pieza = _paso("gira", u)
		c = (desde + Vector2(0.0, BAJA)).lerp(Vector2(CENTRO), 1.0 - pow(1.0 - u, 2.0))
	elif _t < _ini(4):
		var u2: float = _u(3, T_ZOOM)
		c = Vector2(CENTRO)
		if u2 < CERCA:
			pieza = _paso("cerca", u2 / CERCA)
		else:
			var ua: float = (u2 - CERCA) / (1.0 - CERCA)
			pieza = _paso("abre", ua)
			c.x -= ABRE_DESVIO * (1.0 - smoothstep(0.0, 1.0, ua))
	else:
		var h: float = fposmod((_t - _ini(4)) / PASA, 1.0)
		pieza = _paso("pasa", h / 0.667) if h < 0.667 else "abierto"
		c = Vector2(CENTRO)
	var sitio: Vector2 = c - Vector2(_tex[pieza].get_size()) * 0.5
	var tex: Texture2D = _tex[pieza]
	draw_texture_rect(tex, Rect2(o + sitio.round() * esc, tex.get_size() * esc), false)
	# EL FOGONAZO, a escalones, tapa el corte con las cartas
	var f: float = _t - (duracion() - T_FOGONAZO)
	if f > 0.0:
		var col: Color = _color_luz()
		col.a = [0.25, 0.5, 0.75, 1.0][mini(int(f / T_FOGONAZO * 4.0), 3)]
		draw_rect(Rect2(Vector2.ZERO, size), col, true)


# La chispa que dice cual es el tomo: una estrella que se enciende y se apaga sobre su lomo.
func _chispa(o: Vector2, esc: float) -> void:
	var u: float = _t / T_QUIETO
	if u < 0.35:
		return
	_aura.fill(Color(0, 0, 0, 0))
	var brazo: int = [1, 2, 3, 2, 1][mini(int((u - 0.35) / 0.65 * 5.0), 4)]
	var c := Vector2i(AURA.x / 2, AURA.y / 2)
	_Brillo.estrella(_aura, c, brazo, LUZ_VELA)
	_tex_aura.update(_aura)
	var donde := Vector2(TOMO.position + Vector2i(TOMO.size.x / 2, 6)) - Vector2(c)
	draw_texture_rect(_tex_aura, Rect2(o + donde * esc, Vector2(AURA) * esc), false)


# El color de la luz: blanco de vela y sube al de la tirada a escalones (cuatro, como el saco de las ruinas).
func _color_luz() -> Color:
	var u: float = _u(4, T_BRILLO - T_FOGONAZO)
	return LUZ_VELA.lerp(_color, [0.0, 0.34, 0.67, 1.0][mini(int(u * 4.0), 3)])


func _luz(o: Vector2, esc: float) -> void:
	var u: float = _u(4, T_BRILLO)
	var paso: float = fposmod((_t - _ini(4)) / ((T_BRILLO - T_FOGONAZO) / 4.0), 1.0)
	var golpe: float = maxf(0.0, 1.0 - paso * 3.0)
	_aura.fill(Color(0, 0, 0, 0))
	var c := Vector2(AURA) * 0.5
	var col: Color = _color_luz()
	var radio: float = 40.0 + u * 36.0 + golpe * 6.0
	_Brillo.aura(_aura, c, radio, 0.55 + u * 0.5 + golpe * 0.25, col, _t * 0.9, 12, radio * 1.4)
	if paso < 0.4:   # las estrellas de cada escalon
		var j: int = int((_t - _ini(4)) / ((T_BRILLO - T_FOGONAZO) / 4.0))
		for k in 4:
			var ang: float = float(j) * 2.1 + float(k) * TAU / 4.0
			var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * (52.0 + float((j + k) % 3) * 8.0)
			_Brillo.estrella(_aura, Vector2i(p.floor()), 1 + int((0.4 - paso) * 7.5), col)
	_tex_aura.update(_aura)
	var donde := Vector2(CENTRO) - c
	draw_texture_rect(_tex_aura, Rect2(o + donde.round() * esc, Vector2(AURA) * esc), false)


# El dibujo del paso que toca en u (0..1).
func _paso(paso: String, u: float) -> String:
	return "%s_%d" % [paso, clampi(int(u * N[paso]), 0, N[paso] - 1)]
