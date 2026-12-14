extends RefCounted
# ============================================================
#  ultimo_aliento.gd -- (12/12) lo que pasa cuando la vida llega a 0 y algo lo para (Combatant.take_damage, una linea).
#    RENACE (Manto aureo): se levanta UNA vez con parte de su vida.
#    PACTO (Manto umbrio): no muere: se queda en 1 de vida como sombra unos turnos suyos (nodos_umbrio.empezar_turno lo
#      resuelve: si le han curado, se salva; si no, cae). Mientras dura, los golpes no le bajan de 1.
# ============================================================

static func caer(c: Combatant) -> void:
	if c.current_hp > 0.0:
		return
	if load("res://scripts/core/combatant/alma.gd").desmoronar(c):   # (14/12) el Rey inmortal, con alma
		return
	if c.renace > 0.0:
		c.current_hp = c.max_hp * c.renace
		c.renace = 0.0
		if c.al_renacer.is_valid():
			c.al_renacer.call(c)
		return
	if c.en_pacto > 0:   # ya es sombra: no baja de 1
		c.current_hp = 1.0
		return
	if c.pacto > 0:
		c.current_hp = 1.0
		c.en_pacto = c.pacto + 1
		c.pacto = 0
		if c.al_pactar.is_valid():
			c.al_pactar.call(c)
