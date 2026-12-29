# ============================================================
#  efectos_sdf.gd -- LOS EFECTOS NUEVOS DE LOS PERSONAJES NUEVOS EN LA PELEA DE VERDAD (27/12, paso 5).
#  Los mismos que los GIF (tools/visores/foto_tajos.gd): la estela que sigue la punta del arma, las estocadas, el aire de
#  la maza, los escudazos, las flechas con su municion, los del baston y el aire que llega al alcance, con el elemento del
#  arma imbuida. Salen del camino del arma de cada gesto (assets/sprites/player_sdf/efectos.json = el camino.json del horno
#  de efectos, en unidades del mundo: CELDA 1.15 como el juego).
#  QUIEN LOS LANZA: el gesto del cuerpo en el mapa (tactico/gestos.gd), que ya llega a TODAS las maquinas (CombatFX.gesto_iniciado),
#  asi que cada pantalla pinta lo suyo y no viaja nada mas (regla: todo lo que se ve en pelea llega por el gesto o el golpe).
#  Mientras duran, el dibujo VIEJO de los golpes de ese cuerpo no sale (tactico/dibujos.gd pregunta a tapa_golpes).
#  Se mueven solos al ritmo de la pelea (BarridoAire.ritmo) y se borran al acabar.
# ============================================================
extends RefCounted

const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")
const TAJO := preload("res://scripts/fx/tajo_hoja.gd")
const ESCUDAZO := preload("res://scripts/fx/escudazo_sdf.gd")
const ESTOCADA := preload("res://scripts/fx/estocada_sdf.gd")
const MAZA_FX := preload("res://scripts/fx/maza_sdf.gd")
const FLECHA := preload("res://scripts/fx/flecha_sdf.gd")
const BASTON := preload("res://scripts/fx/baston_sdf.gd")
const PREPARAR := preload("res://scripts/fx/preparar_sdf.gd")
const ALCANCE := preload("res://scripts/fx/alcance_sdf.gd")
const MARCA := preload("res://scripts/fx/marca_hueco.gd")
const DESGARRO := preload("res://scripts/fx/desgarro_cuerda.gd")   # (29/12) el hacha que vuela con su cuerda

const ARCHIVO := "efectos.json"
# Hacia donde mira cada direccion del horno (la misma tabla que el visor de los GIF).
const DIRS := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1), Vector2(0, -1), Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1)]
const META_CADENA := &"sdf_fx_tajo"   # (29/12) en el cuerpo: su estela en curso (apuntar)
const META_TAPA := &"sdf_fx_hasta"   # en el cuerpo: hasta cuando (ms) tapa sus efectos viejos
const VENENO := 100                  # tajo_elemento.gd: el veneno de las unturas va con este numero

static var _datos: Dictionary = {}
static var _cargado: bool = false
static var _sitios: Array = []   # los de este lanzamiento


static func _tabla() -> Dictionary:
	if not _cargado:
		_cargado = true
		var ruta: String = CapasSdf.CARPETA + ARCHIVO
		var l = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
		if l is Array:
			for g in l:
				_datos[String(g["nombre"])] = g
	return _datos


# El gesto con efecto de esa configuracion ("una_normal" sin el suyo -> el de "una"; la varita, el de la espada corta).
static func de(cfg: String, gesto: String) -> Dictionary:
	var t: Dictionary = _tabla()
	for c in [cfg, cfg.trim_suffix("_varita"), cfg.get_slice("_", 0) if cfg.ends_with("_pequeno") or cfg.ends_with("_normal") \
			or cfg.ends_with("_grande") else cfg]:
		if t.has(c + "_" + gesto):
			return t[c + "_" + gesto]
	return {}


# El elemento del arma de quien pega, con el numero de los efectos (0 = acero).
static func elem_de(c: Combatant) -> int:
	if c == null or c.imbue_usos <= 0:
		return 0
	if c.imbue_elemento != Elementos.Elemento.NINGUNO:
		return c.imbue_elemento
	return VENENO if c.imbue_estado == StatusEffects.Id.VENENO else 0


# LANZA los efectos del gesto 'gesto' (sin la direccion) de un cuerpo con capas nuevas. 'pies' en el mundo, 'd' la
# direccion del horno (0-7). 'tapa': mientras duran, el dibujo viejo de sus golpes no sale. Devuelve cuanto duran (0 = ese gesto no tiene efectos nuevos).
static func lanzar(padre: Node, cuerpo: Node2D, cfg: String, gesto: String, pies: Vector2, d: int, elem: int, tapa: bool = true,
		blanco: Callable = Callable()) -> float:
	var g: Dictionary = de(cfg, gesto)
	if g.is_empty() or padre == null:
		return 0.0
	var dir: Vector2 = (DIRS[clampi(d, 0, 7)] as Vector2).normalized()
	var hechos: Array = []
	var cortes: Array = []
	for c in g.get("cortes", []):
		cortes.append({"t": c["t"], "f": _v3(c["f"]), "d": _v3(c["d"]), "hacha": c["hacha"], "golpes": c["golpes"],
			"cola": c["cola"], "queda": c.get("queda", -1.0), "aplana": c.get("aplana", 1.0)})
	if not cortes.is_empty():
		var tj: Node2D = TAJO.poner(_sitio(padre, pies), dir, cortes, 0.0, elem)
		hechos.append(tj)
		if cuerpo != null:
			cuerpo.set_meta(META_CADENA, tj)
	if g.get("escudazos") != null:
		var eg: Array = (g["escudazos"] as Array).map(func(e): return {"t": e["t"], "c": _v3(e["c"]), "lat": _v3(e["lat"]),
			"up": _v3(e["up"]), "golpe": e["golpe"]})
		var es: Node2D = ESCUDAZO.poner(_sitio(padre, pies), dir, eg)
		es.elem = elem
		hechos.append(es)
	if g.get("estocadas") != null or g.get("amagos") != null:
		var em := func(l): return (l as Array).map(func(e): return e.merged({"f": _v3(e["f"]), "d": _v3(e["d"])}, true))
		var st: Node2D = ESTOCADA.poner(_sitio(padre, pies), dir, em.call(g.get("estocadas", [])), em.call(g.get("amagos", [])))
		st.elem = elem
		hechos.append(st)
	if g.get("alcance") != null:
		var ob: Array = (g["alcance"] as Array).map(func(e): return e.merged({"f": _v3(e["f"]), "d": _v3(e.get("d", e["f"]))}, true))
		var on: Node2D = ALCANCE.poner(_sitio(padre, pies), dir, ob)
		if elem != 0:   # con el arma imbuida, el aire del color del elemento (el Vacio: la raja ya llega, dos aros no)
			on.modulate *= preload("res://scripts/fx/tajo_elemento.gd").tono(elem)
			if elem == Elementos.Elemento.VACIO:
				on.modulate.a = 0.0
		hechos.append(on)
	if g.get("flechas") != null:
		var fl: Array = (g["flechas"] as Array).map(func(e): return _a_v3(e, ["o", "dir", "centro"]))
		var ff: Node2D = FLECHA.poner(_sitio(padre, pies), dir, fl)
		ff.elem = elem
		hechos.append(ff)
	if g.get("baston_fx") != null:
		var bf: Array = (g["baston_fx"] as Array).map(func(e):
			var x: Dictionary = _a_v3(e, ["c"])
			if x.has("ruta"):
				x["ruta"] = _v3(x["ruta"])
			if x.has("color"):
				x["color"] = Color(x["color"][0], x["color"][1], x["color"][2])
			return x)
		hechos.append(BASTON.poner(_sitio(padre, pies), dir, bf))
	if g.get("preparar") != null:
		var pr: Array = (g["preparar"] as Array).map(func(e):
			var x: Dictionary = _a_v3(e, ["c", "desde"])
			if x.has("color"):
				x["color"] = Color(x["color"][0], x["color"][1], x["color"][2])
			return x)
		hechos.append(PREPARAR.poner(_sitio(padre, pies), dir, pr))
	if g.get("maza_fx") != null:
		var mf: Array = (g["maza_fx"] as Array).map(func(e):
			var x: Dictionary = e.duplicate()
			for k in ["c", "boca"]:
				if x.has(k) and x[k] is Array and (x[k] as Array).size() == 3 and not (x[k][0] is Array):
					x[k] = Vector3(x[k][0], x[k][1], x[k][2])
			for k in ["c", "maza"]:
				if x.has(k) and x[k] is Array and (x[k] as Array).size() > 0 and x[k][0] is Array:
					x[k] = _v3(x[k])
			return x)
		var mz: Node2D = MAZA_FX.poner(_sitio(padre, pies), dir, mf)
		mz.elem = elem
		hechos.append(mz)
	if DESGARRO.VUELO.has(gesto):   # (29/12) el Desgarro: el hacha vuela con su cuerda (en vez del gancho viejo)
		var dz: Node2D = DESGARRO.poner(_sitio(padre, pies), cuerpo, gesto, d, dir)
		if dz != null:
			hechos.append(dz)
	if g.get("marca") != null:   # Señalar el hueco: la X donde la atraviesa la estocada (marca_hueco.gd; no se borra sola)
		var mk: Array = g["marca"]["p"]
		var off: Vector2 = Vector2(mk[0], mk[1]).rotated(dir.angle() - PI * 0.5)
		var mh: Node2D = MARCA.poner(_sitio(padre, pies), off, mk[2], dir)
		mh._t = -float(g["marca"]["t"])
		# (27/12) la del aire se apaga al acabar el gesto, y entonces sale la que se queda en el enemigo
		var fin_g: float = float(g["n"]) * float(g["ms"]) / 1000.0
		mh.fin = fin_g - float(g["marca"]["t"])
		if blanco.is_valid():
			var b: Array = blanco.call(pies + off)
			if b.size() == 2:
				MARCA.pegar(b[0], b[1], mk[2], dir, fin_g)
	var dura: float = float(g["n"]) * float(g["ms"]) / 1000.0
	for h in hechos:
		if h.has_method("duracion"):
			dura = maxf(dura, float(h.duracion()))
	# los sitios se van un rato despues de que acabe su efecto (el efecto se borra solo; el sitio, aqui)
	var ritmo_s: float = maxf(BarridoAire.ritmo, 0.05)
	for s in _sitios:
		padre.get_tree().create_timer(dura / ritmo_s + 2.0).timeout.connect(func(): if is_instance_valid(s): s.queue_free())
	_sitios.clear()
	if tapa and cuerpo != null and not hechos.is_empty():
		var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
		cuerpo.set_meta(META_TAPA, Time.get_ticks_msec() + int(dura / ritmo * 1000.0) + 200)
	return dura if not hechos.is_empty() else 0.0


# ============================================================
#  EL SUELO ROTO CON EL ELEMENTO DEL ARMA (suelo_elemento.gd, el de los GIF): el martillo, la hendedura, el verdugo...
#  con el arma imbuida rompen el suelo con su elemento (el Vacio: el suelo se raja y cae al vacio). El elemento viaja
#  DENTRO del tipo del suelo (como ya hacia el Vacio de siempre, vacio/ataque_vacio.gd), asi llega a todas las pantallas.
# ============================================================
const SUELO_ELEM := 3000000   # tipo >= esto: SUELO_ELEM + elem * 1000 + tipo (el Vacio viejo usa 1000000-1999999)

static func disfrazar_suelo(tipo: int, quien: Combatant) -> int:
	var e: int = elem_de(quien)
	return tipo if e == 0 or tipo < 0 or tipo >= 1000 else SUELO_ELEM + e * 1000 + tipo


# {tipo, elem}: el tipo de siempre y el elemento (0 = ninguno).
static func leer_suelo(tipo: int) -> Dictionary:
	if tipo < SUELO_ELEM:
		return {"tipo": tipo, "elem": 0}
	return {"tipo": (tipo - SUELO_ELEM) % 1000, "elem": (tipo - SUELO_ELEM) / 1000}


# Al suelo recien roto 'n' le pone lo de su elemento (como el visor de los GIF, foto_tajos.gd). 'linea': la forma es una
# linea (el verdugo): con el Vacio, la raja al vacio en vez de la grieta gris; con los demas, del color del elemento.
static func poner_suelo(n: Node2D, elem: int, linea: bool) -> void:
	if n == null or elem == 0:
		return
	preload("res://scripts/fx/suelo_vacio.gd").color_suelo = color_zona()
	var se = preload("res://scripts/fx/suelo_elemento.gd")
	se.poner(n, elem)
	if linea and elem == Elementos.Elemento.VACIO:
		var padre: Node = n.get_parent()
		for h in n.get_children():
			if h.get_script() == se:
				h.fuente = n
				h.top_level = true
				n.remove_child(h)
				padre.add_child(h)
				h.global_position = n.global_position
		n.visible = false
		if n.get("_aire") is CanvasItem:
			(n.get("_aire") as CanvasItem).visible = false
	elif linea:
		var tn: Color = preload("res://scripts/fx/tajo_elemento.gd").tono(elem)
		n.self_modulate *= tn
		for h in n.get_children():
			if h is CanvasItem and h.get_script() != se:
				h.modulate *= tn


# EL COLOR DEL SUELO DE LA ZONA (el tono del medio de su rampa, TerrenoSprites): de el salen los trozos que caen al vacio.
static func color_zona() -> Color:
	var r: Array = TerrenoSprites._rampa(TerrenoSprites.tramo_de(Game.current_floor), "suelo")
	return r[r.size() / 2] if not r.is_empty() else Color(0.36, 0.34, 0.33)


# ¿Los golpes de este cuerpo los pintan ya los efectos nuevos? (tactico/dibujos.gd: entonces el dibujo viejo no sale)
# (29/12) LA CADENA: llega el aviso de otro golpe del mismo gesto (otro enemigo): sus cortes, hacia el.
static func apuntar(cuerpo: Node, dir: Vector2) -> void:
	if cuerpo == null or not cuerpo.has_meta(META_CADENA):
		return
	var tj = cuerpo.get_meta(META_CADENA)
	if is_instance_valid(tj):
		tj.apuntar_siguiente(dir)
	else:
		cuerpo.remove_meta(META_CADENA)


static func tapa_golpes(cuerpo: Node) -> bool:
	return cuerpo != null and cuerpo.has_meta(META_TAPA) and Time.get_ticks_msec() < int(cuerpo.get_meta(META_TAPA))


# Cada efecto cuelga de su sitio (los pies del que pega en ese momento): el efecto se dibuja relativo a el.
static func _sitio(padre: Node, pies: Vector2) -> Node2D:
	var s := Node2D.new()
	padre.add_child(s)
	s.global_position = pies
	_sitios.append(s)
	return s


static func _v3(l: Array) -> Array:
	return l.map(func(q): return Vector3(q[0], q[1], q[2]))


static func _a_v3(e: Dictionary, claves: Array) -> Dictionary:
	var x: Dictionary = e.duplicate()
	for k in claves:
		if x.has(k):
			x[k] = Vector3(x[k][0], x[k][1], x[k][2])
	return x
