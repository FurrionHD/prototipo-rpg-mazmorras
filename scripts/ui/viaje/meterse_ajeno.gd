# ============================================================
#  meterse_ajeno.gd  (sin class_name: por preload)  --  TU COMPAÑERO SE METE POR UNA ESCALERA, visto desde fuera (17/12, el
#  jefe: "mi hermano tiene que ver desde fuera como estan entrando si esta cerca y viceversa"). Mueve solo los DIBUJOS de
#  sus cuerpos por el mismo camino que ve el en su pantalla (marcha_escalera.gd) y los deja sin ver: los cuerpos se van
#  cuando la sala dice que ya esta en el otro lado y el dibujo ha acabado de bajar (net_escaleras.acaba_de_irse). Lo lanza net_escaleras.gd.
# ============================================================
extends Node

const _Marcha := preload("res://scripts/ui/viaje/marcha_escalera.gd")
const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")
const TOPE := 15.0         # si a estas alturas sigue aqui, no se ha ido: se le vuelve a ver

var _t: float = 0.0
var _marcha: RefCounted = _Marcha.new()
var _cuerpos: Array = []
var _borde: Sprite2D = null
var _base: Array = []


static func lanzar(padre: Node, cuerpos: Array) -> Node:
	cuerpos = cuerpos.filter(func(c: Variant) -> bool:
		return is_instance_valid(c) and c.get("_muneco") != null and c._muneco.hay_dibujo())
	if cuerpos.is_empty():
		return null
	var sitio: Dictionary = _Marcha.sitio_cerca(padre.get_tree(), cuerpos[0].global_position)
	if sitio.is_empty():
		return null
	var n: Node = load("res://scripts/ui/viaje/meterse_ajeno.gd").new()
	n.name = "MeterseAjeno"
	n.process_priority = 100   # despues de que cada cuerpo haya decidido su dibujo, y de Game._ordenar_munecos
	n._cuerpos = cuerpos
	n._base = cuerpos.map(func(c: Node2D) -> Vector2: return c._muneco.position)
	n._marcha.preparar(sitio, cuerpos.map(func(c: Node2D) -> Vector2: return c._muneco.global_position))
	if sitio["plaza"]:
		n._borde = _Caracol.borde_puesto()
		n._borde.z_as_relative = false
		n._borde.z_index = Game.Z_PERSONAJES - 1
		n.add_child(n._borde)
	for c in cuerpos:
		c.set_meta(&"metiendose", true)
	padre.add_child(n)
	n._poner()
	return n


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	if not _cuerpos.any(func(c: Variant) -> bool: return is_instance_valid(c)):
		queue_free()
		return
	var dentro: bool = range(_marcha.quienes.size()).all(func(k: int) -> bool: return not _marcha.como_va(k, _t - 0.1)["visto"])
	if dentro:
		for c in _cuerpos:
			if is_instance_valid(c) and c.has_meta(&"borrar"):
				c.queue_free()
	if _t > TOPE:
		_soltar()
		queue_free()
		return
	_poner()


func _poner() -> void:
	var n: int = _marcha.quienes.size()
	for k in n:
		var i: int = _marcha.quienes[k]["i"]
		var c = _cuerpos[i]
		if not is_instance_valid(c) or not is_instance_valid(c._muneco):
			continue
		var e: Dictionary = _marcha.como_va(k, _t)
		var mu: MunecoJugador = c._muneco
		mu.global_position = e["pos"]
		mu.visible = e["visto"]
		mu.modulate = Color(e["luz"], e["luz"], e["luz"])
		mu.mandado = false
		mu.animar(e["anim"])
		mu.mandado = true
		if e["bajando"]:
			mu.z_index = Game.Z_PERSONAJES - 2 - Game.BANDA_MUNECO * (n - k)
		for h in mu.get_children():
			if h is SombraSuelo:
				h.visible = not e["dentro"]
		if c.get("_nombre") != null:
			c._nombre.visible = _t < 0.1   # el letrero va con el cuerpo, que no se mueve


func _soltar() -> void:
	for i in _cuerpos.size():
		var c = _cuerpos[i]
		if is_instance_valid(c) and is_instance_valid(c._muneco):
			c.remove_meta(&"metiendose")
			c._muneco.position = _base[i]
			c._muneco.visible = true
			c._muneco.mandado = false
			c._muneco.modulate = Color.WHITE
			if c.get("_nombre") != null:
				c._nombre.visible = true
