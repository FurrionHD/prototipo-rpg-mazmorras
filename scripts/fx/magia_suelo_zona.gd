# ============================================================
# EL SUELO QUE SE QUEDA DE LAS MAGIAS (10/12, a enseñar en lamina: tools/lamina_suelos_magia.gd). Lo deja
# scripts/ui/magia/suelo_magia.gd (Suelo en llamas de la Andanada, Aire cargado del Rayo, Charcos del Torrente) y lo pinta
# charcos_vista (estilos 16 fuego, 17 agua, 18 rayo). En un CIRCULO (cada bola, donde cae el rayo) o en la LINEA de la ola.
#   FUEGO: el suelo chamuscado con brasas, lenguas de llama que parpadean y chispas que suben.
#   AGUA: charcos con el borde claro y ondas que se abren de vez en cuando.
#   RAYO: un aro tenue y chispazos en zigzag que saltan entre dos puntos y se apagan; alguna mota.
# Pixel (CapaPixel), sin lineas finas. 'queda' (0..1, lo que le queda) la apaga poco a poco; secar() la quita.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

enum Tipo { FUEGO, AGUA, RAYO }

const T_ENCIENDE := 0.35
const T_SECA := 0.6
const FUEGO_OSCURO := Color(0.32, 0.08, 0.04)
const FUEGO_BRASA := Color(0.86, 0.3, 0.08)
const FUEGO_LLAMA := Color(1.0, 0.62, 0.18)
const FUEGO_CLARO := Color(1.0, 0.92, 0.6)
const AGUA_HONDA := Color(0.12, 0.28, 0.6)
const AGUA := Color(0.3, 0.6, 0.92)
const AGUA_CLARA := Color(0.82, 0.94, 1.0)
const RAYO_AZUL := Color(0.5, 0.8, 1.0)
const RAYO_BLANCO := Color(0.94, 0.98, 1.0)
const RAYO_AMARILLO := Color(1.0, 0.88, 0.3)

var tipo: int = Tipo.FUEGO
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
	var n: int = clampi(int(area / {Tipo.FUEGO: 380.0, Tipo.AGUA: 330.0, Tipo.RAYO: 520.0}[tipo]), 4, 40)
	var tams: Vector2 = Vector2(1.3, 2.0) if tipo == Tipo.AGUA else Vector2(0.7, 1.3)
	for i in n:
		_manchas.append({"p": _punto_dentro(0.8), "tam": _rng.randf_range(tams.x, tams.y), "fase": _rng.randf_range(0.0, TAU)})
	_suelo = _capa(SueloRoto.Z_SUELO + 2, false)
	_encima = _capa(Game.Z_ENCIMA_PERSONAJES + 80, tipo != Tipo.AGUA)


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


func secar() -> void:
	if _seca_t < 0.0:
		_seca_t = 0.0


func _process(delta: float) -> void:
	_t += delta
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
			_fuego(capa, a)
		Tipo.AGUA:
			_agua(capa, a)
		Tipo.RAYO:
			_rayo(capa, a)


# FUEGO: en el suelo, la mancha chamuscada y la brasa que late; encima, la lengua de llama y la chispa que sube.
func _fuego(capa: Node2D, a: float) -> void:
	for m in _manchas:
		var p: Vector2 = m["p"]
		var tam: float = float(m["tam"])
		var late: float = 0.6 + 0.4 * sin(_t * 5.0 + float(m["fase"]))
		if capa == _suelo:
			_cuadro(capa, p, 10.0 * tam, Color(FUEGO_OSCURO, 0.55 * a))
			_cuadro(capa, p + Vector2(1, 1), 5.0 * tam, Color(FUEGO_BRASA, 0.8 * a * late))
		else:
			var alto: float = (6.0 + 6.0 * late) * tam
			_cuadro(capa, p + Vector2(0, -alto * 0.35), 4.0 * tam, Color(FUEGO_LLAMA, 0.85 * a * late))
			_cuadro(capa, p + Vector2(0, -alto * 0.7), 2.0 * tam, Color(FUEGO_CLARO, 0.9 * a * late))
			var ciclo: float = fmod(_t * 0.8 + float(m["fase"]), 1.0)
			_cuadro(capa, p + Vector2(sin(ciclo * 6.0) * 2.0, -alto - 14.0 * ciclo), 2.0, Color(FUEGO_CLARO, a * (1.0 - ciclo)))


# AGUA: los charcos se juntan en una lamina de agua (manchas solapadas, pintadas OPACAS por pasadas: el borde hondo, el
# agua, el brillo de arriba) y la capa entera lleva la transparencia, asi lo solapado no sale mas oscuro. Alguna onda.
func _agua(capa: Node2D, a: float) -> void:
	if capa != _suelo:
		return
	capa.modulate.a = 0.7 * a
	for pasada in 3:
		for m in _manchas:
			var p: Vector2 = m["p"]
			var tam: float = float(m["tam"])
			var w: float = 14.0 * tam
			var h: float = 7.0 * tam
			match pasada:
				0:
					for k in 3:
						var ww: float = w * [1.0, 0.8, 0.55][k]
						var hh: float = h * [0.6, 0.85, 1.0][k]
						capa.draw_rect(Rect2((p - Vector2(ww, hh) * 0.5).round(), Vector2(ww, hh)), AGUA_HONDA)
				1:
					capa.draw_rect(Rect2((p - Vector2(w * 0.72, h * 0.6) * 0.5).round(), Vector2(w * 0.72, h * 0.6)), AGUA)
				2:
					capa.draw_rect(Rect2((p + Vector2(-w * 0.25, -h * 0.3)).round(), Vector2(w * 0.3, 2.0)), AGUA_CLARA)
					var ciclo: float = fmod(_t * 0.5 + float(m["fase"]) / TAU, 1.0)
					if ciclo < 0.5:
						var r: float = 2.0 + 10.0 * ciclo * 2.0
						for k in 8:
							var ang: float = TAU * float(k) / 8.0
							_cuadro(capa, p + Vector2(cos(ang) * r, sin(ang) * r * 0.5), 1.5, AGUA_CLARA)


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
					_cuadro(capa, antes.lerp(sig, float(s) / 4.0), 3.0, Color(RAYO_BLANCO if s % 2 == 0 else RAYO_AMARILLO, a * luz))
				antes = sig
		var mota: float = fmod(_t * 0.7 + float(m["fase"]), 1.0)
		_cuadro(capa, p + Vector2(0, -10.0 * mota), 2.0, Color(RAYO_AZUL, a * (1.0 - mota) * 0.8))
