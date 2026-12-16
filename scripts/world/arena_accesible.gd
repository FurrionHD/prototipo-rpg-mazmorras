# ============================================================
# LA ARENA NO SE METE DONDE NO SE LLEGA (16/12, playtest 0.16: "la arena entra en la sala secreta con la verja cerrada").
# Para el trazado (DungeonGenerator) una verja echada y el tapon de una ruina cerrada son SUELO, porque se abren. Aqui, y
# solo mientras se calcula o se dibuja el borde de una arena, se TAPIAN: cuentan como roca (la arena se para en ellas, busca
# el sitio que le falte por otro lado y no hay salida por ahi). Y de lo que salga se quita lo que no se alcance ANDANDO
# desde donde empieza la pelea (una sala se recorta en rectangulo y podia coger lo de detras de un muro).
# Lo llaman core/game/arena_mapa.gd (la forma) y world/arena_combate.gd (el borde, tambien en los espejos: cada maquina
# tiene los barrotes como los manda la sala). Sin class_name: por preload.
# ============================================================
extends RefCounted

const _ABIERTA := 3   # ruinas_tapon.gd: enum {CERRADA, TIEMBLA, ABRE, ABIERTA, CIERRA}
const CRUZ: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


# Las celdas de suelo por las que AHORA no se pasa: los barrotes echados y el tapon de las ruinas cerradas.
static func cerradas(piso: Node) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var gen = piso.get("gen") if piso != null else null
	var geo = piso.get("_geo") if piso != null else null
	if gen == null or geo == null or gen.ruinas.is_empty():
		return out
	var tapon = (geo as Node).get_node_or_null("RuinasTapon")
	var barrotes = (geo as Node).get_node_or_null("RuinasBarrotes")
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		if tapon != null and tapon.estado(i) != _ABIERTA:
			for c in r["tapon"]:
				out.append(c)
		if barrotes != null and barrotes.lleva_puzle(i) and not barrotes.abiertos(i):
			for e in r["entradas"]:
				for c in e["celdas"]:
					out.append(c)
	return out


# Las pone de roca y devuelve las que ha cambiado, para destapiar(). Siempre en pareja y sin await en medio.
static func tapiar(piso: Node) -> Array[Vector2i]:
	var cambiadas: Array[Vector2i] = []
	for c in cerradas(piso):
		if piso.gen.es_suelo(c):
			piso.gen.solido[c.y * piso.gen.ancho + c.x] = 1
			cambiadas.append(c)
	return cambiadas


static func destapiar(piso: Node, cambiadas: Array[Vector2i]) -> void:
	for c in cambiadas:
		piso.gen.solido[c.y * piso.gen.ancho + c.x] = 0


# ArenaCalculo.forma_de_arena con lo cerrado tapiado y sin lo inalcanzable.
static func forma(piso: Node, semilla_px: Vector2, deseado: Vector2i, dentro_px: Array) -> Dictionary:
	var puestas: Array[Vector2i] = tapiar(piso)
	var f: Dictionary = ArenaCalculo.forma_de_arena(piso.gen, semilla_px, deseado, false, dentro_px)
	if not puestas.is_empty():
		f = solo_alcanzable(piso.gen, f, semilla_px)
		destapiar(piso, puestas)
	return f


# Quita de la forma el suelo al que no se llega andando desde la semilla, y la roca que no toca nada de lo que queda.
static func solo_alcanzable(gen: DungeonGenerator, f: Dictionary, semilla_px: Vector2) -> Dictionary:
	var rect: Rect2i = f["rect"]
	var semilla: Vector2i = ArenaCalculo._suelo_cerca(gen, ArenaCalculo.celda_de_px(semilla_px))
	if not rect.has_area() or semilla.x < 0:
		return f
	var llega: Dictionary = {semilla: true}
	var pila: Array[Vector2i] = [semilla]
	while not pila.is_empty():
		var c: Vector2i = pila.pop_back()
		for d in CRUZ:
			var v: Vector2i = c + d
			if not llega.has(v) and gen.es_suelo(v):
				llega[v] = true
				pila.append(v)
	var quedan: Array[Vector2i] = []
	var quitadas: int = 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if not ArenaCalculo.en_forma(rect, f["mascara"], c):
				continue
			if llega.has(c) or (gen.es_solido(c) and _toca(llega, c)):
				quedan.append(c)
			else:
				quitadas += 1
	if quitadas == 0 or quedan.is_empty():
		return f
	ArenaCalculo.traza.append("  cerrado: fuera %d celdas a las que no se llega" % quitadas)
	return ArenaCalculo._empaquetar(quedan)


static func _toca(llega: Dictionary, c: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if llega.has(c + Vector2i(dx, dy)):
				return true
	return false
