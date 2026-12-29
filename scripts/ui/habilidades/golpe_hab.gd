# ============================================================
# EL GOLPE DE LA HABILIDAD: detonar y resolver cada golpe
# (tema de combat_habilidades.gd: combat.habilidades.golpe_hab; llega a el por _hab)
# ============================================================
extends RefCounted
const _TGestosSdf = preload("res://scripts/fx/gestos_sdf.gd")   # (27/12) el gesto de los personajes nuevos

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


var _semilla_mun: int = 0
var _golpes_mun: Array = []   # [{c, evadido}]


# DESANGRAR: todo lo que le quedaba por hacer a ese estado, de golpe, y se le quita. Devuelve el daño hecho.
static func detonar(objetivo: Combatant, estado: int) -> float:
	return objetivo.detonar_estado(estado) if objetivo != null else 0.0


func _resolver_golpe_hab(ab: AbilityData, objetivo: Combatant, i: int, manos: int,
		escala: float, etq: String, m_golpe: float) -> Dictionary:
	# (07/10) EL ESCUDO DE SUBDITOS del Rey tirano: un golpe a EL SOLO (sin area) puede comerselo un subdito suyo.
	if not ab.es_area() and (ab.forma < 0 or ab.forma == CombatFormas.Tipo.PUNTO):
		objetivo = _pantalla.pasivas_mult.escudo_subdito(objetivo, _pantalla._player)
		# (09/11) el Muro del florecido: a un enemigo cubierto le llega al que le cubre (solo a uno, como contra ti)
		objetivo = _pantalla.pasivas_mult.cobertura_enemiga(objetivo)
	# (09/11) Y si el enemigo defiende o esta en guardia (tu personaje florecido), lo para.
	var def_e: bool = _pantalla.pasivas_mult.enemigo_defiende(objetivo, _pantalla._player)
	# 'c' = a QUIEN fue este golpe. Lo necesita el log para decir el reparto por enemigo (mismo
	# campo que usan los resultados de hechizo, ver _log_hechizo). 'm_golpe' = el multiplicador que
	# le toca a ESTE golpe segun el plan (mano principal/segunda del dual, o arma/escudo).
	var r := {"c": objetivo, "i": i, "dmg": 0.0, "imbue": 0.0, "mult_imbue": 1.0, "crit": false,
		"evaded": false, "mana": 0.0, "conecto": false, "estados": [], "linea": "",
		"robado": 0.0}
	# Los golpes DE ESCUDO pegan con tu DEFENSA, no con tu arma (ver AbilityData.escudo_desde_golpe).
	# En Guardia rota / Aplastamiento eso significa que el golpe 0 va con Ataque y el 1 con Defensa:
	# cada uno con su atributo.
	var atk_ov: float = _pantalla._player.atk_escudo() if ab.golpe_es_de_escudo(i) else -1.0
	# TODO lo de este golpe cae a la vez, alcance a uno o a cuatro: un molinete es UN barrido por
	# golpe, no un golpecito por bicho. La resolucion sigue yendo objetivo a objetivo; lo unico que
	# se agrupa es como se ve (ver _fx_tanda).
	# CON DOS ARMAS A LA VEZ (el Golpe demoledor a dos mazas, 25/09): todos sus golpes en la misma tanda, caen juntos.
	_pantalla.efectos._fx_tanda(0 if ab.dual_a_la_vez and manos >= 2 else i)
	# Manda lo que pida la habilidad (fx_estilo) y, si no pide nada, el gesto del arma con la que
	# esta pegando. Igual que la rata, que muerde le salga la tecnica o no.
	#
	# CON UNA EXCEPCION: un golpe DE ESCUDO se ve como un escudazo, pegue lo que pegue la habilidad.
	# Guardia rota es un tajo Y un golpe de escudo, y con el estilo de la habilidad para los dos se
	# veian dos tajos iguales -- justo lo contrario de lo que dice su ficha. Es la misma regla que ya
	# sigue el DAÑO: el golpe de escudo pega con tu Defensa y no con el arma (ver atk_escudo), asi
	# que tambien tiene que verse como lo que es.
	#
	# Y CON UNA EXCEPCION A LA EXCEPCION: si la tecnica es ENTERA de escudo y pide dibujo propio, manda
	# el suyo (ver AbilityData.es_toda_de_escudo). La Embestida se da toda con el escudo pero no es un
	# escudazo -- es una carga con el hombro detras --, y sin esto no habia forma de que lo enseñara.
	# El Golpe de escudo, que si es un escudazo y punto, no pide nada y se queda con el respaldo.
	var estilo_ab: int = _pantalla.efectos._estilo_de_habilidad(ab, _pantalla._player)
	if ab.golpe_es_de_escudo(i) and not (ab.es_toda_de_escudo() and ab.fx_estilo >= 0):
		estilo_ab = CombatFX.Estilo.ESCUDAZO
	# (24/11) MANO SEGURA: la que no falla (AbilityData.infalible, como la Mirada estelar de los enemigos).
	# (26/11) AVANCE CUBIERTO: la defensa que ignora es de la ESTOCADA (el rodelazo no la lleva), y ABRIRLE LA GUARDIA:
	# al que ya le entro el rodelazo, los golpes de arma son criticos seguro (5 = como el Riposte perfecto).
	var de_escudo: bool = ab.golpe_es_de_escudo(i)
	var pen_g: float = 0.0 if de_escudo and ab.escudo_hasta_golpe >= 0 else ab.penetracion_extra
	pen_g += _hab.tiro.pen_extra(ab, objetivo)   # (03/12) Hueco en la coraza
	var crit_g: float = ab.crit_extra
	# (26/11, espada corta) HUECO ABIERTO: mas critico contra el que lleva el estado.
	if ab.crit_si_estado >= 0 and objetivo.has_status(ab.crit_si_estado):
		crit_g += ab.crit_si_estado_extra
	var tenia_retrasa: bool = ab.retrasa_si_estado >= 0 and objetivo.has_status(ab.retrasa_si_estado)
	if ab.escudo_abre_critico and not de_escudo and _hab._abiertos_escudo.has(objetivo):
		crit_g = 5.0   # seguro, lleve el critico que lleve
	var result := StatsMath.resolve_attack(_pantalla._player, objetivo, def_e, atk_ov, crit_g,
		pen_g, not ab.infalible)
	_pantalla.pasivas_mult._aplicar_pasivas(result, _pantalla._player, objetivo)
	if not result.evaded and de_escudo:
		_hab._abiertos_escudo[objetivo] = true
	if result.evaded:
		r.evaded = true
		r.linea = "golpe %d%s: esquivado 💨" % [i + 1, etq]
		_pantalla.efectos._fx_golpe(_pantalla._player, objetivo, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo_ab,
			1.0, false, "", AbilityData.Gesto.AUTO, _TGestosSdf.pasar(ab), _semilla_mun)
		_golpes_mun.append({"c": objetivo, "evadido": true})
		_hab.arbol_golpe_hab._respuesta_enemiga(objetivo, true, def_e)
		return r
	_hab.arbol_golpe_hab._respuesta_enemiga(objetivo, false, def_e)
	_golpes_mun.append({"c": objetivo, "evadido": false})
	# Con flecha o virote de material cargado, pega con su bonus (_mult_mun = 1 sin municion o sin arco).
	var dmg: float = result.damage * ab.dano_mult * m_golpe * escala * _hab.efectos_hab._mult_mun \
		* (1.0 + _pantalla._player.runa_dano_hab) \
		* _hab.arbol_golpe_hab.mult_arbol_golpe(ab, objetivo, i, _hab._bajas_hab, _hab._ultimo_golpe_hab)   # runas: Daño de habilidades; el arbol
	# (27/11) CORTE EN CRUZ: al que ya le entro un golpe de esta, los siguientes pegan mas.
	var ya_tocado: bool = int(_hab._tocados_hab.get(objetivo, 0)) > 0
	# (27/11) DESARMADO (Tajo desarmante): al que YA llevaba el Guardia vencida antes de este golpe.
	var tenia_brazo: bool = ab.desarma and objetivo.has_status(StatusEffects.Id.GUARDIA_VENCIDA)
	if not is_equal_approx(ab.tras_acierto_mult, 1.0) and ya_tocado:
		dmg *= ab.tras_acierto_mult
	_hab._tocados_hab[objetivo] = int(_hab._tocados_hab.get(objetivo, 0)) + 1
	# (27/11, espada larga) CONTRA EL QUE SE CUBRE: al que defiende o esta en guardia. CONTRA EL GRANDE: jefes, mutantes, grandes.
	if ab.extra_si_defiende > 0.0 and (def_e or objetivo.en_guardia):
		dmg *= 1.0 + ab.extra_si_defiende
	if ab.extra_contra_grandes > 0.0 and (objetivo.es_jefe or objetivo.mutante
			or _pantalla.arbol_basico._es_grande(_pantalla._player, objetivo)):
		dmg *= 1.0 + ab.extra_contra_grandes
	dmg *= 1.0 + _hab._extra_uso   # (27/11) INERCIA / LECCION MARCIAL
	dmg *= _hab.grandes.mult_golpe(ab, _pantalla._player, objetivo)   # (02/12) las armas grandes: Rabia, Sentencia, Acorazado...
	dmg *= _hab.tiro.mult_golpe(ab, _pantalla._player, objetivo)   # (03/12) el arco y la ballesta: lejos, cerca, plantado, flechas...
	# (24/11) SALIR DE LAS SOMBRAS: pegando oculto (con ese bonus de su Desaparecer).
	dmg *= 1.0 + _pantalla._player.sigilo("golpe")
	# (24/11) HASTA EL MANGO: el critico de esta habilidad pega mas. POR LA ESPALDA: como el Mordisco a traicion enemigo.
	if result.crit and not is_equal_approx(ab.crit_dano_mult, 1.0):
		dmg *= ab.crit_dano_mult
	if ab.extra_espalda > 0.0 and _pantalla.turno_mapa.ataque_enemigo.por_la_espalda(_pantalla._player, objetivo):
		dmg *= 1.0 + ab.extra_espalda
		print("        [%s] por la espalda: +%d %%" % [objetivo.nombre, roundi(ab.extra_espalda * 100.0)])
	# (26/11) PESO DE LA CARRERA (Avance cubierto): los golpes de arma, segun lo que corriste (_carrera_hab, de 0 a 1).
	if ab.carga_peso_max > 0.0 and not de_escudo and _hab._carrera_hab > 0.0:
		dmg *= 1.0 + ab.carga_peso_max * _hab._carrera_hab
		print("        [%s] peso de la carrera (%d %%): +%d %%" % [objetivo.nombre, roundi(_hab._carrera_hab * 100.0),
			roundi(ab.carga_peso_max * _hab._carrera_hab * 100.0)])
	# (25/11) AL COSTADO (Paso ligero): de lado o por la espalda, desde donde pega.
	if ab.extra_costado > 0.0 and _pantalla.turno_mapa.deslices.golpe_de_costado(_pantalla._player, objetivo):
		dmg *= 1.0 + ab.extra_costado
		print("        [%s] de costado: +%d %%" % [objetivo.nombre, roundi(ab.extra_costado * 100.0)])
	r.dmg = dmg
	r.imbue = float(result.get("dmg_imbue", 0.0)) * ab.dano_mult * m_golpe * escala
	r.mult_imbue = float(result.get("mult_imbue", 1.0))
	# (31/10) EL ESCUDO DE CARNE del rey rata: una rata pegada puede llevarse parte del golpe.
	dmg = _pantalla.pasivas_mult.escudo_carne(objetivo, dmg, _pantalla._player, estilo_ab)
	# (31/10) LA CHEPA del Jabali ancestral aguanta los golpes de AREA (circulos, conos y areas de la fila).
	dmg *= _pantalla.pasivas_golpe.mult_chepa(objetivo, ab.es_area() or int(ab.forma) == CombatFormas.Tipo.CIRCULO \
		or int(ab.forma) == CombatFormas.Tipo.CONO)
	dmg *= _pantalla.turno_mapa.muros_hab.mult_para(objetivo, _pantalla._player, _pantalla._player.a_distancia)   # (14/12) Muro que para
	r.dmg = dmg
	var vivo_antes: bool = objetivo.is_alive()
	objetivo.take_damage(dmg)
	# (24/11) DESANGRAR: lo que le quedaba de sangrado, de golpe (antes de que esta misma habilidad le abra heridas nuevas).
	if ab.detona_estado >= 0 and objetivo.is_alive():
		var det: float = detonar(objetivo, ab.detona_estado)
		if det > 0.0:
			r.dmg += det
			dmg += det   # va en el mismo total (fx, amenaza y registro) que el golpe
			r["desangra"] = det
	# (30/11) CORAZA ROTA (Guardia rota; la War Armor de HSR al reves): cada golpe que entra le quita una carga de coraza (las
	# mismas del Acido y del Rompearmadura del hacha: hasta 3, vale la mas alta, 3 turnos suyos). La aprovechan todos.
	if ab.rompe_coraza > 0.0 and objetivo.is_alive():
		objetivo.rompe_armadura_n = mini(objetivo.rompe_armadura_n + 1, 3)
		objetivo.rompe_armadura_valor = maxf(objetivo.rompe_armadura_valor, ab.rompe_coraza)
		objetivo.rompe_armadura_turnos = 3
		r["coraza"] = objetivo.rompe_armadura_n
	# (30/11) DESANGRAR (ahora aviva, no gasta) y REABRIR (Rafaga, el ultimo golpe): el daño de un turno de sus DoT, ya.
	var aviva_ahora: Array = []
	if ab.aviva_dots:
		aviva_ahora = [-1]
	elif ab.remate_aviva and i == _hab._ultimo_golpe_hab:
		aviva_ahora = [StatusEffects.Id.VENENO, StatusEffects.Id.SANGRADO]
	if not aviva_ahora.is_empty() and objetivo.is_alive():
		var viv: float = objetivo.avivar_dots(_pantalla._player, [] if aviva_ahora[0] == -1 else aviva_ahora, ab.aviva_mult)
		if viv > 0.0:
			r.dmg += viv
			dmg += viv
			r["aviva"] = viv
	if vivo_antes and not objetivo.is_alive():
		_hab._bajas_hab += 1   # Tajos que persiguen: los golpes que quedan pegan mas
		# (27/11) GOLPE QUE ANIMA (Tajo pesado, escudo): derriba y los tuyos cogen aire (una vez por uso).
		if ab.energia_aliados_al_matar > 0.0 and not _hab._anima_cobrado:
			_hab._anima_cobrado = true
			for al in _pantalla._aliados_vivos():
				if al != _pantalla._player:
					(al as Combatant).regen_energy(ab.energia_aliados_al_matar * (al as Combatant).max_energy)
			r.estados.append("·los suyos cogen aire")
	if tenia_brazo and objetivo.is_alive() and not objetivo.es_inmune(StatusEffects.Id.DESARMADO):
		objetivo.apply_status(StatusEffects.Id.DESARMADO, int(StatusEffects.def(StatusEffects.Id.DESARMADO).get("turns", 2)))
		r.estados.append("·Desarmado")
	# (27/11) GRITO DE VICTORIA (Tajo pesado, escudo): derriba y todo el grupo lo celebra (una vez por uso).
	if ab.grito_victoria and not objetivo.is_alive() and not _hab._grito_hecho:
		_hab._grito_hecho = true
		for al in _pantalla._aliados_vivos():
			(al as Combatant).apply_status(StatusEffects.Id.GRITO_VICTORIA, int(StatusEffects.def(StatusEffects.Id.GRITO_VICTORIA).get("turns", 2)))
		r.estados.append("·Grito de victoria")
	# (27/11) ONDA DEL GOLPE / HOJA QUE CAE: a los pegados al golpeado (que no se llevaron golpe de esta), una parte.
	if ab.salpica_frac > 0.0:
		for e in _pantalla.arbol_basico._enemigos_cerca(objetivo, ab.salpica_radio):
			if e == objetivo or _hab._tocados_hab.has(e) or not (e as Combatant).is_alive():
				continue
			var ds: float = dmg * ab.salpica_frac
			(e as Combatant).take_damage(ds)
			_pantalla.efectos._fx_golpe(_pantalla._player, e, ds, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.ARBOL_ONDA, 1.0, true)
			_pantalla.pasivas_mult._apuntar_dano(e, ds, _pantalla._player)
			if not (e as Combatant).is_alive():
				_pantalla.final_pelea._caidos_de_rebote.append(e)   # (02/12) no es de los tocados: sin esto se quedaba a 0 sin darse por caido
			r.estados.append("·salpica a %s (%d)" % [(e as Combatant).nombre, roundi(ds)])
	# (27/11) ATRAVESAR (Media espada): sale por la espalda del primero y llega al SIGUIENTE de la linea (uno, una vez).
	if ab.atraviesa_uno > 0.0 and not _hab._atraveso:
		_hab._atraveso = true
		var detras: Combatant = _hab.espada_larga_hab._siguiente_en_linea(ab, objetivo)
		if detras != null:
			var da: float = dmg * ab.atraviesa_uno
			detras.take_damage(da)
			_pantalla.pasivas_mult._apuntar_dano(detras, da, _pantalla._player)
			if not detras.is_alive():
				_pantalla.final_pelea._caidos_de_rebote.append(detras)
			_hab._tocados_hab[detras] = 1
			r.estados.append("·atraviesa hasta %s (%d)" % [detras.nombre, roundi(da)])
	# (24/11) DESEQUILIBRAR: el golpe que entra deja su estado (con la resistencia del enemigo).
	if ab.estado_golpe >= 0 and objetivo.is_alive() and not objetivo.es_inmune(ab.estado_golpe) \
			and (not ab.estado_golpe_solo_principal or objetivo == _hab._obj_principal_hab) \
			and (not ab.estado_golpe_tras_acierto or ya_tocado) \
			and randf() < StatusEffects.prob_final(ab.estado_golpe_prob, _pantalla._player, objetivo, ab.estado_golpe):
		objetivo.apply_status(ab.estado_golpe, ab.estado_golpe_turnos, -1.0, 1, false, -1, ab.estado_golpe_mult)
		# (01/12) con su nombre propio y lo de sus nodos dentro (la Marca del Culatazo: Todos a una), como los efectos
		if bool(StatusEffects.def(ab.estado_golpe).get("con_extras", false)):
			var inst_g = objetivo.get_status(ab.estado_golpe)
			if inst_g != null:
				inst_g.sumar_autor(_pantalla._player, ab, ab.extras_de_estado(ab.estado_golpe))
		r.estados.append("·" + str(StatusEffects.def(ab.estado_golpe).get("nombre", "?")))
	if r.imbue > 0.0:
		_pantalla.pasivas_golpe.fuego_al_musgo(objetivo, _pantalla._player.imbue_elemento)
	# ROBO DE VIDA (AbilityData.robo_vida): sobre el daño que de verdad ha entrado. Hoy no lo usa
	# ninguna tecnica del jugador -- lo estrena el Drenaje del chupasimas, en la rama de enfrente --
	# pero va tambien aqui porque el campo es de AbilityData: si solo se enchufara en la rama del
	# enemigo, una habilidad del jugador con robo_vida no curaria nada y no daria ningun error.
	if ab.robo_vida > 0.0:
		r.robado = dmg * ab.robo_vida
		_pantalla._player.heal(r.robado)
	_pantalla.efectos._fx_golpe(_pantalla._player, objetivo, dmg, result.crit, false,
		_pantalla._player.imbue_elemento if r.imbue > 0.0 else Elementos.Elemento.NINGUNO, estilo_ab,
		1.0, false, "", AbilityData.Gesto.AUTO, _TGestosSdf.pasar(ab), _semilla_mun)
	_pantalla.efectos.verdadero.de_golpe(_pantalla._player, objetivo, dmg, false, 0.0, float(result.get("parte_imbue", 0.0)))   # (13/12) las runas de Daño final
	# Los golpes dados CON EL ESCUDO generan mas amenaza (CombatObjetivos.AMENAZA_ESCUDO).
	_pantalla.pasivas_mult._apuntar_dano(objetivo, dmg, _pantalla._player,
		_pantalla.CombatObjetivos.AMENAZA_ESCUDO if ab.golpe_es_de_escudo(i) else 1.0)   # contador oculto de Cazador
	_pantalla.pasivas_golpe._pasiva_al_golpearle(objetivo, _pantalla._player, dmg)
	if not ab.es_magico:
		_pantalla.boca_simas_golpe(_pantalla._player, dmg)
	r.mana = _pantalla.acciones._ganar_mana_golpe()       # cada golpe que conecta repone maná
	# Y el % del maximo de la habilidad (el Bastonazo), UNA vez por uso: con el primer golpe que conecta.
	if ab.mana_gain_pct > 0.0 and not _hab._mana_pct_cobrado:
		_hab._mana_pct_cobrado = true
		var p_m: Combatant = _pantalla._player
		var antes_m: float = p_m.current_mp
		p_m.regen_mana(ab.mana_gain_pct * p_m.max_mp)
		r.mana += p_m.current_mp - antes_m
	if float(result.get("dmg_imbue", 0.0)) > 0.0:
		_pantalla.magia.textos_magia._gastar_amplificadores(objetivo, _pantalla._player.imbue_elemento)
	r.conecto = true
	r.crit = result.crit
	# (25/11) DESEQUILIBRIO (Estocada penetrante): el critico le echa atras en la barra de turno.
	# (26/11, espada corta) ARRODILLAR: al que ya llevaba el estado, atras en la barra.
	if tenia_retrasa and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
	if ab.retrasa_si_critico and result.crit and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
	# (27/11) TAJO ASCENDENTE / CRUZ DEL BUEY: lo levanta, atras en la barra (sin critico que valga).
	if ab.retrasa_golpe and not (ab.retrasa_si_critico and result.crit) and objetivo.is_alive():
		_pantalla.echar_atras(objetivo)
		r.estados.append("·echado atrás en la barra")
		# (30/11, Embestida) GANAR LA INICIATIVA: tu avanzas en la tuya.
		if ab.avanza_si_retrasa > 0.0 and _pantalla._gauge.has(_pantalla._player):
			_pantalla._gauge[_pantalla._player] = float(_pantalla._gauge[_pantalla._player]) + _pantalla.UMBRAL * ab.avanza_si_retrasa
			r.estados.append("·ganas la iniciativa")
	var esc_txt: String = "" if is_equal_approx(escala, 1.0) else " [%d%%]" % roundi(escala * 100.0)
	# Etiqueta de "con qué se pega": arma+escudo distingue arma/escudo; el dual, la 2ª mano.
	var mano_txt: String = ""
	if ab.tiene_golpe_de_escudo():
		# Se dice con QUE se pega y, en el escudazo, que va con la DEFENSA: es la unica pista de
		# que subir armadura le sube el daño a ese golpe.
		mano_txt = " [escudo · Defensa física]" if ab.golpe_es_de_escudo(i) else " [arma]"
		if ab.golpe_es_de_escudo(i) and m_golpe < 1.0:
			mano_txt = " [escudo · DEF %d%%]" % roundi(m_golpe * 100.0)
	elif m_golpe < 1.0:
		mano_txt = " [2ª mano %d%%]" % roundi(m_golpe * 100.0)
	r.linea = "golpe %d%s%s%s: %s %.2f%s" % [i + 1, etq, mano_txt, esc_txt,
		("CRITICO 💥" if result.crit else "acierta"), dmg,
		_pantalla.magia.textos_magia._imbue_dmg_txt(result, ab.dano_mult * m_golpe * escala)]
	# (01/12, la maza) COMO ESTABA ANTES de los estados de este golpe, y si es el del centro (el principal) o uno de alrededor.
	var m_principal: bool = escala >= 0.999
	var m_ya_lento: bool = objetivo.has_status(StatusEffects.Id.LENTO)
	var m_ya_control: bool = objetivo.aturdido() or m_ya_lento
	var m_ya_aturdido: bool = objetivo.has_status(StatusEffects.Id.ATURDIDO)
	_hab.efectos_hab._sin_aturdir_ahora = ab.aturde_solo_principal and not m_principal
	# IMBUICION: cada golpe que acierta tira su estado (multi-golpe = más tiradas).
	if ab.efectos_por_golpe and objetivo.is_alive():
		# "objetivo": los buffs propios NO se tiran aqui (un multi-golpe los aplicaria una vez por
		# tajo). Se hacen una sola vez al final de la habilidad, en _usar_habilidad.
		# 'escala' es la fraccion de daño que encaja ESTE objetivo, y con ella va la probabilidad:
		# al de al lado que se come el 40% del golpe le prende el estado un 40% de las veces.
		# (25/11) por encima de 1 (ENSARTAR: los de detras pegan mas) sube el daño, no la probabilidad ni la fuerza
		var ap: Array = _hab.efectos_hab._tirar_efectos_habilidad(ab, objetivo, result.crit, "objetivo", minf(escala, 1.0), minf(escala, 1.0))
		r.estados += ap
		if not ap.is_empty():
			r.linea += "  -> " + ", ".join(ap)
	_hab.efectos_hab._sin_aturdir_ahora = false
	if objetivo.is_alive():
		var mz: Array = _hab.maza_hab._maza_al_golpe(ab, objetivo, i, m_principal, m_ya_lento, m_ya_control, m_ya_aturdido, dmg)
		r.estados += mz
		if not mz.is_empty():
			r.linea += "  -> " + ", ".join(mz)
	# (02/12) las armas grandes (tambien si acaba de caer: Corte que sigue, Frenesi)
	var gr: Array = _hab.grandes.al_golpe(ab, _pantalla._player, objetivo, m_principal, m_ya_lento, vivo_antes, i)
	gr += _hab.tiro.al_golpe(ab, _pantalla._player, objetivo)   # (03/12) flechas clavadas, coraza abierta...
	r.estados += gr
	if not gr.is_empty():
		r.linea += "  -> " + ", ".join(gr)
	if objetivo.is_alive():
		var imb_h: String = _pantalla._player.roll_imbue(objetivo)
		_pantalla.magia.nodos_magia.filos.tras_golpe(_pantalla._player, objetivo, {"dmg_imbue": float(r.get("imbue", 0.0)), "dmg": float(r.get("dmg", 0.0))})   # (10/12) los Filos
		_pantalla.magia.nodos_magia.debilidad.tras_golpe(_pantalla._player, objetivo)   # (10/12) Lo que pierde, lo ganas
		if imb_h != "":
			r.estados.append(imb_h)
			r.linea += "  ⚡ " + imb_h
	if r.has("desangra"):
		r.linea += "  🩸 desangra %.2f" % float(r["desangra"])
	return r
