# ============================================================
# LO QUE HACEN LOS NODOS DE LOS MANTOS (11/12; memoria arboles-magia-mantos; campos en campos_epicas.gd). El arbol es COMUN a
# los tres (brasas, centellas, marea) y va sobre lo de los Filos (nodos_filos.gd: el grupo, los usos, la Chispa que salta,
# la Corriente y el FINAL una vez por lanzamiento). Aqui solo lo que es de los Mantos. Lo llaman con una linea:
#   al_poner()          nodos_filos.al_poner: el ESCUDO DEL ELEMENTO y lo que el portador lleva encima (META_MANTO)
#   antes_de_encajar()  combat_enemigos, antes del take_damage del golpe enemigo: la PIEL DEL ELEMENTO y el escudo, que se
#                       gasta a la mitad con su elemento
#   al_encajar()        combat_enemigos, tras el golpe: el CONTRAGOLPE y el estado al que rompe el escudo
#   turno_enemigo()     charcos.turno_enemigo: el AURA a los pegados
#   final()             nodos_filos._soltar: ESTALLA AL ACABARSE (filo_final 6)
#   quitar()            nodos_filos.al_agotarse: se va lo suyo
# (12/12) MANTO AUREO (legendaria): FARO (amenaza x3 y recibe menos) y RENACE (Combatant.renace: se levanta una vez).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TEstalla = preload("res://scripts/fx/manto_estalla.gd")
const _Umbrio = preload("res://scripts/ui/magia/nodos_umbrio.gd")
const _Heraldo = preload("res://scripts/ui/magia/nodos_heraldo.gd")   # (13/12) Heraldo del Vacío
const META_MANTO := &"manto_magia"   # en el portador: {spell, elem, estado, contra_hecho}
const META_ESCUDO := &"escudo_manto"   # en el portador: el elemento de su escudo (y el estado que pone al que lo rompe)
const META_TENIA := &"escudo_tenia"    # el escudo que tenia al entrarle el golpe
const META_HOGUERA := &"manto_hoguera"   # (La hoguera no arde) en Combatant.apply_status: si le intentan quemar, Hoguera
const PIEL_CONTRA_IMBUIDO := 0.8   # lo que ya resiste un imbuido de su elemento (Elementos.INTENSIDAD_IMBUIDO: x0,8)
const ESTALLA_RADIO := 60.0
const FARO_AMENAZA := 3.0
const META_FARO := &"manto_faro"     # en el portador: su amenaza_gen de antes del Faro (para devolversela)
const PESO_RENACE := 0.5             # el evento ARBOL_MANTO con este peso es el destello de Renace (1 = el estallido)


static func es_manto(spell: SpellData) -> bool:
	return spell != null and spell.imbue_tipo == 2


static func al_poner(p, spell: SpellData, q: Combatant) -> void:
	if not es_manto(spell) or q == null:
		return
	var elem: int = spell.elemento_imbuido()
	q.set_meta(META_MANTO, {"spell": spell, "elem": elem, "estado": spell.imbue_estado})
	if spell.manto_hoguera:
		q.set_meta(META_HOGUERA, true)
	# FARO: genera mas amenaza (los enemigos le prefieren) mientras lo lleva.
	if spell.manto_faro > 0.0:
		if not q.has_meta(META_FARO):
			q.set_meta(META_FARO, q.amenaza_gen)
		q.amenaza_gen = float(q.get_meta(META_FARO)) * FARO_AMENAZA
	# RENACE: si cae, se levanta una vez (Combatant.take_damage) y el manto se gasta.
	if spell.manto_renace > 0.0:
		q.renace = spell.manto_renace
		q.al_renacer = func(c: Combatant) -> void: _renacio(p, c)
	_Umbrio.al_poner(p, spell, q)   # (12/12) Acecho y Pacto
	_Heraldo.al_poner(p, spell, q)
	# ESCUDO DEL ELEMENTO: la capa de escudo de siempre (la del agua de la Marea), marcada con su elemento.
	if spell.manto_escudo > 0.0 and q.runa_escudo_agua < q.max_hp * spell.manto_escudo:
		q.runa_escudo_agua = q.max_hp * spell.manto_escudo
		q.runa_escudo_max = q.runa_escudo_agua
		q.escudo_luz = false
		q.runa_agua_rota = false
		q.set_meta(META_ESCUDO, {"elem": elem, "estado": spell.imbue_estado})
		marcar_escudo(q, elem, true)
		p._log_extra("%s Escudo de %s para %s: %s." % [Elementos.icono(elem), Elementos.nombre(elem), q.nombre,
			p._n(q.runa_escudo_agua)])


static func quitar(q: Combatant) -> void:
	if q == null:
		return
	for m in [META_MANTO, META_HOGUERA]:
		if q.has_meta(m):
			q.remove_meta(m)
	if q.has_meta(META_FARO):
		q.amenaza_gen = float(q.get_meta(META_FARO))
		q.remove_meta(META_FARO)
	q.renace = 0.0
	_Umbrio.quitar(q)
	_Heraldo.quitar(q)


# RENACE: acaba de levantarse (Combatant.take_damage ya le ha puesto la vida). El destello y el manto se gasta.
static func _renacio(p, c: Combatant) -> void:
	p._log_extra("☀ ¡%s cae... y RENACE con %s de vida! El manto se gasta." % [c.nombre, p._n(c.current_hp)])
	_dibujar_estallido(p, c, Elementos.Elemento.LUZ, PESO_RENACE)
	c.imbue_usos = 1
	if c.consumir_imbue():
		p.magia.nodos_magia.filos.al_agotarse(c)
	quitar(c)


static func _manto(q: Combatant) -> Dictionary:
	return q.get_meta(META_MANTO) if q != null and q.has_meta(META_MANTO) and q.imbue_usos > 0 else {}


# Antes de que le entre el golpe de un enemigo (elem: el del golpe). Devuelve lo que le entra.
static func antes_de_encajar(t: Combatant, dmg: float, elem: int) -> float:
	if t == null or dmg <= 0.0:
		return dmg
	var m: Dictionary = _manto(t)
	if t.runa_escudo_agua > 0.0:
		t.set_meta(META_TENIA, t.runa_escudo_agua)   # (13/12) para saber lo que para (Escudo del Vacío)
	# FARO: le entra menos.
	if not m.is_empty() and (m["spell"] as SpellData).manto_faro > 0.0:
		dmg *= 1.0 - (m["spell"] as SpellData).manto_faro
	# PIEL DEL ELEMENTO: su elemento casi no le entra (de lo que ya resistia el imbuido a esto).
	if not m.is_empty() and elem == int(m["elem"]) and (m["spell"] as SpellData).manto_piel > 0.0:
		dmg *= (m["spell"] as SpellData).manto_piel / PIEL_CONTRA_IMBUIDO
	# ESCUDO DEL ELEMENTO: el daño de su elemento lo gasta a la MITAD (lo que queda lo come el escudo de siempre).
	if t.runa_escudo_agua > 0.0 and elem >= 0 and elem == elem_escudo(t):
		var come: float = minf(t.runa_escudo_agua * 2.0, dmg)
		t.runa_escudo_agua -= come * 0.5
		dmg -= come
		if t.runa_escudo_agua <= 0.001:
			t.runa_escudo_agua = 0.0
			t.set_meta(&"escudo_manto_roto", true)
	return dmg


# Tras encajar el golpe de 'e' (dmg: lo que le ha entrado).
static func al_encajar(p, e: Combatant, t: Combatant, dmg: float) -> void:
	if e == null or t == null:
		return
	if t.has_meta(META_TENIA):
		var para: float = float(t.get_meta(META_TENIA)) - t.runa_escudo_agua
		t.remove_meta(META_TENIA)
		_Heraldo.al_parar(p, e, t, para)
	# Se rompe el ESCUDO DEL ELEMENTO: al que lo rompe, su estado.
	var roto: bool = t.has_meta(&"escudo_manto_roto") or (t.has_meta(META_ESCUDO) and t.runa_escudo_agua <= 0.0)
	if roto and t.has_meta(META_ESCUDO):
		var es: Dictionary = t.get_meta(META_ESCUDO)
		t.remove_meta(META_ESCUDO)
		if t.has_meta(&"escudo_manto_roto"):
			t.remove_meta(&"escudo_manto_roto")
		if e.is_alive() and int(es["estado"]) >= 0:
			e.apply_status(int(es["estado"]))
		if int(es["estado"]) >= 0:
			p._log_extra("%s Revienta el escudo de %s: %s se lleva %s." % [Elementos.icono(int(es["elem"])), t.nombre,
				p._etq(e), String(StatusEffects.def(int(es["estado"])).get("nombre", "?"))])
	# CONTRAGOLPE: al que le pega cuerpo a cuerpo (una vez por accion enemiga).
	var m: Dictionary = _manto(t)
	if m.is_empty() or dmg <= 0.0 or not e.is_alive():
		return
	var spell: SpellData = m["spell"]
	if spell.manto_contra <= 0.0 or p.turno_mapa == null:
		return
	if p.turno_mapa.hueco_entre(e, t) > p.pasivas_mult.HUECO_CUERPO_A_CUERPO:
		return
	var accion: int = Engine.get_process_frames()
	if int(m.get("contra_frame", -1)) == accion:
		return
	m["contra_frame"] = accion
	_golpe(p, t, e, dmg * spell.manto_contra, int(m["elem"]), spell, "el contragolpe")
	if e.is_alive() and int(m["estado"]) >= 0:
		e.apply_status(int(m["estado"]))
	_Umbrio.terror(p, e, t, spell)   # (12/12) y, con el Terror, una carga de Miedo


# AL EMPEZAR EL TURNO DE UN ENEMIGO: el AURA de cada portador al que esta pegado.
static func turno_enemigo(p, e: Combatant) -> void:
	if e == null or not e.is_alive() or p.turno_mapa == null:
		return
	var tm = p.turno_mapa
	for q in p._aliados_vivos():
		var m: Dictionary = _manto(q)
		if m.is_empty():
			continue
		var spell: SpellData = m["spell"]
		if spell.manto_aura <= 0.0 or tm.cuerpo_de(q) == null or tm.cuerpo_de(e) == null:
			continue
		if tm.hueco_entre(e, q) > spell.manto_aura_radio:
			continue
		var elem: int = int(m["elem"])
		var d: float = StatsMath.damage(spell.manto_aura * q.atk(), e.mdef_value())
		_golpe(p, q, e, d, elem, spell, "el aura")
		if not e.is_alive():
			return
		match elem:
			Elementos.Elemento.FUEGO:   # brasas: quema
				e.apply_status(StatusEffects.Id.QUEMADURA)
			Elementos.Elemento.AGUA:   # marea: moja
				e.apply_status(StatusEffects.Id.MOJADO)
			Elementos.Elemento.RAYO:   # centellas: salta al de al lado
				var otro: Combatant = tm.hechizos_mapa.siguiente_en_cadena(e, [e], 75.0)
				if otro != null:
					_golpe(p, q, otro, d * 0.5, elem, spell, "la chispa del aura")


# ESTALLA AL ACABARSE (filo_final 6): revienta alrededor del ultimo portador, a cada enemigo a ESTALLA_RADIO.
static func final(p, spell: SpellData, st: Dictionary) -> void:
	var q: Combatant = st["ultimo_q"]
	if q == null or p.turno_mapa == null or p.turno_mapa.cuerpo_de(q) == null:
		return
	var elem: int = int(st["elem"])
	var d0: float = spell.filo_final_mult * q.atk()
	p._log_extra("%s ¡El manto de %s estalla!" % [Elementos.icono(elem), q.nombre])
	_dibujar_estallido(p, q, elem)
	for e in p._vivos():
		if p.turno_mapa.cuerpo_de(e) == null or p.turno_mapa.hueco_entre(e, q) > ESTALLA_RADIO:
			continue
		_golpe(p, q, e, StatsMath.damage(d0, e.def_value()), elem, spell, "el estallido")
		if e.is_alive() and spell.imbue_estado >= 0:
			e.apply_status(spell.imbue_estado)
		if e.is_alive() and elem == Elementos.Elemento.AGUA:   # marea: la ola empuja
			p.turno_mapa.tirones.pedir_tiron(e, q, -30.0)


# (11/12, el jefe: "1 en todos") anillo de fuego / descarga / ola, desde sus pies hasta ESTALLA_RADIO. (12/12) VIAJA COMO UN
# GOLPE (Estilo.ARBOL_MANTO, su elemento en "elem"): lo pinta cada pantalla en pasivas_vista (dibujar_estallido), no la sala.
static func _dibujar_estallido(p, q: Combatant, elem: int, peso: float = 1.0) -> void:
	p.efectos._fx_golpe(q, q, 0.0, false, false, elem, CombatFX.Estilo.ARBOL_MANTO, peso, true)
	if p._fx != null and not p._fx.ocupada() and not p._fx._cola.is_empty():   # (fuera de un golpe: que salga ya)
		p._fx.arrancar_cola()
		p.espejo.impactos_red._soltar_impactos_red()


# En la pantalla del jugador (pasivas_vista), al llegarle el evento: a cada enemigo vivo de su radio, desde sus pies.
static func dibujar_estallido(p, arena: Node2D, q: Combatant, elem: int, semilla: int, peso: float = 1.0, de: Combatant = null) -> void:
	if elem == Elementos.Elemento.VACIO:   # (13/12) lo del Heraldo: el peso dice cual
		_Heraldo.dibujar(p, arena, de, q, semilla, peso)
		return
	var pies: Vector2 = p.turno_mapa.pies_de(q)
	var objetivos: Array = []
	var renace: bool = absf(peso - PESO_RENACE) < 0.05   # Renace: el destello sin ir a nadie
	for e in ([] if renace else (p._enemies if p._aliados.has(q) else p._aliados)):
		if (e as Combatant).is_alive() and p.turno_mapa.cuerpo_de(e) != null and p.turno_mapa.hueco_entre(e, q) <= ESTALLA_RADIO:
			objetivos.append(p.turno_mapa.pies_de(e) - pies)
	var fx = _TEstalla.crear(arena, pies, elem, 1, objetivos, semilla)
	if renace and elem == Elementos.Elemento.LUZ:
		fx.levitar(p.turno_mapa.cuerpo_de(q))   # se eleva un poco y se posa suave (el Pacto, OSCURIDAD, no)


# EL ELEMENTO DE CADA ESCUDO (11/12, el jefe: "si es elemental lo es siempre"): TODO escudo es de un elemento, se ve
# como el y el daño de ese elemento lo gasta a la MITAD. Quien pone un escudo llama a marcar_escudo; el de un Manto
# ademas lleva META_ESCUDO (el estado al que lo rompe). Agua: set Marea y Filo de agua; luz: Escudo de luz; rayo: Jaula.
const META_ELEM := &"escudo_elem"


static func marcar_escudo(c: Object, elem: int, de_manto: bool = false) -> void:
	if c == null:
		return
	c.set_meta(META_ELEM, elem)
	if not de_manto and c.has_meta(META_ESCUDO):   # el escudo nuevo tapa al del Manto: ya no pone su estado
		c.remove_meta(META_ESCUDO)


static func elem_escudo(t: Object) -> int:
	if t == null or float(t.get("runa_escudo_agua")) <= 0.0:
		return -1
	if t.has_meta(META_ESCUDO):
		return int(t.get_meta(META_ESCUDO)["elem"])
	if t.has_meta(META_ELEM):
		return int(t.get_meta(META_ELEM))
	if bool(t.get("escudo_luz")):
		return Elementos.Elemento.LUZ
	if t.escudo_es_jaula():
		return Elementos.Elemento.RAYO
	return Elementos.Elemento.AGUA


static func _golpe(p, q: Combatant, e: Combatant, d: float, elem: int, spell: SpellData, que: String) -> void:
	if e == null or not e.is_alive() or d <= 0.0:
		return
	preload("res://scripts/core/combatant/alma.gd").elem(e, elem)   # (14/12) la barra de almas
	e.take_damage(d)
	p.pasivas_mult._apuntar_dano(e, d, q)
	p.efectos._fx_golpe(q, e, d, false, false, elem, p.efectos._estilo_hechizo(spell, elem, false, true), 1.0, true)
	p._log_extra("%s %s: %s a %s." % [Elementos.icono(elem), que, p._n(d), p._etq(e)])
	if not e.is_alive():
		p.muertes._morir_enemigo(e)
