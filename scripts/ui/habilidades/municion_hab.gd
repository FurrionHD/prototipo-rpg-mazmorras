# ============================================================
# MUNICION Y UNTURAS: soltar la carga, cargar flechas/virotes, untar el filo y los tiros
# (tema de combat_habilidades.gd: combat.habilidades.municion_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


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
		_pantalla.espejo.peticiones_red._pedir_a_remoto(dueno, {"tipo": "soltar", "nombre": ab.nombre})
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
	if seq != 0 and seq == _pantalla.espejo.volcado_red._seq_contestada:
		_pantalla._traza_add("me repiten la carga #%d, que YA conteste: la ignoro" % seq)
		return
	if seq != 0:
		_pantalla.espejo.volcado_red._seq_espejo = seq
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
		_pantalla.espejo.volcado_red._responder_al_anfitrion({"tipo": "soltar", "obj": _pantalla._target_idx})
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
	_hab._usar_habilidad(ab, true)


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
		b.tooltip_text = "Carga hasta %d.\n\n%s" % [ab.cargar_municion, md.descripcion]
		b.pressed.connect(_cargar.bind(ab, md))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, lista.size(), _hab._accion_habilidad)

# Saca la municion de MI bolsa y la carga. En el espejo, la bolsa es la mia: se saca aqui y al anfitrion solo le
# viaja que y de que calidades (como la pocion).
func _cargar(ab: AbilityData, md: MunicionData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER and not _pantalla._espejo:
		return
	# (04/12, SALA DUENA) En el espejo la municion la saca la SALA de tu bolsa (peticiones_red "cargar"): aqui solo
	# se mira que tengas.
	if _pantalla._espejo:
		if Game.bolsa.unidades(md) <= 0:
			return
		_pantalla.espejo.volcado_red._responder_al_anfitrion({"tipo": "cargar", "ruta": md.resource_path,
			"hab": ab.resource_path})
		return
	var cals: Array = Game.consumo.sacar_municion_de_bolsa(md, ab.cargar_municion)
	if cals.is_empty():
		return
	aplicar_carga(ab, md, cals)

# Quien lleva la pelea la pone en el combatiente. NO acaba el turno (03/10): se apunta como preparacion hecha y se
# vuelve a pedir la accion, ya recortada (ver combat._preps_turno).
func aplicar_carga(ab: AbilityData, md: MunicionData, cals: Array) -> void:
	var p: Combatant = _pantalla._player
	p.cargar_municion(md, cals)
	_pantalla._set_log("🏹 %s carga %d × %s." % [p.nombre, cals.size(), md.nombre.to_lower()])
	_gesto_preparar(p, &"cargar")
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
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, lista.size(), _hab._accion_habilidad)

# Gasta el frasco de MI bolsa y la unta. En el espejo, la bolsa es la mia: se gasta aqui y al anfitrion solo le
# viaja cual (como la pocion).
func _untar(ab: AbilityData, cons: ConsumableData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER and not _pantalla._espejo:
		return
	# (04/12) En el espejo la untura la gasta la SALA (peticiones_red "untar"): aqui solo se mira que la tengas.
	if _pantalla._espejo:
		if int(Game.consumables.get(cons, 0)) <= 0:
			return
		_pantalla.espejo.volcado_red._responder_al_anfitrion({"tipo": "untar", "ruta": cons.resource_path, "hab": ab.resource_path})
		return
	if not Game.consumo.gastar_consumible(cons):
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
	# (25/12) EL VENENO DE LA UNTURA, DE TU BASICO como el del Filo; su tipo (Veneno, Ponzoña...) por el TIER DEL FRASCO.
	if cons.untura_estado == StatusEffects.Id.VENENO:
		p.imbue_veneno_nivel = StatusEffects.veneno_de_tier(cons.tier)
	_pantalla._set_log("🧪 %s unta el arma con %s (%d ataques)." % [p.nombre, cons.nombre.to_lower(), cons.untura_usos])
	_gesto_preparar(p, &"untar")
	_pantalla.turno_jugador.seguir_tras_preparacion(ab)


# (27/12) CON LOS PERSONAJES NUEVOS, Cargar y Untar se ven: su gesto (el horno los trae con el arco y la ballesta), por el
# camino del golpe al aire para que llegue igual a los espejos (impactos_red.ANIMS_SUELTAS). Con los viejos, nada, como siempre.
func _gesto_preparar(p: Combatant, gesto: StringName) -> void:
	if JugadorSprites.CapasSdf.hay() and not _pantalla._espejo:
		_pantalla.efectos.golpe_al_aire(p, gesto)
		if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():   # no acaba el turno: que salga ya
			_pantalla._fx.arrancar_cola()
			_pantalla.espejo.impactos_red._soltar_impactos_red()


# --- EL ALCANCE, que ahora vive en combat_geometria.gd -----------------------------------------
# A quien alcanza un area y a quien se redirige un golpe que se queda sin objetivo dependen de COMO
# estan colocados los combatientes, asi que se mudaron al tema `geo` (ver su cabecera). Estos dos
# nombres se quedan como puerta: los llama la resolucion golpe a golpe de aqui abajo.
func _objetivos_hab(ab: AbilityData, principal: Combatant) -> Array[Combatant]:
	return _pantalla.geo._objetivos_hab(ab, principal)


func _siguiente_vivo(muerto: Combatant) -> Combatant:
	return _pantalla.geo._siguiente_vivo(muerto)
var _tiros_hab: Array = []

func _preparar_municion_hab(ab: AbilityData) -> void:
	_hab.efectos_hab._mult_mun = 1.0
	_hab.golpe_hab._semilla_mun = 0
	_tiros_hab = []
	_hab.golpe_hab._golpes_mun = []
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
		_hab.efectos_hab._mult_mun = 1.0 + md.dano_bonus
	_hab.golpe_hab._semilla_mun = DistanciaAire.semilla_con_punta((randi() & 0x3FFFFFFF) | 1, md)

# Al cerrar la accion: cada tiro gastado se apunta donde acabo (en el que le entro, o al suelo detras si lo esquivo
# o sobran tiros), como los del basico (Combatant.municion_disparada -> combat.acciones._recoger_flechas).
func cerrar_tiros_hab() -> void:
	var p: Combatant = _pantalla._player
	if p == null or _tiros_hab.is_empty():
		_tiros_hab = []
		return
	for k in _tiros_hab.size():
		var g: Dictionary = _hab.golpe_hab._golpes_mun[mini(k, _hab.golpe_hab._golpes_mun.size() - 1)] if not _hab.golpe_hab._golpes_mun.is_empty() else {}
		var v: Combatant = g.get("c")
		var clavada: Combatant = v if v != null and not bool(g.get("evadido", false)) else null
		var al_suelo: Vector2 = _pantalla.turno_mapa.disparos.detras_de(p, v) if v != null else Vector2.INF
		p.municion_disparada.append({"md": _tiros_hab[k]["md"], "cal": int(_tiros_hab[k]["cal"]), "en": clavada,
			"pos": al_suelo})
	_tiros_hab = []
	_hab.golpe_hab._golpes_mun = []
