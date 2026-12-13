# ============================================================
# LA TORMENTA: el nubarron, la lluvia, el suelo empapado y los rayos (tema de magia_mayor.gd; llega a la capa por _mm)
# (13/12, rehecha entera: "la nube es fea de pelotas") Antes era un disco visto desde arriba que tapaba a todos. Ahora es un
# NUBARRON con volumen (nube_tormenta.gdshader) que cuelga POR ENCIMA del circulo, girando; debajo se ve a todo el mundo: la
# lluvia en cortina, el suelo empapado que marca el area y los rayos, largos, de la panza a los pies.
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")
const SHADER := preload("res://scripts/fx/magia_mayor/nube_tormenta.gdshader")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const T_LLUEVE_TORMENTA := 1.75  # lo que llueve (los 20 golpes caen en ~1,3 s)
const T_CAE_GOTA := 0.26
const N_GOTAS := 130
const SOMBRA := Color(0.05, 0.07, 0.16)
const GOTA := Color(0.62, 0.8, 1.0)
const GOTA_CLARA := Color(0.9, 0.97, 1.0)


# LO ALTA QUE CUELGA la panza sobre el centro del circulo, y lo que mide la nube (medio ancho, y un radio de alto).
static func alto(r: float) -> float:
	return clampf(r * 0.95, 64.0, 108.0)


static func medidas(r: float) -> Vector2:
	var w: float = clampf(r * 1.05 + 10.0, 74.0, 150.0)
	return Vector2(w, w * 0.46)


var giro0: float = 0.0      # (13/12, nube_queda.gd) para que la nube que se queda y la que descarga giren seguidas
var vela: float = 1.0       # 0 = escondida mientras alguien actua (solo queda la marca del suelo)
var fundido: float = 1.0    # y lo que se ve la que se queda


func giro() -> float:
	return _mm._t * 1.3 + giro0


func quieta() -> bool:
	return _mm.modo == Mod.Modo.NUBE_QUEDA


# Ya esta formada en el cielo y descargando.
func esta_hecha() -> bool:
	return _mm._t >= t_llega_tormenta(_mm.forma) and se_va() <= 0.0


func se_va() -> float:
	return 0.0 if quieta() else clampf((_mm._t - _t_se_va_tormenta()) / Mod.T_SE_VA_TORMENTA, 0.0, 1.0)


func _t_se_va_tormenta() -> float:
	return maxf(t_llega_tormenta(_mm.forma) + Mod.T_FORMA_NUBE + T_LLUEVE_TORMENTA, _aguanta)


# La nube NO SE VA mientras le queden rayos por soltar (con el vendaval y el Rayo mayor la descarga dura mas).
var _aguanta: float = 0.0

func aguanta(espera: float) -> void:
	if se_va() <= 0.0:
		_aguanta = maxf(_aguanta, _mm._t + maxf(espera, 0.0) + 0.8)


static func t_llega_tormenta(_f: CombatFormas.Forma) -> float:
	return Mod.T_CARGA_SOL + Mod.T_SUBE_VIENTO




# LA NUBE en su lienzo: un rectangulo con su shader. La llama magia_mayor._preparar.
func montar_nube() -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = Mod.Z_ENCIMA
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("bultos", _bultos())
	n.material = mat
	_mm.add_child(n)
	n.draw.connect(_dibujar_nube.bind(n))
	return n


# LOS BULTOS, del mismo azar que el lanzamiento (la semilla viaja): la panza ancha y, encima, tres torres desiguales.
func _bultos() -> PackedVector4Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash(_mm._semilla) + 5
	var out := PackedVector4Array()
	out.append(Vector4(0.0, -0.15, 0.0, 0.5))
	for i in 15:
		var a: float = TAU * (float(i) + g.randf_range(-0.3, 0.3)) / 15.0
		var d: float = 0.84 * g.randf_range(0.84, 1.1)
		out.append(Vector4(cos(a) * d, g.randf_range(-0.16, 0.02), sin(a) * d, g.randf_range(0.22, 0.33)))
	var a0: float = g.randf_range(0.0, TAU)
	for torre in [[0.22, 1.0, 9], [0.56, 0.72, 7], [0.60, 0.5, 6]]:   # lejos del eje, altura, bultos
		a0 += TAU / 3.0 + g.randf_range(-0.35, 0.35)
		var pie := Vector2(cos(a0), sin(a0)) * float(torre[0])
		for i in int(torre[2]):
			var u: float = float(i) / float(int(torre[2]) - 1)
			var b: float = g.randf_range(0.0, TAU)
			var ab: float = lerpf(0.27, 0.10, u)
			out.append(Vector4(pie.x + cos(b) * ab, -0.28 - float(torre[1]) * 0.72 * u, pie.y + sin(b) * ab, g.randf_range(0.2, 0.28) * lerpf(1.15, 0.8, u)))
	while out.size() < 44:
		var a2: float = g.randf_range(0.0, TAU)
		out.append(Vector4(cos(a2) * 0.95, g.randf_range(-0.2, 0.02), sin(a2) * 0.95, g.randf_range(0.12, 0.18)))
	return out


func panza() -> Vector2:
	return _mm._c - Vector2(0.0, alto(_mm._r))


# UN FOGONAZO dentro de la nube, en 'x' (px del centro): lo pide cada rayo que cae.
var _fogo_x: float = 0.0
var _fogo_t: float = -10.0
var _fogo_f: float = 1.0

func fogonazo(x: float, fuerza: float) -> void:
	_fogo_x = x
	_fogo_t = _mm._t
	_fogo_f = fuerza


func _estado() -> Dictionary:
	var tn: float = _mm._t - t_llega_tormenta(_mm.forma)   # desde que empieza a formarse la nube
	var ya: bool = _mm.forma.apertura > 0.5                  # (la descarga de la Supercelula: ya estaba en el cielo)
	if quieta():
		return {"tn": _mm._t + 2.0, "forma": 1.0, "se_va": 0.0, "llueve": 0.18 * fundido * vela, "alfa": fundido}
	var f: float = (1.0 if tn >= 0.0 else 0.0) if ya else clampf(tn / (Mod.T_FORMA_NUBE * 1.25), 0.0, 1.0)
	var v: float = se_va()
	return {"tn": tn, "forma": f, "se_va": v, "llueve": clampf((tn - 0.12) / 0.3, 0.0, 1.0) * (1.0 - v), "alfa": 1.0}


func _dibujar_nube(n: Node2D) -> void:
	var e: Dictionary = _estado()
	if float(e["forma"]) <= 0.0 or float(e["alfa"]) <= 0.0 or float(e["se_va"]) >= 1.0:
		return
	if vela <= 0.0:
		return
	var m: Vector2 = medidas(_mm._r)
	var mat: ShaderMaterial = n.material
	var tn: float = e["tn"]
	mat.set_shader_parameter("giro", giro() * 0.42)
	mat.set_shader_parameter("forma", e["forma"])
	mat.set_shader_parameter("deshace", maxf(float(e["se_va"]), 1.0 - float(e["alfa"]) * vela))
	mat.set_shader_parameter("t", _mm._t)
	# LA QUE SE QUEDA entre turno y turno, medio transparente: que no tape a los de detras.
	mat.set_shader_parameter("alfa", 0.5 if quieta() else 0.95)
	# Los relampagos de dentro: los de los rayos que caen y los sueltos.
	var ft: float = _mm._t - _fogo_t
	mat.set_shader_parameter("relampago", Vector3(_fogo_x / m.x, -0.12, _fogo_f * clampf(1.0 - ft / 0.26, 0.0, 1.0) if ft >= 0.0 else 0.0))
	var tic: float = floor(tn / 0.11)
	var hay: bool = MagiaAire._ruido(tic, 3.0 + float(_mm._semilla % 17)) > (0.9 if quieta() else 0.62)
	mat.set_shader_parameter("relampago2", Vector3(MagiaAire._ruido(floor(tic / 2.0), 7.0) * 1.4 - 0.7, -0.25 - 0.5 * MagiaAire._ruido(tic, 11.0),
		0.75 if hay else 0.0))
	var p: Vector2 = panza()
	var r := Rect2(p.x - m.x * 1.4, p.y - m.y * 1.6, m.x * 2.8, m.y * 2.2)
	n.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]))


func _tormenta(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var e: Dictionary = _estado()
	var tn: float = e["tn"]
	if tn < 0.0:
		if capa == _mm._brillo and _mm.forma.apertura <= 0.5:
			_sube()
		return
	var llueve: float = e["llueve"]
	if capa == _mm._suelo:
		_suelo(capa, tn, clampf(tn / 0.45, 0.0, 1.0) * (1.0 - float(e["se_va"])) * float(e["alfa"]), llueve)
	elif capa == _mm._lluvia:
		_lluvia(capa, tn, llueve)


# LA CARGA en la mano y el remolino que sube al sitio donde se forma.
func _sube() -> void:
	var capa: Node2D = _mm._brillo
	var mano: Vector2 = _mm._o + Mod._alto(Mod._TEclipse.ALTO_MANO)
	if _mm._t < Mod.T_CARGA_SOL:
		var kc: float = _mm._t / Mod.T_CARGA_SOL
		for j in 3:
			var q: Vector2 = mano + Vector2(cos(_mm._t * 20.0 + float(j) * 2.1), sin(_mm._t * 20.0 + float(j) * 2.1) * Mod.K) * 9.0 * (1.0 - kc)
			MagiaAire._TFormasAire._quebrado(capa, mano, q, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, floor(_mm._t / 0.045) + float(j), 3, 2.0, 1.6, 0.9)
		BarridoAire.brillo(capa, mano, 5.0 + 8.0 * kc, Color(MagiaAire._TAndanadaOla.AGUA, 0.5 * kc))
		return
	var u: float = clampf((_mm._t - Mod.T_CARGA_SOL) / Mod.T_SUBE_VIENTO, 0.0, 1.0)
	var arriba: Vector2 = panza() - Vector2(0.0, medidas(_mm._r).y * 0.4)
	for j in 3:
		var fase: float = TAU * float(j) / 3.0
		for k in 6:
			var ua: float = clampf(u - 0.07 * float(k + 1), 0.0, 1.0)
			var ub: float = clampf(u - 0.07 * float(k), 0.0, 1.0)
			var pa: Vector2 = mano.lerp(arriba, ua) + Vector2(cos(ua * 12.0 + fase), sin(ua * 12.0 + fase) * Mod.K) * 7.0
			var pb: Vector2 = mano.lerp(arriba, ub) + Vector2(cos(ub * 12.0 + fase), sin(ub * 12.0 + fase) * Mod.K) * 7.0
			BarridoAire.cometa(capa, pa, pb, 4.0 - 0.5 * float(k), Color(0.7, 0.8, 1.0, 0.8 * (1.0 - float(k) / 6.0)))


# EL SUELO EMPAPADO: la sombra de la nube marca el circulo, los charcos con su brillo y lo que salpica cada gota.
func _suelo(capa: Node2D, tn: float, viva: float, llueve: float) -> void:
	if viva <= 0.0:
		return
	var borde := PackedVector2Array()
	for i in 40:
		var a: float = TAU * float(i) / 40.0
		borde.append(_mm._c + Vector2(cos(a), sin(a)) * _mm._r * (0.97 + 0.05 * sin(a * 5.0 + float(_mm._semilla % 7)) + 0.02 * sin(a * 9.0)))
	capa.draw_colored_polygon(borde, Color(SOMBRA, (0.24 if quieta() else 0.36) * viva))
	for ch in _mm._trozos:
		var cp: Vector2 = _mm._c + (ch["dir"] as Vector2) * _mm._r * float(ch["d"])
		var rx: float = float(ch["tam"]) * 1.5 * clampf(tn / 0.8, 0.0, 1.0)
		_ovalo(capa, cp, Vector2(rx, rx * 0.55), Color(0.2, 0.36, 0.66, 0.5 * viva))
		_ovalo(capa, cp + Vector2(-rx * 0.2, -rx * 0.14), Vector2(rx * 0.5, rx * 0.17), Color(0.55, 0.75, 1.0, 0.5 * viva))
	for g in _mm._gotas:
		var d: Dictionary = _gota(g, tn)
		if d.is_empty() or float(g["azar"]) > llueve or not bool(d["toca"]):
			continue
		# La CORONA: dos salpicones que saltan y el aro que se abre en el suelo.
		var k: float = d["k"]
		var p: Vector2 = d["p"]
		var ro: float = 1.5 + 5.0 * k
		for j in 8:
			if j % 2 == 0:
				continue
			var a2: float = TAU * float(j) / 8.0
			capa.draw_line(p + Vector2(cos(a2), sin(a2) * 0.5) * ro, p + Vector2(cos(a2 + 0.7), sin(a2 + 0.7) * 0.5) * ro, Color(GOTA, 0.7 * (1.0 - k) * viva), 1.2)
		for lado in [-1.0, 1.0]:
			capa.draw_circle(p + Vector2(lado * (1.0 + 4.0 * k), -5.0 * sin(k * PI)), 1.0, Color(GOTA_CLARA, 0.9 * (1.0 - k) * viva))


static func _ovalo(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	if r.x < 0.8 or r.y < 0.4 or col.a <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in 14:
		pts.append(c + Vector2(cos(TAU * float(i) / 14.0) * r.x, sin(TAU * float(i) / 14.0) * r.y))
	ci.draw_colored_polygon(pts, col)


# Una gota en este instante: {toca, p, k}; cada vez cae en otro sitio del circulo. {} = entre gota y gota.
func _gota(g: Dictionary, tn: float) -> Dictionary:
	var x: float = tn - float(g["t0"])
	if x < 0.0:
		return {}
	var vida: float = T_CAE_GOTA + 0.24
	var n: float = floor(x / vida)
	var u: float = x - n * vida
	var a: float = TAU * MagiaAire._ruido(float(g["sem"]), n * 1.7 + 2.0)
	var p: Vector2 = _mm._c + Vector2(cos(a), sin(a)) * _mm._r * 0.97 * sqrt(MagiaAire._ruido(float(g["sem"]) + 9.0, n * 2.3))
	if u < T_CAE_GOTA:
		return {"toca": false, "p": p, "k": u / T_CAE_GOTA}
	return {"toca": true, "p": p, "k": (u - T_CAE_GOTA) / 0.24}


# LA LLUVIA: de la panza al suelo, sesgada por el giro, con las de delante mas claras.
func _lluvia(capa: Node2D, tn: float, llueve: float) -> void:
	if llueve <= 0.0:
		return
	var y0: float = panza().y
	for g in _mm._gotas:
		if float(g["azar"]) > llueve:
			continue
		var d: Dictionary = _gota(g, tn)
		if d.is_empty() or bool(d["toca"]):
			continue
		var p: Vector2 = d["p"]
		var de := Vector2(p.x + 14.0 * signf(float(g["azar"]) - 0.35), y0 - 4.0)
		var k: float = d["k"]
		var cab: Vector2 = de.lerp(p, k)
		var cola: Vector2 = de.lerp(p, maxf(0.0, k - 0.2))
		var delante: bool = p.y > _mm._c.y
		capa.draw_line(cola, cab, Color(GOTA_CLARA if delante else GOTA, 0.85 if delante else 0.5), 1.6 if delante else 1.1)


# EL RAYO DE UN GOLPE de la Tormenta sobre un cuerpo ('caja'): sale del borde del ojo de la tormenta (o del cielo, si
# aqui no hay ninguna) y cae en sus pies; fogonazo, onda, chispazos que saltan a los lados y la chamusquina.
static func rayo_tormenta(padre: Node, caja: Rect2, semilla: int, espera: float, ritmo: float, mayor: bool = false) -> MagiaMayor:
	if padre == null:
		return null
	var e := MagiaMayor.new()
	e.modo = Mod.Modo.RAYO_TORMENTA
	e.set_meta("bajo_nube", true)
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	var pies := Vector2(caja.get_center().x, caja.end.y)
	e._c = pies
	e._o = pies - Vector2(0.0, 96.0)
	var nube = Mod._tormenta_nodo
	if nube != null and is_instance_valid(nube) and absf(pies.x - Mod._tormenta_c.x) < Mod._tormenta_r * 1.3 and absf(pies.y - Mod._tormenta_c.y) < Mod._tormenta_r * 1.4:
		# De la panza de la nube, hacia el lado en el que esta (y la nube se enciende por ahi al caer).
		var m: Vector2 = medidas(Mod._tormenta_r)
		var x: float = clampf((pies.x - Mod._tormenta_c.x) * 0.8 + e._rng.randf_range(-12.0, 12.0), -m.x * 0.7, m.x * 0.7)
		e._o = Vector2(Mod._tormenta_c.x + x, Mod._tormenta_c.y - alto(Mod._tormenta_r) - 4.0)
		e.set_meta(&"nube", weakref(nube))
		nube.tormenta.aguanta(espera)
		e.set_meta(&"nube_x", x)
	e.z_as_relative = false
	e.z_index = Mod.Z_RAYOS_TORMENTA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 6:
		var a: float = e._rng.randf_range(0.0, TAU)
		e._motas.append({"a": a, "largo": e._rng.randf_range(9.0, 16.0)})
	if mayor:
		Mod._TTormentaArbol.mayor(e)   # (13/12) el Rayo mayor
	e._suelo = e._capa(SueloRoto.Z_SUELO, false)
	e._brillo = e._capa(Mod.Z_RAYOS_TORMENTA, true)
	return e


# Al caer, la nube de donde sale se enciende (una vez).
func avisa_a_la_nube(fuerza: float) -> void:
	if _mm._t < -0.03 or not _mm.has_meta(&"nube"):
		return
	var n = (_mm.get_meta(&"nube") as WeakRef).get_ref()
	_mm.remove_meta(&"nube")
	if n != null and is_instance_valid(n):
		n.tormenta.fogonazo(float(_mm.get_meta(&"nube_x")), fuerza)


func _rayo_tormenta(capa: Node2D) -> void:
	avisa_a_la_nube(1.0)
	if _mm._t < -0.04:
		return
	var k: float = clampf((_mm._t + 0.04) / Mod.T_RAYO_TORMENTA, 0.0, 1.0)
	var tic: float = floor(_mm._t / 0.05)
	if capa == _mm._suelo:
		if _mm._t >= 0.0:
			var ks: float = clampf(_mm._t / 0.5, 0.0, 1.0)
			_ovalo(capa, _mm._c, Vector2(13.0, 7.0), Color(MagiaAire._TAndanadaOla.CHAMUSCADO, 0.6 * (1.0 - ks)))
			MagiaAire._TFormasAire._anillo(capa, _mm._c, 4.0 + 16.0 * (1.0 - pow(1.0 - minf(1.0, _mm._t / 0.25), 2.0)), 3.0,
				Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 0.8 * (1.0 - minf(1.0, _mm._t / 0.25))))
		return
	if capa != _mm._brillo or k >= 1.0:
		return
	var alfa: float = (1.0 - k * k) * (0.45 if k > 0.42 and k < 0.55 else 1.0)   # cae, parpadea y se va
	rayo(capa, _mm._o, _mm._c, tic * 13.0 + float(_mm._semilla % 91), 1.0 - 0.45 * k, alfa, 2)
	if _mm._t >= 0.0:
		# EL IMPACTO: fogonazo, destello y CHISPAZOS que saltan a los lados (el rayo salpica).
		var ki: float = clampf(_mm._t / 0.2, 0.0, 1.0)
		BarridoAire.brillo(capa, _mm._c + Mod._alto(6.0), 22.0 * (1.0 - ki * 0.5), Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 0.6 * (1.0 - ki)))
		BarridoAire.destello(capa, _mm._c + Mod._alto(4.0), 18.0 * (1.0 - ki * 0.4), Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 1.0 - ki), 0.3)
		for m in _mm._motas:
			var a: float = float(m["a"])
			var q: Vector2 = _mm._c + Vector2(cos(a), sin(a) * 0.5) * float(m["largo"]) * (0.4 + 0.6 * ki)
			MagiaAire._TFormasAire._quebrado(capa, _mm._c, q, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, tic + a, 3, 2.2, 1.8, 1.0 - ki)


# UN RAYO de 'o' a 'p': quebrado de verdad (tramos largos y codos finos encima), mas gordo arriba, con el halo amarillo, el
# nucleo blanco y sus ramas. 'g' = su grosor (1 = el normal).
static func rayo(capa: CanvasItem, o: Vector2, p: Vector2, sem: float, g: float, alfa: float, ramas: int) -> void:
	var d: Vector2 = p - o
	var nor: Vector2 = d.normalized().orthogonal()
	var largo: float = d.length()
	var pts := PackedVector2Array([o])
	var n: int = clampi(int(largo / 11.0), 5, 18)
	for i in range(1, n):
		var u: float = float(i) / float(n)
		var gordo: float = (MagiaAire._ruido(sem + floor(float(i) / 3.0), 3.0) - 0.5) * largo * 0.2
		var fino: float = (MagiaAire._ruido(sem * 1.7 + float(i), 8.0) - 0.5) * 13.0
		pts.append(o + d * u + nor * (gordo + fino) * sin(u * PI))
	pts.append(p)
	for pase in [[8.5, Color(MagiaAire.RAYO, 0.4)], [4.6, Color(1.0, 0.93, 0.45, 0.95)], [2.2, Color.WHITE]]:
		for i in pts.size() - 1:
			var w: float = float(pase[0]) * g * lerpf(1.15, 0.75, float(i) / float(n))
			var col: Color = pase[1]
			capa.draw_line(pts[i], pts[i + 1], Color(col, col.a * alfa), w)
			capa.draw_circle(pts[i + 1], w * 0.5, Color(col, col.a * alfa))
	for j in ramas:
		var i0: int = clampi(1 + int(float(n - 2) * (float(j) + MagiaAire._ruido(sem, float(j) + 20.0)) / float(ramas)), 1, n - 1)
		var lado: float = 1.0 if MagiaAire._ruido(sem + float(j), 31.0) > 0.5 else -1.0
		var dir: Vector2 = d.normalized().rotated(lado * (0.5 + 0.4 * MagiaAire._ruido(sem, float(j) + 40.0)))
		var antes: Vector2 = pts[i0]
		var tr: int = 4
		for k in tr:
			var sig: Vector2 = antes + dir.rotated((MagiaAire._ruido(sem + float(k) * 3.0, float(j) + 50.0) - 0.5) * 1.5) * largo * 0.085 * (0.7 + 0.3 * g)
			var w2: float = 3.4 * g * (1.0 - float(k) / float(tr + 1))
			capa.draw_line(antes, sig, Color(1.0, 0.93, 0.45, 0.8 * alfa), w2)
			capa.draw_line(antes, sig, Color(Color.WHITE, alfa), w2 * 0.45)
			antes = sig
