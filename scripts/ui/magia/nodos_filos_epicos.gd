# ============================================================
# LO DE LOS FILOS EPICOS (11/12; memoria arboles-magia-filos-epicos): FILO RADIANTE (luz, Vulnerable) y FILO UMBRIO
# (oscuridad, Ceguera). Lo comun (Filo hondo, grupo, usos, alcance...) es lo de los Filos de siempre; aqui solo lo suyo.
# Lo llama nodos_filos.gd (al ponerlo, en cada golpe y en el final).
#   FILO QUE ALUMBRA: cada golpe cura a los tuyos cerca del portador el 1 % del daño (tope: 1 % de la vida de cada uno).
#   A LA VISTA: contra Vulnerables, +10 % de luz. GOLPE EN LA OSCURIDAD: contra Cegados, +10 % del golpe como daño verdadero.
#   SIN AVISAR: Sigilo al ponerselo y cada 3 golpes.
#   AMANECER (final 4): cura a los tuyos a 120 del ultimo portador 5 % + hasta 15 % por la Magia del lanzador (formula_cura).
#   NOCHE CERRADA (final 5): una carga de Miedo a cada Cegado que golpearon.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TFormulaCura = preload("res://scripts/items/magia/formula_cura.gd")
const AMANECER_RADIO := 120.0


static func al_poner(p, spell: SpellData, q: Combatant) -> void:
	if spell.filo_sin_avisar > 0:
		q.apply_status(StatusEffects.Id.SIGILO)


# 'por_q': lo de este portador (sus golpes); 'dmg': el daño del golpe; 'd_e': su parte de elemento.
static func tras_golpe(p, spell: SpellData, q: Combatant, obj: Combatant, dmg: float, d_e: float, por_q: Dictionary) -> void:
	var tm = p.turno_mapa
	# FILO QUE ALUMBRA
	if spell.filo_alumbra > 0.0 and dmg > 0.0 and tm != null and tm.cuerpo_de(q) != null:
		for al in p._aliados_vivos():
			if tm.cuerpo_de(al) != null and tm.pies_de(al).distance_to(tm.pies_de(q)) <= spell.filo_alumbra_radio:
				al.heal(minf(dmg * spell.filo_alumbra, al.max_hp * spell.filo_alumbra))
	# A LA VISTA
	if spell.filo_a_la_vista > 0.0 and d_e > 0.0 and obj.is_alive() and obj.has_status(StatusEffects.Id.VULNERABLE):
		_dano(p, q, obj, d_e * spell.filo_a_la_vista, "☀ A la vista")
	# GOLPE EN LA OSCURIDAD
	if spell.filo_verdadero > 0.0 and dmg > 0.0 and obj.is_alive() and obj.has_status(StatusEffects.Id.CEGUERA):
		p.efectos.verdadero.aparte(obj, dmg * spell.filo_verdadero)   # (13/12) su numero, debajo del golpe
		_dano(p, q, obj, dmg * spell.filo_verdadero, "🌑 Golpe en la oscuridad (daño verdadero)")
	# SIN AVISAR
	if spell.filo_sin_avisar > 0:
		por_q["golpes"] = int(por_q.get("golpes", 0)) + 1
		if int(por_q["golpes"]) % spell.filo_sin_avisar == 0 and q.is_alive():
			q.apply_status(StatusEffects.Id.SIGILO)
			p._log_extra("🌑 %s se pierde en la sombra: Sigilo." % q.nombre)


# Los finales 4 y 5 ('lz': el lanzamiento, con quien lo lanzo, los golpeados y el ultimo portador).
static func final(p, spell: SpellData, lz: Dictionary) -> void:
	match spell.filo_final:
		4:   # AMANECER
			var desde: Combatant = lz.get("ultimo_q")
			var tm = p.turno_mapa
			if desde == null or tm == null or tm.cuerpo_de(desde) == null:
				return
			var pct: float = spell.filo_final_mult + _TFormulaCura.pct_magia(lz.get("lanza"))
			var curados: Array = []
			for al in p._aliados_vivos():
				if tm.cuerpo_de(al) != null and tm.pies_de(al).distance_to(tm.pies_de(desde)) <= AMANECER_RADIO:
					al.heal(al.max_hp * pct)
					curados.append(al.nombre)
			if not curados.is_empty():
				p._log_extra("☀ Amanecer: cura un %d %% de su vida a %s." % [roundi(pct * 100.0), ", ".join(curados)])
		5:   # NOCHE CERRADA
			for g in lz["golpeados"]:
				if (g as Combatant).is_alive() and g.has_status(StatusEffects.Id.CEGUERA):
					g.sumar_cargas_control(StatusEffects.Id.MIEDO, 1)
					p._log_extra("🌑 Noche cerrada: %s siente el miedo." % p._etq(g))


# Daño de mas sin dibujo propio (sale con el golpe que lo trae): registro y, si cae, se remata.
static func _dano(p, q: Combatant, e: Combatant, d: float, que: String) -> void:
	if d <= 0.0:
		return
	e.take_damage(d)
	p.pasivas_mult._apuntar_dano(e, d, q)
	p._log_extra("%s: +%s a %s." % [que, p._n(d), p._etq(e)])
	if not e.is_alive():
		p.muertes._morir_enemigo(e)
