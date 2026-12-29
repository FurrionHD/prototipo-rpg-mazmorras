# ============================================================
# ESTADOS, CONTRAGOLPE Y CONCENTRACION: aplicar estado, backfire, concentrar y frases
# (tema de combat_magia.gd: combat.magia.estado_magia; llega a el por _mag)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Aplica (o no) los estados del hechizo. Al ENEMIGO = con PROBABILIDAD (el enemigo puede
# resistir). A UNO MISMO (buff) = siempre.
#   elem_golpe >= 0 -> solo se tiran los efectos de ESE elemento (los que piden otro se
#                      saltan). Es lo que hace que la Tormenta moje con el agua y electrice
#                      con el rayo. < 0 = sin filtro (hechizos de buff/debuff, sin golpes).
#   verboso    -> false en multi-golpe: 20 tiradas fallidas serian 20 lineas de log. Los
#                 fallos se ven igual en la consola; en el log solo se anuncia lo que ENTRA.
#   anunciados -> estados ya nombrados en el log (no repetir "recibe Mojado" en cada golpe).
#   silencioso -> no toca el log NADA (ni inmunidades ni resistencias: van a la consola). Lo
#                 usa el multi-objetivo, donde el log lo escribe _log_hechizo de una sentada.
#   aplicados  -> se rellena con los estados que ENTRAN, para que el llamador los pliegue.
func _aplicar_estado_hechizo(spell: SpellData, objetivo_ataque: Combatant = null,
		elem_golpe: int = -1, verboso: bool = true, anunciados: Dictionary = {},
		silencioso: bool = false, aplicados: Array = [], golpe: float = -1.0) -> void:
	var enemigo: Combatant = objetivo_ataque if objetivo_ataque != null else _pantalla._objetivo()
	for a in spell.efectos:
		if a.estado < 0:
			continue
		# Filtro por elemento del golpe: elemento_req -1 = en todos los golpes.
		if elem_golpe >= 0 and int(a.elemento_req) >= 0 and int(a.elemento_req) != elem_golpe:
			continue
		var al_enemigo: bool = a.en_objetivo
		# Los buffs (en_objetivo = false) van al ALIADO ELEGIDO, que por defecto es el que lanza:
		# Fortaleza se la puedes echar al tanque, no solo a ti. Y con a_todo_el_grupo, a TODOS —
		# esta rama lo ignoraba, que es el mismo agujero que tenian las habilidades: las dos tienen
		# que contestar igual o un hechizo de grupo escrito mañana solo buffearia a uno.
		var destinos_h: Array = []
		if al_enemigo:
			destinos_h.append(enemigo)
		elif a.a_todo_el_grupo:
			for al_h in _pantalla._aliados_vivos():
				destinos_h.append(al_h)
		else:
			destinos_h.append(_pantalla._cast_aliado)
		var objetivo: Combatant = destinos_h[0]
		var nom: String = str(StatusEffects.def(a.estado).get("nombre", "?"))
		var nom_barra: String = ""   # (01/12) "Mareo 3/5" si el control solo ha llenado parte de la barra
		# Inmunidad elemental: si el objetivo no puede recibir el estado, avisar y no tirar.
		if objetivo.es_inmune(a.estado):   # incluye la inmunidad derivada de su AFINIDAD elemental
			if not anunciados.has(a.estado):
				anunciados[a.estado] = true
				if not silencioso:
					_pantalla._set_log("… %s es inmune a %s." % [_pantalla._etq(objetivo), nom])
				print("[estado] %s es INMUNE a %s" % [objetivo.nombre, nom])
			if al_enemigo:
				_pantalla.control_golpe.aviso_inmune(objetivo, _mag._lanza())
			continue
		if al_enemigo:
			# Mi eficacia contra su resistencia, por la puerta comun. Lo del ATURDIDO ya va dentro:
			# el x1.5 por estar ELECTRIZADO y el x0.6 de la afinidad Rayo entran como resistencia de
			# familia (ver Combatant._resist_control_extra), no como un carril aparte.
			var p: float = StatusEffects.prob_final(_mag.nodos_magia.efecto_prob(spell, a), _mag._lanza(), objetivo, a.estado)
			if randf() >= p:
				if verboso and not silencioso:   # en multi-golpe callamos los fallos: serian 20 lineas de ruido
					_pantalla._set_log("… pero %s se libra de %s (tenía un %s %% de probabilidad)." % [_pantalla._etq(objetivo), nom,
						_pantalla._n(roundf(p * 100.0))])
				print("[estado] %s RESISTE %s del hechizo (prob %.0f%%)" % [objetivo.nombre, nom, p * 100.0])
				continue
		for d_h in destinos_h:
			if d_h == null or not d_h.is_alive():
				continue
			# EL FUEGO (06/10) arde un % del daño de ESTE golpe (ver StatusEffects.QUEMADURA_FRACCION).
			# (10/10) del golpe REAL que le acaba de entrar al que lo encaja (d_h); si no, el de sobre el papel
			var mag_real_h: float = StatusEffects.magnitud_del_golpe(int(a.estado), d_h, float(a.fraccion_golpe)) \
				if a.magnitud < 0.0 else -1.0
			var mag_h: float = a.magnitud if a.magnitud >= 0.0 \
				else (mag_real_h if mag_real_h >= 0.0 else StatusEffects.magnitud_por_golpe(int(a.estado), _mag._lanza().atk(), golpe))
			# DOS MENTES: un aturdir que pilla un area le da a las dos cabezas.
			d_h.aturdir_en_area = spell.forma >= 0 and not spell.forma_solo_primero
			var mv: Array = preload("res://scripts/core/estados/veneno_jugador.gd").mag_y_nivel(a.estado, _mag._lanza(), d_h, _mag._lanza().runa_mag(a.estado, mag_h, d_h))   # (25/12) de tu basico
			d_h.apply_status(a.estado, _mag._lanza().runa_turnos(a.estado, a.turns), mv[0], 1, false, a.cap, 0.0, 1.0, -1, mv[1])
			print("[estado] %s recibe %s del hechizo %s (prob %.0f%%)" % [
				_pantalla._etq(d_h), nom, spell.nombre, spell.efecto_prob(a) * 100.0])
			if d_h.ultimo_control_cargas:   # (01/12) solo ha llenado parte de su barra
				nom_barra = d_h.texto_barra(int(a.estado))
		if not aplicados.has(int(a.estado)):
			aplicados.append(int(a.estado))
		if not anunciados.has(a.estado) and not silencioso:
			anunciados[a.estado] = true
			var a_quien: String = "todo el grupo" if destinos_h.size() > 1 else _pantalla._etq(objetivo)
			_pantalla._set_log("✨ %s: %s recibe %s." % [spell.nombre, a_quien, nom_barra if nom_barra != "" else nom])


# Fallar una frase: el conjuro se descontrola. Daño propio (mayor cuanto mas avanzado ibas), el
# conjuro se interrumpe y AQUI se cobra el mana: el hechizo ya no se paga por adelantado (ver
# _elegir_hechizo), pero equivocarse de frase sigue costandolo. Es lo unico que se pierde por tu
# mano; que te lo tiren o que se acabe la pelea recitando ya no cobra nada.
# 'elegida' y 'correcta': la frase que se dijo y la que tocaba. Van al registro ANTES del descontrol para
# que se sepa por que ha fallado (lo pidio el usuario: sin eso solo veias el golpe).
func _backfire(elegida: String = "", correcta: String = "") -> void:
	var spell := _pantalla._cast_spell
	if elegida != "":
		_pantalla._set_log("🗣️ %s recita «%s»… pero era «%s»." % [_pantalla._player.nombre, elegida, correcta])
	# (12/11) EL SET CONCENTRACION: fallar una frase lo pierde todo.
	desconcentrar(_pantalla._player)
	var mana_perdido: float = minf(_mag._coste_efectivo(spell), _pantalla._player.current_mp)
	_pantalla._player.spend_mana(_mag._coste_efectivo(spell))
	# Por TU VIDA MAXIMA, no por el daño del hechizo: asi fallar duele lo mismo el primer dia que
	# con 500 de vida (ver StatsMath.backfire_damage). Y puede tumbarte: el KO se resuelve abajo.
	var dmg := StatsMath.backfire_damage(spell, _pantalla._cast_index, spell.longitud(), _pantalla._player.max_hp)
	_pantalla._player.take_damage(dmg)
	print("[magia] BACKFIRE %s | frase %d/%d | dano propio:%.2f" % [
		spell.nombre, _pantalla._cast_index + 1, spell.longitud(), dmg])
	_pantalla._set_log("💥 %s recita mal el hechizo y se descontrola: recibe %s de daño y pierde %s de maná. Lo pierde."
		% [_pantalla._player.nombre, _pantalla._n(dmg), _pantalla._n(mana_perdido)])
	_log_frases(_pantalla._player, "«%s» ✗ (era «%s»)" % [elegida, correcta] if elegida != "" else "")
	_pantalla._player.regen_energy(_pantalla.acciones.ATTACK_ENERGY_REGEN)   # aun fallando, es un turno sin gasto de energia (KAN-57)
	_pantalla.turno_mapa.circulos_magicos.circulo_acaba(_pantalla._player, false)   # el circulo se agrieta y se rompe
	_limpiar_casteo()
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	if not _pantalla._player.is_alive():
		_pantalla.altas._caer_aliado(_pantalla._player)   # el conjuro descontrolado puede tumbar al que lo recitaba
		if _pantalla.altas.derrota():
			_pantalla.final_pelea._end(false)
			return
	_pantalla._state = _pantalla.State.ADVANCING


# EL SET CONCENTRACION (12/11, la Polilla insomne; Runas, efecto "concentracion"): cada frase bien recitada le pone al
# portador una carga de Id.CONCENTRACION (cada una, +runa_concentracion_por de daño magico: mult_override) hasta su tope;
# fallar una se las quita todas. Duran la pelea (el estado es "de_la_pelea"): pasan de un hechizo al siguiente.
func concentrar(c: Combatant) -> void:
	if c == null or c.runa_concentracion_por <= 0.0 or c.runa_concentracion_max <= 0:
		return
	c.apply_status(StatusEffects.Id.CONCENTRACION, 999, -1.0, 1, true, c.runa_concentracion_max,
		1.0 + c.runa_concentracion_por)


func desconcentrar(c: Combatant) -> void:
	if c == null or not c.has_status(StatusEffects.Id.CONCENTRACION):
		return
	c.quitar_estado(StatusEffects.Id.CONCENTRACION)
	_pantalla._log_extra("%s pierde la Concentración." % c.nombre)


# (06/11) LAS FRASES DEL CONJURO EN CURSO de cada uno (las que ha dicho bien): van a la ficha del registro cuando se
# lanza, se pierde por un fallo o se lo cortan (CombatPantalla.interrumpir) o acaba la pelea (_end).
var _dichas: Dictionary = {}   # Combatant -> Array de frases


func frases_txt(c: Combatant, fallo: String = "") -> String:
	var partes: Array = []
	for f in _dichas.get(c, []):
		partes.append("«%s» ✓" % f)
	if fallo != "":
		partes.append(fallo)
	return " · ".join(partes)


func _log_frases(c: Combatant, fallo: String = "") -> void:
	var t: String = frases_txt(c, fallo)
	if t != "":
		_pantalla._log_extra("🗣️ Frases: " + t)


func olvidar_frases(c: Combatant) -> void:
	_dichas.erase(c)


func _limpiar_casteo() -> void:
	_dichas.erase(_pantalla._player)
	_pantalla._cast_spell = null
	_pantalla._cast_index = 0
