# ============================================================
# LO QUE HACEN LOS NODOS DEL SHOCK TERMICO FULMINANTE (13/12; campos en scripts/items/magia/campos_epicas.gd, memoria
# arboles-magia-shock-termico). EL SHOCK es la regla general de elements.gd (AMPLIFICA_POR_ESTADO): el golpe de AGUA sobre
# algo con Quemadura hace un 50 % mas y la gasta. Aqui se mira si ESTE golpe lo hace y se cuelga lo del arbol:
#   antes_del_golpe()  golpes_magia, antes de calcular el golpe: apunta su elemento y si va a hacer el shock
#   mult()             nodos_magia.mult_golpe: SHOCK MAS FUERTE (el 50 % general pasa a shock_mult)
#   tras_golpe()       nodos_magia.tras_golpe: VIDRIO ROTO (Vulnerable), ESCARCHA (cargas de Congelado), CRISTAL y el
#                      TERCER GOLPE (uno de Hielo con tercer_golpe de un golpe; el doble al que ha sufrido el shock)
# Centro al rojo, Siempre prende (prob_estado), Mas alcance, Circulo mas grande y el suelo (Vapor, Obsidiana que corta:
# suelo_magia.gd) van con campos que ya existian. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
# La diagonal del cuerpo desde la que ya es «grande» para el Cristal (medido 13/12: los normales, hasta 75 la Segadora; el
# Coloso 97, el Golem de arcilla 99, el Rey Slime 116).
const CUERPO_GRANDE := 90.0
const SHOCK_GENERAL := 1.5   # elements.gd: Quemadura -> Agua x1,5 (lo que ya pone resolve_spell)

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _elem: int = -1          # el elemento del golpe que se esta dando
var _shock: bool = false     # este golpe (de agua) cae sobre una Quemadura: hace el shock
var _foco: float = 1.0       # lo que le toca por donde esta (el centro pega mas que el borde)
var _frac: float = 1.0       # la parte de un golpe
var _tercero: bool = false   # se esta dando el tercer golpe (no vuelve a dar otro)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func antes_del_golpe(spell: SpellData, o: Combatant, elem: int, foco: float, frac: float) -> void:
	_elem = elem
	_foco = foco
	_frac = frac
	_shock = spell != null and o != null and elem == Elementos.Elemento.AGUA and o.has_status(StatusEffects.Id.QUEMADURA)


func mult(spell: SpellData, _o: Combatant) -> float:
	if _shock and spell.shock_mult > 0.0:
		return (1.0 + spell.shock_mult) / SHOCK_GENERAL
	return 1.0


func tras_golpe(spell: SpellData, o: Combatant) -> void:
	if spell == null or o == null or _tercero:
		return
	var hubo: bool = _shock
	_shock = false
	if hubo and o.is_alive():
		if spell.shock_vulnerable > 0:
			o.apply_status(StatusEffects.Id.VULNERABLE, spell.shock_vulnerable)
		if spell.shock_congela > 0 and not o.es_inmune(StatusEffects.Id.CONGELADO):
			if o.sumar_cargas_control(StatusEffects.Id.CONGELADO, spell.shock_congela):
				_pantalla._log_extra("❄ El agua se hiela sobre %s y queda Congelado." % _pantalla._etq(o))
	# EL TERCER GOLPE: tras el ultimo golpe (el de agua), uno de Hielo: el vidrio que se rompe.
	if spell.tercer_golpe > 0.0 and _elem == Elementos.Elemento.AGUA and o.is_alive():
		_tercer_golpe(spell, o, hubo)
	# EL CRISTAL va el ultimo: si no, el tercer golpe de este mismo hechizo lo romperia al momento.
	# (13/12, el jefe: "los enemigos mas grandes, como el golem, el rey slime o el minotauro, no se cristalizan") ni
	# los jefes, ni los de cuerpo grande (CUERPO_GRANDE), ni los que lo digan en su ficha (inmune_estados: el Trent)
	if hubo and o.is_alive() and spell.cristal_turnos > 0 and not _no_cabe(o):
		o.apply_status(StatusEffects.Id.CRISTAL, spell.cristal_turnos)
		if o.has_status(StatusEffects.Id.CRISTAL):
			_pantalla._log_extra("💎 %s queda como el vidrio." % _pantalla._etq(o))


# No le cabe un cristal: jefe, inmune por su ficha o cuerpo demasiado grande. NO vale combat_basico._es_grande: compara con
# quien ataca y hasta un slime sale «grande».
func _no_cabe(o: Combatant) -> bool:
	if o.es_jefe or o.es_inmune(StatusEffects.Id.CRISTAL):
		return true
	var tm = _pantalla.turno_mapa
	return tm != null and tm.cuerpo_de(o) != null and tm.bulto_de(o).size.length() >= CUERPO_GRANDE


func _tercer_golpe(spell: SpellData, o: Combatant, hubo: bool) -> void:
	var lanza: Combatant = _mag._lanza()
	var sp: SpellData = spell.duplicate()
	sp.elemento = Elementos.Elemento.HIELO
	sp.elemento_mix = {}
	var res: Dictionary = StatsMath.resolve_spell(lanza, o, sp, Elementos.Elemento.HIELO, _frac * spell.tercer_golpe * (2.0 if hubo else 1.0))
	var dmg: float = float(res.get("damage", 0.0)) * _foco
	if dmg <= 0.0:
		return
	_tercero = true
	o.take_damage(dmg)
	_tercero = false
	_pantalla.pasivas_mult._apuntar_dano(o, dmg, lanza)
	# el dibujo: el del salpicon del hechizo (los cristales de obsidiana que revientan), de Hielo; viaja como golpe
	_pantalla.efectos._fx_golpe(lanza, o, dmg, bool(res.get("crit", false)), false, Elementos.Elemento.HIELO,
		_pantalla.efectos._estilo_hechizo(spell, Elementos.Elemento.HIELO, false, true), 0.6, false)
	_pantalla.efectos.verdadero.de_golpe(lanza, o, dmg, true)   # (13/12)
	_pantalla._log_extra("🧊 El vidrio se rompe sobre %s y le inflige %s de daño%s." % [_pantalla._etq(o), _pantalla._n(dmg),
		" (el doble: había sufrido el shock)" if hubo else ""])
