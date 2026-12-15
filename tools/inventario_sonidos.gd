# INVENTARIO DE SONIDOS (15/12): que habilidad, magia o basico suena, con que fichero, y cual sale MUDO en el mapa.
# Pregunta al mismo sitio que la pelea (efectos._estilo_de_habilidad no hace falta: manda fx_estilo_mapa y si no fx_estilo).
#   godot --headless --path . res://tools/inventario_sonidos.tscn
extends Node


func _ready() -> void:
	var por_quien := {}
	var d := DirAccess.open("res://resources/abilities")
	var n := 0
	for f in d.get_files():
		if not f.ends_with(".tres"):
			continue
		var ab = load("res://resources/abilities/" + f)
		if not (ab is AbilityData):
			continue
		n += 1
		var clave: String = f.get_basename()
		var est: int = ab.fx_estilo_mapa if ab.fx_estilo_mapa >= 0 else ab.fx_estilo
		var suena: String = Sonido._resolver(clave if Sonido.CLAVES.has(clave) else "", est)
		var antes: String = Sonido._resolver("", ab.fx_estilo)
		var k: String = "MUDA" if suena == "" else suena
		if not por_quien.has(k):
			por_quien[k] = []
		por_quien[k].append(clave + ("(la de la fila: %s)" % antes if suena == "" and antes != "" else ""))
	print("INV habilidades %d" % n)
	for k in por_quien:
		print("INV %s [%d]: %s" % [k, por_quien[k].size(), ", ".join(por_quien[k])])
	for e in ["BESTIA_MORDISCO", "BESTIA_COLMILLO", "SLIME_GOLPE", "INSECTO_QUELICEROS", "FLECHA", "VIROTE"]:
		print("INV basico %s -> '%s'" % [e, Sonido._resolver("", CombatFX.Estilo[e])])
	get_tree().quit()
