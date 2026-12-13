# ============================================================
# EL CRISTAL SOBRE EL CUERPO (13/12, Shock termico fulminante: CRISTAL; la regla en scripts/core/combatant/cristal.gd). Lo pone
# scripts/ui/tactico/cristal_visual.gd mirando los estados que le llegan a cada pantalla (como el Sello arcano), asi que se ve
# igual en solo y en multi.
# (13/12, el jefe: "me referia a estar DENTRO de un cristal grande, pero con la forma del del escarabajo de cristal") UN
# CRISTAL GRANDE que le envuelve entero, con la forma de los del lomo del Escarabajo de cristal
# (tools/sprites_sdf/escarabajo_cristal_sdf.py): de facetas, con punta, girado para enseñar ARISTA (la cara a la sombra, la
# del medio y la que coge la luz), gris-blanco lavanda y TRANSLUCIDO (se le ve dentro), con su brillo especular blanco y el
# borde oscuro; en la base, unos cristalitos que lo asientan en el suelo. NO quita el turno: es para el siguiente golpe.
#   ROMPER: un golpe lo parte (o se rompe solo al empezar su turno): esquirlas del mismo cristal que saltan y caen.
# En la capa de pixel, por encima de los personajes. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const T_SALE := 0.3
const T_ROMPE := 0.6
# la paleta del cristal del Escarabajo de cristal (escarabajo_cristal_sdf.py, 'cristal'), y su borde
const SOMBRA := Color(0.48, 0.44, 0.56)
const MEDIO := Color(0.70, 0.68, 0.78)
const LUZ := Color(0.86, 0.85, 0.92)
const BRILLO := Color(1.0, 1.0, 1.0)
const BORDE := Color(0.18, 0.15, 0.24)
const ALFA := 0.72   # translucidos, como los suyos

var cuerpo: Rect2   # la caja del dibujo, respecto a sus pies
var _t: float = 0.0
var _rompe_t: float = -1.0
var _grande: Dictionary = {} # el cristal grande: pie (centro de abajo), w (medio ancho), alto
var _gemas: Array = []      # {base, dir, largo, ancho, sale}: los cristalitos de la base
var _esquirlas: Array = []  # al romperse: {p, v, lado, col}


static func poner(padre: Node, caja: Rect2) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/cristal_cuerpo.gd").new()
	e.cuerpo = caja
	e.z_as_relative = false
	e.z_index = Game.Z_ENCIMA_PERSONAJES + 60
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	return e


func _ready() -> void:
	var c: Vector2 = cuerpo.get_center()
	var w: float = maxf(10.0, cuerpo.size.x * 0.62)    # medio ancho: le cabe dentro
	var alto: float = maxf(16.0, cuerpo.size.y * 1.25)  # de los pies a la punta, por encima de la cabeza
	var pie_y: float = cuerpo.end.y + 2.0
	_grande = {"pie": Vector2(c.x, pie_y), "w": w, "alto": alto}
	# los cristalitos de la base, a los lados
	for s in [[-1.0, 0.45, -0.35], [1.0, 0.4, 0.3], [-0.55, 0.3, -0.15], [0.6, 0.28, 0.2]]:
		var base := Vector2(c.x + float(s[0]) * w * 0.95, pie_y)
		_gemas.append({"base": base, "dir": Vector2(float(s[2]), -1.0).normalized(), "largo": alto * float(s[1]) * 0.55,
			"ancho": w * 0.22, "sale": 0.1 + absf(float(s[0])) * 0.05})


func romper() -> void:
	if _rompe_t >= 0.0:
		return
	_rompe_t = 0.0
	for k in 18:   # el grande, en pedazos
		var ang: float = randf_range(0.0, TAU)
		var p0: Vector2 = (_grande["pie"] as Vector2) + Vector2(randf_range(-1.0, 1.0) * float(_grande["w"]), -randf_range(0.1, 0.9) * float(_grande["alto"]))
		_esquirlas.append({"p": p0, "v": Vector2(cos(ang) * randf_range(50.0, 110.0), randf_range(-110.0, -30.0)),
			"lado": randf_range(2.0, 5.0), "col": [LUZ, MEDIO, BRILLO, SOMBRA][k % 4]})
	for g in _gemas:
		for k in 4:
			var ang: float = randf_range(0.0, TAU)
			var p: Vector2 = (g["base"] as Vector2) + (g["dir"] as Vector2) * float(g["largo"]) * randf_range(0.2, 0.8)
			_esquirlas.append({"p": p, "v": Vector2(cos(ang) * randf_range(40.0, 90.0), randf_range(-90.0, -30.0)),
				"lado": randf_range(1.5, 3.5), "col": [LUZ, MEDIO, BRILLO, SOMBRA][k]})


func _process(delta: float) -> void:
	_t += delta
	if _rompe_t >= 0.0:
		_rompe_t += delta
		for s in _esquirlas:
			s["v"] = (s["v"] as Vector2) + Vector2(0, 280.0) * delta   # caen
			s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		if _rompe_t > T_ROMPE:
			queue_free()
			return
	queue_redraw()


# Un cristal de facetas: la punta hacia 'dir'; la arista del medio parte una cara a la sombra y otra a la luz.
func _gema(base: Vector2, dir: Vector2, largo: float, ancho: float, a: float) -> void:
	var lado := Vector2(-dir.y, dir.x)
	var punta: Vector2 = (base + dir * largo).round()
	var hombro: float = largo * 0.62
	var bi: Vector2 = (base - lado * ancho * 0.7).round()
	var bd: Vector2 = (base + lado * ancho * 0.7).round()
	var hi: Vector2 = (base + dir * hombro - lado * ancho).round()
	var hd: Vector2 = (base + dir * hombro + lado * ancho).round()
	var arista: Vector2 = (base + dir * hombro * 0.15 + lado * ancho * 0.15).round()
	var borde := PackedVector2Array([bi, hi, punta, hd, bd])
	# el borde oscuro, un pixel por fuera
	var fuera := PackedVector2Array()
	for p in borde:
		fuera.append(p + ((p - base).normalized()).round())
	draw_colored_polygon(fuera, Color(BORDE, 0.9 * a))
	draw_colored_polygon(PackedVector2Array([bi, hi, punta, arista]), Color(SOMBRA, ALFA * a))
	draw_colored_polygon(PackedVector2Array([arista, punta, hd, bd]), Color(LUZ, ALFA * a))
	draw_line(arista, punta, Color(MEDIO, a), 1.0)
	# el brillo especular: un trazo blanco cerca de la punta, en la cara a la luz
	var br: Vector2 = punta.lerp(hd, 0.35)
	draw_line(br, br.lerp(arista, 0.35), Color(BRILLO, 0.9 * a), 1.0)


func _draw() -> void:
	if _rompe_t >= 0.0:
		var u: float = _rompe_t / T_ROMPE
		for s in _esquirlas:
			var l: float = float(s["lado"])
			var p: Vector2 = (s["p"] as Vector2).round()
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -l), p + Vector2(l * 0.8, l * 0.6), p + Vector2(-l * 0.8, l * 0.6)]),
				Color(s["col"], 1.0 - u))
		return
	_cristal_grande(clampf(_t / T_SALE, 0.0, 1.0))
	for g in _gemas:
		var sale: float = clampf((_t - float(g["sale"])) / T_SALE, 0.0, 1.0)
		if sale <= 0.0:
			continue
		_gema(g["base"], g["dir"], float(g["largo"]) * (0.4 + 0.6 * sale), float(g["ancho"]), sale)


# EL CRISTAL GRANDE, con la forma de los del lomo del Escarabajo de cristal: SIEMPRE alto y con punta. En los bichos
# estrechos, uno; en los anchos, un RAMO de tres como su lomo (el del centro mas alto y dos a los lados, inclinados hacia
# fuera), que entre los tres le cubren entero. Crecen de los pies hacia arriba al salir.
func _cristal_grande(sale: float) -> void:
	if sale <= 0.0 or _grande.is_empty():
		return
	var pie: Vector2 = _grande["pie"]
	var w: float = float(_grande["w"])
	var alto: float = float(_grande["alto"])
	if w * 2.0 > alto * 0.9:   # ancho: el ramo de tres
		var wl: float = w * 0.62
		_prisma(pie + Vector2(-w * 0.55, 0), wl * 0.85, maxf(alto * 0.85, wl * 2.4), -0.28, sale)
		_prisma(pie + Vector2(w * 0.55, 0), wl * 0.85, maxf(alto * 0.8, wl * 2.3), 0.3, sale)
		_prisma(pie, wl, maxf(alto * 1.05, wl * 2.9), 0.05, sale)
	else:
		_prisma(pie, w, maxf(alto, w * 2.6), 0.08, sale)


# Un prisma de facetas con punta: tres caras (a la sombra, la del medio y la que coge la luz) partidas por sus aristas,
# translucido, con el borde oscuro (solo la linea: dentro se le ve) y su brillo especular. 'incl' lo tumba hacia un lado.
func _prisma(pie: Vector2, w: float, alto_lleno: float, incl: float, sale: float) -> void:
	var alto: float = alto_lleno * (0.35 + 0.65 * sale)
	var late: float = 0.92 + 0.08 * sin(_t * 2.4)
	var arriba := Vector2(incl, -1.0).normalized()
	var lado := Vector2(-arriba.y, arriba.x)
	var hombro: float = alto * 0.62
	var bi := (pie - lado * w * 0.85).round()
	var bd := (pie + lado * w * 0.85).round()
	var hi := (pie - lado * w + arriba * hombro).round()
	var hd := (pie + lado * w + arriba * hombro).round()
	var punta := (pie + lado * w * 0.12 + arriba * alto).round()
	var a1 := (pie - lado * w * 0.3).round()   # las dos aristas que bajan de la punta
	var a2 := (pie + lado * w * 0.35).round()
	var m1 := (pie - lado * w * 0.32 + arriba * hombro).round()
	var m2 := (pie + lado * w * 0.4 + arriba * hombro * 1.02).round()
	draw_colored_polygon(PackedVector2Array([bi, hi, m1, punta, a1]), Color(SOMBRA, 0.42 * sale * late))   # a la sombra
	draw_colored_polygon(PackedVector2Array([a1, punta, a2]), Color(MEDIO, 0.3 * sale * late))             # la del medio
	draw_colored_polygon(PackedVector2Array([a2, punta, m2, hd, bd]), Color(LUZ, 0.36 * sale * late))      # la que coge la luz
	for ar in [[m1, punta], [a1, punta], [a2, punta], [m2, punta]]:   # las aristas
		draw_line(ar[0], ar[1], Color(LUZ, 0.7 * sale), 1.0)
	draw_polyline(PackedVector2Array([bi, hi, punta, hd, bd]), Color(BORDE, 0.95 * sale), 1.0)   # el borde oscuro
	var e1: Vector2 = punta.lerp(hd, 0.25)   # el brillo especular
	draw_line(e1, e1.lerp(a2, 0.3), Color(BRILLO, 0.9 * sale), 1.0)
	var f: float = fmod(_t + incl * 3.0, 1.4) / 1.4   # un destello que sube por la arista cada poco
	if f < 0.5:
		var p: Vector2 = a2.lerp(punta, f * 2.0).round()
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, sale))
