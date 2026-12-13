# ============================================================
#  eclipse_abismo.gd -- EL ECLIPSE NUEVO (13/12; memoria arboles-magia-eclipse). El camino de la version 3 que eligio el jefe
#  1 MIENTRAS RECITA: la BRECHA del cielo y su gemela del SUELO crecen frase a frase (eclipse_brecha.gd, eclipse_suelo_roto.gd).
#  2 AL LANZAR: manos que las abren; SIN MEJORAS, el GUSANO del abismo sale de la del cielo, cae sobre todos, los muerde y se
#    mete en la del suelo. CON ENGENDROS: varias grietas pequeñas en el cielo y de cada una gusanitos (el mismo dibujo a
#    escala, eclipse_engendros.gd) que van a por los enemigos desde todas las direcciones.
#  3 la brecha del suelo se cierra con un latido en el centro.
#  EN LA PELEA (13/12): es el suelo MAGIA_ECLIPSE (SueloRoto._lanzar_tipo -> desde_suelo), que viaja delante de sus golpes. La
#    forma trae en 'apertura' ENGENDROS (+1) y SE_QUEDAN (+2) y en 'puntos' a quien muerde cada engendro, en orden
#    (nodos_fauces.gd). Las grietas, las del recitado si las hay (eclipse_grietas.gd). Un gusanito suelto (Hambre, o el que salta
#    del suelo): salto().
#  Colores del hechizo (violeta, azul y negro; nada de naranja ni claros). Pixel grueso (CapaPixel). Lo enseña
#  tools/lamina_eclipse.tscn. (La corona, la marea, el ojo con garras y la luz dorada de la 1a pasada, FUERA: "ya no cuadran".)
# ============================================================
extends Node2D

const Mod = preload("res://scripts/fx/magia_mayor.gd")
const En = preload("res://scripts/fx/magia_mayor/eclipse_engendros.gd")
const Gu = preload("res://scripts/fx/magia_mayor/eclipse_gusano.gd")

const _TGrietas = preload("res://scripts/fx/magia_mayor/eclipse_grietas.gd")
const ENGENDROS := 1   # en la apertura de su forma
const SE_QUEDAN := 2

const NEGRO := Color(0.03, 0.01, 0.06)
const NOCHE := Color(0.09, 0.03, 0.17)
const CARNE := Color(0.34, 0.2, 0.62)
const SOMBRA := Color(0.14, 0.07, 0.3)   # el lado de la sombra del gusano   # el cuerpo de los engendros: se distingue de la marea
# (13/12, el jefe: las referencias son de forma; los colores, los DEL HECHIZO: blanco, amarillo, morado, azul y negro)
const LILA := Color(0.74, 0.56, 1.0)
const AZUL_VIVO := Color(0.42, 0.52, 1.0)
const AZUL := Color(0.3, 0.3, 0.95)
const VIOLETA := Color(0.5, 0.22, 0.88)
const BLANCO := Color(1.0, 1.0, 1.0)
const ORO := Color(1.0, 0.82, 0.3)
const AMBAR := Color(1.0, 0.66, 0.22)
const CLARO := Color(1.0, 0.97, 0.78)

const T_CORONA := 0.45       # la corona se enciende
const T_MAREA := 0.75        # la marea llega al centro
const T_OJO := 0.95          # se abre el ojo
const T_VUELO := 1.6         # el gusano, de fuera a la boca del ojo
const T_MUERDE := 0.06       # (13/12) la boca se cierra MIENTRAS CAE ("se frena muy feo") y al llegar, el GOLPE: se queda clavado
                             # un instante apretando ("no hay fotograma de impacto de las mandibulas")
const T_HUNDE := 0.7         # lo que tarda en meterse entero
const T_CIERRA := 0.3        # el ojo se cierra en un punto
const T_LUZ := 0.95
const T_VA := 0.55

const LARGO_GUSANO := 0.7    # lo que ocupa su cuerpo en el camino (0..1)

var engendros: bool = false
var se_quedan: bool = false   # al acabar no se cierran: las coge eclipse_queda.gd
var _solo: bool = false       # un gusanito suelto, sin grietas (salto)
var _ritmo: float = 1.0
var _empezado: bool = false
var _fin: float = 0.0
var c := Vector2.ZERO
var r: float = 140.0
var blancos: Array = []
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _suelo: Node2D
var _aire: Node2D
var _lado: float = 1.0
var _gusanos: Array = []   # cada uno: camino (p0..p3), tiempos y tamaño (el grande, o los engendros)
var _gs: Dictionary = {}   # el que se esta dibujando
var _trozos: Array = []    # [gusano (eclipse_gusano), k, nodo]: cada trozo de cada gusano, ordenado por su profundidad
var _t_cierra_cielo: float = 0.0
var _brechas: Array = []
var _recitado: bool = false   # la grieta vino del recitado (el suelo ya esta rajado en parte)
var _brecha_suelo: Node2D   # su gemela tumbada en el suelo: por ella entra el gusano
var _suelo_cerrado: bool = false
var _brecha_cerrada: bool = false


# 'brechas' = las grietas que ya abrio el recitado (crear_brechas); vacio = se crean aqui, ya enteras
static func lanzar(padre: Node, con_engendros: bool, centro: Vector2, radio: float, pies: Array, semilla: int, brechas: Array = []) -> Node2D:
	var e = load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").new()
	e._brechas = brechas.duplicate()
	e._recitado = not brechas.is_empty()
	e.engendros = con_engendros
	e.c = centro
	e.r = radio
	e.blancos = pies
	e._rng.seed = semilla
	padre.add_child(e)
	e._montar()
	return e


# EN LA PELEA: el suelo del hechizo, en cada pantalla.
static func desde_suelo(padre: Node, f: CombatFormas.Forma, semilla: int, espera: float) -> Node2D:
	var reg: Dictionary = _TGrietas.coger(f.centro)
	var marcas: int = roundi(f.apertura)
	var e = load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").new()
	e._ritmo = maxf(BarridoAire.ritmo, 0.05)
	e._t = -espera * e._ritmo
	e.engendros = (marcas & ENGENDROS) != 0
	e.se_quedan = (marcas & SE_QUEDAN) != 0
	e._brechas = (reg.get("brechas", []) as Array).duplicate()
	e._recitado = not e._brechas.is_empty()
	e.c = f.centro
	e.r = f.radio
	e.blancos = f.puntos.duplicate()
	e._rng.seed = int(reg["semilla"]) if e._recitado else semilla
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	e._montar()
	return e


# UN GUSANITO SUELTO que sale de 'de', salta y muerde en 'a' a los 'vuelo' segundos: el del Hambre (sale del que ha caido) y el
# que salta de la grieta del suelo que se queda.
static func salto(padre: Node, de: Vector2, a: Vector2, semilla: int, vuelo: float, ritmo: float, radio: float = 140.0) -> Node2D:
	var e = load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").new()
	e._ritmo = maxf(ritmo, 0.05)
	e._solo = true
	e.engendros = true   # (su mordisco, el pequeño)
	e.c = a
	e.r = radio
	e._rng.seed = semilla
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	var lado: float = signf(a.x - de.x) if absf(a.x - de.x) > 1.0 else 1.0
	e._gusanos = [{"p0": de, "p1": de + Vector2(lado * 6.0, -radio * 0.7), "p2": a + Vector2(-lado * 4.0, -radio * 0.75), "p3": a,
		"t0": 0.0, "vuelo": maxf(vuelo, 0.1), "muerde": En.MUERDE, "hunde": En.HUNDE, "rr": radio * En.ESC}]
	padre.add_child(e)
	e._montar()
	return e


# CUANDO CAE el primer mordisco (los de los engendros van detras, cada ESCALONA: paso_golpes).
static func t_golpe(f: CombatFormas.Forma) -> float:
	return T_OJO + (En.VUELO if (roundi(f.apertura) & ENGENDROS) != 0 else T_VUELO)


static func paso_golpes() -> float:
	return En.ESCALONA


# LOS GUSANITOS DEL HAMBRE, tras los mordiscos: cada uno espera a que el suyo haya caido (CombatFX.arrancar_cola). Devuelve lo que
# se alarga la accion.
const T_HAMBRE := 0.5

static func pausas(cola: Array, gusanito: int) -> float:
	var n: int = 0
	for ev in cola:
		if int(ev.get("estilo", -1)) == gusanito and float(ev.get("retraso_suelo", -1.0)) >= 0.0:
			n += 1
			ev["t"] = float(ev["t"]) + T_HAMBRE * float(n)
	return T_HAMBRE * float(n)


# el lado por el que sale el gusano: lo decide la semilla (la grieta del recitado se pone ahi antes de lanzar)
static func lado_de(semilla: int) -> float:
	var g := RandomNumberGenerator.new()
	g.seed = semilla
	return -1.0 if g.randf() < 0.5 else 1.0


# LA BRECHA (13/12, el jefe: "que se abra por unas manos una brecha"): en el aire, arriba y a un lado del circulo
static func sitio_brecha(centro: Vector2, radio: float, lado: float) -> Vector2:
	return centro + Vector2(-1.5 * lado, -0.55) * radio


static func alto_brecha(radio: float) -> float:
	return radio * 1.15


# LAS GRIETAS del hechizo (las del recitado, o las de lanzar sin el): la del gusano, o las pequeñas de los engendros; la
# primera lleva la gemela del suelo
static func crear_brechas(padre: Node, con_engendros: bool, centro: Vector2, radio: float, semilla: int) -> Array:
	var Br = load("res://scripts/fx/magia_mayor/eclipse_brecha.gd")
	if not con_engendros:
		var lado: float = lado_de(semilla)
		return [Br.crear(padre, sitio_brecha(centro, radio, lado), alto_brecha(radio), lado, semilla, centro, radio)]
	var out: Array = []
	for g in En.sitios(centro, radio, semilla):
		out.append(Br.crear(padre, g["sitio"], g["alto"], g["lado"], semilla + out.size(), centro if out.is_empty() else Vector2.INF, radio, 4))
	return out


static func t_total() -> float:
	return t_luz() + T_LUZ + T_VA


static func t_come() -> float:   # el MORDISCO del gusano: cierra la boca sobre todos (los golpes de oscuridad)
	return T_OJO + T_VUELO


static func t_luz() -> float:
	return T_OJO + T_VUELO + T_MUERDE + T_HUNDE + T_CIERRA


func _montar() -> void:
	_lado = -1.0 if _rng.randf() < 0.5 else 1.0
	_suelo = _capa(SueloRoto.Z_SUELO)
	_aire = _capa(Mod.Z_RAYOS_TORMENTA)
	_brechas = _brechas.filter(func(b): return is_instance_valid(b))
	_fin = t_total()
	if _solo:
		_fin = float(_gusanos[0]["vuelo"]) + En.HUNDE + 0.8
		_montar_trozos()
		return
	if _brechas.is_empty():   # sin recitado: se abren aqui, ya enteras
		_brechas = crear_brechas(get_parent(), engendros, c, r, _rng.seed)
		for b in _brechas:
			b.entera()
	if engendros:
		_gusanos = En.gusanos(c, r, blancos, En.sitios(c, r, _rng.seed), _rng.seed, T_OJO)
		_t_cierra_cielo = En.t_ultimo_mordisco(T_OJO) - En.VUELO * 0.18
	else:
		_gusanos = [{"p0": sitio_brecha(c, r, _lado), "p1": c + Vector2(-0.7 * _lado, -2.7) * r, "p2": c + Vector2(0.25 * _lado, -2.4) * r,
			"p3": c, "t0": T_OJO, "vuelo": T_VUELO, "muerde": T_MUERDE, "hunde": T_HUNDE, "rr": r}]
		_t_cierra_cielo = T_OJO + T_VUELO * 0.82   # cuando ha salido la cola
	_montar_trozos()


# Se abren todas a la vez: por las del cielo salen y por la del suelo entran.
func _abrir() -> void:
	_empezado = true
	for b in _brechas:
		if not is_instance_valid(b):
			continue
		b.ritmo = _ritmo
		b.abrir()
		if b.gemela != null and is_instance_valid(b.gemela):
			_brecha_suelo = b.gemela
			_brecha_suelo.ritmo = _ritmo
			_brecha_suelo.abrir()


# LOS TROZOS de cada gusano, cada uno en su nodo (se ordenan solos en _ordenar)
func _montar_trozos() -> void:
	for w in _gusanos:
		w["hondo0"] = (w["p0"] as Vector2).y if _solo else c.y - r * 0.95   # sus brechas estan al fondo, detras del circulo
		var g = Gu.new(w, r)
		for k in Gu.TROZOS:
			var n := Node2D.new()
			n.z_as_relative = false
			n.z_index = Mod.Z_RAYOS_TORMENTA - 60
			add_child(n)
			n.draw.connect(g.pintar_trozo.bind(n, k))
			CapaPixel.meter(n, true)
			_trozos.append([g, k, n])


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	add_child(n)
	n.draw.connect(_pintar.bind(n))
	CapaPixel.meter(n, true)
	return n


func _process(delta: float) -> void:
	_t += delta * _ritmo
	if _t > _fin + 0.1:
		queue_free()
		return
	if not _empezado and _t >= 0.0:
		_abrir()
	_suelo.queue_redraw()
	_aire.queue_redraw()
	_ordenar()
	# cuando han salido las colas, sueltan y las del cielo se cierran
	if _solo:
		return
	if se_quedan:
		if not _suelo_cerrado and _t > t_luz():   # (Las grietas no se cierran) se las queda la zona
			_suelo_cerrado = true
			_TGrietas.dejar(c, _brechas)
		return
	if not _brecha_cerrada and _t > _t_cierra_cielo:
		_brecha_cerrada = true
		for b in _brechas:
			if is_instance_valid(b):
				b.cerrar()
	if not _suelo_cerrado and _t > t_luz() - T_CIERRA and _brecha_suelo != null and is_instance_valid(_brecha_suelo):
		_suelo_cerrado = true
		_brecha_suelo.cerrar()


func _k(desde: float, dura: float) -> float:
	return clampf((_t - desde) / dura, 0.0, 1.0)


# ============================================================ PIEZAS
static func _poli(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3 or col.a <= 0.0 or Geometry2D.triangulate_polygon(pts).is_empty():
		return
	ci.draw_colored_polygon(pts, col)


static func _ovalo(ci: CanvasItem, p: Vector2, rr: Vector2, col: Color) -> void:
	if rr.x < 0.8 or rr.y < 0.8:
		return
	var pts := PackedVector2Array()
	for i in 28:
		var a: float = TAU * float(i) / 28.0
		pts.append(p + Vector2(cos(a) * rr.x, sin(a) * rr.y))
	_poli(ci, pts, col)


static func _anillo(ci: CanvasItem, p: Vector2, rr: float, ancho: float, col: Color) -> void:
	if rr > 0.5 and col.a > 0.0 and ancho > 0.0:
		ci.draw_arc(p, rr, 0.0, TAU, 56, col, ancho)


func _pintar(capa: Node2D) -> void:
	if capa == _suelo:
		if _solo or se_quedan:
			return
		_suelo_rajado(capa, 0.0)   # (13/12, el jefe) sin sombra del gusano: se salia de la grieta y no hace falta
		return
	for w in _gusanos:
		_gs = w
		# (13/12, el jefe: "tapa al gusano") el mordisco, detras de el
		var tb: float = float(w["t0"]) + float(w["vuelo"])
		if engendros:
			_impacto(capa, w["p3"] - Vector2(0, 8), (_t - tb) / 0.75, 1.5)
		else:
			_impacto(capa, c, (_t - tb) / 0.85, r / 26.0)


# ------------------------------------------------------------ EL SUELO
# el final del suelo del gusano: al cerrarse la brecha del suelo, un latido en el centro
func _suelo_rajado(ci: CanvasItem, _luz: float) -> void:
	var fin: float = _k(t_luz() - 0.1, 0.4)
	if fin > 0.0 and fin < 1.0:
		_anillo(ci, c, 6.0 + 40.0 * fin, 4.0 * (1.0 - fin), AZUL_VIVO)
		_anillo(ci, c, 4.0 + 24.0 * fin, 3.0 * (1.0 - fin), VIOLETA)


# ------------------------------------------------------------ LOS GUSANOS (eclipse_gusano.gd): cada trozo en su sitio
# (13/12, el jefe: "que mantengan bien las distancias: los de delante delante y los de atras atras; un gusano puede estar por
# delante de unos y por detras de otros"). Los efectos en pixel van en dos lienzos (CapaPixel): uno DEBAJO de todos los cuerpos
# y otro ENCIMA. Asi que cada trozo que pisa a un cuerpo que esta mas cerca que el (mas abajo en el suelo) baja al de debajo;
# los demas, al de encima. Y dentro de cada lienzo, del fondo hacia delante.
func _ordenar() -> void:
	var cuerpos: Array = []   # [caja, profundidad]
	for n in get_tree().get_nodes_in_group(&"enemy"):
		if n is Node2D and (n as Node2D).is_visible_in_tree():
			var cj: Rect2 = Cuerpos.caja_de(n)
			cuerpos.append([Rect2(to_local(cj.position), cj.size), to_local(cj.get_center()).y])
	for n in get_tree().get_nodes_in_group(&"munecos_jugador"):
		if n is Node2D and (n as Node2D).is_visible_in_tree() and (n as Node2D).get_canvas_layer_node() == null:
			var pies: Vector2 = to_local((n as Node2D).global_position) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
			cuerpos.append([Rect2(pies - Vector2(14, 60), Vector2(28, 62)), pies.y])
	var vivos: Array = []
	for t in _trozos:
		var g = t[0]
		if t[1] == 0:
			g.calcular(_t)
		var nodo: Node2D = t[2]
		nodo.visible = g.vivo
		if not g.vivo:
			continue
		var tr: Vector2i = g.trozo(t[1])
		var hondo: float = g.hondura(tr.x if t[1] == 0 else (tr.x + tr.y) / 2)
		var caja: Rect2 = g.caja(t[1])
		var detras: bool = false
		for cu in cuerpos:
			if hondo < float(cu[1]) and caja.intersects(cu[0]):
				detras = true
				break
		vivos.append([hondo, detras, nodo])
	vivos.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var grueso: bool = CapaPixel.grueso_magia > 1
	for i in vivos.size():
		var nodo: Node2D = vivos[i][2]
		if vivos[i][1]:
			nodo.z_index = SueloRoto.Z_SUELO + 3 + i
			nodo.visibility_layer = CapaPixel.BIT_SUELO_G if grueso else CapaPixel.BIT_SUELO
		else:
			nodo.z_index = Mod.Z_RAYOS_TORMENTA - 60 + i
			nodo.visibility_layer = CapaPixel.BIT_AIRE_G if grueso else CapaPixel.BIT_AIRE
		nodo.queue_redraw()


func _impacto(ci: CanvasItem, p: Vector2, k: float, esc: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var va: float = 1.0 - k
	var sale: float = 1.0 - pow(1.0 - k, 3.0)
	if k < 0.14:   # el fogonazo
		_ovalo(ci, p, Vector2.ONE * 9.0 * esc * (0.6 + k * 3.0), Color(BLANCO, 1.0 - k / 0.14))
	# la onda negra con su filo
	# (13/12, el jefe: "un circulo que se sale de la grieta, queda raro") la del gusano grande va aplastada como el suelo (3/4) y
	# no pasa del borde de la grieta
	var grande: bool = esc >= 2.0
	var ro: float = 30.0 * esc * sale * (0.68 if grande else 1.0)
	if grande:
		ci.draw_set_transform(p, 0.0, Vector2(1.0, 0.72))
	var pc: Vector2 = Vector2.ZERO if grande else p
	ci.draw_arc(pc, ro, 0.0, TAU, 48, Color(NEGRO, 0.85 * va), (9.0 * esc * va + 2.0) * (0.6 if grande else 1.0))
	_anillo(ci, pc, ro + 4.5 * esc * va * (0.5 if grande else 1.0), 2.5, Color(LILA, va))
	_anillo(ci, pc, ro * 0.6, 2.0, Color(BLANCO, va * 0.8))
	if grande:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# las esquirlas
	for i in 12:
		var a: float = TAU * float(i) / 12.0 + float(i % 3) * 0.21 + esc
		var dd := Vector2(cos(a), sin(a))
		var lt := Vector2(-dd.y, dd.x)
		var q: Vector2 = p + dd * (8.0 + 30.0 * sale) * esc * (0.7 + 0.3 * float(i % 2))
		var largo: float = (9.0 + 5.0 * float(i % 3)) * esc * va
		var esq := PackedVector2Array([q - dd * largo, q + lt * 2.2 * esc * va, q + dd * largo * 0.5, q - lt * 2.2 * esc * va])
		_poli(ci, esq, NEGRO)
		ci.draw_polyline(esq + PackedVector2Array([esq[0]]), LILA, 1.5)
	for i in 10:   # las chispas doradas
		var a2: float = TAU * float(i) / 10.0 + 0.4
		var q2: Vector2 = p + Vector2(cos(a2), sin(a2)) * (14.0 + 40.0 * sale) * esc
		ci.draw_rect(Rect2(q2 - Vector2.ONE, Vector2(2, 2) * (1.0 + esc * 0.3)), Color(ORO if i % 2 else CLARO, va))
	# la huella del mordisco: dos arcos de dientes blancos que se juntan
	var cierra: float = clampf(k / 0.12, 0.0, 1.0)
	var ed: float = minf(esc, 1.8)                  # los dientes, a su tamaño; la fila, tan ancha como el golpe
	var n: int = 6 if esc < 2.0 else 14
	for fila in [-1.0, 1.0]:
		for i in n:
			var x: float = (float(i) - float(n - 1) * 0.5) * 5.0 * ed * (esc / ed if esc >= 2.0 else 1.0) * (0.45 if esc >= 2.0 else 1.0)
			var y: float = float(fila) * (14.0 * esc * (1.0 - cierra) + 2.0 * ed) + absf(x) * 0.2 * float(fila)
			var b: Vector2 = p + Vector2(x, y)
			var lg: float = 6.0 * ed * (1.0 if i % 2 == 0 else 0.7)
			_poli(ci, PackedVector2Array([b + Vector2(-1.6 * ed, 0), b + Vector2(1.6 * ed, 0), b + Vector2(0, -float(fila) * lg)]), Color(BLANCO, minf(1.0, va * 1.6)))
