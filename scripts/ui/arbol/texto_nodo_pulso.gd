# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DEL PULSO MENOR (06/12): los campos que solo usa el (campos_arbol.gd) y los de siempre
# que hasta ahora no habia cambiado ningun nodo (iman, empujon, rebotes). Lo llama texto_nodo_magia.frase al final.
# Sin class_name: se usa por preload. Los numeros salen de la ficha (nada escrito a mano).
# ============================================================
extends RefCounted

# (los ayudantes de texto_nodo_magia, copiados: precargarlo desde aqui seria un ciclo)
static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func _dist(px: float) -> String:
	return AbilityData.casillas_txt(px)


static func _estado(id: int) -> String:
	return String(StatusEffects.def(id).get("nombre", "?"))


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"forma_iman":
			return "Busca al enemigo aunque apuntes regular: engancha a %s → %s del punto." % [_dist(a.forma_iman), _dist(d.forma_iman)]
		"atraviesa":
			if d.atraviesa.is_empty():
				return ""
			var partes: Array = []
			for i in d.atraviesa.size():
				partes.append("al %d.º un %s" % [i + 2, _pct(float(d.atraviesa[i]))])
			return "No se para en el primero: sigue por la línea y les pega a los de detrás (%s del daño del hechizo)." % ", ".join(partes)
		"rebotes", "rebote_a_otro":
			if d.rebotes_n() <= 0 or not d.rebote_a_otro:   # (10/12) solo el Rebote del Pulso (el Cielo partido lo dice el suyo)
				return ""
			return "Al tocar, salta a otro enemigo que esté a %s o menos y le hace un %s del daño (un salto, sin cadena; si no hay otro, no salta)." % [
				_dist(d.forma_cadena), _pct(d.dano_rebote)]
		"forma_tiron", "pared_mult":
			if d.forma_tiron >= 0.0:
				return ""
			var t: String = "Aparta al que golpea %s." % _dist(-d.forma_tiron)
			if d.pared_mult > 0.0:
				t += " Si la pared lo para antes, le hace un %s más de daño." % _pct(d.pared_mult)
			return t
		"martilleo_paso", "martilleo_tope":
			if d.martilleo_paso <= 0.0:
				return ""
			return "Cada Pulso seguido al mismo enemigo le hace un %s más de daño, hasta un %s más. Se pierde si cambias de enemigo o pasas un turno sin darle." % [
				_pct(d.martilleo_paso), _pct(d.martilleo_tope)]
		"disipa_prob":
			return "Un %s de probabilidad de quitarle al enemigo una de sus mejoras (las pasivas no)." % _pct(d.disipa_prob)
		"sello_marcas", "sello_mult", "sello_radio":
			if d.sello_marcas <= 0:
				return ""
			return "Le pone al enemigo una corona de runas: cada golpe que reciba, de quien sea, le añade una. Con %d, el siguiente golpe la hace estallar: un %s del daño del Pulso a todos los que estén a %s." % [
				d.sello_marcas, _pct(d.sello_mult), _dist(d.sello_radio)]
		"aturde_prob":
			return "Un %s de probabilidad de que prenda el %s (llena su barra, no aturde directo)." % [_pct(d.aturde_prob), _estado(StatusEffects.Id.ATURDIDO)]
	return ""
