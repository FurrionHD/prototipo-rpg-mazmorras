# ============================================================
#  barra_basica.gd -- LA BARRA DE UNA BASICA EN EL ALTAR, EN PIXEL (18/12; antes una StyleBoxFlat redondeada que no era
#  del juego). La misma pinta que las del HUD (caja_pixel.gd): contorno casi negro con las esquinas cortadas, el fondo
#  oscuro y el relleno en tres bandas (claro arriba, oscuro abajo). Aqui van DOS rellenos en la misma barra: lo que habia
#  (ambar) y lo ganado (verde), por eso se dibuja a mano y no con la caja del HUD, que tiñe la barra entera.
#  Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const P := 2.0
const CONTORNO := Color(0.04, 0.04, 0.05)
const FONDO := Color(0.13, 0.13, 0.15)


# 'base' y 'total': de 0 a 1. De 0 a base va 'c_base'; de base a total, 'c_sube'.
static func pintar(ci: CanvasItem, r: Rect2, base: float, total: float, c_base: Color, c_sube: Color) -> void:
	r = Rect2(r.position.floor(), (r.size / P).floor() * P)
	# El contorno, sin las cuatro esquinas (las esquinas cortadas del marco pixel).
	ci.draw_rect(Rect2(r.position + Vector2(P, 0), Vector2(r.size.x - P * 2.0, r.size.y)), CONTORNO)
	ci.draw_rect(Rect2(r.position + Vector2(0, P), Vector2(r.size.x, r.size.y - P * 2.0)), CONTORNO)
	var d := Rect2(r.position + Vector2(P, P), r.size - Vector2(P, P) * 2.0)
	ci.draw_rect(d, FONDO)
	var w_base: float = floorf(d.size.x * clampf(base, 0.0, 1.0) / P) * P
	var w_tot: float = floorf(d.size.x * clampf(total, 0.0, 1.0) / P) * P
	if w_base > 0.0:
		_relleno(ci, Rect2(d.position, Vector2(w_base, d.size.y)), c_base)
	if w_tot > w_base:
		_relleno(ci, Rect2(d.position + Vector2(w_base, 0), Vector2(w_tot - w_base, d.size.y)), c_sube)


# Tres bandas: la de arriba mas clara, la de abajo mas oscura (como el RELLENO de caja_pixel).
static func _relleno(ci: CanvasItem, r: Rect2, c: Color) -> void:
	ci.draw_rect(r, c)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, P)), c.lightened(0.28))
	if r.size.y > P * 2.0:
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - P), Vector2(r.size.x, P)), c.darkened(0.3))


# LA ANIMACION (subir de nivel: se vacian; actualizar: crece lo ganado). Una detras de otra: la fila 'i' empieza ESCALON
# despues de la anterior. Va con el RELOJ DEL JUEGO (un tween), no con la hora de verdad: asi va a la par que la animacion
# de la subida (y que los videos con --write-movie). 'reloj' = segundos desde que empieza la primera; muy grande = quietas.
const ESCALON := 0.22
const DURA := 0.55
const QUIETAS := 1.0e9

static var reloj: float = QUIETAS
static var _tw: Tween = null


# Empieza dentro de 'retraso' s, en 'n' filas; 'redibujar' repinta las barras en cada paso. 'nodo' es quien lleva el tween.
static func animar(nodo: Node, retraso: float, n: int, redibujar: Callable) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	reloj = -retraso
	_tw = nodo.create_tween()
	_tw.tween_method(func(x: float) -> void:
		_poner(x)
		redibujar.call(), -retraso, total(n), retraso + total(n))


static func _poner(x: float) -> void:
	reloj = x


# De 0 (como estaba) a 1 (como queda), frenando al final.
static func k(i: int) -> float:
	var x: float = clampf((reloj - float(i) * ESCALON) / DURA, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


# Lo que tarda todo con 'n' filas.
static func total(n: int) -> float:
	return float(maxi(0, n - 1)) * ESCALON + DURA


# (18/12, el jefe: "algunos personajes no tendran nada de magia, asi que no siempre sonara al bajar todas las barras: que
# sea dependiendo de las barras que bajen") Un sonido por cada barra QUE BAJA, justo cuando empieza a vaciarse la suya
# (fila i: i * ESCALON tras 'retraso'). 'bajan' = una por fila, true si esa basica se vacia.
static func sonar(nodo: Node, retraso: float, bajan: Array, clave: String = "altar_barra") -> void:
	for i in bajan.size():
		if not bool(bajan[i]):
			continue
		var en: float = retraso + float(i) * ESCALON
		if en <= 0.0:
			Sonido.menus.pedir(clave)
		else:
			nodo.get_tree().create_timer(en, false).timeout.connect(func() -> void: Sonido.menus.pedir(clave))
