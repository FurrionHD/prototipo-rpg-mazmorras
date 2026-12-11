# ============================================================
#  LOS GOLPES DE CADA TURNO DEL ESTALLIDO SOLAR (11/12; memoria arboles-magia-estallido-solar): lo que cae del cielo sobre los
#  de dentro del campo al empezar tu turno. Tres clases:
#    SOL      (Segundo amanecer)          luz:          oro y ambar
#    LUNA     (Luna de mediodia sola)      oscuridad:    morado y azul de noche
#    ECLIPSE  (sol + luna)                 luz Y oscuridad a la vez: oro y morado alternos
#  Tres versiones para el visto bueno (tools/lamina_golpes_cielo):
#    1 RAYOS   desde el astro cae un haz sobre CADA enemigo de dentro, con su salpicon al llegar
#    2 ONDA    un pulso baja del astro al centro del campo y se abre por el suelo hasta el borde
#    3 LLUVIA  caen motas de luz (o de sombra) por todo el campo y estallan en los de dentro
#    4 HACES   (11/12, el jefe: "que se vea como los destellos de la propia luna y el sol: que se extiendan los rayos, con
#              transparencia") los HACES del astro (los conos de luz de acechador_efectos_pixel.haces) se alargan hasta cada
#              uno de dentro: fuertes junto al astro, deshechos hacia fuera y por los lados; al llegar, su resplandor.
#    5 HALOS   (11/12, su referencia de "los tipicos halos": rayos crepusculares) el astro se enciende (resplandor blanco
#              grande) y abre un ABANICO de franjas largas y anchas, translucidas, claras y flojas alternas, sobre todo hacia
#              abajo, que cubren el campo y se deshacen con la distancia; los de dentro quedan bañados de luz.
#  crear(padre, centro, astro, objetivos, clase, version): centro = el del campo (suelo); astro = donde esta el sol/la luna
#  (relativo al centro); objetivos = los pies de los de dentro (relativos al centro).
#  Pixel (CapaPixel grueso), tonos MACIZOS; lo que se acaba ENCOGE.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

enum Clase { SOL, LUNA, ECLIPSE }
const DUR := 0.8
const R_CAMPO := 50.0
const PAL := {
	Clase.SOL: [Color(0.89, 0.49, 0.09), Color(0.99, 0.77, 0.25), Color(1.0, 0.96, 0.75)],
	Clase.LUNA: [Color(0.17, 0.09, 0.3), Color(0.43, 0.27, 0.68), Color(0.68, 0.62, 0.98)],
}

var clase: int = Clase.SOL
var version: int = 1
var astro := Vector2(0, -70)
var objetivos: Array = []
var _t: float = 0.0
var _semilla: int = 1


static func crear(padre: Node, centro: Vector2, astro_: Vector2, objetivos_: Array, clase_: int, version_: int,
		semilla: int = 1) -> Node2D:
	var g = load("res://scripts/fx/golpe_cielo.gd").new()
	g.position = centro
	g.astro = astro_
	g.objetivos = objetivos_
	g.clase = clase_
	g.version = version_
	g._semilla = semilla
	g.z_as_relative = false
	g.z_index = Game.Z_PERSONAJES + 2
	padre.add_child(g)
	CapaPixel.meter(g, true)
	return g


# (11/12, el jefe: "demasiado rapido, no tiene rotacion, muy monotono") los halos duran el doble.
const DUR_HALOS := 1.6


func _dur() -> float:
	return DUR_HALOS if version == 5 else DUR


func _process(delta: float) -> void:
	_t += delta
	if _t >= _dur():
		queue_free()
		return
	queue_redraw()


# Los tonos (oscuro, medio, claro) del golpe i: en el eclipse, alternos entre los del sol y los de la luna.
func _pal(i: int) -> Array:
	if clase == Clase.ECLIPSE:
		return PAL[Clase.SOL] if i % 2 == 0 else PAL[Clase.LUNA]
	return PAL[clase]


func _draw() -> void:
	match version:
		1: _rayos()
		2: _onda()
		3: _lluvia()
		4: _haces()
		5: _halos()


# 1: un haz del astro a cada uno; baja en 0,15 s, se queda ancho un momento y encoge; al llegar, salpicon.
func _rayos() -> void:
	for i in objetivos.size():
		var p: Array = _pal(i)
		var o: Vector2 = objetivos[i] + Vector2(0, -6)
		var t: float = _t - i * 0.05
		if t < 0.0:
			continue
		var baja: float = clampf(t / 0.15, 0.0, 1.0)
		var vive: float = clampf(1.0 - (t - 0.15) / 0.45, 0.0, 1.0)
		if vive <= 0.05 or baja < 0.08:   # (un haz de largo 0 no se puede triangular)
			continue
		var punta: Vector2 = astro.lerp(o, baja)
		var nor: Vector2 = (o - astro).orthogonal().normalized()
		var w0: float = 2.0 * vive
		var w1: float = 5.0 * vive
		draw_colored_polygon(PackedVector2Array([astro + nor * w0, punta + nor * w1, punta - nor * w1, astro - nor * w0]), p[1])
		draw_colored_polygon(PackedVector2Array([astro + nor * w0 * 0.4, punta + nor * w1 * 0.4, punta - nor * w1 * 0.4,
			astro - nor * w0 * 0.4]), p[2])
		if baja >= 1.0:
			var k: float = clampf((t - 0.15) / 0.35, 0.0, 1.0)
			_salpicon(o, k, p, i)


# 2: un pulso baja del astro al centro y se abre en anillo por el suelo (ovalo) hasta el borde del campo.
func _onda() -> void:
	var p: Array = _pal(0)
	var baja: float = clampf(_t / 0.15, 0.0, 1.0)
	if baja < 1.0:
		var q: Vector2 = astro.lerp(Vector2.ZERO, baja)
		draw_circle(q, 5.0, p[1])
		draw_circle(q, 2.5, p[2])
		return
	var k: float = clampf((_t - 0.15) / 0.5, 0.0, 1.0)
	var rr: float = 6.0 + (R_CAMPO - 6.0) * (1.0 - pow(1.0 - k, 2.0))
	var grueso: float = 4.0 * (1.0 - k) + 1.0
	for j in (2 if clase == Clase.ECLIPSE else 1):
		var pj: Array = _pal(j)
		var r_j: float = rr - j * 7.0
		if r_j <= 2.0:
			continue
		var pts := PackedVector2Array()
		for i in 33:
			var a: float = TAU * i / 32.0 + (j * 0.2)
			pts.append(Vector2(cos(a) * r_j, sin(a) * r_j * 0.5))
		draw_polyline(pts, pj[1], grueso + 1.5)
		draw_polyline(pts, pj[2], maxf(grueso * 0.5, 1.0))
	if k < 0.25:
		draw_circle(Vector2.ZERO, 10.0 * (1.0 - k / 0.25), p[2])
	for i in objetivos.size():   # cuando la onda les pasa por debajo, salpicon
		var d: float = (objetivos[i] as Vector2).length()
		var k_i: float = clampf((rr - d) / 25.0, 0.0, 1.0)
		if k_i > 0.0:
			_salpicon(objetivos[i] + Vector2(0, -6), k_i, _pal(i), i)


# 3: motas que caen del astro por todo el campo; las que caen encima de alguien estallan en el.
func _lluvia() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = _semilla
	for m in 22:
		var p: Array = _pal(m)
		var ang: float = r.randf() * TAU
		var dist: float = sqrt(r.randf()) * R_CAMPO
		var cae: Vector2 = Vector2(cos(ang) * dist, sin(ang) * dist * 0.5)
		var t0: float = r.randf_range(0.0, 0.3)
		var t: float = (_t - t0) / 0.2
		if t < 0.0 or t > 1.6:
			continue
		if t < 1.0:
			var q: Vector2 = (astro + Vector2(r.randf_range(-8, 8), 0)).lerp(cae, t)
			draw_line(q - (cae - astro).normalized() * 6.0, q, p[1], 2.0)
			draw_rect(Rect2(q - Vector2.ONE, Vector2(2, 2)), p[2])
		else:
			var k: float = (t - 1.0) / 0.6
			draw_circle(cae, 3.0 * (1.0 - k), p[1])
	for i in objetivos.size():
		var k_i: float = clampf((_t - 0.2) / 0.4, 0.0, 1.0)
		if k_i > 0.0 and k_i < 1.0:
			_salpicon(objetivos[i] + Vector2(0, -6), k_i, _pal(i), i)


func _salpicon(o: Vector2, k: float, p: Array, sal: int) -> void:
	if k >= 1.0:
		return
	draw_circle(o, 7.0 * (1.0 - k), p[1])
	draw_circle(o, 4.0 * (1.0 - k), p[2])
	for j in 6:
		var d: Vector2 = Vector2.from_angle(TAU * j / 6.0 + sal)
		draw_line(o + d * (4.0 + 6.0 * k), o + d * (6.0 + 10.0 * k), p[1 + (j % 2)], 2.0 * (1.0 - k) + 0.5)


# Los tonos de los haces (como RAYO de la luna, (200,216,255), y los del sol, (255,222,120)).
const HAZ := {Clase.SOL: Color(1.0, 0.87, 0.47), Clase.LUNA: Color(0.78, 0.8, 1.0)}
const HAZ_MORADO := Color(0.82, 0.86, 1.0)   # (11/12, el jefe: "en el eclipse no se notan casi los de la luna") el azul palido de la luna, no morado oscuro
const R_ASTRO := 18.0


func _color_haz(i: int) -> Color:
	if clase == Clase.ECLIPSE:
		return HAZ[Clase.SOL] if i % 2 == 0 else HAZ_MORADO
	return HAZ[clase]


# 4: un cono por cada uno de dentro (y dos sueltos que no dan a nadie, como los de la luna): sale del borde del astro, se
# alarga hasta el (0,18 s), se queda y se apaga (respira); el alfa baja hacia la punta y hacia los lados, a escalones de
# 1/8 como la mezcla de la luna (pixel).
func _haces() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = _semilla
	var dirs: Array = []
	for o in objetivos:
		dirs.append([(o as Vector2) + Vector2(0, -6), true])
	for k in 2:
		var a: float = PI * 0.5 + r.randf_range(-1.1, 1.1)
		dirs.append([astro + Vector2.from_angle(a) * r.randf_range(50.0, 75.0), false])
	for i in dirs.size():
		var fin: Vector2 = dirs[i][0]
		var t: float = _t - i * 0.04
		if t <= 0.0:
			continue
		var sale: float = clampf(t / 0.18, 0.0, 1.0)
		var vida: float = sin(clampf(t / (DUR - 0.1), 0.0, 1.0) * PI)
		if vida <= 0.02:
			continue
		var d: Vector2 = (fin - astro).normalized()
		var nor: Vector2 = d.orthogonal()
		var largo: float = astro.distance_to(fin) * sale
		var base: Vector2 = astro + d * R_ASTRO * 0.8
		var col: Color = _color_haz(i)
		var ancho: float = 0.22 * largo + 2.0
		# Tres bandas: la de fuera (mas ancha y floja), la de en medio y el nucleo; cada una se apaga hacia la punta.
		for banda in 3:
			var w: float = ancho * [1.0, 0.6, 0.25][banda]
			var a0: float = _escalon(vida * [0.25, 0.4, 0.6][banda])
			var pts := PackedVector2Array([base + nor * 1.5 * (1.0 - banda * 0.3), base + d * largo + nor * w,
				base + d * largo - nor * w, base - nor * 1.5 * (1.0 - banda * 0.3)])
			var cols := PackedColorArray([Color(col, a0), Color(col, a0 * 0.15), Color(col, a0 * 0.15), Color(col, a0)])
			if largo > 2.0:
				draw_polygon(pts, cols)
		if dirs[i][1] and sale >= 1.0:   # el resplandor donde da (respira con el haz)
			for j in 3:
				draw_circle(fin, (10.0 - j * 3.0) * vida, Color(col, _escalon(vida * (0.18 + j * 0.15))))


# El alfa a escalones de 1/8 (como la mezcla de la luna: sigue siendo pixel).
func _escalon(a: float) -> float:
	return roundf(clampf(a, 0.0, 1.0) * 8.0) / 8.0


func _halos() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = _semilla
	var dur: float = DUR_HALOS
	var sube: float = clampf(_t / 0.35, 0.0, 1.0)
	var vida: float = clampf(_t / 0.2, 0.0, 1.0) * clampf((dur - _t) / 0.6, 0.0, 1.0)
	if vida <= 0.0:
		return
	var n: int = 22   # (11/12, el jefe: "mas halos")
	for i in n:
		# Cada franja con SU ritmo: late, se alarga y encoge, y alguna se apaga y renace (como los haces de la luna).
		var fase: float = r.randf() * TAU
		var ritmo: float = r.randf_range(0.7, 1.3)   # (11/12, el jefe: "a veces parece que se vuelven locos") lentos
		var nace: float = sin(_t * ritmo * 0.6 + fase)
		# GIRA: todo el abanico rota despacio; en el eclipse los de la luna al reves que los del sol.
		var giro: float = _t * 0.22 * (-1.0 if clase == Clase.ECLIPSE and i % 2 == 1 else 1.0)
		var a: float = PI * 0.5 + (float(i) / (n - 1) - 0.5) * TAU * 0.92 + r.randf_range(-0.08, 0.08) + giro
		var abajo: float = clampf(sin(a), 0.0, 1.0)
		var estira: float = 0.88 + 0.12 * sin(_t * ritmo + fase)
		var largo: float = (55.0 + 100.0 * abajo + r.randf_range(-14.0, 14.0)) * sube * estira
		var ancho: float = r.randf_range(0.05, 0.14) * (1.4 if i % 3 == 0 else 1.0)
		# (en el eclipse el color va por i % 2: las flojas van por (i / 2) % 2 para que sol y luna tengan de las dos)
		var flojo: bool = ((i / 2) % 2 == 1) if clase == Clase.ECLIPSE else (i % 2 == 1)
		var col: Color = _color_haz(i)
		var tiembla: float = 0.9 + 0.1 * sin(_t * ritmo * 1.5 + fase)
		var renace: float = smoothstep(-0.9, -0.3, nace)   # se apaga y renace poco a poco
		var luna_en_eclipse: float = 1.35 if clase == Clase.ECLIPSE and i % 2 == 1 else 1.0   # los de la luna, mas fuertes
		var a0: float = _escalon(vida * tiembla * renace * (0.32 if flojo else 0.6) * luna_en_eclipse)
		var d := Vector2.from_angle(a)
		var nor: Vector2 = d.orthogonal()
		var base: Vector2 = astro + d * R_ASTRO * 0.9
		var punta: Vector2 = astro + d * (R_ASTRO + largo)
		var w: float = (R_ASTRO + largo) * tan(ancho)
		if largo > 3.0 and a0 > 0.0:
			draw_polygon(PackedVector2Array([base + nor * 2.0, punta + nor * w, punta - nor * w, base - nor * 2.0]),
				PackedColorArray([Color(col, a0), Color(col, 0.0), Color(col, 0.0), Color(col, a0)]))
			if not flojo:   # su raya de luz por el medio
				var med: Vector2 = astro + d * (R_ASTRO + largo * 0.7)
				draw_polygon(PackedVector2Array([base + nor * 0.8, med, base - nor * 0.8]),
					PackedColorArray([Color(Color.WHITE, _escalon(a0 * 0.9)), Color(col, 0.0), Color(Color.WHITE, _escalon(a0 * 0.9))]))
	# El astro se enciende: resplandor blanco grande, a escalones.
	for j in 4:
		draw_circle(astro, R_ASTRO + 4.0 + (3 - j) * 6.0 * vida, Color(_color_haz(0), _escalon(vida * (0.1 + j * 0.07))))
	# Los de dentro, bañados.
	for i in objetivos.size():
		var o: Vector2 = (objetivos[i] as Vector2) + Vector2(0, -6)
		for j in 2:
			draw_circle(o, (11.0 - j * 4.0) * vida, Color(_color_haz(i), _escalon(vida * (0.2 + j * 0.15))))
