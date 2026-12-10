# ============================================================
# LOS BARROTES Y LA PALANCA DE LAS RUINAS EN EL PISO (fase 6b, 09/12). Los datos salen de scripts/world/ruinas_puzle.gd
# (la sala del cofre, sus entradas y la sala de la palanca); aqui se pintan, chocan y se mueven. Lo monta geometria.gd con
# el tapon (los dibujos van en sus "cosas": solo se ven con la ruina abierta) y lo manda LA SALA (net_ruinas):
#   abrir(i)       los barrotes se hunden; al acabar dejan pasar
#   cerrar_ya(i)   echados y el puzle escondido, de golpe (cada vez que la ruina se abre o se cierra)
#   abiertos_ya(i) hundidos sin animacion (al llegar con el puzle ya resuelto)
#   mecs           (10/12) los mecanismos del puzle (antes una palanca): scripts/world/piso/ruinas_mecanismos.gd
# Arte: tools/arte_ruinas_cofre.py, horneado por tools/hornear_ruinas_ambiente.py. Sin class_name: por preload.
# ============================================================
extends Node2D

const _Mecs := preload("res://scripts/world/piso/ruinas_mecanismos.gd")
const RUTA := "res://assets/sprites/ambiente/ruinas/"
const ARTE := 2.0          # px de juego por px de arte (como ambiente.gd)
const PASOS := 5           # barrotes_<frente|lado>_<E>_<0..4>
# (09/12, el jefe: "lo de arriba de la valla alineado con lo de arriba de la pared") la fila 0 del dibujo = lo alto de la
# celda de la entrada (lo alto del muro), la ranura en el pie. Los de lado, un dibujo por entrada (barrotes_lado_<E>_<n>_<paso>).
const LADO_MAX := 6        # (tools/hornear_ruinas_ambiente.py)
const T_BAJA := 1.4

var gen
var _r: Array = []   # por ruina: {} sin puzle; si no {"est", "ent": [{"sprites", "forma", "frente"}], "abiertos", "t", "mueve"}
var mecs: Node2D
var _tex: Dictionary = {}


static func montar(geo: Node2D, g, tapon) -> Node2D:
	if tapon == null:
		return null
	var b = (load("res://scripts/world/piso/ruinas_barrotes.gd") as Script).new()
	b.name = "RuinasBarrotes"
	geo.add_child(b)
	b._preparar(g, tapon)
	return b


func _preparar(g, tapon) -> void:
	gen = g
	var cel: float = float(DungeonGenerator.CELDA)
	var cuerpo := StaticBody2D.new()   # (en la capa de los muros, como Muros)
	cuerpo.name = "Choque"
	add_child(cuerpo)
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		if int(r.get("cofre", -1)) < 0:
			_r.append({})
			continue
		var est: String = "ABC"[int(r["estilo"])]
		var cosas: Node2D = tapon.cosas(i)
		var ent: Array = []
		for e in r["entradas"]:
			var frente: bool = e["frente"]
			var sprites: Array = []
			var rect: Rect2i = e["rect"]
			# de frente, una por celda (el dibujo de 3 recortado a 1); de lado, una por entrada
			var sitios: Array = e["celdas"] if frente else [rect.position]
			for c in sitios:
				var s := Sprite2D.new()
				s.centered = false
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.scale = Vector2(ARTE, ARTE)
				if frente:
					s.region_enabled = true
					s.region_rect = Rect2(0, 0, 16, 18)
					s.position = Vector2((c as Vector2i).x * cel, (c as Vector2i).y * cel)
				else:
					s.position = Vector2((c as Vector2i).x * cel + cel * 0.5 - 5.0 * ARTE, ((c as Vector2i).y - 1) * cel)   # (desde el muro de arriba)
				cosas.add_child(s)
				sprites.append(s)
			var forma := CollisionShape2D.new()
			var caja := RectangleShape2D.new()
			caja.size = Vector2(rect.size) * cel
			forma.shape = caja
			forma.position = (Vector2(rect.position) + Vector2(rect.size) * 0.5) * cel
			cuerpo.add_child(forma)
			ent.append({"sprites": sprites, "forma": forma, "frente": frente, "n": clampi(rect.size.y, 1, LADO_MAX)})
		_r.append({"est": est, "ent": ent, "abiertos": false, "t": 0.0, "mueve": 0})
		_pintar(i, 1.0)
	mecs = _Mecs.new()   # (10/12) los mecanismos de la pared, las placas y la nota
	mecs.name = "Mecanismos"
	add_child(mecs)
	mecs.preparar(gen, tapon, ARTE)


func _textura(est: String, frente: bool, n: int, paso: int) -> Texture2D:
	var k: String = ("barrotes_frente_%s_%d" % [est, paso]) if frente else ("barrotes_lado_%s_%d_%d" % [est, n, paso])
	if not _tex.has(k):
		_tex[k] = load(RUTA + k + ".png")
	return _tex[k]


# alto: 1 = echados, 0 = hundidos.
func _pintar(i: int, alto: float) -> void:
	var r: Dictionary = _r[i]
	var paso: int = clampi(int(round(alto * float(PASOS - 1))), 0, PASOS - 1)
	for e in r["ent"]:
		var tex: Texture2D = _textura(r["est"], e["frente"], int(e["n"]), paso)
		for s in e["sprites"]:
			(s as Sprite2D).texture = tex


# ------------------------------------------------------------
#  LO QUE PIDE LA SALA
# ------------------------------------------------------------
func lleva_puzle(i: int) -> bool:
	return i >= 0 and i < _r.size() and not _r[i].is_empty()


func abiertos(i: int) -> bool:
	return lleva_puzle(i) and bool(_r[i]["abiertos"])


func abrir(i: int) -> void:
	if not lleva_puzle(i) or _r[i]["abiertos"]:
		return
	_r[i]["abiertos"] = true
	_r[i]["mueve"] = 1
	_r[i]["t"] = 0.0


func abiertos_ya(i: int) -> void:
	if not lleva_puzle(i):
		return
	_r[i]["abiertos"] = true
	_r[i]["mueve"] = 0
	_pintar(i, 0.0)
	_choque(i, false)


func cerrar_ya(i: int) -> void:
	if not lleva_puzle(i):
		return
	_r[i]["abiertos"] = false
	_r[i]["mueve"] = 0
	mecs.aplicar(i, {})
	_pintar(i, 1.0)
	_choque(i, true)


func _choque(i: int, echados: bool) -> void:
	for e in _r[i]["ent"]:
		(e["forma"] as CollisionShape2D).set_deferred("disabled", not echados)


func _process(d: float) -> void:
	for i in _r.size():
		var r: Dictionary = _r[i]
		if r.is_empty() or int(r["mueve"]) == 0:
			continue
		r["t"] += d
		var u: float = minf(float(r["t"]) / T_BAJA, 1.0)
		_pintar(i, 1.0 - u * u)   # arrancan despacio (pesan) y acaban de golpe
		if u >= 1.0:
			r["mueve"] = 0
			_choque(i, false)
