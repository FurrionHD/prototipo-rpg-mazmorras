# ORDENES DE LA SONDA PARA LAS POSICIONES EN LA PELEA (17/12, prueba_pos_turno_red): la sala mueve a uno de los tuyos (un
# empujon, un salto) y le toca YA, antes de que su copia en la sala haya llegado al sitio nuevo. (tema de sonda_sala.gd)
extends RefCounted


static func hacer(p: Node, orden: String) -> String:
	var al: Combatant = p._aliados[0]
	var tm = p.turno_mapa
	match orden:
		"pos_empujar_y_turno":
			var antes: Vector2 = tm.pos_de(al)
			tm.deslices.pedir_desliz(al, antes + Vector2(70.0, 0.0), tm.Desliz.YA, 0)
			p.espejo.impactos_red._soltar_impactos_red()
			p._player = al
			p.turno_jugador._begin_player_turn()
			return "ok:%d:%d:%d" % [roundi(tm.pos_de(al).x), roundi(tm.pos_de(al).y), roundi(tm._radio)]
		"pos_borde":
			# El borde se corre (se deja al personaje FUERA) y contesta un paso de 20 px: vale tal cual. Con el borde en su sitio
			# y la respuesta fuera, se recorta. Devuelve cuanto se aparta de lo que dijo en cada caso.
			var arena: ArenaCombate = tm._arena()
			var rect: Rect2 = arena.rect
			var guardado: Array = [tm._quien, tm._inicio, tm._radio, tm._pos.get(al)]
			tm._quien = al
			tm._inicio = rect.get_center()
			tm._radio = 5000.0
			var dice: Vector2 = tm._inicio + Vector2(20.0, 0.0)
			arena.rect = Rect2(rect.position + Vector2(rect.size.x * 0.5 + 100.0, 0.0), rect.size * Vector2(0.4, 1.0))
			tm.anotar_pos_remota(al, [dice.x, dice.y])
			var fuera: float = (tm._pos[al] as Vector2).distance_to(dice)
			arena.rect = rect
			dice = Vector2(rect.end.x + 60.0, tm._inicio.y)
			tm.anotar_pos_remota(al, [dice.x, dice.y])
			var dentro: float = (tm._pos[al] as Vector2).distance_to(dice)
			tm._quien = guardado[0]
			tm._inicio = guardado[1]
			tm._radio = guardado[2]
			tm._pos[al] = guardado[3] if guardado[3] != null else tm.cuerpo_de(al).global_position
			return "borde:%d:%d" % [roundi(fuera), roundi(dentro)]
		"pos_espalda":
			return _espalda(p, tm, al)
		"pos_donde":
			return "pos:%d:%d" % [roundi(tm.pos_de(al).x), roundi(tm.pos_de(al).y)]
	return "?"


# EL SALTO DEL OPORTUNISTA a la espalda de cada enemigo, llegando de 8 sitios: el peor hueco entre mi caja y la de cualquier
# enemigo (negativo = metido dentro), con la cuenta de ahora y con la de antes; y cuantas veces no hay sitio.
static func _espalda(p: Node, tm, al: Combatant) -> String:
	var cu: Node2D = tm.cuerpo_de(al)
	var guardada: Vector2 = tm.pos_de(al)
	var ahora: float = INF
	var antes: float = INF
	var sin_sitio: int = 0
	var n: int = 0
	for e in p._enemies:
		if not e.is_alive():
			continue
		for i in 8:
			var dir: Vector2 = Vector2.RIGHT.rotated(i * PI / 4.0)
			tm._pos[al] = tm.pos_de(e) - dir * 90.0
			n += 1
			var s = tm.deslices.sitio_a_la_espalda(al, e, al)
			if s == null:
				sin_sitio += 1
			else:
				ahora = minf(ahora, _hueco(p, tm, cu, s))
			var d: Vector2 = (tm.pies_de(e) - tm.pies_de(al)).normalized()
			var v = tm.deslices._sitio_en_abanico(al, tm.pies_de(e), d, maxf(tm.radio_pisa(e), 8.0) + tm.radio_pisa(al) * 0.5 + 2.0, false)
			if v != null:
				antes = minf(antes, _hueco(p, tm, cu, v))
	tm._pos[al] = guardada
	return "espalda:%d:%d:%d:%d" % [floori(ahora), floori(antes), sin_sitio, n]


static func _hueco(p: Node, tm, cu: Node2D, nodo: Vector2) -> float:
	var h: float = INF
	for e in p._enemies:
		if e.is_alive():
			h = minf(h, Cuerpos.hueco_entre(tm._caja_en(cu, nodo), Cuerpos.caja_de(tm.cuerpo_de(e))))
	return h
