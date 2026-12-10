# ============================================================
# LOS COFRES DE LAS RUINAS EN EL PISO (fase 6d, 09/12). En la sala del cofre (scripts/world/ruinas_puzle.gd) caben hasta
# MAX; cuantos salen cada vez lo tira LA SALA por los jugadores del piso (net/red/ruinas_cofres_sala.gd) cuando entra el
# primero, y aqui solo se ven, chocan y se abren. Los sitios salen del generador: son los mismos en la sala y en cada juego.
# Lo monta geometria.gd con el tapon (van en sus "cosas": solo se ven con la ruina abierta).
#   poner(i, n, abiertos)  se ven los n primeros, abiertos los de la lista (n = 0: ninguno)
#   abrir(i, k)            el cofre k, abierto
#   cofre_de(i, k)         el nodo (la sala mira si llegas)
#   caben(i)               cuantos sitios hay (la sala no tira mas)
# Sin class_name: por preload.
# ============================================================
extends Node2D

const _Cofre := preload("res://scripts/world/piso/ruinas_cofre.gd")
const MAX := 4
const ARTE := 2.0
const PIES := 3

var gen
var _r: Array = []   # por ruina: los cofres (vacio sin puzle)


static func montar(geo: Node2D, g, tapon) -> Node2D:
	if tapon == null:
		return null
	var c = (load("res://scripts/world/piso/ruinas_cofres.gd") as Script).new()
	c.name = "RuinasCofres"
	geo.add_child(c)
	c._preparar(g, tapon)
	return c


func _preparar(g, tapon) -> void:
	gen = g
	var cel: float = float(DungeonGenerator.CELDA)
	for i in gen.ruinas.size():
		var r: Dictionary = gen.ruinas[i]
		var lista: Array = []
		_r.append(lista)
		if int(r.get("cofre", -1)) < 0:
			continue
		var est: String = "ABC"[int(r["estilo"])]
		for c in sitios(gen, r["salas"][int(r["cofre"])]):
			var co = _Cofre.new()
			co.name = "Cofre%d_%d" % [i, lista.size()]
			co.ruina = i
			co.k = lista.size()
			co.position = (Vector2(c) + Vector2(0.5, 0.5)) * cel
			tapon.cosas(i).add_child(co)
			co.montar(est, ARTE, PIES)
			lista.append(co)
			_ordenar.call_deferred(co)


# (10/12, playtest: "el cofre lo atravesaban los enemigos por encima") el cofre se pinta JUNTO AL JUGADOR Y LOS BICHOS (el
# padre del piso, como los nodos de recolección), ordenado por su pie; en las cosas de la ruina iba por debajo de todos.
# Diferido: al montar el piso su padre aun esta ocupado. Se esconde solo al cerrarse la ruina (poner).
func _ordenar(co: Node2D) -> void:
	var piso: Node = get_parent().get_parent() if get_parent() != null else null
	var mundo: Node = piso.get_parent() if piso != null else null
	if mundo != null and is_instance_valid(co):
		co.reparent(mundo)


# Hasta MAX sitios para cofres en la sala s, de su medio hacia fuera: cada uno pide 3 celdas de suelo en su fila y las 3 de
# encima (la tapa), sin pisarse con otro ni ponerse en el medio justo (alli nace el guardian: ruinas_bichos).
static func sitios(g, s: Rect2i) -> Array:
	var out: Array = []
	var dentro: Rect2i = s.grow(-1)
	var m: Vector2i = s.get_center()
	var cand: Array = []
	for y in range(dentro.position.y + 1, dentro.end.y):
		for x in range(dentro.position.x + 1, dentro.end.x - 1):
			cand.append(Vector2i(x, y))
	cand.sort_custom(func(a, b):
		var da: int = (a - m).length_squared()
		var db: int = (b - m).length_squared()
		return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	for c in cand:
		if out.size() >= MAX:
			break
		if absi(c.x - m.x) <= 1 and absi(c.y - m.y) <= 1:
			continue
		var libre: bool = true
		for dy in [-1, 0]:
			for dx in [-1, 0, 1]:
				if g.solido[(c.y + dy) * g.ancho + c.x + dx] != 0:
					libre = false
		for o in out:
			if absi((o as Vector2i).x - c.x) < 3 and absi((o as Vector2i).y - c.y) < 2:
				libre = false
		if libre:
			out.append(c)
	return out


# ------------------------------------------------------------
#  LO QUE PIDE LA SALA
# ------------------------------------------------------------
func caben(i: int) -> int:
	return (_r[i] as Array).size() if i >= 0 and i < _r.size() else 0


func cofre_de(i: int, k: int) -> Node2D:
	return _r[i][k] if k >= 0 and k < caben(i) else null


func poner(i: int, n: int, abiertos: Array) -> void:
	for k in caben(i):
		_r[i][k].poner(k < n, abiertos.has(k))


func abrir(i: int, k: int) -> void:
	var co: Node2D = cofre_de(i, k)
	if co != null:
		co.poner(true, true)
