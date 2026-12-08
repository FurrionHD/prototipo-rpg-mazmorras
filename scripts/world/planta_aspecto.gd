# ============================================================
# LAS PLANTAS QUE SALEN DE LAS GRIETAS DEL SUELO (08/12, el jefe: "las plantas pueden salir de grietas en el suelo de
# piedra, no siempre en las zonas de hierba como los arboles"; "estan bien insanos, molan mucho mas que antes"). El dibujo
# horneado de tools/hornear_plantas.py (assets/sprites/recolectables/plantas/), elegido por el TIER y el SUB-TIER de la
# planta (las nueve de resources/world/plantas.tres) y con la grieta en la piedra de SU tramo; la version y el espejo
# salen de la CELDA, asi que el invitado y la sala ven la misma planta sin que viaje nada.
# (tema de resource_node.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const CARPETA := "res://assets/sprites/recolectables/plantas/"
const NOMBRES := ["hierba_palida", "raiz_amarga", "sanguinaria", "moho_simas", "raiz_umbria", "liquen_abisal",
	"musgo_ciego", "zarza_retorcida", "flor_de_sima"]
const VERSIONES := 8   # (08/12, el jefe: "16 opciones en vez de 4") x2 con el espejo = 16
const ARTE := 2.0
const PIES := Vector2(24, 38)    # donde nace de la grieta, en el lienzo (arte_plantas_ideas.PX, PY)
const BAJA := 6.0

static var _cache: Dictionary = {}


static func pintar(nodo: Node2D, m: MaterialData, celda: Vector2i, tramo: String) -> Sprite2D:
	if m == null:
		return null
	var i: int = (clampi(m.tier, 1, 3) - 1) * 3 + clampi(m.forma_recolectable(), 0, 2)
	var h: int = absi(hash([celda.x, celda.y, 11]))
	var ruta: String = CARPETA + "%s_%s_%d.png" % ["cueva" if tramo == "cueva" else "roca", NOMBRES[i], h % VERSIONES]
	if not _cache.has(ruta):
		_cache[ruta] = load(ruta) if ResourceLoader.exists(ruta) else null
	var tex: Texture2D = _cache[ruta]
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	s.centered = false
	s.flip_h = (h / VERSIONES) % 2 == 1
	var pies_x: float = (float(tex.get_width()) - PIES.x) if s.flip_h else PIES.x
	s.position = Vector2(-pies_x * ARTE, -PIES.y * ARTE + BAJA)
	nodo.add_child(s)
	return s
