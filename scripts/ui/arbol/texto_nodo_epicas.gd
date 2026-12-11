# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS EPICAS (11/12): Mar de brasas (los campos de campos_epicas.gd). Lo llama
# texto_nodo_raras.frase al final. Sin class_name: se usa por preload. Los numeros salen de la ficha (nada escrito a mano).
# ============================================================
extends RefCounted


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"geiser":
			if d.geiser <= 0.0:
				return ""
			return "Al enemigo más cercano de dentro le sale además un géiser: su golpe hace un %s más." % _pct(d.geiser)
		"ceniza":
			if d.ceniza <= 0.0:
				return ""
			return "Un %s de dejar Cegado a cada enemigo que pilla." % _pct(d.ceniza)
		"sin_pisar":
			if not d.sin_pisar:
				return ""
			return "Los enemigos que pilla no pueden esquivar ningún golpe hasta que les llegue su turno."
		"segunda_ola":
			if d.segunda_ola <= 0.0:
				return ""
			return "Al empezar tu turno siguiente, la lava vuelve a romper en la misma franja con un %s del daño." % _pct(d.segunda_ola)
		"remate":
			if d.remate <= 0.0:
				return ""
			return "Un %s más de daño a los enemigos que estén por debajo del 30 %% de su vida." % _pct(d.remate)
		"carga_aturde":
			if d.carga_aturde <= 0:
				return ""
			return "Cada lanza que entra mete %d carga%s de Aturdido en su barra." % [d.carga_aturde, "" if d.carga_aturde == 1 else "s"]
		"pararrayos":
			if d.pararrayos <= 0.0:
				return ""
			return "Las lanzas de después de la primera hacen un %s más al que esté Electrizado." % _pct(d.pararrayos)
		"lanza_clavada":
			if d.lanza_clavada <= 0.0:
				return ""
			return "La última lanza se queda clavada: al empezar su turno, suelta chispas a los que tenga pegados (un %s del daño de una lanza)." % _pct(d.lanza_clavada)
		"trueno_final":
			if d.trueno_final <= 0.0:
				return ""
			return "Si todas las lanzas aciertan al mismo, cae un trueno a su alrededor: un %s del daño de una lanza a todos los que pille." % _pct(d.trueno_final)
		"lanza_cielo":
			if not d.lanza_cielo:
				return ""
			return "Las lanzas caen DEL CIELO sobre el enemigo que elijas, a cualquier distancia: no las tapa nadie."
		# --- ESTALLIDO SOLAR ---
		"corazon_sol":
			if d.corazon_sol <= 0.0:
				return ""
			return "El enemigo más cercano al centro se lleva además un segundo golpe con el %s del suyo." % _pct(d.corazon_sol)
		"amanecer_lleno":
			if d.amanecer_lleno <= 0.0:
				return ""
			return "Si pilla a 3 enemigos o más, hace un %s más a todos." % _pct(d.amanecer_lleno)
		"contra_oscuridad":
			if d.contra_oscuridad <= 0.0:
				return ""
			return "Un %s más de daño a los enemigos de oscuridad." % _pct(d.contra_oscuridad)
		"sol_turnos":
			if d.sol_turnos <= 0:
				return ""
			return "El sol se queda en el cielo %d turnos: al empezar cada turno tuyo vuelve a estallar con el %s del daño sobre los de dentro, y tus aliados que empiezan su turno dentro se curan un %s de su vida." % [
				d.sol_turnos, _pct(d.sol_golpe), _pct(d.sol_cura)]
		"sol_limpia":
			if not d.sol_limpia:
				return ""
			return "La cura del sol sube al %s de su vida y además les quita un estado malo." % _pct(d.sol_cura)
		"quemadura_solar":
			if not d.quemadura_solar:
				return ""
			return "Cada turno que un enemigo pasa dentro del sol gana una carga de Quemadura solar: un 8 % más de daño de luz por carga, no puede ponerse en Sigilo y le quema cada turno más con las cargas. Cuando el sol se va, se queda Lento 1 turno."
		"sol_crece":
			if not d.sol_crece:
				return ""
			return "Cada estallido del sol del cielo pega más que el anterior: ×1, ×1,3 y ×1,6."
		"luna_mediodia":
			if not d.luna_mediodia:
				return ""
			return "Con tu sol arriba, el hechizo pasa a ser la LUNA DE MEDIODÍA (oscuridad, 2 frases): tu luna llena se queda 3 turnos. Sola, al empezar tu turno, golpe de noche (30 % de oscuridad) a los enemigos de dentro y tus aliados de dentro esquivan más. Con el sol: ECLIPSE, 30 % de luz y 30 % de oscuridad a los enemigos, y tus aliados de dentro se curan y esquivan más."
		# --- LOS MANTOS (nodos_mantos.gd)
		"manto_contra":
			if d.manto_contra <= 0.0:
				return ""
			return "Al que le pega cuerpo a cuerpo, el portador le devuelve un %s de ese golpe como daño de %s y una carga de %s (una vez por acción enemiga)." % [
				_pct(d.manto_contra), Elementos.nombre(d.elemento), preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._estado(d)]
		"manto_aura", "manto_aura_radio":
			if d.manto_aura <= 0.0:
				return ""
			return "Al empezar su turno, cada enemigo a %s del portador recibe un %s de su Ataque como daño de %s%s." % [
				preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._dist(d.manto_aura_radio), _pct(d.manto_aura), Elementos.nombre(d.elemento),
				{Elementos.Elemento.FUEGO: " y se quema", Elementos.Elemento.AGUA: " y se moja",
				 Elementos.Elemento.RAYO: ", y una chispa a la mitad salta al de al lado"}.get(d.elemento, "")]
		"manto_piel":
			if d.manto_piel <= 0.0:
				return ""
			return "El daño de %s que le entra al portador se queda en un %s (−%s)." % [Elementos.nombre(d.elemento),
				_pct(d.manto_piel), _pct(1.0 - d.manto_piel)]
		"manto_hoguera":
			if not d.manto_hoguera:
				return ""
			return "No se pueden quemar, y si alguien intenta quemarlos ganan Hoguera: +10 % de Ataque 2 turnos."
		"manto_escudo":
			if d.manto_escudo <= 0.0:
				return ""
			return "Al ponérselo, un escudo de %s del %s de su vida máxima: el daño de %s solo lo gasta a la mitad, y al que lo rompe le pone %s. Dura hasta que se rompe o acaba la pelea." % [
				Elementos.nombre(d.elemento), _pct(d.manto_escudo), Elementos.nombre(d.elemento), preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._estado(d)]
		"imbue_spd_mult":
			return "Mientras lo llevan, Velocidad +%s." % _pct(d.imbue_spd_mult - 1.0)
	return ""
