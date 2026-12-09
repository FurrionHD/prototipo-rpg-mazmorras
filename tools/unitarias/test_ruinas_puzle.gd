extends "res://tools/unitarias/caso.gd"
# EL PUZLE DE LAS RUINAS (scripts/world/ruinas_puzle.gd, fase 6b): en muchos pisos, cada ruina con su sala del cofre
# (nunca la portal), sus entradas pegadas a la sala, la palanca en otra sala y, con los barrotes echados, todo lo demas
# unido desde el tapon.

const _TRuinas := preload("res://scripts/world/ruinas_trazado.gd")
const _Puzle := preload("res://scripts/world/ruinas_puzle.gd")
const PISOS := [[100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3], [134, 80, 24, Vector2i(10, 8), Vector2i(18, 12), 4]]
const SEMILLAS := [1, 7, 99, 1234, 4242, 31337, 2024, 555]


func _gen(p: Array, sem: int) -> DungeonGenerator:
	var antes: bool = _TRuinas.encendidas
	_TRuinas.encendidas = true
	var g := DungeonGenerator.new()
	g.generar(p[0], p[1], sem, p[2], p[3], p[4], p[5])
	_TRuinas.encendidas = antes
	return g


func test_cada_ruina_lleva_su_puzle() -> void:
	var con: int = 0
	var total: int = 0
	for p in PISOS:
		for s in SEMILLAS:
			for r in _gen(p, s).ruinas:
				total += 1
				if int(r["cofre"]) < 0:
					continue
				con += 1
				cierto(int(r["cofre"]) != 0, "semilla %d: el cofre nunca en la sala portal" % s)
				cierto(int(r["palanca"]) != int(r["cofre"]), "semilla %d: la palanca en otra sala" % s)
				cierto(not (r["entradas"] as Array).is_empty(), "semilla %d: la sala del cofre tiene entradas" % s)
				var sala: Rect2i = r["salas"][int(r["cofre"])]
				for e in r["entradas"]:
					cierto((e["celdas"] as Array).size() <= _Puzle.MAX_ENTRADA, "semilla %d: entradas como puertas, no pasillos pegados" % s)
					for c in e["celdas"]:
						cierto(not sala.has_point(c) and sala.grow(1).has_point(c), "semilla %d: la entrada pegada a la sala" % s)
				var celdas: Dictionary = {}
				for c in r["celdas"]:
					celdas[c] = true
				cierto(_Puzle._resto_unido(r, celdas, sala, r["entradas"]), "semilla %d: con los barrotes echados, lo demas unido" % s)
	cierto(con * 10 >= total * 9, "casi todas las ruinas llevan puzle (%d de %d)" % [con, total])


func test_misma_semilla_mismo_puzle() -> void:
	var a := _gen(PISOS[0], 4242)
	var b := _gen(PISOS[0], 4242)
	for i in a.ruinas.size():
		igual([a.ruinas[i]["cofre"], a.ruinas[i]["palanca"], (a.ruinas[i]["entradas"] as Array).size()],
			[b.ruinas[i]["cofre"], b.ruinas[i]["palanca"], (b.ruinas[i]["entradas"] as Array).size()], "ruina %d igual" % i)
