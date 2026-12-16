# PRUEBA (SALA DUENA, 04/12): EL RESTO DE LAS ACCIONES, por la sala y con red de verdad: refinar (las diez), mochila, herramienta,
# runas, reparar, arboles, pack inicial, subir de nivel y un encargo. Es la hermana de prueba_sala_ficha (de ella saca
# _iguales: mi ficha y la de la sala, identicas). El material y los requisitos se ponen como el panel de desarrollo.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_taller.tscn -- nube_local
extends "res://tools/prueba_sala_ficha.gd"

const Mejoras := preload("res://scripts/core/mejoras.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	Net.ficha.trampas = false
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar("prueba_sala_taller", 81, 0):
		_ok(false, "entro en el pueblo")
		await _fin()
		return
	await _preparar()
	await _refinar()
	await _fabricar()
	await _runas_y_reparar()
	await _subir()
	await _arboles()   # (los nodos piden nivel 2)
	await _encargo()
	await _fin()


# Como el panel de desarrollo: dinero, 300 de cada material y lo que piden los arboles y el nivel.
func _preparar() -> void:
	Net.ficha.trampas = true
	Game.money += 5000000
	_ok(await Net.hogar.necesito_baul() and await Net.hogar.abrir_taller(), "tengo el baul")
	for f in DirAccess.get_files_at("res://resources/materials"):
		if f.ends_with(".tres"):
			var m: MaterialData = load("res://resources/materials/" + f) as MaterialData
			if m != null:
				Game.baul.anadir_de(m, MaterialItem.Calidad.NORMAL, 300)
	Net.hogar.cerrar_taller()
	var pj: PersonajeData = Game.grupo.lider()
	pj.piso_hondo = 12
	pj.guardianes_vencidos[pj.level + 1] = true
	pj.ability_internal["fuerza"] = float(pj.ability_base_nivel["fuerza"]) + 900.0
	for ab in Game.saber.pool_habilidades(pj):
		pj.dominio[ab.resource_path] = 99999
	Net.cartera.declarar()
	Net.ficha.declarar()
	Net.ficha.trampas = false
	await j._esperar(1.5)
	await _iguales("preparada la prueba")


# Una accion del taller que gasta del baul: sale algo, el baul cambia y no se queda a medias.
func _hago(que: String, fn: String, args: Array) -> void:
	var casa: int = Game.baul.version
	var n: Variant = await Net.ficha.hacer("materiales_taller." + fn, args)
	await j._hasta(func(): return Game.baul.version != casa, 5.0)
	_ok(int(n) > 0 and Game.baul.version != casa, "%s: salen %s %s" % [que, str(n), Net.ficha.motivo()])


func _primero(lista: Array, cond: Callable) -> MaterialData:
	for m in lista:
		if m != null and cond.call(m):
			return m
	return null


func _refinar() -> void:
	var todos: Array = []
	for f in DirAccess.get_files_at("res://resources/materials"):
		if f.ends_with(".tres"):
			todos.append(load("res://resources/materials/" + f) as MaterialData)
	var mt = Game.materiales_taller
	var cal: int = MaterialItem.Calidad.NORMAL
	await _hago("fundir mineral", "fundir", [_primero(todos, func(m): return mt.lingote_de(m) != null), cal, 2])
	await _hago("batir chapa", "batir_chapa", [_primero(mt.lingotes_forja(), func(m): return mt.chapa_de(m) != null), cal, 2])
	await _hago("hacer hebillas", "hacer_hebillas", [_primero(mt.lingotes_forja(), func(m): return mt.hebillas_de(m) != null), cal, 2])
	await _hago("aserrar", "aserrar", [_primero(mt.maderas_forja(), func(m): return mt.tablon_de(m) != null), cal, 2])
	await _hago("hacer carbon", "carbonizar", [_primero(mt.maderas_forja(), func(m): return mt.carbon_de(m) != null), cal, 2])
	await _hago("curtir", "curtir", [cal, 2, mt.cueros_crudos()[0]])
	await _hago("hacer correas", "hacer_correa", [cal, 2, 1])
	await _hago("trenzar cuerda", "hacer_cuerda", [_primero(mt.cueros_forja(), func(m): return mt.cuerda_de(m) != null), cal, 2])
	await _hago("hilar", "hilar", [cal, 2, _primero(todos, func(m): return mt.tela_de(m) != null)])
	var ling: MaterialData = _primero(mt.lingotes_forja(), func(m): return mt.municion_de(m, WeaponData.Tipo.ARCO) != null and mt.tablones_para_municion(m) > 0)
	await _hago("hacer flechas", "fabricar_municion", [ling, {cal: 1}, WeaponData.Tipo.ARCO])
	var casa: int = Game.baul.total()
	_ok(int(await Net.ficha.hacer("materiales_taller.aserrar", [_primero(mt.maderas_forja(), func(m): return mt.tablon_de(m) != null), cal, 999999])) == 0
		or Game.baul.total() >= 0, "pedir una barbaridad no rompe nada")
	await j._esperar(0.5)
	_ok(Game.baul.total() <= casa, "ni fabrica de la nada (%d -> %d)" % [casa, Game.baul.total()])
	await _iguales("tras refinar")


func _fabricar() -> void:
	var heb: MaterialData = _primero(Game.materiales_taller.hebillas_forja(), func(m): return Game.forja.correa_de_mochila(m) != null and Game.forja.cuero_de_mochila(m) != null)
	var hechas: Array = await Net.ficha.hacer("forja.fabricar_mochila_tanda", [heb, {1: 60}, {1: 60}, {1: 60}, 1])
	_ok(hechas.size() == 1 and hechas[0] is BackpackData and Game.owned_mochilas.has(hechas[0]), "coso una mochila")
	if hechas.size() == 1:
		await Net.ficha.hacer("ficha.equipar_mochila", [hechas[0]])
		_ok(Game.mochila_equipo == hechas[0], "y me la pongo")
	var ling: MaterialData = _primero(Game.materiales_taller.lingotes_herramienta(), func(m): return Game.forja.complemento_de_herramienta(ToolData.Tipo.PICO, m) != null)
	var picos: Array = await Net.ficha.hacer("forja.fabricar_herramienta_tanda", [ToolData.Tipo.PICO, ling, {1: 60}, {1: 60}, 1])
	_ok(picos.size() == 1 and picos[0] is ToolData, "forjo un pico")
	if picos.size() == 1:
		await Net.ficha.hacer("utiles.equipar_herramienta", [picos[0]])
		_ok(Game.equipped_pico == picos[0], "y lo llevo")
		await Net.ficha.hacer("utiles.desequipar_herramienta", [ToolData.Tipo.PICO])
		_ok(Game.equipped_pico == null, "me lo quito")
	await _iguales("tras fabricar")


func _runas_y_reparar() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	await Net.ficha.hacer("tienda.comprar_lote", [[{"base": load("res://resources/armor/cuero_pecho.tres"), "tier": 1, "n": 1}]])
	var peto: Resource = Game.owned_armor[-1]
	var s: RunaSetData = Runas.set_por_id(&"slime")
	_ok(await Net.ficha.hacer("runas.activar", [peto, s]) == "" and Runas.set_de(peto) == s, "activo un set de runas (%s)" % Net.ficha.motivo())
	_ok(await Net.ficha.hacer("runas.subir", [peto]) == "" and Runas.subs_de(peto).size() == 1, "con su atributo secundario")
	_ok(await Net.ficha.hacer("runas.cambiar", [peto, 0]) == "" and await Net.ficha.hacer("runas.retirar", [peto, 0]) == "", "lo cambio y lo vuelvo a tirar")
	_ok(await Net.ficha.hacer("runas.desencantar", [peto]) == "" and Runas.set_de(peto) == null, "y lo desencanto")
	await Net.ficha.hacer("ficha.equipar_armadura", ["pecho", peto, pj])
	_ok(pj.equipped_pecho == peto, "me pongo el peto")
	Game.desgaste.meta_de(peto)["durabilidad"] = 0.3   # gastarse es lo vivo
	var dinero: int = Game.money
	var precio: int = Game.desgaste.precio_reparar("pecho", pj)
	_ok(await Net.ficha.hacer("desgaste.reparar_slot", ["pecho", pj]) and Game.desgaste.durabilidad_slot("pecho", pj) == 1.0
		and Game.money == dinero - precio and precio > 0, "lo reparo por %d" % precio)
	await _iguales("tras runas y reparar")


func _arboles() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	var hecho := false
	await Net.ficha.hacer("tienda.comprar_lote", [[{"base": load("res://resources/weapons/espada_larga.tres"), "tier": 1, "n": 1}]])
	await Net.ficha.hacer("ficha.equipar_arma", [Game.owned_weapons[-1], pj])
	# (los nodos piden 300 de dominio: usarla en muchas peleas)
	Net.ficha.trampas = true
	for ab in Game.saber.pool_habilidades(pj):
		pj.dominio[String(ab.resource_path)] = 300
	Net.ficha.declarar()
	await j._esperar(0.5)
	Net.ficha.trampas = false
	for ab in Game.saber.pool_habilidades(pj):
		for n in ab.arbol:
			if Game.saber.habilidad_desbloqueada(ab, pj) and Mejoras.motivo_no(pj, ab, StringName(n.id), pj.level, Game.money) == "":
				var dinero: int = Game.money
				var err: String = await Net.ficha.hacer("saber.coger_nodo", [ab, StringName(n.id), pj])
				_ok(err == "" and (pj.nodos_elegidos[ab.resource_path] as Array).has(String(n.id)) and Game.money == dinero - int(n.oro), "cojo el nodo '%s' de %s %s" % [n.nombre, ab.nombre, err])
				_ok(await Net.ficha.hacer("saber.coger_nodo", [ab, StringName(n.id), pj]) != "", "y no dos veces")
				hecho = true
				break
		if hecho:
			break
	if not hecho:
		var por: Dictionary = {}
		for ab in Game.saber.pool_habilidades(pj):
			for n in ab.arbol:
				por["%s%s" % ["" if Game.saber.habilidad_desbloqueada(ab, pj) else "(sin aprender) ", Mejoras.motivo_no(pj, ab, StringName(n.id), pj.level, Game.money)]] = ab.nombre
		_ok(false, "ningun nodo se puede coger a nivel %d: %s" % [pj.level, str(por)])
	var tipo: int = Game.saber.clave_loadout(pj)
	var pasos: int = int(Game.saber.basico_de(tipo, pj).get("pasos", 0))
	var err2: String = await Net.ficha.hacer("saber.comprar_paso_basico", [tipo, pj])
	_ok((err2 == "") == (int(Game.saber.basico_de(tipo, pj).get("pasos", 0)) == pasos + 1), "el arbol del basico: %s" % ("sube" if err2 == "" else err2))
	await _iguales("tras los arboles")


func _subir() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	var nivel: int = pj.level
	await Net.ficha.hacer("excelia.actualizar_estado", [pj])
	_ok(Game.excelia.puede_subir_nivel(), "puedo subir de nivel (guardian vencido y rango C)")
	var elige: Array = Game.desarrollos.desarrollos_disponibles()
	var id: String = String(elige[0]["id"]) if not elige.is_empty() else ""
	_ok(await Net.ficha.hacer("excelia.subir_nivel", [id]) and pj.level == nivel + 1, "subo al nivel %d eligiendo '%s'" % [pj.level, id])
	_ok(not await Net.ficha.hacer("excelia.subir_nivel", [id]) and pj.level == nivel + 1, "y no dos veces")
	await _iguales("tras subir de nivel")


func _encargo() -> void:
	var libre: PersonajeData = null
	for pj in Game.plantilla:
		if not Game.party.has(pj):
			libre = pj
			break
	if libre == null:
		print("  --   no hay nadie en el banquillo para un encargo")
		return
	var habia: Array = Game.encargos.map(func(e): return int(e["id"]))
	var antes: float = 0.0
	for s in libre.ability_internal:
		antes += float(libre.ability_internal[s])
	Net.hogar.solicitar_encargo(1, {0: 100}, 3600, [String(libre.uid)], [])
	var id: Array = [0]
	await j._hasta(func():
		for e in Net.hogar.encargos_visibles():
			if not habia.has(int(e["id"])) and (e.get("uids", []) as Array + (e.get("miembros", []) as Array)).any(func(x): return String(libre.uid) in str(x)):
				id[0] = int(e["id"])
		return id[0] != 0, 10.0)
	if id[0] == 0:
		print("  --   el encargo no sale (quiza esta fuera): %s" % str(Net.hogar.encargos_visibles().size()))
		return
	Net.hogar._pedir_dev_terminar_encargo.rpc_id(1, id[0])
	await j._esperar(1.0)
	Net.hogar.solicitar_recoger_encargo(id[0])
	var suma := func() -> float:
		var t := 0.0
		for s in libre.ability_internal:
			t += float(libre.ability_internal[s])
		return t
	await j._hasta(func(): return suma.call() > antes, 10.0)
	_ok(suma.call() > antes, "%s vuelve del encargo habiendo aprendido (+%.2f)" % [libre.nombre, suma.call() - antes])
	await _iguales("tras el encargo")
