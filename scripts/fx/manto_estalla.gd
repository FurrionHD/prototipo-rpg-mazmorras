# ============================================================
# EL ESTALLIDO DE LOS MANTOS al acabarse (11/12; nodos_mantos.final, filo_final 6). Alrededor del portador, hasta RADIO.
# Dos versiones por elemento (la lamina tools/lamina_mantos):
#   FUEGO  1 Anillo de fuego (un aro de llamas que se abre por el suelo)   2 Llamarada (columnas de fuego que suben alrededor)
#   RAYO   1 Descarga (rayos del portador a cada enemigo de dentro)         2 Aro de rayo (un aro en zigzag que se abre)
#   AGUA   1 Ola (una ola con su espuma que se abre y empuja)              2 Geiser (un chorro que sube y cae en gotas)
#   LUZ    1 Mediodia (12/12, Manto aureo): columna de luz, rayos por el suelo, aro dorado y un destello en cada enemigo;
#          sin objetivos es el destello de RENACE (sobre el que se levanta)
# En la capa de pixel. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const RADIO := 60.0
const _TMedianoche = preload("res://scripts/fx/manto_medianoche.gd")   # (12/12) OSCURIDAD: Medianoche y Pacto
const DUR := 0.85
const K := 0.5   # el suelo achatado

var elem: int = Elementos.Elemento.FUEGO
var version: int = 1
var objetivos: Array = []   # puntos (relativos) de los enemigos de dentro: la Descarga va a ellos
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()


static func crear(padre: Node, sitio: Vector2, elem_: int, version_: int, objetivos_: Array = [], semilla: int = 0) -> Node2D:
	var n = load("res://scripts/fx/manto_estalla.gd").new()
	n.elem = elem_
	n.version = version_
	n.objetivos = objetivos_
	n.position = sitio
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES + 20
	n._rng.seed = semilla
	padre.add_child(n)
	CapaPixel.meter(n, true)
	return n


func _dur() -> float:
	if objetivos.is_empty() and elem == Elementos.Elemento.OSCURIDAD:
		return 1.6   # el Pacto
	return DUR_RENACE if elem == Elementos.Elemento.LUZ and objetivos.is_empty() else DUR


func _process(delta: float) -> void:
	_t += delta
	if _t >= _dur():
		if _lev_nodo != null and is_instance_valid(_lev_nodo):
			_lev_nodo.position.y = _lev_base
		if _detras != null and is_instance_valid(_detras):
			_detras.queue_free()
		if _alas != null and is_instance_valid(_alas):
			_alas.romper()
		queue_free()
		return
	queue_redraw()
	if _detras != null and is_instance_valid(_detras):
		_detras.queue_redraw()


func _tonos() -> Array:   # claro, medio, oscuro, brillo
	match elem:
		Elementos.Elemento.RAYO:
			return [Color(1.0, 0.97, 0.6), Color(0.95, 0.8, 0.2), Color(0.55, 0.45, 0.1), Color(0.85, 0.97, 1.0)]
		Elementos.Elemento.AGUA:
			return [Color(0.55, 0.85, 1.0), Color(0.2, 0.55, 0.85), Color(0.07, 0.25, 0.5), Color(0.95, 1.0, 1.0)]
		Elementos.Elemento.LUZ:
			return [Color(1.0, 0.98, 0.8), Color(1.0, 0.82, 0.35), Color(0.75, 0.5, 0.12), Color(1.0, 1.0, 1.0)]
	return [Color(1.0, 0.85, 0.35), Color(1.0, 0.5, 0.1), Color(0.7, 0.15, 0.05), Color(1.0, 0.97, 0.75)]


func _draw() -> void:
	var u: float = _t / _dur()
	var t: Array = _tonos()
	# el fogonazo en el portador, comun a todas
	if u < 0.3 and elem != Elementos.Elemento.LUZ and elem != Elementos.Elemento.OSCURIDAD:
		draw_circle(Vector2.ZERO, 6.0 + 26.0 * u, Color(t[3], 0.8 * (1.0 - u / 0.3)))
	match [elem, version]:
		[Elementos.Elemento.FUEGO, 1]: _anillo_fuego(u, t)
		[Elementos.Elemento.FUEGO, 2]: _llamarada(u, t)
		[Elementos.Elemento.RAYO, 1]: _descarga(u, t)
		[Elementos.Elemento.RAYO, 2]: _aro_rayo(u, t)
		[Elementos.Elemento.AGUA, 1]: _ola(u, t)
		[Elementos.Elemento.AGUA, 2]: _geiser(u, t)
		[Elementos.Elemento.LUZ, _]: _mediodia(u, t)
		[Elementos.Elemento.OSCURIDAD, _]: _TMedianoche.pintar(self, u, objetivos, RADIO, K, PECHO)


func _suelo(a: float, r: float) -> Vector2:
	return Vector2(cos(a) * r, sin(a) * r * K)


func _aro(r: float, col: Color, ancho: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		pts.append(_suelo(TAU * i / 40.0, r))
	draw_polyline(pts, col, ancho)


# FUEGO 1: un aro de llamas que se abre por el suelo hasta RADIO; las de delante, mas altas.
func _anillo_fuego(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 2.0))
	var vive: float = 1.0 - smoothstep(0.6, 1.0, u)
	if vive < 0.06:
		return
	_aro(r, Color(t[2], 0.5 * vive), 3.0)
	for i in 28:
		var a: float = TAU * i / 28.0
		var p: Vector2 = _suelo(a, r)
		var alto: float = (9.0 + 5.0 * sin(_t * 18.0 + i * 1.7)) * vive * (0.8 + 0.4 * (0.5 + 0.5 * sin(a)))
		var ancho: float = 3.5
		draw_colored_polygon(PackedVector2Array([p + Vector2(-ancho, 0), p + Vector2(ancho, 0), p + Vector2(0, -alto)]), Color(t[1], vive))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-ancho * 0.5, 0), p + Vector2(ancho * 0.5, 0), p + Vector2(0, -alto * 0.6)]), Color(t[0], vive))


# FUEGO 2: columnas de fuego que suben alrededor (en dos anillos) y se deshacen en ascuas.
func _llamarada(u: float, t: Array) -> void:
	for i in 10:
		var a: float = TAU * i / 10.0 + (0.3 if i % 2 else 0.0)
		var r: float = RADIO * (0.45 if i % 2 else 0.85)
		var p: Vector2 = _suelo(a, r)
		var d: float = 0.08 * (i % 3)
		var k: float = clampf((u - d) / 0.55, 0.0, 1.0)
		if k <= 0.0:
			continue
		var alto: float = 34.0 * sin(PI * minf(k, 1.0))
		var vive: float = 1.0 - smoothstep(0.7, 1.0, k)
		if alto < 2.0 or vive < 0.06:
			continue
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(5, 0), p + Vector2(2, -alto), p + Vector2(-2, -alto * 0.9)]), Color(t[1], vive))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, 0), p + Vector2(2.5, 0), p + Vector2(0, -alto * 0.7)]), Color(t[0], vive))
		for j in 3:   # ascuas que suben
			var q: Vector2 = p + Vector2(sin(_t * 7.0 + i + j) * 4.0, -alto - 6.0 * j - 20.0 * k)
			draw_rect(Rect2(q, Vector2(2, 2)), Color(t[0], vive * 0.8))


# RAYO 1: un rayo del portador a cada enemigo de dentro (y a puntos sueltos si no hay), que parpadea.
func _descarga(u: float, t: Array) -> void:
	var dest: Array = objetivos if not objetivos.is_empty() else [_suelo(0.3, RADIO), _suelo(2.4, RADIO * 0.8), _suelo(4.2, RADIO)]
	var vive: float = 1.0 - smoothstep(0.55, 1.0, u)
	var parpadeo: bool = int(_t * 30.0) % 3 != 0
	if not parpadeo:
		return
	for k in dest.size():
		var fin: Vector2 = dest[k]
		var pts := PackedVector2Array([Vector2.ZERO + Vector2(0, -12)])
		var n: int = 6
		var perp: Vector2 = (fin - pts[0]).orthogonal().normalized()
		for j in range(1, n):
			pts.append(pts[0].lerp(fin, float(j) / n) + perp * _rng.randf_range(-7.0, 7.0))
		pts.append(fin)
		draw_polyline(pts, Color(t[1], vive), 4.0)
		draw_polyline(pts, Color(t[3], vive), 2.0)
		draw_circle(fin, 5.0 * vive, Color(t[0], vive))


# RAYO 2: un aro en zigzag que se abre por el suelo, con chispas que saltan de el.
func _aro_rayo(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 2.0))
	var vive: float = 1.0 - smoothstep(0.6, 1.0, u)
	var pts := PackedVector2Array()
	for i in 41:
		var a: float = TAU * i / 40.0
		var rr: float = r + (4.0 if i % 2 == 0 else -4.0) * (0.6 + 0.4 * sin(_t * 40.0 + i))
		pts.append(_suelo(a, rr))
	draw_polyline(pts, Color(t[1], vive), 4.0)
	draw_polyline(pts, Color(t[3], vive), 1.5)
	for i in 8:
		var a: float = TAU * i / 8.0 + _t * 3.0
		var p: Vector2 = _suelo(a, r)
		draw_line(p, p + Vector2(cos(a) * 6.0, -6.0 - 4.0 * sin(_t * 30.0 + i)), Color(t[0], vive), 2.0)


# AGUA 1: una ola que se abre por el suelo: banda de agua con su cresta de espuma, y gotas por delante.
func _ola(u: float, t: Array) -> void:
	var r: float = RADIO * (1.0 - pow(1.0 - u, 1.6))
	var vive: float = 1.0 - smoothstep(0.65, 1.0, u)
	if vive < 0.06 or r < 8.0:
		return
	for i in 36:
		var a: float = TAU * i / 36.0
		var p: Vector2 = _suelo(a, r)
		var alto: float = (8.0 + 3.0 * sin(i * 1.3 + _t * 10.0)) * vive
		draw_colored_polygon(PackedVector2Array([_suelo(a - 0.1, r - 6.0), _suelo(a + 0.1, r - 6.0), p + Vector2(4, -alto),
			p + Vector2(-4, -alto)]), Color(t[1], vive))
		draw_rect(Rect2(p + Vector2(-3, -alto - 1.5), Vector2(6, 3)), Color(t[3], vive))
		if i % 4 == 0:
			draw_rect(Rect2(p + Vector2(cos(a) * 6.0, -alto - 6.0), Vector2(2, 2)), Color(t[0], vive))


# AGUA 2: un chorro que sube del portador y cae alrededor en gotas, con un charco que se abre.
func _geiser(u: float, t: Array) -> void:
	var sube: float = sin(PI * clampf(u / 0.6, 0.0, 1.0))
	if u < 0.6:
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(4, -60.0 * sube), Vector2(-4, -60.0 * sube)]), t[1])
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(1, -56.0 * sube), Vector2(-1, -56.0 * sube)]), t[0])
	var k: float = clampf((u - 0.25) / 0.75, 0.0, 1.0)
	var vive: float = 1.0 - smoothstep(0.75, 1.0, u)
	for i in 16:
		var a: float = TAU * i / 16.0
		var fin: Vector2 = _suelo(a, RADIO * (0.6 + 0.4 * (i % 2)))
		var p: Vector2 = Vector2(0, -50).lerp(fin, k) + Vector2(0, -40.0 * sin(PI * k))
		draw_circle(p, 2.5, Color(t[0], vive))
	_aro(RADIO * k, Color(t[3], 0.6 * vive), 2.0)


# LUZ: MEDIODIA (12/12, 2.a version: el jefe "no necesita una linea que sube"). Un ESTALLIDO de sol a la altura del pecho:
# fogonazo, corona de rayos que se abren, el suelo que se enciende hasta RADIO, chispas que salen volando y un destello en
# cruz en cada enemigo al que llega. Sin objetivos es RENACE (abajo).
const PECHO := Vector2(0, -20)


func _q(a: float) -> float:   # transparencia a escalones de 1/8 (pixel: memoria transparencia-de-verdad)
	return clampf(round(a * 8.0) / 8.0, 0.0, 1.0)


func _mediodia(u: float, t: Array) -> void:
	if objetivos.is_empty():
		_renace(u, t)
		return
	var vive: float = 1.0 - smoothstep(0.5, 1.0, u)
	if vive < 0.05:
		return
	var abre: float = 1.0 - pow(1.0 - minf(u / 0.45, 1.0), 3.0)
	var r: float = RADIO * abre
	# el suelo que se enciende (relleno suave) y su borde
	var pts := PackedVector2Array()
	for i in 32:
		pts.append(_suelo(TAU * i / 32.0, r))
	if r > 3.0:
		draw_colored_polygon(pts, Color(t[1], _q(0.3 * vive)))
	_aro(r, Color(t[0], _q(0.9 * vive)), 2.0)
	# la corona de rayos desde el pecho
	for i in 16:
		var a: float = TAU * i / 16.0 + u * 0.8
		var largo: float = (RADIO * (0.95 if i % 2 == 0 else 0.6)) * abre
		var d := Vector2(cos(a), sin(a) * 0.75)
		var lado := Vector2(-d.y, d.x) * (3.5 if i % 2 == 0 else 2.0)
		draw_colored_polygon(PackedVector2Array([PECHO + lado, PECHO - lado, PECHO + d * largo]),
			Color(t[0] if i % 2 == 0 else t[1], _q(0.55 * vive)))
	# el fogonazo
	var f: float = 1.0 - smoothstep(0.0, 0.35, u)
	if f > 0.05:
		draw_circle(PECHO, 5.0 + 16.0 * minf(u / 0.12, 1.0), Color(t[1], _q(0.6 * f)))
		draw_circle(PECHO, 3.0 + 9.0 * minf(u / 0.12, 1.0), Color(t[3], _q(f)))
	# chispas que salen volando
	for i in 18:
		var a: float = TAU * float(i) / 18.0 + float(i % 5) * 0.21
		var v: float = 0.55 + 0.45 * float((i * 7) % 5) / 4.0
		var p: Vector2 = PECHO + Vector2(cos(a), sin(a) * 0.75) * RADIO * 1.05 * v * abre
		draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(t[3] if i % 3 == 0 else t[0], _q(vive)))
	for o in objetivos:   # el destello en cruz sobre cada enemigo, cuando le llega
		var dd: Vector2 = o
		var k: float = clampf((r - Vector2(dd.x, dd.y / K).length()) / 20.0 + 0.2, 0.0, 1.0)
		if k <= 0.0:
			continue
		var c: Vector2 = dd + Vector2(0, -10)
		var b: float = 9.0 * k * vive
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -b), c + Vector2(1.5, 0), c + Vector2(0, b), c + Vector2(-1.5, 0)]), Color(t[3], _q(vive)))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-b, 0), c + Vector2(0, 1.5), c + Vector2(b, 0), c + Vector2(0, -1.5)]), Color(t[3], _q(vive)))


# RENACE (12/12, el jefe: "la linea transparente, que entre todo el cuerpo, con alas y halo, plumas doradas saliendo
# volando, levita un poco y se posa suavemente"; "ya tenemos las alas con el halo de la curacion: no crees cosas que
# sobran"). Las ALAS y el HALO son los del Escudo de luz (escudo_luz.gd), puestos en su muñeco (suben con el); sueltan
# plumas mientras flota y al final se deshacen en plumas (romper). Aqui solo la columna de luz y la levitacion.
const DUR_RENACE := 2.4
const LEVITA := 12.0
var _lev_nodo: Node2D = null
var _lev_base: float = 0.0
var _detras: Node2D = null   # la columna, DETRAS del muñeco (hijo suyo: sube con el)
var _alas: Node2D = null     # el Escudo de luz (alas y halo) sobre su muñeco
var _plumas_dadas: int = 0


# Sube un poco al que renace y lo posa suave (su muñeco, dentro de su cuerpo: la posicion del cuerpo la lleva el mapa).
func levitar(cuerpo: Node) -> void:
	if cuerpo == null:
		return
	var m: Node2D = _buscar_muneco(cuerpo)
	if m == null:
		return
	_lev_nodo = m
	_lev_base = m.position.y
	_detras = Node2D.new()
	_detras.z_index = -1   # detras de sus capas
	_detras.position = Vector2(0, PoseJugador.PIES_BAJO_NODO)   # su origen, en los pies (como el del estallido)
	m.add_child(_detras)
	_detras.draw.connect(_pintar_detras)
	var r: Rect2 = preload("res://scripts/ui/tactico/formas_golpe.gd").rect_dibujo_entero(m)
	var caja: Rect2 = Rect2(m.to_local(r.position), r.size) if r.has_area() else Rect2(-7, -44, 14, 44)
	_alas = preload("res://scripts/fx/escudo_luz.gd").poner(m, caja, m.get_instance_id())


static func _buscar_muneco(n: Node) -> Node2D:
	if n is MunecoJugador:
		return n
	for h in n.get_children():
		var r: Node2D = _buscar_muneco(h)
		if r != null:
			return r
	return null


func _altura(u: float) -> float:   # sube suave, se queda flotando y se posa suave
	if u < 0.3:
		return LEVITA * smoothstep(0.0, 0.3, u)
	if u < 0.65:
		return LEVITA + sin((u - 0.3) * 18.0) * 1.0
	return LEVITA * (1.0 - smoothstep(0.65, 1.0, u))


func _renace(u: float, t: Array) -> void:
	var h: float = _altura(u)
	if _lev_nodo != null and is_instance_valid(_lev_nodo):
		_lev_nodo.position.y = _lev_base - round(h)
	if _detras != null and is_instance_valid(_detras):   # la columna NO sube con el: su base se queda en el suelo
		_detras.position.y = PoseJugador.PIES_BAJO_NODO + round(h)
	var vive: float = 1.0 - smoothstep(0.82, 1.0, u)
	var nace: float = smoothstep(0.0, 0.18, u)
	# delante, solo un velo muy fino de la columna (el cuerpo se ve dentro de la luz)
	_cilindro(self, 15.0, 84.0, t[3], t[3], 0.12 * nace * vive, false)
	_aro(18.0 + 4.0 * sin(u * 9.0), Color(t[1], _q(0.7 * vive)), 1.0)
	# mientras flota, las alas sueltan plumas (golpe del Escudo de luz: destello y plumas); al final se deshacen
	if _alas != null and is_instance_valid(_alas):
		var toca: int = int(clampf((u - 0.25) / 0.12, 0.0, 4.0))
		while _plumas_dadas < toca:
			_plumas_dadas += 1
			_alas.golpe()
		if u > 0.82:
			_alas.romper()


# Detras del muñeco (en _detras, que es hijo suyo y sube con el): la columna de luz, transparente y ancha, que se deshace
# hacia arriba.
func _pintar_detras() -> void:
	var u: float = _t / _dur()
	var t: Array = _tonos()
	var vive: float = 1.0 - smoothstep(0.82, 1.0, u)
	var nace: float = smoothstep(0.0, 0.18, u)
	_cilindro(_detras, 18.0, 128.0, t[1], t[3], 0.4 * nace * vive, true)


# (12/12, el jefe: "el rayo de luz es recto y no tiene curvatura para la perspectiva"): la columna es un CILINDRO visto
# desde arriba en diagonal: la base es media elipse (la de delante, sobre el aro del suelo), la boca de arriba es una
# elipse entera con su borde claro, y por dentro es mas clara en el centro que en los lados (redonda). A cuadritos de 2 px.
const APLASTA := 0.35   # el mismo aplastado que el aro del suelo
func _cilindro(lienzo: CanvasItem, r: float, alto: float, col: Color, nucleo: Color, a0: float, con_boca: bool) -> void:
	if a0 <= 0.0:
		return
	var ry: float = r * APLASTA
	var x: float = -r
	while x < r:
		var rel: float = (x + 1.0) / r
		var borde: float = sqrt(maxf(0.0, 1.0 - rel * rel))
		var abajo: float = round(ry * borde)              # el borde de delante de la base
		var arriba: float = -alto - round(ry * borde)     # el borde de atras de la boca
		var redondo: float = 0.45 + 0.55 * borde
		var c: Color = nucleo if absf(rel) < 0.45 else col
		var y: float = arriba
		while y < abajo:
			var sube: float = clampf((abajo - y) / (alto + ry * 2.0), 0.0, 1.0)   # 0 en la base, 1 arriba
			var a: float = _q(a0 * redondo * (1.0 - sube * 0.85))
			if a > 0.0:
				lienzo.draw_rect(Rect2(Vector2(x, y), Vector2(2, 4)), Color(c, a))
			y += 4.0
		x += 2.0
	if con_boca:   # la boca de arriba, una elipse fina y clara (se ve que es redonda)
		var pts := PackedVector2Array()
		for i in 25:
			var ang: float = TAU * float(i) / 24.0
			pts.append(Vector2(round(cos(ang) * r), round(-alto + sin(ang) * ry)))
		lienzo.draw_polyline(pts, Color(nucleo, _q(a0 * 0.5)), 1.0)


func _aro_en(c: Vector2, r: float, col: Color, ancho: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(c + Vector2(cos(TAU * i / 24.0) * r, sin(TAU * i / 24.0) * r * 0.35))
	draw_polyline(pts, col, ancho)
