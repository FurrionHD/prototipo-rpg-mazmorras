# ============================================================
#  arbol_aire.gd
#  LOS EFECTOS DE LOS NODOS DE LOS ARBOLES (04/12: hasta hoy salian con un destello prestado o con nada). En pixel (CapaPixel)
#  y en coordenadas de MUNDO. Sin lineas: bolas, bocanadas, esquirlas y medias lunas rellenas.
#  SOBRE UN CUERPO (estilos ARBOL_* de CombatFX, los pinta pasivas_vista):
#    EXPLOSION  el virote con mecha (Detonador): fogonazo, bola de fuego, metralla y humo; a los de alrededor, la onda en el cuerpo
#    HUECO      el Hueco señalado estalla: el punto marcado se abre en esquirlas al rojo
#    SUELO      el suelo les pega (Replica, Temblor que sigue): piedras que saltan bajo los pies
#    ONDA       lo que salpica un golpe a los de al lado: una media luna de aire que llega desde el golpeado
#    GARFIO     los garfios tiran al moverse: dos ganchos que salen y la sangre detras
#    ANILLO     la segunda onda de un golpe de suelo: el frente de polvo y piedras hasta donde llega (peso = su radio)
#  EN EL SUELO (charcos_vista, con 'queda' y secar()):
#    REPLICA    la tierra rota que va a volver a saltar: grietas que respiran y guijarros que tiemblan
#    TEMBLOR    la que no se calma: lo mismo, siempre dando sacudidas y echando polvo
#    LLUVIA     el suelo sembrado de flechas, y las que siguen cayendo
# ============================================================
extends Node2D
class_name ArbolAire

enum Modo { EXPLOSION, HUECO, SUELO, ONDA, GARFIO, ANILLO, REPLICA, TEMBLOR, LLUVIA }

const K := 0.7071
const Z_ENCIMA := Game.Z_ENCIMA_PERSONAJES + 80
const DURA := {Modo.EXPLOSION: 0.95, Modo.HUECO: 0.6, Modo.SUELO: 0.75, Modo.ONDA: 0.4, Modo.GARFIO: 0.6, Modo.ANILLO: 0.7}
const T_SECAR := 0.5
const TIERRA := Color(0.36, 0.28, 0.21)
const TIERRA_CLARA := Color(0.56, 0.46, 0.35)
const GRIETA := Color(0.09, 0.07, 0.06)
const POLVO := Color(0.62, 0.55, 0.46)
const FUEGO: Array[Color] = [Color(1.0, 0.97, 0.78), Color(1.0, 0.82, 0.3), Color(1.0, 0.5, 0.1), Color(0.85, 0.16, 0.04), Color(0.3, 0.1, 0.07)]
const HUMO := Color(0.17, 0.15, 0.15)
const HIERRO := Color(0.72, 0.74, 0.8)
const HUECO_C := Color(1.0, 0.45, 0.22)
const SANGRE := Color(0.72, 0.06, 0.06)
const SANGRE_OSC := Color(0.4, 0.02, 0.03)
const AIRE_C := Color(0.92, 0.94, 1.0)
const ASTA := Color(0.55, 0.4, 0.24)
const PLUMA := Color(0.92, 0.9, 0.84)

var modo: int = Modo.SUELO
var queda: float = 1.0          # en el suelo: lo que le queda de turnos (1 = recien hecha)
var _t: float = 0.0
var _ritmo: float = 1.0
var _rng := RandomNumberGenerator.new()
var _c: Vector2                 # el pecho (sobre un cuerpo) o el centro (en el suelo)
var _pies: Vector2
var _eje: Vector2 = Vector2.RIGHT
var _ancho: float = 14.0
var _radio: float = 30.0
var _fuerte: bool = true
var _piezas: Array = []
var _secando: float = -1.0
var _suelo: Node2D = null
var _aire: Node2D = null


# 'desde' = la caja de quien lo hace, 'caja' = la de quien lo recibe, 'peso' = lo fuerte que es (en ANILLO, su radio / 100).
static func sobre_cuerpo(padre: Node, m: int, desde: Rect2, caja: Rect2, pies: Vector2, semilla: int, espera: float,
		ritmo: float, peso: float = 1.0) -> ArbolAire:
	if padre == null:
		return null
	var e := ArbolAire.new()
	e.modo = m
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._c = caja.get_center()
	e._pies = pies
	e._ancho = clampf(maxf(caja.size.x, 10.0), 10.0, 60.0)
	e._fuerte = peso > 0.9
	e._radio = peso * 100.0 if m == Modo.ANILLO else (e._ancho * 0.5 + (34.0 if e._fuerte else 8.0))
	if desde.has_area() and desde.get_center().distance_squared_to(e._c) > 1.0:
		e._eje = (e._c - desde.get_center()).normalized()
	e._preparar()
	padre.add_child(e)
	CapaPixel.meter(e)
	return e


# LAS ZONAS: 'f' = su circulo.
static func zona(padre: Node, m: int, f, semilla: int) -> ArbolAire:
	if padre == null or f == null:
		return null
	var e := ArbolAire.new()
	e.modo = m
	e._rng.seed = hash(semilla)
	e._c = f.centro
	e._pies = f.centro
	e._radio = maxf(float(f.radio), 12.0)
	e._preparar()
	padre.add_child(e)
	CapaPixel.meter(e)
	return e


func secar() -> void:
	_secando = maxf(_secando, 0.0)


func _de_suelo() -> bool:
	return modo >= Modo.REPLICA


func _ready() -> void:
	_suelo = _capa(SueloRoto.Z_SUELO + 2)
	_aire = _capa(Z_ENCIMA)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	n.draw.connect(func(): _pintar(n))
	add_child(n)
	return n


func _process(delta: float) -> void:
	_t += delta / (_ritmo if not _de_suelo() else 1.0)
	if _secando >= 0.0:
		_secando += delta
		if _secando >= T_SECAR:
			queue_free()
			return
	if not _de_suelo() and _t >= float(DURA[modo]):
		queue_free()
		return
	_suelo.queue_redraw()
	_aire.queue_redraw()


func _preparar() -> void:
	var n: int = {Modo.EXPLOSION: 26 if _fuerte else 9, Modo.HUECO: 11, Modo.SUELO: 9, Modo.ONDA: 7, Modo.GARFIO: 12,
		Modo.ANILLO: clampi(int(_radio * 0.55), 24, 90), Modo.REPLICA: 8, Modo.TEMBLOR: 9, Modo.LLUVIA: clampi(int(_radio * _radio * 0.0035), 10, 46)}[modo]
	for i in n:
		var a: float = TAU * (float(i) + _rng.randf() * 0.8) / float(n)
		_piezas.append({"a": a, "r": sqrt(_rng.randf()), "v": _rng.randf_range(0.65, 1.15), "tam": _rng.randf_range(0.6, 1.25),
			"gira": _rng.randf_range(-9.0, 9.0), "t0": _rng.randf(), "alto": _rng.randf_range(0.6, 1.3), "lado": -1.0 if _rng.randf() < 0.5 else 1.0})


func _pintar(capa: Node2D) -> void:
	if _t < 0.0:
		return
	match modo:
		Modo.EXPLOSION: _explosion(capa)
		Modo.HUECO: _hueco(capa)
		Modo.SUELO: _suelo_pega(capa)
		Modo.ONDA: _onda(capa)
		Modo.GARFIO: _garfio(capa)
		Modo.ANILLO: _anillo(capa)
		Modo.LLUVIA: _lluvia(capa)
		_: _tierra_rota(capa)


# ------------------------------------------------------------
#  LAS PIEZAS
# ------------------------------------------------------------
func _bola(capa: Node2D, p: Vector2, r: float, col: Color) -> void:
	if r > 0.3 and col.a > 0.02:
		capa.draw_circle(p, r, col)


# Una mancha en el suelo (aplastada por la camara).
func _mancha(capa: Node2D, p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a: float = TAU * i / 14.0
		pts.append(p + Vector2(cos(a), sin(a) * K) * r)
	Poligono.relleno(capa, pts, col)


# Un pedrusco: un poligono de cinco lados con su cara clara.
func _piedra(capa: Node2D, p: Vector2, r: float, giro: float, alfa: float) -> void:
	var pts := PackedVector2Array()
	var luz := PackedVector2Array()
	for i in 5:
		var a: float = giro + TAU * i / 5.0
		var rr: float = r * (1.0 if i % 2 == 0 else 0.78)
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
		luz.append(p + Vector2(-0.2, -0.28) * r + Vector2(cos(a), sin(a)) * rr * 0.5)
	Poligono.relleno(capa, pts, Color(TIERRA, alfa))
	Poligono.relleno(capa, luz, Color(TIERRA_CLARA, alfa))


func _esquirla(capa: Node2D, p: Vector2, a: float, largo: float, ancho: float, col: Color) -> void:
	var d := Vector2(cos(a), sin(a))
	var l := d.orthogonal()
	Poligono.relleno(capa, PackedVector2Array([p + d * largo, p + l * ancho, p - d * largo * 0.6, p - l * ancho]), col)


func _fuego(u: float) -> Color:
	var x: float = clampf(u, 0.0, 0.999) * float(FUEGO.size() - 1)
	return FUEGO[int(x)].lerp(FUEGO[int(x) + 1], x - floorf(x))


# ------------------------------------------------------------
#  SOBRE UN CUERPO
# ------------------------------------------------------------
func _explosion(capa: Node2D) -> void:
	var u: float = _t / float(DURA[modo])
	if capa == _suelo:
		if _fuerte:   # el suelo se queda tiznado y se va
			_mancha(capa, _pies, _radio * 0.8 * minf(1.0, _t / 0.12), Color(0.06, 0.04, 0.04, 0.55 * (1.0 - smoothstep(0.5, 1.0, u))))
		return
	var abre: float = 1.0 - pow(1.0 - clampf(_t / 0.28, 0.0, 1.0), 3.0)
	# el humo, detras, subiendo
	for i in _piezas.size():
		if i % 2 == 0:
			continue
		var p: Dictionary = _piezas[i]
		var d := Vector2(cos(p["a"]), sin(p["a"]) * 0.8)
		var h: float = smoothstep(0.12, 1.0, u)
		_bola(capa, _c + d * _radio * 0.62 * abre * float(p["v"]) - Vector2(0.0, 26.0 * h * float(p["alto"])),
			_radio * 0.26 * float(p["tam"]) * (0.5 + 0.9 * h), Color(HUMO.lerp(POLVO, 0.25 * h), 0.75 * (1.0 - smoothstep(0.55, 1.0, u)) * smoothstep(0.0, 0.1, _t)))
	# la bola de fuego: cada lengua se apaga a su hora
	for i in _piezas.size():
		var p: Dictionary = _piezas[i]
		var vida: float = clampf(_t / (0.34 + 0.2 * float(p["t0"])), 0.0, 1.0)
		if vida >= 1.0:
			continue
		var d := Vector2(cos(p["a"]), sin(p["a"]) * 0.8)
		_bola(capa, _c + d * _radio * 0.8 * abre * float(p["r"]) * float(p["v"]) - Vector2(0.0, 8.0 * vida),
			_radio * 0.30 * float(p["tam"]) * (1.0 - vida * vida), _fuego(vida * 0.95))
	# el fogonazo
	if _t < 0.1:
		_bola(capa, _c, _radio * (0.45 + 4.0 * _t), Color(FUEGO[0], 1.0 - _t / 0.1 * 0.5))
	# la metralla
	for i in _piezas.size():
		if i % 3 != 0 or _t > 0.45:
			continue
		var p: Dictionary = _piezas[i]
		var d := Vector2(cos(p["a"]), sin(p["a"]) * 0.8)
		_esquirla(capa, _c + d * _radio * (0.3 + 3.2 * _t * float(p["v"])), d.angle(), 4.5 * float(p["tam"]), 1.3, Color(HIERRO.lerp(FUEGO[1], 1.0 - _t / 0.45), 1.0))


func _hueco(capa: Node2D) -> void:
	if capa == _suelo:
		return
	var u: float = _t / float(DURA[modo])
	# primero se enciende el punto (una estrella de cuatro puntas que se cierra) y luego revienta hacia fuera
	if _t < 0.14:
		var k: float = _t / 0.14
		for i in 4:
			_esquirla(capa, _c, _eje.angle() + PI * 0.25 + PI * 0.5 * i, _ancho * (1.0 - 0.6 * k), 2.6, Color(HUECO_C.lerp(Color.WHITE, k), 1.0))
		_bola(capa, _c, 2.0 + 4.0 * k, Color.WHITE)
		return
	var t2: float = _t - 0.14
	for p in _piezas:
		# mas hacia donde iba el golpe
		var a: float = lerp_angle(float(p["a"]), _eje.angle(), 0.35)
		var d := Vector2(cos(a), sin(a))
		var pos: Vector2 = _c + d * _ancho * 2.6 * t2 * float(p["v"]) * 1.6 + Vector2(0.0, 60.0 * t2 * t2)
		var al: float = 1.0 - smoothstep(0.6, 1.0, u)
		_esquirla(capa, pos, a + float(p["gira"]) * t2, 5.5 * float(p["tam"]), 1.8, Color(HUECO_C.darkened(0.25 * u), al))
		_esquirla(capa, pos, a + float(p["gira"]) * t2, 2.8 * float(p["tam"]), 0.9, Color(1.0, 0.9, 0.7, al))
	if t2 < 0.12:
		_bola(capa, _c, _ancho * (0.5 - 3.0 * t2 * 0.6), Color(1.0, 0.85, 0.6, 1.0 - t2 / 0.12))


func _suelo_pega(capa: Node2D) -> void:
	var u: float = _t / float(DURA[modo])
	if capa == _suelo:
		_mancha(capa, _pies, _ancho * 0.75 * minf(1.0, _t / 0.08), Color(GRIETA, 0.7 * (1.0 - u)))
		return
	for p in _piezas:
		var d := Vector2(cos(p["a"]), sin(p["a"]) * K)
		var alto: float = maxf(0.0, (105.0 * float(p["alto"])) * _t - 260.0 * _t * _t)
		var sitio: Vector2 = _pies + d * _ancho * (0.35 + 0.9 * u * float(p["v"]))
		_bola(capa, sitio - Vector2(0.0, 4.0 + 10.0 * u), _ancho * 0.22 * float(p["tam"]) * (0.6 + u), Color(POLVO, 0.5 * (1.0 - u)))
		_piedra(capa, sitio - Vector2(0.0, alto), 2.6 + 2.2 * float(p["tam"]), float(p["a"]) + float(p["gira"]) * _t, 1.0 - smoothstep(0.7, 1.0, u))


# Media luna rellena que cruza al de al lado, con el polvo del golpe detras.
func _onda(capa: Node2D) -> void:
	if capa == _suelo:
		return
	var u: float = _t / float(DURA[modo])
	var lat := _eje.orthogonal()
	var frente: Vector2 = _c + _eje * _ancho * lerpf(-1.1, 0.55, 1.0 - pow(1.0 - u, 2.0))
	var r: float = _ancho * (0.55 + 0.35 * u)
	for cual in 2:
		var pts := PackedVector2Array()
		var gordo: float = (4.5 if cual == 0 else 2.0) * (1.0 - 0.6 * u)
		for i in 11:
			var s: float = lerpf(-1.0, 1.0, i / 10.0)
			pts.append(frente + lat * r * s - _eje * r * 0.5 * s * s)
		for i in 11:
			var s: float = lerpf(1.0, -1.0, i / 10.0)
			pts.append(frente + lat * r * s - _eje * (r * 0.5 * s * s + gordo * (1.0 - s * s) + 0.2))
		Poligono.relleno(capa, pts, Color(AIRE_C if cual == 1 else AIRE_C.darkened(0.35), 1.0 - smoothstep(0.55, 1.0, u)))
	for p in _piezas:
		_bola(capa, frente - _eje * (4.0 + 12.0 * float(p["r"])) + lat * r * cos(p["a"]) * 0.8, 2.6 * float(p["tam"]) * (1.0 - u), Color(POLVO, 0.6 * (1.0 - u)))


func _garfio(capa: Node2D) -> void:
	var u: float = _t / float(DURA[modo])
	if capa == _suelo:
		for i in 4:
			var p: Dictionary = _piezas[i]
			_mancha(capa, _pies + Vector2(cos(p["a"]), sin(p["a"]) * K) * _ancho * 0.5, 2.6 * float(p["tam"]) * minf(1.0, u * 3.0), Color(SANGRE_OSC, 0.7 * (1.0 - smoothstep(0.6, 1.0, u))))
		return
	var sale: float = 1.0 - pow(1.0 - minf(_t / 0.22, 1.0), 2.0)
	for s in [-1.0, 1.0]:
		var base: Vector2 = _c + _eje.orthogonal() * s * _ancho * 0.22
		var punta: Vector2 = base - _eje * (3.0 + 13.0 * sale)
		# el gancho: una uña curva y rellena
		var al: float = 1.0 - smoothstep(0.5, 0.9, u)
		var pts := PackedVector2Array()
		for i in 8:
			var a: float = lerpf(-0.2, 2.5, i / 7.0)
			pts.append(punta + (-_eje).rotated(s * a) * 5.5)
		for i in 8:
			var a: float = lerpf(2.5, -0.2, i / 7.0)
			pts.append(punta + (-_eje).rotated(s * a) * (5.5 - 2.4 * sin(PI * (i + 1) / 9.0)))
		Poligono.relleno(capa, pts, Color(HIERRO, al))
	for p in _piezas:
		var d: Vector2 = (-_eje).rotated((float(p["r"]) - 0.5) * 1.5)
		_bola(capa, _c + d * 70.0 * _t * float(p["v"]) + Vector2(0.0, 110.0 * _t * _t), 2.4 * float(p["tam"]) * (1.0 - u * 0.5),
			Color(SANGRE if float(p["t0"]) < 0.6 else SANGRE_OSC, 1.0 - smoothstep(0.6, 1.0, u)))


# EL FRENTE que corre por el suelo desde los pies hasta su radio.
func _anillo(capa: Node2D) -> void:
	var u: float = _t / float(DURA[modo])
	var r: float = _radio * (1.0 - pow(1.0 - minf(u / 0.65, 1.0), 2.0))
	for i in _piezas.size():
		var p: Dictionary = _piezas[i]
		var d := Vector2(cos(p["a"]), sin(p["a"]) * K)
		var sitio: Vector2 = _pies + d * r * (0.94 + 0.08 * float(p["v"]))
		if capa == _suelo:
			_mancha(capa, sitio, 5.0 * float(p["tam"]), Color(GRIETA, 0.45 * (1.0 - u)))
			continue
		var sube: float = sin(PI * clampf(u * 1.4, 0.0, 1.0)) * 11.0 * float(p["alto"])
		_bola(capa, sitio - Vector2(0.0, sube * 0.5), 5.0 * float(p["tam"]) * (0.5 + u), Color(POLVO, 0.6 * (1.0 - u)))
		if i % 3 == 0:
			_piedra(capa, sitio - Vector2(0.0, sube), 1.8 + 1.8 * float(p["tam"]), float(p["gira"]) * _t, 1.0 - smoothstep(0.7, 1.0, u))


# ------------------------------------------------------------
#  EN EL SUELO
# ------------------------------------------------------------
func _alfa_zona() -> float:
	return minf(1.0, _t / 0.25) * (1.0 - maxf(_secando, 0.0) / T_SECAR) * (0.55 + 0.45 * queda)


func _tierra_rota(capa: Node2D) -> void:
	var al: float = _alfa_zona()
	var vivo: bool = modo == Modo.TEMBLOR
	# la sacudida: la Replica late despacio, avisando; el Temblor no para
	var ciclo: float = fposmod(_t, 0.8 if vivo else 1.7)
	var golpe: float = maxf(0.0, 1.0 - ciclo / 0.35)
	var mueve := Vector2(sin(_t * 70.0), cos(_t * 57.0)) * 1.3 * golpe
	if capa == _suelo:
		for p in _piezas:
			_mancha(capa, _c + Vector2(cos(p["a"]), sin(p["a"]) * K) * _radio * 0.55 * float(p["r"]), _radio * 0.42, Color(TIERRA, 0.16 * al))
		# las grietas: cuñas quebradas que salen del centro y se afinan
		for i in _piezas.size():
			var p: Dictionary = _piezas[i]
			var antes: Vector2 = _c + mueve
			var ancho: float = 4.2 * (0.8 + 0.5 * golpe) * float(p["tam"])
			var a: float = p["a"]
			for tramo in 4:
				a += (0.45 if (tramo + i) % 2 == 0 else -0.45) * float(p["v"])
				var sig: Vector2 = antes + Vector2(cos(a), sin(a) * K) * _radio * 0.25 * minf(1.0, _t / 0.2) * (0.85 + 0.15 * float(p["v"]))
				var l: Vector2 = (sig - antes).orthogonal().normalized()
				var fin: float = ancho * 0.68
				Poligono.relleno(capa, PackedVector2Array([antes + l * ancho, sig + l * fin, sig - l * fin, antes - l * ancho]), Color(GRIETA, 0.85 * al))
				antes = sig
				ancho = fin
		return
	# guijarros que botan con cada sacudida y polvo que sale de las grietas
	for p in _piezas:
		var sitio: Vector2 = _c + Vector2(cos(float(p["a"]) + 0.4), sin(float(p["a"]) + 0.4) * K) * _radio * (0.25 + 0.65 * float(p["r"]))
		var bota: float = maxf(0.0, sin(PI * clampf(ciclo / (0.28 + 0.1 * float(p["t0"])), 0.0, 1.0))) * (8.0 if vivo else 5.0) * float(p["alto"])
		_piedra(capa, sitio + mueve - Vector2(0.0, bota), 1.6 + 1.7 * float(p["tam"]), float(p["a"]), al)
		if vivo:
			var h: float = fposmod(_t * 0.7 + float(p["t0"]), 1.0)
			_bola(capa, sitio - Vector2(0.0, 13.0 * h), 3.5 * float(p["tam"]) * (0.5 + h), Color(POLVO, 0.4 * (1.0 - h) * al))


# Las flechas clavadas (cada una a su angulo) y, mientras dure, alguna que sigue cayendo.
func _lluvia(capa: Node2D) -> void:
	var al: float = _alfa_zona()
	for i in _piezas.size():
		var p: Dictionary = _piezas[i]
		var sitio: Vector2 = _c + Vector2(cos(p["a"]), sin(p["a"]) * K) * _radio * 0.95 * float(p["r"])
		var caida := Vector2(0.28 * float(p["lado"]) * float(p["v"]), -1.0).normalized()
		var alto: float = 0.0
		if i % 4 == 0:   # las que vuelven a caer
			var c: float = fposmod(_t * 0.55 + float(p["t0"]), 1.0)
			if c < 0.22:
				alto = 150.0 * (1.0 - c / 0.22)
		if capa == _suelo:
			_mancha(capa, sitio, 2.2, Color(GRIETA, 0.5 * al))
			continue
		var pie: Vector2 = sitio + caida * alto
		var l: Vector2 = caida.orthogonal()
		var largo: float = 11.0 + 2.0 * float(p["tam"])
		Poligono.relleno(capa, PackedVector2Array([pie + l * 0.9, pie + caida * largo + l * 0.9, pie + caida * largo - l * 0.9, pie - l * 0.9]), Color(ASTA, al))
		Poligono.relleno(capa, PackedVector2Array([pie + caida * (largo - 4.0), pie + caida * (largo - 1.5) + l * 2.6, pie + caida * (largo + 1.5) + l * 2.2,
			pie + caida * largo, pie + caida * (largo + 1.5) - l * 2.2, pie + caida * (largo - 1.5) - l * 2.6]), Color(PLUMA, al))
