# ============================================================
# LA CORONA DE RUNAS DEL SELLO ARCANO EN LA ARENA (07/12; el dibujo es scripts/fx/corona_runas.gd, la regla
# scripts/ui/magia/sello_pulso.gd). Como la Marca de la luna (pixel_bichos._tick_marcas): se mira cada fotograma quien lleva
# el estado (tambien en el espejo: el estado y sus runas viajan), se le pone la corona sobre la cabeza del dibujo y se le
# añaden las runas que diga su estado. Si el estado se va con la corona LLENA, ha estallado: se ve el estallido; si no
# (se acabo la pelea, se lo quitaron), se va sin mas. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TCorona := preload("res://scripts/fx/corona_runas.gd")
const ID := StatusEffects.Id.SELLO_ARCANO

var _coronas: Dictionary = {}   # Combatant -> {"nodo", "runas", "marcas", "ancla": Vector2 (la caja va respecto a sus pies)}


func tick(pantalla, tm, arena: Node) -> void:
	for c in pantalla._enemies + pantalla._aliados:
		var cb: Combatant = c
		var lleva: bool = cb.is_alive() and tm.estados_vistos.tiene(cb, ID) and tm.cuerpo_de(cb) != null
		var s = _coronas.get(cb)
		if lleva:
			var e = cb.get_status(ID)
			if s == null or not is_instance_valid(s["nodo"]):
				var b: Rect2 = tm.bulto_visual(cb)   # (el DIBUJO: la cabeza de verdad)
				var pies: Vector2 = tm.pies_de(cb)
				var n = _TCorona.poner(arena, Rect2(b.position - pies, b.size), float(e.extras.get("radio", 60.0)))
				s = {"nodo": n, "runas": 0, "marcas": int(e.extras.get("marcas", 5))}
				_coronas[cb] = s
			(s["nodo"] as Node2D).global_position = tm.pies_de(cb)
			# (en el espejo los extras no llegan: las runas vienen en la magnitud, como la fase de la Noche de luna)
			var quiere: int = maxi(int(e.extras.get("sello_runas", 0)), roundi(e.magnitude))
			while int(s["runas"]) < quiere:
				s["nodo"].marcar()
				s["runas"] = int(s["runas"]) + 1
		elif s != null:
			_coronas.erase(cb)
			if is_instance_valid(s["nodo"]):
				if int(s["runas"]) >= int(s["marcas"]):
					s["nodo"].estallar()   # (se va sola al acabar)
				else:
					(s["nodo"] as Node).queue_free()


func quitar() -> void:
	for c in _coronas:
		if is_instance_valid(_coronas[c]["nodo"]):
			(_coronas[c]["nodo"] as Node).queue_free()
	_coronas.clear()
