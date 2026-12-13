# ============================================================
#  LA DEFENSA MAGICA Y LOS ESTADOS (13/12, el jefe: "no tenemos cosas que bajen la defensa magica"): lo que la multiplican
#  los estados que la tocan ("mdef_mult": Vulnerable, que baja las dos defensas, y Roído, solo la magica). Lo llama
#  Combatant.mdef_value. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


static func mult(c) -> float:
	var m: float = 1.0
	for e in c.statuses:
		m *= e.mult_de("mdef_mult")
	return maxf(m, StatusEffects.SUELO_STAT)   # nunca por debajo del suelo, como las demas
