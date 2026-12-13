extends RefCounted
# ============================================================
#  juntar_del_arbol.gd -- (12/12, el jefe: "la descripcion base cambia para implementar lo nuevo... no tiene por que
#  ser una frase mas: se añadira al lado o en una frase que se hace mas larga") METE lo que añaden los nodos DENTRO de la
#  descripcion: cada frase nueva va pegada (en la misma linea) a la frase que ya habla de lo mismo (el mismo estado, la
#  guardia, el escudo, el Impulso...). Lo que no habla de nada que ya este, va antes del coste.
#  Lo usan SpellData.descripcion_mecanica y AbilityData.resumen. Sin class_name: por load.
# ============================================================

const _PALABRAS := ["guardia", "escudo", "Impulso", "Presa", "postura", "Juramento", "Coraza", "humo", "Velo de humo", "Muro",
	"imbu", "impregn", "pozo", "campo", "shock", "charco", "suelo", "detonador", "flecha", "virote", "remolino"]


# 'causa' = nombres de los estados que causa a los enemigos: lo nuevo que hable de uno de ellos va con la frase que lo
# causa («Tiene un 80 % de probabilidad base de…»), aunque esa frase lo diga por lo que hace y no por su nombre.
static func juntar(lineas: Array, extra: Array, causa: Array = []) -> Array:
	var l: Array = lineas.duplicate()
	var claves: Array = _PALABRAS.duplicate()
	for id in StatusEffects.Id.values():
		var nom: String = String(StatusEffects.def(int(id)).get("nombre", ""))
		if nom.length() >= 4:
			claves.append(nom)
	var sueltas: Array = []
	for e in extra:
		var t: String = String(e)
		var donde: int = -1
		if causa.any(func(c): return t.contains(String(c))):
			for k in l.size():
				var bc: String = String(l[k])
				if bc.begins_with("Tiene un ") or bc.begins_with("Cada golpe tiene un "):
					donde = k
					break
		for k in range(l.size() - 1, -1, -1):
			if donde >= 0:
				break
			var b: String = String(l[k])
			if b.begins_with("Coste") or b.begins_with("Forma") or b.begins_with("Maná") or b.begins_with("Frases"):
				continue
			if claves.any(func(c): return t.contains(c) and b.contains(c)):
				donde = k
				break
		if donde >= 0:
			l[donde] = _pegar(String(l[donde]), t)
			continue
		# (12/12, el jefe: "pueden ir en la misma linea, la condicion es la misma") lo que habla de lo mismo que otra
		# frase nueva que no tenia donde pegarse, va con ella
		var con: int = -1
		for k in sueltas.size():
			var b2: String = String(sueltas[k])
			if claves.any(func(c): return t.contains(c) and b2.contains(c)):
				con = k
				break
		if con >= 0:
			sueltas[con] = _pegar(String(sueltas[con]), t)
		else:
			sueltas.append(t)
	var i_coste: int = l.size()
	for k in l.size():
		var b: String = String(l[k])
		if b.begins_with("Coste") or b.begins_with("Maná") or b.begins_with("Frases") or b.begins_with("Con dos armas iguales"):
			i_coste = k
			break
	for k in sueltas.size():
		l.insert(i_coste + k, sueltas[k])
	return l


# (12/12, el jefe: "pones otra vez lo mismo, mientras dure y mientras dure") Pega 't' detras de 'linea'. Si la ultima
# frase de la linea empieza igual que 't' («Mientras le dure su Fortaleza, quien la usa …»), las junta en una:
# «Mientras le dure su Fortaleza, quien la usa suma un 15 %… y se cura un 5 %…».
static func _pegar(linea: String, t: String) -> String:
	var corte: int = linea.rfind(". ")
	var ultima: String = linea.substr(corte + 2) if corte >= 0 else linea
	var coma_u: int = ultima.find(", ")
	var coma_t: int = t.find(", ")
	# (13/12) las que empiezan con las mismas palabras («El enemigo que sufre el shock queda Vulnerable…» + «… queda con
	# Cristal…»): una sola, «… queda Vulnerable durante 2 turnos y con Cristal durante 2 turnos».
	var pu: PackedStringArray = ultima.split(" ")
	var pt: PackedStringArray = t.split(" ")
	var comun: int = 0
	while comun < mini(pu.size(), pt.size()) - 1 and pu[comun] == pt[comun]:
		comun += 1
	if comun >= 5 and coma_t < 0:
		return linea.trim_suffix(".") + " y " + " ".join(pt.slice(comun))
	if coma_u > 0 and coma_u == coma_t and ultima.substr(0, coma_u) == t.substr(0, coma_t):
		var resto: String = t.substr(coma_t + 2)
		var cola_u: String = ultima.substr(coma_u + 2)
		for suj in ["quien la usa ", "quien lo usa ", "el lanzador ", "el portador "]:
			if cola_u.begins_with(suj):
				if resto.begins_with(suj):
					resto = resto.substr(suj.length())
				else:   # «el Ataque de quien la usa aumenta» -> «su Ataque aumenta»
					var re := RegEx.create_from_string("^el (\\S+) de " + suj)
					resto = re.sub(resto, "su $1 ")
		# una enumeracion: «A y B» + C -> «A, B y C» (la «y» de antes la puso esta misma funcion)
		var base_l: String = linea.trim_suffix(".")
		var y_antes: int = base_l.rfind(" y ")
		if y_antes > linea.length() - ultima.length():
			base_l = base_l.substr(0, y_antes) + "," + base_l.substr(y_antes + 2)
		return base_l + " y " + resto
	return linea + " " + t
