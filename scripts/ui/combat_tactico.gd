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

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/tactico/. LO NUEVO VA EN SU TEMA, no aqui.
const _TVistaGrupo = preload("res://scripts/ui/tactico/vista_grupo.gd")
var vista_grupo: _TVistaGrupo   # lo que lleva encima tu grupo en el mapa
const _TChoqueMapa = preload("res://scripts/ui/tactico/choque_mapa.gd")   # (16/12) troncos, agua, verjas...
const _TCuerpoEnemigo = preload("res://scripts/ui/tactico/cuerpo_enemigo.gd")
const _TLimiteArena = preload("res://scripts/ui/tactico/limite_arena.gd")   # (17/12)
const _TEntradas = preload("res://scripts/ui/tactico/entradas.gd")
var entradas: _TEntradas   # entrar a la arena
const _TEscondidos = preload("res://scripts/ui/tactico/escondidos.gd")
var escondidos: _TEscondidos   # el sigilo y las sombras
const _TCirculosMagicos = preload("res://scripts/ui/tactico/circulos_magicos.gd")
var circulos_magicos: _TCirculosMagicos   # los circulos magicos de quien recita
const _TDisparos = preload("res://scripts/ui/tactico/disparos.gd")
const _TMuros = preload("res://scripts/ui/tactico/muros.gd")
var muros: _TMuros   # (14/12) los muros que salen en la pelea (el Señor del laberinto)
const _TMurosVista = preload("res://scripts/ui/tactico/muros_vista.gd")
var muros_vista: _TMurosVista   # y como se ven (aqui y en los jugadores)
const _TMurosHab = preload("res://scripts/ui/tactico/muros_hab.gd")
const _TReyHab = preload("res://scripts/ui/tactico/rey_hab.gd")
var rey_hab: _TReyHab           # el Rey inmortal: sus habilidades...
const _TAlmaVista = preload("res://scripts/ui/tactico/alma_vista.gd")
var alma_vista: _TAlmaVista     # ...y como se ven su alma y sus circulos
var muros_hab: _TMurosHab   # y las habilidades del Señor del laberinto que los ponen
var disparos: _TDisparos   # el disparo
const _THechizosMapa = preload("res://scripts/ui/tactico/hechizos_mapa.gd")
var hechizos_mapa: _THechizosMapa   # los hechizos en el mapa
const _TFormasGolpe = preload("res://scripts/ui/tactico/formas_golpe.gd")
var formas_golpe: _TFormasGolpe   # las formas de las habilidades y a quien pillan
const _TApuntado = preload("res://scripts/ui/tactico/apuntado.gd")
var apuntado: _TApuntado   # apuntar en el mapa
const _TAtaqueEnemigo = preload("res://scripts/ui/tactico/ataque_enemigo.gd")
var ataque_enemigo: _TAtaqueEnemigo   # las habilidades del enemigo en el mapa
const _TAgarres = preload("res://scripts/ui/tactico/agarres.gd")
var agarres: _TAgarres   # los que agarran
const _TIaMapa = preload("res://scripts/ui/tactico/ia_mapa.gd")
var ia_mapa: _TIaMapa   # la cabeza del enemigo
const _THuellasRed = preload("res://scripts/ui/tactico/huellas_red.gd")
var huellas_red: _THuellasRed   # las huellas que ven los demas por la red
const _TCharcos = preload("res://scripts/ui/tactico/charcos.gd")
var charcos: _TCharcos   # lo que se queda en el suelo
const _TCharcosVista = preload("res://scripts/ui/tactico/charcos_vista.gd")
var charcos_vista: _TCharcosVista   # como se ve lo que se queda en el suelo, las raices, el olor y la carne
const _TTirones = preload("res://scripts/ui/tactico/tirones.gd")
var tirones: _TTirones   # tirar, atraer y apartar cuerpos por el mapa
const _TImpactos = preload("res://scripts/ui/tactico/impactos.gd")
var impactos: _TImpactos   # el golpe y la esquiva en el mapa, y la defensa de frente
const _TPixelBichos = preload("res://scripts/ui/tactico/pixel_bichos.gd")
var pixel_bichos: _TPixelBichos   # los dibujos pixel de cada bicho
const _TPasivasVista = preload("res://scripts/ui/tactico/pasivas_vista.gd")
var pasivas_vista: _TPasivasVista   # las pasivas que se ven en el mapa
const _TDibujos = preload("res://scripts/ui/tactico/dibujos.gd")
var dibujos: _TDibujos   # el dibujo de cada golpe en el mapa
const _TDeslices = preload("res://scripts/ui/tactico/deslices.gd")
var deslices: _TDeslices   # saltos, pasos, embestidas y demas desplazamientos
const _TCargasSiguen = preload("res://scripts/ui/tactico/cargas_siguen.gd")
var cargas_siguen: _TCargasSiguen   # (08/12) tu golpe cargado se mueve contigo si te desplazan
const _TGestos = preload("res://scripts/ui/tactico/gestos.gd")
var gestos: _TGestos   # el gesto de cada cuerpo en el mapa
const _TCrias = preload("res://scripts/ui/tactico/crias.gd")
var crias: _TCrias   # las crias
const _TCaidos = preload("res://scripts/ui/tactico/caidos.gd")
var caidos: _TCaidos   # los que caen y el cuerpo prestado
const _TEstadosVistos = preload("res://scripts/ui/tactico/estados_vistos.gd")
var estados_vistos: _TEstadosVistos   # (06/12) los estados que SE VEN: lo nuevo, cuando aterriza su golpe
# <<< FIN DE LOS TEMAS >>>


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	caidos = _TCaidos.new(pantalla)
	estados_vistos = _TEstadosVistos.new(pantalla)
	crias = _TCrias.new(pantalla)
	gestos = _TGestos.new(pantalla)
	deslices = _TDeslices.new(pantalla)
	cargas_siguen = _TCargasSiguen.new(pantalla)
	dibujos = _TDibujos.new(pantalla)
	pasivas_vista = _TPasivasVista.new(pantalla)
	pixel_bichos = _TPixelBichos.new(pantalla)
	impactos = _TImpactos.new(pantalla)
	tirones = _TTirones.new(pantalla)
	charcos_vista = _TCharcosVista.new(pantalla)
	charcos = _TCharcos.new(pantalla)
	huellas_red = _THuellasRed.new(pantalla)
	ia_mapa = _TIaMapa.new(pantalla)
	agarres = _TAgarres.new(pantalla)
	ataque_enemigo = _TAtaqueEnemigo.new(pantalla)
	apuntado = _TApuntado.new(pantalla)
	formas_golpe = _TFormasGolpe.new(pantalla)
	hechizos_mapa = _THechizosMapa.new(pantalla)
	disparos = _TDisparos.new(pantalla)
	muros = _TMuros.new(pantalla)
	muros_vista = _TMurosVista.new(pantalla)
	muros_hab = _TMurosHab.new(pantalla)
	rey_hab = _TReyHab.new(pantalla)
	alma_vista = _TAlmaVista.new(pantalla)
	circulos_magicos = _TCirculosMagicos.new(pantalla)
	escondidos = _TEscondidos.new(pantalla)
	entradas = _TEntradas.new(pantalla)
	vista_grupo = _TVistaGrupo.new(pantalla)


# A que paso anda tu personaje en su turno, en px de mundo por segundo. Es el andar del mapa: el
# turno no se juega a la carrera, y a este ritmo se ve bien hasta donde llegas.
const VEL_PASEO := 110.0
# EL ALCANCE, en px de HUECO entre cuerpos (Cuerpos.hueco, la cuenta del golpe por el mapa). Lo de
# cada uno viene en Combatant.alcance (su arma, o su ficha de enemigo); esto es el suelo para quien
# no lo diga.
const ALCANCE_MINIMO := 6.0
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
	# combat.turno_jugador._huir_es_pasar). Lo decide _refresh_actions, que ya se repinta al andar.
	# LOS DIBUJOS SE ANIMAN AUNQUE EL ARBOL ESTE EN PAUSA. En solitario, abrir la pelea pausa el
	# piso entero, y con el los sprites: un bicho que se acerca se deslizaria como una estatua. Se le
	# da PROCESS_MODE_ALWAYS solo a lo que PINTA (el sprite, el muñeco), no al cuerpo: el cuerpo
	# llevaria dentro su IA y su lectura del teclado, y eso tiene que seguir parado.
	for c in _pantalla._aliados + _pantalla._enemies:
		_preparar(c)
	# LAS BARRAS DE ARRIBA pasan a leer la pelea (vida, energia de combate y mana en vivo).
	var pl: Node = _jugador_local()
	if pl != null:
		pl.usar_barras_de_pelea(vista_grupo.combatiente_de_mi_pj, vista_grupo.chips_de_mi_pj)


func _jugador_local() -> Node:
	var pl: Node = _pantalla.get_tree().get_first_node_in_group("player") if _pantalla.is_inside_tree() else null
	return pl if pl != null and pl.has_method("usar_barras_de_pelea") else null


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
		gestos._animar(cuerpo, gestos._mirada_de(cuerpo), false)
		entradas._entrar_andando(c, cuerpo)
	else:
		entradas._entra_el_enemigo(c, cuerpo)   # (17/12)
	_preparados[c] = true
	return true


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
	circulos_magicos._apagar_circulos()
	charcos_vista.olvidar_charcos()
	muros_vista.olvidar()   # (14/12)
	muros_hab.olvidar()
	rey_hab.olvidar()
	alma_vista.olvidar()
	agarres.olvidar_enroscados()
	agarres.olvidar_pegadas()
	charcos_vista._quitar_raices()
	charcos_vista._quitar_olor()
	pixel_bichos._quitar_marcas()
	pixel_bichos._quitar_luna()
	charcos_vista._quitar_carne()
	DistanciaAire.quitar_clavadas(Game.get_tree())   # lo clavado se va con la pelea (lo que aguanta cae al suelo)
	escondidos._sigilo_visible(true)
	escondidos._sombras_visibles(true)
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
	vista_grupo.pintar_imbuiciones(true)
	vista_grupo.pintar_escudos_agua(true)
	for cu in _gestos_mapa.keys():   # un gesto a medias no puede dejar la marca puesta: no se volveria a animar
		gestos._quitar_gesto(cu)
	gestos.soltar_bichos()   # (17/12) y los de los enemigos: huyendo a medio gesto, el Rey se quedaba con esa pose para siempre
	caidos._levantar_caidos()
	# Una cria escondida cuando se cierra la pelea vuelve a la niebla (si no, se quedaria oculta para siempre).
	for cu in _crias_ocultas.keys():
		if is_instance_valid(cu):
			(cu as Node2D).remove_meta(OCULTA_PELEA)
	_crias_ocultas.clear()
	var pl: Node = _jugador_local()
	if pl != null:
		pl.usar_barras_de_pelea(Callable())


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
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(c, 0))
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
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(c, 0))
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
		return int(_pantalla.salidas._dueno_aliado.get(c, 0)) == 0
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
	if c.enraizado() or c.enroscado() or c.charging != null or c.recompone > 0:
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
			var mira: Vector2 = gestos._mirada_de(cu)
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
	var rata: Combatant = _pantalla.enemigos.invocar.rata_para_recular(e)
	if rata == null or cuerpo_de(rata) == null:
		return false
	_cede[e] = rata
	var al: Combatant = mas_cerca_de_los_tuyos([rata], true)
	var lejos: Vector2 = pies_de(rata) - (pies_de(al) if al != null else pies_de(e))
	lejos = lejos.normalized() if lejos.length_squared() > 0.01 else (pies_de(e) - pies_de(rata)).normalized()
	var p: Vector2 = pies_de(rata) + lejos * (radio_pisa(rata) + radio_pisa(e) + 6.0)
	if p.distance_to(pies_de(e)) > radio_de(e):
		p = pies_de(e) + (p - pies_de(e)).normalized() * radio_de(e)
	var hasta: Vector2 = deslices._sitio_libre_hacia(e, p)
	if hasta.distance_to(pos_de(e)) >= 2.0:
		print("[espalda] %s recula detras de %s" % [e.nombre, rata.nombre])
		deslices.pedir_desliz(e, hasta, Desliz.YA, 0, T_RECULA, ALTO_RECULA)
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
		ancho = formas_golpe.rect_dibujo(cuerpo).size.x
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
		r = formas_golpe.rect_dibujo(cuerpo)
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
	var c: Combatant = dibujos._de_bloque(bloque)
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
		str(_pantalla.salidas._dueno_aliado.get(c, 0)), str(Game.estados_mapa.pj_de_combatant(c).get_meta("cuerpo_red", -1)) 			if Game.estados_mapa.pj_de_combatant(c) != null else "-"])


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
		var c2: Combatant = vista_grupo.combatiente_de_mi_pj(pj) if pj != null else null
		if c2 != null and c2.is_alive():
			return c2
	return null


# El hueco para GOLPEAR: de los pies de quien golpea (menos lo que pisa) al cuerpo de quien recibe.
# No es simetrico, y es a proposito: "a llega a b" y "b llega a a" miden desde pies distintos.
func hueco_entre(a: Combatant, b: Combatant) -> float:
	if cuerpo_de(a) == null or cuerpo_de(b) == null:
		return INF
	if b.es_muro and muros.de_entidad(b) >= 0:
		return muros.hueco_a(pies_de(a), b) - _resta_al_hueco(a)   # (14/12) al trozo de muro, hasta su segmento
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
	if not muros.ve(a, b):
		return false   # (14/12) a traves de un muro no se pega, ni de cerca
	# A DISTANCIA: ademas, que ninguna PARED corte la linea (decidido 02/10: no deja disparar).
	return not a.a_distancia or disparos.linea_de_tiro_libre(a, b)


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
	_pantalla.espejo.impactos_red._soltar_impactos_red()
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
	# Donde la PELEA dice que esta (17/12): si le acaban de mover (empujon, salto del Oportunista), su copia en la sala aun va
	# de camino, y midiendo desde ella se le recortaba el paseo: su golpe cargado salia de un sitio donde no estaba.
	_inicio = inicio_antes if mismo else pos_de(c)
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
		gestos._animar(cuerpo, gestos._mirada_de(cuerpo), false)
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
		_pantalla.turno_jugador._refresh_actions()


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
	estados_vistos.tick()   # (06/12) antes de que pinte nadie: lo que se ve de cada uno
	if is_instance_valid(_foco):
		Game.arena_mapa.camara_tactica_sigue(_foco.global_position)
	# LA OSCURIDAD SIGUE A LA PELEA aunque el arbol este en pausa (jugando solo): con la niebla congelada, la luz y lo
	# que se ve se quedaban como al empezar, y el compañero que andaba en su turno se metia en lo negro.
	var niebla: Node = PisoVivo.primero_de(_pantalla, &"niebla")
	if niebla != null and niebla.has_method("seguir_en_pausa"):
		niebla.seguir_en_pausa(delta)
	escondidos._sigilo_visible(false)
	escondidos._sombras_visibles(false, delta)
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
	circulos_magicos._tick_circulos()
	muros_vista.tick(delta)   # (14/12) los muros de la pelea, en pixel
	rey_hab.tick()
	alma_vista.tick(delta)
	_tick_alcances()
	huellas_red._tick_huellas(delta)
	gestos._tick_gestos(delta)
	charcos_vista._tick_raices()
	pasivas_vista._tick_ojos_camada()
	pasivas_vista._tick_barro()
	pasivas_vista._tick_posadas()
	pasivas_vista._tick_runas()
	pasivas_vista._tick_minotauro()
	pasivas_vista._tick_jabali()
	pasivas_vista._tick_costra()
	pasivas_vista._tick_hinchazon()
	charcos_vista._tick_olor()
	pixel_bichos._tick_marcas()
	pixel_bichos._tick_luna()
	charcos_vista._tick_carne()
	agarres._tick_presas_carga()
	agarres._tick_enroscados()
	agarres._tick_avisos_mentes()
	agarres._tick_pegadas(delta)
	agarres._tick_vis_pegadas()
	tirones._tick_tirones(delta)
	deslices._tick_saltos(delta)
	deslices._tick_deslices(delta)
	cargas_siguen.tick()
	entradas._preparar_altas()
	entradas._recoger_de_la_arena(delta)
	match _fase:
		Fase.MOVIENDO:
			_tick_moviendo(delta)
			return false
		Fase.AJENO:
			if _turno_acabado():
				_terminar()
			return false
		Fase.ACERCANDO:
			ia_mapa._tick_acercando(delta)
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
var _hay_apunte_mueve: bool = false
var _eligiendo_retirada: bool = false
var _pillados_vistos: int = -1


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
const CLASE_MUERTE := 8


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
				gestos._animar(_cuerpo, apuntado._raton_en_mundo() - _cuerpo.global_position, false)
				_pillados_vistos = -1   # que el letrero vuelva a decir a cuantos pilla
				apuntado._refrescar_apunte(apuntado._raton_en_mundo())
			else:
				gestos._animar(_cuerpo, gestos._mirada_de(_cuerpo), false)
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
		apuntado._refrescar_apunte(apuntado._raton_en_mundo())
	gestos._animar(_cuerpo, dir, true)


# LOS BOTONES CAMBIAN SEGUN ANDAS: al entrar en el alcance de alguien, Atacar se enciende; al salir
# de todos, se apaga. Pegado al muro, Pasar se vuelve Huir. Solo se repintan cuando algo cambia
# (tambien si pulsas a otro enemigo), no cada fotograma: _refresh_actions reescribe los tooltips de
# toda la barra.
var _alcance_visto: Array = []

func _vigilar_alcance() -> void:
	_quien.quieto_ahora = quieto(_quien)   # (03/12) PLANTADO mientras andas: Pie en el estribo (Virote pesado) cambia de precio
	var ahora: Array = [_pantalla._target_idx, llega(_quien, _pantalla._objetivo()), disparos.llega_a_alguno(_quien),
		en_el_borde(), _quien.quieto_ahora]
	if ahora != _alcance_visto:
		_alcance_visto = ahora
		if _pantalla._actions_box != null and _pantalla._actions_box.visible:
			_pantalla.turno_jugador._refresh_actions()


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
		gestos._animar(_cuerpo, gestos._mirada_de(_cuerpo), false)
	_fase = Fase.NADA
	_quien = null
	_cuerpo = null
	_presa = null
	_alcance_visto = []
	apuntado._dejar_de_apuntar()
	_hay_apunte = false
	_hay_apunte_mueve = false
	_andando = false
	_quitar_circulo()


# ------------------------------------------------------------
#  LA RED
# ------------------------------------------------------------

# EL CIRCULO QUE SE ESTA VIENDO, para que los espejos pinten el mismo: [quien, x, y, radio]. 'quien'
# es el codigo de siempre del combatiente (aliados tal cual, enemigos desde 100; ver
# espejo.atb_red._cod_combatiente), -1 si no anda nadie. Viaja al final del paquete de la barra de turnos.
# Radio 0 (recitando entre frases: no se anda) viaja igual: no pinta circulo, pero la camara se va con el
# (03/10, lo vio el jefe: "cuando estoy casteando la camara se queda en el ultimo que hizo una accion").
func estado_red() -> PackedFloat32Array:
	if _fase == Fase.NADA or _quien == null:
		return PackedFloat32Array([-1.0, 0.0, 0.0, 0.0])
	return PackedFloat32Array([float(_pantalla.espejo.atb_red._cod_combatiente(_quien)),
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
		var c_red: Combatant = _pantalla.espejo.impactos_red._de_codigo(cod)
		if c_red != null and cuerpo_de(c_red) != null:
			_foco = cuerpo_de(c_red)


# EN EL ESPEJO, al contestar mi accion: donde he dejado a mi personaje. Viaja SELLADA con la accion
# (el mismo seq), asi quien lleva la pelea resuelve el golpe con la posicion con la que lo elegi y no
# con la que le haya llegado a medias por el canal del jugador.
func pos_para_red() -> Array:
	if _fase != Fase.MOVIENDO or not is_instance_valid(_cuerpo):
		return []
	deslices.dejar_pendientes(_quien)   # (17/12) desde aqui actuas: un empujon rezagado ya no te mueve de donde la sala te apunta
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
	# LA MISMA REGLA QUE EN SU PANTALLA (_puede_estar, 17/12): el que empezo su turno fuera del borde (entro por ahi) puede
	# seguir fuera. Metiendole dentro a la fuerza, su golpe salia de un sitio donde no estaba.
	if arena != null and (_quien != c or _en_arena(_inicio)):
		valida = arena.recortar_dentro(valida, 0.0)
	if not valida.is_equal_approx(p):
		_pantalla._traza_add("POS de %s recortada: %s -> %s" % [c.nombre, str(p.round()), str(valida.round())])
	preload("res://scripts/ui/tactico/registro_golpe.gd").llega(self, c, p, valida)
	_pos[c] = valida
	# (17/12) Y SI SE RECORTA, SU CUERPO TAMBIEN: si no, en su pantalla seguia donde el creia y los dos contaban con sitios distintos.
	if valida.distance_to(p) > 1.0:
		deslices.pedir_desliz(c, valida, Desliz.YA, 0)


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
	if _quien != null and cuerpo == cuerpo_de(_quien) and not muros_hab.no_sale(_quien, p + pies_de(_quien) - cuerpo.global_position):
		return false   # (14/12) el Señor del laberinto no se sale de su Pasillo
	var antes: Vector2 = cuerpo.global_position
	# LA FORMA DE LA ARENA: no se sale. El que ya esta fuera (entro por un borde) puede andar hasta meterse.
	var soy_enemigo: bool = _TCuerpoEnemigo.es_enemigo(self, cuerpo)   # (29/12) por el CUERPO que se pone, no por quien tiene el turno
	if soy_enemigo:
		if not _TLimiteArena.deja(_arena(), cuerpo, p, DENTRO_DEL_BORDE):
			return false   # (17/12) el, con todo el cuerpo
	elif not _en_arena(p) and _en_arena(antes):
		return false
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


# Para el cuerpo de 'c': un enemigo, entero (limite_arena.gd); los tuyos, como siempre.
func cabe_en_arena(c: Combatant, cuerpo: Node2D, p: Vector2) -> bool:
	return _TLimiteArena.deja(_arena(), cuerpo, p, DENTRO_DEL_BORDE) if _pantalla._enemies.has(c) else _en_arena(p)


# ¿Toda la huella de ESTE cuerpo en 'p' cae sobre suelo que se pisa?
func _sobre_suelo(p: Vector2, cuerpo: Node2D) -> bool:
	if muros.hay() and muros.tapa_caja(Rect2(p + _huella(cuerpo).position, _huella(cuerpo).size)) \
			and not muros.tapa_caja(Rect2(cuerpo.global_position + _huella(cuerpo).position, _huella(cuerpo).size)):
		return false   # (14/12) los muros de la pelea no se cruzan (el que ya estaba encima cuando salio, puede salir)
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso != null and (piso.get("actores") != null):
		var h: Rect2 = _huella(cuerpo)
		for esquina in [h.position, Vector2(h.end.x, h.position.y),
				Vector2(h.position.x, h.end.y), h.end]:
			if not piso.actores._pisable_px(p + esquina):
				return false
		return _TChoqueMapa.libre(cuerpo, Rect2(p + h.position, h.size), Rect2(cuerpo.global_position + h.position, h.size))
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
var _tirones: Array = []   # {c, de, px, espera, t, desde, hasta}


# LA DEFENSA SOLO CUBRE POR DELANTE (24/09, decision suya: media vuelta, 180º). Vale para el Defender (y
# con el el bloqueo del escudo y la parada de la rodela) y para lo que reduce En guardia; la esquiva extra
# de En guardia sigue valiendo por todos lados. El Defender se FIJA hacia donde miras al pulsarlo; lo
# demas mira hacia donde mira el cuerpo en el golpe. Lo pregunta quien resuelve (combat_enemigos).
var _frente_defensa: Dictionary = {}   # Combatant -> hacia donde miraba al Defender
const _RAYO_MANA_AB := preload("res://resources/abilities/chupasimas_rayo_mana.tres")


# POSADA, ES PIEDRA (la gargola, 30/09): esta posada si no se ha movido desde que empezo su ultimo turno (antes del
# primero, lo esta: empieza la pelea encaramada). Moverse, el Picado o que la muevan la bajan hasta su turno siguiente.
const POSADA_HOLGURA := 4.0
var _inicio_turno: Dictionary = {}   # Combatant -> sus pies al empezar su ultimo turno

func marcar_inicio_turno(c: Combatant) -> void:
	muros_hab.al_empezar_turno()   # (14/12) se hunden los pinchos del Pisoton de piedra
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


# EL MINOTAURO (02/10, paso 2; MinotauroAire). Se mira cada fotograma lo que ya viaja al espejo (la carga y la vida), asi
# que lo ven igual todas las pantallas sin mandar nada:
#  - ESCARBA mientras carga la Cornada (agazapado): terrones hacia atras, polvo y vaho; al soltarla se seca.
#  - LA RABIA (por debajo de su umbral, Combatant.en_rabia): al cruzarlo, una vez, el cuerno sale volando, el fogonazo
#    rojizo y el vaho (MinotauroAire.RABIA), y su sprite pasa a la variante del cuerno partido (SpritesEnemigo
#    .frames_roto_de); mientras le dure, vaho de vez en cuando (RABIOSO) y los ojos rojos y el rojizo (shader
#    rabia_minotauro).
const _RABIA_MINO := preload("res://shaders/rabia_minotauro.gdshader")


# EL BARRO COCIDO SE VE (el golem, 30/09): terracota mientras esta cocido o endurecido (Fortaleza), barro mojado
# mientras esta blando; con su vaho o sus gotas (ConstructoAire DURO/BLANDO) y, al cambiar, el resplandor de cocerse o
# la nube de vapor. En todas las maquinas: el estado viaja (ablandado/cocido en la instantanea, la Fortaleza con los
# estados).
const _TINTE_CONSTRUCTO := preload("res://shaders/tinte_constructo.gdshader")


# LOS OJOS DE LA CAMADA (el Rey de la camada, 30/09): mientras vive el rey, a las de su familia les brillan los ojos
# (shaders/ojos_camada sobre su sprite). Se apagan todas a la vez al caer el. En todas las maquinas (mira quien vive).
const _OJOS_CAMADA := preload("res://shaders/ojos_camada.gdshader")


# ------------------------------------------------------------
#  EL PASO Y EL AVANCE (estoque, 24/09)
# ------------------------------------------------------------
# Los dos MUEVEN al que la lanza deslizandose (no aparece de golpe como el salto). Lo decide quien lleva
# la pelea y viaja al espejo como el salto (espejo.impactos_red._apuntar_desliz_red). Cuando arranca:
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
var _mano_izq_toca: Dictionary = {}   # cuerpo -> el siguiente tajo lo da la izquierda
var _gestos_mapa: Dictionary = {}   # cuerpo -> {t, dur, anim, d0, m}


# ESCONDER UNA CRIA es cosa de la pelea, y la NIEBLA no la toca mientras tanto (niebla.gd, OCULTA_PELEA). La niebla pone
# 'visible' a todos los enemigos segun les llega la luz, 15 veces por segundo: sin la marca, la cria escondida asomaba
# un fotograma de cada pocos antes de su vuelo (prueba_town_crias_red, a ratos desde la etapa 3) y, si le pillaba justo
# antes de caer, se saltaba el fundido de aparecer (_cria_cae lo decide por 'visible').
const OCULTA_PELEA := &"oculta_pelea"   # = la de niebla.gd
var _crias_ocultas: Dictionary = {}   # cuerpo -> true


# TU PERSONAJE FLORECIDO (09/11, CombatPantalla._florecer_personaje): el enemigo 'e' usa el muñeco del caido 'al'. Se
# levanta (fuera la marca de caido) y se queda donde cayo. Al acabar la pelea se olvida: el caido sigue caido.
var _prestados: Dictionary = {}   # Combatant (el florecido, enemigo) -> Combatant (el tuyo caido)
