# ============================================================
# LO QUE HACEN LOS NODOS DE MAR DE BRASAS (11/12; campos en scripts/items/magia/campos_epicas.gd, memoria
# arboles-magia-mar-de-brasas). Lo llaman con una linea:
#   geiser()        hechizos_mapa.reparto_hechizo: el chorro del mas cercano de dentro
#   mult()          nodos_magia.mult_golpe: la Segunda ola pega su parte
#   tras_golpe()    nodos_magia.tras_golpe: Ceniza (Cegado) y Sin sitio donde pisar (no esquiva hasta su turno)
#   tras_hechizo()  nodos_magia.tras_hechizo: guarda la Segunda ola
#   empieza_turno() turno_jugador: rompe la Segunda ola donde la tiraste. true si ya no queda nadie.
# Mar que se queda (suelo_turnos), Prende mas, la franja larga, ancha y estrecha van con campos que ya existian.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _olas: Dictionary = {}     # Combatant (quien la lanzo) -> {spell, punto}
var _rompiendo: bool = false   # esta rompiendo la Segunda ola: pega su parte y no deja otra
var _geiser_de: Combatant = null   # el que se lleva el chorro en el reparto de este lanzamiento


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# GEISER: el primero del reparto (el mas cercano de dentro, como en las habilidades) cobra ademas su chorro.
func geiser(spell: SpellData, reparto: Array) -> void:
	if spell.geiser <= 0.0 or reparto.is_empty():
		return
	reparto[0]["escala"] = float(reparto[0]["escala"]) * (1.0 + spell.geiser)
	reparto[0]["geiser"] = true
	_geiser_de = reparto[0]["c"]


func mult(spell: SpellData, _o: Combatant) -> float:
	return spell.segunda_ola if _rompiendo and spell.segunda_ola > 0.0 else 1.0


func tras_golpe(spell: SpellData, o: Combatant) -> void:
	var yo: Combatant = _mag._lanza()
	# EL GEISER SE VE (la Columna, la 1 del jefe): un adorno sobre el que se lleva el chorro, que viaja a los espejos como un golpe.
	if spell.geiser > 0.0 and o == _geiser_de:
		_geiser_de = null
		_pantalla.efectos._fx_golpe(yo, o, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.ARBOL_GEISER, 1.0, true)
		_pantalla._log_extra("🌋 El suelo escupe un géiser de lava bajo %s." % _pantalla._etq(o))
	if spell.ceniza > 0.0 and not o.es_inmune(StatusEffects.Id.CEGUERA) \
			and randf() < StatusEffects.prob_final(spell.ceniza, yo, o, StatusEffects.Id.CEGUERA):
		o.apply_status(StatusEffects.Id.CEGUERA)
		_pantalla._log_extra("🌫 La ceniza ciega a %s." % _pantalla._etq(o))
	if spell.sin_pisar and not o.has_meta(&"sin_esquiva"):
		o.set_meta(&"sin_esquiva", true)   # se lo quita su turno (combat_enemigos, como el Suelo traicionero)
		_pantalla._log_extra("🔥 %s no tiene donde pisar: no esquivará hasta su turno." % _pantalla._etq(o))


func tras_hechizo(spell: SpellData, punto: Variant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if spell.segunda_ola <= 0.0 or _rompiendo or not en_mapa or not (punto is Vector2) or yo == null:
		return
	_olas[yo] = {"spell": spell, "punto": punto}


func empieza_turno(c: Combatant) -> bool:
	if _pantalla._espejo or c == null or not _olas.has(c):
		return false
	var st: Dictionary = _olas[c]
	_olas.erase(c)
	if not c.is_alive() or _pantalla._vivos().is_empty():
		return false
	var spell: SpellData = st["spell"]
	var reparto: Array = _pantalla.turno_mapa.hechizos_mapa.reparto_hechizo(spell, c, st["punto"])
	if reparto.is_empty():
		_pantalla._log_extra("🔥 La segunda ola de %s rompe en vacío." % c.nombre)
		return false
	_pantalla._log_extra("🔥 La lava vuelve a romper: segunda ola de %s." % c.nombre)
	_rompiendo = true
	var tocados: Array = _mag.lanzar_de_enemigo(c, spell, st["punto"], reparto[0]["c"])
	_rompiendo = false
	var rematados: Array = []
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive() and not rematados.has(t):
			rematados.append(t)
			_pantalla.muertes._morir_enemigo(t)
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()
	return _pantalla._vivos().is_empty()
