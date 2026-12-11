# PRUEBA (11/12): LOS MANTOS (brasas, centellas, marea; memoria arboles-magia-mantos). El arbol comun, su base y lo que
# hacen sus nodos en una pelea de verdad (scripts/ui/magia/nodos_mantos.gd).
#   godot --headless --path . res://tools/prueba_arbol_mantos.tscn
extends "res://tools/arbol_magia_comun.gd"

const _M = preload("res://scripts/ui/magia/nodos_mantos.gd")
const MANTOS := ["manto_brasas", "manto_centellas", "manto_marea"]


func _ruta(k: String) -> String:
	return "res://resources/spells/%s.tres" % k


func _correr() -> void:
	for k in MANTOS:
		_fichas(_ruta(k), 25)
		var base: SpellData = _montar(_ruta(k), [])
		_ver(is_equal_approx(base.imbue_pct, 0.15) and base.imbue_usos == 10 and base.imbue_tipo == 2,
			"%s: de base, 15 %% y 10 golpes, en el cuerpo" % base.nombre)
		var hondo: SpellData = _montar(_ruta(k), ["manto_hondo"])
		_ver(is_equal_approx(hondo.filo_mult, 1.2) and hondo.imbue_pct >= 0.25, "%s: Manto hondo, 25 %% (%.3f) x1,2" % [base.nombre, hondo.imbue_pct])
		var grupo: SpellData = _montar(_ruta(k), ["manto_para_el_grupo"])
		_ver(grupo.imbue_usos == 8 and grupo.frases.size() == base.frases.size() + 1 and is_equal_approx(grupo.filo_grupo, 60.0),
			"%s: para el grupo, 8 golpes, a 60 y su frase (%s)" % [base.nombre, grupo.frases[-1]])
		_ver(grupo.coste_mana > base.coste_mana * 1.4, "%s: para el grupo, mana x1,5 (%d -> %d)" % [base.nombre, base.coste_mana, grupo.coste_mana])
	var c: SpellData = _montar(_ruta("manto_centellas"), ["manto_para_el_grupo", "velocidad", "salto_de_chispa"])
	_ver(is_equal_approx(c.imbue_spd_mult, 1.2) and c.filo_chispa > 0.0, "Centellas: Velocidad +20 %% y Salto de chispa")
	var b: SpellData = _montar(_ruta("manto_brasas"), ["manto_para_el_grupo", "velocidad", "la_hoguera_no_arde"])
	_ver(is_equal_approx(b.imbue_spd_mult, 1.1) and b.manto_hoguera, "Brasas: Velocidad +10 %% y La hoguera no arde")
	_ver(_montar(_ruta("manto_marea"), ["manto_para_el_grupo", "agarra_mejor_b", "resaca"]).filo_corriente > 0.0, "Marea: Resaca")
	if not await _abrir("prueba_arbol_mantos", 2):
		_fin()
		return
	await _en_pelea()
	_fin()


func _poner(k: String, ids: Array, q: Combatant = null) -> SpellData:
	var sp: SpellData = _montar(_ruta(k), ids)
	var p: Combatant = q if q != null else quien
	p.aplicar_imbue(sp.elemento_imbuido(), sp.imbue_pct * sp.filo_mult, sp.imbue_usos, true, sp.imbue_estado, sp.imbue_prob,
		sp.imbue_intensidad, 0.0, false, sp.imbue_spd_mult)
	combat.magia.nodos_magia.filos.al_poner(sp, p)
	return sp


func _en_pelea() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(30, 0))   # pegado
	await _esperar(3)
	combat._player = quien
	e.invulnerable = false
	# ESCUDO DEL ELEMENTO: 30 % de su vida; su elemento lo gasta a la mitad; al que lo rompe, su estado.
	_limpiar()
	quien.runa_escudo_agua = 0.0
	_poner("manto_brasas", ["manto_hondo", "agarra_mejor_a", "contragolpe", "escudo_del_elemento_a"])
	var esc: float = quien.runa_escudo_agua
	_ver(absf(esc - quien.max_hp * 0.30) < 0.5, "Escudo del elemento: 30 %% de su vida (%.1f)" % esc)
	# (12/12) LO VE EL JUGADOR: el elemento del escudo va en la instantanea, y en su pantalla sale de ahi (burbuja y barra).
	var vals: Array = combat.espejo.instantanea_red._valores([quien], true)
	_ver(int(vals[0][11][4]) == Elementos.Elemento.FUEGO, "Escudo: su elemento viaja en la instantanea (%s)" % str(vals[0][11]))
	var copia := Combatant.new("espejo", 1, Abilities.new(), 1.0, 0.0, 0.0, 0.0)   # como montaje_espejo
	combat.espejo.volcado_red._volcar([copia], vals)
	_ver(_M.elem_escudo(copia) == Elementos.Elemento.FUEGO and copia.runa_escudo_agua > 0.0, "Escudo: en la pantalla del jugador es de fuego")
	var entra: float = _M.antes_de_encajar(quien, esc, Elementos.Elemento.FUEGO)
	_ver(entra < 0.01 and absf(quien.runa_escudo_agua - esc * 0.5) < 0.5, "Escudo: el fuego lo gasta a la mitad (queda %.1f)" % quien.runa_escudo_agua)
	_ver(absf(_M.antes_de_encajar(quien, 50.0, Elementos.Elemento.AGUA) - 50.0) < 0.01, "Escudo: lo de otro elemento no lo toca antes (lo come el escudo de siempre)")
	var e_q: Array = _sin_inmunidad(e)
	e.quitar_estado(StatusEffects.Id.QUEMADURA)
	entra = _M.antes_de_encajar(quien, quien.runa_escudo_agua * 2.0 + 10.0, Elementos.Elemento.FUEGO)
	_ver(absf(entra - 10.0) < 0.5 and quien.runa_escudo_agua <= 0.0, "Escudo: roto, pasa lo que sobra (%.1f)" % entra)
	_M.al_encajar(combat, e, quien, 0.0)
	_ver(e.has_status(StatusEffects.Id.QUEMADURA) and not quien.has_meta(_M.META_ESCUDO), "Escudo roto: al que lo rompe, Quemadura")
	# (11/12) "si es elemental lo es siempre": los escudos de antes tambien tienen su elemento.
	quien.runa_escudo_agua = 40.0   # el del set Marea (o el del Filo de agua)
	_M.marcar_escudo(quien, Elementos.Elemento.AGUA)
	_ver(_M.elem_escudo(quien) == Elementos.Elemento.AGUA and _M.antes_de_encajar(quien, 20.0, Elementos.Elemento.AGUA) < 0.01
		and absf(quien.runa_escudo_agua - 30.0) < 0.5, "Escudo de agua (set Marea): el agua lo gasta a la mitad (queda %.1f)" % quien.runa_escudo_agua)
	_M.marcar_escudo(quien, Elementos.Elemento.RAYO)   # la Jaula de Faraday
	_ver(absf(_M.antes_de_encajar(quien, 10.0, Elementos.Elemento.AGUA) - 10.0) < 0.01 and _M.elem_escudo(quien) == Elementos.Elemento.RAYO,
		"Jaula: es de rayo, el agua no la gasta a la mitad")
	quien.remove_meta(_M.META_ELEM)
	quien.runa_escudo_agua = 0.0
	# CONTRAGOLPE: al de cerca, el 20 % del golpe y una carga; una vez por accion.
	e.quitar_estado(StatusEffects.Id.QUEMADURA)
	var hp_e: float = e.current_hp
	_M.al_encajar(combat, e, quien, 100.0)
	_ver(hp_e - e.current_hp > 0.0 and absf((hp_e - e.current_hp) - 20.0) < 0.5, "Contragolpe: el 20 %% del golpe (%.1f)" % (hp_e - e.current_hp))
	hp_e = e.current_hp
	_M.al_encajar(combat, e, quien, 100.0)
	_ver(is_equal_approx(hp_e, e.current_hp), "Contragolpe: una vez por accion enemiga")
	# AURA: al empezar su turno, el pegado se lleva un 10 % del Ataque y se moja (marea).
	_limpiar()
	_poner("manto_marea", ["manto_hondo", "agarra_mejor_a", "aura"])
	e.quitar_estado(StatusEffects.Id.MOJADO)
	hp_e = e.current_hp
	_M.turno_enemigo(combat, e)
	_ver(e.current_hp < hp_e and e.has_status(StatusEffects.Id.MOJADO), "Aura (marea): daño y Mojado al pegado (%.1f)" % (hp_e - e.current_hp))
	_colocar(e, desde + Vector2(200, 0))
	await _esperar(2)
	hp_e = e.current_hp
	_M.turno_enemigo(combat, e)
	_ver(is_equal_approx(hp_e, e.current_hp), "Aura: lejos, nada")
	_colocar(e, desde + Vector2(30, 0))
	await _esperar(2)
	# PIEL DEL ELEMENTO: su elemento entra al 25 % (en vez del 80 % del imbuido).
	_limpiar()
	_poner("manto_centellas", ["manto_para_el_grupo", "agarra_mejor_b", "piel_del_elemento"])
	quien.runa_escudo_agua = 0.0
	_ver(absf(_M.antes_de_encajar(quien, 80.0, Elementos.Elemento.RAYO) - 25.0) < 0.5, "Piel del elemento: el rayo, 80 -> 25")
	_ver(absf(_M.antes_de_encajar(quien, 80.0, Elementos.Elemento.FUEGO) - 80.0) < 0.01, "Piel del elemento: lo demas, igual")
	# LA HOGUERA NO ARDE: le intentan quemar y gana Hoguera.
	_limpiar()
	_poner("manto_brasas", ["manto_para_el_grupo", "agarra_mejor_b", "la_hoguera_no_arde"])
	quien.apply_status(StatusEffects.Id.QUEMADURA)
	_ver(not quien.has_status(StatusEffects.Id.QUEMADURA) and quien.has_status(StatusEffects.Id.HOGUERA), "La hoguera no arde: no se quema y gana Hoguera")
	quien.quitar_estado(StatusEffects.Id.HOGUERA)
	# ESTALLA AL ACABARSE: al acabarse, a cada enemigo a 60, daño y su estado; una vez.
	_limpiar()
	e.quitar_estado(StatusEffects.Id.QUEMADURA)
	_poner("manto_brasas", ["manto_hondo", "agarra_mejor_a", "contragolpe", "estalla_al_acabarse_a"])
	f.tras_golpe(quien, e, {"dmg_imbue": 10.0, "damage": 50.0})
	hp_e = e.current_hp
	combat._fx.cancelar()
	f.al_agotarse(quien)
	var viaja := false
	for ev in combat._fx._cola:
		if int(ev.get("estilo", -1)) == CombatFX.Estilo.ARBOL_MANTO and int(ev.get("elem", -1)) == Elementos.Elemento.FUEGO:
			viaja = true
	_ver(viaja, "Estalla al acabarse: el dibujo viaja como un golpe (lo ve el jugador)")
	_ver(e.current_hp < hp_e and e.has_status(StatusEffects.Id.QUEMADURA), "Estalla al acabarse: daño y Quemadura al de cerca (%.1f)" % (hp_e - e.current_hp))
	_ver(not quien.has_meta(_M.META_MANTO), "Al acabarse se va lo del manto")
	_devolver_inmunidad(e, e_q)


func _sin_inmunidad(e: Combatant) -> Array:
	var guardado: Array = [e.inmune_estados.duplicate(), e.elemento]
	e.inmune_estados = []
	e.elemento = Elementos.Elemento.NINGUNO
	return guardado


func _devolver_inmunidad(e: Combatant, g: Array) -> void:
	e.inmune_estados = g[0]
	e.elemento = g[1]
