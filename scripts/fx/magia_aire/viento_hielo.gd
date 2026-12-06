# ============================================================
# EL VIENTO DE ESCARCHA de la Barrida helada (nodo del Rocio, 06/12; inventado: no habia ningun ataque de hielo).
# Con la referencia del jefe (06/12: una VENTISCA a ras de suelo): sale de ti cuando ya ha parado de llover y barre la
# MISMA franja.
#   - LA NIEBLA: una nube baja de polvo de nieve, de bultos suaves que nacen al pasar el frente, ruedan hacia delante y
#     se deshacen: densa y luminosa delante, deshecha detras.
#   - LA NIEVE: muchas motas finas que el frente levanta y lanza por delante y hacia arriba, y que se apagan al caer.
#   - EL SUELO: escarcha suave por donde pasa (del azul mojado al blanco).
#   - AL LLEGAR A CADA UNO (forma.puntos, sus pies): esquirlas a la altura del pecho y un aro de escarcha a los pies.
#     Llega en retraso(), que es cuando le cae el golpe (SueloRoto lo sincroniza).
# Tema de magia_aire.gd; llega a la capa por _ma. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")

const T_VIENTO := 0.5         # lo que tarda el frente en recorrer la franja
const T_COLA := 0.45          # lo que tarda la niebla en deshacerse al llegar al fondo
const T_ESCARCHA := 1.6       # lo que dura el suelo helado
const EASE := 1.6             # el frente arranca fuerte y frena: d = 1 - (1 - k)^EASE

const AIRE := Color(0.72, 0.86, 1.0)         # el borde frio de la niebla
const HIELO := Color(0.6, 0.85, 1.0)         # el del elemento (Elementos.color HIELO)
const ESCARCHA := Color(0.88, 0.96, 1.0)
const BLANCO := Color(0.98, 1.0, 1.0)
const MOJADO := Color(0.25, 0.45, 0.8)

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)
var _bultos: Array = []
var _motas: Array = []
var _manchas: Array = []


func _init(capa) -> void:
	_ma = capa


# CUANDO LE LLEGA el frente a 'p' (segundos, sin el lento): el inverso de _frente, que frena al final.
static func retraso(f: CombatFormas.Forma, p: Vector2) -> float:
	var o: Vector2 = SueloRoto.origen_de(f)
	var a: float = clampf((p - o).dot(f.dir.normalized()) / maxf(f.largo, 1.0), 0.0, 1.0)
	return (1.0 - pow(1.0 - a, 1.0 / EASE)) * T_VIENTO + 0.03


func duracion() -> float:
	return T_VIENTO + T_ESCARCHA + 0.4


func preparar() -> void:
	var rng: RandomNumberGenerator = _ma._rng
	var nb: int = int(clampf(_ma._largo / 3.5, 30.0, 70.0))
	for i in nb:
		_bultos.append({"u": (float(i) + rng.randf()) / float(nb), "v": rng.randf_range(-0.45, 0.45), "r": rng.randf_range(6.0, 11.0),
			"vx": rng.randf_range(15.0, 45.0), "sube": rng.randf_range(1.0, 6.0), "vive": rng.randf_range(0.55, 0.95),
			"antes": rng.randf_range(0.0, 0.06), "nucleo": rng.randf() < 0.55})
	for i in 150:
		_motas.append({"u": rng.randf(), "v": rng.randf_range(-0.55, 0.55), "vx": rng.randf_range(20.0, 75.0),
			"vy": rng.randf_range(-55.0, -12.0), "vive": rng.randf_range(0.5, 1.1), "tam": rng.randf_range(1.2, 2.4),
			"retrasa": rng.randf_range(0.0, 0.12)})
	var n: int = int(clampf(_ma._largo / 16.0, 6.0, 14.0))
	for i in n:
		_manchas.append({"u": (float(i) + rng.randf_range(0.15, 0.85)) / float(n), "v": rng.randf_range(-0.32, 0.32),
			"r": rng.randf_range(6.0, 11.0)})


# Donde va el frente (px desde el origen) en el instante t.
func _frente(t: float) -> float:
	var k: float = clampf(t / T_VIENTO, 0.0, 1.0)
	return _ma._largo * (1.0 - pow(1.0 - k, EASE))


# Cuando pasa el frente por 'd' (px), el inverso de _frente.
func _cuando(d: float) -> float:
	var a: float = clampf(d / maxf(_ma._largo, 1.0), 0.0, 1.0)
	return (1.0 - pow(1.0 - a, 1.0 / EASE)) * T_VIENTO


func _en(d: float, v: float) -> Vector2:
	return _ma._o + _ma._dir * d + _ma._lat * _ma._ancho * v


func dibujar(capa: Node2D) -> void:
	var t: float = _ma._t
	if t < 0.0:
		return
	if capa == _ma._suelo:
		_suelo(capa, t)
	elif capa == _ma._delante:
		_niebla(capa, t, false)
		_golpes(capa, t, false)
		_nieve(capa, t, false)
	elif capa == _ma._brillo:
		_niebla(capa, t, true)
		_nieve(capa, t, true)
		_golpes(capa, t, true)


# EL SUELO: escarcha suave por donde ha pasado (aparece, va del azul mojado al blanco y se apaga).
func _suelo(capa: Node2D, t: float) -> void:
	var frente: float = _frente(t)
	var apaga: float = 1.0 - clampf((t - T_VIENTO - T_ESCARCHA * 0.6) / (T_ESCARCHA * 0.4), 0.0, 1.0)
	if apaga <= 0.0:
		return
	for m in _manchas:
		var d: float = float(m["u"]) * _ma._largo
		if d > frente:
			continue
		var edad: float = t - _cuando(d)
		var crece: float = clampf(edad / 0.25, 0.0, 1.0)
		var hiela: float = clampf(edad / 0.5, 0.0, 1.0)
		var c: Vector2 = _en(d, float(m["v"]))
		BarridoAire.brillo(capa, c, float(m["r"]) * (0.5 + 0.9 * crece), Color(MOJADO.lerp(ESCARCHA, hiela), 0.42 * apaga))


# LA NIEBLA: una nube de POLVO DE NIEVE hecha de bultos suaves (como las nubes de la lluvia: lo que se lee bien en el
# lienzo de pixel; una rejilla con degradado salia casi invisible y las hebras de luz se leian como rayas). Cada bulto
# nace cuando pasa el frente por su sitio, crece, sube un poco, rueda hacia delante y se apaga: delante, densos y
# luminosos; detras, deshechos. Los del nucleo brillan (capa aditiva).
func _niebla(capa: Node2D, t: float, brillo: bool) -> void:
	for b in _bultos:
		if bool(b["nucleo"]) != brillo:
			continue
		var d0: float = float(b["u"]) * _ma._largo
		var edad: float = t - _cuando(d0) + float(b["antes"])
		var vive: float = float(b["vive"])
		if edad < 0.0 or edad > vive:
			continue
		var k: float = edad / vive
		var rueda: float = (1.0 - exp(-edad * 2.5)) / 2.5
		var p: Vector2 = _en(d0, float(b["v"])) + _ma._dir * float(b["vx"]) * rueda + Vector2(0.0, -float(b["sube"]) * sin(minf(k * 1.6, 1.0) * PI * 0.5))
		var r: float = float(b["r"]) * (0.45 + 0.75 * sqrt(k))
		var a: float = sin(minf(k * 4.0, 1.0) * PI * 0.5) * pow(1.0 - k, 1.4)
		var col: Color = BLANCO.lerp(AIRE, k * 0.8)
		BarridoAire.brillo(capa, p, r, Color(col, (0.7 if brillo else 0.9) * a))


# LA NIEVE: cada mota sale del suelo cuando pasa el frente por ella, sale despedida hacia delante y arriba, frena y cae
# un poco, y se apaga. En la capa de brillo las mas grandes (centellean); en la de delante, el resto.
func _nieve(capa: Node2D, t: float, brillo: bool) -> void:
	for m in _motas:
		var grande: bool = float(m["tam"]) > 1.9
		if grande != brillo:
			continue
		var d0: float = float(m["u"]) * _ma._largo
		var edad: float = t - _cuando(d0) - float(m["retrasa"])
		var vive: float = float(m["vive"])
		if edad < 0.0 or edad > vive:
			continue
		var k: float = edad / vive
		var frena: float = 1.0 - exp(-edad * 3.0)
		var p: Vector2 = _en(d0, float(m["v"])) + _ma._dir * float(m["vx"]) * frena / 3.0 \
			+ Vector2(0.0, float(m["vy"]) * frena / 3.0 + 18.0 * edad * edad)
		var a: float = (1.0 - k) * (0.9 if brillo else 0.75)
		var tam: float = float(m["tam"])
		capa.draw_rect(Rect2(p - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(BLANCO, a))


# AL LLEGAR A CADA UNO: esquirlas a la altura del pecho (de su golpe) y un aro de escarcha a sus pies.
func _golpes(capa: Node2D, t: float, brillo: bool) -> void:
	var f = _ma.forma
	if f == null:
		return
	for pp in f.puntos:
		var pie: Vector2 = pp
		var te: float = t - retraso(f, pie)
		if te < 0.0 or te > 0.55:
			continue
		var pecho: Vector2 = pie + Vector2(0.0, -12.0)
		if brillo:
			var fl: float = 1.0 - clampf(te / 0.18, 0.0, 1.0)
			BarridoAire.brillo(capa, pecho, 14.0 * (0.6 + 0.4 * fl), Color(HIELO, 0.8 * fl))
			continue
		var sale: float = clampf(te / 0.08, 0.0, 1.0)
		var apaga: float = 1.0 - clampf((te - 0.2) / 0.35, 0.0, 1.0)
		for i in 7:
			var a: float = -PI * 0.5 + (float(i) - 3.0) * 0.42 + sin(float(i) * 7.3) * 0.12
			var dv := Vector2(cos(a), sin(a))
			var largo: float = (8.0 + 4.0 * absf(sin(float(i) * 3.1))) * sale
			var base: Vector2 = pecho + dv * 3.0
			var lado: Vector2 = dv.orthogonal() * 1.8
			Poligono.relleno(capa, PackedVector2Array([base + lado, base + dv * largo, base - lado]),
				Color(ESCARCHA.lerp(HIELO, float(i % 2) * 0.5), apaga))
		var r: float = 8.0 + 8.0 * clampf(te / 0.25, 0.0, 1.0)
		var pv := PackedVector2Array()
		var pc := PackedColorArray()
		var pi := PackedInt32Array()
		for i in 17:
			var a3: float = TAU * float(i) / 16.0
			var dv3 := Vector2(cos(a3), sin(a3) * Mod.K)
			pv.append_array([pie + dv3 * r, pie + dv3 * r * 0.7])
			pc.append_array([Color(ESCARCHA, 0.15 * apaga), Color(ESCARCHA, 0.6 * apaga)])   # duro dentro, se deshace fuera
		for i in 16:
			var k0: int = i * 2
			pi.append_array([k0, k0 + 1, k0 + 2, k0 + 1, k0 + 3, k0 + 2])
		RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi, pv, pc)


# ------------------------------------------------------------
#  EN LA PELEA (SueloRoto.Tipo.MAGIA_LLUVIA_VIENTO: el Rocio con la Barrida). UN solo suelo, que viaja a los espejos
#  como cualquiera, lanza la lluvia y, cuando para de llover, el viento. Sus golpes: los de AGUA llegan con la lluvia
#  (MagiaAire.retraso LLUVIA) y los de HIELO con el viento (retraso_caja_viento): el elemento va en cada golpe, asi que
#  las dos pantallas lo calculan igual sin mandar nada mas.
# ------------------------------------------------------------
# (06/12, el jefe: "espera a que la llovizna se pare" y "sincroniza la desaparicion con el lanzamiento del viento") sale
# JUSTO cuando deja de llover, y es EL quien se lleva la nube (soplo_nube): cada trozo se va cuando le pasa el frente.
static func t_espera() -> float:
	return Mod.T_LLUEVE * Mod.lento(Mod.Modo.LLUVIA)


# LA NUBE DE LA LLUVIA, SOPLADA (lluvia_orbes._lluvia, si la lluvia lleva viento detras: MagiaAire.sopla_en = cuando sale,
# en el reloj de la lluvia). Para el trozo de nube en 'u' (0..1 de la franja) a los 't': [lo que queda de el (0..1),
# lo que lo ha empujado el viento (px), lo blanco que se ha vuelto (0..1)]. Hasta que le llega el frente, entero.
static func soplo_nube(sopla_en: float, u: float, t: float) -> Array:
	var pasa: float = sopla_en + (1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 1.0 / EASE)) * T_VIENTO
	var k: float = clampf((t - pasa) / 0.35, 0.0, 1.0)
	return [1.0 - k * k, 30.0 * (1.0 - pow(1.0 - k, 2.0)), k]


static func lanzar(padre: Node, f: CombatFormas.Forma, semilla: int, espera: float) -> Node2D:
	var lluvia: MagiaAire = MagiaAire.area(padre, f, Mod.Modo.LLUVIA, semilla, espera)
	if lluvia != null:
		lluvia.sopla_en = Mod.T_LLUEVE   # el viento se lleva su nube (mismo ritmo y mismo lento: mismo reloj)
	MagiaAire.area(padre, f, Mod.Modo.VIENTO_HIELO, semilla + 7, espera + t_espera() / maxf(BarridoAire.ritmo, 0.05))
	return lluvia


# Cuando le llega el VIENTO a un cuerpo (su caja): por su punto mas cercano al origen, como SueloRoto.retraso_caja.
static func retraso_caja_viento(f: CombatFormas.Forma, r: Rect2) -> float:
	var o: Vector2 = SueloRoto.origen_de(f)
	var p := Vector2(clampf(o.x, r.position.x, r.end.x), clampf(o.y, r.position.y, r.end.y))
	return t_espera() + MagiaAire.retraso(Mod.Modo.VIENTO_HIELO, f, p)


# Lo que tarda en salir del todo (la lluvia y el viento detras).
static func t_salir() -> float:
	return t_espera() + MagiaAire.t_salir(Mod.Modo.VIENTO_HIELO)
