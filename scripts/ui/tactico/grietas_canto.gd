# ============================================================
# LAS GRIETAS MIENTRAS SE RECITA Fauces del Vacío (13/12, el jefe: "segun avanzan las frases la grieta se hace mas grande; si se lo
# cortan, la grieta desaparece"). Lo llama circulos_magicos con los conjuros en curso (en el espejo, los que llegan por la red), asi
# que sale igual en todas las pantallas. Las grietas las guarda eclipse_grietas.gd, de donde las coge el lanzamiento.
# (tema de combat_tactico.gd, colgado de circulos_magicos; llega a el por _tm)
# ============================================================
extends RefCounted

const _TGrietas = preload("res://scripts/fx/magia_mayor/eclipse_grietas.gd")

var _tm
var _de: Dictionary = {}   # Combatant -> su registro (eclipse_grietas)


func _init(tm) -> void:
	_tm = tm


# 'vistos' = {Combatant: [SpellData, frases dichas, punto o null]}
func tick(vistos: Dictionary) -> void:
	var arena: Node = _tm._arena()
	for c in vistos:
		var sp: SpellData = vistos[c][0]
		var dichas: int = int(vistos[c][1])
		if arena == null or sp.suelo_mapa != SueloRoto.Tipo.MAGIA_ECLIPSE or dichas <= 0 or not (vistos[c][2] is Vector2):
			continue
		if not _de.has(c):
			var f = _tm.hechizos_mapa.forma_hechizo(sp, c, vistos[c][2])
			_de[c] = _TGrietas.empezar(arena, sp.engendros > 0, f.centro, f.radio)
		_TGrietas.recitar(_de[c], clampf(float(dichas) / float(maxi(1, sp.longitud())), 0.0, 1.0))
	for c in _de.keys():   # ha dejado de recitar sin avisar (huye, cae, se acaba la pelea)
		if not vistos.has(c):
			_TGrietas.cortar(_de[c])
			_de.erase(c)


# circulos_magicos.circulo_acaba: lo suelta (esperan al lanzamiento) o le sale mal.
func acaba(c: Combatant, disparo: bool) -> void:
	if not _de.has(c):
		return
	if disparo:
		_TGrietas.soltar(_de[c], _tm._pantalla.get_tree())
	else:
		_TGrietas.cortar(_de[c])
	_de.erase(c)
