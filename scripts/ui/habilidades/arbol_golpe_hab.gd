# ============================================================
# EL ARBOL AL GOLPEAR: respuesta enemiga, multiplicadores del arbol, guardia y lo de tras golpear/usar
# (tema de combat_habilidades.gd: combat.habilidades.arbol_golpe_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _respuesta_enemiga(objetivo: Combatant, evadido: bool, defendiendo: bool) -> void:
	if _hab._ya_respondieron.has(objetivo) or not objetivo.energia_de_jugador:
		return
	var txt: String = _pantalla.pasivas_mult.respuesta_enemiga(objetivo, _pantalla._player, evadido, defendiendo)
	if txt != "":
		_hab._ya_respondieron.append(objetivo)
		_pantalla._log_extra(txt)


# LO QUE LE SUMA EL ARBOL A ESTE GOLPE (24/11): las bajas que lleva la habilidad (Tajos que persiguen) y el remate del
# ultimo golpe a quien lleva el estado (Remate). Lo comparte el simulador: por eso es una funcion suelta.
static func mult_arbol_golpe(ab: AbilityData, objetivo: Combatant, i: int, bajas: int, ultimo: int) -> float:
	var m: float = 1.0
	if ab.bonus_por_baja > 0.0 and bajas > 0:
		m *= 1.0 + ab.bonus_por_baja * float(mini(bajas, ab.bonus_por_baja_max))
	if ab.remate_estado >= 0 and i == ultimo and objetivo != null and objetivo.has_status(ab.remate_estado):
		m *= ab.remate_mult
	# (25/11) BUSCAR EL HUECO / COMPAS: cada golpe un poco mas que el anterior. ULTIMA ESTOCADA / REMATE DEL BAILE.
	if ab.golpe_creciente > 0.0 and i > 0:
		m *= 1.0 + ab.golpe_creciente * float(i)
	if not is_equal_approx(ab.ultimo_golpe_mult, 1.0) and i == ultimo:
		m *= ab.ultimo_golpe_mult
	# (25/11) ESTOCADA DOBLE: los golpes despues del primero, a su parte.
	if i > 0 and not is_equal_approx(ab.golpe_siguiente_mult, 1.0):
		m *= ab.golpe_siguiente_mult
	if ab.bonus_vida_baja > 0.0 and objetivo != null and objetivo.max_hp > 0.0 \
			and objetivo.current_hp < objetivo.max_hp * ab.vida_baja_umbral:
		m *= 1.0 + ab.bonus_vida_baja
	# (26/11, espada corta) ROMPER LA GUARDIA / SOBRE LO MARCADO / AL QUE COJEA: al que ya lleva el estado.
	if ab.extra_si_estado >= 0 and ab.extra_si_estado_mult > 0.0 and objetivo != null and objetivo.has_status(ab.extra_si_estado):
		m *= 1.0 + ab.extra_si_estado_mult
	# (01/12, la maza) CONTRA EL ATURDIDO: al que ya esta Aturdido o Lento. REMATAR EN EL SUELO: al Derribado. ESCUDO PESADO:
	# el golpe de escudo del Aplastamiento.
	if ab.extra_si_control > 0.0 and objetivo != null 			and (objetivo.aturdido() or objetivo.has_status(StatusEffects.Id.LENTO)):
		m *= 1.0 + ab.extra_si_control
	if ab.extra_si_derribado > 0.0 and objetivo != null and objetivo.has_status(StatusEffects.Id.DERRIBADO):
		m *= 1.0 + ab.extra_si_derribado
	if not is_equal_approx(ab.escudazo_mult, 1.0) and ab.golpe_es_de_escudo(i):
		m *= ab.escudazo_mult
	# (25/11) SOBRE LO TOCADO (Punzada al nervio): al que ya esta Debil o Lento.
	if ab.extra_si_tocado > 0.0 and objetivo != null 			and objetivo.has_status(StatusEffects.Id.NERVIO_TOCADO):
		m *= 1.0 + ab.extra_si_tocado
	return m


# SALIR DE LAS SOMBRAS: el primer ataque oculto ya ha pegado con su bonus; se sale del sigilo.
static func gastar_salir_de_sombras(p: Combatant) -> void:
	if p != null and p.sigilo("golpe") > 0.0:
		p.quitar_estado(StatusEffects.Id.VELO_HUMO)


# LO QUE HACEN LOS ARBOLES AL ACABAR LA HABILIDAD (24/11: Desaparecer y Oportunista), tras sus golpes y los estados que
# se pone quien la usa. Devuelve lineas del log.
# (25/11) RETO (En guardia): hasta donde llega (px en el mapa).
const RETO_RADIO := 150.0

# ENTRAR EN GUARDIA con la postura 'ab' (En guardia, con su arbol). 'de_la_habilidad' = la has usado tu: frena tu barra
# (guardia_spd_mult) y te quita la prisa si lo pide. PASO DE GUARDIA (Paso ligero) entra sin ninguna de las dos.
# Devuelve lineas del log.
func poner_guardia(pg: Combatant, ab: AbilityData, de_la_habilidad: bool) -> Array:
	var out: Array = []
	if pg == null or ab == null:
		return out
	pg.en_guardia = true
	pg.guardia_spd_mult = ab.guardia_spd_mult if de_la_habilidad else 1.0
	pg.guardia_capa = ab.evasion_bonus + ab.guardia_capa_extra   # (25/11) como CAPA de esquiva, no sumada
	pg.guardia_todos_lados = ab.guardia_todos_lados
	pg.guardia_contra_critico = ab.guardia_contra_critico
	pg.guardia_paso = ab.guardia_paso
	pg.guardia_respiro = ab.guardia_respiro
	pg.guardia_paciencia = ab.guardia_paciencia
	pg.guardia_no_cae = ab.guardia_no_cae
	# (25/11, el jefe) LA HABILIDAD te quita tus efectos de mas velocidad: la guardia tiene que durar.
	if de_la_habilidad and ab.guardia_quita_prisa:
		for e in pg.statuses.duplicate():
			if float(e.d.get("spd_mult", 1.0)) > 1.0:
				pg.quitar_estado(e.id())
	# RETO: los enemigos de cerca te ponen arriba en su amenaza (como la Provocacion, sin obligarles).
	if ab.guardia_reto:
		var cerca: Array = _pantalla._vivos().filter(func(e): return _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(pg)) <= RETO_RADIO)
		if not cerca.is_empty():
			_pantalla.objetivos.provocar_amenaza(pg, cerca)
			out.append("%s reta a %d enemigo%s" % [pg.nombre, cerca.size(), "" if cerca.size() == 1 else "s"])
	pg.guardia_contra_mult = ab.contra_mult
	pg.guardia_contra_escudo = ab.contra_con_escudo
	# (30/11, Postura de rodela) lo de su arbol
	pg.guardia_contra_aturde = ab.guardia_contra_aturde
	pg.guardia_contra_retrasa = ab.guardia_contra_retrasa
	pg.guardia_baila = ab.guardia_baila
	pg.guardia_aparta = ab.guardia_aparta
	pg.guardia_lee = ab.guardia_lee
	pg.guardia_barata = ab.coste(1) * ab.postura_barata if de_la_habilidad else 0.0
	pg.guardia_tocada = false
	pg.guardia_mas = ab.postura_larga if de_la_habilidad else 0
	if pg.guardia_mas > 0:   # y el escudo arriba, lo mismo
		pg.guardia_turnos_quedan = maxi(pg.guardia_turnos_quedan, pg.guardia_mas)
	# (26/11, el jefe) EN GUARDIA CON RODELA: la postura se suma a la de la rodela (que con el estoque no sale): el escudo
	# ARRIBA (paras lo que no esquivas y la rodela lo devuelve, ShieldData.contra_prob) ademas de la contra al esquivar.
	if lleva_rodela(pg) and not ab.contra_con_escudo:
		_pantalla.acciones._poner_en_defensa(pg)
		out.append("%s alza la rodela" % pg.nombre)
	return out


# ¿Lleva un escudo PEQUEÑO en la otra mano? (En guardia con rodela)
static func lleva_rodela(c: Combatant) -> bool:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	return pj != null and pj.equipped_off is ShieldData \
		and int((pj.equipped_off as ShieldData).tamano) == ShieldData.Tamano.PEQUENO


# PASO DE GUARDIA: la guardia que entra es la de TU En guardia (con tu arbol); sin ella, la de su ficha.
const RUTA_EN_GUARDIA := "res://resources/abilities/en_guardia.tres"

func _tu_en_guardia(p: Combatant) -> AbilityData:
	for ab in p.abilities_combate:   # (las del loadout ya vienen montadas con su arbol)
		if ab is AbilityData and (ab as AbilityData).postura_contraataque:
			return ab
	# sin llevarla puesta: la ficha con los nodos que tenga cogidos (si es un personaje), o tal cual
	var base: AbilityData = load(RUTA_EN_GUARDIA) as AbilityData
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(p)
	return Mejoras.para_combate(pj, base) as AbilityData if pj != null else base

func _arbol_tras_golpes(ab: AbilityData, entraron: Array, criticos: int, ultimo: Combatant, log_estados: Array) -> void:
	var p: Combatant = _pantalla._player
	var en: float = 0.0
	if ab.energia_por_critico > 0.0:
		en += ab.energia_por_critico * float(criticos)
	if ab.energia_por_enemigo > 0.0:
		en += ab.energia_por_enemigo * float(entraron.size())
	if ab.energia_sin_golpe > 0.0 and entraron.is_empty():
		en += ab.energia_sin_golpe
	if en > 0.0:
		p.regen_energy(en * p.max_energy)
		log_estados.append("%s recupera %d de energía" % [p.nombre, roundi(en * p.max_energy)])
	# (25/11) PASO DE GUARDIA (Paso ligero): si no le ha entrado a nadie, a la guardia sin frenar la barra.
	if ab.guardia_si_no_golpea and entraron.is_empty() and not p.en_guardia:
		log_estados += poner_guardia(p, _tu_en_guardia(p), false)
		log_estados.append("%s queda en guardia" % p.nombre)
	# (26/11, espada corta) FURIA DE FILO: una carga por cada enemigo de mas al que le entro.
	if ab.furia_por_enemigo and entraron.size() > 1 and not p.es_inmune(StatusEffects.Id.FURIA_FILO):
		p.apply_status(StatusEffects.Id.FURIA_FILO, int(StatusEffects.def(StatusEffects.Id.FURIA_FILO).get("turns", 2)), 0.0,
			entraron.size() - 1)
		log_estados.append("%s gana %d de Furia de filo" % [p.nombre, entraron.size() - 1])
	# (26/11) RETO (Avance cubierto): los que se llevaron golpe van solo a por ti (si ya provocas a todos, se queda asi).
	if ab.reto_turnos > 0:
		var retados: Array = entraron.filter(func(o): return (o as Combatant).is_alive())
		if not retados.is_empty() and not (p.provocar_turnos > 0 and p.provocados.is_empty()):
			if p.provocar_turnos <= 0:
				p.provocados = []   # lo de una provocacion vieja ya acabada
			p.provocar_turnos = maxi(p.provocar_turnos, ab.reto_turnos)
			for o in retados:
				if not p.provocados.has(o):
					p.provocados.append(o)
			_pantalla.objetivos.provocar_amenaza(p, retados)
			log_estados.append("%s reta a %s" % [p.nombre, ", ".join(retados.map(func(o): return (o as Combatant).nombre))])
	# HERIDA EN CRUZ: al ultimo que se llevo un golpe.
	if ab.estado_al_ultimo >= 0 and ultimo != null and ultimo.is_alive() and not ultimo.es_inmune(ab.estado_al_ultimo):
		ultimo.apply_status(ab.estado_al_ultimo, ab.estado_al_ultimo_turnos)
		log_estados.append("·" + str(StatusEffects.def(ab.estado_al_ultimo).get("nombre", "?")))
	# SIN GUARDIA: fuera la guardia, el Defender y el Baluarte de los que se llevaron golpe.
	if ab.quita_guardia:
		for t in entraron:
			var c: Combatant = t
			if not c.is_alive():
				continue
			var tenia: bool = c.en_guardia or bool(_pantalla._defendiendo.get(c, false)) \
				or c.has_status(StatusEffects.Id.BALUARTE)
			c.salir_de_guardia()
			_pantalla._defendiendo.erase(c)
			c.quitar_estado(StatusEffects.Id.BALUARTE)
			if tenia:
				log_estados.append("%s pierde la guardia" % c.nombre)


func _arbol_tras_usar(ab: AbilityData, obj: Combatant, en_mapa: bool, reparto_mapa: Array) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	out.append_array(_hab.espada_larga_hab._espada_larga_tras_usar(ab, p))
	# (30/11) MAS ENTRADAS (Escolta)
	if ab.esc_usos > 0:
		var ge = p.get_status(StatusEffects.Id.ESCOLTA)
		if ge != null:
			ge.usos = ab.esc_usos
	# (30/11) LA COBERTURA (Al abrigo): lo que depende de esta lanzada (la capa de tu escudo, cuantos caben dentro, a ti).
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.AL_ABRIGO):
		var cubiertos: Array = _pantalla._aliados_vivos().filter(func(c): return (c as Combatant).has_status(StatusEffects.Id.AL_ABRIGO) \
			and (c as Combatant).get_status(StatusEffects.Id.AL_ABRIGO).autor == p)
		var n_j: int = mini(maxi(cubiertos.size() - 1, 0), AbilityData.ABRIGO_JUNTOS_TOPE)
		for c in cubiertos:
			var g = (c as Combatant).get_status(StatusEffects.Id.AL_ABRIGO)
			g.extras["abrigo_capa"] = p.capa_escudo_nodo()
			if ab.abrigo_juntos > 0.0 and n_j > 0:
				var base_d: float = ab.abrigo_def if ab.abrigo_def > 0.0 else float(g.d.get("def_mult", 1.25))
				g.extras["m_def_mult"] = base_d * (1.0 + ab.abrigo_juntos * float(n_j))
			if ab.abrigo_limpia > 0:
				var fuera: Array = (c as Combatant).limpiar_debuffs(ab.abrigo_limpia)
				if not fuera.is_empty():
					out.append("%s se sacude %s" % [(c as Combatant).nombre, ", ".join(fuera)])
			(c as Combatant)._invalidar_hab()
		if ab.abrigo_detras > 0.0:
			var gp = p.get_status(StatusEffects.Id.AL_ABRIGO)
			if gp != null:
				gp.extras["m_aggro_mult"] = ab.abrigo_detras
		if not cubiertos.is_empty():
			out.append("%d al abrigo de %s" % [cubiertos.size(), p.nombre])
	# (30/11, Golpe de escudo del pequeño) PASO ATRAS: acabado el golpe, te apartas de quien le has dado.
	if ab.se_aparta > 0.0 and en_mapa and not _pantalla._espejo and obj != null and obj.is_alive():
		_pantalla.turno_mapa.impactos.pedir_retirada(p, obj, ab.se_aparta)
	# (27/11, espada larga) INERCIA (Corte en cruz): por cada uno al que le entraron los dos tajos, tu siguiente ataque mas.
	if ab.inercia > 0.0:
		var dos: int = _hab._tocados_hab.values().filter(func(v): return int(v) >= 2).size()
		if dos > 0:
			p.extra_siguiente = ab.inercia * float(mini(dos, 5))
			out.append("%s sigue con la inercia (+%d %% a su siguiente ataque)" % [p.nombre, roundi(p.extra_siguiente * 100.0)])
	# (27/11) LECCION MARCIAL (Estocada marcial): si dejo a alguno Vulnerable, su siguiente Tajo pesado pega mas.
	if ab.leccion_marcial > 0.0 and _hab._tocados_hab.keys().any(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.VULNERABLE)):
		p.extra_proxima_hab["res://resources/abilities/tajo_pesado.tres"] = ab.leccion_marcial
		out.append("%s prepara el tajo (+%d %% a su siguiente Tajo pesado)" % [p.nombre, roundi(ab.leccion_marcial * 100.0)])
	# (25/11) ESQUIVA EN EL PASO / BAILAR ESQUIVANDO: una CAPA de esquiva unos turnos (StatusEffects.Id.ESQUIVO, su escala
	# es la capa: 0,2 = 20 %; ver Combatant.capas_esquiva).
	if ab.capa_esquiva > 0.0:
		p.apply_status(StatusEffects.Id.ESQUIVO, ab.capa_esquiva_turnos, -1.0, 1, false, -1, 0.0, ab.capa_esquiva)
		out.append("%s queda Esquivo" % p.nombre)
	# (25/11) ENCADENAR: tu siguiente habilidad, mas barata. PASO QUE DESPISTA: te pierden un poco de vista.
	if ab.descuento_siguiente > 0.0:
		p.descuento_hab = maxf(p.descuento_hab, ab.descuento_siguiente)
	if ab.amenaza_tras_usar < 1.0:
		for e in _pantalla._vivos():
			var am: Dictionary = (e as Combatant).amenaza
			if am.has(p):
				am[p] = float(am[p]) * ab.amenaza_tras_usar
	# DESVIO: te olvidan.
	if ab.desvia_amenaza:
		for e in _pantalla._vivos():
			(e as Combatant).amenaza[p] = 0.0
		out.append("los enemigos le pierden la pista a %s" % p.nombre)
	# HUMO PARA TODOS: los tuyos que pilla la nube (en el mapa, los que estan dentro de su radio; fuera, todos).
	if ab.oculta_aliados_turnos > 0:
		for al in _pantalla._aliados_vivos():
			if al == p:
				continue
			if en_mapa and _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p)) > ab.forma_radio:
				continue
			al.apply_status(StatusEffects.Id.SIGILO, ab.oculta_aliados_turnos)
			out.append("%s recibe Sigilo" % al.nombre)
	# HUMO ESPESO: la nube se queda en el suelo y ciega al que empiece su turno dentro.
	if ab.nube_turnos > 0 and en_mapa:
		_pantalla.turno_mapa.charcos.poner_nube_jugador(p, ab)
	# OPORTUNISTA: su arbol cambia el estado que se acaba de poner (una copia de su ficha del catalogo, solo para este).
	if ab.oport_usos > 0 or ab.oport_seguimiento > 0.0 or ab.oport_alcance > 0.0 or ab.oport_cadena > 0 \
			or ab.oport_oculto > 0 or ab.oport_energia > 0.0 or ab.oport_dual_entero:
		for e in p.statuses:
			if e.id() != StatusEffects.Id.OPORTUNISTA:
				continue
			var d: Dictionary = (e.d as Dictionary).duplicate()
			if ab.oport_seguimiento > 0.0:
				d["seguimiento_pct"] = ab.oport_seguimiento
			if ab.oport_alcance > 0.0:
				d["alcance_mapa"] = ab.oport_alcance
			d["cadena"] = ab.oport_cadena
			d["cadena_hecha"] = 0
			d["oculto"] = ab.oport_oculto
			d["energia"] = ab.oport_energia
			d["dual_entero"] = ab.oport_dual_entero
			e.d = d
			if ab.oport_usos > 0:
				e.usos = ab.oport_usos
	return out
