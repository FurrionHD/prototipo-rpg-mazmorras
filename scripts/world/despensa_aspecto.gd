# ============================================================
# LA DESPENSA DE LA CUEVA: LOS SILVESTRES Y LA SAL CON SU DIBUJO (08/12, el jefe: "aun no hemos cambiado los cultivos";
# "algunas cosas parece que salen de la nada" -> "vale, esta bien asi"). El horneado de tools/hornear_despensa.py
# (assets/sprites/recolectables/despensa/), cada uno donde dice su descripcion:
#   - del SUELO (seta de las simas, puerro de gruta, tuberculo palido): como las plantas (planta_aspecto.gd), los pies
#     en la celda, y la version y el espejo salen de la celda;
#   - de PARED (piedra de sal, hongo de azufre): como las vetas (mena_aspecto.gd), pegados al contorno de la roca por
#     el lado que toque (o sueltos sobre su piedra si no hay pared), y con su choque.
# Todo sale de la celda y del piso: el invitado y la sala ven lo mismo sin que viaje nada.
# (tema de resource_node.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TMena := preload("res://scripts/world/mena_aspecto.gd")
const CARPETA := "res://assets/sprites/recolectables/despensa/"
const PARED := ["piedra_sal", "hongo_azufre"]
const SUELO := ["seta_simas", "puerro_gruta", "tuberculo_palido"]
const VERSIONES := 8   # x2 con el espejo = 16 (como las plantas)
const ARTE := 2.0
const PIES := Vector2(24, 38)   # los del suelo: donde tocan el suelo, en el lienzo (arte_despensa_ideas.PX, PY)
const BAJA := 6.0
const RADIO_BULTO := 13.0       # lo que choca el bulto de la pared (px de mundo)

static var _cache: Dictionary = {}


# El nombre del dibujo de este material ("" si no tiene: se queda el dibujo de siempre).
static func nombre_de(m: MaterialData) -> String:
	if m == null:
		return ""
	var n: String = m.resource_path.get_file().get_basename()
	return n if PARED.has(n) or SUELO.has(n) else ""


# ¿Va pegado a la pared? (el piso le prepara el sitio como a una veta: mena_aspecto.preparar)
static func es_de_pared(m: MaterialData) -> bool:
	return PARED.has(nombre_de(m))


static func pintar(nodo: Node2D, m: MaterialData, celda: Vector2i, info: Dictionary, tramo: String) -> Sprite2D:
	var nombre: String = nombre_de(m)
	if nombre == "":
		return null
	var t: String = "cueva" if tramo == "cueva" else "roca"
	var h: int = absi(hash([celda.x, celda.y, 13]))
	var pared: bool = PARED.has(nombre) and not info.is_empty()
	var ruta: String = CARPETA + ("%s_%s_%s_%d.png" % [t, nombre, String(info["sitio"]), h % VERSIONES] if pared
		else "%s_%s_%d.png" % [t, nombre, h % VERSIONES])
	if not _cache.has(ruta):
		_cache[ruta] = load(ruta) if ResourceLoader.exists(ruta) else null
	var tex: Texture2D = _cache[ruta]
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	if pared:
		s.centered = true
		s.flip_h = bool(info.get("flip", false))
		s.position = info["ancla"]
		nodo.add_child(s)
		_choque(nodo, info)
	else:
		s.centered = false
		s.flip_h = (h / VERSIONES) % 2 == 1
		var pies_x: float = (float(tex.get_width()) - PIES.x) if s.flip_h else PIES.x
		s.position = Vector2(-pies_x * ARTE, -PIES.y * ARTE + BAJA) + _apartar(info)
		nodo.add_child(s)
	return s


# (08/12, el jefe: "las setas se estaban metiendo dentro de la pared") LOS DEL SUELO SE APARTAN DE LA PARED: nacen en una
# celda junto al muro y su dibujo es ancho y alto, asi que se corre hacia el suelo lo que haga falta segun de que lado
# este la pared (por arriba, lo que mide de alto; por un lado, la mitad de su ancho; por abajo, casi nada).
const APARTA_ARRIBA := 36.0
const APARTA_LADO := 48.0
const APARTA_ABAJO := 22.0

static func _apartar(info: Dictionary) -> Vector2:
	if info.is_empty() or String(info.get("sitio", "suelo")) == "suelo":
		return Vector2.ZERO
	var ancla: Vector2 = info["ancla"]
	if ancla.length() < 0.5:
		return Vector2.ZERO
	var hacia: Vector2 = ancla.normalized()   # hacia la pared
	var r: float = maxf(maxf(APARTA_ARRIBA * maxf(0.0, -hacia.y), APARTA_ABAJO * maxf(0.0, hacia.y)), APARTA_LADO * absf(hacia.x))
	return ancla - hacia * r


# El bulto de la pared choca como el de una veta (mena_aspecto.pintar): un circulo en lo que asoma al suelo.
static func _choque(nodo: Node2D, info: Dictionary) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ChoqueDespensa"
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	var suelta: bool = String(info["sitio"]) == "suelo"
	forma.radius = _TMena.RADIO_SUELTA if suelta else RADIO_BULTO
	col.shape = forma
	var ancla: Vector2 = info["ancla"]
	var hacia_suelo: Vector2 = -ancla.normalized() if ancla.length() > 0.5 else Vector2.ZERO
	col.position = Vector2(0.0, 2.0) if suelta else ancla + hacia_suelo * 6.0
	cuerpo.add_child(col)
	nodo.add_child(cuerpo)
