extends RefCounted
# ============================================================
#  dano_en_stat.gd -- (12/12, el jefe: "pon el numero en porcentaje del daño magico", "pasalas todas"; guia de textos 1b:
#  el daño sale de la stat, nunca «del daño del hechizo» ni «de un golpe») EL DAÑO DE LO QUE AÑADE UN NODO, en % del
#  Ataque magico del lanzador, con las mismas cuentas que la descripcion de la magia (SpellData._pct_am):
#    total(d, f)     -> lo que haria el hechizo entero por f (la lava que vuelve a romper)
#    golpe(d, f)     -> f de UN golpe del hechizo (el Escupe y el pozo que se queda de la Vorágine)
#    plano(d, f)     -> f del daño base del hechizo, sin caida ni reparto (el sol, la luna, la Quemadura solar: _pegar)
#  Si el hechizo baja del centro al borde, lo dice: «… en el centro, que baja hasta un Y % en el borde».
#  Lo usan las plantillas de las cartas (texto_nodo_*.gd), que salen tambien en la descripcion (bloque del arbol).
# ============================================================


static func _frase(d: SpellData, centro: float, borde: float, elem: int = -1) -> String:
	var e: int = d.elemento if elem < 0 else elem
	var como: String = "como Daño Mágico" + ("" if e == Elementos.Elemento.NINGUNO else " de " + Elementos.nombre(e))
	if borde >= 0.0 and not is_equal_approx(centro, borde):
		return "un %s del Ataque mágico del lanzador %s en el centro, que baja hasta un %s en el borde" % [
			d._pct_am(centro), como, d._pct_am(borde)]
	return "un %s del Ataque mágico del lanzador %s" % [d._pct_am(centro), como]


static func total(d: SpellData, f: float, elem: int = -1) -> String:
	if d.forma_caida.size() >= 2:
		return _frase(d, float(d.forma_caida[0]) * f, float(d.forma_caida[1]) * f, elem)
	return _frase(d, d.dano_objetivo * f, -1.0, elem)


static func golpe(d: SpellData, f: float) -> String:
	var g: float = float(maxi(d.golpes(), 1))
	if d.forma_caida.size() >= 2:
		return _frase(d, float(d.forma_caida[0]) / g * f, float(d.forma_caida[1]) / g * f)
	return _frase(d, d.dano_objetivo / g * f, -1.0)


static func plano(d: SpellData, f: float, elem: int = -1) -> String:
	return _frase(d, f, -1.0, elem)
