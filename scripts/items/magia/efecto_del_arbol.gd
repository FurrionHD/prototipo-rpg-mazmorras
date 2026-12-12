extends RefCounted
# ============================================================
#  efecto_del_arbol.gd -- (12/12, el jefe: "la descripcion base cambia para implementar lo nuevo") LO QUE LOS NODOS
#  CAMBIAN DE UN ESTADO QUE LA MAGIA YA CAUSA, para que la frase de la descripcion lo diga dentro («reducir el Ataque en
#  un 30 % durante 2 turnos») y no en una frase aparte que la contradiga. Antes la frase leia la ficha del estado
#  (Fortaleza +25 %, Débil −20 %, 3 turnos) aunque Más fuerza / Sin fuerza / Dura más / la Oración corta los cambiaran.
#  Lo usa SpellData (_texto_estados, _durante_estado, _detalle_estado). Sin class_name: por load.
# ============================================================


# El multiplicador del estado tal como lo deja el arbol (0 = el de la ficha / el del efecto).
static func mult(s: Resource, a) -> float:
	var id: int = int(a.estado)
	if id == StatusEffects.Id.FORTALEZA and not is_equal_approx(float(s.fort_fuerza), 0.25):
		return 1.0 + float(s.fort_fuerza)
	if id == StatusEffects.Id.DEBIL:
		if float(s.vor_debil) > 0.0:
			return 1.0 - float(s.vor_debil)
		if not is_equal_approx(float(s.deb_fuerza), 0.20):
			return 1.0 - float(s.deb_fuerza)
	return float(a.mult)


# Los turnos que dura tal como los deja el arbol (los mismos calculos que nodos_fortaleza / nodos_debilidad.turnos).
static func turnos(s: Resource, a) -> int:
	var id: int = int(a.estado)
	var t: int = int(a.turns) if int(a.turns) > 0 else int(StatusEffects.def(id).get("turns", 0))
	if id == StatusEffects.Id.FORTALEZA and (int(s.fort_turnos) > 0 or float(s.fort_turnos_mult) < 1.0):
		return maxi(1, roundi(float(s.fort_turnos if int(s.fort_turnos) > 0 else t) * float(s.fort_turnos_mult)))
	if id == StatusEffects.Id.DEBIL and (int(s.deb_turnos) > 0 or float(s.deb_turnos_mult) < 1.0):
		return maxi(1, roundi(float(s.deb_turnos if int(s.deb_turnos) > 0 else t) * float(s.deb_turnos_mult)))
	return t
