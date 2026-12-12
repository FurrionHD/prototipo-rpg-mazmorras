extends RefCounted
# ============================================================
#  nodos_umbrio.gd -- LO PROPIO DEL MANTO UMBRIO (12/12; memoria arboles-magia-manto-umbrio). El resto es el arbol de
#  los Mantos (nodos_mantos.gd), que llama aqui:
#    al_poner(p, spell, q)     ACECHO (amenaza x0,3 y Sigilo) y PACTO (q.pacto: lo usa core/combatant/ultimo_aliento.gd)
#    quitar(q)                 le devuelve su amenaza y se va el Pacto que no ha usado
#    terror(p, e, t, spell)    tras el Contragolpe: al que le pego, una carga de Miedo (con su prob)
#    empezar_turno(p, c)       turno_jugador: cuenta los turnos de sombra y, al acabar, se salva (le han curado) o cae
# ============================================================

const META_ACECHO := &"manto_acecho"   # en el portador: su amenaza_gen de antes del Acecho (para devolversela)


static func al_poner(p, spell: SpellData, q: Combatant) -> void:
	if spell.manto_acecho > 0.0:
		if not q.has_meta(META_ACECHO):
			q.set_meta(META_ACECHO, q.amenaza_gen)
		q.amenaza_gen = float(q.get_meta(META_ACECHO)) * spell.manto_acecho
		q.apply_status(StatusEffects.Id.SIGILO)
	if spell.manto_pacto > 0:
		q.pacto = spell.manto_pacto
		q.al_pactar = func(c: Combatant) -> void: _pacto(p, c)


static func quitar(q: Combatant) -> void:
	if q.has_meta(META_ACECHO):
		q.amenaza_gen = float(q.get_meta(META_ACECHO))
		q.remove_meta(META_ACECHO)
	q.pacto = 0


# TERROR: tras el contragolpe a 'e' (que le pego cuerpo a cuerpo a 't'), una carga de Miedo con su prob.
static func terror(p, e: Combatant, t: Combatant, spell: SpellData) -> void:
	if spell.manto_terror <= 0.0 or not e.is_alive() or e.es_inmune(StatusEffects.Id.MIEDO):
		return
	if randf() >= StatusEffects.prob_final(spell.manto_terror, t, e, StatusEffects.Id.MIEDO):
		return
	if e.sumar_cargas_control(StatusEffects.Id.MIEDO, 1):
		p._log_extra("🌑 %s mira a %s... y se le va el valor: ¡Miedo!" % [p._etq(e), t.nombre])
	else:
		p._log_extra("🌑 A %s le tiembla el pulso (%s)." % [p._etq(e), e.texto_barra(StatusEffects.Id.MIEDO)])


# PACTO: acaba de caer y la sombra le sostiene (ultimo_aliento ya le ha dejado en 1). El manto se gasta.
static func _pacto(p, c: Combatant) -> void:
	c.apply_status(StatusEffects.Id.PACTO)
	preload("res://scripts/ui/magia/nodos_mantos.gd")._dibujar_estallido(p, c, Elementos.Elemento.OSCURIDAD,
		preload("res://scripts/ui/magia/nodos_mantos.gd").PESO_RENACE)   # la sombra le envuelve (viaja como un golpe)
	p._log_extra("🌑 ¡%s cae... pero la sombra no le suelta! Aguanta %d turno%s: si nadie le cura, se lo lleva." % [
		c.nombre, c.en_pacto - 1, "" if c.en_pacto - 1 == 1 else "s"])
	c.imbue_usos = 1
	if c.consumir_imbue():
		p.magia.nodos_magia.filos.al_agotarse(c)
	preload("res://scripts/ui/magia/nodos_mantos.gd").quitar(c)


# Al empezar SU turno: un turno menos de sombra. El ultimo (la cuenta llega a 0) se resuelve: con mas de 1 de vida
# (le han curado), se salva; si no, cae de verdad (lo recoge turno_jugador como cualquier caida).
static func empezar_turno(p, c: Combatant) -> void:
	if c == null or c.en_pacto <= 0:
		return
	c.en_pacto -= 1
	if c.en_pacto > 0:
		return
	c.quitar_estado(StatusEffects.Id.PACTO)
	if c.current_hp > 1.0:
		p._log_extra("🌑 Le han curado a tiempo: %s rompe el pacto y se queda." % c.nombre)
		return
	p._log_extra("🌑 Nadie le ha curado: la sombra se lleva a %s." % c.nombre)
	c.current_hp = 0.0
