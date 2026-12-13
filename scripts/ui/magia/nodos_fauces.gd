# ============================================================
# LO QUE HACEN LOS NODOS DE FAUCES DEL VACIO (13/12; campos en scripts/items/magia/campos_fauces.gd, memoria
# arboles-magia-eclipse). Sin mejoras: UN mordisco de Vacio a cada uno de dentro (el reparto de siempre).
#   empezar()      nodos_magia.empezar: DEVORAR (la grieta del suelo se traga los estados buenos antes del mordisco)
#   mult()         nodos_magia.mult_golpe: Devorar (+ por estado tragado), BESTIA ENTERA (ignora parte de la Defensa
#                  magica y una parte va sin defensa) y MANADA (+ por mordisco de antes al mismo)
#   tras_golpe()   nodos_magia.tras_golpe: ARRASTRAR (cargas de Derribado), RUGIDO (cargas de Miedo), VACIO QUE ROE (Roído),
#                  LO QUE SE TRAGA, ALIMENTA (maná por muerto) y HAMBRE (el muerto suelta un gusanito que muerde a otro)
#   engendros()    combat_magia._resolver_hechizo: ENGENDROS (los mordiscos repartidos; OLFATO, a los de menos vida)
# Arrastrar tira con junta_linea (nodos_magia._marea_que_junta); Las grietas no se cierran es el suelo de siempre
# (suelo_magia.gd). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const ROIDO := StatusEffects.Id.ROIDO

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia

var _devorados: Dictionary = {}   # Combatant -> estados buenos que le ha tragado la grieta en este lanzamiento
var _mordiscos: Dictionary = {}   # Combatant -> mordiscos que lleva en este lanzamiento (Manada)
var _ya: Dictionary = {}          # Combatant -> ya ha tirado sus controles en este lanzamiento (una vez por mordido)
var _dentro: Array = []           # los de dentro al lanzarlo (Hambre)
var _foco: float = 1.0
var _escala_bocado: float = 1.0   # lo que vale un mordisco de engendro
var _por_salir: Array = []       # los que han caido y aun no han soltado su gusanito (Hambre)
var _forma = null                # la de su dibujo, en esta accion (forma_efecto)
var _junto: Dictionary = {}      # Combatant -> lo que se ha llevado (engendros)
var _orden: Array = []
var _mana_dado: float = 0.0       # lo devuelto en este lanzamiento (Lo que se traga, alimenta)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func empezar(spell: SpellData, reparto: Array) -> void:
	_devorados = {}
	_mordiscos = {}
	_ya = {}
	_por_salir = []
	_mana_dado = 0.0
	_dentro = []
	for t in reparto:
		_dentro.append(t["c"])
	if spell.devorar <= 0:
		return
	for c in _dentro:
		var comidos: Array = _tragar_buenos(c, spell.devorar)
		if not comidos.is_empty():
			_devorados[c] = comidos.size()
			_pantalla._log_extra("🛸 La grieta se traga lo que protegía a %s: %s." % [_pantalla._etq(c), ", ".join(comidos)])


# Los estados BUENOS de verdad: ni los malos, ni las pasivas (los mutantes), ni lo que dura toda la pelea.
func _tragar_buenos(c: Combatant, cuantos: int) -> Array:
	var ids: Array = []
	for e in c.statuses:
		var d: Dictionary = e.d
		if bool(d.get("debuff", false)) or bool(d.get("pasiva", false)) or bool(d.get("no_se_limpia", false)) \
				or bool(d.get("de_la_pelea", false)) or int(d.get("turns", 0)) >= 999 or ids.has(e.id()):
			continue
		ids.append(e.id())
	ids.shuffle()
	var out: Array = []
	for id_est in ids.slice(0, cuantos):
		c.quitar_estado(id_est)
		out.append(String(StatusEffects.def(id_est).get("nombre", "?")))
	return out


func mult(spell: SpellData, o: Combatant) -> float:
	var m: float = 1.0
	if _devorados.has(o):
		m *= 1.0 + spell.devorar_pct * float(_devorados[o])
	if spell.bestia_ignora > 0.0 or spell.bestia_verdadero > 0.0:
		m *= _bestia(spell, o)
	if spell.manada > 0.0:
		m *= 1.0 + minf(spell.manada * float(_mordiscos.get(o, 0)), spell.manada_tope)
	_mordiscos[o] = int(_mordiscos.get(o, 0)) + 1
	return m


# BESTIA ENTERA: el daño baja con la defensa por StatsMath.factor_defensa (lineal en el ataque), asi que basta comparar
# factores: el mordisco con la Defensa magica que no ignora, y su parte verdadera sin defensa ninguna.
static func _bestia(spell: SpellData, o: Combatant) -> float:
	var d: float = o.mdef_value()
	var f_normal: float = StatsMath.factor_defensa(d)
	if f_normal <= 0.0:
		return 1.0
	var f_ign: float = StatsMath.factor_defensa(d * (1.0 - spell.bestia_ignora))
	return ((1.0 - spell.bestia_verdadero) * f_ign + spell.bestia_verdadero * _sin_defensa(o)) / f_normal


# El factor de la parte verdadera: sin Defensa magica y sin lo que resolve_spell le quita despues por la armadura contra la magia y
# por resistirla (se lo lleva el golpe entero: aqui se le devuelve).
static func _sin_defensa(o: Combatant) -> float:
	var quita: float = (1.0 - clampf(o.armor_reduction_magica, 0.0, StatsMath.ARMOR_REDUCTION_MAX)) * o.resiste_magia
	return StatsMath.factor_defensa(0.0) / maxf(quita, 0.05)


# Que parte del mordisco es la verdadera (para su numero aparte: dano_verdadero.gd).
func parte_verdadera(spell: SpellData, o: Combatant) -> float:
	if spell.bestia_verdadero <= 0.0:
		return 0.0
	var v: float = spell.bestia_verdadero * _sin_defensa(o)
	return v / (v + (1.0 - spell.bestia_verdadero) * StatsMath.factor_defensa(o.mdef_value() * (1.0 - spell.bestia_ignora)))


func tras_golpe(spell: SpellData, o: Combatant) -> void:
	if spell == null or o == null:
		return
	var lanza: Combatant = _mag._lanza()
	if not o.is_alive():
		_al_morir(spell, o, lanza)
		return
	if _ya.has(o):
		return
	_ya[o] = true
	if spell.arrastra_derribo > 0 and not o.es_inmune(StatusEffects.Id.DERRIBADO):
		_control(o, StatusEffects.Id.DERRIBADO, spell.arrastra_derribo, "🛸 La bestia arrastra a %s al agujero")
	if spell.rugido_cargas > 0 and not o.es_inmune(StatusEffects.Id.MIEDO) \
			and randf() < StatusEffects.prob_final(spell.rugido_prob, lanza, o, StatusEffects.Id.MIEDO):
		_control(o, StatusEffects.Id.MIEDO, spell.rugido_cargas, "🛸 El rugido del Vacío alcanza a %s")
	if spell.roe_prob > 0.0 and not o.es_inmune(ROIDO) and randf() < StatusEffects.prob_final(spell.roe_prob, lanza, o, ROIDO):
		o.apply_status(ROIDO, spell.roe_turnos)
		if o.has_status(ROIDO):
			_pantalla._log_extra("🛸 El Vacío roe a %s: queda Roído." % _pantalla._etq(o))


func _control(o: Combatant, id: int, n: int, frase: String) -> void:
	var nom: String = String(StatusEffects.def(id).get("nombre", "?"))
	if o.sumar_cargas_control(id, n):
		_pantalla._log_extra((frase + " y queda %s.") % [_pantalla._etq(o), nom])
	else:
		_pantalla._log_extra((frase + " (%s).") % [_pantalla._etq(o), o.texto_barra(id)])


func _al_morir(spell: SpellData, o: Combatant, lanza: Combatant) -> void:
	if spell.traga_mana > 0.0 and lanza != null and lanza.is_alive():
		var gastado: float = float(_mag._coste_efectivo(spell))
		var dar: float = minf(gastado * spell.traga_mana, gastado * spell.traga_mana_tope - _mana_dado)
		if dar > 0.0:
			_mana_dado += dar
			lanza.regen_mana(dar)
			_pantalla._log_extra("🔷 Lo que se traga la bestia le devuelve %s de maná a %s." % [_pantalla._n(dar), lanza.nombre])
	if spell.hambre and not _por_salir.has(o):
		_por_salir.append(o)   # sale cuando acaban los mordiscos (engendros)


# HAMBRE: del que ha caido sale un gusanito que muerde a otro de dentro. Uno detras de otro, tras los 7 mordiscos, en la tanda
# 'tanda'. Devuelve lo que hizo ({} si no queda nadie).
func _sale_gusanito(spell: SpellData, o: Combatant, tanda: int) -> Dictionary:
	var otros: Array = _dentro.filter(func(x): return x != o and (x as Combatant).is_alive())
	if otros.is_empty():
		return {}
	var a: Combatant = otros.pick_random()
	_pantalla._log_extra("🛸 De %s sale un gusanito que va a por %s." % [_pantalla._etq(o), _pantalla._etq(a)])
	return _mag.golpes_magia._resolver_golpes_hechizo(spell, a, _foco, _escala_bocado, true, o, false, tanda)


# LO QUE EL DIBUJO TIENE QUE SABER (viaja con su suelo): si son engendros, si las grietas se quedan y el sitio de cada mordisco
# (se corrige en engendros(), cuando se sabe a quien le toca). Lo lee eclipse_abismo.desde_suelo.
const _TAbismo = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
func forma_efecto(spell: SpellData, f, reparto: Array) -> void:
	f.apertura = float((_TAbismo.ENGENDROS if spell.engendros > 0 else 0) | (_TAbismo.SE_QUEDAN if spell.suelo_turnos > 0 else 0))
	if spell.engendros > 0 and not reparto.is_empty():
		var sitios: Array = []
		for _i in spell.engendros:
			sitios.append(f.centro)
		f.puntos = sitios
	_forma = f


# ARRASTRAR AL AGUJERO: al acabar, los mordidos que siguen en pie van hacia el centro del circulo (como la Marea que junta).
const JUNTA := 24.0   # hasta esta distancia del centro
func tras_hechizo(spell: SpellData, punto: Variant, vivos: Array) -> void:
	if spell.arrastra_derribo <= 0 or not (punto is Vector2) or _pantalla.turno_mapa == null:
		return
	var f = _pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, _mag._lanza(), punto)
	for c in vivos:
		var d: float = _pantalla.turno_mapa.pies_de(c).distance_to(f.centro)
		if d > JUNTA:
			_pantalla.turno_mapa.tirones.pedir_atraccion(c, _mag._lanza(), f.centro, d - JUNTA)


# ENGENDROS: los mordiscos repartidos entre los de dentro, por turnos (OLFATO: primero los de menos vida). Cada uno vale
# 1/N del golpe por cada enemigo de dentro (hasta N): entre todos pegan lo mismo que la bestia, y uno solo se los lleva
# todos. Devuelve lo de cada enemigo con la forma de _resolver_golpes_hechizo (una entrada por enemigo).
func engendros(spell: SpellData, reparto: Array, foco: float) -> Array:
	_foco = foco
	var n_b: int = maxi(spell.engendros, 1)
	var objetivos: Array = []
	for t in reparto:
		objetivos.append(t["c"])
	var escala: float = float(reparto[0].get("escala", 1.0)) if not reparto.is_empty() else 1.0
	_escala_bocado = escala * float(mini(objetivos.size(), n_b)) / float(n_b)
	_junto = {}
	_orden = []
	var sitios: Array = []
	for k in n_b:
		var vivos: Array = objetivos.filter(func(x): return (x as Combatant).is_alive())
		if vivos.is_empty():
			break
		if spell.olfato:
			vivos.sort_custom(func(x, y): return (x as Combatant).current_hp < (y as Combatant).current_hp)
		var c: Combatant = vivos[k % vivos.size()] if not spell.olfato else vivos[0]
		sitios.append(_pantalla.turno_mapa.pies_de(c))
		_sumar(_mag.golpes_magia._resolver_golpes_hechizo(spell, c, foco, _escala_bocado, true, null, false, k))
	_sitios_al_dibujo(sitios, n_b)
	# HAMBRE, detras de los mordiscos: los que caen por ella sueltan el suyo (en cadena)
	var tanda: int = n_b
	while not _por_salir.is_empty():
		var r: Dictionary = _sale_gusanito(spell, _por_salir.pop_front(), tanda)
		if r.is_empty():
			break
		_sumar(r)
		tanda += 4   # (uno detras de otro, que se vea a cada uno)
	_por_salir.clear()
	var out: Array = []
	for c in _orden:
		out.append(_junto[c])
	return out


# Una entrada por enemigo, con todo lo que se ha llevado.
func _sumar(r: Dictionary) -> void:
	var c: Combatant = r["c"]
	if not _junto.has(c):
		_junto[c] = r
		_orden.append(c)
		return
	var j: Dictionary = _junto[c]
	j["dano"] = float(j["dano"]) + float(r["dano"])
	j["golpes"] = int(j["golpes"]) + int(r["golpes"])
	j["crit"] = bool(j["crit"]) or bool(r["crit"])
	(j["trail"] as Array).append_array(r["trail"])
	(j["estados"] as Array).append_array(r["estados"])


# A quien ha mordido cada uno: al dibujo de aqui (la forma es la misma que espera en la cola) y al que ya va en el paquete.
func _sitios_al_dibujo(sitios: Array, n: int) -> void:
	if _forma == null or sitios.is_empty() or _forma.puntos.size() != n:
		return
	while sitios.size() < n:   # han caido todos antes: los que faltan muerden donde el ultimo
		sitios.append(sitios.back())
	_forma.puntos = sitios
	_pantalla.espejo.impactos_red.cambiar_puntos(sitios)
