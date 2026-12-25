extends RefCounted
# ============================================================
#  flecha_municion.gd -- LA FLECHA (O EL VIROTE) DE LA MUNICION CARGADA (25/12)
#  (el jefe: "las flechas y los virotes se deven ver diferentes segun la municion cargada")
#  La misma forma que la del muñeco (tools/sprites_sdf/personaje_municion.py): T1 punta de hoja pequeña y 2 plumas
#  pardas, T2 punta de rombo larga, 3 plumas y una ligadura, T3 punta ancha con aletas, plumas rojas y ligaduras.
#  El tiro trae 'mun_tier' y los tonos 'mun_punta', 'mun_pluma' y 'mun_liga' (el color de la punta, por subtier).
#  pintar() devuelve false si el tiro no lleva municion (entonces flecha_sdf.gd pinta la de siempre).
# ============================================================

const CONTORNO := Color(0.0, 0.0, 0.0)
const ASTA := Color(0.78, 0.63, 0.40)


static func _tono(e: Dictionary, k: String, i: int) -> Color:
	var t: Array = e.get(k, [])
	if t.is_empty():
		return Color.WHITE
	var c: Array = t[mini(i, t.size() - 1)]
	return Color(float(c[0]), float(c[1]), float(c[2]))


static func _poli(capa: Node2D, pts: Array, col: Color) -> void:
	capa.draw_colored_polygon(PackedVector2Array(pts), col)


static func pintar(capa: Node2D, a: Vector2, b: Vector2, u: Vector2, n: Vector2, l: float, virote: bool, e: Dictionary, al: float) -> bool:
	if not e.has("mun_tier"):
		return false
	var t: int = int(e["mun_tier"])
	var px: float = 1.15
	var punta: Color = Color(_tono(e, "mun_punta", 1), al)
	var luz: Color = Color(_tono(e, "mun_punta", 2), al)
	var pluma: Color = Color(_tono(e, "mun_pluma", 1), al)
	var liga: Color = Color(_tono(e, "mun_liga", 1), al)
	var negro: Color = Color(CONTORNO, al)
	var gordo: float = 1.6 if virote else 1.0   # el virote: corto y gordo
	var pl: Vector2 = a + u * minf(4.0 if virote else 7.0, l * 0.35)
	if String(e.get("cabeza", "punta")) == "roma":   # el perno: cabeza redonda, del color de su metal
		capa.draw_line(a, b, negro, px * 3.2)
		capa.draw_circle(b, px * 3.0, negro)
		capa.draw_line(a, b, Color(ASTA, al), px * 1.2)
		capa.draw_circle(b, px * 2.0, punta)
		_plumas(capa, a, u, n, pl, px, t, pluma, negro, gordo)
		return true
	# la punta: hasta donde llega y cuanto se abre, por tier
	var largo_p: float = [0.0, 4.8, 6.0, 5.0][t] * (1.2 if virote else 1.0)
	var ancho: float = [0.0, 1.6, 1.5, 2.3][t] * gordo
	var cp: Vector2 = b - u * minf(largo_p, l * 0.4)
	# contorno del asta y de la punta
	capa.draw_line(a, cp, negro, px * (3.0 + (gordo - 1.0) * 1.5))
	var pts: Array = _punta(b, cp, u, n, px, ancho, t)
	_poli(capa, _crece(pts, (b + cp) * 0.5, px), negro)
	_plumas(capa, a, u, n, pl, px, t, pluma, negro, gordo)
	# el asta y la punta
	capa.draw_line(a, cp, Color(ASTA, al), px * gordo)
	_poli(capa, pts, punta)
	capa.draw_line(b - u * px * 0.5, cp + u * px * 0.5, luz, px * 0.6)   # el filo con luz
	# las ligaduras
	if t >= 2:
		capa.draw_line(pl + u * px + n * px * 1.2 * gordo, pl + u * px - n * px * 1.2 * gordo, liga, px)
	if t == 3:
		capa.draw_line(cp - u * px * 1.2 + n * px * 1.2 * gordo, cp - u * px * 1.2 - n * px * 1.2 * gordo, liga, px)
	return true


static func _punta(b: Vector2, cp: Vector2, u: Vector2, n: Vector2, px: float, ancho: float, t: int) -> Array:
	if t == 2:   # rombo: lo mas ancho a un tercio de la punta
		var m: Vector2 = cp + (b - cp) * 0.4
		return [b, m + n * px * ancho, cp, m - n * px * ancho]
	if t == 3:   # ancha, con las dos aletas hacia atras
		return [b, cp + n * px * ancho, cp + n * px * ancho * 0.4 + u * px * 1.2, cp - n * px * ancho * 0.4 + u * px * 1.2, cp - n * px * ancho]
	return [b, cp + n * px * ancho, cp - n * px * ancho]


static func _crece(pts: Array, c: Vector2, px: float) -> Array:
	return pts.map(func(q): return q + (q - c).normalized() * px)


static func _plumas(capa: Node2D, a: Vector2, u: Vector2, n: Vector2, pl: Vector2, px: float, t: int, pluma: Color, negro: Color, gordo: float) -> void:
	var w: float = (1.5 if t == 1 else 1.8) * gordo
	_poli(capa, [a - u * px, a + n * px * (w + 1.1), pl + n * px * 1.6, pl - n * px * 1.6, a - n * px * (w + 1.1)], negro)
	_poli(capa, [a, a + n * px * w, pl + n * px * 0.6, pl - n * px * 0.6, a - n * px * w], pluma)
	if t >= 2:   # la tercera pluma, de canto: una raya mas oscura por el medio
		capa.draw_line(a, pl, pluma.darkened(0.35), px * 0.8)
