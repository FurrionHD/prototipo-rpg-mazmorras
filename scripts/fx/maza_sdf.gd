# ============================================================
#  maza_sdf.gd -- LOS EFECTOS NUEVOS DE LA MAZA (24/12/2026), para los personajes nuevos. Los del juego (MazaAire: anillos
#  finos y planos) se veian pobres al lado de las estelas nuevas (el jefe: "rehaz los tres al estilo nuevo"):
#    impacto  (Golpe demoledor) donde da la cabeza de la maza DE VERDAD: destello, dos ondas de choque gordas por el suelo
#             hasta el borde del alcance, grietas, trozos de suelo que saltan y polvo
#    grito    (Grito de aliento) ondas de sonido que salen de la boca hacia delante y a los lados, aros de sonido a trozos
#             que se abren hasta el alcance, y la maza alzada brilla en dorado en cada golpe de voz
#    muro     (Muro de aliados) cada golpe de la maza (contra el pecho, el escudo o la otra maza) salta con destello y chispas;
#             al abrir los brazos, una onda azul gruesa a la altura del pecho se abre hasta el alcance y levanta una cortina
#  Cada uno: {modo, t: cuando, ...} (ver cada funcion). Mismos ejes que alcance_sdf.gd: el cuerpo mirando al SUR, x = derecha
#  de la pantalla, y = hacia la camara (delante), z = alto en px.
# ============================================================
extends Node2D

const K := 0.7071
const BLANCO := BarridoAire.BLANCO
const AIRE := BarridoAire.AIRE
const ORO := Color(1.0, 0.82, 0.38)
const AZUL := Color(0.5, 0.74, 1.0)
const TIERRA := Color(0.58, 0.49, 0.39)
const TIERRA_OSC := Color(0.22, 0.18, 0.15)
const POLVO := Color(0.72, 0.66, 0.58)

var fx: Array = []
var giro: float = 0.0
var mover_solo: bool = true
var elem: int = 0   # (26/12) el arma imbuida (golpe_elemento.gd)
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, los_fx: Array, espera: float = 0.0) -> Node2D:
	var n: Node2D = new()
	n.fx = los_fx
	n.giro = dir.angle() - PI * 0.5
	n._t = -espera
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, true)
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
	for e in fx:
		match e["modo"]:
			"impacto": fin = maxf(fin, float(e["t"]) + 0.6)
			"grito": fin = maxf(fin, float(e["t"][-1]) + 0.5)
			"muro": fin = maxf(fin, float(e["abre"]) + 0.55)
	return fin


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if _t > duracion():
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


# A la pantalla: girado hacia donde mira y achatado.
func _p(v: Vector3) -> Vector2:
	var q: Vector2 = Vector2(v.x, v.y).rotated(giro)
	return Vector2(q.x, q.y * K - v.z)


# Delante del muñeco lo que queda hacia la camara; detras, lo de atras.
func _mia(capa: Node2D, v: Vector3) -> bool:
	return (Vector2(v.x, v.y).rotated(giro).y < 0.0) == (capa == _atras)


func _pintar(capa: Node2D) -> void:
	for e in fx:
		match e["modo"]:
			"impacto":
				_impacto(capa, e)
				if elem != 0 and _mia(capa, e["c"]):
					preload("res://scripts/fx/golpe_elemento.gd").impacto(capa, _p(Vector3(e["c"].x, e["c"].y, 0.0)), _t - float(e["t"]), elem, float(e["r1"]) * 0.6, int(absf(e["c"].x) * 10.0) + 5)
			"grito": _grito(capa, e)
			"muro": _muro(capa, e)


# Un aro horizontal (centro, radio, alto), a trozos si 'hueco' > 0; cada trozo en su capa.
func _aro(capa: Node2D, c: Vector3, r: float, ancho: float, col: Color, nucleo: Color, hueco: float = 0.0, sal: int = 0) -> void:
	var n: int = 40
	for i in n:
		if hueco > 0.0 and fposmod(float(i) * 0.37 + float(sal) * 0.13, 1.0) < hueco:
			continue
		var a0: float = TAU * float(i) / n
		var a1: float = TAU * float(i + 1) / n
		var p0: Vector3 = c + Vector3(cos(a0), sin(a0), 0.0) * r
		var p1: Vector3 = c + Vector3(cos(a1), sin(a1), 0.0) * r
		if not _mia(capa, (p0 + p1) * 0.5):
			continue
		BarridoAire.cometa(capa, _p(p0), _p(p1), ancho, col)
		if nucleo.a > 0.0:
			BarridoAire.cometa(capa, _p(p0), _p(p1), maxf(ancho * 0.35, 1.0), nucleo)


# IMPACTO: {t, c: la cabeza al dar (Vector3), r1}
func _impacto(capa: Node2D, e: Dictionary) -> void:
	var ts: float = _t - float(e["t"])
	if ts < 0.0 or ts > 0.6:
		return
	var c: Vector3 = e["c"]
	var suelo: Vector3 = Vector3(c.x, c.y, 0.0)
	var r1: float = float(e["r1"])
	var r := RandomNumberGenerator.new()
	r.seed = 777 + int(absf(c.x) * 10.0)
	# grietas: rayas oscuras que salen del golpe
	if ts < 0.5:
		var vg: float = 1.0 - clampf((ts - 0.3) / 0.2, 0.0, 1.0)
		for i in 7:
			var a: float = TAU * (float(i) + r.randf_range(-0.3, 0.3)) / 7.0
			var largo: float = r1 * r.randf_range(0.35, 0.6) * clampf(ts / 0.06, 0.0, 1.0)
			var mitad: Vector3 = suelo + Vector3(cos(a + 0.25), sin(a + 0.25), 0.0) * largo * 0.5
			var fin: Vector3 = suelo + Vector3(cos(a), sin(a), 0.0) * largo
			if _mia(capa, mitad):
				capa.draw_line(_p(suelo), _p(mitad), Color(TIERRA_OSC, 0.9 * vg), 1.4)
				capa.draw_line(_p(mitad), _p(fin), Color(TIERRA_OSC, 0.7 * vg), 1.0)
	# dos ondas de choque gordas por el suelo, hasta el alcance
	for k in 2:
		var tk: float = ts - 0.05 * float(k)
		if tk < 0.0 or tk > 0.3:
			continue
		var u: float = tk / 0.3
		var rr: float = lerpf(3.0, r1 * (1.0 - 0.25 * float(k)), 1.0 - pow(1.0 - u, 2.4))
		var vida: float = 1.0 - u
		_aro(capa, suelo, rr, (6.0 - 3.0 * u) * (1.0 - 0.3 * float(k)), Color(AIRE, 0.5 * vida), Color(BLANCO, 0.95 * vida), 0.15 * u, k)
	# trozos de suelo que saltan
	for i in 16:
		var a: float = TAU * r.randf()
		var v: float = r.randf_range(35.0, 80.0)
		var vz: float = r.randf_range(45.0, 95.0)
		var tt: float = ts - r.randf_range(0.0, 0.04)
		if tt < 0.0 or tt > 0.5:
			continue
		var z: float = vz * tt - 260.0 * tt * tt
		if z < 0.0:
			continue
		var p3: Vector3 = suelo + Vector3(cos(a), sin(a), 0.0) * minf(v * tt, r1) + Vector3(0.0, 0.0, z)
		if not _mia(capa, p3):
			continue
		var pp: Vector2 = _p(p3)
		var lado: float = 4.0 if i % 3 == 0 else 3.0
		capa.draw_rect(Rect2(pp - Vector2(lado, lado) * 0.5 - Vector2.ONE, Vector2(lado, lado) + Vector2(2, 2)), TIERRA_OSC)
		capa.draw_rect(Rect2(pp - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), TIERRA)
	# polvo: bocanadas en el borde, que se abren y se apagan
	if ts > 0.08:
		var up: float = clampf((ts - 0.08) / 0.5, 0.0, 1.0)
		for i in 8:
			var a: float = TAU * (float(i) + 0.5) / 8.0
			var p3: Vector3 = suelo + Vector3(cos(a), sin(a), 0.0) * r1 * (0.7 + 0.35 * up) + Vector3(0.0, 0.0, 4.0 * up)
			if _mia(capa, p3):
				capa.draw_circle(_p(p3), 2.0 + 4.0 * up, Color(POLVO, 0.35 * (1.0 - up)))
	# el destello donde da la cabeza
	var pulso: float = exp(-ts / 0.05)
	if pulso > 0.04 and _mia(capa, c + Vector3(0.0, 0.01, 0.0)):
		BarridoAire.destello(capa, _p(c), 6.0 + 14.0 * pulso, Color(BLANCO, pulso), 0.785)


# GRITO: {t: [cada golpe de voz], boca: Vector3, maza: [la cabeza de cada maza alzada], r1}
func _grito(capa: Node2D, e: Dictionary) -> void:
	var boca: Vector3 = e["boca"]
	var r1: float = float(e["r1"])
	for j in (e["t"] as Array).size():
		var ts: float = _t - float(e["t"][j])
		if ts < 0.0 or ts > 0.5:
			continue
		var u: float = ts / 0.5
		var vida: float = 1.0 - u
		# la maza alzada brilla en cada golpe de voz
		for m in e["maza"]:
			var pulso: float = exp(-ts / 0.07)
			if pulso > 0.05 and _mia(capa, (m as Vector3) + Vector3(0.0, 0.01, 0.0)):
				BarridoAire.destello(capa, _p(m), 4.0 + 9.0 * pulso, Color(ORO, pulso), 0.785 * float(j))
		# ondas de sonido delante de la boca: medias lunas que se abren hacia delante y a los lados
		for k in 3:
			var tk: float = ts - 0.06 * float(k)
			if tk < 0.0 or tk > 0.3:
				continue
			var uk: float = tk / 0.3
			var rr: float = 5.0 + 30.0 * uk
			var n: int = 10
			for i in n:
				var a0: float = lerpf(-1.9, 1.9, float(i) / n) + PI * 0.5
				var a1: float = lerpf(-1.9, 1.9, float(i + 1) / n) + PI * 0.5
				var p0: Vector3 = boca + Vector3(cos(a0), sin(a0), 0.0) * rr
				var p1: Vector3 = boca + Vector3(cos(a1), sin(a1), 0.0) * rr
				if i % 3 == 2 or not _mia(capa, (p0 + p1) * 0.5):
					continue
				BarridoAire.cometa(capa, _p(p0), _p(p1), 5.0, Color(ORO, 0.55 * (1.0 - uk)))
				BarridoAire.cometa(capa, _p(p0), _p(p1), 1.8, Color(BLANCO, 0.95 * (1.0 - uk)))
		# el aro de sonido que se abre hasta el alcance, a trozos, a la altura del pecho y bajando
		var rr: float = lerpf(8.0, r1, 1.0 - pow(1.0 - u, 2.0))
		var c: Vector3 = Vector3(0.0, 0.0, boca.z * 0.6 * (1.0 - u))
		_aro(capa, c, rr, 6.0 * vida + 1.5, Color(ORO, 0.5 * vida), Color(BLANCO, 0.85 * vida), 0.12, j)


# MURO: {t: [cada golpe de la maza], c: [donde da cada golpe], abre: cuando se abre el muro, pecho: alto, r1}
func _muro(capa: Node2D, e: Dictionary) -> void:
	for j in (e["t"] as Array).size():
		var ts: float = _t - float(e["t"][j])
		if ts < 0.0 or ts > 0.22:
			continue
		var c: Vector3 = e["c"][j]
		if not _mia(capa, c + Vector3(0.0, 0.01, 0.0)):
			continue
		var pulso: float = exp(-ts / 0.045)
		BarridoAire.destello(capa, _p(c), 5.0 + 11.0 * pulso, Color(BLANCO, pulso), 0.785)
		# chispas de metal
		var r := RandomNumberGenerator.new()
		r.seed = 31 + j * 17
		for i in 7:
			var a: float = r.randf() * TAU
			var v: float = r.randf_range(50.0, 110.0)
			var d2: Vector2 = Vector2(cos(a), sin(a) * 0.7 - 0.3)
			var p0: Vector2 = _p(c) + d2 * v * ts
			var p1: Vector2 = _p(c) + d2 * v * maxf(ts - 0.03, 0.0)
			capa.draw_line(p1, p0, Color(1.0, 0.92, 0.6, 1.0 - ts / 0.22), 1.0)
	var ta: float = _t - float(e["abre"])
	if ta < 0.0 or ta > 0.55:
		return
	var u: float = clampf(ta / 0.4, 0.0, 1.0)
	var vida: float = 1.0 - clampf((ta - 0.25) / 0.3, 0.0, 1.0)
	var r1: float = float(e["r1"])
	var rr: float = lerpf(6.0, r1, 1.0 - pow(1.0 - u, 2.2))
	var z: float = float(e["pecho"])
	# la onda azul gruesa a la altura del pecho, y su reflejo en el suelo
	_aro(capa, Vector3(0.0, 0.0, z), rr, 6.0 * vida + 1.0, Color(AZUL, 0.5 * vida), Color(BLANCO, 0.9 * vida))
	_aro(capa, Vector3.ZERO, rr * 0.98, 2.0, Color(AZUL, 0.3 * vida), Color(0, 0, 0, 0))
	# la cortina: rayas que suben del suelo a la onda, como un muro que se levanta
	for i in 24:
		var a: float = TAU * (float(i) + 0.5) / 24.0
		var base: Vector3 = Vector3(cos(a), sin(a), 0.0) * rr
		if not _mia(capa, base):
			continue
		var arriba: Vector3 = base + Vector3(0.0, 0.0, z * (0.6 + 0.4 * sin(float(i) * 1.7 + ta * 12.0) * 0.5))
		capa.draw_line(_p(base), _p(arriba), Color(AZUL, 0.45 * vida), 1.0)
