# ============================================================
# LOS PLATOS POR EL MAPA, DE SEGUNDO EN SEGUNDO (07/12, el jefe: "20 minutos son 20 minutos, y que se vea bien, no a saltos
# de 5 s"). Un estado de 'tiempo_real' (los platos) lleva en "turns" los SEGUNDOS que le quedan (StatusEffects.PLATO_TURNOS).
# Lo llama Game.estados_mapa.tick_estados con los segundos enteros que han pasado (el mismo reloj que los demas estados: se para
# con la pausa de un jugador y en la pelea, donde los baja combat._tick_platos). Con sala, corre en ella (reloj_sala.gd).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


# Le baja 'n' segundos a los platos de 'p' y quita los que se acaban. Devuelve si ha cambiado algo.
static func pasar(p: PersonajeData, n: int) -> bool:
	if n <= 0:
		return false
	var quedan: Array = []
	var cambio := false
	for d in p.estados:
		if not bool(StatusEffects.def(int(d.get("id", -1))).get("tiempo_real", false)):
			quedan.append(d)
			continue
		cambio = true
		var resto: int = int(d.get("turns", 0)) - n
		if resto > 0:
			var nuevo: Dictionary = (d as Dictionary).duplicate()
			nuevo["turns"] = resto
			quedan.append(nuevo)
		else:
			print("[estado] %s: se le pasa el %s" % [p.nombre, str(StatusEffects.def(int(d.get("id", -1))).get("nombre", "?"))])
	if cambio:
		p.estados = quedan
	return cambio
