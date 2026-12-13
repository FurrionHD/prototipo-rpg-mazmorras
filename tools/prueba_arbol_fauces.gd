# PRUEBA (13/12): EL ARBOL DE FAUCES DEL VACIO en una pelea de verdad (sala propia; memoria arboles-magia-eclipse).
# La ficha (un mordisco de Vacio, los comunes del Nv5), Devorar, Bestia entera, Arrastrar, Rugido, Vacío que roe (Roído baja la
# Defensa magica, y Vulnerable tambien), Lo que se traga, Engendros (7 mordiscos repartidos), Manada, Olfato, Hambre y el suelo
# que se queda (Las grietas no se cierran), y que Roído y el suelo LLEGAN al jugador. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_fauces.tscn
extends "res://tools/arbol_magia_comun.gd"

const FAUCES := "res://resources/spells/eclipse.tres"
const ROIDO := StatusEffects.Id.ROIDO
const A := ["devorar"]
const B := ["engendros"]


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(FAUCES, ids)
	sp.efectos = []
	return sp


func _sanos() -> void:
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp


# Lo que les quita el hechizo a todos (en el mismo orden que enes).
func _quita(sp: SpellData, punto: Vector2) -> Array:
	_limpiar()
	_sanos()
	seed(91)
	var hp: Array = enes.map(func(e): return (e as Combatant).current_hp)
	await _soltar(sp, punto, enes)
	var out: Array = []
	for k in enes.size():
		out.append(float(hp[k]) - (enes[k] as Combatant).current_hp)
	return out


static func _suma(a: Array) -> float:
	var s: float = 0.0
	for x in a:
		s += float(x)
	return s


func _correr() -> void:
	_fichas(FAUCES, 27)
	# --- LA FICHA ---
	var base: SpellData = load(FAUCES)
	_ver(base.elemento == Elementos.Elemento.VACIO and base.golpes() == 1 and base.elemento_mix.is_empty(), "Ficha: UN mordisco de Vacío")
	_ver(base.nombre == "Fauces del Vacío" and base.frases.size() == 4, "Ficha: su nombre y sus 4 frases")
	_ver(_montar(FAUCES, A).devorar == 2, "Devorar: hasta 2 estados")
	var en: SpellData = _montar(FAUCES, B)
	_ver(en.engendros == 7 and absf(en.dano_base / base.dano_base - 1.44) < 0.01, "Engendros: 7 mordiscos y x1,2 (x1,44 con el escalado del Nv2)")
	var a5: Array = ["devorar", "arrastrar_al_agujero", "bestia_entera"]
	_ver(is_equal_approx(_montar(FAUCES, a5 + ["mas_alcance_a"]).forma_rango, 283.0), "Mas alcance: 9 casillas")
	_ver(is_equal_approx(_montar(FAUCES, a5 + ["circulo_mas_grande_a"]).forma_radio, base.forma_radio + 17.5), "Circulo mas grande: +0,5 casillas")

	if not await _abrir("prueba_arbol_fauces", 3):
		_fin()
		return
	var desde: Vector2 = centro + Vector2(-200, 0)
	var punto: Vector2 = desde + Vector2(180, 0)
	_colocar(quien, desde)
	_colocar(enes[0], punto + Vector2(-50, 0))
	_colocar(enes[1], punto + Vector2(50, 10))
	_colocar(enes[2], punto + Vector2(0, 60))
	for e in enes:   # que aguanten: se mide el daño
		(e as Combatant).max_hp = 1000000.0
		(e as Combatant).inmune_estados = []
	_sanos()
	await _esperar(3)
	var o: Combatant = enes[0]
	_ver(is_equal_approx(Elementos.mult_recibido(Elementos.Elemento.VACIO, o), 1.0), "Vacío: nadie lo resiste")

	# --- EL MORDISCO ---
	var sin: Array = await _quita(_quieta([]), punto)
	_ver(sin.all(func(x): return float(x) > 0.0), "El mordisco: a los 3 de dentro (%s)" % str(sin))

	# --- DEVORAR ---
	_limpiar()
	_sanos()
	o.apply_status(StatusEffects.Id.FORTALEZA)
	o.apply_status(StatusEffects.Id.PRESTEZA)
	seed(91)
	var hp0: float = o.current_hp
	await _soltar(_quieta(A), punto, enes)
	var dev: float = hp0 - o.current_hp
	_ver(not o.has_status(StatusEffects.Id.FORTALEZA) and not o.has_status(StatusEffects.Id.PRESTEZA), "Devorar: la grieta se traga sus estados buenos")
	_ver(dev > float(sin[0]) * 1.2, "Devorar: el mordisco pega mas al que se los ha tragado (%.0f -> %.0f)" % [sin[0], dev])

	# --- BESTIA ENTERA ---
	var bes: Array = await _quita(_quieta(["devorar", "arrastrar_al_agujero", "bestia_entera"]), punto)
	_ver(float(bes[0]) > float(sin[0]) * 1.02, "Bestia entera: ignora Defensa mágica y parte verdadera (%.0f -> %.0f)" % [sin[0], bes[0]])

	# --- ARRASTRAR, RUGIDO, VACIO QUE ROE ---
	await _quita(_quieta(["devorar", "arrastrar_al_agujero"]), punto)
	_ver(o.cargas_control(StatusEffects.Id.DERRIBADO) >= 2 or o.has_status(StatusEffects.Id.DERRIBADO), "Arrastrar: 2 cargas de Derribado")
	var rug: SpellData = _quieta(["devorar", "lo_que_se_traga", "rugido_del_vacio"])
	rug.rugido_prob = 1.0
	await _quita(rug, punto)
	_ver(o.has_status(StatusEffects.Id.MIEDO), "Rugido: 3 cargas de Miedo (a uno normal, el Miedo de golpe)")
	var roe: SpellData = _quieta(["devorar", "lo_que_se_traga", "rugido_del_vacio", "vacio_que_roe_a"])
	roe.roe_prob = 1.0
	roe.rugido_cargas = 0
	_limpiar()
	var md: float = o.mdef_value()
	await _quita(roe, punto)
	_ver(o.has_status(ROIDO) and absf(o.mdef_value() / maxf(md, 0.001) - 0.8) < 0.01, "Vacío que roe: Roído, Defensa mágica -20 %")
	_ver(combat.espejo.instantanea_red._estados_red(o).any(func(x): return int(x[0]) == ROIDO), "Roído: viaja a los jugadores en la instantanea")
	_limpiar()
	o.apply_status(StatusEffects.Id.VULNERABLE)
	_ver(absf(o.mdef_value() / maxf(md, 0.001) - 0.8) < 0.01, "Vulnerable: baja tambien la Defensa mágica")
	_limpiar()

	# --- LO QUE SE TRAGA, ALIMENTA ---
	var tra: SpellData = _quieta(["devorar", "lo_que_se_traga"])
	_limpiar()
	_sanos()
	for e in enes:
		(e as Combatant).current_hp = 1.0
	quien.current_mp = 0.0
	await _soltar(tra, punto, enes)
	var gastado: float = float(combat.magia._coste_efectivo(tra))
	_ver(absf(quien.current_mp - gastado * 0.30) < 0.6, "Lo que se traga: 3 muertos, un 30 %% del maná gastado (%.1f de %.1f)" % [quien.current_mp, gastado])
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp
	_sanos()

	# --- ENGENDROS ---
	_limpiar()
	_sanos()
	seed(91)
	var hp_e: Array = enes.map(func(e): return (e as Combatant).current_hp)
	var por_uno: Array = await _soltar(_quieta(B), punto, enes)
	var eng: Array = []
	for k in enes.size():
		eng.append(float(hp_e[k]) - (enes[k] as Combatant).current_hp)
	var n_golpes: int = int(_suma(por_uno))
	_ver(n_golpes == 7, "Engendros: 7 mordiscos repartidos (%d)" % n_golpes)
	var rel: float = _suma(eng) / maxf(_suma(sin), 1.0)
	_ver(absf(rel - 1.44) < 0.25, "Engendros: entre todos, lo de la bestia x1,44 (x%.2f)" % rel)
	var man: Array = await _quita(_quieta(["engendros", "hambre", "manada"]), punto)
	_ver(_suma(man) > _suma(eng) * 1.04, "Manada: mas al que ya han mordido (%.0f -> %.0f)" % [_suma(eng), _suma(man)])
	_limpiar()
	_sanos()
	o.current_hp = o.max_hp * 0.5
	var ol: Array = await _soltar(_quieta(["engendros", "olfato"]), punto, enes)
	_ver(int(ol[0]) == 7, "Olfato: todos al de menos vida (%s)" % str(ol))

	# --- LAS GRIETAS NO SE CIERRAN (el suelo, y su huella en la red) ---
	t._charcos.clear()
	t.huellas_red._huellas_red.clear()
	await _quita(_quieta(["engendros", "hambre", "las_grietas_no_se_cierran"]), punto)
	var zonas: Array = t._charcos.values().filter(func(z): return String(z.get("grande", "")) == "suelo_magia")
	_ver(zonas.size() == 1 and int(zonas[0]["turnos"]) == 2, "Las grietas no se cierran: el suelo se queda 2 turnos")
	_ver(not t.huellas_red._huellas_red.is_empty(), "Las grietas no se cierran: viaja a los jugadores")
	var hp1: float = o.current_hp
	combat.magia.nodos_magia.poco.suelo.turno_enemigo(o)
	_ver(hp1 - o.current_hp > 0.0, "Las grietas no se cierran: al empezar su turno dentro, le salta un gusano (%.0f)" % (hp1 - o.current_hp))
	_fin()
