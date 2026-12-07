# ============================================================
# EN SU JUEGO: EL AGUANTE LO MANDA LA SALA (posicion como los competitivos, PASO 6, 07/12; memoria posicion-competitiva-plan).
# Su juego sigue gastandolo y recuperandolo al momento (prediccion, player.gd y aguante_jug.gd); con cada respuesta de la sala
# (net_mover._donde: "en el paso n llevais esto") se corrige por la diferencia con lo que llevaba el en ese paso, y si
# va agotado o no lo dice ella. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


# Lo que lleva su juego AHORA, por uid (el del lider vive en el cuerpo: current_stamina).
static func foto(cuerpo: Node) -> Dictionary:
	var out: Dictionary = {}
	if cuerpo == null or not ("current_stamina" in cuerpo) or cuerpo.get("_pj_actual") == null:
		return out
	out[String(cuerpo._pj_actual.uid)] = float(cuerpo.current_stamina)
	for pj in Game.grupo.companeros():
		out[String(pj.uid)] = float(cuerpo.aguante_jug._aguante_de(pj))
	return out


# 'antes': su foto en ese paso; 'sala': [[uid, aguante, agotado], ...]. Devuelve cuanto se ha corregido (el mayor).
static func corregir(cuerpo: Node, antes: Dictionary, sala: Array) -> float:
	var mayor: float = 0.0
	if cuerpo == null or cuerpo.get("_pj_actual") == null:
		return mayor
	var lider: String = String(cuerpo._pj_actual.uid)
	for e in sala:
		if not (e is Array) or (e as Array).size() < 3 or not antes.has(String(e[0])):
			continue
		var uid: String = String(e[0])
		var dif: float = float(e[1]) - float(antes[uid])
		if uid == lider:
			if absf(dif) > 0.5:
				cuerpo.current_stamina = clampf(float(cuerpo.current_stamina) + dif, 0.0, float(cuerpo.max_stamina))
			cuerpo._exhausted = bool(e[2])
		else:
			for pj in Game.grupo.companeros():
				if String(pj.uid) == uid:
					if absf(dif) > 0.5:
						pj.stamina = clampf(cuerpo.aguante_jug._aguante_de(pj) + dif, 0.0, cuerpo.aguante_jug._calc_max_aguante(pj))
					pj.set_meta("sin_fuelle", bool(e[2]))
		mayor = maxf(mayor, absf(dif))
	return mayor
