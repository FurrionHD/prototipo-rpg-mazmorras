# ============================================================
#  brillos_manto.gd -- LOS BRILLOS DE MAS DE LOS MANTOS (26/12, el jefe: "mas guapos visualmente")
#  Corona del Vacio: un brillo que recorre cada cristal y destellos entre ellos. Halo: anillo fino de luz y rayos cortos
#  cuando late. Cuernos de sombra: grietas de energia que laten. Alas de sombra: el canto de los festones en magenta.
#  Lo llaman heraldo.gd, escudo_luz.gd y escudo_sombra.gd. Sin class_name: por preload.
# ============================================================
extends RefCounted

const MAGENTA := Color(0.86, 0.3, 0.95)
const BLANCO := Color(1.0, 1.0, 1.0)


# el brillo que sube por un cristal de la corona (cada uno a su tiempo: parece que gira)
static func cristal(ci: Node2D, p: Vector2, d: Vector2, alto: float, ancho: float, t: float, i: int, fuerza: float) -> void:
	var f: float = fposmod(t * 0.8 + float(i) / 6.0, 1.0)
	var luz: float = sin(f * PI)
	var l := d.orthogonal()
	var q: Vector2 = p - d * alto * 0.4 + d * alto * 1.3 * f
	ci.draw_line(q - l * ancho * 0.7, q + l * ancho * 0.7 + d, Color(BLANCO, 0.85 * luz * fuerza), 1.0)
	if f > 0.85:   # al llegar arriba, chispa en la punta
		var a: Vector2 = p + d * alto
		var k: float = (f - 0.85) / 0.15
		var r: float = 1.0 + 2.5 * sin(k * PI)
		ci.draw_line(a - Vector2(r, 0), a + Vector2(r, 0), Color(BLANCO, fuerza), 1.0)
		ci.draw_line(a - Vector2(0, r), a + Vector2(0, r), Color(BLANCO, fuerza), 1.0)


# destellos que saltan entre dos cristales vecinos
static func entre(ci: Node2D, a: Vector2, b: Vector2, t: float, i: int, fuerza: float, col: Color) -> void:
	var f: float = fposmod(t * 1.3 + i * 0.41, 1.0)
	if f > 0.5:
		return
	var q: Vector2 = a.lerp(b, f * 2.0) + Vector2(0, -2.0 - sin(f * 2.0 * PI) * 2.0)
	ci.draw_rect(Rect2(q.round() - Vector2(0.5, 0.5), Vector2(1, 1)), Color(col.lerp(BLANCO, 0.5), (1.0 - f * 2.0) * fuerza))


# el halo: un anillo fino y brillante por dentro y, cuando late, rayos cortos hacia fuera
static func halo(capa: Node2D, c: Vector2, r: float, giro: float, t: float, vida: float, luz: Color) -> void:
	var n: int = 24
	for i in n:
		var a0: float = TAU * float(i) / n
		var a1: float = TAU * float(i + 1) / n
		var p0: Vector2 = c + Vector2(cos(a0), sin(a0) * 0.35).rotated(giro) * r
		var p1: Vector2 = c + Vector2(cos(a1), sin(a1) * 0.35).rotated(giro) * r
		var corre: float = pow(maxf(0.0, cos(a0 - t * 2.0)), 6.0)
		capa.draw_line(p0, p1, Color(luz.lerp(BLANCO, corre), (0.7 + 0.3 * corre) * vida), 1.0)
	var late: float = fposmod(t * 0.8, 1.0)
	if late < 0.35:
		var k: float = late / 0.35
		for i in 8:
			var a: float = TAU * float(i) / 8.0 + 0.2
			var dv := Vector2(cos(a), sin(a) * 0.35).rotated(giro)
			capa.draw_line(c + dv * r * (1.1 + 0.3 * k), c + dv * r * (1.3 + 0.6 * k), Color(luz, (1.0 - k) * 0.9 * vida), 1.0)


# grietas de energia en un cuerno: tramos en zigzag que laten de la raiz a la punta
static func grietas(capa: Node2D, pts: Array, t: float, vida: float, col: Color) -> void:
	var n: int = pts.size() - 1
	for j in range(2, n - 1, 2):
		var k: float = float(j) / n
		var pulso: float = pow(maxf(0.0, sin(k * 5.0 - t * 4.0)), 3.0)
		if pulso < 0.08:
			continue
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[j + 1]
		var l: Vector2 = (b - a).orthogonal().normalized() * 1.2 * (1.0 if j % 4 == 0 else -1.0)
		capa.draw_line(a, (a + b) * 0.5 + l, Color(col.lerp(BLANCO, pulso * 0.4), pulso * vida), 1.0)
		capa.draw_line((a + b) * 0.5 + l, b, Color(col.lerp(BLANCO, pulso * 0.4), pulso * vida), 1.0)


# el canto de los festones del ala de sombra, en magenta y con un pulso que corre
static func festones(capa: Node2D, pts: PackedVector2Array, t: float, vida: float) -> void:
	for i in range(2, pts.size() - 3):
		var pulso: float = pow(maxf(0.0, sin(float(i) * 0.9 - t * 3.0)), 3.0)
		capa.draw_line(pts[i], pts[i + 1], Color(MAGENTA, (0.25 + 0.15 * pulso) * vida), 3.0)
		capa.draw_line(pts[i], pts[i + 1], Color(MAGENTA.lerp(BLANCO, pulso * 0.5), (0.6 + 0.4 * pulso) * vida), 1.0)
