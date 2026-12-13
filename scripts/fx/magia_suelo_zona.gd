# ============================================================
# EL SUELO QUE SE QUEDA DE LAS MAGIAS (10/12, aprobados en bucle: tools/lamina_suelos_magia.gd). Lo deja
# scripts/ui/magia/suelo_magia.gd (Suelo en llamas de la Andanada, Aire cargado del Rayo, Charcos del Torrente) y lo pinta
# charcos_vista (estilos 16 fuego, 17 agua, 18 rayo). En un CIRCULO (cada bola, donde cae el rayo) o en la LINEA de la ola.
#   FUEGO y AGUA: los dibuja magia_suelo_dibujos.gd (el fuego rastrero y el charco, elegidos por el jefe en bucle).
#   RAYO: un aro tenue y chispazos en zigzag que saltan entre dos puntos y se apagan; alguna mota.
# Pixel (CapaPixel), sin lineas finas. 'queda' (0..1, lo que le queda) la apaga poco a poco; secar() la quita.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

enum Tipo { FUEGO, AGUA, RAYO, FUERZA, QUEBRANTO, CLARIDAD, SOMBRAS, OBSIDIANA, VAPOR }   # (13/12) los del Shock termico   # (11/12) los campos de los Filos epicos   # (10/12) FUERZA y QUEBRANTO: los campos de Fortaleza y Debilidad

const T_ENCIENDE := 0.35
const T_SECA := 0.6
const RAYO_AZUL := Color(0.5, 0.8, 1.0)
const RAYO_BLANCO := Color(0.94, 0.98, 1.0)
const RAYO_AMARILLO := Color(1.0, 0.88, 0.3)

var tipo: int = Tipo.FUEGO
# (10/12) UN CAMPO (los de las raras: campo_dibujos.gd): lleva borde que se ve y, si carga, sus marcas; QUEBRANTO, sus puas.
var campo: bool = false
var cargas: int = 0
var cargas_max: int = 0
var puas_t: float = -1.0
const _TCampo = preload("res://scripts/fx/campo_dibujos.gd")
const _TEpicos = preload("res://scripts/fx/campo_dibujos_epicos.gd")
var _v: Dictionary = {}           # lo que guarda el dibujo del fuego o del agua (sus charcos)
const _TShock = preload("res://scripts/fx/suelo_shock_dibujos.gd")   # (13/12) la obsidiana y el vapor del Shock termico
const _TDib = preload("res://scripts/fx/magia_suelo_dibujos.gd")   # (10/12) el fuego rastrero y el charco, elegidos por el jefe
var queda: float = 1.0
var _f = null                     # la forma (CombatFormas.Forma: circulo o linea)
var _t: float = 0.0
var _seca_t: float = -1.0
var _manchas: Array = []          # [{p, tam, fase}]
var _rng := RandomNumberGenerator.new()
var _suelo: Node2D = null
var _encima: Node2D = null


static func crear(padre: Node, f, t: int, semilla: int) -> Node2D:
	if padre == null or f == null:
		return null
	var e = load("res://scripts/fx/magia_suelo_zona.gd").new()
	e._f = f
	e.tipo = t
	e._rng.seed = hash(semilla)
	e.z_as_relative = false
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)
	return e


func _ready() -> void:
	var area: float = _area()
	var n: int = clampi(int(area / {Tipo.FUEGO: 380.0, Tipo.AGUA: 330.0, Tipo.RAYO: 520.0, Tipo.FUERZA: 260.0,
		Tipo.QUEBRANTO: 600.0, Tipo.CLARIDAD: 300.0, Tipo.SOMBRAS: 520.0, Tipo.OBSIDIANA: 300.0, Tipo.VAPOR: 260.0}[tipo]), 4, 40)
	var tams: Vector2 = Vector2(1.3, 2.0) if tipo == Tipo.AGUA else Vector2(0.7, 1.3)
	for i in n:
		_manchas.append({"p": _punto_dentro(0.8), "tam": _rng.randf_range(tams.x, tams.y), "fase": _rng.randf_range(0.0, TAU)})
	_suelo = _capa(SueloRoto.Z_SUELO + 2, false)
	_encima = _capa(Game.Z_ENCIMA_PERSONAJES + 80, tipo != Tipo.AGUA and tipo != Tipo.SOMBRAS and tipo != Tipo.OBSIDIANA and tipo != Tipo.VAPOR)


func _capa(z: int, aditiva: bool) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	if aditiva:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	add_child(n)
	n.draw.connect(_dibujar.bind(n))
	return n


# Las PUAS del campo de quebranto: salen del suelo y vuelven a meterse.
func puas() -> void:
	puas_t = 0.0


func secar() -> void:
	if _seca_t < 0.0:
		_seca_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	if puas_t >= 0.0:
		puas_t += delta
		if puas_t > _TCampo.T_PUAS:
			puas_t = -1.0
	if _seca_t >= 0.0:
		_seca_t += delta
		if _seca_t > T_SECA + 0.1:
			queue_free()
			return
	_suelo.queue_redraw()
	_encima.queue_redraw()


# --- la forma ---
func _es_linea() -> bool:
	return _f.tipo == CombatFormas.Tipo.LINEA


func _area() -> float:
	if _es_linea():
		return float(_f.largo) * float(_f.ancho)
	return PI * float(_f.radio) * float(_f.radio)


# Un punto al azar dentro (a 'dentro' del borde, en proporcion).
func _punto_dentro(dentro: float) -> Vector2:
	if _es_linea():
		var dir: Vector2 = (_f.dir as Vector2).normalized()
		var lat := Vector2(-dir.y, dir.x)
		return _f.origen + dir * _rng.randf_range(0.05, 0.95) * float(_f.largo) \
			+ lat * _rng.randf_range(-0.5, 0.5) * float(_f.ancho) * dentro
	var a: float = _rng.randf_range(0.0, TAU)
	return _f.centro + Vector2(cos(a), sin(a)) * float(_f.radio) * dentro * sqrt(_rng.randf())


func _cuadro(capa: Node2D, p: Vector2, lado: float, c: Color) -> void:
	capa.draw_rect(Rect2((p - Vector2(lado, lado) * 0.5).round(), Vector2(lado, lado)), c)


# --- el dibujo ---
func _dibujar(capa: Node2D) -> void:
	var sale: float = clampf(_t / T_ENCIENDE, 0.0, 1.0)
	var apaga: float = 1.0 - clampf(_seca_t / T_SECA, 0.0, 1.0) if _seca_t >= 0.0 else 1.0
	var a: float = sale * apaga * (0.55 + 0.45 * clampf(queda, 0.0, 1.0))
	if a <= 0.01:
		return
	match tipo:
		Tipo.FUEGO:
			_TDib.fuego(self, capa, a)
		Tipo.AGUA:
			_TDib.agua(self, capa, a)
		Tipo.RAYO:
			_rayo(capa, a)
		Tipo.FUERZA:
			_TCampo.fuerza(self, capa, a)
		Tipo.QUEBRANTO:
			_TCampo.quebranto(self, capa, a)
		Tipo.CLARIDAD:
			_TEpicos.claridad(self, capa, a)
		Tipo.SOMBRAS:
			_TEpicos.sombras(self, capa, a)
		Tipo.OBSIDIANA:
			_TShock.obsidiana(self, capa, a)
		Tipo.VAPOR:
			_TShock.vapor(self, capa, a)
	if campo:
		if capa == _suelo:
			_TCampo.borde(self, capa, a, tipo)
		else:
			_TCampo.cargas(self, capa, a, tipo)


# RAYO: el aro tenue del borde (en el suelo) y, encima, el chispazo que salta entre dos puntos cada poco y alguna mota.
func _rayo(capa: Node2D, a: float) -> void:
	if capa == _suelo:
		if not _es_linea():
			var r: float = float(_f.radio)
			for k in 28:
				var ang: float = TAU * float(k) / 28.0 + _t * 0.6
				_cuadro(capa, _f.centro + Vector2(cos(ang), sin(ang)) * r, 2.0, Color(RAYO_AZUL, 0.45 * a))
		return
	for i in _manchas.size():
		var m: Dictionary = _manchas[i]
		var ciclo: float = fmod(_t * 3.0 + float(m["fase"]), 1.0)
		var p: Vector2 = m["p"]
		if ciclo < 0.32:
			var q: Vector2 = _manchas[(i + 1) % _manchas.size()]["p"]
			var luz: float = 1.0 - ciclo / 0.32
			var tramos: int = 4
			var antes: Vector2 = p
			for k in range(1, tramos + 1):
				var u: float = float(k) / float(tramos)
				var sig: Vector2 = p.lerp(q, u) + (Vector2(0, -6.0) if k % 2 == 1 else Vector2(0, 4.0)) * (1.0 if k < tramos else 0.0)
				for s in 4:
					# (10/12, el jefe: lo que va POR ENCIMA de los bichos, mas sutil) fino y medio transparente
					_cuadro(capa, antes.lerp(sig, float(s) / 4.0), 2.0, Color(RAYO_BLANCO if s % 2 == 0 else RAYO_AMARILLO, 0.55 * a * luz))
				antes = sig
		var mota: float = fmod(_t * 0.7 + float(m["fase"]), 1.0)
		_cuadro(capa, p + Vector2(0, -10.0 * mota), 2.0, Color(RAYO_AZUL, a * (1.0 - mota) * 0.8))
