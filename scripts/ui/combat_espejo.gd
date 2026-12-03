# ============================================================
#  combat_espejo.gd  (tema de la pantalla de combate: combat.espejo)
#  LA PELEA COMPARTIDA (multi): la pantalla que la EJECUTA manda roster, instantaneas, impactos y la
#  barra de accion; la que la ESPEJA los pinta sin simular nada. Aqui van las dos puntas, el turno de un
#  personaje ajeno (pedirlo, repetirlo y aplicar su accion), la foto de una pelea guardada y como se retoma, y la
#  unica puerta de salida de las respuestas del espejo. Lo demas, a _pantalla.
# ============================================================
extends RefCounted
# (22/11) las habilidades y magias montadas con los nodos de su arbol (ver scripts/core/mejoras.gd)
const Mejoras = preload("res://scripts/core/mejoras.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Identidad de cada combatiente dentro de ESTA pelea (ver _uid_de). En el anfitrion se asigna sola;
# en el espejo se copia del roster, para poder casar fila con maniqui sin depender del nombre.
var _uid: Dictionary = {}
var _uid_seq: int = 0
# Los ESTADOS de cada maniqui del espejo (Combatant -> [[texto, tooltip], ...]), tal cual los
# calculo el anfitrion. En el espejo no hay motor de estados que consultar: los chips llegan ya
# resueltos en la instantanea (ver _chips_de).
var _chips_espejo: Dictionary = {}
# LO ULTIMO QUE LE PEDI a ese remoto, para poder REENVIARSELO si no contesta. Un turno remoto que
# se pierde por el camino (su _tu_turno no llego porque su pantalla aun no estaba montada, o su
# respuesta se descarto) dejaba la pelea COLGADA PARA SIEMPRE: nadie mas puede actuar porque el ATB
# esta congelado esperandole. Con el reenvio, el turno se recupera solo.
var _peticion_pendiente: Dictionary = {}
var _espera_acum: float = 0.0
var _reenvios: int = 0   # cuantas veces le he repetido la peticion pendiente (solo para el log)
# NUMERO DE PETICION. Sube con CADA cosa que se le pide a un remoto (su turno, una frase, el
# disparo) y viaja con ella; el remoto lo devuelve en su respuesta. Es lo que distingue "me
# contesta a lo que le acabo de pedir" de "me llega, tarde, la respuesta a lo de hace dos turnos".
#
# Sin esto se perdian turnos, y el camino era este: el espejo contesta y se pone en ADVANCING; si su
# respuesta tarda mas de REENVIO_TURNO el heartbeat le repite la peticion; como ya no esta en
# WAITING_PLAYER, el guardia de turno_mio no aplicaba y le volvia a pintar la barra de acciones de un
# turno YA contestado -> segunda respuesta. Esa segunda llegaba cuando el anfitrion ya esperaba a
# OTRO jugador y, como no se validaba nada, se aplicaba al turno de ese otro: le robaba el turno. Y
# encima dejaba _esperando_a a 0 con el estado en WAITING_PLAYER, que es justo la combinacion que
# apaga el heartbeat (ver _heartbeat_remoto) y deja la pelea muerta.
var _pet_seq: int = 0
# ESPEJO: el numero de lo que me han pedido y el de lo ultimo que ya conteste.
var _seq_espejo: int = 0
var _seq_contestada: int = 0
# Cada cuanto se le repite la peticion a un remoto que no contesta. Generoso a proposito: un humano
# tarda en decidir, y el reenvio NO le molesta (ver turno_mio, que lo ignora si ya esta eligiendo).
const REENVIO_TURNO := 4.0
const REENVIOS_POR_LINEA := 4   # en el log, una linea cada 16 s de espera
# REVISION del roster: sube con cada ALTA de combatiente (un refuerzo enemigo, un aliado que se
# une, una invocacion). Viaja en la instantanea para que un espejo sepa si se ha perdido un alta:
# si la revision no le cuadra, pide el roster entero y se recompone (ver aplicar_roster).
var _rev: int = 0
# ESPEJO: ya he pedido el roster y estoy esperandolo (para no pedirlo en cada instantanea).
var _rev_pedida := false
# Cada cuanto se les manda a los espejos como van las barras de accion (20 Hz, ver _difundir_atb).
const ATB_TICK := 0.05
var _atb_acum := 0.0
# ESPEJO: la barra llega a 20 Hz, pero se pinta a 60. Si _gauge se escribiera de golpe con cada
# paquete (como se hacia antes), la barra iba a ESCALONES —el que entra despues la veia a saltos—.
# Ahora el paquete solo fija el OBJETIVO y _process acerca _gauge a el cada frame, igual que
# remote_player interpola su posicion (mismo lerp exponencial y una SUAVIZADO analoga).
var _gauge_objetivo: Dictionary = {}
const SUAVIZADO_ATB := 14.0


# ARRANQUE EN ESPEJO (hito 5.4-C): monto la MISMA pantalla, pero sin simular. Los combatientes se
# reconstruyen "de escaparate" a partir del roster que manda quien ejecuta la pelea: solo hace
# falta lo que se PINTA (nombre, color y las tres barras). Es un Combatant normal con los campos
# puestos a mano — no necesita stats de verdad porque aqui no se tira ni un dado.
func setup_espejo(roster: Dictionary) -> void:
	_pantalla._espejo = true
	_pantalla._injected = true
	_pantalla._aliados.assign(_combatientes_de_escaparate(roster.get("aliados", [])))
	_pantalla._enemies.assign(_combatientes_de_escaparate(roster.get("enemigos", [])))
	for e in _pantalla._enemies:
		e.battle_enemies = _pantalla._enemies
	_pantalla._player = _pantalla._aliados[0] if not _pantalla._aliados.is_empty() else null
	_rev = int(roster.get("rev", 0))
	# De aqui saca el mapa la direccion de cada cuerpo (ver turno_mapa.cuerpo_de).
	_pantalla.turno_mapa.roster_red = roster
	_pantalla._dps_on = false


func _combatientes_de_escaparate(datos: Array) -> Array:
	var out: Array = []
	for d in datos:
		out.append(_maniqui_de_fila(d))
	return out


# IDENTIDAD de un combatiente DENTRO de esta pelea. Hacia falta porque el espejo reconciliaba el
# roster comparando el NOMBRE, y los enemigos no se desambiguan: un Slime que relevaba a un Slime
# muerto -- el caso normal -- se tomaba por "el mismo de siempre" y su bloque no se reencendia
# nunca. Se quedaba gris y sin poder seleccionarlo, para siempre.
#
# Va aqui y no en Combatant porque solo tiene sentido mientras dura la pelea. Como el relevo crea un
# Combatant NUEVO, un hueco reestrenado recibe un uid distinto sin tener que contar reestrenos.
func _uid_de(c: Combatant) -> int:
	if not _uid.has(c):
		_uid_seq += 1
		_uid[c] = _uid_seq
	return int(_uid[c])


# UN maniqui a partir de su fila del roster. Suelto porque tambien lo usa aplicar_roster: los
# combatientes que se unen a MITAD de pelea llegan de uno en uno.
func _maniqui_de_fila(d: Dictionary) -> Combatant:
	# Combatant exige stats en el constructor y se calcula la vida solo. Aqui da igual: es un
	# maniqui de escaparate, asi que se crea con lo minimo y se le pisan los valores que SI se
	# pintan. Ningun dado se tira contra el (eso pasa en la maquina que ejecuta la pelea).
	var c := Combatant.new(String(d.get("nombre", "?")), 1, Abilities.new(), 1.0, 0.0, 0.0, 0.0)
	# La identidad viene del anfitrion: es lo que deja reconocer un hueco reestrenado sin fiarse del
	# nombre. El 0 de respaldo no casa con ningun uid real (empiezan en 1), asi que un roster viejo
	# sin este campo hace que todo se trate como nuevo -- que es el lado seguro del error.
	_uid[c] = int(d.get("uid", 0))
	c.level = int(d.get("nivel", 1))
	c.max_hp = float(d.get("max_hp", 1.0))
	c.current_hp = float(d.get("hp", c.max_hp))
	c.max_mp = float(d.get("max_mp", 0.0))
	c.current_mp = float(d.get("mp", 0.0))
	c.max_energy = float(d.get("max_en", 0.0))
	c.current_energy = float(d.get("en", 0.0))
	c.color_visual = d.get("color", Color.WHITE)
	# De donde sale su sprite. Un roster de una version anterior no lo trae, y entonces se queda
	# con la figura de color de siempre en vez de reventar.
	var spr = d.get("spr", 0)   # su .tres, como numero (IdsRed)
	c.sprite_res = IdsRed.ruta(int(spr)) if spr is int else String(spr)
	c.sprite_t = float(d.get("spr_t", 0.5))
	c.es_jefe = bool(d.get("jefe", false))
	c.uid_formacion = String(d.get("uidf", ""))
	c.runa_eco = bool(d.get("eco", false))   # (18/11) Ecolocalizacion: ver _fila_de_roster
	# Y si es un MUTANTE, que es lo que decide su aura, su tinte y su tamaño (ver _marcar_mutante).
	# Un roster de una version anterior no lo trae y se queda en false: el bicho se ve normal, que es
	# exactamente lo que pasaba antes de esto.
	c.mutante = bool(d.get("mut", false))
	c.mutacion = StringName(d.get("mutid", ""))   # CUAL (06/10): su sprite y su nombre
	c.grado_mut = int(d.get("mutg", 1 if c.mutante else 0))
	# (18/11) LA COSTRA DE SANGRE (Coagulo y Madre de las simas): no viaja, sale de su ficha como la de la sala. La pide lo
	# que se pinta de ella (la costra que se cuaja al chupar, el chorreo con el agua: CombatTactico._chupasimas_*).
	if c.mutacion != &"":
		var m_f: MutacionData = _mutacion_de_ficha(c)
		if m_f != null:
			c.costra_sangre = m_f.costra_sangre
	# LA FICHA DE ESCAPARATE del aliado (aspecto + equipo). No es un PersonajeData de verdad -- no
	# tiene stats ni inventario --, solo lo justo para que JugadorSprites le monte las capas. Se
	# cuelga del maniqui porque Game.estados_mapa.pj_de_combatant no lo puede encontrar: en un espejo
	# _active_player_cs esta vacio (los personajes de verdad los lleva quien ejecuta la pelea).
	var pjd: Dictionary = d.get("pj", {})
	if not pjd.is_empty():
		c.pj_escaparate = Game.escaparate.pj_de_dict(pjd)
		# EL TAMAÑO DE SU ESCUDO, que es lo que decide que escudo se dibuja en sus golpes (Escudazo,
		# Muro, Cobertura...: ver CapaHechizos._escudo_cara). En el que ejecuta la pelea lo pone
		# Game.ficha.crear_player_combatant; el maniqui no pasa por ahi y se quedaba en -1, o sea el escudo por
		# defecto, aunque llevara uno grande (playtest del 15/09). Sale de la ficha de escaparate, que ya
		# trae la pieza puesta, y no hace falta mandar nada mas.
		var off = c.pj_escaparate.equipped_off
		c.fx_escudo = int((off as ShieldData).tamano) if off is ShieldData else -1
	# Su CARA sale de esa ficha (Game.estados_mapa.pj_de_combatant -> pj_escaparate), con su foto: la trae por huella y, si aun no
	# esta en esta maquina, llega luego y se repinta (repintar_foto).
	return c


# Ha llegado una foto: los aliados que la llevan, repintados en el marcador de turnos y en su figura.
func repintar_foto(huella: int) -> void:
	if not _pantalla._espejo:
		return
	for i in _pantalla._aliados.size():
		var c: Combatant = _pantalla._aliados[i]
		var pj = c.pj_escaparate if c != null else null
		if not (pj is PersonajeData) or (pj as PersonajeData).huella_imagen() != huella:
			continue
		_pantalla.figuras.repintar_cara(c, i)
		if _pantalla._timeline != null:
			_pantalla._timeline.repintar(c, _pantalla._color_de(c), _pantalla._material_de(c), "")


# Lo que hay que mandarle a un espejo para que MONTE la pantalla (al unirse, y otra vez cada vez que
# entra alguien nuevo en la pelea). Va con la REVISION: es lo que permite al espejo saber si se ha
# perdido un alta (ver aplicar_instantanea).
func roster_para_espejo() -> Dictionary:
	_ult_atb = PackedByteArray()   # entra alguien: que le llegue el ATB ya, no al latido (ver _difundir_atb)
	var r: Dictionary = {"aliados": _fila_de_roster(_pantalla._aliados),
		"enemigos": _fila_de_roster(_pantalla._enemies), "rev": _rev}
	# EN EL MAPA: la arena viaja con el roster, y el espejo se monta en el mapa si la trae (ver
	# Game.en_pelea.abrir_combate_espejo). Sin ella, el espejo abre la pantalla de siempre.
	var a: Rect2i = _pantalla.arena_celdas
	if _pantalla.tactico and a.has_area():
		r["arena"] = [a.position.x, a.position.y, a.size.x, a.size.y]
		if not _pantalla.arena_mascara.is_empty():
			r["arena_m"] = _pantalla.arena_mascara
	return r


func _cria_sin_formar(c: Combatant) -> bool:
	var i: int = _pantalla._enemies.find(c)
	if not _pantalla.tactico or i < 0 or not _pantalla._slots_invocados.has(i):
		return false
	var cu: Node2D = _pantalla.turno_mapa.cuerpo_de(c)
	# UN CUERPO QUE AUN NO ES EL SUYO tambien cuenta como sin formar (27/10): la primera cria del brotado estrena el hueco
	# del propio brotado, y al darla de alta ese hueco aun apunta a su cuerpo (sin la marca de cria). Asi la marca salia
	# false, el espejo no la escondia y se veia formada antes de su vuelo (prueba_town_crias_red, a ratos). Todas las
	# invocaciones son crias (altas._invocar_slime) y su cuerpo lleva 'cria_brote' (Game.en_pelea.nacer_cria_aqui).
	return cu == null or not cu.has_meta("cria_brote") or _pantalla.turno_mapa.cria_sin_formar(cu)


func _fila_de_roster(lista: Array) -> Array:
	var out: Array = []
	for c in lista:
		# El COLOR y la CARA salen de la ficha cuando la hay (los aliados): son los mismos con los
		# que se les ve en el mapa. Los enemigos no tienen ficha y usan su color_visual.
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		out.append({"nombre": c.nombre, "nivel": c.level, "uid": _uid_de(c),
			# SI SE HA IDO POR SU PIE. En el anfitrion el bloque del que huye se esconde, pero el
			# espejo no se enteraba (solo añade por el final) y seguia enseñando su tarjeta como si
			# peleara. Con el reingreso por hueco ya no salen duplicados, pero un huido que se queda
			# fuera tampoco puede seguir ocupando sitio en la fila del compañero.
			"huido": _pantalla._huidos.has(c),
			# La CARA (foto por huella, brillo y opacidad) va en "pj", la ficha de escaparate.
			"color": pj.color if pj != null else c.color_visual,
			"max_hp": c.max_hp, "hp": c.current_hp,
			"max_mp": c.max_mp, "mp": c.current_mp,
			"max_en": c.max_energy, "en": c.current_energy,
			# DE DONDE SACAR SU SPRITE. Viaja la ruta de su .tres y la 't' de su variante, que son
			# dos datos minusculos y con eso el compañero carga el mismo bicho por su cuenta. Sin
			# esto, en su pantalla la pelea entera serian cuadrados de color.
			"spr": IdsRed.de(c.sprite_res), "spr_t": c.sprite_t,
			# SI ES UN JEFE: lo unico que necesita el espejo para poner la musica que toca. La deducia
			# de sus propios _active_enemies, que estando de espejo estan vacios (los bichos los lleva
			# la maquina que ejecuta), asi que unirse a la pelea de un jefe sonaba a pelea de rata.
			"jefe": c.es_jefe,
			# UNA CRIA QUE AUN NO SE HA FORMADO (13/10, C3): el espejo la esconde desde que llega hasta que le llega su
			# vuelo (si no, salia formada en el sitio de quien la suelta y se iba andando). Las ya formadas no: al que se
			# une a media pelea se le enseñan.
			"cria": _cria_sin_formar(c),
			# SI ES UN MUTANTE. Va por la misma razon que "jefe": el espejo no tiene el nodo del mundo
			# del que sale esta bandera, asi que sin mandarla el que se une a la pelea veia un bicho
			# corriente -- sin aura, sin tinte y del tamaño normal -- pegando como un mini-jefe. El
			# nombre ya le llegaba con el "mutante" puesto, y eso hacia la mentira mas rara todavia.
			"mut": c.mutante,
			"mutid": String(c.mutacion),
			"mutg": c.grado_mut,
			# DE QUIEN ES el aliado, para colocarlo en su puesto de la formacion (ver _fila_visual_aliados).
			"uidf": c.uid_formacion,
			# (18/11) SI LLEVA ECOLOCALIZACION a 5 piezas: en su turno, el espejo tiene que ensenarle y dejarle elegir a los
			# enemigos En las sombras (Combatant.ve_sombras lee el set de quien tiene el turno, y aqui eso es un maniqui).
			"eco": c.runa_eco,
			# EL EQUIPO Y EL ASPECTO del aliado, para que el espejo pueda montarle el muñeco. Los
			# enemigos viajan con su sprite (spr/spr_t) y por eso SI se veian; los aliados no llevaban
			# nada y salian de cuadrado de color con la cara pegada. Ver Game.escaparate.pj_de_dict.
			"pj": Game.escaparate.pj_a_dict(pj) if pj != null else {}})
		# QUE CUERPO DEL MAPA ES, para el combate en el mapa: un aliado es "el personaje k del jugador
		# peer" y un bicho es su id de red. Con eso cada maquina encuentra el cuerpo en SU mundo
		# (ver combat_tactico.cuerpo_de). Van siempre: son tres enteros y la pantalla de fila los ignora.
		out[-1].merge(_pantalla.turno_mapa.direccion_red(c))
	return out


# ESPEJO: llega un roster nuevo porque ALGUIEN HA ENTRADO en la pelea (un refuerzo enemigo, una
# invocacion, el compañero de otro humano). No se reconstruye la pantalla: se RECONCILIA fila por
# fila, que es mucho mas barato y ademas conserva la seleccion, el log y los marcadores que ya
# estaban. Dos casos por indice:
#   - no tengo esa fila -> combatiente nuevo (bloque + marcador de turnos);
#   - la tengo con OTRO nombre -> el anfitrion reutilizo el hueco de un cadaver (ver _meter_enemigo):
#     se sustituye el maniqui y se reenciende su bloque.
func aplicar_roster(roster: Dictionary) -> void:
	if not _pantalla._espejo:
		return
	_rev_pedida = false
	_rev = int(roster.get("rev", _rev))
	# Lo PRIMERO: las altas de abajo montan fichas que buscan su cuerpo por el roster nuevo.
	_pantalla.turno_mapa.roster_red = roster
	# Los aliados solo crecen por el final (nunca se reordenan ni se reutilizan huecos: el cruce por
	# indice con las fichas de Game depende de ello), asi que basta con dar de alta los que faltan.
	var mios: Array = roster.get("aliados", [])
	for i in range(_pantalla._aliados.size(), mios.size()):
		var c: Combatant = _maniqui_de_fila(mios[i])
		_pantalla._aliados.append(c)
		_pantalla._gauge[c] = 0.0
		_pantalla.altas._anadir_bloque_aliado(c)
		if _pantalla._timeline != null:
			_pantalla._timeline.anadir(c, _pantalla._color_de(c), _pantalla._material_de(c), "")
	# LOS QUE SE HAN IDO POR SU PIE, fuera de la fila (y los que VUELVEN, de vuelta a ella). Aqui no
	# hay motor de huidas que lo decida: llega resuelto del anfitrion, igual que los chips de estado.
	# El maniqui tambien se cambia si el hueco lo estrena otro (un reingreso trae un Combatant nuevo,
	# con su uid nuevo), que es lo que hace que el nombre vuelva a ser el suyo y no el "(2)" de antes.
	for i in mini(_pantalla._aliados.size(), mios.size()):
		var d: Dictionary = mios[i]
		if int(d.get("uid", 0)) != int(_uid.get(_pantalla._aliados[i], -1)):
			var nuevo: Combatant = _maniqui_de_fila(d)
			_pantalla._gauge.erase(_pantalla._aliados[i])
			_pantalla._huidos.erase(_pantalla._aliados[i])
			_pantalla._aliados[i] = nuevo
			_pantalla._gauge[nuevo] = 0.0
		_pantalla._aliados[i].runa_eco = bool(d.get("eco", false))   # (18/11) si se lo pone o se lo quita
		var fuera: bool = bool(d.get("huido", false))
		if fuera:
			_pantalla._huidos[_pantalla._aliados[i]] = true
		else:
			_pantalla._huidos.erase(_pantalla._aliados[i])
		if i < _pantalla._bloques_aliados.size():
			var col: Control = (_pantalla._bloques_aliados[i] as Dictionary).get("columna")
			if col != null and is_instance_valid(col):
				col.visible = not fuera
	var filas: Array = roster.get("enemigos", [])
	for i in filas.size():
		var d: Dictionary = filas[i]
		# Por UID, no por nombre: los enemigos no se desambiguan, asi que comparando el nombre un
		# Slime que relevaba a un Slime muerto pasaba por "el mismo" y su bloque se quedaba apagado
		# (gris y sin poder clicarlo) para el resto de la pelea.
		if i < _pantalla._enemies.size() and int(d.get("uid", 0)) == int(_uid.get(_pantalla._enemies[i], -1)):
			continue   # el mismo de siempre: sus numeros ya los trae la instantanea
		var c: Combatant = _maniqui_de_fila(d)
		if i < _pantalla._enemies.size():
			# Hueco de cadaver reestrenado: fuera el viejo del marcador, y su bloque se reenciende.
			if _pantalla._timeline != null:
				_pantalla._timeline.quitar(_pantalla._enemies[i])
			_pantalla._gauge.erase(_pantalla._enemies[i])
			# (09/10) Su cuerpo se muere y se desvanece YA: si el hueco se reestrena antes de que llegue su apagado
			# (combat_espejo._toca_apagar espera a los impactos), el cadaver se quedaba de pie el resto de la pelea.
			if _pantalla.tactico:
				_pantalla.turno_mapa.morir_en_mapa(_pantalla._enemies[i])
			_pantalla._enemies[i] = c
			_pantalla.altas._revivir_bloque(i, c)
		else:
			_pantalla._enemies.append(c)
			var b: Dictionary = _pantalla.figuras._crear_bloque(c, i + 1, i)
			_pantalla._bloques.append(b)
			_pantalla._bloques_box.add_child(b["columna"])
		_pantalla._gauge[c] = 0.0
		if _pantalla._timeline != null:
			_pantalla._timeline.anadir(c, c.color_visual, null, str(i + 1))
		if bool(d.get("cria", false)) and _pantalla.tactico:
			_pantalla.turno_mapa.cria_por_llegar(c)
	# battle_enemies es una referencia COMPARTIDA (la usa el escudo del Rey Slime para contar
	# slimes vivos): al cambiar la lista hay que repartirla otra vez.
	for e in _pantalla._enemies:
		e.battle_enemies = _pantalla._enemies
	# El roster puede haber traido bichos nuevos: si ya no caben a su ancho, se encogen todos.
	_pantalla.altas._recomponer_fila_enemigos()
	_pantalla._update_hp()
	# ...y uno de ellos puede ser un JEFE que entra a mitad. En la maquina que ejecuta la pelea de
	# esto se encarga Game.en_pelea.unir_enemigo_al_combate; el espejo se entera por aqui, que es su UNICA via
	# de altas.
	for e in _pantalla._enemies:
		if e.es_jefe and e.is_alive():
			Musica.cambiar_cima("jefe")
			break


# LA INSTANTANEA: lo que cambia turno a turno. Va del que ejecuta la pelea a los espejos. Solo
# lleva numeros y de quien es el turno; el resto (barras, colores, orden) ya lo tienen montado.
#
# EL REGISTRO VIAJA POR TROZOS NUEVOS, NO ENTERO. Cada instantanea lleva las frases escritas desde la
# anterior ("log") y cuantas lleva la pelea en total ("logn"); el espejo AÑADE las que le faltan.
# Antes mandaba las 12 ultimas lineas y el espejo SUSTITUIA su registro por ellas: nunca se veia mas
# de eso, y una Descarga en area (18 frases) se comia todo lo anterior -"de repente se pierde todo
# lo de arriba" (playtest del 15/09)-. Entero no puede ir: sin tope, una pelea larga seria un
# paquete enorme en cada repintado.
#
# Si al espejo le falta un trozo (se unio a mitad, o entre dos instantaneas se escribieron mas de
# _LOG_TROZO_MAX frases) lo ve por la numeracion y pide el registro entero UNA vez (aplicar_instantanea).
const _LOG_TROZO_MAX := 60
var _log_enviadas: int = 0       # ANFITRION: frases que ya salieron en alguna instantanea
var _log_recibidas: int = 0      # ESPEJO: frases de la pelea que ya tengo (las mias propias no cuentan)
var _log_pedido: bool = false    # ESPEJO: ya he pedido el registro entero y aun no ha llegado

func instantanea() -> Dictionary:
	# 'vel' va en CADA instantanea (no solo en el roster) para que si el dueño la cambia a mitad de
	# pelea, al que la espeja le cambie sola. Es un float: sale mas barato que un aviso aparte.
	return {"a": _valores(_pantalla._aliados, true), "e": _valores(_pantalla._enemies),
		"turno": _pantalla._aliados.find(_pantalla._player), "log": _trozo_log(),
		"logn": _pantalla._log_lines.size(), "fin": _pantalla._state == _pantalla.State.FINISHED,
		"huida": _pantalla._acabo_huyendo,   # (26/10) acabo porque huisteis: lo mira Game._aplicar_huida
		"rev": _rev, "vel": _pantalla._vel_pelea,
		# Los CIRCULOS MAGICOS (26/09): quien recita, que magia y cuantas frases, y como acabaron los ultimos.
		"circ": _pantalla.turno_mapa.circulos_para_red() if _pantalla.tactico else {}}


# Las frases escritas desde la ultima instantanea (como mucho _LOG_TROZO_MAX, las ultimas).
func _trozo_log() -> Array:
	var n: int = _pantalla._log_lines.size()
	var desde: int = maxi(_log_enviadas, n - _LOG_TROZO_MAX)
	_log_enviadas = n
	return _pantalla.registro.trozo_codificado(desde, n)   # con el grupo de cada frase (combat_registro.gd)


# ESPEJO: añade lo que falte de un trozo que acaba en la frase 'total'. Si hay hueco, pide el entero.
func _aplicar_trozo_log(trozo: Array, total: int) -> void:
	var primera: int = total - trozo.size()   # numero de la primera frase del trozo
	if primera > _log_recibidas:
		if not _log_pedido:
			_log_pedido = true
			Net.peleas.pedir_log_pelea()
		return
	for i in range(_log_recibidas - primera, trozo.size()):
		_pantalla._pintar_linea_log(String(trozo[i]))
	_log_recibidas = maxi(_log_recibidas, total)


# ESPEJO: me llega el registro entero (lo pedi por un hueco). Sustituye al mio: las frases propias
# del espejo (el aviso de "elige frase", por ejemplo) se pierden, y da igual, ya no son de ahora.
func aplicar_log_entero(lineas: Array) -> void:
	_log_pedido = false
	_pantalla._rehacer_log(lineas)
	_log_recibidas = lineas.size()


# Lo que cambia de un combatiente entre instantaneas: sus tres barras y sus ESTADOS. Los estados van
# como pares [texto, tooltip] ya resueltos (ver _chips_de): en el espejo no hay motor de estados, y
# sin esto los debuffs de los demas eran invisibles alli.
#
# Y LOS MAXIMOS. Antes solo viajaban en el ROSTER (una vez, al montar la pelea), asi que el espejo se
# quedaba congelado con el maximo del principio: en cuanto alguien lanzaba Guardia de carne -que
# DUPLICA max_hp en vivo- uno veia "130/150" y el otro "130/75", con la barra roja desbordada. Son
# tres numeros mas por combatiente y ahorran una clase entera de desincronizacion.
func _valores(lista: Array, aliados: bool = false) -> Array:
	var out: Array = []
	for c in lista:
		# Los campos 8 y 9 son las CARGAS DE FOCO y los COOLDOWNS. Van aqui y no en el roster porque
		# cambian turno a turno (se ganan y se gastan peleando), igual que la vida. Son las otras dos
		# puertas que mira la barra de habilidades, y sin ellas el espejo pintaba habilitado lo que el
		# anfitrion iba a rechazar -> salia un BASICO. Era el "uso una habilidad y se tira un basico".
		#
		# Los cooldowns van por RUTA y solo los que estan corriendo: casi siempre es un dict vacio, asi
		# que no engorda el paquete en el caso normal.
		# El campo 9, solo de ALIADOS: los numeros de su ficha de detalle (ver CombateDetalle.numeros_aliado).
		# El maniqui del espejo no tiene de donde sacarlos y pintaba "Defensa 0" aunque peleara con la suya.
		# El campo 10 son LAS PUERTAS (Silencio y Enraizado). Es la tercera cosa que mira la barra de
		# acciones, y era la que faltaba: los chips que van arriba son TEXTO ya pintado, asi que el
		# maniqui no tenia de donde saber que estaba silenciado y encendia Magia y Habilidad.
		out.append([c.current_hp, c.current_mp, c.current_energy, _pantalla.efectos._chips_de(c),
			c.max_hp, c.max_mp, c.max_energy, c.foco_cargas, _cds_activos(c),
			CombateDetalle.numeros_aliado(c) if aliados and not _pantalla._espejo else [],
			c.puertas(),
			# El campo 11, EL ESCUDO DE AGUA (set Marea, 09/10): lo que le queda, con lo que empezo y los estados que
			# ha parado. La burbuja y el tramo azul de la barra salen de aqui en el espejo (y sus ondas, de que baje).
			# (13/11) y si es el de la JAULA DE FARADAY (1/0): en el espejo se pinta violeta con nervios.
			[c.runa_escudo_agua, c.runa_escudo_max, c.runa_agua_paradas, 1 if c.escudo_es_jaula() else 0],
			# El campo 12, LA COSTRA DE AMBAR (el Tocon ambarino, 02/11): lo que le queda y con lo que empieza (su tramo en
			# la barra y la hoja sin ambar mientras esta rota salen de aqui en el espejo); y lo hinchada que va la
			# garrapata del ambar (su hoja).
			# Y las cargas de las arañas mutantes: lo que se ve de lo cargada que esta.
			# Y lo que le falta a la capa para volver (los puntos de encima: TacticoTrent).
			# (20/11) Y la FASE DE LA LUNA y la PACIENCIA del acechador mutante (la luna del cielo y sus puntos).
			# (20/11, prueba_mut_acechador_espejo) Y LO QUE CARGA (su id de red; -1 nada): en el espejo nadie lo ponia, y sin el
			# ni la luna temblaba mientras el Cazador carga la Caida ni se veia la pose de carga de ningun bicho.
			[c.costra, c.costra_max, c.hinchazon, c.cargas, c.carga_tope, c.costra_espera, c.costra_turnos, c.fase_luna,
				c.paciencia_carga, IdsRed.de_o_texto(c.charging) if c.charging != null else -1],   # (22/11) montada: texto
			# El campo 13, LOS ESTADOS (04/11, playtest: la rata 'en las sombras' se veia entera). El maniqui no tenia ninguno, y
			# todo lo que se pinta preguntandole a su estado (las sombras, el sigilo, la resina, la savia, la furia del rey...)
			# decia que no en el espejo, que es donde se juega de verdad: la pelea la lleva la sala.
			_estados_red(c),
			# El campo 14, QUIEN TE TIENE PROVOCADO (10/11, la Provocacion de tu personaje florecido): tu pantalla no deja
			# apuntar a otro mientras dure. Indice en _enemies, -1 nadie.
			_pantalla._enemies.find(_pantalla.objetivos.provocador_mio(c)) if aliados else -1,
			# El campo 15, LAS BARRAS DE CONTROL (01/12): [cargas, lo que pide] de cada control, en el orden de
			# StatusEffects.CONTROL. Viven en la maquina que lleva la pelea; sin esto las barras del espejo salian vacias.
			_barras_red(c)])
	return out


func _barras_red(c: Combatant) -> Array:
	var out: Array = []
	for id in StatusEffects.CONTROL:
		out.append(c.cargas_control(id))
		out.append(c.umbral_control(id))
	return out


# Los estados de 'c' tal como viajan en la instantanea: [id, turnos, cargas].
func _estados_red(c: Combatant) -> Array:
	var out: Array = []
	for e in c.statuses:
		# (20/11) Y SU NUMERO: la fase del set Noche de luna va en la magnitud (y el de los demas, en su ficha del espejo).
		out.append([e.id(), e.turns, e.stacks, snappedf(e.magnitude, 0.01)])
	return out


# ESPEJO: los numeros de la ficha de detalle de un aliado tal como los calculo quien ejecuta la pelea.
var _numeros_espejo: Dictionary = {}

func numeros_de(c: Combatant) -> Array:
	return _numeros_espejo.get(c, [])


# Los cooldowns que estan CORRIENDO, por el id de su habilidad (IdsRed). Los de 0 no se mandan: en el caso normal esto es
# un dict vacio y no engorda la instantanea, que sale en cada repintado.
func _cds_activos(c: Combatant) -> Dictionary:
	var out: Dictionary = {}
	for ab in c.ability_cooldowns:
		var turnos: int = int(c.ability_cooldowns[ab])
		if turnos > 0 and ab != null and not String(ab.resource_path).is_empty():
			out[IdsRed.de_o_texto(ab)] = turnos   # (22/11) la montada con sus nodos, en texto
	return out


# Corre en el ESPEJO: vuelca los numeros recibidos en sus combatientes de escaparate y repinta.
func aplicar_instantanea(snap: Dictionary) -> void:
	if not _pantalla._espejo:
		return
	# ¿Me he perdido un ALTA? (un refuerzo enemigo, un aliado que se unio, una invocacion). La
	# instantanea solo trae numeros, asi que sin esto las filas de mas se descartaban EN SILENCIO
	# -era el bug de "no veo los enemigos que se añaden"-. La revision lo delata y pido el roster
	# entero UNA vez; mientras llega, los numeros que si cuadran se siguen pintando.
	# LA VELOCIDAD LA MANDA QUIEN EJECUTA. El boton del espejo no la cambia aqui: se la PIDE (ver
	# Net.peleas.pedir_velocidad) y llega de vuelta por aqui. Asi las pantallas van al mismo ritmo y
	# nadie ve un turno resuelto mientras el otro lo sigue animando.
	var vel: float = float(snap.get("vel", _pantalla._vel_pelea))
	if not is_equal_approx(vel, _pantalla._vel_pelea):
		_pantalla._aplicar_velocidad(vel)
	var rev: int = int(snap.get("rev", _rev))
	if rev != _rev and not _rev_pedida:
		_rev_pedida = true
		Net.peleas.pedir_roster_pelea()
	_volcar(_pantalla._aliados, snap.get("a", []))
	if _pantalla.tactico and snap.get("circ") is Dictionary:
		_pantalla.turno_mapa.aplicar_circulos_red(snap["circ"])
	_volcar(_pantalla._enemies, snap.get("e", []))
	_apagar_caidos()
	var t: int = int(snap.get("turno", -1))
	if t >= 0 and t < _pantalla._aliados.size():
		_pantalla._player = _pantalla._aliados[t]
	if snap.has("log"):
		_aplicar_trozo_log(snap["log"], int(snap.get("logn", 0)))
	if bool(snap.get("fin", false)):
		_pantalla._state = _pantalla.State.FINISHED
		_pantalla._acabo_huyendo = bool(snap.get("huida", false))
		# Igual que en _end(): cuando se haya visto el ultimo golpe (ver mostrar_continuar).
		_pantalla.mostrar_continuar()
		_pantalla._ocultar_cajas()
	_pantalla._update_hp()


# --- TRASPASO DE LA PELEA (hito 5.4-C) -------------------------------------------------------
#
# La pelea la EJECUTA una maquina. Si esa se va (su jugador huye, o se le corta la conexion) la
# pelea NO se cierra: se TRASPASA a otro que este dentro y sigue donde estaba.
#
# La clave para que esto no sea un monstruo: casi todo el Combatant es DERIVADO (sale de la ficha
# y del equipo, o del EnemyData), asi que el que la recoge lo RECONSTRUYE con el camino de siempre
# —_abrir_pelea + unir_aliado_al_combate— y aqui solo viaja lo VOLATIL, lo que no se puede deducir:
# vida, mana, aguante, estados, cargas, cooldowns, imbuicion, barras de ATB y conjuros a medias.

# Lo que lleva un combatiente encima y no se puede reconstruir de su ficha.
func _volatil(c: Combatant) -> Dictionary:
	var estados: Array = []
	for e in c.statuses:
		estados.append([e.id(), e.turns, e.stacks, e.magnitude, e.mult_override, e.fresh, e.extras])
	var cds: Dictionary = {}
	for ab in c.ability_cooldowns:
		if ab != null and not String(ab.resource_path).is_empty():
			cds[String(ab.resource_path)] = int(c.ability_cooldowns[ab])
	# El FOCO tambien: se gana y se gasta dentro de la pelea, asi que no se puede deducir de la ficha
	# —que es el criterio de esta funcion— y sin el, traspasar la pelea le regalaba al que la recoge
	# las cargas que ya tenia puestas (o se las quitaba). Faltaba desde siempre; se vio tirando del
	# hilo del "uso una habilidad y sale un basico", que era este mismo campo por otra puerta.
	# COBERTURA: los turnos y A QUIEN, como INDICE en _aliados y nunca como referencia -- igual que
	# hace el casteo con su destinatario unas lineas mas abajo. Un Combatant no cruza la red; lo que
	# no se copia campo a campo se pierde SOLO en multi, y en silencio.
	# El re-enlace no se puede hacer aqui: al reconstruir el aliado 0 su protector puede no existir
	# todavia. Lo cierra _reenlazar_coberturas, en una segunda pasada. Ver retomar().
	return {"hp": c.current_hp, "mp": c.current_mp, "en": c.current_energy, "foco": c.foco_cargas,
		"impulso": [c.impulso, c.impulso_ok],   # (02/12) el del mandoble
		"tiro": [c.quieto_turno, c.firme_turnos, c.afianzado, c.extra_huida, c.carga_golpes],   # (03/12) el arco y la ballesta
		"provocar": c.provocar_turnos, "estados": estados, "cd": cds,
		# A QUIEN tiene provocado (10/10): por INDICE de enemigo, como la cobertura. Sin esto, al traspasar la pelea el que
		# la recoge veia la Provocacion pero sin nadie provocado.
		# (10/11) los de un ENEMIGO (tu personaje florecido) son de los tuyos: indice en _aliados.
		"provocados": c.provocados.map(func(x): return (_pantalla._aliados if _pantalla._enemies.has(c) else _pantalla._enemies).find(x)),
		# La cura cortada por la luz (la aberracion, 30/09): sus grietas se ven en todas las maquinas.
		"regen_cortada": c.regen_cortada,
		"ablandado": c.ablandado, "cocido": c.cocido,
		# SU TABLA DE AMENAZA (30/09), como la cobertura: por INDICE de aliado, nunca la referencia.
		"amenaza": _amenaza_por_indice(c),
		"cubre": [_pantalla._aliados.find(c.protegiendo_a) if c.protegiendo_a != null else -1,
			c.proteger_turnos],
		"carga": [String(c.charging.resource_path) if c.charging != null else "", c.charge_left, c.retrasando],
		"imbue": [c.imbue_elemento, c.imbue_pct, c.imbue_usos, c.imbue_cuerpo,
			c.imbue_estado, c.imbue_prob, c.imbue_prob_doble, c.imbue_por_destreza, c.imbue_prisma,
			c.imbue_tope, c.imbue_reparto, c.imbue_extra_estado, c.imbue_extra_prob]}


func _amenaza_por_indice(c: Combatant) -> Dictionary:
	var out: Dictionary = {}
	for k in c.amenaza.keys():
		var i: int = _pantalla._aliados.find(k)
		if i >= 0:
			out[i] = float(c.amenaza[k])
	return out


func _aplicar_volatil(c: Combatant, v: Dictionary) -> void:
	if c == null or v.is_empty():
		return
	c.current_hp = float(v.get("hp", c.current_hp))
	c.current_mp = float(v.get("mp", c.current_mp))
	c.current_energy = float(v.get("en", c.current_energy))
	c.foco_cargas = int(v.get("foco", c.foco_cargas))
	var ti = v.get("tiro", [])
	if ti is Array and (ti as Array).size() >= 5:
		c.quieto_turno = int(ti[0])
		c.firme_turnos = int(ti[1])
		c.afianzado = bool(ti[2])
		c.extra_huida = float(ti[3])
		c.carga_golpes = int(ti[4])
	var imp = v.get("impulso", [])
	if imp is Array and imp.size() >= 2:
		c.impulso = int(imp[0])
		c.impulso_ok = bool(imp[1])
	c.provocar_turnos = int(v.get("provocar", 0))
	var pv = v.get("provocados", [])
	if pv is Array and (_pantalla._aliados.has(c) or _pantalla._enemies.has(c)):
		var de: Array = _pantalla._aliados if _pantalla._enemies.has(c) else _pantalla._enemies
		c.provocados.clear()
		for idx in pv:
			if int(idx) >= 0 and int(idx) < de.size():
				c.provocados.append(de[int(idx)])
	c.regen_cortada = int(v.get("regen_cortada", c.regen_cortada))
	c.ablandado = int(v.get("ablandado", c.ablandado))
	c.cocido = int(v.get("cocido", c.cocido))
	# La tabla de amenaza: los aliados ya estan montados cuando llegan los enemigos (retomar los hace antes).
	var am = v.get("amenaza", {})
	if am is Dictionary and not (am as Dictionary).is_empty():
		c.amenaza = {}
		for idx in am:
			var i: int = int(idx)
			if i >= 0 and i < _pantalla._aliados.size():
				c.amenaza[_pantalla._aliados[i]] = float(am[idx])
	# COBERTURA: aqui solo se apunta el indice en bruto; el puntero lo cierra _reenlazar_coberturas
	# cuando ya estan todos montados. Se guarda EN EL DICT y no en el Combatant para no dejar un
	# campo a medias en el que la redireccion pueda creerse.
	var cub: Array = v.get("cubre", [-1, 0])
	if cub.size() >= 2 and int(cub[1]) > 0 and int(cub[0]) >= 0:
		_pantalla._cobertura_pendiente[c] = int(cub[0])
		c.proteger_turnos = int(cub[1])
	else:
		_pantalla.objetivos._romper_cobertura(c)
	c.statuses.clear()
	for e in v.get("estados", []):
		var def: Dictionary = StatusEffects.def(int(e[0]))
		if def.is_empty():
			continue
		var inst := StatusEffects.Instance.new(def, int(e[1]), int(e[2]))
		inst.magnitude = float(e[3])
		inst.mult_override = float(e[4])
		inst.fresh = bool(e[5])
		if e.size() > 6 and e[6] is Dictionary:
			inst.extras = (e[6] as Dictionary).duplicate()   # (26/11) lo de los nodos, para su ficha
		c.statuses.append(inst)
	c.ability_cooldowns.clear()
	for ruta in v.get("cd", {}):
		var ab = Mejoras.cargar(String(ruta))
		if ab != null:
			c.ability_cooldowns[ab] = int(v["cd"][ruta])
	var carga: Array = v.get("carga", ["", 0])
	c.charging = Mejoras.cargar(String(carga[0]))
	c.charge_left = int(carga[1])
	c.retrasando = c.charging != null and carga.size() > 2 and bool(carga[2])   # el retraso (06/10)
	var imb: Array = v.get("imbue", [])
	if imb.size() >= 6:
		c.imbue_elemento = int(imb[0])
		c.imbue_pct = float(imb[1])
		c.imbue_usos = int(imb[2])
		c.imbue_cuerpo = bool(imb[3])
		c.imbue_estado = int(imb[4])
		c.imbue_prob = float(imb[5])
		# Los dos escalones y el escalado por Destreza (imbuicion de ARMA). Si no viajaran, al
		# rehacer una pelea guardada el veneno de la daga se quedaria en un solo escalon y medido por
		# Magia -- o sea, en nada, porque un picaro no tiene Magia.
		if imb.size() >= 8:
			c.imbue_prob_doble = float(imb[6])
			c.imbue_por_destreza = bool(imb[7])
		c.imbue_prisma = imb.size() >= 9 and bool(imb[8])
		c.imbue_tope = int(imb[9]) if imb.size() >= 10 else -1
		c.imbue_reparto = Array(imb[10]).duplicate() if imb.size() >= 11 else []
		c.imbue_extra_estado = int(imb[11]) if imb.size() >= 13 else -1
		c.imbue_extra_prob = float(imb[12]) if imb.size() >= 13 else 0.0
		# Y la AFINIDAD, que es la mitad de un manto (resistencias, inmunidades, aturdimiento).
		# Sin esto, quien llevara un Manto y volviera a una pelea guardada perdia todo el lado
		# defensivo aunque el chip siguiera diciendo 🛡: solo le quedaba el bonus de daño.
		if c.imbue_cuerpo and c.imbue_usos > 0:
			c.elemento = c.imbue_elemento
			c.elemento_intensidad = Elementos.INTENSIDAD_IMBUIDO
		else:
			c.elemento = Elementos.Elemento.NINGUNO
			c.elemento_intensidad = Elementos.INTENSIDAD_PURA


# LA PELEA PARA GUARDARLA (fase 6 de la BD): la de un jugador, entera, para seguirla al volver a cargar
# la partida: lo volatil de cada uno, que retomar() le vuelca encima a la pelea rehecha, con TODOS los aliados (son
# mios) y los enemigos marcados con "id_pelea", que su entrada en memoria_pisos lleva consigo: es lo que
# los reconoce al reconstruir el piso.
# EN LA SALA (etapa 3, paso 7) hay varias peleas por piso y las guardadas esperan a su dueño: cada una marca a los suyos
# a partir de su 'base' (la marca es base + hueco) y solo borra las de su tramo. Con base 0 (solo), todas.
# Cada aliado lleva su "dueno" (el peer que lo maneja; 0 = de esta maquina).
func estado_para_guardar(base: int = 0) -> Dictionary:
	for n in PisoVivo.nodos_de(_pantalla, &"enemy"):
		if is_instance_valid(n) and n.has_meta("id_pelea") 				and (base == 0 or (int(n.get_meta("id_pelea")) >= base and int(n.get_meta("id_pelea")) < base + 10)):
			n.remove_meta("id_pelea")   # de una pelea anterior: no puede confundirse con los de esta
	var als: Array = []
	for c in _pantalla._aliados:
		if _pantalla._huidos.has(c):
			continue
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		var fila: Dictionary = {"uid": String(pj.uid) if pj != null else "", "vol": _volatil(c),
			"gauge": float(_pantalla._gauge.get(c, 0.0)), "lentas": int(_pantalla._lentas.get(c, 0)),
			"defendiendo": bool(_pantalla._defendiendo.get(c, false)), "nombre": c.nombre,
			"dueno": int(_pantalla._dueno_aliado.get(c, 0))}
		if _pantalla._casteos.has(c):
			var dest = _pantalla._casteos[c].get("aliado")
			fila["casteo"] = [String((_pantalla._casteos[c]["spell"] as SpellData).resource_path),
				int(_pantalla._casteos[c]["idx"]), _pantalla._aliados.find(dest) if dest != null else -1,
				bool(_pantalla._casteos[c].get("pagado", false))]
		als.append(fila)
	var ens: Array = []
	for i in _pantalla._enemies.size():
		var e: Combatant = _pantalla._enemies[i]
		var nodo = _pantalla.pelea.enemigos[i] if i < _pantalla.pelea.enemigos.size() else null
		if not is_instance_valid(nodo):
			continue
		nodo.set_meta("id_pelea", base + i)
		ens.append({"id": i, "vivo": e.is_alive(), "invocado": _pantalla._slots_invocados.has(i),
			"vol": _volatil(e), "gauge": float(_pantalla._gauge.get(e, 0.0))})
	return {"aliados": als, "enemigos": ens, "log": _pantalla.registro.entero_codificado()}


# Corre al REHACER una pelea guardada (Net.peleas._rehacer), con la pantalla ya montada por el camino de siempre: le
# vuelca encima lo volatil de la pelea vieja. 'cs' son los combatientes de esta pantalla en el MISMO orden
# que estado.aliados; 'filas_e' las filas de los enemigos que SI han venido (los vivos), en el
# orden en que se le pasaron a _abrir_pelea, o sea el de _enemies.
func retomar(estado: Dictionary, cs: Array, filas_e: Array, texto := "La pelea sigue donde la dejasteis.") -> void:
	var als: Array = estado.get("aliados", [])
	for i in mini(cs.size(), als.size()):
		var c: Combatant = cs[i]
		if c == null:
			continue
		var fila: Dictionary = als[i]
		_aplicar_volatil(c, fila.get("vol", {}))
		_pantalla._gauge[c] = float(fila.get("gauge", 0.0))
		if int(fila.get("lentas", 0)) > 0:
			_pantalla._lentas[c] = int(fila["lentas"])
		if bool(fila.get("defendiendo", false)):
			_pantalla._defendiendo[c] = true
		# Un conjuro A MEDIAS no se pierde por cambiar de maquina: se sigue por la frase que iba.
		if fila.has("casteo"):
			var sp = Mejoras.cargar(String(fila["casteo"][0]))
			if sp != null:
				var cst: Array = fila["casteo"]
				var idest: int = int(cst[2]) if cst.size() > 2 else -1
				_pantalla._casteos[c] = {"spell": sp, "idx": int(cst[1]),
					"aliado": _pantalla._aliados[idest] if idest >= 0 and idest < _pantalla._aliados.size() else null,
					"pagado": bool(cst[3]) if cst.size() > 3 else false}
	# SEGUNDA PASADA: ya estan todos los aliados montados, asi que ahora los indices de cobertura
	# se pueden convertir en punteros. Antes no: al reconstruir el primero, su protector todavia
	# no existia.
	_pantalla.objetivos._reenlazar_coberturas()
	for i in mini(_pantalla._enemies.size(), filas_e.size()):
		var e: Combatant = _pantalla._enemies[i]
		_aplicar_volatil(e, filas_e[i].get("vol", {}))
		_pantalla._gauge[e] = float(filas_e[i].get("gauge", 0.0))
		if bool(filas_e[i].get("invocado", false)):
			_pantalla._slots_invocados[i] = true   # los invocados no dan kill ni maná: la marca viaja
	_rev += 1
	# EL REGISTRO ENTERO se viene con la pelea: antes solo la ultima frase, y la pelea rehecha
	# (y todos sus espejos detras) seguia con un registro casi vacio. Los espejos que ya tenian hasta
	# aqui siguen por su numeracion; al que le falte algo lo pedira por el hueco.
	var log_viejo = estado.get("log", [])
	if log_viejo is Array:
		_pantalla._rehacer_log(log_viejo)
		_log_enviadas = (log_viejo as Array).size()
	_pantalla._set_log(texto)
	_pantalla._update_hp()
	_pantalla._update_timeline()


# --- TURNOS COMPARTIDOS (hito 5.4-C) ---------------------------------------------------------

# En que hueco de la fila esta un aliado (-1 si no esta). El indice es el idioma comun entre las dos
# maquinas: por el se dice de quien es el turno y a quien apunta un objeto.
func indice_de_aliado(c: Combatant) -> int:
	return _pantalla._aliados.find(c)


# Apunta que ese aliado es de otro humano: cuando le toque, se le pedira a el la accion.
func marcar_dueno(c: Combatant, peer: int) -> void:
	if c != null and peer != 0:
		_pantalla._dueno_aliado[c] = peer


# Corre en EL ESPEJO: me toca mover a mi personaje. Se enseña la barra de acciones de siempre.
func turno_mio(idx: int, seq: int = 0, radio: float = 0.0, preps: Array = [], margen: float = 0.0) -> void:
	if not _pantalla._espejo or idx < 0 or idx >= _pantalla._aliados.size():
		return
	# YA CONTESTE A ESTA MISMA PETICION. Es el reenvio del heartbeat cruzandose con mi respuesta:
	# el anfitrion todavia no la ha procesado y me repite lo mismo. Volver a pintar la barra de
	# acciones aqui era el origen del turno robado (ver _pet_seq): el jugador elegia por segunda vez
	# y esa segunda respuesta acababa consumiendo el turno de otro. Con el numero se reconoce el eco.
	if seq != 0 and seq == _seq_contestada:
		_pantalla._traza_add("me repiten la #%d, que YA conteste: la ignoro" % seq)
		return
	if seq != 0:
		_seq_espejo = seq
	# REPETICION del anfitrion (ver _heartbeat_remoto): si YA estoy eligiendo para este mismo
	# personaje, no se toca nada — resetear los menus a media eleccion seria peor que el bug. Si en
	# cambio ya habia contestado (o nunca me llego el turno), esto lo recupera.
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla._player == _pantalla._aliados[idx]:
		return
	_pantalla._traza_add("ME TOCA (#%d) con %s" % [seq, _pantalla._aliados[idx].nombre])
	_pantalla._player = _pantalla._aliados[idx]
	# El maniqui solo trae lo que se PINTA, asi que no tiene ni habilidades ni hechizos y los
	# submenus salian vacios ("solo deja hacer basicos"). Se los pongo desde MI PROPIA ficha —la de
	# ESTE hueco, que puede ser mi lider o un acompañante mio—: aqui solo sirven para ELEGIR, quien
	# lo resuelve es el anfitrion. La vida, el mana y la energia NO se tocan: manda su instantanea.
	var mio: PersonajeData = Net.peleas.mi_pj_en_pelea(idx)
	var real: Combatant = Game.ficha.crear_player_combatant(mio) if mio != null else null
	if real != null:
		_vestir_maniqui(_pantalla._player, real)
	_pantalla._state = _pantalla.State.WAITING_PLAYER
	# Las preparaciones ya hechas este turno (Cargar, Untar): recortan el menu y, en el mapa, el turno SIGUE
	# desde donde empezo (no se vuelve a andar el radio entero desde donde lo he dejado).
	_pantalla._preps_turno = preps.duplicate()
	_pantalla.turno_mapa._margen_red = margen
	_pantalla._mostrar_acciones()
	# EN EL MAPA: a andar, con el radio que me manda quien lleva la pelea. El cuerpo es el MIO, el de
	# verdad; su posicion la ven los demas por el canal del jugador.
	if _pantalla.tactico:
		_pantalla.turno_mapa.empezar_turno(_pantalla._player, radio, not preps.is_empty())


# ESPEJO: le pone al maniqui todo lo que la barra de acciones necesita para ELEGIR, copiado del
# combatiente de VERDAD (el que monta Game.ficha.crear_player_combatant con mi ficha y mi equipo).
#
# TODO LO QUE LOS MENUS CONSULTEN VA AQUI. El maniqui nace con lo minimo (ver _maniqui_de_fila) y
# cada campo que falte no da error: devuelve su valor por defecto y MIENTE en silencio. Asi se
# perdio el DUAL — sin `ability_hands`, ability_hand_indices devuelve [0] y toda la pantalla se
# calculaba a UNA mano: Rafaga a 48 EN en vez de 70, el tooltip con 2 golpes en vez de 4, y la
# puerta de energia dejando pulsar con 48 (el anfitrion la rechazaba y la pelea se quedaba colgada).
#
# La vida, el mana y la energia NO se tocan: de eso manda la instantanea del anfitrion.
func _vestir_maniqui(m: Combatant, real: Combatant) -> void:
	m.abilities_combate = real.abilities_combate
	m.spells = real.spells
	m.magic_amp = real.magic_amp
	m.mana_reduccion = real.mana_reduccion
	# Las MANOS del loadout (dual): set_hands va ANTES de motion_value porque activa la mano 0 y
	# pisa motion_value/ataque_arma/etc. con los de esa mano (que es la principal: mismo valor).
	m.set_hands(real.hands)
	m.ability_hands = real.ability_hands
	m.motion_value = real.motion_value
	# LAS CARGAS DE FOCO Y LOS COOLDOWNS NO SE COPIAN DE AQUI, y es a proposito.
	#
	# 'real' es un Combatant recien creado con la ficha, o sea que su foco vale 0 y su tabla de
	# cooldowns esta VACIA (crear_player_combatant no los siembra: los pone _abrir_pelea /
	# unir_aliado_al_combate despues). Copiarlos de aqui no era medio arreglo, era pintar ceros:
	# el espejo enseñaba TODAS las habilidades listas, pulsabas una que en el anfitrion estaba en
	# cooldown, y alli se rechazaba y salia un BASICO. El mismo agujero que el dual y que el foco,
	# tres veces seguidas y siempre igual: un campo que el maniqui no tiene devuelve su valor por
	# defecto y MIENTE en silencio.
	#
	# Los dos se ganan y se gastan DENTRO de la pelea, asi que cambian turno a turno: viajan en la
	# INSTANTANEA, como la vida (ver _valores, campos 8 y 9).


# LE PIDO ALGO A UN REMOTO (su turno, una frase, el disparo) y me quedo esperando. Se recuerda QUE
# le pedi para poder REPETIRSELO si no contesta: ver _heartbeat_remoto. Un turno remoto perdido
# congelaba la pelea entera para todos.
func _pedir_a_remoto(dueno: int, pet: Dictionary) -> void:
	_pantalla._esperando_a = dueno
	# CADA peticion lleva su numero. Es lo que permite luego distinguir su respuesta de una respuesta
	# rezagada a algo que le pedi antes (ver _pet_seq y aplicar_accion_remota).
	_pet_seq += 1
	pet["seq"] = _pet_seq
	_peticion_pendiente = pet
	_espera_acum = 0.0
	_reenvios = 0
	_pantalla._traza_add("PIDO #%d '%s' al peer %d (para %s)" % [
		_pet_seq, String(pet.get("tipo", "?")), dueno,
		_pantalla._player.nombre if _pantalla._player != null else "?"])
	_enviar_peticion()


func _enviar_peticion() -> void:
	if _pantalla._esperando_a == 0 or _peticion_pendiente.is_empty():
		return
	var pet: Dictionary = _peticion_pendiente
	var seq: int = int(pet.get("seq", 0))
	match String(pet.get("tipo", "")):
		"accion":
			Net.peleas.pedir_accion(_pantalla._esperando_a, int(pet.get("idx", 0)), seq,
				float(pet.get("radio", 0.0)), pet.get("preps", []) as Array, _pantalla.pelea,
				float(pet.get("margen", 0.0)))
		"frase":
			Net.peleas.pedir_frase(_pantalla._esperando_a, int(pet.get("idx", 0)), pet.get("opciones", []),
				String(pet.get("nombre", "")), int(pet.get("largo", 1)), seq, _pantalla.pelea, String(pet.get("apuntar", "")))
		"disparo":
			Net.peleas.pedir_disparo(_pantalla._esperando_a, String(pet.get("nombre", "")), seq, _pantalla.pelea,
				bool(pet.get("reelegir", false)), String(pet.get("apuntar", "")))
		"soltar":
			Net.peleas.pedir_soltar(_pantalla._esperando_a, String(pet.get("nombre", "")), seq, _pantalla.pelea)


# Deja de esperar (llego su respuesta, o se fue).
func _fin_de_espera() -> void:
	_pantalla._esperando_a = 0
	_peticion_pendiente = {}
	_espera_acum = 0.0
	_reenvios = 0


# HEARTBEAT: mientras espero a un remoto, le repito la peticion cada REENVIO_TURNO. Si su pantalla
# no llego a mostrarle el turno (o su respuesta se perdio), esto lo despierta; y si ya esta
# eligiendo, el reenvio se ignora al otro lado y no le molesta. Sin esto, cualquier mensaje perdido
# dejaba la pelea muerta: el ATB esta congelado esperando a alguien que no va a contestar.
func _heartbeat_remoto(delta: float) -> void:
	if _pantalla._esperando_a == 0 or _pantalla._state != _pantalla.State.WAITING_PLAYER or _peticion_pendiente.is_empty():
		_espera_acum = 0.0
		return
	_espera_acum += delta
	if _espera_acum < REENVIO_TURNO:
		return
	_espera_acum = 0.0
	# ¿Se le ha caido la conexion? En su rato de cortesia lo pedido se resuelve solo (fase 5 de la BD).
	if Net.peleas.esta_caido(_pantalla._esperando_a):
		_pantalla.caido_de_la_red(_pantalla._esperando_a)
		return
	# ¿Sigue en la pelea? Si se fue, sus personajes salen y la pelea continua (no se espera a un
	# fantasma). Si sigue, se le repite lo que le pedi.
	if not Net.peleas.esta_en_mi_pelea(_pantalla._esperando_a, _pantalla.pelea):
		var quien: int = _pantalla._esperando_a
		_fin_de_espera()
		_pantalla.sacar_a(quien)
		return
	# EL LOG, SIN RUIDO (09/10, logs del 08/10: 254 lineas en los trabajadores, y todas eran gente pensando: ninguna
	# peticion se perdio). Se repite igual cada REENVIO_TURNO, pero se escribe la primera vez y luego cada
	# REENVIOS_POR_LINEA, con lo que lleva esperando.
	_reenvios += 1
	if _reenvios == 1 or _reenvios % REENVIOS_POR_LINEA == 0:
		print("[combate] repito la peticion a %d (%s #%d): lleva %.0f s sin contestar" % [
			_pantalla._esperando_a, String(_peticion_pendiente.get("tipo", "?")),
			int(_peticion_pendiente.get("seq", 0)), REENVIO_TURNO * _reenvios])
	_pantalla._traza_add("REENVIO #%d '%s' al peer %d (sin respuesta en %.0fs)" % [
		int(_peticion_pendiente.get("seq", 0)), String(_peticion_pendiente.get("tipo", "?")),
		_pantalla._esperando_a, REENVIO_TURNO])
	_enviar_peticion()


# Corre en EL ANFITRION: ha llegado la accion que eligio el dueño. Se ejecuta como si la hubiera
# pulsado aqui, reusando las mismas funciones (asi el combate es UNO, sin reglas paralelas).
func aplicar_accion_remota(accion: Dictionary, emisor: int = 0) -> void:
	var tipo: String = String(accion.get("tipo", "?"))
	if _pantalla._espejo or _pantalla._state != _pantalla.State.WAITING_PLAYER or _pantalla._esperando_a == 0:
		# Descartarla EN SILENCIO era lo que dejaba el turno colgado sin dejar rastro. Ahora se dice,
		# y el heartbeat volvera a pedirsela si de verdad seguimos esperando.
		print("[combate] accion remota IGNORADA (%s): espejo=%s estado=%d esperando_a=%d" % [
			tipo, str(_pantalla._espejo), _pantalla._state, _pantalla._esperando_a])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: no estoy esperando (estado=%d, esperando_a=%d)" % [
			tipo, emisor, _pantalla._state, _pantalla._esperando_a])
		return

	# ¿ME CONTESTA A QUIEN LE PREGUNTE? Antes no se miraba, y eso es lo que convertia una respuesta
	# rezagada en un turno robado: llegaba la de un jugador cuando ya se esperaba a otro, se aplicaba
	# al _player de turno (que era del otro) y se consumia su turno sin que el hubiera elegido nada.
	if emisor != 0 and emisor != _pantalla._esperando_a:
		print("[combate] accion remota IGNORADA (%s): la manda el peer %d y yo espero al %d" % [
			tipo, emisor, _pantalla._esperando_a])
		_pantalla._traza_add("DESCARTO '%s': viene del peer %d y espero al %d (respuesta de otro)" % [
			tipo, emisor, _pantalla._esperando_a])
		return

	# ¿ME CONTESTA A LO QUE LE PREGUNTE, Y NO A LO DE ANTES? El numero de peticion lo distingue: una
	# respuesta con un numero viejo es un eco de un turno ya resuelto y hay que tirarla, no aplicarla.
	var seq_pet: int = int(_peticion_pendiente.get("seq", 0))
	var seq_res: int = int(accion.get("seq", 0))
	if seq_res != 0 and seq_pet != 0 and seq_res != seq_pet:
		print("[combate] accion remota IGNORADA (%s): responde a la #%d y la pendiente es la #%d" % [
			tipo, seq_res, seq_pet])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: responde a #%d y pido la #%d (rezagada)" % [
			tipo, emisor, seq_res, seq_pet])
		return

	# ¿Y ME CONTESTA LO QUE LE PREGUNTE? Un "atacar" retrasado cuando lo pendiente es una FRASE se
	# colaba por el `_:` de mas abajo y se resolvia como un ataque, saltandose el recitado.
	var pendiente: String = String(_peticion_pendiente.get("tipo", ""))
	if not _encaja_con_lo_pedido(tipo, pendiente):
		print("[combate] accion remota IGNORADA (%s): lo pendiente era '%s'" % [tipo, pendiente])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: lo pendiente era '%s' (no encaja)" % [
			tipo, emisor, pendiente])
		return

	# EN EL MAPA: donde dejo su personaje al elegir, sellado con esta misma respuesta. Se apunta YA,
	# antes de resolver nada, porque el golpe se resuelve desde ahi. Nunca tumba la accion: una
	# posicion rara se recorta, no se rechaza (ver turno_mapa.anotar_pos_remota).
	if _pantalla.tactico and accion.has("pos"):
		_pantalla.turno_mapa.anotar_pos_remota(_pantalla._player, accion.get("pos", []))

	# Y LAS PUERTAS SE MIRAN AQUI TAMBIEN. Una accion que llega por red no puede validarse solo en el
	# boton del otro lado: su pantalla es un espejo y puede ir un paso por detras (o llevar una version
	# donde esa puerta no existia). El Silencio se saltaba entero por aqui -- el invitado tiraba
	# habilidades silenciado y esta maquina se las resolvia sin rechistar.
	#
	# Las dos puertas son EXACTAMENTE las de _accion_disponible, ni una mas: bloquean EMPEZAR una
	# jugada, no terminar la que ya estaba en marcha. Un conjuro a medias se sigue recitando aunque te
	# silencien (aqui y en local: es la misma regla), o el invitado perderia el mana por un camino que
	# al de al lado no le pasa.
	# (Enraizado en el mapa no bloquea nada: solo clava en el sitio, ver combat._pasa_el_turno.)
	var bloqueada: bool = (tipo == "habilidad" and (_pantalla._player.silenciado()
			or (_pantalla._player.enraizado() and not _pantalla.tactico))) \
		or (tipo == "magia" and _pantalla._player.silenciado())
	# ENROSCADO (el ciempies, en el mapa): solo vale pasar; cualquier otra cosa se queda en forcejear.
	if _pantalla.tactico and _pantalla._player.enroscado() and tipo != "esperar":
		print("[combate] '%s' de %s rechazada: esta enroscado" % [tipo, _pantalla._player.nombre])
		_fin_de_espera()
		_pantalla._accion_esperar()
		return
	if bloqueada:
		print("[combate] '%s' de %s rechazada: esta silenciado o enraizado" % [tipo, _pantalla._player.nombre])
		_pantalla._traza_add("RECHAZO '%s' del peer %d: %s no puede (silencio/enraizado)" % [
			tipo, emisor, _pantalla._player.nombre])
		_fin_de_espera()
		_pantalla._accion_atacar()   # no se pierde el turno: el basico siempre esta (y enraizado, pasa)
		return
	_pantalla._traza_add("RECIBO #%d '%s' del peer %d -> la aplico a %s" % [
		seq_res, tipo, emisor, _pantalla._player.nombre if _pantalla._player != null else "?"])
	_fin_de_espera()
	var obj: int = int(accion.get("obj", -1))
	if obj >= 0 and obj < _pantalla._enemies.size():
		_pantalla._target_idx = obj
	match String(accion.get("tipo", "atacar")):
		"atacar":
			# EL BASICO TIENE SU CASO. Antes caia por el `_:` del final y se resolvia igual (es lo que
			# hace ese saco roto), pero soltando el aviso de "tipo desconocido" — 134 en una sesion del
			# playtest del 19/09. Y ese aviso esta puesto para delatar que las dos maquinas llevan
			# versiones distintas: con 134 falsos no delata nada.
			# EN EL MAPA, su pantalla le dejo pegar con lo que veia. Si con la posicion sellada no llega,
			# se apunta y se resuelve igual: nunca se rechaza un turno (congelaria la pelea).
			if _pantalla.tactico and not _pantalla.turno_mapa.llega(_pantalla._player, _pantalla._objetivo()):
				_pantalla._traza_add("ATACAR de %s FUERA DE ALCANCE aqui (hueco %.0f, alcance %.0f): lo resuelvo igual" % [
					_pantalla._player.nombre,
					_pantalla.turno_mapa.hueco_entre(_pantalla._player, _pantalla._objetivo()),
					_pantalla.turno_mapa.alcance_de(_pantalla._player)])
			_pantalla._accion_atacar()
		"esperar":
			_pantalla._accion_esperar()
		"defender":
			_pantalla._accion_defender()
		"huir":
			_pantalla._accion_huir()
		"habilidad":
			# Se busca en SU loadout (el doble lleva su mismo equipo): asi nadie puede colar una
			# habilidad que su personaje no tiene.
			var ruta: String = String(accion.get("ruta", ""))
			var elegida: AbilityData = null
			for ab in _pantalla._player.abilities_combate:
				if ab != null and String(ab.resource_path) == ruta:
					elegida = ab
					break
			if elegida != null:
				# EN EL MAPA, a donde la apunto (sellado): la huella se rehace aqui desde su posicion.
				if _pantalla.tactico and accion.has("apunte"):
					_pantalla.turno_mapa.anotar_apunte(accion.get("apunte", []))
				var ia_h: int = int(accion.get("aliado", -1))
				_pantalla._hab_aliado = _pantalla._aliados[ia_h] if ia_h >= 0 and ia_h < _pantalla._aliados.size() else null
				# (10/11) PROVOCADO: la sala lo vuelve a mirar con el apunte sellado. Si no pilla a quien le provoco, no se
				# pierde el turno: pega su basico a el (su objetivo fijado).
				if _pantalla.tactico and _provocado_no_deja(_pantalla.turno_mapa.bloqueo_provocado(elegida, _pantalla._player), tipo, emisor):
					return
				_pantalla.habilidades._usar_habilidad(elegida)
			else:
				_pantalla._accion_atacar()   # ya no la tiene: no se pierde el turno
		"magia":
			# Empieza a recitar. El hechizo se busca en SU loadout (mismo criterio que las
			# habilidades: nadie puede colar una magia que su personaje no lleva).
			var ruta_s: String = String(accion.get("ruta", ""))
			var hechizo: SpellData = null
			for sp in _pantalla._player.spells:
				if sp != null and String(sp.resource_path) == ruta_s:
					hechizo = sp
					break
			if hechizo != null:
				# El destinatario viaja como indice en _aliados (igual que la pocion). -1 = a si mismo.
				var ia_m: int = int(accion.get("aliado", -1))
				var al_m: Combatant = _pantalla._aliados[ia_m] if ia_m >= 0 and ia_m < _pantalla._aliados.size() else null
				# EN EL MAPA, el sitio que apunto (sellado). Sin el, false: aqui no se apunta por el.
				var pt_m: Array = accion.get("punto", [])
				if _pantalla.tactico and pt_m.size() >= 2:
					_pantalla.turno_mapa.apunte = Vector2(float(pt_m[0]), float(pt_m[1]))
					_pantalla.turno_mapa._hay_apunte = true
					if _provocado_no_deja(_pantalla.turno_mapa.bloqueo_provocado(null, _pantalla._player, hechizo), tipo, emisor):
						return
				_pantalla.magia._elegir_hechizo(hechizo, al_m,
					Vector2(float(pt_m[0]), float(pt_m[1])) if pt_m.size() >= 2 else false)
			else:
				_pantalla._accion_atacar()   # ya no lo lleva: no se pierde el turno
		"frase":
			# Ha respondido al examen de una frase. Quien dice si acerto soy YO: la frase correcta
			# nunca sale de aqui, solo vuelve el texto que eligio.
			if _pantalla._cast_spell == null or _pantalla._cast_index >= _pantalla._cast_spell.longitud():
				return
			# El sitio de un conjuro que entro sin el: lo eligio antes de esta frase.
			var pt_f: Array = accion.get("punto", [])
			if pt_f.size() >= 2:
				_pantalla.magia.aplicar_reapunte(Vector2(float(pt_f[0]), float(pt_f[1])), null)
			_pantalla.magia._responder_frase(String(accion.get("texto", "")), _pantalla._cast_spell.frases[_pantalla._cast_index])
		"cancelar":
			# Se ha echado atras ANTES de recitar nada: el conjuro se cae sin coste y le devuelvo el
			# turno entero. Con una frase ya recitada NO se acepta (solo puede ser un eco: el boton
			# no existe a partir de la segunda).
			if _pantalla._cast_spell == null or _pantalla._cast_index > 0:
				return
			_pantalla.magia._limpiar_casteo()
			_pantalla._update_hp()
			_pantalla._pedir_accion_del_turno()
		"disparar":
			if _pantalla._cast_spell == null:
				return
			# Lo recolocado y el aliado nuevo, si los trae (los recorta aplicar_reapunte).
			var pt_d: Array = accion.get("punto", [])
			var ia_d: int = int(accion.get("aliado", -1))
			_pantalla.magia.aplicar_reapunte(Vector2(float(pt_d[0]), float(pt_d[1])) if pt_d.size() >= 2 else null,
				_pantalla._aliados[ia_d] if ia_d >= 0 and ia_d < _pantalla._aliados.size() else null)
			_pantalla.magia._disparar_hechizo()
		"soltar":
			# Su carga, con SU objetivo (_target_idx ya viene puesto de accion["obj"], arriba).
			if _pantalla._player.charging == null:
				_pantalla._accion_atacar()   # se la interrumpieron entre medias: no se pierde el turno
			else:
				_pantalla.habilidades._soltar_la_carga()
		"cargar":
			# Cargo municion de MI bolsa (ya la saque alli): aqui solo se pone en el combatiente.
			var md_c: MunicionData = load(String(accion.get("ruta", ""))) as MunicionData
			if md_c != null:
				var ab_c: AbilityData = load(String(accion.get("hab", ""))) as AbilityData 					if String(accion.get("hab", "")) != "" else null
				_pantalla.habilidades.aplicar_carga(ab_c if ab_c != null else Game.HAB_CARGAR, md_c,
					accion.get("cals", []) as Array)
			else:
				_pantalla._accion_atacar()
		"untar":
			# La untura ya la gaste de MI bolsa: aqui solo se pone en el combatiente.
			var cons_u: ConsumableData = load(String(accion.get("ruta", ""))) as ConsumableData
			var ab_u: AbilityData = load(String(accion.get("hab", ""))) as AbilityData 				if String(accion.get("hab", "")) != "" else null
			if cons_u != null and cons_u.es_untura():
				_pantalla.habilidades.aplicar_untura(ab_u if ab_u != null else Game.HAB_UNTAR, cons_u)
			else:
				_pantalla._accion_atacar()
		"objeto":
			var cons = load(String(accion.get("ruta", "")))
			var ia: int = int(accion.get("aliado", -1))
			var al: Combatant = _pantalla._aliados[ia] if ia >= 0 and ia < _pantalla._aliados.size() else _pantalla._player
			if cons != null:
				_pantalla.objetos._usar_objeto(cons, al, false)   # ya la pago el de su bolsa, aqui solo se resuelve
			else:
				_pantalla._accion_atacar()
		_:
			# Un tipo de accion que esta maquina no conoce. Atacar de basico es lo correcto (no se
			# puede colgar la pelea por eso), pero en silencio era otro "se tira un basico solo" sin
			# rastro: si las dos puntas van con versiones distintas, esto es lo unico que lo delata.
			push_warning("[multi] accion remota de tipo desconocido '%s': ataca de basico"
				% String(accion.get("tipo", "")))
			_pantalla._accion_atacar()


# ¿La respuesta que llega es de la clase de lo que se pidio? Un turno ("accion") admite cualquiera de
# las acciones del menu; una FRASE solo admite la frase, y el DISPARO solo el disparo. Mezclarlos era
# lo que dejaba que un "atacar" rezagado se resolviera en mitad de un recitado.
# (10/11, tanda 4) La sala vuelve a mirar la PROVOCACION de lo que le llega: 'motivo' = CombatTactico.bloqueo_provocado ("" =
# vale). Si no vale (su pantalla se lo dejo con otra posicion, o un cliente viejo), no se rechaza el turno -congelaria la
# pelea-: pega su basico a quien le provoco (su objetivo fijado). Devuelve true si lo ha cambiado.
func _provocado_no_deja(motivo: String, tipo: String, emisor: int) -> bool:
	if motivo == "":
		return false
	_pantalla._traza_add("'%s' del peer %d de %s NO pilla a quien le provoca (%s): pega su basico" % [
		tipo, emisor, _pantalla._player.nombre, motivo])
	_pantalla._set_log("%s. %s se lanza a por él. 💢" % [motivo, _pantalla._player.nombre])
	_pantalla._accion_atacar()
	return true


func _encaja_con_lo_pedido(tipo: String, pendiente: String) -> bool:
	match pendiente:
		# La frase admite tambien el "cancelar": desde el examen de la PRIMERA se puede volver atras.
		"frase":   return tipo in ["frase", "cancelar"]
		"disparo": return tipo == "disparar"
		# Soltar una carga no admite nada mas: ese turno no tiene otra accion posible.
		"soltar":  return tipo == "soltar"
		"accion":  return tipo in ["atacar", "esperar", "defender", "huir", "habilidad", "magia", "objeto", "cargar", "untar"]
		_:         return true   # peticion sin tipo conocido: no se bloquea nada


# El anfitrion ha cerrado la pelea: mi espejo se va con ella.
func cerrar_espejo() -> void:
	if not _pantalla._espejo:
		return
	_pantalla._state = _pantalla.State.FINISHED
	_pantalla.combat_finished.emit(false, [], [], [], [], [], [], [])


# Manda la foto a los espejos. Se llama tras cada cambio que se VE (un golpe, un turno nuevo, el
# final). Es barata -solo numeros- pero no se manda cada frame: solo cuando algo cambia.
func _difundir() -> void:
	if _pantalla._espejo or not Net.activo:
		return
	Net.peleas.difundir_instantanea(instantanea(), _pantalla.pelea)


# LA BARRA DE ACCION en los espejos. El ATB corre SOLO aqui, asi que alli los marcadores se
# quedaban clavados donde nacieron: el que entraba segundo veia una barra muerta. No puede ir en la
# instantanea (esa sale solo cuando cambia algo, y la barra iria a saltos), asi que va como las
# POSICIONES de los enemigos: un tick propio a ~20 Hz, sin garantia de entrega —si se pierde uno,
# el siguiente llega en 50 ms y nadie lo nota—.
func _difundir_atb(delta: float) -> void:
	if not Net.activo:
		return
	_atb_acum += delta
	if _atb_acum < ATB_TICK:
		return
	_atb_acum = 0.0
	var r: PackedFloat32Array = PackedFloat32Array()
	for c in _pantalla._aliados:
		r.append(float(_pantalla._gauge.get(c, 0.0)) / _pantalla.UMBRAL)
	for e in _pantalla._enemies:
		r.append(float(_pantalla._gauge.get(e, 0.0)) / _pantalla.UMBRAL)
	# EN EL MAPA, detras de las barras: el circulo de quien tiene el turno (4 floats, ver turno_mapa.estado_red).
	var paq: PackedByteArray = empaquetar_atb(r,
		_pantalla.turno_mapa.estado_red() if _pantalla.tactico else PackedFloat32Array())
	# SOLO SI CAMBIA (29/10): mientras alguien elige, las barras estan quietas. Un latido por si se pierde el ultimo.
	var ahora: int = Time.get_ticks_msec()
	if paq == _ult_atb and ahora - _ult_atb_ms < LATIDO_ATB_MS:
		return
	_ult_atb = paq
	_ult_atb_ms = ahora
	Net.peleas.difundir_atb(paq, _pantalla.pelea)


# EL ATB EMPAQUETADO (29/10): [cuantas barras u8][cada barra u16 = su fraccion x ATB_ESCALA][la cola en float32]. Las
# barras son fracciones de la barra entera (cabe hasta ~2,18); la cola es el circulo del tactico (coordenadas).
const ATB_ESCALA := 30000.0
const LATIDO_ATB_MS := 1000
var _ult_atb := PackedByteArray()
var _ult_atb_ms: int = 0

static func empaquetar_atb(barras: PackedFloat32Array, cola: PackedFloat32Array) -> PackedByteArray:
	var n: int = mini(barras.size(), 255)
	var b := PackedByteArray()
	b.resize(1 + n * 2 + cola.size() * 4)
	b[0] = n
	for i in n:
		b.encode_u16(1 + i * 2, clampi(roundi(barras[i] * ATB_ESCALA), 0, 65535))
	for k in cola.size():
		b.encode_float(1 + n * 2 + k * 4, cola[k])
	return b


# [barras, cola], o [] si el paquete no tiene la forma de uno.
static func desempaquetar_atb(b: PackedByteArray) -> Array:
	if b.is_empty() or b.size() < 1 + b[0] * 2 or (b.size() - 1 - b[0] * 2) % 4 != 0:
		return []
	var n: int = b[0]
	var barras := PackedFloat32Array()
	for i in n:
		barras.append(float(b.decode_u16(1 + i * 2)) / ATB_ESCALA)
	var cola := PackedFloat32Array()
	for k in (b.size() - 1 - n * 2) / 4:
		cola.append(b.decode_float(1 + n * 2 + k * 4))
	return [barras, cola]


# --- IMPACTOS PARA EL ESPEJO -----------------------------------------------------------------
# El que espeja la pelea no simula nada: sin esto veria las vidas bajar de golpe, sin embestidas
# ni numeros. Se le manda un paquete por ACCION (no por golpe): se van apuntando los impactos
# segun se resuelven y se sueltan todos juntos al cerrar la accion, JUSTO ANTES del _update_hp
# que difunde la instantanea -- asi alli tambien se ve primero el golpe y despues baja la barra.
#
# Formato: 4 enteros por impacto, y nada mas. Es cosmetico, asi que va por el mismo canal SIN
# GARANTIA que el ATB: un paquete perdido no puede competir con la instantanea ni atascar un turno.
# EL MISMO numero que CombatFX.MAX_EVENTOS, y a proposito: un impacto que el anfitrion ni siquiera
# anima tampoco tiene sentido mandarlo. 40 x 4 x 4 B = 640 B, muy por debajo de la MTU de ENet
# (1392). NO se puede trocear en dos paquetes: aplicar_impactos arranca la cola al terminar de
# leer, asi que un segundo paquete montaria una racha nueva encima de la que ya estaba corriendo.
const MAX_IMPACTOS_RED := CombatFX.MAX_EVENTOS
var _impactos_red: PackedInt32Array = PackedInt32Array()
# La tanda del ultimo impacto apuntado para la red, para saber cuando marcar el bit de "abre tanda".
var _ult_tanda_red := -1


# El codigo de un combatiente dentro del roster: los tuyos tal cual y los de enfrente a partir de
# 100. Mismo orden que usa _difundir_atb (aliados primero), que es el que conoce el espejo.
func _cod_combatiente(c: Combatant) -> int:
	if c == null:
		return -1
	var i: int = _pantalla._aliados.find(c)
	if i >= 0:
		return i
	i = _pantalla._enemies.find(c)
	return 100 + i if i >= 0 else -1


# CADA IMPACTO SON CINCO ENTEROS: atacante, victima, daño x100, flags y SEMILLA DE SONIDO. El
# daño iba x10 y el numero flotante del espejo salia siempre con el segundo decimal a cero (5.60,
# 4.80) mientras la barra, que va por la instantanea, marcaba lo justo (playtest del 15/09). El
# quinto entro al darle varias versiones a cada sonido: la version y el tono se sortean con esa
# semilla, asi que mandandola el golpe suena identico en todas las pantallas en vez de que cada
# maquina se saque el suyo. En los flags no cabia (estan los 31 bits utiles cogidos), y cambiar el
# paso de 4 a 5 es justo lo que obliga a subir Net.PROTOCOLO: una punta vieja leeria el paquete
# corrido y veria una pelea inventada, sin dar ni un error.
#
# El reparto de bits de 'flags', que hay que leer igual en las dos puntas:
#   0      critico
#   1      evadido
#   2      ABRE TANDA (este golpe empieza una tanda nueva; ver CombatFX.tanda)
#   3-5    elemento + 1  (0..4)
#   6-13   estilo        (CombatFX.Estilo; 8 bits = caben 256)
#   14-20  peso x 64     (0..127 -> 0.00..1.98)
#   21     SOLO DIBUJO   (un adorno, no un golpe: ver CombatFX.encolar)
#   22-30  sonido + 1    (indice en Sonido.CLAVES; 0 = ninguno, suena el generico del estilo)
#   31     -             SIN USAR, y que siga asi: es el bit de signo del Int32 y un indice que lo
#                        pisara llegaria al otro lado como un numero negativo.
#
# EL SONIDO VIAJA POR EL MISMO SITIO QUE EL DIBUJO, y tiene que hacerlo: el estilo solo dice la
# FAMILIA (un chillido), no QUIEN grita, asi que sin el indice el compañero oiria el generico de la
# rata cuando el que berrea es el minotauro. Cabe en los bits que sobraban, sin un quinto entero.
#
# El estilo eran 3 bits (8 estilos justos), se ensancho a 4 al añadir la EXPLOSION, a 6 al entrar
# los mordiscos de la familia ROEDOR y a 8 al darle dibujo propio a CADA arma y CADA habilidad del
# jugador, corriendo el peso a la izquierda cada vez. Con 6 no llegaba ni de lejos: 35 estilos de
# bicho + 10 armas + 59 habilidades son 104, y en 64 no caben. Los 256 de ahora dan de sobra.
# Es un PackedInt32Array, asi que sitio sobra: viajan los mismos
# cuatro enteros por impacto. Si se toca una punta y no la otra NO SALTA NINGUN ERROR: el espejo
# simplemente lee otro estilo y otro peso, y ve la pelea con efectos distintos a los tuyos. Las
# mascaras de cada campo tienen que cuadrar aqui y en aplicar_impactos.
# LA MANO QUE PEGA (1 = la izquierda) en el ultimo bit de las banderas: el de signo del entero de 32. Se lee
# con '(flags >> 31) & 1', que vale igual con el signo extendido.
const BIT_MANO_IZQ := 1 << 31

func _apuntar_impacto_red(atacante: Combatant, victima: Combatant, dmg: float,
		crit: bool, evadido: bool, elem: int, estilo: int, peso: float,
		solo_dibujo: bool = false, sfx: String = "", semilla: int = 0, mano: int = 0,
		gesto: int = AbilityData.Gesto.AUTO, anim_de = null) -> void:
	if _pantalla._espejo or not Net.activo or _impactos_red.size() >= MAX_IMPACTOS_RED * 5:
		return
	var ca: int = _cod_combatiente(atacante)
	var cv: int = _cod_combatiente(victima)
	if cv < 0:
		return
	# LA ANIMACION Y EL GESTO, delante del golpe y solo cuando cambian para ese atacante (ver MARCA_ANIM).
	var clave_anim: Array = [cod_anim(anim_de), gesto]
	if _ult_anim_red.get(ca, [0, AbilityData.Gesto.AUTO]) != clave_anim:
		_ult_anim_red[ca] = clave_anim
		_impactos_red.append_array(_bloques_anim(ca, int(clave_anim[0]), gesto))
	# LA TANDA VIAJA. El espejo reconstruye la cola llamando a _fx_golpe en orden, pero no pasa por
	# los _fx_tanda de la resolucion, asi que sin esto veria un molinete como cuatro golpes sueltos
	# mientras el anfitrion lo ve como un barrido. No hace falta mandar el numero: como el orden se
	# respeta, basta con marcar DONDE empieza cada tanda y que el espejo lleve el contador.
	var t_ev: int = _pantalla._fx.ultima_tanda() if _pantalla._fx != null else -1
	var abre: bool = t_ev != _ult_tanda_red
	_ult_tanda_red = t_ev
	var flags: int = (1 if crit else 0) | (2 if evadido else 0) | (4 if abre else 0) \
		| (((elem + 1) & 7) << 3) | ((estilo & 255) << 6) \
		| (clampi(roundi(peso * 64.0), 0, 127) << 14) \
		| (2097152 if solo_dibujo else 0) \
		| (((Sonido.CLAVES.find(sfx) + 1) & 511) << 22) \
		| (BIT_MANO_IZQ if mano == 1 else 0)
	_impactos_red.append(ca)
	_impactos_red.append(cv)
	# El daño va como COMA FLOTANTE (sus 32 bits en el hueco del entero): SIN TOPE (hasta ~3e38). Antes iba
	# x100 como entero con tope 3000 y un golpe de 4108 salia 3000.00 en la pantalla de los demas.
	_impactos_red.append(_float_a_bits(dmg))
	_impactos_red.append(flags)
	_impactos_red.append(semilla)


# EL SUELO QUE SE ROMPE (martillo en el mapa) viaja en el MISMO paquete, DELANTE de sus golpes: el
# espejo tiene que tener la forma antes de leerlos, porque de ella sale cuando le llega el golpe a cada
# uno, y en paquetes separados podria llegar uno y el otro no, o al reves. Son TRES bloques de cinco
# enteros, todos con MARCA_SUELO de atacante (ningun combatiente tiene codigo negativo):
#   [M, tipo de rotura, semilla, tipo de forma, nucleo x16]
#   [M, x x16, y x16, radio x16, apertura x16]      (x, y = el centro; en el cono, los pies)
#   [M, dir.x x10000, dir.y x10000, ancho x16, ancho_fin x16]   (los dos ultimos, solo la LINEA)
const MARCA_SUELO := -7

func _apuntar_suelo_red(tipo: int, f: CombatFormas.Forma, semilla: int, nucleo: float) -> void:
	if _pantalla._espejo or not Net.activo or f == null:
		return
	_impactos_red.append_array(_bloques_suelo(tipo, f, semilla, nucleo))


static func _bloques_suelo(tipo: int, f: CombatFormas.Forma, semilla: int, nucleo: float) -> PackedInt32Array:
	var o: Vector2 = SueloRoto.origen_de(f)
	var pts := PackedInt32Array()
	if not f.puntos.is_empty():
		pts.append_array([MARCA_PUNTOS, f.puntos.size()])
		for q in f.puntos:
			pts.append_array([roundi((q as Vector2).x * 16.0), roundi((q as Vector2).y * 16.0)])
		while pts.size() < 5:
			pts.append(0)
	return pts + PackedInt32Array([
		MARCA_SUELO, tipo, semilla, f.tipo, roundi(nucleo * 16.0),
		MARCA_SUELO, roundi(o.x * 16.0), roundi(o.y * 16.0), roundi(f.radio * 16.0), roundi(f.apertura * 16.0),
		MARCA_SUELO, roundi(f.dir.x * 10000.0), roundi(f.dir.y * 10000.0),
			roundi(f.ancho * 16.0), roundi(f.ancho_fin * 16.0)])


# EL SALTO A LA ESPALDA (Oportunista) viaja igual, DELANTE de los golpes de quien salta: un bloque de
# cinco enteros [M, quien, x x16, y x16, victima] (x, y = donde queda su nodo). Ver turno_mapa.pedir_salto.
# (30/10) LOS PUNTOS de la forma que viene detras (las bolas de la Andanada, Forma.puntos), DELANTE de su MARCA_SUELO:
#   [M, n, x0 x16, y0 x16, x1 x16, y1 x16, ...] (minimo 5 enteros: se rellena con ceros)
const MARCA_PUNTOS := -12
var _puntos_leidos: Array = []   # los de la proxima MARCA_SUELO que se lea

const MARCA_SALTO := -8

func _apuntar_salto_red(c: Combatant, p: Vector2, victima: Combatant) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	_impactos_red.append_array(PackedInt32Array([MARCA_SALTO, _cod_combatiente(c),
		roundi(p.x * 16.0), roundi(p.y * 16.0), _cod_combatiente(victima)]))


# EL PASO Y EL AVANCE (estoque) viajan igual que el salto: [M, quien, x x16, y x16, modo + golpes x 8]
# (x, y = donde acaba su nodo). Ver turno_mapa.pedir_desliz.
const MARCA_DESLIZ := -9

# El quinto numero lleva (09/10, PROTOCOLO 34) el modo (3 bits), los golpes (5), la ALTURA del arco en px (8) y la
# DURACION en centesimas (8; 0 = la de siempre): sin ellos, en el espejo un salto o una cria lanzada se arrastraban
# por el suelo.
func _apuntar_desliz_red(c: Combatant, p: Vector2, modo: int, golpes: int, dur: float = -1.0, arco: float = 0.0) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	var v: int = (modo & 7) + clampi(golpes, 0, 31) * 8 + clampi(roundi(arco), 0, 255) * 256 		+ (clampi(roundi(dur * 100.0), 1, 255) if dur > 0.0 else 0) * 65536
	_impactos_red.append_array(PackedInt32Array([MARCA_DESLIZ, _cod_combatiente(c),
		roundi(p.x * 16.0), roundi(p.y * 16.0), v]))


# EL GESTO DE LANZAR UN HECHIZO (27/09) viaja igual, DELANTE de los golpes del conjuro: [M, quien, 0, 0, 0].
# Ver CombatFX.lanza_hechizo.
const MARCA_LANZA := -10

func _apuntar_lanza_red(c: Combatant) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	_impactos_red.append_array(PackedInt32Array([MARCA_LANZA, _cod_combatiente(c), 0, 0, 0]))


# LA ANIMACION QUE PIDE LA HABILIDAD (AbilityData.fx_anim) y SU GESTO viajan igual (12/10, playtest del 11/10: en
# los otros PCs el Minotauro no hacia la cornada y se deslizaba de pie). Antes no viajaban ("el Combatant del
# atacante ya los trae"), pero son de la HABILIDAD, no del bicho, y el espejo los perdia. Un bloque de cinco
# [M, quien, gesto, codigo de la animacion, 0] (29/10, IdsRed): el codigo es el ID de la HABILIDAD que la trae (el
# espejo saca de ella su fx_anim), o, negativo, su puesto en ANIMS_SUELTAS; 0 = ninguna. Antes iba el nombre en UTF-8,
# en bloques de 16 bytes y con tope. Va delante de los golpes de ese atacante y SOLO CUANDO CAMBIA (vuelve a "ninguna"
# con un 0): la embestida que pega a cuatro lo manda una vez, no cuatro. Lo lee el espejo y vale hasta el final del
# paquete.
const MARCA_ANIM := -11
# LAS ANIMACIONES QUE SE PIDEN SIN HABILIDAD (un golpe que no sale de una AbilityData): por la red van por su puesto
# aqui. Una nueva se APUNTA AQUI (al final, sin mover las demas): si no, cod_anim da error y no viaja.
# (07/11, log de la sala del .exe: "la animacion 'golpe_6_8' no esta en ANIMS_SUELTAS") TAMBIEN los EnemyData.anim_basico:
# el basico de un bicho no sale de una AbilityData y pide su animacion por el nombre. Lo vigila test_anims_sueltas.gd.
const ANIMS_SUELTAS := [&"lanzar_puas",   # las puas de la pasiva de espinas (combat._espinas)
	&"golpe_6_8", &"golpe_5_8", &"golpe_4_6", &"golem_golpe", &"coloso_golpe", &"mino_hachazo",   # anim_basico
	&"tentaculos"]   # (13/11) los Tentaculos que cuelgan del Ojo de la tormenta (CombatEnemigos._tentaculos_que_cuelgan)
var _ult_anim_red: Dictionary = {}   # codigo del atacante -> [codigo de la animacion, gesto] lo ultimo que se le mando

# El numero de la animacion de un golpe (ver MARCA_ANIM). 'anim_de' es lo que recibe _fx_golpe.
static func cod_anim(anim_de) -> int:
	if anim_de is AbilityData:
		return IdsRed.de(anim_de)
	if anim_de is StringName and anim_de != &"":
		var k: int = ANIMS_SUELTAS.find(anim_de)
		if k < 0:
			push_error("[red] la animacion '%s' no esta en ANIMS_SUELTAS: no viaja" % anim_de)
			return 0
		return -(k + 1)
	return 0


# Lo contrario: la habilidad, el nombre suelto o null.
static func anim_de_cod(cod: int):
	if cod > 0:
		return IdsRed.cargar(cod) as AbilityData
	if cod < 0 and -cod - 1 < ANIMS_SUELTAS.size():
		return ANIMS_SUELTAS[-cod - 1]
	return null


static func _bloques_anim(quien: int, cod: int, gesto: int) -> PackedInt32Array:
	return PackedInt32Array([MARCA_ANIM, quien, gesto, cod, 0])


# [quien, lo que pide la animacion (habilidad, nombre o null), gesto, enteros que ocupa] desde el bloque que empieza en
# j. Si el paquete viene cortado, lo que ocupa llega igual hasta el final y sin animacion.
static func _leer_anim(d: PackedInt32Array, j: int) -> Array:
	if j + 5 > d.size():
		return [d[j + 1], null, AbilityData.Gesto.AUTO, d.size() - j]
	return [d[j + 1], anim_de_cod(d[j + 3]), d[j + 2], 5]


static func _leer_suelo(d: PackedInt32Array, j: int) -> Array:
	var tipo_f: int = d[j + 3]
	var o := Vector2(float(d[j + 6]) / 16.0, float(d[j + 7]) / 16.0)
	var r: float = float(d[j + 8]) / 16.0
	var dir := Vector2(float(d[j + 11]) / 10000.0, float(d[j + 12]) / 10000.0)
	var f: CombatFormas.Forma
	match tipo_f:
		CombatFormas.Tipo.CONO:
			f = CombatFormas.cono(o, dir, r, float(d[j + 9]) / 16.0)
		CombatFormas.Tipo.LINEA:
			f = CombatFormas.linea(o, dir, r, float(d[j + 13]) / 16.0)
			f.ancho_fin = float(d[j + 14]) / 16.0
		_:
			f = CombatFormas.circulo(o, r)
			f.dir = dir if dir.length_squared() > 0.0001 else Vector2.RIGHT
	return [d[j + 1], f, d[j + 2], float(d[j + 4]) / 16.0]


# Suelta lo apuntado. Se llama al cerrar CADA accion (la del enemigo en _pausa_lectura, la tuya en
# _tras_accion_jugador_varios, y la que remata la pelea en _end). Nunca desde _process: es como
# mucho un paquete por turno.
# Un float metido en un entero de 32 bits tal cual (sus bits), para que viaje en el PackedInt32Array.
static func _float_a_bits(v: float) -> int:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_float(0, v)
	return b.decode_s32(0)


static func _bits_a_float(i: int) -> float:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_s32(0, i)
	return b.decode_float(0)


func _soltar_impactos_red() -> void:
	if _impactos_red.is_empty():
		return
	if not _pantalla._espejo and Net.activo:
		Net.peleas.difundir_impactos(_impactos_red, _pantalla.pelea)
	_impactos_red = PackedInt32Array()
	_ult_tanda_red = -1   # la accion se ha ido: la siguiente vuelve a empezar por su tanda 0
	_ult_anim_red.clear()


# Corre en el ESPEJO: reproduce los golpes que acaba de resolver el anfitrion. Solo pinta -- no
# toca _state ni _pause_left, que aqui no existen (el espejo retorna al principio de _process).
# LOS GOLPES QUE LLEGAN MIENTRAS AUN SE VE EL ANTERIOR esperan su turno (playtest 08/10: "un monton de animaciones no
# se hacen y no suenan"). Arrancar la cola encima de una racha viva reiniciaba su reloj: lo ya lanzado se relanzaba o
# se cortaba a medias. Con tope, por si se amontonan (una pelea a x4).
var _impactos_en_espera: Array = []
var _esperando_racha: bool = false
const MAX_EN_ESPERA := 6

func aplicar_impactos(datos: PackedInt32Array) -> void:
	if not _pantalla._espejo or _pantalla._fx == null:
		return
	if _pantalla._fx.ocupada() or not _impactos_en_espera.is_empty():
		_impactos_en_espera.append(datos)
		if _impactos_en_espera.size() > MAX_EN_ESPERA:
			_impactos_en_espera.pop_front()
		_esperar_racha()
		return
	_aplicar_impactos_ya(datos)


# ¿Hay golpes del anfitrion esperando a que acabe la racha que se esta viendo? Mientras los haya, los iconos de estado
# esperan tambien: lo que traen ya esta en la instantanea, pero el golpe que lo pone aun no se ha visto
# (CombatEfectos._refrescar_chips).
func impactos_en_espera() -> bool:
	return not _impactos_en_espera.is_empty()


func _esperar_racha() -> void:
	if _esperando_racha or not _pantalla.is_inside_tree():
		return
	_esperando_racha = true
	await _pantalla.get_tree().create_timer(_pantalla._fx.restante_real() + 0.02).timeout
	_esperando_racha = false
	if not is_instance_valid(_pantalla) or not _pantalla._espejo or _pantalla._fx == null:
		_impactos_en_espera.clear()
		return
	if _pantalla._fx.ocupada():
		_esperar_racha()
		return
	if not _impactos_en_espera.is_empty():
		_aplicar_impactos_ya(_impactos_en_espera.pop_front())
		if not _impactos_en_espera.is_empty():
			_esperar_racha()


func _aplicar_impactos_ya(datos: PackedInt32Array) -> void:
	var j: int = 0
	var tanda: int = -1
	var anims: Dictionary = {}   # codigo del atacante -> [anim, gesto] (ver MARCA_ANIM)
	while j + 4 < datos.size():
		var ca: int = datos[j]
		if ca == MARCA_ANIM:
			var a: Array = _leer_anim(datos, j)
			anims[a[0]] = [a[1], a[2]]
			j += int(a[3])
			continue
		if ca == MARCA_PUNTOS:
			var n_p: int = datos[j + 1] if j + 1 < datos.size() else 0
			_puntos_leidos = []
			for k in n_p:
				if j + 3 + 2 * k < datos.size():
					_puntos_leidos.append(Vector2(float(datos[j + 2 + 2 * k]) / 16.0, float(datos[j + 3 + 2 * k]) / 16.0))
			j += maxi(5, 2 + 2 * n_p)
			continue
		if ca == MARCA_SUELO:
			if j + 14 < datos.size():
				var s: Array = _leer_suelo(datos, j)
				(s[1] as CombatFormas.Forma).puntos = _puntos_leidos
				_pantalla.efectos.fijar_suelo(int(s[0]), s[1], int(s[2]), float(s[3]))
			_puntos_leidos = []
			j += 15
			continue
		if ca == MARCA_SALTO:
			var quien: Combatant = _de_codigo(datos[j + 1])
			var vic: Combatant = _de_codigo(datos[j + 4])
			var a_salto := Vector2(float(datos[j + 2]) / 16.0, float(datos[j + 3]) / 16.0)
			# Sin victima (el salto al sitio, turno_mapa.pedir_salto_al_sitio): mira hacia donde salta.
			if quien != null:
				_pantalla.turno_mapa.anotar_salto(quien, a_salto, _pantalla.turno_mapa.pies_de(vic) if vic != null
					else a_salto + (a_salto - _pantalla.turno_mapa.pos_de(quien)))
			j += 5
			continue
		if ca == MARCA_LANZA:
			var quien_l: Combatant = _de_codigo(datos[j + 1])
			if quien_l != null:
				_pantalla._fx.lanza_hechizo(_pantalla._bloque_de(quien_l))
			j += 5
			continue
		if ca == MARCA_DESLIZ:
			var quien_d: Combatant = _de_codigo(datos[j + 1])
			if quien_d != null:
				var vd: int = datos[j + 4]
				_pantalla.turno_mapa.anotar_desliz(quien_d,
					Vector2(float(datos[j + 2]) / 16.0, float(datos[j + 3]) / 16.0),
					vd & 7, (vd >> 3) & 31)
				var dur_d: int = (vd >> 16) & 255
				_pantalla.turno_mapa.ajustar_ultimo_desliz(float(dur_d) / 100.0 if dur_d > 0 else -1.0,
					float((vd >> 8) & 255))
			j += 5
			continue
		var cv: int = datos[j + 1]
		var dmg: float = _bits_a_float(datos[j + 2])
		var flags: int = datos[j + 3]
		var semilla: int = datos[j + 4]
		j += 5
		# El bit de "abre tanda" se lee SIEMPRE, aunque la victima ya no exista en esta pantalla:
		# el contador tiene que seguir el mismo compas que el del anfitrion pase lo que pase.
		if (flags & 4) != 0:
			tanda += 1
		var victima: Combatant = _de_codigo(cv)
		if victima == null:
			continue
		_pantalla.efectos._fx_tanda(maxi(0, tanda))
		# Con MASCARA en cada campo: sin ella, el elemento se leia con los bits del estilo y del
		# peso pegados detras y salia un numero absurdo.
		# Un esquivado con daño -1 = esquivado EN GUARDIA (ver efectos._fx_golpe).
		var guardia_red: bool = (flags & 2) != 0 and dmg < 0.0
		if guardia_red:
			dmg = 0.0
		_pantalla.efectos._fx_golpe(_de_codigo(ca), victima, dmg, (flags & 1) != 0, (flags & 2) != 0,
			((flags >> 3) & 7) - 1, (flags >> 6) & 255, float((flags >> 14) & 127) / 64.0,
			(flags & 2097152) != 0, Sonido.clave_de((flags >> 22) & 511),
			# El gesto y la animacion, los del ultimo MARCA_ANIM de ese atacante (o los de siempre). La SEMILLA
			# se pasa TAL CUAL: es lo que hace que el golpe suene con la misma version y el mismo tono que en
			# la pantalla del que pega.
			int(anims.get(ca, [null, AbilityData.Gesto.AUTO])[1]), anims.get(ca, [null, AbilityData.Gesto.AUTO])[0],
			semilla, 1.0, guardia_red, (flags >> 31) & 1)
	_pantalla.efectos.soltar_suelo()
	_pantalla._fx.arrancar_cola()


func _de_codigo(cod: int) -> Combatant:
	if cod < 0:
		return null
	if cod >= 100:
		var i: int = cod - 100
		return _pantalla._enemies[i] if i < _pantalla._enemies.size() else null
	return _pantalla._aliados[cod] if cod < _pantalla._aliados.size() else null


# Corre en el ESPEJO: los avances que me manda el anfitrion, en el orden del roster (los mios
# primero y detras los de enfrente). _update_timeline ya los pinta desde _gauge en cada frame.
func aplicar_atb(paq: PackedByteArray) -> void:
	if not _pantalla._espejo:
		return
	var d: Array = desempaquetar_atb(paq)
	if d.is_empty():
		return
	var ratios: PackedFloat32Array = d[0]
	var n: int = _pantalla._aliados.size()
	for i in mini(n, ratios.size()):
		_fijar_objetivo_atb(_pantalla._aliados[i], float(ratios[i]) * _pantalla.UMBRAL)
	# Las barras y el circulo van SEPARADOS en el paquete: si mi roster va un alta por detras del de quien lleva la
	# pelea, no se puede leer una barra como circulo ni al reves.
	for i in mini(_pantalla._enemies.size(), ratios.size() - n):
		_fijar_objetivo_atb(_pantalla._enemies[i], float(ratios[n + i]) * _pantalla.UMBRAL)
	if _pantalla.tactico and (d[1] as PackedFloat32Array).size() >= 4:
		_pantalla.turno_mapa.aplicar_red(d[1])


# Guarda el destino de la barra de un combatiente. El primer valor se pone TAL CUAL (que la barra
# aparezca ya donde va, sin subir desde 0 al entrar); a partir de ahi _interpolar_atb_espejo la
# acerca suave. Mismo espiritu que remote_player.ir_a con su primer paquete.
func _fijar_objetivo_atb(c, valor: float) -> void:
	_gauge_objetivo[c] = valor
	if not _pantalla._gauge.has(c):
		_pantalla._gauge[c] = valor


# ESPEJO: acerca cada barra a su objetivo, un lerp exponencial por frame (tapa el hueco entre los
# paquetes de 20 Hz). Corre en _process ANTES de pintar la linea de tiempo.
func _interpolar_atb_espejo(delta: float) -> void:
	if delta <= 0.0:
		return
	var t: float = 1.0 - exp(-SUAVIZADO_ATB * delta)
	for c in _gauge_objetivo:
		_pantalla._gauge[c] = lerpf(float(_pantalla._gauge.get(c, 0.0)), float(_gauge_objetivo[c]), t)


func _volcar(lista: Array, valores: Array) -> void:
	for i in mini(lista.size(), valores.size()):
		if valores[i] == null:
			continue   # sin cambios desde la anterior (ver Net.peleas.solo_filas_nuevas): se queda como esta
		var v: Array = valores[i]
		lista[i].current_hp = float(v[0])
		lista[i].current_mp = float(v[1])
		lista[i].current_energy = float(v[2])
		if v.size() > 3:
			_chips_espejo[lista[i]] = v[3]
		# Los MAXIMOS, si el paquete los trae (un compañero con una version anterior no los manda, y
		# entonces se dejan como estaban en vez de ponerlos a cero y borrarle las barras).
		if v.size() > 6:
			lista[i].max_hp = float(v[4])
			lista[i].max_mp = float(v[5])
			lista[i].max_energy = float(v[6])
		# Las cargas de FOCO: es lo que decide si el boton de otra habilidad de Foco sale apagado.
		if v.size() > 7:
			lista[i].foco_cargas = int(v[7])
		# Y los COOLDOWNS, que son la otra puerta. Se reconstruyen enteros en vez de fusionar: lo que
		# no viene en el paquete es que ya no esta corriendo, y dejarlo puesto apagaria un boton que
		# el anfitrion ya considera listo.
		if v.size() > 9 and not (v[9] as Array).is_empty():
			_numeros_espejo[lista[i]] = v[9]
		# Y LAS PUERTAS: el Silencio y el Enraizado que mande quien ejecuta la pelea. Si el paquete no
		# las trae (una version anterior al otro lado), el maniqui se queda sin ellas y manda lo de
		# siempre: sus estados, que estan vacios. Es lo mismo que hacia antes, no peor.
		if v.size() > 10:
			lista[i].puertas_remotas = int(v[10])
		if v.size() > 11 and (v[11] as Array).size() >= 3:
			lista[i].runa_escudo_agua = float(v[11][0])
			lista[i].runa_escudo_max = float(v[11][1])
			lista[i].runa_agua_paradas = int(v[11][2])
			if (v[11] as Array).size() >= 4:
				lista[i].runa_jaula = 2.0 if int(v[11][3]) == 1 else 0.0   # (en el espejo solo dice QUE escudo es)
		if v.size() > 12 and (v[12] as Array).size() >= 2:
			lista[i].costra = float(v[12][0])
			lista[i].costra_max = float(v[12][1])
			if (v[12] as Array).size() >= 3:
				lista[i].hinchazon = int(v[12][2])   # la garrapata del ambar (su sprite)
			if (v[12] as Array).size() >= 5:
				lista[i].cargas = int(v[12][3])
				lista[i].carga_tope = int(v[12][4])
			if (v[12] as Array).size() >= 7:
				lista[i].costra_espera = int(v[12][5])
				lista[i].costra_turnos = int(v[12][6])
			if (v[12] as Array).size() >= 9:
				lista[i].fase_luna = int(v[12][7])
				lista[i].paciencia_carga = int(v[12][8])
			if (v[12] as Array).size() >= 10:
				var id_carga = v[12][9]   # (22/11) numero, o texto si es una montada con sus nodos
				var carga_r: AbilityData = (Mejoras.cargar(String(id_carga)) if id_carga is String
					else IdsRed.cargar(int(id_carga)) if int(id_carga) >= 0 else null) as AbilityData
				if lista[i].charging != carga_r:
					lista[i].charging = carga_r
		if v.size() > 13:
			_volcar_estados(lista[i], v[13])
		if v.size() > 14:
			lista[i].provocador_remoto = int(v[14])
		if v.size() > 15:   # (01/12) las barras de control
			var br: Array = v[15]
			for k in StatusEffects.CONTROL.size():
				if br.size() > k * 2 + 1:
					lista[i].ctrl_cargas[StatusEffects.CONTROL[k]] = int(br[k * 2])
					lista[i].ctrl_umbral_red[StatusEffects.CONTROL[k]] = int(br[k * 2 + 1])
		if v.size() > 8:
			lista[i].ability_cooldowns.clear()
			for k in (v[8] as Dictionary):
				var ab = IdsRed.cargar(int(k)) if k is int else Mejoras.cargar(String(k))
				if ab != null:
					lista[i].ability_cooldowns[ab] = int((v[8] as Dictionary)[k])


# ESPEJO: el maniqui lleva los mismos estados que el de verdad. Solo para que se PINTEN (has_status/get_status): aqui no
# corren ni se resuelven. Se rehacen solo si cambian, que esto llega en cada instantanea.
var _estados_vistos: Dictionary = {}

func _volcar_estados(c: Combatant, estados: Array) -> void:
	if _estados_vistos.get(c, []) == estados:
		return
	_estados_vistos[c] = estados
	c.statuses.clear()
	for e in estados:
		var def: Dictionary = StatusEffects.def(int(e[0]))
		if not def.is_empty():
			var inst := StatusEffects.Instance.new(def, int(e[1]), int(e[2]))
			if (e as Array).size() > 3:
				inst.magnitude = float(e[3])
			# (12/11) LA PASIVA QUE SE VE (Ojos en vela): su numero no viaja, sale del propio bicho (su mutacion ya esta aqui)
			if bool(def.get("menos_magia", false)):
				inst.magnitude = 1.0 - _resiste_magia_de(c)
			c.statuses.append(inst)


# Lo que resiste la magia un maniqui (no trae stats): el de su mutacion en su ficha, o el suyo.
func _resiste_magia_de(c: Combatant) -> float:
	var m: MutacionData = _mutacion_de_ficha(c)
	return m.resiste_magia if m != null else c.resiste_magia


# La mutacion de un maniqui, de su ficha (su .tres viaja en el roster).
func _mutacion_de_ficha(c: Combatant) -> MutacionData:
	var ed: EnemyData = load(c.sprite_res) as EnemyData if c.sprite_res != "" and ResourceLoader.exists(c.sprite_res) else null
	return ed.mutacion_de(c.mutacion) if ed != null else null


# ESPEJO: los que han caido en la instantanea se apagan aqui igual que en la pantalla que ejecuta.
# Alli lo hacen _apagar_bloque y _caer_aliado desde el motor; aqui no hay motor, solo numeros, asi
# que se mira quien esta a 0 y se le apaga el bloque y se le quita del marcador de turnos. Sin esto
# el espejo dejaba cadaveres pintados como vivos.
#
# LA VIDA A 0 LLEGA ANTES QUE EL GOLPE (03/10, lo vio el jefe: "en cuanto le doy a soltar la magia los enemigos
# mueren visualmente y luego se hace la animacion y le baja la barra"). La instantanea y el paquete de impactos
# son dos envios distintos, y la instantanea puede llegar primero: el bloque estaba a 0 SIN golpes pendientes y
# se moria en el acto. Ahora se le ESPERA (T_ESPERA_IMPACTOS): si sus golpes llegan, se muere cuando aterriza el
# ultimo (fx_apagar, como en la pantalla que ejecuta); si no llega ninguno, se le apaga igual pasado el margen.
const T_ESPERA_IMPACTOS := 1.5

func _apagar_caidos() -> void:
	for i in _pantalla._bloques.size():
		if i >= _pantalla._enemies.size() or _pantalla._enemies[i].is_alive():
			continue
		if not _toca_apagar(_pantalla._bloques[i], false):
			continue
		_pantalla.altas._apagar_bloque(_pantalla._enemies[i])
		if _pantalla._timeline != null:
			_pantalla._timeline.quitar(_pantalla._enemies[i])
	for i in _pantalla._bloques_aliados.size():
		if i >= _pantalla._aliados.size() or _pantalla._aliados[i].is_alive():
			continue
		if not _toca_apagar(_pantalla._bloques_aliados[i], true):
			continue
		_pantalla.altas._apagar_diferido(_pantalla._bloques_aliados[i], true)
		if _pantalla._timeline != null:
			_pantalla._timeline.quitar(_pantalla._aliados[i])


# ¿Se le apaga ya a este bloque a 0? Si ya esta muerto en pantalla, o le quedan golpes por ver (entonces lo
# apaga la cola al aterrizar, via _apagar_diferido), si. Si no tiene ninguno, se espera a que lleguen.
func _toca_apagar(b: Dictionary, es_aliado: bool) -> bool:
	if bool(b.get("muerte_pintada", false)):
		return true
	if _pantalla._fx != null and _pantalla._fx.golpes_pendientes(b):
		b.erase("cero_desde")
		return true
	# Golpes en espera de turno (ver aplicar_impactos): su muerte viene en ellos, no se le apaga antes.
	if not _impactos_en_espera.is_empty():
		b.erase("cero_desde")
		b["fx_apagar"] = true   # y cuando aterricen, la cola lo apaga (CombatFX._soltar_apagado)
		b["fx_apagar_aliado"] = es_aliado
		return false
	var ahora: float = Time.get_ticks_msec() / 1000.0
	if not b.has("cero_desde"):
		b["cero_desde"] = ahora
		# Si su golpe llega en la espera, la cola lo apaga al aterrizar (CombatFX._soltar_apagado).
		b["fx_apagar"] = true
		b["fx_apagar_aliado"] = es_aliado
		return false
	return ahora - float(b["cero_desde"]) >= T_ESPERA_IMPACTOS


# En el ESPEJO las acciones no se resuelven aqui: se le mandan al anfitrion, que es quien lleva la
# pelea. Devuelve true si ya se ha enviado (y por tanto hay que salir sin hacer nada mas).
func _enviar_si_espejo(tipo: String) -> bool:
	if not _pantalla._espejo:
		return false
	_responder_al_anfitrion({"tipo": tipo, "obj": _pantalla._target_idx})
	return true


# LA UNICA PUERTA DE SALIDA de las respuestas del espejo. Todas pasan por aqui para que ninguna se
# olvide de dos cosas: sellar la respuesta con el numero de lo que me pidieron, y APUNTAR que ya
# conteste a ese numero. Lo segundo es lo que hace que un reenvio del anfitrion no me vuelva a poner
# los botones de un turno que ya jugue (ver turno_mio y _pet_seq).
func _responder_al_anfitrion(accion: Dictionary) -> void:
	accion["seq"] = _seq_espejo
	# EN EL MAPA, donde he dejado a mi personaje: sellado con la accion (ver turno_mapa.pos_para_red).
	# Se lee ANTES de _ocultar_cajas y del cambio de estado, que dan el turno por acabado.
	if _pantalla.tactico:
		var pos: Array = _pantalla.turno_mapa.pos_para_red()
		if not pos.is_empty():
			accion["pos"] = pos
	_seq_contestada = _seq_espejo
	_pantalla._ocultar_cajas()
	_pantalla._state = _pantalla.State.ADVANCING
	_pantalla._traza_add("CONTESTO #%d '%s'" % [_seq_espejo, String(accion.get("tipo", "?"))])
	Net.peleas.enviar_accion(accion)
