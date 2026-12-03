# ============================================================
# LOS PLANES: habilidades listas, muros, escudos, maza, grandes, posturas, golpes, sitios, decidir, pociones, curas y hechizos
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted


var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


const VIDA_CURA := 0.45
const VIDA_MURO := 0.55
const DIST_SEGURA := 110.0     # el mago y el arquero se alejan del que este mas cerca que esto
var _piloto_escudo := false
const VIDA_DEFENDER := 0.5
var _solo_basico := false
var _mana_real := false


# ------------------------------------------------------------
#  UNA PELEA
# ------------------------------------------------------------
var _cb: Node = null
var _usado: Dictionary = {}   # Combatant -> {"manto": true, "buff": true}


func _habilidad_lista(yo: Combatant, ab: AbilityData) -> bool:
	return ab != null and not ab.es_preparacion() and ab.cargar_municion <= 0 and not ab.untar \
		and yo.ability_cd_left(ab) <= 0 and yo.has_energy(ab.coste(yo.ability_manos(ab)))


# (30/11) La habilidad que imbuye su arma (el Filo emponzoñado), si la lleva; o null.
func _imbuidora(yo: Combatant) -> AbilityData:
	for ab in yo.abilities_combate:
		if ab != null and ab.es_imbuicion():
			return ab
	return null


func _habilidad_por_nombre(yo: Combatant, archivo: String) -> AbilityData:
	for ab in yo.abilities_combate:
		if ab != null and (ab.resource_path.get_file().get_basename() == archivo or String(ab.get_meta("archivo", "")) == archivo):
			return ab
	return null


# MURO sobre el fragil tocado; PROVOCACION si alguien anda cerca de los fragiles (o, solo, si hay varios). Antes solo del
# tanque; (30/11) tambien de cualquiera que lleve escudo grande y las tenga puestas. null = nada.
func _plan_muro_prov(yo: Combatant):
	var tm = _cb.turno_mapa
	var fr: Array = _sim.piloto_sim._fragiles(yo)
	var muro: AbilityData = _habilidad_por_nombre(yo, "muro_guardian")
	if muro != null and _habilidad_lista(yo, muro):
		for f in fr:
			if f.current_hp / maxf(1.0, f.max_hp) < VIDA_MURO:
				return {"que": "habilidad", "nombre": muro.nombre, "rango": muro.forma_rango * 0.9, "aliado": f}
	var prov: AbilityData = _habilidad_por_nombre(yo, "provocacion")
	if prov != null and _habilidad_lista(yo, prov):
		var amenaza: bool = false
		for e in _sim.piloto_sim._vivos_elegibles():
			for f in fr:
				if tm.pies_de(e).distance_to(tm.pies_de(f)) < 160.0:
					amenaza = true
		if amenaza or (fr.is_empty() and _sim.piloto_sim._vivos_elegibles().size() >= 2):
			return {"que": "habilidad", "nombre": prov.nombre, "rango": prov.forma_radio * 0.7}
	return null


# (30/11) LAS DE APOYO DEL ESCUDO, como las usaria un jugador:
#   ESCOLTA: si no la lleva puesta, se pega al compañero que mas pega (no tanque) que tenga a su alcance.
#   COBERTURA: con al menos un compañero dentro de su circulo y algun enemigo cerca de ellos.
#   GUARDIA DE CARNE: por debajo de VIDA_CARNE y con alguien que le llega.
const VIDA_CARNE := 0.6

func _plan_escudo(yo: Combatant):
	var tm = _cb.turno_mapa
	var aliados: Array = _cb._aliados_vivos().filter(func(a): return a != yo)
	var esc: AbilityData = _habilidad_por_nombre(yo, "escolta")
	if esc != null and _habilidad_lista(yo, esc) and not yo.has_status(StatusEffects.Id.ESCOLTA) and not aliados.is_empty():
		var mejor: Combatant = null
		for a in aliados:
			if _sim.correr_sim._rol(a) == "tanque" or tm.pies_de(a).distance_to(tm.pies_de(yo)) > esc.forma_rango:
				continue
			if mejor == null or a.atk() > mejor.atk():
				mejor = a
		if mejor != null:
			_sim.piloto_sim._apuntar_accion("escolta a %s" % _sim.correr_sim._rol(mejor))
			return {"que": "habilidad", "nombre": esc.nombre, "rango": esc.forma_rango * 0.9, "aliado": mejor}
	var cob: AbilityData = _habilidad_por_nombre(yo, "cobertura")
	if cob != null and _habilidad_lista(yo, cob):
		var dentro: Array = aliados.filter(func(a): return tm.pies_de(a).distance_to(tm.pies_de(yo)) <= cob.forma_radio)
		var cerca: bool = false
		for e in _sim.piloto_sim._vivos_elegibles():
			for a in dentro:
				if tm.pies_de(e).distance_to(tm.pies_de(a)) < 160.0:
					cerca = true
		if cerca:
			_sim.piloto_sim._apuntar_accion("cobertura a %d" % dentro.size())
			return {"que": "habilidad", "nombre": cob.nombre, "rango": 99999.0, "aliado": yo}
	var carne: AbilityData = _habilidad_por_nombre(yo, "guardia_de_carne")
	if carne != null and _habilidad_lista(yo, carne) and not yo.has_status(StatusEffects.Id.GUARDIA_CARNE) \
			and yo.current_hp / maxf(1.0, yo.max_hp) < VIDA_CARNE:
		for e in _sim.piloto_sim._vivos_elegibles():
			if tm.llega(e, yo):
				_sim.piloto_sim._apuntar_accion("guardia de carne")
				return {"que": "habilidad", "nombre": carne.nombre, "rango": 99999.0, "aliado": yo}
	return null


# (01/12) LAS DE APOYO DE LA MAZA, como las usaria un jugador (las que pegan ya las elige _plan_golpe):
#   MURO DE ALIADOS: sin Baluarte puesto, con algun compañero dentro de su circulo y algun enemigo cerca de los tuyos.
#   GRITO DE ALIENTO: sin Fortaleza puesta y con algun compañero dentro de su circulo.
func _plan_maza(yo: Combatant):
	var tm = _cb.turno_mapa
	var aliados: Array = _cb._aliados_vivos().filter(func(a): return a != yo)
	var muro: AbilityData = _habilidad_por_nombre(yo, "muro_de_aliados")
	if muro != null and _habilidad_lista(yo, muro) and not yo.has_status(StatusEffects.Id.BALUARTE):
		var dentro: Array = aliados.filter(func(a): return tm.pies_de(a).distance_to(tm.pies_de(yo)) <= muro.forma_radio)
		var cerca: bool = false
		for e in _sim.piloto_sim._vivos_elegibles():
			for a in dentro + [yo]:
				if tm.pies_de(e).distance_to(tm.pies_de(a)) < 300.0:   # (02/12) antes 160: lo levanta mientras se ACERCAN, con el grupo aun junto (a 160 casi nunca)
					cerca = true
		if cerca and not dentro.is_empty():
			_sim.piloto_sim._apuntar_accion("muro de aliados a %d" % dentro.size())
			return {"que": "habilidad", "nombre": muro.nombre, "rango": 99999.0, "aliado": yo}
	var grito: AbilityData = _habilidad_por_nombre(yo, "grito_de_aliento")
	# (02/12) Solo se lo salta si ya lleva la Fortaleza DE UN GRITO (con su autor) para mas de un turno: la del mago (la magia
	# Fortaleza, el mismo estado) no trae lo del Grito (barra, Rugido, Sin miedo...) y en trio la ponia siempre antes: no gritaba nunca.
	var fz_g = yo.get_status(StatusEffects.Id.FORTALEZA)
	var ya_grito: bool = fz_g != null and fz_g.fuente is AbilityData and fz_g.turns > 1
	if grito != null and _habilidad_lista(yo, grito) and not ya_grito:
		var dentro_g: Array = aliados.filter(func(a): return tm.pies_de(a).distance_to(tm.pies_de(yo)) <= grito.forma_radio)
		if not dentro_g.is_empty():
			_sim.piloto_sim._apuntar_accion("grito de aliento a %d" % dentro_g.size())
			return {"que": "habilidad", "nombre": grito.nombre, "rango": 99999.0, "aliado": yo}
	return null


# (02/12) LAS QUE PREPARAN DE LAS ARMAS GRANDES (pegan poco o nada y _plan_golpe no las elegiria nunca), con su objetivo ya
# dentro del cono:
#   SED DE SANGRE (hacha): sin Fortaleza puesta (si la lleva, primero la gasta pegando).
#   GRITO DE GUERRA (mandoble): en cuanto la tiene lista (Miedo y 1 de Impulso).
func _plan_grandes(yo: Combatant, obj: Combatant):
	if _solo_basico or obj == null or obj.no_elegible():
		return null
	var tm = _cb.turno_mapa
	for archivo in ["sed_de_sangre", "grito_de_guerra"]:
		var ab: AbilityData = _habilidad_por_nombre(yo, archivo)
		if ab == null or not _habilidad_lista(yo, ab):
			continue
		if archivo == "sed_de_sangre" and yo.has_status(StatusEffects.Id.FORTALEZA):
			continue
		if tm.pies_de(obj).distance_to(tm.pies_de(yo)) > ab.forma_radio * 0.85:
			continue
		_sim.piloto_sim._apuntar_accion("prepara con %s" % archivo)
		return {"que": "habilidad", "nombre": ab.nombre, "rango": 99999.0, "obj": obj}
	return null


# (25/11) Su postura de contraataque (En guardia) si la lleva y la puede usar ya, o null.
# (03/12) Contra un muñeco que NO ataca no se usa: no sirve de nada y el estoque perdia 25 de cada 84 turnos poniendose.
var _muneco_quieto := false

func _postura_lista(yo: Combatant):
	if _solo_basico or _muneco_quieto:
		return null
	for ab in yo.abilities_combate:
		if ab != null and ab.postura_contraataque and _habilidad_lista(yo, ab):
			return ab
	return null


# La de mas daño que pueda pagar (si pega mas que el ataque normal), o null.
func _mejor_golpe(yo: Combatant, oculto: bool) -> AbilityData:
	var tm = _cb.turno_mapa
	var mejor: AbilityData = null
	var mejor_v: float = 1.05
	for ab in yo.abilities_combate:
		if not _habilidad_lista(yo, ab) or ab.dano_mult <= 0.0 or ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
			continue
		if oculto and (not tm.formas_golpe.usa_huella(ab) or ab.forma_a_aliados):
			continue
		var v: float = ab.dano_mult * float(ab.num_golpes(yo.ability_manos(ab), 1))
		if v > mejor_v:
			mejor_v = v
			mejor = ab
	return mejor


# EL GOLPE COLOCADO (19/11, el: "si se mueve para ponerse en otra posicion y lo tiene a rango con alguna habilidad o
# ataque que le pueda alcanzar, lo ataca, no pasa de turno"; "la linea gorda del mandoble puede pegarle al mino a
# suficiente distancia como para no recibir el golpe"). Como un jugador: de cada SITIO SEGURO de su circulo (fuera de lo
# que cargan los enemigos) prueba el basico y cada habilidad lista contra cada enemigo, con el DAÑO ESPERADO DE VERDAD
# (CombatHabilidades.dano_de_habilidad_contra: golpes, manos, esquiva, critico, defensa; sumando a todos los que pilla
# su huella) y se queda con lo que mas quita. Su objetivo preferido (el del rol) vale un poco mas. El que no es tanque
# prefiere pegar QUEDANDOSE FUERA del alcance del enemigo. null = desde ningun sitio llega a nadie.
const PREFERIDO_MULT := 1.25
const DESDE_FUERA_MULT := 1.3

func _plan_colocado(yo: Combatant, preferido: Combatant):
	var tm = _cb.turno_mapa
	var cuerpo: Node2D = tm.cuerpo_de(yo)
	if cuerpo == null:
		return null
	var enemigos: Array = _cb._enemies.filter(func(e): return e.is_alive())
	if enemigos.is_empty():
		return null
	var opciones: Array = [null]   # null = el basico
	for ab in ([] if _solo_basico else yo.abilities_combate):   # (23/11) solo_basico: ni aqui
		if _habilidad_lista(yo, ab) and ab.dano_mult > 0.0 and ab.objetivo_aliado != AbilityData.Objetivo.ALIADO and not ab.forma_a_aliados:
			opciones.append(ab)
	# el daño esperado de cada opcion contra cada enemigo (no depende del sitio): la media de unas tiradas
	var dano: Dictionary = {}
	for ab in opciones:
		for e in enemigos:
			var t: float = 0.0
			for _i in 4:
				t += maxf(0.0, float(_cb.habilidades.efectos_hab.dano_de_habilidad_contra(yo, ab, e)))
			dano[[ab, e]] = t / 4.0
	var sitios: Array = _sitios_alcanzables(yo)
	var pies0: Vector2 = tm.pies_de(yo)
	var tanque: bool = _sim.correr_sim._rol(yo) == "tanque"
	var mejor = null
	var mejor_v: float = 0.0
	for q in sitios:
		if _sim.piloto_sim._me_pilla_carga(yo, q, true):
			continue
		# ¿desde aqui le pegan sin moverse? (lo cerca que queda del enemigo mas cercano, con su alcance)
		var fuera: bool = true
		for e in enemigos:
			if tm.ia_mapa._hueco_desde(yo, q, e) <= tm.alcance_de(e) + 10.0:
				fuera = false
				break
		for ab in opciones:
			var huella: bool = ab != null and tm.formas_golpe.usa_huella(ab)
			for blanco in enemigos:
				var v: float = 0.0
				var pilla_pref: bool = false
				if huella:
					var f = CombatFormas.de_habilidad_mapa(ab, q, tm.radio_pisa(yo), tm.alcance_de(yo), tm.pies_de(blanco), 0.0)
					# (02/12) con lo que se lleva CADA UNO de verdad (centro o borde, tramos, barrido...). Antes contaba a todos enteros y
					# soltaba el Martillo de guerra de lejos, rozando con el borde: un cuarto del golpe.
					for x in tm.formas_golpe._reparto_en(ab, yo, f):
						v += float(dano[[ab, x["c"]]]) * float(x["escala"])
						pilla_pref = pilla_pref or x["c"] == preferido
				else:
					if blanco.no_elegible() or (blanco.volando() and not yo.a_distancia):
						continue
					if tm.ia_mapa._hueco_desde(yo, q, blanco) > tm.alcance_de(yo):
						continue
					v = float(dano[[ab, blanco]])
					pilla_pref = blanco == preferido
				if v <= 0.0:
					continue
				if pilla_pref:
					v *= PREFERIDO_MULT
				if fuera and not tanque:
					v *= DESDE_FUERA_MULT
				v -= q.distance_to(pies0) * 0.001   # a igualdad, el que menos anda
				if v > mejor_v:
					mejor_v = v
					mejor = {"q": q, "ab": ab, "obj": blanco, "huella": huella}
	if mejor == null:
		return null
	var plan: Dictionary = {"obj": mejor["obj"], "ir_a": mejor["q"]}
	if mejor["ab"] == null:
		plan["que"] = "atacar"
		plan["rango"] = -1.0
	else:
		plan["que"] = "habilidad"
		plan["nombre"] = (mejor["ab"] as AbilityData).nombre
		plan["rango"] = 99999.0 if mejor["huella"] else -1.0
	return plan


# Donde puede ponerse este turno (con sus pies): donde esta y lo que alcanza andando dentro de su circulo.
func _sitios_alcanzables(yo: Combatant) -> Array:
	var tm = _cb.turno_mapa
	var cuerpo: Node2D = tm.cuerpo_de(yo)
	var pies0: Vector2 = tm.pies_de(yo)
	var sitios: Array = [pies0]
	if cuerpo == null:
		return sitios
	var radio: float = float(tm._radio)
	for k in 24:
		var dir := Vector2.RIGHT.rotated(TAU * float(k) / 24.0)
		var dist: float = 20.0
		while dist <= radio:
			var q: Vector2 = pies0 + dir * dist
			var en_cuerpo: Vector2 = cuerpo.global_position + (q - pies0)
			if tm._inicio.distance_to(en_cuerpo) <= radio and tm._puede_estar(en_cuerpo, cuerpo):
				sitios.append(q)
			dist += 15.0
	return sitios


# EL SITIO PARA LANZAR (19/11, el: "el mago las puede tirar muchas desde lejos y recolocar un poco cada turno"): de los
# sitios seguros desde los que su hechizo llega a 'blanco' (a 'rango' de sus pies), el que mas le aleja del enemigo mas
# cercano (hasta DIST_COMODA: mas lejos no hace falta) y, a igualdad, el que menos anda. null = desde ninguno.
const DIST_COMODA := 220.0

func _sitio_para_lanzar(yo: Combatant, blanco: Combatant, rango: float):
	var tm = _cb.turno_mapa
	var enemigos: Array = _cb._enemies.filter(func(e): return e.is_alive())
	var pies0: Vector2 = tm.pies_de(yo)
	var mejor = null
	var mejor_v: float = -INF
	for q in _sitios_alcanzables(yo):
		if _sim.piloto_sim._me_pilla_carga(yo, q, true) or q.distance_to(tm.pies_de(blanco)) > rango:
			continue
		var lejos: float = DIST_COMODA
		for e in enemigos:
			lejos = minf(lejos, q.distance_to(tm.pies_de(e)))
		var v: float = lejos - q.distance_to(pies0) * 0.05
		if v > mejor_v:
			mejor_v = v
			mejor = q
	return mejor


# Si no llega con nada desde ningun sitio seguro: ALGO UTIL antes que Defender a secas (19/11): curarse si va tocado,
# el tanque Provocar si la tiene lista.
func _plan_util(yo: Combatant, turno_id: int, obj: Combatant) -> Dictionary:
	if yo.current_hp / maxf(1.0, yo.max_hp) < 0.8:
		for s in yo.spells:
			if s.tipo == SpellData.TipoEfecto.CURACION and s.coste_mana <= yo.current_mp:
				_sim.piloto_sim._apuntar_accion("%s se cura (no llega)" % _sim.correr_sim._rol(yo))
				return {"que": "magia", "nombre": s.nombre, "rango": 99999.0, "aliado": yo, "quien": yo, "turno": turno_id, "obj": obj}
	if _sim.correr_sim._rol(yo) == "tanque":
		var prov: AbilityData = _habilidad_por_nombre(yo, "provocacion")
		if prov != null and _habilidad_lista(yo, prov):
			_sim.piloto_sim._apuntar_accion("tanque provoca (no llega)")
			return {"que": "habilidad", "nombre": prov.nombre, "rango": 99999.0, "quien": yo, "turno": turno_id, "obj": obj}
	return {"que": "defender", "quien": yo, "turno": turno_id, "obj": obj}


func _plan_golpe(yo: Combatant, obj: Combatant) -> Dictionary:
	# (25/11) LA POSTURA (En guardia del estoque): no pega, asi que el reparto por daño nunca la elegia. Si la lleva y la
	# tiene lista, la ALTERNA con pegar (un turno en guardia, el siguiente golpea), como un jugador.
	var g = _postura_lista(yo)
	if g != null and not bool(yo.get_meta("sim_guardia_antes", false)):
		yo.set_meta("sim_guardia_antes", true)
		_sim.piloto_sim._apuntar_accion("se pone en guardia")
		return {"que": "habilidad", "nombre": g.nombre, "rango": 99999.0}
	yo.set_meta("sim_guardia_antes", false)
	var colocado = _plan_colocado(yo, obj)
	if colocado != null:
		return colocado
	var oculto: bool = obj.no_elegible()
	# (23/11) 'solo_basico=1': nadie usa habilidades de golpe, solo el basico (para medir su arbol a pelo)
	var ab: AbilityData = null if _solo_basico else _mejor_golpe(yo, oculto)
	if ab != null:
		var r: float = -1.0
		if oculto:
			r = maxf(30.0, (ab.forma_rango if ab.forma_rango > 0.0 else ab.forma_radio) * 0.8)
		return {"que": "habilidad", "nombre": ab.nombre, "rango": r}
	if oculto:
		return {"que": "defender"}
	return {"que": "atacar", "rango": -1.0}


# Lo que hace este turno: {"que": atacar|habilidad|magia|defender, "nombre": boton, "rango": px o -1 (alcance del arma),
# "obj": a quien, "aliado": a cual de los suyos (curas, muro), "marca": lo que solo se hace una vez por pelea}.
func _decidir(yo: Combatant, obj: Combatant, rol: String) -> Dictionary:
	var tm = _cb.turno_mapa
	# EL MAGO CURA CON SU MAGIA si puede (la pocion es para cuando no hay otra)
	if rol == "mago":
		var cura0 = _plan_cura(yo, false)
		if cura0 != null:
			return cura0
	var pocion = _plan_pocion(yo, rol)
	if pocion != null:
		return pocion
	# (30/11) EL PILOTO DEL ESCUDO: tocado y con alguien que le llega, Defiende (nunca dos turnos seguidos).
	if _piloto_escudo and yo.defend_defense > 0.0 and yo.current_hp / maxf(1.0, yo.max_hp) < VIDA_DEFENDER \
			and not bool(yo.get_meta("sim_defendio", false)):
		for e in _sim.piloto_sim._vivos_elegibles():
			if tm.llega(e, yo):
				yo.set_meta("sim_defendio", true)
				_sim.piloto_sim._apuntar_accion("defiende tocado")
				return {"que": "defender", "obj": obj}
	yo.set_meta("sim_defendio", false)
	match rol:
		"tanque":
			var mp = _plan_muro_prov(yo)
			if mp != null:
				return mp
			var pe = _plan_escudo(yo)
			if pe != null:
				return pe
			var pm = _plan_maza(yo)   # (01/12)
			if pm != null:
				return pm
			var pgr = _plan_grandes(yo, obj)   # (02/12)
			if pgr != null:
				return pgr
			return _plan_golpe(yo, obj)
		"guerrero", "arquero":
			var cura = _plan_cura(yo, true)
			if cura != null:
				return cura
			# (30/11) LAS HABILIDADES DE ESCUDO (las de apoyo: el piloto solo usaba las que pegan y la Postura)
			if yo.defend_defense > 0.0:
				var mp_g = _plan_muro_prov(yo)
				if mp_g != null:
					return mp_g
				var pe_g = _plan_escudo(yo)
				if pe_g != null:
					return pe_g
			var pm_g = _plan_maza(yo)   # (01/12) el Grito y el Muro de la maza (con escudo o sin el)
			if pm_g != null:
				return pm_g
			var pgr_g = _plan_grandes(yo, obj)   # (02/12) Sed de sangre y Grito de guerra
			if pgr_g != null:
				return pgr_g
			# (30/11) EL FILO EMPONZOÑADO (y cualquier HABILIDAD que imbuye el arma): el piloto nunca la usaba (solo elige las
			# que pegan) y las tandas del Filo no median nada. Con el arma sin imbuir y la habilidad lista, la usa (y otra vez
			# al gastarse los usos). Si la lleva, NO se pone encima la imbuicion de su magia (la pisaria).
			var imb: AbilityData = _imbuidora(yo)
			if imb != null and _habilidad_lista(yo, imb) and yo.imbue_usos <= 0:
				_sim.piloto_sim._apuntar_accion("imbuye el arma (%s)" % imb.nombre)
				return {"que": "habilidad", "nombre": imb.nombre, "rango": 99999.0, "aliado": yo}
			if imb == null and not _usado.get(yo, {}).has("filo"):
				for s in yo.spells:
					if s.es_imbuicion() and yo.imbue_usos <= 0 and yo.imbue_pct <= 0.0 and s.coste_mana <= yo.current_mp:
						return {"que": "magia", "nombre": s.nombre, "rango": 99999.0, "aliado": yo, "marca": "filo"}
			if not _usado.get(yo, {}).has("manto"):
				for s in yo.spells:
					if not s.es_imbuicion() and s.tipo == SpellData.TipoEfecto.BUFF and s.coste_mana <= yo.current_mp:
						return {"que": "magia", "nombre": s.nombre, "rango": 99999.0, "aliado": yo, "marca": "manto"}
			return _plan_golpe(yo, obj)
		"mago":
			var cura2 = _plan_cura(yo, false)
			if cura2 != null:
				return cura2
			if _cb._aliados_vivos().size() > 1 and not _usado.get(yo, {}).has("buff"):
				for s in yo.spells:
					if s.tipo == SpellData.TipoEfecto.BUFF and s.forma_a_aliados and s.coste_mana <= yo.current_mp:
						return {"que": "magia", "nombre": s.nombre, "rango": 99999.0, "aliado": yo, "marca": "buff"}
			var m = _plan_hechizo(yo)
			if m != null:
				return m
			return {"que": "atacar", "rango": -1.0}
	return _plan_golpe(yo, obj)


# LAS POCIONES, como las usaria un jugador: la de vida a alguien de los suyos que este por debajo del 25 % (el mas tocado),
# no por cuatro rasguños; la de mana, el mago que ya no puede pagar ni su hechizo mas barato. Y nunca con la pelea casi
# ganada (lo que les queda a ellos cabe en un par de golpes tuyos).
const VIDA_POCION := 0.25

func _plan_pocion(yo: Combatant, rol: String):
	if Game.consumo.consumibles_total() <= 0:
		return null
	var b: BaseButton = _cb._action_buttons.get(4)
	if b == null or b.disabled:
		return null
	var les_queda: float = 0.0
	for e in _cb._enemies:
		if e.is_alive():
			les_queda += e.current_hp
	if les_queda <= yo.atk() * 2.0:
		return null
	var vida: ConsumableData = null
	var mana: ConsumableData = null
	for c in Game.consumables:
		if int(Game.consumables[c]) <= 0:
			continue
		if c.da_mana():
			mana = c
		elif c.cura_total > 0.0 or c.cura_pct > 0.0:
			vida = c
	if vida != null:
		var peor: Combatant = null
		var v_min: float = VIDA_POCION
		for a in _cb._aliados_vivos():
			var v: float = a.current_hp / maxf(1.0, a.max_hp)
			if v < v_min:
				v_min = v
				peor = a
		if peor != null:
			return {"que": "objeto", "nombre": vida.nombre, "aliado": peor, "rango": 99999.0}
	# con 'mana=real': no bebe otra mientras la anterior aun le esta soltando mana
	if mana != null and rol == "mago" and not (_mana_real and yo.regen_mana_turnos_pendientes() > 0):
		var barato: float = INF
		for s in yo.spells:
			if s.tipo == SpellData.TipoEfecto.ATAQUE:
				barato = minf(barato, s.coste_mana)
		if yo.current_mp < barato:
			return {"que": "objeto", "nombre": mana.nombre, "aliado": yo, "rango": 99999.0}
	return null


# CURAR: al de los suyos que este por debajo de VIDA_CURA (el mas tocado). 'solo_yo' = el guerrero solo se cura a si mismo.
func _plan_cura(yo: Combatant, solo_yo: bool):
	var cura: SpellData = null
	for s in yo.spells:
		if s.tipo == SpellData.TipoEfecto.CURACION and s.coste_mana <= yo.current_mp:
			cura = s
	if cura == null:
		return null
	var peor: Combatant = null
	var v_min: float = VIDA_CURA
	for a in ([yo] if solo_yo else _cb._aliados_vivos()):
		var v: float = a.current_hp / maxf(1.0, a.max_hp)
		if v < v_min:
			v_min = v
			peor = a
	if peor == null:
		return null
	return {"que": "magia", "nombre": cura.nombre, "rango": 99999.0, "aliado": peor}


# HASTA DONDE LLEGA UN HECHIZO desde los pies del mago (20/11): el cono, la linea y el rectangulo SALEN de el, asi que
# llegan lo que mide su largo (forma_radio); el resto, lo lejos que puede caer su centro (forma_rango). 0 = a cualquier
# distancia. Antes solo se miraba forma_rango, que las lineas no tienen: el mago lanzaba el Torrente (200) y el Pulso (150)
# desde 220 y casi nunca daba al muñeco solo (pillaba a 0,1 por lanzamiento).
static func _alcance_hechizo(s: SpellData) -> float:
	if int(s.forma) in [CombatFormas.Tipo.CONO, CombatFormas.Tipo.LINEA, CombatFormas.Tipo.RECTANGULO] and s.forma_radio > 0.0:
		return s.forma_radio
	return s.forma_rango


# EL MAGO: el hechizo y el sitio que mas daño esperan por turno de recitado (contando a cuantos pilla el area), entre los
# que puede pagar. Con alguien encima o algo cargado contra el, solo los de una frase (no le tiran el conjuro).
func _plan_hechizo(yo: Combatant):
	var tm = _cb.turno_mapa
	var lista: Array = _sim.piloto_sim._vivos_elegibles()
	var ocultos: bool = lista.is_empty()
	if ocultos:
		lista = _cb._enemies.filter(func(e): return e.is_alive())
	if lista.is_empty():
		return null
	var cerca: Combatant = _sim.piloto_sim._mas_cerca(tm.pies_de(yo), lista)
	var apurado: bool = _sim.piloto_sim._sitio_a_salvo(yo) != null or (cerca != null and tm.pies_de(cerca).distance_to(tm.pies_de(yo)) < DIST_SEGURA)
	# (20/11) Los MUÑECOS no pegan: con un muñeco al lado no hay prisa, y recita los hechizos largos (en el corro, con uno
	# pegado, solo lanzaba los de una frase y los demas no se median nunca).
	if lista.all(func(e): return e.es_dummy):
		apurado = false
	var mejor = null
	var mejor_d: float = 0.0
	for s in yo.spells:
		if s.tipo != SpellData.TipoEfecto.ATAQUE or s.coste_mana > yo.current_mp or s.dano_base <= 0.0:
			continue
		if apurado and s.frases.size() > 1:
			continue
		if ocultos and not tm.hechizos_mapa.usa_huella_hechizo(s):
			continue
		for e in lista:
			var d: float = 0.0
			for _i in 6:
				d += float(StatsMath.resolve_spell(yo, e, s, s.elemento, 1.0).damage)
			d /= 6.0
			# EL AREA: a cuantos mas pilla alrededor (el salpicon pega menos que el golpe principal)
			if s.salpica() or s.forma_radio > 0.0:
				var r: float = maxf(s.forma_radio, 40.0)
				var mas: int = 0
				for o in lista:
					if o != e and tm.pies_de(o).distance_to(tm.pies_de(e)) <= r:
						mas += 1
				d *= 1.0 + 0.6 * float(mas)
			d /= float(maxi(1, s.frases.size()))
			if d > mejor_d:
				mejor_d = d
				var llega: float = _alcance_hechizo(s)
				mejor = {"que": "magia", "nombre": s.nombre, "obj": e,
					"rango": llega * 0.85 if llega > 0.0 else 99999.0}
	# Y DESDE DONDE (19/11): un sitio seguro desde el que llegue, lo mas lejos que pueda de ellos
	if mejor != null:
		var q = _sitio_para_lanzar(yo, mejor["obj"], minf(float(mejor["rango"]), 99999.0))
		if q != null:
			mejor["ir_a"] = q
	return mejor


# Visible dentro de la pantalla de combate (la capa de la sala no se pinta: nadie la mira).
func _visible(c: CanvasItem) -> bool:
	var n: Node = c
	while n != null and n != _cb:
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		n = n.get_parent()
	return true


func _botones(nodo: Node) -> Array:
	var out: Array = []
	for h in nodo.get_children():
		if h is BaseButton and not (h as BaseButton).disabled and (h as Control).visible:
			out.append(h)
		out.append_array(_botones(h))
	return out
