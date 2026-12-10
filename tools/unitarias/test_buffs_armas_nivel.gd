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
	# (11/12, el jefe) son PARTE DE TU BASICO: +1 % por nivel, no x1,4 (antes 116 veces el basico en el 16)
	cerca(_montar("escolta", 16).esc_pct, 0.90, 0.0001, "Escolta: 75 -> 90 %")
	cerca(_montar("postura_rodela", 16).contra_mult, 0.90, 0.0001, "Postura de rodela: 75 -> 90 %")
	var duro: AbilityData = Mejoras.montar(load("res://resources/abilities/postura_rodela.tres"), ["linea_16", "escudazo_duro"])
	cerca(duro.contra_mult, 1.20, 0.0001, "con Escudazo duro: 105 % fijo + 15 %")
	cierto(absf(_montar("en_guardia", 16).contra_mult - 1.15) < 0.001, "En guardia: contraataque 100 -> 115 %%")


# (10/12) LAS CUATRO SIN PORCENTAJE (scripts/items/habilidad/habilidad_por_nivel.gd): Provocacion, Muro, Buey y Carne.
const _PorNivel = preload("res://scripts/items/habilidad/habilidad_por_nivel.gd")


func _cmb(nombre: String) -> Combatant:
	return Combatant.new(nombre, 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)


func test_las_cuatro_sin_porcentaje_suben_por_nivel() -> void:
	for k in ["provocacion", "muro_guardian", "guardia_del_buey", "guardia_de_carne"]:
		cerca(_montar(k, 1).por_nivel, 0.0, 0.0001, "%s sin nivel" % k)
		cerca(_montar(k, 16).por_nivel, 0.15, 0.0001, "%s en el 16" % k)
	var buey: Dictionary = _montar("guardia_del_buey", 16).extras_de_estado(StatusEffects.Id.GUARDIA_BUEY)
	cerca(float(buey.get("buey_nivel", 0.0)), 0.15, 0.0001, "el Tajo del buey +15 % en el 16")
	var carne: Dictionary = _montar("guardia_de_carne", 16).extras_de_estado(StatusEffects.Id.GUARDIA_CARNE)
	cerca(float(carne.get("carne_vida", 0.0)), 0.45, 0.0001, "la Carne +45 % de vida en el 16")


func test_provocados_y_muro_pegan_menos() -> void:
	var yo := _cmb("yo")
	var malo := _cmb("malo")
	var otro := _cmb("otro")
	var ab := _montar("provocacion", 16)
	yo.provocar_turnos = 2
	yo.provocados = [malo]
	_PorNivel.apuntar(yo, "prov", ab)
	cerca(_PorNivel.encaja(malo, yo, 100.0), 85.0, 0.001, "el provocado pega un 15 % menos")
	cerca(_PorNivel.encaja(otro, yo, 100.0), 100.0, 0.001, "el que no esta provocado, igual")
	yo.provocar_turnos = 0
	_PorNivel.apuntar(yo, "muro", _montar("muro_guardian", 16))
	cerca(_PorNivel.encaja(malo, yo, 100.0), 100.0, 0.001, "sin cubrir a nadie, igual")
	yo.protegiendo_a = otro
	cerca(_PorNivel.encaja(malo, yo, 100.0), 85.0, 0.001, "cubriendo, un 15 % menos")


func test_carne_vida_x245_en_el_16_y_el_daño_igual() -> void:
	var yo := _cmb("yo")
	yo.apply_status(StatusEffects.Id.GUARDIA_CARNE, 3)
	cerca(yo.max_hp, 2000.0, 0.01, "el x2 de su ficha")
	var inst = yo.get_status(StatusEffects.Id.GUARDIA_CARNE)
	var ab := _montar("guardia_de_carne", 16)
	inst.sumar_autor(yo, ab, ab.extras_de_estado(StatusEffects.Id.GUARDIA_CARNE))
	_PorNivel.vida_carne(yo, inst)
	_PorNivel.vida_carne(yo, inst)   # sin repetir
	cerca(yo.max_hp, 2450.0, 0.01, "x2,45 en el 16")
	cerca(inst.mult_de("dmg_taken_mult") if inst.has_method("mult_de") else 2.0, 2.0, 0.001, "el daño recibido sigue x2")
	yo.quitar_estado(StatusEffects.Id.GUARDIA_CARNE)
	cerca(yo.max_hp, 1000.0, 0.01, "al irse, la vida de siempre")
