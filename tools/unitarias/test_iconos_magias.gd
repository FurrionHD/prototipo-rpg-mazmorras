extends "res://tools/unitarias/caso.gd"
# (10/12) LOS ICONOS DE LOS NODOS DE LAS MAGIAS (tools/iconos_magias_pixel.py --hornear). Cada nodo del arbol (menos la
# linea del 6 al 16, que lleva el de la magia con un "+") encuentra SU icono por el mismo camino que la pantalla del arbol
# (arbol_mejoras_ui._png_nodo). Se van añadiendo las magias segun se hornean.

const UI_ARBOL = preload("res://scripts/ui/arbol_mejoras_ui.gd")
const CON_ICONOS := ["res://resources/spells/pulso_menor.tres", "res://resources/spells/luz_restauradora.tres",
	"res://resources/spells/brasa.tres", "res://resources/spells/rocio.tres", "res://resources/spells/descarga.tres",
	"res://resources/spells/vendaje_de_luz.tres", "res://resources/spells/bola_fuego.tres", "res://resources/spells/pulso_arcano.tres",
	"res://resources/spells/rayo.tres", "res://resources/spells/chorro_agua.tres",
	"res://resources/spells/filo_ardiente.tres", "res://resources/spells/filo_fulgurante.tres", "res://resources/spells/filo_torrente.tres",
	"res://resources/spells/fortaleza.tres", "res://resources/spells/debilidad.tres",
	"res://resources/spells/filo_radiante.tres", "res://resources/spells/filo_umbrio.tres",
	"res://resources/spells/mar_de_brasas.tres", "res://resources/spells/estallido_solar.tres", "res://resources/spells/manto_brasas.tres",
	"res://resources/spells/manto_centellas.tres", "res://resources/spells/manto_marea.tres", "res://resources/spells/voragine_sombra.tres", "res://resources/spells/manto_aureo.tres", "res://resources/spells/manto_umbrio.tres", "res://resources/spells/shock_termico.tres", "res://resources/spells/tormenta.tres", "res://resources/spells/eclipse.tres"]


func test_cada_nodo_tiene_su_icono() -> void:
	for ruta in CON_ICONOS:
		var sp: SpellData = load(ruta)
		for n in sp.arbol:
			if String(n.id).begins_with("linea_"):
				continue
			var png: String = UI_ARBOL._png_nodo(sp, StringName(n.id))
			cierto(ResourceLoader.exists(png), "%s / %s: su icono (%s)" % [sp.nombre, n.nombre, png.get_file()])
			var tex: Texture2D = load(png) if ResourceLoader.exists(png) else null
			cierto(tex != null and tex.get_width() == 12 and tex.get_height() == 12, "%s / %s: de 12 x 12" % [sp.nombre, n.nombre])
