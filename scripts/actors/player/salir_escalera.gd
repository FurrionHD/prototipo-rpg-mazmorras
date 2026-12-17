# ============================================================
#  salir_escalera.gd  (sin class_name: por preload)  --  EL GRUPO SALE ANDANDO POR LA ESCALERA por la que llega y cada uno
#  va a su puesto (17/12, el jefe: "se ve como se colocan en su posicion y todo eso y no es tan antinatural").
#  Los CUERPOS ya estan en su puesto (llegada_formacion.gd): aqui solo se mueve el DIBUJO, que sale del fondo de la escalera
#  y alcanza a su cuerpo. Asi la sala no ve pasos raros y se puede echar a andar cuando se quiera: lo que le falte al
#  dibujo se va acortando solo.
#    lanzar()           por una escalera de la cueva: rectos desde dentro de la pared
#    lanzar_en_plaza()  por la caracol del pueblo: dando la vuelta por sus peldaños (ui/viaje/caracol_plaza.gd)
# ============================================================
extends Node

const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")
const HONDO := 46.0        # px de mundo hacia dentro de la pared desde la boca: los ultimos peldaños
const RECTO := 10.0        # sale recto hasta aqui delante de la boca; luego, a su puesto
const PASO := 120.0        # px por segundo
const CADA := 0.26         # entre uno y el siguiente
const DESDE := 0.85        # de que altura de la caracol salen (1 = lo mas hondo)
const CADA_PLAZA := 0.34

var _quienes: Array = []   # {cuerpo, mu, base, ruta: puntos hasta su puesto, largo, sale}
var _normal: Vector2 = Vector2.DOWN
var _entrada: PackedVector2Array   # lo comun: del fondo a delante de la boca
var _claro: float = HONDO          # px andados hasta verse a plena luz
var _tapado: float = 0.0           # px andados con el borde de la escalera por delante
var _borde: Sprite2D = null
var _t: float = 0.0


# 'cuerpos' en el orden en que salen. Cada uno con su MunecoJugador en _muneco.
static func lanzar(padre: Node, cuerpos: Array, boca: Vector2, normal: Vector2, desde_abajo: bool) -> Node:
	var n: Node = load("res://scripts/actors/player/salir_escalera.gd").new()
	n._normal = normal.normalized()
	n._entrada = PackedVector2Array([boca - n._normal * HONDO, boca + n._normal * RECTO])
	n._claro = HONDO if desde_abajo else HONDO * 0.5   # sube desde lo hondo, o baja de donde hay luz
	n._empezar(padre, cuerpos, CADA)
	return n


static func lanzar_en_plaza(padre: Node, cuerpos: Array) -> Node:
	var n: Node = load("res://scripts/actors/player/salir_escalera.gd").new()
	var pozo: Vector2 = _Caracol.centro_px()
	var u: float = DESDE
	while u > 0.0:
		n._punto(pozo + _Caracol.pisada(u))
		if u > _Caracol.DENTRO:
			n._tapado = n._claro
		u -= 0.025
	n._punto(pozo + _Caracol.pisada(0.0))
	n._punto(pozo + Vector2(0.0, 62.0))   # recto por el rellano hasta salir de la tarima
	n._borde = _Caracol.borde_puesto()
	n._borde.z_as_relative = false
	n._borde.z_index = Game.Z_PERSONAJES - 1   # tapa a los de dentro y a nadie mas (ver _poner)
	n.add_child(n._borde)
	n._empezar(padre, cuerpos, CADA_PLAZA)
	return n


# Un punto de la caracol, dado por los pies; _claro va llevando lo andado.
func _punto(pies: Vector2) -> void:
	var p: Vector2 = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	_claro = 0.0 if _entrada.is_empty() else _claro + _entrada[-1].distance_to(p)
	_entrada.append(p)


func _empezar(padre: Node, cuerpos: Array, cada: float) -> void:
	name = "SalirEscalera"
	padre.add_child(self)
	for c in cuerpos:
		_apuntar(c, cada)
	_poner()


func _ready() -> void:
	process_priority = 100   # despues de que cada cuerpo haya decidido su dibujo


func _apuntar(c: Node2D, cada: float) -> void:
	var mu = c.get("_muneco")
	if mu == null or not mu.hay_dibujo():
		return
	_letrero(c, false)
	# el puesto es donde esta el cuerpo; la boca se mide a la altura de sus pies, como el
	var ruta: PackedVector2Array = _entrada.duplicate()
	ruta.append(c.global_position)
	var largo: float = 0.0
	for i in range(1, ruta.size()):
		largo += ruta[i - 1].distance_to(ruta[i])
	_quienes.append({"cuerpo": c, "mu": mu, "base": mu.position, "ruta": ruta, "sale": cada * _quienes.size(), "largo": largo})


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	_poner()
	if _quienes.is_empty():
		queue_free()


func _poner() -> void:
	for k in range(_quienes.size() - 1, -1, -1):
		var q: Dictionary = _quienes[k]
		if not is_instance_valid(q["cuerpo"]) or not is_instance_valid(q["mu"]):
			_quienes.remove_at(k)
			continue
		var mu = q["mu"]
		var t: float = _t - float(q["sale"])
		var anda: float = maxf(t, 0.0) * PASO
		if anda >= float(q["largo"]):
			_soltar(q)
			_quienes.remove_at(k)
			continue
		var r: PackedVector2Array = q["ruta"]
		var i: int = 1
		var queda: float = anda
		while i < r.size() - 1 and queda > r[i - 1].distance_to(r[i]):
			queda -= r[i - 1].distance_to(r[i])
			i += 1
		mu.position = q["base"] + (r[i - 1].move_toward(r[i], queda) - r[-1])
		mu.visible = t > 0.0
		# nace en la sombra y se va aclarando, a saltos; nunca transparente, que se le veria por dentro
		var luz: float = ceilf(clampf(anda / _claro, 0.0, 1.0) * 6.0) / 6.0
		mu.modulate = Color(luz, luz, luz)
		if _borde != null:
			_dentro(mu, anda < _tapado, int((_tapado - anda) / 40.0))
		# con el cuerpo quieto, el andar lo pone esto; si ya se mueve, manda el suyo
		var quieto: bool = (q["cuerpo"].global_position - r[-1]).length() < 1.0
		mu.mandado = false
		if quieto:
			mu.animar("walk_%d" % SpriteLienzo.dir8(r[i] - r[i - 1]))
			mu.mandado = true


# En la caracol: por debajo del pretil y del rellano, el mas hondo detras de todos, y sin sombra en el suelo. La z se la
# vuelve a dar Game._ordenar_munecos en cuanto sale.
func _dentro(mu: Node2D, si: bool, hondo: int) -> void:
	if si:
		mu.z_index = Game.Z_PERSONAJES - 2 - Game.BANDA_MUNECO * (hondo + 1)
	for h in mu.get_children():
		if h is SombraSuelo:
			h.visible = not si


# El nombre de un compañero va con su cuerpo, que ya esta en el puesto: no se ve hasta que llega el.
func _letrero(c: Node, si: bool) -> void:
	if c.get("_nombre") is Label:
		c._nombre.visible = si


func _soltar(q: Dictionary) -> void:
	_letrero(q["cuerpo"], true)
	var mu = q["mu"]
	if _borde != null:
		_dentro(mu, false, 0)
	mu.position = q["base"]
	mu.modulate = Color.WHITE
	mu.visible = true
	mu.mandado = false
	mu.animar("idle_%d" % SpriteLienzo.dir8(_normal))


func _exit_tree() -> void:
	for q in _quienes:
		if is_instance_valid(q["cuerpo"]) and is_instance_valid(q["mu"]):
			_soltar(q)
