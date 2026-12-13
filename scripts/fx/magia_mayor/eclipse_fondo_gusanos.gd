# ============================================================
#  eclipse_fondo_gusanos.gd -- GUSANOS AL FONDO DEL VACIO (13/12, el jefe: "que de fondo en las grietas se puedan cruzar
#  gusanos por el vacio, de forma aleatoria, moviendose"). Siluetas oscuras que nadan por dentro de la abertura de una
#  brecha (la del cielo o la del suelo): entran por un lado, ondulan y salen por otro; luego, al rato, otro. Solo se pinta lo
#  que cae DENTRO de la abertura (punto a punto), asi que parecen estar al otro lado.
#  Lo usan eclipse_brecha.gd y eclipse_suelo_roto.gd. Colores del hechizo, apagados (estan lejos).
# ============================================================
extends RefCounted

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const N_TRAMOS := 10

var _g := RandomNumberGenerator.new()
var _gusanos: Array = []


# cuantos a la vez como mucho; 'semilla' para que cada brecha tenga los suyos
func _init(semilla: int, cuantos: int) -> void:
	_g.seed = semilla * 41 + 9
	for i in cuantos:
		_gusanos.append({"t0": _g.randf_range(0.0, 1.2), "vivo": false})


# 'abertura' = el poligono del vacio (en las coordenadas de 'ci'); 'caja' su rectangulo; 't' el reloj
func pintar(ci: CanvasItem, abertura: PackedVector2Array, caja: Rect2, t: float) -> void:
	if abertura.size() < 3 or caja.size.x < 6.0 or caja.size.y < 6.0:
		return
	var tam: float = minf(caja.size.x, caja.size.y)
	for w in _gusanos:
		if not w["vivo"]:
			if t < float(w["t0"]):
				continue
			_nacer(w, caja, t)
		var k: float = (t - float(w["t0"])) / float(w["dura"])
		if k >= 1.0:   # ya salio: otro dentro de un rato
			w["vivo"] = false
			w["t0"] = t + _g.randf_range(0.2, 1.4)
			continue
		var cab: Vector2 = (w["a"] as Vector2).lerp(w["b"], k)
		var d: Vector2 = ((w["b"] as Vector2) - (w["a"] as Vector2)).normalized()
		var nn := Vector2(-d.y, d.x)
		var largo: float = float(w["largo"]) * tam
		var grueso: float = maxf(float(w["grueso"]) * tam, 1.5)
		var prev: Vector2 = Vector2.INF
		for i in N_TRAMOS + 1:
			var f: float = float(i) / float(N_TRAMOS)
			var p: Vector2 = cab - d * largo * f + nn * sin(t * float(w["onda"]) - f * 5.0) * grueso * 1.4
			if Geometry2D.is_point_in_polygon(p, abertura):
				if prev != Vector2.INF:
					var gg: float = grueso * (1.0 - f * 0.7)
					ci.draw_line(prev, p, Ab.SOMBRA, gg + 1.0)
					ci.draw_line(prev, p, Ab.NOCHE if i > 2 else Ab.CARNE, maxf(gg - 1.0, 1.0))
				if i == 0 and sin(t * 3.0 + float(w["onda"])) > -0.5:   # un ojito que brilla
					ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Ab.AZUL_VIVO)
				prev = p
			else:
				prev = Vector2.INF


# entra por un borde de la caja y sale por el de enfrente, algo torcido
func _nacer(w: Dictionary, caja: Rect2, t: float) -> void:
	var c: Vector2 = caja.get_center()
	var ang: float = _g.randf_range(0.0, TAU)
	var dir := Vector2(cos(ang), sin(ang))
	var radio: float = caja.size.length() * 0.6
	var lado: Vector2 = Vector2(-dir.y, dir.x) * _g.randf_range(-0.3, 0.3) * caja.size.length()
	w["a"] = c - dir * radio + lado
	w["b"] = c + dir * radio + lado * 0.5
	w["dura"] = _g.randf_range(1.6, 2.8)
	w["largo"] = _g.randf_range(0.35, 0.6)
	w["grueso"] = _g.randf_range(0.035, 0.06)
	w["onda"] = _g.randf_range(5.0, 9.0)
	w["t0"] = t
	w["vivo"] = true
