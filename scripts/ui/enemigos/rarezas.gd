# ============================================================
# RAREZAS DE BICHO: golpe elemental, capullos, escarabajo, iman, luna, paciencia y cargas que estallan
# (tema de combat_enemigos.gd: combat.enemigos.rarezas; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const CAPULLO: EnemyData = preload("res://resources/enemigos_invocados/capullo_ceniza.tres")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Un golpe MAGICO de 'e' a 't' fuera de habilidad, de un elemento dado y por 'frac' de lo normal (el corte de viento de la
# Segadora y los tentaculos del Ojo de la tormenta). Devuelve el daño (0 si lo esquiva).
func golpe_elemental(e: Combatant, t: Combatant, frac: float, elem: int, estilo: int, anim: StringName = &"") -> float:
	if e == null or t == null or frac <= 0.0 or not t.is_alive() or not e.is_alive():
		return 0.0
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = elem
	var r: Dictionary = StatsMath.resolve_magico_enemigo(e, t, true, _en.golpes_extra.defiende_de(t, e))
	var dano: float = 0.0
	if r.get("evaded", false):
		_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, elem, estilo, 0.8, true, "", AbilityData.Gesto.AUTO,
			anim if anim != &"" else null)
	else:
		dano = float(r["damage"]) * frac * e.dummy_dmg_out_mult
		t.take_damage(dano)
		_pantalla.efectos._fx_golpe(e, t, dano, bool(r.get("crit", false)), false, elem, estilo,
			0.8, false, "", AbilityData.Gesto.AUTO, anim if anim != &"" else null, 0, float(r.get("mult_elem", 1.0)))
	e.elemento_ataque = suyo
	return dano


# Y VUELVE A BROTAR ENTERA a los costra_turnos turnos suyos (al empezar el que toca). Tambien la CAPA DE AMBAR de los
# tuyos con el set Ambar (03/11), que es la misma costra: la llama CombatPantalla al empezar su turno.
func costra_vuelve(e: Combatant) -> void:
	if e.costra_max <= 0.0 or e.costra > 0.0 or e.costra_espera <= 0 or _pantalla._espejo:
		return
	e.costra_espera -= 1
	if e.costra_espera > 0:
		_pantalla._update_hp()   # (el contador de puntos, tambien en el espejo)
		return
	e.costra = e.costra_max
	e.costra_rota = false
	if _pantalla._enemies.has(e):
		_pantalla._log_extra("🍯 A %s le vuelve a brotar la costra de ámbar." % _pantalla._etq(e))
	else:
		_pantalla._log_extra("🍯 A %s se le vuelve a formar la capa de ámbar." % _pantalla._etq(e))
	_pantalla._update_hp()


# EL CAPULLO DE CENIZA (03/11): si la habilidad entra, nace un enemigo de verdad sobre el golpeado, con su barra y
# seleccionable, con esta parte de la vida maxima de quien lo teje. El atrapado queda clavado; al romperse, al acabarse
# sus turnos o al morir la Tejedora, se suelta. Solo quien lleva la pelea.
const CAPULLO_VIDA := 0.35

func poner_capullo(e: Combatant, presa: Combatant) -> void:
	if _pantalla._espejo or not e.is_alive() or not presa.is_alive() or presa.has_status(StatusEffects.Id.ENCAPULLADO):
		return
	var c: Combatant = CAPULLO.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	c.max_hp = e.max_hp * CAPULLO_VIDA
	c.current_hp = c.max_hp
	c.capullo_madre = e
	c.capullo_presa = presa
	if _pantalla.altas._meter_enemigo(c, true) < 0:
		return   # no cabe
	presa.apply_status(StatusEffects.Id.ENCAPULLADO)
	var donde: Vector2 = _pantalla.turno_mapa.pos_de(presa)
	_pantalla.turno_mapa.crias.lanzar_cria(c, CAPULLO, donde, donde)
	_pantalla._update_hp()
	_pantalla._log_extra("🕸️ %s envuelve a %s en un capullo de seda ardiendo." % [_pantalla._etq(e), presa.nombre])


# Lo que se revisa al morir un enemigo: si era un capullo, suelta a su presa; si era la que los teje, se deshacen.
func al_morir_capullo(muerto: Combatant) -> void:
	if _pantalla._espejo:
		return
	if muerto.capullo_presa != null:
		muerto.capullo_presa.quitar_estado(StatusEffects.Id.ENCAPULLADO)
		_pantalla._log_extra("🕸️ Se rompe el capullo: %s queda libre." % muerto.capullo_presa.nombre)
		muerto.capullo_presa = null
	for c in _pantalla._enemies.duplicate():
		if c.capullo_madre == muerto and c.is_alive():
			c.current_hp = 0.0
			_pantalla.muertes._morir_enemigo(c)


# Al empezar el turno de uno de los tuyos: el capullo cuya presa ya no esta encapullada (se le ha acabado) se deshace.
func revisar_capullos() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._enemies.duplicate():
		if c.capullo_presa != null and c.is_alive() and (not c.capullo_presa.has_status(StatusEffects.Id.ENCAPULLADO) \
				or not c.capullo_presa.is_alive()):
			c.current_hp = 0.0
			_pantalla.muertes._morir_enemigo(c)


# LOS MUTANTES DEL ESCARABAJO (04/11, memoria escarabajo-mutante). Cada fotograma, en quien lleva la pelea: lo que depende
# de como esten las cosas ahora mismo (baja del aire, Orbita, Coraza), para no tener que tocar cada salida.
const LIMADURAS_MULT := 0.06   # + daño por limadura en la habilidad que las gasta

func tick_escarabajo() -> void:
	var imantado: bool = _pantalla._aliados.any(func(a): return a.is_alive() and a.has_status(StatusEffects.Id.IMANTADO))
	for e in _pantalla._enemies:
		if not e.is_alive():
			continue
		if e.limaduras_gastadas:
			e.limaduras_gastadas = false
			e._quitar_status(StatusEffects.Id.LIMADURAS)
		var vuela: bool = e.charging != null and e.charging.en_vuelo
		if e.has_status(StatusEffects.Id.EN_VUELO) and not vuela:
			e._quitar_status(StatusEffects.Id.EN_VUELO)
		if e.derribado:
			e.derribado = false
			if vuela:
				var linea: String = _pantalla.control_golpe.interrumpir(e, null, true)
				if linea != "":
					_pantalla._log_extra("🪽 ¡%s cae del aire y pierde el ataque!" % _pantalla._etq(e))
				_pantalla._update_hp()
		if e.orbita and imantado != e.has_status(StatusEffects.Id.ORBITA):
			if imantado:
				e.apply_status(StatusEffects.Id.ORBITA)
			else:
				e._quitar_status(StatusEffects.Id.ORBITA)
		var coraza: bool = e.has_status(StatusEffects.Id.CORAZA_IMAN)
		if coraza and not e.imparable:
			e.imparable = true
			e.imparable_coraza = true
		elif not coraza and e.imparable_coraza:
			e.imparable = false
			e.imparable_coraza = false


func _limaduras_mult(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.gasta_limaduras:
		return 1.0
	var lim = e.get_status(StatusEffects.Id.LIMADURAS)
	if lim == null:
		return 1.0
	e.limaduras_gastadas = true
	return 1.0 + LIMADURAS_MULT * float(lim.stacks)


# EL RAYO DE MANA (18/11): el daño sale de lo bebido (AbilityData.RAYO_BASE + RAYO_POR_MANA x mana, hasta RAYO_TOPE).
# Su dano_mult en el .tres es 1: esto es TODO su multiplicador.
static func _rayo_mult(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.rayo_mana:
		return 1.0
	return minf(AbilityData.RAYO_BASE + AbilityData.RAYO_POR_MANA * e.mana_bebido, AbilityData.RAYO_TOPE)


# LO CARGADO QUE VA SE VE (18/11): el peso del golpe del rayo lleva su carga (AbilityData.peso_rayo).
static func peso_rayo(e: Combatant, ab: AbilityData) -> float:
	if ab == null or not ab.rayo_mana:
		return 1.0
	return AbilityData.peso_rayo(e.mana_bebido, e.rayo_tope)


# ¿Suelta el rayo este turno? Lleno, si; con rayo_min o mas, con rayo_prob; sin carga, no.
static func rayo_listo(e: Combatant) -> bool:
	if e.mana_bebido >= e.rayo_tope - 0.001:
		return true
	return e.mana_bebido >= e.rayo_min and randf() < e.rayo_prob


# PEGA Y SE VA: acabados sus golpes, se aleja de 't'. El Iman errante, con alguien Imantado, se queda encima (Orbita).
func _pega_y_se_va(e: Combatant, t: Combatant) -> void:
	if e.pega_y_se_va <= 0.0 or _pantalla._espejo:
		return
	if e.orbita and _pantalla._aliados.any(func(a): return a.is_alive() and a.has_status(StatusEffects.Id.IMANTADO)):
		return
	_pantalla.turno_mapa.impactos.pedir_retirada(e, t, e.pega_y_se_va)


# ADHERENCIA: si el turno de 'c' empieza a su lado, mueve la mitad (Id.ADHERIDO se va al empezar el siguiente).
func turno_junto_al_iman(c: Combatant) -> void:
	if _pantalla._espejo or c == null or not c.is_alive():
		return
	for e in _pantalla._enemies:
		if e.is_alive() and e.adherencia_radio > 0.0 \
				and _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(c)) <= e.adherencia_radio:
			c.apply_status(StatusEffects.Id.ADHERIDO)
			_pantalla._log_extra("🧲 %s está tan cerca de %s que le cuesta moverse." % [c.nombre, _pantalla._etq(e)])
			_pantalla._update_hp()
			return


# EL SET CAMPO MAGNETICO: cada tantos turnos de 'c', los enemigos pegados a el pierden parte de su barra.
func campo_magnetico(c: Combatant) -> void:
	if c == null or c.runa_campo_cada <= 0 or _pantalla._espejo:
		return
	c.runa_campo_cuenta += 1
	if c.runa_campo_cuenta < c.runa_campo_cada:
		return
	c.runa_campo_cuenta = 0
	var n: int = 0
	for e in _pantalla._enemies:
		if e.is_alive() and _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(c)) <= c.runa_campo_radio:
			_pantalla._gauge[e] = maxf(0.0, float(_pantalla._gauge.get(e, 0.0)) - _pantalla.UMBRAL * c.runa_campo_barra)
			n += 1
	if n > 0:
		_pantalla._log_extra("🧲 El campo magnético de %s frena a %d enemigo%s." % [c.nombre, n, "" if n == 1 else "s"])


# LAS CARGAS (03/11, las arañas mutantes, ver MutacionData). Una mas; en cuanto llega al tope, estalla. Solo quien lleva la pelea.
# (20/11) LAS FASES DE LA LUNA (el Cazador lunar), al EMPEZAR su turno: la siguiente (la primera, nueva). La fase va en
# la magnitud de su pasiva a la vista (FASES_LUNA), que viaja a los espejos como cualquier estado. En MENGUANTE se cura.
const NOMBRE_FASE := ["🌑 Luna nueva", "🌒 Luna creciente", "🌕 Luna llena", "🌘 Luna menguante"]

func fase_de_luna(e: Combatant) -> void:
	if not e.fases_luna or _pantalla._espejo:
		return
	e.fase_luna = e.turnos_luna % 4
	if _pantalla.magia.nodos_magia.estallido.sol_arriba():   # (11/12) con tu sol en el cielo, la luna del Cazador se queda LLENA
		e.fase_luna = Combatant.FASE_LLENA
	e.turnos_luna += 1
	e.apply_status(StatusEffects.Id.FASES_LUNA, 999, float(e.fase_luna))
	_pantalla._log_extra("%s sobre %s." % [NOMBRE_FASE[e.fase_luna], _pantalla._etq(e)])
	if e.fase_luna == Combatant.FASE_MENGUANTE and e.is_alive() and e.current_hp < e.max_hp:
		var antes: float = e.current_hp
		e.heal(e.max_hp * e.luna_cura)
		_pantalla._update_hp()
		_pantalla._set_log("La luz de la luna le cierra las heridas a %s (+%d). 🌘" % [_pantalla._etq(e),
			roundi(e.current_hp - antes)])


# (20/11) EL SET NOCHE DE LUNA (runas del acechador), al EMPEZAR el turno de uno de los tuyos que lo lleve: lo mismo que al
# Cazador, con los numeros del set (Runas.aplicar). La fase va en la magnitud de su estado NOCHE_LUNA (su chip, con la
# lunita de la fase), que viaja a los espejos.
func fase_de_luna_runa(c: Combatant) -> void:
	if not c.runa_luna or _pantalla._espejo:
		return
	c.fase_luna = c.turnos_luna % 4
	c.turnos_luna += 1
	c.apply_status(StatusEffects.Id.NOCHE_LUNA, 999, float(c.fase_luna))
	_pantalla._log_extra("%s sobre %s (Noche de luna)." % [NOMBRE_FASE[c.fase_luna], _pantalla._etq(c)])
	if c.fase_luna == Combatant.FASE_MENGUANTE and c.is_alive() and c.current_hp < c.max_hp:
		var antes: float = c.current_hp
		c.heal(c.max_hp * c.luna_cura)
		_pantalla._update_hp()
		_pantalla._set_log("La luz de la luna le cierra las heridas a %s (+%d). 🌘" % [_pantalla._etq(c),
			roundi(c.current_hp - antes)])


# (20/11) PACIENCIA DEL CAZADOR (el acechador mutante), al EMPEZAR su turno: empezarlo AUN escondido = un turno entero en
# las sombras (+1). Con la cuenta llena, el golpe de este turno sale desde las sombras (_enemy_resolver_golpes_).
func paciencia_al_empezar(e: Combatant, aturdido: bool) -> void:
	if e.paciencia_turnos <= 0 or _pantalla._espejo:
		return
	e.paciencia_golpe = false
	e.paciencia_soltada = false
	e.paciencia_marca = false
	if e.en_sombras() and not aturdido:
		e.paciencia_carga = mini(e.paciencia_carga + 1, e.paciencia_turnos)
		print("[paciencia] %s: %d/%d" % [e.nombre, e.paciencia_carga, e.paciencia_turnos])
	if e.paciencia_carga >= e.paciencia_turnos and e.en_sombras():
		e.paciencia_golpe = true


# (20/11) PACIENCIA DEL CAZADOR en su golpe (el basico y las habilidades): con la cuenta llena, x(1 + paciencia_extra) a
# todo lo de esa accion (a todos los que pille); y atacar le saca de las sombras. Se suelta aunque falle.
func _paciencia_mult(e: Combatant, t: Combatant = null) -> float:
	var m: float = 1.0
	if e.paciencia_golpe:
		m = 1.0 + e.paciencia_extra
		if not e.paciencia_soltada:
			e.paciencia_soltada = true
			_pantalla._log_extra("🌑 %s ataca desde las sombras: +%d %% de daño." % [_pantalla._etq(e),
				roundi(e.paciencia_extra * 100.0)])
	if e.paciencia_turnos > 0 and e.en_sombras() and not _pantalla._espejo:
		e.salir_de_sombras()
	return m


# (20/11) AL ACABAR SU TURNO (lo llama CombatPantalla al dar el turno al siguiente): PACIENCIA DEL CAZADOR. Si soltó el
# golpe desde las sombras, la cuenta vuelve a 0; y se funde en las sombras SIEMPRE (vivo y si no lo esta ya).
func fin_de_turno(e: Combatant) -> void:
	if e == null or e.paciencia_turnos <= 0 or _pantalla._espejo or not _pantalla._enemies.has(e):
		return
	if e.paciencia_soltada:
		e.paciencia_carga = 0
	# (20/11, el jefe: "algo menos roto") LA MARCA DE LA LUNA: si este turno su ataque ha ACERTADO a alguien con la marca,
	# +1 a la Paciencia (UNO por ataque, aunque pille a varios o de varios golpes). Despues de vaciarla: si ese mismo golpe
	# soltaba el +50 %, el +1 ya cuenta para la siguiente.
	if e.paciencia_marca:
		e.paciencia_carga = mini(e.paciencia_carga + 1, e.paciencia_turnos)
		print("[paciencia] %s: le da al marcado -> %d/%d" % [e.nombre, e.paciencia_carga, e.paciencia_turnos])
	e.paciencia_golpe = false
	e.paciencia_soltada = false
	e.paciencia_marca = false
	if e.is_alive() and not e.en_sombras():
		e.apply_status(StatusEffects.Id.EN_SOMBRAS)
		_pantalla._set_log("%s se funde con las sombras. 🌑" % _pantalla._etq(e))


func sumar_carga(e: Combatant) -> void:
	if e == null or e.carga_elemento < 0 or _pantalla._espejo or not e.is_alive():
		return
	e.cargas += 1
	print("[cargas] %s gana una carga -> %d/%d" % [e.nombre, e.cargas, e.carga_tope])
	if e.cargas >= e.carga_tope:
		_estallar(e)


# LE DAN CON SU ELEMENTO: en vez de hacerle daño (su resist_elemental casi lo anula) la cura la cuarta parte de lo que
# habria hecho y le da una carga, aunque este aturdida. Si la llena, estalla en ese instante, en mitad del turno de otro.
const CARGA_ABSORBE_CURA := 0.25

func absorber_elemento(e: Combatant, elem: int, dmg: float) -> void:
	if e == null or e.carga_elemento < 0 or elem != e.carga_elemento or _pantalla._espejo or not e.is_alive():
		return
	var habria: float = dmg / maxf(float(e.resist_elemental.get(elem, 1.0)), 0.01)
	e.heal(habria * CARGA_ABSORBE_CURA)
	_pantalla._log_extra("✨ %s absorbe %s y recupera %s de vida." % [_pantalla._etq(e), Elementos.nombre(elem), _pantalla._n(habria * CARGA_ABSORBE_CURA)])
	_pantalla._update_hp()
	sumar_carga(e)


# EL ESTALLIDO: sale sin gastar turno ni avisar con una carga, a los tuyos que pille su circulo, y el contador vuelve a 0.
# El daño es magico del elemento de sus cargas y lo que pone, lo de la habilidad.
func _estallar(e: Combatant) -> void:
	e.cargas = 0
	var ab: AbilityData = e.carga_estallido
	if ab == null:
		return
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, e.carga_elemento, ab.fx_estilo, 1.0, true, "", AbilityData.Gesto.AUTO, ab)
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = e.carga_elemento
	var nombres: Array = []
	for v in _pantalla._aliados:
		if not v.is_alive():
			continue
		if _pantalla.turno_mapa.pies_de(v).distance_to(_pantalla.turno_mapa.pies_de(e)) \
				> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(v):
			continue
		var res: Dictionary = StatsMath.resolve_magico_enemigo(e, v, false, _en.golpes_extra.defiende_de(v, e))
		var d: float = float(res.damage) * ab.dano_mult
		v.take_damage(d)
		var puestos: Array = _en.defensa_jugador._enemy_tirar_efectos(e, ab, v, 1.0, "objetivo")
		nombres.append(v.nombre + ((" (%s)" % ", ".join(puestos)) if not puestos.is_empty() else ""))
		_pantalla.efectos._fx_golpe(e, v, d, bool(res.crit), false, e.carga_elemento, CombatFX.Estilo.SLIME_GOLPE, 1.0, false)
		if not v.is_alive():
			_pantalla.altas._caer_aliado(v)
	e.elemento_ataque = suyo
	_pantalla._update_hp()
	_pantalla._log_extra("💥 %s suelta %s%s" % [_pantalla._etq(e), ab.nombre,
		(": %s." % ", ".join(nombres)) if not nombres.is_empty() else "."])
	if _pantalla.altas.derrota():
		_pantalla.final_pelea._end(false)
