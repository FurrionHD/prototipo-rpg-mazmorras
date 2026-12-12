# HERRAMIENTA (12/12): vuelca TODAS las cartas de los arboles de las magias tal como las enseña el juego (nombre, frase de
# sabor y lo que cambia, con los numeros reales) y la descripcion de cada magia, para repasarlas con docs/guia_textos.md.
#   godot --headless --path . res://tools/volcar_textos_arboles.tscn   -> material/textos_arboles.txt
extends Node

const UI_ARBOL = preload("res://scripts/ui/arbol_mejoras_ui.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")


func _ready() -> void:
	var out: PackedStringArray = []
	var dir := DirAccess.open("res://resources/spells")
	var nombres: Array = []
	for f in dir.get_files():
		if f.ends_with(".tres"):
			nombres.append(f)
	nombres.sort()
	for f in nombres:
		var base = load("res://resources/spells/" + f)
		if not (base is SpellData) or base.arbol.is_empty():
			continue
		out.append("=".repeat(90))
		out.append("%s  (%s)" % [base.nombre, f])
		out.append("DESCRIPCION: " + String(base.descripcion_mecanica()).replace("\n", " / "))
		for n in base.arbol:
			if String(n.id).begins_with("linea_"):
				continue
			out.append("  [%s] %s — «%s»" % [n.id, n.nombre, String(n.descripcion) if "descripcion" in n else ""])
			for l in UI_ARBOL.texto_cambios(base, n, []):
				out.append("      · " + String(l))
		# (12/12) la descripcion de la magia con la rama hasta su ultimo nodo cogida (el bloque «Del árbol»)
		var ultimo: Resource = null
		for n in base.arbol:
			if not String(n.id).begins_with("linea_"):
				ultimo = n
		var rama: Array = UI_ARBOL.camino_hasta(base, ultimo, []) + [ultimo]
		var montada = Mejoras.montar(base, rama.map(func(n): return String(n.id)))
		out.append("CON NODOS (" + ", ".join(rama.map(func(n): return String(n.nombre))) + "): " + String(montada.descripcion_mecanica()).replace("\n", " / "))
	var ruta: String = ProjectSettings.globalize_path("res://material/textos_arboles.txt")
	var fa := FileAccess.open(ruta, FileAccess.WRITE)
	fa.store_string("\n".join(out))
	fa.close()
	print("VOLCADO: ", ruta, " (", out.size(), " lineas)")
	get_tree().quit(0)
