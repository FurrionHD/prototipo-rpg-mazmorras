# «Ningún lingote de cobre todavía.» / «Ninguna flecha de cobre todavía.» (16/12): el genero sale de la primera palabra, y
# lo que va en plural (hebillas) se dice de otra manera. Lo usan la herreria, la carpinteria y la peleteria.
extends RefCounted


static func frase(nombre: String) -> String:
	var n: String = nombre.to_lower()
	var primera: String = n.get_slice(" ", 0)
	if primera.ends_with("s"):
		return "Todavía no tienes %s." % n
	return "%s %s todavía." % ["Ninguna" if primera.ends_with("a") else "Ningún", n]
