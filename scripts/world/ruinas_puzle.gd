# ============================================================
# EL PUZLE DE CADA RUINA (fase 6b, 09/12; memoria ideas-mazmorra-tras-optimizacion): una sala, LA DEL COFRE, con TODAS sus
# entradas cerradas por BARROTES que salen del suelo, y una PALANCA en otra sala que los hunde. Solo datos, en el
# diccionario de la ruina (ruinas_trazado lo llama al hacer cada una):
#   r["cofre"]    indice de la sala del cofre en r["salas"] (-1 = esta ruina no lleva puzle)
#   r["entradas"] [{"celdas": [Vector2i], "rect": Rect2i, "frente": bool}]  las celdas de pasillo pegadas a la sala;
#                 frente = la pared va de lado a lado (la entrada esta arriba o abajo de la sala), si no, de lado
#   r["palanca"]  una sala sin tema de ambiente (la de la antigua palanca; 10/12: el puzle NO viene de base: lo genera la
#                 sala en cada apertura con scripts/world/ruinas_puzle_sitios.gd)
# La sala del cofre NUNCA es la portal (la 0), y con sus barrotes echados todo lo demas sigue unido desde el tapon: la
# palanca siempre se alcanza sin pasar por ella. Su propio dado (por el ancla): no cambia nada de lo ya trazado.
# Lo pinta y lo hace chocar scripts/world/piso/ruinas_barrotes.gd; lo abre la sala (net_ruinas). Sin class_name: preload.
# ============================================================
extends RefCounted

const MAX_ENTRADA := 4   # celdas: mas es un pasillo que corre pegado a la sala (no una puerta): esa sala no vale
const VECINOS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func trazar(r: Dictionary) -> void:
	r["cofre"] = -1
	r["entradas"] = []
	r["palanca"] = -1
	var salas: Array = r["salas"]
	var celdas: Dictionary = {}
	for c in r["celdas"]:
		celdas[c] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r["ancla"].x) * 7919 + int(r["ancla"].y) * 104729 + 31
	# las que valen: con sus entradas cerradas, lo demas sigue unido
	var validas: Array = []
	for k in range(1, salas.size()):
		var ent: Array = entradas(salas[k], celdas)
		if not ent.is_empty() and _puertas(ent) and _resto_unido(r, celdas, salas[k], ent):
			validas.append(k)
	if validas.is_empty():
		return
	# la mas lejos del tapon (que haya que recorrer la ruina)
	var boca: Vector2 = Vector2((r["tapon"] as Array)[0])
	validas.sort_custom(func(a, b): return Vector2((salas[a] as Rect2i).get_center()).distance_squared_to(boca) \
		> Vector2((salas[b] as Rect2i).get_center()).distance_squared_to(boca))
	var cofre: int = validas[0]
	var otras: Array = []
	for k in range(1, salas.size()):
		if k != cofre:
			otras.append(k)
	r["cofre"] = cofre
	r["entradas"] = entradas(salas[cofre], celdas)
	r["palanca"] = otras[rng.randi_range(0, otras.size() - 1)] if not otras.is_empty() else 0


# Las entradas de una sala: las celdas de suelo de la ruina que no son de la sala y tocan su borde, juntas por lado.
static func entradas(s: Rect2i, celdas: Dictionary) -> Array:
	var por_lado: Dictionary = {}   # "n|s|o|e" -> {celda: true}
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			var c := Vector2i(x, y)
			for v in VECINOS:
				var f: Vector2i = c + v
				if s.has_point(f) or not celdas.has(f):
					continue
				var lado: String = "n" if v.y < 0 else ("s" if v.y > 0 else ("o" if v.x < 0 else "e"))
				if not por_lado.has(lado):
					por_lado[lado] = {}
				por_lado[lado][f] = true
	var out: Array = []
	for lado in ["n", "s", "o", "e"]:
		if not por_lado.has(lado):
			continue
		# cada tramo seguido es una entrada
		var resto: Dictionary = por_lado[lado].duplicate()
		while not resto.is_empty():
			var semilla: Vector2i = resto.keys()[0]
			var grupo: Array = [semilla]
			resto.erase(semilla)
			var i: int = 0
			while i < grupo.size():
				for v in VECINOS:
					var f: Vector2i = grupo[i] + v
					if resto.has(f):
						resto.erase(f)
						grupo.append(f)
				i += 1
			var rect := Rect2i(grupo[0], Vector2i.ONE)
			for c in grupo:
				rect = rect.merge(Rect2i(c, Vector2i.ONE))
			out.append({"celdas": grupo, "rect": rect, "frente": lado == "n" or lado == "s"})
	return out


static func _puertas(ent: Array) -> bool:
	for e in ent:
		if (e["celdas"] as Array).size() > MAX_ENTRADA:
			return false
	return true


# Sin la sala ni sus entradas, ¿se llega desde el tapon a todo lo demas de la ruina?
static func _resto_unido(r: Dictionary, celdas: Dictionary, s: Rect2i, ent: Array) -> bool:
	var fuera: Dictionary = {}
	for e in ent:
		for c in e["celdas"]:
			fuera[c] = true
	var total: int = 0
	for c in celdas:
		if not s.has_point(c) and not fuera.has(c):
			total += 1
	var ini: Vector2i = (r["tapon"] as Array)[0]
	var visto: Dictionary = {ini: true}
	var cola: Array = [ini]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_back()
		for v in VECINOS:
			var f: Vector2i = c + v
			if visto.has(f) or not celdas.has(f) or s.has_point(f) or fuera.has(f):
				continue
			visto[f] = true
			cola.append(f)
	return visto.size() == total
