# ============================================================
#  runas_altar.gd -- EL CIRCULO DE RUNAS TALLADO DELANTE DEL ALTAR (18/12).
#  El jefe: "unas runas en el suelo alrededor del altar... menos runas, unas 5, y un circulo en el que este dentro el
#  personaje sobra"; "siempre, apagado" (tallado en la piedra; solo se enciende morado al subir de nivel).
#  Va SIEMPRE en el pueblo (lo pone altar.gd). Apagado es un surco hundido: el fondo oscuro y el canto de abajo con luz.
#  Lo enciende la subida de nivel (subida_mundo.gd) con 'luz' (una por runa, 0..1), 'anillo' (0..1) y 'blanco' (0..1).
#  Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const P := 2.0                       # el pixel del mundo (el de las losas del pueblo)
const DELANTE := Vector2(0, 66)      # del centro de la casilla del altar al centro del circulo (no pisa la columna)
const R := Vector2(26, 13)           # el circulo: cabe un personaje de pie dentro, poco mas
const N := 5
# Las 5 runas (5x5): una por cada basica que se graba al subir.
const GLIFOS := ["01110/10001/10101/10001/01110", "00100/01110/10101/00100/00100", "10001/01010/00100/01010/10001",
	"11111/00100/01110/00100/11111", "10101/01110/11011/01110/10101"]
const C_SURCO := Color(0.13, 0.12, 0.16, 0.85)
const C_CANTO := Color(0.62, 0.62, 0.70, 0.35)
const C_MORADO := [Color(0.97, 0.90, 1.0), Color(0.78, 0.50, 1.0), Color(0.50, 0.26, 0.86)]

var luz: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var anillo: float = 0.0
var blanco: float = 0.0
var latido: float = 0.0              # 0..1: el pulso de los latidos (halo)


static func centro() -> Vector2:
	return PuebloPlano.centro_px(PuebloPlano.ALTAR) + DELANTE


static func poner(padre: Node) -> Node2D:
	var n: Node2D = load("res://scripts/town/runas_altar.gd").new()
	n.add_to_group("runas_altar")
	n.z_index = 1
	padre.add_child(n)
	n.global_position = centro()
	return n


static func de(arbol: SceneTree) -> Node2D:
	return arbol.get_first_node_in_group("runas_altar") as Node2D


# Donde va la runa i (la primera abajo, delante del que mira; luego en el sentido del reloj).
static func sitio(i: int) -> Vector2:
	var a: float = PI * 0.5 + TAU * float(i) / float(N)
	return Vector2(cos(a) * R.x, sin(a) * R.y)


func encendida() -> bool:
	return anillo > 0.0 or blanco > 0.0 or luz.any(func(v): return float(v) > 0.0)


func _process(_delta: float) -> void:
	if encendida():
		queue_redraw()


func refrescar() -> void:
	queue_redraw()


func _q(v: Vector2) -> Vector2:
	return (v / P).floor() * P


func _draw() -> void:
	# EL ANILLO: el surco y, si se enciende, morado por escalones (de dentro afuera).
	var paso: int = 72
	var col_a: Color = _morado(anillo)
	var hechos: Dictionary = {}
	for k in paso:
		var a: float = TAU * float(k) / float(paso)
		var p: Vector2 = _q(Vector2(cos(a) * R.x, sin(a) * R.y))
		if hechos.has(p) or _tapa_runa(p):
			continue
		hechos[p] = true
		draw_rect(Rect2(p, Vector2(P, P)), C_SURCO)
		if sin(a) >= 0.0:
			draw_rect(Rect2(p + Vector2(0, P), Vector2(P, P * 0.5)), C_CANTO)
		if anillo > 0.0:
			draw_rect(Rect2(p, Vector2(P, P)), col_a)
	# LAS RUNAS.
	for i in N:
		var c: Vector2 = sitio(i)
		var v: float = float(luz[i])
		_glifo(i, c, v)
	# El halo de las encendidas, que late.
	if latido > 0.0:
		for i in N:
			if float(luz[i]) >= 1.0:
				var c: Vector2 = _q(sitio(i))
				var r: float = P * (3.0 + latido * 2.0)
				draw_rect(Rect2(c - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), Color(C_MORADO[1], 0.22 * latido))


func _tapa_runa(p: Vector2) -> bool:
	for i in N:
		var c: Vector2 = sitio(i)
		if absf(p.x - c.x) <= P * 3.5 and absf(p.y - c.y) <= P * 3.5:
			return true
	return false


func _glifo(i: int, c: Vector2, v: float) -> void:
	var filas: PackedStringArray = String(GLIFOS[i]).split("/")
	var o: Vector2 = _q(c - Vector2(P * 2.5, P * 2.5))
	var col: Color = _morado(v)
	for y in 5:
		for x in 5:
			if filas[y][x] != "1":
				continue
			var p: Vector2 = o + Vector2(x * P, y * P)
			draw_rect(Rect2(p, Vector2(P, P)), C_SURCO)
			# el canto de abajo, con luz, si abajo no hay surco: asi se ve hundido
			if y == 4 or filas[y + 1][x] != "1":
				draw_rect(Rect2(p + Vector2(0, P), Vector2(P, P * 0.5)), C_CANTO)
			if v > 0.0:
				draw_rect(Rect2(p, Vector2(P, P)), col)


# Del apagado al morado (y al blanco del estallido), a escalones.
func _morado(v: float) -> Color:
	if v <= 0.0 and blanco <= 0.0:
		return Color(0, 0, 0, 0)
	var e: float = ceilf(clampf(v, 0.0, 1.0) * 3.0) / 3.0
	var col: Color = C_MORADO[2].lerp(C_MORADO[1], e)
	if e >= 1.0:
		col = C_MORADO[1]
	col.a = e
	if blanco > 0.0:
		col = col.lerp(C_MORADO[0], ceilf(blanco * 3.0) / 3.0)
		col.a = maxf(col.a, blanco)
	return col
