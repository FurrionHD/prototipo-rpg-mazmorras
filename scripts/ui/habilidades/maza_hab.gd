# ============================================================
# MAZA: al golpe, tras usar, marear, derribar, animo y estampar
# (tema de combat_habilidades.gd: combat.habilidades.maza_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


var _mango_usado: Dictionary = {}   # (01/12) Mango y a otro: quien ya lo ha gastado en esta pelea


# ============================================================
#  LA MAZA (01/12): lo que hacen sus arboles en cada golpe que entra
# ============================================================
# 'principal' = el del centro (no uno de alrededor); 'ya_*' = como estaba ANTES de los estados de este golpe.
func _maza_al_golpe(ab: AbilityData, o: Combatant, i: int, principal: bool, ya_lento: bool, ya_control: bool,
		ya_aturdido: bool, dmg: float) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	var AT: int = StatusEffects.Id.ATURDIDO
	var es_escudazo: bool = ab.golpe_es_de_escudo(i)
	# EL MAREO suelto: Mareo por cargas / Mango que marea (al del centro que no ha caido), Eco del mareo (a los de alrededor),
	# Escudazo que marea (el golpe de escudo).
	var mareo: int = 0
	if principal and not o.has_status(AT):
		mareo += ab.mareo_por_golpe
	if not principal:
		mareo += ab.mareo_secundarios
	if es_escudazo:
		mareo += ab.mareo_escudazo
	if mareo > 0:
		out.append(_marear(o, mareo))
	# EL LENTO QUE ACABA DE PONER (Rompepiernas): Paso torpe y Pierna floja.
	if o.has_status(StatusEffects.Id.LENTO) and not ya_lento:
		if ab.retrasa_si_lento > 0.0 and _pantalla._gauge.has(o) and not o.plantado_por_muro() and not o.carne_plantado():
			_pantalla._gauge[o] = float(_pantalla._gauge[o]) - _pantalla.UMBRAL * ab.retrasa_si_lento
			out.append("%s tropieza" % _pantalla._etq(o))
		if ab.mareo_si_lento > 0:
			out.append(_marear(o, ab.mareo_si_lento))
	# AL QUE YA IBA LENTO: Rodilla rota (Enraizado 1) y Derribado.
	if ya_lento:
		if ab.enraiza_si_ya_lento > 0.0 and not o.es_inmune(StatusEffects.Id.ENRAIZADO) and randf() < StatusEffects.prob_final(
				ab.enraiza_si_ya_lento, p, o, StatusEffects.Id.ENRAIZADO):
			o.apply_status(StatusEffects.Id.ENRAIZADO, 1)
			out.append("%s no puede apoyar la rodilla (Enraizado)" % _pantalla._etq(o))
		if ab.derriba_si_ya_lento:
			out.append(_derribar(o))
	# AL SUELO CON EL (Aplastamiento): el escudazo al que ya estaba Aturdido o Lento.
	if ab.derriba_escudazo and es_escudazo and ya_control:
		out.append(_derribar(o))
	# PIERNA ROTA: una carga de Cojera por golpe que entra (toda la pelea).
	if ab.cojera and not o.es_inmune(StatusEffects.Id.COJERA):
		o.apply_status(StatusEffects.Id.COJERA)
		out.append("%s cojea (%d)" % [_pantalla._etq(o), o.stacks_de(StatusEffects.Id.COJERA)])
	# TEMBLOR (Golpe demoledor): a los de alrededor, Lento.
	if not principal and ab.lento_secundarios > 0.0 and not o.es_inmune(StatusEffects.Id.LENTO) and randf() < \
			StatusEffects.prob_final(ab.lento_secundarios, p, o, StatusEffects.Id.LENTO):
		o.apply_status(StatusEffects.Id.LENTO)
		out.append("%s tiembla (Lento)" % _pantalla._etq(o))
	# ROMPER LA CORAZA: el del centro, menos defensa (un Vulnerable de esta fuerza).
	if principal and ab.rompe_def > 0.0 and not o.es_inmune(StatusEffects.Id.VULNERABLE):
		o.apply_status(StatusEffects.Id.VULNERABLE, AbilityData.ROMPE_DEF_TURNOS, -1.0, 1, false, -1, 1.0 - ab.rompe_def)
		out.append("%s: coraza rota (-%d %% de Defensa física)" % [_pantalla._etq(o), roundi(ab.rompe_def * 100.0)])
	# SI ESTE GOLPE LO HA DEJADO ATURDIDO: Conmocion, Mazazo de gracia, Retumbar.
	if o.has_status(AT) and not ya_aturdido:
		_hab._aturdio_hab = true
		out.append_array(animo_por_aturdir(p))
		if ab.conmocion > 0:
			var inst = o.get_status(AT)
			if inst != null:
				inst.extras["conmocion"] = ab.conmocion
		if ab.gracia > 0.0 and dmg > 0.0 and o.is_alive():
			var extra: float = dmg * ab.gracia
			o.take_damage(extra)
			_pantalla.pasivas_mult._apuntar_dano(o, extra, p)
			out.append("mazazo de gracia (+%s)" % _pantalla._n(extra))
			if not o.is_alive():
				_pantalla.muertes._morir_enemigo(o)
		if ab.retumbar > 0.0 and principal:
			var n_r: int = 0
			for e in _pantalla._vivos():
				if e == o or not _pantalla._gauge.has(e) or e.plantado_por_muro() or e.carne_plantado():
					continue
				if _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(o)) \
						> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(e):
					continue
				_pantalla._gauge[e] = float(_pantalla._gauge[e]) - _pantalla.UMBRAL * ab.retumbar
				n_r += 1
			if n_r > 0:
				out.append("el golpe retumba (%d retrasado%s)" % [n_r, "" if n_r == 1 else "s"])
	return out.filter(func(x): return String(x) != "")


# LO QUE HACEN LOS ARBOLES DE LA MAZA AL ACABAR LA HABILIDAD (01/12). Devuelve lineas del log.
func _maza_tras_usar(ab: AbilityData, obj: Combatant) -> Array:
	var out: Array = []
	var p: Combatant = _pantalla._player
	var g: Dictionary = _pantalla._gauge
	var U: float = _pantalla.UMBRAL
	# GOLPE RAPIDO (Culatazo): vuelves a actuar antes.
	if ab.avanza_tras_usar > 0.0 and g.has(p):
		g[p] = float(g[p]) + U * ab.avanza_tras_usar
		out.append("%s recupera el paso (+%d %% de barra)" % [p.nombre, roundi(ab.avanza_tras_usar * 100.0)])
	# ABRIRLE LA GUARDIA (Culatazo): el siguiente golpe de un compañero contra el no se esquiva (StatsMath.resolve_attack).
	if ab.abre_guardia and obj != null and obj.is_alive() and _pantalla._enemies.has(obj):
		obj.set_meta(&"guardia_abierta", p)
		out.append("%s queda con la guardia abierta" % _pantalla._etq(obj))
	if _hab._aturdio_hab:
		# ¡AHORA! (Culatazo): el compañero mas lejos de su turno avanza.
		if ab.barra_al_rezagado > 0.0:
			var rez: Combatant = null
			for al in _pantalla._aliados_vivos():
				if al != p and g.has(al) and (rez == null or float(g[al]) < float(g[rez])):
					rez = al
			if rez != null:
				g[rez] = float(g[rez]) + U * ab.barra_al_rezagado
				out.append("¡Ahora, %s! (+%d %% de barra)" % [rez.nombre, roundi(ab.barra_al_rezagado * 100.0)])
		# MANGO Y A OTRO (Culatazo): su espera vuelve a 0, una vez por pelea.
		if ab.recarga_si_aturde and not _mango_usado.has(p):
			_mango_usado[p] = true
			p.ability_cooldowns[ab] = 0
			out.append("%s tiene el mango listo otra vez" % p.nombre)
	# CUBIERTO TRAS EL APLASTAMIENTO: Detras de la maza / Muro tras la maza (capa a los pegados) y Rebotar el golpe.
	if ab.bloqueo_turnos > 0:
		if ab.rebota_cubierto > 0.0:
			p.rebota_cubierto = ab.rebota_cubierto
		if ab.capa_pegados > 0.0:
			var cub: Array = []
			for al in _pantalla._aliados_vivos():
				if al == p:
					continue
				var pegado: bool = _pantalla.turno_mapa.llega(p, al)
				if pegado:
					al.fac_capa_lado = maxf(al.fac_capa_lado, ab.capa_pegados)
					if not p.fac_cubiertos.has(al):
						p.fac_cubiertos.append(al)
					cub.append(al.nombre)
			if not cub.is_empty():
				out.append("%s cubre con la maza a %s" % [p.nombre, ", ".join(cub)])
	# EL GRITO DE ALIENTO al gritar: a los tuyos del circulo (los de su Fortaleza) y a los enemigos del circulo.
	if ab.grito_cura > 0.0 or ab.grito_barra > 0.0 or ab.grito_energia > 0.0 or ab.grito_sin_miedo:
		var suyos: Array = _hab._aliados_mapa if _hab._aliados_mapa != null else _pantalla._aliados_vivos()
		for al in suyos:
			if al == null or not al.is_alive():
				continue
			if ab.grito_cura > 0.0:
				var cura: float = ab.grito_cura * al.max_hp
				if ab.grito_no_solos and al.current_hp < al.max_hp * 0.5:
					cura *= 2.0   # NO ESTAIS SOLOS
				al.heal(cura)
			if ab.grito_barra > 0.0 and g.has(al):
				g[al] = float(g[al]) + U * ab.grito_barra
			if ab.grito_energia > 0.0:
				al.regen_energy(ab.grito_energia * al.max_energy)
			if ab.grito_sin_miedo and al.has_status(StatusEffects.Id.MIEDO):
				al.quitar_estado(StatusEffects.Id.MIEDO)
				out.append("%s pierde el miedo" % al.nombre)
		var que: Array = []
		if ab.grito_cura > 0.0:
			que.append("se curan")
		if ab.grito_barra > 0.0:
			que.append("se adelantan")
		if ab.grito_energia > 0.0:
			que.append("recuperan aliento")
		if not que.is_empty():
			out.append("Los tuyos %s" % ", ".join(que))
	if ab.grito_rugido > 0.0:
		var n_r: int = 0
		for e in _pantalla._vivos():
			if not g.has(e) or e.plantado_por_muro() or e.carne_plantado():
				continue
			if _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(p)) 					> ab.forma_radio + _pantalla.turno_mapa.radio_pisa(e):
				continue
			g[e] = float(g[e]) - U * ab.grito_rugido
			n_r += 1
		if n_r > 0:
			out.append("El rugido echa atrás a %d enemigo%s" % [n_r, "" if n_r == 1 else "s"])
	# AQUI ESTOY YO (Grito): a ti te eligen mas unos turnos (combat_objetivos lo mira con aggro_extra).
	if ab.grito_aggro > 0.0:
		p.aggro_extra = ab.grito_aggro
		p.aggro_extra_turnos = AbilityData.GRITO_AGGRO_TURNOS
		out.append("%s se planta delante: le miran a él" % p.nombre)
	return out


# Mete 'n' cargas de Mareo (la barra del Aturdido) a 'o'. Devuelve lo que decir.
func _marear(o: Combatant, n: int) -> String:
	if o.es_inmune(StatusEffects.Id.ATURDIDO) or not o.is_alive():
		return ""
	if o.sumar_cargas_control(StatusEffects.Id.ATURDIDO, n):
		_hab._aturdio_hab = true
		animo_por_aturdir(_pantalla._player)
		return "%s cae mareado (Aturdido)" % _pantalla._etq(o)
	return "%s se marea (%s)" % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.ATURDIDO)]


# Lo DERRIBA (3 cargas de su barra del Derribado; los sin piernas, inmunes). Devuelve lo que decir.
func _derribar(o: Combatant) -> String:
	if o.es_inmune(StatusEffects.Id.DERRIBADO) or not o.is_alive():
		return ""
	o.apply_status(StatusEffects.Id.DERRIBADO)
	if o.ultimo_control_cargas:
		return "%s se tambalea (%s)" % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.DERRIBADO)]
	return "%s cae Derribado" % _pantalla._etq(o)


# LO QUE GOLPEA, ANIMA (Grito de aliento): un aturdido de 'p' le alarga su Fortaleza 1 turno, UNA vez en toda su duracion.
func animo_por_aturdir(p: Combatant) -> Array:
	if p == null:
		return []
	var f = p.get_status(StatusEffects.Id.FORTALEZA)
	if f == null or not bool(f.extra("grito_anima", false)) or bool(f.extra("anima_usada", false)):
		return []
	f.extras["anima_usada"] = true
	f.turns += 1
	return ["%s se anima: su Fortaleza dura 1 turno más" % p.nombre]


# A quien se le puede echar una habilidad de aliado: los vivos, sin el que la usa si es de cubrir.
# (30/11, Embestida) LO QUE PASA AL ESTAMPARLO ('choque' = TurnoMapa.choque_de_tiron): Aturdido (Contra la pared), el % de
# mas del golpe (Aplastado) y, contra otro enemigo, el choque en cadena. Devuelve lo que añadir al registro.
# (01/12, el jefe) CONTRA OTRO, ESE SE PUEDE APARTAR (su esquiva de siempre contra ti, tambien con Mano segura: lo que le
# cae encima es un cuerpo, no tu arma). Si se aparta no hay choque para NINGUNO: el empujado solo se lleva el escudazo y
# sigue el empujon entero (se le quita a 'choque' el "desplaza" que lo paraba en el otro).
func _estampar(ab: AbilityData, t: Combatant, choque: Dictionary) -> Array:
	var out: Array = []
	if choque.is_empty() or t == null or not t.is_alive():
		return out
	var p: Combatant = _pantalla._player
	var contra: Combatant = choque.get("contra")
	if contra != null and (not contra.is_alive() or StatsMath.tira_esquiva(p, contra)):
		choque.erase("desplaza")
		out.append("%s se aparta y %s pasa de largo" % [_pantalla._etq(contra), _pantalla._etq(t)])
		return out
	out.append("%s se estampa contra %s" % [_pantalla._etq(t), _pantalla._etq(contra) if contra != null else "la pared"])
	if ab.pared_aturde > 0.0 and randf() < StatusEffects.prob_final(ab.pared_aturde, p, t, StatusEffects.Id.ATURDIDO):
		t.apply_status(StatusEffects.Id.ATURDIDO)
		out.append(("%s se marea (%s)" % [_pantalla._etq(t), t.texto_barra(StatusEffects.Id.ATURDIDO)]) if t.ultimo_control_cargas
			else "%s queda Aturdido" % _pantalla._etq(t))
	# (02/12) CONTRA LA PARED (Onda expansiva): el estampon le cuesta una parte del golpe y le marea.
	if ab.pared_extra > 0.0 and t.is_alive():
		var dp: float = _hab.efectos_hab.dano_de_habilidad_contra(p, ab, t, true) * ab.pared_extra
		if dp > 0.0:
			t.take_damage(dp)
			_pantalla.pasivas_mult._apuntar_dano(t, dp, p)
			out.append("contra la pared (+%s)" % _pantalla._n(dp))   # (si cae, se remata al final con los demas: es de los tocados)
	if ab.pared_mareo > 0 and t.is_alive():
		out.append(_marear(t, ab.pared_mareo))
	# (03/12, arco) CLAVADO A LA PARED: contra la pared (no contra otro), la flecha lo deja clavado.
	if contra == null and ab.pared_enraiza > 0 and t.is_alive() and not t.es_inmune(StatusEffects.Id.ENRAIZADO):
		t.apply_status(StatusEffects.Id.ENRAIZADO, ab.pared_enraiza)
		out.append("%s queda clavado a la pared (Enraizado)" % _pantalla._etq(t))
	# (03/12, ballesta) BOLA DE BOLERA: contra otro, una parte del golpe a los dos, y el otro sale empujado.
	if contra != null and ab.bola_bolera > 0.0:
		for b in [t, contra]:
			var bo: Combatant = b
			var db: float = _hab.efectos_hab.dano_de_habilidad_contra(p, ab, bo, true) * ab.bola_bolera
			if not bo.is_alive() or db <= 0.0:
				continue
			bo.take_damage(db)
			_pantalla.pasivas_mult._apuntar_dano(bo, db, p)
			out.append("%s: bola de bolera (+%s)" % [_pantalla._etq(bo), _pantalla._n(db)])
		if contra.is_alive():
			_hab.tiro._empujar(contra, p, AbilityData.BOLERA_EMPUJE, t)
			var dsb: String = _pantalla.control_golpe.desplazado(contra, -AbilityData.BOLERA_EMPUJE, p)
			if dsb != "":
				out.append(dsb.trim_suffix("."))
		elif ab.choque_cadena <= 0.0:
			_pantalla.final_pelea._caidos_de_rebote.append(contra)
	if ab.aplastado > 0.0:
		var d: float = _hab.efectos_hab.dano_de_habilidad_contra(p, ab, t, true) * ab.aplastado   # el escudazo ya le ha entrado
		if d > 0.0:
			t.take_damage(d)
			_pantalla.pasivas_mult._apuntar_dano(t, d, p)
			out.append("aplastado (+%s)" % _pantalla._n(d))
	if contra != null and ab.choque_cadena > 0.0 and contra.is_alive():
		var d2: float = _hab.efectos_hab.dano_de_habilidad_contra(p, ab, contra, true) * ab.choque_cadena   # la esquiva ya se ha tirado arriba
		if d2 > 0.0:
			contra.take_damage(d2)
			_pantalla.pasivas_mult._apuntar_dano(contra, d2, p)
			out.append("%s se lleva el choque (%s)" % [_pantalla._etq(contra), _pantalla._n(d2)])
		for a in ab.efectos:
			if a != null and int(a.estado) == StatusEffects.Id.ATURDIDO and contra.is_alive() \
					and randf() < StatusEffects.prob_final(ab.prob_de_efecto(a), p, contra, StatusEffects.Id.ATURDIDO):
				contra.apply_status(StatusEffects.Id.ATURDIDO)
				out.append(("%s se marea (%s)" % [_pantalla._etq(contra), contra.texto_barra(StatusEffects.Id.ATURDIDO)])
					if contra.ultimo_control_cargas else "%s queda Aturdido" % _pantalla._etq(contra))
		if not contra.is_alive():
			_pantalla.final_pelea._caidos_de_rebote.append(contra)   # (02/12) se remata al final: antes, si era de los tocados, caia dos veces
	return out
