# ============================================================
#  heraldo.gd -- EL ASPECTO DEL HERALDO DEL VACIO sobre un cuerpo (13/12, el jefe: "corona y capa rotas"; "muy chulo y god"):
#   - LA CAPA: un trozo de cielo de noche hecho jirones; las estrellas estan CLAVADAS AL MUNDO (es una ventana, no una tela pintada).
#     Ondea, se abre hacia abajo y de los jirones se sueltan esquirlas que suben.
#   - LA CORONA: 6 esquirlas negras que flotan en corro sobre la cabeza. 'esquirlas' (0..6) son las encendidas (El Heraldo despierta).
#   - DESPIERTO: las seis se juntan en una corona de puntas, la capa crece y le arde el contorno.
#  Las dos van enganchadas a la cabeza y a la espalda (sujecion.gd) y miran a donde mira el muñeco: de espaldas la capa va por delante;
#  de lado, vuela hacia atras. Sin class_name: por preload.
# ============================================================
extends Node2D

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const N := 6
const JIRONES := 7
const _TSuj = preload("res://scripts/fx/sujecion.gd")
const _TCapa = preload("res://scripts/fx/mantos/capa_vacio.gd")
const _TBri = preload("res://scripts/fx/mantos/brillos_manto.gd")

var cuerpo: Rect2 = Rect2(-10, -44, 20, 46)   # el dibujo entero del cuerpo, en local
var mira: Vector2 = Vector2.DOWN
var esquirlas: int = 0
var despierto: bool = false
var partes: int = 0       # (26/12) 0 todo; 1 solo la corona; 2 solo la capa
var por_delante: int = 0  # la capa: 0 como siempre (delante si se ve la espalda); 1 delante; -1 detras
var fuerza: float = 0.0          # 0..1: sale y se va
var _des: float = 0.0            # 0..1: lo despierto que esta
var _t: float = 0.0
var _suj := _TSuj.new()
var _enc: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _late: float = 0.0
var _fuera: bool = false
var _rng := RandomNumberGenerator.new()
var _largos: Array = []
var _capas: Array = []           # detras, delante


static func poner(padre: Node, caja: Rect2, semilla: int = 1) -> Node2D:
	var e = load("res://scripts/fx/vacio/heraldo.gd").new()
	e.cuerpo = caja
	e._rng.seed = hash(semilla)
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e)   # la rejilla FINA, la de los muñecos: va pegado al cuerpo y con la gruesa la corona era un borron
	return e


func quitar() -> void:
	_fuera = true


func _ready() -> void:
	_suj.tope = 15.0   # la capa tiene vuelo
	for i in JIRONES * 2 + 1:
		_largos.append(_rng.randf_range(0.85, 1.2) if i % 2 == 0 else _rng.randf_range(0.5, 0.68))
	for z in [-1, 1]:
		var n := Node2D.new()
		n.z_index = z
		add_child(n)
		n.draw.connect(_dibujar.bind(n, z > 0))
		_capas.append(n)


func _process(delta: float) -> void:
	_t += delta
	if _suj.seguir(self, delta):
		var r: Rect2 = _suj.anc["caja"]
		cuerpo = Rect2(r.get_center().x - 11.0, r.position.y, 22.0, r.size.y)
		mira = _suj.mira(mira)
	fuerza = move_toward(fuerza, 0.0 if _fuera else 1.0, delta * 2.2)
	_des = move_toward(_des, 1.0 if despierto else 0.0, delta * (3.5 if despierto else 2.0))
	_late = maxf(0.0, _late - delta * 3.0)
	for i in N:
		var quiere: float = 1.0 if i < esquirlas or despierto else 0.0
		if quiere > _enc[i]:
			_late = 1.0
		_enc[i] = move_toward(_enc[i], quiere, delta * 5.0)
	if _fuera and fuerza <= 0.0:
		queue_free()
		return
	for n in _capas:
		(n as Node2D).queue_redraw()


func _dibujar(ci: Node2D, delante: bool) -> void:
	if fuerza <= 0.02:
		return
	# (26/12) partes / por_delante: el muñeco nuevo pinta la capa en el plano de su espalda y la corona aparte
	if partes != 1 and delante == ((mira.y < -0.3) if por_delante == 0 else por_delante > 0):
		_capa(ci)
	if partes != 2:
		_corona(ci, delante)


# LA CAPA: de los hombros al suelo, en jirones.
func _capa(ci: Node2D) -> void:
	var w: float = cuerpo.size.x
	var h: float = cuerpo.size.y
	var espalda: bool = mira.y < -0.3
	var cx: float = cuerpo.get_center().x
	var y0: float = cuerpo.position.y + h * (0.5 if espalda else 0.56)
	var largo: float = h * ((0.52 if espalda else 0.44) + 0.1 * _des) * (0.3 + 0.7 * fuerza)
	var hombro: float = w * (0.42 if espalda else 0.46)   # (26/12) mas ancha: el cuerpo nuevo
	var bajo: float = w * ((1.05 if espalda else 1.7) + 0.35 * _des)
	var de_lado: bool = absf(mira.normalized().x) > 0.3
	var vuela := Vector2.ZERO
	if de_lado:
		hombro = 3.0
	var pts := PackedVector2Array([_tela(cx, y0, -1.0, 0.0, hombro, bajo, largo, vuela)])
	# el lado izquierdo, los jirones de abajo y el lado derecho
	pts.append(_tela(cx, y0, -1.0, 0.5, hombro, bajo, largo, vuela))
	for i in JIRONES * 2 + 1:
		pts.append(_tela(cx, y0, -1.0 + 2.0 * float(i) / (JIRONES * 2.0), float(_largos[i]), hombro, bajo, largo, vuela))
	pts.append(_tela(cx, y0, 1.0, 0.5, hombro, bajo, largo, vuela))
	pts.append(_tela(cx, y0, 1.0, 0.0, hombro, bajo, largo, vuela))
	if not de_lado:
		pts.append(_suj.espalda(Vector2(cx, y0 + 2.0)))
	# el halo, la tela de noche y su pliegue mas oscuro
	var medio: Vector2 = _tela(cx, y0, 0.0, 0.5, hombro, bajo, largo, vuela)
	for k in [1.14, 1.07]:
		var g := PackedVector2Array()
		for q in pts:
			g.append(medio + (q - medio) * (k + 0.05 * _des))
		Poligono.relleno(ci, g, Color(Ab.VIOLETA, (0.2 if k > 1.1 else 0.42) * (0.8 + 0.2 * sin(_t * 3.0)) * fuerza))
	Poligono.relleno(ci, pts, Color(Ab.NEGRO, fuerza))
	var p2 := PackedVector2Array()
	for q in pts:
		p2.append(medio + (q - medio) * Vector2(0.62, 0.86))
	Poligono.relleno(ci, p2, Color(Ab.NOCHE, fuerza))
	_TCapa.nebulosa(ci, pts, medio, _t, fuerza)
	_estrellas(ci, pts)
	_TCapa.destellos(ci, pts, medio, _t, fuerza)
	# el canto: solo en los jirones, y a trozos (no un borde entero)
	_TCapa.canto(ci, pts, 1, pts.size() - (4 if not de_lado else 3), _t, fuerza, _des)   # (26/12) entero y con un pulso que corre
	# las esquirlas que se sueltan de los jirones y suben
	for i in 6 + int(5.0 * _des):
		var f: float = fposmod(_t * (0.35 + 0.05 * (i % 4)) + i * 0.37, 1.0)
		var de: Vector2 = pts[2 + (i * 5) % (JIRONES * 2)]
		var q: Vector2 = de + Vector2(signf(de.x - cx) * 9.0 * f + sin(f * 7.0 + i) * 2.0, -f * 20.0) + vuela * 0.3 * f
		if f < 0.92:
			Rota.esquirla(ci, q, _t * 2.0 + i, (2.6 - 1.4 * f) * fuerza, f)


# un punto de la tela: x -1..1 de lado a lado, y 0..1 de los hombros al suelo
func _tela(cx: float, y0: float, x: float, y: float, hombro: float, bajo: float, largo: float, vuela: Vector2) -> Vector2:
	var p: Vector2 = _suj.espalda(_pano(cx, y0, x, y, hombro, bajo, largo, vuela), y * y)
	return Vector2(p.x, minf(p.y, cuerpo.end.y + 3.0))   # agachado, la tela se posa: no se hunde en el suelo


# el paño con el cuerpo quieto
func _pano(cx: float, y0: float, x: float, y: float, hombro: float, bajo: float, largo: float, vuela: Vector2) -> Vector2:
	var ancho: float = lerpf(hombro, bajo, pow(y, 0.8))
	var onda: float = (sin(_t * 3.2 + x * 1.4 - y * 6.0) * 3.2 + sin(_t * 1.9 - y * 3.0 + x * 3.0) * 1.4) * y   # (26/12) olas que bajan por la tela
	var mx: float = mira.normalized().x
	if absf(mx) > 0.3:   # de lado: un paño que cuelga de la espalda y se va hacia atras y abajo, ancho en la punta
		var s: float = -signf(mx)
		var eje := Vector2(s * 0.8, 0.6 - 0.12 * sin(_t * 1.6)).normalized()
		var l := Vector2(-eje.y * s, eje.x * s)
		var ab: float = lerpf(3.5, cuerpo.size.x * (0.62 + 0.12 * _des), pow(y, 0.7))
		return Vector2(cx + s * 2.5, y0) + eje * y * largo * 1.25 + l * (x * ab + sin(_t * 3.0 - y * 4.0 + x) * 2.2 * y)
	var sube: float = x * x * largo * 0.42 * y * (0.8 + 0.2 * sin(_t * 1.7 + x))   # las puntas de fuera flotan: no hay gravedad
	return Vector2(cx + x * ancho + onda, y0 + y * largo - sube + cos(_t * 2.0 + x * 3.0) * 1.2 * y) + vuela * y * y


# estrellas clavadas al mundo: solo se ven por dentro de la tela
func _estrellas(ci: Node2D, pts: PackedVector2Array) -> void:
	var caja := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		caja = caja.expand(q)
	var o: Vector2 = ci.global_position
	var paso := 4.0
	var de := Vector2i(((caja.position + o) / paso).floor())
	var a := Vector2i(((caja.end + o) / paso).ceil())
	for x in range(de.x, a.x + 1):
		for y in range(de.y, a.y + 1):
			var s: int = absi(hash(Vector2i(x, y)))
			if s % 5 > 1:
				continue
			var p: Vector2 = Vector2(x, y) * paso + Vector2(s % 5, (s / 7) % 5) - o
			if not Geometry2D.is_point_in_polygon(p, pts):
				continue
			var tw: float = sin(_t * 3.0 + float(s % 63))
			var grande: bool = s % 17 == 0
			ci.draw_rect(Rect2(p, Vector2(1.6, 1.6) if grande else Vector2(1.1, 1.1)), Color(Ab.BLANCO if grande and tw > 0.2 else Ab.LILA if tw > 0.3 else Ab.AZUL, fuerza))


# LA CORONA: las seis en corro; las de detras se pintan detras de la cabeza.
func _corona(ci: Node2D, delante: bool) -> void:
	var c := Vector2(cuerpo.get_center().x, cuerpo.position.y - 4.0 - 2.0 * _des + sin(_t * 2.1) * 1.2)
	var rx: float = cuerpo.size.x * lerpf(0.56, 0.44, _des)
	for i in N:
		var a: float = TAU * float(i) / N + _t * lerpf(0.7, 1.6, _des)
		if (sin(a) >= 0.0) != delante:
			continue
		var e: float = _enc[i]
		var flota: float = sin(_t * 2.7 + i * 1.3) * 1.2 * (1.0 - _des)
		var p: Vector2 = c + Vector2(cos(a) * rx, sin(a) * rx * 0.3 + flota)
		var alto: float = lerpf(6.5, 9.0, e) + 4.0 * _des
		var ancho: float = lerpf(2.2, 2.9, e)
		# apuntan hacia arriba y un poco hacia fuera
		var d: Vector2 = Vector2(cos(a) * 0.4, -1.0).normalized()
		_punta(ci, _suj.cabeza(p, true), d.rotated(_suj.giro()), alto * fuerza, ancho, e)
		_TBri.cristal(ci, _suj.cabeza(p, true), d.rotated(_suj.giro()), alto * fuerza, ancho, _t, i, fuerza)
		_TBri.entre(ci, _suj.cabeza(p, true), _suj.cabeza(c + Vector2(cos(a + TAU / N) * rx, sin(a + TAU / N) * rx * 0.3), true), _t, i, fuerza, Ab.LILA)
	if delante and _late > 0.0:
		ci.draw_arc(_suj.cabeza(c, true), rx * (1.0 + 0.6 * (1.0 - _late)), 0.0, TAU, 20, Color(Ab.AZUL_VIVO, _late * 0.8), 1.5)


func _punta(ci: Node2D, p: Vector2, d: Vector2, alto: float, ancho: float, e: float) -> void:
	var l := d.orthogonal()
	var arriba: Vector2 = p + d * alto
	var abajo: Vector2 = p - d * alto * 0.45
	var luz: float = 0.5 + 0.5 * sin(_t * 5.0 + p.x)
	if e > 0.05:
		Poligono.relleno(ci, PackedVector2Array([arriba + d * 3.0, p + l * (ancho + 2.5), abajo - d * 2.0, p - l * (ancho + 2.5)]), Color(Ab.VIOLETA, (0.35 + 0.3 * luz) * e))
	Poligono.relleno(ci, PackedVector2Array([arriba + d, p + l * (ancho + 1.0), abajo - d, p - l * (ancho + 1.0)]), Color(Ab.VIOLETA.lerp(Ab.LILA, e * 0.7), fuerza))
	Poligono.relleno(ci, PackedVector2Array([arriba, p + l * ancho, abajo, p - l * ancho]), Color(Ab.NEGRO, fuerza))
	Poligono.relleno(ci, PackedVector2Array([arriba, p - l * ancho, abajo]), Color(Ab.SOMBRA.lerp(Ab.AZUL_VIVO, e), fuerza))
