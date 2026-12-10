# ============================================================
# LOS MECANISMOS DEL PUZLE DE CADA RUINA EN EL PISO (10/12; sustituye a la palanca de la fase 6b). NO VIENEN DE BASE (el
# jefe: "se generan en el momento en que se abre la zona"): LA SALA (scripts/net/red/ruinas_puzle_sala.gd) los elige en cada
# apertura y manda donde va cada uno; aqui se montan en las "cosas" de la ruina (solo se ven con ella abierta) y se pintan:
#   aplicar(i, e)  e = {"ap": n de apertura, "sitios": {id: [celda, tipo o glifo]}, "nota_c": celda, "abajo": [id],
#                  "hecho": bool, "nota": texto}   ({} = nada: se quita todo)
#   nodo(i, id)    el nodo de un mecanismo (las pruebas)
# ids: 0..9 los de pared, 10..12 las placas, 20..23 las palanquitas. Lo monta ruinas_barrotes.gd. Sin class_name: preload.
# ============================================================
extends Node2D

const _Mec := preload("res://scripts/world/piso/ruinas_mecanismo.gd")
const _Nota := preload("res://scripts/world/piso/ruinas_nota.gd")
const PLACA := 10
const PALANCA := 20

var gen
var _tapon
var _arte: float = 2.0
var _r: Dictionary = {}   # ruina -> {"ap", "mecs": {id: nodo}, "nota": nodo o null}


func preparar(g, tapon, arte: float) -> void:
	gen = g
	_tapon = tapon
	_arte = arte


func lleva(i: int) -> bool:
	return _r.has(i)


func ids(i: int) -> Array:
	return (_r[i]["mecs"] as Dictionary).keys() if lleva(i) else []


func nodo(i: int, id: int) -> Node2D:
	return (_r[i]["mecs"] as Dictionary).get(id) if lleva(i) else null


func nota(i: int) -> Node2D:
	return _r[i]["nota"] if lleva(i) else null


func aplicar(i: int, e: Dictionary) -> void:
	if e.is_empty() or not e.has("sitios"):
		_quitar(i)
		return
	if not lleva(i) or int(_r[i]["ap"]) != int(e.get("ap", -1)):
		_montar(i, e)
	var abajo: Array = e.get("abajo", [])
	for id in _r[i]["mecs"]:
		var n = _r[i]["mecs"][id]
		n.poner(true, abajo.has(id), "", bool(e.get("hecho", false)))
	if _r[i]["nota"] != null:
		_r[i]["nota"].poner(String(e.get("nota", "")))


func _montar(i: int, e: Dictionary) -> void:
	_quitar(i)
	var r: Dictionary = gen.ruinas[i]
	var est: String = "ABC"[int(r["estilo"])]
	var cosas: Node2D = _tapon.cosas(i)
	var mecs: Dictionary = {}
	var sitios: Dictionary = e["sitios"]
	for id in sitios:
		var n = _Mec.new()
		n.name = "Mec%d_%d" % [i, int(id)]
		n.ruina = i
		n.id = int(id)
		n.position = gen.centro_px(sitios[id][0])
		cosas.add_child(n)
		n.montar(est, _arte, int(id) >= PLACA and int(id) < PALANCA, String(sitios[id][1]))
		mecs[int(id)] = n
	var nt = null
	if e.get("nota_c", Vector2i(-1, -1)) != Vector2i(-1, -1) and String(e.get("nota", "")) != "":
		nt = _Nota.new()
		nt.name = "Nota%d" % i
		nt.position = gen.centro_px(e["nota_c"])
		cosas.add_child(nt)
		nt.montar(_arte)
	_r[i] = {"ap": int(e.get("ap", -1)), "mecs": mecs, "nota": nt}


func _quitar(i: int) -> void:
	if not lleva(i):
		return
	for id in _r[i]["mecs"]:
		(_r[i]["mecs"][id] as Node).queue_free()
	if _r[i]["nota"] != null:
		_r[i]["nota"].poner("")
		(_r[i]["nota"] as Node).queue_free()
	_r.erase(i)
