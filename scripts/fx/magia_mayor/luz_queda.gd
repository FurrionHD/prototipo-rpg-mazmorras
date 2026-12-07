# ============================================================
# LA LUZ QUE SE QUEDA (nodo de la Luz restauradora, 06/12; dibujo inventado, a enseñar). Cuando la onda de la Luz llega al
# borde, el circulo dorado NO se apaga: se queda en el suelo, tenue, con el borde mas claro, latiendo despacio, con petalos
# de luz muy suaves que giran y alguna mota que sube. Quien de los tuyos EMPIECE su turno dentro recibe su cura: le sube
# una columnita de luz desde los pies (pulso). Al acabarse (secar) se apaga del borde hacia el centro.
# Sin class_name: se usa por preload. Un Node2D por zona, con su capa de suelo y la de encima de los cuerpos.
# ============================================================
extends Node2D

const LUZ_DORADA := Color(1.0, 0.84, 0.42)
const LUZ_BLANCA := Color(1.0, 0.98, 0.9)
const K := 0.7071                 # el aplastado del suelo (como el resto de efectos)
const T_ENCIENDE := 0.5           # lo que tarda en quedarse (tras la onda)
const T_SECA := 0.8               # lo que tarda en apagarse del borde al centro
const T_PULSO := 0.9              # la columnita de quien se cura dentro

var _c: Vector2 = Vector2.ZERO
var _radio: float = 100.0
var _t: float = 0.0
var _seca_t: float = -1.0
var _pulsos: Array = []           # [{"p": pies, "t": edad}]
var _motas: Array = []
var _rng := RandomNumberGenerator.new()
var _suelo: Node2D = null
var _encima: Node2D = null


# 'espera': lo que tarda en quedarse (en la pelea, a que la onda de la Luz llegue al borde; en la lamina, 0).
const ESPERA_ONDA := 0.9

static func crear(padre: Node, centro: Vector2, radio: float, semilla: int, espera: float = ESPERA_ONDA) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/magia_mayor/luz_queda.gd").new()
	e._c = centro
	e._radio = maxf(radio, 12.0)
	e._rng.seed = hash(semilla)
	e._t = -espera
	e.z_as_relative = false
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en los lienzos gruesos de las magias
	return e


func _ready() -> void:
	for i in 24:
		_motas.append({"a": _rng.randf_range(0.0, TAU), "d": sqrt(_rng.randf()) * 0.85, "t0": _rng.randf_range(0.0, 2.4),
			"sube": _rng.randf_range(14.0, 26.0), "tam": _rng.randf_range(2.0, 3.2)})
	_suelo = _capa(SueloRoto.Z_SUELO + 2, false)   # como el suelo de la Luz (capa normal)
	_encima = _capa(Game.Z_ENCIMA_PERSONAJES + 80, true)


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


# Alguien de los tuyos empieza su turno dentro y se cura: su columnita de luz.
func pulso(pies: Vector2) -> void:
	_pulsos.append({"p": pies, "t": 0.0})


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
	for p in _pulsos:
		p["t"] = float(p["t"]) + delta
	_pulsos = _pulsos.filter(func(p): return float(p["t"]) < T_PULSO)
	_suelo.queue_redraw()
	_encima.queue_redraw()


func _en(a: float, d: float) -> Vector2:
	return _c + Vector2(cos(a), sin(a)) * _radio * d   # circulo, como el anillo de la onda


func _dibujar(capa: Node2D) -> void:
	if _t < 0.0:
		return
	var sale: float = clampf(_t / T_ENCIENDE, 0.0, 1.0)
	# se apaga DEL BORDE AL CENTRO: lo que queda encendido es lo que esta por dentro de 'hasta'
	var hasta: float = 1.0 - clampf(_seca_t / T_SECA, 0.0, 1.0) if _seca_t >= 0.0 else 1.0
	var late: float = 0.88 + 0.12 * sin(_t * 2.4)
	if capa == _suelo:
		_disco(capa, sale, hasta, late)
	else:
		_motas_de(capa, sale, hasta)
		for p in _pulsos:
			_columna(capa, p["p"], float(p["t"]) / T_PULSO)


# EL DISCO: el MISMO anillo de la onda de la Luz (luz_mayor._luz: _anillo en capa normal), que se queda donde llego: el
# aro dorado con su filo blanco y un brillo que da la vuelta por el borde (un relleno tenue, con este pixel, salia como
# un aro marron que parpadeaba: dentro solo van las motas).
func _disco(capa: Node2D, sale: float, hasta: float, late: float) -> void:
	var r: float = _radio * hasta
	if r < 2.0:
		return
	var anillo = MagiaAire._TFormasAire._anillo
	anillo.call(capa, _c, r, 12.0, Color(LUZ_DORADA, 0.42 * sale * late))
	anillo.call(capa, _c, r, 3.0, Color(LUZ_BLANCA, 0.65 * sale * late))
	var vuelta: float = _t * 1.1
	for k in 3:
		var a: float = vuelta - float(k) * 0.16
		BarridoAire.brillo(capa, _c + Vector2(cos(a), sin(a)) * r, 9.0 - 2.5 * float(k), Color(LUZ_BLANCA, (0.7 - 0.2 * float(k)) * sale))


# LAS MOTAS: suben despacio desde el suelo del circulo y se apagan.
func _motas_de(capa: Node2D, sale: float, hasta: float) -> void:
	for m in _motas:
		var ciclo: float = fmod(_t + float(m["t0"]), 2.4) / 2.4
		var p: Vector2 = _en(float(m["a"]), float(m["d"]) * hasta) + Vector2(0.0, -float(m["sube"]) * ciclo)
		var tam: float = float(m["tam"])
		capa.draw_rect(Rect2(p - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(LUZ_BLANCA, 0.75 * sale * sin(ciclo * PI)))


# LA COLUMNITA de quien se cura dentro: sube de los pies, ancha abajo y en punta arriba, y se deshace hacia arriba; un
# anillo de luz se abre a sus pies.
func _columna(capa: Node2D, pies: Vector2, k: float) -> void:
	var sube: float = clampf(k / 0.35, 0.0, 1.0)
	var apaga: float = 1.0 - clampf((k - 0.5) / 0.5, 0.0, 1.0)
	var alto: float = 46.0 * sube
	var ancho: float = 10.0
	var pv := PackedVector2Array([pies + Vector2(-ancho, 0), pies + Vector2(ancho, 0), pies + Vector2(ancho * 0.4, -alto),
		pies + Vector2(-ancho * 0.4, -alto)])
	var pc := PackedColorArray([Color(LUZ_DORADA, 0.95 * apaga), Color(LUZ_DORADA, 0.95 * apaga), Color(LUZ_BLANCA, 0.0),
		Color(LUZ_BLANCA, 0.0)])
	RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pv, pc)
	BarridoAire.brillo(capa, pies + Vector2(0, -alto * 0.45), 9.0 * sube, Color(LUZ_BLANCA, 0.8 * apaga))
	var r: float = 8.0 + 14.0 * clampf(k / 0.6, 0.0, 1.0)
	BarridoAire.brillo(capa, pies, r, Color(LUZ_DORADA, 0.6 * apaga))
