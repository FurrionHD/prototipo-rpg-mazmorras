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
	return ""
