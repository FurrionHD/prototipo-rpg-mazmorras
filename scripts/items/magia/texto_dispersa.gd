extends RefCounted
# ============================================================
#  texto_dispersa.gd -- (13/12) LOS ESTADOS DE UNA MAGIA QUE REPARTE SUS GOLPES AL AZAR entre varios elementos (la Tormenta).
#  Se cuentan POR GOLPE: la probabilidad del hechizo entero (prob_total) da por hecho que todos le caen al mismo, y en la
#  Tormenta eso decia «un 95 % de Mojado a cada enemigo» con golpes que van a uno cualquiera. Lo llama
#  SpellData._texto_estados. Sin class_name: por load.
# ============================================================


static func vale(s) -> bool:
	return s.dispersa and not s.elemento_mix.is_empty()


static func estados(s) -> String:
	var control = load("res://scripts/items/texto_control.gd")
	var frases: Array = []
	for elem in s.elemento_mix:
		var trozos: Array = []
		var llena: String = ""
		for a in s.efectos:
			if a == null or int(a.estado) < 0 or not a.en_objetivo or int(a.elemento_req) != int(elem):
				continue
			var p: String = ("%.1f" % (float(a.prob) * 100.0)).trim_suffix(".0").replace(".", ",")
			var id: int = int(a.estado)
			var durante: String = s._durante_estado(a)
			if control.es(id):
				var nom: String = String(StatusEffects.def(id).get("nombre", "?"))
				if s.trueno_mojado > 0 and id == StatusEffects.Id.ATURDIDO:   # TRUENO QUE ATURDE, en su sitio
					llena = " Si cae sobre un enemigo con Mojado, suma además %d carga%s a esa barra." % [s.trueno_mojado, "" if s.trueno_mojado == 1 else "s"]
				llena += " Si es uno de estos golpes el que llena la barra de %s, el enemigo %s%s." % [nom, control.queda(id), durante]
			var que: String = "sumar %d cargas a la barra de %s" % [Combatant.CARGAS_POR_CONTROL, String(StatusEffects.def(id).get("nombre", "?"))] if control.es(id) \
				else "causar %s%s" % [String(StatusEffects.def(id).get("nombre", "?")), durante]
			trozos.append(("un %s %% de probabilidad base de %s" if trozos.is_empty() else "un %s %% de %s") % [p, que])
		if not trozos.is_empty():
			frases.append("Cada golpe de %s tiene %s." % [Elementos.nombre(int(elem)), s._y(trozos)] + llena)
	return " ".join(frases)
