extends RefCounted
# ============================================================
#  cristal.gd -- (13/12, Shock termico fulminante: CRISTAL) el que tiene el estado Cristal recibe el doble del siguiente
#  golpe (no el daño con el tiempo), venga de quien venga, y el cristal se rompe. Lo llama Combatant.take_damage (una linea).
#  Sin class_name: por preload.
# ============================================================


static func romper(c, amount: float, es_dot: bool) -> float:
	if es_dot or amount <= 0.0 or not c.has_status(StatusEffects.Id.CRISTAL):
		return amount
	c.quitar_estado(StatusEffects.Id.CRISTAL)
	print("[estado] %s: el cristal se rompe (el golpe le hace el doble)" % c.nombre)
	return amount * 2.0
