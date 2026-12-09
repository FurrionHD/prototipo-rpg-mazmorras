extends "res://tools/unitarias/caso.gd"
# EL COFRE DE LAS RUINAS (fase 6d): la tirada de cofres por jugadores ("como en el wow"), lo que lleva dentro (4-6 cristales
# del guardian, normales o intactos, y el saco sellado del tier del piso), que el saco pesa y se pierde al caer, y que
# abrirlo quita un saco y da una pieza de equipo de su tier con la rareza del intacto (raro o mas).

const _Sala := preload("res://scripts/net/red/ruinas_cofres_sala.gd")
const _Ops := preload("res://scripts/core/game/cartera_ops_ruinas.gd")


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	return r


func test_cuantos_cofres_por_jugadores() -> void:
	var rng := _rng()
	var esperado := {1: [1, 1], 2: [1, 2], 3: [1, 3], 4: [2, 4], 7: [2, 4]}
	for j in esperado:
		var vistos: Dictionary = {}
		for _i in 2000:
			var n: int = _Sala.cuantos(rng, j)
			vistos[n] = int(vistos.get(n, 0)) + 1
			cierto(n >= esperado[j][0] and n <= esperado[j][1], "%d jugadores: %d cofres fuera de su tabla" % [j, n])
		for n in range(esperado[j][0], esperado[j][1] + 1):
			cierto(vistos.has(n), "%d jugadores: salen %d cofres alguna vez" % [j, n])
	var tres: Dictionary = {}
	for _i in 4000:
		var n: int = _Sala.cuantos(rng, 3)
		tres[n] = int(tres.get(n, 0)) + 1
	cierto(absf(float(tres.get(2, 0)) / 4000.0 - 0.5) < 0.05, "3 jugadores: 2 cofres la mitad de las veces")


func test_lo_que_lleva_un_cofre() -> void:
	var rng := _rng()
	for p in [1, 6, 7, 12, 15]:
		var c: Array = _Sala.contenido(rng, 5, p)
		var n: int = int(c[1]) + int(c[2])
		cierto(n >= 4 and n <= 6, "piso %d: entre 4 y 6 cristales (%d)" % [p, n])
		igual(int(c[3]), mini(p, 12), "piso %d: el saco de su piso (el 12 como mucho)" % p)
		igual(_Sala.piso_de(_Sala.botin_de(int(c[3]))), mini(p, 12), "piso %d: el saco sabe de que piso es" % p)


func test_el_saco_va_a_la_bolsa_y_se_pierde() -> void:
	Game.partidas.nueva_partida("Prueba")
	cierto(bool(_Ops.cofre([4, 3, 2, 8]).get("ok", false)), "la sala mete lo del cofre")
	igual(Game.cristales.total(), 5, "los 5 cristales")
	igual(Game.cristales.cantidad_de(_cri(4, Cristal.Calidad.INTACTO)), 2, "2 intactos")
	var saco: MaterialData = _Sala.botin_de(8)
	igual(Game.bolsa.cantidad(saco), 1, "el saco del piso 8 en la bolsa")
	cierto(Game.bolsa.peso() > saco.peso_base * 0.5, "el saco pesa (%s kg)" % Game.bolsa.peso())
	Game.muerte.perder_botin_por_muerte(Game.muerte.RUINAS_PERDIDA)
	igual(Game.bolsa.cantidad(saco), 0, "al caer dentro, el saco se pierde")


func test_abrir_el_saco() -> void:
	Game.partidas.nueva_partida("Prueba")
	_Ops.cofre([1, 4, 0, 5])
	igual(bool(_Ops.abrir_botin([4]).get("ok", true)), false, "sin saco del piso 4 no se abre")
	var r: Dictionary = _Ops.abrir_botin([5])
	cierto(bool(r.get("ok", false)), "se abre el del piso 5")
	igual(int(r.get("res", 0)), 5, "y dice su piso")
	igual(Game.bolsa.cantidad(_Sala.botin_de(5)), 0, "el saco se gasta")
	igual(bool(_Ops.abrir_botin([5]).get("ok", true)), false, "no hay otro")


# (el jefe 09/12) de su tier, de epico a pristino y mejor cuanto mas abajo en el tier; en el 5o y 6o del tier, a veces del
# tier siguiente con rarezas mas bajas (en el 11 y el 12, acero).
func test_la_pieza_segun_el_piso() -> void:
	var rng := _rng()
	var N := 4000
	var vistas: Dictionary = {}
	for piso in range(1, 13):
		var tier: int = 1 + (piso - 1) / 6
		var puesto: int = (piso - 1) % 6
		var sig: int = 0
		var pristinos: int = 0
		for _i in N:
			var p: Array = _Sala.pieza(rng, piso)
			if not vistas.has(p[0]):   # cada plantilla UNA vez: load() sin nadie que la guarde la relee (6 ms; 48.000 = 5 min)
				vistas[p[0]] = true
				cierto(load(p[0]) != null, "la plantilla %s existe" % p[0])
			if int(p[2]) == tier:
				cierto(int(p[1]) >= Upgrades.Rareza.EPICO, "piso %d: de su tier, epico o mas (%d)" % [piso, int(p[1])])
				if int(p[1]) == Upgrades.Rareza.PRISTINO:
					pristinos += 1
			else:
				igual(int(p[2]), tier + 1, "piso %d: si no es de su tier, del siguiente" % piso)
				sig += 1
				var desde: int = Upgrades.Rareza.POCO_COMUN if puesto == 4 else Upgrades.Rareza.RARO
				cierto(int(p[1]) >= desde and int(p[1]) <= desde + 4, "piso %d: el tier siguiente, rareza en su tramo" % piso)
		var esperado: float = 0.25 if puesto == 4 else (0.4 if puesto == 5 else 0.0)
		cierto(absf(float(sig) / N - esperado) < 0.03, "piso %d: del tier siguiente el %d %% (%d de %d)" % [piso, int(esperado * 100), sig, N])
		cierto(pristinos > 0, "piso %d: alguna vez sale pristino" % piso)
	# mejor cuanto mas abajo: el pristino del 1o al 6o puesto
	var en_1: int = 0
	var en_4: int = 0
	for _i in N:
		en_1 += int(int(_Sala.pieza(rng, 7)[1]) == Upgrades.Rareza.PRISTINO)
		en_4 += int(int(_Sala.pieza(rng, 10)[1]) == Upgrades.Rareza.PRISTINO)
	cierto(en_4 > en_1, "el pristino sale mas en el 10 (%d) que en el 7 (%d)" % [en_4, en_1])


func _cri(cat: int, cal: int) -> Cristal:
	var c := Cristal.new()
	c.categoria = cat
	c.calidad = cal
	return c
