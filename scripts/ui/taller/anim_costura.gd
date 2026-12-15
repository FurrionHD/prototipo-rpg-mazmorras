# ============================================================
#  anim_costura.gd  --  LA PELETERIA (ver anim_crear.gd y anim_rareza.gd): la pieza en cuero crudo sobre la mesa y la aguja que la cose por
#  todo el borde, puntada a puntada, con el hilo viniendo del carrete; al final, el tiron que aprieta. Y UN TIRON MAS POR
#  CADA RAREZA: la aguja entra en otro punto del borde, tira, y desde ahi la costura entera se enciende de su color.
# ============================================================
extends "res://scripts/ui/taller/anim_rareza.gd"

const SHADER_CRUDA: Shader = preload("res://shaders/pieza_cruda.gdshader")
const MESA_COSER: Texture2D = preload("res://assets/sprites/taller/costura.png")

const T_SONIDO := 0.30
const T_COSE := 0.40
const T_TIRON := 1.48
const PUNTADAS := 14.0
const HILO := Color(0.96, 0.89, 0.70)
const HILOS := [Color(1.0, 1.0, 0.94), Color(0.96, 0.89, 0.70), Color(0.82, 0.70, 0.46), Color(0.62, 0.50, 0.32)]
const FUERA := Vector2(0.75, -0.65)   # hacia donde tira la aguja en la costura de siempre
const ACERO := [Color(0.95, 0.97, 1.0), Color(0.62, 0.66, 0.76)]
const CUERO := [Color(0.20, 0.11, 0.08), Color(0.42, 0.24, 0.14), Color(0.60, 0.36, 0.20), Color(0.76, 0.50, 0.30)]

var _sono_coser: bool = false
var _borde: Array = []   # [angulo, punto] del pespunte, a 2 px del canto y en orden


func _preparar() -> void:
	_poner_golpes([T_TIRON], [12])


func _material_crudo() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CRUDA
	for i in 4:
		m.set_shader_parameter("tono%d" % i, CUERO[i])
	return m


func _tonos_base() -> Array:
	return HILOS


# El destello de cada golpe de rareza, y el blanco al cargarse.
func _poner_luz(m: ShaderMaterial, d: float, e: int, g: float) -> void:
	m.set_shader_parameter("luz", maxf(0.75 - d * 3.5 if e > 0 else 0.0, g))


func _medir_pieza() -> void:
	super()
	if _pieza.texture != null:
		_buscar_borde(_pieza.texture.get_image())


# Los puntos opacos que tienen el aire a dos pasos pero no pegado: por ahi va el hilo.
func _buscar_borde(img: Image) -> void:
	if img.is_compressed():
		img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var lleno := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and img.get_pixel(x, y).a > 0.5
	for y in h:
		for x in w:
			if not lleno.call(x, y):
				continue
			var cerca := false
			var lejos := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				cerca = cerca or not lleno.call(x + d.x, y + d.y)
				lejos = lejos or not lleno.call(x + d.x * 2, y + d.y * 2)
			if lejos and not cerca:
				var p := Vector2(x, y) - Vector2(w, h) * 0.5
				_borde.append([fposmod(p.angle() + PI * 0.5, TAU), p])
	_borde.sort_custom(func(a, b): return a[0] < b[0])


func _sonar_trabajo() -> void:
	if not _sono_coser and _t >= T_SONIDO:
		_sono_coser = true
		Sonido.menus.pedir("taller_coser")   # la costura entera y su tiron, en un solo audio
	super()


func _sonar_golpe(e: int) -> void:
	if e > 0:
		Sonido.menus.pedir("taller_tiron")


# El punto del borde por el que tira el golpe i: el de siempre arriba, y los demas dando saltos alrededor.
func _puntada(i: int) -> Vector2:
	if _borde.is_empty():
		return Vector2.ZERO
	if i == 0:
		return _borde[-1][1]
	# nunca por la base: ahi esta la mesa y la aguja cruzaria por encima de la pieza
	var libres: Array = _borde.filter(func(b): return (b[1] as Vector2).y < _abajo * 0.45)
	return libres[int(libres.size() * 0.618 * float(i)) % libres.size()][1] if not libres.is_empty() else _borde[0][1]


func _toca(i: int) -> Vector2:
	return _sitio() + _puntada(i)


func _mesa_en() -> Vector2:
	return Vector2(_centro().x - 52, _centro().y + 6)


func _sitio() -> Vector2:
	return Vector2(_mesa_en().x + 51, _mesa_en().y + 6 - _abajo)


func _dibujar_mesa(tinte: Color) -> void:
	_dibujar_halo(tinte.a)
	_lienzo.draw_texture(MESA_COSER, _mesa_en(), _tinte_mesa(tinte))


func _dibujar_trabajo() -> void:
	if _borde.is_empty():
		return
	_dibujar_resplandor()
	var u: float = clampf((_t - T_COSE) / (T_TIRON - 0.12 - T_COSE), 0.0, 1.0)
	# a tirones: cada puntada entra deprisa y el hilo corre detras
	var n: float = u * PUNTADAS
	u = (floorf(n) + minf(fmod(n, 1.0) * 1.8, 1.0)) / PUNTADAS if u < 1.0 else 1.0
	var ultimo: Vector2 = _dibujar_pespunte(u * TAU)
	if _t < T_TIRON + 0.2 and _t >= T_COSE - 0.25:
		_dibujar_aguja_cosiendo(ultimo, u, n)
	for i in range(1, _golpes.size()):
		_dibujar_tiron(i)
	_dibujar_chispas()
	_dibujar_brillos()
	_dibujar_carga()


# La costura hecha hasta 'hasta'. Cada tiron de rareza la enciende de su color, corriendo desde su punto a los dos lados.
func _dibujar_pespunte(hasta: float) -> Vector2:
	var o: Vector2 = _pieza.position
	var ultimo: Vector2 = _borde[0][1]
	var g: int = maxi(_dado(), 0)
	var corre: float = (_t - float(_golpes[g])) / 0.16 * PI if g > 0 else 0.0
	var desde: float = fposmod(_puntada(g).angle() + PI * 0.5, TAU)
	for b in _borde:
		if float(b[0]) > hasta:
			break
		ultimo = b[1]
		if fmod(float(b[0]) / TAU * PUNTADAS * 2.0, 1.0) < 0.62:
			var lejos: float = absf(angle_difference(float(b[0]), desde))
			var tonos: Array = _paletas[g if lejos <= corre else maxi(g - 1, 0)]
			var frente: bool = g > 0 and lejos <= corre and lejos > corre - 0.5   # la chispa que va delante
			_encima.draw_rect(Rect2((o + ultimo + Vector2(0, 1)).floor(), Vector2.ONE), tonos[3])
			_encima.draw_rect(Rect2((o + ultimo).floor(), Vector2.ONE * (2 if frente else 1)), Color.WHITE if frente else tonos[1])
	return ultimo


# LA AGUJA de la costura de siempre: sale y entra en cada puntada; en el tiron se va hacia arriba con el hilo tenso.
func _dibujar_aguja_cosiendo(ultimo: Vector2, u: float, n: float) -> void:
	var o: Vector2 = _pieza.position
	var sep: float = 3.0 + 7.0 * absf(sin(n * PI)) if u < 1.0 else 3.0
	var tiron: float = clampf((_t - T_TIRON + 0.1) / 0.16, 0.0, 1.0)
	var llega: float = clampf((T_COSE - _t) / 0.25, 0.0, 1.0)
	var punta: Vector2 = o + ultimo + FUERA * (sep + 26.0 * tiron + 30.0 * llega)
	_hilo(o + ultimo, punta + FUERA * 10.0, 0.0 if tiron > 0.0 else 5.0, HILO)
	if tiron <= 0.0:
		_hilo(punta + FUERA * 10.0, _mesa_en() + Vector2(90, 1), 9.0, HILO)
	_aguja(punta, FUERA)


# UN TIRON DE RAREZA: la aguja se clava en su punto y, en el golpe, sale disparada hacia fuera con el hilo de su color.
func _dibujar_tiron(i: int) -> void:
	var d: float = _t - float(_golpes[i])
	if d < -0.2 or d > 0.22:
		return
	var p: Vector2 = _toca(i)
	var fuera: Vector2 = _puntada(i).normalized()
	if fuera.y > -0.25:   # por abajo esta la mesa: se tira hacia el lado y arriba
		fuera = Vector2(1.0 if fuera.x >= 0.0 else -1.0, -0.45).normalized()
	var fuerza: float = 24.0 + 3.0 * float(_escalon(i))
	var sep: float = 2.0 + 20.0 * clampf(-d / 0.14 - 0.25, 0.0, 1.0)      # entra
	if d >= 0.0:
		sep = 2.0 + fuerza * (1.0 - pow(1.0 - clampf(d / 0.1, 0.0, 1.0), 3.0))   # y sale de golpe
	var punta: Vector2 = p + fuera * sep
	if d >= 0.0:
		_hilo(p, punta + fuera * 10.0, 0.0, _paletas[i][1 if d < 0.1 else 2])
	_aguja(punta, fuera)


func _aguja(punta: Vector2, hacia: Vector2) -> void:
	for i in 11:
		var p: Vector2 = (punta + hacia * float(i)).round()
		_encima.draw_rect(Rect2(p + Vector2(0, 1), Vector2.ONE), ACERO[1])
		_encima.draw_rect(Rect2(p, Vector2.ONE), ACERO[0])


# El hilo de 'a' a 'b', colgando 'cae' px por el medio.
func _hilo(a: Vector2, b: Vector2, cae: float, col: Color) -> void:
	var pasos: int = int(maxf(absf(a.x - b.x), absf(a.y - b.y)) + cae) + 1
	for i in pasos + 1:
		var u: float = float(i) / float(pasos)
		_encima.draw_rect(Rect2((a.lerp(b, u) + Vector2(0, sin(u * PI) * cae)).round(), Vector2.ONE), col)
