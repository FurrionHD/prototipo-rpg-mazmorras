# ============================================================
# COLMILLOS, CHOQUES Y RAICES: colmillo, choque, surco, pisoton, grietas, savia, raices, ramazos y latigos
# (tema de bestia_aire.gd; llega a la capa por _ba)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/bestia_aire.gd")

var _ba   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ba = capa


const K := 0.7071
const TOCA_CORNADA := 3.0 / 12.0
const MADERA := Color(0.38, 0.26, 0.15)
const MADERA_CLARA := Color(0.62, 0.46, 0.28)
const CORTEZA := Color(0.17, 0.11, 0.07)

const HUESO := Color(0.96, 0.93, 0.84)
const HUESO_SOMBRA := Color(0.62, 0.55, 0.46)
const POLVO_CLARO := Color(0.78, 0.71, 0.6)
var _viaje: float = 0.12
var _eje: Vector2 = Vector2.RIGHT     # hacia donde muerde (de quien muerde a quien recibe): el tiron va al reves
var _r: float = 25.0
var _dir: Vector2 = Vector2.RIGHT
var _a_colmillo: float = 0.0          # hacia donde se comba la media luna del colmillo (el lado de quien embiste)
var _grietas: Array = []              # las del pisoton: {pts, w0, w1, t0}
var _hojas: Array = []                # RAMAZO / RAMALAZO: hojas y astillas que salen volando


# EL TEMBLOR DEL CHILLIDO sobre quien lo recibe: su DIBUJO tiembla (como la esquiva, solo el dibujo y vuelve) y a
# los lados de la cabeza le vibran dos medias lunas de sonido. 'dibujo' puede ser null (en las hojas: solo el sonido).
var _sonido_puesto: bool = false
const SANGRE := Color(0.72, 0.06, 0.08)
const ENCIA := Color(0.10, 0.03, 0.05)



# ------------------------------------------------------------
#  EL JABALI
# ------------------------------------------------------------
# EL COLMILLO: media luna de hueso que engancha de ABAJO ARRIBA por el lado de quien embiste (la pincelada del
# mandoble, BarridoAire._tajo: filo duro y claro por fuera que se difumina hacia dentro y hacia la cola). Mientras
# viaja el golpe la cabeza sube; en el golpe llega arriba y la cola la alcanza mientras se apaga.
func _colmillo(capa: Node2D) -> void:
	# EN PIXEL ART (04/11/2026): la Cornada del jabali es una hoja; este nodo solo levanta al que engancha.
	if _ba.modo == Mod.Modo.CORNADA:
		if not _sonido_puesto and capa == _ba._delante and _ba._t >= -TOCA_CORNADA:
			_sonido_puesto = true
			EfectoPixel.lanzar(_ba.get_parent(), "jabali", "cornada", Vector2(_ba._hasta.x, _ba._hasta.y + _ba._largo * 0.5), SpriteLienzo.dir8(_eje), null, 0.0, -1.0, _ba._ritmo)
		return
	# EL RAMALAZO del trent va aparte: una RAIZ que brota del suelo delante de la victima, se alza y cae sobre ella
	# como un latigo, y se vuelve a hundir (lo pidio el, 29/09: "que los ataques salgan del suelo, que asi ataca con
	# raices y no quedan cosas volando"; la rama suelta salia de la nada, con la base cortada en seco).
	if _ba.modo == Mod.Modo.RAMALAZO:
		_latigazo_raiz(capa)
		return
	var cornada: bool = _ba.modo == Mod.Modo.CORNADA
	var r: float = _ba._tam * 1.7
	var th: float = _a_colmillo
	var s: float = 1.0 if cos(th) >= 0.0 else -1.0
	var a_ini: float = th + 1.3 * s
	var a_fin: float = th - 1.3 * s
	var c: Vector2 = _ba._hasta - Vector2(cos(th), sin(th)) * r * 0.45
	var sale: float = 0.05
	var u: float = clampf((_ba._t + _viaje) / maxf(_viaje + sale, 0.01), 0.0, 1.0)
	u = 1.0 - (1.0 - u) * (1.0 - u)
	var cabeza: float = lerpf(a_ini, a_fin, u)
	var k_ido: float = clampf((_ba._t - sale) / (0.3 if cornada else 0.22), 0.0, 1.0)
	var cola: float = lerpf(a_ini, cabeza, maxf(0.15 * u, k_ido))
	var alfa: float = clampf((_ba._t + _viaje) / 0.04, 0.0, 1.0) * (1.0 - k_ido * k_ido)
	var punta: Vector2 = c + Vector2(cos(cabeza), sin(cabeza)) * r
	if capa == _ba._brillo:
		if _ba._t >= 0.0 and _ba._t < 0.14:
			BarridoAire.destello(capa, punta, _ba._tam * (0.7 if cornada else 0.5),
				Color(1.0, 0.96, 0.88, 0.8 * (1.0 - _ba._t / 0.14)), th)
		return
	if capa != _ba._delante:
		return
	var grueso: float = r * (0.5 if cornada else 0.45)
	if alfa > 0.0:
		# Detras, la misma media luna algo mayor y OSCURA (el contorno de los dientes): sin ella el hueso se perdia
		# sobre un cuerpo claro.
		Mod._TCharcosBa._media_luna(capa, c, cola, cabeza, r * 1.06, grueso * 1.3, ENCIA, ENCIA, alfa * 0.5, false)
		Mod._TCharcosBa._media_luna(capa, c, cola, cabeza, r, grueso, HUESO, HUESO_SOMBRA, alfa, false)
	if not cornada or _ba._t < 0.0:
		return
	# EL DESGARRO en la punta (gotas que salen hacia fuera y caen) y los TERRONES que saltan de sus pies.
	var k: float = clampf(_ba._t / 0.4, 0.0, 1.0)
	var fuera := Vector2(cos(cabeza), sin(cabeza))
	for i in 4:
		var d: Vector2 = fuera.rotated((float(i) - 1.5) * 0.35)
		var p: Vector2 = punta + d * _ba._tam * (0.2 + 0.7 * k) + Vector2(0.0, _ba._tam * 0.6 * k * k)
		BarridoAire.cometa(capa, p - d * _ba._tam * 0.3, p, maxf(1.2, _ba._tam * 0.12), Color(SANGRE, 0.8 * (1.0 - k)))
	var pies: Vector2 = _ba._hasta + Vector2(0.0, _ba._largo * 0.5)
	for pd in _ba.charcos_ba._piedras:
		var kt: float = clampf(_ba._t / 0.5, 0.0, 1.0)
		if kt >= 1.0:
			continue
		var p2: Vector2 = pies + Vector2(float(pd["vx"]) * kt, -float(pd["sube"]) * 4.0 * kt * (1.0 - kt) * K)
		var tam: float = float(pd["tam"])
		capa.draw_rect(Rect2(p2 - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(Mod._TCharcosBa.TIERRA, 1.0 - kt * kt * kt))


# LO QUE ARROLLA LA EMBESTIDA, en cada cuerpo: el FRENTE DEL CHOQUE (una media luna combada hacia quien embiste,
# que se abre y se apaga), un destello, y un CHORRO DE POLVO desde sus pies hacia donde sale despedido.
func _choque(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var sale: Vector2 = _eje
	if capa == _ba._brillo:
		if _ba._t < 0.12:
			BarridoAire.destello(capa, _ba._hasta - sale * _ba._ancho * 0.3, _ba._tam * 0.8,
				Color(1.0, 0.95, 0.85, 0.8 * (1.0 - _ba._t / 0.12)), sale.angle())
		return
	if capa != _ba._delante:
		return
	var kf: float = clampf(_ba._t / 0.22, 0.0, 1.0)
	var r: float = _ba._ancho * (0.55 + 0.35 * kf)
	var th: float = (-sale).angle()
	var c: Vector2 = _ba._hasta + sale * r * 0.6
	Mod._TCharcosBa._media_luna(capa, c, th - 1.0, th + 1.0, r, r * 0.35, Color(0.96, 0.92, 0.84), POLVO_CLARO, 0.9 * (1.0 - kf), true)
	var k: float = clampf(_ba._t / 0.6, 0.0, 1.0)
	var lejos := Vector2(sale.x, sale.y * K).normalized()
	var pies: Vector2 = _ba._hasta + Vector2(0.0, _ba._largo * 0.5)
	for i in 10:
		var d: Vector2 = lejos.rotated((float(i) - 4.5) * 0.12)
		var c2: Vector2 = pies + d * (6.0 + 26.0 * sqrt(k)) * (0.6 + 0.05 * float(i)) - Vector2(0.0, 5.0 * k)
		var rr: float = _ba._ancho * 0.18 * (0.6 + 0.9 * k)
		Mod._TCharcosBa._bola(capa, c2, rr * 1.25, Color(Mod.POLVO, 0.3 * (1.0 - k)))
		Mod._TCharcosBa._bola(capa, c2 + Vector2(-rr * 0.2, -rr * 0.25), rr * 0.8, Color(POLVO_CLARO, 0.4 * (1.0 - k)))


# EL SURCO DE LA EMBESTIDA: las rodadas de las pezuñas (dos hileras de huellas que aparecen al paso), el polvo de
# la estela y los terrones que saltan a los lados.
func _surco(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var lat: Vector2 = _dir.orthogonal()
	var cab: float = clampf(_ba._t / Mod.T_ESTELA, 0.0, 1.0) * 0.85
	var seca: float = 1.0 - smoothstep(Mod.T_ESTELA + 0.4, Mod.T_ESTELA + 0.9, _ba._t)
	if capa == _ba._suelo:
		var paso: float = 5.0
		for i in int(_ba._largo * cab / paso):
			var u: float = float(i) * paso / _ba._largo
			for s in [-1.0, 1.0]:
				var p: Vector2 = _ba._o + _dir * _ba._largo * u + lat * _ba._ancho * 0.22 * s \
					+ _dir * (1.5 if (i % 2 == 0) == (s > 0.0) else 0.0)
				Mod._TCharcosBa._bola(capa, p, 2.6, Color(0.16, 0.12, 0.09, 0.55 * seca))
		return
	if capa != _ba._delante:
		return
	_ba.mordiscos_ba._estela(capa)
	for pd in _ba.charcos_ba._piedras:
		var tp: float = _ba._t - float(pd["u"]) * Mod.T_ESTELA
		if tp < 0.0 or tp > 0.45:
			continue
		var kv: float = tp / 0.45
		var base: Vector2 = _ba._o + _dir * _ba._largo * float(pd["u"]) + lat * _ba._ancho * 0.3 * float(pd["lado"])
		var p2: Vector2 = base + lat * float(pd["lado"]) * float(pd["v"]) * kv \
			- Vector2(0.0, float(pd["sube"]) * 4.0 * kv * (1.0 - kv) * K)
		var tam: float = float(pd["tam"])
		capa.draw_rect(Rect2(p2 - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(Mod._TCharcosBa.TIERRA, 1.0 - kv * kv * kv))


# LOS DOS PISOTONES: en cada uno, la mancha del golpe bajo el, grietas que se abren desde sus patas (las del
# martillo: raja negra que se afila con su labio claro, SueloRoto._trazo) y un anillo de polvo a ras.
func _pisoton(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var apaga: float = 1.0 - smoothstep(Mod.T_PISA_ENTRE + 0.6, Mod.T_PISA_ENTRE + 1.2, _ba._t)
	if capa == _ba._suelo:
		for k in 2:
			if _ba._t >= float(k) * Mod.T_PISA_ENTRE:
				Mod._TCharcosBa._bola(capa, _ba._o, _r * (0.35 + 0.1 * float(k)), Color(0.2, 0.16, 0.12, 0.3 * apaga))
		for g in _grietas:
			var tg: float = _ba._t - float(g["t0"])
			if tg < 0.0:
				continue
			var pts: PackedVector2Array = g["pts"]
			var n: int = clampi(int(ceil(float(pts.size()) * clampf(tg / Mod.T_GRIETA, 0.0, 1.0))), 0, pts.size())
			if n >= 2:
				_trazo_grieta(capa, pts, n, float(g["w0"]), float(g["w1"]), apaga)
		return
	if capa != _ba._delante:
		return
	for p in _ba.charcos_ba._puffs:
		var tk: float = _ba._t - float(p["k"]) * Mod.T_PISA_ENTRE
		if tk < 0.0 or tk > 0.6:
			continue
		var k2: float = tk / 0.6
		var rad: float = _r * float(p["u"]) * (0.3 + 0.7 * (1.0 - pow(1.0 - k2, 2.0)))
		var c: Vector2 = _ba._o + Vector2(cos(float(p["a"])), sin(float(p["a"]))) * rad - Vector2(0.0, float(p["sube"]) * k2 * K)
		var rr: float = _r * float(p["tam"]) * (0.6 + 0.8 * k2)
		Mod._TCharcosBa._bola(capa, c, rr * 1.2, Color(Mod.POLVO, 0.26 * (1.0 - k2)))
		Mod._TCharcosBa._bola(capa, c + Vector2(-rr * 0.2, -rr * 0.25), rr * 0.75, Color(POLVO_CLARO, 0.34 * (1.0 - k2)))


static func _trazo_grieta(ci: CanvasItem, pts: PackedVector2Array, n: int, w0: float, w1: float, a: float) -> void:
	var total: float = float(maxi(1, pts.size() - 1))
	for i in n - 1:
		var w: float = lerpf(w0, w1, float(i) / total)
		ci.draw_line(pts[i] + Vector2(0.6, 1.0), pts[i + 1] + Vector2(0.6, 1.0), Color(SueloRoto.LABIO, 0.35 * a), maxf(0.6, w * 0.5))
	for i in n - 1:
		var w2: float = lerpf(w0, w1, float(i) / total)
		ci.draw_line(pts[i], pts[i + 1], Color(SueloRoto.OSCURO, 0.95 * a), w2)


# ------------------------------------------------------------
#  EL TRENT
# ------------------------------------------------------------
# Una HOJA (un rombo verde con su nervio) o una ASTILLA (un palito claro), girada 'giro'.


# EL GOTERON DE SAVIA: llega por el aire desde el lado de quien lo escupe (en parabola), gotea por el camino y
# revienta al caer salpicando. El charco que se queda es otro nodo (CHARCO), que aparece justo cuando cae este.
func _savia(capa: Node2D) -> void:
	if _ba._t < 0.0 or capa != _ba._delante:
		return
	if _ba._t < Mod.T_SAVIA_CAE:
		var k: float = _ba._t / Mod.T_SAVIA_CAE
		var desde: Vector2 = _ba._o - _dir * 60.0
		var p: Vector2 = desde.lerp(_ba._o, k) - Vector2(0.0, 34.0 * sin(PI * k) + 18.0 * (1.0 - k))
		var antes: Vector2 = desde.lerp(_ba._o, maxf(k - 0.12, 0.0)) \
			- Vector2(0.0, 34.0 * sin(PI * maxf(k - 0.12, 0.0)) + 18.0 * (1.0 - maxf(k - 0.12, 0.0)))
		BarridoAire.cometa(capa, antes, p, 4.0, Color(Mod.SAVIA, 0.55))
		capa.draw_circle(p, 3.6, Mod._TCharcosBa.SAVIA_OSCURA)
		capa.draw_circle(p, 3.0, Mod.SAVIA)
		capa.draw_circle(p + Vector2(-0.9, -1.0), 1.1, Mod._TCharcosBa.SAVIA_CLARA)
		return
	# EL REVENTON: las gotas salen en corona y caen.
	var kv: float = clampf((_ba._t - Mod.T_SAVIA_CAE) / 0.45, 0.0, 1.0)
	for g in _ba.charcos_ba._piedras:
		var d := Vector2(cos(float(g["a"])), sin(float(g["a"])))
		var p2: Vector2 = _ba._o + d * float(g["v"]) * kv - Vector2(0.0, float(g["sube"]) * 4.0 * kv * (1.0 - kv) * K)
		capa.draw_circle(p2, float(g["tam"]), Color(Mod.SAVIA, 1.0 - kv * kv))


# LAS RAICES DE LA HABILIDAD: el suelo se agrieta donde van a salir, ASOMAN un poco y se vuelven a meter -- dos
# veces, cada una a su ritmo -- y en T_RAICES salen del todo, se quedan un momento y se hunden (las que agarran a
# alguien siguen en ATADO).
func _raices_suelo(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var apaga: float = 1.0 - smoothstep(Mod.T_RAICES + 0.5, Mod.T_RAICES + 0.9, _ba._t)
	if capa == _ba._suelo:
		for g in _grietas:
			var pts: PackedVector2Array = g["pts"]
			var n: int = clampi(int(ceil(float(pts.size()) * clampf(_ba._t / 0.15, 0.0, 1.0))), 0, pts.size())
			if n >= 2:
				_trazo_grieta(capa, pts, n, float(g["w0"]), float(g["w1"]), apaga)
		for rz in _ba.charcos_ba._raices:
			Mod._TCharcosBa._bola(capa, rz["p"], 3.5, Color(0.1, 0.07, 0.05, 0.6 * apaga))
		return
	if capa != _ba._delante:
		return
	for rz in _ba.charcos_ba._raices:
		var tr: float = _ba._t - float(rz["fase"])
		var alto: float = 0.0
		if tr < Mod.T_RAICES * 0.75:
			# ASOMAN Y SE METEN: dos veces, un tercio de su alto.
			alto = 0.35 * maxf(0.0, sin(PI * fposmod(tr, 0.3) / 0.22)) * (1.0 if fposmod(tr, 0.3) < 0.22 else 0.0)
		else:
			# SALEN DEL TODO (con un pelin de mas y vuelta), se quedan y se hunden.
			var ks: float = clampf((tr - Mod.T_RAICES * 0.75) / (Mod.T_RAICES * 0.25), 0.0, 1.0)
			alto = ks * (1.0 + 0.15 * sin(PI * ks))
			alto *= 1.0 - smoothstep(Mod.T_RAICES + 0.45, Mod.T_RAICES + 0.85, _ba._t)
		_raiz(capa, rz["p"], float(rz["h"]) * alto, float(rz["g"]), float(rz["curva"]), 1.0)
	# TIERRA que salta cuando salen del todo.
	var kt: float = clampf((_ba._t - Mod.T_RAICES * 0.75) / 0.4, 0.0, 1.0)
	if kt > 0.0 and kt < 1.0:
		for i in _ba.charcos_ba._raices.size():
			var base: Vector2 = _ba.charcos_ba._raices[i]["p"]
			for s in [-1.0, 1.0]:
				var p3: Vector2 = base + Vector2(s * 10.0 * kt, -12.0 * 4.0 * kt * (1.0 - kt) * K)
				capa.draw_rect(Rect2(p3 - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(Mod._TCharcosBa.TIERRA, 1.0 - kt))


# UNA RAIZ saliendo del suelo en 'base', de alto 'h': un cuerno de madera curvo que se afila hacia la punta. Filo
# de corteza oscura detras (un poco mas gorda) y una veta clara por un lado. 'curva' la tuerce a un lado.
func _raiz(ci: CanvasItem, base: Vector2, h: float, g: float, curva: float, alfa: float) -> void:
	if h < 1.0 or alfa <= 0.01:
		return
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var borde_i := PackedVector2Array()
	var borde_d := PackedVector2Array()
	var n: int = 7
	for i in n + 1:
		var s: float = float(i) / float(n)
		var c: Vector2 = base + Vector2(curva * sin(s * PI * 0.8) * h * 0.4, -h * s)
		var w: float = g * pow(1.0 - s, 0.8) + 0.35
		izq.append(c - Vector2(w, 0.0))
		der.append(c + Vector2(w, 0.0))
		borde_i.append(c - Vector2(w + 0.8, 0.0))
		borde_d.append(c + Vector2(w + 0.8, 0.0))
	_ba.mordiscos_ba._tira(ci, borde_i, borde_d, Color(CORTEZA, alfa))
	_ba.mordiscos_ba._tira(ci, izq, der, Color(MADERA, alfa))
	# La veta clara, por el lado de la curva.
	var veta_a := PackedVector2Array()
	var veta_b := PackedVector2Array()
	for i in n + 1:
		veta_a.append(izq[i].lerp(der[i], 0.55 if curva >= 0.0 else 0.2))
		veta_b.append(izq[i].lerp(der[i], 0.8 if curva >= 0.0 else 0.45))
	_ba.mordiscos_ba._tira(ci, veta_a, veta_b, Color(MADERA_CLARA, alfa * 0.8))


# EL RAMAZO: una RAIZ larga que brota del suelo delante de el, barre el cono de un lado al otro y vuelve (el Segar,
# BarridoAire.SIEGA) pegada al suelo, y se hunde (29/09: salen del suelo, no de el; la rama suelta tenia la base
# cortada en seco). Por donde pasa la punta salta tierra.
func _ramazo(capa: Node2D) -> void:
	if _ba.forma == null:
		return
	var mitad: float = deg_to_rad(_ba.forma.apertura * 0.5)
	var a0: float = _dir.angle() - mitad
	var a1: float = _dir.angle() + mitad
	var largo: float = _r * 0.95
	# DONDE ESTA LA PUNTA: sale hacia el borde de ida, barre, espera, vuelve, espera y se hunde.
	var t_sale: float = -Mod.T_RAMA - 0.12
	var t_vuelta: float = Mod.T_RAMA_ENTRE - Mod.T_RAMA
	var ang: float = a0
	var fuera: float = 1.0   # 0 = metida en el suelo, 1 = entera
	if _ba._t < -Mod.T_RAMA:
		fuera = clampf((_ba._t - t_sale) / 0.12, 0.0, 1.0)
	elif _ba._t < 0.0:
		ang = lerpf(a0, a1, 1.0 - pow(1.0 - (_ba._t + Mod.T_RAMA) / Mod.T_RAMA, 2.0))
	elif _ba._t < t_vuelta:
		ang = a1
	elif _ba._t < Mod.T_RAMA_ENTRE:
		ang = lerpf(a1, a0, 1.0 - pow(1.0 - (_ba._t - t_vuelta) / Mod.T_RAMA, 2.0))
	else:
		fuera = 1.0 - clampf((_ba._t - Mod.T_RAMA_ENTRE - 0.06) / 0.24, 0.0, 1.0)
	var hueco: float = clampf((_ba._t - t_sale) / 0.06, 0.0, 1.0) * (1.0 - clampf((_ba._t - Mod.T_RAMA_ENTRE - 0.3) / 0.25, 0.0, 1.0))
	if _ba._t < t_sale:
		return
	if capa == _ba._suelo:
		_ba.charcos_ba._agujero_atras(capa, _ba._o, 6.0, hueco)
		return
	if capa != _ba._delante:
		return
	# LA ESTELA tenue del barrido, a ras de suelo.
	for k in 2:
		var tk: float = _ba._t - float(k) * Mod.T_RAMA_ENTRE
		if tk < -Mod.T_RAMA or tk > 0.25:
			continue
		var b0: float = a0 if k == 0 else a1
		var b1: float = a1 if k == 0 else a0
		var u: float = clampf((tk + Mod.T_RAMA) / Mod.T_RAMA, 0.0, 1.0)
		var cabeza: float = lerpf(b0, b1, 1.0 - (1.0 - u) * (1.0 - u))
		var ido: float = clampf(tk / 0.25, 0.0, 1.0)
		Mod._TCharcosBa._media_luna(capa, _ba._o, lerpf(b0, cabeza, maxf(0.2 * u, ido)), cabeza, largo, _r * 0.4, MADERA_CLARA, MADERA,
			0.35 * (1.0 - ido), false)
	# LA RAIZ: de la boca del agujero a la punta, arqueada por encima del suelo.
	var punta: Vector2 = _ba._o + Vector2(cos(ang), sin(ang)) * largo * fuera
	var ctrl: Vector2 = _ba._o.lerp(punta, 0.45) - Vector2(0.0, _r * 0.3 * fuera)
	_latigo(capa, _ba._o, ctrl, punta, 5.0, 1.0)
	_ba.charcos_ba._agujero_labio(capa, _ba._o, 6.0, hueco)
	# LA TIERRA que salta donde pasa la punta, en cada pasada.
	for h in _hojas:
		var k2: int = int(h["k"])
		var tk2: float = _ba._t - float(k2) * Mod.T_RAMA_ENTRE
		var edad: float = tk2 - (-Mod.T_RAMA + Mod.T_RAMA * float(h["s"]))
		if edad < 0.0 or edad > 0.45:
			continue
		var b0h: float = a0 if k2 == 0 else a1
		var b1h: float = a1 if k2 == 0 else a0
		var a_h: float = lerpf(b0h, b1h, float(h["s"]))
		var sitio: Vector2 = _ba._o + Vector2(cos(a_h), sin(a_h)) * largo
		var tang := Vector2(-sin(a_h), cos(a_h)) * (1.0 if k2 == 0 else -1.0)
		var kv: float = edad / 0.45
		var p_h: Vector2 = sitio + tang * float(h["v"]) * edad * 0.8 - Vector2(0.0, 14.0 * 4.0 * kv * (1.0 - kv) * K)
		var tam: float = float(h["tam"])
		capa.draw_rect(Rect2(p_h - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(Mod._TCharcosBa.TIERRA, 1.0 - kv * kv))


# EL RAMALAZO (el basico): una raiz brota del suelo delante de la victima (del lado del trent), se alza, cae sobre
# ella de arriba abajo y se vuelve a hundir. Tierra al brotar y un destello al pegar.
func _latigazo_raiz(capa: Node2D) -> void:
	var eje2 := Vector2(_eje.x, _eje.y).normalized() if _eje.length_squared() > 0.001 else Vector2.RIGHT
	var pies: Vector2 = _ba._hasta + Vector2(0.0, _ba._largo * 0.45)
	var boca: Vector2 = pies - eje2 * _ba._ancho * 0.9 + eje2.orthogonal() * sin(_a_colmillo * 3.0) * _ba._ancho * 0.3
	var alto: float = _ba._largo * 1.25
	var t0: float = -_viaje
	var arriba: Vector2 = boca + Vector2(sin(_a_colmillo) * 4.0, -alto)
	var golpe: Vector2 = _ba._hasta + eje2 * _ba._ancho * 0.15
	var punta: Vector2
	var ctrl: Vector2
	if _ba._t < t0 + _viaje * 0.6:
		var e: float = clampf((_ba._t - t0) / (_viaje * 0.6), 0.0, 1.0)
		punta = boca.lerp(arriba, 1.0 - (1.0 - e) * (1.0 - e))
		ctrl = boca.lerp(punta, 0.5)
	elif _ba._t < 0.0:
		var sw: float = clampf((_ba._t - t0 - _viaje * 0.6) / (_viaje * 0.4), 0.0, 1.0)
		sw = sw * sw
		punta = arriba.lerp(golpe, sw)
		ctrl = boca + Vector2(0.0, -alto * 0.85) + eje2 * _ba._ancho * 0.3 * sw
	else:
		var hunde: float = clampf((_ba._t - 0.12) / 0.28, 0.0, 1.0)
		punta = golpe.lerp(boca, hunde)
		ctrl = (boca + Vector2(0.0, -alto * 0.85) + eje2 * _ba._ancho * 0.3).lerp(boca, hunde)
	var hueco: float = clampf((_ba._t - t0) / 0.05, 0.0, 1.0) * (1.0 - clampf((_ba._t - 0.4) / 0.15, 0.0, 1.0))
	if capa == _ba._brillo:
		if _ba._t >= 0.0 and _ba._t < 0.14:
			BarridoAire.destello(capa, golpe, _ba._tam * 0.7, Color(1.0, 0.96, 0.88, 0.8 * (1.0 - _ba._t / 0.14)), 0.3)
		return
	if capa != _ba._delante or _ba._t < t0:
		return
	_ba.charcos_ba._agujero_atras(capa, boca, 4.0, hueco)
	if _ba._t < 0.4:
		_latigo(capa, boca, ctrl, punta, 3.6, 1.0)
	_ba.charcos_ba._agujero_labio(capa, boca, 4.0, hueco)
	# LA TIERRA que salta al brotar.
	var kt: float = clampf((_ba._t - t0) / 0.4, 0.0, 1.0)
	if kt < 1.0:
		for h in _hojas:
			var p_h: Vector2 = boca + Vector2(float(h["vx"]) * 0.5 * kt, -float(h["sube"]) * 4.0 * kt * (1.0 - kt) * K)
			var tam: float = float(h["tam"])
			capa.draw_rect(Rect2(p_h - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(Mod._TCharcosBa.TIERRA, 1.0 - kt * kt))


# UNA RAIZ-LATIGO de 'base' a 'punta' por la curva de 'ctrl' (bezier): gorda en la base ('g') y afilada en la punta,
# con su corteza detras y una veta clara.
func _latigo(ci: CanvasItem, base: Vector2, ctrl: Vector2, punta: Vector2, g: float, alfa: float) -> void:
	if alfa <= 0.01 or base.distance_to(punta) < 1.0:
		return
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var bi := PackedVector2Array()
	var bd := PackedVector2Array()
	var vi := PackedVector2Array()
	var vd := PackedVector2Array()
	var pasos: int = 12
	for i in pasos + 1:
		var s: float = float(i) / float(pasos)
		var p: Vector2 = base.lerp(ctrl, s).lerp(ctrl.lerp(punta, s), s)
		var tg: Vector2 = ((ctrl - base) * (1.0 - s) + (punta - ctrl) * s)
		var n: Vector2 = tg.normalized().orthogonal() if tg.length_squared() > 0.0001 else Vector2.RIGHT
		var w: float = g * pow(1.0 - s, 0.75) + 0.5
		izq.append(p - n * w)
		der.append(p + n * w)
		bi.append(p - n * (w + 1.0))
		bd.append(p + n * (w + 1.0))
		vi.append(p - n * w * 0.1)
		vd.append(p + n * w * 0.45)
	_ba.mordiscos_ba._tira(ci, bi, bd, Color(CORTEZA, alfa))
	_ba.mordiscos_ba._tira(ci, izq, der, Color(MADERA, alfa))
	_ba.mordiscos_ba._tira(ci, vi, vd, Color(MADERA_CLARA, alfa * 0.8))
