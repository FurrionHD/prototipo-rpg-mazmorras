# ============================================================
# CADA MADERA, SU ARBOL (08/12, el jefe: "cada tipo de arbol es un tipo"; "que los arboles salgan en zonas donde el suelo
# no sea de piedra"). El dibujo horneado de tools/hornear_arboles.py (assets/sprites/recolectables/arboles/), elegido por
# el TIER y el SUB-TIER de la madera (el orden de materiales_taller._MADERAS); la version y el espejo salen de la CELDA,
# asi que el invitado y la sala ven el mismo arbol sin que viaje nada. La tierra de debajo la pone el piso
# (scripts/world/piso/bosquecillos.gd).
# (tema de resource_node.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const CARPETA := "res://assets/sprites/recolectables/arboles/"
const NOMBRES := ["t1_comun", "t1_de_veta", "t1_anillada", "t2_dura", "t2_ferrea", "t2_petrificada",
	"t3_negra", "t3_calcinada", "t3_latente"]
const VERSIONES := 6   # (08/12) los portes de tools/arte_arboles_portes.py: bajo, medio, alto, ramas, medio, alto
const ARTE := 2.0                # 1 px de arte = 2 de mundo
const PIES := Vector2(32, 80)    # donde pisa el tronco en el lienzo (arte_arboles_portes.PX, PY)
const BAJA := 6.0
const RADIO_TRONCO := 9.0        # lo que choca el tronco (px de mundo)                # el pie, un poco por debajo del centro de la celda (como los recolectables de siempre)

static var _cache: Dictionary = {}


static func indice(m: MaterialData) -> int:
	if m == null:
		return 0
	return (clampi(m.tier, 1, 3) - 1) * 3 + clampi(m.forma_recolectable(), 0, 2)


# El petrificado es de piedra: sale en la roca, sin tierra (lo mira bosquecillos.gd).
static func es_de_piedra(m: MaterialData) -> bool:
	return m != null and NOMBRES[indice(m)] == "t2_petrificada"


static func pintar(nodo: Node2D, m: MaterialData, celda: Vector2i) -> Sprite2D:
	if m == null:
		return null
	var h: int = absi(hash([celda.x, celda.y, 7]))
	var ruta: String = CARPETA + "%s_%d.png" % [NOMBRES[indice(m)], h % VERSIONES]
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
	# (08/12, el jefe: "los pilares y otras cosas tienen hitbox?") EL TRONCO CHOCA: un circulo pequeño en su pie (la copa
	# no: por detras se pasa y la copa te tapa). No es roca en el generador porque el arbol nace con el piso ya hecho.
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ChoqueTronco"
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = RADIO_TRONCO
	col.shape = forma
	col.position = Vector2(0.0, BAJA - 4.0)
	cuerpo.add_child(col)
	nodo.add_child(cuerpo)
	return s


# (08/12, el jefe: "los enemigos andan por detras del arbol pero se les ve por encima del sprite") delante o detras de
# los PERSONAJES y tambien de los ENEMIGOS: Game.z_frente_a_personajes solo mira a los aliados, y sin uno cerca el
# arbol se quedaba a la altura de todos y mandaba el orden de la escena (el bicho encima). La misma regla, con el mas
# cercano de los dos grupos. La usan los arboles (resource_node) y los objetos grandes (piso/ambiente_bulto.gd).
static func z_frente(nodo: Node2D, cerca: Vector2, margen: float) -> int:
	# (08/12, el jefe con el grupo entero alrededor de un arbol) con varios cerca, uno solo no vale: si ALGUNO esta detras,
	# el arbol va delante (la copa le tapa); si todos estan delante, detras. Los de delante no se tapan: el tronco choca
	# (no se puede estar pegado a el por delante) y la copa queda por encima de sus cabezas.
	var p: Vector2 = nodo.global_position
	var hay: bool = false
	for grupo in [&"aliado", &"enemy"]:
		for n in nodo.get_tree().get_nodes_in_group(grupo):
			var a := n as Node2D
			if a == null or not a.visible:
				continue
			var d: Vector2 = (a.global_position - p).abs()
			if d.x < cerca.x and d.y < cerca.y:
				hay = true
				if p.y > a.global_position.y + margen:
					return Game.Z_PERSONAJES + Game.Z_DELANTE_DE_PERSONAJES
	return Game.Z_PERSONAJES + Game.Z_DETRAS_DE_PERSONAJES if hay else Game.Z_PERSONAJES
