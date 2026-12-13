# ============================================================
# LO QUE DICEN LOS NODOS DE HERALDO DEL VACIO (13/12; campos en campos_heraldo.gd, lo hace scripts/ui/magia/nodos_heraldo.gd).
# Lo llama texto_nodo_magia.frase antes que nada: SIGUE = esto no es suyo, que hable quien siempre. Salen en la carta del arbol
# y, sin las de «→» ni las de «Ya no», en la descripcion de la magia (juntar_del_arbol). Guia de textos 1c. Por preload.
# ============================================================
extends RefCounted

const _TNodos = preload("res://scripts/ui/magia/nodos_heraldo.gd")
const _THerida = preload("res://scripts/core/combatant/herida_vacio.gd")
const SIGUE := "?"


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"forma":
			if int(a.forma_apunte) == int(d.forma_apunte):
				return ""
			return "Quién lo recibe: todos los aliados de alrededor → uno solo, que esté a %s o menos del lanzador." % \
				AbilityData.casillas_txt(d.forma_rango)
		"forma_apunte", "forma_rango", "suelo_mapa":
			return ""
		"forma_radio":
			return "" if d.radio_imbuir() <= 0.0 else "Distancia a la que lo reciben los aliados: %s → %s." % [
				AbilityData.casillas_txt(a.radio_imbuir()), AbilityData.casillas_txt(d.radio_imbuir())]
		"frases":
			return "Frases: %d → %d." % [a.frases.size(), d.frases.size()]
		"imbue_usos":
			return "Ataques que dura: %d → %d." % [a.imbue_usos, d.imbue_usos]
		"imbue_prob":
			return "Probabilidad base de causar Roído en cada golpe: %s → %s." % [_pct(a.imbue_prob), _pct(d.imbue_prob)]
		"imbue_spd_mult":
			return "Velocidad que da mientras dura: +%s → +%s." % [_pct(a.imbue_spd_mult - 1.0), _pct(d.imbue_spd_mult - 1.0)]
		"heraldo_arranca":
			if d.heraldo_arranca <= 0.0:
				return ""
			return ("Por cada 1 %% de vida máxima que su herida le quita a un enemigo, el portador gana un escudo de Vacío del 1 %% de la suya. " \
				+ "Hasta un máximo de un %s.") % _pct(_TNodos.tope_arrancado(d))
		"heraldo_ensana":
			if d.heraldo_ensana <= 0.0:
				return ""
			return ("Cada golpe seguido al mismo enemigo aumenta la herida que le abre en un %s. Si golpea a otro, vuelve a empezar. " \
				+ "Hasta un máximo de un %s.") % [_pct(d.heraldo_ensana), _pct(d.heraldo_ensana_tope)]
		"heraldo_grieta":
			if d.heraldo_grieta <= 0:
				return ""
			return ("Cada %d golpes que dan entre todos los que lo llevan, un gusano sale de la grieta y muerde al enemigo con más " \
				+ "herida: inflige un %s del Ataque mágico del lanzador como Daño Mágico de Vacío.") % [d.heraldo_grieta, _pct(d.heraldo_grieta_mult)]
		"heraldo_atras":
			if d.heraldo_atras <= 0.0:
				return ""
			return ("Cuando muere un enemigo con herida, el aliado con menos vida se cura la misma parte de su vida máxima que la herida " \
				+ "le había quitado a ese enemigo. Hasta un máximo de un %s.") % _pct(d.heraldo_atras)
		"heraldo_escudo":
			if d.heraldo_escudo <= 0.0:
				return ""
			return ("Al recibirlo, el portador gana un escudo de Vacío del %s de su vida máxima. Todo el daño que para el escudo le abre herida al " \
				+ "enemigo que golpea, como si fuera Daño de Vacío.") % _pct(d.heraldo_escudo)
		"heraldo_esquirlas":
			if d.heraldo_esquirlas <= 0:
				return ""
			return ("Cada ataque enciende una esquirla de la corona. Con %d, el Heraldo despierta: durante los siguientes %d ataques, su " \
				+ "Daño de Vacío se multiplica por %d y cada golpe puede quitar hasta un %s de vida máxima en vez de un %s. Después, la corona se " \
				+ "apaga y vuelve a empezar.") % [d.heraldo_esquirlas, d.heraldo_despierto, roundi(d.heraldo_despierto_mult),
				_pct(_THerida.TOPE_GOLPE * _TNodos.HERIDA_DESPIERTO), _pct(_THerida.TOPE_GOLPE)]
		"heraldo_traga":
			if d.heraldo_traga <= 0.0:
				return ""
			return ("Si tras un golpe a un enemigo le queda menos vida que la que su herida le ha quitado, el Vacío se lo traga y muere. " \
				+ "Solo por debajo de un %s de su vida máxima. No afecta a los jefes ni a los mutantes.") % _pct(d.heraldo_traga)
	return SIGUE
