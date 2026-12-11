# ============================================================
# LOS CAMPOS DE LAS MAGIAS RARAS (10/12, A ENSEÑAR: lamina y bucle, tools/lamina_suelos_magia.gd con CAMPOS=1). Los pinta
# magia_suelo_zona.gd cuando es un campo. Un campo se distingue de un suelo de un turno en dos cosas:
#   EL BORDE: un aro que se ve (y gira despacio), para saber si se esta dentro (el de fuerza solo vale dentro).
#   LAS CARGAS (tormenta, quebranto): marcas en el borde que se encienden con cada golpe (cuanto falta para el rayo o las puas).
# Y por dentro lo suyo: brasas, charcos y tormenta, los suelos aprobados (magia_suelo_dibujos / el aire cargado);
#   FUERZA: aro ambar y motas que suben del suelo, como energia.
#   QUEBRANTO: el suelo violeta oscuro agrietado; al llenarse, las PUAS salen del suelo y vuelven a meterse.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const BORDE := {0: Color(1.0, 0.55, 0.18), 1: Color(0.4, 0.66, 0.9), 2: Color(0.6, 0.85, 1.0), 3: Color(1.0, 0.74, 0.3),
	4: Color(0.62, 0.36, 0.86), 5: Color(1.0, 0.93, 0.62), 6: Color(0.36, 0.26, 0.58)}
const AMBAR := Color(1.0, 0.78, 0.34)
const AMBAR_CLARO := Color(1.0, 0.95, 0.75)
const QUEBRADO := Color(0.13, 0.07, 0.18)
const GRIETA := Color(0.56, 0.3, 0.82)
const GRIETA_CLARA := Color(0.82, 0.62, 1.0)
const PUA := [Color(0.3, 0.22, 0.36), Color(0.6, 0.5, 0.68), Color(0.9, 0.84, 0.95)]
const T_PUAS := 0.7


# El aro del borde: cuadraditos que giran despacio (y algo mas vivos con la carga llena).
static func borde(z, capa: CanvasItem, a: float, tipo: int) -> void:
	if z._es_linea():
		return
	var col: Color = BORDE.get(tipo, Color.WHITE)
	var r: float = float(z._f.radio)
	var n: int = maxi(int(TAU * r / 7.0), 16)
	for k in n:
		var ang: float = TAU * float(k) / float(n) + z._t * 0.35
		var luz: float = 0.55 + 0.25 * sin(z._t * 2.0 + float(k) * 0.5)
		z._cuadro(capa, z._f.centro + Vector2(cos(ang), sin(ang)) * r, 2.0, Color(col, a * luz))


# Las marcas de carga, arriba del aro: encendidas las que lleva, apagadas las que faltan.
static func cargas(z, capa: CanvasItem, a: float, tipo: int) -> void:
	if z.cargas_max <= 0 or z._es_linea():
		return
	var col: Color = BORDE.get(tipo, Color.WHITE)
	var r: float = float(z._f.radio)
	for k in z.cargas_max:
		var ang: float = -PI * 0.5 + (float(k) - float(z.cargas_max - 1) * 0.5) * 0.2
		var p: Vector2 = z._f.centro + Vector2(cos(ang), sin(ang)) * (r + 9.0)
		var lleno: bool = k < z.cargas
		z._cuadro(capa, p, 7.0, Color(0.06, 0.05, 0.08, a))
		z._cuadro(capa, p, 5.0, Color(col if lleno else Color(0.3, 0.3, 0.34), a))
		if lleno:
			z._cuadro(capa, p + Vector2(-1, -1), 2.0, Color(1, 1, 1, a))
			BarridoAire.brillo(capa, p, 8.0, Color(col, 0.4 * a))


# FUERZA: el aro ambar doble que late y las motas que suben del suelo.
static func fuerza(z, capa: CanvasItem, a: float) -> void:
	var r: float = float(z._f.radio)
	var late: float = 0.8 + 0.2 * sin(z._t * 3.0)
	if capa == z._suelo:
		MagiaAire._TFormasAire._anillo.call(capa, z._f.centro, r * 0.96, 6.0, Color(AMBAR, 0.35 * a * late))
		MagiaAire._TFormasAire._anillo.call(capa, z._f.centro, r * 0.55, 3.0, Color(AMBAR, 0.18 * a * late))
		return
	for m in z._manchas:
		var ciclo: float = fmod(z._t * 0.6 + float(m["fase"]) / TAU, 1.0)
		var p: Vector2 = (m["p"] as Vector2) + Vector2(0, -22.0 * ciclo)
		z._cuadro(capa, p, 2.0 + 1.0 * (1.0 - ciclo), Color(AMBAR_CLARO if ciclo < 0.3 else AMBAR, a * (1.0 - ciclo)))


# QUEBRANTO: el suelo oscuro y las grietas violetas que laten; y, si toca, las puas.
static func quebranto(z, capa: CanvasItem, a: float) -> void:
	var v: Dictionary = z._v
	if not v.has("grietas"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 313
		v["grietas"] = []
		for i in 7:
			var ang: float = TAU * float(i) / 7.0 + rng.randf_range(-0.3, 0.3)
			var p: Vector2 = z._f.centro
			var tramo: Array = [p]
			for k in 5:
				ang += rng.randf_range(-0.5, 0.5)
				p += Vector2(cos(ang), sin(ang) * 0.6) * float(z._f.radio) * 0.17
				tramo.append(p)
			v["grietas"].append(tramo)
		v["puas"] = []
		for i in 14:
			v["puas"].append(z._punto_dentro(0.8))
	var late: float = 0.6 + 0.4 * sin(z._t * 2.4)
	if capa == z._suelo:
		for m in z._manchas:
			capa.draw_circle(m["p"], 10.0 * float(m["tam"]), Color(QUEBRADO, 0.45 * a))
		for g in v["grietas"]:
			for k in (g as Array).size() - 1:
				capa.draw_line(g[k], g[k + 1], Color(QUEBRADO, a), 4.0)
				capa.draw_line(g[k], g[k + 1], Color(GRIETA, a * late), 2.0)
				capa.draw_line(g[k], g[k + 1], Color(GRIETA_CLARA, a * late * 0.6), 1.0)
		_puas(z, capa, a)
	else:
		BarridoAire.brillo(capa, z._f.centro, 10.0, Color(GRIETA, 0.25 * a * late))


static func _puas(z, capa: CanvasItem, a: float) -> void:
	if z.puas_t < 0.0 or z.puas_t > T_PUAS:
		return
	var u: float = z.puas_t / T_PUAS
	var sale: float = sin(u * PI)   # suben y vuelven a meterse
	var v: Dictionary = z._v
	var orden: Array = (v["puas"] as Array).duplicate()
	orden.sort_custom(func(x, y): return (x as Vector2).y < (y as Vector2).y)
	for p in orden:
		var alto: float = 14.0 * sale
		var ancho: float = 4.0
		for k in 3:
			var esc: float = [1.0, 0.7, 0.35][k]
			capa.draw_colored_polygon(PackedVector2Array([(p as Vector2) + Vector2(-ancho * esc, 0), (p as Vector2) + Vector2(ancho * esc, 0),
				(p as Vector2) + Vector2(0, -alto * (1.0 if k == 0 else 0.9))]), Color(PUA[k], a))
