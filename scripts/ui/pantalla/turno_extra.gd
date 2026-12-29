extends RefCounted
# ============================================================
#  turno_extra.gd -- TURNOS EXTRA y ADELANTOS DE BARRA (25/12, el jefe: "son muy diferentes, miralo en el HSR: uno gana un
#  turno extra y eso no le mueve en la barra; el otro se adelanta un 100 % y eso si le consume lo que ya llevaba").
#   TURNO EXTRA (AbilityData.turnos_extra): justo al acabar su accion vuelve a actuar, SIN tocar su barra (al acabar el
#     extra sigue donde iba). No cuenta como turno para lo que dura: no baja cooldowns ni estados, ni lo cuenta lo que va
#     por turnos (combat.turno_empieza). Puede andar otra vez.
#   ADELANTO (AbilityData.adelanta_barra): la barra sube ese tanto (1,0 = una barra entera: le toca ya, y lo que llevaba
#     de mas se gasta en ese turno).
#  Lo lleva quien lleva la pelea (la sala en multi); en el espejo no pasa nada (no avanza barras).
#  Sin class_name: preload desde combat.gd y combat_habilidades.gd.
# ============================================================


# Tras usar una habilidad: lo que da de turnos y barra. Devuelve las frases para el log.
static func tras_habilidad(pantalla, ab, c) -> Array:
	var out: Array = []
	if ab == null or c == null or not pantalla._gauge.has(c):
		return out
	if int(ab.get("turnos_extra")) > 0:
		for i in int(ab.turnos_extra):
			pantalla._turnos_extra.append(c)
		out.append("%s gana un turno extra" % c.nombre)
	if float(ab.get("adelanta_barra")) > 0.0:
		pantalla._gauge[c] = float(pantalla._gauge[c]) + pantalla.UMBRAL * float(ab.adelanta_barra)
		out.append("%s se adelanta un %d %% en la barra" % [c.nombre, roundi(float(ab.adelanta_barra) * 100.0)])
	return out


# En el bucle de la barra (combat._process, con la pelea avanzando): si alguien tiene un turno extra, lo juega YA, sin que
# corra la barra de nadie. true = ha empezado uno.
static func toca(pantalla) -> bool:
	while not pantalla._turnos_extra.is_empty():
		var c = pantalla._turnos_extra.pop_front()
		if c == null or not c.is_alive():
			continue
		if pantalla._aliados.has(c):
			pantalla._player = c
			pantalla._state = pantalla.State.WAITING_PLAYER
			pantalla._preps_turno.clear()
			pantalla.final_pelea.golpeados_en_la_accion.clear()
			pantalla.final_pelea._pasiva_hecha.clear()
			pantalla._set_log("%s tiene un turno extra." % c.nombre, "s")
			pantalla.turno_mapa.empezar_turno(c)   # puede andar otra vez
			pantalla._update_hp()
			pantalla.turno_jugador._pedir_accion_del_turno()
			return true
		if pantalla._enemies.has(c):
			pantalla._set_log("%s tiene un turno extra." % c.nombre, "s")
			pantalla.turno_mapa.ia_mapa.turno_enemigo(c)
			return true
	return false
