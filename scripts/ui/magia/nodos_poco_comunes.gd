# ============================================================
# LO QUE HACEN LOS NODOS DE LAS MAGIAS POCO COMUNES (10/12; campos en scripts/items/magia/campos_poco_comunes.gd):
# Andanada ignea, Pulso arcano, Rayo y Torrente. Lo llaman con una linea:
#   empezar()       nodos_magia.empezar: al soltarlo (el Eco cuenta desde aqui)
#   mult()          nodos_magia.mult_golpe: cada golpe, ANTES de pegar (Eco, Grieta, Contra lo grande)
#   tras_golpe()    nodos_magia.tras_golpe: cada golpe que entra (Secar, Eco, Grieta, Silencio)
#   helice_abierta() combat_magia: el reparto del proyectil, un orbe por carril
#   turno_enemigo() charcos.charcos_turno_enemigo: la Grieta se cierra
#   resaca()        combat_magia: la vuelta de la ola tras el empujon (tirones._despues)
#   bolas_ahora()   cuantas bolas caen YA (apoyo_magia, hechizos_mapa, golpes_magia): sin las rezagadas
#   tras_hechizo()  nodos_magia.tras_hechizo: el suelo que se queda (suelo_magia.gd) y guardar la bola rezagada
#   empieza_turno() turno_jugador: cae la bola rezagada y el rayo que espera
#   esperar()       combat_magia: el Rayo que espera, si cae donde no hay nadie
#   siguiente_mojado(), radio_salpicon()   nodos_magia.cadena / combat_magia (El agua conduce, Impacto ancho)
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TSuelo = preload("res://scripts/ui/magia/suelo_magia.gd")

var _pantalla: Pantalla
var suelo: _TSuelo
var _mag:
	get: return _pantalla.magia
var _tenia_contra: bool = false   # el de este golpe llevaba el estado de 'contra_estado' (Secar)
var ultimas_bolas: Array = []     # donde han caido las bolas de este lanzamiento (golpes_magia._resolver_dispersa)
var _rezagadas: Dictionary = {}   # Combatant (quien la lanzo) -> {spell, obj, punto, n}
var _cayendo: bool = false        # esta cayendo algo dejado para luego: no se guarda otro
var _esperas: Dictionary = {}     # Combatant (quien lo lanzo) -> {spell, punto} (Rayo que espera)
var _mojados: Array = []          # los que estaban mojados al lanzar (El agua conduce)
var _derribados: Array = []       # a quien ya ha tumbado este lanzamiento (Derriba: una vez a cada uno)
var _eco: Dictionary = {}         # Combatant -> impactos que ha encajado en ESTE lanzamiento (Eco)
var _grieta_dicha: Array = []     # a quien ya se le ha dicho la Grieta en este lanzamiento
const META_GRIETA := &"grieta_arcana"   # en el enemigo: {"v": cuanto baja su defensa magica, "t": turnos suyos que quedan}


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	suelo = _TSuelo.new(pantalla)


func empezar(spell: SpellData) -> void:
	_eco.clear()
	_grieta_dicha.clear()
	_derribados.clear()
	# EL AGUA CONDUCE: los mojados AL LANZAR (el rayo evapora el Mojado del primero al pegarle, y la cadena sale despues).
	_mojados.clear()
	if spell.cadena_mojado > 0.0:
		for v in _mag._rivales():
			if v.has_status(StatusEffects.Id.MOJADO):
				_mojados.append(v)


# Lo que multiplica ESTE golpe a 'o' (de lo de las poco comunes). Se mira ANTES de pegarle.
func mult(spell: SpellData, o: Combatant) -> float:
	_tenia_contra = spell.contra_estado >= 0 and o.has_status(spell.contra_estado)
	var m: float = 1.0
	if spell.eco > 0.0 and int(_eco.get(o, 0)) > 0:
		m *= 1.0 + spell.eco
	if spell.contra_grande > 0.0 and (o.es_jefe or o.mutante):
		m *= 1.0 + spell.contra_grande
	return m * _mult_grieta(spell, o)


# LA GRIETA (de cualquiera de los tuyos, en cualquier hechizo): el daño como si su defensa magica fuera menor. Se saca con
# la misma cuenta que StatsMath.resolve_spell (el daño no baja en proporcion a la defensa).
func _mult_grieta(spell: SpellData, o: Combatant) -> float:
	var st: Dictionary = o.get_meta(META_GRIETA, {})
	var v: float = float(st.get("v", 0.0))
	var a: Combatant = _mag._lanza()
	if v <= 0.0 or a == null:
		return 1.0
	var atk: float = spell.dano_base / float(maxi(spell.golpes(), 1)) * StatsMath.magia_factor(a.hab("magia")) \
		* StatsMath.amp_con_guardado(a.magic_amp, a.magia_base_factor) * StatsMath.SPELL_DAMAGE_MULT \
		* StatsMath.magia_dano_mult * a.status_spell_dmg_mult()
	var d: float = o.mdef_value()
	var antes: float = StatsMath.damage(atk, d)
	if antes <= 0.0:
		return 1.0
	return StatsMath.damage(atk, d * (1.0 - v)) / antes


# Tras un golpe que ha entrado.
func tras_golpe(spell: SpellData, o: Combatant) -> void:
	# SECAR (Andanada): al que llevaba el estado de 'contra_estado' (el Empapado) se le quita; el +daño ya lo puso
	# contra_estado_mult.
	if spell.quita_contra and _tenia_contra and o.quitar_estado(spell.contra_estado):
		_pantalla._log_extra("🔥 La salva seca a %s." % _pantalla._etq(o))
	_tenia_contra = false
	_eco[o] = int(_eco.get(o, 0)) + 1
	if not o.is_alive():
		return
	# GRIETA ARCANA: le baja la defensa magica (vuelve a contar sus turnos si ya la tenia).
	if spell.grieta > 0.0 and spell.grieta_turnos > 0:
		o.set_meta(META_GRIETA, {"v": spell.grieta, "t": spell.grieta_turnos})
		if not _grieta_dicha.has(o):
			_grieta_dicha.append(o)
			_pantalla._log_extra("✨ %s queda agrietado: un %d %% menos de Defensa mágica %d turnos." % [
				_pantalla._etq(o), roundi(spell.grieta * 100.0), spell.grieta_turnos])
	# DERRIBA (Torrente): sus cargas de Derribado, una vez por lanzamiento a cada uno.
	if spell.derriba > 0 and not _derribados.has(o) and not o.es_inmune(StatusEffects.Id.DERRIBADO):
		_derribados.append(o)
		if o.sumar_cargas_control(StatusEffects.Id.DERRIBADO, spell.derriba):
			_pantalla._log_extra("🛐 La ola tumba a %s." % _pantalla._etq(o))
	# SILENCIO: un turno sin sus magias.
	if spell.silencio_prob > 0.0 and not o.es_inmune(StatusEffects.Id.SILENCIO) \
			and randf() < StatusEffects.prob_final(spell.silencio_prob, _mag._lanza(), o, StatusEffects.Id.SILENCIO):
		o.apply_status(StatusEffects.Id.SILENCIO, 1)
		if o.has_status(StatusEffects.Id.SILENCIO):
			_pantalla._log_extra("🤐 %s queda en Silencio." % _pantalla._etq(o))


# Al empezar 'e' su turno: la Grieta le dura un turno menos (se cierra cuando ya no le quedan).
func turno_enemigo(e: Combatant) -> void:
	if e == null or not e.has_meta(META_GRIETA):
		return
	var st: Dictionary = e.get_meta(META_GRIETA)
	st["t"] = int(st.get("t", 0)) - 1
	if int(st["t"]) < 0:
		e.remove_meta(META_GRIETA)
	else:
		e.set_meta(META_GRIETA, st)


# HELICE ABIERTA: los orbes se separan. El primero va al de siempre (el primero de la linea); el otro, al primero DISTINTO
# de un pasillo mas ancho (helice_carril a cada lado). Si son dos, la mitad a cada uno; si no hay otro, todo al de siempre.
# (Por carriles paralelos no valia: la linea sale de tus pies y los cuerpos se levantan de los suyos, y el carril de abajo
# pasaba por debajo de todos.)
func helice_abierta(spell: SpellData, reparto: Array, punto: Variant) -> Array:
	if spell.helice_carril <= 0.0 or not (punto is Vector2) or _pantalla.turno_mapa == null or reparto.is_empty():
		return reparto
	var tm = _pantalla.turno_mapa
	var c: Combatant = _mag._lanza()
	var f = tm.hechizos_mapa.forma_hechizo(spell, c, punto)
	if f.tipo != CombatFormas.Tipo.LINEA:
		return reparto
	var primero: Combatant = reparto[0]["c"]
	var ancha = CombatFormas.linea(f.origen, f.dir, f.largo, f.ancho + 2.0 * spell.helice_carril)
	var otro: Combatant = null
	for d in tm.formas_golpe._reparto_en(tm.hechizos_mapa.huella_hechizo(spell), c, ancha, true):
		var v: Combatant = d["c"]
		if v != null and v != primero and v.is_alive():
			otro = v
			break
	if otro == null:
		return reparto
	var esc: float = float(reparto[0]["escala"])
	var out: Array = [{"c": primero, "escala": esc * 0.5}, {"c": otro, "escala": esc * 0.5}]
	out.append_array(reparto.slice(1).filter(func(x): return x["c"] != otro))   # lo que ya llevara (Atraviesa)
	return out


# Cuantas bolas caen en ESTE lanzamiento: las de la magia menos las rezagadas (o la rezagada sola, al caer).
func bolas_ahora(spell: SpellData) -> int:
	if _mag._solo_bolas >= 0:
		return _mag._solo_bolas
	return maxi(spell.golpes() - (spell.rezagadas if not _cayendo else 0), 1)


func tras_hechizo(spell: SpellData, obj: Combatant, punto: Variant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if not en_mapa or not (punto is Vector2):
		ultimas_bolas = []
		return
	# EL SUELO QUE SE QUEDA: en la Andanada, donde ha caido cada bola (del tamaño al que revienta); en lo que cae en un
	# punto (el Rayo: Aire cargado), donde cayo, del tamaño de su salpicon.
	if spell.suelo_turnos > 0 and spell.dispersa and not ultimas_bolas.is_empty():
		var r: float = spell.reventon if spell.reventon > 0.0 else MagiaAire.R_REVIENTA
		var formas: Array = []
		for p in ultimas_bolas:
			formas.append(CombatFormas.circulo(p, r))
		suelo.poner(spell, yo, formas)
	elif spell.suelo_turnos > 0 and spell.forma == CombatFormas.Tipo.PUNTO and obj != null:
		suelo.poner(spell, yo, [CombatFormas.circulo(_pantalla.turno_mapa.pies_de(obj), radio_salpicon(spell))])
	elif spell.suelo_turnos > 0 and spell.forma == CombatFormas.Tipo.CIRCULO and yo != null:   # (13/12) Shock termico
		suelo.poner(spell, yo, [_pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, yo, punto)])
	elif spell.suelo_turnos > 0 and spell.forma == CombatFormas.Tipo.LINEA and yo != null:
		suelo.poner(spell, yo, [_pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, yo, punto)])   # Charcos: la ola entera
	# OLA QUE TE LLEVA (Torrente): avanzas con la ola, hacia donde va.
	if spell.te_lleva > 0.0 and yo != null and yo.is_alive() and not _cayendo:
		var f_ola = _pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, yo, punto)
		var pies: Vector2 = _pantalla.turno_mapa.pies_de(yo)
		_pantalla.turno_mapa.tirones.pedir_atraccion(yo, yo, pies + f_ola.dir.normalized() * spell.te_lleva, spell.te_lleva)
	ultimas_bolas = []
	# TRUENO QUE ATURDE: una vez por lanzamiento, al primero (prende el Aturdido: cargas en su barra).
	if spell.trueno_aturde > 0.0 and obj != null and obj.is_alive() and not obj.es_inmune(StatusEffects.Id.ATURDIDO) \
			and randf() < StatusEffects.prob_final(spell.trueno_aturde, yo, obj, StatusEffects.Id.ATURDIDO):
		obj.apply_status(StatusEffects.Id.ATURDIDO)
		_pantalla._log_extra("⚡ El trueno sacude a %s (%s)." % [_pantalla._etq(obj), obj.texto_barra(StatusEffects.Id.ATURDIDO)])
	# BOLA REZAGADA: se guarda para el turno siguiente de quien la lanzo (sobre su objetivo, o donde apunto).
	if spell.rezagadas > 0 and not _cayendo and yo != null and not _rezagadas.has(yo):
		_rezagadas[yo] = {"spell": spell, "obj": obj, "punto": punto, "n": spell.rezagadas}


# RESACA: al empujon que se acaba de pedir para 'c' le cuelga la vuelta hacia quien lo lanzo.
func resaca(spell: SpellData, c: Combatant) -> void:
	if spell.resaca <= 0.0 or c == null or _pantalla.turno_mapa == null:
		return
	var tirones: Array = _pantalla.turno_mapa._tirones
	for k in range(tirones.size() - 1, -1, -1):
		if tirones[k]["c"] == c:
			tirones[k]["luego"] = {"de": _mag._lanza(), "px": spell.resaca}
			return


# A que distancia de su cuerpo salpica lo que cae en un punto (Impacto ancho).
func radio_salpicon(spell: SpellData) -> float:
	return spell.salpicon_radio if spell.salpicon_radio > 0.0 else _pantalla.turno_mapa.SALPICON_MIN


# EL AGUA CONDUCE: desde un mojado, la cadena salta al mojado mas cercano que no haya recibido, hasta cadena_mojado.
# Mojado = lo estaba al lanzar o lo esta ahora.
func _mojado(c: Combatant) -> bool:
	return _mojados.has(c) or c.has_status(StatusEffects.Id.MOJADO)


func siguiente_mojado(spell: SpellData, desde: Combatant, ya: Array) -> Combatant:
	if spell.cadena_mojado <= 0.0 or desde == null or not _mojado(desde):
		return null
	var mejor: Combatant = null
	var d_mejor: float = INF
	for v in _mag._rivales():
		if v == desde or ya.has(v) or not _mojado(v):
			continue
		var d: float = _pantalla.turno_mapa.hueco_entre(desde, v)
		if d <= spell.cadena_mojado and d < d_mejor:
			mejor = v
			d_mejor = d
	return mejor


# RAYO QUE ESPERA: lo que cae donde no hay nadie se guarda para el turno siguiente de quien lo lanzo. true = guardado.
func esperar(spell: SpellData, punto: Variant) -> bool:
	var yo: Combatant = _mag._lanza()
	if not spell.espera or _cayendo or not (punto is Vector2) or yo == null or _esperas.has(yo):
		return false
	_esperas[yo] = {"spell": spell, "punto": punto}
	_pantalla._set_log("⚡ El rayo de %s se queda esperando en el cielo." % yo.nombre)
	return true


# Al empezar 'c' su turno: cae lo que dejo para luego (la bola rezagada, el rayo que espera). true si ya no queda nadie.
func empieza_turno(c: Combatant) -> bool:
	if _pantalla._espejo or c == null:
		return false
	if _rezagadas.has(c):
		var st: Dictionary = _rezagadas[c]
		_rezagadas.erase(c)
		var obj: Combatant = st.get("obj")
		if obj == null or not obj.is_alive():
			obj = _mas_cerca(st["punto"])
		if obj != null and c.is_alive():
			_pantalla._log_extra("🔥 Cae la bola rezagada de %s." % c.nombre)
			_soltar_tarde(c, st["spell"], obj, int(st["n"]))
	if _esperas.has(c):
		var st_e: Dictionary = _esperas[c]
		_esperas.erase(c)
		var sp: SpellData = st_e["spell"]
		var quien: Combatant = _quien_en(st_e["punto"], radio_salpicon(sp))
		if quien != null and c.is_alive():
			_pantalla._log_extra("⚡ El rayo que esperaba cae sobre %s." % _pantalla._etq(quien))
			_soltar_tarde(c, sp, quien, -1)
		else:
			_pantalla._log_extra("⚡ El rayo que esperaba se apaga: no ha pasado nadie.")
	return _pantalla._vivos().is_empty()


# Lo suelta 'c' sobre 'obj' fuera de su turno de lanzar (n >= 0: solo esas bolas). Remata a los que caigan.
func _soltar_tarde(c: Combatant, spell: SpellData, obj: Combatant, n: int) -> void:
	if _pantalla._vivos().is_empty():
		return
	var caja: Rect2 = _pantalla.turno_mapa.bulto_de(obj)
	var donde := Vector2(caja.get_center().x, caja.end.y)
	_cayendo = true
	if n >= 0:
		_mag._solo_bolas = n
	var tocados: Array = _mag.lanzar_de_enemigo(c, spell, donde, obj)
	_mag._solo_bolas = -1
	_cayendo = false
	var rematados: Array = []   # (la lista puede repetir a uno; _morir_enemigo, una vez por cada uno)
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive() and not rematados.has(t):
			rematados.append(t)
			_pantalla.muertes._morir_enemigo(t)
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()


# El enemigo que este (su cuerpo) dentro del circulo de 'r' en 'punto', el mas cercano; null = nadie.
func _quien_en(punto, r: float) -> Combatant:
	if not (punto is Vector2):
		return null
	var circ = CombatFormas.circulo(punto, r)
	var mejor: Combatant = null
	var d_min: float = INF
	for e in _pantalla._vivos():
		if not circ.toca(_pantalla.turno_mapa.bulto_de(e)):
			continue
		var d: float = _pantalla.turno_mapa.pies_de(e).distance_to(punto)
		if d < d_min:
			d_min = d
			mejor = e
	return mejor


func _mas_cerca(punto) -> Combatant:
	if not (punto is Vector2):
		return null
	var mejor: Combatant = null
	var d_min: float = INF
	for e in _pantalla._vivos():
		var d: float = _pantalla.turno_mapa.pies_de(e).distance_to(punto)
		if d < d_min:
			d_min = d
			mejor = e
	return mejor
