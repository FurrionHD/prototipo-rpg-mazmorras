# ============================================================
#  LOS DIBUJOS DEL VENABLO DE TORMENTA (11/12; memoria arboles-magia-venablo). Tres efectos, tres versiones de cada uno para
#  el visto bueno (tools/lamina_venablo):
#   TRUENO (Trueno final, circulo de 50 alrededor de sus pies)
#     1 ANILLO    una onda de rayo a ras de suelo que se abre hasta el borde
#     2 RAYOS     cinco rayos cortos que caen del cielo dentro del circulo
#     3 TELARAÑA  grietas de rayo que salen de sus pies arrastrandose por el suelo
#   LANZA (Lanza clavada, mientras espera su turno; vida < 0 = hasta apagar())
#     1 EN EL SUELO  la lanza de RAYO (no de madera: el jefe) clavada a su lado, soltando chispitas
#     2 EN EL        el rayo clavado en el cuerpo, de lado, con arquitos alrededor
#     3 DEL CIELO    el rayo clavado de arriba abajo, atravesandole hasta el suelo
#   CHISPA (la de la Lanza clavada, de el a uno pegado; destino = pies del otro, relativo)
#     1 ARCO      un zigzag gordo que tiembla
#     2 DOS HILOS dos arcos finos curvados
#     3 BOLA      una bola de luz que salta en parabola y revienta
#  Pixel (CapaPixel grueso), tonos MACIZOS y lo que se acaba ENCOGE (leccion de los Filos epicos).
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

enum Tipo { TRUENO, LANZA, CHISPA }
const DUR := {Tipo.TRUENO: 0.7, Tipo.LANZA: 1.4, Tipo.CHISPA: 0.45}
const R := 50.0
const OSCURO := Color(0.55, 0.45, 0.05)
const AMARILLO := Color(0.98, 0.85, 0.2)
const CLARO := Color(1.0, 0.97, 0.55)
const BLANCO := Color(1.0, 1.0, 0.95)

var tipo: int = Tipo.TRUENO
var version: int = 1
var destino: Vector2 = Vector2.ZERO
var alto: float = 24.0
var vida: float = 0.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _semilla: int = 0
var _cosas: Array = []


static func crear(padre: Node, pies: Vector2, semilla: int, tipo_: int, version_: int = 1, destino_: Vector2 = Vector2.ZERO,
		alto_: float = 24.0, espera: float = 0.0) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/venablo_rayos.gd").new()
	e.tipo = tipo_
	e.version = version_
	e.destino = destino_
	e.alto = alto_
	e.vida = DUR[tipo_]
	e._t = -maxf(espera, 0.0)
	e._semilla = hash(semilla)
	e._rng.seed = e._semilla
	e.position = pies
	e.z_as_relative = false
	e.z_index = Game.Z_PERSONAJES + 2
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._montar()
	return e


# Desde la cola de efectos (pasivas_vista), con lo elegido por el jefe en la lamina: TRUENO = 2 Rayos (peso 0: solo el golpe,
# sin dibujo: los de dentro del circulo que no son el centro), CHISPA = 1 Arco (de a a v), LANZA = 3 Del cielo, colgada del
# cuerpo de v hasta que llegue otra con peso 0 (o se vaya el cuerpo).
static func desde_evento(cual: int, arena: Node2D, tm, a: Combatant, v: Combatant, semilla: int, vuelo: float, peso: float) -> void:
	var pies: Vector2 = tm.pies_de(v)
	var alto: float = tm.bulto_de(v).size.y
	match cual:
		0:
			if peso >= 1.0:
				crear(arena, pies, semilla, Tipo.TRUENO, 2, Vector2.ZERO, alto, vuelo)
		1:
			if a != null and tm.cuerpo_de(a) != null:
				crear(arena, tm.pies_de(a), semilla, Tipo.CHISPA, 1, pies - tm.pies_de(a), tm.bulto_de(a).size.y, vuelo)
		2:
			var cuerpo: Node2D = tm.cuerpo_de(v)
			var vieja = cuerpo.get_meta(&"venablo_clavada", null)
			if vieja != null and is_instance_valid(vieja):
				vieja.apagar()
			cuerpo.remove_meta(&"venablo_clavada")
			if peso >= 1.0:
				var e = crear(cuerpo, cuerpo.to_local(arena.to_global(pies)), semilla, Tipo.LANZA, 3, Vector2.ZERO, alto, vuelo)
				e.vida = -1.0
				cuerpo.set_meta(&"venablo_clavada", e)


func apagar() -> void:
	vida = _t + 0.15


func _montar() -> void:
	CapaPixel.meter(self, true)
	if tipo == Tipo.TRUENO:
		var n: int = 5 if version == 2 else 6
		for i in n:
			var ang: float = TAU * float(i) / n + _rng.randf_range(-0.4, 0.4)
			var d: float = _rng.randf_range(0.45, 0.95) * R if version == 2 else R
			_cosas.append({"ang": ang, "d": d, "t0": _rng.randf_range(0.0, 0.22)})


func _process(delta: float) -> void:
	_t += delta
	if vida >= 0.0 and _t >= vida:
		queue_free()
		return
	if _t >= 0.0:
		queue_redraw()


# En el suelo los circulos son ovalos (como los charcos).
func _suelo(ang: float, d: float) -> Vector2:
	return Vector2(cos(ang) * d, sin(ang) * d * 0.5)


# Un zigzag de a a b; el temblor cambia cada 'cada' segundos (mismo dibujo dentro de cada tramo).
func _zigzag(a: Vector2, b: Vector2, trozos: int, abre: float, sal: int, cada: float = 0.06) -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = _semilla + sal * 977 + int(_t / cada) * 31
	var nor: Vector2 = (b - a).orthogonal().normalized()
	var out := PackedVector2Array([a])
	for i in range(1, trozos):
		out.append(a.lerp(b, float(i) / trozos) + nor * r.randf_range(-abre, abre))
	out.append(b)
	return out


func _rayo(p: PackedVector2Array, gordo: float) -> void:
	if gordo <= 0.3:
		return
	draw_polyline(p, AMARILLO, gordo * 1.8 + 0.6)
	draw_polyline(p, BLANCO, maxf(gordo * 0.5, 1.0))


func _draw() -> void:
	match tipo:
		Tipo.TRUENO: _trueno()
		Tipo.LANZA: _lanza()
		Tipo.CHISPA: _chispa()


func _trueno() -> void:
	var dur: float = DUR[Tipo.TRUENO]
	var k: float = _t / dur
	var fin: float = clampf((1.0 - k) / 0.3, 0.0, 1.0)
	# El fogonazo en sus pies.
	if k < 0.25:
		draw_circle(Vector2.ZERO, 9.0 * (1.0 - k / 0.25), CLARO)
	match version:
		1:
			var rr: float = R * clampf(k / 0.45, 0.08, 1.0)
			var pts := PackedVector2Array()
			var r := RandomNumberGenerator.new()
			r.seed = _semilla + int(_t / 0.05)
			for i in 25:
				var ang: float = TAU * i / 24.0
				pts.append(_suelo(ang, rr + (r.randf_range(-4.0, 4.0) if i < 24 else 0.0)))
			pts[24] = pts[0]
			_rayo(pts, 2.5 * fin)
		2:
			for i in _cosas.size():
				var c: Dictionary = _cosas[i]
				var kk: float = (_t - c.t0) / 0.3
				if kk < 0.0 or kk > 1.0:
					continue
				var pie: Vector2 = _suelo(c.ang, c.d)
				_rayo(_zigzag(pie + Vector2(0.0, -90.0), pie, 6, 5.0, i), 3.0 * (1.0 - kk))
				draw_circle(pie, 6.0 * (1.0 - kk), CLARO)
		3:
			var largo: float = clampf(k / 0.4, 0.0, 1.0)
			for i in _cosas.size():
				var c: Dictionary = _cosas[i]
				var b: Vector2 = _suelo(c.ang, c.d * largo)
				var p := _zigzag(Vector2.ZERO, b, 5, 4.0, i, 0.08)
				_rayo(p, 2.0 * fin)
				if largo > 0.6 and p.size() > 3:   # una rama
					_rayo(_zigzag(p[2], p[2] + _suelo(c.ang + 0.8, 14.0 * largo), 3, 2.0, i + 50, 0.08), 1.2 * fin)


func _lanza() -> void:
	var k: float = clampf(_t / 0.12, 0.0, 1.0) if vida < 0.0 else minf(clampf(_t / 0.12, 0.0, 1.0), clampf((vida - _t) / 0.15, 0.0, 1.0))
	if k <= 0.0:
		return
	match version:
		1:
			var base := Vector2(13, 2)
			_quemado(base)
			_rayo_clavado(base, base + Vector2(7, -30) * k)
			_chispitas(base + Vector2(2, -6), 2)
		2:
			var dentro := Vector2(-2, -alto * 0.45)
			_rayo_clavado(dentro, dentro + Vector2(20, -18) * k)
			_chispitas(dentro, 3)
		3:
			_rayo_clavado(Vector2(0, -alto * 0.3), Vector2(0, -alto * 0.3) + Vector2(1, -alto - 14) * k)
			_chispitas(Vector2(0, 2), 2)


# La lanza de RAYO clavada: un zigzag macizo, gordo arriba y en punta en lo clavado, que tiembla y late (fogonazo cada 0,35 s).
func _rayo_clavado(clavo: Vector2, cola: Vector2) -> void:
	var p := _zigzag(clavo, cola, 4, 3.0, 5, 0.09)
	var late: float = 1.0 + 0.6 * float(fmod(_t, 0.35) < 0.07)
	for i in p.size() - 1:
		var g: float = lerpf(1.2, 3.6, float(i + 1) / (p.size() - 1)) * late
		draw_line(p[i], p[i + 1], AMARILLO, g * 1.8 + 0.6)
	for i in p.size() - 1:
		var g: float = lerpf(1.2, 3.6, float(i + 1) / (p.size() - 1)) * late
		draw_line(p[i], p[i + 1], BLANCO, maxf(g * 0.5, 1.0))
	draw_circle(cola, 2.6 * late, CLARO)


# La quemadura en el suelo donde entra: un ovalo oscuro con rajitas.
func _quemado(p: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(p + _suelo(TAU * i / 10.0, 6.0))
	draw_colored_polygon(pts, OSCURO)
	for i in 3:
		var d: Vector2 = _suelo(TAU * i / 3.0 + 0.5, 1.0)
		draw_line(p + d * 5.0, p + d * 10.0, AMARILLO, 1.0)


# Arquitos cortos alrededor de p que se encienden a ratos.
func _chispitas(p: Vector2, n: int) -> void:
	var tramo: int = int(_t / 0.09)
	var r := RandomNumberGenerator.new()
	r.seed = _semilla + tramo * 13
	for i in n:
		if r.randf() < 0.45:
			continue
		var ang: float = r.randf() * TAU
		_rayo(_zigzag(p, p + Vector2.from_angle(ang) * r.randf_range(7.0, 12.0), 3, 2.5, tramo * 7 + i, 0.09), 1.0)


func _chispa() -> void:
	var dur: float = DUR[Tipo.CHISPA]
	var k: float = _t / dur
	var fin: float = clampf((1.0 - k) / 0.4, 0.0, 1.0)
	var a := Vector2(0, -alto * 0.5)
	var b: Vector2 = destino + Vector2(0, -alto * 0.5)
	match version:
		1:
			_rayo(_zigzag(a, b, 6, 6.0, 1), 2.5 * fin)
			draw_circle(b, 5.0 * fin, CLARO)
		2:
			for j in 2:
				var curva: Vector2 = (b - a).orthogonal().normalized() * (9.0 if j == 0 else -7.0)
				var pts := PackedVector2Array()
				var r := RandomNumberGenerator.new()
				r.seed = _semilla + j * 101 + int(_t / 0.05)
				for i in 9:
					var f: float = i / 8.0
					pts.append(a.lerp(b, f) + curva * sin(f * PI) + Vector2(r.randf_range(-2, 2), r.randf_range(-2, 2)) * float(i > 0 and i < 8))
				_rayo(pts, 1.3 * fin)
		3:
			var f: float = clampf(k / 0.6, 0.0, 1.0)
			if f < 1.0:
				var p: Vector2 = a.lerp(b, f) + Vector2(0, -22.0 * sin(f * PI))
				draw_circle(p, 5.0, AMARILLO)
				draw_circle(p, 2.5, BLANCO)
			else:
				var kk: float = (k - 0.6) / 0.4
				for i in 6:
					var d: Vector2 = Vector2.from_angle(TAU * i / 6.0 + 0.3)
					draw_line(b + d * 3.0, b + d * (4.0 + 10.0 * kk), AMARILLO, 2.0 * (1.0 - kk) + 0.5)
				draw_circle(b, 6.0 * (1.0 - kk), CLARO)
