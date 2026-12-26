extends Node2D
## ============================================================
##  flecha_sdf.gd -- LAS FLECHAS DEL ARCO de los personajes nuevos (24/12). Hablado con el jefe: la flecha que vuela hasta
##  su alcance; en la lluvia, las flechas caen por TODO el circulo aunque no den a nadie (que parezca una lluvia).
##  Cada tiro: {modo, t (suelta), o (punta al soltar, Vector3 px), dir (Vector3 unitario), r1 (alcance), n (flechas a la vez)}
##    normal      vuela recta con su estela de aire y, al llegar, un golpe pequeño
##    cargado     mas despacio al salir y coge carrera (la ficha: "tarda un momento en llegar"); estela gorda con ondas de
##                aire que se abren hacia atras y un golpe grande al llegar
##    perforante  muy rapida, fina; deja la raya de todo el camino un momento (los atraviesa a todos)
##    clavadora   va al suelo y se queda CLAVADA temblando, con polvo
##    lluvia      {o, dir, t, centro, radio, caen}: el puñado sube y se pierde; luego caen por todo el circulo y se quedan clavadas
##  (25/12) LA BALLESTA usa la misma: con "virote" = true se pinta el VIROTE de la mano (mas corto y gordo, pluma corta;
##  "cabeza": punta, roma (el perno: golpea y rebota, no se clava) o garfio); "abre" = lo que se abren si van varios (la
##  andanada); "golpe" = el tamaño del golpe al llegar.
##  Las coordenadas: el cuerpo mirando al sur (x a la derecha, y hacia delante, z la altura), como estocada_sdf.gd.
## ============================================================

const REMOLINO := preload("res://scripts/fx/flecha_remolino.gd")
const K := 0.7071
const BLANCO := BarridoAire.BLANCO
const AIRE := BarridoAire.AIRE
const ASTA := Color(0.78, 0.63, 0.40)      # los mismos colores que la flecha del muñeco (personaje_arco.MAT)
const ASTA_OSC := Color(0.55, 0.42, 0.25)
const PUNTA := Color(0.86, 0.90, 0.97)
const PUNTA_OSC := Color(0.55, 0.58, 0.66)
const PLUMA := Color(0.78, 0.18, 0.15)
const PLUMA_CLARA := Color(0.95, 0.36, 0.28)
const CONTORNO := Color(0.0, 0.0, 0.0)   # negro de verdad: pixelar.gdshader sube el brillo a escalones de 0,2 (el 0,08 salia gris, invisible)
const POLVO := Color(0.72, 0.64, 0.52)
const MUNICION := preload("res://scripts/fx/flecha_municion.gd")   # (25/12) la de la municion cargada
const LARGO := 28.0       # la flecha del muñeco: 8 unidades x 3,45
const VEL := 900.0        # px por segundo
const T_CLAVADA := 0.7    # lo que se queda clavada antes de apagarse
const T_VUELO := 0.95     # la lluvia: lo que tarda cada flecha en su curva
const ALTO_CURVA := 170.0 # y lo que sube por encima de la recta

var tiros: Array = []
var _vir: Dictionary = {}   # (25/12) el tiro que se esta pintando, si es un virote (su largo y su cabeza)
const LARGO_V := 18.0     # el virote de la ballesta: 5,2 unidades x 3,45
var giro: float = 0.0
var mover_solo: bool = true
var elem: int = 0   # (26/12) el arma imbuida (flecha_elemento.gd)
const _TFE = preload("res://scripts/fx/flecha_elemento.gd")
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, los_tiros: Array) -> Node2D:
	var n: Node2D = new()
	n.tiros = los_tiros
	n.giro = dir.angle() - PI * 0.5
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, false)   # (24/12) pixel FINO, el del muñeco: con el gordo el contorno negro se comia dentro del asta
	return n


func _ready() -> void:
	_atras = _capa(Game.Z_PERSONAJES - 1)
	_delante = _capa(Game.Z_ENCIMA_PERSONAJES + 80)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	add_child(n)
	n.draw.connect(_pintar.bind(n))
	return n


func duracion() -> float:
	var fin: float = 0.0
	for e in tiros:
		fin = maxf(fin, float(e["t"]) + _dura(e))
	return fin


static func _dura(e: Dictionary) -> float:
	if e.get("escopeta", false):   # (25/12) el perdigon mas lento llega al 85 % de la velocidad
		return float(e["r1"]) / (VEL * 0.34) + T_CLAVADA
	match String(e["modo"]):
		"lluvia":
			return maxf(0.06 + T_VUELO * 1.1 + T_CLAVADA, REMOLINO.dura() if e.get("sigue", false) else 0.0)
		"clavadora":
			return _vuelo(e) + T_CLAVADA
		"perforante":
			return _vuelo(e) + 0.35
		_:
			return _vuelo(e) + T_CLAVADA


# Lo que tarda en llegar. El cargado sale despacio y coge carrera.
static func _vuelo(e: Dictionary) -> float:
	var r: float = float(e["r1"])
	match String(e["modo"]):
		"cargado":
			return r / (VEL * 0.75) + 0.08
		"perforante":
			return r / (VEL * 1.5)
		_:
			return r / VEL


static func _recorrido(e: Dictionary, u: float) -> float:
	var v: float = _vuelo(e)
	var k: float = clampf(u / v, 0.0, 1.0)
	if String(e["modo"]) == "cargado":
		k = k * k   # coge carrera
	return float(e["r1"]) * k


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if _t > duracion():
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


# Del cuerpo (px) a la pantalla: girado a la direccion y achatado como el suelo.
func _p(v: Vector3) -> Vector2:
	var r: Vector2 = Vector2(v.x, v.y).rotated(giro)
	return Vector2(r.x, r.y * K - v.z)


func _mia(capa: Node2D, v: Vector3) -> bool:
	return (Vector2(v.x, v.y).rotated(giro).y < 0.0) == (capa == _atras)


func _pintar(capa: Node2D) -> void:
	for e in tiros:
		var u: float = _t - float(e["t"])
		if u < 0.0 or u > _dura(e):
			continue
		_vir = e
		if String(e["modo"]) == "lluvia":
			_lluvia(capa, e, u)
			if e.get("sigue", false):   # Sigue lloviendo: el remolino de flechas encima (flecha_remolino.gd)
				REMOLINO.pintar(self, capa, e, u)
		else:
			_tiro(capa, e, u)


# Una flecha: de la cola a la punta (Vector3), con su asta, la punta de acero y las plumas.
# (24/12, el jefe: "las del efecto y la de la mano no son iguales") la misma que la del muñeco: asta de madera, punta de
# acero y pluma roja, con su contorno negro por fuera.
func _flecha(capa: Node2D, punta: Vector3, dir: Vector3, al: float = 1.0) -> void:
	var largo: float = LARGO_V if _vir.get("virote", false) else LARGO
	var cola: Vector3 = punta - dir * largo
	var a: Vector2 = _p(cola)
	var b: Vector2 = _p(punta)
	var u: Vector2 = b - a
	if u.length() < 0.5:   # de punta a la camara: solo la pluma y la punta
		capa.draw_circle(b, 3.2, Color(CONTORNO, al))
		capa.draw_circle(b, 2.2, Color(PLUMA, al))
		return
	var l: float = u.length()
	u = u / l
	var n: Vector2 = Vector2(-u.y, u.x)
	if MUNICION.pintar(capa, a, b, u, n, l, largo != LARGO, _vir, al):   # (25/12) la de la municion cargada
		return
	var cp: Vector2 = b - u * minf(5.0, l * 0.3)    # donde empieza la punta de acero
	var pl: Vector2 = a + u * minf(7.0 if largo == LARGO else 4.0, l * 0.35)   # hasta donde llega la pluma (la del virote, corta)
	# medidas en pixeles del muñeco (1,15): asta de 1 px con 1 px de contorno a cada lado, como la de la mano
	var px: float = 1.15
	if String(_vir.get("cabeza", "punta")) == "roma":   # (25/12) el perno: cabeza gorda y redonda
		capa.draw_line(a, b, Color(CONTORNO, al), px * 3.2)
		capa.draw_colored_polygon(PackedVector2Array([a - u * px, a + n * px * 2.4, pl + n * px * 1.4, pl - n * px * 1.4, a - n * px * 2.4]), Color(CONTORNO, al))
		capa.draw_circle(b, px * 3.0, Color(CONTORNO, al))
		capa.draw_line(a, b, Color(ASTA, al), px * 1.2)
		capa.draw_circle(b, px * 2.0, Color(PUNTA, al))
		capa.draw_colored_polygon(PackedVector2Array([a, a + n * px * 1.4, pl + n * px * 0.6, pl - n * px * 0.6, a - n * px * 1.4]), Color(PLUMA, al))
		return
	capa.draw_line(a, cp, Color(CONTORNO, al), px * 3.0)
	capa.draw_colored_polygon(PackedVector2Array([b + u * px * 1.5, cp + n * px * 2.5 - u * px, cp - n * px * 2.5 - u * px]), Color(CONTORNO, al))
	capa.draw_colored_polygon(PackedVector2Array([a - u * px, a + n * px * 2.6, pl + n * px * 1.6, pl - n * px * 1.6, a - n * px * 2.6]), Color(CONTORNO, al))
	# el asta
	capa.draw_line(a, cp, Color(ASTA, al), px)
	# la punta de acero
	capa.draw_colored_polygon(PackedVector2Array([b, cp + n * px * 1.3, cp - n * px * 1.3]), Color(PUNTA, al))
	# la pluma
	capa.draw_colored_polygon(PackedVector2Array([a, a + n * px * 1.5, pl + n * px * 0.6, pl - n * px * 0.6, a - n * px * 1.5]), Color(PLUMA, al))


func _tiro(capa: Node2D, e: Dictionary, u: float) -> void:
	var o: Vector3 = e["o"]
	var dir: Vector3 = (e["dir"] as Vector3).normalized()
	var modo: String = e["modo"]
	var v: float = _vuelo(e)
	var n: int = int(e.get("n", 1))
	_vir = e
	if e.get("escopeta", false):   # (25/12) la andanada de la ballesta: perdigones
		_escopeta(capa, e, u)
		return
	for k in n:
		var d: Vector3 = dir
		if n > 1:   # dos cuerdas: un poco abiertas (la andanada: lo que diga su 'abre')
			d = dir.rotated(Vector3(0, 0, 1), (float(k) - (n - 1) * 0.5) * float(e.get("abre", 0.12)))
		var s: float = _recorrido(e, u)
		var punta: Vector3 = o + d * s
		if modo == "clavadora" and u >= v:   # en el suelo: clavada, temblando
			var q: float = u - v
			var tiembla: float = sin(q * 70.0) * exp(-q / 0.12) * 0.12
			var dd: Vector3 = d.rotated(Vector3(0, 0, 1).cross(d).normalized() if absf(d.z) < 0.99 else Vector3(1, 0, 0), tiembla)
			var al: float = clampf((T_CLAVADA - q) / 0.25, 0.0, 1.0)
			var hunde: Vector3 = o + d * float(e["r1"]) + d * 4.0
			if _mia(capa, hunde):
				_flecha(capa, hunde, dd, al)
				_polvo(capa, hunde, q, al)
			continue
		if u < v and _mia(capa, punta):
			_estela(capa, o, punta, d, modo, u)
			_flecha(capa, punta, d)
		# lo que se queda tras llegar
		if u >= v:
			var fin: Vector3 = o + d * float(e["r1"])
			var q2: float = u - v
			if modo == "perforante" and _mia(capa, fin):   # la raya de todo el camino, un momento
				var al2: float = clampf(1.0 - q2 / 0.35, 0.0, 1.0)
				BarridoAire.cometa(capa, _p(o), _p(fin), 2.2 * al2 + 0.5, Color(BLANCO, 0.8 * al2))
			if _mia(capa, fin):
				_golpe(capa, fin, q2, float(e.get("golpe", 1.6 if modo == "cargado" else 1.0)))
				if elem != 0:
					_TFE.golpe(capa, _p(fin), q2, elem, k * 13 + int(fin.x))
				if modo != "perforante" and q2 < T_CLAVADA and String(e.get("cabeza", "punta")) != "roma":   # clavada en lo que da: la misma flecha, metida un poco
					_flecha(capa, fin + d * 7.0, d, clampf((T_CLAVADA - q2) / 0.25, 0.0, 1.0))


# LA ANDANADA COMO UNA ESCOPETA (25/12, el jefe: "que dispare muchas hacia delante como los perdigones de una escopeta,
# pum"): un fogonazo en la boca y 'n' virotes que salen a la vez, cada uno con su angulo dentro del cono ('abre' entero) y
# su distancia (del 55 al 100 % del alcance); los que llegan antes se clavan antes. Sitios fijos: sale igual cada vez.
func _escopeta(capa: Node2D, e: Dictionary, u: float) -> void:
	var o: Vector3 = e["o"]
	var dir: Vector3 = (e["dir"] as Vector3).normalized()
	var n: int = int(e.get("n", 12))
	var abre: float = float(e.get("abre", 0.6))
	var r1: float = float(e["r1"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	if u < 0.12 and _mia(capa, o):   # el fogonazo
		var vida: float = 1.0 - u / 0.12
		BarridoAire.destello(capa, _p(o), 6.0 + 12.0 * vida, Color(BLANCO, vida), 0.0)
		for i in 7:
			var g: float = (float(i) - 3.0) / 3.0 * abre * 0.5
			var q: Vector3 = o + dir.rotated(Vector3(0, 0, 1), g) * (10.0 + 18.0 * (1.0 - vida))
			capa.draw_circle(_p(q), 2.5 * vida + 0.5, Color(POLVO.lightened(0.3), 0.7 * vida))
	for k in n:
		var g: float = (rng.randf() - 0.5) * abre
		var rk: float = r1 * rng.randf_range(0.55, 1.0)
		var vk: float = VEL * rng.randf_range(0.34, 0.44)   # (lentos: que se vea como se abren)
		var d: Vector3 = dir.rotated(Vector3(0, 0, 1), g)
		var llega: float = rk / vk
		if u < llega:
			var punta: Vector3 = o + d * vk * u
			if _mia(capa, punta):
				BarridoAire.cometa(capa, _p(punta - d * minf(30.0, vk * u)), _p(punta - d * LARGO_V * 0.5), 1.6, Color(AIRE, 0.6))
				_flecha(capa, punta, d)
		else:
			var q2: float = u - llega
			var fin: Vector3 = o + d * rk
			if _mia(capa, fin):
				_golpe(capa, fin, q2, float(e.get("golpe", 0.7)))
				if q2 < T_CLAVADA:
					_flecha(capa, fin + d * 5.0, d, clampf((T_CLAVADA - q2) / 0.25, 0.0, 1.0))


func _estela(capa: Node2D, o: Vector3, punta: Vector3, d: Vector3, modo: String, u: float) -> void:
	var largo: float = 60.0 if modo == "cargado" else (110.0 if modo == "perforante" else 45.0)
	var desde: Vector3 = punta - d * minf(largo, (punta - o).length())
	var ancho: float = 5.0 if modo == "cargado" else (1.6 if modo == "perforante" else 2.6)
	BarridoAire.cometa(capa, _p(desde), _p(punta - d * LARGO * 0.5), ancho, Color(AIRE, 0.75))
	if elem != 0:
		_TFE.estela(capa, _p(punta - d * minf(largo * 4.0, (punta - o).length())), _p(punta - d * LARGO * 0.5), elem, _t, int(o.x * 7.0 + o.y))
	if modo == "cargado":   # ondas de aire que se abren hacia atras por el camino
		for k in 3:
			var c: Vector3 = punta - d * (16.0 + 18.0 * k)
			var r: float = 5.0 + 4.0 * k
			_aro(capa, c, d, r, Color(BLANCO, 0.7 - 0.2 * k), 2.0)


# Un aro de aire alrededor del camino (de canto a la flecha).
func _aro(capa: Node2D, c: Vector3, eje: Vector3, r: float, col: Color, grueso: float) -> void:
	var a: Vector3 = eje.cross(Vector3(0, 0, 1))
	if a.length() < 0.1:
		a = eje.cross(Vector3(1, 0, 0))
	a = a.normalized()
	var b: Vector3 = eje.cross(a).normalized()
	var pts := PackedVector2Array()
	for i in 17:
		var g: float = TAU * float(i) / 16.0
		pts.append(_p(c + (a * cos(g) + b * sin(g)) * r))
	capa.draw_polyline(pts, col, grueso)


func _golpe(capa: Node2D, c: Vector3, q: float, fz: float) -> void:
	if q > 0.3:
		return
	var vida: float = 1.0 - q / 0.3
	BarridoAire.destello(capa, _p(c), (6.0 + 10.0 * vida) * fz, Color(BLANCO, vida), 0.785)
	var r: float = (4.0 + 26.0 * (1.0 - vida * vida)) * fz
	var pts := PackedVector2Array()
	for i in 21:
		var g: float = TAU * float(i) / 20.0
		pts.append(_p(c + Vector3(cos(g) * r, sin(g) * r, 0.0)))
	capa.draw_polyline(pts, Color(BLANCO, 0.8 * vida), maxf(1.0, 3.0 * vida))


func _polvo(capa: Node2D, c: Vector3, q: float, al: float) -> void:
	if q > 0.35:
		return
	var vida: float = 1.0 - q / 0.35
	for i in 6:
		var g: float = TAU * float(i) / 6.0 + 0.4
		var r: float = 3.0 + 14.0 * (1.0 - vida)
		var p: Vector3 = Vector3(c.x + cos(g) * r, c.y + sin(g) * r, 0.0) + Vector3(0, 0, 4.0 * sin(PI * (1.0 - vida)))
		capa.draw_circle(_p(p), 2.2 * vida + 0.6, Color(POLVO, 0.8 * vida * al))


# LA LLUVIA (24/12, el jefe: "desde que las dispara, como se van dispersando y que pillen curva y caigan de forma realista"):
# las MISMAS del puñado. Cada una sale de la punta, se abre un poco, sube en curva y cae en su sitio del circulo (sitios
# fijos, para que salga igual cada vez); se queda clavada con la inclinacion con que llega.
func _lluvia(capa: Node2D, e: Dictionary, u: float) -> void:
	for f in _lluvia_flechas(e):
		var q: float = u - float(f["sale"])
		if q < 0.0:
			continue
		var T: float = float(f["vuelo"])
		if q < T:
			var s0: float = q / T
			var pos: Vector3 = _curva(f, s0)
			var vel: Vector3 = (_curva(f, minf(s0 + 0.02, 1.0)) - _curva(f, maxf(s0 - 0.02, 0.0))).normalized()
			if _mia(capa, pos):
				var atras: Vector3 = _curva(f, maxf(s0 - 0.08, 0.0))
				BarridoAire.cometa(capa, _p(atras), _p(pos - vel * LARGO * 0.6), 1.8, Color(AIRE, 0.6))
				if elem != 0:
					_TFE.estela(capa, _p(_curva(f, maxf(s0 - 0.3, 0.0))), _p(pos - vel * LARGO * 0.6), elem, _t, int(float(f["sale"]) * 1000.0))
				_flecha(capa, pos, vel)
		elif q < T + T_CLAVADA:
			var q2: float = q - T
			var llega: Vector3 = (_curva(f, 1.0) - _curva(f, 0.96)).normalized()
			var sitio: Vector3 = f["sitio"]
			if _mia(capa, sitio):
				var al: float = clampf((T_CLAVADA - q2) / 0.25, 0.0, 1.0)
				_flecha(capa, sitio + llega * 6.0, llega, al)
				_polvo(capa, sitio, q2, al * 0.6)


# La curva de cada una: de la punta al sitio, subiendo 'alto' por encima de la recta.
func _curva(f: Dictionary, s: float) -> Vector3:
	var o: Vector3 = f["o"]
	var p: Vector3 = (o as Vector3).lerp(f["sitio"], s)
	p.z += 4.0 * float(f["alto"]) * s * (1.0 - s)
	return p


func _lluvia_flechas(e: Dictionary) -> Array:
	if e.has("_flechas"):
		return e["_flechas"]
	var out: Array = []
	var c: Vector3 = e["centro"]
	var radio: float = float(e["radio"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var n: int = int(e.get("n", 9))
	for k in n:
		var ang: float = TAU * (float(k) + rng.randf() * 0.7) / float(n)
		var dist: float = radio * sqrt(0.15 + 0.85 * rng.randf())
		out.append({"o": e["o"], "sitio": c + Vector3(cos(ang) * dist, sin(ang) * dist, 0.0),
			"sale": rng.randf() * 0.06, "vuelo": T_VUELO * rng.randf_range(0.9, 1.1), "alto": ALTO_CURVA * rng.randf_range(0.85, 1.15)})
	e["_flechas"] = out
	return out
