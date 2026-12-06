# ============================================================
# LO QUE HACEN EN LA PELEA LOS NODOS DE LA LUZ RESTAURADORA (06/12, memoria arboles-magia-luz-restauradora): la cura en area
# que se reparte entre todos y sale de ti. Lo llama nodos_magia (destinos_cura, tras_cura, tras_cura_grupo); los campos, en
# campos_arbol.gd. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# AL MAS HERIDO: 'out' = [[c, mult], ...] de los que cura (mult 1 = su parte igual). Con cura_reparto_herido el reparto
# pesa por lo que le falta de vida a cada uno, sin cambiar lo que cura EN TOTAL (la suma de los mult se queda igual).
func reparto(spell: SpellData, out: Array) -> Array:
	if spell.cura_reparto_herido <= 0.0 or out.size() < 2:
		return out
	var pesos: Array = []
	var suma: float = 0.0
	for par in out:
		var c: Combatant = par[0]
		var falta: float = 1.0 - clampf(c.current_hp / maxf(1.0, c.max_hp), 0.0, 1.0)
		var w: float = 1.0 + spell.cura_reparto_herido * falta
		pesos.append(w)
		suma += w
	var total: float = 0.0
	for par in out:
		total += float(par[1])
	for i in out.size():
		out[i][1] = total * float(pesos[i]) / maxf(suma, 0.001)
	return out


# AMPARO sin regeneracion (la Luz no la deja): al que estaba por debajo de cura_limite_vida, Baluarte cura_limite_turnos.
# (Con regeneracion lo hace nodos_magia.tras_cura, como el Al limite del Vendaje.)
func tras_cura(spell: SpellData, c: Combatant, vida_antes: float) -> void:
	if spell.cura_limite <= 0.0 or spell.cura_regen_turnos > 0 or spell.cura_limite_turnos <= 0:
		return
	if vida_antes < spell.cura_limite_vida:
		c.apply_status(StatusEffects.Id.BALUARTE, spell.cura_limite_turnos, -1.0, 1, false, -1, 1.0 + spell.cura_limite)
		_pantalla._log_extra("🛡 %s estaba al límite: la luz le ampara (Baluarte)." % c.nombre)


# Una vez por lanzamiento, despues de curar a todos. DESLUMBRA: Ceguera a los enemigos dentro del circulo (con su
# resistencia y su inmunidad, como cualquier estado de una magia).
func tras_cura_grupo(spell: SpellData) -> void:
	if spell.ciega_prob <= 0.0:
		return
	var yo: Combatant = _pantalla._player
	var tm = _pantalla.turno_mapa
	if yo == null or tm == null or tm.cuerpo_de(yo) == null:
		return
	var circulo = CombatFormas.circulo(tm.pies_de(yo), spell.forma_radio)
	var CEG: int = StatusEffects.Id.CEGUERA
	for e in _pantalla._vivos():
		var en: Combatant = e
		if tm.cuerpo_de(en) == null or not circulo.toca(tm.bulto_de(en)) or en.es_inmune(CEG):
			continue
		var p: float = StatusEffects.prob_final(spell.ciega_prob, yo, en, CEG)
		if randf() < p:
			en.apply_status(CEG)
			_pantalla._log_extra("☀ La luz deslumbra a %s." % _pantalla._etq(en))
