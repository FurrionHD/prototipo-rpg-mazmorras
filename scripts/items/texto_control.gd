extends RefCounted
# ============================================================
#  texto_control.gd -- (12/12, el jefe: "recuerda que todas nuestras cosas van por cargas: que especifique que tiene
#  probabilidad de meter 3 cargas de Miedo; lo mismo con stun y otras") COMO SE ESCRIBE UN CONTROL (StatusEffects.CONTROL:
#  Aturdido, Miedo, Parálisis, Derribado, Congelado). Ninguno entra directo (Combatant.apply_status): mete
#  Combatant.CARGAS_POR_CONTROL cargas en su barra y el estado entra cuando la barra se llena.
#  Lo usan las frases de los estados de las habilidades (funciones_2) y de las magias (SpellData). Sin class_name: por load.
# ============================================================


static func es(id: int) -> bool:
	return StatusEffects.es_control(id)


# «queda Aturdido», «queda con Miedo»
static func queda(id: int) -> String:
	var nom: String = String(StatusEffects.def(id).get("nombre", "?"))
	return ("queda con " if id == StatusEffects.Id.MIEDO or id == StatusEffects.Id.PARALISIS else "queda ") + nom


# «sumar 3 cargas a la barra de Miedo de cada enemigo alcanzado; si es esta habilidad la que la llena, queda con Miedo
# durante 2 turnos». (12/12, el jefe: "algunas habilidades no dejan Miedo 2 turnos: especifica que si es esta la que llena
# la barra") El estado entra con los turnos de lo que llena la barra (Combatant.apply_status).
static func accion(id: int, quien: String, durante: String, veces: int = 1, que: String = "esta habilidad la que") -> String:
	var n: int = Combatant.CARGAS_POR_CONTROL * maxi(veces, 1)
	var nom: String = String(StatusEffects.def(id).get("nombre", "?"))
	return "sumar %d cargas a la barra de %s%s; si es %s la llena, %s%s" % [n, nom, (" de " + quien) if quien != "" else "",
		que, queda(id), durante]


# «si es este golpe el que la llena, queda Aturdido durante 1 turno»: para los nodos que suman cargas sueltas
# (sumar_cargas_control, que pone el estado con los turnos de su ficha).
static func si_llena(id: int, que: String = "este golpe el que") -> String:
	var t: int = int(StatusEffects.def(id).get("turns", 1))
	return "si es %s la llena, %s durante %d turno%s" % [que, queda(id), t, "" if t == 1 else "s"]
