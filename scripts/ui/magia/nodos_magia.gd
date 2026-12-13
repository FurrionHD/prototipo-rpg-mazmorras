# ============================================================
# LO QUE HACEN LOS NODOS DE LOS ARBOLES DE LAS MAGIAS (05/12; campos en scripts/items/magia/campos_arbol.gd)
# (tema de combat_magia.gd: combat.magia.nodos_magia; llega a el por _mag). Los archivos grandes solo llaman:
#   empezar()      al soltar un hechizo de ataque (la racha por quemados se cuenta ANTES de los golpes)
#   mult_golpe()   cada golpe: pega mas al que ya lleva el estado, la racha, la cadena que crece
#   tras_golpe()   cada golpe que entra: el Espasmo y el Electrizado mas fuerte
#   efecto_prob()  la probabilidad del estado propio
#   cadena()       los rebotes (la Descarga): ensañarse, mas saltos, vuelta al primero, buscar lo cargado, a tierra
#   tras_hechizo() al acabar: maná por quemado, escarcha, barrida helada, marea que junta, y que salga dos veces
#   destinos_cura() / cura_mult() / tras_cura()   las curas (Vendaje de luz): a quien, cuanto y lo que deja
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
const _TNodosLuz = preload("res://scripts/ui/magia/nodos_luz.gd")
var luz: _TNodosLuz   # (06/12) los de la Luz restauradora
const _TNodosPulso = preload("res://scripts/ui/magia/nodos_pulso.gd")
var pulso: _TNodosPulso   # (06/12) los del Pulso menor
const _TNodosPoco = preload("res://scripts/ui/magia/nodos_poco_comunes.gd")
var poco: _TNodosPoco   # (10/12) los de las poco comunes (Andanada, Pulso arcano, Rayo, Torrente)
const _TNodosFilos = preload("res://scripts/ui/magia/nodos_filos.gd")
var filos: _TNodosFilos   # (10/12) los de los tres Filos
const _TNodosFortaleza = preload("res://scripts/ui/magia/nodos_fortaleza.gd")
var fortaleza: _TNodosFortaleza   # (10/12) los de Fortaleza
const _TNodosDebilidad = preload("res://scripts/ui/magia/nodos_debilidad.gd")
var debilidad: _TNodosDebilidad   # (10/12) los de Debilidad
const _TNodosMar = preload("res://scripts/ui/magia/nodos_mar_brasas.gd")
var mar: _TNodosMar   # (11/12) los de Mar de brasas
const _TNodosVenablo = preload("res://scripts/ui/magia/nodos_venablo.gd")
var venablo: _TNodosVenablo   # (11/12) los del Venablo de tormenta
const _TNodosEstallido = preload("res://scripts/ui/magia/nodos_estallido.gd")
var estallido: _TNodosEstallido   # (11/12) los del Estallido solar (el sol que se queda, la Luna de mediodia)
const _TNodosVoragine = preload("res://scripts/ui/magia/nodos_voragine.gd")
var voragine: _TNodosVoragine   # (11/12) los de la Voragine de sombra (Dos pozos, el pozo que se queda, Escupe)
const _TNodosShock = preload("res://scripts/ui/magia/nodos_shock.gd")
const _TNodosTormenta = preload("res://scripts/ui/magia/nodos_tormenta.gd")
const _TNodosFauces = preload("res://scripts/ui/magia/nodos_fauces.gd")
var fauces: _TNodosFauces   # (13/12) los de Fauces del Vacío (Devorar, Bestia entera, los engendros, Hambre...)
var tormenta: _TNodosTormenta   # (13/12) los de la Tormenta (el vendaval, la nube que se queda, el Rayo mayor)
var shock: _TNodosShock   # (13/12) los del Shock termico fulminante (el shock, el tercer golpe, el Cristal)
var _mag:
	get: return _pantalla.magia

var _racha: float = 1.0     # lo que suma la racha por quemados en ESTE lanzamiento
var _crece: float = 1.0     # el del golpe de la cadena que se esta dando ahora
var _en_rebote: bool = false
var _tenia_rayo: bool = false
var _doblando: bool = false  # la segunda de un "sale dos veces" no vuelve a salir doble


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	luz = _TNodosLuz.new(pantalla)
	pulso = _TNodosPulso.new(pantalla)
	poco = _TNodosPoco.new(pantalla)
	filos = _TNodosFilos.new(pantalla)
	fortaleza = _TNodosFortaleza.new(pantalla)
	debilidad = _TNodosDebilidad.new(pantalla)
	mar = _TNodosMar.new(pantalla)
	venablo = _TNodosVenablo.new(pantalla)
	estallido = _TNodosEstallido.new(pantalla)
	voragine = _TNodosVoragine.new(pantalla)
	shock = _TNodosShock.new(pantalla)
	tormenta = _TNodosTormenta.new(pantalla)
	fauces = _TNodosFauces.new(pantalla)


func _lanza() -> Combatant:
	return _mag._lanza()


# Al soltarlo, con los que pilla su forma: la RACHA POR QUEMADOS (Brasa).
func empezar(spell: SpellData, reparto: Array) -> void:
	_racha = 1.0
	_crece = 1.0
	_en_rebote = false
	pulso.empezar(spell, reparto)
	poco.empezar(spell)
	venablo.empezar(spell)
	fauces.empezar(spell, reparto)   # (13/12) Devorar: la grieta se traga lo bueno antes del mordisco
	if spell.racha_quemados > 0.0:
		var n: int = 0
		for t in reparto:
			if (t["c"] as Combatant).has_status(StatusEffects.Id.QUEMADURA):
				n += 1
		_racha = 1.0 + minf(spell.racha_quemados * n, spell.racha_tope)


# Lo que multiplica ESTE golpe a 'o'. Se mira ANTES de pegarle.
func mult_golpe(spell: SpellData, o: Combatant) -> float:
	var m: float = _racha * _crece * pulso.mult(spell, o) * poco.mult(spell, o) * mar.mult(spell, o) * venablo.mult(spell, o) * estallido.mult(spell, o) * voragine.mult(spell, o) * shock.mult(spell, o) * fauces.mult(spell, o)
	if spell.contra_estado >= 0 and spell.contra_estado_mult > 0.0 and o.has_status(spell.contra_estado):
		m *= 1.0 + spell.contra_estado_mult
	_tenia_rayo = o.has_status(StatusEffects.Id.RAYO)
	return m


# Tras un golpe que ha entrado (y sus estados): el ESPASMO (al que ya estaba electrizado, cargas de Aturdido) y el
# PARAISO DEL MAZON (su Electrizado lo deja mas facil de controlar).
func tras_golpe(spell: SpellData, o: Combatant, dmg: float = 0.0) -> void:
	venablo.tras_golpe(spell, o)   # (11/12) Carga de aturdido; cuenta tambien la lanza que remata (Trueno final)
	fauces.tras_golpe(spell, o)   # (13/12) Arrastrar, Rugido, Vacío que roe; y si cae, el maná y el Hambre
	if not o.is_alive():
		return
	if spell.espasmo > 0 and _tenia_rayo and not o.es_inmune(StatusEffects.Id.ATURDIDO):
		if o.sumar_cargas_control(StatusEffects.Id.ATURDIDO, spell.espasmo):
			_pantalla._log_extra("⚡ %s sufre un espasmo y queda Aturdido." % _pantalla._etq(o))
		else:
			_pantalla._log_extra("⚡ %s sufre un espasmo (%s)." % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.ATURDIDO)])
	_electrizado_fuerte(spell, o)
	pulso.tras_golpe(spell, o, dmg)
	poco.tras_golpe(spell, o)
	mar.tras_golpe(spell, o)   # (11/12) Ceniza y Sin sitio donde pisar
	voragine.tras_golpe(spell, o)   # (11/12) Sin fuerza
	shock.tras_golpe(spell, o)   # (13/12) Vidrio roto, Escarcha, Cristal y el tercer golpe


func _electrizado_fuerte(spell: SpellData, o: Combatant) -> void:
	if spell.electrizado_mult <= 0.0:
		return
	var e = o.get_status(StatusEffects.Id.RAYO)
	if e != null and float(e.mult_override) < spell.electrizado_mult:
		e.mult_override = spell.electrizado_mult


# LA PROBABILIDAD del efecto 'app' (la de SpellData.efecto_prob, con la del nodo si la cambia). Las frases que pone un nodo
# (la Barrida) alargan el recitado pero no suben la probabilidad.
func efecto_prob(spell: SpellData, app: StatusApplication) -> float:
	var p: float = app.prob
	if spell.prob_estado >= 0.0 and not _en_rebote and not spell.efectos.is_empty() and spell.efectos[0] == app:
		p = spell.prob_estado
	if spell.es_multigolpe():
		return clampf(p, 0.0, SpellData.ESTADO_PROB_MAX)
	return clampf(p * float(maxi(1, spell.longitud() - spell.frases_nodo)), 0.0, SpellData.ESTADO_PROB_MAX)


# ------------------------------------------------------------
#  LA CADENA (los rebotes)
# ------------------------------------------------------------
# Despues del area, los rebotes. En el MAPA (forma_cadena) cada salto va al mas cercano del ultimo que aun no haya
# recibido; si no hay nadie nuevo, vuelve sobre uno a tiro (playtest 11/10: con uno solo, le caen a el). Fuera del mapa, a
# un vivo al azar. Mete en 'tocados' a quien le cae y devuelve lo de cada rebote.
func cadena(spell: SpellData, obj: Combatant, foco: float, tocados: Array, en_mapa: bool) -> Array:
	var res: Array = []
	var es_cadena: bool = en_mapa and spell.forma_cadena > 0.0
	var ya: Array = tocados.duplicate()
	var vistos: Array = tocados.duplicate()
	var desde: Combatant = obj
	var anterior: Combatant = null   # de donde SALE el arco (dibujo): el primero de tu mano y luego de la victima anterior
	# (10/12) CIELO PARTIDO (Rayo): dos puntas que saltan por turnos, cada una desde su ultima victima.
	var puntas: Array = [[obj, null], [obj, null]]   # [desde, anterior] de cada punta
	var tanda: int = spell.golpes()  # la cadena arranca DESPUES del ultimo golpe del area
	var normales: int = spell.rebotes_n()
	var nuevos_n: int = spell.rebotes_nuevos if spell.rebotes_n() > 0 else 0
	var total: int = normales + nuevos_n + (spell.vuelta_primero if normales > 0 else 0)
	var nuevos: int = 0
	for i in total:
		var vivos: Array[Combatant] = _mag._rivales()
		if vivos.is_empty():
			break   # no queda nadie a quien saltar: la cadena se apaga
		var punta: int = (i % 2) if spell.cielo_partido else 0
		desde = puntas[punta][0]
		anterior = puntas[punta][1]
		var solo_nuevo: bool = i >= normales and i < normales + nuevos_n
		var al_primero: bool = i >= normales + nuevos_n or (spell.ensanarse and not solo_nuevo)
		var victima: Combatant = null
		if al_primero:
			if obj == null or not obj.is_alive():
				continue
			victima = obj
		elif es_cadena:
			victima = _siguiente(spell, desde, ya)
			if victima == null:
				if solo_nuevo:
					continue
				var a_tiro: Array = []
				for v in vivos:
					if v == desde and spell.rebote_a_otro:
						continue   # (06/12) el Rebote del Pulso: a otro, nunca al mismo
					if v == desde or _pantalla.turno_mapa.hueco_entre(desde, v) <= spell.forma_cadena:
						a_tiro.append(v)
				if a_tiro.is_empty():
					break   # el ultimo ha caido y no queda nadie cerca: la cadena se corta
				victima = a_tiro.pick_random()
		else:
			var libres: Array = vivos.filter(func(v): return not ya.has(v))
			if spell.rebote_a_otro:
				if libres.is_empty():
					continue
				solo_nuevo = true
			if solo_nuevo and libres.is_empty():
				continue
			victima = (libres if solo_nuevo else vivos).pick_random()
		if es_cadena and anterior == null:
			anterior = obj   # el primer salto sale del que recibio el rayo, no de tu mano
		# LA CADENA QUE CRECE: cada uno nuevo, un poco mas que el anterior; los repetidos no crecen.
		_crece = 1.0
		if not vistos.has(victima):
			vistos.append(victima)
			nuevos += 1
			_crece = 1.0 + spell.cadena_crece * nuevos
		ya.append(victima)
		desde = victima
		_en_rebote = true
		res.append(_mag.golpes_magia._resolver_golpes_hechizo(spell, victima, foco, spell.dano_rebote,
			spell.rebote_estados, anterior, true, tanda))
		_en_rebote = false
		_crece = 1.0
		tanda += spell.golpes()
		tocados.append(victima)
		# Se apunta aunque este rebote la mate: los muertos se rematan al final de la accion.
		anterior = victima
		puntas[punta] = [victima, victima]
	if en_mapa and spell.a_tierra_prob > 0.0:
		_a_tierra(spell, anterior if anterior != null else obj)
	return res


# El siguiente de la cadena: BUSCAR LO CARGADO prefiere al electrizado mas cercano que no haya recibido (hasta su
# distancia); si no hay, el mas cercano de siempre.
func _siguiente(spell: SpellData, desde: Combatant, ya: Array) -> Combatant:
	var mojado: Combatant = poco.siguiente_mojado(spell, desde, ya)   # (10/12) El agua conduce (Rayo)
	if mojado != null:
		return mojado
	if spell.busca_cargado > 0.0:
		var mejor: Combatant = null
		var d_mejor: float = INF
		for v in _mag._rivales():
			if ya.has(v) or v == desde or not v.has_status(StatusEffects.Id.RAYO):
				continue
			var d: float = _pantalla.turno_mapa.hueco_entre(desde, v)
			if d <= spell.busca_cargado and d < d_mejor:
				mejor = v
				d_mejor = d
		if mejor != null:
			return mejor
	return _pantalla.turno_mapa.hechizos_mapa.siguiente_en_cadena(desde, ya, spell.forma_cadena)


# DESCARGA A TIERRA: el ultimo golpe de la cadena electriza a los que tenga pegados.
func _a_tierra(spell: SpellData, ultimo: Combatant) -> void:
	if ultimo == null:
		return
	var RAYO: int = StatusEffects.Id.RAYO
	for v in _pantalla.turno_mapa.hechizos_mapa.vecinos_de(ultimo, spell.a_tierra_radio):
		var c: Combatant = v
		if c == ultimo or not c.is_alive() or c.es_inmune(RAYO):
			continue
		if randf() < StatusEffects.prob_final(spell.a_tierra_prob, _lanza(), c, RAYO):
			c.apply_status(RAYO)
			_electrizado_fuerte(spell, c)
			_pantalla._log_extra("⚡ La descarga baja a tierra y electriza a %s." % _pantalla._etq(c))


# EL SUELO QUE PIDE (06/12): el Rocio con la BARRIDA HELADA pide "lluvia y luego viento" (SueloRoto.MAGIA_LLUVIA_VIENTO,
# viento_hielo.gd) y deja en la forma los pies de los que pilla, para que el viento les reviente encima (viajan al espejo).
var _forma_barrida = null   # la forma del suelo de la Barrida que esta en marcha (la usa _barrida para sus golpes)


func tipo_suelo(spell: SpellData, f_ef, reparto: Array) -> int:
	_forma_barrida = null
	if spell.barrida <= 0.0 or spell.suelo_mapa != SueloRoto.Tipo.MAGIA_LLUVIA:
		return spell.suelo_mapa
	if f_ef != null and f_ef.puntos.is_empty():
		for r in reparto:
			var c: Combatant = r.get("c")
			if c != null and not f_ef.puntos.has(_pantalla.turno_mapa.pies_de(c)):
				f_ef.puntos.append(_pantalla.turno_mapa.pies_de(c))
	_forma_barrida = f_ef
	return SueloRoto.Tipo.MAGIA_LLUVIA_VIENTO


# ------------------------------------------------------------
#  AL ACABAR EL HECHIZO
# ------------------------------------------------------------
func tras_hechizo(spell: SpellData, obj: Combatant, tocados: Array, punto: Variant, en_mapa: bool) -> void:
	var vivos: Array = []
	for t in tocados:
		if (t as Combatant).is_alive() and not vivos.has(t):
			vivos.append(t)
	_chispa_de_mana(spell, vivos)
	_escarcha(spell, vivos)
	poco.tras_hechizo(spell, obj, punto, en_mapa)   # (10/12) el suelo que se queda y la bola rezagada
	mar.tras_hechizo(spell, punto, en_mapa)   # (11/12) la Segunda ola
	venablo.tras_hechizo(spell, obj, en_mapa)   # (11/12) Trueno final y Lanza clavada
	estallido.tras_hechizo(spell, punto, en_mapa)   # (11/12) el Segundo amanecer: el sol se queda
	voragine.tras_hechizo(spell, obj, tocados, punto, en_mapa)   # (11/12) Ni el nombre, Escupe, Dos pozos, el pozo que se queda
	tormenta.tras_hechizo(spell, punto, en_mapa)   # (13/12) Supercelula: la nube se queda
	if en_mapa and punto is Vector2:
		_barrida(spell, punto, tocados)
		_marea_que_junta(spell, punto, vivos)
		fauces.tras_hechizo(spell, punto, vivos)   # (13/12) Arrastrar al agujero
	# SALE DOS VECES: la segunda, gratis y sobre el mismo sitio (y no vuelve a salir doble).
	if spell.doble_prob > 0.0 and not _doblando and randf() < spell.doble_prob and not _mag._rivales().is_empty():
		_pantalla._log_extra("✨ ¡%s sale dos veces!" % spell.nombre)
		_doblando = true
		tocados.append_array(_mag._resolver_hechizo(spell, obj))
		_doblando = false


# CHISPA DE MANA: +1 de mana por cada enemigo que quede quemado, con tope.
func _chispa_de_mana(spell: SpellData, vivos: Array) -> void:
	if spell.mana_por_quemado <= 0 or _lanza() == null:
		return
	var n: int = 0
	for c in vivos:
		if (c as Combatant).has_status(StatusEffects.Id.QUEMADURA):
			n += 1
	n = mini(n, spell.mana_por_quemado)
	if n > 0:
		_lanza().regen_mana(float(n))
		_pantalla._log_extra("🔷 Las brasas le devuelven %d de maná a %s." % [n, _lanza().nombre])


# ESCARCHA: a los que no hayan quedado mojados, Frio.
func _escarcha(spell: SpellData, vivos: Array) -> void:
	if spell.escarcha_prob <= 0.0:
		return
	var FRIO: int = StatusEffects.Id.CONGELACION
	for v in vivos:
		var c: Combatant = v
		if c.has_status(StatusEffects.Id.MOJADO) or c.es_inmune(FRIO):
			continue
		if randf() < StatusEffects.prob_final(spell.escarcha_prob, _lanza(), c, FRIO):
			c.apply_status(FRIO)
			_pantalla._log_extra("❄ La escarcha se le pega a %s (Frío)." % _pantalla._etq(c))


# BARRIDA HELADA: tras la ola, un viento de HIELO por la misma linea. A los mojados les mete cargas de Congelado (el golpe
# de hielo sobre mojado ya pone una: aqui van las demas).
func _barrida(spell: SpellData, punto: Vector2, tocados: Array) -> void:
	if spell.barrida <= 0.0:
		return
	var viento: SpellData = spell.duplicate() as SpellData
	viento.elemento = Elementos.Elemento.HIELO
	viento.hits = 1
	viento.efectos = []
	viento.elemento_mix = {}
	viento.barrida = 0.0
	var CONG: int = StatusEffects.Id.CONGELADO
	var tanda: int = spell.golpes() + 1
	# SUS GOLPES LLEGAN CON EL VIENTO (06/12): el suelo del hechizo ya se solto; se vuelve a poner mientras se resuelven
	# (en el espejo sigue puesto hasta el final del paquete: los dos calculan lo mismo, por el elemento HIELO).
	var ef = _pantalla.efectos
	var repone: bool = ef._suelo_forma == null and _forma_barrida != null
	if repone:
		ef._suelo_forma = _forma_barrida
		ef._suelo_tipo = SueloRoto.Tipo.MAGIA_LLUVIA_VIENTO
	for v in _pantalla.turno_mapa.hechizos_mapa.dentro_del_hechizo(spell, _lanza(), punto):
		var c: Combatant = v
		if not c.is_alive():
			continue
		if spell.barrida_congela > 1 and c.has_status(StatusEffects.Id.MOJADO) and not c.es_inmune(CONG):
			c.sumar_cargas_control(CONG, spell.barrida_congela - 1)
		_mag.golpes_magia._resolver_golpes_hechizo(viento, c, 1.0, spell.barrida, false, null, false, tanda)
		if not tocados.has(c):
			tocados.append(c)
	if repone:
		ef._suelo_forma = null
	_forma_barrida = null


# MAREA QUE JUNTA: arrastra a los tocados hacia el centro de la ola, hasta dejarlos a junta_linea de el.
func _marea_que_junta(spell: SpellData, punto: Vector2, vivos: Array) -> void:
	if spell.junta_linea <= 0.0:
		return
	var f = _pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, _lanza(), punto)
	var centro: Vector2 = f.origen + f.dir * (f.largo * 0.5) if f.largo > 0.0 else f.centro
	for v in vivos:
		var c: Combatant = v
		var d: float = _pantalla.turno_mapa.pies_de(c).distance_to(centro)
		if d > spell.junta_linea:
			_pantalla.turno_mapa.tirones.pedir_atraccion(c, _lanza(), centro, d - spell.junta_linea)


# ------------------------------------------------------------
#  LAS CURAS (Vendaje de luz)
# ------------------------------------------------------------
# A quien cura y a cuanto de lo suyo: [[Combatant, mult]]. VENDA QUE SALTA: tras el elegido, al mas herido de los suyos que
# tenga cerca.
func destinos_cura(spell: SpellData, vivos: Array) -> Array:
	var out: Array = []
	for c in vivos:
		out.append([c, 1.0])
	out = luz.reparto(spell, out)   # (06/12) Al mas herido
	if spell.cura_salto <= 0.0 or vivos.size() != 1 or _pantalla.turno_mapa == null:
		return out
	var de: Combatant = vivos[0]
	var mejor: Combatant = null
	var falta: float = 0.0
	for a in _pantalla._aliados_vivos():
		var c: Combatant = a
		if c == de or _pantalla.turno_mapa.hueco_entre(de, c) > spell.cura_salto_dist:
			continue
		var f: float = 1.0 - c.current_hp / maxf(1.0, c.max_hp)
		if f > falta:
			mejor = c
			falta = f
	if mejor != null:
		out.append([mejor, spell.cura_salto])
	return out


# Lo que se lleva AL INSTANTE (la Cura que dura deja el resto para la regeneracion) y Primeros auxilios.
func cura_mult(spell: SpellData, c: Combatant) -> float:
	var m: float = spell.cura_inmediata * spell.cura_mult_nodo   # (06/12) Oracion corta
	if c == _lanza() and spell.cura_propia > 0.0:
		m *= 1.0 + spell.cura_propia
	return m


# Despues de curar a 'c' ('entera' = la cura sin el recorte de la Cura que dura; 'vida_antes' = la parte de su vida que tenia).
func tras_cura(spell: SpellData, c: Combatant, entera: float, vida_antes: float) -> void:
	if not c.is_alive():
		return
	if spell.cura_regen_turnos > 0 and spell.cura_regen_pct > 0.0:
		c.apply_status(StatusEffects.Id.REGENERACION, spell.cura_regen_turnos, entera * spell.cura_regen_pct)
		if spell.cura_limite > 0.0 and vida_antes < spell.cura_limite_vida:
			c.apply_status(StatusEffects.Id.BALUARTE, spell.cura_regen_turnos, -1.0, 1, false, -1, 1.0 + spell.cura_limite)
			_pantalla._log_extra("🛡 %s estaba al límite: la luz le sostiene (Baluarte)." % c.nombre)
	if spell.cura_quita_males > 0:
		var quitados: Array = c.limpiar_debuffs(spell.cura_quita_males)
		if not quitados.is_empty():
			_pantalla._log_extra("✨ La luz le cierra la herida a %s." % c.nombre)
	if spell.cura_fortaleza > 0:
		c.apply_status(StatusEffects.Id.FORTALEZA, spell.cura_fortaleza)
	luz.tras_cura(spell, c, vida_antes, entera)   # (06/12) Amparo y lo que se queda la Luz


# Una vez por lanzamiento, despues de curar a todos (apoyo_magia._curar_con_hechizo).
func tras_cura_grupo(spell: SpellData) -> void:
	luz.tras_cura_grupo(spell)   # (06/12) Deslumbra
