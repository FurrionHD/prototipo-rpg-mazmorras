# ============================================================
# LO QUE HACEN LOS NODOS DE LOS FILOS (10/12; memoria arboles-magia-filos; campos en scripts/items/magia/campos_raras.gd).
# Lo llaman con una linea:
#   portadores()  apoyo_magia._aplicar_imbuicion: a quien le llega (el elegido, o con el FILO PARA EL GRUPO todos los tuyos
#                 a filo_grupo de ti)
#   al_poner()    apoyo_magia: lo que pasa al ponerlo en cada portador
# (Lo de cada golpe, los finales y los campos, en los pasos siguientes.)
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func portadores(spell: SpellData, elegido: Combatant) -> Array:
	if spell.filo_grupo <= 0.0 or _pantalla.turno_mapa == null:
		return [elegido]
	var yo: Combatant = _mag._lanza()
	var tm = _pantalla.turno_mapa
	var out: Array = []
	for c in _pantalla._aliados_vivos():
		if tm.cuerpo_de(c) != null and tm.pies_de(c).distance_to(tm.pies_de(yo)) <= spell.filo_grupo:
			out.append(c)
	if elegido != null and not out.has(elegido):
		out.append(elegido)
	return out


func al_poner(_spell: SpellData, _q: Combatant) -> void:
	pass
