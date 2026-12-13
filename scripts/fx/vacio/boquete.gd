# ============================================================
#  boquete.gd -- EL SUELO ROTO DE UN GOLPE DE VACIO (13/12, el jefe: "los que fragmentan el suelo, mas como la grieta que dejan las Fauces
#  en el suelo"). Es la misma grieta (eclipse_suelo_roto.gd), pero de un golpe: sin manos ni gusanos ni linea, revienta desde donde
#  cae el arma, las grietas salen lejos, se queda un momento y se cierra. Sin class_name: por preload.
# ============================================================
extends "res://scripts/fx/magia_mayor/eclipse_suelo_roto.gd"

const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const T_RAJA := 0.07       # las grietas salen antes que el boquete
const T_HUNDE := 0.16
const T_JUNTA := 0.28

var espera: float = 0.0
var queda: float = 0.55
var _saltan: Array = []


static func reventar(padre: Node, centro: Vector2, radio: float, semilla: int, espera_: float, ritmo_: float = 1.0) -> Node2D:
	if padre == null:
		return null
	var s = load("res://scripts/fx/vacio/boquete.gd").new()
	s.position = centro
	s.r = radio * 0.62        # el hueco; hasta el borde de la huella llegan las grietas
	s.espera = espera_
	s.ritmo = ritmo_
	s._rng.seed = semilla * 57 + 11
	padre.add_child(s)
	s._montar()
	return s


func _montar() -> void:
	super._montar()
	if r < 60.0:              # (a este tamaño, pixel fino: si no, las ramas son manchas)
		_capa.queue_free()
		_capa = Node2D.new()
		add_child(_capa)
		_capa.draw.connect(_pintar)
		CapaPixel.meter(_capa)
	_manos = []
	for i in _linea.size():
		_linea[i] = _dir(i) * 0.06
	for rad in _radiales:
		for c in ["pts", "fork"]:
			for j in (rad[c] as Array).size():
				rad[c][j] = (rad[c][j] as Vector2) * 1.75
	if r < 40.0:              # pequeño: la mitad de grietas y de estrellas, que se lean
		_radiales = _radiales.filter(func(x): return int(x["i"]) % 4 == 0 or int(x["i"]) % 6 == 0)
	_estrellas = _estrellas.slice(0, clampi(int(r * 0.5), 7, 50))
	for tz in _trozos:
		tz["tam"] = float(tz["tam"]) * clampf(r / 90.0, 0.4, 1.0)
	for i in 12:
		_saltan.append({"a": _rng.randf_range(0.0, TAU), "v": _rng.randf_range(0.5, 1.25), "g": _rng.randf_range(0.0, TAU), "w": _rng.randf_range(-8.0, 8.0),
			"l": _rng.randf_range(2.5, 5.0) * clampf(r / 45.0, 0.6, 1.3), "alto": _rng.randf_range(8.0, 22.0)})


func _process(delta: float) -> void:
	_t += delta * ritmo
	var t: float = _t - espera
	_carga = clampf(t / T_RAJA, 0.0, 1.0) * (1.0 - clampf((t - T_RAJA - T_HUNDE - queda - T_JUNTA * 0.6) / 0.16, 0.0, 1.0))
	if t > T_RAJA + T_HUNDE + queda + T_JUNTA + 0.1:
		queue_free()
		return
	_capa.queue_redraw()


func abierta() -> float:
	var t: float = _t - espera - T_RAJA * 0.5
	if t <= 0.0:
		return 0.0
	var ap: float = 1.0 - pow(1.0 - clampf(t / T_HUNDE, 0.0, 1.0), 3.0)
	return ap * (1.0 - smoothstep(0.0, 1.0, clampf((t - T_HUNDE - queda) / T_JUNTA, 0.0, 1.0)))


func _pintar() -> void:
	super._pintar()
	var t: float = _t - espera - 0.04
	if t < 0.0 or t > 0.5:
		return
	var k: float = t / 0.5
	for e in _saltan:
		var d: Vector2 = _en(Vector2.from_angle(e["a"]) * (0.4 + float(e["v"]) * (1.0 - pow(1.0 - k, 2.0))))
		Rota.esquirla(_capa, d - Vector2(0, float(e["alto"]) * sin(PI * k)), float(e["g"]) + float(e["w"]) * t, float(e["l"]) * (1.0 - 0.5 * k), k)
