# ============================================================
# MONTAR EL ESPEJO: setup, maniquies, foto, roster
# (tema de combat_espejo.gd: combat.espejo.montaje_espejo; llega a el por _esp)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _FichasEscaparate = preload("res://scripts/ui/espejo/fichas_escaparate.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Identidad de cada combatiente dentro de ESTA pelea (ver _uid_de). En el anfitrion se asigna sola;
# en el espejo se copia del roster, para poder casar fila con maniqui sin depender del nombre.
var _uid: Dictionary = {}
var _uid_seq: int = 0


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
	_esp.guardado_espejo._rev = int(roster.get("rev", 0))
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
	c.herida = float(d.get("herida", 0.0))   # (13/12) max_hp llega ya sin ella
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
	c.es_muro = bool(d.get("muro", false))
	c.mutacion = StringName(d.get("mutid", ""))   # CUAL (06/10): su sprite y su nombre
	c.grado_mut = int(d.get("mutg", 1 if c.mutante else 0))
	# (18/11) LA COSTRA DE SANGRE (Coagulo y Madre de las simas): no viaja, sale de su ficha como la de la sala. La pide lo
	# que se pinta de ella (la costra que se cuaja al chupar, el chorreo con el agua: CombatTactico._chupasimas_*).
	if c.mutacion != &"":
		var m_f: MutacionData = _esp.volcado_red._mutacion_de_ficha(c)
		if m_f != null:
			c.costra_sangre = m_f.costra_sangre
	# LA FICHA DE ESCAPARATE del aliado (aspecto + equipo). No es un PersonajeData de verdad -- no
	# tiene stats ni inventario --, solo lo justo para que JugadorSprites le monte las capas. Se
	# cuelga del maniqui porque Game.estados_mapa.pj_de_combatant no lo puede encontrar: en un espejo
	# _active_player_cs esta vacio (los personajes de verdad los lleva quien ejecuta la pelea).
	var pjd: Dictionary = d.get("pj", {})
	if not pjd.is_empty():
		c.pj_escaparate = _FichasEscaparate.de(pjd)   # guardada: los mismos aliados no se rehacen en cada pelea
		# EL TAMAÑO DE SU ESCUDO, que es lo que decide que escudo se dibuja en sus golpes (Escudazo,
		# Muro, Cobertura...: ver CapaHechizos._TEscudos._escudo_cara). En el que ejecuta la pelea lo pone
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
	_esp.atb_red._ult_atb = PackedByteArray()   # entra alguien: que le llegue el ATB ya, no al latido (ver _difundir_atb)
	var r: Dictionary = {"aliados": _fila_de_roster(_pantalla._aliados),
		"enemigos": _fila_de_roster(_pantalla._enemies), "rev": _esp.guardado_espejo._rev}
	# EN EL MAPA: la arena viaja con el roster, y el espejo se monta en el mapa si la trae (ver
	# Game.en_pelea.abrir_combate_espejo). Sin ella, el espejo abre la pantalla de siempre.
	var a: Rect2i = _pantalla.arena_celdas
	if a.has_area():
		r["arena"] = [a.position.x, a.position.y, a.size.x, a.size.y]
		if not _pantalla.arena_mascara.is_empty():
			r["arena_m"] = _pantalla.arena_mascara
	return r


func _cria_sin_formar(c: Combatant) -> bool:
	var i: int = _pantalla._enemies.find(c)
	if i < 0 or not _pantalla.final_pelea._slots_invocados.has(i):
		return false
	var cu: Node2D = _pantalla.turno_mapa.cuerpo_de(c)
	# UN CUERPO QUE AUN NO ES EL SUYO tambien cuenta como sin formar (27/10): la primera cria del brotado estrena el hueco
	# del propio brotado, y al darla de alta ese hueco aun apunta a su cuerpo (sin la marca de cria). Asi la marca salia
	# false, el espejo no la escondia y se veia formada antes de su vuelo (prueba_town_crias_red, a ratos). Todas las
	# invocaciones son crias (altas._invocar_slime) y su cuerpo lleva 'cria_brote' (Game.en_pelea.nacer_cria_aqui).
	return cu == null or not cu.has_meta("cria_brote") or _pantalla.turno_mapa.crias.cria_sin_formar(cu)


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
			"max_hp": c.max_hp, "hp": c.current_hp, "herida": c.herida,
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
			# (14/12) UN TROZO DE MURO de la Encerrona: tampoco sale en la barra de acciones del jugador.
			"muro": c.es_muro,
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
	_esp.instantanea_red._rev_pedida = false
	_esp.guardado_espejo._rev = int(roster.get("rev", _esp.guardado_espejo._rev))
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
			_pantalla.turno_mapa.caidos.morir_en_mapa(_pantalla._enemies[i])
			_pantalla._enemies[i] = c
			_pantalla.altas._revivir_bloque(i, c)
		else:
			_pantalla._enemies.append(c)
			var b: Dictionary = _pantalla.figuras._crear_bloque(c, i + 1, i)
			_pantalla._bloques.append(b)
			_pantalla._bloques_box.add_child(b["columna"])
		_pantalla._gauge[c] = 0.0
		if _pantalla._timeline != null and not c.es_muro:
			_pantalla._timeline.anadir(c, c.color_visual, null, str(i + 1))
		if bool(d.get("cria", false)):
			_pantalla.turno_mapa.crias.cria_por_llegar(c)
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
