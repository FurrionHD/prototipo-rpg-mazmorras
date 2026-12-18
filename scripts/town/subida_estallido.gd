# ============================================================
#  subida_estallido.gd -- LO QUE LE DA FUERZA AL ESTALLIDO de la subida de nivel (18/12).
#  El jefe: "hay que darle algo mas de intensidad en ese punto". Encima de lo que ya pinta subida_mundo.gd (fogonazo,
#  pilar, onda, pedazos, chispas): RAYOS de luz que salen de el girando, TRES ondas seguidas por el suelo y una
#  COLUMNA de luz en cada runa. Todo en celdas de P y a escalones. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const RAYOS := 12
const DURA_RAYOS := 0.9
const C := [Color(1.0, 0.98, 0.88), Color(1.0, 0.84, 0.42), Color(0.92, 0.62, 0.24)]
const C_RUNA := Color(0.86, 0.66, 1.0)


static func _esc(x: float, n: float) -> float:
	return ceilf(clampf(x, 0.0, 1.0) * n) / n


# d = segundos desde el estallido. 'pecho' y 'pies' locales; 'runas' = sus sitios (locales); 'q' encaja en la rejilla.
static func dibujar(ci: CanvasItem, d: float, pecho: Vector2, pies: Vector2, runas: Array, p: float, q: Callable) -> void:
	if d < 0.0:
		return
	_rayos(ci, d, pecho, p, q)
	_ondas(ci, d, pies, p, q)
	_columnas(ci, d, runas, p)


# Rayos largos que salen del pecho y giran despacio; se acortan y apagan a escalones.
static func _rayos(ci: CanvasItem, d: float, c: Vector2, p: float, q: Callable) -> void:
	if d >= DURA_RAYOS:
		return
	var u: float = d / DURA_RAYOS
	var largo: float = lerpf(30.0, 150.0, _esc(u * 2.0, 5.0)) * (1.0 - _esc((u - 0.5) * 2.0, 4.0) * 0.6)
	var giro: float = d * 0.9
	for i in RAYOS:
		var a: float = TAU * float(i) / float(RAYOS) + giro
		var dir := Vector2(cos(a), sin(a) * 0.75)
		var este: float = largo * (0.65 if i % 2 == 1 else 1.0)
		var paso: float = p
		var r: float = 6.0
		while r < este:
			var k: float = r / este
			var col: Color = C[0] if k < 0.35 else (C[1] if k < 0.7 else C[2])
			col.a = (0.85 - 0.6 * k) * (1.0 - _esc(u, 4.0) * 0.9)
			ci.draw_rect(Rect2(q.call(c + dir * r), Vector2(p, p)), col)
			# los largos, de dos de ancho cerca de el
			if i % 2 == 0 and k < 0.4:
				ci.draw_rect(Rect2(q.call(c + dir * r + Vector2(-dir.y, dir.x) * p), Vector2(p, p)), col)
			r += paso


# Tres ondas por el suelo, una detras de otra.
static func _ondas(ci: CanvasItem, d: float, pies: Vector2, p: float, q: Callable) -> void:
	for k in 3:
		var dk: float = d - 0.12 * float(k)
		if dk < 0.0 or dk >= 0.7:
			continue
		var u: float = dk / 0.7
		var r: float = 14.0 + u * (200.0 - 40.0 * float(k))
		var col: Color = C[k]
		col.a = 0.8 * (1.0 - _esc(u, 4.0))
		var n: int = int(maxf(32.0, r * 1.3))
		var hechos: Dictionary = {}
		for j in n:
			var a: float = TAU * float(j) / float(n)
			var pt: Vector2 = q.call(pies + Vector2(cos(a) * r, sin(a) * r * 0.5))
			if hechos.has(pt):
				continue
			hechos[pt] = true
			ci.draw_rect(Rect2(pt, Vector2(p, p)), col)


# Una columna de luz en cada runa, fina y alta, que se apaga.
static func _columnas(ci: CanvasItem, d: float, runas: Array, p: float) -> void:
	if d >= 0.6:
		return
	var u: float = d / 0.6
	var alto: float = lerpf(40.0, 90.0, _esc(u * 3.0, 3.0))
	for r in runas:
		var x: float = floorf((r as Vector2).x / p) * p
		var y: float = floorf((r as Vector2).y / p) * p
		ci.draw_rect(Rect2(x - p, y - alto, p * 3.0, alto), Color(C_RUNA, 0.45 * (1.0 - _esc(u, 4.0))))
		ci.draw_rect(Rect2(x, y - alto, p, alto), Color(C[0], 0.8 * (1.0 - _esc(u, 4.0))))
