# ============================================================
# LO QUE CAMBIA UN NODO DEL ARBOL DE UNA MAGIA, con los numeros REALES (05/12): la magia montada SIN el nodo contra la
# misma CON el (las monta arbol_mejoras_ui.texto_cambios). Las frases dicen siempre de que es cada % (memoria
# porcentaje-siempre-dice-de-que). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TPulso = preload("res://scripts/ui/arbol/texto_nodo_pulso.gd")
const _TPoco = preload("res://scripts/ui/arbol/texto_nodo_poco.gd")   # (10/12) los de las poco comunes
const _THeraldo = preload("res://scripts/ui/arbol/texto_heraldo.gd")
const _CAMPOS_PROPIOS := ["dano_base", "coste_mana", "potencia", "potencia_coste", "cura_pct"]
const _TD = preload("res://scripts/ui/arbol/dano_en_stat.gd")   # (12/12) el daño en % del Ataque magico


static func texto(base: SpellData, antes: SpellData, despues: SpellData, n: Resource) -> Array:
	var out: Array = []
	var ref: float = maxf(base.dano_base, 0.001)
	if not is_equal_approx(antes.dano_base, despues.dano_base):
		out.append("%s: %s → %s respecto a la magia sin mejoras." % ["Parte mágica de la cura" if base.tipo == SpellData.TipoEfecto.CURACION else "Daño del hechizo", _pct(antes.dano_base / ref), _pct(despues.dano_base / ref)])
	if not is_equal_approx(antes.cura_pct, despues.cura_pct):   # (06/12) el nodo y los +2 % de su nivel (formula_cura.gd)
		out.append(frase("cura_pct", antes, despues))
	if antes.coste_mana != despues.coste_mana:
		out.append("Maná que cuesta: %d → %d." % [antes.coste_mana, despues.coste_mana])
	for c in (n.cambios as Dictionary):
		if _CAMPOS_PROPIOS.has(String(c)):
			continue
		if despues.lanza_cielo and String(c).begins_with("forma"):   # (12/12) la Lanza del cielo ya lo dice todo en su frase
			continue
		var f: String = frase(String(c), antes, despues)
		if f != "" and not out.has(f):
			out.append(f)
	return out


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func _dist(px: float) -> String:
	return AbilityData.casillas_txt(px)


static func _estado(id: int) -> String:
	return String(StatusEffects.def(id).get("nombre", "?"))


static func _estado_propio(s: SpellData) -> String:
	return _estado(int(s.efectos[0].estado)) if not s.efectos.is_empty() and s.efectos[0] != null else "su estado"


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	if d.heraldo:   # (13/12) Heraldo del Vacío
		var h: String = _THeraldo.frase(c, a, d)
		if h != _THeraldo.SIGUE:
			return h
	match c:
		# --- la forma ---
		"forma_radio":
			if d.forma_a_aliados:   # (06/12) la Luz restauradora: el circulo que sale de ti
				return "Radio del círculo alrededor del lanzador: %s → %s." % [_dist(a.forma_radio), _dist(d.forma_radio)]
			if d.dispersa and d.forma_salpicon <= 0.0:   # (10/12) la Andanada: el circulo donde caen las bolas (lo lejos que apuntas es forma_rango)
				return "Círculo donde caen las bolas: %s → %s." % [_dist(a.forma_radio), _dist(d.forma_radio)]
			if int(d.forma) == 1:   # (12/12) en un circulo es su RADIO, no lo lejos que llega (eso es forma_rango)
				return "Radio del círculo: %s → %s." % [_dist(a.forma_radio), _dist(d.forma_radio)]
			return "Alcance: %s → %s." % [_dist(a.forma_radio), _dist(d.forma_radio)]
		"forma_apertura":
			return "Ángulo del cono: %d° → %d°." % [roundi(a.forma_apertura), roundi(d.forma_apertura)]
		"forma_ancho":
			return "Ancho: %s → %s." % [_dist(a.forma_ancho), _dist(d.forma_ancho)]
		"forma_escalas":
			var nombres: Array = ["el centro", "los de al lado", "los bordes"]
			var partes: Array = []
			for i in mini(a.forma_escalas.size(), d.forma_escalas.size()):
				if not is_equal_approx(a.forma_escalas[i], d.forma_escalas[i]):
					partes.append("%s: %s → %s" % [nombres[mini(i, 2)], a._pct_am(float(a.forma_escalas[i])), d._pct_am(float(d.forma_escalas[i]))])
			return ("Daño en %s, del Ataque mágico del lanzador." % ", ".join(partes)) if not partes.is_empty() else ""
		"forma_cadena":
			if d.rebote_a_otro:
				return ""   # (06/12) el Rebote del Pulso lo dice todo en una (texto_nodo_pulso)
			return "Distancia de cada salto de la cadena: %s → %s." % [_dist(a.forma_cadena), _dist(d.forma_cadena)]
		"hits":
			if d.dispersa and d.forma_salpicon <= 0.0:   # (10/12) la Andanada: sus golpes son bolas
				return "Bolas que caen: %d → %d." % [a.golpes(), d.golpes()]
			return "Golpes: %d → %d." % [a.golpes(), d.golpes()]
		"frases":
			return "Frases que recitar: %d → %d." % [a.longitud(), d.longitud()]
		# --- comunes ---
		"doble_prob":
			return "Tiene un %s de probabilidad de lanzarse dos veces; la segunda no gasta maná." % _pct(d.doble_prob)
		"prob_estado":
			var p0: float = float(a.efectos[0].prob) if a.prob_estado < 0.0 and not a.efectos.is_empty() else a.prob_estado
			return "Probabilidad de %s en cada enemigo que golpea: %s → %s." % [_estado_propio(d), _pct(p0), _pct(d.prob_estado)]
		"contra_estado", "contra_estado_mult":
			if d.contra_estado < 0 or d.contra_estado_mult <= 0.0:
				return ""
			return "Contra los que ya tengan %s, el daño que inflige aumenta en un %s." % [_estado(d.contra_estado), _pct(d.contra_estado_mult)]
		# --- la cadena ---
		"dano_rebote":
			if d.rebote_a_otro:
				return ""
			return "Daño de cada rebote: %s → %s del Ataque mágico del lanzador." % [a._pct_am(a.dano_rebote), d._pct_am(d.dano_rebote)]
		"ensanarse":
			return "Los rebotes ya no saltan a otros: todos vuelven a caerle al primero." if d.ensanarse else ""
		"vuelta_primero":
			return "Al acabar la cadena, %d rebote más le cae al primero." % d.vuelta_primero
		"rebote_estados":
			return ("Los rebotes también pueden dejar %s." % _estado_propio(d)) if d.rebote_estados else ""
		"rebotes_nuevos":
			return "Rebotes de más, solo hacia enemigos a los que la cadena aún no haya alcanzado: +%d." % d.rebotes_nuevos
		"cadena_crece":
			return "El daño que recibe cada enemigo nuevo que toca la cadena aumenta en un %s respecto al anterior. Los repetidos no suben." % _pct(d.cadena_crece)
		"busca_cargado":
			return "La cadena salta antes a un enemigo con %s al que aún no haya alcanzado, hasta a %s." % [_estado(StatusEffects.Id.RAYO), _dist(d.busca_cargado)]
		"espasmo":
			return ("Cada golpe a un enemigo con %s suma %d carga a su barra de Aturdido; " % [_estado(StatusEffects.Id.RAYO), d.espasmo]) + load("res://scripts/items/texto_control.gd").si_llena(StatusEffects.Id.ATURDIDO) + "."
		"electrizado_mult":
			var m0: float = float(StatusEffects.def(StatusEffects.Id.RAYO).get("stun_prob_mult", 1.5))
			return "El %s que deja baja su resistencia al control: %s → %s menos." % [_estado(StatusEffects.Id.RAYO),
				_pct(1.0 - 1.0 / m0), _pct(1.0 - 1.0 / d.electrizado_mult)]
		"a_tierra_prob", "a_tierra_radio":
			if d.a_tierra_prob <= 0.0:
				return ""
			return "El último golpe de la cadena tiene un %s de probabilidad de dejar %s a los enemigos que estén a %s o menos." % [
				_pct(d.a_tierra_prob), _estado(StatusEffects.Id.RAYO), _dist(d.a_tierra_radio)]
		# --- el fuego ---
		"racha_quemados", "racha_tope":
			if d.racha_quemados <= 0.0:
				return ""
			return "El daño que inflige aumenta en un %s por cada enemigo con %s dentro al lanzarla. Hasta un máximo de un %s." % [_pct(d.racha_quemados),
				_estado(StatusEffects.Id.QUEMADURA), _pct(d.racha_tope)]
		"mana_por_quemado":
			return "El lanzador recupera 1 de maná por cada enemigo que quede con %s, hasta un máximo de %d." % [_estado(StatusEffects.Id.QUEMADURA), d.mana_por_quemado]
		"suelo_arde", "suelo_arde_prob":
			if d.suelo_arde <= 0.0:
				return ""
			return "El suelo que toca arde durante 1 turno: quien empiece su turno dentro recibe %s y tiene un %s de probabilidad de %s." % [
				_TD.plano(d, d.suelo_arde), _pct(d.suelo_arde_prob), _estado(StatusEffects.Id.QUEMADURA)]
		# --- el agua ---
		"junta_linea":
			return "Arrastra a los que golpea hacia el centro de la ola, hasta dejarlos a %s de él." % _dist(d.junta_linea)
		"barrida", "barrida_congela":
			if d.barrida <= 0.0:
				return ""
			return "Tras la ola, un viento de hielo por la misma línea inflige a cada uno %s, y a los que tengan %s les suma %d cargas a la barra de %s." % [
				_TD.total(d, d.barrida, Elementos.Elemento.HIELO), _estado(StatusEffects.Id.MOJADO), d.barrida_congela, _estado(StatusEffects.Id.CONGELADO)]
		"escarcha_prob":
			return "A los que golpee y no queden con %s, un %s de probabilidad de %s." % [_estado(StatusEffects.Id.MOJADO),
				_pct(d.escarcha_prob), _estado(StatusEffects.Id.CONGELACION)]
		"frases_nodo":
			return ""
		# --- la luz que cura ---
		"cura_pct":
			return "Cura: %s → %s de la vida máxima del que la recibe (más la parte mágica)." % [_pct(a.cura_pct), _pct(d.cura_pct)]
		"forma_rango":
			return "Distancia a la que llega: %s → %s." % [_dist(a.forma_rango), _dist(d.forma_rango)]
		"cura_propia":
			return "Si el lanzador se cura a sí mismo, la cura aumenta en un %s." % _pct(d.cura_propia)
		"cura_salto", "cura_salto_dist":
			if d.cura_salto <= 0.0:
				return ""
			return "Después salta al aliado más herido que esté a %s o menos del curado, con un %s de la cura." % [
				_dist(d.cura_salto_dist), _pct(d.cura_salto)]
		"cura_inmediata", "cura_regen_turnos", "cura_regen_pct":
			if d.cura_regen_turnos <= 0:
				return ("Al instante cura un %s de la cura normal." % _pct(d.cura_inmediata)) if d.cura_queda_turnos > 0 and d.cura_inmediata < 1.0 else ""
			return "Al instante cura un %s de la cura normal; luego, un %s cada turno durante %d turnos (en total, un %s)." % [
				_pct(d.cura_inmediata), _pct(d.cura_regen_pct), d.cura_regen_turnos,
				_pct(d.cura_inmediata + d.cura_regen_pct * d.cura_regen_turnos)]
		"cura_limite", "cura_limite_vida", "cura_limite_turnos":
			if d.cura_limite <= 0.0:
				return ""
			if d.cura_regen_turnos <= 0 and d.cura_limite_turnos > 0:   # (06/12) Amparo: sin regeneracion
				return "A los que tenían menos de un %s de su vida máxima, además les otorga %s durante %d turnos." % [
					_pct(d.cura_limite_vida), _estado(StatusEffects.Id.BALUARTE), d.cura_limite_turnos]
			return "Si el curado tenía menos de un %s de su vida máxima, además le otorga %s mientras dura la regeneración." % [
				_pct(d.cura_limite_vida), _estado(StatusEffects.Id.BALUARTE)]
		"cura_quita_males":
			return "Quita %d estado negativo (Veneno, Quemadura, Lento…)." % d.cura_quita_males
		"cura_fortaleza":
			var f: Dictionary = StatusEffects.def(StatusEffects.Id.FORTALEZA)
			return "Además otorga %s durante %d turnos." % [_estado(StatusEffects.Id.FORTALEZA), d.cura_fortaleza]
		"cura_amenaza":
			return "Al curar, el lanzador genera un %s de la amenaza normal." % _pct(d.cura_amenaza)
		# --- la Luz restauradora (06/12) ---
		"cura_reparto_herido":
			return "El reparto no es a partes iguales: a cada uno le toca más cuanta menos vida tenga (el que está a la mitad, un %s más de peso que el que está lleno). Lo que cura en total, igual." % _pct(d.cura_reparto_herido * 0.5)
		"cura_mult_nodo":
			return "La cura pasa a ser un %s de la normal." % _pct(d.cura_mult_nodo)
		"cura_queda_turnos", "cura_queda_pct":
			if d.cura_queda_turnos <= 0:
				return ""
			return "El círculo se queda en el suelo %d turnos: a los aliados que empiecen su turno dentro les cura otro %s de lo que les curó (en total, hasta un %s)." % [
				d.cura_queda_turnos, _pct(d.cura_queda_pct), _pct(d.cura_inmediata + d.cura_queda_pct * d.cura_queda_turnos)]
		"cura_escudo_tope":
			return "Lo que sobra de la cura (al que ya tiene la vida llena) se queda como escudo, hasta un %s de su vida máxima. Dura hasta que se gaste, también fuera de combate." % _pct(d.cura_escudo_tope)
		"ciega_prob":
			return "A los enemigos que estén dentro del círculo, un %s de probabilidad de %s." % [_pct(d.ciega_prob), _estado(StatusEffects.Id.CEGUERA)]
	var t_p: String = _TPulso.frase(c, a, d)   # (06/12) los del Pulso menor, en su archivo
	return t_p if t_p != "" else _TPoco.frase(c, a, d)   # (10/12) y los de las poco comunes, en el suyo
