# PRUEBA (12/12): EL MANTO AUREO (legendaria, luz; memoria arboles-magia-manto-aureo). El arbol de los Mantos con numeros
# de legendaria, FARO, RENACE, el ESCUDO DE LUZ y MEDIODIA en una pelea de verdad, y que lo que se ve LLEGA al jugador.
#   godot --headless --path . res://tools/prueba_arbol_aureo.tscn
extends "res://tools/arbol_magia_comun.gd"

const _M = preload("res://scripts/ui/magia/nodos_mantos.gd")
const AUREO := "res://resources/spells/manto_aureo.tres"


const _TArbol = preload("res://scripts/ui/magia/arbol_guardado.gd")


func _correr() -> void:
	_fichas(AUREO, 27)
	var base: SpellData = _montar(AUREO, [])
	_ver(is_equal_approx(base.imbue_pct, 0.25) and base.imbue_usos == 15 and base.elemento == Elementos.Elemento.LUZ
		and base.imbue_estado == StatusEffects.Id.VULNERABLE, "De base: 25 %, 15 golpes, luz y Vulnerable")
	var hondo: SpellData = _montar(AUREO, ["manto_hondo", "mas_usos"])
	_ver(is_equal_approx(hondo.filo_mult, 1.2) and hondo.imbue_pct >= 0.40 and hondo.imbue_usos == 22,
		"Manto hondo 40 %% (%.3f) x1,2 y Mas usos 22" % hondo.imbue_pct)
	var grupo: SpellData = _montar(AUREO, ["manto_para_el_grupo"])
	_ver(grupo.imbue_usos == 12 and grupo.frases.size() == 4 and grupo.coste_mana > base.coste_mana * 1.4,
		"Para el grupo: 12 golpes, 4 frases, mana x1,5 (%d -> %d)" % [base.coste_mana, grupo.coste_mana])
	for r in ["a", "b"]:
		var nv4: String = "faro" if r == "a" else "aura"
		var pre: Array = ["manto_hondo", "agarra_mejor_a", nv4] if r == "a" else ["manto_para_el_grupo", "agarra_mejor_b", nv4]
		_ver(_montar(AUREO, pre + ["escudo_de_luz_" + r]).manto_escudo >= 0.40 and _montar(AUREO, pre + ["renace_" + r]).manto_renace >= 0.25
			and _montar(AUREO, pre + ["mediodia_" + r]).filo_final == 6, "Rama %s: los TRES finales del Nv5 (escudo, renace, mediodia)" % r.to_upper())
	if not await _abrir("prueba_arbol_aureo", 2):
		_fin()
		return
	await _en_pelea()
	_fin()


func _poner(ids: Array) -> SpellData:
	var sp: SpellData = _montar(AUREO, ids)
	quien.aplicar_imbue(sp.elemento_imbuido(), sp.imbue_pct * sp.filo_mult, sp.imbue_usos, true, sp.imbue_estado, sp.imbue_prob,
		sp.imbue_intensidad, 0.0, false, sp.imbue_spd_mult)
	combat.magia.nodos_magia.filos.al_poner(sp, quien)
	return sp


func _en_pelea() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(30, 0))
	await _esperar(3)
	combat._player = quien
	e.invulnerable = false
	var guardado: Array = [e.inmune_estados.duplicate(), e.elemento]
	e.inmune_estados = []
	e.elemento = Elementos.Elemento.NINGUNO
	# ESCUDO DE LUZ: 40 % de su vida, de luz (la luz lo gasta a la mitad) y lo ve el jugador.
	_limpiar()
	quien.runa_escudo_agua = 0.0
	_poner(["manto_hondo", "agarra_mejor_a", "contragolpe", "escudo_de_luz_a"])
	var esc: float = quien.runa_escudo_agua
	_ver(absf(esc - quien.max_hp * 0.40) < 0.5 and _M.elem_escudo(quien) == Elementos.Elemento.LUZ, "Escudo de luz: 40 %% de su vida (%.1f), de luz" % esc)
	var vals: Array = combat.espejo.instantanea_red._valores([quien], true)
	_ver(int(vals[0][11][4]) == Elementos.Elemento.LUZ, "Escudo de luz: su elemento viaja al jugador")
	_ver(_M.antes_de_encajar(quien, esc, Elementos.Elemento.LUZ) < 0.01 and absf(quien.runa_escudo_agua - esc * 0.5) < 0.5,
		"Escudo de luz: la luz lo gasta a la mitad")
	quien.runa_escudo_agua = 0.0
	if quien.has_meta(_M.META_ESCUDO):
		quien.remove_meta(_M.META_ESCUDO)
	# CONTRAGOLPE de legendaria: 30 %.
	var hp_e: float = e.current_hp
	_M.al_encajar(combat, e, quien, 100.0)
	_ver(absf((hp_e - e.current_hp) - 30.0) < 0.5, "Contragolpe: el 30 %% del golpe (%.1f)" % (hp_e - e.current_hp))
	# FARO: amenaza x3 y le entra un 15 % menos; al irse, vuelve todo.
	_limpiar()
	var am0: float = quien.amenaza_gen
	_poner(["manto_hondo", "agarra_mejor_a", "faro"])
	_ver(is_equal_approx(quien.amenaza_gen, am0 * 3.0), "Faro: amenaza x3 (%.2f -> %.2f)" % [am0, quien.amenaza_gen])
	_ver(absf(_M.antes_de_encajar(quien, 100.0, Elementos.Elemento.NINGUNO) - 85.0) < 0.5, "Faro: le entra un 15 % menos")
	_poner(["manto_hondo", "agarra_mejor_a", "faro"])
	_ver(is_equal_approx(quien.amenaza_gen, am0 * 3.0), "Faro: volver a ponerlo no lo multiplica otra vez")
	_M.quitar(quien)
	_ver(is_equal_approx(quien.amenaza_gen, am0), "Faro: al irse, su amenaza de antes")
	# RENACE: cae y se levanta una vez con el 25 %; el manto se gasta; el destello viaja; la segunda vez, cae.
	_limpiar()
	_poner(["manto_hondo", "agarra_mejor_a", "faro", "renace_a"])
	combat._fx.cancelar()
	quien.take_damage(quien.current_hp + 50.0)
	_ver(quien.is_alive() and absf(quien.current_hp - quien.max_hp * 0.25) < 0.5, "Renace: se levanta con el 25 %% (%.1f)" % quien.current_hp)
	_ver(quien.imbue_usos <= 0 and not quien.has_meta(_M.META_MANTO) and is_equal_approx(quien.amenaza_gen, am0),
		"Renace: el manto se gasta (y el Faro se va)")
	var destello := false
	for ev in combat._fx._cola:
		if int(ev.get("estilo", -1)) == CombatFX.Estilo.ARBOL_MANTO and absf(float(ev.get("peso", 1.0)) - _M.PESO_RENACE) < 0.05:
			destello = true
	_ver(destello or combat._fx.ocupada(), "Renace: el destello viaja como un golpe (lo ve el jugador)")
	var vida: float = quien.max_hp
	quien.take_damage(quien.current_hp + 1.0)
	_ver(not quien.is_alive(), "Renace: solo una vez")
	quien.current_hp = vida
	# MEDIODIA: al acabarse, destello de luz: daño y Vulnerable al de cerca, y viaja.
	_limpiar()
	e.quitar_estado(StatusEffects.Id.VULNERABLE)
	_poner(["manto_para_el_grupo", "agarra_mejor_b", "aura", "mediodia_b"])
	f.tras_golpe(quien, e, {"dmg_imbue": 10.0, "damage": 50.0})
	hp_e = e.current_hp
	combat._fx.cancelar()
	f.al_agotarse(quien)
	var viaja := false
	for ev in combat._fx._cola:
		if int(ev.get("estilo", -1)) == CombatFX.Estilo.ARBOL_MANTO and int(ev.get("elem", -1)) == Elementos.Elemento.LUZ:
			viaja = true
	_ver(viaja or combat._fx.ocupada(), "Mediodia: el destello viaja como un golpe")
	_ver(e.current_hp < hp_e and e.has_status(StatusEffects.Id.VULNERABLE), "Mediodia: daño de luz y Vulnerable al de cerca (%.1f)" % (hp_e - e.current_hp))
	e.inmune_estados = guardado[0]
	e.elemento = guardado[1]
	await _a_la_siguiente()


# (12/12, el jefe: "que pase con la cantidad que le quede, no que se renueve"): lo del arbol pasa a la pelea siguiente.
func _a_la_siguiente() -> void:
	_limpiar()
	quien.runa_escudo_agua = 0.0
	var sp: SpellData = _poner(["manto_hondo", "agarra_mejor_a", "faro", "escudo_de_luz_a"])
	quien.runa_escudo_agua *= 0.5   # le han quitado la mitad del escudo
	quien.imbue_usos = 5            # y le quedan 5 golpes
	var queda: float = quien.runa_escudo_agua
	var pj := PersonajeData.new()
	Game.estados_mapa.guardar_imbue_en_ficha(quien, pj)
	var c2 := Combatant.new("otra pelea", 1, Abilities.new(), 1.0, 1.0, 1.0, 1.0)
	c2.max_hp = quien.max_hp
	var am2: float = c2.amenaza_gen
	Game.estados_mapa.restaurar_imbue_de_ficha(c2, pj)
	_TArbol.enganchar(combat, c2)
	_ver(c2.imbue_usos == 5 and c2.has_meta(_M.META_MANTO), "Siguiente pelea: sigue el Manto con los 5 golpes que le quedaban")
	_ver(absf(c2.runa_escudo_agua - queda) < 0.5 and _M.elem_escudo(c2) == Elementos.Elemento.LUZ,
		"Siguiente pelea: el escudo con LO QUE LE QUEDABA (%.1f), no lleno, y de luz" % c2.runa_escudo_agua)
	_ver(is_equal_approx(c2.amenaza_gen, am2 * 3.0), "Siguiente pelea: sigue el Faro")
	var m2: Dictionary = c2.get_meta(_M.META_MANTO)
	_ver((m2["spell"] as SpellData).manto_faro == sp.manto_faro, "Siguiente pelea: el mismo Manto con sus nodos")
	# RENACE: si ya lo gasto, no vuelve; si no, si.
	_limpiar()
	_poner(["manto_hondo", "agarra_mejor_a", "faro", "renace_a"])
	var pj2 := PersonajeData.new()
	Game.estados_mapa.guardar_imbue_en_ficha(quien, pj2)
	var c3 := Combatant.new("otra pelea", 1, Abilities.new(), 1.0, 1.0, 1.0, 1.0)
	Game.estados_mapa.restaurar_imbue_de_ficha(c3, pj2)
	_TArbol.enganchar(combat, c3)
	_ver(absf(c3.renace - 0.25) < 0.01 and c3.al_renacer.is_valid(), "Siguiente pelea: el Renace sin gastar sigue")
	quien.renace = 0.0
	var pj3 := PersonajeData.new()
	Game.estados_mapa.guardar_imbue_en_ficha(quien, pj3)
	var c4 := Combatant.new("otra pelea", 1, Abilities.new(), 1.0, 1.0, 1.0, 1.0)
	Game.estados_mapa.restaurar_imbue_de_ficha(c4, pj3)
	_TArbol.enganchar(combat, c4)
	_ver(c4.renace <= 0.0, "Siguiente pelea: el Renace ya gastado NO vuelve")
