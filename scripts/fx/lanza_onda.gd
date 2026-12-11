# ============================================================
#  LA LANZA CON ONDAS (11/12; Venablo de tormenta, memoria arboles-magia-venablo). Referencia del jefe: un nucleo amarillo con
#  su estela y, alrededor, ondas BLANCAS en media luna (como el estampido de algo que rompe el aire) que se quedan atras, se
#  abren y se deshacen en trozos. Sin circulo en el suelo (el jefe: "y el circulo amarillo porque?").
#  Vale para la normal (desde el frente, de la mano al objetivo) y para la Lanza del cielo (de arriba a su cuerpo).
#  crear(padre, desde, hasta, ...): vuela de 'desde' a 'hasta' (coordenadas del padre) y revienta alli en ondas.
#  Pixel (CapaPixel grueso), tonos MACIZOS, lo que se acaba se ROMPE en trozos y encoge.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const V := 560.0              # px/s
const T_REVIENTA := 0.45
# LA LANZA DEL CIELO (magia_aire, modo RAYO_CIELO): su forma lleva este radio (la marca que viaja a los espejos con el
# suelo), cae desde ALTO_CIELO y tarda T_CIELO en clavarse (ahi llega el golpe).
const RADIO_CIELO := 9.0
const ALTO_CIELO := 170.0
const T_CIELO := ALTO_CIELO / V
const AMARILLO := Color(0.98, 0.85, 0.2)
const AMBAR := Color(0.92, 0.62, 0.1)
const CLARO := Color(1.0, 0.97, 0.55)
const BLANCO := Color(1.0, 1.0, 0.97)

var _dir := Vector2.RIGHT
var _largo: float = 0.0
var _t: float = 0.0
var _semilla: int = 0


static func crear(padre: Node, desde: Vector2, hasta: Vector2, semilla: int, espera: float = 0.0) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/lanza_onda.gd").new()
	e._dir = (hasta - desde).normalized() if hasta != desde else Vector2.RIGHT
	e._largo = desde.distance_to(hasta)
	e._t = -maxf(espera, 0.0)
	e._semilla = hash(semilla)
	e.position = desde
	e.z_as_relative = false
	e.z_index = Game.Z_PERSONAJES + 2
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	return e


func _t_llega() -> float:
	return _largo / V


func _process(delta: float) -> void:
	_t += delta
	if _t >= _t_llega() + T_REVIENTA:
		queue_free()
		return
	if _t >= 0.0:
		queue_redraw()


func _draw() -> void:
	var tl: float = _t_llega()
	var cabeza: Vector2 = _dir * minf(_t, tl) * V
	pintar(self, cabeza, _dir, _t, _semilla, -1.0 if _t < tl else (_t - tl) / T_REVIENTA)


# EL DIBUJO, suelto para quien pinte en su propio lienzo (la jabalina de magia_aire, la Lanza del cielo): 'cabeza' = la
# punta; k < 0 = volando; 0..1 = reventando alli.
static func pintar(ci: CanvasItem, cabeza: Vector2, dir: Vector2, t: float, semilla: int, k: float) -> void:
	# (11/12, el jefe: "que la onda sonica no se quede detras, viaja con el proyectil, como la foto"; luego "mas repartido a
	# traves de la lanza") tres medias lunas, la pequeña en la punta y las grandes detras, a lo largo del asta.
	if k < 0.0:
		for j in 3:
			var tiembla: float = fmod(t + j * 0.05, 0.15) / 0.15 * 0.35
			_onda(ci, dir, semilla, cabeza + dir * (5.0 - j * 14.0 - (10.0 + j * 5.0) * 0.28), tiembla, 10.0 + j * 5.0, j * 10 + int(t / 0.05))
		_nucleo(ci, dir, t, semilla, cabeza, 1.0)
		return
	# Al llegar: tres ondas grandes que se abren hacia delante y el nucleo que se deshace en chispas.
	for j in 3:
		var kj: float = k * 1.15 - j * 0.12
		if kj > 0.0 and kj < 1.0:
			_onda(ci, dir, semilla, cabeza + dir * (5.0 - j * 14.0 - (12.0 + j * 6.0) * 0.28), kj, 12.0 + j * 6.0, 100 + j)
	_nucleo(ci, dir, t, semilla, cabeza, 1.0 - k)
	if k < 0.6:
		var r := RandomNumberGenerator.new()
		r.seed = semilla + 7
		for j in 6:
			var d: Vector2 = Vector2.from_angle(r.randf() * TAU)
			var q: Vector2 = cabeza + d * (4.0 + 18.0 * k / 0.6) * r.randf_range(0.6, 1.0)
			ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(2, 2)), BLANCO if j % 2 == 0 else AMARILLO)


# El nucleo: una gota amarilla con cola larga dentada y punta blanca. 'k' encoge.
static func _nucleo(ci: CanvasItem, dir: Vector2, t: float, semilla: int, p: Vector2, k: float) -> void:
	if k <= 0.05:
		return
	var nor: Vector2 = dir.orthogonal()
	var r := RandomNumberGenerator.new()
	r.seed = semilla + int(t / 0.04)
	var cola: float = 38.0 * k
	# La estela: tiras dentadas detras, la de fuera ambar, la de dentro amarilla.
	var fuera := PackedVector2Array([p + nor * 4.0 * k])
	var dentro := PackedVector2Array()
	for i in range(1, 6):
		var f: float = i / 5.0
		fuera.append(p - dir * cola * f + nor * (4.0 * (1.0 - f) * k + r.randf_range(-1.0, 1.5)))
	for i in range(5, 0, -1):
		var f: float = i / 5.0
		fuera.append(p - dir * cola * f - nor * (4.0 * (1.0 - f) * k + r.randf_range(-1.0, 1.5)))
	fuera.append(p - nor * 4.0 * k)
	ci.draw_colored_polygon(fuera, AMBAR)
	for i in 4:
		var f: float = i / 3.0
		dentro.append(p - dir * cola * 0.75 * f + nor * r.randf_range(-1.0, 1.0))
	ci.draw_polyline(dentro, AMARILLO, 3.0 * k + 0.5)
	ci.draw_circle(p, 4.5 * k, AMARILLO)
	ci.draw_circle(p + dir * 1.0, 2.5 * k, BLANCO)
	# Hilos sueltos de la estela (como la referencia).
	for j in 3:
		var a: Vector2 = p - dir * cola * (0.9 + 0.25 * j) + nor * r.randf_range(-3, 3)
		ci.draw_line(a, a - dir * 3.0, CLARO, 1.0)


# Una onda: media luna blanca alrededor de 'c', abombada hacia delante y abierta hacia atras (")" si va a la derecha), que crece con la edad y se
# rompe en trozos (cada vez falta mas arco).
static func _onda(ci: CanvasItem, dir: Vector2, semilla: int, c: Vector2, edad: float, tam: float, sal: int) -> void:
	var nor: Vector2 = dir.orthogonal()
	var r := RandomNumberGenerator.new()
	r.seed = semilla + sal * 131
	var alto_o: float = tam * (0.7 + 0.8 * edad)
	var hondo: float = alto_o * 0.4
	var trozos: int = 12
	var grueso: float = 1.6 * (1.0 - edad) + 0.8
	var quita: float = edad * edad * 0.9   # lo que se rompe
	for i in trozos:
		if r.randf() < quita:
			continue
		var a0: float = lerpf(-1.3, 1.3, float(i) / trozos)
		var a1: float = lerpf(-1.3, 1.3, float(i + 1) / trozos)
		var p0: Vector2 = c + dir * hondo * cos(a0) + nor * alto_o * sin(a0) + dir * edad * 6.0
		var p1: Vector2 = c + dir * hondo * cos(a1) + nor * alto_o * sin(a1) + dir * edad * 6.0
		ci.draw_line(p0, p0.lerp(p1, 1.0 - quita * 0.6), BLANCO, grueso)
