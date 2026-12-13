# ============================================================
#  eclipse_suelo_roto.gd -- LA BRECHA DEL SUELO (13/12, el jefe con su referencia del suelo roto: "que este en el suelo como la de
#  la imagen; no esta abierta solo en una direccion, parece una grieta CIRCULAR IRREGULAR"). La gemela de la del cielo
#  (eclipse_brecha.gd): mismas frases, mismos colores, mismas manos.
#   1 MIENTRAS RECITA ('carga' 0..1): una grieta en LINEA de lado a lado del circulo (como la del cielo), que crece del centro
#     a las puntas, y luego las grietas que la rajan hacia fuera. Si le cortan el conjuro, se deshace marcha atras (cortar()).
#   2 abrir(): manos que agarran los labios de la linea tiran hacia fuera y la abren hasta la forma circular e irregular (el
#     jefe: "tiene que comenzar como una linea, si no las manos agarran de donde no hay nada"), con la pared de enfrente,
#     estrellas y trozos que caen. Por ahi entra el gusano y de ahi saldran los engendros.
#   3 cerrar(): se cierra hacia el centro y las grietas se apagan.
#  Vista en 3/4: todo aplastado de arriba a abajo (APLASTA). Pixel grueso (CapaPixel).
# ============================================================
extends Node2D

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")

const T_MANOS := 0.3
const T_ABRE := 0.65
const T_CIERRA := 0.45
const T_APAGA := 0.35
const APLASTA := 0.72
const NB := 24             # vertices del borde

var r: float = 140.0
var carga_meta: float = 0.0
var _carga: float = 0.0
var _t: float = 0.0
var _t_abre: float = -1.0
var _t_cierra: float = -1.0
var _cortada: bool = false
var _rng := RandomNumberGenerator.new()
var _fondo   # gusanos que nadan al fondo del vacio (eclipse_fondo_gusanos.gd)
var _borde: Array = []      # radio relativo de cada vertice del borde (mellado, en sierra)
var _linea: Array = []      # donde esta cada vertice con la grieta cerrada (sobre la linea)
var _hondo: Array = []      # lo honda que se ve la pared bajo cada vertice (irregular)
var _radiales: Array = []   # {i: vertice del borde de donde sale, pts: [...], fork: [...]}
var _trozos: Array = []
var _estrellas: Array = []
var _manos: Array = []
var _capa: Node2D
var ritmo: float = 1.0   # (13/12) el de la pelea (eclipse_brecha.ritmo)


static func crear(padre: Node, centro: Vector2, radio: float, semilla: int) -> Node2D:
	var s = load("res://scripts/fx/magia_mayor/eclipse_suelo_roto.gd").new()
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.position = centro
	s.r = radio
	s._rng.seed = semilla * 57 + 11
	padre.add_child(s)
	s._montar()
	return s


func cortar() -> void:
	_cortada = true
	carga_meta = 0.0


func abrir() -> void:
	carga_meta = 1.0
	_t_abre = _t


func cerrar() -> void:
	if _t_cierra < 0.0:
		_t_cierra = _t


func abierta() -> float:
	if _t_abre < 0.0:
		return 0.0
	var k: float = clampf((_t - _t_abre - T_MANOS) / T_ABRE, 0.0, 1.0)
	var ap: float = 1.0 - pow(1.0 - k, 2.5)
	if _t_cierra >= 0.0:
		ap *= 1.0 - smoothstep(0.0, 1.0, clampf((_t - _t_cierra) / T_CIERRA, 0.0, 1.0))
	return ap


func _montar() -> void:
	z_as_relative = false
	z_index = SueloRoto.Z_SUELO
	_fondo = load("res://scripts/fx/magia_mayor/eclipse_fondo_gusanos.gd").new(_rng.seed + 7, 3)
	_capa = Node2D.new()
	add_child(_capa)
	_capa.draw.connect(_pintar)
	CapaPixel.meter(_capa, true)
	for i in NB:
		_borde.append(_rng.randf_range(0.8, 0.95) * (1.0 + 0.07 * (1.0 if i % 2 == 0 else -1.0)))
		_hondo.append(_rng.randf_range(0.45, 1.25))
	for i in NB:   # cerrada: los dos labios juntos en la linea (el de arriba y el de abajo en el mismo sitio, con su quiebro)
		var x: float = _dir(i).x * float(_borde[i])
		var k: int = i if i <= NB / 2 else NB - i   # el vertice de arriba que le toca
		_linea.append(Vector2(x, (0.035 if k % 2 == 0 else -0.035) * (1.0 - absf(x))))
	for i in range(0, NB, 2):
		if _rng.randf() < 0.2:
			continue
		var d: Vector2 = _dir(i)
		var p0: Vector2 = d * float(_borde[i])
		var p: Vector2 = p0
		var pts: Array = []
		for j in _rng.randi_range(2, 4):
			p += d.rotated(_rng.randf_range(-0.5, 0.5)) * _rng.randf_range(0.07, 0.13)
			pts.append(p - p0)   # relativos a su vertice: cerrada salen de la linea, abierta del borde
		var fork: Array = []
		if _rng.randf() < 0.55:
			var q: Vector2 = pts[0] + p0
			var d2: Vector2 = d.rotated(_rng.randf_range(0.6, 1.0) * (-1.0 if _rng.randf() < 0.5 else 1.0))
			for j in 2:
				q += d2.rotated(_rng.randf_range(-0.4, 0.4)) * _rng.randf_range(0.05, 0.09)
				fork.append(q - p0)
		_radiales.append({"i": i, "pts": pts, "fork": fork})
	for i in 14:
		_trozos.append({"a": _rng.randf_range(0.0, TAU), "t": _rng.randf_range(0.0, 0.7), "giro": _rng.randf_range(-4.0, 4.0),
			"tam": _rng.randf_range(4.0, 8.0), "d": _rng.randf_range(0.7, 1.0)})
	for i in 50:
		var a: float = _rng.randf_range(0.0, TAU)
		_estrellas.append({"p": Vector2(cos(a), sin(a)) * sqrt(_rng.randf()) * 0.85, "f": _rng.randf_range(0.0, TAU)})
	for i in 8:   # en los labios, no en las puntas
		var mitad: int = NB / 2
		var vi: int = 2 + (i * 5 + _rng.randi_range(0, 1)) % (mitad - 3)
		_manos.append({"i": vi if i % 2 == 0 else NB - vi, "t": _rng.randf_range(0.0, T_MANOS * 0.8),
			"dedos": 4 if _rng.randf() < 0.7 else 3, "esc": _rng.randf_range(1.0, 1.3)})


func _process(delta: float) -> void:
	delta *= ritmo
	_t += delta
	if _carga < carga_meta:
		_carga = minf(_carga + delta * 1.1, carga_meta)
	elif _carga > carga_meta:
		_carga = maxf(_carga - delta * (1.6 if _cortada else 1.0), carga_meta)
	if _t_cierra >= 0.0 and _t > _t_cierra + T_CIERRA:
		carga_meta = 0.0
		_carga = maxf(_carga - delta / T_APAGA * 2.0, 0.0)
	if (_cortada or _t_cierra >= 0.0) and _carga <= 0.0:
		queue_free()
		return
	_capa.queue_redraw()


func _dir(i: int) -> Vector2:
	var a: float = TAU * float(i) / float(NB)
	return Vector2(cos(a), sin(a))


func _en(p: Vector2) -> Vector2:   # de unidades de r a pixeles, aplastado (3/4)
	return Vector2(p.x * r, p.y * r * APLASTA)


# un vertice del borde: con ap = 0 en la linea; con 1 en su sitio del circulo irregular
func _vert(i: int, ap: float = 1.0) -> Vector2:
	var j: int = i % NB
	return _en((_linea[j] as Vector2).lerp(_dir(j) * float(_borde[j]), ap))


func _pintar() -> void:
	var ci: CanvasItem = _capa
	if _carga <= 0.01:
		return
	var ap: float = abierta()
	var pulso: float = 0.5 + 0.5 * sin(_t * 9.0)
	# EL VACIO: crece de dentro afuera hasta el borde (el suelo de dentro se desmorona hacia el centro)
	if ap > 0.0:
		var hueco := PackedVector2Array()
		for i in NB:
			hueco.append(_vert(i, ap))
		Ab._poli(ci, hueco, Ab.NEGRO)
		_fondo.pintar(ci, hueco, _caja(hueco), _t)
		# la PARED de enfrente: bajo el borde de arriba se ve el canto del suelo, hacia abajo (hondura)
		# (13/12, el jefe: "muy recta" y "a la izquierda se ve la pared desde fuera") honda a saltos, y se va a cero hacia los
		# lados (solo se ve bajo el labio de ARRIBA)
		var hondo: float = r * 0.17 * ap
		for i in NB:
			var h0: float = hondo * float(_hondo[i]) * smoothstep(0.2, 0.65, -_dir(i).y)
			var h1: float = hondo * float(_hondo[(i + 1) % NB]) * smoothstep(0.2, 0.65, -_dir(i + 1).y)
			if h0 <= 0.5 and h1 <= 0.5:
				continue
			var a0: Vector2 = _vert(i, ap)
			var a1: Vector2 = _vert(i + 1, ap)
			var cara := PackedVector2Array([a0, a1, a1 + Vector2(0.0, h1), a0 + Vector2(0.0, h0)])
			Ab._poli(ci, cara, Ab.SOMBRA)
			if i % 2 == 0 and h0 > 3.0:
				ci.draw_line(a0 + Vector2(0.0, 2.0), a0 + Vector2(1.0, h0 * 0.8), Ab.CARNE, 1.0)
		for s in _estrellas:
			var p: Vector2 = _en((s["p"] as Vector2) * ap) + Vector2(0.0, hondo)
			var tw: float = sin(_t * 5.0 + float(s["f"]))
			if tw > -0.2 and Geometry2D.is_point_in_polygon(p, hueco):
				ci.draw_rect(Rect2(p, Vector2(2, 2)), Ab.AZUL_VIVO if tw > 0.5 else Ab.VIOLETA)
		var lab := PackedVector2Array(hueco)
		lab.append(hueco[0])
		ci.draw_polyline(lab, Ab.NEGRO, 6.0)
		ci.draw_polyline(lab, Ab.VIOLETA, 3.0)
		ci.draw_polyline(lab, Ab.AZUL_VIVO, 1.0)
		# rayitos que saltan del borde
		var g := RandomNumberGenerator.new()
		g.seed = int(_t * 14.0) * 97
		for k in 12:
			var i2: int = g.randi_range(0, NB - 1)
			var o: Vector2 = _vert(i2, ap)
			var d: Vector2 = _dir(i2)
			var prev: Vector2 = o
			for j in 3:
				var q: Vector2 = prev + _en(d.rotated(g.randf_range(-0.9, 0.9)) * g.randf_range(0.02, 0.05))
				ci.draw_line(prev, q, Ab.AZUL_VIVO if j == 0 else Ab.VIOLETA, 1.0)
				prev = q
	# LA GRIETA CERRADA: la linea, que crece del centro a las puntas con las frases
	if ap <= 0.0:
		var largo: float = clampf(_carga / 0.6, 0.0, 1.0) * r
		for i in NB / 2:
			var a: Vector2 = _vert(i, 0.0)
			var b: Vector2 = _vert(i + 1, 0.0)
			if minf(absf(a.x), absf(b.x)) > largo:
				continue
			if absf(a.x) > largo:
				a = b.lerp(a, (largo - absf(b.x)) / maxf(absf(a.x) - absf(b.x), 0.01))
			elif absf(b.x) > largo:
				b = a.lerp(b, (largo - absf(a.x)) / maxf(absf(b.x) - absf(a.x), 0.01))
			_tramo(ci, a, b, 1.0, pulso)
	# las grietas que la rajan hacia fuera (a partir de media carga); al abrir, mas anchas
	var fuera: float = clampf((_carga - 0.45) / 0.55, 0.0, 1.0)
	for rad in _radiales:
		var o: Vector2 = _vert(rad["i"], ap)
		if ap <= 0.0 and absf(o.x) > clampf(_carga / 0.6, 0.0, 1.0) * r:
			continue
		var prev: Vector2 = o
		var pts: Array = rad["pts"]
		for j in pts.size():
			if float(j) / float(pts.size()) >= fuera:
				break
			var q: Vector2 = o + _en(pts[j])
			_tramo(ci, prev, q, (0.6 - 0.15 * float(j)) * (1.0 + ap), pulso)
			prev = q
		if fuera > 0.6:
			var pf: Vector2 = o + _en(pts[0])
			for q2 in rad["fork"]:
				var q3: Vector2 = o + _en(q2)
				_tramo(ci, pf, q3, 0.2, pulso)
				pf = q3
	# los trozos del suelo que caen dentro mientras se abre
	for tz in _trozos:
		var kt: float = clampf((ap - float(tz["t"]) * 0.6) / 0.5, 0.0, 1.0)
		if kt <= 0.0 or kt >= 1.0:
			continue
		var p2: Vector2 = _en(Vector2(cos(float(tz["a"])), sin(float(tz["a"]))) * float(tz["d"]) * (1.0 - kt * 0.75)) + Vector2(0.0, r * 0.12 * kt)
		var tam: float = float(tz["tam"]) * (1.0 - kt * 0.6)
		var gi: float = float(tz["giro"]) * kt
		var lj := PackedVector2Array([p2 + Vector2(-tam, -tam * 0.4).rotated(gi), p2 + Vector2(tam * 0.8, -tam * 0.5).rotated(gi),
			p2 + Vector2(tam * 0.3, tam * 0.5).rotated(gi)])
		Ab._poli(ci, lj, Ab.NOCHE)
		var lc := PackedVector2Array(lj)
		lc.append(lj[0])
		ci.draw_polyline(lc, Ab.VIOLETA, 1.0)
	_manos_pintar(ci, ap)


func _tramo(ci: CanvasItem, a: Vector2, b: Vector2, peso: float, pulso: float) -> void:
	ci.draw_line(a, b, Ab.NEGRO, 3.0 + 3.0 * peso)
	ci.draw_line(a, b, Ab.VIOLETA, 1.0 + 1.5 * peso)
	if peso > 0.5:
		ci.draw_line(a, b, Ab.AZUL_VIVO if pulso > 0.35 else Ab.AZUL, 1.0)


# LAS MANOS: como las de la brecha del cielo; agarran el borde desde dentro y tiran hacia fuera, abriendo el vacio
func _manos_pintar(ci: CanvasItem, ap: float) -> void:
	if _t_abre < 0.0:
		return
	var suelta: float = clampf((_t - _t_cierra) / T_CIERRA, 0.0, 1.0) if _t_cierra >= 0.0 else 0.0
	var tira: float = clampf((_t - _t_abre - T_MANOS) / T_ABRE, 0.0, 1.0)
	for m in _manos:
		var sale: float = clampf((_t - _t_abre - float(m["t"])) / 0.18, 0.0, 1.0) * (1.0 - suelta)
		if sale <= 0.0:
			continue
		var i: int = m["i"]
		var esc: float = m["esc"]
		# agarran el labio de la linea y se van con el: hacia arriba o hacia abajo, y abierta, hacia fuera del circulo
		var borde: Vector2 = _vert(i, ap)
		var d: Vector2 = _dir(i)
		var fuera: Vector2 = Vector2(0.0, signf(d.y)).lerp(Vector2(d.x, d.y * APLASTA).normalized(), ap).normalized()
		var lado_eje: Vector2 = Vector2(-fuera.y, fuera.x)
		var tiembla: Vector2 = fuera * sin(_t * 70.0 + float(i)) * 1.2 * (1.0 if tira > 0.0 and tira < 1.0 else 0.0)
		var nd: int = m["dedos"]
		for k in nd:
			var o: Vector2 = borde + tiembla + lado_eje * (float(k) - float(nd - 1) * 0.5) * 6.5 * esc - fuera * 5.0
			var nudillo: Vector2 = o + fuera * 11.0 * esc * sale
			var punta: Vector2 = nudillo + (fuera * 0.5 + Vector2(0, 0.8)).normalized() * 7.0 * esc * (0.4 + 0.6 * sale)
			ci.draw_line(o, nudillo, Ab.NEGRO, 8.0)
			ci.draw_line(nudillo, punta, Ab.NEGRO, 8.0)
			ci.draw_line(o, nudillo, Ab.CARNE, 5.0)
			ci.draw_line(nudillo, punta, Ab.CARNE, 5.0)
			ci.draw_line(o - lado_eje * 1.5, nudillo - lado_eje * 1.5, Ab.LILA, 1.5)
			ci.draw_rect(Rect2(nudillo - Vector2(1.5, 1.5), Vector2(3, 3)), Ab.SOMBRA)
			ci.draw_rect(Rect2(punta - Vector2(1.5, -0.5), Vector2(3, 3)), Ab.LILA)


static func _caja(pp: PackedVector2Array) -> Rect2:
	var c := Rect2(pp[0], Vector2.ZERO)
	for p in pp:
		c = c.expand(p)
	return c
