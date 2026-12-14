# ============================================================
# LOS GOLPES DEL HECHIZO: resolver golpes, sobrantes y la dispersa
# (tema de combat_magia.gd: combat.magia.golpes_magia; llega a el por _mag)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Resuelve TODOS los golpes de un hechizo de ATAQUE contra UN objetivo. NO escribe en el log:
# devuelve lo ocurrido y ya lo cuenta _log_hechizo, que es quien ve el hechizo entero (con
# area y rebotes, una linea por golpe no cabria ni de lejos en el log).
# Cada golpe elige SU elemento (aleatorio si el hechizo trae reparto), pega, y tira SUS
# estados. El orden es el que hace bonito el multi-elemento: los estados de un golpe se
# aplican DESPUES de su daño, asi que un golpe nunca se amplifica a si mismo... pero la
# lluvia que moja SI amplifica (x1.5) los rayos que caigan DETRAS.
#   escala       -> multiplicador de daño de ESTE objetivo (1.5 al principal de Brasa, 0.75 al
#                   salpicon...). Modula 'frac', y como resolve_spell es LINEAL en el ataque,
#                   escalar aqui es exactamente lo mismo que escalar el dano_base solo para el.
#   tira_estados -> false en los rebotes (ver SpellData.rebote_estados).
#   desde        -> DE DONDE SALE el efecto, si no sale de ti. Dos usos:
#                   * rebotes: el arco sale de la victima anterior (cadena);
#                   * salpicon de un hechizo que reparte desigual (Brasa, Descarga): sale del
#                     OBJETIVO PRINCIPAL, no de tu mano. Es la diferencia entre "he lanzado tres
#                     bolas" y "ha reventado ahi y ha alcanzado a los de al lado", que es lo que
#                     de verdad pasa. Ver _resolver_hechizo.
#   rebote       -> solo para el ASPECTO: los rebotes se pintan como arcos.
#   tanda_base   -> tambien solo aspecto: desde que golpe cuenta esta llamada, para que el golpe i
#                   caiga a la vez sobre todos los del area (ver _fx_tanda). El area pasa 0 (las
#                   llamadas son hermanas, una por objetivo); los REBOTES pasan un numero que
#                   crece, porque una cadena tiene que verse justamente como un salto tras otro.
# Devuelve {c, dano, mult, golpes, trail, estados}.
func _resolver_golpes_hechizo(spell: SpellData, objetivo: Combatant, foco: float,
		escala: float = 1.0, tira_estados: bool = true, desde: Combatant = null,
		rebote: bool = false, tanda_base: int = 0, desde_golpe: int = 0) -> Dictionary:
	_pantalla.estampida.es_hechizo()   # (14/12) set Estampida: el toro saldra con el Ataque magico
	var n: int = spell.golpes()
	var frac: float = escala / float(n)
	var peso: float = _pantalla.efectos._peso_hechizo(spell, escala)
	var lanzador: Combatant = desde if desde != null else _mag._lanza()
	# (14/12) MURO QUE PARA del Señor del laberinto: un muro se come el hechizo entero (ni daño ni estados).
	if _pantalla.turno_mapa.muros_hab.mult_para(objetivo, lanzador) == 0.0:
		return {"c": objetivo, "dano": 0.0, "mult": 1.0, "crit": false, "golpes": n, "trail": [], "estados": []}
	var multi: bool = n > 1
	var total: float = 0.0
	var trail: Array = []
	var reflejado: float = 0.0   # (31/10) lo que le devuelven las drusas del Jabali ancestral, al acabar
	# Estados ya contados en el log, FRESCO por objetivo: si se compartiera entre los enemigos
	# del area, solo se anunciaria el estado del primero y los demas entrarian en silencio.
	var anunciados: Dictionary = {}
	var aplicados: Array = []   # estados que ENTRAN, para que el log los pliegue en una linea
	var ultimo_mult: float = 1.0
	var hubo_crit: bool = false
	# (23/11) LA MARCA DEL BASICO (baston / varita): este hechizo se lleva todas las marcas de golpe y pega mas por ellas.
	var marca_mult: float = 1.0 + float(objetivo.marca_basico_n) * objetivo.marca_basico_valor
	objetivo.marca_basico_n = 0
	objetivo.marca_basico_valor = 0.0
	# 'desde_golpe' > 0 = esta llamada recoge los golpes que SOBRARON de otra (ver _saltar_sobrantes):
	# siguen numerandose donde se quedaron, asi que su elemento y su frac son los que les tocaban.
	for i in range(desde_golpe, n):
		if not objetivo.is_alive():
			break   # ya ha caido: los que quedan los recoge _saltar_sobrantes (o se pierden)
		_pantalla.efectos._fx_tanda(tanda_base + i)
		var elem: int = spell.elemento_de_golpe(i, n)
		_mag.nodos_magia.shock.antes_del_golpe(spell, objetivo, elem, foco, frac)   # (13/12) ¿este golpe hace el shock?
		var res: Dictionary = StatsMath.resolve_spell(_mag._lanza(), objetivo, spell, elem, frac)
		var dmg: float = float(res.damage) * foco * marca_mult * _mag.nodos_magia.mult_golpe(spell, objetivo)
		# (31/10) LA CHEPA del Jabali ancestral aguanta las AREAS (y el fuego se la quema, despues del golpe).
		dmg *= _pantalla.pasivas_golpe.mult_chepa(objetivo, spell.alcance != SpellData.Alcance.OBJETIVO \
			or spell.forma == CombatFormas.Tipo.CIRCULO or spell.forma == CombatFormas.Tipo.CONO)
		var mult: float = float(res.get("mult_elem", 1.0))
		ultimo_mult = mult
		if bool(res.get("crit", false)):
			hubo_crit = true
		Combatant.elem_golpe = elem   # (20/11) solo para el simulador: de que elemento es ESTE golpe
		objetivo.take_damage(_mag.nodos_magia.voragine.traga_escudos(spell, objetivo, dmg))   # (11/12) Se traga los escudos
		Combatant.elem_golpe = -1
		_pantalla.pasivas_golpe.fuego_al_musgo(objetivo, elem)
		# (12/11) SU PASIVA ACTUA: los Ojos en vela de la Polilla insomne (le entra menos magia): su nombre encima.
		_pantalla.reacciones.pasiva_magia(lanzador, objetivo)
		# LAS DRUSAS QUE REFLEJAN (31/10, el Jabali ancestral): por delante, una parte vuelve al que lo lanzo.
		if objetivo.reflejo_magia > 0.0 and _pantalla._enemies.has(objetivo) and lanzador != null \
				and not _pantalla._enemies.has(lanzador) and (_pantalla.turno_mapa.impactos.de_frente(objetivo, lanzador, objetivo.reflejo_angulo)):
			reflejado += dmg * objetivo.reflejo_magia
		# Cada golpe del hechizo lleva SU elemento: en un multi-elemento los numeros salen de
		# colores distintos y con la forma de su elemento, que es justo lo que cuenta el hechizo.
		# SALPICON = este golpe no va al objetivo principal, sino a un vecino al que ha alcanzado lo
		# que ha reventado en el principal. Se reconoce por 'desde' (viene del principal, no de tu
		# mano) sin ser rebote, que es la otra cosa que trae 'desde'. Se pinta distinto: ver
		# _estilo_salpicon.
		var es_salpicon: bool = desde != null and not rebote
		_pantalla.efectos._fx_golpe(lanzador, objetivo, dmg, bool(res.get("crit", false)), false, elem,
			_pantalla.efectos._estilo_hechizo(spell, elem, rebote, es_salpicon), peso, false, "",
			AbilityData.Gesto.AUTO, null, 0, float(res.get("mult_elem", 1.0)))
		_pantalla.efectos.verdadero.de_golpe(_mag._lanza(), objetivo, dmg, true, _mag.nodos_magia.fauces.parte_verdadera(spell, objetivo))   # (13/12)
		if _mag._lanzador == null:
			_pantalla.pasivas_mult._apuntar_dano(objetivo, dmg, _mag._lanza())   # contador oculto de Cazador
		total += dmg
		# CRITICO MAGICO: mismo 💥 que en el rastro del golpe fisico, para que se lea igual.
		trail.append("%s%s%s%s" % [Elementos.icono(elem),
			"💥" if bool(res.get("crit", false)) else "", _pantalla._n(dmg), _mag.textos_magia._mult_sufijo(mult)])
		print("[magia] %s golpe %d/%d %s sobre %s: %.2f (x%.2f)%s" % [
			spell.nombre, i + 1, n, Elementos.nombre(elem), objetivo.nombre, dmg, mult,
			"  CRITICO 💥" if bool(res.get("crit", false)) else ""])
		# Este golpe GASTA lo que lo amplificaba (el rayo evapora el Mojado): el x1.5 se cobra
		# una vez y hay que volver a mojar. Va DESPUES del daño (este golpe si lo cobra).
		_mag.textos_magia._gastar_amplificadores(objetivo, elem)
		# Estados de ESTE golpe (solo los que pidan su elemento). Van DESPUES de su daño.
		if tira_estados:
			# En multi-objetivo el log lo escribe _log_hechizo de una sentada: aqui callamos.
			_mag.estado_magia._aplicar_estado_hechizo(spell, objetivo, elem, not multi, anunciados,
				spell.es_multiobjetivo(), aplicados, dmg)
		_mag.nodos_magia.tras_golpe(spell, objetivo, dmg)
	# LAS DRUSAS lo devuelven de una vez, al acabar el hechizo: el destello en su morro y la bola que vuelve.
	if reflejado > 0.0 and lanzador != null and lanzador.is_alive() and not _pantalla._espejo:
		lanzador.take_damage(reflejado)
		_pantalla.efectos._fx_tanda(tanda_base + n)
		_pantalla.efectos._fx_golpe(objetivo, lanzador, reflejado, false, false, Elementos.Elemento.NINGUNO,
			CombatFX.Estilo.JABALI_REFLEJO, 1.0, false)
		# (12/11) la Mirada que devuelve de la Polilla insomne: sus ojos, no unas drusas
		var quien_d: String = "Los ojos" if objetivo.mutacion == &"insomne" else "Las drusas"
		_pantalla._log_extra("%s %s de %s le devuelven el hechizo a %s y le infligen %s de daño" % [
			"👁" if objetivo.mutacion == &"insomne" else "💎", quien_d, _pantalla._etq(objetivo), lanzador.nombre,
			_pantalla._n(reflejado)])
	return {
		"c": objetivo, "dano": total, "mult": ultimo_mult, "crit": hubo_crit,
		"golpes": trail.size(), "trail": trail, "estados": aplicados,
	}


# LOS GOLPES QUE SOBRAN de un hechizo de un solo objetivo. 'primero' es lo que devolvio el golpe al
# objetivo principal; si se llevo menos golpes de los que tiene el hechizo es que cayo antes, y los que
# faltan saltan a un vivo al azar -- y si ese tambien cae, al siguiente. Cada uno sigue siendo el golpe
# que era (su elemento, su frac, sus estados): solo cambia a quien le cae.
#
# Se pintan como un ARCO que sale del que acaba de caer: es lo que hace que se lea como "lo que le
# sobraba se ha ido a otro" y no como un segundo lanzamiento.
# 'fila' (EN EL MAPA): los que se cruza el proyectil, en orden. Los que sobran SIGUEN POR LA LINEA hasta el siguiente
# vivo de la fila (no saltan a cualquiera de la pelea: un orbe no se teletransporta); sin nadie, se pierden.
func _saltar_sobrantes(spell: SpellData, primero: Dictionary, foco: float, fila: Variant = null) -> Array:
	var out: Array = []
	var n: int = spell.golpes()
	var hechos: int = int(primero.get("golpes", n))
	var anterior: Combatant = primero.get("c") as Combatant
	while hechos < n:
		var vivos: Array[Combatant] = _mag._rivales()
		if vivos.is_empty():
			break   # no queda nadie: se pierden, como siempre
		var victima: Combatant = null
		if fila is Array:
			for c_f in fila:
				if (c_f as Combatant).is_alive():
					victima = c_f
					break
			if victima == null:
				break   # no queda nadie en la linea: se pierden
		else:
			victima = vivos.pick_random()
		var r: Dictionary = _resolver_golpes_hechizo(spell, victima, foco, spell.dano_objetivo,
			true, anterior, true, 0, hechos)
		if int(r.golpes) <= 0:
			break   # salvaguarda: un vivo recien elegido siempre se lleva al menos uno
		hechos += int(r.golpes)
		out.append(r)
		anterior = victima
	return out


# DISPERSION (Tormenta, Andanada ignea): cada uno de los 'hits' es una BOLA que cae en un vivo
# al AZAR. Se recalculan los vivos POR BOLA, asi ninguna cae sobre un cadaver. Al reves que los
# rebotes, SI tira estados. Agrega POR objetivo y devuelve el array con la forma que consume
# _log_hechizo (una entrada {c, dano, mult, golpes, trail, estados} por enemigo tocado).
#
# SALPICON por elemento: cada bola tira UN elemento (la bola entera es esa gota o ese rayo). Solo
# las del ELEMENTO DE IDENTIDAD del hechizo (spell.elemento) salpican a los adyacentes: en la
# Tormenta el rayo arquea a los lados y la lluvia cae suelta; en la Andanada todo es fuego = todo
# salpica. En 1v1 no hay adyacentes, asi que el salpicon no cambia nada: solo mejora el multi.
# 'puntos' (EN EL MAPA): donde cae cada bola. Le da a quien pille el circulito de la bola (MagiaAire.R_BOLA): el
# mas cercano al centro es el principal y el resto salpicados. Una bola sin nadie debajo se pierde.
func _resolver_dispersa(spell: SpellData, foco: float, puntos: Array = [], dentro: Array = []) -> Array:
	var n: int = _mag.nodos_magia.poco.bolas_ahora(spell) if not puntos.is_empty() else spell.golpes()   # (10/12) sin las rezagadas
	if not puntos.is_empty():
		_mag.nodos_magia.poco.ultimas_bolas = puntos.slice(0, n)   # (10/12) donde caen: ahi se queda el Suelo en llamas
	var acc: Dictionary = {}     # Combatant -> {c, dano, mult, golpes, trail, estados}
	var anun: Dictionary = {}    # Combatant -> estados ya anunciados (no repetir en el log)
	var orden: Array = []        # orden de aparicion, para un log estable
	var tor = _mag.nodos_magia.tormenta   # (13/12) los nodos de la Tormenta
	tor.empezar(spell)
	for i in n:
		tor.antes_de(i, n, spell, foco, dentro, acc, orden)   # el vendaval, a la mitad
		var vivos: Array[Combatant] = _mag._rivales()
		if vivos.is_empty():
			break   # no queda nadie: los golpes que faltaban se pierden
		var principal: Combatant = null
		var elem: int = spell.elemento_de_golpe(i, n)   # UN elemento para toda la bola
		var objetivos: Array
		if not puntos.is_empty():
			var p_b: Vector2 = puntos[i % puntos.size()]
			# (10/11) revienta a MagiaAire.R_REVIENTA (45 px, "las explosiones minimo a 40 o 45"): antes era el
			# circulito de la bola (16 px) y a los de al lado casi nunca les llegaba el salpicon.
			var bola := CombatFormas.circulo(p_b, spell.reventon if spell.reventon > 0.0 else MagiaAire.R_REVIENTA)   # (10/12) Reventon
			var bajo: Array = []
			for e in vivos:
				var caja: Rect2 = _pantalla.turno_mapa.bulto_de(e)
				if bola.toca(caja):
					bajo.append({"c": e, "d": caja.get_center().distance_squared_to(p_b), "i": _mag._rivales().find(e)})
			if bajo.is_empty():
				continue   # la bola cae donde no hay nadie
			bajo.sort_custom(func(x, y):
				if is_equal_approx(float(x["d"]), float(y["d"])):
					return int(x["i"]) < int(y["i"])
				return float(x["d"]) < float(y["d"]))
			principal = bajo[0]["c"]
			objetivos = []
			for k_b in bajo.size():
				objetivos.append({"c": bajo[k_b]["c"],
					"escala": spell.dano_objetivo if k_b == 0 or elem != spell.elemento else spell.dano_salpicon})
				if elem != spell.elemento:
					break   # los golpes que no son de su elemento no salpican
		elif not dentro.is_empty():
			# LA TORMENTA en el mapa: a uno de los de DENTRO al azar; los rayos salpican a sus vecinos.
			var candidatos: Array = dentro.filter(func(x): return x.is_alive())
			if candidatos.is_empty():
				break
			principal = candidatos.pick_random()
			objetivos = [{"c": principal, "escala": spell.dano_objetivo}]
			if elem == spell.elemento:
				for v in tor.vecinos(principal, maxf(spell.forma_salpicon, _pantalla.turno_mapa.SALPICON_MIN)):
					objetivos.append({"c": v, "escala": spell.dano_salpicon})
		else:
			principal = vivos.pick_random()
		# ¿Esta bola salpica? Solo los golpes del elemento de identidad, y solo si hay salpicon.
		if not puntos.is_empty() or not dentro.is_empty():
			pass
		elif spell.salpica() and elem == spell.elemento:
			objetivos = _pantalla.objetivos._objetivos_area(spell, principal)
		else:
			objetivos = [{"c": principal, "escala": spell.dano_objetivo}]
		# El dano_base se reparte entre las N bolas: escala/N.
		for t in objetivos:
			var obj: Combatant = t.c
			if not obj.is_alive():
				continue
			var res: Dictionary = StatsMath.resolve_spell(_mag._lanza(), obj, spell, elem, float(t.escala) / float(n))
			var dmg: float = float(res.damage) * foco
			var mult: float = float(res.get("mult_elem", 1.0))
			Combatant.elem_golpe = elem   # (20/11) solo para el simulador: de que elemento es ESTA bola
			obj.take_damage(dmg)
			Combatant.elem_golpe = -1
			# EL GOLPE SE VE. Faltaba: la dispersion era la UNICA ruta de daño que no pasaba por
			# _fx_golpe, y por eso Tormenta y Andanada -los dos hechizos mas gordos- no sacaban ni
			# un numero ni un temblor. Se veian menos que un puñetazo.
			# El salpicon de una bola sale DEL SITIO DONDE HA CAIDO, no de tu mano: la bola cae en
			# uno y de ahi alcanza a sus vecinos (ver _resolver_hechizo, misma regla).
			# La bola y SU salpicon son el mismo instante: cae en uno y revienta, no va tocando
			# vecinos de uno en uno. Cada bola (i) si es su propia tanda. Ver _fx_tanda.
			_pantalla.efectos._fx_tanda(0 if not puntos.is_empty() else tor.tanda(i))
			# Igual que en _resolver_golpes_hechizo: al vecino le llega la ONDA de lo que ha
			# reventado en el principal, no otra bola. Ver _estilo_salpicon.
			# LA TORMENTA en el mapa: el rayo cae del ojo sobre el principal (TORMENTA_RAYO), a los de al lado les
			# salta en ARCO desde el, y la lluvia no pinta nada por cuerpo (la lluvia ya es el efecto del suelo).
			var estilo_b: int = _pantalla.efectos._estilo_hechizo(spell, elem, false, obj != principal)
			if not dentro.is_empty():
				estilo_b = CombatFX.Estilo.ARCO if obj != principal \
					else (CombatFX.Estilo.TORMENTA_RAYO if elem == spell.elemento else CombatFX.Estilo.MELEE)
			_pantalla.efectos._fx_golpe(_mag._lanza() if obj == principal else principal, obj, dmg,
				bool(res.get("crit", false)), false, elem,
				estilo_b,
				_pantalla.efectos._peso_hechizo(spell, float(t.escala)), false, "",
				AbilityData.Gesto.AUTO, null, 0, float(res.get("mult_elem", 1.0)))
			_pantalla.efectos.verdadero.de_golpe(_mag._lanza(), obj, dmg, true)   # (13/12) las runas de Daño final
			if _mag._lanzador == null:
				_pantalla.pasivas_mult._apuntar_dano(obj, dmg, _mag._lanza())   # contador oculto de Cazador
			if not acc.has(obj):
				acc[obj] = {"c": obj, "dano": 0.0, "mult": 1.0, "crit": false, "golpes": 0, "trail": [], "estados": []}
				orden.append(obj)
			if not anun.has(obj):
				anun[obj] = {}
			var a: Dictionary = acc[obj]
			a.dano = float(a.dano) + dmg
			a.mult = mult
			if bool(res.get("crit", false)):
				a.crit = true
			a.golpes = int(a.golpes) + 1
			a.trail.append("%s%s%.1f%s" % [Elementos.icono(elem),
				"💥" if bool(res.get("crit", false)) else "", dmg, _mag.textos_magia._mult_sufijo(mult)])
			print("[magia] %s bola %d/%d %s sobre %s: %.2f (x%.2f)%s" % [
				spell.nombre, i + 1, n, Elementos.nombre(elem), obj.nombre, dmg, mult,
				"  CRITICO 💥" if bool(res.get("crit", false)) else ""])
			# La lluvia que moja amplifica (x1.5) los rayos que caigan DETRAS: el golpe gasta lo
			# que lo amplificaba, igual que en la ruta normal.
			tor.gastar(spell, obj, elem)
			# Estados de ESTE golpe (solo los de su elemento). Multi-objetivo: el log lo pliega
			# _log_hechizo de una sentada, aqui solo se acumulan los que ENTRAN.
			_mag.estado_magia._aplicar_estado_hechizo(spell, obj, elem, false, anun[obj], true, a.estados, dmg)
	tor.al_acabar(spell, foco, n, acc, orden)   # el Rayo mayor
	var out: Array = []
	for obj in orden:
		out.append(acc[obj])
	return out
