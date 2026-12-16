# ============================================================
# LO QUE DICEN LOS NODOS DE FAUCES DEL VACIO (13/12; campos en campos_fauces.gd, lo hace scripts/ui/magia/nodos_fauces.gd). Lo
# llama texto_nodo_epicas.frase. Salen en la carta del arbol y en la descripcion de la magia (texto_del_arbol). Guia de
# textos 1c: estados por su nombre, controles por cargas, daño de la stat, limites al final. Sin class_name: por preload.
# ============================================================
extends RefCounted

const _TD = preload("res://scripts/ui/arbol/dano_en_stat.gd")
const _TC = preload("res://scripts/items/texto_control.gd")
const N_GRIETAS := 5   # las grietas pequeñas de los engendros (eclipse_engendros.N_GRIETAS)


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


# LOS ENGENDROS, en la carta y en la descripcion ('cuanto' = lo que inflige un mordisco, ya escrito).
const ENGENDROS_EMPIEZA := "En vez de la bestia"

static func _engendros(d: SpellData, cuanto: String) -> String:
	return (ENGENDROS_EMPIEZA + ", se abren %d grietas pequeñas en el cielo y salen %d engendros que muerden por turnos a los enemigos del "
		+ "círculo. Cada mordisco inflige %s por cada enemigo que haya dentro, hasta un máximo de %d. Si solo hay uno, recibe todos los "
		+ "mordiscos.") % [N_GRIETAS, d.engendros, cuanto, d.engendros]


# LA FRASE DEL DAÑO con Engendros (SpellData._descripcion_sin_arbol): ya no es un mordisco a todos.
static func ataque(s: SpellData, ref: float) -> String:
	return _engendros(s, "un %s del Ataque mágico del lanzador como Daño Mágico de %s" % [
		s._pct_am(s.dano_objetivo / float(s.engendros), ref), Elementos.nombre(s.elemento)])


# LAS GRIETAS NO SE CIERRAN: lo del suelo que se queda, dicho como lo que es (texto_nodo_poco lo pide aqui).
static func grietas(d: SpellData) -> String:
	return "Las grietas se quedan abiertas durante %d turnos: cuando un enemigo empieza su turno dentro, del suelo salta un gusano que le inflige %s." % [
		d.suelo_turnos, _TD.plano(d, d.suelo_dano)]


static func frase(c: String, _a: SpellData, d: SpellData) -> String:
	match c:
		"devorar", "devorar_pct":
			if d.devorar <= 0 or c != "devorar":
				return ""
			return ("Antes del mordisco, la grieta del suelo se traga hasta %d estados buenos de cada enemigo de dentro, y el daño " \
				+ "que inflige el mordisco a ese enemigo aumenta en un %s por cada uno.") % [d.devorar, _pct(d.devorar_pct)]
		"arrastra_derribo":
			if d.arrastra_derribo <= 0:
				return ""
			return ("Arrastra a los enemigos mordidos hacia el centro del círculo y suma %d cargas a la barra de Derribado de cada " \
				+ "uno; %s.") % [d.arrastra_derribo, _TC.si_llena(StatusEffects.Id.DERRIBADO, "este hechizo el que")]
		"traga_mana", "traga_mana_tope":
			if d.traga_mana <= 0.0 or c != "traga_mana":
				return ""
			return ("Cada enemigo que muere por el mordisco le devuelve al lanzador un %s del maná gastado en lanzarla. Hasta un " \
				+ "máximo de un %s.") % [_pct(d.traga_mana), _pct(d.traga_mana_tope)]
		"bestia_ignora":
			if d.bestia_ignora <= 0.0:
				return ""
			return "El mordisco ignora un %s de la Defensa mágica de cada enemigo." % _pct(d.bestia_ignora)
		"bestia_verdadero":
			if d.bestia_verdadero <= 0.0:
				return ""
			return "Además, un %s del daño del mordisco es daño verdadero, que ninguna defensa reduce." % _pct(d.bestia_verdadero)
		"rugido_cargas", "rugido_prob":
			if d.rugido_cargas <= 0 or c != "rugido_cargas":
				return ""
			return ("Tiene un %s de probabilidad base de sumar %d cargas a la barra de Miedo de cada enemigo mordido; %s.") % [
				_pct(d.rugido_prob), d.rugido_cargas, _TC.si_llena(StatusEffects.Id.MIEDO, "este hechizo el que")]
		"engendros":
			if d.engendros <= 0:
				return ""
			return _engendros(d, _TD.total(d, 1.0 / float(d.engendros)))
		"olfato":
			if not d.olfato:
				return ""
			return "Los mordiscos van primero al enemigo de dentro que tenga menos vida."
		"hambre":
			if not d.hambre:
				return ""
			return "Si un enemigo de dentro muere, al acabar los mordiscos sale de él otro engendro que muerde a un enemigo de dentro. " \
				+ "Si ese también muere, sale otro."
		"manada", "manada_tope":
			if d.manada <= 0.0 or c != "manada":
				return ""
			return ("El daño de cada mordisco a un enemigo aumenta en un %s por cada mordisco que ya haya recibido en este " \
				+ "lanzamiento. Hasta un máximo de un %s.") % [_pct(d.manada), _pct(d.manada_tope)]
		"roe_prob", "roe_turnos":
			if d.roe_prob <= 0.0 or c != "roe_prob":
				return ""
			return "Tiene un %s de probabilidad base de causar Roído durante %d turnos a cada enemigo mordido." % [
				_pct(d.roe_prob), d.roe_turnos]
	return ""
