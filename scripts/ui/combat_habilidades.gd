# ============================================================
#  combat_habilidades.gd  (tema de la pantalla de combate: combat.habilidades)
#  HABILIDADES DE ARMA en combate: el submenu del loadout, a quien van (enemigo, area, aliado), las
#  CARGAS que sueltas tu, la resolucion golpe a golpe y los estados que tiran. Lo demas, a _pantalla.
# ============================================================
extends RefCounted
# (22/11) los arboles de habilidades (ver scripts/core/mejoras.gd)
const Mejoras = preload("res://scripts/core/mejoras.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null
# El % de mana de la habilidad (AbilityData.mana_gain_pct) ya se cobro en este uso (va una vez, no por golpe).
var _mana_pct_cobrado := false


# (02/12) LAS TRES ARMAS GRANDES (martillo, hacha, mandoble): lo de sus arboles, aparte (ver combat_armas_grandes.gd).
const ArmasGrandes = preload("res://scripts/ui/combat_armas_grandes.gd")
var grandes = null
# (03/12) EL ARCO Y LA BALLESTA, igual (ver combat_tiro.gd).
const Tiro = preload("res://scripts/ui/combat_tiro.gd")
var tiro = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	grandes = ArmasGrandes.new(pantalla, self)
	tiro = Tiro.new(pantalla, self)


# --- ATAQUES DE CARGA: la sueltas TU, y eliges a quien ------------------------------------------
#
# Gemelas de las tres de arriba (_mostrar_disparo / _pintar_disparo / lanzar_conjuro) y por el mismo
# motivo: hay un turno en el que la unica accion posible es "soltar esto", y hay que preguntarle al
# DUEÑO del personaje, no resolverlo con el objetivo que tenga marcado esta pantalla.

# La carga esta lista y hay que decidir a quien cae. Gemela de _pedir_accion_del_turno.
func _pedir_soltar_carga(ab: AbilityData) -> void:
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(_pantalla._player, 0))
	# Caido de la red (en su rato de cortesia): la carga se suelta sola sobre el objetivo de ahora.
	if dueno != 0 and Net.peleas.esta_caido(dueno):
		_soltar_la_carga()
		return
	if dueno != 0 and not Net.peleas.esta_en_mi_pelea(dueno, _pantalla.pelea):
		# Ya no esta en la pelea: pedirle la orden seria esperar para siempre (mismo criterio que
		# _pedir_accion_del_turno).
		_pantalla.salidas.sacar_a(dueno)
		return
	if dueno != 0:
		_pantalla.submenus._ocultar_cajas()
		_pantalla._set_log("%s ya puede soltar %s. Esperando su objetivo..." % [_pantalla._player.nombre, ab.nombre])
		_pantalla.espejo._pedir_a_remoto(dueno, {"tipo": "soltar", "nombre": ab.nombre})
		return
	_pintar_soltar(ab.nombre)


# UN SOLO BOTON, y SIN cancelar: la energia y el cooldown se pagaron al empezar la carga (ver
# _empezar_carga_jugador), asi que aqui ya no hay vuelta atras. Se reusa _cast_box, que es la caja
# dinamica que ya existe para esto; _actions_box es una rejilla de botones fijos.
func _pintar_soltar(nombre: String) -> void:
	_pantalla.submenus._ocultar_cajas()
	for c in _pantalla._cast_box.get_children():
		c.queue_free()
	# El objetivo por defecto tiene que ser uno VIVO: si el marcado es un cadaver, lo que ve el
	# jugador no seria lo que va a pasar (el anfitrion cae al primer vivo en _objetivo()).
	_apuntar_al_primer_vivo()
	var b := Button.new()
	b.text = "⚡ ¡Soltar %s!" % nombre
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, _pantalla.submenus.ALTO_BOTON_ACCION)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_on_soltar_pulsado)
	_pantalla._cast_box.add_child(b)
	_pantalla.submenus._alto_panel(_pantalla.submenus.ALTO_BOTON_ACCION)
	_pantalla._cast_box.visible = true
	_pantalla._set_log("Ya se puede soltar %s: elige el objetivo." % nombre)
	_pantalla.submenus._ocultar_log()   # el boton ocupa el sitio del historial, igual que el de disparo


# Si el objetivo marcado esta muerto (o no hay), se apunta al primer vivo y se repinta la seleccion.
func _apuntar_al_primer_vivo() -> void:
	if _pantalla._target_idx >= 0 and _pantalla._target_idx < _pantalla._enemies.size() and _pantalla._enemies[_pantalla._target_idx].is_alive():
		return
	for i in _pantalla._enemies.size():
		if _pantalla._enemies[i].is_alive():
			_pantalla.figuras._seleccionar(i)
			return


# ESPEJO: mi carga esta lista, el boton va aqui. Con los DOS guardias de eco de lanzar_conjuro, o el
# reenvio del heartbeat me repinta el boton de una carga que ya solte.
func soltar_carga(nombre: String, seq: int = 0) -> void:
	if not _pantalla._espejo:
		return
	if seq != 0 and seq == _pantalla.espejo._seq_contestada:
		_pantalla._traza_add("me repiten la carga #%d, que YA conteste: la ignoro" % seq)
		return
	if seq != 0:
		_pantalla.espejo._seq_espejo = seq
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla._cast_box != null and _pantalla._cast_box.visible:
		return   # repeticion del anfitrion: ya tengo el boton delante
	_pantalla._traza_add("ME PIDEN SOLTAR (#%d) %s" % [seq, nombre])
	_pantalla._state = _pantalla.State.WAITING_PLAYER
	_pintar_soltar(nombre)


# El boton. En el espejo NO se pasa por _usar_habilidad: su rama espejo manda {"tipo": "habilidad"},
# que _encaja_con_lo_pedido rechazaria contra un "soltar" pendiente y dejaria la pelea colgada hasta
# el heartbeat.
func _on_soltar_pulsado() -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER:
		return
	if _pantalla._espejo:
		_pantalla.espejo._responder_al_anfitrion({"tipo": "soltar", "obj": _pantalla._target_idx})
		return
	_soltar_la_carga()


# La orden, ya con objetivo. Un solo sitio para los dos caminos (el boton local y el remoto).
func _soltar_la_carga() -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER or _pantalla._player == null or _pantalla._player.charging == null:
		return
	if not _pantalla._player.is_alive():
		return   # se lo han llevado entre la peticion y la respuesta
	var ab: AbilityData = _pantalla._player.charging
	_pantalla._player.charging = null
	_pantalla._player.charge_left = 0
	# 'soltando': ni cobra energia ni arranca cooldown otra vez, que se pagaron al empezarla.
	_usar_habilidad(ab, true)


# ============================================================
#  HABILIDADES (KAN-57): submenu del loadout + resolucion
# ------------------------------------------------------------
func _accion_habilidad() -> void:
	_pantalla.submenus._ocultar_cajas()
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	# EN EL ORDEN DE LOS HUECOS, el que pusiste tu arrastrando en el gestor. Antes esto hacia un
	# sort_custom por coste de energia descendente y tiraba tu orden entero: daba igual donde
	# colocaras cada habilidad, en la pelea salian como quisiera el coste. Y el gestor tiene cuatro
	# huecos justamente para que el 1 sea el que tienes mas a mano.
	var abils: Array = _pantalla._player.abilities_combate.duplicate()
	# Hasta el ULTIMO hueco ocupado, no siempre los cuatro: los huecos de EN MEDIO se pintan vacios
	# (si no, el 3 se subiria al sitio del 2 y las posiciones dejarian de ser fijas), pero los que
	# sobran AL FINAL no se pintan, que serian botones muertos colgando.
	var ultimo: int = -1
	for i in abils.size():
		if abils[i] != null:
			ultimo = i
	var celdas: int = ultimo + 1
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	for i in celdas:
		var ab = abils[i]
		if ab == null:
			# Un hueco que dejaste vacio a proposito. Ocupa su sitio y no hace nada.
			var vacio := Button.new()
			vacio.text = "—"
			vacio.disabled = true
			vacio.tooltip_text = "Hueco %d, sin habilidad puesta" % (i + 1)
			_pantalla.submenus._celda_submenu(vacio)
			grid.add_child(vacio)
			continue
		# CARGAR (arco y ballesta): su propio boton, que abre la lista de municion de la bolsa.
		if ab.cargar_municion > 0:
			grid.add_child(_boton_cargar(ab))
			continue
		if ab.untar:
			grid.add_child(_boton_untar(ab))
			continue
		var tras_prep: bool = not _pantalla._preps_turno.is_empty()
		var manos: int = _pantalla._player.ability_manos(ab)
		var es_conv: bool = ab.energia_a_mana > 0.0   # Canalizar: gasta toda la energia
		var coste: float = _pantalla._player.current_energy if es_conv else _pantalla._player.coste_hab(ab, manos)
		var cd_left: int = _pantalla._player.ability_cd_left(ab)
		var b := TooltipButton.new()
		var cd_txt := "  ⏳%d" % cd_left if cd_left > 0 else ""
		var costo_txt := ("toda EN → %.1f MP" % (coste / ab.energia_a_mana)) if es_conv else ("%.0f EN" % coste)
		# A media anchura no cabe todo: en el boton van el nombre, el coste y el cooldown (que es
		# lo que decide si puedes pulsarlo AHORA), y las cargas de Foco se quedan para el tooltip.
		var foco_txt := "  🔮%d cargas" % ab.foco_cargas if ab.foco_cargas > 0 else ""
		b.text = "%s  (%s)%s" % [ab.nombre, costo_txt, cd_txt]
		# Tooltip: datos DERIVADos de los campos (resumen) + el sabor de la descripcion.
		b.tooltip_text = foco_txt.strip_edges() + "\n" + ab.resumen(manos, false, _pantalla._player) if foco_txt != "" else ab.resumen(manos, false, _pantalla._player)
		if ab.descripcion != "":
			b.tooltip_text += "\n\n" + ab.descripcion
		if tras_prep:
			b.disabled = true
			b.tooltip_text = "⛔ Ya te has preparado este turno: solo la otra preparación\n\n%s" % b.tooltip_text
		elif cd_left > 0:
			b.disabled = true
			b.tooltip_text = "⛔ Se recarga en %d turno%s\n\n%s" % [cd_left, "" if cd_left == 1 else "s", b.tooltip_text]
		elif ab.foco_cargas > 0 and _pantalla._player.foco_cargas > 0:
			b.disabled = true
			b.tooltip_text = "⛔ Aún te quedan %d cargas de Foco arcano: gástalas antes\n\n%s" % [_pantalla._player.foco_cargas, b.tooltip_text]
		elif es_conv and _pantalla._player.current_energy < ab.energia_a_mana:
			b.disabled = true
			b.tooltip_text = "⛔ Necesitas al menos %.0f de energía\n\n%s" % [ab.energia_a_mana, b.tooltip_text]
		elif not es_conv and not _pantalla._player.has_energy(coste):
			b.disabled = true
			b.tooltip_text = "⛔ Sin energía suficiente\n\n%s" % b.tooltip_text
		elif ab.excluye_al_lanzador() and _aliados_hab(ab).is_empty():
			b.disabled = true
			b.tooltip_text = "⛔ No tienes a nadie más a quien cubrir\n\n%s" % b.tooltip_text
		# Las que caen sobre un aliado preguntan A QUIEN antes de resolverse, igual que un Filo.
		# EN EL MAPA, las que ya estan hechas se APUNTAN antes de salir (ver turno_mapa.apuntado.apuntar). Tambien las de
		# un aliado (Escolta, Muro): se le apunta en el suelo en vez de elegirlo en una lista.
		if _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
			b.pressed.connect(_pantalla.turno_mapa.apuntado.apuntar.bind(ab))
		elif ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
			b.pressed.connect(_elegir_aliado_habilidad.bind(ab))
		else:
			b.pressed.connect(_usar_habilidad.bind(ab))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, celdas, _pantalla.turno_jugador._mostrar_acciones)
	_pantalla.submenus._ocultar_log()   # el submenu ocupa el sitio del historial


# ============================================================
#  CARGAR (02/10): la municion de material del arco y la ballesta
# ============================================================
# El arma de la mano activa (WeaponData.Tipo), que es la que dice si son flechas o virotes.
func _arma_activa() -> int:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(_pantalla._player)
	var w: WeaponData = pj.equipped_main as WeaponData if pj != null else null
	return int(w.tipo) if w != null else -1

# El TIER del arma de la mano activa (1 si no hay ficha): el tope del veneno de la daga va por el.
func _tier_arma_activa() -> int:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(_pantalla._player)
	return maxi(1, Game.desgaste.equip_tier("main", pj)) if pj != null else 1

func _boton_cargar(ab: AbilityData) -> Button:
	var b := TooltipButton.new()
	var p: Combatant = _pantalla._player
	var cargadas: String = "  🏹%d" % p.municion_quedan() if p.municion_quedan() > 0 else ""
	b.text = "%s  (no acaba el turno)%s" % [ab.nombre, cargadas]
	b.tooltip_text = "No acaba el turno: después te quedan el básico, Defender, Pasar o la otra preparación.\n\n%s" % ab.descripcion
	if p.municion_quedan() > 0:
		b.tooltip_text = "Llevas cargadas %d × %s.\n\n%s" % [p.municion_quedan(), p.municion.nombre, b.tooltip_text]
	if _pantalla.prep_hecha(ab):
		b.disabled = true
		b.tooltip_text = "⛔ Ya has cargado este turno\n\n%s" % b.tooltip_text
	elif Game.consumo.municion_en_bolsa(_arma_activa()).is_empty():
		b.disabled = true
		b.tooltip_text = "⛔ No llevas munición para esta arma en la bolsa\n\n%s" % b.tooltip_text
	b.pressed.connect(_elegir_municion.bind(ab))
	_pantalla.submenus._celda_submenu(b)
	return b

# La lista: un boton por tipo de municion de la bolsa, con cuantas hay y lo que suma.
func _elegir_municion(ab: AbilityData) -> void:
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	var lista: Array = Game.consumo.municion_en_bolsa(_arma_activa())
	for fila in lista:
		var md: MunicionData = fila["md"]
		var b := TooltipButton.new()
		b.text = "%s  ×%d  (+%d %% de daño)" % [md.nombre, int(fila["n"]), roundi(md.dano_bonus * 100.0)]
		b.tooltip_text = "Carga hasta %d. Se cargan primero las de mejor calidad.\n\n%s" % [ab.cargar_municion, md.descripcion]
		b.pressed.connect(_cargar.bind(ab, md))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, lista.size(), _accion_habilidad)

# Saca la municion de MI bolsa y la carga. En el espejo, la bolsa es la mia: se saca aqui y al anfitrion solo le
# viaja que y de que calidades (como la pocion).
func _cargar(ab: AbilityData, md: MunicionData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER and not _pantalla._espejo:
		return
	var cals: Array = Game.consumo.sacar_municion_de_bolsa(md, ab.cargar_municion)
	if cals.is_empty():
		return
	if _pantalla._espejo:
		_pantalla.espejo._responder_al_anfitrion({"tipo": "cargar", "ruta": md.resource_path, "cals": cals,
			"hab": ab.resource_path})
		return
	aplicar_carga(ab, md, cals)

# Quien lleva la pelea la pone en el combatiente. NO acaba el turno (03/10): se apunta como preparacion hecha y se
# vuelve a pedir la accion, ya recortada (ver combat._preps_turno).
func aplicar_carga(ab: AbilityData, md: MunicionData, cals: Array) -> void:
	var p: Combatant = _pantalla._player
	p.cargar_municion(md, cals)
	_pantalla._set_log("🏹 %s carga %d × %s." % [p.nombre, cals.size(), md.nombre.to_lower()])
	_pantalla.turno_jugador.seguir_tras_preparacion(ab)


# ============================================================
#  UNTAR (03/10): las unturas de la boticaria en el arco y la ballesta
# ============================================================
# Las unturas que llevo en la bolsa: [{c: ConsumableData, n}], las de mas tier primero.
func _unturas_en_bolsa() -> Array:
	var out: Array = []
	for c in Game.consumables:
		if c != null and (c as ConsumableData).es_untura() and int(Game.consumables[c]) > 0:
			out.append({"c": c, "n": int(Game.consumables[c])})
	out.sort_custom(func(a, b): return int(a["c"].tier) > int(b["c"].tier))
	return out

func _boton_untar(ab: AbilityData) -> Button:
	var b := TooltipButton.new()
	b.text = "%s  (no acaba el turno)" % ab.nombre
	b.tooltip_text = "No acaba el turno: después te quedan el básico, Defender, Pasar o la otra preparación.\n\n%s" % ab.descripcion
	if _pantalla.prep_hecha(ab):
		b.disabled = true
		b.tooltip_text = "⛔ Ya has untado este turno\n\n%s" % b.tooltip_text
	elif _unturas_en_bolsa().is_empty():
		b.disabled = true
		b.tooltip_text = "⛔ No llevas unturas en la bolsa (las hace la boticaria)\n\n%s" % b.tooltip_text
	b.pressed.connect(_elegir_untura.bind(ab))
	_pantalla.submenus._celda_submenu(b)
	return b

# La lista: un boton por untura de la bolsa, con cuantas hay y lo que hace.
func _elegir_untura(ab: AbilityData) -> void:
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	var lista: Array = _unturas_en_bolsa()
	for fila in lista:
		var cons: ConsumableData = fila["c"]
		var b := TooltipButton.new()
		b.text = "%s  ×%d" % [cons.nombre, int(fila["n"])]
		b.tooltip_text = cons.resumen_untura()
		if _pantalla._player.tiene_imbue():
			b.tooltip_text += "\n\nSustituye a lo que lleves puesto en el arma."
		b.pressed.connect(_untar.bind(ab, cons))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, lista.size(), _accion_habilidad)

# Gasta el frasco de MI bolsa y la unta. En el espejo, la bolsa es la mia: se gasta aqui y al anfitrion solo le
# viaja cual (como la pocion).
func _untar(ab: AbilityData, cons: ConsumableData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER and not _pantalla._espejo:
		return
	if not Game.consumo.gastar_consumible(cons):
		return
	if _pantalla._espejo:
		_pantalla.espejo._responder_al_anfitrion({"tipo": "untar", "ruta": cons.resource_path, "hab": ab.resource_path})
		return
	aplicar_untura(ab, cons)

# Quien lleva la pelea la pone en el combatiente como imbuicion del ARMA y sigue el turno (es una preparacion).
# OJO: como todas las imbuiciones, SUSTITUYE a la que hubiera (un Filo, un Manto, otra untura).
func aplicar_untura(ab: AbilityData, cons: ConsumableData) -> void:
	var p: Combatant = _pantalla._player
	var reparto: Array = cons.untura_reparto
	p.aplicar_imbue(cons.untura_elemento, cons.untura_pct, cons.untura_usos, false,
		cons.untura_estado, cons.untura_prob, Elementos.INTENSIDAD_IMBUIDO, 0.0, true, 1.0, false,
		reparto.size() if not reparto.is_empty() else -1, reparto,
		cons.untura_extra_estado, cons.untura_extra_prob)
	_pantalla._set_log("🧪 %s unta el arma con %s (%d ataques)." % [p.nombre, cons.nombre.to_lower(), cons.untura_usos])
	_pantalla.turno_jugador.seguir_tras_preparacion(ab)


# --- EL ALCANCE, que ahora vive en combat_geometria.gd -----------------------------------------
# A quien alcanza un area y a quien se redirige un golpe que se queda sin objetivo dependen de COMO
# estan colocados los combatientes, asi que se mudaron al tema `geo` (ver su cabecera). Estos dos
# nombres se quedan como puerta: los llama la resolucion golpe a golpe de aqui abajo.
func _objetivos_hab(ab: AbilityData, principal: Combatant) -> Array[Combatant]:
	return _pantalla.geo._objetivos_hab(ab, principal)


func _siguiente_vivo(muerto: Combatant) -> Combatant:
	return _pantalla.geo._siguiente_vivo(muerto)


# Resuelve UN golpe de habilidad sobre 'objetivo' con 'escala' extra (área: salpicón o falloff
# del barrido; 1.0 = golpe pleno). Aplica daño, imbuición, maná por golpe y —si la habilidad es
# efectos_por_golpe— sus estados. Devuelve un dict con lo necesario para acumular y loguear.
# 'etq' etiqueta el objetivo en el log cuando hay varios ("" en single-target).
# LA MUNICION DE LA HABILIDAD que se esta soltando (arco y ballesta): su bonus, de que es la punta (la semilla de
# los golpes, ver DistanciaAire.semilla_con_punta), los tiros gastados y a quien le ha entrado cada golpe (para
# clavarlas y recogerlas al final, ver cerrar_tiros_hab).
var _mult_mun: float = 1.0
var _semilla_mun: int = 0
var _tiros_hab: Array = []
var _golpes_mun: Array = []   # [{c, evadido}]

func _preparar_municion_hab(ab: AbilityData) -> void:
	_mult_mun = 1.0
	_semilla_mun = 0
	_tiros_hab = []
	_golpes_mun = []
	var p: Combatant = _pantalla._player
	if not p.a_distancia or ab.dano_mult <= 0.0:
		return
	for k in maxi(0, ab.municion_por_uso):
		var tiro: Dictionary = p.disparar_municion()
		if tiro.is_empty():
			break
		_tiros_hab.append(tiro)
	var md: MunicionData = _tiros_hab[0]["md"] if not _tiros_hab.is_empty() else null
	if md != null:
		_mult_mun = 1.0 + md.dano_bonus
	_semilla_mun = DistanciaAire.semilla_con_punta((randi() & 0x3FFFFFFF) | 1, md)

# Al cerrar la accion: cada tiro gastado se apunta donde acabo (en el que le entro, o al suelo detras si lo esquivo
# o sobran tiros), como los del basico (Combatant.municion_disparada -> combat.acciones._recoger_flechas).
func cerrar_tiros_hab() -> void:
	var p: Combatant = _pantalla._player
	if p == null or _tiros_hab.is_empty():
		_tiros_hab = []
		return
	for k in _tiros_hab.size():
		var g: Dictionary = _golpes_mun[mini(k, _golpes_mun.size() - 1)] if not _golpes_mun.is_empty() else {}
		var v: Combatant = g.get("c")
		var clavada: Combatant = v if v != null and not bool(g.get("evadido", false)) else null
		var al_suelo: Vector2 = _pantalla.turno_mapa.disparos.detras_de(p, v) if v != null else Vector2.INF
		p.municion_disparada.append({"md": _tiros_hab[k]["md"], "cal": int(_tiros_hab[k]["cal"]), "en": clavada,
			"pos": al_suelo})
	_tiros_hab = []
	_golpes_mun = []


# (09/11) LA RESPUESTA DEL ENEMIGO EN GUARDIA (tu personaje florecido) a tu habilidad: UNA por accion y por enemigo, como
# la tuya a las suyas (si no, seis golpes contra una rodela serian seis ripostes). Se dice en el registro aparte.
var _ya_respondieron: Array = []

func _respuesta_enemiga(objetivo: Combatant, evadido: bool, defendiendo: bool) -> void:
	if _ya_respondieron.has(objetivo) or not objetivo.energia_de_jugador:
		return
	var txt: String = _pantalla.pasivas_mult.respuesta_enemiga(objetivo, _pantalla._player, evadido, defendiendo)
	if txt != "":
		_ya_respondieron.append(objetivo)
		_pantalla._log_extra(txt)


# LO QUE LE SUMA EL ARBOL A ESTE GOLPE (24/11): las bajas que lleva la habilidad (Tajos que persiguen) y el remate del
# ultimo golpe a quien lleva el estado (Remate). Lo comparte el simulador: por eso es una funcion suelta.
static func mult_arbol_golpe(ab: AbilityData, objetivo: Combatant, i: int, bajas: int, ultimo: int) -> float:
	var m: float = 1.0
	if ab.bonus_por_baja > 0.0 and bajas > 0:
		m *= 1.0 + ab.bonus_por_baja * float(mini(bajas, ab.bonus_por_baja_max))
	if ab.remate_estado >= 0 and i == ultimo and objetivo != null and objetivo.has_status(ab.remate_estado):
		m *= ab.remate_mult
	# (25/11) BUSCAR EL HUECO / COMPAS: cada golpe un poco mas que el anterior. ULTIMA ESTOCADA / REMATE DEL BAILE.
	if ab.golpe_creciente > 0.0 and i > 0:
		m *= 1.0 + ab.golpe_creciente * float(i)
	if not is_equal_approx(ab.ultimo_golpe_mult, 1.0) and i == ultimo:
		m *= ab.ultimo_golpe_mult
	# (25/11) ESTOCADA DOBLE: los golpes despues del primero, a su parte.
	if i > 0 and not is_equal_approx(ab.golpe_siguiente_mult, 1.0):
		m *= ab.golpe_siguiente_mult
	if ab.bonus_vida_baja > 0.0 and objetivo != null and objetivo.max_hp > 0.0 \
			and objetivo.current_hp < objetivo.max_hp * ab.vida_baja_umbral:
		m *= 1.0 + ab.bonus_vida_baja
	# (26/11, espada corta) ROMPER LA GUARDIA / SOBRE LO MARCADO / AL QUE COJEA: al que ya lleva el estado.
	if ab.extra_si_estado >= 0 and ab.extra_si_estado_mult > 0.0 and objetivo != null and objetivo.has_status(ab.extra_si_estado):
		m *= 1.0 + ab.extra_si_estado_mult
	# (01/12, la maza) CONTRA EL ATURDIDO: al que ya esta Aturdido o Lento. REMATAR EN EL SUELO: al Derribado. ESCUDO PESADO:
	# el golpe de escudo del Aplastamiento.
	if ab.extra_si_control > 0.0 and objetivo != null 			and (objetivo.aturdido() or objetivo.has_status(StatusEffects.Id.LENTO)):
		m *= 1.0 + ab.extra_si_control
	if ab.extra_si_derribado > 0.0 and objetivo != null and objetivo.has_status(StatusEffects.Id.DERRIBADO):
		m *= 1.0 + ab.extra_si_derribado
	if not is_equal_approx(ab.escudazo_mult, 1.0) and ab.golpe_es_de_escudo(i):
		m *= ab.escudazo_mult
	# (25/11) SOBRE LO TOCADO (Punzada al nervio): al que ya esta Debil o Lento.
	if ab.extra_si_tocado > 0.0 and objetivo != null 			and objetivo.has_status(StatusEffects.Id.NERVIO_TOCADO):
		m *= 1.0 + ab.extra_si_tocado
	return m


# SALIR DE LAS SOMBRAS: el primer ataque oculto ya ha pegado con su bonus; se sale del sigilo.
static func gastar_salir_de_sombras(p: Combatant) -> void:
	if p != null and p.sigilo("golpe") > 0.0:
		p.quitar_estado(StatusEffects.Id.VELO_HUMO)


# LO QUE HACEN LOS ARBOLES AL ACABAR LA HABILIDAD (24/11: Desaparecer y Oportunista), tras sus golpes y los estados que
# se pone quien la usa. Devuelve lineas del log.
# (25/11) RETO (En guardia): hasta donde llega (px en el mapa).
const RETO_RADIO := 150.0

# ENTRAR EN GUARDIA con la postura 'ab' (En guardia, con su arbol). 'de_la_habilidad' = la has usado tu: frena tu barra
# (guardia_spd_mult) y te quita la prisa si lo pide. PASO DE GUARDIA (Paso ligero) entra sin ninguna de las dos.
# Devuelve lineas del log.
func poner_guardia(pg: Combatant, ab: AbilityData, de_la_habilidad: bool) -> Array:
	var out: Array = []
	if pg == null or ab == null:
		return out
	pg.en_guardia = true
	pg.guardia_spd_mult = ab.guardia_spd_mult if de_la_habilidad else 1.0
	pg.guardia_capa = ab.evasion_bonus + ab.guardia_capa_extra   # (25/11) como CAPA de esquiva, no sumada
	pg.guardia_todos_lados = ab.guardia_todos_lados
	pg.guardia_contra_critico = ab.guardia_contra_critico
	pg.guardia_paso = ab.guardia_paso
	pg.guardia_respiro = ab.guardia_respiro
	pg.guardia_paciencia = ab.guardia_paciencia
	pg.guardia_no_cae = ab.guardia_no_cae
	# (25/11, el jefe) LA HABILIDAD te quita tus efectos de mas velocidad: la guardia tiene que durar.
	if de_la_habilidad and ab.guardia_quita_prisa:
		for e in pg.statuses.duplicate():
			if float(e.d.get("spd_mult", 1.0)) > 1.0:
				pg.quitar_estado(e.id())
	# RETO: los enemigos de cerca te ponen arriba en su amenaza (como la Provocacion, sin obligarles).
	if ab.guardia_reto:
		var cerca: Array = _pantalla._vivos().filter(func(e): return _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(pg)) <= RETO_RADIO)
		if not cerca.is_empty():
			_pantalla.objetivos.provocar_amenaza(pg, cerca)
			out.append("%s reta a %d enemigo%s" % [pg.nombre, cerca.size(), "" if cerca.size() == 1 else "s"])
	pg.guardia_contra_mult = ab.contra_mult
	pg.guardia_contra_escudo = ab.contra_con_escudo
	# (30/11, Postura de rodela) lo de su arbol
	pg.guardia_contra_aturde = ab.guardia_contra_aturde
	pg.guardia_contra_retrasa = ab.guardia_contra_retrasa
	pg.guardia_baila = ab.guardia_baila
	pg.guardia_aparta = ab.guardia_aparta
	pg.guardia_lee = ab.guardia_lee
	pg.guardia_barata = ab.coste(1) * ab.postura_barata if de_la_habilidad else 0.0
	pg.guardia_tocada = false
	pg.guardia_mas = ab.postura_larga if de_la_habilidad else 0
	if pg.guardia_mas > 0:   # y el escudo arriba, lo mismo
		pg.guardia_turnos_quedan = maxi(pg.guardia_turnos_quedan, pg.guardia_mas)
	# (26/11, el jefe) EN GUARDIA CON RODELA: la postura se suma a la de la rodela (que con el estoque no sale): el escudo
	# ARRIBA (paras lo que no esquivas y la rodela lo devuelve, ShieldData.contra_prob) ademas de la contra al esquivar.
	if lleva_rodela(pg) and not ab.contra_con_escudo:
		_pantalla.acciones._poner_en_defensa(pg)
		out.append("%s alza la rodela" % pg.nombre)
	return out


# ¿Lleva un escudo PEQUEÑO en la otra mano? (En guardia con rodela)
static func lleva_rodela(c: Combatant) -> bool:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	return pj != null and pj.equipped_off is ShieldData \
		and int((pj.equipped_off as ShieldData).tamano) == ShieldData.Tamano.PEQUENO


# PASO DE GUARDIA: la guardia que entra es la de TU En guardia (con tu arbol); sin ella, la de su ficha.
const RUTA_EN_GUARDIA := "res://resources/abilities/en_guardia.tres"

func _tu_en_guardia(p: Combatant) -> AbilityData:
	for ab in p.abilities_combate:   # (las del loadout ya vienen montadas con su arbol)
		if ab is AbilityData and (ab as AbilityData).postura_contraataque:
			return ab
	# sin llevarla puesta: la ficha con los nodos que tenga cogidos (si es un personaje), o tal cual
	var base: AbilityData = load(RUTA_EN_GUARDIA) as AbilityData
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(p)
	return Mejoras.para_combate(pj, base) as AbilityData if pj != null else base

# (25/11) EL ARBOL DEL ESTOQUE, acabados los golpes: 'entraron' = a los que les entro algun golpe.
var _obj_principal_hab: Combatant = null

func _arbol_tras_golpes(ab: AbilityData, entraron: Array, criticos: int, ultimo: Combatant, log_estados: Array) -> void:
	var p: Combatant = _pantalla._player
	var en: float = 0.0
	if ab.energia_por_critico > 0.0:
		en += ab.energia_por_critico * float(criticos)
	if ab.energia_por_enemigo > 0.0:
		en += ab.energia_por_enemigo * float(entraron.size())
	if ab.energia_sin_golpe > 0.0 and entraron.is_empty():
		en += ab.energia_sin_golpe
	if en > 0.0:
		p.regen_energy(en * p.max_energy)
		log_estados.append("%s recupera %d de energía" % [p.nombre, roundi(en * p.max_energy)])
	# (25/11) PASO DE GUARDIA (Paso ligero): si no le ha entrado a nadie, a la guardia sin frenar la barra.
	if ab.guardia_si_no_golpea and entraron.is_empty() and not p.en_guardia:
		log_estados += poner_guardia(p, _tu_en_guardia(p), false)
		log_estados.append("%s queda en guardia" % p.nombre)
	# (26/11, espada corta) FURIA DE FILO: una carga por cada enemigo de mas al que le entro.
	if ab.furia_por_enemigo and entraron.size() > 1 and not p.es_inmune(StatusEffects.Id.FURIA_FILO):
		p.apply_status(StatusEffects.Id.FURIA_FILO, int(StatusEffects.def(StatusEffects.Id.FURIA_FILO).get("turns", 2)), 0.0,
			entraron.size() - 1)
		log_estados.append("%s gana %d de Furia de filo" % [p.nombre, entraron.size() - 1])
	# (26/11) RETO (Avance cubierto): los que se llevaron golpe van solo a por ti (si ya provocas a todos, se queda asi).
	if ab.reto_turnos > 0:
		var retados: Array = entraron.filter(func(o): return (o as Combatant).is_alive())
		if not retados.is_empty() and not (p.provocar_turnos > 0 and p.provocados.is_empty()):
			if p.provocar_turnos <= 0:
				p.provocados = []   # lo de una provocacion vieja ya acabada
			p.provocar_turnos = maxi(p.provocar_turnos, ab.reto_turnos)
			for o in retados:
				if not p.provocados.has(o):
					p.provocados.append(o)
			_pantalla.objetivos.provocar_amenaza(p, retados)
			log_estados.append("%s reta a %s" % [p.nombre, ", ".join(retados.map(func(o): return (o as Combatant).nombre))])
	# HERIDA EN CRUZ: al ultimo que se llevo un golpe.
	if ab.estado_al_ultimo >= 0 and ultimo != null and ultimo.is_alive() and not ultimo.es_inmune(ab.estado_al_ultimo):
		ultimo.apply_status(ab.estado_al_ultimo, ab.estado_al_ultimo_turnos)
		log_estados.append("·" + str(StatusEffects.def(ab.estado_al_ultimo).get("nombre", "?")))
	# SIN GUARDIA: fuera la guardia, el Defender y el Baluarte de los que se llevaron golpe.
	if ab.quita_guardia:
		for t in entraron:
			var c: Combatant = t
			if not c.is_alive():
				continue
			var tenia: bool = c.en_guardia or bool(_pantalla._defendiendo.get(c, false)) \
				or c.has_status(StatusEffects.Id.BALUARTE)
			c.salir_de_guardia()
			_pantalla._defendiendo.erase(c)
			c.quitar_estado(StatusEffects.Id.BALUARTE)
			if tenia:
				log_estados.append("%s pierde la guardia" % c.nombre)


func _arbol_tras_usar(ab: AbilityData, obj: Combatant, en_mapa: bool, reparto_mapa: Array) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	out.append_array(_espada_larga_tras_usar(ab, p))
	# (30/11) MAS ENTRADAS (Escolta)
	if ab.esc_usos > 0:
		var ge = p.get_status(StatusEffects.Id.ESCOLTA)
		if ge != null:
			ge.usos = ab.esc_usos
	# (30/11) LA COBERTURA (Al abrigo): lo que depende de esta lanzada (la capa de tu escudo, cuantos caben dentro, a ti).
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.AL_ABRIGO):
		var cubiertos: Array = _pantalla._aliados_vivos().filter(func(c): return (c as Combatant).has_status(StatusEffects.Id.AL_ABRIGO) \
			and (c as Combatant).get_status(StatusEffects.Id.AL_ABRIGO).autor == p)
		var n_j: int = mini(maxi(cubiertos.size() - 1, 0), AbilityData.ABRIGO_JUNTOS_TOPE)
		for c in cubiertos:
			var g = (c as Combatant).get_status(StatusEffects.Id.AL_ABRIGO)
			g.extras["abrigo_capa"] = p.capa_escudo_nodo()
			if ab.abrigo_juntos > 0.0 and n_j > 0:
				var base_d: float = ab.abrigo_def if ab.abrigo_def > 0.0 else float(g.d.get("def_mult", 1.25))
				g.extras["m_def_mult"] = base_d * (1.0 + ab.abrigo_juntos * float(n_j))
			if ab.abrigo_limpia > 0:
				var fuera: Array = (c as Combatant).limpiar_debuffs(ab.abrigo_limpia)
				if not fuera.is_empty():
					out.append("%s se sacude %s" % [(c as Combatant).nombre, ", ".join(fuera)])
			(c as Combatant)._invalidar_hab()
		if ab.abrigo_detras > 0.0:
			var gp = p.get_status(StatusEffects.Id.AL_ABRIGO)
			if gp != null:
				gp.extras["m_aggro_mult"] = ab.abrigo_detras
		if not cubiertos.is_empty():
			out.append("%d al abrigo de %s" % [cubiertos.size(), p.nombre])
	# (30/11, Golpe de escudo del pequeño) PASO ATRAS: acabado el golpe, te apartas de quien le has dado.
	if ab.se_aparta > 0.0 and en_mapa and not _pantalla._espejo and obj != null and obj.is_alive():
		_pantalla.turno_mapa.impactos.pedir_retirada(p, obj, ab.se_aparta)
	# (27/11, espada larga) INERCIA (Corte en cruz): por cada uno al que le entraron los dos tajos, tu siguiente ataque mas.
	if ab.inercia > 0.0:
		var dos: int = _tocados_hab.values().filter(func(v): return int(v) >= 2).size()
		if dos > 0:
			p.extra_siguiente = ab.inercia * float(mini(dos, 5))
			out.append("%s sigue con la inercia (+%d %% a su siguiente ataque)" % [p.nombre, roundi(p.extra_siguiente * 100.0)])
	# (27/11) LECCION MARCIAL (Estocada marcial): si dejo a alguno Vulnerable, su siguiente Tajo pesado pega mas.
	if ab.leccion_marcial > 0.0 and _tocados_hab.keys().any(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.VULNERABLE)):
		p.extra_proxima_hab["res://resources/abilities/tajo_pesado.tres"] = ab.leccion_marcial
		out.append("%s prepara el tajo (+%d %% a su siguiente Tajo pesado)" % [p.nombre, roundi(ab.leccion_marcial * 100.0)])
	# (25/11) ESQUIVA EN EL PASO / BAILAR ESQUIVANDO: una CAPA de esquiva unos turnos (StatusEffects.Id.ESQUIVO, su escala
	# es la capa: 0,2 = 20 %; ver Combatant.capas_esquiva).
	if ab.capa_esquiva > 0.0:
		p.apply_status(StatusEffects.Id.ESQUIVO, ab.capa_esquiva_turnos, -1.0, 1, false, -1, 0.0, ab.capa_esquiva)
		out.append("%s queda Esquivo" % p.nombre)
	# (25/11) ENCADENAR: tu siguiente habilidad, mas barata. PASO QUE DESPISTA: te pierden un poco de vista.
	if ab.descuento_siguiente > 0.0:
		p.descuento_hab = maxf(p.descuento_hab, ab.descuento_siguiente)
	if ab.amenaza_tras_usar < 1.0:
		for e in _pantalla._vivos():
			var am: Dictionary = (e as Combatant).amenaza
			if am.has(p):
				am[p] = float(am[p]) * ab.amenaza_tras_usar
	# DESVIO: te olvidan.
	if ab.desvia_amenaza:
		for e in _pantalla._vivos():
			(e as Combatant).amenaza[p] = 0.0
		out.append("los enemigos le pierden la pista a %s" % p.nombre)
	# HUMO PARA TODOS: los tuyos que pilla la nube (en el mapa, los que estan dentro de su radio; fuera, todos).
	if ab.oculta_aliados_turnos > 0:
		for al in _pantalla._aliados_vivos():
			if al == p:
				continue
			if en_mapa and _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p)) > ab.forma_radio:
				continue
			al.apply_status(StatusEffects.Id.SIGILO, ab.oculta_aliados_turnos)
			out.append("%s recibe Sigilo" % al.nombre)
	# HUMO ESPESO: la nube se queda en el suelo y ciega al que empiece su turno dentro.
	if ab.nube_turnos > 0 and en_mapa:
		_pantalla.turno_mapa.charcos.poner_nube_jugador(p, ab)
	# OPORTUNISTA: su arbol cambia el estado que se acaba de poner (una copia de su ficha del catalogo, solo para este).
	if ab.oport_usos > 0 or ab.oport_seguimiento > 0.0 or ab.oport_alcance > 0.0 or ab.oport_cadena > 0 \
			or ab.oport_oculto > 0 or ab.oport_energia > 0.0 or ab.oport_dual_entero:
		for e in p.statuses:
			if e.id() != StatusEffects.Id.OPORTUNISTA:
				continue
			var d: Dictionary = (e.d as Dictionary).duplicate()
			if ab.oport_seguimiento > 0.0:
				d["seguimiento_pct"] = ab.oport_seguimiento
			if ab.oport_alcance > 0.0:
				d["alcance_mapa"] = ab.oport_alcance
			d["cadena"] = ab.oport_cadena
			d["cadena_hecha"] = 0
			d["oculto"] = ab.oport_oculto
			d["energia"] = ab.oport_energia
			d["dual_entero"] = ab.oport_dual_entero
			e.d = d
			if ab.oport_usos > 0:
				e.usos = ab.oport_usos
	return out


# DESANGRAR: todo lo que le quedaba por hacer a ese estado, de golpe, y se le quita. Devuelve el daño hecho.
static func detonar(objetivo: Combatant, estado: int) -> float:
	return objetivo.detonar_estado(estado) if objetivo != null else 0.0


# Las bajas y el ultimo golpe de la habilidad EN CURSO (los pone _usar_habilidad antes de los golpes).
var _bajas_hab: int = 0
var _ultimo_golpe_hab: int = -1
# (26/11, Avance cubierto) a quien le entro ya el golpe de escudo (Abrirle la guardia) y lo que corriste de la carga, de 0 a 1
# (Peso de la carrera). Los pone a cero _usar_habilidad antes de los golpes.
var _abiertos_escudo: Dictionary = {}
var _tocados_hab: Dictionary = {}   # (27/11) CORTE EN CRUZ: cuantos golpes de esta habilidad le entraron a cada uno
var _aturdio_hab: bool = false      # (01/12, la maza) esta habilidad ha dejado Aturdido a alguien (¡Ahora!, Mango y a otro)
var _sin_aturdir_ahora: bool = false   # (01/12) Golpe demoledor: este golpe es a uno de alrededor, no aturde
var _mango_usado: Dictionary = {}   # (01/12) Mango y a otro: quien ya lo ha gastado en esta pelea
var _extra_uso: float = 0.0   # (27/11) INERCIA / LECCION MARCIAL: lo que trae ESTE uso de lo que se guardo
var _anima_cobrado: bool = false   # (27/11) GOLPE QUE ANIMA: una vez por uso
var _atraveso: bool = false   # (27/11) ATRAVESAR (Media espada): uno mas, una vez por uso
var _grito_hecho: bool = false   # (27/11) GRITO DE VICTORIA: una vez por uso
var _carrera_hab: float = 0.0
# Los criticos de la ultima habilidad (lo miran las pruebas: tools/prueba_avance_cubierto).
var criticos_ultima: int = 0
# (26/11, espada corta) PRESA FACIL: los enemigos Lentos de un Corte de tendones con el nodo (la lista es la MISMA en todos: la
# mira StatsMath.critico_espada para contar cuantos siguen Lentos).
var _presas: Array = []


func _resolver_golpe_hab(ab: AbilityData, objetivo: Combatant, i: int, manos: int,
		escala: float, etq: String, m_golpe: float) -> Dictionary:
	# (07/10) EL ESCUDO DE SUBDITOS del Rey tirano: un golpe a EL SOLO (sin area) puede comerselo un subdito suyo.
	if not ab.es_area() and (ab.forma < 0 or ab.forma == CombatFormas.Tipo.PUNTO):
		objetivo = _pantalla.pasivas_mult.escudo_subdito(objetivo, _pantalla._player)
		# (09/11) el Muro del florecido: a un enemigo cubierto le llega al que le cubre (solo a uno, como contra ti)
		objetivo = _pantalla.pasivas_mult.cobertura_enemiga(objetivo)
	# (09/11) Y si el enemigo defiende o esta en guardia (tu personaje florecido), lo para.
	var def_e: bool = _pantalla.pasivas_mult.enemigo_defiende(objetivo, _pantalla._player)
	# 'c' = a QUIEN fue este golpe. Lo necesita el log para decir el reparto por enemigo (mismo
	# campo que usan los resultados de hechizo, ver _log_hechizo). 'm_golpe' = el multiplicador que
	# le toca a ESTE golpe segun el plan (mano principal/segunda del dual, o arma/escudo).
	var r := {"c": objetivo, "i": i, "dmg": 0.0, "imbue": 0.0, "mult_imbue": 1.0, "crit": false,
		"evaded": false, "mana": 0.0, "conecto": false, "estados": [], "linea": "",
		"robado": 0.0}
	# Los golpes DE ESCUDO pegan con tu DEFENSA, no con tu arma (ver AbilityData.escudo_desde_golpe).
	# En Guardia rota / Aplastamiento eso significa que el golpe 0 va con Ataque y el 1 con Defensa:
	# cada uno con su atributo.
	var atk_ov: float = _pantalla._player.atk_escudo() if ab.golpe_es_de_escudo(i) else -1.0
	# TODO lo de este golpe cae a la vez, alcance a uno o a cuatro: un molinete es UN barrido por
	# golpe, no un golpecito por bicho. La resolucion sigue yendo objetivo a objetivo; lo unico que
	# se agrupa es como se ve (ver _fx_tanda).
	# CON DOS ARMAS A LA VEZ (el Golpe demoledor a dos mazas, 25/09): todos sus golpes en la misma tanda, caen juntos.
	_pantalla.efectos._fx_tanda(0 if ab.dual_a_la_vez and manos >= 2 else i)
	# Manda lo que pida la habilidad (fx_estilo) y, si no pide nada, el gesto del arma con la que
	# esta pegando. Igual que la rata, que muerde le salga la tecnica o no.
	#
	# CON UNA EXCEPCION: un golpe DE ESCUDO se ve como un escudazo, pegue lo que pegue la habilidad.
	# Guardia rota es un tajo Y un golpe de escudo, y con el estilo de la habilidad para los dos se
	# veian dos tajos iguales -- justo lo contrario de lo que dice su ficha. Es la misma regla que ya
	# sigue el DAÑO: el golpe de escudo pega con tu Defensa y no con el arma (ver atk_escudo), asi
	# que tambien tiene que verse como lo que es.
	#
	# Y CON UNA EXCEPCION A LA EXCEPCION: si la tecnica es ENTERA de escudo y pide dibujo propio, manda
	# el suyo (ver AbilityData.es_toda_de_escudo). La Embestida se da toda con el escudo pero no es un
	# escudazo -- es una carga con el hombro detras --, y sin esto no habia forma de que lo enseñara.
	# El Golpe de escudo, que si es un escudazo y punto, no pide nada y se queda con el respaldo.
	var estilo_ab: int = _pantalla.efectos._estilo_de_habilidad(ab, _pantalla._player)
	if ab.golpe_es_de_escudo(i) and not (ab.es_toda_de_escudo() and ab.fx_estilo >= 0):
		estilo_ab = CombatFX.Estilo.ESCUDAZO
	# (24/11) MANO SEGURA: la que no falla (AbilityData.infalible, como la Mirada estelar de los enemigos).
	# (26/11) AVANCE CUBIERTO: la defensa que ignora es de la ESTOCADA (el rodelazo no la lleva), y ABRIRLE LA GUARDIA:
	# al que ya le entro el rodelazo, los golpes de arma son criticos seguro (5 = como el Riposte perfecto).
	var de_escudo: bool = ab.golpe_es_de_escudo(i)
	var pen_g: float = 0.0 if de_escudo and ab.escudo_hasta_golpe >= 0 else ab.penetracion_extra
	pen_g += tiro.pen_extra(ab, objetivo)   # (03/12) Hueco en la coraza
	var crit_g: float = ab.crit_extra
	# (26/11, espada corta) HUECO ABIERTO: mas critico contra el que lleva el estado.
	if ab.crit_si_estado >= 0 and objetivo.has_status(ab.crit_si_estado):
		crit_g += ab.crit_si_estado_extra
	var tenia_retrasa: bool = ab.retrasa_si_estado >= 0 and objetivo.has_status(ab.retrasa_si_estado)
	if ab.escudo_abre_critico and not de_escudo and _abiertos_escudo.has(objetivo):
		crit_g = 5.0   # seguro, lleve el critico que lleve
	var result := StatsMath.resolve_attack(_pantalla._player, objetivo, def_e, atk_ov, crit_g,
		pen_g, not ab.infalible)
	_pantalla.pasivas_mult._aplicar_pasivas(result, _pantalla._player, objetivo)
	if not result.evaded and de_escudo:
		_abiertos_escudo[objetivo] = true
	if result.evaded:
		r.evaded = true
		r.linea = "golpe %d%s: esquivado 💨" % [i + 1, etq]
		_pantalla.efectos._fx_golpe(_pantalla._player, objetivo, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo_ab,
			1.0, false, "", AbilityData.Gesto.AUTO, null, _semilla_mun)
		_golpes_mun.append({"c": objetivo, "evadido": true})
		_respuesta_enemiga(objetivo, true, def_e)
		return r
	_respuesta_enemiga(objetivo, false, def_e)
	_golpes_mun.append({"c": objetivo, "evadido": false})
	# Con flecha o virote de material cargado, pega con su bonus (_mult_mun = 1 sin municion o sin arco).
	var dmg: float = result.damage * ab.dano_mult * m_golpe * escala * _mult_mun \
		* (1.0 + _pantalla._player.runa_dano_hab) \
		* mult_arbol_golpe(ab, objetivo, i, _bajas_hab, _ultimo_golpe_hab)   # runas: Daño de habilidades; el arbol
	# (27/11) CORTE EN CRUZ: al que ya le entro un golpe de esta, los siguientes pegan mas.
	var ya_tocado: bool = int(_tocados_hab.get(objetivo, 0)) > 0
	# (27/11) DESARMADO (Tajo desarmante): al que YA llevaba el Guardia vencida antes de este golpe.
	var tenia_brazo: bool = ab.desarma and objetivo.has_status(StatusEffects.Id.GUARDIA_VENCIDA)
	if not is_equal_approx(ab.tras_acierto_mult, 1.0) and ya_tocado:
		dmg *= ab.tras_acierto_mult
	_tocados_hab[objetivo] = int(_tocados_hab.get(objetivo, 0)) + 1
	# (27/11, espada larga) CONTRA EL QUE SE CUBRE: al que defiende o esta en guardia. CONTRA EL GRANDE: jefes, mutantes, grandes.
	if ab.extra_si_defiende > 0.0 and (def_e or objetivo.en_guardia):
		dmg *= 1.0 + ab.extra_si_defiende
	if ab.extra_contra_grandes > 0.0 and (objetivo.es_jefe or objetivo.mutante
			or _pantalla.muertes.arbol_basico._es_grande(_pantalla._player, objetivo)):
		dmg *= 1.0 + ab.extra_contra_grandes
	dmg *= 1.0 + _extra_uso   # (27/11) INERCIA / LECCION MARCIAL
	dmg *= grandes.mult_golpe(ab, _pantalla._player, objetivo)   # (02/12) las armas grandes: Rabia, Sentencia, Acorazado...
	dmg *= tiro.mult_golpe(ab, _pantalla._player, objetivo)   # (03/12) el arco y la ballesta: lejos, cerca, plantado, flechas...
	# (24/11) SALIR DE LAS SOMBRAS: pegando oculto (con ese bonus de su Desaparecer).
	dmg *= 1.0 + _pantalla._player.sigilo("golpe")
	# (24/11) HASTA EL MANGO: el critico de esta habilidad pega mas. POR LA ESPALDA: como el Mordisco a traicion enemigo.
	if result.crit and not is_equal_approx(ab.crit_dano_mult, 1.0):
		dmg *= ab.crit_dano_mult
	if ab.extra_espalda > 0.0 and _pantalla.turno_mapa.ataque_enemigo.por_la_espalda(_pantalla._player, objetivo):
		dmg *= 1.0 + ab.extra_espalda
		print("        [%s] por la espalda: +%d %%" % [objetivo.nombre, roundi(ab.extra_espalda * 100.0)])
	# (26/11) PESO DE LA CARRERA (Avance cubierto): los golpes de arma, segun lo que corriste (_carrera_hab, de 0 a 1).
	if ab.carga_peso_max > 0.0 and not de_escudo and _carrera_hab > 0.0:
		dmg *= 1.0 + ab.carga_peso_max * _carrera_hab
		print("        [%s] peso de la carrera (%d %%): +%d %%" % [objetivo.nombre, roundi(_carrera_hab * 100.0),
			roundi(ab.carga_peso_max * _carrera_hab * 100.0)])
	# (25/11) AL COSTADO (Paso ligero): de lado o por la espalda, desde donde pega.
	if ab.extra_costado > 0.0 and _pantalla.turno_mapa.deslices.golpe_de_costado(_pantalla._player, objetivo):
		dmg *= 1.0 + ab.extra_costado
		print("        [%s] de costado: +%d %%" % [objetivo.nombre, roundi(ab.extra_costado * 100.0)])
	r.dmg = dmg
	r.imbue = float(result.get("dmg_imbue", 0.0)) * ab.dano_mult * m_golpe * escala
	r.mult_imbue = float(result.get("mult_imbue", 1.0))
	# (31/10) EL ESCUDO DE CARNE del rey rata: una rata pegada puede llevarse parte del golpe.
	dmg = _pantalla.pasivas_mult.escudo_carne(objetivo, dmg, _pantalla._player, estilo_ab)
	# (31/10) LA CHEPA del Jabali ancestral aguanta los golpes de AREA (circulos, conos y areas de la fila).
	dmg *= _pantalla.pasivas_golpe.mult_chepa(objetivo, ab.es_area() or int(ab.forma) == CombatFormas.Tipo.CIRCULO \
		or int(ab.forma) == CombatFormas.Tipo.CONO)
	r.dmg = dmg
	var vivo_antes: bool = objetivo.is_alive()
	objetivo.take_damage(dmg)
	# (24/11) DESANGRAR: lo que le quedaba de sangrado, de golpe (antes de que esta misma habilidad le abra heridas nuevas).
	if ab.detona_estado >= 0 and objetivo.is_alive():
		var det: float = detonar(objetivo, ab.detona_estado)
		if det > 0.0:
			r.dmg += det
			dmg += det   # va en el mismo total (fx, amenaza y registro) que el golpe
			r["desangra"] = det
	# (30/11) CORAZA ROTA (Guardia rota; la War Armor de HSR al reves): cada golpe que entra le quita una carga de coraza (las
	# mismas del Acido y del Rompearmadura del hacha: hasta 3, vale la mas alta, 3 turnos suyos). La aprovechan todos.
	if ab.rompe_coraza > 0.0 and objetivo.is_alive():
		objetivo.rompe_armadura_n = mini(objetivo.rompe_armadura_n + 1, 3)
		objetivo.rompe_armadura_valor = maxf(objetivo.rompe_armadura_valor, ab.rompe_coraza)
		objetivo.rompe_armadura_turnos = 3
		r["coraza"] = objetivo.rompe_armadura_n
	# (30/11) DESANGRAR (ahora aviva, no gasta) y REABRIR (Rafaga, el ultimo golpe): el daño de un turno de sus DoT, ya.
	var aviva_ahora: Array = []
	if ab.aviva_dots:
		aviva_ahora = [-1]
	elif ab.remate_aviva and i == _ultimo_golpe_hab:
		aviva_ahora = [StatusEffects.Id.VENENO, StatusEffects.Id.SANGRADO]
	if not aviva_ahora.is_empty() and objetivo.is_alive():
		var viv: float = objetivo.avivar_dots(_pantalla._player, [] if aviva_ahora[0] == -1 else aviva_ahora, ab.aviva_mult)
		if viv > 0.0:
			r.dmg += viv
			dmg += viv
			r["aviva"] = viv
	if vivo_antes and not objetivo.is_alive():
		_bajas_hab += 1   # Tajos que persiguen: los golpes que quedan pegan mas
		# (27/11) GOLPE QUE ANIMA (Tajo pesado, escudo): derriba y los tuyos cogen aire (una vez por uso).
		if ab.energia_aliados_al_matar > 0.0 and not _anima_cobrado:
			_anima_cobrado = true
			for al in _pantalla._aliados_vivos():
				if al != _pantalla._player:
					(al as Combatant).regen_energy(ab.energia_aliados_al_matar * (al as Combatant).max_energy)
			r.estados.append("·los suyos cogen aire")
	if tenia_brazo and objetivo.is_alive() and not objetivo.es_inmune(StatusEffects.Id.DESARMADO):
		objetivo.apply_status(StatusEffects.Id.DESARMADO, int(StatusEffects.def(StatusEffects.Id.DESARMADO).get("turns", 2)))
		r.estados.append("·Desarmado")
	# (27/11) GRITO DE VICTORIA (Tajo pesado, escudo): derriba y todo el grupo lo celebra (una vez por uso).
	if ab.grito_victoria and not objetivo.is_alive() and not _grito_hecho:
		_grito_hecho = true
		for al in _pantalla._aliados_vivos():
			(al as Combatant).apply_status(StatusEffects.Id.GRITO_VICTORIA, int(StatusEffects.def(StatusEffects.Id.GRITO_VICTORIA).get("turns", 2)))
		r.estados.append("·Grito de victoria")
	# (27/11) ONDA DEL GOLPE / HOJA QUE CAE: a los pegados al golpeado (que no se llevaron golpe de esta), una parte.
	if ab.salpica_frac > 0.0:
		for e in _pantalla.muertes.arbol_basico._enemigos_cerca(objetivo, ab.salpica_radio):
			if e == objetivo or _tocados_hab.has(e) or not (e as Combatant).is_alive():
				continue
			var ds: float = dmg * ab.salpica_frac
			(e as Combatant).take_damage(ds)
			_pantalla.pasivas_mult._apuntar_dano(e, ds, _pantalla._player)
			if not (e as Combatant).is_alive():
				_pantalla.final_pelea._caidos_de_rebote.append(e)   # (02/12) no es de los tocados: sin esto se quedaba a 0 sin darse por caido
			r.estados.append("·salpica a %s (%d)" % [(e as Combatant).nombre, roundi(ds)])
	# (27/11) ATRAVESAR (Media espada): sale por la espalda del primero y llega al SIGUIENTE de la linea (uno, una vez).
	if ab.atraviesa_uno > 0.0 and not _atraveso:
		_atraveso = true
		var detras: Combatant = _siguiente_en_linea(ab, objetivo)
		if detras != null:
			var da: float = dmg * ab.atraviesa_uno
			detras.take_damage(da)
			_pantalla.pasivas_mult._apuntar_dano(detras, da, _pantalla._player)
			if not detras.is_alive():
				_pantalla.final_pelea._caidos_de_rebote.append(detras)
			_tocados_hab[detras] = 1
			r.estados.append("·atraviesa hasta %s (%d)" % [detras.nombre, roundi(da)])
	# (24/11) DESEQUILIBRAR: el golpe que entra deja su estado (con la resistencia del enemigo).
	if ab.estado_golpe >= 0 and objetivo.is_alive() and not objetivo.es_inmune(ab.estado_golpe) \
			and (not ab.estado_golpe_solo_principal or objetivo == _obj_principal_hab) \
			and (not ab.estado_golpe_tras_acierto or ya_tocado) \
			and randf() < StatusEffects.prob_final(ab.estado_golpe_prob, _pantalla._player, objetivo, ab.estado_golpe):
		objetivo.apply_status(ab.estado_golpe, ab.estado_golpe_turnos, -1.0, 1, false, -1, ab.estado_golpe_mult)
		# (01/12) con su nombre propio y lo de sus nodos dentro (la Marca del Culatazo: Todos a una), como los efectos
		if bool(StatusEffects.def(ab.estado_golpe).get("con_extras", false)):
			var inst_g = objetivo.get_status(ab.estado_golpe)
			if inst_g != null:
				inst_g.sumar_autor(_pantalla._player, ab, ab.extras_de_estado(ab.estado_golpe))
		r.estados.append("·" + str(StatusEffects.def(ab.estado_golpe).get("nombre", "?")))
	if r.imbue > 0.0:
		_pantalla.pasivas_golpe.fuego_al_musgo(objetivo, _pantalla._player.imbue_elemento)
	# ROBO DE VIDA (AbilityData.robo_vida): sobre el daño que de verdad ha entrado. Hoy no lo usa
	# ninguna tecnica del jugador -- lo estrena el Drenaje del chupasimas, en la rama de enfrente --
	# pero va tambien aqui porque el campo es de AbilityData: si solo se enchufara en la rama del
	# enemigo, una habilidad del jugador con robo_vida no curaria nada y no daria ningun error.
	if ab.robo_vida > 0.0:
		r.robado = dmg * ab.robo_vida
		_pantalla._player.heal(r.robado)
	_pantalla.efectos._fx_golpe(_pantalla._player, objetivo, dmg, result.crit, false,
		_pantalla._player.imbue_elemento if r.imbue > 0.0 else Elementos.Elemento.NINGUNO, estilo_ab,
		1.0, false, "", AbilityData.Gesto.AUTO, null, _semilla_mun)
	# Los golpes dados CON EL ESCUDO generan mas amenaza (CombatObjetivos.AMENAZA_ESCUDO).
	_pantalla.pasivas_mult._apuntar_dano(objetivo, dmg, _pantalla._player,
		_pantalla.CombatObjetivos.AMENAZA_ESCUDO if ab.golpe_es_de_escudo(i) else 1.0)   # contador oculto de Cazador
	_pantalla.pasivas_golpe._pasiva_al_golpearle(objetivo, _pantalla._player, dmg)
	if not ab.es_magico:
		_pantalla.boca_simas_golpe(_pantalla._player, dmg)
	r.mana = _pantalla.acciones._ganar_mana_golpe()       # cada golpe que conecta repone maná
	# Y el % del maximo de la habilidad (el Bastonazo), UNA vez por uso: con el primer golpe que conecta.
	if ab.mana_gain_pct > 0.0 and not _mana_pct_cobrado:
		_mana_pct_cobrado = true
		var p_m: Combatant = _pantalla._player
		var antes_m: float = p_m.current_mp
		p_m.regen_mana(ab.mana_gain_pct * p_m.max_mp)
		r.mana += p_m.current_mp - antes_m
	if float(result.get("dmg_imbue", 0.0)) > 0.0:
		_pantalla.magia._gastar_amplificadores(objetivo, _pantalla._player.imbue_elemento)
	r.conecto = true
	r.crit = result.crit
	# (25/11) DESEQUILIBRIO (Estocada penetrante): el critico le echa atras en la barra de turno.
	# (26/11, espada corta) ARRODILLAR: al que ya llevaba el estado, atras en la barra.
	if tenia_retrasa and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
	if ab.retrasa_si_critico and result.crit and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
	# (27/11) TAJO ASCENDENTE / CRUZ DEL BUEY: lo levanta, atras en la barra (sin critico que valga).
	if ab.retrasa_golpe and not (ab.retrasa_si_critico and result.crit) and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
		# (30/11, Embestida) GANAR LA INICIATIVA: tu avanzas en la tuya.
		if ab.avanza_si_retrasa > 0.0 and _pantalla._gauge.has(_pantalla._player):
			_pantalla._gauge[_pantalla._player] = float(_pantalla._gauge[_pantalla._player]) + _pantalla.UMBRAL * ab.avanza_si_retrasa
			r.estados.append("·ganas la iniciativa")
	var esc_txt: String = "" if is_equal_approx(escala, 1.0) else " [%d%%]" % roundi(escala * 100.0)
	# Etiqueta de "con qué se pega": arma+escudo distingue arma/escudo; el dual, la 2ª mano.
	var mano_txt: String = ""
	if ab.tiene_golpe_de_escudo():
		# Se dice con QUE se pega y, en el escudazo, que va con la DEFENSA: es la unica pista de
		# que subir armadura le sube el daño a ese golpe.
		mano_txt = " [escudo · DEF]" if ab.golpe_es_de_escudo(i) else " [arma]"
		if ab.golpe_es_de_escudo(i) and m_golpe < 1.0:
			mano_txt = " [escudo · DEF %d%%]" % roundi(m_golpe * 100.0)
	elif m_golpe < 1.0:
		mano_txt = " [2ª mano %d%%]" % roundi(m_golpe * 100.0)
	r.linea = "golpe %d%s%s%s: %s %.2f%s" % [i + 1, etq, mano_txt, esc_txt,
		("CRITICO 💥" if result.crit else "acierta"), dmg,
		_pantalla.magia._imbue_dmg_txt(result, ab.dano_mult * m_golpe * escala)]
	# (01/12, la maza) COMO ESTABA ANTES de los estados de este golpe, y si es el del centro (el principal) o uno de alrededor.
	var m_principal: bool = escala >= 0.999
	var m_ya_lento: bool = objetivo.has_status(StatusEffects.Id.LENTO)
	var m_ya_control: bool = objetivo.aturdido() or m_ya_lento
	var m_ya_aturdido: bool = objetivo.has_status(StatusEffects.Id.ATURDIDO)
	_sin_aturdir_ahora = ab.aturde_solo_principal and not m_principal
	# IMBUICION: cada golpe que acierta tira su estado (multi-golpe = más tiradas).
	if ab.efectos_por_golpe and objetivo.is_alive():
		# "objetivo": los buffs propios NO se tiran aqui (un multi-golpe los aplicaria una vez por
		# tajo). Se hacen una sola vez al final de la habilidad, en _usar_habilidad.
		# 'escala' es la fraccion de daño que encaja ESTE objetivo, y con ella va la probabilidad:
		# al de al lado que se come el 40% del golpe le prende el estado un 40% de las veces.
		# (25/11) por encima de 1 (ENSARTAR: los de detras pegan mas) sube el daño, no la probabilidad ni la fuerza
		var ap: Array = _tirar_efectos_habilidad(ab, objetivo, result.crit, "objetivo", minf(escala, 1.0), minf(escala, 1.0))
		r.estados += ap
		if not ap.is_empty():
			r.linea += "  -> " + ", ".join(ap)
	_sin_aturdir_ahora = false
	if objetivo.is_alive():
		var mz: Array = _maza_al_golpe(ab, objetivo, i, m_principal, m_ya_lento, m_ya_control, m_ya_aturdido, dmg)
		r.estados += mz
		if not mz.is_empty():
			r.linea += "  -> " + ", ".join(mz)
	# (02/12) las armas grandes (tambien si acaba de caer: Corte que sigue, Frenesi)
	var gr: Array = grandes.al_golpe(ab, _pantalla._player, objetivo, m_principal, m_ya_lento, vivo_antes, i)
	gr += tiro.al_golpe(ab, _pantalla._player, objetivo)   # (03/12) flechas clavadas, coraza abierta...
	r.estados += gr
	if not gr.is_empty():
		r.linea += "  -> " + ", ".join(gr)
	if objetivo.is_alive():
		var imb_h: String = _pantalla._player.roll_imbue(objetivo)
		if imb_h != "":
			r.estados.append(imb_h)
			r.linea += "  ⚡ " + imb_h
	if r.has("desangra"):
		r.linea += "  🩸 desangra %.2f" % float(r["desangra"])
	return r


# LOS TUYOS QUE PILLO LA HUELLA de la habilidad en curso (AbilityData.forma_a_aliados), o null fuera del
# mapa / en las que no van a los tuyos. Lo leen los buffs de grupo: en el mapa, solo a los de dentro.
var _aliados_mapa = null


# ============================================================
#  LA MAZA (01/12): lo que hacen sus arboles en cada golpe que entra
# ============================================================
# 'principal' = el del centro (no uno de alrededor); 'ya_*' = como estaba ANTES de los estados de este golpe.
func _maza_al_golpe(ab: AbilityData, o: Combatant, i: int, principal: bool, ya_lento: bool, ya_control: bool,
		ya_aturdido: bool, dmg: float) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	var AT: int = StatusEffects.Id.ATURDIDO
	var es_escudazo: bool = ab.golpe_es_de_escudo(i)
	# EL MAREO suelto: Mareo por cargas / Mango que marea (al del centro que no ha caido), Eco del mareo (a los de alrededor),
	# Escudazo que marea (el golpe de escudo).
	var mareo: int = 0
	if principal and not o.has_status(AT):
		mareo += ab.mareo_por_golpe
	if not principal:
		mareo += ab.mareo_secundarios
	if es_escudazo:
		mareo += ab.mareo_escudazo
	if mareo > 0:
		out.append(_marear(o, mareo))
	# EL LENTO QUE ACABA DE PONER (Rompepiernas): Paso torpe y Pierna floja.
	if o.has_status(StatusEffects.Id.LENTO) and not ya_lento:
		if ab.retrasa_si_lento > 0.0 and _pantalla._gauge.has(o) and not o.plantado_por_muro() and not o.carne_plantado():
			_pantalla._gauge[o] = float(_pantalla._gauge[o]) - _pantalla.UMBRAL * ab.retrasa_si_lento
			out.append("%s tropieza" % _pantalla._etq(o))
		if ab.mareo_si_lento > 0:
			out.append(_marear(o, ab.mareo_si_lento))
	# AL QUE YA IBA LENTO: Rodilla rota (Enraizado 1) y Derribado.
	if ya_lento:
		if ab.enraiza_si_ya_lento > 0.0 and not o.es_inmune(StatusEffects.Id.ENRAIZADO) and randf() < StatusEffects.prob_final(
				ab.enraiza_si_ya_lento, p, o, StatusEffects.Id.ENRAIZADO):
			o.apply_status(StatusEffects.Id.ENRAIZADO, 1)
			out.append("%s no puede apoyar la rodilla (Enraizado)" % _pantalla._etq(o))
		if ab.derriba_si_ya_lento:
			out.append(_derribar(o))
	# AL SUELO CON EL (Aplastamiento): el escudazo al que ya estaba Aturdido o Lento.
	if ab.derriba_escudazo and es_escudazo and ya_control:
		out.append(_derribar(o))
	# PIERNA ROTA: una carga de Cojera por golpe que entra (toda la pelea).
	if ab.cojera and not o.es_inmune(StatusEffects.Id.COJERA):
		o.apply_status(StatusEffects.Id.COJERA)
		out.append("%s cojea (%d)" % [_pantalla._etq(o), o.stacks_de(StatusEffects.Id.COJERA)])
	# TEMBLOR (Golpe demoledor): a los de alrededor, Lento.
	if not principal and ab.lento_secundarios > 0.0 and not o.es_inmune(StatusEffects.Id.LENTO) and randf() < \
			StatusEffects.prob_final(ab.lento_secundarios, p, o, StatusEffects.Id.LENTO):
		o.apply_status(StatusEffects.Id.LENTO)
		out.append("%s tiembla (Lento)" % _pantalla._etq(o))
	# ROMPER LA CORAZA: el del centro, menos defensa (un Vulnerable de esta fuerza).
	if principal and ab.rompe_def > 0.0 and not o.es_inmune(StatusEffects.Id.VULNERABLE):
		o.apply_status(StatusEffects.Id.VULNERABLE, AbilityData.ROMPE_DEF_TURNOS, -1.0, 1, false, -1, 1.0 - ab.rompe_def)
		out.append("%s: coraza rota (-%d %% de defensa)" % [_pantalla._etq(o), roundi(ab.rompe_def * 100.0)])
	# SI ESTE GOLPE LO HA DEJADO ATURDIDO: Conmocion, Mazazo de gracia, Retumbar.
	if o.has_status(AT) and not ya_aturdido:
		_aturdio_hab = true
		out.append_array(animo_por_aturdir(p))
		if ab.conmocion > 0:
			var inst = o.get_status(AT)
			if inst != null:
				inst.extras["conmocion"] = ab.conmocion
		if ab.gracia > 0.0 and dmg > 0.0 and o.is_alive():
			var extra: float = dmg * ab.gracia
			o.take_damage(extra)
			_pantalla.pasivas_mult._apuntar_dano(o, extra, p)
			out.append("mazazo de gracia (+%s)" % _pantalla._n(extra))
			if not o.is_alive():
				_pantalla.muertes._morir_enemigo(o)
		if ab.retumbar > 0.0 and principal:
			var n_r: int = 0
			for e in _pantalla._vivos():
				if e == o or not _pantalla._gauge.has(e) or e.plantado_por_muro() or e.carne_plantado():
					continue
				if _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(o)) \
						> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(e):
					continue
				_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * ab.retumbar
				n_r += 1
			if n_r > 0:
				out.append("el golpe retumba (%d retrasado%s)" % [n_r, "" if n_r == 1 else "s"])
	return out.filter(func(x): return String(x) != "")


# LO QUE HACEN LOS ARBOLES DE LA MAZA AL ACABAR LA HABILIDAD (01/12). Devuelve lineas del log.
func _maza_tras_usar(ab: AbilityData, obj: Combatant) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	var g: Dictionary = _pantalla._gauge
	var U: float = _pantalla.UMBRAL
	# GOLPE RAPIDO (Culatazo): vuelves a actuar antes.
	if ab.avanza_tras_usar > 0.0 and g.has(p):
		g[p] = float(g[p]) + U * ab.avanza_tras_usar
		out.append("%s recupera el paso (+%d %% de barra)" % [p.nombre, roundi(ab.avanza_tras_usar * 100.0)])
	# ABRIRLE LA GUARDIA (Culatazo): el siguiente golpe de un compañero contra el no se esquiva (StatsMath.resolve_attack).
	if ab.abre_guardia and obj != null and obj.is_alive() and _pantalla._enemies.has(obj):
		obj.set_meta(&"guardia_abierta", p)
		out.append("%s queda con la guardia abierta" % _pantalla._etq(obj))
	if _aturdio_hab:
		# ¡AHORA! (Culatazo): el compañero mas lejos de su turno avanza.
		if ab.barra_al_rezagado > 0.0:
			var rez: Combatant = null
			for al in _pantalla._aliados_vivos():
				if al != p and g.has(al) and (rez == null or float(g[al]) < float(g[rez])):
					rez = al
			if rez != null:
				g[rez] = float(g[rez]) + U * ab.barra_al_rezagado
				out.append("¡Ahora, %s! (+%d %% de barra)" % [rez.nombre, roundi(ab.barra_al_rezagado * 100.0)])
		# MANGO Y A OTRO (Culatazo): su espera vuelve a 0, una vez por pelea.
		if ab.recarga_si_aturde and not _mango_usado.has(p):
			_mango_usado[p] = true
			p.ability_cooldowns[ab] = 0
			out.append("%s tiene el mango listo otra vez" % p.nombre)
	# CUBIERTO TRAS EL APLASTAMIENTO: Detras de la maza / Muro tras la maza (capa a los pegados) y Rebotar el golpe.
	if ab.bloqueo_turnos > 0:
		if ab.rebota_cubierto > 0.0:
			p.rebota_cubierto = ab.rebota_cubierto
		if ab.capa_pegados > 0.0:
			var cub: Array = []
			for al in _pantalla._aliados_vivos():
				if al == p:
					continue
				var pegado: bool = _pantalla.turno_mapa.llega(p, al)
				if pegado:
					al.fac_capa_lado = maxf(al.fac_capa_lado, ab.capa_pegados)
					if not p.fac_cubiertos.has(al):
						p.fac_cubiertos.append(al)
					cub.append(al.nombre)
			if not cub.is_empty():
				out.append("%s cubre con la maza a %s" % [p.nombre, ", ".join(cub)])
	# EL GRITO DE ALIENTO al gritar: a los tuyos del circulo (los de su Fortaleza) y a los enemigos del circulo.
	if ab.grito_cura > 0.0 or ab.grito_barra > 0.0 or ab.grito_energia > 0.0 or ab.grito_sin_miedo:
		var suyos: Array = _aliados_mapa if _aliados_mapa != null else _pantalla._aliados_vivos()
		for al in suyos:
			if al == null or not al.is_alive():
				continue
			if ab.grito_cura > 0.0:
				var cura: float = ab.grito_cura * al.max_hp
				if ab.grito_no_solos and al.current_hp < al.max_hp * 0.5:
					cura *= 2.0   # NO ESTAIS SOLOS
				al.heal(cura)
			if ab.grito_barra > 0.0 and g.has(al):
				g[al] = float(g[al]) + U * ab.grito_barra
			if ab.grito_energia > 0.0:
				al.regen_energy(ab.grito_energia * al.max_energy)
			if ab.grito_sin_miedo and al.has_status(StatusEffects.Id.MIEDO):
				al.quitar_estado(StatusEffects.Id.MIEDO)
				out.append("%s pierde el miedo" % al.nombre)
		var que: Array = []
		if ab.grito_cura > 0.0:
			que.append("se curan")
		if ab.grito_barra > 0.0:
			que.append("se adelantan")
		if ab.grito_energia > 0.0:
			que.append("recuperan aliento")
		if not que.is_empty():
			out.append("Los tuyos %s" % ", ".join(que))
	if ab.grito_rugido > 0.0:
		var n_r: int = 0
		for e in _pantalla._vivos():
			if not g.has(e) or e.plantado_por_muro() or e.carne_plantado():
				continue
			if _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(p)) 					> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(e):
				continue
			g[e] = float(g[e]) - U * ab.grito_rugido
			n_r += 1
		if n_r > 0:
			out.append("El rugido echa atrás a %d enemigo%s" % [n_r, "" if n_r == 1 else "s"])
	# AQUI ESTOY YO (Grito): a ti te eligen mas unos turnos (combat_objetivos lo mira con aggro_extra).
	if ab.grito_aggro > 0.0:
		p.aggro_extra = ab.grito_aggro
		p.aggro_extra_turnos = AbilityData.GRITO_AGGRO_TURNOS
		out.append("%s se planta delante: le miran a él" % p.nombre)
	return out


# Mete 'n' cargas de Mareo (la barra del Aturdido) a 'o'. Devuelve lo que decir.
func _marear(o: Combatant, n: int) -> String:
	if o.es_inmune(StatusEffects.Id.ATURDIDO) or not o.is_alive():
		return ""
	if o.sumar_cargas_control(StatusEffects.Id.ATURDIDO, n):
		_aturdio_hab = true
		animo_por_aturdir(_pantalla._player)
		return "%s cae mareado (Aturdido)" % _pantalla._etq(o)
	return "%s se marea (%s)" % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.ATURDIDO)]


# Lo DERRIBA (3 cargas de su barra del Derribado; los sin piernas, inmunes). Devuelve lo que decir.
func _derribar(o: Combatant) -> String:
	if o.es_inmune(StatusEffects.Id.DERRIBADO) or not o.is_alive():
		return ""
	o.apply_status(StatusEffects.Id.DERRIBADO)
	if o.ultimo_control_cargas:
		return "%s se tambalea (%s)" % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.DERRIBADO)]
	return "%s cae Derribado" % _pantalla._etq(o)


# LO QUE GOLPEA, ANIMA (Grito de aliento): un aturdido de 'p' le alarga su Fortaleza 1 turno, UNA vez en toda su duracion.
func animo_por_aturdir(p: Combatant) -> Array:
	if p == null:
		return []
	var f = p.get_status(StatusEffects.Id.FORTALEZA)
	if f == null or not bool(f.extra("grito_anima", false)) or bool(f.extra("anima_usada", false)):
		return []
	f.extras["anima_usada"] = true
	f.turns += 1
	return ["%s se anima: su Fortaleza dura 1 turno más" % p.nombre]


# A quien se le puede echar una habilidad de aliado: los vivos, sin el que la usa si es de cubrir.
# (30/11, Embestida) LO QUE PASA AL ESTAMPARLO ('choque' = TurnoMapa.choque_de_tiron): Aturdido (Contra la pared), el % de
# mas del golpe (Aplastado) y, contra otro enemigo, el choque en cadena. Devuelve lo que añadir al registro.
# (01/12, el jefe) CONTRA OTRO, ESE SE PUEDE APARTAR (su esquiva de siempre contra ti, tambien con Mano segura: lo que le
# cae encima es un cuerpo, no tu arma). Si se aparta no hay choque para NINGUNO: el empujado solo se lleva el escudazo y
# sigue el empujon entero (se le quita a 'choque' el "desplaza" que lo paraba en el otro).
func _estampar(ab: AbilityData, t: Combatant, choque: Dictionary) -> Array:
	var out: Array = []
	if choque.is_empty() or t == null or not t.is_alive():
		return out
	var p: Combatant = _pantalla._player
	var contra: Combatant = choque.get("contra")
	if contra != null and (not contra.is_alive() or StatsMath.tira_esquiva(p, contra)):
		choque.erase("desplaza")
		out.append("%s se aparta y %s pasa de largo" % [_pantalla._etq(contra), _pantalla._etq(t)])
		return out
	out.append("%s se estampa contra %s" % [_pantalla._etq(t), _pantalla._etq(contra) if contra != null else "la pared"])
	if ab.pared_aturde > 0.0 and randf() < StatusEffects.prob_final(ab.pared_aturde, p, t, StatusEffects.Id.ATURDIDO):
		t.apply_status(StatusEffects.Id.ATURDIDO)
		out.append(("%s se marea (%s)" % [_pantalla._etq(t), t.texto_barra(StatusEffects.Id.ATURDIDO)]) if t.ultimo_control_cargas
			else "%s queda Aturdido" % _pantalla._etq(t))
	# (02/12) CONTRA LA PARED (Onda expansiva): el estampon le cuesta una parte del golpe y le marea.
	if ab.pared_extra > 0.0 and t.is_alive():
		var dp: float = dano_de_habilidad_contra(p, ab, t, true) * ab.pared_extra
		if dp > 0.0:
			t.take_damage(dp)
			_pantalla.pasivas_mult._apuntar_dano(t, dp, p)
			out.append("contra la pared (+%s)" % _pantalla._n(dp))   # (si cae, se remata al final con los demas: es de los tocados)
	if ab.pared_mareo > 0 and t.is_alive():
		out.append(_marear(t, ab.pared_mareo))
	# (03/12, arco) CLAVADO A LA PARED: contra la pared (no contra otro), la flecha lo deja clavado.
	if contra == null and ab.pared_enraiza > 0 and t.is_alive() and not t.es_inmune(StatusEffects.Id.ENRAIZADO):
		t.apply_status(StatusEffects.Id.ENRAIZADO, ab.pared_enraiza)
		out.append("%s queda clavado a la pared (Enraizado)" % _pantalla._etq(t))
	# (03/12, ballesta) BOLA DE BOLERA: contra otro, una parte del golpe a los dos, y el otro sale empujado.
	if contra != null and ab.bola_bolera > 0.0:
		for b in [t, contra]:
			var bo: Combatant = b
			var db: float = dano_de_habilidad_contra(p, ab, bo, true) * ab.bola_bolera
			if not bo.is_alive() or db <= 0.0:
				continue
			bo.take_damage(db)
			_pantalla.pasivas_mult._apuntar_dano(bo, db, p)
			out.append("%s: bola de bolera (+%s)" % [_pantalla._etq(bo), _pantalla._n(db)])
		if contra.is_alive():
			tiro._empujar(contra, p, AbilityData.BOLERA_EMPUJE, t)
			var dsb: String = _pantalla.control_golpe.desplazado(contra, -AbilityData.BOLERA_EMPUJE, p)
			if dsb != "":
				out.append(dsb.trim_suffix("."))
		elif ab.choque_cadena <= 0.0:
			_pantalla.final_pelea._caidos_de_rebote.append(contra)
	if ab.aplastado > 0.0:
		var d: float = dano_de_habilidad_contra(p, ab, t, true) * ab.aplastado   # el escudazo ya le ha entrado
		if d > 0.0:
			t.take_damage(d)
			_pantalla.pasivas_mult._apuntar_dano(t, d, p)
			out.append("aplastado (+%s)" % _pantalla._n(d))
	if contra != null and ab.choque_cadena > 0.0 and contra.is_alive():
		var d2: float = dano_de_habilidad_contra(p, ab, contra, true) * ab.choque_cadena   # la esquiva ya se ha tirado arriba
		if d2 > 0.0:
			contra.take_damage(d2)
			_pantalla.pasivas_mult._apuntar_dano(contra, d2, p)
			out.append("%s se lleva el choque (%s)" % [_pantalla._etq(contra), _pantalla._n(d2)])
		for a in ab.efectos:
			if a != null and int(a.estado) == StatusEffects.Id.ATURDIDO and contra.is_alive() \
					and randf() < StatusEffects.prob_final(ab.prob_de_efecto(a), p, contra, StatusEffects.Id.ATURDIDO):
				contra.apply_status(StatusEffects.Id.ATURDIDO)
				out.append(("%s se marea (%s)" % [_pantalla._etq(contra), contra.texto_barra(StatusEffects.Id.ATURDIDO)])
					if contra.ultimo_control_cargas else "%s queda Aturdido" % _pantalla._etq(contra))
		if not contra.is_alive():
			_pantalla.final_pelea._caidos_de_rebote.append(contra)   # (02/12) se remata al final: antes, si era de los tocados, caia dos veces
	return out


func _aliados_hab(ab: AbilityData) -> Array[Combatant]:
	var vivos: Array[Combatant] = _pantalla._aliados_vivos()
	if ab.excluye_al_lanzador():
		vivos.erase(_pantalla._player)
	return vivos


# Segundo paso de las habilidades que caen sobre UN ALIADO (Purificar, Égida menor): a quien.
# Mismo patron que el de los hechizos (_elegir_objetivo_aliado), pero en la caja de habilidades.
# Con un solo aliado en pie no se pregunta nada: va directa a el.
func _elegir_aliado_habilidad(ab: AbilityData) -> void:
	var vivos: Array[Combatant] = _aliados_hab(ab)
	if vivos.is_empty():
		return   # el boton ya sale apagado en este caso (ver el menu de habilidades)
	if vivos.size() == 1:
		_pantalla._hab_aliado = vivos[0]
		_usar_habilidad(ab)
		return
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	for al in vivos:
		var b := TooltipButton.new()
		var estados: String = al.status_summary()
		b.text = "%s  (%.0f/%.0f ♥)" % [al.nombre, al.current_hp, al.max_hp]
		b.tooltip_text = "%s usa %s sobre %s.%s" % [_pantalla._player.nombre, ab.nombre, al.nombre,
			"\n\nAhora lleva: %s" % estados if estados != "" else "\n\nNo tiene ningún estado encima."]
		b.pressed.connect(func():
			_pantalla._hab_aliado = al
			_usar_habilidad(ab))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, vivos.size(), _accion_habilidad)
	_pantalla.submenus._ocultar_log()


# EL JUGADOR EMPIEZA A CARGAR. El turno se va en anunciarlo, y aturdirte te la interrumpe (ver
# _begin_player_turn).
#
# El OBJETIVO no se guarda, y ahora eso es literal: al llegar el turno de soltarla se le PREGUNTA a
# su dueño a quien (boton "Soltar X" + clic en el bloque, ver _pedir_soltar_carga). Dos turnos son
# muchos en una pelea y el bicho al que apuntabas puede estar muerto, asi que apuntar al empezar no
# valdria de nada; y en multi el _target_idx de esta pantalla no es el suyo.
func _empezar_carga_jugador(ab: AbilityData) -> void:
	_pantalla._player.charging = ab
	_pantalla._player.charge_left = ab.carga_turnos
	_pantalla._player.carga_golpes = 0   # (02/12) Rabia contenida: cuenta desde aqui
	# (02/12) LO VEN VENIR (Tajo del verdugo): los de su huella, al verle cargar, pierden barra.
	if ab.carga_retrasa > 0.0:
		var n_v: int = 0
		for o in _pantalla.turno_mapa.charcos.reparto_de_carga(_pantalla._player):
			var c: Combatant = o["c"]
			if c.is_alive() and _pantalla._gauge.has(c) and not c.plantado_por_muro() and not c.carne_plantado():
				_pantalla._gauge[c] = float(_pantalla._gauge[c]) - _pantalla.UMBRAL * ab.carga_retrasa
				n_v += 1
		if n_v > 0:
			print("[habilidad] lo ven venir: %d enemigo%s pierde%s barra" % [n_v, "" if n_v == 1 else "s", "" if n_v == 1 else "n"])
	var dicho_s: String = tiro.senalar(ab, _pantalla._player)   # (03/12) TODOS LO VEN (Disparo cargado)
	print("[habilidad] %s empieza a cargar %s (%d turno%s)" % [
		_pantalla._player.nombre, ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	_pantalla._set_log(("⚡ %s se prepara para %s. Si queda Aturdido, se interrumpe. %s" % [_pantalla._player.nombre, ab.nombre,
		dicho_s]).strip_edges())
	# CON ARCO O BALLESTA, en el mapa se ve TENSAR: el aire se aprieta hacia el que carga (DistanciaAire.TENSA).
	if _pantalla._player.a_distancia:
		_pantalla.efectos._fx_golpe(_pantalla._player, _pantalla._player, 0.0, false, false, Elementos.Elemento.NINGUNO,
			CombatFX.Estilo.TENSA_ARCO, 1.3, true)
	_pantalla.turno_jugador._fin_de_eleccion()   # cierra la accion: oculta las cajas y repinta (aqui sale el chip ⚡)
	_pantalla.final_pelea._tras_accion_jugador_varios([])   # pasa el turno sin rematar a nadie: no ha habido golpe


# EL JUGADOR ELIGE UNA HABILIDAD Y SE LE ECHA ATRAS LA BARRA: sale al volver a llegar (_begin_player_turn ->
# _llega_retrasada). Con la huella pintada en el suelo, como las cargas, para que los demas la vean venir.
func _empezar_retraso_jugador(ab: AbilityData) -> void:
	_pantalla._player.charging = ab
	_pantalla._player.charge_left = 0
	_pantalla._player.retrasando = true
	_pantalla.echar_atras(_pantalla._player)
	print("[habilidad] %s prepara %s: sale al volver a llegar a la barra" % [_pantalla._player.nombre, ab.nombre])
	_pantalla._set_log("⏳ %s prepara %s. Si queda Aturdido, se interrumpe." % [_pantalla._player.nombre, ab.nombre])
	_pantalla.turno_jugador._fin_de_eleccion()   # cierra la accion: oculta las cajas y repinta (aqui sale el chip ⏳)
	_pantalla.final_pelea._tras_accion_jugador_varios([])


# 'soltando' = esta habilidad viene de una CARGA que acaba de llegar a cero (la dispara
# _begin_player_turn). Cuando es true no se vuelve a cobrar ni a validar nada: la energia y el
# cooldown se pagaron al EMPEZAR a cargar, hace dos turnos.
# EL DOMINIO (22/11, memoria rangos-magias-y-habilidades): cada vez que la PAGA (energia y recarga), +1 a su ficha. Lo
# cuenta quien lleva la pelea sobre el personaje de la pelea; en multi vuelve a su dueño con lo vivido (_VUELVE).
# (27/11, espada larga) LO QUE HACEN AL USARLAS los nodos del Voto de guardia (Juramento), la Voz de mando, la Guardia del
# buey y la Guardia rota. Los extras de sus estados ya los puso el bloque de los estados con nombre (sumar_autor).
func _espada_larga_tras_usar(ab: AbilityData, p: Combatant) -> Array:
	var out: Array = []
	var los_tuyos: Array = (_aliados_mapa if _aliados_mapa != null else _pantalla._aliados_vivos()).filter(
		func(a): return a != p and (a as Combatant).is_alive())
	# --- VOTO DE GUARDIA ---
	var jur = p.get_status(StatusEffects.Id.JURAMENTO)
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.JURAMENTO) and jur != null:
		# CERRAR FILAS: por cada uno de los tuyos en el circulo, mas defensa (sobre la del Juramento).
		if ab.juramento_filas > 0.0 and not los_tuyos.is_empty():
			var base_d: float = ab.juramento_def if ab.juramento_def > 0.0 else float(jur.d.get("def_mult", 1.25))
			jur.extras["m_def_mult"] = base_d * (1.0 + ab.juramento_filas * float(los_tuyos.size()))
		var circulo: Array = [p] + los_tuyos
		for al in circulo:
			var c: Combatant = al
			if ab.juramento_a_todos and c != p:   # BALUARTE A TODOS: el Juramento tambien a ellos (con lo de tus nodos)
				c.apply_status(StatusEffects.Id.JURAMENTO, jur.turns)
				var ja = c.get_status(StatusEffects.Id.JURAMENTO)
				if ja != null:
					ja.sumar_autor(p, ab, ab.extras_de_estado(StatusEffects.Id.JURAMENTO))
				out.append("%s recibe Juramento" % c.nombre)
			if ab.juramento_cura > 0.0:   # RESPIRO
				c.heal(ab.juramento_cura * c.max_hp)
			if ab.juramento_limpia > 0:   # LIMPIAR: un estado malo
				for e in c.statuses.duplicate():
					if bool(e.d.get("debuff", false)):
						c.quitar_estado(e.id())
						out.append("%s se sacude %s" % [c.nombre, str(e.d.get("nombre", "?"))])
						break
	# --- VOZ DE MANDO ---
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.VOZ_MANDO):
		var reciben: Array = _pantalla._aliados_vivos().filter(func(a): return (a as Combatant).has_status(StatusEffects.Id.VOZ_MANDO))
		# (va a todo el grupo por su propio camino: lo de los nodos se le pone aqui a cada uno)
		for al in reciben:
			var vi = (al as Combatant).get_status(StatusEffects.Id.VOZ_MANDO)
			if vi != null:
				vi.sumar_autor(p, ab, ab.extras_de_estado(StatusEffects.Id.VOZ_MANDO))
		# LIDERAZGO: por cada compañero que la recibe, tu daño de mas (es TUYO); BANDERA: la mitad a los de cerca de ti.
		if ab.voz_liderazgo > 0.0:
			var otros: int = reciben.filter(func(a): return a != p).size()
			var vp = p.get_status(StatusEffects.Id.VOZ_MANDO)
			if vp != null and otros > 0:
				vp.extras["lider"] = ab.voz_liderazgo * float(otros)
				if ab.voz_bandera:
					for al in reciben:
						if al == p:
							continue
						var cerca: bool = _pantalla.turno_mapa.pies_de(al).distance_to(
							_pantalla.turno_mapa.pies_de(p)) <= BANDERA_RADIO
						var va = (al as Combatant).get_status(StatusEffects.Id.VOZ_MANDO)
						if cerca and va != null:
							va.extras["lider"] = float(vp.extras["lider"]) * 0.5
		for al in reciben:
			var c: Combatant = al
			if ab.voz_limpia:   # ¡ARRIBA!: uno malo al azar
				var malos: Array = c.statuses.filter(func(e): return bool(e.d.get("debuff", false)))
				if not malos.is_empty():
					var e = malos[randi() % malos.size()]
					c.quitar_estado(e.id())
					out.append("%s se sacude %s" % [c.nombre, str(e.d.get("nombre", "?"))])
		# AL MAS LENTO: el compañero con la barra mas atrasada avanza de golpe.
		if ab.voz_al_lento > 0.0:
			var lento: Combatant = null
			for al in reciben:
				if al != p and _pantalla._gauge.has(al) and (lento == null or float(_pantalla._gauge[al]) < float(_pantalla._gauge[lento])):
					lento = al
			if lento != null:
				_pantalla._gauge[lento] = float(_pantalla._gauge[lento]) + _pantalla.UMBRAL * ab.voz_al_lento
				out.append("%s se adelanta en la barra" % lento.nombre)
		# VOZ QUE ASUSTA: Miedo a los de cerca.
		if ab.voz_miedo > 0.0:
			out.append_array(_asustar_cerca(p, ab.voz_miedo))
	# ORDEN RAPIDA: tu siguiente turno llega antes.
	if ab.orden_rapida > 0.0 and _pantalla._gauge.has(p):
		_pantalla._gauge[p] = float(_pantalla._gauge[p]) + _pantalla.UMBRAL * ab.orden_rapida
	# --- GUARDIA DEL BUEY ---
	if ab.pone_buey:
		var bu = p.get_status(StatusEffects.Id.GUARDIA_BUEY)
		if bu != null and ab.buey_usos > 1:   # BUEY DOBLE
			bu.usos = ab.buey_usos
		if ab.buey_mirada > 0.0:   # MIRADA DEL BUEY
			out.append_array(_asustar_cerca(p, ab.buey_mirada))
	# --- TAJO DESARMANTE: PARED (por cada Guardia vencida que deja, bloqueo hasta su turno) ---
	if ab.pared_bloqueo > 0.0:
		var vencidos: int = _tocados_hab.keys().filter(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.GUARDIA_VENCIDA)).size()
		if vencidos > 0:
			for _v in vencidos:   # (30/11) una capa por cada Guardia vencida
				p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, ab.pared_bloqueo)
			out.append("%s levanta el escudo (+%d %% de bloqueo)" % [p.nombre, roundi(ab.pared_bloqueo * vencidos * 100.0)])
	# --- GUARDIA ROTA: GUARDIA SOLIDA y CUBRIR AL DE AL LADO, en la guardia en la que te deja ---
	if ab.guardia_bloqueo_extra > 0.0:
		p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, ab.guardia_bloqueo_extra)
	# (30/11, escudos) LA CAPA DE SU TAMAÑO en la guardia que deja (Guardia solida, Llegar cubierto...)
	if ab.guardia_capa_tamano > 0.0 and p.capa_escudo_nodo() > 0.0:
		p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, p.capa_escudo_nodo() * ab.guardia_capa_tamano)
	# (30/11, Golpe de escudo) GUARDIA QUE RECUPERA
	if ab.guardia_recupera > 0.0:
		p.guardia_recupera = ab.guardia_recupera
		p.guardia_recupera_quedan = AbilityData.GUARDIA_RECUPERA_TOPE

	if ab.cubre_al_lado:
		var lado: Combatant = null
		var lado_d: float = CUBRIR_LADO_RADIO
		for al in _pantalla._aliados_vivos():
			if al == p:
				continue
			var d_l: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p))
			if d_l <= lado_d:
				lado = al
				lado_d = d_l
		if lado != null:
			_pantalla.objetivos._romper_cobertura(p)
			_pantalla.objetivos._romper_cobertura(lado)
			p.protegiendo_a = lado
			lado.protegido_por = p
			p.proteger_turnos = 1
			out.append("%s cubre a %s" % [p.nombre, lado.nombre])
	# --- ESTOCADA MARCIAL: CARGA CONJUNTA (los tuyos que le lleguen, un basico al objetivo) ---
	if ab.carga_conjunta and _obj_principal_hab != null and _obj_principal_hab.is_alive():
		var obj_c: Combatant = _obj_principal_hab
		_pantalla.muertes._en_seguimiento = true
		for al in _pantalla._aliados_vivos():
			if al == p or not obj_c.is_alive():
				continue
			if not _pantalla.turno_mapa.llega(al, obj_c):
				continue
			var reg_antes: Array = _pantalla.registro.abrir_aparte(al)
			_pantalla.muertes._disparar_un_seguimiento(al, obj_c, 1.0, null, null, p)
			_pantalla.registro.volver_a(reg_antes)
		_pantalla._player = p
		_pantalla.muertes._en_seguimiento = false
		out.append("los suyos cargan con %s" % p.nombre)
	# --- GUARDIA ROTA: ¡AHORA! y SEÑAL DE CARGA, sobre los que quedaron Aturdidos ---
	if ab.aliados_extra_si_estado > 0.0 or ab.energia_aliados_si_aturde > 0.0:
		var aturdidos: Array = _tocados_hab.keys().filter(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.ATURDIDO))
		for c in aturdidos:
			if ab.aliados_extra_si_estado > 0.0:
				(c as Combatant).set_meta(&"ahora", [p, ab.aliados_extra_si_estado])
		if ab.energia_aliados_si_aturde > 0.0 and not aturdidos.is_empty():
			for al in _pantalla._aliados_vivos():
				if al != p:
					(al as Combatant).regen_energy(ab.energia_aliados_si_aturde * (al as Combatant).max_energy)
			out.append("los suyos cogen aire")
	return out


const CUBRIR_LADO_RADIO := 80.0   # (27/11) Cubrir al de al lado: "el compañero pegado a ti"
const BANDERA_RADIO := 120.0   # (27/11) Bandera: "que sea mas pequeña el area, tienen que estar cerca de verdad" (el jefe)
const ASUSTA_RADIO := 120.0


# MIEDO a los enemigos de cerca de 'p' (Voz que asusta, Mirada del buey), con su resistencia.
func _asustar_cerca(p: Combatant, prob: float) -> Array:
	var out: Array = []
	for e in _pantalla._vivos():
		var c: Combatant = e
		if _pantalla.turno_mapa.pies_de(c).distance_to(_pantalla.turno_mapa.pies_de(p)) > ASUSTA_RADIO:
			continue
		if not c.es_inmune(StatusEffects.Id.MIEDO) and randf() < StatusEffects.prob_final(prob, p, c, StatusEffects.Id.MIEDO):
			c.apply_status(StatusEffects.Id.MIEDO, 1)
			out.append(("%s se inquieta (%s)" % [c.nombre, c.texto_barra(StatusEffects.Id.MIEDO)]) if c.ultimo_control_cargas
				else "%s se asusta" % c.nombre)
	return out


# (27/11) ATRAVESAR (Media espada): el siguiente enemigo de la linea de la habilidad, por detras de 'obj' (el mas cercano a el,
# dentro del largo de la linea y de su ancho, con el cuerpo). null si no hay.
func _siguiente_en_linea(ab: AbilityData, obj: Combatant) -> Combatant:
	var tm = _pantalla.turno_mapa
	var yo: Vector2 = tm.pies_de(_pantalla._player)
	var dir: Vector2 = (tm.pies_de(obj) - yo).normalized()
	if dir == Vector2.ZERO:
		return null
	var d_obj: float = (tm.pies_de(obj) - yo).dot(dir)
	var mejor: Combatant = null
	var mejor_d: float = INF
	for e in _pantalla._vivos():
		if e == obj or _tocados_hab.has(e):
			continue
		var v: Vector2 = tm.pies_de(e) - yo
		var d: float = v.dot(dir)
		var lado: float = absf(v.cross(dir))
		if d > d_obj and d <= ab.forma_radio + 40.0 and lado <= ab.forma_ancho * 0.5 + 24.0 and d < mejor_d:
			mejor = e
			mejor_d = d
	return mejor


# (27/11, el jefe) LA FORMA DEL BUEY: si 'p' tiene la Guardia del buey puesta, 'ab' sale en su forma (AbilityData.forma_buey,
# aplicada como los cambios de un nodo) y la postura se gasta. null = sale la de siempre (sin postura, sin forma, o es la propia
# postura). Lo de los nodos de la postura (sus extras) se le suma aqui.
static func forma_del_buey(p: Combatant, ab: AbilityData) -> AbilityData:
	if p == null or ab == null or ab.pone_buey or ab.forma_buey.is_empty():
		return null
	var inst = p.get_status(StatusEffects.Id.GUARDIA_BUEY)
	if inst == null:
		return null
	var nodo = preload("res://scripts/items/nodo_mejora.gd").new()
	nodo.id = &"buey"
	nodo.cambios = ab.forma_buey
	var copia: AbilityData = ab.duplicate(false)
	Mejoras._aplicar(copia, nodo)
	if ab.forma_buey_nombre != "":
		copia.nombre = ab.forma_buey_nombre
	copia.set_meta(&"ruta_base", Mejoras.ruta_base(ab))
	copia.set_meta(&"del_buey", true)
	# Lo de los nodos de la postura: PESO DEL BUEY (la forma cuesta menos), PACIENCIA DEL BUEY (mas por golpe encajado).
	var menos: float = float(inst.extra("buey_coste"))
	if menos > 0.0:
		copia.coste_energia = roundf(copia.coste_energia * (1.0 - menos))
		copia.coste_energia_dual = roundf(copia.coste_energia_dual * (1.0 - menos))
	if float(inst.extra("buey_salpica")) > 0.0:
		copia.salpica_frac = maxf(copia.salpica_frac, float(inst.extra("buey_salpica")))
		copia.salpica_radio = maxf(copia.salpica_radio, 30.0)
	var cargas: int = int(inst.extra("buey_cargas"))
	if cargas > 0:
		copia.dano_mult *= 1.0 + float(inst.extra("buey_paciencia")) * float(cargas)
	if inst.gastar_uso():
		p.quitar_estado(StatusEffects.Id.GUARDIA_BUEY)
	return copia


func _sumar_dominio(ab: AbilityData) -> void:
	Mejoras.sumar_dominio(Game.estados_mapa.pj_de_combatant(_pantalla._player), ab)


func _usar_habilidad(ab: AbilityData, soltando: bool = false) -> void:
	_ya_respondieron.clear()
	_mana_pct_cobrado = false
	# EL ALIADO ELEGIDO SOLO VALE PARA LAS DE UN ALIADO (26/09, fallo suyo): se quedaba guardado de la ultima
	# (una Egida, un Purificar...) y el Velo umbrio, que es sobre ti, se lo echaba a ese.
	if ab != null and ab.objetivo_aliado != AbilityData.Objetivo.ALIADO:
		_pantalla._hab_aliado = null
	# En el espejo se elige, pero resuelve el anfitrion: le viaja QUE habilidad (por su ruta) y
	# contra quien. El la busca en el loadout de mi personaje, que es el mismo que tiene el.
	if _pantalla._espejo and ab != null:
		# Y A QUIEN, si es de aliado: como la magia, por indice en _aliados. No viajaba, y el anfitrion
		# resolvia el Muro del que se unia siempre sobre si mismo.
		var ia_h: int = -1
		if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO and _pantalla._hab_aliado != null:
			ia_h = _pantalla._aliados.find(_pantalla._hab_aliado)
		var resp: Dictionary = {"tipo": "habilidad", "ruta": ab.resource_path, "obj": _pantalla._target_idx,
			"aliado": ia_h}
		# EN EL MAPA, a donde la apunte: sellado con la accion (ver turno_mapa.ataque_enemigo.anotar_apunte).
		if _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
			resp["apunte"] = _pantalla.turno_mapa.apuntado.apunte_para_red()
		_pantalla.espejo._responder_al_anfitrion(resp)
		return
	# OBJETIVO capturado UNA vez, al principio de la accion. No se vuelve a preguntar por el
	# dentro del bucle de golpes a proposito: si el objetivo cae al tercer tajo de una habilidad
	# de cinco, los dos que quedan tienen que caer en el vacio, no saltar solos al siguiente
	# enemigo. Una accion = un objetivo, el que elegiste al lanzarla.
	var obj: Combatant = _pantalla._objetivo()
	# EN EL MAPA, las ya hechas pegan a quien toque su HUELLA, no a los vecinos de la fila: el conjunto
	# y la escala de cada uno salen de la geometria del mapa, y todo lo de abajo (golpes, criticos,
	# efectos, log) es el de siempre. El "principal" es el mas cercano al centro. Vacio = al suelo.
	# (27/11) LA FORMA DEL BUEY: desde la Guardia del buey, esta habilidad sale en su otra forma (la que se paga y se usa). La
	# de la ficha (ab_cd) es la que entra en espera y suma dominio.
	var ab_cd: AbilityData = ab
	# (tambien al soltar una retrasada o una carga: si la postura sigue ahi, sale en su forma; la que ya lo es, no otra vez)
	if not ab.has_meta(&"del_buey"):
		var fb: AbilityData = forma_del_buey(_pantalla._player, ab)
		if fb != null:
			ab = fb
	if not soltando:
		tiro.fijar_quieto(_pantalla._player)   # (03/12) PLANTADO: se ha movido o no, desde aqui hasta su siguiente turno
	var en_mapa: bool = _pantalla.turno_mapa.formas_golpe.usa_huella(ab)
	var reparto_mapa: Array = []
	# Manos que aportan ESTA habilidad (dual solo si son 2: daga+daga, no daga+estoque).
	var idxs: Array = _pantalla._player.ability_hand_indices(ab)
	var manos: int = maxi(1, idxs.size())
	var es_conversion: bool = ab.energia_a_mana > 0.0   # Canalizar: gasta TODA la energia
	var coste: float = _pantalla._player.current_energy if es_conversion else _pantalla._player.coste_hab(ab, manos)
	# Al SOLTAR una carga no se valida ni se cobra: ya se hizo al empezarla, y volver a exigir
	# energia aqui te dejaria la habilidad a medias por haberte quedado seco entre medias.
	if not soltando:
		# Fuera de turno = ni es una eleccion ni hay turno que gastar (un click perdido, un eco de la
		# interfaz): se ignora y ya. Es el UNICO caso que sale por un return seco, ver abajo.
		if _pantalla._state != _pantalla.State.WAITING_PLAYER:
			return
		# LA HABILIDAD NO SE PUEDE LANZAR (en cooldown, con cargas de Foco pendientes, sin energia).
		# En local no llegas aqui: el boton sale deshabilitado. Pero una eleccion REMOTA se valida en
		# esta maquina, y su pantalla puede estar mintiendole (era el caso del dual perdido: el espejo
		# le ponia Rafaga a 48 EN, la pulsaba con 50 y aqui costaba 70). Un return seco dejaba la
		# pelea COLGADA PARA TODOS: _aplicar_accion_remota ya hizo _fin_de_espera, asi que nadie
		# vuelve a pedirle el turno y el estado se queda en WAITING_PLAYER para siempre.
		# Se cae a basico, igual que cuando la habilidad ya no esta en su loadout: no se pierde el turno.
		#
		# Y DICE POR QUE. Antes solo imprimia "no puede lanzarla": desde el mando eso es un basico que
		# sale de la nada, indistinguible de un bug de la interfaz, y asi se pierde una tarde buscando
		# el fallo donde no esta. El motivo es lo que delata cual de las tres puertas se cerro y, si es
		# una pantalla que miente, en que campo.
		var motivo: String = ""
		if not _pantalla._player.ability_ready(ab):
			var cd: int = _pantalla._player.ability_cd_left(ab)
			motivo = "aún se está recargando (%d turno%s)" % [cd, "" if cd == 1 else "s"]
		elif ab.foco_cargas > 0 and _pantalla._player.foco_cargas > 0:
			motivo = "aún le quedan %d cargas de Foco por gastar" % _pantalla._player.foco_cargas
		elif es_conversion:
			if _pantalla._player.current_energy < ab.energia_a_mana:
				motivo = "necesita %.0f de energía y tiene %.0f" % [ab.energia_a_mana, _pantalla._player.current_energy]
		elif not _pantalla._player.has_energy(coste):
			motivo = "necesita %.0f de energía y tiene %.0f" % [coste, _pantalla._player.current_energy]
		if motivo != "":
			print("[habilidad] %s no puede lanzar %s (%s): ataca de basico" % [
				_pantalla._player.nombre, ab.nombre, motivo])
			_pantalla._set_log("%s no puede usar %s: %s. Hace un ataque básico." % [_pantalla._player.nombre, ab.nombre, motivo])
			_pantalla.acciones._accion_atacar()
			return
		# ATAQUE DE CARGA: si la habilidad tarda turnos en soltarse, este turno se va en ANUNCIARLA.
		# Va DESPUES de cobrar la energia y ANTES de resolver nada: te comprometes al empezar.
		# El campo existia desde siempre (AbilityData.carga_turnos) y la ficha lo prometia, pero solo
		# lo implementaba la rama ENEMIGA: las del jugador se disparaban al instante. Ver
		# _enemy_begin_charge.
		#
		# LAS DOS RAMAS YA NO SON ESPEJO, y es a proposito: la del BICHO sigue resolviendose sola al
		# llegar su turno (_enemy_turn), y la del JUGADOR pide la orden a su dueño con un boton
		# "Soltar X" para que elija objetivo (ver _pedir_soltar_carga). Antes se disparaba sola con el
		# _target_idx de la pantalla, que en multi era el ultimo clic del anfitrion.
		# EL RETRASO (06/10, CombatPantalla.RETRASO_HABILIDAD): se paga YA (energia, cooldown) y el sitio se elige YA,
		# pero sale cuando vuelva a llegar a la barra. Tambien las de carga: su carga empieza al llegar.
		if _pantalla.retrasa(ab):
			_pantalla._player.spend_energy(coste)
			_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
			_pantalla._player.start_cooldown(ab_cd)
			_sumar_dominio(ab_cd)
			# La conversion (Canalizar) funde la energia al comprometerse: el maná, ahora (al salir ya no hay coste).
			if es_conversion and coste > 0.0:
				_pantalla._player.regen_mana(coste / ab.energia_a_mana)
			if en_mapa:
				_pantalla.turno_mapa.ataque_enemigo.guardar_carga(_pantalla._player, ab)
			_empezar_retraso_jugador(ab)
			return
		if ab.carga_turnos > 0 and not ArmasGrandes.sale_sin_cargar(_pantalla._player, ab):
			_pantalla._player.spend_energy(coste)
			_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
			_pantalla._player.start_cooldown(ab_cd)
			_sumar_dominio(ab_cd)
			# En el mapa el sitio se elige AL EMPEZAR y se queda: al soltarla cae ahi.
			if en_mapa:
				_pantalla.turno_mapa.ataque_enemigo.guardar_carga(_pantalla._player, ab)
			_empezar_carga_jugador(ab)
			return
		_pantalla._player.spend_energy(coste)
		_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
		_pantalla._player.start_cooldown(ab_cd)   # entra en cooldown (si la habilidad tiene)
		_sumar_dominio(ab_cd)
	# LA MUNICION: se gasta al SOLTARLA (el Disparo cargado, al soltar la carga, no al empezarla).
	_preparar_municion_hab(ab)
	# Maná recuperado: FIJO (mana_gain) + por CONVERSION de toda la energia (energia_a_mana).
	# Al SOLTAR una carga la conversion NO paga otra vez: la energia se fundio al empezarla, y aqui
	# 'coste' vale lo que tengas AHORA. Sin este guardia, una habilidad de conversion con carga te
	# daria maná gratis por energia que ya no gastas.
	_aliados_mapa = null
	_carrera_hab = 0.0
	_abiertos_escudo.clear()
	_tocados_hab.clear()   # (27/11) Corte en cruz: a quien le entro ya un golpe de esta
	_aturdio_hab = false
	_anima_cobrado = false
	_atraveso = false
	_grito_hecho = false
	# (27/11) INERCIA y LECCION MARCIAL: lo guardado para el siguiente ataque, a este uso (y se gasta).
	var ruta_l: String = Mejoras.ruta_base(ab_cd)
	_extra_uso = _pantalla._player.extra_siguiente + float(_pantalla._player.extra_proxima_hab.get(ruta_l, 0.0))
	_pantalla._player.extra_siguiente = 0.0
	_pantalla._player.extra_proxima_hab.erase(ruta_l)
	# (27/11) TODO EL PESO (Tajo pesado, dos manos): gasta hasta esa parte MAS de su coste si le sobra; el daño sube igual.
	if ab.todo_el_peso > 0.0 and ab.coste_energia > 0.0:
		var de_mas: float = minf(_pantalla._player.current_energy, ab.todo_el_peso * ab.coste_energia)
		if de_mas > 0.0:
			_pantalla._player.spend_energy(de_mas)
			_extra_uso += de_mas / ab.coste_energia
			_pantalla._player.apply_status(StatusEffects.Id.SEGUNDO_ALIENTO, 2)
			print("[habilidad] %s echa todo el peso: %.0f de energia mas, +%d %%" % [_pantalla._player.nombre, de_mas,
				roundi(de_mas / ab.coste_energia * 100.0)])
	var reparto_escudo: Array = []   # a quien le cae el escudazo, si tiene huella propia (Guardia rota)
	var pre_tiro: Array = []
	if en_mapa:
		reparto_mapa = _pantalla.turno_mapa.formas_golpe.reparto_habilidad(ab, _pantalla._player)
		reparto_escudo = _pantalla.turno_mapa.formas_golpe.reparto_escudazo(ab, _pantalla._player)
		# LAS DE LOS TUYOS (Voz de mando, Cobertura, Voto, Escolta, Muro): a quien pillo la huella. La de UN
		# aliado se queda con el mas cercano al centro; sin nadie, con nadie (no se cae al que la lanza).
		if ab.forma_a_aliados:
			_aliados_mapa = _pantalla.turno_mapa.formas_golpe.aliados_de_huella(ab, _pantalla._player)
			if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
				_pantalla._hab_aliado = null if _aliados_mapa.is_empty() else _aliados_mapa[0]
		# A LA ESPALDA (Oportunista): uno solo, el mas cercano al centro, y apareces detras de el. El
		# salto se pide ANTES de sus golpes, que es el orden en que viaja al espejo.
		if ab.salto_espalda and reparto_mapa.size() > 1:
			reparto_mapa = reparto_mapa.slice(0, 1)
		if not reparto_mapa.is_empty():
			obj = reparto_mapa[0]["c"]
			if ab.salto_espalda:
				_pantalla.turno_mapa.deslices.pedir_salto(_pantalla._player, obj, _pantalla._player)
		# SIN NADIE, SE LANZA IGUAL (29/10, el jefe: "aunque el enemigo muera el personaje se lanzara a su sitio"): al
		# sitio que apuntaste, con el mismo salto.
		elif ab.salto_espalda:
			_pantalla.turno_mapa.deslices.pedir_salto_al_sitio(_pantalla._player,
				_pantalla.turno_mapa.formas_golpe.forma_de(ab, _pantalla._player, _pantalla.turno_mapa.apunte).centro)
		# (03/12) EL ARCO Y LA BALLESTA: como esta cada uno ANTES de que te muevas (a que distancia, quien tienes pegado...)
		pre_tiro = tiro.antes(ab, _pantalla._player, reparto_mapa)
		# EL PASO (Paso ligero) y EL AVANCE (Danza de acero): te mueves, antes o despues de pegar. Se pide
		# ANTES de los golpes, que es el orden en que viaja al espejo (como el salto).
		if ab.paso or ab.avance:
			_pantalla.turno_mapa.deslices.pedir_movimiento(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# (24/11) ENTRAR BAILANDO (Rafaga): te acercas antes de pegar. ESCABULLIRSE (Desaparecer): te vas al sitio del
		# segundo clic cuando acaban los golpes. Tambien antes de los golpes, por el orden en que viajan al espejo.
		if ab.acercarse > 0.0:
			_pantalla.turno_mapa.deslices.pedir_acercarse(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		if ab.se_mueve > 0.0:
			_pantalla.turno_mapa.deslices.pedir_escabullirse(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# LA CARGA (Embestida): corres hasta el primero que pilla, y le pegas al llegar.
		if ab.carga:
			_carrera_hab = _pantalla.turno_mapa.deslices.carrera_de_carga(ab, _pantalla._player,
				null if reparto_mapa.is_empty() else reparto_mapa[0]["c"])
			_pantalla.turno_mapa.deslices.pedir_carga(ab, _pantalla._player,
				null if reparto_mapa.is_empty() else reparto_mapa[0]["c"],
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# EL SUELO QUE SE ROMPE: desde aqui cada golpe que se encole llega cuando la rotura alcanza a
		# su victima (ver efectos.fijar_suelo). Se quita al acabar los golpes, mas abajo.
		if ab.suelo_roto >= 0:
			var f_suelo = _pantalla.turno_mapa.formas_golpe.forma_de(ab, _pantalla._player, _pantalla.turno_mapa.apunte)
			# La ESTELA no cae en la huella: sale del que golpea hacia donde golpea (un cono sin abrir).
			if ab.suelo_roto == SueloRoto.Tipo.ESTELA:
				var pies: Vector2 = _pantalla.turno_mapa.pies_de(_pantalla._player)
				f_suelo = CombatFormas.cono(pies, f_suelo.centro - pies, EstelaGolpe.RADIO, 0.0)
			# Con dos armas, su variante de dos manos si la tiene (la maza: SueloRoto.con_manos).
			var sem_suelo: int = (randi() & 0x3FFFFFFF) | 1
			_pantalla.efectos.fijar_suelo(SueloRoto.con_manos(ab.suelo_roto, manos), f_suelo, sem_suelo, ab.forma_nucleo)
			# EL FILO DE AIRE (05/11): el mismo efecto, alargado y de viento, detras (lo aprobo el jefe en la lamina).
			var p_f: Combatant = _pantalla._player
			if p_f.runa_filo_dano > 0.0 and ab.dano_mult > 0.0 and not ab.es_magico:
				var f_v = forma_alargada(f_suelo, p_f)
				if f_v != null:
					_pantalla.efectos.fijar_suelo_viento(SueloRoto.con_manos(ab.suelo_roto, manos), f_v, sem_suelo)
	# (02/12) LAS ARMAS GRANDES antes de pegar: Sacrificio, Descargar el impulso, Acierto para la siguiente...
	var pre_grandes: Array = grandes.antes_de_golpes(ab, _pantalla._player, reparto_mapa)
	if not en_mapa:
		pre_tiro = tiro.antes(ab, _pantalla._player, reparto_mapa)
	pre_grandes += pre_tiro
	var mana_ganado: float = ab.mana_gain
	if es_conversion and not soltando:
		mana_ganado += coste / ab.energia_a_mana
	if mana_ganado > 0.0:
		_pantalla._player.regen_mana(mana_ganado)
	var mana_txt := "  +%.1f MP" % mana_ganado if mana_ganado > 0.0 else ""
	# Al soltar una carga el coste ya se pago hace dos turnos: decir "76 EN" aqui haria pensar que se
	# cobra dos veces cuando se lea el log buscando por que alguien se queda sin energia.
	print("[habilidad] %s usa %s  (%s, %s%s)" % [
		_pantalla._player.nombre, ab.nombre, ("dual" if manos >= 2 else "1 mano"),
		"carga soltada, ya pagada" if soltando else "%.0f EN" % coste, mana_txt])
	var total: float = 0.0
	var total_imbue: float = 0.0   # cuanto del total lo ha puesto la imbuicion (va DENTRO de 'total')
	var mult_imbue: float = 1.0
	var golpes: int = 0
	var estados_log: Array = pre_grandes.duplicate()
	var tocados: Array = [obj]      # todos los enemigos alcanzados: se rematan AL FINAL, de una vez
	# LOG: el RASTRO (un token por golpe, en orden: "4.21" / "falla" / "💥9.80") y el REPARTO
	# (Combatant -> daño acumulado). Antes el desglose golpe a golpe solo iba a la consola y en
	# pantalla salia un "0 de daño (2 golpes)" que no explicaba nada.
	var rastro: Array = []
	var dano_por_obj: Dictionary = {}
	# ¿Alguno de los golpes fue CRITICO? Se declara AQUI FUERA, y no dentro del bloque de golpes,
	# porque lo necesita la tirada de efectos, que ahora vive fuera (ver el bloque de EFECTOS mas
	# abajo). Sin golpes se queda en false, que es lo correcto: una habilidad que no pega no critea.
	var hubo_critico: bool = false
	var criticos_hab: int = 0                  # (25/11) Respiracion: cuantos golpes han criteado
	var ultimo_golpeado: Combatant = null      # (25/11) Herida en cruz: el ultimo al que le entro un golpe
	# GOLPES de daño (rango aleatorio; cada tajo con su ESQUIVA y CRITICO propios). Si
	# efectos_por_golpe, cada tajo que acierta tira los efectos (sangrado 40%/hit).
	# Las de UTILIDAD PURA (dano_mult 0, p.ej. Canalizar) NO golpean.
	if ab.dano_mult > 0.0:
		# Flurries: más golpes cuantos más enemigos. En el mapa cuentan los que pilla la HUELLA, no todos
		# los de la pelea (la Ráfaga en medio de un grupo; el Desaparecer, una puñalada a cada uno).
		var n_enemigos: int = reparto_mapa.size() if en_mapa and not reparto_mapa.is_empty() \
			else _pantalla._vivos().size()
		golpes = ab.num_golpes(manos, n_enemigos)
		# (25/11) ACOSO: con uno solo en la huella, golpes de mas. NINGUNO SE LIBRA: uno por lo menos a cada uno.
		var golpes_base: int = golpes
		if ab.golpes_si_uno > 0 and n_enemigos == 1:
			golpes += ab.golpes_si_uno
		if ab.golpe_a_cada_uno and en_mapa:
			golpes = maxi(golpes, reparto_mapa.size())
		_obj_principal_hab = obj
		_bajas_hab = 0
		_ultimo_golpe_hab = golpes - 1
		# PLAN de golpes: mano y multiplicador de cada uno. Intercala las manos del dual (der, izq,
		# der, izq) y, en arma+escudo, alterna arma (fuerte) / escudo (flojo). Ver ab.plan_golpes.
		var plan: Array = ab.plan_golpes(golpes, manos)
		var conecto: int = 0
		# Aciertos POR OBJETIVO (combatiente -> nº de golpes que le entraron). El contador de arriba
		# es el total contra TODOS y no vale para decidir a quien se le aplican los efectos: ver el
		# bloque de efectos no-por-golpe al final del bucle.
		var conecto_por_obj: Dictionary = {}
		# Los que se han comido un ESCUDAZO que entra (solo cuenta con huella de escudo propia, ver abajo).
		var conecto_escudo: Dictionary = {}
		# FRACCION DE DAÑO que ha encajado cada objetivo (1.0 el principal, menos los secundarios de
		# un area). De aqui sale la probabilidad de que les prenda el estado: quien se come el 40%
		# del golpe tiene el 40% de la tirada. Derivarlo del daño y no de un campo aparte hace que
		# al tocar area_secundario / area_falloff esto se ajuste solo.
		var escala_por_obj: Dictionary = {}
		var mana_ganado_golpes: float = 0.0
		# Objetivos del ÁREA (el principal siempre el primero). En single-target = [obj].
		var objetivos: Array[Combatant] = _objetivos_hab(ab, obj)
		tocados = []
		for i in golpes:
			# La mano activa alterna con el dual (daga+daga); con una sola arma, siempre la misma.
			var m_golpe: float = float(plan[i]["mult"])
			if i >= golpes_base and ab.golpes_si_uno > 0 and n_enemigos == 1:
				m_golpe *= ab.golpes_si_uno_mult   # (03/12) Todas para ti / Los tres al mismo: los de mas, flojos
			_pantalla._player.set_active_hand(idxs[mini(int(plan[i]["hand"]), idxs.size() - 1)])
			var golpe_res: Array = []   # resultados de ESTE golpe (varios si es área)
			# -1 = la huella del mapa: cada uno con la escala de la zona en la que cae.
			match -1 if en_mapa else ab.area_modo:
				-1:
					var de_este_golpe: Array = reparto_mapa
					# EL ESCUDAZO CON HUELLA PROPIA (Guardia rota): los golpes de escudo van a su linea.
					if ab.forma_escudo_largo > 0.0 and ab.golpe_es_de_escudo(i):
						de_este_golpe = reparto_escudo
					# REPARTIDOS (la Carniceria): este golpe es para UNO de los vivos, por turnos. El
					# orden de reparto_mapa es el mismo en todas las maquinas.
					if ab.forma_reparte:
						var vivos_h: Array = reparto_mapa.filter(func(o): return (o["c"] as Combatant).is_alive())
						# EN EL AVANCE (Danza de acero) van EN ORDEN, los de cada uno seguidos: se los das
						# al pasar a su lado, no volviendo atras. Del reparto ENTERO (no de los vivos), para
						# que un muerto a mitad no cambie a quien le toca cada golpe de los que quedan.
						# (Sin nadie en su recorrido, nadie: antes el indice salia -1 y la habilidad petaba a medias, 29/10.)
						if ab.avance and reparto_mapa.is_empty():
							de_este_golpe = []
						elif ab.avance:
							var suyo: Dictionary = reparto_mapa[mini(i * reparto_mapa.size() / maxi(golpes, 1),
								reparto_mapa.size() - 1)]
							de_este_golpe = [suyo] if (suyo["c"] as Combatant).is_alive() else []
						else:
							de_este_golpe = [] if vivos_h.is_empty() else [vivos_h[i % vivos_h.size()]]
					for o in de_este_golpe:
						var tm: Combatant = o["c"]
						if not tm.is_alive():
							continue
						var esc_m: float = grandes.escala_corte(ab, float(o["escala"]))   # (02/12) Corte que sigue
						golpe_res.append(_resolver_golpe_hab(ab, tm, i, manos, esc_m,
							"" if tm == obj else " (%s)" % tm.nombre, m_golpe))
						escala_por_obj[tm] = maxf(float(escala_por_obj.get(tm, 0.0)), esc_m)
						if tm not in tocados: tocados.append(tm)
					# (03/12) NO SE PARA (Disparo cargado): si tumba al que se la come, sigue ENTERA al de detras, y asi.
					if ab.sigue_si_mata:
						while not golpe_res.is_empty() and not (golpe_res.back().c as Combatant).is_alive():
							var sig_l: Combatant = _siguiente_en_linea(ab, golpe_res.back().c)
							if sig_l == null:
								break
							golpe_res.append(_resolver_golpe_hab(ab, sig_l, i, manos, 1.0, " (no se para: %s)" % sig_l.nombre, m_golpe))
							if sig_l not in tocados: tocados.append(sig_l)
					# (26/11, espada corta) REMATE EN CRUZ: si el ultimo golpe ha tumbado a alguien, otro al mas cercano a tu alcance.
					if ab.golpe_si_mata_ultimo and i == golpes - 1 and golpe_res.any(func(rr): return not (rr.c as Combatant).is_alive()):
						var cerca_c: Combatant = null
						var d_c: float = INF
						# a tiro de la PROPIA habilidad (el cono del Doble tajo llega a 69 px; el basico, a unos 19)
						var tiro: float = ab.forma_radio if ab.forma_radio > 0.0 else _pantalla.turno_mapa.alcance_de(_pantalla._player)
						for e2 in _pantalla._vivos():
							var dd2: float = _pantalla.turno_mapa.hueco_entre(_pantalla._player, e2)
							if dd2 > tiro:
								continue
							if dd2 < d_c:
								d_c = dd2
								cerca_c = e2
						if cerca_c != null:
							golpe_res.append(_resolver_golpe_hab(ab, cerca_c, i, manos, 1.0, " (remate en cruz: %s)" % cerca_c.nombre, m_golpe))
							if cerca_c not in tocados: tocados.append(cerca_c)
				AbilityData.AreaModo.SPLASH:
					# Principal al 100%, cada secundario x el % que toca (baja con la multitud si la
					# habilidad tiene decay). El total CRECE con cada enemigo tocado.
					var n_vivos_s: int = 0
					for t in objetivos:
						if t.is_alive(): n_vivos_s += 1
					var esc_sec: float = ab.secundario_para(n_vivos_s)
					for t in objetivos:
						if not t.is_alive():
							continue
						var esc: float = 1.0 if t == obj else esc_sec
						var etq: String = "" if t == obj else " (%s)" % t.nombre
						golpe_res.append(_resolver_golpe_hab(ab, t, i, manos, esc, etq, m_golpe))
						escala_por_obj[t] = maxf(float(escala_por_obj.get(t, 0.0)), esc)
						if t not in tocados: tocados.append(t)
				AbilityData.AreaModo.BARRIDO:
					# Todos reciben el golpe, pero x falloff^(n-1) con n = vivos alcanzados EN ESTE
					# golpe (se recalcula): si uno cae, n baja y el resto pega más fuerte.
					var vivos_alc: Array = objetivos.filter(func(c): return c.is_alive())
					var n: int = vivos_alc.size()
					var esc_b: float = pow(ab.area_falloff, maxi(0, n - 1))
					for t in vivos_alc:
						var etq2: String = "" if t == obj else " (%s)" % t.nombre
						golpe_res.append(_resolver_golpe_hab(ab, t, i, manos, esc_b, etq2, m_golpe))
						escala_por_obj[t] = maxf(float(escala_por_obj.get(t, 0.0)), esc_b)
						if t not in tocados: tocados.append(t)
				_:
					# SIN área. Un objetivo; si cae y la habilidad REDIRIGE, salta al siguiente vivo.
					var actual: Combatant = obj
					if not actual.is_alive() and ab.redirige_al_morir:
						actual = _siguiente_vivo(actual)
					if actual == null or not actual.is_alive():
						break   # nadie a quien pegar: los golpes que quedan se pierden
					golpe_res.append(_resolver_golpe_hab(ab, actual, i, manos, 1.0,
						"" if actual == obj else " (%s)" % actual.nombre, m_golpe))
					if actual not in tocados: tocados.append(actual)
			# Acumular y loguear los golpes resueltos, en orden.
			for r in golpe_res:
				total += r.dmg
				total_imbue += r.imbue
				if r.dmg > 0.0:
					mult_imbue = r.mult_imbue
				if r.conecto:
					conecto += 1
					# Y POR OBJETIVO, que es lo que decide luego a quien se le tiran los efectos: el
					# contador de arriba suma los aciertos contra CUALQUIERA, asi que no sirve para
					# saber si a ESTE le llego algo. Ver el bloque de efectos no-por-golpe.
					conecto_por_obj[r.c] = int(conecto_por_obj.get(r.c, 0)) + 1
					if ab.golpe_es_de_escudo(r.get("i", 0)):
						conecto_escudo[r.c] = true
				if r.crit:
					hubo_critico = true
					criticos_hab += 1
				if r.conecto:
					ultimo_golpeado = r.c
				mana_ganado_golpes += r.mana
				estados_log += r.estados
				# Token de ESTE golpe para el rastro del log (con su objetivo: si la habilidad toca a
				# varios, al final se le pega la etiqueta de a quien fue), y su daño a la cuenta
				# del objetivo para el reparto.
				rastro.append({"t": "falla" if r.evaded
					else ("💥" + _pantalla._n(r.dmg) if r.crit else _pantalla._n(r.dmg)), "c": r.c})
				dano_por_obj[r.c] = float(dano_por_obj.get(r.c, 0.0)) + r.dmg
				print("        " + r.linea)
			# Fin de la habilidad si, sin área ni redirección, el objetivo ya cayó (los que
			# sobran no saltan solos). En área/barrido seguimos: aún puede quedar gente viva.
			if not en_mapa and ab.area_modo == AbilityData.AreaModo.NINGUNO and not ab.redirige_al_morir \
					and not obj.is_alive():
				break
			# Si no queda NADIE vivo entre los objetivos, no hay a quién seguir pegando.
			if _pantalla._vivos().is_empty():
				break
		# Efectos NO por golpe: UNA tirada al final por cada objetivo VIVO AL QUE LE ENTRO ALGUN
		# GOLPE (golpe de escudo -> stun; Onda -> aturde+ralentiza a los que alcanzo de verdad).
		#
		# EL QUE ESQUIVA NO SE COME EL DEBUFF. Esto se preguntaba con el contador GLOBAL (`conecto`),
		# que suma los aciertos contra cualquiera, y se aplicaba a todo `tocados` -- y en `tocados`
		# entra cualquier enemigo BARRIDO por el area, esquive o no (los mete _resolver_golpe_hab
		# antes de saber si esquivo). Resultado: en un area contra tres bichos, si le acertabas a uno
		# solo, los otros dos se comian el aturdido igual sin haber sido tocados. Lo mismo con
		# redirige_al_morir. Ahora se mira acierto POR OBJETIVO, que es justo lo que ya hacia la rama
		# enemiga (_enemy_resolver_golpes lleva su `conecto` de uno en uno porque se llama por bicho).
		#
		# Vale para todos sin escribirlo dos veces: las acciones de los compas y de los otros
		# jugadores las resuelve el anfitrion por esta misma funcion (ver aplicar_accion_remota).
		if not ab.efectos_por_golpe:
			for t in tocados:
				if t.is_alive() and int(conecto_por_obj.get(t, 0)) > 0:
					# CON ESCUDAZO DE HUELLA PROPIA (Guardia rota), lo que aplica (el aturdido) es del escudo: solo a
					# quien se lo ha comido, no a todo el cono del tajo.
					if en_mapa and ab.forma_escudo_largo > 0.0 and not conecto_escudo.has(t):
						continue
					# "objetivo": aqui solo van los efectos que le lanzas AL RIVAL. Los buffs propios
					# se aplican una sola vez, justo debajo -- si fueran por este bucle, un area
					# contra tres bichos te daria el buff tres veces.
					estados_log += _tirar_efectos_habilidad(ab, t, hubo_critico, "objetivo",
						float(escala_por_obj.get(t, 1.0)), float(escala_por_obj.get(t, 1.0)))
			# EL TIRON (Desgarro): a los que les entro y siguen en pie. Se arrastran cuando se VEA el golpe.
			if en_mapa and not is_zero_approx(ab.tiron):
				for t in tocados:
					if t.is_alive() and int(conecto_por_obj.get(t, 0)) > 0:
						# (30/11, Embestida) CONTRA LA PARED / APLASTADO / CHOQUE EN CADENA: antes de moverlo, contra que se estampa
						# (01/12) y si se estampa contra otro (y no se aparta), el empujon se queda pegado a el ("desplaza").
						var choque: Dictionary = {}
						if ab.pared_aturde > 0.0 or ab.aplastado > 0.0 or ab.choque_cadena > 0.0 or ab.pared_extra > 0.0 \
								or ab.pared_mareo > 0 or ab.pared_enraiza > 0 or ab.bola_bolera > 0.0:
							choque = _pantalla.turno_mapa.tirones.choque_de_tiron(t, _pantalla._player, ab.tiron)
							estados_log += _estampar(ab, t, choque)
						_pantalla.turno_mapa.tirones.pedir_tiron(t, _pantalla._player, ab.tiron, null, choque.get("desplaza"))
						# Grande, le corta la carga que tenga; pequeño, le retrasa en la barra.
						var dsp: String = _pantalla.control_golpe.desplazado(t, ab.tiron, _pantalla._player)
						if dsp != "":
							_pantalla._set_log(dsp)
		criticos_ultima = criticos_hab
		_arbol_tras_golpes(ab, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0), criticos_hab,
			ultimo_golpeado, estados_log)
		grandes.tras_golpes(ab, _pantalla._player, obj, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0),
			en_mapa, estados_log)
		tiro.tras_golpes(ab, _pantalla._player, reparto_mapa, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0),
			en_mapa, estados_log)
		# Excelia: como el ataque, entrena la stat de su arma (por impacto medio, contra el principal).
		var pj_hab: PersonajeData = Game.estados_mapa.pj_de_combatant(_pantalla._player)
		Game.excelia.ganar_golpe(_pantalla._reto(obj, pj_hab) * _pantalla._player.motion_value, pj_hab, _pantalla._player)
		# Y si en la habilidad ha entrado algun CRITICO, entrena Agilidad igual que el basico: el
		# hueco lo encuentras igual con una habilidad que con un espadazo suelto. Antes esta rama
		# solo pagaba Fuerza, asi que a quien juega a base de habilidades —o sea, cualquiera en
		# cuanto tiene energia— la Agilidad no le subia por critear en toda la pelea.
		# Se paga UNA vez por habilidad aunque hayan criteado varios golpes (mismo criterio que la
		# esquiva de las habilidades enemigas) y con el mismo tope de peso que el basico.
		if hubo_critico:
			Game.excelia.ganar("agilidad", _pantalla._reto(obj, pj_hab)
				* minf(_pantalla._player.motion_value, Game.GAIN_AGILIDAD_CRIT_MV_MAX),
				Game.GAIN_AGILIDAD_CRITICO, Game.recolectar.RETO_MAX_FISICO, pj_hab)
		# (10/10, logs del 09/10: "0.00 de daño" justo cuando el enemigo se apartaba) Sin nadie en la huella, que lo diga.
		print("        total: %.2f de daño en %d golpe%s%s%s | EN -%.0f -> %.1f/%.1f%s" % [
			total, golpes, "" if golpes == 1 else "s",
			" | NO PILLA A NADIE (no queda nadie en su huella)" if tocados.is_empty() else "",
			_pantalla.magia._desglose_imbue(total, total_imbue, mult_imbue),
			0.0 if soltando else coste, _pantalla._player.current_energy, _pantalla._player.max_energy,
			"" if mana_ganado_golpes <= 0.0 else " | MP +%.1f -> %.1f/%.1f" % [
				mana_ganado_golpes, _pantalla._player.current_mp, _pantalla._player.max_mp]])
		# El maná que han repuesto los golpes se suma al del propio efecto de la habilidad
		# (mana_gain), que ya se aplico arriba: aqui solo se junta para el mensaje.
		mana_ganado += mana_ganado_golpes
		_pantalla.salidas._dps_add(ab.nombre, total)
		# Una habilidad = UN uso de imbuicion, traiga los golpes que traiga (si no, las
		# multi-golpe la fundirian de una). Las de utilidad pura (Canalizar) no la gastan.
		_pantalla.magia._gastar_imbue()
	else:
		# UTILIDAD PURA (dano_mult 0): no hay golpes, pero SI puede llevar efectos que le lanzas al
		# rival (un debuff sin daño). Sin esta rama se perdian: no hay acierto que comprobar, asi que
		# entran directos, y su propia `prob` decide.
		var sin_dano: Array = _objetivos_hab(ab, obj)
		if en_mapa:
			sin_dano = reparto_mapa.map(func(o): return o["c"])
		if ab.forma_a_aliados:
			sin_dano = []
		for t in sin_dano:
			if t != null and t.is_alive():
				estados_log += _tirar_efectos_habilidad(ab, t, false, "objetivo")

	# LA HUELLA NO PILLA A NADIE: el ataque se ve igual, dandole al aire (29/10, el jefe): el gesto, su sonido y su efecto
	# por el suelo (el que se fijo arriba), por el mismo camino que un golpe, tambien en los espejos.
	if en_mapa and reparto_mapa.is_empty() and reparto_escudo.is_empty() and not ab.forma_a_aliados:
		_pantalla.efectos.golpe_al_aire(_pantalla._player, ab, _pantalla.efectos._clave_sfx(ab))
	_pantalla.efectos.soltar_suelo()
	# BUFFS PROPIOS (en_objetivo = false): UNA vez por uso, pegue la habilidad o no.
	#
	# ESTO ESTABA DENTRO DEL `if ab.dano_mult > 0.0` y era un agujero de los gordos: las OCHO
	# habilidades de puro apoyo del jugador (Grito de aliento, Cobertura, Muro de aliados, Voz de
	# mando, Égida menor, Chispa vinculada, Guardia de carne, Velo umbrío) no aplicaban NADA. Se
	# gastaban la energía, salían en el log y no pasaba nada. La rama enemiga siempre lo hizo bien
	# (ver _enemy_use_ability: su llamada "self" va fuera del if/else de daño) — son funciones
	# espejo y se habian desincronizado justo aqui. Si se vuelve a tocar una, tocar la otra.
	# (24/11) SALIR DE LAS SOMBRAS: si esta habilidad ha pegado estando oculto con ese bonus, el sigilo se gasta (antes de
	# que esta misma, si es Desaparecer, ponga el nuevo).
	if total > 0.0:
		gastar_salir_de_sombras(_pantalla._player)
	estados_log += _tirar_efectos_habilidad(ab, obj, hubo_critico, "self")
	estados_log += _arbol_tras_usar(ab, obj, en_mapa, reparto_mapa)
	estados_log += _maza_tras_usar(ab, obj)
	estados_log += grandes.tras_usar(ab, _pantalla._player, en_mapa)   # (02/12) el Impulso, lo de al matar...
	estados_log += tiro.tras_usar(ab, _pantalla._player)

	if ab.bloqueo_turnos > 0:
		_pantalla._player_defending = true   # golpe de escudo: te deja en guardia
		# (26/11) LLEGAR CUBIERTO: y te dura turnos de mas.
		if ab.guardia_turnos_extra > 0:
			_pantalla._player.guardia_turnos_quedan = maxi(_pantalla._player.guardia_turnos_quedan, ab.guardia_turnos_extra)
	# (26/11) ESCUDO QUE DEVUELVE: hasta tu siguiente turno.
	if ab.escudo_contra_extra > 0.0:
		_pantalla._player.escudo_contra_extra = maxf(_pantalla._player.escudo_contra_extra, ab.escudo_contra_extra)
	# Postura de contraataque del estoque (KAN-57): entras en guardia hasta tu proxima accion.
	# Bajas velocidad (data-driven), esquivas mas y devuelves los golpes que esquivas (riposte).
	_pantalla.final_pelea._tras_habilidad = true   # (30/11) Doble entrada (Escolta): lo que abre el hueco ha sido una habilidad
	if ab.postura_contraataque:
		estados_log += poner_guardia(_pantalla._player, ab, true)
	# (26/11, espada corta) PRESTEZA (Cambio de ritmo): un estado para quien la usa.
	if ab.estado_propio >= 0 and not _pantalla._player.es_inmune(ab.estado_propio):
		_pantalla._player.apply_status(ab.estado_propio, ab.estado_propio_turnos, -1.0, 1, false, -1, ab.estado_propio_mult)
		estados_log.append("%s recibe %s" % [_pantalla._player.nombre, str(StatusEffects.def(ab.estado_propio).get("nombre", "?"))])
	# Foco arcano (Canalización): concede cargas que amplifican tus proximos hechizos.
	if ab.foco_cargas > 0:
		_pantalla._player.foco_cargas += ab.foco_cargas
	# Provocacion (escudo): pasas a atraer los golpes N turnos (ver _elegir_objetivo_enemigo).
	# OJO: va al MISMO nivel que el Foco, no dentro. Estuvo anidada por error y, como la
	# Provocacion no da cargas de Foco, no se aplicaba NUNCA.
	# EN EL MAPA, solo a los que pillo su huella (Combatant.provocados); si no pillo a nadie, no provoca.
	if ab.provoca_turnos > 0 and not (en_mapa and reparto_mapa.is_empty()):
		_pantalla._player.provocar_turnos = ab.provoca_turnos
		_pantalla._player.provocados = reparto_mapa.map(func(o): return o["c"]) if en_mapa else []
		# (30/11) LO DEL ARBOL DE LA PROVOCACION
		var pv: Combatant = _pantalla._player
		pv.prov_castigo = ab.prov_castigo
		pv.prov_ira = ab.prov_ira
		pv.prov_espinas = ab.prov_espinas
		pv.prov_escapa = ab.prov_escapa
		pv.prov_peso = ab.prov_peso
		pv.prov_castigados.clear()
		# DUELO: a UNO solo (el mas cerca de los que pilla; en la fila, al que apuntas), con el estado RETADO
		if ab.duelo:
			var candidatos: Array = pv.provocados if not pv.provocados.is_empty() else ([obj] if obj != null else [])
			var retado: Combatant = null
			var dmin: float = INF
			for c in candidatos:
				var dd: float = _pantalla.turno_mapa.pies_de(c).distance_to(_pantalla.turno_mapa.pies_de(pv)) if en_mapa else 0.0
				if c != null and (c as Combatant).is_alive() and dd < dmin:
					dmin = dd
					retado = c
			if retado != null:
				pv.provocados = [retado]
				retado.apply_status(StatusEffects.Id.RETADO, ab.provoca_turnos)
				var rt = retado.get_status(StatusEffects.Id.RETADO)
				if rt != null:
					rt.sumar_autor(pv, ab, ab.extras_de_estado(StatusEffects.Id.RETADO))
				estados_log.append("%s queda Retado" % _pantalla._etq(retado))
		# Y en SU tabla de amenaza te pone arriba del todo (el taunt de verdad).
		_pantalla.objetivos.provocar_amenaza(_pantalla._player, _pantalla._player.provocados)
	# COBERTURA (escudo grande, "Muro"): te plantas delante del aliado elegido. Va al MISMO nivel
	# que la Provocacion, no dentro de nada -- ver el aviso de ahi arriba, que a la Provocacion le
	# paso justo eso y no se aplicaba nunca.
	# La pareja se monta por LOS DOS LADOS y se rompe la anterior primero: solo se puede cubrir a
	# uno, y sin el _romper_cobertura de delante el aliado viejo se quedaba con un protegido_por
	# apuntando a alguien que ya cubre a otro.
	if ab.protege_turnos > 0:
		var a_cubrir: Combatant = _pantalla._hab_objetivo_aliado()
		if a_cubrir != null and a_cubrir != _pantalla._player:
			_pantalla.objetivos._romper_cobertura(_pantalla._player)
			_pantalla.objetivos._romper_cobertura(a_cubrir)   # y si a EL ya lo cubria otro, ese otro se queda libre
			_pantalla._player.protegiendo_a = a_cubrir
			a_cubrir.protegido_por = _pantalla._player
			_pantalla._player.proteger_turnos = ab.protege_turnos
			_pantalla._defendiendo[_pantalla._player] = true   # cubrir es tener el escudo alto: ver _begin_player_turn
			# (30/11) LO DEL ARBOL DEL MURO
			var pm: Combatant = _pantalla._player
			pm.muro_capa = pm.capa_escudo_nodo() * ab.guardia_capa_tamano
			pm.muro_relevo = ab.muro_relevo
			pm.muro_inamovible = ab.muro_inamovible
			pm.muro_no_cae = ab.muro_no_cae
			pm.muro_no_cae_usado = false
			if ab.muro_dos:   # DOS PROTEGIDOS: y el compañero mas cerca del elegido
				var mejor: Combatant = null
				var dmin: float = INF
				for al in _pantalla._aliados_vivos():
					if al == pm or al == a_cubrir or al.protegido_por != null:
						continue
					var dd: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(a_cubrir)) \
						if en_mapa else 0.0
					if (not en_mapa or dd <= ab.forma_rango) and dd < dmin:
						dmin = dd
						mejor = al
				if mejor != null:
					pm.protegiendo_b = mejor
					mejor.protegido_por = pm
					estados_log.append("cubre también a %s" % mejor.nombre)
			if ab.muro_coraza_cargas > 0:   # CORAZA DE MURO
				pm.apply_status(StatusEffects.Id.CORAZA_ALZADA, ab.protege_turnos)
				var cor = pm.get_status(StatusEffects.Id.CORAZA_ALZADA)
				if cor != null:
					cor.usos = ab.muro_coraza_cargas
					cor.sumar_autor(pm, ab, ab.extras_de_estado(StatusEffects.Id.CORAZA_ALZADA))
			# EN EL MAPA te pones a su lado, de donde le viene el enemigo.
			if en_mapa:
				_pantalla.turno_mapa.deslices.pedir_ponerse_delante(_pantalla._player, a_cubrir)
	# EN DEFENSA A LOS TUYOS (Voto de guardia): en el mapa, los de la huella; en la fila, todo el grupo.
	if ab.defensa_a_aliados:
		var a_defender: Array = []
		if _aliados_mapa != null:
			a_defender = _aliados_mapa
		else:
			a_defender.assign(_pantalla._aliados_vivos())
		for al in a_defender:
			_pantalla.acciones._poner_en_defensa(al)
		if not a_defender.is_empty():
			estados_log.append("en guardia: %s" % ", ".join(a_defender.map(func(x): return x.nombre)))
	# CIERRAN FILAS (Muro de aliados): los de la huella se arriman un paso al que la lanza.
	if ab.junta_aliados > 0.0 and _aliados_mapa != null:
		for al in _aliados_mapa:
			if al != _pantalla._player and al.is_alive():
				_pantalla.turno_mapa.deslices.pedir_juntar(al, _pantalla._player, ab.junta_aliados)
	# IMBUICION DESDE EL ARMA (el veneno de la daga). Reutiliza la misma maquinaria que los Filos:
	# se gasta 1 carga por ATAQUE, aguanta entre combates y se ve en el mismo chip. OJO: aplicar_imbue
	# SUSTITUYE, asi que envenenar la daga te quita el Filo o el Manto que llevaras -- hay una sola
	# ranura de imbuicion, y es a proposito.
	if ab.es_imbuicion():
		# El TIER que cuenta: el del arma (el tipo de veneno). (30/11) Dosis cargadas ya no sube el tier: corre su fila de
		# dosis (AbilityData.imbue_reparto_con), que subir el tier en los pares metia el veneno del tramo siguiente.
		var tier_i: int = _tier_arma_activa()
		var reparto_i: Array = ab.imbue_reparto_con(tier_i, ab.imbue_peldano)
		var quienes: Array = [_pantalla._player]
		# COMPARTIR EL FRASCO: tambien el aliado vivo mas cercano (en el mapa; fuera, el primero que no sea el), con menos ataques.
		if ab.imbue_comparte_usos > 0:
			var cerca_a: Combatant = null
			var d_min: float = INF
			for al in _pantalla._aliados_vivos():
				if al == _pantalla._player:
					continue
				var dd: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(_pantalla._player))
				if dd < d_min:
					d_min = dd
					cerca_a = al
			if cerca_a != null:
				quienes.append(cerca_a)
		for q in quienes:
			q.aplicar_imbue(ab.imbue_elemento, ab.imbue_pct, ab.imbue_usos if q == _pantalla._player else ab.imbue_comparte_usos,
				false, ab.imbue_estado, ab.imbue_prob, Elementos.INTENSIDAD_IMBUIDO,
				ab.imbue_prob_doble, ab.imbue_por_destreza, 1.0, false,
				reparto_i.size() if not reparto_i.is_empty() else -1, reparto_i)
			# lo de su arbol (aplicar_imbue lo deja a lo normal)
			if ab.imbue_estado == StatusEffects.Id.VENENO:
				q.imbue_veneno_nivel = StatusEffects.veneno_de_tier(tier_i)
			q.imbue_fuerza = ab.imbue_fuerza
			q.imbue_acido = ab.imbue_acido
			q.imbue_con_sangre = ab.imbue_con_sangre
			q.imbue_revienta = ab.imbue_revienta
			q.imbue_senal = ab.imbue_senal
			q.imbue_aviva = ab.imbue_aviva
			estados_log.append("el arma de %s puede causar %s durante %d ataques" % [q.nombre,
				StatusEffects.veneno_nombre(null, q.imbue_veneno_nivel) if q.imbue_veneno_nivel > 0
				else str(StatusEffects.def(ab.imbue_estado).get("nombre", "?")), q.imbue_usos])
	# LIMPIAR DEBUFFS: a un aliado elegido (Purificar) o a todo el grupo (el area del baston).
	if ab.limpia_debuffs > 0:
		# Sin ternario a proposito: _aliados_vivos() devuelve Array[Combatant] y la otra rama un
		# Array pelado, y GDScript avisa de que los dos lados no son del mismo tipo.
		# EN EL MAPA el de grupo (Viento limpio, 26/09) solo limpia a los que pilla su cono.
		var a_limpiar: Array = []
		if ab.objetivo_aliado == AbilityData.Objetivo.GRUPO and _aliados_mapa != null:
			a_limpiar = _aliados_mapa
		elif ab.objetivo_aliado == AbilityData.Objetivo.GRUPO:
			a_limpiar.assign(_pantalla._aliados_vivos())
		else:
			a_limpiar.append(_pantalla._hab_objetivo_aliado())
		for al in a_limpiar:
			var quitados: Array = al.limpiar_debuffs(ab.limpia_debuffs)
			if not quitados.is_empty():
				estados_log.append("%s se quita %s" % [al.nombre, ", ".join(quitados)])
	# (24/11) EJECUCION: si ha derribado a alguien, vuelve a estar lista ya.
	if ab.recarga_al_matar and _bajas_hab > 0:
		_pantalla._player.ability_cooldowns[ab] = 0
		estados_log.append("%s vuelve a estar lista" % ab.nombre)
	# (24/11) GOLPE Y FUERA: tras clavarla, un salto hacia atras (como el Sorbo de la Vidriada enemigo).
	if ab.se_aparta > 0.0 and total > 0.0 and not _pantalla._espejo and obj != null:
		_pantalla.turno_mapa.impactos.pedir_retirada(_pantalla._player, obj, ab.se_aparta)
	# RECORTE DE COOLDOWNS: a las OTRAS habilidades, nunca a la suya (ver AbilityData).
	if ab.reduce_cooldowns > 0:
		var destrabadas: int = _pantalla._player.reducir_cooldowns(ab.reduce_cooldowns, ab)
		estados_log.append("las demás habilidades se recargan %d turno%s antes%s" % [ab.reduce_cooldowns,
			"" if ab.reduce_cooldowns == 1 else "s",
			"" if destrabadas == 0 else " (%d ya disponible%s)" % [destrabadas, "" if destrabadas == 1 else "s"]])

	# ---- Mensaje al jugador ----
	# Con daño van DOS lineas: el RASTRO (que hizo cada golpe) y el REPARTO (cuanto se llevo cada
	# uno y el total). Un "0 de daño (2 golpes)" no decia si habias fallado, esquivado o pegado a
	# un muerto. Mismo criterio que los hechizos (ver _log_hechizo): nunca una linea por golpe,
	# que el log solo tiene LOG_MAX.
	var msg: String
	if en_mapa and reparto_mapa.is_empty() and reparto_escudo.is_empty() and not ab.forma_a_aliados:
		# La huella no rozo a nadie: el golpe da en el suelo (la regla que dio el usuario para la magia,
		# y que vale igual aqui: si se han ido, mala suerte).
		msg = ("%s usa %s, pero golpea el suelo: no alcanza a nadie." if ab.dano_mult > 0.0
			else "%s usa %s, pero no hay ningún enemigo a su alcance.") % [_pantalla._player.nombre, ab.nombre]
	elif ab.dano_mult > 0.0:
		var titulo: String = ab.nombre if tocados.size() > 1 else "%s → %s" % [ab.nombre, _pantalla._etq(obj)]
		var sin_dar: String = "… falla el golpe." if rastro.size() == 1 else "… falla los %d golpes." % rastro.size()
		msg = _pantalla.magia._log_desglose(titulo, rastro, tocados, dano_por_obj, total, sin_dar,
			_pantalla.magia._desglose_imbue(total, total_imbue, mult_imbue))
	else:
		# Lo que se echa encima, en la misma frase: "usa Grito de aliento y recibe Ánimo" (06/11, igual que los bichos;
		# antes "usa Grito de aliento.  Daniel recibe Ánimo.").
		# Solo si es SOLO suyo: un buff de grupo va entero en una frase ("Daniel, Dasui y Coco reciben Furia").
		var yo_recibo: String = "%s recibe " % _pantalla._player.nombre
		var propios: Array = []
		var otros_reciben: bool = false
		for s in estados_log:
			if String(s).begins_with(yo_recibo):
				propios.append(String(s).trim_prefix(yo_recibo))
			elif String(s).contains(" recibe "):
				otros_reciben = true
		if otros_reciben:
			propios.clear()
		else:
			estados_log = estados_log.filter(func(s): return not String(s).begins_with(yo_recibo))
		msg = "%s usa %s%s." % [_pantalla._player.nombre, ab.nombre,
			"" if propios.is_empty() else " y recibe " + ", ".join(propios)]
	if mana_ganado > 0.0:
		msg += "  Recupera %s de maná. 🔷" % _pantalla._n(mana_ganado)
	if not estados_log.is_empty():
		msg += _pantalla._frase_estados(estados_log)
	if ab.bloqueo_turnos > 0:
		msg += "  🛡️ En guardia."
	if ab.postura_contraataque:
		msg += "  🤺 En guardia (contraataque al esquivar)."
	if ab.foco_cargas > 0:
		msg += "  🔮 Foco arcano: %d cargas (+%d%% de daño a los próximos hechizos)." % [
			_pantalla._player.foco_cargas, roundi(Combatant.FOCO_BONUS * 100.0)]
	if ab.provoca_turnos > 0:
		msg += "  🎯 Provocas %d turnos: los enemigos irán más a por ti." % ab.provoca_turnos
	_pantalla._set_log(msg)
	# LAS QUE NO PEGAN TAMBIEN SE VEN. Una habilidad con dano_mult 0 no entra en el reparto de golpes,
	# o sea que NO PASA POR _fx_golpe EN SU VIDA: sin esto, el Filo emponzoñado se aplicaria en
	# silencio y sin dibujo. Es la gemela de la llamada que ya hacia la rama enemiga (ver _fx_adorno
	# y _enemy_use_ability): el mismo agujero, en el otro bando.
	#
	# VA AQUI ABAJO Y NO ARRIBA, y no da igual: el COLOR del adorno sale de lo que el personaje lleve
	# puesto en ese instante (ver _color_golpe), y la imbuicion se aplica en este mismo bloque de
	# efectos. Pintandolo antes, el Filo emponzoñado salia de acero -- el bote gris, el liquido gris y
	# la hoja sin cambiar de color-- porque todavia no se habia envenenado nada.
	_pantalla.enemigos.adornos._fx_adorno(_pantalla._player, ab, _pantalla._objetivo())
	# Y LO QUE TE ECHAS TU ENCIMA (el Voto de guardia: pegas Y te cubres). Va aparte del adorno
	# porque estas SI hacen daño, asi que su dibujo de golpe ya se ha pintado sobre el enemigo.
	# (En el mapa, las que ya tienen su efecto nuevo -- suelo_roto -- no sacan su dibujo viejo encima: el
	# martillo gigante en alto del Martillo de guerra salia al soltarlo y tapaba al personaje.)
	if not (en_mapa and ab.suelo_roto >= 0):
		_pantalla.enemigos.adornos._fx_sobre_mi(ab)
	# EL SET FILO DE AIRE: la forma alargada, a quien la normal no ha tocado.
	if en_mapa:
		var ya: Array = reparto_mapa.map(func(d): return d["c"])
		for v in filo_de_aire(_pantalla._player, ab, ya, obj):
			if not tocados.has(v):
				tocados.append(v)
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	# A TODOS los alcanzados, no solo al objetivo principal (misma regla que la magia de area).
	# _tras_accion_jugador_varios es el UNICO camino que llama a _morir_enemigo, asi que rematando
	# solo a 'obj' un enemigo que cayera como objetivo SECUNDARIO (area) o REDIRIGIDO no se apagaba
	# nunca: se quedaba con el recuadro de vivo, los chips de sus estados congelados a la vista y su
	# marca en la barra de turnos, pero sin poder atacarlo. Como todas las habilidades que alcanzan
	# a secundarios llevan estado, parecia un bug "de los debuffs".
	_aliados_mapa = null   # ya se ha usado (tambien el adorno): que no lo lea nada que no sea de esta accion
	_pantalla.final_pelea._tras_accion_jugador_varios(tocados if not tocados.is_empty() else [obj])


# Tira los efectos de una habilidad sobre 'objetivo' (cada uno con su prob y la resistencia a
# estados del rival). El objetivo va por PARAMETRO, y es el que capturo la accion al lanzarse:
# asi los estados caen sobre el mismo bicho que esta recibiendo los golpes.
# Devuelve los NOMBRES de los que prenden.
# Tira los efectos de una habilidad TUYA. Espejo de _enemy_tirar_efectos, con el que tiene que
# mantenerse a la par: durante mucho tiempo esta rama ignoraba en_objetivo y mandaba TODO al
# enemigo, asi que un auto-buff en un arma se lo quedaba el bicho.
#
#   filtro: "todos" | "objetivo" (solo lo que va al rival) | "self" (solo los buffs propios).
#           Un area llama con "objetivo" por cada enemigo tocado y con "self" UNA sola vez, para
#           que el buff propio no se aplique una vez por bicho.
#   escala_prob / escala_mag: < 1.0 en los SECUNDARIOS de un area. Salen de la FRACCION DE DAÑO que
#           ha encajado ese objetivo, no de un numero a mano: si encaja el 40% del golpe, tiene el
#           40% de la probabilidad. Asi al tocar area_secundario esto se ajusta solo.
# ============================================================
#  EL SET FILO DE AIRE (05/11, la segadora; plan elegant-popping-firefly)
# ============================================================
# Tras un golpe DE ARMA de 'p' (una habilidad 'ab', o el basico con ab = null): la misma forma, ALARGADA, y un corte de
# VIENTO de runa_filo_dano x su golpe a cada enemigo que la alargada toca y la normal NO ('ya'). Cono y circulo: radio
# +runa_filo_mas; linea: +runa_filo_linea de largo; un golpe a uno (o sin forma): una linea de runa_filo_detras px detras
# de 'obj'. Una vez por habilidad. Solo en el mapa y quien lleva la pelea. Devuelve a quien le ha dado (para rematarlos).
const FILO_ANCHO := 18.0


# LA FORMA ALARGADA del Filo de aire: cono y circulo +runa_filo_mas de radio, linea +runa_filo_linea de largo, con la misma
# direccion y lo demas de la normal (de ahi arrancan los giros y los barridos). null si no es una de esas.
static func forma_alargada(f, p: Combatant):
	if f == null or p == null:
		return null
	var f2 = null
	match f.tipo:
		CombatFormas.Tipo.CONO:
			f2 = CombatFormas.cono(f.origen, f.dir, f.radio * (1.0 + p.runa_filo_mas), f.apertura)
		CombatFormas.Tipo.CIRCULO:
			f2 = CombatFormas.circulo(f.centro, f.radio * (1.0 + p.runa_filo_mas))
		CombatFormas.Tipo.LINEA:
			f2 = CombatFormas.linea(f.origen, f.dir, f.largo * (1.0 + p.runa_filo_linea), f.ancho)
	if f2 != null:
		f2.dir = f.dir
		f2.origen = f.origen
		f2.dentro = f.dentro
		f2.tramos = f.tramos
		f2.cunas = f.cunas
	return f2

# LO QUE LA HABILIDAD 'ab' DE 'p' LE HARIA A 'v' si fuera su objetivo (06/11, el Filo de aire): sus golpes contra UNO,
# con el plan de manos y de escudo, cada uno con su esquiva y su critico, x dano_mult, el multiplicador del golpe, la
# municion y el Daño de habilidades (lo mismo que _resolver_golpe_hab, sin escudos de subditos ni efectos). Sin habilidad
# (el basico), un golpe de arma. -1 si los esquiva todos. 'sin_esquiva' (01/12): la esquiva ya se ha tirado aparte (el
# estampado) o no toca.
func dano_de_habilidad_contra(p: Combatant, ab: AbilityData, v: Combatant, sin_esquiva: bool = false) -> float:
	if ab == null:
		var rb: Dictionary = StatsMath.resolve_attack(p, v, _pantalla.pasivas_mult.enemigo_defiende(v, p))
		return -1.0 if rb.get("evaded", false) else float(rb["damage"])
	var idxs: Array = p.ability_hand_indices(ab)
	var manos: int = maxi(1, idxs.size())
	var golpes: int = ab.num_golpes(manos, 1)
	var plan: Array = ab.plan_golpes(golpes, manos)
	var total: float = 0.0
	var alguno: bool = false
	for i in golpes:
		if not idxs.is_empty():
			p.set_active_hand(idxs[mini(int(plan[i]["hand"]), idxs.size() - 1)])
		var atk_ov: float = p.atk_escudo() if ab.golpe_es_de_escudo(i) else -1.0
		# (01/12) MANO SEGURA tambien aqui: sin esto, el Choque en cadena / Aplastado / Filo de aire de una habilidad que no
		# falla se podian esquivar (la prueba de la Embestida fallaba 1 de cada 5).
		var r: Dictionary = StatsMath.resolve_attack(p, v, _pantalla.pasivas_mult.enemigo_defiende(v, p), atk_ov, ab.crit_extra,
			ab.penetracion_extra, not ab.infalible and not sin_esquiva)
		if r.get("evaded", false):
			continue
		alguno = true
		total += float(r["damage"]) * ab.dano_mult * float(plan[i]["mult"]) * _mult_mun * (1.0 + p.runa_dano_hab)
	return total if alguno else -1.0

func filo_de_aire(p: Combatant, ab: AbilityData, ya: Array, obj: Combatant) -> Array:
	var out: Array = []
	if p == null or p.runa_filo_dano <= 0.0 or _pantalla._espejo \
			or not _pantalla._aliados.has(p) or not p.is_alive():
		return out
	if ab != null and (ab.dano_mult <= 0.0 or ab.forma_a_aliados or ab.es_magico):
		return out
	var t = _pantalla.turno_mapa
	var nuevos: Array = []
	var f = t.formas_golpe.forma_de(ab, p, t.apunte) if ab != null and int(ab.forma) >= 0 else null
	var f2 = forma_alargada(f, p) if f != null else null
	if f2 != null:
		for e in _pantalla._vivos():
			if not ya.has(e) and not (e as Combatant).no_elegible() and t.cuerpo_de(e) != null and f2.toca(t.bulto_de(e)):
				nuevos.append(e)
	elif obj != null and t.cuerpo_de(obj) != null:
		for e in t.charcos.en_linea_detras(p, obj, p.runa_filo_detras, FILO_ANCHO):
			if not ya.has(e) and not (e as Combatant).no_elegible():
				nuevos.append(e)
	var partes: Array = []
	# SE PINTA CON EL GOLPE DE SU ARMA, tenido de viento (CombatTactico._on_dibujo_mapa lo reconoce por el elemento).
	var est: int = _pantalla.efectos._estilo_de_habilidad(ab, p)
	for e in nuevos:
		var v: Combatant = e
		# (06/11, lo pidio el jefe) De LO QUE LA HABILIDAD LE HARIA, no de un basico: una habilidad cara y fuerte
		# alarga un corte fuerte.
		var base: float = dano_de_habilidad_contra(p, ab, v)
		if base < 0.0:
			_pantalla.efectos._fx_golpe(p, v, 0.0, false, true, Elementos.Elemento.VIENTO, est, 0.7, false)
			partes.append("%s lo esquiva" % _pantalla._etq(v))
			continue
		var mult: float = Elementos.mult_recibido(Elementos.Elemento.VIENTO, v)
		var d: float = maxf(0.1, base * p.runa_filo_dano * mult)
		v.take_damage(d)
		_pantalla.efectos._fx_golpe(p, v, d, false, false, Elementos.Elemento.VIENTO, est, 0.7, false,
			"", AbilityData.Gesto.AUTO, null, 0, mult)
		_pantalla.pasivas_mult._apuntar_dano(v, d, p)
		out.append(v)
		partes.append("%s %s" % [_pantalla._etq(v), _pantalla._n(d)])
	if not partes.is_empty():
		_pantalla._update_hp()
		_pantalla._log_extra("💨 Filo de aire: el corte de %s sigue de largo (%s)" % [p.nombre, ", ".join(partes)])
	return out


func _tirar_efectos_habilidad(ab: AbilityData, objetivo: Combatant, fue_critico: bool = false,
		filtro: String = "todos", escala_prob: float = 1.0, escala_mag: float = 1.0) -> Array:
	var out: Array = []
	for a in ab.efectos:
		if a.estado < 0:
			continue
		if a.solo_crit and not fue_critico:
			continue   # efecto reservado al critico (p.ej. 2o sangrado de la Punalada)
		var al_enemigo: bool = a.en_objetivo
		if filtro == "objetivo" and not al_enemigo:
			continue
		if filtro == "self" and al_enemigo:
			continue
		# A QUIEN cae. Los buffs propios pueden ir a todo el grupo (grito del tanque) o a UN aliado
		# que has elegido tu (Égida menor, Chispa vinculada): eso lo sabe _hab_objetivo_aliado, que
		# devuelve al que lanza cuando la habilidad no pregunta por nadie. Antes ponia `_player` a
		# pelo, asi que el escudo que le echabas al tanque te lo quedabas tu.
		var destinos: Array = []
		if al_enemigo:
			destinos.append(objetivo)
		elif a.a_todo_el_grupo:
			for al in (_aliados_mapa if _aliados_mapa != null else _pantalla._aliados_vivos()):
				destinos.append(al)
		elif _aliados_mapa != null and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO \
				and _pantalla._hab_aliado == null:
			pass   # en el mapa, apuntada a uno de los tuyos que ya no estaba: no se cae al que la lanza
		elif ab.sigue_al_aliado:
			# La Escolta: el estado es TUYO (entras tu detras); el elegido es a quien sigues.
			var seguido: Combatant = _pantalla._hab_objetivo_aliado()
			if seguido != null and seguido != _pantalla._player:
				destinos.append(_pantalla._player)
				_pantalla._player.escoltando_a = seguido
		else:
			destinos.append(_pantalla._hab_objetivo_aliado())
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		for d in destinos:
			if d == null or not d.is_alive() or d.es_inmune(a.estado):
				if al_enemigo and d != null and d.is_alive():
					_pantalla.control_golpe.aviso_inmune(d, _pantalla._player)
				continue
			# Solo lo que le LANZAS a alguien se resiste; un buff tuyo siempre prende (igual que
			# en los hechizos, ver _aplicar_estado_hechizo).
			var p: float = ab.prob_de_efecto(a) if ab != null else a.prob   # (25/11) la que le pongan los nodos
			# (02/12) RUGIDO DE RACHA (Grito de guerra): si este grito llena la racha, su primer estado entra seguro
			var seguro: bool = al_enemigo and grandes.prob_segura and ab != null and not ab.efectos.is_empty() and a == ab.efectos[0]
			if al_enemigo:
				# ATURDIR: la probabilidad de la habilidad es solo la BASE; encima suma el aturdir
				# del ARMA (que ya viene con Peso y rareza aplicados, ver Game.ficha._hand_from). Sin esto,
				# mejorar Peso no le hacia nada a Golpe sismico ni a Aplastamiento.
				var base: float = p
				if a.estado == StatusEffects.Id.ATURDIDO:
					if _sin_aturdir_ahora:
						continue   # (01/12) Golpe demoledor: a los de alrededor no los aturde, solo al del centro
					base += _pantalla._player.aturdir_base + _pantalla._player.aturdir_de_estados()
				# Y de ahi a la puerta comun, como todo lo demas: la resistencia del bicho al control,
				# su afinidad y el estado Rayo entran ya dentro (ver Combatant.resist_estados).
				p = StatusEffects.prob_final(base * escala_prob * (ab.efectos_prob_mult if ab != null else 1.0),
					_pantalla._player, d, a.estado)
				if seguro:
					p = 1.0
			# CADA CARGA SU TIRADA (Arteria): las cargas de mas que le da el arbol tiran cada una por su cuenta.
			var cargas: int = maxi(1, a.stacks)
			var por_carga: bool = al_enemigo and ab != null and ab.efectos_cargas_extra > 0
			if por_carga:
				cargas += ab.efectos_cargas_extra
				var entran: int = 0
				for _k in cargas:
					if randf() < p:
						entran += 1
				if entran == 0:
					continue
				cargas = entran
			elif randf() >= p:
				continue
			# (10/10) del golpe REAL que le acaba de entrar (ya lleva su escala); si no viene de un golpe, como siempre
			var mag_real: float = StatusEffects.magnitud_del_golpe(int(a.estado), d if al_enemigo else null,
				float(a.fraccion_golpe)) if a.magnitud < 0.0 else -1.0
			var mag: float = mag_real if mag_real >= 0.0 else StatusEffects.app_magnitude(a, _pantalla._player.atk(),
				_pantalla._player.motion_value,
				_pantalla._player.atk() * (ab.dano_mult if ab != null and ab.dano_mult > 0.0 else 1.0)) * escala_mag
			# (02/12) HERIDA QUE NO CIERRA (Segar): lo que hace por turno, x esto
			if ab != null and ab.efectos_mag_de.has(int(a.estado)) and mag > 0.0:
				mag *= float(ab.efectos_mag_de[int(a.estado)])
			# N stacks por tirada, igual que la rama enemiga. Antes se aplicaba siempre 1 e
			# ignoraba a.stacks: la primera habilidad que lo use tiene que funcionar sin acordarse.
			# DOS MENTES: un aturdir que pilla un area le da a las dos cabezas.
			d.aturdir_en_area = ab != null and (ab.es_area() or (ab.forma >= 0 and not ab.forma_solo_primero))
			# (24/11) SOMBRA LARGA: los estados que se pone quien la usa duran mas.
			var turnos_a: int = a.turns
			# (25/11) HERIDA QUE SE ABRE: los que causa a los enemigos, turnos de mas.
			if al_enemigo and ab != null and ab.efectos_turnos_enemigo > 0:
				turnos_a = (a.turns if a.turns > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + ab.efectos_turnos_enemigo
			# (03/12) DE UN TIRON (Virote de clavo): su Sangrado tiene que aguantar mas que el Enraizado que lo arranca.
			if al_enemigo and ab != null and ab.clav_tiron and int(a.estado) == StatusEffects.Id.SANGRADO:
				turnos_a = (turnos_a if turnos_a > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + AbilityData.TIRON_SANGRA
			if not al_enemigo and ab != null and ab.efectos_turnos_extra > 0:
				turnos_a = (a.turns if a.turns > 0 else int(StatusEffects.def(a.estado).get("turns", 1))) + ab.efectos_turnos_extra
			for _s in cargas:
				d.apply_status(a.estado, _pantalla._player.runa_turnos(a.estado, turnos_a), _pantalla._player.runa_mag(a.estado, mag, d), 1, false, a.cap,
					ab.mult_de_efecto(a) if ab != null else a.mult)
			# (02/12) AL ENTRARLE ESE ESTADO (El miedo debilita, Pierden la guardia; Alimentarse del miedo, Sangre que alimenta).
			if al_enemigo and ab != null and int(a.estado) == ab.al_entrar_estado and d.has_status(int(a.estado)) \
					and not d.ultimo_control_cargas:
				if ab.al_entrar_pone >= 0 and not d.es_inmune(ab.al_entrar_pone):
					d.apply_status(ab.al_entrar_pone, ab.al_entrar_turnos)
					out.append("·" + str(StatusEffects.def(ab.al_entrar_pone).get("nombre", "?")))
				if ab.al_entrar_cura > 0.0:
					_pantalla._player.heal(ab.al_entrar_cura * _pantalla._player.max_hp)
			# (26/11, espada corta) APROVECHAR EL HUECO: energia por cada enemigo al que le entra el estado de la habilidad.
			if al_enemigo and ab != null and ab.energia_por_estado > 0.0 and not ab.efectos.is_empty() and a == ab.efectos[0]:
				_pantalla._player.regen_energy(ab.energia_por_estado * _pantalla._player.max_energy)
				out.append("%s recupera %d de energía" % [_pantalla._player.nombre,
					roundi(ab.energia_por_estado * _pantalla._player.max_energy)])
			# (26/11) ESTADO CON NOMBRE PROPIO: lleva dentro quien lo puso, con que habilidad y lo de sus nodos (Instance.extras).
			if ab != null and bool(StatusEffects.def(a.estado).get("con_extras", false)):
				var inst_e = d.get_status(int(a.estado))
				if inst_e != null:
					inst_e.sumar_autor(_pantalla._player, ab, ab.extras_de_estado(int(a.estado)))
			# ORDEN DE ATAQUE (Señalar el hueco): al señalado se le quita el sigilo.
			if al_enemigo and ab != null and int(a.estado) == StatusEffects.Id.HUECO_SENALADO:
				if ab.marca_orden:
					for sg in [StatusEffects.Id.SIGILO, StatusEffects.Id.VELO_HUMO, StatusEffects.Id.EN_SOMBRAS]:
						if d.has_status(sg):
							d.quitar_estado(sg)
							out.append("%s queda a la vista" % d.nombre)
			# PRESA FACIL (Corte de tendones): los Desjarretados de ESTE corte se cuentan juntos (Instance.vinculo).
			if al_enemigo and ab != null and int(a.estado) == StatusEffects.Id.DESJARRETADO and ab.presa_facil > 0.0:
				if not _presas.has(d):
					_presas.append(d)
				var inst_p = d.get_status(StatusEffects.Id.DESJARRETADO)
				if inst_p != null:
					inst_p.vinculo = _presas
			# (25/11) TEMBLOR (Punzada): su Nervio tocado le baja tambien el critico (en SU copia del estado, como el Oportunista).
			if al_enemigo and ab != null and ab.debil_quita_critico > 0.0 and int(a.estado) == StatusEffects.Id.NERVIO_TOCADO:
				var inst = d.get_status(StatusEffects.Id.NERVIO_TOCADO)
				if inst != null:
					var dd: Dictionary = (inst.d as Dictionary).duplicate()
					dd["crit_flat"] = -ab.debil_quita_critico
					inst.d = dd
			# "·" = causado al golpeado (CombatPantalla._frase_estados lo junta en "Causa X"). El buff que se pone el que la
			# usa y se llama como ella (Guardia de carne) no se repite: "usa Guardia de carne" ya lo dice.
			if al_enemigo and int(a.estado) == StatusEffects.Id.ATURDIDO and d.has_status(StatusEffects.Id.ATURDIDO) \
					and not d.ultimo_control_cargas:
				_aturdio_hab = true
				out.append_array(animo_por_aturdir(_pantalla._player))
			if al_enemigo:
				# (01/12) un control que solo ha llenado parte de su barra: lo que lleva, no "Causa Aturdido"
				out.append("·" + (d.texto_barra(int(a.estado)) if d.ultimo_control_cargas else nom))
			elif not (d == _pantalla._player and ab != null and nom == ab.nombre):
				out.append("%s recibe %s" % [d.nombre, nom])
	# (25/11) CLAVADO / CLAVARLO: si queda con el estado de la habilidad (Nervio tocado, Desjarretado), una tirada de Enraizado 1
	# turno (con su escala, como los demas estados).
	if filtro != "self" and ab != null and ab.enraiza_si_lento > 0.0 and objetivo != null and objetivo.is_alive() 			and not ab.efectos.is_empty() and ab.efectos[0] != null and objetivo.has_status(int(ab.efectos[0].estado)) and not objetivo.es_inmune(StatusEffects.Id.ENRAIZADO) 			and randf() < StatusEffects.prob_final(ab.enraiza_si_lento * escala_prob, _pantalla._player, objetivo,
				StatusEffects.Id.ENRAIZADO):
		objetivo.apply_status(StatusEffects.Id.ENRAIZADO, 1)
		out.append("·" + str(StatusEffects.def(StatusEffects.Id.ENRAIZADO).get("nombre", "?")))
	return out
