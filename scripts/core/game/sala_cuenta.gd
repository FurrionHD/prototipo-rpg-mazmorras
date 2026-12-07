# ============================================================
# LO QUE LA SALA APUNTA POR SU CUENTA en la ficha de cada jugador (barrida al servidor, 06/12; memoria barrida-servidor-plan):
# cosas que antes llevaba el juego de cada uno y la sala solo recortaba (ficha_dif.VIVO). Ahora las pone ella y se las
# manda (Net.ficha.en_la_ficha). Sin class_name: se usa por preload.
#   piso_hondo(peer, lugar)   el piso mas hondo de los del grupo, al llegar a un piso (Net._rel_lugar, ya validado)
# ============================================================
extends RefCounted


# EL PISO MAS HONDO (lo pide el arbol del basico): de los que van en su grupo, al llegar a un piso de verdad (la arena no).
static func piso_hondo(peer: int, lugar: String) -> void:
	if not lugar.begins_with("piso:"):
		return
	var p: int = int(lugar.trim_prefix("piso:"))
	if p < 1 or p == Game.reloj_pisos.PISO_ARENA:
		return
	var jd: JugadorData = Net.cartera._jd_de(peer)
	if jd == null:
		return
	var hace_falta: bool = false
	for pj in jd.equipo:
		if pj is PersonajeData and p > int(pj.piso_hondo):
			hace_falta = true
	if not hace_falta:
		return
	Net.ficha.en_la_ficha(jd.id, func() -> void:
		for pj in jd.equipo:
			if pj is PersonajeData and p > int(pj.piso_hondo):
				pj.piso_hondo = p)
