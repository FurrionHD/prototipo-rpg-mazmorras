# PRUEBA (13/12): LO QUE SE VE DE FAUCES DEL VACIO LLEGA AL JUGADOR Y VA CON SUS GOLPES. La pelea la lleva la sala, que no pinta: se
# mira leyendo lo que viaja (conjuros en curso, paquete de golpes) como lo lee su pantalla.
#   1) el recitado: las grietas nacen y crecen con cada frase; si se lo cortan se van; las mismas en la otra pantalla;
#   2) el lanzamiento coge esas grietas; la bestia o los engendros, cada mordisco en su sitio y a la vez que su golpe;
#   3) el Hambre: un gusanito detras de los mordiscos; 4) las grietas que se quedan, se quedan y se cierran; y la que muerde, con numero.
#   godot --headless --path . res://tools/prueba_fauces_pantalla.tscn
extends "res://tools/arbol_magia_comun.gd"

const FAUCES := "res://resources/spells/eclipse.tres"
const G = preload("res://scripts/fx/magia_mayor/eclipse_grietas.gd")
const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
var _ir
var punto: Vector2


func _abismo(menos: Array = []) -> Node:
	for n in t._arena().get_children():
		if n.get_script() == Ab and not menos.has(n) and not n.is_queued_for_deletion():
			return n
	return null


func _vivas(brs: Array) -> int:
	return G._vivas(brs).size()


# Recita 'sp' entero (frase a frase) y lo lanza. Devuelve el paquete, sin que aqui se pinte nada.
func _lanza(sp: SpellData) -> PackedInt32Array:
	combat._fx.cancelar()
	_ir._impactos_red = PackedInt32Array()
	_ir._ult_tanda_red = -1
	combat._player = quien
	combat._casteos[quien] = {"spell": sp, "idx": sp.longitud(), "punto": punto}
	combat.magia._resolver_hechizo(sp, enes[0])
	combat._casteos.erase(quien)
	var pak: PackedInt32Array = _ir._impactos_red.duplicate()
	_ir._impactos_red = PackedInt32Array()
	combat._fx.cancelar()
	return pak


# La otra pantalla: lo lee, arranca la cola y sale el dibujo. Devuelve [dibujo, golpes que se ven].
func _otra_pantalla(pak: PackedInt32Array) -> Array:
	var antes: Array = t._arena().get_children()
	combat._espejo = true
	_ir._aplicar_impactos_ya(pak)
	combat._espejo = false
	return [_abismo(antes), combat._fx._cola.filter(func(ev): return not bool(ev["solo_dibujo"]))]


func _sanos(vida: float) -> void:
	_limpiar()
	for e in enes:
		(e as Combatant).herida = 0.0
		(e as Combatant).max_hp = vida
		(e as Combatant).current_hp = vida


# Cada golpe que se ve, ¿cae cuando muerde su gusano? (la mayor diferencia, en segundos)
func _desfase(dib: Node, golpes: Array) -> float:
	var t0: float = float(golpes[0]["t"]) - Ab.t_golpe(dib_forma)
	var peor: float = 0.0
	for k in mini(golpes.size(), dib._gusanos.size()):
		var w: Dictionary = dib._gusanos[k] if dib.engendros else dib._gusanos[0]
		peor = maxf(peor, absf(float(golpes[k]["t"]) - t0 - float(w["t0"]) - float(w["vuelo"])))
	return peor

var dib_forma


func _correr() -> void:
	if not await _abrir("prueba_fauces_pantalla", 4):
		_fin()
		return
	_ir = combat.espejo.impactos_red
	Net.activo = true
	var desde: Vector2 = centro + Vector2(-140, 0)
	punto = desde + Vector2(150, 0)
	_colocar(quien, desde)
	for k in 4:
		_colocar(enes[k], punto + [Vector2(0, 0), Vector2(60, 10), Vector2(-50, 30), Vector2(20, 55)][k])
	await _esperar(3)
	_sanos(1000000.0)
	var cm = t.circulos_magicos
	var base: SpellData = load(FAUCES)
	var eng: SpellData = Mejoras.montar(load(FAUCES), ["engendros"])

	# --- 1) EL RECITADO ---
	combat._casteos[quien] = {"spell": base, "idx": 0, "punto": punto}
	cm._tick_circulos()
	_ver(cm.grietas._de.is_empty(), "Sin frases dichas, sin grieta")
	var metas: Array = []
	for i in range(1, 5):
		combat._casteos[quien]["idx"] = i
		cm._tick_circulos()
		metas.append((cm.grietas._de[quien]["brechas"][0]).carga_meta)
	var reg: Dictionary = cm.grietas._de[quien]
	_ver(metas == [0.25, 0.5, 0.75, 1.0] and reg["brechas"].size() == 1 and reg["brechas"][0].gemela.carga_meta == 1.0, "Crece con cada frase, la del cielo y la del suelo (%s)" % str(metas))
	# la otra pantalla: lo mismo, desde lo que viaja
	var red: Dictionary = bytes_to_var(var_to_bytes(cm.circulos_para_red()))
	combat._espejo = true
	cm.aplicar_circulos_red(red)
	var vistos: Dictionary = cm._casteos_vistos()
	combat._espejo = false
	_ver(vistos.has(quien) and vistos[quien][0].suelo_mapa == SueloRoto.Tipo.MAGIA_ECLIPSE and int(vistos[quien][1]) == 4 and (vistos[quien][2] as Vector2).distance_to(punto) < 1.0, "El recitado viaja: hechizo, frases y sitio")
	# se lo cortan
	var brs: Array = reg["brechas"]
	cm.circulo_acaba(quien, false)
	combat._casteos.erase(quien)
	cm._tick_circulos()
	_ver(brs[0]._cortada and brs[0].gemela._cortada and G._canto.is_empty() and cm.grietas._de.is_empty(), "Si se lo cortan, se encoge marcha atras")
	_ver(await _esperar_a(func() -> bool: return _vivas(brs) == 0, 4.0), "...y desaparece")
	# con Engendros, las cinco
	combat._casteos[quien] = {"spell": eng, "idx": 2, "punto": punto}
	cm._tick_circulos()
	_ver(cm.grietas._de[quien]["brechas"].size() == 5, "Con Engendros, 5 grietas")
	combat._casteos.erase(quien)
	cm._tick_circulos()
	_ver(cm.grietas._de.is_empty() and G._canto.is_empty(), "Si deja de recitar sin avisar (huye), se van")
	await _esperar_a(func() -> bool: return false, 1.6)

	# --- 2) LA BESTIA ---
	combat._casteos[quien] = {"spell": base, "idx": 4, "punto": punto}
	cm._tick_circulos()
	brs = cm.grietas._de[quien]["brechas"]
	cm.circulo_acaba(quien, true)
	_ver(_vivas(brs) == 1 and not brs[0]._cortada, "Recitado entero: la grieta espera al lanzamiento")
	var pak: PackedInt32Array = _lanza(base)
	cm._tick_circulos()
	var v: Array = _otra_pantalla(pak)
	var dib: Node = v[0]
	_ver(dib != null and not dib.engendros and dib._recitado and dib._brechas == brs, "La otra pantalla: sale la bestia, por LA MISMA grieta")
	_ver(v[1].size() == 4, "...con los 4 golpes (%d)" % v[1].size())
	if dib != null:
		dib_forma = CombatFormas.circulo(dib.c, dib.r)
		_ver(dib.c.distance_to(punto) < 1.0 and _desfase(dib, v[1].slice(0, 1)) < 0.02, "El golpe cae cuando muerde")
		_ver(v[1].all(func(ev): return absf(float(ev["t"]) - float(v[1][0]["t"])) < 0.001), "...a todos a la vez")
		_ver(await _esperar_a(func() -> bool: return dib._empezado and brs[0]._t_abre >= 0.0, 3.0), "Las manos la abren")
		_ver(await _esperar_a(func() -> bool: return not is_instance_valid(dib) and _vivas(brs) == 0, 12.0), "Al acabar se cierra y no deja nada")

	# --- LOS ENGENDROS (sin recitado delante: conjuro que ya venia recitado) ---
	_sanos(1000000.0)
	v = _otra_pantalla(_lanza(eng))
	dib = v[0]
	_ver(dib != null and dib.engendros and not dib._recitado and dib._brechas.size() == 5, "Sin recitado, se abren las 5 al lanzar")
	_ver(v[1].size() == 7 and dib._gusanos.size() == 7, "7 mordiscos y 7 gusanos (%d)" % v[1].size())
	if dib != null:
		dib_forma = CombatFormas.circulo(dib.c, dib.r)
		dib_forma.apertura = 1.0
		var bien: bool = true
		for k in 7:
			var quien_ve: Combatant = t.dibujos._de_bloque(v[1][k]["bv"])
			bien = bien and t.pies_de(quien_ve).distance_to(dib._gusanos[k]["p3"]) < 1.0
		_ver(bien, "Cada gusano muerde al que se lleva el golpe")
		_ver(_desfase(dib, v[1]) < 0.07, "...y a la vez (%.3f s)" % _desfase(dib, v[1]))
	combat._fx.cancelar()

	# --- 3) EL HAMBRE ---
	_sanos(1000000.0)
	(enes[0] as Combatant).current_hp = 1.0
	pak = _lanza(_montar(FAUCES, ["engendros", "hambre"]))
	v = _otra_pantalla(pak)
	var gus: Array = v[1].filter(func(ev): return int(ev["estilo"]) == CombatFX.Estilo.ARBOL_GUSANO)
	var mord: Array = v[1].filter(func(ev): return int(ev["estilo"]) != CombatFX.Estilo.ARBOL_GUSANO)
	_ver(gus.size() == 1 and mord.size() == 7, "Hambre: tras los 7, un gusanito del que ha caido (%d y %d)" % [mord.size(), gus.size()])
	if gus.size() == 1:
		_ver(float(gus[0]["t"]) > float(mord.back()["t"]) + 0.4 and t.dibujos._de_bloque(gus[0]["ba"]) == enes[0], "...sale de el y despues de los mordiscos")
		var antes: Array = t._arena().get_children()
		t.pasivas_vista._dibujo_pasiva(gus[0], 0.5)
		var s: Node = _abismo(antes)
		_ver(s != null and s._solo and s._brechas.is_empty() and absf(float(s._gusanos[0]["vuelo"]) - 0.5) < 0.01, "...y se ve saltar")
	combat._fx.cancelar()

	# --- 4) LAS GRIETAS NO SE CIERRAN ---
	for n in t._arena().get_children():
		if n.get_script() == Ab:
			n.queue_free()
	_sanos(1000000.0)
	t._charcos.clear()
	t.huellas_red._huellas_red.clear()
	pak = _lanza(_montar(FAUCES, ["engendros", "hambre", "las_grietas_no_se_cierran"]))
	var claves: Array = t._charcos.keys()
	_ver(claves.size() == 1 and t.huellas_red._huellas_red.values().any(func(h): return roundi(float(h[10])) == 29), "La zona viaja con su dibujo")
	v = _otra_pantalla(pak)
	dib = v[0]
	_ver(dib != null and dib.se_quedan, "El lanzamiento sabe que se quedan")
	var queda = t.charcos_vista._charco_vis.get(claves[0])
	_ver(queda != null and is_instance_valid(queda), "Su zona se pinta")
	if dib != null and queda != null:
		brs = dib._brechas
		_ver(await _esperar_a(func() -> bool: return not is_instance_valid(dib), 12.0) and _vivas(brs) == 5 and queda._brechas.size() == 5, "Al acabar se quedan las 5 abiertas")
		_ver(brs[0].abierta() > 0.95 and brs[0].gemela.abierta() > 0.95, "...abiertas del todo")
		# el que empieza dentro
		combat._fx.cancelar()
		_ir._impactos_red = PackedInt32Array()
		combat.magia.nodos_magia.poco.suelo.turno_enemigo(enes[1])
		var pk2: PackedInt32Array = _ir._impactos_red.duplicate()
		combat._fx.cancelar()
		v = _otra_pantalla(pk2)
		_ver(v[1].size() == 1 and int(v[1][0]["estilo"]) == CombatFX.Estilo.ARBOL_GUSANO and float(v[1][0]["dmg"]) > 0.0 and int(v[1][0]["elem"]) == Elementos.Elemento.VACIO, "Al que empieza dentro le salta un gusano, con su numero")
		combat._fx.cancelar()
		t.charcos_vista._secar_charco_vis(claves[0])
		_ver(await _esperar_a(func() -> bool: return _vivas(brs) == 0, 4.0), "Al acabar los turnos se cierran")
	_fin()
