extends RefCounted
# ============================================================
#  texto_del_arbol.gd -- (12/12, el jefe: "si se le añade nueva descripcion a la magia una vez tienes la del siguiente
#  nivel, porque tiene cosas extra") LO QUE LOS NODOS COGIDOS AÑADEN A LA MAGIA, para su descripcion (el boton, la ficha del
#  personaje). Sale de las MISMAS plantillas que las cartas del arbol (scripts/ui/arbol/texto_nodo_*.gd): no hay textos
#  nuevos que escribir nodo a nodo. Los numeros que ya cuenta la descripcion (daño, mana, frases, golpes, forma, prob) no se
#  repiten: solo lo que el nodo hace de nuevo.
#  SpellData.descripcion_mecanica() llama a lineas(). Sin class_name: se usa por load (desde scripts/items, sin ciclos).
# ============================================================

const Mejoras = preload("res://scripts/core/mejoras.gd")
const _YA_DICHO := ["Maná que cuesta", "Daño del hechizo", "Parte mágica", "Frases que recitar", "Golpes", "Bolas que caen",
	"Probabilidad de", "Alcance", "Radio del círculo", "Ancho", "Ángulo", "Distancia a la que llega", "Cura:", "Daño de ",
	"Daño en ", "Aumento de Ataque", "Turnos que dura", "Ataque que le quita", "Círculo donde caen",
	"Radio en el que revienta", "Distancia "]


static func lineas(s: Resource) -> Array:
	if not s.has_meta(&"nodos") or not s.has_meta(&"ruta_base"):
		return []
	var base: Resource = load(String(s.get_meta(&"ruta_base")))
	if base == null or not ("arbol" in base):
		return []
	var por_id: Dictionary = {}
	for n in base.arbol:
		if n != null:
			por_id[String(n.id)] = n
	var texto_nodo = load("res://scripts/ui/arbol/texto_nodo_magia.gd")
	var out: Array = []
	var cogidos: Array = []
	for id in (s.get_meta(&"nodos") as Array):
		var n: Resource = por_id.get(String(id))
		if n == null:
			continue
		var antes: Resource = Mejoras.montar_sin_nombre(base, cogidos)
		cogidos.append(n)
		var despues: Resource = Mejoras.montar_sin_nombre(base, cogidos)
		for l in texto_nodo.texto(base, antes, despues, n):
			var t: String = String(l)
			if t == "" or _YA_DICHO.any(func(p): return t.begins_with(p)) or out.has(t):
				continue
			out.append(t)
	return out
