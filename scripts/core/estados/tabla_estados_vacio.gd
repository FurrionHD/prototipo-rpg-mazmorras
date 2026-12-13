# ============================================================
#  LOS ESTADOS DEL VACIO (13/12, Fauces del Vacío; memoria arboles-magia-eclipse). Aparte de tabla_estados.gd (que ya roza
#  las 800 lineas): StatusEffects los junta con los demas en _defs.
#  ROIDO: el Vacio se le ha comido parte de lo que le protegia de la magia. Lo pone Vacío que roe (nodos_fauces.gd). Es el
#  primero que baja la Defensa MAGICA ("mdef_mult": la mira Combatant.mdef_value, scripts/core/combatant/def_magica_estados.gd).
# ============================================================
extends RefCounted

static var DEFS: Dictionary = {
	StatusEffects.Id.ROIDO: {
		"id": StatusEffects.Id.ROIDO, "nombre": "Roído", "icono": "🧿", "color": Color(0.48, 0.32, 1.0),
		"turns": 3, "mdef_mult": 0.80, "debuff": true,
		"descripcion": "Algo del otro lado le ha dado un bocado a lo que le protegía de la magia.",
	},
}
