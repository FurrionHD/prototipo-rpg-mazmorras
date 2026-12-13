# ============================================================
# LOS NUMEROS DEL JUGADOR: arma principal, hechizos, vida y mana maximos y actuales, gastar mana y su coste
# ============================================================
extends Node

const PUNOS_BASE := preload("res://resources/weapons/punos.tres")


# El arma con la que peleas DE VERDAD: la equipada, o los puños si no llevas nada. Punto
# unico por el que pasa todo el combate, para que "sin arma" no sea un caso especial en
# cada formula. Ojo: para saber si llevas algo EQUIPADO, mira equipped_main, no esto.
#
# El parametro `pj` (null = el que va en cabeza) es el patron que siguen TODAS las funciones de
# equipo desde que hay grupo: el codigo de siempre las llama sin argumentos y sigue hablando del
# lider, y el menu de personaje les pasa el companero al que le estas mirando la ficha.
func arma_main(pj: PersonajeData = null) -> WeaponData:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.equipped_main as WeaponData if p.equipped_main != null else (PUNOS_BASE as WeaponData)

# ¿SABE alguno? Por los DISPONIBLES y no por los equipados: quien se sabe tres y hoy no lleva
# ninguno puesto sigue siendo un mago, y su pantalla de magias tiene que aparecer para que pueda
# ponerselos. Y por disponibles y no por sabidos para que al que solo tiene la varita (sin ningun
# grimorio leido) tambien le salga la pantalla: si no, no podria lanzar lo que el arma le presta.
func tiene_hechizos(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return Game.saber.hechizos_disponibles(p).size() > 0

# Mana maximo del jugador segun su Magia (para el HUD; en combate lo lleva el Combatant).
# Con los ESTADOS puestos (abilities_eff_de): un plato de Magia sube el maná maximo de verdad.
func player_max_mp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return StatsMath.max_mp_jugador(Game.ficha.abilities_eff_de(p), p.base_mp)   # misma formula que en combate

# Vida MAXIMA de un personaje con sus stats actuales (para la barra de HP fuera de combate
# y el tope de la cura). Mismo calculo que crear_player_combatant, estados incluidos: comer un plato
# de Resistencia sube la vida maxima, y al caducar la vida se recorta (ver recortar_a_los_maximos).
func player_max_hp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# + la Vida % de las runas (09/10: en la pelea si estaba y aqui no; la barra del mapa y el tope de las curas se
	# quedaban en la vida sin runas).
	return StatsMath.max_hp_jugador(Game.ficha.abilities_eff_de(p), p.base_hp) * Runas.vida_mult(p) * (1.0 - p.herida_vacio)   # misma formula que en combate (y sin la herida del Vacio)

# Vida ACTUAL concreta (current_hp puede ser -1 = "llena"). La usan las barras.
func player_hp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.current_hp if p.current_hp >= 0.0 else player_max_hp(p)

# Mana ACTUAL concreto (hermano de player_hp).
func player_mp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.current_mp if p.current_mp >= 0.0 else player_max_mp(p)


# GASTAR maná FUERA del combate (recitar un hechizo en la mazmorra). Dentro de la pelea manda el
# Combatant (spend_mana); aqui la verdad esta en la ficha. Devuelve false si no llegaba: quien lo
# llama no debe hacer nada mas.
func gastar_mana(pj: PersonajeData, cuanto: float) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var actual: float = player_mp(p)
	if actual < cuanto:
		return false
	p.current_mp = maxf(0.0, actual - cuanto)
	return true


# Lo que cuesta DE VERDAD un hechizo con el equipo puesto: su coste menos la Eficiencia del bastón /
# la varita (loadout_mods, que ya viene capada al 25%). Con suelo, para que ninguna combinación de
# mejoras deje los conjuros gratis.
#
# El combate hace esta MISMA cuenta en combat._coste_efectivo, pero desde el Combatant (que lleva la
# reducción ya bakeada) y multiplicando además por los estados que tenga encima en ese momento. Si
# tocas una, mira la otra.
func coste_mana_efectivo(spell: SpellData, pj: PersonajeData = null) -> float:
	if spell == null:
		return 0.0
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return maxf(0.5, float(spell.coste_mana) * (1.0 - float(Game.ficha.loadout_mods(p)["mana_reduccion"])))
