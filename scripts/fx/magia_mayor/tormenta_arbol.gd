# ============================================================
# LOS DIBUJOS DEL ARBOL DE LA TORMENTA (13/12; memoria arboles-magia-tormenta; tema de magia_mayor.gd, llega a la capa por _mm):
#   EL VENDAVAL (Tormenta perfecta): de la panza de la nube baja una TROMBA que gira y los chupa hacia el centro.
#   EL RAYO MAYOR: el rayo gordo, de la nube a los pies, con sus ramas, la nube encendida, la onda y el suelo quemado.
#   LAS PAUSAS: el vendaval para un momento la lluvia de golpes y el Rayo mayor se hace esperar.
# Salen en la pantalla de CADA UNO con los golpes que viajan (Estilo.TORMENTA_RAYO, tactico/dibujos.gd): el de Viento, el
# vendaval; el de peso PESO_MAYOR, el Rayo mayor.
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")
const PESO_MAYOR := 1.5          # (el tope del peso en la cola, combat_fx.encolar; los demas rayos van a 1)
const T_VENDAVAL := 0.95
const T_MAYOR := 0.55
const PAUSA_VENDAVAL := 0.34     # lo que espera el golpe siguiente al vendaval
const PAUSA_MAYOR := 0.42        # y el Rayo mayor al ultimo
const POLVO := Color(0.5, 0.47, 0.42)

static var _ultimo_ms: int = -100000   # el vendaval es UNO, aunque le de a cinco
var _mm


func _init(capa) -> void:
	_mm = capa


static func es_mayor(peso: float) -> bool:
	return peso > 1.3


# ------------------------------------------------------------ LAS PAUSAS (combat_fx.arrancar_cola, en todas las pantallas)
# Devuelve lo que se alarga la racha.
static func pausas(cola: Array) -> float:
	var t_v: float = -1.0
	var mayor: Dictionary = {}
	for ev in cola:
		if int(ev.get("estilo", -1)) != CombatFX.Estilo.TORMENTA_RAYO:
			continue
		if int(ev.get("elem", 0)) == Elementos.Elemento.VIENTO:
			t_v = float(ev["t"])
		elif es_mayor(float(ev.get("peso", 1.0))):
			mayor = ev
	var mas: float = 0.0
	if t_v >= 0.0:
		mas += PAUSA_VENDAVAL
		for ev in cola:
			if float(ev["t"]) > t_v + 0.0001:
				ev["t"] = float(ev["t"]) + PAUSA_VENDAVAL
	if not mayor.is_empty():
		mas += PAUSA_MAYOR
		mayor["t"] = float(mayor["t"]) + PAUSA_MAYOR
	return mas


# ------------------------------------------------------------ EL VENDAVAL: LA TROMBA
# De la panza de la nube baja una tromba que gira; a ras de suelo el viento entra en espiral y los chupa hacia el centro.
# 'pies' = los del que recibe el golpe (si en esta pantalla no hay nube, la tromba sale ahi).
static func vendaval(padre: Node, pies: Vector2, semilla: int, espera: float, ritmo: float) -> void:
	if padre == null or Time.get_ticks_msec() - _ultimo_ms < 450:
		return
	_ultimo_ms = Time.get_ticks_msec()
	var e = Mod.new()
	e.modo = Mod.Modo.VENDAVAL
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = 0.18 - maxf(espera, 0.0)   # la tromba ya baja cuando llega el golpe
	var hay: bool = Mod._tormenta_hay and Mod._tormenta_c.distance_to(pies) < Mod._tormenta_r * 1.6
	e._c = Mod._tormenta_c if hay else pies
	e._r = Mod._tormenta_r if hay else 90.0
	e.z_as_relative = false
	e.z_index = Mod.Z_RAYOS_TORMENTA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	for i in 34:   # las cintas de la tromba: a que altura, por donde van, cuanto abarcan y lo rapidas que son
		e._rayos.append({"h": pow((float(i) + e._rng.randf()) / 34.0, 1.15), "a": e._rng.randf_range(0.0, TAU), "arco": e._rng.randf_range(1.1, 2.3),
			"v": e._rng.randf_range(12.0, 17.0), "w": e._rng.randf_range(2.2, 4.6), "tono": e._rng.randi_range(0, 2)})
	for i in 14:   # el viento a ras de suelo, hacia dentro
		e._trozos.append({"a": TAU * float(i) / 14.0 + e._rng.randf_range(-0.2, 0.2), "t0": e._rng.randf_range(0.0, 0.3), "w": e._rng.randf_range(3.0, 5.5)})
	for i in 30:   # lo que arrastra: agua, barro y hojas
		e._motas.append({"a": e._rng.randf_range(0.0, TAU), "t0": e._rng.randf_range(0.0, 0.45), "r0": e._rng.randf_range(0.5, 1.0),
			"tam": e._rng.randf_range(1.6, 3.2), "agua": e._rng.randf() < 0.5, "sube": e._rng.randf_range(0.25, 0.9)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, false)
	e._delante = e._capa(Mod.Z_RAYOS_TORMENTA, false)


const TONOS_TROMBA := [Color(0.36, 0.46, 0.66), Color(0.58, 0.72, 0.86), Color(0.9, 0.98, 1.0)]

# El cuerpo de la tromba a la altura 'h' (0 = suelo, 1 = panza): su eje, que culebrea, y su medio ancho.
func _tromba(h: float, baja: float) -> Array:
	var alto: float = Mod._TTormenta.alto(_mm._r)
	var eje: float = sin(h * 3.4 + _mm._t * 7.0) * 7.0 * h * (1.3 - h)
	var ancho: float = lerpf(9.0, minf(_mm._r * 0.5, 52.0), pow(h, 1.9)) * (0.55 + 0.45 * baja)
	return [_mm._c + Vector2(eje, -h * alto), ancho]


func _vendaval(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var k: float = clampf(_mm._t / T_VENDAVAL, 0.0, 1.0)
	var baja: float = 1.0 - pow(1.0 - clampf(_mm._t / 0.2, 0.0, 1.0), 2.0)   # la punta baja de la nube al suelo
	var viva: float = clampf((1.0 - k) / 0.28, 0.0, 1.0)
	if capa == _mm._suelo:
		# A RAS DE SUELO: las cintas que entran en espiral y el barro batido al pie.
		for c in _mm._trozos:
			_cinta(capa, float(c["a"]), 1.02, 0.1, 2.5, (_mm._t - float(c["t0"])) / 0.42, float(c["w"]), Color(TONOS_TROMBA[1], 0.85 * viva))
		for j in 3:
			var ro: float = 12.0 + 9.0 * float(j) + 3.0 * sin(_mm._t * 20.0 + float(j) * 2.0)
			_arco(capa, _mm._c, ro, 0.5, _mm._t * (15.0 - 3.0 * float(j)) + float(j) * 2.1, 3.6, 3.0, Color(TONOS_TROMBA[2 - j], 0.8 * viva * baja))
		return
	if capa != _mm._delante:
		return
	# EL CUERPO: translucido, para que se vea a los de detras...
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for i in 13:
		var h: float = 1.0 - baja * float(i) / 12.0
		var tr: Array = _tromba(h, baja)
		izq.append((tr[0] as Vector2) - Vector2(float(tr[1]), 0.0))
		der.append((tr[0] as Vector2) + Vector2(float(tr[1]), 0.0))
	der.reverse()
	izq.append_array(der)
	if viva > 0.3:
		capa.draw_colored_polygon(izq, Color(0.4, 0.52, 0.72, 0.36))
	# ...y las CINTAS que le dan la vuelta: las de detras apagadas, las de delante claras.
	for pase in 2:
		for c in _mm._rayos:
			var h: float = float(c["h"])
			if h < 1.0 - baja:
				continue
			var tr: Array = _tromba(h, baja)
			var a: float = float(c["a"]) + _mm._t * float(c["v"])
			var delante: bool = sin(a + float(c["arco"]) * 0.5) > 0.0
			if delante != (pase == 1):
				continue
			var col: Color = TONOS_TROMBA[int(c["tono"])] if delante else TONOS_TROMBA[0]
			_arco(capa, tr[0], float(tr[1]), 0.3, a, float(c["arco"]), float(c["w"]) * (0.7 + 0.5 * h), Color(col, (0.95 if delante else 0.5) * viva))
	for m in _mm._motas:
		var u: float = clampf((_mm._t - float(m["t0"])) / 0.5, 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var r: float = _mm._r * lerpf(float(m["r0"]), 0.14, 1.0 - pow(1.0 - u, 2.0))
		var an: float = float(m["a"]) + 5.0 * u
		var p: Vector2 = _mm._c + Vector2(cos(an) * r, sin(an) * r * 0.8 - Mod._TTormenta.alto(_mm._r) * float(m["sube"]) * u * u)
		capa.draw_rect(Rect2(p, Vector2.ONE * float(m["tam"])), Color(MagiaAire._TAndanadaOla.AGUA_CLARA if m["agua"] else POLVO, viva))


# UN ARCO de viento alrededor de un eje: afilado por las dos puntas.
static func _arco(capa: CanvasItem, c: Vector2, r: float, k: float, a: float, arco: float, ancho: float, col: Color) -> void:
	if r < 1.0 or col.a <= 0.0:
		return
	var n: int = 9
	var antes: Vector2 = c + Vector2(cos(a), sin(a) * k) * r
	for i in range(1, n + 1):
		var f: float = float(i) / float(n)
		var p: Vector2 = c + Vector2(cos(a + arco * f), sin(a + arco * f) * k) * r
		capa.draw_line(antes, p, col, maxf(ancho * sin(clampf(f, 0.08, 0.95) * PI), 1.1))
		antes = p


# UNA CINTA que entra girando hacia el centro: 'u' es por donde va su cabeza (0 fuera, 1 dentro); detras, su estela afilada.
func _cinta(capa: CanvasItem, a: float, r0: float, r1: float, vuelta: float, u: float, ancho: float, col: Color) -> void:
	if u <= 0.0 or u >= 1.4 or col.a <= 0.0:
		return
	var antes := Vector2.INF
	for k in 11:
		var f: float = float(k) / 10.0
		var x: float = u - 0.42 * (1.0 - f)
		if x < 0.0 or x > 1.0:
			antes = Vector2.INF
			continue
		var s: float = 1.0 - (1.0 - x) * (1.0 - x)
		var p: Vector2 = _mm._c + Vector2(cos(a + vuelta * s), sin(a + vuelta * s)) * _mm._r * lerpf(r0, r1, s)
		if antes != Vector2.INF:
			capa.draw_line(antes, p, Color(col, col.a * (0.4 + 0.6 * f)), maxf(ancho * sin(clampf(f, 0.08, 0.9) * PI), 1.2))
		antes = p


# ------------------------------------------------------------ EL RAYO MAYOR (lo lanza tormenta.rayo_tormenta con su marca)
static func mayor(e) -> void:
	e.modo = Mod.Modo.RAYO_MAYOR
	e._motas.clear()
	for i in 11:
		e._motas.append({"a": TAU * float(i) / 11.0 + e._rng.randf_range(-0.2, 0.2), "largo": e._rng.randf_range(24.0, 46.0)})


func _rayo_mayor(capa: Node2D) -> void:
	if _mm._t >= -0.03:
		_mm.tormenta.avisa_a_la_nube(1.7)
	if _mm._t < -0.2:
		return
	var tic: float = floor(_mm._t / 0.05)
	var claro: Color = MagiaAire._TJabalinaFilo.RAYO_CLARO
	if capa == _mm._suelo:
		if _mm._t < 0.0:
			# SE MARCA donde va a caer: el aro que se cierra.
			var kp: float = 1.0 + _mm._t / 0.2
			MagiaAire._TFormasAire._anillo(capa, _mm._c, 34.0 * (1.0 - kp) + 8.0, 2.5, Color(claro, 0.8 * kp))
			return
		var ks: float = clampf(_mm._t / 0.9, 0.0, 1.0)
		Mod._TTormenta._ovalo(capa, _mm._c, Vector2(30.0, 17.0), Color(0.1, 0.08, 0.1, 0.8 * (1.0 - ks)))
		for j in 2:
			var ko: float = clampf((_mm._t - 0.08 * float(j)) / 0.36, 0.0, 1.0)
			if ko > 0.0 and ko < 1.0:
				MagiaAire._TFormasAire._anillo(capa, _mm._c, 8.0 + 50.0 * (1.0 - pow(1.0 - ko, 2.0)), 7.0 * (1.0 - ko) + 1.5, Color(claro, 0.9 * (1.0 - ko)))
		return
	if capa != _mm._brillo or _mm._t < 0.0:
		return
	var k: float = clampf(_mm._t / T_MAYOR, 0.0, 1.0)
	if k >= 1.0:
		return
	# Cae, casi se apaga y vuelve a caer, y se va. Dos hilos que se trenzan con el gordo.
	var alfa: float = (1.0 - k * k) * (0.3 if k > 0.26 and k < 0.36 else 1.0)
	var sem: float = tic * 13.0 + float(_mm._semilla % 91)
	Mod._TTormenta.rayo(capa, _mm._o + Vector2(-9.0, 0.0), _mm._c, sem + 40.0, 0.9, alfa * 0.8, 1)
	Mod._TTormenta.rayo(capa, _mm._o + Vector2(10.0, 0.0), _mm._c, sem + 80.0, 0.9, alfa * 0.8, 1)
	Mod._TTormenta.rayo(capa, _mm._o, _mm._c, sem, 2.7 * (1.0 - 0.45 * k), alfa, 5)
	var ki: float = clampf(_mm._t / 0.3, 0.0, 1.0)
	BarridoAire.brillo(capa, _mm._c + Mod._alto(10.0), 60.0 * (1.0 - ki * 0.4), Color(claro, 0.75 * (1.0 - ki)))
	BarridoAire.destello(capa, _mm._c + Mod._alto(8.0), 50.0 * (1.0 - ki * 0.35), Color(Color.WHITE, 1.0 - ki), 0.25)
	for m in _mm._motas:
		var q2: Vector2 = _mm._c + Vector2(cos(float(m["a"])), sin(float(m["a"])) * 0.6) * float(m["largo"]) * (0.35 + 0.65 * ki)
		MagiaAire._TFormasAire._quebrado(capa, _mm._c, q2, MagiaAire.RAYO, claro, tic + float(m["a"]), 4, 3.5, 2.8, 1.0 - k)
