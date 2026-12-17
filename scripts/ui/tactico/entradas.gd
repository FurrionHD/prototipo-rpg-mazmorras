# ============================================================
# ENTRAR A LA ARENA: los de fuera andando, las altas y lo que habia en el suelo
# (tema de combat_tactico.gd: combat.turno_mapa.entradas; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# EL QUE SE HA QUEDADO FUERA DE LA ZONA entra ANDANDO hasta su borde (playtest 08/10: "hay veces que personajes se
# quedan fuera del combate y luego al moverse se teletransportan hacia dentro"). Antes nadie le movia al empezar y
# el primer paso le recortaba de golpe al borde. Lo decide quien lleva la pelea (pedir_desliz ya lo manda al espejo).
const ENTRADA_VEL := 160.0   # px/s, un trote

func _entrar_andando(c: Combatant, cuerpo: Node2D) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _pantalla._espejo:
		return
	var p: Vector2 = cuerpo.global_position + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	if arena.dentro_px(p, Mod.DENTRO_DEL_BORDE):
		return
	# UNO AL LADO DEL OTRO (11/10, lo dibujo el usuario): el grupo llega en fila, y cada uno entraba al punto del borde
	# mas cercano a el -- el mismo para todos --, asi que quedaban uno encima del otro. Por el reparto de las entradas
	# (ArenaCombate.punto_de_entrada, el de los enemigos): el primero por donde llega y los demas corridos A LO LARGO
	# de la linea.
	var q: Vector2 = arena.punto_de_entrada(p) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	var d: float = q.distance_to(cuerpo.global_position)
	if d < 1.0:
		return
	print("[tactico] %s empieza fuera de la zona: entra andando %.0f px" % [c.nombre, d])
	# Y A LOS ESPEJOS YA (11/10): el desliz viaja en el paquete de golpes, que sale al acabar la PROXIMA accion. Hasta
	# entonces, en la pantalla de su dueño seguia fuera, en fila, y luego saltaba dentro de golpe. Se manda ahora si no
	# habia nada a medias en el paquete (no se parte el de una accion).
	var nada_a_medias: bool = _pantalla.espejo.impactos_red._impactos_red.is_empty()
	_tm.deslices.pedir_desliz(c, q, Mod.Desliz.YA, 0, clampf(d / ENTRADA_VEL, 0.2, 1.5))
	if nada_a_medias:
		_pantalla.espejo.impactos_red._soltar_impactos_red()


# EL ENEMIGO que empieza fuera (o con medio cuerpo fuera) tambien entra (17/12, ver limite_arena.gd).
func _entra_el_enemigo(c: Combatant, cuerpo: Node2D) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _pantalla._espejo:
		return
	var q: Vector2 = Mod._TLimiteArena.sitio_dentro(arena, cuerpo, Mod.DENTRO_DEL_BORDE)
	if q == Vector2.INF or not _tm._sobre_suelo(q, cuerpo):
		return
	q = _sitio_sin_pisar(cuerpo, q)
	var d: float = q.distance_to(cuerpo.global_position)
	if d < 1.0:
		return
	print("[tactico] %s empieza fuera de la zona: entra andando %.0f px" % [c.nombre, d])
	var nada_a_medias: bool = _pantalla.espejo.impactos_red._impactos_red.is_empty()
	_tm.deslices.pedir_desliz(c, q, Mod.Desliz.YA, 0, clampf(d / ENTRADA_VEL, 0.2, 1.5))
	if nada_a_medias:
		_pantalla.espejo.impactos_red._soltar_impactos_red()


func _preparar_altas() -> void:
	for c in _pantalla._aliados + _pantalla._enemies:
		if not _tm._preparados.has(c):
			_tm._preparar(c)


# ------------------------------------------------------------
#  LO QUE ESTA DENTRO DE LA ARENA, PELEA
# ------------------------------------------------------------
# Un enemigo DENTRO del rectangulo que no esta en ninguna pelea entra en esta como refuerzo (lo vio el
# usuario el 23/09: uno se quedaba congelado dentro, sin barra, porque el grupo del arranque lo elige
# el que dispara la pelea -- el y sus vecinos cercanos -- y la arena, que se calcula despues, es mas
# grande). Cubre tambien al que aparece dentro y al que entra andando: es la regla del borde "un
# enemigo de fuera se mete en la pelea", que estaba escrita en la arena y nunca se enchufo.
#
# Lo mira SOLO quien lleva la pelea, cada RECOGER_CADA segundos, y entra por los caminos de siempre:
#   - un cuerpo DE VERDAD (solitario, o soy el dueño del piso): Game.en_pelea.unir_enemigo_al_combate, igual
#     que cuando un enemigo te alcanza andando (enemy._start_combat);
#   - un ESPEJO (el dueño es otro): se le pide a su dueño con Net.peleas.solicitar_pelea, la misma
#     peticion que al atacarle; como ya estoy peleando, al llegar se une a esta (_llega_pelea). No se
#     repite la peticion mientras se espera la respuesta (PEDIDO_OTRA_VEZ).
const RECOGER_CADA := 0.5
const PEDIDO_OTRA_VEZ := 3000   # ms
var _t_recoger: float = RECOGER_CADA   # la primera barrida, nada mas empezar (12/10: los de dentro, cuanto antes)
var _pedidos: Dictionary = {}   # net_id -> ms en que se pidio

func _recoger_de_la_arena(delta: float) -> void:
	if _pantalla._espejo:
		return
	_t_recoger += delta
	if _t_recoger < RECOGER_CADA:
		return
	_t_recoger = 0.0
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _pantalla._state == _pantalla.State.FINISHED:
		return
	# EL QUE LLEGA AL BORDE DESDE FUERA ENTRA, Y SE COLOCA DENTRO SOLO (05/10, lo dijo el jefe: "si que entran, pero solo
	# desde los bordes, y se meten dentro del recuadro automaticamente"). La arena ya sabia verlo y calcular por donde
	# entra (ArenaCombate.vigilar / enemigo_entra / punto_de_entrada), pero nadie la llamaba ni la escuchaba.
	if not arena.enemigo_entra.is_connected(_entra_por_el_borde):
		arena.enemigo_entra.connect(_entra_por_el_borde)
	var de_fuera: Array = []
	for n in PisoVivo.nodos_de(_pantalla, &"enemy"):
		if is_instance_valid(n) and n is Node2D and not Game.en_pelea.esta_en_combate(n) \
				and not (n.has_method("esta_muerto") and n.esta_muerto()) \
				and not arena.contiene((n as Node2D).global_position):
			de_fuera.append(n)
	arena.vigilar(de_fuera)
	var ahora: int = _pantalla.reloj_ms
	for n in PisoVivo.nodos_de(_pantalla, &"enemy"):
		if not is_instance_valid(n) or not (n is Node2D) or not arena.contiene((n as Node2D).global_position):
			continue
		if Game.en_pelea.esta_en_combate(n) or (n.has_method("esta_muerto") and n.esta_muerto()):
			continue
		if n.has_meta("es_espejo"):
			if not Net.activo or not n.has_meta("net_id") or Net.peleas.pelea_de_enemigo(n) != 0:
				continue
			var id: int = int(n.get_meta("net_id"))
			if ahora - int(_pedidos.get(id, -PEDIDO_OTRA_VEZ)) < PEDIDO_OTRA_VEZ:
				continue
			_pedidos[id] = ahora
			print("[arena] %s esta dentro de la arena: lo pido a su dueño" % n.name)
			Net.peleas.solicitar_pelea(id)
			continue
		if bool(n.get("_combat_triggered")):
			continue
		# Como en enemy._start_combat: quieto y sin su aviso de embestida, y si la pelea no le admite (se
		# esta cerrando), suelto para que no se quede de estatua.
		n.set("_combat_triggered", true)
		n.set("velocity", Vector2.ZERO)
		if n.has_method("_cancelar_aviso"):
			n.call("_cancelar_aviso")
		# (11/10) Los de un brote que caen dentro, pegados entre ellos: se separan un poco antes de entrar.
		(n as Node2D).global_position = _sitio_sin_pisar(n, (n as Node2D).global_position)
		if Game.en_pelea.unir_enemigo_al_combate(n, -1, _pantalla.pelea):
			print("[arena] %s estaba dentro de la arena: entra a la pelea" % n.name)
		else:
			n.set("_combat_triggered", false)


# Uno de fuera ha tocado el borde (ver _recoger_de_la_arena): se le pone DENTRO, en su punto de entrada, y entra en la
# pelea. Un espejo se le pide a su dueño, como al recoger (al llegar, la pelea lo coloca con lo que mande su dueño).
func _entra_por_el_borde(cuerpo: Node2D, punto: Vector2) -> void:
	if _pantalla._espejo or not is_instance_valid(cuerpo) or Game.en_pelea.esta_en_combate(cuerpo):
		return
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	if cuerpo.has_meta("es_espejo"):
		if Net.activo and cuerpo.has_meta("net_id") and Net.peleas.pelea_de_enemigo(cuerpo) == 0:
			Net.peleas.solicitar_pelea(int(cuerpo.get_meta("net_id")))
		return
	if bool(cuerpo.get("_combat_triggered")):
		return
	var antes: Vector2 = cuerpo.global_position
	cuerpo.global_position = _sitio_sin_pisar(cuerpo, punto)
	cuerpo.set("_combat_triggered", true)
	cuerpo.set("velocity", Vector2.ZERO)
	if cuerpo.has_method("_cancelar_aviso"):
		cuerpo.call("_cancelar_aviso")
	if Game.en_pelea.unir_enemigo_al_combate(cuerpo, -1, _pantalla.pelea):
		print("[arena] %s llega al borde: entra a la pelea por %s" % [cuerpo.name, punto.round()])
	else:
		cuerpo.global_position = antes
		cuerpo.set("_combat_triggered", false)


# EL QUE ENTRA A MEDIA PELEA NO CAE ENCIMA DE OTRO ENEMIGO (11/10): de 'punto', el primer sitio a su alrededor (en
# anillos de media celda) dentro de la arena, sobre suelo y a HUECO_ENEMIGOS de los enemigos de la pelea. Si no hay, 'punto'.
func _sitio_sin_pisar(cuerpo: Node2D, punto: Vector2) -> Vector2:
	for anillo in [0.0, 16.0, 32.0, 48.0, 64.0]:
		var n: int = 1 if anillo == 0.0 else 12
		for k in n:
			var q: Vector2 = punto + Vector2.RIGHT.rotated(TAU * float(k) / float(n)) * anillo
			if _tm._en_arena(q) and _tm._sobre_suelo(q, cuerpo) and _tm.ia_mapa._lejos_de_los_suyos(cuerpo, q, Mod.HUECO_ENEMIGOS):
				return q
	return punto
