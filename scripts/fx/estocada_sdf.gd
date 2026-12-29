# ============================================================
#  estocada_sdf.gd -- LA ESTOCADA QUE SE VE (22/12/2026), para los personajes nuevos (el estoque). La estela de tajo no sirve
#  en una estocada: la punta va recta y la estela se esconde detras de la hoja (el jefe: "un poco puta mierda"). Esta pinta la
#  VELOCIDAD de la estocada y el movimiento de los amagos, con la hoja DE VERDAD (le dan el camino del puño y de la punta):
#    ESTOCADA  mientras se lanza: 5 copias de la hoja por detras (las rayas se amontonaban desde algunas direcciones). Al llegar: un
#              destello en la punta (sin rayo hacia delante: parecia que pegaba a distancia) y dos anillos de aire que se abren alrededor.
#    AMAGO     (el baiteo de las fintas) la hoja deja copias tenues por donde amaga y una raya corta en la punta.
#  Cada estocada: {t: tiempos, f: punta (Vector3), d: puño (Vector3), golpe: t de llegada, fuerza: 1 la normal}.
#  Cada amago: {t, f, d}. Mismos ejes que tajo_hoja.gd y escudazo_sdf.gd: el cuerpo mirando al SUR, x = derecha de la pantalla,
#  y = hacia la camara, z = alto en px; lo de delante, achatado como el suelo del muñeco (K).
# ============================================================
extends Node2D

const K := 0.7071
const T_ANILLO := 0.26
const T_ECO := 0.055       # cada eco de la hoja, este tanto por detras
const T_QUEDA := 0.2       # lo que se quedan las rayas tras llegar (la estocada dura dos fotogramas: que se vean)
const BLANCO := BarridoAire.BLANCO
const AIRE := BarridoAire.AIRE
const ACERO := Color(0.86, 0.90, 0.97)

var estocadas: Array = []
var amagos: Array = []
var giro: float = 0.0
var mover_solo: bool = true
var elem: int = 0   # (26/12) el arma imbuida (golpe_elemento.gd)
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, las_estocadas: Array, los_amagos: Array = [], espera: float = 0.0) -> Node2D:
	var n: Node2D = new()
	n.estocadas = las_estocadas
	n.amagos = los_amagos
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
	for e in estocadas:
		fin = maxf(fin, float(e["golpe"]) + maxf(T_ANILLO, 2.0 * T_NACE + T_VIVE) + 0.05)
	for a in amagos:
		fin = maxf(fin, float(a["t"][-1]) + 0.16)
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


# Un punto del camino ('f' o 'd') en el instante t, ya girado y achatado.
func _en(g: Dictionary, k: String, t: float) -> Vector3:
	var ts: Array = g["t"]
	var i: int = clampi(ts.bsearch(t) - 1, 0, ts.size() - 2)
	var u: float = clampf((t - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.0001), 0.0, 1.0)
	var v: Vector3 = (g[k][i] as Vector3).lerp(g[k][i + 1], u)
	var r: Vector2 = Vector2(v.x, v.y).rotated(giro)
	return Vector3(r.x, r.y * K, v.z)


func _p(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y - v.z)


func _mia(capa: Node2D, v: Vector3) -> bool:
	return (v.y < 0.0) == (capa == _atras)


func _pintar(capa: Node2D) -> void:
	for a in amagos:
		_amago(capa, a)
	for e in estocadas:
		_lanza(capa, e)
		_llega(capa, e)
		if elem != 0:
			preload("res://scripts/fx/golpe_elemento.gd").estocada(capa, self, e, _t, elem)
		if bool(e.get("ondas", true)):   # (22/12, el jefe) solo la unica o la que remata
			_ondas(capa, e)


# Dos vectores de lado de un eje (para las rayas y los anillos alrededor de la hoja).
func _lados(eje: Vector3) -> Array:
	var a: Vector3 = eje.cross(Vector3(0.0, 0.0, 1.0))
	if a.length() < 0.05:
		a = eje.cross(Vector3(1.0, 0.0, 0.0))
	a = a.normalized()
	return [a, a.cross(eje).normalized()]


# MIENTRAS SE LANZA: la hoja deja ecos y, alrededor, rayas de velocidad de donde estaba la punta a donde esta.
func _lanza(capa: Node2D, e: Dictionary) -> void:
	var t0: float = float(e["t"][0])
	var tg: float = float(e["golpe"])
	if _t <= t0 or _t > tg + T_QUEDA:
		return
	var fz: float = float(e.get("fuerza", 1.0))
	var apaga: float = clampf((_t - tg) / T_QUEDA, 0.0, 1.0)
	var cab: float = minf(_t, tg)
	var va: float = clampf((cab - t0) / maxf(tg - t0, 0.01), 0.0, 1.0)
	var punta: Vector3 = _en(e, "f", cab)
	if not _mia(capa, punta):
		return
	# (22/12, el jefe: las rayas se amontonaban desde algunas direcciones) LAS COPIAS DE LA HOJA, como el baiteo de las fintas
	# pero mas fuertes: 5 copias de acero por detras, que se apagan una tras otra y, al llegar, se recogen sobre la hoja
	for k in [5, 4, 3, 2, 1]:
		var tk: float = maxf(t0, cab - T_ECO * float(k) * (1.0 - 0.7 * apaga))
		var al: float = 0.95 * (1.0 - float(k) / 6.0) * maxf(va, 0.5) * (1.0 - apaga)
		var d: Vector2 = _p(_en(e, "d", tk))
		var f: Vector2 = _p(_en(e, "f", tk))
		BarridoAire.cometa(capa, d, f, 5.0 * fz, Color(AIRE, 0.35 * al))
		BarridoAire.cometa(capa, d, f, 2.0, Color(ACERO, al))
# AL LLEGAR: el destello en la punta (las ondas, en _ondas).
# AL LLEGAR: el destello y los anillos de aire alrededor de la punta.
func _llega(capa: Node2D, e: Dictionary) -> void:
	var tg: float = float(e["golpe"])
	var ts: float = _t - tg
	if ts < 0.0 or ts > T_ANILLO:
		return
	var fz: float = float(e.get("fuerza", 1.0))
	var punta: Vector3 = _en(e, "f", tg)
	var eje: Vector3 = punta - _en(e, "d", tg)
	if eje.length() < 0.5:
		return
	eje = eje.normalized()
	# (22/12, el jefe) sin rayo hacia delante: parecia que pegaba a distancia
	if not _mia(capa, punta):
		return
	var pulso: float = exp(-ts / 0.045)
	if pulso > 0.04:
		BarridoAire.destello(capa, _p(punta), (5.0 + 12.0 * pulso) * fz, Color(BLANCO, pulso), 0.785)
	if e.get("anillo", false):   # (24/12, los puños) un anillo de aire que se abre alrededor del puño, de canto al golpe
		_anillo(capa, punta, eje, ts / T_ANILLO, fz)
	# (22/12, el jefe: "las ondas que salgan hacia atras alrededor del estoque, como el venablo de tormenta") las ondas van
	# aparte, en _ondas: nacen en la punta mientras se lanza y corren hacia atras

func _anillo(capa: Node2D, c: Vector3, eje: Vector3, u: float, fz: float) -> void:
	var a: Vector3 = eje.cross(Vector3(0, 0, 1))
	if a.length() < 0.1:
		a = eje.cross(Vector3(1, 0, 0))
	a = a.normalized()
	var b: Vector3 = eje.cross(a).normalized()
	var r: float = (3.0 + 14.0 * (1.0 - pow(1.0 - u, 2.0))) * fz
	var al: float = (1.0 - u) * 0.9
	var pts := PackedVector2Array()
	for i in 25:
		var g: float = TAU * float(i) / 24.0
		pts.append(_p(c + eje * (3.0 * u * fz) + (a * cos(g) + b * sin(g)) * r))
	capa.draw_polyline(pts, Color(BLANCO, al), maxf(1.0, 3.5 * (1.0 - u) * fz))

# EL AMAGO: copias tenues de la hoja por donde va, y una raya corta en la punta.
func _amago(capa: Node2D, a: Dictionary) -> void:
	var t0: float = float(a["t"][0])
	var t1: float = float(a["t"][-1])
	if _t <= t0 or _t > t1 + 0.16:
		return
	var apaga: float = clampf((_t - t1) / 0.16, 0.0, 1.0)
	var cab: float = minf(_t, t1)
	var punta: Vector3 = _en(a, "f", cab)
	if not _mia(capa, punta):
		return
	for k in [4, 3, 2, 1]:
		var tk: float = maxf(t0, cab - 0.045 * float(k))
		var al: float = 0.6 * (1.0 - float(k) / 5.0) * (1.0 - apaga)
		BarridoAire.cometa(capa, _p(_en(a, "d", tk)), _p(_en(a, "f", tk)), 2.0, Color(ACERO, al))
	var antes: Vector3 = _en(a, "f", maxf(t0, cab - 0.14))
	if _p(punta).distance_to(_p(antes)) > 1.5:
		BarridoAire.cometa(capa, _p(antes), _p(punta), 1.8, Color(BLANCO, 0.9 * (1.0 - apaga)))


# LAS ONDAS (como las del Venablo de tormenta, lanza_onda.gd): medias lunas blancas alrededor de la hoja, abombadas hacia
# delante y abiertas hacia atras. Nacen en la punta cada T_NACE mientras se lanza (y unas mas al llegar), corren HACIA ATRAS
# por el estoque, se abren y se rompen en trozos. En pantalla: siempre se leen, mire donde mire.
const T_NACE := 0.045
const T_VIVE := 0.24


func _ondas(capa: Node2D, e: Dictionary) -> void:
	var t0: float = float(e["t"][0])
	var tg: float = float(e["golpe"])
	var fz: float = float(e.get("fuerza", 1.0))
	var n: int = int((tg - t0) / T_NACE) + 3
	for j in n:
		var tn: float = t0 + T_NACE * float(j)
		var edad: float = (_t - tn) / T_VIVE
		if edad < 0.0 or edad >= 1.0:
			continue
		var cuando: float = minf(tn, tg)
		var punta: Vector3 = _en(e, "f", cuando)
		if not _mia(capa, punta):
			continue
		var p: Vector2 = _p(punta)
		var dir: Vector2 = p - _p(_en(e, "d", cuando))
		var largo: float = dir.length()
		if largo < 0.5:
			continue
		dir /= largo
		var fuerte: float = 1.0 if tn >= tg - 0.001 else 0.75
		var c: Vector2 = p - dir * (largo * 0.8 * (1.0 - pow(1.0 - edad, 2.0)))   # corre hacia atras por la hoja
		_media_luna(capa, dir, c, edad, (7.0 + 4.0 * float(j % 3)) * fz * fuerte, j)


func _media_luna(capa: Node2D, dir: Vector2, c: Vector2, edad: float, tam: float, sal: int) -> void:
	var nor: Vector2 = dir.orthogonal()
	var r := RandomNumberGenerator.new()
	r.seed = 1234 + sal * 131
	var alto_o: float = tam * (0.7 + 0.9 * edad)
	var hondo: float = alto_o * 0.4
	var trozos: int = 12
	var grueso: float = 1.4 * (1.0 - edad) + 0.6
	var quita: float = edad * edad * 0.9   # lo que se rompe
	for i in trozos:
		if r.randf() < quita:
			continue
		var a0: float = lerpf(-1.3, 1.3, float(i) / trozos)
		var a1: float = lerpf(-1.3, 1.3, float(i + 1) / trozos)
		var p0: Vector2 = c + dir * hondo * cos(a0) + nor * alto_o * sin(a0)
		var p1: Vector2 = c + dir * hondo * cos(a1) + nor * alto_o * sin(a1)
		capa.draw_line(p0, p0.lerp(p1, 1.0 - quita * 0.6), Color(BLANCO, 1.0 - edad * 0.5), grueso)
