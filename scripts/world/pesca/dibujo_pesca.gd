# ============================================================
# EL DIBUJO: el hilo, el tramo de agua, el punto de tiro, la mira, el corcho y la caña
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


var _hilo: CanaPesca = null    # el sedal y el corcho
var _mira_puntos: Array = []          # los ColorRect de la linea de puntos, reutilizados
var _mira_aro: Line2D = null          # el circulo del punto de caida
var _barra_fondo: ColorRect = null
var _barra_relleno: ColorRect = null
var _mira_lbl: Label = null


func _origen_hilo() -> Vector2:
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	if jugador == null:
		return Vector2.ZERO
	return _lago.to_local(jugador.global_position) + Vector2(0.0, -10.0)

func _tramo_de_agua(ang: float) -> Vector2:
	var ini: Vector2 = _origen_hilo()
	var dir: Vector2 = Vector2.from_angle(ang)
	var t: float = 0.0
	var entra: float = -1.0
	while t <= Mod.MARCHA_MAX:
		if _lago.hay_agua(ini + dir * t):
			if entra < 0.0:
				entra = t
		elif entra >= 0.0:
			break         # se acabo el primer tramo: lo de mas alla ya no es este charco
		t += Mod.MARCHA_PASO
	if entra < 0.0:
		return Vector2(-1.0, -1.0)
	var sale: float = minf(t, Mod.MARCHA_MAX)
	# Encogido por los dos extremos para que el corcho no quede pegado al canto de la baldosa, que es
	# lo que hacia MIRA_MARGEN cuando esto era un rectangulo.
	entra += Mod.MIRA_MARGEN
	sale -= Mod.MIRA_MARGEN
	if sale <= entra:
		return Vector2(-1.0, -1.0)
	return Vector2(entra, sale)


# DONDE CAE EL CORCHO con la fuerza cargada ahora mismo. Fuerza 0 cae justo pasada la orilla (ver
# TIRO_MIN), media barra a MEDIA TRAVESIA del charco y la barra llena casi en el borde de enfrente.
func _punto_de_tiro(ang: float) -> Vector2:
	var tramo: Vector2 = _tramo_de_agua(ang)
	if tramo.x < 0.0:
		# Angulo imposible: al centro del agua. Y `_centro_agua` y no Vector2.ZERO, porque el origen
		# local es el centro del RECTANGULO y con forma organica ese punto puede caer en una cala
		# seca -- el corcho aterrizaria en tierra sin que nadie se quejara.
		return _lago._centro_agua
	var cerca: float = tramo.x + (tramo.y - tramo.x) * Mod.TIRO_MIN
	return _origen_hilo() + Vector2.from_angle(ang) * lerpf(cerca, tramo.y, clampf(_lago._fuerza, 0.0, 1.0))


func _pintar_mira() -> void:
	var ini: Vector2 = _origen_hilo()
	var fin: Vector2 = _punto_de_tiro(_lago._ang)
	# La linea de puntos NO llega hasta el final: el ultimo tramo se lo queda el aro, para que el
	# punto de caida se lea como un sitio y no como el ultimo punto de una fila.
	for i in _mira_puntos.size():
		var u: float = float(i + 1) / float(_mira_puntos.size() + 1)
		var punto: ColorRect = _mira_puntos[i]
		punto.position = ini.lerp(fin, u) - punto.size * 0.5
	_mira_aro.position = fin

	# El medidor va pegado al jugador y NO gira con la mira: es cuanto has cargado, no hacia donde.
	var barra: Vector2 = ini + Vector2(14.0, -_barra_fondo.size.y * 0.5)
	_barra_fondo.position = barra
	_barra_relleno.size = Vector2(_barra_fondo.size.x, _barra_fondo.size.y * clampf(_lago._fuerza, 0.0, 1.0))
	_barra_relleno.position = barra + Vector2(0.0, _barra_fondo.size.y - _barra_relleno.size.y)
	_mira_lbl.position = ini + Vector2(0.0, -34.0)


# ------------------------------------------------------------
#  PINTAR la caña
# ------------------------------------------------------------
# El hilo NO es una recta: sale del personaje, sube a un pico por encima de el y cae al agua, tal y
# como se lanza de verdad. 'vuelo' < 1 lo dibuja a medio camino (el lanzamiento).
#
# Sale de la PUNTA DE LA CAÑA (CanaPesca), que a su vez sale de la mano: _pintar_cana ya ha dejado en
# _cana la mano y la direccion de este frame.
func _pintar_hilo(punta: Vector2, vuelo: float = 1.0) -> void:
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	if jugador == null:
		_hilo.visible = false
		return
	_hilo.base = _lago._cana.base
	_hilo.dir = _lago._cana.dir
	_hilo.corcho = punta
	_hilo.vuelo = vuelo
	_hilo.actualizar()


func _pintar_corcho(desvio: Vector2) -> void:
	_pintar_corcho_en(_lago.pesca_red._corcho_base + desvio)


func _pintar_corcho_en(pos: Vector2) -> void:
	_pintar_hilo(pos)


# LA CAÑA EN LA MANO, desde que apuntas hasta que la guardas. Apunta a la mira mientras apuntas y al
# corcho con el sedal echado, y el personaje se gira hacia alli.
func _pintar_cana() -> void:
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	if jugador == null:
		_lago._cana.visible = false
		return
	var dir: Vector2 = Vector2.from_angle(_lago._ang)
	if _lago._estado != Mod.APUNTANDO:
		var hacia: Vector2 = _lago.pesca_red._corcho_base - _origen_hilo()
		if hacia.length() > 1.0:
			dir = hacia.normalized()
	if jugador.has_method("mirar_hacia"):
		jugador.mirar_hacia(dir)
	var mano: Vector2 = jugador.global_position + Vector2(0.0, -10.0)
	if jugador.has_method("mano_global"):
		mano = jugador.mano_global(CanaPesca.mano_izquierda(dir))
	_lago._cana.base = _lago.to_local(mano)
	_lago._cana.dir = dir
	_lago._cana.visible = true
	_lago._cana.actualizar()
