extends "res://tools/unitarias/caso.gd"
# LAS RUINAS (scripts/world/ruinas_trazado.gd, fase 1 de las zonas secretas): con la cueva de verdad de DungeonGenerator,
# en muchos pisos: que salen, que no tocan la cueva salvo por su tapon, que todo su suelo se alcanza desde el tapon, que
# la cueva no cambia (solo se desplaza) y que apagadas no hay nada.

const _TRuinas := preload("res://scripts/world/ruinas_trazado.gd")
const PISOS := [[100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3], [134, 80, 24, Vector2i(10, 8), Vector2i(18, 12), 4]]
const SEMILLAS := [1, 7, 99, 1234, 4242, 31337, 2024, 555]


func _gen(p: Array, sem: int, con: bool) -> DungeonGenerator:
	var antes: bool = _TRuinas.encendidas
	_TRuinas.encendidas = con
	var g := DungeonGenerator.new()
	g.generar(p[0], p[1], sem, p[2], p[3], p[4], p[5])
	_TRuinas.encendidas = antes
	return g


func _suelo(g: DungeonGenerator, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < g.ancho and c.y < g.alto and g.solido[c.y * g.ancho + c.x] == 0


func test_apagadas_no_cambian_nada() -> void:
	var g := _gen(PISOS[0], 1234, false)
	cierto(g.ruinas.is_empty(), "apagadas: sin ruinas")
	igual(g.ancho, 100, "apagadas: el mapa no crece")


func test_salen_y_son_como_se_pidio() -> void:
	for p in PISOS:
		for s in SEMILLAS:
			var g := _gen(p, s, true)
			cierto(g.ruinas.size() >= 2 and g.ruinas.size() <= 3, "semilla %d: 2 o 3 ruinas (salen %d)" % [s, g.ruinas.size()])
			var lados: Dictionary = {}
			for r in g.ruinas:
				var n: int = (r["salas"] as Array).size()
				cierto(n >= 4 and n <= 6, "semilla %d: 4-6 salas (salen %d)" % [s, n])
				igual((r["tapon"] as Array).size(), _TRuinas.ANCHO * _TRuinas.TAPON, "semilla %d: el tapon entero" % s)
				cierto(not lados.has(r["lado"]), "semilla %d: una ruina por lado" % s)
				lados[r["lado"]] = true


func test_no_tocan_la_cueva_salvo_el_tapon() -> void:
	for p in PISOS:
		for s in SEMILLAS:
			var g := _gen(p, s, true)
			for r in g.ruinas:
				var tapon: Dictionary = {}
				for c in r["tapon"]:
					tapon[c] = true
				var toca_tapon: bool = false
				for c in r["celdas"]:
					# (fase 2) su suelo ya es suelo de la rejilla; el tapon sigue siendo roca (cerrada)
					igual(_suelo(g, c), not tapon.has(c), "semilla %d: suelo la ruina, roca el tapon (%s)" % [s, c])
					for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var v: Vector2i = c + d
						if _suelo(g, v) and g.ruina_de.get(v, -1) != g.ruinas.find(r):
							cierto(tapon.has(c), "semilla %d %s: solo el tapon da a la cueva (%s)" % [s, r["lado"], c])
							toca_tapon = true
				cierto(toca_tapon, "semilla %d %s: el tapon da a una sala de la cueva" % [s, r["lado"]])


func test_todo_se_alcanza_desde_el_tapon() -> void:
	for p in PISOS:
		for s in SEMILLAS:
			var g := _gen(p, s, true)
			for r in g.ruinas:
				var suyas: Dictionary = {}
				for c in r["celdas"]:
					suyas[c] = true
				var visto: Dictionary = {(r["tapon"] as Array)[0]: true}
				var cola: Array = [(r["tapon"] as Array)[0]]
				while not cola.is_empty():
					var c: Vector2i = cola.pop_back()
					for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if suyas.has(c + d) and not visto.has(c + d):
							visto[c + d] = true
							cola.append(c + d)
				igual(visto.size(), suyas.size(), "semilla %d %s: todo su suelo unido" % [s, r["lado"]])


func test_la_cueva_no_cambia() -> void:
	for s in SEMILLAS:
		var sin := _gen(PISOS[0], s, false)
		var con := _gen(PISOS[0], s, true)
		var off := Vector2i((con.ancho - sin.ancho) if _hay(con, "izq") else 0, (con.alto - sin.alto) if _hay(con, "arr") else 0)
		if _hay(con, "izq") and _hay(con, "der"):
			off.x = _TRuinas.BANDA
		if _hay(con, "arr") and _hay(con, "aba"):
			off.y = _TRuinas.BANDA
		var mal: int = 0
		for y in sin.alto:
			for x in sin.ancho:
				if con.ruina_de.has(Vector2i(x, y) + off):
					continue   # (fase 2) el pasillo inicial cruza el cinturon de roca de la cueva
				if sin.solido[y * sin.ancho + x] != con.solido[(y + off.y) * con.ancho + (x + off.x)]:
					mal += 1
		igual(mal, 0, "semilla %d: la cueva es la misma, desplazada %s" % [s, off])
		igual(con.salas.size(), sin.salas.size(), "semilla %d: las mismas salas" % s)


func test_misma_semilla_mismas_ruinas() -> void:
	var a := _gen(PISOS[1], 4242, true)
	var b := _gen(PISOS[1], 4242, true)
	igual(a.ruinas.size(), b.ruinas.size(), "mismas ruinas")
	for i in a.ruinas.size():
		igual(a.ruinas[i]["salas"], b.ruinas[i]["salas"], "mismas salas en la ruina %d" % i)
		igual(a.ruinas[i]["estilo"], b.ruinas[i]["estilo"], "mismo estilo en la ruina %d" % i)


func test_zonas_de_ruina() -> void:
	var g := _gen(PISOS[0], 1234, true)
	var salas: int = 0
	for z in g.zonas:
		if z["tipo"] == "ruina":
			salas += 1
			cierto(not (z["celdas"] as Array).is_empty(), "cada sala de ruina tiene celdas")
	var esperadas: int = 0
	for r in g.ruinas:
		esperadas += (r["salas"] as Array).size()
	igual(salas, esperadas, "una zona 'ruina' por sala")
	for z in g.zonas:
		if z["tipo"] == "sala" or z["tipo"] == "pasillo":
			for c in z["celdas"]:
				cierto(not g.ruina_de.has(c), "ninguna celda de la cueva en la huella de una ruina")


func _hay(g: DungeonGenerator, lado: String) -> bool:
	for r in g.ruinas:
		if r["lado"] == lado:
			return true
	return false
