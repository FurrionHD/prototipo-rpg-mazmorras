# PRUEBA (13/12): EL ARBOL DE LA TORMENTA en una pelea de verdad (sala propia; memoria arboles-magia-tormenta). La ficha y las TRES
# puertas, el VENDAVAL (a la mitad: Viento a cada uno, extiende lo que llevan, los junta con SU golpe y no con la primera gota),
# EL AGUA NO SE VA, TRUENO QUE ATURDE, RAYO MAYOR (al que mas golpes) y la SUPERCELULA (la nube se queda, se mueve hacia los
# enemigos, descarga la mitad, se va a la tercera). Y que TODO LLEGA AL JUGADOR: el vendaval, el rayo mayor y la nube (con su
# sitio nuevo). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_tormenta.tscn
extends "res://tools/arbol_magia_comun.gd"

const TOR := "res://resources/spells/tormenta.tres"
const MOJADO := StatusEffects.Id.MOJADO
const ATURDIDO := StatusEffects.Id.ATURDIDO
const _TFx = preload("res://scripts/fx/magia_mayor/tormenta_arbol.gd")


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(TOR, ids)
	sp.efectos = []   # sin tiradas
	return sp


func _sanos() -> void:
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp


func _rayos(filtro: Callable) -> Array:
	return combat._fx._cola.filter(func(ev): return int(ev["estilo"]) == CombatFX.Estilo.TORMENTA_RAYO and filtro.call(ev))


func _viento(ev) -> bool:
	return int(ev["elem"]) == Elementos.Elemento.VIENTO


func _mayor(ev) -> bool:
	return _TFx.es_mayor(float(ev["peso"]))


func _correr() -> void:
	_fichas(TOR, 26)
	# --- LA FICHA Y LAS TRES PUERTAS ---
	var base: SpellData = load(TOR)
	var puertas: Array = base.arbol.filter(func(n): return int(n.nivel_min) == 2 and not String(n.id).begins_with("linea_"))
	_ver(puertas.size() == 3 and puertas.all(func(n): return (n.excluye as Array).size() == 2), "Tres puertas, y cada una excluye a las otras dos")
	var ojo: SpellData = _montar(TOR, ["ojo_de_la_tormenta", "diluvio"])
	_ver(is_equal_approx(ojo.forma_radio, 70.0) and ojo.hits == 28 and ojo.longitud() == 3, "Ojo + Diluvio: 2 casillas, 28 golpes, 3 frases")
	var per: SpellData = _montar(TOR, ["tormenta_perfecta", "cielo_entero"])
	_ver(per.hits == 26 and is_equal_approx(per.forma_radio, 160.0) and per.longitud() == 4, "Perfecta + Cielo entero: 26 golpes, 5 casillas, 4 frases")
	var sup: SpellData = _montar(TOR, ["supercelula", "cielo_entero"])
	_ver(sup.hits == 13 and sup.supercelula == 3, "Supercelula + Cielo entero: 13 golpes cada vez")
	_ver(is_equal_approx(_montar(TOR, ["supercelula", "mas_truenos_b"]).peso_elemento(Elementos.Elemento.RAYO), 0.5), "Mas truenos: la mitad, rayos")

	if not await _abrir("prueba_arbol_tormenta", 4):
		_fin()
		return
	var tor = combat.magia.nodos_magia.tormenta
	var desde: Vector2 = centro + Vector2(-150, 0)
	var punto: Vector2 = desde + Vector2(150, 0)
	_colocar(quien, desde)
	for e in enes:
		(e as Combatant).max_hp = 10000000.0
		(e as Combatant).inmune_estados = []
		(e as Combatant).elemento = Elementos.Elemento.NINGUNO
	_sanos()
	var corro: Array = [Vector2(70, 0), Vector2(-60, 20), Vector2(0, -70), Vector2(10, 75)]
	for k in 4:
		_colocar(enes[k], punto + corro[k])
	await _esperar(3)

	# --- TORMENTA PERFECTA ---
	var tp: SpellData = _quieta(["tormenta_perfecta"])
	enes[0].apply_status(MOJADO)
	tp.elemento_mix = {Elementos.Elemento.AGUA: 1.0}   # (que ningun rayo gaste el Mojado antes)
	await _soltar(tp, punto, enes)
	var v: Array = _rayos(_viento)
	_ver(v.size() == 4, "Vendaval: un golpe de Viento a cada uno de los de dentro (%d)" % v.size())
	_ver(combat._fx._cola.filter(func(ev): return int(ev["elem"]) == Elementos.Elemento.AGUA).size() == 20, "Vendaval: y los 20 golpes de siempre")
	_ver(enes.all(func(e): return e.has_status(MOJADO)), "Vendaval: extiende el Mojado a los que junta")
	var tirones: Array = t._tirones.filter(func(tr): return tr.has("saltar"))
	_ver(tirones.size() == 4, "Vendaval: arrastra a los 4 hacia el centro (%d)" % tirones.size())
	var antes0: float = t.pies_de(enes[0]).distance_to(punto)
	combat._fx.arrancar_cola()
	var t_viento: float = float(v[0]["t"])
	var despues_v: Array = combat._fx._cola.filter(func(ev): return float(ev["t"]) > t_viento)
	_ver(not despues_v.is_empty() and despues_v.all(func(ev): return float(ev["t"]) >= t_viento + _TFx.PAUSA_VENDAVAL), "Vendaval: la lluvia se para un momento")
	var pronto: bool = await _esperar_a(func() -> bool: return t.pies_de(enes[0]).distance_to(punto) < antes0 - 2.0 or float(combat._fx._t) >= t_viento, 20.0)
	_ver(pronto and t.pies_de(enes[0]).distance_to(punto) > antes0 - 8.0, "Vendaval: no se mueven con las gotas de antes")
	var juntos: bool = await _esperar_a(func() -> bool: return enes.all(func(e): return t.pies_de(e).distance_to(punto) < 22.0), 20.0)
	_ver(juntos, "Vendaval: acaban juntos en el centro (%s)" % str(enes.map(func(e): return roundi(t.pies_de(e).distance_to(punto)))))
	combat._fx.cancelar()
	t._tirones.clear()

	# --- EL AGUA NO SE VA y TRUENO QUE ATURDE ---
	for caso in [["", false], ["el_agua_no_se_va_a", true]]:
		_limpiar()
		_sanos()
		var sp: SpellData = _quieta(["ojo_de_la_tormenta", "mas_truenos_a"] + ([caso[0]] if caso[0] != "" else []))
		sp.elemento_mix = {Elementos.Elemento.RAYO: 1.0}
		for e in enes:
			e.apply_status(MOJADO)
		await _soltar(sp, punto, enes)
		_ver(enes.all(func(e): return e.has_status(MOJADO) == caso[1]), "El Mojado tras los rayos, %s: %s" % ["con El agua no se va" if caso[1] else "sin el nodo",
			"sigue" if caso[1] else "gastado"])
	_limpiar()
	var atu: SpellData = _quieta(["ojo_de_la_tormenta", "mas_truenos_a", "trueno_que_aturde_a"])
	atu.elemento_mix = {Elementos.Elemento.RAYO: 1.0}
	atu.hits = 1
	atu.forma_salpicon = 1.0
	for e in enes:
		e.apply_status(MOJADO)
	await _soltar(atu, punto, enes)
	_ver(enes.any(func(e): return e.cargas_control(ATURDIDO) == 1), "Trueno que aturde: 1 carga al que le cae el rayo mojado (%s)" % str(enes.map(func(e): return e.cargas_control(ATURDIDO))))

	# --- RAYO MAYOR ---
	_limpiar()
	_sanos()
	var may: SpellData = _quieta(["ojo_de_la_tormenta", "mas_truenos_a", "el_agua_no_se_va_a", "rayo_mayor_a"])
	var golpes: Array = await _soltar(may, punto, enes)
	var m: Array = _rayos(_mayor)
	var quien_cae: int = enes.find_custom(func(e): return m.size() == 1 and is_same(combat._bloque_de(e), m[0]["bv"]))
	_ver(m.size() == 1 and quien_cae >= 0 and int(golpes[quien_cae]) == int(golpes.max()), "Rayo mayor: uno, al que mas golpes ha recibido (%s, a %d)" % [str(golpes), quien_cae])
	var otros: Array = combat._fx._cola.filter(func(ev): return not is_same(ev, m[0])) if not m.is_empty() else []
	_ver(not m.is_empty() and otros.all(func(ev): return float(ev["dmg"]) < float(m[0]["dmg"])), "Rayo mayor: pega mas que ninguno")
	combat._fx.cancelar()

	# --- SUPERCELULA ---
	_limpiar()
	_sanos()
	for k in 4:
		_colocar(enes[k], punto + Vector2(150, 0) + corro[k] * 0.3)   # a un lado: la nube los pilla a medias y se mueve hacia ellos
	_colocar(enes[0], punto + Vector2(40, 0))
	await _esperar(2)
	var red: bool = Net.activo
	Net.activo = true
	var ir = combat.espejo.impactos_red
	ir._impactos_red = PackedInt32Array()
	var sc: SpellData = _quieta(["supercelula", "cielo_entero", "el_agua_no_se_va_b", "rayo_mayor_b"])
	sc.forma_radio = 110.0
	await _soltar(sc, punto, enes)
	_ver(tor._nubes.has(quien), "Supercelula: la nube se queda")
	_ver(_rayos(_mayor).is_empty(), "Supercelula: el Rayo mayor espera a la ultima descarga")
	var clave: String = String(tor._nubes[quien]["clave"])
	var vis = t.charcos_vista._charco_vis.get(clave)
	_ver(vis != null and is_instance_valid(vis) and vis._mm.modo == MagiaMayor.Modo.NUBE_QUEDA, "Supercelula: la nube tiene su dibujo")
	var cod: int = t.huellas_red._cod(quien) * t.charcos.CLASES_HUELLA + int(t._charcos[clave]["clase"])
	_ver(t.huellas_red._huellas_red.has(cod), "Supercelula: la nube viaja a los jugadores")
	var hp: Array = enes.map(func(e): return e.current_hp)
	combat._fx.cancelar()
	ir._impactos_red = PackedInt32Array()
	tor.empieza_turno(quien)
	var p2: Vector2 = tor._nubes[quien]["punto"]
	_ver(p2.distance_to(punto) > 20.0 and p2.distance_to(punto) <= 64.5 and p2.x > punto.x, "Supercelula: se mueve hacia donde hay mas (%d px)" % roundi(p2.distance_to(punto)))
	_ver(Vector2(t.huellas_red._huellas_red[cod][3], t.huellas_red._huellas_red[cod][4]).distance_to(p2) < 1.0 and vis == t.charcos_vista._charco_vis.get(clave) and vis._hasta.distance_to(p2) < 1.0,
		"Supercelula: y en las pantallas se ve moverse (la misma nube, a su sitio nuevo)")
	_ver(range(4).any(func(k): return enes[k].current_hp < hp[k]) and combat._fx.ocupada(), "Supercelula: vuelve a descargar al empezar el turno, y la cola arranca")
	_ver(is_equal_approx(float(combat._fx._suelo.get("forma").apertura) if combat._fx._suelo.has("forma") else 1.0, 1.0), "Supercelula: la nube ya estaba (no sube de la mano)")
	combat._fx.cancelar()
	t._charcos[clave]["turnos"] = int(t._charcos[clave]["turnos"]) - 2   # (lo que gasta en sus turnos: no se va antes de hora)
	_ver(t._charcos.has(clave), "Supercelula: sigue en el cielo")
	tor.empieza_turno(quien)
	_ver(not tor._nubes.has(quien) and not t._charcos.has(clave) and not t.huellas_red._huellas_red.has(cod), "Supercelula: tras la tercera descarga se va (tambien de las pantallas)")
	_ver(_rayos(_mayor).size() == 1, "Supercelula: en la ultima, el Rayo mayor (%d)" % _rayos(_mayor).size())
	combat._fx.cancelar()
	# Sin nadie debajo, se queda igual y va a por ellos.
	for e in enes:
		_colocar(e, punto + Vector2(260, 0))
	await _esperar(2)
	await _soltar(sc, desde + Vector2(0, -100), enes)
	_ver(tor._nubes.has(quien), "Supercelula: aunque caiga sin nadie debajo, se queda")
	tor._quitar(quien)
	Net.activo = red
	_fin()
