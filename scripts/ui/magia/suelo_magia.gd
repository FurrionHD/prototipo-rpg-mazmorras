# ============================================================
# EL SUELO QUE SE QUEDA DE LAS MAGIAS (10/12; memorias arboles-magia-andanada/-rayo/-torrente): Suelo en llamas (Andanada),
# Aire cargado (Rayo) y Charcos (Torrente). Campos: suelo_turnos, suelo_estado, suelo_prob, suelo_dano
# (scripts/items/magia/campos_poco_comunes.gd).
#
# Va con las zonas del jugador (turno_mapa._charcos, "jugador": se ven, viajan a los espejos y se secan en los turnos de
# su dueño: charcos.charcos_empezar_turno). Al ENEMIGO que EMPIEZA su turno dentro (charcos.charcos_turno_enemigo llama a
# turno_enemigo): suelo_dano del daño del hechizo y suelo_prob de suelo_estado. A los tuyos no les hace nada.
#
# EL DIBUJO (estilos 16 fuego, 17 agua, 18 rayo de charcos_vista) ESTA PENDIENTE DE SU VISTO BUENO (lamina).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")
const ESTILO_FUEGO := 16.0
const ESTILO_AGUA := 17.0
const ESTILO_RAYO := 18.0
const ESTILO_OBSIDIANA := 26.0   # (13/12) Shock termico: Obsidiana que corta
const ESTILO_VAPOR := 27.0       # (13/12) Shock termico: Vapor
const ESTILO_GRIETAS := 29.0     # (13/12) Fauces del Vacío: Las grietas no se cierran (eclipse_queda.gd)

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa
var _n: int = 0   # para que cada zona tenga su clave


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Deja el suelo de 'spell' en esas formas (circulos o lineas de CombatFormas), de 'dueno'.
func poner(spell: SpellData, dueno: Combatant, formas: Array) -> void:
	if _pantalla._espejo or spell.suelo_turnos <= 0 or dueno == null or _tm == null or _tm.cuerpo_de(dueno) == null:
		return
	var estilo: float = ESTILO_FUEGO
	match int(spell.suelo_estado):
		StatusEffects.Id.MOJADO:
			estilo = ESTILO_AGUA
		StatusEffects.Id.RAYO:
			estilo = ESTILO_RAYO
		StatusEffects.Id.CEGUERA:
			estilo = ESTILO_VAPOR
		StatusEffects.Id.SANGRADO:
			estilo = ESTILO_OBSIDIANA
	if spell.suelo_mapa == SueloRoto.Tipo.MAGIA_ECLIPSE:
		estilo = ESTILO_GRIETAS
	for f in formas:
		if f == null:
			continue
		var clase: int = _TZonas.clase(_tm, dueno)   # (13/12) cada una su hueco: si no, al jugador solo le llegaba la ultima
		f.apertura = estilo
		_n += 1
		var clave: String = _tm.charcos.clave_charco(clase, _tm.huellas_red._cod(dueno)) + "_suelo%d" % _n
		# 'ab' vacia: las zonas del jugador la leen (la nube de humo, su nube_estado) y asi no hace nada que no sea suyo.
		_tm._charcos[clave] = {"dueno": dueno, "f": f, "turnos": spell.suelo_turnos, "max": spell.suelo_turnos,
			"ab": AbilityData.new(), "clase": clase, "jugador": true, "grande": "suelo_magia", "spell": spell}
		_tm.huellas_red._anotar_huella_red(dueno, clase, f, 1.0)
		_tm.charcos_vista._charco_visible(clave, f, 1.0, dueno)


# Al empezar 'e' (un enemigo) su turno: cada suelo de magia en el que este le hace lo suyo (una vez por suelo de cada dueño
# y hechizo, aunque pise varios circulos del mismo: las bolas de una Andanada se solapan).
func turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo or e == null or not e.is_alive() or _tm == null:
		return
	var ya: Dictionary = {}
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if ch.is_empty() or String(ch.get("grande", "")) != "suelo_magia" or not (ch["f"]).toca(_tm.bulto_de(e)):
			continue
		var dueno: Combatant = ch["dueno"]
		var spell: SpellData = ch["spell"]
		if dueno == null or not dueno.is_alive() or spell == null or ya.has([dueno, spell]):
			continue
		ya[[dueno, spell]] = true
		_le_hace(dueno, spell, e)
		if not e.is_alive():
			return


func _le_hace(dueno: Combatant, spell: SpellData, e: Combatant) -> void:
	var dicho: Array = []
	if spell.suelo_dano > 0.0:
		var res: Dictionary = StatsMath.resolve_spell(dueno, e, spell, int(spell.elemento), spell.suelo_dano)
		var d: float = float(res.get("damage", 0.0))
		if d > 0.0:
			e.take_damage(d)
			if spell.suelo_mapa == SueloRoto.Tipo.MAGIA_ECLIPSE:   # (13/12) salta un gusanito de la grieta y le muerde (con su numero)
				_pantalla.efectos._fx_golpe(null, e, d, bool(res.get("crit", false)), false, int(spell.elemento), CombatFX.Estilo.ARBOL_GUSANO)
				_pantalla.efectos.verdadero.de_golpe(dueno, e, d, true)
			else:
				_pantalla.efectos._fx_golpe(dueno, e, d, false, false, int(spell.elemento),
					_pantalla.efectos._estilo_hechizo(spell, int(spell.elemento), false, true), 1.0, true)
			_pantalla.pasivas_mult._apuntar_dano(e, d, dueno)
			dicho.append(_pantalla._n(d))
	if e.is_alive() and spell.suelo_estado >= 0 and not e.es_inmune(spell.suelo_estado) \
			and randf() < StatusEffects.prob_final(spell.suelo_prob, dueno, e, spell.suelo_estado):
		e.apply_status(spell.suelo_estado)
		dicho.append(String(StatusEffects.def(spell.suelo_estado).get("nombre", "")))
	if not dicho.is_empty():
		_pantalla._set_log("%s pisa lo que dejó %s: %s." % [_pantalla._etq(e), spell.nombre, ", ".join(dicho)])
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)
