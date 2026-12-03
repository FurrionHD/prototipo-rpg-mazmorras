# ============================================================
# LOS FILOS: limpiar, alargar, piezas, franjas y donde va cada filo
# (tema de ver_ataques_dirs.gd; llega a la capa por _va)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/ver_ataques_dirs.gd")

var _va   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_va = capa


# ATAQUES_FILO=1 (05/11, el jefe: el corte del set Filo de aire "en conjunto con el efecto de un ataque de verdad"): en cada
# viñeta del efecto sale tambien el corte de viento a los que estan en la franja ALARGADA (y no en la normal); si no hay
# nadie, un bicho de muestra en ella. Mismos numeros que el set (set_segadora.tres).
const FILO_MAS := 0.3
const FILO_LINEA := 0.4
const FILO_DETRAS := 50.0
const FILO_IMPACTO := 0.32   # cuando llega el corte (aprox.: justo tras el golpe del arma)
var _filo_cortes: Array = []
var _filo_figs: Array = []


func _filo_limpiar() -> void:
	for c in _filo_cortes:
		if is_instance_valid(c):
			(c as Node).queue_free()
	_filo_cortes.clear()
	for fg in _filo_figs:
		if is_instance_valid(fg):
			(fg as Node).queue_free()
	_filo_figs.clear()


func _filo_alargada(f):
	var f2 = null
	match f.tipo:
		CombatFormas.Tipo.CONO:
			f2 = CombatFormas.cono(f.origen, f.dir, f.radio * (1.0 + FILO_MAS), f.apertura)
		CombatFormas.Tipo.CIRCULO:
			f2 = CombatFormas.circulo(f.centro, f.radio * (1.0 + FILO_MAS))
		CombatFormas.Tipo.LINEA:
			f2 = CombatFormas.linea(f.origen, f.dir, f.largo * (1.0 + FILO_LINEA), f.ancho)
	if f2 != null:
		# LA MISMA DIRECCION (y lo demas de la forma): el Molinete arranca su giro desde ahi, y un circulo nuevo mira al
		# este; sin esto el de viento iba desfasado del de verdad segun hacia donde mirases (05/11, el jefe lo vio).
		f2.dir = f.dir
		f2.origen = f.origen
		f2.dentro = f.dentro
		f2.tramos = f.tramos
		f2.cunas = f.cunas
	return f2


# EL FILO DE AIRE EN CUALQUIER ARMA (05/11, el jefe: "necesito verlo en todos los efectos que sean muy especificos de
# armas"): sus GOLPES sobre un cuerpo (XAire.golpe: daga, espada, estoque, maza, baston, escudo; todos con la misma firma)
# se repiten, tenidos de viento y a la vez, sobre los de la franja alargada (en el basico, sobre el que queda detras); y
# su AREA (SueloRoto) se repite con la forma alargada, detras de la de verdad.
func _filo_piezas(piezas: Array, f, ab: AbilityData, semilla: int, yo: Vector2) -> void:
	if not _va._filo_on or f == null or ab == null or piezas.is_empty():
		return
	_va._filo_f = null   # (con esto no hace falta la media luna suelta)
	var golpes: Array = []
	var areas: Array = []
	for pz in piezas:
		var n: Node = pz["n"]
		if n == null:
			continue
		# (un golpe sobre un cuerpo: con su caja y SIN forma; la onda del escudo lleva forma y es un area)
		if n.get("_caja") is Rect2 and (n.get("_caja") as Rect2).has_area() and n.get("forma") == null 				and n.get("modo") != null and n.get_script() != null and n.get_script().has_method("golpe"):
			golpes.append(pz)
		else:
			areas.append(pz)   # (el barrido, el giro, la grieta: lo que no es un golpe sobre un cuerpo)
	var basico: bool = ab.nombre.begins_with("Tajo (basico")
	var cajas_v: Array = []
	if basico and not golpes.is_empty():
		var r0: Rect2 = golpes[0]["n"].get("_caja")
		var dir0: Vector2 = (r0.get_center() - yo).normalized()
		var p_v: Vector2 = Vector2(r0.get_center().x, r0.end.y) + dir0 * FILO_DETRAS * 0.8
		for p in _va._enemigos:
			if (p as Vector2).distance_to(p_v) < 14.0:
				cajas_v.append(Rect2(p - Vector2(7, 26), Vector2(14, 26)))
		if cajas_v.is_empty():
			_filo_figs.append(_va._figura(p_v, Color(1.0, 0.55, 0.3)))
			cajas_v.append(Rect2(p_v - Vector2(7, 26), Vector2(14, 26)))
	elif not golpes.is_empty() or (not areas.is_empty() and int(ab.suelo_roto) >= 0):
		cajas_v = _filo_cajas_franja(f)
	if not golpes.is_empty():
		for k in cajas_v.size():
			var tpl: Dictionary = golpes[k % golpes.size()]
			var tn: Node = tpl["n"]
			var r_v: Rect2 = cajas_v[k]
			var hacia_v: Vector2 = (r_v.get_center() - yo).normalized()
			var n_v: Node2D = tn.get_script().golpe(_va, int(tn.get("modo")), r_v.get_center() - hacia_v * 16.0, r_v,
				false, true, k, semilla + 50 + k, 0.0, 1.0)
			if n_v != null:
				n_v.modulate = Mod.FILO_TINTE
				piezas.append({"n": n_v, "t0": float(tpl["t0"])})
	if not areas.is_empty() and int(ab.suelo_roto) >= 0 and not basico:
		var f2 = _filo_alargada(f)
		if f2 != null:
			var s_v: Node2D = SueloRoto.lanzar(_va, f2, ab.suelo_roto, semilla + 7)
			if s_v != null:
				s_v.modulate = Mod.FILO_TINTE
				s_v.z_index -= 1
				piezas.append({"n": s_v, "t0": float(areas[0]["t0"])})


# Los cuerpos de la franja alargada (que la normal no toca); si no hay ninguno, uno de muestra en medio de ella.
func _filo_cajas_franja(f) -> Array:
	var out: Array = []
	var f2 = _filo_alargada(f)
	if f2 == null:
		return out
	for p in _va._enemigos:
		var r := Rect2(p - Vector2(7, 26), Vector2(14, 26))
		if f2.toca(r) and not f.toca(r):
			out.append(r)
	if out.is_empty():
		var dir: Vector2 = f.dir.normalized() if f.dir.length_squared() > 0.01 else Vector2.RIGHT
		var desde: Vector2 = f.centro if f.tipo == CombatFormas.Tipo.CIRCULO else f.origen
		var hasta: float = f.radio * (1.0 + FILO_MAS * 0.6) if f.tipo != CombatFormas.Tipo.LINEA else f.largo * (1.0 + FILO_LINEA * 0.6)
		var p2: Vector2 = desde + dir * hasta + Vector2(0, 13)
		_filo_figs.append(_va._figura(p2, Color(1.0, 0.55, 0.3)))
		out.append(Rect2(p2 - Vector2(7, 26), Vector2(14, 26)))
	return out


func _filo_en(t: float) -> void:
	if not _va._filo_on or _va._filo_f == null:
		return
	if _filo_cortes.is_empty():
		var f = _va._filo_f
		var f2 = null if _va._filo_ab != null and _va._filo_ab.nombre.begins_with("Tajo (basico") else _filo_alargada(f)
		var desde: Vector2 = f.centro if f.tipo == CombatFormas.Tipo.CIRCULO else _va._filo_yo
		var blancos: Array = []
		if f2 != null:
			for p in _va._enemigos:
				var r := Rect2(p - Vector2(7, 26), Vector2(14, 26))
				if f2.toca(r) and not f.toca(r):
					blancos.append(p)
			if blancos.is_empty():
				var dir: Vector2 = f.dir.normalized() if f.dir.length_squared() > 0.01 else Vector2.RIGHT
				var hasta: float = (f.radio * (1.0 + FILO_MAS * 0.6)) if f.tipo != CombatFormas.Tipo.LINEA 					else f.largo * (1.0 + FILO_LINEA * 0.6)
				blancos.append(desde + dir * hasta + Vector2(0, 13))
		else:
			# a uno: por detras del mas cercano hacia donde pega
			var dir2: Vector2 = (f.centro - _va._filo_yo).normalized() if f.centro.distance_squared_to(_va._filo_yo) > 1.0 else Vector2.RIGHT
			desde = _va._filo_yo + dir2 * 30.0
			blancos.append(desde + dir2 * FILO_DETRAS * 0.8 + Vector2(0, 13))
		for p in blancos:
			if not (p in _va._enemigos):
				_filo_figs.append(_va._figura(p, Color(1.0, 0.55, 0.3)))
			var c: CorteVientoAire = CorteVientoAire.lanzar(_va, desde, Rect2(p - Vector2(7, 26), Vector2(14, 26)), FILO_IMPACTO, 1.0)
			c.set_process(false)
			_filo_cortes.append(c)
	for c in _filo_cortes:
		if is_instance_valid(c):
			c._t = t
			c.queue_redraw()
