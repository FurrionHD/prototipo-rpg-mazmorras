# ============================================================
# LAS CUATRO HABILIDADES DE BUFF DE ARMA SIN PORCENTAJE QUE SUBIR (10/12, el jefe: "menos lo de los turnos lo demas si que
# parece estar bien"; la Guardia de carne: "solo la vida", 3 % por nivel). Lo que suben por nivel del arbol por encima del 1
# (AbilityData.por_nivel = 0,01 x niveles de mas, lo pone buff_por_nivel._subir_habilidad):
#   PROVOCACION: los que tienes provocados te pegan un 1 % menos por nivel.
#   MURO: mientras cubres a uno de los tuyos, recibes un 1 % menos por nivel.
#   GUARDIA DEL BUEY: el Tajo del buey (el basico desde la postura, x1,5) pega un 1 % mas por nivel.
#   GUARDIA DE CARNE: la vida de mas sube un 3 % por nivel (x2 -> x2,45 en el 16); el daño que recibes sigue x2.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const CARNE_POR_NIVEL := 3.0   # x3 el 1 % normal: el jefe, "que reaknebte te merezca la pena"


# Lo que mete en el estado con nombre propio (AbilityData.extras_de_estado).
static func extras(ab, id_estado: int, out: Dictionary) -> void:
	if ab.por_nivel <= 0.0:
		return
	match id_estado:
		StatusEffects.Id.GUARDIA_BUEY:
			out["buey_nivel"] = ab.por_nivel
		StatusEffects.Id.GUARDIA_CARNE:
			out["carne_vida"] = ab.por_nivel * CARNE_POR_NIVEL


# Al provocar ("prov") o al ponerse a cubrir ("muro"): lo que quita a lo que le entra (lo lee encaja).
static func apuntar(c, clave: String, ab) -> void:
	c.menos_por_nivel[clave] = ab.por_nivel


# Lo que le entra al que encaja el golpe del enemigo e.
static func encaja(e, t, dmg: float) -> float:
	if t == null or dmg <= 0.0:
		return dmg
	var prov: float = float(t.menos_por_nivel.get("prov", 0.0))
	if prov > 0.0 and t.provocar_turnos > 0 and (t.provocados.is_empty() or e in t.provocados):
		dmg *= 1.0 - prov
	var muro: float = float(t.menos_por_nivel.get("muro", 0.0))
	if muro > 0.0 and t.protegiendo_a != null:
		dmg *= 1.0 - muro
	return dmg


# La Guardia de carne escala la vida al ponerse (Combatant._al_poner_status, con el x2 de su ficha) ANTES de que le lleguen
# los extras: aqui se lleva a x2 + lo del nivel. Sin repetir: si ya esta a esa escala, no hace nada.
static func vida_carne(c, inst) -> void:
	if inst == null or inst.id() != StatusEffects.Id.GUARDIA_CARNE:
		return
	var quiere: float = float(inst.d.get("hp_mult", 1.0)) + float(inst.extra("carne_vida", 0.0))
	var tiene: float = float(c._hp_escalado_por.get(inst.id(), 0.0))
	if tiene <= 0.0 or is_equal_approx(tiene, quiere):
		return
	var r: float = quiere / tiene
	c.max_hp *= r
	c.current_hp *= r
	c._hp_escalado_por[inst.id()] = quiere
