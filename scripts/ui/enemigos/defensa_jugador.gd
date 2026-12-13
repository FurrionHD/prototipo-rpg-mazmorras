# ============================================================
# LO QUE PASA AL ENCAJAR: efectos, contraataques, parar, esquivar en guardia y runas
# (tema de combat_enemigos.gd: combat.enemigos.defensa_jugador; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _PorNivel = preload("res://scripts/items/habilidad/habilidad_por_nivel.gd")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _enemy_tirar_efectos(e: Combatant, ab: AbilityData, victima: Combatant, escala_mag: float = 1.0,
		filtro: String = "todos", escala_prob: float = 1.0) -> Array:
	var out: Array = []
	for a in ab.efectos:
		if a.estado < 0:
			continue
		# (20/11) los de UNA FASE DE LA LUNA (la Caida del Cazador lunar), solo si la lanza en esa fase
		if int(a.solo_fase_luna) >= 0 and e.fase_luna != int(a.solo_fase_luna):
			continue
		var al_jugador: bool = a.en_objetivo
		if filtro == "objetivo" and not al_jugador:
			continue   # los buffs propios no se reparten por objetivo (se aplican una vez aparte)
		if filtro == "self" and al_jugador:
			continue   # aqui solo van los buffs a si mismo
		# A QUIEN cae. Los buffs propios pueden ir a TODO SU BANDO (a_todo_el_grupo), igual que en la
		# rama del jugador: hoy ningun bicho lo usa, pero las dos ramas tienen que contestar lo mismo
		# — desincronizarlas es exactamente lo que dejo ocho habilidades del jugador sin funcionar.
		var destinos_e: Array = []
		if al_jugador:
			destinos_e.append(victima)
		elif bool(a.a_todo_el_grupo):
			for otro in _pantalla._vivos():
				destinos_e.append(otro)
		else:
			destinos_e.append(e)
		var objetivo: Combatant = destinos_e[0]
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		if objetivo.es_inmune(a.estado):   # incluye la inmunidad derivada de su AFINIDAD elemental
			# Si lo que te ha librado es el MANTO, se le cobra una carga (no te queman, no te mojan,
			# no te electrizan). Las otras vias de es_inmune no son suyas y no le gastan nada.
			if al_jugador and objetivo.inmune_por_afinidad(a.estado):
				objetivo.gastar_imbue_defensiva()
			if al_jugador:
				_pantalla.control_golpe.aviso_inmune(objetivo, e)
			continue   # apply_status ya lo avisaria, pero asi no ensucia el log de aplicados
		# Solo los estados que te LANZAN a ti se resisten; los buffs propios siempre prenden.
		# escala_prob < 1.0 en los SECUNDARIOS del area cuando la habilidad lo pide (el lento pilla
		# menos a los lados). No toca a los buffs propios (siempre prenden).
		var p: float = a.prob
		var p_pelada: float = p   # la misma probabilidad SIN el descuento del manto
		if al_jugador:
			# Por la puerta comun, igual que las vias del jugador: la eficacia DEL BICHO contra tu
			# resistencia. Su afinidad, tu stun_resist y el Rayo entran ya dentro.
			p = StatusEffects.prob_final(a.prob * escala_prob, e, victima, a.estado)
			p_pelada = StatusEffects.prob_final(a.prob * escala_prob, e, victima, a.estado, false)
		var tirada: float = randf()
		if al_jugador:
			victima.anotar_intento_estado(e, a.estado, tirada < p)   # entrena Voluntad, entre o no
		if tirada >= p:
			# ¿Te ha salvado el manto? Solo si esta tirada HABRIA entrado sin su descuento.
			if al_jugador and tirada < p_pelada:
				victima.gastar_imbue_defensiva()
			continue
		# escala_mag < 1.0 en los SECUNDARIOS del area: el fuego/veneno que salpica a los lados es
		# de la mitad (misma prob). 1.0 en el principal y en single/reparto.
		# (el fuego arde un % del golpe: su ataque por lo que pega la habilidad)
		# (10/10) del golpe REAL que le acaba de entrar a la victima, si viene de uno (ya lleva su escala: el de los lados pega
		# menos); si no (una pasiva, un charco), como siempre
		var mag_real: float = StatusEffects.magnitud_del_golpe(int(a.estado), victima if al_jugador else null,
			float(a.fraccion_golpe)) if a.magnitud < 0.0 else -1.0
		var mag: float = mag_real if mag_real >= 0.0 else StatusEffects.app_magnitude(a, e.atk(), e.motion_value,
			e.atk() * (ab.dano_mult if ab != null and ab.dano_mult > 0.0 else 1.0)) * escala_mag
		# Aplica los stacks de uno en uno (los independientes/merge suben stack por llamada).
		var solo_barra: String = ""   # (01/12) un control que solo ha llenado parte de la barra del tuyo
		for d_e in destinos_e:
			if d_e == null or not d_e.is_alive():
				continue
			for _s in maxi(1, a.stacks):
				d_e.apply_status(a.estado, a.turns, mag, 1, false, a.cap, a.mult)
			if al_jugador and d_e.ultimo_control_cargas:
				solo_barra = d_e.texto_barra(int(a.estado))
		out.append(solo_barra if solo_barra != "" else (nom if al_jugador else "%s (a sí mismo)" % nom))
	# SUS REFUERZOS (Avivado, Afilado): lo que añaden sus golpes mientras los lleve (06/10).
	if victima != null and _pantalla._aliados.has(victima) and ab != null and ab.dano_mult > 0.0:
		out.append_array(e.tirar_refuerzo(victima, e.atk() * ab.dano_mult))
	return out


# LOS CONTRAATAQUES SE VEN AL FINAL, no en mitad del golpe del bicho. El riposte se RESUELVE en el
# instante de la esquiva (tiene que ser asi: el bicho puede morirse y dejar de pegar), pero su
# DIBUJO se guarda aqui y se suelta cuando la accion enemiga ha terminado.
#
# Sin esto se encolaba en la misma tanda que el golpe que acababa de esquivar y las dos cosas caian
# juntas: no se leia "me ataca, lo esquivo, le devuelvo", se veia un unico borron. Y no basta con
# darle un numero de tanda alto -- CombatFX ordena las tandas por el ORDEN EN QUE APARECEN en la
# cola, no por su numero (ver arrancar_cola) --, hay que encolarlo de verdad mas tarde.
var _contras_pendientes: Array = []


# Suelta los dibujos guardados, cada uno en su propia tanda, DETRAS de todo lo del bicho.
func _soltar_contraataques() -> void:
	if _contras_pendientes.is_empty() or _pantalla._fx == null:
		return
	for c in _contras_pendientes:
		# Una tanda nueva por contraataque: caen uno detras de otro, no todos a la vez.
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
		_pantalla.efectos._fx_golpe(c["a"], c["v"], float(c["dmg"]), bool(c["crit"]), bool(c["evadido"]),
			int(c["elem"]), int(c["estilo"]))
		_pantalla.efectos.verdadero.de_golpe(c["a"], c["v"], float(c["dmg"]), false, 0.0, float(c.get("parte", 0.0)))   # (13/12)
	_contras_pendientes.clear()


# RIPOSTE AL BLOQUEAR (escudo pequeño). El hermano del de esquivar: aquel es de la POSTURA del
# estoque, este es del ESCUDO que llevas. Devuelve "" si no salta.
#
# TRES CONDICIONES, y ninguna es el daño:
#   - 'defendiendo': solo con la guardia ARRIBA. Es lo que lo convierte en una decision (gastas el
#     turno en Defender, o lo traes de gorra con el Golpe de escudo) y no en un peaje pasivo.
#   - probabilidad: devolver CADA golpe que paras es roto. Por eso la rodela va al 35% y no al 100%.
#   - los dos vivos. Un riposte puede matar al bicho en mitad de su propio turno.
# OJO CON EL MUÑECO: el Saco pega con dummy_dmg_out_mult = 0, asi que su golpe hace 0 de daño pero
# SE RESUELVE igual. Si esto se gateara por 'dmg > 0' no saltaria nunca contra el, y probarlo ahi
# daria un falso negativo. Se gatea por defendiendo + acierto, que es lo que de verdad pasa.
#
# NO pasa por StatusEffects.prob_final: esa es la puerta de los ESTADOS. Meter aqui la resistencia
# del bicho significaria que un jefe "resiste" que le devuelvas el golpe, y eso no quiere decir nada.
func _riposte_bloqueo(atacante: Combatant, victima: Combatant, defendiendo: bool) -> String:
	if not defendiendo or atacante == null or victima == null:
		return ""
	if not atacante.is_alive() or not victima.is_alive():
		return ""
	var p: float = victima.escudo_contra_prob
	if p > 0.0:
		p += victima.escudo_contra_extra   # (26/11) Escudo que devuelve
	if p <= 0.0 or randf() >= p:
		return ""
	return _contraatacar(atacante, victima, victima.escudo_contra_mult, true)


# (30/11) LAS FACULTADES DEL BOTON DEFENDER QUE SALTAN AL PARAR UN GOLPE (arbol del basico del escudo): solo si defiendes
# con el boton y el golpe ha conectado. Pequeño: Parada y respuesta, Desviar, Golpe del umbo, Atar la hoja. Grande: Castigo.
# Devuelve lo que añadir al registro del golpe ("" si nada).
func al_parar(atacante: Combatant, victima: Combatant, dmg: float, defendiendo: bool) -> String:
	if not defendiendo or atacante == null or victima == null:
		return ""
	if victima.en_guardia:   # (30/11, Postura de rodela) parar tambien cuenta
		victima.guardia_tocada = true
		if victima.guardia_lee > 0.0:
			victima.crit_siguiente = maxf(victima.crit_siguiente, victima.guardia_lee)
			victima.crit_siguiente_vivo = false
	# (01/12, Aplastamiento) REBOTAR EL GOLPE: cubierto tras el, al que te pega y se lo paras, menos barra.
	var rec_txt: String = ""
	if victima.rebota_cubierto > 0.0 and atacante.is_alive() and _pantalla._gauge.has(atacante) 			and not atacante.plantado_por_muro() and not atacante.carne_plantado():
		_pantalla._gauge[atacante] = float(_pantalla._gauge[atacante]) - _pantalla.UMBRAL * victima.rebota_cubierto
		rec_txt += "  El golpe rebota en la maza: %s se retrasa." % _pantalla._etq(atacante)
	# (30/11, Golpe de escudo) GUARDIA QUE RECUPERA: en la guardia que te deja, energia por cada golpe parado.
	if victima.guardia_recupera > 0.0 and victima.guardia_recupera_quedan > 0 and victima.is_alive():
		victima.guardia_recupera_quedan -= 1
		victima.regen_energy(victima.guardia_recupera * victima.max_energy)
		rec_txt += "  Recupera aliento tras el escudo."
	if not victima.defiende_boton or victima.fac_escudo.is_empty():
		return rec_txt
	if not atacante.is_alive() or not victima.is_alive() or not _pantalla._enemies.has(atacante):
		return ""
	var txt: String = ""
	# PARADA Y RESPUESTA: tu siguiente ataque, +v por golpe parado (hasta 'cargas' veces).
	var pr: float = victima.fac_e("parada_respuesta")
	if pr > 0.0:
		var tope: float = pr * victima.fac_e_param("parada_respuesta", "cargas")
		victima.extra_siguiente = minf(victima.extra_siguiente + pr, maxf(tope, victima.extra_siguiente))
		txt += "  Parada: su siguiente ataque, +%d %%." % roundi(victima.extra_siguiente * 100.0)
	# DESVIAR: un % de lo que traia el golpe (antes de tu bloqueo) a otro enemigo pegado.
	var dv: float = victima.fac_e("desviar")
	if dv > 0.0:
		var otro: Combatant = null
		for en in _pantalla._vivos():
			if en != atacante and (_pantalla.turno_mapa.llega(victima, en)):
				otro = en
				break
		if otro != null:
			var d: float = dv * dmg / maxf(0.1, 1.0 - victima.defend_block)
			otro.take_damage(d)
			_pantalla.pasivas_mult._apuntar_dano(otro, d, victima)
			txt += "  Lo desvía hacia %s (%s)." % [_pantalla._etq(otro), _pantalla._n(d)]
			if not otro.is_alive():
				_pantalla.muertes._morir_enemigo(otro)
	# GOLPE DEL UMBO: retrasa al que te ha pegado.
	var gu: float = victima.fac_e("golpe_umbo")
	if gu > 0.0 and randf() < StatusEffects.prob_final(gu, victima, atacante, StatusEffects.Id.ATURDIDO):
		if _pantalla._gauge.has(atacante):
			_pantalla._gauge[atacante] -= _pantalla.UMBRAL * victima.fac_e_param("golpe_umbo", "retraso")
		txt += "  El umbo le retrasa."
	# ATAR LA HOJA: Hoja trabada (-20 % de ataque 1 turno).
	var ah: float = victima.fac_e("atar_hoja")
	if ah > 0.0 and randf() < StatusEffects.prob_final(ah, victima, atacante, StatusEffects.Id.HOJA_TRABADA):
		atacante.apply_status(StatusEffects.Id.HOJA_TRABADA, 1)
		txt += "  Le traba la hoja."
	# CASTIGO (grande): se come un % de tu defensa, una vez por enemigo y turno tuyo.
	var ca: float = victima.fac_e("castigo")
	if ca > 0.0 and not victima.fac_castigados.has(atacante.get_instance_id()):
		victima.fac_castigados[atacante.get_instance_id()] = true
		var dc: float = StatsMath.damage(ca * (victima.def_value() + victima.defend_defense), atacante.def_value())
		atacante.take_damage(dc)
		_pantalla.pasivas_mult._apuntar_dano(atacante, dc, victima)
		txt += "  Castigo: %s se come %s." % [_pantalla._etq(atacante), _pantalla._n(dc)]
	return rec_txt + txt


# EN GUARDIA SOLO DEVUELVE LO QUE LLEGA: en el mapa, el que esquiva tiene que tener al atacante a su
# alcance. Lo que te tiran desde lejos lo esquivas y ya (24/09, lo pidio el). En la fila, siempre.
func _devuelve_en_guardia(quien: Combatant, atacante: Combatant) -> bool:
	if _pantalla.turno_mapa.llega(quien, atacante):
		return true
	# (25/11) SALIR AL PASO (En guardia): si con un paso corto le alcanzas, lo das y se la devuelves.
	if quien.guardia_paso > 0.0 and _pantalla.turno_mapa.hueco_entre(quien, atacante) \
			<= _pantalla.turno_mapa.alcance_de(quien) + quien.guardia_paso:
		_pantalla.turno_mapa.deslices.pedir_juntar(quien, atacante, quien.guardia_paso)
		return true
	return false


# (25/11) CADA GOLPE ESQUIVADO EN GUARDIA (los del arbol de En guardia): RESPIRO (energia) y PACIENCIA (Al acecho).
func al_esquivar_en_guardia(quien: Combatant, atacante: Combatant = null) -> void:
	if quien == null or not quien.is_alive():
		return
	# (30/11, Postura de rodela) BAILAR, FUERA DE ALCANCE, LEER EL GOLPE; y la postura ya no es "barata"
	quien.guardia_tocada = true
	if quien.guardia_baila > 0.0 and _pantalla._gauge.has(quien):
		_pantalla._gauge[quien] = float(_pantalla._gauge[quien]) + _pantalla.UMBRAL * quien.guardia_baila
	if quien.guardia_aparta > 0.0 and atacante != null and not _pantalla._espejo:
		_pantalla.turno_mapa.impactos.pedir_retirada(quien, atacante, quien.guardia_aparta)
	if quien.guardia_lee > 0.0:
		quien.crit_siguiente = maxf(quien.crit_siguiente, quien.guardia_lee)
		quien.crit_siguiente_vivo = false
	if quien.guardia_respiro > 0.0:
		quien.regen_energy(quien.guardia_respiro * quien.max_energy)
	if quien.guardia_paciencia:
		quien.apply_status(StatusEffects.Id.AL_ACECHO, -1)


# CONTRAATAQUE: devuelves el golpe con el arma principal. Aplica el daño al enemigo y devuelve el
# texto para el log.
# 'atacante' es QUIEN TE HA GOLPEADO, y no tu objetivo seleccionado: el riposte responde al
# que se te ha echado encima. Si pegase a tu objetivo, con varios enemigos estarias hiriendo
# a uno que no te ha tocado, y a la vez dejando ileso al que si.
# 'quien' es EL QUE HA PARADO O ESQUIVADO, no necesariamente el que tiene el turno: el enemigo pega
# a cualquiera de los tuyos y el riposte es de quien encaja el golpe.
#
# HAY DOS RIPOSTES Y ESTA FUNCION SIRVE A LOS DOS. Son cosas distintas y conviven:
#   - AL ESQUIVAR: la postura del estoque (en_guardia, KAN-57). Es el original.
#   - AL BLOQUEAR: el escudo PEQUEÑO, por probabilidad (ver _riposte_bloqueo).
# Un mismo golpe nunca dispara los dos: result.evaded bifurca antes.
# 'mult' < 0 = usa el de la postura (comportamiento historico del estoque, cero regresion).
# 'al_bloquear' solo elige la frase del log: es la unica pista de cual de los dos ha saltado.
func _contraatacar(atacante: Combatant, quien: Combatant, mult: float = -1.0,
		al_bloquear: bool = false) -> String:
	quien.set_active_hand(0)   # se devuelve con la mano PRINCIPAL (el estoque, la espada...)
	# EL GESTO DEL ARMA que contraataca. Se lee DESPUES de fijar la mano principal, que es la que
	# devuelve el golpe. Sin esto, el riposte caia en el MELEE de siempre, o sea que no dibujaba
	# NADA: el bicho fallaba, se comia un contraataque y en pantalla no pasaba nada.
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, quien)
	# EN LA POSTURA DE RODELA lo que devuelves es un ESCUDAZO (25/09): se ve como tal y pega con tu Defensa.
	var con_escudo: bool = quien.en_guardia and quien.guardia_contra_escudo
	if con_escudo:
		estilo = CombatFX.Estilo.ESCUDAZO
	# (25/11) RIPOSTE PERFECTO: la contra de la guardia siempre critea.
	var result := StatsMath.resolve_attack(quien, atacante, false, quien.atk_escudo() if con_escudo else -1.0,
		5.0 if (quien.en_guardia and quien.guardia_contra_critico and not al_bloquear) else 0.0)
	_pantalla.pasivas_mult._aplicar_pasivas(result, quien, atacante)
	_pantalla._debug_ataque(quien, atacante, result, false)
	# COMO EMPIEZA LA FRASE. Se arma aqui y no en cada return porque las dos ramas (el riposte que
	# conecta y el que le esquivan) cuentan lo mismo: como paraste el golpe.
	var abrir: String = "%s para el golpe y responde" % quien.nombre if al_bloquear \
		else "%s esquiva y contraataca" % quien.nombre
	if result.evaded:
		_contras_pendientes.append({"a": quien, "v": atacante, "dmg": 0.0, "crit": false,
			"evadido": true, "elem": Elementos.Elemento.NINGUNO, "estilo": estilo})
		return "%s, pero %s lo esquiva. 💨" % [abrir, atacante.nombre]
	# El multiplicador manda desde fuera cuando el riposte es del ESCUDO; si no viene, el de la
	# postura. Nunca se suman los dos: un golpe lo devuelves de UNA manera.
	var dmg: float = result.damage * (mult if mult >= 0.0 else quien.guardia_contra_mult)
	atacante.take_damage(dmg)
	# (30/11, Postura de rodela) CONTRA QUE ATURDE y DESEQUILIBRAR (la contra de la postura, esquives o pares)
	var extra_pos: String = ""
	if quien.en_guardia and atacante.is_alive():
		if quien.guardia_contra_aturde > 0.0 and randf() < StatusEffects.prob_final(quien.guardia_contra_aturde, quien, atacante,
				StatusEffects.Id.ATURDIDO):
			atacante.apply_status(StatusEffects.Id.ATURDIDO)
			extra_pos += (" Se marea (%s)." % atacante.texto_barra(StatusEffects.Id.ATURDIDO)) if atacante.ultimo_control_cargas 				else " Queda Aturdido."
		if quien.guardia_contra_retrasa > 0.0 and _pantalla._gauge.has(atacante):
			_pantalla._gauge[atacante] = float(_pantalla._gauge[atacante]) - _pantalla.UMBRAL * quien.guardia_contra_retrasa
			extra_pos += " Pierde el paso."
	# Golpe INVERTIDO: aqui el que embiste es el tuyo y el que tiembla es el bicho, en mitad de la
	# accion del bicho. Sale solo porque se pasan los dos combatientes y la direccion la calcula
	# CombatFX de los centros reales de las dos tarjetas.
	_contras_pendientes.append({"a": quien, "v": atacante, "dmg": dmg, "crit": result.crit, "parte": float(result.get("parte_imbue", 0.0)),
		"evadido": false, "estilo": estilo,
		"elem": quien.imbue_elemento if float(result.get("dmg_imbue", 0.0)) > 0.0 \
			else Elementos.Elemento.NINGUNO})
	_pantalla.pasivas_golpe._pasiva_al_golpearle(atacante, quien, dmg)
	# (09/11) SI CONTESTA UN ENEMIGO (tu personaje florecido en guardia), sin lo que es de los tuyos: ni el contador de
	# Cazador, ni el mana del que tiene el turno, ni la excelia (no entrena a tu personaje mientras te pega).
	if not _pantalla._enemies.has(quien):
		_pantalla.pasivas_mult._apuntar_dano(atacante, dmg, quien)   # contador oculto de Cazador
		_pantalla.salidas._dps_add("Contraataque", dmg)
		_pantalla.boca_simas_golpe(quien, dmg)
		_pantalla.acciones._ganar_mana_golpe()   # el riposte es un golpe de arma que conecta: repone maná como los demas
		# Excelia: el contraataque golpea, entrena como un ataque normal (Fuerza, o Destreza si es de distancia).
		var pj_contra: PersonajeData = Game.estados_mapa.pj_de_combatant(quien)
		Game.excelia.ganar_golpe(_pantalla._reto(atacante, pj_contra) * quien.motion_value, pj_contra, quien)
	var extra := "un crítico 💥 " if result.crit else ""
	# EL ARMA SALE DEL COMBATIENTE, no escrita a mano. Decia "el estoque" siempre, y desde que el
	# escudo pequeño tambien ripostea eso mentia con cualquier otra arma. set_active_hand(0) de
	# arriba ya ha fijado la principal, asi que current_hand_name() es exactamente con lo que pega.
	var arma: String = "el escudo" if con_escudo else quien.current_hand_name()
	if arma == "":
		arma = "lo que tiene a mano"
	return "%s con %s: %s%s de daño! %s%s" % [abrir, arma, extra, _pantalla._n(dmg),
		"🛡️⚔" if al_bloquear else "🤺", extra_pos]


# ------------------------------------------------------------
#  LAS RUNAS AL ENCAJAR UN GOLPE (08/10/2026, fase 5). La rama del enemigo es la que pega a los tuyos, asi que los
#  efectos de los sets de ARMADURA viven aqui.
# ------------------------------------------------------------
# SET CORONA: lo que le entra a 't' si tiene pegado a un aliado con la Corona puesta (-10 %). Solo en el mapa: "pegado"
# es estar cuerpo a cuerpo.
# MUSGO VIEJO (31/10, el set del jabali): los golpes de AREA de los enemigos (circulos y conos en el mapa, areas en la
# fila) le hacen a 't' su parte menos, salvo si esta QUEMADO.
func _runa_musgo_mult(t: Combatant, ab: AbilityData) -> float:
	if t == null or ab == null or t.runa_musgo_reduce <= 0.0 or t.has_status(StatusEffects.Id.QUEMADURA):
		return 1.0
	if not (ab.es_area() or int(ab.forma) == CombatFormas.Tipo.CIRCULO or int(ab.forma) == CombatFormas.Tipo.CONO):
		return 1.0
	return 1.0 - t.runa_musgo_reduce


func _runa_corona_mult(t: Combatant) -> float:
	if t == null:
		return 1.0
	for a in _pantalla._aliados_vivos():
		if a != t and a.runa_corona_aliados > 0.0 \
				and _pantalla.turno_mapa.hueco_entre(a, t) <= _pantalla.pasivas_mult.HUECO_CUERPO_A_CUERPO:
			return 1.0 - a.runa_corona_aliados
	return 1.0


# Tras encajar: Pegajoso al que te pega de cerca (Masa gelatinosa), el escudo de agua roto moja a quien lo rompio
# (Marea) y, si 't' se queda tiritando, el de la Corona se los lleva (una vez por pelea). 'basico' = su golpe a secas.
# (30/11) LA ESCOLTA, del lado del escoltado (su arbol): RECIBIR POR EL (parte del golpe a quien le escolta, con su guardia
# si la tiene), GUARDIA COMPARTIDA (si el escolta defiende, media capa suya), LO QUE ENCAJO ME ANIMA y CUERPO A TIERRA (bajo
# el 30 %, el golpe entero al escolta, una vez). Devuelve lo que le entra al escoltado.
func _escolta_reparte(e: Combatant, t: Combatant, dmg: float) -> float:
	if t == null or dmg <= 0.0 or not _pantalla._aliados.has(t):
		return dmg
	for esc in _pantalla._aliados_vivos():
		if esc == t or esc.escoltando_a != t:
			continue
		var ge = esc.get_status(StatusEffects.Id.ESCOLTA)
		if ge == null:
			continue
		var defiende: bool = bool(_pantalla._defendiendo.get(esc, false))
		if bool(ge.extra("esc_guardia", false)) and defiende:
			dmg *= 1.0 - esc.capa_escudo_nodo() * 0.5
		var parte: float = 0.0
		if bool(ge.extra("esc_tierra", false)) and not bool(ge.extra("esc_tierra_hecho", false)) \
				and t.current_hp / maxf(1.0, t.max_hp) < AbilityData.ESC_TIERRA_VIDA:
			ge.extras["esc_tierra_hecho"] = true
			parte = dmg
			_pantalla._log_extra("🛡 %s se tira delante de %s." % [esc.nombre, t.nombre])
		elif float(ge.extra("esc_recibe")) > 0.0:
			parte = dmg * float(ge.extra("esc_recibe"))
		if parte <= 0.0:
			continue
		dmg -= parte
		var le_entra: float = parte * ((1.0 - esc.defend_block) if defiende else 1.0)
		esc.take_damage(le_entra)
		if float(ge.extra("esc_anima")) > 0.0:
			esc.regen_energy(float(ge.extra("esc_anima")) * esc.max_energy)
		if not esc.is_alive():
			_pantalla.altas._caer_aliado(esc)
	return dmg


# (30/11) EL MURO, del que cubre (su arbol): la CORAZA ALZADA (cada golpe una carga, un % menos; PINCHOS al que la gasta) y
# EL MURO NO CAE (mientras cubre, el golpe que le tumbaria le deja a 1, una vez). Devuelve lo que le entra.
func _muro_encaja(e: Combatant, t: Combatant, dmg: float) -> float:
	dmg = _PorNivel.encaja(e, t, dmg)
	if t == null or dmg <= 0.0:
		return dmg
	var cor = t.get_status(StatusEffects.Id.CORAZA_ALZADA)
	if cor != null and cor.usos > 0:
		dmg *= 1.0 - float(cor.extra("muro_v"))
		var pinchos: float = float(cor.extra("muro_pinchos"))
		if cor.gastar_uso():
			t.quitar_estado(StatusEffects.Id.CORAZA_ALZADA)
		if pinchos > 0.0 and e != null and e.is_alive() and _pantalla._enemies.has(e):
			var dp: float = StatsMath.damage(pinchos * (t.def_value() + t.defend_defense), e.def_value())
			e.take_damage(dp)
			_pantalla.pasivas_mult._apuntar_dano(e, dp, t)
			_pantalla._log_extra("🧱 %s se pincha con la coraza (%s)." % [_pantalla._etq(e), _pantalla._n(dp)])
	if t.muro_no_cae and not t.muro_no_cae_usado and t.proteger_turnos > 0 and dmg >= t.current_hp:
		t.muro_no_cae_usado = true
		dmg = maxf(0.0, t.current_hp - 1.0)
		_pantalla._log_extra("🧱 %s no cae: el muro sigue en pie." % t.nombre)
	return dmg


# (30/11) LA PROVOCACION, al pegarle a quien provoca (su arbol): CASTIGO, ESPINAS, IRA EN EL ESCUDO y SIN ESCAPATORIA (este,
# solo al que le ataca provocado o retado por el).
func _prov_al_encajar(e: Combatant, t: Combatant) -> void:
	if e == null or t == null or t.provocar_turnos <= 0 or not t.is_alive() or not _pantalla._enemies.has(e):
		return
	if t.prov_ira > 0.0:
		t.extra_siguiente = minf(t.extra_siguiente + t.prov_ira, maxf(AbilityData.PROV_IRA_TOPE, t.extra_siguiente))
	if not e.is_alive():
		return
	if t.prov_castigo > 0.0 and not t.prov_castigados.has(e.get_instance_id()):
		t.prov_castigados[e.get_instance_id()] = true
		var dc: float = StatsMath.damage(t.prov_castigo * (t.def_value() + t.defend_defense), e.def_value())
		e.take_damage(dc)
		_pantalla.pasivas_mult._apuntar_dano(e, dc, t)
		_pantalla._log_extra("🛡 Castigo: %s se come %s." % [_pantalla._etq(e), _pantalla._n(dc)])
	if t.prov_espinas > 0.0 and e.is_alive() \
			and randf() < StatusEffects.prob_final(t.prov_espinas, t, e, StatusEffects.Id.DEBIL):
		e.apply_status(StatusEffects.Id.DEBIL, 2)
	var provocado: bool = t.provocados.is_empty() or e in t.provocados
	if t.prov_escapa > 0.0 and provocado and _pantalla._gauge.has(e):
		_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * t.prov_escapa


# (30/11) LA GUARDIA DE CARNE al encajar un golpe (su arbol, dentro del estado): Carne que cierra, Devolver, Sangre por
# sangre; y cuenta los golpes (Furia contenida).
func _carne_al_encajar(e: Combatant, t: Combatant, dmg: float) -> void:
	if e == null or t == null or not t.is_alive():
		return
	var g = t.get_status(StatusEffects.Id.GUARDIA_CARNE)
	if g == null:
		return
	var n: int = int(g.extra("carne_golpes")) + 1
	g.extras["carne_golpes"] = n
	var cierra: float = float(g.extra("carne_cierra"))
	var clave: String = "carne_vio_%d_%d" % [e.get_instance_id(), e.turnos_propios]
	if cierra > 0.0 and not g.extras.has(clave):
		g.extras[clave] = true
		t.heal(cierra * t.max_hp)
	var sangre: float = float(g.extra("carne_sangre"))
	if sangre > 0.0:
		g.extras["m_atk_mult"] = 1.0 + sangre * float(mini(n, AbilityData.CARNE_SANGRE_TOPE))
		t._invalidar_hab()
	var dev: float = float(g.extra("carne_devuelve"))
	if dev > 0.0 and dmg > 0.0 and e.is_alive() and _pantalla._enemies.has(e):
		var d: float = dmg * dev
		e.take_damage(d)
		_pantalla.pasivas_mult._apuntar_dano(e, d, t)
		_pantalla._log_extra("🫀 %s le devuelve %s a %s." % [t.nombre, _pantalla._n(d), _pantalla._etq(e)])


# (01/12, la maza) EL MURO DE ALIADOS al encajar un golpe uno de los tuyos (su arbol, dentro del Baluarte): el CASTIGO (quien
# pega a un protegido, no a quien levanto el Muro salvo Castigo para todos, se come un mazazo del % de su ataque, una vez
# por enemigo y turno suyo; con Mareo y retraso si toca) y CERRAR LA BRECHA (bajo el 30 % de vida, una cura, una vez).
func _muro_al_encajar(e: Combatant, t: Combatant) -> void:
	if e == null or t == null:
		return
	var b = t.get_status(StatusEffects.Id.BALUARTE)
	if b == null:
		return
	var yo: Combatant = b.autor
	var pct: float = float(b.extra("muro_castigo", 0.0))
	if pct > 0.0 and yo != null and yo.is_alive() and e.is_alive() and _pantalla._enemies.has(e) 			and (t != yo or bool(b.extra("muro_castigo_todos", false))):
		var clave: String = "castigo_%d_%d" % [e.get_instance_id(), e.turnos_propios]
		if not b.extras.has(clave):
			b.extras[clave] = true
			var dc: float = StatsMath.damage(pct * yo.atk(), e.def_value())
			e.take_damage(dc)
			_pantalla.pasivas_mult._apuntar_dano(e, dc, yo)
			var txt: String = "🛡 Castigo del muro: %s se come %s." % [_pantalla._etq(e), _pantalla._n(dc)]
			if int(b.extra("muro_castigo_mareo", 0)) > 0 and e.is_alive():
				var m: String = _pantalla.habilidades.maza_hab._marear(e, int(b.extra("muro_castigo_mareo", 0)))
				if m != "":
					txt += " " + m + "."
			if float(b.extra("muro_ojo", 0.0)) > 0.0 and e.is_alive() and _pantalla._gauge.has(e) 					and not e.plantado_por_muro() and not e.carne_plantado():
				_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * float(b.extra("muro_ojo", 0.0))
				txt += " Ojo por ojo: se retrasa."
			_pantalla._log_extra(txt)
	var brecha: float = float(b.extra("muro_brecha", 0.0))
	if brecha > 0.0 and t.is_alive() and t.current_hp < t.max_hp * AbilityData.MURO_BRECHA_UMBRAL 			and not bool(b.extra("brecha_usada", false)):
		b.extras["brecha_usada"] = true
		t.heal(brecha * t.max_hp)
		_pantalla._log_extra("🧱 El muro cierra la brecha: %s se cura." % t.nombre)


func _runas_al_encajar(e: Combatant, t: Combatant, basico: bool) -> void:
	if e == null or t == null:
		return
	var de_cerca: bool = _pantalla.turno_mapa.hueco_entre(e, t) <= _pantalla.pasivas_mult.HUECO_CUERPO_A_CUERPO
	if t.runa_pegajoso > 0.0 and de_cerca and e.is_alive():
		var p: float = StatusEffects.prob_final(t.runa_pegajoso, t, e, StatusEffects.Id.PEGAJOSO)
		if randf() < p:
			e.apply_status(StatusEffects.Id.PEGAJOSO)
			_pantalla._log_extra("🟢 %s se queda pegado a la masa de %s." % [_pantalla._etq(e), t.nombre])
	if t.runa_agua_rota:
		t.runa_agua_rota = false
		if e.is_alive():
			e.apply_status(StatusEffects.Id.MOJADO)
		_pantalla._log_extra("💧 Revienta el escudo de agua de %s y empapa a %s." % [t.nombre, _pantalla._etq(e)])
	if not t.is_alive() or float(t.current_hp) >= float(t.max_hp) * 0.999:
		return
	for a in _pantalla._aliados_vivos():
		if a == t or a.runa_corona_turnos <= 0 or a.runa_corona_usada:
			continue
		if float(t.current_hp) < float(t.max_hp) * a.runa_corona_umbral:
			a.runa_corona_usada = true
			a.provocar_turnos = maxi(a.provocar_turnos, a.runa_corona_turnos)
			a.provocados = _pantalla._vivos()
			_pantalla.objetivos.provocar_amenaza(a, a.provocados)
			_pantalla._log_extra("👑 %s alza la corona y se lleva las miradas de los enemigos." % a.nombre)
			return
