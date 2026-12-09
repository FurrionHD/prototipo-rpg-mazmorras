# ============================================================
# EL TAPON DE LAS RUINAS EN EL PISO (09/12, fase 3 de las zonas secretas; la lamina aprobada: tools/lamina_tapon.gd).
# Las ruinas empiezan CERRADAS: su huella es roca en el campo de la roca suave (roca_suave.en_piso) y en su choque, y sus
# baldosas no se ven. abrir(i): el piso TIEMBLA (la camara a saltos, polvo y la FRACTURA que crece desde el centro del
# tapon: scripts/fx/ruina_fractura.gd), y la pared se ABRE DESDE EL CENTRO HACIA LOS LADOS Y HACIA DENTRO: el campo de la
# BOCA (el tapon y el pasillo recto) se mezcla punto a punto entre el de cerrada y el de abierta por la distancia al eje y
# a la pared, y debajo de la roca que se retira asoma el ladrillo (las capas de la boca van DEBAJO de la roca:
# ruinas_vista.gd). La luz pasa por el tapon (Vision) desde que empieza a abrirse. Al acabar: lo de mas adentro (lejos y a
# oscuras) de golpe, el choque de esa zona se rehace (roca_choque.rehacer) y el muro de la boca se pone ENCIMA de la roca,
# como el resto. cerrar(i): lo mismo al reves (de dentro hacia la pared), mas corto.
# Quien decide cuando se abre y se cierra es la sala (fase 4); aqui solo el como se ve y se choca.
# Sin class_name: por preload (piso/geometria.gd).
# ============================================================
extends Node2D

const _RS := preload("res://scripts/world/piso/roca_suave.gd")
const _Vista := preload("res://scripts/world/piso/ruinas_vista.gd")
const _Choque := preload("res://scripts/world/piso/roca_choque.gd")
const _Fractura := preload("res://scripts/fx/ruina_fractura.gd")
const P := _RS.PUNTOS

const T_TIEMBLA := 2.4
const T_ABRE := 3.2      # (09/12, el jefe: "que la apertura sea mas lenta")
const T_CIERRA := 2.0
const T_MURO := 0.6      # el muro de la boca, al acabar de abrirse, sube encima de la roca a fundido
const ALCANCE := 14.0    # filas del pasillo que la apertura recorre HACIA DENTRO (lo de mas alla, al acabar: a oscuras)
const TEMBLOR := 3.0     # px de la camara a saltos (09/12: 7 en la lamina; en el juego, "que se mueva menos")
const T_AVISO := 3.0     # (fase 4) el temblor de "se va a cerrar"
const T_SALTO := 0.07    # cada cuanto salta (no en cada fotograma: vibraba)

enum { CERRADA, TIEMBLA, ABRE, ABIERTA, CIERRA }

var gen
var _img: Image          # el campo que se ve
var _fc: Image           # todas cerradas
var _fo: Image           # todas abiertas
var _tex: ImageTexture
var _roca: Node2D        # RocaSuaveNodo (las capas de la boca van justo antes)
var _r: Array = []       # por ruina: ver _preparar
var _sacudida := Vector2.ZERO
var _salto: float = 0.0


static func montar(geo: Node2D, g) -> Node2D:
	if g.ruinas.is_empty():
		return null
	var rect := geo.find_child("RocaSuave", true, false) as ColorRect
	if rect == null or _RS._ultimo_campo == null:
		return null
	var t = (load("res://scripts/world/piso/ruinas_tapon.gd") as Script).new()
	t.name = "RuinasTapon"
	geo.add_child(t)
	t._preparar(g, rect)
	return t


func _preparar(g, rect: ColorRect) -> void:
	gen = g
	_roca = rect.get_parent() as Node2D
	_fc = _RS._ultimo_campo.duplicate()
	_fo = _fc.duplicate()
	for i in gen.ruinas.size():
		_Vista.recortar_campo(_fo, gen, i)
	_img = _fc.duplicate()
	_tex = ImageTexture.create_from_image(_img)
	(rect.material as ShaderMaterial).set_shader_parameter("campo", _tex)
	var cel: float = float(DungeonGenerator.CELDA)
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		var dir: Vector2i = r["dir"]
		var perp := Vector2(absi(dir.y), absi(dir.x))
		var eje := Vector2.ZERO
		var frente: int = 1 << 30
		for c in r["tapon"]:
			eje += Vector2(c) + Vector2(0.5, 0.5)
			frente = mini(frente, (c as Vector2i).x * dir.x + (c as Vector2i).y * dir.y)
		eje /= float((r["tapon"] as Array).size())
		var boca: Dictionary = {}
		var caja := Rect2i()
		var zona := Rect2i()
		for c in gen.ruina_de:
			if int(gen.ruina_de[c]) != i:
				continue
			caja = Rect2i(c, Vector2i.ONE) if caja.size == Vector2i.ZERO else caja.merge(Rect2i(c, Vector2i.ONE))
			var d: int = (c as Vector2i).x * dir.x + (c as Vector2i).y * dir.y - frente
			if d >= 0 and absf((Vector2(c) + Vector2(0.5, 0.5) - eje).dot(perp)) <= 2.6:
				boca[c] = true
				zona = Rect2i(c, Vector2i.ONE) if zona.size == Vector2i.ZERO else zona.merge(Rect2i(c, Vector2i.ONE))
		var capas: Dictionary = _Vista.poner(get_parent(), gen, i, boca)
		capas["suelo"].visible = false
		capas["muro"].visible = false
		for n in ["boca_suelo", "boca_muro"]:
			_debajo(capas[n])
		var raja = _Fractura.new()
		add_child(raja)
		raja.montar(eje * cel, Vector2(dir), 1.8 * cel, int(r["ancla"].x) * 31 + int(r["ancla"].y))
		raja.visible = false
		var pol: Array = _nube((eje - Vector2(dir) * 1.0) * cel, (perp * 1.4 + Vector2(absi(dir.x), absi(dir.y)) * 0.2) * cel)
		var cosas := Node2D.new()   # el ambiente de dentro (piso/ruinas_ambiente.gd): se ve con la ruina
		cosas.name = "Ruina%d_cosas" % i
		cosas.visible = false
		get_parent().add_child(cosas)
		_r.append({"cosas": cosas, "estado": CERRADA, "t": 0.0, "capas": capas, "caja": caja.grow(1),
			"zona": zona.grow(2), "horizontal": dir.x == 0, "dir": Vector2(dir), "frente": float(frente) + 0.5 * float(dir.x + dir.y), "eje": eje, "raja": raja, "polvo": pol[0], "piedras": pol[1]})


# ------------------------------------------------------------
#  LO QUE PIDE QUIEN MANDA (la sala, fase 4)
# ------------------------------------------------------------
func abrir(i: int) -> void:
	if _r[i]["estado"] == CERRADA:
		_pasar(i, TIEMBLA)


func cerrar(i: int) -> void:
	if _r[i]["estado"] in [ABIERTA, ABRE, TIEMBLA]:
		_pasar(i, CIERRA)


# Sin animacion (al entrar a un piso con la ruina ya abierta).
func abierta_ya(i: int) -> void:
	_pasar(i, ABRE)
	_pasar(i, ABIERTA)


# (fase 4) La sala avisa de que se va a cerrar: tiembla y cae polvo, sin cambiar nada.
func avisar(i: int) -> void:
	_r[i]["aviso"] = T_AVISO


func cosas(i: int) -> Node2D:
	return _r[i]["cosas"]


func estado(i: int) -> int:
	return int(_r[i]["estado"])


# ------------------------------------------------------------
#  LOS CAMBIOS DE ESTADO
# ------------------------------------------------------------
func _pasar(i: int, e: int) -> void:
	var r: Dictionary = _r[i]
	var antes: int = r["estado"]
	r["estado"] = e
	r["t"] = 0.0
	var capas: Dictionary = r["capas"]
	match e:
		TIEMBLA:
			r["raja"].visible = true
			r["raja"].progreso = 0.0
			r["raja"].modulate.a = 1.0
		ABRE:   # ya pasa la luz: se ve abrirse
			_luz(i, true)
		ABIERTA:   # lo de mas adentro, de golpe (lejos y a oscuras)
			_copiar(_fo, r["caja"])
			capas["suelo"].visible = true
			capas["muro"].visible = true
			r["cosas"].visible = true
			r["raja"].visible = false
			(r["polvo"] as CPUParticles2D).emitting = false
			(r["piedras"] as CPUParticles2D).emitting = false
			_choque(r)
			var m: TileMapLayer = capas["boca_muro"]
			m.get_parent().move_child(m, (capas["muro"] as Node).get_index() + 1)
			m.modulate.a = 0.0
			create_tween().tween_property(m, "modulate:a", 1.0, T_MURO)
		CIERRA:   # (la luz se corta al acabar: si no, no se ve cerrarse)
			_copiar(_fc, r["caja"])
			capas["suelo"].visible = false
			capas["muro"].visible = false
			r["cosas"].visible = false
			_debajo(capas["boca_muro"])
			capas["boca_muro"].modulate.a = 1.0
			if antes == TIEMBLA:   # no llego a abrirse: se cierra sin mas
				_pasar(i, CERRADA)
		CERRADA:
			_copiar(_fc, r["caja"])
			r["raja"].visible = false
			(r["polvo"] as CPUParticles2D).emitting = false
			(r["piedras"] as CPUParticles2D).emitting = false
			capas["suelo"].visible = false
			capas["muro"].visible = false
			if antes != CERRADA:
				_choque(r)
				_luz(i, false)
	_tex.update(_img)


func _process(d: float) -> void:
	var sac: float = 0.0
	var cambio: bool = false
	for i in _r.size():
		var r: Dictionary = _r[i]
		var e: int = r["estado"]
		if e == CERRADA or e == ABIERTA:
			var av: float = float(r.get("aviso", 0.0))
			if av > 0.0:
				r["aviso"] = av - d
				(r["polvo"] as CPUParticles2D).emitting = av - d > 0.0
				sac = maxf(sac, 0.8)
			continue
		r["t"] += d
		var t: float = r["t"]
		var abre: float = 0.0
		var tiembla: float = 0.0
		var raja = r["raja"]
		match e:
			TIEMBLA:
				tiembla = t / T_TIEMBLA
				raja.progreso = minf(tiembla, 1.0)
				if t >= T_TIEMBLA:
					_pasar(i, ABRE)
					continue
			ABRE:
				var u: float = minf(t / T_ABRE, 1.0)
				abre = u * u * (3.0 - 2.0 * u)   # arranca despacio, va y frena
				tiembla = 1.0 - u * 0.4
				raja.modulate.a = clampf(1.0 - abre * 2.5, 0.0, 1.0)   # la grieta se la lleva la roca
				if t >= T_ABRE:
					_pasar(i, ABIERTA)
					continue
			CIERRA:
				var u: float = minf(t / T_CIERRA, 1.0)
				abre = 1.0 - u * u * (3.0 - 2.0 * u)
				tiembla = 0.6
				if t >= T_CIERRA:
					_pasar(i, CERRADA)
					continue
		(r["polvo"] as CPUParticles2D).emitting = tiembla > 0.1
		(r["piedras"] as CPUParticles2D).emitting = abre > 0.02 and abre < 0.97
		if e != TIEMBLA:
			_mezclar(r, abre)
			cambio = true
		sac = maxf(sac, tiembla)
	if cambio:
		_tex.update(_img)
	_temblar(sac)


# El campo de la boca: el de cerrada, y donde ya se ha abierto, el de abierta: desde el eje del tapon hacia los lados y
# desde la pared hacia dentro del pasillo (al cerrarse, al reves: de dentro hacia la pared).
func _mezclar(r: Dictionary, abre: float) -> void:
	var zona: Rect2i = r["zona"]
	var hz: bool = r["horizontal"]
	var eje: float = (r["eje"] as Vector2).x if hz else (r["eje"] as Vector2).y
	var medio: float = 1.5 + 1.0
	var dir: Vector2 = r["dir"]
	var frente: float = r["frente"]
	var w: int = _img.get_width()
	var h: int = _img.get_height()
	for py in range(maxi(0, zona.position.y * P), mini(h, zona.end.y * P)):
		for px in range(maxi(0, zona.position.x * P), mini(w, zona.end.x * P)):
			var c: float = (float(px) + 0.5) / P if hz else (float(py) + 0.5) / P
			var o: float = clampf((abre * medio - absf(c - eje)) / 0.8 + 0.5, 0.0, 1.0)
			var hondo: float = (Vector2(px + 0.5, py + 0.5) / P).dot(dir) - frente
			o *= clampf((abre * ALCANCE - hondo) / 1.5 + 0.5, 0.0, 1.0)
			var v: float = lerpf(_fc.get_pixel(px, py).r, _fo.get_pixel(px, py).r, o)
			_img.set_pixel(px, py, Color(v, v, v))


# La camara del que mira, a saltos de pixel (por offset: se quita lo que se puso el fotograma anterior).
func _temblar(fuerza: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	_salto -= get_process_delta_time()
	if fuerza > 0.0 and _salto > 0.0:
		return
	_salto = T_SALTO
	cam.offset -= _sacudida
	var f: float = TEMBLOR * fuerza
	_sacudida = Vector2(randf_range(-f, f), randf_range(-f, f)).round() if f > 0.0 else Vector2.ZERO
	cam.offset += _sacudida


func _exit_tree() -> void:
	_temblar(0.0)


# ------------------------------------------------------------
#  PIEZAS
# ------------------------------------------------------------
func _copiar(de: Image, caja: Rect2i) -> void:
	_img.blit_rect(de, Rect2i(caja.position * P, caja.size * P), caja.position * P)


func _choque(r: Dictionary) -> void:
	var cuerpo := get_parent().get_node_or_null("Muros") as StaticBody2D
	if cuerpo != null:
		_Choque.rehacer(cuerpo, gen, _img, r["caja"])


# La luz (Vision) pasa por el tapon abierto. La rejilla del piso no se toca.
func _luz(i: int, abierto: bool) -> void:
	var niebla := get_parent().get_parent().find_child("Niebla", false, false)
	if niebla == null or not ("vision" in niebla):
		return
	var v = niebla.vision
	var s: int = Vision.SUB
	for c in gen.ruinas[i]["tapon"]:
		for dy in s:
			for dx in s:
				var x: int = (c as Vector2i).x * s + dx
				var y: int = (c as Vector2i).y * s + dy
				if x < v.ancho and y < v.alto:
					v._solido[y * v.ancho + x] = 0 if abierto else 1
	if niebla.has_method("_olvidar_pasada"):
		niebla._olvidar_pasada()   # (si nadie se mueve, la niebla no recalcula)


func _debajo(capa: Node) -> void:
	capa.get_parent().move_child(capa, _roca.get_index())


# El polvo que cae del tapon mientras tiembla y los cascotes mientras se abre (los de la lamina).
func _nube(pos: Vector2, caja: Vector2) -> Array:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 30
	p.amount = 110
	p.lifetime = 1.4
	p.emitting = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = caja
	p.direction = Vector2(0, 1)
	p.spread = 60.0
	p.gravity = Vector2(0, 160)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 6.0
	p.color = Color(0.62, 0.58, 0.68, 0.8)
	add_child(p)
	var q := p.duplicate() as CPUParticles2D
	q.amount = 26
	q.lifetime = 0.8
	q.scale_amount_min = 4.0
	q.scale_amount_max = 7.0
	q.gravity = Vector2(0, 420)
	q.initial_velocity_min = 30.0
	q.initial_velocity_max = 90.0
	q.spread = 80.0
	q.color = Color(0.22, 0.2, 0.27)
	q.emitting = false
	add_child(q)
	return [p, q]
