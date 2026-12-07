# ============================================================
# EL RELOJ DEL MAPA LO LLEVA LA SALA (barrida del servidor, tanda 2, 07/12; memoria barrida-servidor-plan).
# Los estados que salen de la pelea (venenos, comidas...), la cura de las pociones y la del mana se gastan AQUI, con las
# funciones de siempre (Game.estados_mapa.tick_*) sobre la ficha de cada jugador (Net.ficha.en_la_ficha), que le empuja lo
# que cambie. Su juego ya no los gasta: solo los pinta. Lo llama net_ficha._process en la sala.
# LA REGLA DEL JEFE (07/12): en UN JUGADOR se para con su menu abierto (Net.pausa_solo, la misma pausa que los pisos);
# EN MULTI CORRE SIEMPRE. Y para quien esta en una pelea no corre: alli van por turnos (y las comidas por el reloj de ella).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Llama := preload("res://scripts/core/game/llama_sala.gd")
const _Aguante := preload("res://scripts/net/red/aguante_sala.gd")   # (07/12, paso 6) el aguante lo lleva la sala
const PASO := 0.5   # cada cuanto se le cuenta a cada uno (y se le empuja lo cambiado)

var _t: float = 0.0


func tick(delta: float) -> void:
	_t += delta
	if _t < PASO:
		return
	var dt: float = _t
	_t = 0.0
	if Net.pausa_solo >= Net.PAUSA_SOLO_TODO:
		return   # un jugador solo con su menu abierto: el tiempo no pasa (en multi nunca se para)
	_Llama.tick(dt)   # (07/12) la llama del farolillo (llama_sala.gd)
	for pid in Net._peers:
		if Net.peleas.peer_en_pelea(pid):
			continue
		var ident: String = String(Net._identidades.get(pid, ""))
		var jd: JugadorData = Net.cartera._ficha(ident) if ident != "" else null
		# EL AGUANTE: en un piso lo lleva su sombra (que lo recupera aqui si no anda: un menu); sin sombra, su ficha.
		var en_ficha: bool = not Net.mover.hueco_aguante(pid, dt)
		if jd == null or not (_algo_corre(jd) or (en_ficha and _cansado(jd))):
			continue
		Net.ficha.en_la_ficha(ident, func(): _correr(dt, en_ficha))


func _correr(dt: float, aguante := false) -> void:
	if aguante:
		_Aguante.recuperar_ficha(dt)
	Game.estados_mapa.tick_heal(dt)
	Game.estados_mapa.tick_mana_pocion(dt)
	Game.estados_mapa.tick_estados(dt)


# ¿Tiene algo que gastar? (sin nada no se le monta la ficha: es lo normal y no cuesta nada)
func _algo_corre(jd: JugadorData) -> bool:
	for pj in jd.equipo:
		if pj != null and (pj.heal_left > 0.0 or pj.mana_heal_left > 0.0 or Game.estados_mapa._algo_corre_fuera(pj)):
			return true
	return false


func _cansado(jd: JugadorData) -> bool:
	for pj in jd.equipo:
		if pj != null and pj.stamina >= 0.0:
			return true
	return false


# EN SU JUEGO, al recibir la ficha: lo que se ve de los estados (chips, lo que frenan) se rehace con lo que manda la sala.
static func tras_recibir() -> void:
	for pj in Game.party:
		if pj != null:
			Game.estados_mapa.refrescar_cache_estados(pj)
