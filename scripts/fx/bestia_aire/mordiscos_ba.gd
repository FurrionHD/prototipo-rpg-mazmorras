# ============================================================
# MORDISCOS Y CHILLIDOS: mordisco, dientes, mandibula, tiras, poligonos, polvo, chillido, estela y temblor
# (tema de bestia_aire.gd; llega a la capa por _ba)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/bestia_aire.gd")

var _ba   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ba = capa


const SONIDO := Color(0.86, 0.82, 1.0)
const BOCA := Color(0.16, 0.04, 0.05)
var _boca: Vector2 = Vector2.RIGHT    # el eje en el que se cierran las mandibulas (el del mordisco, variado)


# ------------------------------------------------------------
#  EL MORDISCO
# ------------------------------------------------------------
# Dos mandibulas, una a cada lado del eje, que se cierran hacia el. Mientras viaja el golpe (t < 0) se van
# juntando, cada vez mas deprisa; en el golpe chocan (destello) y tiran un pelin hacia quien muerde; luego se van.
func _mordisco(capa: Node2D) -> void:
	var perp: Vector2 = _boca
	var cierre: float    # 0 = abiertas del todo, 1 = cerradas
	var alfa: float = 1.0
	var tiron := Vector2.ZERO
	if _ba._t < 0.0:
		var u: float = clampf(1.0 + _ba._t / _ba.golpes_ba._viaje, 0.0, 1.0)
		cierre = u * u
		alfa = clampf(u * 3.0, 0.0, 1.0)
	else:
		cierre = 1.0
		var kt: float = clampf(_ba._t / (Mod.T_CERRADO * _ba._lento), 0.0, 1.0)
		tiron = -_ba.golpes_ba._eje * _ba._tam * 0.35 * sin(PI * minf(kt * 1.6, 1.0))
		alfa = 1.0 - smoothstep(Mod.T_CERRADO * _ba._lento, (Mod.T_CERRADO + Mod.T_IRSE) * _ba._lento, _ba._t)
	if capa == _ba._brillo:
		if _ba._t >= 0.0 and _ba._t < 0.14:
			BarridoAire.destello(capa, _ba._hasta + tiron, _ba._tam * 0.9, Color(1.0, 0.95, 0.85, 0.85 * (1.0 - _ba._t / 0.14)),
				_boca.angle())
		return
	if capa != _ba._delante:
		return
	# EL REBOTE: al llegar a tope la boca afloja un pelin en vez de quedarse clavada (como en la fila).
	if _ba._t > 0.03 and _ba._t < 0.1:
		cierre = 1.0 - 0.14 * sin((_ba._t - 0.03) / 0.07 * PI)
	# LA YUGULAR: al cerrar, el DESTELLO ROJO en estrella de la fila (va UN sitio y con todo). Detras de los dientes y
	# sin mezcla aditiva: sumado sobre el fondo el rojo salia naranja.
	if _ba.modo == Mod.Modo.YUGULAR and _ba._t >= 0.0 and _ba._t < 0.26:
		var kd: float = _ba._t / 0.26
		BarridoAire.destello(capa, _ba._hasta + tiron, _ba._tam * lerpf(1.5, 2.1, kd), Color(0.90, 0.10, 0.12, 0.9 * (1.0 - kd)),
			_boca.angle() + PI * 0.125)
	# LOS PALETOS DE LA FILA (lo pidio el usuario, 28/09: las medias lunas, para el acechador): dos hileras de
	# dientes que se cierran, cada una de un lado de la linea del mordisco -- la de arriba del lado de quien muerde.
	var media: float = _ba._tam
	var largo_max: float = media * 0.85
	var sep: float = lerpf(largo_max * 1.6, -largo_max * 0.12, cierre)
	var fila: Vector2 = Vector2(-perp.y, perp.x)   # a lo largo de cada hilera
	var c: Vector2 = _ba._hasta + tiron
	for d in _P_PALETOS_ARRIBA:
		_diente(capa, c, fila, perp, media, largo_max, sep, d, alfa)
	for d in _P_PALETOS_ABAJO:
		_diente(capa, c, fila, -perp, media, largo_max, sep, d, alfa)
	# LO QUE DEJA: los dos agujeros de los paletos, con su gota escurriendo.
	if _ba._t >= 0.0 and cierre > 0.85:
		for s in [-1.0, 1.0]:
			var p: Vector2 = c + fila * (0.13 * media * s)
			Mod._TCharcosBa._bola(capa, p, maxf(1.6, largo_max * 0.2), Color(Mod._TGolpesBa.SANGRE, 0.95 * alfa))
			BarridoAire.cometa(capa, p, p + Vector2(0.0, largo_max * 0.55), maxf(1.2, largo_max * 0.16),
				Color(Mod._TGolpesBa.SANGRE, 0.6 * alfa))


# ROEDOR (la tabla de la fila, capa_hechizos._P_PALETOS_*): dos PALETOS anchos de punta recta que dominan la
# boca y dientecitos a los lados. Cada diente: [off_x (-1..1 sobre media boca), semiancho, largo, inclinacion, punta].
const _P_PALETOS_ARRIBA := [
	[-0.165, 0.160, 1.00, 0.0, 0.05], [0.165, 0.160, 1.00, 0.0, 0.05],
	[-0.44, 0.070, 0.34, 0.0, 0.35], [0.44, 0.070, 0.34, 0.0, 0.35],
	[-0.60, 0.065, 0.28, 0.0, 0.35], [0.60, 0.065, 0.28, 0.0, 0.35],
	[-0.75, 0.060, 0.22, 0.0, 0.40], [0.75, 0.060, 0.22, 0.0, 0.40],
]
const _P_PALETOS_ABAJO := [
	[-0.145, 0.140, 0.72, 0.0, 0.08], [0.145, 0.140, 0.72, 0.0, 0.08],
	[-0.40, 0.065, 0.28, 0.0, 0.35], [0.40, 0.065, 0.28, 0.0, 0.35],
	[-0.56, 0.060, 0.24, 0.0, 0.35], [0.56, 0.060, 0.24, 0.0, 0.35],
	[-0.71, 0.055, 0.20, 0.0, 0.40], [0.71, 0.055, 0.20, 0.0, 0.40],
]


# UN DIENTE de una hilera. 'crece' = hacia donde crece (hacia la otra hilera). La mandibula va CURVADA: abre por el
# centro y en las comisuras casi se tocan (sin eso, dos rejas paralelas). Sin lineas: el contorno es el mismo diente
# un poco mas grande y oscuro detras (filo duro).
func _diente(ci: CanvasItem, centro: Vector2, fila: Vector2, crece: Vector2, media: float, largo_max: float,
		sep: float, d: Array, alfa: float) -> void:
	var x: float = float(d[0]) * media
	var w: float = float(d[1]) * media
	var largo: float = float(d[2]) * largo_max
	var incl: float = float(d[3]) * largo
	var k: float = float(d[0])
	# La ENCIA va detras de los dientes: 'sep' es el hueco entre las PUNTAS de los paletos, asi que al cerrar se
	# tocan las puntas y no se montan una hilera entera sobre la otra (salia una cruz).
	var base: Vector2 = centro + fila * x - crece * (sep * 0.5 + largo_max) * (1.0 - 0.3 * k * k)
	var pta: Vector2 = base + fila * incl + crece * largo
	var w2: float = w * lerpf(0.78, 0.05, float(d[4]))
	var pts := PackedVector2Array([base - fila * w, base + fila * w, pta + fila * w2, pta - fila * w2])
	var borde: float = maxf(0.35, w * 0.18)
	var fuera := PackedVector2Array([base - fila * (w + borde) - crece * borde, base + fila * (w + borde) - crece * borde,
		pta + fila * (w2 + borde) + crece * borde, pta - fila * (w2 + borde) + crece * borde])
	_poligono(ci, fuera, Color(Mod._TGolpesBa.ENCIA, 0.8 * alfa))
	_poligono(ci, pts, Color(Mod._TGolpesBa.HUESO, alfa))


# Una MANDIBULA: media luna llena (la boca, oscura, con un halo difuminado detras) y los colmillos de hueso
# apuntando hacia 'hacia' (el eje del mordisco). 'c' = el centro de su filo.
func _mandibula(ci: CanvasItem, c: Vector2, hacia: Vector2, alfa: float) -> void:
	if alfa <= 0.01:
		return
	var r: float = _ba._tam
	var lado := Vector2(-hacia.y, hacia.x)
	var abre: float = deg_to_rad(62.0)
	# La media luna: el arco de fuera (lejos del eje) y el de dentro (el filo), mas plano.
	var fuera := PackedVector2Array()
	var dentro := PackedVector2Array()
	var n: int = 12
	# Los dos arcos con el MISMO lado en cada punto (antes uno iba al reves que el otro, la media luna salia
	# cruzada y no se pintaba): el de fuera abombado hacia atras, el del filo casi recto.
	for i in n + 1:
		var a: float = lerpf(-abre, abre, float(i) / float(n))
		var lat: Vector2 = lado * sin(a) * r * 0.55
		fuera.append(c + lat - hacia * (cos(a) * r * 0.6 + r * 0.05))
		dentro.append(c + lat - hacia * cos(a) * r * 0.12)
	# EL HALO: la misma media luna un poco mas grande y casi transparente (el difuminado del filo).
	var halo_f := PackedVector2Array()
	var halo_d := PackedVector2Array()
	for i in fuera.size():
		halo_f.append(c + (fuera[i] - c) * 1.3)
		halo_d.append(c + (dentro[i] - c) * 1.1)
	_tira(ci, halo_f, halo_d, Color(BOCA, 0.28 * alfa))
	_tira(ci, fuera, dentro, Color(BOCA, 0.9 * alfa))
	# LOS COLMILLOS, del filo hacia dentro: el del medio mas corto, los dos de las puntas (los caninos) largos.
	var dientes: int = 5
	for k in dientes:
		var u: float = (float(k) + 0.5) / float(dientes)
		var i0: int = int(u * float(n))
		var base: Vector2 = dentro[i0]
		var ancho_d: float = r * 0.13
		var largo_d: float = r * (0.42 if k == 0 or k == dientes - 1 else 0.24)
		var b1: Vector2 = base - lado * ancho_d
		var b2: Vector2 = base + lado * ancho_d
		var punta: Vector2 = base + hacia * largo_d
		_poligono(ci, PackedVector2Array([b1, b2, punta]), Color(Mod._TGolpesBa.HUESO_SOMBRA, alfa))
		_poligono(ci, PackedVector2Array([b1 + lado * ancho_d * 0.35, b2, punta]), Color(Mod._TGolpesBa.HUESO, alfa))


# La banda entre dos arcos del mismo numero de puntos, en triangulos sueltos (no hay que triangular).
static func _tira(ci: CanvasItem, a: PackedVector2Array, b: PackedVector2Array, col: Color) -> void:
	if a.size() < 2 or a.size() != b.size() or col.a <= 0.0:
		return
	var pv := PackedVector2Array()
	pv.append_array(a)
	pv.append_array(b)
	var pc := PackedColorArray()
	pc.resize(pv.size())
	pc.fill(col)
	var n: int = a.size()
	var pi := PackedInt32Array()
	for i in n - 1:
		pi.append_array([i, i + 1, n + i, i + 1, n + i + 1, n + i])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


static func _poligono(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3 or col.a <= 0.0:
		return
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tri.is_empty():
		return
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), tri, pts, cols)


# ------------------------------------------------------------
#  EL POLVO DEL ATERRIZAJE (Frenesi)
# ------------------------------------------------------------
func _polvo(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var k: float = clampf(_ba._t / Mod.T_POLVO, 0.0, 1.0)
	var apaga: float = 1.0 - smoothstep(Mod.T_POLVO, Mod.T_POLVO + 0.7, _ba._t)
	if capa == _ba._suelo:
		# La mancha oscura del golpe en el suelo, que se va.
		Mod._TCharcosBa._bola(capa, _ba._o, _ba.golpes_ba._r * 0.45 * (0.6 + 0.4 * k), Color(0.2, 0.16, 0.12, 0.35 * apaga))
		return
	if capa != _ba._delante:
		return
	# EL ANILLO DE POLVO: bocanadas que salen del centro hacia el borde, se hinchan y se desvanecen.
	for p in _ba.charcos_ba._puffs:
		var u: float = float(p["u"]) * (1.0 - pow(1.0 - k, 2.0))
		var c: Vector2 = _ba._o + Vector2(cos(float(p["a"])), sin(float(p["a"]))) * _ba.golpes_ba._r * u \
			+ Vector2(0.0, -float(p["sube"]) * k * Mod._TGolpesBa.K)
		var rr: float = _ba.golpes_ba._r * float(p["tam"]) * (0.5 + 0.9 * k)
		Mod._TCharcosBa._bola(capa, c, rr * 1.25, Color(Mod.POLVO, 0.22 * apaga))
		Mod._TCharcosBa._bola(capa, c + Vector2(-rr * 0.2, -rr * 0.25), rr * 0.8, Color(Mod._TGolpesBa.POLVO_CLARO, 0.35 * apaga))
	# Unas piedrecitas que saltan y caen.
	for s in _ba.charcos_ba._piedras:
		var kv: float = clampf(_ba._t / 0.5, 0.0, 1.0)
		if kv >= 1.0:
			continue
		var d := Vector2(cos(float(s["a"])), sin(float(s["a"])) * Mod._TGolpesBa.K)
		var p2: Vector2 = _ba._o + d * float(s["v"]) * 0.5 * kv - Vector2(0.0, float(s["sube"]) * 4.0 * kv * (1.0 - kv) * Mod._TGolpesBa.K)
		Mod._TCharcosBa._bola(capa, p2, float(s["tam"]), Color(0.3, 0.25, 0.2, 1.0 - kv))


# ------------------------------------------------------------
#  EL CHILLIDO (rey rata)
# ------------------------------------------------------------
# El Grito del mandoble (BarridoAire._grito) en AGUDO: cuatro frentes mas finos y mas seguidos, y ninguno es un
# arco limpio: vibran (una onda fina que les corre por encima). Filo duro claro por fuera, que se difumina hacia
# dentro, y un halo tenue por delante. En el tramo de cerca (forma_tramos: ahi pega mas) van mas gruesos y vivos.
func _chillido(capa: Node2D) -> void:
	if capa != _ba._delante or _ba._t < 0.0 or _ba.forma == null:
		return
	var mitad: float = deg_to_rad(_ba.forma.apertura * 0.5)
	var a0: float = _ba.golpes_ba._dir.angle() - mitad
	var a1: float = _ba.golpes_ba._dir.angle() + mitad
	var cerca: float = _ba.golpes_ba._r * 0.6
	var alto := Vector2(0.0, -4.0)
	for k in 4:
		var tk: float = _ba._t - float(k) * Mod.T_ENTRE_CH
		if tk < 0.0:
			continue
		var prog: float = clampf(tk / Mod.T_ONDA_CH, 0.0, 1.0)
		var rf: float = _ba.golpes_ba._r * prog
		var apaga: float = clampf((tk - Mod.T_ONDA_CH) / 0.15, 0.0, 1.0)
		var tramo: float = 1.0 if rf <= cerca else lerpf(1.0, 0.55, (rf - cerca) / maxf(_ba.golpes_ba._r - cerca, 1.0))
		var alfa: float = (0.8 - 0.12 * float(k)) * tramo * (1.0 - 0.3 * prog) * (1.0 - apaga)
		if alfa <= 0.0 or rf < 3.0:
			continue
		var grueso: float = lerpf(2.5, 5.5, prog) * (1.2 if rf <= cerca else 0.9)
		var ondula: float = 1.4 * (0.5 + prog)
		var n: int = 32
		for i in n:
			var s0: float = float(i) / float(n)
			var s1: float = float(i + 1) / float(n)
			var borde0: float = sin(s0 * PI)
			var borde1: float = sin(s1 * PI)
			var d0 := Vector2(cos(lerpf(a0, a1, s0)), sin(lerpf(a0, a1, s0)))
			var d1 := Vector2(cos(lerpf(a0, a1, s1)), sin(lerpf(a0, a1, s1)))
			var w0: float = rf + sin(s0 * 40.0 + _ba._t * 80.0 + float(k) * 1.9) * ondula
			var w1: float = rf + sin(s1 * 40.0 + _ba._t * 80.0 + float(k) * 1.9) * ondula
			var f0: Vector2 = _ba._o + d0 * w0 + alto
			var f1: Vector2 = _ba._o + d1 * w1 + alto
			var i0: Vector2 = _ba._o + d0 * maxf(w0 - grueso, 0.0) + alto
			var i1: Vector2 = _ba._o + d1 * maxf(w1 - grueso, 0.0) + alto
			var h0: Vector2 = _ba._o + d0 * (w0 + grueso * 0.7) + alto
			var h1: Vector2 = _ba._o + d1 * (w1 + grueso * 0.7) + alto
			var c0 := Color(Color.WHITE, alfa * borde0)
			var c1 := Color(Color.WHITE, alfa * borde1)
			var nada := Color(SONIDO, 0.0)
			# El cuerpo del frente: del filo (claro y duro) a nada hacia dentro.
			capa.draw_primitive(PackedVector2Array([f0, f1, i1]), PackedColorArray([c0, c1, nada]), PackedVector2Array())
			capa.draw_primitive(PackedVector2Array([f0, i1, i0]), PackedColorArray([c0, nada, nada]), PackedVector2Array())
			# El halo por delante, tenue.
			var hc0 := Color(SONIDO, alfa * borde0 * 0.3)
			var hc1 := Color(SONIDO, alfa * borde1 * 0.3)
			capa.draw_primitive(PackedVector2Array([f0, f1, h1]), PackedColorArray([hc0, hc1, nada]), PackedVector2Array())
			capa.draw_primitive(PackedVector2Array([f0, h1, h0]), PackedColorArray([hc0, nada, nada]), PackedVector2Array())


# ------------------------------------------------------------
#  LA ESTELA DE LA YUGULAR
# ------------------------------------------------------------
# Polvo que se levanta al paso del cuerpo por la linea (va con el, como el rastro del Placaje) y una marca de
# arrastre en el suelo que se va.
func _estela(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var lat: Vector2 = _ba.golpes_ba._dir.orthogonal()
	for p in _ba.charcos_ba._puffs:
		var tp: float = _ba._t - float(p["u"]) * Mod.T_ESTELA
		if tp < 0.0 or tp > 0.75:
			continue
		var k: float = tp / 0.75
		var c: Vector2 = _ba._o + _ba.golpes_ba._dir * _ba._largo * float(p["u"]) + lat * _ba._ancho * float(p["v"]) * 0.6
		if capa == _ba._suelo:
			Mod._TCharcosBa._bola(capa, c, _ba._ancho * 0.4, Color(0.2, 0.16, 0.12, 0.28 * (1.0 - k)))
			continue
		if capa != _ba._delante:
			continue
		var rr: float = _ba._ancho * float(p["tam"]) * (0.6 + 0.8 * sqrt(k))
		var cc: Vector2 = c + Vector2(0.0, -float(p["sube"]) * k * Mod._TGolpesBa.K) - _ba.golpes_ba._dir * rr * 0.3 * k
		Mod._TCharcosBa._bola(capa, cc, rr * 1.25, Color(Mod.POLVO, 0.3 * (1.0 - k)))
		Mod._TCharcosBa._bola(capa, cc + Vector2(-rr * 0.2, -rr * 0.25), rr * 0.8, Color(Mod._TGolpesBa.POLVO_CLARO, 0.4 * (1.0 - k)))


# ------------------------------------------------------------
#  EL TEMBLOR (al que le pasa el Chillido)
# ------------------------------------------------------------
# Dos medias lunas de sonido a cada lado de la cabeza, ")" y "(", que vibran y se van abriendo mientras se apagan.
# EN PIXEL ART (04/11/2026): el sonido que le vibra a los lados de la cabeza es una hoja; este nodo solo mueve su dibujo.
func _temblor(capa: Node2D) -> void:
	if capa != _ba._delante or _ba._t < 0.0 or _ba.mudo or _ba.golpes_ba._sonido_puesto:
		return
	_ba.golpes_ba._sonido_puesto = true
	EfectoPixel.lanzar(_ba.get_parent(), "rey_rata", "temblor", _ba._hasta, 0, null, 0.0, -1.0, _ba._ritmo)
