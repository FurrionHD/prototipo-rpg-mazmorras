extends Node
# (18/12, el jefe: "cuando seleccionas un personaje desde aqui [los retratos del altar] ya deverian colocarse en su
# posicion para que no tarde en hacerlo") EN EL ALTAR, EL ELEGIDO SE PONE YA EN EL CIRCULO DE RUNAS: al abrir el menu y
# al tocar otro retrato, ese anda al centro del circulo (runas_altar.gd) y los demas del grupo se apartan a los lados,
# mirandole. Asi, al actualizar su estado o al subir de nivel, ya esta dentro y la animacion empieza sin esperar.
#
# Se mueve su posicion DE VERDAD (no solo el dibujo), asi que viaja por la red como siempre y los demas le ven andar.
# Al acabar, los compañeros se quedan QUIETOS en su sitio (party_trail.formacion) hasta que el lider eche a andar.
# Corre aunque el menu pare el mundo (PROCESS_MODE_ALWAYS). Si el elegido esta en el banquillo no se mueve nadie.

const _Runas = preload("res://scripts/town/runas_altar.gd")

# Los sitios de los que miran, respecto al centro del circulo (los usa tambien subida_mundo.gd: asi, si ya estan
# colocados, no tienen que volver a andar).
const LADOS: Array = [Vector2(-50, -8), Vector2(50, -8), Vector2(-74, 18), Vector2(74, 18)]
const DURA := 0.5

var _anda: Array = []   # [cuerpo, muñeco, desde, hasta, mira]
var _t: float = 0.0
var _sequito: Node = null
var _puestos_comp: Array = []


static func colocar(arbol: SceneTree, pj: PersonajeData) -> void:
	var lider: Node2D = arbol.get_first_node_in_group("player") as Node2D
	if lider == null or pj == null or _Runas.de(arbol) == null:
		return
	var comps: Array = Game.grupo.companeros()
	var sequito: Node = lider.get("_sequito") as Node
	var cuerpos: Array = sequito.get("_cuerpos") if sequito != null else []
	# quien va al centro: el lider o uno de sus cuerpos; los demas, a los lados (en su orden)
	var dentro: Node2D = null
	if pj == Game.grupo.lider():
		dentro = lider
	else:
		var k: int = comps.find(pj)
		if k < 0 or k >= cuerpos.size():
			return   # en el banquillo: no esta en el mundo
		dentro = cuerpos[k]
	var raiz: Node = arbol.root
	var viejo: Node = raiz.get_node_or_null("AltarColocar")
	if viejo != null:
		viejo.name = "AltarColocarViejo"
		viejo.queue_free()
	var n := new()
	n.name = "AltarColocar"
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n._sequito = sequito
	raiz.add_child(n)
	var centro: Vector2 = _Runas.centro()
	var sube: Vector2 = Vector2(0, PoseJugador.PIES_BAJO_NODO)
	n._mandar(dentro, centro - sube, Vector2.DOWN)
	var j: int = 0
	for c in [lider] + cuerpos:
		if c == dentro:
			continue
		var hasta: Vector2 = centro + LADOS[mini(j, LADOS.size() - 1)] - sube
		n._mandar(c, hasta, (centro - (hasta + sube)).normalized())
		j += 1
	for c in cuerpos:
		for q in n._anda:
			if q[0] == c:
				n._puestos_comp.append(q[3])
	if n._anda.is_empty():
		n.queue_free()


func _mandar(cuerpo: Node2D, hasta: Vector2, mira: Vector2) -> void:
	var mu: Node2D = cuerpo.get("_muneco") as Node2D
	_anda.append([cuerpo, mu, cuerpo.global_position, hasta, mira])


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	var u: float = clampf(_t / DURA, 0.0, 1.0)
	for q in _anda:
		var cuerpo: Node2D = q[0]
		if not is_instance_valid(cuerpo):
			continue
		var desde: Vector2 = q[2]
		var hasta: Vector2 = q[3]
		if desde.distance_to(hasta) < 2.0:
			cuerpo.global_position = hasta
			continue
		cuerpo.global_position = desde.lerp(hasta, u)
		if u < 1.0:
			_pose(q[1], "walk_%d" % SpriteLienzo.dir8(hasta - desde), true)
	if u >= 1.0:
		_acabar()


func _acabar() -> void:
	# quietos en su sitio hasta que el lider ande (y entonces vuelven a la fila andando, como al llegar por la escalera)
	if _sequito != null and is_instance_valid(_sequito) and _sequito.has_method("formacion") and not _puestos_comp.is_empty():
		_sequito.call("formacion", _puestos_comp, Vector2.DOWN)
	for q in _anda:
		if not is_instance_valid(q[0]):
			continue
		(q[0] as Node2D).global_position = q[3]
		q[0].set("_facing", q[4])
		_pose(q[1], "idle_%d" % SpriteLienzo.dir8(q[4]), false)
	queue_free()


static func _pose(mu: Node2D, nombre: String, mandado: bool) -> void:
	if mu == null or not is_instance_valid(mu):
		return
	mu.set("mandado", false)
	if mu.has_method("animar"):
		mu.call("animar", nombre)
	mu.set("mandado", mandado)
