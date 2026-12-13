# ============================================================
# LO QUE HACEN LOS NODOS DE FORTALEZA (10/12; memoria arboles-magia-fortaleza; campos en campos_raras.gd). Lo llaman con
# una linea:
#   aliados()      combat_magia: a quien le llega (alrededor de ti, o con A DISTANCIA alrededor del sitio que apuntas)
#   tras_poner()   combat_magia, tras ponerle la Fortaleza a cada uno: su fuerza (+25 %, Mas fuerza, +1 %/nivel), sus turnos,
#                  Sin miedo, Furia propia, Aguante al lanzarla
#   poner_campo()  combat_magia: el CAMPO DE FUERZA (la fuerza se queda en el suelo; solo vale dentro)
#   empieza_turno() / fin_turno()  turno_jugador: dentro del campo te la da al empezar; al acabar, el Aguante del campo si
#                  sigues dentro, y si has salido se pierde (al ACABAR el turno: el jefe, "para que no se haga trampa")
# El campo se ve con su dibujo aprobado en bucle (campo_dibujos.gd, estilo 22 de charcos_vista).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")
const ESTILO_PROVISIONAL := 22.0   # (10/12) el campo de fuerza de charcos_vista (aprobado en bucle)

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa
var _mag:
	get: return _pantalla.magia
var _n: int = 0


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Los turnos que dura (Dura mas, y la Oracion corta le quita un 33 %).
static func turnos(spell: SpellData) -> int:
	var base: int = spell.fort_turnos if spell.fort_turnos > 0 else int(StatusEffects.def(StatusEffects.Id.FORTALEZA).get("turns", 3))
	return maxi(1, roundi(float(base) * spell.fort_turnos_mult))


func aliados(spell: SpellData, lanza: Combatant, punto: Variant) -> Array:
	if not spell.fort_distancia or not (punto is Vector2) or _tm == null:
		return _tm.hechizos_mapa.aliados_hechizo(spell, lanza)
	var f = CombatFormas.circulo(punto, spell.forma_radio)
	var out: Array = []
	for c in _pantalla._aliados_vivos():
		if _tm.cuerpo_de(c) != null and f.toca(_tm.bulto_de(c)):
			out.append(c)
	return out


func tras_poner(spell: SpellData, c: Combatant, del_campo: bool = false) -> void:
	var inst = c.get_status(StatusEffects.Id.FORTALEZA) if c != null else null
	if inst == null:
		return
	inst.extras["m_atk_mult"] = 1.0 + spell.fort_fuerza
	if not del_campo and (spell.fort_turnos > 0 or spell.fort_turnos_mult < 1.0):
		inst.turns = turnos(spell)
	if spell.fort_sin_miedo:
		inst.extras["sin_miedo"] = true
		c.quitar_estado(StatusEffects.Id.MIEDO)
		c.quitar_estado(StatusEffects.Id.DEBIL)
	if spell.fort_furia > 0.0 and c == _mag._lanza():
		inst.extras["m_spell_dmg_mult"] = 1.0 + spell.fort_furia
	if del_campo or spell.fort_campo:
		inst.extras["de_campo"] = true
	elif spell.fort_aguante > 0.0 and c.max_energy > 0.0:
		c.regen_energy(c.max_energy * spell.fort_aguante)


func poner_campo(spell: SpellData, lanza: Combatant) -> void:
	if not spell.fort_campo or _pantalla._espejo or lanza == null or _tm == null or _tm.cuerpo_de(lanza) == null:
		return
	var t: int = turnos(spell)
	var f = CombatFormas.circulo(_tm.pies_de(lanza), spell.fort_campo_radio)
	f.apertura = ESTILO_PROVISIONAL
	var clase: int = _TZonas.clase(_tm, lanza)
	_n += 1
	var clave: String = _tm.charcos.clave_charco(clase, _tm.huellas_red._cod(lanza)) + "_fuerza%d" % _n
	_tm._charcos[clave] = {"dueno": lanza, "f": f, "turnos": t, "max": t, "ab": AbilityData.new(), "clase": clase,
		"jugador": true, "grande": "campo_fuerza", "spell": spell}
	_tm.huellas_red._anotar_huella_red(lanza, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, lanza)
	_pantalla._log_extra("💪 La fuerza de %s se queda en el suelo: solo vale dentro." % lanza.nombre)


func _campo_de(c: Combatant) -> Dictionary:
	if _tm == null or c == null or _tm.cuerpo_de(c) == null:
		return {}
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if String(ch.get("grande", "")) == "campo_fuerza" and (ch["dueno"] as Combatant).is_alive() \
				and (ch["f"]).toca(_tm.bulto_de(c)):
			return ch
	return {}


# Al empezar su turno dentro del campo: la fuerza (si no la tenia).
func empieza_turno(c: Combatant) -> void:
	if _pantalla._espejo:
		return
	var ch: Dictionary = _campo_de(c)
	if ch.is_empty() or c.has_status(StatusEffects.Id.FORTALEZA):
		return
	c.apply_status(StatusEffects.Id.FORTALEZA, maxi(1, int(ch["turnos"])))
	tras_poner(ch["spell"], c, true)


# Al acabar su turno: dentro, el Aguante del campo; fuera, la fuerza del campo se va.
func fin_turno(c: Combatant) -> void:
	if _pantalla._espejo or c == null:
		return
	var inst = c.get_status(StatusEffects.Id.FORTALEZA)
	if inst == null or not bool(inst.extra("de_campo", false)):
		return
	var ch: Dictionary = _campo_de(c)
	if ch.is_empty():
		c.quitar_estado(StatusEffects.Id.FORTALEZA)
		_pantalla._log_extra("💪 %s sale del campo y pierde la fuerza." % c.nombre)
		return
	var sp: SpellData = ch["spell"]
	if sp.fort_aguante_campo > 0.0 and c.max_energy > 0.0:
		c.regen_energy(c.max_energy * sp.fort_aguante_campo)
		_pantalla._log_extra("💪 %s recupera aliento en el campo." % c.nombre)
