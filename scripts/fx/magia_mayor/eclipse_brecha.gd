# ============================================================
#  eclipse_brecha.gd -- LA BRECHA por la que sale el gusano del abismo (13/12, el jefe: "ahora sale de la nada; que se abra por
#  unas manos una brecha interdimensional"; referencias en material/referencias/eclipse/ref_36..41).
#   1 MIENTRAS RECITA: una GRIETA en el aire (cerrada: el filo ambar con su halo azul, ref_41) que crece con cada frase
#     ('carga' 0..1 = frases dichas / frases). Si le CORTAN el conjuro, la grieta se encoge marcha atras y se va (cortar()).
#   2 AL LANZAR (abrir()): MANOS que asoman por la raja, una aqui y otra alla, agarran los dos labios y TIRAN hacia los lados
#     (ref_37), vistas de medio lado; dentro, el espacio con estrellas y el filo de oro con rayitos (ref_38/39).
#   3 cerrar(): las manos sueltan, la brecha se cierra y la grieta se apaga.
#  LA GEMELA DEL SUELO: eclipse_suelo_roto.gd (la grieta circular e irregular del suelo), que crece con las mismas frases.
#  Pixel grueso (CapaPixel). Colores del hechizo (los de eclipse_abismo).
# ============================================================
extends Node2D

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")

const T_MANOS := 0.35    # las manos van asomando
const T_TIRA := 0.6      # tiran y la abren
const T_SUELTA := 0.4    # al cerrar: sueltan y se junta
const T_APAGA := 0.35    # la grieta se apaga
const N := 26

var alto: float = 170.0
var carga_meta: float = 0.0
var _carga: float = 0.0
var _t: float = 0.0
var _t_abre: float = -1.0
var _t_cierra: float = -1.0
var _cortada: bool = false
var _inclina: float = 0.0
var _rng := RandomNumberGenerator.new()
var _eje: Array = []          # desvio de la raja en cada punto (seco, no cambia)
var _jit: Array = []          # lo que se abre cada punto (labios irregulares)
var _ramas: Array = []
var _manos: Array = []
var _estrellas: Array = []
var _capa: Node2D
var _n_manos: int = 7
var _fondo   # gusanos que nadan al fondo del vacio (eclipse_fondo_gusanos.gd)
var gemela: Node2D           # la del suelo (eclipse_suelo_roto.gd)
var ritmo: float = 1.0       # (13/12) el de la pelea, desde que la coge el lanzamiento (al recitar va a su paso)
var _ancho_f: float = 0.29   # lo ancha que se abre (por su largo)
var _llena: float = 0.75     # el perfil del huso: menos = mas llena hacia las puntas


# centro/radio: el circulo del hechizo; si se dan, nace tambien su GEMELA del suelo (b.gemela, eclipse_suelo_roto.gd)
static func crear(padre: Node, sitio: Vector2, alto_: float, lado: float, semilla: int, centro: Vector2 = Vector2.INF, radio: float = 0.0, manos: int = 7) -> Node2D:
	var b = load("res://scripts/fx/magia_mayor/eclipse_brecha.gd").new()
	b._n_manos = manos
	if centro != Vector2.INF:
		b.gemela = load("res://scripts/fx/magia_mayor/eclipse_suelo_roto.gd").crear(padre, centro, radio, semilla)
	b.process_mode = Node.PROCESS_MODE_ALWAYS   # (los menus paran el juego)
	b.position = sitio
	b.alto = alto_
	b._rng.seed = semilla * 31 + 5
	b._inclina = 0.2 * lado
	padre.add_child(b)
	b._montar()
	return b


# una frase mas del recitado: crecen las dos (la del cielo y la del suelo)
func recitar(carga: float) -> void:
	carga_meta = carga
	if gemela != null and is_instance_valid(gemela):
		gemela.carga_meta = carga


func cortar() -> void:          # le cortan el conjuro: se encogen marcha atras
	_cortada = true
	carga_meta = 0.0
	if gemela != null and is_instance_valid(gemela):
		gemela.cortar()


# Rajada del todo sin recitado (la que se abre al lanzar un conjuro que ya venia recitado).
func entera() -> void:
	_carga = 1.0
	carga_meta = 1.0
	if gemela != null and is_instance_valid(gemela):
		gemela._carga = 1.0
		gemela.carga_meta = 1.0


func abrir() -> void:
	carga_meta = 1.0
	_t_abre = _t


func cerrar() -> void:
	if _t_cierra < 0.0:
		_t_cierra = _t


func abierta() -> float:        # 0..1 lo abierta que esta
	if _t_abre < 0.0:
		return 0.0
	var k: float = clampf((_t - _t_abre - T_MANOS * 0.7) / T_TIRA, 0.0, 1.0)
	# primero un tiron que apenas la abre, luego ceden los labios y se abre de golpe
	var ap: float = 0.14 * smoothstep(0.0, 0.25, k)
	if k > 0.38:
		var q: float = (k - 0.38) / 0.62
		ap = lerpf(0.14, 1.0, 1.0 - pow(1.0 - q, 3.0))
	if _t_cierra >= 0.0:
		ap *= 1.0 - smoothstep(0.0, 1.0, clampf((_t - _t_cierra) / T_SUELTA, 0.0, 1.0))
	return ap


func _montar() -> void:
	z_as_relative = false
	z_index = Ab.Mod.Z_RAYOS_TORMENTA - 120   # por DEBAJO de los trozos de los gusanos (salen de ella, por delante)
	_fondo = load("res://scripts/fx/magia_mayor/eclipse_fondo_gusanos.gd").new(_rng.seed, 2)
	_capa = Node2D.new()
	add_child(_capa)
	_capa.draw.connect(_pintar)
	CapaPixel.meter(_capa, true)
	# quiebros secos: tramos RECTOS entre unos pocos puntos que saltan a un lado y a otro (una grieta, no una linea que ondula)
	var ctrl: Array = []
	for i in N / 3 + 2:
		ctrl.append((1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(2.0, 8.0))
	for i in N + 1:
		var f: float = float(i) / 3.0
		_eje.append(lerpf(float(ctrl[int(f)]), float(ctrl[int(f) + 1]), f - floorf(f)))
		_jit.append(_rng.randf_range(0.75, 1.25))
	# las grietas finas que salen, que se bifurcan (como un cristal que se raja)
	var tam: float = clampf(alto / 160.0, 0.35, 1.0)   # las pequeñas (engendros): menos grietitas y mas cortas
	for i in int(18.0 * tam * tam):
		var s: float = _rng.randf_range(-0.9, 0.9)
		var lado: float = -1.0 if i % 2 == 0 else 1.0
		var d := Vector2(lado, _rng.randf_range(-0.9, 0.9)).normalized()
		var pts: Array = []
		var p := Vector2.ZERO
		for j in _rng.randi_range(2, 4):
			p += d.rotated(_rng.randf_range(-0.8, 0.8)) * _rng.randf_range(4.0, 9.0) * tam
			pts.append(p)
		var fork: Array = []
		if _rng.randf() < 0.6:
			var q: Vector2 = pts[0]
			var d2: Vector2 = d.rotated(_rng.randf_range(0.6, 1.1) * (-1.0 if _rng.randf() < 0.5 else 1.0))
			for j in 2:
				q += d2.rotated(_rng.randf_range(-0.5, 0.5)) * _rng.randf_range(3.0, 7.0) * tam
				fork.append(q)
		_ramas.append({"s": s, "pts": pts, "fork": fork, "lado": lado})
	for i in _n_manos:
		_manos.append({"s": _rng.randf_range(-0.72, 0.72), "lado": -1.0 if i % 2 == 0 else 1.0,
			"t": _rng.randf_range(0.0, T_MANOS), "dedos": 4 if _rng.randf() < 0.7 else 3, "esc": _rng.randf_range(0.9, 1.2) * clampf(alto / 160.0, 0.6, 1.0)})
	for i in 40:
		_estrellas.append({"s": _rng.randf_range(-0.9, 0.9), "x": _rng.randf_range(-0.85, 0.85), "f": _rng.randf_range(0.0, TAU)})


func _process(delta: float) -> void:
	delta *= ritmo
	_t += delta
	# crece frase a frase (despacio, como si costase) y se encoge mas deprisa si se la cortan
	if _carga < carga_meta:
		_carga = minf(_carga + delta * 1.1, carga_meta)
	elif _carga > carga_meta:
		_carga = maxf(_carga - delta * (1.6 if _cortada else 1.0), carga_meta)
	if _t_cierra >= 0.0 and _t > _t_cierra + T_SUELTA:
		carga_meta = 0.0
		_carga = maxf(_carga - delta / T_APAGA * 2.0, 0.0)
	if (_cortada or _t_cierra >= 0.0) and _carga <= 0.0:
		queue_free()
		return
	_capa.queue_redraw()


# un punto de la raja: s en -1 (arriba) .. 1 (abajo); 'w' = cuanto se aparta del eje (en su perpendicular)
func _punto(s: float, w: float = 0.0) -> Vector2:
	var f: float = (s + 1.0) * 0.5 * float(N)
	var i: int = clampi(int(f), 0, N - 1)
	var x: float = lerpf(float(_eje[i]), float(_eje[i + 1]), f - float(i))
	return Vector2(0.0, s * alto * 0.5).rotated(_inclina) + Vector2(x + w, 0.0).rotated(_inclina)


# un desvio de las grietas finas, girado con la raja (y aplastado si esta tumbada)
func _gira(p: Vector2) -> Vector2:
	return p.rotated(_inclina)


func _ancho(s: float, ap: float) -> float:
	var f: float = (s + 1.0) * 0.5 * float(N)
	var i: int = clampi(int(f), 0, N - 1)
	var j: float = lerpf(float(_jit[i]), float(_jit[i + 1]), f - float(i))
	# de medio lado: la boca se ve estrecha, un huso; mas ancha por el medio
	return alto * _ancho_f * ap * pow(maxf(cos(s * PI * 0.5), 0.0), _llena) * j


func _pintar() -> void:
	var ci: CanvasItem = _capa
	var largo: float = _carga
	if largo <= 0.01:
		return
	var ap: float = abierta()
	var pulso: float = 0.5 + 0.5 * sin(_t * 9.0)
	var tramo: Array = []
	for i in N + 1:
		var s: float = -1.0 + 2.0 * float(i) / float(N)
		if absf(s) <= largo:
			tramo.append(s)
	if tramo.size() < 2:
		return
	# LA GRIETA CERRADA: halo azul, filo ambar, alma clara; y las grietas finas que salen
	for r0 in _ramas:
		if absf(float(r0["s"])) > largo * 0.95:
			continue
		# salen del LABIO (abierta, desde su borde: la raja sigue rajando el suelo de alrededor)
		var o: Vector2 = _punto(r0["s"], _ancho(float(r0["s"]), ap) * float(r0["lado"]))
		var esc_r: float = 1.0 + ap * 1.6
		for camino in [r0["pts"], r0["fork"]]:
			var prev: Vector2 = o if camino == r0["pts"] or (r0["pts"] as Array).is_empty() else o + _gira(r0["pts"][0]) * esc_r
			for p in camino:
				var q: Vector2 = o + _gira(p) * esc_r
				ci.draw_line(prev, q, Ab.VIOLETA, 1.0)
				prev = q
	var linea := PackedVector2Array()
	for s in tramo:
		linea.append(_punto(s))
	ci.draw_polyline(linea, Ab.NEGRO, 5.0 + 2.0 * _carga)
	ci.draw_polyline(linea, Ab.VIOLETA, 3.0)
	ci.draw_polyline(linea, Ab.AZUL_VIVO if pulso > 0.4 else Ab.AZUL, 1.0)
	for e in [tramo[0], tramo[tramo.size() - 1]]:   # chispas en las puntas, por donde crece
		var pe: Vector2 = _punto(e)
		ci.draw_rect(Rect2(pe + Vector2(-1.5, -1.5) + Vector2(sin(_t * 23.0), cos(_t * 19.0)) * 2.0, Vector2(3, 3)), Ab.AZUL_VIVO)
	if ap <= 0.005:
		_manos_pintar(ci, 0.0)
		return
	# ABIERTA: los labios irregulares; dentro, el espacio
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for s in tramo:
		var w: float = _ancho(s, ap)
		izq.append(_punto(s, -w))
		der.append(_punto(s, w))
	var boca := PackedVector2Array(izq)
	var vuelta := PackedVector2Array(der)
	vuelta.reverse()
	boca.append_array(vuelta)
	Ab._poli(ci, boca, Ab.NEGRO)
	var dentro := PackedVector2Array()
	for s in tramo:
		dentro.append(_punto(s, -_ancho(s, ap) * 0.55))
	for i in range(tramo.size() - 1, -1, -1):
		dentro.append(_punto(tramo[i], _ancho(tramo[i], ap) * 0.4))
	Ab._poli(ci, dentro, Ab.NOCHE)
	_fondo.pintar(ci, boca, _caja_de(boca), _t)
	# (13/12, el jefe: "esa linea no tiene mucho sentido") sin veta por dentro: solo el vacio con sus estrellas
	for st in _estrellas:
		var s2: float = st["s"]
		if absf(s2) > largo:
			continue
		var p2: Vector2 = _punto(s2, _ancho(s2, ap) * float(st["x"]))
		var tw: float = sin(_t * 5.0 + float(st["f"]))
		if tw > -0.3:
			ci.draw_rect(Rect2(p2, Vector2(2, 2)), Ab.AZUL_VIVO if tw > 0.5 else Ab.VIOLETA)
	# el filo de oro y los rayitos que saltan de los labios (cambian cada poco)
	var paso: int = int(_t * 14.0)
	var g := RandomNumberGenerator.new()
	for lab in [izq, der]:
		ci.draw_polyline(lab, Ab.NEGRO, 6.0)
		ci.draw_polyline(lab, Ab.VIOLETA, 3.0)
		ci.draw_polyline(lab, Ab.AZUL_VIVO, 1.0)
	for i in int(16.0 * clampf(alto / 160.0, 0.35, 1.0)):
		g.seed = paso * 97 + i * 13
		var s3: float = g.randf_range(-0.85, 0.85) * largo
		var ld: float = -1.0 if i % 2 == 0 else 1.0
		var o3: Vector2 = _punto(s3, _ancho(s3, ap) * ld)
		var d3: Vector2 = Vector2(ld, g.randf_range(-0.9, 0.9)).normalized().rotated(_inclina)
		var prev3: Vector2 = o3
		for j in 3:
			var q3: Vector2 = prev3 + d3.rotated(g.randf_range(-0.9, 0.9)) * g.randf_range(3.0, 7.0) * (0.4 + ap)
			ci.draw_line(prev3, q3, Ab.AZUL_VIVO if j == 0 else Ab.VIOLETA, 1.0)
			prev3 = q3
	_manos_pintar(ci, ap)


# LAS MANOS (ref_37), de medio lado: la palma dentro de la raja; los dedos salen por encima del labio, se doblan hacia
# fuera y agarran; luego tiran (el labio se va con ellas).
func _manos_pintar(ci: CanvasItem, ap: float) -> void:
	if _t_abre < 0.0:
		return
	var suelta: float = clampf((_t - _t_cierra) / T_SUELTA, 0.0, 1.0) if _t_cierra >= 0.0 else 0.0
	var tira: float = clampf((_t - _t_abre - T_MANOS * 0.7) / T_TIRA, 0.0, 1.0)
	for m in _manos:
		var s: float = m["s"]
		if absf(s) > _carga * 0.9:
			continue
		var sale: float = clampf((_t - _t_abre - float(m["t"])) / 0.18, 0.0, 1.0) * (1.0 - suelta)
		if sale <= 0.0:
			continue
		var ld: float = m["lado"]
		var esc: float = m["esc"]
		var borde: Vector2 = _punto(s, _ancho(s, ap) * ld)
		var fuera: Vector2 = Vector2(ld, 0.0).rotated(_inclina)
		var largo_eje: Vector2 = Vector2(0.0, 1.0).rotated(_inclina)
		# el esfuerzo: tiemblan mientras tiran
		var tiembla: Vector2 = fuera * sin(_t * 70.0 + s * 9.0) * 1.2 * (1.0 if tira > 0.0 and tira < 1.0 else 0.0)
		var nd: int = m["dedos"]
		# (13/12) grandes y palidas, con contorno negro: sobre el filo de oro y el espacio oscuro se leen
		for k in nd:
			var o: Vector2 = borde + tiembla + largo_eje * (float(k) - float(nd - 1) * 0.5) * 6.5 * esc - fuera * 5.0
			var nudillo: Vector2 = o + fuera * 11.0 * esc * sale - largo_eje * 1.0
			var dobla: float = 0.4 + 0.6 * sale
			var punta: Vector2 = nudillo + (fuera * 0.35 + Vector2(0, 1.0)).normalized() * 7.0 * esc * dobla
			ci.draw_line(o, nudillo, Ab.NEGRO, 8.0)
			ci.draw_line(nudillo, punta, Ab.NEGRO, 8.0)
			ci.draw_line(o, nudillo, Ab.CARNE, 5.0)
			ci.draw_line(nudillo, punta, Ab.CARNE, 5.0)
			ci.draw_line(o - largo_eje * 1.5, nudillo - largo_eje * 1.5, Ab.LILA, 1.5)   # la luz por encima
			ci.draw_rect(Rect2(nudillo - Vector2(1.5, 1.5), Vector2(3, 3)), Ab.SOMBRA)      # el nudillo, con su arruga
			ci.draw_rect(Rect2(punta - Vector2(1.5, -0.5), Vector2(3, 3)), Ab.LILA)      # la uña-garra
		# el pulgar, mas corto, por debajo
		var pb: Vector2 = borde + tiembla + largo_eje * (float(nd) * 0.5 + 0.7) * 6.5 * esc - fuera * 4.0
		var pt: Vector2 = pb + (fuera + largo_eje * 0.7).normalized() * 8.0 * esc * sale
		ci.draw_line(pb, pt, Ab.NEGRO, 8.0)
		ci.draw_line(pb, pt, Ab.CARNE, 5.0)
		ci.draw_rect(Rect2(pt - Vector2(1.5, 1.5), Vector2(3, 3)), Ab.LILA)


static func _caja_de(pp: PackedVector2Array) -> Rect2:
	var c := Rect2(pp[0], Vector2.ZERO)
	for p in pp:
		c = c.expand(p)
	return c
