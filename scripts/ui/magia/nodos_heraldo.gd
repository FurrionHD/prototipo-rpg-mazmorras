# ============================================================
# LO QUE HACE HERALDO DEL VACIO (13/12; memoria arboles-magia-manto-vacio; campos en campos_heraldo.gd). Va sobre lo de los
# Filos y los Mantos (nodos_filos.gd: portadores, el lanzamiento compartido, META_FILO); aqui solo lo suyo:
#   herir()          dano_verdadero.de_golpe, tras cada golpe de ARMA con parte de Vacío: la herida sale de esa parte (y no del
#                    golpe entero). Con el Heraldo puesto: ENSAÑARSE, LO ARRANCADO ES TUYO y lo que suma a LA GRIETA CRECE.
#   tras_golpe()     nodos_filos.tras_golpe (y los seguimientos, muertes.gd): SE LO TRAGA y el gusano de LA GRIETA CRECE
#   tras_ataque()    textos_magia._gastar_imbue: EL HERALDO DESPIERTA (la corona, c.heraldo_corona)
#   al_poner()       nodos_mantos.al_poner: el ESCUDO DEL VACIO y la corona vacia
#   al_parar()       nodos_mantos.al_encajar: lo que ha parado el escudo hiere al que pega
#   al_morir()       muertes._morir_enemigo: NADIE SE QUEDA ATRAS
#   dibujar()        nodos_mantos.dibujar_estallido (evento ARBOL_MANTO + Vacío): lo pinta cada pantalla, segun el peso
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _THerida = preload("res://scripts/core/combatant/herida_vacio.gd")
const _TLlamada = preload("res://scripts/fx/vacio/llamada.gd")
const _TAtaque = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const META_FILO := &"filo_magia"        # (la de nodos_filos.gd)
const VACIO := Elementos.Elemento.VACIO
# EL PESO del evento dice cual es (viaja con 7 bits: 0..1,98)
const PESO_TRAGA := 0.25
const PESO_ESCUDO := 0.75
const PESO_ATRAS := 1.5
const DESPIERTO := 8                    # heraldo_corona: 0..6 esquirlas; 8 + n = despierto, y le quedan n ataques
const HERIDA_DESPIERTO := 2.0           # despierto, el tope de herida por golpe se dobla


# Lo que lleva puesto: {lanz, golpes, ...} o {} si no es el Heraldo.
static func _lleva(q: Combatant) -> Dictionary:
	if q == null or q.imbue_usos <= 0 or not q.has_meta(META_FILO):
		return {}
	var por_q: Dictionary = q.get_meta(META_FILO)
	return por_q if (por_q["lanz"]["spell"] as SpellData).heraldo else {}


static func al_poner(p, spell: SpellData, q: Combatant) -> void:
	q.heraldo_corona = 0
	if spell.heraldo and spell.heraldo_escudo > 0.0:
		var antes: float = q.runa_escudo_agua
		_escudo(q, q.max_hp * spell.heraldo_escudo, q.max_hp * spell.heraldo_escudo)
		if q.runa_escudo_agua > antes:
			p._log_extra("%s Escudo del Vacío para %s: %s." % [Elementos.icono(VACIO), q.nombre, p._n(q.runa_escudo_agua)])


static func quitar(q: Combatant) -> void:
	q.heraldo_corona = 0


# Le suma 'mas' de escudo de Vacío, sin pasar de 'tope' (si ya lleva uno mayor, se queda ese).
static func _escudo(q: Combatant, mas: float, tope: float) -> void:
	if mas <= 0.0 or q.runa_escudo_agua >= tope:
		return
	q.runa_escudo_agua = minf(q.runa_escudo_agua + mas, tope)
	q.runa_escudo_max = maxf(tope, q.runa_escudo_agua)
	q.escudo_luz = false
	q.runa_agua_rota = false
	q.set_meta(&"escudo_manto", {"elem": VACIO, "estado": -1})   # (nodos_mantos.META_ESCUDO) sin estado para el que lo rompe
	q.set_meta(&"escudo_elem", VACIO)


# Lo que llega a tener el escudo de LO ARRANCADO ES TUYO (con el Escudo del Vacío, lo rellena hasta el suyo).
static func tope_arrancado(spell: SpellData) -> float:
	return maxf(spell.heraldo_arranca, spell.heraldo_escudo)


# 'dano' = el golpe entero que le acaba de entrar a 'v'; 'parte' = cuanto de el (0..1) es de Vacío.
static func herir(q: Combatant, v: Combatant, dano: float, parte: float) -> void:
	if q == null or v == null or dano <= 0.0 or parte <= 0.0 or q.imbue_elemento != VACIO:
		return
	var entra: float = v.golpe_de_ahora()
	var d: float = (minf(dano, entra) if entra >= 0.0 else dano) * clampf(parte, 0.0, 1.0)
	var por_q: Dictionary = _lleva(q)
	if por_q.is_empty():
		_THerida.golpe(v, d)
		return
	var lanz: Dictionary = por_q["lanz"]
	var spell: SpellData = lanz["spell"]
	var mult: float = 1.0
	if spell.heraldo_ensana > 0.0:
		var n: int = int(por_q.get("ensana_n", -1)) + 1 if is_same(por_q.get("ensana_a"), v) else 0
		por_q["ensana_a"] = v
		por_q["ensana_n"] = n
		mult = 1.0 + minf(spell.heraldo_ensana * float(n), spell.heraldo_ensana_tope)
	var antes: float = v.herida
	_THerida.golpe(v, d, mult, mult * (HERIDA_DESPIERTO if q.heraldo_corona > DESPIERTO else 1.0))
	if spell.heraldo_arranca > 0.0 and v.herida > antes:
		_escudo(q, (v.herida - antes) * q.max_hp, q.max_hp * tope_arrancado(spell))
	lanz["grieta"] = int(lanz.get("grieta", 0)) + 1


static func tras_golpe(p, q: Combatant, v: Combatant) -> void:
	var por_q: Dictionary = _lleva(q)
	if por_q.is_empty():
		return
	var lanz: Dictionary = por_q["lanz"]
	var spell: SpellData = lanz["spell"]
	if spell.heraldo_traga > 0.0:
		_tragar(p, q, v, spell)
	if spell.heraldo_grieta > 0 and int(lanz.get("grieta", 0)) >= spell.heraldo_grieta:
		lanz["grieta"] = int(lanz["grieta"]) - spell.heraldo_grieta
		_gusano(p, lanz["lanza"] if lanz["lanza"] != null and (lanz["lanza"] as Combatant).is_alive() else q, spell)


# SE LO TRAGA: si le queda menos vida que la herida que lleva (hasta el tope), no vuelve. Ni a los jefes ni a los mutantes.
static func _tragar(p, q: Combatant, v: Combatant, spell: SpellData) -> void:
	if v == null or not v.is_alive() or v.es_jefe or v.mutante or v.invulnerable or v.herida <= 0.0:
		return
	if v.current_hp > _THerida.entera(v) * minf(v.herida, spell.heraldo_traga):
		return
	var quedaba: float = v.current_hp
	v.current_hp = 0.0
	p.pasivas_mult._apuntar_dano(v, quedaba, q)
	p.efectos._fx_golpe(q, v, 0.0, false, false, VACIO, CombatFX.Estilo.ARBOL_MANTO, PESO_TRAGA, true)
	p.efectos.verdadero.aparte(v, quedaba)   # lo que le quedaba, en su numero
	p._log_extra("%s El Vacío se traga a %s." % [Elementos.icono(VACIO), p._etq(v)])
	p.final_pelea._caidos_de_rebote.append(v)   # se remata al final de la accion, como todos los de rebote


# LA GRIETA CRECE: un gusano muerde al enemigo con mas herida.
static func _gusano(p, lanza: Combatant, spell: SpellData) -> void:
	var v: Combatant = null
	for e in p._vivos():
		if not e.no_elegible() and (v == null or e.herida > v.herida or (is_equal_approx(e.herida, v.herida) and e.current_hp < v.current_hp)):
			v = e
	if v == null or p.turno_mapa == null:
		return
	var sp: SpellData = spell.duplicate()
	sp.dano_base = SpellData.base_referencia()
	var res: Dictionary = StatsMath.resolve_spell(lanza, v, sp, VACIO, spell.heraldo_grieta_mult)
	var d: float = float(res.get("damage", 0.0))
	if d <= 0.0:
		return
	v.take_damage(d)
	p.pasivas_mult._apuntar_dano(v, d, lanza)
	p.efectos._fx_golpe(null, v, d, bool(res.get("crit", false)), false, VACIO, CombatFX.Estilo.ARBOL_GUSANO)
	p.efectos.verdadero.de_golpe(lanza, v, d, true)
	p._log_extra("%s La grieta crece: algo asoma y muerde a %s (%s)." % [Elementos.icono(VACIO), p._etq(v), p._n(d)])
	if not v.is_alive():
		p.final_pelea._caidos_de_rebote.append(v)


# EL HERALDO DESPIERTA: cada ataque suyo enciende una esquirla; con todas, los siguientes ataques van despiertos.
static func tras_ataque(p, q: Combatant) -> void:
	var por_q: Dictionary = _lleva(q)
	if por_q.is_empty():
		return
	var spell: SpellData = por_q["lanz"]["spell"]
	if spell.heraldo_esquirlas <= 0:
		return
	if q.heraldo_corona > DESPIERTO:
		q.heraldo_corona -= 1
		if q.heraldo_corona == DESPIERTO:   # se duerme: otra vez sin esquirlas y con su daño de siempre
			q.heraldo_corona = 0
			q.imbue_pct = spell.imbue_pct * spell.filo_mult
		return
	q.heraldo_corona += 1
	if q.heraldo_corona >= spell.heraldo_esquirlas:
		q.heraldo_corona = DESPIERTO + spell.heraldo_despierto
		q.imbue_pct = spell.imbue_pct * spell.filo_mult * spell.heraldo_despierto_mult
		p._log_extra("%s La corona de %s se cierra: el Heraldo despierta." % [Elementos.icono(VACIO), q.nombre])


# ESCUDO DEL VACIO: 'para' es lo que se ha comido del golpe de 'e'.
static func al_parar(p, e: Combatant, t: Combatant, para: float) -> void:
	var por_q: Dictionary = _lleva(t)
	if por_q.is_empty() or para <= 0.0 or e == null or not e.is_alive() \
			or (por_q["lanz"]["spell"] as SpellData).heraldo_escudo <= 0.0:
		return
	_THerida.golpe(e, para, 1.0, 1.0, true)
	p.efectos._fx_golpe(t, e, 0.0, false, false, VACIO, CombatFX.Estilo.ARBOL_MANTO, PESO_ESCUDO, true)


# NADIE SE QUEDA ATRAS: muere un enemigo herido y el portador con menos vida (en parte de la suya) se cura.
static func al_morir(p, e: Combatant) -> void:
	if p._espejo or e == null or e.herida <= 0.0 or not p._enemies.has(e):
		return
	var atras: float = 0.0
	for q in p._aliados_vivos():
		var por_q: Dictionary = _lleva(q)
		if not por_q.is_empty():
			atras = maxf(atras, (por_q["lanz"]["spell"] as SpellData).heraldo_atras)
	if atras <= 0.0:
		return
	var peor: Combatant = null
	for q in p._aliados_vivos():
		if q.current_hp < q.max_hp - 0.5 and (peor == null or q.current_hp / q.max_hp < peor.current_hp / peor.max_hp):
			peor = q
	if peor == null:
		return
	var antes: float = peor.current_hp
	peor.heal(peor.max_hp * minf(e.herida, atras))
	p.efectos._fx_golpe(e, peor, 0.0, false, false, VACIO, CombatFX.Estilo.ARBOL_MANTO, PESO_ATRAS, true)
	p._log_extra("%s Lo que se le quitó a %s cura a %s: %s." % [Elementos.icono(VACIO), p._etq(e), peor.nombre, p._n(peor.current_hp - antes)])


# EN LA PANTALLA DE CADA UNO (nodos_mantos.dibujar_estallido, evento ARBOL_MANTO de Vacío): 'de' = quien lo hace, 'a' = en quien.
static func dibujar(p, arena: Node2D, de: Combatant, a: Combatant, semilla: int, peso: float) -> void:
	var tm = p.turno_mapa
	if tm.cuerpo_de(a) == null:
		return
	var ritmo: float = p._fx.escala_tiempo if p._fx != null else 1.0
	var caja: Rect2 = tm.bulto_de(a)
	if absf(peso - PESO_TRAGA) < 0.1:
		_TLlamada.tragar(arena, tm.pies_de(a), caja, semilla, ritmo)
	elif absf(peso - PESO_ATRAS) < 0.1:
		var sale: Vector2 = tm.pies_de(de) if de != null and tm.cuerpo_de(de) != null else tm.pies_de(a)
		_TLlamada.devolver(arena, sale, tm.pies_de(a), caja, semilla, ritmo)
	elif absf(peso - PESO_ESCUDO) < 0.1:
		var desde: Vector2 = tm.bulto_de(de).get_center() if de != null and tm.cuerpo_de(de) != null else caja.get_center() - Vector2(20, 0)
		_TAtaque.golpe(arena, _TAtaque.Arma.CONTUNDENTE, desde, caja, semilla, 0.0, ritmo, 0.7)
