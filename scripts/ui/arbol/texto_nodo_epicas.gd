# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS EPICAS (11/12): Mar de brasas (los campos de campos_epicas.gd). Lo llama
# texto_nodo_raras.frase al final. Sin class_name: se usa por preload. Los numeros salen de la ficha (nada escrito a mano).
# ============================================================
extends RefCounted


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"geiser":
			if d.geiser <= 0.0:
				return ""
			return "Al enemigo más cercano de dentro le sale además un géiser: su golpe hace un %s más." % _pct(d.geiser)
		"ceniza":
			if d.ceniza <= 0.0:
				return ""
			return "Un %s de dejar Cegado a cada enemigo que pilla." % _pct(d.ceniza)
		"sin_pisar":
			if not d.sin_pisar:
				return ""
			return "Los enemigos que pilla no pueden esquivar ningún golpe hasta que les llegue su turno."
		"segunda_ola":
			if d.segunda_ola <= 0.0:
				return ""
			return "Al empezar tu turno siguiente, la lava vuelve a romper en la misma franja con un %s del daño." % _pct(d.segunda_ola)
		"remate":
			if d.remate <= 0.0:
				return ""
			return "Un %s más de daño a los enemigos que estén por debajo del 30 %% de su vida." % _pct(d.remate)
		"carga_aturde":
			if d.carga_aturde <= 0:
				return ""
			return "Cada lanza que entra mete %d carga%s de Aturdido en su barra." % [d.carga_aturde, "" if d.carga_aturde == 1 else "s"]
		"pararrayos":
			if d.pararrayos <= 0.0:
				return ""
			return "Las lanzas de después de la primera hacen un %s más al que esté Electrizado." % _pct(d.pararrayos)
		"lanza_clavada":
			if d.lanza_clavada <= 0.0:
				return ""
			return "La última lanza se queda clavada: al empezar su turno, suelta chispas a los que tenga pegados (un %s del daño de una lanza)." % _pct(d.lanza_clavada)
		"trueno_final":
			if d.trueno_final <= 0.0:
				return ""
			return "Si todas las lanzas aciertan al mismo, cae un trueno a su alrededor: un %s del daño de una lanza a todos los que pille." % _pct(d.trueno_final)
		"lanza_cielo":
			if not d.lanza_cielo:
				return ""
			return "Las lanzas caen DEL CIELO sobre el enemigo que elijas, a cualquier distancia: no las tapa nadie."
	return ""
