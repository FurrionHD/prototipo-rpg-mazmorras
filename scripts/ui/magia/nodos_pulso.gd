# ============================================================
# LO QUE HACEN EN LA PELEA LOS NODOS DEL PULSO MENOR (06/12, memoria arboles-magia-pulso-menor). Lo llaman nodos_magia
# (empezar, mult, tras_golpe), combat_magia (atraviesa) y turno_jugador (empieza_turno); los campos, en campos_arbol.gd.
# Alcance largo, Iman fuerte y Empujon son campos de siempre (forma_radio, forma_iman, forma_tiron); el Rebote es la cadena
# de la Descarga con un salto (rebote_a_otro); el Pulso doble, doble_prob. La pelea la lleva la sala: todo esto corre alli.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const META_MARTILLO := &"pulso_martilleo"   # en quien lanza: {"obj": Combatant, "n": int, "dio": bool}

var _pantalla: Pantalla
var _martillo_obj: Combatant = null   # a quien le toca el Martilleo en ESTE lanzamiento
var _martillo_m: float = 1.0
var sello = preload("res://scripts/ui/magia/sello_pulso.gd").new()   # (07/12) el Sello arcano (Nv5)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	sello.montar(pantalla)


func _lanza() -> Combatant:
	return _pantalla.magia._lanza()


# ATRAVIESA: al reparto del mapa (solo el primero que se cruza) le suma los de detras en la linea, con lo suyo cada uno.
func atraviesa(spell: SpellData, reparto: Array, punto: Variant) -> Array:
	if spell.atraviesa.is_empty() or reparto.is_empty() or not (punto is Vector2) or spell.lanza_cielo:
		return reparto   # (11/12) desde el cielo no hay "de detras": lo hace nodos_venablo.reparto
	var primero: Combatant = reparto[0]["c"]
	var esc0: float = float(reparto[0]["escala"])
	var out: Array = reparto.duplicate()
	var i: int = 0
	for v in _pantalla.turno_mapa.hechizos_mapa.fila_del_proyectil(spell, _lanza(), punto):
		if i >= spell.atraviesa.size():
			break
		if v == primero or not (v as Combatant).is_alive():
			continue
		out.append({"c": v, "escala": esc0 * float(spell.atraviesa[i])})
		i += 1
	return out


# Al soltarlo: el MARTILLEO sobre el primero (el que se lleva el Pulso). Se cuenta aqui, una vez por lanzamiento.
func empezar(spell: SpellData, reparto: Array) -> void:
	_martillo_obj = null
	_martillo_m = 1.0
	if spell.martilleo_paso <= 0.0 or reparto.is_empty():
		return
	var lanza: Combatant = _lanza()
	var obj: Combatant = reparto[0]["c"]
	var st: Dictionary = lanza.get_meta(META_MARTILLO, {})
	var n: int = int(st.get("n", 0)) if st.get("obj") == obj else 0
	_martillo_obj = obj
	_martillo_m = 1.0 + minf(spell.martilleo_paso * n, spell.martilleo_tope)
	if n > 0:
		_pantalla._log_extra("💥 Martilleo: el Pulso de %s pega un %d %% más a %s." % [
			lanza.nombre, int(roundf((_martillo_m - 1.0) * 100.0)), _pantalla._etq(obj)])
	lanza.set_meta(META_MARTILLO, {"obj": obj, "n": n + 1, "dio": true})


# Al empezar un turno de 'c': si en el anterior no le dio con el Pulso, el Martilleo se pierde.
func empieza_turno(c: Combatant) -> void:
	if c == null or not c.has_meta(META_MARTILLO):
		return
	var st: Dictionary = c.get_meta(META_MARTILLO)
	if not bool(st.get("dio", false)):
		c.remove_meta(META_MARTILLO)
		return
	st["dio"] = false
	c.set_meta(META_MARTILLO, st)


# Lo que multiplica ESTE golpe a 'o': el Martilleo (solo al primero) y el EMPUJON contra la pared.
func mult(spell: SpellData, o: Combatant) -> float:
	var m: float = 1.0
	if o == _martillo_obj:
		m *= _martillo_m
	if contra_la_pared(spell, o):
		m *= 1.0 + spell.pared_mult
	return m


# ¿El empujon de este hechizo estampa a 'o' contra la pared (o el borde de la arena) antes de acabar?
func contra_la_pared(spell: SpellData, o: Combatant) -> bool:
	if spell.pared_mult <= 0.0 or spell.forma_tiron >= 0.0 or _pantalla.turno_mapa == null:
		return false
	return bool(_pantalla.turno_mapa.tirones.choque_de_tiron(o, _lanza(), spell.forma_tiron).get("pared", false))


# Tras un golpe que ha entrado: DISIPAR (le quita una mejora) y ATURDE (prende el Aturdido: cargas en su barra).
func tras_golpe(spell: SpellData, o: Combatant, dmg: float = 0.0) -> void:
	if not o.is_alive():
		return
	sello.poner(spell, o, dmg, _lanza())
	if spell.disipa_prob > 0.0 and randf() < spell.disipa_prob:
		var quitable: Array = []
		for e in o.statuses:
			var id: int = e.id()
			if not bool(e.d.get("debuff", false)) and not bool(e.d.get("de_la_pelea", false)) \
					and id != StatusEffects.Id.MOJADO and StatusEffects.se_puede_disipar(id) and not quitable.has(id):
				quitable.append(id)
		if not quitable.is_empty():
			var id_q: int = quitable.pick_random()
			o.quitar_estado(id_q)
			_pantalla._log_extra("✨ El Pulso le quita a %s %s." % [_pantalla._etq(o),
				str(StatusEffects.def(id_q).get("nombre", "?"))])
	if spell.aturde_prob > 0.0 and not o.es_inmune(StatusEffects.Id.ATURDIDO):
		var p: float = StatusEffects.prob_final(spell.aturde_prob, _lanza(), o, StatusEffects.Id.ATURDIDO)
		if randf() < p:
			o.apply_status(StatusEffects.Id.ATURDIDO)
			if o.has_status(StatusEffects.Id.ATURDIDO):
				_pantalla._log_extra("💫 El Pulso deja a %s Aturdido." % _pantalla._etq(o))
			else:
				_pantalla._log_extra("💫 El Pulso sacude a %s (%s)." % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.ATURDIDO)])
