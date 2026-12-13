# ============================================================
#  raja.gd -- LA RAJA DE UN CORTE DE VACIO (13/12, el jefe: "los cortes, mas como el cielo cuando esta sin abrir"). La grieta cerrada de
#  Fauces del Vacio (eclipse_brecha.gd) siguiendo el camino del arma: nace por donde va pasando el filo, se entreabre un momento
#  (dentro, el vacio con sus estrellas) y se cierra. Con sus grietitas saliendo a los lados. No tiñe nada: es su propio dibujo.
#   camino: puntos del corte (globales); cuando: segundos en que pasa el filo por cada uno; abre: lo ancha que se entreabre (px).
#  Sin class_name: por preload.
# ============================================================
extends Node2D

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const PASO := 4.0
const T_ABRE := 0.09
const T_CIERRA := 0.16

var vida: float = 0.42       # lo que aguanta cada tramo desde que nace
var abre: float = 4.0
var gordo: float = 1.0       # grosor del trazo (los golpes pequeños, menos)
var ritmo: float = 1.0
var _t: float = 0.0
var _pts := PackedVector2Array()
var _fuera := PackedVector2Array()   # hacia donde es "el lado" en cada punto
var _t0 := PackedFloat32Array()
var _ancho := PackedFloat32Array()
var _ramas: Array = []
var _trozos: Array = []
var _fin: float = 0.0
var _capa: Node2D
var _rng := RandomNumberGenerator.new()


static func crear(padre: Node, camino: PackedVector2Array, cuando: PackedFloat32Array, abre_: float, gordo_: float, semilla: int, z: int, ritmo_: float = 1.0, vida_: float = 0.42) -> Node2D:
	if padre == null or camino.size() < 2:
		return null
	var n = load("res://scripts/fx/vacio/raja.gd").new()
	n.abre = abre_
	n.gordo = gordo_
	n.ritmo = ritmo_
	n.vida = vida_
	n._rng.seed = semilla * 41 + 3
	n.z_as_relative = false
	n.z_index = z
	padre.add_child(n)
	n._montar(camino, cuando)
	return n


func _montar(camino: PackedVector2Array, cuando: PackedFloat32Array) -> void:
	# repartido en pasos iguales
	var largo: float = 0.0
	for i in camino.size() - 1:
		largo += camino[i].distance_to(camino[i + 1])
	var n: int = maxi(int(largo / PASO), 4)
	var k: int = 0
	var antes: float = 0.0
	var limpio := PackedVector2Array()
	for i in n + 1:
		var d: float = largo * float(i) / float(n)
		while k < camino.size() - 2 and antes + camino[k].distance_to(camino[k + 1]) < d:
			antes += camino[k].distance_to(camino[k + 1])
			k += 1
		var f: float = clampf((d - antes) / maxf(camino[k].distance_to(camino[k + 1]), 0.01), 0.0, 1.0)
		limpio.append(to_local(camino[k].lerp(camino[k + 1], f)))
		_t0.append(lerpf(cuando[k], cuando[k + 1], f))
	# quiebros SECOS: tramos rectos entre puntos que saltan a un lado y a otro (una grieta, no una onda)
	var salto: Array = []
	for i in n / 2 + 2:
		salto.append((1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(1.4, 4.0) * maxf(gordo, 0.75))
	for i in n + 1:
		var tan: Vector2 = (limpio[mini(i + 1, n)] - limpio[maxi(i - 1, 0)]).normalized()
		var lado: Vector2 = tan.orthogonal()
		_fuera.append(lado)
		var s: float = float(i) / float(n)
		_pts.append(limpio[i] + lado * lerpf(float(salto[i / 2]), float(salto[i / 2 + 1]), 0.5 * float(i % 2)))
		_ancho.append(pow(maxf(sin(PI * s), 0.0), 0.7) * _rng.randf_range(0.7, 1.25))
		_fin = maxf(_fin, _t0[i] + vida)
		# las grietitas: mas y mas largas por el medio, hacia los dos lados
		if i > 0 and i < n and _rng.randf() < 0.8:
			var ld: float = 1.0 if _rng.randf() < 0.5 else -1.0
			var dr: Vector2 = (lado * ld + tan * _rng.randf_range(-0.8, 0.8)).normalized()
			var l: float = _rng.randf_range(2.6, 5.4) * maxf(gordo, 0.75) * (0.5 + 0.7 * sin(PI * s))
			var r: Array = []
			var p := Vector2.ZERO
			for j in _rng.randi_range(2, 3):
				p += dr.rotated(_rng.randf_range(-0.7, 0.7)) * l
				r.append(p)
			var fork: Array = []
			if _rng.randf() < 0.5:
				fork = [r[0], (r[0] as Vector2) + dr.rotated(_rng.randf_range(0.6, 1.1) * ld) * l * 1.2]
			_ramas.append({"i": i, "ld": ld, "pts": r, "fork": fork})
		if i % 4 == 2:
			_trozos.append({"i": i, "a": (lado * (1.0 if _rng.randf() < 0.5 else -1.0)).angle() + _rng.randf_range(-0.6, 0.6), "v": _rng.randf_range(12.0, 34.0) * gordo,
				"g": _rng.randf_range(0.0, TAU), "w": _rng.randf_range(-8.0, 8.0), "l": _rng.randf_range(1.8, 3.4) * gordo})
	_capa = Node2D.new()
	add_child(_capa)
	_capa.draw.connect(_pintar)
	CapaPixel.meter(_capa)   # FINO: con el pixel gordo las grietitas se quedaban en manchas


func _process(delta: float) -> void:
	_t += delta * ritmo
	if _t >= _fin + 0.1:
		queue_free()
		return
	_capa.queue_redraw()


# cuanto esta entreabierto el punto i ahora (0 = cerrada; < 0 = no esta)
func _ab(i: int) -> float:
	var t: float = _t - _t0[i]
	if t < 0.0 or t > vida:
		return -1.0
	return minf(smoothstep(0.0, T_ABRE, t), 1.0 - smoothstep(vida - T_CIERRA * 1.6, vida - T_CIERRA * 0.5, t))


func _pintar() -> void:
	var ci: CanvasItem = _capa
	var n: int = _pts.size()
	var ab := PackedFloat32Array()
	for i in n:
		ab.append(_ab(i))
	for r in _ramas:
		var i: int = r["i"]
		if ab[i] < 0.0:
			continue
		var o: Vector2 = _pts[i] + _fuera[i] * float(r["ld"]) * abre * _ancho[i] * ab[i]
		var ver: float = clampf((_t - _t0[i]) / 0.1, 0.0, 1.0)
		var prev: Vector2 = o
		for p in r["pts"]:
			var q: Vector2 = o + (p as Vector2) * ver
			ci.draw_line(prev, q, Ab.VIOLETA, 1.0)
			prev = q
		if not (r["fork"] as Array).is_empty():
			ci.draw_line(o + (r["fork"][0] as Vector2) * ver, o + (r["fork"][1] as Vector2) * ver, Ab.VIOLETA, 1.0)
	for capa in 3:
		for i in n - 1:
			if ab[i] < 0.0 or ab[i + 1] < 0.0:
				continue
			var w0: Vector2 = _fuera[i] * abre * _ancho[i] * ab[i]
			var w1: Vector2 = _fuera[i + 1] * abre * _ancho[i + 1] * ab[i + 1]
			var a: Vector2 = _pts[i]
			var b: Vector2 = _pts[i + 1]
			if capa == 0:      # el canto negro de fuera
				ci.draw_line(a + w0, b + w1, Ab.NEGRO, 4.0 * gordo)
				ci.draw_line(a - w0, b - w1, Ab.NEGRO, 4.0 * gordo)
			elif capa == 1:    # los labios encendidos
				ci.draw_line(a + w0, b + w1, Ab.VIOLETA, 2.4 * gordo)
				ci.draw_line(a - w0, b - w1, Ab.VIOLETA, 2.4 * gordo)
				var vivo: Color = Ab.AZUL_VIVO if sin(_t * 30.0 + float(i) * 0.7) > -0.3 else Ab.AZUL
				ci.draw_line(a + w0, b + w1, vivo, 1.0)
				ci.draw_line(a - w0, b - w1, vivo, 1.0)
			elif w0.length() + w1.length() > 2.4:      # dentro, el vacio
				Ab._poli(ci, PackedVector2Array([a + w0 * 0.8, b + w1 * 0.8, b - w1 * 0.8, a - w0 * 0.8]), Ab.NEGRO if i % 5 > 1 else Ab.NOCHE)
				if i % 3 == 1 and sin(_t * 11.0 + float(i)) > -0.3:
					ci.draw_rect(Rect2(a + w0 * (float(i * 7 % 5) / 5.0 - 0.4), Vector2(1.6, 1.6)), Ab.LILA if i % 2 == 0 else Ab.AZUL_VIVO)
	for e in _trozos:
		var t: float = _t - _t0[int(e["i"])] - 0.03
		if t < 0.0 or t > 0.4:
			continue
		var k: float = t / 0.4
		var pe: Vector2 = _pts[int(e["i"])] + Vector2.from_angle(e["a"]) * (3.0 + float(e["v"]) * (1.0 - pow(1.0 - k, 2.0))) + Vector2(0, 6.0 * k * k)
		Rota.esquirla(ci, pe, float(e["g"]) + float(e["w"]) * t, float(e["l"]) * (1.0 - 0.6 * k * k), k)
