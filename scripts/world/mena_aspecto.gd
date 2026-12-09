# ============================================================
# LAS MENAS SALEN DE LA PARED (08/12, el jefe: "las menas pueden salir directamente de las paredes, como protuberancias,
# o del suelo, o de la interseccion entre el suelo y la pared"; "cobre normal, veteado y profundo, que no sea solo cambiar
# el color"; "vale asi si, metelo en el juego"). La veta ya nace en una celda de suelo JUNTO A LA PARED
# (salon_jefe._celda_junto_a_pared); aqui se decide DE QUE PARED sale (arriba, un lado, la esquina en diagonal; o
# suelta en el suelo si no hay ninguna que le valga), DONDE corta de verdad el contorno de la roca suave para pegarla ahi,
# y se pinta el dibujo horneado (tools/hornear_menas.py: assets/sprites/recolectables/menas/<tramo>_<metal>_<forma>_<sitio>).
# Cada subtipo es SU forma: normal = pepitas, veteado = bandas, profundo = puntas que revientan de roca honda; y la roca
# del bulto es la del PISO donde sale (la de la pared de su tramo).
# Todo sale de la celda y del piso, no de un azar: el invitado y la sala ven la misma mena sin que viaje nada.
# (tema de resource_node.gd y de piso/estanque_recolectables.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")
const CARPETA := "res://assets/sprites/recolectables/menas/"
const LADO_ARTE := 40      # el lienzo del dibujo (px de arte); el punto que se pega a la pared es su centro
const ARTE := 2.0          # 1 px de arte = 2 de mundo
const RADIO_BULTO := 13.0  # lo que choca el bulto que asoma de la pared (px de mundo)
const RADIO_SUELTA := 12.0 # y la veta suelta en el suelo
const PIES_SUELO := 8.0    # en la suelta, cuanto baja su pie (su sombra) del centro del lienzo, en px de arte
const METALES := ["cobre", "hierro", "acero"]   # por tier (el carbon, aparte: info["metal"])
const FORMAS := ["normal", "veteado", "profundo"]   # por forma_recolectable

static var _cache: Dictionary = {}


# Lo que el piso le dice a la veta al crearla: {sitio, flip, ancla (desde el centro de su celda, en px de mundo), tramo}.
static func preparar(gen: DungeonGenerator, celda: Vector2i, piso_estilo: int) -> Dictionary:
	var arriba: bool = gen.es_solido(celda + Vector2i.UP)
	var izq: bool = gen.es_solido(celda + Vector2i.LEFT)
	var der: bool = gen.es_solido(celda + Vector2i.RIGHT)
	var abajo: bool = gen.es_solido(celda + Vector2i.DOWN)
	var sitio: String = "suelo"
	var flip: bool = false
	var dir := Vector2.ZERO   # hacia la pared
	if arriba and der and not izq:
		sitio = "diag"
		dir = Vector2(1, -1).normalized()
	elif arriba and izq and not der:
		sitio = "diag"   # la de la esquina de la derecha, en espejo
		flip = true
		dir = Vector2(-1, -1).normalized()
	elif arriba:
		sitio = "arriba"
		dir = Vector2.UP
	# (08/12, el jefe: "en las de abajo y diagonales de abajo no se ven bien") con la pared DEBAJO asoma hacia arriba
	elif abajo and der and not izq:
		sitio = "diag_abajo"
		dir = Vector2(1, 1).normalized()
	elif abajo and izq and not der:
		sitio = "diag_abajo"
		flip = true
		dir = Vector2(-1, 1).normalized()
	elif izq:
		sitio = "izq"
		dir = Vector2.LEFT
	elif der:
		sitio = "der"
		dir = Vector2.RIGHT
	elif abajo:
		sitio = "abajo"
		dir = Vector2.DOWN
	var ancla := Vector2.ZERO
	if sitio == "suelo":
		ancla = Vector2(0.0, -PIES_SUELO * ARTE + 6.0)
	else:
		ancla = _borde(gen, celda, dir)
		# (08/12, el jefe: "esta no termina de estar bien colocada") la pared de verdad no corta como las celdas: el
		# sitio sale de hacia DONDE mira el contorno ahi (la pendiente del campo), y se vuelve a buscar el borde por ahi.
		var n: Vector2 = _normal(gen, celda, ancla)
		if n != Vector2.ZERO:
			var mejor: Array = _sitio_de(n)
			sitio = mejor[0]
			flip = mejor[1]
			ancla = _borde(gen, celda, -mejor[2])
	return {"sitio": sitio, "flip": flip, "ancla": ancla, "tramo": TerrenoSprites.tramo_de(piso_estilo)}


# Donde corta el contorno de la roca andando del centro de la celda hacia 'dir' (desde el centro, px de mundo). Con el
# campo de la roca suave si lo hay (el del piso de verdad); si no, el canto de la celda.
static func _borde(gen: DungeonGenerator, celda: Vector2i, dir: Vector2) -> Vector2:
	var cel: float = float(DungeonGenerator.CELDA)
	var canto: Vector2 = Vector2(dir.x * cel * 0.5 / maxf(absf(dir.x), absf(dir.y)), dir.y * cel * 0.5 / maxf(absf(dir.x), absf(dir.y)))
	var campo: Image = _TRoca._ultimo_campo
	if campo == null or campo.get_width() != gen.ancho * _TRoca.PUNTOS or campo.get_height() != gen.alto * _TRoca.PUNTOS:
		return canto
	var centro: Vector2 = gen.centro_px(celda)
	for i in int(cel * 1.5):
		var p: Vector2 = centro + dir * float(i)
		if _suelo_en(campo, p) < 0.5:
			return p - centro
	return canto


# Hacia donde queda el suelo en ese punto del contorno (la pendiente del campo); cero si no hay campo.
static func _normal(gen: DungeonGenerator, celda: Vector2i, ancla: Vector2) -> Vector2:
	var campo: Image = _TRoca._ultimo_campo
	if campo == null or campo.get_width() != gen.ancho * _TRoca.PUNTOS or campo.get_height() != gen.alto * _TRoca.PUNTOS:
		return Vector2.ZERO
	var p: Vector2 = gen.centro_px(celda) + ancla
	var h := 6.0
	var g := Vector2(_suelo_en(campo, p + Vector2(h, 0)) - _suelo_en(campo, p - Vector2(h, 0)),
		_suelo_en(campo, p + Vector2(0, h)) - _suelo_en(campo, p - Vector2(0, h)))
	return g.normalized() if g.length() > 0.001 else Vector2.ZERO


# El dibujo cuya normal (hacia el suelo) se parece mas a 'n': [sitio, flip, normal].
static func _sitio_de(n: Vector2) -> Array:
	var r := 0.7071
	var lista := [["arriba", false, Vector2(0, 1)], ["izq", false, Vector2(1, 0)], ["der", false, Vector2(-1, 0)],
		["diag", false, Vector2(-r, r)], ["diag", true, Vector2(r, r)], ["abajo", false, Vector2(0, -1)],
		["diag_abajo", false, Vector2(-r, -r)], ["diag_abajo", true, Vector2(r, -r)]]
	var mejor: Array = lista[0]
	for e in lista:
		if (e[2] as Vector2).dot(n) > (mejor[2] as Vector2).dot(n):
			mejor = e
	return mejor


static func _suelo_en(campo: Image, p: Vector2) -> float:
	var q: Vector2 = p / float(DungeonGenerator.CELDA) * float(_TRoca.PUNTOS) - Vector2(0.5, 0.5)
	var x0 := floori(q.x)
	var y0 := floori(q.y)
	var f := q - Vector2(x0, y0)
	var v := func(x: int, y: int) -> float:
		return campo.get_pixel(clampi(x, 0, campo.get_width() - 1), clampi(y, 0, campo.get_height() - 1)).r
	return lerpf(lerpf(v.call(x0, y0), v.call(x0 + 1, y0), f.x), lerpf(v.call(x0, y0 + 1), v.call(x0 + 1, y0 + 1), f.x), f.y)


# El dibujo de la veta, colgado de 'nodo' (la veta, en el centro de su celda). Devuelve el sprite, o null si falta.
static func pintar(nodo: Node2D, m: MaterialData, info: Dictionary) -> Sprite2D:
	if m == null or info.is_empty():
		return null
	var tramo: String = "cueva" if String(info.get("tramo", "roca")) == "cueva" else "roca"
	var metal: String = String(info.get("metal", METALES[clampi(m.tier, 1, 3) - 1]))   # ("carbon" lo pone el piso)
	var ruta: String = CARPETA + "%s_%s_%s_%s.png" % [tramo, metal,
		FORMAS[clampi(m.forma_recolectable(), 0, 2)], String(info["sitio"])]
	if not _cache.has(ruta):
		_cache[ruta] = load(ruta) if ResourceLoader.exists(ruta) else null
	var tex: Texture2D = _cache[ruta]
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	s.flip_h = bool(info.get("flip", false))
	s.centered = true
	s.position = info["ancla"]
	nodo.add_child(s)
	# (08/12, el jefe: "me puedo meter dentro del mineral") EL BULTO CHOCA: un circulo en lo que asoma al suelo (desde el
	# punto donde se pega a la roca, un poco hacia el suelo); la suelta, en su piedra. Picarla sigue siendo por distancia.
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ChoqueMena"
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	var suelta: bool = String(info["sitio"]) == "suelo"
	forma.radius = RADIO_SUELTA if suelta else RADIO_BULTO
	col.shape = forma
	var hacia_suelo: Vector2 = -(Vector2(info["ancla"]).normalized()) if Vector2(info["ancla"]).length() > 0.5 else Vector2.ZERO
	col.position = Vector2(0.0, 2.0) if suelta else Vector2(info["ancla"]) + hacia_suelo * 6.0
	cuerpo.add_child(col)
	nodo.add_child(cuerpo)
	return s
