# ============================================================
#  LAS PASIVAS DE LOS MUTANTES DEL MINOTAURO (14/12, memoria minotauro-mutante), a la vista en su ficha. Aparte de tabla_estados.gd,
#  como los del Vacío: StatusEffects los junta. Sus numeros son los de QUIEN la lleva (texto_portador: 'texto', que llama textos_estado).
# ============================================================
extends RefCounted

static var DEFS: Dictionary = {
	StatusEffects.Id.ALMA_INMORTAL: {
		"id": StatusEffects.Id.ALMA_INMORTAL, "nombre": "Inmortal", "icono": "🪦", "color": Color(0.35, 1.0, 0.75),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "Se ha muerto muchas veces. Ya le coge el truco.",
	},
	StatusEffects.Id.MURO_PARA: {
		"id": StatusEffects.Id.MURO_PARA, "nombre": "Muro que para", "icono": "🚧", "color": Color(0.66, 0.64, 0.6),
		"pasiva": true, "turns": 999, "texto_portador": true,
		"descripcion": "La piedra llega antes que tú.",
	},
}


static func texto(id: int, quien: Combatant) -> Array:
	if id == StatusEffects.Id.ALMA_INMORTAL:
		return [("Además de su vida, quien la tiene tiene un alma equivalente al %d %% de su vida máxima. El Daño de Luz que recibe se descuenta de su "
			+ "alma, y el de las armas contundentes, la mitad de su alma y la mitad de su vida. Lo que el alma no puede absorber lo recibe su vida.") % roundi(
				quien.alma_max / maxf(1.0, quien.max_hp) * 100.0),
			("Si su vida llega a 0 mientras le queda alma, se desmorona: hasta su siguiente turno no puede recibir daño, y entonces se levanta con un %d %% "
			+ "de su vida máxima y pierde toda el alma.") % roundi(quien.alma_vuelve * 100.0)]
	return [("Tiene un %d %% de probabilidad de levantar un muro que anula por completo un hechizo o un ataque a distancia que vaya a recibir. "
		+ "Se activa 1 vez cada %d turnos suyos.") % [roundi(quien.muro_para * 100.0), preload("res://scripts/ui/tactico/muros_hab.gd").CADA_PARA]]
