# ============================================================
# EL ESCUDO DE LUZ sobre un cuerpo (nodo de la Luz restauradora, 06/12; a PROBAR: si no le gusta, el aura de siempre).
# Lo que sobra de la cura se queda como escudo (hasta el 30 % de su vida). Se ve:
#   - UN HALO sobre la cabeza: un anillo relleno de luz blanca dorada que flota y late.
#   - DOS ALAS DE LUZ plegadas a la espalda: plumas rellenas en abanico, mas claras en la punta.
#   - AL PARAR UN GOLPE (golpe): destello y unas plumas que se desprenden y caen.
#   - AL ACABARSE (romper): las alas se deshacen en plumas y el halo se apaga.
# 'fuerza' (0..1, lo que queda del escudo) encoge las alas. Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const LUZ := Color(1.0, 0.96, 0.84)          # blanco dorado: el del tramo de la barra
const LUZ_DORADA := Color(1.0, 0.84, 0.42)
const T_ROMPE := 0.7
const _TSuj = preload("res://scripts/fx/sujecion.gd")   # (13/12) va enganchado a la cabeza y a la espalda: se mueve con cada gesto

var cuerpo: Rect2 = Rect2(-7, -30, 14, 30)  # el dibujo entero del cuerpo, en local (pies en y = 0)
var fuerza: float = 1.0
var _t: float = 0.0
var _rompe_t: float = -1.0
var _plumas: Array = []                      # las que caen: {"p", "v", "t", "giro"}
var _destello: float = 0.0
var _rng := RandomNumberGenerator.new()
var _detras: Node2D = null
var _delante: Node2D = null
var _c: Combatant = null      # en la pelea: el que lo lleva (se sigue su escudo, como la burbuja del agua)
var _visto: float = -1.0
var _suj := _TSuj.new()
var _z: Array = []            # [z detras, z delante] absolutos (los de las capas del muñeco); vacio = relativos


static func poner(padre: Node, caja: Rect2, semilla: int = 1) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/escudo_luz.gd").new()
	e.cuerpo = caja
	e._rng.seed = hash(semilla)
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	return e


# EN LA PELEA (vista_grupo.pintar_escudos_agua): sobre el cuerpo de 'c', siguiendo su escudo (agua_vista: lo que se ve,
# que baja cuando aterriza el golpe). 'caja' = su dibujo entero en el mundo. Si ya lo lleva, lo deja.
static func seguir(cuerpo: Node2D, c: Combatant, caja: Rect2, z_detras: int = -1, z_delante: int = -1) -> Node2D:
	var ya = de(cuerpo)
	if ya != null and ya._rompe_t < 0.0:
		ya._c = c
		return ya
	if ya != null:
		ya.name = "EscudoLuzRoto"   # el que se esta deshaciendo sigue a lo suyo; el nuevo, aparte
	var e = load("res://scripts/fx/escudo_luz.gd").new()
	e.name = "EscudoLuz"
	e._c = c
	e.cuerpo = Rect2(caja.position - cuerpo.global_position, caja.size)
	e._rng.seed = hash(c.nombre)
	if z_detras >= 0:
		e._z = [z_detras, z_delante]
	cuerpo.add_child(e)
	CapaPixel.meter(e, true)
	return e


static func de(cuerpo: Node2D) -> Node2D:
	return CapaPixel.hijo_de(cuerpo, "EscudoLuz") as Node2D if is_instance_valid(cuerpo) else null


static func quitar(cuerpo: Node2D) -> void:
	var e = de(cuerpo)
	if e != null:
		e.queue_free()


# (12/12) sigue siendo un escudo de luz: el de la Luz restauradora o cualquiera de luz (el del Manto aureo, que antes
# se rompia nada mas salir porque solo miraba escudo_luz). El de sombra (escudo_sombra.gd) lo cambia.
func _sigue_siendo() -> bool:
	return _c.escudo_luz or preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(_c) == Elementos.Elemento.LUZ


var aditiva: bool = true   # la luz suma; la sombra (escudo_sombra.gd) se pinta normal


func _ready() -> void:
	_detras = _capa(-1, aditiva)     # las alas, detras del cuerpo
	_delante = _capa(1, aditiva)     # el halo y las plumas que caen, delante
	if not _z.is_empty():
		for par in [[_detras, int(_z[0])], [_delante, int(_z[1])]]:
			(par[0] as Node2D).z_as_relative = false
			(par[0] as Node2D).z_index = par[1]


func _capa(z: int, aditiva: bool) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	if aditiva:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	add_child(n)
	n.draw.connect(_dibujar.bind(n))
	return n


# Para un golpe: destello y 3 plumas que se desprenden de las alas.
func golpe() -> void:
	_destello = 1.0
	for i in 3:
		_soltar_pluma(_rng.randf() < 0.5)


func romper() -> void:
	if _rompe_t >= 0.0:
		return
	_rompe_t = 0.0
	for i in 10:
		_soltar_pluma(i % 2 == 0)


# (12/12, el jefe: "salen de las puntas de las alas hacia fuera y caen lentamente ondulando hacia el suelo")
const VIDA_PLUMA := 2.6
func _soltar_pluma(izq: bool) -> void:
	var lado: float = -1.0 if izq else 1.0
	var i: int = _rng.randi_range(0, 2)   # de las puntas de las plumas largas
	var punta: Vector2 = _punta_ala(lado, i)
	lado = _ala_de(lado)["s"]
	_plumas.append({"p": punta, "v": Vector2(lado * _rng.randf_range(14.0, 26.0), _rng.randf_range(-14.0, -4.0)),
		"t": 0.0, "giro": _rng.randf_range(-0.5, 0.5), "fase": _rng.randf_range(0.0, TAU),
		"suelo": cuerpo.end.y + _rng.randf_range(-2.0, 3.0), "lado": lado})


func _punta_ala(lado: float, i: int) -> Vector2:
	var d: Dictionary = _ala_de(lado)
	var ang: float = deg_to_rad(-60.0 + 22.0 * float(i)) + 0.06 * sin(_t * 1.8) * float(i) + float(d["ang"])
	var dv := Vector2(cos(ang) * float(d["s"]), sin(ang) + 0.35).normalized()
	var largo: float = cuerpo.size.y * 0.75 * (0.55 + 0.45 * fuerza) * (1.0 - 0.13 * float(i)) * float(d["esc"])
	return _suj.espalda((d["h"] as Vector2) + Vector2(float(d["s"]) * 1.5, float(i) * 1.2) + dv * largo, 1.0)


# DE DONDE SALE CADA ALA (13/12), con el cuerpo quieto: una a cada lado; de perfil, las dos hacia atras (la de lejos, mas corta y
# mas alta), que si no una le salia por el pecho. {h: hombro, s: hacia que lado, esc, ang}
func _ala_de(lado: float) -> Dictionary:
	var y: float = cuerpo.position.y + cuerpo.size.y * 0.28
	var mx: float = _suj.mira(Vector2.DOWN).x
	if absf(mx) > 0.9:
		var lejos: bool = lado > 0.0
		return {"h": Vector2(cuerpo.get_center().x - signf(mx) * (cuerpo.size.x * 0.18 - (3.0 if lejos else 0.0)), y - (2.0 if lejos else 0.0)),
			"s": -signf(mx), "esc": 0.82 if lejos else 1.0, "ang": -0.3 if lejos else 0.0}
	if _suj.de_espaldas():   # se le ve la espalda: nacen de ella, junto al centro y por debajo de la nuca
		return {"h": Vector2(cuerpo.get_center().x + lado * cuerpo.size.x * 0.1 - signf(mx) * 2.0, cuerpo.position.y + cuerpo.size.y * 0.55), "s": lado, "esc": 1.0, "ang": -0.12}
	return {"h": Vector2(cuerpo.get_center().x + lado * cuerpo.size.x * 0.3, y), "s": lado, "esc": 1.0, "ang": 0.0}


func _process(delta: float) -> void:
	_t += delta
	if _suj.seguir(self, delta):
		cuerpo = _suj.anc["caja"]
	if _c != null and _rompe_t < 0.0:
		var v: float = _c.agua_vista()
		fuerza = clampf(v / maxf(_c.runa_escudo_max, 0.001), 0.0, 1.0)
		if (_visto > 0.0 and v <= 0.0) or not _sigue_siendo() or not _c.is_alive():
			romper()
		elif _visto >= 0.0 and v < _visto - 0.01:
			golpe()
		_visto = v
	_destello = maxf(0.0, _destello - delta * 4.0)
	for p in _plumas:
		p["t"] = float(p["t"]) + delta
		var v: Vector2 = p["v"]
		v.x = move_toward(v.x, 0.0, 22.0 * delta)          # el empujon de salir se frena
		v.y = move_toward(v.y, 11.0, 26.0 * delta)          # y cae despacio, como una pluma
		p["v"] = v
		var pos: Vector2 = p["p"]
		if pos.y < float(p["suelo"]):
			var vaiven: float = sin(float(p["t"]) * 3.2 + float(p["fase"]))   # ondula de lado a lado
			pos += (v + Vector2(vaiven * 16.0, -absf(vaiven) * 4.0)) * delta
			p["giro"] = vaiven * 0.9                                           # y se mece al ondular
			p["p"] = Vector2(pos.x, minf(pos.y, float(p["suelo"])))
	_plumas = _plumas.filter(func(p): return float(p["t"]) < VIDA_PLUMA)
	if _rompe_t >= 0.0:
		_rompe_t += delta
		if _rompe_t > T_ROMPE and _plumas.is_empty():
			queue_free()
			return
	_detras.queue_redraw()
	_delante.queue_redraw()


func _dibujar(capa: Node2D) -> void:
	var vida: float = 1.0 - clampf(_rompe_t / 0.25, 0.0, 1.0) if _rompe_t >= 0.0 else 1.0
	# (13/12) de espaldas, las alas van por DELANTE: le salen de la espalda, que es lo que se ve
	if (capa == _delante) == _suj.de_espaldas() and vida > 0.0:
		_ala(capa, 1.0, vida)
		_ala(capa, -1.0, vida)
	if capa == _detras:
		return
	if vida > 0.0:
		_halo(capa, vida)
	for p in _plumas:
		var tt: float = float(p["t"])
		_pluma(capa, p["p"], float(p["giro"]), clampf((VIDA_PLUMA - tt) / 0.6, 0.0, 1.0) * clampf(tt / 0.12, 0.0, 1.0), 4.0)
	if _destello > 0.0:
		BarridoAire.brillo(capa, cuerpo.get_center(), cuerpo.size.y * 0.7, Color(LUZ, 0.55 * _destello))


# EL HALO: un anillo relleno (banda), aplastado, flotando sobre la cabeza y latiendo.
func _halo(capa: Node2D, vida: float) -> void:
	var c: Vector2 = _suj.cabeza(Vector2(cuerpo.get_center().x, cuerpo.position.y - 5.0 + sin(_t * 2.2) * 1.0), true)
	var r: float = maxf(4.0, cuerpo.size.x * 0.45)
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	var n: int = 20
	var a: float = (0.75 + 0.25 * sin(_t * 3.0)) * vida
	for i in n + 1:
		var ang: float = TAU * float(i) / float(n)
		var dv := Vector2(cos(ang), sin(ang) * 0.35).rotated(_suj.giro())
		pv.append_array([c + dv * r * 1.25, c + dv * r * 0.8])
		pc.append_array([Color(LUZ, 0.0), Color(LUZ, a)])
	for i in n:
		var k: int = i * 2
		pi.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi, pv, pc)


# UN ALA plegada a la espalda: 5 plumas en abanico desde el hombro, hacia abajo y afuera, la de arriba la mas larga.
func _ala(capa: Node2D, lado: float, vida: float) -> void:
	var d: Dictionary = _ala_de(lado)
	var hombro: Vector2 = d["h"]
	lado = d["s"]
	var abre: float = 0.06 * sin(_t * 1.8)   # respiran
	var largo0: float = cuerpo.size.y * 0.75 * (0.55 + 0.45 * fuerza) * vida * float(d["esc"])
	for i in 5:
		var ang: float = deg_to_rad(-60.0 + 22.0 * float(i)) + abre * float(i) + float(d["ang"])
		var dv := Vector2(cos(ang) * lado, sin(ang) + 0.35)
		dv = dv.normalized()
		var largo: float = largo0 * (1.0 - 0.13 * float(i))
		var base: Vector2 = hombro + Vector2(lado * 1.5, float(i) * 1.2)
		var punta: Vector2 = base + dv * largo
		var ancho: float = 2.6 - 0.25 * float(i)
		var lado_v: Vector2 = dv.orthogonal() * ancho
		var medio: Vector2 = base + dv * largo * 0.55
		var pv := PackedVector2Array([_suj.espalda(base), _suj.espalda(medio + lado_v, 0.4), _suj.espalda(punta, 1.0), _suj.espalda(medio - lado_v, 0.4)])
		var pc := PackedColorArray([Color(LUZ_DORADA, 0.25 * vida), Color(LUZ, 0.55 * vida), Color(LUZ, 0.95 * vida),
			Color(LUZ, 0.55 * vida)])
		RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pv, pc)


func _pluma(capa: Node2D, p: Vector2, giro: float, a: float, largo: float) -> void:
	# pluma dorada tumbada (cae de lado), con el canon claro en medio
	var dv := Vector2(cos(giro), sin(giro)) * largo
	var lado := dv.orthogonal().normalized() * 1.6
	Poligono.relleno(capa, PackedVector2Array([p - dv, p + lado - dv * 0.2, p + dv, p - lado - dv * 0.2]), Color(LUZ_DORADA, 0.95 * a))
	Poligono.relleno(capa, PackedVector2Array([p - dv * 0.9, p + lado * 0.35, p + dv * 0.8, p - lado * 0.35]), Color(LUZ, 0.9 * a))
