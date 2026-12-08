# ============================================================
# EL AGUA DEL LAGO: celdas, medir, tiras, el aspecto, la mira, poblar y guardar/cargar
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


# --- Aspecto ---
var _agua: ColorRect = null
var _t_aforo: float = 0.0       # reloj de pared del ultimo sorteo
var _aabb: Rect2 = Rect2()                  # lo que ocupa el agua, en px locales


func _celda_de(p: Vector2) -> Vector2i:
	var cl: float = float(DungeonGenerator.CELDA)
	return _lago.celda + Vector2i(floori(p.x / cl + 0.5), floori(p.y / cl + 0.5))


func _px_de(c: Vector2i) -> Vector2:
	return Vector2(c - _lago.celda) * float(DungeonGenerator.CELDA)


# El rectangulo de siempre, para cuando nadie ha dado la forma (ver _crear_aspecto).
func _rellenar_forma_rectangular() -> void:
	var mitad := Vector2i(_lago.tam_celdas.x / 2, _lago.tam_celdas.y / 2)
	for dx in _lago.tam_celdas.x:
		for dy in _lago.tam_celdas.y:
			_lago.celdas[_lago.celda - mitad + Vector2i(dx, dy)] = true
	if _lago.celdas_hondas.is_empty():
		_lago.celdas_hondas[_lago.celda] = true


# El centroide, el bounding box y la lista de celdas hondas. Se calcula UNA vez: la forma no cambia.
func _medir_agua() -> void:
	var cl: float = float(DungeonGenerator.CELDA)
	var suma := Vector2.ZERO
	var min_c := Vector2(INF, INF)
	var max_c := Vector2(-INF, -INF)
	for c in _lago.celdas:
		var p: Vector2 = _px_de(c)
		suma += p
		min_c = min_c.min(p - Vector2(cl, cl) * 0.5)
		max_c = max_c.max(p + Vector2(cl, cl) * 0.5)
	_aabb = Rect2(min_c, max_c - min_c)
	var centroide: Vector2 = suma / float(_lago.celdas.size())
	# PEGADO A UNA CELDA MOJADA, no el centroide a secas: en un lago con una cala en medio el
	# centroide puede caer en tierra, y este punto es el "sitio del agua que siempre vale" que usan
	# la mira y el lanzamiento por defecto.
	_lago._centro_agua = centroide
	var mejor: float = INF
	for c in _lago.celdas:
		var p: Vector2 = _px_de(c)
		var d: float = p.distance_squared_to(centroide)
		if d < mejor:
			mejor = d
			_lago._centro_agua = p
	_lago.peces._hondas_px.clear()
	for c in _lago.celdas_hondas:
		_lago.peces._hondas_px.append(_px_de(c))
	if _lago.peces._hondas_px.is_empty():
		_lago.peces._hondas_px.append(_lago._centro_agua)


# El agua troceada en tiras horizontales de celdas contiguas, en px locales. Es como se monta la
# colision: menos formas que una por celda, y describe el mismo borde.
func _tiras_de_agua() -> Array[Rect2]:
	var cl: float = float(DungeonGenerator.CELDA)
	var filas: Dictionary = {}
	for c in _lago.celdas:
		var f: int = c.y
		if not filas.has(f):
			filas[f] = []
		(filas[f] as Array).append(c.x)
	var tiras: Array[Rect2] = []
	for f in filas:
		var xs: Array = filas[f]
		xs.sort()
		var i: int = 0
		while i < xs.size():
			var j: int = i
			while j + 1 < xs.size() and int(xs[j + 1]) == int(xs[j]) + 1:
				j += 1
			var izq: Vector2 = _px_de(Vector2i(int(xs[i]), int(f))) - Vector2(cl, cl) * 0.5
			tiras.append(Rect2(izq, Vector2(cl * float(j - i + 1), cl)))
			i = j + 1
	return tiras


func _crear_aspecto() -> void:
	var tam: Vector2 = _lago.tam_px()
	# EL AGUA YA NO SE PINTA AQUI: la pinta el TileMapLayer del piso, con la misma capa "agua" que
	# el riachuelo (ver Decorado._trazar_lago y TerrenoSprites._pintar_agua). Lo que habia era un
	# ColorRect de un color plano, y se veia como lo que era.
	#
	# EL CHARCO DE EMERGENCIA. Si nadie le ha dado la forma (un piso construido por un camino que no
	# pasa por Decorado, un save raro), se cae al rectangulo de siempre CON su ColorRect. Degradar
	# al charco viejo es feo pero se juega; degradar a un charco INVISIBLE con colision es un bug de
	# campo imposible de diagnosticar -- el jugador ve suelo y choca contra la nada.
	if _lago.celdas.is_empty():
		push_warning("[pesca] el charco no ha recibido su forma: se cae al rectangulo")
		_rellenar_forma_rectangular()
		_agua = ColorRect.new()
		_agua.size = tam
		_agua.position = -tam * 0.5
		_agua.color = Color(0.11, 0.19, 0.30, 0.85)
		_lago.add_child(_agua)
	_medir_agua()

	# MURO INVISIBLE. El charco es agua, no suelo: se pesca DESDE LA ORILLA y no metido dentro. Es
	# la excepcion a la regla de resource_node.gd ("los recolectables no tienen colision, estorbar no
	# es interesante"): aqui la colision no estorba, DEFINE el sitio -- sin ella el jugador se planta
	# encima de los peces y el hilo, y toda la puesta en escena deja de tener sentido.
	# Capa por defecto, la misma que los muros del piso (ver DungeonFloor._TGeometria._construir_geometria).
	#
	# UNA CAJA POR TIRA HORIZONTAL de celdas y no una por celda: un lago de veinte celdas se cubre
	# con cuatro o cinco cajas en vez de veinte. Y no un CollisionPolygon2D, que seria concavo (hay
	# calas) y habria que descomponerlo, para acabar describiendo el mismo borde de rejilla.
	var cuerpo := StaticBody2D.new()
	for tira in _tiras_de_agua():
		var forma := RectangleShape2D.new()
		forma.size = tira.size
		var col := CollisionShape2D.new()
		col.shape = forma
		col.position = tira.get_center()
		cuerpo.add_child(col)
	_lago.add_child(cuerpo)


	# LA CAÑA (en la mano) y el SEDAL con el corcho, con el dibujo de las cañas del muelle (ver
	# CanaPesca). Nacen escondidos: solo existen mientras pescas.
	_lago._cana = CanaPesca.new()
	_lago._cana.visible = false
	_lago.add_child(_lago._cana)
	CapaPixel.meter(_lago._cana)   # en pixel art (memoria efectos-pixel-personajes)
	_lago.dibujo_pesca._hilo = CanaPesca.new()
	_lago.dibujo_pesca._hilo.parte = CanaPesca.Parte.SEDAL
	_lago.dibujo_pesca._hilo.arco_alto = Mod.ARCO_ALTO
	_lago.dibujo_pesca._hilo.visible = false
	_lago.add_child(_lago.dibujo_pesca._hilo)
	CapaPixel.meter(_lago.dibujo_pesca._hilo)

	_crear_mira()


# LA MIRA. Hecha de nodos sueltos y no de un _draw() porque este script ya dibuja debajo del agua:
# lo que se pinta en el _draw de un Node2D queda POR DEBAJO de sus hijos, y el ColorRect del agua es
# uno de ellos. Con nodos propios y z_index alto se ve encima de todo, peces incluidos (que nacen
# despues y se colarian por delante).
#
# La linea es de PUNTOS y semitransparente a proposito: tiene que leerse como una intencion y no
# como un laser. Los ColorRect se crean una sola vez y se recolocan cada frame; crear catorce nodos
# por frame mientras apuntas seria tirar basura al recolector para nada.
func _crear_mira() -> void:
	_lago._mira = Node2D.new()
	_lago._mira.z_as_relative = false
	_lago._mira.z_index = Game.Z_ENCIMA_PERSONAJES + 10
	_lago._mira.visible = false
	_lago.add_child(_lago._mira)

	for _i in range(Mod.MIRA_PUNTOS):
		var punto := ColorRect.new()
		punto.size = Vector2(2, 2)
		punto.color = Color(0.92, 0.90, 0.82, 0.35)
		_lago._mira.add_child(punto)
		_lago.dibujo_pesca._mira_puntos.append(punto)

	# El aro del punto de caida: un circulo de 12 lados, dibujado UNA vez y movido con position.
	_lago.dibujo_pesca._mira_aro = Line2D.new()
	_lago.dibujo_pesca._mira_aro.width = 1.0
	_lago.dibujo_pesca._mira_aro.default_color = Color(0.92, 0.90, 0.82, 0.6)
	_lago.dibujo_pesca._mira_aro.closed = true
	var aro := PackedVector2Array()
	for i in range(12):
		aro.append(Vector2.from_angle(TAU * float(i) / 12.0) * 5.0)
	_lago.dibujo_pesca._mira_aro.points = aro
	_lago._mira.add_child(_lago.dibujo_pesca._mira_aro)

	# El medidor de fuerza: VERTICAL y pegado al jugador, como el de la mineria (mining.gd). Se llena
	# de abajo arriba, que es lo que pide el gesto de cargar un lanzamiento.
	_lago.dibujo_pesca._barra_fondo = ColorRect.new()
	_lago.dibujo_pesca._barra_fondo.size = Vector2(6, 40)
	_lago.dibujo_pesca._barra_fondo.color = Color(0.10, 0.10, 0.12, 0.75)
	_lago._mira.add_child(_lago.dibujo_pesca._barra_fondo)

	_lago.dibujo_pesca._barra_relleno = ColorRect.new()
	_lago.dibujo_pesca._barra_relleno.color = Color(0.95, 0.72, 0.36)
	_lago._mira.add_child(_lago.dibujo_pesca._barra_relleno)

	_lago.dibujo_pesca._mira_lbl = Label.new()
	# Las cuatro, no A/D: la mira va hacia donde pulses, y cual manda depende de donde estes plantado
	# (ver _paso_apuntando). Decir "A/D" mandaba a pelearse con la tecla que no hacia nada.
	# Y en tactil no se dice ninguna tecla, que ahi no hay: se toca el agua y se mantiene Lanzar.
	_lago.dibujo_pesca._mira_lbl.text = "Toca el agua  ·  Mantén «Lanzar»" if Tactil.activo \
		else "WASD: apuntar  ·  Mantén Espacio: lanzar  ·  F o Esc: salir"
	_lago.dibujo_pesca._mira_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lago.dibujo_pesca._mira_lbl.add_theme_font_size_override("font_size", 9)
	_lago.dibujo_pesca._mira_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_lago.dibujo_pesca._mira_lbl.add_theme_constant_override("outline_size", 3)
	_lago.dibujo_pesca._mira_lbl.offset_left = -110.0
	_lago.dibujo_pesca._mira_lbl.offset_right = 110.0
	_lago._mira.add_child(_lago.dibujo_pesca._mira_lbl)


# ------------------------------------------------------------
#  LOS PECES
# ------------------------------------------------------------
# Nacen con su especie y su talla YA sorteadas: lo que ves nadar es exactamente lo que vas a sacar.
# El sorteo va sembrado con (semilla del piso, celda del charco, indice del pez) para que el
# invitado vea los mismos sin que viaje nada por la red.
func _poblar() -> void:
	if _lago.tabla == null:
		return
	_cargar_estado()
	# Al llegar a la sala los peces YA estan nadando: nadie se queda mirando el agua vacia 24 s.
	# Lo que sale es lo que el banco permite, que puede ser menos que el aforo si vienes de vaciarlo.
	for i in range(mini(_lago._aforo, _lago._stock)):
		_lago.peces._nacer_pez(_lago.peces._rng_pez())
	# Si el banco no da para llenar el agua, que empiece a contar ya para cuando le entre uno.
	_lago.lanzar._armar_reposicion()


# ------------------------------------------------------------
#  ESTADO PERSISTENTE del charco (por piso y celda)
# ------------------------------------------------------------
# Vive donde los sellos de las vetas agotadas: Game.mapa_visto.persistente_piso(piso). Se escribe en el momento
# de cada cambio y no al salir de la escena, porque el nodo se libera de golpe al regenerar el piso y
# un _exit_tree no es sitio para tocar el save.
#
# MULTIJUGADOR: lo escribe EL DUEÑO del piso, que es el unico que lleva el banco de verdad. Misma
# regla que los sellos de las vetas (Net.recoleccion._registrar_agotado): el mundo es el suyo, asi que los sellos
# de diez minutos van a SU save. El invitado no escribe nada — vaciarle el charco al host no puede
# dejar rastro en la partida propia del invitado, que es de otro mundo y otra semilla.
func _guardar_estado() -> void:
	if not _lago._soy_dueno():
		return
	var piso: Dictionary = Game.mapa_visto.persistente_piso(_lago.peces._piso())
	if not piso.has("charcos"):
		piso["charcos"] = {}   # las partidas anteriores a la pesca no traen la clave
	var estado := {
		"stock": _lago._stock, "vuelven": _lago.lucha._vuelven.duplicate(),
		"aforo": _lago._aforo, "t_aforo": _t_aforo,
	}
	(piso["charcos"] as Dictionary)[_lago.celda] = estado


func _cargar_estado() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_lago.peces._semilla(), Game.reloj_pisos.epoca_actual(), _lago.celda.x, _lago.celda.y])
	_lago._aforo = roundi(float(rng.randi_range(Mod.PECES_MIN, Mod.PECES_MAX)) * _factor())
	_t_aforo = Game.reloj_pisos.reloj_mundo()
	_lago._stock = _stock_max()
	_lago.lucha._vuelven = []

	# Solo el dueño lee del save, por lo mismo que solo el escribe (ver _guardar_estado). El invitado
	# arranca vacio y su banco lo pone la primera foto que le llega.
	var guardado: Dictionary = {}
	if _lago._soy_dueno():
		guardado = ((Game.mapa_visto.persistente_piso(_lago.peces._piso()).get("charcos", {}) as Dictionary)
			.get(_lago.celda, {}) as Dictionary)
	if guardado.is_empty():
		return   # charco virgen: lleno, como debe estar
	_lago._stock = int(guardado.get("stock", _stock_max()))
	_lago.lucha._vuelven = (guardado.get("vuelven", []) as Array).duplicate()
	_lago._aforo = int(guardado.get("aforo", _lago._aforo))
	_t_aforo = float(guardado.get("t_aforo", Game.reloj_pisos.reloj_mundo()))
	# Lo que haya vencido mientras no mirabas entra ahora: el reloj corre aunque no estes en el piso.
	_cobrar_vueltas()
	_revisar_aforo()


# Devuelve al banco los peces cuyo contador de 10 minutos ya ha vencido.
func _cobrar_vueltas() -> void:
	var quedan: Array = []
	for t in _lago.lucha._vuelven:
		if Game.reloj_pisos.reloj_mundo() >= float(t):
			_lago._stock = mini(_stock_max(), _lago._stock + 1)
		else:
			quedan.append(t)
	_lago.lucha._vuelven = quedan


# Cada AFORO_REVISION el charco decide cuantos peces enseña. NO mata a los que ya nadan: si el aforo
# baja, simplemente deja de reponer hasta que sobren. El sorteo va sembrado con el TRAMO de tiempo,
# asi que los dos jugadores de una partida en red ven el mismo humor sin hablarse.
func _revisar_aforo() -> void:
	if Game.reloj_pisos.reloj_mundo() - _t_aforo < Mod.AFORO_REVISION:
		return
	var tramo: int = int(Game.reloj_pisos.reloj_mundo() / Mod.AFORO_REVISION)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_lago.peces._semilla(), Game.reloj_pisos.epoca_actual(), _lago.celda.x, _lago.celda.y, tramo, "aforo"])
	_lago._aforo = roundi(float(rng.randi_range(Mod.PECES_MIN, Mod.PECES_MAX)) * _factor())
	_t_aforo = Game.reloj_pisos.reloj_mundo()


# (08/12, el jefe: "habra que reajustar los peces") EL LAGO CRECIO (de 5x4 a 9x6): con los mismos peces quedaba vacio y la
# pesca lenta. El aforo (los que se ven) y el banco crecen con el area del agua, pero MENOS que ella (potencia 0,55): en el
# lago de 9x6, x1,73 (7-10 a la vista, banco de 17); en uno del tamaño viejo, igual que antes.
func _factor() -> float:
	return pow(maxf(1.0, float(_lago.tam_celdas.x * _lago.tam_celdas.y) / 20.0), 0.55)


func _stock_max() -> int:
	return roundi(float(Mod.STOCK_MAX) * _factor())
