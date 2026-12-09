# ============================================================
# EL AMBIENTE DE LAS RUINAS (09/12, fase 3b de las zonas secretas; el jefe: "hay que meter los objetos de ambiente cerca
# de las entradas y dentro para que no este muerto el sitio"; la lamina: tools/arte_ruinas_ambiente.py, "mucho mejor";
# y luego "parecen pegados encima y ya": eligio PUESTOS CON SENTIDO, EL SUELO REACCIONA y MURO ROTO CON SUS LADRILLOS).
# Las piezas: assets/sprites/ambiente/ruinas/ (tools/hornear_ruinas_ambiente.py), del estilo de cada ruina.
# CADA SALA TIENE SU TEMA (nada al azar suelto por el suelo):
#   columnata  columnas en parejas simetricas (alguna rota, con su tambor caido al lado y cascotes)
#   altar      el pedestal contra la pared de arriba, un brasero a cada lado y los estandartes encima (uno por ruina)
#   derrumbe   una columna rota con su tambor y cascotes, y el muro roto
#   almacen    vasijas juntas en una esquina y grilletes en la pared
#   vacia      nada (o solo el muro roto)
# Y lo que lo ata al sitio: bajo cada grande, GRIETAS (losas rajadas, alguna levantada, arenilla; musgo en el estilo C);
# en la cara del muro, HUECOS de ladrillos caidos con sus ladrillos tirados justo debajo.
# Los GRANDES (columnas, pedestal, brasero) chocan como los de la cueva: su celda es roca en el generador, van en
# piso.ambiente_celdas (geometria no les pinta estalagmita; ambiente.gd no los pinta) y en bultos() (el dibujo de la
# ruina los toma por suelo). Si uno corta el unico paso, no se pone.
# EN LA ENTRADA (por fuera, en la cueva, delante del tapon): ladrillos sueltos, siempre a la vista: la pista.
# Lo de dentro cuelga del contenedor de su ruina (ruinas_tapon.cosas): no se ve con la ruina cerrada.
# sembrar() con las formaciones (decide todo con la semilla: el invitado y la sala ven lo mismo); pintar() lo dibuja.
# Sin class_name: por preload (dungeon_floor.gd, estanque_recolectables.gd y ruinas_vista.gd).
# ============================================================
extends RefCounted

const _Amb := preload("res://scripts/world/piso/ambiente.gd")
const TRAMO := "ruinas"
const VARIANTES := 3          # de las grietas y los huecos (tools/hornear_ruinas_ambiente.py)
const PROB_ROTA := 0.25       # columnas de la columnata que estan rotas
const PROB_HUECO := 0.35      # salas (de cualquier tema) con un hueco en el muro
# (09/12, el jefe: "no le vas a poner musgo a veces tambien?") lo de piedra y barro, a veces con musgo (su _musgo.png);
# en el estilo viejo (C) mas a menudo. El hierro y la tela, nunca.
const CON_MUSGO := ["columna_entera", "columna_rota", "pedestal", "tambor", "vasija", "escombros", "ladrillos"]
const PROB_MUSGO := {"A": 0.25, "B": 0.25, "C": 0.6}
const META_BULTOS := &"ruina_bultos"   # en el generador: celda -> true (los grandes)
const META_PLAN := &"ruina_plan"       # en el generador: lo que va en cada ruina (sembrar -> pintar)
# orden de pintado: lo del suelo primero
const ORDEN := {"grietas": 0, "hueco": 1, "grande": 2, "suelto": 3, "pared": 4}   # (los grandes antes: los sueltos los esquivan)


static func bultos(gen) -> Dictionary:
	return gen.get_meta(META_BULTOS, {}) if gen != null else {}


# ------------------------------------------------------------
#  FASE 1: DECIDIR (los grandes, roca en el generador)
# ------------------------------------------------------------
static func sembrar(piso) -> void:
	var gen: DungeonGenerator = piso.gen
	if gen == null:
		return
	gen.set_meta(META_BULTOS, {})
	gen.set_meta(META_PLAN, [])
	if gen.ruinas.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = piso.geometria._semilla_del_piso() + 7727
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		var est: String = "ABC"[int(r["estilo"])]
		var ref: Vector2i = (r["salas"][0] as Rect2i).get_center()
		var ctx := {"piso": piso, "gen": gen, "i": i, "est": est, "ref": ref, "antes": gen.alcanzables(ref), "rng": rng}
		for k in (r["salas"] as Array).size():
			var s: Rect2i = r["salas"][k]
			var tema: String = _tema(s, rng)
			if k == int(r.get("cofre", -1)) or k == int(r.get("palanca", -1)):
				tema = "vacia"   # (6b) la del cofre (su mutante y su cofre) y la de la palanca, despejadas
			if tema == "altar":
				if ctx.has("altar"):
					tema = "derrumbe"   # (un altar por ruina: repetido no es un altar)
				ctx["altar"] = true
			match tema:
				"columnata":
					_columnata(ctx, s)
				"altar":
					_altar(ctx, s)
				"derrumbe":
					_derrumbe(ctx, s)
				"almacen":
					_almacen(ctx, s)
			if rng.randf() < PROB_HUECO:
				_muro_roto(ctx, s, rng.randi_range(s.position.x + 1, s.end.x - 2))


static func _tema(s: Rect2i, rng: RandomNumberGenerator) -> String:
	var pesos: Dictionary
	if s.size.x >= 10 and s.size.y >= 8:   # (con menos, las columnas quedaban pegadas)
		pesos = {"columnata": 3, "altar": 2, "derrumbe": 3, "almacen": 1, "vacia": 1}
	elif s.size.x >= 6 and s.size.y >= 5:
		pesos = {"altar": 2, "derrumbe": 3, "almacen": 2, "vacia": 2}
	else:
		pesos = {"derrumbe": 1, "almacen": 2, "vacia": 2}
	var tot: int = 0
	for k in pesos:
		tot += int(pesos[k])
	var t: int = rng.randi_range(1, tot)
	for k in pesos:
		t -= int(pesos[k])
		if t <= 0:
			return k
	return "vacia"


static func _columnata(ctx: Dictionary, s: Rect2i) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var xs: Array = [s.position.x + 2, s.end.x - 3]
	var ys: Array = [s.position.y + 2, s.end.y - 3]
	if s.size.y >= 11:
		ys.insert(1, (s.position.y + s.end.y - 1) / 2)
	for y in ys:
		for x in xs:
			var c := Vector2i(x, y)
			var rota: bool = rng.randf() < PROB_ROTA
			if _grande(ctx, c, "columna_rota" if rota else "columna_entera") and rota:
				var hacia: Vector2i = Vector2i.LEFT if x < s.get_center().x else Vector2i.RIGHT   # los cascotes, hacia la pared
				# (09/12, el jefe: "esta todo apelotonado y solapado") los dibujos miden mas que una celda (el tambor tumbado, dos;
				# los escombros, casi tres): el tambor cae DOS celdas por delante de su columna
				_plan(ctx, c + Vector2i.DOWN * 2, "tambor", "suelto", 0.0)
				if rng.randf() < 0.5:
					_plan(ctx, c + hacia * 2 + Vector2i.DOWN, "escombros", "suelto")


static func _altar(ctx: Dictionary, s: Rect2i) -> void:
	var x: int = s.get_center().x
	var y: int = s.position.y + 2
	if not _grande(ctx, Vector2i(x, y), "pedestal"):
		return
	for dx in [-2, 2]:
		_grande(ctx, Vector2i(x + dx, y), "brasero")
		_plan(ctx, Vector2i(x + dx, s.position.y), "estandarte", "pared")


static func _derrumbe(ctx: Dictionary, s: Rect2i) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var c: Vector2i = _Amb._sitio_aislado(ctx["piso"], s, rng)
	if c == Vector2i.MAX or not _grande(ctx, c, "columna_rota"):
		return
	# el tambor y los escombros, cada uno al lado de la columna donde QUEPA (miden dos y tres celdas)
	var lados: Array = [Vector2i.RIGHT, Vector2i.LEFT]
	if rng.randf() < 0.5:
		lados.reverse()
	var libres: Array = lados.filter(func(h: Vector2i) -> bool: return _libre(ctx, c, h, 3))
	if libres.size() >= 1:
		_plan(ctx, c + libres[0] * 2, "tambor", "suelto", (libres[0] as Vector2i).x * 6.0)   # dos celdas: no pisa su columna
	if libres.size() == 2:
		_plan(ctx, c + libres[1] * 2 + Vector2i.DOWN, "escombros", "suelto")   # y un solo monton, al otro lado
	elif _libre(ctx, c + Vector2i.DOWN * 2, Vector2i.ZERO, 1):
		_plan(ctx, c + Vector2i.DOWN * 2, "escombros", "suelto")
	_muro_roto(ctx, s, clampi(c.x, s.position.x + 1, s.end.x - 2))


# true si de 'c' hacia 'h' hay 'n' celdas de suelo de la ruina (y la de debajo de cada una: lo tumbado ocupa algo).
static func _libre(ctx: Dictionary, c: Vector2i, h: Vector2i, n: int) -> bool:
	var gen: DungeonGenerator = ctx["gen"]
	for k in range(1, n + 1) if h != Vector2i.ZERO else [0]:
		var q: Vector2i = c + h * k
		if not gen.es_suelo(q) or int(gen.ruina_de.get(q, -1)) != int(ctx["i"]):
			return false
	return true


static func _almacen(ctx: Dictionary, s: Rect2i) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var izq: bool = rng.randf() < 0.5
	# (09/12, el jefe: "que paso aqui?": pegadas al muro y unas encima de otras se veian cortadas) una celda apartadas de
	# las paredes y con hueco entre ellas: dos delante del muro y la tercera un poco por delante, entre las dos
	var esq := Vector2i(s.position.x + 1 if izq else s.end.x - 2, s.position.y + 1)
	var dentro: Vector2i = Vector2i.RIGHT if izq else Vector2i.LEFT
	_plan(ctx, esq, "vasija", "suelto", -dentro.x * 4.0)
	_plan(ctx, esq + dentro * 2, "vasija", "suelto", dentro.x * 2.0)
	_plan(ctx, esq + dentro + Vector2i.DOWN, "vasija", "suelto", 0.0)
	_plan(ctx, Vector2i(s.end.x - 3 if izq else s.position.x + 2, s.position.y), "grilletes", "pared")


static func _muro_roto(ctx: Dictionary, s: Rect2i, x: int) -> void:
	var c := Vector2i(x, s.position.y)
	var gen: DungeonGenerator = ctx["gen"]
	if not gen.es_solido(c + Vector2i.UP) or not gen.ruina_de.has(c + Vector2i.UP):
		return   # (ahi no hay muro: la boca de un pasillo; sin hueco, los ladrillos no se habrian caido de ningun sitio)
	_plan(ctx, c, "hueco", "hueco")
	_plan(ctx, c, "ladrillos" if (ctx["rng"] as RandomNumberGenerator).randf() < 0.5 else "escombros", "suelto")


# Un grande en 'c' (y sus grietas). false si no cabe o cortaria el unico paso.
static func _grande(ctx: Dictionary, c: Vector2i, pieza: String) -> bool:
	var gen: DungeonGenerator = ctx["gen"]
	var piso = ctx["piso"]
	if c == ctx["ref"] or not gen.es_suelo(c) or int(gen.ruina_de.get(c, -1)) != int(ctx["i"]):
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if bultos(gen).has(c + Vector2i(dx, dy)) or piso._es_formacion.has(c + Vector2i(dx, dy)):
				return false
	gen.poner_roca(c)
	if gen.alcanzables(ctx["ref"]) != int(ctx["antes"]) - 1:   # tapaba el unico paso: fuera
		gen.solido[c.y * gen.ancho + c.x] = 0
		var z: int = gen.zona_en(c + Vector2i.LEFT) if gen.es_suelo(c + Vector2i.LEFT) else gen.zona_en(c + Vector2i.RIGHT)
		gen.zona_de[c.y * gen.ancho + c.x] = z
		if z >= 0:
			(gen.zonas[z]["celdas"] as Array).append(c)
		return false
	ctx["antes"] = int(ctx["antes"]) - 1
	var verde: bool = true   # (siempre: el musgo de su base sigue por el suelo y lo asienta; el hierro no tiene version)
	piso.ambiente_celdas[c] = "%s_%s" % [pieza, ctx["est"]]
	piso._es_formacion[c] = true
	bultos(gen)[c] = true
	# (09/12, el jefe: "haz siempre con el musgo del suelo, la colocacion es mucho mas suave y queda bien siempre") las
	# grietas de la base de un grande llevan SIEMPRE su musgo, y el grande tambien: lo asienta en el sitio
	_plan(ctx, c, "grietas", "grietas", NAN, 1)
	_plan(ctx, c, pieza, "grande", NAN, 1 if verde else 0)
	return true


# verde: con musgo (-1 = a la suerte, segun PROB_MUSGO)
static func _plan(ctx: Dictionary, c: Vector2i, pieza: String, tipo: String, dx: float = NAN, verde: int = -1) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var gen: DungeonGenerator = ctx["gen"]
	var nombre: String = "%s_%s" % [pieza, ctx["est"]]
	if tipo == "grietas" or tipo == "hueco":
		nombre += "_%d" % rng.randi_range(0, VARIANTES - 1)
	if verde == -1:
		verde = 1 if CON_MUSGO.has(pieza) and rng.randf() < float(PROB_MUSGO[ctx["est"]]) else 0
	if verde == 1 and (CON_MUSGO.has(pieza) or tipo == "grietas"):
		nombre += "_musgo"
	(gen.get_meta(META_PLAN) as Array).append({"i": ctx["i"], "c": c, "nombre": nombre, "tipo": tipo,
		"dx": rng.randf_range(-5.0, 5.0) if is_nan(dx) else dx, "espejo": rng.randf() < 0.5})


# ------------------------------------------------------------
#  FASE 2: PINTAR (tras el ambiente de la cueva)
# ------------------------------------------------------------
static func pintar(piso) -> void:
	var gen: DungeonGenerator = piso.gen
	if gen == null or gen.ruinas.is_empty() or piso._geo == null:
		return
	var tapon = piso._geo.get_node_or_null("RuinasTapon")
	if tapon == null:
		return
	var ocupada: Dictionary = piso.salon_jefe._ocupada
	var cel: float = float(DungeonGenerator.CELDA)
	var plan: Array = (gen.get_meta(META_PLAN, []) as Array).duplicate()
	plan.sort_custom(func(a, b) -> bool: return int(ORDEN[a["tipo"]]) < int(ORDEN[b["tipo"]]))
	var suelto_en: Dictionary = {}
	var bases: Array = []   # las BASES (la parte de abajo del dibujo) de lo ya puesto: lo suelto no pisa ninguna
	for e in plan:
		var i: int = e["i"]
		var c: Vector2i = e["c"]
		var dentro: Node2D = tapon.cosas(i)
		var pie: Vector2 = gen.centro_px(c) + Vector2(e["dx"], 10.0)
		match String(e["tipo"]):
			"grande":
				var b := Node2D.new()
				b.set_script(_Amb._TBulto)
				dentro.add_child(b)
				b.global_position = gen.centro_px(c) + Vector2(0.0, 10.0)
				var sg := _Amb._dibujo(b, TRAMO, e["nombre"], Vector2.ZERO, e["espejo"])
				if sg != null:
					bases.append(_base(b.global_position + sg.position, sg))
			"grietas":   # centrada en la base del grande
				var g := _Amb._dibujo(dentro, TRAMO, e["nombre"], Vector2.ZERO, e["espejo"])
				if g != null:
					g.position = gen.centro_px(c) + Vector2(0.0, 10.0) - Vector2(g.texture.get_size()) * _Amb.ARTE * 0.5
			"suelto":
				if not gen.es_suelo(c) or int(gen.ruina_de.get(c, -1)) != i or ocupada.has(c) or suelto_en.has(c):
					continue
				var ss := _Amb._dibujo(dentro, TRAMO, e["nombre"], pie, e["espejo"])
				if ss == null:
					continue
				var bs: Rect2 = _base(ss.position, ss)
				var choca: bool = false
				for q in bases:
					if bs.intersects(q):
						choca = true
				for esq in [bs.position, Vector2(bs.end.x, bs.position.y), bs.end, Vector2(bs.position.x, bs.end.y)]:
					var ce := Vector2i((esq / cel).floor())
					if not gen.es_suelo(ce) and not bultos(gen).has(ce):
						choca = true   # (ni metido en el muro)
				if choca:
					dentro.remove_child(ss)
					ss.queue_free()
					continue
				suelto_en[c] = true
				bases.append(bs)
			"hueco", "pared":
				var w: Vector2i = c + Vector2i.UP
				if not gen.es_suelo(c) or not gen.es_solido(w) or not gen.ruina_de.has(w) or bultos(gen).has(w):
					continue
				var sp := _Amb._dibujo(dentro, TRAMO, e["nombre"], Vector2.ZERO, false)
				if sp == null:
					continue
				# la cara de ladrillo: los ultimos 20 px (10 de arte) del muro. El hueco, en ella; el estandarte cuelga de lo
				# alto del muro y los grilletes de lo alto de la cara.
				var arriba: float = c.y * cel - 20.0
				if e["nombre"].begins_with("estandarte"):
					arriba = w.y * cel + 6.0
				elif e["nombre"].begins_with("grilletes"):
					arriba = c.y * cel - 20.0
				sp.position = Vector2(gen.centro_px(c).x + float(e["dx"]) - sp.texture.get_width() * _Amb.ARTE * 0.5, arriba)
	_entrada(piso, ocupada)


# La base de un dibujo (en px de mundo): su tercio de abajo, algo mas estrecho. Es lo que se apoya en el suelo: lo de
# arriba de una columna puede tapar lo de detras (es 3/4), pero dos bases no se pisan.
static func _base(arriba_izq: Vector2, s: Sprite2D) -> Rect2:
	var tam: Vector2 = s.texture.get_size() * _Amb.ARTE
	return Rect2(arriba_izq + Vector2(4.0, tam.y * 0.66), Vector2(maxf(2.0, tam.x - 8.0), tam.y * 0.34))


# Los ladrillos sueltos en la cueva, delante del tapon de cada ruina (a la vista siempre: la pista).
static func _entrada(piso, ocupada: Dictionary) -> void:
	var gen: DungeonGenerator = piso.gen
	var rng := RandomNumberGenerator.new()
	rng.seed = piso.geometria._semilla_del_piso() + 7747
	for r in gen.ruinas:
		var dir: Vector2i = r["dir"]
		var frente: int = 1 << 30
		var suma := Vector2.ZERO
		for t in r["tapon"]:
			frente = mini(frente, (t as Vector2i).x * dir.x + (t as Vector2i).y * dir.y)
			suma += Vector2(t)
		var medio := Vector2i((suma / float((r["tapon"] as Array).size())).round())
		medio += dir * (frente - (medio.x * dir.x + medio.y * dir.y))   # en la fila que da a la cueva
		for k in range(2, 5):   # (una celda separados del canto de la pared)
			var e: Vector2i = medio - dir * k
			if gen.es_suelo(e) and not gen.ruina_de.has(e) and not ocupada.has(e):
				var lado := Vector2(absi(dir.y), absi(dir.x)) * rng.randf_range(-10.0, 10.0)
				var verde: String = "_musgo" if _Amb._en_musgo(piso.geometria._celdas_musgo, e) else ""   # (como lo de la cueva)
				_Amb._dibujo(piso._geo, TRAMO, "ladrillos_%s%s" % ["ABC"[int(r["estilo"])], verde], gen.centro_px(e) + lado + Vector2(0.0, 8.0),
					rng.randf() < 0.5)
				break
