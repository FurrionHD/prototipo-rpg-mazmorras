# ============================================================
#  combat_tactico.gd  (tema de la pantalla de combate: combat.turno_mapa)
#  EL TURNO CUANDO SE PELEA EN EL MAPA: quien anda, cuanto, y hasta donde.
#
#  Lo que añade al combate de siempre es SOLO el movimiento. El turno sigue siendo el mismo -- lo
#  reparte el ATB, lo resuelven _accion_atacar / habilidades / magia -- y esto se mete en dos huecos:
#
#    TU TURNO        mientras la barra de acciones esta a la vista, el personaje que tiene el turno
#                    anda libre dentro de su circulo. Elegir accion cierra el turno (el tacto de
#                    Trails): moverte + 1 accion, y el ATB no corre mientras piensas, porque
#                    WAITING_PLAYER ya lo congela.
#    SU TURNO        antes de decidir que hace, el enemigo se ACERCA a su presa con la misma regla de
#                    radio que tu. Con TOPE DURO DE TIEMPO: no hay NavigationAgent en el proyecto y la
#                    IA es de rayos, asi que un bicho atascado contra una pared colgaria la pelea -- y
#                    en multi, a todos. Llegue o no, al acabar el tope actua desde donde este.
#
#  EL BORDE CAMBIA "PASAR" POR "HUIR". El sexto boton de la barra (abajo a la derecha) cede el turno;
#  pegado al muro de la arena se convierte en Huir, que va por _accion_huir de siempre, con su tirada
#  de Agilidad y su excelia. Antes el muro sacaba una pregunta arriba del tablero: lejos de los botones
#  y poco intuitiva (lo pidio cambiar el usuario el 24/09).
#
#  LA REGLA DE SIEMPRE: aqui no se resuelve daño. Si alguna vez hace falta un if de "tactico" dentro
#  de una funcion que pega, la costura esta mal puesta.
#
#  EN MULTI, DESDE EL PRINCIPIO. Quien mueve cada cuerpo:
#    TUS PERSONAJES   los mueve TU maquina, siempre -- tambien si la pelea la lleva otro y tu la ves
#                     en espejo. Es la que tiene sus cuerpos de verdad, y su posicion ya viaja por el
#                     canal del jugador (Net.jugadores.enviar_estado, con el sequito). El radio te lo
#                     manda quien lleva la pelea con la peticion de turno, y tu posicion le vuelve
#                     sellada con tu accion (pos_para_red / anotar_pos_remota).
#    LOS BICHOS       los mueve la sala, que lleva la pelea Y el piso: son los de verdad, y los demas
#                     los ven por el tick de enemigos de siempre (Net.enemigos).
#    EL CIRCULO       de quien tiene el turno viaja con la barra de turnos (estado_red), para que todos
#                     vean quien anda y hasta donde.
#  Y CADA MAQUINA ENCUENTRA LOS CUERPOS EN SU MUNDO por una direccion que viaja en el roster: un
#  aliado es "el personaje k del jugador tal" y un bicho es su id de red (direccion_red / cuerpo_de).
#
#  EL ALCANCE Y LA HUELLA (fase 5): para pegar hay que llegar (llega / alcanzables), y las habilidades
#  ya hechas para el mapa se APUNTAN con el raton (apuntar / reparto_habilidad): pegan a todo lo que la
#  huella roce, sin tope. Mientras se recita NO se anda (decision del usuario: no hay reposicion entre
#  frases). Las huellas las ven TODOS (estado_huellas / aplicar_huellas). PENDIENTE: la magia con su rango.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const CombatReacciones = preload("res://scripts/ui/combat_reacciones.gd")
const CombatBasico = preload("res://scripts/ui/combat_basico.gd")
var _pantalla: Pantalla = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# A que paso anda tu personaje en su turno, en px de mundo por segundo. Es el andar del mapa: el
# turno no se juega a la carrera, y a este ritmo se ve bien hasta donde llegas.
const VEL_PASEO := 110.0
# A que paso se acerca el enemigo. Algo mas vivo que tu, porque este lo miras sin tocar nada.
const VEL_ACERCARSE := 150.0
# EL TOPE del acercamiento, en segundos DE PELEA (a x2 dura la mitad). Llegue o no, actua.
const TOPE_ACERCARSE := 1.6
# Se da por atascado al que no avanza ni esto en ATASCO_T segundos: no tiene sentido agotar el tope
# empujando una pared.
const ATASCO_PX := 0.5
const ATASCO_T := 0.25
# EL ALCANCE, en px de HUECO entre cuerpos (Cuerpos.hueco, la cuenta del golpe por el mapa). Lo de
# cada uno viene en Combatant.alcance (su arma, o su ficha de enemigo); esto es el suelo para quien
# no lo diga.
const ALCANCE_MINIMO := 6.0
# El enemigo se arrima hasta esta fraccion de su alcance, no hasta el limite justo: parado en el
# borde exacto, el redondeo de la red podia dejarle a medio pixel de no llegar.
const ARRIMARSE := 0.75
# Lo que se le perdona a la posicion de OTRO humano al mirar si llega: su cuerpo llega interpolado y
# su posicion sellada puede no cuadrar al pixel con la de su pantalla. Nunca se rechaza por eso.
const HOLGURA_ALCANCE := 6.0
# Un cuerpo no se monta encima de uno del OTRO bando: no puede meterse a menos de esto. Solo frena al
# que se ACERCA, asi que dos que empiezan solapados se pueden separar.
const SEPARACION := 22.0
# LO MINIMO QUE ALCANZA UN SALPICON (10/11, su regla: "las areas lo suyo es que todas minimo peguen a 45 px", porque los
# enemigos guardan su hueco entre ellos): de lo que cae en un punto (Descarga, Rayo) y de los rayos de la Tormenta, desde
# el cuerpo del que recibe. Las bolas de la Andanada revientan a lo mismo (MagiaAire.R_REVIENTA).
const SALPICON_MIN := 45.0
# LOS ENEMIGOS SE REPARTEN (11/10, lo pidio el usuario: "si entran muchos, de un brote, todos van a por ti y se quedan
# siempre demasiado juntos; una habilidad en area termina el combate"). Cuatro reglas:
#   NO SE PISAN     entre ellos guardan HUECO_ENEMIGOS de caja a caja (solo se prohibe ACERCARSE, como entre los tuyos).
#   RODEAN          en vez de ir en recto a tu centro, cada uno busca un HUECO LIBRE alrededor de su presa: el primero
#                   llega de frente y los siguientes por los lados o la espalda (_hueco_alrededor).
#   ESPERAN ATRAS   con MAX_PEGADOS ya pegados a la presa, el siguiente no se arrima: se queda a RADIO_ESPERA, repartido,
#                   fuera de un area tipica (50-70 px), y entra cuando caiga uno.
#   SE REPARTEN     entre tus personajes: la presa que ya tiene MAX_PEGADOS pesa menos (ver _presa_de).
# (El hueco es de caja a caja y por ejes, Cuerpos.hueco_entre: dos slimes, de caja 32, quedan a 44 px de centro a centro.)
const HUECO_ENEMIGOS := 12.0
const MAX_PEGADOS := 3
const RADIO_ESPERA := 128.0
const HUECO_ESPERA := 30.0
# Cuantos huecos se prueban alrededor de la presa.
const HUECOS_ANGULOS := 24

# Cuanto se deja el paso por dentro del borde de la arena. Por DEBAJO del margen con el que el borde
# avisa (ArenaCombate.MARGEN): si no, nunca llegarias a tocarlo y no se te podria preguntar si huyes.
const DENTRO_DEL_BORDE := 4.0
# La huella de pies de quien no declara ninguna forma de colision.
const HUELLA_POR_DEFECTO := Vector2(16.0, 12.0)

# MOVIENDO  anda uno de los mios, en esta maquina.
# ACERCANDO se acerca un bicho (solo en la maquina que lleva la pelea).
# AJENO     tiene el turno uno que se mueve en OTRA maquina: aqui solo se pinta su circulo; su cuerpo
#           lo trae la red.
enum Fase { NADA, MOVIENDO, ACERCANDO, AJENO, ENFOCANDO }
var _fase: int = Fase.NADA

# EN EL ESPEJO: el roster que mando quien lleva la pelea. De ahi sale la direccion de cada cuerpo.
var roster_red: Dictionary = {}

# EL QUE TIENE EL TURNO y su cuerpo del mapa.
var _quien: Combatant = null
var _cuerpo: Node2D = null
var _inicio: Vector2 = Vector2.ZERO   # donde estaba al empezar el turno: el centro del circulo
var _radio: float = 0.0
var _andando: bool = false

# A QUIEN SIGUE LA CAMARA: el cuerpo del ultimo que ha tenido el turno (tuyo, de un compañero o de un
# enemigo). Se queda en el mientras se resuelve la accion. Ver Game.arena_mapa.camara_tactica_sigue.
var _foco: Node2D = null

# EL ACERCAMIENTO del enemigo.
var _presa: Combatant = null
var _destino = null   # (06/10) a donde va a apartarse de un area tuya (null = se acerca a su presa como siempre)
var _t_acercar: float = 0.0
var _t_atasco: float = 0.0

# LAS POSICIONES, por combatiente. La verdad es el cuerpo del mapa; esto es lo que se apunta cada vez
# que alguien se mueve, para que la geometria (fase 5) y la red (fase 7) lo lean de un sitio sin
# tener que ir buscando nodos. Mismo patron que _defendiendo o _casteos: en el tema, no en Combatant.
var _pos: Dictionary = {}

# Lo que se le cambio a cada nodo visual para que se animara con el arbol en pausa, para devolverlo.
var _modos_guardados: Array = []



# ------------------------------------------------------------
#  MONTAR / DESMONTAR
# ------------------------------------------------------------

# Se llama al acabar de montar la pantalla. Deja los cuerpos listos para andar.
func montar() -> void:
	# EL BOTON DE HUIR ES "PASAR" y se vuelve "Huir" pegado al borde (ver en_el_borde y
	# combat._huir_es_pasar). Lo decide _refresh_actions, que ya se repinta al andar.
	# LOS DIBUJOS SE ANIMAN AUNQUE EL ARBOL ESTE EN PAUSA. En solitario, abrir la pelea pausa el
	# piso entero, y con el los sprites: un bicho que se acerca se deslizaria como una estatua. Se le
	# da PROCESS_MODE_ALWAYS solo a lo que PINTA (el sprite, el muñeco), no al cuerpo: el cuerpo
	# llevaria dentro su IA y su lectura del teclado, y eso tiene que seguir parado.
	for c in _pantalla._aliados + _pantalla._enemies:
		_preparar(c)
	# LAS BARRAS DE ARRIBA pasan a leer la pelea (vida, energia de combate y mana en vivo).
	var pl: Node = _jugador_local()
	if pl != null:
		pl.usar_barras_de_pelea(combatiente_de_mi_pj, chips_de_mi_pj)


func _jugador_local() -> Node:
	var pl: Node = _pantalla.get_tree().get_first_node_in_group("player") if _pantalla.is_inside_tree() else null
	return pl if pl != null and pl.has_method("usar_barras_de_pelea") else null


# Lo llama combat._update_hp tras cada cambio de verdad: en solitario el arbol esta en pausa y el
# jugador no repinta solo.
func refrescar_barras_grupo() -> void:
	var pl: Node = _jugador_local()
	if pl != null:
		pl.refrescar_barras()
	pintar_imbuiciones()
	pintar_escudos_agua()


# LA IMBUICION DE CADA UNO DE LOS TUYOS, EN SU CUERPO (aura del Manto, efecto del Filo en el arma). En
# pelea sale del COMBATIENTE: el Filo emponzoñado se pone a media pelea y las cargas se gastan golpe a
# golpe, y la ficha no se entera hasta el cierre. Vale en el espejo (el maniqui trae sus campos).
# 'soltar' devuelve cada muñeco a lo que diga su ficha (al acabar la pelea).
func pintar_imbuiciones(soltar: bool = false) -> void:
	for c in _pantalla._aliados:
		var cu: Node2D = cuerpo_de(c)
		if cu == null:
			continue
		var m = cu.get("_muneco")
		if m is MunecoJugador:
			(m as MunecoJugador).poner_imbue_pelea(-1 if soltar else ImbueVisual.de_combatiente(c))


# EL ESCUDO DE AGUA del set Marea, en el cuerpo de cada uno de los tuyos que lo lleve (09/10, EscudoAgua): la burbuja se
# pone cuando hay escudo y se va sola al romperse (revienta). Mira al combatiente, asi que en el espejo sale de lo que
# llega en la instantanea. 'soltar' = se acaba la pelea: fuera todas (son hijas de los cuerpos del mapa).
func pintar_escudos_agua(soltar: bool = false) -> void:
	for c in _pantalla._aliados:
		var cu: Node2D = cuerpo_de(c)
		if cu == null:
			continue
		if soltar:
			EscudoAgua.quitar(cu)
		elif c.runa_escudo_max > 0.0 and c.agua_vista() > 0.0 and c.is_alive():
			# EL DIBUJO ENTERO del muñeco (no su caja de choque, que es solo la parte de abajo: la primera lamina salio
			# con la burbuja en los pies). Ya esta donde esta el nodo, que es lo que sigue la burbuja.
			var m = cu.get("_muneco")
			var r: Rect2 = rect_dibujo_entero(m) if m is Node2D else Rect2()
			if not r.has_area():
				r = bulto_visual(c)
				r.position -= pos_de(c) - cu.global_position
			# Sus z, los de las capas del muñeco (absolutos): justo debajo de la mas baja y encima de la mas alta.
			if m is Node2D:
				var zmin: int = 4096
				var zmax: int = -4096
				for capa in (m as Node2D).get_children():
					if capa is CanvasItem and (capa as CanvasItem).visible:
						zmin = mini(zmin, (capa as CanvasItem).z_index)
						zmax = maxi(zmax, (capa as CanvasItem).z_index)
				if zmin <= zmax:
					# Las capas van RELATIVAS al muñeco, que va en z absoluto (Game.Z_PERSONAJES): lo real es la suma.
					# Detras = por debajo de todos los muñecos; delante = por encima de cualquier capa de muñeco (el arma
					# de un compañero se empuja a ~2570 + 1024 y asomaba por encima de la burbuja; lo vio el, 09/10).
					var base_z: int = (m as CanvasItem).z_index
					# (09/10) Detras = por debajo de TODAS las bandas de los muñecos (Game.BANDA_MUNECO): la banda de
					# quien la lleva cambia al moverse, asi que no se ata a la de ahora.
					EscudoAgua.poner(cu, c, r, Game.Z_PERSONAJES - 1,
						mini(maxi(base_z + zmax + 1, EscudoAgua.Z_DELANTE), RenderingServer.CANVAS_ITEM_Z_MAX), true)
					continue
			EscudoAgua.poner(cu, c, r)


# El combatiente de uno de MIS personajes, para sus barras de arriba. En quien lleva la pelea sale de
# Game; en el ESPEJO, del roster: la fila que es mia y lleva su mismo cuerpo (Game.arena_mapa.indice_de_cuerpo).
func combatiente_de_mi_pj(pj: PersonajeData) -> Combatant:
	if not _pantalla._espejo:
		return Game.estados_mapa.combatant_de_pj(pj)
	var k: int = Game.arena_mapa.indice_de_cuerpo(pj)
	var filas: Array = roster_red.get("aliados", [])
	for i in mini(filas.size(), _pantalla._aliados.size()):
		var d: Dictionary = filas[i]
		if int(d.get("peer", -1)) == _mi_id() and int(d.get("cuerpo", -2)) == k:
			return _pantalla._aliados[i]
	return null


# LOS ESTADOS de uno de MIS personajes, para debajo de su barra de arriba (08/10, playtest: "durante el combate no se
# ven los efectos; no se si me han quemado, envenenado o sangrado"). Los mismos chips que monta la pantalla de combate
# (combat_efectos._chips_de), que en el espejo llegan ya resueltos por la red.
func chips_de_mi_pj(pj: PersonajeData) -> Array:
	var c: Combatant = combatiente_de_mi_pj(pj)
	return _pantalla.efectos._chips_de(c) if c != null else []


# Deja listo el cuerpo de UN combatiente (su sitio y sus dibujos animandose en pausa). Vale tambien
# para los que entran A MEDIA PELEA (refuerzos, aliados que se unen): los busca _preparar_altas en
# cada tick, porque montar() solo ve a los que estaban al empezar. false = aun no tiene cuerpo aqui.
var _preparados: Dictionary = {}

func _preparar(c: Combatant) -> bool:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return false
	_pos[c] = cuerpo.global_position
	for hijo in cuerpo.get_children():
		if hijo is AnimatedSprite2D or hijo is MunecoJugador:
			if (hijo as Node).process_mode != Node.PROCESS_MODE_ALWAYS:
				_modos_guardados.append([hijo, (hijo as Node).process_mode])
				(hijo as Node).process_mode = Node.PROCESS_MODE_ALWAYS
	# QUIETOS, EN GUARDIA (playtest 08/10: "si te meten en combate mientras corres, se quedan con la animacion de
	# correr hasta que les toca y se mueven"): el cuerpo se para con la pantalla y nadie le cambiaba la pose.
	if _pantalla._aliados.has(c):
		_animar(cuerpo, _mirada_de(cuerpo), false)
		_entrar_andando(c, cuerpo)
	_preparados[c] = true
	return true


# EL QUE SE HA QUEDADO FUERA DE LA ZONA entra ANDANDO hasta su borde (playtest 08/10: "hay veces que personajes se
# quedan fuera del combate y luego al moverse se teletransportan hacia dentro"). Antes nadie le movia al empezar y
# el primer paso le recortaba de golpe al borde. Lo decide quien lleva la pelea (pedir_desliz ya lo manda al espejo).
const ENTRADA_VEL := 160.0   # px/s, un trote

func _entrar_andando(c: Combatant, cuerpo: Node2D) -> void:
	var arena: ArenaCombate = _arena()
	if arena == null or _pantalla._espejo:
		return
	var p: Vector2 = cuerpo.global_position + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	if arena.dentro_px(p, DENTRO_DEL_BORDE):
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
	var nada_a_medias: bool = _pantalla.espejo._impactos_red.is_empty()
	pedir_desliz(c, q, Desliz.YA, 0, clampf(d / ENTRADA_VEL, 0.2, 1.5))
	if nada_a_medias:
		_pantalla.espejo._soltar_impactos_red()


func _preparar_altas() -> void:
	for c in _pantalla._aliados + _pantalla._enemies:
		if not _preparados.has(c):
			_preparar(c)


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
	var arena: ArenaCombate = _arena()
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
	var ahora: int = Time.get_ticks_msec()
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
			if _en_arena(q) and _sobre_suelo(q, cuerpo) and _lejos_de_los_suyos(cuerpo, q, HUECO_ENEMIGOS):
				return q
	return punto


func desmontar() -> void:
	for par in _modos_guardados:
		if is_instance_valid(par[0]):
			(par[0] as Node).process_mode = par[1]
	_modos_guardados.clear()
	_tirones.clear()
	# Fuera de la pelea las piernas vuelven a su ritmo (a x2 se las habia puesto _animar).
	for a in _pantalla._aliados:
		var cu: Node2D = cuerpo_de(a)
		if is_instance_valid(cu) and cu.get("_muneco") is MunecoJugador:
			(cu.get("_muneco") as MunecoJugador).velocidad = 1.0
	_quitar_circulo()
	_apagar_circulos()
	olvidar_charcos()
	olvidar_enroscados()
	olvidar_pegadas()
	_quitar_raices()
	_quitar_olor()
	_quitar_marcas()
	_quitar_luna()
	_quitar_carne()
	DistanciaAire.quitar_clavadas(Game.get_tree())   # lo clavado se va con la pelea (lo que aguanta cae al suelo)
	_sigilo_visible(true)
	_sombras_visibles(true)
	_furias_visibles(true)
	if _trent != null:
		_trent.quitar()
	if _hongos != null:
		_hongos.quitar()
	_prestados.clear()
	if _arana != null:
		_arana.quitar()
	if _pixel != null:
		_pixel.quitar()
	pintar_imbuiciones(true)
	pintar_escudos_agua(true)
	for cu in _gestos_mapa.keys():   # un gesto a medias no puede dejar la marca puesta: no se volveria a animar
		_quitar_gesto(cu)
	_levantar_caidos()
	# Una cria escondida cuando se cierra la pelea vuelve a la niebla (si no, se quedaria oculta para siempre).
	for cu in _crias_ocultas.keys():
		if is_instance_valid(cu):
			(cu as Node2D).remove_meta(OCULTA_PELEA)
	_crias_ocultas.clear()
	var pl: Node = _jugador_local()
	if pl != null:
		pl.usar_barras_de_pelea(Callable())


# EL SIGILO SE VE (24/09, Desaparecer: "te quedas mas transparente para que se note"): los tuyos que lo
# llevan, medio transparentes. 'quitar' los deja a todos enteros (al acabar la pelea).
const ALFA_SIGILO := 0.45
const ESCALA_CARNE := 1.12

func _sigilo_visible(quitar: bool) -> void:
	for al in _pantalla._aliados:
		var cu: Node2D = cuerpo_de(al)
		if cu == null:
			continue
		var m = cu.get("_muneco")
		if not (m is CanvasItem):
			continue
		var a: float = 1.0 if quitar or not al.en_sigilo() else ALFA_SIGILO
		# LA ECOLOCALIZACION (el chillon, 30/09): al que pilla su eco se le ve entero un momento ("te ha pillado").
		if a < 1.0 and Time.get_ticks_msec() < int(cu.get_meta(&"revelado_hasta", 0)):
			a = 1.0
		# LA GUARDIA DE CARNE SE VE (25/09, lo pidio el): "te tiene que hacer mas grande y ponerte rojito un poco".
		var carne: bool = not quitar and al.has_status(StatusEffects.Id.GUARDIA_CARNE)
		var col := Color(1.0, 0.72, 0.7, a) if carne else Color(1.0, 1.0, 1.0, a)
		if not (m as CanvasItem).modulate.is_equal_approx(col):
			(m as CanvasItem).modulate = col
		var esc: Vector2 = Vector2.ONE * (ESCALA_CARNE if carne else 1.0)
		if m is Node2D and not (m as Node2D).scale.is_equal_approx(esc):
			(m as Node2D).scale = esc


# EL SIGILO DE VERDAD DE LOS ENEMIGOS (30/10, la rata sombria: Id.EN_SOMBRAS). No se le ve: el cuerpo escondido (con la
# marca de la niebla, que si no lo vuelve a encender), sin ficha ni barra (combat_figuras_mapa) y, cada pocos segundos, el
# aire ONDULA donde esta (RataAire.onda_sigilo). Lo lee del estado, asi que en el espejo sale igual. 'quitar' los
# devuelve a todos a la vista (al acabar la pelea).
# (10/11, el jefe: "como mucho cada 20 segundos o 15, porque si no va a ser muy evidente") antes 2,2-4 s.
const ONDA_CADA := Vector2(15.0, 20.0)   # cada cuanto ondula el aire (s, al azar entre los dos)
const ONDA_PRIMERA := Vector2(10.0, 15.0)   # la primera, tras esconderse
var _en_sombras: Dictionary = {}   # cuerpo -> segundos que faltan para la siguiente onda
const ALFA_ECO := 0.5   # (18/11) lo que se le ve al escondido en el turno de quien lleva Ecolocalizacion

# ¿Se le ve? (en las sombras y sin la ecolocalizacion de quien mira): el que no, no enseña nada que lo delate -su circulo
# de movimiento, su alcance, sus huellas-.
func _escondido(c: Combatant) -> bool:
	return c != null and c.en_sombras() and not Combatant.ve_sombras


func _sombras_visibles(quitar: bool, dt: float = 0.0) -> void:
	var siguen: Dictionary = {}
	var ocultas: Dictionary = {}
	if not quitar:
		for i in _pantalla._enemies.size():
			var e: Combatant = _pantalla._enemies[i]
			var cu: Node2D = cuerpo_de(e)
			if cu == null or not e.is_alive() or not e.en_sombras():
				continue
			siguen[cu] = true
			# SUS HUELLAS tampoco (las suyas y, en el espejo, las que llegan por red: "red_<codigo>_<clase>").
			ocultas[e] = true
			ocultas[_clave_pisoton(e)] = true
			ocultas["red_%d_%d" % [100 + i, CLASE_CARGA]] = true
			ocultas["red_%d_%d" % [100 + i, CLASE_PISOTON]] = true
			if not _en_sombras.has(cu):
				_en_sombras[cu] = randf_range(ONDA_PRIMERA.x, ONDA_PRIMERA.y)
				print("[sombras] %s desaparece" % e.nombre)
				_al_fundirse(e, cu)
			# (20/11) mientras se funde (su animacion), aun se le ve
			if Time.get_ticks_msec() < int(cu.get_meta(&"fundiendo_hasta", 0)):
				continue
			# (18/11) ECOLOCALIZACION: en el turno de quien lleva el set (Combatant.ve_sombras) se le ve A MEDIAS y se le
			# puede elegir; en el de los demas, escondido como siempre.
			var spr_v = cu.get("_sprite")
			if Combatant.ve_sombras:
				cu.remove_meta(OCULTA_PELEA)
				cu.visible = true
				if spr_v is CanvasItem:
					(spr_v as CanvasItem).self_modulate.a = ALFA_ECO
				_en_sombras[cu] = float(_en_sombras[cu]) - dt
				continue
			if spr_v is CanvasItem:
				(spr_v as CanvasItem).self_modulate.a = 1.0
			if cu.visible:
				cu.visible = false
			cu.set_meta(OCULTA_PELEA, true)
			# (20/11, el jefe: "muestra su circulo de movimiento incluso estando en sigilo, es invisible") si se esconde con su
			# turno en marcha, su circulo se va con el
			if e == _quien and _arena() != null:
				_arena().quitar_circulo()
			_en_sombras[cu] = float(_en_sombras[cu]) - dt
			if float(_en_sombras[cu]) <= 0.0:
				_en_sombras[cu] = randf_range(ONDA_CADA.x, ONDA_CADA.y)
				var spr = cu.get("_sprite")
				if spr is AnimatedSprite2D:
					RataAire.onda_sigilo(_arena(), spr, randi())
	var arena_s: ArenaCombate = _arena()
	if arena_s != null and arena_s.huellas_ocultas != ocultas:
		arena_s.huellas_ocultas = ocultas
	for cu in _en_sombras.keys():
		if siguen.has(cu):
			continue
		_en_sombras.erase(cu)
		if is_instance_valid(cu):
			if not quitar:
				_al_emerger(cu)
			(cu as Node2D).remove_meta(OCULTA_PELEA)
			(cu as Node2D).visible = true
			var spr_f = (cu as Node2D).get("_sprite")
			if spr_f is CanvasItem:
				(spr_f as CanvasItem).self_modulate.a = 1.0
			print("[sombras] vuelve a verse")


# ------------------------------------------------------------
#  LOS CIRCULOS MAGICOS de quien recita (26/09): a sus pies, una capa por frase (CirculoMagico).
# ------------------------------------------------------------
# Se CONCILIAN cada fotograma con los conjuros en curso: asi los cubre todos (huir, morir, cambiar, acabar la
# pelea) sin tocar cada salida. El disparo y el fallo los avisa combat_magia (circulo_acaba) antes de limpiar
# el conjuro, para que el circulo se cierre en un fogonazo o se rompa en vez de apagarse sin mas.
var _circulos: Dictionary = {}   # Combatant -> CirculoMagico


# Los conjuros en curso que se ven: {Combatant: [SpellData, frases dichas]}. En el espejo, los de la red.
func _casteos_vistos() -> Dictionary:
	if _pantalla._espejo:
		return _casteos_red
	var out: Dictionary = {}
	for c in _pantalla._casteos:
		var d: Dictionary = _pantalla._casteos[c]
		if d.get("spell") is SpellData:
			out[c] = [d["spell"], int(d.get("idx", 0)), d.get("punto")]
	# (10/11, fase 3) TU PERSONAJE FLORECIDO recitando: su circulo a sus pies, una capa mas por turno (como tus frases). Su
	# huella ya la pinta su carga (en rojo): aqui sin punto.
	for en in _pantalla._enemies:
		var ec: Combatant = en
		if ec.is_alive() and ec.charging != null and ec.charging.has_meta(&"hechizo"):
			var sp: SpellData = ec.charging.get_meta(&"hechizo")
			out[ec] = [sp, clampi(ec.charging.carga_turnos - ec.charge_left + 1, 1, maxi(1, sp.longitud())), null]
	return out


# (10/11) Quien recita, como numero para la red: los tuyos por su indice; un enemigo (tu florecido), 1000 + el suyo.
func _cod_circulo(c: Combatant) -> int:
	var i: int = _pantalla._aliados.find(c)
	if i >= 0:
		return i
	var j: int = _pantalla._enemies.find(c)
	return 1000 + j if j >= 0 else -1


func _de_cod_circulo(i: int) -> Combatant:
	if i >= 1000 and i - 1000 < _pantalla._enemies.size():
		return _pantalla._enemies[i - 1000]
	if i >= 0 and i < _pantalla._aliados.size():
		return _pantalla._aliados[i]
	return null


# LA HUELLA DEL HECHIZO mientras se recita: donde va a caer (el aviso, como las cargas). Se pinta con la
# forma de AHORA desde la posicion de quien recita, que no se mueve mientras canta.
var _huellas_canto: Dictionary = {}   # Combatant -> clave de la huella en la arena

func _pintar_huellas_canto(vistos: Dictionary) -> void:
	var arena: ArenaCombate = _arena()
	for c in _huellas_canto.keys():
		if not vistos.has(c) or not (vistos[c][2] is Vector2):
			if arena != null:
				arena.quitar_huella(_huellas_canto[c])
			_huellas_canto.erase(c)
	if arena == null:
		return
	for c in vistos:
		var spell: SpellData = vistos[c][0]
		if not (vistos[c][2] is Vector2) or not usa_huella_hechizo(spell):
			continue
		var clave: StringName = StringName("canto_%d" % _pantalla._aliados.find(c))
		_huellas_canto[c] = clave
		arena.poner_huella(clave, forma_hechizo(spell, c, vistos[c][2]), 0.0, COLOR_CARGA, "mapa")


func _tick_circulos() -> void:
	var vistos: Dictionary = _casteos_vistos()
	_pintar_huellas_canto(vistos)
	for c in vistos:
		var spell: SpellData = vistos[c][0]
		var dichas: int = vistos[c][1]
		var circ = _circulos.get(c)
		if circ != null and (not is_instance_valid(circ) or (circ as CirculoMagico).acabando()):
			circ = null
		if circ != null and str((circ as CirculoMagico).receta.get("clave", "")) != SellosMagicos.clave_de(spell):
			(circ as CirculoMagico).apagar()
			circ = null
		if dichas <= 0:
			continue
		if circ == null:
			var cu: Node2D = cuerpo_de(c)
			if cu == null:
				continue
			circ = CirculoMagico.crear(cu, spell, Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
			_circulos[c] = circ
		if (circ as CirculoMagico).frases_dichas() < dichas:
			(circ as CirculoMagico).a_la_frase(dichas)
	for c in _circulos.keys():
		if vistos.has(c) and int(vistos[c][1]) > 0:
			continue
		var circ2 = _circulos[c]
		if is_instance_valid(circ2) and not (circ2 as CirculoMagico).acabando():
			(circ2 as CirculoMagico).apagar()
		_circulos.erase(c)


# El conjuro de 'c' se acaba: 'disparo' = se suelta (fogonazo); si no, se ha recitado mal (se rompe). Si aun no
# habia circulo (falla la primera frase), sale uno para romperse.
func circulo_acaba(c: Combatant, disparo: bool, spell: SpellData = null) -> void:
	if spell == null:
		spell = (_pantalla._casteos.get(c, {}) as Dictionary).get("spell") as SpellData
	# Para los espejos: viaja en la instantanea (circulos_para_red).
	if not _pantalla._espejo and spell != null:
		_fin_seq += 1
		_fines.append([_cod_circulo(c), disparo, IdsRed.de(spell), _fin_seq])   # el hechizo, como id
		if _fines.size() > 4:
			_fines.pop_front()
	var circ = _circulos.get(c)
	if circ == null or not is_instance_valid(circ) or (circ as CirculoMagico).acabando():
		circ = null
		if disparo:
			return
		var cu: Node2D = cuerpo_de(c)
		if cu == null or spell == null:
			return
		circ = CirculoMagico.crear(cu, spell, Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	if disparo:
		(circ as CirculoMagico).disparar()
	else:
		(circ as CirculoMagico).fallar()
	_circulos.erase(c)


# --- EN RED: quien lleva la pelea manda los conjuros en curso y los finales; el espejo los pinta igual. ---
var _fines: Array = []            # [aliado, disparo, id del hechizo, seq]: los ultimos, por si se pierde una instantanea
var _fin_seq: int = 0
var _casteos_red: Dictionary = {} # ESPEJO: {Combatant: [SpellData, frases dichas]}
var _fin_visto: int = -1          # ESPEJO: el ultimo final ya pintado (-1 = aun no ha llegado ninguna)

func circulos_para_red() -> Dictionary:
	var cs: Array = []
	for c in _pantalla._casteos:
		var d: Dictionary = _pantalla._casteos[c]
		var i: int = _pantalla._aliados.find(c)
		if i >= 0 and d.get("spell") is SpellData:
			var pt = d.get("punto")
			cs.append([i, IdsRed.de(d["spell"]), int(d.get("idx", 0))]
				+ ([(pt as Vector2).x, (pt as Vector2).y] if pt is Vector2 else []))
	# (10/11) y los florecidos que recitan (1000 + su indice), sin punto
	var vistos: Dictionary = _casteos_vistos()
	for c2 in vistos:
		if _pantalla._enemies.has(c2):
			cs.append([_cod_circulo(c2), IdsRed.de(vistos[c2][0]), int(vistos[c2][1])])
	return {"c": cs, "f": _fines}


func aplicar_circulos_red(d: Dictionary) -> void:
	# Los finales primero: el circulo se cierra (o se rompe) antes de que la conciliacion lo apague.
	var fines: Array = d.get("f", [])
	var tope: int = _fin_visto
	for f in fines:
		var seq: int = int(f[3])
		tope = maxi(tope, seq)
		if _fin_visto < 0 or seq <= _fin_visto:
			continue   # al llegar a mitad no se repiten los de antes
		var quien: Combatant = _de_cod_circulo(int(f[0]))
		var sp = IdsRed.cargar(int(f[2]))
		if quien != null and sp is SpellData:
			circulo_acaba(quien, bool(f[1]), sp)
	_fin_visto = maxi(tope, 0)
	_casteos_red.clear()
	for c in d.get("c", []):
		var quien2: Combatant = _de_cod_circulo(int(c[0]))
		var sp2 = IdsRed.cargar(int(c[1]))
		if quien2 != null and sp2 is SpellData:
			_casteos_red[quien2] = [sp2, int(c[2]),
				Vector2(float(c[3]), float(c[4])) if (c as Array).size() >= 5 else null]


func _apagar_circulos() -> void:
	_pintar_huellas_canto({})
	for c in _circulos:
		var circ = _circulos[c]
		if is_instance_valid(circ) and not (circ as CirculoMagico).acabando():
			(circ as CirculoMagico).apagar()
	_circulos.clear()


# ------------------------------------------------------------
#  DE COMBATIENTE A CUERPO
# ------------------------------------------------------------

# EL UNICO SITIO que responde "donde esta el cuerpo de este combatiente", en cualquier maquina. Lo
# usan tambien las fichas del mapa (combat_figuras_mapa): si cada uno lo buscara por su cuenta, el
# dia que se arregla uno el otro sigue buscando en el sitio viejo.
func cuerpo_de(c: Combatant) -> Node2D:
	if c == null:
		return null
	if _pantalla._espejo:
		return _cuerpo_en_espejo(c)
	var i: int = _pantalla._enemies.find(c)
	# (09/11) TU PERSONAJE FLORECIDO: su cuerpo es el muñeco del caido (prestar_cuerpo).
	if i >= 0 and _prestados.has(c):
		return cuerpo_de(_prestados[c])
	if i >= 0:
		# El orden es el mismo por construccion: Game.en_pelea._abrir_pelea crea un Combatant por nodo, en el
		# orden de _active_enemies. Los invocados no tienen nodo y se quedan en null.
		var nodos: Array = _pantalla.pelea.enemigos
		var n = nodos[i] if i < nodos.size() else null
		return n as Node2D if n != null and is_instance_valid(n) else null
	if not _pantalla._aliados.has(c):
		return null
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	if pj == null:
		return null
	var dueno: int = int(_pantalla._dueno_aliado.get(c, 0))
	if dueno == 0:
		return Game.estados_mapa.cuerpo_de(pj)
	# El DOBLE de otro humano: su cuerpo es el que me pinta la red, el personaje k de ese jugador.
	return Game.arena_mapa.cuerpo_de_red(dueno, int(pj.get_meta("cuerpo_red", -1)))


func _cuerpo_en_espejo(c: Combatant) -> Node2D:
	var i: int = _pantalla._enemies.find(c)
	if i >= 0:
		var filas: Array = roster_red.get("enemigos", [])
		# (09/11) TU PERSONAJE FLORECIDO: su fila trae la direccion de un personaje (el muñeco prestado), no un bicho.
		if i < filas.size() and (filas[i] as Dictionary).has("peer"):
			var dp: Dictionary = filas[i]
			return Game.arena_mapa.cuerpo_de_red(int(dp.get("peer", 0)), int(dp.get("cuerpo", -1)))
		return _nodo_de_bicho(int((filas[i] as Dictionary).get("nid", 0))) if i < filas.size() else null
	i = _pantalla._aliados.find(c)
	if i >= 0:
		var filas: Array = roster_red.get("aliados", [])
		if i >= filas.size():
			return null
		var d: Dictionary = filas[i]
		return Game.arena_mapa.cuerpo_de_red(int(d.get("peer", 0)), int(d.get("cuerpo", -1)))
	return null


# El cuerpo de un bicho por su id de red: el de verdad si es mio, o el espejo que me pinta su dueño.
func _nodo_de_bicho(id: int) -> Node2D:
	if id == 0:
		return null
	var n = Net.enemigos._enem_nodos.get(id)   # SIN tipar: puede estar liberado
	if n == null or not is_instance_valid(n):
		n = Net.enemigos._enemigos.get(id, {}).get("nodo")
	return n as Node2D if n != null and is_instance_valid(n) else null


# LA DIRECCION DE RED de un combatiente, para el roster: con ella el espejo encuentra su cuerpo en
# SU mundo. Aliado = {peer, cuerpo}; bicho = {nid}. Solo la pide quien lleva la pelea.
func direccion_red(c: Combatant) -> Dictionary:
	# (09/11) TU PERSONAJE FLORECIDO: la direccion del muñeco que usa (la del caido).
	if _prestados.has(c):
		return direccion_red(_prestados[c])
	var i: int = _pantalla._enemies.find(c)
	if i >= 0:
		var cuerpo: Node2D = cuerpo_de(c)
		return {"nid": int(cuerpo.get_meta("net_id", 0)) if cuerpo != null else 0}
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	var dueno: int = int(_pantalla._dueno_aliado.get(c, 0))
	if dueno == 0:
		return {"peer": _mi_id(), "cuerpo": Game.arena_mapa.indice_de_cuerpo(pj)}
	return {"peer": dueno, "cuerpo": int(pj.get_meta("cuerpo_red", -1)) if pj != null else -1}


static func _mi_id() -> int:
	if Net.activo and Net.multiplayer.multiplayer_peer != null:
		return Net.multiplayer.get_unique_id()
	return 0


# ¿Este personaje lo muevo YO, en esta maquina? En la que lleva la pelea, los que no son de otro
# humano; en el espejo, los que el roster dice que son mios.
func _es_mio(c: Combatant) -> bool:
	if not _pantalla._espejo:
		return int(_pantalla._dueno_aliado.get(c, 0)) == 0
	var i: int = _pantalla._aliados.find(c)
	var filas: Array = roster_red.get("aliados", [])
	return i >= 0 and i < filas.size() and int((filas[i] as Dictionary).get("peer", -1)) == _mi_id()


# Donde esta. Lo que diga su cuerpo, y si no tiene (un invocado), lo ultimo apuntado.
# El personaje de OTRO humano, en quien lleva la pelea, esta donde dijo al elegir su accion (la
# posicion sellada, ver anotar_pos_remota), no donde lo tenga ahora mismo su cuerpo interpolado.
func pos_de(c: Combatant) -> Vector2:
	if not _pantalla._espejo and _pos.has(c) and _pantalla._aliados.has(c) and not _es_mio(c):
		return _pos[c]
	var cuerpo: Node2D = cuerpo_de(c)
	if is_instance_valid(cuerpo):
		return cuerpo.global_position
	return _pos.get(c, Vector2.ZERO)


# Cuanto anda en SU turno. Sale de su Agilidad contra el liston del piso, y cero si algo le clava.
func radio_de(c: Combatant) -> float:
	if c == null or c.abilities == null:
		return 0.0
	# CLAVADO: enraizado no anda (el mismo estado que le quita el basico), y quien esta cargando un
	# golpe tampoco -- es lo que hace que la carga se pague (decision del usuario). Enroscado (el ciempies y su
	# presa), tampoco.
	if c.enraizado() or c.enroscado() or c.charging != null:
		return 0.0
	# LA SANGUIJUELA PEGADA no anda por su cuenta: va encima de su presa (_tick_pegadas). La presa si anda.
	if c.pegado() and _pantalla._enemies.has(c):
		return 0.0
	var r: float = StatsMath.radio_movimiento(float(c.abilities.agilidad),
		Game.excelia.agilidad_esperada_piso(), c.overload_factor)
	# CONGELADO (07/10, el slime de escarcha): la mitad del camino.
	if c.congelado():
		r *= StatusEffects.CONGELACION_MOV
	# (03/12) SUELO DE FLECHAS (Lluvia de flechas): el enemigo que echa a andar desde dentro llega la mitad de lejos.
	if _pantalla._enemies.has(c):
		for clave in _charcos:
			var ch: Dictionary = _charcos[clave]
			if String(ch.get("grande", "")) == "lluvia" and (ch["ab"] as AbilityData).zona_frena_turnos > 0 and (ch["f"]).toca(bulto_de(c)):
				r *= AbilityData.ZONA_FRENA
				break
	# (31/10) la rata acorazada del Rey del desguace va cargada de chatarra.
	return r * c.mov_mult


# LO DE LOS MUTANTES DEL TRENT Y SUS BICHOS encima de los cuerpos (03/11): la resina, el humo, el pringue... aparte.
var _trent: TacticoTrent = null
var _hongos = null   # TacticoHongos (09/11): las setas y el gris de los florecidos
var _arana: TacticoArana = null
var _pixel: TacticoPixel = null


# LA FURIA DE REY A LA VISTA (31/10, el rey rata): quien lleve FURIA_REY lleva encima sus ojos rojos y su vaho
# (ReyRataAire.furia), con tantas bocanadas como cargas; se va con el estado. En todas las pantallas (el estado viaja).
var _furias: Dictionary = {}   # cuerpo -> ReyRataAire

func _furias_visibles(quitar: bool) -> void:
	var siguen: Dictionary = {}
	var arena: ArenaCombate = _arena()
	if not quitar and arena != null:
		for e in _pantalla._enemies:
			var cu: Node2D = cuerpo_de(e)
			var inst = e.get_status(StatusEffects.Id.FURIA_REY) if e.is_alive() else null
			if cu == null or inst == null or not cu.visible:
				continue
			siguen[cu] = true
			var spr = cu.get("_sprite")
			var mira: Vector2 = _mirada_de(cu)
			if not _furias.has(cu) or not is_instance_valid(_furias[cu]):
				_furias[cu] = ReyRataAire.furia(arena, spr if spr is Node2D else cu, int(inst.stacks), mira, randi())
			else:
				(_furias[cu] as ReyRataAire).poner_nivel(int(inst.stacks), mira)
	for cu in _furias.keys():
		if siguen.has(cu):
			continue
		if is_instance_valid(_furias[cu]):
			(_furias[cu] as ReyRataAire).parar()
		_furias.erase(cu)


# A MI ESPALDA (31/10, el rey rata): al empezar su turno, si se esconde (CombatEnemigos.rata_para_recular), recula de un
# salto DETRAS de la rata que le cubre (del lado contrario a los tuyos) y su turno se lo cede a ella (cede_de).
const T_RECULA := 0.35
const ALTO_RECULA := 8.0
var _cede: Dictionary = {}   # rey -> la rata que le cubre

func _recular(e: Combatant) -> bool:
	var rata: Combatant = _pantalla.enemigos.rata_para_recular(e)
	if rata == null or cuerpo_de(rata) == null:
		return false
	_cede[e] = rata
	var al: Combatant = mas_cerca_de_los_tuyos([rata], true)
	var lejos: Vector2 = pies_de(rata) - (pies_de(al) if al != null else pies_de(e))
	lejos = lejos.normalized() if lejos.length_squared() > 0.01 else (pies_de(e) - pies_de(rata)).normalized()
	var p: Vector2 = pies_de(rata) + lejos * (radio_pisa(rata) + radio_pisa(e) + 6.0)
	if p.distance_to(pies_de(e)) > radio_de(e):
		p = pies_de(e) + (p - pies_de(e)).normalized() * radio_de(e)
	var hasta: Vector2 = _sitio_libre_hacia(e, p)
	if hasta.distance_to(pos_de(e)) >= 2.0:
		print("[espalda] %s recula detras de %s" % [e.nombre, rata.nombre])
		pedir_desliz(e, hasta, Desliz.YA, 0, T_RECULA, ALTO_RECULA)
	return true


# La rata a la que 'e' le cede el turno (y se olvida), o null.
func cede_de(e: Combatant) -> Combatant:
	var r = _cede.get(e)
	_cede.erase(e)
	return r


# De 'lista', el mas cercano a los tuyos (o, con 'aliado', el de los tuyos mas cercano al primero de la lista).
func mas_cerca_de_los_tuyos(lista: Array, aliado: bool = false) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	for c in lista:
		if cuerpo_de(c) == null:
			continue
		for al in _pantalla._aliados:
			if not al.is_alive() or cuerpo_de(al) == null:
				continue
			var d: float = pies_de(c).distance_to(pies_de(al))
			if d < d_mejor:
				d_mejor = d
				mejor = al if aliado else c
	return mejor


# ------------------------------------------------------------
#  EL ALCANCE: ¿llega el golpe de 'a' a 'b'?
# ------------------------------------------------------------

# ------------------------------------------------------------
#  LOS PIES: cada cuerpo es un CIRCULO en el suelo
# ------------------------------------------------------------
# QUIEN GOLPEA mide desde SUS PIES (el centro de su cuerpo en el suelo), igual en todas las
# direcciones; QUIEN RECIBE, por su cuerpo tal como se ve (bulto_de). Lo usan a la vez el basico
# (hueco_entre), la punta del arma de las habilidades (forma_de) y a quien pilla cada huella
# (reparto_habilidad): una sola cuenta.
#
# POR QUE ASI Y NO CON CAJAS (23/09, mirando la pelea con el usuario): con cajas salian dos cosas
# que no cuadraban con lo que se ve.
#   - Hacia ARRIBA llegaba mas: el cuerpo del personaje era una caja alta (22x42), y la punta del arma
#     se contaba desde su borde, que por arriba queda 10 px mas lejos. Parecia que pegaba "desde la
#     cabeza". Un circulo mide lo mismo en todas las direcciones.
#   - A la Aberracion le daba cualquier cosa: se media con un cuadrado del ANCHO de su dibujo (53 px,
#     tentaculos incluidos) puesto en el suelo, y el dibujo es el bicho DE PIE visto a 45 grados, no
#     lo que pisa. Tres pegadas se solapaban entre ellas y contigo, y un cono que tapaba a una
#     "pillaba a 3".
# El radio es una fraccion del ancho que se VE (el dibujo en los enemigos, la caja de siempre en los
# tuyos): lo que pisa un cuerpo es bastante menos que lo que abulta.
const PISA := 0.33
# Donde arrancan los conos y las lineas de un enemigo: esta fraccion de su frente (ver forma_de).
const FRENTE_METIDO := 0.85


# Donde tiene los pies, con el cuerpo donde la PELEA dice que esta (pos_de: la posicion sellada si es
# de otro humano). Los tuyos: bajo el nodo (PoseJugador.PIES_BAJO_NODO). Los enemigos: a la altura de su
# dibujo que diga su ficha (centro_suelo_de); sin ficha, un pelo por encima del borde de abajo.
const PIES_SOBRE_EL_BORDE := 0.1

func pies_de(c: Combatant) -> Vector2:
	var p: Vector2 = pos_de(c)
	if not _pantalla._enemies.has(c):
		return p + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	# CON EL CUERPO MARCADO A MANO (09/10): desde su puntito azul, el centro de su cuerpo en el suelo.
	if _marcado(c):
		return p + cuerpo_de(c).centro_golpe()
	var r: Rect2 = bulto_de(c)
	return Vector2(r.get_center().x, r.position.y + r.size.y * centro_suelo_de(cuerpo_de(c)))


# A que altura de su dibujo tiene cada enemigo su centro en el suelo: lo dice SU FICHA
# (EnemyData.centro_suelo), porque un bipedo lo tiene en los pies y uno a cuatro patas en medio del
# cuerpo. Vale el bicho de esta maquina y la copia de red: los dos llevan su 'data'.
static func centro_suelo_de(cuerpo: Node2D) -> float:
	var d = cuerpo.get("data") if cuerpo != null else null
	if d is EnemyData:
		return (d as EnemyData).centro_suelo_real()
	return 1.0 - PIES_SOBRE_EL_BORDE


# ¿Tiene este enemigo su cuerpo marcado a mano (EnemyData.cuerpo, 09/10)? Entonces manda ese rectangulo para todo:
# a quien choca, donde recibe y desde donde mide su golpe (su centro, sin restar lo que pisa: el alcance marcado ya va
# de ese centro a la raya).
func _marcado(c: Combatant) -> bool:
	var cu: Node2D = cuerpo_de(c)
	var d = cu.get("data") if cu != null else null
	return d is EnemyData and (d as EnemyData).tiene_cuerpo() and cu.has_method("centro_golpe")


# Lo que se le RESTA al hueco al medir si llega. Los tuyos miden desde el centro de su caja (09/10: el alcance de las
# armas ya se subio para eso, ver WeaponData.ALCANCE_POR_TIPO) y los enemigos marcados desde su centro tambien.
func _resta_al_hueco(a: Combatant) -> float:
	if not _pantalla._enemies.has(a) or _marcado(a):
		return 0.0
	return radio_pisa(a)


# El radio de lo que PISA quien golpea: la punta de su arma se cuenta desde el borde de esto.
func radio_pisa(c: Combatant) -> float:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return 32.0 * PISA
	var ancho: float = 0.0
	if _pantalla._enemies.has(c):
		ancho = rect_dibujo(cuerpo).size.x
	if ancho <= 0.0:
		ancho = Cuerpos.caja_de(cuerpo).size.x
	return ancho * PISA


# LA HITBOX de quien RECIBE: su cuerpo tal como se ve (lo marco el usuario sobre una captura, una caja
# alrededor del dibujo de la Aberracion: "eso es lo que hay que tener en cuenta para golpearlo").
#   Los enemigos: la caja de lo que tienen PINTADO, donde se pinta (ver rect_dibujo).
#   Los tuyos: la caja de su cuerpo (PoseJugador.CAJA_CUERPO), la misma contra la que te pegan por el mapa.
# Con el cuerpo donde la PELEA dice que esta (pos_de).
func bulto_de(c: Combatant) -> Rect2:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return Rect2(pos_de(c) - Vector2(16, 16), Vector2(32, 32))
	# EL CUERPO MARCADO A MANO (09/10): lo que recibe es lo que pisa, no el dibujo entero ("no tiene sentido que
	# golpeemos al minotauro desde la cabeza"). Los que aun no esten marcados siguen con la caja de su dibujo.
	if _marcado(c):
		var rm: Rect2 = Cuerpos.caja_de(cuerpo)
		rm.position += pos_de(c) - cuerpo.global_position
		return rm
	return bulto_visual(c)


# LO QUE SE VE de un cuerpo (su dibujo entero): donde salen los numeros y los dibujos de los golpes y donde se
# pulsa para abrir su ficha. No es lo que recibe los golpes (bulto_de) en los marcados.
func bulto_visual(c: Combatant) -> Rect2:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return Rect2(pos_de(c) - Vector2(16, 16), Vector2(32, 32))
	var r: Rect2 = Rect2()
	if _pantalla._enemies.has(c):
		r = rect_dibujo(cuerpo)
	if not r.has_area():
		r = Cuerpos.caja_de(cuerpo)
	r.position += pos_de(c) - cuerpo.global_position
	return r


# EL CUERPO DE UN BLOQUE EN PANTALLA: lo que CombatFX usa para colocar los numeros y los dibujos de los
# golpes en el mapa (CombatFX.rect_en_mapa). El bulto de su combatiente, pasado por la camara. Rect2()
# = ese bloque no tiene cuerpo ahora mismo, y entonces manda la tarjeta de siempre.
func rect_pantalla_de_bloque(bloque: Dictionary) -> Rect2:
	var c: Combatant = null
	for lista in [_pantalla._enemies, _pantalla._aliados]:
		for x in lista:
			if is_same(_pantalla._bloque_de(x), bloque):
				c = x
				break
		if c != null:
			break
	if c == null or cuerpo_de(c) == null:
		return Rect2()
	_vigilar_cuerpo_de_golpe(c)
	var r: Rect2 = bulto_visual(c)
	var xf: Transform2D = _pantalla.get_viewport().get_canvas_transform()
	return Rect2(xf * r.position, r.size * xf.get_scale().abs())


# DONDE SALE EL NUMERO DE UN GOLPE A UNO DE LOS TUYOS (10/10, lo pidio el: "añadir en el log donde sale el numero y el
# corte y donde esta el personaje que ha recibido el golpe"). Solo en multi. El numero y el efecto salen del mismo sitio
# (rect_pantalla_de_bloque), asi que con este basta. Una linea por golpe: "[golpe-sitio] Daniel 12.34: numero en (x, y)
# de su cuerpo 'Daniel'; Daniel esta en (x, y), a N px". "DE LA TARJETA" = no encontro su cuerpo y salio en su tarjeta.
func anotar_numero(bloque: Dictionary, r: Rect2, de_tarjeta: bool, texto: String) -> void:
	if not Net.activo:
		return
	var c: Combatant = _de_bloque(bloque)
	if c == null or not _pantalla._aliados.has(c):
		return
	var cuerpo: Node2D = cuerpo_de(c)
	var etq = cuerpo.get("_nombre") if cuerpo != null else null
	var de_quien: String = (etq as Label).text if etq is Label else (c.nombre if cuerpo != null else "-")
	var xf: Transform2D = _pantalla.get_viewport().get_canvas_transform()
	var donde: String = "-"
	var lejos: float = -1.0
	if cuerpo != null:
		var p_suyo: Vector2 = xf * bulto_visual(c).get_center()
		donde = str(p_suyo.round())
		lejos = p_suyo.distance_to(r.get_center())
	print("[golpe-sitio] %s %s: numero en %s %s; %s esta en %s, a %.0f px (aliado %d, espejo %s)" % [c.nombre, texto,
		str(r.get_center().round()), "DE LA TARJETA (no encontro su cuerpo)" if de_tarjeta else "de su cuerpo '%s'" % de_quien,
		c.nombre, donde, lejos, _pantalla._aliados.find(c), str(_pantalla._espejo)])


# EL CHIVATO DEL 09/10 (su playtest: "se llevaba el golpe Daniel y salia en o cerca de Agirato", en su pantalla, toda la
# pelea del minotauro; la prueba de dos jugadores no lo reproduce): si el cuerpo donde se va a pintar el golpe de 'c'
# lleva el NOMBRE de otro, lo dice en el log (una vez por pareja), con lo que hace falta para encontrarlo.
var _chivatos_cuerpo: Dictionary = {}

func _vigilar_cuerpo_de_golpe(c: Combatant) -> void:
	var cuerpo: Node2D = cuerpo_de(c)
	var etq = cuerpo.get("_nombre") if cuerpo != null else null
	if not (etq is Label) or (etq as Label).text == "" or (etq as Label).text == c.nombre:
		return
	var clave: String = "%s>%s" % [c.nombre, (etq as Label).text]
	if _chivatos_cuerpo.has(clave):
		return
	_chivatos_cuerpo[clave] = true
	var i: int = _pantalla._aliados.find(c)
	var filas: Array = roster_red.get("aliados", [])
	print("[golpe-red] el golpe a %s se pinta en el cuerpo de '%s' (aliado %d, fila %s, espejo %s, dueno %s, cuerpo_red %s)" % [
		c.nombre, (etq as Label).text, i, str(filas[i]) if i >= 0 and i < filas.size() else "-", str(_pantalla._espejo),
		str(_pantalla._dueno_aliado.get(c, 0)), str(Game.estados_mapa.pj_de_combatant(c).get_meta("cuerpo_red", -1)) 			if Game.estados_mapa.pj_de_combatant(c) != null else "-"])


# QUIEN ESTA BAJO UN PUNTO DE LA PANTALLA, para el mantener pulsado que abre la ficha de detalle: su
# cuerpo en el mapa (el bulto, el mismo que recibe los golpes) o, de los tuyos, su columna de ARRIBA
# (las barras del grupo del HUD, que en el mapa son sus tarjetas). Solo los vivos, como en la fila.
func combatiente_en_pantalla(pos: Vector2) -> Combatant:
	var xf: Transform2D = _pantalla.get_viewport().get_canvas_transform()
	for lista in [_pantalla._enemies, _pantalla._aliados]:
		for c in lista:
			if not (c as Combatant).is_alive() or cuerpo_de(c) == null:
				continue
			var r: Rect2 = bulto_visual(c)
			if Rect2(xf * r.position, r.size * xf.get_scale().abs()).has_point(pos):
				return c
	var pl: Node = _jugador_local()
	if pl != null:
		var pj: PersonajeData = pl.pj_en_pantalla(pos)
		var c2: Combatant = combatiente_de_mi_pj(pj) if pj != null else null
		if c2 != null and c2.is_alive():
			return c2
	return null


# El hueco para GOLPEAR: de los pies de quien golpea (menos lo que pisa) al cuerpo de quien recibe.
# No es simetrico, y es a proposito: "a llega a b" y "b llega a a" miden desde pies distintos.
func hueco_entre(a: Combatant, b: Combatant) -> float:
	if cuerpo_de(a) == null or cuerpo_de(b) == null:
		return INF
	var p: Vector2 = pies_de(a)
	var r: Rect2 = bulto_de(b)
	var cerca := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(cerca) - _resta_al_hueco(a)


func alcance_de(c: Combatant) -> float:
	return maxf(c.alcance, ALCANCE_MINIMO) if c != null else ALCANCE_MINIMO


# ¿Llega? En quien lleva la pelea, al personaje de OTRO humano se le perdona HOLGURA_ALCANCE: su
# pantalla le dijo que llegaba con las posiciones que el veia, y un rechazo por dos pixeles de red
# le dejaria sin el turno que eligio.
func llega(a: Combatant, b: Combatant) -> bool:
	if a == null or b == null:
		return false
	# En el aire (la gargola cargando el Picado) no la alcanza el cuerpo a cuerpo de los tuyos. Una flecha si.
	if b.volando() and _pantalla._enemies.has(b) and not _pantalla._enemies.has(a) and not a.a_distancia:
		return false
	# EN LAS SOMBRAS (30/10, la rata sombria): a quien no se ve no se le pega a el; solo le dan las areas.
	if b.no_elegible() and _pantalla._enemies.has(b) and not _pantalla._enemies.has(a):
		return false
	var tope: float = alcance_de(a)
	if not _pantalla._espejo and _pantalla._aliados.has(a) and not _es_mio(a):
		tope += HOLGURA_ALCANCE
	if hueco_entre(a, b) > tope:
		return false
	# A DISTANCIA: ademas, que ninguna PARED corte la linea (decidido 02/10: no deja disparar).
	return not a.a_distancia or linea_de_tiro_libre(a, b)


# ------------------------------------------------------------
#  EL DISPARO (arco y ballesta, 02/10)
# ------------------------------------------------------------
# A QUEMARROPA (hueco hasta lo que llega una daga) el disparo pega menos: o te separas o lo pagas.
const QUEMARROPA_HUECO := 15.0
const QUEMARROPA_MULT := 0.6
# La BALLESTA atraviesa: el de detras del primero se lleva esto (decidido 02/10: 2 cuerpos, 100% y 60%).
const PERFORA_SEGUNDO := 0.6
# Cada cuanto se mira la linea (px). Por debajo del grosor de cualquier roca del mapa.
const PASO_LINEA := 3.0

# LA LINEA DEL DISPARO, DOS VECES, y las dos hacen falta:
#   - POR EL AIRE: del pecho de quien tira (el centro de su cuerpo) al cuerpo de quien recibe. Es la que toca los
#     dibujos (la hitbox es el cuerpo tal como se ve).
#   - POR EL SUELO: de pies a pies. Es la que choca con las paredes y la que pilla a un bicho bajito que se cruza:
#     con una rata pegada a ti, la del aire le pasaba por encima del dibujo.
func _linea_aire(a: Combatant, b: Combatant) -> Array:
	return [bulto_de(a).get_center(), bulto_de(b).get_center()]

func _linea_suelo(a: Combatant, b: Combatant) -> Array:
	return [pies_de(a), pies_de(b)]

# ¿La linea de 'a' a 'b' pasa sin tocar pared? Por el suelo, con el suelo pisable del piso (el mismo que para
# andar). Sin piso (pruebas sueltas), no hay paredes.
func linea_de_tiro_libre(a: Combatant, b: Combatant) -> bool:
	if cuerpo_de(a) == null or cuerpo_de(b) == null:
		return true
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso == null or not piso.has_method("_pisable_px"):
		return true
	var l: Array = _linea_suelo(a, b)
	var desde: Vector2 = l[0]
	var hasta: Vector2 = l[1]
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / PASO_LINEA))
	for k in range(1, pasos):
		if not piso._pisable_px(desde.lerp(hasta, float(k) / float(pasos))):
			return false
	return true

# DONDE CAE UNA FLECHA QUE PASA DE LARGO: en el suelo, un poco por detras de 'b' en la linea de tiro.
const DETRAS_CAE := 18.0
func detras_de(a: Combatant, b: Combatant) -> Vector2:
	if cuerpo_de(a) == null or cuerpo_de(b) == null:
		return Vector2.INF
	var dir: Vector2 = (pies_de(b) - pies_de(a)).normalized()
	return pies_de(b) + dir * (radio_pisa(b) + DETRAS_CAE)

# ¿La linea por el aire toca este dibujo?
func _toca_aire(desde: Vector2, dir: Vector2, largo: float, r: Rect2) -> bool:
	var s: float = 0.0
	while s <= largo:
		if r.has_point(desde + dir * s):
			return true
		s += PASO_LINEA
	return false

# ¿La linea por el suelo pasa por encima de sus pies (a menos de lo que pisa)? Solo hacia delante.
func _toca_suelo(desde: Vector2, dir: Vector2, largo: float, e: Combatant) -> bool:
	var v: Vector2 = pies_de(e) - desde
	var s: float = v.dot(dir)
	if s < 0.0 or s > largo:
		return false
	return (v - dir * s).length() <= radio_pisa(e)

# Cuanto se puede ir por el suelo desde 'desde' hacia 'dir' antes de dar con pared (hasta 'largo').
func _largo_hasta_pared(desde: Vector2, dir: Vector2, largo: float) -> float:
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso == null or not piso.has_method("_pisable_px"):
		return largo
	var s: float = PASO_LINEA
	while s < largo:
		if not piso._pisable_px(desde + dir * s):
			return maxf(s - PASO_LINEA, 0.0)
		s += PASO_LINEA
	return largo

# ¿'b' esta a su alcance pero una pared corta la linea? Para el aviso del boton.
func tapado_por_pared(a: Combatant, b: Combatant) -> bool:
	return a != null and b != null and a.a_distancia and hueco_entre(a, b) <= alcance_de(a) \
		and not linea_de_tiro_libre(a, b)

# A QUIEN LE DA el disparo de 'a' apuntando a 'obj': [{c, escala, nota}]. El primer enemigo que se cruza en la
# linea (puede no ser el elegido: si hay otro delante, se lo come el), y con la BALLESTA tambien el siguiente,
# al PERFORA_SEGUNDO. Los tuyos no tapan (sin fuego amigo). La linea sigue mas alla de 'obj' hasta el alcance,
# que es por donde sale el virote que atraviesa. Vacio = no hay cuerpos (quien llama pega a 'obj').
func blancos_del_disparo(a: Combatant, obj: Combatant) -> Array:
	var out: Array = []
	if cuerpo_de(a) == null or cuerpo_de(obj) == null:
		return out
	var aire: Array = _linea_aire(a, obj)
	var suelo: Array = _linea_suelo(a, obj)
	var dir_aire: Vector2 = (Vector2(aire[1]) - Vector2(aire[0])).normalized()
	var dir_suelo: Vector2 = (Vector2(suelo[1]) - Vector2(suelo[0])).normalized()
	if dir_aire == Vector2.ZERO or dir_suelo == Vector2.ZERO:
		return out
	# Mas alla del elegido, hasta el alcance: por ahi sale el virote que atraviesa.
	var largo: float = alcance_de(a) + radio_pisa(a) + bulto_de(obj).size.length()
	# Cada enemigo vivo que el disparo toca (por el aire su dibujo, o por el suelo sus pies), con su hueco.
	var tocados: Array = []
	for e in _pantalla._vivos():
		if not _pantalla._enemies.has(e) or cuerpo_de(e) == null:
			continue
		if hueco_entre(a, e) > largo:
			continue
		if _toca_aire(aire[0], dir_aire, largo, bulto_de(e)) or _toca_suelo(suelo[0], dir_suelo, largo, e):
			tocados.append([hueco_entre(a, e), e])
	# De cerca a lejos; a igual distancia, el orden de _enemies (el mismo en todas las maquinas).
	tocados.sort_custom(func(x, y): return x[0] < y[0] if x[0] != y[0] \
		else _pantalla._enemies.find(x[1]) < _pantalla._enemies.find(y[1]))
	# (23/11) ATRAVESAR (arbol del basico del arco): la flecha tambien sigue al de detras, con el % de la facultad.
	var atraviesa: float = a.fac("atravesar")
	var cuantos: int = 2 if a.perfora or atraviesa > 0.0 else 1
	for i in mini(cuantos, tocados.size()):
		var c: Combatant = tocados[i][1]
		var escala: float = 1.0 if i == 0 else (PERFORA_SEGUNDO if a.perfora else atraviesa)
		var nota: String = "" if i == 0 else "atravesado"
		if i > 0 and not a.perfora:
			CombatBasico._salta("atravesar")
		if hueco_entre(a, c) <= QUEMARROPA_HUECO:
			escala *= QUEMARROPA_MULT
			nota = "a quemarropa" if nota == "" else nota + ", a quemarropa"
		out.append({"c": c, "escala": escala, "nota": nota})
	return out


# De 'candidatos', los que 'a' alcanza desde donde esta.
func alcanzables(a: Combatant, candidatos: Array) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in candidatos:
		if llega(a, c):
			out.append(c)
	return out


# ¿Tiene a alguien a tiro? Es lo que decide si el boton de Atacar pega o te deja ESPERAR.
func llega_a_alguno(a: Combatant) -> bool:
	for e in _pantalla._vivos():
		if llega(a, e):
			return true
	return false


# EL ENEMIGO QUE ESTA ACTUANDO, mientras resuelve su turno. Lo mira el sorteo de a quien pega
# (objetivos._elegir_objetivo_enemigo), que se llama desde ocho sitios y no sabe de quien es el
# turno. Solo vive durante la llamada a _enemy_turn (ver _turno_enemigo_de_siempre).
var atacante: Combatant = null


# El turno de siempre del enemigo, pero sabiendo quien pega para que su sorteo se quede con los que
# alcanza. Si no alcanza a nadie, el sorteo sale vacio y _enemy_turn lo cuenta como que no llega.
# PRIMERO LA CAMARA, LUEGO EL GOLPE (playtest 08/10: "si esta fuera de la vision la camara no va al que termina la
# pelea; se hace la animacion fuera de vision; tiene que ser primero va la camara y luego se hace el ataque"). El
# enemigo que pegaba sin moverse ni siquiera recibia la camara. Ahora se le enfoca y, si la camara esta lejos, su
# accion espera a que llegue (con tope). Mientras, el foco viaja a los espejos (estado_red, Fase.ENFOCANDO), asi que
# en la otra maquina la camara tambien va antes de que lleguen sus golpes.
const ESPERA_CAMARA_MAX := 0.9
var _tras_cam: Callable = Callable()
var _t_cam: float = 0.0

func _tras_camara(e: Combatant, cuerpo: Node2D, f: Callable) -> void:
	if cuerpo == null or not is_instance_valid(cuerpo) or Game.arena_mapa.CAMARA_FIJA_EN_PELEA:
		f.call()
		return
	_foco = cuerpo
	if Game.arena_mapa.camara_tactica_cerca(cuerpo.global_position):
		f.call()
		return
	_quien = e
	_cuerpo = cuerpo
	_inicio = cuerpo.global_position
	_radio = 0.0
	_fase = Fase.ENFOCANDO
	print("[camara] %s va a actuar lejos de la camara: espero a que llegue" % e.nombre)
	_tras_cam = f
	_t_cam = 0.0
	_pantalla._state = _pantalla.State.PAUSED
	_pantalla._pause_left = INF


# (03/12) ESPERA A QUE SE VEA lo que ya esta en la cola (el virote de Ya te tengo y su empujon) y sigue con 'f'.
var _ver_hasta: float = 0.0

func _tras_verlo(e: Combatant, f: Callable) -> void:
	var dur: float = _pantalla._fx.arrancar_cola() if _pantalla._fx != null else 0.0
	_pantalla.espejo._soltar_impactos_red()
	_quien = e
	_cuerpo = cuerpo_de(e)
	_foco = _cuerpo
	_inicio = pos_de(e)
	_radio = 0.0
	_fase = Fase.ENFOCANDO
	_tras_cam = f
	_t_cam = 0.0
	_ver_hasta = dur + T_TIRON_VISTO
	_pantalla._state = _pantalla.State.PAUSED
	_pantalla._pause_left = INF


const T_TIRON_VISTO := 0.35   # lo que se le deja al empujon para llegar

func _tick_enfocando(delta: float) -> void:
	_t_cam += delta
	if _ver_hasta > 0.0:
		if _t_cam < _ver_hasta:
			return
		_ver_hasta = 0.0
	if is_instance_valid(_foco) and not Game.arena_mapa.camara_tactica_cerca(_foco.global_position)			 and _t_cam < ESPERA_CAMARA_MAX:
		return
	var f: Callable = _tras_cam
	_tras_cam = Callable()
	_fase = Fase.NADA
	_quien = null
	_cuerpo = null
	_pantalla._pause_left = 0.0
	if f.is_valid() and _pantalla._state != _pantalla.State.FINISHED:
		f.call()


func _turno_enemigo_de_siempre(e: Combatant) -> void:
	atacante = e
	_pantalla.enemigos._enemy_turn(e)
	atacante = null


# ------------------------------------------------------------
#  TU TURNO
# ------------------------------------------------------------

# Empieza el turno de uno de los tuyos. Dos sitios lo llaman:
#   - quien lleva la pelea, desde _begin_player_turn (ya se sabe que el turno se juega: ni aturdido ni
#     cargando). Calcula el radio el, que tiene la Agilidad de verdad.
#   - el ESPEJO, desde turno_mio, cuando le piden la accion de uno de los suyos. El radio le llega con
#     la peticion ('radio'): su maniqui no tiene stats de las que sacarlo.
# Si el personaje lo mueve OTRA maquina, aqui solo se pinta su circulo (fase AJENO).
# 'seguir' = es el MISMO turno que continua tras una preparacion (Cargar, Untar): se anda desde donde empezo el
# turno, no desde donde se ha quedado (si no, cargar te regalaria otro circulo entero).
func empezar_turno(c: Combatant, radio: float = -1.0, seguir: bool = false) -> void:
	var inicio_antes: Vector2 = _inicio
	var mismo: bool = seguir and _inicio_de == c
	_terminar()
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		print("[tactico] %s no tiene cuerpo en el mapa de esta maquina (dir %s): turno sin andar" % [
			c.nombre, str(direccion_red(c)) if not _pantalla._espejo else "espejo"])
		return
	_quien = c
	_cuerpo = cuerpo
	_foco = cuerpo
	_inicio = inicio_antes if mismo else cuerpo.global_position
	_inicio_de = c
	# CON DOS ARMAS cada accion empieza por la DERECHA: con golpes impares (el Doble tajo con dos espadas son 3,
	# la Rafaga con dos dagas 5) la siguiente accion empezaba por la izquierda.
	_mano_izq_toca.erase(cuerpo)
	# Su turno: se le acaba En guardia (vuelve a su guardia de ataque) y el frente de su Defender.
	_frente_defensa.erase(c)
	if cuerpo.get("_muneco") is MunecoJugador:
		(cuerpo.get("_muneco") as MunecoJugador).guardia_defensiva = false
		(cuerpo.get("_muneco") as MunecoJugador).postura_defensa = false
	if radio >= 0.0:
		_radio = radio
	else:
		# Recitando (entre frases) no se anda todavia: la reposicion entre frases es la fase 6.
		_radio = 0.0 if _pantalla._cast_spell != null else radio_de(c)
	_fase = Fase.MOVIENDO if _es_mio(c) else Fase.AJENO
	_andando = false
	if _fase == Fase.MOVIENDO:
		_animar(cuerpo, _mirada_de(cuerpo), false)
		if not mismo:
			apuntar_al_mas_cercano(c)
	# (03/12) en el espejo, donde empieza tu turno (quien lleva la pelea lo marca en _begin_player_turn)
	if _pantalla._espejo and not mismo:
		marcar_inicio_turno(c)
	c.quieto_ahora = quieto(c)
	var arena: ArenaCombate = _arena()
	if arena != null and _radio > 0.0:
		arena.poner_circulo(_inicio, _radio, false, margen_de(c))


# AL EMPEZAR TU TURNO SE APUNTA AL MAS CERCANO (03/11, lo pidio el jefe): Atacar mira al objetivo elegido, asi que con
# el de la ronda pasada lejos se quedaba apagado aunque tuvieras otro pegado. Primero los que YA alcanzas (el volando o
# el tapado por una pared no sirven aunque esten cerca) y a los que estan en las sombras no se les elige. Si despues
# eliges a otro, ese se queda hasta tu proximo turno; tras una preparacion el turno sigue y no se toca (ver 'mismo').
func apuntar_al_mas_cercano(c: Combatant) -> void:
	var mejor: int = -1
	var mejor_llega: bool = false
	var mejor_hueco: float = INF
	for i in _pantalla._enemies.size():
		var e: Combatant = _pantalla._enemies[i]
		if e == null or not e.is_alive() or e.no_elegible():
			continue
		var a_tiro: bool = llega(c, e)
		var hueco: float = hueco_entre(c, e)
		if mejor < 0 or (a_tiro and not mejor_llega) or (a_tiro == mejor_llega and hueco < mejor_hueco):
			mejor = i
			mejor_llega = a_tiro
			mejor_hueco = hueco
	if mejor >= 0:
		_pantalla.figuras._seleccionar(mejor)
		_pantalla._refresh_actions()


# LA CAMARA A ESTE (03/10): el turno de una frase o del disparo de un conjuro no pasa por empezar_turno en
# el espejo, y la camara se quedaba en el ultimo que habia actuado.
func enfocar(c: Combatant) -> void:
	var cuerpo: Node2D = cuerpo_de(c) if c != null else null
	if cuerpo != null:
		_foco = cuerpo


# El radio del turno que se esta jugando, para mandarselo al dueño con la peticion de accion.
func radio_del_turno() -> float:
	return _radio if _fase != Fase.NADA else 0.0


# Cada fotograma, desde _process (tambien en el espejo). Devuelve true si el turno lo tiene ESTE tema
# (un enemigo acercandose) y la pantalla no debe hacer nada mas este fotograma.
func tick(delta: float) -> bool:
	if is_instance_valid(_foco):
		Game.arena_mapa.camara_tactica_sigue(_foco.global_position)
	# LA OSCURIDAD SIGUE A LA PELEA aunque el arbol este en pausa (jugando solo): con la niebla congelada, la luz y lo
	# que se ve se quedaban como al empezar, y el compañero que andaba en su turno se metia en lo negro.
	var niebla: Node = PisoVivo.primero_de(_pantalla, &"niebla")
	if niebla != null and niebla.has_method("seguir_en_pausa"):
		niebla.seguir_en_pausa(delta)
	_sigilo_visible(false)
	_sombras_visibles(false, delta)
	_furias_visibles(false)
	if _trent == null:
		_trent = TacticoTrent.new(self)
	_trent.tick()
	if _hongos == null:
		_hongos = TacticoHongos.new(self)
	_hongos.tick()
	if _arana == null:
		_arana = TacticoArana.new(self)
	_arana.tick()
	if _pixel == null:
		_pixel = TacticoPixel.new(self)
	_pixel.tick()
	_tick_circulos()
	_tick_alcances()
	_tick_huellas(delta)
	_tick_gestos(delta)
	_tick_raices()
	_tick_ojos_camada()
	_tick_barro()
	_tick_posadas()
	_tick_runas()
	_tick_minotauro()
	_tick_jabali()
	_tick_costra()
	_tick_hinchazon()
	_tick_olor()
	_tick_marcas()
	_tick_luna()
	_tick_carne()
	_tick_presas_carga()
	_tick_enroscados()
	_tick_avisos_mentes()
	_tick_pegadas(delta)
	_tick_vis_pegadas()
	_tick_tirones(delta)
	_tick_saltos(delta)
	_tick_deslices(delta)
	_preparar_altas()
	_recoger_de_la_arena(delta)
	match _fase:
		Fase.MOVIENDO:
			_tick_moviendo(delta)
			return false
		Fase.AJENO:
			if _turno_acabado():
				_terminar()
			return false
		Fase.ACERCANDO:
			_tick_acercando(delta)
			return true
		Fase.ENFOCANDO:
			_tick_enfocando(delta)
			return true
	return false


# ------------------------------------------------------------
#  APUNTAR una habilidad en el mapa
# ------------------------------------------------------------
# Las habilidades YA HECHAS para el mapa (forma_apunte >= 0 en su ficha) no salen al pulsarlas: se
# apuntan. La huella sigue al raton, el personaje mira hacia ella, y el clic izquierdo confirma (el
# derecho, o Esc, vuelve al menu). Lo que se elige es un PUNTO, y ese punto es lo que viaja por red
# sellado con la accion: quien lleva la pelea rehace la huella desde la posicion sellada del que la
# lanza y su alcance, y pega a quien le toque. Las que aun no se han hecho siguen como en la fila.

var _apuntando: AbilityData = null
# El punto elegido (mundo) de la accion que se va a resolver. Lo pone el clic en esta maquina, o
# llega sellado por red (anotar_apunte). Lo lee reparto_habilidad.
var apunte: Vector2 = Vector2.ZERO
var _hay_apunte: bool = false
# ESCABULLIRSE (24/11): el SEGUNDO clic, adonde se retira tras los golpes. Viaja con el apunte (apunte_para_red).
# '_eligiendo_retirada' = ya se dio el primer clic (el golpe, en 'apunte') y falta el del sitio.
var apunte_mueve: Vector2 = Vector2.ZERO
var _hay_apunte_mueve: bool = false
var _eligiendo_retirada: bool = false
const CLAVE_RETIRADA := &"apuntando_retirada"
const CLAVE_RETIRADA_SITIO := &"apuntando_retirada_sitio"
var _pillados_vistos: int = -1
const CLAVE_APUNTE := &"apuntando"
const CLAVE_APUNTE_ESCUDO := &"apuntando_escudazo"


# ¿Esta habilidad se resuelve con su huella del mapa?
func usa_huella(ab: AbilityData) -> bool:
	return _pantalla.tactico and ab != null and int(ab.forma_apunte) >= 0 and int(ab.forma) >= 0


# La forma de 'ab' lanzada por 'c' hacia 'hacia', desde SUS PIES y con 'c' donde la PELEA dice.
func forma_de(ab: AbilityData, c: Combatant, hacia: Vector2) -> RefCounted:
	var f
	if _pantalla._enemies.has(c) and _marcado(c):
		var cu0: Node2D = cuerpo_de(c)
		var ref: Rect2 = ancho_de_dibujo(cu0) if (cu0.get("data") as EnemyData).golpe_ancho_dibujo else bulto_de(c)
		f = forma_enemigo(ab, pies_de(c), bulto_de(c), ref, alcance_de(c), hacia)
	else:
		var pisa: float = radio_pisa(c)
		var sale: float = 0.0
		# UN ENEMIGO SIN MARCAR golpea desde el FRENTE de su dibujo hacia alli (frente_dibujo): de ahi salen sus conos y
		# lineas (un pelo metidos bajo el morro) y de ahi se cuenta su alcance.
		if _pantalla._enemies.has(c):
			var frente: float = frente_dibujo(cuerpo_de(c), pies_de(c), hacia - pies_de(c))
			pisa = maxf(pisa, frente)
			sale = frente * FRENTE_METIDO
		var pies0: Vector2 = pies_de(c)
		# ENTRAR BAILANDO (24/11, Rafaga): la huella sale de donde acabas tras acercarte (ver pies_tras_acercarse).
		if ab.acercarse > 0.0 and not _pantalla._enemies.has(c):
			pies0 = pies_tras_acercarse(ab, c, hacia)
			if hacia.distance_to(pies0) < 1.0:
				hacia = pies0 + (hacia - pies_de(c)).normalized()
		f = CombatFormas.de_habilidad_mapa(ab, pies0, pisa, alcance_de(c), hacia, sale)
	# A DISTANCIA (arco, ballesta): la linea se para en la PARED, como el disparo del basico.
	if c.a_distancia and f.tipo == CombatFormas.Tipo.LINEA:
		var hasta_pared: float = _largo_hasta_pared(f.origen, f.dir, f.largo)
		if hasta_pared < f.largo:
			f.largo = hasta_pared
			f.radio = hasta_pared
			f.centro = f.origen + f.dir * hasta_pared * 0.5
	# EL PASO y EL AVANCE enseñan lo que va a pasar de verdad: el circulo donde acabas y la linea hasta
	# donde llegas (recortados por pared, borde o un cuerpo en el sitio).
	if ab.paso:
		f.centro = _sitio_libre_hacia(c, f.centro) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	elif ab.avance and f.tipo == CombatFormas.Tipo.LINEA:
		# (25/11, el jefe) LA DANZA PEGA ENTERA: su linea solo la cortan la pared y el borde, no los cuerpos (con un grupo
		# apiñado no habia sitio libre al final, la linea se quedaba en 0 y no pegaba a nadie). Donde ACABAS va aparte
		# (fin_avance: detras del grupo si cabes).
		var fin: Vector2 = _tope_suelo(c, pos_de(c), f.origen + f.dir * f.largo - _bajo_de(c)) + _bajo_de(c)
		f.largo = maxf(0.0, (fin - f.origen).dot(f.dir))
		f.radio = f.largo   # lo que leen la red y el compas (SueloRoto)
		f.centro = f.origen + f.dir * f.largo * 0.5
	return f


# EL ANCHO DE SU DIBUJO DE FRENTE (el minotauro): un cuadrado de ese lado, para que su golpe mida eso hacia donde vaya. El
# alto del dibujo no vale: mirando de lado es profundidad de pantalla, no anchura en el suelo.
static func ancho_de_dibujo(cuerpo: Node2D) -> Rect2:
	var w: float = rect_dibujo(cuerpo, &"idle_0").size.x
	return Rect2(0, 0, w, w)


# LA HUELLA DE UN ENEMIGO CON SU CUERPO MARCADO (09/10, el jefe), en UN sitio: la usan la pelea (forma_de) y la lamina
# de golpes (tools/lamina_golpes_enemigos). 'pies' = su centro (el puntito azul), 'caja' = su cuerpo, 'ref' = lo que
# mide de ancho su golpe (su cuerpo; el dibujo en el minotauro), 'alcance' = el marcado.
#   - Sale del BORDE de su cuerpo hacia alli ("empieza desde su cabeza, ninguna logica").
#   - Una LINEA suya (embestidas) mide por lo menos su ancho ("no cubre la anchura de su cuerpo").
#   - Lo que lanza ALREDEDOR de si empieza en su borde y los anillos se cuentan desde ahi ("si no, nunca va a golpear").
#   - El alcance ya va de su centro a la raya: no se le suma lo que pisa. Y ninguna llega menos que el basico.
static func forma_enemigo(ab: AbilityData, pies: Vector2, caja: Rect2, ref: Rect2, alcance: float, hacia: Vector2):
	var d0: Vector2 = (hacia - pies).normalized() if hacia.distance_squared_to(pies) > 0.0001 else Vector2.DOWN
	var sale: float = _hasta_el_borde(pies, d0, caja)
	var f = CombatFormas.de_habilidad_mapa(ab, pies, 0.0, alcance, hacia, sale)
	# NUNCA MAS CORTA QUE SU BASICO (09/10, el jefe sobre el Barrido de hacha del minotauro): un cono o una linea suya
	# llega por lo menos hasta donde llega su golpe normal (la raya azul, su alcance desde el centro).
	if f.tipo == CombatFormas.Tipo.CONO and sale + f.radio < alcance:
		f.radio = alcance - sale
	elif f.tipo == CombatFormas.Tipo.LINEA and sale + f.largo < alcance:
		f.largo = alcance - sale
		f.radio = f.largo
		f.centro = f.origen + f.dir * f.largo * 0.5
	if f.tipo == CombatFormas.Tipo.LINEA:
		f.ancho = maxf(f.ancho, absf(d0.y) * ref.size.x + absf(d0.x) * ref.size.y)
	if f.tipo == CombatFormas.Tipo.CIRCULO and int(ab.forma_apunte) == CombatFormas.Apunte.ALREDEDOR:
		var borde: float = maxf(caja.size.x, caja.size.y) * 0.5
		f.radio += borde
		f.dentro = borde
	return f


# De 'p' (dentro de 'r') hasta el borde de 'r' en la direccion 'd'.
static func _hasta_el_borde(p: Vector2, d: Vector2, r: Rect2) -> float:
	var tx: float = INF
	var ty: float = INF
	if absf(d.x) > 0.0001:
		tx = ((r.end.x if d.x > 0.0 else r.position.x) - p.x) / d.x
	if absf(d.y) > 0.0001:
		ty = ((r.end.y if d.y > 0.0 else r.position.y) - p.y) / d.y
	return maxf(0.0, minf(tx, ty))


# A QUIEN PEGA y con cuanto: [{c, escala}], sin tope (en el mapa le da a todo lo que la huella toque:
# el cuerpo de cada uno tal como se ve, ver bulto_de). Con NUCLEO, los que el nucleo toca van al daño entero y
# el resto a area_secundario; un cono con TRAMOS baja forma_tramo_baja por tramo; si no, todos a
# forma_escala (1.0 = entero). Ordenados por cercania
# al centro y, a igualdad, por indice en _enemies: el mismo orden en todas las maquinas. Vacio =
# golpea el suelo.
func reparto_habilidad(ab: AbilityData, c: Combatant) -> Array:
	var out: Array = []
	if not _hay_apunte:
		return out
	if ab.paso:
		var plan: Dictionary = plan_paso(ab, c)
		if plan["v"] != null:
			out.append({"c": plan["v"], "escala": 1.0})
			# (03/12) DOS CUERDAS (Salto atras): y al segundo mas cercano que tenga a tiro desde el mismo sitio.
			if ab.paso_dos:
				var dos: Combatant = _mas_cercano_al_alcance(c, pies_de(c) if int(plan["modo"]) == Desliz.TRAS \
					else Vector2(plan["hasta"]) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO), plan["v"])
				if dos != null:
					out.append({"c": dos, "escala": 1.0})
		# (25/11) PASAR CORTANDO: los que cruzas, un corte (su escala).
		if ab.corte_al_pasar > 0.0:
			for e in cruzados_paso(c, Vector2(plan["hasta"]) + _bajo_de(c), plan["v"]):
				out.append({"c": e, "escala": ab.corte_al_pasar})
		return out
	if ab.forma_a_aliados:
		return out   # lo que pilla son de los tuyos: ver aliados_de_huella
	out = _reparto_en(ab, c, forma_de(ab, c, apunte))
	# (25/11) CADENA NERVIOSA (Punzada): salta al mas cercano al primero, con su escala.
	if ab.salto_cadena > 0.0 and not out.is_empty():
		var sig: Combatant = salto_de_cadena(out[0]["c"], out.map(func(o): return o["c"]))
		if sig != null:
			out.append({"c": sig, "escala": ab.salto_cadena})
	return out


# (25/11) CADENA NERVIOSA: el enemigo vivo mas cercano a 'de' (de cuerpo a cuerpo), sin los de 'menos', hasta CADENA_RADIO.
const CADENA_RADIO := 90.0

func salto_de_cadena(de: Combatant, menos: Array) -> Combatant:
	if de == null or cuerpo_de(de) == null:
		return null
	var mejor: Combatant = null
	var d_mejor: float = CADENA_RADIO
	for e in _pantalla._vivos():
		if menos.has(e) or e.no_elegible() or cuerpo_de(e) == null:
			continue
		var d: float = hueco_entre(de, e)
		if d <= d_mejor:
			d_mejor = d
			mejor = e
	return mejor


# ------------------------------------------------------------
#  LOS HECHIZOS EN EL MAPA (26/09): se apuntan AL ELEGIRLOS y caen en ese sitio al soltarlos
# ------------------------------------------------------------
# La huella de un hechizo es la de una habilidad hecha con los campos de su ficha: asi el apuntado, la huella
# que ven los demas y el reparto son los mismos que ya funcionan con las armas.
var _huellas_hechizo: Dictionary = {}   # SpellData -> AbilityData
var _hechizo_apuntado: Array = []       # [SpellData, aliado] mientras se apunta un hechizo

func usa_huella_hechizo(spell: SpellData) -> bool:
	return spell != null and spell.forma_apunte >= 0 and spell.forma >= 0


func huella_hechizo(spell: SpellData) -> AbilityData:
	if not _huellas_hechizo.has(spell):
		_huellas_hechizo[spell] = crear_huella_hechizo(spell)
	return _huellas_hechizo[spell]


# La huella de un hechizo, sin pelea por medio: la pelea y el conjuro cargado del mapa (conjuro_cargado.gd).
static func crear_huella_hechizo(spell: SpellData) -> AbilityData:
	var ab := AbilityData.new()
	ab.nombre = spell.nombre
	ab.forma = spell.forma
	ab.forma_apunte = spell.forma_apunte
	ab.forma_radio = spell.forma_radio
	ab.forma_apertura = spell.forma_apertura
	ab.forma_rango = spell.forma_rango
	ab.forma_ancho = spell.forma_ancho
	ab.forma_solo_primero = spell.forma_solo_primero
	ab.forma_a_aliados = spell.forma_a_aliados
	# A UNO de los tuyos (Vendaje, Filos) salvo que caiga ALREDEDOR de ti: entonces es a todos los que pille (Fortaleza).
	if spell.forma_a_aliados and spell.forma_apunte != CombatFormas.Apunte.ALREDEDOR:
		ab.objetivo_aliado = AbilityData.Objetivo.ALIADO
	# CON IMAN, la de verdad llega hasta donde engancha: al soltarla puede ir a por uno que estaba en el borde de la zona
	# (ver punto_con_iman). Lo que se apunta sigue con su alcance de siempre (huella_apunte_hechizo).
	if spell.forma_iman > 0.0 and int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
		ab.forma_rango = spell.forma_rango + spell.forma_iman
	return ab


# LO QUE SE VE AL APUNTAR un hechizo con IMAN (SpellData.forma_iman): su zona de enganche (el circulo o la franja), no el
# puntito o la linea fina de verdad. Sin iman, la de siempre.
var _huellas_iman: Dictionary = {}   # SpellData -> AbilityData

func huella_apunte_hechizo(spell: SpellData) -> AbilityData:
	if spell == null or (spell.forma_iman <= 0.0 and not a_un_aliado(spell)):
		return huella_hechizo(spell)
	if not _huellas_iman.has(spell):
		_huellas_iman[spell] = crear_huella_apunte(spell)
	return _huellas_iman[spell]


static func crear_huella_apunte(spell: SpellData) -> AbilityData:
	var ab: AbilityData = crear_huella_hechizo(spell)
	if spell.forma_iman <= 0.0 and not a_un_aliado(spell):
		return ab
	ab = ab.duplicate()
	ab.forma_rango = spell.forma_rango
	# A UNO DE LOS TUYOS (Filos, Mantos, Vendaje; 30/10, el jefe: "seleccionas un aliado y se le lanza independientemente
	# de donde este"): un circulo con iman para elegirle (el mas cercano a su centro, aliados_de_huella), en toda la zona.
	if a_un_aliado(spell):
		ab.forma = CombatFormas.Tipo.CIRCULO
		ab.forma_radio = spell.forma_iman if spell.forma_iman > 0.0 else RADIO_ELEGIR_ALIADO
		ab.forma_rango = ALCANCE_ELEGIR_ALIADO
		return ab
	if int(spell.forma) == CombatFormas.Tipo.LINEA:
		ab.forma_ancho = spell.forma_iman
	else:
		ab.forma = CombatFormas.Tipo.CIRCULO
		ab.forma_radio = spell.forma_iman
	ab.forma_solo_primero = true
	ab.set_meta(&"iman", true)
	return ab


# Lo que mide el circulo con el que se elige a uno de los tuyos, y hasta donde llega (toda la zona).
const RADIO_ELEGIR_ALIADO := 36.0
const ALCANCE_ELEGIR_ALIADO := 4000.0

# ¿Va a UNO de los tuyos, elegido? (Filos, Mantos, Vendaje: no la Fortaleza ni el Manto prismatico, que van alrededor).
static func a_un_aliado(spell: SpellData) -> bool:
	return spell != null and spell.forma_a_aliados and int(spell.forma_apunte) != CombatFormas.Apunte.ALREDEDOR


# ------------------------------------------------------------
#  RECOLOCAR AL LANZARLA (30/10, el jefe: "justo cuando te pone lanzar, que te deje clicar el circulo y moverlo")
# ------------------------------------------------------------
# Al salir "Lanzar", la huella del conjuro se puede arrastrar: un circulo se mueve hasta REAPUNTE_PX_POR_FRASE por cada
# frase del hechizo, una linea o un cono gira hasta REAPUNTE_GRADOS_POR_FRASE por frase (las largas, que dan mas tiempo
# al enemigo para moverse, se pueden corregir mas). Lo recorta tambien quien lleva la pelea (punto_reapuntado).
const REAPUNTE_PX_POR_FRASE := 30.0
const REAPUNTE_GRADOS_POR_FRASE := 15.0

# ¿Se puede recolocar este conjuro? Los que se apuntan en el suelo; no los de alrededor de ti ni los de un aliado.
func se_recoloca(spell: SpellData) -> bool:
	return spell != null and usa_huella_hechizo(spell) and not spell.forma_a_aliados \
		and int(spell.forma_apunte) != CombatFormas.Apunte.ALREDEDOR


# 'nuevo' recortado al margen del conjuro desde 'base' (donde se apunto): en un circulo, a como mucho N px; en una linea
# o un cono, girado como mucho N grados alrededor de quien lo lanza (a la misma distancia de antes).
func punto_reapuntado(spell: SpellData, c: Combatant, base: Vector2, nuevo: Vector2) -> Vector2:
	if not se_recoloca(spell):
		return base
	var frases: float = float(maxi(spell.longitud(), 1))
	if int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
		return base + (nuevo - base).limit_length(REAPUNTE_PX_POR_FRASE * frases)
	var pies: Vector2 = pies_de(c)
	var v0: Vector2 = base - pies
	var v1: Vector2 = nuevo - pies
	if v0.length_squared() < 0.01 or v1.length_squared() < 0.01:
		return base
	var tope_a: float = deg_to_rad(REAPUNTE_GRADOS_POR_FRASE * frases)
	return pies + v0.rotated(clampf(v0.angle_to(v1), -tope_a, tope_a))


var _recolocar: Dictionary = {}   # {spell, c, base, punto, arrastrando} mientras se puede arrastrar
const CLAVE_RECOLOCAR := &"recolocar"

func empezar_recolocar(spell: SpellData, c: Combatant, base: Vector2) -> void:
	acabar_recolocar()
	if not se_recoloca(spell) or c == null:
		return
	_recolocar = {"spell": spell, "c": c, "base": base, "punto": base, "arrastrando": false}
	_pintar_recolocar()


func acabar_recolocar() -> void:
	if _recolocar.is_empty():
		return
	_recolocar = {}
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_huella(CLAVE_RECOLOCAR)


func recolocando() -> bool:
	return not _recolocar.is_empty()


# Donde queda el conjuro tras arrastrarlo (null si no se esta recolocando o no se ha movido).
func punto_recolocado():
	if _recolocar.is_empty() or (_recolocar["punto"] as Vector2).is_equal_approx(_recolocar["base"]):
		return null
	return _recolocar["punto"]


# Arrastrarlo a mano (las pruebas, y lo que haria el raton): de donde esta a 'nuevo', recortado al margen.
func arrastrar_recolocar(nuevo: Vector2) -> void:
	if _recolocar.is_empty():
		return
	_recolocar["punto"] = punto_reapuntado(_recolocar["spell"], _recolocar["c"], _recolocar["base"], nuevo)
	_pintar_recolocar()


func _pintar_recolocar() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null or _recolocar.is_empty():
		return
	arena.poner_huella(CLAVE_RECOLOCAR, forma_hechizo(_recolocar["spell"], _recolocar["c"], _recolocar["punto"]), 0.0)


# El raton/dedo sobre la huella: pinchar la coge, mover la arrastra (recortada al margen), soltar la deja.
func input_recolocar(event: InputEvent) -> bool:
	if _recolocar.is_empty():
		return false
	var spell: SpellData = _recolocar["spell"]
	var c: Combatant = _recolocar["c"]
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if _pantalla.get_viewport().gui_get_hovered_control() is BaseButton:
				return false   # el boton de Lanzar es del boton
			var raton: Vector2 = _raton_en_mundo()
			var f = forma_hechizo(spell, c, _recolocar["punto"])
			if f.toca(Rect2(raton - Vector2(6, 6), Vector2(12, 12))):
				_recolocar["arrastrando"] = true
				_recolocar["agarre"] = (_recolocar["punto"] as Vector2) - raton
				return true
			return false
		if bool(_recolocar["arrastrando"]):
			_recolocar["arrastrando"] = false
			return true
	if event is InputEventMouseMotion and bool(_recolocar["arrastrando"]):
		var nuevo: Vector2 = _raton_en_mundo()
		# Un circulo se coge por donde se pincho (su centro se mueve lo mismo que el raton); una linea, hacia el raton.
		if int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
			nuevo += _recolocar.get("agarre", Vector2.ZERO)
		arrastrar_recolocar(nuevo)
		return true
	return false


# ELEGIR A OTRO de los tuyos al soltarlo, porque al que iba ha huido de la pelea (30/10, el jefe). Se apunta como al
# elegirlo; al confirmar se lanza a ese (CombatMagia._disparar_hechizo con aliado).
var _reeligiendo: SpellData = null

func reelegir_aliado(spell: SpellData, c: Combatant) -> void:
	# El que lo lanza es quien apunta. En el espejo, la peticion de lanzar no pasa por empezar_turno: sin esto no habria
	# cuerpo desde el que apuntar.
	if c != null and _quien != c:
		var cuerpo: Node2D = cuerpo_de(c)
		if cuerpo != null:
			_quien = c
			_cuerpo = cuerpo
	_reeligiendo = spell
	apuntar(huella_apunte_hechizo(spell))
	if _apuntando == null:
		_reeligiendo = null


# ELEGIR EL SITIO de un conjuro que entro en la pelea sin el (cargado sin apuntar, o interrumpido a media frase; 04/11,
# el jefe: "al entrar te deja apuntarla cuando llegue tu turno"). Se apunta como siempre y 'al_elegir' recibe el punto.
var _al_elegir_sitio: Callable = Callable()

func apuntar_sitio(spell: SpellData, c: Combatant, al_elegir: Callable) -> void:
	if c != null and _quien != c:
		var cuerpo: Node2D = cuerpo_de(c)
		if cuerpo != null:
			_quien = c
			_cuerpo = cuerpo
	_al_elegir_sitio = al_elegir
	_sitio_hechizo = spell
	apuntar(huella_apunte_hechizo(spell))
	if _apuntando == null:
		_al_elegir_sitio = Callable()
	elif is_instance_valid(_boton_volver):
		_boton_volver.visible = false   # el conjuro ya esta en marcha: no hay menu al que volver


func confirmar_sitio(punto: Vector2) -> void:
	# (10/11) PROVOCADO: el conjuro tiene que pillar a quien te provoco; si no, se queda apuntando y lo dice.
	apunte = punto
	_hay_apunte = true
	if _bloqueo_provocacion(_apuntando) != "":
		_avisar_bloqueo()
		return
	var al_elegir: Callable = _al_elegir_sitio
	_al_elegir_sitio = Callable()
	_dejar_de_apuntar()
	al_elegir.call(punto)


# EL IMAN AL SOLTARLA: si alguien esta en la zona de enganche apuntada en 'punto', el punto pasa a SU cuerpo (el mas
# cercano al centro en un circulo, el primero que se cruza en una linea) y la magia sale hacia el como siempre. Nadie
# dentro = el punto de siempre (cae donde se apunto).
func punto_con_iman(spell: SpellData, c: Combatant, punto: Vector2) -> Vector2:
	if spell == null or spell.forma_iman <= 0.0 or spell.forma_a_aliados or not usa_huella_hechizo(spell):
		return punto
	var ab: AbilityData = huella_apunte_hechizo(spell)
	# (30/10) El iman no engancha a quien esta en las sombras (le delataria); el area, si le cae, le da igual.
	var rep: Array = _reparto_en(ab, c, forma_de(ab, c, punto)).filter(func(r): return not (r["c"] as Combatant).no_elegible())
	if rep.is_empty():
		return punto
	return bulto_de(rep[0]["c"]).get_center()


# Elegiste un hechizo con huella: a apuntar. Al confirmar se empieza a recitar (combat_magia._elegir_hechizo).
func apuntar_hechizo(spell: SpellData, aliado: Combatant) -> void:
	_hechizo_apuntado = [spell, aliado]
	apuntar(huella_apunte_hechizo(spell))
	if _apuntando == null:
		_hechizo_apuntado = []


# La forma del hechizo lanzado por 'c' hacia 'punto', desde sus pies (con las cuñas puestas).
func forma_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> RefCounted:
	var f = forma_de(huella_hechizo(spell), c, punto)
	f.cunas = spell.forma_cunas
	# El centro, en la rejilla de 1/16 de px en la que viaja por red: la Andanada saca de el donde caen sus bolas
	# (MagiaAire.puntos_andanada) y tiene que salir IGUAL aqui y en el espejo.
	f.centro = (f.centro * 16.0).round() / 16.0
	# DE DONDE SALE lo que se lanza a un CIRCULO (la chispa del Estallido): el circulo no guarda su origen y por red
	# solo viaja el centro, asi que en su 'ancho' (que el circulo no usa) va lo lejos que esta de ti, hacia atras por
	# su 'dir'. Ver MagiaMayor.origen.
	if f.tipo == CombatFormas.Tipo.CIRCULO:
		f.ancho = roundf(pies_de(c).distance_to(f.centro) * 16.0) / 16.0
	return f


# A QUIEN LE CAE y con cuanto: [{c, escala}], ordenados como las habilidades (el primero es el principal).
# La escala es el multiplicador de daño: el de su cuña si el cono va por cuñas, si no dano_objetivo. Vacio =
# no hay nadie donde cae: se pierde contra el suelo.
func reparto_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	if spell.forma_a_aliados:
		return []   # va a uno de los tuyos (el elegido al apuntar), no pilla enemigos
	var f = forma_hechizo(spell, c, punto)
	var out: Array = _reparto_en(huella_hechizo(spell), c, f)
	for d in out:
		var esc: float = spell.dano_objetivo
		if spell.forma_cunas > 1 and not spell.forma_escalas.is_empty():
			var k: int = f.cuna_de(bulto_de(d["c"]))
			esc = spell.forma_escalas[clampi(k, 0, spell.forma_escalas.size() - 1)]
		elif spell.forma_caida.size() >= 2:
			esc = lerpf(spell.forma_caida[0], spell.forma_caida[1], lejania_al_centro(f, d["c"]))
		d["escala"] = esc
	return out


# Lo lejos del centro de un circulo que queda un cuerpo: 0 en medio, 1 en el borde (por su punto mas cercano).
func lejania_al_centro(f, c: Combatant) -> float:
	var r: Rect2 = bulto_de(c)
	var cerca := Vector2(clampf(f.centro.x, r.position.x, r.end.x), clampf(f.centro.y, r.position.y, r.end.y))
	return clampf(cerca.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0)


# LOS DE DENTRO de un hechizo disperso (la Tormenta), para repartir sus golpes al azar entre ellos.
func dentro_del_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	var out: Array = []
	for d in _reparto_en(huella_hechizo(spell), c, forma_hechizo(spell, c, punto)):
		out.append(d["c"])
	return out


# LOS QUE SALPICA un golpe sobre 'c' (el rayo de la Tormenta): los vivos a 'radio' px de su cuerpo, sin el.
func vecinos_de(c: Combatant, radio: float) -> Array:
	var out: Array = []
	var r: Rect2 = bulto_de(c).grow(radio)
	# (10/11) los de SU bando: el salpicon de un hechizo de tu florecido cae entre los tuyos
	for e in (_pantalla._aliados_vivos() if _pantalla._aliados.has(c) else _pantalla._vivos()):
		if e != c and r.intersects(bulto_de(e)):
			out.append(e)
	return out


# LOS TUYOS QUE PILLA LA HUELLA de un hechizo de apoyo en area (Fortaleza alrededor de ti), en el orden de siempre.
func aliados_hechizo(spell: SpellData, c: Combatant) -> Array:
	var ab: AbilityData = huella_hechizo(spell)
	var lista: Array = []
	var f = forma_hechizo(spell, c, pies_de(c))
	for al in _pantalla._aliados_vivos():
		var r: Rect2 = bulto_de(al)
		if f.toca(r):
			lista.append(al)
	return lista


# LOS QUE SE CRUZA UN PROYECTIL (una linea de solo_primero), en orden desde quien lo lanza: a donde siguen los
# golpes que sobran si el primero cae (el Pulso arcano).
func fila_del_proyectil(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	var ab: AbilityData = huella_hechizo(spell).duplicate()
	ab.forma_solo_primero = false
	var out: Array = []
	for d in _reparto_en(ab, c, forma_hechizo(spell, c, punto)):
		out.append(d["c"])
	# De cerca a lejos desde quien lo lanza (el reparto ordena por el centro de la huella).
	var pies: Vector2 = pies_de(c)
	out.sort_custom(func(x, y): return bulto_de(x).get_center().distance_squared_to(pies) < bulto_de(y).get_center().distance_squared_to(pies))
	return out


# EL SIGUIENTE ESLABON de una cadena (la Descarga): el vivo mas cercano a 'desde' que no este en 'ya', a no
# mas de 'maximo' px entre cuerpos. null = no hay a quien saltar. A igualdad, el de menor indice.
func siguiente_en_cadena(desde: Combatant, ya: Array, maximo: float) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	# (10/11) salta por el bando de 'desde' (la cadena de tu florecido, entre los tuyos)
	for e in (_pantalla._aliados_vivos() if _pantalla._aliados.has(desde) else _pantalla._vivos()):
		if ya.has(e) or e.no_elegible():
			continue   # (30/10) la cadena salta a quien se ve
		var d: float = hueco_entre(desde, e)
		if d <= maximo and d < d_mejor - 0.001:
			mejor = e
			d_mejor = d
	return mejor


# EL ESCUDAZO de la Guardia rota (AbilityData.forma_escudo_largo): a quien le cae, con la misma regla.
func reparto_escudazo(ab: AbilityData, c: Combatant) -> Array:
	if not _hay_apunte or ab.forma_escudo_largo <= 0.0:
		return []
	# (26/11) en la carga (Arrollar) el escudo pilla a TODOS los de su linea, aunque la estocada vaya solo al primero
	return _reparto_en(ab, c, forma_escudazo(ab, c, apunte), ab.carga)


# La LINEA del escudazo: sale de tus pies hacia donde apuntas, y su ancho lo pone tu escudo.
func forma_escudazo(ab: AbilityData, c: Combatant, hacia: Vector2) -> RefCounted:
	var f = forma_de(ab, c, hacia)
	var tam: int = clampi(c.fx_escudo, 0, ShieldData.ANCHO_ESCUDAZO.size() - 1)
	# (26/11) EN UNA CARGA (Arrollar, del Avance cubierto) el escudo va delante TODA la carrera: su linea es la de la carga
	# y esto de mas.
	var largo: float = ab.forma_escudo_largo + (f.largo if ab.carga and f.tipo == CombatFormas.Tipo.LINEA else 0.0)
	return CombatFormas.linea(pies_de(c), f.dir, largo, float(ShieldData.ANCHO_ESCUDAZO[tam]))


# LOS TUYOS QUE PILLA LA HUELLA (AbilityData.forma_a_aliados), del mas cercano al centro al mas lejano, y a
# igualdad por su sitio en _aliados (el mismo orden en todas las maquinas). Con el lanzador si queda dentro,
# salvo que la habilidad no valga sobre uno mismo (el Muro).
# (09/11) LOS APOYOS DE TU PERSONAJE FLORECIDO a SU bando (los bichos): a quien le caeria su huella apuntando a cada uno
# de ellos, y se queda con la mejor. De UNO (Égida, Chispa, Purificar): el que mas lo necesita (para limpiar, el de mas
# estados malos; si no, el de menos vida en proporcion), si le llega. De GRUPO (Grito de aliento, Viento limpio): donde pille
# a mas. Devuelve los de la huella, el principal el primero ([] = no hay a quien ayudar).
func apoyo_de_enemigo(e: Combatant, ab: AbilityData) -> Array:
	var suyos: Array = _pantalla._enemies.filter(func(o: Combatant) -> bool:
		return o.is_alive() and not (ab.excluye_al_lanzador() and o == e))
	if suyos.is_empty():
		return []
	var de_uno: bool = ab.objetivo_aliado == AbilityData.Objetivo.ALIADO
	var mejor: Array = []
	var nota_mejor: float = -INF
	for apunta in suyos:
		var f = forma_de(ab, e, bulto_de(apunta).get_center())
		var dentro: Array = []
		for o in suyos:
			if f.toca(bulto_de(o)):
				dentro.append({"c": o, "d": bulto_de(o).get_center().distance_squared_to(f.centro_util()),
					"i": _pantalla._enemies.find(o)})
		dentro.sort_custom(func(x, y):
			if is_equal_approx(float(x["d"]), float(y["d"])):
				return int(x["i"]) < int(y["i"])
			return float(x["d"]) < float(y["d"]))
		var lista: Array = dentro.map(func(x): return x["c"])
		if de_uno:
			if not lista.has(apunta):
				continue
			lista.erase(apunta)
			lista.push_front(apunta)
		if lista.is_empty():
			continue
		var nota: float = float(lista.size())
		if de_uno:
			nota = float(apunta.debuffs_count()) if ab.limpia_debuffs > 0 \
				else 1.0 - apunta.current_hp / maxf(1.0, apunta.max_hp)
		if nota > nota_mejor:
			nota_mejor = nota
			mejor = lista
	# Para limpiar hace falta alguien con algo que limpiar.
	if ab.limpia_debuffs > 0 and not mejor.any(func(o): return (o as Combatant).debuffs_count() > 0):
		return []
	return mejor


func aliados_de_huella(ab: AbilityData, c: Combatant) -> Array:
	if not _hay_apunte:
		return []
	var f = forma_de(ab, c, apunte)
	var lista: Array = []
	for al in _pantalla._aliados_vivos():
		if ab.excluye_al_lanzador() and al == c:
			continue
		var r: Rect2 = bulto_de(al)
		if not f.toca(r):
			continue
		lista.append({"c": al, "d": r.get_center().distance_squared_to(f.centro_util()),
			"i": _pantalla._aliados.find(al)})
	lista.sort_custom(func(x, y):
		if is_equal_approx(float(x["d"]), float(y["d"])):
			return int(x["i"]) < int(y["i"])
		return float(x["d"]) < float(y["d"]))
	return lista.map(func(x): return x["c"])


# A quien pilla la forma 'f' que lanza 'c': los del OTRO bando. Si la lanza un enemigo, los tuyos (ver
# LAS HABILIDADES DEL ENEMIGO); el orden de desempate, su sitio en su lista, igual en todas las maquinas.
func _reparto_en(ab: AbilityData, c: Combatant, f, todos: bool = false) -> Array:
	var out: Array = []
	var nucleo = CombatFormas.circulo(f.centro, ab.forma_nucleo) if ab.forma_nucleo > 0.0 else null
	var lista: Array = []
	var de_enemigo: bool = _pantalla._enemies.has(c)
	var bando: Array = _pantalla._enemies if not de_enemigo else _pantalla._aliados
	for e in (_pantalla._vivos() if not de_enemigo else _pantalla._aliados_vivos()):
		var r: Rect2 = bulto_de(e)
		if not f.toca(r):
			continue
		var esc: float = ab.forma_escala
		if nucleo != null:
			esc = 1.0 if nucleo.toca(r) else ab.area_secundario
		elif f.tramos > 1 and ab.tramo_cerca > 0.0:
			# (02/12) TRAMO EXTRA (Onda expansiva): el primero, pegado a ti, pega tramo_cerca; los demas, como antes.
			var t_c: int = f.tramo_de(r)
			esc = ab.tramo_cerca if t_c == 0 else maxf(0.0, ab.forma_escala - ab.forma_tramo_baja * float(t_c - 1))
		elif f.tramos > 1:
			# El cono a TROZOS (la Onda): cada tramo mas lejos, forma_tramo_baja menos.
			esc = maxf(0.0, ab.forma_escala - ab.forma_tramo_baja * float(f.tramo_de(r)))
		# EN ABANICO (el Vendaval de cortes): una por linea que le toque; donde se cruzan, varias.
		if f.abanico > 1:
			esc *= float(f.veces(r))
		# SOLO AL PRIMERO: manda lo cerca que este de quien pega, no del centro de la huella. Y en el
		# AVANCE tambien: los golpes caen en el orden en que te los cruzas.
		# (El IMAN de un circulo, huella_apunte_hechizo: al mas cercano al CENTRO.)
		var iman_circulo: bool = f.tipo == CombatFormas.Tipo.CIRCULO and ab.has_meta(&"iman")
		var ref: Vector2 = pies_de(c) if (ab.forma_solo_primero and not iman_circulo) or ab.avance or ab.atraviesa or ab.carga 			else f.centro_util()
		lista.append({"c": e, "escala": esc, "d": r.get_center().distance_squared_to(ref),
			"i": bando.find(e)})
	lista.sort_custom(func(x, y):
		if is_equal_approx(float(x["d"]), float(y["d"])):
			return int(x["i"]) < int(y["i"])
		return float(x["d"]) < float(y["d"]))
	if ab.forma_solo_primero and lista.size() > 1 and not todos:
		lista = lista.slice(0, 1)
	# (02/12) EL BARRIDO (Molinete, Segar; memoria area-golpea-a-todos): pega a todos los de dentro, pero cuantos mas pilla, menos
	# a cada uno (x area_falloff por cada uno de mas). Antes en el mapa no se aplicaba (solo en la fila). Solo lo tuyo.
	if not de_enemigo and ab.area_modo == AbilityData.AreaModo.BARRIDO and lista.size() > 1:
		var caida: float = pow(ab.area_falloff, float(lista.size() - 1))
		for d in lista:
			d["escala"] = float(d["escala"]) * caida
	# (25/11) ENSARTAR (Estocada penetrante): por orden de cercania a quien la lanza, cada uno de detras del primero pega
	# bonus_tras_primero mas que el anterior.
	if ab.bonus_tras_primero > 0.0 and lista.size() > 1:
		var desde_pies: Vector2 = pies_de(c)
		var por_cerca: Array = lista.duplicate()
		por_cerca.sort_custom(func(x, y): return pies_de(x["c"]).distance_squared_to(desde_pies) \
			< pies_de(y["c"]).distance_squared_to(desde_pies))
		for k in range(1, por_cerca.size()):
			por_cerca[k]["escala"] = float(por_cerca[k]["escala"]) * (1.0 + (ab.bonus_tras_primero * float(k) \
				if ab.bonus_tras_tope <= 0.0 else minf(ab.bonus_tras_tope, ab.bonus_tras_primero * float(k))))   # (03/12) con tope: Ensartados
	# LA QUE ATRAVIESA (la Embestida rodante): el primero que se cruza, entero; los de detras, area_secundario,
	# hasta area_max.
	if ab.atraviesa:
		if ab.area_max > 0 and lista.size() > ab.area_max:
			lista = lista.slice(0, ab.area_max)
		for k in range(1, lista.size()):
			lista[k]["escala"] = float(lista[k]["escala"]) * ab.area_secundario
		# EL PISOTON DEL FINAL: a los que pille, el golpe entero (esten o no en la linea), detras de los de la linea.
		var pis = pisoton_de(ab, f)
		if pis != null:
			for e in (_pantalla._vivos() if not de_enemigo else _pantalla._aliados_vivos()):
				if not pis.toca(bulto_de(e)):
					continue
				var ya: bool = false
				for d in lista:
					if d["c"] == e:
						d["escala"] = ab.forma_escala
						ya = true
				if not ya:
					lista.append({"c": e, "escala": ab.forma_escala})
	for d in lista:
		out.append({"c": d["c"], "escala": d["escala"]})
	return out


# EL PISOTON DEL FINAL de una carga que atraviesa (AbilityData.pisoton_final): el circulo donde acaba su linea, o null.
func pisoton_de(ab: AbilityData, f) -> RefCounted:
	if ab == null or f == null or ab.pisoton_final <= 0.0 or f.tipo != CombatFormas.Tipo.LINEA:
		return null
	return FieraAire.circulo_pisoton(f, ab.pisoton_final)


func _clave_pisoton(c: Combatant) -> String:
	return "pisoton_%d" % _cod(c)


# LO QUE TIENE PINTADO un enemigo, en MUNDO: la caja que abraza su dibujo EN EL FOTOGRAMA QUE SE VE.
# Rect2() = no tiene dibujo que medir.
#
# EL FOTOGRAMA DE AHORA, no la pose entera: uniendo todos los de la animacion, un slime que bota o un
# golem que sube y baja al andar se quedaban con una caja bastante mas grande que lo que se ve (lo vio
# el usuario el 23/09). Para golpear manda lo que ves en el momento del golpe.
#
# DOS COSAS que hay que sumar y que la primera version no sumaba (la caja salia caida hacia abajo en
# el Rey Slime, el Coloso y el Miconido):
#   - el SPRITE no esta en el punto del enemigo: va subido (su propia position), asi que se mide desde
#     el sprite, no desde el nodo;
#   - cada fotograma es un AtlasTexture RECORTADO: lo pintado (su region) va dentro de un lienzo mas
#     grande, y su sitio dentro de el lo dice su MARGIN.
static var _cache_dibujo := {}
const TOPE_CACHE_DIBUJO := 20000

# LO PINTADO DE TODAS LAS CAPAS de un muñeco (cuerpo, cabeza, pelo, ropa, arma...), juntas: rect_dibujo se queda en la
# primera. Lo usa la burbuja del escudo de agua (09/10), que tiene que envolver al personaje entero.
static func rect_dibujo_entero(nodo: Node2D) -> Rect2:
	var r := Rect2()
	if nodo == null:
		return r
	for hijo in nodo.get_children():
		if hijo is AnimatedSprite2D and (hijo as CanvasItem).visible and (hijo as AnimatedSprite2D).sprite_frames != null:
			var spr: AnimatedSprite2D = hijo
			var local: Rect2 = _pintado_local(spr, spr.animation, spr.frame)
			# (una capa casi vacia trae a veces UN pixel suelto lejos del cuerpo: estiraba la burbuja hasta fuera)
			if local.get_area() < 12.0:
				continue
			var t: Transform2D = spr.get_global_transform()
			var esc: Vector2 = t.get_scale().abs()
			var ri := Rect2(t.origin + local.position * esc, local.size * esc)
			r = ri if not r.has_area() else r.merge(ri)
	return r


static func rect_dibujo(cuerpo: Node2D, anim: StringName = &"") -> Rect2:
	if cuerpo == null:
		return Rect2()
	for hijo in cuerpo.get_children():
		if hijo is AnimatedSprite2D and (hijo as CanvasItem).visible \
				and (hijo as AnimatedSprite2D).sprite_frames != null:
			var spr: AnimatedSprite2D = hijo
			# 'anim': el de ESA animacion (su primer marco) en vez del que se ve ahora (ver frente_dibujo).
			var usa: bool = anim != &"" and spr.sprite_frames.has_animation(anim)
			var local: Rect2 = _pintado_local(spr, anim if usa else spr.animation, 0 if usa else spr.frame)
			if not local.has_area():
				return Rect2()
			var t: Transform2D = spr.get_global_transform()
			var esc: Vector2 = t.get_scale().abs()
			return Rect2(t.origin + local.position * esc, local.size * esc)
		if hijo is ColorRect and (hijo as CanvasItem).visible:
			var cr: ColorRect = hijo
			var tc: Transform2D = cr.get_global_transform()
			return Rect2(tc.origin, cr.size * tc.get_scale().abs())
	return Rect2()


# Lo pintado del fotograma que se ve, en px de la textura y relativo al ORIGEN del sprite (su punto de
# dibujo, con 'centered' y 'offset' ya dentro). Cacheado por textura: las de una especie se generan una
# vez y son las mismas para todos los suyos, asi que get_image solo se paga la primera vez.
# EL FRENTE DE UN ENEMIGO hacia 'dir' (29/09, lo pidio el: "ten en cuenta el tamaño y la forma del enemigo, los
# conos no pueden salir de la misma posicion en todas las direcciones"): cuanto hay de sus pies al borde de su
# dibujo MIRANDO HACIA ALLI (su 'idle' en esa direccion, no lo que se vea ahora). El dibujo se toma como la elipse
# de su caja: un jabalí de lado tiene el morro lejos, de frente cerca. Estatica: la usan tambien las hojas.
static func frente_dibujo(cuerpo: Node2D, pies: Vector2, dir: Vector2) -> float:
	if cuerpo == null or dir.length_squared() < 0.0001:
		return 0.0
	var d: Vector2 = dir.normalized()
	var r: Rect2 = rect_dibujo(cuerpo, StringName("idle_%d" % SpriteLienzo.dir8(d)))
	if not r.has_area():
		return 0.0
	var a: float = r.size.x * 0.5
	var b: float = r.size.y * 0.5
	return maxf((r.get_center() - pies).dot(d) + sqrt(a * d.x * a * d.x + b * d.y * b * d.y), 0.0)


static func _pintado_local(spr: AnimatedSprite2D, anim: StringName, marco: int) -> Rect2:
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(anim, marco)
	if tex == null:
		return Rect2()
	var clave: int = tex.get_instance_id()
	var r: Rect2
	if _cache_dibujo.has(clave):
		r = _cache_dibujo[clave]
	else:
		# CON TOPE (19/11): ver TOPE_CACHE en combat_figuras_mapa.gd (las texturas de los bichos vuelven con otro id y lo viejo se quedaba).
		if _cache_dibujo.size() >= TOPE_CACHE_DIBUJO:
			_cache_dibujo.clear()
		r = Rect2(Vector2.ZERO, tex.get_size())   # sin recorte: el lienzo entero
		if tex is AtlasTexture:
			var at: AtlasTexture = tex
			r = Rect2(at.margin.position, at.region.size)
		var usado: Rect2i = SpriteLienzo.caja_pintada(tex)["caja"]
		if usado.size.x > 0 and usado.size.y > 0:
			r = Rect2(r.position + Vector2(usado.position), Vector2(usado.size))
		r.position -= tex.get_size() * 0.5   # relativo al centro del lienzo
		_cache_dibujo[clave] = r
	if not spr.centered:
		r.position += tex.get_size() * 0.5
	r.position += spr.offset
	return r


# Pulsaste una habilidad con huella: a apuntar.
func apuntar(ab: AbilityData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER or not is_instance_valid(_cuerpo):
		return
	_apuntando = ab
	_pillados_vistos = -1
	_andando = false
	_pantalla._ocultar_cajas()
	_mostrar_volver()
	_refrescar_apunte(_raton_en_mundo())


# (10/11, tanda 4) LO QUE LA PROVOCACION DICE de lo que se apunta ahora: "" = vale, o la frase de por que no. Si a quien
# apunta le tiene provocado tu personaje florecido, lo que lance contra enemigos tiene que pillarle a EL (CombatPantalla.
# provocado_bloquea). Lo de los tuyos (curas, apoyos), lo que no toca a nadie y no es de daño (posturas) y el paso solo,
# libres. Los hechizos: los de ataque y los que debilitan.
var _sitio_hechizo: SpellData = null   # el conjuro recitado que se esta colocando (apuntar_sitio)

func _bloqueo_provocacion(ab: AbilityData) -> String:
	var sp: SpellData = _hechizo_apuntado[0] if not _hechizo_apuntado.is_empty() 		else (_sitio_hechizo if _al_elegir_sitio.is_valid() else null)
	return bloqueo_provocado(ab, _quien, sp)


# Lo mismo sin la pantalla de apuntar, con el apunte que haya (el de tu clic, o el sellado que llega por red): la sala lo
# vuelve a mirar al recibir la accion (CombatEspejo). 'sp' = el hechizo, si es uno (su huella y si es de daño).
func bloqueo_provocado(ab: AbilityData, c: Combatant, sp: SpellData = null) -> String:
	if c == null or _pantalla.objetivos.provocador_mio(c) == null:
		return ""
	if sp != null:
		ab = huella_hechizo(sp)
	if ab == null or ab.forma_a_aliados:
		return ""
	var ofensiva: bool = ab.dano_mult > 0.0
	if sp != null:
		ofensiva = sp.tipo == SpellData.TipoEfecto.ATAQUE or sp.tipo == SpellData.TipoEfecto.DEBUFF
		ab = huella_hechizo(sp)
	# sin huella (un golpe a tu objetivo): tu objetivo ya es el (CombatPantalla._objetivo)
	if not usa_huella(ab):
		return ""
	var rep: Array = reparto_habilidad(ab, c).map(func(o): return o["c"])
	if rep.is_empty() and not ofensiva:
		return ""
	if ab.paso and int(plan_paso(ab, c)["modo"]) == Desliz.YA:
		return ""
	return _pantalla.provocado_bloquea(c, rep)


func _avisar_bloqueo() -> void:
	_pillados_vistos = -1
	_refrescar_apunte(_raton_en_mundo())


func esta_apuntando() -> bool:
	return _apuntando != null


func _refrescar_apunte(raton: Vector2) -> void:
	if _apuntando == null or not is_instance_valid(_cuerpo):
		return
	if _eligiendo_retirada:
		_refrescar_retirada(raton)
		return
	var f = forma_de(_apuntando, _quien, raton)
	var arena: ArenaCombate = _arena()
	# EL ESCUDAZO (Guardia rota): su linea, dentro de la huella del tajo.
	var f_esc = forma_escudazo(_apuntando, _quien, raton) if _apuntando.forma_escudo_largo > 0.0 else null
	if arena != null:
		arena.poner_huella(CLAVE_APUNTE, f, _apuntando.forma_nucleo)
		if f_esc != null:
			arena.poner_huella(CLAVE_APUNTE_ESCUDO, f_esc, 0.0, COLOR_ESCUDAZO, "escudazo")
	# Y a los demas: si llevo la pelea la apunto en la lista que reparto; si soy espejo, se la mando.
	_anotar_huella_red(_quien, CLASE_APUNTANDO, f, _apuntando.forma_nucleo)
	_anotar_huella_red(_quien, CLASE_ESCUDAZO, f_esc, 0.0)
	_enviar_mi_huella(f, _apuntando.forma_nucleo, f_esc)
	# MIRA HACIA DONDE APUNTA (lo pidio el usuario), pero solo QUIETO: andando manda la pose de andar
	# (ver _tick_moviendo). Su cuerpo es el de esta maquina, y su cara viaja con el, por el canal del
	# jugador.
	if not _andando:
		_animar(_cuerpo, raton - _cuerpo.global_position, false)
	# Cuantos pilla, en un letrero junto al boton de volver y NO en el registro: el registro viaja a
	# los demas jugadores, y cada movimiento del raton seria una linea en su pantalla.
	apunte = raton
	_hay_apunte = true
	var aliados: Array = aliados_de_huella(_apuntando, _quien) if _apuntando.forma_a_aliados else []
	var n: int = aliados.size() if _apuntando.forma_a_aliados else reparto_habilidad(_apuntando, _quien).size()
	# EL PASO dice en que orden: no es lo mismo pegar e irte que llegar y pegar.
	var modo_paso: int = int(plan_paso(_apuntando, _quien)["modo"]) if _apuntando.paso else -1
	# Andando no se puede soltar (ver _confirmar_apunte): el letrero lo dice. -2 = "estoy andando".
	var visto: int = -2 if _andando else n + (modo_paso + 1) * 1000
	if _apuntando.forma_a_aliados and not aliados.is_empty():
		visto += 100000 * (_pantalla._aliados.find(aliados[0]) + 1)
	var bloqueo: String = _bloqueo_provocacion(_apuntando)
	if bloqueo != "":
		visto += 100000000
	if visto != _pillados_vistos and is_instance_valid(_letrero):
		_pillados_vistos = visto
		var pilla: String = "no alcanza a nadie" if n == 0 else ("alcanza a 1" if n == 1 else "alcanza a %d" % n)
		if _apuntando.forma_a_aliados:
			if _apuntando.objetivo_aliado == AbilityData.Objetivo.ALIADO:
				pilla = "elige a uno de los tuyos" if n == 0 else "a %s" % (aliados[0] as Combatant).nombre
			else:
				pilla = "no llega a ninguno de los tuyos" if n == 0 \
					else ("llega a 1 de los tuyos" if n == 1 else "llega a %d de los tuyos" % n)
		match modo_paso:
			Desliz.TRAS: pilla = "estocada y te apartas"
			Desliz.ANTES: pilla = "te acercas y estocada"
			Desliz.YA: pilla = "solo el paso"
		if bloqueo != "":
			pilla = bloqueo + " 💢"
		_letrero.text = ("%s: párate para lanzarla" % _apuntando.nombre) if _andando \
			else ("%s: %s.  Clic para elegir el sitio" % [_apuntando.nombre, pilla]) if _al_elegir_sitio.is_valid() \
			else "%s: %s.  Clic para lanzarla · clic derecho para volver" % [_apuntando.nombre, pilla]


# EL SEGUNDO CLIC DE ESCABULLIRSE: la huella del golpe se queda donde se confirmo; alrededor, hasta donde llega
# (ab.se_mueve) y un circulito donde acabarias con el raton ahi.
func _refrescar_retirada(raton: Vector2) -> void:
	var arena: ArenaCombate = _arena()
	if arena != null:
		var pies: Vector2 = pies_de(_quien)
		arena.poner_huella(CLAVE_RETIRADA, CombatFormas.circulo(pies, _apuntando.se_mueve), 0.0, COLOR_APUNTE, "mapa")
		var sitio: Vector2 = sitio_escabullirse(_apuntando, _quien, raton) + _bajo_de(_quien)
		arena.poner_huella(CLAVE_RETIRADA_SITIO, CombatFormas.circulo(sitio, radio_pisa(_quien) + 2.0), 0.0,
			COLOR_CARGA, "mapa")
	if is_instance_valid(_letrero):
		_letrero.text = "%s: clic donde te retiras tras los golpes · clic derecho para volver" % _apuntando.nombre


func _confirmar_apunte() -> void:
	# HAY QUE ESTAR QUIETO para lanzarla (lo pidio el usuario): asi el personaje ya se ha girado hacia
	# donde golpea. Andando, el clic no hace nada (el letrero lo avisa).
	if _andando:
		return
	# EL SEGUNDO CLIC DE ESCABULLIRSE: el sitio, y se lanza con el apunte del primero.
	if _eligiendo_retirada:
		var ab_r: AbilityData = _apuntando
		var golpe: Vector2 = apunte
		apunte_mueve = _raton_en_mundo()
		_hay_apunte_mueve = true
		_dejar_de_apuntar()
		apunte = golpe
		_hay_apunte = true
		_pantalla.habilidades._usar_habilidad(ab_r)
		return
	if _al_elegir_sitio.is_valid():
		confirmar_sitio(_raton_en_mundo())
		return
	var ab: AbilityData = _apuntando
	# (03/12) PIE EN EL ESTRIBO (Virote pesado): al moverte cuesta mas; si ya no te llega, no sale.
	if ab.coste_quieto > 0.0 and _hechizo_apuntado.is_empty() and not _al_elegir_sitio.is_valid() \
			and not _quien.has_energy(_quien.coste_hab(ab, 1)):
		_pantalla._set_log("%s se ha movido y ya no le llega la energía para %s." % [_quien.nombre, ab.nombre], "a")
		return
	# LAS DE UNO DE LOS TUYOS (Escolta, Muro) no se lanzan al aire: sin nadie debajo, el clic no hace nada.
	if ab.forma_a_aliados and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO \
			and aliados_de_huella(ab, _quien).is_empty():
		return
	# (10/11) PROVOCADO: lo que lances contra enemigos tiene que pillar a quien te provoco. Si no, no sale (lo dice el letrero).
	apunte = _raton_en_mundo()
	_hay_apunte = true
	if _bloqueo_provocacion(ab) != "":
		_avisar_bloqueo()
		return
	# OTRO DE LOS TUYOS para un conjuro ya recitado (el suyo huyo): al que quede bajo la huella, y se lanza.
	if _reeligiendo != null:
		var otros: Array = aliados_de_huella(ab, _quien)
		if otros.is_empty():
			return
		_reeligiendo = null
		_dejar_de_apuntar()
		_pantalla.magia._disparar_hechizo(otros[0])
		return
	# UN HECHIZO: el sitio se queda sellado con el conjuro y se empieza a recitar.
	if not _hechizo_apuntado.is_empty():
		var hz: Array = _hechizo_apuntado
		var aliado_hz = hz[1]
		# A UNO DE LOS TUYOS (el Vendaje): sin nadie debajo el clic no hace nada; con alguien, va a ese.
		if ab.forma_a_aliados and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
			var bajo: Array = aliados_de_huella(ab, _quien)
			if bajo.is_empty():
				return
			aliado_hz = bajo[0]
		_hechizo_apuntado = []
		_dejar_de_apuntar()
		_pantalla.magia._elegir_hechizo(hz[0], aliado_hz, _raton_en_mundo())
		return
	# ESCABULLIRSE: el golpe ya esta elegido (se queda pintado); falta el sitio adonde retirarse (segundo clic).
	if ab.se_mueve > 0.0:
		apunte = _raton_en_mundo()
		_hay_apunte = true
		_eligiendo_retirada = true
		_refrescar_retirada(apunte)
		return
	_dejar_de_apuntar()
	apunte = _raton_en_mundo()
	_hay_apunte = true
	_pantalla.habilidades._usar_habilidad(ab)


func _cancelar_apunte() -> void:
	if _reeligiendo != null or _al_elegir_sitio.is_valid():
		return   # el conjuro ya esta en marcha: hay que elegir (no hay menu al que volver)
	# En el segundo clic de Escabullirse, el derecho vuelve al primero (a elegir el golpe), no al menu.
	if _eligiendo_retirada:
		_quitar_retirada()
		_refrescar_apunte(_raton_en_mundo())
		return
	var era_hechizo: bool = not _hechizo_apuntado.is_empty()
	_hechizo_apuntado = []
	_dejar_de_apuntar()
	if era_hechizo:
		_pantalla.magia._accion_magia()   # de vuelta al menu de magia
	else:
		_pantalla.habilidades._accion_habilidad()   # de vuelta al menu de habilidades


# Quita lo pintado del segundo clic de Escabullirse (no el sitio ya elegido: ese viaja con la accion).
func _quitar_retirada() -> void:
	_eligiendo_retirada = false
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_huella(CLAVE_RETIRADA)
		arena.quitar_huella(CLAVE_RETIRADA_SITIO)


func _dejar_de_apuntar() -> void:
	if _apuntando != null and _quien != null:
		_anotar_huella_red(_quien, CLASE_APUNTANDO, null, 0.0)
		_anotar_huella_red(_quien, CLASE_ESCUDAZO, null, 0.0)
		_enviar_mi_huella(null, 0.0)
	_apuntando = null
	_quitar_retirada()
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_huella(CLAVE_APUNTE)
		arena.quitar_huella(CLAVE_APUNTE_ESCUDO)
	if is_instance_valid(_boton_volver):
		_boton_volver.queue_free()
	_boton_volver = null
	if is_instance_valid(_letrero):
		_letrero.queue_free()
	_letrero = null


# Lo llama la pantalla desde su _input, ANTES que nada. true = el evento era del apuntado.
func input_apuntando(event: InputEvent) -> bool:
	if _apuntando == null:
		return false
	if event is InputEventMouseMotion:
		_refrescar_apunte(_raton_en_mundo())
		return false   # el movimiento no se come: la ficha del que tienes debajo sigue funcionando
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		# Un clic sobre un BOTON (el de volver) es del boton, no del suelo.
		var bajo: Control = _pantalla.get_viewport().gui_get_hovered_control()
		if bajo is BaseButton:
			return false
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_confirmar_apunte()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_cancelar_apunte()
			return true
	if event.is_action_pressed(&"cancelar"):
		_cancelar_apunte()
		return true
	return false


# El boton de volver: en tactil no hay clic derecho. UI provisional, como la pregunta de huir.
var _boton_volver: Button = null
var _letrero: Label = null

func _mostrar_volver() -> void:
	if is_instance_valid(_boton_volver):
		return
	_boton_volver = Button.new()
	_boton_volver.text = "↩ Volver"
	_boton_volver.focus_mode = Control.FOCUS_NONE
	_boton_volver.pressed.connect(_cancelar_apunte)
	_pantalla.add_child(_boton_volver)
	var util: Rect2 = Game.arena_mapa._rect_util_tactico()
	_boton_volver.position = Vector2(util.get_center().x - 60.0, util.end.y - 56.0)
	_boton_volver.custom_minimum_size = Vector2(120, 44)
	_letrero = Label.new()
	_letrero.add_theme_font_size_override("font_size", 18)
	_letrero.add_theme_color_override("font_outline_color", Color.BLACK)
	_letrero.add_theme_constant_override("outline_size", 6)
	_letrero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letrero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letrero.size = Vector2(util.size.x, 28)
	_letrero.position = Vector2(util.position.x, util.end.y - 88.0)
	_pantalla.add_child(_letrero)


# Donde esta el raton EN EL MUNDO: la pantalla va en una capa aparte, pero el suelo lo pinta la
# camara, asi que se deshace su transformacion.
# SOLO HERRAMIENTAS (tools/simulador_peleas.gd, 19/11): el piloto automatico apunta aqui en vez de con el raton, y el resto
# del apuntado va por su camino de siempre. En el juego es siempre null.
var raton_simulado = null

func _raton_en_mundo() -> Vector2:
	if raton_simulado != null:
		return raton_simulado
	var vp: Viewport = _pantalla.get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()


# EN EL ESPEJO, al contestar una habilidad: el punto al que apunte. [] si no hay.
# Con el segundo clic de Escabullirse, cuatro: el golpe y el sitio adonde se retira.
func apunte_para_red() -> Array:
	if not _hay_apunte:
		return []
	return [apunte.x, apunte.y, apunte_mueve.x, apunte_mueve.y] if _hay_apunte_mueve else [apunte.x, apunte.y]


# EN QUIEN LLEVA LA PELEA: el punto sellado con la habilidad de otro humano. No se valida contra
# nada: la huella se rehace aqui con SU posicion sellada y SU alcance, asi que un punto lejisimos
# solo pone el centro en la punta de su arma, que es lo mas lejos que puede caer.
func anotar_apunte(p: Array) -> void:
	_hay_apunte = p.size() >= 2
	apunte = Vector2(float(p[0]), float(p[1])) if _hay_apunte else Vector2.ZERO
	_hay_apunte_mueve = p.size() >= 4
	apunte_mueve = Vector2(float(p[2]), float(p[3])) if _hay_apunte_mueve else Vector2.ZERO


# LAS CARGAS: el sitio se elige al EMPEZAR a cargar y se queda (combatiente -> [ab, punto]). Mientras
# carga, su huella se queda pintada en el suelo: es el aviso, y lo que deja salir de ella andando.
# Vive en quien lleva la pelea, que es quien suelta la carga (ver _begin_player_turn).
var _cargas: Dictionary = {}

func guardar_carga(c: Combatant, ab: AbilityData) -> void:
	if c == null or not _hay_apunte:
		return
	# (24/11) y el sitio de Escabullirse, si lo eligio: Desaparecer se prepara y sale al volver a la barra.
	_cargas[c] = [ab, apunte, apunte_mueve if _hay_apunte_mueve else null]
	var f = forma_de(ab, c, apunte)
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.poner_huella(c, f, ab.forma_nucleo, COLOR_CARGA, "mapa")
	_anotar_huella_red(c, CLASE_CARGA, f, ab.forma_nucleo)
	# Y se queda con el arma en alto mientras carga (ver _animar).
	var cu: Node2D = cuerpo_de(c)
	if cu != null:
		_animar(cu, _mirada_de(cu), false)


func tiene_carga(c: Combatant) -> bool:
	return _cargas.has(c)


# Pone el sitio guardado como el apunte de la accion y borra la huella: lo que queda es soltarla.
func recuperar_carga(c: Combatant) -> void:
	var d: Array = _cargas.get(c, [])
	_cargas.erase(c)
	_anotar_huella_red(c, CLASE_CARGA, null, 0.0)
	_anotar_huella_red(c, CLASE_PISOTON, null, 0.0)
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_huella(c)
		arena.quitar_huella(_clave_pisoton(c))
	if d.size() >= 2:
		apunte = d[1]
		_hay_apunte = true
	_hay_apunte_mueve = d.size() >= 3 and d[2] is Vector2   # (las de los enemigos llevan ahi su forma)
	if _hay_apunte_mueve:
		apunte_mueve = d[2]


# Si le interrumpen la carga (aturdido) o cae, la huella se va con ella.
func olvidar_carga(c: Combatant) -> void:
	_presas_carga.erase(c)
	if not _cargas.has(c):
		return
	_cargas.erase(c)
	_anotar_huella_red(c, CLASE_CARGA, null, 0.0)
	_anotar_huella_red(c, CLASE_PISOTON, null, 0.0)
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_huella(c)
		arena.quitar_huella(_clave_pisoton(c))


# ------------------------------------------------------------
#  LAS HABILIDADES DEL ENEMIGO EN EL MAPA (28/09, empezando por los slimes)
# ------------------------------------------------------------
# Con su forma en la ficha (forma/forma_apunte, como las tuyas) el enemigo APUNTA: busca el sitio o la
# direccion que pilla a MAS de los tuyos a la vez (lo pidio el usuario: "el reventon es el slime
# hinchandose y saltando sobre los personajes: intentara caer sobre varios"). Las CARGADAS eligen el sitio
# al empezar y su huella se queda ROJA en el suelo toda la carga: al soltar cae ahi, y el que se haya
# salido se ha librado. Todo esto corre solo en quien lleva la pelea (la IA es suya); a los espejos les
# llegan la huella de la carga (por el paquete de huellas) y los golpes (por los impactos).

# EL MEJOR SITIO: {punto, n, valor}. Prueba a apuntar a cada uno de los tuyos, al punto medio de cada pareja
# y al centro de todos (lo que importa en un circulo es donde cae), y se queda con el que mas pilla, pesando
# cada uno por lo que le entra (el nucleo cuenta entero, el anillo menos). A igualdad, el que pilla a su
# PRESA ('preferido', el que eligio el sorteo por aggro), y si no el primero: el mismo en todas las maquinas.
# n = 0: desde aqui no pilla a nadie.
func mejor_apunte(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> Dictionary:
	var vivos: Array = _pantalla._aliados_vivos()
	var pies: Vector2 = pies_de(e)
	var puntos: Array = []
	for a in vivos:
		puntos.append(bulto_de(a).get_center())
	var cae_en_un_sitio: bool = int(ab.forma) in [CombatFormas.Tipo.CIRCULO, CombatFormas.Tipo.PUNTO] \
		and int(ab.forma_apunte) != CombatFormas.Apunte.ALREDEDOR
	if cae_en_un_sitio and vivos.size() > 1:
		var suma := Vector2.ZERO
		for i in puntos.size():
			suma += puntos[i]
			for j in range(i + 1, puntos.size()):
				puntos.append(((puntos[i] as Vector2) + (puntos[j] as Vector2)) * 0.5)
		if vivos.size() > 2:
			puntos.append(suma / float(vivos.size()))
	# SIN NADIE A TIRO, hacia quien iba a por el (o el mas cercano de los tuyos), lo mas lejos que llegue: la forma se
	# recorta a su alcance. Antes era un pixel a la derecha de sus pies y el Reventon que no pillaba a nadie botaba en el
	# sitio (29/10, el jefe: "debe saltar igual y llegar a su sitio").
	var hacia: Vector2 = pies + Vector2.RIGHT
	if preferido != null and preferido.is_alive() and cuerpo_de(preferido) != null:
		hacia = bulto_de(preferido).get_center()
	elif not puntos.is_empty():
		hacia = puntos[0]
		for i in vivos.size():
			if (puntos[i] as Vector2).distance_squared_to(pies) < hacia.distance_squared_to(pies):
				hacia = puntos[i]
	var mejor: Dictionary = {"punto": hacia, "n": 0, "valor": 0.0}
	for p in puntos:
		var rep: Array = _reparto_en(ab, e, forma_de(ab, e, p))
		if rep.is_empty():
			continue
		var valor: float = 0.0
		for d in rep:
			valor += float(d["escala"])
			if d["c"] == preferido:
				valor += 0.001
		if valor > float(mejor["valor"]) + 0.0001:
			mejor = {"punto": p, "n": rep.size(), "valor": valor}
	return mejor


# ¿Puede usar 'ab' en el mapa este turno? Con huella, si desde aqui pilla a alguien; sin huella, si tiene a
# quien pegar ('obj', ya filtrado por alcance) o si es de las que solo se echa encima (la Ignicion).
func sirve_en_mapa(e: Combatant, ab: AbilityData, obj: Combatant) -> bool:
	# (06/10, el abisal) LA CONSTELACION, si tiene estrellas y algun rayo pilla a alguien; LA MIRADA, siempre (no falla).
	if ab.constelacion:
		return constelacion_pilla(e, ab)
	if ab.mirada:
		return not _pantalla._aliados_vivos().is_empty()
	# (07/10) EL DECRETO del Rey tirano: no hace falta tener a nadie a tiro (es una orden).
	if ab.decreto_turnos > 0:
		return not _pantalla._aliados_vivos().is_empty()
	if usa_huella(ab):
		return int(mejor_apunte(e, ab, obj)["n"]) > 0
	return obj != null or solo_a_si_mismo(ab)


static func solo_a_si_mismo(ab: AbilityData) -> bool:
	if ab == null or ab.dano_mult > 0.0 or ab.invoca_cantidad > 0:
		return false
	for a in ab.efectos:
		if a.en_objetivo:
			return false
	return true


# LA HUELLA CON LA QUE SUELTA 'ab': la de su carga si la estaba cargando (fija, se borra del suelo al soltar)
# y si no la mejor desde donde esta. Se gira hacia ella.
var ultima_forma_enemigo = null

func forma_para_soltar(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> RefCounted:
	var f = null
	var d: Array = _cargas.get(e, [])
	var presa = _presas_carga.get(e)
	if presa != null and d.size() >= 1 and d[0] == ab:
		# EL ENSARTE sale hacia donde este su presa AHORA (si sigue en pie; si no, a lo mejor que tenga).
		olvidar_carga(e)
		var hacia: Vector2 = bulto_de(presa).get_center() if (presa as Combatant).is_alive() \
			else mejor_apunte(e, ab, preferido)["punto"]
		f = forma_de(ab, e, hacia)
	elif d.size() >= 3 and d[0] == ab and d[2] != null:
		f = d[2]
		olvidar_carga(e)
	else:
		f = forma_de(ab, e, mejor_apunte(e, ab, preferido)["punto"])
	ultima_forma_enemigo = f
	_encarar(e, f.centro_util())
	return f


# A quien le cae y con cuanto: [{c, escala}], el primero el principal (el mas cercano al centro).
func reparto_enemigo(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> Array:
	return _reparto_en(ab, e, forma_para_soltar(e, ab, preferido))


# LO QUE MUEVE AL ENEMIGO su habilidad, con la huella que acaba de soltar (forma_para_soltar):
#   salta   el Reventon, el Aplastamiento: por el aire hasta el centro del circulo (sin caer encima de nadie)
#   carga   el Placaje, la Presion: embiste por su linea hasta pegarse al primero que pilla (sin nadie, al final)
# Lo decide quien lleva la pelea y sale con el gesto, como el paso del estoque (pedir_desliz).
const T_SALTO_BICHO := 0.4
const ALTO_SALTO_BICHO := 26.0
const T_EMBESTIDA_BICHO := 0.2
var _por_la_espalda: Dictionary = {}   # Combatant (el que salta a la espalda) -> su presa, si cayo detras de ella

# ¿'e' le pega a 't' POR LA ESPALDA con su ultimo salto? (AbilityData.extra_espalda)
# (01/12) Al que esta DERRIBADO (boca abajo en el suelo) todo le entra por la espalda.
func por_la_espalda(e: Combatant, t: Combatant) -> bool:
	return _por_la_espalda.get(e) == t or (t != null and t.has_status(StatusEffects.Id.DERRIBADO))

# (09/11) ¿El PASO de tu personaje florecido le pone a 'obj' a tiro de su arma? Con arco desde donde esta (dispara y luego
# salta); cuerpo a cuerpo, contando lo que da el paso (forma_rango).
func paso_llega(e: Combatant, ab: AbilityData, obj: Combatant) -> bool:
	if obj == null or not obj.is_alive() or cuerpo_de(e) == null:
		return false
	var r: Rect2 = bulto_de(obj)
	var p: Vector2 = pies_de(e)
	var cerca := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	var hueco: float = p.distance_to(cerca) - radio_pisa(e)
	return hueco <= alcance_de(e) + (0.0 if e.a_distancia else ab.forma_rango)


func mover_enemigo(e: Combatant, ab: AbilityData, lista: Array, golpes: int) -> void:
	var f = ultima_forma_enemigo
	if f == null or cuerpo_de(e) == null or _pantalla._espejo:
		return
	var hasta: Vector2 = pos_de(e)
	var dur: float = T_EMBESTIDA_BICHO
	var arco: float = 0.0
	_por_la_espalda.erase(e)
	var modo_paso: int = -1
	# (09/11) TU PERSONAJE FLORECIDO usa estas mismas: el Oportunista (salto_espalda sin 'salta') salta como el Mordisco a
	# traicion, y la Danza de acero (avance) cruza su linea como la que recorre.
	if ab.salta or ab.salto_espalda:
		hasta = _sitio_libre_hacia(e, f.centro)
		# A LA ESPALDA (30/10, el Mordisco a traicion): cae detras de su presa, del otro lado de donde venia.
		if ab.salto_espalda and not lista.is_empty():
			var presa: Combatant = lista[0]["c"]
			var p = sitio_a_la_espalda(e, presa, e)
			if p != null:
				var de_donde: Vector2 = (pies_de(presa) - pies_de(e)).normalized()
				hasta = p
				# Por la espalda de verdad si ha caido en la mitad de atras (sin sitio detras, el abanico le abre a un lado).
				if ((p as Vector2) + _bajo_de(e) - pies_de(presa)).normalized().dot(de_donde) > 0.5:
					_por_la_espalda[e] = presa
		dur = T_SALTO_BICHO
		arco = ALTO_SALTO_BICHO * clampf(radio_pisa(e) / 10.0, 1.0, 2.5)   # el Rey salta mas alto
	elif ab.paso:
		# (09/11) EL PASO de tu personaje florecido: el Paso ligero le planta junto a su presa y le pega; el Salto atras
		# (arco, ballesta) dispara y despues salta hacia atras, lejos de ella, lo que deje su rango.
		if lista.is_empty():
			return
		var presa_p: Combatant = lista[0]["c"]
		var hacia_p: Vector2 = pies_de(presa_p) - pies_de(e)
		var dir_p: Vector2 = hacia_p.normalized() if hacia_p.length() > 0.5 else Vector2.DOWN
		if e.a_distancia:
			hasta = _sitio_libre_hacia(e, pies_de(e) - dir_p * maxf(ab.forma_rango, 20.0))
			modo_paso = Desliz.TRAS
		else:
			# lo justo para quedar pegado a ella, sin pasar de lo que da el paso
			var avanza: float = clampf(hacia_p.length() - radio_pisa(presa_p) - radio_pisa(e) - 4.0, 0.0, ab.forma_rango)
			hasta = _sitio_libre_hacia(e, pies_de(e) + dir_p * avanza)
	elif (ab.carga or ab.recorre or ab.avance) and f.tipo == CombatFormas.Tipo.LINEA:
		# LAS EMBESTIDAS RECORREN SU LINEA ENTERA (10/10, el jefe: "se desplazara de todas formas aunque no haya nadie
		# dentro"): con el frente hasta el final de la raya (la linea sale del borde de su cuerpo: sus pies + el largo),
		# sin acabar encima de nadie. A los que cruza les llega el golpe cuando su frente les pasa (SueloRoto.V_EMBESTIDA).
		var fin: Vector2 = pies_de(e) + f.dir * f.largo if ab.carga else f.origen + f.dir * f.largo
		# El primero que se cruza (el mas cercano a sus pies).
		var v: Combatant = null
		for d in lista:
			if v == null or pies_de(d["c"]).distance_squared_to(f.origen) < pies_de(v).distance_squared_to(f.origen):
				v = d["c"]
		# Solo se para en alguien la de UN objetivo (forma_solo_primero: el Ensarte de la segadora, la Yugular del rey rata;
		# "las de enemigos pequeños si que se pueden quedar para 1 objetivo").
		if v != null and ab.forma_solo_primero and not ab.atraviesa and not ab.recorre and not ab.avance:
			# EL ENSARTE se para con la CABEZA delante de su presa, no con los pies: la segadora es larga y con su
			# radio de pisada acababa con los brazos encima de ella (30/09). Su frente real, como los conos.
			if _marcado(e):
				# CON LOS CUERPOS MARCADOS (09/10): se para cuando SU caja toca la de su presa (los dos bordes en esa direccion).
				var mio: float = _hasta_el_borde(pies_de(e), f.dir, bulto_de(e))
				var suyo: float = _hasta_el_borde(pies_de(v), -f.dir, bulto_de(v))
				fin = pies_de(v) - f.dir * (suyo + mio + 2.0)
			else:
				var delante: float = radio_pisa(e)
				if ab.carga_persigue:
					delante = maxf(delante, frente_dibujo(cuerpo_de(e), pies_de(e), f.dir))
				fin = pies_de(v) - f.dir * (maxf(radio_pisa(v), 8.0) + delante)
		# LA QUE RECORRE (la Oleada de patas): hasta el final, a lo que tarda en cruzar (InsectoAire.T_OLEADA).
		if ab.recorre:
			dur = InsectoAire.T_OLEADA
		# Los que cruza y aparta de su raya no le paran: para cuando llega al final ya no estan ahi.
		var apartados: Array = []
		if ab.carga and ab.aparta_lados > 0.0 and not ab.forma_solo_primero:
			for d2 in lista:
				var o: Combatant = d2["c"]
				# (al que no se le puede mover, si: el imparable, el enraizado, y el que tiene pared a los dos lados)
				if not o.imparable and not o.enraizado() and not o.enroscado() 						and _cabe_apartado(o, _apartado_de(o, e, ab.aparta_lados, true)):
					apartados.append(o)
		hasta = _sitio_libre_hacia(e, fin, apartados)
		# LA EMBESTIDA va a SueloRoto.V_EMBESTIDA, pareja, y arranca cuando pega (Desliz.EMBISTE).
		if ab.carga:
			dur = maxf(hasta.distance_to(pos_de(e)) / SueloRoto.V_EMBESTIDA, SueloRoto.T_EMBESTIDA_MIN)
	else:
		return
	# El salto se ve aunque caiga casi en el sitio (los tuyos le tapan el hueco): bota en el aire.
	if hasta.distance_to(pos_de(e)) < 2.0 and not (ab.salta or ab.salto_espalda):
		return
	var desde: Vector2 = pos_de(e)
	pedir_desliz(e, hasta, modo_paso if modo_paso >= 0 else (Desliz.EMBISTE if ab.carga and not ab.salta else Desliz.ANTES),
		maxi(1, golpes), dur, arco)
	# PICA Y SE VA (el Picado del chillon, 30/09): acabados los golpes, de otro salto a donde estaba.
	if ab.vuelve:
		pedir_desliz(e, desde, Desliz.TRAS, maxi(1, golpes), dur, arco)


# EMPIEZA A CARGAR: elige el sitio YA y lo deja pintado en ROJO hasta que suelte.
func guardar_carga_enemigo(e: Combatant, ab: AbilityData, preferido: Combatant = null) -> void:
	# LA QUE PERSIGUE (el Ensarte): no hay sitio fijo, hay PRESA. Se le marca a ella y la marca la sigue.
	if ab.carga_persigue:
		var presa: Combatant = _presa_ensarte(e, ab)
		if presa != null:
			_presas_carga[e] = presa
			_cargas[e] = [ab, pies_de(presa), null]
			_marcar_presa(e, presa)
			_encarar(e, pies_de(presa))
			return
	var f = forma_de(ab, e, mejor_apunte(e, ab, preferido)["punto"])
	_cargas[e] = [ab, f.centro, f]
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.poner_huella(e, f, ab.forma_nucleo, COLOR_ENEMIGO, "enemigos")
	_anotar_huella_red(e, CLASE_CARGA, f, ab.forma_nucleo)
	var pis = pisoton_de(ab, f)
	if pis != null:
		if arena != null:
			arena.poner_huella(_clave_pisoton(e), pis, 0.0, COLOR_ENEMIGO, "enemigos")
		_anotar_huella_red(e, CLASE_PISOTON, pis, 0.0)
	_encarar(e, f.centro_util())


# Se gira hacia donde va a soltar, y se lo cuenta al dueño del bicho si es de otra maquina.
# SE GIRA A MIRAR HACIA 'dir' justo antes de su gesto (12/10, ver combat_figuras._on_gesto_iniciado). En CADA maquina,
# con la direccion que saca su propio CombatFX: no hace falta mandar nada por red. Sin direccion (gestos sin victima,
# como un grito al aire), no se toca.
func encarar_hacia(c: Combatant, dir: Vector2) -> void:
	if c == null or dir.length() < 0.5:
		return
	var cu: Node2D = cuerpo_de(c)
	if cu == null or cu.has_meta(MARCA_CAIDO):
		return
	_animar(cu, dir, false)


func _encarar(e: Combatant, p: Vector2) -> void:
	var cu: Node2D = cuerpo_de(e)
	if cu == null or p.distance_squared_to(cu.global_position) < 1.0:
		return
	_animar(cu, p - cu.global_position, false)


# DE DONDE SALE lo que un enemigo lanza a un CIRCULO (la Telaraña vuela desde la araña): el circulo no guarda su origen
# y por red solo viaja el centro, asi que en su 'ancho' (que el circulo no usa) va lo lejos que esta de el, hacia atras
# por su 'dir' (como los hechizos, forma_hechizo). Solo para los efectos que lo leen (InsectoAire).
func desde_quien_lanza(e: Combatant, f) -> void:
	if f != null and f.tipo == CombatFormas.Tipo.CIRCULO:
		f.ancho = roundf(pies_de(e).distance_to(f.centro) * 16.0) / 16.0


# ------------------------------------------------------------
#  LA CARGA QUE PERSIGUE (29/09, el Ensarte de la segadora)
# ------------------------------------------------------------
# Una linea fina con la huella fija solo le daria a quien estuviera cargando tambien (lo vio el usuario), asi que
# esta marca a UNA PRESA y sale hacia donde este al soltar. La presa nunca es el de mas aggro si hay otro ("que
# evite siempre el que mas agro genere": va a por los blandos). La marca es un circulo rojo a sus pies que la
# sigue; viaja como la huella de su carga.
var _presas_carga: Dictionary = {}   # Combatant (quien carga) -> Combatant (su presa)

func _presa_ensarte(e: Combatant, ab: AbilityData) -> Combatant:
	var candidatos: Array = _pantalla._aliados_vivos().duplicate()
	if candidatos.is_empty():
		return null
	if candidatos.size() > 1:
		var tanque: Combatant = null
		var peso_max: float = -INF
		for c in candidatos:
			var p: float = _pantalla.objetivos._peso_aggro(c, e)
			if p > peso_max + 0.0001:
				peso_max = p
				tanque = c
		candidatos.erase(tanque)
	# Mejor uno al que llegue desde aqui; si no llega a ninguno, cualquiera (cargando no se anda, pero la presa
	# puede acercarse sola).
	var a_tiro: Array = candidatos.filter(func(c): return hueco_entre(e, c) <= ab.forma_radio)
	if not a_tiro.is_empty():
		candidatos = a_tiro
	return candidatos[randi() % candidatos.size()]


func _forma_marca(presa: Combatant) -> RefCounted:
	return CombatFormas.circulo(pies_de(presa), maxf(radio_pisa(presa), 10.0) + 4.0)


func _marcar_presa(e: Combatant, presa: Combatant) -> void:
	var f = _forma_marca(presa)
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.poner_huella(e, f, 0.0, COLOR_ENEMIGO, "enemigos")
	_anotar_huella_red(e, CLASE_CARGA, f, 0.0)
	var d: Array = _cargas.get(e, [])
	if d.size() >= 2:
		d[1] = pies_de(presa)


# Cada fotograma en quien lleva la pelea: la marca sigue a su presa; si cae, se busca otra.
func _tick_presas_carga() -> void:
	if _pantalla._espejo:
		return
	for e in _presas_carga.keys():
		var presa: Combatant = _presas_carga[e]
		var d: Array = _cargas.get(e, [])
		if not (e as Combatant).is_alive() or d.is_empty():
			continue
		if not presa.is_alive():
			presa = _presa_ensarte(e, d[0])
			if presa == null:
				continue
			_presas_carga[e] = presa
		elif d.size() >= 2 and (d[1] as Vector2).distance_squared_to(pies_de(presa)) < 1.0:
			continue
		_marcar_presa(e, presa)
		# Y SE GIRA CON ELLA: clavada, pero sin quitarle el ojo de encima (30/09).
		_encarar(e, pies_de(presa))


# ------------------------------------------------------------
#  EL ENROSQUE (29/09, el ciempies; decisiones del usuario)
# ------------------------------------------------------------
# Si el Enrosque entra, el ciempies se queda enroscado en su presa y los dos llevan el estado Enroscado: clavados
# en el sitio (radio_de, pedir_desliz). Mientras dure:
#   - el ciempies no ataca a nadie mas ni se suelta solo: cada turno suyo le aprieta (el daño de un basico que no
#     se esquiva, CombatEnemigos._enemy_apretar);
#   - la presa solo puede pasar, y al pasar tiene PROB_SOLTARSE de soltarse (forcejear);
#   - lo sueltan los DEMAS: aturdiendole o haciendole SUELTA_POR_DANO de su vida maxima desde que enrosco.
# Todo en quien lleva la pelea; el estado viaja a los espejos como puerta (Combatant.PUERTA_ENROSCADO).
const PROB_SOLTARSE := 0.3
const SUELTA_POR_DANO := 0.35
var _enroscados: Dictionary = {}   # Combatant (el que enrosca) -> {"presas": [{"c", "cabeza"}], "hp": vida al enroscar, "turnos"}

# (05/11, los mutantes) Cada presa va con UNA cabeza: 0 la A, 1 la B. El ciempies normal y el Bicefalo tienen una sola
# presa (con la A); el Nudo carmesi, si hay otro pegado a la primera (enrosque_pegados_radio), tambien con la B.
func empezar_enrosque(e: Combatant, presa: Combatant) -> bool:
	if _pantalla._espejo or e == null or presa == null or not e.is_alive() or not presa.is_alive() \
			or _enroscados.has(e) or presa.enroscado():
		return false
	_enroscados[e] = {"presas": [{"c": presa, "cabeza": 0}], "hp": e.current_hp, "turnos": 0}
	e.apply_status(StatusEffects.Id.ENROSCADO)
	presa.apply_status(StatusEffects.Id.ENROSCADO)
	if e.enrosque_pegados_radio > 0.0:
		var otro: Combatant = _pegado_a(presa, e.enrosque_pegados_radio)
		if otro != null:
			_enroscados[e]["presas"].append({"c": otro, "cabeza": 1})
			otro.apply_status(StatusEffects.Id.ENROSCADO)
	return true


# El de los tuyos mas cercano a 'presa', a 'radio' px como mucho y sin enroscar.
func _pegado_a(presa: Combatant, radio: float) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = radio * radio
	for c in _pantalla._aliados:
		if c == presa or not (c as Combatant).is_alive() or (c as Combatant).enroscado() or cuerpo_de(c) == null:
			continue
		var d: float = pos_de(c).distance_squared_to(pos_de(presa))
		if d <= mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# A quien tiene enroscado 'e' (null = a nadie). Con dos, la primera.
func enrosque_de(e: Combatant) -> Combatant:
	var d = _enroscados.get(e)
	return d["presas"][0]["c"] if d != null and not (d["presas"] as Array).is_empty() else null


# Todas sus presas.
func presas_de(e: Combatant) -> Array:
	var d = _enroscados.get(e)
	return [] if d == null else (d["presas"] as Array).map(func(p): return p["c"])


# APRIETA MAS (el Nudo carmesi): un turno mas apretando.
func contar_apreton(e: Combatant) -> void:
	var d = _enroscados.get(e)
	if d != null:
		d["turnos"] = int(d["turnos"]) + 1


func mult_apreton(e: Combatant) -> float:
	var d = _enroscados.get(e)
	if d == null or e.aprieta_por_turno <= 0.0:
		return 1.0
	return 1.0 + minf(e.aprieta_por_turno * maxi(int(d["turnos"]) - 1, 0), e.aprieta_max)


# A QUIEN LLEGA LA CABEZA LIBRE: el mas cercano de los tuyos que no sea su presa (desde su presa: de ahi sale lo libre).
func a_tiro_de_la_libre(e: Combatant) -> Combatant:
	var presa: Combatant = enrosque_de(e)
	if presa == null:
		return null
	var mejor: Combatant = null
	var mejor_d: float = e.cabeza_libre_radio * e.cabeza_libre_radio
	for c in _pantalla._aliados:
		if c == presa or not (c as Combatant).is_alive() or cuerpo_de(c) == null:
			continue
		var d: float = pos_de(c).distance_squared_to(pos_de(presa))
		if d <= mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# Lo suelta: 'solo' = solo a esa presa (el Nudo con dos); si no le queda ninguna, tambien pierde el estado el.
func soltar_enrosque(e: Combatant, motivo: String, solo: Combatant = null) -> void:
	var d = _enroscados.get(e)
	if d == null:
		return
	var quedan: Array = []
	for p in d["presas"]:
		if solo != null and p["c"] != solo:
			quedan.append(p)
		else:
			(p["c"] as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
	d["presas"] = quedan
	if quedan.is_empty():
		_enroscados.erase(e)
		e.quitar_estado(StatusEffects.Id.ENROSCADO)
	if motivo != "":
		_pantalla._set_log(motivo)
	_pantalla._update_hp()


# LA PRESA PASA: forcejea, y con PROB_SOLTARSE se suelta. Devuelve la linea del log.
func forcejear(c: Combatant) -> String:
	for e in _enroscados.keys():
		if not presas_de(e).has(c):
			continue
		_temblar_presa(c)   # forcejea
		if randf() < PROB_SOLTARSE:
			soltar_enrosque(e, "", c)
			return "💪 %s forcejea y se suelta de %s." % [c.nombre, _pantalla._etq(e)]
		return "%s forcejea, pero %s no le suelta. 🐛" % [c.nombre, _pantalla._etq(e)]
	return "%s pasa el turno. ⏳" % c.nombre


# DOS MENTES SE VE (05/11): el aviso viaja como el de INMUNE y su peso dice cual es, asi sale en todas las pantallas sin
# gastar un estilo nuevo: 1 INMUNE, 0,5 el set que para el aturdimiento, 0,25 una cabeza dormida.
func _tick_avisos_mentes() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._aliados + _pantalla._enemies:
		if (c as Combatant).aviso_mentes == 0:
			continue
		var peso: float = 0.5 if (c as Combatant).aviso_mentes == 1 else 0.25
		(c as Combatant).aviso_mentes = 0
		if (c as Combatant).is_alive():
			_pantalla.efectos._fx_golpe(c, c, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.AVISO_INMUNE, peso, true)


# LAS REACCIONES ELEMENTALES (12/11, CombatReacciones): el rotulo encima y su efecto. El peso dice cual.
#   CONGELA   el destello helado del slime de escarcha a sus pies (el hielo le sube por las piernas)
#   ROMPE     el bloque salta en esquirlas de hielo
#   ESQUIRLAS lo mismo, y cada pegado recibe la suya (ESQUIRLA, sin rotulo: su numero ya lo dice)
#   el resto  solo el rotulo: lo que se ve ya lo pinta su estado (el mojado que chorrea) o el empujon.
func _dibujo_reaccion(ev: Dictionary, arena: ArenaCombate, a: Combatant, v: Combatant, caja_a: Rect2, semilla: int,
		vuelo: float, ritmo: float) -> void:
	var r: int = CombatReacciones.de_peso(float(ev.get("peso", 0.0)))
	match r:
		CombatReacciones.Reaccion.CONGELA:
			ProfundoAire.sobre_cuerpo(arena, ProfundoAire.Modo.HELADA, caja_a, bulto_de(v), pies_de(v), semilla, vuelo, ritmo)
		CombatReacciones.Reaccion.ROMPE, CombatReacciones.Reaccion.ESQUIRLAS:
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, Rect2(), bulto_de(v), pies_de(v), semilla, vuelo, ritmo,
				PasivaAire.ESQUIRLAS_HIELO)
		CombatReacciones.Reaccion.ESQUIRLA:
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, caja_a, bulto_de(v), pies_de(v), semilla, vuelo, ritmo,
				PasivaAire.ESQUIRLAS_HIELO)
			return
	var txt_r: String = CombatReacciones.texto_rotulo(float(ev.get("peso", 0.0)))
	if _pantalla._fx != null and txt_r != "":
		_pantalla._fx.texto_sobre(ev["bv"], txt_r,
			CombatReacciones.color_rotulo(float(ev.get("peso", 0.0))), 15)


func _texto_aviso_inmune(ev: Dictionary) -> String:
	var peso: float = float(ev.get("peso", 1.0))
	if peso < 0.4:
		return "¡UNA CABEZA!"
	return "¡DOS MENTES!" if peso < 0.75 else "INMUNE"


# Cada fotograma en quien lleva la pelea: lo que suelta al ciempies sin que sea su turno.
func _tick_enroscados() -> void:
	if _pantalla._espejo:
		return
	for e in _enroscados.keys():
		var d: Dictionary = _enroscados[e]
		if not (e as Combatant).is_alive():
			soltar_enrosque(e, "")
			continue
		if (e as Combatant).aturdido():
			soltar_enrosque(e, "💫 %s, aturdido, suelta a su presa." % _pantalla._etq(e))
			continue
		if float(d["hp"]) - (e as Combatant).current_hp >= SUELTA_POR_DANO * float((e as Combatant).max_hp):
			soltar_enrosque(e, "🐛 %s no aguanta más golpes y suelta a su presa." % _pantalla._etq(e))
			continue
		for p in (d["presas"] as Array).duplicate():
			var presa: Combatant = p["c"]
			if not presa.is_alive():
				soltar_enrosque(e, "", presa)
			# DOS MENTES: la cabeza que aprieta, dormida, suelta a SU presa.
			elif (e as Combatant).dos_mentes and bool((e as Combatant).cabezas_dormidas[int(p["cabeza"])]):
				soltar_enrosque(e, "💫 La cabeza aturdida de %s suelta a %s." % [_pantalla._etq(e), presa.nombre], presa)
	# Un Enroscado sin nadie que lo sujete (no deberia pasar) no se queda para siempre.
	for c in _pantalla._aliados + _pantalla._enemies:
		if not (c as Combatant).has_status(StatusEffects.Id.ENROSCADO) or _enroscados.has(c):
			continue
		var sujeto: bool = false
		for e2 in _enroscados:
			if presas_de(e2).has(c):
				sujeto = true
		if not sujeto:
			(c as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)


func olvidar_enroscados() -> void:
	for e in _enroscados.keys():
		(e as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
		for presa in presas_de(e):
			(presa as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
	_enroscados.clear()
	_presas_carga.clear()
	for e in _vis_enrosque.keys():
		_quitar_vis_enrosque(e)


# ------------------------------------------------------------
#  EL ENROSQUE, COMO SE VE (29/09, lo pidio el usuario: "se enrosca DE VERDAD alrededor")
# ------------------------------------------------------------
# Mientras un ciempies tiene a alguien enroscado, su cuerpo de siempre se esconde y en su lugar van DOS sprites a los
# pies de la presa: la mitad de la helice de detras (por debajo de los personajes) y la de delante (por encima), asi
# la abraza en vez de quedarse pegado delante (CiempiesSprites._montar_enroscado). Trepa al empezar, respira en bucle,
# aprieta en cada turno suyo (_on_dibujo_mapa, INSECTO_APRETON) y al soltarla se desenrosca y vuelve a verse su
# cuerpo, que nunca se movio de su lado. En TODAS las maquinas: en el espejo la pareja se deduce (ver _pares_enrosque).
# (05/11, los mutantes) Una pieza por presa: la segunda del Nudo con las hojas '_b' (la cabeza B). Con una sola presa, lo
# que no enrosca va en un tercer sprite (libre_idle/libre_muerde), con la cabeza B, hacia su sitio de siempre.
var _vis_enrosque: Dictionary = {}   # Combatant (el ciempies) -> {"sp", "piezas": [{presa, det, del, suf, sale}], "libre"}

# Quien tiene enroscado a quien (una lista por ciempies). Quien lleva la pelea lo sabe (_enroscados); al espejo solo le
# llega el ESTADO (Combatant.PUERTA_ENROSCADO), asi que cada uno va con el de los tuyos enroscado mas cercano; el que tiene
# hojas '_b' puede llevarse dos, los que esten pegados a la primera.
func _pares_enrosque() -> Dictionary:
	var out: Dictionary = {}
	if not _pantalla._espejo:
		for e in _enroscados:
			out[e] = presas_de(e)
		return out
	var cogidos: Array = []
	for e in _pantalla._enemies:
		if not (e as Combatant).is_alive() or not (e as Combatant).has_status(StatusEffects.Id.ENROSCADO):
			continue
		var mejor: Combatant = _enroscado_cerca(pos_de(e), INF, cogidos)
		if mejor == null:
			continue
		cogidos.append(mejor)
		out[e] = [mejor]
		var cu: Node2D = cuerpo_de(e)
		var sp = cu.get("_sprite") if cu != null else null
		if sp is AnimatedSprite2D and (sp as AnimatedSprite2D).sprite_frames.has_animation(&"enroscado_b_detras_0"):
			var otro: Combatant = _enroscado_cerca(pos_de(mejor), RADIO_DOS_PRESAS_ESPEJO, cogidos)
			if otro != null:
				cogidos.append(otro)
				out[e].append(otro)
	return out


const RADIO_DOS_PRESAS_ESPEJO := 60.0

func _enroscado_cerca(desde: Vector2, radio: float, fuera: Array) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = radio * radio if radio < INF else INF
	for c in _pantalla._aliados:
		if not (c as Combatant).is_alive() or not (c as Combatant).has_status(StatusEffects.Id.ENROSCADO) \
				or fuera.has(c) or cuerpo_de(c) == null:
			continue
		var d: float = pos_de(c).distance_squared_to(desde)
		if d < mejor_d:
			mejor_d = d
			mejor = c
	return mejor


func _sprite_enrosque(sp: AnimatedSprite2D, z: int, anim: StringName) -> AnimatedSprite2D:
	var m := AnimatedSprite2D.new()
	m.sprite_frames = sp.sprite_frames
	m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	m.z_as_relative = false
	m.z_index = z
	_arena().add_child(m)
	m.global_scale = sp.global_scale
	m.play(anim)
	return m


func _tick_vis_enrosque() -> void:
	if not _pantalla.tactico:
		return
	var arena: ArenaCombate = _arena()
	var pares: Dictionary = _pares_enrosque() if arena != null else {}
	for e in pares:
		var v = _vis_enrosque.get(e)
		if v == null:
			var cu: Node2D = cuerpo_de(e)
			var sp0 = cu.get("_sprite") if cu != null else null
			if not (sp0 is AnimatedSprite2D) or not (sp0 as AnimatedSprite2D).sprite_frames.has_animation(&"enroscado_detras_0"):
				continue   # sin sus mitades (un horneado viejo): se queda como estaba
			(sp0 as AnimatedSprite2D).visible = false
			v = {"sp": sp0, "piezas": [], "libre": null}
			_vis_enrosque[e] = v
		var sp: AnimatedSprite2D = v["sp"]
		for presa in pares[e]:
			if (v["piezas"] as Array).any(func(p): return p["presa"] == presa and not bool(p["sale"])):
				continue
			# La primera con su cabeza A; la segunda, con la B.
			var usado: bool = (v["piezas"] as Array).any(func(p): return String(p["suf"]) == "" and not bool(p["sale"]))
			var suf: String = "_b" if usado and sp.sprite_frames.has_animation(&"enroscado_b_detras_0") else ""
			(v["piezas"] as Array).append({"presa": presa, "suf": suf, "sale": false,
				"det": _sprite_enrosque(sp, Game.Z_PERSONAJES - 1, StringName("enroscarse%s_detras_0" % suf)),
				"del": _sprite_enrosque(sp, Game.Z_PERSONAJES + 1, StringName("enroscarse%s_delante_0" % suf))})
	for e in _vis_enrosque.keys():
		var v: Dictionary = _vis_enrosque[e]
		var deseadas: Array = pares.get(e, [])
		for p in (v["piezas"] as Array).duplicate():
			var det: AnimatedSprite2D = p["det"]
			var dl: AnimatedSprite2D = p["del"]
			if not is_instance_valid(det) or not is_instance_valid(dl):
				(v["piezas"] as Array).erase(p)
				continue
			# El origen del dibujo (el centro del lienzo) a los pies de la presa.
			if cuerpo_de(p["presa"]) != null:
				det.global_position = pies_de(p["presa"])
				dl.global_position = det.global_position
			var suf: String = p["suf"]
			if deseadas.has(p["presa"]) and not bool(p["sale"]):
				# Trepar y apretar no son bucle: al acabar, vuelve a respirar.
				if not det.is_playing():
					det.play(StringName("enroscado%s_detras_0" % suf))
					dl.play(StringName("enroscado%s_delante_0" % suf))
				continue
			# Muerto: fuera ya (su muerte la hace su cuerpo). Soltado: se desenrosca y luego se le vuelve a ver.
			if not bool(p["sale"]) and (e as Combatant).is_alive():
				p["sale"] = true
				det.play(StringName("desenroscarse%s_detras_0" % suf))
				dl.play(StringName("desenroscarse%s_delante_0" % suf))
			elif not (e as Combatant).is_alive() or not det.is_playing():
				det.queue_free()
				dl.queue_free()
				(v["piezas"] as Array).erase(p)
		_tick_vis_libre(e, v, deseadas)
		if (v["piezas"] as Array).is_empty():
			_quitar_vis_enrosque(e)


# LO QUE NO ENROSCA (el Bicefalo y el Nudo con una presa): sale de los pies de la presa hacia donde esta su cuerpo.
func _tick_vis_libre(e: Combatant, v: Dictionary, deseadas: Array) -> void:
	var sp: AnimatedSprite2D = v["sp"]
	var libre = v["libre"]
	if deseadas.size() != 1 or not sp.sprite_frames.has_animation(&"libre_idle_0"):
		if is_instance_valid(libre):
			(libre as Node).queue_free()
		v["libre"] = null
		return
	var presa: Combatant = deseadas[0]
	if cuerpo_de(presa) == null:
		return
	if not is_instance_valid(libre):
		libre = _sprite_enrosque(sp, Game.Z_PERSONAJES - 1, &"libre_idle_0")
		v["libre"] = libre
	(libre as AnimatedSprite2D).global_position = pies_de(presa)
	if not (libre as AnimatedSprite2D).is_playing() or String((libre as AnimatedSprite2D).animation).begins_with("libre_idle"):
		var hacia: Vector2 = pos_de(e) - pos_de(presa)
		var nom := StringName("libre_idle_%d" % SpritesEnemigo.dir8(hacia if hacia.length() > 1.0 else Vector2.DOWN))
		if (libre as AnimatedSprite2D).animation != nom or not (libre as AnimatedSprite2D).is_playing():
			(libre as AnimatedSprite2D).play(nom)


# LA CABEZA LIBRE MUERDE: hacia su victima; al acabar vuelve a su sitio (_tick_vis_libre).
func morder_vis_libre(e: Combatant, obj: Combatant) -> void:
	var v = _vis_enrosque.get(e)
	if v == null or not is_instance_valid(v["libre"]):
		return
	if (v["piezas"] as Array).is_empty() or obj == null or cuerpo_de(obj) == null:
		return
	var presa: Combatant = v["piezas"][0]["presa"]
	(v["libre"] as AnimatedSprite2D).play(StringName("libre_muerde_%d" % SpritesEnemigo.dir8(pos_de(obj) - pos_de(presa))))


func _quitar_vis_enrosque(e: Combatant) -> void:
	var v = _vis_enrosque.get(e)
	_vis_enrosque.erase(e)
	if v == null:
		return
	for p in v["piezas"]:
		for k in ["det", "del"]:
			if is_instance_valid(p[k]):
				(p[k] as Node).queue_free()
	if is_instance_valid(v["libre"]):
		(v["libre"] as Node).queue_free()
	if is_instance_valid(v["sp"]):
		(v["sp"] as CanvasItem).visible = true


# EL APRETON en el sprite enroscado (y en el golpe con el que se enrosca, si ya esta respirando).
func _apretar_vis_enrosque(e: Combatant) -> void:
	var v = _vis_enrosque.get(e)
	if v == null:
		return
	for p in v["piezas"]:
		if bool(p["sale"]) or not is_instance_valid(p["det"]):
			continue
		if not String((p["det"] as AnimatedSprite2D).animation).begins_with("enroscado"):
			continue   # aun trepando: que acabe
		(p["det"] as AnimatedSprite2D).play(StringName("apreton%s_detras_0" % String(p["suf"])))
		(p["del"] as AnimatedSprite2D).play(StringName("apreton%s_delante_0" % String(p["suf"])))


# ------------------------------------------------------------
#  LA SANGUIJUELA PEGADA (30/09, el Adherirse del chupasimas; decisiones del usuario)
# ------------------------------------------------------------
# Si el Adherirse entra, el chupasimas se queda PEGADO encima de su presa y los dos llevan el estado Sanguijuela
# (StatusEffects.Id.PEGADO). Lo que la separa del Enrosque del ciempies: la presa SI anda y ataca; la lleva encima.
#   - la sanguijuela va con ella a donde vaya: quien lleva la pelea la coloca a sus pies cada fotograma (su cuerpo de
#     verdad, asi que pegarle es pegarle AHI) y su dibujo sube a la altura del pecho (_tick_vis_pegadas);
#   - cada turno suyo le chupa (el Drenaje, CombatEnemigos) sin andar ni cambiar de presa;
#   - se despega: SUELTA_PEGADA de su vida maxima desde que se pego (a golpes de cualquiera), aturdida, o tras
#     PEGADA_TURNOS turnos suyos; y cae al lado de su presa.
const PEGADA_TURNOS := 3
const SUELTA_PEGADA := 0.25
var _pegadas: Dictionary = {}    # Combatant (la sanguijuela) -> {presa, hp (al pegarse), turnos, bajo (sus pies - nodo)}

func empezar_pegada(e: Combatant, presa: Combatant) -> bool:
	if _pantalla._espejo or e == null or presa == null or not e.is_alive() or not presa.is_alive() \
			or _pegadas.has(e) or presa.enroscado() or cuerpo_de(e) == null or cuerpo_de(presa) == null:
		return false
	# Una por presa: dos sanguijuelas en el mismo pecho no se leen.
	for otra in _pegadas:
		if _pegadas[otra]["presa"] == presa:
			return false
	_pegadas[e] = {"presa": presa, "hp": e.current_hp, "turnos": PEGADA_TURNOS, "bajo": _bajo_de(e)}
	e.apply_status(StatusEffects.Id.PEGADO)
	presa.apply_status(StatusEffects.Id.PEGADO)
	return true


# A quien lleva pegada 'e' (null = a nadie).
func pegada_de(e: Combatant) -> Combatant:
	var d = _pegadas.get(e)
	return d["presa"] if d != null else null


# Un turno suyo chupando: al gastar el ultimo se despega sola.
func gastar_turno_pegada(e: Combatant) -> void:
	var d = _pegadas.get(e)
	if d == null:
		return
	d["turnos"] = int(d["turnos"]) - 1
	if int(d["turnos"]) <= 0:
		soltar_pegada(e, "🩸 %s, harta, se despega de %s." % [_pantalla._etq(e), (d["presa"] as Combatant).nombre])


# Se despega: los dos pierden el estado, y la sanguijuela cae al lado de su presa (del lado de donde vino).
func soltar_pegada(e: Combatant, motivo: String) -> void:
	var d = _pegadas.get(e)
	if d == null:
		return
	_pegadas.erase(e)
	var presa: Combatant = d["presa"]
	e.quitar_estado(StatusEffects.Id.PEGADO)
	presa.quitar_estado(StatusEffects.Id.PEGADO)
	if e.is_alive() and cuerpo_de(e) != null and cuerpo_de(presa) != null:
		var lado: float = -1.0 if randf() < 0.5 else 1.0
		var junto: Vector2 = pies_de(presa) + Vector2(lado * (SEPARACION + radio_pisa(e)), 6.0)
		pedir_desliz(e, _sitio_libre_hacia(e, junto), Desliz.YA, 0, 0.22, 10.0)
	if motivo != "":
		_pantalla._set_log(motivo)
	_pantalla._update_hp()


# Cada fotograma en quien lleva la pelea: lo que la despega sin que sea su turno, y llevarla encima de su presa.
func _tick_pegadas(delta: float) -> void:
	if _pantalla._espejo:
		return
	for e in _pegadas.keys():
		var d: Dictionary = _pegadas[e]
		var presa: Combatant = d["presa"]
		if not (e as Combatant).is_alive() or not presa.is_alive():
			soltar_pegada(e, "")
			continue
		if (e as Combatant).aturdido():
			soltar_pegada(e, "💫 %s, aturdida, se despega de %s." % [_pantalla._etq(e), presa.nombre])
			continue
		if float(d["hp"]) - (e as Combatant).current_hp >= SUELTA_PEGADA * float((e as Combatant).max_hp):
			soltar_pegada(e, "🩸 A %s le arrancan a %s a golpes." % [presa.nombre, _pantalla._etq(e)])
			continue
		# ENCIMA DE SU PRESA: sus pies en los de ella (con los pies que tenia al pegarse: su dibujo va subido y
		# pies_de se iria con el), un pelo mas al sur para que se pinte delante. No en mitad de un salto.
		var cu: Node2D = cuerpo_de(e)
		if cu == null or cuerpo_de(presa) == null or _en_desliz(e):
			continue
		var p: Vector2 = pies_de(presa) - Vector2(d["bajo"])
		p.y = maxf(p.y, pos_de(presa).y + 2.0)
		if pos_de(e).distance_to(p) > 0.5:
			_colocar(e, cu, p)
	# Una Sanguijuela sin nadie que la sujete (no deberia pasar) no se queda para siempre.
	for c in _pantalla._aliados + _pantalla._enemies:
		if not (c as Combatant).has_status(StatusEffects.Id.PEGADO) or _pegadas.has(c):
			continue
		var sujeto: bool = false
		for e2 in _pegadas:
			if _pegadas[e2]["presa"] == c:
				sujeto = true
		if not sujeto:
			(c as Combatant).quitar_estado(StatusEffects.Id.PEGADO)


func _en_desliz(c: Combatant) -> bool:
	for d in _deslices:
		if d["c"] == c:
			return true
	return false


func olvidar_pegadas() -> void:
	for e in _pegadas.keys():
		(e as Combatant).quitar_estado(StatusEffects.Id.PEGADO)
		(_pegadas[e]["presa"] as Combatant).quitar_estado(StatusEffects.Id.PEGADO)
	_pegadas.clear()
	for cu in _vis_pegadas.keys():
		_bajar_vis_pegada(cu)


# COMO SE VE, EN TODAS LAS MAQUINAS: la sanguijuela pegada lleva el dibujo subido a la altura del pecho de su presa,
# en su pose 'adherido' en bucle (sus gestos, el Drenaje o encajar, la pisan y luego vuelve), mirando hacia la presa.
# En el espejo la presa se deduce: la de los tuyos con la Sanguijuela mas cercana.
var _vis_pegadas: Dictionary = {}   # cuerpo (Node2D) -> {sp (su sprite), base (la posicion del sprite sin subir)}

func _tick_vis_pegadas() -> void:
	if not _pantalla.tactico:
		return
	var vivos: Dictionary = {}
	for e in _pantalla._enemies:
		if not (e as Combatant).is_alive() or not (e as Combatant).pegado():
			continue
		var cu: Node2D = cuerpo_de(e)
		var presa: Combatant = pegada_de(e) if not _pantalla._espejo else _presa_pegada_cerca(e)
		if cu == null or presa == null or cuerpo_de(presa) == null:
			continue
		var sp = cu.get("_sprite")
		if not (sp is AnimatedSprite2D):
			continue
		vivos[cu] = true
		if not _vis_pegadas.has(cu):
			_vis_pegadas[cu] = {"sp": sp, "base": (sp as Node2D).position}
		if _en_desliz(e):
			continue   # en el aire lo lleva el salto
		# A LA ALTURA DEL PECHO de la presa: el centro de su dibujo (sin subir) sobre el pecho de ella.
		var base: Vector2 = _vis_pegadas[cu]["base"]
		var sube_ya: float = base.y - (sp as Node2D).position.y
		var centro_sin: float = bulto_de(e).get_center().y + sube_ya
		var pecho: float = bulto_de(presa).position.y + bulto_de(presa).size.y * 0.45
		(sp as Node2D).position = base - Vector2(0.0, maxf(centro_sin - pecho, 0.0))
		# Su pose de pegada, si no esta en mitad de un gesto suyo.
		if not _gestos_bicho.has(cu):
			var d8: int = SpriteLienzo.dir8(bulto_de(presa).get_center() - pies_de(e))
			var anim := StringName("adherido_%d" % d8)
			if (sp as AnimatedSprite2D).sprite_frames.has_animation(anim) and (sp as AnimatedSprite2D).animation != anim:
				(sp as AnimatedSprite2D).speed_scale = 1.0
				(sp as AnimatedSprite2D).play(anim)
			cu.set_meta("gesto_pelea", true)
	for cu in _vis_pegadas.keys():
		if not vivos.has(cu):
			_bajar_vis_pegada(cu)


func _bajar_vis_pegada(cu) -> void:
	var v = _vis_pegadas.get(cu)
	_vis_pegadas.erase(cu)
	if v == null or not is_instance_valid(cu):
		return
	if is_instance_valid(v["sp"]):
		(v["sp"] as Node2D).position = v["base"]
	if not _gestos_bicho.has(cu):
		(cu as Node2D).remove_meta("gesto_pelea")


func _presa_pegada_cerca(e: Combatant) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = INF
	for c in _pantalla._aliados:
		if not (c as Combatant).is_alive() or not (c as Combatant).pegado() or cuerpo_de(c) == null:
			continue
		var d: float = pos_de(c).distance_squared_to(pos_de(e))
		if d < mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# LA PRESA TIEMBLA (el apreton, o forcejea al pasar): su dibujo, como la esquiva, sin las ondas del Chillido.
func _temblar_presa(c: Combatant, espera: float = 0.0) -> void:
	var arena: ArenaCombate = _arena()
	var cu: Node2D = cuerpo_de(c)
	if arena == null or cu == null:
		return
	var dib = cu.get("_muneco") if cu.get("_muneco") is Node2D else cu.get("_sprite")
	var t: BestiaAire = BestiaAire.temblor(arena, dib as CanvasItem, bulto_de(c), randi(), espera,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
	if t != null:
		t.mudo = true


# LAS DOS MITADES del cono (la Doble guadaña): de los golpes 0 (mitad izquierda, vista desde quien lo lanza) y 1
# (la derecha), cuales le caen a 'c' con la ultima huella que solto el enemigo. En medio, los dos.
func mitades_que_toca(c: Combatant) -> Array:
	var f = ultima_forma_enemigo
	if f == null or f.tipo != CombatFormas.Tipo.CONO:
		return [0, 1]
	var out: Array = []
	var r: Rect2 = bulto_de(c)
	var cuarto: float = deg_to_rad(f.apertura * 0.25)
	for k in 2:
		var giro: float = -cuarto if k == 0 else cuarto
		if CombatFormas.cono(f.origen, f.dir.rotated(giro), f.radio, f.apertura * 0.5).toca(r):
			out.append(k)
	return out


# DESDE LEJOS: antes de echar a andar, si tiene lista una habilidad que YA pilla a alguien desde donde esta
# (el escupitajo, la tromba), la tirada de habilidad se hace aqui; si sale, la suelta sin moverse. La tirada
# se guarda para que _enemy_turn no tire otra vez: una por turno, ande o no.
var _tiradas: Dictionary = {}     # Combatant -> bool
var _decididas: Dictionary = {}   # Combatant -> AbilityData

func _decidir_de_lejos(e: Combatant) -> bool:
	if _pantalla._dps_on or e.silenciado() or e.charging != null \
			or _pantalla.enemigos._invocacion_lista(e) != null:
		return false
	var buenas: Array = []
	for ab in e.habilidades:
		if e.ability_ready(ab) and ab.invoca_cantidad <= 0 and usa_huella(ab) and not ab.rayo_mana \
				and int(mejor_apunte(e, ab)["n"]) > 0:
			buenas.append(ab)
	if buenas.is_empty():
		return false
	var sale: bool = randf() < e.prob_habilidad
	_tiradas[e] = sale
	if not sale:
		return false
	_decididas[e] = buenas[randi() % buenas.size()]
	return true


# La tirada de habilidad de este turno: la de _decidir_de_lejos si la hubo, o una nueva.
func sacar_tirada(e: Combatant) -> bool:
	if _tiradas.has(e):
		var t: bool = _tiradas[e]
		_tiradas.erase(e)
		return t
	return randf() < e.prob_habilidad


func sacar_decidida(e: Combatant) -> AbilityData:
	var ab: AbilityData = _decididas.get(e)
	_decididas.erase(e)
	return ab


# ------------------------------------------------------------
#  QUE LOS DEMAS VEAN LAS HUELLAS
# ------------------------------------------------------------
# Quien lleva la pelea guarda TODAS las huellas vivas (la que se apunta, sea de aqui o de un espejo, y
# las de las cargas) y las reparte juntas unas veces por segundo. Cada maquina pinta las de los demas;
# la suya, mientras apunta, la pinta ella misma sin esperar a la red.
#
# UNA HUELLA = 15 floats: [cod, clase, tipo, cx, cy, ox, oy, dx, dy, radio, apertura, nucleo, tramos,
# ancho, ancho_fin]. cod = el codigo de siempre del combatiente (espejo._cod_combatiente). clase 0 =
# apuntando, 1 = carga. En la LINEA el radio es su largo; ancho y ancho_fin solo los mira ella.
const FLOATS_HUELLA := 17   # (05/11, protocolo 69) + el abanico de la linea y su angulo
const CLASE_APUNTANDO := 0
const CLASE_CARGA := 1
const CLASE_ESCUDAZO := 2   # la linea del escudazo de la Guardia rota, que va con la de apuntar
const CLASE_SAVIA := 3      # un CHARCO que se queda (ver poner_charco): su 'nucleo' es lo que le queda (1 = recien)
const CLASE_PISOTON := 4    # el circulo del final de una carga que atraviesa (AbilityData.pisoton_final)
const CLASE_RASTRO := 5     # (06/10) un RASTRO que se queda: la linea recorrida (el Placaje del slime brotado)
# (06/10, el miasma y el pestilente) MAS CHARCOS A LA VEZ por enemigo: los HUECOS de AbilityData.charco_hueco (la
# nube del Escupitajo y la del Exhalar), la nube que deja al REVENTAR al morir y sus BURBUJAS flotantes (hasta 4).
const CLASE_HUECO_1 := 6
const CLASE_HUECO_2 := 7
const CLASE_MUERTE := 8
const CLASE_BURBUJA := 9    # 9..12
const BURBUJAS_MAX := 4
# (06/10, los mutantes del slime abisal) LAS ESTRELLAS que deja al moverse (hasta 6 por enemigo): charcos de estilo 8 que
# no se pisan (ver poner_estrella).
const CLASE_ESTRELLA := 13  # 13..18
const ESTRELLAS_MAX := 6
const CLASES_HUELLA := 19
const NUBE_CENIZA := Color(0.52, 0.49, 0.47)
const ENVIO_HUELLAS := 1.0 / 12.0
const REPETIR_HUELLAS := 0.5   # aunque no cambie nada: un paquete perdido no deja una huella fantasma
var _huellas_red: Dictionary = {}          # cod -> PackedFloat32Array (en quien lleva la pelea)
var _huellas_cambiadas: bool = false
var _t_huellas: float = 0.0
var _t_repetir: float = 0.0
var _mi_huella_enviada: PackedFloat32Array = PackedFloat32Array()
var _claves_red: Array = []                # las que pinte llegadas por red, para quitarlas luego


static func _empaquetar(cod: int, clase: int, f, nucleo: float) -> PackedFloat32Array:
	return PackedFloat32Array([float(cod), float(clase), float(f.tipo), f.centro.x, f.centro.y,
		f.origen.x, f.origen.y, f.dir.x, f.dir.y, f.radio, f.apertura, nucleo, float(f.tramos),
		f.ancho, f.ancho_fin, float(f.abanico), f.abanico_angulo])


static func _desempaquetar(d: PackedFloat32Array, i: int) -> Array:
	var f := CombatFormas.Forma.new()
	f.tipo = int(d[i + 2])
	f.centro = Vector2(d[i + 3], d[i + 4])
	f.origen = Vector2(d[i + 5], d[i + 6])
	f.dir = Vector2(d[i + 7], d[i + 8])
	f.radio = d[i + 9]
	f.apertura = d[i + 10]
	f.tramos = int(d[i + 12])
	f.ancho = d[i + 13]
	f.ancho_fin = d[i + 14]
	f.abanico = int(d[i + 15])
	f.abanico_angulo = d[i + 16]
	if f.tipo == CombatFormas.Tipo.LINEA:
		f.largo = f.radio
	return [int(d[i]), int(d[i + 1]), f, d[i + 11]]


func _cod(c: Combatant) -> int:
	return _pantalla.espejo._cod_combatiente(c)


# Apunta (o borra, con f = null) una huella en la lista que se reparte. Solo en quien lleva la pelea.
func _anotar_huella_red(c: Combatant, clase: int, f, nucleo: float) -> void:
	if _pantalla._espejo:
		return
	var cod: int = _cod(c) * CLASES_HUELLA + clase   # las de apuntar, cargar y escudazo del mismo no se pisan
	if f == null:
		if _huellas_red.erase(cod):
			_huellas_cambiadas = true
		return
	_huellas_red[cod] = _empaquetar(_cod(c), clase, f, nucleo)
	_huellas_cambiadas = true


# EN EL ESPEJO que apunta: su huella, a quien lleva la pelea (solo si ha cambiado). Vacia = ya no apunto.
func _enviar_mi_huella(f, nucleo: float, f_escudo = null) -> void:
	if not _pantalla._espejo:
		return
	var d: PackedFloat32Array = PackedFloat32Array() if f == null \
		else _empaquetar(_cod(_quien), CLASE_APUNTANDO, f, nucleo)
	# El escudazo, pegado detras (la de apuntar va siempre la primera).
	if f != null and f_escudo != null:
		d.append_array(_empaquetar(_cod(_quien), CLASE_ESCUDAZO, f_escudo, 0.0))
	if d == _mi_huella_enviada:
		return
	_mi_huella_enviada = d
	if d.is_empty():
		d = PackedFloat32Array([float(_cod(_quien)), -1.0])   # "la mia, fuera"
	Net.peleas.enviar_mi_huella(d)


# EN QUIEN LLEVA LA PELEA: llega la huella del espejo que apunta. Solo se acepta la de un personaje
# de ESE humano, y solo mientras le toca: una rezagada de un turno ya jugado no se pinta.
func huella_de_espejo(d: PackedFloat32Array, emisor: int) -> void:
	if _pantalla._espejo or d.size() < 2:
		return
	var c: Combatant = _pantalla.espejo._de_codigo(int(d[0]))
	if c == null or c != _pantalla._player or int(_pantalla._dueno_aliado.get(c, 0)) != emisor:
		return
	if int(d[1]) < 0 or d.size() < FLOATS_HUELLA:
		_anotar_huella_red(c, CLASE_APUNTANDO, null, 0.0)
		_anotar_huella_red(c, CLASE_ESCUDAZO, null, 0.0)
		return
	var x: Array = _desempaquetar(d, 0)
	_anotar_huella_red(c, CLASE_APUNTANDO, x[2], x[3])
	var esc = _desempaquetar(d, FLOATS_HUELLA)[2] if d.size() >= FLOATS_HUELLA * 2 else null
	_anotar_huella_red(c, CLASE_ESCUDAZO, esc, 0.0)


# Cada fotograma en quien lleva la pelea: reparte si algo cambio (o cada medio segundo, por si se
# perdio un paquete). La de un turno que ya se fue, fuera.
func _tick_huellas(delta: float) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	# La de apuntar solo vive mientras es el turno de ese: si se fue sin avisar, se borra aqui.
	for cod in _huellas_red.keys():
		var d: PackedFloat32Array = _huellas_red[cod]
		# (06/10: solo la de APUNTAR (y su escudazo) es de un turno. Antes se miraba solo la savia, y los rastros, nubes y
		# burbujas -y el pisoton de una carga- se dejaban de mandar fuera del turno de un jugador hasta que cambiaban.)
		if (int(d[1]) == CLASE_APUNTANDO or int(d[1]) == CLASE_ESCUDAZO) and (_pantalla._state != _pantalla.State.WAITING_PLAYER
				or _pantalla.espejo._de_codigo(int(d[0])) != _pantalla._player):
			_huellas_red.erase(cod)
			_huellas_cambiadas = true
	_t_huellas += delta
	_t_repetir += delta
	if _t_huellas < ENVIO_HUELLAS or (not _huellas_cambiadas and _t_repetir < REPETIR_HUELLAS):
		return
	_t_huellas = 0.0
	_t_repetir = 0.0
	_huellas_cambiadas = false
	Net.peleas.difundir_huellas(estado_huellas(), _pantalla.pelea)


func estado_huellas() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for cod in _huellas_red:
		out.append_array(_huellas_red[cod])
	return out


# EN EL ESPEJO: llegan todas las huellas vivas. Se quitan las que pinte antes y se ponen estas, menos
# la MIA mientras apunto (esa la pinto yo, al momento).
func aplicar_huellas(d: PackedFloat32Array) -> void:
	if not _pantalla._espejo:
		return
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	for k in _claves_red:
		arena.quitar_huella(k)
	_claves_red.clear()
	var charcos_vivos: Array = []
	var i: int = 0
	while i + FLOATS_HUELLA <= d.size():
		var x: Array = _desempaquetar(d, i)
		i += FLOATS_HUELLA
		# LOS CHARCOS no son una huella de aviso: se pintan como charco (y se secan con lo que les queda).
		if es_clase_charco(int(x[1])):
			var clave_c: String = clave_charco(int(x[1]), int(x[0]))
			_charco_visible(clave_c, x[2], float(x[3]), _pantalla.espejo._de_codigo(int(x[0])))
			charcos_vivos.append(clave_c)
			continue
		var c: Combatant = _pantalla.espejo._de_codigo(int(x[0]))
		if int(x[1]) != CLASE_CARGA and _apuntando != null and c == _quien:
			continue
		var clave: String = "red_%d_%d" % [int(x[0]), int(x[1])]
		var col: Color = COLOR_CARGA if int(x[1]) == CLASE_CARGA \
			else (COLOR_ESCUDAZO if int(x[1]) == CLASE_ESCUDAZO else COLOR_APUNTE)
		var tipo: String = "mapa" if int(x[1]) == CLASE_CARGA \
			else ("escudazo" if int(x[1]) == CLASE_ESCUDAZO else "apunte")
		if _pantalla._enemies.has(c):
			col = COLOR_ENEMIGO
			tipo = "enemigos"
		arena.poner_huella(clave, x[2], x[3], col, tipo)
		_claves_red.append(clave)
	for clave_v in _charco_vis.keys():
		if not clave_v in charcos_vivos:
			_secar_charco_vis(clave_v)


# ------------------------------------------------------------
#  LOS CHARCOS QUE SE QUEDAN (29/09, decision del usuario: la Savia del trent)
# ------------------------------------------------------------
# La huella de una habilidad con charco_turnos se queda en el suelo esos turnos de QUIEN LA LANZA (si cae antes, se
# sigue secando en los turnos de los otros enemigos). Los del otro bando que la pisen -pasando por encima al andar,
# o empezando su turno dentro- se llevan sus estados, una vez por turno como mucho y solo en quien lleva la pelea.
# Los ven todos: viajan como una huella mas (CLASE_SAVIA) y cada maquina los pinta con BestiaAire.charco.
# (06/10) Ahora puede haber VARIOS por enemigo: el charco donde cae y el RASTRO de su recorrido (el slime brotado
# echa los dos). Van por clave: "savia_<cod>" y "rastro_<cod>", que es tambien como viajan y se pintan.
var _charcos: Dictionary = {}        # clave -> {dueno, f, turnos, max, ab, clase}
var _charco_vis: Dictionary = {}     # clave -> BestiaAire (o una lista de ellos, el rastro)
var _pisado: Dictionary = {}         # Combatant -> {clave: true}: los que ya se llevo este turno (uno por charco)
var _desde_charco: Dictionary = {}   # Combatant -> de donde parte lo que anda (sus pies)

static func es_clase_charco(clase: int) -> bool:
	return clase == CLASE_SAVIA or clase == CLASE_RASTRO or (clase >= CLASE_HUECO_1 and clase < CLASES_HUELLA)


# La clave de un charco (asi se guarda, viaja y se pinta): "savia_<cod>" y "rastro_<cod>" como siempre, y los nuevos
# por su clase.
static func clave_charco(clase: int, cod: int) -> String:
	if clase == CLASE_SAVIA:
		return "savia_%d" % cod
	if clase == CLASE_RASTRO:
		return "rastro_%d" % cod
	return "charco%d_%d" % [clase, cod]


# 'clase' = forzar el hueco (la nube de cuando revienta al morir: CLASE_MUERTE). -1 = el de la habilidad.
func poner_charco(e: Combatant, ab: AbilityData, f, clase: int = -1, turnos: int = -1) -> void:
	if _pantalla._espejo or ab == null or ab.charco_turnos <= 0 or f == null:
		return
	# COMO SE VE (la savia, la telaraña, la baba) va en la 'apertura' de una copia de la huella: el circulo y la linea no
	# la usan, y asi viaja con ella a los espejos sin tocar el paquete.
	var fc
	if ab.rastro and f.tipo == CombatFormas.Tipo.LINEA:
		# EL RASTRO: la linea que ha recorrido (de donde salio a donde llega).
		fc = CombatFormas.linea(f.origen, f.dir, f.largo, f.ancho)
		if clase < 0:
			clase = CLASE_RASTRO
	else:
		fc = CombatFormas.circulo(f.centro, ab.charco_radio if ab.charco_radio > 0.0 else f.radio)
		fc.dir = f.dir
	if clase < 0:
		clase = CLASE_SAVIA if ab.charco_hueco <= 0 else CLASE_HUECO_1 + mini(ab.charco_hueco, 2) - 1
	fc.apertura = float(ab.charco_estilo)
	var clave: String = clave_charco(clase, _cod(e))
	var n_turnos: int = ab.charco_turnos if turnos <= 0 else turnos
	_charcos[clave] = {"dueno": e, "f": fc, "turnos": n_turnos, "max": n_turnos, "ab": ab, "clase": clase}
	_anotar_huella_red(e, clase, fc, 1.0)
	_charco_visible(clave, fc, 1.0, e)


# LA NUBE DE HUMO DEL JUGADOR (24/11, Humo espeso del arbol de Desaparecer): se queda donde estaba quien la uso, con el
# radio de su huella, ab.nube_turnos turnos SUYOS. Va con los charcos (se ve, viaja a los espejos y se seca igual) pero
# marcada "jugador": a los tuyos no les hace nada (ver _pisar_si) y al ENEMIGO que empieza su turno dentro le mete
# ab.nube_estado (ver charcos_turno_enemigo). Se pinta como la nube de ceniza (estilo 7): humo gris.
func poner_nube_jugador(p: Combatant, ab: AbilityData) -> void:
	if _pantalla._espejo or p == null or ab == null or ab.nube_turnos <= 0:
		return
	var fc = CombatFormas.circulo(pies_de(p), ab.forma_radio)
	fc.apertura = 7.0
	var clave: String = clave_charco(CLASE_SAVIA, _cod(p))
	_charcos[clave] = {"dueno": p, "f": fc, "turnos": ab.nube_turnos, "max": ab.nube_turnos, "ab": ab,
		"clase": CLASE_SAVIA, "jugador": true}
	_anotar_huella_red(p, CLASE_SAVIA, fc, 1.0)
	_charco_visible(clave, fc, 1.0, p)


# (02/12) LAS ZONAS DEL MARTILLO (CombatArmasGrandes.tras_golpes): donde cayo su huella, como la nube del jugador (se ve, viaja
# a los espejos y se seca en los turnos de su dueño). "replica" (Golpe sismico, Temblor): al empezar el siguiente turno de su
# dueño, a los que sigan dentro, ab.replica del golpe, y se va (zonas_grandes_dueno). "temblor" (Temblor que sigue): el enemigo
# que empieza su turno dentro se lleva ab.temblor_sigue del golpe y el Lento otra vez (charcos_turno_enemigo).
# Se pintan como la ceniza (estilo 7) mientras no tengan dibujo propio.
func poner_zona_grande(p: Combatant, ab: AbilityData, f, tipo: String, turnos: int) -> void:
	if _pantalla._espejo or p == null or ab == null or f == null or turnos <= 0:
		return
	var fc = CombatFormas.circulo(f.centro, f.radio)
	fc.apertura = 7.0
	var clave: String = clave_charco(CLASE_SAVIA, _cod(p)) + "_" + tipo
	_charcos[clave] = {"dueno": p, "f": fc, "turnos": turnos, "max": turnos, "ab": ab, "clase": CLASE_SAVIA,
		"jugador": true, "grande": tipo}
	_anotar_huella_red(p, CLASE_SAVIA, fc, 1.0)
	_charco_visible(clave, fc, 1.0, p)


# La REPLICA de 'p': al empezar su turno, a los que sigan dentro. Devuelve lo que decir.
func zonas_grandes_dueno(p: Combatant) -> Array:
	var out: Array = []
	if _pantalla._espejo or p == null:
		return out
	for clave in _charcos.keys():
		var ch: Dictionary = _charcos.get(clave, {})
		if ch.is_empty() or ch["dueno"] != p or String(ch.get("grande", "")) != "replica":
			continue
		var ab: AbilityData = ch["ab"]
		for e in _pantalla._vivos():
			if (ch["f"]).toca(bulto_de(e)):
				out.append(_pantalla.habilidades.grandes.golpe_de_zona(p, ab, e, ab.replica, "réplica"))
		_charcos.erase(clave)
		_anotar_huella_red(p, CLASE_SAVIA, null, 0.0)
		_secar_charco_vis(clave)
	return out


# LO VEN VENIR (Tajo del verdugo): a quien pilla la huella de la carga que tiene guardada 'c'.
func reparto_de_carga(c: Combatant) -> Array:
	var d: Array = _cargas.get(c, [])
	if d.size() < 2 or d[0] == null:
		return []
	return _reparto_en(d[0], c, forma_de(d[0], c, d[1]), true)


# LAS BURBUJAS FLOTANTES (06/10, idea del jefe para el slime pestilente, ver AbilityData.burbujas_max): entre min y max
# burbujas a sitios al azar alrededor de sus pies (sin pasar paredes ni salirse de la arena), cada una con sus turnos
# al azar. Son charcos de estilo BURBUJA (6): viajan y se pintan igual; las revienta _pisar_si o el secarse.
func poner_burbujas(e: Combatant, ab: AbilityData) -> int:
	if _pantalla._espejo or ab == null or ab.burbujas_max <= 0:
		return 0
	var desde: Vector2 = pies_de(e)
	var n: int = mini(randi_range(ab.burbujas_min, ab.burbujas_max), BURBUJAS_MAX)
	var puestas: Array = []
	for i in n:
		var p: Vector2 = desde
		for _intento in 12:
			var dir := Vector2.RIGHT.rotated(randf() * TAU)
			var dist: float = _largo_hasta_pared(desde, dir, randf_range(ab.burbuja_cerca, ab.burbuja_lejos))
			p = desde + dir * dist
			# Que no se monten unas encima de otras y que caigan dentro de la arena.
			var lejos_de_otras: bool = true
			for q in puestas:
				if (q as Vector2).distance_to(p) < ab.burbuja_radio * 1.6:
					lejos_de_otras = false
			if dist >= ab.burbuja_cerca * 0.6 and lejos_de_otras and _en_arena(p):
				break
		puestas.append(p)
		var f := CombatFormas.circulo(p, ab.burbuja_radio)
		# (de donde sale volando: sus pies; asi cada maquina la ve salir de el)
		f.origen = desde
		_poner_burbuja(e, ab, f, CLASE_BURBUJA + i, randi_range(ab.burbuja_turnos_min, ab.burbuja_turnos_max))
	return puestas.size()


func _poner_burbuja(e: Combatant, ab: AbilityData, f, clase: int, turnos: int) -> void:
	f.apertura = 6.0   # (su estilo: la BURBUJA, ver _charco_visible)
	var clave: String = clave_charco(clase, _cod(e))
	_charcos[clave] = {"dueno": e, "f": f, "turnos": turnos, "max": turnos, "ab": ab, "clase": clase, "burbuja": true}
	_anotar_huella_red(e, clase, f, 1.0)
	_charco_visible(clave, f, 1.0, e)


# LAS PIEZAS QUE SE QUEDAN (07/10, el Rey destronado, ver AbilityData.pieza): 'piezas' charquitos al azar dentro de la
# huella con la que pego (sin montarse ni salirse de la arena). PEDAZOS de la Escision (clases de burbuja, 9..12) o
# ESQUIRLAS de su corona clavadas (clases de estrella, 13..18: el destronado no tiene ni burbujas ni estrellas).
const PIEZA_ESTILO := {AbilityData.Pieza.PEDAZO: 10, AbilityData.Pieza.ESQUIRLA: 9}   # (ReyAire.pieza)

func poner_piezas(e: Combatant, ab: AbilityData, f) -> int:
	if _pantalla._espejo or ab == null or ab.piezas <= 0 or f == null:
		return 0
	var base: int = CLASE_BURBUJA if ab.pieza == AbilityData.Pieza.PEDAZO else CLASE_ESTRELLA
	var tope: int = BURBUJAS_MAX if ab.pieza == AbilityData.Pieza.PEDAZO else ESTRELLAS_MAX
	var r: float = ab.charco_radio if ab.charco_radio > 0.0 else 14.0
	var puestas: Array = []
	for i in mini(ab.piezas, tope):
		var p: Vector2 = Vector2.INF
		for _intento in 16:
			var q: Vector2 = _punto_en_forma(f)
			var libre: bool = _en_arena(q)
			for o in puestas:
				if (o as Vector2).distance_to(q) < r * 1.7:
					libre = false
			if libre:
				p = q
				break
		if p == Vector2.INF:
			continue
		puestas.append(p)
		var fc := CombatFormas.circulo(p, r)
		fc.origen = pies_de(e)   # (de donde sale volando la esquirla: el; viaja con la huella)
		fc.apertura = float(PIEZA_ESTILO.get(ab.pieza, 10))
		var clase: int = base + i
		var clave: String = clave_charco(clase, _cod(e))
		_charcos[clave] = {"dueno": e, "f": fc, "turnos": ab.pieza_turnos, "max": ab.pieza_turnos, "ab": ab,
			"clase": clase, "pieza": ab.pieza}
		_anotar_huella_red(e, clase, fc, 1.0)
		_charco_visible(clave, fc, 1.0, e)
	return puestas.size()


# Un punto al azar dentro de una forma (el circulo, el abanico o la linea con la que pego).
func _punto_en_forma(f) -> Vector2:
	match f.tipo:
		CombatFormas.Tipo.CONO:
			var a: float = deg_to_rad(randf_range(-f.apertura, f.apertura) * 0.5)
			return f.origen + f.dir.rotated(a) * f.radio * sqrt(randf_range(0.15, 1.0))
		CombatFormas.Tipo.LINEA:
			return f.origen + f.dir * f.largo * randf() + f.dir.orthogonal() * randf_range(-0.5, 0.5) * f.ancho
		_:
			return f.centro + Vector2.RIGHT.rotated(randf() * TAU) * f.radio * sqrt(randf())


# Quita una pieza del suelo (la has aplastado, o se le ha vuelto a juntar).
func _quitar_pieza(clave: String) -> void:
	var ch: Dictionary = _charcos.get(clave, {})
	if ch.is_empty():
		return
	_charcos.erase(clave)
	_anotar_huella_red(ch["dueno"], int(ch["clase"]), null, 0.0)
	_secar_charco_vis(clave)


# UNA BURBUJA REVIENTA: encima del que la atraviesa ('a', solo a el) o sola al secarse (a todos los tuyos que pille su
# circulo de burbuja_estalla). burbuja_dano de su ataque y sus estados (con la resistencia de cada uno).
func _reventar_burbuja(clave: String, a: Combatant = null) -> void:
	var ch: Dictionary = _charcos.get(clave, {})
	if ch.is_empty():
		return
	_charcos.erase(clave)
	var dueno: Combatant = ch["dueno"]
	var ab: AbilityData = ch["ab"]
	var f = ch["f"]
	_anotar_huella_red(dueno, int(ch["clase"]), null, 0.0)
	# Se ve reventar (la burbuja sabe hacerlo al secarse) y, sola, con su salpicon en el circulo.
	_secar_charco_vis(clave)
	var victimas: Array = []
	if a != null:
		victimas.append(a)
	else:
		for al in _pantalla._aliados:
			if (al as Combatant).is_alive() and pies_de(al).distance_to(f.centro) <= ab.burbuja_estalla + radio_pisa(al) * 0.5:
				victimas.append(al)
	var nombres: Array = []
	for v in victimas:
		var c: Combatant = v
		var dano: float = dueno.atk() * ab.burbuja_dano
		# MAGICA (08/10): contra su defensa magica, sin esquiva (revienta encima), y entrena la Voluntad.
		if ab.es_magico:
			var def_m: bool = _pantalla.enemigos.defiende_de(c, dueno)
			var r_m: Dictionary = StatsMath.resolve_magico_enemigo(dueno, c, false, def_m)
			# Pararla defendiendo entrena la Voluntad (17/11), como en las habilidades magicas.
			if def_m and bool(_pantalla._defendiendo.get(c, false)):
				Game.excelia.ganar_voluntad_bloqueo_magico(_pantalla._reto(dueno, Game.estados_mapa.pj_de_combatant(c)), c, 1.0,
					Game.estados_mapa.pj_de_combatant(c))
			dano = float(r_m["damage"]) * ab.burbuja_dano
			Game.excelia.ganar_voluntad_golpe_magico(_pantalla._reto(dueno, Game.estados_mapa.pj_de_combatant(c)),
				float(r_m["dmg_sin_mitigar"]) * ab.burbuja_dano, float(c.max_hp), Game.estados_mapa.pj_de_combatant(c))
		c.take_damage(dano)
		var puestos: Array = _pantalla.enemigos._enemy_tirar_efectos(dueno, ab, c, 1.0, "objetivo")
		nombres.append("%s (%d%s)" % [c.nombre, roundi(dano), (": " + ", ".join(puestos)) if not puestos.is_empty() else ""])
	if nombres.is_empty():
		_pantalla._set_log("🫧 Una burbuja de %s revienta sin pillar a nadie." % _pantalla._etq(dueno))
	else:
		_pantalla._set_log("🫧 Una burbuja de %s revienta%s: %s." % [_pantalla._etq(dueno),
			" encima de " + a.nombre if a != null else "", ", ".join(nombres)])
	_pantalla._update_hp()


# ------------------------------------------------------------
#  LAS ESTRELLAS Y LOS RAYOS (06/10, los mutantes del slime abisal)
# ------------------------------------------------------------
# Al MOVERSE en la pelea deja una ESTRELLA donde estaba (Combatant.deja_estrellas). No hacen nada solas: son las piezas
# de sus ataques. Como mucho estrellas_max (la mas vieja se apaga) y duran la pelea; las de uno que cae se apagan. Viajan
# y se pintan como los charcos (estilo 8), y no se pisan.
const ESTRELLA_PASO_MIN := 12.0   # lo que tiene que haberse movido para dejarla
const R_ESTRELLA := 6.0
var _orden_estrellas: Dictionary = {}   # Combatant -> [clase...] de la mas vieja a la mas nueva

func poner_estrella(e: Combatant, p: Vector2) -> void:
	if _pantalla._espejo or e == null:
		return
	var orden: Array = _orden_estrellas.get(e, [])
	var tope: int = clampi(e.estrellas_max, 1, ESTRELLAS_MAX)
	var clase: int = -1
	if orden.size() >= tope:
		clase = int(orden[0])
		_quitar_estrella(e, clase)
		orden = _orden_estrellas.get(e, [])
	else:
		for k in ESTRELLAS_MAX:
			if not orden.has(CLASE_ESTRELLA + k):
				clase = CLASE_ESTRELLA + k
				break
	if clase < 0:
		return
	orden.append(clase)
	_orden_estrellas[e] = orden
	var f := CombatFormas.circulo(p, R_ESTRELLA)
	f.apertura = 8.0   # (su estilo: la ESTRELLA, ver _charco_visible)
	var clave: String = clave_charco(clase, _cod(e))
	_charcos[clave] = {"dueno": e, "f": f, "turnos": 1, "max": 1, "ab": null, "clase": clase, "estrella": true}
	_anotar_huella_red(e, clase, f, 1.0)
	_charco_visible(clave, f, 1.0, e)


func _quitar_estrella(e: Combatant, clase: int) -> void:
	var clave: String = clave_charco(clase, _cod(e))
	_charcos.erase(clave)
	_anotar_huella_red(e, clase, null, 0.0)
	_secar_charco_vis(clave)
	var orden: Array = _orden_estrellas.get(e, [])
	orden.erase(clase)
	_orden_estrellas[e] = orden


# Sus estrellas (los puntos del suelo), de la mas vieja a la mas nueva.
func estrellas_de(e: Combatant) -> Array:
	var out: Array = []
	for clase in _orden_estrellas.get(e, []):
		var ch: Dictionary = _charcos.get(clave_charco(int(clase), _cod(e)), {})
		if not ch.is_empty():
			out.append((ch["f"] as CombatFormas.Forma).centro)
	return out


# LA LLUVIA DE ESTRELLAS (AbilityData.estrellas_fugaces): las fugaces caen en sus puntos del circulo que solto
# (ultima_forma_enemigo; los puntos salen de la forma, como los dibuja AbisalAire) y a cada uno de los tuyos le pega cada
# una que le caiga cerca. [{c, escala, golpes}], el que mas se lleva el primero.
func reparto_lluvia(e: Combatant, ab: AbilityData) -> Array:
	var f = ultima_forma_enemigo
	if f == null:
		return []
	f.tramos = ab.estrellas_fugaces   # (cuantas: el dibujo y el reparto las sacan de aqui)
	var pts: Array = AbisalAire.puntos_lluvia(f, ab.estrellas_fugaces)
	var out: Array = []
	for al in _pantalla._aliados_vivos():
		var caja: Rect2 = bulto_de(al)
		var n: int = 0
		for p in pts:
			var q := Vector2(clampf(p.x, caja.position.x, caja.end.x), clampf(p.y, caja.position.y, caja.end.y))
			if q.distance_to(p) <= ab.fugaz_radio:
				n += 1
		if n > 0:
			out.append({"c": al, "escala": 1.0, "golpes": n})
	out.sort_custom(func(a, b): return int(a["golpes"]) > int(b["golpes"]))
	return out


# ¿Toca el rayo de 'a' a 'b' (de 'ancho') el cuerpo de 'c'? (la misma regla que las huellas: su cuerpo tal como se ve)
func _rayo_toca(c: Combatant, a: Vector2, b: Vector2, ancho: float) -> bool:
	if a.distance_to(b) < 0.5:
		return false
	return CombatFormas.linea(a, (b - a).normalized(), a.distance_to(b), ancho).toca(bulto_de(c))


# Los rayos de la CONSTELACION: de cada estrella a la siguiente (de la mas vieja a la mas nueva) y de la ultima a sus pies.
# [] si no tiene estrellas bastantes.
func rayos_constelacion(e: Combatant, ab: AbilityData) -> Array:
	var pts: Array = estrellas_de(e)
	if pts.size() < maxi(2, ab.min_estrellas):
		return []
	pts.append(pies_de(e))
	var out: Array = []
	for i in pts.size() - 1:
		out.append([pts[i], pts[i + 1]])
	return out


# ¿Le sirve la Constelacion ahora? (tiene estrellas y algun rayo cruza a alguno de los tuyos)
func constelacion_pilla(e: Combatant, ab: AbilityData) -> bool:
	for r in rayos_constelacion(e, ab):
		for al in _pantalla._aliados_vivos():
			if _rayo_toca(al, r[0], r[1], ab.rayo_ancho):
				return true
	return false


# EL REPARTO DE LOS RAYOS (la Constelacion y la Mirada estelar), con su dibujo (un AbisalAire por rayo, en todas las
# maquinas). [{c, escala, golpes}], el principal el primero.
#  - CONSTELACION: a quien cruce un rayo, un golpe (aunque cruce varios).
#  - MIRADA: un rayo de el a su PRESA (la que fijo al cargar; si ya no esta, 'victima' o la mas cercana) y uno de cada
#    estrella a ella. La presa se lleva un golpe por rayo que le llega; el primero que se ponga DELANTE en el rayo
#    principal se lo come (golpe entero) y la presa no; los demas que crucen un rayo, rayo_otros de golpe por rayo.
func reparto_rayos(e: Combatant, ab: AbilityData, victima: Combatant = null) -> Array:
	var arena: ArenaCombate = _arena()
	var rayos: Array = []   # [desde, hasta, es_principal]
	var presa: Combatant = null
	if ab.constelacion:
		for r in rayos_constelacion(e, ab):
			rayos.append([r[0], r[1], false])
	elif ab.mirada:
		presa = _presas_carga.get(e)
		olvidar_carga(e)   # su marca se va con el disparo
		if presa == null or not presa.is_alive():
			presa = victima if victima != null and victima.is_alive() else null
		if presa == null:
			var mejor_d: float = INF
			for al in _pantalla._aliados_vivos():
				var d: float = pies_de(al).distance_to(pies_de(e))
				if d < mejor_d:
					mejor_d = d
					presa = al
		if presa == null:
			return []
		var meta: Vector2 = pies_de(presa)
		rayos.append([pies_de(e), meta, true])
		for p in estrellas_de(e):
			rayos.append([p, meta, false])
		_encarar(e, meta)
	var golpes: Dictionary = {}   # Combatant -> golpes enteros
	var escala: Dictionary = {}   # Combatant -> lo que se lleva de rayos ajenos
	for r in rayos:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var hasta: Vector2 = b
		if ab.mirada and bool(r[2]):
			# EL RAYO PRINCIPAL se lo come el primero que se ponga en medio.
			var tapa: Combatant = null
			var tapa_d: float = INF
			for al in _pantalla._aliados_vivos():
				if al == presa:
					continue
				var d2: float = pies_de(al).distance_to(a)
				if d2 < a.distance_to(b) and d2 < tapa_d and _rayo_toca(al, a, b, ab.rayo_ancho):
					tapa = al
					tapa_d = d2
			var quien: Combatant = tapa if tapa != null else presa
			golpes[quien] = int(golpes.get(quien, 0)) + 1
			hasta = pies_de(quien)
		else:
			for al in _pantalla._aliados_vivos():
				if al == presa:
					continue
				if _rayo_toca(al, a, b, ab.rayo_ancho):
					if ab.constelacion:
						golpes[al] = 1
					else:
						escala[al] = float(escala.get(al, 0.0)) + ab.rayo_otros
			if presa != null:
				golpes[presa] = int(golpes.get(presa, 0)) + 1
		# EL DIBUJO del rayo (y a los espejos, como cualquier suelo).
		var f := CombatFormas.linea(a, (hasta - a).normalized(), maxf(a.distance_to(hasta), 1.0), ab.rayo_ancho)
		var tipo: int = SueloRoto.Tipo.ABISAL_MIRADA if ab.mirada else SueloRoto.Tipo.ABISAL_RAYO
		var sem: int = randi()
		if arena != null and _pantalla._fx != null:
			_pantalla._fx.pedir_suelo(arena, f, tipo, sem, 0.0)
		_pantalla.espejo._apuntar_suelo_red(tipo, f, sem, 0.0)
	var out: Array = []
	if presa != null and golpes.has(presa):
		out.append({"c": presa, "escala": 1.0, "golpes": int(golpes[presa])})
	for c in golpes:
		if c != presa:
			out.append({"c": c, "escala": 1.0 + float(escala.get(c, 0.0)), "golpes": int(golpes[c])})
	for c in escala:
		if not golpes.has(c):
			out.append({"c": c, "escala": float(escala[c]), "golpes": 1})
	return out


# Al empezar el turno de un enemigo: SUS charcos se secan un turno (y los de los que ya cayeron, en el turno del primer
# enemigo vivo: si no, con tres en pie, la nube del que revento duraba un tercio).
func charcos_turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo:
		return
	var primero_vivo: Combatant = null
	for x in _pantalla._enemies:
		if (x as Combatant).is_alive():
			primero_vivo = x
			break
	for clave in _charcos.keys():
		if not _charcos.has(clave):
			continue
		var ch: Dictionary = _charcos[clave]
		var dueno: Combatant = ch["dueno"]
		# (24/11) LA NUBE DEL JUGADOR (Humo espeso): al enemigo que empieza su turno dentro, su estado (la Ceguera). Se
		# seca en el turno de su dueño (charcos_empezar_turno); aqui solo si su dueño ya cayo.
		# (02/12) TEMBLOR QUE SIGUE: al que empieza su turno dentro, su parte del golpe y el Lento otra vez.
		if String(ch.get("grande", "")) == "temblor" and e.is_alive() and dueno.is_alive() and (ch["f"]).toca(bulto_de(e)):
			var ab_t: AbilityData = ch["ab"]
			var dicho: String = _pantalla.habilidades.grandes.golpe_de_zona(dueno, ab_t, e, ab_t.temblor_sigue, "el suelo tiembla")
			if e.is_alive() and not e.es_inmune(StatusEffects.Id.LENTO):
				e.apply_status(StatusEffects.Id.LENTO)
			if dicho != "":
				_pantalla._set_log(dicho + " y le pesan las piernas.")
		# (03/12) SIGUE LLOVIENDO (Lluvia de flechas): al que empieza su turno dentro le cae otra flecha.
		if String(ch.get("grande", "")) == "lluvia" and (ch["ab"] as AbilityData).lluvia_turnos > 0 and e.is_alive() \
				and dueno.is_alive() and (ch["f"]).toca(bulto_de(e)):
			var ab_ll: AbilityData = ch["ab"]
			var cae: String = _pantalla.habilidades.grandes.golpe_de_zona(dueno, ab_ll, e,
				1.0 / float(maxi(1, ab_ll.num_golpes(1, 1))), "le cae otra flecha")
			_pantalla.habilidades.tiro.clavar(dueno, e)
			if cae != "":
				_pantalla._set_log(cae + ".")
		if ch.get("jugador", false):
			var ab_n: AbilityData = ch["ab"]
			if e.is_alive() and pies_de(e).distance_to(ch["f"].centro) <= float(ch["f"].radio) + radio_pisa(e) * 0.5 \
					and ab_n.nube_estado >= 0 and not e.es_inmune(ab_n.nube_estado) \
					and randf() < StatusEffects.prob_final(ab_n.nube_prob, dueno, e, ab_n.nube_estado):
				e.apply_status(ab_n.nube_estado)
				_pantalla._set_log("%s no ve nada entre el humo." % _pantalla._etq(e))
			if dueno.is_alive():
				continue
		# LAS ESTRELLAS duran la pelea; las de uno que ya cayo se apagan (eran suyas).
		if ch.get("estrella", false):
			if not dueno.is_alive():
				_quitar_estrella(dueno, int(ch["clase"]))
			continue
		if dueno != e and (dueno.is_alive() or e != primero_vivo):
			continue
		ch["turnos"] = int(ch["turnos"]) - 1
		if int(ch["turnos"]) <= 0:
			if ch.get("burbuja", false):
				_reventar_burbuja(clave)
				continue
			# (07/10) LOS PEDAZOS del destronado que nadie ha aplastado se le vuelven a juntar: le curan.
			if int(ch.get("pieza", 0)) == AbilityData.Pieza.PEDAZO and dueno.is_alive():
				_reabsorber_pedazo(clave)
				continue
			_charcos.erase(clave)
			_anotar_huella_red(dueno, int(ch["clase"]), null, 0.0)
			_secar_charco_vis(clave)
			continue
		var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
		_anotar_huella_red(dueno, int(ch["clase"]), ch["f"], queda)
		_charco_visible(clave, ch["f"], queda, dueno)


# UN PEDAZO VUELVE A EL (07/10, el Rey destronado): se va del suelo y le cura pieza_cura de su vida (3 %), con su
# destello encima.
func _reabsorber_pedazo(clave: String) -> void:
	var ch: Dictionary = _charcos.get(clave, {})
	if ch.is_empty():
		return
	var dueno: Combatant = ch["dueno"]
	var ab: AbilityData = ch["ab"]
	# Se le ve volver: se desliza hasta sus pies (y no se seca donde estaba).
	var vis = _charco_vis.get(clave)
	if vis != null and is_instance_valid(vis) and vis.has_method("volver_a"):
		vis.volver_a(pies_de(dueno))
		_charco_vis.erase(clave)
	_quitar_pieza(clave)
	var cura: float = dueno.max_hp * ab.pieza_cura
	dueno.heal(cura)
	_pantalla.efectos._fx_golpe(dueno, dueno, 0.0, false, false, Elementos.Elemento.NINGUNO,
		CombatFX.Estilo.PASIVA_DESTELLO, 0.6, true)
	_pantalla._log_extra("🫧 Un pedazo de %s se le vuelve a juntar y recupera %s de vida" % [_pantalla._etq(dueno), _pantalla._n(cura)])
	_pantalla._update_hp()


# Al empezar el turno de uno de los tuyos (en quien lleva la pelea): si empieza dentro, lo pisa.
func charcos_empezar_turno(c: Combatant) -> void:
	if _pantalla._espejo or c == null:
		return
	_pisado.erase(c)   # turno nuevo: cada charco se puede volver a pisar
	_segados.erase(c)  # y cada Zona de siega puede volver a cortarle
	_desde_charco[c] = pies_de(c)
	_pisar_si(c, pies_de(c), pies_de(c))
	# (24/11) SU NUBE DE HUMO (Humo espeso) se seca un turno en el suyo.
	for clave in _charcos.keys():
		var ch: Dictionary = _charcos.get(clave, {})
		if ch.is_empty() or not ch.get("jugador", false) or ch["dueno"] != c:
			continue
		ch["turnos"] = int(ch["turnos"]) - 1
		if int(ch["turnos"]) <= 0:
			_charcos.erase(clave)
			_anotar_huella_red(c, int(ch["clase"]), null, 0.0)
			_secar_charco_vis(clave)
		else:
			var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
			_anotar_huella_red(c, int(ch["clase"]), ch["f"], queda)
			_charco_visible(clave, ch["f"], queda, c)


# Al cerrar su accion: lo que ha andado desde el principio del turno (en linea recta), por encima de un charco.
func charcos_tras_andar(c: Combatant) -> void:
	if _pantalla._espejo or c == null or not _desde_charco.has(c):
		return
	_pisar_si(c, _desde_charco[c], pies_de(c))
	_zona_siega(c, _desde_charco[c], pies_de(c))
	_desde_charco[c] = pies_de(c)


# ------------------------------------------------------------
#  LA SEGADORA MUTANTE (05/11; plan elegant-popping-firefly)
# ------------------------------------------------------------
# ZONA DE SIEGA (la de sierra, Combatant.zona_siega): quien ENTRE o SE MUEVA dentro de su alcance se lleva un tajo de
# zona_siega x su golpe, fuera de turno, UNA VEZ POR TURNO SUYO. Como los charcos: lo andado (a-b, en recta) al cerrar
# su accion; quedarse quieto dentro no cuenta. Solo quien lleva la pelea (el golpe viaja como cualquier otro).
var _segados: Dictionary = {}   # Combatant (de los tuyos) -> {Combatant (la segadora): true} en este turno suyo

func _zona_siega(c: Combatant, a: Vector2, b: Vector2) -> void:
	if not c.is_alive() or not _pantalla._aliados.has(c) or a.distance_to(b) < 2.0:
		return
	var ya: Dictionary = _segados.get(c, {})
	for e in _pantalla._enemies:
		var en: Combatant = e
		if en.zona_siega <= 0.0 or not en.is_alive() or ya.has(en) or cuerpo_de(en) == null or not en.puede_atacar():
			continue
		# El hueco de su cuerpo al camino, como el del alcance (borde a borde).
		var p: Vector2 = pies_de(en)
		var cerca: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
		var su_medio: float = maxf(bulto_de(en).size.x, bulto_de(en).size.y) * 0.5
		if cerca.distance_to(p) - su_medio - radio_pisa(c) * 0.5 > alcance_de(en):
			continue
		ya[en] = true
		_segados[c] = ya
		_pantalla.enemigos.tajo_zona_siega(en, c)
		if not c.is_alive():
			return


# Los de los tuyos (vivos, sin contar a 't') que estan en la linea que SIGUE detras de 't' en la direccion del golpe de
# 'e': 'largo' px desde el borde de su cuerpo, 'ancho' de ancho. La usan los cortes de viento del Vendaval rojo.
func en_linea_detras(e: Combatant, t: Combatant, largo: float, ancho: float) -> Array:
	var out: Array = []
	if e == null or t == null or cuerpo_de(e) == null or cuerpo_de(t) == null:
		return out
	var dir: Vector2 = pies_de(t) - pies_de(e)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var r: Rect2 = bulto_de(t)
	var sale: float = maxf(r.size.x, r.size.y) * 0.5
	var f = CombatFormas.linea(pies_de(t) + dir * sale, dir, largo, ancho)
	var bando: Array = _pantalla._aliados if _pantalla._aliados.has(t) else _pantalla._enemies
	for o in bando:
		if o != t and (o as Combatant).is_alive() and cuerpo_de(o) != null and f.toca(bulto_de(o)):
			out.append(o)
	return out


# LA NUBE DE INFECCION (09/11, el Aventurero florecido): el enemigo que EMPIEZA SU TURNO dentro de una nube cuya habilidad
# infecta a los suyos (AbilityData.infecta_suyos) tira esa prob. de quedar INFECTADO. A los tuyos ya les llega por el
# charco de siempre (sus efectos).
func nube_infecta(c: Combatant) -> void:
	if _pantalla._espejo or c == null or not c.is_alive() or not _pantalla._enemies.has(c) or cuerpo_de(c) == null:
		return
	for clave in _charcos.keys():
		var ch: Dictionary = _charcos[clave]
		var ab: AbilityData = ch.get("ab")
		if ab == null or ab.infecta_suyos <= 0.0 or ch.get("dueno") == c or not ch["f"].toca(bulto_de(c)):
			continue
		if _pantalla.enemigos.infectar(c, ab.infecta_suyos):
			_pantalla._log_extra("🦠 %s respira las esporas y se le meten dentro." % _pantalla._etq(c))
		return


# Un charco que acaba de aparecer (la nube de quien revienta al morir): lo respira ya quien este dentro, con la misma
# regla de una vez por turno y por charco. Desde donde esta: no lo cuenta como andado.
func charcos_al_nacer() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._aliados:
		if c.is_alive():
			_pisar_si(c, pies_de(c), pies_de(c))


func _pisar_si(c: Combatant, a: Vector2, b: Vector2) -> void:
	if not c.is_alive() or not _pantalla._aliados.has(c):
		return
	# UNA VEZ POR TURNO Y POR CHARCO (06/10, el rastro de pinchos: "la primera vez que lo pisas por turno").
	var ya: Dictionary = _pisado.get(c, {})
	for clave in _charcos.keys():
		if ya.has(clave) or not _charcos.has(clave):
			continue
		var ch: Dictionary = _charcos[clave]
		var f = ch["f"]
		if ch.get("estrella", false) or ch.get("jugador", false):
			continue   # las estrellas no se pisan: son piezas de sus ataques; la nube de humo es de los tuyos
		var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
		if ch.get("burbuja", false):
			# LA BURBUJA: si la atraviesas, te revienta encima (y ya no esta).
			var cerca_b: Vector2 = Geometry2D.get_closest_point_to_segment(f.centro, a, b)
			if cerca_b.distance_to(f.centro) <= f.radio + radio_pisa(c) * 0.5 and c.is_alive():
				_reventar_burbuja(clave, c)
			continue
		if f.tipo == CombatFormas.Tipo.LINEA:
			# EL RASTRO: lo que has andado (a-b) contra la linea que dejo.
			var pq: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, f.origen,
				f.origen + f.dir * f.largo)
			if pq[0].distance_to(pq[1]) > f.ancho * 0.5 * lerpf(0.6, 1.0, queda) + radio_pisa(c) * 0.5:
				continue
		else:
			var cerca: Vector2 = Geometry2D.get_closest_point_to_segment(f.centro, a, b)
			if cerca.distance_to(f.centro) > BestiaAire.radio_charco(f, queda) + radio_pisa(c) * 0.5:
				continue
		ya[clave] = true
		_pisado[c] = ya
		var dueno: Combatant = ch["dueno"]
		var ab: AbilityData = ch["ab"]
		# Sus estados: los del charco si los trae (la baba frena) o los de la habilidad (la Savia envenena). SI LO PISAS,
		# PRENDE (lo dijo el usuario): la probabilidad de su ficha sube a segura; tu resistencia a estados sigue contando.
		var ab_ef: AbilityData = ab
		if not ab.charco_efectos.is_empty():
			if not ch.has("ab_ef"):
				var copia: AbilityData = ab.duplicate()
				copia.efectos = ab.charco_efectos
				ch["ab_ef"] = copia
			ab_ef = ch["ab_ef"]
		var p_max: float = 0.01
		for a_e in ab_ef.efectos:
			p_max = maxf(p_max, float(a_e.prob))
		var puestos: Array = _pantalla.enemigos._enemy_tirar_efectos(dueno, ab_ef, c, 1.0, "objetivo", 1.0 / p_max)
		# EL DAÑO al pisarlo (el rastro de pinchos: el 50 % de su ataque).
		var dano_txt: String = ""
		if ab.charco_dano > 0.0:
			var dano: float = dueno.atk() * ab.charco_dano
			c.take_damage(dano)
			dano_txt = " (%d de daño)" % roundi(dano)
		# La nube no se pisa: se respira.
		_pantalla._set_log("🧪 %s %s %s%s%s." % [c.nombre, "respira" if ab.charco_estilo in [2, 5, 7] else "pisa", ab.charco_texto,
			dano_txt, (": " + ", ".join(puestos)) if not puestos.is_empty() else (" y aguanta" if dano_txt.is_empty() else "")])
		# (07/10) LAS PIEZAS del destronado se acaban al pisarlas: lo aplastas (y ya no se le puede volver a juntar).
		if int(ch.get("pieza", 0)) != AbilityData.Pieza.NINGUNA:
			_quitar_pieza(clave)
		_pantalla._update_hp()


# Lo que se ve de un charco: lo crea si no esta y le dice lo que le queda (se encoge y apaga al secarse). 'dueno' da
# el COLOR de la baba (el de su slime, el del piso).
func _charco_visible(clave: String, f, queda: float, dueno: Combatant = null) -> void:
	var arena: ArenaCombate = _arena()
	if arena == null or f == null:
		return
	var n = _charco_vis.get(clave)
	var vivo: bool = n != null and (n is Array or is_instance_valid(n))
	if not vivo:
		var estilo: int = roundi(f.apertura)
		if estilo == 3 or estilo == 4:
			# LA BABA de las mutaciones del slime (06/10: "tendria que ser un charco UNICO y que sea god"): una sola
			# mancha, el rastro alargado o el charco redondo, con sus pinchos si los lleva (BabaSuelo).
			n = SlimeAire.baba_pixel(arena, f, _color_de(dueno), estilo == 4)
		elif f.tipo == CombatFormas.Tipo.LINEA:
			# EL RASTRO: una fila de charquitos a lo largo de lo que recorrio.
			var lista: Array = []
			# (solapados: con el ancho del slime, separados salian dos manchas gordas)
			var r: float = maxf(f.ancho * 0.45, 6.0)
			var pasos: int = maxi(1, ceili(f.largo / (r * 0.75)))
			for i in pasos:
				var fi := CombatFormas.circulo(f.origen + f.dir * f.largo * (float(i) + 0.5) / float(pasos), r)
				fi.apertura = f.apertura
				var b: PiezaPixel = BestiaAire.charco(arena, fi, hash(clave) + i, BestiaAire.T_SAVIA_CAE * 0.3 * i / pasos)
				_vestir_charco(b, estilo, dueno)
				lista.append(b)
			n = lista
		# La telaraña (charco_estilo 1), la nube de esporas (2), la baba (3, 4) o el charco de savia de siempre.
		elif estilo == 1:
			n = InsectoAire.red(arena, f, hash(clave), InsectoAire.T_TELA_CAE)
		elif estilo == 2:
			# (10/11) LA DEL MICONIDO, en pixel y sin rejilla: la nube del venenoso, parda, de luz o de seta segun cual sea.
			var cu_d: Node2D = cuerpo_de(dueno) if dueno != null else null
			if cu_d != null and _de_los_miconidos(cu_d):
				var col_n: Color = {"normal": Color8(176, 148, 104), "campana": Color8(120, 232, 214),
					"florecido": Color8(236, 150, 60)}[_cual_miconido(cu_d)]
				n = SlimeAire.nube_pixel(arena, f, col_n, SimaAire.T_NUBE_SALE)
			else:
				n = SimaAire.nube(arena, f, hash(clave), SimaAire.T_NUBE_SALE)
		elif estilo == 5:
			# LA NUBE DE MIASMA (06/10, el miasma y el pestilente): la misma nube, del color de su slime.
			n = SlimeAire.nube_pixel(arena, f, _color_de(dueno), SimaAire.T_NUBE_SALE)
		elif estilo == 7:
			# LA NUBE DE CENIZA (06/10, la ceniza y brasa): la misma nube, gris ceniza.
			n = SlimeAire.nube_ceniza_pixel(arena, f, SimaAire.T_NUBE_SALE)
		elif estilo == 6:
			# LA BURBUJA FLOTANTE (06/10, el pestilente): sale volando de sus pies (f.origen) y flota hasta que revienta.
			n = SlimeAire.burbuja_pixel(arena, f, _color_de(dueno))
		elif estilo == 8:
			# LA ESTRELLA del cielo nocturno y el de mil ojos (06/10): la que deja al moverse.
			n = AbisalAire.estrella(arena, f, hash(clave))
		elif estilo == 9 or estilo == 10:
			# (07/10, el Rey destronado) LA ESQUIRLA CLAVADA de su corona y EL PEDAZO de su gel (ReyAire.pieza).
			n = ReyAire.pieza(arena, f, ReyAire.Modo.CLAVADA if estilo == 9 else ReyAire.Modo.PEDAZO, _color_de(dueno),
				hash(clave))
		else:
			n = BestiaAire.charco(arena, f, hash(clave), BestiaAire.T_SAVIA_CAE)
			_vestir_charco(n, estilo, dueno)
		_charco_vis[clave] = n
	if n is Array:
		for b in n:
			if is_instance_valid(b):
				b.set("queda", queda)
	else:
		n.set("queda", queda)


# LA BABA (06/10, el slime brotado y el brotado punzante): el charco de siempre, del color de SU slime y, el de pinchos,
# sembrado de puas de cristal.
func _vestir_charco(b, estilo: int, dueno: Combatant) -> void:
	if b != null and estilo == 11:
		BestiaAire.vestir_savia_negra(b)   # (03/11) la Savia negra del Espantajo
		return
	if b == null or (estilo != 3 and estilo != 4):
		return
	BestiaAire.vestir_baba(b, _color_de(dueno), estilo == 4)


# El color de SU slime (el del piso), para su baba.
func _color_de(dueno: Combatant) -> Color:
	if dueno != null and dueno.sprite_res != "" and ResourceLoader.exists(dueno.sprite_res):
		var ed: EnemyData = load(dueno.sprite_res) as EnemyData
		if ed != null:
			return ed.color_visual(dueno.sprite_t)
	return Color(0.85, 0.2, 0.2)


func _secar_charco_vis(clave: String) -> void:
	var n = _charco_vis.get(clave)
	_charco_vis.erase(clave)
	if n is Array:
		for b in n:
			if is_instance_valid(b):
				b.call("secar")
	elif n != null and is_instance_valid(n):
		n.call("secar")


# LAS RAICES QUE ATAN (29/09, decision del usuario): mientras alguien este Enraizado se le ven enroscadas en las
# piernas (BestiaAire.atado); al soltarle, se hunden. Se mira cada fotograma el estado, que ya viaja al espejo
# (Combatant.enraizado mira puertas_remotas): lo ven todos sin mandar nada.
var _raices: Dictionary = {}   # Combatant -> BestiaAire

func _tick_raices() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	var todos: Array = []
	todos.append_array(_pantalla._aliados)
	todos.append_array(_pantalla._enemies)
	for c in todos:
		# (el Resinado tambien enraiza, pero lo suyo es el cepo de ambar: TacticoTrent)
		var atado: bool = (c as Combatant).is_alive() and (c as Combatant).enraizado() and cuerpo_de(c) != null \
			and not (c as Combatant).has_status(StatusEffects.Id.RESINADO) and not (c as Combatant).has_status(StatusEffects.Id.IMANTADO)
		var n = _raices.get(c)
		# EL DEL MICELIO (30/09): lo marca el Latigazo al pegar (_on_dibujo_mapa), con el color del miconido.
		var micelio = cuerpo_de(c).get_meta("atado_micelio") if cuerpo_de(c) != null and cuerpo_de(c).has_meta("atado_micelio") else null
		if atado:
			if n == null or not is_instance_valid(n):
				if micelio is Color:
					# (10/11) en pixel, el de la lamina del miconido (sale, dura en bucle y se va)
					n = PiezaPixel.crear(arena, "miconido", "atado_sale", "atado_dura", "atado_vete", pies_de(c))
					if n == null:
						n = SimaAire.atado(arena, bulto_de(c), pies_de(c), micelio, _cod(c))
				else:
					n = BestiaAire.atado(arena, bulto_de(c), pies_de(c), _cod(c))
				_raices[c] = n
			n.call("seguir", bulto_de(c), pies_de(c))
		elif n != null:
			_raices.erase(c)
			if cuerpo_de(c) != null:
				cuerpo_de(c).remove_meta("atado_micelio")
			if is_instance_valid(n):
				n.call("secar")


# EL OLOR A SANGRE (30/09, la pasiva del acechador): mientras haya un acechador vivo en la pelea, a cada uno de los
# tuyos que sangra le sube un hilo de vaho rojo (FieraAire.vaho): "a este lo huele". Como las raices, se mira el estado
# cada fotograma (el sangrado ya viaja al espejo) y lo ven todos sin mandar nada.
var _olor: Dictionary = {}   # Combatant -> cuando sale su siguiente mota (ms)
# (20/11, en pixel: la lamina aprobada del acechador) ya no es un hilo de vaho: de quien sangra salen MOTAS ROJAS que vuelan
# ondulando al HOCICO del acechador que lo huele (el mas cercano). Cada pocas decimas, una.
const OLOR_CADA := Vector2(0.35, 0.6)
const OLOR_VUELO := 0.9
const OLOR_ARCO := 9.0

func _tick_olor() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	var huelen: Array = []
	for e in _pantalla._enemies:
		if (e as Combatant).is_alive() and (e as Combatant).olor_sangre_mult != 1.0 and cuerpo_de(e) != null \
				and not (e as Combatant).en_sombras():
			huelen.append(e)
	var ahora: int = Time.get_ticks_msec()
	for c in _pantalla._aliados:
		var sangra: bool = not huelen.is_empty() and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.SANGRADO) and cuerpo_de(c) != null
		if not sangra:
			_olor.erase(c)
			continue
		if ahora < int(_olor.get(c, 0)):
			continue
		_olor[c] = ahora + int(randf_range(OLOR_CADA.x, OLOR_CADA.y) * 1000.0)
		var pies_c: Vector2 = pies_de(c)
		var cerca: Combatant = huelen[0]
		for e in huelen:
			if pies_de(e).distance_squared_to(pies_c) < pies_de(cerca).distance_squared_to(pies_c):
				cerca = e
		var b: Rect2 = bulto_de(cerca)
		var hocico: Vector2 = Vector2(b.end.x if pies_c.x > pies_de(cerca).x else b.position.x, b.get_center().y)
		var desde: Vector2 = bulto_de(c).get_center() + Vector2(randf_range(-3.0, 3.0), randf_range(-4.0, 2.0)) * CELDA_PX
		var m: EfectoPixel = EfectoPixel.lanzar(arena, "acechador", "olor_entra", hocico, 0, null, OLOR_VUELO, -1.0, 1.0)
		if m != null:
			m.poner_vuelo("acechador", "olor", desde, hocico, OLOR_ARCO * CELDA_PX * randf_range(0.6, 1.4), OLOR_VUELO)


# LA CARNE QUE SE CIERRA (30/09, la pasiva de la aberracion): cuando se cura (su vida sube), las pustulas sobre ella;
# y mientras la luz le corta la cura (regen_cortada, que viaja al espejo), las grietas doradas. Se mira el estado cada
# fotograma, como el olor: lo ven todos sin mandar nada.
var _carne_vida: Dictionary = {}   # Combatant -> la vida del fotograma anterior
var _grietas: Dictionary = {}      # Combatant -> FieraAire

func _tick_carne() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		var c: Combatant = e
		if c.regen_turno <= 0.0:
			continue
		var vivo: bool = c.is_alive() and cuerpo_de(c) != null
		var antes: float = float(_carne_vida.get(c, c.current_hp))
		_carne_vida[c] = c.current_hp
		# (13/11) EN PIXEL: las pustulas y las grietas doradas de su lamina, sobre el centro de su sprite y siguiendole.
		var ritmo_c: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
		if vivo and c.current_hp > antes + 0.5:
			EfectoPixel.lanzar(arena, "aberracion", "carne", EfectoPixel.centro_sprite(cuerpo_de(c), bulto_de(c).get_center()),
				0, cuerpo_de(c), 0.0, -1.0, ritmo_c)
		var n = _grietas.get(c)
		if vivo and c.regen_cortada > 0:
			if n == null or not is_instance_valid(n):
				n = EfectoPixel.lanzar(arena, "aberracion", "grietas",
					EfectoPixel.centro_sprite(cuerpo_de(c), bulto_de(c).get_center()), 0, cuerpo_de(c), 0.0, -1.0, ritmo_c)
				_grietas[c] = n
		elif n != null:
			_grietas.erase(c)
			if is_instance_valid(n):
				(n as Node).queue_free()


func _quitar_carne() -> void:
	for c in _grietas.keys():
		var n = _grietas[c]
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_grietas.clear()
	_carne_vida.clear()


func _quitar_olor() -> void:
	_olor.clear()   # (20/11) las motas son efectos sueltos que se acaban solos


func _quitar_raices() -> void:
	for c in _raices.keys():
		var n = _raices[c]
		if n != null and is_instance_valid(n):
			n.call("secar")
	_raices.clear()


# Al acabar la pelea no queda ninguno.
func olvidar_charcos() -> void:
	for clave in _charco_vis.keys():
		_secar_charco_vis(clave)
	_charcos.clear()
	_orden_estrellas.clear()
	_pisado.clear()
	_segados.clear()
	_desde_charco.clear()


# ROJO = ENEMIGO (decidido con el usuario el 28/09): las nuestras van en frios, del color de nuestro
# circulo de movimiento, para que una huella roja en el suelo se lea siempre como "apartate".
const COLOR_APUNTE := Color(0.45, 0.85, 1.0)
const COLOR_CARGA := Color(0.35, 0.5, 1.0)
const COLOR_ESCUDAZO := Color(0.95, 0.95, 1.0)   # la linea del escudazo, dentro de la del tajo
const COLOR_ENEMIGO := Color(1.0, 0.3, 0.25)


# EL TURNO SE HA IDO: se eligio accion, o se lo ha llevado otra cosa (huyo, cayo).
func _turno_acabado() -> bool:
	return _pantalla._state != _pantalla.State.WAITING_PLAYER or _pantalla._player != _quien \
		or not is_instance_valid(_cuerpo)


func _tick_moviendo(delta: float) -> void:
	if _turno_acabado():
		_terminar()
		return
	var arena: ArenaCombate = _arena()
	_vigilar_alcance()
	# SE ANDA con la barra de acciones delante, en el menu de habilidades y APUNTANDO una: recolocarse
	# mientras eliges como golpear es justo lo que hace falta (lo pidio el usuario: tener que volver
	# atras del todo para dar dos pasos y volver a elegir la habilidad era un engorro). No en los
	# demas submenus (hechizos, objetos).
	var en_menu: bool = (_pantalla._actions_box != null and _pantalla._actions_box.visible) \
		or (_pantalla._ability_box != null and _pantalla._ability_box.visible) or _apuntando != null
	# (24/11) eligiendo adonde te escabulles no se anda: el golpe ya esta elegido desde donde estas.
	var puede: bool = _radio > 0.0 and en_menu and not _eligiendo_retirada
	var dir: Vector2 = Vector2.ZERO
	if puede:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		# El joystick de la pantalla manda cuando hay un dedo puesto (igual que en player.gd).
		if Tactil.activo and Tactil.eje != Vector2.ZERO:
			dir = Tactil.eje
	if dir == Vector2.ZERO:
		if _andando:
			_andando = false
			# Apuntando, al pararte te GIRAS hacia el raton (lo pidio el usuario): es lo que vas a golpear.
			if _apuntando != null:
				_animar(_cuerpo, _raton_en_mundo() - _cuerpo.global_position, false)
				_pillados_vistos = -1   # que el letrero vuelva a decir a cuantos pilla
				_refrescar_apunte(_raton_en_mundo())
			else:
				_animar(_cuerpo, _mirada_de(_cuerpo), false)
		return
	var antes: Vector2 = _cuerpo.global_position
	# A x2 TAMBIEN TU (05/11, el jefe: "todo va a x2 menos el personaje cuando anda"): el paso va con el
	# reloj de la pelea, como el enemigo que se acerca (_tick_acercarse). El circulo no cambia: solo llegas antes.
	var nueva: Vector2 = paso(antes, dir.limit_length(1.0) * VEL_PASEO * delta * _pantalla._vel_pelea, _inicio, _radio,
		_dentro(arena), _puede_estar.bind(_cuerpo))
	_colocar(_quien, _cuerpo, nueva)
	_andando = true
	# Apuntando, la huella viene contigo, pero el personaje ANDA de verdad, mirando hacia donde va (lo pidio
	# el usuario: antes miraba al raton y se le pedian dos poses por fotograma, quieto y andando, y la de
	# andar volvia a empezar cada vez: se quedaba tieso). Al pararse se gira hacia el raton.
	if _apuntando != null:
		_refrescar_apunte(_raton_en_mundo())
	_animar(_cuerpo, dir, true)


# LOS BOTONES CAMBIAN SEGUN ANDAS: al entrar en el alcance de alguien, Atacar se enciende; al salir
# de todos, se apaga. Pegado al muro, Pasar se vuelve Huir. Solo se repintan cuando algo cambia
# (tambien si pulsas a otro enemigo), no cada fotograma: _refresh_actions reescribe los tooltips de
# toda la barra.
var _alcance_visto: Array = []

func _vigilar_alcance() -> void:
	_quien.quieto_ahora = quieto(_quien)   # (03/12) PLANTADO mientras andas: Pie en el estribo (Virote pesado) cambia de precio
	var ahora: Array = [_pantalla._target_idx, llega(_quien, _pantalla._objetivo()), llega_a_alguno(_quien),
		en_el_borde(), _quien.quieto_ahora]
	if ahora != _alcance_visto:
		_alcance_visto = ahora
		if _pantalla._actions_box != null and _pantalla._actions_box.visible:
			_pantalla._refresh_actions()


# EL PASO, puro y sin nodos, para poder probarlo solo (tools/prueba_tactico_turno).
#
#   desde    donde esta           mov      lo que quiere andar este fotograma
#   inicio   el centro del circulo radio   hasta donde puede alejarse de el
#   dentro   el rectangulo por el que se puede andar (la arena menos su borde)
#   puede    Callable(p) -> bool: si ese punto se pisa (suelo, y nadie encima)
#
# LAS DOS PAREDES SON BLANDAS: ni el circulo ni la arena te frenan en seco, te DEVUELVEN a su borde,
# asi que empujar contra ellos te hace resbalar a lo largo en vez de pararte. La roca si es dura: si
# el punto no se pisa se prueba cada eje por separado (deslizar por la pared), y si ninguno vale, no
# se mueve.
static func paso(desde: Vector2, mov: Vector2, inicio: Vector2, radio: float, dentro: Rect2,
		puede: Callable) -> Vector2:
	for intento in [mov, Vector2(mov.x, 0.0), Vector2(0.0, mov.y)]:
		if (intento as Vector2).is_zero_approx():
			continue
		var p: Vector2 = _acotar(desde + intento, inicio, radio, dentro)
		if p.distance_squared_to(desde) < 0.0001:
			continue
		if puede.call(p):
			return p
	return desde


static func _acotar(p: Vector2, inicio: Vector2, radio: float, dentro: Rect2) -> Vector2:
	if p.distance_to(inicio) > radio:
		p = inicio + (p - inicio).limit_length(radio)
	if dentro.has_area():
		p = Vector2(clampf(p.x, dentro.position.x, dentro.end.x),
			clampf(p.y, dentro.position.y, dentro.end.y))
	return p


# ------------------------------------------------------------
#  SU TURNO: el enemigo se acerca y luego actua
# ------------------------------------------------------------

# Lo llama _process en lugar de enemigos._enemy_turn. Si el bicho no tiene por que andar, actua ya.
func turno_enemigo(e: Combatant) -> void:
	_terminar()
	_destino = null
	_ruta.clear()
	_rodeando = false
	var cuerpo: Node2D = cuerpo_de(e)
	var radio: float = radio_de(e)
	var presa: Combatant = _presa_de(e)
	_tiradas.erase(e)
	_decididas.erase(e)
	# A MI ESPALDA (31/10, el rey rata): se esconde detras de una rata suya y le cede el turno (CombatEnemigos._a_mi_espalda).
	_cede.erase(e)
	if cuerpo != null and _recular(e):
		_tras_camara(e, cuerpo, _turno_enemigo_de_siempre.bind(e))
		return
	# COLOCARSE FUERA DE TUS AREAS (06/10, lo pidio el jefe: "que los enemigos sean mas o menos inteligentes... si tienes
	# un area delante y te puedes poner fuera de ella SIGUIENDO PUDIENDO PEGAR a tu objetivo, lo haces; no que se salgan
	# siempre sin poder actuar"): si una huella tuya le va a caer ANTES de su proximo turno y hay un sitio a su alcance
	# FUERA de ella desde el que pega a su presa, va ahi y pega. Si no lo hay, lo de siempre (pegar manda). Provocado, no.
	if cuerpo != null and radio > 0.0 and presa != null and not e.aturdido() and not _provocado(e):
		# (10/10) EL TURNO YA ES SUYO al buscar sitio: _puede_estar mira contra quien choca por _quien, y con el del turno
		# anterior (uno de los tuyos) no veia a los tuyos como estorbo -- elegia sitios detras de ellos, se atascaba al
		# primer paso y pegaba desde dentro de tu area (playtest del 09/10).
		_quien = e
		var peligro: Array = formas_peligro(e)
		var en_area: bool = not peligro.is_empty() and _en_peligro(e, pies_de(e), peligro)
		var llega_ya: bool = hueco_entre(e, presa) <= alcance_de(e) * ARRIMARSE
		var sitio = null
		# NO SIEMPRE (10/10, el jefe): con su probabilidad (EnemyData.prob_apartarse, 33 %); si no, a lo suyo.
		if not peligro.is_empty() and (en_area or not llega_ya) and randf() < e.prob_apartarse:
			sitio = _sitio_seguro(e, cuerpo, radio, presa, peligro)
		if sitio != null:
			# (No es a quien pega: al llegar pega por amenaza entre los que alcance, ver _turno_enemigo_de_siempre.)
			print("[ia] %s se coloca fuera de tu area, a tiro de %s" % [e.nombre, presa.nombre])
			_destino = sitio
			_ruta = _ruta_sitio.duplicate()
			_replanteado = false
			_quien = e
			_cuerpo = cuerpo
			_foco = cuerpo
			_presa = presa
			_inicio = cuerpo.global_position
			_radio = radio
			_t_acercar = 0.0
			_t_atasco = 0.0
			_fase = Fase.ACERCANDO
			_pantalla._state = _pantalla.State.PAUSED
			_pantalla._pause_left = INF
			var arena0: ArenaCombate = _arena()
			if arena0 != null and not _escondido(e):
				arena0.poner_circulo(_inicio, _radio, true)
			return
	# Aturdido pierde el turno de todas formas: andar y luego no hacer nada seria contarlo mal. Y el
	# que ya tiene a alguien a tiro no se mueve: pega desde donde esta (con la camara encima PRIMERO).
	if cuerpo == null or presa == null or radio <= 0.0 or e.aturdido() \
			or hueco_entre(e, presa) <= alcance_de(e) * ARRIMARSE:
		_tras_camara(e, cuerpo, _turno_enemigo_de_siempre.bind(e))
		return
	# Lo que ya llega desde aqui (un escupitajo) se suelta sin andar, si le sale la tirada.
	if _decidir_de_lejos(e):
		_tras_camara(e, cuerpo, _turno_enemigo_de_siempre.bind(e))
		return
	# RODEAR O ESPERAR (11/10): a un hueco libre alrededor de su presa, o a esperar atras si ya hay MAX_PEGADOS. Va por
	# el mismo camino que el que se aparta de tu area (_destino + _ruta, rodeando a los que estorban). Provocado, no:
	# va derecho a por quien le provoca.
	if not _provocado(e):
		_quien = e
		var hueco = _hueco_alrededor(e, cuerpo, radio, presa)
		if hueco != null:
			_destino = hueco
			_ruta = _ruta_sitio.duplicate()
			_rodeando = true
			_replanteado = true   # no es huir de un area: si se atasca, actua desde donde este
	_quien = e
	_cuerpo = cuerpo
	_foco = cuerpo
	_presa = presa
	_inicio = cuerpo.global_position
	_radio = radio
	_t_acercar = 0.0
	_t_atasco = 0.0
	_fase = Fase.ACERCANDO
	# El ATB se para mientras anda: es su turno, aunque todavia no haya decidido nada. PAUSED con la
	# cuenta en infinito, y la cuenta no se toca porque este tema se queda el fotograma (ver tick).
	_pantalla._state = _pantalla.State.PAUSED
	_pantalla._pause_left = INF
	var arena: ArenaCombate = _arena()
	if arena != null and not _escondido(e):
		arena.poner_circulo(_inicio, _radio, true)


func _tick_acercando(delta: float) -> void:
	var dt: float = delta * _pantalla._vel_pelea
	_t_acercar += dt
	if _destino != null:
		_tick_apartarse(dt, delta)
		return
	if not is_instance_valid(_cuerpo) or _presa == null or not _presa.is_alive():
		_actuar()
		return
	var falta: float = hueco_entre(_quien, _presa) - alcance_de(_quien) * ARRIMARSE
	if falta <= 0.0 or _t_acercar >= TOPE_ACERCARSE:
		_actuar()
		return
	var hacia: Vector2 = pos_de(_presa) - _cuerpo.global_position
	var antes: Vector2 = _cuerpo.global_position
	var quiere: float = minf(VEL_ACERCARSE * dt, falta)
	var nueva: Vector2 = paso(antes, hacia.normalized() * quiere, _inicio, _radio,
		_dentro(_arena()), _puede_estar.bind(_cuerpo))
	_colocar(_quien, _cuerpo, nueva)
	_animar(_cuerpo, hacia, true, (nueva - antes) / maxf(delta, 0.0001))
	# ATASCADO (contra roca, o en el borde de su circulo): no se agota el tope empujando.
	if nueva.distance_to(antes) < ATASCO_PX:
		_t_atasco += dt
		if _t_atasco >= ATASCO_T:
			_actuar()
	else:
		_t_atasco = 0.0


# APARTANDOSE: anda hacia _destino (y al llegar, o atascado, hace su turno de siempre: pega si llega a alguien).
var _replanteado: bool = false
var _rodeando: bool = false   # (11/10) el _destino es un hueco alrededor de su presa, no un sitio fuera de tu area
var _ruta: Array = []         # los puntos de paso que le quedan (el ultimo es el sitio): rodea a los que estorban
var _ruta_sitio: Array = []   # la ruta del ultimo sitio que ha encontrado _sitio_seguro

func _tick_apartarse(dt: float, delta: float) -> void:
	if not is_instance_valid(_cuerpo):
		_actuar()
		return
	var antes: Vector2 = _cuerpo.global_position
	# RODEANDO (10/10, el jefe: "si puede rodear a las personas lo hace... si esta dentro de su alcance y lo puede hacer,
	# por que no hacerlo?"): primero al punto de paso, luego al sitio.
	var meta: Vector2 = _ruta[0] if not _ruta.is_empty() else (_destino as Vector2)
	var hacia: Vector2 = meta - antes
	if hacia.length() < 1.5 and not _ruta.is_empty():
		_ruta.pop_front()
		return
	if hacia.length() < 1.5 or _t_acercar >= TOPE_ACERCARSE:
		_destino = null
		_ruta.clear()
		_actuar()
		return
	var nueva: Vector2 = paso(antes, hacia.normalized() * minf(VEL_ACERCARSE * dt, hacia.length()), _inicio, _radio,
		_dentro(_arena()), _puede_estar.bind(_cuerpo))
	_colocar(_quien, _cuerpo, nueva)
	_animar(_cuerpo, hacia, true, (nueva - antes) / maxf(delta, 0.0001))
	if nueva.distance_to(antes) < ATASCO_PX:
		_t_atasco += dt
		if _t_atasco >= ATASCO_T:
			# ATASCADO A MEDIO CAMINO y aun dentro (alguien se le ha puesto en medio): otro sitio desde aqui, una vez.
			if not _replanteado and _quien != null:
				_replanteado = true
				var peligro: Array = formas_peligro(_quien)
				if not peligro.is_empty() and _en_peligro(_quien, pies_de(_quien), peligro):
					var otro = _sitio_seguro(_quien, _cuerpo, maxf(_radio - _inicio.distance_to(_cuerpo.global_position), 0.0),
						_presa, peligro)
					if otro != null:
						_destino = otro
						_ruta = _ruta_sitio.duplicate()
						_t_atasco = 0.0
						return
			_destino = null
			_ruta.clear()
			_actuar()
	else:
		_t_atasco = 0.0


# ------------------------------------------------------------
#  LA IA QUE SE APARTA (06/10)
# ------------------------------------------------------------
# Lo que tus personajes van a soltar y se ve en el suelo: las cargas y habilidades retrasadas con su huella, y los
# conjuros apuntados que ya estan para disparar. Solo lo que le cae ANTES de que vuelva a actuar (si al conjuro le
# quedan frases, o la carga sale despues, no tiene prisa). Las que caen sobre los tuyos (buffs) no cuentan.

func formas_peligro(e: Combatant) -> Array:
	var out: Array = []
	var t_e: float = _pantalla.UMBRAL / maxf(e.spd(), 0.01)   # lo que tarda en volver a actuar
	for c in _pantalla._aliados_vivos():
		var cc: Combatant = c
		var t_c: float = maxf(_pantalla.UMBRAL - float(_pantalla._gauge.get(cc, 0.0)), 0.0) \
			/ maxf(cc.cast_spd() if _pantalla._casteos.has(cc) else cc.spd(), 0.01)
		if t_c > t_e:
			continue   # vuelve a actuar el antes: ya se apartara si hace falta
		# SU CARGA o SU HABILIDAD RETRASADA, si sale en su proximo turno.
		var d: Array = _cargas.get(cc, [])
		if d.size() >= 2 and cc.charging != null and not cc.charging.forma_a_aliados \
				and (cc.retrasando and cc.charging.carga_turnos <= 0 or not cc.retrasando and cc.charge_left <= 1):
			var f = forma_de(d[0], cc, d[1])
			if f != null:
				out.append(f)
		# SU CONJURO, si ya lo tiene recitado (el proximo turno lo suelta) y apuntado.
		if _pantalla._casteos.has(cc):
			var k: Dictionary = _pantalla._casteos[cc]
			var sp = k.get("spell")
			var pt = k.get("punto")
			if sp is SpellData and pt is Vector2 and int(k.get("idx", 0)) >= (sp as SpellData).longitud() \
					and usa_huella_hechizo(sp) and not (sp as SpellData).forma_a_aliados:
				var fh = forma_de(huella_hechizo(sp), cc, pt)
				if fh != null:
					out.append(fh)
	return out


# ------------------------------------------------------------
#  RODEAR Y ESPERAR ATRAS (11/10)
# ------------------------------------------------------------

# Cuantos enemigos (sin contar a 'sin') tiene ya ENCIMA 'presa': los que le llegan y los que estan a punto (a menos de
# PEGADO_LLEGANDO mas): el que va de camino a su hueco ya ocupa plaza, o el siguiente se metia de cuarto.
const PEGADO_LLEGANDO := 40.0

func _pegados(presa: Combatant, sin: Combatant = null) -> int:
	var n: int = 0
	for o in _pantalla._enemies:
		if o == sin or not (o as Combatant).is_alive() or cuerpo_de(o) == null:
			continue
		if hueco_entre(o, presa) <= alcance_de(o) * ARRIMARSE + PEGADO_LLEGANDO:
			n += 1
	return n


# ¿Cabe la caja de 'cuerpo' con su nodo en 'p' a 'hueco' o mas de la de cualquier otro enemigo vivo?
func _lejos_de_los_suyos(cuerpo: Node2D, p: Vector2, hueco: float) -> bool:
	var caja: Rect2 = _caja_en(cuerpo, p)
	for o in _pantalla._enemies:
		if not (o as Combatant).is_alive():
			continue
		var otro: Node2D = cuerpo_de(o)
		if not is_instance_valid(otro) or otro == cuerpo:
			continue
		if Cuerpos.hueco_entre(caja, Cuerpos.caja_de(otro)) < hueco:
			return false
	return true


# EL HUECO A DONDE VA (el NODO, no los pies), o null si lo mejor es ir en recto como siempre. Con menos de MAX_PEGADOS
# pegados a la presa: un sitio desde el que le pega, alrededor de ella y apartado de los suyos. Con MAX_PEGADOS: uno a
# RADIO_ESPERA, mas apartado aun. De los que llega andando este turno, el que menos le hace andar; si no llega a
# ninguno, el mas cercano (anda hacia el lo que pueda y se queda a medio camino).
func _hueco_alrededor(e: Combatant, cuerpo: Node2D, radio: float, presa: Combatant):
	if presa == null or cuerpo == null or radio <= 0.0:
		return null
	var esperar: bool = _pegados(presa, e) >= MAX_PEGADOS
	var desde: Vector2 = cuerpo.global_position
	var off: Vector2 = pies_de(e) - desde
	var dentro: Rect2 = _dentro(_arena())
	var caja_p: Rect2 = bulto_de(presa)
	var centro: Vector2 = caja_p.get_center()
	var media: Vector2 = caja_p.size * 0.5
	var arrimo: float = alcance_de(e) * ARRIMARSE
	var hueco_min: float = HUECO_ESPERA if esperar else HUECO_ENEMIGOS
	# Los huecos libres alrededor de la presa.
	var huecos: Array = []
	for k in HUECOS_ANGULOS:
		var u: Vector2 = Vector2.RIGHT.rotated(TAU * float(k) / float(HUECOS_ANGULOS))
		var pies: Vector2
		if esperar:
			pies = centro + u * RADIO_ESPERA
		else:
			# Del centro de la presa al borde de su caja en esa direccion, y de ahi lo que pisa y medio alcance.
			var al_borde: float = minf(media.x / maxf(absf(u.x), 0.001), media.y / maxf(absf(u.y), 0.001))
			pies = centro + u * (al_borde + radio_pisa(e) + arrimo * 0.5)
			if _hueco_desde(e, pies, presa) > arrimo:
				continue
		var p: Vector2 = pies - off
		if _puede_estar(p, cuerpo) and _lejos_de_los_suyos(cuerpo, p, hueco_min):
			huecos.append(p)
	if huecos.is_empty():
		return null
	# El que LLEGA este turno y menos le hace andar.
	var mejor = null
	var nota_mejor: float = INF
	var lejano: Vector2 = huecos[0]
	for p in huecos:
		if desde.distance_to(p) < desde.distance_to(lejano):
			lejano = p
		if desde.distance_to(p) > radio:
			continue
		var ruta: Array = _ruta_hasta(desde, p, cuerpo, radio, dentro, nota_mejor)
		if ruta.is_empty():
			continue
		var nota: float = _largo_ruta(desde, ruta)
		if nota < nota_mejor:
			nota_mejor = nota
			mejor = p
			_ruta_sitio = ruta
	# NO LLEGA A NINGUNO este turno: el sitio de su circulo mas cerca del hueco libre mas cercano (rodeando a los que
	# estorban). En recto se quedaba clavado detras del primero de los suyos que tuviera delante.
	if mejor == null:
		var d_mejor: float = desde.distance_to(lejano) - 4.0   # tiene que acercarle algo
		for anillo in [0.4, 0.7, 1.0]:
			for k in 16:
				var q: Vector2 = _acotar(desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * radio * float(anillo),
					desde, radio, dentro)
				var d: float = q.distance_to(lejano)
				# (Solo _puede_estar: el paso intermedio puede quedar cerca de uno de los suyos si no se le ACERCA; con la
				# exigencia del hueco final, el que empieza en fila con los suyos no encontraba ni un sitio a donde ir.)
				if d >= d_mejor or not _puede_estar(q, cuerpo):
					continue
				var ruta2: Array = _ruta_hasta(desde, q, cuerpo, radio, dentro, INF)
				if ruta2.is_empty():
					continue
				d_mejor = d
				mejor = q
				_ruta_sitio = ruta2
	if mejor == null:
		return null
	if esperar:
		print("[ia] %s espera atras: %s ya tiene %d encima" % [e.nombre, presa.nombre, MAX_PEGADOS])
	return mejor


func _provocado(e: Combatant) -> bool:
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and e in c.provocados:
			return true
	return false


# El hueco de 'a' a 'b' si 'a' tuviera los pies en 'pies' (hueco_entre, en un sitio supuesto).
func _hueco_desde(a: Combatant, pies: Vector2, b: Combatant) -> float:
	var r: Rect2 = bulto_de(b)
	var cerca := Vector2(clampf(pies.x, r.position.x, r.end.x), clampf(pies.y, r.position.y, r.end.y))
	return pies.distance_to(cerca) - radio_pisa(a)


# ¿Le pilla alguna de 'formas' con los pies en 'pies'? (su cuerpo tal como se ve, movido alli)
# 'holgado' (10/10): con su caja en CUALQUIER orientacion (un cuadrado del lado mas largo, y un poco de margen). Para el
# sitio al que va: llega mirando hacia donde ha andado, y la caja de los alargados gira con la mirada (EnemyData.cuerpo_en);
# medido con la de antes de andar, el Minotauro llegaba "fuera" con la caja tumbada dentro de tu area.
func _en_peligro(e: Combatant, pies: Vector2, formas: Array, holgado: bool = false) -> bool:
	var r: Rect2 = bulto_de(e)
	r.position += pies - pies_de(e)
	if holgado:
		var lado: float = maxf(r.size.x, r.size.y) + 12.0
		r = Rect2(r.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	for f in formas:
		if f.toca(r):
			return true
	return false


# EL SITIO SEGURO: de lo que alcanza andando este turno (anillos alrededor de donde esta), los que no pisa ninguna de
# 'formas' Y desde los que LLEGA a su presa; de esos, el que menos le hace andar. null = no hay ninguno.
# Cada cuantos px se prueba un anillo de sitios en _sitio_seguro.
const PASO_ANILLO := 12.0

func _sitio_seguro(e: Combatant, cuerpo: Node2D, radio: float, presa: Combatant, formas: Array):
	var desde: Vector2 = cuerpo.global_position
	var off: Vector2 = pies_de(e) - desde
	var dentro: Rect2 = _dentro(_arena())
	var mejor = null
	var nota_mejor: float = INF
	# ANILLOS CADA PASO_ANILLO px hasta lo que anda, no al 35/65/100 % de lo que anda (15/10, lo destapo prueba_retraso_barra):
	# el sitio bueno -fuera de tu area y aun a tiro- es una franja estrecha pegada a su presa, y con anillos proporcionales
	# caia entre dos segun su Agilidad. Un slime MAS agil (radio 115: anillos a 40/75/115) no la encontraba y uno mas lento
	# (64: a 22/42) si; se quedaba dentro de tu area teniendo sitio. La nota sigue siendo lo que anda: gana el mas cercano.
	var anillos: Array = []
	var d_anillo: float = PASO_ANILLO
	while d_anillo < radio:
		anillos.append(d_anillo)
		d_anillo += PASO_ANILLO
	anillos.append(radio)
	for anillo in anillos:
		for k in 16:
			var p: Vector2 = desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * float(anillo)
			p = _acotar(p, desde, radio, dentro)
			if not _puede_estar(p, cuerpo) or _en_peligro(e, p + off, formas, true):
				continue
			if presa != null and _hueco_desde(e, p + off, presa) > alcance_de(e) * ARRIMARSE:
				continue   # desde ahi no le pega: no le vale
			# Y QUE SE PUEDA LLEGAR ANDANDO (10/10, playtest del 09/10: el Minotauro "se colocaba fuera" y se quedaba
			# dentro: el sitio estaba libre, pero para llegar tenia que pasar a traves de uno de los tuyos y se atascaba al
			# primer paso). En recto o RODEANDO por un punto de paso (a la espalda de su presa, si es lo que queda libre),
			# sin pasarse de lo que anda en su turno. La nota es lo que anda.
			var ruta: Array = _ruta_hasta(desde, p, cuerpo, radio, dentro, nota_mejor)
			if ruta.is_empty():
				continue
			var nota: float = _largo_ruta(desde, ruta)
			if nota < nota_mejor:
				nota_mejor = nota
				mejor = p
				_ruta_sitio = ruta
	return mejor


# LA RUTA de 'desde' a 'hasta' (su nodo): [hasta] si va en recto, [paso, hasta] si tiene que rodear por un punto de paso
# (de los de su circulo), o [] si no llega (o le cuesta mas de 'tope', o mas de lo que anda en su turno).
func _ruta_hasta(desde: Vector2, hasta: Vector2, cuerpo: Node2D, radio: float, dentro: Rect2, tope: float) -> Array:
	# (con holgura: rozando con los demas anda algo menos de lo que dice VEL_ACERCARSE, y si no le llega se queda dentro)
	var anda: float = minf(VEL_ACERCARSE * TOPE_ACERCARSE * 0.75, tope)
	if desde.distance_to(hasta) > anda:
		return []
	if _camino_libre(desde, hasta, cuerpo):
		return [hasta]
	var mejor: Array = []
	var largo_mejor: float = anda
	for anillo in [0.5, 0.8, 1.0]:
		for k in 16:
			var w: Vector2 = _acotar(desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * radio * float(anillo),
				desde, radio, dentro)
			var largo: float = desde.distance_to(w) + w.distance_to(hasta)
			if largo >= largo_mejor or not _puede_estar(w, cuerpo):
				continue
			if _camino_libre(desde, w, cuerpo) and _camino_libre(w, hasta, cuerpo):
				largo_mejor = largo
				mejor = [w, hasta]
	return mejor


func _largo_ruta(desde: Vector2, ruta: Array) -> float:
	var largo: float = 0.0
	var a: Vector2 = desde
	for q in ruta:
		largo += a.distance_to(q)
		a = q
	return largo


# ¿Llega de 'desde' a 'hasta' (su nodo) en recto sin toparse con nadie ni con la pared? Como lo anda (paso/_puede_estar),
# y ademas con su caja en CUALQUIER orientacion (_cabe_girado): al echar a andar se gira, la caja de los alargados gira
# con el (tumbada es mas ancha) y se quedaba trabado contra el que tenia a un palmo, sin poder ni seguir ni salir.
func _camino_libre(desde: Vector2, hasta: Vector2, cuerpo: Node2D) -> bool:
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	for k in range(1, pasos + 1):
		var q: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _puede_estar(q, cuerpo) or not _cabe_girado(q, cuerpo):
			return false
	return true


# Su caja como un cuadrado del lado mas largo (gire hacia donde gire) en 'p' no se mete en la de ninguno de los tuyos mas de
# lo que ya lo este ahora (el que ya esta pegado puede salir).
func _cabe_girado(p: Vector2, cuerpo: Node2D) -> bool:
	var r: Rect2 = _caja_en(cuerpo, p)
	var lado: float = maxf(r.size.x, r.size.y)
	var cuadrado := Rect2(r.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	var r0: Rect2 = Cuerpos.caja_de(cuerpo)
	var cuadrado0 := Rect2(r0.get_center() - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	for c in _pantalla._aliados:
		if not c.is_alive():
			continue
		var otro: Node2D = cuerpo_de(c)
		if not is_instance_valid(otro) or otro == cuerpo:
			continue
		var caja_o: Rect2 = Cuerpos.caja_de(otro)
		var h: float = Cuerpos.hueco_entre(cuadrado, caja_o)
		if h < 0.0 and h < Cuerpos.hueco_entre(cuadrado0, caja_o):
			return false
	return true


func _actuar() -> void:
	var e: Combatant = _quien
	var andado: bool = e != null and is_instance_valid(_cuerpo) and _cuerpo.global_position.distance_to(_inicio) > POSADA_HOLGURA
	# DEJA UNA ESTRELLA donde estaba (06/10, el cielo nocturno y el de mil ojos), si de verdad se ha movido.
	if e != null and e.deja_estrellas and is_instance_valid(_cuerpo) \
			and _cuerpo.global_position.distance_to(_inicio) > ESTRELLA_PASO_MIN:
		poner_estrella(e, _inicio + (pies_de(e) - _cuerpo.global_position))
	if is_instance_valid(_cuerpo):
		var mira: Vector2 = pos_de(_presa) - _cuerpo.global_position \
			if _presa != null else _mirada_de(_cuerpo)
		_animar(_cuerpo, mira, false)
	_terminar()
	# La cuenta a cero: si su turno no la vuelve a poner (casi todos acaban en _pausa_lectura, que
	# si), el siguiente fotograma la pelea sigue sola en vez de quedarse en pausa para siempre.
	_pantalla._pause_left = 0.0
	# (03/12, ballesta) SE HA MOVIDO: los garfios del Virote de clavo y Ya te tengo (Recarga rapida). Si cae, su turno se acaba aqui; si
	# le han disparado, se ve antes de que haga lo suyo.
	if andado and e.is_alive() and _pantalla._state != _pantalla.State.FINISHED:
		var algo: bool = _pantalla.habilidades.tiro.garfios(e)
		if not algo:
			algo = _pantalla.habilidades.tiro.ya_te_tengo(e)
		if not e.is_alive():
			_pantalla._morir_enemigo(e)
			if _pantalla._vivos().is_empty():
				_pantalla._end(true)
			else:
				_pantalla._pausa_lectura()
			return
		if algo:
			_tras_verlo(e, _turno_enemigo_de_siempre.bind(e))
			return
	if e != null and e.is_alive() and _pantalla._state != _pantalla.State.FINISHED:
		_tras_camara(e, cuerpo_de(e), _turno_enemigo_de_siempre.bind(e))


# A QUIEN SE ACERCA: al de los tuyos que tenga mas cerca (por el hueco, como se mide el alcance). No
# es necesariamente a quien pega: eso lo sortea _enemy_turn por amenaza ENTRE LOS QUE ALCANZA al
# acabar de andar (ver objetivos._elegir_objetivo_enemigo). Si no alcanza a nadie, pierde el ataque.
func _presa_de(e: Combatant) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	# PROVOCADO (la Provocacion del escudo, 25/09): va a por quien le provoca, el mas cercano si son varios.
	# Luego, al pegar, el sorteo sigue inclinado hacia el (combat_objetivos._peso_aggro).
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and e in c.provocados:
			var dp: float = hueco_entre(e, c)
			if dp < d_mejor:
				d_mejor = dp
				mejor = c
	if mejor != null:
		return mejor
	# OLOR A SANGRE (el acechador): se acerca a quien sangra, este donde este (combat_objetivos.presa_por_olor).
	var olor: Combatant = _pantalla.objetivos.presa_por_olor(e, _pantalla._aliados_vivos())
	if olor != null:
		return olor
	# EL DECRETO (07/10, el Rey tirano): sus subditos se acercan al marcado, este donde este.
	var marcado: Combatant = _pantalla.objetivos.presa_por_decreto(e)
	if marcado != null:
		return marcado
	# LA AMENAZA Y LO QUE LE LLEGA ESTE TURNO (30/09, CombatObjetivos): el de mas peso de su tabla ENTRE LOS QUE
	# ALCANZA andando este turno; solo persigue a uno que no le llega si pesa PERSEGUIR_X veces mas. Sin nadie a
	# tiro este turno, el de mas peso. A igual peso, el mas cercano.
	var mejor_llega: Combatant = null
	var w_llega: float = -1.0
	var mejor_todo: Combatant = null
	var w_todo: float = -1.0
	var radio: float = radio_de(e)
	for c in _pantalla._aliados_vivos():
		var hueco: float = hueco_entre(e, c)
		var w: float = _pantalla.objetivos._peso_aggro(c, e) / (1.0 + hueco * 0.002)
		# YA TIENE MAX_PEGADOS ENCIMA (11/10) y yo no soy uno de ellos: mejor otro de los tuyos con sitio.
		if hueco > alcance_de(e) * ARRIMARSE + 6.0 and _pegados(c, e) >= MAX_PEGADOS:
			w *= 0.3
		if w > w_todo:
			w_todo = w
			mejor_todo = c
		if hueco - alcance_de(e) <= radio and w > w_llega:
			w_llega = w
			mejor_llega = c
	if mejor_llega != null and w_todo < w_llega * _pantalla.objetivos.PERSEGUIR_X:
		return mejor_llega
	return mejor_todo


# ------------------------------------------------------------
#  EL BORDE: Pasar se vuelve Huir
# ------------------------------------------------------------

# ¿El que tiene el turno esta pegado al muro de la arena? Con el mismo margen con el que la arena da
# por tocado su borde (ArenaCombate.MARGEN): el paso te deja a DENTRO_DEL_BORDE, por debajo.
func en_el_borde() -> bool:
	var arena: ArenaCombate = _arena()
	if arena == null or not is_instance_valid(_cuerpo):
		return false
	return arena.distancia_al_borde(_cuerpo.global_position) <= ArenaCombate.MARGEN


# ------------------------------------------------------------
#  AYUDANTES
# ------------------------------------------------------------

# De quien es _inicio (para seguir el mismo turno tras una preparacion, ver empezar_turno).
var _inicio_de: Combatant = null

func _terminar() -> void:
	_tras_cam = Callable()
	if _fase == Fase.MOVIENDO and is_instance_valid(_cuerpo) and _andando:
		_animar(_cuerpo, _mirada_de(_cuerpo), false)
	_fase = Fase.NADA
	_quien = null
	_cuerpo = null
	_presa = null
	_alcance_visto = []
	_dejar_de_apuntar()
	_hay_apunte = false
	_hay_apunte_mueve = false
	_andando = false
	_quitar_circulo()


# ------------------------------------------------------------
#  LA RED
# ------------------------------------------------------------

# EL CIRCULO QUE SE ESTA VIENDO, para que los espejos pinten el mismo: [quien, x, y, radio]. 'quien'
# es el codigo de siempre del combatiente (aliados tal cual, enemigos desde 100; ver
# espejo._cod_combatiente), -1 si no anda nadie. Viaja al final del paquete de la barra de turnos.
# Radio 0 (recitando entre frases: no se anda) viaja igual: no pinta circulo, pero la camara se va con el
# (03/10, lo vio el jefe: "cuando estoy casteando la camara se queda en el ultimo que hizo una accion").
func estado_red() -> PackedFloat32Array:
	if _fase == Fase.NADA or _quien == null:
		return PackedFloat32Array([-1.0, 0.0, 0.0, 0.0])
	return PackedFloat32Array([float(_pantalla.espejo._cod_combatiente(_quien)),
		_inicio.x, _inicio.y, _radio])


# EN EL ESPEJO: llega el circulo de quien lleva la pelea. Si el turno es mio y ya estoy andando, el
# que manda es el mio (lo pinte yo al empezar), no el que viene con retraso por la red.
func aplicar_red(d: PackedFloat32Array) -> void:
	if not _pantalla._espejo or d.size() < 4 or _fase == Fase.MOVIENDO:
		return
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	var cod: int = int(d[0])
	if cod < 0 or d[3] <= 0.0:
		arena.quitar_circulo()
	else:
		arena.poner_circulo(Vector2(d[1], d[2]), d[3], cod >= 100)
	# La camara, con quien tiene el turno aunque lo mueva otra maquina (tambien el que recita, sin circulo).
	if cod >= 0:
		var c_red: Combatant = _pantalla.espejo._de_codigo(cod)
		if c_red != null and cuerpo_de(c_red) != null:
			_foco = cuerpo_de(c_red)


# EN EL ESPEJO, al contestar mi accion: donde he dejado a mi personaje. Viaja SELLADA con la accion
# (el mismo seq), asi quien lleva la pelea resuelve el golpe con la posicion con la que lo elegi y no
# con la que le haya llegado a medias por el canal del jugador.
func pos_para_red() -> Array:
	if _fase != Fase.MOVIENDO or not is_instance_valid(_cuerpo):
		return []
	return [_cuerpo.global_position.x, _cuerpo.global_position.y]


# EN QUIEN LLEVA LA PELEA: llega la posicion sellada con la accion de otro humano. NO SE RECHAZA
# NUNCA -- un rechazo seco congela la pelea entera --: si se sale de su circulo o de la arena se
# recorta al punto valido mas cercano y se apunta en la traza. Con un poco de holgura, porque su
# cuerpo aqui llega interpolado y el centro del circulo puede ir unos pixeles por detras.
const HOLGURA_RED := 8.0

func anotar_pos_remota(c: Combatant, pos: Array) -> void:
	if c == null or pos.size() < 2:
		return
	var p := Vector2(float(pos[0]), float(pos[1]))
	var valida: Vector2 = p
	if _quien == c and _radio > 0.0 and p.distance_to(_inicio) > _radio + HOLGURA_RED:
		valida = _inicio + (p - _inicio).limit_length(_radio)
	var arena: ArenaCombate = _arena()
	if arena != null:
		valida = arena.recortar_dentro(valida, 0.0)
	if not valida.is_equal_approx(p):
		_pantalla._traza_add("POS de %s recortada: %s -> %s" % [c.nombre, str(p.round()), str(valida.round())])
	_pos[c] = valida


func _quitar_circulo() -> void:
	var arena: ArenaCombate = _arena()
	if arena != null:
		arena.quitar_circulo()
		arena.alcances.clear()


# LOS ALCANCES DE TODOS en el suelo (B4, playtest 11/10: "no se ve hasta donde llega cada uno"). El radio es el
# mismo que mira llega(): su alcance mas lo que se resta al hueco, desde sus pies. El del turno y el apuntado, fuertes.
func _tick_alcances() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	var objetivo: Combatant = _pantalla._objetivo()
	var out: Array = []
	for c in _pantalla._aliados + _pantalla._enemies:
		# (el que no se ve -sigilo, oscuridad- tampoco enseña su anillo: lo delataria)
		if c == null or not c.is_alive() or cuerpo_de(c) == null or not cuerpo_de(c).is_visible_in_tree():
			continue
		out.append([pies_de(c), alcance_de(c) + _resta_al_hueco(c), _pantalla._enemies.has(c),
			c == _quien or c == objetivo])
	arena.alcances = out


func _arena() -> ArenaCombate:
	var a = _pantalla.pelea.arena_nodo   # la de SU pelea (etapa 3: en la sala hay varias)
	return a as ArenaCombate if is_instance_valid(a) else null


# Por donde se puede andar: la arena menos un pelo de borde (por debajo de lo que dispara la
# pregunta de huir, ver DENTRO_DEL_BORDE). Sin arena, sin limite.
func _dentro(arena: ArenaCombate) -> Rect2:
	if arena == null:
		return Rect2()
	return arena.rect.grow(-DENTRO_DEL_BORDE)


func _colocar(c: Combatant, cuerpo: Node2D, p: Vector2) -> void:
	cuerpo.global_position = p
	_pos[c] = p
	# LA COPIA DE RED de un bicho (remote_enemy) se arrastra cada fotograma hacia el ultimo sitio que
	# le mando su dueño: sin moverle tambien el destino, volvia andando a donde estaba.
	if cuerpo.get("_objetivo") is Vector2:
		cuerpo.set("_objetivo", p)
		# Y el reloj con el que deduce si anda (remote_enemy._physics_process): sin ponerlo a cero, se
		# daba por quieto y le quitaba la pose de andar en cada fotograma.
		if cuerpo.get("_t_sin_avanzar") != null:
			cuerpo.set("_t_sin_avanzar", 0.0)
	# (El orden de dibujo lo reparte Game._ordenar_munecos cada fotograma, tambien en pausa: por altura, con todos.)


# ¿Puede estar ESTE cuerpo en 'p'? Toda su huella sobre suelo, y sin meterse encima de otro.
func _puede_estar(p: Vector2, cuerpo: Node2D) -> bool:
	if not _sobre_suelo(p, cuerpo):
		return false
	var antes: Vector2 = cuerpo.global_position
	# LA FORMA DE LA ARENA: no se sale. El que ya esta fuera (entro por un borde) puede andar hasta meterse.
	if not _en_arena(p) and _en_arena(antes):
		return false
	var soy_enemigo: bool = _quien != null and _pantalla._enemies.has(_quien)
	var rivales: Array = _pantalla._aliados if soy_enemigo else _pantalla._enemies
	for c in rivales:
		if not c.is_alive():
			continue
		var otro: Node2D = cuerpo_de(c)
		if not is_instance_valid(otro) or otro == cuerpo:
			continue
		# POR SUS CUERPOS, no a 22 px de su centro (09/10, playtest: "estoy dentro del Rey Slime en plena pelea"): no
		# puedes meter tu caja en la suya. Solo se prohibe ACERCARSE: el que ya esta solapado puede salir.
		var h_p: float = Cuerpos.hueco_entre(_caja_en(cuerpo, p), Cuerpos.caja_de(otro))
		if h_p < 0.0 and h_p < Cuerpos.hueco_entre(Cuerpos.caja_de(cuerpo), Cuerpos.caja_de(otro)):
			return false
	# LOS TUYOS TAMBIEN CHOCAN ENTRE SI (lo pidio el usuario: se le montaban uno encima de otro), pero
	# con una excepcion: el que ya ESTA encima de un compañero lo atraviesa hasta despegarse. El grupo
	# entra a la pelea en fila, y sin esto el que va el ultimo no podia ni salir de detras de los suyos.
	# LOS ENEMIGOS ENTRE ELLOS (11/10): guardan HUECO_ENEMIGOS de caja a caja, con la misma excepcion (el que ya esta
	# pegado a otro puede despegarse). Ahora saben rodear (_hueco_alrededor), asi que ya no se quedan atascados detras.
	if soy_enemigo:
		var caja_p: Rect2 = _caja_en(cuerpo, p)
		var caja_a: Rect2 = Cuerpos.caja_de(cuerpo)
		for c in _pantalla._enemies:
			if c == _quien or not c.is_alive():
				continue
			var otro_e: Node2D = cuerpo_de(c)
			if not is_instance_valid(otro_e) or otro_e == cuerpo:
				continue
			var caja_o: Rect2 = Cuerpos.caja_de(otro_e)
			var h_e: float = Cuerpos.hueco_entre(caja_p, caja_o)
			if h_e < HUECO_ENEMIGOS and h_e < Cuerpos.hueco_entre(caja_a, caja_o):
				return false
	if not soy_enemigo:
		for c in _pantalla._aliados:
			if not c.is_alive():
				continue
			var comp: Node2D = cuerpo_de(c)
			if not is_instance_valid(comp) or comp == cuerpo:
				continue
			var oc: Vector2 = comp.global_position
			if antes.distance_to(oc) >= SEPARACION and p.distance_to(oc) < SEPARACION:
				return false
	return true


# La caja de 'cuerpo' si estuviera en 'p'.
func _caja_en(cuerpo: Node2D, p: Vector2) -> Rect2:
	var r: Rect2 = Cuerpos.caja_de(cuerpo)
	r.position += p - cuerpo.global_position
	return r


# ¿'p' cae dentro de la arena, a un pelo de su borde (ver DENTRO_DEL_BORDE)? Con FORMA (03/10, la
# arena de la mazmorra) ya no basta un rectangulo: se mira celda a celda. Sin arena, todo vale.
func _en_arena(p: Vector2) -> bool:
	var arena: ArenaCombate = _arena()
	return arena == null or arena.dentro_px(p, DENTRO_DEL_BORDE)


# ¿Toda la huella de ESTE cuerpo en 'p' cae sobre suelo que se pisa?
func _sobre_suelo(p: Vector2, cuerpo: Node2D) -> bool:
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso != null and piso.has_method("_pisable_px"):
		var h: Rect2 = _huella(cuerpo)
		for esquina in [h.position, Vector2(h.end.x, h.position.y),
				Vector2(h.position.x, h.end.y), h.end]:
			if not piso._pisable_px(p + esquina):
				return false
	return true


# La huella del cuerpo en el suelo, relativa a su origen: su forma de colision, que es con lo que
# choca por el mapa. Asi un cuerpo pasa por la arena por los mismos sitios que por la mazmorra.
func _huella(cuerpo: Node2D) -> Rect2:
	for hijo in cuerpo.get_children():
		if hijo is CollisionShape2D and (hijo as CollisionShape2D).shape != null:
			var cs: CollisionShape2D = hijo
			var r: Rect2 = cs.shape.get_rect()
			return Rect2(cs.position + r.position * cs.scale, r.size * cs.scale)
	return Rect2(-HUELLA_POR_DEFECTO * 0.5, HUELLA_POR_DEFECTO)


# ------------------------------------------------------------
#  EL TIRON (Desgarro, 24/09)
# ------------------------------------------------------------
# Lo pide quien RESUELVE la habilidad (AbilityData.tiron) y se hace cuando la cola ENSEÑA el golpe
# (CombatFX.golpe_encajado): el hacha entra y se lo trae. Solo en quien lleva la pelea; las demas
# pantallas lo ven como el paso de un bicho (el tick de enemigos de la sala). Si el
# golpe no llega a verse (sin capa de efectos), se hace igual al cabo de T_TIRON_ESPERA.
# Nunca hasta meterselo encima: se para a ALCANCE_MINIMO de quien tira, en una pared o en el borde.
const T_TIRON := 0.18
const T_TIRON_ESPERA := 3.0
var _tirones: Array = []   # {c, de, px, espera, t, desde, hasta}

# 'con_golpe_de' (12/11, la Sobrecarga): arranca cuando se ve el golpe de ESE, no el de 'c'. A los que aparta una reaccion
# no les pega nadie: esperando su propio golpe se quedaban colgados hasta T_TIRON_ESPERA (3 s despues del rayo).
# 'desplaza' (01/12, el Choque en cadena): el desplazamiento ya decidido (el empujon que se para al estamparse contra otro,
# choque_de_tiron); null = el de siempre.
func pedir_tiron(c: Combatant, de: Combatant, px: float, con_golpe_de: Combatant = null, desplaza = null) -> void:
	if _pantalla._espejo or c == null or de == null or is_zero_approx(px) or c.imparable:
		return
	# (30/11) PLANTADO (escudo grande, boton Defender): defendiendo, un % de que no te muevan.
	if c.defiende_boton and c.fac_e("plantado") > 0.0 and randf() < c.fac_e("plantado"):
		return
	if c.carne_plantado() or c.plantado_por_muro():   # (30/11) Plantado en carne, Inamovible (Muro)
		return
	if c.firme_cargando():   # (02/12) Firme en la carga (Tajo del verdugo)
		return
	var tr := {"c": c, "de": de, "px": px, "espera": 0.0, "t": -1.0}
	if con_golpe_de != null:
		tr["espera_a"] = con_golpe_de
	if desplaza != null:
		tr["desplaza"] = desplaza
	if not _tiron_a_otro_humano(tr):
		_tirones.append(tr)


# ATRAER A UN PUNTO (la Vorágine): como el tiron, pero hacia 'hacia' (el centro de la huella) y sin pasarse de el.
func pedir_atraccion(c: Combatant, de: Combatant, hacia: Vector2, px: float) -> void:
	if _pantalla._espejo or c == null or de == null or px <= 0.0 or c.imparable:
		return
	var tr := {"c": c, "de": de, "px": px, "hacia": hacia, "espera": 0.0, "t": -1.0}
	if not _tiron_a_otro_humano(tr):
		_tirones.append(tr)


# APARTAR A UN LADO de la linea del que embiste (la Embestida del jabali, 28/09): cada uno sale hacia SU lado
# de la linea (el de la ultima huella que solto el enemigo); el que va justo por el medio, a uno por su codigo.
# 'fuera' (10/10, las embestidas): por lo menos hasta quedar FUERA de la raya, que el bicho sigue de largo por ella.
func pedir_apartar(c: Combatant, de: Combatant, px: float, fuera: bool = false) -> void:
	if _pantalla._espejo or c == null or de == null or px <= 0.0:
		return
	var tr := {"c": c, "de": de, "px": px, "desplaza": _apartado_de(c, de, px, fuera), "espera": 0.0, "t": -1.0}
	if not _tiron_a_otro_humano(tr):
		_tirones.append(tr)


# HACIA DONDE Y CUANTO aparta a 'c' la habilidad de 'de' (con su huella, ultima_forma_enemigo): a un lado de la raya.
func _apartado_de(c: Combatant, de: Combatant, px: float, fuera: bool) -> Vector2:
	var f = ultima_forma_enemigo
	var eje: Vector2 = f.dir if f != null and f.dir != Vector2.ZERO else (pos_de(c) - pos_de(de)).normalized()
	var perp := Vector2(-eje.y, eje.x)
	var origen: Vector2 = f.origen if f != null else pies_de(de)
	var lado: float = signf(perp.dot(pies_de(c) - origen))
	if is_zero_approx(lado):
		lado = 1.0 if _cod(c) % 2 == 0 else -1.0
	if fuera and f != null and f.tipo == CombatFormas.Tipo.LINEA:
		# Medido con SU CAJA (la que pilla la raya), y hacia el lado en que esta su caja: con los pies, si la raya le
		# pasaba entre los pies y el centro de la caja, se le sacaba hacia el lado corto y se quedaba dentro.
		var r: Rect2 = bulto_de(c)
		var medio: float = absf(perp.x) * r.size.x * 0.5 + absf(perp.y) * r.size.y * 0.5
		var al_eje: float = perp.dot(r.get_center() - origen)
		if not is_zero_approx(al_eje):
			lado = signf(al_eje)
		px = maxf(px, f.ancho * 0.5 + medio - absf(al_eje) + 3.0)
		# Si por ese lado hay pared (o se sale de la arena), por el otro: si no, se queda en medio y le pasa por encima.
		if not _cabe_apartado(c, perp * lado * px):
			var px2: float = f.ancho * 0.5 + medio + absf(al_eje) + 3.0
			if _cabe_apartado(c, -perp * lado * px2):
				lado = -lado
				px = px2
	return perp * lado * px


# (30/11, Embestida) CONTRA QUE SE ESTAMPA un empujon de 'px' (negativo) a 'c' desde 'de', antes de hacerlo: {"pared": true}
# si la pared o el borde de la arena le paran antes de acabar, {"contra": otro} si se da con otro de su bando por el camino,
# {} si llega entero. Se mira por los mismos pasos que _tick_tirones.
func choque_de_tiron(c: Combatant, de: Combatant, px: float) -> Dictionary:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo_de(de) == null or px >= 0.0:
		return {}
	var desde: Vector2 = pos_de(c)
	var hasta: Vector2 = _hasta_de_tiron({"c": c, "de": de, "px": px}, desde)
	var a_pies: Vector2 = pies_de(c) - desde
	var bando: Array = _pantalla._vivos() if _pantalla._enemies.has(c) else _pantalla._aliados_vivos()
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	for k in range(1, pasos + 1):
		var p: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			return {"pared": true}
		for o in bando:
			if o != c and pies_de(o).distance_to(p + a_pies) < radio_pisa(c) + radio_pisa(o):
				# (01/12) "desplaza": hasta el paso de antes, pegado al otro (si no se aparta, el empujon acaba ahi)
				return {"contra": o, "desplaza": desde.lerp(hasta, float(k - 1) / float(pasos)) - desde}
	return {}


# Si 'c' puede hacer ese apartado entero sin toparse con pared ni salirse de la arena (como lo para _tick_tirones).
func _cabe_apartado(c: Combatant, desplaza: Vector2) -> bool:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return false
	var desde: Vector2 = pos_de(c)
	var pasos: int = maxi(1, ceili(desplaza.length() / 4.0))
	for k in range(1, pasos + 1):
		var p: Vector2 = desde + desplaza * (float(k) / float(pasos))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			return false
	return true


# EL PERSONAJE DE OTRO HUMANO no se puede arrastrar desde aqui: su cuerpo lo mueve SU maquina (y en la
# sala, TODOS son de otro). Asi que el sitio donde acaba se decide YA, con la pared que lo
# para, y viaja como un desliz EMPUJON, que su maquina hace al encajar el golpe; aqui se apunta en _pos.
# Antes se movia solo la copia de esta maquina: en las pantallas de los jugadores no se movia nadie, y la
# pelea contaba con un sitio donde el personaje no estaba.
func _tiron_a_otro_humano(tr: Dictionary) -> bool:
	var c: Combatant = tr["c"]
	if not Net.activo or not _pantalla._aliados.has(c) or _es_mio(c):
		return false
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo_de(tr["de"]) == null:
		return true   # sin cuerpo no hay nada que mover (y tampoco aqui)
	var desde: Vector2 = pos_de(c)
	var hasta: Vector2 = _hasta_de_tiron(tr, desde)
	# La pared (o el borde de la arena) lo para, igual que en _tick_tirones.
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	var fin: Vector2 = desde
	for k in range(1, pasos + 1):
		var p: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			break
		fin = p
	if fin.distance_to(desde) > 1.0:
		pedir_desliz(c, fin, Desliz.EMPUJON, 1, T_TIRON)
	return true


func _on_golpe_encajado(b: Dictionary, _dur: float) -> void:
	for tr in _tirones.duplicate():
		if float(tr["t"]) < 0.0 and is_same(_pantalla._bloque_de(tr.get("espera_a", tr["c"])), b):
			_arrancar_tiron(tr)
	# El empujon a un personaje de otro humano: sale con SU golpe, en todas las maquinas (lo mueve la suya).
	for d in _deslices:
		if int(d["modo"]) == Desliz.EMPUJON and not bool(d["armado"]) and is_same(_pantalla._bloque_de(d["c"]), b):
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = 0.0


# LA SANGRE DEL HACHA (24/09): cada golpe de hacha que ENTRA salpica desde el cuerpo que lo encaja, hacia
# donde va el tajo: los barridos de lado (el Brutal hacia su giro, la Carniceria alternando), la Hendedura
# hacia fuera y el Desgarro hacia quien tira, dejando ademas el surco del arrastre. En todas las maquinas.
const _SANGRA := [CombatFX.Estilo.HACHA_TAJO, CombatFX.Estilo.HENDEDURA, CombatFX.Estilo.HACHAZO_BRUTAL,
	CombatFX.Estilo.CARNICERIA, CombatFX.Estilo.DESGARRO,
	# La DAGA (24/09): poca, de los tajos; la Puñalada, un chorro por detras (por donde asoma la punta).
	CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA, CombatFX.Estilo.PUNALADA,
	# La ESPADA CORTA (25/09): entre la daga y el hacha.
	CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.TAJO_QUEBRANTADOR, CombatFX.Estilo.DOBLE_TAJO,
	CombatFX.Estilo.CAMBIO_RITMO, CombatFX.Estilo.SENALAR_HUECO, CombatFX.Estilo.CORTE_TENDONES,
	# La ESPADA LARGA (25/09): como la corta, algo mas en el Tajo pesado. El escudazo no corta.
	CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_PESADO, CombatFX.Estilo.TAJO_DESARMANTE,
	CombatFX.Estilo.GUARDIA_ROTA, CombatFX.Estilo.ESTOCADA_MARCIAL,
	# La RATA (28/09): el Mordisco sangrante y el Frenesi (el basico, no: muerde, pero no es el que sangra).
	CombatFX.Estilo.BESTIA_MORDISCO_SANGRA, CombatFX.Estilo.BESTIA_FRENESI,
	# los mutantes de la rata (30/10): sus mordiscos, sus frenesies y el corte de cristal.
	CombatFX.Estilo.RATA_MORDISCO_SOMBRA, CombatFX.Estilo.RATA_FRENESI_SOMBRA, CombatFX.Estilo.RATA_MORDISCO_CRISTAL,
	CombatFX.Estilo.RATA_FRENESI_CRISTAL, CombatFX.Estilo.RATA_CORTE_CRISTAL,
	# El REY RATA (29/09): cada tarascada de la Dentellada, y la Yugular con un chorro gordo desde el cuello.
	CombatFX.Estilo.BESTIA_DENTELLADA, CombatFX.Estilo.BESTIA_YUGULAR,
	# La SEGADORA (30/09): sus tajos, y el Ensarte con un chorro por detras (por donde asoma la hoja).
	CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA, CombatFX.Estilo.INSECTO_ESTOCADA,
	# El ACECHADOR (30/09): la Yugular, un chorro gordo desde el cuello; cada mordisco de la Dentellada, hacia el.
	CombatFX.Estilo.FIERA_YUGULAR, CombatFX.Estilo.FIERA_DENTELLADA,
	# El MINOTAURO (02/10): su hachazo (de arriba abajo, gordo), lo que pilla el Barrido (hacia donde barre) y la Cornada
	# (hacia donde empuja).
	CombatFX.Estilo.MINO_HACHAZO, CombatFX.Estilo.MINO_BARRIDO, CombatFX.Estilo.MINO_CORNADA]

func _on_impacto(ev: Dictionary) -> void:
	# LA GOTA DEL BROTE cae sobre su cria: se levanta. De enemigo a enemigo no pega nadie mas.
	if _pantalla.tactico:
		var va: Combatant = _de_bloque(ev["bv"])
		var aa: Combatant = _de_bloque(ev["ba"])
		if va != null and aa != null and va != aa and _pantalla._enemies.has(va) and _pantalla._enemies.has(aa):
			if _por_nacer.has(va) or _pantalla._espejo:
				_nacer_cria(va)
				return
	var estilo: int = int(ev.get("estilo", 0))
	# EL CAPARAZON DE LA ACORAZADA (30/09): el golpe de ARMA de los tuyos que le entra de frente se para en sus placas
	# (Pantalla._mult_pasivas le quita la mitad): se ve el destello. En todas las maquinas con la misma regla. La magia no
	# la para: se reconoce por el elemento (sin elemento, o el de la imbuicion de quien pega, es el arma).
	if _pantalla.tactico:
		_placa_si_para(ev)
		_chispas_si_para(ev)
		_estatua_si_posada(ev)
	# EL VENENO DE LA ARAÑA (29/09): solo si entra, gotitas verdes y la mancha donde se ha clavado. Y el de las forcipulas
	# del ciempies (el de la Oleada va en sus propias patitas: InsectoAire._patitas).
	if _pantalla.tactico and estilo in [CombatFX.Estilo.INSECTO_PONZONA, CombatFX.Estilo.INSECTO_FORCIPULAS]:
		var vv: Combatant = _de_bloque(ev["bv"])
		var av: Combatant = _de_bloque(ev["ba"])
		var arena_v: ArenaCombate = _arena()
		if vv != null and cuerpo_de(vv) != null and arena_v != null:
			var desde_v: Vector2 = bulto_de(av).get_center() if av != null and cuerpo_de(av) != null \
				else bulto_de(vv).get_center() - Vector2(30.0, 0.0)
			InsectoAire.sobre_cuerpo(arena_v, InsectoAire.Modo.VENENO, desde_v, bulto_de(vv),
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# LOS PEGOTES DEL GOLEM (30/09): si su golpe le ha dejado lento, barro en los pies.
	if _pantalla.tactico and estilo in [CombatFX.Estilo.CONSTRUCTO_PUNO, CombatFX.Estilo.CONSTRUCTO_MACHACA]:
		var vg: Combatant = _de_bloque(ev["bv"])
		var ag: Combatant = _de_bloque(ev["ba"])
		var arena_g: ArenaCombate = _arena()
		if vg != null and cuerpo_de(vg) != null and arena_g != null and vg.has_status(StatusEffects.Id.LENTO) \
				and not bool(ev.get("evadido", false)):
			ConstructoAire.sobre_cuerpo(arena_g, ConstructoAire.Modo.PEGOTES, Vector2.ZERO, bulto_de(vg), pies_de(vg),
				ag.color_visual if ag != null else ConstructoAire.ARCILLA,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# EL POLVO DE LA GARGOLA (30/09): si su zarpazo le ha dejado lento, polvo de piedra en los pies.
	if _pantalla.tactico and estilo == CombatFX.Estilo.GARGOLA_ZARPA:
		var vz: Combatant = _de_bloque(ev["bv"])
		var az: Combatant = _de_bloque(ev["ba"])
		var arena_z: ArenaCombate = _arena()
		if vz != null and cuerpo_de(vz) != null and arena_z != null and vz.has_status(StatusEffects.Id.LENTO) \
				and not bool(ev.get("evadido", false)):
			ConstructoAire.sobre_cuerpo(arena_z, ConstructoAire.Modo.POLVO, Vector2.ZERO, bulto_de(vz), pies_de(vz),
				az.color_visual if az != null else ConstructoAire.BASALTO,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	# EL VELO DE LA POLILLA (30/09): si el polvo le ha cegado, un velo sobre los ojos. (12/11) En pixel, y los jirones del
	# Miedo si le ha asustado (el Aleteo sombrio, el Parpado negro).
	if _pantalla.tactico and estilo == CombatFX.Estilo.SIMA_POLVO:
		var vp: Combatant = _de_bloque(ev["bv"])
		var ap: Combatant = _de_bloque(ev["ba"])
		var arena_p: ArenaCombate = _arena()
		if vp != null and cuerpo_de(vp) != null and arena_p != null and ap != null and _de_las_polillas(cuerpo_de(ap)):
			var ritmo_p: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
			if vp.has_status(StatusEffects.Id.CEGUERA):
				EfectoPixel.lanzar(arena_p, "polilla", "velo", pies_de(vp), 0, cuerpo_de(vp), 0.0, -1.0, ritmo_p)
			if vp.has_status(StatusEffects.Id.MIEDO):
				EfectoPixel.lanzar(arena_p, "polilla", "miedo", pies_de(vp), 0, cuerpo_de(vp), 0.0, -1.0, ritmo_p)
			return
		if vp != null and cuerpo_de(vp) != null and arena_p != null and vp.has_status(StatusEffects.Id.CEGUERA):
			SimaAire.sobre_cuerpo(arena_p, SimaAire.Modo.VELO, Rect2(), bulto_de(vp), pies_de(vp), Color.WHITE,
				(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
				_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		return
	if not _pantalla.tactico or estilo not in _SANGRA:
		return
	var v: Combatant = _de_bloque(ev["bv"])
	var cuerpo: Node2D = cuerpo_de(v)
	var arena: ArenaCombate = _arena()
	if cuerpo == null or arena == null:
		return
	var a: Combatant = _de_bloque(ev["ba"])
	# (20/11) el acechador en pixel ya trae su sangre en la hoja (CombatTactico._acechador_pixel)
	if a != null and _de_los_acechadores(cuerpo_de(a)) and estilo in _ESTILOS_ACECHADOR:
		return
	var r: Rect2 = bulto_de(v)
	var pies_v: Vector2 = pies_de(v)
	var desde: Vector2 = r.get_center() if r.has_area() else pies_v + Vector2(0.0, -12.0)
	var radial: Vector2 = (pies_v - pies_de(a)).normalized() if a != null and cuerpo_de(a) != null else Vector2.RIGHT
	var dir: Vector2 = radial.rotated(PI * 0.5) * 0.85 + radial * 0.45
	var fuerza: float = clampf(float(ev.get("peso", 1.0)), 0.3, 1.5) * (1.35 if bool(ev.get("crit", false)) else 1.0)
	match estilo:
		CombatFX.Estilo.HACHAZO_BRUTAL:
			fuerza *= 1.4
		CombatFX.Estilo.CARNICERIA:
			var lado: float = 1.0 if int(ev.get("pos_tanda", 0)) % 2 == 0 else -1.0
			dir = radial.rotated(PI * 0.5 * lado) * 0.85 + radial * 0.45
			fuerza *= 0.8
		CombatFX.Estilo.HENDEDURA:
			dir = radial
		CombatFX.Estilo.DESGARRO:
			dir = -radial
			SangreMapa.surco(arena, cuerpo, pies_v - cuerpo.global_position)
		CombatFX.Estilo.HACHA_TAJO:
			fuerza *= 0.6
		CombatFX.Estilo.BESTIA_MORDISCO_SANGRA, CombatFX.Estilo.RATA_MORDISCO_SOMBRA, CombatFX.Estilo.RATA_MORDISCO_CRISTAL:
			fuerza *= 0.7
		CombatFX.Estilo.BESTIA_FRENESI, CombatFX.Estilo.RATA_FRENESI_SOMBRA, CombatFX.Estilo.RATA_FRENESI_CRISTAL:
			fuerza *= 0.4
		CombatFX.Estilo.RATA_CORTE_CRISTAL:
			fuerza *= 0.5
		CombatFX.Estilo.BESTIA_DENTELLADA:
			fuerza *= 0.6
		CombatFX.Estilo.BESTIA_YUGULAR, CombatFX.Estilo.FIERA_YUGULAR:
			desde = Vector2(desde.x, r.position.y + r.size.y * 0.28) if r.has_area() else desde   # del cuello
			fuerza *= 1.4
		CombatFX.Estilo.FIERA_DENTELLADA:
			dir = -radial   # hacia el que tira
			fuerza *= 0.7
		CombatFX.Estilo.DAGA_CORTE, CombatFX.Estilo.DAGA_RAFAGA:
			fuerza *= 0.35
		CombatFX.Estilo.PUNALADA:
			dir = radial
			fuerza *= 0.8
		CombatFX.Estilo.CORTE_TENDONES:
			desde = Vector2(desde.x, lerpf(desde.y, pies_v.y, 0.6))   # sale de las piernas
			fuerza *= 0.7
		CombatFX.Estilo.ESPADA_TAJO, CombatFX.Estilo.DOBLE_TAJO, CombatFX.Estilo.CAMBIO_RITMO, \
				CombatFX.Estilo.SENALAR_HUECO, CombatFX.Estilo.TAJO_QUEBRANTADOR, \
				CombatFX.Estilo.ESPADA_LARGA_TAJO, CombatFX.Estilo.TAJO_DESARMANTE, CombatFX.Estilo.GUARDIA_ROTA:
			fuerza *= 0.55
		CombatFX.Estilo.TAJO_PESADO:
			dir = radial   # de arriba abajo: sale hacia delante, como la Hendedura
			fuerza *= 0.9
		CombatFX.Estilo.ESTOCADA_MARCIAL:
			dir = radial
			fuerza *= 0.6
		CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA:
			fuerza *= 0.5
		CombatFX.Estilo.INSECTO_ESTOCADA:
			dir = radial
			fuerza *= 1.1
		CombatFX.Estilo.MINO_HACHAZO:
			dir = radial   # de arriba abajo: sale hacia delante, como la Hendedura
			fuerza *= 1.2
		CombatFX.Estilo.MINO_BARRIDO:
			fuerza *= 1.3   # hacia donde barre, como el Hachazo brutal (el dir de siempre)
		CombatFX.Estilo.MINO_CORNADA:
			dir = radial
			fuerza *= 1.2
	SangreMapa.salpicar(arena, desde, pies_v, dir, fuerza, int(ev.get("semilla", 1)))


# LA ESQUIVA SE VE (24/09, para TODOS, lo pidio el): quien esquiva un golpe se aparta de lado y vuelve,
# dejando su eco (EstoqueAire.Modo.ESQUIVA). Se mueve solo el DIBUJO (el muñeco de los tuyos, el sprite de
# un enemigo), no su sitio en la pelea. Si esquivaba En guardia, ademas la parada en la hoja. En todas las
# maquinas: el espejo recibe los mismos golpes (y la marca de guardia, ver efectos._fx_golpe).
# SE APARTA DE UN SALTO (30/10, la rata sombria: Combatant.salto_esquiva): al esquivar un golpe cuerpo a cuerpo, 'px'
# hacia atras, lejos de 'de' (la pared o el borde lo paran). Sale en el instante en que se ve la esquiva, como el
# empujon (Desliz.EMPUJON: lo arma _on_golpe_encajado, que _on_esquiva tambien llama), aqui y en el espejo.
const T_SALTO_ESQUIVA := 0.22
const ALTO_SALTO_ESQUIVA := 9.0

# PEGA Y SE VA (04/11, el escarabajo saeta): acabados sus golpes se aleja 'px' de 'de', de un salto (el Picado del chillon: Desliz.TRAS).
func pedir_retirada(c: Combatant, de: Combatant, px: float) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or de == null or cuerpo_de(c) == null or cuerpo_de(de) == null:
		return
	# DESDE DONDE VA A ACABAR su golpe (el Picado salta antes de pegar: el desliz esta pedido pero aun no se ha hecho).
	# Desde donde esta ahora, tras el Picado volvia volando casi a su sitio de salida (04/11).
	var desde: Vector2 = pos_de(c)
	for d in _deslices:
		if d["c"] == c and d.has("hasta"):
			desde = d["hasta"]
	var pies: Vector2 = desde + _bajo_de(c)
	var dir: Vector2 = pies - pies_de(de)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var hasta: Vector2 = _sitio_libre_desde(c, desde, pies + dir * px)
	if hasta.distance_to(desde) >= 2.0:
		pedir_desliz(c, hasta, Desliz.TRAS, 1, T_SALTO_ESQUIVA, ALTO_SALTO_ESQUIVA)


func pedir_salto_atras(c: Combatant, de: Combatant, px: float) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or de == null or cuerpo_de(c) == null \
			or cuerpo_de(de) == null or c.imparable:
		return
	var dir: Vector2 = pies_de(c) - pies_de(de)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var hasta: Vector2 = _sitio_libre_hacia(c, pies_de(c) + dir * px)
	if hasta.distance_to(pos_de(c)) < 2.0:
		return   # contra la pared: no hay a donde
	print("[esquiva] %s se aparta de un salto (%.0f px)" % [c.nombre, hasta.distance_to(pos_de(c))])
	pedir_desliz(c, hasta, Desliz.EMPUJON, 1, T_SALTO_ESQUIVA, ALTO_SALTO_ESQUIVA)


func _on_esquiva(ev: Dictionary) -> void:
	# EL QUE ESQUIVA UNA EMBESTIDA se aparta de un salto en ese instante (pedir_apartar), como el que la encaja.
	_on_golpe_encajado(ev["bv"], 0.0)
	var arena: ArenaCombate = _arena()
	if arena == null or not _pantalla.tactico:
		return
	var v: Combatant = _de_bloque(ev["bv"])
	var a: Combatant = _de_bloque(ev["ba"])
	var cuerpo: Node2D = cuerpo_de(v)
	if v == null or cuerpo == null or v == a:
		return
	var dibujo: Node2D = cuerpo.get("_muneco") if cuerpo.get("_muneco") is Node2D else cuerpo.get("_sprite")
	var hacia: Vector2 = pies_de(a) - pies_de(v) if a != null and cuerpo_de(a) != null else Vector2.RIGHT
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	EstoqueAire.postura(arena, EstoqueAire.Modo.ESQUIVA, dibujo, pies_de(v), hacia,
		int(ev.get("semilla", 1)) | 1, 0.0, ritmo, Vector2.INF, bool(ev.get("guardia", false)), bulto_de(v))


# LA DEFENSA SOLO CUBRE POR DELANTE (24/09, decision suya: media vuelta, 180º). Vale para el Defender (y
# con el el bloqueo del escudo y la parada de la rodela) y para lo que reduce En guardia; la esquiva extra
# de En guardia sigue valiendo por todos lados. El Defender se FIJA hacia donde miras al pulsarlo; lo
# demas mira hacia donde mira el cuerpo en el golpe. Lo pregunta quien resuelve (combat_enemigos).
var _frente_defensa: Dictionary = {}   # Combatant -> hacia donde miraba al Defender

func fijar_frente_defensa(c: Combatant) -> void:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo != null:
		_frente_defensa[c] = _mirada_de(cuerpo)


# ¿'atacante' esta DELANTE de 'c', dentro de su cono de 'angulo' grados (hacia donde mira)? (31/10, el frente blindado
# del Rey del desguace: 120 grados; cubre_de_frente es la media vuelta entera.)
func de_frente(c: Combatant, atacante: Combatant, angulo: float) -> bool:
	if not _pantalla.tactico or c == null or atacante == null:
		return false
	if c.has_status(StatusEffects.Id.DERRIBADO):
		return false   # (01/12) derribado no cubre nada por delante
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo_de(atacante) == null:
		return false
	var mira: Vector2 = _mirada_de(cuerpo)
	var hacia: Vector2 = pies_de(atacante) - pies_de(c)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return false
	return mira.normalized().dot(hacia.normalized()) >= cos(deg_to_rad(angulo * 0.5))


func cubre_de_frente(c: Combatant, atacante: Combatant) -> bool:
	if not _pantalla.tactico or c == null or atacante == null:
		return true
	# (25/11) OJOS EN LA ESPALDA (En guardia): en guardia te cubre de todos lados.
	if c.en_guardia and c.guardia_todos_lados:
		return true
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo_de(atacante) == null:
		return true
	var mira: Vector2 = _frente_defensa.get(c, _mirada_de(cuerpo))
	var hacia: Vector2 = pies_de(atacante) - pies_de(c)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return true
	return mira.normalized().dot(hacia.normalized()) >= 0.0


const _MODO_ESTOQUE := {
	CombatFX.Estilo.ESTOQUE_PUNZADA: EstoqueAire.Modo.PUNZADA,
	CombatFX.Estilo.PASO_LIGERO: EstoqueAire.Modo.PUNZADA,
	CombatFX.Estilo.ESTOCADA_PENETRANTE: EstoqueAire.Modo.PENETRANTE,
	CombatFX.Estilo.FINTAS: EstoqueAire.Modo.FINTA,
	CombatFX.Estilo.PUNZADA_NERVIO: EstoqueAire.Modo.NERVIO,
	CombatFX.Estilo.DANZA_ACERO: EstoqueAire.Modo.DANZA,
	# La Estocada marcial de la espada larga: la punta limpia que atraviesa, como la penetrante.
	CombatFX.Estilo.ESTOCADA_MARCIAL: EstoqueAire.Modo.PENETRANTE,
}

# LAS DE APOYO de la espada larga y el escudo (ApoyoAire), lo de cada cuerpo. -1 = nada en el cuerpo.
const _MODO_APOYO := {
	CombatFX.Estilo.VOTO_GUARDIA: -1, CombatFX.Estilo.PROVOCACION_FX: -1,
	CombatFX.Estilo.VOZ_MANDO: ApoyoAire.Modo.PRESTEZA, CombatFX.Estilo.COBERTURA: ApoyoAire.Modo.AMPARO_C,
	CombatFX.Estilo.ESCOLTA_FX: ApoyoAire.Modo.ESCOLTA, CombatFX.Estilo.MURO_GUARDIAN: ApoyoAire.Modo.MURO,
	CombatFX.Estilo.GUARDIA_CARNE_FX: ApoyoAire.Modo.CARNE, CombatFX.Estilo.POSTURA_RODELA: ApoyoAire.Modo.RODELA,
}

const _MODO_ESPADA := {
	CombatFX.Estilo.ESPADA_TAJO: EspadaAire.Modo.TAJO,
	CombatFX.Estilo.TAJO_QUEBRANTADOR: EspadaAire.Modo.QUEBRANTADOR,
	CombatFX.Estilo.DOBLE_TAJO: EspadaAire.Modo.DOBLE,
	CombatFX.Estilo.CAMBIO_RITMO: EspadaAire.Modo.RITMO,
	CombatFX.Estilo.SENALAR_HUECO: EspadaAire.Modo.SENALAR,
	CombatFX.Estilo.CORTE_TENDONES: EspadaAire.Modo.TENDONES,
	# LA ESPADA LARGA (25/09): la pincelada de siempre en el basico, casi vertical en el Tajo pesado, al brazo con
	# choque de acero en el Desarmante y la guardia en pedazos en el tajo de la Guardia rota.
	CombatFX.Estilo.ESPADA_LARGA_TAJO: EspadaAire.Modo.TAJO,
	CombatFX.Estilo.TAJO_PESADO: EspadaAire.Modo.PESADO_C,
	CombatFX.Estilo.TAJO_DESARMANTE: EspadaAire.Modo.DESARME,
	CombatFX.Estilo.GUARDIA_ROTA: EspadaAire.Modo.QUEBRANTADOR,
}

# LA MAZA PEQUEÑA (MazaAire, 25/09), lo de cada cuerpo. El Demoledor y el mazazo del Aplastamiento no pintan nada
# en los cuerpos (un solo golpe al suelo, como el Golpe sismico). Las de apoyo, en cada uno de los tuyos.
const _MODO_MAZA := {
	CombatFX.Estilo.MAZA_GOLPE: MazaAire.Modo.PORRAZO,
	CombatFX.Estilo.CULATAZO: MazaAire.Modo.CULATAZO,
	CombatFX.Estilo.ROMPEPIERNAS: MazaAire.Modo.ROMPE_C,
	CombatFX.Estilo.GRITO_ALIENTO: MazaAire.Modo.ALIENTO_C,
	CombatFX.Estilo.MURO_ALIADOS: MazaAire.Modo.MURO_C,
}

# EL BASTON Y LA VARITA (BastonAire, 26/09), lo de cada cuerpo.
const _MODO_BASTON := {
	CombatFX.Estilo.BASTON_GOLPE: BastonAire.Modo.GOLPE,
	CombatFX.Estilo.BASTONAZO: BastonAire.Modo.BASTONAZO_C,
	CombatFX.Estilo.VIENTO_LIMPIO: BastonAire.Modo.VIENTO_C,
	CombatFX.Estilo.FOCO_ARCANO: BastonAire.Modo.FOCO,
	CombatFX.Estilo.VELO_UMBRIO: BastonAire.Modo.VELO,
	CombatFX.Estilo.PURIFICAR: BastonAire.Modo.PURIFICAR,
	CombatFX.Estilo.CHISPA_VINCULADA: BastonAire.Modo.CHISPA,
	CombatFX.Estilo.EGIDA_MENOR: BastonAire.Modo.EGIDA,
}

# EL DIBUJO DE UN GOLPE DE DAGA (o de estoque), sobre el cuerpo de verdad (CombatFX.dibujo_en_mapa). En todas las
# maquinas, esquivado o no. 'vuelo' = lo que falta para el golpe, en tiempo de la pelea.
const _MODO_DISTANCIA := {CombatFX.Estilo.FLECHA: DistanciaAire.Modo.FLECHA,
	CombatFX.Estilo.FLECHA_SALTO: DistanciaAire.Modo.FLECHA, CombatFX.Estilo.ANDANADA: DistanciaAire.Modo.VIROTE,
	CombatFX.Estilo.VIROTE: DistanciaAire.Modo.VIROTE, CombatFX.Estilo.VIROTE_PASA: DistanciaAire.Modo.VIROTE_PASA,
	CombatFX.Estilo.FLECHA_CARGADA: DistanciaAire.Modo.FLECHA_GORDA,
	CombatFX.Estilo.FLECHA_PERFORA: DistanciaAire.Modo.FLECHA_PASA,
	CombatFX.Estilo.FLECHA_LLUVIA: DistanciaAire.Modo.LLUVIA,
	CombatFX.Estilo.FLECHA_CLAVA: DistanciaAire.Modo.FLECHA_PIES,
	CombatFX.Estilo.VIROTE_PESADO: DistanciaAire.Modo.VIROTE_GORDO,
	CombatFX.Estilo.VIROTE_PERNO: DistanciaAire.Modo.PERNO,
	CombatFX.Estilo.VIROTE_CLAVO: DistanciaAire.Modo.VIROTE_PIES,
	CombatFX.Estilo.RECARGA_FX: DistanciaAire.Modo.RECARGA,
	CombatFX.Estilo.TENSA_ARCO: DistanciaAire.Modo.TENSA}
const _MODO_SLIME := {CombatFX.Estilo.SLIME_GOLPE: SlimeAire.Modo.GOLPE, CombatFX.Estilo.SLIME_ESCUPE: SlimeAire.Modo.ESCUPE,
	CombatFX.Estilo.SLIME_TROMBA: SlimeAire.Modo.TROMBA, CombatFX.Estilo.SLIME_TROZO: SlimeAire.Modo.TROZO,
	CombatFX.Estilo.SLIME_IGNICION: SlimeAire.Modo.IGNICION}
# Los de los mutantes de la rata: [la mandibula de BestiaAire (-1 = ninguna), lo de RataAire encima].
const _MODO_RATA := {
	CombatFX.Estilo.RATA_MORDISCO_SOMBRA: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_FRENESI_SOMBRA: [BestiaAire.Modo.FRENESI, RataAire.Modo.JIRONES],
	CombatFX.Estilo.RATA_MORDISCO_CRISTAL: [BestiaAire.Modo.MORDISCO_SANGRA, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_FRENESI_CRISTAL: [BestiaAire.Modo.FRENESI, RataAire.Modo.ESQUIRLAS],
	CombatFX.Estilo.RATA_CORTE_CRISTAL: [-1, RataAire.Modo.CORTE],
	CombatFX.Estilo.RATA_VELO: [-1, RataAire.Modo.VELO]}
const _MODO_BESTIA := {CombatFX.Estilo.BESTIA_MORDISCO: BestiaAire.Modo.MORDISCO,
	CombatFX.Estilo.BESTIA_MORDISCO_SANGRA: BestiaAire.Modo.MORDISCO_SANGRA, CombatFX.Estilo.BESTIA_FRENESI: BestiaAire.Modo.FRENESI,
	CombatFX.Estilo.BESTIA_DENTELLADA: BestiaAire.Modo.DENTELLADA, CombatFX.Estilo.BESTIA_YUGULAR: BestiaAire.Modo.YUGULAR,
	CombatFX.Estilo.BESTIA_COLMILLO: BestiaAire.Modo.COLMILLO, CombatFX.Estilo.BESTIA_CORNADA: BestiaAire.Modo.CORNADA,
	CombatFX.Estilo.BESTIA_CHOQUE: BestiaAire.Modo.CHOQUE, CombatFX.Estilo.BESTIA_RAMALAZO: BestiaAire.Modo.RAMALAZO,
	CombatFX.Estilo.BESTIA_PEGOTE: BestiaAire.Modo.PEGOTE}
const _MODO_INSECTO := {CombatFX.Estilo.INSECTO_QUELICEROS: InsectoAire.Modo.QUELICEROS,
	CombatFX.Estilo.INSECTO_PONZONA: InsectoAire.Modo.PONZONA, CombatFX.Estilo.INSECTO_HEBRAS: InsectoAire.Modo.HEBRAS,
	CombatFX.Estilo.INSECTO_PALA: InsectoAire.Modo.PALA, CombatFX.Estilo.INSECTO_ARROLLA: InsectoAire.Modo.ARROLLA,
	CombatFX.Estilo.INSECTO_CAPARAZON: InsectoAire.Modo.CAPARAZON,
	CombatFX.Estilo.INSECTO_FORCIPULAS: InsectoAire.Modo.FORCIPULAS, CombatFX.Estilo.INSECTO_PATITAS: InsectoAire.Modo.PATITAS,
	CombatFX.Estilo.INSECTO_APRETON: InsectoAire.Modo.APRETON,
	CombatFX.Estilo.INSECTO_TAJO: InsectoAire.Modo.TAJO, CombatFX.Estilo.INSECTO_GUADANA: InsectoAire.Modo.GUADANA,
	CombatFX.Estilo.INSECTO_ESTOCADA: InsectoAire.Modo.ESTOCADA, CombatFX.Estilo.INSECTO_VIENTO: InsectoAire.Modo.VIENTO}

const _ESTILOS_MICONIDO := [CombatFX.Estilo.SIMA_PORRAZO, CombatFX.Estilo.SIMA_TOS, CombatFX.Estilo.SIMA_LATIGO,
	CombatFX.Estilo.SIMA_ESTOCADA, CombatFX.Estilo.SIMA_DESTELLO, CombatFX.Estilo.SIMA_ATRAE]
# Los colores del cordon de micelio (borde, cuerpo, luz): los de la lamina (miconido_efectos_pixel.CARNE).
const _CARNE_MICELIO := [Color8(40, 32, 26), Color8(160, 146, 120), Color8(244, 238, 222)]


# ¿Es del micónido (el normal, la Campana o el Florecido)? Los tres tienen el Latigazo de micelio en su hoja.
func _de_los_miconidos(cuerpo: Node2D) -> bool:
	return cuerpo != null and _tiene_anim_bicho(cuerpo, "micelio")


# Cual de los tres: "florecido" (lleva la Estocada), "campana" (el Destello) o "normal".
func _cual_miconido(cuerpo: Node2D) -> String:
	if _tiene_anim_bicho(cuerpo, "estocada"):
		return "florecido"
	return "campana" if _tiene_anim_bicho(cuerpo, "destello") else "normal"


# (10/11) LOS EFECTOS DEL MICONIDO SOBRE QUIEN RECIBE, en pixel y sin rejilla (los de su lamina aprobada):
#   PORRAZO  el basico: el aplaston de esporas (normal), el latigazo de luz (Campana) o el golpe de la espada (Florecido)
#   TOS      la tos de esporas en la cara: parda, de luz o de seta
#   LATIGO   el cordon de micelio de su mano a la espinilla (CintaPixel: lo que mide lo dice la pelea) y lo que ata
#   ESTOCADA esquirlas por detras y el agujero; DESTELLO el velo de Ciego; ATRAE las motas que vuelven a su campana
func _miconido_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var cu_a: Node2D = cuerpo_de(a)
	var cual: String = _cual_miconido(cu_a)
	var pies_v: Vector2 = pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_PORRAZO:
			var nombre: String = {"normal": "porrazo", "campana": "filamentos_golpe", "florecido": "tajo_golpe"}[cual]
			EfectoPixel.lanzar(arena, "miconido", nombre, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_TOS:
			var tos: String = {"normal": "tos_espora", "campana": "tos_luz", "florecido": "tos_seta"}[cual]
			EfectoPixel.lanzar(arena, "miconido", tos, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ESTOCADA:
			var hacia: Vector2 = pies_v - pies_de(a)
			EfectoPixel.lanzar(arena, "miconido", "estocada_golpe", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_DESTELLO:
			EfectoPixel.lanzar(arena, "miconido", "destello_golpe", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ATRAE:
			# una vez por turno suyo aunque tire de varios
			var f_now: int = Engine.get_process_frames()
			if int(cu_a.get_meta(&"atrae_visto", -1)) != f_now:
				cu_a.set_meta(&"atrae_visto", f_now)
				EfectoPixel.lanzar(arena, "miconido", "atrae", EfectoPixel.centro_sprite(cu_a, pies_de(a)), 0, cu_a, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_LATIGO:
			# LA MANO: la del brazo que lanza (la de siempre, MiconidoSprites.mano_del_latigo, escalada con el ancho de su
			# dibujo); hasta la espinilla.
			var caja_a: Rect2 = bulto_de(a)
			var eje: Vector2 = (pies_v - pies_de(a)).normalized() if pies_v.distance_squared_to(pies_de(a)) > 1.0 else Vector2.RIGHT
			var px: float = caja_a.size.x / (2.0 * MiconidoSprites.ALA_R.x) if caja_a.has_area() else 2.0
			var mano: Vector2 = pies_de(a) + MiconidoSprites.mano_del_latigo(eje) * px
			var espinilla: Vector2 = pies_v - Vector2(0.0, bulto_de(v).size.y * 0.2)
			var cinta: CintaPixel = CintaPixel.lanzar(arena, mano, espinilla, PackedColorArray(_CARNE_MICELIO),
				espera, 0.35, 0.25, 0.0, ritmo)
			if cinta != null:
				cinta.forma(1, 0.0, 1.6, 0.45, 2.0, 3.0)
			cuerpo_de(v).set_meta("atado_micelio", a.color_visual)
			var viejo = _raices.get(v)
			if viejo is BestiaAire:
				_raices.erase(v)
				if is_instance_valid(viejo):
					(viejo as BestiaAire).secar()


# (12/11) LA POLILLA Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada), cada uno en el color de quien
# lo lanza: lila la normal y la de luto, oro la Vigilia dorada, ceniza la Mortaja alada y rojo la Polilla insomne.
#   ALA      el basico: el roce de ala en la cara (5 dirs)
#   POLVO    el polvo en la cara (el Aleteo, las nubes, los conos, la pasiva de tocarla); el velo/miedo, al impacto
#   ATRAE    el Insomnio: las motas rojas que tiran de los de cerca, sobre ella
const _ESTILOS_POLILLA := [CombatFX.Estilo.SIMA_ALA, CombatFX.Estilo.SIMA_POLVO, CombatFX.Estilo.SIMA_VELO,
	CombatFX.Estilo.SIMA_ATRAE]


# (13/11) LA ABERRACION Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada). La electricidad, violeta por
# fuera y cian por dentro (no el azul de la araña).
#   TENTACULO  el basico y el Latigazo (base y Masa): el tentaculo SALE DEL QUE AZOTA en su sprite (Aberracion3DSprites.punta)
#              hasta quien recibe, y alli el destello y el verdugon; la Masa, con su lila y las chispas. El Chispazo del Ojo
#              va por ABERRACION_CHISPAZO.
#   MIRADA     sobre quien pilla la Mirada del vacio: el ojo negro y el Miedo (el cono lo pinta su gesto)
#   CHISPAZO / RAYO / CUELGAN / CHISPAS / CONDUCTORA  lo electrico, ver CombatFX.Estilo
const _ESTILOS_ABERRACION := [CombatFX.Estilo.FIERA_TENTACULO, CombatFX.Estilo.FIERA_MIRADA,
	CombatFX.Estilo.ABERRACION_CHISPAZO, CombatFX.Estilo.ABERRACION_RAYO, CombatFX.Estilo.ABERRACION_CUELGAN,
	CombatFX.Estilo.ABERRACION_CHISPAS, CombatFX.Estilo.ABERRACION_CONDUCTORA]
# El rayo: [cuerpo, medio, nucleo] (RayoPixel) y su borde. El tentaculo: [borde, cuerpo, luz] (CintaPixel).
const _RAYO_ABERRACION := [Color8(150, 72, 228), Color8(110, 235, 255), Color8(236, 255, 255)]
const _RAYO_ABERRACION_B := Color8(34, 8, 66)
const _TENT_ABERRACION := [Color8(31, 10, 31), Color8(92, 46, 105), Color8(204, 158, 204)]
const _TENT_GALVANICA := [Color8(31, 10, 31), Color8(142, 100, 175), Color8(110, 235, 255)]


# ¿Es una aberracion (la normal o sus mutantes)? Solo ellas gritan (alarido) o cuelgan los tentaculos.
func _de_las_aberraciones(cuerpo: Node2D) -> bool:
	return cuerpo != null and (_tiene_anim_bicho(cuerpo, "alarido") or _tiene_anim_bicho(cuerpo, "tentaculos"))


func _rayo_aberracion(arena: Node, desde: Vector2, hasta: Vector2, grueso: float, espera: float, ritmo: float) -> void:
	RayoPixel.lanzar(arena, desde, hasta, grueso, PackedColorArray(_RAYO_ABERRACION), 0.06, 0.1, 0.18, espera, ritmo,
		_RAYO_ABERRACION_B)


func _aberracion_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var pies_v: Vector2 = pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	var cu_a: Node2D = cuerpo_de(a)
	var pecho: Vector2 = bulto_de(v).get_center()
	match estilo:
		CombatFX.Estilo.FIERA_TENTACULO:
			var galv: bool = a.mutacion == &"galvanica"
			var desde: Vector2 = Aberracion3DSprites.punta(cu_a, bulto_de(a).get_center(), &"galvanica" if galv else &"")
			var cinta: CintaPixel = CintaPixel.lanzar(arena, desde, pecho,
				PackedColorArray(_TENT_GALVANICA if galv else _TENT_ABERRACION), maxf(vuelo, 0.08), 0.12, 0.25, 0.0, ritmo)
			if cinta != null:
				cinta.forma(1, 0.0, 2.2, 0.5, 6.0, 2.0)
			var hacia: Vector2 = pies_v - pies_de(a)
			EfectoPixel.lanzar(arena, "aberracion", "latigo_golpe", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
			if galv:
				EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.FIERA_MIRADA:
			EfectoPixel.lanzar(arena, "aberracion", "mirada_ojo", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CHISPAZO:
			_rayo_aberracion(arena, Aberracion3DSprites.punta(cu_a, bulto_de(a).get_center(), &"ojo"), pecho, 2.2,
				maxf(espera - 0.06, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CUELGAN:
			var abajo: Vector2 = Aberracion3DSprites.punta(cu_a, pies_de(a), &"cuelgan")
			abajo.x = lerpf(abajo.x, pecho.x, 0.5)
			_rayo_aberracion(arena, abajo, pecho, 1.6, maxf(espera - 0.04, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_CONDUCTORA:
			_rayo_aberracion(arena, bulto_de(a).get_center(), pecho, 2.0, maxf(espera - 0.04, 0.0), ritmo)
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.ABERRACION_RAYO, CombatFX.Estilo.ABERRACION_CHISPAS:
			EfectoPixel.lanzar(arena, "aberracion", "chispas", pies_v, 0, null, espera, -1.0, ritmo)


# ¿Es una polilla (la normal, la de luto o una de sus mutantes)? Todas, y solo ellas, aletean.
func _de_las_polillas(cuerpo: Node2D) -> bool:
	return cuerpo != null and _tiene_anim_bicho(cuerpo, "aletear")


# El color de sus efectos, por su mutacion.
static func color_polilla(c: Combatant) -> String:
	if c == null:
		return "polvo"
	match c.mutacion:
		&"vigilia":
			return "oro"
		&"mortaja":
			return "ceniza"
		&"insomne":
			return "rojo"
	return "polvo"


func _polilla_pixel(arena: Node, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var col: String = color_polilla(a)
	var pies_v: Vector2 = pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_ALA:
			var hacia: Vector2 = pies_v - pies_de(a)
			EfectoPixel.lanzar(arena, "polilla", "roce_" + col, pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_POLVO:
			EfectoPixel.lanzar(arena, "polilla", "polvo_" + col, pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_VELO:
			EfectoPixel.lanzar(arena, "polilla", "velo", pies_v, 0, null, espera, -1.0, ritmo)
		CombatFX.Estilo.SIMA_ATRAE:
			# una vez por turno suyo aunque tire de varios
			var cu_a: Node2D = cuerpo_de(a)
			var f_now: int = Engine.get_process_frames()
			if cu_a != null and int(cu_a.get_meta(&"atrae_visto", -1)) != f_now:
				cu_a.set_meta(&"atrae_visto", f_now)
				EfectoPixel.lanzar(arena, "polilla", "insomnio", EfectoPixel.centro_sprite(cu_a, pies_de(a)), 0, cu_a, espera,
					-1.0, ritmo)


# (18/11) LA CHUPASIMAS Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada,
# tools/sprites_sdf/chupasimas_efectos_horno.py):
#   VENTOSA  el basico, el Adherirse y el Sorbo: la ventosa llega abierta y se cierra en la cara (de dientes; en azul la de
#            quien bebe mana: la Vidriada y lo magico de la Madre), y si bebe, gotas AZULES de la victima a su boca
#   CHUPADA  cada chupada del Drenaje: gotas de sangre (la normal y el Coagulo), de mana (la Vidriada) o de las dos (la
#            Madre); a quien tiene la Costra de sangre, ademas, la costra SE LE CUAJA por el lomo
#   ABERRACION_RAYO (el estilo del Rayo del ojo, que es el suyo de mapa): el RAYO DE MANA, un haz recto de la boca al final
#            de su linea con el GROSOR DE LA CARGA, que viaja en el peso del golpe (CombatEnemigos._peso_rayo)
# Lo de la costra que no sale de un golpe suyo (romperse, chorrear con el agua) va en _tick_costra y en _chupasimas_recibe.
const _ESTILOS_CHUPASIMAS := [CombatFX.Estilo.SIMA_VENTOSA, CombatFX.Estilo.SIMA_CHUPADA, CombatFX.Estilo.ABERRACION_RAYO]
const _RAYO_MANA := [Color8(40, 100, 220), Color8(84, 168, 255), Color8(226, 242, 255)]
const _RAYO_MANA_B := Color8(16, 40, 110)
const _RAYO_MANA_AB := preload("res://resources/abilities/chupasimas_rayo_mana.tres")
const _GOTA_FPS := 12.0          # el ritmo de su lamina: una gota cada 0,9 marcos, 4 marcos de vuelo, 9 celdas de arco
const _GOTA_CADA := 0.9
const _GOTA_VUELO := 4.0
const _GOTA_ARCO := 9.0
const _VENTOSA_CIERRA := 2.0     # el marco en que la ventosa se cierra (el que tiene que caer con el golpe)
const _CUAJA_SALE := 2.0         # la costra se empieza a cuajar dos marcos despues de la chupada (a 11 fps)
const _CUAJA_LISTA := 10.0       # y en el marco 10 ya esta marron: ahi se le pone la hoja con la costra
const CELDA_PX: float = SpriteLienzo.UNIDADES_POR_CELDA   # una celda de sus laminas, en el mundo


# ¿Es una chupasimas (la normal o sus mutantes)? Por su ficha: la garrapata tambien usa la ventosa y la chupada.
func _de_las_chupasimas(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"chupasimas"


# Cual de las dos con costra es (sus hojas de cuajar/chorrear/postillas se midieron en su cuerpo).
static func _costra_de(c: Combatant) -> String:
	return "madre" if c.mutacion == &"madre" else "coagulo"


# SU BOCA: el borde de su dibujo hacia 'hacia' (lo de su lamina: chupasimas_efectos_pixel.frente).
func _boca_chupasimas(a: Combatant, hacia: Vector2) -> Vector2:
	var caja: Rect2 = bulto_de(a)
	var d: Vector2 = hacia.normalized() if hacia.length_squared() > 0.01 else Vector2.DOWN
	return caja.get_center() + Vector2(d.x * caja.size.x, d.y * caja.size.y) * 0.45 - Vector2(0.0, 2.0 * CELDA_PX)


# Las gotas de 'desde' (la victima) a 'hasta' (su boca), una tras otra, cada una en su arco. 'pal' = sangre | mana.
func _gotas_chupasimas(arena: Node, desde: Vector2, hasta: Vector2, pal: String, n: int, espera: float, ritmo: float,
		semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var vuelo: float = _GOTA_VUELO / _GOTA_FPS
	for i in n:
		var sale: float = espera + (float(i) * _GOTA_CADA + rng.randf_range(0.0, 0.4)) / _GOTA_FPS
		var o := Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-3.0, 3.0)) * CELDA_PX
		var g: EfectoPixel = EfectoPixel.lanzar(arena, "chupasimas", "gota_entra_" + pal, hasta, 0, null, sale + vuelo, -1.0,
			ritmo)
		if g != null:
			g.poner_vuelo("chupasimas", "gota_" + pal, desde + o, hasta, _GOTA_ARCO * CELDA_PX, vuelo)


# ¿Bebe mana este golpe suyo? Todo lo de la Vidriada; de la Madre, todo menos el Adherirse (fisico). Sale de su mutacion y
# de la animacion del golpe, que viajan: se ve igual en el espejo.
static func _bebe_mana_vis(a: Combatant, anim: StringName) -> bool:
	return a.mutacion == &"vidriada" or (a.mutacion == &"madre" and anim != &"adherirse")


func _chupasimas_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float,
		ritmo: float) -> void:
	var cu_a: Node2D = cuerpo_de(a)
	var pies_v: Vector2 = pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	var semilla: int = int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)
	var hacia: Vector2 = pies_v - pies_de(a)
	var boca: Vector2 = _boca_chupasimas(a, hacia)
	# de donde salen las gotas: la cabeza de quien recibe (la de su lamina: 16 celdas sobre los pies)
	var cabeza: Vector2 = pies_v - Vector2(0.0, 16.0 * CELDA_PX)
	match estilo:
		CombatFX.Estilo.SIMA_VENTOSA:
			var mana: bool = _bebe_mana_vis(a, StringName(ev.get("anim", &"")))
			EfectoPixel.lanzar(arena, "chupasimas", "ventosa_mana" if mana else "ventosa_dientes", pies_v, 0, null,
				maxf(espera - _VENTOSA_CIERRA / _GOTA_FPS, 0.0), -1.0, ritmo)
			if mana:
				_gotas_chupasimas(arena, cabeza, boca, "mana", 4, espera, ritmo, semilla)
		CombatFX.Estilo.SIMA_CHUPADA:
			var pals: Array = ["sangre"]
			if a.mutacion == &"vidriada":
				pals = ["mana"]
			elif a.mutacion == &"madre":
				pals = ["sangre", "mana"]
			for j in pals.size():
				_gotas_chupasimas(arena, cabeza + Vector2(0.0, 3.0 * CELDA_PX), boca, pals[j], 6,
					espera + float(j) * 0.6 / _GOTA_FPS, ritmo, semilla + j * 7)
			# LA COSTRA SE CUAJA (una vez por chupada aunque el Drenaje toque a varios): gotas rojas que le suben por el lomo
			# y se oscurecen. La hoja con la costra se le pone cuando ya esta marron (_tick_costra mira 'cuaja_hasta').
			var f_now: int = Engine.get_process_frames()
			if a.costra_sangre > 0.0 and cu_a != null and int(cu_a.get_meta(&"cuaja_visto", -1)) != f_now:
				cu_a.set_meta(&"cuaja_visto", f_now)
				var sale: float = espera + _CUAJA_SALE / 11.0
				EfectoPixel.lanzar(arena, "chupasimas", "cuaja_" + _costra_de(a), EfectoPixel.centro_sprite(cu_a, pies_de(a)),
					SpriteLienzo.dir8(_mirada_de(cu_a)), cu_a, sale, -1.0, ritmo)
				cu_a.set_meta(&"cuaja_hasta", Time.get_ticks_msec()
					+ int((sale + _CUAJA_LISTA / 11.0) * 1000.0 / maxf(ritmo, 0.05)))
		CombatFX.Estilo.ABERRACION_RAYO:
			# UN HAZ POR RAYO aunque la linea pille a varios
			var f_r: int = Engine.get_process_frames()
			if cu_a == null or int(cu_a.get_meta(&"rayo_visto", -1)) == f_r:
				return
			cu_a.set_meta(&"rayo_visto", f_r)
			var carga: float = AbilityData.carga_de_peso(float(ev.get("peso", 1.0)))
			var dir_r: Vector2 = hacia.normalized() if hacia.length_squared() > 1.0 else _mirada_de(cu_a).normalized()
			var hasta: Vector2 = pies_de(a) + dir_r * _RAYO_MANA_AB.forma_radio
			hasta.y -= 16.0 * CELDA_PX * 0.6   # a la altura del pecho, como sale de su boca
			var antes: float = 2.0 / 11.0      # los dos marcos en que se le junta el mana en la boca
			var t0: float = maxf(espera - antes, 0.0)
			EfectoPixel.lanzar(arena, "chupasimas", "rayo_boca_%d" % clampi(int(round(carga * 2.0)), 0, 2), boca, 0, null, t0,
				-1.0, ritmo)
			RayoPixel.lanzar(arena, boca, hasta, 1.2 + 3.6 * carga, PackedColorArray(_RAYO_MANA), 0.05, 0.27, 0.36,
				t0 + antes, ritmo, _RAYO_MANA_B)
			# LLENO: chispas a lo largo del haz
			if carga > 0.6:
				var rng := RandomNumberGenerator.new()
				rng.seed = semilla
				for i in int(4.0 * carga):
					var s: float = rng.randf_range(0.2, 1.0)
					var p: Vector2 = boca.lerp(hasta, s) + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)) * CELDA_PX
					EfectoPixel.lanzar(arena, "chupasimas", "chispa_mana", p, 0, null, t0 + antes + rng.randf_range(0.0, 0.2),
						-1.0, ritmo)


# LO QUE LE PASA A LA COSTRA DE SANGRE AL RECIBIR (18/11): un golpe de AGUA con la costra puesta la hace CHORREAR (el x1,3).
# Del elemento del golpe y de la costra que se ve, que viajan: igual en el espejo.
func _chupasimas_recibe(arena: Node, ev: Dictionary, v: Combatant, vuelo: float, ritmo: float) -> void:
	if v == null or v.costra_sangre <= 0.0 or v.costra_vista() <= 0.0 or bool(ev.get("evadido", false)):
		return
	if int(ev.get("elem", -1)) != Elementos.Elemento.AGUA:
		return
	var cu: Node2D = cuerpo_de(v)
	var f_now: int = Engine.get_process_frames()
	if cu == null or int(cu.get_meta(&"chorrea_visto", -1)) == f_now:
		return
	cu.set_meta(&"chorrea_visto", f_now)
	EfectoPixel.lanzar(arena, "chupasimas", "chorrea_" + _costra_de(v), EfectoPixel.centro_sprite(cu, pies_de(v)),
		SpriteLienzo.dir8(_mirada_de(cu)), cu, maxf(vuelo - 1.0 / 12.0, 0.0), -1.0, ritmo)


# (18/11) EL CHILLON Y SUS MUTANTES, en pixel y sin rejilla (los de su lamina aprobada,
# tools/sprites_sdf/chillon_efectos_horno.py). Por cada uno que recibe:
#   SIMA_PALETOS  el basico y cada mordisco del Picado: los dos paletos, por la linea del mordisco (y el eco al que va en
#                 sigilo, como antes)
#   SIMA_OIDOS    el Chillido: los oidos en blanco y tiembla. El CHILLIDO DE OSCURIDAD (su gesto 'chillido_oscuro', que viaja)
#                 usa el mismo estilo: a quien se queda A oscuras se le apaga la luz y, si quien chilla Bebe la luz, unas
#                 motas de luz vuelan de el al bicho.
# Lo del suelo (la sombra del Chillido de oscuridad y las ondas del normal) lo pinta SueloRoto (CHILLON_SOMBRA/CONO).
# (20/11) EL ACECHADOR Y SUS MUTANTES (la Sombra sin rostro pega con su mismo kit; el Cazador, su basico y su Salto), en
# pixel y sin rejilla (los de su lamina aprobada, tools/sprites_sdf/acechador_efectos_horno.py). Por cada uno que recibe:
#   FIERA_FAUCES      el basico: las fauces se cierran y destello
#   FIERA_ZARPA       cada golpe del Zarpazo doble: tres zarpazos, el primero con una mano y el segundo con la otra
#   FIERA_YUGULAR     el Salto: la estela oscura en arco desde donde despega y, al caer, el bocado con la sangre
#   FIERA_DENTELLADA  cada mordisco: el bocado con la sangre (la sangre va en la hoja: no se suma la de SangreMapa)
const _ESTILOS_ACECHADOR := [CombatFX.Estilo.FIERA_FAUCES, CombatFX.Estilo.FIERA_ZARPA, CombatFX.Estilo.FIERA_YUGULAR,
	CombatFX.Estilo.FIERA_DENTELLADA]
const _ACECHADOR_TOCA := {"fauces": 3.0 / 16.0, "fauces_sangre": 3.0 / 14.0, "zarpa": 2.0 / 16.0}
const _ESTELA_SALTO := 6.0 / 14.0   # de que despega a que muerde, en la hoja de la estela


# ¿Es un acechador (el normal o sus mutantes)? Por su ficha.
func _de_los_acechadores(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"acechador"


func _acechador_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float,
		ritmo: float) -> void:
	var pies_v: Vector2 = pies_de(v)
	var hacia: Vector2 = pies_v - pies_de(a)
	var dir: int = SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.FIERA_FAUCES:
			EfectoPixel.lanzar(arena, "acechador", "fauces", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_ZARPA:
			var hoja: String = "zarpa_i" if int(ev.get("tanda", 0)) % 2 == 0 else "zarpa_d"
			EfectoPixel.lanzar(arena, "acechador", hoja, pies_v, 0, null,
				maxf(espera - float(_ACECHADOR_TOCA["zarpa"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_YUGULAR:
			EfectoPixel.lanzar(arena, "acechador", "estela", pies_de(a), dir, null, maxf(espera - _ESTELA_SALTO, 0.0), -1.0, ritmo)
			EfectoPixel.lanzar(arena, "acechador", "fauces_sangre", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces_sangre"]), 0.0), -1.0, ritmo)
		CombatFX.Estilo.FIERA_DENTELLADA:
			EfectoPixel.lanzar(arena, "acechador", "fauces_sangre", pies_v, dir, null,
				maxf(espera - float(_ACECHADOR_TOCA["fauces_sangre"]), 0.0), -1.0, ritmo)


const UNA_POR_ACCION_MS := 1200   # los golpes de UNA accion llegan dentro de este rato
var _media_luna_hecha: Dictionary = {}   # "quien:semilla" -> ms (una hoja por accion, no una por cada uno que pilla)


# (20/11) LA LUNA DEL CIELO (LunaCielo): mientras haya un Cazador lunar vivo (su pasiva FASES_LUNA, que viaja), flota sobre
# el centro de la pelea con su fase y los puntos de su Paciencia (los dos viajan al espejo: combat_espejo, campo 12).
var _luna: LunaCielo = null

func _tick_luna() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	var caz: Combatant = null
	for e in _pantalla._enemies:
		if (e as Combatant).is_alive() and (e as Combatant).has_status(StatusEffects.Id.FASES_LUNA):
			caz = e
			break
	if caz == null:
		_quitar_luna()
		return
	if _luna == null or not is_instance_valid(_luna):
		var r: Rect2 = arena.rect
		_luna = LunaCielo.crear(arena, Vector2(r.get_center().x, r.position.y + r.size.y * 0.22))
	_luna.poner_fase(maxi(caz.fase_luna, 0))
	_luna.poner_puntos(caz.paciencia_carga)
	# (20/11, el jefe: "que la luna empiece a temblar en cuanto aulle, para que se sepa que va a caer") mientras CARGA la
	# Caida, la luna tiembla. 'charging' viaja al espejo con su estado: tiembla en todas las pantallas.
	_luna.temblar(caz.charging != null and int(caz.charging.fx_estilo) == CombatFX.Estilo.LUNA_CAIDA)


func _quitar_luna() -> void:
	if _luna != null and is_instance_valid(_luna):
		_luna.irse()
	_luna = null


# LA CAIDA DE LA LUNA (su idea): la luna de la pelea cae sobre ellos justo cuando pega y vuelve flotando. Una por accion.
func _caida_luna(ev: Dictionary, a: Combatant, v: Combatant, vuelo: float) -> void:
	# UNA POR ACCION aunque pille a varios: cada golpe trae su semilla, asi que va por quien la lanza y un rato (no por
	# la semilla, que con tres alcanzados la hacia caer tres veces)
	var clave: String = "caida:%d" % a.get_instance_id()
	var ahora: int = Time.get_ticks_msec()
	for k in _media_luna_hecha.keys():
		if ahora - int(_media_luna_hecha[k]) > UNA_POR_ACCION_MS:
			_media_luna_hecha.erase(k)
	if _media_luna_hecha.has(clave):
		return
	_media_luna_hecha[clave] = ahora
	_tick_luna()
	if _luna == null or not is_instance_valid(_luna):
		return
	# 'vuelo' es tiempo de la pelea: en segundos reales, partido por escala_tiempo (y la luna, a su ritmo)
	var esc: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else CombatFX.RITMO_BASE
	var r: float = _ritmo_cuerpo()
	_luna.caer(pies_de(v), maxf(vuelo / maxf(esc, 0.01) - (LunaCielo.T_ALZA + LunaCielo.T_CAE) / r, 0.0), r)


func _media_luna_pixel(arena: Node, ev: Dictionary, a: Combatant, v: Combatant, vuelo: float, ritmo: float) -> void:
	var clave: String = "media:%d" % a.get_instance_id()   # (una por accion: ver _caida_luna)
	var ahora: int = Time.get_ticks_msec()
	for k in _media_luna_hecha.keys():
		if ahora - int(_media_luna_hecha[k]) > UNA_POR_ACCION_MS:
			_media_luna_hecha.erase(k)
	if _media_luna_hecha.has(clave):
		return
	_media_luna_hecha[clave] = ahora
	var hacia: Vector2 = pies_de(v) - pies_de(a)
	var n: Vector2 = hacia.normalized() if hacia.length_squared() > 1.0 else Vector2.RIGHT
	# de su frente: un poco por delante de su bulto y a la altura del pecho
	var frente: Vector2 = pies_de(a) + n * bulto_de(a).size.x * 0.3 - Vector2(0.0, 8.0 * CELDA_PX)
	EfectoPixel.lanzar(arena, "acechador", "media_luna", frente, SpriteLienzo.dir8(n), null,
		maxf(vuelo - 2.0 / 18.0, 0.0), -1.0, ritmo)


# (20/11) LA MARCA DE LA LUNA a la vista: mientras alguien la lleve (el estado viaja al espejo), la creciente sobre su
# cabeza (la B de su lamina), pegada a el. Se mira cada fotograma, como el olor.
var _marcas: Dictionary = {}   # Combatant -> EfectoPixel

const MARCA_ALTO := 8.0   # celdas de su lamina por encima de la cabeza (la creciente mide ~13 de alto)

func _tick_marcas() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	for c in _pantalla._aliados + _pantalla._enemies:
		var cb: Combatant = c
		var lleva: bool = cb.is_alive() and cb.has_status(StatusEffects.Id.MARCA_LUNA) and cuerpo_de(cb) != null
		var n = _marcas.get(cb)
		if lleva and (n == null or not is_instance_valid(n)):
			# (20/11, lo vio el jefe) sobre la CABEZA del DIBUJO (bulto_visual), no sobre lo que recibe los golpes (bulto_de,
			# en los marcados a mano son los pies: quedaba a media altura). La luna va centrada en su ancla: un radio arriba.
			var b: Rect2 = bulto_visual(cb)
			var tope: float = b.position.y
			# LOS TUYOS: su caja (PoseJugador.CAJA_CUERPO) es la de los pies; la cabeza esta a ALTO_MUNDO sobre ellos
			if _pantalla._aliados.has(cb):
				tope = pies_de(cb).y - PoseJugador.ALTO_MUNDO
			n = EfectoPixel.lanzar(arena, "acechador", "marca", Vector2(b.get_center().x, tope - MARCA_ALTO * CELDA_PX), 0,
				cuerpo_de(cb))
			_marcas[cb] = n
		elif not lleva and n != null:
			_marcas.erase(cb)
			if is_instance_valid(n):
				(n as Node).queue_free()


func _quitar_marcas() -> void:
	for c in _marcas:
		if is_instance_valid(_marcas[c]):
			(_marcas[c] as Node).queue_free()
	_marcas.clear()


# (20/11) FUNDIRSE Y EMERGER de los mutantes del acechador (la A de su lamina): al esconderse, su animacion de fundirse y
# el charco de humo (la Sombra) o de niebla azul (el Cazador), y no desaparece hasta acabarla; al salir, los ojos se
# encienden en el charco y se abre. Al empezar la pelea ya escondido, nada (no se ha fundido: ya estaba).
const FUNDIRSE_MS := 850

func _variante_sombra(e: Combatant) -> String:
	return "cazador" if e.mutacion == &"cazador" else "sombra"


func _al_fundirse(e: Combatant, cu: Node2D) -> void:
	# (20/11, lo vio el jefe en multi: se escondia "sin transicion") por su PASIVA A LA VISTA (PACIENCIA), que viaja: en el
	# espejo el bicho es un maniqui y paciencia_turnos (de su ficha) vale 0.
	if not e.has_status(StatusEffects.Id.PACIENCIA) or not _de_los_acechadores(cu):
		return
	if not cu.has_meta(&"ya_peleando"):
		cu.set_meta(&"ya_peleando", true)
		return
	var arena: ArenaCombate = _arena()
	if arena != null:
		EfectoPixel.lanzar(arena, "acechador", "charco_" + _variante_sombra(e), pies_de(e))
	if _tiene_anim_bicho(cu, "fundirse") or _tiene_anim_bicho(cu, "fundirse_0"):
		gesto_bicho_en_mapa(e, &"fundirse", -1.0)
		cu.set_meta(&"fundiendo_hasta", Time.get_ticks_msec() + FUNDIRSE_MS)


func _al_emerger(cu: Node2D) -> void:
	cu.remove_meta(&"fundiendo_hasta")
	cu.set_meta(&"ya_peleando", true)
	for e in _pantalla._enemies:
		if cuerpo_de(e) == cu:
			if (e as Combatant).is_alive() and (e as Combatant).has_status(StatusEffects.Id.PACIENCIA) and _de_los_acechadores(cu):
				var arena: ArenaCombate = _arena()
				if arena != null:
					EfectoPixel.lanzar(arena, "acechador", "emerge_" + _variante_sombra(e), pies_de(e))
			return


const _ESTILOS_CHILLON := [CombatFX.Estilo.SIMA_PALETOS, CombatFX.Estilo.SIMA_OIDOS]
const _CHILLON_FPS := 12.0
const _PALETOS_TOCA := 2.0     # el marco en que se clavan (el que cae con el golpe)
const _FAROL_APAGA := 6.0      # el marco en que la luz ya se ha apagado: ahi salen las motas
const _MOTA_VUELO := 4.0       # marcos de vuelo de cada mota, y el arco (celdas)
const _MOTA_ARCO := 10.0


# ¿Es un chillon (el normal, sus mutantes o la cria de la Piña)? Por su ficha.
func _de_los_chillones(cuerpo: Node2D) -> bool:
	if cuerpo == null:
		return false
	var ed = cuerpo.get("data")
	return ed is EnemyData and (ed as EnemyData).sprite_gen == &"chillon"


func _chillon_pixel(arena: Node, ev: Dictionary, estilo: int, a: Combatant, v: Combatant, vuelo: float, ritmo: float,
		semilla: int) -> void:
	var pies_v: Vector2 = pies_de(v)
	var espera: float = maxf(vuelo, 0.0)
	match estilo:
		CombatFX.Estilo.SIMA_PALETOS:
			# LA ECOLOCALIZACION (30/09): al que va en sigilo le llega su eco y se le ve entero un momento.
			if a.ecolocaliza and v.en_sigilo():
				var eco: PasivaAire = PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ECO, bulto_de(a), bulto_de(v), pies_v,
					semilla, vuelo, ritmo)
				if eco != null:
					cuerpo_de(v).set_meta(&"revelado_hasta", Time.get_ticks_msec()
						+ int((eco._viaje - vuelo + REVELADO_ECO) * 1000.0 / maxf(ritmo, 0.05)))
			var hacia: Vector2 = pies_v - pies_de(a)
			EfectoPixel.lanzar(arena, "chillon", "paletos", pies_v,
				SpriteLienzo.dir8(hacia) if hacia.length_squared() > 1.0 else 0, null,
				maxf(espera - _PALETOS_TOCA / _CHILLON_FPS, 0.0), -1.0, ritmo)
		CombatFX.Estilo.SIMA_OIDOS:
			if StringName(ev.get("anim", &"")) != &"chillido_oscuro":
				EfectoPixel.lanzar(arena, "chillon", "oidos", pies_v, 0, null, espera, -1.0, ritmo)
				_temblar_presa(v, vuelo)
				return
			# A OSCURAS: solo a quien de verdad se ha quedado (el estado ya esta puesto, y viaja: igual en el espejo).
			if not v.has_status(StatusEffects.Id.A_OSCURAS):
				return
			EfectoPixel.lanzar(arena, "chillon", "farol", pies_v, 0, null, espera, -1.0, ritmo)
			# BEBE LA LUZ: las motas, de su luz (9 celdas sobre la cabeza) al cuerpo del bicho. Por el ESTADO (su pasiva a la
			# vista), que viaja: en el espejo el bicho es un maniqui sin los numeros de su ficha.
			if not a.has_status(StatusEffects.Id.BEBE_LUZ):
				return
			var cu_a: Node2D = cuerpo_de(a)
			var hasta: Vector2 = EfectoPixel.centro_sprite(cu_a, pies_de(a))
			var luz: Vector2 = pies_v - Vector2(0.0, 25.0 * CELDA_PX)
			var rng := RandomNumberGenerator.new()
			rng.seed = semilla
			var dur: float = _MOTA_VUELO / _CHILLON_FPS
			for i in 4:
				var sale: float = espera + (_FAROL_APAGA - 3.0 + float(i) * 0.7 + rng.randf_range(0.0, 0.3)) / _CHILLON_FPS
				var o := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)) * CELDA_PX
				var m: EfectoPixel = EfectoPixel.lanzar(arena, "chillon", "mota_entra", hasta, 0, null, sale + dur, -1.0, ritmo)
				if m != null:
					m.poner_vuelo("chillon", "mota", luz + o, hasta, _MOTA_ARCO * CELDA_PX, dur)


const _MODO_SIMA := {CombatFX.Estilo.SIMA_PORRAZO: SimaAire.Modo.PORRAZO, CombatFX.Estilo.SIMA_TOS: SimaAire.Modo.TOS,
	CombatFX.Estilo.SIMA_LATIGO: SimaAire.Modo.LATIGO, CombatFX.Estilo.SIMA_VENTOSA: SimaAire.Modo.VENTOSA,
	CombatFX.Estilo.SIMA_CHUPADA: SimaAire.Modo.CHUPADA, CombatFX.Estilo.SIMA_OIDOS: SimaAire.Modo.OIDOS,
	CombatFX.Estilo.SIMA_PALETOS: SimaAire.Modo.PALETOS, CombatFX.Estilo.SIMA_ALA: SimaAire.Modo.ALA,
	CombatFX.Estilo.SIMA_POLVO: SimaAire.Modo.POLVO, CombatFX.Estilo.SIMA_VELO: SimaAire.Modo.VELO}

# ------------------------------------------------------------
#  LAS PASIVAS DEL REPASO Y LOS AVISOS (30/09, PasivaAire; ver la memoria pasivas-de-enemigos)
# ------------------------------------------------------------
const EMBOSCADA_BOCA := 1.5    # el mordisco de la araña a quien esta en su tela, mas grande
const REVELADO_ECO := 0.8      # lo que se le ve entero al que pilla el eco, desde que le llega
const AVISO_INTERRUMPIDO_C := Color(1.0, 0.55, 0.35)
const AVISO_RETRASO_C := Color(0.72, 0.74, 0.8)
const AVISO_INMUNE_C := Color(0.8, 0.85, 0.95)

# La EMBOSCADA: 'a' es de las que cazan en su tela y 'v' esta pegado en ella (en todas las maquinas: el estado viaja).
func emboscada(a: Combatant, v: Combatant) -> bool:
	return a != null and v != null and a.emboscada_mult != 1.0 and v.has_status(StatusEffects.Id.PEGAJOSO)


# La marca del numero (CombatFX.marca_numero): la ✱ si el golpe es de la Emboscada.
func marca_numero(ev: Dictionary) -> String:
	if not _pantalla.tactico or bool(ev.get("evadido", false)):
		return ""
	var estilo: int = int(ev.get("estilo", 0))
	if estilo not in [CombatFX.Estilo.INSECTO_QUELICEROS, CombatFX.Estilo.INSECTO_PONZONA]:
		return ""
	return " ✱" if emboscada(_de_bloque(ev["ba"]), _de_bloque(ev["bv"])) else ""


func _dibujo_pasiva(ev: Dictionary, vuelo: float) -> void:
	var arena: ArenaCombate = _arena()
	var v: Combatant = _de_bloque(ev["bv"])
	var a: Combatant = _de_bloque(ev["ba"])
	if arena == null or v == null or cuerpo_de(v) == null:
		return
	var estilo: int = int(ev.get("estilo", 0))
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	var semilla: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
	var caja_a: Rect2 = bulto_de(a) if a != null and cuerpo_de(a) != null else Rect2()
	match estilo:
		CombatFX.Estilo.PASIVA_LLAMADA:
			# El rey (a) llama a su camada al pegar a su victima (v).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.LLAMADA, caja_a, bulto_de(v), pies_de(v), semilla, vuelo, ritmo)
		CombatFX.Estilo.PASIVA_ARDE:
			# Del slime (a) a quien le pego (v).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ARDE, caja_a, bulto_de(v), pies_de(v), semilla, vuelo, ritmo)
		CombatFX.Estilo.PASIVA_DESTELLO:
			# Sobre la segadora (a), del lado de quien le pega (v).
			if caja_a.has_area():
				PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.DESTELLO, bulto_de(v), caja_a, pies_de(a), semilla, vuelo, ritmo)
		CombatFX.Estilo.AVISO_INTERRUMPIDO:
			# (04/11) Ya se sabe que no va a soltarla: su 'interrumpe' sale ahora, sin esperar a T_CARGA_SUELTA (bajado del aire
			# se quedaba 1,5 s flotando). El aviso llega a todas las pantallas.
			if _poses_carga.has(v):
				_poses_carga[v]["t"] = T_CARGA_SUELTA
			# El peso dice que era: 1 la carga de un arma, 0,5 un conjuro (su circulo se rompe aparte, circulo_acaba).
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, Rect2(), bulto_de(v), pies_de(v), semilla, vuelo, ritmo,
				1.0 if float(ev.get("peso", 1.0)) > 0.75 else 0.0)
			if _pantalla._fx != null:
				_pantalla._fx.texto_sobre(ev["bv"], "¡INTERRUMPIDO!", AVISO_INTERRUMPIDO_C, 16)
		CombatFX.Estilo.AVISO_RETRASO:
			# EL EMPUJON PEQUEÑO: el peso lleva cuanto y hacia donde (0,5 + px / 48; px > 0 = hacia quien tira).
			var px: float = (float(ev.get("peso", 0.5)) - 0.5) * 2.0 * _pantalla.DESPLAZA_CORTA
			var hacia: Vector2 = (pies_de(a) - pies_de(v)).normalized() if a != null and a != v and cuerpo_de(a) != null \
				else Vector2.RIGHT
			var p0: Vector2 = pies_de(v)
			PasivaAire.arrastre(arena, p0, p0 + hacia * px, radio_pisa(v) * 2.0, semilla, ritmo)
			_temblar_presa(v, PasivaAire.T_ARRASTRE)
			if _pantalla._fx != null:
				_pantalla._fx.texto_sobre(ev["bv"], "RETRASADO", AVISO_RETRASO_C, 13)
			# Y su ficha en la barra: estaba donde esta ahora mas lo que ha perdido.
			if _pantalla._timeline != null and _pantalla._timeline.has_method("retrasar"):
				var perdida: float = _pantalla.DESPLAZA_ATB_MAX * clampf(absf(px) / _pantalla.DESPLAZA_CORTA, 0.0, 1.0)
				_pantalla._timeline.retrasar(v, _pantalla.ratio_de(v) + perdida)
		CombatFX.Estilo.AVISO_INMUNE:
			if _pantalla._fx != null:
				_pantalla._fx.texto_sobre(ev["bv"], _texto_aviso_inmune(ev), AVISO_INMUNE_C, 14)
		CombatFX.Estilo.AVISO_REACCION:
			_dibujo_reaccion(ev, arena, a, v, caja_a, semilla, vuelo, ritmo)


# POSADA, ES PIEDRA (la gargola, 30/09): esta posada si no se ha movido desde que empezo su ultimo turno (antes del
# primero, lo esta: empieza la pelea encaramada). Moverse, el Picado o que la muevan la bajan hasta su turno siguiente.
const POSADA_HOLGURA := 4.0
var _inicio_turno: Dictionary = {}   # Combatant -> sus pies al empezar su ultimo turno

func marcar_inicio_turno(c: Combatant) -> void:
	if cuerpo_de(c) != null:
		_inicio_turno[c] = pies_de(c)


# (03/12) PLANTADO: ¿sigue donde empezo su turno? (con la holgura de la gargola) o, con UN PASO DE MARGEN en su Presteza, dentro del
# circulo pequeño. En el espejo el margen llega con la peticion (su maniqui no lleva los nodos).
var _margen_red: float = -1.0

func margen_de(c: Combatant) -> float:
	if _pantalla._espejo:
		return maxf(0.0, _margen_red)
	return float(c.nido("nido_margen")) if c != null else 0.0


func quieto(c: Combatant) -> bool:
	if not _inicio_turno.has(c):
		return true
	return pies_de(c).distance_to(_inicio_turno[c]) <= maxf(POSADA_HOLGURA, margen_de(c))


func _tick_posadas() -> void:
	var dt: float = delta_posadas()
	_t_posadas = Time.get_ticks_msec()
	for e in _pantalla._enemies:
		if e.posada_mult == 1.0 or cuerpo_de(e) == null:
			continue
		if not _inicio_turno.has(e):
			_inicio_turno[e] = pies_de(e)
		e.posada = pies_de(e).distance_to(_inicio_turno[e]) <= POSADA_HOLGURA
		_tick_estatua(e, dt)


# LAS RUNAS DEL COLOSO (01/10, paso 2): al hacerse la Muralla (Fortaleza) se le encienden las runas con su pulso y
# brotan los sillares (ConstructoAire.MURALLA), y mientras le dure le brillan (shader tinte_constructo 'runas'). Mira
# el estado, que viaja al espejo: lo ven igual todas las pantallas. El estallido sale RUNAS_ESPERA despues de ponerse el
# estado, que es cuando acaba de plantarse en su animacion.
const RUNAS_ESPERA := 0.3
var _runas: Dictionary = {}   # Combatant -> true si ya brillaba

func _tick_runas() -> void:
	var arena: ArenaCombate = _arena()
	for e in _pantalla._enemies:
		if not e.imparable:
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var ahora: bool = e.is_alive() and e.has_status(StatusEffects.Id.FORTALEZA)
		var antes: bool = bool(_runas.get(e, false))
		if ahora and not antes and arena != null:
			ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.MURALLA, Vector2.ZERO, bulto_de(e), pies_de(e),
				e.color_visual, _cod(e) + randi() % 97, RUNAS_ESPERA, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
		_runas[e] = ahora
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _TINTE_CONSTRUCTO:
			if not ahora:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _TINTE_CONSTRUCTO
			(spr as CanvasItem).material = mat
		mat.set_shader_parameter("fuerza", 1.0 if ahora else 0.0)
		mat.set_shader_parameter("tinte", Vector3.ONE)
		mat.set_shader_parameter("humedo", 0.0)
		mat.set_shader_parameter("piedra", 0.0)
		mat.set_shader_parameter("runas", 1.0 if ahora else 0.0)


# EL MINOTAURO (02/10, paso 2; MinotauroAire). Se mira cada fotograma lo que ya viaja al espejo (la carga y la vida), asi
# que lo ven igual todas las pantallas sin mandar nada:
#  - ESCARBA mientras carga la Cornada (agazapado): terrones hacia atras, polvo y vaho; al soltarla se seca.
#  - LA RABIA (por debajo de su umbral, Combatant.en_rabia): al cruzarlo, una vez, el cuerno sale volando, el fogonazo
#    rojizo y el vaho (MinotauroAire.RABIA), y su sprite pasa a la variante del cuerno partido (SpritesEnemigo
#    .frames_roto_de); mientras le dure, vaho de vez en cuando (RABIOSO) y los ojos rojos y el rojizo (shader
#    rabia_minotauro).
const _RABIA_MINO := preload("res://shaders/rabia_minotauro.gdshader")
const _CARGA_ESCARBA := &"mino_agacharse>mino_agazapado"
var _escarbas: Dictionary = {}   # Combatant -> MinotauroAire (ESCARBA)
var _rabias: Dictionary = {}     # Combatant -> MinotauroAire (RABIOSO) o null; esta = ya entro en rabia

# Hacia donde mira su cuerpo en el mapa: su _facing si lo tiene; si no (el espejo), el sufijo de su animacion.
func _mira_de(cu: Node2D) -> Vector2:
	var f = cu.get("_facing")
	if f is Vector2 and (f as Vector2).length_squared() > 0.0001:
		return (f as Vector2).normalized()
	var spr = cu.get("_sprite")
	if spr is AnimatedSprite2D:
		var partes: PackedStringArray = String((spr as AnimatedSprite2D).animation).rsplit("_", true, 1)
		if partes.size() == 2 and partes[1].is_valid_int():
			var ang: float = PI * 0.5 - float(int(partes[1])) * PI * 0.25
			return Vector2(cos(ang), sin(ang))
	return Vector2.DOWN


func _tick_minotauro() -> void:
	var arena: ArenaCombate = _arena()
	for e in _pantalla._enemies:
		var cu: Node2D = cuerpo_de(e)
		if cu == null or arena == null:
			continue
		# ESCARBA (cargando la Cornada).
		var ab: AbilityData = e.charging if e.is_alive() else null
		var escarba: bool = ab != null and ab.fx_anim_carga == _CARGA_ESCARBA
		var n_e = _escarbas.get(e)
		if escarba:
			if n_e == null or not is_instance_valid(n_e):
				n_e = MinotauroAire.sobre_el(arena, MinotauroAire.Modo.ESCARBA, bulto_de(e), pies_de(e), _mira_de(cu),
					_cod(e) + randi() % 97)
				_escarbas[e] = n_e
			(n_e as MinotauroAire).seguir(bulto_de(e), pies_de(e), _mira_de(cu))
		elif n_e != null:
			if is_instance_valid(n_e):
				(n_e as MinotauroAire).secar()
			_escarbas.erase(e)
		# LA RABIA.
		if e.rabia_umbral <= 0.0:
			continue
		var rabia: bool = e.en_rabia()
		if rabia and not _rabias.has(e):
			MinotauroAire.sobre_el(arena, MinotauroAire.Modo.RABIA, bulto_de(e), pies_de(e), _mira_de(cu), _cod(e) + 31)
			_rabias[e] = MinotauroAire.sobre_el(arena, MinotauroAire.Modo.RABIOSO, bulto_de(e), pies_de(e), _mira_de(cu),
				_cod(e) + 37)
			_sprite_roto(cu)
		elif not rabia and _rabias.has(e):
			var n_r = _rabias[e]
			if n_r != null and is_instance_valid(n_r):
				(n_r as MinotauroAire).secar()
			_rabias.erase(e)
		var n_r2 = _rabias.get(e)
		if n_r2 != null and is_instance_valid(n_r2):
			(n_r2 as MinotauroAire).seguir(bulto_de(e), pies_de(e), _mira_de(cu))
		# Los ojos y el rojizo.
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _RABIA_MINO:
			if not rabia:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _RABIA_MINO
			(spr as CanvasItem).material = mat
		mat.set_shader_parameter("encendido", 1.0 if rabia else 0.0)


# EL CUERNO PARTIDO: su sprite pasa a la variante rota, en la misma animacion y fotograma.
func _sprite_roto(cu: Node2D) -> void:
	var ed = cu.get("data")
	if not (ed is EnemyData):
		return
	var t_v = cu.get("current_t")
	_poner_frames(cu, SpritesEnemigo.frames_roto_de(ed, float(t_v) if t_v != null else 0.5))


# Le cambia los fotogramas a su sprite SIN cortarle lo que estaba haciendo (misma animacion, fotograma y avance). Lo usan
# el cuerno partido del Minotauro y las variantes del jabali (colmillos rotos, musgo quemado).
func _poner_frames(cu: Node2D, roto: SpriteFrames) -> void:
	var spr = cu.get("_sprite")
	if not (spr is AnimatedSprite2D):
		return
	var sp: AnimatedSprite2D = spr
	if roto == null or sp.sprite_frames == roto:
		return
	var anim: StringName = sp.animation
	var fr: int = sp.frame
	var prog: float = sp.frame_progress
	var sonando: bool = sp.is_playing()
	sp.sprite_frames = roto
	if roto.has_animation(anim):
		sp.animation = anim
		if sonando:
			sp.play(anim)
		sp.set_frame_and_progress(fr, prog)


# LOS MUTANTES DEL JABALI EN EL MAPA (31/10, jabali-mutante). Salen de sus ESTADOS, que viajan a todos los espejos, asi
# que cada pantalla lo pinta por su cuenta sin mandar nada:
#  - COLMILLOS ROTOS: al acabar la Cornada (su gesto), el ESTALLIDO de cristal (JabaliAire) y su sprite pasa a la
#    variante rota; al acabarse el estado, vuelve el entero.
#  - MUSGO QUEMADO (el ancestral): su animacion 'quemandose' con las LLAMAS por el lomo (JabaliAire.QUEMA) y, al acabar,
#    la variante pelada (y pelada y rota si lo esta).
var _jabali_var: Dictionary = {}     # cuerpo -> la variante que lleva puesta ("", "rotos", "pelado", "pelado_rotos")
var _jabali_quema: Dictionary = {}   # cuerpo -> msec en que acaba de quemarse (hasta entonces, su animacion)

func _tick_jabali() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		var cu: Node2D = cuerpo_de(e)
		if cu == null or not e.is_alive() or not e.mutante:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData) or (ed as EnemyData).sprite_gen != &"jabali":
			continue
		var rotos: bool = e.has_status(StatusEffects.Id.COLMILLOS_ROTOS)
		var pelado: bool = e.has_status(StatusEffects.Id.MUSGO_QUEMADO)
		var antes: String = String(_jabali_var.get(cu, ""))
		var spr = cu.get("_sprite")
		var en_cornada: bool = spr is AnimatedSprite2D and String((spr as AnimatedSprite2D).animation).begins_with("cornada") \
			and (spr as AnimatedSprite2D).is_playing()
		var caja: Rect2 = bulto_de(e)
		var mira: Vector2 = _mira_de(cu)
		var sem: int = _cod(e) + randi() % 97
		# LE ARDE EL MUSGO: su animacion y las llamas; la variante pelada, al acabar.
		if pelado and not antes.begins_with("pelado") and not _jabali_quema.has(cu):
			var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
			_jabali_quema[cu] = Time.get_ticks_msec() + int(JabaliAire.T_LLAMARADA / ritmo * 1000.0)
			gesto_bicho_en_mapa(e, &"quemandose", JabaliAire.T_LLAMARADA)
			JabaliAire.quema(arena, caja.get_center(), mira, sem)
			continue
		if _jabali_quema.has(cu):
			if Time.get_ticks_msec() < int(_jabali_quema[cu]):
				continue
			_jabali_quema.erase(cu)
		# LOS COLMILLOS: se parten al ACABAR la Cornada (no a mitad de la cornada).
		if rotos and not antes.ends_with("rotos") and en_cornada:
			continue
		var quiere: String = ("pelado" if pelado else "")
		if rotos:
			quiere = "pelado_rotos" if pelado else "rotos"
		if quiere == antes:
			continue
		if rotos and not antes.ends_with("rotos"):
			JabaliAire.estallido(arena, caja.get_center() + Vector2(mira.x * caja.size.x * 0.45, mira.y * caja.size.y * 0.3),
				mira, caja.end.y, sem)
		_jabali_var[cu] = quiere
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = SpritesEnemigo.frames_variante(ed, e.mutacion, StringName(quiere)) if quiere != "" \
			else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion)
		_poner_frames(cu, sf)


# LA COSTRA DE AMBAR SE VE (02/11, el Tocon ambarino): mientras la tiene rota, su hoja SIN ambar (grumos vacios, el domo
# roto: Trent3DSprites, variante 'sin_costra'); al volver a brotar, la de siempre. Mira solo los numeros de la costra, que
# en el espejo llegan en la instantanea (campo 12): se ve igual en todas las maquinas.
var _costra_var: Dictionary = {}   # cuerpo -> true si lleva puesta la hoja sin costra
var _costra_desde: Dictionary = {}  # cuerpo -> cuando se vio que le ha salido la de sangre (espera a que se cuaje)
const ESPERA_CUAJA_MS := 400

func _tick_costra() -> void:
	_pantalla.efectos.tick_capas()
	for e in _pantalla._enemies:
		if e.costra_max <= 0.0 or not e.is_alive():
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData):
			continue
		var rota: bool = e.costra_vista() <= 0.0   # cuando toca el golpe, no al pulsar
		if rota == bool(_costra_var.get(cu, false)):
			_costra_var[cu] = rota
			_costra_desde.erase(cu)
			continue
		# LOS DOS SENTIDOS (18/11, el Coagulo y la Madre de las simas): el Tocon NACE con costra y su hoja de siempre la
		# lleva (la variante es 'sin_costra'); la chupasimas nace SIN ella, la forma bebiendo, y la variante es 'costra'.
		var nace_sin: bool = SpritesEnemigo.frames_variante(ed, e.mutacion, &"costra") != null
		# (18/11) LA DE SANGRE SE PONE CUANDO YA SE HA CUAJADO: la chupada lanza el cuajarse y apunta cuando acaba
		# ('cuaja_hasta', _chupasimas_pixel); hasta entonces sigue con la hoja sin costra. Si la chupada aun no ha llegado a
		# dibujarse (en el espejo la instantanea puede ir delante), se espera un poco a que la apunte.
		if nace_sin and not rota and _costra_var.has(cu):
			var ahora: int = Time.get_ticks_msec()
			if not _costra_desde.has(cu):
				_costra_desde[cu] = ahora
			if ahora < maxi(int(_costra_desde[cu]) + ESPERA_CUAJA_MS, int(cu.get_meta(&"cuaja_hasta", 0))):
				continue
		_costra_desde.erase(cu)
		# AL ROMPERSE (no al llegar a una pelea con la costra ya rota): el ESTALLIDO de los grumos (TrentAire, el del ambar);
		# la de sangre suelta sus POSTILLAS (18/11).
		if rota and _costra_var.has(cu) and _arena() != null:
			if nace_sin:
				EfectoPixel.lanzar(_arena(), "chupasimas", "postillas_" + _costra_de(e), EfectoPixel.centro_sprite(cu, pies_de(e)),
					SpriteLienzo.dir8(_mirada_de(cu)), cu, 0.0, -1.0,
					_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
			else:
				TrentAire.estallido(_arena(), bulto_visual(e), _cod(e) + randi() % 97)
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = null
		if nace_sin:
			sf = SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion) if rota \
				else SpritesEnemigo.frames_variante(ed, e.mutacion, &"costra")
		else:
			sf = SpritesEnemigo.frames_variante(ed, e.mutacion, &"sin_costra") if rota \
				else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5, true, e.mutacion)
		if sf == null:
			continue
		_costra_var[cu] = rota
		_poner_frames(cu, sf)


# LA GARRAPATA SE VE HINCHADA (02/11): su hoja de cada hinchazon (Garrapata3DSprites, variantes h1..h3). Mira solo el
# numero, que en el espejo llega en la instantanea (campo 12).
var _hincha_var: Dictionary = {}   # cuerpo -> la hinchazon que lleva puesta

func _tick_hinchazon() -> void:
	for e in _pantalla._enemies:
		if e.hincha_tope <= 0 or not e.is_alive():
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var ed = cu.get("data")
		if not (ed is EnemyData) or int(_hincha_var.get(cu, 0)) == e.hinchazon:
			continue
		var t_v = cu.get("current_t")
		var sf: SpriteFrames = SpritesEnemigo.frames_variante(ed, &"", StringName("h%d" % e.hinchazon)) \
			if e.hinchazon > 0 else SpritesEnemigo.frames_de(ed, float(t_v) if t_v != null else 0.5)
		if sf == null:
			continue
		_hincha_var[cu] = e.hinchazon
		_poner_frames(cu, sf)


# LA ESTATUA SE VE (30/09, paso 2): posada (y no en el aire) su sprite se va a gris piedra sin brillo (el shader
# tinte_constructo, no el modulate); al dejar de estarlo recupera el color y le caen trocitos (ConstructoAire.DESPEREZA).
const T_A_PIEDRA := 0.35
var _estatuas: Dictionary = {}   # Combatant -> {piedra: bool, f: lo gris que esta ahora (0..1)}
var _t_posadas: int = 0

func delta_posadas() -> float:
	var ahora: int = Time.get_ticks_msec()
	var d: float = clampf(float(ahora - _t_posadas) / 1000.0, 0.0, 0.1) if _t_posadas > 0 else 0.0
	return d


func _tick_estatua(e: Combatant, delta: float) -> void:
	var cu: Node2D = cuerpo_de(e)
	var spr = cu.get("_sprite") if cu != null else null
	if not (spr is CanvasItem):
		return
	var piedra: bool = e.is_alive() and e.posada and not e.volando()
	var d: Dictionary = _estatuas.get(e, {"piedra": piedra, "f": 1.0 if piedra else 0.0})
	if bool(d["piedra"]) and not piedra and e.is_alive():
		var arena: ArenaCombate = _arena()
		if arena != null:
			ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.DESPEREZA, Vector2.ZERO, bulto_de(e), pies_de(e),
				e.color_visual, _cod(e) + randi() % 97, 0.0, 1.0)
	d["piedra"] = piedra
	d["f"] = move_toward(float(d["f"]), 1.0 if piedra else 0.0, delta / T_A_PIEDRA)
	_estatuas[e] = d
	var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
	if mat == null or mat.shader != _TINTE_CONSTRUCTO:
		if float(d["f"]) <= 0.0:
			return
		mat = ShaderMaterial.new()
		mat.shader = _TINTE_CONSTRUCTO
		(spr as CanvasItem).material = mat
	mat.set_shader_parameter("fuerza", float(d["f"]))
	mat.set_shader_parameter("tinte", Vector3.ONE)
	mat.set_shader_parameter("humedo", 0.0)
	mat.set_shader_parameter("piedra", 1.0)


# EL BARRO COCIDO SE VE (el golem, 30/09): terracota mientras esta cocido o endurecido (Fortaleza), barro mojado
# mientras esta blando; con su vaho o sus gotas (ConstructoAire DURO/BLANDO) y, al cambiar, el resplandor de cocerse o
# la nube de vapor. En todas las maquinas: el estado viaja (ablandado/cocido en la instantanea, la Fortaleza con los
# estados).
const _TINTE_CONSTRUCTO := preload("res://shaders/tinte_constructo.gdshader")
const TERRACOTA := Vector3(1.18, 0.78, 0.6)
const BARRO_MOJADO := Vector3(0.62, 0.56, 0.54)
var _barro: Dictionary = {}   # Combatant -> {estado: "", "duro", "blando"; nodo: ConstructoAire}

func _estado_barro(e: Combatant) -> String:
	if not e.is_alive():
		return ""
	if e.ablandado > 0:
		return "blando"
	if e.cocido > 0 or e.has_status(StatusEffects.Id.FORTALEZA):
		return "duro"
	return ""


func _tick_barro() -> void:
	var arena: ArenaCombate = _arena()
	if arena == null:
		return
	for e in _pantalla._enemies:
		if e.ablanda_elem == 0 and e.cuece_elem == 0:
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var d: Dictionary = _barro.get(e, {"estado": "", "nodo": null})
		var ahora: String = _estado_barro(e)
		if ahora != String(d["estado"]):
			var viejo = d["nodo"]
			if viejo != null and is_instance_valid(viejo):
				(viejo as ConstructoAire).secar()
			d["nodo"] = null
			# El cambio se ve: cocerse (a duro) o el vapor (de duro a blando).
			if ahora == "duro":
				ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.COCERSE, Vector2.ZERO, bulto_de(e), pies_de(e),
					e.color_visual, _cod(e) + randi() % 97, 0.0, 1.0)
			elif ahora == "blando" and String(d["estado"]) == "duro":
				ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.VAPOR, Vector2.ZERO, bulto_de(e), pies_de(e),
					e.color_visual, _cod(e) + randi() % 97, 0.0, 1.0)
			if ahora != "":
				d["nodo"] = ConstructoAire.estado(arena, ConstructoAire.Modo.DURO if ahora == "duro" else ConstructoAire.Modo.BLANDO,
					bulto_de(e), pies_de(e), e.color_visual, _cod(e))
			d["estado"] = ahora
			_barro[e] = d
		var n = d["nodo"]
		if n != null and is_instance_valid(n):
			(n as ConstructoAire).seguir(bulto_de(e), pies_de(e))
		# El tono sobre su sprite.
		var spr = cu.get("_sprite")
		if spr is CanvasItem:
			var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
			if mat == null or mat.shader != _TINTE_CONSTRUCTO:
				if ahora == "":
					continue
				mat = ShaderMaterial.new()
				mat.shader = _TINTE_CONSTRUCTO
				(spr as CanvasItem).material = mat
			mat.set_shader_parameter("fuerza", 0.0 if ahora == "" else 1.0)
			mat.set_shader_parameter("tinte", TERRACOTA if ahora == "duro" else BARRO_MOJADO)
			mat.set_shader_parameter("humedo", 1.0 if ahora == "blando" else 0.0)


# LOS OJOS DE LA CAMADA (el Rey de la camada, 30/09): mientras vive el rey, a las de su familia les brillan los ojos
# (shaders/ojos_camada sobre su sprite). Se apagan todas a la vez al caer el. En todas las maquinas (mira quien vive).
const _OJOS_CAMADA := preload("res://shaders/ojos_camada.gdshader")

func _tick_ojos_camada() -> void:
	var reyes: Array = []
	for e in _pantalla._enemies:
		if e.camada_mult != 1.0 and not (e.familia in reyes):
			reyes.append(e.familia)
	if reyes.is_empty():
		return
	for e in _pantalla._enemies:
		if e.camada_mult != 1.0 or not (e.familia in reyes):
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var spr = cu.get("_sprite")
		if not (spr is CanvasItem):
			continue
		var enc: float = 1.0 if e.is_alive() and _pantalla._mult_camada(e) != 1.0 else 0.0
		var mat: ShaderMaterial = (spr as CanvasItem).material as ShaderMaterial
		if mat == null or mat.shader != _OJOS_CAMADA:
			if enc <= 0.0:
				continue
			mat = ShaderMaterial.new()
			mat.shader = _OJOS_CAMADA
			(spr as CanvasItem).material = mat
		# (Sin fijar, el parametro llega null: el valor por defecto del shader no se lee desde aqui.)
		var ahora = mat.get_shader_parameter("encendido")
		if ahora == null or not is_equal_approx(float(ahora), enc):
			mat.set_shader_parameter("encendido", enc)


# LE PEGAN A LA GARGOLA POSADA (30/09): es piedra y recibe la mitad (Combatant.mult_pasiva_recibido): destello seco,
# chispas y lascas. Golpes y hechizos, que a los dos les quita la mitad. En todas las maquinas con la misma regla.
func _estatua_si_posada(ev: Dictionary) -> void:
	var vc: Combatant = _de_bloque(ev["bv"])
	if vc == null or vc.posada_mult == 1.0 or not vc.posada or vc.volando() or bool(ev.get("solo_dibujo", false)) \
			or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc):
		return
	var ac: Combatant = _de_bloque(ev["ba"])
	var arena: ArenaCombate = _arena()
	if arena == null or cuerpo_de(vc) == null:
		return
	var desde: Vector2 = bulto_de(ac).get_center() if ac != null and cuerpo_de(ac) != null \
		else bulto_de(vc).get_center() - Vector2(30.0, 0.0)
	ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.ESTATUA, desde, bulto_de(vc), pies_de(vc), vc.color_visual,
		(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)


# LAS CHISPAS DEL FRENTE BLINDADO (31/10, el Rey del desguace): el golpe de ARMA de los tuyos que le entra por delante
# (Pantalla._mult_pasivas le quita su parte): chispas de la tapa hacia quien pega. La misma regla que la placa.
func _chispas_si_para(ev: Dictionary) -> void:
	var arena: ArenaCombate = _arena()
	if arena == null or not _frente_para(ev):
		return
	var vc: Combatant = _de_bloque(ev["bv"])
	var ac: Combatant = _de_bloque(ev["ba"])
	var caja: Rect2 = bulto_de(vc)
	ReyRataAire.golpe(arena, ReyRataAire.Modo.CHISPAS, caja.get_center(), pies_de(ac) - pies_de(vc),
		maxf(caja.size.x, caja.size.y) * 0.45, (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1)


# ¿Este golpe se lo ha comido el frente blindado? (golpe de ARMA de los tuyos, con daño, al rey por delante.)
func _frente_para(ev: Dictionary) -> bool:
	var vc: Combatant = _de_bloque(ev["bv"])
	var ac: Combatant = _de_bloque(ev["ba"])
	if vc == null or ac == null or vc.frente_blindado <= 0.0 or bool(ev.get("solo_dibujo", false)) \
			or bool(ev.get("evadido", false)) or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc) \
			or _pantalla._enemies.has(ac):
		return false
	var elem: int = int(ev.get("elem", Elementos.Elemento.NINGUNO))
	if elem != Elementos.Elemento.NINGUNO and elem != ac.imbue_elemento:
		return false
	return de_frente(vc, ac, vc.frente_angulo)


# El color del numero (CombatFX.color_numero): GRIS el que se come la chatarra del frente blindado (lo eligio el jefe con
# las chispas); transparente = el de siempre.
const GRIS_BLINDADO := Color(0.62, 0.64, 0.68)

func color_numero(ev: Dictionary) -> Color:
	if _pantalla.tactico and _frente_para(ev):
		return GRIS_BLINDADO
	return Color(0, 0, 0, 0)


func _placa_si_para(ev: Dictionary) -> void:
	var vc: Combatant = _de_bloque(ev["bv"])
	var ac: Combatant = _de_bloque(ev["ba"])
	if vc == null or ac == null or vc.caparazon_frente >= 1.0 or vc.aturdido() or bool(ev.get("solo_dibujo", false)) 			or float(ev.get("dmg", 0.0)) <= 0.0 or not _pantalla._enemies.has(vc) or _pantalla._enemies.has(ac):
		return
	var elem: int = int(ev.get("elem", Elementos.Elemento.NINGUNO))
	if elem != Elementos.Elemento.NINGUNO and elem != ac.imbue_elemento:
		return
	var arena: ArenaCombate = _arena()
	if arena == null or cuerpo_de(vc) == null or cuerpo_de(ac) == null or not cubre_de_frente(vc, ac):
		return
	FieraAire.sobre_cuerpo(arena, FieraAire.Modo.PLACA, bulto_de(ac).get_center(), bulto_de(vc),
		(int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1, 0.0,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0, -1.0, vc.color_visual)


const _MODO_GARGOLA := {CombatFX.Estilo.GARGOLA_ZARPA: ConstructoAire.Modo.SURCOS,
	CombatFX.Estilo.GARGOLA_PICADO: ConstructoAire.Modo.PICADO, CombatFX.Estilo.GARGOLA_PETREA: ConstructoAire.Modo.PETREA,
	CombatFX.Estilo.COLOSO_MAZO: ConstructoAire.Modo.MAZO, CombatFX.Estilo.COLOSO_SISMO: ConstructoAire.Modo.SISMO}

const _MODO_FIERA := {CombatFX.Estilo.FIERA_TESTARAZO: FieraAire.Modo.TESTARAZO,
	CombatFX.Estilo.FIERA_ZARPA: FieraAire.Modo.ZARPA, CombatFX.Estilo.FIERA_PLACA: FieraAire.Modo.PLACA,
	CombatFX.Estilo.FIERA_FAUCES: FieraAire.Modo.FAUCES, CombatFX.Estilo.FIERA_YUGULAR: FieraAire.Modo.YUGULAR,
	CombatFX.Estilo.FIERA_DENTELLADA: FieraAire.Modo.DENTELLADA,
	CombatFX.Estilo.FIERA_TENTACULO: FieraAire.Modo.TENTACULO, CombatFX.Estilo.FIERA_MIRADA: FieraAire.Modo.MIRADA}

# EL FILO DE AIRE (05/11): un golpe de VIENTO de los tuyos con el estilo de su arma es el corte del set; se pinta el mismo
# golpe del arma, tenido de viento (CapaPixel.tinte). Llega igual al espejo: el elemento viaja con el golpe.
func _on_dibujo_mapa(ev: Dictionary, vuelo: float) -> void:
	var a_t: Combatant = _de_bloque(ev["ba"]) if ev.has("ba") else null
	var de_viento: bool = int(ev.get("elem", -1)) == Elementos.Elemento.VIENTO and a_t != null 		and _pantalla._aliados.has(a_t) and int(ev.get("estilo", 0)) != CombatFX.Estilo.INSECTO_VIENTO
	if de_viento:
		CapaPixel.tinte = CapaPixel.TINTE_VIENTO
	_dibujo_mapa(ev, vuelo)
	CapaPixel.tinte = Color.WHITE


func _dibujo_mapa(ev: Dictionary, vuelo: float) -> void:
	if int(ev.get("estilo", 0)) >= CombatFX.Estilo.PASIVA_LLAMADA and int(ev.get("estilo", 0)) <= CombatFX.Estilo.AVISO_INMUNE 			or int(ev.get("estilo", 0)) == CombatFX.Estilo.AVISO_REACCION:
		_dibujo_pasiva(ev, vuelo)
		return
	var arena: ArenaCombate = _arena()
	if arena == null or not _pantalla.tactico:
		return
	var v: Combatant = _de_bloque(ev["bv"])
	var a: Combatant = _de_bloque(ev["ba"])
	var estilo: int = int(ev.get("estilo", 0))
	# LA CRIA, AUNQUE AUN NO TENGA CUERPO (13/10, C3): en el espejo el escupitajo llega antes que su cuerpo (lo crea
	# el dueño del piso, otro proceso). Su vuelo ya esta apuntado y espera al cuerpo (_tick_deslices); si aqui se
	# exigia el cuerpo, el escupitajo se perdia y la cria se quedaba escondida esperandolo.
	# LA LLAMADA DEL REY RATA (31/10): la grieta se abre junto al rey (a) y la rata (v), que esperaba escondida en ella,
	# salta fuera al abrirse. Como la cria, aunque aun no tenga cuerpo.
	if v != null and estilo == CombatFX.Estilo.REY_LLAMADA:
		_salir_de_grieta(v, int(ev.get("semilla", 1)))
		return
	# LOS DEL JABALI (31/10): las ESPORAS del ancestral (en el, v) y el REFLEJO de sus drusas (de el, a, al lanzador, v).
	if v != null and estilo == CombatFX.Estilo.JABALI_ESPORAS and cuerpo_de(v) != null:
		JabaliAire.esporas(arena, pies_de(v), v.esporas_radio, (int(ev.get("semilla", 1)) | 1), vuelo)
		return
	# (12/11) LA MIRADA QUE DEVUELVE de la Polilla insomne: el destello en sus ojos y la bola roja que vuelve.
	if v != null and estilo == CombatFX.Estilo.JABALI_REFLEJO and cuerpo_de(v) != null and a != null \
			and _de_las_polillas(cuerpo_de(a)):
		var ritmo_m: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
		var ojos: Vector2 = EfectoPixel.centro_sprite(cuerpo_de(a), pies_de(a))
		var esp_m: float = maxf(vuelo - JabaliAire.T_DESTELLO - JabaliAire.T_VUELO, 0.0)
		EfectoPixel.lanzar(arena, "polilla", "mirada", ojos, 0, null, esp_m, -1.0, ritmo_m)
		var llega: EfectoPixel = EfectoPixel.lanzar(arena, "polilla", "mirada_llega", pies_de(v), 0, null,
			esp_m + JabaliAire.T_DESTELLO + JabaliAire.T_VUELO, -1.0, ritmo_m)
		if llega != null:
			llega.poner_vuelo("polilla", "mirada_bola", ojos, bulto_de(v).get_center(), JabaliAire.ALTO_BOLA, JabaliAire.T_VUELO)
		return
	if v != null and estilo == CombatFX.Estilo.JABALI_REFLEJO and cuerpo_de(v) != null and a != null and cuerpo_de(a) != null:
		var caja_j: Rect2 = bulto_de(a)
		var mira_j: Vector2 = _mira_de(cuerpo_de(a))
		JabaliAire.reflejo(arena, caja_j.get_center() + Vector2(mira_j.x * caja_j.size.x * 0.45, mira_j.y * caja_j.size.y * 0.3),
			bulto_de(v).get_center(), (int(ev.get("semilla", 1)) | 1), maxf(vuelo - JabaliAire.T_DESTELLO - JabaliAire.T_VUELO, 0.0))
		return
	# LOS DEL TRENT (03/11): el Espantajo (a) CHUPA a un enraizado (v): los hilos violeta de el hasta sus pies; y la
	# garrapata hinchada (v) REVIENTA al morir.
	if v != null and estilo == CombatFX.Estilo.TRENT_CHUPAR and cuerpo_de(v) != null and a != null and cuerpo_de(a) != null:
		TrentAire.chupar(arena, pies_de(v), pies_de(a), 0, (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1)
		return
	if v != null and estilo == CombatFX.Estilo.AMBAR_REVIENTA and cuerpo_de(v) != null:
		AmbarAire.revienta(arena, pies_de(v), v.revienta_radio, (int(ev.get("semilla", 1)) | 1), vuelo)
		return
	# EL TAPAZO (31/10): en quien lo recibe (v), el campanazo de la tapa y la chatarra que salta hacia donde le empuja.
	if v != null and estilo == CombatFX.Estilo.REY_CAMPANAZO and cuerpo_de(v) != null:
		var caja_t: Rect2 = bulto_de(v)
		var empuja: Vector2 = pies_de(v) - pies_de(a) if a != null and cuerpo_de(a) != null else Vector2.RIGHT
		var sem_t: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
		ReyRataAire.golpe(arena, ReyRataAire.Modo.CAMPANAZO, caja_t.get_center(), empuja,
			maxf(caja_t.size.x, caja_t.size.y) * 0.5, sem_t, vuelo)
		ReyRataAire.golpe(arena, ReyRataAire.Modo.CHATARRA, pies_de(v), empuja, 10.0, sem_t + 1, vuelo)
		return
	if v != null and estilo == CombatFX.Estilo.CRIA_LANZADA:
		# La cria sale AHORA, cuando la escupe: vuela una bola de baba del color del Rey, desde su cuerpo (lanzar_cria,
		# _tick_deslices). Aqui y en el espejo, que tambien recibe el escupitajo.
		if a != null and cuerpo_de(a) != null:
			_soltar_cria(v, vuelo, bulto_de(a).get_center(), a.color_visual)
		else:
			_soltar_cria(v, vuelo)
		return
	if v == null or cuerpo_de(v) == null:
		return
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	# (18/11) LA COSTRA DE SANGRE CHORREA con el agua (el Coagulo y la Madre de las simas), pegue quien pegue.
	_chupasimas_recibe(arena, ev, v, vuelo, ritmo)
	var semilla: int = (int(ev.get("semilla", 1)) ^ (int(ev.get("pos_tanda", 0)) * 7919)) | 1
	# LOS DEL SLIME PROFUNDO (07/10): el pinchazo de la anemona, del slime (a) a quien le pega (v); el destello helado,
	# en los pies de quien se queda congelado (v).
	if estilo == CombatFX.Estilo.PROFUNDO_ANEMONA or estilo == CombatFX.Estilo.PROFUNDO_HELADA:
		var caja_p: Rect2 = bulto_de(a) if a != null and cuerpo_de(a) != null else Rect2()
		ProfundoAire.sobre_cuerpo(arena, ProfundoAire.Modo.ANEMONA if estilo == CombatFX.Estilo.PROFUNDO_ANEMONA 			else ProfundoAire.Modo.HELADA, caja_p, bulto_de(v), pies_de(v), semilla, vuelo, ritmo)
		return
	# LOS DEL REY SLIME (07/10): la coronita del Decreto sobre el señalado (v); el Tributo, del subdito caido (a) al rey (v).
	if estilo == CombatFX.Estilo.REY_DECRETO or estilo == CombatFX.Estilo.REY_TRIBUTO:
		var caja_a: Rect2 = bulto_de(a) if a != null and cuerpo_de(a) != null else Rect2()
		ReyAire.sobre_cuerpo(arena, ReyAire.Modo.DECRETO if estilo == CombatFX.Estilo.REY_DECRETO else ReyAire.Modo.TRIBUTO,
			caja_a, bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL ARCO Y LA BALLESTA (DistanciaAire, 02/10): del pecho del que tira al cuerpo que recibe; se queda clavada.
	if estilo in _MODO_DISTANCIA:
		var desde_d: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null \
			else bulto_de(v).get_center() - Vector2(60.0, 0.0)
		DistanciaAire.disparo(arena, int(_MODO_DISTANCIA[estilo]), desde_d, bulto_de(v), cuerpo_de(v),
			bool(ev.get("evadido", false)), bool(ev.get("crit", false)), semilla, vuelo, ritmo,
			DistanciaAire.punta_de_semilla(int(ev.get("semilla", 0))))
		return
	if estilo == CombatFX.Estilo.IMBUIR_FILO:
		DagaAire.ponzona(arena, cuerpo_de(v).get("_muneco"), semilla, vuelo, ritmo)
		return
	# LOS SLIMES (SlimeAire, 28/09): del cuerpo del slime (un poco por encima de su centro: la boca) al que recibe.
	if estilo in _MODO_SLIME:
		var desde_s: Vector2 = bulto_de(a).get_center() - Vector2(0.0, bulto_de(a).size.y * 0.15) 			if a != null and cuerpo_de(a) != null else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# (al Rey destronado no le vuelve el trozo: se queda en el suelo, es su pedazo)
		SlimeAire.sobre_cuerpo(arena, int(_MODO_SLIME[estilo]), desde_s, bulto_de(v), ev.get("color", Color.WHITE),
			semilla, vuelo, ritmo, a == null or a.mutacion != &"destronado")
		return
	# LOS MUTANTES DE LA RATA (30/10): las mandibulas de la rata (BestiaAire) y, encima, lo suyo (RataAire): jirones de
	# sombra, esquirlas de cristal (ahumado si es la de cuarzo: lo dice su color), el corte de cristal y el velo.
	if estilo in _MODO_RATA:
		var desde_r: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var par: Array = _MODO_RATA[estilo]
		if int(par[0]) >= 0:
			BestiaAire.sobre_cuerpo(arena, int(par[0]), desde_r, bulto_de(v), semilla, vuelo, ritmo,
				bulto_de(a).size.x if a != null and cuerpo_de(a) != null else -1.0)
		RataAire.sobre_cuerpo(arena, int(par[1]), desde_r, bulto_de(v), a.color_visual if a != null else Color.WHITE,
			semilla + 1, vuelo, ritmo)
		return
	# LAS BESTIAS (BestiaAire, 28/09): las mandibulas de la rata, de quien muerde al que recibe.
	if estilo in _MODO_BESTIA:
		var desde_b: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# La Cornada levanta al que engancha: se le pasa su dibujo (el muñeco o el sprite, como la esquiva).
		var cu_b: Node2D = cuerpo_de(v)
		var dib_b = null
		if estilo == CombatFX.Estilo.BESTIA_CORNADA:
			dib_b = cu_b.get("_muneco") if cu_b.get("_muneco") is Node2D else cu_b.get("_sprite")
		BestiaAire.sobre_cuerpo(arena, int(_MODO_BESTIA[estilo]), desde_b, bulto_de(v), semilla, vuelo, ritmo,
			bulto_de(a).size.x if a != null and cuerpo_de(a) != null else -1.0, dib_b as CanvasItem)
		return
	# LOS INSECTOIDES (InsectoAire, 29/09): los colmillos de la araña, a SU escala, de quien muerde al que recibe.
	if estilo in _MODO_INSECTO:
		var desde_i: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null \
			else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		# LA EMBOSCADA (la araña, 30/09): al que esta en su tela, la tela late bajo el y el mordisco sale mas grande.
		var boca_i: float = bulto_de(a).size.x if a != null and cuerpo_de(a) != null else -1.0
		# EL CORTE DE VIENTO (05/11, Filo de aire y la Segadora): la media luna vuela hasta el y llega con su impacto.
		if estilo == CombatFX.Estilo.INSECTO_VIENTO:
			CorteVientoAire.lanzar(arena, desde_i, bulto_de(v), vuelo, ritmo)
		if estilo in [CombatFX.Estilo.INSECTO_QUELICEROS, CombatFX.Estilo.INSECTO_PONZONA] and emboscada(a, v):
			boca_i *= EMBOSCADA_BOCA
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.LATIDO, bulto_de(a), bulto_de(v), pies_de(v), semilla, vuelo, ritmo)
		# LA DOBLE GUADAÑA: cada golpe cae desde el lado de SU mitad (tanda 0 = la izquierda, 1 = la derecha; ver
		# mitades_que_toca). El tajo del basico, del brazo que acaba de desplegar su sprite (gesto_bicho_en_mapa).
		var lado_i: float = 1.0
		if estilo == CombatFX.Estilo.INSECTO_TAJO:
			lado_i = float(cuerpo_de(a).get_meta("lado_basico", -1.0)) if a != null and cuerpo_de(a) != null else -1.0
		elif estilo == CombatFX.Estilo.INSECTO_GUADANA:
			lado_i = -1.0 if int(ev.get("tanda", 0)) % 2 == 0 else 1.0
		if estilo == CombatFX.Estilo.INSECTO_CAPARAZON:
			for quien in [v, a]:
				if quien != null and cuerpo_de(quien) != null and cuerpo_de(quien).get("_sprite") is AnimatedSprite2D:
					GrietaPixel.reflejo(cuerpo_de(quien).get("_sprite"), vuelo, 0.4 / maxf(ritmo, 0.05))
					break
		# LA SEGADORA (05/11): ahi 'boca' dice si su hoja es de METAL (sus mutantes: los que tienen Siega).
		if estilo in [CombatFX.Estilo.INSECTO_TAJO, CombatFX.Estilo.INSECTO_GUADANA, CombatFX.Estilo.INSECTO_ESTOCADA]:
			boca_i = 1.0 if a != null and cuerpo_de(a) != null and _tiene_anim_bicho(cuerpo_de(a), "siega") else -1.0
		InsectoAire.sobre_cuerpo(arena, int(_MODO_INSECTO[estilo]), desde_i, bulto_de(v), semilla, vuelo, ritmo,
			boca_i, float(ev.get("peso", 1.0)), lado_i)
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS or estilo == CombatFX.Estilo.INSECTO_APRETON:
			lado_i = 0.0
		# EL COLOR DE CADA CABEZA (05/11): el basico en U y la Pinza, un golpe de cada una; la libre es la B.
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS and a != null and _tiene_anim_bicho(cuerpo_de(a), "libre_idle"):
			lado_i = 1.0 if _vis_enrosque.has(a) or int(ev.get("tanda", 0)) % 2 == 1 else -1.0
		elif estilo == CombatFX.Estilo.INSECTO_APRETON and a != null and _tiene_anim_bicho(cuerpo_de(a), "libre_idle"):
			lado_i = -1.0
			if _vis_enrosque.has(a):
				for p_e in _vis_enrosque[a]["piezas"]:
					if p_e["presa"] == v and String(p_e["suf"]) == "_b":
						lado_i = 1.0
		# LA CABEZA LIBRE (el Bicefalo): el que esta enroscado y muerde a otro, lo muerde con ella. Por aqui para que se vea
		# igual en todas las pantallas.
		if estilo == CombatFX.Estilo.INSECTO_FORCIPULAS and a != null and _vis_enrosque.has(a):
			morder_vis_libre(a, v)
		# EL APRETON del Enrosque: el sprite enroscado aprieta y la presa tiembla.
		if estilo == CombatFX.Estilo.INSECTO_APRETON:
			if a != null:
				_apretar_vis_enrosque(a)
			_temblar_presa(v, vuelo)
		return
	# LA CHUPASIMAS Y SUS MUTANTES EN PIXEL (18/11, tools/sprites_sdf/chupasimas_efectos_horno.py).
	if estilo in _ESTILOS_CHUPASIMAS and a != null and _de_las_chupasimas(cuerpo_de(a)):
		_chupasimas_pixel(arena, ev, estilo, a, v, vuelo, ritmo)
		return
	# LA ABERRACION Y SUS MUTANTES EN PIXEL (13/11, tools/sprites_sdf/aberracion_efectos_horno.py).
	if estilo in _ESTILOS_ABERRACION and a != null and _de_las_aberraciones(cuerpo_de(a)):
		_aberracion_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# LA POLILLA Y SUS MUTANTES EN PIXEL (12/11, tools/sprites_sdf/polilla_efectos_horno.py).
	if estilo in _ESTILOS_POLILLA and a != null and _de_las_polillas(cuerpo_de(a)):
		_polilla_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# EL ACECHADOR Y SUS MUTANTES EN PIXEL (20/11, tools/sprites_sdf/acechador_efectos_horno.py). Antes que FieraAire:
	# el Zarpazo lo comparte con la bestia acorazada, que sigue con lo suyo.
	if estilo in _ESTILOS_ACECHADOR and a != null and _de_los_acechadores(cuerpo_de(a)):
		_acechador_pixel(arena, ev, estilo, a, v, vuelo, ritmo)
		return
	# Y LAS DEL CAZADOR LUNAR por su gesto (llevan un estilo generico): la MEDIA LUNA, su hoja de luna una vez por accion;
	# la MARCA (la creciente la pone _tick_marcas mientras dure) y la CAIDA (la luna del cielo) no pintan nada sobre cada uno.
	# (20/11) por SU ESTILO (CombatFX.Estilo.LUNA_*): con el del chillido no llegaban nunca aqui.
	if estilo == CombatFX.Estilo.LUNA_MEDIA and a != null:
		_media_luna_pixel(arena, ev, a, v, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.LUNA_CAIDA and a != null:
		_caida_luna(ev, a, v, vuelo)
		return
	if estilo == CombatFX.Estilo.LUNA_MARCA:
		return
	# EL CHILLON Y SUS MUTANTES EN PIXEL (18/11, tools/sprites_sdf/chillon_efectos_horno.py).
	if estilo in _ESTILOS_CHILLON and a != null and _de_los_chillones(cuerpo_de(a)):
		_chillon_pixel(arena, ev, estilo, a, v, vuelo, ritmo, semilla)
		return
	# EL MICONIDO Y SUS MUTANTES EN PIXEL (10/11, tools/sprites_sdf/miconido_efectos_horno.py).
	if estilo in _ESTILOS_MICONIDO and a != null and _de_los_miconidos(cuerpo_de(a)):
		_miconido_pixel(arena, estilo, a, v, vuelo, ritmo)
		return
	# LAS SIMAS (SimaAire, 30/09): del cuerpo de quien lo lanza (su mano, su tamaño, sus colores) al que recibe.
	if estilo in _MODO_SIMA:
		var caja_a: Rect2 = bulto_de(a) if a != null and cuerpo_de(a) != null else Rect2()
		# LA ECOLOCALIZACION (el chillon, 30/09): al que va en sigilo le llega su eco y se le ve entero un momento.
		if estilo == CombatFX.Estilo.SIMA_PALETOS and a != null and a.ecolocaliza and v.en_sigilo():
			var eco: PasivaAire = PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ECO, caja_a, bulto_de(v), pies_de(v), semilla,
				vuelo, ritmo)
			if eco != null:
				cuerpo_de(v).set_meta(&"revelado_hasta", Time.get_ticks_msec()
					+ int((eco._viaje - vuelo + REVELADO_ECO) * 1000.0 / maxf(ritmo, 0.05)))
		var col_s: Color = a.color_visual if a != null else Color(0.52, 0.46, 0.3)
		SimaAire.sobre_cuerpo(arena, int(_MODO_SIMA[estilo]), caja_a, bulto_de(v), pies_de(v), col_s, semilla, vuelo, ritmo,
			pies_de(a) if a != null and cuerpo_de(a) != null else Vector2.INF)
		# LOS OIDOS EN BLANCO: la figura tiembla, como con el Chillido del rey rata.
		if estilo == CombatFX.Estilo.SIMA_OIDOS:
			_temblar_presa(v, vuelo)
		# EL LATIGO ATA CON SU CARNE: si le enraiza, el atado es el de cordones de micelio y no las raices del trent.
		if estilo == CombatFX.Estilo.SIMA_LATIGO:
			cuerpo_de(v).set_meta("atado_micelio", col_s)
			var viejo = _raices.get(v)
			if viejo is BestiaAire:
				_raices.erase(v)
				if is_instance_valid(viejo):
					(viejo as BestiaAire).secar()
		return
	# LA GARGOLA (ConstructoAire, 30/09): los surcos del zarpazo, la losa del Picado y la piedra de la Mirada, en su
	# basalto.
	# EL COLOSO NO SE MUEVE (Imparable, 01/10): se clava en el suelo y lo dice.
	if estilo == CombatFX.Estilo.COLOSO_CLAVADO:
		ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.CLAVADO, Vector2.ZERO, bulto_de(v), pies_de(v), v.color_visual,
			semilla, vuelo, ritmo)
		if _pantalla._fx != null:
			_pantalla._fx.texto_sobre(ev["bv"], _texto_aviso_inmune(ev), AVISO_INMUNE_C, 14)
		return
	# EL MINOTAURO (MinotauroAire, 02/10): el hachazo que cae (o se clava en el suelo si lo esquiva), el enganche de la
	# Cornada y el polvo del Pisoton; a los dos ultimos les tiembla la figura. Lo del Barrido va por el suelo (el filo) y la
	# sangre: aqui no pinta nada mas.
	if estilo in [CombatFX.Estilo.MINO_HACHAZO, CombatFX.Estilo.MINO_BARRIDO, CombatFX.Estilo.MINO_CORNADA,
			CombatFX.Estilo.MINO_SISMO]:
		if estilo == CombatFX.Estilo.MINO_BARRIDO:
			return
		var desde_m: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null 			else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var modo_m: int = {CombatFX.Estilo.MINO_HACHAZO: MinotauroAire.Modo.HACHAZO,
			CombatFX.Estilo.MINO_CORNADA: MinotauroAire.Modo.CORNADA, CombatFX.Estilo.MINO_SISMO: MinotauroAire.Modo.SISMO}[estilo]
		MinotauroAire.sobre_cuerpo(arena, modo_m, desde_m, bulto_de(v), pies_de(v), semilla, vuelo, ritmo,
			bool(ev.get("evadido", false)))
		if estilo != CombatFX.Estilo.MINO_HACHAZO and not bool(ev.get("evadido", false)):
			var cu_m: Node2D = cuerpo_de(v)
			var dib_m = cu_m.get("_muneco") if cu_m.get("_muneco") is Node2D else cu_m.get("_sprite")
			BestiaAire.temblor(arena, dib_m as CanvasItem, bulto_de(v), semilla, vuelo, ritmo)
		return
	# Al que le pilla el Pisoton le tiembla la figura (como el Chillido).
	if estilo == CombatFX.Estilo.COLOSO_SISMO:
		var cu_s: Node2D = cuerpo_de(v)
		var dib_s = cu_s.get("_muneco") if cu_s.get("_muneco") is Node2D else cu_s.get("_sprite")
		BestiaAire.temblor(arena, dib_s as CanvasItem, bulto_de(v), semilla, vuelo, ritmo)
	if estilo in _MODO_GARGOLA:
		var desde_g: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null \
			else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		ConstructoAire.sobre_cuerpo(arena, int(_MODO_GARGOLA[estilo]), desde_g, bulto_de(v), pies_de(v),
			a.color_visual if a != null else ConstructoAire.BASALTO, semilla, vuelo, ritmo,
			1.3 if estilo == CombatFX.Estilo.GARGOLA_PICADO else (1.5 if estilo == CombatFX.Estilo.COLOSO_MAZO else 1.0))
		return
	# LOS CONSTRUCTOS (ConstructoAire, 30/09): el aplaston de barro del golem sobre el que recibe, con su arcilla.
	if estilo in [CombatFX.Estilo.CONSTRUCTO_PUNO, CombatFX.Estilo.CONSTRUCTO_MACHACA]:
		var desde_c: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null \
			else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		ConstructoAire.sobre_cuerpo(arena, ConstructoAire.Modo.APLASTON, desde_c, bulto_de(v), pies_de(v),
			a.color_visual if a != null else ConstructoAire.ARCILLA, semilla, vuelo, ritmo,
			1.5 if estilo == CombatFX.Estilo.CONSTRUCTO_MACHACA else 1.0)
		return
	# LAS BESTIAS DE LAS SIMAS (FieraAire, 30/09): de quien pega al que recibe, a la escala de quien pega y con el color de
	# su ficha (las placas de la acorazada). El Zarpazo: el primer golpe por un lado y el segundo por el otro.
	if estilo in _MODO_FIERA:
		var desde_f: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null 			else bulto_de(v).get_center() - Vector2(30.0, 0.0)
		var lado_f: float = (-1.0 if int(ev.get("tanda", 0)) % 2 == 0 else 1.0) if estilo == CombatFX.Estilo.FIERA_ZARPA else 0.0
		# El tentaculo de la aberracion: cada golpe del Latigazo brota de un sitio de su masa.
		if estilo == CombatFX.Estilo.FIERA_TENTACULO:
			lado_f = [-1.0, 1.0, 0.01][int(ev.get("tanda", 0)) % 3]
		# La Dentellada arrastra a su victima (su dibujo, como la Cornada); la Yugular sale al despegar, y su estela
		# sigue el arco del salto (el de mover_enemigo).
		var dib_f = null
		if estilo in [CombatFX.Estilo.FIERA_DENTELLADA, CombatFX.Estilo.FIERA_MIRADA]:
			dib_f = cuerpo_de(v).get("_muneco") if cuerpo_de(v).get("_muneco") is Node2D else cuerpo_de(v).get("_sprite")
		var arco_f: float = ALTO_SALTO_BICHO * clampf(radio_pisa(a) / 10.0, 1.0, 2.5) \
			if estilo == CombatFX.Estilo.FIERA_YUGULAR and a != null and cuerpo_de(a) != null else 0.0
		FieraAire.sobre_cuerpo(arena, int(_MODO_FIERA[estilo]), desde_f, bulto_de(v), semilla, vuelo, ritmo,
			bulto_de(a).size.x if a != null and cuerpo_de(a) != null else -1.0,
			a.color_visual if a != null else FieraAire.PLACA_C, lado_f, dib_f, arco_f)
		return
	# EL CHILLIDO DEL REY RATA (29/09): al que le pasa la onda le tiembla el dibujo (el muñeco o el sprite, como la
	# esquiva) y le vibra el sonido junto a la cabeza.
	if estilo == CombatFX.Estilo.BESTIA_TEMBLOR:
		var cu_t: Node2D = cuerpo_de(v)
		var dib_t = cu_t.get("_muneco") if cu_t.get("_muneco") is Node2D else cu_t.get("_sprite")
		BestiaAire.temblor(arena, dib_t as CanvasItem, bulto_de(v), semilla, vuelo, ritmo)
		return
	# LO DE LAS ARAÑAS MUTANTES (AranaAire): el rebote con el arco de siempre, en SU azul; y lo que sueltan al llenarse.
	if estilo == CombatFX.Estilo.ARANA_ARCO:
		var caja_ar: Rect2 = bulto_de(v)
		var desde_ar: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else caja_ar.get_center()
		AranaAire.arco(arena, desde_ar, caja_ar.get_center(), false, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.ARANA_HILO:
		var caja_hi: Rect2 = bulto_de(v)
		var desde_hi: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else caja_hi.get_center()
		AranaAire.arco(arena, desde_hi, caja_hi.get_center(), true, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.ARANA_DESCARGA:
		AranaAire.rayos(arena, pies_de(v), 80.0, semilla)
		return
	if estilo == CombatFX.Estilo.ARANA_EXPLOSION:
		AranaAire.fogonazo(arena, pies_de(v), 60.0, semilla)
		return
	# EL ARCO de una cadena (MagiaAire): del pecho del ultimo tocado (o de quien lo lanza) al pecho de este.
	if estilo == CombatFX.Estilo.ARCO:
		var caja_v: Rect2 = bulto_de(v)
		var desde_a: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null 			else caja_v.get_center() - Vector2(30.0, 0.0)
		var elem_a: int = int(ev.get("elem", Elementos.Elemento.RAYO))
		var col_a: Color = Elementos.color(elem_a) if Elementos.tiene_color(elem_a) else MagiaAire.RAYO
		MagiaAire.arco(arena, desde_a, caja_v.get_center(), col_a, semilla, vuelo, ritmo)
		return
	# LAS MAGIAS SIN GOLPE (MagiaAire): la maldicion sobre el enemigo, la fortaleza sobre el tuyo y el filo que
	# viaja del pecho de quien lo lanza al de quien lo recibe (con el color de su elemento).
	if estilo == CombatFX.Estilo.MALDICION or estilo == CombatFX.Estilo.FORTALECER:
		MagiaAire.sobre_cuerpo(arena, MagiaAire.Modo.MALDICION if estilo == CombatFX.Estilo.MALDICION
			else MagiaAire.Modo.FORTALECER, bulto_de(v), Color.WHITE, semilla, vuelo, ritmo)
		return
	if estilo == CombatFX.Estilo.IMBUIR_ELEM or estilo == CombatFX.Estilo.IMBUIR_CUERPO:
		var el_i: int = int(ev.get("elem", 0))
		var col_i: Color = Elementos.color(el_i) if Elementos.tiene_color(el_i) else MagiaAire.ARCANO
		var desde_i: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else bulto_de(v).get_center()
		MagiaAire.filo(arena, desde_i, bulto_de(v), col_i, semilla, vuelo, ritmo, el_i,
			estilo == CombatFX.Estilo.IMBUIR_CUERPO)
		return
	# EL CHORRO DE PETALOS del Manto prismatico (MagiaMayor): del pecho de quien lo lanza al que lo recibe.
	if estilo == CombatFX.Estilo.IMBUIR_PRISMA:
		var desde_p: Vector2 = bulto_de(a).get_center() if a != null and cuerpo_de(a) != null else bulto_de(v).get_center()
		MagiaMayor.petalos_prisma(arena, desde_p, bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL RAYO DE LA TORMENTA (MagiaMayor): del borde del ojo a sus pies.
	if estilo == CombatFX.Estilo.TORMENTA_RAYO:
		MagiaMayor.rayo_tormenta(arena, bulto_de(v), semilla, vuelo, ritmo)
		return
	# LA COLUMNA DE LUZ de la cura de grupo (MagiaMayor) sobre cada uno de los tuyos.
	if estilo == CombatFX.Estilo.CURA_GRUPO:
		MagiaMayor.columna_luz(arena, bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL VENDAJE DE LUZ sobre el aliado (MagiaAire.cura).
	if estilo == CombatFX.Estilo.CURACION_LUZ:
		MagiaAire.cura(arena, bulto_de(v), semilla, vuelo, ritmo)
		return
	# EL DEFENDER no pinta nada: lo que se ve es su postura (el gesto, ver gesto_en_mapa).
	if estilo == CombatFX.Estilo.DEFENSA:
		return
	# EN GUARDIA (sobre ti): el destello por la hoja y la postura en el suelo, mirando al enemigo mas cercano.
	if estilo == CombatFX.Estilo.EN_GUARDIA:
		var mas_cerca: Combatant = null
		var d_min: float = INF
		for e in _pantalla._vivos():
			if e.no_elegible():
				continue
			var d_e: float = pies_de(e).distance_squared_to(pies_de(v))
			if d_e < d_min:
				d_min = d_e
				mas_cerca = e
		var hacia_g: Vector2 = (pies_de(mas_cerca) - pies_de(v)) if mas_cerca != null else Vector2.RIGHT
		EstoqueAire.postura(arena, EstoqueAire.Modo.GUARDIA, cuerpo_de(v).get("_muneco"), pies_de(v), hacia_g,
			semilla, vuelo, ritmo)
		return
	# EL ESTOQUE: todo de punta (EstoqueAire), desde la altura del pecho del que pega.
	if estilo in _MODO_ESTOQUE:
		var caja_e: Rect2 = bulto_de(v)
		var desde_e: Vector2 = pies_de(a) + Vector2(0.0, -EstoqueAire.ALTO_TORSO) \
			if a != null and cuerpo_de(a) != null else caja_e.get_center() - Vector2(20.0, 0.0)
		var modo_e: int = int(_MODO_ESTOQUE[estilo])
		# LAS FINTAS: el amago solo en la primera; las demas son estocadas a secas.
		if modo_e == EstoqueAire.Modo.FINTA and int(ev.get("pos_tanda", 0)) > 0:
			modo_e = EstoqueAire.Modo.PUNZADA
		EstoqueAire.golpe(arena, modo_e, desde_e, caja_e, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	# LAS DE APOYO (ApoyoAire): lo de la huella ya ha salido por el suelo; aqui lo de cada cuerpo.
	if estilo in _MODO_APOYO:
		var m_ap: int = int(_MODO_APOYO[estilo])
		if m_ap < 0:
			return   # el Voto y la Provocacion: todo lo suyo esta en el suelo
		var desde_ap: Vector2 = pies_de(a) + Vector2(0.0, -ApoyoAire.ALTO_TORSO) \
			if a != null and cuerpo_de(a) != null else bulto_de(v).get_center()
		var hacia_ap := Vector2.ZERO
		if m_ap == ApoyoAire.Modo.MURO or m_ap == ApoyoAire.Modo.RODELA:
			var mas_cerca_ap: Combatant = null
			var d_ap: float = INF
			for e in _pantalla._vivos():
				var de: float = pies_de(e).distance_squared_to(pies_de(v))
				if de < d_ap:
					d_ap = de
					mas_cerca_ap = e
			hacia_ap = (pies_de(mas_cerca_ap) - pies_de(v)) if mas_cerca_ap != null else Vector2.RIGHT
		ApoyoAire.cuerpo(arena, m_ap, desde_ap, bulto_de(v), semilla, vuelo, ritmo, hacia_ap)
		return
	# EL ESCUDAZO (EscudoAire): el impacto en el cuerpo. La CHAPA sale una vez: en el Golpe de escudo la pinta su
	# onda (el golpe 0 con suelo); en el escudazo suelto (Guardia rota, que va detras del tajo, y el contraataque
	# de la rodela, sin suelo) la pinta este, delante de quien pega.
	if estilo == CombatFX.Estilo.ESCUDAZO or estilo == CombatFX.Estilo.EMBESTIDA_ESCUDO:
		var caja_z: Rect2 = bulto_de(v)
		var desde_z: Vector2 = pies_de(a) + Vector2(0.0, -EscudoAire.ALTO_TORSO) \
			if a != null and cuerpo_de(a) != null else caja_z.get_center() - Vector2(20.0, 0.0)
		var suelta: bool = float(ev.get("retraso_suelo", -1.0)) < 0.0 or int(ev.get("pos_tanda", 0)) > 0
		var modo_z: int = EscudoAire.Modo.EMBESTIDA if estilo == CombatFX.Estilo.EMBESTIDA_ESCUDO \
			else EscudoAire.Modo.ESCUDAZO
		EscudoAire.golpe(arena, modo_z, desde_z, caja_z, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo, suelta)
		return
	# EL BASTON Y LA VARITA (BastonAire): desde el pecho del que la lanza. La Egida mira a su enemigo mas cercano;
	# el Foco de la varita, mas pequeño que el del baston.
	if estilo in _MODO_BASTON:
		var m_b: int = int(_MODO_BASTON[estilo])
		var caja_b: Rect2 = bulto_de(v)
		var desde_b: Vector2 = pies_de(a) + Vector2(0.0, -BastonAire.ALTO_TORSO) 			if a != null and cuerpo_de(a) != null else caja_b.get_center() - Vector2(20.0, 0.0)
		var hacia_b := Vector2.ZERO
		if m_b == BastonAire.Modo.EGIDA:
			var mas_cerca_b: Combatant = null
			var d_b: float = INF
			for e in _pantalla._vivos():
				var de_b: float = pies_de(e).distance_squared_to(pies_de(v))
				if de_b < d_b:
					d_b = de_b
					mas_cerca_b = e
			hacia_b = (pies_de(mas_cerca_b) - pies_de(v)) if mas_cerca_b != null else Vector2.RIGHT
		var esc_b: float = 1.0
		if m_b == BastonAire.Modo.FOCO:
			var pj_b: PersonajeData = Game.estados_mapa.pj_de_combatant(v)
			if pj_b != null and not (pj_b.equipped_main is WeaponData and int(pj_b.equipped_main.tipo) == WeaponData.Tipo.BASTON):
				esc_b = 0.7
		BastonAire.golpe(arena, m_b, desde_b, caja_b, bool(ev.get("evadido", false)), bool(ev.get("crit", false)),
			int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo, hacia_b, esc_b)
		return
	# LA MAZA: porrazos (MazaAire), desde la altura del pecho del que pega (o del que la lanza, en las de apoyo).
	if estilo in _MODO_MAZA:
		var caja_m: Rect2 = bulto_de(v)
		var desde_m: Vector2 = pies_de(a) + Vector2(0.0, -MazaAire.ALTO_TORSO) 			if a != null and cuerpo_de(a) != null else caja_m.get_center() - Vector2(20.0, 0.0)
		MazaAire.golpe(arena, int(_MODO_MAZA[estilo]), desde_m, caja_m, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	# LA ESPADA CORTA: tajos con cuerpo (EspadaAire), desde la altura del pecho del que pega.
	if estilo in _MODO_ESPADA:
		var caja_s: Rect2 = bulto_de(v)
		var desde_s: Vector2 = pies_de(a) + Vector2(0.0, -EspadaAire.ALTO_TORSO) \
			if a != null and cuerpo_de(a) != null else caja_s.get_center() - Vector2(20.0, 0.0)
		EspadaAire.golpe(arena, int(_MODO_ESPADA[estilo]), desde_s, caja_s, bool(ev.get("evadido", false)),
			bool(ev.get("crit", false)), int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)
		return
	var modo: int = DagaAire.Modo.TAJO
	if estilo == CombatFX.Estilo.DAGA_RAFAGA:
		modo = DagaAire.Modo.RAFAGA
	elif estilo == CombatFX.Estilo.PUNALADA:
		modo = DagaAire.Modo.PUNALADA
	var caja: Rect2 = bulto_de(v)
	# De donde viene: la altura del pecho del que pega (sin el, desde su lado del cuerpo).
	var desde: Vector2 = pies_de(a) + Vector2(0.0, -DagaAire.ALTO_TORSO) if a != null and cuerpo_de(a) != null \
		else caja.get_center() - Vector2(20.0, 0.0)
	DagaAire.golpe(arena, modo, desde, caja, bool(ev.get("evadido", false)), bool(ev.get("crit", false)),
		int(ev.get("pos_tanda", 0)), semilla, vuelo, ritmo)


# El combatiente de un bloque de la pelea (aliado o enemigo). null si no es de nadie.
func _de_bloque(b) -> Combatant:
	if not b is Dictionary:
		return null
	for c in _pantalla._enemies:
		if is_same(_pantalla._bloque_de(c), b):
			return c
	for c in _pantalla._aliados:
		if is_same(_pantalla._bloque_de(c), b):
			return c
	return null


# Hasta donde se acercan al centro los que atrae un pozo: no se amontonan todos en el mismo pixel.
const HUECO_ATRAE := 12.0

func _arrancar_tiron(tr: Dictionary) -> void:
	var c: Combatant = tr["c"]
	var cuerpo: Node2D = cuerpo_de(c)
	# UN CUERPO, UN TIRON A LA VEZ (12/11): si ya le estaban moviendo, el nuevo sale de donde este y el viejo se deja.
	# Dos a la vez se pisaban fotograma a fotograma (cada uno coloca el cuerpo en SU recorrido).
	for otro in _tirones.duplicate():
		if otro != tr and otro["c"] == c and float(otro["t"]) >= 0.0:
			_tirones.erase(otro)
	tr["t"] = 0.0
	tr["desde"] = Vector2.ZERO
	tr["hasta"] = Vector2.ZERO
	if cuerpo == null or not c.is_alive() or cuerpo_de(tr["de"]) == null:
		return
	var desde: Vector2 = cuerpo.global_position
	tr["desde"] = desde
	tr["hasta"] = _hasta_de_tiron(tr, desde)


# Adonde lleva un tiron a 'c', saliendo de 'desde' (su nodo). La pared no se mira aqui.
func _hasta_de_tiron(tr: Dictionary, desde: Vector2) -> Vector2:
	var c: Combatant = tr["c"]
	# UN DESPLAZAMIENTO YA DECIDIDO (apartar a un lado, pedir_apartar).
	if tr.has("desplaza"):
		return desde + Vector2(tr["desplaza"])
	# HACIA UN PUNTO (la Vorágine): sus pies van hacia el, sin pasarse (se quedan a HUECO_ATRAE del centro).
	if tr.has("hacia"):
		var pies: Vector2 = pies_de(c)
		var hacia: Vector2 = tr["hacia"]
		var largo_a: float = minf(float(tr["px"]), maxf(0.0, pies.distance_to(hacia) - HUECO_ATRAE))
		return desde + (hacia - pies).normalized() * largo_a
	# NEGATIVO = EMPUJON (la Embestida, la Marea): se aleja de quien golpea. La pared lo para (_tick_tirones).
	if float(tr["px"]) < 0.0:
		return desde + (desde - pos_de(tr["de"])).normalized() * -float(tr["px"])
	var largo: float = minf(float(tr["px"]), maxf(0.0, hueco_entre(tr["de"], c) - ALCANCE_MINIMO))
	return desde + (pos_de(tr["de"]) - desde).normalized() * largo


func _tick_tirones(delta: float) -> void:
	if _tirones.is_empty():
		return
	for tr in _tirones.duplicate():
		if not _tirones.has(tr):
			continue   # lo ha sustituido otro que acaba de arrancar en este mismo cuerpo
		if float(tr["t"]) < 0.0:
			tr["espera"] = float(tr["espera"]) + delta
			if float(tr["espera"]) >= T_TIRON_ESPERA:
				_arrancar_tiron(tr)
			continue
		var c: Combatant = tr["c"]
		var cuerpo: Node2D = cuerpo_de(c)
		var desde: Vector2 = tr["desde"]
		var hasta: Vector2 = tr["hasta"]
		if cuerpo == null or not c.is_alive() or desde.is_equal_approx(hasta):
			_tirones.erase(tr)
			continue
		tr["t"] = float(tr["t"]) + delta * _pantalla._vel_pelea
		var u: float = clampf(float(tr["t"]) / T_TIRON, 0.0, 1.0)
		# Arranca de golpe y frena al llegar: es un tiron, no un paseo.
		var p: Vector2 = desde.lerp(hasta, 1.0 - (1.0 - u) * (1.0 - u))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			_tirones.erase(tr)
			continue
		_colocar(c, cuerpo, p)
		if u >= 1.0:
			_tirones.erase(tr)


# ------------------------------------------------------------
#  EL SALTO A LA ESPALDA (Oportunista de la daga, 24/09)
# ------------------------------------------------------------
# El que lo hace APARECE detras del enemigo, del otro lado de 'desde' (el mismo, con la habilidad; el
# compañero que acaba de pegarle, al entrar detras). El SITIO lo decide quien lleva la pelea con sus
# posiciones y viaja al espejo en el paquete de impactos, delante de los golpes (espejo._apuntar_salto_red).
# Cada maquina lo hace cuando ARRANCA su gesto de golpear (CombatFX.gesto_iniciado): primero aparece,
# despues apuñala. Solo mueve el cuerpo quien lo mueve siempre (_es_mio); quien lleva la pelea apunta
# ademas el sitio en _pos, que es donde la pelea cuenta que esta el personaje de otro humano.
const T_SALTO_ESPERA := 3.0   # si el gesto no llega a verse (sin capa de efectos), se hace igual
const HUECO_ESPALDA := 2.0
const SEPARA_ESPALDAS := 16.0   # lo minimo entre dos que aparecen a la espalda (un cuerpo de ancho)
var _saltos: Array = []   # {c, hasta (el nodo), hacia (los pies del enemigo), espera}

func pedir_salto(c: Combatant, victima: Combatant, desde: Combatant) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or victima == null:
		return
	var p = sitio_a_la_espalda(c, victima, desde)
	if p == null:
		return
	var hacia: Vector2 = pies_de(victima)
	if not _es_mio(c):
		_pos[c] = p
	_pantalla.espejo._apuntar_salto_red(c, p, victima)
	anotar_salto(c, p, hacia)


# EL MISMO SALTO SIN NADIE (el Oportunista cuyo enemigo ha muerto, 29/10): al sitio libre mas cerca de 'punto', mirando
# hacia donde salta. Viaja como el otro, con la victima vacia (el espejo mira hacia el salto).
func pedir_salto_al_sitio(c: Combatant, punto: Vector2) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or cuerpo_de(c) == null:
		return
	var p: Vector2 = _sitio_libre_hacia(c, punto)
	var hacia: Vector2 = punto + (punto - pies_de(c))
	if not _es_mio(c):
		_pos[c] = p
	_pantalla.espejo._apuntar_salto_red(c, p, null)
	anotar_salto(c, p, hacia)


# Tambien en el espejo, al leer el paquete de impactos.
func anotar_salto(c: Combatant, hasta: Vector2, hacia: Vector2) -> void:
	if c == null:
		return
	_saltos.append({"c": c, "hasta": hasta, "hacia": hacia, "espera": 0.0})


# DONDE SE PONE (el nodo, no los pies), o null si no hay sitio. Pegado al enemigo por detras: sus pies, mas
# lo que pisa el enemigo y medio de lo que pisa el que salta. Si detras hay pared o se sale de la arena,
# prueba a los lados, cada vez mas abiertos hacia el frente.
func sitio_a_la_espalda(c: Combatant, victima: Combatant, desde: Combatant):
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo_de(victima) == null:
		return null
	var pv: Vector2 = pies_de(victima)
	var dir: Vector2 = pv - pies_de(desde if desde != null else c)
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var largo: float = maxf(radio_pisa(victima), 8.0) + radio_pisa(c) * 0.5 + HUECO_ESPALDA
	return _sitio_en_abanico(c, pv, dir, largo, false)


# EL SITIO junto a 'pv' (unos pies) en la direccion 'dir' a 'largo' px, o null. Si no cabe, abre en abanico
# (cada vez mas a los lados) y, si se llena, un palmo mas lejos. 'sin_pisar' = ademas no puede quedar encima
# de NADIE (enemigos incluidos): el Muro se pone entre los suyos y el enemigo, no dentro de el.
func _sitio_en_abanico(c: Combatant, pv: Vector2, dir: Vector2, largo: float, sin_pisar: bool):
	var cuerpo: Node2D = cuerpo_de(c)
	# VARIOS A LA ESPALDA DEL MISMO (lo vio el jefe: dos con Oportunista caian uno encima del otro). Los
	# sitios ya cogidos -- los cuerpos de los tuyos y los saltos que aun no se han hecho -- no valen: se
	# abre en ABANICO detras del enemigo (cada vez mas a los lados) y, si se llena, un palmo mas atras.
	var ocupados: Array = []
	for al in _pantalla._aliados:
		if al != c and al.is_alive() and cuerpo_de(al) != null:
			ocupados.append(pos_de(al))
	for sp in _saltos:
		if sp["c"] != c:
			ocupados.append(sp["hasta"])
	for anillo in 3:
		var r: float = largo + float(anillo) * SEPARA_ESPALDAS
		for giro in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]:
			var nodo: Vector2 = pv + dir.rotated(float(giro) * PI * 0.25) * r \
				- Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
			if not _sobre_suelo(nodo, cuerpo) or not _en_arena(nodo):
				continue
			if sin_pisar and _hay_otro_en(c, nodo):
				continue
			var libre: bool = true
			for o in ocupados:
				if nodo.distance_to(o) < SEPARA_ESPALDAS:
					libre = false
					break
			if libre:
				return nodo
	return null


func _on_gesto_salto(b: Dictionary, _dir: int, _dur: float, _anim: StringName, _mano: int = -1) -> void:
	if _saltos.is_empty():
		return
	var c: Combatant = _de_bloque(b)
	for s in _saltos:
		if s["c"] == c:
			_hacer_salto(s)
			return


func _hacer_salto(s: Dictionary) -> void:
	_saltos.erase(s)
	var c: Combatant = s["c"]
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or not c.is_alive():
		return
	# LA SOMBRA se ve en todas las pantallas; el cuerpo solo lo mueve quien lo mueve siempre.
	var arena: ArenaCombate = _arena()
	if arena != null:
		var bajo := Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
		DagaAire.sombra(arena, cuerpo.global_position + bajo, Vector2(s["hasta"]) + bajo,
			int(Vector2(s["hasta"]).x * 31.0) | 1, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
	if not _es_mio(c):
		return
	_colocar(c, cuerpo, s["hasta"])
	# Mirando al enemigo: el gesto que arranca ahora mismo lee esta mirada (ver gesto_en_mapa).
	_animar(cuerpo, Vector2(s["hacia"]) - Vector2(s["hasta"]) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO), false)
	# El circulo de andar de su turno ya no vale: se quedaria pintado donde estaba.
	if _quien == c and _fase == Fase.MOVIENDO:
		_inicio = cuerpo.global_position


func _tick_saltos(delta: float) -> void:
	for s in _saltos.duplicate():
		s["espera"] = float(s["espera"]) + delta
		if float(s["espera"]) >= T_SALTO_ESPERA:
			_hacer_salto(s)


# ------------------------------------------------------------
#  EL PASO Y EL AVANCE (estoque, 24/09)
# ------------------------------------------------------------
# Los dos MUEVEN al que la lanza deslizandose (no aparece de golpe como el salto). Lo decide quien lleva
# la pelea y viaja al espejo como el salto (espejo._apuntar_desliz_red). Cuando arranca:
#   ANTES   al empezar su gesto: das el paso y luego la estocada (Paso ligero sin nadie al alcance)
#   TRAS    al acabar sus golpes: la estocada y luego el paso (Paso ligero con alguien pegado)
#   YA      en el acto: no hay golpe que esperar (Paso ligero sin nadie)
#   AVANCE  al empezar su gesto, y dura lo que sus golpes: cruzas la linea (Danza de acero)
#   EMPUJON al encajar ESE el golpe: el tiron/empujon a un personaje de OTRO humano (la Marea, 28/09), que
#           solo puede mover su maquina (ver pedir_tiron)
# CRIA (09/10): una cria lanzada (lanzar_cria). Viaja por red como las demas, asi que el espejo la reconoce: la esconde
# mientras no ha caido, le pone su bola de baba y la hace salir del gel. Sus 'golpes' dicen si espera al escupitajo del
# Rey (1, sale con su CRIA_LANZADA) o sale ya (0, las del brotado).
# EMBISTE (10/10): la embestida de un enemigo. Como ANTES (sale con su gesto) pero arranca JUSTO cuando pega (el golpe
# es cuando su frente sale del borde) y va PAREJA, a SueloRoto.V_EMBESTIDA: a cada uno le llega cuando le pasa.
# VUELTA (25/11, Ida y vuelta del Paso ligero): de vuelta a donde estaba, TRAS los golpes y en cola: no arranca hasta que
# acabe el desliz de ida de ese mismo (se arma con el gesto que arma la ida; viaja por red como los demas).
enum Desliz { ANTES, TRAS, YA, AVANCE, EMPUJON, CRIA, EMBISTE, VUELTA }
const T_PASO := 0.16           # lo que tarda el paso de lado, en tiempo de la pelea
# (el avance va a EstoqueAire.V_DANZA, el compas de sus golpes)
var _deslices: Array = []   # {c, hasta (el nodo), modo, golpes, espera, tope, armado, t (-1 sin arrancar), desde}

# EL PLAN DEL PASO LIGERO con las posiciones de ahora: {v: a quien pega (o null), hasta: el nodo, modo}.
func plan_paso(ab: AbilityData, c: Combatant) -> Dictionary:
	var f = forma_de(ab, c, apunte)
	var hasta: Vector2 = Vector2(f.centro) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	if ab.dano_mult <= 0.0:   # (03/12) RECARGAR CORRIENDO: solo te mueves, no hay a quien pegar
		return {"v": null, "hasta": hasta, "modo": Desliz.YA}
	var v: Combatant = _mas_cercano_al_alcance(c, pies_de(c))
	if v != null:
		return {"v": v, "hasta": hasta, "modo": Desliz.TRAS}
	v = _mas_cercano_al_alcance(c, f.centro)
	return {"v": v, "hasta": hasta, "modo": Desliz.ANTES if v != null else Desliz.YA}


# (25/11) PASAR CORTANDO: los enemigos que cruza 'c' yendo de sus pies a 'pies_fin' (su cuerpo, con el ancho del de 'c'),
# sin 'menos' (el de la estocada). Por orden de paso.
func cruzados_paso(c: Combatant, pies_fin: Vector2, menos: Combatant = null) -> Array:
	var out: Array = []
	var ini: Vector2 = pies_de(c)
	var pasos: int = maxi(1, ceili(ini.distance_to(pies_fin) / 4.0))
	var ancho: float = radio_pisa(c)
	for k in range(0, pasos + 1):
		var p: Vector2 = ini.lerp(pies_fin, float(k) / float(pasos))
		for e in _pantalla._vivos():
			if e == menos or out.has(e) or e.no_elegible():
				continue
			if bulto_de(e).grow(ancho).has_point(p):
				out.append(e)
	return out


# (25/11) AL COSTADO: ¿le entra a 'obj' de lado o por la espalda? Desde DONDE GOLPEA 'c' (el paso: donde acaba si da el
# paso antes de la estocada; ver _pies_golpe), fuera del frente de 90 grados hacia donde mira 'obj'.
const FRENTE_COSTADO := 90.0
var _pies_golpe: Dictionary = {}   # Combatant -> los pies desde los que pega su ultimo paso

func golpe_de_costado(c: Combatant, obj: Combatant) -> bool:
	if not _pantalla.tactico or c == null or obj == null or cuerpo_de(obj) == null:
		return false
	if obj.has_status(StatusEffects.Id.DERRIBADO):
		return true   # (01/12) en el suelo no tiene frente
	var desde: Vector2 = _pies_golpe.get(c, pies_de(c))
	var mira: Vector2 = _mirada_de(cuerpo_de(obj))
	var hacia: Vector2 = desde - pies_de(obj)
	if hacia.length_squared() < 0.01 or mira.length_squared() < 0.01:
		return false
	return mira.normalized().dot(hacia.normalized()) < cos(deg_to_rad(FRENTE_COSTADO * 0.5))


# El enemigo vivo mas cercano al que 'c' llegaria con su arma estando con los pies en 'pies'.
func _mas_cercano_al_alcance(c: Combatant, pies: Vector2, menos: Combatant = null) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	for e in _pantalla._vivos():
		if e.no_elegible() or e == menos:
			continue   # (30/10) en las sombras no se le apunta
		var r: Rect2 = bulto_de(e)
		var cerca := Vector2(clampf(pies.x, r.position.x, r.end.x), clampf(pies.y, r.position.y, r.end.y))
		var hueco: float = pies.distance_to(cerca) - radio_pisa(c)
		if hueco <= alcance_de(c) and hueco < d_mejor:
			d_mejor = hueco
			mejor = e
	return mejor


# HASTA DONDE LLEGA 'c' yendo en recto hacia 'pies_fin' (los pies): el ultimo sitio del camino que pisa
# suelo y no se sale de la arena, y de ahi hacia atras hasta uno donde no quede encima de nadie. Devuelve
# el NODO. Sin sitio, donde esta.
# 'excluir' = los que no cuentan para no acabar encima (los que la embestida aparta de su raya al cruzarlos).
func _sitio_libre_hacia(c: Combatant, pies_fin: Vector2, excluir: Array = []) -> Vector2:
	return _sitio_libre_desde(c, pos_de(c), pies_fin, excluir)


# Lo mismo saliendo de 'ini' (su nodo), no de donde esta ahora.
func _sitio_libre_desde(c: Combatant, ini: Vector2, pies_fin: Vector2, excluir: Array = []) -> Vector2:
	var cuerpo: Node2D = cuerpo_de(c)
	var bajo: Vector2 = _bajo_de(c)
	if cuerpo == null:
		return ini
	var fin: Vector2 = pies_fin - bajo
	var largo: float = ini.distance_to(fin)
	var pasos: int = maxi(1, ceili(largo / 4.0))
	# Por el camino: donde se acabe el suelo, se para.
	var tope: int = 0
	for k in range(1, pasos + 1):
		var p: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			break
		tope = k
	# Y de ahi hacia atras, hasta no pisar a nadie (se ATRAVIESA, pero no se acaba encima).
	for k in range(tope, 0, -1):
		var p2: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _hay_otro_en(c, p2, excluir):
			return p2
	return ini


# DE SU NODO A SUS PIES: los tuyos, PoseJugador.PIES_BAJO_NODO; un enemigo, lo que diga su dibujo (ver pies_de).
func _bajo_de(c: Combatant) -> Vector2:
	if _pantalla._enemies.has(c):
		return pies_de(c) - pos_de(c)
	return Vector2(0.0, PoseJugador.PIES_BAJO_NODO)


# ¿Queda el nodo 'p' encima de alguien vivo que no sea 'c' (enemigo o de los tuyos)?
const MARGEN_PISAR := 3.0

func _hay_otro_en(c: Combatant, p: Vector2, excluir: Array = []) -> bool:
	var mi_caja: Rect2 = Rect2()
	if cuerpo_de(c) != null:
		mi_caja = bulto_de(c)
		mi_caja.position += p - pos_de(c)
	for grupo in [_pantalla._enemies, _pantalla._aliados]:
		for o in grupo:
			if o == c or excluir.has(o) or not (o as Combatant).is_alive() or cuerpo_de(o) == null:
				continue
			if p.distance_to(pos_de(o)) < SEPARACION:
				return true
			# (20/11, el jefe: el Cazador "se mete fisicamente dentro del personaje") Y POR LAS CAJAS DE LOS CUERPOS: con
			# solo los 22 px entre nodos, un bicho largo (el lobo) caia del salto encima de su presa. Su caja en 'p' no puede
			# pisar la del otro (con un margen de tolerancia, para que pegados de lado si quepan).
			if mi_caja.size.x > 0.0 and mi_caja.grow(-MARGEN_PISAR).intersects(bulto_de(o).grow(-MARGEN_PISAR)):
				return true
	return false


# Lo que mueve una habilidad con PASO o AVANCE, con el apunte de la accion. 'golpes' = los que va a dar
# (0 = no pega a nadie).
func pedir_movimiento(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if ab.paso:
		var plan: Dictionary = plan_paso(ab, c)
		var desde: Vector2 = pos_de(c)
		# (25/11) desde donde pega (Al costado): el paso de ANTES, alli; si no, aqui
		_pies_golpe[c] = Vector2(plan["hasta"]) + _bajo_de(c) if int(plan["modo"]) == Desliz.ANTES else pies_de(c)
		pedir_desliz(c, plan["hasta"], int(plan["modo"]), golpes)
		# (25/11) IDA Y VUELTA: acabados los golpes, de vuelta a donde estaba (sin golpes no hay nada que volver).
		if ab.vuelve and golpes > 0 and desde.distance_to(Vector2(plan["hasta"])) >= 2.0:
			pedir_desliz(c, desde, Desliz.VUELTA, golpes)
	elif ab.avance:
		var f = forma_de(ab, c, apunte)
		pedir_desliz(c, fin_avance(c, f.origen + f.dir * f.largo - _bajo_de(c), f.dir), Desliz.AVANCE, golpes)


# (25/11) DONDE ACABA LA DANZA (su nodo), con la linea ya hasta 'fin' (el nodo al final de la linea): alli si cabe; si no,
# un poco MAS ALLA (hasta AVANCE_DE_MAS: sales por detras del grupo); si tampoco, el ultimo hueco libre del camino.
const AVANCE_DE_MAS := 40.0

func fin_avance(c: Combatant, fin: Vector2, dir: Vector2) -> Vector2:
	if cuerpo_de(c) == null or not _hay_otro_en(c, fin):
		return fin
	var k: float = 4.0
	while k <= AVANCE_DE_MAS:
		var p: Vector2 = fin + dir * k
		if not _sobre_suelo(p, cuerpo_de(c)) or not _en_arena(p):
			break
		if not _hay_otro_en(c, p):
			return p
		k += 4.0
	return _sitio_libre_hacia(c, fin + _bajo_de(c))


# Hasta donde llega 'c' yendo en recto de 'ini' a 'fin' (nodos) sin salirse del suelo ni de la arena, PASE POR ENCIMA DE
# QUIEN PASE (la parte de _sitio_libre_desde que no mira los cuerpos).
func _tope_suelo(c: Combatant, ini: Vector2, fin: Vector2) -> Vector2:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return fin
	var pasos: int = maxi(1, ceili(ini.distance_to(fin) / 4.0))
	var tope: Vector2 = ini
	for k in range(1, pasos + 1):
		var p: Vector2 = ini.lerp(fin, float(k) / float(pasos))
		if not _sobre_suelo(p, cuerpo) or not _en_arena(p):
			break
		tope = p
	return tope


# ENTRAR BAILANDO (24/11, Rafaga, el jefe: "hacia el raton, y el cono desde alli"): DONDE ACABAN SUS PIES si da hasta
# ab.acercarse px hacia 'hacia', sin pasar del punto, sin salirse del suelo y sin acabar encima de nadie. Enraizado o
# enroscado no se mueve (pedir_desliz tampoco le moveria): la huella sale de donde esta.
func pies_tras_acercarse(ab: AbilityData, c: Combatant, hacia: Vector2) -> Vector2:
	var p: Vector2 = pies_de(c)
	if ab == null or ab.acercarse <= 0.0 or cuerpo_de(c) == null or c.enraizado() or c.enroscado():
		return p
	var d: Vector2 = hacia - p
	if d.length() < 1.0:
		return p
	return _sitio_libre_hacia(c, p + d.normalized() * minf(ab.acercarse, d.length())) + _bajo_de(c)


# Y el paso de verdad, antes de los golpes ('golpes' = los que va a dar; 0 = sale ya).
func pedir_acercarse(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or cuerpo_de(c) == null:
		return
	var hasta: Vector2 = pies_tras_acercarse(ab, c, apunte) - _bajo_de(c)
	if hasta.distance_to(pos_de(c)) >= 2.0:
		pedir_desliz(c, hasta, Desliz.ANTES if golpes > 0 else Desliz.YA, golpes)


# ESCABULLIRSE (24/11, Desaparecer, el jefe: "dos clics al lanzarla, primero el golpe y luego la posicion a la que
# retirarse"): el SEGUNDO clic (apunte_mueve) dice adonde; se va hasta ab.se_mueve px hacia alli cuando acaban los golpes.
func sitio_escabullirse(ab: AbilityData, c: Combatant, punto: Vector2) -> Vector2:
	var p: Vector2 = pies_de(c)
	var d: Vector2 = punto - p
	if d.length() < 1.0 or cuerpo_de(c) == null:
		return pos_de(c)
	return _sitio_libre_hacia(c, p + d.normalized() * minf(ab.se_mueve, d.length()))


func pedir_escabullirse(ab: AbilityData, c: Combatant, golpes: int) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or not _hay_apunte_mueve or ab.se_mueve <= 0.0:
		return
	var hasta: Vector2 = sitio_escabullirse(ab, c, apunte_mueve)
	if hasta.distance_to(pos_de(c)) >= 2.0:
		pedir_desliz(c, hasta, Desliz.TRAS if golpes > 0 else Desliz.YA, golpes)


# LA CARGA (Embestida, 25/09): corres por la linea hasta pegarte al primero que pilla ('victima') y le das
# al llegar; sin nadie, hasta el final de la linea y ya. 'golpes' = los que va a dar.
# (26/11) PESO DE LA CARRERA (Avance cubierto): cuanto de su linea corre 'c' hasta chocar con 'victima', de 0 a 1 (sin
# victima, la linea entera). Lo mismo que mide pedir_carga, sin moverle.
func carrera_de_carga(ab: AbilityData, c: Combatant, victima: Combatant) -> float:
	if c == null or cuerpo_de(c) == null:
		return 0.0
	var f = forma_de(ab, c, apunte)
	if f.largo <= 0.0:
		return 0.0
	if victima == null:
		return 1.0
	var fin: Vector2 = pies_de(victima) - f.dir * (maxf(radio_pisa(victima), 8.0) + radio_pisa(c))
	return clampf(pies_de(c).distance_to(fin) / f.largo, 0.0, 1.0)


const V_CARGA_JUGADOR := 220.0      # px por segundo de pelea (a velocidad normal, x0,7: ~150 px por segundo de verdad)
const T_CARGA_JUGADOR_MIN := 0.3    # aunque este al lado, que se vea arrancar

func pedir_carga(ab: AbilityData, c: Combatant, victima: Combatant, golpes: int) -> void:
	var f = forma_de(ab, c, apunte)
	var fin: Vector2 = f.origen + f.dir * f.largo
	if victima != null:
		fin = pies_de(victima) - f.dir * (maxf(radio_pisa(victima), 8.0) + radio_pisa(c))
	# (26/11, el jefe: "es jodidamente rapida, no da tiempo a apreciar nada") la carrera va a V_CARGA_JUGADOR, no en el paso
	# de 0,16 s: con el Avance cubierto y la Embestida se ve correr hasta el y chocar.
	var hasta: Vector2 = _sitio_libre_hacia(c, fin)
	pedir_desliz(c, hasta, Desliz.ANTES if victima != null else Desliz.YA,
		golpes if victima != null else 0, maxf(hasta.distance_to(pos_de(c)) / V_CARGA_JUGADOR, T_CARGA_JUGADOR_MIN))


# EL MURO (25/09): te pones junto a quien cubres, DEL LADO DEL ENEMIGO MAS CERCANO A EL (no "delante" suyo:
# de donde le viene el golpe). Sin enemigos, no te mueves. Sale ya: no hay golpe que esperar.
# 'rivales' (09/11): de quien le tapa. Por defecto los enemigos; tu personaje florecido tapa a un bicho de los TUYOS.
func pedir_ponerse_delante(c: Combatant, aliado: Combatant, rivales: Array = []) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or aliado == null or cuerpo_de(aliado) == null:
		return
	var enemigo: Combatant = null
	var d_mejor: float = INF
	for e in (rivales if not rivales.is_empty() else _pantalla._vivos()):
		if e.no_elegible():
			continue
		var d: float = hueco_entre(aliado, e)
		if d < d_mejor:
			d_mejor = d
			enemigo = e
	if enemigo == null:
		return
	var pa: Vector2 = pies_de(aliado)
	var dir: Vector2 = pies_de(enemigo) - pa
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var largo: float = maxf(maxf(radio_pisa(aliado), 8.0) + radio_pisa(c) + HUECO_ESPALDA, SEPARACION + 2.0)
	var p = _sitio_en_abanico(c, pa, dir.normalized(), largo, true)
	if p != null:
		pedir_desliz(c, p, Desliz.YA, 0)


# CERRAR FILAS (Muro de aliados de la maza, 25/09): 'c' da un paso de 'px' hacia 'hacia', sin acabar
# encima de el ni de nadie. Sale ya: no hay golpe que esperar.
func pedir_juntar(c: Combatant, hacia: Combatant, px: float) -> void:
	if _pantalla._espejo or not _pantalla.tactico or c == null or hacia == null or c == hacia \
			or cuerpo_de(c) == null or cuerpo_de(hacia) == null:
		return
	var pc: Vector2 = pies_de(c)
	var ph: Vector2 = pies_de(hacia)
	var largo: float = minf(px, pc.distance_to(ph) - SEPARACION - 2.0)
	if largo < 2.0:
		return
	var hasta: Vector2 = _sitio_libre_hacia(c, pc + (ph - pc).normalized() * largo)
	if not hasta.is_equal_approx(pos_de(c)):
		pedir_desliz(c, hasta, Desliz.YA, 0)


# 'dur' (> 0) = lo que tarda, en tiempo de la pelea (si no, el paso de siempre); 'arco' = lo alto que va por el aire
# (el salto de un enemigo: su dibujo sube y baja, sus pies van por el suelo).
# 'red' = false: ya viajo antes por su cuenta (la cria, ver lanzar_cria).
func pedir_desliz(c: Combatant, hasta: Vector2, modo: int, golpes: int, dur: float = -1.0, arco: float = 0.0,
		red: bool = true) -> void:
	# ENRAIZADO NO SE MUEVE DEL SITIO (29/09): ni por sus habilidades (el paso, la carga, el salto) ni porque le
	# empujen o le tiren. Las raices le sujetan; el golpe entra igual.
	if c != null and (c.enraizado() or c.enroscado() or (c.pegado() and _pantalla._enemies.has(c))):
		return
	if _pantalla._espejo or not _pantalla.tactico or c == null:
		return
	if not _es_mio(c):
		_pos[c] = hasta
	if red:
		_pantalla.espejo._apuntar_desliz_red(c, hasta, modo, golpes, dur, arco)
	anotar_desliz(c, hasta, modo, golpes)
	(_deslices.back() as Dictionary)["dur"] = dur   # (como siempre: aqui manda lo pedido, tambien en el empujon)
	(_deslices.back() as Dictionary)["arco"] = arco
	_apuntar_embestida(_deslices.back())


# LA EMBESTIDA (Desliz.EMBISTE): su gesto tiene que durar lo que tarda en cruzar (CombatFX.alargar_embestida).
func _apuntar_embestida(d: Dictionary) -> void:
	if int(d["modo"]) == Desliz.EMBISTE and _pantalla._fx != null:
		_pantalla._fx.alargar_embestida(_pantalla._bloque_de(d["c"]), _dur_desliz(d))


# EN EL ESPEJO: lo que tarda y lo alto que va por el aire el ultimo desliz que ha llegado por red. Sin duracion en el
# paquete se queda la suya (la del empujon, T_TIRON, la pone anotar_desliz).
func ajustar_ultimo_desliz(dur: float, arco: float) -> void:
	if _deslices.is_empty():
		return
	if dur > 0.0 or int((_deslices.back() as Dictionary)["modo"]) != Desliz.EMPUJON:
		(_deslices.back() as Dictionary)["dur"] = dur
	(_deslices.back() as Dictionary)["arco"] = arco
	_apuntar_embestida(_deslices.back())


# Tambien en el espejo, al leer el paquete de impactos.
func anotar_desliz(c: Combatant, hasta: Vector2, modo: int, golpes: int) -> void:
	if c == null:
		return
	# Sin golpes no hay gesto que esperar: sale ya.
	var ya: bool = modo == Desliz.YA or golpes <= 0
	_deslices.append({"c": c, "hasta": hasta, "modo": modo, "golpes": maxi(1, golpes), "espera": 0.0,
		"tope": 0.0 if ya else T_SALTO_ESPERA, "armado": ya, "t": -1.0, "desde": Vector2.ZERO})
	# El empujon va al ritmo del tiron (el paquete de red no lleva la duracion).
	if modo == Desliz.EMPUJON:
		(_deslices.back() as Dictionary)["dur"] = T_TIRON
	# LA CRIA: no la mueve ningun gesto suyo. La del Rey espera a su escupitajo (_soltar_cria); la del brotado sale ya.
	# Mientras no cae va escondida (_tick_deslices), aqui y en el espejo.
	if modo == Desliz.CRIA:
		var d: Dictionary = _deslices.back()
		d["cria"] = true
		d["armado"] = true
		d["tope"] = INF if golpes > 0 else 0.0
		d["nace"] = Time.get_ticks_msec()


# Su gesto ha arrancado: el paso de ANTES y el avance salen ya; el de TRAS espera a que acaben los golpes.
func _on_gesto_desliz(b: Dictionary, _dir: int, dur: float, _anim: StringName, _mano: int = -1) -> void:
	if _deslices.is_empty():
		return
	var c: Combatant = _de_bloque(b)
	for d in _deslices:
		# El avance no va con el gesto: va al compas de sus golpes (_on_suelo_lanzado).
		if d["c"] == c and not bool(d["armado"]) and int(d["modo"]) not in [Desliz.AVANCE, Desliz.EMPUJON]:
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = dur * float(d["golpes"]) if int(d["modo"]) in [Desliz.TRAS, Desliz.VUELTA] else 0.0
			# (25/11) IDA Y VUELTA: la vuelta se arma con la ida (un solo gesto para las dos)
			for d2 in _deslices:
				if d2["c"] == c and not bool(d2["armado"]) and int(d2["modo"]) == Desliz.VUELTA:
					d2["armado"] = true
					d2["espera"] = 0.0
					d2["tope"] = dur * float(d2["golpes"])
			# LA EMBESTIDA arranca cuando pega: lo que falta para el golpe lo dice la cola de efectos.
			if int(d["modo"]) == Desliz.EMBISTE and _pantalla._fx != null:
				d["tope"] = maxf(0.0, _pantalla._fx.t_al_impacto(b))
			# EL SALTO de un enemigo: se infla durante su gesto y CAE justo cuando PEGA (07/10, su aviso: el Reventon
			# y el salto de la rata pegaban antes de caer). Lo que falta para el golpe lo dice la cola de efectos; si el
			# salto no cabe entero, va mas rapido para llegar a tiempo.
			if float(d.get("arco", 0.0)) > 0.0:
				# (solo el de IDA, el que acaba en golpe: la vuelta del Picado va tras los golpes, a su ritmo de siempre)
				var falta: float = _pantalla._fx.t_al_impacto(b) 					if _pantalla._fx != null and int(d["modo"]) == Desliz.ANTES else -1.0
				if falta < 0.0:
					d["tope"] = maxf(0.0, dur - _dur_desliz(d))
					# LA VUELTA (el Picado): sale tras el ULTIMO golpe, no tras el que la ha armado.
					if int(d["modo"]) == Desliz.TRAS and _pantalla._fx != null:
						d["tope"] = maxf(float(d["tope"]), _pantalla._fx.t_al_ultimo_golpe(b) + 0.05)
				else:
					if _dur_desliz(d) > falta:
						var ritmo: float = _pantalla._fx.escala_tiempo
						d["dur"] = maxf(falta, 0.08) * maxf(ritmo, 0.05)
					d["tope"] = maxf(0.0, falta - _dur_desliz(d))
			return


# EL COMPAS DE LA DANZA ha salido (SueloRoto.Tipo.DANZA): el avance arranca con su frente, a su velocidad.
func _on_suelo_lanzado(tipo: int, espera: float) -> void:
	if tipo != SueloRoto.Tipo.DANZA:
		return
	for d in _deslices:
		if int(d["modo"]) == Desliz.AVANCE and not bool(d["armado"]):
			d["armado"] = true
			d["espera"] = 0.0
			d["tope"] = espera
			return


# Lo que dura un desliz, en segundos de verdad. El avance, lo que tarda el compas de la Danza en
# recorrerlo; el paso, al ritmo de los efectos (que ya lleva dentro la velocidad de la pelea).
func _dur_desliz(d: Dictionary) -> float:
	if int(d["modo"]) == Desliz.AVANCE:
		return maxf(Vector2(d["desde"]).distance_to(Vector2(d["hasta"])) / EstoqueAire.V_DANZA, 0.05)
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	return float(d.get("dur", -1.0) if float(d.get("dur", -1.0)) > 0.0 else T_PASO) / maxf(ritmo, 0.05)


# ¿Tiene el de 'd' otro desliz pedido ANTES que 'd' sin acabar?
func _desliz_antes(d: Dictionary) -> bool:
	for o in _deslices:
		if o == d:
			return false
		if o["c"] == d["c"]:
			return true
	return false


func _tick_deslices(delta: float) -> void:
	for d in _deslices.duplicate():
		var c: Combatant = d["c"]
		var cuerpo: Node2D = cuerpo_de(c)
		var cria: bool = bool(d.get("cria", false))
		# (31/10) la rata de la Llamada: sale de la grieta de un salto, a la vista (sin bola de baba).
		var de_grieta: bool = cria and int(d["golpes"]) == 2
		# EN EL ESPEJO el cuerpo de la cria puede llegar un pelin despues que su vuelo: se le espera (un rato).
		if cria and cuerpo == null and c.is_alive() and Time.get_ticks_msec() - int(d.get("nace", 0)) < 3000:
			continue
		if cuerpo == null or not c.is_alive():
			_deslices.erase(d)
			# Si cae en pleno salto, el dibujo vuelve al suelo.
			if cuerpo != null and d.has("sp0") and cuerpo.get("_sprite") is Node2D:
				(cuerpo.get("_sprite") as Node2D).position = Vector2(d["sp0"])
			continue
		# LA CRIA NO SE VE hasta caer: lo que vuela es su bola de baba (aqui y en el espejo, aunque su cuerpo llegue tarde).
		if cria and cuerpo.visible and not (de_grieta and float(d["t"]) >= 0.0):
			_esconder_cria(cuerpo, true)
		if float(d["t"]) < 0.0:
			d["espera"] = float(d["espera"]) + delta
			# EN EL ESPEJO la del Rey espera a su escupitajo; si ese ya paso (o no llega), sale igual (13/10, C3: se
			# quedaba escondida toda la pelea). Quien lleva la pelea ya tiene lo suyo (_por_nacer).
			if cria and _pantalla._espejo and is_inf(float(d["tope"])) and float(d["espera"]) >= T_ESPERA_GOTA_RED:
				d["tope"] = 0.0
			if float(d["espera"]) < float(d["tope"]):
				continue
			# (25/11) LA VUELTA va en cola: no sale hasta que acabe la ida de ese mismo.
			if int(d["modo"]) == Desliz.VUELTA and _desliz_antes(d):
				continue
			d["t"] = 0.0
			d["desde"] = cuerpo.global_position
			var sp0 = cuerpo.get("_sprite")
			if sp0 is Node2D:
				d["sp0"] = (sp0 as Node2D).position
			# Su BOLA DE BABA sale ahora: de la boca del Rey y de su color si la escupe el (_soltar_cria), si no de donde
			# esta ella y del suyo (las del brotado).
			if de_grieta:
				_esconder_cria(cuerpo, false)
			elif cria:
				_bola_cria(c, d, Vector2(d.get("desde_bola", cuerpo.global_position)), d.get("col", c.color_visual))
				# EN EL ESPEJO, ya en su sitio (escondida): su posicion por red llega tarde (ver remote_enemy.fijar_en).
				if not _es_mio(c) and cuerpo.has_method("fijar_en"):
					cuerpo.fijar_en(Vector2(d["hasta"]))
			# EL RASTRO (polvo y aire) se ve en todas las pantallas, lo mueva quien lo mueva. Por el aire no deja.
			var arena: ArenaCombate = _arena()
			if arena != null and float(d.get("arco", 0.0)) <= 0.0:
				var bajo: Vector2 = _bajo_de(c)
				EstoqueAire.rastro(arena, Vector2(d["desde"]) + bajo, Vector2(d["hasta"]) + bajo, _dur_desliz(d),
					int(Vector2(d["hasta"]).x * 31.0) | 1)
		var dur: float = _dur_desliz(d)
		# A una cria por el aire, un tiron de fotograma (el de crear su cuerpo) no le come el vuelo: se veria aparecer.
		d["t"] = float(d["t"]) + (minf(delta, 1.0 / 30.0) if cria else delta)
		var u: float = clampf(float(d["t"]) / dur, 0.0, 1.0)
		# El paso arranca rapido y frena; el avance va parejo, que es donde caen los golpes.
		var k: float = u if int(d["modo"]) in [Desliz.AVANCE, Desliz.EMBISTE] else 1.0 - (1.0 - u) * (1.0 - u)
		# El cuerpo solo lo mueve quien lo mueve siempre (como el salto); quien lleva la pelea ya lo
		# apunto en _pos al pedirlo.
		if _es_mio(c):
			_colocar(c, cuerpo, Vector2(d["desde"]).lerp(Vector2(d["hasta"]), k))
		# POR EL AIRE: el dibujo sube y baja (en todas las pantallas); los pies siguen por el suelo.
		var arco: float = float(d.get("arco", 0.0))
		var sp = cuerpo.get("_sprite")
		if arco > 0.0 and sp is Node2D and d.has("sp0"):
			(sp as Node2D).position = Vector2(d["sp0"]) - Vector2(0.0, sin(PI * u) * arco)
		if u >= 1.0:
			_deslices.erase(d)
			# LA CRIA SE LEVANTA AL CAER (09/10): el escupitajo del Rey es solo dibujo y no tiene impacto, asi que la
			# cria se quedaba de charco hasta T_NACER_MAX.
			# (En el espejo no hay _por_nacer: se levanta igual, al caer.)
			if cria:
				_cria_cae(c)
				if _por_nacer.has(c) or _pantalla._espejo:
					_nacer_cria(c)
			if _es_mio(c) and _quien == c and _fase == Fase.MOVIENDO:
				_inicio = cuerpo.global_position


# ------------------------------------------------------------
#  EL GESTO DEL CUERPO en el mapa (24/09)
# ------------------------------------------------------------
# Cuando la pelea avisa de que uno de los tuyos hace su gesto (CombatFX.gesto_iniciado), lo hace SU
# CUERPO DEL MAPA, mirando hacia donde golpea (su _facing: apuntando ya se giro hacia el raton). La
# animacion la dice el estilo de la habilidad (CombatFX.ANIM_CUERPO_MAPA); sin ella, el golpe de su
# arma. Al acabar vuelve a la guardia (o a la pose de carga, si esta cargando).
# El MOLINETE no es una animacion sino un GIRO: la pose de espada extendida pasando por las ocho
# direcciones, dos vueltas en el sentido de las agujas como su estela (BarridoAire.GIRO).
const T_VUELTA_MOLINETE := 0.2    # = BarridoAire.T_ENTRE: una vuelta por golpe
# Los gestos que se REPITEN en cada golpe, y su version con la mano izquierda (dos dagas).
const _GESTOS_QUE_DEFIENDEN := ["defensa", "voto_larga", "golpe_escudo", "embestida_escudo", "provoca_escudo",
	"amparo_escudo", "rodela_escudo"]
const _REPITE_POR_GOLPE := {"tajo_daga": "tajo_daga_izq", "punalada_daga": "punalada_daga_izq",
	# El estoque (una mano siempre): la finta y el pinchazo de la Danza, uno por golpe.
	"finta_estoque": "finta_estoque", "pinchazo_estoque": "pinchazo_estoque",
	# (26/11) y sus estocadas: la Estocada doble del arbol (Estocada penetrante, Avance cubierto) pincha dos veces.
	"estocada_honda": "estocada_honda", "estocada_estoque": "estocada_estoque",
	# Las puñaladas de tras la bomba (CombatFX las avisa ya con su nombre: ANIM_SIGUIENTE_MAPA).
	"tajo_daga_solo": "tajo_daga_solo",
	# La espada corta (25/09): con una, siempre la derecha; con dos, alternando (MunecoJugador los cambia
	# por los de las dos espadas).
	"tajo_espada": "tajo_espada_izq", "reves_espada": "reves_espada_izq", "barrido_espada": "barrido_espada_izq", "tajo_bajo_espada": "tajo_bajo_espada_izq", "tajo_paso_espada": "tajo_paso_espada_izq",
	# La maza (26/09): igual que la espada corta. El Demoledor con dos NO: es un gesto de las dos manos a la vez.
	"mazazo_maza": "mazazo_maza_izq", "rompe_maza": "rompe_maza_izq", "culatazo_maza": "culatazo_maza_izq",
	# La Andanada de la ballesta (03/10): un disparo por virote.
	"andanada_ballesta": "andanada_ballesta"}
var _mano_izq_toca: Dictionary = {}   # cuerpo -> el siguiente tajo lo da la izquierda
var _gestos_mapa: Dictionary = {}   # cuerpo -> {t, dur, anim, d0, m}

# 'mano': la del golpe (0 derecha, 1 izquierda; -1 = no se sabe y se alterna como antes).
func gesto_en_mapa(c: Combatant, anim: String, dur: float, mano: int = -1) -> bool:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return false
	var m = cuerpo.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return false
	if cuerpo.has_meta(MARCA_CAIDO):
		return true   # en el suelo no se gesticula (true: que nadie le busque otro gesto)
	if anim == "":
		anim = _pantalla.figuras._anim_golpe_de(c)
	var en_curso: String = String(_gestos_mapa[cuerpo]["anim"]) if _gestos_mapa.has(cuerpo) else ""
	# LA DAGA REPITE SU GESTO EN CADA GOLPE (24/09, lo pidio el jefe: "no ataca una vez por puñalada").
	# Con dos dagas, alternando de mano. Y la bomba de Desaparecer: tras tirarla, cada aviso es una
	# puñalada a una mano (su otra daga sigue envainada).
	if anim == "lanzar_humo" and en_curso in ["lanzar_humo", "tajo_daga_solo"]:
		anim = "tajo_daga_solo"
	elif _REPITE_POR_GOLPE.has(anim):
		if (m as MunecoJugador).lleva_arma_izq():
			# LA MANO DE VERDAD (la del golpe que resolvio la pelea): con daga + espada corta cada golpe sale
			# con el arma que pega. Solo si no se sabe, alternando.
			var izq: bool = mano == 1 if mano >= 0 else bool(_mano_izq_toca.get(cuerpo, false))
			_mano_izq_toca[cuerpo] = not izq
			if izq:
				anim = String(_REPITE_POR_GOLPE[anim])
	# UN GESTO POR ACCION para el resto: la pelea vuelve a avisar en cada impacto (uno por golpe y
	# victima), y con su animacion entera ya cubriendo todos los golpes, reiniciarla la cortaba a medias.
	elif en_curso == anim:
		return true
	var d: int = SpriteLienzo.dir8(_mirada_de(cuerpo))
	var escala: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	(m as MunecoJugador).velocidad = escala
	# EN GUARDIA: ponerse en guardia la enciende (su quieta pasa a ser la defensiva) y dura hasta su
	# siguiente turno (la apaga empezar_turno; sus contraataques no). Sale del gesto, que ven todas las maquinas.
	if anim == "ponerse_en_guardia":
		(m as MunecoJugador).guardia_defensiva = true
	# Y el DEFENDER, igual: se queda en su postura de defensa hasta su turno. Tambien las que te dejan EN GUARDIA
	# (bloqueo_turnos: el Voto, los golpes de escudo, la Embestida, la Provocacion, el Muro, la rodela).
	if anim in _GESTOS_QUE_DEFIENDEN:
		(m as MunecoJugador).postura_defensa = true
	# Los que se repiten por golpe, DESDE EL PRINCIPIO cada vez (con una sola mano se llaman igual en todos los golpes).
	if _REPITE_POR_GOLPE.values().has(anim) or _REPITE_POR_GOLPE.has(anim):
		(m as MunecoJugador).reanimar("%s_%d" % [anim, d])
	else:
		(m as MunecoJugador).animar("%s_%d" % [anim, d])
	cuerpo.set_meta(MARCA_GESTO, true)   # que su propio _physics_process (jugador remoto) no se lo pise
	_gestos_mapa[cuerpo] = {"t": 0.0, "dur": maxf(dur, 0.3), "anim": anim, "d0": d, "m": m,
		"escala": escala}
	return true


# ------------------------------------------------------------
#  EL GESTO DE UN ENEMIGO en el mapa (28/09, los slimes)
# ------------------------------------------------------------
# Lo mismo para los bichos: la animacion que pide la habilidad (AbilityData.fx_anim: 'inflar', 'escupir'...)
# o su embestida, EN SU CUERPO DEL MAPA y hacia donde mira (antes solo se animaba la tarjeta, que en el mapa
# esta escondida). 'encaje' = le acaban de pegar: sacudida, que nunca pisa un gesto suyo. Mientras dura, el
# cuerpo lleva la marca 'gesto_pelea' y su _actualizar_animacion no le cambia la animacion (en red, la copia
# del bicho la recalcula al verse mover).
# EN CADENA ('pide' = "hinchado>aplaston>deshincharse", ver AbilityData.fx_anim): la primera dura 'dur' y las
# demas salen detras a su ritmo. 'sostener' = la ultima se queda en bucle hasta que otro gesto la pise (la
# pose de CARGA: ver _tick_cargas_bicho). 'dur' <= 0 = a su ritmo.
var _gestos_bicho: Dictionary = {}   # cuerpo -> {t, dur, encaje, cola, sostener}
# LAS QUE NO SE AJUSTAN AL GOLPE: el gesto dura lo que va del arranque al ultimo golpe mas un pelin, y estas tienen su
# propio reloj. La rodada del escarabajo cruza la linea en InsectoAire.T_RODADA (los golpes le van llegando por el
# camino) y luego se desenrosca; el Caparazon se aplasta a 0,44 s, que es cuando sale el reflejo.
const _CARGA_UNA_VEZ := ["aullido"]
const _GESTO_A_SU_RITMO :=["rodar", "caparazon", "arremeter", "embestir", "pasada"]
# LAS EMBESTIDAS CON SU HOJA EN TRES TRAMOS (10/10, el jefe: "primero se agacha que de tiempo a verlo... y luego embiste
# y cuando termina ya se levanta"): hasta que pega, quieto en el primer marco; mientras cruza su linea (Desliz.EMBISTE),
# los marcos de 'bucle' en bucle; al llegar, de 'levanta' al final a su ritmo. La hoja de la Cornada ya los trae: 0-1
# a cuatro patas con los cuernos al frente, 2-7 se levanta y saca el hacha (el jefe: "la animacion de levantarse existe").
const _EMBESTIDA_MARCOS := {"mino_cornada": {"bucle": [0, 1], "levanta": 2}}

func gesto_bicho_en_mapa(c: Combatant, pide: StringName, dur: float, encaje: bool = false,
		sostener: bool = false) -> void:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or not c.is_alive():
		return
	if encaje and _gestos_bicho.has(cuerpo) and not bool(_gestos_bicho[cuerpo]["encaje"]):
		return
	var partes: PackedStringArray = String(pide).split(">", false)
	var base: String = "encaje" if encaje else _base_de_gesto(cuerpo, partes)
	# (20/11, el jefe: "aulla dos veces el lunar para tirar la luna") SOLTAR LO QUE YA HIZO AL CARGAR: si su pose de carga es
	# esta misma animacion (el aullido de la Caida), al soltar no la repite: deja la pose y lo que se ve es lo que suelta.
	if not encaje and not sostener and _gestos_bicho.has(cuerpo):
		var g0: Dictionary = _gestos_bicho[cuerpo]
		if bool(g0["sostener"]) and String(g0.get("carga", "")) == base:
			_gestos_bicho.erase(cuerpo)
			_soltar_gesto_bicho(cuerpo)
			return
	# LOS QUE ALTERNAN DE BRAZO (30/09, la segadora): si tiene 'basico_der', un basico con cada brazo. El lado se queda
	# apuntado en el cuerpo para que el efecto salga de esa mano (_on_dibujo_mapa, INSECTO_TAJO).
	if base == "basico" and _tiene_anim_bicho(cuerpo, "basico_der"):
		var der: bool = float(cuerpo.get_meta("lado_basico", 1.0)) < 0.0
		cuerpo.set_meta("lado_basico", 1.0 if der else -1.0)
		if der:
			base = "basico_der"
	# LA EMBESTIDA con su hoja en tramos (_EMBESTIDA_MARCOS): la lleva _tick_gestos_bicho marco a marco.
	var emb: Dictionary = {} if encaje else _embestida_en_curso(c)
	if not emb.is_empty() and _EMBESTIDA_MARCOS.has(base) and _gesto_embestida(c, cuerpo, base, emb, partes, sostener):
		return
	# Las que van A SU RITMO digan lo que digan los golpes (_GESTO_A_SU_RITMO). Salvo embistiendo: entonces su gesto
	# dura lo que tarda en cruzar (CombatFX.alargar_embestida).
	# (20/11) Y TODOS LOS DEMAS TAMBIEN: el golpe espera a la hoja (CombatFX._hoja_del_cuerpo), asi que la hoja ya no se
	# aprieta al hueco del gesto. Solo el encaje (la sacudida del que recibe) se ajusta a lo suyo.
	if not encaje and emb.is_empty():
		dur = -1.0
	var natural: float = _poner_anim_bicho(cuerpo, base, dur, not encaje)
	if natural < 0.0:
		return
	cuerpo.set_meta("gesto_pelea", true)
	_gestos_bicho[cuerpo] = {"t": 0.0, "dur": maxf(dur if dur > 0.0 else natural / _ritmo_cuerpo(), 0.2), "encaje": encaje,
		"cola": partes.slice(1) if not encaje else PackedStringArray(), "sostener": sostener,
		"carga": base if sostener else ""}
	if not encaje and _pixel != null:
		_pixel.al_gesto(c, cuerpo, base, float(_gestos_bicho[cuerpo]["dur"]))


# Su embestida pendiente o en curso (el desliz EMBISTE que acaba de pedir, aqui o leido por red), o {}.
func _embestida_en_curso(c: Combatant) -> Dictionary:
	for d in _deslices:
		if d["c"] == c and int(d["modo"]) == Desliz.EMBISTE:
			return d
	return {}


# Arranca la embestida en tres tramos (ver _EMBESTIDA_MARCOS). false = no tiene la hoja (hace la de siempre).
func _gesto_embestida(c: Combatant, cuerpo: Node2D, base: String, emb: Dictionary, partes: PackedStringArray,
		sostener: bool) -> bool:
	if _poner_anim_bicho(cuerpo, base, -1.0, false) < 0.0:
		return false
	var sp: AnimatedSprite2D = cuerpo.get("_sprite")
	var escala: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	var fps: float = maxf(sp.sprite_frames.get_animation_speed(sp.animation), 0.1) * maxf(escala, 0.05)
	var n: int = sp.sprite_frames.get_frame_count(sp.animation)
	var m: Dictionary = _EMBESTIDA_MARCOS[base]
	var imp: float = _pantalla._fx.t_al_impacto(_pantalla._bloque_de(c)) if _pantalla._fx != null else 0.0
	var cruza: float = _dur_desliz(emb)
	var levanta: float = float(n - int(m["levanta"])) / fps
	sp.speed_scale = 0.0
	sp.frame = int(m["bucle"][0])
	cuerpo.set_meta("gesto_pelea", true)
	_gestos_bicho[cuerpo] = {"t": 0.0, "dur": maxf(imp, 0.0) + cruza + levanta, "encaje": false,
		"cola": partes.slice(1), "sostener": sostener,
		"marcos": {"imp": maxf(imp, 0.0), "cruza": cruza, "fps": fps, "n": n, "bucle": m["bucle"],
			"levanta": int(m["levanta"])}}
	return true


# El marco de la embestida en tramos a los 't' segundos de su gesto.
func _marco_embestida(sp: AnimatedSprite2D, m: Dictionary, t: float) -> void:
	var a: int = int(m["bucle"][0])
	var b: int = int(m["bucle"][1])
	var fps: float = float(m["fps"])
	var f: int = a
	if t >= float(m["imp"]) + float(m["cruza"]):
		f = mini(int(m["levanta"]) + int((t - float(m["imp"]) - float(m["cruza"])) * fps), int(m["n"]) - 1)
	elif t >= float(m["imp"]):
		f = a + int((t - float(m["imp"])) * fps) % (b - a + 1)
	sp.speed_scale = 0.0
	if sp.frame != f:
		sp.frame = f


# LA ANIMACION CON QUE HARA 'pide' (partida por '>': la primera). Sin animacion pedida (el ataque basico): la 'basico' del
# bicho si la tiene (29/09, el cabezazo de la rata); si no, _poner_anim_bicho cae a su embestida de siempre.
# UN NOMBRE QUE SOLO DICE SU TIEMPO (30/09, EnemyData.anim_basico, "golpe_6_8"...): si el sprite no tiene esa animacion, hace
# la de siempre -- su 'basico' (y la alternancia de brazos) o su embestida --; su tiempo de golpe es el de ese nombre
# (CombatFX.IMPACTO_ANIM_MAPA).
func _base_de_gesto(cuerpo: Node2D, partes: PackedStringArray) -> String:
	var base: String = partes[0] if not partes.is_empty() else "basico"
	if base != "basico" and not _tiene_anim_bicho(cuerpo, base) and not _tiene_anim_bicho(cuerpo, base + "_0"):
		base = "basico"
	return base


# A QUE RITMO VA EL CUERPO: a sus fps a velocidad normal, y al doble a x2 (la pelea corre a escala_tiempo, que a velocidad
# normal es RITMO_BASE).
func _ritmo_cuerpo() -> float:
	var esc: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else CombatFX.RITMO_BASE
	return maxf(esc / CombatFX.RITMO_BASE, 0.05)


# PARA CombatFX.hoja_cuerpo (20/11, "que el golpe llegue con la animacion"): de la hoja con que el bicho de 'b' hara 'pide',
# CUANDO TOCA y CUANTO DURA (segundos de la hoja, a sus fps). -1 si no es un bicho con cuerpo y hoja, o si embiste (esa la
# lleva su desliz en tramos). Cuando toca:
#   - si su nombre tiene tiempo apuntado (CombatFX.IMPACTO_ANIM_MAPA), ese;
#   - si no tiene la animacion y cae a su EMBESTIDA, al 0,55 de ella (los generadores la descargan ahi: slime, miconido...);
#   - si la tiene sin tiempo apuntado, CombatFX.T_ANIM_ADELANTO (a lo que se dibujaron los basicos: "muerde a 0,16").
const TOCA_EMBESTIDA := 0.55

func hoja_de_gesto(b: Dictionary, pide: String) -> Vector2:
	var nada := Vector2(-1.0, -1.0)
	var c: Combatant = _de_bloque(b)
	if c == null or not _pantalla._enemies.has(c) or not _embestida_en_curso(c).is_empty():
		return nada
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return nada
	var sp = cuerpo.get("_sprite")
	if not (sp is AnimatedSprite2D) or (sp as AnimatedSprite2D).sprite_frames == null:
		return nada
	var frames: SpriteFrames = (sp as AnimatedSprite2D).sprite_frames
	var partes: PackedStringArray = pide.split(">", false)
	var base: String = _base_de_gesto(cuerpo, partes)
	if base in _GESTO_A_SU_RITMO:
		return nada
	var anim: StringName = &""
	var de_embestida: bool = false
	for nombre in [base, "embestida"]:
		for d in 8:
			if frames.has_animation(StringName("%s_%d" % [nombre, d])):
				anim = StringName("%s_%d" % [nombre, d])
				break
		if anim != &"":
			de_embestida = nombre == "embestida"
			break
	if anim == &"":
		return nada
	var natural: float = float(frames.get_frame_count(anim)) / maxf(frames.get_animation_speed(anim), 0.1)
	var primera: String = partes[0] if not partes.is_empty() else ""
	var toca: float = CombatFX.T_ANIM_ADELANTO
	if CombatFX.IMPACTO_ANIM_MAPA.has(primera):
		toca = float(CombatFX.IMPACTO_ANIM_MAPA[primera])
	elif de_embestida:
		toca = natural * TOCA_EMBESTIDA
	return Vector2(minf(toca, natural), natural)


func _tiene_anim_bicho(cuerpo: Node2D, base: String) -> bool:
	var sp = cuerpo.get("_sprite")
	return sp is AnimatedSprite2D and (sp as AnimatedSprite2D).sprite_frames != null \
		and (sp as AnimatedSprite2D).sprite_frames.has_animation(StringName("%s_0" % base))


# Pone la animacion 'base' hacia donde mira, ajustada a 'dur' (<= 0: a su ritmo). Devuelve lo que dura a su
# ritmo, o -1 si no la tiene. 'o_embestida' = si no la tiene, su embestida.
func _poner_anim_bicho(cuerpo: Node2D, base: String, dur: float, o_embestida: bool) -> float:
	var sp = cuerpo.get("_sprite")
	if not (sp is AnimatedSprite2D) or (sp as AnimatedSprite2D).sprite_frames == null:
		return -1.0
	var frames: SpriteFrames = (sp as AnimatedSprite2D).sprite_frames
	var d: int = SpriteLienzo.dir8(_mirada_de(cuerpo))
	var anim := StringName("%s_%d" % [base, d])
	# Las que solo tienen la direccion 0 valen igual: un slime es una bola.
	if not frames.has_animation(anim):
		anim = StringName("%s_0" % base)
	if not frames.has_animation(anim) and o_embestida:
		anim = StringName("embestida_%d" % d)
	if not frames.has_animation(anim):
		return -1.0
	var fps: float = maxf(frames.get_animation_speed(anim), 0.1)
	var natural: float = float(frames.get_frame_count(anim)) / fps
	(sp as AnimatedSprite2D).speed_scale = clampf(natural / dur, 0.25, 6.0) if dur > 0.0 else _ritmo_cuerpo()
	(sp as AnimatedSprite2D).play(anim)
	(sp as AnimatedSprite2D).frame = 0
	if cuerpo.get("_anim_actual") != null:
		cuerpo.set("_anim_actual", String(anim))
	return natural


func _tick_gestos_bicho(delta: float) -> void:
	_tick_cargas_bicho(delta)
	_tick_volcadas()
	_tick_vis_enrosque()
	_tick_crias(delta)
	for cuerpo in _gestos_bicho.keys():
		if not is_instance_valid(cuerpo):
			_gestos_bicho.erase(cuerpo)
			continue
		var g: Dictionary = _gestos_bicho[cuerpo]
		g["t"] = float(g["t"]) + delta
		if g.has("marcos") and cuerpo.get("_sprite") is AnimatedSprite2D:
			_marco_embestida(cuerpo.get("_sprite"), g["marcos"], float(g["t"]))
		if float(g["t"]) < float(g["dur"]):
			continue
		# La siguiente de la cadena, a su ritmo.
		var cola: PackedStringArray = g["cola"]
		if not cola.is_empty():
			var natural: float = _poner_anim_bicho(cuerpo, cola[0], -1.0, false)
			g["cola"] = cola.slice(1)
			g["t"] = 0.0
			g["dur"] = maxf(natural, 0.05)   # si no la tiene, pasa a la siguiente
			continue
		# LA POSE DE CARGA se queda: si la animacion no es de bucle (la ignicion), vuelve a empezar. Salvo las que se hacen
		# UNA VEZ (_CARGA_UNA_VEZ, el aullido: aullar sin parar hasta su turno parecia un bucle): despues, quieto esperando.
		if bool(g["sostener"]):
			var sp = cuerpo.get("_sprite")
			if String(g.get("carga", "")) in _CARGA_UNA_VEZ:
				if sp is AnimatedSprite2D and not (sp as AnimatedSprite2D).is_playing():
					_poner_anim_bicho(cuerpo, "idle", -1.0, false)
				continue
			if sp is AnimatedSprite2D and not (sp as AnimatedSprite2D).is_playing():
				(sp as AnimatedSprite2D).play()
				(sp as AnimatedSprite2D).frame = 0
			continue
		_gestos_bicho.erase(cuerpo)
		_soltar_gesto_bicho(cuerpo)


# ------------------------------------------------------------
#  LAS CRIAS DEL BROTE (28/09): nacen con cuerpo, ENTRE EL REY Y LOS TUYOS (decision del usuario: son su
#  escudo). Quien lleva la pelea elige el sitio y se lo pide a Game (que lo crea, o se lo pide al dueño del
#  piso). Hasta que le cae encima la gota del Rey es un CHARCO quieto (el primer marco de 'nacer'); con la
#  gota se levanta y se hace slime. En las demas pantallas se levanta igual: un golpe de enemigo a enemigo
#  solo puede ser esto.
# ------------------------------------------------------------
const SEPARA_CRIA := 30.0
const T_NACER_MAX := 1.5              # si la gota no llega (o llego antes que su cuerpo), nace igual
var _por_nacer: Dictionary = {}       # Combatant -> segundos esperando la gota
var _sitios_cria: Array = []          # [[pos, t_msec]]: los ya pedidos, cuyo cuerpo aun puede no estar

# LAS CRIAS LANZADAS (09/10, el 14 del playtest 08/10: las del slime brotado salian invisibles o pegadas). Nacen en
# 'origen' (los pies de quien las suelta: el brotado que se divide, guardados ANTES de que su hueco cambie de dueño) y
# salen VOLANDO EN ARCO hasta 'hasta' (cria_con_cuerpo); al caer se levantan ('nacer'). No pregunta por el cuerpo del
# que las suelta: el brotado ya esta muerto y fuera de la lista (por eso antes no salia cuerpo y la cria era invisible).
const T_VUELO_CRIA := 0.45
const ALTO_VUELO_CRIA := 30.0
var _vuelo_cria: Dictionary = {}   # slot -> destino

# 'con_gota' = quien la lanza manda tambien su CombatFX.Estilo.CRIA_LANZADA (el Rey): se levanta con ese impacto, al caer,
# en todas las maquinas. Sin el (el brotado, que ya esta muerto), por tiempo: al acabar el vuelo.
# 'col' = el color de la bola de baba (el de quien la lanza; sin el, el del Rey cuando la escupe).
# 'de_grieta' (31/10, la Llamada del rey rata): no vuela ninguna bola; la rata espera escondida en la grieta y, al
# abrirse (su REY_LLAMADA), salta fuera ella misma, a la vista (T_SALTO_GRIETA, ALTO_GRIETA). Viaja como golpes = 2.
func lanzar_cria(cria: Combatant, data: EnemyData, origen: Vector2, hasta: Vector2, con_gota: bool = false,
		col: Color = Color(0, 0, 0, 0), de_grieta: bool = false, mutacion: StringName = &"") -> void:
	if _pantalla._espejo:
		return
	var slot: int = _pantalla._enemies.find(cria)
	if slot < 0:
		return
	_sitios_cria.append([hasta, Time.get_ticks_msec()])
	_vuelo_cria[slot] = [hasta, con_gota, col, de_grieta]
	# EL VUELO VIAJA YA (13/10, C3 del playtest 11/10), en el paquete de ESTA accion, delante del escupitajo del Rey.
	# Antes salia al ponerle cuerpo (cria_con_cuerpo), y en red el cuerpo lo crea el dueño del piso, que es otro
	# proceso: llegaba tras un viaje de ida y vuelta, con la accion ya enviada, y se iba en el paquete de la SIGUIENTE.
	# En el espejo la cria salia formada y andando y "caia" turnos despues; la del Rey se quedaba esperando un
	# escupitajo que ya habia pasado, escondida para siempre.
	if de_grieta:
		_pantalla.espejo._apuntar_desliz_red(cria, hasta, Desliz.CRIA, 2, T_SALTO_GRIETA, ALTO_GRIETA)
	else:
		_pantalla.espejo._apuntar_desliz_red(cria, hasta, Desliz.CRIA, 1 if con_gota else 0, T_VUELO_CRIA, ALTO_VUELO_CRIA)
	Game.en_pelea.dar_cuerpo_a_cria(slot, data, origen, 0.2, _pantalla.pelea, mutacion)


# LA GRIETA DE LA LLAMADA (31/10, los mutantes del rey rata): junto al rey, hacia los tuyos, a GRIETA_LEJOS px de su
# borde (en abanico si no cabe una rata); las ratas saltan de ahi a GRIETA_SALTO px (sitio_salida_grieta), cada una a
# un lado. T_SALTO_GRIETA y ALTO_GRIETA, su salto; la grieta (ReyRataAire.agujero) se dibuja en todas las pantallas.
const GRIETA_LEJOS := 14.0
const GRIETA_SALTO := 22.0
const T_SALTO_GRIETA := 0.3
const ALTO_GRIETA := 12.0
var _grietas_vistas: Array = []   # [[pos, msec]]: una grieta por Llamada aunque salgan dos

func sitio_grieta(rey: Combatant, data: EnemyData) -> Vector2:
	var hacia := Vector2.DOWN
	var pr: Vector2 = pies_de(rey)
	var d_mejor: float = INF
	for al in _pantalla._aliados:
		if al.is_alive() and cuerpo_de(al) != null and pies_de(al).distance_to(pr) < d_mejor:
			d_mejor = pies_de(al).distance_to(pr)
			hacia = pies_de(al) - pr
	if hacia.length_squared() < 0.01:
		hacia = Vector2.DOWN
	var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	for giro in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, PI]:
		var p: Vector2 = _a_hueco(bulto_de(rey), cc, hacia.normalized().rotated(float(giro)), GRIETA_LEJOS)
		if cabe_cria(p, data):
			return p
	return pr + hacia.normalized() * (radio_pisa(rey) + GRIETA_LEJOS)


func sitio_salida_grieta(hoyo: Vector2, data: EnemyData, k: int) -> Vector2:
	var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	var caja := Rect2(hoyo - Vector2(4.0, 4.0), Vector2(8.0, 8.0))
	var base: float = 0.6 + float(k) * 2.4
	for giro in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, PI]:
		var p: Vector2 = _a_hueco(caja, cc, Vector2.RIGHT.rotated(base + float(giro)), GRIETA_SALTO)
		if cabe_cria(p, data):
			return p
	return hoyo


# La rata 'c' de la Llamada: se abre su grieta (donde espera su cuerpo; si aun no lo tiene, en su sitio de llegada) y
# salta cuando la grieta ya esta abierta. Una sola grieta aunque salgan dos.
func _salir_de_grieta(c: Combatant, semilla: int) -> void:
	var d_c: Dictionary = {}
	for d in _deslices:
		if d["c"] == c and bool(d.get("cria", false)) and int(d["golpes"]) == 2 and float(d["t"]) < 0.0:
			d_c = d
	var cuerpo: Node2D = cuerpo_de(c)
	var hoyo: Vector2 = cuerpo.global_position if cuerpo != null else Vector2(d_c.get("hasta", pos_de(c)))
	var ahora: int = Time.get_ticks_msec()
	var ya: bool = false
	for g in _grietas_vistas.duplicate():
		if ahora - int(g[1]) > 2500:
			_grietas_vistas.erase(g)
		elif Vector2(g[0]).distance_to(hoyo) < 16.0:
			ya = true
	var arena: ArenaCombate = _arena()
	if not ya and arena != null:
		_grietas_vistas.append([hoyo, ahora])
		ReyRataAire.agujero(arena, hoyo, ReyRataAire.Version.GRIETA, semilla)
	if not d_c.is_empty():
		d_c["espera"] = 0.0
		d_c["tope"] = ReyRataAire.t_abierto()


# ¿Cabe una cria de 'data' con su nodo en 'p'? Su caja MARCADA (EnemyData.cuerpo) sobre suelo pisable, dentro de la
# arena, sin meterse en ningun cuerpo vivo (por sus cajas) ni en los sitios ya pedidos para otras crias.
func cabe_cria(p: Vector2, data: EnemyData, holgura: float = 4.0) -> bool:
	if not _en_arena(p):
		return false
	var caja: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	caja.position += p
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso != null and piso.has_method("_pisable_px"):
		for esquina in [caja.position, Vector2(caja.end.x, caja.position.y), Vector2(caja.position.x, caja.end.y), caja.end]:
			if not piso._pisable_px(esquina):
				return false
	for grupo in [_pantalla._enemies, _pantalla._aliados]:
		for c in grupo:
			var otro: Node2D = cuerpo_de(c)
			if (c as Combatant).is_alive() and otro != null:
				var co: Rect2 = Cuerpos.caja_de(otro)
				co.position += pos_de(c) - otro.global_position
				if Cuerpos.hueco_entre(caja, co) < holgura:
					return false
	var ahora: int = Time.get_ticks_msec()
	for sc in _sitios_cria:
		if ahora - int(sc[1]) <= 4000 and (sc[0] as Vector2).distance_to(p) < SEPARA_CRIA:
			return false
	return true


# EL SITIO DE UNA CRIA DEL REY (09/10, el 16 del playtest 08/10; lo eligio el: "detras de los jugadores, para
# acorralarlos"): DETRAS del de los tuyos mas cercano al Rey, a 40-70 px del borde de su cuerpo en la linea Rey -> el,
# abriendose en abanico a los lados; si no cabe, alrededor de el; y si tampoco, junto al BORDE del Rey (nunca dentro).
const ACORRALA_MIN := 40.0
const ACORRALA_MAX := 70.0

func sitio_cria_acorrala(rey: Combatant, data: EnemyData) -> Vector2:
	var pr: Vector2 = pies_de(rey)
	var mejor: Combatant = null
	for al in _pantalla._aliados:
		if al.is_alive() and cuerpo_de(al) != null and (mejor == null or pies_de(al).distance_to(pr) < pies_de(mejor).distance_to(pr)):
			mejor = al
	if mejor != null:
		var caja: Rect2 = bulto_de(mejor)
		var dir: Vector2 = pies_de(mejor) - pr
		if dir.length_squared() < 0.01:
			dir = Vector2.DOWN
		dir = dir.normalized()
		var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
		for giros in [[0.0, 0.4, -0.4, 0.8, -0.8], [1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.5, -2.5, PI]]:
			for lejos in [(ACORRALA_MIN + ACORRALA_MAX) * 0.5, ACORRALA_MIN, ACORRALA_MAX]:
				for giro in giros:
					var p: Vector2 = _a_hueco(caja, cc, dir.rotated(float(giro)), float(lejos))
					if cabe_cria(p, data):
						return p
	var hacia: Vector2 = (pies_de(mejor) - pr) if mejor != null else Vector2.DOWN
	return sitio_cria_lanzada(bulto_de(rey), data, hacia)


# EL SITIO DE UNA CRIA DEL BROTADO: a 50-80 px del BORDE de su cuerpo ('caja', en el mundo), hacia 'dir' (abriendose en
# abanico si no cabe) y, si no hay nada, mas lejos. 'lado' (+1/-1) = a que lado: las dos salen a lados opuestos.
const CRIA_LEJOS_MIN := 50.0
const CRIA_LEJOS_MAX := 80.0

func sitio_cria_lanzada(caja: Rect2, data: EnemyData, dir: Vector2) -> Vector2:
	var c: Vector2 = caja.get_center()
	var d0: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	for lejos in [CRIA_LEJOS_MIN + 10.0, CRIA_LEJOS_MAX, CRIA_LEJOS_MIN, CRIA_LEJOS_MAX + 30.0]:
		for giro in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
			var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
			var p: Vector2 = _a_hueco(caja, cc, d0.rotated(float(giro)), float(lejos))
			if cabe_cria(p, data):
				return p
	return c + d0 * (maxf(caja.size.x, caja.size.y) * 0.5 + CRIA_LEJOS_MIN)


# EL SITIO A 'lejos' PX DEL BORDE de 'caja' (en el mundo) hacia 'd', para una cria cuya caja respecto a su nodo es 'cc'.
# Medido COMO LO MIDE EL JUEGO, de rectangulo a rectangulo (Cuerpos.hueco_entre: el mayor de los huecos por ejes), no con
# una elipse: en diagonal la elipse se quedaba corta y "a 50 px" salian 35 (09/10, prueba_pasivas_mut). Se arranca de la
# elipse y se corrige hasta clavarlo.
func _a_hueco(caja: Rect2, cc: Rect2, d: Vector2, lejos: float) -> Vector2:
	var a: float = caja.size.x * 0.5
	var b: float = caja.size.y * 0.5
	var borde: float = sqrt(a * d.x * a * d.x + b * d.y * b * d.y)
	var su: float = sqrt(cc.size.x * 0.5 * d.x * cc.size.x * 0.5 * d.x + cc.size.y * 0.5 * d.y * cc.size.y * 0.5 * d.y)
	var p: Vector2 = caja.get_center() + d * (borde + lejos + su) - cc.get_center()
	# Andando por 'd', el hueco por ejes crece al ritmo del eje que manda: max(|dx|, |dy|) por px.
	var paso: float = maxf(maxf(absf(d.x), absf(d.y)), 0.1)
	for _i in 4:
		var h: float = Cuerpos.hueco_entre(Rect2(cc.position + p, cc.size), caja)
		if absf(h - lejos) < 0.5:
			break
		p += d * (lejos - h) / paso
	return p


# Game le acaba de poner cuerpo (el suyo, o el espejo que llego por red): charco quieto hasta la gota.
func cria_con_cuerpo(slot: int) -> void:
	if slot < 0 or slot >= _pantalla._enemies.size():
		return
	var c: Combatant = _pantalla._enemies[slot]
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return
	# LANZADA (ver lanzar_cria): sale volando en arco hasta su sitio y se levanta justo al caer.
	var vuela: bool = _vuelo_cria.has(slot)
	var con_gota: bool = false
	if vuela:
		var hasta: Vector2 = _vuelo_cria[slot][0]
		con_gota = bool(_vuelo_cria[slot][1])
		var col_bola: Color = _vuelo_cria[slot][2]
		var de_grieta: bool = (_vuelo_cria[slot] as Array).size() > 3 and bool(_vuelo_cria[slot][3])
		_vuelo_cria.erase(slot)
		_pos[c] = cuerpo.global_position
		# LA DEL REY ESPERA A QUE LA ESCUPA (09/10, su prueba de la 16: "estaban dentro del Rey y de repente aparecieron
		# detras mio, como un teletransporte"). Salia volando al nacer, antes del gesto del Rey, y el tiron de crear su
		# cuerpo se comia el vuelo. Ahora espera ESCONDIDA dentro de el y sale con su CRIA_LANZADA (_on_dibujo_mapa),
		# volando lo que tarda ese efecto en caer. Lo que vuela es una BOLA DE BABA (SlimeAire.Modo.CRIA), no ella. El
		# desliz CRIA viaja al espejo, que hace lo mismo (anotar_desliz, _tick_deslices).
		if de_grieta:
			pedir_desliz(c, hasta, Desliz.CRIA, 2, T_SALTO_GRIETA, ALTO_GRIETA, false)
		else:
			pedir_desliz(c, hasta, Desliz.CRIA, 1 if con_gota else 0, T_VUELO_CRIA, ALTO_VUELO_CRIA, false)
		_esconder_cria(cuerpo, true)
		# La del brotado, de su color (aqui: el espejo no lo sabe y la pinta del de la cria, que es casi el mismo).
		if not con_gota and col_bola.a > 0.0:
			for d in _deslices:
				if d["c"] == c and bool(d.get("cria", false)):
					d["col"] = col_bola
	var rey_hacia := Vector2.DOWN
	for al in _pantalla._aliados:
		if al.is_alive() and cuerpo_de(al) != null:
			rey_hacia = pos_de(al) - cuerpo.global_position
			break
	_animar(cuerpo, rey_hacia, false)
	if _poner_anim_bicho(cuerpo, "nacer", -1.0, false) < 0.0:
		return
	(cuerpo.get("_sprite") as AnimatedSprite2D).pause()
	(cuerpo.get("_sprite") as AnimatedSprite2D).frame = 0
	cuerpo.set_meta("gesto_pelea", true)
	_gestos_bicho[cuerpo] = {"t": 0.0, "dur": INF, "encaje": false, "cola": PackedStringArray(),
		"sostener": false}
	# La lanzada nace al caer (T_NACER_MAX - lo que vuela); la del Brote, cuando le cae la gota del Rey.
	_por_nacer[c] = maxf(T_NACER_MAX - T_VUELO_CRIA - 0.05, 0.0) if vuela and not con_gota else 0.0


func _nacer_cria(c: Combatant) -> void:
	_por_nacer.erase(c)
	var cu: Node2D = cuerpo_de(c)
	if cu != null and not cu.visible and not _aparece_cria.has(cu):
		var volando: bool = false
		for d in _deslices:
			volando = volando or (d["c"] == c and bool(d.get("cria", false)) and float(d["t"]) >= 0.0)
		if not volando:
			_esconder_cria(cu, false)
	gesto_bicho_en_mapa(c, &"nacer", -1.0)


# ¿Es una cria que aun no se ha formado en el suelo? Escondida, volando, en charco esperando o levantandose ('nacer').
# Lo pregunta su barra de vida (combat_figuras_mapa.seguir), que no sale hasta que esta formada.
func cria_sin_formar(cuerpo: Node2D) -> bool:
	if cuerpo == null or not cuerpo.has_meta("cria_brote"):
		return false
	if not cuerpo.visible:
		return true
	for c in _cria_red.keys():
		if cuerpo_de(c) == cuerpo:
			return true
	for c in _por_nacer.keys():
		if cuerpo_de(c) == cuerpo:
			return true
	for d in _deslices:
		if bool(d.get("cria", false)) and cuerpo_de(d["c"]) == cuerpo:
			return true
	var sp = cuerpo.get("_sprite")
	# Levantandose: su gesto 'nacer' aun no ha acabado (el reloj del gesto, no el sprite, que puede seguir sonando).
	return _gestos_bicho.has(cuerpo) and sp is AnimatedSprite2D \
		and String((sp as AnimatedSprite2D).animation).begins_with("nacer")


# La cria del Rey que esperaba escondida sale volando: 'vuelo' = lo que tarda en caer, en tiempo de la pelea (-1 = el
# suyo, T_VUELO_CRIA); 'desde' y 'col', de donde sale su bola y de que color (los del Rey). Si ya salio, no hace nada.
func _soltar_cria(c: Combatant, vuelo: float, desde: Vector2 = Vector2.INF, col: Color = Color(0, 0, 0, 0)) -> bool:
	for d in _deslices:
		if d["c"] == c and bool(d.get("cria", false)) and float(d["t"]) < 0.0 and float(d["tope"]) > 0.0:
			d["tope"] = 0.0
			if vuelo > 0.0:
				d["dur"] = vuelo
			if desde != Vector2.INF:
				d["desde_bola"] = desde
			if col.a > 0.0:
				d["col"] = col
			return true
	return false


# LA BOLA DE BABA que vuela en vez de la cria (su desliz 'd'): de 'desde' a sus pies de llegada, del color 'col', lo que
# dure su vuelo. La lanza _tick_deslices al arrancar el vuelo, en todas las pantallas.
func _bola_cria(c: Combatant, d: Dictionary, desde: Vector2, col: Color) -> void:
	var arena: ArenaCombate = _arena()
	if arena == null or cuerpo_de(c) == null:
		return
	var caja: Rect2 = bulto_de(c)
	caja.position += Vector2(d["hasta"]) - pos_de(c)
	var dur: float = float(d.get("dur", T_VUELO_CRIA))
	SlimeAire.sobre_cuerpo(arena, SlimeAire.Modo.CRIA, desde, caja, col, int(Vector2(d["hasta"]).x * 13.0) | 1,
		dur if dur > 0.0 else T_VUELO_CRIA, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)


# AL CAER sale de su gel: se enseña transparente y se hace opaca mientras el gel crece y se va (SlimeAire.T_CRECE).
var _aparece_cria: Dictionary = {}   # cuerpo -> segundos

func _cria_cae(c: Combatant) -> void:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null:
		return
	if not cuerpo.visible:
		_esconder_cria(cuerpo, false)
		cuerpo.modulate.a = 0.0
		_aparece_cria[cuerpo] = 0.0


# EN EL ESPEJO, LA CRIA QUE AUN NO TIENE SU VUELO (13/10, C3 del playtest 11/10): el alta llega al momento y su
# cuerpo enseguida (lo crea el dueño del piso), pero el vuelo va en el paquete de la accion, que sale al cerrarla. Hasta
# entonces va escondida; si el vuelo no llegara nunca, sale igual a los T_CRIA_RED.
const T_CRIA_RED := 4.0
const T_ESPERA_GOTA_RED := 6.0
var _cria_red: Dictionary = {}   # Combatant -> segundos esperando su vuelo

func cria_por_llegar(c: Combatant) -> void:
	_cria_red[c] = 0.0
	# YA, no en el proximo _tick_cria_red (etapa 3): con la sala ejecutando, su cuerpo y este aviso llegan casi a la vez,
	# y en ese fotograma la cria se veia formada antes de su vuelo (prueba_town_crias_red).
	var cu: Node2D = cuerpo_de(c)
	if cu != null:
		_esconder_cria(cu, true)


func _tick_cria_red(delta: float) -> void:
	for c in _cria_red.keys():
		_cria_red[c] = float(_cria_red[c]) + delta
		var tiene: bool = false
		for d in _deslices:
			tiene = tiene or (d["c"] == c and bool(d.get("cria", false)))
		var cu: Node2D = cuerpo_de(c)
		if tiene or not c.is_alive() or float(_cria_red[c]) >= T_CRIA_RED:
			_cria_red.erase(c)
			if not tiene and cu != null:
				_esconder_cria(cu, false)
			continue
		if cu != null:
			_esconder_cria(cu, true)


# ESCONDER UNA CRIA es cosa de la pelea, y la NIEBLA no la toca mientras tanto (niebla.gd, OCULTA_PELEA). La niebla pone
# 'visible' a todos los enemigos segun les llega la luz, 15 veces por segundo: sin la marca, la cria escondida asomaba
# un fotograma de cada pocos antes de su vuelo (prueba_town_crias_red, a ratos desde la etapa 3) y, si le pillaba justo
# antes de caer, se saltaba el fundido de aparecer (_cria_cae lo decide por 'visible').
const OCULTA_PELEA := &"oculta_pelea"   # = la de niebla.gd
var _crias_ocultas: Dictionary = {}   # cuerpo -> true

func _esconder_cria(cuerpo: Node2D, si: bool) -> void:
	cuerpo.visible = not si
	if si:
		cuerpo.set_meta(OCULTA_PELEA, true)
		_crias_ocultas[cuerpo] = true
	else:
		cuerpo.remove_meta(OCULTA_PELEA)
		_crias_ocultas.erase(cuerpo)


func _tick_crias(delta: float) -> void:
	_tick_cria_red(delta)
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	for cu in _aparece_cria.keys():
		if not is_instance_valid(cu):
			_aparece_cria.erase(cu)
			continue
		_aparece_cria[cu] = float(_aparece_cria[cu]) + delta
		var k: float = clampf(float(_aparece_cria[cu]) * maxf(ritmo, 0.05) / SlimeAire.T_CRECE, 0.0, 1.0)
		(cu as Node2D).modulate.a = k
		if k >= 1.0:
			_aparece_cria.erase(cu)
	for c in _por_nacer.keys():
		_por_nacer[c] = float(_por_nacer[c]) + delta
		# Si el escupitajo no llega, sale igual a tiempo de caer cuando toca nacer.
		if float(_por_nacer[c]) >= T_NACER_MAX - T_VUELO_CRIA:
			_soltar_cria(c, -1.0)
		if float(_por_nacer[c]) >= T_NACER_MAX or not c.is_alive():
			_nacer_cria(c)


# LOS QUE CAEN A MEDIA PELEA (28/09, decision del usuario): se mueren en su sitio (su 'muerte', hacia donde
# miraban) y se DESVANECEN, para no estorbar. Al acabar la pelea vuelven al suelo como CADAVER para recogerlos:
# Game los mata (morir / marcar_cadaver) y ahi se les devuelve el alfa (quitar_muerto_en_pelea). Lo llama el
# apagado de su tarjeta (combat_altas._apagar_visual), que ya espera al golpe que lo mata y corre en TODAS las
# pantallas, tambien en los espejos.
const T_DESVANECE_MUERTO := 0.6

# LOS TUYOS QUE CAEN (03/10, lo vio el jefe: "los personajes no mueren visualmente, se quedan de pie"): en la
# fila se moria el muñeco de la tarjeta, que en el mapa esta escondido, y el cuerpo de verdad seguia en guardia.
# Ahora cae SU CUERPO, con la 'muerte' del muñeco (la misma de la fila), y se queda en el suelo hasta que acaba
# la pelea (no hay forma de levantarse a media pelea). Nadie le vuelve a poner pose mientras: _animar y
# gesto_en_mapa miran la marca. Al desmontar la pelea se le quita y vuelve a su pose de siempre.
const MARCA_CAIDO := &"caido_en_pelea"
# Los cuerpos tumbados, apuntados al caer: al cerrar la pantalla Game ya ha soltado a los de la pelea y
# cuerpo_de no los encuentra.
var _caidos: Array[Node2D] = []

func caer_en_mapa(c: Combatant) -> void:
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo.has_meta(MARCA_CAIDO):
		return
	var m = cuerpo.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return
	_quitar_gesto(cuerpo)
	_cargas.erase(c)
	cuerpo.set_meta(MARCA_CAIDO, true)
	_caidos.append(cuerpo)
	(m as MunecoJugador).animar("muerte_4")


# TU PERSONAJE FLORECIDO (09/11, CombatPantalla._florecer_personaje): el enemigo 'e' usa el muñeco del caido 'al'. Se
# levanta (fuera la marca de caido) y se queda donde cayo. Al acabar la pelea se olvida: el caido sigue caido.
var _prestados: Dictionary = {}   # Combatant (el florecido, enemigo) -> Combatant (el tuyo caido)

func prestar_cuerpo(e: Combatant, al: Combatant) -> void:
	var cu: Node2D = cuerpo_de(al)
	_prestados[e] = al
	if cu == null:
		return
	if cu.has_meta(MARCA_CAIDO):
		cu.remove_meta(MARCA_CAIDO)
	_caidos.erase(cu)
	_pos[e] = cu.global_position
	var m = cu.get("_muneco")
	if m is MunecoJugador and (m as MunecoJugador).hay_dibujo():
		(m as MunecoJugador).animar(PoseJugador.animacion(_mirada_de(cu), 1, false, false, false, 0))


func devolver_cuerpo(e: Combatant) -> void:
	_prestados.erase(e)


# ¿Usa el muñeco de uno de los tuyos? En quien lleva la pelea, su tabla; en el espejo, su fila del roster (trae 'peer').
func cuerpo_prestado(e: Combatant) -> bool:
	if not _pantalla._espejo:
		return _prestados.has(e)
	var i: int = _pantalla._enemies.find(e)
	var filas: Array = roster_red.get("enemigos", [])
	return i >= 0 and i < filas.size() and (filas[i] as Dictionary).has("peer")


# El muñeco prestado, de pie (en el espejo tambien: alli lo tumbo su caer_en_mapa al caer el tuyo).
func levantar_prestado(e: Combatant) -> void:
	var cu: Node2D = cuerpo_de(e)
	if cu == null or not cu.has_meta(MARCA_CAIDO):
		return
	cu.remove_meta(MARCA_CAIDO)
	_caidos.erase(cu)
	var m = cu.get("_muneco")
	if m is MunecoJugador and (m as MunecoJugador).hay_dibujo():
		(m as MunecoJugador).animar(PoseJugador.animacion(_mirada_de(cu), 1, false, false, false, 0))


# Lo tumbas: el muñeco vuelve a caer, sin desvanecerse como un bicho.
func _caer_prestado(e: Combatant) -> void:
	var cu: Node2D = cuerpo_de(e)
	if cu == null or cu.has_meta(MARCA_CAIDO):
		return
	var m = cu.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return
	_quitar_gesto(cu)
	cu.set_meta(MARCA_CAIDO, true)
	_caidos.append(cu)
	(m as MunecoJugador).animar("muerte_4")


func _levantar_caidos() -> void:
	for cu in _caidos:
		if not is_instance_valid(cu) or not cu.has_meta(MARCA_CAIDO):
			continue
		cu.remove_meta(MARCA_CAIDO)
		var m = cu.get("_muneco")
		if m is MunecoJugador:
			(m as MunecoJugador).animar(PoseJugador.animacion(_mirada_de(cu), 1, false, false, false, 0))
	_caidos.clear()


func morir_en_mapa(c: Combatant) -> void:
	# (09/11) el florecido que era uno de los tuyos no se desvanece como un bicho: su muñeco vuelve a caer.
	if cuerpo_prestado(c):
		_caer_prestado(c)
		return
	var cuerpo: Node2D = cuerpo_de(c)
	if cuerpo == null or cuerpo.has_meta("muerto_en_pelea"):
		return
	_gestos_bicho.erase(cuerpo)
	_por_nacer.erase(c)
	_poses_carga.erase(c)
	var natural: float = _poner_anim_bicho(cuerpo, "muerte", -1.0, false)
	cuerpo.set_meta("gesto_pelea", true)
	var t: Tween = cuerpo.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_interval(maxf(natural, 0.0) + 0.3)
	t.tween_property(cuerpo, "modulate:a", 0.0, T_DESVANECE_MUERTO)
	cuerpo.set_meta("muerto_en_pelea", t)
	# EN QUE PELEA ha caido (26/10): en la sala hay varias, y Game.en_pelea.quitar_muerto_o_aplazar tiene que mirar ESTA.
	cuerpo.set_meta("muerto_en_pelea_pe", _pantalla.pelea)


# LA POSE DE CARGA (Reventon hinchado, Presion encogida, Combustion al rojo). Se mira 'charging' cada
# fotograma, y no se engancha a _enemy_begin_charge, porque 'charging' ya viaja al espejo con el estado:
# asi la ven igual todas las pantallas sin mandar nada. Al soltar la pisa el gesto de la habilidad. Si se
# le va la carga y NO llega ese gesto (aturdido, o no llega en T_CARGA_SUELTA), hace su 'interrumpe'.
const T_CARGA_SUELTA := 1.5
var _poses_carga: Dictionary = {}   # Combatant -> {ab, t}

func _tick_cargas_bicho(delta: float) -> void:
	for e in _pantalla._enemies:
		var ab: AbilityData = e.charging if e.is_alive() else null
		# (tumbado, la carga que aun no se le ha cortado no le vuelve a poner en pose: se la corta la pelea en este fotograma)
		if ab != null and ab.fx_anim_carga != &"" and not _poses_carga.has(e) and not _volcadas.has(e) and cuerpo_de(e) != null:
			_poses_carga[e] = {"ab": ab, "t": 0.0}
			gesto_bicho_en_mapa(e, ab.fx_anim_carga, -1.0, false, true)
	for e in _poses_carga.keys():
		var p: Dictionary = _poses_carga[e]
		if e.is_alive() and e.charging == p["ab"]:
			continue
		var cuerpo: Node2D = cuerpo_de(e)
		var g = _gestos_bicho.get(cuerpo) if cuerpo != null else null
		# Muerto, o ya salio el gesto de soltarla: nada que hacer.
		if not e.is_alive() or g == null or not bool(g["sostener"]):
			_poses_carga.erase(e)
			continue
		p["t"] = float(p["t"]) + delta
		if not e.aturdido() and float(p["t"]) < T_CARGA_SUELTA:
			continue
		_poses_carga.erase(e)
		var ab_ido: AbilityData = p["ab"]
		if ab_ido.fx_anim_interrumpe != &"":
			gesto_bicho_en_mapa(e, ab_ido.fx_anim_interrumpe, -1.0)
		else:
			_gestos_bicho.erase(cuerpo)
			_soltar_gesto_bicho(cuerpo)


# EL VOLTEO DE LA ACORAZADA (30/09, su pasiva: EnemyData.volteo_mult): aturdida se vuelca y se queda PATAS ARRIBA
# ('volcar>volcada', sostenida) mientras le dure; al pasarsele, 'enderezarse'. Se mira el estado cada fotograma (viaja al
# espejo con los estados), asi que la ven igual todas las pantallas. Si estaba cargando, la pose de carga se va: el
# volteo es la interrupcion.
# (04/11) LOS QUE VUELAN (el saeta y el iman errante, los que tienen hoja 'volteado'): lo mismo, 'caer>volteado' y 'recolocarse'.
# Bajado del aire SIN aturdir no se queda tumbado: su fx_anim_interrumpe es 'caer>recolocarse'.
var _volcadas: Dictionary = {}   # Combatant -> true

func _tick_volcadas() -> void:
	for e in _pantalla._enemies:
		var tumbada: bool = (e as Combatant).is_alive() and (e as Combatant).aturdido()
		if tumbada == _volcadas.has(e):
			continue
		var cu: Node2D = cuerpo_de(e)
		if cu == null:
			continue
		var vuela: bool = _tiene_anim_bicho(cu, "volteado")
		if (e as Combatant).volteo_mult == 1.0 and not vuela:
			continue
		if tumbada:
			_volcadas[e] = true
			_poses_carga.erase(e)
			gesto_bicho_en_mapa(e, &"caer>volteado" if vuela else &"volcar>volcada", -1.0, false, true)
		else:
			_volcadas.erase(e)
			if (e as Combatant).is_alive():
				gesto_bicho_en_mapa(e, &"recolocarse" if vuela else &"enderezarse", -1.0)


func _soltar_gesto_bicho(cuerpo: Node2D) -> void:
	cuerpo.remove_meta("gesto_pelea")
	var sp = cuerpo.get("_sprite")
	if sp is AnimatedSprite2D:
		(sp as AnimatedSprite2D).speed_scale = 1.0
	if cuerpo.get("_anim_actual") != null:
		cuerpo.set("_anim_actual", "")
	_animar(cuerpo, _mirada_de(cuerpo), false)


# EL CUERPO ESTA GESTICULANDO PARA LA PELEA (playtest 08/10: "un monton de animaciones no se hacen"). El jugador de
# OTRA maquina se anima solo cada frame (remote_player._physics_process, andar/quieto) y en multi el arbol no se pausa:
# le pisaba el gesto al frame siguiente. Con esta marca se aparta mientras dura (remote_player la lee por su nombre).
const MARCA_GESTO := &"gesto_en_pelea"

func _quitar_gesto(cuerpo) -> void:
	_gestos_mapa.erase(cuerpo)
	if is_instance_valid(cuerpo):
		(cuerpo as Node).remove_meta(MARCA_GESTO)


func _tick_gestos(delta: float) -> void:
	_tick_gestos_bicho(delta)
	for cuerpo in _gestos_mapa.keys():
		var g: Dictionary = _gestos_mapa[cuerpo]
		# El reloj del gesto va en tiempo REAL (su 'dur' viene asi); el giro del Molinete, en el de la pelea.
		g["t"] = float(g["t"]) + delta
		if not is_instance_valid(cuerpo) or not is_instance_valid(g["m"]):
			_quitar_gesto(cuerpo)
			continue
		var t: float = float(g["t"])
		if String(g["anim"]) == "molinete":
			# Las direcciones van 0 = S, 1 = SE, 2 = E...: al reves de las agujas en pantalla. Restar es girar
			# como la estela. 8 pasos por vuelta, dos vueltas, y se queda mirando a donde empezo.
			var paso: int = mini(int(t * float(g["escala"]) / (T_VUELTA_MOLINETE / 8.0)), 16)
			(g["m"] as MunecoJugador).animar("molinete_%d" % posmod(int(g["d0"]) - paso, 8))
		if t >= float(g["dur"]) and (String(g["anim"]) != "molinete"
				or t * float(g["escala"]) >= 2.0 * T_VUELTA_MOLINETE):
			_quitar_gesto(cuerpo)
			(g["m"] as MunecoJugador).velocidad = 1.0
			_animar(cuerpo, _mirada_de(cuerpo), false)


# EL CORTE DEL BASICO DEL MANDOBLE sobre 'obj' (BarridoAire.TAJO): centrado en su cuerpo tal como se ve,
# de su tamaño (sin pasarse: "no tan grande") y en diagonal hacia abajo, hacia el lado al que golpeas.
# 'fallo' (esquivado): el corte pasa AL LADO, tenue. Viaja en la apertura (1 = fallo), que la red ya lleva.
func forma_corte(a: Combatant, obj: Combatant, fallo: bool = false) -> CombatFormas.Forma:
	var r: Rect2 = bulto_de(obj)
	var centro: Vector2 = r.get_center() if r.has_area() else pos_de(obj)
	var largo: float = clampf(r.size.y * 0.95, 18.0, 32.0) if r.has_area() else 26.0
	var cu: Node2D = cuerpo_de(a)
	var lado: float = -1.0 if cu != null and _mirada_de(cu).x < 0.0 else 1.0
	if fallo:
		centro += Vector2(-lado * r.size.x * 0.75, 0.0) if r.has_area() else Vector2(-lado * 14.0, 0.0)
	return CombatFormas.cono(centro, Vector2(0.45 * lado, 1.0), largo, 1.0 if fallo else 0.0)


# El combatiente de uno de los cuerpos de los tuyos (null si no es de ninguno).
func _aliado_de_cuerpo(cuerpo: Node2D) -> Combatant:
	for c in _pantalla._aliados:
		if cuerpo_de(c) == cuerpo:
			return c
	return null


func _mirada_de(cuerpo: Node2D) -> Vector2:
	var f = cuerpo.get("_facing")
	if f is Vector2 and f != Vector2.ZERO:
		return f
	# La copia de red de un bicho no lleva _facing: mira por un angulo (remote_enemy._mira).
	var ang = cuerpo.get("_mira")
	if ang is float:
		return Vector2.RIGHT.rotated(ang)
	return Vector2.DOWN


# Pone la pose de andar o de quieto. Con el arbol en pausa el cuerpo no se anima solo (su
# _physics_process no corre), asi que hay que decirselo aqui.
#   Los tuyos: el muñeco, en GUARDIA (andar con el arma en alto: es una pelea).
#   Los bichos: su propio _actualizar_animacion, que ya sabe elegir walk/idle por velocidad.
func _animar(cuerpo: Node2D, dir: Vector2, moviendose: bool, vel: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(cuerpo) or dir == Vector2.ZERO:
		return
	if cuerpo.get("_facing") != null:
		cuerpo.set("_facing", dir.normalized())
	var muneco = cuerpo.get("_muneco")
	if muneco is MunecoJugador and (muneco as MunecoJugador).hay_dibujo():
		# En pleno gesto (el Molinete girando, un tajo bajando) no se le pisa con la guardia. Y el que ha
		# caido se queda en el suelo (ver caer_en_mapa).
		if _gestos_mapa.has(cuerpo) or cuerpo.has_meta(MARCA_CAIDO):
			return
		# Andar y estar quieto, al ritmo de la pelea (a x2, las piernas tambien): fuera de un gesto el muñeco
		# iba siempre a 1. El gesto pone el suyo (gesto_en_mapa) y al acabar vuelve por aqui.
		(muneco as MunecoJugador).velocidad = _pantalla._vel_pelea
		# CARGANDO, quieto: el arma en alto hasta soltarla (lo pidio el jefe: "que mantenga el martillo en
		# alto hasta que golpea el suelo").
		var c: Combatant = _aliado_de_cuerpo(cuerpo)
		if not moviendose and c != null and (_cargas.has(c) or c.charging != null):
			(muneco as MunecoJugador).animar("en_alto_%d" % SpriteLienzo.dir8(dir))
			return
		(muneco as MunecoJugador).animar(PoseJugador.animacion(dir, 1, moviendose, false, true, 0))
		return
	# LA COPIA DE RED de un bicho no lleva _facing ni velocidad: su pose sale de un ANGULO y de un "se
	# mueve", que normalmente le llegan por la red, y su _actualizar_animacion no tiene argumentos.
	if cuerpo.get("_mira") != null and cuerpo.get("_mov") != null:
		cuerpo.set("_mira", dir.angle())
		cuerpo.set("_mov", moviendose)
		cuerpo.call("_actualizar_animacion")
		return
	if cuerpo.has_method("_actualizar_animacion") and cuerpo.get("_sprite") != null:
		cuerpo.call("_actualizar_animacion", vel if moviendose else Vector2.ZERO)
