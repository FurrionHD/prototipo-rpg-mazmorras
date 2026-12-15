# ============================================================
#  anim_rareza.gd  --  LO EPICO, COMUN A LOS TRES TALLERES (15/12; nacio en la forja, "muy god").
#  Los golpes de siempre de cada oficio y UNO MAS POR CADA RAREZA QUE SUBE: cada uno con el color de SU escalon (verde, azul,
#  morado...) y mas fuerte que el anterior. No se sabe cual es el ultimo hasta que la pieza se levanta: esa es la gracia.
#  Despues LA CARGA: sube bebiendose la luz, al blanco, y revienta en chispas al enseñarse. La pieza, SIEMPRE A LA VISTA.
#  Lo heredan anim_forja.gd, anim_carpinteria.gd y anim_costura.gd: en _preparar llaman a _poner_golpes().
# ============================================================
extends "res://scripts/ui/taller/anim_crear.gd"

const DESPUES := 0.42                # del ultimo de siempre al primero de rareza, y cada vez mas seguidos
const ACELERA := 0.02
const CARGA_TRAS := 0.22              # del ultimo golpe a que empieza a cargarse
const LADO_HALO := 150
const ANTES_SONIDO := 0.02           # el golpe esta a 0,02 s del principio de su audio

var _base: Array = []                # los golpes de siempre
var _cuantas_base: Array = []        # y las chispas de cada uno
var _destello_base: bool = false     # el destello del choque tambien en los de siempre (solo el hierro)
var _golpes: Array = []              # cuando cae cada uno, con los de las rarezas
var _t_carga: float = 1.67
var _chispas: Array = []             # [nace, pos, vel, dura, paleta, tamaño, golpe]
var _paletas: Array = []             # los cuatro tonos de las chispas de cada golpe
var _img_halo: Image
var _tex_halo: ImageTexture
var _paso_halo: int = -1


# ============================================================
#  LO QUE PONE CADA TALLER
# ============================================================
func _tonos_base() -> Array: return []                     # los cuatro tonos de lo que salta en los golpes de siempre
func _toca(_i: int) -> Vector2: return _sitio()            # donde da el golpe i
func _sonar_golpe(_e: int) -> void: pass                   # 'e' = escalon (0 en los de siempre)
func _poner_luz(_m: ShaderMaterial, _d: float, _e: int, _g: float) -> void: pass   # segundos desde el golpe, escalon y carga


# Los golpes de siempre (cada taller los suyos), detras los de las rarezas, y cuando empieza a cargarse y a subir.
func _poner_golpes(base: Array, chispas: Array) -> void:
	_base = base
	_cuantas_base = chispas
	_golpes = base.duplicate()
	for k in _rareza:
		_golpes.append(float(_golpes[-1]) + DESPUES - ACELERA * float(k))
	_t_carga = float(_golpes[-1]) + CARGA_TRAS
	t_sube = _t_carga + 0.28
	for i in _golpes.size():
		var c: Color = _color_de(i)
		_paletas.append(_tonos_base() if _escalon(i) == 0 else [Color.WHITE, c.lerp(Color.WHITE, 0.5), c, c.darkened(0.45)])
	_img_halo = Image.create(LADO_HALO, LADO_HALO, false, Image.FORMAT_RGBA8)
	_tex_halo = ImageTexture.create_from_image(_img_halo)
	_chispas_de_los_golpes()


# La rareza que trae el golpe i: 0 en los de siempre.
func _escalon(i: int) -> int:
	return maxi(i - _base.size() + 1, 0)


func _color_de(i: int) -> Color:
	return Upgrades.rareza_color(_escalon(i))


func _fuerza(i: int) -> float:
	return (1.25 if i == _base.size() - 1 else 1.0) if i < _base.size() else 1.3 + 0.16 * float(_escalon(i))


# El ultimo golpe que ya ha caido (-1 = ninguno).
func _dado() -> int:
	var n: int = -1
	for i in _golpes.size():
		if _t >= float(_golpes[i]):
			n = i
	return n


# Lo cargada que esta: 0 al acabar de golpear, 1 en el fogonazo.
func _carga() -> float:
	return clampf((_t - _t_carga) / (fogonazo() - _t_carga), 0.0, 1.0)


# La pieza se queda del color del ultimo escalon (entra tapado por el destello) y al cargarse se va al blanco.
func _estado_pieza(m: ShaderMaterial) -> void:
	var i: int = _dado()
	var d: float = _t - float(_golpes[i]) if i >= 0 else 99.0
	var e: int = _escalon(i) if i >= 0 else 0
	if e > 0:
		var u: float = clampf(d / 0.12, 0.0, 1.0)
		m.set_shader_parameter("tinte", _color_de(i) if e == 1 else _color_de(i - 1).lerp(_color_de(i), u))
		m.set_shader_parameter("tintada", u if e == 1 else 1.0)
	var g: float = _carga()
	if g > 0.0:   # tiembla de lo que lleva dentro
		_pieza.position += Vector2(float(int(_t / 0.04) % 2) * ceilf(g * 1.5 - 0.5), 0)
	_poner_luz(m, d, e, g)


func _sonar_trabajo() -> void:
	while _hito < _golpes.size() and _t >= float(_golpes[_hito]) - ANTES_SONIDO:
		var e: int = _escalon(_hito)
		_hito += 1
		_sonar_golpe(e)
		if e > 0:   # la campana de las rarezas, un tono mas arriba en cada escalon
			Sonido.ui("gacha_estrella", Sonido.UI_DB, pow(Sonido.ESTRELLA_SUBIDA, float(e - 1)))


func _temblor() -> Vector2:
	var i: int = _dado()
	if i < 0:
		return Vector2.ZERO
	var d: float = _t - float(_golpes[i])
	var dura: float = (0.12 if i == _base.size() - 1 else 0.06) if i < _base.size() else 0.12 + 0.015 * float(_escalon(i))
	if d >= dura:
		return Vector2.ZERO
	var fuerte: float = ceilf((1.0 + float(_escalon(i)) / 2.5) * (1.0 - d / dura))   # se va apagando
	var paso: int = int(d / 0.03)
	return Vector2((float(paso % 3) - 1.0) * (fuerte - 1.0), fuerte if paso % 2 == 0 else -fuerte).round()


# La mesa refleja el color del golpe.
func _tinte_mesa(tinte: Color) -> Color:
	var i: int = _dado()
	if i < 0 or _escalon(i) == 0 or _t >= t_sube:
		return tinte
	var c: Color = Color.WHITE.lerp(_color_de(i), 0.45 * maxf(0.35, 1.0 - (_t - float(_golpes[i])) * 3.0))
	return Color(c.r, c.g, c.b, tinte.a)


# LA LUZ de detras de la pieza: nace con el primer golpe de rareza y crece con cada uno. A saltos, como la de la subida.
func _dibujar_halo(a: float) -> void:
	var i: int = _dado()
	var e: int = _escalon(i) if i >= 0 else 0
	if e == 0:
		return
	var d: float = _t - float(_golpes[i])
	var paso: int = int(_t * 15.0) + i * 1000
	if paso != _paso_halo:
		_paso_halo = paso
		_img_halo.fill(Color(0, 0, 0, 0))
		var alto: float = float(e) / 7.0
		var pico: float = clampf(1.0 - d * 3.0, 0.0, 1.0)
		var f: float = (0.30 + 0.25 * alto) + (0.35 + 0.25 * alto) * pico
		var radio: float = (20.0 + 20.0 * alto) * (0.85 + 0.3 * pico)
		_Brillo.aura(_img_halo, Vector2(LADO_HALO, LADO_HALO) * 0.5, radio, f, _color_de(i), _t * 0.6, 5 + e, radio + (8.0 + 20.0 * alto) * pico)
		_tex_halo.update(_img_halo)
	_lienzo.draw_texture(_tex_halo, _sitio() - Vector2(LADO_HALO, LADO_HALO) * 0.5, Color(1, 1, 1, a))


func _angulo() -> float:
	var alto: float = 1.05 if _tumbada else 0.8   # sobre una coraza no cabe mas arriba
	var i: int = _dado()
	if i == _golpes.size() - 1:
		return clampf((_t - float(_golpes[i]) - 0.12) * 5.0, 0.0, 1.0) * alto
	alto *= 1.0 + 0.04 * float(_escalon(i + 1))   # cada vez coge mas impulso
	var falta: float = float(_golpes[i + 1]) - _t
	if falta < 0.08:
		return alto * (falta / 0.08)          # cae de golpe
	if i < 0:
		return alto
	var hueco: float = float(_golpes[i + 1]) - float(_golpes[i]) - 0.07 - 0.14
	return alto * smoothstep(0.0, 1.0, clampf((_t - float(_golpes[i]) - 0.07) / hueco, 0.0, 1.0))


# La herramienta que golpea (martillo o mazo): entra por la derecha desde 'entra_en' y se va tras el ultimo golpe.
func _dibujar_golpeador(tex: Texture2D, pivote: Vector2, cara: Vector2, entra_en: float) -> void:
	var sale: float = clampf((_t - float(_golpes[-1]) - 0.2) / 0.2, 0.0, 1.0)
	var entra: float = 1.0 - clampf((_t - entra_en) / 0.2, 0.0, 1.0)
	if sale >= 1.0 or entra >= 1.0:
		return
	var mano: Vector2 = _toca(clampi(_dado() + 1, 0, _golpes.size() - 1)) + (pivote - cara) + Vector2(70.0 * maxf(sale, entra), 0)
	_encima.draw_set_transform(mano.round(), _angulo())
	_encima.draw_texture(tex, -pivote)
	_encima.draw_set_transform(Vector2.ZERO)


func _chispas_de_los_golpes() -> void:
	for i in _golpes.size():
		var e: int = _escalon(i)
		var f: float = _fuerza(i)
		for k in (int(_cuantas_base[i]) if e == 0 else 34 + 11 * e):
			var v: float = _azar.randf_range(45.0, 130.0) * f
			var ang: float = -PI * 0.5 + _azar.randf_range(-1.35, 1.35)
			_chispas.append([float(_golpes[i]), Vector2(_azar.randf_range(-6, 6), 0), Vector2.from_angle(ang) * v,
				_azar.randf_range(0.22, 0.6) * (1.0 + 0.06 * float(e)), _paletas[i], 3 if e >= 3 and k % 4 == 0 else 2, i])


# El golpe ilumina el taller entero un instante, mas cuanto mas alto el escalon.
func _dibujar_resplandor() -> void:
	var i: int = _dado()
	if i < 0 or _escalon(i) == 0:
		return
	var d: float = _t - float(_golpes[i])
	if d < 0.12:
		var c: Color = _color_de(i)
		c.a = (0.07 + 0.035 * float(_escalon(i))) * [1.0, 0.55, 0.25][int(d / 0.04)]
		_encima.draw_rect(Rect2(Vector2.ZERO, _encima.size), c)


# LOS BRILLOS: estrellas de cuatro puntas que se encienden alrededor tras cada golpe de rareza.
func _dibujar_brillos() -> void:
	for i in range(_base.size(), _golpes.size()):
		var e: int = _escalon(i)
		for n in 2 + e:
			var u: float = (_t - float(_golpes[i]) - 0.04 - float(n % 4) * 0.05) / 0.42
			if u < 0.0 or u >= 1.0:
				continue
			var ang: float = PI + PI * (float(n) + 0.5) / float(2 + e) + float((i * 7 + n * 5) % 5 - 2) * 0.08
			var lejos: float = 20.0 + float((n * 13 + i * 5) % 16) + 2.0 * float(e) + u * 6.0
			var p: Vector2 = (_sitio() + Vector2.from_angle(ang) * lejos).round()
			var brazo: int = int(sin(u * PI) * (2.4 + 0.3 * float(e)))
			_encima.draw_rect(Rect2(p, Vector2.ONE), Color.WHITE)
			for b in range(1, brazo + 1):
				for dir in [Vector2(b, 0), Vector2(-b, 0), Vector2(0, b), Vector2(0, -b)]:
					_encima.draw_rect(Rect2(p + dir, Vector2.ONE), _paletas[i][1 if b == 1 else 2])


func _dibujar_chispas() -> void:
	for i in _golpes.size():   # el destello del choque, dos pasos
		var d: float = _t - float(_golpes[i])
		if d >= 0.0 and d < 0.09 and (_destello_base or _escalon(i) > 0):
			var o: Vector2 = _toca(i)
			var e: int = _escalon(i)
			var tonos: Array = _paletas[i]
			var l: int = (9 if d < 0.045 else 5) + e * 2
			for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
				for n in range(2, l):
					var g: int = 2 if e > 0 and n < l / 2 else 1   # gordo por dentro y en punta
					_encima.draw_rect(Rect2((o + dir * float(n)).round(), Vector2.ONE * g), tonos[mini(n * 3 / (l - 1), 3)])
			var m: float = 3.0 + floorf(float(e) * 0.5)
			_encima.draw_rect(Rect2(o - Vector2(m, m - 1.0), Vector2(m * 2.0, m * 2.0 - 2.0)), tonos[0])
	for c in _chispas:
		var e: float = _t - float(c[0])
		if e < 0.0 or e > float(c[3]):
			continue
		var p: Vector2 = _toca(int(c[6])) + c[1] + c[2] * e + Vector2(0, 190.0) * e * e
		var u: float = e / float(c[3])
		_encima.draw_rect(Rect2(p.round(), Vector2.ONE * (int(c[5]) if u < 0.3 else (int(c[5]) - 1))), c[4][mini(int(u * 4.0), 3)])


# LA CARGA: la luz de alrededor se le mete dentro, en motas que aceleran al llegar. Mas cuanto mas rara.
func _dibujar_carga() -> void:
	var tonos: Array = _paletas[-1]
	var dura: float = fogonazo() - _t_carga
	var cuantas: int = 16 + 8 * _rareza
	for i in cuantas:
		var nace: float = _t_carga + dura * 0.62 * float(i) / float(cuantas)
		var u: float = (_t - nace) / (dura * 0.38)
		if u < 0.0 or u >= 1.0:
			continue
		var lejos: float = (1.0 - u * u) * (34.0 + float((i * 17) % 22) + 2.0 * float(_rareza)) + 5.0
		var ang: float = float(i) * 2.399 + u * 1.1   # entran girando
		for cola in 3:
			var p: Vector2 = _pieza.position + Vector2.from_angle(ang - float(cola) * 0.05) * (lejos + float(cola) * (1.0 + 3.0 * u))
			_encima.draw_rect(Rect2(p.round(), Vector2.ONE * (2 if cola == 0 and i % 3 == 0 else 1)), tonos[mini(cola + (0 if u > 0.5 else 1), 3)])


# Y EL REVENTON: en el fogonazo salta la cascara de luz y debajo esta la pieza.
func _dibujar_delante() -> void:
	super()
	var e: float = _t - fogonazo()
	if e < 0.0 or e > 0.9:
		return
	var tonos: Array = _paletas[-1]
	for i in 26 + 12 * _rareza:
		var dura: float = 0.35 + float((i * 13) % 11) * 0.05
		if e > dura:
			continue
		var v: float = 50.0 + float((i * 37) % 90) + 8.0 * float(_rareza)
		var p: Vector2 = _arriba() + Vector2.from_angle(float(i) * 2.399) * (10.0 + v * e * (1.0 - 0.35 * e / dura)) + Vector2(0, 60.0 * e * e)
		var u: float = e / dura
		_encima.draw_rect(Rect2(p.round(), Vector2.ONE * (2 if u < 0.5 and i % 2 == 0 else 1)), tonos[mini(int(u * 4.0), 3)])
