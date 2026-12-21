# ============================================================
#  ver_subida_nuevos.gd  --  HERRAMIENTA, no parte del juego (21/12).
#  LA SUBIDA DE NIVEL EN EL PUEBLO CON LOS PERSONAJES NUEVOS: el visor de siempre (dev_subida_nivel.gd), poniendo el nuevo
#  encima de los del grupo, y con sus gestos: se eleva con los brazos abiertos, sale del capullo de golpe, cae y se levanta;
#  sus compañeros levantan el puño. Se cierra sola (para --write-movie).
# ============================================================
extends "res://tools/visores/dev_subida_nivel.gd"

const Nuevo = preload("res://tools/visores/muneco_nuevo.gd")
const Subida = preload("res://scripts/town/subida_mundo.gd")

var _escena: Node2D
var _vestidos: Dictionary = {}


func _enter_tree() -> void:
	get_tree().node_added.connect(_nace)


func _nace(n: Node) -> void:
	if n.get_script() == Subida:
		_escena = n
	elif n is MunecoJugador:
		n.ready.connect(_vestir.bind(n), CONNECT_ONE_SHOT)


func _process(_d: float) -> void:
	for n in _vestidos.keys():   # el juego vuelve a montar el muñeco al cambiar de ficha
		if not is_instance_valid(n):
			_vestidos.erase(n)
		elif _vestidos[n] == null or not is_instance_valid(_vestidos[n]):
			_vestir(n)


func _vestir(mu: Node2D) -> void:
	_vestidos[mu] = null
	var pj: PersonajeData = mu.get("_pj")
	if pj == null or mu.has_node("Nuevo"):
		return
	var i: int = [Game.grupo.lider(), Game.grupo.companeros()].reduce(func(a, b): return a + b if b is Array else a + [b], []).find(pj)
	if i < 0:
		return
	var s: Sprite2D = Nuevo.poner(mu, i)
	s.guion = _gesto
	_vestidos[mu] = s


func _gesto(mu: Node) -> Array:
	if _escena == null or not is_instance_valid(_escena):
		return []
	var t: float = _escena.get("_t")
	var d: float = t - Subida.ESTALLA
	if mu != _escena.get("_mu"):
		# los que miran: al estallar, el puño arriba
		if _escena.is_ancestor_of(mu) or d < 0.35 or d > 1.5 or not (mu.get_parent() is Node2D):
			return []
		return ["celebrar", int(String(mu.call("anim_actual")).get_slice("_", 1)), -1]
	if t < Subida.SUBE:
		return []
	if d < -0.15:
		return ["capullo", 0, mini(int((t - Subida.SUBE) / 1.3 * 16.0), 15)]
	if d < 0.0:
		return ["estallido", 0, 1]
	var baja: float = Subida.BAJA - Subida.ESTALLA
	if d < baja:
		return ["estallido", 0, mini(3 + int(d / baja * 4.0), 6)]
	return ["estallido", 0, mini(7 + int((d - baja) / 0.11), 11)]
