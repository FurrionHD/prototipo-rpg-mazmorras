extends RefCounted
# ============================================================
#  texto_shock.gd -- (13/12, Shock termico fulminante) LA FRASE DE LOS GOLPES EN ORDEN y la del SHOCK, para la descripcion
#  (SpellData._texto_mezcla). El shock es la regla general de elements.gd (AMPLIFICA_POR_ESTADO): el golpe de Agua sobre un
#  enemigo con Quemadura hace un 50 % mas y la gasta (Combatant.consumir_amplificadores); SHOCK MAS FUERTE lo sube
#  (shock_mult, nodos_shock.gd). Sin class_name: por load.
# ============================================================


static func frase(s) -> String:
	var orden: Array = []
	for e in s.elemento_mix:
		orden.append(int(e))
	var nombres: Array = orden.map(func(e): return "el de " + Elementos.nombre(e))
	var t: String = "Primero da el golpe de %s y después %s." % [Elementos.nombre(orden[0]),
		", ".join(PackedStringArray(nombres.slice(1)))]
	var i_f: int = orden.find(Elementos.Elemento.FUEGO)
	var i_a: int = orden.find(Elementos.Elemento.AGUA)
	if i_f >= 0 and i_a > i_f:
		var mas: float = s.shock_mult if s.shock_mult > 0.0 else 0.5
		t += " Si el golpe de Agua cae sobre un enemigo con Quemadura (el shock), el daño de ese golpe aumenta en un %d %% y le quita la Quemadura." % roundi(mas * 100.0)
	return t
