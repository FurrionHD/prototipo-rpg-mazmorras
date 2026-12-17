# ============================================================
#  salir_escalera.gd  (sin class_name: por preload)  --  EL GRUPO SALE ANDANDO POR LA ESCALERA por la que llega y cada uno
#  va a su puesto (17/12, el jefe: "se ve como se colocan en su posicion y todo eso y no es tan antinatural").
#  Los CUERPOS ya estan en su puesto (llegada_formacion.gd): aqui solo se mueve el DIBUJO, que sale del fondo de la escalera
#  y alcanza a su cuerpo. Asi la sala no ve pasos raros y se puede echar a andar cuando se quiera: lo que le falte al
#  dibujo se va acortando solo.
# ============================================================
extends Node

const HONDO := 46.0        # px de mundo hacia dentro de la pared desde la boca: los ultimos peldaños
const RECTO := 10.0        # sale recto hasta aqui delante de la boca; luego, a su puesto
const PASO := 120.0        # px por segundo
const CADA := 0.26         # entre uno y el siguiente

var _quienes: Array = []   # {cuerpo, mu, base, ruta: [desde, boca, puesto], largo, sale}
var _boca: Vector2
var _normal: Vector2
var _oscuro: bool          # sube desde lo hondo (nace en sombra) o baja de donde hay luz
var _t: float = 0.0


# 'cuerpos' en el orden en que salen. Cada uno con su MunecoJugador en _muneco.
static func lanzar(padre: Node, cuerpos: Array, boca: Vector2, normal: Vector2, desde_abajo: bool) -> Node:
	var n: Node = load("res://scripts/actors/player/salir_escalera.gd").new()
	n.name = "SalirEscalera"
	n._boca = boca
	n._normal = normal.normalized()
	n._oscuro = desde_abajo
	padre.add_child(n)
	for c in cuerpos:
		n._apuntar(c)
	n._poner()
	return n


func _ready() -> void:
	process_priority = 100   # despues de que cada cuerpo haya decidido su dibujo


func _apuntar(c: Node2D) -> void:
	var mu = c.get("_muneco")
	if mu == null or not mu.hay_dibujo():
		return
	# el puesto es donde esta el cuerpo; la boca se mide a la altura de sus pies, como el
	var ruta: Array = [_boca - _normal * HONDO, _boca + _normal * RECTO, c.global_position]
	_quienes.append({"cuerpo": c, "mu": mu, "base": mu.position, "ruta": ruta, "sale": CADA * _quienes.size(),
		"largo": ruta[0].distance_to(ruta[1]) + ruta[1].distance_to(ruta[2])})


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	_poner()
	if _quienes.is_empty():
		queue_free()


func _poner() -> void:
	for q in _quienes.duplicate():
		if not is_instance_valid(q["cuerpo"]) or not is_instance_valid(q["mu"]):
			_quienes.erase(q)
			continue
		var mu = q["mu"]
		var t: float = _t - float(q["sale"])
		var anda: float = maxf(t, 0.0) * PASO
		if anda >= float(q["largo"]):
			_soltar(q)
			_quienes.erase(q)
			continue
		var r: Array = q["ruta"]
		var uno: float = r[0].distance_to(r[1])
		var tramo: int = 0 if anda < uno else 1
		var p: Vector2 = r[0].move_toward(r[1], anda) if tramo == 0 else r[1].move_toward(r[2], anda - uno)
		mu.position = q["base"] + (p - r[2])
		mu.visible = t > 0.0
		# nace en la sombra y se va aclarando, a saltos; nunca transparente, que se le veria por dentro
		var luz: float = ceilf(clampf(anda / (HONDO if _oscuro else HONDO * 0.5), 0.0, 1.0) * 6.0) / 6.0
		mu.modulate = Color(luz, luz, luz)
		# con el cuerpo quieto, el andar lo pone esto; si ya se mueve, manda el suyo
		var quieto: bool = (q["cuerpo"].global_position - r[2]).length() < 1.0
		mu.mandado = false
		if quieto:
			mu.animar("walk_%d" % SpriteLienzo.dir8(r[tramo + 1] - r[tramo]))
			mu.mandado = true


func _soltar(q: Dictionary) -> void:
	var mu = q["mu"]
	mu.position = q["base"]
	mu.modulate = Color.WHITE
	mu.visible = true
	mu.mandado = false
	mu.animar("idle_%d" % SpriteLienzo.dir8(_normal))


func _exit_tree() -> void:
	for q in _quienes:
		if is_instance_valid(q["cuerpo"]) and is_instance_valid(q["mu"]):
			_soltar(q)
