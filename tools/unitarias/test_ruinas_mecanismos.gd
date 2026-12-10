extends "res://tools/unitarias/caso.gd"
# EL PUZLE DE LAS RUINAS SE GENERA AL ABRIRSE (10/12; scripts/world/ruinas_puzle_sitios.gd y ruinas_acertijo.gd). En muchos
# pisos y con dados distintos: los de pared en la fila de arriba de su sala con el MURO encima, uno por sala y nunca en la del
# cofre; las palancas seguidas en una pared; las placas en el suelo libre; la nota en otra sala; nada encima de lo que pone
# el ambiente. Con otro dado SALE OTRO (no viene de base). El acertijo nunca dice el nombre de lo que hay que tocar.

const _TRuinas := preload("res://scripts/world/ruinas_trazado.gd")
const _Sitios := preload("res://scripts/world/ruinas_puzle_sitios.gd")
const _Acertijo := preload("res://scripts/world/ruinas_acertijo.gd")
const PISOS := [[100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3], [134, 80, 24, Vector2i(10, 8), Vector2i(18, 12), 4]]
const SEMILLAS := [1, 7, 99, 1234, 4242, 31337, 2024, 555]


func _gen(p: Array, sem: int) -> DungeonGenerator:
	var antes: bool = _TRuinas.encendidas
	_TRuinas.encendidas = true
	var g := DungeonGenerator.new()
	g.generar(p[0], p[1], sem, p[2], p[3], p[4], p[5])
	_TRuinas.encendidas = antes
	return g


func _sala_de(r: Dictionary, c: Vector2i) -> int:
	for k in (r["salas"] as Array).size():
		if (r["salas"][k] as Rect2i).has_point(c):
			return k
	return -1


func test_sitios_al_abrir() -> void:
	var total: int = 0
	var con_palancas: int = 0
	var con_libros: int = 0
	for p in PISOS:
		for s in SEMILLAS:
			var g := _gen(p, s)
			for i in g.ruinas.size():
				var r: Dictionary = g.ruinas[i]
				if int(r["cofre"]) < 0:
					continue
				var rng := RandomNumberGenerator.new()
				rng.seed = s * 13 + i
				var sit: Dictionary = _Sitios.elegir(g, i, rng)
				total += 1
				var salas_pared: Dictionary = {}
				for c in sit["pared"]:
					var k: int = _sala_de(r, c)
					cierto(k >= 0 and c.y == (r["salas"][k] as Rect2i).position.y, "semilla %d: en la fila de arriba de su sala" % s)
					cierto(g.es_suelo(c) and g.es_solido(c + Vector2i.UP), "semilla %d: suelo delante y MURO encima" % s)
					cierto(k != int(r["cofre"]), "semilla %d: nunca en la sala del cofre" % s)
					cierto(not salas_pared.has(k), "semilla %d: uno por sala" % s)
					salas_pared[k] = true
				var pal: Array = sit["palancas"]
				for j in range(1, pal.size()):
					cierto(pal[j] == pal[j - 1] + Vector2i(1, 0), "semilla %d: las palancas seguidas" % s)
				for c in pal:
					cierto(g.es_suelo(c) and g.es_solido(c + Vector2i.UP), "semilla %d: palanca con muro encima" % s)
				for c in sit["placas"]:
					cierto(g.es_suelo(c), "semilla %d: la placa en el suelo" % s)
				var ocupa: Dictionary = _Sitios._ocupadas(g, i)
				for c in sit["pared"] + pal + sit["placas"]:
					cierto(not ocupa.has(c), "semilla %d: nada encima del ambiente" % s)
				if pal.size() >= 3:
					con_palancas += 1
				if (sit["pared"] as Array).size() >= 2:
					con_libros += 1
				if sit["nota"] != Vector2i(-1, -1):
					cierto(g.es_suelo(sit["nota"]) and _sala_de(r, sit["nota"]) != int(r["cofre"]), "semilla %d: la nota en suelo, fuera del cofre" % s)
	cierto(total > 0, "hay ruinas con puzle")
	cierto(con_palancas * 10 >= total * 7, "casi siempre caben las palancas (%d de %d)" % [con_palancas, total])
	cierto(con_libros * 10 >= total * 7, "casi siempre caben los libros (%d de %d)" % [con_libros, total])


func test_cada_apertura_otro_puzle() -> void:
	var g := _gen(PISOS[1], 31337)
	var distintos: int = 0
	var n: int = 0
	for i in g.ruinas.size():
		if int(g.ruinas[i]["cofre"]) < 0:
			continue
		var a := RandomNumberGenerator.new()
		a.seed = 1
		var b := RandomNumberGenerator.new()
		b.seed = 2
		n += 1
		if str(_Sitios.elegir(g, i, a)) != str(_Sitios.elegir(g, i, b)):
			distintos += 1
	cierto(n > 0 and distintos == n, "con otro dado sale otro puzle (%d de %d)" % [distintos, n])


func test_acertijo_no_dice_el_nombre() -> void:
	var cosas: Array = _Acertijo.PISTAS.keys()
	for sem in 60:
		var orden: Array = [cosas[sem % 4], cosas[(sem + 1) % 4], cosas[(sem + 2) % 4]] if sem % 2 == 0 \
			else [cosas[4 + sem % 3], cosas[4 + (sem + 1) % 3], cosas[4 + (sem + 2) % 3]]
		var t: String = _Acertijo.texto(orden, sem)
		cierto(t.length() > 20 and t[0] == t[0].to_upper(), "semilla %d: texto con su mayuscula" % sem)
		cierto(not t.contains(" a el "), "semilla %d: 'al', no 'a el'" % sem)
		var palabras: PackedStringArray = t.to_lower().replace(".", " ").replace(",", " ").replace(";", " ").split(" ", false)
		for c in cosas:
			cierto(not palabras.has(String(c)), "semilla %d: no dice '%s': %s" % [sem, c, t])
		igual(t, _Acertijo.texto(orden, sem), "semilla %d: misma nota con la misma semilla" % sem)


func test_notas_de_libros_y_palancas() -> void:
	for rumbo in _Acertijo.RUMBOS:
		var t: String = _Acertijo.texto_libros(rumbo, 3)
		cierto(t.length() > 20 and not t.contains(rumbo), "libros: pista sin decir '%s': %s" % [rumbo, t])
	var t2: String = _Acertijo.texto_palancas([true, false, false, true], 5)
	cierto(t2.contains("la primera duerme") and t2.contains("la segunda vela") and t2.contains("la cuarta duerme"),
		"palancas: la combinacion se puede leer: %s" % t2)
