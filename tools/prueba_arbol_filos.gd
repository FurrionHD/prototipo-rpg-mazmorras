# PRUEBA (10/12): LOS ARBOLES DE LOS TRES FILOS (memoria arboles-magia-filos). Paso 1: lo comun. El +1 % por nivel (con Filo
# hondo, nivel 16 = (45 + 15) x 1,2 = 72 %), el Filo para el grupo (8 usos, una frase mas, mas mana) y, en una pelea de verdad,
# que el del grupo les llega a los tuyos de cerca y no al de lejos, con su %. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_filos.tscn
extends "res://tools/arbol_magia_comun.gd"

const FILOS := {"filo_ardiente": "Que ardan las armas de todos los que luchan a mi lado",
	"filo_fulgurante": "Que la tormenta despierte en cada acero a mi lado", "filo_torrente": "Que el río corra por todas nuestras armas"}


func _ruta(k: String) -> String:
	return "res://resources/spells/%s.tres" % k


# Los ids del camino A hasta el nivel 'hasta' (el del Nv4 de A y el del Nv5 cambian por Filo: se toman de la ficha).
func _camino_a(k: String, hasta: int) -> Array:
	var sp: SpellData = load(_ruta(k))
	var ids: Array = ["filo_hondo", "agarra_mejor_a"]
	for n in sp.arbol:
		if int(n.nivel_min) == 4 and String(n.id).ends_with("_a") and ids.size() < 3:
			ids.append(String(n.id))
	ids.append("alcance_largo_a")
	for nv in range(6, hasta + 1):
		ids.append("linea_%d" % nv)
	return ids


func _correr() -> void:
	for k in FILOS:
		_fichas(_ruta(k), 25)
		var base: SpellData = _montar(_ruta(k), [])
		_ver(is_equal_approx(base.imbue_pct, 0.30), "%s: de base, 30 %%" % base.nombre)
		var hondo: SpellData = _montar(_ruta(k), ["filo_hondo"])
		_ver(is_equal_approx(hondo.imbue_pct * hondo.filo_mult, (0.45 + 0.01) * 1.2),
			"%s: Filo hondo en el nivel 2 = (45 + 1) x 1,2 (%.3f)" % [base.nombre, hondo.imbue_pct * hondo.filo_mult])
		var n16: SpellData = _montar(_ruta(k), _camino_a(k, 16))
		var p16: float = n16.imbue_pct * (n16.filo_mult / (1.25 if n16.filo_sangre > 0.0 else 1.0))
		_ver(absf(p16 - 0.72) < 0.001, "%s: en el nivel 16, (45 + 15) x 1,2 = 72 %% (%.3f)" % [base.nombre, p16])
		var grupo: SpellData = _montar(_ruta(k), ["filo_para_el_grupo"])
		_ver(grupo.imbue_usos == 8 and grupo.longitud() == base.longitud() + 1 and grupo.frases[-1] == FILOS[k],
			"%s: para el grupo, 8 usos y la frase nueva (%s)" % [base.nombre, grupo.frases[-1]])
		_ver(grupo.coste_mana > _montar(_ruta(k), ["filo_hondo"]).coste_mana,
			"%s: para el grupo cuesta mas (%d frente a %d)" % [base.nombre, grupo.coste_mana, _montar(_ruta(k), ["filo_hondo"]).coste_mana])

	if not await _abrir("prueba_arbol_filos", 2):
		_fin()
		return
	if combat._aliados.size() < 2:
		print("  (la pelea solo tiene un personaje de los tuyos: el Filo para el grupo no se comprueba en ella)")
		_fin()
		return
	var cerca: Combatant = combat._aliados[1]
	var lejos: Combatant = combat._aliados[2] if combat._aliados.size() > 2 else null
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(cerca, desde + Vector2(40, 0))
	if lejos != null:
		_colocar(lejos, desde + Vector2(0, 200))
	await _esperar(3)
	var grupo2: SpellData = _montar(_ruta("filo_ardiente"), ["filo_para_el_grupo"])
	combat._player = quien
	combat._cast_aliado = quien
	combat.magia.apoyo_magia._aplicar_imbuicion(grupo2)
	_ver(quien.imbue_usos == 8 and cerca.imbue_usos == 8, "Filo para el grupo: a ti y al de al lado (%d y %d usos)" % [quien.imbue_usos, cerca.imbue_usos])
	if lejos != null:
		_ver(lejos.imbue_usos == 0, "Filo para el grupo: al de lejos no (%d)" % lejos.imbue_usos)
	_ver(is_equal_approx(cerca.imbue_pct, grupo2.imbue_pct * grupo2.filo_mult), "Filo para el grupo: con su %% (%.3f)" % cerca.imbue_pct)
	var hondo2: SpellData = _montar(_ruta("filo_ardiente"), ["filo_hondo"])
	combat._casteos[quien] = {"spell": hondo2, "aliado": cerca}   # (el elegido vive en el conjuro que se recita)
	combat.magia.apoyo_magia._aplicar_imbuicion(hondo2)
	combat._casteos.erase(quien)
	_ver(is_equal_approx(cerca.imbue_pct, hondo2.imbue_pct * 1.2), "Filo hondo: al ponerlo lleva su x1,2 (%.3f)" % cerca.imbue_pct)
	await _paso_2()
	await _paso_3()
	_fin()


# --- PASO 2: lo de cada golpe y los finales (un golpe de elemento de 100) ---
func _poner(k: String, ids: Array) -> SpellData:
	var sp: SpellData = _montar(_ruta(k), ids)
	combat.magia.nodos_magia.filos.al_poner(sp, quien)
	quien.imbue_usos = 5
	return sp


func _paso_2() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(e, desde + Vector2(70, 0))
	await _esperar(3)
	var golpe := {"dmg_imbue": 100.0}
	# ESCUDO DE AGUA y PIES DE RAYO, al ponerlo
	quien.runa_escudo_agua = 0.0
	_poner("filo_torrente", ["filo_para_el_grupo", "escudo_de_agua"])
	_ver(is_equal_approx(quien.runa_escudo_agua, quien.max_hp * 0.1), "Escudo de agua: el 10 %% de su vida (%.0f)" % quien.runa_escudo_agua)
	_poner("filo_fulgurante", ["filo_hondo", "agarra_mejor_a", "pies_de_rayo"])
	_ver(quien.has_status(StatusEffects.Id.PRESTEZA), "Pies de rayo: Presteza al ponerlo")
	f.al_agotarse(quien)
	_ver(not quien.has_status(StatusEffects.Id.PRESTEZA), "Pies de rayo: se va al agotarse")
	# SANGRE QUE ARDE y FILO QUE CURA, en cada golpe
	quien.current_hp = quien.max_hp
	_poner("filo_ardiente", ["filo_hondo", "agarra_mejor_a", "sangre_que_arde"])
	f.tras_golpe(quien, e, golpe)
	_ver(absf((quien.max_hp - quien.current_hp) - quien.max_hp * 0.02) < 1.0, "Sangre que arde: le quema el 2 %% (%.0f)" % (quien.max_hp - quien.current_hp))
	quien.current_hp = quien.max_hp - 1000.0
	_poner("filo_torrente", ["filo_hondo", "agarra_mejor_a", "filo_que_cura"])
	var hp0: float = quien.current_hp
	f.tras_golpe(quien, e, golpe)
	_ver(quien.current_hp > hp0, "Filo que cura: le cura (%.1f)" % (quien.current_hp - hp0))
	# CORRIENTE: lo aparta
	t._tirones.clear()
	_poner("filo_torrente", ["filo_hondo", "agarra_mejor_a", "corriente_a"])
	f.tras_golpe(quien, e, golpe)
	_ver(t._tirones.any(func(tr): return tr["c"] == e), "Corriente: lo aparta")
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 8.0)
	# CHISPA QUE SALTA y ASCUAS QUE SALTAN: con otro al lado
	var otro: Combatant = enes[1] if enes.size() > 1 else null
	if otro == null:
		print("  (un solo enemigo: Chispa, Ascuas y la Descarga final no se comprueban)")
	else:
		_colocar(e, desde + Vector2(70, 0))
		_colocar(otro, desde + Vector2(110, 0))
		await _esperar(3)
		var hp_o: float = otro.current_hp
		_poner("filo_fulgurante", ["filo_hondo", "agarra_mejor_a", "chispa_que_salta_a"])
		f.tras_golpe(quien, e, golpe)
		_ver(absf((hp_o - otro.current_hp) - 40.0) < 0.5, "Chispa que salta: al de al lado el 40 %% (%.1f)" % (hp_o - otro.current_hp))
		_limpiar()
		var asc: SpellData = _poner("filo_ardiente", ["filo_hondo", "agarra_mejor_a", "ascuas_que_saltan_a"])
		asc.filo_salta = 1.0
		e.apply_status(StatusEffects.Id.QUEMADURA)
		f.tras_golpe(quien, e, golpe)
		_ver(otro.has_status(StatusEffects.Id.QUEMADURA) or otro.es_inmune(StatusEffects.Id.QUEMADURA), "Ascuas que saltan: la quemadura salta al de al lado")
		# DESCARGA FINAL: el ultimo y el de al lado
		var hp_e: float = e.current_hp
		hp_o = otro.current_hp
		_poner("filo_fulgurante", ["filo_hondo", "agarra_mejor_a", "pies_de_rayo", "descarga_final_a"])
		f.tras_golpe(quien, e, golpe)
		f.al_agotarse(quien)
		_ver(hp_e - e.current_hp >= 59.0 and hp_o - otro.current_hp >= 59.0, "Descarga final: salta de uno a otro al 60 %% (%.0f y %.0f)" % [hp_e - e.current_hp, hp_o - otro.current_hp])
	# PIRA FINAL y ULTIMO GOLPE
	_limpiar()
	var hp1: float = e.current_hp
	_poner("filo_ardiente", ["filo_hondo", "agarra_mejor_a", "sangre_que_arde", "pira_final_a"])
	f.tras_golpe(quien, e, golpe)
	e.apply_status(StatusEffects.Id.QUEMADURA)
	f.al_agotarse(quien)
	_ver(absf((hp1 - e.current_hp) - 150.0) < 0.5, "Pira final: el quemado revienta al 150 %% (%.1f)" % (hp1 - e.current_hp))
	hp1 = e.current_hp
	_poner("filo_torrente", ["filo_hondo", "agarra_mejor_a", "filo_que_cura", "ultimo_golpe_a"])
	f.tras_golpe(quien, e, golpe)
	f.al_agotarse(quien)
	_ver(absf((hp1 - e.current_hp) - 150.0) < 0.5, "Ultimo golpe: uno de agua del 150 %% (%.1f)" % (hp1 - e.current_hp))



# --- PASO 3: los campos (con un enemigo dentro) ---
func _quitar_campos() -> void:
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "campo_filo":
			t._charcos.erase(clave)


func _paso_3() -> void:
	var f = combat.magia.nodos_magia.filos
	var e: Combatant = enes[0]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(e, desde + Vector2(35, 0))
	if enes.size() > 1:
		_colocar(enes[1], desde + Vector2(0, 300))
	await _esperar(3)
	combat._player = quien
	# BRASAS: un golpe de 100 le hace 40 mas
	_quitar_campos()
	f.campo.poner(_montar(_ruta("filo_ardiente"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_brasas"]), quien)
	for clave in t._charcos.keys():
		if String((t._charcos[clave] as Dictionary).get("grande", "")) == "campo_filo":
			_ver(is_equal_approx(float((t._charcos[clave]["f"]).radio), 120.0), "Los campos de los Filos: radio 120")
	var hp0: float = e.current_hp
	e.take_damage(100.0)
	_ver(absf((hp0 - e.current_hp) - 140.0) < 0.5, "Campo de brasas: un golpe de 100 dentro, 40 mas (%.1f)" % (hp0 - e.current_hp))
	# TORMENTA: seis golpes de 100; al sexto, el rayo de 150
	_quitar_campos()
	f.campo.poner(_montar(_ruta("filo_fulgurante"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_tormenta"]), quien)
	hp0 = e.current_hp
	for k in 6:
		e.take_damage(100.0)
	_ver(absf((hp0 - e.current_hp) - 750.0) < 0.5, "Campo de tormenta: con 6 golpes, un rayo del 150 %% (%.1f)" % (hp0 - e.current_hp))
	# CHARCOS: al empezar su turno dentro, Mojado y Lento
	_quitar_campos()
	_limpiar()
	f.campo.poner(_montar(_ruta("filo_torrente"), ["filo_para_el_grupo", "escudo_de_agua", "campo_de_charcos"]), quien)
	t.charcos.charcos_turno_enemigo(e)
	var mojado: bool = e.has_status(StatusEffects.Id.MOJADO) or e.es_inmune(StatusEffects.Id.MOJADO)
	var lento: bool = e.has_status(StatusEffects.Id.LENTO) or e.es_inmune(StatusEffects.Id.LENTO)
	_ver(mojado and lento, "Campo de charcos: al empezar su turno dentro, Mojado y Lento")
	# FUERA DEL CAMPO no hace nada
	_quitar_campos()
	f.campo.poner(_montar(_ruta("filo_ardiente"), ["filo_para_el_grupo", "agarra_mejor_b", "campo_de_brasas"]), quien)
	_colocar(e, desde + Vector2(200, 0))
	await _esperar(2)
	hp0 = e.current_hp
	e.take_damage(100.0)
	_ver(absf((hp0 - e.current_hp) - 100.0) < 0.5, "Campo de brasas: fuera del campo, nada (%.1f)" % (hp0 - e.current_hp))
	_quitar_campos()
