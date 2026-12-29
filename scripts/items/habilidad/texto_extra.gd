extends RefCounted
# ============================================================
#  texto_extra.gd (habilidades) -- (16/12, repaso de textos) LINEAS DEL RESUMEN que faltaban: el empujon o arrastre de
#  la propia habilidad y los muros del Señor del laberinto. Los numeros salen del codigo que los usa, no a mano.
#  Las llama AbilityData.resumen(). Sin class_name: por load.
# ============================================================


# «Empuja 1,5 casillas a cada enemigo alcanzado.» ("" si no mueve a nadie)
static func tiron(a: Resource, de_enemigo: bool) -> String:
	if is_zero_approx(a.tiron):
		return ""
	var rec: String = "objetivo" if de_enemigo else "enemigo"
	var a_quien: String = ("a ese %s" if a.forma_solo_primero else "a cada %s que golpea") % rec
	if a.tiron < 0.0:
		return "Empuja %s %s." % [a.casillas_txt(-a.tiron), a_quien]
	return "Arrastra %s %s hacia %s." % [a_quien, a.casillas_txt(a.tiron), "sí" if de_enemigo else "quien la usa"]


# (25/12) El turno extra y el adelanto de barra (scripts/ui/pantalla/turno_extra.gd): son distintos y la frase lo dice.
static func turno(a: Resource) -> String:
	var l: Array = []
	var n: int = int(a.get("turnos_extra"))
	if n > 0:
		l.append(("Quien la usa gana un turno extra: actúa otra vez justo después, sin moverse en la barra de turno." if n == 1
			else "Quien la usa gana %d turnos extra: actúa otra vez justo después, sin moverse en la barra de turno." % n))
	var ad: float = float(a.get("adelanta_barra"))
	if ad > 0.0:
		l.append("Quien la usa adelanta un %d %% su barra de turno." % roundi(ad * 100.0))
	return " ".join(l)


# Los muros (AbilityData.muro_hab; scripts/ui/tactico/muros_hab.gd y muros.gd).
static func muros(a: Resource) -> String:
	if int(a.muro_hab) == 0:
		return ""
	var hab = load("res://scripts/ui/tactico/muros_hab.gd")
	match int(a.muro_hab):
		hab.Hab.ENCERRONA:
			return "Los muros caen a los %d turnos. Cada trozo aguanta un %d %% de la Vida máxima de quien los alza." % [
				hab.TURNOS_MURO, roundi(load("res://scripts/ui/tactico/muros.gd").VIDA_TROZO * 100.0)]
		hab.Hab.PASILLOS:
			return "Los muros caen a los %d turnos y no se pueden romper." % hab.TURNOS_MURO
		hab.Hab.PISOTON:
			return "Las losas caen a los %d turnos." % hab.TURNOS_LOSAS
	return ""
