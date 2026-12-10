extends "res://tools/unitarias/caso.gd"
# (10/12, el jefe: "las habilidades de buff de las armas tambien mejoran su porcentaje por nivel? porque si no hay que hacerlo")
# LAS HABILIDADES DE BUFF DE LAS ARMAS SUBEN +1 % POR NIVEL (scripts/items/magia/buff_por_nivel.gd): en el nivel 16, +15.
# El estado que dan (ataque, defensa, velocidad), lo que pega la Escolta y el contraataque de las posturas. Lo que ponen al
# enemigo (el Miedo de Sed de sangre) no. Las de daño no se tocan aqui (suben por su presupuesto).

const Mejoras = preload("res://scripts/core/mejoras.gd")


func _montar(k: String, nivel: int) -> AbilityData:
	var ab: AbilityData = load("res://resources/abilities/%s.tres" % k)
	var ids: Array = []
	if nivel >= 6:
		ids.append("linea_%d" % nivel)
	return Mejoras.montar(ab, ids) as AbilityData


# Su fuerza sin nodos: la de su ficha (efectos_mult_de, o el mult de su efecto, o la del estado).
func _base(ab: AbilityData, estado: int) -> float:
	for a in ab.efectos:
		if a != null and int(a.estado) == estado:
			var m: float = float(ab.efectos_mult_de.get(estado, a.mult))
			if m > 0.0:
				return m
			var d: Dictionary = StatusEffects.def(estado)
			for k in ["atk_mult", "def_mult", "spd_mult"]:
				if float(d.get(k, 1.0)) > 1.0:
					return float(d[k])
	return 0.0


func _mult(ab: AbilityData, estado: int) -> float:
	return float(ab.efectos_mult_de.get(estado, 0.0))


func test_los_buffs_suben_un_1_por_nivel() -> void:
	var casos := {"grito_de_aliento": StatusEffects.Id.FORTALEZA, "sed_de_sangre": StatusEffects.Id.FORTALEZA,
		"muro_de_aliados": StatusEffects.Id.BALUARTE, "cobertura": StatusEffects.Id.AL_ABRIGO, "voz_de_mando": StatusEffects.Id.VOZ_MANDO}
	for k in casos:
		var n16: AbilityData = _montar(k, 16)
		var base: AbilityData = load("res://resources/abilities/%s.tres" % k)
		var b: float = _base(base, casos[k])
		cierto(absf(_mult(n16, casos[k]) - (b + 0.15)) < 0.001, "%s: en el nivel 16, su x%.2f + 15 %% (x%.3f)" % [k, b, _mult(n16, casos[k])])
		cierto(absf(_base(base, casos[k]) - b) < 0.0001 and not base.efectos_mult_de.has(casos[k]) or
			absf(float(base.efectos_mult_de.get(casos[k], 0.0)) - (b + 0.15)) > 0.001, "%s: la ficha no se toca" % k)
	var sed: AbilityData = _montar("sed_de_sangre", 16)
	cierto(not sed.efectos_mult_de.has(StatusEffects.Id.MIEDO), "Sed de sangre: el Miedo que pone no sube")


func test_escolta_y_contraataques() -> void:
	# Escolta y Postura de rodela YA suben por su linea (x1,4 por nivel, como el daño): no se les suma nada mas.
	cierto(absf(_montar("escolta", 16).esc_pct - 116.6761) < 0.01, "Escolta: sube por su linea, sin el +1 %% encima (%.2f)" % _montar("escolta", 16).esc_pct)
	cierto(absf(_montar("postura_rodela", 16).contra_mult - 116.6761) < 0.01, "Postura de rodela: igual (%.2f)" % _montar("postura_rodela", 16).contra_mult)
	cierto(absf(_montar("en_guardia", 16).contra_mult - 1.15) < 0.001, "En guardia: contraataque 100 -> 115 %%")
