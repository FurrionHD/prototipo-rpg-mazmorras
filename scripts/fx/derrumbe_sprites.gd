# ============================================================
#  derrumbe_sprites.gd  (sin class_name: preload)
#  EL DERRUMBE QUE TAPA LA ESCALERA DE BAJADA de los pisos que aun no estan abiertos (04/12, idea del jefe; pisos_abiertos.gd): el techo
#  se ha venido abajo sobre el hueco. Pedruscos amontonados, dos vigas del apuntalado partidas y cascotes alrededor, con los tonos
#  y el lienzo con z-buffer de las escaleras (EscaleraSprites), asi que se integra igual en el suelo de cada tramo.
#  Choca: no se anda por encima. La tecla llega desde el borde (radio_extra en stairs.gd).
# ============================================================
extends RefCounted

const TAM := Vector2i(96, 100)
const CENTRO := Vector2(48, 62)     # el centro del hueco de la escalera dentro del lienzo
const PIE := 64                     # px desde abajo que son huella
const RADIO := 30.0                 # lo que choca
const PNG := "res://assets/sprites/props/derrumbe_escalera.png"
const MADERA := [Color(0.13, 0.09, 0.06), Color(0.21, 0.14, 0.09), Color(0.30, 0.21, 0.13), Color(0.40, 0.29, 0.18)]

# [x, y, radio, alto] de cada pedrusco, del fondo hacia delante (el centro del hueco es 0,0). El montón sube hacia el medio.
const PEDRUSCOS := [
	[-17, -19, 12, 15], [3, -22, 14, 20], [21, -15, 11, 14],
	[-25, -3, 11, 12], [-7, -6, 16, 27], [14, -2, 15, 23], [28, 3, 9, 10],
	[-18, 11, 13, 16], [2, 12, 14, 18], [19, 14, 11, 13],
	[-8, 23, 9, 9], [9, 25, 8, 8], [-28, 16, 6, 6], [30, 18, 5, 5], [-33, -12, 5, 5], [33, -11, 4, 4], [-19, 28, 5, 4], [23, 28, 5, 4],
]


static func _rnd(x: int, y: int, s: int) -> float:
	return PuebloSprites._rnd(x, y, s)


static func generar() -> Image:
	var l: Dictionary = {"t": TAM, "d": PackedByteArray(), "z": []}
	(l["d"] as PackedByteArray).resize(TAM.x * TAM.y * 4)
	var d := PackedByteArray()
	d.resize(TAM.x * TAM.y * 4)
	l["d"] = d
	var z: Array = []
	z.resize(TAM.x * TAM.y)
	z.fill(-1e9)
	l["z"] = z
	# el suelo, oscurecido alrededor del monton (polvo y sombra)
	EscaleraSprites._sombra(l, func(x: float, y: float) -> float:
		var e: float = Vector2((x - CENTRO.x) / 36.0, (y - CENTRO.y - 2.0) / 31.0).length()
		return (1.0 - e) * 34.0 + (_rnd(int(x) / 2, int(y) / 2, 5) - 0.5) * 3.0, 12.0, 0.6)
	for y in TAM.y:
		for x in TAM.x:
			if Vector2((x - CENTRO.x) / 34.0, (y - CENTRO.y - 2.0) / 29.0).length() < 1.0:
				PuebloSprites._px(l["d"], TAM.x, TAM.y, x, y, Color(0.04, 0.04, 0.05))
	for i in PEDRUSCOS.size():
		_pedrusco(l, i)
	# las vigas del apuntalado: una cruzada por encima y otra que asoma clavada de punta
	_viga(l, Vector3(-30, 8, 9), Vector3(22, -12, 31), 3.6, 3)
	_viga(l, Vector3(27, 17, 3), Vector3(8, 4, 33), 3.2, 8)
	return Image.create_from_data(TAM.x, TAM.y, false, Image.FORMAT_RGBA8, l["d"])


# Un pedrusco: media bola tallada en caras planas (cada cara, su tono segun mire a la luz, que viene de arriba a la izquierda).
static func _pedrusco(l: Dictionary, i: int) -> void:
	var p: Array = PEDRUSCOS[i]
	var r: float = float(p[2])
	var alto: float = float(p[3])
	var caras: Array = []
	for k in 9:
		var a: float = TAU * (k + _rnd(i, k, 31) * 0.8) / 9.0
		var sube: float = [0.35, 0.75, 1.25][k % 3]
		caras.append(Vector3(cos(a), sin(a), sube).normalized())
	caras.append(Vector3(0.1, -0.1, 1.0).normalized())
	var y: float = -r
	while y <= r:
		var x: float = -r
		while x <= r:
			# la altura: el plano mas bajo de todas las caras (un poliedro convexo)
			var h: float = 1e9
			var cual: int = 0
			for k in caras.size():
				var n: Vector3 = caras[k]
				var hk: float = (0.82 + 0.12 * _rnd(i, k, 77) - n.x * x / r - n.y * y / r) / n.z
				if hk < h:
					h = hk
					cual = k
			if h > 0.0:
				var n2: Vector3 = caras[cual]
				var v: float = 0.34 + 0.34 * n2.dot(Vector3(-0.45, -0.25, 0.85)) + 0.10 * (_rnd(i, 3, 9) - 0.5) + 0.05 * (_rnd(int(x), int(y), i) - 0.5)
				var hz: float = h * alto
				var base: float = 0.0
				while base < hz:   # la pared de delante hasta el suelo, para que no queden huecos
					EscaleraSprites._pon(l, CENTRO.x + float(p[0]) + x, CENTRO.y + float(p[1]) + y, base, EscaleraSprites._piedra(clampf(v - 0.16, 0.05, 0.9)))
					base += 1.0
				EscaleraSprites._pon(l, CENTRO.x + float(p[0]) + x, CENTRO.y + float(p[1]) + y, hz, EscaleraSprites._piedra(clampf(v, 0.08, 0.95)))
			x += 0.5
		y += 0.5


static func _viga(l: Dictionary, a: Vector3, b: Vector3, g: float, semilla: int) -> void:
	var largo: float = a.distance_to(b)
	var eje: Vector3 = (b - a) / largo
	var lado: Vector3 = eje.cross(Vector3(0, 0, 1)).normalized()
	var arriba: Vector3 = lado.cross(eje).normalized()
	var t: float = 0.0
	while t <= largo:
		var s: float = -g
		while s <= g:
			# la punta, astillada
			if t > largo - 5.0 * _rnd(int(s + 9.0), semilla, 3):
				s += 0.5
				continue
			for cara in 2:
				var q: Vector3 = a + eje * t + (lado * s + arriba * g if cara == 0 else lado * g * signf(lado.y) + arriba * s)
				var veta: float = _rnd(int((s + g) * 1.2), int(t / 7.0), semilla)
				var v: int = clampi((2 if cara == 0 else 0) + (1 if veta > 0.55 else 0), 0, 3)
				EscaleraSprites._pon(l, CENTRO.x + q.x, CENTRO.y + q.y, q.z, MADERA[v])
			s += 0.5
		t += 0.5


static var _tex: Texture2D = null

static func textura() -> Texture2D:
	if _tex == null:
		_tex = load(PNG) if ResourceLoader.exists(PNG) else ImageTexture.create_from_image(generar())
	return _tex


static func montar(padre: Node2D) -> PiezaPueblo:
	var p: PiezaPueblo = PiezaPueblo.crear_textura("derrumbe_escalera", textura(), TAM, PIE, PiezaPueblo.MARGEN_SUELO)
	p.position = -CENTRO
	padre.add_child(p)
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ChoqueDerrumbe"
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = RADIO
	col.shape = forma
	cuerpo.add_child(col)
	padre.add_child(cuerpo)
	return p
