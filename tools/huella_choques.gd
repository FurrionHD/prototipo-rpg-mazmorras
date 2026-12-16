# (16/12) LO QUE CHOCA EN LA PELEA, VISTO DESDE UNA MAQUINA: para comparar la sala con cada jugador (prueba_town_dos_jugadores,
# fase 3). Devuelve "celdas_tapadas:huella|arena:huella|metidos": las celdas del piso donde no cabe un cuerpo
# (ui/tactico/choque_mapa.gd), la forma de la arena de la pelea y los que pelean metidos dentro de algo.
extends RefCounted

const _Choque := preload("res://scripts/ui/tactico/choque_mapa.gd")
const CUERPO := Vector2(26, 14)   # la huella del jugador (player.tscn)


static func de(pantalla: Node) -> String:
	var piso: Node = PisoVivo.primero_de(pantalla, &"dungeon_floor") if pantalla != null else null
	if piso == null:
		return "sin_piso"
	var tapadas: PackedVector2Array = []
	var gen = piso.gen
	for y in gen.alto:
		for x in gen.ancho:
			var c := Vector2i(x, y)
			if gen.es_suelo(c) and not _Choque.libre(piso, Rect2(gen.centro_px(c) - CUERPO * 0.5, CUERPO)):
				tapadas.append(Vector2(c))
	var forma := "no"
	var metidos: PackedStringArray = []
	for a in piso.get_tree().root.find_children("*", "", true, false):
		if not (a is ArenaCombate) or a.ajena or PisoVivo.primero_de(a, &"dungeon_floor") != piso:
			continue
		forma = "%s_%d" % [str(a.rect_celdas).replace(" ", ""), hash(a.mascara)]
		for cu in a.en_pelea:
			if is_instance_valid(cu):
				var h: Rect2 = pantalla.tactico._huella(cu)
				if not _Choque.libre(cu, Rect2(cu.global_position + h.position, h.size)):
					metidos.append(String(cu.name))
	return "%d:%d|%s|%d%s" % [tapadas.size(), hash(tapadas), forma, metidos.size(), "_".join(metidos)]
