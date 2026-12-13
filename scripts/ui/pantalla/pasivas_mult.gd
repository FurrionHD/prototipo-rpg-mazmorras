# ============================================================
# PASIVAS QUE MULTIPLICAN: defensas de los bichos, subditos, escudos de carne, furia, tributo y el daño apuntado
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# Un golpe del grupo a un enemigo: se lo apunta a QUIEN lo dio, no al lider. Es el mismo motivo por
# el que en el playtest habia un personaje con 44.435 de daño infligido y cero excelia: el contador
# iba al de cabeza y la excelia al que pegaba.
# LA PASIVA DEL ENEMIGO AL SER GOLPEADO (30/09, EnemyData.al_ser_golpeado): tras un golpe DE ARMA de 'quien' que ha
# entrado en 'obj'. En el mapa solo si le ha pegado de cerca (el hueco entre los dos, a un paso). Tira la probabilidad
# de la pasiva y, si sale, sus estados a quien le pego (con su resistencia, por la puerta comun) y su dibujo.
const HUECO_CUERPO_A_CUERPO := 30.0


# LAS PASIVAS DE LAS BESTIAS QUE TOCAN EL DAÑO DE UN GOLPE (30/09): lo que multiplica el golpe de ARMA de 'atacante' a
# 'defensor', sea de los tuyos o suyo. Caparazon (de frente, en el mapa, la mitad; aturdida se vuelca y le entra
# mas) y Olor a sangre (a quien sangra le pega mas). Lo aplica cada sitio que resuelve un golpe, sobre el resultado.
func _mult_pasivas(atacante: Combatant, defensor: Combatant) -> float:
	if atacante == null or defensor == null:
		return 1.0
	var m: float = 1.0
	if defensor.volteo_mult != 1.0 and defensor.aturdido():
		m *= defensor.volteo_mult
	elif defensor.caparazon_frente != 1.0 and _pantalla.turno_mapa.impactos.cubre_de_frente(defensor, atacante):
		m *= defensor.caparazon_frente
	# (31/10) EL FRENTE BLINDADO del Rey del desguace: por delante (su cono) la chatarra se come parte del golpe de arma.
	elif defensor.frente_blindado > 0.0 and _pantalla.turno_mapa.impactos.de_frente(defensor, atacante, defensor.frente_angulo):
		m *= 1.0 - defensor.frente_blindado
	if atacante.olor_sangre_mult != 1.0 and defensor.has_status(StatusEffects.Id.SANGRADO):
		m *= atacante.olor_sangre_mult
	# EMBOSCADA (la araña): a quien esta pegado en su telaraña.
	if atacante.emboscada_mult != 1.0 and defensor.has_status(StatusEffects.Id.PEGAJOSO):
		m *= atacante.emboscada_mult
	# (27/11, espada larga) ABRIR PASO (Guardia vencida) y
	# ¡AHORA! (Guardia rota): los compañeros del que puso el estado le pegan mas.
	var bv = defensor.get_status(StatusEffects.Id.GUARDIA_VENCIDA)
	if bv != null:
		var mejor_ap: float = 0.0
		for a in bv.autores:
			if a["c"] != atacante:
				mejor_ap = maxf(mejor_ap, float((a["ex"] as Dictionary).get("abre_paso", 0.0)))
		m *= 1.0 + mejor_ap
	# (30/11) ENTRE TU Y YO (Provocacion, Duelo): quien le reto le pega mas.
	var rt = defensor.get_status(StatusEffects.Id.RETADO)
	if rt != null and rt.autor == atacante:
		m *= 1.0 + float(rt.extra("duelo_entre"))
	# (30/11) LOS DOS A UNA (Escolta): el escolta y el escoltado, al recien golpeado, hasta el turno del escolta.
	if defensor.has_meta(&"dos_a_una"):
		var dau: Array = defensor.get_meta(&"dos_a_una")
		if dau.size() == 4 and (dau[0] == atacante or dau[1] == atacante) and is_instance_valid(dau[0]) \
				and (dau[0] as Combatant).turnos_propios == int(dau[3]):
			m *= 1.0 + float(dau[2])
	if defensor.has_meta(&"ahora") and defensor.has_status(StatusEffects.Id.ATURDIDO):
		var ah: Array = defensor.get_meta(&"ahora")
		if ah.size() == 2 and ah[0] != atacante:
			m *= 1.0 + float(ah[1])
	# REY DE LA CAMADA: las de su familia pegan mas mientras el viva.
	m *= _mult_camada(atacante)
	# RABIA DEL GUARDIAN (el Minotauro): en rabia pega mas.
	if atacante.en_rabia():
		m *= atacante.rabia_mult
	# (07/10) LA RABIA POR TRAMOS del Rey destronado: +10 % por cada cuarto de vida perdido.
	m *= atacante.mult_rabia_tramos()
	# EL DECRETO del Rey tirano: sus subditos le pegan mas al marcado.
	if defensor.has_status(StatusEffects.Id.DECRETO) and es_subdito(atacante):
		m *= defensor.decreto_mult
	return m * _pantalla.habilidades.tiro.mult_pasivo(atacante, defensor)   # (03/12) el arco y la ballesta


# ============================================================
#  LOS ENEMIGOS QUE DEFIENDEN (09/11, fase 2 tanda 3b, tu personaje florecido). Hasta el, ningun enemigo defendia: tus
#  golpes iban siempre con defending = false. Ahora el florecido puede estar DEFENDIENDO (Golpe de escudo, Muro, Voto de
#  guardia), EN GUARDIA (En guardia, Postura de rodela) o CUBRIENDO a un bicho (Muro). Lo miran tu basico, tus habilidades
#  y las entradas por detras de los tuyos, como la rama del enemigo lo mira contra ti. La magia no se para con la guardia.
# ============================================================
# ¿'obj' (un enemigo) te para este golpe de 'quien'? En el mapa, solo si le viene de frente.
func enemigo_defiende(obj: Combatant, quien: Combatant) -> bool:
	if obj == null or not _pantalla._enemies.has(obj):
		return false
	return (bool(_pantalla._defendiendo.get(obj, false)) or obj.en_guardia) and _pantalla.turno_mapa.impactos.cubre_de_frente(obj, quien)


# A quien le llega tu golpe si 'obj' (un enemigo) lo tiene cubierto otro de los suyos (el Muro del florecido). La misma
# regla que contra ti (CombatObjetivos._redirigir_cobertura): solo el objetivo principal.
func cobertura_enemiga(obj: Combatant) -> Combatant:
	if obj == null or not _pantalla._enemies.has(obj):
		return obj
	return _pantalla.objetivos._redirigir_cobertura(obj)


# SU RESPUESTA a tu golpe: si lo ESQUIVA en guardia (En guardia), contraataca; si lo PARA defendiendo con escudo pequeño,
# a veces responde. Las dos que tienes tu (CombatEnemigos._contraatacar / _riposte_bloqueo), del otro lado. Devuelve el
# texto para el registro ("" si no responde). Se dibuja al momento.
func respuesta_enemiga(obj: Combatant, quien: Combatant, evadido: bool, defendiendo: bool) -> String:
	if obj == null or quien == null or not _pantalla._enemies.has(obj) or not obj.is_alive() or not quien.is_alive():
		return ""
	var txt: String = ""
	if evadido:
		if obj.en_guardia and _pantalla.enemigos.defensa_jugador._devuelve_en_guardia(obj, quien):
			txt = _pantalla.enemigos.defensa_jugador._contraatacar(quien, obj)
	else:
		txt = _pantalla.enemigos.defensa_jugador._riposte_bloqueo(quien, obj, defendiendo)
	_pantalla.enemigos.defensa_jugador._soltar_contraataques()
	return txt


# UN SUBDITO del Rey (07/10, los mutantes del Rey Slime): un slime de su bando que no es un rey (Combatant.es_rey: el de
# la corona, mute o no; el destronado tampoco tiene sequito pero sigue siendo rey).
func es_subdito(c: Combatant) -> bool:
	return c != null and c.es_slime and not c.es_rey and _pantalla._enemies.has(c)


# ESCUDO DE SUBDITOS (07/10, el Rey tirano, ver MutacionData): un golpe de arma a EL SOLO, con un subdito pegado (a un paso,
# como cuerpo a cuerpo): a veces (35 %) el subdito se pone delante y se lo come entero. Devuelve a quien le llega el golpe.
func escudo_subdito(obj: Combatant, quien: Combatant) -> Combatant:
	if obj == null or obj.escudo_subditos_prob <= 0.0 or not _pantalla._enemies.has(obj) or not obj.is_alive() or _pantalla._espejo:
		return obj
	var cerca: Array = []
	for s in _pantalla._enemies:
		var sc: Combatant = s
		if sc != obj and sc.is_alive() and es_subdito(sc) and (_pantalla.turno_mapa.hueco_entre(sc, obj) <= HUECO_CUERPO_A_CUERPO):
			cerca.append(sc)
	if cerca.is_empty() or randf() >= obj.escudo_subditos_prob:
		return obj
	var escudo: Combatant = cerca[randi() % cerca.size()]
	_pantalla._log_extra("🛡 %s se lanza delante de %s y se come el golpe de %s" % [_pantalla._etq(escudo), _pantalla._etq(obj),
		quien.nombre if quien != null else "los tuyos"])
	return escudo


# ESCUDO DE CARNE (31/10, los mutantes del rey rata, ver MutacionData): un golpe de arma de 'quien' a EL, con una rata
# suya pegada (a un paso): escudo_carne_prob de que ella se lleve escudo_carne_frac del golpe ('estilo', con su numero).
# Devuelve lo que le queda a el. El del Rey slime (escudo_subdito) cambia el objetivo entero; este lo parte.
func escudo_carne(obj: Combatant, dmg: float, quien: Combatant, estilo: int) -> float:
	if obj == null or obj.escudo_carne_prob <= 0.0 or dmg <= 0.0 or not _pantalla._enemies.has(obj) or not obj.is_alive() or _pantalla._espejo:
		return dmg
	var cerca: Array = []
	for s in _pantalla._enemies:
		var sc: Combatant = s
		if sc != obj and sc.is_alive() and sc.familia == obj.familia \
				and (_pantalla.turno_mapa.hueco_entre(sc, obj) <= HUECO_CUERPO_A_CUERPO):
			cerca.append(sc)
	if cerca.is_empty() or randf() >= obj.escudo_carne_prob:
		return dmg
	var rata: Combatant = cerca[randi() % cerca.size()]
	var parte: float = dmg * obj.escudo_carne_frac
	rata.take_damage(parte)
	_pantalla.efectos._fx_golpe(quien, rata, parte, false, false, Elementos.Elemento.NINGUNO, estilo, 1.0, false, "",
		AbilityData.Gesto.QUIETO, null)
	_apuntar_dano(rata, parte, quien)
	_pantalla._log_extra("🐀 %s se mete en medio y se lleva %s de daño del golpe a %s" % [_pantalla._etq(rata), Mod._n(parte), _pantalla._etq(obj)])
	return dmg - parte


# LA FURIA DE REY (31/10, los mutantes del rey rata, ver MutacionData): al caer una rata, su rey (el de su familia que
# tenga Furia) se lleva una carga de FURIA_REY (hasta furia_max) y sus turnos se renuevan. Solo quien ejecuta la pelea;
# el estado viaja a los espejos como los demas.
# (26/11, espada corta) CAZA (Señalar el hueco): cae el marcado (lo tumbe quien lo tumbe) y la habilidad de quien le marco
# vuelve a estar lista.
func _caza_del_marcado(muerto: Combatant) -> void:
	if muerto == null:
		return
	var h = muerto.get_status(StatusEffects.Id.HUECO_SENALADO)
	if h == null:
		return
	for a in h.autores:   # (26/11) cada autor con Caza, la suya
		if not bool((a["ex"] as Dictionary).get("caza", false)) or not (a["c"] is Combatant) \
				or not (a["c"] as Combatant).is_alive() or not (a["ab"] is AbilityData):
			continue
		(a["c"] as Combatant).ability_cooldowns.erase(a["ab"])
		_pantalla._log_extra("%s puede volver a señalar: %s está lista" % [(a["c"] as Combatant).nombre, (a["ab"] as AbilityData).nombre])


func _furia_rey(muerto: Combatant) -> void:
	if muerto == null or _pantalla._espejo or muerto.furia_por_muerte > 0.0:
		return
	for r in _pantalla._enemies:
		var rey: Combatant = r
		if rey == muerto or not rey.is_alive() or rey.furia_por_muerte <= 0.0 or rey.familia != muerto.familia:
			continue
		rey.apply_status(StatusEffects.Id.FURIA_REY, rey.furia_turnos, -1.0, 1, false, rey.furia_max,
			1.0 + rey.furia_por_muerte)
		var inst = rey.get_status(StatusEffects.Id.FURIA_REY)
		_pantalla._log_extra("😤 %s ve caer a %s y se enfurece (+%d%% de daño)" % [_pantalla._etq(rey), muerto.nombre,
			roundi(rey.furia_por_muerte * 100.0 * float(inst.stacks if inst != null else 1))])


# EL RACIMO SE DESHACE (18/11, la Piña negra): al caer una de sus crias, a la madre (viva) se le cuenta (crias_muertas) y su
# Racimo pierde racimo_por_cria (Combatant.racimo_ahora). Solo quien ejecuta la pelea.
func _cria_muerta(muerto: Combatant) -> void:
	if muerto == null or _pantalla._espejo:
		return
	var madre: Combatant = muerto.madre_cria
	muerto.madre_cria = null   # una vez
	if madre == null or not madre.is_alive() or madre.racimo_reduce <= 0.0:
		return
	madre.crias_muertas += 1
	_pantalla._log_extra("🍇 Cae una cría de %s: su racimo aguanta menos (%d %% menos de daño)" % [_pantalla._etq(madre),
		roundi(madre.racimo_ahora() * 100.0)])


# TRIBUTO (07/10, el Rey tirano, ver MutacionData): al caer uno de sus subditos, el rey recoge su cristal y se cura una
# parte de su vida (5 %). Solo quien ejecuta la pelea.
func _tributo(muerto: Combatant) -> void:
	if muerto == null or not es_subdito(muerto) or _pantalla._espejo:
		return
	for r in _pantalla._enemies:
		var rey: Combatant = r
		if rey == muerto or not rey.is_alive() or rey.tributo_cura <= 0.0:
			continue
		var cura: float = rey.max_hp * rey.tributo_cura
		rey.heal(cura)
		_pantalla.efectos._fx_golpe(muerto, rey, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.REY_TRIBUTO, 1.0, true)
		_pantalla._update_hp()
		_pantalla._log_extra("👑 %s se queda el cristal de %s y recupera %s de vida" % [_pantalla._etq(rey), muerto.nombre, Mod._n(cura)])


# El empujon del Rey de la camada a 'atacante' (1 si no es de ninguna camada con rey vivo).
func _mult_camada(atacante: Combatant) -> float:
	if atacante == null or not _pantalla._enemies.has(atacante) or atacante.camada_mult != 1.0:
		return 1.0
	for e in _pantalla._enemies:
		if e != atacante and e.is_alive() and e.camada_mult != 1.0 and e.familia == atacante.familia:
			return e.camada_mult
	return 1.0


# BEBE LA LUZ (18/11, los mutantes del chillon): a cada bicho con la pasiva le apunta cuantos de los tuyos estan A oscuras
# ahora (Combatant.bebe_luz_n), que es lo que leen su velocidad (spd) y su daño (atk, atk_magico). Va en cada tic de las
# barras: el estado entra y sale a mitad de pelea y la barra tiene que notarlo en el momento.
func _contar_a_oscuras() -> void:
	var n: int = -1
	for e in _pantalla._vivos():
		if e.bebe_luz_vel <= 0.0 and e.bebe_luz_dano <= 0.0:
			continue
		if n < 0:
			n = 0
			for a in _pantalla._aliados_vivos():
				if a.has_status(StatusEffects.Id.A_OSCURAS):
					n += 1
		e.bebe_luz_n = n


# Aplica _mult_pasivas a un resultado de StatsMath.resolve_attack y lo cuenta en el log si cambia algo.
func _aplicar_pasivas(result: Dictionary, atacante: Combatant, defensor: Combatant) -> void:
	if result.get("evaded", false):
		# SE APARTA DE UN SALTO (30/10, la rata sombria): si esquiva un golpe CUERPO A CUERPO de los tuyos.
		if defensor != null and defensor.salto_esquiva > 0.0 and atacante != null \
				and _pantalla._enemies.has(defensor) and not _pantalla._enemies.has(atacante) and not atacante.a_distancia:
			_pantalla.turno_mapa.impactos.pedir_salto_atras(defensor, atacante, defensor.salto_esquiva)
		return
	# EN EL AIRE (la gargola cargando el Picado): el golpe de arma de los tuyos no le llega. Aqui solo pasan golpes de
	# arma (la magia va por otro camino), asi que el hechizo si entra.
	if defensor != null and defensor.volando() and _pantalla._enemies.has(defensor) and not _pantalla._enemies.has(atacante):
		result["evaded"] = true
		_pantalla._log_extra("%s está en el aire: no le llega" % _pantalla._etq(defensor))
		return
	# (26/11, espada corta) A POR EL: al del Hueco señalado con el nodo, el compañero que le pega recupera energia.
	if defensor != null and atacante != null and _pantalla._aliados.has(atacante):
		var h = defensor.get_status(StatusEffects.Id.HUECO_SENALADO)
		if h != null:   # (26/11) la de cada autor con A por el, a SUS compañeros (no a el mismo); la mas alta
			var mejor_e: float = 0.0
			for a in h.autores:
				if a["c"] != atacante:
					mejor_e = maxf(mejor_e, float((a["ex"] as Dictionary).get("energia", 0.0)))
			if mejor_e > 0.0:
				atacante.regen_energy(mejor_e * atacante.max_energy)
	var m: float = _mult_pasivas(atacante, defensor)
	if m == 1.0:
		return
	result.damage = maxf(0.1, float(result.damage) * m)
	if defensor.volteo_mult != 1.0 and defensor.aturdido():
		_pantalla._log_extra("%s está volcada y enseña la tripa" % _pantalla._etq(defensor))
	elif defensor.caparazon_frente != 1.0 and m < 1.0:
		_pantalla._log_extra("el caparazón de %s para el golpe de frente" % _pantalla._etq(defensor))
	elif defensor.frente_blindado > 0.0 and m < 1.0:
		_pantalla._log_extra("🛡 la chatarra de %s se come el golpe de frente: ¡rodéalo!" % _pantalla._etq(defensor))
	elif atacante.olor_sangre_mult != 1.0:
		_pantalla._log_extra("%s huele la sangre de %s" % [_pantalla._etq(atacante), defensor.nombre])
	elif atacante.emboscada_mult != 1.0:
		_pantalla._log_extra("%s caza a %s en su telaraña" % [_pantalla._etq(atacante), defensor.nombre])


func _apuntar_dano(objetivo: Combatant, dmg: float, quien: Combatant, mult_amenaza: float = 1.0) -> void:
	# LA AMENAZA (30/09): pegarle a ESE enemigo te sube en SU tabla. Es el unico sitio por el que pasan todos los
	# golpes de los tuyos a un enemigo. 'mult_amenaza': los golpes de escudo (CombatObjetivos.AMENAZA_ESCUDO).
	if objetivo != null and quien != null and dmg > 0.0 and _pantalla._enemies.has(objetivo):
		objetivo.sumar_amenaza(quien, dmg * _pantalla.objetivos.generacion_amenaza(quien) * mult_amenaza)
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(quien)
	Game.contadores.contar_dano_infligido(dmg, pj)
	if pj != null and objetivo != null:
		_pantalla._ultimo_en_golpear[objetivo] = pj
	# (30/11, el jefe: "como en HSR, sobre el daño que has hecho un porcentaje fijo que no se vea afectado por la defensa")
	# LIDERAZGO / BANDERA (Voz de mando): tras cada golpe de quien la lleva, ese % del daño que ha hecho entra aparte como DAÑO
	# VERDADERO: no lo toca nada (ni defensa, ni bloqueo, ni multiplicadores). Aqui pasan todos los golpes de los tuyos.
	if dmg > 0.0:
		_pantalla._detonar_hueco(objetivo, quien)
		_pantalla.habilidades.tiro.detonar(objetivo)   # (03/12) el virote DETONADOR (Virote de clavo)
		# (02/12) SED QUE CURA (Sed de sangre): mientras dure su Fortaleza, un % del daño que hace, de vida.
		var sed_f = quien.get_status(StatusEffects.Id.FORTALEZA) if quien != null and quien.is_alive() and _pantalla._aliados.has(quien) else null
		if sed_f != null and float(sed_f.extra("sed_cura")) > 0.0:
			quien.heal(dmg * float(sed_f.extra("sed_cura")))
	if not _en_verdadero and quien != null and objetivo != null and dmg > 0.0 and _pantalla._enemies.has(objetivo) and objetivo.is_alive():
		var voz_v = quien.get_status(StatusEffects.Id.VOZ_MANDO)
		if voz_v != null and float(voz_v.extra("lider")) > 0.0:
			var verdadero: float = dmg * float(voz_v.extra("lider"))
			_en_verdadero = true
			objetivo.take_damage(verdadero)
			_pantalla.efectos.verdadero.aparte(objetivo, verdadero)   # (13/12) su numero, debajo del golpe
			_pantalla._log_extra("%s: +%d de daño verdadero (Liderazgo)" % [_pantalla._etq(objetivo), roundi(verdadero)])
			_apuntar_dano(objetivo, verdadero, quien)
			_en_verdadero = false


var _en_verdadero: bool = false   # (30/11) el daño verdadero del Liderazgo no genera otro
