# ============================================================
#  escudo_agua.gd  (class_name EscudoAgua)
#  EL ESCUDO DE AGUA DEL SET MAREA, VISIBLE (09/10/2026, su peticion: "como se ve visualmente el escudo de agua";
#  eligio "burbuja + barra"). Una BURBUJA de agua alrededor del cuerpo de quien lo lleva, con el agua del arrecife
#  (ProfundoAire: azul de mar, espuma blanca), toda rellena y con degradado, sin una sola raya:
#    - el agua honda va POR DETRAS del cuerpo y la membrana clara, el brillo y las burbujitas que suben, POR DELANTE;
#    - cuanto menos le queda, mas fina y transparente (y tiembla mas);
#    - cuando le pegan: una onda de espuma donde pega y la burbuja se sacude;
#    - cuando para un Lento o una Congelacion: destella entera (blanca) un momento;
#    - cuando se rompe: revienta en gotas que salen volando y caen, y una salpicadura en el suelo.
#  NO recibe avisos: MIRA el combatiente cada fotograma (lo que le queda, su maximo y los estados que ha parado). Asi vale
#  igual en quien lleva la pelea y en el ESPEJO, donde esos numeros llegan en la instantanea (combat_espejo, campo 11).
#  Lo monta y lo quita la pelea tactica (CombatTactico.pintar_escudos_agua), como hijo del cuerpo: le sigue solo.
# ============================================================
extends Node2D
class_name EscudoAgua

const K := 0.7071
const AGUA := Color(0.18, 0.55, 0.78)
const AGUA_CLARA := Color(0.5, 0.85, 1.0)
const AGUA_HONDA := Color(0.07, 0.28, 0.48)
const ESPUMA := Color(0.92, 0.98, 1.0)
# (13/11) LA JAULA DE FARADAY (el set de la aberracion; eligio "burbuja de nervios"): la MISMA burbuja, violeta, y en vez
# de las burbujitas que suben, NERVIOS cian que chispean por la membrana (el glifo del set hecho escudo). Hechos de
# PUNTOS de luz que se apagan y vuelven a salir por otro sitio, sin una raya (memoria efectos-sin-lineas).
const JAULA := Color(0.55, 0.28, 0.85)
const JAULA_CLARA := Color(0.80, 0.65, 1.0)
const JAULA_HONDA := Color(0.20, 0.07, 0.38)
const CHISPA := Color(0.75, 1.0, 1.0)
const NERVIOS := 5
const T_NERVIO := 0.22
const Z_DELANTE := 3700   # por encima de toda capa de muñeco (1024 + hasta ~2570) y dentro del tope de Godot (4096)
const HOLGURA := Vector2(8.0, 7.0)   # lo que la burbuja sobresale del dibujo del cuerpo, por cada lado
const LADOS := 48
const T_ONDA := 0.4
const T_SACUDIDA := 0.45
const T_DESTELLO := 0.45
const T_REVIENTA := 0.7
const GOTAS := 16
const BURBUJITAS := 6

var _c: Combatant
var _caja: Rect2              # el dibujo del cuerpo, en coordenadas del cuerpo (el padre)
var _detras: Node2D
var _delante: Node2D          # la mitad de ARRIBA de lo de delante (encima de todos los muñecos)
var _delante_bajo: Node2D     # la mitad de ABAJO (debajo de todos los muñecos; ver poner)
var _t: float = 0.0
var _visto: float = -1.0      # lo que tenia en el fotograma anterior
var _paradas: int = 0
var _ondas: Array = []        # {t, a}
var _sacudida: float = 0.0
var _destello: float = 0.0
var _rota: float = -1.0       # >= 0: reventando (segundos)
var _gotas: Array = []
var _burbujitas: Array = []
var _rng := RandomNumberGenerator.new()
var _z: Array = [-10, 30, false]
var _agua: Color = AGUA
var _agua_clara: Color = AGUA_CLARA
var _agua_honda: Color = AGUA_HONDA
var _espuma: Color = ESPUMA
var _jaula: bool = false
var _con_nervios: bool = false   # los nervios que chispean por la membrana (la Jaula y el escudo de RAYO del Manto)
# (11/12) EL ESCUDO DEL ELEMENTO de los Mantos (nodos_mantos, meta "escudo_manto" en el que lo lleva): la MISMA burbuja con
# su color. FUEGO: lava y ascuas que suben (las burbujitas); RAYO: amarillo con los nervios de chispa; AGUA: la de siempre.
const FUEGO := [Color(0.95, 0.42, 0.1), Color(1.0, 0.78, 0.3), Color(0.45, 0.1, 0.02), Color(1.0, 0.96, 0.7)]
const RAYO := [Color(0.95, 0.82, 0.2), Color(1.0, 0.98, 0.6), Color(0.35, 0.28, 0.05), Color(0.85, 0.97, 1.0)]
var _nervios: Array = []      # cada uno: {"p": [puntos en angulo/radio], "t": edad}


# La pone (o la deja si ya esta) en 'cuerpo' para 'c'. 'caja' = el dibujo del cuerpo en coordenadas del MUNDO.
# 'z_detras' / 'z_delante' = z ABSOLUTOS justo por debajo y por encima de TODAS las capas de los muñecos (09/10).
# Los personajes NO se ordenan entre si por la Y (todos sus muñecos van en el mismo rango de z y manda el orden del
# arbol), asi que la membrana se PARTE: la mitad de ARRIBA -la que pisa al que esta detras- va encima de todos, y la de
# ABAJO -la que pisa al que esta delante- debajo de todos, al ras del suelo. Como la membrana va por fuera del cuerpo,
# a quien la lleva apenas le tapa. (Primero con z relativos el compañero de detras salia encima; lo vio el.)
static func poner(cuerpo: Node2D, c: Combatant, caja: Rect2, z_detras: int = -10, z_delante: int = 30,
		absolutos: bool = false) -> EscudoAgua:
	var ya: EscudoAgua = de(cuerpo)
	if ya != null:
		ya._c = c
		return ya
	var e := EscudoAgua.new()
	e.name = "EscudoAgua"
	e._c = c
	e._caja = Rect2(caja.position - cuerpo.global_position, caja.size)
	e._rng.seed = hash(c.nombre)
	e._paradas = c.runa_agua_paradas
	e._z = [z_detras, z_delante, absolutos]
	cuerpo.add_child(e)
	CapaPixel.meter(e)   # en pixel art (memoria efectos-pixel-personajes)
	return e


static func de(cuerpo: Node2D) -> EscudoAgua:
	return CapaPixel.hijo_de(cuerpo, "EscudoAgua") as EscudoAgua if is_instance_valid(cuerpo) else null


static func quitar(cuerpo: Node2D) -> void:
	var e: EscudoAgua = de(cuerpo)
	if e != null:
		e.queue_free()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # la pelea tactica pausa el arbol
	_jaula = _c != null and _c.escudo_es_jaula()
	if _jaula:
		_agua = JAULA
		_agua_clara = JAULA_CLARA
		_agua_honda = JAULA_HONDA
		_espuma = CHISPA
	_con_nervios = _jaula
	# (12/12) su ELEMENTO, tambien en la pantalla del jugador (llega en la instantanea: volcado_red pone "escudo_elem").
	var el_e: int = preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(_c) if _c != null else -1
	if el_e in [Elementos.Elemento.FUEGO, Elementos.Elemento.RAYO] and not _jaula:
		var pal: Array = FUEGO if el_e == Elementos.Elemento.FUEGO else RAYO
		_agua = pal[0]
		_agua_clara = pal[1]
		_agua_honda = pal[2]
		_espuma = pal[3]
		_con_nervios = el_e == Elementos.Elemento.RAYO
	_detras = _capa(int(_z[0]))
	_delante_bajo = _capa(int(_z[0]))   # mismo z que el agua honda y despues en el arbol: encima de ella
	_delante = _capa(int(_z[1]))
	for i in GOTAS:
		_gotas.append({"a": TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / float(GOTAS),
			"v": _rng.randf_range(0.7, 1.25), "h": _rng.randf_range(0.6, 1.2), "r": _rng.randf_range(2.6, 4.2)})
	for i in BURBUJITAS:
		_burbujitas.append({"x": _rng.randf_range(-0.6, 0.6), "p": _rng.randf_range(1.6, 2.8),
			"d": _rng.randf_range(0.0, 3.0), "r": _rng.randf_range(1.1, 2.0)})


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = not bool(_z[2])
	n.z_index = z
	n.draw.connect(_pintar.bind(n))
	add_child(n)
	return n


func _process(delta: float) -> void:
	_t += delta
	if _c == null:
		queue_free()
		return
	var v: float = _c.agua_vista()   # lo que se ve: revienta cuando toca el golpe, no al resolverlo
	if _rota >= 0.0:
		_rota += delta
		if _rota >= T_REVIENTA:
			queue_free()
			return
	elif _visto > 0.0 and v <= 0.0:
		_rota = 0.0   # se acaba de romper
	elif _visto >= 0.0 and v < _visto - 0.01:
		# Le han pegado: una onda donde pega (por arriba y a los lados, que es donde se ve) y la sacudida.
		_ondas.append({"t": 0.0, "a": _rng.randf_range(PI * 1.05, PI * 1.95)})
		_sacudida = 1.0
	if _c.runa_agua_paradas > _paradas:
		_paradas = _c.runa_agua_paradas
		_destello = 1.0
	_visto = v
	for o in _ondas:
		o["t"] = float(o["t"]) + delta
	_ondas = _ondas.filter(func(o): return float(o["t"]) < T_ONDA)
	_sacudida = maxf(_sacudida - delta / T_SACUDIDA, 0.0)
	if _con_nervios:
		_tick_nervios(delta)
	_destello = maxf(_destello - delta / T_DESTELLO, 0.0)
	visible = v > 0.0 or _rota >= 0.0
	_detras.queue_redraw()
	_delante.queue_redraw()
	_delante_bajo.queue_redraw()


# Cuanto se nota el golpe en el angulo 'a' de la membrana (0..1): un abanico alrededor de donde pego que se abre y se
# apaga en T_ONDA.
func _golpe_en(a: float) -> float:
	var g: float = 0.0
	for o in _ondas:
		var u: float = float(o["t"]) / T_ONDA
		var d: float = absf(wrapf(a - float(o["a"]), -PI, PI))
		var ancho: float = lerpf(0.25, 0.8, u)
		g = maxf(g, (1.0 - u) * exp(-(d / ancho) * (d / ancho)))
	return g


# ¿Se pinta en esta capa lo que cae a la altura 'y'? La de arriba, lo que queda por encima del centro de la burbuja; la de
# abajo, el resto (ver poner).
func _mitad(capa: Node2D, y: float) -> bool:
	return (y < _centro().y) == (capa == _delante)


# Lo que le queda (0..1).
func _frac() -> float:
	return clampf(_c.agua_vista() / maxf(_c.runa_escudo_max, 0.001), 0.0, 1.0) if _c != null else 0.0


func _centro() -> Vector2:
	return _caja.get_center()


func _radios() -> Vector2:
	return _caja.size * 0.5 + HOLGURA


# El borde de la burbuja en el angulo 'a', con su temblor (mas cuanto menos le queda y al sacudirse).
func _borde(a: float, escala: float = 1.0) -> Vector2:
	var tiembla: float = 0.025 + 0.04 * (1.0 - _frac()) + 0.07 * _sacudida * sin(_t * 38.0)
	var r: float = 1.0 + tiembla * (sin(3.0 * a + _t * 2.1) * 0.6 + sin(5.0 * a - _t * 3.3) * 0.4) 		- 0.06 * _golpe_en(a)   # donde pega, la membrana se hunde un poco
	var R: Vector2 = _radios() * escala * r
	return _centro() + Vector2(cos(a) * R.x, sin(a) * R.y)


func _pintar(capa: Node2D) -> void:
	if _c == null:
		return
	if _rota >= 0.0:
		_reventar(capa)
		return
	var f: float = _frac()
	var k: float = 0.4 + 0.6 * f    # cuanto menos le queda, mas transparente
	var blanco: float = _destello
	if capa == _detras:
		# EL _agua HONDA por detras del cuerpo: casi transparente en el centro y mas densa hacia el borde.
		var c0: Vector2 = _centro()
		var col_c := Color(_agua.lerp(_espuma, blanco * 0.6), (0.08 + 0.25 * blanco) * k)
		var col_b := Color(_agua_honda.lerp(_espuma, blanco * 0.5), (0.30 + 0.3 * blanco) * k)
		for i in LADOS:
			var a0: float = TAU * float(i) / float(LADOS)
			var a1: float = TAU * float(i + 1) / float(LADOS)
			capa.draw_primitive(PackedVector2Array([c0, _borde(a0), _borde(a1)]),
				PackedColorArray([col_c, col_b, col_b]), PackedVector2Array())
		return
	# LA MEMBRANA por delante: una banda clara pegada al borde, que se difumina hacia dentro y hacia fuera (sin raya).
	# Mas gruesa con el escudo lleno; abajo algo mas densa (el agua pesa).
	var grosor: float = lerpf(0.06, 0.14, f)
	for i in LADOS:
		var a0: float = TAU * float(i) / float(LADOS)
		var a1: float = TAU * float(i + 1) / float(LADOS)
		var abajo: float = 0.5 + 0.5 * sin((a0 + a1) * 0.5)
		if not _mitad(capa, _borde((a0 + a1) * 0.5).y):
			continue
		var golpe: float = _golpe_en((a0 + a1) * 0.5)
		var col_m := Color(_agua_clara.lerp(_espuma, minf(blanco + golpe, 1.0)),
			minf((0.45 + 0.2 * abajo + 0.4 * blanco + 0.6 * golpe) * k, 1.0))
		var col_0 := Color(col_m, 0.0)
		var i0: Vector2 = _borde(a0, 1.0 - grosor)
		var i1: Vector2 = _borde(a1, 1.0 - grosor)
		var m0: Vector2 = _borde(a0, 1.0 - grosor * 0.25)
		var m1: Vector2 = _borde(a1, 1.0 - grosor * 0.25)
		var o0: Vector2 = _borde(a0, 1.0 + grosor * 0.2)
		var o1: Vector2 = _borde(a1, 1.0 + grosor * 0.2)
		capa.draw_primitive(PackedVector2Array([i0, m0, m1]), PackedColorArray([col_0, col_m, col_m]), PackedVector2Array())
		capa.draw_primitive(PackedVector2Array([i0, m1, i1]), PackedColorArray([col_0, col_m, col_0]), PackedVector2Array())
		capa.draw_primitive(PackedVector2Array([m0, o0, o1]), PackedColorArray([col_m, col_0, col_0]), PackedVector2Array())
		capa.draw_primitive(PackedVector2Array([m0, o1, m1]), PackedColorArray([col_m, col_0, col_m]), PackedVector2Array())
	# EL BRILLO de arriba a la izquierda (la luz en el agua) y uno chiquito abajo a la derecha.
	var R: Vector2 = _radios()
	var c: Vector2 = _centro()
	if capa == _delante:
		BarridoAire.brillo(capa, c + Vector2(-R.x * 0.42, -R.y * 0.58), R.x * 0.3, Color(_espuma, 0.45 * k))
		BarridoAire.brillo(capa, c + Vector2(-R.x * 0.46, -R.y * 0.62), R.x * 0.11, Color(_espuma, 0.9 * k))
	else:
		BarridoAire.brillo(capa, c + Vector2(R.x * 0.5, R.y * 0.55), R.x * 0.1, Color(_espuma, 0.4 * k))
	# LOS NERVIOS de la Jaula (en vez de burbujitas).
	if _con_nervios:
		_pintar_nervios(capa, k)
	# LAS BURBUJITAS que suben por dentro (solo la de agua).
	for b in (_burbujitas if not _con_nervios else []):
		var u: float = fmod(_t + float(b["d"]), float(b["p"])) / float(b["p"])
		var p := Vector2(c.x + float(b["x"]) * R.x * (0.9 - 0.3 * u) + sin(_t * 3.0 + float(b["d"])) * 1.5,
			lerpf(c.y + R.y * 0.7, c.y - R.y * 0.75, u))
		var vive: float = sin(PI * u)
		if not _mitad(capa, p.y):
			continue
		BarridoAire.brillo(capa, p, float(b["r"]) * 1.8, Color(_agua_clara, 0.35 * vive * k))
		BarridoAire.brillo(capa, p, float(b["r"]), Color(_espuma, 0.85 * vive * k))
	# DONDE LE HAN PEGADO: la propia membrana se ilumina y se hunde (ver _golpe_en) y suelta unas gotitas de espuma.
	for o in _ondas:
		var u2: float = float(o["t"]) / T_ONDA
		var a2: float = float(o["a"])
		for j in 3:
			var aj: float = a2 + (float(j) - 1.0) * 0.18
			var pj: Vector2 = _borde(aj)
			var fuera := (pj - c).normalized()
			if not _mitad(capa, pj.y):
				continue
			BarridoAire.brillo(capa, pj + fuera * 7.0 * u2 - Vector2(0.0, 5.0 * u2), 2.2 * (1.0 - u2), Color(_espuma, 1.0 - u2))
	# EL DESTELLO al parar un estado: una estrella de espuma arriba.
	if blanco > 0.0 and capa == _delante:
		BarridoAire.destello(capa, c + Vector2(0.0, -R.y * 0.85), 14.0 * blanco + 4.0, Color(_espuma, blanco), _t)


# SE ROMPE: la burbuja se hincha y se deshace en un momento, las gotas salen volando desde su borde y caen, y en el
# suelo queda una salpicadura que se seca.
func _reventar(capa: Node2D) -> void:
	var c: Vector2 = _centro()
	var R: Vector2 = _radios()
	var pies := Vector2(c.x, _caja.end.y)
	var u: float = _rota / T_REVIENTA
	if capa == _detras:
		# La salpicadura en el suelo (achatada: el suelo va a 45 grados).
		var s: float = clampf(_rota / 0.25, 0.0, 1.0)
		var seca: float = clampf((_rota - 0.25) / (T_REVIENTA - 0.25), 0.0, 1.0)
		capa.draw_set_transform(pies, 0.0, Vector2(1.0, K * 0.6))
		BarridoAire.brillo(capa, Vector2.ZERO, R.x * (0.8 + 0.6 * s), Color(_agua, 0.45 * (1.0 - seca)))
		BarridoAire.brillo(capa, Vector2.ZERO, R.x * (0.5 + 0.4 * s), Color(_agua_clara, 0.35 * (1.0 - seca)))
		capa.draw_set_transform(Vector2.ZERO)
		return
	# La burbuja que se hincha y se deshace (los primeros 0,15 s).
	var hincha: float = clampf(_rota / 0.15, 0.0, 1.0)
	if hincha < 1.0:
		var col := Color(_agua_clara, 0.55 * (1.0 - hincha))
		var col_0 := Color(col, 0.0)
		for i in LADOS:
			var a0: float = TAU * float(i) / float(LADOS)
			var a1: float = TAU * float(i + 1) / float(LADOS)
			var e: float = 1.0 + 0.25 * hincha
			if not _mitad(capa, _borde((a0 + a1) * 0.5, e).y):
				continue
			capa.draw_primitive(PackedVector2Array([_borde(a0, e * 0.88), _borde(a0, e), _borde(a1, e)]),
				PackedColorArray([col_0, col, col]), PackedVector2Array())
			capa.draw_primitive(PackedVector2Array([_borde(a0, e * 0.88), _borde(a1, e), _borde(a1, e * 0.88)]),
				PackedColorArray([col_0, col, col_0]), PackedVector2Array())
		if capa == _delante:
			BarridoAire.destello(capa, c, R.x * 0.9 * (1.0 - hincha) + 6.0, Color(_espuma, 1.0 - hincha), 0.4)
	# LAS GOTAS: salen del borde hacia fuera, suben un poco y caen, cada una con su estela.
	for g in _gotas:
		var a: float = float(g["a"])
		var vida: float = clampf(u * float(g["v"]) * 1.3, 0.0, 1.0)
		if vida >= 1.0:
			continue
		var sale: Vector2 = _borde(a)
		var fuera := Vector2(cos(a) * R.x, sin(a) * R.y).normalized()
		var lejos: float = 26.0 * float(g["v"]) * vida
		var alto: float = (sin(PI * minf(vida * 1.2, 1.0)) * 14.0 * float(g["h"]) - vida * vida * 22.0) * K
		var p: Vector2 = sale + fuera * lejos - Vector2(0.0, alto)
		var vida_a: float = maxf(vida - 0.07, 0.0)
		var alto_a: float = (sin(PI * minf(vida_a * 1.2, 1.0)) * 14.0 * float(g["h"]) - vida_a * vida_a * 22.0) * K
		var p_a: Vector2 = sale + fuera * 26.0 * float(g["v"]) * vida_a - Vector2(0.0, alto_a)
		var al: float = 1.0 - vida * 0.7
		if not _mitad(capa, p.y):
			continue
		BarridoAire.cometa(capa, p_a, p, float(g["r"]), Color(_agua_clara, 0.9 * al))
		BarridoAire.brillo(capa, p, float(g["r"]) * 0.6, Color(_espuma, al))


# LOS NERVIOS DE LA JAULA (13/11): cada uno nace en un punto del borde y se mete hacia dentro en zigzag, 4 tramos; vive
# T_NERVIO segundos (se enciende y se apaga) y sale otro en otro sitio. Se guardan en "angulo, fraccion del radio" para
# que sigan a la membrana cuando tiembla.
func _tick_nervios(delta: float) -> void:
	for n in _nervios:
		n["t"] = float(n["t"]) + delta
	_nervios = _nervios.filter(func(n): return float(n["t"]) < T_NERVIO * float(n["v"]))
	while _nervios.size() < int(ceil(float(NERVIOS) * (0.4 + 0.6 * _frac()))):
		var a: float = _rng.randf_range(0.0, TAU)
		var r: float = 1.0
		var pts: Array = [Vector2(a, r)]
		for _j in 4:
			a += _rng.randf_range(-0.45, 0.45)
			r -= _rng.randf_range(0.12, 0.22)
			pts.append(Vector2(a, r))
		_nervios.append({"p": pts, "t": _rng.randf_range(0.0, T_NERVIO * 0.5), "v": _rng.randf_range(0.7, 1.4)})


func _pintar_nervios(capa: Node2D, k: float) -> void:
	for n in _nervios:
		var u: float = float(n["t"]) / (T_NERVIO * float(n["v"]))
		var vive: float = sin(PI * clampf(u, 0.0, 1.0))
		var pts: Array = n["p"]
		for j in pts.size() - 1:
			var a: Vector2 = _borde(float(pts[j].x), float(pts[j].y))
			var b: Vector2 = _borde(float(pts[j + 1].x), float(pts[j + 1].y))
			if not _mitad(capa, (a.y + b.y) * 0.5):
				continue
			# PUNTOS de luz a lo largo del tramo (cada ~2 px), mas gordos en los quiebros: sin raya.
			var pasos: int = maxi(2, int(a.distance_to(b) / 2.0))
			for q in pasos:
				var pq: Vector2 = a.lerp(b, float(q) / float(pasos))
				BarridoAire.brillo(capa, pq, 1.6, Color(_espuma, 0.75 * vive * k))
			BarridoAire.brillo(capa, b, 2.6, Color(_agua_clara, 0.5 * vive * k))
