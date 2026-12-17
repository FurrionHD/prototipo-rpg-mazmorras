# ============================================================
# LOS BOSQUECILLOS (08/12, el jefe: "habra que crear zonas de suelo de tierra para esto"; "los arboles no crecen sobre
# tierra en general"; "puede haber varios arboles juntos en esas zonas, asi no haces tantas zonas de tierra por el mapa;
# eso tambien cambia la generacion de materiales"). La MADERA ya no sale suelta por los pasillos: sale en POCAS manchas
# de tierra con hierba, en las salas (nunca la de entrada ni la de la escalera), de 2 a 4 arboles juntos. El tope del
# piso es el de siempre (max_madera_piso, escalado con el area): lo que cambia es que va agrupado.
# El arbol PETRIFICADO es de piedra: no lleva tierra debajo (sale sobre la roca aunque este en el bosquecillo).
# La tierra se pinta aqui, una imagen por bosquecillo pegada al suelo (encima del musgo, debajo de todo lo demas), y
# solo donde hay suelo de verdad (el campo de la roca suave), asi que no se mete en la pared.
# Todo sale de la semilla del piso: el invitado y la sala ven los mismos bosquecillos.
# (tema de estanque_recolectables.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")

const _TArbol := preload("res://scripts/world/arbol_aspecto.gd")
const _TMena := preload("res://scripts/world/mena_aspecto.gd")   # (su _suelo_en: el campo de la roca suave)
const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")

const POR_BOSQUE := Vector2i(2, 4)   # arboles por bosquecillo
const RADIO := 3.2                   # celdas del centro a las que puede ir un arbol (repartidos por la zona)
const SEPARA := 2                    # entre tronco y tronco, al menos (celdas, en ajedrez)
const PX_CELDA := 16                 # px de arte por celda (la celda mide 32 y el arte va a x2)
const MARGEN := 8                    # celdas alrededor del centro que cubre la imagen de la zona
const SIGMA := 1.1                   # lo que la zona se asegura alrededor de cada tronco (celdas)
# (08/12, el jefe: "si hay muchos juntos el suelo de la ZONA sera de eso, no circulos debajo de cada arbol") La zona es
# UNA mancha grande e irregular (su radio crece con los arboles que lleva); por dentro todo es suelo de bosque.
const ZONA_BASE := 3.6
const ZONA_POR_ARBOL := 0.5

const TIERRA := [Color8(0x1c, 0x14, 0x0e), Color8(0x29, 0x1d, 0x14), Color8(0x36, 0x27, 0x1b), Color8(0x45, 0x33, 0x23)]
const HOJAS := [Color8(0x4a, 0x3a, 0x1e), Color8(0x6b, 0x52, 0x26), Color8(0x3c, 0x4a, 0x22)]   # hojarasca seca
const RAIZ := [Color8(0x24, 0x18, 0x10), Color8(0x45, 0x30, 0x20), Color8(0x5c, 0x42, 0x2c)]
# Bayer 4x4: las bandas pasan de una a otra a cuadros de pixel (como el oscuro a escalones), no a ruido
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


# Pone los bosquecillos del piso. 'er' = el estanque_recolectables (sus _crear_recolectable / _material_del_sitio).
# Devuelve cuantos arboles han nacido.
static func colocar(er, piso, rng: RandomNumberGenerator) -> int:
	var gen: DungeonGenerator = piso.gen
	if piso.tabla_maderas == null or gen.salas.size() < 3:
		return 0
	var tope: int = piso.escala_piso.escalar_con_el_piso(piso.max_madera_piso)
	var entrada: Rect2i = gen.salas[0]
	var escalera: Rect2i = piso.zonas_piso._sala_mas_lejana(entrada)
	var salas: Array = []
	for s in gen.salas:
		if s != entrada and s != escalera:
			salas.append(s)
	for i in range(salas.size() - 1, 0, -1):   # barajadas con el rng del piso: determinista
		var j: int = rng.randi_range(0, i)
		var t = salas[i]
		salas[i] = salas[j]
		salas[j] = t
	var ocupada: Dictionary = piso.salon_jefe._ocupada
	var libre := func(c: Vector2i) -> bool:
		return not gen.es_solido(c) and not ocupada.has(c) and not er.celda_en_estanque(c, 0)
	var sitios: int = 0
	var nacidos: int = 0
	var tramo: String = "cueva" if TerrenoSprites.tramo_de(piso._piso_estilo()) == "cueva" else "roca"
	for s in salas:
		if sitios >= tope:
			break
		await _Trozos.pausa()
		# el centro: una celda con aire alrededor (las 8 vecinas libres)
		var centros: Array = []
		for y in range(s.position.y + 1, s.end.y - 1):
			for x in range(s.position.x + 1, s.end.x - 1):
				var c := Vector2i(x, y)
				var vale: bool = true
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
						Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					if not libre.call(c + d):
						vale = false
						break
				if vale:
					centros.append(c)
		if centros.is_empty():
			continue
		# (08/12) donde hay MUSGO, mejor: el bosquecillo nace de la humedad que ya se ve (y su hierba casa con el musgo).
		# Se queda con uno al azar del tercio de centros con mas musgo alrededor.
		var musgo_d: Dictionary = piso.geometria._celdas_musgo
		var puntos: Array = []
		for c in centros:
			var n: int = 0
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if musgo_d.has(c + Vector2i(dx, dy)):
						n += 1
			puntos.append([n, c.y * 10000 + c.x, c])
		puntos.sort()
		puntos.reverse()
		var centro: Vector2i = puntos[rng.randi_range(0, maxi(0, puntos.size() / 3 - 1))][2]
		var quiere: int = mini(rng.randi_range(POR_BOSQUE.x, POR_BOSQUE.y), tope - sitios)
		var arboles: Array = [centro]
		var huecos: Array = []
		var r: int = ceili(RADIO)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := centro + Vector2i(x, y)
				if Vector2(x, y).length() <= RADIO and c != centro and libre.call(c):
					huecos.append(c)
		while arboles.size() < quiere and not huecos.is_empty():
			var c: Vector2i = huecos.pop_at(rng.randi_range(0, huecos.size() - 1))
			var lejos: bool = true
			for a in arboles:
				if maxi(absi(a.x - c.x), absi(a.y - c.y)) < SEPARA:
					lejos = false
					break
			if lejos:
				arboles.append(c)
		var piedra: Array = []   # los petrificados: sin tierra debajo
		for a in arboles:
			sitios += 1
			if er._crear_recolectable(2, a):
				nacidos += 1
			await _Trozos.pausa()
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					ocupada[a + Vector2i(dx, dy)] = true
			if _TArbol.es_de_piedra(er._material_del_sitio(a, er._nonce_del_sitio(a))):
				piedra.append(a)
		if piedra.size() < arboles.size():
			await _pintar_tierra(piso, centro, arboles, piedra, tramo, rng.randi())
	return nacidos


# EL SUELO DE LA ZONA, como una imagen pegada al suelo del piso (encima del musgo). De fuera a dentro:
#   1) sobre la roca, matas sueltas y hojas caidas, cada vez mas;
#   2) la ALFOMBRA de hierba a grumos (con los colores del MUSGO del piso, asi casa con el que ya hay), que se cierra;
#   3) DENTRO, toda la zona es suelo de bosque: hierba y tierra a MANCHAS GRANDES, con las raices de cada tronco.
# Las bandas pasan de una a otra a cuadros (Bayer) y ondulan con ruido: no hay raya ni corte. Nunca entra en la roca
# (el campo de la roca suave) ni bajo un arbol petrificado.
static func _pintar_tierra(piso, centro: Vector2i, arboles: Array, piedra: Array, tramo: String, sem: int) -> void:
	var gen: DungeonGenerator = piso.gen
	var campo: Image = _TRoca._ultimo_campo
	var hay_campo: bool = campo != null and campo.get_width() == gen.ancho * _TRoca.PUNTOS and campo.get_height() == gen.alto * _TRoca.PUNTOS
	var lado: int = (MARGEN * 2 + 1) * PX_CELDA
	var origen: Vector2 = gen.centro_px(centro) - Vector2(lado, lado)   # en px de mundo (el arte va a x2)
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var ondas := FastNoiseLite.new()   # lo que ondula el borde de la zona
	ondas.seed = sem
	ondas.frequency = 0.035
	ondas.fractal_octaves = 3
	var manchas := FastNoiseLite.new()   # las manchas grandes de tierra y hierba de dentro
	manchas.seed = sem + 2
	manchas.frequency = 0.045
	var grumos := FastNoiseLite.new()   # el grumo pequeño (el tono, los bordes de cada mancha)
	grumos.seed = sem + 1
	grumos.frequency = 0.16
	var rnd := RandomNumberGenerator.new()
	rnd.seed = sem
	var cel: float = float(DungeonGenerator.CELDA)
	var troncos: Array = []
	var medio := Vector2.ZERO
	for a in arboles:
		if not piedra.has(a):
			troncos.append(gen.centro_px(a) + Vector2(0, 6))
		medio += gen.centro_px(a)
	medio /= float(arboles.size())
	var petras: Array = []
	for a in piedra:
		petras.append(gen.centro_px(a) + Vector2(0, 6))
	for c in piso._sitios:   # (08/12) y las PLANTAS, que salen de su grieta en la piedra: la tierra se aparta de ellas
		if int((piso._sitios[c] as Dictionary).get("tipo", -1)) == 1 and gen.centro_px(c).distance_to(gen.centro_px(centro)) < float(MARGEN + 2) * cel:
			petras.append(gen.centro_px(c) + Vector2(0, 6))
	var radio: float = (ZONA_BASE + ZONA_POR_ARBOL * arboles.size()) * cel
	var estira := Vector2(rnd.randf_range(0.85, 1.25), rnd.randf_range(0.75, 1.0))   # ni un circulo
	var musgo: Array = TerrenoSprites._rampa(TerrenoSprites.tramo_de(piso._piso_estilo()), "musgo")
	var f_de := PackedFloat32Array()
	f_de.resize(lado * lado)
	for y in lado:
		await _Trozos.pausa()
		for x in lado:
			var p: Vector2 = origen + Vector2(x + 0.5, y + 0.5) * 2.0
			var f: float = 1.0 - ((p - medio) / estira).length() / radio + ondas.get_noise_2d(x, y) * 0.35
			for t in troncos:   # cada tronco vivo, seguro dentro
				var d: float = (p - t).length() / cel
				f = maxf(f, 0.6 * exp(-d * d / (2.0 * SIGMA * SIGMA)))
			for t in petras:    # y bajo el petrificado, piedra
				f = minf(f, ((p - t).length() / cel - 0.9) * 0.8)
			if hay_campo:
				f = minf(f, (_TMena._suelo_en(campo, p) - 0.5) * 3.0)   # nunca dentro de la roca
			f_de[y * lado + x] = f
			var umbral: float = (float(BAYER[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0
			var g: float = grumos.get_noise_2d(x, y) * 0.5 + 0.5
			if f > 0.3:
				# 3) dentro: tierra o hierba segun la mancha grande; la tierra asoma mas hacia el corazon de la zona
				var m: float = manchas.get_noise_2d(x, y) + (f - 0.3) * 0.5 + (umbral - 0.5) * 0.12
				if m > 0.12:
					img.set_pixel(x, y, TIERRA[clampi(int(g * 3.2 + umbral * 0.8), 0, 3)])
				else:
					img.set_pixel(x, y, musgo[clampi(int(g * 2.6 + umbral * 0.9), 0, 3)])
			elif f > 0.0:
				# 2) la alfombra que se va cerrando hacia dentro; entre grumo y grumo se ve la piedra
				var lleno: float = f / 0.3
				if g < lleno * lleno * 1.15 + 0.15 * (umbral - 0.5):
					img.set_pixel(x, y, musgo[clampi(int(g * 2.6 + umbral * 0.9), 0, 3)])
	# 1) lo suelto sobre la piedra y la hierba: matas de 1-3 px y hojas caidas, mas cuanto mas dentro
	for _i in int(lado * lado * 0.05):
		var x: int = rnd.randi_range(1, lado - 2)
		var y: int = rnd.randi_range(3, lado - 2)
		var f: float = f_de[y * lado + x]
		if f < -0.15 or rnd.randf() > clampf((f + 0.15) * 1.6, 0.0, 1.0):
			continue
		if rnd.randf() < 0.7:
			for k in rnd.randi_range(1, 3):
				var xx: int = clampi(x + (rnd.randi_range(-1, 1) if k > 1 else 0), 0, lado - 1)
				img.set_pixel(xx, y - k + 1, musgo[mini(musgo.size() - 1, 2 + k)])
		else:
			img.set_pixel(x, y, HOJAS[rnd.randi_range(0, HOJAS.size() - 1)])
			if rnd.randf() < 0.5:
				img.set_pixel(x + 1, y, HOJAS[0])
	# 3b) las raices: de cada tronco, dos o tres que serpentean por la tierra y se meten en ella
	for t in troncos:
		var pie: Vector2 = (t - origen) / 2.0
		for _r in rnd.randi_range(2, 3):
			var ang: float = rnd.randf_range(0.2, PI - 0.2) if rnd.randf() < 0.7 else rnd.randf_range(-0.6, 0.6) + (PI if rnd.randf() < 0.5 else 0.0)
			var q: Vector2 = pie + Vector2(cos(ang), sin(ang) * 0.5) * 3.0
			var largo: int = rnd.randi_range(6, 11)
			for s in largo:
				var xi: int = int(q.x)
				var yi: int = int(q.y)
				if xi < 1 or yi < 1 or xi >= lado - 1 or yi >= lado - 1 or f_de[yi * lado + xi] < 0.3:
					break
				img.set_pixel(xi, yi, RAIZ[1] if s < largo - 3 else RAIZ[0])
				img.set_pixel(xi, yi - 1, RAIZ[2] if s < largo / 2 else RAIZ[1])   # su lomo, con luz de arriba
				ang += rnd.randf_range(-0.35, 0.35)
				q += Vector2(cos(ang), sin(ang) * 0.5)
	var s := Sprite2D.new()
	s.name = "Tierra"
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(2, 2)
	s.position = origen
	piso._geo.add_child(s)
	# encima del musgo y debajo de todo lo demas (la roca suave, que va despues, la tapa si se asomara)
	var tm_musgo: Node = piso.avisos_piso._tm.get("musgo", null)
	if tm_musgo != null and tm_musgo.get_parent() == piso._geo:
		piso._geo.move_child(s, tm_musgo.get_index() + 1)
