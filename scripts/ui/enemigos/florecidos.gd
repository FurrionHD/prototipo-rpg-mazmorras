# ============================================================
# FLORECIDOS: seguimientos del hongo, apoyos, hechizos y el mana del florecido
# (tema de combat_enemigos.gd: combat.enemigos.florecidos; llega a el por _en)
# ============================================================
extends RefCounted
const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")   # (06/12) el % de la Magia en las curas

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ============================================================
#  HABILIDADES DEL ENEMIGO (KAN-58)
# ------------------------------------------------------------

# Empieza a cargar un ataque telegrafiado: no pega este turno, lo anuncia. El cooldown
# arranca YA (para que no reintente cargar en cuanto dispare). Aturdirlo mientras carga
# lo cancela (ver _enemy_turn). Te da tus turnos para defender/curarte/reventarlo.
# Devuelve la habilidad de INVOCACION lista de 'e' (Rey Slime) si toca lanzarla, o null. "Toca" =
# la tiene fuera de cooldown Y hay sitio para meter slimes (sequito no lleno). El Rey la prioriza.
# EL DIBUJO DE LAS QUE NO PEGAN. Una habilidad con dano_mult 0 no entra en el reparto de golpes, o
# sea que NO PASA POR _fx_golpe EN SU VIDA: si pide un fx_estilo y nadie lo pinta aqui, sale sin
# efecto y sin dar ningun error. Le paso ya dos veces -- primero con el aura de la Ignicion y
# despues con el Bramido del Minotauro y el Alarido de la Aberracion --, asi que en vez de ir
# apuntando estilos uno a uno, la regla es general: SIN DAÑO + CON ESTILO = adorno.
#
# Va como 'solo_dibujo' (el ultimo true): sale el efecto y nada mas, ni numero ni temblor ni barra.
#
# DONDE se pinta depende del estilo. Los de CombatFX.SOBRE_SI_MISMO (un aura, una coraza, un muro)
# van en la tarjeta del propio bicho. El resto -un grito, una mirada- van sobre A QUIEN alcanzan, y
# por eso se recorre la misma lista de objetivos que usaria si pegara: asi un grito que coge a tres
# se funde en UNO solo (ver _ESTILOS_DE_GRUPO) igual que lo haria un area con daño.
#
# LA USAN LOS DOS BANDOS (el bicho desde _enemy_use_ability y el jugador desde _usar_habilidad), asi
# que 'e' es "el que la lanza" y no "el bicho". OJO con el area: los objetivos salen de
# _objetivos_area_aliados, o sea de la fila de los ALIADOS DEL JUGADOR. Para un bicho eso es a quien
# ataca y para el jugador es a quien BUFA (Grito de guerra, Muro de aliados), que es justo lo que se
# quiere en los dos casos. Una habilidad de jugador sin daño que apuntase a los ENEMIGOS en area se
# pintaria en el sitio equivocado; hoy no existe ninguna, pero cuando la haya hay que partir esto.
# LO QUE EL QUE ATACA SE ECHA ENCIMA (AbilityData.fx_sobre_mi): la postura del Voto de guardia y lo
# que venga. Se pinta sobre SU tarjeta, no sobre la del enemigo, y en su propia tanda para que salga
# DESPUES del golpe -- primero pegas, luego te cubres.
#
# Va como 'solo_dibujo': no es un impacto, no lleva numero ni temblor ni toca ninguna barra.
# EL ELEMENTO QUE LLEVA ENCIMA el que lanza, para los dibujos que NO son un golpe (una postura, un
# escudo adelantado, un adorno). Sin esto las dos rutas de adorno pasaban NINGUNO -- una a pelo y la
# otra por elemento_ataque, que en el jugador es siempre NINGUNO --, asi que el arma en alto y el
# escudo salian con el COLOR de la imbuicion pero sin que el elemento hiciera nada encima.
#
# Vale para los dos bandos: los bichos llevan imbue_usos a 0 y se quedan con su elemento_ataque de
# siempre.
# CARNE QUE SE CIERRA (la aberracion, 30/09, EnemyData.regen_turno): al empezar su turno, aturdida o no, se cura su
# fraccion de vida maxima. Si le entro luz (Combatant.marcar_regen_cortada) gasta un turno de los que le quedan sin
# curarse.
# ============================================================
#  TU PERSONAJE FLORECIDO (09/11, fase 2, tanda 3a): sus APOYOS van a SU bando (los bichos) y lo que se hace a si mismo
#  (imbuir su arma, recortar sus esperas), como en tu camino (CombatHabilidades._usar_habilidad) pero del otro lado.
# ============================================================
# LAS ENTRADAS POR DETRAS DEL FLORECIDO (Escolta: detras del bicho al que sigue; Oportunista: detras de cualquiera, a la
# espalda si le pilla a tiro): las de tus escoltas (CombatPantalla._seguimientos), del otro lado. Sin lo que es de los tuyos:
# no entrena excelia ni gasta su arma (te esta pegando a ti con tu personaje).
func _seguimientos_hongo(quien: Combatant, obj: Combatant) -> void:
	if obj == null or not obj.is_alive() or not _pantalla._aliados.has(obj):
		return
	for esc in _pantalla._vivos():
		if esc == quien or not esc.energia_de_jugador or not obj.is_alive():
			continue
		var pct: float = 0.0
		var inst = null
		var oport = null
		for st in esc.statuses:
			if st.id() == StatusEffects.Id.OPORTUNISTA:
				var alc: float = float(st.d.get("alcance_mapa", 0.0))
				if alc <= 0.0 						or _pantalla.turno_mapa.pies_de(esc).distance_to(_pantalla.turno_mapa.pies_de(obj)) <= alc:
					oport = st
			elif st.id() == StatusEffects.Id.ESCOLTA and (esc.escoltando_a == null or esc.escoltando_a == quien):
				pct = maxf(pct, float(st.d.get("seguimiento_pct", 0.0)))
				inst = st
		if oport != null:
			inst = oport
			pct = float(oport.d.get("seguimiento_pct", 0.0))
		if pct <= 0.0:
			continue
		if not esc.puede_atacar():
			_pantalla._log_extra("%s no llega a entrar detrás." % _pantalla._etq(esc))
			continue
		if inst != null and inst.gastar_uso():
			esc.quitar_estado(inst.id())
		var crit_extra: float = float(oport.d.get("crit_extra", 0.0)) if oport != null else 0.0
		if oport != null:
			_pantalla.turno_mapa.deslices.pedir_salto(esc, obj, quien)
		var manos: int = 2 if esc.hands.size() >= 2 else 1
		for i in manos:
			if not obj.is_alive():
				break
			esc.set_active_hand(i)
			var estilo: int = CombatFX.Estilo.PUNALADA if oport != null else _pantalla.efectos._estilo_de_habilidad(null, esc)
			var m_mano: float = 1.0 if i == 0 else _pantalla.muertes.DUAL_SEGUIMIENTO_MULT
			_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1 if _pantalla._fx != null else i)
			var defiende: bool = bool(_pantalla._defendiendo.get(obj, false)) and _pantalla.turno_mapa.impactos.cubre_de_frente(obj, esc)
			var r := StatsMath.resolve_attack(esc, obj, defiende, -1.0, crit_extra)
			_pantalla.pasivas_mult._aplicar_pasivas(r, esc, obj)
			if r.evaded:
				_pantalla._log_extra("%s entra detrás pero %s lo esquiva. 💨" % [_pantalla._etq(esc), obj.nombre])
				_pantalla.efectos._fx_golpe(esc, obj, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo)
				continue
			var dmg: float = float(r.damage) * pct * m_mano
			obj.take_damage(dmg)
			_pantalla.efectos._fx_golpe(esc, obj, dmg, r.crit, false, Elementos.Elemento.NINGUNO, estilo)
			var linea: String = "%s entra detrás con %s e inflige %s de daño%s" % [_pantalla._etq(esc),
				esc.current_hand_name(), _pantalla._n(dmg), " 💥" if r.crit else ""]
			var imb: String = esc.roll_imbue(obj)
			if imb != "":
				linea += "  ⚡ Causa %s a %s." % [imb, obj.nombre]
			_pantalla._log_extra(linea)

func _es_apoyo_florecido(e: Combatant, ab: AbilityData) -> bool:
	return e.energia_de_jugador and ab != null and ab.forma_a_aliados


# A quien ayuda: en el mapa, los de su huella (CombatTactico.apoyo_de_enemigo); en la fila, todo su bando o el que mas lo
# necesita. [] = no hay a quien (y no la usa).
func _destinos_apoyo(e: Combatant, ab: AbilityData) -> Array:
	return _pantalla.turno_mapa.formas_golpe.apoyo_de_enemigo(e, ab)


func _apoyo_florecido(e: Combatant, ab: AbilityData) -> void:
	e.start_cooldown(ab)
	var destinos: Array = _destinos_apoyo(e, ab)
	var de_uno: bool = ab.objetivo_aliado == AbilityData.Objetivo.ALIADO
	var estados_log: Array = []
	# (fase 3) SU HECHIZO DE CURA, a los bichos: como el tuyo (CombatMagia._curar_con_hechizo), la de grupo reparte.
	var sp_c: SpellData = ab.get_meta(&"hechizo") if ab.has_meta(&"hechizo") else null
	if sp_c != null and sp_c.tipo == SpellData.TipoEfecto.CURACION:
		var a_curar: Array = destinos.slice(0, 1) if de_uno else destinos
		var parte: float = StatsMath.resolve_heal(e, sp_c)
		for d in a_curar:
			var dc: Combatant = d
			if not dc.is_alive():
				continue
			var cura: float = sp_c.cura_de(dc.max_hp, parte, 1 if de_uno else a_curar.size(), _TFormulaCura.pct_magia(e))
			dc.heal(cura)
			_pantalla.efectos._fx_golpe(e, dc, -cura * dc.status_heal_recv_mult(), false, false, int(sp_c.elemento),
				sp_c.fx_estilo if sp_c.fx_estilo >= 0 else CombatFX.Estilo.CURACION_LUZ, 1.5, false)
			estados_log.append("%s +%.0f" % [_pantalla._etq(dc), cura])
	for a in ab.efectos:
		if a == null or a.estado < 0 or a.en_objetivo:
			continue
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		var a_quien: Array = destinos if (a.a_todo_el_grupo or not de_uno) else destinos.slice(0, 1)
		# LA ESCOLTA (sigue_al_aliado): el estado es SUYO (entra detras); el elegido es a quien sigue.
		if ab.sigue_al_aliado:
			if destinos.is_empty() or destinos[0] == e:
				continue
			e.escoltando_a = destinos[0]
			a_quien = [e]
		var mag: float = StatusEffects.app_magnitude(a, e.atk(), e.motion_value, e.atk())
		var recibe: Array = []
		for d in a_quien:
			var dc: Combatant = d
			if not dc.is_alive() or dc.es_inmune(a.estado):
				continue
			for _s in maxi(1, a.stacks):
				dc.apply_status(a.estado, e.runa_turnos(a.estado, a.turns), e.runa_mag(a.estado, mag, dc), 1, false, a.cap,
					a.mult)
			recibe.append(_pantalla._etq(dc))
		if not recibe.is_empty():
			estados_log.append("%s %s %s" % [", ".join(recibe), "recibe" if recibe.size() == 1 else "reciben", nom])
	# (tanda 3b) LAS DEFENSAS de grupo, a los suyos:
	# EL MURO (protege_turnos): se planta delante del bicho elegido y le cubre (tus golpes a el le llegan a el), defendiendo.
	if ab.protege_turnos > 0 and not destinos.is_empty() and destinos[0] != e:
		var a_cubrir: Combatant = destinos[0]
		_pantalla.objetivos._romper_cobertura(e)
		_pantalla.objetivos._romper_cobertura(a_cubrir)
		e.protegiendo_a = a_cubrir
		a_cubrir.protegido_por = e
		e.proteger_turnos = ab.protege_turnos
		_pantalla._defendiendo[e] = true
		_pantalla.turno_mapa.deslices.pedir_ponerse_delante(e, a_cubrir, _pantalla._aliados_vivos())
		estados_log.append("se pone delante de %s" % _pantalla._etq(a_cubrir))
	# EL VOTO DE GUARDIA (defensa_a_aliados): los de su huella, en defensa.
	if ab.defensa_a_aliados:
		for d in destinos:
			_pantalla.acciones._poner_en_defensa(d)
		if not destinos.is_empty():
			estados_log.append("en guardia: %s" % ", ".join(destinos.map(func(o): return _pantalla._etq(o))))
	# EL MURO DE ALIADOS (junta_aliados): los de su huella se le arriman un paso.
	if ab.junta_aliados > 0.0:
		for d in destinos:
			if d != e:
				_pantalla.turno_mapa.deslices.pedir_juntar(d, e, ab.junta_aliados)
	# Y lo que le deja a EL (la guardia de los de escudo: el Muro, el Voto).
	if ab.bloqueo_turnos > 0 and ab.protege_turnos <= 0:
		_pantalla.acciones._poner_en_defensa(e)
	if ab.limpia_debuffs > 0:
		for d in (destinos.slice(0, 1) if de_uno else destinos):
			var quitados: Array = (d as Combatant).limpiar_debuffs(ab.limpia_debuffs)
			if not quitados.is_empty():
				estados_log.append("%s se quita %s" % [_pantalla._etq(d), ", ".join(quitados)])
	# Como se ve: el apoyo le llega a cada uno (el mismo dibujo de apoyo que los tuyos).
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(ab, e)
	var sfx: String = _pantalla.efectos._clave_sfx(ab)
	for k in destinos.size():
		_pantalla.efectos._fx_tanda(0)
		_pantalla.efectos._fx_golpe(e, destinos[k], 0.0, false, false, Elementos.Elemento.NINGUNO, estilo, 1.0, true, sfx)
	print("[habilidad enemigo] %s usa %s (apoyo) sobre %s" % [e.nombre, ab.nombre,
		", ".join(destinos.map(func(o): return o.nombre))])
	var msg: String = "%s usa %s." % [_pantalla._etq(e), ab.nombre]
	if not estados_log.is_empty():
		msg += "  " + ".  ".join(estados_log) + "."
	_pantalla._set_log(msg)
	_pantalla._update_hp()
	_pantalla.salidas._pausa_lectura()


# Lo que se hace a si mismo al usarla: imbuir su arma (el veneno de la daga) y recortar las esperas de las OTRAS.
func _propio_florecido(e: Combatant, ab: AbilityData, tocados: Array = []) -> Array:
	var out: Array = []
	# (10/11, tanda 4) SU PROVOCACION: los tuyos que pille su huella quedan PROVOCADOS (el jefe: "objetivo fijado"). Mientras
	# dure, lo que lancen contra enemigos tiene que alcanzarle a EL (un golpe a uno solo, a el; un area, con el dentro).
	# Curar, apoyar y moverse, libre. Lo mira tu pantalla al apuntar y la sala al recibir la accion
	# (CombatObjetivos.provocador_mio / CombatPantalla.provocado_bloquea). Baja al empezar su turno, como la tuya.
	if ab.provoca_turnos > 0:
		var suyos: Array = tocados.filter(func(t): return t != null and t.is_alive() and _pantalla._aliados.has(t))
		if not suyos.is_empty():
			e.provocar_turnos = ab.provoca_turnos
			e.provocados = suyos
			out.append("provoca a %s: durante %d turno%s, sus ataques tienen que alcanzarle a él" % [
				_y_nombres(suyos), ab.provoca_turnos, "" if ab.provoca_turnos == 1 else "s"])
	if ab.es_imbuicion():
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(e)
		var tier: int = maxi(1, Game.desgaste.equip_tier("main", pj)) if pj != null else 1
		e.aplicar_imbue(ab.imbue_elemento, ab.imbue_pct, ab.imbue_usos, false, ab.imbue_estado, ab.imbue_prob,
			Elementos.INTENSIDAD_IMBUIDO, ab.imbue_prob_doble, ab.imbue_por_destreza, 1.0, false,
			ab.imbue_tope(tier), ab.imbue_reparto(tier))
		out.append("su arma puede causar %s durante %d ataques" % [
			str(StatusEffects.def(ab.imbue_estado).get("nombre", "?")), ab.imbue_usos])
	# (tanda 3b) SE PONE EN GUARDIA: el golpe de escudo, la Embestida (bloqueo_turnos)...
	if ab.bloqueo_turnos > 0:
		_pantalla.acciones._poner_en_defensa(e)
		out.append("se queda en guardia")
	# ...y la POSTURA de contraataque (En guardia, Postura de rodela): hasta su proxima accion esquiva mas, va mas lento y
	# devuelve lo que esquiva (con el escudo, en la de rodela).
	if ab.postura_contraataque:
		e.en_guardia = true
		e.guardia_spd_mult = ab.guardia_spd_mult
		e.guardia_capa = ab.evasion_bonus   # (25/11) como CAPA de esquiva, no sumada
		e.guardia_contra_mult = ab.contra_mult
		e.guardia_contra_escudo = ab.contra_con_escudo
		out.append("se pone en guardia: devolverá lo que esquive")
		# (26/11) En guardia con rodela: el escudo arriba tambien (ver CombatHabilidades.poner_guardia).
		if _pantalla.CombatHabilidades._TArbolGolpeHab.lleva_rodela(e) and not ab.contra_con_escudo:
			_pantalla.acciones._poner_en_defensa(e)
	# (fase 3) SU FILO / SU MANTO: el hechizo de imbuir, a si mismo.
	var sp_imb: SpellData = ab.get_meta(&"hechizo") if ab.has_meta(&"hechizo") else null
	if sp_imb != null and sp_imb.es_imbuicion():
		e.aplicar_imbue(sp_imb.elemento_imbuido(), sp_imb.imbue_pct, sp_imb.imbue_usos, sp_imb.imbue_tipo == 2,
			sp_imb.imbue_estado, sp_imb.imbue_prob, sp_imb.imbue_intensidad, 0.0, false, sp_imb.imbue_spd_mult,
			sp_imb.imbue_prisma)
		out.append("se imbuye %s de %s: +%d %% de daño de %s durante %d ataques" % [
			"el cuerpo" if sp_imb.imbue_tipo == 2 else "el arma", Elementos.nombre(sp_imb.elemento_imbuido()),
			roundi(sp_imb.imbue_pct * 100.0), Elementos.nombre(sp_imb.elemento_imbuido()), sp_imb.imbue_usos])
	if ab.reduce_cooldowns > 0:
		e.reducir_cooldowns(ab.reduce_cooldowns, ab)
		out.append("sus demás habilidades se recargan %d turno%s antes" % [ab.reduce_cooldowns,
			"" if ab.reduce_cooldowns == 1 else "s"])
	return out


# (fase 3) SUELTA SU HECHIZO: hacia donde dejo apuntada la carga (su huella roja), por CombatMagia.lanzar_de_enemigo.
# Luego, como cualquier golpe suyo, los tuyos que caigan.
func _hechizo_florecido(e: Combatant, ab: AbilityData, victima: Combatant) -> void:
	var sp: SpellData = ab.get_meta(&"hechizo")
	e.start_cooldown(ab)
	var obj: Combatant = victima if victima != null and victima.is_alive() and _pantalla._aliados.has(victima) \
		else _pantalla.objetivos._elegir_objetivo_enemigo()
	if obj == null:
		var vivos: Array = _pantalla._aliados_vivos()
		obj = vivos[0] if not vivos.is_empty() else null
	if obj == null:
		_pantalla.salidas._pausa_lectura()
		return
	var punto = null
	var cg = _pantalla.turno_mapa.caidos._cargas.get(e)
	if cg is Array and (cg as Array).size() >= 2 and cg[1] is Vector2:
		punto = cg[1]
	if punto == null:
		punto = _pantalla.turno_mapa.ataque_enemigo.mejor_apunte(e, ab, obj)["punto"]
	_pantalla.turno_mapa.ataque_enemigo.olvidar_carga(e)
	_pantalla.turno_mapa.circulos_magicos.circulo_acaba(e, true, sp)
	print("[hechizo enemigo] %s suelta %s hacia %s" % [e.nombre, sp.nombre, str(punto)])
	var tocados: Array = _pantalla.magia.lanzar_de_enemigo(e, sp, punto, obj)
	_pantalla._update_hp()
	var alguno_cayo: bool = false
	for t in tocados:
		if t is Combatant and _pantalla._aliados.has(t) and not (t as Combatant).is_alive():
			_pantalla.altas._caer_aliado(t)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla.final_pelea._end(false)
		return
	_pantalla.salidas._pausa_lectura()


# (fase 3) ¿Le llega el MANA para este hechizo? (lo que no es un hechizo, si)
func _le_llega_el_mana(e: Combatant, ab: AbilityData) -> bool:
	if not ab.has_meta(&"hechizo"):
		return true
	var sp: SpellData = ab.get_meta(&"hechizo")
	# una imbuicion que ya lleva puesta no la repite
	if sp.es_imbuicion() and e.imbue_usos > 0:
		return false
	return e.has_mana(float(sp.coste_mana))


# "Ana", "Ana y Luis", "Ana, Luis y Eva".
static func _y_nombres(lista: Array) -> String:
	var n: Array = lista.map(func(c): return String(c.nombre))
	if n.size() <= 1:
		return "" if n.is_empty() else String(n[0])
	return ", ".join(n.slice(0, n.size() - 1)) + " y " + String(n[-1])


# (09/11) La imbuicion de tu personaje florecido dura ATAQUES, como la tuya (CombatMagia._gastar_imbue): uno por ataque.
func _gastar_imbue_florecido(e: Combatant) -> void:
	if e.consumir_imbue():
		_pantalla._set_log("Se agota la imbuición de %s. ✨" % _pantalla._etq(e))
