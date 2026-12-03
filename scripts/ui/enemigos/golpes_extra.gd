# ============================================================
# GOLPES DE MAS: corte de viento, siega, mitades, apretar y morder con la libre
# (tema de combat_enemigos.gd: combat.enemigos.golpes_extra; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ============================================================
#  LOS CORTES DE VIENTO (05/11, los mutantes de la Segadora; plan elegant-popping-firefly)
# ============================================================
# UN CORTE DE VIENTO de 'e' a 't': MAGICO (de su Magia, contra la defensa magica, StatsMath.resolve_magico_enemigo), de
# elemento VIENTO (su multiplicador por material, el aire y lo quemado, Elementos.mult_recibido) y de 'frac' x ese golpe.
# Se esquiva como un hechizo. Devuelve el daño hecho.
func corte_viento(e: Combatant, t: Combatant, frac: float) -> float:
	return _en.rarezas.golpe_elemental(e, t, frac, Elementos.Elemento.VIENTO, CORTE_ESTILO)

# Como se ve el corte (el de la Segadora; sus cortes en pixel van con los efectos, paso 6 del plan).
const CORTE_ESTILO := CombatFX.Estilo.INSECTO_VIENTO
# Lo que SIGUE el corte por detras del cuerpo de quien lo encaja (px): pilla a quien este justo detras.
const CORTE_SIGUE := 70.0
const CORTE_ANCHO := 18.0

# ¿'t' SE DEFIENDE de lo que le tira 'e'? Defendiendo (o En guardia) y de cara: la guardia solo cubre por delante. La
# usan los golpes MAGICOS sueltos (17/11: el estallido, el golpe elemental, los rebotes, las burbujas), que antes no
# miraban la guardia; los fisicos de cada sitio la escriben a mano igual.
func defiende_de(t: Combatant, e: Combatant) -> bool:
	if t == null or e == null:
		return false
	return (bool(_pantalla._defendiendo.get(t, false)) or t.en_guardia) and _pantalla.turno_mapa.impactos.cubre_de_frente(t, e)


# EL TAJO DE LA ZONA DE SIEGA (la de sierra, CombatTactico._zona_siega): un golpe de arma suyo de zona_siega x lo normal,
# fuera de turno, a quien se ha metido en su alcance. Se esquiva y se para como cualquier golpe; con sus efectos (el
# sangrado de su basico) por la puerta comun. Si es el Vendaval, tambien suelta su corte.
func tajo_zona_siega(e: Combatant, t: Combatant) -> void:
	if e == null or t == null or not e.is_alive() or not t.is_alive():
		return
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(t, false)) or t.en_guardia) \
		and _pantalla.turno_mapa.impactos.cubre_de_frente(t, e)
	var r: Dictionary = StatsMath.resolve_attack(e, t, defendiendo)
	_pantalla.pasivas_mult._aplicar_pasivas(r, e, t)
	if r.get("evaded", false):
		_pantalla.efectos._fx_golpe(e, t, 0.0, false, true, e.elemento_ataque, CombatFX.Estilo.INSECTO_TAJO, 1.0, false)
		_pantalla._log_extra("✱ %s se mete en la Zona de siega de %s y esquiva el tajo" % [t.nombre, _pantalla._etq(e)])
		return
	var dmg: float = float(r["damage"]) * e.zona_siega * e.dummy_dmg_out_mult
	if e.cortes_viento > 0.0:
		dmg *= e.cortes_melee_mult
	t.take_damage(dmg)
	_pantalla.efectos._fx_golpe(e, t, dmg, bool(r.get("crit", false)), false, e.elemento_ataque, CombatFX.Estilo.INSECTO_TAJO, 1.0, false,
		"", AbilityData.Gesto.AUTO, null, 0, float(r.get("mult_elem", 1.0)))
	var puestos: Array = []
	if not e.on_hit.is_empty():
		var ab := AbilityData.new()
		ab.efectos = e.on_hit
		puestos = _en.defensa_jugador._enemy_tirar_efectos(e, ab, t, 1.0, "objetivo")
	_pantalla._update_hp()
	_pantalla._log_extra("✱ %s se mete en la Zona de siega de %s: el tajo le inflige %s de daño%s" % [t.nombre, _pantalla._etq(e), _pantalla._n(dmg),
		(" (" + ", ".join(puestos) + ")") if not puestos.is_empty() else ""])
	if e.cortes_viento > 0.0 and e.is_alive():
		cortes_tras_golpe(e, t)


# Tras un golpe de arma del Vendaval rojo a 't': su corte a 't' y a quien este en la linea que sigue detras de el.
func cortes_tras_golpe(e: Combatant, t: Combatant) -> void:
	var a_quien: Array = [t]
	for o in _pantalla.turno_mapa.charcos.en_linea_detras(e, t, CORTE_SIGUE, CORTE_ANCHO):
		if not a_quien.has(o):
			a_quien.append(o)
	var partes: Array = []
	for v in a_quien:
		var d: float = corte_viento(e, v, e.cortes_viento)
		partes.append("%s %s" % [(v as Combatant).nombre, _pantalla._n(d)] if d > 0.0 else "%s lo esquiva" % (v as Combatant).nombre)
	_pantalla._update_hp()
	_pantalla._log_extra("💨 El corte de viento de %s sigue de largo: %s" % [_pantalla._etq(e), ", ".join(partes)])


# LA DOBLE GUADAÑA en el mapa (AbilityData.forma_mitades): a 't' le caen los golpes de las mitades del cono en
# las que esta (CombatTactico.mitades_que_toca), cada uno en SU tanda (0 la izquierda, 1 la derecha). Devuelve lo
# mismo que _enemy_resolver_golpes, sumado.
func _enemy_resolver_mitades(e: Combatant, ab: AbilityData, t: Combatant, escala: float,
		permitir_contra: bool, aplicar_efectos: bool, escala_prob: float) -> Dictionary:
	var out: Dictionary = {"total": 0.0, "conecto": 0, "estados": [], "contra": "", "defendio": false,
		"rastro": [], "robado": 0.0, "mult_elem": Elementos.mult_recibido(e.elemento_ataque, t)}
	for k in _pantalla.turno_mapa.agarres.mitades_que_toca(t):
		if not t.is_alive() or not e.is_alive():
			break
		var sub: Dictionary = _en._enemy_resolver_golpes(e, ab, t, 1, escala, permitir_contra and String(out["contra"]) == "",
			aplicar_efectos, escala_prob, int(k))
		out["total"] = float(out["total"]) + float(sub["total"])
		out["conecto"] = int(out["conecto"]) + int(sub["conecto"])
		out["estados"] += sub["estados"]
		out["rastro"] += sub["rastro"]
		out["robado"] = float(out["robado"]) + float(sub["robado"])
		out["defendio"] = bool(out["defendio"]) or bool(sub["defendio"])
		if String(sub["contra"]) != "":
			out["contra"] = String(sub["contra"])
	return out


# EL APRETON del Enrosque (29/09): el turno del ciempies que tiene a alguien enroscado. El daño de un basico que
# no se esquiva (le tiene rodeado) ni se para con la guardia (no hay por donde).
func _enemy_apretar(e: Combatant, presa: Combatant, cerrar: bool = true) -> void:
	var result := StatsMath.resolve_attack(e, presa, false, -1.0, 0.0, 0.0, false)
	# APRIETA MAS (el Nudo carmesi): cuantos mas turnos lleva, mas fuerte.
	var dmg: float = result.damage * e.dummy_dmg_out_mult * _pantalla.turno_mapa.agarres.mult_apreton(e)
	presa.take_damage(dmg)
	# EL APRETON (29/09): su dibujo propio en el mapa; el sprite enroscado aprieta a la vez (CombatTactico).
	var estilo_ap: int = CombatFX.Estilo.INSECTO_APRETON
	_pantalla.efectos._fx_golpe(e, presa, dmg, result.crit, false, e.elemento_ataque,
		estilo_ap, 1.0, false, "", AbilityData.Gesto.EN_SITIO, null, 0,
		float(result.get("mult_elem", 1.0)))
	var pj_p: PersonajeData = Game.estados_mapa.pj_de_combatant(presa)
	Game.desgaste.desgastar_armadura(pj_p)
	Game.contadores.contar_dano_recibido(dmg, pj_p)
	_pantalla._set_log("🐛 %s aprieta a %s y le inflige %s de daño." % [_pantalla._etq(e), presa.nombre, _pantalla._n(dmg)])
	_pantalla._update_hp()
	if not presa.is_alive():
		_pantalla.altas._caer_aliado(presa)
		if _pantalla.altas.derrota():
			_pantalla.final_pelea._end(false)
			return
	if cerrar:
		_pantalla.salidas._pausa_lectura()


# EL TURNO DEL QUE ENROSCA (05/11): aprieta a todas sus presas (el Nudo puede tener dos) y, si le queda una cabeza
# libre y despierta, esa muerde a otro que tenga a tiro. El ciempies normal solo aprieta, como siempre.
func _enemy_apretar_turno(e: Combatant) -> void:
	_pantalla.turno_mapa.agarres.contar_apreton(e)
	for presa in _pantalla.turno_mapa.agarres.presas_de(e):
		_enemy_apretar(e, presa, false)
		if _pantalla._state == _pantalla.State.FINISHED:
			return
	_morder_con_la_libre(e)
	if _pantalla._state == _pantalla.State.FINISHED:
		return
	_pantalla.salidas._pausa_lectura()


# LA CABEZA QUE NO ENROSCA (el Bicefalo): su mordisco a otro. A nadie a tiro, nada: no anda, esta atado a la presa.
func _morder_con_la_libre(e: Combatant) -> void:
	if e.cabeza_libre_mult <= 0.0 or bool(e.cabezas_este_turno[1]) or _pantalla.turno_mapa.agarres.presas_de(e).size() != 1:
		return
	var obj: Combatant = _pantalla.turno_mapa.agarres.a_tiro_de_la_libre(e)
	if obj == null:
		return
	var defendiendo: bool = (bool(_pantalla._defendiendo.get(obj, false)) or obj.en_guardia) \
		and _pantalla.turno_mapa.impactos.cubre_de_frente(obj, e)
	var result := StatsMath.resolve_attack(e, obj, defendiendo)
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, e)
	if result.evaded:
		_pantalla.efectos._fx_golpe(e, obj, 0.0, false, true, e.elemento_ataque, estilo, 1.0, false, "", AbilityData.Gesto.EN_SITIO)
		_pantalla._set_log("%s esquiva la otra cabeza de %s. 💨" % [obj.nombre, _pantalla._etq(e)])
		return
	var dmg: float = result.damage * e.cabeza_libre_mult * e.dummy_dmg_out_mult
	obj.take_damage(dmg)
	_pantalla.efectos._fx_golpe(e, obj, dmg, result.crit, false, e.elemento_ataque, estilo, 1.0, false, "",
		AbilityData.Gesto.EN_SITIO, null, 0, float(result.get("mult_elem", 1.0)))
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(obj)
	Game.desgaste.desgastar_armadura(pj)
	Game.contadores.contar_dano_recibido(dmg, pj)
	_pantalla._set_log("🐛 La otra cabeza de %s muerde a %s y le inflige %s de daño." % [_pantalla._etq(e), obj.nombre, _pantalla._n(dmg)])
	_pantalla._update_hp()
	if not obj.is_alive():
		_pantalla.altas._caer_aliado(obj)
		if _pantalla.altas.derrota():
			_pantalla.final_pelea._end(false)


# Tira los estados (StatusApplication) de una habilidad del enemigo 'e'. Respeta 'en_objetivo':
#   true  = al JUGADOR (debuff/DoT; tu resistencia a estados baja la probabilidad).
#   false = A SI MISMO (buff, p.ej. Fortaleza del slime de fuego): siempre prende.
# "A si mismo" es el ENEMIGO QUE LANZA, de ahi que 'e' venga por parametro: con varios bichos,
# leer un campo global haria que un slime se buffease a otro slime.
# N stacks por tirada (a.stacks). Devuelve los nombres aplicados para el log.
# filtro: "todos" = self + a-objetivo; "objetivo" = solo los que van a QUIEN encaja (debuff/DoT, se
# aplican por objetivo del area); "self" = solo los buffs propios (en_objetivo=false), UNA vez por uso.
# Los estados de una habilidad del bicho, en frases (06/11, pase de textos): lo que le pone a los tuyos -> "Causa X";
# lo suyo (las entradas con "(a sí mismo)") -> "<el bicho> recibe Y".
func _estados_txt(e: Combatant, lista: Array) -> String:
	var a_otros: Array = []
	var propios: Array = []
	for s in lista:
		var t: String = String(s)
		if t.ends_with(" (a sí mismo)"):
			propios.append(t.trim_suffix(" (a sí mismo)"))
		elif t.begins_with("¶"):
			a_otros.append("%s %s" % [_pantalla._etq(e), t.substr(1)])
		else:
			a_otros.append("·" + t)
	if not propios.is_empty():
		a_otros.append("%s recibe %s" % [_pantalla._etq(e), ", ".join(propios)])
	return _pantalla._frase_estados(a_otros)
