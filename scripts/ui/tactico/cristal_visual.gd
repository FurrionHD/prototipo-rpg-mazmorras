# ============================================================
# EL CRISTAL EN LA ARENA (13/12, Shock termico fulminante; el dibujo es scripts/fx/cristal_cuerpo.gd, la regla
# scripts/core/combatant/cristal.gd). Como el Sello arcano (sello_visual.gd): se mira cada fotograma quien lleva el estado (en
# el espejo tambien: los estados viajan), se le pone la costra de cristal sobre el dibujo y, cuando el estado se va (un golpe
# lo ha partido o se le ha acabado), el cristal estalla. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TCristal := preload("res://scripts/fx/cristal_cuerpo.gd")
const ID := StatusEffects.Id.CRISTAL

var _costras: Dictionary = {}   # Combatant -> el nodo


func tick(pantalla, tm, arena: Node) -> void:
	for c in pantalla._enemies + pantalla._aliados:
		var cb: Combatant = c
		var lleva: bool = cb.is_alive() and tm.estados_vistos.tiene(cb, ID) and tm.cuerpo_de(cb) != null
		var n = _costras.get(cb)
		if lleva:
			if n == null or not is_instance_valid(n):
				var b: Rect2 = tm.bulto_visual(cb)
				var pies: Vector2 = tm.pies_de(cb)
				n = _TCristal.poner(arena, Rect2(b.position - pies, b.size))
				_costras[cb] = n
			(n as Node2D).global_position = tm.pies_de(cb)
		elif n != null:
			_costras.erase(cb)
			if is_instance_valid(n):
				n.romper()   # (se va sola al acabar)


func quitar() -> void:
	for c in _costras:
		if is_instance_valid(_costras[c]):
			(_costras[c] as Node).queue_free()
	_costras.clear()
