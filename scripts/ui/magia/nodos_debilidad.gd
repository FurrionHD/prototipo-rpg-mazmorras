# ============================================================
# LO QUE HACEN LOS NODOS DE DEBILIDAD (10/12; memoria arboles-magia-debilidad; campos en campos_raras.gd). Lo llaman con una
# linea:
#   tras_poner()    combat_magia, tras tirar la Debil a cada uno: su fuerza (-20 %, Mas debil, +1 %/nivel), sus turnos (Dura
#                   mas; la ORACION CORTA le quita un 33 %: el jefe, "hacer los buffs mas debiles es un poco mierda"), la
#                   DOBLE MALDICION (Vulnerable), LO QUE PIERDE LO GANAS (marca), QUITA MEJORAS
#   tras_golpe()    acciones y golpe_hab: quien pega a un maldito con la marca gana Fuerza robada
#   poner_campo()   combat_magia: el CAMPO DE QUEBRANTO (tipo Mortenax Blade, idea del jefe)
#   turno_enemigo() charcos.charcos_turno_enemigo: dentro, Vulnerable (y Reciben mas); fuera, se le va
#   (oyente de golpes) GOLPES QUE CARGAN: cada golpe a uno de dentro, una carga; con deb_cargas, PUAS DEL SUELO a todos
# El campo se ve con su dibujo aprobado en bucle (campo_dibujos.gd, estilo 23): las marcas de carga y las PUAS que salen.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const ESTILO_PROVISIONAL := 23.0   # (10/12) el campo de quebranto de charcos_vista (aprobado en bucle), con sus puas

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa
var _mag:
	get: return _pantalla.magia
var _pegando: bool = false
var _n: int = 0


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	Combatant.oyentes_golpe = Combatant.oyentes_golpe.filter(func(x): return (x as Callable).is_valid())
	Combatant.oyentes_golpe.append(_oir)


static func turnos(spell: SpellData) -> int:
	var base: int = spell.deb_turnos if spell.deb_turnos > 0 else int(StatusEffects.def(StatusEffects.Id.DEBIL).get("turns", 3))
	return maxi(1, roundi(float(base) * spell.deb_turnos_mult))


func tras_poner(spell: SpellData, c: Combatant) -> void:
	var inst = c.get_status(StatusEffects.Id.DEBIL) if c != null else null
	if inst == null:
		return
	inst.extras["m_atk_mult"] = 1.0 - spell.deb_fuerza
	inst.turns = turnos(spell)
	if spell.deb_roba:
		inst.extras["roba"] = true
	if spell.deb_vulnerable and not c.es_inmune(StatusEffects.Id.VULNERABLE):
		c.apply_status(StatusEffects.Id.VULNERABLE, turnos(spell))
	if spell.deb_quita > 0.0 and randf() < spell.deb_quita:
		var quitable: Array = []
		for e in c.statuses:
			var id: int = e.id()
			if not bool(e.d.get("debuff", false)) and not bool(e.d.get("de_la_pelea", false)) \
					and StatusEffects.se_puede_disipar(id) and not quitable.has(id):
				quitable.append(id)
		if not quitable.is_empty():
			var id_q: int = quitable.pick_random()
			c.quitar_estado(id_q)
			_pantalla._log_extra("🦴 La debilidad le quita a %s %s." % [_pantalla._etq(c), str(StatusEffects.def(id_q).get("nombre", "?"))])


# Quien pega a un maldito con la marca de Lo que pierde, lo ganas: Fuerza robada (+5 % de ataque, hasta 3, 2 turnos).
func tras_golpe(atacante: Combatant, obj: Combatant) -> void:
	if atacante == null or obj == null:
		return
	var inst = obj.get_status(StatusEffects.Id.DEBIL)
	if inst == null or not bool(inst.extra("roba", false)):
		return
	atacante.apply_status(StatusEffects.Id.FUERZA_ROBADA)
	_pantalla._log_extra("😤 %s le roba fuerza a %s." % [atacante.nombre, _pantalla._etq(obj)])


func poner_campo(spell: SpellData, punto: Variant) -> void:
	var yo: Combatant = _mag._lanza()
	if not spell.deb_campo or _pantalla._espejo or yo == null or not (punto is Vector2) or _tm == null:
		return
	var f = CombatFormas.circulo(punto, spell.deb_campo_radio)
	f.apertura = ESTILO_PROVISIONAL
	var clase: int = _tm.charcos.CLASE_SAVIA
	_n += 1
	var t: int = turnos(spell)
	var clave: String = _tm.charcos.clave_charco(clase, _tm.huellas_red._cod(yo)) + "_quebranto%d" % _n
	_tm._charcos[clave] = {"dueno": yo, "f": f, "turnos": t, "max": t, "ab": AbilityData.new(), "clase": clase,
		"jugador": true, "grande": "campo_quebranto", "spell": spell, "cargas": 0, "clave": clave}
	_tm.huellas_red._anotar_huella_red(yo, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, yo)
	var vis = _tm.charcos_vista._charco_vis.get(clave)
	if vis != null and is_instance_valid(vis):
		vis.cargas_max = spell.deb_cargas   # las marcas (0 sin Golpes que cargan)
	_pantalla._log_extra("🦴 %s deja un campo de quebranto." % yo.nombre)
	for e in _pantalla._vivos():
		_quebrar(spell, e, f.toca(_tm.bulto_de(e)))


func _campo_de(c: Combatant) -> Dictionary:
	if _tm == null or c == null or _tm.cuerpo_de(c) == null:
		return {}
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if String(ch.get("grande", "")) == "campo_quebranto" and (ch["f"]).toca(_tm.bulto_de(c)):
			return ch
	return {}


# Dentro: Vulnerable del campo (con Reciben mas); fuera: el del campo se va.
func _quebrar(spell: SpellData, e: Combatant, dentro: bool) -> void:
	var inst = e.get_status(StatusEffects.Id.VULNERABLE)
	if dentro:
		if inst == null and not e.es_inmune(StatusEffects.Id.VULNERABLE):
			e.apply_status(StatusEffects.Id.VULNERABLE, 99)
			inst = e.get_status(StatusEffects.Id.VULNERABLE)
		if inst != null:
			inst.extras["de_quebranto"] = true
			if spell != null and spell.deb_recibe > 0.0:
				inst.extras["m_dmg_taken_mult"] = 1.0 + spell.deb_recibe
	elif inst != null and bool(inst.extra("de_quebranto", false)):
		e.quitar_estado(StatusEffects.Id.VULNERABLE)


func turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo or e == null or not e.is_alive():
		return
	var ch: Dictionary = _campo_de(e)
	_quebrar(ch.get("spell"), e, not ch.is_empty())


# GOLPES QUE CARGAN: un golpe encajado por uno de dentro carga el campo; con deb_cargas, las puas.
func _oir(c: Combatant, _cuanto: float) -> void:
	if _pegando or _pantalla == null or _pantalla._espejo or c == null or not _pantalla._enemies.has(c):
		return
	var ch: Dictionary = _campo_de(c)
	if ch.is_empty():
		return
	var spell: SpellData = ch["spell"]
	if spell.deb_cargas <= 0:
		return
	ch["cargas"] = int(ch["cargas"]) + 1
	var vis = _tm.charcos_vista._charco_vis.get(String(ch.get("clave", "")))
	var hay_vis: bool = vis != null and is_instance_valid(vis)
	if hay_vis:
		vis.cargas = int(ch["cargas"])
	if int(ch["cargas"]) < spell.deb_cargas:
		return
	ch["cargas"] = 0
	if hay_vis:
		vis.cargas = 0
		vis.puas()   # las PUAS salen del suelo
	var dueno: Combatant = ch["dueno"]
	var puas: SpellData = spell.duplicate()
	puas.dano_base = spell.deb_puas_dano
	_pantalla._log_extra("🦴 ¡Salen púas del suelo del campo!")
	for e in _pantalla._vivos():
		if not (ch["f"]).toca(_tm.bulto_de(e)):
			continue
		var d: float = float(StatsMath.resolve_spell(dueno, e, puas, Elementos.Elemento.NINGUNO, 1.0).get("damage", 0.0))
		if d <= 0.0:
			continue
		_pegando = true
		e.take_damage(d)
		_pegando = false
		_pantalla.pasivas_mult._apuntar_dano(e, d, dueno)
		_pantalla.efectos._fx_golpe(dueno, e, d, false, false, Elementos.Elemento.NINGUNO,
			_pantalla.efectos._estilo_hechizo(puas, Elementos.Elemento.NINGUNO, false, true), 1.0, true)
		if not e.is_alive():
			_pantalla.muertes._morir_enemigo(e)
