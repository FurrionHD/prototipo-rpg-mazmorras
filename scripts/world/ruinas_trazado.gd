# ============================================================
# EL TRAZADO DE LAS RUINAS (09/12, fase 1 de las ZONAS SECRETAS; memoria ideas-mazmorra-tras-optimizacion). El jefe: "una
# extension grande de mapa, como unas ruinas con paredes regulares tipo ladrillo"; "en el mismo piso, sin carga"; "dentro
# ya es como una mazmorra extra pero regular, con salas cuadradas como antes".
# Despues de trazar la cueva (DungeonGenerator._trazar_cueva), el mapa se AMPLIA con una franja de roca de BANDA celdas
# solo por los lados que llevan ruina (2 o 3 lados; la cueva se desplaza tal cual, no cambia de forma), y en cada franja:
#   - el PASILLO INICIAL: recto desde un ANCLA (la celda de una sala de la cueva mas cerca de ese borde) hacia fuera, de
#     ANCHO celdas; sus primeras TAPON filas de roca son el TAPON (lo que se abre del centro a los lados);
#   - la sala PORTAL pegada al final del pasillo y 3-5 salas RECTANGULARES mas (como el generador viejo), separadas por
#     SEPARA de roca y unidas en L con la mas cercana ya unida (todas quedan conectadas);
#   - su ESTILO (0 A ladrillo gris, 1 B sillares, 2 C ladrillo viejo con musgo), al azar con la semilla.
# (fase 2) SE EXCAVAN: su suelo pasa a ser suelo de la rejilla, con zonas de tipo "ruina" (cada sala) y "ruina_pasillo"
# (los pasillos), y gen.ruina_de dice de que ruina es cada celda de su HUELLA (suelo, su muro de una celda y el tapon) para
# que lo de la cueva (bichos, plantas, vetas, musgo, mapa) no entre. El TAPON sigue siendo roca: la ruina queda CERRADA.
# Datos puros, determinista (su propio dado, no toca el de la cueva). Sin class_name: por preload.
# ============================================================
extends RefCounted

const BANDA := 30        # celdas de fondo de la franja de cada lado con ruina
const LARGO := 44        # lo que ocupa una ruina, como mucho, a lo largo de su lado
const ANCHO := 3         # el pasillo inicial (y el tapon)
const TAPON := 2         # filas de roca del pasillo inicial que tapa el tapon
const SALAS := Vector2i(4, 6)
const SEPARA := 3        # celdas de roca entre dos salas (09/12: con 2 se juntaban en un bloque)
const LADOS := {"izq": Vector2i(-1, 0), "der": Vector2i(1, 0), "arr": Vector2i(0, -1), "aba": Vector2i(0, 1)}

# (09/12, fase 8) ENCENDIDAS: dibujadas, se abren, se pueblan y dan su cofre. RUINAS=0 las apaga (tambien le llega a la
# sala). Al encenderlas subio save_data.TRAZADO_ACTUAL (4): los pisos guardados cambian de coordenadas.
static var encendidas: bool = OS.get_environment("RUINAS") != "0"

var _rng := RandomNumberGenerator.new()


# gen: el DungeonGenerator con la cueva ya trazada. Lo amplia y le deja las ruinas en gen.ruinas.
func trazar(gen, sala_min: Vector2i, sala_max: Vector2i, ancho_pasillo: int) -> void:
	gen.ruinas.clear()
	gen.ruina_de.clear()
	_rng.seed = hash([gen.semilla, "ruinas"])
	# los lados que tienen alguna ancla, barajados; 2 o 3 de ellos
	var por_lado: Dictionary = {}
	for a in gen.anclas:
		var l: String = _lado_de(gen, a)
		if not por_lado.has(l):
			por_lado[l] = []
		(por_lado[l] as Array).append(a)
	var lados: Array = por_lado.keys()
	lados.sort()
	_barajar(lados)
	var n: int = mini(lados.size(), _rng.randi_range(2, 3))
	lados = lados.slice(0, n)
	if lados.is_empty():
		return
	var off: Vector2i = _ampliar(gen, BANDA if lados.has("izq") else 0, BANDA if lados.has("der") else 0,
		BANDA if lados.has("arr") else 0, BANDA if lados.has("aba") else 0)
	var ocupado: Dictionary = {}   # celdas (y su aire) de las ruinas ya puestas: que dos no se toquen en una esquina
	for l in lados:
		var candidatas: Array = []
		for a in por_lado[l]:
			candidatas.append((a as Vector2i) + off)
		_barajar(candidatas)
		for a in candidatas:
			var r: Dictionary = _ruina(gen, a, l, sala_min, sala_max, ancho_pasillo, ocupado)
			if not r.is_empty():
				gen.ruinas.append(r)
				preload("res://scripts/world/ruinas_puzle.gd").trazar(r)   # (fase 6b) la sala del cofre, sus barrotes y la palanca
				for c in r["celdas"]:
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							ocupado[c + Vector2i(dx, dy)] = true
				break
	for i in gen.ruinas.size():
		_excavar(gen, i)


# --- EXCAVAR: el suelo de la ruina (sin el tapon) a la rejilla, con sus zonas, y su huella en gen.ruina_de ------------------
func _excavar(gen, i: int) -> void:
	var r: Dictionary = gen.ruinas[i]
	var tapon: Dictionary = {}
	for c in r["tapon"]:
		tapon[c] = true
	var de_sala: Dictionary = {}
	for s in r["salas"]:
		var zi: int = gen.zonas.size()
		gen.zonas.append({"tipo": "ruina", "rect": s, "celdas": []})
		for y in range((s as Rect2i).position.y, (s as Rect2i).end.y):
			for x in range((s as Rect2i).position.x, (s as Rect2i).end.x):
				de_sala[Vector2i(x, y)] = zi
	var zp: int = gen.zonas.size()
	gen.zonas.append({"tipo": "ruina_pasillo", "rect": Rect2i(), "celdas": []})
	for c in r["celdas"]:
		gen.ruina_de[c] = i
		if tapon.has(c):
			continue
		var j: int = c.y * gen.ancho + c.x
		var zi: int = de_sala.get(c, zp)
		gen.solido[j] = 0
		gen.zona_de[j] = zi
		(gen.zonas[zi]["celdas"] as Array).append(c)
	for c in r["celdas"]:   # su muro: la celda de roca de alrededor
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var v: Vector2i = c + Vector2i(dx, dy)
				if _dentro(gen, v) and _roca(gen, v) and not gen.ruina_de.has(v):
					gen.ruina_de[v] = i
	var pr: Rect2i = Rect2i()
	for c in gen.zonas[zp]["celdas"]:
		pr = Rect2i(c, Vector2i.ONE) if pr.size == Vector2i.ZERO else pr.merge(Rect2i(c, Vector2i.ONE))
	gen.zonas[zp]["rect"] = pr


# --- EL MAPA MAS GRANDE: la cueva se desplaza (dl, dt) y se añade roca alrededor ------------------------------------------
func _ampliar(gen, dl: int, dr: int, dt: int, db: int) -> Vector2i:
	var w: int = gen.ancho + dl + dr
	var h: int = gen.alto + dt + db
	var off := Vector2i(dl, dt)
	var s := PackedByteArray()
	s.resize(w * h)
	s.fill(1)
	var z := PackedInt32Array()
	z.resize(w * h)
	z.fill(-1)
	for y in gen.alto:
		for x in gen.ancho:
			var j: int = (y + dt) * w + (x + dl)
			s[j] = gen.solido[y * gen.ancho + x]
			z[j] = gen.zona_de[y * gen.ancho + x]
	gen.ancho = w
	gen.alto = h
	gen.solido = s
	gen.zona_de = z
	for zo in gen.zonas:
		var celdas: Array = zo["celdas"]
		for i in celdas.size():
			celdas[i] = (celdas[i] as Vector2i) + off
		var r: Rect2i = zo["rect"]
		if r.size != Vector2i.ZERO:
			zo["rect"] = Rect2i(r.position + off, r.size)
	for i in gen.salas.size():
		gen.salas[i] = Rect2i(gen.salas[i].position + off, gen.salas[i].size)
	for i in gen.anclas.size():
		gen.anclas[i] = gen.anclas[i] + off
	return off


# --- UNA RUINA desde un ancla hacia su lado; {} si no cabe ----------------------------------------------------------------
func _ruina(gen, ancla: Vector2i, lado: String, sala_min: Vector2i, sala_max: Vector2i, ancho_pasillo: int,
		ocupado: Dictionary) -> Dictionary:
	var dir: Vector2i = LADOS[lado]
	var perp := Vector2i(absi(dir.y), absi(dir.x))
	var banda: Rect2i = _banda(gen, lado)
	# 1) hasta la primera roca desde el ancla (aun dentro de la sala)
	var p: Vector2i = ancla
	var pasos: int = 0
	while _dentro(gen, p) and not _roca(gen, p):
		p += dir
		pasos += 1
		if pasos > 40:
			return {}
	# 2) el pasillo inicial: de esa roca hasta la primera celda de la franja, ANCHO de ancho, todo roca y sin tocar el
	#    suelo de la cueva por los lados (una celda de aire) salvo la primera fila, que da a la sala
	var pasillo: Array = []
	var tapon: Array = []
	var fila: int = 0
	var medio: int = ANCHO / 2
	while true:
		if not _dentro(gen, p) or fila > 60:
			return {}
		for k in range(-medio - 1, ANCHO - medio + 1):
			var c: Vector2i = p + perp * k
			var lateral: bool = k < -medio or k >= ANCHO - medio
			if not _roca(gen, c) and not (lateral and fila == 0):
				return {}
			if ocupado.has(c):
				return {}
			if not lateral:
				pasillo.append(c)
				if fila < TAPON:
					tapon.append(c)
		if banda.has_point(p):
			break
		p += dir
		fila += 1
	var puerta: Vector2i = p   # la ultima fila del pasillo, ya en la franja
	# 3) la zona donde caben sus salas: la franja sin el borde del mapa, centrada en el ancla a lo largo del lado
	var zona: Rect2i = banda.grow(-1)
	if perp.x == 1:
		var x0: int = clampi(ancla.x - LARGO / 2, zona.position.x, maxi(zona.position.x, zona.end.x - LARGO))
		zona = Rect2i(x0, zona.position.y, mini(LARGO, zona.size.x), zona.size.y)
	else:
		var y0: int = clampi(ancla.y - LARGO / 2, zona.position.y, maxi(zona.position.y, zona.end.y - LARGO))
		zona = Rect2i(zona.position.x, y0, zona.size.x, mini(LARGO, zona.size.y))
	# 4) la sala PORTAL: pegada al final del pasillo, con el pasillo entrando por el medio de su lado
	var salas: Array[Rect2i] = []
	var portal: Rect2i = _portal(puerta, dir, perp, zona, sala_min, sala_max)
	if portal.size == Vector2i.ZERO:
		return {}
	salas.append(portal)
	# 5) las demas, al azar en la zona sin tocarse (2 de roca entre medias), como el generador viejo
	var quiero: int = _rng.randi_range(SALAS.x, SALAS.y)
	for _i in quiero * 40:
		if salas.size() >= quiero:
			break
		var w: int = _rng.randi_range(sala_min.x, sala_max.x)
		var h: int = _rng.randi_range(sala_min.y, sala_max.y)
		if zona.size.x - w < 0 or zona.size.y - h < 0:
			continue
		var r := Rect2i(_rng.randi_range(zona.position.x, zona.end.x - w), _rng.randi_range(zona.position.y, zona.end.y - h), w, h)
		var choca: bool = false
		for o in salas:
			if o.grow(SEPARA).intersects(r):
				choca = true
				break
		if not choca:
			salas.append(r)
	if salas.size() < SALAS.x:
		return {}
	# 6) las celdas: salas enteras y pasillos en L de cada una a la mas cercana ya unida (todas conectadas)
	var celdas: Dictionary = {}
	for c in pasillo:
		celdas[c] = true
	for r in salas:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				celdas[Vector2i(x, y)] = true
	var unidas: Array[Rect2i] = [salas[0]]
	for i in range(1, salas.size()):
		var mejor: Rect2i = unidas[0]
		for u in unidas:
			if Vector2(u.get_center()).distance_squared_to(salas[i].get_center()) < Vector2(mejor.get_center()).distance_squared_to(salas[i].get_center()):
				mejor = u
		_pasillo_l(celdas, mejor.get_center(), salas[i].get_center(), ancho_pasillo)
		unidas.append(salas[i])
	for c in celdas:
		if not _dentro(gen, c) or c.x < 1 or c.y < 1 or c.x >= gen.ancho - 1 or c.y >= gen.alto - 1 or ocupado.has(c):
			return {}
		if not _roca(gen, c):
			return {}   # nunca pisa la cueva
	return {"lado": lado, "dir": dir, "ancla": ancla, "estilo": _rng.randi_range(0, 2), "salas": salas,
		"pasillo": pasillo, "tapon": tapon, "celdas": celdas.keys()}


func _portal(puerta: Vector2i, dir: Vector2i, perp: Vector2i, zona: Rect2i, sala_min: Vector2i, sala_max: Vector2i) -> Rect2i:
	for _i in 30:
		var w: int = _rng.randi_range(sala_min.x, sala_max.x)
		var h: int = _rng.randi_range(sala_min.y, sala_max.y)
		var largo_perp: int = w if perp.x == 1 else h
		# el pasillo (ANCHO) entra con al menos 1 de pared a cada lado
		var desp: int = _rng.randi_range(1 + ANCHO / 2, maxi(1 + ANCHO / 2, largo_perp - 2 - ANCHO / 2))
		var pos: Vector2i
		match dir:
			Vector2i(1, 0): pos = Vector2i(puerta.x + 1, puerta.y - desp)
			Vector2i(-1, 0): pos = Vector2i(puerta.x - w, puerta.y - desp)
			Vector2i(0, 1): pos = Vector2i(puerta.x - desp, puerta.y + 1)
			_: pos = Vector2i(puerta.x - desp, puerta.y - h)
		var r := Rect2i(pos, Vector2i(w, h))
		if zona.encloses(r):
			return r
	return Rect2i()


func _pasillo_l(celdas: Dictionary, a: Vector2i, b: Vector2i, grosor: int) -> void:
	var medio: int = grosor / 2
	var codo := Vector2i(b.x, a.y) if _rng.randf() < 0.5 else Vector2i(a.x, b.y)
	for tramo in [[a, codo], [codo, b]]:
		var p: Vector2i = tramo[0]
		var q: Vector2i = tramo[1]
		for y in range(mini(p.y, q.y), maxi(p.y, q.y) + 1):
			for x in range(mini(p.x, q.x), maxi(p.x, q.x) + 1):
				for d in range(-medio, grosor - medio):
					celdas[Vector2i(x + d, y) if p.x == q.x else Vector2i(x, y + d)] = true


# --- ayudas ---------------------------------------------------------------------------------------------------------------
func _banda(gen, lado: String) -> Rect2i:
	match lado:
		"izq": return Rect2i(0, 0, BANDA, gen.alto)
		"der": return Rect2i(gen.ancho - BANDA, 0, BANDA, gen.alto)
		"arr": return Rect2i(0, 0, gen.ancho, BANDA)
	return Rect2i(0, gen.alto - BANDA, gen.ancho, BANDA)


# El lado al que mira un ancla: el borde del mapa (de la cueva, antes de ampliar) que tiene mas cerca.
func _lado_de(gen, a: Vector2i) -> String:
	var d: Dictionary = {"izq": a.x, "der": gen.ancho - 1 - a.x, "arr": a.y, "aba": gen.alto - 1 - a.y}
	var mejor: String = "izq"
	for k in ["izq", "der", "arr", "aba"]:
		if int(d[k]) < int(d[mejor]):
			mejor = k
	return mejor


func _dentro(gen, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < gen.ancho and c.y < gen.alto


func _roca(gen, c: Vector2i) -> bool:
	return not _dentro(gen, c) or gen.solido[c.y * gen.ancho + c.x] == 1


func _barajar(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
