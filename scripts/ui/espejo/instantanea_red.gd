# ============================================================
# LA INSTANTANEA: el log, valores, barras, estados, enfriamientos y lo volatil
# (tema de combat_espejo.gd: combat.espejo.instantanea_red; llega a el por _esp)
# ============================================================
extends RefCounted

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ESPEJO: ya he pedido el roster y estoy esperandolo (para no pedirlo en cada instantanea).
var _rev_pedida := false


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
var _log_recibidas: int = 0      # ESPEJO: frases de la pelea que ya tengo (las mias propias no cuentan)
var _log_pedido: bool = false    # ESPEJO: ya he pedido el registro entero y aun no ha llegado

func instantanea() -> Dictionary:
	# 'vel' va en CADA instantanea (no solo en el roster) para que si el dueño la cambia a mitad de
	# pelea, al que la espeja le cambie sola. Es un float: sale mas barato que un aviso aparte.
	return {"a": _valores(_pantalla._aliados, true), "e": _valores(_pantalla._enemies),
		"turno": _pantalla._aliados.find(_pantalla._player), "log": _trozo_log(),
		"logn": _pantalla._log_lines.size(), "fin": _pantalla._state == _pantalla.State.FINISHED,
		"huida": _pantalla._acabo_huyendo,   # (26/10) acabo porque huisteis: lo mira Game.grupo._aplicar_huida
		"rev": _esp.guardado_espejo._rev, "vel": _pantalla._vel_pelea,
		# Los CIRCULOS MAGICOS (26/09): quien recita, que magia y cuantas frases, y como acabaron los ultimos.
		"circ": _pantalla.turno_mapa.circulos_magicos.circulos_para_red()}


# Las frases escritas desde la ultima instantanea (como mucho _LOG_TROZO_MAX, las ultimas).
func _trozo_log() -> Array:
	var n: int = _pantalla._log_lines.size()
	var desde: int = maxi(_esp.guardado_espejo._log_enviadas, n - _LOG_TROZO_MAX)
	_esp.guardado_espejo._log_enviadas = n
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
			[c.runa_escudo_agua, c.runa_escudo_max, c.runa_agua_paradas, 2 if c.escudo_luz else (1 if c.escudo_es_jaula() else 0),
				preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(c)],   # (12/12) y SU ELEMENTO: color de burbuja y barra
			# El campo 12, LA COSTRA DE AMBAR (el Tocon ambarino, 02/11): lo que le queda y con lo que empieza (su tramo en
			# la barra y la hoja sin ambar mientras esta rota salen de aqui en el espejo); y lo hinchada que va la
			# garrapata del ambar (su hoja).
			# Y las cargas de las arañas mutantes: lo que se ve de lo cargada que esta.
			# Y lo que le falta a la capa para volver (los puntos de encima: TacticoTrent).
			# (20/11) Y la FASE DE LA LUNA y la PACIENCIA del acechador mutante (la luna del cielo y sus puntos).
			# (20/11, prueba_mut_acechador_espejo) Y LO QUE CARGA (su id de red; -1 nada): en el espejo nadie lo ponia, y sin el
			# ni la luna temblaba mientras el Cazador carga la Caida ni se veia la pose de carga de ningun bicho.
			[c.costra, c.costra_max, c.hinchazon, c.cargas, c.carga_tope, c.costra_espera, c.costra_turnos, c.fase_luna,
				c.paciencia_carga, IdsRed.de_o_texto(c.charging) if c.charging != null else -1,
				snappedf(c.alma, 0.1), c.alma_max, c.recompone],   # (14/12) la barra de almas del Rey inmortal;   # (22/11) montada: texto
			# El campo 13, LOS ESTADOS (04/11, playtest: la rata 'en las sombras' se veia entera). El maniqui no tenia ninguno, y
			# todo lo que se pinta preguntandole a su estado (las sombras, el sigilo, la resina, la savia, la furia del rey...)
			# decia que no en el espejo, que es donde se juega de verdad: la pelea la lleva la sala.
			_estados_red(c),
			# El campo 14, QUIEN TE TIENE PROVOCADO (10/11, la Provocacion de tu personaje florecido): tu pantalla no deja
			# apuntar a otro mientras dure. Indice en _enemies, -1 nadie.
			_pantalla._enemies.find(_pantalla.objetivos.provocador_mio(c)) if aliados else -1,
			# El campo 15, LAS BARRAS DE CONTROL (01/12): [cargas, lo que pide] de cada control, en el orden de
			# StatusEffects.CONTROL. Viven en la maquina que lleva la pelea; sin esto las barras del espejo salian vacias.
			_barras_red(c),
			# El campo 16, LA HERIDA DEL VACIO (13/12): lo que se ha comido de su vida maxima (el campo 4 ya va sin ella).
			snappedf(c.herida, 0.0001),
			# El campo 17, COMO SE VE SU IMBUICION (13/12): el maniqui no la llevaba y un Filo o un Manto puesto a media pelea no se
			# veia en la pantalla del jugador. Con la corona del Heraldo del Vacío dentro.
			ImbueVisual.de_combatiente(c)])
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

func numeros_de(c: Combatant) -> Array:
	return _esp.volcado_red._numeros_espejo.get(c, [])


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
	var rev: int = int(snap.get("rev", _esp.guardado_espejo._rev))
	if rev != _esp.guardado_espejo._rev and not _rev_pedida:
		_rev_pedida = true
		Net.peleas.pedir_roster_pelea()
	_esp.volcado_red._volcar(_pantalla._aliados, snap.get("a", []))
	if snap.get("circ") is Dictionary:
		_pantalla.turno_mapa.circulos_magicos.aplicar_circulos_red(snap["circ"])
	_esp.volcado_red._volcar(_pantalla._enemies, snap.get("e", []))
	_esp.volcado_red._apagar_caidos()
	var t: int = int(snap.get("turno", -1))
	if t >= 0 and t < _pantalla._aliados.size():
		_pantalla._player = _pantalla._aliados[t]
	if snap.has("log"):
		_aplicar_trozo_log(snap["log"], int(snap.get("logn", 0)))
	if bool(snap.get("fin", false)):
		_pantalla._state = _pantalla.State.FINISHED
		_pantalla._acabo_huyendo = bool(snap.get("huida", false))
		# Igual que en _end(): cuando se haya visto el ultimo golpe (ver mostrar_continuar).
		_pantalla.final_pelea.mostrar_continuar()
		_pantalla.submenus._ocultar_cajas()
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
	return {"hp": c.current_hp, "herida": c.herida, "mp": c.current_mp, "en": c.current_energy, "foco": c.foco_cargas,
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
			c.imbue_tope, c.imbue_reparto, c.imbue_extra_estado, c.imbue_extra_prob, c.heraldo_corona]}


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
	preload("res://scripts/core/combatant/herida_vacio.gd").fijar(c, float(v.get("herida", c.herida)))   # antes de la vida: cambia su tope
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
		c.heraldo_corona = int(imb[13]) if imb.size() >= 14 else 0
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
