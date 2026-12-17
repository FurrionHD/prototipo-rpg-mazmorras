# ============================================================
# FUNCIONES DE ability_data.gd, capa 2 (03/12): solo llaman a funciones de esta capa o de las de debajo.
# ============================================================
extends "res://scripts/items/habilidad/funciones_1.gd"

# "media casilla", "1 casilla", "2,5 casillas" (redondeado a media casilla).
# LA FRASE DE UNA MEJORA (24/11, ficha del nodo del arbol): lo que cambia 'campo' de 'antes' a esta, para las mecanicas
# que no son un numero de la tabla del arbol (arbol_mejoras_ui.FILAS_ANTES_DESPUES). "" = no tiene frase propia.
func frase_mejora(campo: String, antes: AbilityData) -> String:
	if antes == null or not (campo in self) or get(campo) == antes.get(campo):
		return ""
	match campo:
		# ---- (03/12) EL ARCO Y LA BALLESTA ----
		"extra_lejos":
			return ("El daño que inflige aumenta según lo lejos que esté el enemigo, hasta en un %s al final de su alcance." % _pct_entero(extra_lejos)) if extra_lejos > 0.0 else ""
		"carga_pulso":
			return ("Si nadie golpea a quien la usa mientras la prepara, el daño que inflige aumenta en un %s." % _pct_entero(carga_pulso)) if carga_pulso > 0.0 else ""
		"sigilo_sin_cargar":
			return "Con Sigilo, sale sin prepararse." if sigilo_sin_cargar else ""
		"pared_enraiza":
			return ("Si el empujón lo estampa contra algo, queda Enraizado durante %s." % _turnos_txt(pared_enraiza)) if pared_enraiza > 0 else ""
		"senala":
			return ("Mientras la prepara, el primero de su línea queda Señalado: el daño que le infligen los aliados aumenta en un %s." % _pct_entero(senala)) if senala > 0.0 else ""
		"sigue_si_mata":
			return "Si derriba al primero, sigue con toda su fuerza hasta el siguiente de la línea." if sigue_si_mata else ""
		"lluvia_turnos":
			return ("Donde cae sigue lloviendo durante %s: a cada enemigo que empieza su turno dentro le cae otra flecha." % _turnos_txt(lluvia_turnos)) if lluvia_turnos > 0 else ""
		"zona_frena_turnos":
			return ("El suelo queda lleno de flechas durante %s: los enemigos que empiezan a andar dentro llegan un %s menos lejos." % [_turnos_txt(zona_frena_turnos), _pct_entero(1.0 - ZONA_FRENA)]) if zona_frena_turnos > 0 else ""
		"vista_critico":
			return ("Los que golpea quedan A la vista durante %s: los aliados suman un %d %% a su probabilidad de crítico contra ellos." % [_turnos_txt(int(StatusEffects.def(StatusEffects.Id.A_LA_VISTA).get("turns", 2))), roundi(vista_critico * 100.0)]) if vista_critico > 0.0 else ""
		"golpes_si_uno_mult":
			return ""   # (lo dice la de golpes_si_uno)
		"extra_por_clavada":
			return ("El daño que inflige aumenta en un %s por cada flecha que ya tuviera clavada. Hasta un máximo de %d flechas." % [_pct_entero(extra_por_clavada), _clavadas_max()]) if extra_por_clavada > 0.0 else ""
		"bonus_tras_tope":
			return ""   # (lo dice la de bonus_tras_primero)
		"pen_por_clavada":
			return ("Ignora un %s más de su Defensa física por cada flecha que tenga clavada. Hasta un máximo de %d flechas. No se las quita." % [_pct_entero(pen_por_clavada), _clavadas_max()]) if pen_por_clavada > 0.0 else ""
		"arranca_energia":
			return ("Le arranca todas las flechas clavadas: cada una devuelve a quien la usa un %s de su energía máxima. Hasta un máximo de un %s." % [_pct_entero(arranca_energia), _pct_entero(ARRANCA_ENERGIA_TOPE)]) if arranca_energia > 0.0 else ""
		"arranca_extra":
			return ("Le arranca todas las flechas clavadas: el daño que inflige aumenta en un %s por cada una." % _pct_entero(arranca_extra)) if arranca_extra > 0.0 else ""
		"presa_flechas", "presa_pct":
			if presa_flechas <= 0:
				return ""
			if antes.presa_flechas > 0 and campo == "presa_flechas":
				return "Flechas que suelta a su Presa: %d → %d." % [antes.presa_flechas, presa_flechas]
			if antes.presa_flechas > 0:
				return "Daño de cada flecha a su Presa: %s → %s del de su ataque básico." % [_pct_entero(antes.presa_pct), _pct_entero(presa_pct)]
			return "El que golpea queda marcado como Presa de quien la usa durante %s: cuando un aliado le golpea en su turno, si lo tiene a tiro, quien la usa le suelta una flecha: un ataque básico con un %s de su daño. Se activa 1 vez por acción, hasta un máximo de %d flechas." % [
				_turnos_txt(int(StatusEffects.def(StatusEffects.Id.PRESA).get("turns", 3))), _pct_entero(presa_pct), presa_flechas]
		"presa_barra":
			return ("Cada flecha que suelta a su Presa le quita un %s de su barra de turno." % _pct_entero(presa_barra)) if presa_barra > 0.0 else ""
		"presa_salta":
			return "Si su Presa cae, la marca pasa al enemigo más cercano con las flechas que quedaban." if presa_salta else ""
		"clav_facil":
			return ("Mientras siga Enraizado, no puede esquivar las flechas de quien la usa, y sus flechas suman un %d %% a su probabilidad de crítico contra él." % roundi(clav_facil * 100.0)) if clav_facil > 0.0 else ""
		"extra_si_parado":
			return ("Contra los que ya estaban Enraizados o Lentos, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_parado)) if extra_si_parado > 0.0 else ""
		"patada":
			return ("Al saltar, empuja %s al enemigo que tenga pegado." % casillas_txt(patada)) if patada > 0.0 else ""
		"extra_si_pegado":
			return ("Si quien la usa dispara al que tenía pegado antes de saltar, el daño que le inflige aumenta en un %s." % _pct_entero(extra_si_pegado)) if extra_si_pegado > 0.0 else ""
		"extra_por_huida":
			return ("El daño de la siguiente habilidad de quien la usa aumenta hasta en un %s, según lo lejos que quede del enemigo más cercano (todo a %s)." % [_pct_entero(extra_por_huida), casillas_txt(HUIDA_LEJOS)]) if extra_por_huida > 0.0 else ""
		"paso_dos":
			return "Dispara dos flechas: una a cada uno de los dos enemigos más cercanos que le queden a tiro, o las dos al mismo si solo hay uno." if paso_dos else ""
		"extra_ultimo":
			return ("Si atraviesa a dos o más, el daño que inflige al último aumenta en un %s." % _pct_entero(extra_ultimo)) if extra_ultimo > 0.0 else ""
		"coste_quieto":
			return ("Si quien la usa no se ha movido en su turno, cuesta un %s menos de energía." % _pct_entero(coste_quieto)) if coste_quieto > 0.0 else ""
		"abre_coraza":
			if abre_coraza <= 0:
				return ""
			var d_c: Dictionary = StatusEffects.def(StatusEffects.Id.CORAZA_ABIERTA)
			return "A cada enemigo que golpea le abre la coraza: su Defensa física se reduce en un %s durante %s, para todo el grupo. Hasta un máximo de %d veces." % [
				_pct_entero(1.0 - float(d_c.get("def_mult", 0.9))), _turnos_txt(int(d_c.get("turns", 3))), int(d_c.get("max_stacks", 3))]
		"extra_si_quieto":
			return ("Si quien la usa no se ha movido en su turno, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_quieto)) if extra_si_quieto > 0.0 else ""
		"extra_si_uno":
			return ("Si solo alcanza a un enemigo, el daño que le inflige aumenta en un %s." % _pct_entero(extra_si_uno)) if extra_si_uno > 0.0 else ""
		"extra_por_coraza":
			return ("El daño que inflige aumenta en un %s por cada Coraza abierta que ya tuviera. Hasta un máximo de un %s. No se las quita." % [_pct_entero(extra_por_coraza), _pct_entero(extra_por_coraza * 3.0)]) if extra_por_coraza > 0.0 else ""
		"revienta_coraza":
			return ("Le gasta todas las Corazas abiertas: el daño que inflige aumenta en un %s por cada una. Hasta un máximo de un %s." % [_pct_entero(revienta_coraza), _pct_entero(revienta_coraza * 3.0)]) if revienta_coraza > 0.0 else ""
		"deto_dano", "deto_radio", "deto_empuje":
			if deto_dano <= 0.0:
				return ""
			if antes.deto_dano <= 0.0:
				return "Le deja clavado un detonador: estalla con el siguiente golpe que reciba, de quien sea, o a los %s. Hace un %s del Ataque físico de quien la usa a él y a los enemigos a %s, y empuja %s a todos los que tenga alrededor, también a los aliados (a ellos sin daño)." % [
					_turnos_txt(int(StatusEffects.def(StatusEffects.Id.DETONADOR).get("turns", 3))), _pct_entero(deto_dano), casillas_txt(deto_radio), casillas_txt(deto_empuje)]
			if campo == "deto_dano":
				return "Daño del detonador: %s → %s del Ataque físico de quien la usa." % [_pct_entero(antes.deto_dano), _pct_entero(deto_dano)]
			if campo == "deto_radio":
				return "Alcance de la explosión del detonador: %s → %s." % [casillas_txt(antes.deto_radio), casillas_txt(deto_radio)]
			return "Lo que empuja el detonador: %s → %s." % [casillas_txt(antes.deto_empuje), casillas_txt(deto_empuje)]
		"deto_coraza":
			return "El detonador abre la coraza a todos los enemigos que alcanza." if deto_coraza else ""
		"deto_cadena":
			return ("Si el detonador derriba a alguien, ese también estalla, con un %s de su fuerza (una vez)." % _pct_entero(deto_cadena)) if deto_cadena > 0.0 else ""
		"clav_tieso":
			return ("Mientras siga Enraizado, el daño que le infligen los disparos de quien la usa aumenta en un %s." % _pct_entero(clav_tieso)) if clav_tieso > 0.0 else ""
		"clav_tiron":
			return "Cuando se le acaba el Enraizado, recibe de golpe todo el Sangrado que le quedaba." if clav_tiron else ""
		"clav_garfio":
			return ("Mientras sangre, si se mueve o lo mueven recibe un %s del Ataque físico de quien la usa (una vez por turno)." % _pct_entero(clav_garfio)) if clav_garfio > 0.0 else ""
		"extra_si_prepara":
			return ("Contra los que están preparando un ataque o recitando, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_prepara)) if extra_si_prepara > 0.0 else ""
		"bola_bolera":
			return ("Si lo estampa contra otro enemigo, los dos reciben un %s más del golpe, y al otro lo empuja %s." % [_pct_entero(bola_bolera), casillas_txt(BOLERA_EMPUJE)]) if bola_bolera > 0.0 else ""
		"extra_cerca":
			return ("Cuanto más cerca está, más daño inflige: el daño aumenta hasta en un %s si quien la usa lo tiene pegado." % _pct_entero(extra_cerca)) if extra_cerca > 0.0 else ""
		"mareo_quieto":
			return ("Si quien la usa no se ha movido en su turno, le suma %d carga%s a la barra de Aturdido." % [mareo_quieto, "" if mareo_quieto == 1 else "s"]) if mareo_quieto > 0 else ""
		"afianza":
			return "Hasta el siguiente turno de quien la usa, no le pueden empujar ni retrasar en la barra de turno." if afianza else ""
		"extra_mitad":
			return ("Contra los que están en la mitad más cercana, el daño que inflige aumenta en un %s." % _pct_entero(extra_mitad)) if extra_mitad > 0.0 else ""
		"repite_quieto":
			return ("Si quien la usa no se ha movido en su turno, se repite entera: %s %s." % ["cada golpe inflige" if golpes_max > 1 else "inflige", _ataque_txt(repite_quieto)]) if repite_quieto > 0.0 else ""
		"nido_margen":
			return ("Mientras dure su Presteza, si quien la usa acaba su turno a menos de %s de donde empezó, cuenta como que no se ha movido, aunque haya ido y vuelto. Se ve como un círculo pequeño dentro de su zona de movimiento." % casillas_txt(nido_margen)) if nido_margen > 0.0 else ""
		"nido_pies":
			return ("Mientras dure su Presteza, si quien la usa no se ha movido en su turno recibe un %s menos de daño." % _pct_entero(nido_pies)) if nido_pies > 0.0 else ""
		"nido_raices":
			return "Mientras dure su Presteza, si quien la usa no se ha movido en su turno no pueden empujar ni retrasar en la barra de turno a quien la usa." if nido_raices else ""
		"nido_firme":
			return ("Mientras dure su Presteza, cada turno seguido sin moverse, el daño de los disparos de quien la usa aumenta en un %s. Hasta un máximo de un %s. Si se mueve, vuelve a cero." % [_pct_entero(nido_firme), _pct_entero(nido_firme * FIRME_TOPE)]) if nido_firme > 0.0 else ""
		"nido_tengo":
			return ("Mientras dure su Presteza, al primer enemigo que se coloque junto a quien la usa le suelta un virote (un ataque básico con un %s de su daño) y lo empuja %s (una vez por uso)." % [_pct_entero(nido_tengo), casillas_txt(TENGO_EMPUJE)]) if nido_tengo > 0.0 else ""
		"energia_quieto":
			return ("Si quien la usa no se ha movido en su turno, quien la usa recupera un %s de su energía máxima." % _pct_entero(energia_quieto)) if energia_quieto > 0.0 else ""
		"nido_turnos":
			return ("Si quien la usa no se ha movido en su turno, su Presteza dura %d turno%s más." % [nido_turnos, "" if nido_turnos == 1 else "s"]) if nido_turnos > 0 else ""
		"presteza_aliados":
			return ("Los aliados que tenga a %s también ganan Presteza durante %s." % [casillas_txt(ALIADOS_CERCA), _turnos_txt(presteza_aliados)]) if presteza_aliados > 0 else ""
		"quita_lentos":
			return "Quita Lento y Enraizado a quien la usa." if quita_lentos else ""
		"municion_por_uso":
			return "Munición cargada que gasta: %d → %d." % [antes.municion_por_uso, municion_por_uso]
		# ---- (02/12) LAS TRES ARMAS GRANDES ----
		"forma_nucleo":
			return "Centro del golpe, donde se recibe el daño entero: %d → %d de radio." % [roundi(antes.forma_nucleo), roundi(forma_nucleo)]
		"area_secundario":
			return "Daño a los de alrededor del centro, frente al del centro: %s → %s." % [_pct_entero(antes.area_secundario),
				_pct_entero(area_secundario)]
		"forma_tramo_baja":
			if forma_tramo_baja < 0.0:   # (03/12) COGE FUERZA (Disparo perforante): al reves, sube
				return "En cada tramo más lejos el daño sube un %s (antes, bajaba un %s)." % [_pct_entero(-forma_tramo_baja),
					_pct_entero(antes.forma_tramo_baja)]
			return "Lo que baja el daño en cada tramo más lejos: %s → %s del daño." % [_pct_entero(antes.forma_tramo_baja),
				_pct_entero(forma_tramo_baja)]
		"area_falloff":
			return "Por cada enemigo de más que alcanza, el daño a cada uno baja un %s (antes, un %s)." % [
				_pct_entero(1.0 - area_falloff), _pct_entero(1.0 - antes.area_falloff)]
		"robo_vida":
			return ("Quien la usa se cura un %s del daño que hace." % _pct_entero(robo_vida)) if robo_vida > 0.0 else ""
		"retrasa_tocados":
			return ("Cada enemigo al que alcanza pierde un %s de su barra de turno." % _pct_entero(retrasa_tocados)) \
				if retrasa_tocados > 0.0 else ""
		"derriba_principal":
			return "Al del centro le llena la barra del Derribado: cae al suelo." if derriba_principal else ""
		"derribo_si_lento":
			return ("Al que ya iba Lento le suma %d carga%s a la barra de Derribado." % [derribo_si_lento,
				"" if derribo_si_lento == 1 else "s"]) if derribo_si_lento > 0 else ""
		"rompe_def_todos", "rompe_def_todos_turnos":
			return ("A todos los que alcanza les reduce la Defensa física en un %s durante %d turnos." % [_pct_entero(rompe_def_todos),
				rompe_def_todos_turnos]) if rompe_def_todos > 0.0 else ""
		"efectos_mag_de":
			var partes_m: Array = []
			for k in efectos_mag_de:
				partes_m.append("Daño con el tiempo de su %s: aumenta en un %s." % [str(StatusEffects.def(int(k)).get("nombre", "?")),
					_pct_entero(float(efectos_mag_de[k]) - 1.0)])
			return "\n".join(PackedStringArray(partes_m))
		"al_entrar_estado", "al_entrar_pone", "al_entrar_turnos", "al_entrar_cura":
			if al_entrar_estado < 0:
				return ""
			var nom_e: String = str(StatusEffects.def(al_entrar_estado).get("nombre", "?"))
			var trozos: Array = []
			if al_entrar_pone >= 0 and (campo != "al_entrar_cura"):
				# (12/12, el jefe: "ademas queda Débil 2 turnos"; glosario: «queda» + el estado, con «durante»)
				trozos.append("A cada enemigo que " + (load("res://scripts/items/texto_control.gd").queda(al_entrar_estado) if StatusEffects.es_control(al_entrar_estado) else "queda con %s" % nom_e) + ", además queda %s durante %d turno%s." % [
					str(StatusEffects.def(al_entrar_pone).get("nombre", "?")), al_entrar_turnos, "" if al_entrar_turnos == 1 else "s"])
			if al_entrar_cura > 0.0 and (campo == "al_entrar_cura" or campo == "al_entrar_estado"):
				# (12/12) un control no se causa directo (va por cargas): «por cada enemigo que queda con Miedo»
				var por_cada: String = ("enemigo que " + load("res://scripts/items/texto_control.gd").queda(al_entrar_estado)) \
					if StatusEffects.es_control(al_entrar_estado) else nom_e + " que causa"
				trozos.append("Por cada %s, quien la usa se cura un %s de su vida máxima." % [por_cada, _pct_entero(al_entrar_cura)])
			return "\n".join(PackedStringArray(trozos))
		"sin_esquiva_hasta_turno":
			return "Los que alcanza no pueden esquivar ningún golpe hasta que les llegue su turno." if sin_esquiva_hasta_turno else ""
		"replica":
			return ("Al empezar el siguiente turno de quien la usa, los que sigan en su huella reciben otro golpe de un %s del suyo." \
				% _pct_entero(replica)) if replica > 0.0 else ""
		"temblor_sigue_turnos", "temblor_sigue":
			return ("El suelo sigue temblando durante %d turnos de quien la usa: el enemigo que empieza su turno dentro recibe un %s del golpe y vuelve a quedar Lento." % [
				temblor_sigue_turnos, _pct_entero(temblor_sigue)]) if temblor_sigue_turnos > 0 else ""
		"segunda_onda":
			return ("Acabado el golpe, da otro con un %s más de radio que inflige %s." % [
				_pct_entero(SEGUNDA_ONDA_RADIO - 1.0), _ataque_txt(segunda_onda)]) if segunda_onda > 0.0 else ""
		"tramo_cerca":
			return ("Un tramo más, pegado a quien la usa, en el que inflige %s." % _ataque_txt(tramo_cerca)) if tramo_cerca > 0.0 else ""
		"pared_extra", "pared_mareo":
			if pared_extra <= 0.0 and pared_mareo <= 0:
				return ""
			return "Si el empujón lo estampa, recibe un %s más del golpe y %d carga%s de Mareo." % [_pct_entero(pared_extra),
				pared_mareo, "" if pared_mareo == 1 else "s"]
		"estados_a_pegados":
			return ("A los que están pegados al golpeado les puede causar lo mismo, con un %s de la probabilidad." \
				% _pct_entero(estados_a_pegados)) if estados_a_pegados > 0.0 else ""
		"contra_acorazado":
			return ("El daño que inflige aumenta según lo que le protege su Defensa física: un %s de lo que le para, hasta un %s." % [
				_pct_entero(contra_acorazado), _pct_entero(ACORAZADO_TOPE)]) if contra_acorazado > 0.0 else ""
		"extra_si_caido":
			return ("Contra los Derribados y los Aturdidos, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_caido)) if extra_si_caido > 0.0 else ""
		"carga_aguante", "carga_firme":
			var t_c: Array = []
			if carga_aguante > 0.0:
				t_c.append("Mientras la prepara, recibe un %s menos de daño." % _pct_entero(carga_aguante))
			if carga_firme:
				t_c.append("Mientras la prepara, nada mueve a quien la usa del sitio.")
			return "\n".join(PackedStringArray(t_c))
		"carga_imparable":
			return "Mientras la prepara, cada control que recibe quien la usa le suma una carga menos a la barra de ese control." if carga_imparable else ""
		"carga_rabia":
			return ("Por cada golpe que recibe mientras la prepara, el daño que inflige aumenta en un %s. Hasta un máximo de %d golpes." % [
				_pct_entero(carga_rabia), CARGA_RABIA_TOPE]) if carga_rabia > 0.0 else ""
		"sin_aviso":
			return "Sale sin la media barra de espera: empieza a prepararse en cuanto la eliges." if sin_aviso else ""
		"carga_retrasa":
			return ("Al empezar a prepararla, los enemigos de su huella pierden un %s de su barra de turno." \
				% _pct_entero(carga_retrasa)) if carga_retrasa > 0.0 else ""
		"rabia":
			return ("Inflige más cuanta menos vida le queda a quien la usa: hasta un %s más con un %s de su vida máxima o menos." % [
				_pct_entero(rabia), _pct_entero(SUELO_VIDA)]) if rabia > 0.0 else ""
		"sacrificio":
			return ("Antes de golpear, quien la usa pierde un %s de su vida actual (nunca por debajo de un %s de su vida máxima)." % [
				_pct_entero(sacrificio), _pct_entero(SUELO_VIDA)]) if sacrificio > 0.0 else ""
		"frenesi":
			return ("Cada golpe que da quita a quien la usa un %s de su vida actual (nunca por debajo de un %s de su vida máxima)." % [
				_pct_entero(frenesi), _pct_entero(SUELO_VIDA)]) if frenesi > 0.0 else ""
		"cura_al_matar":
			return ("Si derriba a alguien, quien la usa se cura un %s de su vida máxima." % _pct_entero(cura_al_matar)) if cura_al_matar > 0.0 else ""
		"energia_al_matar":
			return ("Si derriba a alguien, quien la usa recupera un %s de la energía que cuesta." % _pct_entero(energia_al_matar)) \
				if energia_al_matar > 0.0 else ""
		"ejecucion":
			return ("El enemigo normal que se quede por debajo de un %s de su vida máxima, cae. Contra jefes y mutantes por debajo de eso, el daño que inflige aumenta en un %s." % [
				_pct_entero(ejecucion), _pct_entero(EJECUCION_JEFE)]) if ejecucion > 0.0 else ""
		"extra_por_enemigo":
			return ("El daño que inflige aumenta en un %s por cada enemigo de su huella. Hasta un máximo de un %s." % [_pct_entero(extra_por_enemigo),
				_pct_entero(POR_ENEMIGO_TOPE)]) if extra_por_enemigo > 0.0 else ""
		"extra_si_curado":
			return ("Contra quien se ha curado en sus últimos %d turnos, el daño que inflige aumenta en un %s." % [CURADO_TURNOS,
				_pct_entero(extra_si_curado)]) if extra_si_curado > 0.0 else ""
		"sangre_cura":
			return ("Cada turno que sangre alguien al que se lo causó, quien la usa se cura un %s de su vida máxima." % _pct_entero(sangre_cura)) \
				if sangre_cura > 0.0 else ""
		"sed_cura":
			return ("Mientras le dure su Fortaleza, quien la usa se cura un %s del daño que inflige." % _pct_entero(sed_cura)) if sed_cura > 0.0 else ""
		"sed_critico":
			return ("Mientras le dure su Fortaleza, quien la usa suma un %d %% a su probabilidad de crítico." % roundi(sed_critico * 100.0)) \
				if sed_critico > 0.0 else ""
		"sed_peor":
			return ("Mientras le dure su Fortaleza, el Ataque físico de quien la usa aumenta además hasta en un %s según la vida que le falta (al máximo, con un %s de su vida máxima o menos)." % [
				_pct_entero(sed_peor), _pct_entero(SUELO_VIDA)]) if sed_peor > 0.0 else ""
		"estado_propio_mult":
			if estado_propio < 0 or estado_propio_mult <= 0.0:
				return ""
			return "Su %s da %s%s." % [str(StatusEffects.def(estado_propio).get("nombre", "?")),
				StatusEffects._TTextosEstado.efecto_legible(estado_propio, estado_propio_mult), "" if estado_propio_turnos <= 0 else " durante %d turnos" % estado_propio_turnos]
		"impulso_suma":
			return ("Al usarla, el Impulso sube %d (con %d, acción extra)." % [impulso_suma, IMPULSO_LLENO]) if impulso_suma > 1 else ""
		"impulso_si_acierta":
			return ("Si alcanza a alguien, el Impulso sube %d más." % impulso_si_acierta) if impulso_si_acierta > 0 else ""
		"impulso_si_alcanza":
			return ("Si alcanza a %d enemigos o más, el Impulso sube 1 más." % IMPULSO_ALCANZA) if impulso_si_alcanza else ""
		"descarga_impulso":
			return ("Gasta todo su Impulso: inflige un %s más por cada uno." % _pct_entero(descarga_impulso)) if descarga_impulso > 0.0 else ""
		"extra_con_impulso":
			return ("Con %d de Impulso o más, el daño que inflige aumenta en un %s." % [IMPULSO_GIRO, _pct_entero(extra_con_impulso)]) \
				if extra_con_impulso > 0.0 else ""
		"racha_estado_seguro":
			if not racha_estado_seguro or efectos.is_empty() or efectos[0] == null:
				return ""
			return "Si es la que llena su Impulso, su %s se causa seguro." % str(StatusEffects.def(int(efectos[0].estado)).get("nombre", "?"))
		"racha_sin_cargar":
			return "Si es la que llena su Impulso, sale sin prepararse." if racha_sin_cargar else ""
		"fallo_cuesta_barra":
			return ("Si no acierta al primero, quien la usa pierde un %s de su barra de turno." % _pct_entero(fallo_cuesta_barra)) \
				if fallo_cuesta_barra > 0.0 else ""
		"corte_sigue":
			return "Si derriba a uno, los de detrás en su línea reciben el golpe entero (y el Impulso sube 1)." if corte_sigue else ""
		"acierto_siguiente":
			return ("La siguiente habilidad de quien la usa suma un %d %% a su Acierto. El ataque básico no lo gasta." \
				% roundi(acierto_siguiente * 100.0)) if acierto_siguiente > 0.0 else ""
		"barra_aliados_cerca":
			return ("Los aliados que estén cerca ganan un %s de su barra de turno." % _pct_entero(barra_aliados_cerca)) \
				if barra_aliados_cerca > 0.0 else ""
		"sentencia":
			return ("Inflige más cuanta menos vida le queda: hasta un %s más con un %s de su vida máxima o menos." % [
				_pct_entero(sentencia), _pct_entero(SENTENCIA_UMBRAL)]) if sentencia > 0.0 else ""
		"miedo_al_matar":
			return ("Si derriba a alguien, los enemigos cercanos se pueden asustar (probabilidad base de Miedo: %s)." \
				% _pct_entero(miedo_al_matar)) if miedo_al_matar > 0.0 else ""
		"extra_por_sangrando":
			return ("El daño que inflige aumenta en un %s por cada enemigo de su huella que ya sangra. Hasta un máximo de un %s." % [
				_pct_entero(extra_por_sangrando), _pct_entero(POR_ENEMIGO_TOPE)]) if extra_por_sangrando > 0.0 else ""
		"infalible":
			return "Sus golpes no se pueden esquivar." if infalible else ""
		"efectos_prob_mult":
			var partes: Array = []
			for a in efectos:
				if a == null or int(a.estado) < 0 or not a.en_objetivo:
					continue
				var nom: String = str(StatusEffects.def(int(a.estado)).get("nombre", "?"))
				partes.append(("Probabilidad base de sumar 3 cargas a la barra de %s%s: %s → %s" if StatusEffects.es_control(int(a.estado)) else "Probabilidad base de causar %s%s: %s → %s") % [nom, " (solo con crítico)" if a.solo_crit else "",
					_pct_entero(float(a.prob) * antes.efectos_prob_mult), _pct_entero(float(a.prob) * efectos_prob_mult)])
			return "\n".join(PackedStringArray(partes))
		"crit_dano_mult":
			return "Daño de sus golpes críticos: aumenta en un %s (sobre el crítico de siempre)." % _pct_entero(crit_dano_mult - 1.0)
		"bonus_vida_baja":
			return "Contra enemigos con menos del %s de su vida máxima, el daño que inflige aumenta en un %s." % [
				_pct_entero(vida_baja_umbral), _pct_entero(bonus_vida_baja)]
		"detona_estado":
			if detona_estado < 0:
				return ""
			return "Si el enemigo ya tiene %s, le inflige de golpe todo el daño que le quedaba por hacer y se lo quita." % (
				str(StatusEffects.def(detona_estado).get("nombre", "?")))
		"recarga_al_matar":
			return "Si derriba a un enemigo, vuelve a estar lista al instante." if recarga_al_matar else ""
		"capa_esquiva", "capa_esquiva_turnos":
			if capa_esquiva <= 0.0:
				return ""
			return "Al acabar, de los golpes que alcancen a quien la usa esquiva además un %s durante %d turno%s." % [_pct_entero(capa_esquiva),
				capa_esquiva_turnos, "" if capa_esquiva_turnos == 1 else "s"]
		"guardia_capa_extra":
			return ("En guardia, quien la usa esquiva además un %s más de los golpes que le alcanzan." % _pct_entero(guardia_capa_extra)) \
				if guardia_capa_extra > 0.0 else ""
		"guardia_todos_lados":
			return "La guardia cubre a quien la usa también por los lados y por la espalda." if guardia_todos_lados else ""
		"guardia_reto":
			return "Al ponerse en guardia, los enemigos de cerca van a por quien la usa." if guardia_reto else ""
		"guardia_contra_critico":
			return "El golpe que devuelve al esquivar es siempre crítico." if guardia_contra_critico else ""
		"guardia_paso":
			return ("Si el que ataca a quien la usa no está a su alcance, da un paso de hasta %s hacia él para devolvérsela." \
				% casillas_txt(guardia_paso)) if guardia_paso > 0.0 else ""
		"guardia_respiro":
			return ("Cada golpe que esquiva en guardia devuelve a quien la usa un %s de su energía máxima." % _pct_entero(guardia_respiro)) \
				if guardia_respiro > 0.0 else ""
		"guardia_paciencia":
			return "Cada golpe que esquiva en guardia deja a quien la usa Al acecho: el daño de su siguiente ataque aumenta en un 10 %. Hasta un máximo de 3 veces." \
				if guardia_paciencia else ""
		"guardia_no_cae":
			return "Al salir de la guardia, quien la usa conserva la mitad de su esquiva un turno más." if guardia_no_cae else ""
		"guardia_spd_mult":
			return ("En guardia, la barra de turno de quien la usa va al %s (dura más: más golpes que devolver)." % _pct_entero(guardia_spd_mult)) \
				if guardia_spd_mult < 1.0 else ""
		"evasion_bonus":
			return ("De los golpes que alcanzan a quien la usa en guardia, esquiva además: %s → %s." % [_pct_entero(antes.evasion_bonus),
				_pct_entero(evasion_bonus)]) if postura_contraataque else ""
		"golpe_creciente":
			return ("El daño de cada golpe aumenta en un %s respecto al anterior." % _pct_entero(golpe_creciente)) \
				if golpe_creciente > 0.0 else ""
		"ultimo_golpe_mult":
			return ("El daño del último golpe aumenta en un %s." % _pct_entero(ultimo_golpe_mult - 1.0)) \
				if not is_equal_approx(ultimo_golpe_mult, 1.0) else ""
		"golpes_si_uno":
			if golpes_si_uno > 0 and golpes_si_uno_mult < 1.0:   # (03/12) Todas para ti, Los tres al mismo
				return "Si solo alcanza a un enemigo, le llegan %d disparos más, cada uno con un %s del daño." % [golpes_si_uno,
					_pct_entero(golpes_si_uno_mult)]
			return ("Si solo alcanza a un enemigo, da %d golpe%s más." % [golpes_si_uno, "" if golpes_si_uno == 1 else "s"]) \
				if golpes_si_uno > 0 else ""
		"golpe_a_cada_uno":
			return "Por lo menos un golpe a cada enemigo que alcanza." if golpe_a_cada_uno else ""
		"estado_golpe_solo_principal":
			return "Ese estado solo se lo causa al primero al que golpea." if estado_golpe_solo_principal else ""
		"estado_al_ultimo", "estado_al_ultimo_turnos":
			if estado_al_ultimo < 0:
				return ""
			return "El último al que golpea queda %s durante %d turno%s." % [str(StatusEffects.def(estado_al_ultimo).get("nombre", "?")),
				estado_al_ultimo_turnos, "" if estado_al_ultimo_turnos == 1 else "s"]
		"quita_guardia":
			return "A los que golpea se les quita la guardia, el Defender y el Baluarte que tuvieran puestos." if quita_guardia else ""
		"energia_por_critico":
			return ("Cada golpe crítico devuelve a quien la usa un %s de su energía máxima." % _pct_entero(energia_por_critico)) \
				if energia_por_critico > 0.0 else ""
		"energia_por_enemigo":
			return ("Cada enemigo distinto al que golpea devuelve a quien la usa un %s de su energía máxima." % _pct_entero(energia_por_enemigo)) \
				if energia_por_enemigo > 0.0 else ""
		"energia_sin_golpe":
			return ("Si no golpea a nadie, devuelve a quien la usa un %s de su energía máxima." % _pct_entero(energia_sin_golpe)) \
				if energia_sin_golpe > 0.0 else ""
		"debil_quita_critico":
			return ("El Nervio tocado que causa también le resta un %d %% a su probabilidad de crítico." % roundi(debil_quita_critico * 100.0)) 				if debil_quita_critico > 0.0 else ""
		"enraiza_si_lento":
			return ("Si el enemigo queda %s, tiene una probabilidad base del %s de dejarlo Enraizado durante 1 turno." % [_nombre_estado_principal(), _pct_entero(enraiza_si_lento)] ) 				if enraiza_si_lento > 0.0 else ""
		"salto_cadena":
			return ("Salta al enemigo más cercano al primero, con el %s del daño y de la probabilidad de sus estados." 				% _pct_entero(salto_cadena)) if salto_cadena > 0.0 else ""
		"extra_si_tocado":
			return ("El daño que inflige a quien ya tenga el Nervio tocado aumenta en un %s." % _pct_entero(extra_si_tocado)) 				if extra_si_tocado > 0.0 else ""
		"extra_costado":
			return ("Si golpea de lado o por la espalda, el daño que inflige aumenta en un %s." % _pct_entero(extra_costado)) \
				if extra_costado > 0.0 else ""
		"corte_al_pasar":
			return ("A los enemigos que cruza con el paso les hace un corte del %s del daño." % _pct_entero(corte_al_pasar)) \
				if corte_al_pasar > 0.0 else ""
		"descuento_siguiente":
			return ("La siguiente habilidad de quien la usa cuesta un %s menos de energía." % _pct_entero(descuento_siguiente)) \
				if descuento_siguiente > 0.0 else ""
		"amenaza_tras_usar":
			return ("Al acabar, los enemigos tienen un %s menos de amenaza hacia quien la usa." % _pct_entero(1.0 - amenaza_tras_usar)) \
				if amenaza_tras_usar < 1.0 else ""
		"guardia_si_no_golpea":
			return "Si no golpea a nadie, quien la usa entra en guardia (la de su En guardia) sin que su barra de turno vaya más lenta." \
				if guardia_si_no_golpea else ""
		"vuelve":
			return "Tras el paso y la estocada, quien la usa vuelve a donde estaba." if vuelve else ""
		"estado_stat_mult":
			var partes_s: Array = []
			for k in estado_stat_mult:
				var nom_s: String = {"atk_mult": "Ataque físico", "spd_mult": "Velocidad", "def_mult": "Defensa física"}.get(str(k), str(k))
				var de_antes: float = float(antes.estado_stat_mult.get(k, _stat_base_del_estado(str(k))))
				partes_s.append("%s %+d %% → %+d %%" % [nom_s, roundi((de_antes - 1.0) * 100.0),
					roundi((float(estado_stat_mult[k]) - 1.0) * 100.0)])
			return ("%s: %s." % [_nombre_estado_principal(), ", ".join(partes_s)]) if not partes_s.is_empty() else ""
		"efectos_mult_de":
			var fuerzas: Array = []
			for a in efectos:
				if a != null and efectos_mult_de.has(int(a.estado)):
					fuerzas.append("%s: %s → %s" % [str(StatusEffects.def(int(a.estado)).get("nombre", "?")),
						StatusEffects._TTextosEstado.efecto_legible(int(a.estado), antes.mult_de_efecto(a), 1.0, a.en_objetivo),
						StatusEffects._TTextosEstado.efecto_legible(int(a.estado), mult_de_efecto(a), 1.0, a.en_objetivo)])
			return "\n".join(PackedStringArray(fuerzas))
		"efectos_prob_de":
			var probs: Array = []
			for a in efectos:
				if a != null and efectos_prob_de.has(int(a.estado)):
					probs.append(("Probabilidad base de sumar 3 cargas a la barra de %s: %s → %s" if StatusEffects.es_control(int(a.estado)) else "Probabilidad base de causar %s: %s → %s") % [str(StatusEffects.def(int(a.estado)).get("nombre", "?")),
						_pct_entero(antes.prob_de_efecto(a)), _pct_entero(prob_de_efecto(a))])
			return "\n".join(PackedStringArray(probs))
		"bonus_tras_primero":
			return ("En su línea, el daño que recibe cada enemigo detrás del primero aumenta en un %s respecto al anterior%s." \
				% [_pct_entero(bonus_tras_primero), (". Hasta un máximo de un %s" % _pct_entero(bonus_tras_tope)) if bonus_tras_tope > 0.0 else ""]) \
				if bonus_tras_primero > 0.0 else ""
		"efectos_turnos_enemigo":
			return ("Los estados que causa duran %d turno%s más." % [efectos_turnos_enemigo,
				"" if efectos_turnos_enemigo == 1 else "s"]) if efectos_turnos_enemigo > 0 else ""
		"retrasa_si_critico":
			return "Si un golpe es crítico, retrasa en la barra de turno a quien lo recibe." if retrasa_si_critico else ""
		"golpe_siguiente_mult":
			return ("Los golpes después del primero infligen %s cada uno." % _ataque_txt(golpe_siguiente_mult)) \
				if not is_equal_approx(golpe_siguiente_mult, 1.0) else ""
		"acercarse":
			return "Antes de golpear, quien la usa se acerca hasta %s hacia el objetivo." % casillas_txt(acercarse) \
				if acercarse > 0.0 else ""
		"efectos_turnos_extra":
			var propios: Array = []
			for a in efectos:
				if a != null and int(a.estado) >= 0 and not a.en_objetivo:
					propios.append(str(StatusEffects.def(int(a.estado)).get("nombre", "?")))
			return "%s dura %d turno%s más." % [("El " + " y el ".join(PackedStringArray(propios))) if not propios.is_empty() else "Lo que se pone",
				efectos_turnos_extra, "" if efectos_turnos_extra == 1 else "s"]
		"sigilo_esquiva":
			return "Mientras dura su Velo de humo, quien la usa suma un %s a su probabilidad de esquivar." % _pct_entero(sigilo_esquiva)
		"sigilo_energia":
			return "Mientras dura su Velo de humo, al empezar cada turno quien la usa recupera un %s de su energía máxima." % (
				_pct_entero(sigilo_energia))
		"sigilo_golpe":
			return "El daño del primer ataque de quien la usa mientras dura su Velo de humo aumenta en un %s, y el velo se acaba." % (
				_pct_entero(sigilo_golpe))
		"desvia_amenaza":
			return "Los enemigos olvidan a quien la usa y buscan otro objetivo." if desvia_amenaza else ""
		"oculta_aliados_turnos":
			return "Los aliados dentro de su alcance también reciben Sigilo durante %d turnos." % oculta_aliados_turnos \
				if oculta_aliados_turnos > 0 else ""
		"nube_turnos", "nube_estado", "nube_prob":
			if nube_turnos <= 0 or nube_estado < 0:
				return ""
			return "El humo se queda durante %d turnos; el enemigo que empiece su turno dentro tiene una probabilidad base del %s de quedar con %s." % [
				nube_turnos, _pct_entero(nube_prob), str(StatusEffects.def(nube_estado).get("nombre", "?"))]
		"imbue_peldano":
			return ("Cada golpe suma %d %s más de Veneno. Hasta un máximo de %d acumulaciones." % [imbue_peldano,
				"acumulación" if imbue_peldano == 1 else "acumulaciones", StatusEffects.VENENO_MAX_DOSIS_FILO]) \
				if imbue_peldano > 0 else ""
		"imbue_comparte_usos":
			return "También impregna el arma del aliado más cercano, durante %d ataques." % imbue_comparte_usos \
				if imbue_comparte_usos > 0 else ""
		"imbue_acido":
			return "Cada golpe impregnado que acierta reduce la Defensa física del enemigo en un %s durante 3 turnos. Hasta un máximo de 3 veces." % (
				_pct_entero(imbue_acido))
		"imbue_con_sangre":
			return "Si el enemigo tiene a la vez Veneno y Sangrado, el daño de los dos aumenta en un %s." % _pct_entero(imbue_con_sangre)
		"imbue_aviva":
			return ("Cada golpe a un enemigo envenenado hace que su veneno le inflija al momento la mitad del daño de un turno, sin quitárselo "
				+ "(una vez por turno de quien la usa a cada enemigo).") if imbue_aviva else ""
		"aviva_dots":
			return ("Tras el golpe, cada daño con el tiempo que tenga el enemigo (veneno, Sangrado, Quemadura...) le inflige al momento "
				+ "el daño de un turno, sin quitárselo (una vez por turno de quien la usa a cada enemigo).") if aviva_dots else ""
		"remate_aviva":
			return ("El último golpe hace que el veneno y el Sangrado de cada enemigo que pille le inflijan al momento el daño de un "
				+ "turno, sin quitárselos (una vez por turno de quien la usa a cada enemigo).") if remate_aviva else ""
		"rompe_coraza":
			if rompe_coraza <= 0.0:
				return ""
			return ("Cada golpe le rompe la coraza: le quita un %s de Defensa física por acumulación durante 3 turnos suyos, hasta un máximo de 3 acumulaciones, "
				+ "y lo aprovecha todo su grupo.") % _pct_entero(rompe_coraza)
		"marca_detona":
			if marca_detona <= 0.0:
				return ""
			return ("Cada vez que atacan al señalado, venga de quien venga (una vez por turno de cada uno), recibe además un %s "
				+ "del Ataque físico de quien la usa, con su Defensa física.") % _pct_entero(marca_detona)
		"nervio_calambre":
			return ("El Nervio tocado que causa da calambre: el siguiente golpe que reciba, venga de quien venga, "
				+ "tiene una probabilidad base del %s de sumarle 3 cargas a la barra de Aturdido; si la llena y queda Aturdido, el Nervio tocado se gasta." % _pct_entero(nervio_calambre)) \
				if nervio_calambre > 0.0 else ""
		"aviva_mult":
			return ("El daño con el tiempo que aviva esta habilidad es un %s mayor." % _pct_entero(aviva_mult - 1.0)) \
				if aviva_mult > 1.0 else ""
		"imbue_revienta":
			return ("Cuando el enemigo llega al máximo de acumulaciones de Veneno, el veneno le inflige de golpe todo el daño que le quedaba y se le quita "
				+ "(como mucho una vez cada %d turnos suyos).") % Combatant.TOXINA_ESPERA \
				if imbue_revienta else ""
		"imbue_senal":
			return "Cada golpe a un enemigo que ya tiene veneno devuelve un %s de la energía máxima de quien la usa." % (
				_pct_entero(imbue_senal))
		"oport_usos":
			return "Veces que entra detrás: %d → %d" % [_oport_usos_de(antes), _oport_usos_de(self)]
		"oport_seguimiento":
			return "Cada vez que entra detrás inflige un %s de su Ataque físico como Daño Físico (antes, un %s)." % [
				_pct_entero(oport_seguimiento), _pct_entero(_oport_pct_de(antes))]
		"oport_alcance":
			return "Entra detrás de enemigos hasta a %s (antes, %s)." % [casillas_txt(oport_alcance),
				casillas_txt(float(StatusEffects.def(StatusEffects.Id.OPORTUNISTA).get("alcance_mapa", 150.0)))]
		"oport_cadena":
			return "Cada vez que ataca detrás con un crítico, gana una acumulación más. Hasta un máximo de %d acumulaciones." % oport_cadena
		"oport_oculto":
			return "Cada vez que entra detrás, queda con Sigilo durante %d turno%s." % [oport_oculto, "" if oport_oculto == 1 else "s"]
		"oport_energia":
			return "Cada vez que entra detrás, recupera un %s de su energía máxima." % _pct_entero(oport_energia)
		"oport_dual_entero":
			return "Con dos armas, el golpe de la segunda al entrar detrás inflige el daño entero." if oport_dual_entero else ""
		"estado_golpe", "estado_golpe_prob", "estado_golpe_turnos", "estado_golpe_mult":
			if estado_golpe < 0:
				return ""
			# (25/11) con su fuerza propia (Leña al caido: la Marca al +10 %), que se diga
			var t_g: int = estado_golpe_turnos if estado_golpe_turnos > 0 else int(StatusEffects.def(estado_golpe).get("turns", 1))
			var dur_g: String = " durante %d turno%s" % [t_g, "" if t_g == 1 else "s"]
			if StatusEffects.es_control(estado_golpe):   # (12/12) por cargas
				return "Tiene una probabilidad base del %s de %s." % [_pct_entero(estado_golpe_prob), load("res://scripts/items/texto_control.gd").accion(estado_golpe, "el enemigo que golpea", dur_g)]
			return "Tiene una probabilidad base del %s de causar %s al enemigo que golpea%s." % [
				_pct_entero(estado_golpe_prob), str(StatusEffects.def(estado_golpe).get("nombre", "?")), dur_g]
		"se_mueve":
			return "Tras usarla, quien la usa se mueve hasta %s adonde elija." % casillas_txt(se_mueve) if se_mueve > 0.0 else ""
		"efectos_cargas_extra":
			var noms: Array = []
			for a in efectos:
				if a != null and int(a.estado) >= 0 and a.en_objetivo:
					var nm: String = str(StatusEffects.def(int(a.estado)).get("nombre", "?"))
					if not noms.has(nm):
						noms.append(nm)
			return "Cada vez que causa %s, causa %d acumulaciones, cada una con su propia probabilidad." % [
				" o ".join(PackedStringArray(noms)), 1 + efectos_cargas_extra]
		"bonus_por_baja":
			return "Por cada enemigo que derriba, el daño de los golpes que le quedan aumenta en un %s. Hasta un máximo de %d veces." % [
				_pct_txt(bonus_por_baja), bonus_por_baja_max]
		"extra_si_estado", "extra_si_estado_mult":
			if extra_si_estado < 0 or extra_si_estado_mult <= 0.0:
				return ""
			return "Contra quien ya tenga %s, el daño de sus golpes aumenta en un %s." % [
				str(StatusEffects.def(extra_si_estado).get("nombre", "?")), _pct_entero(extra_si_estado_mult)]
		"crit_si_estado", "crit_si_estado_extra":
			if crit_si_estado < 0 or crit_si_estado_extra <= 0.0:
				return ""
			return "Contra quien tenga %s, suma un %d %% a su probabilidad de crítico." % [
				str(StatusEffects.def(crit_si_estado).get("nombre", "?")), roundi(crit_si_estado_extra * 100.0)]
		"energia_por_estado":
			if energia_por_estado <= 0.0 or efectos.is_empty() or efectos[0] == null:
				return ""
			return "Por cada enemigo al que le causa %s, quien la usa recupera un %s de su energía máxima." % [
				str(StatusEffects.def(int(efectos[0].estado)).get("nombre", "?")), _pct_entero(energia_por_estado)]
		"estado_propio", "estado_propio_turnos":
			if estado_propio < 0:
				return ""
			return "Al usarla, quien la usa gana %s durante %d turno%s." % [str(StatusEffects.def(estado_propio).get("nombre", "?")),
				estado_propio_turnos, "" if estado_propio_turnos == 1 else "s"]
		"marca_energia_aliados":
			return ("Mientras le dure el Hueco señalado, cada golpe que le dé uno de los aliados le devuelve un %s de su energía máxima." \
				% _pct_entero(marca_energia_aliados)) if marca_energia_aliados > 0.0 else ""
		"recarga_si_cae_marcado":
			return "Si cae el enemigo al que señaló, vuelve a estar lista al instante." if recarga_si_cae_marcado else ""
		"alcance_extra":
			return ("Llega %s más lejos sin que quien la usa se mueva." % casillas_txt(alcance_extra)) if alcance_extra > 0.0 else ""
		"retrasa_si_estado":
			if retrasa_si_estado < 0:
				return ""
			return "Al que ya tuviera %s, lo retrasa en la barra de turno." % str(StatusEffects.def(retrasa_si_estado).get("nombre", "?"))
		"furia_por_enemigo":
			if not furia_por_enemigo:
				return ""
			var fu: Dictionary = StatusEffects.def(StatusEffects.Id.FURIA_FILO)
			return "Por cada enemigo de más que alcanza, una acumulación de Furia de filo: el Ataque físico aumenta en un %s por acumulación durante %d turnos. Hasta un máximo de %d acumulaciones." % [
				_pct_entero(float(fu.get("atk_mult", 1.0)) - 1.0), int(fu.get("turns", 2)), int(fu.get("max_stacks", 1))]
		"golpe_si_mata_ultimo":
			return "Si el último golpe derriba a su objetivo, da otro al enemigo más cercano a su alcance." if golpe_si_mata_ultimo else ""
		"marca_ojo_critico":
			return ("Mientras le dure el Hueco señalado, quien la usa suma un %d %% a su probabilidad de crítico contra él." \
				% roundi(marca_ojo_critico * 100.0)) if marca_ojo_critico > 0.0 else ""
		"marca_orden":
			return "Al señalado se le quita el sigilo y, mientras le dure el Hueco señalado, no le valen las esquivas de más (guardias, Esquivo)." \
				if marca_orden else ""
		"herida_cura_duele":
			if herida_cura_duele <= 0.0:
				return ""
			# (02/12) en el Desgarro va en su Herida profunda: le cura (a la mitad, la de siempre) y ademas le duele
			if efectos.any(func(x): return x != null and int(x.estado) == StatusEffects.Id.HERIDA_PROFUNDA):
				return "Mientras tenga la Herida profunda, cada cura que reciba le hace además un %s de daño." \
					% _pct_entero(herida_cura_duele)
			return "Mientras esté Desjarretado, cada cura que reciba le hace un %s de daño en vez de curarle." \
				% _pct_entero(herida_cura_duele)
		"presa_facil":
			return ("Por cada enemigo que deja Desjarretado, todos los aliados suman un %d %% a su probabilidad de crítico contra los Desjarretados. Hasta un máximo de un %d %%." % [
				roundi(presa_facil * 100.0), roundi(PRESA_TOPE * 100.0)]) if presa_facil > 0.0 else ""
		"carga_peso_max":
			return ("El daño de sus golpes de arma aumenta hasta en un %s según lo que corre antes de chocar, todo con la carrera entera." \
				% _pct_entero(carga_peso_max)) if carga_peso_max > 0.0 else ""
		"escudo_abre_critico":
			return "Si el golpe de escudo acierta, los golpes de arma que le siguen son siempre críticos." if escudo_abre_critico else ""
		"reto_turnos":
			return ("Aquel al que alcanza va solo a por quien la usa durante %d turno%s de quien la usa." % [reto_turnos, "" if reto_turnos == 1 else "s",
				"" if reto_turnos == 1 else "s"]) if reto_turnos > 0 else ""
		"escudo_contra_extra":
			return ("Hasta el siguiente turno de quien la usa, la probabilidad de devolver con el escudo el golpe que para sube un %s." \
				% _pct_entero(escudo_contra_extra)) if escudo_contra_extra > 0.0 else ""
		"guardia_turnos_extra":
			return ("La guardia en la que deja a quien la usa dura %d turno%s suyo%s más." % [guardia_turnos_extra,
				"" if guardia_turnos_extra == 1 else "s", "" if guardia_turnos_extra == 1 else "s"]) if guardia_turnos_extra > 0 else ""
		"forma_escudo_largo":
			return ("El golpe de escudo alcanza a todos los de su línea hasta %s." % casillas_txt(forma_escudo_largo)) \
				if forma_escudo_largo > 0.0 else ""
		"tiron":
			if tiron < 0.0:
				return "Empuja %s a cada enemigo que golpea." % casillas_txt(-tiron)
			return ("Arrastra %s hacia quien golpea a cada enemigo que alcanza." % casillas_txt(tiron)) if tiron > 0.0 else ""
		"mults_golpe":
			if mults_golpe.size() == (antes.mults_golpe as Array).size():
				var cam: Array = []
				for k in mults_golpe.size():
					if not is_equal_approx(float(mults_golpe[k]), float(antes.mults_golpe[k])):
						cam.append("golpe %d: %s → %s" % [k + 1, _pct_entero(float(antes.mults_golpe[k])), _pct_entero(float(mults_golpe[k]))])
				return ("Lo que inflige cada golpe: " + ", ".join(cam) + ".") if not cam.is_empty() else ""
			if mults_golpe.size() < (antes.mults_golpe as Array).size():
				return ""
			return "Un golpe más al final, al %s de los de arma." % _pct_entero(float(mults_golpe[-1]) / maxf(float(mults_golpe[-2]), 0.0001))
		"remate_estado", "remate_mult":
			if remate_estado < 0:
				return ""
			return "El último golpe inflige un %s más a los enemigos con %s." % [_pct_txt(remate_mult - 1.0),
				str(StatusEffects.def(remate_estado).get("nombre", "?"))]
		"retrasa_golpe":
			return "Cada golpe que entra lo levanta: lo retrasa en la barra de turno." if retrasa_golpe else ""
		"tras_acierto_mult":
			return ("Al que ya le entró un golpe suyo, los siguientes le hacen un %s más (antes, un %s)." % [_pct_entero(tras_acierto_mult - 1.0), _pct_entero(antes.tras_acierto_mult - 1.0)]) if tras_acierto_mult > 1.0 else ""
		"todo_el_peso":
			return ("Si a quien la usa le sobra energía, gasta hasta un %s más de su coste: cada punto de más aumenta el daño en proporción, hasta un máximo de un %s, y los 2 turnos siguientes quien la usa recupera un 20 %% más de energía." % [_pct_entero(todo_el_peso), _pct_entero(todo_el_peso)]) if todo_el_peso > 0.0 else ""
		"energia_aliados_al_matar":
			return ("Si derriba a algún enemigo, los aliados recuperan un %s de su energía máxima." % _pct_entero(energia_aliados_al_matar)) if energia_aliados_al_matar > 0.0 else ""
		"salpica_frac":
			return ("Los enemigos pegados a los que golpea (a %s) reciben un daño equivalente al %s del daño del golpe." % [casillas_txt(salpica_radio), _pct_entero(salpica_frac)]) if salpica_frac > 0.0 else ""
		"grito_victoria":
			return "Si derriba a algún enemigo, todo su grupo gana Grito de victoria: un 10 % más de Ataque físico y de Ataque mágico durante 2 turnos." if grito_victoria else ""
		"mano_temblorosa":
			return ("Al que deja con la Guardia vencida, además le baja un %s el Acierto." % _pct_entero(mano_temblorosa)) if mano_temblorosa > 0.0 else ""
		"pared_bloqueo":
			return ("Por cada enemigo que deja con la Guardia vencida, el bloqueo de quien la usa sube un %s hasta el siguiente turno de quien la usa." % _pct_entero(pared_bloqueo)) if pared_bloqueo > 0.0 else ""
		"abre_paso":
			return ("El daño que los aliados infligen a los que deja con la Guardia vencida aumenta en un %s." % _pct_entero(abre_paso)) if abre_paso > 0.0 else ""
		"desarma":
			return "Al que ya tenía la Guardia vencida lo deja Desarmado: no puede usar sus habilidades de arma." if desarma else ""
		"extra_si_defiende":
			return ("El daño que inflige a quien esté defendiendo o en guardia aumenta en un %s." % _pct_entero(extra_si_defiende)) if extra_si_defiende > 0.0 else ""
		"leccion_marcial":
			return ("Si deja a algún enemigo Vulnerable, el daño del siguiente Tajo pesado de quien la usa aumenta en un %s." % _pct_entero(leccion_marcial)) if leccion_marcial > 0.0 else ""
		"carga_conjunta":
			return "Tras la estocada, cada aliado que tenga al objetivo a su alcance le da un ataque básico." if carga_conjunta else ""
		"aliados_extra_si_estado":
			return ("Mientras dure el Aturdido que causa, el daño que le infligen los aliados aumenta en un %s." % _pct_entero(aliados_extra_si_estado)) if aliados_extra_si_estado > 0.0 else ""
		"energia_aliados_si_aturde":
			return ("Si deja a algún enemigo Aturdido, los aliados recuperan un %s de su energía máxima." % _pct_entero(energia_aliados_si_aturde)) if energia_aliados_si_aturde > 0.0 else ""
		"guardia_bloqueo_extra":
			return ("Mientras dure la guardia en la que deja a quien la usa, una capa de bloqueo más: para un %s de lo que pase." % _pct_entero(guardia_bloqueo_extra)) if guardia_bloqueo_extra > 0.0 else ""
		"guardia_capa_tamano":
			return ("Mientras dure la guardia en la que deja a quien la usa, una capa de bloqueo más, según su escudo: pequeño %s, normal %s, grande %s de lo que pase." % [
				_pct_entero(ShieldData.CAPA_NODO[0] * guardia_capa_tamano), _pct_entero(ShieldData.CAPA_NODO[1] * guardia_capa_tamano),
				_pct_entero(ShieldData.CAPA_NODO[2] * guardia_capa_tamano)]) if guardia_capa_tamano > 0.0 else ""
		"guardia_recupera":
			return ("En la guardia en la que deja a quien la usa, cada golpe que para devuelve a quien la usa un %s de su energía máxima. Hasta un máximo de %d veces." % [
				_pct_entero(guardia_recupera), GUARDIA_RECUPERA_TOPE]) if guardia_recupera > 0.0 else ""
		"avanza_si_retrasa":
			return ("Si retrasa en la barra de turno al que golpea, quien la usa avanza un %s de la suya." % _pct_entero(avanza_si_retrasa)) if avanza_si_retrasa > 0.0 else ""
		# --- (01/12) LA MAZA ---
		"mareo_por_golpe":
			return ("Cada golpe que le acierta sin dejarlo Aturdido le suma %s a la barra de Aturdido; " % _cargas_txt(mareo_por_golpe)) + load("res://scripts/items/texto_control.gd").si_llena(StatusEffects.Id.ATURDIDO) + "." if mareo_por_golpe > 0 else ""
		"mareo_secundarios":
			return ("A los de alrededor (no al del centro), cada golpe les suma %s a la barra de Aturdido." % _cargas_txt(mareo_secundarios)) if mareo_secundarios > 0 else ""
		"conmocion":
			return ("Cuando se le pasa el Aturdido que causa, queda Lento %d turno%s." % [conmocion, "" if conmocion == 1 else "s"]) if conmocion > 0 else ""
		"retumbar":
			return ("Si deja Aturdido al del centro, los demás enemigos de su círculo pierden un %s de su barra de turno." % _pct_entero(retumbar)) if retumbar > 0.0 else ""
		"lento_secundarios":
			return ("A los de alrededor, tiene una probabilidad base del %s de dejarlos Lentos." % _pct_entero(lento_secundarios)) if lento_secundarios > 0.0 else ""
		"extra_si_control":
			return ("Contra enemigos Aturdidos o Lentos, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_control)) if extra_si_control > 0.0 else ""
		"rompe_def":
			return (("Al que golpea" if forma_solo_primero else "Al del centro") + " le reduce la Defensa física en un %s durante %d turnos." % [_pct_entero(rompe_def), ROMPE_DEF_TURNOS]) if rompe_def > 0.0 else ""
		"gracia":
			return ("Al que deja Aturdido con un golpe le inflige además un %s del daño de ese golpe." % _pct_entero(gracia)) if gracia > 0.0 else ""
		"enraiza_si_ya_lento":
			return ("Al que ya iba Lento, tiene una probabilidad base del %s de dejarlo Enraizado durante 1 turno." % _pct_entero(enraiza_si_ya_lento)) if enraiza_si_ya_lento > 0.0 else ""
		"retrasa_si_lento":
			return ("Al que se queda Lento con ella le quita un %s de su barra de turno." % _pct_entero(retrasa_si_lento)) if retrasa_si_lento > 0.0 else ""
		"mareo_si_lento":
			return ("Cada Lento que causa le suma además %s a la barra de Aturdido." % _cargas_txt(mareo_si_lento)) if mareo_si_lento > 0 else ""
		"derriba_si_ya_lento":
			return ("Al que ya iba Lento le suma %s a la barra de Derribado; " % _cargas_txt(Combatant.CARGAS_POR_CONTROL)) + load("res://scripts/items/texto_control.gd").si_llena(StatusEffects.Id.DERRIBADO) + "." if derriba_si_ya_lento else ""
		"cojera":
			if not cojera:
				return ""
			var dc: Dictionary = StatusEffects.def(StatusEffects.Id.COJERA)
			return "Cada golpe que acierta le deja una acumulación de Cojera: su Velocidad se reduce en un %s por acumulación durante toda la pelea. Hasta un máximo de %d acumulaciones." % [
				_pct_entero(1.0 - float(dc.get("spd_mult", 1.0))), int(dc.get("max_stacks", 1))]
		"mareo_escudazo":
			return ("El golpe de escudo le suma %s a la barra de Aturdido." % _cargas_txt(mareo_escudazo)) if mareo_escudazo > 0 else ""
		"escudazo_mult":
			return ("El daño del golpe de escudo aumenta en un %s." % _pct_entero(escudazo_mult - 1.0)) if escudazo_mult > 1.0 else ""
		"derriba_escudazo":
			return ("Si ya estaba Aturdido o Lento, el golpe de escudo le suma %s a la barra de Derribado." % _cargas_txt(Combatant.CARGAS_POR_CONTROL)) if derriba_escudazo else ""
		"escudo_solo_golpe":
			return ("El golpe %d es el de escudo; los demás, de arma." % (escudo_solo_golpe + 1)) if escudo_solo_golpe >= 0 else ""
		"capa_pegados":
			return ("Mientras quien la usa queda cubierto, los aliados pegados a él bloquean además un %s de cada golpe." % _pct_entero(capa_pegados)) if capa_pegados > 0.0 else ""
		"rebota_cubierto":
			return ("Mientras quien la usa queda cubierto, cada golpe que para le quita un %s de su barra de turno al que se lo dio." % _pct_entero(rebota_cubierto)) if rebota_cubierto > 0.0 else ""
		"extra_si_derribado":
			return ("Contra enemigos Derribados, el daño que inflige aumenta en un %s." % _pct_entero(extra_si_derribado)) if extra_si_derribado > 0.0 else ""
		"avanza_tras_usar":
			return ("Al usarla, quien la usa avanza un %s de su barra de turno." % _pct_entero(avanza_tras_usar)) if avanza_tras_usar > 0.0 else ""
		"barra_al_rezagado":
			return ("Si deja Aturdido a alguien, el aliado al que más le falta para su turno avanza un %s de su barra de turno." % _pct_entero(barra_al_rezagado)) if barra_al_rezagado > 0.0 else ""
		"abre_guardia":
			return "El siguiente golpe de un aliado contra él no se puede esquivar." if abre_guardia else ""
		"recarga_si_aturde":
			return "Si deja Aturdido a alguien, vuelve a estar lista al instante. Se activa 1 vez por pelea." if recarga_si_aturde else ""
		"marca_crit":
			return ("Contra el Marcado, todos los aliados suman un %s a su probabilidad de crítico." % _pct_entero(marca_crit)) if marca_crit > 0.0 else ""
		"grito_cura":
			return ("Al gritar, cada uno del círculo recupera un %s de su vida máxima." % _pct_entero(grito_cura)) if grito_cura > 0.0 else ""
		"grito_no_solos":
			return "Los que tienen menos de la mitad de su vida máxima recuperan el doble." if grito_no_solos else ""
		"grito_barra":
			return ("Al gritar, cada uno del círculo avanza un %s de su barra de turno." % _pct_entero(grito_barra)) if grito_barra > 0.0 else ""
		"grito_rugido":
			return ("Al gritar, los enemigos del círculo pierden un %s de su barra de turno." % _pct_entero(grito_rugido)) if grito_rugido > 0.0 else ""
		"grito_energia":
			return ("Al gritar, cada uno del círculo recupera un %s de su energía máxima." % _pct_entero(grito_energia)) if grito_energia > 0.0 else ""
		"grito_aggro":
			return ("Durante %d turnos de quien la usa, los enemigos eligen a quien la usa %s veces más." % [GRITO_AGGRO_TURNOS, _num_txt_corto(grito_aggro)]) if grito_aggro > 0.0 else ""
		"grito_sin_miedo":
			return "Les quita el Miedo y, mientras dure la Fortaleza, no les puede entrar." if grito_sin_miedo else ""
		"grito_anima":
			return "Mientras dure su Fortaleza, el primer Aturdido que cause dura 1 turno más. Se activa 1 vez." if grito_anima else ""
		"grito_guerra":
			return ("Mientras dure su Fortaleza, sus golpes suman un %s a su probabilidad base de sumar cargas a la barra de Aturdido." % _pct_entero(grito_guerra)) if grito_guerra > 0.0 else ""
		"muro_castigo":
			return ("Mientras dure el Baluarte, quien golpea a un protegido (no a quien la usa) recibe un golpe del %s del Ataque físico de quien la usa, una vez por enemigo y turno suyo." % _pct_entero(muro_castigo)) if muro_castigo > 0.0 else ""
		"muro_castigo_mareo":
			return ("Cada Castigo le suma %s a la barra de Aturdido." % _cargas_txt(muro_castigo_mareo)) if muro_castigo_mareo > 0 else ""
		"muro_ojo":
			return ("Cada Castigo le quita además un %s de su barra de turno." % _pct_entero(muro_ojo)) if muro_ojo > 0.0 else ""
		"muro_castigo_todos":
			return "El Castigo también alcanza a quien golpea a quien la usa." if muro_castigo_todos else ""
		"muro_capa":
			return ("Los protegidos bloquean además un %s de cada golpe." % _pct_entero(muro_capa)) if muro_capa > 0.0 else ""
		"muro_no_cede":
			return "A los protegidos no se les puede empujar ni retrasar en la barra de turno." if muro_no_cede else ""
		"muro_brecha":
			return ("Si un protegido baja del %s de su vida, recupera un %s de su vida máxima (una vez por Muro)." % [
				_pct_entero(MURO_BRECHA_UMBRAL), _pct_entero(muro_brecha)]) if muro_brecha > 0.0 else ""
		"muro_hierro":
			return ("Los protegidos tienen un %s más de resistencia a estados." % _pct_entero(muro_hierro)) if muro_hierro > 0.0 else ""
		"pared_aturde":
			return ("Si el empujón lo estampa contra una pared, una roca u otro enemigo, tiene una probabilidad base del %s de sumarle 3 cargas a la barra de Aturdido." % _pct_entero(pared_aturde)) if pared_aturde > 0.0 else ""
		"aplastado":
			return ("El que queda estampado recibe además un %s del golpe." % _pct_entero(aplastado)) if aplastado > 0.0 else ""
		"choque_cadena":
			return ("Si lo estampa contra otro enemigo, ese recibe un %s del golpe y puede quedar Aturdido." % _pct_entero(choque_cadena)) if choque_cadena > 0.0 else ""
		"carne_cierra":
			return ("Con la Guardia de carne, cada golpe que recibe cura a quien la usa un %s de su vida máxima (una vez por enemigo y turno)." % _pct_entero(carne_cierra)) if carne_cierra > 0.0 else ""
		"carne_queda":
			return ("Al acabarse, quien la usa conserva un %s de la vida de más." % _pct_entero(carne_queda)) if carne_queda > 0.0 else ""
		"carne_capa":
			return "Si quien la usa defiende con ella puesta, una capa de bloqueo más, la de su escudo." if carne_capa else ""
		"carne_plantado":
			return "Mientras dura, no pueden empujar ni retrasar en la barra de turno a quien la usa." if carne_plantado else ""
		"carne_aggro":
			return ("Mientras dura, la probabilidad de que los enemigos elijan a quien la usa aumenta en un %s." % _pct_entero(carne_aggro - 1.0)) if carne_aggro > 0.0 else ""
		"carne_devuelve":
			return ("Mientras dura, quien golpea a quien la usa recibe un %s del daño que le ha hecho." % _pct_entero(carne_devuelve)) if carne_devuelve > 0.0 else ""
		"carne_sangre":
			return ("Mientras dura, el Ataque físico de quien la usa aumenta en un %s por cada golpe que recibe. Hasta un máximo de %d veces." % [_pct_entero(carne_sangre), CARNE_SANGRE_TOPE]) if carne_sangre > 0.0 else ""
		"carne_furia":
			return ("Al acabarse, el daño del siguiente ataque de quien la usa aumenta en un %s por cada golpe que recibió. Hasta un máximo de un %s." % [_pct_entero(carne_furia), _pct_entero(CARNE_FURIA_TOPE)]) if carne_furia > 0.0 else ""
		"carne_viva":
			return ("Mientras dura, cada turno suyo quien la usa se cura un %s de su vida máxima." % _pct_entero(carne_viva)) if carne_viva > 0.0 else ""
		"guardia_contra_aturde":
			return ("La respuesta de la postura tiene una probabilidad base del %s de sumarle 3 cargas a la barra de Aturdido." % _pct_entero(guardia_contra_aturde)) if guardia_contra_aturde > 0.0 else ""
		"guardia_contra_retrasa":
			return ("Cada respuesta de la postura lo retrasa un %s en la barra de turno." % _pct_entero(guardia_contra_retrasa)) if guardia_contra_retrasa > 0.0 else ""
		"guardia_baila":
			return ("Cada golpe que esquiva en la postura, quien la usa avanza un %s en su barra de turno." % _pct_entero(guardia_baila)) if guardia_baila > 0.0 else ""
		"guardia_aparta":
			return ("Cada golpe que esquiva en la postura, quien la usa se aparta %s del que le ataca." % casillas_txt(guardia_aparta)) if guardia_aparta > 0.0 else ""
		"guardia_lee":
			return ("Tras esquivar o parar en la postura, en su siguiente turno quien la usa tiene un %s más de crítico." % _pct_entero(guardia_lee)) if guardia_lee > 0.0 else ""
		"postura_barata":
			return ("Si en la postura nadie ha tocado a quien la usa, al acabar le devuelve un %s de lo que costó." % _pct_entero(postura_barata)) if postura_barata > 0.0 else ""
		"postura_larga":
			return ("La postura aguanta %d acción más de quien la usa." % postura_larga) if postura_larga > 0 else ""
		"abrigo_cargas":
			return ("Cada cubierto recibe %d acumulaciones: cada golpe que le llega gasta una y se encuentra una capa de bloqueo más (la de su escudo)." % abrigo_cargas) if abrigo_cargas > 0 else ""
		"abrigo_anima":
			return ("Cada carga que se gasta le devuelve al cubierto un %s de su energía máxima." % _pct_entero(abrigo_anima)) if abrigo_anima > 0.0 else ""
		"abrigo_ultima":
			return ("Al gastar su última carga, el cubierto se cura un %s de su vida máxima." % _pct_entero(abrigo_ultima)) if abrigo_ultima > 0.0 else ""
		"abrigo_def":
			return ("Defensa física de los cubiertos: +%s." % _pct_entero(abrigo_def - 1.0)) if abrigo_def > 0.0 else ""
		"abrigo_juntos":
			return ("La Defensa física de los cubiertos aumenta en un %s por cada aliado dentro. Hasta un máximo de %d aliados." % [_pct_entero(abrigo_juntos), ABRIGO_JUNTOS_TOPE]) if abrigo_juntos > 0.0 else ""
		"abrigo_limpia":
			return ("Quita %d estado malo a cada cubierto." % abrigo_limpia) if abrigo_limpia > 0 else ""
		"abrigo_detras":
			return ("Mientras dura, la probabilidad de que los enemigos elijan a quien la usa aumenta en un %s." % _pct_entero(abrigo_detras - 1.0)) if abrigo_detras > 0.0 else ""
		"abrigo_filas":
			return "Al acabarse, cada cubierto queda en guardia hasta su siguiente turno." if abrigo_filas else ""
		"esc_pct":
			return ("Cada ataque detrás es un ataque básico que inflige un %s de su daño." % _pct_entero(esc_pct)) if esc_pct > 0.0 else ""
		"esc_usos":
			return ("Acumulaciones de Respaldo: %d → %d." % [antes.esc_usos if antes.esc_usos > 0 else int(StatusEffects.def(StatusEffects.Id.ESCOLTA).get("usos", 5)), esc_usos]) if esc_usos > 0 else ""
		"esc_recibe":
			return ("Quien la usa recibe un %s del daño que le infligen al aliado al que escolta." % _pct_entero(esc_recibe)) if esc_recibe > 0.0 else ""
		"esc_guardia":
			return "Si quien la usa defiende, el aliado al que escolta para con una capa de bloqueo de la mitad de la suya." if esc_guardia else ""
		"esc_anima":
			return ("Cada golpe que recibe por él devuelve a quien la usa un %s de su energía máxima." % _pct_entero(esc_anima)) if esc_anima > 0.0 else ""
		"esc_tierra":
			return "Si el aliado al que escolta baja del 30 % de su vida máxima, quien la usa recibe entero el siguiente golpe que iba a recibir ese aliado. Se activa 1 vez." if esc_tierra else ""
		"esc_remate":
			return ("Si su ataque deja al enemigo con un estado malo, el daño de su ataque detrás aumenta en un %s." % _pct_entero(esc_remate)) if esc_remate > 0.0 else ""
		"esc_doble":
			return "Detrás de sus habilidades (no de sus básicos) entras dos veces." if esc_doble else ""
		"esc_dos":
			return ("Hasta el turno de quien la usa, el daño que los dos infligen al enemigo recién golpeado aumenta en un %s." % _pct_entero(esc_dos)) if esc_dos > 0.0 else ""
		"esc_jura":
			return "Si cae el aliado al que escolta, quien la usa queda con la Promesa rota durante 3 turnos." if esc_jura else ""
		"muro_coraza_cargas", "muro_coraza_v":
			return ("Al plantarse, quien la usa gana %d acumulaciones de Coraza alzada: cada golpe que recibe gasta una y recibe un %s menos de daño." % [
				muro_coraza_cargas, _pct_entero(muro_coraza_v)]) if muro_coraza_cargas > 0 else ""
		"muro_rehace":
			return "Cada turno suyo con el Muro, quien la usa recupera una acumulación de coraza. Hasta un máximo de las que tenía al principio." if muro_rehace else ""
		"muro_pinchos":
			return ("Cada acumulación que se gasta, el que ha golpeado a quien la usa recibe un %s de su Defensa física como daño." % _pct_entero(muro_pinchos)) if muro_pinchos > 0.0 else ""
		"muro_dos":
			return "Cubre a dos: al aliado elegido y al aliado más cercano a él." if muro_dos else ""
		"muro_relevo":
			return "Cuando el Muro se acaba o se rompe, los que cubría ganan Baluarte durante 2 turnos." if muro_relevo else ""
		"muro_inamovible":
			return "Mientras cubre, no pueden empujar ni retrasar en la barra de turno a quien la usa." if muro_inamovible else ""
		"muro_no_cae":
			return "Mientras cubre, el primer golpe que tumbaría a quien la usa le deja a 1 de vida." if muro_no_cae else ""
		"prov_castigo":
			return ("Mientras provoca, quien golpea a quien la usa recibe un %s de su Defensa física como daño (una vez por enemigo y turno)." % _pct_entero(prov_castigo)) if prov_castigo > 0.0 else ""
		"prov_ira":
			return ("Mientras provoca, el daño de su siguiente ataque aumenta en un %s por cada golpe que recibe. Hasta un máximo de un %s." % [_pct_entero(prov_ira), _pct_entero(PROV_IRA_TOPE)]) if prov_ira > 0.0 else ""
		"prov_espinas":
			return ("Mientras provoca, quien golpea a quien la usa tiene un %s de quedar Débil durante 2 turnos." % _pct_entero(prov_espinas)) if prov_espinas > 0.0 else ""
		"prov_escapa":
			return ("Quien ataca a quien la usa provocado o retado pierde un %s de su barra de turno." % _pct_entero(prov_escapa)) if prov_escapa > 0.0 else ""
		"prov_peso":
			return ("Mientras provoca, la probabilidad de que los enemigos ataquen a quien la usa pasa de ser 4 veces mayor a %s veces mayor." % String.num(prov_peso, 1).replace(".", ",").trim_suffix(",0")) if prov_peso > 0.0 else ""
		"duelo":
			return "Reta a uno solo, el más cercano: solo puede atacar a quien la usa." if duelo else ""
		"duelo_entre":
			return ("El daño que inflige al retado aumenta en un %s." % _pct_entero(duelo_entre)) if duelo_entre > 0.0 else ""
		"duelo_mirada":
			return ("El retado hace un %s menos de daño." % _pct_entero(duelo_mirada)) if duelo_mirada > 0.0 else ""
		"se_aparta":
			return ("Tras el golpe, quien la usa se aparta %s de quien ha golpeado." % casillas_txt(se_aparta)) if se_aparta > 0.0 else ""
		"cubre_al_lado":
			return "Mientras dure la guardia en la que deja a quien la usa, recibe él los golpes dirigidos al aliado que tenga pegado." if cubre_al_lado else ""
		"extra_contra_grandes":
			return ("El daño que inflige a jefes, mutantes y enemigos grandes aumenta en un %s." % _pct_entero(extra_contra_grandes)) if extra_contra_grandes > 0.0 else ""
		"atraviesa_uno":
			return ("Atraviesa al primero y alcanza también al siguiente de la línea con un %s del daño." % _pct_entero(atraviesa_uno)) if atraviesa_uno > 0.0 else ""
		"estado_golpe_tras_acierto":
			return "Ese estado solo lo causa a quien le aciertan los dos tajos." if estado_golpe_tras_acierto else ""
		"inercia":
			return ("Por cada enemigo al que le aciertan los dos tajos, el daño del siguiente ataque de quien la usa aumenta en un %s. Hasta un máximo de un %s." % [_pct_entero(inercia), _pct_entero(inercia * 5.0)]) if inercia > 0.0 else ""
		"buey_firme":
			return "Mientras quien la usa tiene la postura, ya no recibe más daño." if buey_firme else ""
		"buey_esquiva":
			return ("Mientras quien la usa tiene la postura, su probabilidad de esquivar aumenta en un %s." % _pct_entero(buey_esquiva)) if buey_esquiva > 0.0 else ""
		"buey_paciencia":
			return ("Por cada golpe que recibe en la postura, el daño de la forma del buey de quien la usa aumenta en un %s. Hasta un máximo de 3 veces." % _pct_entero(buey_paciencia)) if buey_paciencia > 0.0 else ""
		"buey_mirada":
			return ("Al ponerse en la postura, tiene una probabilidad base del %s de sumar 3 cargas a la barra de Miedo de los enemigos de cerca; si es esta postura la que la llena, quedan con Miedo durante 1 turno." % _pct_entero(buey_mirada)) if buey_mirada > 0.0 else ""
		"buey_coste":
			return ("La forma del buey de quien la usa cuesta un %s menos de energía." % _pct_entero(buey_coste)) if buey_coste > 0.0 else ""
		"buey_salpica":
			return ("La forma del buey de quien la usa también inflige a los enemigos pegados a su objetivo un daño equivalente al %s del que le inflige a él." % _pct_entero(buey_salpica)) if buey_salpica > 0.0 else ""
		"buey_usos":
			return ("La postura vale para %d habilidades seguidas." % buey_usos) if buey_usos > 1 else ""
		"juramento_a_todos":
			return "Los aliados del círculo también reciben el Juramento." if juramento_a_todos else ""
		"juramento_def":
			return ("La Defensa física del Juramento sube un %s." % _pct_entero(juramento_def - 1.0)) if juramento_def > 0.0 else ""
		"juramento_firmes":
			return "Con el Juramento no se puede quedar Aturdido." if juramento_firmes else ""
		"juramento_filas":
			return ("Por cada aliado dentro del círculo, la Defensa física de quien la usa sube un %s." % _pct_entero(juramento_filas)) if juramento_filas > 0.0 else ""
		"juramento_aguante":
			return ("Cada golpe que recibe con el Juramento devuelve a quien la usa un %s de su energía máxima." % _pct_entero(juramento_aguante)) if juramento_aguante > 0.0 else ""
		"juramento_cura":
			return ("Los del círculo se curan un %s de su vida máxima." % _pct_entero(juramento_cura)) if juramento_cura > 0.0 else ""
		"juramento_limpia":
			return "Quita un estado malo a cada uno del círculo." if juramento_limpia > 0 else ""
		"juramento_piel":
			return "Con el Juramento, los estados que le ponen duran 1 turno menos (nunca menos de 1)." if juramento_piel else ""
		"voz_ataque":
			return ("La Voz de mando da también un %s más de Ataque físico y de Ataque mágico." % _pct_entero(voz_ataque)) if voz_ataque > 0.0 else ""
		"voz_liderazgo":
			return ("Por cada aliado que recibe la Voz de mando, tras cada golpe de quien la usa un %s de ese daño entra además como daño verdadero (no lo para nada) mientras dure." % _pct_entero(voz_liderazgo)) if voz_liderazgo > 0.0 else ""
		"voz_penetra":
			return ("Con la Voz de mando, ignoran un %s de la Defensa física." % _pct_entero(voz_penetra)) if voz_penetra > 0.0 else ""
		"voz_limpia":
			return "Quita un estado malo al azar a cada uno que la recibe." if voz_limpia else ""
		"voz_bandera":
			return "Los aliados que estén cerca de quien la usa reciben la mitad de su daño verdadero de Liderazgo." if voz_bandera else ""
		"voz_miedo":
			return ("Tiene una probabilidad base del %s de sumar 3 cargas a la barra de Miedo de los enemigos de cerca; si es esta habilidad la que la llena, quedan con Miedo durante 1 turno." % _pct_entero(voz_miedo)) if voz_miedo > 0.0 else ""
		"voz_al_lento":
			return ("El aliado con la barra de turno más atrasada avanza un %s de golpe." % _pct_entero(voz_al_lento)) if voz_al_lento > 0.0 else ""
		"orden_rapida":
			return ("El siguiente turno de quien la usa llega un %s antes." % _pct_entero(orden_rapida)) if orden_rapida > 0.0 else ""
	return ""


# [tipo, radio, apertura] de la huella que dice la ficha, o la deducida (como CombatFormas.de_habilidad). tipo -1 = un
# solo objetivo (sin forma que contar).
func _forma_para_texto() -> Array:
	var t: int = forma
	var r: float = forma_radio
	var ap: float = forma_apertura
	if t < 0:
		if not es_area() or area_max <= 1 or area_max >= 99:
			return [-1, 0.0, 0.0]
		if area_modo == AreaModo.BARRIDO:
			return [2, maxf(_R_BASE + _PASO_RADIO * float(area_max - 1), _R_BASE), _APERTURA_BASE]
		return [1, _R_BASE + _PASO_RADIO * float(area_max - 1), 0.0]
	if t == 0:
		return [-1, 0.0, 0.0]
	return [t, r if r > 0.0 else _R_BASE, ap if ap > 0.0 else _APERTURA_BASE]


# «Forma: cono · 2 casillas · 120° · delante». "" si pega a uno solo.
func _forma_txt(de_enemigo: bool) -> String:
	var f: Array = _forma_para_texto()
	var t: int = int(f[0])
	if t < 0:
		return ""
	# A UN ALIADO (la Escolta, el Muro): la huella solo sirve para elegirlo; no es un area.
	if forma_a_aliados and objetivo_aliado == Objetivo.ALIADO:
		if forma_apunte == 3 and forma_rango > 0.0:
			return "Forma: un aliado · hasta %s." % casillas_txt(forma_rango)
		return "Forma: un aliado."
	var partes: Array = [_NOMBRE_FORMA[t]]
	match t:
		1:
			partes.append("%s de radio" % casillas_txt(float(f[1])))
		2:
			partes.append(casillas_txt(float(f[1])))
			partes.append("%d°" % roundi(float(f[2])))
		3:
			partes.append("%s de largo" % casillas_txt(float(f[1])))
		4:
			partes.append("%s de lado" % casillas_txt(float(f[1])))
	# DONDE CAE. El cono y la linea salen siempre de quien la usa.
	var donde: String = ""
	if t == 2 or t == 3:
		donde = "delante"
	elif forma_apunte == 2 or (forma_apunte < 0 and forma_desde_quien_ataca):
		donde = "a su alrededor" if de_enemigo else "alrededor de quien la usa"
	elif forma_apunte == 1:
		donde = "delante"
	elif forma_apunte == 3:
		donde = ("donde apunte, hasta %s" % casillas_txt(forma_rango)) if forma_rango > 0.0 \
			else "donde apunte, al alcance de su arma"
	elif forma_apunte == 0:
		donde = "sobre un objetivo" if de_enemigo else "sobre un enemigo"
	if donde != "":
		partes.append(donde)
	return "Forma: " + " · ".join(partes) + "."


# «como Daño Físico», «como Daño Mágico de Oscuridad».
func _tipo_txt(de_enemigo: bool, quien = null) -> String:
	var elem: int = elemento_de_arma(quien)
	if de_enemigo:
		elem = elemento_golpe if elemento_golpe >= 0 else Elementos.Elemento.NINGUNO
	var t: String = "como Daño %s" % ("Mágico" if es_magico else "Físico")
	if elem != Elementos.Elemento.NINGUNO:
		t += " de %s" % Elementos.nombre(elem)
	return t


# Una cifra suelta para listas: «un 130 % (52)», «un 130 %» o «52».
static func cifra_txt(f: float, ref: float) -> String:
	if _solo_numero(ref):
		return num_txt(f * ref)
	if ref > 0.0 and modo_cifras == ModoCifras.LOS_DOS:
		return "un %s (%s)" % [_pct_txt(f), num_txt(f * ref)]
	return "un " + _pct_txt(f)


# Lo que inflige, entero: «un 200 % (48) del Ataque de quien la usa como Daño Físico» o, en modo numero, «48 de Daño
# Físico». 'base' = «del Ataque de quien la usa»; 'tipo' = «como Daño Físico».
static func cuanto_txt(f: float, ref: float, base: String, tipo: String) -> String:
	if _solo_numero(ref):
		return "%s %s" % [num_txt(f * ref), tipo.replace("como Daño", "de Daño")]
	return "%s %s %s" % [cifra_txt(f, ref), base, tipo]


# Varias cifras seguidas (tramos, cuñas): «un 130 %, un 97,5 % y un 65 % del Ataque de quien la usa como Daño Físico» o
# «52, 39 y 26 de Daño Físico».
static func lista_cuanto_txt(fs: Array, ref: float, base: String, tipo: String) -> String:
	var partes: Array = []
	for f in fs:
		partes.append(cifra_txt(float(f), ref))
	var y_txt: String = partes[0] if partes.size() == 1 else "%s y %s" % [", ".join(partes.slice(0, partes.size() - 1)), partes[-1]]
	if _solo_numero(ref):
		return "%s %s" % [y_txt, tipo.replace("como Daño", "de Daño")]
	return "%s %s %s" % [y_txt, base, tipo]


# LA FRASE DEL DAÑO (y la de a quien). Varias lineas si hace falta.
func _dano_txt(manos: int, de_enemigo: bool, quien = null) -> Array:
	var l: Array = []
	var rec: String = "objetivo" if de_enemigo else "enemigo"
	var g: String = _golpes_txt(manos)
	var escudo_todo: bool = escudo_desde_golpe == 0
	var k: float = StatsMath.ESCUDO_DEF_A_ATAQUE if escudo_todo else 1.0
	var base: String = _base_txt(de_enemigo, escudo_todo)
	var tipo: String = _tipo_txt(de_enemigo, quien)
	var ref: float = _ref_de(quien, escudo_todo)
	var f: Array = _forma_para_texto()
	var t: int = int(f[0])
	var del_f: String = _DEL_FORMA[t] if t > 0 else "del área"
	var huella: bool = forma >= 0 and forma_apunte >= 0
	var pct: float = dano_mult * k
	var a_quien: String = "a un %s" % rec
	var cada: String = ""          # lo que va despues ("y un 50 % ... a los del resto")
	# Lo de los de detras / el resto, en la misma moneda (en modo numero, solo el numero).
	var resto := func(fr: float) -> String:
		return num_txt(fr * ref) if _solo_numero(ref) else "%s %s" % [cifra_txt(fr, ref), base]
	if t > 0 and huella:
		if forma_solo_primero:
			a_quien = "solo al primer %s que encuentra" % rec
		elif atraviesa:
			a_quien = "al primer %s que cruza" % rec
			var tope: String = ""
			if area_max > 0 and area_max < 99:
				tope = " (hasta %d %ss en total)" % [area_max, rec]
			cada = " y %s a los que van detrás%s" % [resto.call(pct * area_secundario), tope]
		elif avance and forma_reparte and num_golpes_max(manos) > 1:
			a_quien = "a los %ss que cruza al avanzar, repartidos en el orden en que los cruza" % rec
			pct *= forma_escala
		elif forma_reparte and num_golpes_max(manos) > 1:
			a_quien = "a un solo %s %s, por turnos, del más cercano al centro al más lejano" % [rec, del_f]
			pct *= forma_escala
		elif forma_nucleo > 0.0:
			a_quien = "a todos los %ss del centro (%s de radio)" % [rec, casillas_txt(forma_nucleo)]
			cada = " y %s a los del resto %s" % [resto.call(pct * area_secundario), del_f]
		elif forma_tramos > 1:
			a_quien = "a todos los %ss %s" % [rec, del_f]
		elif forma_a_aliados:
			a_quien = "a todos los aliados %s" % del_f
			pct *= forma_escala
		else:
			a_quien = "a todos los %ss %s" % [rec, del_f]
			pct *= forma_escala
	if forma_tramos > 1 and huella and t > 0 and not forma_reparte and forma_nucleo <= 0.0 and not forma_solo_primero \
			and not atraviesa:
		# Con tramos no hay UN porcentaje: «Inflige a todos los enemigos del cono un 130 %, un 97,5 % y un 65 % del Ataque
		# de quien la usa como Daño Físico, de cerca a lejos.»
		var fs: Array = []
		for i in forma_tramos:
			fs.append(dano_mult * k * maxf(0.0, forma_escala - forma_tramo_baja * float(i)))
		var frase: String = "%s %s, de cerca a lejos" % [a_quien, lista_cuanto_txt(fs, ref, base, tipo)]
		if g == "1":
			l.append("Inflige %s." % frase)
		else:
			l.append("Da %s golpes; cada uno inflige %s." % [g, frase])
	elif g == "1":
		l.append("Inflige %s %s%s." % [cuanto_txt(pct, ref, base, tipo), a_quien, cada])
	else:
		l.append("Da %s golpes; cada uno inflige %s %s%s." % [g, cuanto_txt(pct, ref, base, tipo), a_quien, cada])
	if not huella:
		var at: String = _area_txt(rec)
		if at != "":
			l.append(at)
		elif redirige_al_morir and num_golpes_max(manos) > 1:
			l.append("Si el %s cae antes, los golpes que quedan saltan a otros %ss." % [rec, rec])
	if escudo_desde_golpe > 0:
		var ref_e: float = _ref_de(quien, true)
		l.append("Del %d.º golpe en adelante golpea con el escudo: esos golpes infligen %s." % [
			escudo_desde_golpe + 1, cuanto_txt(dano_mult * StatsMath.ESCUDO_DEF_A_ATAQUE, ref_e,
			_base_txt(de_enemigo, true), _tipo_txt(de_enemigo, quien))])
	return l


# LA IMBUICION que lleva puesta 'quien' (un Combatant, en la pelea): su linea al final, con SU porcentaje. Es MAGICA:
# sale del Ataque crudo y va contra la Defensa magica (StatsMath.resolve_attack).
static func imbuicion_txt(quien) -> String:
	if quien == null or not (quien is Object) or quien.get("imbue_usos") == null:
		return ""
	if int(quien.imbue_usos) <= 0 or int(quien.imbue_elemento) == Elementos.Elemento.NINGUNO or float(quien.imbue_pct) <= 0.0:
		return ""
	var vistos = quien.get("ataques_vistos")
	var ref: float = float(vistos[0]) if vistos is Array and not vistos.is_empty() \
		else (float(quien.atk()) if quien.has_method("atk") else 0.0)
	var e: String = "un elemento al azar" if bool(quien.get("imbue_prisma")) else Elementos.nombre(int(quien.imbue_elemento))
	var que: String = "prismática" if bool(quien.get("imbue_prisma")) else "de %s" % e
	return "Por su imbuición %s, cada golpe inflige además %s." % [que,
		cuanto_txt(float(quien.imbue_pct), ref, "del Ataque físico de quien la usa", "como Daño Mágico de %s" % e)]


# «Invoca 1 Apagaluces pequeño.» / «Invoca 2 slimes al azar entre: Slime de fuego, Slime de agua.» (lo que saca de verdad,
# de invoca_pool; antes «Invoca 1 ayudante»).
func _invoca_txt() -> String:
	var nombres: Array = []
	for ed in invoca_pool:
		if ed != null and ed.get("enemy_name") != null and not nombres.has(String(ed.enemy_name)):
			nombres.append(String(ed.enemy_name))
	var n: int = invoca_cantidad
	if nombres.is_empty():
		return "Invoca %d aliado%s." % [n, "" if n == 1 else "s"]
	if nombres.size() == 1:
		return "Invoca %d %s." % [n, nombres[0]] if n == 1 else "Invoca %d: %s." % [n, nombres[0]]
	return "Invoca %d al azar entre: %s." % [n, _y(nombres)]


# Los estados que aplica, agrupados por A QUIEN van. Mismo criterio que SpellData._texto_estados.
func _texto_estados(manos: int = 1, de_enemigo: bool = false) -> String:
	var al_rival: Array = []      # _efecto_partes
	var a_los_mios: Array = []
	var por_crit: Array = []       # los que SOLO salen si el golpe critea (a.solo_crit)
	for a in efectos:
		if a == null or int(a.estado) < 0 or int(a.solo_fase_luna) >= 0:
			continue   # (los de una fase de la luna van aparte: _texto_fases_luna)
		var e: Array = _efecto_partes(a)
		if bool(a.solo_crit):
			por_crit.append(e)
		elif a.en_objetivo:
			al_rival.append(e)
		else:
			a_los_mios.append(e)

	# "CADA GOLPE" cambia por completo lo que significa el porcentaje: un 22 % en una habilidad
	# de 6 tajos no es un 22 %, es casi seguro. Sin esto el numero engaña.
	var multi: bool = num_golpes_max(manos) > 1
	var por_golpe: bool = efectos_por_golpe and multi
	var rec: String = "objetivo" if de_enemigo else "enemigo"
	var en_area: bool = (es_area() or int(_forma_para_texto()[0]) > 0) and not forma_solo_primero
	var quien_r: String = ("cada %s alcanzado" % rec) if en_area else ("ese %s" % rec)

	var out: Array = []
	if not al_rival.is_empty():
		var sujeto: String = "Cada golpe tiene" if por_golpe else "Tiene"
		out.append(_frase_causar(sujeto, al_rival, quien_r))
	if not a_los_mios.is_empty():
		var grupo: bool = _algun_efecto_al_grupo()
		var quien_m: String = "quien la usa"   # (12/12) va en medio de la frase: «Aumenta el Ataque de quien la usa…»
		if grupo:
			quien_m = "todos los aliados"
			if forma_a_aliados and int(_forma_para_texto()[0]) > 0:
				quien_m += " " + _DEL_FORMA[int(_forma_para_texto()[0])]
		elif de_enemigo:
			quien_m = ""   # «Aumenta su Ataque...»: el nombre ya sale en la ficha
		var nombrados: Array = []
		for e in a_los_mios:
			var p: int = int(e[0])
			var conp: String = "" if p >= 100 else " (con un %d %% de probabilidad)" % p
			# Los que solo cambian stats, como HSR: «Aumenta la Velocidad de quien la usa en un 25 % durante 2 turnos.»
			# (12/12, el jefe: "lo suyo es decir que mete ese efecto y luego decir que es lo que hace, abajo"): el estado va por su
			# NOMBRE; lo que hace lo explica el bloque de debajo (efectos_al_final.gd). Antes: «Aumenta el Ataque de…».
			var st: String = ""
			if st != "" and int(e[6]) <= 1:
				out.append(_mayus(st) + String(e[5]) + conp + ".")
			else:
				nombrados.append("%s%s%s" % [e[1], e[2], conp])
		if not nombrados.is_empty():
			if not grupo and objetivo_aliado == Objetivo.ALIADO and not sigue_al_aliado:   # (16/12) va al que eliges, no a ti
				out.append("Otorga a un aliado %s." % _y(nombrados))
			elif grupo:
				out.append("Otorga a %s %s." % [quien_m, _y(nombrados)])
			else:
				out.append(("Obtiene %s." if de_enemigo else "Quien la usa obtiene %s.") % _y(nombrados))
	# Los de critico van en su PROPIA frase, con la condicion delante.
	if not por_crit.is_empty():
		out.append(_frase_causar("Si el golpe es crítico, además tiene", por_crit, quien_r))
	return "\n".join(out)


# «Tiene un 55 % de probabilidad base de causar Sangrado a ese enemigo durante 3 turnos.» Los que solo bajan stats, como
# HSR: «...de reducir el Ataque de cada enemigo alcanzado en un 20 % durante 3 turnos». Varios, en la misma frase: «y un
# 60 % de reducir su Velocidad en un 25 % durante 3 turnos».
func _frase_causar(sujeto: String, lista: Array, quien: String) -> String:
	var trozos: Array = []
	# Si todos son de stats y duran lo mismo, la duracion va una vez al final (no «durante 3 turnos y ... durante 3 turnos»).
	var junta: bool = lista.size() > 1
	for e in lista:
		if int(e[6]) > 1 or StatusEffects._TTextosEstado._bonus(int(e[3]), float(e[4]), 1.0).is_empty() or String(e[5]) != String(lista[0][5]):
			junta = false
	for k in lista.size():
		var e: Array = lista[k]
		# (12/12, el jefe: "lo suyo es decir que mete ese efecto y luego decir que es lo que hace, abajo"): el estado va por su
		var st: String = ""
		var accion: String
		if st != "":
			accion = st + ("" if junta else String(e[5]))
		else:
			var a_q: String = quien if k == 0 else ("ese mismo" if quien.begins_with("ese") else "cada uno")
			if StatusEffects.es_control(int(e[3])):   # (12/12) los controles van por cargas (texto_control.gd)
				accion = load("res://scripts/items/texto_control.gd").accion(int(e[3]), a_q, String(e[5]), int(e[6]))
			else:
				accion = "causar %s a %s%s" % [e[1], a_q, e[2]]
		if k == 0:
			trozos.append("un %d %% de probabilidad base de %s" % [int(e[0]), accion])
		else:
			trozos.append("un %d %% de %s" % [int(e[0]), accion])
	if trozos.size() == 1:
		return "%s %s." % [sujeto, trozos[0]]
	return "%s %s%s %s%s." % [sujeto, ", ".join(trozos.slice(0, trozos.size() - 1)), ", y" if String(trozos[0]).contains(";") else " y", trozos[-1],
		("," + String(lista[0][5])) if junta else ""]


# (20/11, el Cazador lunar) LO QUE HACE SEGUN LA FASE DE LA LUNA en que la lanza: una linea por fase, en su orden.
func _texto_fases_luna(de_enemigo: bool) -> Array:
	var out: Array = []
	var en_area: bool = (es_area() or int(_forma_para_texto()[0]) > 0) and not forma_solo_primero
	var rec: String = "objetivo" if de_enemigo else "enemigo"
	var quien_r: String = ("cada %s alcanzado" % rec) if en_area else ("ese %s" % rec)
	for f in FASES_LUNA_TXT.size():
		var lista: Array = []
		for a in efectos:
			if a != null and int(a.estado) >= 0 and int(a.solo_fase_luna) == f and a.en_objetivo:
				lista.append(_efecto_partes(a))
		if not lista.is_empty():
			out.append(_frase_causar("En %s, tiene" % FASES_LUNA_TXT[f], lista, quien_r))
		if robo_vida > 0.0 and robo_vida_fase == f:
			out.append("En %s, %sse cura un %s del daño que hace." % [FASES_LUNA_TXT[f],
				"" if de_enemigo else "Quien la usa ", _pct_txt(robo_vida)])
	return out


# UN estado que aplica, en piezas: [probabilidad en %, nombre, " durante 3 turnos (Ataque +25 %)"].
func _efecto_partes(a) -> Array:
	var id_est: int = int(a.estado)
	var nom: String = String(StatusEffects.def(id_est).get("nombre", "?"))
	# Varias de una tirada, en el propio nombre (06/11, el jefe: "suma 2 acumulaciones de una vez" sonaba mal): "causar
	# 2 acumulaciones de Pegajoso al objetivo".
	if int(a.stacks) > 1:
		nom = "%d acumulaciones de %s" % [int(a.stacks), nom]
	var turnos: int = int(a.turns) if int(a.turns) > 0 else int(StatusEffects.def(id_est).get("turns", 0))
	if turnos > 0:   # (12/12) lo que alarga el arbol va DENTRO de la frase (efectos_hab.gd suma lo mismo al ponerlo)
		turnos += efectos_turnos_enemigo if a.en_objetivo else efectos_turnos_extra
		if a.en_objetivo and clav_tiron and id_est == StatusEffects.Id.SANGRADO:
			turnos += TIRON_SANGRA
	var det: String = ""
	if turnos > 0:
		det += " durante %d turno%s" % [turnos, "" if turnos == 1 else "s"]
	# (12/12, el jefe: "¿esto es real?") los que se gastan por USOS (la Escolta: una por entrada, muertes.gd) se acaban al
	# gastarlos aunque les sobren turnos: se dice. Mas entradas (esc_usos) lo cambia.
	var usos: int = int(StatusEffects.def(id_est).get("usos", 0))
	if id_est == StatusEffects.Id.ESCOLTA and esc_usos > 0:
		usos = esc_usos
	if usos > 0 and not a.en_objetivo:   # (12/12, el jefe: "hay que especificar la realidad"): dura lo que sus usos
		if id_est == StatusEffects.Id.ESCOLTA:
			# (12/12, el jefe: "que es 5 entradas... explica que hace"; nombre elegido: Respaldo) muertes.gd: cada ataque
			# del escoltado gasta una y entra detras con un BASICO por esc_pct (o el seguimiento_pct de la ficha)
			var pct_r: float = esc_pct if esc_pct > 0.0 else float(StatusEffects.def(id_est).get("seguimiento_pct", 0.75))
			det = (" y %d acumulaciones de Respaldo. Cada vez que el aliado al que escolta ataca, quien la usa gasta una acumulación y ataca "
				+ "justo detrás con un ataque básico que inflige un %s de su daño. Cuando se le acaban o pasan %d turnos, la "
				+ "Escolta se acaba") % [usos, _pct_entero(pct_r), turnos]
		elif id_est == StatusEffects.Id.OPORTUNISTA:
			# (12/12) como la Escolta: muertes.gd. Entra detras de CUALQUIER aliado que golpee a un enemigo a su alcance,
			# aparece a la espalda de ese enemigo y le da un basico por seguimiento_pct con crit_extra de critico.
			var dO: Dictionary = StatusEffects.def(id_est)
			det = (" y %d acumulaciones de Ocasión. Cada vez que un aliado golpea a un enemigo que esté a %s o menos de quien la "
				+ "usa, quien la usa gasta una acumulación, aparece a la espalda de ese enemigo y le da un ataque básico que inflige "
				+ "un %s de su daño, con un %s más a su probabilidad de crítico. Cuando se le acaban o pasan %d turnos, el Ojo de "
				+ "oportunista se acaba") % [usos, casillas_txt(float(dO.get("alcance_mapa", 150.0))),
				_pct_entero(float(dO.get("seguimiento_pct", 0.75))), _pct_entero(float(dO.get("crit_extra", 0.3))), turnos]
		elif id_est == StatusEffects.Id.GUARDIA_BUEY:   # se gasta con su siguiente ataque (acciones.gd, espada_larga_hab.gd)
			det = " hasta su siguiente ataque, como máximo durante %d turnos" % turnos
		else:
			det = " durante %d uso%s, como máximo durante %d turnos" % [usos, "" if usos == 1 else "s", turnos]
	var extras: Array = []
	# (12/12, el jefe: "no es necesario decir que cojones hace cada efecto en la habilidad"): el estado va por su nombre,
	# como HSR. Solo los que cambian una stat llevan su cuanto (guia, regla 1: «Fortaleza durante 3 turnos (Ataque +25 %)»).
	# (12/12) tampoco el cuanto de los de stats: va en el bloque de debajo con el numero de esta habilidad
	var durante: String = det
	if not extras.is_empty():
		det += " (%s)" % "; ".join(extras)
	return [roundi(prob_de_efecto(a) * 100.0), nom, det, id_est, mult_de_efecto(a), durante, int(a.stacks)]


# (12/12, guia 1b: el daño sale de la stat) «un 66 % del Ataque de quien la usa como Daño Físico»: 'frac' del daño de UN golpe de
# esta habilidad (dano_mult), con las mismas cuentas que la frase del daño (_dano_txt).
func _ataque_txt(frac: float) -> String:
	var escudo_todo: bool = escudo_desde_golpe == 0
	var k: float = StatsMath.ESCUDO_DEF_A_ATAQUE if escudo_todo else 1.0
	return "%s %s %s" % [cifra_txt(dano_mult * k * frac, 0.0), _base_txt(false, escudo_todo), _tipo_txt(false)]
