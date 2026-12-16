# ============================================================
# LO QUE DICE LA FICHA DE LOS NODOS DE LAS MAGIAS EPICAS (11/12): Mar de brasas (los campos de campos_epicas.gd). Lo llama
# texto_nodo_raras.frase al final. Sin class_name: se usa por preload. Los numeros salen de la ficha (nada escrito a mano).
# ============================================================
extends RefCounted


const _TRaras = preload("res://scripts/ui/arbol/texto_nodo_raras.gd")
const _TEst = preload("res://scripts/ui/magia/nodos_estallido.gd")
const _TTormenta = preload("res://scripts/ui/arbol/texto_tormenta.gd")   # (13/12)
const _TD = preload("res://scripts/ui/arbol/dano_en_stat.gd")   # (12/12) el daño en % del Ataque magico


static func _pct(f: float) -> String:
	return "%d %%" % roundi(f * 100.0)


static func frase(c: String, a: SpellData, d: SpellData) -> String:
	match c:
		"geiser":
			if d.geiser <= 0.0:
				return ""
			return "Bajo el enemigo de dentro más cercano sale además un géiser: el daño que recibe aumenta en un %s." % _pct(d.geiser)
		"ceniza":
			if d.ceniza <= 0.0:
				return ""
			return "Un %s de probabilidad base de causar Ceguera a cada enemigo alcanzado." % _pct(d.ceniza)
		"sin_pisar":
			if not d.sin_pisar:
				return ""
			return "Los enemigos alcanzados no pueden esquivar ningún golpe hasta que empiece su turno."
		"segunda_ola":
			if d.segunda_ola <= 0.0:
				return ""
			return "Al empezar el siguiente turno del lanzador, la lava vuelve a romper en la misma franja e inflige %s." % _TD.total(d, d.segunda_ola)
		"remate":
			if d.remate <= 0.0:
				return ""
			return "Contra los enemigos que estén por debajo del 30 %% de su vida máxima, el daño que inflige aumenta en un %s." % _pct(d.remate)
		"carga_aturde":
			if d.carga_aturde <= 0:
				return ""
			return "Cada lanza que acierta suma %d carga%s a la barra de Aturdido del enemigo." % [d.carga_aturde, "" if d.carga_aturde == 1 else "s"]
		"pararrayos":
			if d.pararrayos <= 0.0:
				return ""
			return "El daño que las lanzas de después de la primera infligen al enemigo con Electrizado aumenta en un %s." % _pct(d.pararrayos)
		"lanza_clavada":
			if d.lanza_clavada <= 0.0:
				return ""
			return "La última lanza se queda clavada: al empezar el turno del enemigo, suelta chispas a los que tenga al lado, que reciben %s." % _TD.golpe(d, d.lanza_clavada)
		"trueno_final":
			if d.trueno_final <= 0.0:
				return ""
			return "Si todas las lanzas aciertan al mismo enemigo, cae un trueno a su alrededor que inflige %s a todos los enemigos que alcance." % _TD.golpe(d, d.trueno_final)
		"lanza_cielo":
			if not d.lanza_cielo:
				return ""
			return "Las lanzas caen del cielo sobre el enemigo elegido, a cualquier distancia, y nada las bloquea."
		# --- ESTALLIDO SOLAR ---
		"corazon_sol":
			if d.corazon_sol <= 0.0:
				return ""
			return "El enemigo más cercano al centro recibe además un segundo golpe con el %s del daño del primero." % _pct(d.corazon_sol)
		"amanecer_lleno":
			if d.amanecer_lleno <= 0.0:
				return ""
			return "Si alcanza a 3 enemigos o más, el daño que inflige a todos ellos aumenta en un %s." % _pct(d.amanecer_lleno)
		"contra_oscuridad":
			if d.contra_oscuridad <= 0.0:
				return ""
			return "El daño que inflige a los enemigos de Oscuridad aumenta en un %s." % _pct(d.contra_oscuridad)
		"sol_turnos":
			if d.sol_turnos <= 0:
				return ""
			return "El sol se queda en el cielo durante %d turnos: al empezar cada turno del lanzador vuelve a estallar sobre los enemigos de dentro e inflige %s, y los aliados que empiezan su turno dentro se curan un %s de su vida máxima." % [
				d.sol_turnos, _TD.plano(d, d.sol_golpe, Elementos.Elemento.LUZ), _pct(d.sol_cura)]
		"sol_limpia":
			if not d.sol_limpia:
				return ""
			return "La cura del sol sube al %s de la vida máxima y además quita 1 estado negativo." % _pct(d.sol_cura)
		"quemadura_solar":
			if not d.quemadura_solar:
				return ""
			return "Cada turno que un enemigo pasa dentro del sol gana 1 acumulación de Quemadura solar. Por cada acumulación, recibe un %s más de Daño de Luz y, al empezar su turno, recibe %s. Mientras la tenga, no puede estar en Sigilo. Cuando el sol se va, queda Lento durante 1 turno." % [
				_pct(_TEst.QUEMA_CARGA), _TD.plano(d, _TEst.QUEMA_POR_TURNO, Elementos.Elemento.LUZ)]
		"sol_crece":
			if not d.sol_crece:
				return ""
			return "Cada estallido del sol del cielo inflige más daño que el anterior: ×%s." % ", ×".join(_TEst.CRECE.map(func(x): return _num(x)))
		"luna_mediodia":
			if not d.luna_mediodia:
				return ""
			return "Mientras el sol del lanzador está en el cielo, el hechizo pasa a ser Luna de mediodía (Oscuridad, 2 frases): una luna llena se queda durante %d turnos. Al empezar el turno del lanzador, los enemigos de dentro reciben %s, y los aliados de dentro tienen un %s más de esquiva. Si el sol sigue arriba, hay eclipse: los enemigos reciben además %s y los aliados de dentro también se curan." % [
				_TEst.TURNOS_LUNA, _TD.plano(d, _TEst.LUNA_GOLPE, Elementos.Elemento.OSCURIDAD), _pct(_TEst.COBIJO), _TD.plano(d, _TEst.ECLIPSE_LUZ, Elementos.Elemento.LUZ)]
		# --- LOS MANTOS (nodos_mantos.gd)
		"manto_contra":
			if d.manto_contra <= 0.0:
				return ""
			return "Al enemigo que le ataca cuerpo a cuerpo, el portador le devuelve un %s del daño de ese golpe como Daño de %s y le causa %s. Se activa 1 vez por acción enemiga." % [
				_pct(d.manto_contra), Elementos.nombre(d.elemento), preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._estado(d)]
		"manto_aura", "manto_aura_radio":
			if d.manto_aura <= 0.0:
				return ""
			return "Al empezar su turno, cada enemigo a %s o menos del portador recibe un %s del Ataque físico del portador como Daño de %s%s." % [
				preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._dist(d.manto_aura_radio), _pct(d.manto_aura), Elementos.nombre(d.elemento),
				{Elementos.Elemento.FUEGO: " y queda con Quemadura", Elementos.Elemento.AGUA: " y queda con Mojado",
				 Elementos.Elemento.RAYO: ", y una chispa con la mitad de ese daño salta a otro enemigo cercano"}.get(d.elemento, "")]
		"manto_piel":
			if d.manto_piel <= 0.0:
				return ""
			return "El portador recibe un %s menos de Daño de %s." % [_pct(1.0 - d.manto_piel), Elementos.nombre(d.elemento)]
		"manto_hoguera":
			if not d.manto_hoguera:
				return ""
			var h: Dictionary = StatusEffects.def(StatusEffects.Id.HOGUERA)
			return "Los portadores no pueden tener Quemadura, y si alguien intenta causársela, ganan Hoguera (Ataque físico +%s) durante %d turnos." % [
				_pct(float(h.get("atk_mult", 1.1)) - 1.0), int(h.get("turns", 2))]
		"manto_escudo":
			if d.manto_escudo <= 0.0:
				return ""
			return "Al ponérselo, el portador recibe un escudo de %s del %s de su vida máxima. El Daño de %s solo gasta la mitad del escudo, y el enemigo que lo rompe queda con %s. Dura hasta que se rompe o acaba el combate." % [
				Elementos.nombre(d.elemento), _pct(d.manto_escudo), Elementos.nombre(d.elemento), preload("res://scripts/ui/arbol/texto_nodo_raras.gd")._estado(d)]
		"manto_faro":
			if d.manto_faro <= 0.0:
				return ""
			return "Mientras lo lleva, los enemigos prefieren atacar al portador (genera ×%s de amenaza) y el portador recibe un %s menos de daño." % [
				_num(preload("res://scripts/ui/magia/nodos_mantos.gd").FARO_AMENAZA), _pct(d.manto_faro)]
		"manto_renace":
			if d.manto_renace <= 0.0:
				return ""
			return "Si el portador cae mientras lo lleva, se levanta con el %s de su vida máxima y el manto se gasta. Se activa 1 vez." % _pct(d.manto_renace)
		"manto_terror":   # (12/12, Manto umbrio)
			if d.manto_terror <= 0.0:
				return ""
			return "Al enemigo al que el portador le devuelve el golpe, un %s de probabilidad base de sumarle 1 carga a su barra de Miedo." % _pct(d.manto_terror)
		"manto_acecho":
			if d.manto_acecho <= 0.0:
				return ""
			return "Al ponérselo, el portador entra en Sigilo. Mientras lo lleva, los enemigos le eligen menos como objetivo (genera un %s de su amenaza)." % _pct(d.manto_acecho)
		"manto_pacto":
			if d.manto_pacto <= 0:
				return ""
			return "Si el portador cae mientras lo lleva, se queda con 1 de vida durante sus %d turnos siguientes y sigue luchando; en ese tiempo, ningún golpe le baja de 1. Si le curan antes de que acaben, se salva; si no, cae. El manto se gasta. Se activa 1 vez." % d.manto_pacto
		"imbue_spd_mult":
			return "Mientras lo llevan, Velocidad +%s." % _pct(d.imbue_spd_mult - 1.0)
		# --- LA VORAGINE DE SOMBRA (nodos_voragine.gd)
		"forma_caida":
			if d.forma_caida.size() < 2 or a.forma_caida.size() < 2:
				return ""
			return "Daño en el borde del círculo: %s → %s del Ataque mágico del lanzador (en el centro, un %s)." % [
				a._pct_am(float(a.forma_caida[1])), d._pct_am(float(d.forma_caida[1])), d._pct_am(float(d.forma_caida[0]))]
		"forma_atrae":
			return "Distancia a la que arrastra a los enemigos hacia el centro: %s → %s." % [_TRaras._dist(a.forma_atrae), _TRaras._dist(d.forma_atrae)]
		"vor_debil":
			if d.vor_debil <= 0.0:
				return ""
			return "Su Débil reduce el Ataque físico y el Ataque mágico en un %s." % _pct(d.vor_debil)
		"ni_el_nombre":
			if d.ni_el_nombre <= 0.0:
				return ""
			return "Si derrota a un enemigo de dentro, el radio del pozo crece %s y da otra vuelta (un golpe más, con su arrastre) a los que quedan." % _TRaras._dist(d.ni_el_nombre)
		"dos_pozos":
			if not d.dos_pozos:
				return ""
			return "Al lanzarlo se elige también dónde se abre un pozo de salida, a %s o menos del lanzador: los enemigos que sigan en pie tras los golpes salen por él." % _TRaras._dist(d.forma_rango)
		"pozo_turnos", "pozo_golpe":
			if d.pozo_turnos <= 0:
				return ""
			return "El pozo se queda abierto durante %d turnos: al empezar el turno del lanzador, arrastra a los enemigos de dentro, les inflige %s y, con Dos pozos, los saca por el de salida." % [d.pozo_turnos, _TD.golpe(d, d.pozo_golpe)]
		"escupe", "escupe_px":
			if d.escupe <= 0.0:
				return ""
			# (12/12, el jefe: "pon el numero en porcentaje del daño magico"): un golpe de mas (nodos_voragine.mult)
			return "Al cerrarse el pozo, inflige un golpe más de %s, y lanza a los que quedan %s hacia fuera (con Dos pozos, por el de salida)." % [
				_TD.golpe(d, d.escupe), _TRaras._dist(d.escupe_px)]
		"traga_escudos":
			if not d.traga_escudos:
				return ""
			return "Sus golpes gastan el doble de escudo: cada punto de daño quita 2 puntos de escudo."
		# --- EL SHOCK TERMICO FULMINANTE (nodos_shock.gd). «El shock»: el golpe de agua sobre la Quemadura (elements.gd).
		"vendaval", "supercelula", "agua_no_se_va", "trueno_mojado", "rayo_mayor", "elemento_mix":
			return _TTormenta.frase(c, a, d)   # (13/12) la Tormenta
		"devorar", "devorar_pct", "arrastra_derribo", "traga_mana", "traga_mana_tope", "bestia_ignora", "bestia_verdadero", \
				"rugido_cargas", "rugido_prob", "engendros", "olfato", "hambre", "manada", "manada_tope", "roe_prob", "roe_turnos":
			return load("res://scripts/ui/arbol/texto_fauces.gd").frase(c, a, d)   # (13/12) Fauces del Vacío
		"shock_mult":
			if d.shock_mult <= 0.0:
				return ""
			return "Cuando el golpe de Agua cae sobre un enemigo con Quemadura (el shock), el daño de ese golpe aumenta en un %s en vez de en un 50 %%." % _pct(d.shock_mult)
		"shock_vulnerable":
			if d.shock_vulnerable <= 0:
				return ""
			return "El enemigo que sufre el shock queda Vulnerable durante %d turnos." % d.shock_vulnerable
		"shock_congela":
			if d.shock_congela <= 0:
				return ""
			return ("Al enemigo que sufre el shock le suma %d cargas a la barra de Congelado; " % d.shock_congela) \
				+ load("res://scripts/items/texto_control.gd").si_llena(StatusEffects.Id.CONGELADO, "este shock el que") + "."
		"tercer_golpe":
			if d.tercer_golpe <= 0.0:
				return ""
			# nodos_shock._tercer_golpe: tercer_golpe de UN golpe, con la caida del centro al borde, de Hielo
			var g3: float = d.tercer_golpe / float(maxi(d.golpes(), 1))
			var cae3: Array = d.forma_caida if d.forma_caida.size() >= 2 else [d.dano_objetivo, d.dano_objetivo]
			return "Tras el golpe de Agua da un tercer golpe de Hielo que inflige %s. Al enemigo que ha sufrido el shock, el doble." % \
				load("res://scripts/ui/arbol/dano_en_stat.gd")._frase(d, float(cae3[0]) * g3, float(cae3[1]) * g3, Elementos.Elemento.HIELO)
		"cristal_turnos":
			if d.cristal_turnos <= 0:
				return ""
			return ("El enemigo que sufre el shock queda con Cristal hasta que empiece su turno." if d.cristal_turnos <= 1 else "El enemigo que sufre el shock queda con Cristal durante %d turnos." % d.cristal_turnos) + " No afecta a los jefes ni a los enemigos grandes."
	return ""


static func _num(f: float) -> String:
	return ("%.2f" % f).rstrip("0").rstrip(".").replace(".", ",")
