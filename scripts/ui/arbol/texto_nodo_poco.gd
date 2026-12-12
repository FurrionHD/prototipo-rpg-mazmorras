# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS POCO COMUNES (10/12): Andanada, Pulso arcano, Rayo y Torrente (los campos
# de campos_poco_comunes.gd y los de siempre que ningun nodo habia cambiado). Lo llama texto_nodo_magia.frase al final.
# Sin class_name: se usa por preload. Los numeros salen de la ficha (nada escrito a mano).
# ============================================================
extends RefCounted

const _TRaras = preload("res://scripts/ui/arbol/texto_nodo_raras.gd")


# (los ayudantes de texto_nodo_magia, copiados: precargarlo desde aqui seria un ciclo)
static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func _dist(px: float) -> String:
	return AbilityData.casillas_txt(px)


static func _estado(id: int) -> String:
	return String(StatusEffects.def(id).get("nombre", "?"))


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"dano_objetivo":
			if d.dispersa:
				return "El más cercano a donde cae cada bola: %s → %s del daño de la bola." % [_pct(a.dano_objetivo), _pct(d.dano_objetivo)]
			return "Daño al enemigo elegido: %s → %s del daño del hechizo." % [_pct(a.dano_objetivo), _pct(d.dano_objetivo)]
		"reventon":
			return "Radio en el que revienta cada bola: %s → %s." % [_dist(a.reventon if a.reventon > 0.0 else MagiaAire.R_REVIENTA),
				_dist(d.reventon)]
		"quita_contra":
			if not d.quita_contra or d.contra_estado < 0:
				return ""
			return "Además, les quita el %s." % _estado(d.contra_estado)
		"rezagadas":
			if d.rezagadas <= 0:
				return ""
			return "%d de las bolas no cae ahora: cae al empezar el siguiente turno del lanzador, sobre donde esté entonces el enemigo elegido." % d.rezagadas
		"suelo_turnos", "suelo_estado", "suelo_prob", "suelo_dano":
			if d.suelo_turnos <= 0:
				return ""
			var que: Array = []
			if d.suelo_dano > 0.0:
				que.append("un %s del daño" % _pct(d.suelo_dano))
			if d.suelo_estado >= 0:
				que.append(("%s" % _estado(d.suelo_estado)) if d.suelo_prob >= 1.0
					else "un %s de probabilidad de %s" % [_pct(d.suelo_prob), _estado(d.suelo_estado)])
			return "Donde cae, el suelo se queda %d turno%s: al enemigo que empiece su turno dentro, %s." % [
				d.suelo_turnos, "" if d.suelo_turnos == 1 else "s", " y ".join(que)]
		"orbes":
			if d.orbes == 1:
				return ""   # (12/12) ya lo dice «Golpes: 2 → 1»
			if d.orbes > 2:
				return "Salen %d orbes en la hélice." % d.orbes
			return ""
		"helice_carril":
			if d.helice_carril <= 0.0:
				return ""
			return "Cada orbe va por su carril (a %s de la línea) y da al primero del suyo: si son dos enemigos distintos, la mitad a cada uno." % _dist(d.helice_carril)
		"eco":
			return "Cada impacto a un enemigo al que ya le ha dado otro orbe de este lanzamiento le inflige un %s más de daño." % _pct(d.eco)
		"grieta", "grieta_turnos":
			if d.grieta <= 0.0:
				return ""
			return "Al que golpea, la defensa mágica le baja un %s durante %d turnos suyos, contra los hechizos de todos los aliados." % [
				_pct(d.grieta), d.grieta_turnos]
		"contra_grande":
			return "A jefes y mutantes les inflige un %s más de daño." % _pct(d.contra_grande)
		"silencio_prob":
			return "Un %s de probabilidad base de causar %s: el enemigo no puede lanzar magias durante 1 turno." % [_pct(d.silencio_prob), _estado(StatusEffects.Id.SILENCIO)]
		"cielo_partido":
			if not d.cielo_partido:
				return ""
			return "En el primer salto la cadena se parte en dos y sigue por los dos lados: %d saltos en total (antes %d)." % [d.rebotes_n(), a.rebotes_n()]
		"salpicon_radio":
			return "Al caer salpica a los que estén a %s de su cuerpo (antes a %s)." % [_dist(d.salpicon_radio),
				_dist(a.salpicon_radio if a.salpicon_radio > 0.0 else 45.0)]
		"cadena_mojado":
			return "Entre mojados, el salto llega hasta %s." % _dist(d.cadena_mojado)
		"trueno_aturde":
			return "Un %s de probabilidad base de que el trueno sume %d cargas a la barra de %s del primero (con la barra llena, queda %s)." % [
				_pct(d.trueno_aturde), Combatant.CARGAS_POR_CONTROL, _estado(StatusEffects.Id.ATURDIDO), _estado(StatusEffects.Id.ATURDIDO)]
		"espera":
			if not d.espera:
				return ""
			return "Si cae donde no hay nadie, no se pierde: cae al empezar el siguiente turno del lanzador sobre el enemigo que esté allí."
		"derriba":
			return "A cada enemigo alcanzado le suma %d carga%s a la barra de %s (con la barra llena, queda %s)." % [d.derriba,
				"" if d.derriba == 1 else "s", _estado(StatusEffects.Id.DERRIBADO), _estado(StatusEffects.Id.DERRIBADO)]
		"te_lleva":
			return "Tras lanzarla, el lanzador avanza %s con la ola, hacia donde va." % _dist(d.te_lleva)
		"resaca":
			return "Cuando acaba el empujón, la ola vuelve y arrastra %s hacia el lanzador a los que empujó." % _dist(d.resaca)
	return _TRaras.frase(c, a, d)   # (10/12) los de las raras, en el suyo
