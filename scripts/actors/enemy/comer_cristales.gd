# ============================================================
#  comer_cristales.gd
#  LOS ENEMIGOS SE COMEN LOS CRISTALES DEL SUELO y mutan a fuerza de comerlos (05/10, idea suya sacada
#  de DanMachi: "si tu no recoges los cristales magicos o los dejas en la mazmorra, los monstruos se los
#  comen, lo cual los mejora o muta").
#
#  Cada Enemy lleva uno de estos (Enemy.comer). Aqui vive TODO lo de comer: buscar, ir, reclamar el
#  cristal, masticar, la carga acumulada y la tirada de mutar. El Enemy solo le cede el movimiento
#  mientras esta en su estado COMER y se deja convertir (Enemy.mutar) cuando sale la tirada.
#
#  Lo acordado con el:
#    - Cristales al suelo: el cadaver que se pudre (DAÑADO, ver Enemy.cristal_podrido) y lo que sueltas tu.
#    - Lo ven y van a por el AUNQUE TE ESTEN PERSIGUIENDO: un cristal tirado es un CEBO para huir que cuesta
#      dinero. Lo que no rompe es un golpe ya comprometido (el aviso o la embestida).
#    - Comen TODOS, jefes incluidos (los dejas en su sala antes de que reaparezca y se los come), pero el
#      jefe NO sale de su sala a por ellos: si no, el cebo serviria para sacarlo de su sitio.
#    - Mutar se tira EN CADA BOCADO con la carga acumulada (PROB_POR_CARGA, tabla aprobada).
# ============================================================
class_name ComerCristales
extends RefCounted

# Cada cuanto mira si hay cristales a la vista. No cada fotograma: con veinte bichos y sesenta cosas en
# el suelo serian mil comprobaciones por fotograma para algo que no corre ninguna prisa.
const MIRAR_CADA := 0.3
# Lo que HUELE: un cristal a esta distancia lo nota mire hacia donde mire (la vista es su cono). Medido desde el BORDE
# de su cuerpo. Historia: eran 48 px desde el CENTRO para todos (el Rey, de 90, solo comia si el cristal estaba debajo);
# el 08/10 pasaron a 2 cuerpos (proporcional al tamaño) y el 09/10 el jefe lo cambio: "no por tamaño de su cuerpo, que
# sea siempre 300 px desde la esquina de su cuerpo". El borde sale hoy de radio_extra; cuando esten los cuerpos marcados
# a mano (EnemyData), sale de ahi.
const OLFATO_PX := 300.0
# Lo que tarda en zamparselo, ya pegado a el. Es lo que te regala el cebo.
const COMER_DUR := 1.2
# Lo que se espera a que el anfitrion le diga si el cristal sigue ahi (multi). Pasado esto, se rinde.
const ESPERA_RED_MAX := 2.0
# Lo que dura la TRANSFORMACION en el mapa (quieto, temblando y creciendo hasta su tamaño de mutante).
const TRANSFORMACION_DUR := 1.8
# Lo cerca que tiene que estar de su borde para empezar a comer.
const ALCANCE_BOCADO := 6.0
# Lo que se aleja el jefe de su sitio para ir a por uno: su sala y poco mas.
const MARGEN_SALA_JEFE := 1.15
# (17/12, el jefe: "se los solte al lado y no se los queria comer") Lo que tiene AL LADO se lo come este donde este: hasta
# este numero de veces su tamaño, desde su borde.
const JEFE_AL_LADO := 1.5

const _IrAlCristal = preload("res://scripts/actors/enemy/bicho/ir_al_cristal.gd")

# LA TABLA (aprobada el 05/10): probabilidad de mutar en el bocado que deja la carga en N. Entre dos
# casillas se interpola, porque la carga no va de uno en uno (un dañado suma medio, uno de mas categoria
# que la suya suma dos). 5 o mas = muta seguro.
const PROB_POR_CARGA := [0.0, 0.10, 0.25, 0.45, 0.70, 1.0]
# De una mutacion de 1a a la de 2a hace falta comer MAS (06/10): la misma tabla, con el doble de cristales.
const CARGA_2A := 2.0

# El color del brillo de "cargado" y de las esquirlas al morder: el cian de los cristales (IconoItem).
const COLOR_CRISTAL := Color(0.55, 0.95, 1.0)

var e: Node2D                       # el Enemy dueño (no se tipa: Enemy no tiene class_name)
var carga: float = 0.0              # lo que lleva comido, ya ponderado. Se guarda con el piso.
var objetivo: Node2D = null         # el drop_pickup al que va
var t_mirar: float = 0.0
var t_comer: float = -1.0           # >= 0: masticando
var t_red: float = -1.0             # >= 0: esperando que el anfitrion se lo conceda
var t_transformar: float = -1.0     # >= 0: mutando, quieto
var _bocado: Cristal = null         # lo que esta masticando (ya fuera del suelo)
var camino: _IrAlCristal            # por donde cabe para llegar a el


func _init(dueno: Node2D) -> void:
	e = dueno
	camino = _IrAlCristal.new(dueno)


# ¿Esta ocupado en algo de comer y hay que dejarle el movimiento?
func ocupado() -> bool:
	return objetivo != null or t_comer >= 0.0 or t_red >= 0.0 or t_transformar >= 0.0


# Lo llama el Enemy cada fotograma que NO esta comiendo ya ni comprometido con un golpe. true = ha visto
# uno y se va a por el (el Enemy pasa a su estado COMER).
func mirar(delta: float) -> bool:
	t_mirar -= delta
	if t_mirar > 0.0:
		return false
	t_mirar = MIRAR_CADA
	var mejor: Node2D = null
	var mejor_d: float = INF
	for p in PisoVivo.nodos_de(e, &"pickup"):
		if not _es_cristal(p) or p.has_meta("reservado") or camino.vetado(p):
			continue
		var d: float = e.global_position.distance_to(p.global_position)
		if d < mejor_d and _lo_ve(p, d):
			mejor_d = d
			mejor = p
	if mejor == null:
		return false
	objetivo = mejor
	camino.olvidar()
	return true


func _es_cristal(p: Node) -> bool:
	return is_instance_valid(p) and p is Node2D and ("item" in p) and p.item is Cristal


# Hasta donde huele, desde su CENTRO: su medio cuerpo y OLFATO_PX mas (ver arriba).
func olfato() -> float:
	# El borde es el de su CUERPO MARCADO (09/10, EnemyData.cuerpo): lo mas lejos que llega su caja desde el nodo.
	if e.has_method("caja_cuerpo"):
		var r: Rect2 = e.caja_cuerpo()
		return maxf(maxf(absf(r.position.x), absf(r.end.x)), maxf(absf(r.position.y), absf(r.end.y))) + OLFATO_PX
	return Cuerpos.MEDIO_BASE + float(e.radio_extra) + OLFATO_PX


func _lo_ve(p: Node2D, d: float) -> bool:
	# EL JEFE NO SALE DE SU SALA a por uno: solo los que caen en ella o los que tiene al lado. Su radio de merodeo es hasta
	# donde llega su CENTRO (ya lleva descontado el cuerpo): con el cuerpo llega mas alla, hasta la pared.
	if e.es_boss:
		var medio: float = Cuerpos.MEDIO_BASE + float(e.radio_extra)
		if d > medio + medio * 2.0 * JEFE_AL_LADO \
				and p.global_position.distance_to(e._home) > e.wander_radius * MARGEN_SALA_JEFE + medio:
			return false
	if d > olfato():
		var dir: Vector2 = (p.global_position - e.global_position) / d
		if d > e.vision_range or absf(e._facing.angle_to(dir)) > deg_to_rad(e.vision_half_angle_deg):
			return false
	# La vista no atraviesa la roca, y el olfato tampoco (como el oido tras la pared, pero sin rebaja: un
	# cristal no hace ruido).
	return e.deteccion._linea_de_vision_libre(p.global_position)


# El movimiento mientras esta en COMER. Devuelve false cuando ya ha acabado (comido, perdido o mutado):
# el Enemy vuelve entonces a lo suyo.
func paso(delta: float) -> bool:
	if t_transformar >= 0.0:
		e.velocity = Vector2.ZERO
		t_transformar -= delta
		if t_transformar < 0.0:
			return false
		return true
	if t_comer >= 0.0:
		e.velocity = Vector2.ZERO
		t_comer -= delta
		if t_comer < 0.0:
			_tragar()
			return t_transformar >= 0.0
		return true
	if t_red >= 0.0:
		e.velocity = Vector2.ZERO
		t_red -= delta
		if t_red < 0.0:
			_soltar_objetivo()   # el anfitrion no contesto: se rinde
			return false
		return true
	# YENDO. Si alguien lo ha cogido (o se lo ha comido otro) por el camino, se acabo.
	if objetivo == null or not is_instance_valid(objetivo) or not objetivo.is_inside_tree():
		objetivo = null
		return false
	var hacia: Vector2 = objetivo.global_position - e.global_position
	var d: float = hacia.length()
	var alcance: float = 16.0 + e.radio_extra + ALCANCE_BOCADO
	if d <= alcance:
		if d > 0.01:
			e._facing = hacia / d
		e.velocity = Vector2.ZERO
		_reclamar()
		return true
	# Va con ganas (a velocidad de persecucion) y por donde CABE. Si no hay por donde, lo deja estar un rato.
	var dir = camino.direccion(objetivo, alcance, delta)
	if dir == null:
		e.velocity = Vector2.ZERO
		_soltar_objetivo()
		return false
	if dir != Vector2.ZERO:
		e._facing = dir   # mira a donde anda: los alargados giran el cuerpo con la mirada
	e.velocity = dir * e._chase_speed()
	return true


# COGERLO DEL SUELO. Solo: se lo queda ya. En multi el suelo es del anfitrion, y dos bichos (o un bicho y
# un jugador) pueden ir a por el mismo: se pide y gana el primero, como al recogerlo tu.
func _reclamar() -> void:
	if Net.activo and objetivo.has_meta("net_id"):
		objetivo.set_meta("reservado", true)
		t_red = ESPERA_RED_MAX
		Net.suelo.solicitar_comer(int(objetivo.get_meta("net_id")), e)
		return
	# EL CRISTAL DEL SUELO ES EL QUE SE COME (no se borra y se dibuja otro): deja de poder recogerse y se le mete dentro.
	var item: Resource = objetivo.item
	tragar_visual(objetivo, e)
	objetivo = null
	empezar_a_comer(item as Cristal)


# La respuesta del anfitrion (Net.suelo). null = llego tarde, ya no esta.
func concedido(cri: Cristal) -> void:
	if t_red < 0.0:
		return   # ya se habia rendido
	t_red = -1.0
	objetivo = null
	if cri == null:
		e._state = e.State.RETURN
		return
	empezar_a_comer(cri)


func _soltar_objetivo() -> void:
	if objetivo != null and is_instance_valid(objetivo):
		objetivo.remove_meta("reservado")
	objetivo = null
	t_red = -1.0


func empezar_a_comer(cri: Cristal) -> void:
	if cri == null:
		return
	_bocado = cri
	t_comer = COMER_DUR
	e.gesto_comer(COMER_DUR)


# EL CRISTAL DEL SUELO, TRAGADO (05/10: "se tiene que comer literalmente el sprite del cristal que haya en el suelo"). El
# mismo nodo que estaba tirado: sale del grupo de recogibles, se pone POR DETRAS del que come (asi se ve entrar a traves
# del gel) y se desliza dentro al ritmo de su animacion de comer (lo engulle entre el 25 y el 55 % y se le deshace hasta
# el 90 %, ver anim_comer en slime_sdf.py). Lo usan el que simula el piso y los espejos (Net.suelo._tragar_drop).
static func tragar_visual(drop: Node2D, quien: Node2D, dur: float = COMER_DUR) -> void:
	if drop == null or not is_instance_valid(drop):
		return
	drop.remove_from_group("pickup")
	drop.set_meta("tragado", true)
	if quien == null or not is_instance_valid(quien):
		drop.queue_free()
		return
	drop.z_index = quien.z_index - 1
	# Dentro: un poco por encima de los pies, que es donde esta el centro de la cupula.
	var extra = quien.get("radio_extra")
	var radio: float = 16.0 + (float(extra) if extra != null else 0.0)
	var dentro: Vector2 = quien.global_position + Vector2(0.0, -radio * 0.45)
	var t := drop.create_tween()
	t.tween_interval(dur * 0.25)
	t.tween_property(drop, "global_position", dentro, dur * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(drop, "scale", Vector2.ONE * 0.75, dur * 0.30)
	t.tween_property(drop, "scale", Vector2.ONE * 0.1, dur * 0.35)
	t.parallel().tween_property(drop, "modulate:a", 0.0, dur * 0.35)
	t.tween_callback(drop.queue_free)


# LA MARCA 'gesto_comer' (que andar/quieto no pisen la animacion) LLEVA EL NUMERO DE SU GESTO, y cada gesto solo quita
# la suya (13/10). Comer y transformarse la comparten, y el slime muta justo al tragar, que es cuando acaba el gesto de
# comer: si su final caia un fotograma despues, quitaba la marca de la transformacion recien puesta y el slime salia
# ya transformado, sin su animacion ("a veces aparece directo transformado"; prueba_comer_cristales fallaba 1 de 2).
static var _n_marca: int = 0

static func poner_marca_gesto(nodo: Node) -> int:
	_n_marca += 1
	nodo.set_meta("gesto_comer", _n_marca)
	return _n_marca


static func quitar_marca_gesto(nodo: Node, marca: int) -> void:
	if is_instance_valid(nodo) and nodo.has_meta("gesto_comer") and int(nodo.get_meta("gesto_comer")) == marca:
		nodo.remove_meta("gesto_comer")


# EL GESTO DE COMER en el cuerpo: su animacion 'comer' si la tiene (el slime normal y su brotado) o, si no, un picoteo
# provisional. Mientras dura, la marca 'gesto_comer' no deja que andar/quieto la pisen. La comparten Enemy y su espejo.
static func gesto(nodo: Node2D, spr: AnimatedSprite2D, mirada: Vector2, dur: float) -> void:
	if spr == null or not spr.visible:
		return
	var anim := StringName("comer_%d" % SpriteLienzo.dir8(mirada))
	if spr.sprite_frames != null and spr.sprite_frames.has_animation(anim):
		var marca: int = poner_marca_gesto(nodo)
		spr.speed_scale = 1.0
		spr.play(anim)
		var t := nodo.create_tween()
		t.tween_interval(dur)
		t.tween_callback(func() -> void:
			quitar_marca_gesto(nodo, marca))
		return
	var base: Vector2 = spr.position
	var tp := nodo.create_tween()
	for i in range(2):
		tp.tween_property(spr, "position", base + Vector2(0.0, 3.0), dur * 0.15)
		tp.tween_callback(func() -> void:
			Particulas.esquirlas(nodo, COLOR_CRISTAL, -mirada, 5, 0.5))
		tp.tween_property(spr, "position", base, dur * 0.2)


# EL BOCADO: suma a la carga y tira el dado con la carga nueva.
func _tragar() -> void:
	t_comer = -1.0
	if _bocado == null:
		return
	carga += peso_bocado(_bocado, e.data)
	_bocado = null
	e.carga_cambiada()
	# EL ARBOL (06/10): del normal a una de 1a con la tabla; de una de 1a a la de 2a, "comiendo MAS cantidad que los
	# normales": la misma tabla con el DOBLE de cristales (CARGA_2A). Al mutar, la carga vuelve a 0 (lo que lleve dentro
	# ya lo ha gastado en cambiar). El que ya no tiene a donde ir sigue comiendo, pero no cambia.
	var grado: int = e.data.grado_de(e.mutante, e.mutacion) if e.data != null else 0
	var p: float = prob_mutar(carga) if grado == 0 else prob_mutar(carga / CARGA_2A)
	if randf() < p and e.mutar(TRANSFORMACION_DUR):
		t_transformar = TRANSFORMACION_DUR
		carga = 0.0
		e.carga_cambiada()


# Lo que suma un cristal a la carga. Uno de MAS CATEGORIA que lo mas alto que da su especie cuenta doble
# (le sienta mejor); uno DAÑADO, la mitad (los de los cadaveres podridos: mutan, pero despacio).
static func peso_bocado(cri: Cristal, data: EnemyData) -> float:
	var p: float = 1.0
	if data != null and cri.categoria > data.categoria_maxima_natural():
		p *= 2.0
	if cri.calidad == Cristal.Calidad.DANADO:
		p *= 0.5
	return p


static func prob_mutar(c: float) -> float:
	if c <= 0.0:
		return 0.0
	var ultimo: int = PROB_POR_CARGA.size() - 1
	if c >= float(ultimo):
		return 1.0
	var i: int = floori(c)
	return lerpf(PROB_POR_CARGA[i], PROB_POR_CARGA[i + 1], c - float(i))


# Lo que pierde si le cortas lo que estaba haciendo (le pillan en mitad de comer y empieza la pelea).
# El bocado que masticaba se lo traga igual: ya no esta en el suelo y no tiene a donde volver.
func cortar() -> void:
	if t_comer >= 0.0:
		_tragar()
	_soltar_objetivo()
	t_comer = -1.0
