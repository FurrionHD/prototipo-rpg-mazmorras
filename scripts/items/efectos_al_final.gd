extends RefCounted
# ============================================================
#  efectos_al_final.gd -- (12/12, el jefe: "algo como en Epic Seven, que la descripcion de los efectos los pone aparte";
#  elegido: "Bloque al final") LOS ESTADOS QUE NOMBRA LA DESCRIPCION, explicados DEBAJO, separados por una raya: uno por
#  linea, «Enraizado: no puede atacar ni usar habilidades, pero sí lanzar hechizos.». La frase de la habilidad solo los
#  nombra (como HSR); lo que hace cada uno sale de aqui, del catalogo (TextosEstado.efecto_legible), no escrito a mano.
#  Lo usan AbilityData.resumen y SpellData.descripcion_mecanica. Sin class_name: por load.
# ============================================================

const RAYA := "——————————————"


# 'mults' = {id del estado: multiplicador que le da esta habilidad o magia} (la Fortaleza de Sed de sangre da Ataque +40 %,
# no el +25 % de la ficha del estado).
static func anadir(texto: String, mults: Dictionary = {}, de_enemigo: bool = false) -> String:
	var texto_b: String = RegEx.create_from_string("inmune a [^.]*").sub(texto, "", true)   # (12/12) a lo que es inmune no se explica
	var lineas: Array = []
	var vistos: Dictionary = {}
	for id in StatusEffects.Id.values():
		var d: Dictionary = StatusEffects.def(int(id))
		var nom: String = String(d.get("nombre", ""))
		if nom.length() < 3 or vistos.has(nom):
			continue
		# el nombre entero, con su mayuscula (los estados se escriben asi: «Débil», «Enraizado»; «Enraizados» tambien vale)
		var re := RegEx.create_from_string("(?<![\\p{L}])" + nom + "(?![\\p{Ll}]{3,})(?! solar)(?! del)(?! de )")
		var m: RegExMatch = re.search(texto_b)
		if m == null or float(mults.get(int(id), 0.0)) < 0.0:   # < 0: ya lo explica la propia frase
			continue
		# (16/12) lo malo le cae al rival y lo bueno a los de quien la usa: sale quien lo lleva (textos_estado.etiqueta)
		var a_enemigo: bool = bool(d.get("debuff", false)) != de_enemigo
		var que: String = StatusEffects._TTextosEstado.efecto_legible(int(id), float(mults.get(int(id), 0.0)), 1.0, a_enemigo)
		if que == "":
			continue
		vistos[nom] = true
		lineas.append([m.get_start(), "%s: %s." % [nom, que.substr(0, 1).to_upper() + que.substr(1)]])
	# (13/12) EL DAÑO DE VACIO: su regla (la herida), explicada igual que los estados
	var vacio: int = texto_b.find("Daño Mágico de Vacío")
	if vacio >= 0:
		lineas.append([vacio, load("res://scripts/core/combatant/herida_vacio.gd").regla()])
	if lineas.is_empty():
		return texto
	lineas.sort_custom(func(a, b): return int(a[0]) < int(b[0]))   # en el orden en que salen en la frase
	return texto + "\n" + RAYA + "\n" + "\n".join(lineas.map(func(x): return String(x[1])))
