# HERRAMIENTA (12/12): la descripcion de UNA habilidad y UNA magia al azar (o las de HABILIDAD=/MAGIA=), del nivel 1 al 5
# de su arbol por una rama, para ver como cambia (el bloque «Del árbol»).  -> material/descripcion_niveles.txt
extends Node

const UI_ARBOL = preload("res://scripts/ui/arbol_mejoras_ui.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")


func _ready() -> void:
	randomize()
	var out: PackedStringArray = []
	for carpeta in ["res://resources/abilities/", "res://resources/spells/"]:
		var elegida: String = OS.get_environment("HABILIDAD" if carpeta.contains("abilities") else "MAGIA")
		var lista: Array = []
		for f in DirAccess.open(carpeta).get_files():
			if f.ends_with(".tres"):
				var r = load(carpeta + f)
				if "arbol" in r and not r.arbol.is_empty():
					lista.append(f)
		var f: String = (elegida + ".tres") if elegida != "" else String(lista[randi() % lista.size()])
		var base = load(carpeta + f)
		# la rama: la del ultimo nodo de mas nivel de una rama al azar
		var finales: Array = base.arbol.filter(func(n): return not String(n.id).begins_with("linea_"))
		var mx: int = 0
		for n in finales:
			mx = maxi(mx, int(n.nivel_min))
		var tope: Array = finales.filter(func(n): return int(n.nivel_min) == mx)
		var ultimo = tope[randi() % tope.size()]
		var rama: Array = UI_ARBOL.camino_hasta(base, ultimo, []) + [ultimo]
		out.append("=".repeat(80))
		out.append("%s  (%s)" % [base.nombre, f])
		for nv in range(1, mx + 1):
			var hasta: Array = rama.filter(func(n): return int(n.nivel_min) <= nv)
			var m = Mejoras.montar(base, hasta.map(func(n): return String(n.id))) if not hasta.is_empty() else base
			out.append("-".repeat(80))
			out.append("NIVEL %d%s" % [nv, ("  (nodos: " + ", ".join(hasta.map(func(n): return String(n.nombre))) + ")") if not hasta.is_empty() else "  (sin nodos)"])
			out.append(String(m.descripcion_mecanica()) if m is SpellData else String(m.resumen()))
	if OS.get_environment("TODAS") == "1":
		out = _todas()
	var ruta: String = ProjectSettings.globalize_path("res://material/descripcion_niveles.txt")
	var fa := FileAccess.open(ruta, FileAccess.WRITE)
	fa.store_string("\n".join(out))
	fa.close()
	print("VOLCADO: ", ruta)
	get_tree().quit(0)


# TODAS=1: de cada habilidad y magia con arbol, la descripcion con CADA rama entera cogida (hasta cada nodo del ultimo
# nivel), marcando las frases que vienen del arbol con «>>» (para buscar las que repiten lo que ya dice la de arriba).
func _todas() -> PackedStringArray:
	var out: PackedStringArray = []
	for carpeta in ["res://resources/abilities/", "res://resources/spells/"]:
		for f in DirAccess.open(carpeta).get_files():
			if not f.ends_with(".tres"):
				continue
			var lista_env: String = OS.get_environment("LISTA")   # «a.tres,b.tres»: solo esas
			if lista_env != "" and not (lista_env.split(",") as Array).has(f):
				continue
			var base = load(carpeta + f)
			if not ("arbol" in base) or base.arbol.is_empty():
				continue
			var finales: Array = base.arbol.filter(func(n): return not String(n.id).begins_with("linea_"))
			var mx: int = 0
			for n in finales:
				mx = maxi(mx, int(n.nivel_min))
			for ultimo in finales.filter(func(n): return int(n.nivel_min) == mx):
				var rama: Array = UI_ARBOL.camino_hasta(base, ultimo, []) + [ultimo]
				var m = Mejoras.montar(base, rama.map(func(n): return String(n.id)))
				var extra: Array = load("res://scripts/items/magia/texto_del_arbol.gd" if m is SpellData else "res://scripts/items/habilidad/texto_del_arbol.gd").lineas(m)
				out.append("### %s | %s" % [f, ", ".join(rama.map(func(n): return String(n.nombre)))])
				for l in (String(m.descripcion_mecanica()) if m is SpellData else String(m.resumen())).split("\n"):
					out.append(("" if lista_env != "" else (">> " if extra.has(l) else "   ")) + l)
				if lista_env != "":
					out.append("")
	return out
