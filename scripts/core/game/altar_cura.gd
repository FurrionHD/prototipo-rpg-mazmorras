# ============================================================
#  altar_cura.gd -- LO QUE CURA LA ONDA DEL ALTAR (18/12, el jefe: "con solo pasar cerca del altar deberia curarse a los
#  personajes, como onda de sanacion y purificacion, y si tienes herida del Vacio sea eso lo que te la quita").
#  Antes lo hacia el menu del altar al abrirse; ahora lo lanza la SALA (net/red/altar_onda_sala.gd) con la ficha del
#  jugador puesta en Game (Net.ficha.en_la_ficha), y a su juego le llega como diferencia.
#  Vida, maná y energía al máximo, esperas de las habilidades a cero, fuera los estados negativos y fuera la herida del
#  Vacio (es lo UNICO que la cierra, ademas de caer). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


# Cura a 'pjs'. Devuelve {"quitados": estados negativos quitados, "herida": si alguno tenia la del Vacio}.
# 'solo_mirar' = cuenta lo que quitaria sin tocar nada (el aviso se escribe antes de curar).
static func curar(pjs: Array, solo_mirar: bool = false) -> Dictionary:
	var quitados: int = 0
	var herida: bool = false
	for pj in pjs:
		if not (pj is PersonajeData):
			continue
		if solo_mirar:
			herida = herida or pj.herida_vacio > 0.0
			for e in pj.estados:
				var d0: Dictionary = StatusEffects.def(int((e as Dictionary).get("id", -1)))
				if bool(d0.get("debuff", false)) or bool(d0.get("baja_fuera", false)):
					quitados += 1
			continue
		# -1 = "a tope" (se concreta al crear el combatiente / al refrescar las barras).
		pj.current_hp = -1.0
		pj.current_mp = -1.0
		pj.stamina = -1.0
		if pj.herida_vacio > 0.0:
			herida = true
			pj.herida_vacio = 0.0
		# Descansar es descansar: las esperas tambien (las de la sala y las que trajo al unirse).
		Game.en_pelea.ability_cooldowns_persist.erase(pj)
		if pj.has_meta("cds"):
			pj.remove_meta("cds")
		# Solo los ESTORBOS (debuff o baja_fuera, la regla de StatusEffects.corre_fuera); los buffs se quedan, que un plato
		# de cocina cuesta ingredientes.
		var quedan: Array = []
		for e in pj.estados:
			var def_: Dictionary = StatusEffects.def(int((e as Dictionary).get("id", -1)))
			if bool(def_.get("debuff", false)) or bool(def_.get("baja_fuera", false)):
				quitados += 1
			else:
				quedan.append(e)
		if quedan.size() != pj.estados.size():
			pj.estados = quedan
		Game.estados_mapa.refrescar_cache_estados(pj)
	return {"quitados": quitados, "herida": herida}


# Lo que se le dice al curado (aviso de la esquina). 'n' = cuantos van en su grupo.
static func texto(n: int, quitados: int, herida: bool) -> String:
	var t: String = ("El altar te cura: vida, maná y energía al máximo." if n <= 1
		else "El altar cura al grupo (%d): vida, maná y energía al máximo." % n)
	if quitados > 0:
		t += " Te limpia %d estado%s negativo%s." % [quitados, "" if quitados == 1 else "s", "" if quitados == 1 else "s"]
	if herida:
		t += " La herida del Vacío se cierra."
	return t
