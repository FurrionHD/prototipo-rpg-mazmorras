# ============================================================
#  capa_vacio.gd -- LO RICO DE LA CAPA DEL VACIO (26/12, el jefe: "mas guapos visualmente")
#  Sobre la tela negra que ya pinta heraldo.gd: una NEBULOSA violeta y magenta que se mueve por dentro (recortada a la
#  tela), las estrellas que TITILAN con destello en cruz, y el CANTO de los jirones brillando con un pulso que corre.
#  Las olas y el ancho los pone heraldo.gd (_pano). Sin class_name: por preload.
# ============================================================
extends RefCounted

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const MAGENTA := Color(0.86, 0.3, 0.95)


# nubes de la nebulosa: circulos suaves que se pasean, recortados a la tela
static func nebulosa(ci: Node2D, pts: PackedVector2Array, medio: Vector2, t: float, fuerza: float) -> void:
	var caja := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		caja = caja.expand(q)
	for i in 5:
		var f: float = float(i) / 5.0
		var c: Vector2 = medio + Vector2(sin(t * 0.45 + i * 2.1) * caja.size.x * 0.32, (f - 0.35) * caja.size.y * 0.8 + cos(t * 0.6 + i) * 3.0)
		var r: float = caja.size.x * (0.22 + 0.08 * sin(t * 0.8 + i * 1.7))
		var col: Color = Ab.VIOLETA.lerp(MAGENTA, 0.5 + 0.5 * sin(t * 0.7 + i))
		for k in [[1.0, 0.10], [0.6, 0.15]]:
			var circ := PackedVector2Array()
			for a in 14:
				circ.append(c + Vector2.from_angle(TAU * a / 14.0) * Vector2(r * k[0], r * k[0] * 0.7))
			for trozo in Geometry2D.intersect_polygons(circ, pts):
				Poligono.relleno(ci, trozo, Color(col, k[1] * fuerza))


# las estrellas grandes que destellan en cruz (las pequenas las pone heraldo._estrellas)
static func destellos(ci: Node2D, pts: PackedVector2Array, medio: Vector2, t: float, fuerza: float) -> void:
	var caja := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		caja = caja.expand(q)
	for i in 4:
		var vida: float = fposmod(t * 0.5 + i * 0.27, 1.0)
		var brillo: float = sin(vida * PI)
		var p: Vector2 = medio + Vector2(sin(i * 3.7 + floor(t * 0.5 + i * 0.27) * 1.3) * caja.size.x * 0.3, (float(i) / 4.0 - 0.2) * caja.size.y * 0.6)
		if not Geometry2D.is_point_in_polygon(p, pts):
			continue
		var l: float = 1.0 + 2.5 * brillo
		var col := Color(Ab.BLANCO, brillo * fuerza)
		ci.draw_line(p - Vector2(l, 0), p + Vector2(l, 0), col, 1.0)
		ci.draw_line(p - Vector2(0, l), p + Vector2(0, l), col, 1.0)
		ci.draw_rect(Rect2(p - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(Ab.LILA.lerp(Ab.BLANCO, brillo), fuerza))


# el canto de los jirones: entero, brillando, con un pulso que corre de un lado a otro
static func canto(ci: Node2D, pts: PackedVector2Array, desde: int, hasta: int, t: float, fuerza: float, des: float) -> void:
	for i in range(desde, hasta):
		var f: float = float(i - desde) / maxf(1.0, float(hasta - desde))
		var pulso: float = pow(maxf(0.0, sin(f * 6.0 - t * 3.5)), 4.0)
		var col: Color = Ab.VIOLETA.lerp(MAGENTA, 0.4 * sin(t * 2.0 + i)).lerp(Ab.AZUL_VIVO.lerp(Ab.BLANCO, 0.5), pulso)
		ci.draw_line(pts[i], pts[i + 1], Color(Ab.VIOLETA, 0.35 * fuerza), 3.0)
		ci.draw_line(pts[i], pts[i + 1], Color(col, (0.75 + 0.25 * des) * fuerza), 1.0)
