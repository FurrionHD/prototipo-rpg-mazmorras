# ============================================================
#  anim_carpinteria.gd  --  LA CARPINTERIA (ver anim_crear.gd y anim_rareza.gd): la pieza en madera cruda sobre el banco, dos pasadas de
#  cepillo que levantan virutas y un golpe de mazo, y
#  un mazazo mas por cada rareza. Cada pasada y cada
#  mazazo llevan su propio sonido, lanzado en su momento.
# ============================================================
extends "res://scripts/ui/taller/anim_rareza.gd"

const SHADER_CRUDA: Shader = preload("res://shaders/pieza_cruda.gdshader")
const BANCO: Texture2D = preload("res://assets/sprites/taller/banco.png")
const CEPILLO: Texture2D = preload("res://assets/sprites/taller/cepillo.png")
const MAZO: Texture2D = preload("res://assets/sprites/taller/mazo.png")

const PASADAS := [[0.40, 0.72], [0.98, 1.30]]
const T_MAZO := 1.64
const PIVOTE := Vector2(62, 12)
const CARA := Vector2(10, 25)
const VIRUTA := [Color(0.95, 0.80, 0.58), Color(0.78, 0.58, 0.37), Color(0.55, 0.37, 0.23)]
const SERRIN := [Color(1.0, 0.92, 0.74), Color(0.95, 0.80, 0.58), Color(0.78, 0.58, 0.37), Color(0.55, 0.37, 0.23)]

var _pasadas: int = 0                # las que ya han sonado
var _virutas: Array = []   # [nace, x, vel, dura, tamaño]


func _preparar() -> void:
	_poner_golpes([T_MAZO], [26])
	for p in PASADAS:
		for i in 13:
			var u: float = (float(i) + 0.5) / 13.0
			_virutas.append([lerpf(p[0], p[1], u), lerpf(-20.0, 20.0, u), Vector2(_azar.randf_range(-38, -4), _azar.randf_range(-75, -35)),
				_azar.randf_range(0.5, 0.85), _azar.randi_range(1, 2)])


func _material_crudo() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CRUDA
	return m


func _tonos_base() -> Array:
	return SERRIN


# El destello de cada golpe de rareza, y el blanco al cargarse.
func _poner_luz(m: ShaderMaterial, d: float, e: int, g: float) -> void:
	m.set_shader_parameter("luz", maxf(0.75 - d * 3.5 if e > 0 else 0.0, g))


func _sonar_trabajo() -> void:
	while _pasadas < PASADAS.size() and _t >= float(PASADAS[_pasadas][0]) - ANTES_SONIDO:   # una pasada, un sonido
		_pasadas += 1
		Sonido.menus.pedir("taller_cepillo")
	super()


func _sonar_golpe(_e: int) -> void:
	Sonido.menus.pedir("taller_mazo")


func _toca(_i: int) -> Vector2:   # lo de arriba de la pieza
	return _sitio() + Vector2(0, _arriba_de)


func _banco_en() -> Vector2:
	return Vector2(_centro().x - 54, _centro().y + 6)


func _sitio() -> Vector2:
	return Vector2(_banco_en().x + 54, _banco_en().y + 6 - _abajo)


func _dibujar_mesa(tinte: Color) -> void:
	_dibujar_halo(tinte.a)
	_lienzo.draw_texture(BANCO, _banco_en() + _temblor(), _tinte_mesa(tinte))
	# las virutas que ya han caido se quedan en el banco
	for i in _virutas.size():
		var v: Array = _virutas[i]
		if _t > float(v[0]) + float(v[3]) and i % 2 == 0:
			_rizo(_lienzo, _banco_en() + Vector2(54.0 + float(v[1]) * 1.7, 5), int(v[4]), 1, tinte)


func _dibujar_trabajo() -> void:
	_dibujar_resplandor()
	var o: Vector2 = _sitio() + Vector2(0, _arriba_de)
	for p in PASADAS:
		var antes: float = p[0] - 0.14
		if _t >= antes and _t < float(p[1]) + 0.1:
			var u: float = clampf((_t - float(p[0])) / (float(p[1]) - float(p[0])), 0.0, 1.0)
			var alza: float = maxf(clampf((float(p[0]) - _t) / 0.14, 0.0, 1.0), clampf((_t - float(p[1])) / 0.1, 0.0, 1.0))
			_encima.draw_texture(CEPILLO, (o + Vector2(lerpf(-34.0, 6.0, u), -13.0 - alza * 9.0)).round())
	for v in _virutas:
		var e: float = _t - float(v[0])
		if e < 0.0 or e > float(v[3]):
			continue
		var p2: Vector2 = o + Vector2(v[1], -4) + v[2] * e + Vector2(0, 170.0) * e * e
		_rizo(_encima, p2.round(), int(v[4]), int(e * 14.0) % 4, Color.WHITE)
	_dibujar_golpeador(MAZO, PIVOTE, CARA, T_MAZO - 0.26)
	_dibujar_chispas()
	_dibujar_brillos()
	_dibujar_carga()


# Una viruta: un rizo de 3 o 4 px que da vueltas a saltos.
func _rizo(c: CanvasItem, p: Vector2, tam: int, giro: int, tinte: Color) -> void:
	var r: int = tam + 1
	var pts: Array = [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]
	for i in 3:
		var a: Vector2 = pts[(i + giro) % 4]
		c.draw_rect(Rect2(p + a, Vector2.ONE), VIRUTA[i] * tinte)
		c.draw_rect(Rect2(p + ((a + pts[(i + giro + 1) % 4]) * 0.5).round(), Vector2.ONE), VIRUTA[i] * tinte)
