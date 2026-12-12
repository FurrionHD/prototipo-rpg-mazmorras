extends RefCounted
# ============================================================
#  texto_del_arbol.gd (habilidades) -- (12/12, el jefe: "si hazlo ahora en las habilidades") LO QUE LOS NODOS COGIDOS
#  AÑADEN A LA HABILIDAD, para su descripcion (el boton, la ficha del personaje). Igual que el de las magias
#  (scripts/items/magia/texto_del_arbol.gd): sale de las MISMAS frases que las cartas del arbol (AbilityData.frase_mejora),
#  sin textos nuevos. Los numeros de la tabla del arbol (daño, coste, alcance...) ya los cuenta el resumen con la habilidad
#  montada, y las frases «antes → despues» no se leen bien en una descripcion: fuera.
#  AbilityData.resumen() llama a lineas(). Sin class_name: se usa por load.
# ============================================================


# Campos que ya cuenta la frase del estado (sus turnos van sumados dentro: funciones_2._efecto_partes).
const _EN_LA_FRASE := ["efectos_turnos_extra", "efectos_turnos_enemigo", "esc_pct", "esc_usos"]   # esc_pct: en el bloque de la Escolta


static func lineas(a: Resource) -> Array:
	if not a.has_meta(&"nodos") or not a.has_meta(&"ruta_base"):
		return []
	var base: Resource = load(String(a.get_meta(&"ruta_base")))
	if base == null or not ("arbol" in base):
		return []
	var por_id: Dictionary = {}
	for n in base.arbol:
		if n != null:
			por_id[String(n.id)] = n
	# (12/12) una sola linea por mecanica, con el valor de AHORA: si un nodo mejora lo que puso otro (Coraza de muro ->
	# Coraza gruesa), sale una vez con el numero final, no las dos. Frase de cada campo = la habilidad montada contra la base.
	var out: Array = []
	var vistos: Dictionary = {}
	for id in (a.get_meta(&"nodos") as Array):
		var n: Resource = por_id.get(String(id))
		if n == null:
			continue
		for c in (n.cambios as Dictionary):
			if vistos.has(String(c)) or _EN_LA_FRASE.has(String(c)):
				continue
			vistos[String(c)] = true
			for frase in String(a.frase_mejora(String(c), base)).split("\n", false):
				var t: String = String(frase)
				if t == "" or t.contains("→") or out.has(t):
					continue
				out.append(t)
	return out
